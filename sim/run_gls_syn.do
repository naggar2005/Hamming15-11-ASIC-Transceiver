# QuestaSim / ModelSim Pre-Layout Gate-Level Simulation (GLS) Script
# Annotates ../syn/output/hamming_transceiver.sdf (Lecture 05 Slide 52)
# Run from sim/ directory: vsim -c -do run_gls_syn.do
onerror {quit -code 1}
file mkdir logs waves

if {[info exists ::env(NANGATE45_DIR)]} {
    set sc_dir $::env(NANGATE45_DIR)
} else {
    set sc_dir "/home/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12"
}
set pdk_verilog "${sc_dir}/lib/Front_End/Verilog/NangateOpenCellLibrary.v"

if {[file exists work_gls_syn/_info]} {
    vdel -lib work_gls_syn -all
}
vlib work_gls_syn
vmap work work_gls_syn

vlog -work work_gls_syn +define+SDF_SYN \
    $pdk_verilog \
    ../syn/output/hamming_transceiver.v \
    ../tb/tb_hamming_transceiver.v

vsim -c -voptargs="+acc" -l logs/sim_gls_syn.log -t 1ps +maxdelays -sdftyp /tb_hamming_transceiver/dut=../syn/output/hamming_transceiver.sdf work_gls_syn.tb_hamming_transceiver
run -all
quit -f
