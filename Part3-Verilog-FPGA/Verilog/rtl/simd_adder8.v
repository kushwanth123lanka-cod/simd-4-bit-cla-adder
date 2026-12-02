// =============================================================================
// simd_adder8.v  --  8-bit SIMD-reconfigurable adder built from two cla4
// VLSI Design Course Project, Part III.1 (IIIT Hyderabad, Monsoon 2026)
//
//   a[3:0] b[3:0] cin                 a[7:4] b[7:4]
//        |    |    |                       |    |
//      +-------------+   cout0   +----+  +-------------+
//      |    CLA0     |---------->|gate|->|    CLA1     |---> cout1
//      | (low nibble)|           +----+  |(high nibble)|
//      +-------------+             ^     +-------------+
//             |                    |  cin1     |
//          sum[3:0]           simd_mode    sum[7:4]
//
// Carry-gating cell (the only extra logic compared to a plain 8-bit adder):
//      cin1 = cout0 AND (NOT simd_mode)
// It is written gate by gate with the same structure as GATING in
// Part2-8-bit-SIMD-Adder/NGSPICE/Pre_layout/simd.cir: XI (inverter), XN (NAND2), XO (inverter x2).
//
//   simd_mode = 0 : 8-bit mode. cin1 = cout0, so the carry out of the low
//                   nibble flows into the high nibble:
//                   {cout1, sum} = a + b + cin
//   simd_mode = 1 : dual 4-bit mode. cin1 is forced to 0, so the two nibbles
//                   are two independent 4-bit adders:
//                   {cout0, sum[3:0]} = a[3:0] + b[3:0] + cin
//                   {cout1, sum[7:4]} = a[7:4] + b[7:4] + 0
//
// cout0 and cout1 are both brought out so that each 4-bit lane has its own
// carry/overflow flag in dual mode. In 8-bit mode, cout1 is the 8-bit carry.
// =============================================================================
`timescale 1ns / 1ps

module simd_adder8 (
    input  wire [7:0] a,
    input  wire [7:0] b,
    input  wire       cin,        // carry in to CLA0 (bit 0)
    input  wire       simd_mode,  // 0 = one 8-bit add, 1 = two 4-bit adds
    output wire [7:0] sum,
    output wire       cout0,      // carry out of CLA0 (low nibble)
    output wire       cout1,      // carry out of CLA1 (high nibble / 8-bit)
    output wire       cin1        // carry in to CLA1, after the gating cell
);                                // (brought out so the FPGA can probe it)

    wire sb, x;                   // inside the gating cell

    // ---------------- CLA0 : low nibble, bits [3:0] -------------------------
    cla4 CLA0 (
        .a    (a[3:0]),
        .b    (b[3:0]),
        .cin  (cin),
        .sum  (sum[3:0]),
        .cout (cout0)
    );

    // ---------------- Carry-gating cell -------------------------------------
    assign sb   = ~simd_mode;            // XI: inverter
    assign x    = ~(sb & cout0);         // XN: NAND2, c4 next to the output
    assign cin1 = ~x;                    // XO: inverter x2

    // ---------------- CLA1 : high nibble, bits [7:4] ------------------------
    cla4 CLA1 (
        .a    (a[7:4]),
        .b    (b[7:4]),
        .cin  (cin1),
        .sum  (sum[7:4]),
        .cout (cout1)
    );

endmodule
