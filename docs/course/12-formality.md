# Lab 12 — Prove the netlist equals the RTL (Formality)

**Goal:** Use Synopsys Formality to prove that the netlist from Lab 11 implements exactly the function of the RTL, learn why the synthesis guidance file (SVF) matters, and locate a real difference from Formality's reports.
**Prerequisite:** Lab 11 sections 2 and 7 (the `dot4_mac_2ns` and `cpu_4.5ns` runs). Lab server account.
**Keep:** The verification summaries of sections 1–4, the line you found in section 3, and the answers to the checkpoint.

**Reference:** [Expected result](../expected-results.md#lab-12) · [Flow files](../../synth/README.md). Run the exercise yourself and record your own results.

## Background: equivalence checking

Read this section first. The procedure refers back to it by number (E1–E8).

### E1. Why check what a tool produced?

Synthesis rewrote your design completely. It removed registers it proved
constant, merged duplicates, inverted flip-flop outputs, restructured the
multipliers and renamed everything. Most problems found at this point are not
tool bugs. They come from the setup: a wrong define, a parameter that was not
passed, an unconnected port, RTL that simulates differently from how it
synthesizes (`x` assignments, incomplete sensitivity lists), or a netlist that
someone edited by hand (an *ECO*, engineering change order). The check after
synthesis, and after every later netlist change, is **formal equivalence
checking**: a proof, not a test.

### E2. Simulation versus equivalence checking

| | Simulation (Labs 01–10, 13) | Equivalence checking (this lab) |
|---|---|---|
| Question | Does the design behave correctly for these inputs? | Do two designs behave identically for *all* inputs? |
| Inputs needed | A testbench and stimulus | None: both designs |
| Answer | Pass for the cases you ran | Equivalent, or a counterexample |
| Finds a bug in the RTL itself | Yes | No: a wrong RTL and its netlist are "equivalent" |

Equivalence checking does not replace simulation: it moves the trust you built in
the RTL down to the gates.

### E3. Reference, implementation, compare points

Formality reads two designs into two *containers*: the **reference** `r` (here
the RTL) and the **implementation** `i` (the netlist). It does not prove the
whole sequential behavior at once. It cuts both designs at the registers into
pieces of combinational logic, and checks that matching pieces compute the same
function. The places where it compares are the **compare points**:

- every primary output,
- the data input of every register (flip-flop or latch),
- every input of a black box (a module with no contents).

Each compare point has a *logic cone*: all the logic that feeds it, back to
registers and primary inputs. For `dot4_mac`, 98 flip-flops + 32 outputs (`acc`)
make 130 compare points.

### E4. Matching

Before proving anything, Formality must pair each reference compare point with
its implementation partner. It uses names first: `acc_reg[16]` in the RTL
becomes `acc_reg_16_` after `change_names`. Then it uses signature analysis:
which inputs feed a point, and how it responds to simulation patterns. The SVF
file (E6) gives it hints as well. Points without a partner are **unmatched**:

| Unmatched point | Usually means |
|---|---|
| Reference register with no implementation partner, and it is constant | Synthesis removed a register that never changes. Harmless: Formality reports it as constant (`LAT0X`, `DFF0X`). |
| Reference register with no partner, not constant | Missing logic or a name that could not be matched: investigate |
| Implementation point with no partner | Logic that the RTL does not have: investigate |

### E5. Verification results

Each matched pair is then proven:

| Status | Meaning |
|---|---|
| Passing | Proven equal for all input values |
| Failing | A counterexample exists: input values for which the two cones differ |
| Aborted | Too hard: the solver gave up (typically big multipliers without guidance) |
| Unverified | Not tried: time limit or failing-point limit reached |

The verdict is *SUCCEEDED* only if every compare point passes. This flow reports
the counts in `reports/summary.txt` and fails if anything fails, aborts or stays
unverified, or if there is a black box.

### E6. The SVF guidance file

DC writes `results/design.svf` while it works (Lab 11, step 1 of the flow). It
records what DC changed on purpose: renamed objects, constant registers it
removed, registers it merged, outputs it inverted, and the architecture it chose
for each datapath operator. In `dc.log` you will find:

```text
Information: Sequential output inversion is enabled.  SVF file must be used for formal verification. (OPT-1208)
```

Formality reads the SVF before the designs (`set_svf`) and uses each record only
after checking it independently. `reports/guidance.rpt` shows how many records it
accepted or rejected. Without the SVF, matching gets harder. Proving a
multiplier against an arbitrary gate structure is also hard for a solver.

### E7. Settings that make a check meaningful

The scripts in `synth/scripts/fm/` set four things:

| Setting | Why |
|---|---|
| `synopsys_auto_setup true` | Interpret the RTL the way DC did (for example `x` assignments as don't-care where DC used them so) |
| `hdlin_unresolved_modules error` | A missing module must stop the run, not become a black box that hides its logic |
| `verification_set_undriven_signals BINARY:X` | An undriven signal is unknown, not a convenient constant |
| `verification_timeout_limit` | Stop after 20 minutes (2 without SVF); unfinished points become *unverified* |

### E8. Debugging a failure

When points fail, three reports help:

1. `reports/failing.rpt`: which compare points fail. Look for a pattern: all bits
   of one register? Only the upper bits?
2. `reports/analyze.rpt` (`analyze_points -failing`): Formality's own analysis
   of the likely cause. A common finding is an *unmatched cone input*: a register
   or input that feeds a compare point in one design but not in the other. That
   points to the part of the logic that differs.
3. The saved session `results/fm_session.fss`: `fm_shell`, then
   `restore_session results/fm_session.fss`, then `start_gui` to see the
   counterexample patterns and the logic cones side by side. This needs a
   graphical display, which the classroom terminal does not have; the reports
   are enough for this lab.

The flow in `synth/scripts/fm/`: `1_setup` (settings, SVF, libraries),
`2_reference` (read RTL into `r`), `3_implementation` (read the netlist into
`i`), `4_match`, `5_verify` (verify, reports, summary). By hand: `cd` into the
run's `fm` directory, start `fm_shell`, `source config.tcl`, then each step.

## Procedure

## 1. Prove the example netlist

```bash
make formal
```

It uses the netlist of `build/synth/dot4_mac_2ns` (same `PERIOD`, `PARAM` and
`DESIGN` as the synthesis run you mean) and takes a few seconds:

```text
== dot4_mac_2ns/fm
  verify result          SUCCEEDED
  svf                    on
  passing points         130
  failing points         0
  aborted points         0
  unverified points      0
  unmatched points       0
  black boxes            0
```

In `build/synth/dot4_mac_2ns/fm/reports/`, open `matched.rpt` and check the 130
compare points against E3: which are `DFF`, which are `Port`? Open
`guidance.rpt`: how many SVF records were accepted?

## 2. The same check without the SVF

```bash
make formal NO_SVF=1
```

This run stops at its 2-minute limit. Expect about 102 passing and 28 unverified
points, and `NOT PROVEN EQUIVALENT`. The intended observation is the difference,
not a bug in the netlist. List the unverified points (`reports/unverified.rpt`).
Which register are they, and which logic is in their cones? Compare the run time
with section 1 and explain it with E6.

## 3. Find an engineering change

A colleague edited one line of the RTL after your netlist was made:
`synth/designs/dot4_mac/bugs/dot4_mac_eco.sv`. Is your netlist still equivalent
to it? Use the changed file as the reference, without synthesizing again:

```bash
make formal REF=synth/designs/dot4_mac/bugs/dot4_mac_eco.sv
```

Expect `verify result FAILED` within seconds (the run is in
`build/synth/dot4_mac_2ns/fm_dot4_mac_eco`). Before you look at the file, find
the change from the reports only:

1. In `failing.rpt`: which register fails, and how many of its bits?
2. `matched.rpt` lists 122 compare points, not the 130 of section 1. Which 8
   registers are missing? What must be true of a register in the changed RTL for
   it not to be a compare point (E3)?
3. In `analyze.rpt`: which cone inputs exist in the netlist's cones but not in
   the reference's?
4. From 1–3, name the lane of the dot product and the mistake.

Then open the file and confirm your answer. A real ECO would now be made in the
netlist as well (or the design synthesized again), and Formality run again until
it succeeds.

## 4. Prove the CPU

```bash
make formal DESIGN=cpu
```

Expect about 2,400 passing points in under a minute, `SUCCEEDED`, and **32
unmatched** reference points. Open `reports/unmatched.rpt`. They are the 32 bits
of one register. Which one, and why did synthesis remove it (E4)? Why does that
not prevent the verdict?

If you synthesized your Lab 09 and Lab 10 CPUs in Lab 11, prove them too:

```bash
make formal DESIGN=lab09
make formal DESIGN=lab10
```

The Lab 10 CPU has more compare points than the base CPU. Where do the extra
registers live?

## 5. (Optional) A netlist with clock gating

Lab 13 lets DC replace enable flip-flops by clock-gating cells. The netlist then
has a different clock structure, and Formality must still prove it:

```bash
make synth GATE_CLOCK=1
make formal GATE_CLOCK=1
```

Expect `SUCCEEDED` with 2 unmatched points. `unmatched.rpt` shows they are of
type `LATCG` and exist only in the implementation: the latch inside each of the
two clock-gating cells. The RTL has no such latch, and Formality knows that a
clock-gating latch needs no partner. Which registers does each gate drive?

## Checkpoint

- Give the number of compare points of `dot4_mac` and explain the number from
  the RTL.
- Explain, with section 2's numbers, what the SVF contributes and why a check
  without it can take much longer.
- From section 3: the failing points, the 8 missing compare points, the
  unmatched cone inputs, and the line that changed.
- Explain the CPU's 32 unmatched points.
- Name one mistake that equivalence checking can never find, and the lab that
  would find it.
