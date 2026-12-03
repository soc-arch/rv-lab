# RTL to gates: synthesis, equivalence and power (Labs 11–13)

This directory holds the flow that Labs 11–13 use: Synopsys Design Compiler for
synthesis and its checks, Formality for RTL-versus-netlist equivalence, and
PrimePower for gate-level power from a Verilator gate-level simulation. Nothing
here changes `rtl/` or any Lab 01–10 command.

It needs the Synopsys tools, a license and the Synopsys **SAED32** educational
design kit. The kit is for teaching use only and is **not** in this repository.
On the laboratory server, staff provide all three. The result is a **logic
synthesis estimate** (wire-load models, ideal clock, one corner). It is not
signoff and not the area, timing or power of a chip.

| Path | Contents |
|---|---|
| `flow.py` | Driver: `doctor`, `synth`, `formal`, `sim`, `power`, `report`. The `make` targets call it. |
| `kits/saed32.json` | Kit description: libraries and corners, NAND2 cell for gate equivalents, `dont_use` list |
| `scripts/dc/` | Design Compiler, steps `1_setup` … `7_write` |
| `scripts/fm/` | Formality, steps `1_setup` … `5_verify` |
| `scripts/pt/` | PrimePower, steps `1_setup` … `4_power` |
| `designs/dot4_mac/` | Example design (`dot4_mac.sv`), its testbench, and `bugs/` (latch, combinational loop, changed RTL) |
| `designs/cpu/` | Synthesis wrapper of the lab CPU (preset `ant_j0`), also used for your Lab 09/10 CPU |
| `sim/sim_main.cpp` | Verilator driver of the RTL and gate-level simulations |
| `tools/lib2v.py` | Generates zero-delay simulation models of the cells from the kit's Liberty file |

## Commands

```bash
make eda-doctor                       # kit, tools, license
make synth   [DESIGN=] [PERIOD=] [PARAM=NAME=VALUE] [GATE_CLOCK=1] [SRC=file.sv]
make formal  [same options] [REF=file.sv] [NO_SVF=1]
make gatesim [same options] [STIMULUS=random|sparse|zero] [CYCLES=2000]
make power   [same options] [ACTIVITY=saif|vcd|vectorless] [STIMULUS=] [TIME_BASED=1] [TOGGLE_RATE=0.1]
make synth-report                     # one table of all synthesis runs
make synth-unit-test                  # tool-free checks of the flow itself
```

| `DESIGN=` | RTL | Default `PERIOD` |
|---|---|---|
| `dot4_mac` (default) | `designs/dot4_mac/dot4_mac.sv` | 2.0 ns |
| `dot4_mac_latch`, `dot4_mac_loop` | the files in `designs/dot4_mac/bugs/` | 2.0 ns |
| `cpu` | `rtl/` | 4.5 ns |
| `lab09`, `lab10` | `student/lab09/rtl`, `student/lab10/rtl` (or `SYNTH_RTL=dir`) | 4.5 ns |

`SRC=` replaces the RTL of a `dot4_mac` design with your own file(s), for example
your corrected latch design. `formal`, `gatesim` and `power` use the synthesis run
with the same `DESIGN`, `PERIOD`, `PARAM`, `GATE_CLOCK` and `SRC`. `gatesim` and
`power` support only the `dot4_mac` designs, which have a testbench.

## Results

Every run has its own directory `build/synth/<run>`, named after the design (or
the `SRC` file), the parameters, `_cg` for clock gating, and the period, for
example `dot4_mac_PIPELINE1_cg_1.5ns`.

| Directory | Contents |
|---|---|
| `dc/` | `dc.log`; `reports/*.rpt` and `reports/summary.txt`; `results/design.{v,ddc,sdc,svf}` |
| `fm/` (`fm_<ref>`, `fm_nosvf`) | `fm.log`; `reports/*.rpt` and `summary.txt`; `results/fm_session.fss` |
| `sim/<stimulus>/` | `gate.vcd`, `gate.saif`, `activity.json`, the two simulator logs |
| `power/<activity>_<stimulus>[_time]` | `pt.log`; `reports/*.rpt` and `summary.txt`; `results/power_wave.csv` (time-based) |

`summary.txt` holds the numbers that the `make` targets print, as `key value`
lines. `synth` fails if the netlist has a latch, a combinational loop or an
unmapped cell; `formal` fails unless every compare point passes and there is no
black box; `gatesim` fails if the gate-level checksum differs from the RTL.

To run a tool by hand, `cd` into the run's tool directory, start the tool and
`source config.tcl`, then source the steps one by one (`$STEPS_DIR/1_setup.tcl`,
…). `config.tcl` holds every setting the flow chose for that run.

## Settings

| Variable | Default | Meaning |
|---|---|---|
| `SAED32_DIR` | `/data/pdk/SAED32_EDK` | Root of the SAED32 kit |
| `DC_SHELL`, `FM_SHELL`, `PT_SHELL` | on `PATH` | Tool executables |
| `SNPSLMD_LICENSE_FILE` | from the environment | Synopsys license servers |
| `SYNOPSYS_LC_ROOT` | from the environment | Library Compiler, needed by PrimePower to read the kit's `.db` files without a warning |

The constraints are in `scripts/dc/3_constraints.tcl`: one clock on `clk` with 5 %
uncertainty, input and output delays of 30 % of the period, a driving cell and a
load from the kit, and the reset excluded from timing. The slow corner
(`ss0p95v125c`) is used for setup, area and power, and the fast corner
(`ff1p16vn40c`) for hold.
