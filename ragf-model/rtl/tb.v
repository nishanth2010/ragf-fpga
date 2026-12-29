module tb; parameter N=20000; reg clk=0; always #5 clk=~clk;
 reg signed [15:0] v[0:10*N-1]; reg sol; reg signed [7:0] xc,xe,xs,xn; reg signed [11:0] bc,be,bs,bn,b2; wire signed [11:0] q; integer i;
 pe_clenshaw u(clk,sol,xc,xe,xs,xn,bc,be,bs,bn,b2,q);
 initial begin $readmemh("/tmp/w/in.hex",v); for(i=0;i<N;i=i+1) begin @(negedge clk);
  if(i>=3) $display("%0d",q);
  sol=v[10*i];xc=v[10*i+1];xe=v[10*i+2];xs=v[10*i+3];xn=v[10*i+4];bc=v[10*i+5];be=v[10*i+6];bs=v[10*i+7];bn=v[10*i+8];b2=v[10*i+9]; end $finish; end
endmodule
