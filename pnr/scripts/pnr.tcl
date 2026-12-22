#-----------------------------------------------------------------------------
# File        : pnr/scripts/pnr.tcl
# Description : Synopsys IC Compiler Physical Design flow (RTL-to-GDSII).
#               Follows Lecture 06 Slides 102-107, tuned for minimum area and
#               high utilization on the compact Hamming (15,11) transceiver.
# Run from pnr/ directory: icc_shell -f scripts/pnr.tcl | tee report/pnr.log
#-----------------------------------------------------------------------------

set design hamming_transceiver

if {[info exists ::env(NANGATE45_DIR)]} {
    set sc_dir $::env(NANGATE45_DIR)
} else {
    set sc_dir "/home/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12"
}

file mkdir ./report ./output

#-----------------------------------------------------------------------------
# 1. Design Setup & Milkyway Library Creation
#-----------------------------------------------------------------------------
set_app_var search_path "${sc_dir}/lib/Front_End/Liberty/NLDM"
set_app_var link_library   "* NangateOpenCellLibrary_ss0p95vn40c.db"
set_app_var target_library "NangateOpenCellLibrary_ss0p95vn40c.db"

if {[file exists ./${design}]} {
    file delete -force ./${design}
}

create_mw_lib ./${design} \
    -technology ${sc_dir}/tech/techfile/milkyway/FreePDK45_10m.tf \
    -mw_reference_library ${sc_dir}/lib/Back_End/mdb \
    -open

set tlupmax "${sc_dir}/tech/rcxt/FreePDK45_10m_Cmax.tlup"
set tlupmin "${sc_dir}/tech/rcxt/FreePDK45_10m_Cmin.tlup"
set tech2itf "${sc_dir}/tech/rcxt/FreePDK45_10m.map"
set_tlu_plus_files -max_tluplus $tlupmax \
                   -min_tluplus $tlupmin \
                   -tech2itf_map $tech2itf

import_designs ../syn/output/${design}.v -format verilog -top ${design} -cel ${design}
source ../syn/cons/cons.tcl
set_propagated_clock [get_clocks clk]
save_mw_cel -as ${design}_1_imported

#-----------------------------------------------------------------------------
# 2. Floorplanning (Minimize Area & Maximize Utilization — Part IV)
#-----------------------------------------------------------------------------
create_floorplan -core_utilization 0.70 \
    -core_aspect_ratio 1.0 \
    -start_first_row -flip_first_row \
    -left_io2core 5.0 -bottom_io2core 5.0 \
    -right_io2core 5.0 -top_io2core 5.0
save_mw_cel -as ${design}_2_fp

#-----------------------------------------------------------------------------
# 3. Power Network Planning (Sized proportionally to compact die boundary)
#-----------------------------------------------------------------------------
derive_pg_connection -power_net VDD -ground_net VSS \
    -power_pin VDD -ground_pin VSS

set_fp_rail_constraints -set_ring -nets {VDD VSS} \
    -horizontal_ring_layer { metal7 metal9 } \
    -vertical_ring_layer   { metal8 metal10 } \
    -ring_spacing 0.5 -ring_width 1.0 -ring_offset 0.5 \
    -extend_strap core_ring

set_fp_rail_constraints -add_layer -layer metal10 -direction vertical   -max_strap 8 -min_strap 2 -min_width 0.8 -spacing minimum
set_fp_rail_constraints -add_layer -layer metal9  -direction horizontal -max_strap 8 -min_strap 2 -min_width 0.8 -spacing minimum
set_fp_rail_constraints -add_layer -layer metal8  -direction vertical   -max_strap 8 -min_strap 2 -min_width 0.8 -spacing minimum
set_fp_rail_constraints -add_layer -layer metal7  -direction horizontal -max_strap 8 -min_strap 2 -min_width 0.8 -spacing minimum
set_fp_rail_constraints -add_layer -layer metal6  -direction vertical   -max_strap 8 -min_strap 2 -min_width 0.8 -spacing minimum

# Compute virtual power pads dynamically from die bounding box
set die_bbox [get_attribute [current_mw_cel] bbox]
set x0 [lindex [lindex $die_bbox 0] 0]
set y0 [lindex [lindex $die_bbox 0] 1]
set x1 [lindex [lindex $die_bbox 1] 0]
set y1 [lindex [lindex $die_bbox 1] 1]
set xm [expr {($x0 + $x1) / 2.0}]
set ym [expr {($y0 + $y1) / 2.0}]

create_fp_virtual_pad -net VDD -point [list $x0 $ym]
create_fp_virtual_pad -net VDD -point [list $x1 $ym]
create_fp_virtual_pad -net VSS -point [list $xm $y0]
create_fp_virtual_pad -net VSS -point [list $xm $y1]

synthesize_fp_rail -nets {VDD VSS} -synthesize_power_plan \
    -target_voltage_drop 22 -voltage_supply 1.1 -power_budget 50 -use_pins_as_pads
commit_fp_rail

set_preroute_drc_strategy -max_layer metal6
preroute_standard_cells -fill_empty_rows -remove_floating_pieces
analyze_fp_rail -nets {VDD VSS} -power_budget 50 -voltage_supply 1.1 > ./report/pnr_ir_drop.rpt

create_fp_placement -incremental all
# Add tap cells if TAP cell exists in the Milkyway reference library
if {[sizeof_collection [get_lib_cells -quiet */TAP]] > 0} {
    add_tap_cell_array -master TAP -distance 30 -pattern stagger_every_other_row
}
save_mw_cel -as ${design}_3_power

#-----------------------------------------------------------------------------
# 4. Placement & Physical Optimization
#-----------------------------------------------------------------------------
check_physical_design -stage pre_place_opt > ./report/pnr_pre_place_check.rpt
check_physical_constraints > ./report/pnr_constraints_check.rpt

