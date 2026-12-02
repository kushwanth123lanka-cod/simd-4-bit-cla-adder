# Loads a built design onto the board over USB (it is lost at power off). From this folder (Verilog/scripts):
#   vivado -mode batch -source program.tcl -tclargs fpga_cla4_hdmi_top
#   the argument can be any of the four designs in Vivado_Results
set top [lindex $argv 0]
open_hw_manager
connect_hw_server
open_hw_target
set dev [lindex [get_hw_devices xc7s50*] 0]
current_hw_device $dev
set_property PROGRAM.FILE ../../Vivado_Results/$top/$top.bit $dev
program_hw_devices $dev
puts "Programmed $top"
close_hw_manager
