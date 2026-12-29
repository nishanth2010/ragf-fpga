// Written by ragfgen.  Do not edit: the guarantee belongs to exactly these numbers.
// Filter: rho = 3/4, mu = 6, 33 stages, 1920x1080, input 0..255, one pixel per clock.
// Guarantee: every pixel of every image is within 0.97813 (allowed 1.0) of the exact least-squares filter,
// for every image and every weight pattern, after clipping to the input range.  Parts:
//   finite order       0.61294
//   states             0.26792
//   last line          0.00330
//   scale              0.03147
//   output rounding    0.06250
// No state can exceed 64795.5; words of 17 bits hold 65535.
// e_east, e_south: weight 2^-e to the right and lower neighbour, 8..15 = no link.  Borders are cut inside.
// first = 1 with the first pixel; pixels follow in raster order on clocks with en = 1.  Latency 63593 enabled clocks.
module mu6_max1(input clk, input en, input first, input [7:0] x, input [3:0] e_east, input [3:0] e_south,
  output first_o, output signed [11:0] y);
  // y has 3 fraction bits
  wire signed [7:0] xc = $signed({1'b0, x}) - 128;
  wire signed [10:0] yc;
  rg_pass #(.W(1920), .H(1080), .K(33), .BX(8), .B(17), .F(4), .G(1), .FO(3), .M(3), .S(2), .Q(4), .AL(0), .BE(0), .WA(21), .WL(22), .WN(22), .WV(20), .WC(30), .C(585), .T(12), .CS(4), .T0(0), .EXACT(1), .LO(-1024), .HI(1016), .ILV(1), .R(1920), .PT(0)) u(.clk(clk), .en(en), .first(first), .x(xc), .ee(e_east), .es(e_south), .first_o(first_o), .y(yc));
  assign y = yc + 1024;
endmodule
