// Top-level for Cora Z7 / Zynq-based board
// Clk: 100MHz sysclk, 25MHz from MMCM for VGA
// UART pins mapped in constraints XDC

module top #(
    parameter CLK_FREQ   = 100_000_000,
    parameter BAUD_RATE  = 921600,       // high baud for real-time frames
    parameter IMG_WIDTH  = 320,
    parameter IMG_HEIGHT = 240
)(
    input  wire        clk,
    input  wire        rst_n,

    // UART
    input  wire        uart_rx_pin,
    output wire        uart_tx_pin,

    // VGA
    output wire        vga_hsync,
    output wire        vga_vsync,
    output wire [3:0]  vga_r,
    output wire [3:0]  vga_g,
    output wire [3:0]  vga_b,

    // Status LEDs
    output wire        led_motion,
    output wire        led_proc
);

// --- UART RX ---
wire [7:0] rx_data;
wire       rx_valid;

uart_rx #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) urx (
    .clk(clk), .rst_n(rst_n),
    .rx(uart_rx_pin),
    .data_out(rx_data), .data_valid(rx_valid)
);

// --- Command Parser ---
wire [2:0]  filter_sel;
wire [7:0]  threshold;
wire [7:0]  contrast;
wire signed [7:0] brightness;
wire [1:0]  morph_mode;
wire [7:0]  diff_thresh;
wire        diff_en;
wire [15:0] frame_width_w, frame_height_w;
wire        frame_start_w;
wire [7:0]  cmd_pixel;
wire        cmd_pixel_valid;
wire [7:0]  lut_addr_w, lut_data_w;
wire        lut_wr_w;
wire        hist_req_w, perf_req_w;

cmd_parser parser (
    .clk(clk), .rst_n(rst_n),
    .rx_data(rx_data), .rx_valid(rx_valid),
    .filter_sel(filter_sel),
    .threshold(threshold),
    .contrast(contrast), .brightness(brightness),
    .morph_mode(morph_mode),
    .diff_thresh(diff_thresh), .diff_en(diff_en),
    .frame_width(frame_width_w), .frame_height(frame_height_w),
    .frame_start(frame_start_w),
    .pixel_out(cmd_pixel), .pixel_valid(cmd_pixel_valid),
    .lut_addr(lut_addr_w), .lut_data(lut_data_w), .lut_wr(lut_wr_w),
    .hist_req(hist_req_w), .perf_req(perf_req_w)
);

// --- Brightness / Contrast pre-stage ---
wire [7:0] bc_out;
wire       bc_valid;

brightness_contrast bc (
    .clk(clk),
    .pixel_valid(cmd_pixel_valid),
    .pixel_in(cmd_pixel),
    .contrast(contrast), .brightness(brightness),
    .pixel_out(bc_out), .out_valid(bc_valid)
);

// --- Histogram Equalization ---
wire [7:0] heq_out;
wire       heq_valid;

hist_equalize heq (
    .clk(clk),
    .lut_addr(lut_addr_w), .lut_data(lut_data_w), .lut_wr(lut_wr_w),
    .pixel_in(bc_out), .pixel_valid(bc_valid),
    .pixel_out(heq_out), .out_valid(heq_valid)
);

// --- Filter Bank ---
wire [7:0] filt_out;
wire       filt_valid;

filter_bank #(.IMG_WIDTH(IMG_WIDTH)) fb (
    .clk(clk), .rst_n(rst_n),
    .pixel_valid(heq_valid),
    .pixel_in(heq_out),
    .filter_sel(filter_sel),
    .pixel_out(filt_out), .out_valid(filt_valid)
);

// --- Morphology (erode/dilate/open/close via two passes) ---
// morph_mode: 0=off 1=erode 2=dilate
// open/close require two line buffers — simplified: single pass for now
wire [7:0] m_erode_out, m_dilate_out;
wire       m_erode_v,   m_dilate_v;
wire [7:0] p00m,p01m,p02m,p10m,p11m,p12m,p20m,p21m,p22m;
wire       wvm;

line_buffer #(.IMG_WIDTH(IMG_WIDTH)) lb_morph (
    .clk(clk), .rst_n(rst_n),
    .pixel_valid(filt_valid), .pixel_in(filt_out),
    .p00(p00m),.p01(p01m),.p02(p02m),
    .p10(p10m),.p11(p11m),.p12(p12m),
    .p20(p20m),.p21(p21m),.p22(p22m),
    .window_valid(wvm)
);

morph_erode  me (.clk(clk),.pixel_valid(wvm),
    .p00(p00m),.p01(p01m),.p02(p02m),.p10(p10m),.p11(p11m),.p12(p12m),.p20(p20m),.p21(p21m),.p22(p22m),
    .erode_out(m_erode_out),.out_valid(m_erode_v));

morph_dilate md (.clk(clk),.pixel_valid(wvm),
    .p00(p00m),.p01(p01m),.p02(p02m),.p10(p10m),.p11(p11m),.p12(p12m),.p20(p20m),.p21(p21m),.p22(p22m),
    .dilate_out(m_dilate_out),.out_valid(m_dilate_v));

// Morph mux - align filt_out passthrough with morph pipeline (2 cycles)
reg [7:0] fp1, fp2; reg fv1, fv2;
always @(posedge clk) begin fp1<=filt_out; fv1<=filt_valid; fp2<=fp1; fv2<=fv1; end

