// ============================================================================
// tb_compression_core.sv
// ----------------------------------------------------------------------------
// Verification testbench for compression_core.sv
//
// Tests:
//   - Random histograms (16-bit, 1024 bins)
//   - Exact matching outputs for all 42 compressed values
//   - Implements SAME reference computation as Python code
//   - Self-checking with assertions
//   - Dumps VCD
//
// Thrishaank's DE0-Nano SPAD compression engine
// ============================================================================

`timescale 1ns/1ps

module tb_compression_core;

    // ------------------------------------------------------------
    // Parameters
    // ------------------------------------------------------------
    localparam N = 1024;
    localparam K = 42;

    // ------------------------------------------------------------
    // DUT I/O
    // ------------------------------------------------------------
    logic clk;
    logic rst_n;
    logic start;
    logic [15:0] hist_in;
    logic hist_valid;

    logic [31:0] B_out [0:41];
    logic done;

    // ------------------------------------------------------------
    // Instantiate DUT
    // ------------------------------------------------------------
    compression_core DUT (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),

        .hist_in(hist_in),
        .hist_valid(hist_valid),

        .B_out(B_out),
        .done(done)
    );

    // ------------------------------------------------------------
    // Clock generator
    // ------------------------------------------------------------
    initial clk = 0;
    always #10 clk = ~clk;    // 50 MHz

    // ------------------------------------------------------------
    // Reset
    // ------------------------------------------------------------
    initial begin
        rst_n = 0;
        start = 0;
        hist_in = 0;
        hist_valid = 0;
        #100;
        rst_n = 1;
    end

    // ------------------------------------------------------------
    // Golden Reference Model (matches Python)
    // ------------------------------------------------------------
    logic [15:0] hist [0:N-1];
    logic [7:0]  C [0:K-1][0:N-1];
    logic [31:0] B_ref [0:K-1];

    // Build hybrid matrix C
    task build_C_matrix;
        int i, k;
        int g;
        begin
            // Coarse rows (0..31)
            for (k = 0; k < 32; k++) begin
                for (i = 0; i < N; i++) begin
                    C[k][i] = ((i >= k*32) && (i < (k+1)*32)) ? 1 : 0;
                end
            end

            // Gray rows (32..41)
            for (k = 32; k < 42; k++) begin
                automatic int gray_bit = k - 32;
                for (i = 0; i < N; i++) begin
                    g = i ^ (i >> 1);
                    C[k][i] = (g >> gray_bit) & 1;
                end
            end
        end
    endtask

    // Compute reference B = C * hist
    task compute_reference;
        int i, k;
        begin
            // Clear reference vector
            for (k = 0; k < K; k++)
                B_ref[k] = 0;

            // Accumulate
            for (i = 0; i < N; i++) begin
                for (k = 0; k < K; k++) begin
                    if (C[k][i])
                        B_ref[k] += hist[i];
                end
            end
        end
    endtask

    // ------------------------------------------------------------
    // Test Procedure
    // ------------------------------------------------------------
    int test_idx;
    int i;

    initial begin
        // Enable VCD dump
        $dumpfile("tb_compression_core.vcd");
        $dumpvars(0, tb_compression_core);

        build_C_matrix();
        $display("Hybrid matrix C built.");

        // Wait for reset to complete
        wait(rst_n == 1);
        repeat(5) @(posedge clk);
        $display("[INFO] Reset complete, starting tests...");

        // Debug monitor
        fork
            begin
                forever begin
                    #10000; // Every 10us
                    $display("[DEBUG] Time=%0t state=%0d i_idx=%0d k_idx=%0d done=%b", 
                             $time, DUT.state, DUT.i_idx, DUT.k_idx, done);
                end
            end
        join_none

        for (test_idx = 0; test_idx < 5; test_idx++) begin
            $display("\n===============================================");
            $display(" Running test %0d", test_idx);
            $display("===============================================\n");

            // Generate random histogram
            for (i = 0; i < N; i++) begin
                hist[i] = $urandom_range(0, 65535);
            end

            // Compute reference result
            compute_reference();

            // Feed histogram to DUT  
            @(posedge clk);
            start <= 1;
            @(posedge clk);
            start <= 0;

            // Provide histogram data: assert valid when in LOAD_HIST
            for (i = 0; i < N; i++) begin
                // Wait for core to be ready (in LOAD_HIST state)
                while (DUT.state != 1) @(posedge clk);
                
                // Provide data
                hist_in <= hist[i];
                hist_valid <= 1;
                @(posedge clk);
                hist_valid <= 0;
            end

            // Wait for DUT to finish
            wait(done == 1);
            @(posedge clk);

            // Compare DUT output with reference
            for (i = 0; i < K; i++) begin
                if (B_out[i] !== B_ref[i]) begin
                    $display("ERROR: Mismatch at k=%0d: DUT=%0d  REF=%0d",
                             i, B_out[i], B_ref[i]);
                    $fatal("Compression mismatch!");
                end
            end

            $display("Test %0d PASSED ✔", test_idx);
        end

        $display("\nAll tests PASSED! 🎉\n");
        $finish;
    end

endmodule
