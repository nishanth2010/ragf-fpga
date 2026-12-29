// Written by ragfgen.  Do not edit: the guarantee belongs to exactly these numbers.
// Filter: rho = 3/4, mu = 6, 17 stages, 1920x1080, input 0..255, one pixel per clock.
// Guarantee: the RMS error of every image is within 0.99999 (allowed 1.0) of the exact least-squares filter,
// for every image and every weight pattern, after clipping to the input range.  Parts:
//   finite order       0.93885
//   states             0.04609
//   last line          0.00330
//   scale              0.00394
//   output rounding    0.00781
// No state can exceed 64795.5; words of 28 bits hold 134217727.
// e_east, e_south: weight 2^-e to the right and lower neighbour, 8..15 = no link.  Borders are cut inside.
// first = 1 with the first pixel; pixels follow in raster order on clocks with en = 1.  Latency 32761 enabled clocks.
module mu6_rms1_interval(input clk, input en, input first, input [7:0] x, input [3:0] e_east, input [3:0] e_south,
  output first_o, output signed [14:0] y);
  // y has 6 fraction bits
  wire signed [7:0] xc = $signed({1'b0, x}) - 128;
  wire signed [13:0] yc;
  rg_pass #(.W(1920), .H(1080), .K(17), .BX(8), .B(28), .F(4), .G(1), .FO(6), .M(3), .S(2), .Q(4), .AL(0), .BE(0), .WA(32), .WL(33), .WN(33), .WV(33), .WC(46), .C(4681), .T(15), .CS(4), .T0(0), .EXACT(1), .LO(-8192), .HI(8128), .ILV(1), .R(1920), .PT(0)) u(.clk(clk), .en(en), .first(first), .x(xc), .ee(e_east), .es(e_south), .first_o(first_o), .y(yc));
  assign y = yc + 8192;
endmodule
