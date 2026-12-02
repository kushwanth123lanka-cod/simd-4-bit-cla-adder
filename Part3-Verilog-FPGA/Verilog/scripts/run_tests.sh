#!/bin/sh
# run_tests.sh -- compile and run all Part III testbenches with Icarus Verilog.
# Usage:   sh run_tests.sh        (works from any folder)
# The logs go to ../sim_logs. Exit status is 0 only if every testbench
# reports "ALL TESTS PASSED".

cd "$(dirname "$0")/../sim_logs" || exit 1
status=0

run_tb () {
    tb=$1; shift
    echo ">>> iverilog -g2005 -Wall -o $tb.vvp $* ../tb/$tb.v"
    iverilog -g2005 -Wall -o "$tb.vvp" "$@" "../tb/$tb.v" || { status=1; return; }
    echo ">>> vvp $tb.vvp"
    vvp "$tb.vvp" | tee "$tb.log"
    grep -q "RESULT: ALL TESTS PASSED" "$tb.log" || status=1
    echo
}

RTL=../rtl
BOARD=../board

run_tb tb_cla4        $RTL/cla4.v $RTL/cla4_reg.v
run_tb tb_simd_adder8 $RTL/cla4.v $RTL/simd_adder8.v
run_tb tb_fpga_tops   $RTL/cla4.v $RTL/cla4_reg.v $RTL/simd_adder8.v $RTL/simd_adder8_reg.v \
                      $BOARD/board_ctrl.v $BOARD/fpga_cla4_top.v $BOARD/fpga_simd_top.v

if [ $status -eq 0 ]; then
    echo "All testbenches PASSED. Waveforms: sim_logs/tb_cla4.vcd, sim_logs/tb_simd_adder8.vcd"
else
    echo "At least one testbench FAILED (see the .log files in sim_logs)."
fi
exit $status
