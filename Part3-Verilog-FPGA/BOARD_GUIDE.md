# Part III.2: both circuits on the FPGA board

Board: RealDigital Boolean, XC7S50-CSGA324, 100 MHz clock. Vivado runs on Windows or Linux, not on a Mac, so these steps run on a Windows/Linux machine.

**What has been checked:** both designs pass in simulation (`tb_fpga_tops`, run by `Verilog/scripts/run_tests.sh`), meet timing in Vivado and work on the board. The versions with the 7-segment displays and the HDMI waveforms are in `Verilog/board_hdmi/`; they use the same switches, buttons, LEDs and probe pins.

## Before you start: what to check on your board

- **Probe pins (GPIO header):** the four probe outputs are on FPGA pins **B13, E12, A13 and C14**, the same header pins the lab's reference project for this board uses. Find them by the labels printed next to the GPIO header, and clip the probe's ground to a **GND** pin of the same header.
- **Jumper J13:** set it to **JTAG**, so the design loads over USB.

## Build and load

1. Copy the whole `Part3-Verilog-FPGA` folder to the PC, and connect the board's **PROG UART** micro-USB port.
2. Vivado must be installed (the free edition includes the XC7S50).
3. Open the Vivado Tcl shell (or a terminal with Vivado on its path) and go to `Verilog/scripts`.
4. Build the Part I design (the finished bitstreams are already in `Vivado_Results/`, so this step can be skipped):

```bash
vivado -mode batch -source build_hdmi.tcl -tclargs fpga_cla4_hdmi_top
```

5. Load it onto the board:

```bash
vivado -mode batch -source program.tcl -tclargs fpga_cla4_hdmi_top
```

6. Do the same for Part II, using `fpga_simd_hdmi_top` in place of `fpga_cla4_hdmi_top`.

The versions with LEDs and probe outputs only are `fpga_cla4_top` and `fpga_simd_top`. Build them with `build.tcl`.

Each build writes its bitstream and reports to `Vivado_Results/<top>/`. The design is lost at power off, so load it again each time.

## How to use the board

All four designs use the same controls.

| Control | What it does |
|---|---|
| `btn[3]` | Next mode: manual → directed → sweep → manual |
| `btn[2]` | Clock speed: 1 MHz (for the probe outputs) or about 3 Hz (to follow the LEDs by eye) |
| `btn[0]` | Hold for cin = 1 (manual mode) |
| `btn[1]` | Toggles simd_mode (Part II, manual mode) |
| `led[12]` / `led[13]` | On in directed mode / sweep mode. Both off = manual |
| `led[14]` | On = slow clock |
| `led[15]` | **Error light.** Turns on and stays on if any answer is wrong (directed and sweep modes). Changing mode clears it |

| Design | Switches in manual mode | Answer on the LEDs |
|---|---|---|
| Part I, `fpga_cla4_top` | `sw[3:0]` = a, `sw[7:4]` = b | `led[3:0]` = sum, `led[4]` = cout |
| Part II, `fpga_simd_top` | `sw[7:0]` = a, `sw[15:8]` = b | `led[7:0]` = sum, `led[8]` = cout0, `led[9]` = cout1, `led[10]` = simd_mode |

## Probe outputs

| GPIO pin | Signal |
|---|---|
| B13 | `probe[0]`, the trigger: high while vector 0 of the list is applied |
| E12 | `probe[1]` (chosen by `sw[15:14]`, tables below) |
| A13 | `probe[2]` |
| C14 | `probe[3]` |
| any GND pin of the header | common ground (always connect it) |

The signals are 3.3 V logic. With a two-channel oscilloscope, put channel 1 on B13 as the trigger and channel 2 on the signal of interest.

`sw[15:14]` choose what E12, A13 and C14 show. They work in all modes for Part I, and in directed and sweep modes for Part II. Part II's manual mode needs those switches for b, so it always shows the first row.

**Part I, `fpga_cla4_top`:**

| `sw[15:14]` | E12 | A13 | C14 | Use it for |
|---|---|---|---|---|
| 00 | cin | sum[3] | cout | Handout vector |
| 01 | a[1] | sum[3] | sum[2] | Slowest input changes |
| 10 | adder clock | cin | sum[0] | 2-clock latency |
| 11 | sum[0] | sum[1] | sum[2] | Sum bits |

