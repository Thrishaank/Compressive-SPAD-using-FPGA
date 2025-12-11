// ============================================================================
// rle_compressor.sv  (FINAL VERSION)
// ----------------------------------------------------------------------------
// Run-Length Encoder for 8-bit grayscale pixel stream.
//
// INPUT:
//   pixel        (8-bit pixel from SDRAM stream)
//   valid        (1 when pixel is valid)
//   clk, rst_n   (system clock + active-low reset)
//
// OUTPUT:
//   rle_ready    (1-cycle pulse when a run is completed)
//   rle_value    (pixel value of the run)
//   rle_count    (how many times that pixel repeated)
//
// BEHAVIOR:
//   - Collects runs of identical pixels.
//   - When a new (different) pixel arrives:
//         output previous pixel + count (rle_ready=1 for 1 cycle)
//         reset count to 1
//   - First pixel initializes the run state.
// ============================================================================

module rle_compressor(
    input  logic       clk,
    input  logic       rst_n,

    input  logic [7:0] pixel,
    input  logic       valid,

    output logic       rle_ready,
    output logic [7:0] rle_value,
    output logic [15:0] rle_count
);

    // Internal registers
    logic       first_pixel;     // Tracks first pixel arrival
    logic [7:0] run_value;
    logic [15:0] run_count;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            first_pixel <= 1;
            run_value   <= 8'd0;
            run_count   <= 16'd0;

            rle_ready   <= 0;
            rle_value   <= 0;
            rle_count   <= 0;
        end
        else begin
            rle_ready <= 0;  // default: no output this cycle

            if (valid) begin
                // ------------------------------------------------------
                // FIRST PIXEL CASE
                // ------------------------------------------------------
                if (first_pixel) begin
                    run_value   <= pixel;
                    run_count   <= 16'd1;
                    first_pixel <= 0;
                end

                // ------------------------------------------------------
                // SAME PIXEL → increment count
                // ------------------------------------------------------
                else if (pixel == run_value) begin
                    run_count <= run_count + 16'd1;
                end

                // ------------------------------------------------------
                // NEW PIXEL → output previous RLE run
                // ------------------------------------------------------
                else begin
                    // Emit previous RLE block
                    rle_value <= run_value;
                    rle_count <= run_count;
                    rle_ready <= 1;

                    // Start new run
                    run_value <= pixel;
                    run_count <= 16'd1;
                end
            end
        end
    end

endmodule
