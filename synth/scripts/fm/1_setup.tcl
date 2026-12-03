# =============================================================================
# HY-RV | fm_1_setup
# Description: Formality step 1: settings, the DC guidance file (SVF) and the cell library.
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

set_host_options -max_cores $MAX_CORES
file mkdir reports results

# Interpret the RTL the way DC did (for example, full_case/parallel_case and
# X handling), so a difference found later is a real difference.
set synopsys_auto_setup true
set synlib_wait_for_design_license DesignWare

# The SVF tells Formality what DC did on purpose: registers it removed because
# they were constant, registers it merged, outputs it inverted, datapath it
# restructured. Without it, those show up as unmatched or failing points.
# Stop after TIME_LIMIT (h:m:s); points not finished are reported as unverified.
set verification_timeout_limit $TIME_LIMIT
set verification_failing_point_limit 200

if {$SVF ne ""} {
    set_svf $SVF
} else {
    puts "HYRV_NOTE running without SVF guidance"
}

# The implementation is made of these cells; their functions come from the library.
read_db -technology_library [list [file join $LIB_DIR $LIB_SLOW.db] [file join $LIB_DIR $LIB_FAST.db]]
