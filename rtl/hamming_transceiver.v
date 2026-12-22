module hamming_transceiver (
    input  wire        clk,
    input  wire        rst_n,
    // Transmitter interface
    input  wire        tx_start,
    input  wire [10:0] tx_data,
    output wire        tx_busy,
    output wire [14:0] tx_link_out,
    // Receiver interface
    input  wire [14:0] rx_link_in,
    output wire [10:0] rx_data,
    output wire        rx_valid,
    output wire        rx_error
);

    hamming_tx u_tx (
        .clk         (clk),
        .rst_n       (rst_n),
        .tx_start    (tx_start),
        .tx_data     (tx_data),
        .tx_busy     (tx_busy),
        .tx_link_out (tx_link_out)
    );

    hamming_rx u_rx (
        .clk         (clk),
        .rst_n       (rst_n),
        .rx_link_in  (rx_link_in),
        .rx_data     (rx_data),
        .rx_valid    (rx_valid),
        .rx_error    (rx_error)
    );

endmodule
