# FPGA Real-Time Image Processing

Real-time webcam image processing pipeline over UART.
Webcam frames sent from PC -> FPGA processes them -> result displayed live.

## Architecture

```
PC (Python)
  webcam -> grayscale -> 320x240 -> UART TX
                                       |
                                    FPGA (100MHz)
                                    uart_rx -> cmd_parser
                                                  |
                                          brightness_contrast
                                                  |
                                          hist_equalize (LUT)
                                                  |
                                          filter_bank (parallel)
                                          [sobel|gaussian|laplacian|sharpen|emboss]
                                                  |
                                          morph (erode/dilate)
                                                  |
                                          threshold
                                                  |
                                          frame_diff (motion)
                                                  |
                                          histogram_engine
                                          perf_counter
                                                  |
                                    uart_tx -> UART TX
                                       |
  display <- response deserialize <- PC
```

## UART Protocol

Baud: 921600, 8N1

| Command | Byte | Payload |
|---|---|---|
| Set filter | 0x01 | 1B: 0=pass 1=sobel 2=gauss 3=lap 4=sharp 5=emboss |
| Set threshold | 0x02 | 1B: 0-255 |
| Set brightness/contrast | 0x03 | 2B: contrast(Q4.4) brightness(s8) |
| Send frame | 0x10 | 4B: W_hi W_lo H_hi H_lo then W*H pixels |
| Get histogram | 0x20 | no payload, FPGA returns 256*3 bytes |
| Get perf | 0x21 | no payload, FPGA returns 12 bytes |
| Set morph | 0x04 | 1B: 0=off 1=erode 2=dilate |
| Load HEQ LUT | 0x05 | 256B LUT |
| Diff mode | 0x06 | 2B: enable(0/1) thresh |

Frame response from FPGA:
```
0xAA [W*H pixels] 0x55 [4B cycle_count] [1B flags]
```

## Filters

- **Sobel** — edge magnitude, |Gx|+|Gy|
- **Gaussian** — 3x3 blur, 1/16 scale
- **Laplacian** — second derivative edges
- **Sharpen** — unsharp mask style
- **Emboss** — directional relief effect
- **Erode/Dilate** — morphological operators (post-filter)

## Running the host

```bash
pip install -r host/requirements.txt

# Real-time GUI (webcam + FPGA)
python host/gui/realtime_host.py --port /dev/ttyUSB0

# Single image test
python host/scripts/send_image.py input.png output.png --port /dev/ttyUSB0

# Upload histogram equalization LUT
python host/scripts/upload_heq.py --port /dev/ttyUSB0
```

## Vivado Setup

1. Create project targeting your board (tested on Cora Z7-07S)
2. Add all RTL sources from `rtl/`
3. Add constraints from `constraints/cora_z7.xdc`
4. Create Clock Wizard IP named `clk_wiz_0`: 100MHz in, 25MHz out
5. Set top module: `top`
6. Run synthesis -> implementation -> generate bitstream

## Simulation

```bash
# Sobel filter test
iverilog -o tb_sobel sim/testbenches/tb_sobel.v rtl/filters/sobel_filter.v
vvp tb_sobel

# UART loopback test
iverilog -o tb_uart sim/testbenches/tb_uart.v rtl/interface/uart_rx.v rtl/interface/uart_tx.v
vvp tb_uart
```

## VGA Output

320x240 processed image upscaled 2x to 640x480 displayed on VGA simultaneously.
Grayscale mapped to R=G=B (upper nibble only, 4-bit DAC compatible).

## Performance

At 921600 baud, 320x240 = 76800 pixels:
- TX time: ~0.67s per frame (~1.5 fps max over UART)
- FPGA processing latency: ~3-5 clock cycles per pixel (pipeline depth)
- For higher fps: reduce resolution or use AXI-stream DMA from PS side

## Phase Roadmap

| Phase | Duration | Goal |
|---|---|---|
| 1 | Month 1 | UART pipeline working, Sobel on FPGA, Python host |
| 2 | Month 2 | All 5 filters, morph ops, histogram, threshold |
| 3 | Month 3 | Hist equalization, frame diff / motion detection, perf counter |
| 4 | Month 4 | VGA live output, GUI polish, benchmark vs CPU |
| 5 | Month 5 | Higher baud / AXI-stream, pipeline optimization, report |
