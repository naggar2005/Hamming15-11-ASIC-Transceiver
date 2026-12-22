# QuestaSim / ModelSim GUI Waveform Configuration
# Run from sim/ directory: vsim -do wave_transceiver.do
file mkdir logs waves work
vlib work
vmap work work

vlog -work work \
    ../rtl/hamming_parity_gen.v \
    ../rtl/hamming_syndrome_chk.v \
    ../rtl/hamming_tx.v \
    ../rtl/hamming_rx.v \
    ../rtl/hamming_transceiver.v \
    ../tb/tb_hamming_transceiver.v

vsim -voptargs=+acc work.tb_hamming_transceiver

add wave -divider "Clock & Reset"
add wave -color yellow /tb_hamming_transceiver/clk
add wave -color cyan   /tb_hamming_transceiver/rst_n

add wave -divider "TX Interface"
add wave /tb_hamming_transceiver/tx_start
add wave -radix hex /tb_hamming_transceiver/tx_data
add wave /tb_hamming_transceiver/tx_busy
add wave -radix hex /tb_hamming_transceiver/tx_link_out
add wave -radix binary /tb_hamming_transceiver/dut/u_tx/CS

add wave -divider "Channel Fault Injection"
add wave -color red -radix hex /tb_hamming_transceiver/err_mask
add wave -radix hex /tb_hamming_transceiver/rx_link_in

add wave -divider "RX Interface"
add wave -radix binary /tb_hamming_transceiver/dut/u_rx/CS
add wave -radix binary /tb_hamming_transceiver/dut/u_rx/syndrome
add wave /tb_hamming_transceiver/dut/u_rx/word_err
add wave -radix hex /tb_hamming_transceiver/rx_data
add wave -color green /tb_hamming_transceiver/rx_valid
add wave -color red   /tb_hamming_transceiver/rx_error

run 350ns
wave zoom full
