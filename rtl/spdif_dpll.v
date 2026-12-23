// Fast digital PLL: oversamples the S/PDIF input and recovers one raw
// biphase bit per UI (UI = 1/(128*fs)). Deliberately tracks the input jitter.
`default_nettype none
module spdif_dpll #(
    parameter NO_EDGE_LIMIT = 255          // clk cycles without an edge = signal lost
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        spdif_in,           // asynchronous
    input  wire [31:0] nco_nom,            // 2^32 * f_UI / f_clk
    output reg         bit_stb,            // one pulse per UI
    output reg         bit_data,           // raw biphase level
    output reg  [15:0] bit_phase,          // fraction of a UI since bit_stb
    output reg         locked
);
    reg [3:0] s;
    always @(posedge clk)
        if (rst) s <= 4'd0; else s <= {s[2:0], spdif_in};
    wire edge_det = s[2] ^ s[3];

    // Phase wraps at mid-eye, so input edges belong at phase 0.5.
    reg         [31:0] acc;
    reg  signed [31:0] integ;
    wire signed [31:0] perr  = $signed(32'h8000_0000 - acc);
    wire signed [31:0] lim   = $signed({9'd0, nco_nom[31:9]});     // +/-0.2 %
    wire signed [31:0] i_nxt = integ + (perr >>> 16);
    wire signed [31:0] corr  = edge_det ? (perr >>> 4) : 32'sd0;
    // step is always positive (|corr| <= 1/32 UI), so the phase never runs backwards
    wire        [31:0] step  = nco_nom + integ + corr;
    wire        [32:0] sum   = {1'b0, acc} + {1'b0, step};

    always @(posedge clk)
        if (rst) begin
            acc <= 32'd0; integ <= 32'sd0;
            bit_stb <= 1'b0; bit_data <= 1'b0; bit_phase <= 16'd0;
        end else begin
            acc       <= sum[31:0];
            bit_stb   <= sum[32];
            bit_phase <= sum[31:16];
            if (sum[32]) bit_data <= s[2];
            if (edge_det)
                integ <= (i_nxt > lim) ? lim : (i_nxt < -lim) ? -lim : i_nxt;
        end

    // Lock detector: leaky count of edges landing within +/-0.25 UI of target
    wire good = (perr[31] == perr[30]);
    reg [12:0] q;
    reg [7:0]  idle;
    always @(posedge clk)
        if (rst) begin
            q <= 13'd0; idle <= 8'd0; locked <= 1'b0;
        end else begin
            if (edge_det)                     idle <= 8'd0;
            else if (idle != NO_EDGE_LIMIT[7:0]) idle <= idle + 8'd1;

            if (idle == NO_EDGE_LIMIT[7:0])   q <= 13'd0;
            else if (edge_det) begin
                if (good) begin if (q != 13'h1fff) q <= q + 13'd1; end
                else            q <= (q > 13'd16) ? q - 13'd16 : 13'd0;
            end
            if (q == 13'h1fff)     locked <= 1'b1;
            else if (q < 13'd4096) locked <= 1'b0;
        end
endmodule
`default_nettype wire
