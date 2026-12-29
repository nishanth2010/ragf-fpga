W=$1;H=$2;P=net5_lolv2.bin
verilator --cc --exe --build -O3 -CFLAGS -O2 -Wno-fatal -Wno-lint -Wno-MULTIDRIVEN -Wno-UNOPTFLAT --x-initial 0 --x-assign 0 --top-module ragf4_axis -GW=$W -GH=$H --Mdir v_$W ragf4_axis.v autotab.v autotab_rom.v ragf4.v util.v stage.v guide_exp.v tb5.cpp -o sim > v_$W.log 2>&1
v_$W/sim $W $H 0 $P > src_$W.txt & v_$W/sim $W $H 30 $P > src_${W}_pauses.txt; wait
