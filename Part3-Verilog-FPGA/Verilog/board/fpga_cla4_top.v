// =============================================================================
// fpga_cla4_top.v  --  Part I circuit (cla4_reg) on the Boolean board
//
// Mode 0, manual  : sw[3:0] = a, sw[7:4] = b, hold btn[0] for cin.
// Mode 1, directed: repeats 16 chosen additions. Good for the logic analyzer.
// Mode 2, sweep   : runs all 512 inputs again and again.
// In modes 1 and 2, led[15] turns on and stays on if any answer is ever wrong.
//
// led[3:0] = sum, led[4] = cout, led[12] = mode 1, led[13] = mode 2,
// led[14] = slow clock, led[15] = error.
//
// Logic analyzer (or oscilloscope), on the GPIO header (pins proven in the lab's reference project). probe[0] (B13) is always the trigger pulse,
// high while vector 0 is being applied. sw[15:14] choose the other three:
//            probe[1] (E12)  probe[2] (A13)  probe[3] (C14)
//   00       cin             sum[3]          cout        handout vector
//   01       a[1]            sum[3]          sum[2]      slowest path
//   10       clk_adder       cin             sum[0]      2-clock latency
//   11       sum[0]          sum[1]          sum[2]      sum bits
// =============================================================================
`timescale 1ns / 1ps

module fpga_cla4_top #(
    parameter DIV_FAST = 50,
    parameter DIV_SLOW = 16000000,
    parameter DEB      = 1000000
) (
    input  wire        clk,
    input  wire [15:0] sw,
    input  wire [3:0]  btn,
    output wire [15:0] led,
    output reg  [3:0]  probe
);

    wire       clk_adder, slow, unused_toggle;
    wire [1:0] mode;
    board_ctrl #(.DIV_FAST(DIV_FAST), .DIV_SLOW(DIV_SLOW), .DEB(DEB)) u_ctrl (
        .clk(clk), .btn(btn[3:1]), .clk_adder(clk_adder),
        .mode(mode), .slow(slow), .toggle1(unused_toggle)
    );

    // ---------------- Where the inputs come from ----------------------------
    reg [1:0] mode_s = 2'd0, mode_old = 2'd0;      // mode, on the adder's clock
    reg [8:0] idx = 0;                             // which vector we are on
    reg [1:0] warm = 0;                            // wait 3 clocks before checking

    // Directed list: {cin, b, a}
    reg [8:0] rom;
    always @* begin
        case (idx[3:0])
            4'd0:  rom = {1'b0, 4'd0,  4'd15};     // handout: 15 + 0, cin toggling
            4'd1:  rom = {1'b1, 4'd0,  4'd15};
            4'd2:  rom = {1'b0, 4'd0,  4'd15};
            4'd3:  rom = {1'b1, 4'd0,  4'd15};
            4'd4:  rom = {1'b0, 4'd1,  4'd5};      // slowest single-input: 5+1 -> 7+1
            4'd5:  rom = {1'b0, 4'd1,  4'd7};
            4'd6:  rom = {1'b0, 4'd1,  4'd1};      // slowest overall: 1+1 -> 15+9
            4'd7:  rom = {1'b0, 4'd9,  4'd15};
            4'd8:  rom = {1'b1, 4'd1,  4'd1};      // slowest overall: 1+1+1 -> 11+13
            4'd9:  rom = {1'b0, 4'd13, 4'd11};
            4'd10: rom = {1'b0, 4'd0,  4'd0};      // largest add: 0 -> 15+15+1
            4'd11: rom = {1'b1, 4'd15, 4'd15};
            4'd12: rom = {1'b0, 4'd10, 4'd5};      // every bit propagates
            4'd13: rom = {1'b1, 4'd10, 4'd5};
            default: rom = 9'd0;
        endcase
    end

    wire [8:0] auto_in = (mode_s == 2'd1) ? rom : idx;
    wire [8:0] man_in  = {btn[0], sw[7:4], sw[3:0]};

    // Registered, so the logic analyzer sees clean edges on the inputs too (no decoding glitches)
    reg [8:0] in   = 0;
    reg       sync = 1'b0;
    always @(posedge clk_adder) begin
        in   <= (mode_s == 2'd0) ? man_in : auto_in;
        sync <= (idx == 0);
    end
    wire [3:0] a   = in[3:0];
    wire [3:0] b   = in[7:4];
    wire       cin = in[8];

    // ---------------- The Part I circuit ------------------------------------
    wire [3:0] sum;
    wire       cout;
    cla4_reg u_adder (.clk(clk_adder), .a(a), .b(b), .cin(cin), .sum(sum), .cout(cout));

    // ---------------- Self-check: an independent a + b + cin ----------------
    // Two flip-flop stages, so the expected answer lines up with the adder's latency.
    reg [4:0] exp1 = 0, exp2 = 0;
    reg       err  = 1'b0;
    always @(posedge clk_adder) begin
        mode_s   <= mode;
        mode_old <= mode_s;
        exp1     <= a + b + cin;
        exp2     <= exp1;
        if (mode_s != mode_old) begin
            idx  <= 0;
            warm <= 0;
            err  <= 1'b0;
        end else begin
            idx <= (mode_s == 2'd1) ? {5'd0, idx[3:0] + 4'd1} : idx + 9'd1;
            if (warm != 2'd3) warm <= warm + 2'd1;
            else if (mode_s != 2'd0 && {cout, sum} != exp2) err <= 1'b1;
        end
    end

    // ---------------- LEDs and logic-analyzer outputs -------------------------
    assign led = {err, slow, mode == 2'd2, mode == 2'd1, 7'd0, cout, sum};

    always @* begin
        probe[0] = sync;
        case (sw[15:14])
            2'b00:   probe[3:1] = {cout, sum[3], cin};
            2'b01:   probe[3:1] = {sum[2], sum[3], a[1]};
            2'b10:   probe[3:1] = {sum[0], cin, clk_adder};
            default: probe[3:1] = {sum[2], sum[1], sum[0]};
        endcase
    end

endmodule
