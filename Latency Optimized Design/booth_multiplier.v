// =============================================================================
// 32×32 Radix-2 Booth Multiplier (signed × signed → 64-bit)
// =============================================================================
// Radix-2 Booth encoding examines overlapping 2-bit windows of the multiplier
// to halve the number of partial products compared to a naive shift-and-add.
//
// Encoding table for each bit i of B (with implicit B[-1] = 0):
//   {B[i], B[i-1]}
//   00 →  0   (no contribution)
//   01 → +A
//   10 → -A   (two's complement negation)
//   11 →  0   (no contribution)
//
// KEY FIX vs naive implementation:
//   Negation MUST be done in 64-bit space after sign-extending A.
//   Doing (~A + 1) in 32 bits overflows for A = 0x80000000 (INT_MIN),
//   producing the wrong partial product. Sign-extending first and then
//   negating in 64 bits gives the exact mathematical result.
//
// Partial products are accumulated in a binary adder tree (5 levels).
// =============================================================================

`timescale 1ns/1ps

module booth_mul_32 (
    input  wire signed [31:0] A,   // multiplicand
    input  wire signed [31:0] B,   // multiplier
    output wire        [63:0] P    // 64-bit signed product
);

    wire signed [63:0] PP [0:31];

    // Sign-extend A to 64 bits ONCE.
    // All partial product logic operates in 64-bit space so that negation
    // of edge values like 0x80000000 (INT_MIN) is mathematically exact.
    wire signed [63:0] A64 = {{32{A[31]}}, A};

    genvar i;
    generate
        for (i = 0; i < 32; i = i + 1) begin : BOOTH_PP
            wire b_cur  = B[i];
            wire b_prev = (i == 0) ? 1'b0 : B[i-1];

            // add_en: 1 when this bit contributes (+A or -A)
            // neg:    1 when contribution is -A
            wire add_en = b_cur ^ b_prev;
            wire neg    = b_cur & ~b_prev;

            // Negate in 64-bit space — fixes overflow for A = INT_MIN
            wire signed [63:0] contrib = neg ? (~A64 + 64'd1) : A64;

            // Gate by add_en and shift into position
            assign PP[i] = add_en ? (contrib <<< i) : 64'd0;
        end
    endgenerate

    // -------------------------------------------------------------------------
    // Binary adder tree: 32 partial products → 1 result (5 levels)
    // -------------------------------------------------------------------------

    // Level 0: 32 → 16
    wire signed [63:0] L0 [0:15];
    genvar j;
    generate
        for (j = 0; j < 16; j = j + 1) begin : LEVEL0
            assign L0[j] = PP[2*j] + PP[2*j+1];
        end
    endgenerate

    // Level 1: 16 → 8
    wire signed [63:0] L1 [0:7];
    generate
        for (j = 0; j < 8; j = j + 1) begin : LEVEL1
            assign L1[j] = L0[2*j] + L0[2*j+1];
        end
    endgenerate

    // Level 2: 8 → 4
    wire signed [63:0] L2 [0:3];
    generate
        for (j = 0; j < 4; j = j + 1) begin : LEVEL2
            assign L2[j] = L1[2*j] + L1[2*j+1];
        end
    endgenerate

    // Level 3: 4 → 2
    wire signed [63:0] L3_0 = L2[0] + L2[1];
    wire signed [63:0] L3_1 = L2[2] + L2[3];

    // Level 4: 2 → 1
    assign P = L3_0 + L3_1;

endmodule
