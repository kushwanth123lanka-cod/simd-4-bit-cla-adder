// =============================================================================
// seg7_display.v  --  the board's two 4-digit seven-segment displays
// VLSI Design Course Project, Part III.2 (IIIT Hyderabad, Monsoon 2026)
//
//   left display  (D0) = digits 7..4 = the inputs
//   right display (D1) = digits 3..0 = the answer
//
// 1. Snapshot: about 6 times a second (2^24 clocks) all 8 digits are copied, on
//    a falling edge of the adder clock. The adder's outputs change on the rising
//    edge, so they are steady then. This keeps the digits readable at 1 MHz, and
//    still shows every step of the slow 3 Hz clock.
// 2. Scan: the 4 digits of a display share one set of segment pins, so they are
//    lit one after another, 1.3 ms each. The eye sees all of them on.
// Segments and digit enables (anodes) are active low: 0 = lit.
// =============================================================================
`timescale 1ns / 1ps

module seg7_display #(
    parameter SNAP_BITS = 24,       // snapshot every 2^24 clocks = 0.17 s
    parameter SCAN_BITS = 17        // 2^17 clocks = 1.3 ms per digit
) (
    input  wire        clk,         // 100 MHz board clock
    input  wire        clk_adder,   // adder clock (made from clk)
    input  wire [31:0] hex,         // 8 hex digits, digit 7 is the leftmost
    input  wire [7:0]  on,          // 1 = show this digit, 0 = blank
    input  wire [7:0]  dot,         // 1 = light this digit's decimal point
    output reg  [3:0]  d0_an  = 4'hF,
    output reg  [7:0]  d0_seg = 8'hFF,   // {dot, g, f, e, d, c, b, a}
    output reg  [3:0]  d1_an  = 4'hF,
    output reg  [7:0]  d1_seg = 8'hFF
);

    // ---------------- 1. Snapshot -------------------------------------------
    reg [SNAP_BITS-1:0] wait_cnt = 0;
    reg        due = 1'b0, ca_d = 1'b0;
    reg [31:0] hex_s = 0;
    reg [7:0]  on_s = 0, dot_s = 0;
    always @(posedge clk) begin
        ca_d     <= clk_adder;
        wait_cnt <= wait_cnt + 1'b1;
        if (due && ca_d && !clk_adder) begin
            hex_s <= hex;
            on_s  <= on;
            dot_s <= dot;
            due   <= 1'b0;
        end else if (&wait_cnt) begin
            due   <= 1'b1;
        end
    end

    // ---------------- 2. Scan -----------------------------------------------
    // Segments that are lit for each hex digit, {g, f, e, d, c, b, a}
    function [6:0] segs(input [3:0] h);
        case (h)
            4'h0: segs = 7'b0111111;
            4'h1: segs = 7'b0000110;
            4'h2: segs = 7'b1011011;
            4'h3: segs = 7'b1001111;
            4'h4: segs = 7'b1100110;
            4'h5: segs = 7'b1101101;
            4'h6: segs = 7'b1111101;
            4'h7: segs = 7'b0000111;
            4'h8: segs = 7'b1111111;
            4'h9: segs = 7'b1101111;
            4'hA: segs = 7'b1110111;
            4'hB: segs = 7'b1111100;     // b
            4'hC: segs = 7'b0111001;
            4'hD: segs = 7'b1011110;     // d
            4'hE: segs = 7'b1111001;
            default: segs = 7'b1110001;  // F
        endcase
    endfunction

    reg  [SCAN_BITS+1:0] scan = 0;
    wire [1:0] dig = scan[SCAN_BITS+1 -: 2];          // which of the 4 digits
    wire       gap = (scan[SCAN_BITS-1 -: 5] == 0);   // all off while changing digit
    wire [2:0] l   = {1'b1, dig};                     // digit 7..4, left display
    wire [2:0] r   = {1'b0, dig};                     // digit 3..0, right display
    always @(posedge clk) begin
        scan   <= scan + 1'b1;
        d0_an  <= (gap || !on_s[l]) ? 4'hF : ~(4'd1 << dig);
        d1_an  <= (gap || !on_s[r]) ? 4'hF : ~(4'd1 << dig);
        d0_seg <= ~{dot_s[l], segs(hex_s[4*l +: 4])};
        d1_seg <= ~{dot_s[r], segs(hex_s[4*r +: 4])};
    end

endmodule
