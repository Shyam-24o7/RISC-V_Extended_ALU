// =============================================================================
// 32-bit Carry Select Adder (CSLA)
// =============================================================================
// Idea: pre-compute both possible sums for each block (cin=0 and cin=1) in
// parallel, then MUX-select the correct one once the real carry arrives.
// This trades area for speed — the critical path is only one MUX deep per stage
// rather than a ripple through the entire word.
//
// Structure: 8 blocks of 4 bits each.
//   Block 0 (bits 3:0)  — single ripple (no prior carry to speculate)
//   Blocks 1-7           — dual ripple-carry + MUX select
// =============================================================================

`timescale 1ns/1ps

// Small 4-bit ripple-carry used internally — intentionally simple
module rca_4bit (
    input  wire [3:0] a, b,
    input  wire       cin,
    output wire [3:0] sum,
    output wire       cout
);
    wire [4:0] tmp = {1'b0, a} + {1'b0, b} + {4'b0, cin};
    assign sum  = tmp[3:0];
    assign cout = tmp[4];
endmodule


// -----------------------------------------------------------------------------
// 32-bit Carry Select Adder
// -----------------------------------------------------------------------------
module csa_adder_32 (
    input  wire [31:0] a, b,
    input  wire        cin,
    output wire [31:0] sum,
    output wire        cout
);
    // Carry chain between blocks
    wire [8:0] carry;        // carry[0]=cin in, carry[8]=final cout
    assign carry[0] = cin;

    // For each speculative block: sum/carry assuming cin=0, and cin=1
    wire [3:0] s0[1:7], s1[1:7];
    wire       c0[1:7], c1[1:7];

    // ---- Block 0: bits [3:0] — no speculation needed ----
    wire [3:0] sum0;
    rca_4bit B0 (.a(a[3:0]), .b(b[3:0]), .cin(carry[0]), .sum(sum0), .cout(carry[1]));

    // ---- Blocks 1-7: speculative dual computation ----
    genvar i;
    generate
        for (i = 1; i <= 7; i = i + 1) begin : SPEC_BLOCK
            rca_4bit rca_c0 (.a(a[4*i+3 : 4*i]), .b(b[4*i+3 : 4*i]), .cin(1'b0), .sum(s0[i]), .cout(c0[i]));
            rca_4bit rca_c1 (.a(a[4*i+3 : 4*i]), .b(b[4*i+3 : 4*i]), .cin(1'b1), .sum(s1[i]), .cout(c1[i]));
        end
    endgenerate

    // ---- MUX select and carry propagation ----
    // carry[i+1] selected based on real carry into block i
    assign carry[2] = carry[1] ? c1[1] : c0[1];
    assign carry[3] = carry[2] ? c1[2] : c0[2];
    assign carry[4] = carry[3] ? c1[3] : c0[3];
    assign carry[5] = carry[4] ? c1[4] : c0[4];
    assign carry[6] = carry[5] ? c1[5] : c0[5];
    assign carry[7] = carry[6] ? c1[6] : c0[6];
    assign carry[8] = carry[7] ? c1[7] : c0[7];

    // ---- Final sum assembly ----
    assign sum[ 3: 0] = sum0;
    assign sum[ 7: 4] = carry[1] ? s1[1] : s0[1];
    assign sum[11: 8] = carry[2] ? s1[2] : s0[2];
    assign sum[15:12] = carry[3] ? s1[3] : s0[3];
    assign sum[19:16] = carry[4] ? s1[4] : s0[4];
    assign sum[23:20] = carry[5] ? s1[5] : s0[5];
    assign sum[27:24] = carry[6] ? s1[6] : s0[6];
    assign sum[31:28] = carry[7] ? s1[7] : s0[7];

    assign cout = carry[8];

endmodule
