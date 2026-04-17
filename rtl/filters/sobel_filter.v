// Gx = [-1 0 1; -2 0 2; -1 0 1]
// Gy = [-1 -2 -1; 0 0 0; 1 2 1]
// output = |Gx| + |Gy|, clamped to 255
// 3-stage pipeline
module sobel_filter (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       pixel_valid,
    input  wire [7:0] p00, p01, p02,
    input  wire [7:0] p10, p11, p12,
    input  wire [7:0] p20, p21, p22,
    output reg  [7:0] edge_out,
    output reg        out_valid
);

reg signed [10:0] gx_r, gy_r;
reg               v1;
reg [10:0]        agx, agy;
reg [11:0]        sum;
reg               v2;

always @(posedge clk) begin
    v1  <= pixel_valid;
    gx_r <= $signed({1'b0,p02}) + $signed({1'b0,p12}<<1) + $signed({1'b0,p22})
           - $signed({1'b0,p00}) - $signed({1'b0,p10}<<1) - $signed({1'b0,p20});
    gy_r <= $signed({1'b0,p20}) + $signed({1'b0,p21}<<1) + $signed({1'b0,p22})
           - $signed({1'b0,p00}) - $signed({1'b0,p01}<<1) - $signed({1'b0,p02});

    v2  <= v1;
    agx <= gx_r[10] ? (~gx_r[9:0] + 1) : gx_r[9:0];
    agy <= gy_r[10] ? (~gy_r[9:0] + 1) : gy_r[9:0];
    sum <= agx + agy;

    out_valid <= v2;
    edge_out  <= (sum > 255) ? 8'hFF : sum[7:0];
end

endmodule
