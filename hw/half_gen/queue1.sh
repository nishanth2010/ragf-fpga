#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw; : "${XILINX_VIVADO:?set XILINX_VIVADO to the Vivado folder}"
H=$HW; B=$H/build/gen; R=$H/ragfgen/route.sh; cd $B
while [ $(free -m | awk 'NR==2{print $7}') -lt 9000 ]; do sleep 30; done
[ -e b_1920.finished ] || { nice $XILINX_VIVADO/bin/vivado -mode batch -nojournal -log $B/b_1920.log -source $H/half_gen/flow.tcl -tclargs 1920 1080 7.0 $B/final_1920 4 4 2 4 1 > /dev/null; grep -q "^DONE" b_1920.log && touch b_1920.finished; }
$R mu1_max1_interval "--rho 1/2 --error 1 --stages 13 --fraction-bits 2 --guard-bits 0 --words interval"
$R mu1_max4_interval "--rho 1/2 --error 4 --stages 10 --fraction-bits 0 --guard-bits 0 --words interval"
$R mu6_rms1_interval "--rho 3/4 --error 1 --norm rms --stages 17 --fraction-bits 4 --guard-bits 1 --words interval"
$R mu1_rms1 "--mu 1 --error 1 --norm rms"
$R mu6_max4 "--mu 6 --error 4"
$R mu6_max1 "--mu 6 --error 1"
