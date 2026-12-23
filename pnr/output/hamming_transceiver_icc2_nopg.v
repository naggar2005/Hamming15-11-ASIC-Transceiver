// IC Compiler II Verilog Writer
// Generated on 12/23/2026 at 21:11:23
// Library Name: hamming_transceiver.nlib
// Block Name: hamming_transceiver
// User Label: 
// Write Command: write_verilog -exclude { pg_objects leaf_module_declarations physical_only_cells filler_cells } /home/ICer/Hamming15-11-ASIC-Transceiver/pnr/output/hamming_transceiver_icc2_nopg.v
module hamming_parity_gen_1 ( data_in , parity_out ) ;
input  [10:0] data_in ;
output [3:0] parity_out ;

wire n1 ;
wire n15 ;
wire n16 ;
wire n17 ;
wire n18 ;
wire n19 ;
wire n20 ;
wire n21 ;
wire n22 ;
wire n23 ;
wire n24 ;
wire n25 ;
wire n26 ;
wire n27 ;

XOR2_X1 U4 ( .A ( n27 ) , .B ( n26 ) , .Z ( parity_out[3] ) ) ;
XOR2_X1 U6 ( .A ( data_in[10] ) , .B ( n23 ) , .Z ( n27 ) ) ;
XOR2_X1 U7 ( .A ( n22 ) , .B ( n21 ) , .Z ( parity_out[2] ) ) ;
XOR2_X1 U8 ( .A ( n20 ) , .B ( n19 ) , .Z ( n21 ) ) ;
XOR2_X1 U9 ( .A ( data_in[2] ) , .B ( data_in[10] ) , .Z ( n19 ) ) ;
XOR2_X1 U10 ( .A ( data_in[4] ) , .B ( n18 ) , .Z ( n22 ) ) ;
XOR2_X1 U11 ( .A ( data_in[9] ) , .B ( data_in[7] ) , .Z ( n18 ) ) ;
XOR2_X1 U12 ( .A ( n17 ) , .B ( n16 ) , .Z ( parity_out[1] ) ) ;
XOR2_X1 U13 ( .A ( n24 ) , .B ( n15 ) , .Z ( n16 ) ) ;
XOR2_X1 U14 ( .A ( n15 ) , .B ( n1 ) , .Z ( parity_out[0] ) ) ;
XOR2_X1 U15 ( .A ( n23 ) , .B ( n20 ) , .Z ( n1 ) ) ;
XOR2_X1 U16 ( .A ( data_in[3] ) , .B ( data_in[5] ) , .Z ( n20 ) ) ;
XOR2_X1 U17 ( .A ( data_in[7] ) , .B ( data_in[0] ) , .Z ( n23 ) ) ;
XOR2_X1 U18 ( .A ( n25 ) , .B ( data_in[8] ) , .Z ( n15 ) ) ;
XOR2_X1 U19 ( .A ( data_in[2] ) , .B ( data_in[1] ) , .Z ( n25 ) ) ;
XNOR2_X1 U1 ( .A ( data_in[3] ) , .B ( data_in[9] ) , .ZN ( n17 ) ) ;
XNOR2_X1 U2 ( .A ( n24 ) , .B ( n25 ) , .ZN ( n26 ) ) ;
XNOR2_X1 U3 ( .A ( data_in[4] ) , .B ( data_in[6] ) , .ZN ( n24 ) ) ;
endmodule


module hamming_syndrome_chk ( codeword_in , data_out , syndrome , word_err ) ;
input  [14:0] codeword_in ;
output [10:0] data_out ;
output [3:0] syndrome ;
output word_err ;

wire N_gOb0_syndrome_3_ ;
wire N_gOb1_syndrome_2_ ;
wire N_gOb2_syndrome_1_ ;
wire N_gOb3_syndrome_0_ ;
wire [3:0] calc_parity ;

