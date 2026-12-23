# Test Strategy, Interface Timing Contract, and FSM Specification

## 1. Interface Timing Contract

All signals are synchronous to the rising edge of `clk` with asynchronous active-low reset `rst_n` (matching Lecture 03 `always @(posedge clk or negedge rst_n)`).

### 1.1 Transmitter (`hamming_tx`)
| Port | Width | Direction | Description |
| :--- | :---: | :---: | :--- |
| `clk` | 1 | Input | System clock (rising-edge triggered) |
| `rst_n` | 1 | Input | Asynchronous active-low reset |
| `tx_start` | 1 | Input | Starts a 2-word packet when sampled high in `TX_IDLE` or `TX_PAYLOAD` |
| `tx_data` | 11 | Input | User payload latched on `posedge clk` when `tx_start == 1` in `TX_IDLE`/`TX_PAYLOAD` |
| `tx_busy` | 1 | Output | Glitch-free Moore output (`CS[1]`); high during `TX_HDR` and `TX_PAYLOAD` |
| `tx_link_out` | 15 | Output | `15'h0000` in `TX_IDLE`; `15'h7EBE` in `TX_HDR`; `{payload_reg, P(payload_reg)}` in `TX_PAYLOAD` |

**Cycle-by-Cycle TX Sequence (single packet with `tx_start` pulsed for 1 cycle):**
- **Cycle 0 (`TX_IDLE`):** `tx_start = 1`, `tx_data = D`. On `posedge clk`, TX latches `payload_reg <= D` and transitions to `TX_HDR`.
- **Cycle 1 (`TX_HDR`):** `tx_busy = 1`, `tx_link_out = {11'h7EB, 4'hE} = 15'h7EBE`. On `posedge clk`, TX transitions to `TX_PAYLOAD`.
- **Cycle 2 (`TX_PAYLOAD`):** `tx_busy = 1`, `tx_link_out = {payload_reg, P(payload_reg)}`. If `tx_start = 0`, TX transitions to `TX_IDLE`; if `tx_start = 1`, TX latches new `tx_data` and loops directly to `TX_HDR` (back-to-back packet support).
- **Cycle 3 (`TX_IDLE`):** `tx_busy = 0`, `tx_link_out = 15'h0000`.

### 1.2 Receiver (`hamming_rx`)
| Port | Width | Direction | Description |
| :--- | :---: | :---: | :--- |
| `clk` | 1 | Input | System clock (rising-edge triggered) |
| `rst_n` | 1 | Input | Asynchronous active-low reset |
| `rx_link_in` | 15 | Input | Incoming 15-bit synchronous link word |
| `rx_data` | 11 | Output (reg) | Captured payload data (`rx_link_in[14:4]`) updated when exiting `RX_PAYLOAD` |
| `rx_valid` | 1 | Output (reg) | Asserted for 1 cycle on clean header recognition AND on clean payload reception |
| `rx_error` | 1 | Output (reg) | Asserted for 1 cycle when `syndrome != 4'b0000` (in `RX_IDLE` or `RX_PAYLOAD`) |

**Cycle-by-Cycle RX Behavior:**
- **In `RX_IDLE`:**
  - `is_header && !word_err` (i.e., `rx_link_in == 15'h7EBE`): `NS = RX_PAYLOAD`, `rx_valid <= 1`, `rx_error <= 0`.
  - `word_err` (`syndrome != 0`): `NS = RX_IDLE`, `rx_valid <= 0`, `rx_error <= 1` (corrupted header rejected).
  - Otherwise (e.g., idle `15'h0000` or valid non-header word): `NS = RX_IDLE`, `rx_valid <= 0`, `rx_error <= 0`.
- **In `RX_PAYLOAD`:**
  - Always `NS = RX_IDLE` and `rx_data <= rx_link_in[14:4]`.
  - If `word_err == 0`: `rx_valid <= 1`, `rx_error <= 0`.
  - If `word_err == 1`: `rx_valid <= 0`, `rx_error <= 1` (error detected; no correction performed).

Because `rx_link_in` is sampled at `posedge clk` and outputs are registered, downstream logic sees zero combinational glitches.

---

## 2. FSM State Encoding and Transition Diagrams

### 2.1 TX FSM (`hamming_tx`) — 2-Always-Block Pattern (Lecture 03)
Output-bit state encoding assigns `CS[1]` directly to `tx_busy`:
- `TX_IDLE    = 2'b00` (`tx_busy = 0`, `tx_link_out = 15'h0000`)
- `TX_HDR     = 2'b10` (`tx_busy = 1`, `tx_link_out = {11'h7EB, P(11'h7EB)} = 15'h7EBE`)
- `TX_PAYLOAD = 2'b11` (`tx_busy = 1`, `tx_link_out = {payload_reg, P(payload_reg)}`)

```mermaid
stateDiagram-v2
    [*] --> TX_IDLE : rst_n = 0
    TX_IDLE --> TX_IDLE : tx_start = 0
    TX_IDLE --> TX_HDR : tx_start = 1 / latch tx_data
    TX_HDR --> TX_PAYLOAD : unconditional
    TX_PAYLOAD --> TX_IDLE : tx_start = 0
    TX_PAYLOAD --> TX_HDR : tx_start = 1 / latch tx_data
```

