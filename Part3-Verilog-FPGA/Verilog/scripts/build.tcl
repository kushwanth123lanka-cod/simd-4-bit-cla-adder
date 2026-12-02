# Builds one FPGA design with Vivado. Run from this folder (Verilog/scripts):
#   vivado -mode batch -source build.tcl -tclargs fpga_cla4_top
#   vivado -mode batch -source build.tcl -tclargs fpga_simd_top
# Output: Vivado_Results/<top>/<top>.bit, plus timing, utilization and adder-path reports
set top [lindex $argv 0]
if {$top ne "fpga_cla4_top" && $top ne "fpga_simd_top"} {
    error "Give fpga_cla4_top or fpga_simd_top as the argument"
}
set out ../../Vivado_Results/$top
file mkdir $out

read_verilog ../board/board_ctrl.v
if {$top eq "fpga_cla4_top"} {
    read_verilog {../rtl/cla4.v ../rtl/cla4_reg.v ../board/fpga_cla4_top.v}
} else {
    read_verilog {../rtl/cla4.v ../rtl/simd_adder8.v ../rtl/simd_adder8_reg.v ../board/fpga_simd_top.v}
}
read_xdc ../constraints/boolean_board.xdc

synth_design -top $top -part xc7s50csga324-1
opt_design
place_design
route_design

write_bitstream -force $out/$top.bit
puts "Done: $out/$top.bit"

# Reports for the write-up. The bitstream is already saved if one of these complains.
report_timing_summary -file $out/timing_$top.txt
report_utilization -file $out/utilization_$top.txt
report_drc -file $out/drc_$top.txt
catch {report_timing -max_paths 1 -from [get_cells -hier -filter {NAME =~ *a_q_reg*}] -file $out/adder_path_$top.txt}
