// Multiplier-free Clenshaw stage for rho = 1/2 (R=1), 3/4 (R=2), 7/8 (R=3), 15/16 (R=4); rho = 1 - 2^-R.
// beta = x + 2*rho*P*b1 - rho^2*b2. State has B bits, F fractional bits. EXT=1 takes exponents from ports (fine engine).
module pe_stage #(parameter B=12, F=0, S=3, R=2, EXT=0)(
  input clk, input sol, input signed [7:0] xc,xe,xs,xn, input [3:0] ee,es,en,
  input signed [B-1:0] bc,be,bs,bn,b2, output reg signed [B-1:0] q, output reg ovf);
  function [3:0] ex(input signed [7:0] a,b); reg signed [8:0] d; reg [8:0] m; begin
    d=a-b; m=d[8]?-d:d; ex=|m[8:S+3] ? 4'd8 : {1'b0,m[S+2:S]}; end endfunction
  function signed [B+3:0] fl(input [3:0] e, input signed [B-1:0] u,v); reg signed [B:0] g; begin
    g=u-v; fl=e[3] ? 0 : ($signed({g,3'b0})>>>e[2:0]); end endfunction
  wire [3:0] ce=EXT?ee:ex(xc,xe), cs=EXT?es:ex(xc,xs), cn=EXT?en:ex(xc,xn);
  reg signed [B+3:0] fe,fs,fn,fw; reg signed [B-1:0] c1,p1; reg signed [7:0] x1,x2; reg sol1;
  reg signed [B+5:0] lap; reg signed [B-1:0] c2,p2;
  localparam W=B+2*R+8, D=2*R+4;                         // common scale 2^D
  reg signed [W-1:0] t; wire signed [W-1:0] cw=c2,pw=p2,lw=lap,xw=x2;
  // 2 rho c - rho/2 lap/8 - rho^2 p, rho = 1-2^-R ; rho^2 = 1 - 2^(1-R) + 2^(-2R)
  wire signed [W-1:0] tc=(cw<<<(D+1))-(cw<<<(D+1-R));
  wire signed [W-1:0] tl=(lw<<<(D-4))-(lw<<<(D-4-R));
  wire signed [W-1:0] tp=(pw<<<D)-(pw<<<(D+1-R))+(pw<<<(D-2*R));
  reg signed [W-1:0] a,b;
  wire signed [W-1:0] r=(a-b)>>>D;
  localparam signed [W-1:0] MX=(1<<<(B-1))-1, MN=-(1<<<(B-1));
  always @(posedge clk) begin
    fe<=fl(ce,bc,be); fs<=fl(cs,bc,bs); fn<=fl(cn,bc,bn); fw<=fe; c1<=bc; p1<=b2; x1<=xc; sol1<=sol;
    lap<=fe+fs+fn-(sol1?0:fw); c2<=c1; p2<=p1; x2<=x1;
    a<=tc-tl+(xw<<<(F+D)); b<=tp-(1<<<(D-1));
    ovf<=(r>MX)||(r<MN); q<= r>MX?MX : r<MN?MN : r[B-1:0];
  end
endmodule
