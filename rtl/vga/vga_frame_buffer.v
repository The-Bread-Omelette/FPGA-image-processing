// Dual-port: port A write from filter pipeline, port B read from VGA scan
// Stores 320x240 upsampled 2x to 640x480 on readout
module vga_frame_buffer #(
    parameter IMG_WIDTH  = 320,
    parameter IMG_HEIGHT = 240
)(
    input  wire        clk_wr,
    input  wire        wr_en,
    input  wire [16:0] wr_addr,
    input  wire [7:0]  wr_data,

    input  wire        clk_rd,
    input  wire [16:0] rd_addr,
    output reg  [7:0]  rd_data
);

reg [7:0] mem [0:IMG_WIDTH*IMG_HEIGHT-1];

always @(posedge clk_wr) begin
    if (wr_en) mem[wr_addr] <= wr_data;
end

always @(posedge clk_rd) begin
    rd_data <= mem[rd_addr];
end

endmodule
