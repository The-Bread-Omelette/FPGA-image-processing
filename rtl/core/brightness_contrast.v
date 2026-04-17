// contrast: Q4.4 fixed point (0x10 = 1.0x), brightness: signed offset
module brightness_contrast (
    input  wire        clk,
    input  wire        pixel_valid,
    input  wire [7:0]  pixel_in,
    input  wire [7:0]  contrast,
    input  wire signed [7:0] brightness,
    output reg  [7:0]  pixel_out,
    output reg         out_valid
);

reg [15:0]        mult_r;
reg               v1;
reg signed [17:0] result;

always @(posedge clk) begin
    v1     <= pixel_valid;
    mult_r <= pixel_in * contrast;

    out_valid <= v1;
    result    <= $signed({2'b0, mult_r[15:4]}) + {{10{brightness[7]}}, brightness};

    if      (result[17])  pixel_out <= 8'h00;
    else if (result > 255) pixel_out <= 8'hFF;
    else                   pixel_out <= result[7:0];
end

endmodule
