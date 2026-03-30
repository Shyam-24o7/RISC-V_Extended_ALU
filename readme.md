# RISC-V Extended ALU

**Target Device:** Xilinx xck26 (Zynq UltraScale+ MPSoC) | **Tool:** Vivado 2022.2 | **HDL:** Verilog

---

## Overview

This project implements a 32-bit extended ALU for a RISC-V processor in Verilog. Two versions are provided:

- **Baseline Implementation** — Clean combinational ALU using Verilog's native `*` operator (inferred DSP48E2 tiles on Xilinx)
- **Latency Optimized Design** — Structurally explicit ALU replacing DSP tiles with a Booth multiplier, Wallace tree multiplier, and Carry-Lookahead Adder (CLA), implemented entirely in configurable logic fabric

The ALU is purely combinational (no clock, no reset, zero flip-flops) and is designed to plug directly into a pipelined RISC-V core where registers are managed externally.

---

## Repository Structure

```
.
├── Baseline implementation/
│   ├── riscv_alu.v          # Baseline 32-bit RISC-V ALU
│   └── tb_riscv_alu.v       # Testbench for baseline design
│
├── Latency Optimized Design/
│   ├── riscv_alu_opt.v      # Top-level optimized ALU
│   ├── cla_adder.v          # Carry-Lookahead Adder
│   ├── csa_adder.v          # Carry-Save Adder (used in multiplier trees)
│   ├── booth_multiplier.v   # Booth Multiplier (signed × signed, signed × unsigned)
│   ├── wallace_multiplier.v # Wallace Tree Multiplier (unsigned × unsigned)
│   └── tb_riscv_alu_opt.v   # Testbench for optimized design
│
└── ALU_Technical_Report_.pdf
```

---

## Module Interface

Both designs share the same port interface:

| Port      | Direction | Width  | Description                                      |
|-----------|-----------|--------|--------------------------------------------------|
| `A`       | Input     | 32-bit | Operand A (fixed-point or complex register value)|
| `B`       | Input     | 32-bit | Operand B; `B[4:0]` used as shift amount         |
| `alu_sel` | Input     | 5-bit  | `[4]` = mode select, `[3:0]` = operation select  |
| `result`  | Output    | 32-bit | Computed result                                  |

---

## ALU Operations

The 5-bit `alu_sel` selects between **Fixed-Point mode** (`alu_sel[4] = 0`) and **Complex Fixed-Point mode** (`alu_sel[4] = 1`).

### Fixed-Point Operations (`alu_sel[4] = 0`)

| `alu_sel[4:0]` | Mnemonic    | Description                                    |
|----------------|-------------|------------------------------------------------|
| `0_0000`       | ADD         | A + B                                          |
| `0_0001`       | SUB         | A − B                                          |
| `0_0010`       | MUL_LO      | Lower 32 bits of signed product (A × B)        |
| `0_0011`       | MUL_HI_SS   | Upper 32 bits, signed × signed                 |
| `0_0100`       | MUL_HI_UU   | Upper 32 bits, unsigned × unsigned             |
| `0_0101`       | MUL_HI_SU   | Upper 32 bits, signed × unsigned               |
| `0_0110`       | SLL         | Logical shift left — `A << B[4:0]`             |
| `0_0111`       | SRL         | Logical shift right — `A >> B[4:0]`            |
| `0_1000`       | SRA         | Arithmetic shift right (sign-extended)         |
| `0_1001`       | SLT         | Set less than (signed)                         |
| `0_1010`       | SLTU        | Set less than (unsigned)                       |
| `0_1011`       | OR          | Bitwise OR                                     |
| `0_1100`       | AND         | Bitwise AND                                    |
| `0_1101`       | XOR         | Bitwise XOR                                    |

### Complex Fixed-Point Operations (`alu_sel[4] = 1`)

| `alu_sel[4:0]` | Mnemonic | Description                                          |
|----------------|----------|------------------------------------------------------|
| `1_0000`       | CADD     | Complex add — real and imaginary parts independently |
| `1_0001`       | CSUB     | Complex subtract — real and imaginary independently  |
| `1_0110`       | SLL      | Logical shift left on full 32-bit word               |
| `1_0111`       | SRL      | Logical shift right on full 32-bit word              |

---

## Data Formats

- **32-bit Fixed-Point (Q16.16):** Signed integer part in bits `[31:16]`, fractional part in bits `[15:0]`. Range: ±32767.99998.
- **32-bit Complex Fixed-Point (Q8.8 + Q8.8):** Real part in bits `[31:16]`, imaginary part in bits `[15:0]`, each in Q8.8 format. Range: ±127.996 per component.

---

## Synthesis Results (Vivado 2022.2 — xck26)

| Metric            | Baseline | Optimized | Δ       |
|-------------------|----------|-----------|---------| 
| LUTs              | 649      | 4,271     | +558%   |
| CARRY8 primitives | 34       | 121       | +256%   |
| DSP48E2 tiles     | 12       | 0         | −100%   |
| Critical Path     | 10.317ns | 11.081ns  | +7.4%   |
| I/O Ports         | 101      | 101       | —       |

The optimized design trades DSP tile usage for full LUT-fabric implementation, improving portability to any FPGA target at the cost of a modest (~7.4%) increase in critical path delay. All 47 comparative test vectors pass with zero mismatches between the two designs.

---

## Simulation

### Prerequisites
- Any Verilog simulator: [Icarus Verilog](http://iverilog.icarus.com/), ModelSim, or Vivado Simulator

### Baseline
```bash
cd "Baseline implementation"
iverilog -o sim_baseline riscv_alu.v tb_riscv_alu.v
vvp sim_baseline
```

### Optimized
```bash
cd "Latency Optimized Design"
iverilog -o sim_opt riscv_alu_opt.v cla_adder.v csa_adder.v booth_multiplier.v wallace_multiplier.v tb_riscv_alu_opt.v
vvp sim_opt
```

---

## Synthesis (Vivado)

1. Open Vivado 2022.2 and create a new RTL project
2. Add all `.v` files from the desired design directory as design sources
3. Set the target part to `xck26-sfvc784-2LV-c`
4. Run **Synthesis** → **Implementation** as needed