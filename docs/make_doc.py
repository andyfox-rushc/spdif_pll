#!/usr/bin/env python3
"""Generates spdif_mmcm_clock_cleaner.pdf (needs reportlab and DejaVu fonts)."""
import os
from reportlab.pdfgen import canvas
from reportlab.lib.colors import HexColor as H, white
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
D = "/usr/share/fonts/truetype/dejavu/"
pdfmetrics.registerFont(TTFont("R", D + "DejaVuSans.ttf"))
pdfmetrics.registerFont(TTFont("B", D + "DejaVuSans-Bold.ttf"))
W, HT = 842, 595
INK, GREY = H("#1d2733"), H("#5b6773")
BLUE, GREEN, ORANGE, PLAIN = H("#1f5fa8"), H("#1b7f4b"), H("#b85c00"), H("#39434e")
FILL = {BLUE: H("#e8f0fa"), GREEN: H("#e6f5ec"), ORANGE: H("#fdf0e2"), PLAIN: H("#f3f4f6")}
NPAGES = 4
c = canvas.Canvas(os.path.join(os.path.dirname(os.path.abspath(__file__)), "spdif_mmcm_clock_cleaner.pdf"), pagesize=(W, HT))
c.setTitle("S/PDIF clock cleaner, Artix-7 MMCM version"); c.setSubject("Block diagram and schematics")

def text(x, y, s, size=8, font="R", col=INK, al="l"):
    c.setFont(font, size); c.setFillColor(col)
    {"l": c.drawString, "c": c.drawCentredString, "r": c.drawRightString}[al](x, y, s)
def box(x, y, w, h, title, lines=(), col=PLAIN, size=7.5, ts=9):
    c.setStrokeColor(col); c.setFillColor(FILL[col]); c.setLineWidth(1.2); c.roundRect(x, y, w, h, 4, 1, 1)
    n = len(lines); tot = ts + n * (size + 3); ty = y + h / 2 + tot / 2 - ts + 1
    text(x + w / 2, ty, title, ts, "B", col, "c")
    for i, l in enumerate(lines): text(x + w / 2, ty - (i + 1) * (size + 3), l, size, al="c")
def wire(pts, col=PLAIN, arrow=True, lw=1.1, dash=None):
    c.setStrokeColor(col); c.setFillColor(col); c.setLineWidth(lw); c.setDash(dash or [])
    for a, b in zip(pts, pts[1:]): c.line(*a, *b)
    c.setDash([])
    if arrow:
        (x0, y0), (x, y) = pts[-2:]; s = 5
        dx, dy = (x > x0) - (x < x0), (y > y0) - (y < y0)
        p = c.beginPath(); p.moveTo(x, y); p.lineTo(x - dx*s*1.4 - dy*s*.6, y - dy*s*1.4 - dx*s*.6)
        p.lineTo(x - dx*s*1.4 + dy*s*.6, y - dy*s*1.4 + dx*s*.6); p.close(); c.drawPath(p, 0, 1)
def dot(x, y, col=PLAIN): c.setFillColor(col); c.circle(x, y, 2.2, 0, 1)
def page(n, title, sub):
    text(36, 560, title, 16, "B"); text(36, 544, sub, 9, col=GREY)
    c.setStrokeColor(H("#c9ced4")); c.setLineWidth(.7); c.line(36, 536, W - 36, 536); c.line(36, 30, W - 36, 30)
    text(36, 18, "S/PDIF clock cleaner: Artix-7 MMCM version", 7.5, col=GREY); text(W - 36, 18, f"Page {n} of {NPAGES}", 7.5, col=GREY, al="r")
def legend(x, y):
    for col, s in ((BLUE, "100 MHz clk domain"), (GREEN, "Clean mclk domain"), (ORANGE, "Clock generation and steering")):
        c.setFillColor(FILL[col]); c.setStrokeColor(col); c.rect(x, y, 10, 8, 1, 1); text(x + 14, y + 1, s, 7.5); x += 135
