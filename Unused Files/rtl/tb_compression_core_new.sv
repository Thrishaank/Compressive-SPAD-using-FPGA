`timescale 1ns / 1ps

module tb_compression_core_new;

    // Parameters
    parameter N = 1024;
    parameter K = 42;
    parameter NUM_TESTS = 5;

    // DUT signals
    logic clk;
    logic rst_n;
    logic start;
    logic [15:0] hist_in;
    logic hist_valid;
    logic [31:0] B_out [0:41];
    logic done;

    // Testbench variables
    logic [15:0] histogram [N];
    logic [31:0] expected_B [K];
    integer test_num;
    integer i, k;
    integer errors;
    integer hist_idx;

    // Instantiate DUT
    compression_core DUT (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .hist_in(hist_in),
        .hist_valid(hist_valid),
        .B_out(B_out),
        .done(done)
    );

    // Clock generation
    initial begin
        clk = 0;
        forever #10 clk = ~clk;
    end

    // Reference model - calculate expected B values
    task compute_reference_model;
        automatic logic [31:0] sum;
        automatic integer start_bin, end_bin;
        automatic integer gray_val, gray_prev;
        
        // Coarse blocks (rows 0-31)
        for (k = 0; k < 32; k++) begin
            start_bin = k * 32;
            end_bin = start_bin + 31;
            sum = 0;
            for (i = start_bin; i <= end_bin; i++) begin
                sum = sum + histogram[i];
            end
            expected_B[k] = sum[15:0];
        end
        
        // Gray code (rows 32-41, bits 9 down to 0)
        gray_prev = 0;
        for (k = 32; k < 42; k++) begin
            sum = 0;
            for (i = 0; i < N; i++) begin
                gray_val = (i >> (41-k)) ^ (i >> (42-k));
                if ((gray_val & 1) != (gray_prev & 1)) begin
                    sum = sum + histogram[i];
                end
                gray_prev = gray_val;
            end
            expected_B[k] = sum[15:0];
        end
    endtask

    // Generate random histogram
    task generate_histogram;
        for (i = 0; i < N; i++) begin
            histogram[i] = $urandom_range(0, 65535);
        end
    endtask

    // Histogram feeder task - streams data with one cycle pulses
    task feed_histogram;
        hist_valid = 0;
        hist_in = 0;
        
        $display("Feeder: Starting to feed %0d bins", N);
        for (hist_idx = 0; hist_idx < N; hist_idx++) begin
            // Wait for DUT to be in LOAD_HIST state (state == 1)
            while (DUT.state != 3'b001) @(posedge clk);
            
            hist_in = histogram[hist_idx];
            hist_valid = 1;
            @(posedge clk);
            hist_valid = 0;
            
            // Wait for DUT to exit LOAD_HIST
            while (DUT.state == 3'b001) @(posedge clk);
            
            // Progress indicator removed for cleaner output
        end
        $display("Feeder: Completed feeding all bins");
    endtask

    // Collect and verify outputs
    task collect_outputs;
        errors = 0;
        
        // Wait for done
        wait(done);
        @(posedge clk);
        
        // Check all outputs
        for (i = 0; i < K; i++) begin
            if (B_out[i] !== expected_B[i]) begin
                if (errors < 5) $display("ERROR: Test %0d, B[%0d] = %0d, expected %0d", 
                         test_num, i, B_out[i], expected_B[i]);
                errors++;
            end
        end
    endtask

    // Main test sequence
    initial begin
        // Initialize signals
        rst_n = 0;
        start = 0;
        hist_valid = 0;
        hist_in = 0;
        
        // Reset
        repeat(5) @(posedge clk);
        rst_n = 1;
        @(posedge clk);
        
        $display("======================================");
        $display("Starting Compression Core Tests");
        $display("======================================");
        
        // Run tests
        for (test_num = 0; test_num < NUM_TESTS; test_num++) begin
            $display("\n--- Test %0d ---", test_num);
            
            // Generate random histogram
            generate_histogram();
            
            // Compute reference
            compute_reference_model();
            
            // Start DUT
            @(posedge clk);
            start <= 1;
            $display("Starting DUT...");
            @(posedge clk);
            start <= 0;
            
            // Feed histogram and wait for completion in parallel
            fork
                feed_histogram();
                collect_outputs();
            join
            
            if (errors == 0) begin
                $display("Test %0d PASSED", test_num);
            end else begin
                $display("Test %0d FAILED with %0d errors", test_num, errors);
            end
        end
        
        $display("\n======================================");
        $display("All tests completed!");
        $display("======================================");
        
        #100;
        $finish;
    end

    // Timeout watchdog
    initial begin
        #10ms;
        $display("ERROR: Simulation timeout after 10ms!");
        $display("DUT state=%0d, i_idx=%0d, k_idx=%0d, done=%0d", 
                 DUT.state, DUT.i_idx, DUT.k_idx, done);
        $finish;
    end

endmodule
