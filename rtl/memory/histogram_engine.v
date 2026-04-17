// Accumulates 256-bin histogram in BRAM
// clear: reset all bins before new frame
// readout_req: host requests all 256 values streamed out (20-bit each, 3 bytes per bin)
module histogram_engine (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [7:0]  pixel_in,
    input  wire        pixel_valid,
    input  wire        clear,
    input  wire        readout_req,
    output reg         readout_ack,
    output reg  [19:0] hist_val,
    output reg  [7:0]  hist_bin,
    output reg         hist_valid
);

reg [19:0] bram [0:255];
integer    i;

reg [7:0]  rd_ptr;
reg        reading;
reg [1:0]  rd_phase;

initial begin
    for (i = 0; i < 256; i = i + 1) bram[i] = 0;
end

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        reading <= 0; readout_ack <= 0; hist_valid <= 0;
        rd_ptr <= 0; rd_phase <= 0;
    end else begin
        hist_valid  <= 0;
        readout_ack <= 0;

        if (clear)
            for (i = 0; i < 256; i = i + 1) bram[i] <= 0;

        if (pixel_valid && !reading)
            bram[pixel_in] <= bram[pixel_in] + 1;

        if (readout_req && !reading) begin
            reading  <= 1;
            rd_ptr   <= 0;
            rd_phase <= 0;
        end

        if (reading) begin
            rd_phase <= rd_phase + 1;
            case (rd_phase)
                2'd1: begin
                    hist_val   <= bram[rd_ptr];
                    hist_bin   <= rd_ptr;
                    hist_valid <= 1;
                    if (rd_ptr == 8'hFF) begin reading <= 0; readout_ack <= 1; end
                    else begin rd_ptr <= rd_ptr + 1; rd_phase <= 0; end
                end
                default:;
            endcase
        end
    end
end

endmodule
