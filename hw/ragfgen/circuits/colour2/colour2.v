// Written by ragfgen.  Do not edit: the guarantee belongs to exactly these numbers.
// Filter: rho = 1/2, mu = 1, 2 stages, 1920x1080, input -255..255, one pixel per clock.
// Guarantee: the RMS error of every image is within 0.35266 (allowed 0.38) of the exact 2-stage filter,
// for every image and every weight pattern, after clipping to the input range.  Parts:
//   finite order       0.00000
//   states             0.12435
//   last line          0.04102
//   scale              0.06230
//   output rounding    0.12500
// No state can exceed 1530.7; words of 12 bits hold 2047.
// e_east, e_south: weight 2^-e to the right and lower neighbour, 8..15 = no link.  Borders are cut inside.
// first = 1 with the first pixel; pixels follow in raster order on clocks with en = 1.  Latency 3856 enabled clocks.
module colour2(input clk, input en, input first, input signed [8:0] x, input [3:0] e_east, input [3:0] e_south,
  output first_o, output signed [11:0] y);
  // y has 2 fraction bits
  wire signed [8:0] xc = x;
  wire signed [10:0] yc;
  rg_pass #(.W(1920), .H(1080), .K(2), .BX(9), .B(12), .F(1), .G(1), .FO(2), .M(1), .S(1), .Q(3), .AL(0), .BE(1), .WA(16), .WL(17), .WN(16), .WV(16), .WC(27), .C(1365), .T(12), .CS(2), .T0(0), .EXACT(1), .LO(-1020), .HI(1020)) u(.clk(clk), .en(en), .first(first), .x(xc), .ee(e_east), .es(e_south), .first_o(first_o), .y(yc));
  assign y = yc;
endmodule