# --- schematic symbols ---
def res_h(x, y, ref, val, w=30):
    c.setStrokeColor(INK); c.setFillColor(white); c.setLineWidth(1); c.rect(x, y - 4, w, 8, 1, 1)
    text(x + w/2, y + 8, ref, 7, "B", al="c"); text(x + w/2, y - 13, val, 7, al="c")
def res_v(x, y, ref, val, h=28):
    c.setStrokeColor(INK); c.setFillColor(white); c.setLineWidth(1); c.rect(x - 4, y, 8, h, 1, 1)
    text(x + 8, y + h/2 + 2, ref, 7, "B"); text(x + 8, y + h/2 - 7, val, 7)
def cap_h(x, y, ref, val):      # plates at x and x+5
    c.setStrokeColor(INK); c.setLineWidth(1.5); c.line(x, y-8, x, y+8); c.line(x+5, y-8, x+5, y+8)
    text(x + 2, y + 12, ref, 7, "B", al="c"); text(x + 2, y - 17, val, 7, al="c")
def cap_v(x, y, ref, val):      # plates at y and y+5
    c.setStrokeColor(INK); c.setLineWidth(1.5); c.line(x-8, y, x+8, y); c.line(x-8, y+5, x+8, y+5)
    text(x + 11, y + 4, ref, 7, "B"); text(x + 11, y - 5, val, 7)
def gnd(x, y):
    c.setStrokeColor(INK); c.setLineWidth(1.1)
    for i, w in enumerate((7, 4.5, 2)): c.line(x - w, y - i*2.6, x + w, y - i*2.6)
def vcc(x, y, s="3V3"):
    c.setStrokeColor(INK); c.setLineWidth(1.1); c.line(x - 7, y, x + 7, y); text(x, y + 3, s, 7, "B", al="c")
def inv(x, y, ref):             # input x, output x+31
    c.setStrokeColor(INK); c.setFillColor(white); c.setLineWidth(1.1)
    p = c.beginPath(); p.moveTo(x, y-13); p.lineTo(x, y+13); p.lineTo(x+25, y); p.close(); c.drawPath(p, 1, 1)
    c.circle(x + 28, y, 3, 1, 1); text(x + 8, y - 2.5, ref, 6)
def W_(*p): wire(list(p), INK, False, 1)
def tri(x, y, name, w=26, col=ORANGE):
    c.setStrokeColor(col); c.setFillColor(FILL[col]); c.setLineWidth(1.1)
    p = c.beginPath(); p.moveTo(x, y-11); p.lineTo(x, y+11); p.lineTo(x+w, y); p.close(); c.drawPath(p, 1, 1); text(x + w/2, y + 14, name, 6.5, "B", col, "c")
def para(x, y, lines, size=8.5, lead=13):
    for l in lines: text(x, y, l, size); y -= lead

