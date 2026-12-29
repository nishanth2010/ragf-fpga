// HF=1 gives rho=1/2: n = (64x+64*b1-2*(edge sum+8*b2)+32)>>6, first state 2x, output scale 1/3 (21845/65536, 21845 = 5 x 17 x 257).
// One line-buffered Clenshaw stage, rho=3/4 (HF=0), no multipliers: n = x + 2*rho*P*b1 - rho^2*b2, rounded once.
// The line buffer holds x, both exponents, b1 and one partial sum (12*b2 + north flux), instead of two state lines.
// ILV=2 filters two interleaved channels. FIRST: b1=4x, b2=0 (not stored). LAST: returns 64*7*y in t. Latency W+7 tokens.
module stage #(parameter W=600,B=12,BX=8,ILV=1,FIRST=0,LAST=0,HF=0)(input clk,en, input signed [BX-1:0] x, input [3:0] ee,es, input signed [B-1:0] b1,b2,
  output signed [BX-1:0] xo, output [3:0] eeo,eso, output reg signed [B-1:0] n, output signed [B-1:0] b1o, output reg signed [B+7:0] t, output reg ovf);
  function signed [B+3:0] fl(input [3:0] e, input signed [B:0] g); fl=e[3]?0:($signed({g,3'b0})>>>e[2:0]); endfunction
  localparam A=B+5, DW=BX+8+A+(FIRST?0:B);
  wire signed [B-1:0] s1=FIRST?(HF?(x<<<1):(x<<<2)):b1; wire signed [B-1:0] s2=FIRST?0:b2;
  reg signed [A-1:0] acc; reg signed [B+3:0] fs; wire signed [B-1:0] s2d; srl #(2,B) d2(clk,en,s2,s2d);
  wire [BX+7:0] h; srl #(3,BX+8) d3(clk,en,{x,ee,es},h); wire [DW-1:0] li,lo; wire signed [BX-1:0] xE; wire [3:0] eeE,esE; wire signed [A-1:0] acE; wire signed [B-1:0] bE;
  generate if(FIRST) begin assign li={h,acc}; assign {xE,eeE,esE,acE}=lo; assign bE=HF?(xE<<<1):(xE<<<2); end
  else begin wire [B-1:0] hb; srl #(3,B) d4(clk,en,b1,hb); assign li={h,acc,hb}; assign {xE,eeE,esE,acE,bE}=lo; end endgenerate
  dline #(W-ILV-3,DW) lb(clk,en,li,lo);
  wire signed [BX-1:0] xC; wire [3:0] eC,sC; wire signed [A-1:0] acC; wire signed [B-1:0] bC;
  srl #(ILV,BX+8+A+B) dc(clk,en,{xE,eeE,esE,acE,bE},{xC,eC,sC,acC,bC});
  reg signed [B:0] gE,gS; reg [3:0] e1,e2; reg signed [B+3:0] fe; wire signed [B+3:0] fw; srl #(ILV,B+4) dw(clk,en,fe,fw);
  reg signed [B+5:0] lap; wire signed [A-1:0] ac3; srl #(3,A) da(clk,en,acC,ac3); reg signed [B+6:0] L;
  wire signed [BX-1:0] x4; wire signed [B-1:0] b4; srl #(4,BX+B) dx(clk,en,{xC,bC},{x4,b4});
  reg signed [B+8:0] p,q; reg signed [B+8:0] r;
  wire signed [B+8:0] xw=x4,bw=b4,Lw=L; wire signed [B+2:0] rs=r>>>6; localparam signed [B+2:0] MX=(1<<<(B-1))-1, MN=-(1<<<(B-1));
  always @(posedge clk) if(en) begin
    gS<=bC-s1; e2<=sC; gE<=bC-bE; e1<=eC; fs<=fl(e2,gS); fe<=fl(e1,gE);
    acc<=HF?(s2d<<<3)-fs:(s2d<<<3)+(s2d<<<2)-fs;
    lap<=fe-fw+fs; L<=lap+ac3;
    p<=HF?(xw<<<6)+(bw<<<6)+(LAST?0:32):(xw<<<6)+(bw<<<6)+(bw<<<5)+(LAST?0:32); q<=HF?(Lw<<<1):(Lw<<<1)+Lw; r<=p-q;
    n<=rs>MX?MX:rs<MN?MN:rs[B-1:0]; ovf<=!LAST&&((rs>MX)||(rs<MN)); t<=r; end
  srl #(7,BX+8+B) dox(clk,en,{xC,eC,sC,bC},{xo,eeo,eso,b1o});
endmodule
// K stages and the exact-DC output scale 1/7 = (9/8)(65/64)/8. Latency K(W+7)+3. o has FO fraction bits. The last stage takes b2 doubled.
module fpass #(parameter W=600,H=400,K=4,B=12,BX=8,ILV=1,FO=0,HF=0)(input clk,en,sof, input signed [BX-1:0] x, input [3:0] ee,es, output sofo, output signed [BX+FO+1:0] o, output signed [BX-1:0] xo, output reg ovf=0);
  wire signed [BX-1:0] X[0:K]; wire [3:0] E[0:K],S[0:K]; wire signed [B-1:0] N[0:K]; wire signed [B-1:0] C[0:K]; wire signed [B+7:0] T[0:K]; wire [K:0] V;
  assign X[0]=x; assign E[0]=ee; assign S[0]=es; assign N[0]=0; assign C[0]=0; assign V[0]=0; genvar i;
  generate for(i=0;i<K;i=i+1) begin: st
    if(i==K-1) stageL #(W,B,BX,ILV,HF) u(clk,en,X[i],E[i],S[i],N[i],C[i],X[i+1],T[i+1]);
    else stage #(W,B,BX,ILV,i==0,0,HF) u(clk,en,X[i],E[i],S[i],N[i],C[i],X[i+1],E[i+1],S[i+1],N[i+1],C[i+1],T[i+1],V[i+1]);
  end endgenerate
  assign V[K]=0; wire signed [B+4:0] t3=T[K]>>>3; reg signed [B+8:0] a; reg signed [B+15:0] b; reg signed [B+15:0] c;
  wire signed [B+15:0] tw=t3, aw=a; reg signed [B+20:0] ch; wire signed [B+20:0] bw=b;
  always @(posedge clk) begin if(en) begin a<=HF?(tw<<<2)+tw:(tw<<<3)+tw; b<=HF?(aw<<<4)+aw:(aw<<<6)+aw; c<=b+(1<<<(14-FO)); ch<=(bw<<<8)+bw+(1<<<(18-FO)); end if(sof) ovf<=0; else if(en&&|V[K-1:0]) ovf<=1; end
  assign o=HF?(ch>>>(19-FO)):(c>>>(15-FO)); srl #(3,BX) dx(clk,en,X[K],xo);
  pos #(W,H,K*(W+7)+3) ps(.clk(clk),.en(en),.sof(sof),.sofd(sofo),.v(),.c(),.r(),.fc(),.lc(),.fr(),.lr());
endmodule
// Last stage: same as stage, with 24*b2 instead of 12*b2 and no rounding.
module stageL #(parameter W=600,B=12,BX=8,ILV=1,HF=0)(input clk,en, input signed [BX-1:0] x, input [3:0] ee,es, input signed [B-1:0] b1,b2, output signed [BX-1:0] xo, output signed [B+7:0] t);
  wire signed [B:0] ex=b2<<<1; wire signed [B:0] eb=b1; wire signed [B+8:0] tt; assign t=tt[B+7:0];
  stage #(W,B+1,BX,ILV,0,1,HF) u(.clk(clk),.en(en),.x(x),.ee(ee),.es(es),.b1(eb),.b2(ex),.xo(xo),.eeo(),.eso(),.n(),.b1o(),.t(tt),.ovf());
endmodule
