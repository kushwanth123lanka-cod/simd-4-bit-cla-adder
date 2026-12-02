# VLSI Design Course Project: 4-bit CLA Adder, SIMD 8-bit Adder and FPGA

Kushwanth Lanka, 2025102072

The project has three parts: a registered 4-bit carry look-ahead adder in 180 nm CMOS (Part I), a SIMD-reconfigurable 8-bit adder made from two of them (Part II), and both circuits in Verilog on an FPGA board (Part III).

## Folders

| Path | Contents |
|---|---|
| `Kushwanth_Lanka_2025102072.pdf` | **The project report** (28 pages): Part I (page 2), Part II (page 14), Part III (page 19), netlists and HDL code (page 27) |
| `Part1-4-bit-CLA-Adder/` | MAGIC layouts, ngspice netlists and test benches, plots and screenshots |
| `Part2-8-bit-SIMD-Adder/` | The same for the SIMD adder, the carry-gating cell and the plain 8-bit adder it is compared with |
| `Part3-Verilog-FPGA/` | Verilog code, testbenches, Vivado results and bitstreams, photos of the working hardware |
| `Course_project.pdf` | The project handout |

Parts I and II are arranged the same way:

```
Part1-4-bit-CLA-Adder/
├── MAGIC/
│   ├── Logic_Gates/           inverter, NAND2, NOR2, AOI21, OAI21, XOR2, XNOR2
│   ├── D_Flip_Flop/           TSPC flip-flop (Part I only)
│   ├── Intermediate_Blocks/   P/G, carry and sum blocks, 4-bit adder
│   ├── Full_Layout/           the complete circuit
│   └── screenshots/
├── NGSPICE/
│   ├── Logic_Gates/           cell library, cell tests, extracted cells
│   ├── D_Flip_Flop/           setup, hold and clock-to-Q tests (Part I only)
│   ├── Intermediate_Blocks/   block tests, schematic against layout
│   ├── Pre_layout/            schematic netlists and simulations
│   ├── Post_layout/           extracted netlists and simulations
│   └── plots/
└── Technology_Files/          TSMC_180nm.txt, SCN6M_DEEP.09.tech27
```

Each part has its own README that says which file answers which question of the handout.

## Main results (post-layout, VDD = 1.8 V)

| Part I: 4-bit adder | Value |
|---|---|
| Flip-flop tcq / tsu / th | 137.1 / 77.9 / 21.3 ps |
| Worst adder delay, over every input change | 709.1 ps |
| fmax = 1 / (tcq + tpd + tsu) | 1.082 GHz |
| Complete circuit, fastest working clock | 1.000 GHz |
| Adder power at fmax, and PDP | 1.452 mW, 1.029 pJ |
| Complete layout | 1116 × 732 λ, 6,617 µm², 352 transistors |

| Part II: 8-bit adder | Value |
|---|---|
| Worst delay: 8-bit mode / dual 4-bit mode / plain 8-bit adder | 1098.0 / 708.9 / 1029.5 ps |
| Delay penalty of the gating cell | 10.63 % |
| Power penalty in 8-bit mode | 1.85 % |
| EDP change | +24.66 % |
| Layout | 1816 × 436 λ, 6,413 µm², 404 transistors, same outline as the plain adder |

| Part III: Verilog and FPGA | Value |
|---|---|
| Simulation checks | 265,397 checks, 0 failed |
| Board | RealDigital Boolean (Spartan-7 XC7S50), 100 MHz |
| Part I design | 1,611 LUTs, 427 flip-flops |
| Part II design | 2,035 LUTs, 525 flip-flops |

All layouts have 0 DRC errors.

## How to run

**ngspice:** go to the folder of the test bench first, because the include paths are relative.

```bash
cd Part1-4-bit-CLA-Adder/NGSPICE/Post_layout
ngspice q9_own_worst.cir
```

**MAGIC:** go to the folder of the layout. The smaller cells are found by themselves.

```bash
cd Part1-4-bit-CLA-Adder/MAGIC/Full_Layout
magic -T ../../Technology_Files/SCN6M_DEEP.09.tech27 full
```

**Verilog:** all testbenches, with Icarus Verilog.

```bash
sh Part3-Verilog-FPGA/Verilog/scripts/run_tests.sh
```

The FPGA board steps are in `Part3-Verilog-FPGA/BOARD_GUIDE.md`.
