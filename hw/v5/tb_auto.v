// Table maker alone: loads the numbers, streams the sampled rows with random gaps, compares all 768 gains and 504 weights with the model.
`timescale 1ns/1ps
module tb; parameter W=600,NS=57600; reg clk=0; always #5 clk=~clk; reg rst=1,pv=0,go=0,cfg=0; reg [23:0] rgb=0; reg [3:0] cfa=0; reg [31:0] cfd=0; wire busy,done,cwe; wire [10:0] ca; wire [15:0] cd; wire [31:0] z01,z2k;
  autotab #(W) d(clk,rst,pv,rgb,go,busy,done,cfg,cfa,cfd,cwe,ca,cd,z01,z2k);
  reg [23:0] I[0:2*NS-1]; reg [31:0] C[0:5999]; reg [15:0] T[0:2*2048-1]; reg [15:0] O[0:2047]; integer i,n,f,bad,cyc=0,t0,wr=0; reg [2047:0] dir; always @(posedge clk) begin cyc<=cyc+1; if(cwe) begin O[ca]<=cd; wr<=wr+1; end end
  initial begin if(!$value$plusargs("d=%s",dir)) $finish; $readmemh({dir,".px"},I); $readmemh({dir,".cfg"},C); $readmemh({dir,".tab"},T); repeat(5) @(negedge clk); rst=0;
    for(i=0;i<5840;i=i+1) begin @(negedge clk); cfg=1; cfa=(i==0)?0:(i<=5832)?1:(i-5831); cfd=(i==0)?0:C[i-1]; end @(negedge clk) cfg=0;
    for(f=0;f<2;f=f+1) begin for(i=0;i<2048;i=i+1) O[i]=0; wr=0;
      n=0; while(n<NS) begin @(negedge clk); pv=(f==1)||($random&3)!=0; if(pv) begin rgb=I[f*NS+n]; n=n+1; end end @(negedge clk); pv=0; go=1; t0=cyc; @(posedge done); @(negedge clk); go=0; bad=0;
      for(i=0;i<1448;i=i+1) if(i<768||(i&255)<168) if(O[i]!==T[f*2048+i]) begin bad=bad+1; if(bad<12) $display("  entry %h got %h want %h",i[11:0],O[i],T[f*2048+i]); end
      $display("RESULT image %0d: %0d writes, %0d wrong, %0d clocks from last pixel, z %h bins/mean %h",f,wr,bad,cyc-t0,z01,z2k); end $finish; end
endmodule
