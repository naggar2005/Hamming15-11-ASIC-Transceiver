`timescale 1ns / 1ps
//-----------------------------------------------------------------------------
// Testbench   : tb_hamming_tx
// Description : Unit-level self-checking testbench for hamming_tx.
//               Verifies reset, framing, input latching, back-to-back packets,
//               mid-packet reset recovery, and all 2048 payload encodings.
//-----------------------------------------------------------------------------
module tb_hamming_tx;

    localparam CLK_PERIOD  = 10;
    localparam [10:0] HDR  = 11'h7EB;
    localparam [14:0] HDR_CW = 15'h7EBE;

    reg         clk;
    reg         rst_n;
    reg         tx_start;
    reg  [10:0] tx_data;
    wire        tx_busy;
    wire [14:0] tx_link_out;

    integer num_errors;
    integer num_checks;
    integer d;

    hamming_tx uut (
        .clk         (clk),
        .rst_n       (rst_n),
        .tx_start    (tx_start),
        .tx_data     (tx_data),
        .tx_busy     (tx_busy),
        .tx_link_out (tx_link_out)
    );

    initial clk = 1'b0;
    always #(CLK_PERIOD / 2) clk = ~clk;

    // Reference parity function (matches PDF equations)
    function [3:0] calc_parity;
        input [10:0] D;
        begin
            calc_parity[3] = D[0] ^ D[1] ^ D[2] ^ D[4] ^ D[6] ^ D[7] ^ D[10];
            calc_parity[2] = D[2] ^ D[3] ^ D[4] ^ D[5] ^ D[7] ^ D[9] ^ D[10];
            calc_parity[1] = D[1] ^ D[2] ^ D[3] ^ D[4] ^ D[6] ^ D[8] ^ D[9];
            calc_parity[0] = D[0] ^ D[1] ^ D[2] ^ D[3] ^ D[5] ^ D[7] ^ D[8];
        end
    endfunction

    task check_outputs;
        input        exp_busy;
        input [14:0] exp_word;
        input [255:0] label;
        begin
            num_checks = num_checks + 1;
            if ((tx_busy !== exp_busy) || (tx_link_out !== exp_word)) begin
                $display("[FAIL] %0s | t=%0t | EXP busy=%b word=0x%04h | GOT busy=%b word=0x%04h",
                         label, $time, exp_busy, exp_word, tx_busy, tx_link_out);
                num_errors = num_errors + 1;
            end
        end
    endtask

    task send_single_packet;
        input [10:0] data_val;
        input        mutate_during_hdr;
        input [10:0] alt_data;
        reg   [14:0] exp_pay_cw;
        begin
            exp_pay_cw = {data_val, calc_parity(data_val)};

            @(negedge clk);
            tx_start = 1'b1;
            tx_data  = data_val;

            // Cycle 1: Header output
            @(negedge clk);
            check_outputs(1'b1, HDR_CW, "TX_HDR");
            tx_start = 1'b0;
            if (mutate_during_hdr)
                tx_data = alt_data;

            // Cycle 2: Payload output (must reflect latched data_val)
            @(negedge clk);
            check_outputs(1'b1, exp_pay_cw, "TX_PAYLOAD");

            // Cycle 3: Return to idle
            @(negedge clk);
            check_outputs(1'b0, 15'h0000, "TX_IDLE");
        end
    endtask

    initial begin
        num_errors = 0;
        num_checks = 0;
        rst_n      = 1'b0;
        tx_start   = 1'b0;
        tx_data    = 11'h000;

        $display("============================================================");
        $display("  Starting tb_hamming_tx");
        $display("============================================================");

        // Test 1: Asynchronous reset state
        #(CLK_PERIOD * 2);
        check_outputs(1'b0, 15'h0000, "RESET_STATE");

        @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);
        check_outputs(1'b0, 15'h0000, "POST_RESET_IDLE");

        // Test 2: Single clean packet + boundary values
        send_single_packet(11'h000, 1'b0, 11'h000);
        send_single_packet(11'h7FF, 1'b0, 11'h000);
        send_single_packet(11'h555, 1'b0, 11'h000);
        send_single_packet(11'h2AA, 1'b0, 11'h000);
        send_single_packet(HDR,     1'b0, 11'h000);

        // Test 3: Mutating tx_data during HDR must not corrupt latched payload
        send_single_packet(11'h123, 1'b1, 11'h6DC);

        // Test 4: Back-to-back transmission (tx_start held high)
        @(negedge clk);
        tx_start = 1'b1;
        tx_data  = 11'h3C9;
        @(negedge clk);
        check_outputs(1'b1, HDR_CW, "B2B_PKT1_HDR");
        tx_data = 11'h456; // Ready for packet 2 capture at end of PAYLOAD
        @(negedge clk);
        check_outputs(1'b1, {11'h3C9, calc_parity(11'h3C9)}, "B2B_PKT1_PAY");
        @(negedge clk);
        check_outputs(1'b1, HDR_CW, "B2B_PKT2_HDR");
        tx_start = 1'b0;
        @(negedge clk);
        check_outputs(1'b1, {11'h456, calc_parity(11'h456)}, "B2B_PKT2_PAY");
        @(negedge clk);
        check_outputs(1'b0, 15'h0000, "B2B_IDLE");

        // Test 5: Asynchronous reset mid-packet
        @(negedge clk);
        tx_start = 1'b1;
        tx_data  = 11'h712;
        @(negedge clk);
        check_outputs(1'b1, HDR_CW, "MID_RST_HDR");
        tx_start = 1'b0;
        #2;
        rst_n = 1'b0;
        #2;
        check_outputs(1'b0, 15'h0000, "MID_RST_ASSERT");
        @(negedge clk);
        rst_n = 1'b1;
        send_single_packet(11'h0F0, 1'b0, 11'h000);

        // Test 6: Exhaustive check across all 2048 11-bit data words
        $display("  Running exhaustive 2048-word parity encoding check...");
        for (d = 0; d < 2048; d = d + 1) begin
            @(negedge clk);
            tx_start = 1'b1;
            tx_data  = d[10:0];
            @(negedge clk);
            check_outputs(1'b1, HDR_CW, "EXH_HDR");
            tx_start = 1'b0;
            @(negedge clk);
            check_outputs(1'b1, {d[10:0], calc_parity(d[10:0])}, "EXH_PAY");
        end
        @(negedge clk);
        check_outputs(1'b0, 15'h0000, "EXH_FINAL_IDLE");

        $display("------------------------------------------------------------");
        $display("  tb_hamming_tx COMPLETE: %0d checks, %0d errors", num_checks, num_errors);
        $display("============================================================");
        $finish;
    end

endmodule
