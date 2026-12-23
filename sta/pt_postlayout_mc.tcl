#-----------------------------------------------------------------------------
# File        : sta/pt_postlayout_mc.tcl
# Description : PrimeTime Multi-Corner Static Timing Analysis (Post-Layout)
#               Annotates extracted SPEF parasitics from IC Compiler II.
# Run from sta/ directory: pt_shell -f pt_postlayout_mc.tcl | tee report/pt_postlayout.log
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

set lib_dir "${sc_dir}/lib/Front_End/Liberty/NLDM"
file mkdir ${proj_dir}/sta/report

set db_files [lsort [glob -nocomplain -tails -directory $lib_dir "NangateOpenCellLibrary_*.db"]]
if {[llength $db_files] == 0} {
    set db_files [list \
        "NangateOpenCellLibrary_ff1p25v0c.db" \
        "NangateOpenCellLibrary_ff1p25vn40c.db" \
        "NangateOpenCellLibrary_ss0p95v125c.db" \
        "NangateOpenCellLibrary_ss0p95vn40c.db" \
        "NangateOpenCellLibrary_tt1p1v25c.db" \
    ]
}

set sum_fp [open "${proj_dir}/sta/report/postlayout_mc_summary.rpt" w]
puts $sum_fp "=== Post-Layout Multi-Corner STA Summary (${design}) ==="
puts $sum_fp [format "%-42s | %-12s | %-12s" "Library Corner" "Setup WNS" "Hold WNS"]
puts $sum_fp [string repeat "-" 74]

set sdf_written 0
set corner_idx 0
set num_corners [llength $db_files]

foreach db $db_files {
    incr corner_idx
    set corner [file rootname $db]

    set_app_var search_path $lib_dir
    set_app_var target_library $db
    set_app_var link_library   "* $db"

    read_verilog ${proj_dir}/pnr/output/${design}_icc2_nopg.v
    current_design $design
    link
    read_sdc ${proj_dir}/syn/output/${design}.sdc
    set_propagated_clock [all_clocks]
    set spef_file "${proj_dir}/pnr/output/${design}.spef"
    if {[string match "*ss*" $corner]} {
        set spef_pref [lsort [glob -nocomplain "${proj_dir}/pnr/output/${design}*.spef*max*"]]
    } else {
        set spef_pref [lsort [glob -nocomplain "${proj_dir}/pnr/output/${design}*.spef*min*"]]
    }
    if {[llength $spef_pref] > 0} {
        set spef_file [lindex $spef_pref 0]
    } elseif {![file exists $spef_file]} {
        set spef_candidates [lsort [glob -nocomplain "${proj_dir}/pnr/output/${design}*.spef*"]]
        if {[llength $spef_candidates] > 0} {
            set spef_file [lindex $spef_candidates 0]
        }
    }
    puts "\[STA\] Corner ${corner}: reading parasitics from ${spef_file}"
    read_parasitics -format spef $spef_file
    update_timing

    report_timing -delay_type max -max_paths 10 > ${proj_dir}/sta/report/post_${corner}_setup.rpt
    report_timing -delay_type min -max_paths 10 > ${proj_dir}/sta/report/post_${corner}_hold.rpt
    report_qor > ${proj_dir}/sta/report/post_${corner}_qor.rpt

    if {$corner eq "NangateOpenCellLibrary_ss0p95vn40c" || ($corner_idx == $num_corners && !$sdf_written)} {
        write_sdf -version 3.0 -context verilog ${proj_dir}/pnr/output/${design}_icc2.sdf
        set sdf_written 1
    }

    set sp [get_timing_paths -delay_type max -nworst 1]
    set hp [get_timing_paths -delay_type min -nworst 1]
    set setup_wns [get_attribute $sp slack]
    set hold_wns  [get_attribute $hp slack]
    if {$setup_wns eq ""} { set setup_wns "N/A" }
    if {$hold_wns  eq ""} { set hold_wns  "N/A" }

    puts $sum_fp [format "%-42s | %-12s | %-12s" $corner $setup_wns $hold_wns]

    if {[sizeof_collection [get_designs -quiet *]] > 0} {
        remove_design -all
    }
    if {[sizeof_collection [get_libs -quiet *]] > 0} {
        remove_lib -all
    }
}

close $sum_fp
if {$sdf_written} {
    puts "=== Post-layout SDF written to ${proj_dir}/pnr/output/${design}_icc2.sdf ==="
}
puts "=== Post-layout multi-corner STA complete. Summary: ${proj_dir}/sta/report/postlayout_mc_summary.rpt ==="
exit
