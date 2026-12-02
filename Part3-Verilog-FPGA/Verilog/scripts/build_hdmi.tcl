# Builds an FPGA design with the HDMI waveform display. Run from this folder (Verilog/scripts):
#   vivado -mode batch -source build_hdmi.tcl -tclargs fpga_cla4_hdmi_top
#   vivado -mode batch -source build_hdmi.tcl -tclargs fpga_simd_hdmi_top
set top [lindex $argv 0]
if {$top ne "fpga_cla4_hdmi_top" && $top ne "fpga_simd_hdmi_top"} {
    error "Give fpga_cla4_hdmi_top or fpga_simd_hdmi_top as the argument"
}
set out ../../Vivado_Results/$top
file mkdir $out

read_verilog {../board/board_ctrl.v ../board_hdmi/hdmi_roll_scope.v ../board_hdmi/tmds_enc.v ../board_hdmi/hdmi_tx.v ../board_hdmi/seg7_display.v}
if {$top eq "fpga_cla4_hdmi_top"} {
    read_verilog {../rtl/cla4.v ../rtl/cla4_reg.v ../board_hdmi/fpga_cla4_hdmi_top.v}
} else {
    read_verilog {../rtl/cla4.v ../rtl/simd_adder8.v ../rtl/simd_adder8_reg.v ../board_hdmi/fpga_simd_hdmi_top.v}
}
read_xdc ../constraints/boolean_hdmi.xdc

synth_design -top $top -part xc7s50csga324-1
opt_design
if {$top eq "fpga_cla4_hdmi_top"} {
    # The default run misses setup by 0.045 ns in the clock divider; Explore meets it
    place_design -directive Explore
    phys_opt_design
    route_design -directive Explore
} else {
    place_design
    route_design
}

write_bitstream -force $out/$top.bit
puts "Done: $out/$top.bit"
report_timing_summary -file $out/timing_$top.txt
report_utilization -file $out/utilization_$top.txt
report_drc -file $out/drc_$top.txt
puts "WNS = [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]] ns"
puts "WHS = [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -hold]] ns"
