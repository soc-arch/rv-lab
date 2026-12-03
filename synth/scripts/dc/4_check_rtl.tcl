# =============================================================================
# HY-RV | dc_4_check_rtl
# Description: DC step 4: checks on the generic design before compile (check_design, latches, loops).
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

# Fix what these report before you trust any number from step 6.
redirect -file reports/rtl.check_design.rpt {check_design}
redirect -file reports/rtl.check_timing.rpt {check_timing}

# Registers DC inferred. Level-sensitive = latch; edge-triggered = flip-flop.
set rtl_latches [all_registers -level_sensitive]
set rtl_flops   [all_registers -edge_triggered]
redirect -file reports/rtl.latches.rpt {
    if {[sizeof_collection $rtl_latches] > 0} {report_cell -nosplit $rtl_latches} else {puts "No latches."}
}
set RTL_LATCH_COUNT [sizeof_collection $rtl_latches]
puts "HYRV_SYN rtl_flops [sizeof_collection $rtl_flops]"
puts "HYRV_SYN rtl_latches $RTL_LATCH_COUNT"

# Combinational loops: a path from a gate back to itself with no register.
# Static timing cannot time a loop, so DC breaks it by disabling an arc.
redirect -variable rtl_loop_text {report_timing -loops -max_paths 1000 -nosplit}
set f [open reports/rtl.loops.rpt w]; puts $f $rtl_loop_text; close $f
set RTL_LOOP_PATHS [regexp -all {Startpoint:} $rtl_loop_text]
puts "HYRV_SYN rtl_loop_paths $RTL_LOOP_PATHS"
