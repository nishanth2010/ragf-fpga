#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw
# sim.sh W H pitch K1 K2 KC CS HC [stall list] : test files, compile, run without and with pauses (HC=1: colour pass with rho 1/2)
cd $HW/half; B=../build/half; mkdir -p $B; n=$1_$4$5$6$7$8
nice python3 vec_axis.py $1 $2 $3 v$n $4 $5 $6 $7 $8 | tail -1; NS=$((16#$(tail -n 2 $B/v$n.c | head -1)))
for s in ${9:-0 1}; do iverilog -g2012 -s tb -Ptb.W=$1 -Ptb.H=$2 -Ptb.NS=$NS -Ptb.STALL=$s -Ptb.K1=$4 -Ptb.K2=$5 -Ptb.KC=$6 -Ptb.CS=$7 -Ptb.HC=$8 -o $B/s${n}_$s tb_axis4.v ../rtl_half/*.v && nice vvp $B/s${n}_$s +d=$B/v$n > $B/sim_${n}_$s.log 2>&1 & done; wait; grep -h "RESULT\|pixel\|TIME" $B/sim_${n}_*.log | grep -v WARN
