// Whole wrapper of the lean version: load the set-up once, then only pixels are sent. Mode 1: sampled rows + image, twice. Mode 2: images 0,1,1 with tables of the image before. Random pauses if STALL=1.
`timescale 1ns/1ps
module tb; parameter K1=4,K2=4,KC=4,CS=2,HC=1,W=600,H=400,NS=62400,STALL=1; localparam N=W*H, NI=2*NS+5*N, NO=5*N; reg c=0; always #5 c=~c; reg rn=0; reg [31:0] sd=0; reg sv=0; wire sr; wire [31:0] md; wire mv,ml; reg mr=0; reg [12:0] aw=0,ar=0; reg av=0; reg [31:0] wd=0; wire wr_,rdv; reg rv=0; wire [31:0] rd;
  ragf4_axis #(W,H,K1,K2,KC,CS,HC) d(.aclk(c),.aresetn(rn),.s_axis_tdata(sd),.s_axis_tvalid(sv),.s_axis_tready(sr),.s_axis_tlast(1'b0),.s_axis_tkeep(4'hf),.m_axis_tdata(md),.m_axis_tvalid(mv),.m_axis_tready(mr),.m_axis_tlast(ml),.m_axis_tkeep(),
    .s_axi_awaddr(aw),.s_axi_awvalid(av),.s_axi_awready(),.s_axi_wdata(wd),.s_axi_wstrb(4'hf),.s_axi_wvalid(av),.s_axi_wready(wr_),.s_axi_bresp(),.s_axi_bvalid(),.s_axi_bready(1'b1),.s_axi_araddr(ar),.s_axi_arvalid(rv),.s_axi_arready(),.s_axi_rdata(rd),.s_axi_rresp(),.s_axi_rvalid(rdv),.s_axi_rready(1'b1));
  reg [23:0] I[0:NI-1],O[0:NO-1]; reg [31:0] C[0:5999]; reg [2047:0] dir; integer k=0,b=0,bad=0,tl=0,i,j,cyc=0,t0=0,seed=5,t1; reg acc=0; reg [23:0] w;
  always @(posedge c) begin cyc<=cyc+1; acc<=sv&sr; if(mv&mr) begin w={md[7:0],md[15:8],md[23:16]}; if(w!==O[k]) begin b=b+1; if(b<4) $display("  pixel %0d got %h want %h",k,w,O[k]); end if(ml!==(k%N==N-1)) bad=bad+1; k=k+1;
    if(k%N==0) begin $display("RESULT image %0d: %0d pixels, %0d wrong, %0d clocks since the image before",k/N-1,N,b,cyc-t0); t0=cyc; bad=bad+b; b=0; end end end
  always @(negedge c) mr=!STALL||($random(seed)&7)!=0;
  task cfg(input [10:0] a,input [31:0] v); begin @(negedge c); aw={a,2'b0}; wd=v; av=1; #1; while(!wr_) begin @(negedge c); #1; end @(negedge c); av=0; end endtask
  task get(input [2:0] a); begin @(negedge c); ar={a,2'b0}; rv=1; @(negedge c); rv=0; #1; $display("  register %0d = %h (%0d)",a,rd,rd); end endtask
  task send(input integer a,n); begin i=0; while(i<n) begin @(negedge c); if(!sv||acc) begin sv=!STALL||($random(seed)&7)!=0; sd=sv?{8'h0,I[a+i][7:0],I[a+i][15:8],I[a+i][23:16]}:32'hx; if(sv) i=i+1; end end @(negedge c); while(!acc) @(negedge c); sv=0; end endtask
  initial begin if(!$value$plusargs("d=%s",dir)) $finish; $readmemh({dir,".i"},I); $readmemh({dir,".o"},O); $readmemh({dir,".c"},C); repeat(5) @(negedge c); rn=1; repeat(5) @(negedge c); get(3);
    cfg(11'h710,0); for(j=0;j<3882;j=j+1) cfg(11'h711,C[j]); for(j=0;j<1008;j=j+1) cfg(11'h713,C[3882+j]); cfg(11'h712,C[4890]); for(j=0;j<3;j=j+1) cfg(11'h714+j,C[4891+j]); for(j=0;j<6;j=j+1) cfg(11'h717+j,C[4894+j]); cfg(11'h702,C[4900]); cfg(11'h703,C[4901]); cfg(11'h700,0); cfg(11'h701,1); t0=cyc;
    send(0,2*NS+2*N); wait(k==2*N); get(4); get(5); get(6); cfg(11'h701,2); send(2*NS+2*N,3*N); wait(k==NO); repeat(100) @(negedge c); get(0); get(7); $display("RESULT total %0d pixels, %0d wrong",k,bad); $finish; end
  initial begin #2000000000; $display("TIMEOUT k=%0d st=%0d",k,d.st); $finish; end
endmodule
