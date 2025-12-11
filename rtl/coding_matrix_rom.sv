// ============================================================================
// coding_matrix_rom.sv
// ----------------------------------------------------------------------------
// Hybrid coding matrix for compressive histogramming:
//   - 32 coarse rows  (each covering 32 bins of the 1024-bin histogram)
//   - 10 Gray-code rows (binary Gray(i) bit patterns)
// Total rows K = 42, columns N = 1024
//
// C(k,i) outputs 1 or 0.
//
// k = 0..31  -> coarse blocks
// k = 32..41 -> Gray code bits 0..9
//
// Inputs:
//   k : row index    (0..41)
//   i : column index (0..1023)
//
// Output:
//   C_value : 1 if coefficient is active, else 0
//
// All coefficients are binary. This ROM is used by the compression core.
//
// Thrishaank's DE0-Nano compression engine
// ============================================================================

module coding_matrix_rom (
    input  logic [5:0] k,       // row index: 0..41
    input  logic [9:0] i,       // column index: 0..1023
    output logic       C_value
);

    // Default: 0
    always_comb begin
        C_value = 1'b0;

        // ------------------------------------------------------------
        // (1) COARSE BLOCKS: k = 0..31
        // ------------------------------------------------------------
        // bin range for each row:
        //   row 0:  0   to  31
        //   row 1: 32   to  63
        //   ...
        //   row 31: 992 to 1023
        //
        if (k < 32) begin
            automatic int start_bin = k * 32;
            automatic int end_bin   = start_bin + 31;

            if ((i >= start_bin) && (i <= end_bin))
                C_value = 1'b1;
        end

        // ------------------------------------------------------------
        // (2) GRAY CODE BLOCKS: k = 32..41  (Gray bits 0..9)
        // ------------------------------------------------------------
        else begin
            automatic int gray_bit = k - 32;   // which bit of Gray code
            automatic int g        = i ^ (i >> 1); // Gray(i)

            C_value = ( (g >> gray_bit) & 1 );
        end
    end

endmodule
