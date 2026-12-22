//-----------------------------------------------------------------------------
// Module      : hamming_rx
// Project     : Hamming (15,11) Error-Detecting Packet Transceiver
// Description : Receiver with header decoder, Hamming (15,11) syndrome checker,
//               and 2-state FSM with registered outputs (rx_data, rx_valid,
//               rx_error) for clean synchronous handoff and zero glitches.
//-----------------------------------------------------------------------------
module hamming_rx (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [14:0] rx_link_in,
    output reg  [10:0] rx_data,
    output reg         rx_valid,
    output reg         rx_error
);

    parameter [10:0] HEADER_DATA = 11'h7EB;

    parameter RX_IDLE    = 1'b0,
              RX_PAYLOAD = 1'b1;

    reg         CS, NS;
    reg         next_valid;
    reg         next_error;
    reg         capture_en;

    wire [10:0] rx_word_data;
    wire [3:0]  syndrome;
    wire        word_err;
    wire        is_header;

    // Syndrome checker for error detection
    hamming_syndrome_chk u_syndrome_chk (
        .codeword_in (rx_link_in),
        .data_out    (rx_word_data),
        .syndrome    (syndrome),
        .word_err    (word_err)
    );

    // Header field comparator
    assign is_header = (rx_word_data == HEADER_DATA);

    // 1. State Update Process (Sequential, async active-low reset)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            CS <= RX_IDLE;
        else
            CS <= NS;
    end

    // 2. State Function Process (Combinational next-state & output intent)
    always @(CS or is_header or word_err) begin
        NS         = RX_IDLE;
        next_valid = 1'b0;
        next_error = 1'b0;
        capture_en = 1'b0;

        case (CS)
            RX_IDLE: begin
                if (is_header && !word_err) begin
                    NS         = RX_PAYLOAD;
                    next_valid = 1'b1;
                    next_error = 1'b0;
                end else if (word_err) begin
                    NS         = RX_IDLE;
                    next_valid = 1'b0;
                    next_error = 1'b1;
                end else begin
                    NS         = RX_IDLE;
                    next_valid = 1'b0;
                    next_error = 1'b0;
                end
            end

            RX_PAYLOAD: begin
                NS         = RX_IDLE;
                capture_en = 1'b1;
                if (word_err) begin
                    next_valid = 1'b0;
                    next_error = 1'b1;
                end else begin
                    next_valid = 1'b1;
                    next_error = 1'b0;
                end
            end

            default: begin
                NS         = RX_IDLE;
                next_valid = 1'b0;
                next_error = 1'b0;
                capture_en = 1'b0;
            end
        endcase
    end

    // 3. Registered Output Stage (prevents glitches on downstream outputs)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_data  <= 11'h000;
            rx_valid <= 1'b0;
            rx_error <= 1'b0;
        end else begin
            rx_valid <= next_valid;
            rx_error <= next_error;
            if (capture_en)
                rx_data <= rx_word_data;
        end
    end

endmodule
