//-----------------------------------------------------------------------------
// Module      : hamming_syndrome_chk
// Project     : Hamming (15,11) Error-Detecting Packet Transceiver
// Description : Combinational Hamming (15,11) syndrome checker for single- and
//               double-bit error detection (no error correction).
//-----------------------------------------------------------------------------
module hamming_syndrome_chk (
    input  wire [14:0] codeword_in,
    output wire [10:0] data_out,
    output wire [3:0]  syndrome,
    output wire        word_err
);

    wire [3:0] rx_parity;
    wire [3:0] calc_parity;

    assign data_out  = codeword_in[14:4];
    assign rx_parity = codeword_in[3:0];

    hamming_parity_gen u_parity_gen (
        .data_in    (data_out),
        .parity_out (calc_parity)
    );

    assign syndrome = calc_parity ^ rx_parity;
    assign word_err = (syndrome != 4'b0000);

endmodule
