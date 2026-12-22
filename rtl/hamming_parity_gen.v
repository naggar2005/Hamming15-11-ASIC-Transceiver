//-----------------------------------------------------------------------------
// Module      : hamming_parity_gen
// Project     : Hamming (15,11) Error-Detecting Packet Transceiver
// Description : Combinational systematic Hamming (15,11) parity generator.
//               Codeword format: {DATA[10:0], P(3), P(2), P(1), P(0)}
//-----------------------------------------------------------------------------
module hamming_parity_gen (
    input  wire [10:0] data_in,
    output wire [3:0]  parity_out
);

    assign parity_out[3] = data_in[0] ^ data_in[1] ^ data_in[2] ^ data_in[4] ^
                           data_in[6] ^ data_in[7] ^ data_in[10];

    assign parity_out[2] = data_in[2] ^ data_in[3] ^ data_in[4] ^ data_in[5] ^
                           data_in[7] ^ data_in[9] ^ data_in[10];

    assign parity_out[1] = data_in[1] ^ data_in[2] ^ data_in[3] ^ data_in[4] ^
                           data_in[6] ^ data_in[8] ^ data_in[9];

    assign parity_out[0] = data_in[0] ^ data_in[1] ^ data_in[2] ^ data_in[3] ^
                           data_in[5] ^ data_in[7] ^ data_in[8];

endmodule
