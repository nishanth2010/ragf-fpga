// The complete lean version block as Verilog source, synthesised netlist or routed netlist (with or without delays): set-up through the register port, then sampled rows and image 0 (mode 1).
// Every output pixel is compared with the bit-exact model. +d=prefix of the vector files, +npix=N stops after N output pixels of the first image.
`timescale 1ns/1ps
module tb; parameter W=600,H=400,NS=120000; parameter real T=10.0; localparam N=W*H; reg clk=0; always #(T/2) clk=~clk; reg rn=0; reg [31:0] sd=0; reg sv=0; wire sr,mv,ml,wr,rdv; wire [31:0] md,rd; reg mr=1; reg [12:0] aw=0,ar=0; reg av=0,rv=0; reg [31:0] wd=0;
`ifdef RTL
  top4 #(W,H) d(
`else
  top4 d(
`endif
  .clk(clk),.rstn(rn),.sd(sd),.sv(sv),.sr(sr),.md(md),.mv(mv),.ml(ml),.mr(mr),.aw(aw),.av(av),.wd(wd),.wr(wr),.ar(ar),.rv(rv),.rd(rd),.rdv(rdv));
  reg [23:0] I[0:NS+N-1],O[0:N-1]; reg [31:0] C[0:5999]; reg [2047:0] dir; integer n=0,bad=0,sent=0,cyc=0,t0,j,npix; reg [23:0] w; reg acc=0;
  always @(posedge clk) cyc<=cyc+1;
  // outputs and the ready signal are sampled just before the rising edge; inputs change on the falling edge
  always @(posedge clk) begin #(T-0.2); acc=sv&(sr===1'b1); if(mv===1'b1&&n<npix) begin w={md[7:0],md[15:8],md[23:16]}; if(w!==O[n]) begin bad=bad+1; if(bad<6) $display("mismatch pixel %0d got %h want %h",n,w,O[n]); end n=n+1; if(n%(20*W)==0) $display("%0d rows checked, %0d wrong, clock %0d",n/W,bad,cyc-t0); end end
  task cfg(input [10:0] a,input [31:0] v); reg ok; begin @(negedge clk); aw={a,2'b0}; wd=v; av=1; ok=0; while(!ok) begin #(T/2-0.2); ok=(wr===1'b1); @(negedge clk); end av=0; end endtask
  task get(input [2:0] a); begin @(negedge clk); ar={a,2'b0}; rv=1; @(negedge clk); rv=0; #(T/4); $display("register %0d = %h (%0d)",a,rd,rd); @(negedge clk); end endtask
  initial begin if(!$value$plusargs("d=%s",dir)) $finish; if(!$value$plusargs("npix=%d",npix)) npix=N; $readmemh({dir,".i"},I); $readmemh({dir,".o"},O); $readmemh({dir,".c"},C); #300; repeat(5) @(negedge clk); rn=1; repeat(8) @(negedge clk); get(3);
    cfg(11'h710,0); for(j=0;j<3882;j=j+1) cfg(11'h711,C[j]); for(j=0;j<1008;j=j+1) cfg(11'h713,C[3882+j]); cfg(11'h712,C[4890]); for(j=0;j<3;j=j+1) cfg(11'h714+j,C[4891+j]); for(j=0;j<6;j=j+1) cfg(11'h717+j,C[4894+j]); cfg(11'h702,C[4900]); cfg(11'h703,C[4901]); cfg(11'h700,0); cfg(11'h701,1); $display("set-up written, clock %0d",cyc); t0=cyc;
    while(n<npix) begin @(negedge clk); if(acc) begin sent=sent+1; if(sent==NS) $display("sampled rows sent, clock %0d",cyc-t0); if(sent==NS+1) $display("first image pixel taken, clock %0d",cyc-t0); end
      sv=(sent<NS+N); if(sv) sd={8'h0,I[sent][7:0],I[sent][15:8],I[sent][23:16]}; end
    get(4); get(5); get(6); get(0); $display("RESULT %0dx%0d clock %.3f ns: %0d pixels compared, %0d wrong, %0d clocks from the first sampled pixel",W,H,T,n,bad,cyc-t0); $finish; end
endmodule
