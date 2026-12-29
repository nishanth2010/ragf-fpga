#!/usr/bin/env python3
"""Test vectors and testbench for the netlist of one generated circuit (u8 input):
    python3 netlist_vectors.py full_hd/mu1_max1/mu1_max1.json
Writes into <folder>/netlist_test: tb_<name>.v, short_in.hex, short_out.hex, whole_rows.hex.
All expected values come from the exact integer model of verify.py, not from a Verilog simulation.
short: the first 48 rows of an image: noise, checkerboard, an edge, two-level noise and worst cases, side by side.
whole: one complete image of pseudo-random pixels and links made in the testbench, then the start of a second one.
       One check value per row. Only this run reaches the lower border and the change between images."""
import json, os, sys
from fractions import Fraction as F
import numpy as np
from verify import frames, integer

IN_ROWS, ROWS2 = 48, 8

TB = r"""// Written by netlist_vectors.py. Checks the netlist (or the source) of @N@ against the exact integer model.
// Plusargs: +whole (one complete image and the start of the next), +pause (random pauses),
//           +flush (only for simulating the SOURCE in a 4-state simulator, whose memories start unknown).
`timescale 1ns/1ps
module tb_@N@;
  localparam W=@W@, H=@H@, WY=@WY@, NIN=@NIN@, NOUT=@NOUT@, R2=@R2@, LAT=@LAT@, FL=@FL@;
  reg clk=0, en=0, first=0; reg [7:0] x=0; reg [3:0] ee=0, es=0; wire first_o; wire [WY-1:0] y;
  @N@ dut(.clk(clk), .en(en), .first(first), .x(x), .e_east(ee), .e_south(es), .first_o(first_o), .y(y));
  always #3.5 clk=~clk;
  reg [15:0] vi[0:NIN-1]; reg [15:0] vo[0:NOUT-1]; reg [31:0] vr[0:H+R2-1];
  reg whole, pause, flush, on, e; reg [31:0] s, r, h; integer i, k, c, row, total, need, bad, badmark, firsten, start, lim;
  initial begin
    whole=$test$plusargs("whole"); pause=$test$plusargs("pause"); flush=$test$plusargs("flush");
    if(whole) $readmemh("whole_rows.hex",vr); else begin $readmemh("short_in.hex",vi); $readmemh("short_out.hex",vo); end
    s=32'h2545F491; r=32'h9E3779B9; h=0; i=0; k=0; c=0; row=0; bad=0; badmark=0; firsten=-1; on=0; start=flush?FL:40;
    total=whole?(H+R2)*W:NOUT; need=0; lim=whole?16*H*W:16*NIN;
    #400;                                              // the global reset of the Xilinx models ends at 100 ns
    while(need<total && lim>0) begin
      @(negedge clk); lim=lim-1;                       // outputs are stable here, new inputs are set here
      r=r^(r<<13); r=r^(r>>17); r=r^(r<<5);
      e=!pause || r[9:8]!=0;
      if(e) begin
        if(first_o!==1'b0) begin                       // also catches an unknown mark
          if(first_o!==1'b1 || need%(W*H)!=0) badmark=badmark+1;
          if(!on) firsten=c-start; on=1; end
        else if(on && need%(W*H)==0) badmark=badmark+1;
        if(on) begin
          if(whole) begin h=h*33+{{(32-WY){1'b0}},y};
            if(need%W==W-1) begin if(h!==vr[row]) begin bad=bad+1; if(bad<=10) $display("row %0d wrong",row); end row=row+1; h=0; end end
          else if(y!==vo[need][WY-1:0]) begin bad=bad+1; if(bad<=10) $display("pixel %0d (row %0d, column %0d): %h, expected %h",need,need/W,need%W,y,vo[need][WY-1:0]); end
          need=need+1; end
        // next input; before the first image: random values without a first mark
        if(c<start) begin first=0; {x,ee,es}=r[31:16]; end
        else begin first=(i%(W*H)==0);
          if(whole) begin s=s^(s<<13); s=s^(s>>17); s=s^(s<<5); x=s[31:24]; ee={s[3]&s[8],s[2:0]}; es={s[7]&s[9],s[6:4]}; end
          else {x,ee,es}=(i<NIN)?vi[i]:16'h0088;
          i=i+1; end
        c=c+1; end
      en=e; end
    $display("RESULT @N@ %0s%0s: %0d of %0d %0s wrong, first-pixel marks wrong %0d, latency %0d (expected %0d): %0s", whole?"whole":"short", pause?" with pauses":"",
      bad, whole?H+R2:NOUT, whole?"rows":"pixels", badmark, firsten, LAT, (bad==0&&badmark==0&&firsten==LAT&&need==total)?"PASS":"FAIL");
    $finish; end
endmodule
"""


