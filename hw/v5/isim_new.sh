#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw
# version 5 sources with version 5's own trained numbers (y160, y600), Icarus Verilog, without and with pauses
cd $HW/v5; B=../build/v5
r() { NS=$((16#$(tail -n 2 $B/$1.c | head -1))); iverilog -g2012 -s tb -Ptb.W=$2 -Ptb.H=$3 -Ptb.NS=$NS -Ptb.STALL=$4 -o $B/i$1_$4 tb_axis4.v ../rtl_v5/*.v && nice vvp $B/i$1_$4 +d=$B/$1 > $B/i$1_stall$4.log 2>&1; }
r y160 160 80 0; r y160 160 80 1; r y600 600 400 1; echo x > $B/isim_new.finished
