# =============================================================================
# HY-RV | test_synth_flow
# Description: Tool-free checks for the Labs 11-13 RTL-to-gates flow (no Synopsys tools, kit or simulator).
#
# Purpose: Computer architecture and RTL design education and lab exercises.
# Maintained by: DSAL (Digital System Architecture Lab), Hanyang University
# Website: https://dsa.hanyang.ac.kr
# Supervisor: Prof. Ji-Hoon Kim (jhoonkim@hanyang.ac.kr)
#
# AI tools such as Codex or Claude may have assisted in creating or modifying
# this file. See the applicable manifests and verification records for
# file-specific provenance, revision history, and validation evidence.
# Preserve existing license, copyright, and original author notices.
# =============================================================================
"""Safe for continuous integration: only Python and the repository files."""
import argparse
import json
import re
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "synth"))
sys.path.insert(0, str(ROOT / "synth" / "tools"))
import flow  # noqa: E402
import lib2v  # noqa: E402

SMALL_LIB = r"""
library (tiny) {
  cell (NAND2X1) { area : 2.5 ;
    pin (A1) { direction : "input"; }
    pin (A2) { direction : "input"; }
    pin (Y) { direction : "output"; function : "(A2*A1)'"; }
  }
  cell (DFFARX1) { area : 7 ;
    ff (IQ,IQN) { clocked_on : "CLK"; next_state : "D"; clear : "RSTB'"; }
    pin (D) { direction : "input"; }
    pin (CLK) { direction : "input"; }
    pin (RSTB) { direction : "input"; }
    pin (Q) { direction : "output"; function : "IQ"; }
    pin (QN) { direction : "output"; function : "IQN"; }
  }
  cell (DFFASRX1) { area : 8 ;
    ff (IQ,IQN) { clocked_on : "CLK"; next_state : "D"; clear : "RSTB'"; preset : "SETB'";
                  clear_preset_var1 : L; clear_preset_var2 : H; }
    pin (D) { direction : "input"; }
    pin (CLK) { direction : "input"; }
    pin (RSTB) { direction : "input"; }
    pin (SETB) { direction : "input"; }
    pin (Q) { direction : "output"; function : "IQ"; }
  }
  cell (LATCHX1) { area : 5 ;
    latch (IQ,IQN) { enable : "CLK"; data_in : "D"; }
    pin (D) { direction : "input"; }
    pin (CLK) { direction : "input"; }
    pin (Q) { direction : "output"; function : "IQ"; }
  }
  cell (CGLPPRX2) { clock_gating_integrated_cell : "latch_posedge_precontrol";
    statetable ("CLK EN SE",ENL) { table : "L L L : - : L"; }
    pin (SE) { clock_gate_test_pin : true; direction : "input"; }
    pin (EN) { clock_gate_enable_pin : true; direction : "input"; }
    pin (CLK) { clock_gate_clock_pin : true; direction : "input"; }
    pin (ENL) { direction : "internal"; internal_node : "ENL"; }
    pin (GCLK) { clock_gate_out_pin : true; state_function : "(CLK*ENL)"; direction : "output"; }
  }
  cell (TBUF) {
    pin (A) { direction : "input"; }
    pin (EN) { direction : "input"; }
    pin (Y) { direction : "output"; function : "A"; three_state : "EN'"; }
  }
}
"""


class Lib2vTests(unittest.TestCase):
    def test_expressions(self):
        cases = {
            "(A2*A1)'": "(~(A2 & A1))",
            "!(A1&A2)": "(~(A1 & A2))",
            "CI^B^A": "((CI ^ B) ^ A)",
            "(A1*S0')+(A2*S0)": "((A1 & (~S0)) | (A2 & S0))",
            "A B + C": "((A & B) | C)",          # space is AND; AND binds tighter than OR
            "A+B^C": "(A | (B ^ C))",            # ^ binds tighter than AND/OR
            "1": "1'b1",
        }
        for liberty, verilog in cases.items():
            self.assertEqual(lib2v.to_verilog(liberty), verilog, liberty)
        with self.assertRaises(lib2v.ExprError):
            lib2v.to_verilog("(A*B")

    def test_models(self):
        with tempfile.TemporaryDirectory() as tmp:
            src, out = Path(tmp, "tiny.lib"), Path(tmp, "tiny.v")
            src.write_text(SMALL_LIB)
            self.assertEqual(lib2v.main([str(src), str(out)]), 0)
            text = out.read_text()
        self.assertIn("assign Y = (~(A2 & A1));", text)
        self.assertRegex(text, r"always @\(posedge hyrv_clk or posedge hyrv_clr\)\s+if \(hyrv_clr\) IQ <= 1'b0;\s+else IQ <= D;")
        self.assertIn("if (CLK) IQ = D;", text)
        self.assertIn("always @* if (~CLK) ENL = EN | SE;", text)       # latch open while CLK is low
        self.assertIn("assign GCLK = (CLK & ENL);", text)
        self.assertIn("//   TBUF: three-state output", text)              # not modeled, listed
        self.assertNotIn("module TBUF", text)
        self.assertIn("//   DFFASRX1: ff with both clear and preset", text)  # release order not modelable
        self.assertNotIn("module DFFASRX1", text)
        self.assertTrue(text.rstrip().endswith("/*verilator tracing_on*/"))


