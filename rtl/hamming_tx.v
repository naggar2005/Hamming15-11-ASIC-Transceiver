//-----------------------------------------------------------------------------
// Module      : hamming_tx
// Project     : Hamming (15,11) Error-Detecting Packet Transceiver
// Description : Transmitter with fixed 2-word framing (HDR + PAYLOAD),
//               shared systematic Hamming (15,11) parity generator, and
//               2-always-block FSM with glitch-free Moore tx_busy output.
//-----------------------------------------------------------------------------
module hamming_tx (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        tx_start,
    input  wire [10:0] tx_data,
    output wire        tx_busy,
    output reg  [14:0] tx_link_out
);

    parameter [10:0] HEADER_DATA = 11'h7EB;

    // Output-bit state encoding: CS[1] directly drives tx_busy (glitch-free)
    parameter [1:0] TX_IDLE    = 2'b00,
                    TX_HDR     = 2'b10,
                    TX_PAYLOAD = 2'b11;

    reg  [1:0]  CS, NS;
    reg  [10:0] payload_reg;
    wire [10:0] enc_data_in;
    wire [3:0]  parity_bits;

    // Shared Hamming (15,11) parity generator
    assign enc_data_in = (CS == TX_HDR) ? HEADER_DATA : payload_reg;

    hamming_parity_gen u_tx_parity (
        .data_in    (enc_data_in),
        .parity_out (parity_bits)
    );

    // 1. State Update & Payload Capture Process (Sequential, async active-low reset)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            CS          <= TX_IDLE;
            payload_reg <= 11'h000;
        end else begin
            CS <= NS;
            if (((CS == TX_IDLE) || (CS == TX_PAYLOAD)) && tx_start) begin
                payload_reg <= tx_data;
            end
        end
    end

    // 2. Next-State and Output Framing Process (Combinational)
    always @(CS or tx_start or payload_reg or parity_bits) begin
        NS          = TX_IDLE;
        tx_link_out = 15'h0000;

        case (CS)
            TX_IDLE: begin
                tx_link_out = 15'h0000;
                if (tx_start)
                    NS = TX_HDR;
                else
                    NS = TX_IDLE;
            end

            TX_HDR: begin
                tx_link_out = {HEADER_DATA, parity_bits};
                NS          = TX_PAYLOAD;
            end

            TX_PAYLOAD: begin
                tx_link_out = {payload_reg, parity_bits};
                if (tx_start)
                    NS = TX_HDR;
                else
                    NS = TX_IDLE;
            end

            default: begin
                NS          = TX_IDLE;
                tx_link_out = 15'h0000;
            end
        endcase
    end

    // Moore output directly from state MSB flip-flop (zero combinational glitches)
    assign tx_busy = CS[1];

endmodule
