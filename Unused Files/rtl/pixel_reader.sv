module pixel_streamer(
    input  logic clk,
    input  logic rst_n,

    // SDRAM interface
    input  logic        sdram_ready,
    input  logic [15:0] sdram_dout,
    input  logic        sdram_dout_valid,
    output logic        sdram_read_req,
    output logic [24:0] sdram_addr,

    // Output pixel stream (8-bit)
    output logic [7:0] pixel,
    output logic       pixel_valid,
    output logic       pixel_done
);

    parameter IMG_WIDTH  = 1000;
    parameter IMG_HEIGHT = 1000;
    parameter TOTAL_PIXELS = IMG_WIDTH * IMG_HEIGHT;

    logic [31:0] pixel_count;
    logic which_byte;

    assign pixel_done = (pixel_count == TOTAL_PIXELS);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pixel_count <= 0;
            which_byte <= 0;
            pixel_valid <= 0;
            sdram_read_req <= 1;
            sdram_addr <= 0;
        end else begin
            pixel_valid <= 0;

            if (sdram_dout_valid) begin
                if (!which_byte) begin
                    pixel <= sdram_dout[15:8];
                    pixel_valid <= 1;
                    which_byte <= 1;
                    pixel_count <= pixel_count + 1;
                end else begin
                    pixel <= sdram_dout[7:0];
                    pixel_valid <= 1;
                    which_byte <= 0;
                    pixel_count <= pixel_count + 1;

                    // Next SDRAM address
                    sdram_addr <= sdram_addr + 1;
                end
            end

            if (sdram_ready)
                sdram_read_req <= !pixel_done;

        end
    end

endmodule