# ================= 1. block diagram =================
page(1, "1. Block diagram", "The output clock comes from the crystal. The S/PDIF input only steers its average frequency.")
legend(36, 518)
text(36, 462, "S/PDIF in", 9, "B"); text(36, 450, "(jittery)", 7.5, col=GREY); wire([(90, 459), (150, 459)], BLUE)
box(150, 425, 130, 68, "Fast digital PLL", ["Follows the jitter", "Recovers raw bits"], BLUE)
wire([(280, 459), (380, 459)], BLUE); text(330, 464, "bits + phase", 7.5, al="c")
box(380, 425, 140, 68, "Elastic buffer", ["64 UI, starts half full", "Absorbs the jitter"], BLUE)
wire([(520, 476), (735, 476)], GREEN); text(740, 478, "S/PDIF out", 9, "B"); text(740, 466, "(retimed)", 7.5, col=GREY)
wire([(450, 425), (450, 372)], BLUE); text(456, 395, "fill level = phase error", 7.5)
box(380, 304, 140, 68, "Loop filter (PI)", ["Bandwidth steps down", "61 Hz → 7.6 Hz → 0.95 Hz"], BLUE)
wire([(450, 304), (450, 259)], BLUE); text(456, 278, "frequency correction", 7.5)
box(380, 197, 140, 62, "Phase stepper", ["Converts frequency error", "into ± phase steps"], ORANGE)
wire([(450, 197), (450, 152)], ORANGE); text(456, 171, "PSEN / PSINCDEC", 7.5)
box(40, 84, 100, 68, "Oscillator", ["100 MHz, low jitter"], PLAIN); wire([(140, 118), (200, 118)], ORANGE)
box(200, 84, 120, 68, "MMCM 1", ["100 → 38.4 MHz"], ORANGE); wire([(320, 118), (380, 118)], ORANGE)
box(380, 84, 140, 68, "MMCM 2", ["38.4 → 24.576 MHz", "29 ps phase steps"], ORANGE)
wire([(520, 118), (735, 118)], GREEN); text(740, 120, "mclk out", 9, "B"); text(740, 108, "512 fs (clean)", 7.5, col=GREY)
dot(610, 118, GREEN); wire([(610, 118), (610, 442), (520, 442)], GREEN); text(616, 300, "read clock", 7.5)
wire([(90, 152), (90, 338), (150, 338)], BLUE, dash=[3, 2])
box(150, 312, 130, 52, "100 MHz logic clock", ["Runs all blue blocks", "and the phase stepper"], BLUE, ts=8)
text(36, 60, "MMCM frequencies shown are for 48 kHz; page 4 gives the 44.1 kHz values. UI = one biphase bit cell = 1/(128 fs), 162.8 ns at 48 kHz.", 8, col=GREY)
text(36, 47, "Architecture after P. Lesso, \"A high performance S/PDIF receiver\", AES 121st Convention, 2006; MMCM phase stepping replaces the paper's fractional-N PLL.", 8, col=GREY)
c.showPage()

