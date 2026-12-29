#!/bin/bash
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd); HW=$ROOT/hw
# lock.sh W H images : tested and generated image path in lockstep (Verilator)
H=$HW; T=$HW/build/lock$1; mkdir -p $T; cd $T
G="-GW=$1 -GH=$2 -GBY=12 -GBC=11 -GK1=4 -GK2=4 -GKC=2 -GCS=4 -GHC=1 --top-module ragf4 -Wno-fatal -Wno-lint -O3 --x-initial 0 -CFLAGS -O2"
verilator --cc --build $G --prefix Vold --Mdir o $H/rtl_half/{util,guide_exp,stage,ragf4}.v > o.log 2>&1 || { tail o.log; exit 1; }
verilator --cc --build $G --prefix Vnew --Mdir n $H/rtl_gen/{util,guide_exp,lumapass,rg_core,ragf4}.v $H/rtl_gen/$1x$2/*.v > n.log 2>&1 || { tail n.log; exit 1; }
VI=$(verilator -V | grep "VERILATOR_ROOT *=" | head -1 | awk '{print $3}'); 
c++ -O2 -DW=$1 -DH=$2 -I$VI/include -I$VI/include/vltstd -Io -In $H/half_gen/lock.cpp o/Vold__ALL.a n/Vnew__ALL.a $VI/include/verilated.cpp $VI/include/verilated_threads.cpp -lpthread -o lock && for s in 1 2 3 4; do nice ./lock $3 $s & done; wait
