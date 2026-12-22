#=============================================================================
# Master Makefile for Hamming (15,11) Error-Detecting Packet Transceiver
# Bonus Requirement 2: Single automated entry point for all project steps.
# Usage: make [all|dirs|matlab|sim_rtl|verify_golden|syn|ppa|formality|
#              sta_pre|gls_syn|pnr|sta_post|formality_pnr|gls_pnr|package|clean]
#=============================================================================

DESIGN        := hamming_transceiver
SIM_TOOL      ?= questa
NANGATE45_DIR ?= /home/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12
export NANGATE45_DIR

.PHONY: all dirs matlab sim_rtl verify_golden syn ppa formality sta_pre gls_syn \
        pnr sta_post formality_pnr gls_pnr package clean

all: dirs matlab sim_rtl verify_golden syn formality sta_pre gls_syn pnr sta_post formality_pnr gls_pnr
	@echo "=== Complete RTL-to-GDSII flow finished ==="

dirs:
	@mkdir -p matlab/vectors sim/logs sim/waves syn/report syn/output \
	          formality/report sta/report pnr/report pnr/output docs
	@echo "[DIRS] Verified project directory structure."

matlab: dirs
	@if command -v matlab >/dev/null 2>&1; then \
		matlab -batch "run('matlab/hamming15_11_golden.m')"; \
	else \
		echo "[MATLAB] MATLAB not found; using Python GF(2^4) reference generator."; \
		python3 matlab/generate_golden_vectors.py; \
	fi

sim_rtl: dirs
	@if [ "$(SIM_TOOL)" = "vcs" ]; then \
		cd sim && bash run_vcs.sh rtl; \
	else \
		cd sim && rm -rf work && vlib work && vmap work work && \
		vlog -work work ../rtl/hamming_parity_gen.v ../rtl/hamming_syndrome_chk.v \
		    ../rtl/hamming_tx.v ../rtl/hamming_rx.v ../rtl/hamming_transceiver.v \
		    ../tb/tb_hamming_tx.v ../tb/tb_hamming_rx.v ../tb/tb_hamming_transceiver.v && \
		vsim -c -voptargs="+acc" -l logs/sim_tx.log work.tb_hamming_tx -do "run -all; quit -f" && \
		vsim -c -voptargs="+acc" -l logs/sim_rx.log work.tb_hamming_rx -do "run -all; quit -f" && \
		vsim -c -voptargs="+acc" -l logs/sim_transceiver.log work.tb_hamming_transceiver -do "run -all; quit -f"; \
	fi

verify_golden:
	@if command -v matlab >/dev/null 2>&1; then \
		matlab -batch "run('matlab/verify_rtl_against_matlab.m')"; \
	else \
		python3 matlab/generate_golden_vectors.py --verify; \
	fi

syn: dirs
	cd syn && dc_shell -f scripts/syn.tcl | tee report/syn.log

ppa: dirs
	cd syn && dc_shell -f scripts/syn_ppa_exploration.tcl | tee report/ppa_explore.log

formality: dirs
	cd formality && fm_shell -f fm_rtl_vs_syn.tcl | tee report/fm_rtl_vs_syn.log

sta_pre: dirs
	cd sta && pt_shell -f pt_prelayout_mc.tcl | tee report/pt_prelayout.log

gls_syn: dirs
	@if [ "$(SIM_TOOL)" = "vcs" ]; then \
		cd sim && bash run_vcs.sh gls_syn; \
	else \
		cd sim && vsim -c -do run_gls_syn.do; \
	fi

pnr: dirs
	cd pnr && icc_shell -f scripts/pnr.tcl | tee report/pnr.log

sta_post: dirs
	cd sta && pt_shell -f pt_postlayout_mc.tcl | tee report/pt_postlayout.log

formality_pnr: dirs
	cd formality && fm_shell -f fm_syn_vs_pnr.tcl | tee report/fm_syn_vs_pnr.log

gls_pnr: dirs
	@if [ "$(SIM_TOOL)" = "vcs" ]; then \
		cd sim && bash run_vcs.sh gls_pnr; \
	else \
		cd sim && vsim -c -do run_gls_pnr.do; \
	fi

package:
	@python3 -c "\
	import os, zipfile; \
	root = os.path.abspath('.'); \
	out = os.path.join(root, 'ASIC_Project_Submission.zip'); \
	exclude_dirs = {'.git', 'work', 'work_gls_syn', 'work_gls_pnr', 'csrc', 'FM_WORK', '__pycache__', '$(DESIGN)'}; \
	exclude_exts = {'.wlf', '.pyc', '.lck'}; \
	with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as zf: \
	    rep = os.path.join(root, 'docs', 'ASIC_Project_Report.pdf'); \
	    if os.path.isfile(rep): zf.write(rep, 'ASIC_Project_Report.pdf'); \
	    for dp, dns, fns in os.walk(root): \
	        dns[:] = [d for d in dns if d not in exclude_dirs]; \
	        for fn in fns: \
	            if fn == 'ASIC_Project_Submission.zip' or any(fn.endswith(e) for e in exclude_exts): continue; \
	            fp = os.path.join(dp, fn); \
	            zf.write(fp, os.path.join('ASIC_Project', os.path.relpath(fp, root))); \
	print('Packaged:', out)"

clean:
	@rm -rf sim/work sim/work_gls_syn sim/work_gls_pnr sim/modelsim.ini sim/transcript sim/*.wlf sim/csrc sim/simv* sim/ucli.key
	@rm -rf syn/work syn/command.log syn/default.svf syn/*.pvl syn/*.syn syn/*.mr syn/filenames.log syn/alifiles*
	@rm -rf formality/FM_WORK formality/formality.log formality/formality.lck formality/command.log
	@rm -rf sta/command.log pnr/command.log pnr/icc_output.txt pnr/$(DESIGN)
	@rm -rf syn/report/*.rpt syn/report/*.log syn/output/*.v syn/output/*.sdc syn/output/*.ddc syn/output/*.sdf syn/output/*.svf
	@rm -rf formality/report/*.rpt formality/report/*.log
	@rm -rf sta/report/*.rpt sta/report/*.log
	@rm -rf pnr/report/*.rpt pnr/report/*.log pnr/output/*.gds pnr/output/*.v pnr/output/*.spef pnr/output/*.sdf
	@echo "[CLEAN] Removed generated scratch, logs, reports, and EDA outputs."
