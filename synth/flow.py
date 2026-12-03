# =============================================================================
# HY-RV | synth_flow
# Description: Labs 11-13 driver: DC synthesis, Formality, gate-level simulation and PrimePower.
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

"""RTL-to-gates flow for Labs 11-13. Independent of lab.py: nothing here is used
by Labs 01-10. Every command writes into build/synth/<run>/ only.

    python3 synth/flow.py synth  --design dot4_mac --period 2.0
    python3 synth/flow.py formal --design dot4_mac --period 2.0
    python3 synth/flow.py sim    --design dot4_mac --period 2.0 --stimulus random
    python3 synth/flow.py power  --design dot4_mac --period 2.0 --activity saif
    python3 synth/flow.py report
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parent.parent
SYNTH = ROOT / "synth"
BUILD = ROOT / "build" / "synth"
SCRIPTS = SYNTH / "scripts"
DOT4 = SYNTH / "designs" / "dot4_mac"

# DESIGN=... choices. CPU designs read <rtl_dir>/filelist.f plus the wrapper.
DESIGNS = {
    "dot4_mac":       {"top": "dot4_mac", "files": [DOT4 / "dot4_mac.sv"], "period": 2.0, "tb": "dot4"},
    "dot4_mac_latch": {"top": "dot4_mac", "files": [DOT4 / "bugs" / "dot4_mac_latch.sv"], "period": 2.0, "tb": "dot4"},
    "dot4_mac_loop":  {"top": "dot4_mac", "files": [DOT4 / "bugs" / "dot4_mac_loop.sv"], "period": 2.0, "tb": "dot4"},
    "cpu":   {"top": "hy_rv_cpu_synth", "rtl_dir": ROOT / "rtl", "period": 4.5, "tb": "cpu"},
    "lab09": {"top": "hy_rv_cpu_synth", "rtl_dir": ROOT / "student" / "lab09" / "rtl", "period": 4.5, "tb": "cpu"},
    "lab10": {"top": "hy_rv_cpu_synth", "rtl_dir": ROOT / "student" / "lab10" / "rtl", "period": 4.5, "tb": "cpu"},
}
CPU_WRAPPER = SYNTH / "designs" / "cpu" / "hy_rv_cpu_synth.sv"


class FlowError(Exception):
    pass


# ---------------------------------------------------------------- environment
def load_kit(name="saed32"):
    kit = json.loads((SYNTH / "kits" / f"{name}.json").read_text())
    root = Path(os.environ.get(kit["root_env"], kit["root_default"]))
    kit["root"] = root
    kit["db_path"] = root / kit["db_dir"]
    kit["liberty_path"] = root / kit["liberty_dir"]
    return kit


def check_kit(kit):
    for corner in ("slow", "fast", "power"):
        db = kit["db_path"] / f"{kit[corner]['library']}.db"
        if not db.is_file():
            raise FlowError(f"Library {db} not found. Set {kit['root_env']} to the SAED32 kit "
                            f"directory (on the lab server it is {kit['root_default']}).")


def tool(name, env):
    path = os.environ.get(env) or shutil.which(name)
    if not path:
        raise FlowError(f"{name} not found. Put it on PATH or set {env}. "
                        "On the lab server, open a new shell so the EDA profile is loaded.")
    return path


def tcl_quote(value):
    text = str(value)
    if re.search(r"[{}\\\s\[\]$\";]", text) or text == "":
        if "{" in text or "}" in text or "\\" in text:
            raise FlowError(f"Unsupported character in Tcl value: {text!r}")
        return "{" + text + "}"
    return text


def write_tcl(path, values):
    lines = ["# Written by synth/flow.py. Edit the make variables, not this file.\n"]
    for key, value in values.items():
        if isinstance(value, (list, tuple)):
            lines.append(f"set {key} [list {' '.join(tcl_quote(v) for v in value)}]\n")
        else:
            lines.append(f"set {key} {tcl_quote(value)}\n")
    path.write_text("".join(lines))


def read_summary(path):
    values = {}
    if path.is_file():
        for line in path.read_text().splitlines():
            if " " in line:
                key, value = line.split(" ", 1)
                values[key] = value.strip()
    return values


def run_tool(command, cwd, log, show=("HYRV_STEP", "HYRV_ERROR", "Error:")):
    """Run an EDA tool, keep its full output in log, echo progress lines."""
    started = time.time()
    with open(log, "w") as out:
        proc = subprocess.Popen(command, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                stdin=subprocess.DEVNULL, text=True, errors="replace")
        for line in proc.stdout:
            out.write(line)
            if line.startswith(show):
                print(f"  [{time.time() - started:6.0f}s] {line.rstrip()}", flush=True)
        status = proc.wait()
    return status, time.time() - started


# ---------------------------------------------------------------- designs/runs
def parse_params(items):
    params = {}
    for item in items or []:
        if not re.fullmatch(r"[A-Za-z_]\w*=\d+", item):
            raise FlowError(f"--param must look like NAME=INTEGER, got {item!r}")
        key, value = item.split("=")
        params[key] = int(value)
    return params


def design_files(spec, args):
    if "files" in spec:
        if getattr(args, "src", None):
            return [Path(f).resolve() for f in args.src]
        return [Path(f) for f in spec["files"]]
    if getattr(args, "src", None):
        raise FlowError("SRC/--src replaces the files of a dot4_mac design; for a CPU use SYNTH_RTL/--rtl-dir")
    rtl_dir = Path(args.rtl_dir).resolve() if getattr(args, "rtl_dir", None) else spec["rtl_dir"]
    filelist = rtl_dir / "filelist.f"
    if not filelist.is_file():
        hint = " Run make lab09-init or make lab10-init first." if "student" in str(rtl_dir) else ""
        raise FlowError(f"{filelist} not found.{hint}")
    files = []
    for line in filelist.read_text().splitlines():
        line = line.split("#", 1)[0].strip()
        if line:
            files.append(rtl_dir / line)
    return files + [CPU_WRAPPER]


def run_name(args):
    if getattr(args, "name", None):
        if not re.fullmatch(r"[A-Za-z0-9][\w.+-]*", args.name):
            raise FlowError("--name must start with a letter or digit and use letters, digits, '.', '_', '+' and '-' only")
        return args.name
    # Your own copy (SRC=student/my_fix.sv) gets its own run: my_fix_2ns.
    parts = [Path(args.src[0]).stem] if getattr(args, "src", None) else [args.design]
    parts += [f"{k}{v}" for k, v in sorted(parse_params(args.param).items())]
    if args.gate_clock:
        parts.append("cg")
    parts.append(f"{period(args):g}ns")
    return "_".join(parts)


def period(args):
    return args.period if args.period else DESIGNS[args.design]["period"]


def run_dir(args):
    return BUILD / run_name(args)


# ---------------------------------------------------------------- synth
def cmd_synth(args):
    kit = load_kit()
    check_kit(kit)
    dc = tool("dc_shell", "DC_SHELL")
    spec = DESIGNS[args.design]
    files = design_files(spec, args)
    for f in files:
        if not f.is_file():
            raise FlowError(f"RTL file {f} not found")
    params = parse_params(args.param)
    run = run_dir(args)
    if run.resolve().parent != BUILD.resolve():
        raise FlowError(f"Run directory {run} is not directly inside {BUILD}")
    if run.exists():
        shutil.rmtree(run)  # formal, sim and power results belong to the old netlist
    work = run / "dc"
    work.mkdir(parents=True)
    write_tcl(work / "config.tcl", {
        "STEPS_DIR": SCRIPTS / "dc", "MAX_CORES": args.cores,
        "DESIGN_TOP": spec["top"], "RTL_FILES": [str(f) for f in files], "DEFINES": ["SYNTHESIS"],
        "PARAMS": ",".join(f"{k}={v}" for k, v in params.items()),
        "CLOCK_PORT": "clk", "RESET_PORT": "rst_n", "CLOCK_PERIOD": period(args), "IO_FRACTION": 0.3,
        "LIB_DIR": kit["db_path"], "LIB_SLOW": kit["slow"]["library"], "LIB_FAST": kit["fast"]["library"],
        "OC_SLOW": kit["slow"]["condition"], "OC_FAST": kit["fast"]["condition"],
        "NAND2_CELL": kit["nand2_cell"], "LOAD_PIN": kit["load_pin"], "DRIVING_CELL": kit["driving_cell"],
        "CLOCK_GATING_CELL": kit["clock_gating_cell"], "DONT_USE": kit["dont_use"],
        "GATE_CLOCK": int(args.gate_clock),
    })
    (run / "run.json").write_text(json.dumps({
        "design": args.design, "top": spec["top"], "params": params, "period_ns": period(args),
        "gate_clock": bool(args.gate_clock), "rtl_files": [str(f) for f in files], "kit": kit["name"],
        "tb": spec["tb"]}, indent=2) + "\n")
    print(f"Synthesizing {args.design} at {period(args):g} ns with {kit['slow']['library']} -> {work}")
    status, seconds = run_tool([dc, "-f", str(SCRIPTS / "dc" / "main.tcl")], work, work / "dc.log")
    summary = read_summary(work / "reports" / "summary.txt")
    if status != 0 or not summary:
        raise FlowError(f"Design Compiler failed (exit {status}); see {work / 'dc.log'}")
    summary["runtime_s"] = f"{seconds:.0f}"
    print_synth_summary(run.name, summary, work)
    problems = synth_problems(summary)
    if problems:
        print("\nCHECK FAILED: " + "; ".join(problems))
        return 1
    return 0


def synth_problems(s):
    problems = []
    if int(s.get("latches", "0")) or int(s.get("rtl_latches", "0")):
        problems.append(f"{s.get('rtl_latches')} latch(es) inferred from RTL, {s.get('latches')} in the netlist "
                        "(reports/rtl.latches.rpt, latches.rpt)")
    if int(s.get("loop_breaking_arcs", "0")) or int(s.get("loop_paths", "0")) or int(s.get("rtl_loop_paths", "0")):
        problems.append(f"combinational loop: {s.get('rtl_loop_paths')} loop path(s) in the RTL, {s.get('loop_paths')} "
                        f"in the netlist, {s.get('loop_breaking_arcs')} timing arc(s) disabled to break them "
                        "(reports/rtl.loops.rpt, loops.rpt, disabled_arcs.rpt). Timing numbers are not valid.")
    if int(s.get("unmapped_cells", "0")):
        problems.append(f"{s['unmapped_cells']} unmapped cell(s)")
    return problems


def fnum(value, digits=3):
    try:
        return f"{float(value):.{digits}f}"
    except (TypeError, ValueError):
        return str(value)


def print_synth_summary(name, s, work):
    area, nand2 = float(s["cell_area_um2"]), float(s["nand2_area_um2"])
    p, wns = float(s["clock_period_ns"]), s.get("setup_wns_ns", "NA")
    rows = [
        ("Top design", s["top"]),
        ("Clock period", f"{p:g} ns ({1000 / p:.0f} MHz)"),
        ("Cell area", f"{area:.1f} um^2 = {area / nand2 / 1000:.2f} kGE (NAND2 = {nand2:g} um^2)"),
        ("  combinational / sequential", f"{fnum(s['combinational_area_um2'], 1)} / {fnum(s['noncombinational_area_um2'], 1)} um^2"),
        ("Cells / flip-flops / latches", f"{s['cells']} / {s['flops']} / {s['latches']} (RTL latches {s['rtl_latches']})"),
        ("Combinational loops", f"{s['rtl_loop_paths']} path(s) in RTL, {s['loop_paths']} in netlist, "
                                f"{s['loop_breaking_arcs']} arc(s) disabled"),
        ("Setup WNS / TNS", f"{fnum(wns)} ns / {fnum(s['setup_tns_ns'])} ns, {s['setup_violating_endpoints']} violating endpoint(s)"),
        ("  worst setup path", f"{s['setup_worst_from']} -> {s['setup_worst_to']}"),
        ("Hold WNS", f"{fnum(s['hold_wns_ns'])} ns, {s['hold_violating_endpoints']} violating endpoint(s)"),
        ("DC runtime", f"{s.get('runtime_s', '?')} s"),
    ]
    if wns != "NA":
        rows.insert(7, ("  period the worst path needs", f"{p - float(wns):.3f} ns (re-synthesize to confirm)"))
    print(f"\n== {name}")
    for key, value in rows:
        print(f"  {key:<30} {value}")
    print(f"  reports: {work / 'reports'}\n  netlist: {work / 'results' / 'design.v'}")


# ---------------------------------------------------------------- formal
def synthesized(args):
    """The run directory of a finished synthesis, its run.json and DC summary."""
    run = run_dir(args)
    meta_path, summary = run / "run.json", read_summary(run / "dc" / "reports" / "summary.txt")
    netlist = run / "dc" / "results" / "design.v"
    if not meta_path.is_file() or not summary or not netlist.is_file():
        raise FlowError(f"No finished synthesis in {run}. Run make synth with the same DESIGN/PERIOD/PARAM first.")
    return run, json.loads(meta_path.read_text()), summary


def cmd_formal(args):
    kit = load_kit()
    check_kit(kit)
    fm = tool("fm_shell", "FM_SHELL")
    run, meta, summary = synthesized(args)
    ref_files = [Path(f).resolve() for f in args.ref] if args.ref else [Path(f) for f in meta["rtl_files"]]
    for f in ref_files:
        if not f.is_file():
            raise FlowError(f"Reference RTL {f} not found")
    suffix = ("_" + "_".join(f.stem for f in ref_files)) if args.ref else ""
    suffix += "" if args.svf else "_nosvf"
    work = run / f"fm{suffix}"
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    write_tcl(work / "config.tcl", {
        "STEPS_DIR": SCRIPTS / "fm", "MAX_CORES": args.cores,
        "LIB_DIR": kit["db_path"], "LIB_SLOW": kit["slow"]["library"], "LIB_FAST": kit["fast"]["library"],
        "REF_FILES": [str(f) for f in ref_files], "DEFINES": ["SYNTHESIS"],
        "DESIGN_TOP": meta["top"], "PARAMS": ",".join(f"{k}={v}" for k, v in meta["params"].items()),
        "IMPL_TOP": summary["top"], "NETLIST": run / "dc" / "results" / "design.v",
        "SVF": (run / "dc" / "results" / "design.svf") if args.svf else "",
        "TIME_LIMIT": args.time_limit or ("0:20:0" if args.svf else "0:2:0"),
    })
    print(f"Formality: {', '.join(f.name for f in ref_files)} (reference) vs {run.name} netlist "
          f"(implementation), SVF {'on' if args.svf else 'off'} -> {work}")
    status, seconds = run_tool([fm, "-f", str(SCRIPTS / "fm" / "main.tcl")], work, work / "fm.log")
    s = read_summary(work / "reports" / "summary.txt")
    if status != 0 or not s:
        raise FlowError(f"Formality failed to run (exit {status}); see {work / 'fm.log'}")
    print(f"\n== {work.relative_to(BUILD)}")
    for key in ("verify_result", "svf", "passing_points", "failing_points", "aborted_points",
                "unverified_points", "unmatched_points", "black_boxes"):
        print(f"  {key.replace('_', ' '):<22} {s[key]}")
    print(f"  {'runtime':<22} {seconds:.0f} s\n  reports: {work / 'reports'}")
    ok = (s["verify_result"] == "SUCCEEDED" and s["failing_points"] == "0" and s["aborted_points"] == "0"
          and s["unverified_points"] == "0" and s["black_boxes"] == "0")
    if not ok:
        print("\nNOT PROVEN EQUIVALENT: see reports/failing.rpt, unmatched.rpt and analyze.rpt, "
              "or open the session in the GUI (Lab 12).")
    return 0 if ok else 1


# ---------------------------------------------------------------- sim
TESTBENCHES = {"dot4": {"module": "tb_dot4_mac", "file": DOT4 / "tb_dot4_mac.sv", "dut": "dut"}}
VERILATOR_WARNINGS = ["-Wno-fatal", "-Wno-lint", "-Wno-style", "-Wno-UNOPTFLAT", "-Wno-LATCH",
                      "-Wno-MULTIDRIVEN", "-Wno-TIMESCALEMOD"]


def cell_models(kit):
    """Zero-delay Verilog models of the kit's cells, generated once per kit."""
    out = BUILD / "cells" / f"{kit['name']}.v"
    liberty = kit["liberty_path"] / f"{kit['slow']['library']}.lib"
    if not out.is_file() or out.stat().st_mtime < (SYNTH / "tools" / "lib2v.py").stat().st_mtime:
        if not liberty.is_file():
            raise FlowError(f"Liberty file {liberty} not found")
        out.parent.mkdir(parents=True, exist_ok=True)
        skips = [arg for pattern in kit["dont_use"] for arg in ("--skip", pattern)]
        subprocess.run([sys.executable, str(SYNTH / "tools" / "lib2v.py"), str(liberty), str(out)] + skips,
                       check=True)
    return out


