module uart_rx #(
    parameter CLK_FREQ  = 100_000_000,
    parameter BAUD_RATE = 115200
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx,
    output reg  [7:0] data_out,
    output reg        data_valid
);

localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

localparam IDLE  = 2'd0;
localparam START = 2'd1;
localparam DATA  = 2'd2;
localparam STOP  = 2'd3;

reg [1:0]  state;
reg [15:0] clk_cnt;
reg [2:0]  bit_idx;
reg [7:0]  rx_shift;
reg        rx_s0, rx_s1;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin rx_s0 <= 1; rx_s1 <= 1; end
    else        begin rx_s0 <= rx; rx_s1 <= rx_s0; end
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        state <= IDLE; clk_cnt <= 0; bit_idx <= 0;
        rx_shift <= 0; data_out <= 0; data_valid <= 0;
    end else begin
        data_valid <= 0;
        case (state)
            IDLE:  if (!rx_s1) begin state <= START; clk_cnt <= 0; end

            START: if (clk_cnt == CLKS_PER_BIT/2 - 1) begin
                       if (!rx_s1) begin state <= DATA; clk_cnt <= 0; bit_idx <= 0; end
                       else             state <= IDLE;
                   end else clk_cnt <= clk_cnt + 1;

            DATA:  if (clk_cnt == CLKS_PER_BIT - 1) begin
                       clk_cnt <= 0;
                       rx_shift[bit_idx] <= rx_s1;
                       if (bit_idx == 7) state <= STOP;
                       else              bit_idx <= bit_idx + 1;
                   end else clk_cnt <= clk_cnt + 1;

            STOP:  if (clk_cnt == CLKS_PER_BIT - 1) begin
                       data_valid <= 1;
                       data_out   <= rx_shift;
                       state      <= IDLE;
                       clk_cnt    <= 0;
                   end else clk_cnt <= clk_cnt + 1;
        endcase
    end
end

endmodule
