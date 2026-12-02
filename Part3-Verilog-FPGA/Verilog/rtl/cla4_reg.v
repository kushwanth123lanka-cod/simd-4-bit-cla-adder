// =============================================================================
// cla4_reg.v  --  Registered 4-bit CLA adder, Fig. 1(i) of the handout
// VLSI Design Course Project, Part III.1 (IIIT Hyderabad, Monsoon 2026)
//
//            +------+                      +------+
//   a[3:0]-->| D  Q |--a_q-->+---------+   | D  Q |--> sum[3:0]
//   b[3:0]-->| D  Q |--b_q-->|  cla4   |-->|      |
//   cin ---->| D  Q |--cin_q>| (comb.) |-->| D  Q |--> cout
//            +--^---+        +---------+   +--^---+
//   clk --------+---------------------------- +
//
// Timing, as in Fig. 1(iii):
//   * The inputs must be stable just before rising edge k. Edge k loads them
//     into the input flip-flops (a_q, b_q, cin_q).
//   * The CLA then has one clock period to compute.
//   * Rising edge k+1 loads the result into the output flip-flops.
//   So sum/cout show the result of the inputs sampled one clock earlier.
//   Seen from the input pins the latency is 2 rising edges, and a new
//   addition can start on every clock (one result per cycle).
//
// This has the same structure as my Part I full circuit
// (NGSPICE/Pre_layout/full_circuit.cir): XRA*, XRB* and XRC0 are the input
// flip-flops, XADD is the adder, XRS* and XRC4 are the output flip-flops.
// The transistor details of the flip-flop are not modelled, only what it does:
// Q takes the value of D at the rising edge of CLK. The load inverters (XL*)
// are an electrical load only, so they do not appear here.
//
// Note: Fig. 1(i) draws flip-flops only on a and b. cin is registered here as
// well, as in my full circuit, so that every adder input is launched by the same clock
// edge. No reset is used, to match the figure: the outputs are unknown (X in
// simulation) until the first two clock edges have passed.
// =============================================================================
`timescale 1ns / 1ps

module cla4_reg (
    input  wire       clk,
    input  wire [3:0] a,
    input  wire [3:0] b,
    input  wire       cin,
    output reg  [3:0] sum,
    output reg        cout
);

    // ---------------- Input flip-flops --------------------------------------
    reg [3:0] a_q;
    reg [3:0] b_q;
    reg       cin_q;

    always @(posedge clk) begin
        a_q   <= a;
        b_q   <= b;
        cin_q <= cin;
    end

    // ---------------- Combinational CLA adder -------------------------------
    wire [3:0] sum_d;        // "d" = goes to the D input of the output FFs
    wire       cout_d;

    cla4 u_cla4 (
        .a    (a_q),
        .b    (b_q),
        .cin  (cin_q),
        .sum  (sum_d),
        .cout (cout_d)
    );

    // ---------------- Output flip-flops -------------------------------------
    always @(posedge clk) begin
        sum  <= sum_d;
        cout <= cout_d;
    end

endmodule
