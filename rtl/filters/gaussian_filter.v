// 3x3 Gaussian, kernel = [1 2 1; 2 4 2; 1 2 1] / 16
// Shift-based, no multipliers
module gaussian_filter (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       pixel_valid,
    input  wire [7:0] p00, p01, p02,
    input  wire [7:0] p10, p11, p12,
    input  wire [7:0] p20, p21, p22,
    output reg  [7:0] blur_out,
    output reg        out_valid
);

reg [11:0] sum_r;
reg        v1;

always @(posedge clk) begin
    v1    <= pixel_valid;
    sum_r <= p00 + (p01<<1) + p02
           + (p10<<1) + (p11<<2) + (p12<<1)
           + p20 + (p21<<1) + p22;

    out_valid <= v1;
    blur_out  <= sum_r[11:4];
end

endmodule