assign data_out[10] = codeword_in[14] ;
assign data_out[9] = codeword_in[13] ;
assign data_out[8] = codeword_in[12] ;
assign data_out[7] = codeword_in[11] ;
assign data_out[6] = codeword_in[10] ;
assign data_out[5] = codeword_in[9] ;
assign data_out[4] = codeword_in[8] ;
assign data_out[3] = codeword_in[7] ;
assign data_out[2] = codeword_in[6] ;
assign data_out[1] = codeword_in[5] ;
assign data_out[0] = codeword_in[4] ;

hamming_parity_gen_1 u_parity_gen ( .data_in ( codeword_in[14:4] ) , 
    .parity_out ( calc_parity ) ) ;
XOR2_X1 U2 ( .A ( codeword_in[3] ) , .B ( calc_parity[3] ) , 
    .Z ( N_gOb0_syndrome_3_ ) ) ;
XOR2_X1 U3 ( .A ( codeword_in[2] ) , .B ( calc_parity[2] ) , 
    .Z ( N_gOb1_syndrome_2_ ) ) ;
XOR2_X1 U4 ( .A ( codeword_in[1] ) , .B ( calc_parity[1] ) , 
    .Z ( N_gOb2_syndrome_1_ ) ) ;
XOR2_X1 U5 ( .A ( codeword_in[0] ) , .B ( calc_parity[0] ) , 
    .Z ( N_gOb3_syndrome_0_ ) ) ;
OR4_X1 U1 ( .A1 ( N_gOb3_syndrome_0_ ) , .A2 ( N_gOb2_syndrome_1_ ) , 
    .A3 ( N_gOb1_syndrome_2_ ) , .A4 ( N_gOb0_syndrome_3_ ) , 
    .ZN ( word_err ) ) ;
endmodule


module hamming_rx ( clk , rst_n , rx_link_in , rx_data , rx_valid , rx_error ) ;
input  clk ;
input  rst_n ;
input  [14:0] rx_link_in ;
output [10:0] rx_data ;
output rx_valid ;
output rx_error ;

wire NS ;
wire next_error ;
wire n2 ;
wire n3 ;
wire n4 ;
wire n5 ;
wire n6 ;
wire n7 ;
wire n8 ;
wire n9 ;
wire n10 ;
wire n11 ;
wire n12 ;
wire n13 ;
wire n14 ;
wire n15 ;
wire n16 ;
wire n17 ;
wire n18 ;
wire n19 ;
wire n20 ;
wire n21 ;
wire n22 ;
wire n23 ;
wire n24 ;
wire n25 ;
wire n26 ;
wire n27 ;
wire n28 ;
wire n29 ;
wire n30 ;
wire n31 ;
wire n32 ;
wire n33 ;
wire n34 ;
wire n35 ;
wire n36 ;
wire n37 ;
wire n38 ;
wire n39 ;
wire n40 ;
wire n41 ;
wire n1 ;
wire [10:0] rx_word_data ;
wire SYNOPSYS_UNCONNECTED_1 ;
wire SYNOPSYS_UNCONNECTED_2 ;
wire SYNOPSYS_UNCONNECTED_3 ;
wire SYNOPSYS_UNCONNECTED_4 ;
wire SYNOPSYS_UNCONNECTED_5 ;
wire SYNOPSYS_UNCONNECTED_6 ;

hamming_syndrome_chk u_syndrome_chk ( .codeword_in ( rx_link_in ) , 
    .data_out ( rx_word_data ) ,
    .syndrome ( { SYNOPSYS_UNCONNECTED_1 , SYNOPSYS_UNCONNECTED_2 , 
        SYNOPSYS_UNCONNECTED_3 , SYNOPSYS_UNCONNECTED_4 } ) ,
    .word_err ( next_error ) ) ;
DFFR_X1 CS_reg ( .D ( NS ) , .CK ( clk ) , .RN ( rst_n ) , .Q ( n1 ) , 
    .QN ( n18 ) ) ;
