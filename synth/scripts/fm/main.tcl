# =============================================================================
# HY-RV | fm_main
# Description: Formality flow for Lab 12: RTL (reference) versus the DC netlist (implementation).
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

# `make formal` runs this file in build/synth/<run>/fm:
#     fm_shell -f <repo>/synth/scripts/fm/main.tcl | tee fm.log
# By hand: cd into that directory, start fm_shell, then
#     source config.tcl
#     source $STEPS_DIR/1_setup.tcl      ;# ... up to 5_verify.tcl
# and finally `start_gui` to browse the result.
set hyrv_status 0
if {[catch {
    source config.tcl
    foreach step {1_setup 2_reference 3_implementation 4_match 5_verify} {
        puts "HYRV_STEP $step"
        source -echo -verbose [file join $STEPS_DIR $step.tcl]
    }
} hyrv_error]} {
    puts "HYRV_ERROR $hyrv_error"
    set hyrv_status 3
}
exit $hyrv_status
