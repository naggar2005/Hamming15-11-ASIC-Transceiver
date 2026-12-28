# QuestaSim / ModelSim Post-Layout Gate-Level Simulation (GLS) Script
# Annotates hamming_transceiver_icc2.sdf
# Run from sim/ directory: vsim -c -do run_gls_pnr.do
onerror {quit -code 1}
file mkdir logs waves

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
set pdk_verilog "${sc_dir}/lib/Front_End/Verilog/NangateOpenCellLibrary.v"
set sdf_file "${proj_dir}/pnr/output/hamming_transceiver_icc2.sdf"

set use_recrem 0
if {[file exists $sdf_file]} {
    set sdf_fp [open $sdf_file r]
    set sdf_txt [read $sdf_fp]
    close $sdf_fp
    if {[regexp {\((RECREM|REMOVAL)\s} $sdf_txt]} {
        set use_recrem 1
    }
}

if {[file exists work_gls_pnr/_info]} {
    vdel -lib work_gls_pnr -all
}
vlib work_gls_pnr
vmap work work_gls_pnr

# Write a simulation-only copy of NangateOpenCellLibrary.v without self-referential
# ng_xbuf(RN/SN/SE[_d], ...x, 1'b1) feedback loops that deadlock flops to X at t=0.
proc sanitize_pdk_verilog {src dst} {
    set pdk_in [open $src r]
    set pdk_txt [read $pdk_in]
    close $pdk_in
    regsub -all {ng_xbuf\((RN|SN|SE)(_d)?,\s*(RN|SN|SE)x,\s*1'b1\);} $pdk_txt {// removed ng_xbuf feedback loop} pdk_txt
    set pdk_out [open $dst w]
    fconfigure $pdk_out -translation lf
    puts -nonewline $pdk_out $pdk_txt
    close $pdk_out
    return $dst
}
set pdk_sim_v [sanitize_pdk_verilog $pdk_verilog "work_gls_pnr/NangateOpenCellLibrary_gls.v"]

if {$use_recrem} {
    puts "\[GLS\] SDF contains RECREM/REMOVAL checks; compiling with +define+NTC +define+RECREM"
    vlog -work work_gls_pnr -timescale 1ns/1ps +define+NTC +define+RECREM +define+GLS_PNR \
        $pdk_sim_v \
        ${proj_dir}/pnr/output/hamming_transceiver_icc2_nopg.v \
        ${proj_dir}/tb/tb_hamming_transceiver.v
} else {
    puts "\[GLS\] SDF uses HOLD/RECOVERY checks; compiling with +define+NTC"
    vlog -work work_gls_pnr -timescale 1ns/1ps +define+NTC +define+GLS_PNR \
        $pdk_sim_v \
        ${proj_dir}/pnr/output/hamming_transceiver_icc2_nopg.v \
        ${proj_dir}/tb/tb_hamming_transceiver.v
}

vsim -c -voptargs="+acc" -l logs/sim_gls_pnr.log -t 1ps -sdfmax /tb_hamming_transceiver/dut=${sdf_file} work_gls_pnr.tb_hamming_transceiver
run -all
quit -f
