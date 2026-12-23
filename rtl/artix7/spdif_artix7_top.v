// Artix-7 top: 100 MHz oscillator, two cascaded MMCMs, mclk = 512 fs.
//   48 kHz:   100 /5 x48 = 960 MHz,  /25   = 38.4 MHz; /1 x16 =  614.40 MHz, /25 = 24.5760 MHz
//   44.1 kHz: 100 /5 x56 = 1120 MHz, /12.5 = 89.6 MHz; /5 x63 = 1128.96 MHz, /50 = 22.5792 MHz
`default_nettype none
module spdif_artix7_top #(
    parameter FS_44K1 = 0
)(
    input  wire clk100_in,
    input  wire rst_n,
    input  wire spdif_in,
    output wire mclk_out,
    output wire spdif_out,
    output wire tracking,
    output wire dpll_locked,
    output wire slip,
    output wire steer_sat
);
    localparam M1 = (FS_44K1 != 0) ? 56.0 : 48.0;
    localparam O1 = (FS_44K1 != 0) ? 12.5 : 25.0;
    localparam P2 = (FS_44K1 != 0) ? 11.161 : 26.042;   // ns
    localparam D2 = (FS_44K1 != 0) ? 5 : 1;
    localparam M2 = (FS_44K1 != 0) ? 63.0 : 16.0;
    localparam O2 = (FS_44K1 != 0) ? 50.0 : 25.0;       // integer: required for fine PS

    wire clk_ib, clk, c1_u, c1, fb1, lk1, c2_u, mclk, fb2, lk2;
    wire psen, psincdec, psdone;
    IBUF u_ib (.I(clk100_in), .O(clk_ib));
    BUFG u_bg (.I(clk_ib), .O(clk));

    MMCME2_ADV #(.BANDWIDTH("HIGH"), .CLKIN1_PERIOD(10.0), .DIVCLK_DIVIDE(5),
        .CLKFBOUT_MULT_F(M1), .CLKOUT0_DIVIDE_F(O1), .COMPENSATION("INTERNAL"))
    u_mmcm1 (.CLKIN1(clk), .CLKIN2(1'b0), .CLKINSEL(1'b1), .CLKFBIN(fb1), .CLKFBOUT(fb1),
        .CLKOUT0(c1_u), .LOCKED(lk1), .RST(!rst_n), .PWRDWN(1'b0),
        .PSCLK(1'b0), .PSEN(1'b0), .PSINCDEC(1'b0),
        .DCLK(1'b0), .DEN(1'b0), .DWE(1'b0), .DADDR(7'd0), .DI(16'd0));
    BUFG u_b1 (.I(c1_u), .O(c1));

    MMCME2_ADV #(.BANDWIDTH("LOW"), .CLKIN1_PERIOD(P2), .DIVCLK_DIVIDE(D2),
        .CLKFBOUT_MULT_F(M2), .CLKOUT0_DIVIDE_F(O2), .CLKOUT0_USE_FINE_PS("TRUE"),
        .COMPENSATION("INTERNAL"))
    u_mmcm2 (.CLKIN1(c1), .CLKIN2(1'b0), .CLKINSEL(1'b1), .CLKFBIN(fb2), .CLKFBOUT(fb2),
        .CLKOUT0(c2_u), .LOCKED(lk2), .RST(!lk1), .PWRDWN(1'b0),
        .PSCLK(clk), .PSEN(psen), .PSINCDEC(psincdec), .PSDONE(psdone),
        .DCLK(1'b0), .DEN(1'b0), .DWE(1'b0), .DADDR(7'd0), .DI(16'd0));
    BUFG u_b2 (.I(c2_u), .O(mclk));

    /* verilator lint_off PINCONNECTEMPTY */
    spdif_mmcm_core #(.FS_44K1(FS_44K1)) u_core (
        .clk(clk), .rst_n(rst_n && lk1 && lk2), .spdif_in(spdif_in), .mclk(mclk),
        .psen(psen), .psincdec(psincdec), .psdone(psdone),
        .spdif_out(spdif_out), .spdif_out_stb(), .dpll_locked(dpll_locked),
        .tracking(tracking), .slip(slip), .steer_sat(steer_sat));
    /* verilator lint_on PINCONNECTEMPTY */

    // forward the clock through an output register for the cleanest pin edge
    ODDR #(.DDR_CLK_EDGE("SAME_EDGE")) u_od (.Q(mclk_out), .C(mclk), .CE(1'b1),
        .D1(1'b1), .D2(1'b0), .R(1'b0), .S(1'b0));
endmodule
`default_nettype wire
