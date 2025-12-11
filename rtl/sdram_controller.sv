// ============================================================================
// Minimal SDRAM Read Controller for DE0-Nano
// ----------------------------------------------------------------------------
// Supports:
//   - Sequential READ streaming
//   - Auto-refresh
//   - Initialization sequence
//   - Works at 50 MHz (no PLL required)
//
// SDRAM chip: IS42S16160B (16-bit data bus)
// Board: DE0-Nano
// ============================================================================

module sdram_controller
(
    input  wire        clk,
    input  wire        reset_n,

    input  wire [24:0] addr,
    input  wire        read_req,
    output logic       ready,

    output logic [15:0] data_out,
    output logic        data_valid,

    // SDRAM pins
    output logic [12:0] DRAM_ADDR,
    output logic [1:0]  DRAM_BA,
    output logic        DRAM_CAS_N,
    output logic        DRAM_CKE,
    output logic        DRAM_CS_N,
    inout  wire [15:0]  DRAM_DQ,
    output logic        DRAM_LDQM,
    output logic        DRAM_UDQM,
    output logic        DRAM_RAS_N,
    output logic        DRAM_WE_N,
    output logic        DRAM_CLK
);

    // SDRAM always clocked
    assign DRAM_CLK = clk;

    // Always enable full 16-bit reads
    assign DRAM_LDQM = 1'b0;
    assign DRAM_UDQM = 1'b0;

    // Always enable SDRAM
    assign DRAM_CKE = 1'b1;

    // Command encodings
    localparam CMD_NOP    = 3'b111;
    localparam CMD_ACTIVE = 3'b011;
    localparam CMD_READ   = 3'b101;
    localparam CMD_PRE    = 3'b010;
    localparam CMD_REF    = 3'b001;
    localparam CMD_MRS    = 3'b000;

    // State machine
    typedef enum logic [3:0] {
        INIT_PRECHARGE,
        INIT_AUTOREF1,
        INIT_AUTOREF2,
        INIT_MRS,
        IDLE,
        ACTIVATE,
        READ,
        WAIT_READ,
        REFRESH
    } state_t;

    state_t state, next_state;

    logic [15:0] dq_in;
    logic [9:0]  wait_cnt;
    logic [12:0] row;
    logic [9:0]  col;
    logic        dq_oe;

    // Always input mode (dq_oe always 0)
    assign DRAM_DQ = 16'hzzzz;
    assign dq_in   = DRAM_DQ;

    // Address decode
    assign row = addr[24:12];
    assign col = addr[11:2];
    assign DRAM_BA = addr[1:0];

    // Refresh counter
    logic [12:0] refresh_cnt;

    // =========================================================================
    // State machine sequential logic
    // =========================================================================
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state <= INIT_PRECHARGE;
            refresh_cnt <= 0;
            ready <= 0;
            wait_cnt <= 0;
            data_valid <= 0;
        end else begin
            state <= next_state;

            if (refresh_cnt == 13'd5000)
                refresh_cnt <= 0;
            else
                refresh_cnt <= refresh_cnt + 1;

            // Update ready signal based on state
            if (state == IDLE && refresh_cnt != 13'd5000)
                ready <= 1;
            else
                ready <= 0;

            // Update wait counter in WAIT_READ state
            if (state == WAIT_READ) begin
                wait_cnt <= wait_cnt + 1;
                if (wait_cnt == 10'd3)
                    data_valid <= 1;
            end else begin
                wait_cnt <= 0;
                data_valid <= 0;
            end
        end
    end

    // =========================================================================
    // Next-state logic (clean ASCII only)
    // =========================================================================
    always_comb begin
        next_state = state;

        case (state)

        // Initialization
        INIT_PRECHARGE: next_state = INIT_AUTOREF1;
        INIT_AUTOREF1:  next_state = INIT_AUTOREF2;
        INIT_AUTOREF2:  next_state = INIT_MRS;
        INIT_MRS:       next_state = IDLE;

        // IDLE
        IDLE: begin
            if (refresh_cnt == 13'd5000)
                next_state = REFRESH;
            else if (read_req)
                next_state = ACTIVATE;
        end

        // Activate row
        ACTIVATE: next_state = READ;

        // Issue READ command
        READ: next_state = WAIT_READ;

        // Wait CAS latency
        WAIT_READ: begin
            if (wait_cnt == 10'd3)
                next_state = IDLE;
        end

        // Auto-refresh
        REFRESH: next_state = IDLE;

        endcase
    end


    // =========================================================================
    // Command execution (also ASCII only)
    // =========================================================================
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            DRAM_CS_N  <= 1;
            DRAM_RAS_N <= 1;
            DRAM_CAS_N <= 1;
            DRAM_WE_N  <= 1;
            DRAM_ADDR <= 0;
            data_out <= 0;
        end else begin

            case (state)

            INIT_PRECHARGE: begin
                {DRAM_CS_N, DRAM_RAS_N, DRAM_CAS_N, DRAM_WE_N} <= CMD_PRE;
            end

            INIT_AUTOREF1: begin
                {DRAM_CS_N, DRAM_RAS_N, DRAM_CAS_N, DRAM_WE_N} <= CMD_REF;
            end

            INIT_AUTOREF2: begin
                {DRAM_CS_N, DRAM_RAS_N, DRAM_CAS_N, DRAM_WE_N} <= CMD_REF;
            end

            INIT_MRS: begin
                {DRAM_CS_N, DRAM_RAS_N, DRAM_CAS_N, DRAM_WE_N} <= CMD_MRS;
                DRAM_ADDR <= 13'b0000001100010; // burst=1, CAS=3
            end

            IDLE: begin
                {DRAM_CS_N, DRAM_RAS_N, DRAM_CAS_N, DRAM_WE_N} <= CMD_NOP;
            end

            ACTIVATE: begin
                DRAM_ADDR <= row;
                {DRAM_CS_N, DRAM_RAS_N, DRAM_CAS_N, DRAM_WE_N} <= CMD_ACTIVE;
            end

            READ: begin
                // A10=0, no auto-precharge
                DRAM_ADDR <= {3'b000, col};
                {DRAM_CS_N, DRAM_RAS_N, DRAM_CAS_N, DRAM_WE_N} <= CMD_READ;
            end

            WAIT_READ: begin
                if (wait_cnt == 10'd3) begin
                    data_out <= dq_in;
                end
            end

            REFRESH: begin
                {DRAM_CS_N, DRAM_RAS_N, DRAM_CAS_N, DRAM_WE_N} <= CMD_REF;
            end

            endcase
        end
    end

endmodule
