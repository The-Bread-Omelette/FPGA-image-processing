// All filters run in parallel on the same window.
// filter_sel: 0=passthrough 1=sobel 2=gaussian 3=laplacian 4=sharpen 5=emboss
module filter_bank #(
    parameter IMG_WIDTH = 320
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       pixel_valid,
    input  wire [7:0] pixel_in,
    input  wire [2:0] filter_sel,
    output wire [7:0] pixel_out,
    output wire       out_valid
);

wire [7:0] p00, p01, p02, p10, p11, p12, p20, p21, p22;
wire       wv;

line_buffer #(.IMG_WIDTH(IMG_WIDTH)) lb (
    .clk(clk), .rst_n(rst_n),
    .pixel_valid(pixel_valid), .pixel_in(pixel_in),
    .p00(p00),.p01(p01),.p02(p02),
    .p10(p10),.p11(p11),.p12(p12),
    .p20(p20),.p21(p21),.p22(p22),
    .window_valid(wv)
);

wire [7:0] o_sobel, o_gauss, o_lap, o_sharp, o_emboss;
wire       v_sobel, v_gauss, v_lap, v_sharp, v_emboss;

sobel_filter    f0(.clk(clk),.rst_n(rst_n),.pixel_valid(wv),
    .p00(p00),.p01(p01),.p02(p02),.p10(p10),.p11(p11),.p12(p12),.p20(p20),.p21(p21),.p22(p22),
    .edge_out(o_sobel),.out_valid(v_sobel));

gaussian_filter f1(.clk(clk),.rst_n(rst_n),.pixel_valid(wv),
    .p00(p00),.p01(p01),.p02(p02),.p10(p10),.p11(p11),.p12(p12),.p20(p20),.p21(p21),.p22(p22),
    .blur_out(o_gauss),.out_valid(v_gauss));

laplacian_filter f2(.clk(clk),.rst_n(rst_n),.pixel_valid(wv),
    .p00(p00),.p01(p01),.p02(p02),.p10(p10),.p11(p11),.p12(p12),.p20(p20),.p21(p21),.p22(p22),
    .edge_out(o_lap),.out_valid(v_lap));

sharpen_filter  f3(.clk(clk),.rst_n(rst_n),.pixel_valid(wv),
    .p00(p00),.p01(p01),.p02(p02),.p10(p10),.p11(p11),.p12(p12),.p20(p20),.p21(p21),.p22(p22),
    .sharp_out(o_sharp),.out_valid(v_sharp));

emboss_filter   f4(.clk(clk),.rst_n(rst_n),.pixel_valid(wv),
    .p00(p00),.p01(p01),.p02(p02),.p10(p10),.p11(p11),.p12(p12),.p20(p20),.p21(p21),.p22(p22),
    .emboss_out(o_emboss),.out_valid(v_emboss));

// Align passthrough with pipeline depth (sobel = 3 cycles)
reg [7:0] pt1, pt2, pt3;
reg       pv1, pv2, pv3;
reg [2:0] s1, s2, s3;
always @(posedge clk) begin
    pt1 <= p11; pv1 <= wv; s1 <= filter_sel;
    pt2 <= pt1; pv2 <= pv1; s2 <= s1;
    pt3 <= pt2; pv3 <= pv2; s3 <= s2;
end

assign out_valid = v_sobel;
assign pixel_out = (s3 == 3'd0) ? pt3     :
                   (s3 == 3'd1) ? o_sobel  :
                   (s3 == 3'd2) ? o_gauss  :
                   (s3 == 3'd3) ? o_lap    :
                   (s3 == 3'd4) ? o_sharp  :
                   (s3 == 3'd5) ? o_emboss : pt3;

endmodule
