# Let the pipeline fill, record switching activity for a window of clocks, then finish the run. Progress goes to a small file.
proc note {s} { set f [open progress_$::env(TAG).txt a]; puts $f "[clock format [clock seconds] -format %H:%M:%S] $s"; close $f }
file delete progress_$::env(TAG).txt; set T $::env(T); note start
run [expr {$::env(SKIP)*$T}] ns; note "pipeline full"
if {[catch { set top [current_scope]; current_scope d; open_saif activity_$::env(TAG).saif; log_saif [get_objects -r *]; note "recording [llength [get_objects -r *]] signals"
  run [expr {$::env(WIN)*$T}] ns; close_saif; current_scope $top; note "activity saved" } e]} { note "recording failed: $e" }
while 1 { set a [current_time]; run [expr {5000*$T}] ns; note "time [current_time], frame position n=[get_value -radix unsigned n], wrong=[get_value -radix unsigned bad]"; if {[current_time]==$a} break }
exit
