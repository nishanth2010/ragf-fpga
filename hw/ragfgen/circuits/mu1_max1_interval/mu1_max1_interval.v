// Written by ragfgen.  Do not edit: the guarantee belongs to exactly these numbers.
// Filter: rho = 1/2, mu = 1, 13 stages, 1920x1080, input 0..255, one pixel per clock.
// Guarantee: every pixel of every image is within 0.97884 (allowed 1.0) of the exact least-squares filter,
// for every image and every weight pattern, after clipping to the input range.  Parts:
//   finite order       0.32405
//   states             0.42557
//   last line          0.04134
//   scale              0.06289
//   output rounding    0.12500
// No state can exceed 2080.9; words of 16 bits hold 32767.
// e_east, e_south: weight 2^-e to the right and lower neighbour, 8..15 = no link.  Borders are cut inside.
// first = 1 with the first pixel; pixels follow in raster order on clocks with en = 1.  Latency 25053 enabled clocks.
module mu1_max1_interval(input clk, input en, input first, input [7:0] x, input [3:0] e_east, input [3:0] e_south,
  output first_o, output signed [10:0] y);
  // y has 2 fraction bits
  wire signed [7:0] xc = $signed({1'b0, x}) - 128;
  wire signed [9:0] yc;
  rg_pass #(.W(1920), .H(1080), .K(13), .BX(8), .B(16), .F(2), .G(0), .FO(2), .M(1), .S(1), .Q(2), .AL(0), .BE(0), .WA(19), .WL(20), .WN(19), .WV(19), .WC(29), .C(683), .T(11), .CS(2), .T0(0), .EXACT(1), .LO(-512), .HI(508), .ILV(1), .R(1920), .PT(0)) u(.clk(clk), .en(en), .first(first), .x(xc), .ee(e_east), .es(e_south), .first_o(first_o), .y(yc));
  assign y = yc + 512;
endmodule
