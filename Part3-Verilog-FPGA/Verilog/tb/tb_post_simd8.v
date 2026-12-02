// =============================================================================
// tb_post_simd8.v  --  Testbench for the post-layout (post-implementation) timing
//                      simulation of simd_adder8_reg in Vivado
// VLSI Design Course Project, Part III.2 (IIIT Hyderabad, Monsoon 2026)
//
// Same method as tb_post_cla4.v: only the pins of simd_adder8_reg are used, a new
// input goes in on every falling edge, and each answer is checked on the falling
// edge two periods later (2-edge latency). Clock period 40 ns. The first 200 ns
// are left alone because of the FPGA's global reset in netlist simulation.
//
// cin1 (the output of the carry-gating cell) is not registered: it follows the
// input flip-flops, so at each check it belongs to the vector applied one period
// earlier than the one at the sum/cout outputs.
//
// Vectors: 16 directed ones (both modes), then 4096 pseudo-random ones with a
// fixed seed. All 262,144 combinations are already checked in the RTL testbench
// (tb_simd_adder8) and on the board (sweep mode).
// =============================================================================
`timescale 1ns / 1ps

module tb_post_simd8;

    // Plot title, as the handout asks. Show it in the wave window with radix ASCII.
    reg [8*40-1:0] plot_title = "kushwanth_lanka-2025102072-P3-Q2-simd8";

    localparam real PERIOD = 40.0;
    localparam      NDIR   = 16;
    localparam      NVEC   = NDIR + 4096;

    reg        clk       = 1'b0;
    reg  [7:0] a         = 8'd0;
    reg  [7:0] b         = 8'd0;
    reg        cin       = 1'b0;
    reg        simd_mode = 1'b0;
    wire [7:0] sum;
    wire       cout0, cout1, cin1;

    simd_adder8_reg dut (
        .clk       (clk),
        .a         (a),
        .b         (b),
        .cin       (cin),
        .simd_mode (simd_mode),
        .sum       (sum),
        .cout0     (cout0),
        .cout1     (cout1),
        .cin1      (cin1)
    );

    always #(PERIOD/2) clk = ~clk;

    // ---------------- Vector list: {mode, a, b, cin} --------------------------
    reg [7:0] va [0:NVEC-1];
    reg [7:0] vb [0:NVEC-1];
    reg       vc [0:NVEC-1];
    reg       vm [0:NVEC-1];
    integer   i, seed;
    reg [31:0] r;

    task set_vec;
        input integer n;
        input         m;
        input [7:0]   ta, tb;
        input         tc;
        begin
            vm[n] = m;  va[n] = ta;  vb[n] = tb;  vc[n] = tc;
        end
    endtask

    initial begin
        // 8-bit mode: the handout's Part II vector FF + 00, cin 0 -> 1 -> 0 -> 1
        set_vec( 0, 0, 8'hFF, 8'h00, 0);
        set_vec( 1, 0, 8'hFF, 8'h00, 1);   // sum FF -> 00, cout1 = 1
        set_vec( 2, 0, 8'hFF, 8'h00, 0);
        set_vec( 3, 0, 8'hFF, 8'h00, 1);
        // dual 4-bit mode, same inputs: the carry must stop at the gating cell
        set_vec( 4, 1, 8'hFF, 8'h00, 0);
        set_vec( 5, 1, 8'hFF, 8'h00, 1);   // sum F0, cout0 = 1, cin1 = 0, cout1 = 0
        set_vec( 6, 1, 8'hFF, 8'h00, 0);
        set_vec( 7, 1, 8'hFF, 8'h00, 1);
        // a few ordinary additions in both modes
        set_vec( 8, 0, 8'h0F, 8'h01, 0);   // 15 + 1 = 16: carry crosses the nibbles
        set_vec( 9, 1, 8'h0F, 8'h01, 0);   // two adds: F+1 = 0 (cout0), 0+0 = 0
        set_vec(10, 0, 8'h57, 8'h2A, 1);
        set_vec(11, 1, 8'h57, 8'h2A, 1);
        set_vec(12, 0, 8'hFF, 8'hFF, 1);
        set_vec(13, 1, 8'hFF, 8'hFF, 1);
        set_vec(14, 0, 8'h00, 8'h00, 0);
        set_vec(15, 1, 8'h00, 8'h00, 0);
        // pseudo-random, fixed seed so every run is the same
        seed = 2025102072;
        for (i = 0; i < 4096; i = i + 1) begin
            r = $random(seed);
            set_vec(NDIR + i, r[17], r[7:0], r[15:8], r[16]);
        end
    end

    // ---------------- Reference model ----------------------------------------
    reg [8:0] full;
    reg [4:0] lo, hi;
    reg [7:0] exp_sum;
    reg       exp_cout0, exp_cout1, exp_cin1;

    task model;
        input integer n;
        begin
            lo   = va[n][3:0] + vb[n][3:0] + vc[n];
            hi   = va[n][7:4] + vb[n][7:4];               // dual mode: no carry in
            full = va[n] + vb[n] + vc[n];
            exp_cout0 = lo[4];
            if (vm[n] == 1'b0) begin                       // 8-bit mode
                exp_sum   = full[7:0];
                exp_cout1 = full[8];
                exp_cin1  = lo[4];
            end else begin                                 // dual 4-bit mode
                exp_sum   = {hi[3:0], lo[3:0]};
                exp_cout1 = hi[4];
                exp_cin1  = 1'b0;
            end
        end
    endtask

    // ---------------- Delay from clock edge to output ------------------------
    realtime t_edge = 0.0, d = 0.0, dmax = 0.0, dcin1 = 0.0;
    reg      measuring = 1'b0;

    always @(posedge clk) t_edge = $realtime;

    always @(sum or cout0 or cout1) begin
        if (measuring) begin
            d = $realtime - t_edge;
            if (d > dmax) dmax = d;
        end
    end

    always @(cin1) begin
        if (measuring) begin
            d = $realtime - t_edge;
            if (d > dcin1) dcin1 = d;
        end
    end

    // ---------------- Apply and check ---------------------------------------
    integer k, pass_count = 0, fail_count = 0;
    reg     cin1_exp_now;

    initial begin
        #200;                                   // wait out the FPGA's global reset
        for (k = 0; k < NVEC + 2; k = k + 1) begin
            @(negedge clk);
            if (k >= 1) begin                   // vector k-1 is in the input flip-flops
                model(k-1);
                cin1_exp_now = exp_cin1;
            end
            if (k >= 2) begin                   // vector k-2 is at the outputs
                model(k-2);
                if (sum === exp_sum && cout0 === exp_cout0 && cout1 === exp_cout1
                    && (k-1 >= NVEC || cin1 === cin1_exp_now))
                    pass_count = pass_count + 1;
                else begin
                    fail_count = fail_count + 1;
                    $display("  FAIL  vector %0d : mode=%b a=%h b=%h cin=%b -> sum=%h cout0=%b cout1=%b cin1=%b (expected sum=%h cout0=%b cout1=%b)",
                             k-2, vm[k-2], va[k-2], vb[k-2], vc[k-2], sum, cout0, cout1, cin1,
                             exp_sum, exp_cout0, exp_cout1);
                end
                if (k == 2) measuring = 1'b1;
            end
            if (k < NVEC) begin
                simd_mode = vm[k];  a = va[k];  b = vb[k];  cin = vc[k];
            end
        end

        $display("--------------------------------------------------------------");
        $display(" simd_adder8_reg : %0d vectors checked, %0d passed, %0d failed", NVEC, pass_count, fail_count);
        $display(" Largest delay from a rising clock edge to a sum/cout0/cout1 change: %0.3f ns", dmax);
        $display(" Largest delay from a rising clock edge to a cin1 change (gating cell): %0.3f ns", dcin1);
        if (fail_count == 0) $display(" RESULT: ALL TESTS PASSED");
        else                 $display(" RESULT: SOME TESTS FAILED");
        $display("--------------------------------------------------------------");
        $finish;
    end

endmodule
