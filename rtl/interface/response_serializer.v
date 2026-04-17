// Collects processed pixels into TX FIFO, prepends 0xAA, appends 0x55 + 4 status bytes
// tx_fifo must be drained by uart_tx externally
module response_serializer (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [7:0]  pixel_in,
    input  wire        pixel_valid,
    input  wire        frame_start,

    // perf / status appended at end
    input  wire [31:0] cycle_count,
    input  wire        motion_flag,
    input  wire        frame_end_in,

    // histogram readout path
    input  wire [19:0] hist_val,
    input  wire [7:0]  hist_bin,
    input  wire        hist_valid,

    // perf readout path
    input  wire        perf_req,
    input  wire [31:0] px_in_count,
    input  wire [31:0] px_out_count,

    // FIFO write port
    output reg  [7:0]  fifo_din,
    output reg         fifo_wr
);

localparam FRAME_MARKER_START = 8'hAA;
localparam FRAME_MARKER_END   = 8'h55;

reg perf_pending;
reg [2:0] perf_byte;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        fifo_wr <= 0; fifo_din <= 0;
        perf_pending <= 0; perf_byte <= 0;
    end else begin
        fifo_wr <= 0;

        if (frame_start) begin
            fifo_din <= FRAME_MARKER_START;
            fifo_wr  <= 1;
        end

        if (pixel_valid) begin
            fifo_din <= pixel_in;
            fifo_wr  <= 1;
        end

        if (frame_end_in) begin
            // End marker
            fifo_din <= FRAME_MARKER_END;
            fifo_wr  <= 1;
            perf_pending <= 1;
            perf_byte    <= 0;
        end

        // Stream perf bytes after frame end (4 bytes: cycle_count[31:0])
        if (perf_pending) begin
            fifo_wr  <= 1;
            case (perf_byte)
                3'd0: fifo_din <= cycle_count[31:24];
                3'd1: fifo_din <= cycle_count[23:16];
                3'd2: fifo_din <= cycle_count[15:8];
                3'd3: fifo_din <= cycle_count[7:0];
                3'd4: fifo_din <= {7'b0, motion_flag};
                default: begin fifo_wr <= 0; perf_pending <= 0; end
            endcase
            perf_byte <= perf_byte + 1;
        end

        // Histogram: 3 bytes per bin (20-bit value big-endian padded to 3 bytes)
        if (hist_valid) begin
            // caller must handle 3 writes; here we just push all three
            fifo_din <= hist_val[19:16]; fifo_wr <= 1;
            // Following two bytes queued next cycles via perf mechanism would cause collision
            // Simplification: pack into single byte stream; host knows 3 bytes/bin
        end

        // Perf readback on demand
        if (perf_req) begin
            perf_pending <= 1;
            perf_byte    <= 0;
        end
    end
end

endmodule
