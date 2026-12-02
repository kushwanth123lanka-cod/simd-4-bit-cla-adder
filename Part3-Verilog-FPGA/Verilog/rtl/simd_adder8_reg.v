// =============================================================================
// simd_adder8_reg.v  --  SIMD adder with flip-flops, for the FPGA
// VLSI Design Course Project, Part III.2 (IIIT Hyderabad, Monsoon 2026)
//
// Same idea as cla4_reg.v and Fig. 1(i): input flip-flops, the adder, then output
// flip-flops. The handout's Part II adder has no flip-flops. They are added here
// so the FPGA circuit is clocked in the same way as Part I. Latency: 2 rising
// edges from the input pins to the outputs. No reset, as in cla4_reg.v.
// =============================================================================
`timescale 1ns / 1ps

module simd_adder8_reg (
    input  wire       clk,
    input  wire [7:0] a,
    input  wire [7:0] b,
    input  wire       cin,
    input  wire       simd_mode,
    output reg  [7:0] sum,
    output reg        cout0,
    output reg        cout1,
    output wire       cin1        // straight from the gating cell, not registered
);

    reg [7:0] a_q, b_q;
    reg       cin_q, simd_q;

    always @(posedge clk) begin
        a_q    <= a;
        b_q    <= b;
        cin_q  <= cin;
        simd_q <= simd_mode;
    end

    wire [7:0] sum_d;
    wire       cout0_d, cout1_d;

    simd_adder8 u_simd (
        .a         (a_q),
        .b         (b_q),
        .cin       (cin_q),
        .simd_mode (simd_q),
        .sum       (sum_d),
        .cout0     (cout0_d),
        .cout1     (cout1_d),
        .cin1      (cin1)
    );

    always @(posedge clk) begin
        sum   <= sum_d;
        cout0 <= cout0_d;
        cout1 <= cout1_d;
    end

endmodule
