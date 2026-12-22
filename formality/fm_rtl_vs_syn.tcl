#-----------------------------------------------------------------------------
# File        : formality/fm_rtl_vs_syn.tcl
# Description : Formal Equivalence Verification (RTL vs Post-Synthesis Netlist)
#               Follows Lecture 05 Slide 57 Formality flow.
# Run from formality/ directory: fm_shell -f fm_rtl_vs_syn.tcl | tee report/fm_rtl_vs_syn.log
#-----------------------------------------------------------------------------

set design hamming_transceiver

if {[info exists ::env(NANGATE45_DIR)]} {
    set sc_dir $::env(NANGATE45_DIR)
} else {
    set sc_dir "/home/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12"
}

file mkdir ./report

set_app_var search_path "${sc_dir}/lib/Front_End/Liberty/NLDM"
read_db -technology_library [list NangateOpenCellLibrary_ss0p95vn40c.db]

# Load SVF guidance file written by Design Compiler
set_svf ../syn/output/${design}.svf

# Reference container (golden RTL)
read_verilog -container r [list \
    ../rtl/hamming_parity_gen.v \
    ../rtl/hamming_syndrome_chk.v \
    ../rtl/hamming_tx.v \
    ../rtl/hamming_rx.v \
    ../rtl/hamming_transceiver.v \
]
set_top r:/WORK/${design}

# Implementation container (synthesized gate-level netlist)
read_verilog -container i ../syn/output/${design}.v
set_top i:/WORK/${design}

match
verify

report_status > ./report/fm_rtl_vs_syn_status.rpt
report_matched_points > ./report/fm_rtl_vs_syn_matched.rpt
report_unmatched_points > ./report/fm_rtl_vs_syn_unmatched.rpt
report_failing_points > ./report/fm_rtl_vs_syn_failing.rpt

exit
