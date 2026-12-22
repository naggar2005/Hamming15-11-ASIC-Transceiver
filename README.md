# Hamming (15,11) ASIC Packet Transceiver

RTL-to-GDSII implementation of a fixed-frame, error-detecting packet
transceiver based on a systematic Hamming (15,11) code. The project
covers RTL design, MATLAB reference modeling, functional verification,
synthesis, timing and power analysis, and physical implementation using
a Synopsys ASIC design flow and a 45 nm PDK.

> **Project context:** Ain Shams University --- ASIC Design and
> Automation, Fall 2026\
> **Repository:** `Hamming15-11-ASIC-Transceiver`

## Overview

The design transfers an 11-bit payload over a synchronous 15-bit link.
Each active link word contains the original 11 data bits and four parity
bits. A fixed two-word frame is used:

1.  **Header word** --- identifies the beginning of a packet.
2.  **Payload word** --- carries the user data.

The receiver monitors the link, recognizes and checks the header,
captures the payload, and checks its parity. The project specification
requires error detection; error correction is not implemented.

### Main objectives

-   Implement the transmitter, receiver, and transceiver top level in
    RTL.
-   Implement the specified systematic Hamming (15,11) parity equations.
-   Build an independent MATLAB golden reference.
-   Verify normal transfers, corrupted headers and payloads, and framing
    corner cases.
-   Synthesize the RTL and analyze area, timing, and power.
-   Run gate-level simulation, formal verification, and timing analysis
    across supported corners.
-   Complete placement and routing, post-layout verification, parasitic
    extraction, and GDSII generation.

## Architecture

``` text
                  +----------------------+
 tx_start ------->|                      |-----> tx_busy
 tx_data[10:0] -->|   Transmitter (TX)    |
                  |  TX FSM + Framing    |
                  |  + Parity Generator  |
                  +----------+-----------+
                             |
                       tx_link_out[14:0]
                             |
                       Synchronous link
                             |
                       rx_link_in[14:0]
                             |
                  +----------v-----------+
                  |                      |-----> rx_data[10:0]
                  |    Receiver (RX)     |-----> rx_valid
                  |  RX FSM + Header     |-----> rx_error
                  |  Decoder + Syndrome  |
                  |       Checker        |
                  +----------------------+

                     Shared: clk, rst_n
```

### Transmitter

The transmitter accepts `tx_data[10:0]` and a `tx_start` request. It
sends an encoded header followed by an encoded payload, then returns to
the idle condition. The link is driven to zero while idle, and `tx_busy`
indicates an active transmission.

### Receiver

The receiver continuously monitors `rx_link_in[14:0]`. It searches for
the specified header, validates its parity, captures the following
payload word, checks the payload syndrome, and reports the received data
and status through `rx_data`, `rx_valid`, and `rx_error`.

The precise pulse/level behavior and cycle timing of status signals
should be documented in the RTL interface contract and verified against
the agreed interpretation of the project specification.

## Codeword format and parity

The required systematic codeword format is:

``` text
Codeword[14:0] = { DATA[10:0], P[3], P[2], P[1], P[0] }
```

The parity equations are:

``` text
P[3] = D[0] ^ D[1] ^ D[2] ^ D[4] ^ D[6] ^ D[7] ^ D[10]
P[2] = D[2] ^ D[3] ^ D[4] ^ D[5] ^ D[7] ^ D[9] ^ D[10]
P[1] = D[1] ^ D[2] ^ D[3] ^ D[4] ^ D[6] ^ D[8] ^ D[9]
P[0] = D[0] ^ D[1] ^ D[2] ^ D[3] ^ D[5] ^ D[7] ^ D[8]
```

At the receiver, parity is recomputed from the received data and XORed
with the received parity bits:

``` text
syndrome[3:0] = calculated_parity[3:0] ^ received_parity[3:0]
```

-   `syndrome == 4'b0000`: no error is detected in the word.
-   `syndrome != 4'b0000`: an error is detected in the word.

The project uses error detection only; it does not correct corrupted
data.

## Fixed two-word frame

  Link phase   Data field `[14:4]`   Parity field `[3:0]`   Purpose
  ------------ --------------------- ---------------------- -----------------------
  Idle         `11'h000`             `4'h0`                 No active frame
  Word 0       `11'h7EB`             `P(11'h7EB)`           Start-of-frame header
  Word 1       `tx_data[10:0]`       `P(tx_data)`           User payload

