// Kernel = [0 -1 0; -1 5 -1; 0 -1 0]
module sharpen_filter (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       pixel_valid,
    input  wire [7:0] p00, p01, p02,
    input  wire [7:0] p10, p11, p12,
    input  wire [7:0] p20, p21, p22,
    output reg  [7:0] sharp_out,
    output reg        out_valid
);

reg signed [11:0] val_r;
reg               v1;

always @(posedge clk) begin
    v1    <= pixel_valid;
    val_r <= $signed({3'b0,p11} + {3'b0,p11<<2})
            - $signed({4'b0,p01}) - $signed({4'b0,p10})
            - $signed({4'b0,p12}) - $signed({4'b0,p21});

    out_valid <= v1;
    if      (val_r[11])  sharp_out <= 8'h00;
    else if (val_r > 255) sharp_out <= 8'hFF;
    else                  sharp_out <= val_r[7:0];
end

endmodule
