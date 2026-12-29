// One luminance pass: guide, table weights, K stages. Latency (K+2)W+7K+10.
module lumapass #(parameter W=600,H=400,B=12,K=4)(input clk,cwe,en,sof, input [7:0] y, input [7:0] wa, input [3:0] wd, output reg sofo=0, output reg [7:0] yo, output ovf);
  wire s1,s2; wire [7:0] y1; wire [3:0] ee,es; wire signed [9:0] o; wire signed [10:0] p=o+11'sd128;
  guide_exp #(W,H) g(clk,cwe,en,sof,y,wa,wd,s1,y1,ee,es);
  fpass #(W,H,K,B,8,1,0) f(clk,en,s1,{~y1[7],y1[6:0]},ee,es,s2,o,,ovf);
  always @(posedge clk) if(en) begin sofo<=s2; yo<=p<0?8'd0:p>255?8'd255:p[7:0]; end
endmodule
// Lean image path: brightness tables, YCoCg-R, two luminance passes (K1 and K2 stages) and, at the same time, one colour pass (KC stages) at 1/CS size (CS = 2 or 4) guided by the unfiltered luminance; bilinear upsampling, RGB.
// Because the colour does not wait for the luminance, neither is kept in a long buffer. One pixel per clock. W and H must be multiples of CS.
// Each line of colour tokens is followed by PAD empty tokens, so that a whole filtered line comes out before the next line goes in.
// Tables per frame: gains at 000-2FF (8.8 fixed point; R,G,B), weight tables at 300,400,500 (168 x 4 bit each).
module ragf4 #(parameter W=600,H=400,BY=12,BC=13,K1=4,K2=4,KC=4,CS=2,HC=0)(input clk,en,sof, input [23:0] rgb, input cwe, input [10:0] ca, input [15:0] cd, output reg sofo=0, output reg [23:0] rgbo, output reg ovf=0);
  localparam LC=$clog2(CS), LP=(K1+K2+4)*W+7*(K1+K2)+20, PC=((CS*(2*KC+5))/2-1)*W+CS+(7*KC+14)*CS/2+12, P=(PC>LP+3)?PC:LP+3, DY=P+CS/2+7-LP;   // P: from the first luminance pixel to the first upsampled row
  localparam WL=W/CS, PAD=2*((7*KC+17)/2), WP=2*WL+PAD, AB=$clog2(WL);
  // --- brightness: 3 tables, 3 multipliers
  (* ram_style="block" *) reg [15:0] gr[0:255]; (* ram_style="block" *) reg [15:0] gg[0:255]; (* ram_style="block" *) reg [15:0] gb[0:255];
  reg [15:0] kr,kg,kb; reg [7:0] v,m1; reg [23:0] c1,c2,c3; (* use_dsp="yes" *) reg [23:0] pr,pg,pb; reg [7:0] r4,g4,b4; reg [8:0] sf=0;
  reg [23:0] qr,qg,qb; wire [7:0] iR=rgb[23:16],iG=rgb[15:8],iB=rgb[7:0];
  function [7:0] sat(input [23:0] a); sat=|a[23:16]?8'hff:a[15:8]; endfunction
  always @(posedge clk) begin
    if(cwe&&ca[10:8]==0) gr[ca[7:0]]<=cd; if(cwe&&ca[10:8]==1) gg[ca[7:0]]<=cd; if(cwe&&ca[10:8]==2) gb[ca[7:0]]<=cd; 
    if(en) begin m1<=iR>iG?iR:iG; c1<=rgb; v<=m1>c1[7:0]?m1:c1[7:0]; c2<=c1; kr<=gr[v]; kg<=gg[v]; kb<=gb[v]; c3<=c2;
      pr<=kr*c3[23:16]; pg<=kg*c3[15:8]; pb<=kb*c3[7:0]; qr<=pr+128; qg<=pg+128; qb<=pb+128; r4<=sat(qr); g4<=sat(qg); b4<=sat(qb); end end
  // --- integer YCoCg-R
  reg signed [8:0] co1,co2,co3,co4,cg3,cg4; reg [7:0] b5,g5,g6,t6,t7,y8; reg [10:0] ss=0;
  always @(posedge clk) if(en) begin ss<={ss[9:0],sof}; co1<=$signed({1'b0,r4})-$signed({1'b0,b4}); b5<=b4; g5<=g4; t6<=$signed({1'b0,b5})+(co1>>>1); g6<=g5; co2<=co1;
    cg3<=$signed({1'b0,g6})-$signed({1'b0,t6}); t7<=t6; co3<=co2; y8<=$signed({1'b0,t7})+(cg3>>>1); co4<=co3; cg4<=cg3; end
  wire s0=ss[10-1];
  // --- luma
  wire sA,sB; wire [7:0] yA,yB; wire oA,oB,oC;
  lumapass #(W,H,BY,K1) p1(clk,cwe&&ca[10:8]==3,en,s0,y8,ca[7:0],cd[3:0],sA,yA,oA); lumapass #(W,H,BY,K2) p2(clk,cwe&&ca[10:8]==4,en,sA,yA,ca[7:0],cd[3:0],sB,yB,oB);
  wire [7:0] yE; generate if(DY<=64) begin: ds srl #(DY,8) dy(clk,en,yB,yE); end else begin: dl dlong #(DY,8) dy(clk,en,yB,yE); end endgenerate
  // --- CS x CS averages of luminance and colour, line sums in one memory; two interleaved colour tokens per block, made during the last row of the block
  reg [11:0] cn=0; reg [LC-1:0] rn=0; wire [11:0] c=s0?12'd0:cn; wire [LC-1:0] rp=s0?{LC{1'b0}}:rn; wire cf=(c[LC-1:0]==0), cl=&c[LC-1:0];
  localparam SY=8+2*LC, SC=9+2*LC, HF=CS*CS/2; reg [SY-1:0] ay; reg signed [SC-1:0] ao,ag; (* ram_style="block" *) reg [SY+2*SC-1:0] hm[0:WL-1]; reg [SY+2*SC-1:0] hd;
  reg w1=0,l1=0,f1=0,z1=0; reg [AB-1:0] ix; reg [7:0] pc=0; wire [SY-1:0] sy=ay+(f1?HF:hd[SY-1:0]); wire signed [SC-1:0] so=ao+(f1?HF:$signed(hd[SY+:SC])), sg=ag+(f1?HF:$signed(hd[SY+SC+:SC]));
  reg [7:0] tY; reg signed [8:0] tO,tG; reg k0=0,k1=0,fst=0,sC=0; wire t1=w1&l1, pd=w1&f1&(pc!=0);
  always @(posedge clk) if(en) begin
    cn<=(c==W-1)?0:c+1; rn<=(c==W-1)?rp+1'b1:rp; ay<=(cf?0:ay)+y8; ao<=(cf?0:ao)+co4; ag<=(cf?0:ag)+cg4; hd<=hm[c[LC+:AB]]; ix<=c[LC+:AB]; w1<=cl; l1<=&rp; f1<=(rp==0); z1<=(c==W-1);
    if(w1&!l1) hm[ix]<={sg,so,sy}; if(t1&z1) pc<=PAD/2; else if(pd) pc<=pc-1;
    if(w1) begin tY<=sy[2*LC+:8]; tO<=so>>>(2*LC); tG<=sg>>>(2*LC); end k0<=t1|pd; k1<=k0; if(s0) fst<=1; else if(t1) fst<=0; sC<=t1&fst; end
  wire enc=en&(k0|k1); wire signed [8:0] xC=k0?tO:tG;
  // --- colour pass
  wire [3:0] eC,fC; wire signed [8:0] xW,xD; dline #(WP,9) dx1(clk,enc,xC,xW); srl #(3,9) dx2(clk,enc,xW,xD);
  expo #(WP,H/CS,2,0,2*WL) ec(clk,cwe&&ca[10:8]==5,enc,sC,tY,ca[7:0],cd[3:0],eC,fC); wire sD,sF; wire signed [12:0] o;
  pos #(WP,H/CS,WP+3) pc0(.clk(clk),.en(enc),.sof(sC),.sofd(sD),.v(),.c(),.r(),.fc(),.lc(),.fr(),.lr());
  fpass #(WP,H/CS,KC,BC,9,2,2,HC) fc(clk,enc,sD,xD,eC,fC,sF,o,,oC);
  // --- keep four filtered colour rows
  reg signed [12:0] o1,mo; reg e1=0; reg [11:0] wc=0; reg [1:0] wr=0; reg wv=0; reg [AB+1:0] wad; reg [25:0] wdt; (* ram_style="block" *) reg [25:0] mm[0:(4<<AB)-1]; wire [11:0] wcn=e1?12'd0:wc; wire [1:0] wrn=e1?2'd0:wr;
  always @(posedge clk) if(enc) begin o1<=o; e1<=sF; wc<=(wcn==WP-1)?0:wcn+1; wr<=wrn+(wcn==WP-1); if(!wcn[0]) mo<=o1; else begin wad<={wrn,wcn[AB:1]}; wdt<={mo,o1}; end wv<=wcn[0]&(wcn<2*WL); end
  always @(posedge clk) if(enc&&wv) mm[wad]<=wdt;
  // --- bilinear upsampling. Group j holds the pixels between the centres of the colour columns j-1 and j; both rows of column j are read at the start of the group
  wire [11:0] rr; wire u0; reg [11:0] uc=0; wire [11:0] rc=u0?12'd0:uc; always @(posedge clk) if(en) uc<=(rc==W-1)?0:rc+1;   // runs on after the last row, for its last pixels
  pos #(W,H,P) pr0(.clk(clk),.en(en),.sof(s0),.sofd(u0),.v(),.c(),.r(rr),.fc(),.lc(),.fr(),.lr());
  wire [11:0] rh=rr+CS/2, kB=rh>>LC; reg [1:0] rA,rB; reg [LC:0] wB=1,vB=1,vA=1; reg [LC-1:0] ph1=0,ph2=0; reg z2=0,f2=0; reg [25:0] mq,md,ma; reg [LC-1:0] phq=0; reg zq=0; reg [AB-1:0] rd1; reg rs1; reg [LC-1:0] ph0=0; reg z0=0;
  wire signed [LC+13:0] vo,vg; wire signed [2*LC+14:0] uo,ug; wire [LC:0] hw={ph2-1'b1,1'b1}, hx=2*CS-hw, vx=2*CS-vB; reg signed [LC+13:0] Vo,Vg,Wo,Wg; reg signed [2*LC+14:0] Uo,Ug; wire hs=hw>=CS;
  function signed [2*LC+16:0] mu(input [LC:0] w, input signed [LC+13:0] a); mu=(w==1)?a:(w==3)?(a<<<1)+a:(w==5)?(a<<<2)+a:(a<<<3)-a; endfunction   // w = 1, 3, 5 or 7
  assign vo=mu(vB,$signed(md[25:13]))+mu(vx,$signed(ma[25:13])), vg=mu(vB,$signed(md[12:0]))+mu(vx,$signed(ma[12:0]));
  assign uo=f2?((hs?Vo:Wo)<<<(LC+1)):mu(hw,Vo)+mu(hx,Wo), ug=f2?((hs?Vg:Wg)<<<(LC+1)):mu(hw,Vg)+mu(hx,Wg);
  reg signed [11:0] zo,zg; wire signed [2*LC+15:0] zO=Uo+(1<<(2*LC+3)), zG=Ug+(1<<(2*LC+3));
  always @(posedge clk) if(en) begin
    rA<=(rr<CS/2)?2'd0:kB[1:0]-2'd1; rB<=(rr>=H-CS/2)?kB[1:0]-2'd1:kB[1:0]; wB<={rh[LC-1:0],1'b1}; rd1<=rc[LC+:AB]; ph0<=rc[LC-1:0]; z0<=(rc[11:LC]==0);
    mq<=mm[{ph0==0?rA:rB,rd1}]; md<=mq; ma<=md; vA<=wB; vB<=vA; phq<=ph0; ph1<=phq; zq<=z0; z2<=zq; ph2<=ph1;
    if(ph1==1) begin Vo<=vo; Vg<=vg; Wo<=Vo; Wg<=Vg; f2<=z2; end
    Uo<=uo; Ug<=ug; zo<=zO>>>(2*LC+4); zg<=zG>>>(2*LC+4); end
  // --- back to RGB
  reg signed [12:0] tt,zo1,zo2,zg1,G2,B2,R3,G3,B3; wire sP; pos #(W,H,P+CS/2+10) pe(.clk(clk),.en(en),.sof(s0),.sofd(sP),.v(),.c(),.r(),.fc(),.lc(),.fr(),.lr());
  function [7:0] c8(input signed [12:0] a); c8=a<0?8'd0:a>255?8'd255:a[7:0]; endfunction
  always @(posedge clk) begin if(en) begin tt<=$signed({1'b0,yE})-(zg>>>1); zo1<=zo; zg1<=zg; G2<=zg1+tt; B2<=tt-(zo1>>>1); zo2<=zo1; R3<=B2+zo2; G3<=G2; B3<=B2; rgbo<={c8(R3),c8(G3),c8(B3)}; sofo<=sP; end ovf<=oA|oB|oC; end
endmodule
