# Detailed Virtual Machine Execution Guide

This step-by-step guide explains how to transfer and execute the entire **Hamming (15,11) Error-Detecting Packet Transceiver** RTL-to-GDSII flow on the course Linux Virtual Machine (Synopsys + NanGate45 PDK).

---

## 1. Required Software and Course PDK Paths

| Tool | Purpose | Command / Default Path |
| :--- | :--- | :--- |
| QuestaSim / ModelSim | RTL & Gate-Level Simulation | `vsim` / `vlog` |
| MATLAB (with Communications Toolbox) | Golden reference model & vector check | `matlab` |
| Synopsys Design Compiler | Logic Synthesis & PPA Sweep | `dc_shell` |
| Synopsys Formality | Formal Equivalence Verification | `fm_shell` |
| Synopsys PrimeTime | Multi-Corner Static Timing Analysis | `pt_shell` |
| Synopsys IC Compiler II | NDM build, Floorplan, PnR, CTS, Extraction, GDSII | `icc2_shell` / `icc2_lm_shell` |
| GNU Make / Tclsh | Bonus 2 Flow Automation | `make` / `tclsh` |
| Project Repository (VM) | Project root used by backend scripts | `/home/ICer/Hamming15-11-ASIC-Transceiver` |
| NanGate45 Open Cell Library | 45 nm Standard Cell PDK | `/home/ICer/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12` |

> If the paths differ on your VM, override them once per terminal session:
> ```bash
> export PROJECT_DIR=/path/to/Hamming15-11-ASIC-Transceiver
> export NANGATE45_DIR=/path/to/NangateOpenCellLibrary_PDKv1_3_v2010_12
> ```

---

## 2. Transfer and Extract the Project on the VM

1. Copy `ASIC_Project_Submission.zip` (or clone the GitHub repository) into your VM home directory:
   ```bash
   git clone https://github.com/naggar2005/Hamming15-11-ASIC-Transceiver.git
   cd Hamming15-11-ASIC-Transceiver
   ```
   Or if using the submitted ZIP archive:
   ```bash
   unzip ASIC_Project_Submission.zip
   cd ASIC_Project
   ```
2. Confirm you are in the project root directory containing `Makefile`, `run_all.tcl`, `rtl/`, `tb/`, `sim/`, `syn/`, `formality/`, `sta/`, `pnr/`, and `matlab/`.

---

## 3. Running Step-by-Step (Exact Course Commands)

### Step A — Part I: MATLAB Golden Reference Model (Optional Regenerate)
The repository already includes `matlab/vectors/golden_vectors.txt` (300 vectors). To regenerate them using MATLAB's built-in `hammgen(4)` and `encode()` functions:
```bash
matlab -batch "run('matlab/hamming15_11_golden.m')"
```
Expected output:
- Bit-ordering check confirming `11'h7EB` maps to `15'h7EBE` (`P = 4'hE`).
- `[PASS] All 2048 codewords match between MATLAB encode() and PDF equations.`
- `Generated 300 golden vectors`.

### Step B — Part II: RTL Simulation & Waveform Inspection
Using **QuestaSim / ModelSim** (run all 3 testbenches sequentially):
```bash
cd sim
vlib work && vmap work work
vlog -work work ../rtl/hamming_parity_gen.v ../rtl/hamming_syndrome_chk.v \
    ../rtl/hamming_tx.v ../rtl/hamming_rx.v ../rtl/hamming_transceiver.v \
    ../tb/tb_hamming_tx.v ../tb/tb_hamming_rx.v ../tb/tb_hamming_transceiver.v
vsim -c -voptargs="+acc" -l logs/sim_tx.log work.tb_hamming_tx -do "run -all; quit -f"
vsim -c -voptargs="+acc" -l logs/sim_rx.log work.tb_hamming_rx -do "run -all; quit -f"
vsim -c -voptargs="+acc" -l logs/sim_transceiver.log work.tb_hamming_transceiver -do "run -all; quit -f"
cd ..
```
Or run the single-command helper for `tb_hamming_transceiver` (or any testbench via `TB_TOP`):
```bash
cd sim
vsim -c -do run_rtl_sim.do
vsim -c -do "set TB_TOP tb_hamming_tx; do run_rtl_sim.do"
vsim -c -do "set TB_TOP tb_hamming_rx; do run_rtl_sim.do"
cd ..
```
To open the GUI waveform viewer in QuestaSim:
```bash
cd sim
vsim -do wave_transceiver.do
```

Inspect the generated logs:
- `sim/logs/sim_tx.log` → `4127 checks, 0 errors`
- `sim/logs/sim_rx.log` → `0 errors`
- `sim/logs/sim_transceiver.log` → `directed_errors=0, golden_errors=0, total_errors=0`

