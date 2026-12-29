#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw
# sim.sh W H vectors : whole wrapper with the generated filters, the same test files and the same test bench as the circuit tested on the board, without and with pauses
cd $HW/half_gen; B=../build/gen; V=../build/half/$3; NS=$((16#$(tail -n 2 $V.c | head -1)))
for s in 0 1; do iverilog -g2012 -DRG_CHECK -s tb -Ptb.W=$1 -Ptb.H=$2 -Ptb.NS=$NS -Ptb.STALL=$s -Ptb.K1=4 -Ptb.K2=4 -Ptb.KC=2 -Ptb.CS=4 -Ptb.HC=1 -o $B/s$3_$s ../half/tb_axis4.v ../rtl_gen/*.v ../rtl_gen/$1x$2/*.v && nice vvp $B/s$3_$s +d=$V > $B/sim_$3_$s.log 2>&1 & done; wait; tail -n 4 $B/sim_$3_*.log
