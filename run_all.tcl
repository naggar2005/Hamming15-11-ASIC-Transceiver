#!/usr/bin/env tclsh
#-----------------------------------------------------------------------------
# File        : run_all.tcl
# Description : Bonus Requirement 2 — Single Master TCL Script to orchestrate
#               the complete Hamming (15,11) RTL-to-GDSII project flow.
# Usage       : tclsh run_all.tcl [all|dirs|matlab|sim_rtl|verify_golden|syn|
#                                  ppa|formality|sta_pre|gls_syn|ndm|pnr|
#                                  sta_post|formality_pnr|gls_pnr|pwr_post|clean]
#-----------------------------------------------------------------------------

set target "all"
if {$argc >= 1} {
    set target [lindex $argv 0]
}

set design "hamming_transceiver"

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

set ::env(PROJECT_DIR)   $proj_dir
set ::env(NANGATE45_DIR) $sc_dir

if {[file isdirectory $proj_dir]} {
    set root_dir $proj_dir
} else {
    set root_dir [pwd]
}

proc make_dirs {} {
    set dir_list [list \
        "logs" \
        "matlab/vectors" \
        "sim/logs" \
        "sim/waves" \
        "syn/report" \
        "syn/output" \
        "syn/work" \
        "formality/report" \
        "sta/report" \
        "pnr/ndm" \
        "pnr/report" \
        "pnr/output" \
        "docs" \
    ]
    foreach d $dir_list {
        file mkdir $d
    }
    puts "\[DIRS\] All project directories ready."
}

proc run_in_dir {subdir cmd {log_name ""}} {
    global root_dir
    puts "\n>>> Executing in ${subdir}: ${cmd}"
    set wrapped $cmd
    if {$log_name ne ""} {
        set log_dir [file join $root_dir "logs"]
        file mkdir $log_dir
        set step_log [file join $log_dir "${log_name}.log"]
        set full_log [file join $log_dir "full_run.log"]
        set ts [clock format [clock seconds] -format "%Y-%m-%d %H:%M:%S"]
        set fp [open $full_log a]
        puts $fp "\n========== \[${ts}\] TARGET: ${log_name} =========="
        close $fp
        set wrapped "set -o pipefail; (${cmd}) 2>&1 | tee \"${step_log}\" | tee -a \"${full_log}\""
    }
    cd [file join $root_dir $subdir]
    set rc [catch {exec bash -c $wrapped >@ stdout 2>@ stderr} err]
    cd $root_dir
    if {$rc != 0} {
        puts stderr "\[ERROR\] Step failed in ${subdir}: ${err}"
        exit 1
    }
}

proc step_matlab {} {
    make_dirs
    run_in_dir "." "matlab -batch \"run('matlab/hamming15_11_golden.m')\"" "matlab"
}

proc step_sim_rtl {} {
    make_dirs
    run_in_dir "sim" "rm -rf work && vlib work && vmap work work && vlog -work work ../rtl/hamming_parity_gen.v ../rtl/hamming_syndrome_chk.v ../rtl/hamming_tx.v ../rtl/hamming_rx.v ../rtl/hamming_transceiver.v ../tb/tb_hamming_tx.v ../tb/tb_hamming_rx.v ../tb/tb_hamming_transceiver.v && vsim -c -voptargs=+acc -l logs/sim_tx.log work.tb_hamming_tx -do \"run -all; quit -f\" && vsim -c -voptargs=+acc -l logs/sim_rx.log work.tb_hamming_rx -do \"run -all; quit -f\" && vsim -c -voptargs=+acc -l logs/sim_transceiver.log work.tb_hamming_transceiver -do \"run -all; quit -f\"" "sim_rtl"
}

proc step_verify_golden {} {
    make_dirs
    run_in_dir "." "matlab -batch \"run('matlab/verify_rtl_against_matlab.m')\"" "verify_golden"
}

proc step_syn {} {
    make_dirs
    run_in_dir "syn" "dc_shell -f scripts/syn.tcl | tee report/syn.log" "syn"
}

proc step_ppa {} {
    make_dirs
    run_in_dir "syn" "dc_shell -f scripts/syn_ppa_exploration.tcl | tee report/ppa_explore.log" "ppa"
}

proc step_formality {} {
    make_dirs
    run_in_dir "formality" "fm_shell -f fm_rtl_vs_syn.tcl | tee report/fm_rtl_vs_syn.log" "formality"
}

proc step_sta_pre {} {
    make_dirs
    run_in_dir "sta" "pt_shell -f pt_prelayout_mc.tcl | tee report/pt_prelayout.log" "sta_pre"
}

