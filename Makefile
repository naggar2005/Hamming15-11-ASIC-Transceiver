#=============================================================================
# Master Makefile for Hamming (15,11) Error-Detecting Packet Transceiver
# Bonus Requirement 2: Single automated entry point for all project steps.
# Usage: make [all|dirs|matlab|sim_rtl|verify_golden|syn|ppa|formality|
#              sta_pre|gls_syn|ndm|pnr|sta_post|formality_pnr|gls_pnr|
#              pwr_post|package|clean_logs|clean]
# All step logs are saved to logs/<target>.log and appended to logs/full_run.log.
#=============================================================================

SHELL         := /bin/bash
DESIGN        := hamming_transceiver
PROJECT_DIR   ?= /home/ICer/Hamming15-11-ASIC-Transceiver
NANGATE45_DIR ?= /home/ICer/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12
LOG_DIR       := $(CURDIR)/logs
export PROJECT_DIR NANGATE45_DIR

.PHONY: all dirs matlab sim_rtl verify_golden syn ppa formality sta_pre gls_syn \
        ndm pnr sta_post formality_pnr gls_pnr pwr_post package clean_logs clean

all: dirs matlab sim_rtl verify_golden syn formality sta_pre gls_syn pnr sta_post formality_pnr gls_pnr pwr_post
	@echo "=== Complete RTL-to-GDSII flow finished ==="

dirs:
	@mkdir -p logs matlab/vectors sim/logs sim/waves syn/report syn/output \
	          formality/report sta/report pnr/ndm pnr/report pnr/output docs
	@echo "[DIRS] Verified project directory structure."

matlab: dirs
	@set -o pipefail; \
	printf '\n========== [%s] TARGET: $@ ==========\n' "$$(date '+%Y-%m-%d %H:%M:%S')" >> "$(LOG_DIR)/full_run.log"; \
	matlab -batch "run('matlab/hamming15_11_golden.m')" 2>&1 | tee "$(LOG_DIR)/$@.log" | tee -a "$(LOG_DIR)/full_run.log"

sim_rtl: dirs
	@set -o pipefail; \
	printf '\n========== [%s] TARGET: $@ ==========\n' "$$(date '+%Y-%m-%d %H:%M:%S')" >> "$(LOG_DIR)/full_run.log"; \
	(cd sim && rm -rf work && vlib work && vmap work work && \
	vlog -work work ../rtl/hamming_parity_gen.v ../rtl/hamming_syndrome_chk.v \
	    ../rtl/hamming_tx.v ../rtl/hamming_rx.v ../rtl/hamming_transceiver.v \
	    ../tb/tb_hamming_tx.v ../tb/tb_hamming_rx.v ../tb/tb_hamming_transceiver.v && \
	vsim -c -voptargs="+acc" -l logs/sim_tx.log work.tb_hamming_tx -do "run -all; quit -f" && \
	vsim -c -voptargs="+acc" -l logs/sim_rx.log work.tb_hamming_rx -do "run -all; quit -f" && \
	vsim -c -voptargs="+acc" -l logs/sim_transceiver.log work.tb_hamming_transceiver -do "run -all; quit -f") \
	2>&1 | tee "$(LOG_DIR)/$@.log" | tee -a "$(LOG_DIR)/full_run.log"

verify_golden: dirs
	@set -o pipefail; \
	printf '\n========== [%s] TARGET: $@ ==========\n' "$$(date '+%Y-%m-%d %H:%M:%S')" >> "$(LOG_DIR)/full_run.log"; \
	matlab -batch "run('matlab/verify_rtl_against_matlab.m')" 2>&1 | tee "$(LOG_DIR)/$@.log" | tee -a "$(LOG_DIR)/full_run.log"

syn: dirs
	@set -o pipefail; \
	printf '\n========== [%s] TARGET: $@ ==========\n' "$$(date '+%Y-%m-%d %H:%M:%S')" >> "$(LOG_DIR)/full_run.log"; \
	(cd syn && dc_shell -f scripts/syn.tcl | tee report/syn.log) \
	2>&1 | tee "$(LOG_DIR)/$@.log" | tee -a "$(LOG_DIR)/full_run.log"

