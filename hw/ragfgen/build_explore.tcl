# Vivado out-of-context build of one generated circuit:
#   vivado -mode batch -source build.tcl -tclargs <folder> <name> <clock period in ns>
lassign $argv dir name period
read_verilog [list $dir/$name.v $dir/rg_core.v]
synth_design -top $name -part xc7z020clg400-1 -mode out_of_context
create_clock -name clk -period $period [get_ports clk]
report_utilization -file $dir/${name}_synth_utilization.rpt
set_param general.maxThreads 4
opt_design -directive Explore; place_design -directive Explore; phys_opt_design -directive AggressiveExplore; route_design -directive Explore; phys_opt_design -directive AggressiveExplore
report_utilization -file $dir/${name}_utilization.rpt
report_timing_summary -file $dir/${name}_timing.rpt
report_route_status -file $dir/${name}_route.rpt
write_checkpoint -force $dir/${name}_route.dcp; write_verilog -force -mode funcsim $dir/${name}_netlist.v
puts "RESULT $name setup slack [get_property SLACK [get_timing_paths -setup]] hold slack [get_property SLACK [get_timing_paths -hold]]"
