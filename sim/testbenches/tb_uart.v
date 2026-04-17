`timescale 1ns/1ps

module tb_uart;

reg        clk = 0, rst_n = 0;
reg  [7:0] tx_data;
reg        tx_send;
wire       tx_line, tx_busy;
wire [7:0] rx_data;
wire       rx_valid;

always #5 clk = ~clk;

uart_tx #(.CLK_FREQ(100_000_000),.BAUD_RATE(115200)) u_tx (
    .clk(clk),.rst_n(rst_n),
    .data_in(tx_data),.send(tx_send),
    .tx(tx_line),.busy(tx_busy)
);

uart_rx #(.CLK_FREQ(100_000_000),.BAUD_RATE(115200)) u_rx (
    .clk(clk),.rst_n(rst_n),
    .rx(tx_line),
    .data_out(rx_data),.data_valid(rx_valid)
);

task send_byte; input [7:0] b;
begin
    @(posedge clk);
    tx_data = b; tx_send = 1;
    @(posedge clk); tx_send = 0;
    wait(!tx_busy);
end
endtask

integer i;
initial begin
    @(posedge clk); rst_n = 1;
    #100;
    for (i = 0; i < 5; i = i+1) begin
        send_byte(8'hA0 + i);
        wait(rx_valid);
        @(posedge clk);
        if (rx_data == 8'hA0 + i)
            $display("PASS byte %0d: 0x%02X", i, rx_data);
        else
            $display("FAIL byte %0d: got 0x%02X", i, rx_data);
    end
    $finish;
end

endmodule
