// The complete version 4 block (table maker + filter + AXI) with its own clock buffer, for stand-alone synthesis and routing.
module top4 #(parameter W=1920,H=1080,K1=4,K2=4,KC=4,CS=2,HC=0)(input clk,rstn, input [31:0] sd, input sv, output sr, output [31:0] md, output mv,ml, input mr, input [12:0] aw, input av, input [31:0] wd, output wr, input [12:0] ar, input rv, output [31:0] rd, output rdv);
  wire c; BUFG b(.I(clk),.O(c));
  ragf4_axis #(W,H,K1,K2,KC,CS,HC) d(.aclk(c),.aresetn(rstn),.s_axis_tdata(sd),.s_axis_tvalid(sv),.s_axis_tready(sr),.s_axis_tlast(1'b0),.s_axis_tkeep(4'hf),.m_axis_tdata(md),.m_axis_tvalid(mv),.m_axis_tready(mr),.m_axis_tlast(ml),.m_axis_tkeep(),
    .s_axi_awaddr(aw),.s_axi_awvalid(av),.s_axi_awready(wr),.s_axi_wdata(wd),.s_axi_wstrb(4'hf),.s_axi_wvalid(av),.s_axi_wready(),.s_axi_bresp(),.s_axi_bvalid(),.s_axi_bready(1'b1),.s_axi_araddr(ar),.s_axi_arvalid(rv),.s_axi_arready(),.s_axi_rdata(rd),.s_axi_rresp(),.s_axi_rvalid(rdv),.s_axi_rready(1'b1));
endmodule
