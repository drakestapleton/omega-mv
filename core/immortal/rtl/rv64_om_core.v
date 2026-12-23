// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// rtl/rv64_om_core.v: Clean, minimal, synthesizable open-source RV64IM single-cycle RTL core.
// Executes standard 32-bit RV64I + RV64M machine code emitted from frozen om/om_kernel.om.
// Zero vendor IP, zero behavioral file I/O in core, deterministic cycle-by-cycle datapath.

`timescale 1ns/1ps

module rv64_om_core (
    input  wire        clk,
    input  wire        rst_n,

    // Instruction memory port (32-bit little-endian instruction fetch at pc)
    output wire [63:0] imem_addr,
    input  wire [31:0] imem_rdata,

    // Data memory port (combinational little-endian load, synchronous store on posedge clk)
    output wire [63:0] dmem_addr,
    output wire [63:0] dmem_wdata,
    input  wire [63:0] dmem_rdata,
    output wire        dmem_we,
    output wire [2:0]  dmem_funct3,

    // ECALL host-service trap interface
    output wire        ecall_valid,
    output wire [63:0] ecall_a7,
    output wire [63:0] ecall_a0,
    output wire [63:0] ecall_a1,
    output wire [63:0] ecall_a2,
    output wire [63:0] ecall_a3,
    input  wire [63:0] ecall_ret_a0,
    input  wire        ecall_halt,

    // Status and observability
    output reg         halted,
    output reg         trap_illegal,
    output wire [63:0] pc_out,
    output reg  [63:0] insn_count
);

    // Standard RV64IM opcodes
    localparam [6:0] OP_LUI     = 7'b0110111;
    localparam [6:0] OP_AUIPC   = 7'b0010111;
    localparam [6:0] OP_JAL     = 7'b1101111;
    localparam [6:0] OP_JALR    = 7'b1100111;
    localparam [6:0] OP_BRANCH  = 7'b1100011;
    localparam [6:0] OP_LOAD    = 7'b0000011;
    localparam [6:0] OP_STORE   = 7'b0100011;
    localparam [6:0] OP_IMM     = 7'b0010011;
    localparam [6:0] OP_IMM32   = 7'b0011011;
    localparam [6:0] OP_REG     = 7'b0110011;
    localparam [6:0] OP_REG32   = 7'b0111011;
    localparam [6:0] OP_SYSTEM  = 7'b1110011;

    // Architectural state: PC + 32x64-bit GPRs (x0 hardwired to 0)
    reg [63:0] pc;
    reg [63:0] regs [0:31];

    assign imem_addr = pc;
    assign pc_out    = pc;

    // Instruction decode fields
    wire [31:0] insn   = imem_rdata;
    wire [6:0]  opcode = insn[6:0];
    wire [4:0]  rd     = insn[11:7];
    wire [2:0]  funct3 = insn[14:12];
    wire [4:0]  rs1    = insn[19:15];
    wire [4:0]  rs2    = insn[24:20];
    wire [6:0]  funct7 = insn[31:25];

    // Sign-extended immediates
    wire [63:0] imm_i = {{52{insn[31]}}, insn[31:20]};
    wire [63:0] imm_s = {{52{insn[31]}}, insn[31:25], insn[11:7]};
    wire [63:0] imm_b = {{51{insn[31]}}, insn[31], insn[7], insn[30:25], insn[11:8], 1'b0};
    wire [63:0] imm_u = {{32{insn[31]}}, insn[31:12], 12'b0};
    wire [63:0] imm_j = {{43{insn[31]}}, insn[31], insn[19:12], insn[20], insn[30:21], 1'b0};

    // Register file read ports (x0 always zero)
    wire [63:0] v1 = (rs1 == 5'd0) ? 64'd0 : regs[rs1];
    wire [63:0] v2 = (rs2 == 5'd0) ? 64'd0 : regs[rs2];

    wire [63:0] pc_plus4 = pc + 64'd4;

    // ECALL detection
    wire is_ecall  = (opcode == OP_SYSTEM) && (insn == 32'h00000073);
    wire is_ebreak = (opcode == OP_SYSTEM) && (insn == 32'h00100073);

    assign ecall_valid = (!halted) && is_ecall;
    assign ecall_a7    = regs[17];
    assign ecall_a0    = regs[10];
    assign ecall_a1    = regs[11];
    assign ecall_a2    = regs[12];
    assign ecall_a3    = regs[13];

    // Data memory interface
    assign dmem_addr   = (opcode == OP_STORE) ? (v1 + imm_s) : (v1 + imm_i);
    assign dmem_wdata  = v2;
    assign dmem_we     = (!halted) && (opcode == OP_STORE);
    assign dmem_funct3 = funct3;

    // Branch comparator
    reg branch_taken;
    always @(*) begin
        case (funct3)
            3'b000: branch_taken = (v1 == v2);                     // BEQ
            3'b001: branch_taken = (v1 != v2);                     // BNE
            3'b100: branch_taken = ($signed(v1) <  $signed(v2));   // BLT
            3'b101: branch_taken = ($signed(v1) >= $signed(v2));   // BGE
            3'b110: branch_taken = (v1 <  v2);                     // BLTU
            3'b111: branch_taken = (v1 >= v2);                     // BGEU
            default: branch_taken = 1'b0;
        endcase
    end

    // Load data sign/zero extender
    reg [63:0] load_val;
    always @(*) begin
        case (funct3)
            3'b000: load_val = {{56{dmem_rdata[7]}},  dmem_rdata[7:0]};   // LB
            3'b001: load_val = {{48{dmem_rdata[15]}}, dmem_rdata[15:0]};  // LH
            3'b010: load_val = {{32{dmem_rdata[31]}}, dmem_rdata[31:0]};  // LW
            3'b011: load_val = dmem_rdata;                                // LD
            3'b100: load_val = {56'd0, dmem_rdata[7:0]};                  // LBU
            3'b101: load_val = {48'd0, dmem_rdata[15:0]};                 // LHU
            3'b110: load_val = {32'd0, dmem_rdata[31:0]};                 // LWU
            default: load_val = 64'd0;
        endcase
    end

    // 64-bit ALU (RV64I + RV64M)
    wire [5:0] shamt6_imm = insn[25:20];
    wire [5:0] shamt6_reg = v2[5:0];
    wire [4:0] shamt5_imm = insn[24:20];
    wire [4:0] shamt5_reg = v2[4:0];

    wire [63:0] mul_lo = v1 * v2;
    wire [127:0] mul_uu_full = {64'd0, v1} * {64'd0, v2};
    wire [127:0] mul_ss_full = $signed({{64{v1[63]}}, v1}) * $signed({{64{v2[63]}}, v2});
    wire [127:0] mul_su_full = $signed({{64{v1[63]}}, v1}) * $signed({64'd0, v2});
    wire _unused_mul_lo = &{1'b0, mul_uu_full[63:0], mul_ss_full[63:0], mul_su_full[63:0]};

    reg [63:0] alu_imm_res;
    reg        alu_imm_bad;
    always @(*) begin
        alu_imm_res = 64'd0;
        alu_imm_bad = 1'b0;
        case (funct3)
            3'b000: alu_imm_res = v1 + imm_i;
            3'b010: alu_imm_res = ($signed(v1) < $signed(imm_i)) ? 64'd1 : 64'd0;
            3'b011: alu_imm_res = (v1 < imm_i) ? 64'd1 : 64'd0;
            3'b100: alu_imm_res = v1 ^ imm_i;
            3'b110: alu_imm_res = v1 | imm_i;
            3'b111: alu_imm_res = v1 & imm_i;
            3'b001: begin
                if (insn[31:26] == 6'b000000) alu_imm_res = v1 << shamt6_imm;
                else alu_imm_bad = 1'b1;
            end
            3'b101: begin
                if (insn[31:26] == 6'b000000) alu_imm_res = v1 >> shamt6_imm;
                else if (insn[31:26] == 6'b010000) alu_imm_res = $unsigned($signed(v1) >>> shamt6_imm);
                else alu_imm_bad = 1'b1;
            end
        endcase
    end

    reg [31:0] alu_imm32_lo;
    reg        alu_imm32_bad;
    always @(*) begin
        alu_imm32_lo  = 32'd0;
        alu_imm32_bad = 1'b0;
        case (funct3)
            3'b000: alu_imm32_lo = v1[31:0] + imm_i[31:0];
            3'b001: begin
                if (funct7 == 7'b0000000) alu_imm32_lo = v1[31:0] << shamt5_imm;
                else alu_imm32_bad = 1'b1;
            end
            3'b101: begin
                if (funct7 == 7'b0000000) alu_imm32_lo = v1[31:0] >> shamt5_imm;
                else if (funct7 == 7'b0100000) alu_imm32_lo = $unsigned($signed(v1[31:0]) >>> shamt5_imm);
                else alu_imm32_bad = 1'b1;
            end
            default: alu_imm32_bad = 1'b1;
        endcase
    end

    reg [63:0] alu_reg_res;
    reg        alu_reg_bad;
    always @(*) begin
        alu_reg_res = 64'd0;
        alu_reg_bad = 1'b0;
        if (funct7 == 7'b0000001) begin
            // RV64M multiply / divide / remainder
            case (funct3)
                3'b000: alu_reg_res = mul_lo;                             // MUL
                3'b001: alu_reg_res = mul_ss_full[127:64];                // MULH
                3'b010: alu_reg_res = mul_su_full[127:64];                // MULHSU
                3'b011: alu_reg_res = mul_uu_full[127:64];                // MULHU
                3'b100: begin                                             // DIV
                    if (v2 == 64'd0)
                        alu_reg_res = 64'hFFFF_FFFF_FFFF_FFFF;
                    else if ((v1 == 64'h8000_0000_0000_0000) && (v2 == 64'hFFFF_FFFF_FFFF_FFFF))
                        alu_reg_res = 64'h8000_0000_0000_0000;
                    else
                        alu_reg_res = $unsigned($signed(v1) / $signed(v2));
                end
                3'b101: begin                                             // DIVU
                    if (v2 == 64'd0)
                        alu_reg_res = 64'hFFFF_FFFF_FFFF_FFFF;
                    else
                        alu_reg_res = v1 / v2;
                end
                3'b110: begin                                             // REM
                    if (v2 == 64'd0)
                        alu_reg_res = v1;
                    else if ((v1 == 64'h8000_0000_0000_0000) && (v2 == 64'hFFFF_FFFF_FFFF_FFFF))
                        alu_reg_res = 64'd0;
                    else
                        alu_reg_res = $unsigned($signed(v1) % $signed(v2));
                end
                3'b111: begin                                             // REMU
                    if (v2 == 64'd0)
                        alu_reg_res = v1;
                    else
                        alu_reg_res = v1 % v2;
                end
            endcase
        end else if (funct7 == 7'b0000000) begin
            case (funct3)
                3'b000: alu_reg_res = v1 + v2;                            // ADD
                3'b001: alu_reg_res = v1 << shamt6_reg;                   // SLL
                3'b010: alu_reg_res = ($signed(v1) < $signed(v2)) ? 64'd1 : 64'd0; // SLT
                3'b011: alu_reg_res = (v1 < v2) ? 64'd1 : 64'd0;          // SLTU
                3'b100: alu_reg_res = v1 ^ v2;                            // XOR
                3'b101: alu_reg_res = v1 >> shamt6_reg;                   // SRL
                3'b110: alu_reg_res = v1 | v2;                            // OR
                3'b111: alu_reg_res = v1 & v2;                            // AND
            endcase
        end else if (funct7 == 7'b0100000) begin
            case (funct3)
                3'b000: alu_reg_res = v1 - v2;                            // SUB
                3'b101: alu_reg_res = $unsigned($signed(v1) >>> shamt6_reg); // SRA
                default: alu_reg_bad = 1'b1;
            endcase
        end else begin
            alu_reg_bad = 1'b1;
        end
    end

    reg [31:0] alu_reg32_lo;
    reg        alu_reg32_bad;
    wire [31:0] v1w = v1[31:0];
    wire [31:0] v2w = v2[31:0];
    always @(*) begin
        alu_reg32_lo  = 32'd0;
        alu_reg32_bad = 1'b0;
        if (funct7 == 7'b0000001) begin
            case (funct3)
                3'b000: alu_reg32_lo = v1w * v2w;                         // MULW
                3'b100: begin                                             // DIVW
                    if (v2w == 32'd0)
                        alu_reg32_lo = 32'hFFFF_FFFF;
                    else if ((v1w == 32'h8000_0000) && (v2w == 32'hFFFF_FFFF))
                        alu_reg32_lo = 32'h8000_0000;
                    else
                        alu_reg32_lo = $unsigned($signed(v1w) / $signed(v2w));
                end
                3'b101: alu_reg32_lo = (v2w == 32'd0) ? 32'hFFFF_FFFF : (v1w / v2w); // DIVUW
                3'b110: begin                                             // REMW
                    if (v2w == 32'd0)
                        alu_reg32_lo = v1w;
                    else if ((v1w == 32'h8000_0000) && (v2w == 32'hFFFF_FFFF))
                        alu_reg32_lo = 32'd0;
                    else
                        alu_reg32_lo = $unsigned($signed(v1w) % $signed(v2w));
                end
                3'b111: alu_reg32_lo = (v2w == 32'd0) ? v1w : (v1w % v2w); // REMUW
                default: alu_reg32_bad = 1'b1;
            endcase
        end else if (funct7 == 7'b0000000) begin
            case (funct3)
                3'b000: alu_reg32_lo = v1w + v2w;                         // ADDW
                3'b001: alu_reg32_lo = v1w << shamt5_reg;                 // SLLW
                3'b101: alu_reg32_lo = v1w >> shamt5_reg;                 // SRLW
                default: alu_reg32_bad = 1'b1;
            endcase
        end else if (funct7 == 7'b0100000) begin
            case (funct3)
                3'b000: alu_reg32_lo = v1w - v2w;                         // SUBW
                3'b101: alu_reg32_lo = $unsigned($signed(v1w) >>> shamt5_reg); // SRAW
                default: alu_reg32_bad = 1'b1;
            endcase
        end else begin
            alu_reg32_bad = 1'b1;
        end
    end

    // Next-state combinational control
    reg        wb_en;
    reg [4:0]  wb_rd;
    reg [63:0] wb_val;
    reg [63:0] next_pc;
    reg        next_halt;
    reg        next_illegal;

    always @(*) begin
        wb_en        = 1'b0;
        wb_rd        = rd;
        wb_val       = 64'd0;
        next_pc      = pc_plus4;
        next_halt    = 1'b0;
        next_illegal = 1'b0;

        case (opcode)
            OP_LUI: begin
                wb_en  = 1'b1;
                wb_val = imm_u;
            end
            OP_AUIPC: begin
                wb_en  = 1'b1;
                wb_val = pc + imm_u;
            end
            OP_JAL: begin
                wb_en   = 1'b1;
                wb_val  = pc_plus4;
                next_pc = pc + imm_j;
            end
            OP_JALR: begin
                if (funct3 == 3'b000) begin
                    wb_en   = 1'b1;
                    wb_val  = pc_plus4;
                    next_pc = (v1 + imm_i) & ~64'd1;
                end else begin
                    next_halt    = 1'b1;
                    next_illegal = 1'b1;
                end
            end
            OP_BRANCH: begin
                if ((funct3 == 3'b010) || (funct3 == 3'b011)) begin
                    next_halt    = 1'b1;
                    next_illegal = 1'b1;
                end else if (branch_taken) begin
                    next_pc = pc + imm_b;
                end
            end
            OP_LOAD: begin
                if (funct3 == 3'b111) begin
                    next_halt    = 1'b1;
                    next_illegal = 1'b1;
                end else begin
                    wb_en  = 1'b1;
                    wb_val = load_val;
                end
            end
            OP_STORE: begin
                if (funct3[2]) begin
                    next_halt    = 1'b1;
                    next_illegal = 1'b1;
                end
            end
            OP_IMM: begin
                if (alu_imm_bad) begin
                    next_halt    = 1'b1;
                    next_illegal = 1'b1;
                end else begin
                    wb_en  = 1'b1;
                    wb_val = alu_imm_res;
                end
            end
            OP_IMM32: begin
                if (alu_imm32_bad) begin
                    next_halt    = 1'b1;
                    next_illegal = 1'b1;
                end else begin
                    wb_en  = 1'b1;
                    wb_val = {{32{alu_imm32_lo[31]}}, alu_imm32_lo};
                end
            end
            OP_REG: begin
                if (alu_reg_bad) begin
                    next_halt    = 1'b1;
                    next_illegal = 1'b1;
                end else begin
                    wb_en  = 1'b1;
                    wb_val = alu_reg_res;
                end
            end
            OP_REG32: begin
                if (alu_reg32_bad) begin
                    next_halt    = 1'b1;
                    next_illegal = 1'b1;
                end else begin
                    wb_en  = 1'b1;
                    wb_val = {{32{alu_reg32_lo[31]}}, alu_reg32_lo};
                end
            end
            OP_SYSTEM: begin
                if (is_ecall) begin
                    if (ecall_halt) begin
                        next_halt = 1'b1;
                    end else begin
                        wb_en  = 1'b1;
                        wb_rd  = 5'd10; // a0 receives ECALL return value
                        wb_val = ecall_ret_a0;
                    end
                end else if (is_ebreak) begin
                    next_halt = 1'b1;
                end else begin
                    next_halt    = 1'b1;
                    next_illegal = 1'b1;
                end
            end
            default: begin
                next_halt    = 1'b1;
                next_illegal = 1'b1;
            end
        endcase
    end

    integer k;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc           <= 64'd0;
            halted       <= 1'b0;
            trap_illegal <= 1'b0;
            insn_count   <= 64'd0;
            for (k = 0; k < 32; k = k + 1) begin
                regs[k] <= 64'd0;
            end
        end else if (!halted) begin
            insn_count <= insn_count + 64'd1;
            if (next_halt) begin
                halted       <= 1'b1;
                trap_illegal <= next_illegal;
            end else begin
                pc <= next_pc;
                if (wb_en && (wb_rd != 5'd0)) begin
                    regs[wb_rd] <= wb_val;
                end
            end
        end
    end

endmodule
