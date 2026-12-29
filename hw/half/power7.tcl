# Power of the routed image path from recorded switching activity. Args: design_folder activity.saif out_name
lassign $argv d saif out; set R [file normalize [file dirname [info script]]/..]; set F $R/build/half/final/$d
open_checkpoint $F/route.dcp; reset_switching_activity -all; read_saif -strip_path tb/d -out_file $F/${out}_unmatched.txt $saif
report_power -hierarchical_depth 4 -file $F/$out.rpt; puts "POWER $out [get_property TOTAL_POWER [current_design]]"