wire [7:0] morph_out = (morph_mode == 2'd1) ? m_erode_out  :
                       (morph_mode == 2'd2) ? m_dilate_out : fp2;
wire       morph_v   = (morph_mode == 2'd0) ? fv2 : m_erode_v;

// --- Threshold ---
wire [7:0] thresh_out;
wire       thresh_valid;

threshold_module tm (
    .clk(clk),
    .pixel_valid(morph_v),
    .pixel_in(morph_out),
    .threshold(threshold),
    .invert(1'b0),
    .bypass(filter_sel == 3'd0 || filter_sel == 3'd2), // no threshold on blur/passthrough
    .pixel_out(thresh_out), .out_valid(thresh_valid)
);

// --- Frame Differencer ---
wire [7:0] diff_out_w;
wire       diff_v, motion_flag_w;

frame_diff #(.IMG_WIDTH(IMG_WIDTH),.IMG_HEIGHT(IMG_HEIGHT)) fd (
    .clk(clk), .rst_n(rst_n),
    .pixel_valid(thresh_valid),
    .pixel_in(thresh_out),
    .frame_start(frame_start_w),
    .diff_thresh(diff_thresh),
    .diff_out(diff_out_w), .out_valid(diff_v),
    .motion_flag(motion_flag_w)
);

wire [7:0] final_px  = diff_en ? diff_out_w  : thresh_out;
wire       final_v   = diff_en ? diff_v      : thresh_valid;

// --- Histogram Engine ---
wire [19:0] hist_val_w;
wire [7:0]  hist_bin_w;
wire        hist_valid_w;

histogram_engine histe (
    .clk(clk), .rst_n(rst_n),
    .pixel_in(final_px), .pixel_valid(final_v),
    .clear(frame_start_w),
    .readout_req(hist_req_w), .readout_ack(),
    .hist_val(hist_val_w), .hist_bin(hist_bin_w), .hist_valid(hist_valid_w)
);

// --- Frame end detector ---
reg [31:0] px_out_cnt;
wire       frame_end_w = (px_out_cnt == frame_width_w * frame_height_w - 1) && final_v;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n || frame_start_w) px_out_cnt <= 0;
    else if (final_v)            px_out_cnt <= px_out_cnt + 1;
end

// --- Performance Counter ---
wire [31:0] cycle_count_w, px_in_cnt_w, px_out_cnt_w;

perf_counter pc (
    .clk(clk), .rst_n(rst_n),
    .frame_start(frame_start_w), .frame_end(frame_end_w),
    .px_in_valid(cmd_pixel_valid), .px_out_valid(final_v),
    .cycle_count(cycle_count_w), .px_in_count(px_in_cnt_w),
    .px_out_count(px_out_cnt_w), .done()
);

// --- TX FIFO + UART TX ---
wire [7:0] fifo_din_w;
wire       fifo_wr_w;
wire [7:0] fifo_dout;
wire       fifo_empty, fifo_full;

response_serializer rsp (
    .clk(clk), .rst_n(rst_n),
    .pixel_in(final_px), .pixel_valid(final_v),
    .frame_start(frame_start_w),
    .cycle_count(cycle_count_w), .motion_flag(motion_flag_w),
    .frame_end_in(frame_end_w),
    .hist_val(hist_val_w), .hist_bin(hist_bin_w), .hist_valid(hist_valid_w),
    .perf_req(perf_req_w), .px_in_count(px_in_cnt_w), .px_out_count(px_out_cnt_w),
    .fifo_din(fifo_din_w), .fifo_wr(fifo_wr_w)
);

uart_tx_fifo #(.DEPTH(512)) txf (
    .clk(clk), .rst_n(rst_n),
    .din(fifo_din_w), .wr_en(fifo_wr_w && !fifo_full),
    .rd_en(tx_rd_en),
    .dout(fifo_dout), .empty(fifo_empty), .full(fifo_full)
);

wire       tx_busy;
reg        tx_send;
reg        tx_rd_en;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin tx_send <= 0; tx_rd_en <= 0; end
    else begin
        tx_send  <= 0;
        tx_rd_en <= 0;
        if (!fifo_empty && !tx_busy) begin
            tx_rd_en <= 1;
            tx_send  <= 1;
        end
    end
end

uart_tx #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) utx (
    .clk(clk), .rst_n(rst_n),
    .data_in(fifo_dout), .send(tx_send),
    .tx(uart_tx_pin), .busy(tx_busy)
);

// --- VGA output (grayscale -> RGB444) ---
wire        clk_25;
wire [9:0]  vga_hc, vga_vc, vga_px, vga_py;
wire        vga_active;

// MMCM/PLL for 25MHz - instantiate Xilinx MMCM IP named clk_wiz_0
clk_wiz_0 clkgen (.clk_in1(clk), .clk_out1(clk_25), .reset(!rst_n), .locked());

vga_controller vgac (
    .clk_25(clk_25), .rst_n(rst_n),
    .hcount(vga_hc), .vcount(vga_vc),
    .hsync(vga_hsync), .vsync(vga_vsync),
    .active(vga_active),
    .px_x(vga_px), .px_y(vga_py)
);

// Map 320x240 to 640x480 by 2x scaling
wire [16:0] fb_rd_addr = (vga_py[9:1] * IMG_WIDTH) + vga_px[9:1];
wire [7:0]  fb_pixel;

vga_frame_buffer #(.IMG_WIDTH(IMG_WIDTH),.IMG_HEIGHT(IMG_HEIGHT)) vfb (
    .clk_wr(clk), .wr_en(final_v),
    .wr_addr(px_out_cnt[16:0]), .wr_data(final_px),
    .clk_rd(clk_25), .rd_addr(fb_rd_addr), .rd_data(fb_pixel)
);

wire [3:0] fb_nibble = fb_pixel[7:4];
assign vga_r = vga_active ? fb_nibble : 4'h0;
assign vga_g = vga_active ? fb_nibble : 4'h0;
assign vga_b = vga_active ? fb_nibble : 4'h0;

assign led_motion = motion_flag_w;
assign led_proc   = final_v;

endmodule