ppa: dirs
	@set -o pipefail; \
	printf '\n========== [%s] TARGET: $@ ==========\n' "$$(date '+%Y-%m-%d %H:%M:%S')" >> "$(LOG_DIR)/full_run.log"; \
	(cd syn && dc_shell -f scripts/syn_ppa_exploration.tcl | tee report/ppa_explore.log) \
	2>&1 | tee "$(LOG_DIR)/$@.log" | tee -a "$(LOG_DIR)/full_run.log"

formality: dirs
	@set -o pipefail; \
	printf '\n========== [%s] TARGET: $@ ==========\n' "$$(date '+%Y-%m-%d %H:%M:%S')" >> "$(LOG_DIR)/full_run.log"; \
	(cd formality && fm_shell -f fm_rtl_vs_syn.tcl | tee report/fm_rtl_vs_syn.log) \
	2>&1 | tee "$(LOG_DIR)/$@.log" | tee -a "$(LOG_DIR)/full_run.log"

sta_pre: dirs
	@set -o pipefail; \
	printf '\n========== [%s] TARGET: $@ ==========\n' "$$(date '+%Y-%m-%d %H:%M:%S')" >> "$(LOG_DIR)/full_run.log"; \
	(cd sta && pt_shell -f pt_prelayout_mc.tcl | tee report/pt_prelayout.log) \
	2>&1 | tee "$(LOG_DIR)/$@.log" | tee -a "$(LOG_DIR)/full_run.log"

gls_syn: dirs
	@set -o pipefail; \
	printf '\n========== [%s] TARGET: $@ ==========\n' "$$(date '+%Y-%m-%d %H:%M:%S')" >> "$(LOG_DIR)/full_run.log"; \
	(cd sim && vsim -c -do run_gls_syn.do) \
	2>&1 | tee "$(LOG_DIR)/$@.log" | tee -a "$(LOG_DIR)/full_run.log"

ndm: dirs
	@set -o pipefail; \
	printf '\n========== [%s] TARGET: $@ ==========\n' "$$(date '+%Y-%m-%d %H:%M:%S')" >> "$(LOG_DIR)/full_run.log"; \
	(cd pnr && icc2_lm_shell -f scripts/create_ndm.tcl < /dev/null | tee report/create_ndm.log) \
	2>&1 | tee "$(LOG_DIR)/$@.log" | tee -a "$(LOG_DIR)/full_run.log"

pnr: dirs
	@if [ -z "$${NANGATE45_NDM:-}" ] && [ ! -e pnr/ndm/nangate45.ndm ]; then \
		echo "[PNR] Building pnr/ndm/nangate45.ndm from PDK via icc2_lm_shell..."; \
		$(MAKE) ndm; \
	fi
	@set -o pipefail; \
	printf '\n========== [%s] TARGET: $@ ==========\n' "$$(date '+%Y-%m-%d %H:%M:%S')" >> "$(LOG_DIR)/full_run.log"; \
	(cd pnr && icc2_shell -f scripts/pnr.tcl < /dev/null | tee report/pnr.log) \
	2>&1 | tee "$(LOG_DIR)/$@.log" | tee -a "$(LOG_DIR)/full_run.log"

sta_post: dirs
	@set -o pipefail; \
	printf '\n========== [%s] TARGET: $@ ==========\n' "$$(date '+%Y-%m-%d %H:%M:%S')" >> "$(LOG_DIR)/full_run.log"; \
	(cd sta && pt_shell -f pt_postlayout_mc.tcl | tee report/pt_postlayout.log) \
	2>&1 | tee "$(LOG_DIR)/$@.log" | tee -a "$(LOG_DIR)/full_run.log"

formality_pnr: dirs
	@set -o pipefail; \
	printf '\n========== [%s] TARGET: $@ ==========\n' "$$(date '+%Y-%m-%d %H:%M:%S')" >> "$(LOG_DIR)/full_run.log"; \
	(cd formality && fm_shell -f fm_syn_vs_pnr.tcl | tee report/fm_syn_vs_pnr.log) \
	2>&1 | tee "$(LOG_DIR)/$@.log" | tee -a "$(LOG_DIR)/full_run.log"

