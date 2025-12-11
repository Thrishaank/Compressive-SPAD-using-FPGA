module image_rom #(
    parameter ADDR_WIDTH = 16    // supports up to 65536 pixels
)(
    input  logic                 clk,
    input  logic [ADDR_WIDTH-1:0] addr,
    output logic [7:0]           pixel
);

    reg [7:0] mem [0:(1<<ADDR_WIDTH)-1];

    initial begin
        // Load grayscale image (converted to hex)
        $readmemh("image.hex", mem);
    end

    always_ff @(posedge clk)
        pixel <= mem[addr];

endmodule
