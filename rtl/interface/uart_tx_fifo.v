// Simple synchronous FIFO to buffer outgoing bytes
// Depth must be power of 2
module uart_tx_fifo #(
    parameter DEPTH = 256
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] din,
    input  wire       wr_en,
    input  wire       rd_en,
    output wire [7:0] dout,
    output wire       empty,
    output wire       full
);

localparam AW = $clog2(DEPTH);

reg [7:0]    mem  [0:DEPTH-1];
reg [AW-1:0] wr_ptr, rd_ptr;
reg [AW:0]   count;

assign empty = (count == 0);
assign full  = (count == DEPTH);
assign dout  = mem[rd_ptr];

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        wr_ptr <= 0; rd_ptr <= 0; count <= 0;
    end else begin
        if (wr_en && !full)  begin mem[wr_ptr] <= din; wr_ptr <= wr_ptr + 1; end
        if (rd_en && !empty) begin rd_ptr <= rd_ptr + 1; end

        case ({wr_en && !full, rd_en && !empty})
            2'b10: count <= count + 1;
            2'b01: count <= count - 1;
            default:;
        endcase
    end
end

endmodule
