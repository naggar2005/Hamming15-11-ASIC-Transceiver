# Hamming (15,11) ASIC Packet Transceiver

RTL-to-GDSII implementation of a physical-layer, fixed-frame, error-detecting **Hamming (15,11) Packet Transceiver** developed for **Ain Shams University — ASIC Design and Automation (ECE 413s / ECE 418s / ECE 422 / CSE 416s / CSE 419s, Fall 2026)** targeting the **45 nm NanGate Open Cell Library (FreePDK45)** and the **Synopsys ASIC Design Flow**.

---

## 1. Project Title and Overview

- **Project Name:** RTL-to-GDSII Implementation of an Error-Detecting Packet Transceiver (`Hamming15-11-ASIC-Transceiver`)
- **Objective:** Design, verify, synthesize, and physically implement a synchronous 15-bit physical-layer transceiver that encapsulates an 11-bit payload into a fixed 2-word frame protected by systematic Hamming (15,11) parity bits for single- and double-bit error detection (no error correction).
- **Methodology:** Strictly follows the course specification (`ASIC_Project.pdf`) and lecture coding conventions (`01–06` slides by Dr. Ahmed Hamza): Verilog-2001 RTL, 2-always-block FSMs, glitch-free Moore/registered outputs, asynchronous active-low reset (`rst_n`), and Synopsys `dc_shell` / `fm_shell` / `pt_shell` / `icc2_shell` scripts targeting NanGate45.

---

## 2. Project Specifications

### Systematic Hamming (15,11) Codeword Format
```text
Codeword[14:0] = { DATA[10:0], P(3), P(2), P(1), P(0) }
```
- `P(3) = D(0) ^ D(1) ^ D(2) ^ D(4) ^ D(6) ^ D(7) ^ D(10)`
- `P(2) = D(2) ^ D(3) ^ D(4) ^ D(5) ^ D(7) ^ D(9) ^ D(10)`
- `P(1) = D(1) ^ D(2) ^ D(3) ^ D(4) ^ D(6) ^ D(8) ^ D(9)`
- `P(0) = D(0) ^ D(1) ^ D(2) ^ D(3) ^ D(5) ^ D(7) ^ D(8)`
- **RX Syndrome Check:** `S[3:0] = P_calc[3:0] ^ P_rx[3:0]`; `word_err = (S[3:0] != 4'b0000)`. Detects 100% of single-bit (15/15) and double-bit (105/105) errors per codeword (`d_min = 3`).

### Fixed 2-Word Packet Framing
| Cycle | Field | `Codeword[14:4]` (Data) | `Codeword[3:0]` (Parity) | Full Hex | Description |
| :---: | :---: | :---: | :---: | :---: | :--- |
| Idle | `IDLE` | `11'h000` | `4'h0` | `15'h0000` | No active frame |
| Word 0 | `HDR` | `11'h7EB` | `4'hE` | `15'h7EBE` | Start-of-Frame header |
| Word 1 | `PAYLOAD` | `tx_data[10:0]` | `P(tx_data)` | `{data, P}` | Single 11-bit user payload |

### Required Modules and Responsibilities
- `hamming_parity_gen` — Combinational systematic Hamming (15,11) parity generator.
- `hamming_syndrome_chk` — Combinational syndrome checker reusing `hamming_parity_gen`.
- `hamming_tx` — 3-state TX FSM (`TX_IDLE`, `TX_HDR`, `TX_PAYLOAD`), payload latch, shared parity generator, and glitch-free `tx_busy` output.
- `hamming_rx` — 2-state RX FSM (`RX_IDLE`, `RX_PAYLOAD`), header decoder, syndrome checker, and registered `rx_data` / `rx_valid` / `rx_error` outputs.
- `hamming_transceiver` — Top-level wrapper integrating TX and RX per Figure 1.

---

## 3. Project Hierarchical File Structure

