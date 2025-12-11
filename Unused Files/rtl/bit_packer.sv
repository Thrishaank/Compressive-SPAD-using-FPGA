// ============================================================================
// bit_packer.sv
// Packs 1-bit serial RLE output into 8-bit bytes for UART
// ============================================================================

module bit_packer(
    input  logic clk,
    input  logic rst_n,

    input  logic serial_bit,
    input  logic serial_valid,

    output logic [7:0] out_byte,
    output logic       out_valid     // 1-cycle pulse
);

    logic [7:0] shift;
    logic [2:0] count;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            shift <= 0;
            count <= 0;
            out_valid <= 0;
        end else begin
            out_valid <= 0;

            if (serial_valid) begin
                shift <= {shift[6:0], serial_bit};
                count <= count + 1;

                if (count == 3'd7) begin
                    out_valid <= 1;
                    out_byte  <= {shift[6:0], serial_bit};
                end
            end
        end
    end

endmodule
