`include "protocol.vh"

module cmd_parser (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [7:0]  rx_data,
    input  wire        rx_valid,

    output reg  [2:0]  filter_sel,
    output reg  [7:0]  threshold,
    output reg  [7:0]  contrast,
    output reg  signed [7:0] brightness,
    output reg  [1:0]  morph_mode,
    output reg  [7:0]  diff_thresh,
    output reg         diff_en,
    output reg         invert,

    // frame control
    output reg  [15:0] frame_width,
    output reg  [15:0] frame_height,
    output reg         frame_start,
    output reg         pixel_out,
    output reg         pixel_valid,

    // histogram equalization LUT load
    output reg  [7:0]  lut_addr,
    output reg  [7:0]  lut_data,
    output reg         lut_wr,

    // readback requests
    output reg         hist_req,
    output reg         perf_req
);

localparam CMD_SET_FILTER  = 8'h01;
localparam CMD_SET_THRESH  = 8'h02;
localparam CMD_SET_BRIGHT  = 8'h03;
localparam CMD_FRAME_START = 8'h10;
localparam CMD_GET_HIST    = 8'h20;
localparam CMD_GET_PERF    = 8'h21;
localparam CMD_SET_MORPH   = 8'h04;
localparam CMD_SET_HEQ     = 8'h05;
localparam CMD_DIFF_MODE   = 8'h06;

localparam S_CMD        = 4'd0;
localparam S_FILTER     = 4'd1;
localparam S_THRESH     = 4'd2;
localparam S_BRIGHT0    = 4'd3;
localparam S_BRIGHT1    = 4'd4;
localparam S_FRM_W0     = 4'd5;
localparam S_FRM_W1     = 4'd6;
localparam S_FRM_H0     = 4'd7;
localparam S_FRM_H1     = 4'd8;
localparam S_PIXELS     = 4'd9;
localparam S_MORPH      = 4'd10;
localparam S_HEQ        = 4'd11;
localparam S_DIFF0      = 4'd12;
localparam S_DIFF1      = 4'd13;

reg [3:0]  state;
reg [15:0] px_remaining;
reg [7:0]  lut_idx;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        state       <= S_CMD;
        filter_sel  <= 3'd1;      // default: sobel
        threshold   <= 8'd50;
        contrast    <= 8'h10;     // 1.0x
        brightness  <= 8'sd0;
        morph_mode  <= 2'd0;
        diff_thresh <= 8'd20;
        diff_en     <= 0;
        invert      <= 0;
        frame_width <= 16'd320;
        frame_height<= 16'd240;
        frame_start <= 0;
        pixel_out   <= 0;
        pixel_valid <= 0;
        lut_wr      <= 0;
        hist_req    <= 0;
        perf_req    <= 0;
        px_remaining<= 0;
        lut_idx     <= 0;
    end else begin
        frame_start <= 0;
        pixel_valid <= 0;
        lut_wr      <= 0;
        hist_req    <= 0;
        perf_req    <= 0;

        if (rx_valid) begin
            case (state)
                S_CMD: begin
                    case (rx_data)
                        CMD_SET_FILTER:  state <= S_FILTER;
                        CMD_SET_THRESH:  state <= S_THRESH;
                        CMD_SET_BRIGHT:  state <= S_BRIGHT0;
                        CMD_FRAME_START: state <= S_FRM_W0;
                        CMD_GET_HIST:    begin hist_req <= 1; state <= S_CMD; end
                        CMD_GET_PERF:    begin perf_req <= 1; state <= S_CMD; end
                        CMD_SET_MORPH:   state <= S_MORPH;
                        CMD_SET_HEQ:     begin state <= S_HEQ; lut_idx <= 0; end
                        CMD_DIFF_MODE:   state <= S_DIFF0;
                        default:         state <= S_CMD;
                    endcase
                end

                S_FILTER:  begin filter_sel <= rx_data[2:0]; state <= S_CMD; end
                S_THRESH:  begin threshold  <= rx_data;      state <= S_CMD; end

                S_BRIGHT0: begin contrast   <= rx_data;      state <= S_BRIGHT1; end
                S_BRIGHT1: begin brightness <= rx_data;      state <= S_CMD; end

                S_FRM_W0:  begin frame_width[15:8]  <= rx_data; state <= S_FRM_W1; end
                S_FRM_W1:  begin frame_width[7:0]   <= rx_data; state <= S_FRM_H0; end
                S_FRM_H0:  begin frame_height[15:8] <= rx_data; state <= S_FRM_H1; end
                S_FRM_H1:  begin
                    frame_height[7:0] <= rx_data;
                    px_remaining      <= frame_width * (frame_height | {8'b0, rx_data});
                    frame_start       <= 1;
                    state             <= S_PIXELS;
                end

                S_PIXELS: begin
                    pixel_out   <= rx_data;
                    pixel_valid <= 1;
                    if (px_remaining == 1) begin
                        px_remaining <= 0;
                        state        <= S_CMD;
                    end else begin
                        px_remaining <= px_remaining - 1;
                    end
                end

                S_MORPH: begin morph_mode <= rx_data[1:0]; state <= S_CMD; end

                S_HEQ: begin
                    lut_data <= rx_data;
                    lut_addr <= lut_idx;
                    lut_wr   <= 1;
                    lut_idx  <= lut_idx + 1;
                    if (lut_idx == 8'hFF) state <= S_CMD;
                end

                S_DIFF0: begin diff_en     <= rx_data[0]; state <= S_DIFF1; end
                S_DIFF1: begin diff_thresh <= rx_data;    state <= S_CMD;   end

                default: state <= S_CMD;
            endcase
        end
    end
end

endmodule
