// One luminance pass: guide, table weights, K=4 stages. Latency 6W+38.
module lumapass #(parameter W=600,H=400,B=12)(input clk,cwe,en,sof, input [7:0] y, input [7:0] wa, input [3:0] wd, output reg sofo=0, output reg [7:0] yo, output ovf);
  wire s1,s2; wire [7:0] y1; wire [3:0] ee,es; wire signed [9:0] o; wire signed [10:0] p=o+11'sd128;
  guide_exp #(W,H) g(clk,cwe,en,sof,y,wa,wd,s1,y1,ee,es);
  fpass #(W,H,4,B,8,1,0) f(clk,en,s1,{~y1[7],y1[6:0]},ee,es,s2,o,,ovf);
  always @(posedge clk) if(en) begin sofo<=s2; yo<=p<0?8'd0:p>255?8'd255:p[7:0]; end
endmodule
// RAGF step-4 image path: brightness tables, YCoCg-R, two luma passes, half-size chroma pass, 2x upsampling (version without the colour gate: no full-size colour is kept), RGB. One pixel per clock.
// The processor writes, per frame: gains at 000-2FF (8.8 fixed point; R,G,B), weight tables at 300,400,500 (168 x 4 bit each).
module ragf4 #(parameter W=600,H=400,BY=12,BC=13)(input clk,en,sof, input [23:0] rgb, input cwe, input [10:0] ca, input [15:0] cd, output reg sofo=0, output reg [23:0] rgbo, output reg ovf=0);
  localparam LP=6*W+38, P=21*W+90;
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
  lumapass #(W,H,BY) p1(clk,cwe&&ca[10:8]==3,en,s0,y8,ca[7:0],cd[3:0],sA,yA,oA); lumapass #(W,H,BY) p2(clk,cwe&&ca[10:8]==4,en,sA,yA,ca[7:0],cd[3:0],sB,yB,oB);
  wire [7:0] yE; dlong #(P+6,8) dy(clk,en,yB,yE);
  // --- colour: 2x2 averages at the input side, kept in a buffer of 8 half-size rows until the luma guide is ready
  reg [11:0] ci=0; reg ri=0; reg [2:0] pi=0; wire [11:0] cw=s0?0:ci; wire rw=s0?1'b0:ri; wire [2:0] pw=pi; reg [2:0] pf=0; always @(posedge clk) if(en&s0) pf<=pi; wire ew=(cw==W-1);
  reg signed [8:0] op,gp; reg signed [9:0] so,sg; reg wa1=0,wb1=0; reg [10:0] iw; reg [2:0] pw1; (* ram_style="block" *) reg [19:0] hc[0:W/2-1]; reg [19:0] hd; wire signed [9:0] ho=hd[19:10],hg=hd[9:0]; wire signed [10:0] ao=ho+so+11'sd2, ag=hg+sg+11'sd2;
  localparam HB=$clog2(W/2); (* ram_style="block" *) reg [17:0] cm[0:(8<<HB)-1]; reg [17:0] cq,cd2; reg cwr=0; reg [HB+2:0] cad;
  always @(posedge clk) if(en) begin ci<=ew?0:cw+1; ri<=ew?~rw:rw; pi<=pw+(ew&rw); op<=co4; gp<=cg4; so<=op+co4; sg<=gp+cg4; wa1<=cw[0]&~rw; wb1<=cw[0]&rw; iw<=cw[11:1]; pw1<=pw; hd<=hc[cw[11:1]]; if(wa1) hc[iw]<={so,sg};
    cwr<=wb1; cad<={pw1,iw[HB-1:0]}; cd2<={ao[10:2],ag[10:2]}; if(cwr) cm[cad]<=cd2; end
  // --- luma 2x2 averages; two interleaved colour tokens per position, present on odd rows only
  reg [11:0] cn=0; reg rn=0; reg [2:0] pn=0; wire [11:0] c=sB?0:cn; wire rp=sB?1'b0:rn; wire [2:0] prw=sB?pf:pn; reg [7:0] yp; reg [8:0] sy; reg w1=0,t1=0; reg [10:0] ix; (* ram_style="block" *) reg [8:0] hm[0:W/2-1]; reg [8:0] hy; wire [9:0] ay=hy+sy+10'd2;
  reg [7:0] tY; reg signed [8:0] tO,tG; reg k0=0,k1=0,fst=0,sC=0;
  always @(posedge clk) if(en) begin
    cn<=(c==W-1)?0:c+1; rn<=(c==W-1)?~rp:rp; pn<=prw+((c==W-1)&rp); yp<=yB; sy<=yp+yB; w1<=c[0]&~rp; t1<=c[0]&rp; ix<=c[11:1]; hy<=hm[c[11:1]]; if(w1) hm[ix]<=sy; cq<=cm[{prw,c[HB:1]}];
    k0<=t1; k1<=k0; if(t1) begin tY<=ay[9:2]; tO<=cq[17:9]; tG<=cq[8:0]; end if(sB) fst<=1; else if(t1) fst<=0; sC<=t1&fst; end
  wire enc=en&(k0|k1); wire signed [8:0] xC=k0?tO:tG;
  // --- chroma pass, 8 stages
  wire [3:0] eC,fC; wire signed [8:0] xW,xD,xF; dline #(W,9) dx1(clk,enc,xC,xW); srl #(3,9) dx2(clk,enc,xW,xD);
  expo #(W,H/2,2,0) ec(clk,cwe&&ca[10:8]==5,enc,sC,tY,ca[7:0],cd[3:0],eC,fC); wire sD,sF; wire signed [12:0] o;
  pos #(W,H/2,W+3) pc(.clk(clk),.en(enc),.sof(sC),.sofd(sD),.v(),.c(),.r(),.fc(),.lc(),.fr(),.lr());
  fpass #(W,H/2,8,BC,9,2,2) fc(clk,enc,sD,xD,eC,fC,sF,o,xF,oC);
  // --- keep four filtered colour rows
  reg signed [12:0] o1; reg signed [13:0] m,mo; reg e1=0,e2=0; reg [11:0] wc=0; reg [1:0] wr=0; reg wv=0; reg [12:0] wad; reg [27:0] wdt;
  (* ram_style="block" *) reg [27:0] mm[0:(4<<$clog2(W/2))-1]; localparam AB=$clog2(W/2); wire [11:0] wcn=e2?0:wc; wire [1:0] wrn=e2?0:wr;
  always @(posedge clk) if(enc) begin o1<=o; e1<=sF; m<=o1; e2<=e1; wc<=(wcn==W-1)?0:wcn+1; wr<=wrn+(wcn==W-1); if(!wcn[0]) mo<=m; if(wcn[0]) begin wad<={wrn,wcn[AB:1]}; wdt<={mo,m}; end wv<=wcn[0]; end
  always @(posedge clk) if(enc&&wv) mm[wad[AB+1:0]]<=wdt;
  // --- bilinear 2x upsampling (9,3,3,1), one read per clock
  wire [11:0] rc,rr; wire lrr; pos #(W,H,P) pr0(.clk(clk),.en(en),.sof(sB),.sofd(),.v(),.c(rc),.r(rr),.fc(),.lc(),.fr(),.lr(lrr));
  wire [11:0] kB=(rr+1)>>1; wire [1:0] rA=(rr==0)?2'd0:kB[1:0]-2'd1, rB=lrr?kB[1:0]-2'd1:kB[1:0]; reg [27:0] md; reg [27:0] ma; reg [3:0] ph=0; reg od1,od2; reg [3:0] fz=0;
  reg signed [15:0] Vo,Vg,Wo,Wg; reg signed [17:0] Uo,Ug; wire signed [13:0] ao0=ma[27:14],ag0=ma[13:0],do0=md[27:14],dg0=md[13:0];
  function signed [15:0] v31(input signed [13:0] a,b); v31=(a<<<1)+a+b; endfunction   // 3a+b
  function signed [17:0] h31(input signed [15:0] a,b); h31=(a<<<1)+a+b; endfunction
  reg signed [11:0] zo,zg; reg signed [18:0] zz; wire signed [18:0] zO=Uo+32, zG=Ug+32;
  always @(posedge clk) if(en) begin
    md<=mm[{rc[0]?rB:rA,rc[AB:1]}]; ma<=md; od1<=rr[0]; od2<=od1; ph<={ph[2:0],rc[0]}; fz<={fz[2:0],rc[11:1]==0};
    if(!ph[1]) begin Vo<=od2?v31(ao0,do0):v31(do0,ao0); Vg<=od2?v31(ag0,dg0):v31(dg0,ag0); Wo<=Vo; Wg<=Vg; end
    // ph[2]=0: first cycle of V(j) -> pixel 2j-1; ph[2]=1: second cycle -> pixel 2j
    if(!ph[2]) begin Uo<=fz[2]?(Wo<<<2):h31(Wo,Vo); Ug<=fz[2]?(Wg<<<2):h31(Wg,Vg); end else begin Uo<=fz[2]?(Vo<<<2):h31(Vo,Wo); Ug<=fz[2]?(Vg<<<2):h31(Vg,Wg); end
    zo<=zO>>>6; zg<=zG>>>6; end
  // --- back to RGB
  reg signed [12:0] tt,zo1,zo2,zg1,G2,B2,R3,G3,B3; wire sP; pos #(W,H,P+9) pe(.clk(clk),.en(en),.sof(sB),.sofd(sP),.v(),.c(),.r(),.fc(),.lc(),.fr(),.lr());
  function [7:0] c8(input signed [12:0] a); c8=a<0?8'd0:a>255?8'd255:a[7:0]; endfunction
  always @(posedge clk) begin if(en) begin tt<=$signed({1'b0,yE})-(zg>>>1); zo1<=zo; zg1<=zg; G2<=zg1+tt; B2<=tt-(zo1>>>1); zo2<=zo1; R3<=B2+zo2; G3<=G2; B3<=B2; rgbo<={c8(R3),c8(G3),c8(B3)}; sofo<=sP; end ovf<=oA|oB|oC; end
endmodule
