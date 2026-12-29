// Behavioural block-RAM primitives for post-synthesis simulation: read-first or write-first-free use, no output register, no cascade, no reset.
module bram_core #(parameter [16383:0] INI=0, parameter [2047:0] INP=0, parameter AW=14, NB=2, RA=0,WA=0,RB=0,WB=0, SDP=0)(input ca,cb,ea,eb, input [AW-1:0] aa,ab, input [NB*8-1:0] da,db, input [NB-1:0] pa,pb, input [NB-1:0] wa, input [2*NB-1:0] wb,
  output reg [NB*8-1:0] qa=0,qb=0, output reg [NB-1:0] qpa=0,qpb=0);
  reg [8:0] m[0:(1<<(AW-3))-1]; integer i,k; initial for(k=0;k<(1<<(AW-3));k=k+1) m[k]=(AW==14)?{INP[k%2048],INI[(k%2048)*8+:8]}:9'd0;
  localparam FW=2*NB;                                  // bytes in simple dual-port mode at full width
  function integer nby(input integer w); nby=(w<9)?1:w/9; endfunction
  function [7:0] sub(input [7:0] d, input [2:0] b, input integer w); sub=w==1?{7'b0,d[b]}:w==2?{6'b0,d[{b[2:1],1'b0}+:2]}:w==4?{4'b0,d[{b[2],2'b0}+:4]}:d; endfunction
  generate if(SDP) begin                                // port A reads, port B writes, {B,A} data
    localparam LR=$clog2(nby(RA)), LW=$clog2(nby(WB)); wire [AW-4:0] ra=(aa[AW-1:3]>>LR)<<LR, wr=(ab[AW-1:3]>>LW)<<LW;
    wire [FW*8-1:0] D={db,da}; wire [FW-1:0] P={pb,pa};
    always @(posedge ca) if(ea) for(i=0;i<nby(RA);i=i+1) if(i<NB) {qpa[i],qa[8*i+:8]}<=m[ra+i[AW-4:0]]; else {qpb[i-NB],qb[8*(i-NB)+:8]}<=m[ra+i[AW-4:0]];
    genvar g; for(g=0;g<nby(WB);g=g+1) begin:w always @(posedge cb) if(eb&&wb[g]) m[wr+g]<={P[g],D[8*g+:8]}; end
  end else begin
    localparam LA=$clog2(nby(RA)),LB=$clog2(nby(RB)),MA=$clog2(nby(WA)),MB=$clog2(nby(WB));
    wire [AW-4:0] ra=(aa[AW-1:3]>>LA)<<LA, rb=(ab[AW-1:3]>>LB)<<LB, xa=(aa[AW-1:3]>>MA)<<MA, xb=(ab[AW-1:3]>>MB)<<MB;
    integer j,l;
    always @(posedge ca) if(ea) begin
      if(RA>=9) begin for(i=0;i<nby(RA);i=i+1) {qpa[i],qa[8*i+:8]}<=m[ra+i[AW-4:0]]; end else if(RA!=0) qa[7:0]<=sub(m[ra][7:0],aa[2:0],RA);
    end
    genvar g; if(WA>=9) begin for(g=0;g<nby(WA);g=g+1) begin:w always @(posedge ca) if(ea&&wa[g]) m[xa+g]<={pa[g],da[8*g+:8]}; end end
    else if(WA==4) begin always @(posedge ca) if(ea&&wa[0]) m[xa][{aa[2],2'b0}+:4]<=da[3:0]; end
    else if(WA==2) begin always @(posedge ca) if(ea&&wa[0]) m[xa][{aa[2:1],1'b0}+:2]<=da[1:0]; end
    else if(WA==1) begin always @(posedge ca) if(ea&&wa[0]) m[xa][aa[2:0]]<=da[0]; end
    always @(posedge cb) if(eb) begin
      if(RB>=9) begin for(k=0;k<nby(RB);k=k+1) {qpb[k],qb[8*k+:8]}<=m[rb+k[AW-4:0]]; end else if(RB!=0) qb[7:0]<=sub(m[rb][7:0],ab[2:0],RB);
      if(WB!=0&&(|wb)) begin $display("port B write not modelled"); $finish; end end
  end endgenerate
endmodule
module RAMB18E1 #(parameter [255:0] INIT_00=0,INIT_01=0,INIT_02=0,INIT_03=0,INIT_04=0,INIT_05=0,INIT_06=0,INIT_07=0,INIT_08=0,INIT_09=0,INIT_0A=0,INIT_0B=0,INIT_0C=0,INIT_0D=0,INIT_0E=0,INIT_0F=0,INIT_10=0,INIT_11=0,INIT_12=0,INIT_13=0,INIT_14=0,INIT_15=0,INIT_16=0,INIT_17=0,INIT_18=0,INIT_19=0,INIT_1A=0,INIT_1B=0,INIT_1C=0,INIT_1D=0,INIT_1E=0,INIT_1F=0,INIT_20=0,INIT_21=0,INIT_22=0,INIT_23=0,INIT_24=0,INIT_25=0,INIT_26=0,INIT_27=0,INIT_28=0,INIT_29=0,INIT_2A=0,INIT_2B=0,INIT_2C=0,INIT_2D=0,INIT_2E=0,INIT_2F=0,INIT_30=0,INIT_31=0,INIT_32=0,INIT_33=0,INIT_34=0,INIT_35=0,INIT_36=0,INIT_37=0,INIT_38=0,INIT_39=0,INIT_3A=0,INIT_3B=0,INIT_3C=0,INIT_3D=0,INIT_3E=0,INIT_3F=0,INITP_00=0,INITP_01=0,INITP_02=0,INITP_03=0,INITP_04=0,INITP_05=0,INITP_06=0,INITP_07=0, parameter DOA_REG=0,DOB_REG=0,RAM_MODE="TDP",RAM_EXTENSION_A="NONE",RAM_EXTENSION_B="NONE",READ_WIDTH_A=0,READ_WIDTH_B=0,WRITE_WIDTH_A=0,WRITE_WIDTH_B=0,WRITE_MODE_A="",WRITE_MODE_B="",SRVAL_A=0,SRVAL_B=0)(
 input CLKARDCLK,CLKBWRCLK,ENARDEN,ENBWREN,REGCEAREGCE,REGCEB,RSTRAMARSTRAM,RSTRAMB,RSTREGARSTREG,RSTREGB, input [13:0] ADDRARDADDR,ADDRBWRADDR, input [15:0] DIADI,DIBDI, input [1:0] DIPADIP,DIPBDIP, input [1:0] WEA, input [3:0] WEBWE,
 output [15:0] DOADO,DOBDO, output [1:0] DOPADOP,DOPBDOP);
 initial if(DOA_REG||DOB_REG||RAM_EXTENSION_A!="NONE"||RAM_EXTENSION_B!="NONE") begin $display("mode not modelled"); $finish; end
 bram_core #({INIT_3F,INIT_3E,INIT_3D,INIT_3C,INIT_3B,INIT_3A,INIT_39,INIT_38,INIT_37,INIT_36,INIT_35,INIT_34,INIT_33,INIT_32,INIT_31,INIT_30,INIT_2F,INIT_2E,INIT_2D,INIT_2C,INIT_2B,INIT_2A,INIT_29,INIT_28,INIT_27,INIT_26,INIT_25,INIT_24,INIT_23,INIT_22,INIT_21,INIT_20,INIT_1F,INIT_1E,INIT_1D,INIT_1C,INIT_1B,INIT_1A,INIT_19,INIT_18,INIT_17,INIT_16,INIT_15,INIT_14,INIT_13,INIT_12,INIT_11,INIT_10,INIT_0F,INIT_0E,INIT_0D,INIT_0C,INIT_0B,INIT_0A,INIT_09,INIT_08,INIT_07,INIT_06,INIT_05,INIT_04,INIT_03,INIT_02,INIT_01,INIT_00},{INITP_07,INITP_06,INITP_05,INITP_04,INITP_03,INITP_02,INITP_01,INITP_00},14,2,READ_WIDTH_A,WRITE_WIDTH_A,READ_WIDTH_B,WRITE_WIDTH_B,RAM_MODE=="SDP") u(CLKARDCLK,CLKBWRCLK,ENARDEN,ENBWREN,ADDRARDADDR[13:0],ADDRBWRADDR[13:0],DIADI,DIBDI,DIPADIP,DIPBDIP,WEA,WEBWE,DOADO,DOBDO,DOPADOP,DOPBDOP);
endmodule
module RAMB36E1 #(parameter DOA_REG=0,DOB_REG=0,RAM_MODE="TDP",RAM_EXTENSION_A="NONE",RAM_EXTENSION_B="NONE",READ_WIDTH_A=0,READ_WIDTH_B=0,WRITE_WIDTH_A=0,WRITE_WIDTH_B=0,WRITE_MODE_A="",WRITE_MODE_B="",SRVAL_A=0,SRVAL_B=0)(
 input CLKARDCLK,CLKBWRCLK,ENARDEN,ENBWREN,REGCEAREGCE,REGCEB,RSTRAMARSTRAM,RSTRAMB,RSTREGARSTREG,RSTREGB, input [15:0] ADDRARDADDR,ADDRBWRADDR, input [31:0] DIADI,DIBDI, input [3:0] DIPADIP,DIPBDIP, input [3:0] WEA, input [7:0] WEBWE,
 output [31:0] DOADO,DOBDO, output [3:0] DOPADOP,DOPBDOP);
 initial if(DOA_REG||DOB_REG||RAM_EXTENSION_A!="NONE"||RAM_EXTENSION_B!="NONE") begin $display("mode not modelled"); $finish; end
 bram_core #(16384'd0,2048'd0,15,4,READ_WIDTH_A,WRITE_WIDTH_A,READ_WIDTH_B,WRITE_WIDTH_B,RAM_MODE=="SDP") u(CLKARDCLK,CLKBWRCLK,ENARDEN,ENBWREN,ADDRARDADDR[14:0],ADDRBWRADDR[14:0],DIADI,DIBDI,DIPADIP,DIPBDIP,WEA,WEBWE,DOADO,DOBDO,DOPADOP,DOPBDOP);
endmodule
