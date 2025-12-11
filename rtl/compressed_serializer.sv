// ============================================================================
// compressed_serializer.sv
// ----------------------------------------------------------------------------
// Serializes 42 x 32-bit compressed values (B[0..41]) into a byte stream
// to feed into a UART transmitter.
//
// Output format: Little-endian (LSB first)
//   For each k from 0 to 41:
//       send B[k][7:0]
//       send B[k][15:8]
//       send B[k][23:16]
//       send B[k][31:24]
//
// Total bytes: 42 * 4 = 168 bytes per frame.
//
// Handshake:
//   - start: begin sending new frame
//   - uart_ready: UART accepts a new byte
//   - uart_byte:   byte to send
//   - uart_valid:  signal to UART that byte is valid
//
// Thrishaank's DE0-Nano compression pipeline
// ============================================================================

module compressed_serializer (
    input  logic        clk,
    input  logic        rst_n,

    input  logic        start,          // pulse to begin frame serialization

    input  logic [31:0] B_in [0:41],    // 42 compressed outputs

    // UART interface
    input  logic        uart_ready,     // UART can take one byte
    output logic [7:0]  uart_byte,
    output logic        uart_valid,

    output logic        done            // pulses when entire frame sent
);

    // ------------------------------------------------------------
    // Counters
    // ------------------------------------------------------------
    logic [5:0]  k_idx;        // 0..41
    logic [1:0]  byte_idx;     // 0..3
    logic        busy;

    // ------------------------------------------------------------
    // Simple ready/valid sender
    // - On `start` pulse: begin frame (k_idx=0, byte_idx=0)
    // - Assert `uart_valid` while frame in progress
    // - When `uart_valid && uart_ready` sampled on rising edge, advance to next byte
    // - When last byte accepted, pulse `done` and stop
    // ------------------------------------------------------------

    logic sending;
    logic [31:0] current_word;
    logic [31:0] B_latched [0:41];  // Latched copy of input data
    logic [7:0] tick_count;   // for debug message throttling

    // Combinationally present current byte from latched data
    always_comb begin
        current_word = B_latched[k_idx];
        case (byte_idx)
            2'd0: uart_byte = current_word[7:0];
            2'd1: uart_byte = current_word[15:8];
            2'd2: uart_byte = current_word[23:16];
            2'd3: uart_byte = current_word[31:24];
            default: uart_byte = current_word[7:0];
        endcase
    end

    // Synchronous send control
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sending    <= 1'b0;
            uart_valid <= 1'b0;
            done       <= 1'b0;
            k_idx      <= 0;
            byte_idx   <= 0;
            tick_count <= 0;
        end else begin
            done <= 1'b0; // default
            
            // Debug start input
            if (start)
                $display("[SER] t=%0t, start pulse detected! sending=%b", $time, sending);

            // Start new frame
            if (start && !sending) begin
                sending    <= 1'b1;
                k_idx      <= 0;
                byte_idx   <= 0;
                uart_valid <= 1'b1; // pulse valid for first byte
                // Latch input data
                for (int i = 0; i < 42; i++)
                    B_latched[i] <= B_in[i];
                $display("[SER_START_FRAME] t=%0t, starting frame, B[0]=0x%08h (bytes: %02x %02x %02x %02x)", 
                         $time, B_in[0], B_in[0][7:0], B_in[0][15:8], B_in[0][23:16], B_in[0][31:24]);
            end else if (sending) begin
                // Check if we were pulsing uart_valid
                if (uart_valid) begin
                    // We just pulsed it last cycle. Clear it for this cycle.
                    uart_valid <= 1'b0;
                end else if (uart_ready) begin
                    // uart_valid is already 0, and UART is ready. Pulse it.
                    uart_valid <= 1'b1;
                    $display("[SER] t=%0t, k=%0d, byte=%0d, data=%h, sending", $time, k_idx, byte_idx, uart_byte);
                    
                    // Check if this is the last byte
                    if (k_idx == 41 && byte_idx == 3) begin
                        sending <= 1'b0;
                        done    <= 1'b1;
                        $display("[SER_COMPLETE] t=%0t, frame done", $time);
                    end else begin
                        // Prepare next byte for next cycle
                        if (byte_idx < 3)
                            byte_idx <= byte_idx + 1;
                        else begin
                            byte_idx <= 0;
                            k_idx <= k_idx + 1;
                        end
                    end
                end else begin
                    // waiting for uart_ready
                    tick_count <= tick_count + 1;
                    if (tick_count == 0)
                        $display("[SER_WAIT] t=%0t, k=%0d, byte=%0d, uart_ready=%b - waiting", $time, k_idx, byte_idx, uart_ready);
                end
            end else begin
                // idle
                uart_valid <= 1'b0;
            end
        end
    end

endmodule
