// 64-UI elastic buffer with gray-coded pointers. Written at the jittery
// recovered rate, read from the clean clock. Reports its fill level with
// sub-UI resolution; that is the phase error for the slow loop.
`default_nettype none
module elastic_buffer (
    input  wire        clk,
    input  wire        rst,
    input  wire        clear,              // hold empty (>= ~16 mclk cycles)
    input  wire        rd_go,              // start reading
    input  wire        wr_stb,
    input  wire        wr_data,
    input  wire [15:0] wr_phase,           // aligned with wr_stb
    output wire        half_full,
    output reg         fill_stb,
    output reg  [22:0] fill,               // UI, 7.16 unsigned

    input  wire        mclk,               // clean clock, 4 x UI rate
    input  wire        mrst,
    output reg         rd_stb,
    output reg         rd_data
);
    reg        mem [0:63];
    reg [6:0]  wp;
    reg [15:0] ph;

    always @(posedge clk) if (wr_stb) mem[wp[5:0]] <= wr_data;
    always @(posedge clk)
        if (rst || clear) begin wp <= 7'd0; ph <= 16'd0; end
        else begin
            if (wr_stb) wp <= wp + 7'd1;
            ph <= wr_phase;                // keeps {wp,ph} coherent
        end
    assign half_full = wp[5];

    // ---- read side (mclk) ----
    (* ASYNC_REG = "TRUE" *) reg [1:0] go_s;
    reg  [1:0] div;
    reg  [6:0] rp, rp_gray;
    wire [6:0] rp_nxt = rp + 7'd1;
    always @(posedge mclk)
        if (mrst) go_s <= 2'd0; else go_s <= {go_s[0], rd_go};
    always @(posedge mclk)
        if (mrst || !go_s[1]) begin
            div <= 2'd0; rp <= 7'd0; rp_gray <= 7'd0;
            rd_stb <= 1'b0; rd_data <= 1'b0;
        end else begin
            div    <= div + 2'd1;
            rd_stb <= 1'b0;
            if (div == 2'd3) begin
                rd_data <= mem[rp[5:0]];
                rd_stb  <= 1'b1;
                rp      <= rp_nxt;
                rp_gray <= rp_nxt ^ (rp_nxt >> 1);
            end
        end

    // ---- fill measurement (clk): sampled each time the read pointer moves ----
    (* ASYNC_REG = "TRUE" *) reg [6:0] g0, g1;
    reg [6:0] g2;
    wire [6:0] rb;
    assign rb[6] = g1[6];
    genvar i;
    generate for (i = 0; i < 6; i = i + 1) begin : g2b
        assign rb[i] = ^g1[6:i];
    end endgenerate
    always @(posedge clk)
        if (rst) begin
            g0 <= 7'd0; g1 <= 7'd0; g2 <= 7'd0; fill_stb <= 1'b0; fill <= 23'd0;
        end else begin
            g0 <= rp_gray; g1 <= g0; g2 <= g1;
            fill_stb <= (g1 != g2) && !clear;
            if (g1 != g2) fill <= {wp, ph} - {rb, 16'd0};
        end
endmodule
`default_nettype wire
