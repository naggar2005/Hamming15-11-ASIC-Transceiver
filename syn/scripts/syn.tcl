#-----------------------------------------------------------------------------
# File        : syn/scripts/syn.tcl
# Description : Synopsys Design Compiler synthesis script for NanGate45 PDK.
# Run from syn/ directory: dc_shell -f scripts/syn.tcl | tee report/syn.log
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

if {[info exists ::env(CLK_PERIOD)]} {
    set CLK_PERIOD $::env(CLK_PERIOD)
} else {
    set CLK_PERIOD 4.0
}

# Ensure output, report, and work directories exist
file mkdir ${proj_dir}/syn/report ${proj_dir}/syn/output ${proj_dir}/syn/work

# Configure libraries
set_app_var search_path "${sc_dir}/lib/Front_End/Liberty/NLDM ${proj_dir}/rtl"
set_app_var target_library "NangateOpenCellLibrary_ss0p95vn40c.db"
set_app_var link_library   "* NangateOpenCellLibrary_ss0p95vn40c.db"
define_design_lib work -path ${proj_dir}/syn/work


set_svf ${proj_dir}/syn/output/${design}.svf

# Analyze and elaborate all RTL source files
analyze -library work -format verilog [list \
    ${proj_dir}/rtl/hamming_parity_gen.v \
    ${proj_dir}/rtl/hamming_syndrome_chk.v \
    ${proj_dir}/rtl/hamming_tx.v \
    ${proj_dir}/rtl/hamming_rx.v \
    ${proj_dir}/rtl/hamming_transceiver.v \
]
elaborate $design -lib work
current_design $design
link

# Structural check before synthesis
check_design > ${proj_dir}/syn/report/check_design.rpt

# Apply timing and area constraints
source ${proj_dir}/syn/cons/cons.tcl

# Sanity-check timing constraints and design setup
report_clock > ${proj_dir}/syn/report/synth_clock.rpt
check_timing > ${proj_dir}/syn/report/check_timing.rpt
report_lib NangateOpenCellLibrary_ss0p95vn40c > ${proj_dir}/syn/report/lib_info.rpt
report_design > ${proj_dir}/syn/report/design_info.rpt

# Synthesize and map to NanGate45 standard cells
compile -map_effort high

# Generate comprehensive synthesis reports
report_area      > ${proj_dir}/syn/report/synth_area.rpt
report_cell      > ${proj_dir}/syn/report/synth_cells.rpt
report_qor       > ${proj_dir}/syn/report/synth_qor.rpt
report_resources > ${proj_dir}/syn/report/synth_resources.rpt
report_timing -delay_type max -max_paths 10 > ${proj_dir}/syn/report/synth_timing_max.rpt
report_timing -delay_type min -max_paths 10 > ${proj_dir}/syn/report/synth_timing_min.rpt
report_power -hierarchy > ${proj_dir}/syn/report/synth_power.rpt

# Normalize names for downstream Verilog/PT/ICC2/Formality flows
define_name_rules no_case -case_insensitive
change_names -rule no_case -hierarchy
change_names -rule verilog -hierarchy
set verilogout_no_tri true
set verilogout_equation false

# Write post-synthesis deliverables
write_sdc ${proj_dir}/syn/output/${design}.sdc
write -hierarchy -format verilog -output ${proj_dir}/syn/output/${design}.v
write -f ddc -hierarchy -output ${proj_dir}/syn/output/${design}.ddc
write_sdf ${proj_dir}/syn/output/${design}.sdf

# Stop recording Formality SVF
set_svf -off

puts "=== Synthesis complete for ${design} (CLK_PERIOD=${CLK_PERIOD} ns) ==="
exit
