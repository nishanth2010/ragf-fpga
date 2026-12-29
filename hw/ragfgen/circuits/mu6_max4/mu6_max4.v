// Written by ragfgen.  Do not edit: the guarantee belongs to exactly these numbers.
// Filter: rho = 3/4, mu = 6, 27 stages, 1920x1080, input 0..255, one pixel per clock.
// Guarantee: every pixel of every image is within 3.99708 (allowed 4.0) of the exact least-squares filter,
// for every image and every weight pattern, after clipping to the input range.  Parts:
//   finite order       2.88050
//   states             1.06812
//   last line          0.01318
//   scale              0.00403
//   output rounding    0.03125
// No state can exceed 16232.3; words of 15 bits hold 16383.
// e_east, e_south: weight 2^-e to the right and lower neighbour, 8..15 = no link.  Borders are cut inside.
// first = 1 with the first pixel; pixels follow in raster order on clocks with en = 1.  Latency 52031 enabled clocks.
module mu6_max4(input clk, input en, input first, input [7:0] x, input [3:0] e_east, input [3:0] e_south,
  output first_o, output signed [12:0] y);
  // y has 4 fraction bits
  wire signed [7:0] xc = $signed({1'b0, x}) - 128;
  wire signed [11:0] yc;
  rg_pass #(.W(1920), .H(1080), .K(27), .BX(8), .B(15), .F(2), .G(1), .FO(4), .M(3), .S(2), .Q(4), .AL(0), .BE(0), .WA(19), .WL(20), .WN(20), .WV(18), .WC(31), .C(4681), .T(15), .CS(4), .T0(0), .EXACT(1), .LO(-2048), .HI(2032), .ILV(1), .R(1920), .PT(0)) u(.clk(clk), .en(en), .first(first), .x(xc), .ee(e_east), .es(e_south), .first_o(first_o), .y(yc));
  assign y = yc + 2048;
endmodule
