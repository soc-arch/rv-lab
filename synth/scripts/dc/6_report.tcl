# =============================================================================
# HY-RV | dc_6_report
# Description: DC step 6: reports and checks on the mapped netlist; writes reports/summary.txt.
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

# ---- Structural checks on the mapped design.
redirect -file reports/check_design.rpt {check_design}
redirect -file reports/check_timing.rpt {check_timing}
set latches [all_registers -level_sensitive]
redirect -file reports/latches.rpt {
    if {[sizeof_collection $latches] > 0} {report_cell -nosplit $latches} else {puts "No latches."}
}
redirect -variable loop_text {report_timing -loops -max_paths 1000 -nosplit}
set f [open reports/loops.rpt w]; puts $f $loop_text; close $f
redirect -variable arc_text {report_disable_timing -nosplit}
set f [open reports/disabled_arcs.rpt w]; puts $f $arc_text; close $f

# ---- Area. report_area gives square micrometers; dividing by the area of the
# smallest 2-input NAND gives gate equivalents (GE), which compare across kits.
redirect -file reports/area.rpt {report_area -nosplit}
redirect -file reports/area_hier.rpt {report_area -hierarchy -nosplit}
redirect -file reports/reference.rpt {report_reference -hierarchy -nosplit}
redirect -file reports/qor.rpt {report_qor}

# ---- Timing. Setup (max delay) at the slow corner, hold (min delay) at the
# fast corner. Each path: startpoint, every cell and net on the way, arrival
# time, required time and slack = required - arrival.
redirect -file reports/timing_setup.rpt {
    report_timing -delay_type max -max_paths 10 -nets -transition_time -capacitance -input_pins -nosplit
}
redirect -file reports/timing_hold.rpt {report_timing -delay_type min -max_paths 10 -nets -nosplit}
redirect -file reports/violators.rpt {report_constraint -all_violators -nosplit}
# DC's own power estimate with default switching activity (compare with Lab 13).
redirect -file reports/power_dc.rpt {report_power -nosplit}

# ---- Summary for synth/flow.py and for the lab tables.
redirect -variable area_text {report_area -nosplit}
proc area_value {text label} {
    if {[regexp "$label:\\s+(\[0-9.\]+)" $text -> value]} {return $value}
    return -1
}
set total_area [area_value $area_text "Total cell area"]
set nand2_area [get_attribute [get_lib_cells $LIB_SLOW/$NAND2_CELL] area]

proc endpoint_slacks {type} {
    # One worst path per endpoint, every endpoint: worst slack, total negative
    # slack and number of violating endpoints.
    set worst ""; set total 0.0; set violating 0; set path ""
    foreach_in_collection p [get_timing_paths -delay_type $type -max_paths 100000 -nworst 1] {
        set s [get_attribute $p slack]
        if {![string is double -strict $s]} {continue}
        if {$worst eq "" || $s < $worst} {set worst $s; set path $p}
        if {$s < 0} {set total [expr {$total + $s}]; incr violating}
    }
    if {$worst eq ""} {return [list NA 0.0 0 NA NA]}
    return [list $worst $total $violating \
        [get_object_name [get_attribute $path startpoint]] \
        [get_object_name [get_attribute $path endpoint]]]
}
lassign [endpoint_slacks max] wns tns setup_violations setup_start setup_end
lassign [endpoint_slacks min] whs ths hold_violations hold_start hold_end

# Arcs DC disabled to break loops: flag l (loop breaking) or L (stored loop
# breaking) in report_disable_timing. Each arc is listed once per edge.
array set loop_arc {}
foreach line [split $arc_text "\n"] {
    if {[regexp {^\s*(\S+)\s+(\S+)\s+(\S+)\s+\S+\s+([a-zA-Z]+)\s*$} $line -> cell from to flag] &&
        [regexp {[lL]} $flag]} {set loop_arc($cell/$from/$to) 1}
}
set loop_arcs [array size loop_arc]

set summary [list \
    top $TOP clock_period_ns $CLOCK_PERIOD \
    cell_area_um2 $total_area nand2_area_um2 $nand2_area \
    combinational_area_um2 [area_value $area_text "Combinational area"] \
    noncombinational_area_um2 [area_value $area_text "Noncombinational area"] \
    buf_inv_area_um2 [area_value $area_text "Buf/Inv area"] \
    cells [area_value $area_text "Number of cells"] \
    sequential_cells [area_value $area_text "Number of sequential cells"] \
    flops [sizeof_collection [all_registers -edge_triggered]] \
    latches [sizeof_collection $latches] \
    rtl_latches $RTL_LATCH_COUNT \
    loop_breaking_arcs $loop_arcs loop_paths [regexp -all {Startpoint:} $loop_text] \
    rtl_loop_paths $RTL_LOOP_PATHS \
    unmapped_cells [sizeof_collection [get_cells -quiet -hierarchical -filter "is_hierarchical == false && is_mapped == false"]] \
    setup_wns_ns $wns setup_tns_ns $tns setup_violating_endpoints $setup_violations \
    setup_worst_from $setup_start setup_worst_to $setup_end \
    hold_wns_ns $whs hold_tns_ns $ths hold_violating_endpoints $hold_violations \
    hold_worst_from $hold_start hold_worst_to $hold_end]
set f [open reports/summary.txt w]
foreach {k v} $summary {puts $f "$k $v"; puts "HYRV_SYN $k $v"}
close $f
