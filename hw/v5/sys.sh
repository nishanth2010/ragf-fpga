#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw; : "${XILINX_VIVADO:?set XILINX_VIVADO to the Vivado folder}"
# sys.sh W H MHz
V=$XILINX_VIVADO/bin/vivado; H=$HW; B=$HW/build/v5; mkdir -p $B/w$1; cd $B
$V -mode batch -nojournal -log $B/s_$1.log -source $H/v5/system5.tcl -tclargs $1 $2 $3 $B/system_$1x$2 $B/w$1 > /dev/null 2>&1; echo x > $B/s_$1.finished
