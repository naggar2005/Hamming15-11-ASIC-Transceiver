#-----------------------------------------------------------------------------
# File        : formality/fm_syn_vs_pnr.tcl
# Description : Formal Equivalence Verification (Post-Synthesis vs Post-Layout)
#               Compares synthesized netlist against ICC2 no-PG netlist.
# Run from formality/ directory: fm_shell -f fm_syn_vs_pnr.tcl | tee report/fm_syn_vs_pnr.log
#-----------------------------------------------------------------------------

set design hamming_transceiver

if {[info exists ::env(PROJECT_DIR)]} {
    set proj_dir $::env(PROJECT_DIR)
} else {
    set proj_dir "/home/ICer/Hamming15-11-ASIC-Transceiver"
}

if {[info exists ::env(NANGATE45_DIR)]} {
    set sc_dir $::env(NANGATE45_DIR)
} else {
    set sc_dir "/home/ICer/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12"
}

file mkdir ${proj_dir}/formality/report

set_app_var search_path "${sc_dir}/lib/Front_End/Liberty/NLDM"
read_db -technology_library [list NangateOpenCellLibrary_ss0p95vn40c.db]

# Reference container (post-synthesis gate-level netlist)
read_verilog -container r ${proj_dir}/syn/output/${design}.v
set_top r:/WORK/${design}

# Implementation container (post-layout netlist without PG pins)
read_verilog -container i ${proj_dir}/pnr/output/${design}_icc2_nopg.v
set_top i:/WORK/${design}

match
verify

report_status > ${proj_dir}/formality/report/fm_syn_vs_pnr_status.rpt
report_matched_points > ${proj_dir}/formality/report/fm_syn_vs_pnr_matched.rpt
report_unmatched_points > ${proj_dir}/formality/report/fm_syn_vs_pnr_unmatched.rpt
report_failing_points > ${proj_dir}/formality/report/fm_syn_vs_pnr_failing.rpt

exit