gls_pnr: dirs
	@set -o pipefail; \
	printf '\n========== [%s] TARGET: $@ ==========\n' "$$(date '+%Y-%m-%d %H:%M:%S')" >> "$(LOG_DIR)/full_run.log"; \
	(cd sim && vsim -c -do run_gls_pnr.do) \
	2>&1 | tee "$(LOG_DIR)/$@.log" | tee -a "$(LOG_DIR)/full_run.log"

pwr_post: dirs
	@set -o pipefail; \
	printf '\n========== [%s] TARGET: $@ ==========\n' "$$(date '+%Y-%m-%d %H:%M:%S')" >> "$(LOG_DIR)/full_run.log"; \
	(cd sta && PT_PWR_MODE=averaged pt_shell -f pt_postlayout_pwr.tcl | tee report/pt_postlayout_pwr.log && \
	 PT_PWR_MODE=time_based pt_shell -f pt_postlayout_pwr.tcl | tee report/pt_postlayout_pwr_tb.log) \
	2>&1 | tee "$(LOG_DIR)/$@.log" | tee -a "$(LOG_DIR)/full_run.log"

package:
	@rm -f ASIC_Project_Submission.zip
	@TMP_DIR="/tmp/asic_pkg_$$$$"; \
	rm -rf "$$TMP_DIR" && mkdir -p "$$TMP_DIR/ASIC_Project"; \
	cp docs/ASIC_Project_Report.pdf "$$TMP_DIR/ASIC_Project_Report.pdf"; \
	cp -r . "$$TMP_DIR/ASIC_Project/" 2>/dev/null || true; \
	rm -rf "$$TMP_DIR/ASIC_Project/.git" \
	       "$$TMP_DIR/ASIC_Project/sim/work" \
	       "$$TMP_DIR/ASIC_Project/sim/work_gls_syn" \
	       "$$TMP_DIR/ASIC_Project/sim/work_gls_pnr" \
	       "$$TMP_DIR/ASIC_Project/formality/FM_WORK" \
	       "$$TMP_DIR/ASIC_Project/pnr/$(DESIGN).nlib" \
	       "$$TMP_DIR/ASIC_Project/pnr/ndm" \
	       "$$TMP_DIR/ASIC_Project/syn/work" \
	       "$$TMP_DIR/ASIC_Project/ASIC_Project_Submission.zip" \
	       "$$TMP_DIR/ASIC_Project/sim/modelsim.ini" \
	       "$$TMP_DIR/ASIC_Project/sim/transcript"; \
	find "$$TMP_DIR/ASIC_Project" \( -name "*.wlf" -o -name "*.lck" -o -name "*.vstf" \) -delete; \
	(cd "$$TMP_DIR" && zip -r "$(CURDIR)/ASIC_Project_Submission.zip" ASIC_Project_Report.pdf ASIC_Project); \
	rm -rf "$$TMP_DIR"; \
	echo "Packaged: $(CURDIR)/ASIC_Project_Submission.zip"

clean_logs:
	@rm -rf logs/*.log
	@echo "[CLEAN] Removed logs/*.log."

clean:
	@rm -rf logs/*.log
	@rm -rf sim/work sim/work_gls_syn sim/work_gls_pnr sim/modelsim.ini sim/transcript sim/*.wlf
	@rm -rf syn/work syn/command.log syn/default.svf syn/*.pvl syn/*.syn syn/*.mr syn/filenames.log syn/alifiles*
	@rm -rf formality/FM_WORK formality/formality.log formality/formality.lck formality/command.log
	@rm -rf sta/command.log pnr/command.log pnr/icc2_command.log pnr/icc2_output.txt pnr/$(DESIGN).nlib pnr/ndm
	@rm -rf syn/report/*.rpt syn/report/*.log syn/output/*.v syn/output/*.sdc syn/output/*.ddc syn/output/*.sdf syn/output/*.svf
	@rm -rf formality/report/*.rpt formality/report/*.log
	@rm -rf sta/report/*.rpt sta/report/*.log sta/report/*.fsdb
	@rm -rf pnr/report/*.rpt pnr/report/*.log pnr/output/*.gds pnr/output/*.v pnr/output/*.spef* pnr/output/*.sdf
	@echo "[CLEAN] Removed generated scratch, logs, reports, and EDA outputs."
