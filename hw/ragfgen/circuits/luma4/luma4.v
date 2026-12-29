// Written by ragfgen.  Do not edit: the guarantee belongs to exactly these numbers.
// Filter: rho = 3/4, mu = 6, 4 stages, 1920x1080, input 0..255, one pixel per clock.
// Guarantee: the RMS error of every image is within 0.77302 (allowed 0.86) of the exact 4-stage filter,
// for every image and every weight pattern, after clipping to the input range.  Parts:
//   finite order       0.00000
//   states             0.21535
//   last line          0.02637
//   scale              0.03131
//   output rounding    0.50000
// No state can exceed 2899.8; words of 13 bits hold 4095.
// e_east, e_south: weight 2^-e to the right and lower neighbour, 8..15 = no link.  Borders are cut inside.
// first = 1 with the first pixel; pixels follow in raster order on clocks with en = 1.  Latency 7710 enabled clocks.
module luma4(input clk, input en, input first, input [7:0] x, input [3:0] e_east, input [3:0] e_south,
  output first_o, output signed [8:0] y);
  // y has 0 fraction bits
  wire signed [7:0] xc = $signed({1'b0, x}) - 128;
  wire signed [7:0] yc;
  rg_pass #(.W(1920), .H(1080), .K(4), .BX(8), .B(13), .F(1), .G(1), .FO(0), .M(3), .S(2), .Q(4), .AL(0), .BE(0), .WA(17), .WL(18), .WN(18), .WV(17), .WC(27), .C(585), .T(12), .CS(4), .T0(0), .EXACT(1), .LO(-128), .HI(127)) u(.clk(clk), .en(en), .first(first), .x(xc), .ee(e_east), .es(e_south), .first_o(first_o), .y(yc));
  assign y = yc + 128;
endmodule