| Present State (`CS`) | `tx_start` | Next State (`NS`) | `tx_busy` | `tx_link_out` | Action |
| :--- | :---: | :--- | :---: | :--- | :--- |
| `TX_IDLE (2'b00)` | 0 | `TX_IDLE (2'b00)` | 0 | `15'h0000` | Stay idle |
| `TX_IDLE (2'b00)` | 1 | `TX_HDR (2'b10)` | 0 | `15'h0000` | Latch `payload_reg <= tx_data` |
| `TX_HDR (2'b10)` | X | `TX_PAYLOAD (2'b11)` | 1 | `15'h7EBE` | Send encoded header |
| `TX_PAYLOAD (2'b11)` | 0 | `TX_IDLE (2'b00)` | 1 | `{payload_reg, P}` | Send payload, return idle |
| `TX_PAYLOAD (2'b11)` | 1 | `TX_HDR (2'b10)` | 1 | `{payload_reg, P}` | Send payload, latch next `tx_data` |
| `2'b01` (unused) | X | `TX_IDLE (2'b00)` | 0 | `15'h0000` | Safe recovery |

### 2.2 RX FSM (`hamming_rx`) — Registered Output Stage (Lecture 03)
- `RX_IDLE    = 1'b0`
- `RX_PAYLOAD = 1'b1`

```mermaid
stateDiagram-v2
    [*] --> RX_IDLE : rst_n = 0
    RX_IDLE --> RX_IDLE : !is_header & !word_err / v=0, e=0
    RX_IDLE --> RX_IDLE : word_err / v=0, e=1
    RX_IDLE --> RX_PAYLOAD : is_header & !word_err / v=1, e=0
    RX_PAYLOAD --> RX_IDLE : !word_err / cap rx_data, v=1, e=0
    RX_PAYLOAD --> RX_IDLE : word_err / cap rx_data, v=0, e=1
```

| Present State (`CS`) | `is_header` | `word_err` | Next State (`NS`) | `next_valid` | `next_error` | `capture_en` |
| :--- | :---: | :---: | :--- | :---: | :---: | :---: |
| `RX_IDLE (0)` | 0 | 0 | `RX_IDLE (0)` | 0 | 0 | 0 |
| `RX_IDLE (0)` | X | 1 | `RX_IDLE (0)` | 0 | 1 | 0 |
| `RX_IDLE (0)` | 1 | 0 | `RX_PAYLOAD (1)` | 1 | 0 | 0 |
| `RX_PAYLOAD (1)` | X | 0 | `RX_IDLE (0)` | 1 | 0 | 1 |
| `RX_PAYLOAD (1)` | X | 1 | `RX_IDLE (0)` | 0 | 1 | 1 |

---

## 3. Comprehensive Verification Strategy

| Level | Testbench | Coverage Scope |
| :--- | :--- | :--- |
| **Unit: TX** | `tb/tb_hamming_tx.v` | Async reset, clean framing, boundary payloads (`0x000`, `0x7FF`, `0x555`, `0x2AA`, `0x7EB`), `tx_data` mutation during HDR (proves latching), back-to-back packets, mid-packet reset recovery, exhaustive **all 2048** 11-bit encodings (4,127 checks). |
| **Unit: RX** | `tb/tb_hamming_rx.v` | Async reset, idle silence, clean packets, all **15** single-bit header errors, all **15** single-bit payload errors, exhaustive all **105** two-bit header errors, exhaustive all **105** two-bit payload errors, `payload == header` (`11'h7EB`) no false trigger, valid non-header word ignored in `RX_IDLE`, back-to-back packets. |
| **Top: Transceiver** | `tb/tb_hamming_transceiver.v` | Directed suite covering all **5 mandatory PDF cases** + reset + recovery + back-to-back, followed by **300 automated MATLAB golden vectors** loaded via `$readmemh`, logging results to `sim/logs/rtl_vs_matlab_results.txt` for independent MATLAB verification. |
| **GLS (Pre/Post)** | `sim/run_gls_syn.do` / `sim/run_gls_pnr.do` | Identical self-checking testbench with single `-sdfmax` back-annotation, SDF `RECREM`/`REMOVAL` auto-detection, and simulation-only `ng_xbuf` feedback-loop sanitization; stimulus driven 1 ns after `posedge clk` and sampled at `negedge clk` (5 ns half-cycle setup/hold margin at 100 MHz). |
| **Formal** | `formality/fm_rtl_vs_syn.tcl`, `fm_syn_vs_pnr.tcl` | Mathematical equivalence checking: RTL vs synthesized netlist (using SVF guidance) and synthesized netlist vs post-layout no-PG netlist. |

---

## 4. Verified Simulation Results (Live Course VM — QuestaSim 10.7c)

| Stage / Testbench | Scope | Checks / Vectors | Result | Log File |
| :--- | :--- | :--- | :--- | :--- |
| **Unit: `tb_hamming_tx.v`** | Async reset, latching, B2B, mid-reset, all 2,048 encodings | 4,127 checks | **0 errors, 0 warnings** | `sim/logs/sim_tx.log` |
| **Unit: `tb_hamming_rx.v`** | Clean, 15×2 1-bit & 105×2 2-bit errors, payload==HDR, B2B | 746 checks | **0 errors, 0 warnings** | `sim/logs/sim_rx.log` |
| **Top RTL: `tb_hamming_transceiver.v`** | 11 directed checks + 300 golden vectors | 11 + 300 vectors | **0 errors, 0 warnings** | `sim/logs/sim_transceiver.log` |
| **Pre-Layout GLS (`run_gls_syn.do`)** | Post-synthesis netlist + DC SDF (`2.1`) | 11 + 300 vectors | **0 errors** (`55` SDF clamp warnings) | `sim/logs/sim_gls_syn.log` |
| **Post-Layout GLS (`run_gls_pnr.do`)** | Routed netlist + PT SDF (`3.0` w/ SPEF) | 11 + 300 vectors | **0 errors, 0 warnings** | `sim/logs/sim_gls_pnr.log` |
