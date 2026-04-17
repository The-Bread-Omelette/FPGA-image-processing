module threshold_module (
    input  wire       clk,
    input  wire       pixel_valid,
    input  wire [7:0] pixel_in,
    input  wire [7:0] threshold,
    input  wire       invert,
    input  wire       bypass,
    output reg  [7:0] pixel_out,
    output reg        out_valid
);

always @(posedge clk) begin
    out_valid <= pixel_valid;
    if (bypass)
        pixel_out <= pixel_in;
    else begin
        if (pixel_in >= threshold)
            pixel_out <= invert ? 8'h00 : 8'hFF;
        else
            pixel_out <= invert ? 8'hFF : 8'h00;
    end
end

endmodule
