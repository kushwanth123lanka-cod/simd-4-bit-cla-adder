# Part I: 4-bit CLA adder

Paths are inside this folder. The plots have the same question number in their names (`NGSPICE/plots/Q9_...`).

| Question | Files |
|---|---|
| Q1, Q2 (structure, sizing) | `NGSPICE/Logic_Gates/cells.cir` (all gates and the flip-flop), `NGSPICE/Pre_layout/cla.cir` (P/G block, carry block, sum block, adder) |
| Q3 (each block works) | `NGSPICE/Logic_Gates/test_cells.cir`, `NGSPICE/D_Flip_Flop/test_dff.cir`, `NGSPICE/Pre_layout/test_cla.cir` (all 512 inputs) |
| Q4 (setup, hold, clock-to-Q) | `NGSPICE/D_Flip_Flop/dff_setup_hold.cir` (schematic), `dff_setup_hold_ext.cir` (layout) |
| Q5 (block layouts, compared with the schematic) | Layouts in `MAGIC/Logic_Gates`, `MAGIC/D_Flip_Flop` and `MAGIC/Intermediate_Blocks`; `NGSPICE/Logic_Gates/compare_cells_layout.cir`, `NGSPICE/D_Flip_Flop/compare_dff_layout.cir`, `NGSPICE/Intermediate_Blocks/verify_pg4.cir`, `verify_cla4.cir`, `verify_sum4.cir` |
| Q6 (full circuit, schematic) | `NGSPICE/Pre_layout/full_circuit.cir` |
| Q7 (floor plan) | `MAGIC/screenshots/Q7_floorplan.png`, `Q7_full_floorplan.png` |
| Q8 (full layout) | `MAGIC/Full_Layout/full.mag`, `MAGIC/Intermediate_Blocks/adder4.mag`, `NGSPICE/Post_layout/full_circuit_layout.cir`, `verify_adder4.cir` |
| Q9 (worst-case delay) | `NGSPICE/Post_layout/cla_delay_layout.cir` (handout's vector), `q9_own_worst.cir` (my critical path), `gpath_delay_layout.cir` (generate path); `NGSPICE/Pre_layout/cla_delay.cir` (schematic) |
| Q10 (maximum clock) | `NGSPICE/Post_layout/full_circuit_layout.cir`, with the clock period `T` set to 1000 ps (works) and 998 ps (fails) |
| Q11 (power) | `NGSPICE/Post_layout/power_adder_layout.cir`, `power_full_layout.cir`, `undervolt_plots.cir` (voltage scaling plots); `NGSPICE/Pre_layout/power_adder_schematic.cir`, `power_full_schematic.cir` |

- Files ending in `_ext.cir` are the netlists extracted from the MAGIC layouts.
- `.ext` and `.spice` files next to each `.mag` are MAGIC's extraction output.
- The models and the MAGIC technology file are in `Technology_Files/`.
