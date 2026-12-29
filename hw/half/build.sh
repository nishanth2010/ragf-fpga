#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw; : "${XILINX_VIVADO:?set XILINX_VIVADO to the Vivado folder}"
# build.sh W H PERIOD name K1 K2 KC CS HC : block after placement and routing
H=$HW; B=$H/build/half; cd $B
nice $XILINX_VIVADO/bin/vivado -mode batch -nojournal -log $B/b_$4.log -source $H/half/flow.tcl -tclargs $1 $2 $3 $B/final/$4 $5 $6 $7 $8 $9 > /dev/null; grep -q "^DONE" $B/b_$4.log && touch $B/b_$4.finished
