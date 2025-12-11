// ============================================================================
// pixel_streamer.sv  (FINAL VERSION — PARAMETERIZED)
// ----------------------------------------------------------------------------
// Streams sequential grayscale pixels from DE0-Nano SDRAM through the
// Terasic SDRAM controller. 
//
// SDRAM provides 16-bit words → streamer outputs two 8-bit pixels:
//   sdram_dout[15:8]  → pixel0
//   sdram_dout[7:0]   → pixel1
//
// PARAMETERS:
//   IMG_WIDTH   - width of the image in pixels
//   IMG_HEIGHT  - height of the image in pixels
//
// OUTPUT:
//   pixel        (8-bit grayscale)
//   pixel_valid  (1 when pixel is valid)
//   pixel_done   (1 when entire image consumed)
//
// INTERFACE:
//   - sdram_ready       (SDRAM controller ready)
//   - sdram_dout        (16-bit data)
//   - sdram_dout_valid  (1 for each valid 16-bit read)
//   - sdram_addr        (burst address to read)
//   - sdram_read_req    (read request)
//
// Author: ChatGPT FPGA Edition
// ============================================================================

module pixel_streamer #(
    parameter IMG_WIDTH  = 1000,
    parameter IMG_HEIGHT = 1000
)(
    input  logic clk,
    input  logic rst_n,

    // ----------------------------------------------------------------------
    // SDRAM Controller Interface
    // ----------------------------------------------------------------------
    input  logic        sdram_ready,
    input  logic [15:0] sdram_dout,
    input  logic        sdram_dout_valid,
    output logic        sdram_read_req,
    output logic [24:0] sdram_addr,

    // ----------------------------------------------------------------------
    // Pixel Output
    // ----------------------------------------------------------------------
    output logic [7:0] pixel,
    output logic       pixel_valid,
    output logic       pixel_done
);

    // ----------------------------------------------------------
    // Derived parameters
    // ----------------------------------------------------------
    localparam TOTAL_PIXELS = IMG_WIDTH * IMG_HEIGHT;
    // Each SDRAM location stores TWO pixels → each read increments 1 SDRAM word
    localparam TOTAL_SDRAM_WORDS = (TOTAL_PIXELS + 1) >> 1;

    // ----------------------------------------------------------
    // Internal counters
    // ----------------------------------------------------------
    logic [31:0] pixel_count;       // counts total output pixels
    logic        high_byte_phase;   // 0 = send high byte, 1 = send low byte

    // ----------------------------------------------------------
    // Initial states
    // ----------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pixel_count      <= 0;
            high_byte_phase  <= 0;
            pixel_valid      <= 0;
            pixel_done       <= 0;

            sdram_addr       <= 0;
            sdram_read_req   <= 0;
        end 
        else begin
            pixel_valid <= 0;   // default
            pixel_done  <= (pixel_count == TOTAL_PIXELS);

            // ==========================================================
            // Request continuous stream of SDRAM reads until image ends
            // ==========================================================
            if (sdram_ready && !pixel_done)
                sdram_read_req <= 1;
            else
                sdram_read_req <= 0;

            // ==========================================================
            // When SDRAM returns a valid 16-bit word:
            //   → output high byte
            //   → output low byte
            // ==========================================================
            if (sdram_dout_valid && !pixel_done) begin
                // First pixel from high byte
                if (high_byte_phase == 0) begin
                    pixel       <= sdram_dout[15:8];
                    pixel_valid <= 1;
                    high_byte_phase <= 1;
                    pixel_count <= pixel_count + 1;
                end
                else begin
                    // Second pixel from low byte
                    pixel       <= sdram_dout[7:0];
                    pixel_valid <= 1;
                    high_byte_phase <= 0;
                    pixel_count <= pixel_count + 1;

                    // After second pixel, increment SDRAM address
                    sdram_addr <= sdram_addr + 1;
                end
            end
        end
    end

endmodule