### Step C — Bonus 1: Automated RTL vs MATLAB Verification
```bash
matlab -batch "run('matlab/verify_rtl_against_matlab.m')"
```
Expected output:
```text
[PASS] 300 / 300 vectors matched MATLAB golden model with 0 errors.
```

### Step D — Part III: Synthesis (Synopsys Design Compiler)
```bash
cd syn
dc_shell -f scripts/syn.tcl | tee report/syn.log
cd ..
```
*(Baseline constraints in `syn/cons/cons.tcl`: `CLK_PERIOD = 4.0 ns`, `set_clock_uncertainty -setup 0.35`, `set_clock_uncertainty -hold 0.05`, 50% IO delay, `set_max_area 0`.)*

Generated outputs in `syn/output/`:
- `hamming_transceiver.v`, `hamming_transceiver.sdc`, `hamming_transceiver.ddc`, `hamming_transceiver.sdf`, `hamming_transceiver.svf`

Generated reports in `syn/report/`:
- `synth_area.rpt`, `synth_cells.rpt`, `synth_qor.rpt`, `synth_resources.rpt`, `synth_timing_max.rpt`, `synth_timing_min.rpt`, `synth_power.rpt`, `check_design.rpt`, `check_timing.rpt`

To run the **Fmax & Minimum-Power PPA sweep** (required by Part III):
```bash
cd syn
dc_shell -f scripts/syn_ppa_exploration.tcl | tee report/ppa_explore.log
cd ..
```
Check `syn/report/fmax_summary.rpt` and `syn/report/min_power_summary.rpt`.

### Step E — Part III: Formal Verification (RTL vs Post-Synthesis)
```bash
cd formality
fm_shell -f fm_rtl_vs_syn.tcl | tee report/fm_rtl_vs_syn.log
cd ..
```
Check `formality/report/fm_rtl_vs_syn_status.rpt` for `Verification SUCCEEDED`.

### Step F — Part III: Pre-Layout Multi-Corner STA (PrimeTime)
```bash
cd sta
pt_shell -f pt_prelayout_mc.tcl | tee report/pt_prelayout.log
cd ..
```
Check `sta/report/prelayout_mc_summary.rpt` for Setup/Hold WNS across all `.db` corners.

### Step G — Part III: Pre-Layout Gate-Level Simulation (GLS + SDF)
```bash
cd sim
vsim -c -do run_gls_syn.do
cd ..
```
Verify `sim/logs/sim_gls_syn.log` shows `SDF Backannotation Successfully Completed`, `total_errors=0`, and `Errors: 0` (expected: `11/11` directed + `300/300` golden PASS).

### Step H — Part IV: Physical Design / PnR (Synopsys IC Compiler II)
Because `NangateOpenCellLibrary_PDKv1_3_v2010_12` does not ship a pre-built `ndm/` directory, `make pnr` / `make all` (and `tclsh run_all.tcl pnr`) automatically builds `pnr/ndm/nangate45.ndm` once using `create_ndm.tcl` (`NangateOpenCellLibrary.macro.lef` with `TAP` + sanitized `FreePDK45_10m.tf` + all 5 NLDM `.db` corners) when neither `NANGATE45_NDM` nor `pnr/ndm/nangate45.ndm` exists. To build it manually first:
```bash
cd pnr
icc2_lm_shell -f scripts/create_ndm.tcl | tee report/create_ndm.log
cd ..
```
Then run ICC2 physical design:
```bash
cd pnr
icc2_shell -f scripts/pnr.tcl | tee report/pnr.log
cd ..
```
Generated outputs in `pnr/output/`:
- `hamming_transceiver.gds` (final GDSII layout, ~910 KB)
- `hamming_transceiver_icc2.v` (PG netlist)
- `hamming_transceiver_icc2_nopg.v` (no-PG netlist for STA/Formality/GLS)
- `hamming_transceiver.max_tlu_-40.spef` / `hamming_transceiver.min_tlu_-40.spef` (extracted RC parasitics)

*(Note: IC Compiler II O-2018.06 does not provide `write_sdf`; the post-layout SDF `pnr/output/hamming_transceiver_icc2.sdf` is generated by `sta/pt_postlayout_mc.tcl` from the routed netlist and extracted SPEF before running `run_gls_pnr.do`.)*

Generated reports in `pnr/report/`:
- `pnr_drc.rpt`, `pnr_lvs.rpt`, `pnr_pg_drc_final.rpt`, `pnr_pg_connectivity_final.rpt`, `pnr_legality.rpt`, `pnr_physical_pre_fill.rpt`, `pnr_physical_post_fill.rpt`, `pnr_timing_setup.rpt`, `pnr_timing_hold.rpt`, `pnr_qor.rpt`, `pnr_design.rpt`, `pnr_congestion.rpt`, `pnr_power.rpt`, `pnr_cts_summary.rpt`

