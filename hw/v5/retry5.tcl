# Place and route the synthesised full system again with other settings until timing is met. Args: OUT(folder with route.dcp) name
lassign $argv OUT n; set R [file normalize [file dirname [info script]]/..]; set_param general.maxThreads 4
foreach d {ExtraTimingOpt ExtraNetDelay_high AltSpreadLogic_high Explore} {
 open_checkpoint $OUT/route.dcp; route_design -unroute; place_design -unplace; place_design -directive $d; phys_opt_design -directive AggressiveExplore; route_design -directive AggressiveExplore -tns_cleanup; phys_opt_design -directive AggressiveExplore
 set ws [get_property SLACK [get_timing_paths -setup]]; set wh [get_property SLACK [get_timing_paths -hold]]; puts "TRY $d WNS $ws WHS $wh"
 if {$ws>=0 && $wh>=0} { report_utilization -file $OUT/util.rpt; report_utilization -hierarchical -hierarchical_depth 3 -file $OUT/hier.rpt; report_timing_summary -max_paths 5 -file $OUT/timing.rpt; report_power -file $OUT/power.rpt; report_route_status -file $OUT/route.rpt; report_drc -file $OUT/drc.rpt; report_methodology -file $OUT/route_methodology.rpt; report_timing -max_paths 3 -input_pins -file $OUT/route_worst_paths.rpt; report_timing -hold -max_paths 3 -file $OUT/route_worst_hold_paths.rpt
  write_checkpoint -force $OUT/route_met.dcp; write_bitstream -force $R/pynq_v5/$n.bit
  set f [open $OUT/placement.csv w]; puts $f "cell,ref,site,bel,rpm_x,rpm_y"; foreach c [get_cells -hier -filter {IS_PRIMITIVE && LOC != ""}] { set s [get_sites [get_property LOC $c]]; puts $f "$c,[get_property REF_NAME $c],$s,[get_property BEL $c],[get_property RPM_X $s],[get_property RPM_Y $s]" }; close $f
  puts "DONE retry $d WNS $ws WHS $wh"; break }
 close_design }
