// tb_fpga_tops.v -- simulates both FPGA top modules before they go on the board.
// The dividers are made small so it runs quickly. It uses its own model of the adder,
// not the one inside the top modules, and it checks the LEDs and the logic-analyzer outputs.
`timescale 1ns / 1ps
module tb_fpga_tops;
    reg clk = 0;
    always #5 clk = ~clk;

    reg  [15:0] sw = 0;
    reg  [3:0]  btn = 0;
    wire [15:0] led_c, led_s;
    wire [3:0]  probe_c, probe_s;
    integer fails = 0, checks = 0;

    fpga_cla4_top #(.DIV_FAST(1), .DIV_SLOW(5), .DEB(4)) c
        (.clk(clk), .sw(sw), .btn(btn), .led(led_c), .probe(probe_c));
    fpga_simd_top #(.DIV_FAST(1), .DIV_SLOW(5), .DEB(4)) s
        (.clk(clk), .sw(sw), .btn(btn), .led(led_s), .probe(probe_s));

    task check(input ok, input [8*48-1:0] what);
        begin
            checks = checks + 1;
            if (ok !== 1'b1) begin
                fails = fails + 1;
                $display("FAIL at %0t ns: %0s", $time, what);
            end
        end
    endtask

    task press(input integer n);
        begin
            btn[n] = 1; #400; btn[n] = 0; #400;
        end
    endtask

    integer ia, ib, ic, cycles;
    reg [4:0] lo, hi;
    initial begin
        #2000;

        // ---- Mode 0, CLA: every a, b, cin through switches and btn[0] ----
        for (ia = 0; ia < 16; ia = ia + 1)
            for (ib = 0; ib < 16; ib = ib + 1)
                for (ic = 0; ic < 2; ic = ic + 1) begin
                    sw = {8'd0, ib[3:0], ia[3:0]}; btn[0] = ic[0];
                    #100;
                    check(led_c[4:0] === ia + ib + ic, "CLA manual sum on LEDs");
                end
        btn[0] = 0;

        // ---- Mode 0, SIMD: both modes, through btn[1] ----
        for (cycles = 0; cycles < 2; cycles = cycles + 1) begin
            for (ia = 0; ia < 256; ia = ia + 15)
                for (ib = 0; ib < 256; ib = ib + 17) begin
                    sw = {ib[7:0], ia[7:0]};
                    #100;
                    lo = ia[3:0] + ib[3:0];
                    hi = ia[7:4] + ib[7:4] + (cycles ? 1'b0 : lo[4]);
                    check(led_s[9:0] === {hi[4], lo[4], hi[3:0], lo[3:0]}, "SIMD manual on LEDs");
                    check(led_s[10] === cycles[0], "SIMD mode LED");
                end
            press(1);
        end

        // ---- Mode 1, directed: self-check stays off, trigger pulses ----
        sw = 0;
        press(3);
        check(led_c[12] === 1'b1 && led_s[12] === 1'b1, "mode 1 LED");
        #5000;
        check(led_c[15] === 1'b0, "CLA directed: no error");
        check(led_s[15] === 1'b0, "SIMD directed: no error");

        // Each probe group really selects its signals
        sw[15:14] = 2'b00; #1;
        check(probe_c[3:1] === {c.cout, c.sum[3], c.cin}, "CLA probe group 00");
        check(probe_s[3:1] === {s.cin1, s.cout0, s.simd_mode}, "SIMD probe group 00");
        sw[15:14] = 2'b01; #1;
        check(probe_c[3:1] === {c.sum[2], c.sum[3], c.a[1]}, "CLA probe group 01");
        check(probe_s[3:1] === {s.cout0, s.sum[3], s.cin}, "SIMD probe group 01");
        sw[15:14] = 2'b10; #1;
        check(probe_c[3:1] === {c.sum[0], c.cin, c.clk_adder}, "CLA probe group 10");
        check(probe_s[3:1] === {s.cout1, s.sum[7], s.sum[4]}, "SIMD probe group 10");
        sw[15:14] = 2'b11; #1;
        check(probe_c[3:1] === c.sum[2:0], "CLA probe group 11");
        check(probe_s[3:1] === {s.sum[0], s.cin, s.clk_adder}, "SIMD probe group 11");
        sw = 0;

        // The trigger pulse is high exactly while vector 0 is applied
        wait (s.idx == 1);
        #1;
        check(probe_s[0] === 1'b1 && s.a === 8'hFF && s.cin === 1'b0 && s.simd_mode === 1'b0, "SIMD trigger on vector 0");
        wait (c.idx == 1);
        #1;
        check(probe_c[0] === 1'b1 && c.a === 4'd15 && c.cin === 1'b0, "CLA trigger on vector 0");

        // The gating cell. The adder's input flip-flops hold vector idx-2, so idx = 5 shows
        // vector 3 and idx = 11 shows vector 9: both are FF + 00 + 1, which carries out.
        wait (s.idx[3:0] == 4'd11);
        #1;
        check(s.u_adder.cout0_d === 1'b1 && s.cin1 === 1'b0, "dual mode: cout0 = 1, cin1 stays 0");
        wait (s.idx[3:0] == 4'd5);
        #1;
        check(s.u_adder.cout0_d === 1'b1 && s.cin1 === 1'b1, "8-bit mode: cin1 follows cout0");

        // ---- Mode 2, sweep: whole input space, self-check stays off ----
        press(3);
        check(led_c[13] === 1'b1 && led_s[13] === 1'b1, "mode 2 LED");
        wait (s.idx == 18'h3FFFF);
        #100;
        check(led_c[15] === 1'b0, "CLA sweep: no error");
        check(led_s[15] === 1'b0, "SIMD sweep: no error");

        // ---- Buttons: slow clock, and back to manual ----
        press(2);
        check(led_c[14] === 1'b1, "slow clock LED");
        press(2);
        press(3);
        check(led_c[13:12] === 2'b00, "back to manual");

        $display("tb_fpga_tops SUMMARY : %0d passed, %0d failed", checks - fails, fails);
        if (fails == 0) $display(" RESULT: ALL TESTS PASSED");
        else            $display(" RESULT: FAILURES");
        $finish;
    end
endmodule