def build_sim(verilator, level, run, meta, summary, kit, jobs):
    tb = TESTBENCHES[meta["tb"]]
    obj = run / "sim" / f"obj_{level}"
    exe = obj / "sim"
    if level == "gate":
        sources = [cell_models(kit), run / "dc" / "results" / "design.v"]
        defines = [f"-DGATE_TOP={summary['top']}"]
    else:
        sources = [Path(f) for f in meta["rtl_files"]]
        defines = ["-DSYNTHESIS"] + [f"-G{k}={v}" for k, v in meta["params"].items()]
    newest = max(p.stat().st_mtime for p in sources + [tb["file"], SYNTH / "sim" / "sim_main.cpp"])
    if exe.is_file() and exe.stat().st_mtime > newest:
        return exe
    if obj.exists():
        shutil.rmtree(obj)
    obj.mkdir(parents=True)
    (obj / "top.h").write_text(f'#include "V{tb["module"]}.h"\nusing VTop = V{tb["module"]};\n')
    command = [verilator, "--cc", "--exe", "--build", "-j", str(jobs), "--trace", "--timescale", "1ps/1ps",
               "--top-module", tb["module"], "-Mdir", str(obj), "-o", "sim", "-CFLAGS", f"-I{obj}"]
    command += VERILATOR_WARNINGS + defines + [str(s) for s in sources] + [str(tb["file"]), str(SYNTH / "sim" / "sim_main.cpp")]
    print(f"  building the {level}-level simulator (Verilator) ...", flush=True)
    result = subprocess.run(command, cwd=obj, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    (obj / "build.log").write_text(result.stdout)
    if result.returncode != 0 or not exe.is_file():
        tail = "\n".join(result.stdout.splitlines()[-15:])
        raise FlowError(f"Verilator build failed ({level}); see {obj / 'build.log'}\n{tail}")
    return exe


def cmd_sim(args):
    kit = load_kit()
    check_kit(kit)
    verilator = tool("verilator", "VERILATOR")
    run, meta, summary = synthesized(args)
    if meta["tb"] not in TESTBENCHES:
        raise FlowError(f"No gate-level testbench for {meta['design']} yet; use a dot4_mac design.")
    if args.cycles < 10:
        raise FlowError("CYCLES must be at least 10: the activity window would not contain whole operations.")
    work = run / "sim" / args.stimulus
    if work.exists():
        shutil.rmtree(work)  # never convert or report a VCD from an earlier run
    work.mkdir(parents=True)
    period_ps = round(float(meta["period_ns"]) * 1000)
    results = {}
    for level in ("rtl", "gate"):
        exe = build_sim(verilator, level, run, meta, summary, kit, args.jobs)
        vcd = work / f"{level}.vcd"
        command = [str(exe), f"+stimulus={args.stimulus}", f"+cycles={args.cycles}", f"+seed={args.seed}",
                   f"+period_ps={period_ps}"] + ([f"+vcd={vcd}"] if level == "gate" else [])
        started = time.time()
        result = subprocess.run(command, cwd=work, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        (work / f"{level}.log").write_text(result.stdout)
        values = dict(re.findall(r"^HYRV_SIM (\w+) (\S+)", result.stdout, re.M))
        if result.returncode != 0 or values.get("status") != "pass":
            raise FlowError(f"{level}-level simulation failed; see {work / (level + '.log')}")
        values["seconds"] = f"{time.time() - started:.1f}"
        results[level] = values
    match = all(results["rtl"][k] == results["gate"][k] for k in ("acc", "checksum"))
    vcd = work / "gate.vcd"
    saif = work / "gate.saif"
    vcd2saif = tool("vcd2saif", "VCD2SAIF")
    result = subprocess.run([vcd2saif, "-input", str(vcd), "-output", str(saif)], cwd=work,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    (work / "vcd2saif.log").write_text(result.stdout)
    if result.returncode != 0 or not saif.is_file():
        raise FlowError(f"vcd2saif failed; see {work / 'vcd2saif.log'}")
    info = {"stimulus": args.stimulus, "window_cycles": int(results["gate"]["window_cycles"]),
            "operations": int(results["gate"]["operations"]), "period_ns": float(meta["period_ns"]),
            "strip_path": f"TOP/{TESTBENCHES[meta['tb']]['module']}/{TESTBENCHES[meta['tb']]['dut']}",
            "rtl_checksum": results["rtl"]["checksum"], "gate_checksum": results["gate"]["checksum"],
            "match": match, "vcd": str(vcd), "saif": str(saif)}
    (work / "activity.json").write_text(json.dumps(info, indent=2) + "\n")
    mb = lambda p: f"{p.stat().st_size / 1e6:.1f} MB"
    print(f"\n== {work.relative_to(BUILD)}")
    print(f"  stimulus {args.stimulus}: {info['window_cycles']} cycles at {meta['period_ns']} ns, {info['operations']} operations")
    print(f"  RTL  final acc {results['rtl']['acc']}  checksum {results['rtl']['checksum']}  ({results['rtl']['seconds']} s)")
    print(f"  gate final acc {results['gate']['acc']}  checksum {results['gate']['checksum']}  ({results['gate']['seconds']} s)")
    print(f"  gate-level simulation {'MATCHES' if match else 'DOES NOT MATCH'} the RTL (final acc and checksum of every cycle)")
    print(f"  activity: {vcd} ({mb(vcd)}), {saif} ({mb(saif)})")
    return 0 if match else 1


# ---------------------------------------------------------------- power
def cmd_power(args):
    kit = load_kit()
    check_kit(kit)
    pt = tool("pt_shell", "PT_SHELL")
    run, meta, summary = synthesized(args)
    activity_file, info = "", {}
    if args.activity != "vectorless":
        info_path = run / "sim" / args.stimulus / "activity.json"
        if not info_path.is_file():
            raise FlowError(f"No simulation for stimulus {args.stimulus}; run make gatesim STIMULUS={args.stimulus} first.")
        info = json.loads(info_path.read_text())
        if not info["match"]:
            raise FlowError(f"The gate-level simulation of stimulus {args.stimulus} did not match the RTL; fix that first.")
        activity_file = info[args.activity]
    if args.time_based and args.activity != "vcd":
        raise FlowError("Time-based power needs ACTIVITY=vcd (a SAIF file has no time information).")
    case = args.activity + (f"_{args.stimulus}" if info else "") + ("_time" if args.time_based else "")
    if not info and args.toggle_rate != 0.1:
        case += f"_tr{args.toggle_rate:g}"
    work = run / "power" / case
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    write_tcl(work / "config.tcl", {
        "STEPS_DIR": SCRIPTS / "pt", "MAX_CORES": args.cores,
        "LIB_DIR": kit["db_path"], "POWER_LIB": kit["power"]["library"], "LIB_FAST": kit["fast"]["library"],
        "NETLIST": run / "dc" / "results" / "design.v", "SDC": run / "dc" / "results" / "design.sdc",
        "TOP": summary["top"], "CLOCK_PORT": "clk", "RESET_PORT": "rst_n",
        "POWER_MODE": "time_based" if args.time_based else "averaged",
        "ACTIVITY": args.activity, "ACTIVITY_FILE": activity_file, "STRIP_PATH": info.get("strip_path", ""),
        "DEFAULT_TOGGLE": args.toggle_rate, "WAVE_INTERVAL": args.wave_interval or float(meta["period_ns"]),
    })
    print(f"PrimePower: {run.name}, activity {case} -> {work}")
    status, seconds = run_tool([pt, "-f", str(SCRIPTS / "pt" / "main.tcl")], work, work / "pt.log")
    s = read_summary(work / "reports" / "summary.txt")
    if status != 0 or not s:
        raise FlowError(f"PrimePower failed (exit {status}); see {work / 'pt.log'}")
    annotated = annotation(work / "reports" / "annotation.rpt")
    mw = lambda key: float(s[key]) * 1e3
    print(f"\n== {work.relative_to(BUILD)}")
    print(f"  total {mw('total_w'):.4f} mW = internal {mw('internal_w'):.4f} + switching {mw('switching_w'):.4f} "
          f"+ leakage {mw('leakage_w'):.4f} mW")
    if annotated:
        print(f"  annotated from simulation: {annotated}")
    if info:
        seconds_window = info["window_cycles"] * info["period_ns"] * 1e-9
        energy = float(s["total_w"]) * seconds_window
        print(f"  energy over the window {energy * 1e12:.1f} pJ ({info['window_cycles']} cycles)", end="")
        if info["operations"]:
            print(f", {energy * 1e12 / info['operations']:.3f} pJ per operation ({info['operations']} operations)")
        else:
            print()
    if "peak_w" in s:
        csv = power_wave_csv(work / "results" / "power_wave.out", work / "results" / "power_wave.csv")
        print(f"  peak {float(s['peak_w']) * 1e3:.4f} mW at {s.get('peak_time', '?')} ns; power per sample: {csv}")
    print(f"  reports: {work / 'reports'}")
    return 0


def power_wave_csv(out_path, csv_path):
    """PrimePower's waveform (.out: a time line, then '<signal> <value>' lines)
    -> CSV of time_ns,power_mw for the design total (signal 1)."""
    rows, now = [], None
    for line in out_path.read_text().splitlines() if out_path.is_file() else []:
        parts = line.split()
        if not parts or line.startswith((";", ".")):
            continue
        if len(parts) == 1 and parts[0].isdigit():
            now = int(parts[0])
        elif len(parts) == 2 and parts[0] == "1" and now is not None:
            rows.append(f"{now},{float(parts[1]) * 1e3:.6f}")
    csv_path.write_text("time_ns,power_mw\n" + "\n".join(rows) + "\n")
    return csv_path


def annotation(path):
    """'N of M nets (P%)' annotated from the activity file (VCD/SAIF)."""
    text = path.read_text() if path.is_file() else ""
    m = re.search(r"^\s*Nets\s+(\d+)\(([\d.]+)%\).*?\s(\d+)\s*$", text, re.M)
    return f"{m.group(1)} of {m.group(3)} nets ({m.group(2)}%)" if m else ""


# ---------------------------------------------------------------- report
def cmd_report(args):
    runs = sorted(p for p in BUILD.glob("*/dc/reports/summary.txt"))
    if not runs:
        print("No synthesis runs yet (build/synth/*/dc).")
        return 0
    head = f"{'run':<34} {'period':>6} {'area um2':>10} {'kGE':>7} {'flops':>6} {'latch':>5} {'loop':>4} {'WNS ns':>7} {'TNS ns':>8} {'hold':>7}"
    print(head)
    print("-" * len(head))
    for path in runs:
        s = read_summary(path)
        try:
            kge = float(s["cell_area_um2"]) / float(s["nand2_area_um2"]) / 1000
        except (KeyError, ValueError):
            continue
        print(f"{path.parents[2].name:<34} {s['clock_period_ns']:>6} {float(s['cell_area_um2']):>10.1f} {kge:>7.2f} "
              f"{s['flops']:>6} {s['latches']:>5} {s.get('loop_paths', '?'):>4} {fnum(s['setup_wns_ns']):>7} "
              f"{fnum(s['setup_tns_ns']):>8} {fnum(s['hold_wns_ns']):>7}")
    return 0


# ---------------------------------------------------------------- doctor
def cmd_doctor(args):
    """Check the kit, the tools and the license settings; changes nothing."""
    ok = True
    kit = load_kit()
    try:
        check_kit(kit)
        print(f"ok    kit {kit['name']}: {kit['root']}")
    except FlowError as error:
        ok = False
        print(f"FAIL  kit: {error}")
    for name, env, needed_for in [("dc_shell", "DC_SHELL", "make synth (Lab 11)"),
                                  ("fm_shell", "FM_SHELL", "make formal (Lab 12)"),
                                  ("pt_shell", "PT_SHELL", "make power (Lab 13)"),
                                  ("vcd2saif", "VCD2SAIF", "make gatesim (Lab 13)"),
                                  ("verilator", "VERILATOR", "make gatesim (Lab 13)")]:
        path = os.environ.get(env) or shutil.which(name)
        ok &= bool(path)
        print(f"{'ok' if path else 'FAIL':<5} {name:<10} {path or 'not found'}  ({needed_for})")
    lic = os.environ.get("SNPSLMD_LICENSE_FILE") or os.environ.get("LM_LICENSE_FILE")
    ok &= bool(lic)
    print(f"{'ok' if lic else 'FAIL':<5} license   {lic or 'SNPSLMD_LICENSE_FILE is not set'}")
    lc = os.environ.get("SYNOPSYS_LC_ROOT")
    print(f"{'ok' if lc else 'note':<5} SYNOPSYS_LC_ROOT {lc or 'not set: pt_shell prints PT-063 at start-up (harmless here)'}")
    print("All set." if ok else "Not ready: on the lab server, open a new terminal so the EDA profile is loaded.")
    return 0 if ok else 1


# ---------------------------------------------------------------- main
def add_run_arguments(p):
    p.add_argument("--design", default="dot4_mac", choices=sorted(DESIGNS))
    p.add_argument("--period", type=float, help="clock period in ns (default depends on the design)")
    p.add_argument("--param", action="append", help="RTL parameter NAME=VALUE, for example PIPELINE=1")
    p.add_argument("--gate-clock", action="store_true", help="let DC insert clock-gating cells")
    p.add_argument("--rtl-dir", help="RTL directory for the cpu/lab09/lab10 designs")
    p.add_argument("--src", action="append", help="your own RTL file(s) instead of a dot4_mac design's file")
    p.add_argument("--name", help="run name (default: design, parameters and period)")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("synth", help="Design Compiler synthesis and checks (Lab 11)")
    add_run_arguments(p)
    p.add_argument("--cores", type=int, default=4)
    p.set_defaults(func=cmd_synth)
    p = sub.add_parser("formal", help="Formality: RTL versus the synthesized netlist (Lab 12)")
    add_run_arguments(p)
    p.add_argument("--ref", action="append", help="compare this RTL file (instead of the synthesized RTL)")
    p.add_argument("--no-svf", dest="svf", action="store_false", help="ignore DC's guidance file")
    p.add_argument("--time-limit", help="verification time limit h:m:s (default 0:20:0, 0:2:0 without SVF)")
    p.add_argument("--cores", type=int, default=4)
    p.set_defaults(func=cmd_formal)
    p = sub.add_parser("sim", help="RTL and gate-level simulation, activity files (Lab 13)")
    add_run_arguments(p)
    p.add_argument("--stimulus", default="random", choices=["random", "sparse", "zero"])
    p.add_argument("--cycles", type=int, default=2000, help="activity window length in clock cycles")
    p.add_argument("--seed", type=int, default=1)
    p.add_argument("--jobs", type=int, default=8)
    p.set_defaults(func=cmd_sim)
    p = sub.add_parser("power", help="PrimePower gate-level power (Lab 13)")
    add_run_arguments(p)
    p.add_argument("--activity", default="saif", choices=["vectorless", "vcd", "saif"])
    p.add_argument("--stimulus", default="random", choices=["random", "sparse", "zero"])
    p.add_argument("--time-based", action="store_true", help="power over time (needs --activity vcd)")
    p.add_argument("--toggle-rate", type=float, default=0.1, help="vectorless: input toggles per clock cycle")
    p.add_argument("--wave-interval", type=float, default=0.0, help="time-based: sample interval in ns (default: one clock period)")
    p.add_argument("--cores", type=int, default=4)
    p.set_defaults(func=cmd_power)
    p = sub.add_parser("doctor", help="check the kit, tools and license settings")
    p.set_defaults(func=cmd_doctor)
    p = sub.add_parser("report", help="table of all synthesis runs")
    p.set_defaults(func=cmd_report)
    args = parser.parse_args(argv)
    if getattr(args, "period", None) is not None and not 0.1 <= args.period <= 100:
        parser.error("--period must be between 0.1 and 100 ns")
    try:
        return args.func(args)
    except FlowError as error:
        print(f"error: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
