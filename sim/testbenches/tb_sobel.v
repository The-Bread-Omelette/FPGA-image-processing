`timescale 1ns/1ps

module tb_sobel;

reg        clk = 0, rst_n = 0;
reg        pv = 0;
reg [7:0]  p00,p01,p02,p10,p11,p12,p20,p21,p22;
wire [7:0] edge_out;
wire       out_valid;

always #5 clk = ~clk;

sobel_filter dut (
    .clk(clk),.rst_n(rst_n),.pixel_valid(pv),
    .p00(p00),.p01(p01),.p02(p02),
    .p10(p10),.p11(p11),.p12(p12),
    .p20(p20),.p21(p21),.p22(p22),
    .edge_out(edge_out),.out_valid(out_valid)
);

task feed; input [7:0] a,b,c,d,e,f,g,h,i;
begin
    p00=a; p01=b; p02=c;
    p10=d; p11=e; p12=f;
    p20=g; p21=h; p22=i;
    pv=1; @(posedge clk); pv=0;
end
endtask

initial begin
    @(posedge clk); rst_n = 1;
    // flat region - expect 0
    feed(100,100,100, 100,100,100, 100,100,100);
    repeat(5) @(posedge clk);
    $display("flat: edge=%0d (expect 0)", edge_out);

    // vertical edge
    feed(0,0,255, 0,0,255, 0,0,255);
    repeat(5) @(posedge clk);
    $display("vert edge: edge=%0d", edge_out);

    // horizontal edge
    feed(0,0,0, 0,0,0, 255,255,255);
    repeat(5) @(posedge clk);
    $display("horiz edge: edge=%0d", edge_out);

    $finish;
end

initial begin
    $dumpfile("tb_sobel.vcd");
    $dumpvars(0, tb_sobel);
end

endmodule
