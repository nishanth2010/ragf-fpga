# Synthesis, placement and routing of the complete lean version with every report and netlist kept. Args: W H PERIOD OUT
lassign $argv W H PER OUT K1 K2 KC CS HC; set R [file normalize [file dirname [info script]]/..]; file mkdir $OUT; set_param general.maxThreads 4
read_verilog [concat [glob $R/rtl_gen/*.v] [glob $R/rtl_gen/${W}x${H}/*.v] $R/half/top4.v]
synth_design -top top4 -part xc7z020clg400-1 -mode out_of_context -generic W=$W -generic H=$H -generic K1=$K1 -generic K2=$K2 -generic KC=$KC -generic CS=$CS -generic HC=$HC
create_clock -name clk -period $PER [get_ports clk]
proc rep {d} { global OUT; report_utilization -file $OUT/${d}_utilization.rpt; report_utilization -hierarchical -file $OUT/${d}_utilization_by_module.rpt; report_timing_summary -max_paths 10 -file $OUT/${d}_timing_summary.rpt; report_power -file $OUT/${d}_power_default_activity.rpt }
rep synth; write_checkpoint -force $OUT/synth.dcp; write_verilog -force -mode funcsim $OUT/synth_funcsim.v
puts "SYNTH WNS [get_property SLACK [get_timing_paths -setup]]"
opt_design; place_design; phys_opt_design; route_design
rep route; report_route_status -file $OUT/route_status.rpt; report_drc -file $OUT/route_drc.rpt; report_methodology -file $OUT/route_methodology.rpt; report_clock_utilization -file $OUT/route_clock.rpt; report_timing -max_paths 3 -input_pins -file $OUT/route_worst_paths.rpt; report_timing -hold -max_paths 3 -file $OUT/route_worst_hold_paths.rpt; report_ram_utilization -file $OUT/route_ram.rpt
write_checkpoint -force $OUT/route.dcp; write_verilog -force -mode funcsim $OUT/route_funcsim.v; write_verilog -force -mode timesim -sdf_anno true -sdf_file route_timesim.sdf $OUT/route_timesim.v; write_sdf -force $OUT/route_timesim.sdf
set f [open $OUT/placement.csv w]; puts $f "cell,ref,site,bel,rpm_x,rpm_y"; foreach c [get_cells -hier -filter {IS_PRIMITIVE && LOC != ""}] { set s [get_sites [get_property LOC $c]]; puts $f "$c,[get_property REF_NAME $c],$s,[get_property BEL $c],[get_property RPM_X $s],[get_property RPM_Y $s]" }; close $f
set f [open $OUT/sites.csv w]; puts $f "site,type,rpm_x,rpm_y"; foreach s [get_sites -filter {SITE_TYPE =~ SLICE* || SITE_TYPE =~ RAMB36* || SITE_TYPE =~ DSP48*}] { puts $f "$s,[get_property SITE_TYPE $s],[get_property RPM_X $s],[get_property RPM_Y $s]" }; close $f
puts "DONE $W $PER WNS [get_property SLACK [get_timing_paths -setup]] WHS [get_property SLACK [get_timing_paths -hold]]"
