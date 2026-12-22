// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// tb_seed_rv64i.v: Open-Verilog simulation harness instantiating unmodified
// omega-immortal/rtl/rv64_om_core.v to execute the native RV64I ELF64 cold-birth
// seed (seed0_rv64i.bin) with stdin/stdout/exit ECALL bridging (63/64/93).
// Compatible with Icarus Verilog (iverilog -g2012 + vvp) and Yosys gate-level netlists.

`timescale 1ns/1ps

module tb_seed_rv64i;
    localparam integer RAM_BYTES = 2097152; // 2 MiB flat RAM (mapped via addr[20:0])
    localparam integer MAX_STR   = 512;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

    reg [7:0] ram [0:RAM_BYTES-1];

    wire [63:0] imem_addr;
    wire [31:0] imem_rdata;
    wire [63:0] dmem_addr;
    wire [63:0] dmem_wdata;
    wire [63:0] dmem_rdata;
    wire        dmem_we;
    wire [2:0]  dmem_funct3;

    wire        ecall_valid;
    wire [63:0] ecall_a7;
    wire [63:0] ecall_a0;
    wire [63:0] ecall_a1;
    wire [63:0] ecall_a2;
    wire [63:0] ecall_a3;
    reg  [63:0] ecall_ret_a0;
    reg         ecall_halt;

    wire        halted;
    wire        trap_illegal;
    wire [63:0] pc_out;
    wire [63:0] insn_count;

    wire [20:0] ia = imem_addr[20:0];
    assign imem_rdata = {
        ram[ia + 21'd3],
        ram[ia + 21'd2],
        ram[ia + 21'd1],
        ram[ia]
    };

    wire [20:0] da = dmem_addr[20:0];
    assign dmem_rdata = {
        ram[da + 21'd7],
        ram[da + 21'd6],
        ram[da + 21'd5],
        ram[da + 21'd4],
        ram[da + 21'd3],
        ram[da + 21'd2],
        ram[da + 21'd1],
        ram[da]
    };

    always @(posedge clk) begin
        if (rst_n && dmem_we) begin
            case (dmem_funct3)
                3'b000: ram[da] <= dmem_wdata[7:0];
                3'b001: begin
                    ram[da]         <= dmem_wdata[7:0];
                    ram[da + 21'd1] <= dmem_wdata[15:8];
                end
                3'b010: begin
                    ram[da]         <= dmem_wdata[7:0];
                    ram[da + 21'd1] <= dmem_wdata[15:8];
                    ram[da + 21'd2] <= dmem_wdata[23:16];
                    ram[da + 21'd3] <= dmem_wdata[31:24];
                end
                3'b011: begin
                    ram[da]         <= dmem_wdata[7:0];
                    ram[da + 21'd1] <= dmem_wdata[15:8];
                    ram[da + 21'd2] <= dmem_wdata[23:16];
                    ram[da + 21'd3] <= dmem_wdata[31:24];
                    ram[da + 21'd4] <= dmem_wdata[39:32];
                    ram[da + 21'd5] <= dmem_wdata[47:40];
                    ram[da + 21'd6] <= dmem_wdata[55:48];
                    ram[da + 21'd7] <= dmem_wdata[63:56];
                end
                default: ;
            endcase
        end
    end

    rv64_om_core u_core (
        .clk          (clk),
        .rst_n        (rst_n),
        .imem_addr    (imem_addr),
        .imem_rdata   (imem_rdata),
        .dmem_addr    (dmem_addr),
        .dmem_wdata   (dmem_wdata),
        .dmem_rdata   (dmem_rdata),
        .dmem_we      (dmem_we),
        .dmem_funct3  (dmem_funct3),
        .ecall_valid  (ecall_valid),
        .ecall_a7     (ecall_a7),
        .ecall_a0     (ecall_a0),
        .ecall_a1     (ecall_a1),
        .ecall_a2     (ecall_a2),
        .ecall_a3     (ecall_a3),
        .ecall_ret_a0 (ecall_ret_a0),
        .ecall_halt   (ecall_halt),
        .halted       (halted),
        .trap_illegal (trap_illegal),
        .pc_out       (pc_out),
        .insn_count   (insn_count)
    );

    reg [8*MAX_STR-1:0] bin_path;
    reg [8*MAX_STR-1:0] in_path;
    reg [8*MAX_STR-1:0] out_path;
    integer bin_fd, in_fd, out_fd;
    integer i, ch, rd_cnt, s_i, s_addr;
    reg [63:0] max_cycles;
    reg [63:0] guest_exit_code;

    initial begin
        for (i = 0; i < RAM_BYTES; i = i + 1) ram[i] = 8'h00;
        ecall_ret_a0    = 64'd0;
        ecall_halt      = 1'b0;
        guest_exit_code = 64'd255;
        max_cycles      = 64'd2000000;

        if (!$value$plusargs("BIN=%s", bin_path)) begin
            $display("RTL_SEED_ERR missing +BIN=");
            $finish;
        end
        if (!$value$plusargs("IN=%s", in_path)) begin
            $display("RTL_SEED_ERR missing +IN=");
            $finish;
        end
        if (!$value$plusargs("OUT=%s", out_path)) begin
            $display("RTL_SEED_ERR missing +OUT=");
            $finish;
        end
        if (!$value$plusargs("MAX_CYCLES=%d", max_cycles)) max_cycles = 64'd2000000;

        bin_fd = $fopen(bin_path, "rb");
        if (bin_fd == 0) begin
            $display("RTL_SEED_ERR cannot open BIN");
            $finish;
        end
        rd_cnt = 0;
        while (!$feof(bin_fd) && rd_cnt < 65536) begin
            ch = $fgetc(bin_fd);
            if (ch != -1) begin
                ram[rd_cnt] = ch[7:0];
                rd_cnt = rd_cnt + 1;
            end
        end
        $fclose(bin_fd);

        in_fd  = $fopen(in_path, "rb");
        out_fd = $fopen(out_path, "wb");
        if (in_fd == 0 || out_fd == 0) begin
            $display("RTL_SEED_ERR cannot open IN/OUT");
            $finish;
        end

        rst_n = 1'b0;
        @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        // Set initial architectural PC = e_entry (0x400078 -> low 21b 0x78) and SP = 0x500000
        u_core.pc      = 64'h0000_0000_0040_0078;
        u_core.regs[2] = 64'h0000_0000_0050_0000;
    end

    always @(negedge clk) begin
        ecall_halt   = 1'b0;
        ecall_ret_a0 = 64'd0;
        if (rst_n && !halted && ecall_valid) begin
            case (ecall_a7)
                64'd63: begin // SYS_read(fd=0)
                    if (ecall_a0 == 64'd0) begin
                        s_addr = ecall_a1[20:0];
                        s_i = 0;
                        begin : read_loop
                            while (s_i < ecall_a2[31:0]) begin
                                ch = $fgetc(in_fd);
                                if (ch == -1) begin
                                    disable read_loop;
                                end else begin
                                    ram[s_addr + s_i] = ch[7:0];
                                    s_i = s_i + 1;
                                end
                            end
                        end
                        ecall_ret_a0 = {{32{1'b0}}, s_i[31:0]};
                    end else begin
                        ecall_ret_a0 = 64'hFFFF_FFFF_FFFF_FFF7;
                    end
                end
                64'd64: begin // SYS_write(fd=1)
                    if (ecall_a0 == 64'd1) begin
                        s_addr = ecall_a1[20:0];
                        for (s_i = 0; s_i < ecall_a2[31:0]; s_i = s_i + 1) begin
                            $fwrite(out_fd, "%c", ram[s_addr + s_i]);
                        end
                        ecall_ret_a0 = ecall_a2;
                    end else begin
                        ecall_ret_a0 = 64'hFFFF_FFFF_FFFF_FFF7;
                    end
                end
                64'd93: begin // SYS_exit
                    guest_exit_code = ecall_a0;
                    ecall_halt      = 1'b1;
                end
                default: begin
                    guest_exit_code = 64'd99;
                    ecall_halt      = 1'b1;
                end
            endcase
        end
    end

    always @(posedge clk) begin
        if (rst_n) begin
            if (halted) begin
                $fclose(in_fd);
                $fclose(out_fd);
                $display("RTL_SEED_DONE exit=%0d trap=%0d cycles=%0d pc=0x%0h",
                    guest_exit_code, trap_illegal, insn_count, pc_out);
                $finish;
            end else if (insn_count >= max_cycles) begin
                $fclose(in_fd);
                $fclose(out_fd);
                $display("RTL_SEED_TIMEOUT cycles=%0d pc=0x%0h", insn_count, pc_out);
                $finish;
            end
        end
    end
endmodule
