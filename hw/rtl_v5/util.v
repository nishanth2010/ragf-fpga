// Fixed delay of N enabled cycles in block RAM (read-first ring).
module dline #(parameter N=600, DW=8)(input clk,en, input [DW-1:0] d, output reg [DW-1:0] q);
  (* ram_style="block" *) reg [DW-1:0] m[0:N-2]; reg [$clog2(N)-1:0] a=0;
  always @(posedge clk) if(en) begin q<=m[a]; m[a]<=d; a<=(a==N-2)?0:a+1; end
endmodule
// Short delay (shift-register LUTs).
module srl #(parameter N=3, DW=8)(input clk,en, input [DW-1:0] d, output [DW-1:0] q);
  (* shreg_extract="yes" *) reg [DW-1:0] s[0:N-1]; integer i; always @(posedge clk) if(en) begin s[0]<=d; for(i=1;i<N;i=i+1) s[i]<=s[i-1]; end
  assign q=s[N-1];
endmodule
// Position of the token that entered DLY (>=2) enabled cycles ago; sofd marks its first token.
module pos #(parameter W=600,H=400,DLY=2)(input clk,en,sof, output reg sofd, output reg v, output reg [11:0] c,r, output reg fc,lc,fr,lr);
  initial begin sofd=0; v=0; c=0; r=0; fc=0; lc=0; fr=0; lr=0; end
  reg run=0; reg [17:0] n=0; wire sp=run&&(n==DLY-1);
  always @(posedge clk) if(en) begin
    if(sof) begin run<=1; n<=1; end else if(sp) run<=0; else n<=n+1;
    sofd<=sp;
    if(sp) begin v<=1; c<=0; r<=0; fc<=1; lc<=0; fr<=1; lr<=0; end
    else if(v) begin fc<=lc; lc<=(c==W-2); if(lc) begin c<=0; r<=r+1; fr<=0; lr<=(r==H-2); if(lr) v<=0; end else c<=c+1; end
  end
endmodule
// |difference| -> round(2.5*log2(1+d)), 0..20
module logq(input [7:0] d, output reg [4:0] i);
  always @* casez(1'b1)
    d>=222: i=20;
    d>=168: i=19;
    d>=127: i=18;
    d>=97: i=17;
    d>=73: i=16;
    d>=55: i=15;
    d>=42: i=14;
    d>=32: i=13;
    d>=24: i=12;
    d>=18: i=11;
    d>=13: i=10;
    d>=10: i=9;
    d>=7: i=8;
    d>=6: i=7;
    d>=4: i=6;
    d>=3: i=5;
    d>=2: i=4;
    d>=1: i=2;
    default: i=0; endcase
endmodule
// 168 x 4 weight-exponent table, rewritten by the processor for each image; two read ports (two copies)
module wtab(input clk,en,we, input [7:0] wa, input [3:0] wd, input [7:0] a0,a1, input z0,z1, output reg [3:0] e0,e1);
  (* ram_style="distributed" *) reg [3:0] m0[0:255]; (* ram_style="distributed" *) reg [3:0] m1[0:255];
  always @(posedge clk) begin if(we) begin m0[wa]<=wd; m1[wa]<=wd; end if(en) begin e0<=z0?4'd8:m0[a0]; e1<=z1?4'd8:m1[a1]; end end
endmodule
// Long delay with a separate output register, in banks of 4096 x 8 (one block RAM each); only the bank in use is switched on.
module dlong #(parameter N=600, DW=8)(input clk,en, input [DW-1:0] d, output reg [DW-1:0] q);
  localparam D=N-2, NB=(D+4095)/4096; reg [16:0] a=0; reg [4:0] b1=0; wire [DW-1:0] o[0:NB-1]; genvar i;
  always @(posedge clk) if(en) begin a<=(a==D-1)?0:a+1; b1<=a[16:12]; q<=o[b1]; end
  generate for(i=0;i<NB;i=i+1) begin: bk localparam S=(i==NB-1)?D-4096*i:4096; (* ram_style="block" *) reg [DW-1:0] m[0:S-1]; reg [DW-1:0] r; assign o[i]=r; wire s=en&(a[16:12]==i); always @(posedge clk) if(s) begin r<=m[a[11:0]]; m[a[11:0]]<=d; end end endgenerate
endmodule
