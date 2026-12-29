#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw; : "${XILINX_VIVADO:?set XILINX_VIVADO to the Vivado folder}"
# Simulations of version 5 after synthesis and routing: netsims.sh func | delay | act
V=$XILINX_VIVADO/bin; R=$HW; B=$R/build/v5; P=python3; cd $R/v5
case $1 in
func) [ -e $B/x720.c ] || nice $P vec_axis.py 1280 720 32 x720; [ -e $B/x1080.c ] || nice $P vec_axis.py 1920 1080 64 x1080
  ns() { $P -c "print(int(open('$B/$1.c').read().split()[5837],16))"; }
  bash nets5.sh synth_600 block_600x400 synth_funcsim 600 400 $(ns x600) 10.0 x600 fast 240000 &
  bash nets5.sh route_600 block_600x400 route_funcsim 600 400 $(ns x600) 10.0 x600 fast 240000 & wait
  bash nets5.sh route_720_activity block_1280x720 route_funcsim 1280 720 $(ns x720) 10.0 x720 saif 128000 $(( $(ns x720)+99000+90000 )) &
  bash nets5.sh route_1080_activity block_1920x1080 route_funcsim 1920 1080 $(ns x1080) 7.0 x1080 saif 192000 445000 & wait;;
delay) F=$B/final/block_160x80; mkdir -p $B/sdf; cat > $B/sdf/f.tcl <<T
open_checkpoint $F/route.dcp
write_verilog -force -mode timesim -sdf_anno false $B/sdf/t.v
write_sdf -force $B/sdf/slow.sdf
write_sdf -force -process_corner fast $B/sdf/fast.sdf
T
  cd $B/sdf; $V/vivado -mode batch -nojournal -log f.log -source f.tcl > /dev/null
  for c in slow fast; do D=$B/net/pd_$c; mkdir -p $D; cd $D; $P $R/half/wire_delays.py $B/sdf/t.v $B/sdf/$c.sdf a.v a.sdf top4 > prep.log 2>&1 && $P $R/half/path_delays.py a.v a.sdf w.v w.sdf >> prep.log 2>&1
    sed 's/parameter W=600,H=400,NS=120000; parameter real T=10.0/parameter W=160,H=80,NS=12800; parameter real T=7.0/' $R/v5/tb_net5.v > tb.v
    $V/xvlog -sv w.v > x.log && $V/xvlog tb.v $XILINX_VIVADO/data/verilog/src/glbl.v >> x.log
    for m in $([ $c = slow ] && echo max min || echo min); do $V/xelab --${m}delay -pulse_r 0 -pulse_e 0 -sdf$m /tb/d=w.sdf -L simprims_ver -L secureip -timescale 1ns/1ps -debug off tb glbl -s s$m -log e_$m.log > e_$m.out 2>&1
      echo "$c $m successful $(grep -c 'annotation was successful' e_$m.log) skipped $(grep -c 'will be skipped' e_$m.log)" >> $B/net/delays_loaded.txt
      grep -q 'annotation was successful' e_$m.log && ! grep -q 'will be skipped' e_$m.log && nice $V/xsim s$m -R -log run_$m.log -testplusarg d=$B/x160b -testplusarg npix=12800 > run_$m.out 2>&1 & done; wait; done;;
esac
echo x > $B/netsims_$1.finished
