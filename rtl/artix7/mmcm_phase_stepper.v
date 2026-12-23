// Steers an MMCM output frequency by issuing dynamic fine phase steps.
// One step = 1/56 of a VCO period. PSINCDEC=1 delays the output (slower),
// PSINCDEC=0 advances it (faster).
`default_nettype none
module mmcm_phase_stepper #(
    // STEP_LOG2: one phase step in accumulator units. With inc = 175*corr,
    //   steps/clk = corr/2^32 * 56*f_VCO/(f_clk*N_nom)
    //   48 kHz:   f_VCO =  614.40 MHz -> ratio 175/16 -> 36
    //   44.1 kHz: f_VCO = 1128.96 MHz -> ratio 175/8  -> 35
    parameter STEP_LOG2 = 36
)(
    input  wire               clk,         // also PSCLK
    input  wire               rst,
    input  wire signed [29:0] corr,        // frequency correction, fcw LSBs, + = faster
    output reg                psen,
    output reg                psincdec,
    input  wire               psdone,
    output reg                saturated    // demand exceeds the MMCM slew rate
);
    localparam signed [41:0] STEP = 42'sd1 <<< STEP_LOG2;
    localparam signed [41:0] LIM  = STEP * 4;

    wire signed [41:0] corr_x = {{12{corr[29]}}, corr};
    reg  signed [41:0] inc, acc;           // acc = phase still owed
    reg                busy;
    wire go_fast = !busy && (acc >=  STEP);
    wire go_slow = !busy && (acc <= -STEP);
    wire signed [41:0] nxt = acc + inc - (go_fast ? STEP : 42'sd0) + (go_slow ? STEP : 42'sd0);

    always @(posedge clk)
        if (rst) begin
            inc <= 42'sd0; acc <= 42'sd0; busy <= 1'b0;
            psen <= 1'b0; psincdec <= 1'b0; saturated <= 1'b0;
        end else begin
            inc       <= corr_x * 42'sd175;
            acc       <= (nxt > LIM) ? LIM : (nxt < -LIM) ? -LIM : nxt;
            saturated <= (nxt > LIM) || (nxt < -LIM);
            psen      <= go_fast || go_slow;
            if (go_fast || go_slow) begin busy <= 1'b1; psincdec <= go_slow; end
            else if (psdone)        busy <= 1'b0;
        end
endmodule
`default_nettype wire
