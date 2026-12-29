# Lean version (structure a) system: descriptor-driven DMA, so one register write starts the sampled rows and the image. Images are split in pieces below 2^20 bytes, which also keeps the DMA counters short.
# Complete PYNQ-Z2 system: Zynq PS, one AXI DMA (memory to filter to memory) and the filter. Args: W H FCLK_MHz OUTDIR WORKDIR
lassign $argv W H F OUT WD; set R [file normalize [file dirname [info script]]/..]
create_project -force sys $WD/sys -part xc7z020clg400-1; add_files [glob $R/rtl_half/*.v]; update_compile_order -fileset sources_1
create_bd_design ragf
set ps [create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 ps]
apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 -config {make_external "FIXED_IO, DDR" Master "Disable" Slave "Disable"} $ps
# Board values matter only when booting without the PYNQ image; PYNQ sets up memory and pins itself at boot.
set_property -dict [list CONFIG.PCW_CRYSTAL_PERIPHERAL_FREQMHZ {50} CONFIG.PCW_UIPARAM_DDR_PARTNO {MT41J256M16 RE-125} CONFIG.PCW_UIPARAM_DDR_BUS_WIDTH {16 Bit} CONFIG.PCW_PRESET_BANK1_VOLTAGE {LVCMOS 1.8V} CONFIG.PCW_UART0_PERIPHERAL_ENABLE {1} CONFIG.PCW_UART0_UART0_IO {MIO 14 .. 15} CONFIG.PCW_SD0_PERIPHERAL_ENABLE {1} CONFIG.PCW_SD0_SD0_IO {MIO 40 .. 45} CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ $F CONFIG.PCW_USE_M_AXI_GP0 {1} CONFIG.PCW_USE_S_AXI_HP0 {1} CONFIG.PCW_S_AXI_HP0_DATA_WIDTH {64} CONFIG.PCW_USE_FABRIC_INTERRUPT {1} CONFIG.PCW_IRQ_F2P_INTR {1}] $ps
set dma [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_dma:7.1 dma]
set_property -dict [list CONFIG.c_include_sg {1} CONFIG.c_sg_include_stscntrl_strm {0} CONFIG.c_sg_length_width {20} CONFIG.c_include_mm2s_dre {0} CONFIG.c_include_s2mm_dre {0} CONFIG.c_m_axi_mm2s_data_width {64} CONFIG.c_m_axis_mm2s_tdata_width {32} CONFIG.c_mm2s_burst_size {16} CONFIG.c_m_axi_s2mm_data_width {64} CONFIG.c_s2mm_burst_size {16}] $dma
set f [create_bd_cell -type module -reference ragf4_axis ragf4]; set_property -dict [list CONFIG.W $W CONFIG.H $H CONFIG.K1 4 CONFIG.K2 4 CONFIG.KC 2 CONFIG.CS 4 CONFIG.HC 1] $f
connect_bd_intf_net [get_bd_intf_pins dma/M_AXIS_MM2S] [get_bd_intf_pins ragf4/s_axis]; connect_bd_intf_net [get_bd_intf_pins ragf4/m_axis] [get_bd_intf_pins dma/S_AXIS_S2MM]
foreach s {dma/S_AXI_LITE ragf4/s_axi} { apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config [list Master /ps/M_AXI_GP0 Clk Auto] [get_bd_intf_pins $s] }
apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config [list Master /dma/M_AXI_MM2S Slave /ps/S_AXI_HP0 Clk Auto] [get_bd_intf_pins ps/S_AXI_HP0]
apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config [list Master /dma/M_AXI_S2MM Slave /ps/S_AXI_HP0 Clk Auto] [get_bd_intf_pins dma/M_AXI_S2MM]
apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config [list Master /dma/M_AXI_SG Slave /ps/S_AXI_HP0 Clk Auto] [get_bd_intf_pins dma/M_AXI_SG]
set c [create_bd_cell -type ip -vlnv xilinx.com:ip:xlconcat:2.1 irq]; connect_bd_net [get_bd_pins dma/mm2s_introut] [get_bd_pins irq/In0]; connect_bd_net [get_bd_pins dma/s2mm_introut] [get_bd_pins irq/In1]; connect_bd_net [get_bd_pins irq/dout] [get_bd_pins ps/IRQ_F2P]
assign_bd_address; validate_bd_design; save_bd_design
make_wrapper -files [get_files ragf.bd] -top -import; set_property top ragf_wrapper [current_fileset]; update_compile_order -fileset sources_1
set_property strategy Performance_ExplorePostRoutePhysOpt [get_runs impl_1]
# Aim for 0.3 ns more than the clock needs during placement and routing only; the extra uncertainty is taken away again before the reports.
set fx [open $WD/margin.xdc w]; puts $fx "set_clock_uncertainty -setup 0.3 \[get_clocks clk_fpga_0\]"; close $fx; add_files -fileset constrs_1 $WD/margin.xdc; set_property USED_IN {implementation} [get_files margin.xdc]; set_property PROCESSING_ORDER LATE [get_files margin.xdc]
launch_runs impl_1 -to_step write_bitstream -jobs 3; wait_on_run impl_1; open_run impl_1; set_clock_uncertainty -setup 0 [get_clocks clk_fpga_0]
file mkdir $OUT; report_utilization -file $OUT/util.rpt; report_utilization -hierarchical -hierarchical_depth 3 -file $OUT/hier.rpt; report_timing_summary -max_paths 5 -file $OUT/timing.rpt; report_power -file $OUT/power.rpt; report_route_status -file $OUT/route.rpt; report_drc -file $OUT/drc.rpt
proc extra {} { global OUT; report_power -file $OUT/route_power_default_activity.rpt; report_drc -file $OUT/route_drc.rpt; report_methodology -file $OUT/route_methodology.rpt; report_route_status -file $OUT/route_status.rpt; report_timing -max_paths 3 -input_pins -file $OUT/route_worst_paths.rpt; report_timing -hold -max_paths 3 -file $OUT/route_worst_hold_paths.rpt; write_checkpoint -force $OUT/route.dcp
 set f [open $OUT/placement.csv w]; puts $f "cell,ref,site,bel,rpm_x,rpm_y"; foreach c [get_cells -hier -filter {IS_PRIMITIVE && LOC != ""}] { set s [get_sites [get_property LOC $c]]; puts $f "$c,[get_property REF_NAME $c],$s,[get_property BEL $c],[get_property RPM_X $s],[get_property RPM_Y $s]" }; close $f }
extra
set n ragf7_${W}x${H}; file copy -force [glob $WD/sys/sys.runs/impl_1/*.bit] $R/pynq_half/$n.bit; file copy -force [lindex [glob $WD/sys/sys.gen/sources_1/bd/ragf/hw_handoff/ragf.hwh] 0] $R/pynq_half/$n.hwh
foreach s [get_bd_addr_segs -of [get_bd_addr_spaces ps/Data]] {puts "ADDR $s [get_property OFFSET $s] [get_property RANGE $s]"}
puts "DONE $W $F WNS [get_property SLACK [get_timing_paths -setup]] WHS [get_property SLACK [get_timing_paths -hold]]"
set ws [get_property SLACK [get_timing_paths -setup]]
close_design; open_run synth_1 -name synth_1; report_utilization -file $OUT/synth_utilization.rpt; report_utilization -hierarchical -hierarchical_depth 3 -file $OUT/synth_utilization_by_module.rpt; report_timing_summary -max_paths 5 -file $OUT/synth_timing_summary.rpt
