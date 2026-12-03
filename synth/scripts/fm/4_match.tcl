# =============================================================================
# HY-RV | fm_4_match
# Description: Formality step 4: pair every compare point of the RTL with one in the netlist.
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

# Compare points: primary outputs, every register input and black-box input.
# An undriven signal in the RTL is treated as unknown (X), never as a convenient
# constant.
set verification_set_undriven_signals BINARY:X
redirect -file reports/setup.rpt {report_setup_status}
redirect -file reports/design_info.rpt {report_setup_status -design_info}
redirect -file reports/black_boxes.rpt {report_black_boxes}

match
# SVF guidance is processed during match: accepted, rejected or unsupported.
redirect -file reports/guidance.rpt {report_guidance -summary}
redirect -file reports/matched.rpt {report_matched_points}
redirect -file reports/unmatched.rpt {report_unmatched_points}