```text
Hamming15-11-ASIC-Transceiver/
├── .gitattributes                       # Enforces Unix LF line endings for VM compatibility
├── .gitignore                           # Excludes EDA/simulator binary scratch files
├── README.md                            # Main project documentation
├── Makefile                             # Bonus 2: Master GNU Make flow automation
├── run_all.tcl                          # Bonus 2: Master TCL flow automation
├── ASIC_Project_Submission.zip          # LMS submission archive (PDF + ASIC_Project/)
├── logs/                                # Per-step stdout/stderr logs + full_run.log
├── matlab/
│   ├── hamming15_11_golden.m            # Part I: MATLAB golden model (hammgen + encode)
│   ├── verify_rtl_against_matlab.m      # Bonus 1: Automated MATLAB post-sim checker
│   └── vectors/
│       ├── golden_vectors.txt           # 300 packed 96-bit hex vectors ($readmemh)
│       └── matlab_reference_log.txt     # Human-readable reference log
├── rtl/
│   ├── hamming_parity_gen.v             # Combinational parity generator
│   ├── hamming_syndrome_chk.v           # Combinational syndrome checker
│   ├── hamming_tx.v                     # TX FSM + framing + shared parity generator
│   ├── hamming_rx.v                     # RX FSM + header decoder + registered outputs
│   └── hamming_transceiver.v            # Top-level transceiver wrapper (Figure 1)
├── tb/
│   ├── tb_hamming_tx.v                  # Self-checking TX testbench (4,127 checks)
│   ├── tb_hamming_rx.v                  # Self-checking RX testbench (746 checks)
│   └── tb_hamming_transceiver.v         # Top TB (directed + 300 golden + GLS SDF hooks)
├── sim/
│   ├── run_rtl_sim.do                   # QuestaSim RTL compilation & execution macro
│   ├── run_gls_syn.do                   # QuestaSim pre-layout SDF GLS macro
│   ├── run_gls_pnr.do                   # QuestaSim post-layout SDF GLS macro
│   ├── wave_transceiver.do              # QuestaSim GUI waveform setup
│   ├── logs/
│   │   ├── sim_tx.log                   # Verified TX simulation transcript
│   │   ├── sim_rx.log                   # Verified RX simulation transcript
│   │   ├── sim_transceiver.log          # Verified top-level simulation transcript
│   │   ├── sim_gls_syn.log              # Verified pre-layout SDF GLS transcript
│   │   ├── sim_gls_pnr.log              # Verified post-layout SDF GLS transcript
│   │   └── rtl_vs_matlab_results.txt    # 300-row DUT capture for Bonus 1 verification
│   └── waves/
│       └── hamming_transceiver.vcd      # Dumped VCD waveform from QuestaSim
├── syn/
│   ├── cons/
│   │   └── cons.tcl                     # SDC clock, IO delay, uncertainty, set_max_area 0
│   ├── scripts/
│   │   ├── syn.tcl                      # Design Compiler synthesis + SVF/SDC/SDF/DDC/V
│   │   └── syn_ppa_exploration.tcl      # Fmax clock sweep & clock-gated min-power run
│   ├── report/                          # Synthesis & PPA reports (36 files)
│   └── output/                          # Netlist, SDC, SDF, DDC, SVF (6 files)
├── formality/
│   ├── fm_rtl_vs_syn.tcl                # Equivalence check: RTL vs post-synthesis netlist
│   ├── fm_syn_vs_pnr.tcl                # Equivalence check: post-synthesis vs post-layout
│   └── report/                          # Formality status & matched reports (11 files)
├── sta/
│   ├── pt_prelayout_mc.tcl              # Pre-layout multi-corner PrimeTime STA
│   ├── pt_postlayout_mc.tcl             # Post-layout multi-corner PrimeTime STA (SPEF + SDF)
│   ├── pt_postlayout_pwr.tcl            # Post-layout PrimeTime PX VCD power (5-corner avg + 2-corner TB)
│   └── report/                          # Multi-corner timing/power summaries & logs
├── pnr/
│   ├── scripts/
│   │   ├── create_ndm.tcl               # ICC2 Library Manager script (builds NanGate45 NDM)
│   │   └── pnr.tcl                      # ICC2 floorplan, PNS, placement, CTS, route, GDSII
│   ├── report/                          # DRC/LVS/utilization/timing/power reports (24 files)
│   └── output/                          # GDSII, PG/no-PG Verilog, SPEF, SDF (8 files)
└── docs/
    ├── Part1_Literature_Review.md       # Part I 2-page literature review + IEEE references
    ├── Test_Strategy_and_FSMs.md        # Timing contract, FSM diagrams, test plan & results
    ├── VM_Execution_Guide.md            # Beginner-friendly Linux VM run guide
    ├── Requirement_Traceability_Matrix.md # Complete requirement-by-requirement audit
    ├── ASIC_Project_Report.docx         # Editable Word submission report
    ├── ASIC_Project_Report.pdf          # Final compiled submission report PDF
    └── screenshots/                     # 19 live VM GUI screenshots (DV, QuestaSim full & zoomed waveforms, ICC2)
```

