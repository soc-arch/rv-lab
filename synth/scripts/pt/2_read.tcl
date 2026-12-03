# =============================================================================
# HY-RV | pt_2_read
# Description: PrimePower step 2: read and link the netlist, read DC's constraints (the clock).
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

read_verilog $NETLIST
current_design $TOP
link_design
# The clock period matters: a toggle rate (toggles per ns) times the energy per
# toggle gives power. The SDC also carries the input transitions and loads.
read_sdc -version 2.1 $SDC   ;# DC writes SDC 2.1
