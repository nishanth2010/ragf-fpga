W=$1;H=$2;P=net5_lolv2.bin
verilator --cc --exe --build -O3 -CFLAGS -O2 -Wno-fatal -Wno-lint -Wno-MULTIDRIVEN -Wno-UNOPTFLAT --x-initial 0 --x-assign 0 --top-module ragf4_axis -GW=$W -GH=$H --Mdir w_$W ragf4_axis.v autotab.v autotab_rom.v ragf4.v util.v stage.v guide_exp.v tb4.cpp -o sim > w_$W.log 2>&1
w_$W/sim $W $H 0 $P > srcb_$W.txt & w_$W/sim $W $H 30 $P > srcb_${W}_pauses.txt; wait
