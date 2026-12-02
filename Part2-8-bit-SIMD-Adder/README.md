# Part II: SIMD-reconfigurable 8-bit adder

`SIMD_MODE = 0` gives one 8-bit adder and `SIMD_MODE = 1` gives two separate 4-bit adders. The netlists use the cells and the adder of Part I (`cells.cir`, `cla.cir`), so keep the Part I folder next to this one.

| Question | Files |
|---|---|
| Q1 (SIMD adder from two 4-bit adders) | `NGSPICE/Pre_layout/simd.cir` (SIMD adder, gating cell, plain 8-bit adder), `NGSPICE/Post_layout/simd_function.cir`, `MAGIC/Full_Layout/simd8.mag`, `MAGIC/Intermediate_Blocks/adder4.mag` |
| Q2 (carry-gating cell) | `MAGIC/Intermediate_Blocks/gating.mag`, `MAGIC/Logic_Gates/inv_x2.mag`, `NGSPICE/Intermediate_Blocks/gating_check.cir` |
| Q3 (worst-case delay, both modes) | `NGSPICE/Post_layout/worst_delay.cir`, `NGSPICE/Intermediate_Blocks/part1_vector_check.cir` (the slowest dual-mode input on the Part I adder alone) |
| Q4(a) (delay penalty) | `NGSPICE/Post_layout/delay_penalty.cir`, plain adder in `MAGIC/Full_Layout/adder8.mag` |
| Q4(b) (power penalty) | `NGSPICE/Post_layout/power_penalty.cir` |
| Q4(c) (EDP) | Calculated from the delays of Q4(a) and the powers of Q4(b), shown in the report |

The extracted netlists are `simd8_ext.cir` and `adder8_ext.cir` in `NGSPICE/Post_layout`, and `gating_ext.cir` and `adder4_ext.cir` in `NGSPICE/Intermediate_Blocks`. Plots are in `NGSPICE/plots`, layout screenshots and the floor plan in `MAGIC/screenshots`.
