// =============================================================================
// hdmi_roll_scope.v  --  rolling timing diagram + equation panel for HDMI
// VLSI Design Course Project, Part III.2 (IIIT Hyderabad, Monsoon 2026)
//
// Recorder (100 MHz clk domain): once per adder clock, 120 ns after its rising
// edge, it stores one 32-bit word
//     sig = {err, trig, cout1, cout0, cin1, simd, cin, S[7:0], B[7:0], A[7:0]}
// in a 32-entry history (one entry = one adder clock).
//
// Screen (640x480 at 60 Hz, 25 MHz pixel clock):
//   * timing diagram, one 32-pixel cell per adder clock, newest at the right
//       - slow clock (about 3 Hz): the diagram rolls smoothly to the left
//       - fast clock (1 MHz): the window is locked to the trigger, so the
//         directed vector list stands still
//   * shaded cells follow one addition: inputs (k = 3), CIN1 one clock later
//     (k = 2), sum and carries two clocks later (k = 1)
//   * below, that addition written as an equation in hex and decimal:
//       8-bit mode:  AA + BB + C = SSS
//       dual mode:   FIRST HALF  a + b + CIN  = cs   (bits 3..0)
//                    SECOND HALF a + b + CIN1 = cs   (bits 7..4)
// PART = 2 for the SIMD adder (8-bit buses), PART = 1 for the 4-bit adder.
// =============================================================================
`timescale 1ns / 1ps

module hdmi_roll_scope #(
    parameter            PART     = 2,
    parameter [8*32-1:0] TITLE1   = "KUSHWANTH_LANKA-2025102072-P3-II",
    parameter [8*32-1:0] TITLE2S  = "SIMD 8-BIT ADDER   ROLLING VIEW ",
    parameter [8*32-1:0] TITLE2F  = "SIMD 8-BIT ADDER   1 MHZ, STILL ",
    parameter            ROLL_DIV = 1000000      // clk cycles per pixel of rolling
) (
    input  wire        clk,
    input  wire        clk_adder,
    input  wire        slow,          // 1 = slow adder clock (rolling)
    input  wire [31:0] sig,
    input  wire        pix,
    output reg  [23:0] rgb = 0,
    output reg         de  = 0,
    output reg         hs  = 1,
    output reg         vs  = 1
);
    localparam TRIGB = 29;

    // ======================= 1. Recorder (clk domain) =======================
    reg        ca_d = 1'b0;
    reg  [6:0] ph   = 7'd127;
    reg        wen  = 1'b0;
    reg [19:0] sc   = 0;               // rolling prescaler
    reg  [5:0] off  = 6'd32;           // pixels rolled since the last clock edge
    always @(posedge clk) begin
        ca_d <= clk_adder;
        if (clk_adder && !ca_d) begin
            ph  <= 7'd0;
            sc  <= 20'd0;
            off <= 6'd0;
        end else begin
            if (ph != 7'd127) ph <= ph + 7'd1;
            if (sc == ROLL_DIV - 1) begin
                sc <= 20'd0;
                if (off != 6'd32) off <= off + 6'd1;
            end else begin
                sc <= sc + 20'd1;
            end
        end
        wen <= (ph == 7'd12);
    end

    reg [31:0] hist [0:31];
    integer k;
    initial for (k = 0; k < 32; k = k + 1) hist[k] = 32'd0;
    reg [4:0] wp = 0, newest = 0, trig_at = 0;
    reg       prev_t = 1'b0;
    always @(posedge clk) begin
        if (wen) begin
            hist[wp] <= sig;
            newest   <= wp;
            wp       <= wp + 5'd1;
            prev_t   <= sig[TRIGB];
            if (sig[TRIGB] && !prev_t) trig_at <= wp;
        end
    end

    // ======================= 2. Picture (pix domain) ========================
    reg [9:0] hx = 0, vy = 0;
    always @(posedge pix) begin
        if (hx == 10'd799) begin
            hx <= 10'd0;
            vy <= (vy == 10'd524) ? 10'd0 : vy + 10'd1;
        end else begin
            hx <= hx + 10'd1;
        end
    end

    // Frame values, taken once per frame so the picture never tears
    reg       slow_p = 1'b0;
    reg [4:0] base   = 0;              // history entry drawn as k = 0
    reg [5:0] offp   = 6'd32;
    reg [31:0] e_in = 0, e_mid = 0, e_out = 0;   // entries k = 3, 2, 1
    always @(posedge pix) begin
        if (hx == 10'd0 && vy == 10'd0) begin
            slow_p <= slow;
            base   <= slow ? newest : (trig_at + 5'd14);
            offp   <= slow ? off : 6'd32;
        end
        if (hx == 10'd1 && vy == 10'd0) begin
            e_in  <= hist[base - 5'd3];
            e_mid <= hist[base - 5'd2];
            e_out <= hist[base - 5'd1];
        end
    end

    localparam X0 = 112, X1 = 624;                  // diagram x range
    localparam NR  = (PART == 2) ? 9  : 6;          // rows
    localparam RH  = (PART == 2) ? 28 : 36;         // row height
    localparam RY0 = (PART == 2) ? 66 : 68;         // first row
    localparam YH  = (PART == 2) ? 5  : 7;          // high level inside a row
    localparam YL  = (PART == 2) ? 22 : 28;         // low level inside a row
    localparam TY  = (PART == 2) ? 3  : 7;          // hex text top inside a row
    localparam LBY = (PART == 2) ? 2  : 6;          // row name top

    // Stage A: which history entry this pixel shows
    wire [9:0] ua = X1 - hx;                        // distance from the right edge
    wire [9:0] wa = ua + 10'd31 - offp;             // = 32k + (31 - cx)
    reg  [4:0] ka = 0, cxa = 0;
    reg  [4:0] ia = 0;
    reg  [9:0] hx1 = 0, vy1 = 0;
    always @(posedge pix) begin
        ka  <= wa[9:5];
        cxa <= 5'd31 - wa[4:0];
        ia  <= base - wa[9:5];
        hx1 <= hx;
        vy1 <= vy;
    end

    // Stage B: read this clock and the one before
    reg [31:0] cur = 0, prv = 0;
    reg  [4:0] kb = 0, cxb = 0;
    reg  [9:0] hx2 = 0, vy2 = 0;
    always @(posedge pix) begin
        cur <= hist[ia];
        prv <= hist[ia - 5'd1];
        kb  <= ka;
        cxb <= cxa;
        hx2 <= hx1;
        vy2 <= vy1;
    end

    // ---------------- Stage C: colour ----------------
    localparam [6143:0] FONT = 6144'h0000007C0000000000000000000000000000000000000000000000380808080808380000000000000000000000000000_0000003820202020203800000000007C40201008047C0000000000101010102844440000000000444428102844440000_0000002854545444444400000000001028444444444400000000003844444444444400000000001010101010107C0000_0000007804043840403C0000000000444850784444780000000000344854444444380000000000404040784444780000_00000038444444444438000000000044444C54644444000000000044444454546C4400000000007C4040404040400000_0000004448506050484400000000003048080808081C00000000003810101010103800000000004444447C4444440000_0000003C44445C40443800000000004040407840407C00000000007C40407840407C0000000000704844444448700000_0000003844404040443800000000007844447844447800000000004444447C4444380000000000000000000000000000_00000000000000000000000000000000000000000000000000000000007C007C00000000000000000000000000000000_0000000000000000000000000000000030300030300000000000003008043C4444380000000000384444384444380000_0000002020201008047C00000000003844447840201800000000003844040478407C000000000008087C482818080000_0000003844040810087C00000000007C2010080444380000000000381010101030100000000000384464544C44380000_0000000040201008040000000000003030000000000000000000000000007C0000000000000000201030000000000000_0000000010107C1010000000000000000000000000000000000000201008080810200000000000081020202010080000_000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000_000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000;
    function fontbit(input [7:0] ch, input [3:0] row, input [2:0] col);
        reg [9:0] idx;
        begin
            if (ch < 8'd32 || ch > 8'd95 || row > 4'd11) fontbit = 1'b0;
            else begin
                idx     = (ch - 8'd32) * 10'd12 + row;
                fontbit = FONT[idx * 8 + (7 - col)];
            end
        end
    endfunction
    function [7:0] hexch(input [3:0] n);
        hexch = (n < 4'd10) ? (8'd48 + n) : (8'd55 + n);
    endfunction
    // decimal digit d (0 = ones, 1 = tens, 2 = hundreds) of v, blank if leading zero
    function [7:0] decch(input [8:0] v, input [1:0] d);
        reg [3:0] h, t, o;
        begin
            h = v / 100;  t = (v / 10) % 10;  o = v % 10;
            case (d)
                2'd0:    decch = 8'd48 + o;
                2'd1:    decch = (v >= 10)  ? 8'd48 + t : 8'd32;
                default: decch = (v >= 100) ? 8'd48 + h : 8'd32;
            endcase
        end
    endfunction

    // Row table: kind 0 = clock, 1 = bit, 2 = bus; src = bit number or bus number
    reg [1:0] kind; reg [4:0] src; reg [2:0] shk; reg [23:0] rcol; reg [47:0] rname;
    wire [9:0] ry  = vy2 - RY0;
    wire [3:0] r   = ry / RH;
    wire [5:0] yr  = ry - r * RH;
    wire in_rows = (vy2 >= RY0) && (vy2 < RY0 + RH * NR);
    always @* begin
        kind = 2'd1; src = 5'd24; shk = 3'd0; rcol = 24'hFFFFFF; rname = "      ";
        if (PART == 2) begin
            case (r)
                4'd0: begin kind=0; rcol=24'hA0AAB8; rname="CLK   "; end
                4'd1: begin kind=2; src=0;  shk=3; rcol=24'hA8D8FF; rname="A     "; end
                4'd2: begin kind=2; src=1;  shk=3; rcol=24'hC0FFA0; rname="B     "; end
                4'd3: begin kind=1; src=24; shk=3; rcol=24'h40E0FF; rname="CIN   "; end
                4'd4: begin kind=1; src=25; shk=3; rcol=24'hFFE040; rname="SIMD  "; end
                4'd5: begin kind=1; src=26; shk=2; rcol=24'h70FF70; rname="CIN1  "; end
                4'd6: begin kind=2; src=2;  shk=1; rcol=24'hFFFFFF; rname="SUM   "; end
                4'd7: begin kind=1; src=27; shk=1; rcol=24'hFF70FF; rname="COUT0 "; end
                default: begin kind=1; src=28; shk=1; rcol=24'h70A8FF; rname="COUT1 "; end
            endcase
        end else begin
            case (r)
                4'd0: begin kind=0; rcol=24'hA0AAB8; rname="CLK   "; end
                4'd1: begin kind=2; src=0;  shk=3; rcol=24'hA8D8FF; rname="A     "; end
                4'd2: begin kind=2; src=1;  shk=3; rcol=24'hC0FFA0; rname="B     "; end
                4'd3: begin kind=1; src=24; shk=3; rcol=24'h40E0FF; rname="CIN   "; end
                4'd4: begin kind=2; src=2;  shk=1; rcol=24'hFFFFFF; rname="SUM   "; end
                default: begin kind=1; src=27; shk=1; rcol=24'hFF70FF; rname="COUT  "; end
            endcase
        end
    end

    wire in_plot = in_rows && (hx2 >= X0) && (hx2 < X1);
    wire [7:0] bcur = (src[1:0] == 2'd0) ? cur[7:0] : (src[1:0] == 2'd1) ? cur[15:8] : cur[23:16];
    wire       vcur = cur[src];
    wire       vprv = prv[src];
    wire lvl_h = (yr == YH) || (yr == YH + 1);
    wire lvl_l = (yr == YL) || (yr == YL + 1);
    wire vert  = (yr >= YH) && (yr <= YL + 1);
    // clock row: high in the first half of each cell
    wire clkpix = (cxb < 5'd16) ? lvl_h : lvl_l;
    wire clkedg = ((cxb == 5'd0) || (cxb == 5'd16)) && vert;
    // bit rows
    wire bitpix = (vcur ? lvl_h : lvl_l) || ((cxb == 5'd0) && (vcur != vprv) && vert);
    // bus rows: two lines, a divider at each clock, hex value inside
    wire [5:0] ty   = yr - TY;
    wire       tyok = (yr >= TY) && (yr < TY + 24);
    wire       dsel = (cxb >= 5'd15);
    wire [4:0] cxo  = (PART == 2) ? (dsel ? cxb - 5'd14 : cxb - 5'd3) : cxb - 5'd8;
    wire       txok = (PART == 2) ? (cxb >= 5'd3 && cxb < 5'd30) : (cxb >= 5'd8 && cxb < 5'd24);
    wire [3:0] nib  = (PART == 2) ? (dsel ? bcur[3:0] : bcur[7:4]) : bcur[3:0];
    wire buspix = lvl_h || lvl_l || ((cxb == 5'd0) && vert) ||
                  (tyok && txok && fontbit(hexch(nib), ty[4:1], cxo[3:1]));
    wire trace  = in_plot && ((kind == 2'd0) ? (clkpix || clkedg) : (kind == 2'd1) ? bitpix : buspix);
    wire shade  = in_plot && (kb == shk) && (shk != 3'd0) && (yr >= 1) && (yr < RH - 1);
    wire grid   = in_plot && (cxb == 5'd0) && vy2[0];

    // ---------------- text ----------------
    // equation values (from entries k = 3, 2, 1)
    wire [7:0] eA  = e_in[7:0],  eB = e_in[15:8];
    wire       eC  = e_in[24],   eS = e_in[25];
    wire       eC1 = e_mid[26];
    wire [7:0] eSum = e_out[23:16];
    wire       eC0 = e_out[27],  eCo1 = e_out[28];
    wire [8:0] r8   = {eCo1, eSum};                     // 8-bit result
    wire [4:0] rlo  = {eC0,  eSum[3:0]};                // first half result
    wire [4:0] rhi  = {eCo1, eSum[7:4]};                // second half result
    wire [4:0] r4   = {eC0,  eSum[3:0]};                // Part I result (cout in bit 27)
    wire       errn = e_out[30];

    // generic text line: origin (x0, y0), scale sc, returns the char index and glyph position
    reg [7:0] ch; reg [3:0] grow; reg [2:0] gcol; reg tin; reg [23:0] tcol;
    reg [9:0] gx, gy; reg [5:0] ci;
    always @* begin
        ch = 8'd32; grow = 0; gcol = 0; tin = 1'b0; tcol = 24'hF0F0F0; gx = 0; gy = 0; ci = 0;
        // titles, 2x
        if (vy2 >= 6 && vy2 < 30 && hx2 >= 32 && hx2 < 544) begin
            gx = hx2 - 32; gy = vy2 - 6; ci = gx[9:4]; tin = 1'b1;
            ch = TITLE1[8*(31 - ci) +: 8];
        end else if (vy2 >= 34 && vy2 < 58 && hx2 >= 32 && hx2 < 544) begin
            gx = hx2 - 32; gy = vy2 - 34; ci = gx[9:4]; tin = 1'b1;
            ch = slow_p ? TITLE2S[8*(31 - ci) +: 8] : TITLE2F[8*(31 - ci) +: 8];
        end else if (vy2 >= 34 && vy2 < 58 && hx2 >= 576 && hx2 < 624) begin
            gx = hx2 - 576; gy = vy2 - 34; ci = gx[9:4]; tin = 1'b1;
            tcol = errn ? 24'hFF4848 : 24'h70FF70;
            ch = errn ? ((ci == 0) ? "E" : (ci == 1) ? "R" : "R") : ((ci == 0) ? "O" : (ci == 1) ? "K" : " ");
        end
        // row names, 2x
        else if (in_rows && hx2 >= 8 && hx2 < 104 && yr >= LBY && yr < LBY + 24) begin
            gx = hx2 - 8; gy = yr - LBY; ci = gx[9:4]; tin = 1'b1; tcol = rcol;
            ch = rname[8*(5 - ci) +: 8];
        end
        else if (PART == 2) begin
            if (vy2 >= 332 && vy2 < 356 && hx2 >= 32 && hx2 < 480) begin           // mode line
                gx = hx2 - 32; gy = vy2 - 332; ci = gx[9:4]; tin = 1'b1; tcol = 24'hFFE040;
                ch = eS ? (("TWO 4-BIT ADDERS  (SIMD = 1)") >> (8*(27 - ci))) & 8'hFF
                        : (("8-BIT MODE  (SIMD = 0)      ") >> (8*(27 - ci))) & 8'hFF;
            end else if (!eS && vy2 >= 366 && vy2 < 402 && hx2 >= 32 && hx2 < 440) begin   // AA + BB + C = SSS, 3x
                gx = (hx2 - 32) / 3; gy = (vy2 - 366) / 3; ci = gx[9:3]; tin = 1'b1;
                case (ci)
                    0: ch = hexch(eA[7:4]);  1: ch = hexch(eA[3:0]);  3: ch = "+";
                    5: ch = hexch(eB[7:4]);  6: ch = hexch(eB[3:0]);  8: ch = "+";
                    10: ch = eC ? "1" : "0"; 12: ch = "=";
                    14: ch = r8[8] ? "1" : "0"; 15: ch = hexch(r8[7:4]); 16: ch = hexch(r8[3:0]);
                    default: ch = " ";
                endcase
            end else if (!eS && vy2 >= 412 && vy2 < 436 && hx2 >= 32 && hx2 < 336) begin   // decimal, 2x
                gx = hx2 - 32; gy = vy2 - 412; ci = gx[9:4]; tin = 1'b1; tcol = 24'hB0B8C4;
                case (ci)
                    0: ch = decch(eA, 2); 1: ch = decch(eA, 1); 2: ch = decch(eA, 0); 4: ch = "+";
                    6: ch = decch(eB, 2); 7: ch = decch(eB, 1); 8: ch = decch(eB, 0); 10: ch = "+";
                    12: ch = eC ? "1" : "0"; 14: ch = "=";
                    16: ch = decch(r8, 2); 17: ch = decch(r8, 1); 18: ch = decch(r8, 0);
                    default: ch = " ";
                endcase
            end else if (eS && ((vy2 >= 368 && vy2 < 392) || (vy2 >= 408 && vy2 < 432)) && hx2 >= 16 && hx2 < 192) begin  // labels
                gx = hx2 - 16; gy = (vy2 >= 408) ? vy2 - 408 : vy2 - 368; ci = gx[9:4]; tin = 1'b1; tcol = 24'hB0B8C4;
                ch = (vy2 >= 408) ? (("SECOND HALF") >> (8*(10 - ci))) & 8'hFF
                                  : (("FIRST HALF ") >> (8*(10 - ci))) & 8'hFF;
            end else if (eS && ((vy2 >= 362 && vy2 < 398) || (vy2 >= 402 && vy2 < 438)) && hx2 >= 208 && hx2 < 544) begin // a + b + c = cs, 3x
                gx = (hx2 - 208) / 3; gy = (vy2 >= 402) ? (vy2 - 402) / 3 : (vy2 - 362) / 3; ci = gx[9:3]; tin = 1'b1;
                case (ci)
                    0:  ch = hexch((vy2 >= 402) ? eA[7:4] : eA[3:0]);  2: ch = "+";
                    4:  ch = hexch((vy2 >= 402) ? eB[7:4] : eB[3:0]);  6: ch = "+";
                    8:  ch = ((vy2 >= 402) ? eC1 : eC) ? "1" : "0";     10: ch = "=";
                    12: ch = ((vy2 >= 402) ? rhi[4] : rlo[4]) ? "1" : "0";
                    13: ch = hexch((vy2 >= 402) ? rhi[3:0] : rlo[3:0]);
                    default: ch = " ";
                endcase
            end else if (eS && vy2 >= 446 && vy2 < 470 && hx2 >= 32 && hx2 < 608) begin   // decimal, 2x
                gx = hx2 - 32; gy = vy2 - 446; ci = gx[9:4]; tin = 1'b1; tcol = 24'hB0B8C4;
                case (ci)
                    0:  ch = decch(eA[3:0], 1); 1: ch = decch(eA[3:0], 0); 3: ch = "+";
                    5:  ch = decch(eB[3:0], 1); 6: ch = decch(eB[3:0], 0); 8: ch = "+";
                    10: ch = eC ? "1" : "0";    12: ch = "=";
                    14: ch = decch(rlo, 1);     15: ch = decch(rlo, 0);
                    20: ch = decch(eA[7:4], 1); 21: ch = decch(eA[7:4], 0); 23: ch = "+";
                    25: ch = decch(eB[7:4], 1); 26: ch = decch(eB[7:4], 0); 28: ch = "+";
                    30: ch = eC1 ? "1" : "0";   32: ch = "=";
                    34: ch = decch(rhi, 1);     35: ch = decch(rhi, 0);
                    default: ch = " ";
                endcase
            end
        end else begin
            if (vy2 >= 298 && vy2 < 322 && hx2 >= 32 && hx2 < 288) begin              // heading
                gx = hx2 - 32; gy = vy2 - 298; ci = gx[9:4]; tin = 1'b1; tcol = 24'hB0B8C4;
                ch = (("LATEST ADDITION ") >> (8*(15 - ci))) & 8'hFF;
            end else if (vy2 >= 332 && vy2 < 392 && hx2 >= 32 && hx2 < 592) begin     // a + b + c = cs, 5x
                gx = (hx2 - 32) / 5; gy = (vy2 - 332) / 5; ci = gx[9:3]; tin = 1'b1;
                case (ci)
                    0: ch = hexch(eA[3:0]);  2: ch = "+";
                    4: ch = hexch(eB[3:0]);  6: ch = "+";
                    8: ch = eC ? "1" : "0";  10: ch = "=";
                    12: ch = r4[4] ? "1" : "0"; 13: ch = hexch(r4[3:0]);
                    default: ch = " ";
                endcase
            end else if (vy2 >= 402 && vy2 < 426 && hx2 >= 32 && hx2 < 288) begin     // decimal
                gx = hx2 - 32; gy = vy2 - 402; ci = gx[9:4]; tin = 1'b1; tcol = 24'hB0B8C4;
                case (ci)
                    0:  ch = decch(eA[3:0], 1); 1: ch = decch(eA[3:0], 0); 3: ch = "+";
                    5:  ch = decch(eB[3:0], 1); 6: ch = decch(eB[3:0], 0); 8: ch = "+";
                    10: ch = eC ? "1" : "0";    12: ch = "=";
                    14: ch = decch(r4, 1);      15: ch = decch(r4, 0);
                    default: ch = " ";
                endcase
            end else if (vy2 >= 456 && vy2 < 480 && hx2 >= 32 && hx2 < 608) begin     // footer
                gx = hx2 - 32; gy = vy2 - 456; ci = gx[9:4]; tin = 1'b1; tcol = 24'hB0B8C4;
                ch = (("SHADED = INPUTS, RESULT 2 CLKS LATER") >> (8*(35 - ci))) & 8'hFF;
            end
        end
        grow = gy[4:1];  gcol = gx[3:1];
        // the 3x and 5x lines were divided already: one glyph pixel per gx/gy step
        if ((PART == 2) && ((!eS && vy2 >= 366 && vy2 < 402 && hx2 >= 32 && hx2 < 440) ||
                            (eS && ((vy2 >= 362 && vy2 < 398) || (vy2 >= 402 && vy2 < 438)) && hx2 >= 208 && hx2 < 544))) begin
            grow = gy[3:0]; gcol = gx[2:0];
        end
        if ((PART == 1) && vy2 >= 332 && vy2 < 392 && hx2 >= 32 && hx2 < 592) begin
            grow = gy[3:0]; gcol = gx[2:0];
        end
    end
    wire txtpix = tin && fontbit(ch, grow, gcol);
    wire sep    = (hx2 >= 16 && hx2 < 624) && (vy2 == ((PART == 2) ? 326 : 292));

    reg [23:0] color;
    always @* begin
        if      (txtpix) color = tcol;
        else if (trace)  color = rcol;
        else if (shade)  color = 24'h3A2E10;
        else if (grid || sep) color = 24'h3A4656;
        else             color = 24'h10161E;
    end

    always @(posedge pix) begin
        rgb <= ((hx2 < 640) && (vy2 < 480)) ? color : 24'h000000;
        de  <= (hx2 < 640) && (vy2 < 480);
        hs  <= ~((hx2 >= 656) && (hx2 < 752));
        vs  <= ~((vy2 >= 490) && (vy2 < 492));
    end

endmodule
