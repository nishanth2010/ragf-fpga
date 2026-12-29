// East and south weight exponents from a guide stream g that lags sof by PD tokens. Exponents lag sof by PD+W+3. 8 = no edge (image border).
// R: real pixels per line (the rest of a line of W tokens is padding without edges).
module expo #(parameter W=600,H=400,ILV=1,PD=0,R=W)(input clk,cwe,en,sof, input [7:0] g, input [7:0] wa, input [3:0] wd, output [3:0] ee,es);
  // gE: same delay as in version 4, the last step in a register to shorten the path
  wire [7:0] gE,gP; wire [7:0] gM; dline #(W-ILV-1,8) l3(clk,en,g,gM); srl #(1,8) l5(clk,en,gM,gE); srl #(ILV,8) l4(clk,en,gE,gP);
  wire [11:0] c; wire lr,vv; pos #(W,H,PD+W) p3(.clk(clk),.en(en),.sof(sof),.sofd(),.v(vv),.c(c),.r(),.fc(),.lc(),.fr(),.lr(lr));
  reg [7:0] dE,dS; reg [2:0] aE,aS; reg zE,zS,zE1,zS1; reg [7:0] iE,iS; wire [4:0] qE,qS; logq qe(dE,qE); logq qs(dS,qS);
  wire [8:0] tE=gP+gE, tS=gP+g;
  always @(posedge clk) if(en) begin
    dE<=gP>gE?gP-gE:gE-gP; dS<=gP>g?gP-g:g-gP; aE<=tE[8:6]; aS<=tS[8:6]; zE<=!vv|(c>=R-ILV); zS<=!vv|lr|(c>=R);   // tokens outside a frame carry no edges
    iE<={qE,aE}; iS<={qS,aS}; zE1<=zE; zS1<=zS; end
  wtab t(clk,en,cwe,wa,wd,iE,iS,zE1,zS1,ee,es);
endmodule
// 3x3 binomial guide of y (replicated borders) and its exponents. Output token is the input delayed by 2W+6.
module guide_exp #(parameter W=600,H=400)(input clk,cwe,en,sof, input [7:0] y, input [7:0] wa, input [3:0] wd, output sofo, output [7:0] yo, output [3:0] ee,es);
  wire [7:0] y1,y2; dline #(W,8) l1(clk,en,y,y1); dline #(W,8) l2(clk,en,y1,y2);
  wire fr,lr; pos #(W,H,W) p1(.clk(clk),.en(en),.sof(sof),.sofd(),.v(),.c(),.r(),.fc(),.lc(),.fr(fr),.lr(lr));
  wire fc,lc; pos #(W,H,W+2) p2(.clk(clk),.en(en),.sof(sof),.sofd(),.v(),.c(),.r(),.fc(fc),.lc(lc),.fr(),.lr());
  reg [9:0] u0,u1,u2; reg [7:0] gg; wire [11:0] s=(fc?u1:u2)+{u1,1'b0}+(lc?u1:u0)+12'd8;
  always @(posedge clk) if(en) begin u0<=(fr?y1:y2)+{y1,1'b0}+(lr?y1:y); u1<=u0; u2<=u1; gg<=s[11:4]; end
  expo #(W,H,1,W+3) e(clk,cwe,en,sof,gg,wa,wd,ee,es);
  srl #(6,8) sy(clk,en,y2,yo);
  pos #(W,H,2*W+6) po(.clk(clk),.en(en),.sof(sof),.sofd(sofo),.v(),.c(),.r(),.fc(),.lc(),.fr(),.lr());
endmodule
