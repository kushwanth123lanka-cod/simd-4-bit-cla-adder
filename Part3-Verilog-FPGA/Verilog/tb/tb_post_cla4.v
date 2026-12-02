// =============================================================================
// tb_post_cla4.v  --  Testbench for the post-layout (post-implementation) timing
//                     simulation of cla4_reg in Vivado
// VLSI Design Course Project, Part III.2 (IIIT Hyderabad, Monsoon 2026)
//
// It uses only the pins of cla4_reg (clk, a, b, cin, sum, cout), so it works on
// the RTL and also on the netlists Vivado writes after synthesis and after
// place-and-route, where the internal net names are gone.
//
// Timing (clock period 40 ns, 25 MHz):
//   * A new input is applied on every FALLING edge, half a period before the
//     rising edge that captures it, so setup and hold are easily met.
//   * The answer is in the output flip-flops one rising edge later (2-edge
//     latency, as in cla4_reg.v). It is checked on the falling edge after that,
//     20 ns after the clock edge, which leaves room for the FPGA's real delays.
//   * The first 200 ns are left alone: in a netlist simulation the FPGA's global
//     reset (GSR, from glbl.v) is held for the first 100 ns.
//
// Vectors: 8 directed ones first (the handout vector, then a few others), then
// all 512 combinations of a, b and cin.
//
// It also prints the largest delay seen from a rising clock edge to a change on
// sum/cout. In the RTL and post-synthesis runs this is 0 (no delays); in the
// post-implementation timing run it is the real FPGA delay after place-and-route.
// =============================================================================
`timescale 1ns / 1ps

module tb_post_cla4;

    // Plot title, as the handout asks. Show it in the wave window with radix ASCII.
    reg [8*40-1:0] plot_title = "kushwanth_lanka-2025102072-P3-Q2-cla4";

    localparam real PERIOD = 40.0;
    localparam      NDIR   = 8;              // directed vectors
    localparam      NVEC   = NDIR + 512;     // + exhaustive

    reg        clk = 1'b0;
    reg  [3:0] a   = 4'd0;
    reg  [3:0] b   = 4'd0;
    reg        cin = 1'b0;
    wire [3:0] sum;
    wire       cout;

    cla4_reg dut (
        .clk  (clk),
        .a    (a),
        .b    (b),
        .cin  (cin),
        .sum  (sum),
        .cout (cout)
    );

    always #(PERIOD/2) clk = ~clk;

    // ---------------- Vector list -------------------------------------------
    reg [3:0] va [0:NVEC-1];
    reg [3:0] vb [0:NVEC-1];
    reg       vc [0:NVEC-1];
    integer   i;

    initial begin
        // directed: {a, b, cin}
        va[0] = 4'hF; vb[0] = 4'h0; vc[0] = 1'b0;   // handout vector: 1111 + 0000,
        va[1] = 4'hF; vb[1] = 4'h0; vc[1] = 1'b1;   //   cin 0 -> 1: sum 1111 -> 0000,
        va[2] = 4'hF; vb[2] = 4'h0; vc[2] = 1'b0;   //   cout 0 -> 1, and back
        va[3] = 4'hF; vb[3] = 4'h0; vc[3] = 1'b1;
        va[4] = 4'h5; vb[4] = 4'h1; vc[4] = 1'b0;   // 5 + 1 = 6
        va[5] = 4'h7; vb[5] = 4'h1; vc[5] = 1'b0;   // 7 + 1 = 8
        va[6] = 4'h0; vb[6] = 4'h0; vc[6] = 1'b0;   // 0 + 0
        va[7] = 4'hF; vb[7] = 4'hF; vc[7] = 1'b1;   // 15 + 15 + 1 = 31
        // exhaustive
        for (i = 0; i < 512; i = i + 1) begin
            va[NDIR+i] = i[8:5];
            vb[NDIR+i] = i[4:1];
            vc[NDIR+i] = i[0];
        end
    end

    // ---------------- Delay from clock edge to output ------------------------
    realtime t_edge = 0.0, d = 0.0, dmax = 0.0;
    reg      measuring = 1'b0;

    always @(posedge clk) t_edge = $realtime;

    always @(sum or cout) begin
        if (measuring) begin
            d = $realtime - t_edge;
            if (d > dmax) dmax = d;
        end
    end

    // ---------------- Apply and check ---------------------------------------
    integer   k, pass_count = 0, fail_count = 0;
    reg [4:0] expected;

    initial begin
        #200;                                   // wait out the FPGA's global reset
        for (k = 0; k < NVEC + 2; k = k + 1) begin
            @(negedge clk);
            if (k >= 2) begin                   // vector k-2 is now at the outputs
                expected = va[k-2] + vb[k-2] + vc[k-2];
                if ({cout, sum} === expected)
                    pass_count = pass_count + 1;
                else begin
                    fail_count = fail_count + 1;
                    $display("  FAIL  vector %0d : a=%h b=%h cin=%b -> cout=%b sum=%h (expected cout=%b sum=%h)",
                             k-2, va[k-2], vb[k-2], vc[k-2], cout, sum, expected[4], expected[3:0]);
                end
                if (k == 2) measuring = 1'b1;   // outputs are valid from here on
            end
            if (k < NVEC) begin
                a = va[k];  b = vb[k];  cin = vc[k];
            end
        end

        $display("--------------------------------------------------------------");
        $display(" cla4_reg : %0d vectors checked, %0d passed, %0d failed", NVEC, pass_count, fail_count);
        $display(" Largest delay from a rising clock edge to a sum/cout change: %0.3f ns", dmax);
        if (fail_count == 0) $display(" RESULT: ALL TESTS PASSED");
        else                 $display(" RESULT: SOME TESTS FAILED");
        $display("--------------------------------------------------------------");
        $finish;
    end

endmodule