---

## 4. Design Architecture

```text
                       +----------------------------+
  tx_start ----------->|       hamming_tx           |-----> tx_busy (Moore: CS[1])
  tx_data[10:0] ------>|  TX FSM (2-always) +       |
                       |  payload_reg + framing +   |-----> tx_link_out[14:0]
                       |  hamming_parity_gen        |
                       +----------------------------+
                                     |
                           Synchronous 15-bit Link
                          (channel err_mask in TB)
                                     |
                       +----------------------------+
  rx_link_in[14:0] --->|       hamming_rx           |-----> rx_data[10:0] (reg)
                       |  hamming_syndrome_chk +    |-----> rx_valid      (reg)
                       |  header_decoder + RX FSM   |-----> rx_error      (reg)
                       +----------------------------+
                              Shared: clk, rst_n
```

- **TX FSM Encoding:** `TX_IDLE = 2'b00`, `TX_HDR = 2'b10`, `TX_PAYLOAD = 2'b11`. Assigning `tx_busy = CS[1]` guarantees a glitch-free Moore output directly from a flip-flop (Lecture 03 Slides 68–69). A single `hamming_parity_gen` instance is time-shared between the header and payload via a multiplexer.
- **RX FSM Encoding:** `RX_IDLE = 1'b0`, `RX_PAYLOAD = 1'b1`. All three outputs (`rx_data`, `rx_valid`, `rx_error`) are registered, eliminating combinational glitches. When `payload == 11'h7EB` arrives during `RX_PAYLOAD`, it is consumed as data and the FSM returns cleanly to `RX_IDLE` with no false header trigger.

---

## 5. Requirements and Bonus Implementation

All requirements from Parts I–IV plus **both** bonus items are implemented:
- **Part I:** Literature review (`docs/Part1_Literature_Review.md`) + MATLAB golden model (`matlab/hamming15_11_golden.m`) with explicit `encode()` bit-ordering verification and 300 golden vectors.
- **Part II:** Complete Verilog-2001 RTL (`rtl/`), 3 self-checking testbenches (`tb/`), QuestaSim scripts (`sim/`), logs, and VCD waveform.
- **Part III:** Design Compiler synthesis + Fmax/min-power exploration (`syn/`), Formality (`formality/fm_rtl_vs_syn.tcl`), pre-layout multi-corner PrimeTime STA (`sta/pt_prelayout_mc.tcl`), and SDF-annotated GLS (`sim/run_gls_syn.do`).
- **Part IV:** IC Compiler II (`icc2_shell`) physical design flow using NDM libraries, tuned for compact area and balanced utilization (`-core_utilization 0.65`, measured `0.6535` post-route pre-fill, `289.41 um²` cell area in `442.89 um²` core; helper `pnr/scripts/create_ndm.tcl`), DRC/LVS/SPEF/GDSII extraction, post-layout STA + SDF 3.0 export (`sta/pt_postlayout_mc.tcl`), post-layout Formality (`formality/fm_syn_vs_pnr.tcl`), and post-layout GLS (`sim/run_gls_pnr.do`).
- **Bonus 1:** Automated RTL-vs-MATLAB verification (`tb_hamming_transceiver.v` + `matlab/verify_rtl_against_matlab.m`) — **300/300 vectors PASS with 0 errors** in QuestaSim.
- **Bonus 2:** Both `Makefile` and `run_all.tcl` single-command orchestration supporting `dirs`, `matlab`, `sim_rtl`, `verify_golden`, `syn`, `ppa`, `formality`, `sta_pre`, `gls_syn`, `pnr`, `sta_post`, `formality_pnr`, `gls_pnr`, `pwr_post`, `package`, and `clean`.

---

## 6. Prerequisites and Tools

- **Local Verification Tools:** QuestaSim-64 `2021.1` (`vlog`, `vsim`), Tcl `8.6`.
- **Course Linux VM Tools (Verified Live on CentOS):** Synopsys Design Compiler `O-2018.06-SP1` (`dc_shell`), Formality `L-2016.03-SP1` (`fm_shell`), PrimeTime `O-2018.06-SP1` (`pt_shell`), IC Compiler II `O-2018.06-SP1` (`icc2_shell`, `icc2_lm_shell`), QuestaSim-64 `10.7c` (`vlog`, `vsim`), GNU Make, **Repository Path** `/home/ICer/Hamming15-11-ASIC-Transceiver`, and **NanGate45 PDK** at `/home/ICer/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12` (override via `export PROJECT_DIR=...` / `export NANGATE45_DIR=...`). *(MATLAB is not installed on the VM; the 300 pre-generated golden vectors were verified in RTL and GLS.)*

