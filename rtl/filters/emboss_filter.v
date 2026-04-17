// Kernel = [-2 -1 0; -1 1 1; 0 1 2], bias +128
module emboss_filter (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       pixel_valid,
    input  wire [7:0] p00, p01, p02,
    input  wire [7:0] p10, p11, p12,
    input  wire [7:0] p20, p21, p22,
    output reg  [7:0] emboss_out,
    output reg        out_valid
);

reg signed [11:0] val_r;
reg               v1;

always @(posedge clk) begin
    v1    <= pixel_valid;
    val_r <= 12'sd128
            - $signed({4'b0,p00}<<1) - $signed({4'b0,p01})
            - $signed({4'b0,p10})    + $signed({4'b0,p11})
            + $signed({4'b0,p12})    + $signed({4'b0,p21})
            + $signed({4'b0,p22}<<1);

    out_valid  <= v1;
    if      (val_r[11])  emboss_out <= 8'h00;
    else if (val_r > 255) emboss_out <= 8'hFF;
    else                  emboss_out <= val_r[7:0];
end

endmodule
