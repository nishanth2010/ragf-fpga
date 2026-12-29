# Same build as build.tcl, then the netlist for simulation:
#   vivado -mode batch -source netlist.tcl -tclargs <folder> <name> <clock period in ns>
# Writes <folder>/netlist_test/<name>_synth.v (after synthesis) and <name>_routed.v (after routing), and a checkpoint.
lassign $argv dir name period
read_verilog [list $dir/$name.v $dir/rg_core.v]
synth_design -top $name -part xc7z020clg400-1 -mode out_of_context
create_clock -name clk -period $period [get_ports clk]
write_verilog -force -mode funcsim $dir/netlist_test/${name}_synth.v
opt_design; place_design; phys_opt_design; route_design
write_checkpoint -force $dir/netlist_test/${name}_routed.dcp
write_verilog -force -mode funcsim $dir/netlist_test/${name}_routed.v
puts "RESULT $name setup slack [get_property SLACK [get_timing_paths -setup]] hold slack [get_property SLACK [get_timing_paths -hold]]"
