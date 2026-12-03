# =============================================================================
# HY-RV | dc_1_setup
# Description: DC step 1: libraries, the dont_use list and the Formality guidance file.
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
set_app_var sh_enable_page_mode false
file mkdir reports results work
define_design_lib WORK -path work

# Guidance for Formality (Lab 12). DC records every transformation that renames
# or restructures state (constant registers, merged registers, inverted outputs)
# in this file, so it must be opened before any design is read.
set_svf results/design.svf
set_app_var hdlin_enable_hier_map true

# target_library: the cells DC may use. link_library: everything that can appear
# in the design ("*" = designs already in memory). The slow corner is the
# library DC optimizes against; the fast corner is used only for hold checks.
set_app_var search_path       [concat [list $LIB_DIR] $search_path]
set_app_var target_library    [list $LIB_SLOW.db]
set_app_var synthetic_library [list dw_foundation.sldb]
set_app_var link_library      [concat [list *] $target_library [list $LIB_FAST.db] $synthetic_library]
set_min_library $LIB_SLOW.db -min_version $LIB_FAST.db

# Cells this flow must not use: retention, isolation, power switches, always-on,
# scan, tri-state, filler/decap and other cells that need a power-intent (UPF)
# or DFT flow. Lab 13 also needs a simulation model for every cell that is used.
if {[sizeof_collection [get_lib_cells -quiet $LIB_SLOW/$NAND2_CELL]] != 1} {
    error "Library $LIB_SLOW is not loaded (no $NAND2_CELL); check LIB_DIR"
}
foreach pattern $DONT_USE {
    set cells [get_lib_cells -quiet */$pattern]
    if {[sizeof_collection $cells] > 0} {set_dont_use $cells}
}

# Netlist hygiene: no tri-state nets in the written Verilog.
set_app_var verilogout_no_tri true
