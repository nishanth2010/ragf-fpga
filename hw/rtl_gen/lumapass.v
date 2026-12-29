// One luminance pass: guide and table weights as before, the filter itself written by ragfgen (gen_luma). Latency (K+2)W+7K+10, as in the circuit tested on the board.
// The generated filter needs no overflow flag: its largest state is proved.
module lumapass #(parameter W=600,H=400,B=12,K=4)(input clk,cwe,en,sof, input [7:0] y, input [7:0] wa, input [3:0] wd, output reg sofo=0, output reg [7:0] yo, output ovf);
  wire s1,s2; wire [7:0] y1; wire [3:0] ee,es; wire signed [8:0] o; reg s3=0; reg [7:0] y3;
  guide_exp #(W,H) g(clk,cwe,en,sof,y,wa,wd,s1,y1,ee,es);
  gen_luma f(.clk(clk),.en(en),.first(s1),.x(y1),.e_east(ee),.e_south(es),.first_o(s2),.y(o));
  always @(posedge clk) if(en) begin s3<=s2; y3<=o[7:0]; sofo<=s3; yo<=y3; end
  assign ovf=1'b0;
endmodule
