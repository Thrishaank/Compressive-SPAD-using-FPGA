`timescale 1ns/1ps

module tb_top;

    // ============================================================
    // CLOCK / RESET
    // ============================================================
    reg CLOCK_50;
    reg [3:0] KEY;

    initial CLOCK_50 = 0;
    always #10 CLOCK_50 = ~CLOCK_50;  // 50 MHz

    initial begin
        KEY[0] = 0;   // reset low
        #200;
        KEY[0] = 1;   // release reset
    end

    // ============================================================
    // DUT WIRES
    // ============================================================
    wire UART_TX;

    wire [12:0] DRAM_ADDR;
    wire [1:0]  DRAM_BA;
    wire        DRAM_CAS_N, DRAM_CKE, DRAM_CS_N;
    wire [15:0] DRAM_DQ;
    wire        DRAM_LDQM, DRAM_UDQM, DRAM_RAS_N, DRAM_WE_N;
    wire        DRAM_CLK;

    // ============================================================
    // INSTANTIATE DUT
    // ============================================================
    top DUT (
        .CLOCK_50(CLOCK_50),
        .KEY(KEY),
        .UART_TX(UART_TX),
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

    // ============================================================
    // SDRAM MEMORY MODEL (1024 x 16-bit)
    // ============================================================
    reg [15:0] sdram_mem [0:1023];
    reg [15:0] drive_data;
    reg        drive_en;

    assign DRAM_DQ = drive_en ? drive_data : 16'hzzzz;

    // ============================================================
    // HISTOGRAM STORAGE
    // ============================================================
    integer ii;
    reg [15:0] hist [0:1023];

    initial begin
        // Load histogram from file for deterministic verification
        $readmemh("test_histogram.mem", hist);
        
        // Copy to SDRAM memory
        for (ii = 0; ii < 1024; ii = ii + 1) begin
            sdram_mem[ii] = hist[ii];
        end
    end

    // SDRAM simple read emulation
    always @(*) begin
        drive_en = 0;
        drive_data = 16'h0000;

        // Drive data during WAIT_READ state (state 7) or READ state (state 6)
        if ((DUT.SDRAM.state == 4'h6) || (DUT.SDRAM.state == 4'h7)) begin
            drive_en   = 1;
            drive_data = sdram_mem[DUT.SDRAM.addr[9:0]];
        end
    end

    // ============================================================
    // REFERENCE MODEL (C MATRIX + B = C * hist)
    // ============================================================
    integer N, K;
    integer k, i, g, bitpos;

    initial begin
        N = 1024;
        K = 42;
    end

    reg [7:0]  Cmat [0:41][0:1023];
    reg [31:0] B_ref[0:41];

    // -------------------------------
    // BUILD MATRIX
    // -------------------------------
    task build_matrix;
        integer kk, ii, gg;
    begin
        // Coarse
        for (kk = 0; kk < 32; kk = kk + 1)
            for (ii = 0; ii < 1024; ii = ii + 1)
                Cmat[kk][ii] =
                    ((ii >= kk*32) && (ii < (kk+1)*32)) ? 8'd1 : 8'd0;

        // Gray-code (32..41)
        for (kk = 32; kk < 42; kk = kk + 1) begin
            bitpos = kk - 32;
            for (ii = 0; ii < 1024; ii = ii + 1) begin
                gg = ii ^ (ii >> 1);
                Cmat[kk][ii] = ((gg >> bitpos) & 1) ? 8'd1 : 8'd0;
            end
        end
    end
    endtask

    // -------------------------------
    // COMPUTE B_ref = C * hist
    // -------------------------------
    task compute_reference;
        integer kk, ii;
    begin
        for (kk = 0; kk < 42; kk = kk + 1)
            B_ref[kk] = 32'd0;

        for (kk = 0; kk < 42; kk = kk + 1)
            for (ii = 0; ii < 1024; ii = ii + 1)
                if (Cmat[kk][ii] != 0)
                    B_ref[kk] = B_ref[kk] + hist[ii];
    end
    endtask

    // ============================================================
    // UART RECEIVER (Verilog-2001 compatible)
    // ============================================================
    integer BIT_TIME;
    initial BIT_TIME = 8681;     // 115200 baud @ 50MHz

    reg [7:0] rx_bytes [0:167];
    integer rx_count;

    // UART RX task — Robust edge-triggered sampling
    task uart_rx;
        reg [7:0] newbyte;
        integer b;
        time start_time;
        time fall_edge_time;
        integer byte_num;
    begin
        byte_num = rx_count;
        
        // Wait for START BIT (falling edge with timeout safety)
        fall_edge_time = $time;
        
        fork
            @(negedge UART_TX) fall_edge_time = $time;
            #(300_000_000) $display("[TB_RX_ERROR] Timeout at byte %0d - no start bit detected", rx_count);
        join_any
        disable fork;

        start_time = fall_edge_time;
        if (byte_num < 3) begin
            $display("[TB_RX] START bit (negedge) at byte %0d, t=%0t", 
                     byte_num, start_time);
        end

        // The UART START bit has just begun (tx went LOW)
        // Wait 1.5 bit periods to sample the middle of the first data bit
        #13020;

        newbyte = 8'h00;

        for (b = 0; b < 8; b = b + 1) begin
            newbyte[b] = UART_TX;
            if (b < 2 && byte_num < 5) begin
                $display("[TB_RX] Byte %0d, bit %0d = %b at t=%0t (sample delta from START=%0t)", 
                         byte_num, b, UART_TX, $time, $time - start_time);
            end
            #8680;  // Advance by one bit period to next bit center
        end

        // No need to wait for stop bit

        rx_bytes[rx_count] = newbyte;
        if (byte_num < 5) begin
            $display("[TB_RX] Byte %0d -> %02x", byte_num, newbyte);
        end
        rx_count = rx_count + 1;
    end
    endtask

    // ============================================================
    // MAIN TB PROCEDURE
    // ============================================================
    integer idx, jj;
    integer kk, mismatch_count;
    reg [7:0] expected_byte;
    integer rx_offset;

    initial begin
        $display("[TB] Building matrix...");
        build_matrix();

        $display("[TB] Computing golden reference...");
        compute_reference();

        rx_count = 0;

        // Allow DUT to compress and send
        $display("[TB] Waiting for DUT to compress and serialize...");
        
        #850000;  // Wait 850 microseconds for compression to complete (serializer starts at ~901 µs, we listen before first transmission)
        $display("[TB] Starting UART reception at t=%0d ns", $time);
        $display("[TB] UART_TX state at start: %b (1=idle, 0=start bit)", UART_TX);
        $display("[TB] comp_done=%b, ser_done=%b", DUT.comp_done, DUT.ser_done);

        // UART capture with timeout
        fork
            begin
                while (rx_count < 168) begin
                    uart_rx();
                end
                $display("[TB] Received all 168 bytes at t=%0t", $time);
            end

            begin
                #30_000_000;  // 30ms timeout for UART (168 bytes @ 115200 baud ≈ 14.6ms + margin)
                $display("[TB] UART TIMEOUT at t=%0t, received %0d bytes (expected 168)", $time, rx_count);
                $display("[TB] Final UART_TX state: %b", UART_TX);
            end
        join_any
        
        disable fork;  // Kill any remaining tasks

        // Compare results
        $display("\n========== TEST RESULTS ==========");
        $display("Received %0d / 168 bytes", rx_count);
        
        if (rx_count < 168) begin
            $display("\n[WARNING] Expected 168 bytes, but only received %0d", rx_count);
        end

        $display("\n========== COMPARISON ==========");
        $display("\n[DEBUG] Received B values (reconstructed from rx_bytes):");
        for (k = 0; k < 5; k = k + 1) begin
            idx = k * 4;
            $display("  B_rx[%0d] = 0x%02x%02x%02x%02x", k, 
                     rx_bytes[idx+3], rx_bytes[idx+2], rx_bytes[idx+1], rx_bytes[idx+0]);
        end
        
        $display("\n[DEBUG] Expected B_ref values:");
        for (k = 0; k < 5; k = k + 1) begin
            $display("  B_ref[%0d] = 0x%08h", k, B_ref[k]);
        end
        
        $display("\n[DEBUG] Histogram (first 10 values):");
        for (ii = 0; ii < 10; ii = ii + 1) begin
            $display("  hist[%0d] = %0d", ii, hist[ii]);
        end
        
        // Check if DUT's B values are accessible
        $display("\n[DEBUG] DUT B values from compression_core:");
        for (k = 0; k < 5; k = k + 1) begin
            $display("  DUT.CORE.B[%0d] = %0d (0x%08h)", k, DUT.CORE.B[k], DUT.CORE.B[k]);
        end

        $display("\n[DEBUG] DUT B_latched values from serializer:");
        for (k = 0; k < 5; k = k + 1) begin
            $display("  DUT.SERIALIZER.B_latched[%0d] = 0x%08h", k, DUT.SERIALIZER.B_latched[k]);
        end
        
        $display("\n[DEBUG] Comparing DUT B_latched vs testbench B_ref:");
        for (k = 0; k < 5; k = k + 1) begin
            if (DUT.SERIALIZER.B_latched[k] === B_ref[k]) begin
                $display("  [MATCH] B[%0d]: DUT=0x%08h, REF=0x%08h", k, DUT.SERIALIZER.B_latched[k], B_ref[k]);
            end else begin
                $display("  [DIFF]  B[%0d]: DUT=0x%08h, REF=0x%08h", k, DUT.SERIALIZER.B_latched[k], B_ref[k]);
            end
        end
        
        // Now check first 20 bytes directly
        $display("\n[DEBUG] First 20 received bytes vs. expected:");
        for (k = 0; k < 20; k = k + 1) begin
            // Expected bytes come from B[0..4] in little-endian order
            jj = k / 4;  // Which B value
            idx = k % 4; // Which byte within B
            expected_byte = (B_ref[jj] >> (idx * 8)) & 8'hFF;
            $display("  Byte %0d: expected 0x%02x (from B[%0d] byte %0d), got 0x%02x %s", 
                     k, expected_byte, jj, idx, rx_bytes[k],
                     (rx_bytes[k] === expected_byte) ? "✓" : "✗");
        end
        
        idx = 0;
        mismatch_count = 0;
        for (kk = 0; kk < 42; kk = kk + 1) begin
            if (rx_bytes[idx+0] !== ((B_ref[kk] >> 0) & 8'hFF)) begin
                $display("[ERROR] kk=%0d byte 0: expected %02x, got %02x", kk, (B_ref[kk] >> 0) & 8'hFF, rx_bytes[idx+0]);
                mismatch_count = mismatch_count + 1;
            end
            if (rx_bytes[idx+1] !== ((B_ref[kk] >> 8) & 8'hFF)) begin
                $display("[ERROR] kk=%0d byte 1: expected %02x, got %02x", kk, (B_ref[kk] >> 8) & 8'hFF, rx_bytes[idx+1]);
                mismatch_count = mismatch_count + 1;
            end
            if (rx_bytes[idx+2] !== ((B_ref[kk] >> 16) & 8'hFF)) begin
                $display("[ERROR] kk=%0d byte 2: expected %02x, got %02x", kk, (B_ref[kk] >> 16) & 8'hFF, rx_bytes[idx+2]);
                mismatch_count = mismatch_count + 1;
            end
            if (rx_bytes[idx+3] !== ((B_ref[kk] >> 24) & 8'hFF)) begin
                $display("[ERROR] kk=%0d byte 3: expected %02x, got %02x", kk, (B_ref[kk] >> 24) & 8'hFF, rx_bytes[idx+3]);
                mismatch_count = mismatch_count + 1;
            end
            idx = idx + 4;
        end
        
        if (mismatch_count == 0) begin
            $display("\n===============================");
            $display("   FULL TOP-LEVEL PASSED ✔");
            $display("===============================\n");
        end else begin
            $display("\n[TEST FAILED] %0d byte mismatches", mismatch_count);
        end

        $finish;
    end

endmodule
