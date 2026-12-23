// Slow loop: pre-filter -> one-pole IIR -> proportional + integral.
// gear g   loop BW   IIR pole   PI zero     (f_clk = 100 MHz, VCO = 64 x UI rate)
//   6      ~61 Hz    ~490 Hz    ~3.8 Hz     acquisition
//   3      ~7.6 Hz   ~61 Hz     ~0.47 Hz
//   0      ~0.95 Hz  ~7.6 Hz    ~0.06 Hz    tracking
`default_nettype none
module loop_filter #(
    parameter T_GEAR0 = 24414,             // ticks (10.24 us each): 0.25 s
    parameter T_GEAR1 = 97656              // 1 s
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        run,                // low = holdover at last good frequency
    input  wire        fill_stb,
    input  wire [22:0] fill,
    input  wire [39:0] fcw_nom,            // 8.32 feedback divide ratio
    output reg  [39:0] fcw,
    output reg         tracking            // in the final 1 Hz gear
);
    // error from half full, UI, s7.16
    wire signed [22:0] err = $signed(fill - {7'd32, 16'd0});

    // Pre-filter (~7.6 kHz) at the UI rate: anti-alias for the slow tick
    reg  signed [30:0] pre;
    wire signed [30:0] err_x = {err, 8'd0};
    wire signed [31:0] pre_d = {err_x[30], err_x} - {pre[30], pre};
    wire signed [31:0] pre_s = pre_d >>> 7;
    always @(posedge clk)
        if (rst || !run)   pre <= 31'sd0;
        else if (fill_stb) pre <= pre + pre_s[30:0];

    reg [9:0] tcnt;
    always @(posedge clk) if (rst) tcnt <= 10'd0; else tcnt <= tcnt + 10'd1;
    wire tick = &tcnt;

    reg [16:0] timer;
    reg [2:0]  g;
    always @(posedge clk)
        if (rst || !run) begin
            g <= 3'd6; timer <= 17'd0; tracking <= 1'b0;
        end else if (tick) begin
            timer <= timer + 17'd1;
            if (g == 3'd6 && timer == T_GEAR0[16:0]) begin g <= 3'd3; timer <= 17'd0; end
            if (g == 3'd3 && timer == T_GEAR1[16:0]) begin g <= 3'd0; tracking <= 1'b1; end
        end

    // IIR state: error with 32 fractional bits
    reg  signed [39:0] y;                  // s7.32
    wire signed [39:0] pre_x = {pre[30], pre, 8'd0};
    wire signed [39:0] y_d   = (pre_x - y) >>> (4'd11 - {1'b0, g});

    // prop = err(s7.16) << (1+g), in LSBs of fcw
    wire signed [47:0] y48  = {{8{y[39]}}, y};
    wire signed [47:0] prop = (y48 >>> 15) <<< g;

    // Integrator carries 18 extra fractional bits, clamped to +/-2^27 (~1000 ppm)
    localparam signed [47:0] ILIM = 48'sd1 <<< 45;
    localparam signed [47:0] PLIM = 48'sd1 <<< 28;
    reg  signed [47:0] integ;
    wire signed [47:0] i_nxt = integ + (prop <<< g);
    wire signed [47:0] total = (integ >>> 18) + (run ? prop : 48'sd0);
    wire signed [47:0] tot_c = (total > PLIM) ? PLIM : (total < -PLIM) ? -PLIM : total;

    always @(posedge clk)
        if (rst) begin
            y <= 40'sd0; integ <= 48'sd0; fcw <= fcw_nom;
        end else begin
            if (!run) y <= 40'sd0;
            else if (tick) begin
                y     <= y + y_d;
                integ <= (i_nxt > ILIM) ? ILIM : (i_nxt < -ILIM) ? -ILIM : i_nxt;
            end
            fcw <= fcw_nom + tot_c[39:0];
        end
endmodule
`default_nettype wire
