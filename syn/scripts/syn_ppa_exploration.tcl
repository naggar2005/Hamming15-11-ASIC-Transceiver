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

file mkdir ${proj_dir}/syn/report ${proj_dir}/syn/output ${proj_dir}/syn/work

set_app_var search_path "${sc_dir}/lib/Front_End/Liberty/NLDM ${proj_dir}/rtl"
set_app_var target_library "NangateOpenCellLibrary_ss0p95vn40c.db"
set_app_var link_library   "* NangateOpenCellLibrary_ss0p95vn40c.db"
define_design_lib work -path ${proj_dir}/syn/work

set rtl_files [list \
    ${proj_dir}/rtl/hamming_parity_gen.v \
    ${proj_dir}/rtl/hamming_syndrome_chk.v \
    ${proj_dir}/rtl/hamming_tx.v \
    ${proj_dir}/rtl/hamming_rx.v \
    ${proj_dir}/rtl/hamming_transceiver.v \
]

#-----------------------------------------------------------------------------
# 1. Maximum Clock Frequency (Fmax) Sweep
#-----------------------------------------------------------------------------
set periods [list 4.0 2.0 1.0 0.75 0.5]
set fmax_fp [open "${proj_dir}/syn/report/fmax_summary.rpt" w]
puts $fmax_fp "=== Fmax Exploration Summary (${design}) ==="
puts $fmax_fp [format "%-12s | %-12s | %-12s | %-14s | %-12s" "T_clk (ns)" "WNS (ns)" "T_min (ns)" "Fmax (MHz)" "Area (um^2)"]
puts $fmax_fp [string repeat "-" 72]

foreach p $periods {
    remove_design -all
    analyze -library work -format verilog $rtl_files
    elaborate $design -lib work
    current_design $design
    link

    set CLK_PERIOD $p
    source ${proj_dir}/syn/cons/cons.tcl
    compile -map_effort high

    set max_path [get_timing_paths -delay_type max -nworst 1]
    set wns [get_attribute $max_path slack]
    if {$wns eq ""} { set wns 0.0 }
    set t_min [expr {$p - $wns}]
    if {$t_min > 0.0} {
        set fmax [expr {1000.0 / $t_min}]
    } else {
        set fmax 0.0
    }
    set area 0.0
    foreach_in_collection c [get_cells -quiet -hier -filter "is_hierarchical == false"] {
        set ca [get_attribute -quiet $c area]
        if {$ca ne ""} {
            set area [expr {$area + $ca}]
        }
    }

    puts $fmax_fp [format "%-12.3f | %-12.4f | %-12.4f | %-14.2f | %-12.2f" $p $wns $t_min $fmax $area]
    report_timing -delay_type max -max_paths 3 > ${proj_dir}/syn/report/fmax_timing_${p}ns.rpt
    report_area > ${proj_dir}/syn/report/fmax_area_${p}ns.rpt
}
close $fmax_fp

#-----------------------------------------------------------------------------
# 2. Minimum Power Exploration (Clock Gating + Area Recovery)
#-----------------------------------------------------------------------------
set pwr_fp [open "${proj_dir}/syn/report/min_power_summary.rpt" w]
puts $pwr_fp "=== Minimum Power Exploration Summary (${design}) ==="
puts $pwr_fp "Strategies compared: baseline (4.0 ns), clock-gated (4.0 ns), relaxed low-power (100.0 ns + gate_clock)"
puts $pwr_fp [string repeat "-" 80]
close $pwr_fp

set lp_configs [list \
    [list "baseline_4ns"      4.0   0] \
    [list "gate_clock_4ns"    4.0   1] \
    [list "low_pwr_100ns"   100.0   1] \
]

foreach cfg $lp_configs {
    set tag      [lindex $cfg 0]
    set p        [lindex $cfg 1]
    set use_cg   [lindex $cfg 2]

    remove_design -all
    analyze -library work -format verilog $rtl_files
    elaborate $design -lib work
    current_design $design
    link

    set CLK_PERIOD $p
    source ${proj_dir}/syn/cons/cons.tcl

    if {$use_cg} {
        compile -gate_clock -map_effort high
    } else {
        compile -map_effort high
    }

    report_power -hierarchy > ${proj_dir}/syn/report/power_${tag}.rpt
    report_area             > ${proj_dir}/syn/report/area_${tag}.rpt
    report_qor              > ${proj_dir}/syn/report/qor_${tag}.rpt

    set pwr_fp [open "${proj_dir}/syn/report/min_power_summary.rpt" a]
    puts $pwr_fp "\n--- Config: ${tag} (CLK_PERIOD=${p} ns, gate_clock=${use_cg}) ---"
    puts $pwr_fp "  Detailed report: ${proj_dir}/syn/report/power_${tag}.rpt"
    puts $pwr_fp "  Area report    : ${proj_dir}/syn/report/area_${tag}.rpt"
    close $pwr_fp
}

puts "=== PPA exploration complete. Check ${proj_dir}/syn/report/fmax_summary.rpt and ${proj_dir}/syn/report/min_power_summary.rpt ==="
exit
