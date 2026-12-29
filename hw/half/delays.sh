#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw; : "${XILINX_VIVADO:?set XILINX_VIVADO to the Vivado folder}"
# structure (b'), routed 160x80 build, whole frame with cell and wire delays: slow chip longest and shortest, fast chip shortest, 7 ns clock
V=$XILINX_VIVADO/bin; R=$HW; B=$R/build/half; P=python3; F=$B/final/block_160x80; X=$B/f160
NS=$($P -c "print(int(open('$X.c').read().split()[4900],16))"); mkdir -p $B/sdf; cd $B/sdf
cat > f.tcl <<T
open_checkpoint $F/route.dcp
write_verilog -force -mode timesim -sdf_anno false $B/sdf/t.v
write_sdf -force $B/sdf/slow.sdf
write_sdf -force -process_corner fast $B/sdf/fast.sdf
T
[ -e $B/sdf/fast.sdf ] || $V/vivado -mode batch -nojournal -log f.log -source f.tcl > /dev/null
for c in slow fast; do D=$B/net/pd_$c; mkdir -p $D; cd $D; $P $R/half/wire_delays.py $B/sdf/t.v $B/sdf/$c.sdf a.v a.sdf top4 > prep.log 2>&1 && $P $R/half/path_delays.py a.v a.sdf w.v w.sdf >> prep.log 2>&1
  sed "s/parameter W=600,H=400,NS=120000; parameter real T=10.0/parameter W=160,H=80,NS=$NS; parameter real T=7.0/" $R/half/tb_net6.v > tb.v; grep -q 'W=160' tb.v || exit 1
  $V/xvlog -sv w.v > x.log && $V/xvlog tb.v $XILINX_VIVADO/data/verilog/src/glbl.v >> x.log
  for m in $([ $c = slow ] && echo max min || echo min); do $V/xelab --${m}delay -pulse_r 0 -pulse_e 0 -sdf$m /tb/d=w.sdf -L simprims_ver -L secureip -timescale 1ns/1ps -debug off tb glbl -s s$m -log e_$m.log > e_$m.out 2>&1
    echo "$c $m successful $(grep -c 'annotation was successful' e_$m.log) skipped $(grep -c 'will be skipped' e_$m.log)" >> $B/net/delays_loaded.txt
    grep -q 'annotation was successful' e_$m.log && ! grep -q 'will be skipped' e_$m.log && nice $V/xsim s$m -R -log run_$m.log -testplusarg d=$X -testplusarg npix=12800 > run_$m.out 2>&1 & done; wait; done; echo x > $B/delays.finished