---

## 7. How to Run the Project

Full step-by-step instructions are in [docs/VM_Execution_Guide.md](docs/VM_Execution_Guide.md). Quick copy-paste commands:

```bash
# 1. Generate golden vectors in MATLAB
make matlab

# 2. Run all 3 RTL testbenches in QuestaSim
make sim_rtl

# 3. Verify RTL output log against the 300 golden vectors (Bonus 1)
make verify_golden

# 4. Open waveform viewer (GUI)
cd sim && vsim -do wave_transceiver.do && cd ..

# 5. Run full Synopsys RTL-to-GDSII flow on course Linux VM (Bonus 2)
make syn && make ppa && make formality && make sta_pre && make gls_syn
make ndm   # Optional manual step; make pnr / make all auto-builds pnr/ndm/nangate45.ndm if missing
make pnr && make sta_post && make formality_pnr && make gls_pnr && make pwr_post

# Or execute everything with one command (Makefile or Master TCL):
make all
tclsh run_all.tcl all

# 6. Build submission ZIP or clean generated files
make package
make clean_logs   # Clear logs/*.log only
make clean
```

---

## 8. Expected Results

- `tb_hamming_tx`: `4127 checks, 0 errors` (`Errors: 0, Warnings: 0`)
- `tb_hamming_rx`: `746 checks, 0 errors` (`Errors: 0, Warnings: 0`)
- `tb_hamming_transceiver`: All directed tests `[PASS]`, `300` golden vectors tested, `directed_errors=0, golden_errors=0, total_errors=0`
- Golden vector cross-check: `[PASS] 300/300 vectors matched golden reference with 0 errors.`
- VM Synopsys outputs: `Verification SUCCEEDED` in Formality, clean DRC/LVS reports in `pnr/report/`, positive slack across corners in `sta/report/`, and GDSII/SPEF/SDF files in `pnr/output/`.

---

## 9. Verification Summary

