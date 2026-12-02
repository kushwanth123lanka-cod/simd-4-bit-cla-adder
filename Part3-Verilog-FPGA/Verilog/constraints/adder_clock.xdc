## Clock for the adder-only post-layout runs (cla4_reg and simd_adder8_reg).
## 40 ns = 25 MHz, the same period the testbenches use. No pin locations are given:
## this build is only for the timing simulation, not for loading onto the board
## (the board build is scripts/build.tcl). Vivado picks the pins itself.
create_clock -period 40.000 -name clk [get_ports clk]
