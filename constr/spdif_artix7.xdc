# Timing only: add PACKAGE_PIN / IOSTANDARD for your board.
create_clock -name clk100 -period 10.000 [get_ports clk100_in]

# mclk is continuously phase-shifted, so treat it as asynchronous to clk100.
# Datapath-only limits also bound the skew of the gray-coded pointer.
set clk_m [get_clocks -of_objects [get_pins u_mmcm2/CLKOUT0]]
set_max_delay -datapath_only -from [get_clocks clk100] -to $clk_m 10.000
set_max_delay -datapath_only -from $clk_m -to [get_clocks clk100] 10.000

set_false_path -from [get_ports {spdif_in rst_n}]
