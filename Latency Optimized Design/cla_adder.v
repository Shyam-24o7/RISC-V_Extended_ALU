// =============================================================================
// 32-bit Carry Lookahead Adder (CLA)
// =============================================================================
// Structure: four 8-bit CLA blocks, each with two 4-bit CLA groups inside.
// Generate (G) and Propagate (P) signals are computed at bit, group, and
// block level — no carry has to ripple through more than a few gates.
//
// Delay: O(log n) vs ripple-carry O(n)
// =============================================================================

`timescale 1ns/1ps

// -----------------------------------------------------------------------------
// 4-bit CLA block — the fundamental building unit
// -----------------------------------------------------------------------------
module cla_4bit (
    input  wire [3:0] a, b,
    input  wire       cin,
    output wire [3:0] sum,
    output wire       cout,
    output wire       G_out,   // block generate
    output wire       P_out    // block propagate
);
    // Bit-level generate and propagate
    wire [3:0] g = a & b;
    wire [3:0] p = a ^ b;

    // Carry lookahead for each bit
    wire c1 = g[0] | (p[0] & cin);
    wire c2 = g[1] | (p[1] & g[0]) | (p[1] & p[0] & cin);
    wire c3 = g[2] | (p[2] & g[1]) | (p[2] & p[1] & g[0]) | (p[2] & p[1] & p[0] & cin);
    wire c4 = g[3] | (p[3] & g[2]) | (p[3] & p[2] & g[1])
                   | (p[3] & p[2] & p[1] & g[0])
                   | (p[3] & p[2] & p[1] & p[0] & cin);

    assign sum   = p ^ {c3, c2, c1, cin};
    assign cout  = c4;

    // Block-level G and P (for hierarchical CLA)
    assign G_out = g[3] | (p[3] & g[2]) | (p[3] & p[2] & g[1])
                        | (p[3] & p[2] & p[1] & g[0]);
    assign P_out = p[3] & p[2] & p[1] & p[0];

endmodule


// -----------------------------------------------------------------------------
// 16-bit CLA — four 4-bit blocks + second-level lookahead
// -----------------------------------------------------------------------------
module cla_16bit (
    input  wire [15:0] a, b,
    input  wire        cin,
    output wire [15:0] sum,
    output wire        cout,
    output wire        G_out,
    output wire        P_out
);
    wire [3:0] G, P;           // block generates / propagates
    wire       c0, c1, c2, c3; // carry into each 4-bit block

    assign c0 = cin;

    // Second-level carry lookahead across the four 4-bit blocks
    assign c1 = G[0] | (P[0] & c0);
    assign c2 = G[1] | (P[1] & G[0]) | (P[1] & P[0] & c0);
    assign c3 = G[2] | (P[2] & G[1]) | (P[2] & P[1] & G[0])
                     | (P[2] & P[1] & P[0] & c0);

    wire c4_int;

    cla_4bit b0 (.a(a[ 3: 0]), .b(b[ 3: 0]), .cin(c0), .sum(sum[ 3: 0]), .cout(), .G_out(G[0]), .P_out(P[0]));
    cla_4bit b1 (.a(a[ 7: 4]), .b(b[ 7: 4]), .cin(c1), .sum(sum[ 7: 4]), .cout(), .G_out(G[1]), .P_out(P[1]));
    cla_4bit b2 (.a(a[11: 8]), .b(b[11: 8]), .cin(c2), .sum(sum[11: 8]), .cout(), .G_out(G[2]), .P_out(P[2]));
    cla_4bit b3 (.a(a[15:12]), .b(b[15:12]), .cin(c3), .sum(sum[15:12]), .cout(), .G_out(G[3]), .P_out(P[3]));

    // Block-level G and P for the 16-bit group
    assign G_out = G[3] | (P[3] & G[2]) | (P[3] & P[2] & G[1])
                        | (P[3] & P[2] & P[1] & G[0]);
    assign P_out = P[3] & P[2] & P[1] & P[0];

    assign cout  = G_out | (P_out & cin);

endmodule


// -----------------------------------------------------------------------------
// 32-bit CLA — two 16-bit CLA blocks + top-level lookahead
// -----------------------------------------------------------------------------
module cla_adder_32 (
    input  wire [31:0] a, b,
    input  wire        cin,
    output wire [31:0] sum,
    output wire        cout
);
    wire G0, P0, G1, P1;
    wire c_mid;

    // Top-level carry between the two 16-bit halves
    assign c_mid = G0 | (P0 & cin);

    cla_16bit lo (.a(a[15: 0]), .b(b[15: 0]), .cin(cin),   .sum(sum[15: 0]), .cout(), .G_out(G0), .P_out(P0));
    cla_16bit hi (.a(a[31:16]), .b(b[31:16]), .cin(c_mid), .sum(sum[31:16]), .cout(), .G_out(G1), .P_out(P1));

    assign cout = G1 | (P1 & c_mid);

endmodule