# ================= 2. board schematic =================
page(2, "2. System schematic (board level)", "Suggested external circuit. Not built or tested: check the values and assign FPGA pins for your board.")
FX, FY, FW, FH = 420, 130, 190, 370
c.setStrokeColor(BLUE); c.setFillColor(FILL[BLUE]); c.setLineWidth(1.5); c.rect(FX, FY, FW, FH, 1, 1)
text(FX + FW/2, 394, "U1", 10, "B", BLUE, "c"); text(FX + FW/2, 380, "Xilinx Artix-7", 10, "B", BLUE, "c"); text(FX + FW/2, 367, "spdif_artix7_top", 8, al="c"); text(FX + FW/2, 355, "3.3 V I/O bank (LVCMOS33)", 7.5, col=GREY, al="c")
def pinl(y, n): W_((FX - 14, y), (FX, y)); text(FX + 5, y - 3, n, 8)
def pinr(y, n): W_((FX + FW, y), (FX + FW + 14, y)); text(FX + FW - 5, y - 3, n, 8, al="r")
# coax input
y = 440; pinl(y, "spdif_in")
text(36, 492, "S/PDIF coax input", 9, "B")
c.setStrokeColor(INK); c.setFillColor(white); c.setLineWidth(1.2); c.circle(52, y, 9, 1, 1); c.setFillColor(INK); c.circle(52, y, 2.4, 0, 1)
text(52, y + 14, "J1 RCA", 7, "B", al="c"); W_((52, y - 9), (52, 400)); gnd(52, 400)
W_((54, y), (128, y)); dot(90, y, INK); W_((90, y), (90, 430)); res_v(90, 402, "R1", "75 Ω"); W_((90, 402), (90, 396)); gnd(90, 396)
cap_h(128, y, "C1", "100 nF"); W_((133, y), (180, y)); dot(163, y, INK)
inv(180, y, "U2A"); W_((211, y), (262, y)); dot(232, y, INK)
W_((163, y), (163, 476), (182, 476)); res_h(182, 476, "R2", "", 30); text(197, 464, "47 kΩ", 7, al="c"); W_((212, 476), (232, 476), (232, y))
inv(262, y, "U2B"); W_((293, y), (330, y)); res_h(330, y, "R3", "33 Ω"); W_((360, y), (FX - 14, y))
text(180, 412, "U2: 74HCU04 (unbuffered), 3.3 V, with C2 100 nF at its supply.", 7, col=GREY)
text(180, 402, "Tie unused inverter inputs to GND. For optical input, use a 3.3 V", 7, col=GREY); text(180, 392, "TOSLINK receiver module into R3 instead.", 7, col=GREY)
# oscillator
y = 300; pinl(y, "clk100_in"); text(36, 352, "Reference oscillator", 9, "B")
box(120, 272, 100, 56, "X1", ["100 MHz XO", "low jitter, 3.3 V"], PLAIN)
W_((220, y), (330, y)); res_h(330, y, "R4", "33 Ω"); W_((360, y), (FX - 14, y)); text(268, y + 5, "short trace", 7, col=GREY, al="c")
W_((120, 314), (70, 314), (70, 330)); vcc(70, 330); dot(70, 314, INK); W_((70, 314), (70, 296)); cap_v(70, 291, "C3", "100 nF"); W_((70, 291), (70, 270)); gnd(70, 270)
W_((170, 272), (170, 262)); gnd(170, 262); text(FX - 4, y - 14, "MRCC/SRCC pin", 7, col=GREY, al="r")
# reset
y = 190; pinl(y, "rst_n"); text(36, 236, "Reset", 9, "B")
W_((130, y), (FX - 14, y)); dot(250, y, INK); dot(190, y, INK); W_((250, y), (250, 200)); res_v(250, 200, "R5", "10 kΩ", 24); W_((250, 224), (250, 232)); vcc(250, 232)
W_((190, y), (190, 170)); cap_v(190, 165, "C4", "100 nF"); W_((190, 165), (190, 150)); gnd(190, 150)
W_((130, y), (130, 180)); c.setLineWidth(1.3); c.line(130, 180, 141, 163); c.setFillColor(white); c.circle(130, 180, 2, 1, 1); c.circle(130, 162, 2, 1, 1)
W_((130, 160), (130, 150)); gnd(130, 150); text(120, 170, "SW1", 7, "B", al="r")
# outputs
def out(y, name, ref, dst, sub):
    pinr(y, name); W_((FX + FW + 14, y), (650, y)); res_h(650, y, ref, "33 Ω"); wire([(680, y), (722, y)], GREEN); text(727, y, dst, 8, "B"); text(727, y - 10, sub, 7, col=GREY)
out(470, "mclk_out", "R6", "Clean clock", "512 fs to DAC MCLK"); out(415, "spdif_out", "R7", "Clean S/PDIF", "3.3 V logic, to decoder")
for i, (n, s) in enumerate((("tracking", "final 0.95 Hz mode"), ("dpll_locked", "input locked"), ("slip", "buffer restarted"), ("steer_sat", "offset too large"))):
    y = 340 - i*42; pinr(y, n); W_((624, y), (650, y)); res_h(650, y, f"R{8+i}", "330 Ω"); W_((680, y), (700, y))
    c.setStrokeColor(INK); c.setFillColor(white); c.setLineWidth(1); p = c.beginPath(); p.moveTo(700, y+6); p.lineTo(700, y-6); p.lineTo(710, y); p.close(); c.drawPath(p, 1, 1); c.line(710, y-6, 710, y+6)
    W_((710, y), (722, y), (722, y - 6)); gnd(722, y - 6); text(705, y + 10, f"D{i+1}", 7, "B", al="c"); text(735, y - 3, s, 7.5)
