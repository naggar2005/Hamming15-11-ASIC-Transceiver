#-----------------------------------------------------------------------------
# File        : syn/scripts/syn.tcl
# Description : Synopsys Design Compiler synthesis script for NanGate45 PDK.
#               Follows Lecture 04 Slides 84-85 & Lecture 05 Slide 57 (SVF).
# Run from syn/ directory: dc_shell -f scripts/syn.tcl | tee report/syn.log
#-----------------------------------------------------------------------------

set design hamming_transceiver

# Allow overriding PDK path via NANGATE45_DIR environment variable
if {[info exists ::env(NANGATE45_DIR)]} {
    set sc_dir $::env(NANGATE45_DIR)#####################################################################
} else {
    set sc_dir "/home/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12"#######################################
}

if {[info exists ::env(CLK_PERIOD)]} {
    set CLK_PERIOD $::env(CLK_PERIOD)
} else {
    set CLK_PERIOD 4.0
}

# Ensure output, report, and work directories exist
file mkdir ./report ./output ./work

# Configure libraries (Lecture 04 Slide 84)
set_app_var search_path "${sc_dir}/lib/Front_End/Liberty/NLDM ../rtl"#########################################################
set_app_var target_library "NangateOpenCellLibrary_ss0p95vn40c.db"################################################################
set_app_var link_library   "* NangateOpenCellLibrary_ss0p95vn40c.db"####################################################
define_design_lib work -path ./work


set_svf ./output/${design}.svf

# Analyze and elaborate all RTL source files
analyze -library work -format verilog [list \
    ../rtl/hamming_parity_gen.v \
    ../rtl/hamming_syndrome_chk.v \
    ../rtl/hamming_tx.v \
    ../rtl/hamming_rx.v \
    ../rtl/hamming_transceiver.v \
]
elaborate $design -lib work
current_design $design
link

# Structural check before synthesis
check_design > ./report/check_design.rpt

# Apply timing and area constraints
source ./cons/cons.tcl

# Sanity-check timing constraints and design setup
report_clock > ./report/synth_clock.rpt
check_timing > ./report/check_timing.rpt
report_lib NangateOpenCellLibrary_ss0p95vn40c > ./report/lib_info.rpt
report_design > ./report/design_info.rpt

# Synthesize and map to NanGate45 standard cells
compile -map_effort high

# Generate comprehensive synthesis reports (Lecture 04 Slide 85)
report_area      > ./report/synth_area.rpt
report_cell      > ./report/synth_cells.rpt
report_qor       > ./report/synth_qor.rpt
report_resources > ./report/synth_resources.rpt
report_timing -delay_type max -max_paths 10 > ./report/synth_timing_max.rpt
report_timing -delay_type min -max_paths 10 > ./report/synth_timing_min.rpt
report_power -hierarchy > ./report/synth_power.rpt

# Normalize names for downstream Verilog/PT/ICC2/Formality flows
define_name_rules no_case -case_insensitive
change_names -rule no_case -hierarchy
change_names -rule verilog -hierarchy
set verilogout_no_tri true
set verilogout_equation false

# Write post-synthesis deliverables (Lecture 04 Slides 81, 85)
write_sdc ./output/${design}.sdc
write -hierarchy -format verilog -output ./output/${design}.v
write -f ddc -hierarchy -output ./output/${design}.ddc
write_sdf ./output/${design}.sdf

# Stop recording Formality SVF
set_svf -off

puts "=== Synthesis complete for ${design} (CLK_PERIOD=${CLK_PERIOD} ns) ==="
exit
