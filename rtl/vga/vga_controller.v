// 640x480 @ 60Hz, pixel clock 25MHz
// H: 640 + 16fp + 96sync + 48bp = 800 total
// V: 480 + 10fp + 2sync  + 33bp = 525 total
module vga_controller (
    input  wire       clk_25,
    input  wire       rst_n,
    output reg  [9:0] hcount,
    output reg  [9:0] vcount,
    output wire       hsync,
    output wire       vsync,
    output wire       active,
    output wire [9:0] px_x,
    output wire [9:0] px_y
);

always @(posedge clk_25 or negedge rst_n) begin
    if (!rst_n) begin hcount <= 0; vcount <= 0; end
    else begin
        if (hcount == 799) begin
            hcount <= 0;
            vcount <= (vcount == 524) ? 0 : vcount + 1;
        end else hcount <= hcount + 1;
    end
end

assign hsync  = ~(hcount >= 656 && hcount < 752);
assign vsync  = ~(vcount >= 490 && vcount < 492);
assign active = (hcount < 640) && (vcount < 480);
assign px_x   = hcount;
assign px_y   = vcount;

endmodule
