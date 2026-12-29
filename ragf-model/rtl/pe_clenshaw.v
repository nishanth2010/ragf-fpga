// One stage: beta = x + 2*rho*P*b1 - rho^2*b2, rho = 3/4, weights 2^-(|dx|>>3). No multipliers.
// b* carry F fractional bits. The west flux is the registered east flux of the previous pixel.
module pe_clenshaw #(parameter B=12, F=0, S=3)(
  input clk, input sol,                       // sol = first pixel of a line (no west edge)
  input signed [7:0] xc,xe,xs,xn, input signed [B-1:0] bc,be,bs,bn,b2,
  output reg signed [B-1:0] q);
  function signed [B+3:0] flux(input signed [7:0] a,b, input signed [B-1:0] u,v);
    reg signed [8:0] d; reg [8:0] m; reg signed [B:0] g; begin
      d=a-b; m=d[8]?-d:d; g=u-v;
      flux=|m[8:S+3] ? 0 : ($signed({g,3'b0})>>>m[S+2:S]); end   // 3 guard bits
  endfunction
  reg signed [B+3:0] fe,fs,fn,fw; reg signed [B-1:0] c1,p1,c2,p2; reg signed [7:0] x1,x2;
  reg signed [B+5:0] lap; reg sol1;
  wire signed [B+9:0] cw=c2, pw=p2, lw=lap, xw=x2;   // 192c - 72p - 6lap + 128x as shift-adds
  wire signed [B+9:0] t = (cw<<<7)+(cw<<<6) - (pw<<<6)-(pw<<<3) - (lw<<<2)-(lw<<<1) + (xw<<<(F+7)) + 64;
  wire signed [B+2:0] r = t>>>7;
  localparam signed [B+2:0] MX=(1<<<(B-1))-1, MN=-(1<<<(B-1));
  always @(posedge clk) begin
    fe<=flux(xc,xe,bc,be); fs<=flux(xc,xs,bc,bs); fn<=flux(xc,xn,bc,bn); fw<=fe;
    c1<=bc; p1<=b2; x1<=xc; sol1<=sol;
    lap<=fe+fs+fn-(sol1?0:fw); c2<=c1; p2<=p1; x2<=x1;
    q<= r>MX?MX : r<MN?MN : r[B-1:0];
  end
endmodule
