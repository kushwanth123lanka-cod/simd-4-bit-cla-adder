// =============================================================================
// tb_simd_adder8.v  --  Self-checking testbench for simd_adder8
// VLSI Design Course Project, Part III.1 (IIIT Hyderabad, Monsoon 2026)
//
// What it does
//   Phase 1  Directed corner cases in both modes, each printed with a label
//            (see TEST_VECTORS.md for why each one matters). Only this phase
//            is written to the VCD file, so the waveform stays short and easy
//            to annotate for the report.
//   Phase 2  Exhaustive test: every a (256) x every b (256) x cin (2) x
//            simd_mode (2) = 262,144 vectors. Waveform dumping is switched
//            off here (the file would be hundreds of MB).
//
// Reference model (uses "+", which the design never does)
//   simd_mode = 0 :  {cout1, sum}      = a + b + cin
//                    cout0             = carry out of a[3:0] + b[3:0] + cin
//   simd_mode = 1 :  {cout0, sum[3:0]} = a[3:0] + b[3:0] + cin
//                    {cout1, sum[7:4]} = a[7:4] + b[7:4]          (no carry in)
//   All three outputs (sum, cout0, cout1) are checked on every vector.
//
// Output
//   PASS/FAIL counts per phase, and tb_simd_adder8.vcd.
// =============================================================================
`timescale 1ns / 1ps

module tb_simd_adder8;

    // ---------------- DUT signals -------------------------------------------
    reg  [7:0] a, b;
    reg        cin;
    reg        simd_mode;
    wire [7:0] sum;
    wire       cout0, cout1;

    // ---------------- Bookkeeping -------------------------------------------
    integer pass_count, fail_count;     // per phase
    integer total_pass, total_fail;     // whole run
    integer m, c, ia, ib;

    // Reference-model results
    reg [4:0] lo;                       // {carry, sum} of the low nibble
    reg [4:0] hi;                       // {carry, sum} of the high nibble
    reg [8:0] full;                     // {carry, sum} of the 8-bit add
    reg [7:0] exp_sum;
    reg       exp_cout0, exp_cout1;

    // ---------------- Device under test -------------------------------------
    simd_adder8 dut (
        .a(a), .b(b), .cin(cin), .simd_mode(simd_mode),
        .sum(sum), .cout0(cout0), .cout1(cout1)
    );

    // ---------------- Waveform dump (Phase 1 only) --------------------------
    initial begin
        $dumpfile("tb_simd_adder8.vcd");
        $dumpvars(0, tb_simd_adder8);
    end

    // -------------------------------------------------------------------------
    // check: apply one vector, wait, compare with the reference model.
    // -------------------------------------------------------------------------
    task check;
        input [7:0]      ta, tb;
        input            tcin, tmode;
        input            verbose;
        input [8*52-1:0] label;
        begin
            a = ta;  b = tb;  cin = tcin;  simd_mode = tmode;
            #5;                                       // let the logic settle

            // ---- reference model ----
            lo   = ta[3:0] + tb[3:0] + tcin;
            hi   = ta[7:4] + tb[7:4];                 // dual mode: no carry in
            full = ta + tb + tcin;
            if (tmode == 1'b0) begin                  // 8-bit mode
                exp_sum   = full[7:0];
                exp_cout0 = lo[4];
                exp_cout1 = full[8];
            end else begin                            // dual 4-bit mode
                exp_sum   = {hi[3:0], lo[3:0]};
                exp_cout0 = lo[4];
                exp_cout1 = hi[4];
            end

            if (sum === exp_sum && cout0 === exp_cout0 && cout1 === exp_cout1) begin
                pass_count = pass_count + 1;
                if (verbose)
                    $display("  PASS  mode=%b  %0s : a=%h b=%h cin=%b -> sum=%h cout0=%b cout1=%b",
                             tmode, label, ta, tb, tcin, sum, cout0, cout1);
            end else begin
                fail_count = fail_count + 1;
                $display("  FAIL  mode=%b  %0s : a=%h b=%h cin=%b -> sum=%h cout0=%b cout1=%b (expected sum=%h cout0=%b cout1=%b)",
                         tmode, label, ta, tb, tcin, sum, cout0, cout1,
                         exp_sum, exp_cout0, exp_cout1);
            end
            #5;                                       // 10 ns per vector
        end
    endtask

    task start_phase;
        input [8*60-1:0] name;
        begin
            pass_count = 0;
            fail_count = 0;
            $display("");
            $display("---- %0s ----", name);
        end
    endtask

    task end_phase;
        begin
            $display("  => %0d passed, %0d failed", pass_count, fail_count);
            total_pass = total_pass + pass_count;
            total_fail = total_fail + fail_count;
        end
    endtask

    // ---------------- Main test sequence ------------------------------------
    initial begin
        total_pass = 0;
        total_fail = 0;
        a = 0; b = 0; cin = 0; simd_mode = 0;

        $display("==========================================================");
        $display(" tb_simd_adder8 : 8-bit SIMD-reconfigurable adder");
        $display("==========================================================");

        // ===== Phase 1: directed corner cases ================================
        start_phase("Phase 1: directed corner cases");

        // --- 8-bit mode (simd_mode = 0) ---
        check(8'h00, 8'h00, 1'b0, 1'b0, 1, "all zero");
        check(8'hFF, 8'h00, 1'b0, 1'b0, 1, "worst case, cin=0");
        check(8'hFF, 8'h00, 1'b1, 1'b0, 1, "worst case, cin 0->1 (to S7)");
        check(8'hFF, 8'h00, 1'b0, 1'b0, 1, "worst case, cin 1->0");
        check(8'h0F, 8'h01, 1'b0, 1'b0, 1, "carry crosses nibble boundary");
        check(8'hFF, 8'hFF, 1'b1, 1'b0, 1, "max + max + 1");
        check(8'h80, 8'h80, 1'b0, 1'b0, 1, "MSB generate -> cout1");
        check(8'h39, 8'h28, 1'b0, 1'b0, 1, "57 + 40 = 97 (0x61)");

        // --- dual 4-bit mode (simd_mode = 1) ---
        check(8'h00, 8'h00, 1'b0, 1'b1, 1, "all zero");
        check(8'hFF, 8'h00, 1'b0, 1'b1, 1, "both lanes 1111+0000, cin=0");
        check(8'hFF, 8'h00, 1'b1, 1'b1, 1, "cin 0->1: low lane wraps, high lane must NOT");
        check(8'h0F, 8'h01, 1'b0, 1'b1, 1, "low lane overflows, carry blocked");
        check(8'hFF, 8'hFF, 1'b1, 1'b1, 1, "both lanes overflow");
        check(8'h80, 8'h80, 1'b0, 1'b1, 1, "high lane overflow only");
        check(8'h39, 8'h28, 1'b0, 1'b1, 1, "lanes: 3+2=5, 9+8=17 -> 0x51");

        // --- switching the mode while a and b stay the same ---
        check(8'h0F, 8'h01, 1'b0, 1'b0, 1, "mode toggle: 8-bit   -> 0x10");
        check(8'h0F, 8'h01, 1'b0, 1'b1, 1, "mode toggle: dual    -> 0x00");
        check(8'h0F, 8'h01, 1'b0, 1'b0, 1, "mode toggle: 8-bit   -> 0x10");
        check(8'h0F, 8'h01, 1'b0, 1'b1, 1, "mode toggle: dual    -> 0x00");

        end_phase;

        // ===== Phase 2: exhaustive ===========================================
        $dumpoff;      // keep the VCD small; Phase 1 already shows the waves
        start_phase("Phase 2: exhaustive 2 modes x 2 cin x 256 a x 256 b");
        for (m = 0; m < 2; m = m + 1)
            for (c = 0; c < 2; c = c + 1)
                for (ia = 0; ia < 256; ia = ia + 1)
                    for (ib = 0; ib < 256; ib = ib + 1)
                        check(ia[7:0], ib[7:0], c[0], m[0], 0, "exhaustive");
        end_phase;

        // ===== Summary =======================================================
        $display("");
        $display("==========================================================");
        $display(" tb_simd_adder8 SUMMARY : %0d passed, %0d failed", total_pass, total_fail);
        if (total_fail == 0)
            $display(" RESULT: ALL TESTS PASSED");
        else
            $display(" RESULT: SOME TESTS FAILED");
        $display("==========================================================");
        $finish;
    end

endmodule
