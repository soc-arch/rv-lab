# =============================================================================
# HY-RV | fm_3_implementation
# Description: Formality step 3: read the gate-level netlist into the implementation container i.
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

if {![read_verilog -i -libname WORK $NETLIST]} {error "netlist read failed"}
if {![set_top i:/WORK/$IMPL_TOP]} {error "netlist elaboration failed"}
