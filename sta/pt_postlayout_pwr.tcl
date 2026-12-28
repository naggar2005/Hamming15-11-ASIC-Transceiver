#-----------------------------------------------------------------------------
# File        : sta/pt_postlayout_pwr.tcl
# Description : PrimeTime PX Post-Layout VCD-Based Power Analysis
#               Annotates extracted SPEF parasitics and post-layout GLS VCD.
# Usage       : PT_PWR_MODE=averaged   pt_shell -f pt_postlayout_pwr.tcl
#               PT_PWR_MODE=time_based pt_shell -f pt_postlayout_pwr.tcl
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

if {[info exists ::env(PT_PWR_MODE)] && $::env(PT_PWR_MODE) ne ""} {
    set pwr_mode $::env(PT_PWR_MODE)
} else {
    set pwr_mode "averaged"
}

if {$pwr_mode ne "averaged" && $pwr_mode ne "time_based"} {
    puts stderr "\[ERROR\] Unsupported PT_PWR_MODE '${pwr_mode}'. Use 'averaged' or 'time_based'."
    exit 1
}

set lib_dir "${sc_dir}/lib/Front_End/Liberty/NLDM"
set rpt_dir "${proj_dir}/sta/report"
file mkdir $rpt_dir

set pnr_vcd "${proj_dir}/sim/waves/${design}_pnr.vcd"
if {[file exists $pnr_vcd]} {
    set vcd_file $pnr_vcd
} else {
    set vcd_file "${proj_dir}/sim/waves/${design}.vcd"
}
if {![file exists $vcd_file]} {
    puts stderr "\[ERROR\] VCD file not found: ${vcd_file}"
    exit 1
}

puts "\[PT-PX\] Mode: ${pwr_mode}"
puts "\[PT-PX\] VCD : ${vcd_file}"

set_app_var power_enable_analysis TRUE
set_app_var power_analysis_mode $pwr_mode

proc parse_pwr_val {txt label} {
    set pat "${label}\\s*=\\s*(\\S+)"
    if {[regexp $pat $txt -> val]} {
        return $val
    }
    return "N/A"
}

proc pick_spef {proj_dir design corner} {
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
    return $spef_file
}

set summary_path "${rpt_dir}/postlayout_pwr_summary.rpt"

