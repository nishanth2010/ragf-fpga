#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw; : "${XILINX_VIVADO:?set XILINX_VIVADO to the Vivado folder}"
# route.sh name "ragfgen options" : writes the filter at 1920x1080, checks a small copy in simulation, then places and routes it (7 ns, xc7z020)
G=$HW/ragfgen; B=$HW/build/route; P=python3; cd $G; n=$1
[ -e $B/$n/$n.finished ] && exit; mkdir -p $B/$n/small
$P ragfgen.py $2 --name $n --out $B/$n > $B/$n/design.txt || exit 1
$P small.py $B/$n $n 64 48 $B/$n/small || exit 1; $P verify.py $B/$n/small/$n.json --rtl > $B/$n/check.txt 2>&1
while [ $(free -m | awk 'NR==2{print $7}') -lt 9000 ]; do sleep 30; done
cd $B/$n; nice $XILINX_VIVADO/bin/vivado -mode batch -nojournal -log $B/$n/$n.log -source ${3:-$G/build2.tcl} -tclargs $B/$n $n 7.0 > /dev/null
grep -q "^RESULT" $n.log && touch $n.finished; echo "$(date +%T) $n $(grep -h '^RESULT\|^ERROR' $n.log | head -3)" >> $B/log.txt
