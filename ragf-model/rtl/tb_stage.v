module tb; parameter N=20000,B=12,R=2; reg clk=0; always #5 clk=~clk;
 reg signed [15:0] v[0:10*N-1]; reg sol; reg signed [7:0] xc,xe,xs,xn; reg signed [B-1:0] bc,be,bs,bn,b2; wire signed [B-1:0] q; wire o; integer i;
 pe_stage #(.B(B),.R(R)) u(clk,sol,xc,xe,xs,xn,4'd0,4'd0,4'd0,bc,be,bs,bn,b2,q,o);
 initial begin $readmemh("/tmp/w/ins.hex",v); for(i=0;i<N;i=i+1) begin @(negedge clk); if(i>=4) $display("q %0d %0d",q,o);
  sol=v[10*i];xc=v[10*i+1];xe=v[10*i+2];xs=v[10*i+3];xn=v[10*i+4];bc=v[10*i+5];be=v[10*i+6];bs=v[10*i+7];bn=v[10*i+8];b2=v[10*i+9]; end $finish; end
endmodule