if {$pwr_mode eq "averaged"} {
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

    set sum_fp [open $summary_path w]
    puts $sum_fp "=== Post-Layout VCD-Based Averaged Power Summary (${design}) ==="
    puts $sum_fp "VCD File : ${vcd_file}"
    puts $sum_fp [format "%-38s | %-11s | %-11s | %-11s | %-11s" "Library Corner" "Int (uW)" "Switch (uW)" "Leak (uW)" "Total (uW)"]
    puts $sum_fp [string repeat "-" 94]

    foreach db $db_files {
        set corner [file rootname $db]
        set_app_var search_path $lib_dir
        set_app_var target_library $db
        set_app_var link_library "* $db"

        read_verilog ${proj_dir}/pnr/output/${design}_icc2_nopg.v
        current_design $design
        link
        read_sdc ${proj_dir}/syn/output/${design}.sdc
        set_propagated_clock [all_clocks]

        set spef_file [pick_spef $proj_dir $design $corner]
        puts "\[PT-PX\] Corner ${corner}: SPEF = ${spef_file}"
        read_parasitics -format spef $spef_file
        read_vcd -strip_path tb_hamming_transceiver/dut $vcd_file

        check_power
        update_power

        redirect -variable pwr_out { report_power }
        report_power > ${rpt_dir}/post_pwr_${corner}.rpt
        report_power -hierarchy > ${rpt_dir}/post_pwr_${corner}_hier.rpt
        if {$corner eq "NangateOpenCellLibrary_ss0p95vn40c"} {
            report_switching_activity > ${rpt_dir}/post_pwr_activity.rpt
        }

        set p_int [parse_pwr_val $pwr_out "Cell Internal Power"]
        set p_sw  [parse_pwr_val $pwr_out "Net Switching Power"]
        set p_lk  [parse_pwr_val $pwr_out "Cell Leakage Power"]
        set p_tot [parse_pwr_val $pwr_out "Total Power"]

        if {$p_int ne "N/A"} { set p_int_uw [format "%.3f" [expr {$p_int * 1e6}]] } else { set p_int_uw "N/A" }
        if {$p_sw  ne "N/A"} { set p_sw_uw  [format "%.3f" [expr {$p_sw  * 1e6}]] } else { set p_sw_uw  "N/A" }
        if {$p_lk  ne "N/A"} { set p_lk_uw  [format "%.3f" [expr {$p_lk  * 1e6}]] } else { set p_lk_uw  "N/A" }
        if {$p_tot ne "N/A"} { set p_tot_uw [format "%.3f" [expr {$p_tot * 1e6}]] } else { set p_tot_uw "N/A" }

        puts $sum_fp [format "%-38s | %-11s | %-11s | %-11s | %-11s" $corner $p_int_uw $p_sw_uw $p_lk_uw $p_tot_uw]

        if {[sizeof_collection [get_designs -quiet *]] > 0} {
            remove_design -all
        }
        if {[sizeof_collection [get_libs -quiet *]] > 0} {
            remove_lib -all
        }
    }

    close $sum_fp
    puts "=== Post-layout averaged power summary written to ${summary_path} ==="
} else {
    set tb_dbs [list \
        "NangateOpenCellLibrary_ss0p95vn40c.db" \
        "NangateOpenCellLibrary_tt1p1v25c.db" \
    ]

    if {[file exists $summary_path]} {
        set sum_fp [open $summary_path a]
        puts $sum_fp ""
    } else {
        set sum_fp [open $summary_path w]
    }
    puts $sum_fp "=== Post-Layout Time-Based Power Summary (${design}) ==="
    puts $sum_fp "VCD File : ${vcd_file}"
    puts $sum_fp [format "%-38s | %-10s | %-10s | %-10s | %-10s | %-10s | %-11s | %-8s | %-8s" \
        "Library Corner" "Int (uW)" "Sw (uW)" "Leak (uW)" "Tot (uW)" "Peak (mW)" "Peak T(ns)" "Glitch" "X-Tran"]
    puts $sum_fp [string repeat "-" 132]

    foreach db $tb_dbs {
        set corner [file rootname $db]
        set_app_var search_path $lib_dir
        set_app_var target_library $db
        set_app_var link_library "* $db"

        read_verilog ${proj_dir}/pnr/output/${design}_icc2_nopg.v
        current_design $design
        link
        read_sdc ${proj_dir}/syn/output/${design}.sdc
        set_propagated_clock [all_clocks]

        set spef_file [pick_spef $proj_dir $design $corner]
        puts "\[PT-PX\] Time-based corner ${corner}: SPEF = ${spef_file}"
        read_parasitics -format spef $spef_file
        read_vcd -strip_path tb_hamming_transceiver/dut $vcd_file

        if {$corner eq "NangateOpenCellLibrary_ss0p95vn40c"} {
            set fsdb_base "${rpt_dir}/${design}_pwr_ss0p95vn40c"
            set_power_analysis_options -waveform_format fsdb -waveform_output $fsdb_base
        } else {
            set_power_analysis_options -waveform_format none
        }

        update_power

        redirect -variable pwr_out { report_power }
        report_power > ${rpt_dir}/post_pwr_timebased_${corner}.rpt
        report_power -hierarchy > ${rpt_dir}/post_pwr_timebased_${corner}_hier.rpt

        set p_int  [parse_pwr_val $pwr_out "Cell Internal Power"]
        set p_sw   [parse_pwr_val $pwr_out "Net Switching Power"]
        set p_lk   [parse_pwr_val $pwr_out "Cell Leakage Power"]
        set p_tot  [parse_pwr_val $pwr_out "Total Power"]
        set p_peak [parse_pwr_val $pwr_out "Peak Power"]
        set p_time [parse_pwr_val $pwr_out "Peak Time"]
        set p_gl   [parse_pwr_val $pwr_out "Glitching Power"]
        set p_xt   [parse_pwr_val $pwr_out "X Transition Power"]

        if {$p_int  ne "N/A"} { set p_int_uw  [format "%.3f" [expr {$p_int  * 1e6}]] } else { set p_int_uw  "N/A" }
        if {$p_sw   ne "N/A"} { set p_sw_uw   [format "%.3f" [expr {$p_sw   * 1e6}]] } else { set p_sw_uw   "N/A" }
        if {$p_lk   ne "N/A"} { set p_lk_uw   [format "%.3f" [expr {$p_lk   * 1e6}]] } else { set p_lk_uw   "N/A" }
        if {$p_tot  ne "N/A"} { set p_tot_uw  [format "%.3f" [expr {$p_tot  * 1e6}]] } else { set p_tot_uw  "N/A" }
        if {$p_peak ne "N/A"} { set p_peak_mw [format "%.3f" [expr {$p_peak * 1e3}]] } else { set p_peak_mw "N/A" }

        puts $sum_fp [format "%-38s | %-10s | %-10s | %-10s | %-10s | %-10s | %-11s | %-8s | %-8s" \
            $corner $p_int_uw $p_sw_uw $p_lk_uw $p_tot_uw $p_peak_mw $p_time $p_gl $p_xt]

        if {[sizeof_collection [get_designs -quiet *]] > 0} {
            remove_design -all
        }
        if {[sizeof_collection [get_libs -quiet *]] > 0} {
            remove_lib -all
        }
    }

    close $sum_fp
    puts "=== Post-layout time-based power summary appended to ${summary_path} ==="
}

exit