The receiver must use its protocol state when interpreting the link. In
particular, payload data equal to the header value must not cause false
packet synchronization.

## Repository structure

The following structure is a suggested organization. Directory names can
be adapted to the tools and conventions used by the team.

``` text
Hamming15-11-ASIC-Transceiver/
├── README.md
├── LICENSE
├── .gitignore
│
├── docs/
│   ├── project_specification/
│   ├── architecture/
│   │   ├── block_diagram/
│   │   └── fsm_diagrams/
│   ├── design_notes/
│   ├── verification_plan/
│   └── final_report/
│
├── rtl/
│   ├── common/
│   │   └── design_constants.sv
│   ├── tx/
│   │   ├── tx_top.sv
│   │   ├── tx_fsm.sv
│   │   └── parity_generator.sv
│   ├── rx/
│   │   ├── rx_top.sv
│   │   ├── rx_fsm.sv
│   │   ├── header_decoder.sv
│   │   └── syndrome_checker.sv
│   └── top/
│       └── transceiver_top.sv
│
├── verification/
│   ├── tb/
│   │   ├── tb_parity_generator.sv
│   │   ├── tb_tx.sv
│   │   ├── tb_rx.sv
│   │   └── tb_transceiver.sv
│   ├── agents/
│   ├── sequences/
│   ├── scoreboard/
│   ├── assertions/
│   ├── coverage/
│   └── testplans/
│
├── reference_model/
│   └── matlab/
│       ├── hamming_encoder.m
│       ├── hamming_syndrome.m
│       ├── generate_vectors.m
│       └── compare_results.m
│
├── constraints/
│   ├── timing/
│   │   └── design.sdc
│   └── physical/
│
├── scripts/
│   ├── run_rtl_sim.sh
│   ├── run_matlab.sh
│   ├── run_synthesis.sh
│   ├── run_formal.sh
│   ├── run_gls.sh
│   └── run_physical_design.sh
│
├── synthesis/
│   ├── scripts/
│   ├── reports/
│   └── netlist/
│
├── physical_design/
│   ├── scripts/
│   ├── floorplan/
│   ├── placement/
│   ├── cts/
│   ├── routing/
│   ├── extraction/
│   └── reports/
│
├── results/
│   ├── simulation/
│   ├── matlab/
│   ├── formal/
│   ├── gate_level/
│   ├── timing/
│   ├── power/
│   ├── physical_verification/
│   └── ppa/
│
└── tools/
    └── tool_setup.md
```

### Directory responsibilities

  -----------------------------------------------------------------------
  Directory                           Contents
  ----------------------------------- -----------------------------------
  `docs/`                             Specification references,
                                      architecture, FSMs, plans, and
                                      final documentation

  `rtl/`                              Synthesizable design source code

  `verification/`                     Testbenches, stimulus, scoreboards,
                                      assertions, coverage, and test
                                      plans

  `reference_model/`                  MATLAB golden model and
                                      vector-generation utilities

  `constraints/`                      Timing and physical-design
                                      constraints

  `scripts/`                          Reproducible entry-point scripts
                                      for project flows

  `synthesis/`                        Synthesis scripts, generated
                                      netlists, and reports

  `physical_design/`                  Physical implementation scripts,
                                      intermediate data, and reports

  `results/`                          Simulation outputs, verification
                                      evidence, and summarized metrics

  `tools/`                            Tool setup instructions and
                                      environment notes
  -----------------------------------------------------------------------

**Repository hygiene:** Do not commit PDK files, licensed libraries,
tool installations, or large generated databases unless the team is
explicitly permitted and required to share them. Keep generated build
directories out of version control; preserve the scripts, constraints,
source files, and selected reports needed to reproduce the results.

## Verification strategy

Verification should proceed from small blocks to the integrated design:

1.  **Parity generator:** check the four equations against independently
    calculated expected values.
2.  **Transmitter:** verify idle behavior, header/payload ordering,
    parity, and handshake behavior.
3.  **Receiver:** verify header recognition, parity checking, payload
    capture, status signaling, and recovery.
4.  **Top level:** verify end-to-end packet transfers and error
    injection on the link.
