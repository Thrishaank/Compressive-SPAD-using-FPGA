module jtag_uart_writer (
    input  logic        clk,
    input  logic        rst_n,

    output logic        chipselect,
    output logic        write_n,
    output logic        read_n,
    output logic [0:0]  address,
    output logic [31:0] writedata,
    input  logic [31:0] readdata,
    input  logic        waitrequest,

    input  logic        start_send,
    input  logic [31:0] B [0:41],
    output logic        done
);

    typedef enum logic [1:0] {
        IDLE,
        SEND_BYTE,
        NEXT_BYTE,
        COMPLETE
    } state_t;

    state_t state;

    integer word_i;
    integer byte_i;

    logic [7:0] current_byte;

    always_comb begin
        case (byte_i)
            0: current_byte = B[word_i][7:0];
            1: current_byte = B[word_i][15:8];
            2: current_byte = B[word_i][23:16];
            3: current_byte = B[word_i][31:24];
        endcase
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            word_i <= 0;
            byte_i <= 0;
            chipselect <= 0;
            write_n <= 1;
            read_n <= 1;
            address <= 0;
            writedata <= 0;
            done <= 0;
        end else begin
            done <= 0;

            case (state)
                IDLE: begin
                    chipselect <= 0;
                    write_n <= 1;
                    if (start_send) begin
                        word_i <= 0;
                        byte_i <= 0;
                        state <= SEND_BYTE;
                    end
                end

                SEND_BYTE: begin
                    if (!waitrequest) begin
                        chipselect <= 1;
                        write_n <= 0;
                        address <= 0;
                        writedata <= current_byte;
                        state <= NEXT_BYTE;
                    end
                end

                NEXT_BYTE: begin
                    write_n <= 1;
                    chipselect <= 0;

                    if (byte_i == 3) begin
                        byte_i <= 0;
                        if (word_i == 41) begin
                            state <= COMPLETE;
                        end else begin
                            word_i <= word_i + 1;
                            state <= SEND_BYTE;
                        end
                    end else begin
                        byte_i <= byte_i + 1;
                        state <= SEND_BYTE;
                    end
                end

                COMPLETE: begin
                    done <= 1;
                    state <= IDLE;
                end
            endcase
        end
    end
endmodule
