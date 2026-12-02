// =============================================================================
// board_ctrl.v  --  Clock divider and buttons, shared by both FPGA top modules
//
// clk_adder : the slow clock for the adder. 1 MHz for the logic analyzer, or about
//             3 Hz so you can follow the LEDs by eye.
// btn[2]    : press to switch between those two speeds.
// btn[3]    : press to go to the next mode: 0 manual, 1 directed, 2 full sweep.
// btn[1]    : press to toggle `toggle1` (simd_mode in the SIMD top module).
// A button is read only once every DEB clocks, so contact bounce is ignored.
// =============================================================================
`timescale 1ns / 1ps

module board_ctrl #(
    parameter DIV_FAST = 50,        // 100 MHz / (2 x 50)         = 1 MHz
    parameter DIV_SLOW = 16000000,  // 100 MHz / (2 x 16,000,000) = about 3 Hz
    parameter DEB      = 1000000    // read the buttons every 10 ms
) (
    input  wire       clk,
    input  wire [3:1] btn,
    output reg        clk_adder = 1'b0,
    output reg  [1:0] mode      = 2'd0,
    output reg        slow      = 1'b0,
    output reg        toggle1   = 1'b0
);

    // ---------------- Clock divider -----------------------------------------
    reg [24:0] cnt = 0;
    always @(posedge clk) begin
        if (cnt >= (slow ? DIV_SLOW : DIV_FAST) - 1) begin
            cnt       <= 0;
            clk_adder <= ~clk_adder;
        end else begin
            cnt <= cnt + 1;
        end
    end

    // ---------------- Buttons -----------------------------------------------
    reg [19:0] deb_cnt = 0;
    reg [3:1]  btn_old = 3'b000;
    always @(posedge clk) begin
        if (deb_cnt == DEB - 1) begin
            deb_cnt <= 0;
            btn_old <= btn;
            if (btn[1] & ~btn_old[1]) toggle1 <= ~toggle1;
            if (btn[2] & ~btn_old[2]) slow    <= ~slow;
            if (btn[3] & ~btn_old[3]) mode    <= (mode == 2'd2) ? 2'd0 : mode + 2'd1;
        end else begin
            deb_cnt <= deb_cnt + 1;
        end
    end

endmodule
