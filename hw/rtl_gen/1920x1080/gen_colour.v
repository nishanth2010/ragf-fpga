// Written by ragfgen.  Do not edit: the guarantee belongs to exactly these numbers.
// Filter: rho = 1/2, mu = 1, 2 stages, 480x270, input -255..255, one pixel per clock.
// Guarantee: the RMS error of every image is within 0.36587 (allowed 0.38) of the exact 2-stage filter,
// for every image and every weight pattern.  Parts:
//   finite order       0.00000
//   states             0.18620
//   last line          0.05078
//   scale              0.00389
//   output rounding    0.12500
// 2 interleaved channels with the same weights, then 30 empty tokens after each line.
// No state can exceed 765.6; words of 11 bits hold 1023.
// e_east, e_south: weight 2^-e to the right and lower neighbour, 8..15 = no link.  Borders are cut inside.
// first = 1 with the first pixel; pixels follow in raster order on clocks with en = 1.  Latency 1996 enabled clocks.
module gen_colour(input clk, input en, input first, input signed [8:0] x, input [3:0] e_east, input [3:0] e_south,
  output first_o, output signed [11:0] y);
  // y has 2 fraction bits
  wire signed [8:0] xc = x;
  wire signed [10:0] yc;
  rg_pass #(.W(990), .H(270), .K(2), .BX(9), .B(11), .F(0), .G(3), .FO(2), .M(1), .S(1), .Q(5), .AL(0), .BE(3), .WA(17), .WL(18), .WN(17), .WV(17), .WC(32), .C(21845), .T(16), .CS(2), .T0(0), .EXACT(1), .LO(-1024), .HI(1023), .ILV(2), .R(960), .PT(2)) u(.clk(clk), .en(en), .first(first), .x(xc), .ee(e_east), .es(e_south), .first_o(first_o), .y(yc));
  assign y = yc;
endmodule
