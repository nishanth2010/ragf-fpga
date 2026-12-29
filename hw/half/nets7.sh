#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw; : "${XILINX_VIVADO:?set XILINX_VIVADO to the Vivado folder}"
# nets.sh name block_dir netlist W H NS T vec mode npix skip : mode fast | saif | max | min
V=$XILINX_VIVADO/bin; R=$HW; B=$R/build/half; ulimit -f 6000000
n=$1; F=$B/final/$2; mkdir -p $B/net/$n; cd $B/net/$n; cp $F/$3.v w.v
$V/xvlog -sv w.v > x.log && $V/xvlog $R/half/tb_net6.v $XILINX_VIVADO/data/verilog/src/glbl.v >> x.log || exit 1
G="-generic_top W=$4 -generic_top H=$5 -generic_top NS=$6 -generic_top T=$7 -timescale 1ns/1ps"; P="-testplusarg d=$R/build/half/$8 -testplusarg npix=${10}"
case $9 in
 fast) $V/xelab -L unisims_ver -L secureip $G -O3 -debug off tb glbl -s s > e.log && nice -n 5 $V/xsim s -R -log run.log $P > run.out;;
 saif) $V/xelab -L unisims_ver -L secureip $G -debug typical tb glbl -s s > e.log && T=$7 SKIP=${11} WIN=7680 TAG=net nice -n 5 $V/xsim s -tclbatch $R/half/saif.tcl -log run.log $P > run.out;;
 max|min) cp $F/route_timesim.sdf w.sdf; $V/xelab --$9delay -pulse_r 0 -pulse_e 0 -sdf$9 /tb/d=w.sdf -L simprims_ver -L secureip $G -debug typical tb glbl -s s > e.log && nice -n 5 $V/xsim s -R -log run.log $P > run.out;;
esac
