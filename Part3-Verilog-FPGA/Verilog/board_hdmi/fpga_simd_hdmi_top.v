// =============================================================================
// fpga_simd_hdmi_top.v  --  fpga_simd_top with HDMI and 7-segment displays added
//
// Mode 0, manual  : sw[7:0] = a, sw[15:8] = b, hold btn[0] for cin,
//                   press btn[1] to toggle simd_mode.
// Mode 1, directed: 8 chosen additions in 8-bit mode, then the same 8 in dual mode.
// Mode 2, sweep   : runs all 262,144 inputs, both modes, again and again.
// In modes 1 and 2, led[15] turns on and stays on if any answer is ever wrong.
//
// led[7:0] = sum, led[8] = cout0, led[9] = cout1, led[10] = simd_mode,
// led[12] = mode 1, led[13] = mode 2, led[14] = slow clock, led[15] = error.
//
// Logic analyzer (or oscilloscope), on the GPIO header (pins proven in the lab's reference project). probe[0] (B13) is always the trigger pulse,
// high while vector 0 is being applied. In modes 1 and 2, sw[15:14] choose the other
// three (manual mode needs those switches for b, so it always shows the first row):
//            probe[1] (E12)  probe[2] (A13)  probe[3] (C14)
//   00       simd_mode       cout0           cin1        the gating cell
//   01       cin             sum[3]          cout0       low lane
//   10       sum[4]          sum[7]          cout1       high lane
//   11       clk_adder       cin             sum[0]      2-clock latency
// =============================================================================
`timescale 1ns / 1ps

module fpga_simd_hdmi_top #(
    parameter DIV_FAST = 50,
    parameter DIV_SLOW = 16000000,
    parameter DEB      = 1000000,
    parameter SNAP_BITS = 24,       // 7-segment display timing
    parameter SCAN_BITS = 17
) (
    input  wire        clk,
    input  wire [15:0] sw,
    input  wire [3:0]  btn,
    output wire [15:0] led,
    output reg  [3:0]  probe,
    output wire [2:0]  hdmi_tx_p,   // HDMI data pairs (blue, green, red)
    output wire [2:0]  hdmi_tx_n,
    output wire        hdmi_clk_p,  // HDMI clock pair
    output wire        hdmi_clk_n,
    output wire [3:0]  d0_an,       // left 7-segment display: inputs
    output wire [7:0]  d0_seg,
    output wire [3:0]  d1_an,       // right 7-segment display: answer
    output wire [7:0]  d1_seg
);

    wire       clk_adder, slow, simd_manual;
    wire [1:0] mode;
    board_ctrl #(.DIV_FAST(DIV_FAST), .DIV_SLOW(DIV_SLOW), .DEB(DEB)) u_ctrl (
        .clk(clk), .btn(btn[3:1]), .clk_adder(clk_adder),
        .mode(mode), .slow(slow), .toggle1(simd_manual)
    );

    // ---------------- Where the inputs come from ----------------------------
    reg [1:0]  mode_s = 2'd0, mode_old = 2'd0;
    reg [17:0] idx = 0;
    reg [1:0]  warm = 0;

    // Directed list: idx[3] = simd_mode, then {cin, b, a}
    reg [16:0] rom;
    always @* begin
        case (idx[2:0])
            3'd0: rom = {1'b0, 8'h00, 8'hFF};      // handout: FF + 00, cin toggling
            3'd1: rom = {1'b1, 8'h00, 8'hFF};
            3'd2: rom = {1'b0, 8'h00, 8'hFF};
            3'd3: rom = {1'b1, 8'h00, 8'hFF};
            3'd4: rom = {1'b0, 8'h01, 8'h0F};      // low lane carries into the gate
            3'd5: rom = {1'b1, 8'hFF, 8'hFF};      // largest add
            3'd6: rom = {1'b1, 8'hA5, 8'h5A};      // every bit propagates
            default: rom = 17'd0;
        endcase
    end

    // Input order: {simd_mode, cin, b, a}
    wire [17:0] auto_in = (mode_s == 2'd1) ? {idx[3], rom} : idx;
    wire [17:0] man_in  = {simd_manual, btn[0], sw[15:8], sw[7:0]};

    // Registered, so the logic analyzer sees clean edges on the inputs too (no decoding glitches)
    reg [17:0] in   = 0;
    reg        sync = 1'b0;
    always @(posedge clk_adder) begin
        in   <= (mode_s == 2'd0) ? man_in : auto_in;
        sync <= (idx == 0);
    end

    wire [7:0] a         = in[7:0];
    wire [7:0] b         = in[15:8];
    wire       cin       = in[16];
    wire       simd_mode = in[17];

    // ---------------- The Part II circuit -----------------------------------
    wire [7:0] sum;
    wire       cout0, cout1, cin1;
    simd_adder8_reg u_adder (
        .clk(clk_adder), .a(a), .b(b), .cin(cin), .simd_mode(simd_mode),
        .sum(sum), .cout0(cout0), .cout1(cout1), .cin1(cin1)
    );

    // ---------------- Self-check: an independent model using + --------------
    wire [4:0] lo   = a[3:0] + b[3:0] + cin;
    wire [4:0] hi   = a[7:4] + b[7:4] + (simd_mode ? 1'b0 : lo[4]);
    wire [9:0] want = {hi[4], lo[4], hi[3:0], lo[3:0]};     // {cout1, cout0, sum}

    reg [9:0] exp1 = 0, exp2 = 0;
    reg       err  = 1'b0;
    always @(posedge clk_adder) begin
        mode_s   <= mode;
        mode_old <= mode_s;
        exp1     <= want;
        exp2     <= exp1;
        if (mode_s != mode_old) begin
            idx  <= 0;
            warm <= 0;
            err  <= 1'b0;
        end else begin
            idx <= (mode_s == 2'd1) ? {14'd0, idx[3:0] + 4'd1} : idx + 18'd1;
            if (warm != 2'd3) warm <= warm + 2'd1;
            else if (mode_s != 2'd0 && {cout1, cout0, sum} != exp2) err <= 1'b1;
        end
    end

    // ---------------- LEDs and logic-analyzer outputs -------------------------
    assign led = {err, slow, mode == 2'd2, mode == 2'd1, 1'b0, simd_mode, cout1, cout0, sum};

    wire [1:0] group = (mode_s == 2'd0) ? 2'b00 : sw[15:14];
    always @* begin
        probe[0] = sync;
        case (group)
            2'b00:   probe[3:1] = {cin1, cout0, simd_mode};
            2'b01:   probe[3:1] = {cout0, sum[3], cin};
            2'b10:   probe[3:1] = {cout1, sum[7], sum[4]};
            default: probe[3:1] = {sum[0], cin, clk_adder};
        endcase
    end

    // ---------------- HDMI waveform display (does not change the adder) -----
    wire [23:0] v_rgb;
    wire        v_de, v_hs, v_vs, pix_clk;
    hdmi_roll_scope #(
        .PART     (2),
        .TITLE1   ("KUSHWANTH_LANKA-2025102072-P3-II"),
        .TITLE2S  ("SIMD 8-BIT ADDER   ROLLING VIEW "),
        .TITLE2F  ("SIMD 8-BIT ADDER   1 MHZ, STILL "),
        .ROLL_DIV (DIV_SLOW / 16)       // 32 pixels per slow adder clock
    ) u_scope (
        .clk(clk), .clk_adder(clk_adder), .slow(slow),
        .sig({1'b0, err, sync, cout1, cout0, cin1, simd_mode, cin, sum, b, a}),
        .pix(pix_clk), .rgb(v_rgb), .de(v_de), .hs(v_hs), .vs(v_vs)
    );
    hdmi_tx u_tx (
        .clk100(clk), .rgb(v_rgb), .de(v_de), .hs(v_hs), .vs(v_vs), .pix_clk(pix_clk),
        .tx_p(hdmi_tx_p), .tx_n(hdmi_tx_n), .clk_p(hdmi_clk_p), .clk_n(hdmi_clk_n)
    );

    // ---------------- Seven-segment displays (do not change the adder) ------
    // The answer comes 2 clocks after the inputs, so the inputs are delayed by 2
    // clocks here. The two displays then always show one complete addition.
    reg [17:0] in_d1 = 0, in_d2 = 0;
    always @(posedge clk_adder) begin
        in_d1 <= in;
        in_d2 <= in_d1;
    end
    wire [7:0] a_d = in_d2[7:0];
    wire [7:0] b_d = in_d2[15:8];
    wire       c_d = in_d2[16];         // last dot of the left display = cin
    wire       m_d = in_d2[17];
    // Left : A A . B B       Right: 8-bit mode  _ cout1 S S
    //                               dual mode   cout1 S . cout0 S  (high half . low half)
    seg7_display #(.SNAP_BITS(SNAP_BITS), .SCAN_BITS(SCAN_BITS)) u_seg (
        .clk(clk), .clk_adder(clk_adder),
        .hex({a_d, b_d, m_d ? {3'd0, cout1, sum[7:4], 3'd0, cout0, sum[3:0]}
                            : {7'd0, cout1, sum}}),
        .on ({4'b1111, m_d, 3'b111}),
        .dot({1'b0, 1'b1, 1'b0, c_d, 1'b0, m_d, 2'b00}),
        .d0_an(d0_an), .d0_seg(d0_seg), .d1_an(d1_an), .d1_seg(d1_seg)
    );

endmodule