text(632, 190, "slip and steer_sat can be very brief pulses:", 7, col=GREY); text(632, 180, "stretch them in logic to see them on an LED.", 7, col=GREY)
# notes
para(36, 112, ["Power: use the normal Artix-7 rails and decoupling. MMCM jitter depends on VCCAUX (1.8 V) noise, so give it a quiet, well-filtered supply.",
  "Source-terminating resistors (R3, R4, R6, R7) go next to the pin that drives the trace.",
  "spdif_out is the retimed raw S/PDIF stream, not I2S. A DAC that needs I2S also needs an S/PDIF decoder, which this design does not include.",
  "To drive 75 Ω coax from spdif_out, add a proper S/PDIF output stage (level divider, and ideally a transformer).",
  "Choose pins in your .xdc: constr/spdif_artix7.xdc contains timing constraints only."], 8, 13.5)
c.showPage()

# ================= 3. FPGA schematic =================
page(3, "3. FPGA schematic (inside spdif_artix7_top)", "Module, primitive and net names match the Verilog. Values shown are for 48 kHz (FS_44K1 = 0).")
legend(36, 519)
c.setStrokeColor(H("#9aa4ae")); c.setLineWidth(1); c.setDash([5, 3]); c.rect(78, 78, 676, 430); c.setDash([])
def pin(x, y, n, right=False):
    c.setStrokeColor(INK); c.setFillColor(white); c.setLineWidth(1); c.rect(x - 4, y - 4, 8, 8, 1, 1); text(x + (8 if right else -8), y - 3, n, 7, "B", al="l" if right else "r")
def tag(x, y, s, col=GREY, al="l"): text(x, y, s, 6.8, "B", col, al)
# data row
pin(78, 450, "spdif_in"); wire([(82, 450), (130, 450)], BLUE)
box(130, 405, 120, 85, "u_dpll", ["spdif_dpll", "32-bit NCO, 16.3", "samples per UI"], BLUE)
for i, n in enumerate(("bit_stb", "bit_data", "bit_phase[15:0]")):
    yy = 478 - i*18; wire([(250, yy), (360, yy)], BLUE); text(305, yy + 3, n, 6.8, al="c")
box(360, 405, 130, 85, "u_eb", ["elastic_buffer", "64 x 1 RAM", "gray-coded pointers"], BLUE)
wire([(490, 470), (750, 470)], GREEN); pin(754, 470, "spdif_out", True); text(560, 474, "rd_data (registered on mclk)", 6.8)
# control row
wire([(190, 405), (190, 355)], BLUE); text(194, 378, "dpll_locked", 6.8)
box(130, 285, 120, 70, "Sequencer", ["CLEAR → FILL → RUN", "restarts on slip"], BLUE)
wire([(250, 342), (285, 342), (285, 424), (360, 424)], BLUE); text(289, 428, "clear, rd_go", 6.8)
wire([(360, 412), (305, 412), (305, 327), (250, 327)], BLUE); text(309, 385, "half_full,", 6.8); text(309, 376, "fill", 6.8)
wire([(250, 300), (360, 300)], BLUE); text(305, 304, "run", 6.8, al="c")
wire([(425, 405), (425, 355)], BLUE); text(429, 378, "fill[22:0], fill_stb", 6.8)
box(360, 285, 130, 70, "u_lf", ["loop_filter", "IIR + PI, 3 gears"], BLUE)
wire([(490, 320), (517, 320)], BLUE); text(493, 325, "fcw", 6.8)
c.setStrokeColor(BLUE); c.setFillColor(white); c.setLineWidth(1.1); c.circle(525, 320, 8, 1, 1); text(525, 316.5, "−", 10, "B", BLUE, "c")
wire([(525, 350), (525, 328)], BLUE); text(525, 353, "FCW_NOM", 6.8, al="c"); wire([(533, 320), (575, 320)], BLUE); text(554, 325, "corr[29:0]", 6.8, al="c")
box(575, 285, 120, 70, "u_step", ["mmcm_phase_stepper"], ORANGE)
# mmcm row
Y = 155
pin(78, Y, "clk100_in"); wire([(82, Y), (92, Y)], ORANGE, False); tri(92, Y, "IBUF", 22); wire([(114, Y), (126, Y)], ORANGE, False); tri(126, Y, "BUFG", 22)
wire([(148, Y), (215, Y)], ORANGE); dot(172, Y, ORANGE); wire([(172, Y), (172, 205)], BLUE); text(172, 218, "clk", 7.5, "B", BLUE, "c"); text(172, 209, "100 MHz, all logic", 6.8, al="c")
def port(x, y, n, al): text(x, y, n, 6.3, al=al, col=GREY)
box(215, 110, 135, 110, "u_mmcm1", ["MMCME2_ADV", "÷5  ×48  ÷25", "VCO 960 MHz"], ORANGE)
port(219, Y - 19, "CLKIN1", "l"); port(346, Y - 19, "CLKOUT0", "r")
wire([(350, Y), (385, Y)], ORANGE, False); tri(385, Y, "BUFG", 22); wire([(407, Y), (560, Y)], ORANGE); text(480, Y + 5, "c1: 38.4 MHz", 6.8, al="c")
wire([(350, 125), (560, 125)], ORANGE); text(455, 129, "LOCKED (lk1) → RST (active low)", 6.8, al="c")
box(560, 110, 130, 110, "u_mmcm2", ["MMCME2_ADV", "÷1  ×16  ÷25", "VCO 614.4 MHz"], ORANGE)
port(564, Y - 19, "CLKIN1", "l"); port(686, Y - 19, "CLKOUT0", "r")
wire([(595, 285), (595, 220)], ORANGE); wire([(630, 285), (630, 220)], ORANGE); wire([(665, 220), (665, 285)], ORANGE)
for x, n in ((595, "PSEN"), (630, "PSINCDEC"), (665, "PSDONE")):
    c.setFillColor(white); c.rect(x - 17, 246, 34, 10, 0, 1); text(x, 249, n, 6.3, al="c")
