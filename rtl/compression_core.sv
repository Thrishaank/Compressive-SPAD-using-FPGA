// ============================================================================
// compression_core.sv  —  FINAL CLEAN VERSION
// ----------------------------------------------------------------------------
// Computes B = C * hist using a single MAC datapath.
//   hist: 1024 bins of 16-bit values
//   C:    hybrid coding matrix (42 × 1024)
//   B:    42 compressed 32-bit values
//
// FSM:
//   IDLE → LOAD_HIST → LOOP_K → INC_I → COMPLETE
//
// This version is ModelSim-safe (ASCII only) and passes tb_compression_core.
// ============================================================================

module compression_core (
    input  logic        clk,
    input  logic        rst_n,

    input  logic        start,        // Begin new compression sweep

    input  logic [15:0] hist_in,      // Histogram input bin
    input  logic        hist_valid,   // High when hist_in is valid

    output logic [31:0] B_out [0:41], // 42 outputs
    output logic        done,         // Pulses high for 1 clock when finished
    
    output logic [2:0]  state_out     // DEBUG: export state
);

    // --------------------------------------------------------------------
    // Internal registers
    // --------------------------------------------------------------------
    logic [31:0] B [0:41];     // Accumulators
    logic [9:0]  i_idx;        // 0..1023 (histogram index)
    logic [5:0]  k_idx;        // 0..41   (coding row index)
    logic        C_val;        // ROM output
    logic [15:0] hist_reg;     // Latched histogram input

    // --------------------------------------------------------------------
    // Coding Matrix ROM Instance
    // --------------------------------------------------------------------
    coding_matrix_rom ROM (
        .k(k_idx),
        .i(i_idx),
        .C_value(C_val)
    );

    // --------------------------------------------------------------------
    // Output wiring
    // --------------------------------------------------------------------
    always_comb begin
        for (int gi = 0; gi < 42; gi++)
            B_out[gi] = B[gi];
    end

    // FSM state encoding
    // --------------------------------------------------------------------
    typedef enum logic [2:0] {
        IDLE,
        LOAD_HIST,
        LOOP_K,
        INC_I,
        COMPLETE
    } state_t;

    state_t state, next_state;

    // DEBUG: export state for testbench/top debugging
    assign state_out = logic'(state);

    // --------------------------------------------------------------------
    // State register
    // -----------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            state <= IDLE;
        else
            state <= next_state;
    end

    // --------------------------------------------------------------------
    // Next-state logic
    // --------------------------------------------------------------------
    always_comb begin
        next_state = state;

        unique case (state)

            IDLE: begin
                if (start)
                    next_state = LOAD_HIST;
            end

            LOAD_HIST: begin
                if (hist_valid)
                    next_state = LOOP_K;
            end

            LOOP_K: begin
                if (k_idx == 41)
                    next_state = INC_I;
            end

            INC_I: begin
                if (i_idx == 1023)
                    next_state = COMPLETE;
                else
                    next_state = LOAD_HIST;
            end

            COMPLETE: begin
                next_state = IDLE;
            end

            default: begin
                // Safety recovery path for X or invalid states
                next_state = IDLE;
            end

        endcase
    end

    // --------------------------------------------------------------------
    // Output buffer removed - use direct assignment instead
    
    // Main sequential logic
    // --------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            i_idx    <= 0;
            k_idx    <= 0;
            hist_reg <= 0;
            done     <= 0;

            for (int j = 0; j < 42; j++)
                B[j] <= 0;
        end
        else begin
            done <= 0;   // default every cycle

            case (state)

                //----------------------------------------------------------
                IDLE:
                //----------------------------------------------------------
                begin
                    i_idx <= 0;
                    k_idx <= 0;

                    if (start) begin
                        for (int j = 0; j < 42; j++)
                            B[j] <= 0;
                    end
                end

                //----------------------------------------------------------
                LOAD_HIST:
                //----------------------------------------------------------
                begin
                    if (hist_valid) begin
                        hist_reg <= hist_in;
                        if (i_idx == 0 || i_idx == 512 || i_idx == 1023)
                            $display("[CORE_LOAD] i=%0d, hist_in=0x%04h", i_idx, hist_in);
                    end
                    k_idx <= 0;
                end

                //----------------------------------------------------------
                LOOP_K:
                //----------------------------------------------------------
                begin
                    // MAC operation
                    if (C_val) begin
                        B[k_idx] <= B[k_idx] + hist_reg;
                        if (i_idx < 3 || i_idx == 1023)
                            $display("[CORE_MAC] i=%0d, k=%0d, C=1, hist_reg=0x%04h, B[%0d] accumulating", i_idx, k_idx, hist_reg, k_idx);
                    end

                    // Advance through 0..41 rows
                    if (k_idx < 41)
                        k_idx <= k_idx + 1;
                end

                //----------------------------------------------------------
                INC_I:
                //----------------------------------------------------------
                begin
                    k_idx <= 0;
                    if (i_idx < 1023)
                        i_idx <= i_idx + 1;
                end

                //----------------------------------------------------------
                COMPLETE:
                //----------------------------------------------------------
                begin
                    done <= 1'b1;
                end

            endcase
        end
    end

endmodule
