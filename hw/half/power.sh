#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw; : "${XILINX_VIVADO:?set XILINX_VIVADO to the Vivado folder}"
R=$HW; B=$R/build/half; cd $B
for s in 720:1280x720 1080:1920x1080; do n=${s%%:*}; d=block_${s##*:}; python3 $R/half/fix_saif.py net/route_${n}_activity/activity_net.saif net/route_${n}_activity/fixed.saif
 nice $XILINX_VIVADO/bin/vivado -mode batch -nojournal -log $B/power_$n.log -source $R/half/power7.tcl -tclargs $d $B/net/route_${n}_activity/fixed.saif route_power_simulated_activity > /dev/null; done; echo x > $B/power.finished
