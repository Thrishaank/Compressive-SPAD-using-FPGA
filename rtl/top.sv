// ============================================================================
// top.sv — Full FPGA Compression Engine for DE0-Nano (FTDI UART OUTPUT VERSION)
// ----------------------------------------------------------------------------
// Pipeline:
//    SDRAM → histogram_fetch → compression_core → compressed_serializer → UART TX
//
// Features:
//  - Reads 1024-bin histogram from SDRAM
//  - Computes 42-bin compressed output B[i]
//  - Serializes into 168 bytes per frame
//  - Streams via FTDI USB-UART (COM port) to Python script
//
// Thrishaank's DE0-Nano SPAD Compression FPGA
// ============================================================================

module top (
    // --------- CLOCK / RESET ----------
    input  wire        CLOCK_50,
    input  wire [3:0]  KEY,         // KEY[0] = reset_n

    // --------- FTDI UART OUTPUT ---------
    output wire        UART_TX,

    // --------- SDRAM INTERFACE ---------
    output wire [12:0] DRAM_ADDR,
    output wire [1:0]  DRAM_BA,
    output wire        DRAM_CAS_N,
    output wire        DRAM_CKE,
    output wire        DRAM_CS_N,
    inout  wire [15:0] DRAM_DQ,
    output wire        DRAM_LDQM,
    output wire        DRAM_UDQM,
    output wire        DRAM_RAS_N,
    output wire        DRAM_WE_N,
    output wire        DRAM_CLK
);

    // =====================================================
    // Clock / Reset
    // =====================================================
    wire clk   = CLOCK_50;
    wire rst_n = KEY[0];   // active-high reset

    // =====================================================
    // Compression Core State Constants
    // =====================================================
    localparam CORE_IDLE      = 3'b000;
    localparam CORE_LOAD_HIST = 3'b001;
    localparam CORE_LOOP_K    = 3'b010;
    localparam CORE_INC_I     = 3'b011;
    localparam CORE_COMPLETE  = 3'b100;

    // =====================================================
    // SDRAM → histogram fetch interface
    // =====================================================
    logic [24:0] sdram_addr;
    wire         sdram_read_req;
    wire [15:0]  sdram_data_out;
    wire         sdram_data_valid;
    wire         sdram_ready;

    // SDRAM controller instance
    sdram_controller SDRAM (
        .clk(clk),
        .reset_n(rst_n),

        .addr(sdram_addr),
        .read_req(sdram_read_req),
        .ready(sdram_ready),

        .data_out(sdram_data_out),
        .data_valid(sdram_data_valid),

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

    // =====================================================
    // Histogram Fetcher
    // =====================================================
    logic [10:0] hist_count;
    logic        hist_need;
    logic        hist_valid;
    logic        hist_fetching;
    logic        hist_data_ready;
    logic [15:0] hist_buffer;
    logic [2:0]  core_state_out;

    logic comp_start;
    logic comp_done;

    assign sdram_read_req = hist_need;
    assign sdram_addr = 25'(hist_count);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hist_count      <= 0;
            hist_need       <= 0;
            hist_valid      <= 0;
            hist_fetching   <= 0;
            hist_data_ready <= 0;
            hist_buffer     <= 0;
        end else begin
            hist_need  <= 0;
            hist_valid <= 0;

            if (comp_start) begin
                hist_count      <= 0;
                hist_fetching   <= 1;
                hist_data_ready <= 0;
            end

            if (hist_fetching && hist_count < 1024 && !hist_data_ready)
                hist_need <= 1;

            if (sdram_data_valid && hist_fetching) begin
                hist_buffer     <= sdram_data_out;
                hist_data_ready <= 1;
            end

            if (hist_data_ready && (core_state_out == CORE_LOAD_HIST)) begin
                hist_valid      <= 1;
                hist_data_ready <= 0;
                hist_count      <= hist_count + 1;
            end

            if (hist_count == 1024)
                hist_fetching <= 0;
        end
    end

    // =====================================================
    // Compression Core
    // =====================================================
    logic [31:0] B[0:41];

    compression_core CORE (
        .clk(clk),
        .rst_n(rst_n),
        .start(comp_start),

        .hist_in(hist_buffer),
        .hist_valid(hist_valid),

        .B_out(B),
        .done(comp_done),
        .state_out(core_state_out)
    );

    // =====================================================
    // Serializer → UART
    // =====================================================
    wire        ser_done;
    wire [7:0]  ser_byte;
    wire        ser_valid;
    wire        uart_ready;
    wire        ser_start;

    compressed_serializer SERIALIZER (
        .clk(clk),
        .rst_n(rst_n),

        .start(ser_start),
        .B_in(B),

        .uart_ready(uart_ready),
        .uart_byte(ser_byte),
        .uart_valid(ser_valid),

        .done(ser_done)
    );

    // =====================================================
    // UART TX (FTDI chip → COM port)
    // =====================================================
    logic uart_busy;
    assign uart_ready = ~uart_busy;

    uart_tx #(.BAUD_DIV(434)) UART (
        .clk(clk),
        .rst_n(rst_n),

        .tx_data(ser_byte),
        .tx_start(ser_valid),
        .tx_busy(uart_busy),

        .tx(UART_TX)
    );

    // =====================================================
    // System FSM
    // =====================================================
    typedef enum logic [2:0] {
        SYS_IDLE,
        SYS_COMPRESS,
        SYS_BUFFER,
        SYS_SEND,
        SYS_WAIT
    } sys_state_t;

    sys_state_t sys_state, next_sys_state, prev_state;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            sys_state <= SYS_IDLE;
        else
            sys_state <= next_sys_state;
    end

    always_comb begin
        next_sys_state = sys_state;

        case (sys_state)
        SYS_IDLE:
            next_sys_state = SYS_COMPRESS;

        SYS_COMPRESS:
            if (comp_done)
                next_sys_state = SYS_BUFFER;

        SYS_BUFFER:
            next_sys_state = SYS_SEND;

        SYS_SEND:
            if (ser_done)
                next_sys_state = SYS_WAIT;

        SYS_WAIT:
            next_sys_state = SYS_COMPRESS;
        endcase
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            prev_state <= SYS_IDLE;
        else
            prev_state <= sys_state;
    end

    assign comp_start = (prev_state != SYS_COMPRESS) && (sys_state == SYS_COMPRESS);
    assign ser_start  = (prev_state != SYS_SEND)     && (sys_state == SYS_SEND);

endmodule
