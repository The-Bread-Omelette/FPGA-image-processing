module uart_tx #(
    parameter CLK_FREQ  = 100_000_000,
    parameter BAUD_RATE = 115200
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] data_in,
    input  wire       send,
    output reg        tx,
    output reg        busy
);

localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

localparam IDLE  = 2'd0;
localparam START = 2'd1;
localparam DATA  = 2'd2;
localparam STOP  = 2'd3;

reg [1:0]  state;
reg [15:0] clk_cnt;
reg [2:0]  bit_idx;
reg [7:0]  tx_shift;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        state <= IDLE; tx <= 1; busy <= 0;
        clk_cnt <= 0; bit_idx <= 0; tx_shift <= 0;
    end else begin
        case (state)
            IDLE:  begin
                       tx <= 1; busy <= 0;
                       if (send) begin tx_shift <= data_in; state <= START; busy <= 1; clk_cnt <= 0; end
                   end
            START: begin
                       tx <= 0;
                       if (clk_cnt == CLKS_PER_BIT - 1) begin state <= DATA; clk_cnt <= 0; bit_idx <= 0; end
                       else clk_cnt <= clk_cnt + 1;
                   end
            DATA:  begin
                       tx <= tx_shift[bit_idx];
                       if (clk_cnt == CLKS_PER_BIT - 1) begin
                           clk_cnt <= 0;
                           if (bit_idx == 7) state <= STOP;
                           else bit_idx <= bit_idx + 1;
                       end else clk_cnt <= clk_cnt + 1;
                   end
            STOP:  begin
                       tx <= 1;
                       if (clk_cnt == CLKS_PER_BIT - 1) begin state <= IDLE; clk_cnt <= 0; end
                       else clk_cnt <= clk_cnt + 1;
                   end
        endcase
    end
end

endmodule
