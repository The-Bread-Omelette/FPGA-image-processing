// Measures cycles from frame_start to frame_end
// Pixel counters for in/out throughput verification
module perf_counter (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        frame_start,
    input  wire        frame_end,
    input  wire        px_in_valid,
    input  wire        px_out_valid,
    output reg  [31:0] cycle_count,
    output reg  [31:0] px_in_count,
    output reg  [31:0] px_out_count,
    output reg         done
);

reg [31:0] cc, pic, poc;
reg        running;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        cc <= 0; pic <= 0; poc <= 0;
        cycle_count <= 0; px_in_count <= 0; px_out_count <= 0;
        running <= 0; done <= 0;
    end else begin
        if (frame_start) begin
            cc <= 0; pic <= 0; poc <= 0;
            running <= 1; done <= 0;
        end
        if (running) begin
            cc <= cc + 1;
            if (px_in_valid)  pic <= pic + 1;
            if (px_out_valid) poc <= poc + 1;
            if (frame_end) begin
                cycle_count  <= cc;
                px_in_count  <= pic;
                px_out_count <= poc;
                running <= 0; done <= 1;
            end
        end
    end
end

endmodule
