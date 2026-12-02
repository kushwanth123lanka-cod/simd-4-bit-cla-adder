// =============================================================================
// hdmi_tx.v  --  HDMI (DVI) transmitter for the Boolean board, 640x480 at 60 Hz
// VLSI Design Course Project, Part III.2 (IIIT Hyderabad, Monsoon 2026)
//
//   100 MHz --> MMCM --> 25 MHz pixel clock and 125 MHz serial clock
//   {r, g, b} --> 3 TMDS encoders (10 bits per pixel each)
//            --> 3 serialisers (10 bits per pixel clock, DDR at 125 MHz)
//            --> 3 differential TMDS pairs, plus the 25 MHz clock pair
// Blue carries hsync and vsync during blanking, as DVI requires.
// =============================================================================
`timescale 1ns / 1ps

module hdmi_tx (
    input  wire        clk100,
    input  wire [23:0] rgb,
    input  wire        de,
    input  wire        hs,
    input  wire        vs,
    output wire        pix_clk,      // 25 MHz, for the picture logic
    output wire [2:0]  tx_p,
    output wire [2:0]  tx_n,
    output wire        clk_p,
    output wire        clk_n
);

    // ---- Clocks: VCO = 100 MHz x 10 = 1000 MHz; /8 = 125 MHz, /40 = 25 MHz ----
    wire fb, fb_buf, c5_raw, c1_raw, locked, clk5x;
    MMCME2_BASE #(
        .CLKIN1_PERIOD    (10.0),
        .DIVCLK_DIVIDE    (1),
        .CLKFBOUT_MULT_F  (10.0),
        .CLKOUT0_DIVIDE_F (8.0),
        .CLKOUT1_DIVIDE   (40)
    ) u_mmcm (
        .CLKIN1   (clk100),
        .CLKFBIN  (fb_buf),
        .CLKFBOUT (fb),
        .CLKFBOUTB(),
        .CLKOUT0  (c5_raw),
        .CLKOUT0B (),
        .CLKOUT1  (c1_raw),
        .CLKOUT1B (),
        .CLKOUT2  (), .CLKOUT2B (),
        .CLKOUT3  (), .CLKOUT3B (),
        .CLKOUT4  (), .CLKOUT5  (), .CLKOUT6 (),
        .LOCKED   (locked),
        .PWRDWN   (1'b0),
        .RST      (1'b0)
    );
    BUFG u_bfb (.I(fb),     .O(fb_buf));
    BUFG u_b5  (.I(c5_raw), .O(clk5x));
    BUFG u_b1  (.I(c1_raw), .O(pix_clk));

    // Serialiser reset: held until the MMCM is locked, released on pix_clk
    reg [3:0] rst_sr = 4'hF;
    always @(posedge pix_clk or negedge locked) begin
        if (!locked) rst_sr <= 4'hF;
        else         rst_sr <= {rst_sr[2:0], 1'b0};
    end
    wire rst = rst_sr[3];

    // ---- TMDS encoding: channel 0 = blue, 1 = green, 2 = red ----
    wire [9:0] q_b, q_g, q_r;
    tmds_enc u_enc_b (.clk(pix_clk), .de(de), .d(rgb[7:0]),   .c0(hs),   .c1(vs),   .q(q_b));
    tmds_enc u_enc_g (.clk(pix_clk), .de(de), .d(rgb[15:8]),  .c0(1'b0), .c1(1'b0), .q(q_g));
    tmds_enc u_enc_r (.clk(pix_clk), .de(de), .d(rgb[23:16]), .c0(1'b0), .c1(1'b0), .q(q_r));

    // ---- Serialise and drive the pins ----
    tmds_ser u_ser_b (.clk5x(clk5x), .pix(pix_clk), .rst(rst), .d(q_b),           .p(tx_p[0]), .n(tx_n[0]));
    tmds_ser u_ser_g (.clk5x(clk5x), .pix(pix_clk), .rst(rst), .d(q_g),           .p(tx_p[1]), .n(tx_n[1]));
    tmds_ser u_ser_r (.clk5x(clk5x), .pix(pix_clk), .rst(rst), .d(q_r),           .p(tx_p[2]), .n(tx_n[2]));
    tmds_ser u_ser_c (.clk5x(clk5x), .pix(pix_clk), .rst(rst), .d(10'b0000011111), .p(clk_p),   .n(clk_n));

endmodule

// 10:1 serialiser (two OSERDESE2 in master/slave, DDR) + TMDS output buffer.
// Bit 0 is sent first, as TMDS requires.
module tmds_ser (
    input  wire       clk5x,
    input  wire       pix,
    input  wire       rst,
    input  wire [9:0] d,
    output wire       p,
    output wire       n
);
    wire ser, s1, s2;

    OSERDESE2 #(
        .DATA_RATE_OQ   ("DDR"),
        .DATA_RATE_TQ   ("SDR"),
        .DATA_WIDTH     (10),
        .SERDES_MODE    ("MASTER"),
        .TRISTATE_WIDTH (1),
        .TBYTE_CTL      ("FALSE"),
        .TBYTE_SRC      ("FALSE")
    ) u_master (
        .OQ(ser), .OFB(), .TQ(), .TFB(), .SHIFTOUT1(), .SHIFTOUT2(), .TBYTEOUT(),
        .CLK(clk5x), .CLKDIV(pix),
        .D1(d[0]), .D2(d[1]), .D3(d[2]), .D4(d[3]), .D5(d[4]), .D6(d[5]), .D7(d[6]), .D8(d[7]),
        .OCE(1'b1), .RST(rst),
        .SHIFTIN1(s1), .SHIFTIN2(s2),
        .T1(1'b0), .T2(1'b0), .T3(1'b0), .T4(1'b0), .TBYTEIN(1'b0), .TCE(1'b0)
    );

    OSERDESE2 #(
        .DATA_RATE_OQ   ("DDR"),
        .DATA_RATE_TQ   ("SDR"),
        .DATA_WIDTH     (10),
        .SERDES_MODE    ("SLAVE"),
        .TRISTATE_WIDTH (1),
        .TBYTE_CTL      ("FALSE"),
        .TBYTE_SRC      ("FALSE")
    ) u_slave (
        .OQ(), .OFB(), .TQ(), .TFB(), .SHIFTOUT1(s1), .SHIFTOUT2(s2), .TBYTEOUT(),
        .CLK(clk5x), .CLKDIV(pix),
        .D1(1'b0), .D2(1'b0), .D3(d[8]), .D4(d[9]), .D5(1'b0), .D6(1'b0), .D7(1'b0), .D8(1'b0),
        .OCE(1'b1), .RST(rst),
        .SHIFTIN1(1'b0), .SHIFTIN2(1'b0),
        .T1(1'b0), .T2(1'b0), .T3(1'b0), .T4(1'b0), .TBYTEIN(1'b0), .TCE(1'b0)
    );

    OBUFDS #(.IOSTANDARD("TMDS_33")) u_obuf (.I(ser), .O(p), .OB(n));
endmodule
