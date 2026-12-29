// Conventional stage: z = 2*P*z1 - z2 with 8-bit weights from an exponential table, y += alpha*z.
module pe_conventional #(parameter B=12, Y=16)(
  input clk, input sol, input signed [7:0] xc,xe,xs,xn, input signed [B-1:0] bc,be,bs,bn,b2,
  input signed [Y-1:0] yi, input signed [11:0] alpha, output reg signed [B-1:0] q, output reg signed [Y-1:0] yo);
  function [7:0] T(input [7:0] a); case(a)
    8'd0: T=8'd255;
    8'd1: T=8'd234;
    8'd2: T=8'd214;
    8'd3: T=8'd197;
    8'd4: T=8'd180;
    8'd5: T=8'd165;
    8'd6: T=8'd152;
    8'd7: T=8'd139;
    8'd8: T=8'd128;
    8'd9: T=8'd117;
    8'd10: T=8'd107;
    8'd11: T=8'd98;
    8'd12: T=8'd90;
    8'd13: T=8'd83;
    8'd14: T=8'd76;
    8'd15: T=8'd70;
    8'd16: T=8'd64;
    8'd17: T=8'd58;
    8'd18: T=8'd54;
    8'd19: T=8'd49;
    8'd20: T=8'd45;
    8'd21: T=8'd41;
    8'd22: T=8'd38;
    8'd23: T=8'd35;
    8'd24: T=8'd32;
    8'd25: T=8'd29;
    8'd26: T=8'd27;
    8'd27: T=8'd25;
    8'd28: T=8'd23;
    8'd29: T=8'd21;
    8'd30: T=8'd19;
    8'd31: T=8'd17;
    8'd32: T=8'd16;
    8'd33: T=8'd15;
    8'd34: T=8'd13;
    8'd35: T=8'd12;
    8'd36: T=8'd11;
    8'd37: T=8'd10;
    8'd38: T=8'd9;
    8'd39: T=8'd9;
    8'd40: T=8'd8;
    8'd41: T=8'd7;
    8'd42: T=8'd7;
    8'd43: T=8'd6;
    8'd44: T=8'd6;
    8'd45: T=8'd5;
    8'd46: T=8'd5;
    8'd47: T=8'd4;
    8'd48: T=8'd4;
    8'd49: T=8'd4;
    8'd50: T=8'd3;
    8'd51: T=8'd3;
    8'd52: T=8'd3;
    8'd53: T=8'd3;
    8'd54: T=8'd2;
    8'd55: T=8'd2;
    8'd56: T=8'd2;
    8'd57: T=8'd2;
    8'd58: T=8'd2;
    8'd59: T=8'd2;
    8'd60: T=8'd1;
    8'd61: T=8'd1;
    8'd62: T=8'd1;
    8'd63: T=8'd1;
    8'd64: T=8'd1;
    8'd65: T=8'd1;
    8'd66: T=8'd1;
    8'd67: T=8'd1;
    8'd68: T=8'd1;
    8'd69: T=8'd1;
    8'd70: T=8'd1;
    8'd71: T=8'd1;
    8'd72: T=8'd0;
    8'd73: T=8'd0;
    8'd74: T=8'd0;
    8'd75: T=8'd0;
    default: T=0; endcase endfunction
  function [7:0] ad(input signed [7:0] a,b); reg signed [8:0] d; begin d=a-b; ad=d[8]?-d:d; end endfunction
  reg [7:0] we,ws,wn; reg signed [B:0] ge,gs,gn; reg signed [B+8:0] fe,fs,fn,fw;
  reg signed [B-1:0] c0,p0,c1,p1,c2,p2,q1; reg s0,s1; reg signed [B+10:0] lap; reg signed [Y-1:0] y0,y1,y2,y3,y4; reg signed [B+11:0] m;
  wire signed [B+12:0] t = 512*c2 - 256*p2 - (lap>>>1) + 128; // 2z - L z/2 - z2
  always @(posedge clk) begin
    we<=T(ad(xc,xe)); ws<=T(ad(xc,xs)); wn<=T(ad(xc,xn)); ge<=bc-be; gs<=bc-bs; gn<=bc-bn; c0<=bc;p0<=b2;s0<=sol;y0<=yi;
    fe<=ge*$signed({1'b0,we}); fs<=gs*$signed({1'b0,ws}); fn<=gn*$signed({1'b0,wn}); fw<=fe; c1<=c0;p1<=p0;s1<=s0;y1<=y0;
    lap<=fe+fs+fn-(s1?0:fw); c2<=c1;p2<=p1;y2<=y1;
    q1<=t>>>8; q<=q1; y3<=y2; m<=q1*alpha; y4<=y3; yo<=y4+(m>>>8);
  end
endmodule
