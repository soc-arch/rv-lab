# =============================================================================
# HY-RV | dc_7_write
# Description: DC step 7: write the gate-level netlist, constraints and the Formality guidance file.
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

# Legal, simple Verilog names (no escaped identifiers) for every later tool.
change_names -rules verilog -hierarchy
write -format verilog -hierarchy -output results/design.v   ;# Labs 12 and 13
write -format ddc     -hierarchy -output results/design.ddc ;# DC's own database
write_sdc -nosplit results/design.sdc                       ;# constraints for PrimePower
set_svf -off                                                 ;# close results/design.svf
