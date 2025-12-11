`timescale 1ns/1ps

// ============================================================================
// tb_top_selfcheck.sv
// ----------------------------------------------------------------------------
// FULL SELF-CHECKING PIPELINE:
//
//   SDRAM → pixel_streamer → rle_compressor → serializer
//
// Testbench:
//   - Loads original image from test_image.hex
//   - Loads SDRAM model from same file
//   - Captures serialized RLE bits
//   - Decodes RLE INSIDE simulation
//   - Reconstructs image
//   - Compares reconstructed ↔ original
//
// Produces:
//    PASS  (if images match)
//    FAIL  (if any pixels differ)
// ============================================================================

module tb_top_selfcheck;

    // ------------------------------------------------------------------------
    // Clock + Reset
    // ------------------------------------------------------------------------
    logic clk = 0;
    always #10 clk = ~clk;     // 50 MHz

    logic rst_n = 0;
    initial begin
        #200 rst_n = 1;
    end

    // ------------------------------------------------------------------------
    // Parameters for test image size
    // ------------------------------------------------------------------------
    localparam W = 16;      // example width
    localparam H = 16;      // example height
    localparam TOTAL = W*H;


    // ------------------------------------------------------------------------
    // SDRAM model memory
    // ------------------------------------------------------------------------
    logic [15:0] SDRAM_MEM [0:65535];
    logic [7:0]  ORIGINAL [0:65535];

    initial begin
        integer i;

        $display("Loading test_image.hex...");
        $readmemh("test_image.hex", ORIGINAL);

        // Pack 2 pixels per SDRAM word
        for (i = 0; i < TOTAL/2; i++) begin
            SDRAM_MEM[i] = { ORIGINAL[2*i], ORIGINAL[2*i+1] };
        end
    end

    // ------------------------------------------------------------------------
    // Instantiate DUT (top.sv)
    // ------------------------------------------------------------------------
    wire LEDR0;

    wire [12:0] DRAM_ADDR;
    wire [1:0]  DRAM_BA;
    wire DRAM_CAS_N, DRAM_CS_N, DRAM_CKE;
    tri  [15:0] DRAM_DQ;
    wire DRAM_LDQM, DRAM_UDQM, DRAM_RAS_N, DRAM_WE_N, DRAM_CLK;

    top DUT (
        .CLOCK_50(clk),
        .KEY0(rst_n),

        .LEDR0(LEDR0),

        .DRAM_ADDR(DRAM_ADDR),
        .DRAM_BA(DRAM_BA),
        .DRAM_CAS_N(DRAM_CAS_N),
        .DRAM_CKE(DRAM_CKE),
        .DRAM_CS_N(DRAM_CS_N),
        .DRAM_DQ(DRAM_DQ),
        .DRAM_LDQM(DRAM_LDQM),
        .DRAM_UDQM(DRAM_UDQM),
        .DRAM_RAS_N(DRAM_RAS_N),
        .DRAM_WE_N(DRAM_WE_N),
        .DRAM_CLK(DRAM_CLK)
    );

    // ------------------------------------------------------------------------
    // Functional SDRAM model (matches your controller)
    // ------------------------------------------------------------------------
    logic [15:0] dq_drv;
    assign DRAM_DQ = dq_drv;

    logic [2:0] pip_v;
    logic [15:0] pip_d[0:2];

    always_ff @(posedge clk) begin
        pip_v <= {pip_v[1:0], 1'b0};

        // READ command detect
        if (DRAM_CS_N == 0 && DRAM_RAS_N == 1 && DRAM_CAS_N == 0 && DRAM_WE_N == 1) begin
            int address;
            address = {DRAM_BA, DRAM_ADDR};
            pip_d[0] <= SDRAM_MEM[address];
            pip_v[0] <= 1'b1;
            $display("SDRAM READ: addr=%0d data=%h", address, SDRAM_MEM[address]);
        end

        if (pip_v[2])
            dq_drv <= pip_d[2];
        else
            dq_drv <= 16'hzzzz;
    end

    // ------------------------------------------------------------------------
    // Capture serializer 1-bit output
    // ------------------------------------------------------------------------
    bit serial_bits [0:5000000];  // up to 5M bits
    int bit_index = 0;

    always @(posedge clk) begin
        if (rst_n && (LEDR0 === 1'b0 || LEDR0 === 1'b1)) begin
            serial_bits[bit_index] = LEDR0;
            bit_index++;
        end
    end

    // ------------------------------------------------------------------------
    // SELF-CHECK LOGIC:
    // Decode RLE bitstream → reconstruct image
    // ------------------------------------------------------------------------
    initial begin
        int i, p;
        int idx;
        bit [7:0]  value;
        bit [15:0] count;
        int reconstructed_idx;
        bit [7:0] RECON [0:65535];

        wait (bit_index > 24);  // wait some output

        $display("Decoding RLE inside simulation...");

        idx = 0;
        reconstructed_idx = 0;

        // RLE decoding loop
        while (idx + 24 <= bit_index && reconstructed_idx < TOTAL) begin

            // Extract value (8 bits)
            value = 0;
            for (i = 0; i < 8; i++)
                value = {value[6:0], serial_bits[idx+i]};
            idx += 8;

            // Extract count (16 bits)
            count = 0;
            for (i = 0; i < 16; i++)
                count = {count[14:0], serial_bits[idx+i]};
            idx += 16;

            // Write pixels
            for (p = 0; p < count && reconstructed_idx < TOTAL; p++)
                RECON[reconstructed_idx++] = value;
        end

        // --------------------------------------------------------------------
        // Compare reconstructed image to original
        // --------------------------------------------------------------------
        int errors = 0;
        for (i = 0; i < TOTAL; i++) begin
            if (RECON[i] !== ORIGINAL[i]) begin
                $display("Mismatch at pixel %0d: expected %0d, got %0d",
                         i, ORIGINAL[i], RECON[i]);
                errors++;
            end
        end

        if (errors == 0)
            $display("\n==============================\n      PASS — IMAGE MATCHES!\n==============================");
        else
            $display("\n==============================\n      FAIL — %0d mismatches\n==============================", errors);

        $stop;
    end

endmodule
