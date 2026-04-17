module morph_dilate (
    input  wire       clk,
    input  wire       pixel_valid,
    input  wire [7:0] p00, p01, p02,
    input  wire [7:0] p10, p11, p12,
    input  wire [7:0] p20, p21, p22,
    output reg  [7:0] dilate_out,
    output reg        out_valid
);

function [7:0] max2; input [7:0] a, b; begin max2 = a > b ? a : b; end endfunction

reg [7:0] rm0, rm1, rm2;
reg       v1;

always @(posedge clk) begin
    v1   <= pixel_valid;
    rm0  <= max2(max2(p00,p01),p02);
    rm1  <= max2(max2(p10,p11),p12);
    rm2  <= max2(max2(p20,p21),p22);

    out_valid   <= v1;
    dilate_out  <= max2(max2(rm0,rm1),rm2);
end

endmodule
