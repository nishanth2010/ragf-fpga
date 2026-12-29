#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw
# structure (b') with its final trained numbers: source simulation, then after synthesis and after routing, with recorded activity at 720p and 1080p, then delays
R=$HW; B=$R/build/half; P=python3; cd $R/half; N=lean_lol_4424h_s0
v() { [ -e $B/$4.c ] || nice $P newnet.py vec_axis.py $N $1 $2 $3 $4 4 4 2 4 1 >> $B/vectors.log 2>&1; }
v 160 80 8 f160; v 600 400 16 f600; v 1280 720 32 f720; v 1920 1080 64 f1080
ns() { $P -c "print(int(open('$B/$1.c').read().split()[4900],16))"; }
for a in "f160 160 80 0" "f160 160 80 1" "f600 600 400 1"; do set -- $a; iverilog -g2012 -s tb -Ptb.W=$2 -Ptb.H=$3 -Ptb.NS=$(ns $1) -Ptb.STALL=$4 -Ptb.K1=4 -Ptb.K2=4 -Ptb.KC=2 -Ptb.CS=4 -Ptb.HC=1 -o $B/i$1_$4 tb_axis4.v ../rtl_half/*.v && nice vvp $B/i$1_$4 +d=$B/$1 > $B/source_$1_stall$4.log 2>&1 & done
bash nets7.sh synth_600 block_600x400 synth_funcsim 600 400 $(ns f600) 10.0 f600 fast 240000 & bash nets7.sh route_600 block_600x400 route_funcsim 600 400 $(ns f600) 10.0 f600 fast 240000 & 
for s in "720 1280 720 10.0 128000 60000" "1080 1920 1080 7.0 192000 80000"; do set -- $s; bash nets7.sh route_$1_activity block_$2x$3 route_funcsim $2 $3 $(ns f$1) $4 f$1 saif $5 $(( $(ns f$1)+23000+$6 )) & ( until grep -q RESULT $B/net/route_$1_activity/run.log 2>/dev/null; do sleep 20; done; echo done > $B/net/route_$1_activity/seen ) & done
until [ -e $B/net/route_720_activity/seen ] && [ -e $B/net/route_1080_activity/seen ] && grep -q RESULT $B/net/synth_600/run.log && grep -q RESULT $B/net/route_600/run.log; do sleep 30; done
bash power.sh; echo x > $B/netsims.finished
