#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw
# structure (b'): full systems, and blocks for netlist simulation, power and delay simulation
H=$HW; B=$H/build/half; cd $B
b() { [ -e $B/b_block_$1x$2.finished ] || bash $H/half/build.sh $1 $2 $3 block_$1x$2 4 4 2 4 1; }
s() { [ -e $B/s_$1.finished ] || nice bash $H/half/sys.sh $1 $2 $3; }
s 1920 1080 142.857; b 600 400 10; b 1280 720 10; b 160 80 7; s 1280 720 100; s 600 400 100; touch $B/all.finished
