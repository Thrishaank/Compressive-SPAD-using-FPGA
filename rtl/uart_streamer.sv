// ============================================================================
// uart_streamer.sv
// Streams packed bytes into uart_tx
// ============================================================================

module uart_streamer(
    input  logic clk,
    input  logic rst_n,

    // From bit_packer
    input  logic [7:0] in_byte,
    input  logic       in_valid,

    // UART physical line
    output logic       uart_tx
);

    // UART transmitter signals
    logic tx_start;
    logic tx_busy;
    logic [7:0] tx_data;

    uart_tx #(.BAUD_DIV(434)) UTX (
        .clk(clk),
        .rst_n(rst_n),
        .tx_data(tx_data),
        .tx_start(tx_start),
        .tx_busy(tx_busy),
        .tx(uart_tx)
    );

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx_start <= 0;
            tx_data  <= 0;
        end else begin
            tx_start <= 0;   // default

            if (in_valid && !tx_busy) begin
                tx_data  <= in_byte;
                tx_start <= 1;
            end
        end
    end

endmodule
