// =============================================================================
// cla4.v  --  4-bit Carry Look-Ahead (CLA) adder, behavioural Verilog
// VLSI Design Course Project, Part III.1 (IIIT Hyderabad, Monsoon 2026)
//
// This models the same circuit as my Part I ngspice netlist (NGSPICE/Pre_layout/cla.cir).
// There is one assign per gate, with the same net names, and the comment on
// each line gives the matching SPICE instance. It is NOT "sum = a + b".
//
// The three blocks of Fig. 1(ii) of the handout:
//
//      a, b, cin --> [ P/G block ] --> [ Carry look-ahead ] --> [ Sum block ]
//
//   1. P/G block : p_i  = a_i XOR b_i      used only by the sum block
//                  gb_i = (a_i . b_i)'     inverted generate (NAND2)
//                  tb_i = (a_i + b_i)'     inverted transmit (NOR2)
//
//      The carries use t = a + b instead of p = a XOR b. This is safe because
//      the two differ only when a = b = 1, and then g = 1 sets the carry anyway.
//
//   2. CLA block : every carry has the form  c_k = G[k-1:0] + T[k-1:0].c0
//      G and T depend only on a and b, and come from a 2-level tree of small
//      gates. c0 skips the tree and joins at the last gate of each carry.
//
//      Names: G10 = G[1:0], T10 = T[1:0], G20b = G[2:0]', and so on. A "b" at
//      the end means the signal is inverted (active low), because CMOS gates
//      invert. The levels alternate OAI -> AOI -> OAI, so c2 comes out as c2b.
//
//   3. Sum block : s_i = p_i XOR c_i, except s2 = p2 XNOR c2b (same result,
//      because c2b is the inverse of c2).  cout = c4.
//
// The module is purely combinational (no clock). The registered version with
// input/output flip-flops, Fig. 1(i), is in cla4_reg.v.
// =============================================================================
`timescale 1ns / 1ps

module cla4 (
    input  wire [3:0] a,     // operand A (a[3] is the MSB)
    input  wire [3:0] b,     // operand B
    input  wire       cin,   // carry in  (c0)
    output wire [3:0] sum,   // 4-bit sum
    output wire       cout   // carry out (c4)
);

    // ---------------- 1. P/G block (PG4) ------------------------------------
    wire [3:0] p;            // propagate, for the sum only
    wire [3:0] gb;           // inverted generate
    wire [3:0] tb;           // inverted transmit

    assign p  =   a ^ b;     // XP0..XP3 : XOR2
    assign gb = ~(a & b);    // XG0..XG3 : NAND2
    assign tb = ~(a | b);    // XT0..XT3 : NOR2

    // ---------------- 2. Carry look-ahead block (CLA4) ----------------------
    wire c0, c0b;
    wire G10, T10, G32, T32;           // level 1 : 2-bit groups, true polarity
    wire g2, t2;                       // bit 2 turned back to true polarity
    wire G20b, T20b, G30b, T30b;       // level 2 : larger groups, inverted
    wire c1, c2b, c3, c4;              // the carries (c2 comes out inverted)

    assign c0   = cin;
    assign c0b  = ~c0;                               // XC0B : INV

    // Level 1 (inverted inputs, true outputs): groups (1,0) and (3,2)
    assign G10  = ~((tb[1] | gb[0]) & gb[1]);        // XG10 : OAI21
    assign T10  = ~(tb[1] | tb[0]);                  // XT10 : NOR2
    assign G32  = ~((tb[3] | gb[2]) & gb[3]);        // XG32 : OAI21
    assign T32  = ~(tb[3] | tb[2]);                  // XT32 : NOR2

    // Level 2 (true inputs, inverted outputs): groups (2,1,0) and (3,2,1,0)
    assign g2   = ~gb[2];                            // XIG2 : INV
    assign t2   = ~tb[2];                            // XIT2 : INV
    assign G20b = ~((t2 & G10) | g2);                // XG20 : AOI21
    assign T20b = ~(t2 & T10);                       // XT20 : NAND2
    assign G30b = ~((T32 & G10) | G32);              // XG30 : AOI21
    assign T30b = ~(T32 & T10);                      // XT30 : NAND2

    // Carries: c_k = G + T.c0, one gate each, with c0 entering here
    assign c1   = ~((tb[0] | c0b) & gb[0]);          // XC1 : OAI21
    assign c2b  = ~((T10 & c0) | G10);               // XC2 : AOI21
    assign c3   = ~((T20b | c0b) & G20b);            // XC3 : OAI21
    assign c4   = ~((T30b | c0b) & G30b);            // XC4 : OAI21

    // ---------------- 3. Sum block (SUM4) -----------------------------------
    assign sum[0] =   p[0] ^ c0;                     // XS0 : XOR2
    assign sum[1] =   p[1] ^ c1;                     // XS1 : XOR2
    assign sum[2] = ~(p[2] ^ c2b);                   // XS2 : XNOR2
    assign sum[3] =   p[3] ^ c3;                     // XS3 : XOR2

    assign cout   = c4;

endmodule
