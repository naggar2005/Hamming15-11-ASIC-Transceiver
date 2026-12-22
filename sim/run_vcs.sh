#!/bin/bash
# Synopsys VCS simulation helper for Linux course VM
# Usage: ./run_vcs.sh [rtl|gls_syn|gls_pnr]
set -e

MODE="${1:-rtl}"
NANGATE45_DIR="${NANGATE45_DIR:-/home/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12}"
PDK_V="${NANGATE45_DIR}/lib/Front_End/Verilog/NangateOpenCellLibrary.v"

mkdir -p logs waves

case "$MODE" in
  rtl)
    echo "[VCS] Running RTL simulation..."
    vcs -full64 -sverilog \
      ../rtl/hamming_parity_gen.v \
      ../rtl/hamming_syndrome_chk.v \
      ../rtl/hamming_tx.v \
      ../rtl/hamming_rx.v \
      ../rtl/hamming_transceiver.v \
      ../tb/tb_hamming_tx.v \
      -o simv_tx && ./simv_tx | tee logs/sim_tx.log

    vcs -full64 -sverilog \
      ../rtl/hamming_parity_gen.v \
      ../rtl/hamming_syndrome_chk.v \
      ../rtl/hamming_tx.v \
      ../rtl/hamming_rx.v \
      ../rtl/hamming_transceiver.v \
      ../tb/tb_hamming_rx.v \
      -o simv_rx && ./simv_rx | tee logs/sim_rx.log

    vcs -full64 -sverilog \
      ../rtl/hamming_parity_gen.v \
      ../rtl/hamming_syndrome_chk.v \
      ../rtl/hamming_tx.v \
      ../rtl/hamming_rx.v \
      ../rtl/hamming_transceiver.v \
      ../tb/tb_hamming_transceiver.v \
      -o simv_top && ./simv_top | tee logs/sim_transceiver.log
    ;;
  gls_syn)
    echo "[VCS] Running Pre-Layout GLS with SDF..."
    vcs -full64 +define+SDF_SYN +neg_tchk -sdf max:tb_hamming_transceiver.dut:../syn/output/hamming_transceiver.sdf \
      "$PDK_V" \
      ../syn/output/hamming_transceiver.v \
      ../tb/tb_hamming_transceiver.v \
      -o simv_gls_syn && ./simv_gls_syn | tee logs/sim_gls_syn.log
    ;;
  gls_pnr)
    echo "[VCS] Running Post-Layout GLS with SDF..."
    vcs -full64 +define+SDF_PNR +neg_tchk -sdf max:tb_hamming_transceiver.dut:../pnr/output/hamming_transceiver_icc.sdf \
      "$PDK_V" \
      ../pnr/output/hamming_transceiver_icc_nopg.v \
      ../tb/tb_hamming_transceiver.v \
      -o simv_gls_pnr && ./simv_gls_pnr | tee logs/sim_gls_pnr.log
    ;;
  *)
    echo "Usage: $0 [rtl|gls_syn|gls_pnr]"
    exit 1
    ;;
esac