**Part II, `fpga_simd_top`:**

| `sw[15:14]` | E12 | A13 | C14 | Use it for |
|---|---|---|---|---|
| 00 | simd_mode | cout0 | cin1 | Gating cell |
| 01 | cin | sum[3] | cout0 | Low lane |
| 10 | sum[4] | sum[7] | cout1 | High lane |
| 11 | adder clock | cin | sum[0] | 2-clock latency |

## Test scenarios

**Part I**

| # | Mode and switches | What to do | What you should see |
|---|---|---|---|
| 1 | Manual, slow not needed | Set a few additions on the switches, such as 5 + 1, 7 + 1, 15 + 0 with `btn[0]` | The right sum on the LEDs |
| 2 | Directed, `sw[15:14]` = 00 | Monitor or oscilloscope, 1 MHz | Vectors 0–3 are 15 + 0 with cin toggling: sum[3] and cout flip with cin, two clocks later |
| 3 | Directed, `sw[15:14]` = 01 | Monitor or oscilloscope | Vectors 4–5 are 5 + 1 → 7 + 1: a[1] rises, and sum[3] rises two clocks later |
| 4 | Directed, `sw[15:14]` = 10 | Monitor or oscilloscope | Each answer appears 2 adder-clock rising edges after its input |
| 5 | Sweep | Leave it for a few seconds | All 512 inputs run about 2,000 times a second. `led[15]` stays off |

**Part II**

| # | Mode and switches | What to do | What you should see |
|---|---|---|---|
| 6 | Manual | a = FF, b = 00, hold `btn[0]`, press `btn[1]` to change mode | `simd_mode` = 0: sum = 00, cout1 = 1. `simd_mode` = 1: sum = F0, cout0 = 1, cout1 = 0. |
| 7 | Directed, `sw[15:14]` = 00 | Monitor or oscilloscope, trigger on B13 | In the 8-bit half, cin1 pulses with the carry. In the dual-mode half (simd_mode high), cin1 stays low although cout0 still pulses. **This is the key result** |
| 8 | Directed, `sw[15:14]` = 10 | Monitor or oscilloscope | sum[7] and cout1 behave differently between the two halves |
| 9 | Sweep | Leave it for a few seconds | All 262,144 inputs, both modes, about 4 times a second. `led[15]` stays off |

## What this can and can't show

- **It proves the logic works on real hardware,** including every input combination, checked against a separate model on the chip.
- **It doesn't reproduce the 180 nm delays.** The FPGA maps the gates into its own lookup tables, so its delays have nothing to do with the MAGIC layout. Quote the ngspice numbers for circuit speed, and the Vivado timing report only for the FPGA.
- **The clock is deliberately slow.** At 1 MHz, the results are stable long before the next edge. The delay you see from clock edge to output is the FPGA's, not the adder's.

## Files

| File | What it is |
|---|---|
| `Verilog/board/fpga_cla4_top.v`, `fpga_simd_top.v` | Board top modules: the input choice, self-check, LEDs and probe outputs |
| `Verilog/board/board_ctrl.v` | Clock divider and buttons, shared by all designs |
| `Verilog/board_hdmi/fpga_cla4_hdmi_top.v`, `fpga_simd_hdmi_top.v` | The same top modules with the 7-segment displays and HDMI |
| `Verilog/board_hdmi/seg7_display.v` | 7-segment displays |
| `Verilog/board_hdmi/hdmi_roll_scope.v`, `hdmi_tx.v`, `tmds_enc.v` | Waveform recorder and HDMI output |
| `Verilog/constraints/boolean_board.xdc`, `boolean_hdmi.xdc` | Pin assignments, from RealDigital's master file |
| `Verilog/scripts/build.tcl`, `build_hdmi.tcl`, `program.tcl` | Vivado scripts |

Sources: [Boolean board page](https://www.realdigital.org/hardware/boolean), [master constraints file](https://www.realdigital.org/downloads/8d5c167add28c014173edcf51db78bb9.txt), [reference manual](https://www.realdigital.org/doc/02013cd17602c8af749f00561f88ae21) and [schematic](https://www.realdigital.org/downloads/63f9a8205ebd9c2e8c2d265ad25097dc.pdf).
