# =============================================================================
# HY-RV | dc_5_compile
# Description: DC step 5: map the generic design to standard cells and optimize for the constraints.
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

# Constant and feedthrough port nets become tie cells and buffers, not assigns.
set_fix_multiple_port_nets -all -buffer_constants [get_designs *]

# Optional (GATE_CLOCK=1): replace enable flip-flops by an integrated
# clock-gating cell in front of a group of plain flip-flops (Lab 13).
set compile_options [list -no_autoungroup]
if {$GATE_CLOCK} {
    set_clock_gating_style -sequential_cell latch -minimum_bitwidth 4 \
        -positive_edge_logic [list integrated:$LIB_SLOW/$CLOCK_GATING_CELL] \
        -control_point before
    lappend compile_options -gate_clock
}
# compile_ultra: timing-driven mapping with datapath optimization (DesignWare
# multipliers and adders). -no_autoungroup keeps the RTL hierarchy, so area can
# be read per module.
compile_ultra {*}$compile_options
