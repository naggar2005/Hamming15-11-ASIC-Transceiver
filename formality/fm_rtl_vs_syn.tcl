#-----------------------------------------------------------------------------
# File        : formality/fm_rtl_vs_syn.tcl
# Description : Formal Equivalence Verification (RTL vs Post-Synthesis Netlist)
# Run from formality/ directory: fm_shell -f fm_rtl_vs_syn.tcl | tee report/fm_rtl_vs_syn.log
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

# Load SVF guidance file written by Design Compiler
set_svf ${proj_dir}/syn/output/${design}.svf

# Reference container (golden RTL)
read_verilog -container r [list \
    ${proj_dir}/rtl/hamming_parity_gen.v \
    ${proj_dir}/rtl/hamming_syndrome_chk.v \
    ${proj_dir}/rtl/hamming_tx.v \
    ${proj_dir}/rtl/hamming_rx.v \
    ${proj_dir}/rtl/hamming_transceiver.v \
]
set_top r:/WORK/${design}

# Implementation container (synthesized gate-level netlist)
read_verilog -container i ${proj_dir}/syn/output/${design}.v
set_top i:/WORK/${design}

match
verify

report_status > ${proj_dir}/formality/report/fm_rtl_vs_syn_status.rpt
report_matched_points > ${proj_dir}/formality/report/fm_rtl_vs_syn_matched.rpt
report_unmatched_points > ${proj_dir}/formality/report/fm_rtl_vs_syn_unmatched.rpt
report_failing_points > ${proj_dir}/formality/report/fm_rtl_vs_syn_failing.rpt

exit
