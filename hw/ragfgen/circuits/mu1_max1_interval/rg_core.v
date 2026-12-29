// Core of the circuits written by ragfgen.  Every width and constant is a parameter chosen, with proof, by the tool.
// Fixed delay of N >= 2 enabled clocks in block RAM.
module rg_line #(parameter N=600, DW=8)(input clk, en, input [DW-1:0] d, output reg [DW-1:0] q);
  (* ram_style="block" *) reg [DW-1:0] m[0:N-2]; reg [$clog2(N)-1:0] a=0;
  always @(posedge clk) if(en) begin q<=m[a]; m[a]<=d; a<=(a==N-2)?0:a+1'b1; end
endmodule
module rg_srl #(parameter N=3, DW=8)(input clk, en, input [DW-1:0] d, output [DW-1:0] q);
  (* shreg_extract="yes" *) reg [DW-1:0] s[0:N-1]; integer i;
  always @(posedge clk) if(en) begin s[0]<=d; for(i=1;i<N;i=i+1) s[i]<=s[i-1]; end
  assign q=s[N-1];
endmodule
// One recurrence stage: n = x + 2 rho P b1 - rho^2 b2, all sums exact, rounded once.  rho = M/2^S.
// The line buffer holds x, both exponents, one partial sum (M*b2 and the flux from the row above) and b1.
// ILV channels may be interleaved (same weights for all).  FIRST: b1 = CS*x (exact start value), b2 = 0.  LAST: b2 counts twice, v = 2^Q times the unrounded sum.  Latency W+7.
(* use_dsp="no" *) module rg_stage #(parameter W=600,BX=8,B=12,F=0,G=3,M=3,S=2,Q=6,AL=0,BE=2,WA=17,WL=19,WN=21,CS=4,FIRST=0,LAST=0,ILV=1)
 (input clk,en, input signed [BX-1:0] x, input [3:0] ee,es, input signed [B-1:0] b1,b2,
  output signed [BX-1:0] xo, output [3:0] eeo,eso, output reg signed [B-1:0] n, output signed [B-1:0] b1o, output signed [WN-1:0] v);
  localparam WG=B+1+G, DW=BX+8+WA+(FIRST?0:B);
  localparam signed [15:0] MS=M; localparam signed [31:0] MB=(2*M)<<(Q-S);
  function signed [B-1:0] st(input signed [BX-1:0] a); reg signed [B+31:0] t; begin t=a; t=(t*CS)<<<F; st=t[B-1:0]; end endfunction
  function signed [WG-1:0] fl(input [3:0] e, input signed [B:0] g); reg signed [WG-1:0] t; begin t=g; t=t<<<G; t=t>>>e[2:0]; fl=e[3]?t:{WG{1'b0}}; end endfunction
  wire signed [B-1:0] s1=FIRST?st(x):b1; wire signed [B-1:0] s2=FIRST?{B{1'b0}}:b2;
  // south link of the pixel above, seen when its lower neighbour arrives
  reg signed [B:0] gE,gS; reg [3:0] e1,e2; reg signed [WG-1:0] fe,fs; wire signed [WG-1:0] fw; reg signed [WA-1:0] acc;
  wire signed [B-1:0] s2d; rg_srl #(2,B) d2(clk,en,s2,s2d); wire signed [WA-1:0] s2w=s2d, fsw=fs;
  wire [BX+7:0] h; rg_srl #(3,BX+8) d3(clk,en,{x,ee,es},h);
  wire [DW-1:0] li,lo; wire signed [BX-1:0] xE; wire [3:0] eeE,esE; wire signed [WA-1:0] acE; wire signed [B-1:0] bE;
  generate if(FIRST) begin: g1 assign li={h,acc}; assign {xE,eeE,esE,acE}=lo; assign bE=st(xE); end
  else begin: g0 wire [B-1:0] hb; rg_srl #(3,B) d4(clk,en,b1,hb); assign li={h,acc,hb}; assign {xE,eeE,esE,acE,bE}=lo; end endgenerate
  rg_line #(W-ILV-3,DW) lb(clk,en,li,lo);
  wire signed [BX-1:0] xC; wire [3:0] eC,sC; wire signed [WA-1:0] acC; wire signed [B-1:0] bC;
  rg_srl #(ILV,BX+8+WA+B) dc(clk,en,{xE,eeE,esE,acE,bE},{xC,eC,sC,acC,bC});
  rg_srl #(ILV,WG) dw(clk,en,fe,fw);
  reg signed [WG+1:0] lap; wire signed [WA-1:0] ac3; rg_srl #(3,WA) da(clk,en,acC,ac3); reg signed [WL-1:0] L;
  wire signed [WL-1:0] lapw=lap, ac3w=ac3;
  wire signed [BX-1:0] x4; wire signed [B-1:0] b4; rg_srl #(4,BX+B) dx(clk,en,{xC,bC},{x4,b4});
  reg signed [WN-1:0] p,q,r; wire signed [WN-1:0] xw=x4,bw=b4,Lw=L; wire signed [WN-1:0] rs=r>>>Q; assign v=r;
  always @(posedge clk) if(en) begin
    gS<=bC-s1; e2<=sC; gE<=bC-bE; e1<=eC; fs<=fl(e2,gS); fe<=fl(e1,gE);
    acc<=((s2w*MS)<<<(BE+LAST))-(fsw<<<AL);
    lap<=fe-fw+fs; L<=(lapw<<<AL)+ac3w;
    p<=(xw<<<(F+Q))+bw*MB+(LAST?{WN{1'b0}}:({{(WN-1){1'b0}},1'b1}<<(Q-1))); q<=Lw*MS; r<=p-q;
    n<=rs[B-1:0]; end
  rg_srl #(7,BX+8+B) dox(clk,en,{xC,eC,sC,bC},{xo,eeo,eso,b1o});
`ifdef RG_CHECK
  reg seen=0; always @(posedge clk) if(en&&!LAST&&(^r!==1'bx)&&(rs!={{(WN-B){rs[B-1]}},rs[B-1:0]})&&!seen) begin seen<=1; $display("OVERFLOW %m"); end
`endif
endmodule
// K stages, output scale C/2^T, rounding to FO fraction bits and clipping to the input range.
(* use_dsp="no" *) module rg_pass #(parameter W=600,H=400,K=4,BX=8,B=12,F=0,G=3,FO=0,M=3,S=2,Q=6,AL=0,BE=2,WA=17,WL=19,WN=21,WV=20,WC=30,C=585,T=12,CS=4,T0=0,EXACT=1,LO=-128,HI=127,ILV=1,R=W,PT=0)
 (input clk,en,first, input signed [BX-1:0] x, input [3:0] ee,es, output reg first_o=0, output reg signed [BX+FO-1:0] y);
  // cut the links that leave the image, and all links between images.  Only the first R of the W tokens of a line belong to the image.
  localparam CB=$clog2(W+1), RB=$clog2(H+1); reg [CB-1:0] c={CB{1'b0}}; reg [RB-1:0] rw={RB{1'b0}}; reg on=0;
  wire [CB-1:0] cn=first?{CB{1'b0}}:c; wire [RB-1:0] rn=first?{RB{1'b0}}:rw; wire in=first|on, lc=(cn==W-1), lr=(rn==H-1), ne=(cn<R-ILV), ns=(cn<R);
  always @(posedge clk) if(en) begin c<=lc?{CB{1'b0}}:cn+1'b1; if(in&&lc) rw<=rn+1'b1; else rw<=rn; on<=in&!(lc&lr); end
  // inside, bit 3 = 1 means linked, so memories that start at zero hold no links
  wire [3:0] eci=(in&ne&!ee[3])?{1'b1,ee[2:0]}:4'd0, esi=(in&ns&!lr&!es[3])?{1'b1,es[2:0]}:4'd0;
  wire signed [BX-1:0] X[0:K]; wire [3:0] E[0:K],Z[0:K]; wire signed [B-1:0] N[0:K],D[0:K]; wire signed [WN-1:0] V[0:K];
  assign D[0]={B{1'b0}};
  generate if(EXACT) begin: gx assign X[0]=x; assign E[0]=eci; assign Z[0]=esi; assign N[0]={B{1'b0}}; end
  else begin: gm reg signed [BX+T0+F+3:0] a; reg signed [BX-1:0] x1,x2; reg [7:0] z1,z2; reg signed [B-1:0] b;
    localparam signed [T0+F+3:0] CSF=CS<<F; wire signed [BX+T0+F+3:0] ar=a>>>T0;
    always @(posedge clk) if(en) begin a<=x*CSF+(1<<(T0-1)); b<=ar[B-1:0]; x1<=x; x2<=x1; z1<={eci,esi}; z2<=z1; end
    assign X[0]=x2; assign {E[0],Z[0]}=z2; assign N[0]=b; end endgenerate
  genvar i; generate for(i=0;i<K;i=i+1) begin: st
    rg_stage #(.W(W),.BX(BX),.B(B),.F(F),.G(G),.M(M),.S(S),.Q(Q),.AL(AL),.BE(BE),.WA(WA),.WL(WL),.WN(WN),.CS(CS),.FIRST(i==0&&EXACT),.LAST(i==K-1),.ILV(ILV))
      u(clk,en,X[i],E[i],Z[i],N[i],D[i],X[i+1],E[i+1],Z[i+1],N[i+1],D[i+1],V[i+1]);
  end endgenerate
  localparam SH=T+Q+F-FO-PT;   // the PT lowest bits of the last sum are dropped before the constant multiplier
  localparam signed [WC-1:0] CC=C, HA={{(WC-1){1'b0}},1'b1}<<(SH-1), L0=LO, H0=HI;
  wire signed [WV-1:0] vq=V[K][WV-1:0], vk=vq>>>PT; wire signed [WC-1:0] vw=vk; reg signed [WC-1:0] a1,a2; wire signed [WC-1:0] o=a2>>>SH;
  always @(posedge clk) if(en) begin a1<=vw*CC; a2<=a1+HA; y<=o<L0?LO:o>H0?HI:o[BX+FO-1:0]; end
  // first-pixel mark, delayed like the data
  localparam LAT=K*(W+7)+2+(EXACT?0:2); reg [$clog2(LAT+1)-1:0] k=0; reg run=0;
  always @(posedge clk) if(en) begin if(first) begin run<=1; k<=1; end else if(run) begin k<=k+1'b1; if(k==LAT-1) run<=0; end first_o<=run&&k==LAT-1&&!first; end
endmodule
