# =============================================================================
# HY-RV | pt_4_power
# Description: PrimePower step 4: compute power, write reports and reports/summary.txt.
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

if {$POWER_MODE eq "time_based"} {
    # Power waveform of the whole window, sampled every WAVE_INTERVAL ns.
    set_power_analysis_options -waveform_format out -waveform_output results/power_wave \
        -waveform_interval $WAVE_INTERVAL
}
redirect -file reports/check_power.rpt {check_power}
update_power
redirect -file reports/power.rpt {report_power -nosplit}
redirect -file reports/power_hier.rpt {report_power -hierarchy -nosplit}
redirect -file reports/power_cells.rpt {report_power -cell_power -leaf -nworst 30 -sort_by total_power -nosplit}
redirect -variable activity_text {report_switching_activity -list_not_annotated}
set f [open reports/annotation.rpt w]; puts $f $activity_text; close $f

# Totals in watts. Internal: inside cells (short-circuit current, internal
# nodes). Switching: charging the nets and pins the cells drive. Leakage:
# static, whether anything toggles or not.
set design [current_design]
set summary [list activity $ACTIVITY mode $POWER_MODE \
    total_w [get_attribute $design total_power] \
    internal_w [get_attribute $design internal_power] \
    switching_w [get_attribute $design switching_power] \
    leakage_w [get_attribute $design leakage_power]]
if {$POWER_MODE eq "time_based"} {
    redirect -variable peak_text {report_power -nosplit}
    if {[regexp {Peak Power\s*=\s*([0-9.eE+-]+)} $peak_text -> peak]} {lappend summary peak_w $peak}
    if {[regexp {Peak Time\s*=\s*([0-9.eE+-]+)} $peak_text -> when]} {lappend summary peak_time $when}
}
set f [open reports/summary.txt w]
foreach {k v} $summary {puts $f "$k $v"; puts "HYRV_PWR $k $v"}
close $f
