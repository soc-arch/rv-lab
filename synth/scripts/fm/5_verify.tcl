# =============================================================================
# HY-RV | fm_5_verify
# Description: Formality step 5: prove each matched compare point equivalent; reports and summary.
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

set result [verify]
redirect -file reports/status.rpt {report_status}
redirect -file reports/failing.rpt {report_failing_points}
redirect -file reports/aborted.rpt {report_aborted_points}
redirect -file reports/unverified.rpt {report_unverified_points}

set failing [llength [report_failing_points -list]]
if {$failing > 0} {
    # Formality's own diagnosis: which inputs and logic cones explain the failures.
    redirect -file reports/analyze.rpt {analyze_points -failing}
}
# Open later with: fm_shell, restore_session results/fm_session.fss, start_gui
save_session -replace results/fm_session

# Black boxes hide logic from the proof, so they are counted. Both containers.
set info [read [set f [open reports/design_info.rpt r]]]; close $f
set black_boxes 0
foreach {bb_all bb_ref bb_impl} [regexp -all -inline -nocase {Black boxes:\s*([0-9]+)\s*\(([0-9]+)\)} $info] {
    incr black_boxes [expr {$bb_ref + $bb_impl}]
}
set summary [list \
    verify_result [expr {$result ? "SUCCEEDED" : "FAILED"}] \
    svf [expr {$SVF eq "" ? "off" : "on"}] \
    passing_points [llength [report_passing_points -list]] \
    failing_points $failing \
    aborted_points [llength [report_aborted_points -list]] \
    unverified_points [llength [report_unverified_points -list]] \
    unmatched_points [llength [report_unmatched_points -list]] \
    black_boxes $black_boxes]
set f [open reports/summary.txt w]
foreach {k v} $summary {puts $f "$k $v"; puts "HYRV_FM $k $v"}
close $f