def randoms(n):
    s, m, out = 0x2545F491, 0xFFFFFFFF, np.empty(n, np.uint32)
    for i in range(n):
        s ^= (s << 13) & m; s ^= s >> 17; s ^= (s << 5) & m
        out[i] = s
    return out


def main():
    js = sys.argv[1]; d = json.load(open(js)); p, sp, n = d["parameters"], d["spec"], d["spec"]["name"]
    assert (sp["lo"], sp["hi"]) == (0, 255), "u8 input only"
    W, H, K, c0 = p["W"], p["H"], p["K"], d["center"]
    WY = p["BX"] + p["FO"] + 1; mask = (1 << WY) - 1
    out = os.path.join(os.path.dirname(js), "netlist_test"); os.makedirs(out, exist_ok=True)
    rho = F(p["M"], 1 << p["S"]); deep = int(np.ceil(np.log(1e-15) / np.log(float(rho))))
    model = lambda x, e, s: (integer(x[None].astype(int) - c0, e[None].astype(int), s[None].astype(int), p)[0][0] + (c0 << p["FO"])) & mask
    # a row depends on the K rows below it, so the last K+2 rows of a cut image are not compared
    X, E, S, _ = frames(36, IN_ROWS, W // 6, 0, 255, rho, K, deep, False, np.random.default_rng(7))
    pick = [7 * k for k in range(6)]
    x, e, s = (np.concatenate([A[i] for i in pick], 1) for A in (X, E, S))
    rows = IN_ROWS - K - 2
    y = model(x, e, s)[:rows]
    open(f"{out}/short_in.hex", "w").write("\n".join("%04x" % v for v in (x << 8 | e << 4 | s).ravel()) + "\n")
    open(f"{out}/short_out.hex", "w").write("\n".join("%04x" % v for v in y.ravel()) + "\n")
    more = ROWS2 + K + 2
    v = randoms((H + more) * W).reshape(-1, W)
    x, e, s = v >> 24, (v & 7) | ((v >> 3) & (v >> 8) & 1) << 3, ((v >> 4) & 7) | ((v >> 7) & (v >> 9) & 1) << 3
    y = np.concatenate([model(x[:H], e[:H], s[:H]), model(x[H:], e[H:], s[H:])[:ROWS2]]).astype(np.uint64)
    h = np.zeros(len(y), np.uint64)
    for c in range(W):
        h = (h * np.uint64(33) + y[:, c]) & np.uint64(0xFFFFFFFF)
    open(f"{out}/whole_rows.hex", "w").write("\n".join("%08x" % a for a in h) + "\n")
    t = TB
    for k, a in dict(N=n, W=W, H=H, WY=WY, NIN=x.shape[1] * IN_ROWS, NOUT=rows * W, R2=ROWS2, LAT=d["design"]["latency_clocks"], FL=d["design"]["latency_clocks"] + W).items():
        t = t.replace(f"@{k}@", str(a))
    open(f"{out}/tb_{n}.v", "w").write(t)
    print(n, "short", rows, "rows compared; whole", H + ROWS2, "rows")


if __name__ == "__main__":
    main()
