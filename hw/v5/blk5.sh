#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw; : "${XILINX_VIVADO:?set XILINX_VIVADO to the Vivado folder}"
# blocks with every netlist: full HD at 7 ns, the others at 10 ns; started when the system builds are over
H=$HW; B=$H/build/v5; cd $B
for a in "160 80 7" "1920 1080 7" "1280 720 10" "600 400 10"; do set -- $a; nice -n 5 $XILINX_VIVADO/bin/vivado -mode batch -nojournal -log $B/b_$1.log -source $H/v5/flow5.tcl -tclargs $1 $2 $3 $B/final/block_$1x$2 > /dev/null; done; touch $B/blk.finished
