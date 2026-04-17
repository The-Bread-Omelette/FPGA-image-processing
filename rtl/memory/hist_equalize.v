// LUT loaded by host (256 bytes) then applied per-pixel
// Host computes CDF from histogram, sends normalized LUT over UART
module hist_equalize (
    input  wire       clk,
    input  wire [7:0] lut_addr,
    input  wire [7:0] lut_data,
    input  wire       lut_wr,
    input  wire [7:0] pixel_in,
    input  wire       pixel_valid,
    output reg  [7:0] pixel_out,
    output reg        out_valid
);

reg [7:0] lut [0:255];
integer   i;

initial begin
    for (i = 0; i < 256; i = i + 1) lut[i] = i[7:0];
end

always @(posedge clk) begin
    if (lut_wr)     lut[lut_addr] <= lut_data;
    out_valid <= pixel_valid;
    pixel_out <= lut[pixel_in];
end

endmodule
