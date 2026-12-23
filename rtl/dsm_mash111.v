// Third-order MASH 1-1-1 delta-sigma modulator for the fractional-N divider.
`default_nettype none
module dsm_mash111 (
    input  wire        clk,
    input  wire        rst,
    input  wire        en,                 // once per PLL reference cycle
    input  wire [39:0] fcw,                // 8.32
    output reg  [7:0]  div_n
);
    reg [31:0] a1, a2, a3;
    reg        c2_d, c3_d, c3_dd;
    wire [32:0] s1 = {1'b0, a1} + {1'b0, fcw[31:0]};
    wire [32:0] s2 = {1'b0, a2} + {1'b0, s1[31:0]};
    wire [32:0] s3 = {1'b0, a3} + {1'b0, s2[31:0]};
    always @(posedge clk)
        if (rst) begin
            a1 <= 32'd1; a2 <= 32'd0; a3 <= 32'd0;
            c2_d <= 1'b0; c3_d <= 1'b0; c3_dd <= 1'b0; div_n <= fcw[39:32];
        end else if (en) begin
            a1 <= s1[31:0]; a2 <= s2[31:0]; a3 <= s3[31:0];
            c2_d <= s2[32]; c3_d <= s3[32]; c3_dd <= c3_d;
            // c1 + (1-z^-1)c2 + (1-z^-1)^2 c3
            div_n <= fcw[39:32] + {7'd0, s1[32]}
                   + {7'd0, s2[32]} - {7'd0, c2_d}
                   + {7'd0, s3[32]} - {6'd0, c3_d, 1'b0} + {7'd0, c3_dd};
        end
endmodule
`default_nettype wire
