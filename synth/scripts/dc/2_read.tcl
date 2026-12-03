# =============================================================================
# HY-RV | dc_2_read
# Description: DC step 2: read the RTL, build the generic (unmapped) design and link it.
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

# analyze parses the files; elaborate builds the design from GTECH (generic,
# technology-independent) cells and prints one "Inferred memory devices" table
# per process: look there first for Flip-flop versus Latch.
set_app_var hdlin_check_no_latch true   ;# warn when a process infers a latch
if {![analyze -format sverilog -define $DEFINES $RTL_FILES]} {error "analyze failed"}
if {$PARAMS eq ""} {
    set ok [elaborate $DESIGN_TOP]
} else {
    set ok [elaborate $DESIGN_TOP -parameters $PARAMS]
}
if {!$ok} {error "elaborate failed"}
# With parameters, the design name carries them (for example
# dot4_mac_PIPELINE1). Later steps and tools use this name.
set TOP [get_object_name [current_design]]
if {![link]} {error "link failed"}
# Record the RTL hierarchy in the SVF so Formality can follow it (Lab 12).
set_verification_top
puts "HYRV_SYN top $TOP"
