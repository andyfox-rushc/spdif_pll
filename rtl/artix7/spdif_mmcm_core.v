// Clock cleaner with MMCM phase-step steering; no vendor primitives.
`default_nettype none
module spdif_mmcm_core #(
    parameter FS_44K1 = 0,
    parameter T_GEAR0 = 24414,
    parameter T_GEAR1 = 97656
)(
    input  wire clk,
    input  wire rst_n,
    input  wire spdif_in,
    input  wire mclk,
    output wire psen,
    output wire psincdec,
    input  wire psdone,
    output wire spdif_out,
    output wire spdif_out_stb,
    output wire dpll_locked,
    output wire tracking,
    output wire slip,
    output wire steer_sat
);
    // must match FCW_48 / FCW_44 in spdif_clock_cleaner.v
    localparam [39:0] FCW_NOM = (FS_44K1 != 0) ? 40'd124130464729 : 40'd135107988821;
    wire [39:0] fcw;
    /* verilator lint_off UNUSEDSIGNAL */
    wire [39:0] diff = fcw - FCW_NOM;      // loop filter limits this to +/-2^28
    wire        ref_en;                    // delta-sigma outputs unused here
    wire [7:0]  div_n;
    /* verilator lint_on UNUSEDSIGNAL */

    spdif_clock_cleaner #(.T_GEAR0(T_GEAR0), .T_GEAR1(T_GEAR1)) u_core (
        .clk(clk), .rst_n(rst_n), .rate_44k1(FS_44K1 != 0), .spdif_in(spdif_in),
        .ref_en(ref_en), .div_n(div_n), .fcw(fcw), .mclk(mclk),
        .spdif_out(spdif_out), .spdif_out_stb(spdif_out_stb),
        .dpll_locked(dpll_locked), .tracking(tracking), .slip(slip));

    (* ASYNC_REG = "TRUE" *) reg [1:0] rs;
    always @(posedge clk or negedge rst_n) if (!rst_n) rs <= 2'b11; else rs <= {rs[0], 1'b0};

    mmcm_phase_stepper #(.STEP_LOG2((FS_44K1 != 0) ? 35 : 36)) u_step (
        .clk(clk), .rst(rs[1]), .corr($signed(diff[29:0])),
        .psen(psen), .psincdec(psincdec), .psdone(psdone), .saturated(steer_sat));
endmodule
`default_nettype wire
