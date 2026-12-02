// =============================================================================
// tb_cla4.v  --  Self-checking testbench for cla4 and cla4_reg
// VLSI Design Course Project, Part III.1 (IIIT Hyderabad, Monsoon 2026)
//
// What it does
//   Phase 1  Directed corner cases on the combinational cla4, each one
//            printed with a label (see TEST_VECTORS.md for why each matters).
//   Phase 2  Exhaustive test of cla4: all 16 x 16 x 2 = 512 combinations of
//            a, b and cin.
//   Phase 3  Exhaustive test of the registered cla4_reg (Fig. 1(i)): the same
//            512 vectors are streamed in, one per clock, and every output is
//            checked two rising edges later.
//   Phase 4  Exhaustive check of the internal prefix-tree signals inside cla4
//            (p, gb, tb, the G/T group terms and the carries). A correct sum
//            is not enough: this phase fails if the structure stops matching
//            NGSPICE/Pre_layout/cla.cir, for example if p replaces t.
//
// Reference model
//   The expected answer is computed with Verilog's own "+" operator:
//        {cout, sum} = a + b + cin
//   The design never uses "+", so a mistake in any gate equation shows up as
//   a mismatch.
//
// Output
//   PASS/FAIL counts per phase, and tb_cla4.vcd for the waveform viewer.
// =============================================================================
`timescale 1ns / 1ps

module tb_cla4;

    // ---------------- Signals for the combinational cla4 --------------------
    reg  [3:0] a, b;
    reg        cin;
    wire [3:0] sum;
    wire       cout;

    // ---------------- Signals for the registered cla4_reg -------------------
    reg        clk;
    reg  [3:0] ra, rb;
    reg        rcin;
    wire [3:0] rsum;
    wire       rcout;

    // ---------------- Bookkeeping -------------------------------------------
    integer pass_count, fail_count;     // per phase
    integer total_pass, total_fail;     // whole run
    integer i, k;
    reg [4:0] expected;                 // {cout, sum} from the reference model
    reg [8:0] vec;                      // {a, b, cin} packed into one number

    // Reference values for Phase 4, written from the definitions in DESIGN.md
    reg [3:0] g, t;                     // true generate and transmit
    reg [1:0] low1;                     // a[0]   + b[0]   + cin
    reg [2:0] low2;                     // a[1:0] + b[1:0] + cin
    reg [3:0] low3;                     // a[2:0] + b[2:0] + cin
    reg [4:0] low4;                     // a[3:0] + b[3:0] + cin
    reg [23:0] exp_nets, got_nets;      // all internal signals, packed together

    // ---------------- Devices under test ------------------------------------
    cla4 dut (
        .a(a), .b(b), .cin(cin),
        .sum(sum), .cout(cout)
    );

    cla4_reg dut_reg (
        .clk(clk),
        .a(ra), .b(rb), .cin(rcin),
        .sum(rsum), .cout(rcout)
    );

    // 100 MHz clock (period 10 ns) for the registered adder
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // ---------------- Waveform dump -----------------------------------------
    initial begin
        $dumpfile("tb_cla4.vcd");
        $dumpvars(0, tb_cla4);
    end

    // -------------------------------------------------------------------------
    // check_comb: apply one vector to cla4, wait, compare with the reference.
    // The label is printed only for directed tests (verbose = 1).
    // -------------------------------------------------------------------------
    task check_comb;
        input [3:0]      ta, tb;
        input            tcin;
        input            verbose;
        input [8*48-1:0] label;
        begin
            a = ta;  b = tb;  cin = tcin;
            #5;                                   // let the logic settle
            expected = ta + tb + tcin;            // reference model
            if ({cout, sum} === expected) begin
                pass_count = pass_count + 1;
                if (verbose)
                    $display("  PASS  %0s : a=%b b=%b cin=%b -> sum=%b cout=%b",
                             label, ta, tb, tcin, sum, cout);
            end else begin
                fail_count = fail_count + 1;
                $display("  FAIL  %0s : a=%b b=%b cin=%b -> sum=%b cout=%b (expected sum=%b cout=%b)",
                         label, ta, tb, tcin, sum, cout, expected[3:0], expected[4]);
            end
            #5;                                   // 10 ns per vector in the VCD
        end
    endtask

    // -------------------------------------------------------------------------
    // check_internal: apply one vector to cla4 and compare its internal nets
    // with their definitions. Group terms: G[k:0] = bits k..0 make a carry by
    // themselves; T[k:0] = bits k..0 all pass a carry on.
    // -------------------------------------------------------------------------
    task check_internal;
        input [3:0] ta, tb;
        input       tcin;
        begin
            a = ta;  b = tb;  cin = tcin;
            #5;
            g = ta & tb;
            t = ta | tb;
            low1 = ta[0]   + tb[0]   + tcin;
            low2 = ta[1:0] + tb[1:0] + tcin;
            low3 = ta[2:0] + tb[2:0] + tcin;
            low4 = ta      + tb      + tcin;

            exp_nets = {
                ta ^ tb,                                     // p
                ~g,                                          // gb
                ~t,                                          // tb
                g[1] | (t[1] & g[0]),                        // G10
                t[1] & t[0],                                 // T10
                g[3] | (t[3] & g[2]),                        // G32
                t[3] & t[2],                                 // T32
                ~(g[2] | (t[2] & g[1]) | (t[2] & t[1] & g[0])),   // G20b
                ~(t[2] & t[1] & t[0]),                       // T20b
                ~(g[3] | (t[3] & g[2]) | (t[3] & t[2] & g[1])
                       | (t[3] & t[2] & t[1] & g[0])),       // G30b
                ~(t[3] & t[2] & t[1] & t[0]),                // T30b
                low1[1],                                     // c1
                ~low2[2],                                    // c2b
                low3[3],                                     // c3
                low4[4]                                      // c4
            };
            got_nets = {
                dut.p, dut.gb, dut.tb,
                dut.G10, dut.T10, dut.G32, dut.T32,
                dut.G20b, dut.T20b, dut.G30b, dut.T30b,
                dut.c1, dut.c2b, dut.c3, dut.c4
            };

            if (got_nets === exp_nets)
                pass_count = pass_count + 1;
            else begin
                fail_count = fail_count + 1;
                $display("  FAIL  internal nets : a=%b b=%b cin=%b -> got %b, expected %b",
                         ta, tb, tcin, got_nets, exp_nets);
            end
            #5;
        end
    endtask

    task start_phase;
        input [8*64-1:0] name;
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
        a = 0; b = 0; cin = 0;
        ra = 0; rb = 0; rcin = 0;

        $display("==========================================================");
        $display(" tb_cla4 : 4-bit carry look-ahead adder");
        $display("==========================================================");

        // ===== Phase 1: directed corner cases ================================
        start_phase("Phase 1: directed corner cases (cla4)");
        check_comb(4'b0000, 4'b0000, 1'b0, 1, "all zero");
        check_comb(4'b1111, 4'b0000, 1'b0, 1, "handout Q9 vector, cin=0");
        check_comb(4'b1111, 4'b0000, 1'b1, 1, "handout Q9 vector, cin 0->1");
        check_comb(4'b1111, 4'b0000, 1'b0, 1, "handout Q9 vector, cin 1->0");
        check_comb(4'b0000, 4'b1111, 1'b1, 1, "handout Q9 vector, a/b swapped");
        check_comb(4'b1111, 4'b1111, 1'b1, 1, "all generate + cin");
        check_comb(4'b1111, 4'b0001, 1'b0, 1, "G10 reaches cout through the tree");
        check_comb(4'b1000, 4'b1000, 1'b0, 1, "g3 only -> cout");
        check_comb(4'b0101, 4'b0001, 1'b0, 1, "slowest single-input path, start (5+1)");
        check_comb(4'b0111, 4'b0001, 1'b0, 1, "slowest single-input path, a1 0->1 (7+1)");
        check_comb(4'b0011, 4'b0011, 1'b1, 1, "a=b=1: p=0 but t=1");
        check_comb(4'b0101, 4'b1010, 1'b0, 1, "alternating, all p=1");
        check_comb(4'b0101, 4'b1010, 1'b1, 1, "alternating + cin");
        check_comb(4'b1010, 4'b1010, 1'b0, 1, "alternating generates");
        end_phase;

        // ===== Phase 2: exhaustive, combinational ============================
        // vec counts 0..511; its bits are {a, b, cin}, so cin toggles fastest
        // and the critical vector a=1111, b=0000, cin 0->1 appears naturally.
        start_phase("Phase 2: exhaustive 512 vectors (cla4)");
        for (i = 0; i < 512; i = i + 1) begin
            vec = i;
            check_comb(vec[8:5], vec[4:1], vec[0], 0, "exhaustive");
        end
        end_phase;

        // ===== Phase 3: exhaustive, registered (Fig. 1(i)) ===================
        // Inputs change on the falling edge, so they are stable well before
        // the next rising edge (Fig. 1(iii)). A vector applied before rising
        // edge k reaches the output flip-flops at edge k+1, so at loop step k
        // we check the vector applied at step k-2.
        start_phase("Phase 3: exhaustive 512 vectors (cla4_reg, 2-edge latency)");
        for (k = 0; k < 512 + 2; k = k + 1) begin
            @(negedge clk);

            if (k >= 2) begin
                vec = k - 2;
                expected = vec[8:5] + vec[4:1] + vec[0];
                if ({rcout, rsum} === expected)
                    pass_count = pass_count + 1;
                else begin
                    fail_count = fail_count + 1;
                    $display("  FAIL  reg vector %0d : a=%b b=%b cin=%b -> sum=%b cout=%b (expected sum=%b cout=%b)",
                             k - 2, vec[8:5], vec[4:1], vec[0],
                             rsum, rcout, expected[3:0], expected[4]);
                end
            end

            if (k < 512) begin
                vec  = k;
                ra   = vec[8:5];
                rb   = vec[4:1];
                rcin = vec[0];
            end
        end
        end_phase;

        // ===== Phase 4: internal prefix-tree signals ==============================
        start_phase("Phase 4: exhaustive check of internal signals (cla4)");
        for (i = 0; i < 512; i = i + 1) begin
            vec = i;
            check_internal(vec[8:5], vec[4:1], vec[0]);
        end
        end_phase;

        // ===== Summary =======================================================
        $display("");
        $display("==========================================================");
        $display(" tb_cla4 SUMMARY : %0d passed, %0d failed", total_pass, total_fail);
        if (total_fail == 0)
            $display(" RESULT: ALL TESTS PASSED");
        else
            $display(" RESULT: SOME TESTS FAILED");
        $display("==========================================================");
        $finish;
    end

endmodule
