`timescale 1ns / 1ps

// ============================================================================
// tb_top_real_sdram.sv
// ----------------------------------------------------------------------------
// FULL SYSTEM TESTBENCH USING YOUR REAL SDRAM CONTROLLER
// Simulates the real SDRAM read sequence:
//
//   ACTIVATE → READ → WAIT (CAS latency) → data_valid
//
// SDRAM model:
//   - Functional, not cycle-accurate DRAM device
//   - Supports only row/col decoding and READ command
//
// Pipeline tested:
//   SDRAM → pixel_streamer → rle_compressor → serializer
// ============================================================================

module tb_top_real_sdram;

    // ----------------------------------------------------------
    // Clock (50 MHz) and Reset
    // ----------------------------------------------------------
    logic clk;
    logic rst_n;

    initial begin
        clk = 0;
        forever #10 clk = ~clk;    // 20 ns = 50 MHz
    end

    initial begin
        rst_n = 0;
        #200;
        rst_n = 1;
    end


    // ----------------------------------------------------------
    // Fake SDRAM memory (16-bit words)
    // ----------------------------------------------------------
    logic [15:0] SDRAM_MEM [0:65535];

    // Load test image into simulated SDRAM
    initial begin
        integer i;
        reg [7:0] pixel_mem [0:65535];

        $display("*** Loading test_image.hex into simulated SDRAM ***");
        $readmemh("test_image.hex", pixel_mem);

        for (i = 0; i < 32768; i++) begin
            SDRAM_MEM[i] = {pixel_mem[2*i], pixel_mem[2*i+1]};
        end

        $display("*** SDRAM model initialized ***");
    end


    // ----------------------------------------------------------
    // DUT I/O (matches your top.sv)
    // ----------------------------------------------------------
    wire [12:0] DRAM_ADDR;
    wire [1:0] DRAM_BA;
    wire DRAM_CAS_N, DRAM_CKE, DRAM_CS_N;
    tri [15:0] DRAM_DQ;
    wire DRAM_LDQM, DRAM_UDQM, DRAM_RAS_N, DRAM_WE_N;
    wire DRAM_CLK;
    wire LEDR0;

    // ----------------------------------------------------------
    // Instantiate top-level design
    // ----------------------------------------------------------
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


    // ----------------------------------------------------------
    // SDRAM MODEL (Functional — Thin Wrapper)
    // ----------------------------------------------------------
    // READ cycle detection:
    //   CS=0, RAS=1, CAS=0, WE=1  → READ
    //
    // Address decoding:
    //   address = {bank[1:0], row[12:0], col[9:0]}
    //
    // The model returns data after 3 cycles (CAS latency = 3)
    // ----------------------------------------------------------

    logic [15:0] dq_drv;
    assign DRAM_DQ = dq_drv;   // tri-state automatically if Z

    logic [2:0] cas_pipe_valid;
    logic [15:0] cas_pipe_data [0:2];

    always_ff @(posedge clk) begin
        // Shift CAS pipeline
        cas_pipe_valid <= {cas_pipe_valid[1:0], 1'b0};

        // READ command detect
        if (DRAM_CS_N == 0 && DRAM_RAS_N == 1 && DRAM_CAS_N == 0 && DRAM_WE_N == 1) begin
            int address;
            address = {DRAM_BA, DRAM_ADDR};
            cas_pipe_data[0] <= SDRAM_MEM[address];
            cas_pipe_valid[0] <= 1'b1;

            $display("READ CMD: addr=%0d  data=%h", address, SDRAM_MEM[address]);
        end

        // After CAS latency = 3 cycles, drive DQ bus
        if (cas_pipe_valid[2]) begin
            dq_drv <= cas_pipe_data[2];
        end
        else begin
            dq_drv <= 16'hzzzz;  // high-Z otherwise
        end
    end


    // ----------------------------------------------------------
    // Capture serializer output to file
    // ----------------------------------------------------------
    integer fd;
    initial fd = $fopen("compressed_bits.bin", "wb");

    always @(posedge clk) begin
        if (rst_n && (LEDR0 === 1'b0 || LEDR0 === 1'b1)) begin
            $fwrite(fd, "%c", LEDR0);
        end
    end


    // ----------------------------------------------------------
    // End simulation
    // ----------------------------------------------------------
    initial begin
        #3_000_000;   // 3 ms simulated time = plenty
        $display("*** Simulation finished. Output in compressed_bits.bin ***");
        $fclose(fd);
        $stop;
    end

endmodule
