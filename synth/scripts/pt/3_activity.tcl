# =============================================================================
# HY-RV | pt_3_activity
# Description: PrimePower step 3: switching activity, from a guess (vectorless) or from simulation (VCD/SAIF).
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

switch $ACTIVITY {
    vectorless {
        # No simulation: assume every data input is 1 half the time and toggles
        # in DEFAULT_TOGGLE of the clock cycles; PrimePower propagates these
        # probabilities through the gates. Registers and memories make the
        # propagated numbers a rough guess.
        # The reset is held inactive (rst_n = 1), as in the simulation.
        set inputs [remove_from_collection [all_inputs] [get_ports [list $CLOCK_PORT $RESET_PORT]]]
        set_switching_activity -static_probability 0.5 -toggle_rate $DEFAULT_TOGGLE -base_clock clk $inputs
        set_switching_activity -static_probability 1 -toggle_rate 0 -base_clock clk [get_ports $RESET_PORT]
    }
    vcd {
        # Every net's value changes, with time stamps. -strip_path removes the
        # testbench levels above the design (the netlist top = this path).
        read_vcd -strip_path $STRIP_PATH $ACTIVITY_FILE
    }
    saif {
        # Per net: time at 0 (T0), at 1 (T1), toggle count (TC) over the window.
        # Much smaller than a VCD; enough for averaged power, not for peaks.
        read_saif -strip_path $STRIP_PATH $ACTIVITY_FILE
    }
    default {error "ACTIVITY must be vectorless, vcd or saif"}
}