### Step I — Part IV: Post-Layout STA (+ SDF 3.0 Export), Formality, GLS & PrimeTime PX Power
Run `pt_postlayout_mc.tcl` first so it writes `pnr/output/hamming_transceiver_icc2.sdf` (~113 KB, from the routed netlist + SPEF) before `run_gls_pnr.do`, then run `pt_postlayout_pwr.tcl` (`make pwr_post`) using the post-layout VCD (`sim/waves/hamming_transceiver_pnr.vcd`, kept VM-only):
```bash
cd sta && pt_shell -f pt_postlayout_mc.tcl | tee report/pt_postlayout.log && cd ..
cd formality && fm_shell -f fm_syn_vs_pnr.tcl | tee report/fm_syn_vs_pnr.log && cd ..
cd sim && vsim -c -do run_gls_pnr.do && cd ..
cd sta && PT_PWR_MODE=averaged pt_shell -f pt_postlayout_pwr.tcl | tee report/pt_postlayout_pwr.log && \
          PT_PWR_MODE=time_based pt_shell -f pt_postlayout_pwr.tcl | tee report/pt_postlayout_pwr_tb.log && cd ..
```
Expected post-layout GLS result in `sim/logs/sim_gls_pnr.log`: `SDF Backannotation Successfully Completed`, `total_errors=0`, `Errors: 0, Warnings: 0`.
Expected post-layout PrimeTime PX summary in `sta/report/postlayout_pwr_summary.rpt`: `100.00%` VCD annotation (`215/215` nets, `155/155` leaf cells), `ss0p95vn40c` `35.590 uW` averaged / `41.470 uW` time-based (`14.700 mW` peak @ `430.0 ns`), `tt1p1v25c` `54.180 uW` averaged / `62.220 uW` time-based.

To inspect schematics or layouts in GUI:
- **Synthesis schematic:** `cd syn && design_vision` → open `output/hamming_transceiver.ddc` → *Schematic → New Schematic View*.
- **IC Compiler II layout:** `cd pnr && icc2_shell -gui` → open NDM library `./hamming_transceiver.nlib` → block `hamming_transceiver_7_signoff_final`.

---

## 4. Bonus 2 — Running the Entire Flow with One Command

Using **Makefile** (automatically saves each step's stdout+stderr to `logs/<target>.log` and appends to `logs/full_run.log`):
```bash
make all        # Full RTL -> GDSII + post-layout PX flow
make pwr_post   # Post-layout PrimeTime PX VCD power (5-corner avg + 2-corner TB)
make ppa        # Fmax & minimum power exploration
make package    # Build ASIC_Project_Submission.zip
make clean_logs # Remove logs/*.log only
make clean      # Clean all generated scratch/logs/reports/outputs
```
Or using the **Master TCL Script**:
```bash
tclsh run_all.tcl all
tclsh run_all.tcl ppa
tclsh run_all.tcl clean
```

---

## 5. Troubleshooting

| Symptom | Cause | Solution |
| :--- | :--- | :--- |
| `Error: Cannot read library NangateOpenCellLibrary_ss0p95vn40c.db` | Different PDK directory or `.db` name on VM | Set `export NANGATE45_DIR=<path>` and check `ls $NANGATE45_DIR/lib/Front_End/Liberty/NLDM` |
| `bad interpreter: /bin/bash^M` | Windows CRLF line endings | Run `dos2unix Makefile run_all.tcl` (repo already enforces LF via `.gitattributes`) |
| `vdel failed: Library 'work' is missing` | Empty `work/` directory | Delete `sim/work` and re-run `vsim -c -do run_rtl_sim.do` (scripts already check `work/_info`) |
| `Cannot open ../matlab/vectors/golden_vectors.txt` | Running `vsim` from repo root instead of `sim/` | Always `cd sim` before running `vsim -c -do run_rtl_sim.do` |
| `Formality: Failing points or unmatched registers` | Missing SVF guidance | Confirm `syn/output/hamming_transceiver.svf` was generated during `syn.tcl` |
| `ICC2: No NanGate45 .ndm reference library found` | Pre-built NDM missing on VM | Run `make ndm` (`icc2_lm_shell -f scripts/create_ndm.tcl`) or set `export NANGATE45_NDM=<path>` |
| `ICC2: PG ring outside core offset` | Very small core area | Increase `-core_offset` in `initialize_floorplan` inside `pnr/scripts/pnr.tcl` |
| `MATLAB: Undefined function 'hammgen'` | Missing Communications Toolbox | Install/enable Communications Toolbox in MATLAB, or reuse pre-generated `matlab/vectors/golden_vectors.txt` |
