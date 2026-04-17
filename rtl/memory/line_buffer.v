module line_buffer #(
    parameter IMG_WIDTH  = 320,
    parameter PIXEL_BITS = 8
)(
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  pixel_valid,
    input  wire [PIXEL_BITS-1:0] pixel_in,

    output reg  [PIXEL_BITS-1:0] p00, p01, p02,
    output reg  [PIXEL_BITS-1:0] p10, p11, p12,
    output reg  [PIXEL_BITS-1:0] p20, p21, p22,
    output reg                   window_valid
);

reg [PIXEL_BITS-1:0] row0 [0:IMG_WIDTH-1];
reg [PIXEL_BITS-1:0] row1 [0:IMG_WIDTH-1];
reg [PIXEL_BITS-1:0] row2 [0:IMG_WIDTH-1];

reg [$clog2(IMG_WIDTH)-1:0] col;
reg [1:0]  active_row;
reg [1:0]  rows_filled;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        col <= 0; active_row <= 0; rows_filled <= 0; window_valid <= 0;
    end else begin
        window_valid <= 0;
        if (pixel_valid) begin
            case (active_row)
                2'd0: row0[col] <= pixel_in;
                2'd1: row1[col] <= pixel_in;
                2'd2: row2[col] <= pixel_in;
                default:;
            endcase

            if (col == IMG_WIDTH - 1) begin
                col <= 0;
                active_row <= (active_row == 2) ? 0 : active_row + 1;
                if (rows_filled < 3) rows_filled <= rows_filled + 1;
            end else begin
                col <= col + 1;
            end

            if (rows_filled >= 2 && col >= 2) begin
                case (active_row)
                    2'd0: begin
                        {p00,p01,p02} <= {row0[col-2], row0[col-1], row0[col]};
                        {p10,p11,p12} <= {row1[col-2], row1[col-1], row1[col]};
                        {p20,p21,p22} <= {row2[col-2], row2[col-1], row2[col]};
                    end
                    2'd1: begin
                        {p00,p01,p02} <= {row1[col-2], row1[col-1], row1[col]};
                        {p10,p11,p12} <= {row2[col-2], row2[col-1], row2[col]};
                        {p20,p21,p22} <= {row0[col-2], row0[col-1], row0[col]};
                    end
                    2'd2: begin
                        {p00,p01,p02} <= {row2[col-2], row2[col-1], row2[col]};
                        {p10,p11,p12} <= {row0[col-2], row0[col-1], row0[col]};
                        {p20,p21,p22} <= {row1[col-2], row1[col-1], row1[col]};
                    end
                    default:;
                endcase
                window_valid <= 1;
            end
        end
    end
end

endmodule
