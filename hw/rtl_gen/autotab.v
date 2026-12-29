// Table maker: reads a sample of the rows of the dark image (strips of 8 rows) and writes the filter's 768 gains and 3 x 168 weights itself. Lean version: the weights come from a stored bank of 16 lines; an index per table is made from the measured noise and the mean brightness. No processor in the loop.
// One pass is enough: a histogram of (brightness level, size of the Laplacian) is moved through this image's own predicted gain curve, which gives the noise after brightening.
// Bit-exact with hw/bank/banklib.py. Made by hw/bank/make_autotab.py. Q12 numbers unless said.

// Small network engine for the brightness curve alone: 4 multiply-add lanes, 12-bit weights, 35-64-64-19.
module tinynet(input clk, input wwe, input [10:0] wra, input [47:0] wrd, input [11:0] shv, input start, output reg busy=0,
  input xwe, input [6:0] xa, input signed [17:0] xd, input [6:0] ra, output signed [17:0] rd);
  (* ram_style="block" *) reg [47:0] W[0:2047]; reg [47:0] w1=0,w2=0; reg [10:0] wa=0;
  (* ram_style="distributed" *) reg signed [17:0] A0[0:127]; (* ram_style="distributed" *) reg signed [17:0] A1[0:127];
  reg [1:0] li=0; reg [3:0] g=0; reg [6:0] j=0; reg run=0,drain=0; reg [5:0] wt=0; wire b=li[0];
  wire [6:0] nin=li==0?7'd35:7'd64; wire [6:0] nout=li==2?7'd19:7'd64;
  wire [3:0] shn=shv[4*li+:4];
  reg signed [17:0] x1=0,x2=0; reg f0=0,f1=0,f2=0,v0=0,v1=0,v2=0; reg signed [38:0] sh[0:3]; reg [4:0] di=0; reg [6:0] oi=0;
  wire signed [17:0] a0=A0[(li==0||li==2)?j:7'd0], a1=A1[li==1?j:ra]; assign rd=A1[ra];
  reg d1=0,d2=0,d3=0,d4=0,d5=0,d6=0; reg [6:0] o1,o2,o3,o4,o5,o6; reg signed [38:0] r1,r2; reg signed [17:0] r3; reg [1:0] l1,l2,l3,l4,l5,l6; reg signed [17:0] r4,r5; reg [17:0] ab4; reg hi5; reg [9:0] gs5;
  // gelu(x) = max(x,0) - small(|x|)
  wire [17:0] ab=r3[17]?-r3:r3; wire [9:0] gs; rom_gelu rg(ab4[13:5],gs); wire signed [17:0] ge=(r5[17]?18'sd0:r5)-(hi5?18'sd0:$signed({8'b0,gs5}));
  wire signed [38:0] acc[0:3]; reg signed [17:0] wv; wire [6:0] ga={1'b0,g,2'b0}; integer i;   // ga = 4*g
  always @(posedge clk) begin
    if(wwe) W[wra]<=wrd; w1<=W[wa]; w2<=w1;
    v0<=0; if(start) begin busy<=1; run<=1; li<=0; g<=0; j<=0; wt<=0; wa<=0; end
    else if(run) begin if(j==nin) begin run<=0; wt<=6; end j<=j+1; wa<=wa+1; end
    x1<=(j==nin)?18'sd4096:(b?a1:a0); v1<=run; f1<=run&(j==0); x2<=x1; v2<=v1; f2<=f1;
    if(!run&&busy&&!start&&!drain&&!d1&&!d2&&!d3&&!d4&&!d5&&!d6) begin if(wt!=0) wt<=wt-1; if(wt==1) begin drain<=1; di<=0; oi<=ga; end end
    d1<=0; if(drain) begin d1<=1; o1<=oi; l1<=li; di<=di+1; oi<=oi+1; r1<=sh[0]+(39'sd1<<<(shn-1)); for(i=0;i<3;i=i+1) sh[i]<=sh[i+1]; if(di==3||oi==nout-1) begin drain<=0; end end
    d2<=d1; o2<=o1; l2<=l1; r2<=r1>>>shn; d3<=d2; o3<=o2; l3<=l2; r3<=(r2>39'sd131071)?18'sd131071:(r2<-39'sd131072)?-18'sd131072:r2[17:0];
    d4<=d3; o4<=o3; l4<=l3; r4<=r3; ab4<=ab; d5<=d4; o5<=o4; l5<=l4; r5<=r4; hi5<=|ab4[17:14]; gs5<=gs; d6<=d5; o6<=o5; l6<=l5; wv<=(l5==2)?r5:ge;
    if(d6&&!d5) begin      // last value of this group is being stored
      if(o6==nout-1) begin g<=0; if(li==2) busy<=0; else begin li<=li+1; run<=1; j<=0; end end else begin g<=g+1; run<=1; j<=0; end end
    if(wt==2) for(i=0;i<4;i=i+1) sh[i]<=acc[i]; end
  genvar q; generate for(q=0;q<4;q=q+1) begin: lane
    (* use_dsp="yes" *) reg signed [38:0] ac=0; (* use_dsp="yes" *) reg signed [29:0] m=0; reg signed [17:0] xq=0; reg signed [11:0] wq=0; reg v3=0,f3=0,v4=0,f4=0; assign acc[q]=ac;
    always @(posedge clk) begin xq<=x2; wq<=w2[12*q+:12]; v3<=v2; f3<=f2; m<=xq*wq; v4<=v3; f4<=f3; if(v4) ac<=f4?m:ac+m; end end endgenerate
  wire e1=d6&(l6!=1), e0=d6&(l6==1);
  always @(posedge clk) begin if(e1) A1[o6]<=wv; if(xwe&!busy) A0[xa]<=xd; else if(e0) A0[o6]<=wv; end
endmodule

// Statistics of the sampled rows.
module darkstats #(parameter W=1920)(input clk,rst, input pv, input [23:0] rgb,   // R in 23:16
  output reg [25:0] sv=0, output ready, input clr_sv,
  input [4:0] la, output [17:0] lc, output [25:0] sr,sg,sb, input lclr,           // per level: count and colour sums, cleared with lclr
  input hsel, input [10:0] ha, input hrd, output [17:0] hq);                      // histograms, read and cleared; hq two clocks after ha
  wire [7:0] R=rgb[23:16],G=rgb[15:8],B=rgb[7:0]; wire [7:0] m1=R>G?R:G;
  reg p1=0,p2=0,p3=0,p4=0,p5=0; reg [7:0] r1,g1,b1,v1,r2,g2,b2; reg [7:0] v2; reg [4:0] k2; reg [9:0] s2; reg signed [8:0] o2; reg signed [9:0] c2; wire [4:0] kw; rom_level rl(v1,kw);
  reg [11:0] c=0; reg [2:0] r=0; wire le=(c==W-1);    // position of the pixel in stage 2
  // level sums
  (* ram_style="distributed" *) reg [95:0] L[0:31]; reg [95:0] lq; integer ii; initial for(ii=0;ii<32;ii=ii+1) L[ii]=0; wire [4:0] wa=p2?k2:la; reg u1=0; reg [4:0] ku; reg [7:0] ur,ug,ub; wire [95:0] ls={lq[95:78]+18'd1,lq[77:52]+ur,lq[51:26]+ug,lq[25:0]+ub}; always @(posedge clk) begin lq<=(u1&&ku==wa)?ls:L[wa]; u1<=p2; ku<=k2; ur<=r2; ug<=g2; ub<=b2; end assign {lc,sr,sg,sb}=lq;
  always @(posedge clk) if(u1) L[ku]<=ls; else if(lclr) L[la]<=0;
  // line stores: previous row {s,level}, row before {s}
  (* ram_style="block" *) reg [24:0] M[0:W-1]; reg [24:0] mq; reg [11:0] ca=0; wire [9:0] y1=mq[24:15],y2=mq[9:0]; wire [4:0] kk=mq[14:10];
  // half-size colour: pair sums of the even row, then two previous half-size rows
  localparam HW=W/2; (* ram_style="block" *) reg [29:0] E[0:HW-1]; reg [29:0] eq; (* ram_style="block" *) reg [50:0] Q[0:HW-1]; reg [50:0] qq;
  reg [11:0] c3; reg [2:0] r3; reg [9:0] s3; reg [4:0] k3; reg signed [8:0] o3; reg signed [9:0] g3; reg [7:0] v3;
  reg signed [8:0] oo; reg signed [9:0] og; reg [7:0] ov; wire signed [9:0] po=oo+o3; wire signed [10:0] pg=og+g3; wire [8:0] pv2=ov+v3;
  wire signed [11:0] P=$signed({2'b0,s3})-$signed({1'b0,y1,1'b0})+$signed({2'b0,y2}); reg signed [11:0] P1,P2,Pr; reg [4:0] kc,kr; reg p4a=0,lv0=0; reg signed [13:0] lap; reg lv1=0; reg [4:0] lk1;
  always @(posedge clk) begin
    p1<=pv&!rst; r1<=R; g1<=G; b1<=B; v1<=m1>B?m1:B;
    p2<=p1&!rst; r2<=r1; g2<=g1; b2<=b1; v2<=v1; k2<=kw; s2<=r1+{g1,1'b0}+b1; o2<=$signed({1'b0,r1})-$signed({1'b0,b1}); c2<=$signed({1'b0,g1,1'b0})-$signed({2'b0,r1})-$signed({2'b0,b1});
    if(rst|clr_sv) sv<=0; else if(p2) sv<=sv+v2;
    if(rst) begin c<=0; r<=0; end else if(p2) begin c<=le?0:c+1; if(le) r<=r+1; end
    // stage 3: line store read
    p3<=p2&!rst; c3<=c; r3<=r; s3<=s2; k3<=k2; o3<=o2; g3<=c2; v3<=v2; if(p2) mq<=M[c]; if(p3) M[c3]<={s3,k3,y1};
    p4a<=p3&!rst; lv0<=p3&(r3>=2)&(c3>=2)&!rst; lv1<=lv0; if(p3) begin Pr<=P; kr<=kk; end if(p4a) begin P1<=Pr; P2<=P1; kc<=kr; lap<=Pr-(P1<<<1)+P2; lk1<=kc; end end
  // luminance event
  reg hv=0; reg [10:0] hadr; wire [13:0] al=lap[13]?-lap:lap; wire [5:0] cl; rom_code rc1(al,cl); always @(posedge clk) begin hv<=lv1&!rst; hadr<={lk1,cl}; end
  // colour: on odd columns
  reg q1=0; reg [10:0] cp; reg signed [9:0] po1; reg signed [10:0] pg1; reg [8:0] pv1; reg r01; reg [1:0] hr1;
  wire signed [10:0] fo=$signed(eq[29:20])+po1; wire signed [11:0] fg=$signed(eq[19:9])+pg1; wire [9:0] fv=eq[8:0]+pv1; wire [4:0] kf; rom_level rl2(fv[9:2],kf);
  reg q2=0; reg [10:0] cp2; reg [1:0] hr2; reg signed [10:0] fo2; reg signed [11:0] fg2; reg [4:0] kf2;
  wire signed [10:0] h1o=qq[50:40]; wire signed [11:0] h1g=qq[39:28]; wire [4:0] h1k=qq[27:23]; wire signed [10:0] h2o=qq[22:12]; wire signed [11:0] h2g=qq[11:0];
  wire signed [12:0] Po=fo2-(h1o<<<1)+h2o; wire signed [13:0] Pg=fg2-(h1g<<<1)+h2g; reg signed [12:0] Po1,Po2; reg signed [13:0] Pg1,Pg2; reg [4:0] kd,ke; reg signed [14:0] lo_; reg signed [15:0] lg_; reg q3=0,q4=0,qb=0,qc=0,q5=0; reg signed [12:0] Por; reg signed [13:0] Pgr; reg [4:0] khr,ker; reg [13:0] cxr;
  always @(posedge clk) begin
    if(p3&!c3[0]) begin oo<=o3; og<=g3; ov<=v3; end
    q1<=p3&c3[0]&!rst; cp<=c3[11:1]; po1<=po; pg1<=pg; pv1<=pv2; r01<=r3[0]; hr1<=r3[2:1]; if(p3&c3[0]) eq<=E[c3[11:1]]; if(q1&!r01) E[cp]<={po1,pg1,pv1};
    q2<=q1&r01&!rst; cp2<=cp; hr2<=hr1; fo2<=fo; fg2<=fg; kf2<=kf; if(q1) qq<=Q[cp]; if(q2) Q[cp2]<={fo2,fg2,kf2,h1o,h1g};
    qb<=q2&!rst; qc<=q2&(hr2>=2)&(cp2>=2)&!rst; if(q2) begin Por<=Po; Pgr<=Pg; khr<=h1k; end
    q3<=qc&!rst; if(qb) begin Po1<=Por; Po2<=Po1; Pg1<=Pgr; Pg2<=Pg1; kd<=khr; ke<=kd; lo_<=Por-(Po1<<<1)+Po2; lg_<=Pgr-(Pg1<<<1)+Pg2; end q4<=q3; q5<=(q3|q4)&!rst; cxr<=cx; ker<=ke; end
  wire [15:0] alo=lo_[14]?-lo_:lo_, alg=lg_[15]?-lg_:lg_; reg hcv=0; reg [10:0] hca; wire [5:0] cc; wire [13:0] cx=q3?((|alo[15:14])?14'h3fff:alo[13:0]):((|alg[15:15])?14'h3fff:alg[14:1]); rom_code rc2(cxr,cc);
  always @(posedge clk) begin hcv<=q5&!rst; hca<={ker,cc}; end
  wire [17:0] hy,hc; hist h0(clk,hv,hadr,hrd&!hsel,ha,hy); hist h1(clk,hcv,hca,hrd&hsel,ha,hc); reg hs1=0,hs2=0; always @(posedge clk) begin hs1<=hsel; hs2<=hs1; end assign hq=hs2?hc:hy;
  reg [7:0] idle=0; always @(posedge clk) if(pv|p1|p2|p3) idle<=0; else if(!idle[4]) idle<=idle+1; assign ready=idle[4];
endmodule
// 2048 counters; count up on v, or read-and-clear on rd. Data two clocks after the address.
module hist(input clk, input v, input [10:0] a, input rd, input [10:0] ra, output [17:0] q);
  (* ram_style="block" *) reg [17:0] m[0:2047]; integer i; initial for(i=0;i<2048;i=i+1) m[i]=0;
  reg v1=0,v2=0,c1=0; reg [10:0] a1=0,a2=0; reg [17:0] d,s,s3,q1; assign q=q1; reg m2=0,m3=0; wire [10:0] ai=rd?ra:a; wire [17:0] b=m2?s:m3?s3:d;
  wire we=v2|c1; wire [10:0] wa=v2?a2:a1; wire [17:0] wd=v2?s:18'd0;
  always @(posedge clk) begin d<=m[ai]; a1<=ai; v1<=v; c1<=rd; s<=b+1; m2<=v1&(a1==ai); m3<=v2&(a2==ai); a2<=a1; v2<=v1; s3<=s; q1<=d; if(we) m[wa]<=wd; end
endmodule

module autotab #(parameter W=1920)(input clk,rst, input pv, input [23:0] rgb, input go, output reg busy=0, output reg done=0,
  input cfg, input [3:0] cfa, input [31:0] cfd,      // 0: weight pointer, 1: two weights (24 bits), 2: layer shifts, 3: bank word (8 weights, address counts up after register 0), 7..9: {c1,c0} of the three tables, 10..12: {offset (19 bits), c2 (13 bits)}, 4: RC, 5: {b0,a0}, 6: {b1,a1}
  output reg cwe=0, output reg [10:0] ca=0, output reg [15:0] cd=0, output reg [31:0] z01=0, output reg [31:0] z2k=0);
  // --- configuration
  reg [47:0] ws=0; reg wn=0; reg [10:0] wp=0; reg wwe=0; reg [10:0] wra=0; reg [11:0] shv=0; reg [31:0] c01[0:2]; reg [31:0] cb2[0:2]; (* ram_style="block" *) reg [31:0] BK[0:1023]; reg [31:0] bq=0,br=0; reg [9:0] bw=0,ba=0; reg [19:0] RC=0; reg signed [15:0] a0=0,b0=0,a1=0,b1=0;
  always @(posedge clk) begin wwe<=0; if(cfg) case(cfa) 0: begin wp<=0; wn<=0; bw<=0; end 1: begin ws<={cfd[23:0],ws[47:24]}; if(wn) begin wn<=0; wwe<=1; wra<=wp; wp<=wp+1; end else wn<=wn+1; end
    2: shv<=cfd[11:0]; 3: bw<=bw+1; 7: c01[0]<=cfd; 8: c01[1]<=cfd; 9: c01[2]<=cfd; 10: cb2[0]<=cfd; 11: cb2[1]<=cfd; 12: cb2[2]<=cfd; 4: RC<=cfd[19:0]; 5: {b0,a0}<=cfd; 6: {b1,a1}<=cfd; default:; endcase end
  always @(posedge clk) begin if(cfg&&cfa==3) BK[bw]<=cfd; bq<=BK[ba]; br<=bq; end
  // --- statistics
  reg [4:0] la=0; wire [17:0] lc; wire [25:0] sr,sg,sb,sv; reg lclr=0,csv=0,hsel=0,hrd=0; reg [10:0] ha=0; wire [17:0] hq; wire srdy;
  darkstats #(W) st0(clk,rst,pv,rgb,sv,srdy,csv,la,lc,sr,sg,sb,lclr,hsel,ha,hrd,hq);
  // --- network
  reg nst=0; wire nb; reg xwe=0; reg [6:0] xa=0,ra=0; reg signed [17:0] xd=0; wire signed [17:0] rd0; reg signed [17:0] rd; always @(posedge clk) rd<=rd0; tinynet nn(clk,wwe,wra,ws,shv,nst,nb,xwe,xa,xd,ra,rd0);
  // --- one shared multiplier and small tables
  reg signed [30:0] ma=0; reg signed [20:0] mb=0; reg signed [30:0] ma1=0; reg signed [20:0] mb1=0; (* use_dsp="yes" *) reg signed [51:0] mp=0,mq=0; reg [44:0] mq2=0; always @(posedge clk) mq2<=mq[44:0]; always @(posedge clk) begin ma1<=ma; mb1<=mb; mp<=ma1*mb1; mq<=mp; end
  reg [16:0] lx=1; reg [3:0] le; reg [16:0] ln; reg signed [17:0] lres; integer i; reg [4:0] lz; always @* begin lz=0; for(i=0;i<17;i=i+1) if(lx[i]) lz=i; end wire [12:0] lgv; reg [4:0] lz1; rom_log rlg(ln[15:8],lgv);
  always @(posedge clk) begin lz1<=lz; ln<=lx<<(16-lz); lres<=$signed({1'b0,lz1,12'b0})+$signed({5'b0,lgv}); end      // result two clocks after lx
  reg signed [17:0] si=0; wire signed [17:0] sx=(si>>>6)+18'sd512; wire [9:0] sid0=sx<0?10'd0:sx>1023?10'd1023:sx[9:0]; wire [12:0] sgw; reg [12:0] sgm; reg [9:0] sidx; rom_sig rsg(sidx,sgw); always @(posedge clk) begin sidx<=sid0; sgm<=sgw; end   // two clocks
  // --- registers
  localparam signed [17:0] L90=18'sd26591, L255=18'sd32745; reg [5:0] s=0; reg [3:0] wt=0; reg [5:0] k=0; reg [1:0] c=0; reg [8:0] v=0; reg [20:0] cum=0; reg [28:0] T[0:2]; reg signed [17:0] lp=0; reg signed [17:0] t[0:17]; reg signed [17:0] wbr=0,wbb=0;
  reg signed [17:0] lg=0,zl=0; (* use_dsp="no" *) reg [44:0] acc=0; (* ram_style="distributed" *) reg signed [17:0] lr[0:31]; reg [3:0] sg_; reg [15:0] fr_; reg isr; reg [4:0] rk; wire [3:0] sg0; wire [15:0] fr0; wire isr0; wire [4:0] rk0; rom_seg rs(v[7:0],sg0,fr0); rom_rep rr(v[7:0],isr0,rk0); always @(posedge clk) begin sg_<=sg0; fr_<=fr0; isr<=isr0; rk<=rk0; end reg signed [17:0] ts0,ts1; always @(posedge clk) begin ts0<=t[sg_]; ts1<=t[sg_+1]; end
  wire signed [17:0] lkn; rom_lkn rk1(k[4:0],lkn); reg signed [18:0] zz; always @(posedge clk) zz<=lkn+lp; reg signed [17:0] y; always @(posedge clk) y<=lg+(c==0?wbr:c==2?wbb:18'sd0); wire [15:0] ex; rom_exp re(y[11:4],ex); reg [15:0] ex1; reg signed [6:0] ee; reg [16:0] em;
  reg [16:0] gsh; reg [15:0] gv; wire [16:0] gdn=gsh+17'd1; wire [15:0] gv0=(ee>15)?16'hffff:(ee==15)?em[15:0]:(ee<-7'sd3 ?16'd0:gdn[16:1]); always @(posedge clk) begin gsh<=em>>(7'sd14-ee); gv<=gv0; end reg [15:0] gr;
  // moved histogram
  (* ram_style="distributed" *) reg [19:0] H[0:255]; initial for(i=0;i<256;i=i+1) H[i]=0; reg [11:0] hn=0; reg h1=0,h2=0,h3=0,h4=0; reg [10:0] ad1,ad2; wire signed [17:0] lv; rom_lv rv(ad2[5:0],lv); reg signed [19:0] bs; reg [17:0] hq3,hq4; reg [7:0] hb; reg [20:0] tot=0; reg [21:0] run=0; reg [7:0] kb=0; reg fnd=0;
  reg scan=0,va=0,vb=0; reg [19:0] hoq; reg [7:0] vqa,vqb; reg [7:0] hx; reg h5=0,sc1=0; reg [17:0] hq5; reg h6=0,sc2=0; reg [7:0] hy; reg [17:0] hq6; wire [19:0] hs=hoq+hq6; wire signed [15:0] nf; rom_nf rn(kb,nf); reg signed [17:0] z[0:2];
  reg [1:0] tt=0; reg [4:0] d=0; reg [2:0] l=0;
  reg signed [34:0] us=0; reg signed [27:0] uf=0; reg [3:0] ix=0; always @(posedge clk) begin uf<=(us>>>8)+$signed(cb2[tt][31:13])+28'sd2048; ix<=uf<0?4'd0:(uf>>>16)!=0?4'd15:uf[15:12]; end
  always @(posedge clk) begin
    cwe<=0; nst<=0; xwe<=0; lclr<=0; csv<=0; hrd<=0; done<=0; hx<=scan?v[7:0]:hb; h5<=h4&!rst; hq5<=hq4; sc1<=scan&!rst; h6<=h5&!rst; sc2<=sc1&!rst; hy<=hx; hq6<=hq5; hoq<=(h6&&hy==hx)?hs:H[hx]; if(h6|sc2) H[hy]<=sc2?20'd0:hs;
    if(rst) begin s<=0; busy<=0; wt<=0; h1<=0; h2<=0; h3<=0; h4<=0; scan<=0; va<=0; vb<=0; end
    else begin
    // histogram move pipeline: address -> two clocks -> bin -> add
    h1<=hrd; ad1<=ha; h2<=h1; ad2<=ad1; h3<=h2; hq3<=hq; bs<=lr[ad2[10:6]]+lv+20'sd16384; h4<=h3; hq4<=hq3; hb<=(bs<0)?8'd0:(bs>=20'sd65536)?8'd255:bs[15:8]; if(h4) tot<=tot+hq4;
    va<=sc1; vqa<=hx; vb<=va; vqb<=vqa; if(va) run<=run+hoq; if(vb&&!fnd&&({run,1'b0}>{2'b0,tot})) begin fnd<=1; kb<=vqb; end      // median: read, add, compare
    if(wt!=0) wt<=wt-1; else case(s)
      0: if(go&srdy) begin busy<=1; k<=0; la<=0; cum<=0; T[0]<=0; T[1]<=0; T[2]<=0; acc<=0; wt<=1; s<=1; end
      1: begin ma<=cum; mb<=RC; wt<=4; s<=2; end                                          // share of pixels below each level
      2: begin xwe<=1; xa<=k; xd<=mq>>>21; if(k<31) begin cum<=cum+lc; T[0]<=T[0]+sr; T[1]<=T[1]+sg; T[2]<=T[2]+sb; end k<=k+1; la<=k+1; wt<=1; if(k==31) begin s<=3; c<=0; end else s<=1; end
      3: begin ma<=(c==3)?{5'b0,sv}:{2'b0,T[c]}; mb<=RC; wt<=4; s<=4; end                  // colour means, mean brightness
      4: begin lx<=(c==3)?((mq[51:25]<13)?17'd13:mq[41:25]):mq[41:25]+17'd128; wt<=3; s<=5; end
      5: begin if(c==3) begin lp<=L90-(lres-18'sd32768); nst<=1; wt<=2; s<=6; end else begin xwe<=1; xa<=32+c; xd<=(lres-18'sd32768)>>>3; c<=c+1; s<=3; end end
      6: if(!nb) begin k<=0; ra<=0; wt<=1; s<=7; end
      7: begin zl<=(zz<19'sd16384)?18'sd16384:(zz>L255)?L255:zz[17:0]; si<=rd; wt<=0; s<=8; end
      8: begin ma<=zl-L255; mb<=21'sd2458; wt<=4; s<=9; end
      9: begin t[k]<=lp-(mq>>>12)+$signed({3'b0,sgm,2'b0})-18'sd8192; k<=k+1; ra<=k+1; wt<=1; s<=(k==16)?6'd10:6'd7; end
      10: begin ma<=rd; mb<=21'sd1229; wt<=4; s<=11; end
      11: begin if(ra==17) begin wbr<=mq>>>12; ra<=18; wt<=1; s<=10; end else begin wbb<=mq>>>12; v<=0; wt<=3; s<=12; end end
      12: begin ma<=ts1-ts0; mb<={5'b0,fr_}; wt<=4; s<=13; end                     // gain curve at brightness v
      13: begin lg<=ts0+(mq>>>15); c<=0; la<=rk; wt<=1; s<=14; end
      14: begin if(isr) lr[rk]<=lg; ex1<=ex; ee<=$signed(y[17:12])+7'sd8; ma<={15'b0,ex}; mb<=y[3:0]*8'd177; wt<=4; s<=15; end
      15: begin em<=ex1+(mq>>>20); wt<=3; s<=16; end
      16: begin gr<=gv; cwe<=1; ca<={1'b0,c,v[7:0]}; cd<=gv; ma<=(c==0)?{5'b0,sr}:(c==1)?{4'b0,sg,1'b0}:{5'b0,sb}; mb<={5'b0,gv}; wt<=4; s<=17; end
      17: begin if(isr) acc<=acc+mq2; if(c==2) begin v<=v+1; s<=(v==255)?6'd18:6'd12; wt<=3; if(v==255) begin hn<=0; hsel<=0; tot<=0; end end else begin c<=c+1; wt<=1; s<=14; end end
      18: begin if(hn<12'd1984) begin hrd<=1; ha<=hn[10:0]; hn<=hn+1; end else begin wt<=9; v<=0; run<=0; fnd<=0; kb<=0; s<=19; end end
      19: begin scan<=1; s<=20; end
      20: begin v<=v+1; if(v==255) begin scan<=0; s<=21; wt<=6; end end
      21: begin ma<=nf; mb<=hsel?a1:a0; wt<=4; s<=22; end
      22: begin z[hsel]<=(mq>>>12)+(hsel?b1:b0); if(!hsel) begin z2k[7:0]<=kb; hsel<=1; hn<=0; tot<=0; s<=18; end else begin z2k[15:8]<=kb; ma<=acc[44:10]; mb<=RC; wt<=4; s<=23; end end
      23: begin z[2]<=(mq>>>28)-18'sd4096; tt<=0; d<=0; l<=0; k<=0; us<=0; s<=24; end
      24: begin ma<=z[k[1:0]]; mb<=(k==0)?$signed(c01[tt][15:0]):(k==1)?$signed(c01[tt][31:16]):$signed(cb2[tt][12:0]); wt<=4; s<=25; end          // index = (c0 z0 + c1 z1 + c2 z2)/256 + offset
      25: begin us<=us+mq; k<=k+1; if(k==2) begin wt<=2; s<=26; end else s<=24; end
      26: begin ba<={ix,6'b0}-ix+{tt,4'b0}+{tt,2'b0}+tt; wt<=2; s<=27; end       // 63*index + 21*table
      27: begin cwe<=1; ca<={tt+3'd3,d,l}; cd<={12'b0,br[4*l+:4]}; l<=l+1; if(l==6) ba<=ba+1; if(l==7) begin d<=d+1; wt<=1; if(d==20) begin d<=0; k<=0; us<=0; tt<=tt+1; s<=24; if(tt==2) begin s<=28; la<=0; lclr<=1; csv<=1; end end end end
      28: begin lclr<=1; la<=la+1; if(la==31) begin lclr<=0; s<=0; busy<=0; done<=1; z01<={z[1][15:0],z[0][15:0]}; z2k[31:16]<=z[2][15:0]; end end
      default: s<=0; endcase end end
endmodule
