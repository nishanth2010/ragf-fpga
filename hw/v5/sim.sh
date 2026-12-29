#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw; : "${XILINX_VIVADO:?set XILINX_VIVADO to the Vivado folder}"
# sim.sh name tb W H NS vec [STALL] : behavioural simulation of the version 5 sources in the Vivado simulator
V=$XILINX_VIVADO/bin; R=$HW; mkdir -p $R/build/v5/sim_$1; cd $R/build/v5/sim_$1
$V/xvlog -sv --relax $R/rtl_v5/*.v $R/v5/$2.v > x.log || { grep ERROR x.log; exit 1; }
G="-generic_top W=$3 -generic_top NS=$5"; [ $2 = tb_axis4 ] && G="$G -generic_top H=$4 -generic_top STALL=${7:-1}"
$V/xelab --relax $G -O3 -debug off tb -s s > e.log || { grep ERROR e.log; exit 1; }
$V/xsim s -R -log run.log -testplusarg d=$R/build/v5/$6 > run.out; grep RESULT run.log