wire([(690, Y), (697, Y)], ORANGE, False); tri(697, Y, "BUFG", 18); wire([(715, Y), (730, Y)], GREEN, False); dot(722, Y, GREEN)
wire([(722, Y), (722, 440), (490, 440)], GREEN); text(600, 444, "mclk: 24.576 MHz (read clock)", 6.8, al="c")
wire([(730, Y), (730, 112)], GREEN); box(706, 88, 42, 24, "ODDR", (), GREEN, ts=7); wire([(748, 100), (752, 100)], GREEN, False); pin(754, 100, "mclk_out", True)
# status pins as named nets
for yy, n in ((400, "dpll_locked"), (380, "tracking"), (360, "slip"), (340, "steer_sat")):
    pin(754, yy, n, True); W_((738, yy), (750, yy))
tag(134, 494, "→ dpll_locked"); tag(134, 276, "→ slip"); tag(364, 276, "→ tracking"); tag(579, 360, "→ steer_sat")
pin(78, 100, "rst_n"); text(88, 97, "MMCM 1 is held in reset by !rst_n. The core is held in reset until rst_n, lk1 and lk2 are all high.", 6.8)
para(36, 62, ["Status outputs connect by name (→ dpll_locked, slip, tracking, steer_sat). Each MMCM feeds CLKFBOUT straight back to CLKFBIN (internal compensation).",
  "clk is also PSCLK for u_mmcm2. clk and mclk are treated as asynchronous; only the gray-coded pointers, rd_go, and stable RAM data cross between them."], 7.5, 11)
c.showPage()

# ================= 4. reference =================
page(4, "4. Reference data", "Settings taken from the Verilog, with simulation results and known limits.")
def table(x, y, title, widths, rows, size=7.8, rh=16):
    text(x, y, title, 10, "B"); y -= 8
    for i, r in enumerate(rows):
        y -= rh
        if i == 0: c.setFillColor(H("#e9ecef")); c.rect(x, y, sum(widths), rh, 0, 1)
        c.setStrokeColor(H("#c9ced4")); c.setLineWidth(.5); c.line(x, y, x + sum(widths), y); xx = x
        for w, s in zip(widths, r): text(xx + 5, y + 5, s, size, "B" if i == 0 else "R"); xx += w
    return y