class FlowTests(unittest.TestCase):
    def args(self, **kw):
        base = dict(design="dot4_mac", period=None, param=None, gate_clock=False, rtl_dir=None, name=None, src=None)
        base.update(kw)
        return argparse.Namespace(**base)

    def test_run_names(self):
        self.assertEqual(flow.run_name(self.args()), "dot4_mac_2ns")
        self.assertEqual(flow.run_name(self.args(period=1.5, param=["PIPELINE=1"], gate_clock=True)),
                         "dot4_mac_PIPELINE1_cg_1.5ns")
        self.assertEqual(flow.run_name(self.args(design="dot4_mac_latch", src=["student/my_fix.sv"])), "my_fix_2ns")
        with self.assertRaises(flow.FlowError):
            flow.design_files(flow.DESIGNS["cpu"], self.args(design="cpu", src=["x.sv"]))
        with self.assertRaises(flow.FlowError):
            flow.parse_params(["PIPELINE=yes"])
        for bad in ("../escape", ".", "..", "-x"):
            with self.assertRaises(flow.FlowError, msg=bad):
                flow.run_name(self.args(name=bad))
        self.assertEqual(flow.run_name(self.args(name="my_run.v2")), "my_run.v2")

    def test_tcl_config(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp, "config.tcl")
            flow.write_tcl(path, {"A": "plain", "B": "/a path/with space", "C": ["x", "y z"], "D": ""})
            text = path.read_text()
        self.assertIn("set A plain\n", text)
        self.assertIn("set B {/a path/with space}\n", text)
        self.assertIn("set C [list x {y z}]\n", text)
        self.assertIn("set D {}\n", text)
        with self.assertRaises(flow.FlowError):
            flow.tcl_quote("bad}brace")

    def test_problems(self):
        clean = {"latches": "0", "rtl_latches": "0", "loop_breaking_arcs": "0", "loop_paths": "0",
                 "rtl_loop_paths": "0", "unmapped_cells": "0"}
        self.assertEqual(flow.synth_problems(clean), [])
        self.assertEqual(len(flow.synth_problems(dict(clean, rtl_latches="32", latches="32"))), 1)
        self.assertEqual(len(flow.synth_problems(dict(clean, rtl_loop_paths="63"))), 1)

    def test_designs_and_scripts_exist(self):
        for name, spec in flow.DESIGNS.items():
            for f in spec.get("files", []):
                self.assertTrue(Path(f).is_file(), f)
        self.assertTrue(flow.CPU_WRAPPER.is_file())
        for tool, steps in {"dc": ["1_setup", "2_read", "3_constraints", "4_check_rtl", "5_compile", "6_report", "7_write"],
                            "fm": ["1_setup", "2_reference", "3_implementation", "4_match", "5_verify"],
                            "pt": ["1_setup", "2_read", "3_activity", "4_power"]}.items():
            main = (flow.SCRIPTS / tool / "main.tcl").read_text()
            self.assertIn("foreach step {" + " ".join(steps) + "}", main, tool)
            for step in steps:
                self.assertTrue((flow.SCRIPTS / tool / f"{step}.tcl").is_file(), f"{tool}/{step}")

    def test_kit_and_variants(self):
        kit = json.loads((ROOT / "synth" / "kits" / "saed32.json").read_text())
        self.assertEqual(kit["nand2_cell"], "NAND2X1_RVT")
        self.assertIn("RDFF*", kit["dont_use"])
        base = (flow.DOT4 / "dot4_mac.sv").read_text()
        for bug in ("dot4_mac_latch", "dot4_mac_loop", "dot4_mac_eco"):
            text = (flow.DOT4 / "bugs" / f"{bug}.sv").read_text()
            self.assertIn("module dot4_mac #(", text)                    # drop-in: same module name
            self.assertNotEqual(text, base)
        self.assertNotRegex((flow.DOT4 / "bugs" / "dot4_mac_eco.sv").read_text(), r"(?i)unsigned|lane 3")

    def test_power_wave_csv(self):
        with tempfile.TemporaryDirectory() as tmp:
            out, csv = Path(tmp, "w.out"), Path(tmp, "w.csv")
            out.write_text("; header\n.time_resolution 1\n.index Pc(top) 1 Pc\n25\n1  1.0e-03\n27\n1  2.5e-03\n; trailer\n")
            flow.power_wave_csv(out, csv)
            self.assertEqual(csv.read_text(), "time_ns,power_mw\n25,1.000000\n27,2.500000\n")


if __name__ == "__main__":
    unittest.main()
