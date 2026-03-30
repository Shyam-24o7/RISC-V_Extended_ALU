// =============================================================================
// RISC-V Extended ALU - Assignment 3
// =============================================================================
// Supports:
//   • 32-bit Q16.16 signed fixed-point registers
//   • 32-bit complex registers: upper 16 bits = real (Q8.8),
//                               lower 16 bits = imag (Q8.8)
//
// ALU Select Encoding (5-bit: [4:0])
// Bit [4] - mode: 0 = fixed-point ops, 1 = complex ops
//
// Fixed-point ops (sel[4]=0):
//   sel[3:0]  Operation
//   0000      ADD
//   0001      SUB
//   0010      MUL_LO   (lower 32 bits of product)
//   0011      MUL_HI_SS (upper 32 bits, signed × signed)
//   0100      MUL_HI_UU (upper 32 bits, unsigned × unsigned)
//   0101      MUL_HI_SU (upper 32 bits, signed × unsigned)
//   0110      SLL
//   0111      SRL
//   1000      SRA
//   1001      SLT      (signed)
//   1010      SLTU     (unsigned)
//   1011      OR
//   1100      AND
//   1101      XOR
//   1110-1111 reserved
//
// Complex ops (sel[4]=1):
//   sel[3:0]  Operation
//   0000      CADD     (complex add:  re+re, im+im)
//   0001      CSUB     (complex sub:  re-re, im-im)
//   0110      SLL      (whole 32-bit word)
//   0111      SRL
//   1000      SRA
//   1001      SLT      (signed, whole word)
//   1010      SLTU     (unsigned, whole word)
//   1011      OR
//   1100      AND
//   1101      XOR
//   others    reserved (result = 0)
// =============================================================================

`timescale 1ns/1ps

module riscv_alu (
    input  wire [31:0] A,        // Operand A
    input  wire [31:0] B,        // Operand B
    input  wire [ 4:0] alu_sel,  // 5-bit control: [4]=mode, [3:0]=op
    output reg  [31:0] result    // 32-bit result
);

    // -------------------------------------------------------------------------
    // Internal wires
    // -------------------------------------------------------------------------
    wire        mode   = alu_sel[4];      // 0=fixed-pt, 1=complex
    wire [3:0]  op     = alu_sel[3:0];

    // Shift amount - lower 5 bits of B (RISC-V convention)
    wire [4:0]  shamt  = B[4:0];

    // Signed views of A and B
    wire signed [31:0] sA = A;
    wire signed [31:0] sB = B;

    // -------------------------------------------------------------------------
    // Fixed-point multiplications (64-bit intermediates)
    // Q16.16 × Q16.16 ? Q32.32; we expose the two 32-bit halves.
    //   MUL_LO  : bits [31: 0] of raw 64-bit product (lower word)
    //   MUL_HI_SS: bits [63:32] of signed × signed product
    //   MUL_HI_UU: bits [63:32] of unsigned × unsigned product
    //   MUL_HI_SU: bits [63:32] of signed × unsigned product
    // -------------------------------------------------------------------------
    wire signed [63:0] prod_ss = sA * sB;
    wire        [63:0] prod_uu = A  * B;
    // For signed×unsigned: zero-extend B to 33 bits (always positive signed value),
    // so B's unsigned magnitude is preserved without sign-extension artefacts.
    wire signed [32:0] B_zext  = {1'b0, B};
    wire signed [63:0] prod_su = sA * B_zext;              // signed × unsigned

    // -------------------------------------------------------------------------
    // Complex sub-fields (Q8.8 each)
    // -------------------------------------------------------------------------
    wire [15:0] A_re = A[31:16];
    wire [15:0] A_im = A[15: 0];
    wire [15:0] B_re = B[31:16];
    wire [15:0] B_im = B[15: 0];

    // -------------------------------------------------------------------------
    // Combinational ALU
    // -------------------------------------------------------------------------
    always @(*) begin
        result = 32'b0; // default - prevents latches

        if (!mode) begin
            // =================================================================
            // Fixed-point operations
            // =================================================================
            case (op)
                4'b0000: result = A + B;                        // ADD
                4'b0001: result = A - B;                        // SUB
                4'b0010: result = prod_ss[31: 0];               // MUL_LO
                4'b0011: result = prod_ss[63:32];               // MUL_HI_SS
                4'b0100: result = prod_uu[63:32];               // MUL_HI_UU
                4'b0101: result = prod_su[63:32];               // MUL_HI_SU
                4'b0110: result = A << shamt;                   // SLL
                4'b0111: result = A >> shamt;                   // SRL
                4'b1000: result = sA >>> shamt;                 // SRA
                4'b1001: result = {31'b0, sA < sB};             // SLT  signed
                4'b1010: result = {31'b0,  A <  B};             // SLTU unsigned
                4'b1011: result = A | B;                        // OR
                4'b1100: result = A & B;                        // AND
                4'b1101: result = A ^ B;                        // XOR
                default: result = 32'b0;                        // reserved
            endcase

        end else begin
            // =================================================================
            // Complex (imaginary) fixed-point operations
            // =================================================================
            case (op)
                4'b0000: // CADD - operate independently on re and im
                    result = {A_re + B_re, A_im + B_im};

                4'b0001: // CSUB
                    result = {A_re - B_re, A_im - B_im};

                // Shift / logic ops treat the full 32-bit word as a unit
                4'b0110: result = A << shamt;                   // SLL
                4'b0111: result = A >> shamt;                   // SRL
                4'b1000: result = sA >>> shamt;                 // SRA
                4'b1001: result = {31'b0, sA < sB};             // SLT
                4'b1010: result = {31'b0,  A <  B};             // SLTU
                4'b1011: result = A | B;                        // OR
                4'b1100: result = A & B;                        // AND
                4'b1101: result = A ^ B;                        // XOR
                default: result = 32'b0;                        // reserved
            endcase
        end
    end

endmodule