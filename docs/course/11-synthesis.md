# Lab 11 — Logic synthesis and the checks after it

**Goal:** Turn RTL into a gate-level netlist with Synopsys Design Compiler, and learn to read what comes out: timing slack, area in gate equivalents, and the checks for latches and combinational loops.
**Prerequisite:** Lab 01. Labs 09 and 10 for the last step only. You need an account on the lab server (Voyager): the Synopsys tools and the design kit are installed there and are not part of this repository.
**Keep:** The summary table from `make synth-report`, your fixed latch and loop files, and the answers to the checkpoint.

**Reference:** [Expected result](../expected-results.md#lab-11) · [Flow files](../../synth/README.md). Run the exercise yourself and record your own results.

Labs 11–13 take one small design from RTL to a power number:

| Lab | Tool | Question |
|---|---|---|
| 11 (this lab) | Design Compiler (`dc_shell`) | What hardware did my RTL become, how big is it, and how fast can it run? |
| [12](12-formality.md) | Formality (`fm_shell`) | Is that netlist really the same function as my RTL? |
| [13](13-power.md) | Verilator + PrimePower (`pt_shell`) | How much power does it use, given how its signals actually toggle? |

All three use the same example design, `dot4_mac`: the multiply-accumulate datapath
of Lab 10's coprocessor, as a standalone block. At the end of this lab you also
synthesize the lab CPU and your Lab 09/10 CPUs.

## Background: what synthesis does, and how to read its results

Read this section first. The procedure refers back to it by number (S1–S9).

### S1. From RTL to gates

Logic synthesis translates RTL into a netlist of *standard cells*: small, fixed
gates (NAND2, a full adder, a D flip-flop) that a foundry has designed, measured
and described in a library. Design Compiler (DC) does it in three stages:

```text
 RTL (.sv) --analyze/elaborate--> generic netlist (GTECH) --compile--> mapped netlist (.v)
           parse, infer registers   technology-independent   cells from the library,
           and operators            gates and operators      optimized for the constraints
```

1. **Elaborate.** DC reads the RTL and decides which signals are registers. For
   every `always` block it prints an *Inferred memory devices* table: name, width,
   type (`Flip-flop` or `Latch`) and reset. Arithmetic operators (`*`, `+`) stay
   as operators for now.
2. **Map and optimize.** DC picks a cell for every piece of logic. Datapath
   operators get an architecture from the DesignWare library (for example a Booth
   multiplier and a carry-save adder tree). It then resizes cells, restructures
   logic and buffers long nets until the timing constraints are met, or until it
   cannot improve further.
3. **Write.** The result is a structural Verilog netlist: cell instances and
   wires, nothing else.

This is *logical* synthesis. There is no placement and no real wiring yet: wire
delay comes from a statistical wire-load model, and the clock arrives everywhere
at the same instant (an *ideal* clock). Place-and-route comes later and changes
the numbers. Treat every result in these labs as an estimate for comparing design
choices, not as sign-off.

### S2. The standard-cell library

The lab uses the **SAED32** educational design kit from the Synopsys University
Program, regular-threshold (RVT) cells. A library describes each cell in a
Liberty file (`.lib`, compiled to `.db` for the tools):

| What | Example for `NAND2X1_RVT` | Used for |
|---|---|---|
| Function | `Y = (A1*A2)'` | Mapping, and the simulation models in Lab 13 |
| Area | 2.54144 μm² | Area reports and gate equivalents |
| Timing tables | Delay and output transition vs. input transition and output load | Static timing analysis |
| Power tables | Internal energy per transition, leakage per input state | Power analysis (Lab 13) |

The same cells behave differently with process, voltage and temperature (PVT).
A library is characterized at one *corner*. This flow uses two:

| Corner | Library | Used for |
|---|---|---|
| Slow-slow, 0.95 V, 125 °C | `saed32rvt_ss0p95v125c` | Setup checks: is the logic fast enough? |
| Fast-fast, 1.16 V, −40 °C | `saed32rvt_ff1p16vn40c` | Hold checks: is any path too fast? |

The kit also has cells this flow must not use: state-retention flip-flops,
isolation cells, power switches and always-on buffers (they need a power-intent
UPF flow), scan flip-flops (they need a DFT flow), tri-state buffers, and fillers.
`synth/kits/saed32.json` lists them; DC gets them as `set_dont_use`.

### S3. Constraints: telling the tool what "fast enough" means

Without constraints, DC has no reason to make anything fast. The constraints in
`synth/scripts/dc/3_constraints.tcl` describe the block's environment:

| Constraint | Value in this flow | Meaning |
|---|---|---|
| `create_clock` | `PERIOD` (2.0 ns by default) | The clock period every register-to-register path must fit in |
| Setup uncertainty | 5 % of the period | Margin for clock jitter and the skew that clock-tree synthesis will add later |
| Hold uncertainty | 0.05 ns | Margin for the same effects on hold checks |
| Input delay (max) | 30 % of the period | Logic outside the block uses 30 % of the cycle before a signal reaches our input port |
| Input delay (min) | 0.1 ns | The earliest an input can change: the clock-to-Q of the flip-flop that drives it |
| Output delay (max) | 30 % of the period | Logic after our output port needs 30 % of the cycle |
| Driving cell, load | `INVX1_RVT`, 4 inverter inputs | What drives our inputs and what our outputs drive |
| `set_false_path -from rst_n` | — | The asynchronous reset is not timed here; it is synchronized outside |

The 30 % budgets are a common starting assumption when the surrounding logic is
not known. They matter: a path that goes from an input port straight to an output
port gets only 40 % of the period.

### S4. Static timing analysis: paths, arrival, required, slack

DC checks timing statically: it does not simulate. It breaks the design into
*timing paths*. Each starts at a clock pin of a register or at an input port, and
ends at a register's data pin or at an output port. For every path it adds up the
cell and wire delays to get the **arrival time**, and compares it with the
**required time**:

```text
Setup (max delay), at the slow corner — data must arrive before the next edge:
    required = period − setup time of the capturing flip-flop − setup uncertainty
    slack    = required − arrival                     (negative = violation)

Hold (min delay), at the fast corner — data must not change too soon after the same edge:
    required = hold time of the capturing flip-flop + hold uncertainty
    slack    = arrival − required                     (negative = violation)
```

| Term | Meaning |
|---|---|
| **WNS** (worst negative slack) | The smallest slack of any path. Here it is reported even when positive. |
| **TNS** (total negative slack) | Sum of the negative slacks of all failing endpoints: how much work remains |
| Violating endpoints | How many registers or outputs fail |

A setup violation means the clock must be slower (or the logic faster). A hold
violation does not depend on the clock period at all. Before clock-tree synthesis
it is usually fixed later by adding delay, so in this lab hold slack is only
observed. The period a design could run at is roughly `PERIOD − WNS`. Synthesis
works harder when the constraint is tighter, so confirm it by synthesizing again
at that period.

How to read one path of `reports/timing_setup.rpt` (the worst path of
`dot4_mac` at 2.0 ns; `...` marks rows left out here):

```text
  Startpoint: a0_reg[31] (rising edge-triggered flip-flop clocked by clk)
  Endpoint: acc_reg[16]
            (rising edge-triggered flip-flop clocked by clk)
  Point                        Fanout       Cap     Trans      Incr       Path
  -------------------------------------------------------------------------------
  clock clk (rise edge)                                        0.00       0.00
  clock network delay (ideal)                                  0.00       0.00
  a0_reg[31]/CLK (DFFARX1_RVT)                       0.10      0.00       0.00 r
  a0_reg[31]/QN (DFFARX1_RVT)                        0.08      0.19       0.19 r   <- clock to output
  n1414 (net)                    9         5.64                0.00       0.19 r   <- net: fanout, load
  U210/A1 (OR2X1_RVT)                                0.08      0.00       0.19 r
  U210/Y (OR2X1_RVT)                                 0.04      0.08       0.27 r
  ...
  U294/S (FADDX1_RVT)                                0.04      0.15       0.53 f   <- full adders: multiplier
  ...                                                                                  and adder tree
  U705/Y (AO21X2_RVT)                                0.08      0.13       1.59 r
  n1133 (net)                   19        11.68                0.00       1.59 r   <- large fanout
  ...
  acc_reg[16]/D (DFFARX1_RVT)                        0.03      0.00       1.85 r
  data arrival time                                                       1.85

  clock clk (rise edge)                                        2.00       2.00
  clock network delay (ideal)                                  0.00       2.00
  clock uncertainty                                           -0.10       1.90
  acc_reg[16]/CLK (DFFARX1_RVT)                                0.00       1.90 r
  library setup time                                          -0.05       1.85
  data required time                                                      1.85
  -------------------------------------------------------------------------------
  data required time                                                      1.85
  data arrival time                                                      -1.85
  -------------------------------------------------------------------------------
  slack (MET)                                                             0.00
```

Every pin line is one cell input or output. `Incr` is the delay it adds (ns) and
`Path` the running total. The `r`/`f` marks a rising or falling transition.
`Trans` is the transition time at the pin (ns). A net line gives its fanout and
its load in fF (`Cap`). The flow asks for these columns because a slow
transition or a heavily loaded net explains many slow cells. The slack is exactly
0.00: DC made the design no faster than it had to.

### S5. Area and gate equivalents

The area report adds up the `area` of every cell, in μm². That number only means
something within one library. To compare designs across processes, divide by the
area of the smallest two-input NAND gate: the result is in **gate equivalents**
(GE). In this kit `NAND2X1_RVT` = 2.54144 μm², so 1 kGE ≈ 2,541 μm². The report
also splits the area into combinational and sequential (non-combinational) cells,
and into buffers and inverters. `reports/area_hier.rpt` gives it per module of
the RTL hierarchy, which is how you find out what a feature costs.

### S6. Latches: how they get in, and why they are a problem

A flip-flop changes only at a clock edge. A **latch** is transparent: while its
enable is active, its output follows its input. In RTL a latch appears when a
combinational block does not assign a signal on every path:

```systemverilog
always_comb begin
    if (c1)      acc_next = '0;
    else if (v1) acc_next = acc + sum;
    // no else: when c1 = v1 = 0, acc_next must keep its old value -> latch
end
```

`always_comb` states the intent, but it does not prevent the latch: tools only
warn. In a flip-flop design a latch is almost always a bug. Its timing depends
on its enable signal, which static timing analysis handles only with special
rules (time borrowing). Its enable is ordinary logic, so it can glitch. It also
complicates test insertion. The flow counts latches twice: in the generic design
(`all_registers -level_sensitive` after elaborate, `reports/rtl.latches.rpt`) and
in the mapped netlist (`reports/latches.rpt`). The *Inferred memory devices*
table in `dc.log` shows the line number.

### S7. Combinational loops

A **combinational loop** is a path from a gate's output back to its own input
with no register in between. It is either an oscillator or a hidden memory
element. Neither belongs in synchronous logic. A typical cause is one wrong signal name:

```systemverilog
assign acc_next = c1 ? '0 : acc_sum;
assign acc_sum  = v1 ? acc_next + sum : acc;   // acc_next instead of acc
```

Static timing analysis cannot time a cycle, so DC *breaks* it by disabling a
timing arc of one cell in the loop (warning OPT-314, flag `l` or `L` in
`report_disable_timing`). Every path through that arc then disappears from the
timing reports, so **the timing numbers of a design with a loop are wrong, and
usually look too good**. The flow reports loop paths before compile
(`reports/rtl.loops.rpt`) and after (`reports/loops.rpt`), and the disabled arcs
(`reports/disabled_arcs.rpt`).

### S8. The other checks

| Report | What to look for |
|---|---|
| `rtl.check_design.rpt`, `check_design.rpt` | Unconnected or multiply driven nets, inputs with no load, cells that drive nothing. Some warnings are harmless (an unused generic cell before compile); read them anyway. |
| `rtl.check_timing.rpt`, `check_timing.rpt` | Unconstrained endpoints (a register no clock reaches), inputs without input delay, loops |
| `violators.rpt` | Every constraint that is not met: setup, hold, max transition, max capacitance |
| `qor.rpt` | One-page quality summary: path groups, levels of logic, cell counts, run time |
| `reference.rpt` | Which cells were used, how many, and their total area |
| `power_dc.rpt` | DC's own power guess with default switching activity (Lab 13 does better) |

### S9. The flow in this repository

`make synth` runs `synth/flow.py`, which writes the run's settings to
`build/synth/<run>/dc/config.tcl` and runs seven short scripts in
`synth/scripts/dc/`:

| Step | Script | Does |
|---|---|---|
| 1 | `1_setup.tcl` | Libraries, `dont_use`, opens the SVF guidance file for Lab 12 |
| 2 | `2_read.tcl` | `analyze`, `elaborate`, `link` |
| 3 | `3_constraints.tcl` | Operating conditions, clock, input/output budgets (S3) |
| 4 | `4_check_rtl.tcl` | check_design, latches and loops on the generic design |
| 5 | `5_compile.tcl` | `compile_ultra` (optionally with clock gating, Lab 13) |
| 6 | `6_report.tcl` | All reports and `reports/summary.txt` |
| 7 | `7_write.tcl` | Netlist `results/design.v`, `design.sdc`, `design.ddc`, `design.svf` |

The run name is built from the design, parameters and period, for example
`build/synth/dot4_mac_2ns`. The scripts are meant to be read. To go through them
by hand, `cd` into the run's `dc` directory, start `dc_shell`, and type
`source config.tcl`, then `source $STEPS_DIR/1_setup.tcl` and so on.

## Procedure

## 0. Check the tools

On the lab server, in a new terminal:

```bash
cd ~/rv-lab
git pull
make eda-doctor
```

Every line must say `ok` and the last line `All set.` If a line says `FAIL`,
ask your TA. Do not copy the tools or the kit to another machine: they are
licensed to the course.

## 1. Read the design before you synthesize it

Open `synth/designs/dot4_mac/dot4_mac.sv`. Draw its block diagram: input
registers, four 8×8 multipliers, the adder tree, the accumulator. Then predict:

- How many flip-flops? (Count the bits of `v0`, `c0`, `a0`, `b0` and `acc`.)
- Which path will be the longest?
- Should there be any latch?

## 2. Synthesize at 2.0 ns

```bash
make synth
```

It takes about a minute. The command prints a summary:

```text
== dot4_mac_2ns
  Top design                     dot4_mac
  Clock period                   2 ns (500 MHz)
  Cell area                      3896.8 um^2 = 1.53 kGE (NAND2 = 2.54144 um^2)
    combinational / sequential   3199.4 / 697.4 um^2
  Cells / flip-flops / latches   1206 / 98 / 0 (RTL latches 0)
  Combinational loops            0 path(s) in RTL, 0 in netlist, 0 arc(s) disabled
  Setup WNS / TNS                0.002 ns / 0.000 ns, 0 violating endpoint(s)
    period the worst path needs  1.998 ns (re-synthesize to confirm)
    worst setup path             a0_reg[31]/CLK -> acc_reg[16]/D
  Hold WNS                       0.060 ns, 0 violating endpoint(s)
```

Your numbers can differ slightly. Compare the flip-flop count with your
prediction. Then find the same facts in the reports under
`build/synth/dot4_mac_2ns/dc/reports/`:

1. In `dc.log` (one level up), find the *Inferred memory devices* table. Which
   registers did DC infer, with which reset?
2. In `timing_setup.rpt`, follow the worst path cell by cell. Where does most of
   the delay go: the multiplier, the adder tree or the accumulator adder?
3. In `area.rpt`, note combinational, sequential and buffer/inverter area. Why
   is the sequential area about 7 μm² per flip-flop? (Look up `DFFARX1_RVT` in
   `reference.rpt`.)
4. In `timing_hold.rpt`, which path has the smallest hold slack, and why is it
   short?

## 3. Find the fastest clock

Ask for more than the design can do:

```bash
make synth PERIOD=1.5
```

WNS becomes negative (about −0.39 ns) with 26 violating endpoints, and DC still
writes a netlist. A synthesis run "finishing" does not mean the design meets
timing. Now search for the shortest period with WNS ≥ 0: try 1.9, 1.8, …, and
compare the runs:

```bash
make synth-report
```

Record period, area and WNS for each run. Does the area change when the
constraint gets tighter? Why?

## 4. Pipeline it

`dot4_mac` has a parameter that adds a register after the multipliers:

```bash
make synth PARAM=PIPELINE=1 PERIOD=1.5
```

It meets 1.5 ns (667 MHz). Fill in this table and explain each row:

| | `dot4_mac` @2.0 ns | `PIPELINE=1` @1.5 ns |
|---|---|---|
| Area (kGE) | | |
| Flip-flops | | |
| Latency (cycles from input to `acc`) | 2 | 3 |
| Operations per second | | |

## 5. Expected failure: a latch

`synth/designs/dot4_mac/bugs/dot4_mac_latch.sv` is the same design with the
accumulator written as next-state logic plus a register, and one mistake.

```bash
make synth DESIGN=dot4_mac_latch
```

The run ends with `CHECK FAILED: 32 latch(es) inferred from RTL, 32 in the
netlist`. This failure is the intended observation. Find the latches in
`build/synth/dot4_mac_latch_2ns/dc/reports/rtl.latches.rpt` and in the
*Inferred memory devices* table of `dc.log` (type `Latch`, with a line number).
Explain with S6 why they were inferred.

Fix it in your own copy and synthesize the copy:

```bash
cp synth/designs/dot4_mac/bugs/dot4_mac_latch.sv student/dot4_mac_latch_fixed.sv
# edit student/dot4_mac_latch_fixed.sv
make synth SRC=student/dot4_mac_latch_fixed.sv
```

The run is called `dot4_mac_latch_fixed_2ns`. It must report 0 latches and 98
flip-flops.

## 6. Expected failure: a combinational loop

```bash
make synth DESIGN=dot4_mac_loop
```

The run fails with `combinational loop: … loop path(s) in the RTL, … in the
netlist, 32 timing arc(s) disabled`. Now look at its timing summary: WNS is
about **+0.7 ns**, much better than the correct design. Explain with S7 why that
number is meaningless. Read one loop in `reports/loops.rpt`
(startpoint = endpoint) and one disabled arc in `reports/disabled_arcs.rpt`.
Find the wrong signal name, fix it in `student/dot4_mac_loop_fixed.sv`, and run
`make synth SRC=student/dot4_mac_loop_fixed.sv` until there is no loop.

## 7. Synthesize a CPU

The same flow synthesizes the lab CPU (the `teaching_cpu` of `rtl/`, without the
memory and the testbench; see `synth/designs/cpu/hy_rv_cpu_synth.sv`):

```bash
make synth DESIGN=cpu            # 4.5 ns by default; about 2 minutes
```

Expect about 21.5 kGE and about 2,100 flip-flops. Open `reports/area_hier.rpt`. Which modules are
largest? Which path is the worst, and where does it end? (Hint: an output port.
Remember the 30 % output budget of S3.)

If you finished Labs 09 and 10, synthesize your own CPUs the same way:

```bash
make synth DESIGN=lab09          # your student/lab09/rtl
make synth DESIGN=lab10          # your student/lab10/rtl
make synth-report
```

Fill in this table and compare it with the speedups you measured in Labs 09 and 10:

| CPU @4.5 ns | Area (kGE) | Δ area vs. base | Flip-flops | WNS |
|---|---|---|---|---|
| Base (`cpu`) | | — | | |
| Lab 09 (XDOT4) | | | | |
| Lab 10 (XACC) | | | | |

## Checkpoint

- State the clock period, area in kGE and flip-flop count of `dot4_mac` at
  2.0 ns, and the worst setup path.
- Give the shortest period you found without pipelining, and with it.
- Explain why a run that finishes with negative WNS still writes a netlist, and
  what you would do next.
- Show the line you changed in each bug variant, and explain why the loop
  variant's timing looked better than the correct design's.
- From the CPU table: is XDOT4 or the XACC coprocessor cheaper in area? Combine
  with your Lab 09/10 speedups into one sentence about cost and benefit.
