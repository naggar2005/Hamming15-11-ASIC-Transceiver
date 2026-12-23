# QuestaSim / ModelSim Pre-Layout Gate-Level Simulation (GLS) Script
# Annotates hamming_transceiver.sdf
# Run from sim/ directory: vsim -c -do run_gls_syn.do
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

if {[file exists work_gls_syn/_info]} {
    vdel -lib work_gls_syn -all
}
vlib work_gls_syn
vmap work work_gls_syn

vlog -work work_gls_syn -timescale 1ns/1ps +define+NTC +define+RECREM \
    $pdk_verilog \
    ${proj_dir}/syn/output/hamming_transceiver.v \
    ${proj_dir}/tb/tb_hamming_transceiver.v

vsim -c -voptargs="+acc" -l logs/sim_gls_syn.log -t 1ps -sdfmax /tb_hamming_transceiver/dut=${proj_dir}/syn/output/hamming_transceiver.sdf work_gls_syn.tb_hamming_transceiver
run -all
quit -f