5.  **Cross-check:** compare RTL results against the MATLAB reference
    model.

Minimum project scenarios include:

-   Clean packet transmission and reception.
-   One-bit corruption in the header.
-   One-bit corruption in the payload.
-   Two-bit corruption in the header or payload.
-   Payload data equal to the header value, without false triggering.

Additional recommended tests include reset during operation, consecutive
packets, error recovery followed by a clean packet, and representative
data patterns such as all-zero, all-one, alternating, and random values.

## ASIC implementation flow

The intended implementation lifecycle is:

``` text
RTL
 |
 v
RTL simulation and MATLAB cross-check
 |
 v
Synthesis
 |
 v
Gate-level simulation / Formal verification / STA
 |
 v
Floorplanning and power planning
 |
 v
Placement
 |
 v
Clock Tree Synthesis
 |
 v
Routing
 |
 v
RC extraction
 |
 v
Post-layout STA / DRC / LVS
 |
 v
GDSII
```

Record the tool versions, library/PDK setup, constraints, scripts, and
report locations used for each run. Compare pre-layout and post-layout
power, performance, and area (PPA) using measured tool results.

## Reproducibility

The exact commands depend on the installed simulator, MATLAB
environment, Synopsys tools, and local PDK setup. Add the team's
verified commands to `scripts/` and document environment-specific setup
in `tools/tool_setup.md`.

Suggested flow entry points:

  Flow                    Suggested entry point
  ----------------------- ----------------------------------
  RTL simulation          `scripts/run_rtl_sim.sh`
  MATLAB reference        `scripts/run_matlab.sh`
  Synthesis               `scripts/run_synthesis.sh`
  Formal verification     `scripts/run_formal.sh`
  Gate-level simulation   `scripts/run_gls.sh`
  Physical design         `scripts/run_physical_design.sh`

These are proposed script names; they are not supplied project commands.

## Results and reporting

Keep source code separate from generated outputs. For each
implementation stage, retain the relevant logs and reports. The final
report should summarize at least:

  -----------------------------------------------------------------------
  Metric                             Pre-layout               Post-layout
  ------------------- ------------------------- -------------------------
  Cell area                      To be measured            To be measured

  Maximum frequency /            To be measured            To be measured
  critical timing                               

  Power                          To be measured            To be measured

  Timing slack                   To be measured            To be measured

  Utilization                     As applicable            To be measured

  DRC / LVS status         N/A or as applicable            To be reported
  -----------------------------------------------------------------------

Never replace measured results with estimates. Include the conditions
and constraints associated with each reported value.

## Project deliverables

The final submission is expected to include:

-   Project documentation and architecture/FSM diagrams.
-   MATLAB reference code and simulation results.
-   Synthesizable RTL for TX, RX, and the transceiver top level.
-   Testbenches, simulation logs, and waveforms.
-   Synthesis scripts, netlists, timing, area, and power reports.
-   Gate-level simulation and formal-verification results.
-   Physical-design scripts and final layout.
-   DRC/LVS results, extracted parasitics (SPEF), and post-layout timing
    reports.
-   A concise pre-layout versus post-layout PPA summary.

## Open design decisions

Before treating the interface as finalized, document and agree on
details not fully defined by the high-level project description,
including:

-   When `tx_data` is sampled.
-   How `tx_start` behaves while the transmitter is busy or remains
    asserted.
-   Exact cycle timing of `tx_busy`.
-   Whether `rx_valid` indicates header recognition or successful
    payload delivery.
-   How a corrupted header is distinguished from noise or an unrelated
    link word.
-   `rx_error` pulse/level behavior and receiver recovery after errors.
-   Reset behavior during an active transfer and support for
    back-to-back packets.

These decisions should be reflected consistently in the RTL, testbench,
assertions, and final documentation.

## References

-   **Primary project specification:** *RTL-to-GDSII Implementation of
    an Error-Detecting Packet Transceiver*, Ain Shams University, ASIC
    Design and Automation, Fall 2026.
-   Add all external references, tool manuals, library documentation,
    and technical material used by the team to the final project
    documentation.

------------------------------------------------------------------------

**Project status:** In development\
**Target implementation:** 45 nm ASIC flow\
**Design scope:** Fixed-frame Hamming (15,11) packet transceiver; error
detection without correction
