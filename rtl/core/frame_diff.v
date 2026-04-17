// Stores previous frame, outputs |current - previous|
// frame_start: pulse at beginning of each new frame
module frame_diff #(
    parameter IMG_WIDTH  = 320,
    parameter IMG_HEIGHT = 240
)(
    input  wire        clk,
    input  wire        rst_n,
    input  wire        pixel_valid,
    input  wire [7:0]  pixel_in,
    input  wire        frame_start,
    input  wire [7:0]  diff_thresh,
    output reg  [7:0]  diff_out,
    output reg         out_valid,
    output reg         motion_flag
);

localparam FRAME_SZ = IMG_WIDTH * IMG_HEIGHT;

reg [7:0] fbuf [0:FRAME_SZ-1];
reg [$clog2(FRAME_SZ)-1:0] ptr;
reg has_prev_frame;

integer k;
initial begin
    for (k = 0; k < FRAME_SZ; k = k + 1) fbuf[k] = 0;
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        ptr <= 0; has_prev_frame <= 0; out_valid <= 0; motion_flag <= 0;
    end else begin
        out_valid <= 0;

        if (frame_start) begin
            ptr         <= 0;
            motion_flag <= 0;
            if (!has_prev_frame) has_prev_frame <= 1;
        end

        if (pixel_valid) begin
            if (has_prev_frame) begin
                automatic reg [7:0] d;
                d = (pixel_in > fbuf[ptr]) ? pixel_in - fbuf[ptr] : fbuf[ptr] - pixel_in;
                diff_out  <= (d < diff_thresh) ? 8'h00 : d;
                out_valid <= 1;
                if (d >= diff_thresh) motion_flag <= 1;
            end
            fbuf[ptr] <= pixel_in;
            ptr       <= ptr + 1;
        end
    end
end

endmodule
