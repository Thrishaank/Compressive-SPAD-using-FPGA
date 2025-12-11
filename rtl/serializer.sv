// ============================================================================
// serializer.sv  (FINAL VERSION — CLEAN PRODUCTION CODE)
// ----------------------------------------------------------------------------
// Converts an RLE block (8-bit value + 16-bit count) into a 1-bit-per-clock
// serial stream. Output is MSB-first.
//
// INPUT:
//   rle_ready  - 1-cycle pulse indicating a new RLE block is available
//   rle_value  - 8-bit pixel value
//   rle_count  - 16-bit run-length count
//
// OUTPUT:
//   serial_bit   - 1-bit serialized output (fed to LEDR0 in top.sv)
//   serial_valid - 1 while serial_bit is valid (helps SignalTap)
//
// The module immediately starts serializing whenever a new RLE block arrives,
// and returns to IDLE after 24 bits are emitted.
//
// Total bits per RLE block = 8 (value) + 16 (count) = 24 bits
// ============================================================================

module serializer(
    input  logic       clk,
    input  logic       rst_n,

    input  logic       rle_ready,
    input  logic [7:0] rle_value,
    input  logic [15:0] rle_count,

    output logic       serial_bit,
    output logic       serial_valid
);

    // ------------------------------------------------------------
    // FSM States
    // ------------------------------------------------------------
    typedef enum logic [1:0] {
        IDLE,
        SEND_VALUE,
        SEND_COUNT
    } state_t;

    state_t state;

    // ------------------------------------------------------------
    // Internal shift registers
    // ------------------------------------------------------------
    logic [7:0]  val_shift;
    logic [15:0] cnt_shift;

    // Counts bits emitted in current section
    logic [4:0]  bit_cnt;     // enough for up to 31 bits

    // ------------------------------------------------------------
    // Main FSM
    // ------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= IDLE;
            serial_bit   <= 0;
            serial_valid <= 0;

            val_shift    <= 0;
            cnt_shift    <= 0;
            bit_cnt      <= 0;
        end else begin
            serial_valid <= 0;    // default: no valid bit unless in SEND_* states

            case (state)

            // ----------------------------------------------------
            // IDLE — Wait for next RLE block
            // ----------------------------------------------------
            IDLE: begin
                if (rle_ready) begin
                    val_shift <= rle_value;
                    cnt_shift <= rle_count;
                    bit_cnt   <= 0;
                    state     <= SEND_VALUE;
                end
            end

            // ----------------------------------------------------
            // SEND VALUE BYTES (8 bits)
            // ----------------------------------------------------
            SEND_VALUE: begin
                serial_bit   <= val_shift[7];  // MSB first
                serial_valid <= 1;

                val_shift <= val_shift << 1;
                bit_cnt   <= bit_cnt + 1;

                if (bit_cnt == 7) begin
                    bit_cnt <= 0;
                    state   <= SEND_COUNT;
                end
            end

            // ----------------------------------------------------
            // SEND COUNT BYTES (16 bits)
            // ----------------------------------------------------
            SEND_COUNT: begin
                serial_bit   <= cnt_shift[15];
                serial_valid <= 1;

                cnt_shift <= cnt_shift << 1;
                bit_cnt   <= bit_cnt + 1;

                if (bit_cnt == 15) begin
                    bit_cnt <= 0;
                    state   <= IDLE;
                end
            end

            endcase
        end
    end

endmodule
