// ============================================================================
// UART Transmitter (8N1)
// 50 MHz clock → BAUD_DIV = 434 for 115200 baud
// ----------------------------------------------------------------------------
// Ports match EXACTLY what top.sv expects.
// ============================================================================

module uart_tx #(
    parameter BAUD_DIV = 434
)(
    input  logic       clk,
    input  logic       rst_n,

    input  logic [7:0] tx_data,   // renamed to match top.sv!!!
    input  logic       tx_start,
    output logic       tx_busy,

    output logic       tx
);

    // Baud rate counter
    logic [15:0] baud_cnt;
    logic        baud_tick;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            baud_cnt <= 0;
            baud_tick <= 0;
        end else begin
            if (baud_cnt == BAUD_DIV - 1) begin
                baud_cnt <= 0;
                baud_tick <= 1;
            end else begin
                baud_cnt <= baud_cnt + 1;
                baud_tick <= 0;
            end
        end
    end

    // FSM states
    typedef enum logic [1:0] {
        IDLE,
        START_BIT,
        DATA_BITS,
        STOP_BIT
    } state_t;

    state_t state, next_state;

    logic [7:0] shift_reg;
    logic [2:0] bit_idx;

    // UART busy signal
    assign tx_busy = (state != IDLE);

    // State register
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            state <= IDLE;
        else
            state <= next_state;
    end

    // Next-state logic
    always_comb begin
        next_state = state;

        case (state)

        IDLE: begin
            if (tx_start) begin
                next_state = START_BIT;
                $display("[UART_TX_FSM] IDLE->START_BIT, tx_start=%b, tx_data=0x%02h, t=%0t", tx_start, tx_data, $time);
            end
        end

        START_BIT: begin
            if (baud_tick) begin
                next_state = DATA_BITS;
                $display("[UART_TX_FSM] START_BIT->DATA_BITS, baud_tick at t=%0t", $time);
            end
        end

        DATA_BITS: begin
            if (baud_tick && bit_idx == 3'd7) begin
                next_state = STOP_BIT;
                $display("[UART_TX_FSM] DATA_BITS->STOP_BIT, bit_idx=%0d at t=%0t", bit_idx, $time);
            end
        end

        STOP_BIT: begin
            if (baud_tick) begin
                next_state = IDLE;
                $display("[UART_TX_FSM] STOP_BIT->IDLE, baud_tick at t=%0t", $time);
            end
        end

        endcase
    end

    // Output logic (single driver of tx)
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx <= 1'b1;
            bit_idx <= 0;
            shift_reg <= 0;
        end else begin
            case (state)

            IDLE: begin
                tx <= 1'b1;   // Idle line = HIGH
                if (tx_start) begin
                    shift_reg <= tx_data;
                    bit_idx <= 0;
                end
            end

            START_BIT: begin
                if (baud_tick) begin
                    tx <= 1'b0;
                    $display("[UART_TX_START] t=%0t, START bit set LOW", $time);
                end
            end

            DATA_BITS: begin
                if (baud_tick) begin
                    tx <= shift_reg[bit_idx];
                    if (bit_idx == 0) begin
                        $display("[UART_TX_DATA] t=%0t, bit 0=%b", $time, shift_reg[0]);
                    end
                    bit_idx <= bit_idx + 1;
                end
            end

            STOP_BIT: begin
                if (baud_tick) begin
                    tx <= 1'b1;
                    $display("[UART_TX_STOP] t=%0t, STOP bit set HIGH", $time);
                end
            end

            endcase
        end
    end

endmodule
