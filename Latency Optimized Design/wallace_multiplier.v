// =============================================================================
// 32×32 Wallace Tree Multiplier (unsigned → 64-bit)
// =============================================================================
// A Wallace tree reduces N partial products to 2 using a tree of
// carry-save adders (CSAs), then finishes with a single fast CPA.
//
// A CSA takes 3 inputs {A,B,C} and produces {Sum, Carry} in O(1) gate delay
// (just full-adders). The Wallace tree minimises the number of CSA levels:
//   n inputs → ceil(log_{3/2}(n)) CSA levels → 1 final CPA
//
// For 32 partial products:
//   32 → 22 → 15 → 10 → 7 → 5 → 4 → 3 → 2  (9 CSA levels, then 1 CPA)
//
// NOTE: For synthesis, tools usually infer an equivalent structure from
// plain "+" chains; this explicit version makes the intent clear for reports
// and lets you verify the exact logic depth.
// =============================================================================

`timescale 1ns/1ps

// -----------------------------------------------------------------------------
// 1-bit full adder (building block for CSA)
// -----------------------------------------------------------------------------
module fa_1bit (
    input  wire a, b, cin,
    output wire sum, cout
);
    assign sum  = a ^ b ^ cin;
    assign cout = (a & b) | (b & cin) | (a & cin);
endmodule

// -----------------------------------------------------------------------------
// n-bit Carry-Save Adder: {A+B+C} → {Sum (no carry), Carry (shifted left 1)}
// Width is parameterised so the same module works at every tree level.
// -----------------------------------------------------------------------------
module csa #(parameter W = 64) (
    input  wire [W-1:0] A, B, C,
    output wire [W-1:0] S,     // partial sum (same-weight bits)
    output wire [W-1:0] CO     // carry-out bits (weight W+1 when shifted)
);
    genvar i;
    generate
        for (i = 0; i < W; i = i + 1) begin : FA_ARRAY
            fa_1bit fa (.a(A[i]), .b(B[i]), .cin(C[i]), .sum(S[i]), .cout(CO[i]));
        end
    endgenerate
endmodule

// -----------------------------------------------------------------------------
// 32×32 Wallace Tree Multiplier
// -----------------------------------------------------------------------------
module wallace_mul_32 (
    input  wire [31:0] A,   // multiplicand
    input  wire [31:0] B,   // multiplier
    output wire [63:0] P    // 64-bit unsigned product
);
    // -------------------------------------------------------------------------
    // Step 1: Generate 32 partial products (AND-plane)
    // PP[i] = A & {32{B[i]}}, shifted left by i → placed in 64-bit word
    // -------------------------------------------------------------------------
    wire [63:0] pp [0:31];
    genvar i;
    generate
        for (i = 0; i < 32; i = i + 1) begin : PP_GEN
            assign pp[i] = {{32{1'b0}}, (A & {32{B[i]}})} << i;
        end
    endgenerate

    // -------------------------------------------------------------------------
    // Step 2: Wallace reduction tree using CSA modules
    // We reduce 32 rows → 2 rows, then add with a ripple/CLA final adder.
    //
    // Notation: each "round" reduces groups of 3 to {sum, carry}.
    // Leftover rows are carried to the next round unchanged.
    // -------------------------------------------------------------------------

    // --- Round 1: 32 → 22  (10 CSAs, 2 leftover) ---
    wire [63:0] r1 [0:21];
    genvar j;
    generate
        for (j = 0; j < 10; j = j + 1) begin : R1
            wire [63:0] co_shifted;
            csa #(64) u_csa (
                .A(pp[3*j]),
                .B(pp[3*j+1]),
                .C(pp[3*j+2]),
                .S (r1[2*j]),
                .CO(co_shifted)
            );
            // Carry bits have weight +1; shift left by 1
            assign r1[2*j+1] = co_shifted << 1;
        end
    endgenerate
    // Leftover: pp[30], pp[31]
    assign r1[20] = pp[30];
    assign r1[21] = pp[31];

    // --- Round 2: 22 → 16  (6 CSAs, 4 leftover) ---
    wire [63:0] r2 [0:15];
    generate
        for (j = 0; j < 6; j = j + 1) begin : R2
            wire [63:0] co_r2;
            csa #(64) u_csa (
                .A(r1[3*j]),
                .B(r1[3*j+1]),
                .C(r1[3*j+2]),
                .S (r2[2*j]),
                .CO(co_r2)
            );
            assign r2[2*j+1] = co_r2 << 1;
        end
    endgenerate
    assign r2[12] = r1[18];
    assign r2[13] = r1[19];
    assign r2[14] = r1[20];
    assign r2[15] = r1[21];

    // --- Round 3: 16 → 12  (4 CSAs, 4 leftover) ---
    wire [63:0] r3 [0:11];
    generate
        for (j = 0; j < 4; j = j + 1) begin : R3
            wire [63:0] co_r3;
            csa #(64) u_csa (
                .A(r2[3*j]),
                .B(r2[3*j+1]),
                .C(r2[3*j+2]),
                .S (r3[2*j]),
                .CO(co_r3)
            );
            assign r3[2*j+1] = co_r3 << 1;
        end
    endgenerate
    assign r3[ 8] = r2[12];
    assign r3[ 9] = r2[13];
    assign r3[10] = r2[14];
    assign r3[11] = r2[15];

    // --- Round 4: 12 → 8  (4 CSAs) ---
    wire [63:0] r4 [0:7];
    generate
        for (j = 0; j < 4; j = j + 1) begin : R4
            wire [63:0] co_r4;
            csa #(64) u_csa (
                .A(r3[3*j]),
                .B(r3[3*j+1]),
                .C(r3[3*j+2]),
                .S (r4[2*j]),
                .CO(co_r4)
            );
            assign r4[2*j+1] = co_r4 << 1;
        end
    endgenerate

    // --- Round 5: 8 → 6  (2 CSAs, 2 leftover) ---
    wire [63:0] r5 [0:5];
    generate
        for (j = 0; j < 2; j = j + 1) begin : R5
            wire [63:0] co_r5;
            csa #(64) u_csa (
                .A(r4[3*j]),
                .B(r4[3*j+1]),
                .C(r4[3*j+2]),
                .S (r5[2*j]),
                .CO(co_r5)
            );
            assign r5[2*j+1] = co_r5 << 1;
        end
    endgenerate
    assign r5[4] = r4[6];
    assign r5[5] = r4[7];

    // --- Round 6: 6 → 4  (2 CSAs) ---
    wire [63:0] r6 [0:3];
    generate
        for (j = 0; j < 2; j = j + 1) begin : R6
            wire [63:0] co_r6;
            csa #(64) u_csa (
                .A(r5[3*j]),
                .B(r5[3*j+1]),
                .C(r5[3*j+2]),
                .S (r6[2*j]),
                .CO(co_r6)
            );
            assign r6[2*j+1] = co_r6 << 1;
        end
    endgenerate

    // --- Round 7: 4 → 3  (1 CSA, 1 leftover) ---
    wire [63:0] r7_s, r7_c, r7_co;
    csa #(64) csa_r7 (.A(r6[0]), .B(r6[1]), .C(r6[2]), .S(r7_s), .CO(r7_co));
    wire [63:0] r7 [0:2];
    assign r7[0] = r7_s;
    assign r7[1] = r7_co << 1;
    assign r7[2] = r6[3];

    // --- Round 8: 3 → 2  (1 final CSA) ---
    wire [63:0] final_s, final_co;
    csa #(64) csa_final (.A(r7[0]), .B(r7[1]), .C(r7[2]), .S(final_s), .CO(final_co));

    // -------------------------------------------------------------------------
    // Step 3: Final CPA — add the last two rows
    // Using Verilog '+' here; synthesiser will infer a fast CPA (or you can
    // plug in cla_adder_32 for a fully explicit implementation).
    // -------------------------------------------------------------------------
    assign P = final_s + (final_co << 1);

endmodule
