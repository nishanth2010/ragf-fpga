// AXI wrapper: 32-bit pixel stream in and out (bits 7:0 R, 15:8 G, 23:16 B, 31:24 ignored / returned as 255) and an AXI-Lite port for the per-frame tables.
// Version 4 and 5: the tables can be made in the fabric (autotab.v), without the processor.
// Word address = byte address/4. Writes: 000-2FF gains, 300/400/500 weight tables (mode 0), 700 clears the overflow flag, 701 mode, 702 sampled pixels per image (8193 to 262143),
//   703 {number of strips, row pitch, first strip row} (mode 2), 710-716 set-up of the table maker (once, see autotab.v).
// Mode 0: the host writes the tables. Mode 1 (still image): the stream carries the sampled rows, then the image; the image waits until its own tables are ready.
// Mode 2 (video): only images are streamed; the sampled rows are picked out on the way and make the tables for the next image. Change the mode only between images.
// Reads (word 0..7): {overflow,15'b0,frames done}, W, H, 32'h52414737, {z1,z0}, {brightness,bins}, clocks of the last table computation, {state,mode}.
// When a frame ends and no new one is waiting, the wrapper pushes empty tokens so the last lines leave the pipeline. A new image is taken only when the image before has left the pipeline.
module ragf4_axis #(parameter W=600,H=400,K1=4,K2=4,KC=4,CS=2,HC=0)(
  (* X_INTERFACE_INFO="xilinx.com:signal:clock:1.0 aclk CLK", X_INTERFACE_PARAMETER="ASSOCIATED_BUSIF s_axis:m_axis:s_axi, ASSOCIATED_RESET aresetn" *) input aclk,
  (* X_INTERFACE_INFO="xilinx.com:signal:reset:1.0 aresetn RST", X_INTERFACE_PARAMETER="POLARITY ACTIVE_LOW" *) input aresetn,
  input [31:0] s_axis_tdata, input s_axis_tvalid, output s_axis_tready, input s_axis_tlast, input [3:0] s_axis_tkeep,
  output [31:0] m_axis_tdata, output m_axis_tvalid, input m_axis_tready, output m_axis_tlast, output [3:0] m_axis_tkeep,
  input [12:0] s_axi_awaddr, input s_axi_awvalid, output s_axi_awready, input [31:0] s_axi_wdata, input [3:0] s_axi_wstrb, input s_axi_wvalid, output s_axi_wready,
  output [1:0] s_axi_bresp, output reg s_axi_bvalid, input s_axi_bready, input [12:0] s_axi_araddr, input s_axi_arvalid, output s_axi_arready,
  output reg [31:0] s_axi_rdata, output [1:0] s_axi_rresp, output reg s_axi_rvalid, input s_axi_rready);
  localparam NP=W*H, FD=32; reg rst; always @(posedge aclk) rst<=!aresetn;
  // --- registers and tables
  reg cwe=0; reg [10:0] ca=0; reg [15:0] cd=0; reg stk=0; reg [15:0] done=0; reg [1:0] mode=0; reg [21:0] Ns=0; reg [10:0] so0=0,spt=0,so1=0,sp1=0; reg off=0; reg [7:0] snm=0; reg cfg=0; reg [3:0] cfa=0; reg [31:0] cfd=0; wire [31:0] z01,z2k; reg [23:0] tcl=0; reg [1:0] st=2; wire ovf; wire acw; wire wr=s_axi_awvalid&s_axi_wvalid&!s_axi_bvalid&!acw;
  assign s_axi_awready=wr, s_axi_wready=wr, s_axi_bresp=0, s_axi_rresp=0, s_axi_arready=!s_axi_rvalid;
  wire [10:0] wa=s_axi_awaddr[12:2]; wire [10:0] aca; wire [15:0] acd;
  always @(posedge aclk) begin cwe<=(wr|acw)&!rst; ca<=acw?aca:wa; cd<=acw?acd:s_axi_wdata[15:0]; cfg<=wr&(wa[10:4]==7'h71)&!rst; cfa<=wa[3:0]; cfd<=s_axi_wdata;
    so1<=so0-1; sp1<=spt-1; off<=(so0!=0);
    if(rst) mode<=0; else if(wr) case(wa) 11'h701: mode<=s_axi_wdata[1:0]; 11'h702: Ns<=s_axi_wdata[21:0]; 11'h703: {snm,spt,so0}<=s_axi_wdata[29:0]; default:; endcase
    if(rst) begin s_axi_bvalid<=0; s_axi_rvalid<=0; stk<=0; end else begin
      if(wr) s_axi_bvalid<=1; else if(s_axi_bready) s_axi_bvalid<=0;
      if(s_axi_arvalid&!s_axi_rvalid) begin s_axi_rvalid<=1; case(s_axi_araddr[4:2]) 0:s_axi_rdata<={stk,15'b0,done}; 1:s_axi_rdata<=W; 2:s_axi_rdata<=H; 3:s_axi_rdata<=32'h52414737; 4:s_axi_rdata<=z01; 5:s_axi_rdata<=z2k; 6:s_axi_rdata<=tcl; 7:s_axi_rdata<={28'b0,st,mode}; endcase end else if(s_axi_rready) s_axi_rvalid<=0;
      if(cwe&&ca==11'h700) stk<=0; else if(ovf) stk<=1; end end
  // --- input side
  reg room=0; reg [21:0] ic=0; reg [3:0] pend=0; (* max_fanout=300 *) reg e=0; reg sf=0,e1=0; reg [23:0] px=0;
  // st: 0 sampled rows, 1 tables are being made, 2 image
  wire opn=(st==2)&((ic!=0)|(pend==0)); wire take=room&s_axis_tvalid&opn, dum=room&!take&(ic==0)&(pend!=0), samp=(st==0)&s_axis_tvalid; assign s_axis_tready=(st==2)?(room&opn):(st==0);
  // --- table maker; in mode 2 the strips of 8 rows are picked out of the image stream
  reg [21:0] nc=0; reg go=0,pv=0; reg [23:0] pq=0; wire adone,abusy; reg [11:0] col=0; reg [10:0] pr=0; reg [7:0] sk=0; reg prx=1; wire pre=prx&off; wire inr=!pre&(pr<8)&(sk!=snm);
  autotab #(W) at(aclk,rst,pv,pq,go&!adone,abusy,adone,cfg,cfa,cfd,acw,aca,acd,z01,z2k);
  always @(posedge aclk) begin pq<={s_axis_tdata[7:0],s_axis_tdata[15:8],s_axis_tdata[23:16]}; pv<=!rst&(samp|(take&inr&(mode==2)));
    if(rst) begin st<=2; nc<=0; go<=0; col<=0; pr<=0; sk<=0; prx<=1; tcl<=0; end else begin
      if(take) begin if(ic==NP-1) begin col<=0; pr<=0; sk<=0; prx<=1; end else if(col==W-1) begin col<=0; if(pre) begin pr<=(pr==so1)?0:pr+1; prx<=(pr!=so1); end else begin pr<=(pr==sp1)?0:pr+1; if(pr==sp1) sk<=sk+1; end end else col<=col+1; end
      case(st) 0: if(samp) begin nc<=nc+1; if(nc==Ns-1) begin nc<=0; st<=1; end end else if(mode!=1&&nc==0) st<=2;
        1: begin if(pend==0) go<=1; if(go) tcl<=tcl+1; else tcl<=0; if(adone) begin go<=0; st<=2; end end
        2: if(take) begin if(ic==NP-1) st<=(mode==1)?0:(mode==2)?1:2; end else if(mode==1&&ic==0&&!s_axis_tvalid) st<=0;
        default: st<=2; endcase end end
  wire so; wire [23:0] q; ragf4 #(W,H,12,HC?11:13,K1,K2,KC,CS,HC) u(aclk,e,sf,px,cwe,ca,cd,so,q,ovf);
  // --- output side: a new pixel is on q in the cycle after each enabled clock
  reg act=0; reg [21:0] oc=0; wire push=e1&(so|act); wire last=(oc==NP-1); wire pdone=push&last;
  (* ram_style="distributed" *) reg [24:0] f[0:FD-1]; reg [4:0] wp=0,rp=0; reg [5:0] n=0; wire pop=m_axis_tvalid&m_axis_tready;
  assign m_axis_tvalid=(n!=0), {m_axis_tlast,m_axis_tdata[23:0]}=f[rp], m_axis_tdata[31:24]=8'hff, m_axis_tkeep=4'hf;
  always @(posedge aclk) begin
    if(push) f[wp]<={last,q[7:0],q[15:8],q[23:16]};
    px<={s_axis_tdata[7:0],s_axis_tdata[15:8],s_axis_tdata[23:16]};
    if(rst) begin room<=0; ic<=0; pend<=0; e<=0; sf<=0; e1<=0; act<=0; oc<=0; wp<=0; rp<=0; n<=0; done<=0; end else begin
      room<=(n<FD-8); e<=take|dum; sf<=take&(ic==0); e1<=e; if(take) ic<=(ic==NP-1)?0:ic+1;
      pend<=pend+(take&(ic==0))-pdone; if(push) begin act<=!last; oc<=last?0:oc+1; wp<=wp+1; end if(pdone) done<=done+1;
      if(pop) rp<=rp+1; n<=n+push-pop; end end
endmodule
