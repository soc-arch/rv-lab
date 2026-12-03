# =============================================================================
# HY-RV | dc_3_constraints
# Description: DC step 3: timing constraints (one clock, input/output budgets) and operating conditions.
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

# Setup checks at the slow corner, hold checks at the fast corner.
set_operating_conditions -analysis_type bc_wc \
    -max $OC_SLOW -max_library $LIB_SLOW -min $OC_FAST -min_library $LIB_FAST

# The clock. Its network is ideal here: real buffers and wire come later in
# place-and-route (clock tree synthesis), so uncertainty stands in for skew and
# jitter that are not modeled yet.
create_clock -name clk -period $CLOCK_PERIOD [get_ports $CLOCK_PORT]
set_clock_uncertainty -setup [expr {0.05 * $CLOCK_PERIOD}] [get_clocks clk]
set_clock_uncertainty -hold  0.05 [get_clocks clk]
set_clock_transition 0.10 [get_clocks clk]

# Inputs and outputs: assume the logic outside this block uses IO_FRACTION of
# the period, so a path from a port to a register gets the rest.
set data_inputs [remove_from_collection [all_inputs] [get_ports [list $CLOCK_PORT $RESET_PORT]]]
set_input_delay  -max [expr {$IO_FRACTION * $CLOCK_PERIOD}] -clock clk $data_inputs
set_output_delay -max [expr {$IO_FRACTION * $CLOCK_PERIOD}] -clock clk [all_outputs]
# Hold: the earliest an input can change is the clock-to-Q delay of the
# flip-flop that drives it outside this block (about 0.1 ns here).
set_input_delay  -min 0.1 -clock clk $data_inputs
set_output_delay -min 0.0 -clock clk [all_outputs]
set_driving_cell -no_design_rule -lib_cell $DRIVING_CELL -library $LIB_SLOW $data_inputs
set_load [expr {4 * [load_of $LIB_SLOW/$LOAD_PIN]}] [all_outputs]

# The asynchronous reset is synchronized outside this block and its buffer tree
# is built in place-and-route, like the clock tree.
set_false_path -from [get_ports $RESET_PORT]
set_ideal_network -no_propagate [get_ports $RESET_PORT]