DFFR_X1 rx_data_reg_10_ ( .D ( n40 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( rx_data[10] ) , .QN ( n19 ) ) ;
DFFR_X1 rx_data_reg_9_ ( .D ( n39 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( rx_data[9] ) , .QN ( n20 ) ) ;
DFFR_X1 rx_data_reg_8_ ( .D ( n38 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( rx_data[8] ) , .QN ( n21 ) ) ;
DFFR_X1 rx_data_reg_7_ ( .D ( n37 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( rx_data[7] ) , .QN ( n22 ) ) ;
DFFR_X1 rx_data_reg_6_ ( .D ( n36 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( rx_data[6] ) , .QN ( n23 ) ) ;
DFFR_X1 rx_data_reg_5_ ( .D ( n35 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( rx_data[5] ) , .QN ( n24 ) ) ;
DFFR_X1 rx_data_reg_4_ ( .D ( n34 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( rx_data[4] ) , .QN ( n25 ) ) ;
DFFR_X1 rx_data_reg_3_ ( .D ( n33 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( rx_data[3] ) , .QN ( n26 ) ) ;
DFFR_X1 rx_data_reg_2_ ( .D ( n32 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( rx_data[2] ) , .QN ( n27 ) ) ;
DFFR_X1 rx_data_reg_1_ ( .D ( n31 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( rx_data[1] ) , .QN ( n28 ) ) ;
DFFR_X1 rx_data_reg_0_ ( .D ( n30 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( rx_data[0] ) , .QN ( n29 ) ) ;
DFFR_X1 rx_valid_reg ( .D ( n41 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( rx_valid ) , .QN ( SYNOPSYS_UNCONNECTED_5 ) ) ;
DFFR_X1 rx_error_reg ( .D ( next_error ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( rx_error ) , .QN ( SYNOPSYS_UNCONNECTED_6 ) ) ;
OAI22_X1 U3 ( .A1 ( n1 ) , .A2 ( n29 ) , .B1 ( n18 ) , .B2 ( n2 ) , 
    .ZN ( n30 ) ) ;
OAI22_X1 U4 ( .A1 ( n1 ) , .A2 ( n28 ) , .B1 ( n18 ) , .B2 ( n3 ) , 
    .ZN ( n31 ) ) ;
OAI22_X1 U5 ( .A1 ( n1 ) , .A2 ( n27 ) , .B1 ( n18 ) , .B2 ( n4 ) , 
    .ZN ( n32 ) ) ;
INV_X1 U6 ( .A ( rx_word_data[2] ) , .ZN ( n4 ) ) ;
OAI22_X1 U7 ( .A1 ( n1 ) , .A2 ( n26 ) , .B1 ( n18 ) , .B2 ( n5 ) , 
    .ZN ( n33 ) ) ;
OAI22_X1 U8 ( .A1 ( n1 ) , .A2 ( n25 ) , .B1 ( n18 ) , .B2 ( n6 ) , 
    .ZN ( n34 ) ) ;
INV_X1 U9 ( .A ( rx_word_data[4] ) , .ZN ( n6 ) ) ;
OAI22_X1 U10 ( .A1 ( n1 ) , .A2 ( n24 ) , .B1 ( n18 ) , .B2 ( n7 ) , 
    .ZN ( n35 ) ) ;
INV_X1 U11 ( .A ( rx_word_data[5] ) , .ZN ( n7 ) ) ;
OAI22_X1 U12 ( .A1 ( n1 ) , .A2 ( n23 ) , .B1 ( n18 ) , .B2 ( n8 ) , 
    .ZN ( n36 ) ) ;
INV_X1 U13 ( .A ( rx_word_data[6] ) , .ZN ( n8 ) ) ;
OAI22_X1 U14 ( .A1 ( n1 ) , .A2 ( n22 ) , .B1 ( n18 ) , .B2 ( n9 ) , 
    .ZN ( n37 ) ) ;
INV_X1 U15 ( .A ( rx_word_data[7] ) , .ZN ( n9 ) ) ;
OAI22_X1 U16 ( .A1 ( n1 ) , .A2 ( n21 ) , .B1 ( n18 ) , .B2 ( n10 ) , 
    .ZN ( n38 ) ) ;
OAI22_X1 U17 ( .A1 ( n1 ) , .A2 ( n20 ) , .B1 ( n18 ) , .B2 ( n11 ) , 
    .ZN ( n39 ) ) ;
OAI22_X1 U18 ( .A1 ( n1 ) , .A2 ( n19 ) , .B1 ( n18 ) , .B2 ( n12 ) , 
    .ZN ( n40 ) ) ;
OAI21_X1 U19 ( .B1 ( next_error ) , .B2 ( n18 ) , .A ( n13 ) , .ZN ( n41 ) ) ;
INV_X1 U20 ( .A ( n13 ) , .ZN ( NS ) ) ;
NAND3_X1 U21 ( .A1 ( n14 ) , .A2 ( n15 ) , .A3 ( n16 ) , .ZN ( n13 ) ) ;
NOR4_X1 U22 ( .A1 ( n17 ) , .A2 ( n12 ) , .A3 ( n11 ) , .A4 ( n10 ) , 
    .ZN ( n16 ) ) ;
INV_X1 U23 ( .A ( rx_word_data[9] ) , .ZN ( n11 ) ) ;
INV_X1 U24 ( .A ( rx_word_data[8] ) , .ZN ( n10 ) ) ;
INV_X1 U25 ( .A ( rx_word_data[10] ) , .ZN ( n12 ) ) ;
NAND3_X1 U26 ( .A1 ( rx_word_data[6] ) , .A2 ( rx_word_data[5] ) , 
    .A3 ( rx_word_data[7] ) , .ZN ( n17 ) ) ;
NOR4_X1 U27 ( .A1 ( n3 ) , .A2 ( n5 ) , .A3 ( n2 ) , .A4 ( next_error ) , 
    .ZN ( n15 ) ) ;
INV_X1 U28 ( .A ( rx_word_data[0] ) , .ZN ( n2 ) ) ;
NOR3_X1 U29 ( .A1 ( rx_word_data[4] ) , .A2 ( n1 ) , .A3 ( rx_word_data[2] ) , 
    .ZN ( n14 ) ) ;
INV_X1 U30 ( .A ( rx_word_data[1] ) , .ZN ( n3 ) ) ;
INV_X1 U32 ( .A ( rx_word_data[3] ) , .ZN ( n5 ) ) ;
endmodule


module hamming_parity_gen_0 ( data_in , parity_out ) ;
input  [10:0] data_in ;
output [3:0] parity_out ;

wire n2 ;
wire n3 ;
wire n4 ;
wire n5 ;
wire n6 ;
wire n7 ;
wire n8 ;
wire n9 ;
wire n10 ;
wire n11 ;
wire n12 ;
wire n13 ;
wire n14 ;
wire n15 ;

XOR2_X1 U4 ( .A ( n2 ) , .B ( n3 ) , .Z ( parity_out[3] ) ) ;
XOR2_X1 U6 ( .A ( data_in[10] ) , .B ( n6 ) , .Z ( n2 ) ) ;
XOR2_X1 U7 ( .A ( n7 ) , .B ( n8 ) , .Z ( parity_out[2] ) ) ;
XOR2_X1 U8 ( .A ( n9 ) , .B ( n10 ) , .Z ( n8 ) ) ;
XOR2_X1 U9 ( .A ( data_in[2] ) , .B ( data_in[10] ) , .Z ( n10 ) ) ;
XOR2_X1 U10 ( .A ( data_in[4] ) , .B ( n11 ) , .Z ( n7 ) ) ;
XOR2_X1 U11 ( .A ( data_in[9] ) , .B ( data_in[7] ) , .Z ( n11 ) ) ;
XOR2_X1 U12 ( .A ( n12 ) , .B ( n13 ) , .Z ( parity_out[1] ) ) ;
XOR2_X1 U13 ( .A ( n5 ) , .B ( n14 ) , .Z ( n13 ) ) ;
XOR2_X1 U14 ( .A ( n14 ) , .B ( n15 ) , .Z ( parity_out[0] ) ) ;
XOR2_X1 U15 ( .A ( n6 ) , .B ( n9 ) , .Z ( n15 ) ) ;
XOR2_X1 U16 ( .A ( data_in[3] ) , .B ( data_in[5] ) , .Z ( n9 ) ) ;
XOR2_X1 U17 ( .A ( data_in[7] ) , .B ( data_in[0] ) , .Z ( n6 ) ) ;
XOR2_X1 U18 ( .A ( n4 ) , .B ( data_in[8] ) , .Z ( n14 ) ) ;
XOR2_X1 U19 ( .A ( data_in[2] ) , .B ( data_in[1] ) , .Z ( n4 ) ) ;
XNOR2_X1 U1 ( .A ( n5 ) , .B ( n4 ) , .ZN ( n3 ) ) ;
XNOR2_X1 U2 ( .A ( data_in[3] ) , .B ( data_in[9] ) , .ZN ( n12 ) ) ;
XNOR2_X1 U3 ( .A ( data_in[4] ) , .B ( data_in[6] ) , .ZN ( n5 ) ) ;
endmodule


module hamming_tx ( clk , rst_n , tx_start , tx_data , tx_busy , tx_link_out ) ;
input  clk ;
input  rst_n ;
input  tx_start ;
input  [10:0] tx_data ;
output tx_busy ;
output [14:0] tx_link_out ;

wire CS_0_ ;
wire NS_1_ ;
wire n1 ;
wire n2 ;
wire n3 ;
wire n4 ;
wire n5 ;
wire n6 ;
wire n7 ;
wire n8 ;
wire n9 ;
wire n10 ;
wire n11 ;
wire n12 ;
wire n13 ;
wire n14 ;
wire n15 ;
wire n16 ;
wire n17 ;
wire n18 ;
wire n19 ;
wire n20 ;
wire n21 ;
wire n22 ;
wire n23 ;
wire n24 ;
wire n25 ;
wire n26 ;
wire n27 ;
wire n28 ;
wire n29 ;
wire n30 ;
wire n31 ;
wire n32 ;
wire n33 ;
wire n34 ;
wire n35 ;
wire n36 ;
wire n37 ;
wire n38 ;
wire n39 ;
wire n40 ;
wire n41 ;
wire n42 ;
wire n43 ;
wire [10:0] enc_data_in ;
wire [3:0] parity_bits ;
wire SYNOPSYS_UNCONNECTED_1 ;
wire SYNOPSYS_UNCONNECTED_2 ;
wire SYNOPSYS_UNCONNECTED_3 ;
wire SYNOPSYS_UNCONNECTED_4 ;
wire SYNOPSYS_UNCONNECTED_5 ;
wire SYNOPSYS_UNCONNECTED_6 ;
wire SYNOPSYS_UNCONNECTED_7 ;
wire SYNOPSYS_UNCONNECTED_8 ;
wire SYNOPSYS_UNCONNECTED_9 ;
wire SYNOPSYS_UNCONNECTED_10 ;
wire SYNOPSYS_UNCONNECTED_11 ;
wire SYNOPSYS_UNCONNECTED_12 ;

hamming_parity_gen_0 u_tx_parity ( .data_in ( enc_data_in ) , 
    .parity_out ( parity_bits ) ) ;
DFFR_X1 CS_reg_0_ ( .D ( n13 ) , .CK ( clk ) , .RN ( rst_n ) , .Q ( CS_0_ ) , 
    .QN ( n14 ) ) ;
DFFR_X1 payload_reg_reg_1_ ( .D ( n31 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( SYNOPSYS_UNCONNECTED_1 ) , .QN ( n10 ) ) ;
DFFR_X1 payload_reg_reg_2_ ( .D ( n32 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( SYNOPSYS_UNCONNECTED_2 ) , .QN ( n9 ) ) ;
DFFR_X1 payload_reg_reg_3_ ( .D ( n33 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( SYNOPSYS_UNCONNECTED_3 ) , .QN ( n8 ) ) ;
DFFR_X1 payload_reg_reg_4_ ( .D ( n34 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( SYNOPSYS_UNCONNECTED_4 ) , .QN ( n7 ) ) ;
DFFR_X1 payload_reg_reg_5_ ( .D ( n35 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( SYNOPSYS_UNCONNECTED_5 ) , .QN ( n6 ) ) ;
DFFR_X1 payload_reg_reg_6_ ( .D ( n36 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( SYNOPSYS_UNCONNECTED_6 ) , .QN ( n5 ) ) ;
DFFR_X1 payload_reg_reg_7_ ( .D ( n37 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( SYNOPSYS_UNCONNECTED_7 ) , .QN ( n4 ) ) ;
DFFR_X1 payload_reg_reg_8_ ( .D ( n38 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( SYNOPSYS_UNCONNECTED_8 ) , .QN ( n3 ) ) ;
DFFR_X1 payload_reg_reg_9_ ( .D ( n39 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( SYNOPSYS_UNCONNECTED_9 ) , .QN ( n2 ) ) ;
DFFR_X1 payload_reg_reg_10_ ( .D ( n40 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( SYNOPSYS_UNCONNECTED_10 ) , .QN ( n1 ) ) ;
DFFR_X1 payload_reg_reg_0_ ( .D ( n41 ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( SYNOPSYS_UNCONNECTED_11 ) , .QN ( n11 ) ) ;
DFFR_X1 CS_reg_1_ ( .D ( NS_1_ ) , .CK ( clk ) , .RN ( rst_n ) , 
    .Q ( tx_busy ) , .QN ( SYNOPSYS_UNCONNECTED_12 ) ) ;
INV_X1 U3 ( .A ( n29 ) , .ZN ( n12 ) ) ;
NAND2_X1 U4 ( .A1 ( n43 ) , .A2 ( n26 ) , .ZN ( n28 ) ) ;
AND2_X1 U5 ( .A1 ( parity_bits[1] ) , .A2 ( n28 ) , .ZN ( tx_link_out[1] ) ) ;
AND2_X1 U6 ( .A1 ( parity_bits[3] ) , .A2 ( n28 ) , .ZN ( tx_link_out[3] ) ) ;
AND2_X1 U7 ( .A1 ( parity_bits[0] ) , .A2 ( n28 ) , .ZN ( tx_link_out[0] ) ) ;
INV_X1 U8 ( .A ( n27 ) , .ZN ( n13 ) ) ;
NAND2_X1 U9 ( .A1 ( n42 ) , .A2 ( n29 ) , .ZN ( NS_1_ ) ) ;
AND2_X1 U10 ( .A1 ( parity_bits[2] ) , .A2 ( n28 ) , .ZN ( tx_link_out[2] ) ) ;
NAND2_X1 U11 ( .A1 ( tx_busy ) , .A2 ( CS_0_ ) , .ZN ( n26 ) ) ;
NAND2_X1 U12 ( .A1 ( n3 ) , .A2 ( n43 ) , .ZN ( enc_data_in[8] ) ) ;
NAND2_X1 U13 ( .A1 ( n6 ) , .A2 ( n43 ) , .ZN ( enc_data_in[5] ) ) ;
NAND2_X1 U14 ( .A1 ( n10 ) , .A2 ( n27 ) , .ZN ( enc_data_in[1] ) ) ;
NAND2_X1 U15 ( .A1 ( n11 ) , .A2 ( n42 ) , .ZN ( enc_data_in[0] ) ) ;
NAND2_X1 U16 ( .A1 ( tx_busy ) , .A2 ( n14 ) , .ZN ( n27 ) ) ;
NAND2_X1 U17 ( .A1 ( tx_busy ) , .A2 ( n14 ) , .ZN ( n43 ) ) ;
NAND2_X1 U18 ( .A1 ( tx_busy ) , .A2 ( n14 ) , .ZN ( n42 ) ) ;
NAND2_X1 U19 ( .A1 ( tx_start ) , .A2 ( n30 ) , .ZN ( n29 ) ) ;
OAI21_X1 U20 ( .B1 ( tx_busy ) , .B2 ( CS_0_ ) , .A ( n26 ) , .ZN ( n30 ) ) ;
NAND2_X1 U21 ( .A1 ( n5 ) , .A2 ( n27 ) , .ZN ( enc_data_in[6] ) ) ;
NOR2_X1 U22 ( .A1 ( n13 ) , .A2 ( n7 ) , .ZN ( enc_data_in[4] ) ) ;
OAI22_X1 U23 ( .A1 ( n29 ) , .A2 ( n25 ) , .B1 ( n12 ) , .B2 ( n11 ) , 
    .ZN ( n41 ) ) ;
INV_X1 U24 ( .A ( tx_data[0] ) , .ZN ( n25 ) ) ;
OAI22_X1 U25 ( .A1 ( n29 ) , .A2 ( n15 ) , .B1 ( n12 ) , .B2 ( n1 ) , 
    .ZN ( n40 ) ) ;
INV_X1 U26 ( .A ( tx_data[10] ) , .ZN ( n15 ) ) ;
OAI22_X1 U27 ( .A1 ( n29 ) , .A2 ( n16 ) , .B1 ( n12 ) , .B2 ( n2 ) , 
    .ZN ( n39 ) ) ;
INV_X1 U28 ( .A ( tx_data[9] ) , .ZN ( n16 ) ) ;
OAI22_X1 U29 ( .A1 ( n29 ) , .A2 ( n17 ) , .B1 ( n12 ) , .B2 ( n3 ) , 
    .ZN ( n38 ) ) ;
INV_X1 U30 ( .A ( tx_data[8] ) , .ZN ( n17 ) ) ;
OAI22_X1 U31 ( .A1 ( n29 ) , .A2 ( n18 ) , .B1 ( n12 ) , .B2 ( n4 ) , 
    .ZN ( n37 ) ) ;
INV_X1 U32 ( .A ( tx_data[7] ) , .ZN ( n18 ) ) ;
OAI22_X1 U33 ( .A1 ( n29 ) , .A2 ( n19 ) , .B1 ( n12 ) , .B2 ( n5 ) , 
    .ZN ( n36 ) ) ;
INV_X1 U34 ( .A ( tx_data[6] ) , .ZN ( n19 ) ) ;
OAI22_X1 U35 ( .A1 ( n29 ) , .A2 ( n20 ) , .B1 ( n12 ) , .B2 ( n6 ) , 
    .ZN ( n35 ) ) ;
INV_X1 U36 ( .A ( tx_data[5] ) , .ZN ( n20 ) ) ;
OAI22_X1 U37 ( .A1 ( n29 ) , .A2 ( n21 ) , .B1 ( n12 ) , .B2 ( n7 ) , 
    .ZN ( n34 ) ) ;
INV_X1 U38 ( .A ( tx_data[4] ) , .ZN ( n21 ) ) ;
OAI22_X1 U39 ( .A1 ( n29 ) , .A2 ( n22 ) , .B1 ( n12 ) , .B2 ( n8 ) , 
    .ZN ( n33 ) ) ;
INV_X1 U40 ( .A ( tx_data[3] ) , .ZN ( n22 ) ) ;
OAI22_X1 U41 ( .A1 ( n29 ) , .A2 ( n23 ) , .B1 ( n12 ) , .B2 ( n9 ) , 
    .ZN ( n32 ) ) ;
INV_X1 U42 ( .A ( tx_data[2] ) , .ZN ( n23 ) ) ;
OAI22_X1 U43 ( .A1 ( n29 ) , .A2 ( n24 ) , .B1 ( n12 ) , .B2 ( n10 ) , 
    .ZN ( n31 ) ) ;
INV_X1 U44 ( .A ( tx_data[1] ) , .ZN ( n24 ) ) ;
OAI21_X1 U45 ( .B1 ( n26 ) , .B2 ( n11 ) , .A ( n27 ) , 
    .ZN ( tx_link_out[4] ) ) ;
OAI21_X1 U46 ( .B1 ( n26 ) , .B2 ( n10 ) , .A ( n42 ) , 
    .ZN ( tx_link_out[5] ) ) ;
OAI21_X1 U47 ( .B1 ( n26 ) , .B2 ( n8 ) , .A ( n43 ) , 
    .ZN ( tx_link_out[7] ) ) ;
OAI21_X1 U48 ( .B1 ( n26 ) , .B2 ( n6 ) , .A ( n27 ) , 
    .ZN ( tx_link_out[9] ) ) ;
OAI21_X1 U49 ( .B1 ( n26 ) , .B2 ( n5 ) , .A ( n42 ) , 
    .ZN ( tx_link_out[10] ) ) ;
OAI21_X1 U50 ( .B1 ( n26 ) , .B2 ( n4 ) , .A ( n43 ) , 
    .ZN ( tx_link_out[11] ) ) ;
OAI21_X1 U51 ( .B1 ( n26 ) , .B2 ( n3 ) , .A ( n27 ) , 
    .ZN ( tx_link_out[12] ) ) ;
OAI21_X1 U52 ( .B1 ( n26 ) , .B2 ( n2 ) , .A ( n42 ) , 
    .ZN ( tx_link_out[13] ) ) ;
OAI21_X1 U53 ( .B1 ( n26 ) , .B2 ( n1 ) , .A ( n43 ) , 
    .ZN ( tx_link_out[14] ) ) ;
NOR2_X1 U54 ( .A1 ( n13 ) , .A2 ( n9 ) , .ZN ( enc_data_in[2] ) ) ;
NOR2_X1 U55 ( .A1 ( n26 ) , .A2 ( n9 ) , .ZN ( tx_link_out[6] ) ) ;
NOR2_X1 U56 ( .A1 ( n26 ) , .A2 ( n7 ) , .ZN ( tx_link_out[8] ) ) ;
NAND2_X1 U57 ( .A1 ( n2 ) , .A2 ( n27 ) , .ZN ( enc_data_in[9] ) ) ;
NAND2_X1 U58 ( .A1 ( n8 ) , .A2 ( n42 ) , .ZN ( enc_data_in[3] ) ) ;
NAND2_X1 U59 ( .A1 ( n4 ) , .A2 ( n42 ) , .ZN ( enc_data_in[7] ) ) ;
NAND2_X1 U60 ( .A1 ( n1 ) , .A2 ( n43 ) , .ZN ( enc_data_in[10] ) ) ;
endmodule


module hamming_transceiver ( clk , rst_n , tx_start , tx_data , tx_busy , 
    tx_link_out , rx_link_in , rx_data , rx_valid , rx_error ) ;
input  clk ;
input  rst_n ;
input  tx_start ;
input  [10:0] tx_data ;
output tx_busy ;
output [14:0] tx_link_out ;
input  [14:0] rx_link_in ;
output [10:0] rx_data ;
output rx_valid ;
output rx_error ;

hamming_tx u_tx ( .clk ( clk ) , .rst_n ( rst_n ) , .tx_start ( tx_start ) , 
    .tx_data ( tx_data ) , .tx_busy ( tx_busy ) , 
    .tx_link_out ( tx_link_out ) ) ;
hamming_rx u_rx ( .clk ( clk ) , .rst_n ( rst_n ) , 
    .rx_link_in ( rx_link_in ) , .rx_data ( rx_data ) , 
    .rx_valid ( rx_valid ) , .rx_error ( rx_error ) ) ;
endmodule


