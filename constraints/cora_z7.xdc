# Cora Z7-07S constraints
# Adjust pin names for your exact board revision

set_property PACKAGE_PIN H16 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]
create_clock -period 10.000 -name sys_clk [get_ports clk]

# Active-low reset (BTN0)
set_property PACKAGE_PIN D20 [get_ports rst_n]
set_property IOSTANDARD LVCMOS33 [get_ports rst_n]

# UART (through USB-UART bridge on Cora Z7)
set_property PACKAGE_PIN T14 [get_ports uart_rx_pin]
set_property PACKAGE_PIN T15 [get_ports uart_tx_pin]
set_property IOSTANDARD LVCMOS33 [get_ports uart_rx_pin]
set_property IOSTANDARD LVCMOS33 [get_ports uart_tx_pin]

# VGA
set_property PACKAGE_PIN A3  [get_ports vga_r[0]]
set_property PACKAGE_PIN B4  [get_ports vga_r[1]]
set_property PACKAGE_PIN C5  [get_ports vga_r[2]]
set_property PACKAGE_PIN A4  [get_ports vga_r[3]]

set_property PACKAGE_PIN B6  [get_ports vga_g[0]]
set_property PACKAGE_PIN A6  [get_ports vga_g[1]]
set_property PACKAGE_PIN A5  [get_ports vga_g[2]]
set_property PACKAGE_PIN D8  [get_ports vga_g[3]]

set_property PACKAGE_PIN B7  [get_ports vga_b[0]]
set_property PACKAGE_PIN C7  [get_ports vga_b[1]]
set_property PACKAGE_PIN D7  [get_ports vga_b[2]]
set_property PACKAGE_PIN D6  [get_ports vga_b[3]]

set_property PACKAGE_PIN B11 [get_ports vga_hsync]
set_property PACKAGE_PIN B12 [get_ports vga_vsync]

set_property IOSTANDARD LVCMOS33 [get_ports vga_*]

# LEDs
set_property PACKAGE_PIN R14 [get_ports led_motion]
set_property PACKAGE_PIN P14 [get_ports led_proc]
set_property IOSTANDARD LVCMOS33 [get_ports led_*]

# Timing exceptions for CDC (clk -> clk_25)
set_false_path -from [get_clocks sys_clk] -to [get_clocks clk_out1_clk_wiz_0]
set_false_path -from [get_clocks clk_out1_clk_wiz_0] -to [get_clocks sys_clk]
