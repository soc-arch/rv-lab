# =============================================================================
# HY-RV | dc_main
# Description: Design Compiler flow for Labs 11-13: runs the seven step scripts in order.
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

# `make synth` runs this file in build/synth/<run>/dc:
#     dc_shell -f <repo>/synth/scripts/dc/main.tcl | tee dc.log
# config.tcl in that directory holds every setting (design, clock, library);
# synth/flow.py writes it. To walk through the flow by hand, cd into the run's
# dc directory, start dc_shell, then type:
#     source config.tcl
#     source $STEPS_DIR/1_setup.tcl      ;# ... and so on up to 7_write.tcl
set hyrv_status 0
if {[catch {
    source config.tcl
    foreach step {1_setup 2_read 3_constraints 4_check_rtl 5_compile 6_report 7_write} {
        puts "HYRV_STEP $step"
        source -echo -verbose [file join $STEPS_DIR $step.tcl]
    }
} hyrv_error]} {
    puts "HYRV_ERROR $hyrv_error"
    set hyrv_status 3
}
exit $hyrv_status
