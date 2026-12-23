#-----------------------------------------------------------------------------
# File        : pnr/scripts/pnr.tcl
# Description : Synopsys IC Compiler II (icc2_shell) Physical Design flow
#               (RTL-to-GDSII) using NDM libraries, tuned for minimum area
#               and high utilization on the Hamming (15,11) transceiver.
# Run from pnr/ directory: icc2_shell -f scripts/pnr.tcl | tee report/pnr.log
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

file mkdir ${proj_dir}/pnr/ndm ${proj_dir}/pnr/report ${proj_dir}/pnr/output

#-----------------------------------------------------------------------------
# 1. Design Setup, NDM Library Creation & Parasitic Tech Setup
#-----------------------------------------------------------------------------
set tech_file      "${sc_dir}/tech/techfile/milkyway/FreePDK45_10m.tf"
set icc2_tech_file "${proj_dir}/pnr/ndm/FreePDK45_10m_icc2.tf"

proc prepare_icc2_techfile {src_tf dst_tf} {
    set lbrace [format %c 123]
    set rbrace [format %c 125]

    set fp [open $src_tf r]
    set raw [read $fp]
    close $fp

    set has_color_60 [regexp -line {^\s*Color\s+60([^0-9]|$)} $raw]
    set lines [split [string map {"\r\n" "\n" "\r" "\n"} $raw] "\n"]
    set out_lines [list]
    set depth 0
    set in_color_59 0
    set inserted_color_60 0

    foreach line $lines {
        set stripped [regsub {#.*$} $line ""]
        if {$depth > 0 && [regexp {^\s*(Technology|Color|Stipple|Tile|Layer|ContactCode|DesignRule|DensityRule|PRRule)([^A-Za-z0-9_]|$)} $stripped]} {
            while {$depth > 0} {
                lappend out_lines $rbrace
                incr depth -1
            }
        }

        if {!$has_color_60 && [regexp {^\s*Color\s+59([^0-9]|$)} $stripped]} {
            set in_color_59 1
        }

        lappend out_lines $line

        set opens  [expr {[llength [split $stripped $lbrace]] - 1}]
        set closes [expr {[llength [split $stripped $rbrace]] - 1}]
        set depth  [expr {$depth + $opens - $closes}]
        if {$depth < 0} {
            set depth 0
        }

        if {$in_color_59 && !$inserted_color_60 && $depth == 0} {
            lappend out_lines ""
            lappend out_lines "Color\t\t60 $lbrace"
            lappend out_lines "\t\tname\t\t\t\t= \"60\""
            lappend out_lines "\t\trgbDefined\t\t\t= 1"
            lappend out_lines "\t\tredIntensity\t\t\t= 255"
            lappend out_lines "\t\tgreenIntensity\t\t\t= 200"
            lappend out_lines "\t\tblueIntensity\t\t\t= 150"
            lappend out_lines $rbrace
            set in_color_59 0
            set inserted_color_60 1
        }
    }

    while {$depth > 0} {
        lappend out_lines $rbrace
        incr depth -1
    }

    file mkdir [file dirname $dst_tf]
    set out_fp [open $dst_tf w]
    fconfigure $out_fp -translation lf
    puts -nonewline $out_fp [join $out_lines "\n"]
    close $out_fp
    return $dst_tf
}

prepare_icc2_techfile $tech_file $icc2_tech_file

# Locate NDM reference library (env override -> local build)
if {[info exists ::env(NANGATE45_NDM)] && [file exists $::env(NANGATE45_NDM)]} {
    set ndm_lib $::env(NANGATE45_NDM)
} elseif {[file exists ${proj_dir}/pnr/ndm/nangate45.ndm]} {
    set ndm_lib "${proj_dir}/pnr/ndm/nangate45.ndm"
} else {
    puts stderr "\[ERROR\] No NanGate45 .ndm reference library found at ${proj_dir}/pnr/ndm/nangate45.ndm."
    puts stderr "        Run: make ndm  (or: icc2_lm_shell -f scripts/create_ndm.tcl), or set NANGATE45_NDM."
    exit 1
}

puts "\[ICC2\] Source techfile : ${tech_file}"
puts "\[ICC2\] ICC2 techfile   : ${icc2_tech_file}"
puts "\[ICC2\] Using NDM lib   : ${ndm_lib}"

if {[file exists ${proj_dir}/pnr/${design}.nlib]} {
    file delete -force ${proj_dir}/pnr/${design}.nlib
}

create_lib ${proj_dir}/pnr/${design}.nlib \
    -technology $icc2_tech_file \
    -ref_libs [list $ndm_lib]

set_attribute [get_site_defs unit] is_default true
set_attribute [get_site_defs unit] symmetry Y
set_attribute [get_layers {metal1 metal3 metal5 metal7 metal9}] routing_direction horizontal
set_attribute [get_layers {metal2 metal4 metal6 metal8 metal10}] routing_direction vertical

read_verilog -top ${design} ${proj_dir}/syn/output/${design}.v
link_block

# Create power/ground nets and pin PVT operating point to ss0p95vn40c
create_net -power VDD
create_net -ground VSS
create_port -direction inout VDD
create_port -direction inout VSS
connect_net -net VDD [get_ports VDD]
connect_net -net VSS [get_ports VSS]
connect_pg_net -automatic

set_process_number 1.00
set_temperature -40.0
set_voltage 0.95 -object_list [get_nets VDD]
set_voltage 0.00 -object_list [get_nets VSS]

# Load post-synthesis SDC constraints (fallback to cons.tcl if SDC missing)
if {[file exists ${proj_dir}/syn/output/${design}.sdc]} {
    read_sdc ${proj_dir}/syn/output/${design}.sdc
} else {
    source ${proj_dir}/syn/cons/cons.tcl
}

# Read TLU+ parasitic RC models and attach early/late specs
set tlupmax  "${sc_dir}/tech/rcxt/FreePDK45_10m_Cmax.tlup"
set tlupmin  "${sc_dir}/tech/rcxt/FreePDK45_10m_Cmin.tlup"
set tech2itf "${sc_dir}/tech/rcxt/FreePDK45_10m.map"

read_parasitic_tech -name max_tlu -tlup $tlupmax -layermap $tech2itf
read_parasitic_tech -name min_tlu -tlup $tlupmin -layermap $tech2itf
set_parasitic_parameters -early_spec min_tlu -late_spec max_tlu

set_propagated_clock [get_clocks clk]
save_block -as ${design}_1_imported

#-----------------------------------------------------------------------------
# 2. Floorplanning & Pin Placement (Minimize Area & Maximize Utilization)
#-----------------------------------------------------------------------------
initialize_floorplan \
    -core_utilization 0.70 \
    -side_ratio {1 1} \
    -core_offset {5.0 5.0 5.0 5.0} \
    -flip_first_row true

set_block_pin_constraints -self -allowed_layers {metal3 metal4}
place_pins -self

save_block -as ${design}_2_fp

#-----------------------------------------------------------------------------
# 3. Power Network Synthesis (Rings, Mesh & Standard-Cell Rails)
#-----------------------------------------------------------------------------
connect_pg_net -automatic

create_pg_ring_pattern core_ring_pat \
    -horizontal_layer metal7 -horizontal_width 1.0 -horizontal_spacing 0.5 \
    -vertical_layer   metal8 -vertical_width   1.0 -vertical_spacing   0.5

create_pg_mesh_pattern core_mesh_pat -layers {
    {{vertical_layer: metal6}   {width: 0.6} {spacing: interleaving} {pitch: 6.0}}
    {{horizontal_layer: metal7} {width: 0.6} {spacing: interleaving} {pitch: 6.0}}
}

create_pg_std_cell_conn_pattern std_rail_pat -layers {metal1} -rail_width 0.17

set_pg_strategy core_ring_strat -core \
    -pattern {{name: core_ring_pat} {nets: {VDD VSS}} {offset: {0.5 0.5}}} \
    -extension {{stop: innermost_ring}}

set_pg_strategy core_mesh_strat -core \
    -pattern {{name: core_mesh_pat} {nets: {VDD VSS}}} \
    -extension {{stop: outermost_ring}}

set_pg_strategy std_rail_strat -core \
    -pattern {{name: std_rail_pat} {nets: {VDD VSS}}}

compile_pg -strategies {core_ring_strat core_mesh_strat std_rail_strat}

# Add tap cells if TAP cell exists in the NDM reference library
set tap_cells [get_lib_cells -quiet */TAP*]
if {[sizeof_collection $tap_cells] > 0} {
    create_tap_cells -lib_cell [index_collection $tap_cells 0] \
        -distance 30 -pattern stagger_every_other_row
}

check_pg_drc > ${proj_dir}/pnr/report/pnr_pg_drc.rpt
check_pg_connectivity > ${proj_dir}/pnr/report/pnr_pg_connectivity.rpt
save_block -as ${design}_3_power

#-----------------------------------------------------------------------------
# 4. Placement & Physical Optimization
#-----------------------------------------------------------------------------
set_app_options -name place.coarse.continue_on_missing_scandef -value true
set_app_options -name opt.area.effort -value high
set_app_options -name place_opt.final_place.effort -value high

check_design -checks pre_placement_stage > ${proj_dir}/pnr/report/pnr_pre_place_check.rpt
place_opt
connect_pg_net -automatic
check_legality > ${proj_dir}/pnr/report/pnr_place_legality.rpt
save_block -as ${design}_4_placed

#-----------------------------------------------------------------------------
# 5. Clock Tree Synthesis (CTS)
#-----------------------------------------------------------------------------
check_design -checks pre_clock_tree_stage > ${proj_dir}/pnr/report/pnr_pre_cts_check.rpt

set clk_buf_cells [get_lib_cells -quiet */CLKBUF*]
if {[sizeof_collection $clk_buf_cells] > 0} {
    set_lib_cell_purpose -include cts $clk_buf_cells
}

create_routing_rule clock_ndr \
    -widths   {metal3 0.14 metal4 0.28 metal5 0.28} \
    -spacings {metal3 0.14 metal4 0.28 metal5 0.28}

set_clock_routing_rules -clocks [get_clocks clk] \
    -rules clock_ndr \
    -min_routing_layer metal3 \
    -max_routing_layer metal5

set_clock_tree_options -clocks [get_clocks clk] -target_skew 0.5

clock_opt
connect_pg_net -automatic
report_clock_qor -type summary > ${proj_dir}/pnr/report/pnr_cts_summary.rpt
report_clock_timing -type summary > ${proj_dir}/pnr/report/pnr_cts_timing.rpt
save_block -as ${design}_5_cts

#-----------------------------------------------------------------------------
# 6. Signal Routing & Hold Fixing
#-----------------------------------------------------------------------------
check_design -checks pre_route_stage > ${proj_dir}/pnr/report/pnr_pre_route_check.rpt

set_app_options -name route.global.timing_driven -value true
set_app_options -name route.track.timing_driven -value true
set_app_options -name route.detail.timing_driven -value true
set_app_options -name route.global.crosstalk_driven -value true
set_app_options -name route.track.crosstalk_driven -value true
set_app_options -name time.si_enable_analysis -value true
set_app_options -name opt.common.enable_hold_fix -value true

set hold_bufs [get_lib_cells -quiet {*/BUF_X2 */BUF_X1}]
if {[sizeof_collection $hold_bufs] > 0} {
    set_lib_cell_purpose -include hold $hold_bufs
}

route_auto
route_opt
connect_pg_net -automatic
save_block -as ${design}_6_routed

# Report physical utilization BEFORE filler insertion (true logic utilization)
report_utilization > ${proj_dir}/pnr/report/pnr_physical_pre_fill.rpt

#-----------------------------------------------------------------------------
# 7. Chip Finishing (Filler Cells & ECO Cleanup)
#-----------------------------------------------------------------------------
create_stdcell_fillers -lib_cells {*/FILLCELL_X32 */FILLCELL_X16 */FILLCELL_X8 */FILLCELL_X4 */FILLCELL_X2 */FILLCELL_X1}
connect_pg_net -automatic
route_eco -open_net_driven true
remove_stdcell_fillers_with_violation

#-----------------------------------------------------------------------------
# 8. Post-Layout Verification & Sign-Off Reports
#-----------------------------------------------------------------------------
check_routes > ${proj_dir}/pnr/report/pnr_drc.rpt
check_lvs -open_reporting detailed -short_reporting detailed > ${proj_dir}/pnr/report/pnr_lvs.rpt
check_pg_drc > ${proj_dir}/pnr/report/pnr_pg_drc_final.rpt
check_pg_connectivity > ${proj_dir}/pnr/report/pnr_pg_connectivity_final.rpt
check_legality -verbose > ${proj_dir}/pnr/report/pnr_legality.rpt

report_timing -delay_type max -crosstalk_delta -max_paths 10 > ${proj_dir}/pnr/report/pnr_timing_setup.rpt
report_timing -delay_type min -crosstalk_delta -max_paths 10 > ${proj_dir}/pnr/report/pnr_timing_hold.rpt
report_qor > ${proj_dir}/pnr/report/pnr_qor.rpt
report_utilization > ${proj_dir}/pnr/report/pnr_physical_post_fill.rpt
report_design -all > ${proj_dir}/pnr/report/pnr_design.rpt
report_congestion > ${proj_dir}/pnr/report/pnr_congestion.rpt
report_power -hierarchy > ${proj_dir}/pnr/report/pnr_power.rpt

save_block -as ${design}_7_signoff_final

#-----------------------------------------------------------------------------
# 9. Stream-Out GDSII, Netlists, Parasitics (SPEF), and SDF
#-----------------------------------------------------------------------------
set stdcell_gds "${sc_dir}/lib/Back_End/gds/NangateOpenCellLibrary.gds"
if {[file exists $stdcell_gds]} {
    write_gds -layer_map ${sc_dir}/tech/strmout/FreePDK45_10m_gdsout.map \
        -merge_files [list $stdcell_gds] \
        -hierarchy all -fill include ${proj_dir}/pnr/output/${design}.gds
} else {
    write_gds -layer_map ${sc_dir}/tech/strmout/FreePDK45_10m_gdsout.map \
        -hierarchy all -fill include ${proj_dir}/pnr/output/${design}.gds
}

change_names -rules verilog -hierarchy
write_verilog -include {pg_netlist} \
    -exclude {leaf_module_declarations physical_only_cells filler_cells} \
    ${proj_dir}/pnr/output/${design}_icc2.v
write_verilog \
    -exclude {pg_objects leaf_module_declarations physical_only_cells filler_cells} \
    ${proj_dir}/pnr/output/${design}_icc2_nopg.v

write_parasitics -output ${proj_dir}/pnr/output/${design}
write_sdf -version 3.0 ${proj_dir}/pnr/output/${design}_icc2.sdf

save_lib
close_blocks -force
close_lib

puts "=== ICC2 physical design complete for ${design}. Outputs in ${proj_dir}/pnr/output/, reports in ${proj_dir}/pnr/report/ ==="
exit
