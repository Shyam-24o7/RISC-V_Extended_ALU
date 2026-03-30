// =============================================================================
// Testbench - riscv_alu
// Tests every operation with normal, edge-case, overflow, and negative values.
// =============================================================================
`timescale 1ns/1ps

module tb_riscv_alu;

    // -------------------------------------------------------------------------
    // DUT ports
    // -------------------------------------------------------------------------
    reg  [31:0] A, B;
    reg  [ 4:0] alu_sel;
    wire [31:0] result;

    // -------------------------------------------------------------------------
    // Instantiate DUT
    // -------------------------------------------------------------------------
    riscv_alu dut (
        .A       (A),
        .B       (B),
        .alu_sel (alu_sel),
        .result  (result)
    );

    // -------------------------------------------------------------------------
    // Tracking
    // -------------------------------------------------------------------------
    integer pass_cnt = 0;
    integer fail_cnt = 0;

    // -------------------------------------------------------------------------
    // Task: check result
    // -------------------------------------------------------------------------
    task check;
        input [255:0] test_name;   // string label
        input [31:0]  expected;
        begin
            #5; // let combinational logic settle
            if (result === expected) begin
                $display("  PASS  %-35s | got %08h", test_name, result);
                pass_cnt = pass_cnt + 1;
            end else begin
                $display("  FAIL  %-35s | got %08h  expected %08h",
                          test_name, result, expected);
                fail_cnt = fail_cnt + 1;
            end
        end
    endtask

    // -------------------------------------------------------------------------
    // Stimulus
    // -------------------------------------------------------------------------
    initial begin
        $display("============================================================");
        $display("  RISC-V Extended ALU Testbench");
        $display("============================================================");

        // =====================================================================
        // FIXED-POINT OPERATIONS (mode=0)
        // =====================================================================
        $display("\n--- Fixed-Point Operations ---");

        // ADD
        A = 32'h0000_0005; B = 32'h0000_0003; alu_sel = 5'b0_0000;
        check("ADD  5+3",            32'h0000_0008);

        // ADD with negative (two's complement)
        A = 32'hFFFF_FFFF; B = 32'h0000_0001; alu_sel = 5'b0_0000;  // -1 + 1
        check("ADD  -1+1 (overflow)", 32'h0000_0000);

        // ADD large positives (wraps)
        A = 32'h7FFF_FFFF; B = 32'h0000_0001; alu_sel = 5'b0_0000;
        check("ADD  MAX_POS+1 wrap", 32'h8000_0000);

        // SUB
        A = 32'h0000_000A; B = 32'h0000_0003; alu_sel = 5'b0_0001;
        check("SUB  10-3",           32'h0000_0007);

        // SUB produces negative
        A = 32'h0000_0001; B = 32'h0000_0002; alu_sel = 5'b0_0001;
        check("SUB  1-2 = -1",       32'hFFFF_FFFF);

        // MUL_LO
        A = 32'h0000_0006; B = 32'h0000_0007; alu_sel = 5'b0_0010;
        check("MUL_LO 6*7",          32'h0000_002A);

        A = 32'hFFFF_FFFF; B = 32'hFFFF_FFFF; alu_sel = 5'b0_0010; // (-1)*(-1) lo=1
        check("MUL_LO -1*-1 lo",     32'h0000_0001);

        // MUL_HI_SS (signed × signed upper 32)
        // 0x7FFFFFFF * 0x7FFFFFFF = 0x3FFFFFFF_00000001
        A = 32'h7FFF_FFFF; B = 32'h7FFF_FFFF; alu_sel = 5'b0_0011;
        check("MUL_HI_SS MAX*MAX",   32'h3FFF_FFFF);   // upper half

        A = 32'hFFFF_FFFF; B = 32'hFFFF_FFFF; alu_sel = 5'b0_0011; // (-1)*(-1)=1 hi=0
        check("MUL_HI_SS -1*-1 hi",  32'h0000_0000);

        A = 32'h8000_0000; B = 32'h0000_0002; alu_sel = 5'b0_0011; // MIN*2 hi
        check("MUL_HI_SS MIN*2 hi",  32'hFFFF_FFFF);

        // MUL_HI_UU
        A = 32'hFFFF_FFFF; B = 32'hFFFF_FFFF; alu_sel = 5'b0_0100;
        check("MUL_HI_UU UMAX*UMAX", 32'hFFFF_FFFE);

        // MUL_HI_SU
        A = 32'hFFFF_FFFF; B = 32'h0000_0002; alu_sel = 5'b0_0101; // -1 * 2
        check("MUL_HI_SU -1*2 hi",   32'hFFFF_FFFF);

        // SLL
        A = 32'h0000_0001; B = 32'h0000_0004; alu_sel = 5'b0_0110;
        check("SLL 1<<4",            32'h0000_0010);

        A = 32'h0000_0001; B = 32'h0000_001F; alu_sel = 5'b0_0110; // 1<<31
        check("SLL 1<<31",           32'h8000_0000);

        // SRL
        A = 32'h8000_0000; B = 32'h0000_0001; alu_sel = 5'b0_0111;
        check("SRL 0x80000000>>1",   32'h4000_0000);

        A = 32'hFFFF_FFFF; B = 32'h0000_0004; alu_sel = 5'b0_0111;
        check("SRL 0xFFFFFFFF>>4",   32'h0FFF_FFFF);

        // SRA
        A = 32'h8000_0000; B = 32'h0000_0001; alu_sel = 5'b0_1000;
        check("SRA 0x80000000>>1",   32'hC000_0000); // sign extended

        A = 32'h7FFF_FFFF; B = 32'h0000_0001; alu_sel = 5'b0_1000;
        check("SRA 0x7FFFFFFF>>1",   32'h3FFF_FFFF);

        // SLT signed
        A = 32'hFFFF_FFFF; B = 32'h0000_0001; alu_sel = 5'b0_1001; // -1 < 1
        check("SLT -1 < 1",          32'h0000_0001);

        A = 32'h0000_0001; B = 32'hFFFF_FFFF; alu_sel = 5'b0_1001; // 1 < -1
        check("SLT 1 < -1",          32'h0000_0000);

        A = 32'h0000_0005; B = 32'h0000_0005; alu_sel = 5'b0_1001; // equal
        check("SLT 5 < 5",           32'h0000_0000);

        // SLTU unsigned
        A = 32'hFFFF_FFFF; B = 32'h0000_0001; alu_sel = 5'b0_1010;
        check("SLTU 0xFFFF < 0x01",  32'h0000_0000); // large unsigned > 1

        A = 32'h0000_0001; B = 32'hFFFF_FFFF; alu_sel = 5'b0_1010;
        check("SLTU 0x01 < 0xFFFF",  32'h0000_0001);

        // OR
        A = 32'hF0F0_F0F0; B = 32'h0F0F_0F0F; alu_sel = 5'b0_1011;
        check("OR  checkerboard",    32'hFFFF_FFFF);

        A = 32'h0000_0000; B = 32'h0000_0000; alu_sel = 5'b0_1011;
        check("OR  0|0",             32'h0000_0000);

        // AND
        A = 32'hFFFF_FFFF; B = 32'hA5A5_A5A5; alu_sel = 5'b0_1100;
        check("AND  all-ones & pat", 32'hA5A5_A5A5);

        A = 32'hFFFF_0000; B = 32'h0000_FFFF; alu_sel = 5'b0_1100;
        check("AND  disjoint",       32'h0000_0000);

        // XOR
        A = 32'hFFFF_FFFF; B = 32'hFFFF_FFFF; alu_sel = 5'b0_1101;
        check("XOR  same values",    32'h0000_0000);

        A = 32'h0000_0000; B = 32'hFFFF_FFFF; alu_sel = 5'b0_1101;
        check("XOR  0 ^ all-ones",   32'hFFFF_FFFF);

        // =====================================================================
        // COMPLEX OPERATIONS (mode=1)
        // =====================================================================
        $display("\n--- Complex Fixed-Point Operations ---");

        // CADD: (3+4j) + (1+2j) = (4+6j)
        // Q8.8: 3 = 0x0300, 4 = 0x0400, 1 = 0x0100, 2 = 0x0200
        A = {16'h0300, 16'h0400};
        B = {16'h0100, 16'h0200};
        alu_sel = 5'b1_0000;
        check("CADD (3+4j)+(1+2j)",  {16'h0400, 16'h0600});

        // CADD with negative imaginary: (1-1j) + (0+2j) = (1+1j)
        A = {16'h0100, 16'hFF00};  // 1 + (-1 in Q8.8)
        B = {16'h0000, 16'h0200};  // 0 + 2
        alu_sel = 5'b1_0000;
        check("CADD (1-1j)+(0+2j)", {16'h0100, 16'h0100});

        // CADD overflow on real part (16-bit wrap)
        A = {16'h7FFF, 16'h0000};
        B = {16'h0001, 16'h0000};
        alu_sel = 5'b1_0000;
        check("CADD re overflow",    {16'h8000, 16'h0000});

        // CSUB: (5+3j) - (2+1j) = (3+2j)
        A = {16'h0500, 16'h0300};
        B = {16'h0200, 16'h0100};
        alu_sel = 5'b1_0001;
        check("CSUB (5+3j)-(2+1j)", {16'h0300, 16'h0200});

        // CSUB producing negative components
        A = {16'h0100, 16'h0100};
        B = {16'h0200, 16'h0200};
        alu_sel = 5'b1_0001;
        check("CSUB (1+1j)-(2+2j)", {16'hFF00, 16'hFF00}); // (-1 + -1j)

        // Shift/logic on complex words
        A = 32'h0002_0004; B = 32'h0000_0001; alu_sel = 5'b1_0110;
        check("CSLL word<<1",        32'h0004_0008);

        A = 32'h0002_0004; B = 32'h0000_0001; alu_sel = 5'b1_0111;
        check("CSRL word>>1",        32'h0001_0002);

        A = 32'h8000_0000; B = 32'h0000_0001; alu_sel = 5'b1_1000;
        check("CSRA 0x80000000>>1",  32'hC000_0000);

        A = 32'hF0F0_F0F0; B = 32'h0F0F_0F0F; alu_sel = 5'b1_1011;
        check("CXOR OR",             32'hFFFF_FFFF);

        A = 32'hF0F0_F0F0; B = 32'h0F0F_0F0F; alu_sel = 5'b1_1100;
        check("CAND disjoint",       32'h0000_0000);

        A = 32'hAAAA_AAAA; B = 32'hAAAA_AAAA; alu_sel = 5'b1_1101;
        check("CXOR same",           32'h0000_0000);

        // Reserved opcode - should produce 0
        A = 32'hDEAD_BEEF; B = 32'h1234_5678; alu_sel = 5'b0_1111;
        check("RESERVED fixed op",   32'h0000_0000);

        A = 32'hDEAD_BEEF; B = 32'h1234_5678; alu_sel = 5'b1_1111;
        check("RESERVED complex op", 32'h0000_0000);

        // =====================================================================
        // Summary
        // =====================================================================
        $display("\n============================================================");
        $display("  Results: %0d PASSED  |  %0d FAILED", pass_cnt, fail_cnt);
        $display("============================================================");

        if (fail_cnt == 0)
            $display("  All tests PASSED.");
        else
            $display("  Some tests FAILED - review output above.");

        $finish;
    end

endmodule