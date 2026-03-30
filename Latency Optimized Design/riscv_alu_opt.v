// =============================================================================
// RISC-V Extended ALU — Optimised Version
// =============================================================================
// Identical interface and encoding to riscv_alu.v (baseline), but replaces:
//   • ADD/SUB  → 32-bit Carry Lookahead Adder  (cla_adder_32)
//   • MUL_LO / MUL_HI_SS → Booth Multiplier    (booth_mul_32)
//   • MUL_HI_UU           → Wallace Tree        (wallace_mul_32)
//   • MUL_HI_SU           → Booth (sign-extended B) + Wallace hybrid
//   • Complex ADD/SUB     → CLA on each 16-bit half
//
// All other operations (shift, logic, compare) are unchanged — they are
// already single-level gate logic and cannot be improved further.
//
// ALU Select Encoding — identical to baseline riscv_alu.v:
//   sel[4]=0 (fixed-point), sel[4]=1 (complex)
//   sel[3:0]: 0000=ADD/CADD, 0001=SUB/CSUB, 0010=MUL_LO,
//             0011=MUL_HI_SS, 0100=MUL_HI_UU, 0101=MUL_HI_SU,
//             0110=SLL, 0111=SRL, 1000=SRA,
//             1001=SLT, 1010=SLTU, 1011=OR, 1100=AND, 1101=XOR
// =============================================================================

`timescale 1ns/1ps

module riscv_alu_opt (
    input  wire [31:0] A,
    input  wire [31:0] B,
    input  wire [ 4:0] alu_sel,
    output reg  [31:0] result
);

    wire        mode  = alu_sel[4];
    wire [3:0]  op    = alu_sel[3:0];
    wire [4:0]  shamt = B[4:0];

    wire signed [31:0] sA = A;
    wire signed [31:0] sB = B;

    // =========================================================================
    // CLA-based 32-bit Adder / Subtractor
    // =========================================================================
    // Subtraction: A - B = A + (~B) + 1  (standard two's complement trick)
    wire [31:0] add_result, sub_result;
    wire        add_cout,   sub_cout;

    cla_adder_32 cla_add (
        .a   (A),
        .b   (B),
        .cin (1'b0),
        .sum (add_result),
        .cout(add_cout)
    );

    cla_adder_32 cla_sub (
        .a   (A),
        .b   (~B),          // invert B
        .cin (1'b1),        // +1 completes two's complement
        .sum (sub_result),
        .cout(sub_cout)
    );

    // =========================================================================
    // Complex CLA — operate on 16-bit halves independently
    // Uses the lower 16-bit slice of cla_adder_32 (cla_16bit)
    // =========================================================================
    wire [15:0] cadd_re, cadd_im;
    wire [15:0] csub_re, csub_im;

    cla_16bit cla_re_add (.a(A[31:16]), .b(B[31:16]), .cin(1'b0), .sum(cadd_re), .cout(), .G_out(), .P_out());
    cla_16bit cla_im_add (.a(A[15: 0]), .b(B[15: 0]), .cin(1'b0), .sum(cadd_im), .cout(), .G_out(), .P_out());
    cla_16bit cla_re_sub (.a(A[31:16]), .b(~B[31:16]), .cin(1'b1), .sum(csub_re), .cout(), .G_out(), .P_out());
    cla_16bit cla_im_sub (.a(A[15: 0]), .b(~B[15: 0]), .cin(1'b1), .sum(csub_im), .cout(), .G_out(), .P_out());

    // =========================================================================
    // Booth Multiplier — signed × signed → 64-bit
    // =========================================================================
    wire [63:0] booth_prod;
    booth_mul_32 booth (
        .A(sA),
        .B(sB),
        .P(booth_prod)
    );

    // =========================================================================
    // Wallace Tree Multiplier — unsigned × unsigned → 64-bit
    // =========================================================================
    wire [63:0] wallace_prod;
    wallace_mul_32 wallace (
        .A(A),
        .B(B),
        .P(wallace_prod)
    );

    // =========================================================================
    // MUL_HI_SU — signed A × unsigned B
    // Strategy: zero-extend B to 33 bits (always non-negative in signed sense),
    // run Booth on the 32-bit portion and correct the sign:
    //   A_s × B_u = A_s × B_s + A_s × (B[31] << 32)
    // where B_s is B treated as signed (possibly negative if B[31]=1).
    // Correction term: if B[31]=1, add A to the upper 32 bits of the product.
    // =========================================================================
    wire signed [63:0] booth_su_raw;
    booth_mul_32 booth_su_inst (
        .A(sA),
        .B(sB),            // treated as signed here
        .P(booth_su_raw)
    );
    // Correction: if B[31]=1 the Booth result subtracted 2^32*A; add A back
    wire [63:0] su_correction = B[31] ? {A, 32'b0} : 64'b0;
    wire [63:0] prod_su_full  = booth_su_raw + su_correction;

    // =========================================================================
    // Combinational output mux
    // =========================================================================
    always @(*) begin
        result = 32'b0;

        if (!mode) begin
            case (op)
                4'b0000: result = add_result;               // ADD  (CLA)
                4'b0001: result = sub_result;               // SUB  (CLA)
                4'b0010: result = booth_prod[31: 0];        // MUL_LO  (Booth)
                4'b0011: result = booth_prod[63:32];        // MUL_HI_SS (Booth)
                4'b0100: result = wallace_prod[63:32];      // MUL_HI_UU (Wallace)
                4'b0101: result = prod_su_full[63:32];      // MUL_HI_SU
                4'b0110: result = A << shamt;               // SLL
                4'b0111: result = A >> shamt;               // SRL
                4'b1000: result = sA >>> shamt;             // SRA
                4'b1001: result = {31'b0, sA < sB};        // SLT
                4'b1010: result = {31'b0,  A <  B};        // SLTU
                4'b1011: result = A | B;                    // OR
                4'b1100: result = A & B;                    // AND
                4'b1101: result = A ^ B;                    // XOR
                default: result = 32'b0;
            endcase

        end else begin
            case (op)
                4'b0000: result = {cadd_re, cadd_im};      // CADD (CLA halves)
                4'b0001: result = {csub_re, csub_im};      // CSUB (CLA halves)
                4'b0110: result = A << shamt;               // SLL
                4'b0111: result = A >> shamt;               // SRL
                4'b1000: result = sA >>> shamt;             // SRA
                4'b1001: result = {31'b0, sA < sB};        // SLT
                4'b1010: result = {31'b0,  A <  B};        // SLTU
                4'b1011: result = A | B;                    // OR
                4'b1100: result = A & B;                    // AND
                4'b1101: result = A ^ B;                    // XOR
                default: result = 32'b0;
            endcase
        end
    end

endmodule
