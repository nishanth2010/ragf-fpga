W=$1;H=$2;mkdir -p s$W;cp *.v s$W/;cd s$W
yowasp-yosys -l y.log -p "read_verilog -sv util.v stage.v guide_exp.v ragf4.v autotab_rom.v autotab.v ragf4_axis.v; chparam -set W $W -set H $H ragf4_axis; synth_xilinx -family xc7 -top ragf4_axis -flatten; tee -o stat.txt stat -tech xilinx; write_verilog -noattr net.v" > y.out 2>&1; echo $W $?
