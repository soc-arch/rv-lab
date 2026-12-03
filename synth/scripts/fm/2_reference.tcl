# =============================================================================
# HY-RV | fm_2_reference
# Description: Formality step 2: read the RTL into the reference container r.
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

# Unresolved modules must be an error, not a black box that hides logic.
set hdlin_unresolved_modules error
set hdlin_enable_assertions false
if {![read_sverilog -r -libname WORK -define $DEFINES $REF_FILES]} {error "reference read failed"}
if {$PARAMS eq ""} {
    set ok [set_top r:/WORK/$DESIGN_TOP]
} else {
    set ok [set_top r:/WORK/$DESIGN_TOP -parameter $PARAMS]
}
if {!$ok} {error "reference elaboration failed"}