proc step_gls_syn {} {
    make_dirs
    run_in_dir "sim" "vsim -c -do run_gls_syn.do" "gls_syn"
}

proc step_ndm {} {
    make_dirs
    run_in_dir "pnr" "icc2_lm_shell -f scripts/create_ndm.tcl < /dev/null | tee report/create_ndm.log" "ndm"
}

proc step_pnr {} {
    global root_dir
    make_dirs
    if {(![info exists ::env(NANGATE45_NDM)] || ![file exists $::env(NANGATE45_NDM)]) && ![file exists [file join $root_dir "pnr/ndm/nangate45.ndm"]]} {
        puts "\[PNR\] Building pnr/ndm/nangate45.ndm from PDK via icc2_lm_shell..."
        step_ndm
    }
    run_in_dir "pnr" "icc2_shell -f scripts/pnr.tcl < /dev/null | tee report/pnr.log" "pnr"
}

proc step_sta_post {} {
    make_dirs
    run_in_dir "sta" "pt_shell -f pt_postlayout_mc.tcl | tee report/pt_postlayout.log" "sta_post"
}

proc step_formality_pnr {} {
    make_dirs
    run_in_dir "formality" "fm_shell -f fm_syn_vs_pnr.tcl | tee report/fm_syn_vs_pnr.log" "formality_pnr"
}

proc step_gls_pnr {} {
    make_dirs
    run_in_dir "sim" "vsim -c -do run_gls_pnr.do" "gls_pnr"
}

proc step_pwr_post {} {
    make_dirs
    run_in_dir "sta" "PT_PWR_MODE=averaged pt_shell -f pt_postlayout_pwr.tcl | tee report/pt_postlayout_pwr.log && PT_PWR_MODE=time_based pt_shell -f pt_postlayout_pwr.tcl | tee report/pt_postlayout_pwr_tb.log" "pwr_post"
}

proc step_clean {} {
    global design
    set paths [list \
        "sim/work" "sim/work_gls_syn" "sim/work_gls_pnr" \
        "sim/modelsim.ini" "sim/transcript" "sim/vsim.wlf" \
        "syn/work" "syn/command.log" "syn/default.svf" "syn/filenames.log" \
        "formality/FM_WORK" "formality/formality.log" "formality/formality.lck" "formality/command.log" \
        "sta/command.log" "pnr/command.log" "pnr/icc2_command.log" "pnr/icc2_output.txt" "pnr/${design}.nlib" "pnr/ndm" \
    ]
    foreach p $paths {
        if {[file exists $p]} {
            file delete -force $p
        }
    }
    foreach pattern [list \
        "logs/*.log" \
        "syn/report/*.rpt" "syn/report/*.log" \
        "syn/output/*.v" "syn/output/*.sdc" "syn/output/*.ddc" "syn/output/*.sdf" "syn/output/*.svf" \
        "formality/report/*.rpt" "formality/report/*.log" \
        "sta/report/*.rpt" "sta/report/*.log" "sta/report/*.fsdb" \
        "pnr/report/*.rpt" "pnr/report/*.log" \
        "pnr/output/*.gds" "pnr/output/*.v" "pnr/output/*.spef" "pnr/output/*.sdf" \
    ] {
        foreach f [glob -nocomplain $pattern] {
            file delete -force $f
        }
    }
    puts "\[CLEAN\] Removed generated scratch, logs, reports, and EDA outputs."
}

switch -- $target {
    dirs          { make_dirs }
    matlab        { step_matlab }
    sim_rtl       { step_sim_rtl }
    verify_golden { step_verify_golden }
    syn           { step_syn }
    ppa           { step_ppa }
    formality     { step_formality }
    sta_pre       { step_sta_pre }
    gls_syn       { step_gls_syn }
    ndm           { step_ndm }
    pnr           { step_pnr }
    sta_post      { step_sta_post }
    formality_pnr { step_formality_pnr }
    gls_pnr       { step_gls_pnr }
    pwr_post      { step_pwr_post }
    clean         { step_clean }
    all {
        make_dirs
        step_matlab
        step_sim_rtl
        step_verify_golden
        step_syn
        step_formality
        step_sta_pre
        step_gls_syn
        step_pnr
        step_sta_post
        step_formality_pnr
        step_gls_pnr
        step_pwr_post
        puts "\n=== Complete RTL-to-GDSII flow finished ==="
    }
    default {
        puts stderr "Unknown target: ${target}"
        puts stderr "Valid targets: all dirs matlab sim_rtl verify_golden syn ppa formality sta_pre gls_syn ndm pnr sta_post formality_pnr gls_pnr pwr_post clean"
        exit 1
    }
}
