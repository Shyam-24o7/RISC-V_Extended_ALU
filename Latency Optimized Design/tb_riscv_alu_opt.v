// =============================================================================
// Standalone Testbench - riscv_alu_opt only
// No dependency on baseline riscv_alu module
// =============================================================================
`timescale 1ns/1ps

module tb_riscv_alu_opt;

    reg  [31:0] A, B;
    reg  [ 4:0] alu_sel;
    wire [31:0] result;

    riscv_alu_opt dut (
        .A(A), .B(B), .alu_sel(alu_sel), .result(result)
    );

    integer pass_cnt = 0;
    integer fail_cnt = 0;

    task check;
        input [255:0] name;
        input [31:0]  expected;
        begin
            #5;
            if (result === expected) begin
                $display("  PASS  %-40s | %08h", name, result);
                pass_cnt = pass_cnt + 1;
            end else begin
                $display("  FAIL  %-40s | got=%08h  exp=%08h", name, result, expected);
                fail_cnt = fail_cnt + 1;
            end
        end
    endtask

    initial begin
        $display("=================================================================");
        $display("  Optimised ALU Standalone Testbench");
        $display("=================================================================");

        $display("\n--- ADD ---");
        A=32'h0000_0005; B=32'h0000_0003; alu_sel=5'b0_0000; check("ADD  5+3",            32'h00000008);
        A=32'hFFFF_FFFF; B=32'h0000_0001; alu_sel=5'b0_0000; check("ADD  -1+1",           32'h00000000);
        A=32'h7FFF_FFFF; B=32'h0000_0001; alu_sel=5'b0_0000; check("ADD  MAX+1 wrap",     32'h80000000);
        A=32'h8000_0000; B=32'h8000_0000; alu_sel=5'b0_0000; check("ADD  MIN+MIN",        32'h00000000);

        $display("\n--- SUB ---");
        A=32'h0000_000A; B=32'h0000_0003; alu_sel=5'b0_0001; check("SUB  10-3",           32'h00000007);
        A=32'h0000_0001; B=32'h0000_0002; alu_sel=5'b0_0001; check("SUB  1-2 = -1",       32'hFFFFFFFF);
        A=32'h8000_0000; B=32'h0000_0001; alu_sel=5'b0_0001; check("SUB  MIN-1",          32'h7FFFFFFF);

        $display("\n--- MUL_LO ---");
        A=32'h0000_0006; B=32'h0000_0007; alu_sel=5'b0_0010; check("MUL_LO 6*7",          32'h0000002A);
        A=32'hFFFF_FFFF; B=32'hFFFF_FFFF; alu_sel=5'b0_0010; check("MUL_LO -1*-1",        32'h00000001);
        A=32'h0000_0001; B=32'hDEAD_BEEF; alu_sel=5'b0_0010; check("MUL_LO 1*X",          32'hDEADBEEF);

        $display("\n--- MUL_HI_SS ---");
        A=32'h7FFF_FFFF; B=32'h7FFF_FFFF; alu_sel=5'b0_0011; check("MUL_HI_SS MAX*MAX",   32'h3FFFFFFF);
        A=32'hFFFF_FFFF; B=32'hFFFF_FFFF; alu_sel=5'b0_0011; check("MUL_HI_SS -1*-1",     32'h00000000);
        A=32'h8000_0000; B=32'h0000_0002; alu_sel=5'b0_0011; check("MUL_HI_SS MIN*2",     32'hFFFFFFFF);
        A=32'h8000_0000; B=32'h8000_0000; alu_sel=5'b0_0011; check("MUL_HI_SS MIN*MIN",   32'h40000000);

        $display("\n--- MUL_HI_UU ---");
        A=32'hFFFF_FFFF; B=32'hFFFF_FFFF; alu_sel=5'b0_0100; check("MUL_HI_UU UMAX*UMAX",32'hFFFFFFFE);
        A=32'h8000_0000; B=32'h0000_0002; alu_sel=5'b0_0100; check("MUL_HI_UU 0x80*2",   32'h00000001);

        $display("\n--- MUL_HI_SU ---");
        A=32'hFFFF_FFFF; B=32'h0000_0002; alu_sel=5'b0_0101; check("MUL_HI_SU -1*2",     32'hFFFFFFFF);
        A=32'h7FFF_FFFF; B=32'hFFFF_FFFF; alu_sel=5'b0_0101; check("MUL_HI_SU MAX*UMAX", 32'h7FFFFFFE);

        $display("\n--- SLL / SRL / SRA ---");
        A=32'h0000_0001; B=32'h0000_0004; alu_sel=5'b0_0110; check("SLL 1<<4",            32'h00000010);
        A=32'h8000_0000; B=32'h0000_0001; alu_sel=5'b0_0111; check("SRL 0x80>>1",         32'h40000000);
        A=32'h8000_0000; B=32'h0000_0001; alu_sel=5'b0_1000; check("SRA 0x80>>1",         32'hC0000000);

        $display("\n--- SLT / SLTU ---");
        A=32'hFFFF_FFFF; B=32'h0000_0001; alu_sel=5'b0_1001; check("SLT  -1 < 1",         32'h00000001);
        A=32'h0000_0001; B=32'hFFFF_FFFF; alu_sel=5'b0_1010; check("SLTU 1 < big",        32'h00000001);

        $display("\n--- OR / AND / XOR ---");
        A=32'hF0F0_F0F0; B=32'h0F0F_0F0F; alu_sel=5'b0_1011; check("OR  checker",        32'hFFFFFFFF);
        A=32'hFFFF_FFFF; B=32'hA5A5_A5A5; alu_sel=5'b0_1100; check("AND all & pat",      32'hA5A5A5A5);
        A=32'hFFFF_FFFF; B=32'hFFFF_FFFF; alu_sel=5'b0_1101; check("XOR same",            32'h00000000);

        $display("\n--- CADD / CSUB ---");
        A={16'h0300,16'h0400}; B={16'h0100,16'h0200}; alu_sel=5'b1_0000;
        check("CADD (3+4j)+(1+2j)",   {16'h0400,16'h0600});
        A={16'h0500,16'h0300}; B={16'h0200,16'h0100}; alu_sel=5'b1_0001;
        check("CSUB (5+3j)-(2+1j)",   {16'h0300,16'h0200});
        A={16'h0100,16'h0100}; B={16'h0200,16'h0200}; alu_sel=5'b1_0001;
        check("CSUB (1+1j)-(2+2j)",   {16'hFF00,16'hFF00});

        $display("\n--- Reserved ---");
        A=32'hDEAD_BEEF; B=32'h1234_5678; alu_sel=5'b0_1111;
        check("RESERVED",             32'h00000000);

        $display("\n=================================================================");
        $display("  Results: %0d PASSED  |  %0d FAILED", pass_cnt, fail_cnt);
        $display("=================================================================");
        if (fail_cnt == 0)
            $display("  All tests PASSED.");
        $finish;
    end

endmodule