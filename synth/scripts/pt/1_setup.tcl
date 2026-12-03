# =============================================================================
# HY-RV | pt_1_setup
# Description: PrimePower step 1: enable power analysis, choose averaged or time-based mode, libraries.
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
# averaged: one number per cell over the whole activity window.
# time_based: power at every instant of a VCD, so peaks become visible.
set power_enable_analysis true
set power_analysis_mode $POWER_MODE
set search_path [list . $LIB_DIR]
set link_path   [list * $POWER_LIB.db $LIB_FAST.db]
