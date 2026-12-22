# QuestaSim / ModelSim RTL Simulation Script
# Compiles all RTL & testbenches and runs the selected top testbench.
# Usage from sim/ directory:
#   vsim -c -do run_rtl_sim.do                            (runs tb_hamming_transceiver)
#   vsim -c -do "set TB_TOP tb_hamming_tx; do run_rtl_sim.do"
#   vsim -c -do "set TB_TOP tb_hamming_rx; do run_rtl_sim.do"
# Or run all three sequentially via: make sim_rtl  OR  tclsh run_all.tcl sim_rtl
onerror {quit -code 1}
file mkdir logs waves

if {![info exists TB_TOP]} {
    set TB_TOP tb_hamming_transceiver
}

if {[file exists work/_info]} {
    vdel -lib work -all
}
vlib work
vmap work work

vlog -work work \
    ../rtl/hamming_parity_gen.v \
    ../rtl/hamming_syndrome_chk.v \
    ../rtl/hamming_tx.v \
    ../rtl/hamming_rx.v \
    ../rtl/hamming_transceiver.v \
    ../tb/tb_hamming_tx.v \
    ../tb/tb_hamming_rx.v \
    ../tb/tb_hamming_transceiver.v

vsim -c -voptargs="+acc" -l logs/sim_${TB_TOP}.log work.${TB_TOP}
run -all
quit -f
