# Part III: Verilog and FPGA

| Path | Contents |
|---|---|
| `Verilog/rtl/` | The adders. `cla4.v` has one `assign` per gate of the Part I netlist, with the same node names, and never uses `a + b`. `cla4_reg.v` adds the input and output flip-flops. `simd_adder8.v` is two `cla4` and the carry-gating cell, and `simd_adder8_reg.v` adds its flip-flops |
| `Verilog/tb/` | Self-checking testbenches. The test vectors are explained in `TEST_VECTORS.md` |
| `Verilog/board/` | Top modules for the board with LEDs and probe outputs, clock and button control |
| `Verilog/board_hdmi/` | **The designs shown in the report:** the same adders and control, plus the 7-segment displays and the waveforms on an HDMI monitor |
| `Verilog/constraints/` | Pin and clock constraints |
| `Verilog/scripts/` | `run_tests.sh` (all simulations), Vivado scripts to build, load and time the designs |
| `Verilog/sim_logs/` | Simulation logs |
| `Verilog/results/` | Simulation waveforms with notes |
| `Vivado_Results/` | One folder per board design with its bitstream and its timing, utilization and DRC reports. `post_layout/` has the results of the post-layout timing simulation, `screenshots/` the Vivado windows |
| `Hardware_Captures/` | Photos of the board and the HDMI monitor for Part I and Part II |
| `BOARD_GUIDE.md` | How to build, load and use the designs on the board, with the test scenarios |

## Simulation (III.1)

| Testbench | What it checks | Result |
|---|---|---|
| `tb_cla4` | Important vectors, all 512 inputs (combinational and clocked), the internal carry signals | 1,550 checks pass |
| `tb_simd_adder8` | Important vectors, all 262,144 inputs in both modes | 262,163 checks pass |
| `tb_fpga_tops` | Both board top modules: modes, buttons, on-chip self-check, LEDs, probe outputs | 1,684 checks pass |
| `tb_post_cla4`, `tb_post_simd8` in Vivado | RTL, post-synthesis and post-layout timing simulation | 520 / 520 and 4,112 / 4,112 in all three |

## Hardware (III.2)

Both designs in `Verilog/board_hdmi/` were built in Vivado 2019.2 and run on the RealDigital Boolean board:

| Design | LUTs | Flip-flops | Worst setup slack | Worst hold slack |
|---|---|---|---|---|
| `fpga_cla4_hdmi_top` (Part I) | 1,611 | 427 | 0.000 ns | +0.076 ns |
| `fpga_simd_hdmi_top` (Part II) | 2,035 | 525 | +0.520 ns | +0.045 ns |

The inputs are on the left 7-segment display, the sum is on the right display and the LEDs, and the waveforms of both parts are on the HDMI monitor. As an extra check, the lab oscilloscope (Keysight EDUX1052A) was connected to header pins B13 (trigger) and E12 (`simd_mode`) for Part II.
