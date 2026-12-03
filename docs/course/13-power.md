# Lab 13 — Gate-level power from simulated activity (VCD and SAIF)

**Goal:** Estimate the power of the synthesized netlist with Synopsys PrimePower, using switching activity from a gate-level simulation (VCD and SAIF annotation). See how strongly power depends on the data, and what clock gating saves.
**Prerequisite:** Lab 11 section 2 (`dot4_mac_2ns`); Lab 12 section 1 is recommended. Lab server account.
**Keep:** The power and energy table of sections 2–6, one annotation report, and the answers to the checkpoint.

**Reference:** [Expected result](../expected-results.md#lab-13) · [Flow files](../../synth/README.md). Run the exercise yourself and record your own results.

## Background: where the power goes, and where activity comes from

Read this section first. The procedure refers back to it by number (P1–P9).

### P1. Three components

PrimePower reports the power of every cell in three parts:

| Component | Physical cause | Depends on |
|---|---|---|
| **Switching** (net) power | Charging and discharging the capacitance of the nets and pins a cell drives: ½·C·V² per transition | Toggle rate × load capacitance × V² |
| **Internal** power | Inside the cell: short-circuit current during a transition, and internal nodes | Toggle rate × input transition time; the Liberty power tables |
| **Leakage** power | Current through transistors that are off | Cell type, voltage, temperature, and the logic state of its inputs; not on toggling |

Switching and internal power together are *dynamic* power: zero if nothing
toggles. Each transition of a node with capacitance `C` costs `½ · C · V²`, so its
switching power is `½ · α · C · V² · f`, where `f` is the clock frequency and `α`
the activity factor: transitions of the node per clock cycle. A clock has `α = 2`
(it rises and falls every cycle); a data bit that changes in one cycle out of ten
has `α = 0.1`.

PrimePower groups the cells as `clock_network`, `register`, `combinational`, and
so on. Here the clock network is ideal (no clock-tree buffers yet), so its row
holds only the power of the flip-flops' clock pins. After clock-tree synthesis it
would be much larger.

### P2. Switching activity is the unknown

Everything else comes from the netlist and the library. Activity comes from what
the design is doing. Two numbers describe it for each net:

| | Definition | Example |
|---|---|---|
| Toggle rate (TR) | Transitions per unit time | A clock at 500 MHz: 1 toggle/ns |
| Static probability (SP) | Fraction of time the net is 1 | A clock: 0.5 |

A multiplier fed with random data toggles on almost every cycle. The same
multiplier fed with zeros does not toggle at all. A power number without a
statement of the activity behind it means little.

### P3. Where activity can come from

| Source | How | Accuracy | Used in this lab |
|---|---|---|---|
| **Vectorless** | Assume a toggle rate and probability at the inputs; the tool propagates them through the logic | Rough. Propagation through registers and correlated signals is a guess. | Section 3, as a contrast |
| RTL simulation | SAIF from the RTL; registers mapped to the netlist by name | Registers exact; combinational nets propagated | No |
| **Gate-level simulation** | VCD or SAIF of every net of the netlist | Best before layout (zero-delay: see P7) | Yes |

### P4. VCD and SAIF

Both files come from the same simulation:

```text
VCD (value change dump): every change of every net, with a time stamp (format)
  #36000              <- time (ps)
  1%                  <- net with id '%' becomes 1
  b1011... '          <- a bus value
SAIF (switching activity interchange format): per net, totals over the window
  (DURATION 4000000)  <- window length (ps): 2,000 cycles of 2 ns
  (acc\[16\]
    (T0 1868000) (T1 2132000) (TX 0)    <- time at 0, at 1, unknown
    (TC 239) (IG 0)                     <- toggle count, glitch count
  )
```

| | VCD | SAIF |
|---|---|---|
| Size (2,000 cycles of `dot4_mac`) | about 5 MB | about 0.2 MB |
| Averaged power | Yes | Yes |
| Power over time, peaks | Yes | No: there is no time information |

`vcd2saif` turns a VCD into a SAIF. For averaged power the two give the same answer.

### P5. Annotation

The simulation saw the netlist inside a testbench. In the VCD the netlist's nets
are under `TOP/tb_dot4_mac/dut`. `read_vcd -strip_path TOP/tb_dot4_mac/dut`
(or `read_saif`) removes that prefix so the names match the netlist. Every net
that matches is *annotated*. Every other net gets a propagated or default
activity. `reports/annotation.rpt` gives the counts. This lab's flow should
annotate 100 % of the nets. If it annotated much less, the strip path or the
names would be wrong, and the result would be mostly a vectorless guess.

### P6. Averaged and time-based power

*Averaged* mode gives one number per cell over the whole activity window.
*Time-based* mode (VCD only) computes power at every time step and reports the
**peak**. The power-supply network and the voltage drop across it are designed
for the peak, not the average. The flow samples the total power once per clock
cycle and writes it to `results/power_wave.csv`.

### P7. The gate-level simulation in this lab

The SAED32 kit has no simulation models for its cells, so `synth/tools/lib2v.py`
generates them from the Liberty file: every cell's `function`, flip-flop and
latch definition becomes a few lines of Verilog. `make gatesim` then builds two
Verilator simulators from the same testbench
(`synth/designs/dot4_mac/tb_dot4_mac.sv`). One uses the RTL, the other the
netlist. It runs both and compares the final `acc` and a checksum of `acc` over
every cycle (a rotating XOR), so the gate-level run is also a functional check of
the netlist.

The models are **zero-delay** and two-state. Every net changes at most once per
clock edge, so glitches (and the power they cost) are not counted. Simulating
with cell delays (SDF) would need an event-driven simulator. The VCD is written
with real time stamps at the synthesis clock period: PrimePower turns toggle
counts into rates with them. The file covers only the measurement window, after
reset and warm-up.

The testbench has three stimuli (`STIMULUS=`):

| Stimulus | Inputs |
|---|---|
| `random` | A new random operand pair every cycle (the worst case for the datapath) |
| `sparse` | A new pair on about 1 cycle in 8; otherwise `in_valid=0` and the inputs hold |
| `zero` | `in_valid=1` every cycle, but all operands are 0 |

### P8. Energy per operation

Power alone hides how much work was done. The flow also prints
`energy = power × window time` and divides it by the number of operations (input
pairs accepted) in the window. An idle cycle still costs energy: the clock pins
of all flip-flops toggle, and leakage never stops. **Clock gating** removes the
first part: an integrated clock-gating cell (a latch and an AND gate,
`CGLPPRX2_RVT`) stops the clock of a register group while its enable is 0. DC
inserts them for registers that load only under an enable (`GATE_CLOCK=1`).

### P9. Limits of these numbers

No wires (a wire-load model guesses their capacitance), an ideal clock (no
clock-tree power), zero-delay activity (no glitch power), and one corner
(slow-slow at 125 °C, which makes leakage large). Use them to compare designs and
workloads under the same assumptions. They are not the power of a chip.

The power scripts are in `synth/scripts/pt/`: `1_setup` (power analysis mode,
libraries), `2_read` (netlist, link, DC's SDC for the clock), `3_activity`
(vectorless, VCD or SAIF), `4_power` (`update_power`, reports, summary). By hand:
`cd` into the run's `power/<case>` directory, start `pt_shell`,
`source config.tcl`, then each step.

## Procedure

## 1. Simulate the netlist

```bash
make gatesim                     # STIMULUS=random, 2,000 cycles
```

The first run generates the cell models and builds both simulators (about a
minute):

```text
== dot4_mac_2ns/sim/random
  stimulus random: 2000 cycles at 2.0 ns, 2000 operations
  RTL  final acc 0xfffdcb64  checksum 0x9d4b5097
  gate final acc 0xfffdcb64  checksum 0x9d4b5097
  gate-level simulation MATCHES the RTL (final acc and checksum of every cycle)
  activity: .../sim/random/gate.vcd (5.0 MB), .../sim/random/gate.saif (0.2 MB)
```

Open `gate.saif` and find the entries of `acc\[16\]` and of `clk`. Check that
`T0 + T1 + TX` equals `DURATION`, and compare the clock's `TC` with the number of
cycles. What toggle rate (toggles per cycle) does `acc\[16\]` have, and what
static probability?

## 2. Power from the SAIF

```bash
make power                       # ACTIVITY=saif, STIMULUS=random
```

```text
== dot4_mac_2ns/power/saif_random
  total 1.3150 mW = internal 0.9018 + switching 0.2036 + leakage 0.2096 mW
  annotated from simulation: 1562 of 1562 nets (100.00%)
  energy over the window 5260.0 pJ (2000 cycles), 2.630 pJ per operation (2000 operations)
```

In `build/synth/dot4_mac_2ns/power/saif_random/reports/`:

1. `power.rpt`: what share is `clock_network`, `register`, `combinational`?
2. `power_cells.rpt`: which cells use the most? Why are they flip-flops?
3. `annotation.rpt`: confirm the 100 %.

## 3. VCD and vectorless

```bash
make power ACTIVITY=vcd
make power ACTIVITY=vectorless
```

The VCD gives the same total as the SAIF. Why? The vectorless run assumes every
input toggles in 10 % of the cycles and gives about half of the real number.
Which assumption is wrong for the `random` stimulus? Guess again with
`make power ACTIVITY=vectorless TOGGLE_RATE=0.5` (the run is
`power/vectorless_tr0.5`). Does a better guess at the inputs fix everything?

## 4. Power over time

```bash
make power ACTIVITY=vcd TIME_BASED=1
```

The summary adds the peak (about 1.58 mW, against an average of about 1.34 mW).
`results/power_wave.csv` has one sample per clock cycle. Plot it with any
spreadsheet. Is the power flat? Where is the peak?

The average here is about 2 % above the 1.3150 mW of section 2, all of it
internal power. Averaged mode computes each cell from the average toggle rate and
static probability of its nets. Time-based mode evaluates every transition with
the actual states of the other pins at that moment. Where a cell's internal power
depends on those states, the two methods differ slightly.

## 5. Data decides the power

Repeat sections 1–2 with the other stimuli:

```bash
make gatesim STIMULUS=sparse && make power STIMULUS=sparse
make gatesim STIMULUS=zero   && make power STIMULUS=zero
```

| Stimulus | Total (mW) | Internal | Switching | Leakage | Operations | pJ per operation |
|---|---|---|---|---|---|---|
| random | | | | | | |
| sparse | | | | | | |
| zero | | | | | | |

Explain the `zero` row: where does its dynamic power come from, and why is even
its leakage lower? Explain also why `sparse` costs several times more energy per
operation than `random`.

## 6. Clock gating

Synthesize, prove and measure a clock-gated version:

```bash
make synth  GATE_CLOCK=1
make formal GATE_CLOCK=1
make gatesim GATE_CLOCK=1 STIMULUS=sparse && make power GATE_CLOCK=1 STIMULUS=sparse
make gatesim GATE_CLOCK=1 STIMULUS=random && make power GATE_CLOCK=1 STIMULUS=random
```

Find the clock-gating cells in `build/synth/dot4_mac_cg_2ns/dc/results/design.v`
(`CGLPP`). Which registers does each one gate? Complete the comparison:

| | No gating | `GATE_CLOCK=1` |
|---|---|---|
| Area (μm²) | | |
| Power, sparse (mW) | | |
| Power, random (mW) | | |

Why does clock gating save much more for `sparse` than for `random`? Why is the
gated design also smaller?

## 7. (Optional) Faster is not free

Measure the pipelined design of Lab 11 section 4 at its own clock:

```bash
make gatesim PARAM=PIPELINE=1 PERIOD=1.5 && make power PARAM=PIPELINE=1 PERIOD=1.5
```

Compare its energy per operation with `dot4_mac` at 2.0 ns. Which costs less
energy for the same 2,000 operations, and why?

## Checkpoint

- Give power and energy per operation for the three stimuli, with the activity
  source and annotation percentage you used.
- Explain the difference between the SAIF/VCD result and the vectorless result.
- Give the average and peak power of section 4, and why the peak matters.
- State the clock-gating saving for `sparse` and `random`, with your explanation.
- Name two effects these numbers leave out (P9) and whether each would raise or
  lower the real power.