table(36, 512, "Clock plan (FS_44K1 is set at build time)", [125, 125, 125], [
 ("", "48 kHz", "44.1 kHz"), ("MMCM 1: ÷D ×M ÷O", "5, 48, 25", "5, 56, 12.5"), ("MMCM 1 VCO / output", "960 / 38.4 MHz", "1120 / 89.6 MHz"),
 ("MMCM 2: ÷D ×M ÷O", "1, 16, 25", "5, 63, 50"), ("MMCM 2 VCO", "614.4 MHz", "1128.96 MHz"), ("mclk (512 fs)", "24.576 MHz", "22.5792 MHz"),
 ("Phase step", "29.1 ps", "15.8 ps"), ("Steering range (calculated)", "about ±200 ppm", "about ±110 ppm")])
table(436, 512, "Loop filter gears", [82, 80, 70, 66, 72], [
 ("Gear", "Bandwidth", "IIR pole", "PI zero", "Duration"), ("6 (acquire)", "61 Hz", "490 Hz", "3.8 Hz", "0.25 s"), ("3", "7.6 Hz", "61 Hz", "0.47 Hz", "1 s"), ("0 (tracking)", "0.95 Hz", "7.6 Hz", "0.06 Hz", "steady state")])
table(436, 418, "FPGA resources (Yosys estimate, 48 kHz build)", [185, 185], [("Resource", "Used"), ("Flip-flops / LUTs", "437 / 911"), ("DSP48 / distributed RAM", "2 / 1 x RAM64M"), ("MMCM", "2")])
table(36, 340, "Simulation results (no bit errors or slips in any scenario)", [215, 120, 120, 120, 195], [
 ("Input jitter (peak to peak)", "Input (peak)", "Output (peak)", "Reduction", "Clock jitter above 100 Hz"),
 ("1 kHz, 0.25 UI", "20.3 ns", "0.14 ps", "103 dB", "8.3 ps rms"), ("1 kHz, 5 UI", "407 ns", "2.9 ps", "103 dB", "8.5 ps rms"),
 ("100 Hz, 0.5 UI", "40.7 ns", "29 ps", "63 dB", "17 ps rms"), ("5 Hz, 10 UI", "814 ns", "140 ns", "15 dB", "dominated by the 5 Hz jitter"),
 ("1 kHz, 0.25 UI, 44.1 kHz rate", "22.1 ns", "0.15 ps", "103 dB", "7.2 ps rms"),
 ("1 kHz, 0.25 UI, with 50 ps rms assumed MMCM jitter", "20.3 ns", "below noise", "see note", "50 ps rms")], 7.6)
text(36, 196, "Known limits", 10, "B")
para(36, 180, ["•  Simulated with an ideal oscillator and a simple MMCM model. Real MMCM jitter is not included, except for the assumed 50 ps row, and will probably dominate.",
 "•  In the 50 ps row, the 1 kHz residue is hidden by the random jitter, so no reduction figure is given.",
 "•  Jitter columns use 48 kHz samples of the clock (44.1 kHz in that row), so they are not broadband phase-noise figures.",
 "•  Not yet run through Vivado or tested on hardware. MMCM settings and speed-grade limits should be checked against UG472 and DS181.",
 "•  Sources outside the steering range cause repeated buffer restarts; steer_sat and slip report this (checked at 500 ppm).",
 "•  Lock: final mode starts about 1.25 s after the buffer starts, followed by a few seconds of slow settling."], 8.2, 14)
text(36, 84, "Files", 10, "B")
para(36, 69, ["rtl/artix7/spdif_artix7_top.v (top), spdif_mmcm_core.v, mmcm_phase_stepper.v  |  rtl/ (shared core)  |  constr/spdif_artix7.xdc  |  tests: tb/run.sh mmcm",
 "Regenerate this document: python3 docs/make_doc.py"], 8.2, 13)
c.showPage(); c.save()
