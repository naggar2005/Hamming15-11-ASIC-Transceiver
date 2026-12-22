`timescale 1ns / 1ps
//-----------------------------------------------------------------------------
// Testbench   : tb_hamming_rx
// Description : Unit-level self-checking testbench for hamming_rx.
//               Verifies reset, idle silence, clean packets, all 15 single-bit
//               header errors, all 15 single-bit payload errors, 2-bit errors,
//               payload == header corner case, back-to-back, and recovery.
//-----------------------------------------------------------------------------
module tb_hamming_rx;

    localparam CLK_PERIOD  = 10;
    localparam [10:0] HDR  = 11'h7EB;
    localparam [14:0] HDR_CW = 15'h7EBE;

    reg         clk;
    reg         rst_n;
    reg  [14:0] rx_link_in;
    wire [10:0] rx_data;
    wire        rx_valid;
    wire        rx_error;

    integer num_errors;
    integer num_checks;
    integer b;
    integer i;
    integer j;

    hamming_rx uut (
        .clk        (clk),
        .rst_n      (rst_n),
        .rx_link_in (rx_link_in),
        .rx_data    (rx_data),
        .rx_valid   (rx_valid),
        .rx_error   (rx_error)
    );

    initial clk = 1'b0;
    always #(CLK_PERIOD / 2) clk = ~clk;

    function [3:0] calc_parity;
        input [10:0] D;
        begin
            calc_parity[3] = D[0] ^ D[1] ^ D[2] ^ D[4] ^ D[6] ^ D[7] ^ D[10];
            calc_parity[2] = D[2] ^ D[3] ^ D[4] ^ D[5] ^ D[7] ^ D[9] ^ D[10];
            calc_parity[1] = D[1] ^ D[2] ^ D[3] ^ D[4] ^ D[6] ^ D[8] ^ D[9];
            calc_parity[0] = D[0] ^ D[1] ^ D[2] ^ D[3] ^ D[5] ^ D[7] ^ D[8];
        end
    endfunction

    task check_rx;
        input        exp_valid;
        input        exp_err;
        input        check_data;
        input [10:0] exp_data;
        input [255:0] label;
        begin
            num_checks = num_checks + 1;
            if ((rx_valid !== exp_valid) || (rx_error !== exp_err) ||
                (check_data && (rx_data !== exp_data))) begin
                $display("[FAIL] %0s | t=%0t | EXP v=%b e=%b d=0x%03h | GOT v=%b e=%b d=0x%03h",
                         label, $time, exp_valid, exp_err, exp_data, rx_valid, rx_error, rx_data);
                num_errors = num_errors + 1;
            end
        end
    endtask

    task apply_packet;
        input [10:0] pay_data;
        input [14:0] h_mask;
        input [14:0] p_mask;
        reg   [14:0] w0;
        reg   [14:0] w1;
        reg          w0_err;
        reg          w1_err;
        begin
            w0 = HDR_CW ^ h_mask;
            w1 = {pay_data, calc_parity(pay_data)} ^ p_mask;
            w0_err = (calc_parity(w0[14:4]) != w0[3:0]);
            w1_err = (calc_parity(w1[14:4]) != w1[3:0]);

            // Word 0 (header)
            @(negedge clk);
            rx_link_in = w0;
            @(negedge clk);
            if ((w0[14:4] == HDR) && !w0_err)
                check_rx(1'b1, 1'b0, 1'b0, 11'h000, "PKT_HDR_OK");
            else if (w0_err)
                check_rx(1'b0, 1'b1, 1'b0, 11'h000, "PKT_HDR_ERR");
            else
                check_rx(1'b0, 1'b0, 1'b0, 11'h000, "PKT_HDR_IGN");

            // Word 1 (payload)
            rx_link_in = w1;
            @(negedge clk);
            if ((w0[14:4] == HDR) && !w0_err) begin
                if (w1_err)
                    check_rx(1'b0, 1'b1, 1'b1, w1[14:4], "PKT_PAY_ERR");
                else
                    check_rx(1'b1, 1'b0, 1'b1, w1[14:4], "PKT_PAY_OK");
            end else begin
                check_rx(((w1[14:4] == HDR) && !w1_err), w1_err, 1'b0, 11'h000, "PKT_SKIP_PAY");
            end

            // Return to idle
            rx_link_in = 15'h0000;
            @(negedge clk);
            check_rx(1'b0, 1'b0, 1'b0, 11'h000, "PKT_POST_IDLE");
        end
    endtask

    initial begin
        num_errors = 0;
        num_checks = 0;
        rst_n      = 1'b0;
        rx_link_in = 15'h0000;

        $display("============================================================");
        $display("  Starting tb_hamming_rx");
        $display("============================================================");

        // Test 1: Reset and idle silence
        #(CLK_PERIOD * 2);
        check_rx(1'b0, 1'b0, 1'b1, 11'h000, "RESET_STATE");
        @(negedge clk);
        rst_n = 1'b1;
        repeat (3) begin
            @(negedge clk);
            check_rx(1'b0, 1'b0, 1'b0, 11'h000, "IDLE_SILENCE");
        end

        // Test 2: Clean packets
        apply_packet(11'h000, 15'h0000, 15'h0000);
        apply_packet(11'h7FF, 15'h0000, 15'h0000);
        apply_packet(11'h555, 15'h0000, 15'h0000);
        apply_packet(11'h2AA, 15'h0000, 15'h0000);

        // Test 3: All 15 single-bit errors in Header
        for (b = 0; b < 15; b = b + 1) begin
            apply_packet(11'h15A, (15'h0001 << b), 15'h0000);
        end

        // Test 4: All 15 single-bit errors in Payload
        for (b = 0; b < 15; b = b + 1) begin
            apply_packet(11'h333, 15'h0000, (15'h0001 << b));
        end

        // Test 5: Exhaustive all 105 two-bit errors in Header
        for (i = 0; i < 15; i = i + 1) begin
            for (j = i + 1; j < 15; j = j + 1) begin
                apply_packet(11'h0A5, (15'h0001 << i) | (15'h0001 << j), 15'h0000);
            end
        end

        // Test 6: Exhaustive all 105 two-bit errors in Payload
        for (i = 0; i < 15; i = i + 1) begin
            for (j = i + 1; j < 15; j = j + 1) begin
                apply_packet(11'h612, 15'h0000, (15'h0001 << i) | (15'h0001 << j));
            end
        end

        // Test 7: Payload data equals header (11'h7EB) — no false re-trigger on next cycle
        apply_packet(HDR, 15'h0000, 15'h0000);

        // Test 8: Valid non-header word in RX_IDLE is ignored without error
        @(negedge clk);
        rx_link_in = {11'h123, calc_parity(11'h123)};
        @(negedge clk);
        check_rx(1'b0, 1'b0, 1'b0, 11'h000, "VALID_NON_HDR_IDLE");
        rx_link_in = 15'h0000;
        @(negedge clk);
        check_rx(1'b0, 1'b0, 1'b0, 11'h000, "AFTER_NON_HDR_IDLE");

        // Test 9: Back-to-back packets with no idle cycle
        @(negedge clk); rx_link_in = HDR_CW;
        @(negedge clk); check_rx(1'b1, 1'b0, 1'b0, 11'h000, "B2B_P1_HDR");
        rx_link_in = {11'h111, calc_parity(11'h111)};
        @(negedge clk); check_rx(1'b1, 1'b0, 1'b1, 11'h111, "B2B_P1_PAY");
        rx_link_in = HDR_CW;
        @(negedge clk); check_rx(1'b1, 1'b0, 1'b0, 11'h000, "B2B_P2_HDR");
        rx_link_in = {11'h222, calc_parity(11'h222)};
        @(negedge clk); check_rx(1'b1, 1'b0, 1'b1, 11'h222, "B2B_P2_PAY");
        rx_link_in = 15'h0000;
        @(negedge clk); check_rx(1'b0, 1'b0, 1'b0, 11'h000, "B2B_END_IDLE");

        $display("------------------------------------------------------------");
        $display("  tb_hamming_rx COMPLETE: %0d checks, %0d errors", num_checks, num_errors);
        $display("============================================================");
        $finish;
    end

endmodule
