`timescale 1ns / 1ps
//-----------------------------------------------------------------------------
// Testbench   : tb_hamming_transceiver
// Description : Top-level self-checking testbench supporting:
//                 - Directed test suite (all 5 mandatory PDF scenarios + reset
//                   + back-to-back + error recovery)
//                 - Automated verification against 300 MATLAB golden vectors
//                   (../matlab/vectors/golden_vectors.txt)
//                 - VCD waveform generation (../sim/waves/hamming_transceiver.vcd)
//                 - Conditional SDF annotation for pre-layout & post-layout GLS
//-----------------------------------------------------------------------------
module tb_hamming_transceiver;

    localparam CLK_PERIOD  = 10;
    localparam NUM_VECTORS = 300;
    localparam [10:0] HDR  = 11'h7EB;
    localparam [14:0] HDR_CW = 15'h7EBE;

    reg         clk;
    reg         rst_n;
    reg         tx_start;
    reg  [10:0] tx_data;
    reg  [14:0] err_mask;

    wire        tx_busy;
    wire [14:0] tx_link_out;
    wire [14:0] rx_link_in;
    wire [10:0] rx_data;
    wire        rx_valid;
    wire        rx_error;

    // Channel error injection model between TX output and RX input
    assign rx_link_in = tx_link_out ^ err_mask;

    // Instantiate Device Under Test
    hamming_transceiver dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .tx_start    (tx_start),
        .tx_data     (tx_data),
        .tx_busy     (tx_busy),
        .tx_link_out (tx_link_out),
        .rx_link_in  (rx_link_in),
        .rx_data     (rx_data),
        .rx_valid    (rx_valid),
        .rx_error    (rx_error)
    );

    // Conditional SDF Back-Annotation for Gate-Level Simulation (Lecture 05)
`ifdef SDF_SYN
    initial begin
        $display("[GLS] Annotating pre-layout SDF: ../syn/output/hamming_transceiver.sdf");
        $sdf_annotate("../syn/output/hamming_transceiver.sdf", dut);
    end
`endif
`ifdef SDF_PNR
    initial begin
        $display("[GLS] Annotating post-layout SDF: ../pnr/output/hamming_transceiver_icc.sdf");
        $sdf_annotate("../pnr/output/hamming_transceiver_icc.sdf", dut);
    end
