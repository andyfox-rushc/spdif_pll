// S/PDIF clock cleaner, after P. Lesso, "A high performance S/PDIF receiver",
// AES 121st Convention, 2006.
//
// External analogue fractional-N PLL:
//   reference = clk/8 = 12.5 MHz, feedback divider = div_n (new value per ref_en)
//   VCO = 64 x UI rate (393.216 MHz at 48 kHz), mclk = VCO/16 = 512 fs
`default_nettype none
module spdif_clock_cleaner #(
    parameter T_GEAR0 = 24414,
    parameter T_GEAR1 = 97656
)(
    input  wire        clk,                // 100 MHz, low-jitter crystal
    input  wire        rst_n,
    input  wire        rate_44k1,          // 0 = 48 kHz, 1 = 44.1 kHz; reset after changing
    input  wire        spdif_in,

    output reg         ref_en,
    output wire [7:0]  div_n,
    output wire [39:0] fcw,                // same ratio, unmodulated (8.32)

    input  wire        mclk,               // clean 512 fs from the PLL
    output wire        spdif_out,          // retimed raw biphase stream
    output wire        spdif_out_stb,      // one mclk pulse per UI

    output wire        dpll_locked,
    output wire        tracking,
    output reg         slip                // pulses when the buffer had to restart
);
    localparam [31:0] NCO_48  = 32'd263882791;       // 6.1440 MHz / 100 MHz
    localparam [31:0] NCO_44  = 32'd242442314;       // 5.6448 MHz / 100 MHz
    localparam [39:0] FCW_48  = 40'd135107988821;    // 31.457280
    localparam [39:0] FCW_44  = 40'd124130464729;    // 28.901376

    (* ASYNC_REG = "TRUE" *) reg [1:0] rs, mrs;
    always @(posedge clk  or negedge rst_n) if (!rst_n) rs  <= 2'b11; else rs  <= {rs[0], 1'b0};
    always @(posedge mclk or negedge rst_n) if (!rst_n) mrs <= 2'b11; else mrs <= {mrs[0], 1'b0};
    wire rst = rs[1];

    reg [2:0] refcnt;
    always @(posedge clk)
        if (rst) begin refcnt <= 3'd0; ref_en <= 1'b0; end
        else begin refcnt <= refcnt + 3'd1; ref_en <= &refcnt; end

    wire bit_stb, bit_data;
    wire [15:0] bit_phase;
    spdif_dpll u_dpll (.clk(clk), .rst(rst), .spdif_in(spdif_in),
        .nco_nom(rate_44k1 ? NCO_44 : NCO_48),
        .bit_stb(bit_stb), .bit_data(bit_data), .bit_phase(bit_phase), .locked(dpll_locked));

    // Buffer sequencing: clear -> fill to half -> run
    localparam CLEAR = 2'd0, FILL = 2'd1, RUN = 2'd2;
    reg  [1:0] st;
    reg  [7:0] hold;
    wire half_full, fill_stb;
    wire [22:0] fill;
    wire bad_fill = fill_stb && (fill[22:16] < 7'd3 || fill[22:16] > 7'd60);
    always @(posedge clk)
        if (rst) begin st <= CLEAR; hold <= 8'd0; slip <= 1'b0; end
        else begin
            slip <= 1'b0;
            case (st)
                CLEAR: if (!dpll_locked) hold <= 8'd0;
                       else begin hold <= hold + 8'd1; if (&hold) st <= FILL; end
                FILL:  if (!dpll_locked) st <= CLEAR; else if (half_full) st <= RUN;
                default: if (!dpll_locked) st <= CLEAR;
                         else if (bad_fill) begin st <= CLEAR; slip <= 1'b1; end
            endcase
        end

    elastic_buffer u_eb (.clk(clk), .rst(rst), .clear(st == CLEAR), .rd_go(st == RUN),
        .wr_stb(bit_stb), .wr_data(bit_data), .wr_phase(bit_phase),
        .half_full(half_full), .fill_stb(fill_stb), .fill(fill),
        .mclk(mclk), .mrst(mrs[1]), .rd_stb(spdif_out_stb), .rd_data(spdif_out));

    loop_filter #(.T_GEAR0(T_GEAR0), .T_GEAR1(T_GEAR1)) u_lf (
        .clk(clk), .rst(rst), .run(st == RUN), .fill_stb(fill_stb), .fill(fill),
        .fcw_nom(rate_44k1 ? FCW_44 : FCW_48), .fcw(fcw), .tracking(tracking));

    dsm_mash111 u_dsm (.clk(clk), .rst(rst), .en(ref_en), .fcw(fcw), .div_n(div_n));
endmodule
`default_nettype wire