| Stage | Tool | Actual Result | Status |
| :--- | :--- | :--- | :--- |
| Golden Reference Vectors | Pre-generated (300 vectors) | 2,048/2,048 codewords consistent; 15/15 1-bit & 105/105 2-bit errors detected | **Vectors Ready (MATLAB `.m` not run on VM)** |
| RTL Compilation & Sim (TX/RX/Top) | QuestaSim `2021.1` (local) / `10.7c` (VM) | TX `4,127` checks / `0` errors; RX `746` checks / `0` errors; Top `11` directed + `300/300` golden / `0` errors | **Functionally Verified** |
| Synthesis (`make syn`) | Design Compiler `O-2018.06-SP1` (VM) | `289.41 um²` (`155` leaf cells, `27` FFs); Setup WNS `+1.01 ns`, Hold WNS `0.00 ns` @ `4.0 ns` (`ss0p95vn40c`); Total Power `53.814 uW` (`9.650` switch, `42.764` int, `1.400 uW` leak) | **Verified on VM** |
| PPA Sweep (`make ppa`) | Design Compiler `O-2018.06-SP1` (VM) | Peak Fmax `867.53 MHz` (`0.75 ns`, `326.91 um²`); `503.30 MHz` @ `2.0 ns` (`289.41 um²`); Clock-gated `34.683 uW` @ `4.0 ns` (-35.5%, `256.42 um²`); Low-power `2.465 uW` @ `100.0 ns` (-95.4%) | **Verified on VM** |
| Formality RTL vs Syn (`make formality`) | Formality `L-2016.03-SP1` (VM) | `Verification SUCCEEDED` (`56/56` compare points passing, `0` failing) | **Verified on VM** |
| Pre-Layout STA (`make sta_pre`) | PrimeTime `O-2018.06-SP1` (VM) | 5/5 corners linked; Hold WNS `+0.010` to `+0.208 ns`; Setup WNS `+0.921` to `+1.263 ns` (hot `ss0p95v125c`: `-0.611 ns`) | **Verified on VM** |
| Pre-Layout GLS (`make gls_syn`) | QuestaSim `10.7c` (VM) | SDF backannotated; `11/11` directed + `300/300` golden PASS, `total_errors=0`, `Errors: 0` | **Functionally Verified** |
| NDM Library Build (`make ndm`) | ICC2 LM `O-2018.06-SP1` (VM) | `134` frames created, `Workspace check succeeded!` (`pnr/ndm/nangate45.ndm`, 5 corners + `TAP`) | **Verified on VM** |
| ICC2 PnR (`make pnr`) | IC Compiler II `O-2018.06-SP1` (VM) | Util `0.6535` (`289.41 um²` netlist / `442.89 um²` core `21.09×21.00 um`; chip `963.79 um²` `31.09×31.00 um`); `1,894 um` wirelength; `0` DRC, `0` LVS shorts/opens, `0` PG DRC/floating, legality passed; Setup WNS `+1.14 ns`, Hold `0.00 ns`; GDS `910 KB`, `max`/`min` SPEF | **Verified on VM** |
| Post-Layout STA & SDF (`make sta_post`) | PrimeTime `O-2018.06-SP1` (VM) | 5/5 corners w/ SPEF; `ss0p95vn40c` Setup `+1.143 ns` / Hold `+0.018 ns`; `tt1p1v25c` `+1.066` / `+0.025 ns`; `ff1p25vn40c` Hold `-0.014 ns`, `ff1p25v0c` `-0.004 ns`, `ss0p95v125c` Setup `-0.503 ns`; SDF `113 KB` | **Verified on VM** |
| Formality Syn vs PnR (`make formality_pnr`) | Formality `L-2016.03-SP1` (VM) | `Verification SUCCEEDED` (`56/56` compare points passing, `0` failing) | **Verified on VM** |
| Post-Layout GLS (`make gls_pnr`) | QuestaSim `10.7c` (VM) | SDF 3.0 backannotated; `11/11` directed + `300/300` golden PASS, `total_errors=0`, `Errors: 0, Warnings: 0` | **Functionally Verified** |
| Post-Layout Power (`make pwr_post`) | PrimeTime PX `O-2018.06-SP1` (VM) | `100.00%` VCD annotation (`215/215` nets, `155/155` cells, `100 MHz` + SPEF); `ss0p95vn40c`: `35.590 uW` avg / `41.470 uW` TB (`14.70 mW` peak @ `430 ns`); `tt1p1v25c`: `54.180 uW` avg / `62.220 uW` TB | **Verified on VM** |
| MATLAB `.m` scripts | MATLAB | Not installed on course VM | **Not Executed (No MATLAB on VM)** |

---

## 10. Troubleshooting

- **Missing `-voptargs="+acc"` in QuestaSim 2021.1:** Running `tb_hamming_transceiver` with `$dumpvars` in `fast` optimization mode can SIGSEGV; always include `-voptargs="+acc"` (already included in all scripts).
- **Wrong working directory:** Run `vsim` inside `sim/` so relative paths (`../matlab/vectors/golden_vectors.txt`, `../sim/logs/rtl_vs_matlab_results.txt`) resolve correctly.
- **Custom PDK path on VM:** Set `export NANGATE45_DIR=/your/path/to/NangateOpenCellLibrary_PDKv1_3_v2010_12` before running `make` or Synopsys scripts.
- **Line endings:** `.gitattributes` enforces Unix LF (`\n`). If Windows editors reintroduce CRLF, run `dos2unix` on affected scripts.

---

## 11. Project Deliverables

All deliverables required by PDF Page 4 are present in this repository (ready for final LMS ZIP packaging after filling in group member names/IDs, optional GUI screenshots, and exporting PDF from the `.docx`):
- `docs/ASIC_Project_Report.docx` (editable Word report containing all verified VM results, diagrams, VCD waveform, GDSII layout plot, PPA tables, RTM, and IEEE references).
- `docs/ASIC_Project_Report.pdf` (existing PDF; re-export from `docs/ASIC_Project_Report.docx` after final edits).
- Complete project source, scripts, logs, waveforms, reports, GDSII/SPEF/SDF outputs, automation `Makefile` + `run_all.tcl`, and documentation across `rtl/`, `tb/`, `sim/`, `syn/`, `formality/`, `sta/`, `pnr/`, `matlab/`, `logs/`, and `docs/`.
- See [docs/Requirement_Traceability_Matrix.md](docs/Requirement_Traceability_Matrix.md) for the complete item-by-item audit.