place_opt -area_recovery -effort high
psynopt
check_legality > ./report/pnr_place_legality.rpt
derive_pg_connection -power_net VDD -ground_net VSS \
    -power_pin VDD -ground_pin VSS
save_mw_cel -as ${design}_4_placed

#-----------------------------------------------------------------------------
# 5. Clock Tree Synthesis (CTS)
#-----------------------------------------------------------------------------
check_physical_design -stage pre_clock_opt > ./report/pnr_pre_cts_check.rpt
check_clock_tree

set_driving_cell -lib_cell BUF_X16 -pin Z [get_ports clk]
set_clock_tree_options -clock_trees clk -target_early_delay 0.1 \
    -target_skew 0.5 -max_capacitance 300 \
    -max_fanout 10 -max_transition 0.3
set_clock_tree_options -clock_trees clk -buffer_relocation true \
    -buffer_sizing true -gate_relocation true -gate_sizing true
set_clock_tree_references -references [get_lib_cells */CLKBUF*]

define_routing_rule my_route_rule \
    -widths   {metal3 0.14 metal4 0.28 metal5 0.28} \
    -spacings {metal3 0.14 metal4 0.28 metal5 0.28}
set_clock_tree_options -clock_trees clk \
    -routing_rule my_route_rule \
    -layer_list "metal3 metal4 metal5" \
    -use_default_routing_for_sinks 1

clock_opt -only_cts -no_clock_route
report_clock_tree -summary > ./report/pnr_cts_summary.rpt
report_clock_timing -type summary > ./report/pnr_cts_timing.rpt
clock_opt -only_psyn -no_clock_route
route_group -all_clock_nets
derive_pg_connection -power_net VDD -ground_net VSS \
    -power_pin VDD -ground_pin VSS
save_mw_cel -as ${design}_5_cts

#-----------------------------------------------------------------------------
# 6. Signal Routing & Hold Fixing
#-----------------------------------------------------------------------------
check_physical_design -stage pre_route_opt > ./report/pnr_pre_route_check.rpt
check_routeability > ./report/pnr_routeability.rpt

set_delay_calculation_options -arnoldi_effort low
set_route_options -groute_timing_driven true -groute_incremental true \
    -track_assign_timing_driven true -same_net_notch check_and_fix
set_si_options -route_xtalk_prevention true -delta_delay true \
    -min_delta_delay true -static_noise true -timing_window true
set_fix_hold [all_clocks]
set_prefer -min [get_lib_cells "*/BUF_X2 */BUF_X1"]
set_fix_hold_options -preferred_buffer

route_opt -area_recovery
psynopt -only_hold_time -congestion
derive_pg_connection -power_net VDD -ground_net VSS \
    -power_pin VDD -ground_pin VSS
save_mw_cel -as ${design}_6_routed

# Report physical utilization BEFORE filler insertion (true logic utilization)
report_design -physical > ./report/pnr_physical_pre_fill.rpt

#-----------------------------------------------------------------------------
# 7. Chip Finishing (Filler Cells & ECO Cleanup)
#-----------------------------------------------------------------------------
insert_stdcell_filler -cell_without_metal {FILLCELL_X32 FILLCELL_X16 FILLCELL_X8 FILLCELL_X4 FILLCELL_X2 FILLCELL_X1} \
    -connect_to_power VDD -connect_to_ground VSS
derive_pg_connection -power_net VDD -ground_net VSS \
    -power_pin VDD -ground_pin VSS
route_zrt_eco -open_net_driven true
insert_zrt_redundant_vias
route_zrt_detail -incremental true -initial_drc_from_input true

#-----------------------------------------------------------------------------
# 8. Post-Layout Verification & Sign-Off Reports
#-----------------------------------------------------------------------------
verify_zrt_route > ./report/pnr_drc.rpt
verify_lvs -ignore_floating_port -ignore_floating_net \
    -check_open_locator -check_short_locator > ./report/pnr_lvs.rpt
verify_pg_nets > ./report/pnr_pg_nets.rpt
check_legality -verbose > ./report/pnr_legality.rpt

report_timing -delay_type max -crosstalk_delta -max_paths 10 > ./report/pnr_timing_setup.rpt
report_timing -delay_type min -crosstalk_delta -max_paths 10 > ./report/pnr_timing_hold.rpt
report_qor > ./report/pnr_qor.rpt
report_design -physical > ./report/pnr_physical_post_fill.rpt
report_congestion > ./report/pnr_congestion.rpt
report_power -hierarchy > ./report/pnr_power.rpt

save_mw_cel -as ${design}_7_signoff_final

#-----------------------------------------------------------------------------
# 9. Stream-Out GDSII, Netlists, RC Extraction (SPEF), and SDF
#-----------------------------------------------------------------------------
set_write_stream_options -map_layer ${sc_dir}/tech/strmout/FreePDK45_10m_gdsout.map \
    -output_filling fill -child_depth 20 -output_outdated_fill \
    -output_pin {text geometry}
write_stream -lib $design -format gds -cells $design ./output/${design}.gds

define_name_rules no_case -case_insensitive
change_names -rule no_case -hierarchy
change_names -rule verilog -hierarchy
set verilogout_no_tri true
set verilogout_equation false
write_verilog -pg -no_physical_only_cells ./output/${design}_icc.v
write_verilog -no_physical_only_cells ./output/${design}_icc_nopg.v

extract_rc
write_parasitics -format SPEF -output ./output/${design}.spef
write_sdf -version 3.0 ./output/${design}_icc.sdf

close_mw_cel
close_mw_lib

puts "=== Physical design complete for ${design}. Outputs in ./output/, reports in ./report/ ==="
exit