`endif

    // Clock generation (100 MHz, 10 ns period)
    initial clk = 1'b0;
    always #(CLK_PERIOD / 2) clk = ~clk;

    // Golden vector memory (96-bit packed hex records)
    reg [95:0] golden_mem [0:NUM_VECTORS-1];

    integer log_fd;
    integer directed_errors;
    integer golden_errors;
    integer idx;

    // Per-vector unpacked fields
    reg [10:0] v_pay;
    reg [14:0] v_h_mask;
    reg [14:0] v_p_mask;
    reg [14:0] v_exp_hdr_cw;
    reg [14:0] v_exp_pay_cw;
    reg  [3:0] v_exp_flags;
    reg [10:0] v_exp_rx_data;

    // Captured DUT outputs
    reg [14:0] got_tx_hdr;
    reg [14:0] got_tx_pay;
    reg        got_hv, got_he, got_pv, got_pe;
    reg  [3:0] got_flags;
    reg [10:0] got_rx_data;

    // Reference parity function for directed tests
    function [3:0] calc_parity;
        input [10:0] D;
        begin
            calc_parity[3] = D[0] ^ D[1] ^ D[2] ^ D[4] ^ D[6] ^ D[7] ^ D[10];
            calc_parity[2] = D[2] ^ D[3] ^ D[4] ^ D[5] ^ D[7] ^ D[9] ^ D[10];
            calc_parity[1] = D[1] ^ D[2] ^ D[3] ^ D[4] ^ D[6] ^ D[8] ^ D[9];
            calc_parity[0] = D[0] ^ D[1] ^ D[2] ^ D[3] ^ D[5] ^ D[7] ^ D[8];
        end
    endfunction

    // Run one complete 2-word packet across TX -> channel error injector -> RX
    task run_packet;
        input  [10:0] pay;
        input  [14:0] h_msk;
        input  [14:0] p_msk;
        output [14:0] out_tx_hdr;
        output [14:0] out_tx_pay;
        output        out_hv;
        output        out_he;
        output        out_pv;
        output        out_pe;
        output [10:0] out_rx_data;
        begin
            // Drive tx_start and tx_data cleanly at negedge clk (TX_IDLE)
            @(negedge clk);
            tx_start = 1'b1;
            tx_data  = pay;
            err_mask = 15'h0000;

            // Edge A: TX latches tx_data and enters TX_HDR; inject header mask 1 ns later
            @(posedge clk);
            #1;
            err_mask = h_msk;

            // Sample TX Word 0 (HDR) at negedge clk and deassert tx_start
            @(negedge clk);
            out_tx_hdr = tx_link_out;
            tx_start   = 1'b0;

            // Edge B: TX enters TX_PAYLOAD; RX evaluates Word 0 (HDR); inject payload mask 1 ns later
            @(posedge clk);
            #1;
            err_mask = p_msk;

            // Sample TX Word 1 (PAYLOAD) and RX Word 0 response
            @(negedge clk);
            out_tx_pay = tx_link_out;
            out_hv     = rx_valid;
            out_he     = rx_error;

            // Edge C: TX returns to TX_IDLE; RX evaluates Word 1 (PAYLOAD)
            @(posedge clk);
            #1;
            err_mask = 15'h0000;

            // Sample RX Word 1 response
            @(negedge clk);
            out_pv      = rx_valid;
            out_pe      = rx_error;
            out_rx_data = rx_data;
        end
    endtask

    task directed_check;
        input [255:0] name;
        input [10:0]  pay;
        input [14:0]  h_msk;
        input [14:0]  p_msk;
        input         exp_hv, exp_he, exp_pv, exp_pe;
        input         check_data;
        input [10:0]  exp_data;
        reg   [14:0]  exp_pay_cw;
        reg           ok;
        begin
            exp_pay_cw = {pay, calc_parity(pay)};
            run_packet(pay, h_msk, p_msk,
                       got_tx_hdr, got_tx_pay,
                       got_hv, got_he, got_pv, got_pe, got_rx_data);
            ok = (got_tx_hdr === HDR_CW) &&
                 (got_tx_pay === exp_pay_cw) &&
                 (got_hv === exp_hv) && (got_he === exp_he) &&
                 (got_pv === exp_pv) && (got_pe === exp_pe) &&
                 (!check_data || (got_rx_data === exp_data));
            if (ok) begin
                $display("  [PASS] %-34s | TX=(%04h,%04h) | W0(v=%b,e=%b) W1(v=%b,e=%b,d=%03h)",
                         name, got_tx_hdr, got_tx_pay, got_hv, got_he, got_pv, got_pe, got_rx_data);
            end else begin
                $display("  [FAIL] %-34s | TX=(%04h,%04h) | W0(v=%b,e=%b) W1(v=%b,e=%b,d=%03h) EXP W0(%b,%b) W1(%b,%b,%03h)",
                         name, got_tx_hdr, got_tx_pay, got_hv, got_he, got_pv, got_pe, got_rx_data,
                         exp_hv, exp_he, exp_pv, exp_pe, exp_data);
                directed_errors = directed_errors + 1;
            end
        end
    endtask

    initial begin
        // Dump VCD waveform for GTKWave / report extraction
        $dumpfile("../sim/waves/hamming_transceiver.vcd");
        $dumpvars(0, tb_hamming_transceiver);

        directed_errors = 0;
        golden_errors   = 0;
        rst_n           = 1'b0;
        tx_start        = 1'b0;
        tx_data         = 11'h000;
        err_mask        = 15'h0000;

        $display("============================================================");
        $display("  Starting tb_hamming_transceiver");
        $display("============================================================");

        // Hold async reset for 2 cycles
        #(CLK_PERIOD * 2);
        if (tx_busy !== 1'b0 || tx_link_out !== 15'h0000 ||
            rx_valid !== 1'b0 || rx_error !== 1'b0 || rx_data !== 11'h000) begin
            $display("  [FAIL] Reset values incorrect!");
            directed_errors = directed_errors + 1;
        end else begin
            $display("  [PASS] RESET_VALUES                       | tx_busy=0 tx_link=0000 rx_v=0 rx_e=0 rx_d=000");
        end

        @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        // -----------------------------------------------------------------
        // Phase 1: Explicit Directed Test Cases (All 5 Mandatory PDF Cases)
        // -----------------------------------------------------------------
        $display("\n--- Phase 1: Directed Test Suite ---");
        directed_check("1_CLEAN_PACKET_0x3A5",          11'h3A5, 15'h0000, 15'h0000, 1'b1, 1'b0, 1'b1, 1'b0, 1'b1, 11'h3A5);
        directed_check("2_HDR_1BIT_ERR_DATA_BIT10",     11'h15A, 15'h4000, 15'h0000, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 11'h000);
        directed_check("2_HDR_1BIT_ERR_PARITY_BIT0",    11'h15A, 15'h0001, 15'h0000, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 11'h000);
        directed_check("3_PAY_1BIT_ERR_DATA_BIT4",      11'h2CC, 15'h0000, 15'h0010, 1'b1, 1'b0, 1'b0, 1'b1, 1'b1, 11'h2CD);
        directed_check("3_PAY_1BIT_ERR_PARITY_BIT3",    11'h2CC, 15'h0000, 15'h0008, 1'b1, 1'b0, 1'b0, 1'b1, 1'b1, 11'h2CC);
        directed_check("4_HDR_2BIT_ERR_BITS_0_14",      11'h4B2, 15'h4001, 15'h0000, 1'b0, 1'b1, 1'b0, 1'b0, 1'b0, 11'h000);
        directed_check("4_PAY_2BIT_ERR_BITS_2_9",       11'h4B2, 15'h0000, 15'h0204, 1'b1, 1'b0, 1'b0, 1'b1, 1'b1, 11'h492);
        directed_check("5_PAYLOAD_EQ_HDR_NO_FALSE_TRIG",HDR,     15'h0000, 15'h0000, 1'b1, 1'b0, 1'b1, 1'b0, 1'b1, HDR);
        // Verify next idle cycle after PAYLOAD==HDR stays completely silent
        @(negedge clk);
        if (rx_valid !== 1'b0 || rx_error !== 1'b0 || tx_busy !== 1'b0) begin
            $display("  [FAIL] False re-trigger detected after PAYLOAD == HDR!");
            directed_errors = directed_errors + 1;
        end else begin
            $display("  [PASS] 5b_POST_PAYLOAD_EQ_HDR_SILENT      | rx_valid=0 rx_error=0 tx_busy=0");
        end
        directed_check("6_RECOVERY_CLEAN_0x7FF",        11'h7FF, 15'h0000, 15'h0000, 1'b1, 1'b0, 1'b1, 1'b0, 1'b1, 11'h7FF);

        // 7: Back-to-back clean packets (no idle gap; hold tx_start across Pkt1 PAY)
        @(negedge clk);
        tx_start = 1'b1; tx_data = 11'h111; err_mask = 15'h0000;
        @(negedge clk); // Pkt1 HDR on link
        tx_data = 11'h222; // New payload ready while tx_start stays high
        @(negedge clk); // Pkt1 PAY on link; RX has evaluated Pkt1 HDR
        if (rx_valid !== 1'b1 || rx_error !== 1'b0) begin
            $display("  [FAIL] 7_BACK_TO_BACK_PACKETS (Pkt1 HDR)");
            directed_errors = directed_errors + 1;
        end
        @(negedge clk); // Pkt2 HDR on link (tx_start was 1 at end of Pkt1 PAY); RX evaluated Pkt1 PAY
        if (rx_valid !== 1'b1 || rx_error !== 1'b0 || rx_data !== 11'h111) begin
            $display("  [FAIL] 7_BACK_TO_BACK_PACKETS (Pkt1 PAY)");
            directed_errors = directed_errors + 1;
        end
        tx_start = 1'b0; // Deassert during Pkt2 HDR so TX returns to IDLE after Pkt2 PAY
        @(negedge clk); // Pkt2 PAY on link; RX evaluated Pkt2 HDR
        if (rx_valid !== 1'b1 || rx_error !== 1'b0) begin
            $display("  [FAIL] 7_BACK_TO_BACK_PACKETS (Pkt2 HDR)");
            directed_errors = directed_errors + 1;
        end
        @(negedge clk); // IDLE on link; RX evaluated Pkt2 PAY
        if (rx_valid !== 1'b1 || rx_error !== 1'b0 || rx_data !== 11'h222) begin
            $display("  [FAIL] 7_BACK_TO_BACK_PACKETS (Pkt2 PAY)");
            directed_errors = directed_errors + 1;
        end else begin
            $display("  [PASS] 7_BACK_TO_BACK_PACKETS             | Pkt1=0x111, Pkt2=0x222 received cleanly");
        end
        @(negedge clk);

        // -----------------------------------------------------------------
        // Phase 2: Automated Verification Against 300 MATLAB Golden Vectors
        // -----------------------------------------------------------------
        $display("\n--- Phase 2: Automated Verification vs 300 MATLAB Golden Vectors ---");
        $readmemh("../matlab/vectors/golden_vectors.txt", golden_mem);
        log_fd = $fopen("../sim/logs/rtl_vs_matlab_results.txt", "w");
        if (!log_fd) begin
            $display("[ERROR] Could not open ../sim/logs/rtl_vs_matlab_results.txt for writing.");
            $finish;
        end
        $fwrite(log_fd, "# TX_HDR TX_PAY FLAGS RX_DATA (hex)\n");

        for (idx = 0; idx < NUM_VECTORS; idx = idx + 1) begin
            v_pay         = golden_mem[idx][94:84];
            v_h_mask      = golden_mem[idx][82:68];
            v_p_mask      = golden_mem[idx][66:52];
            v_exp_hdr_cw  = golden_mem[idx][50:36];
            v_exp_pay_cw  = golden_mem[idx][34:20];
            v_exp_flags   = golden_mem[idx][19:16];
            v_exp_rx_data = golden_mem[idx][10:0];

            run_packet(v_pay, v_h_mask, v_p_mask,
                       got_tx_hdr, got_tx_pay,
                       got_hv, got_he, got_pv, got_pe, got_rx_data);
            got_flags = {got_hv, got_he, got_pv, got_pe};

            $fwrite(log_fd, "%04X %04X %1X %03X\n",
                    got_tx_hdr, got_tx_pay, got_flags, got_rx_data);

            if ((got_tx_hdr !== v_exp_hdr_cw) ||
                (got_tx_pay !== v_exp_pay_cw) ||
                (got_flags  !== v_exp_flags)  ||
                (v_exp_flags[1] && (got_rx_data !== v_exp_rx_data))) begin
                $display("  [FAIL] Vec %3d | EXP=(%04h %04h %1h %03h) GOT=(%04h %04h %1h %03h)",
                         idx + 1, v_exp_hdr_cw, v_exp_pay_cw, v_exp_flags, v_exp_rx_data,
                         got_tx_hdr, got_tx_pay, got_flags, got_rx_data);
                golden_errors = golden_errors + 1;
            end
        end

        $fclose(log_fd);

        $display("  Golden vectors tested : %0d", NUM_VECTORS);
        $display("  Golden vector errors  : %0d", golden_errors);
        $display("------------------------------------------------------------");
        $display("  tb_hamming_transceiver COMPLETE: directed_errors=%0d, golden_errors=%0d, total_errors=%0d",
                 directed_errors, golden_errors, directed_errors + golden_errors);
        $display("============================================================");
        $finish;
    end

endmodule
