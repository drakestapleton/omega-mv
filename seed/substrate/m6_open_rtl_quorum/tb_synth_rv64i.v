// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// tb_synth_rv64i.v: Pure port-level black-box simulation testbench for the
// Yosys-synthesized netlist of unmodified omega-immortal/rtl/rv64_om_core.v.
// Uses zero hierarchical peeks into u_core internals; places a 2-instruction
// RV64I boot trampoline at pc=0x0000 (lui sp, 0x100; jal x0, 0x74 -> 0x78)
// and bridges Linux RV64I ECALLs {read=63, write=64, exit=93}.

`timescale 1ns/1ps

module tb_synth_rv64i;
    localparam integer RAM_BYTES = 2097152;
    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

    reg [7:0] ram [0:RAM_BYTES-1];
    integer in_fd, out_fd, bin_fd;
    integer i, k, n, ch, cyc, exit_code;
    reg [2047:0] bin_p, in_p, out_p;

    wire [63:0] imem_addr, dmem_addr, dmem_wdata, dmem_rdata;
    wire [31:0] imem_rdata;
    wire        dmem_we, ecall_valid, halted, trap_illegal;
    wire [2:0]  dmem_funct3;
    wire [63:0] ecall_a7, ecall_a0, ecall_a1, ecall_a2, ecall_a3;
    reg  [63:0] ecall_ret_a0 = 64'd0;
    reg         ecall_halt = 1'b0;
    wire [63:0] pc_out, insn_count;

    wire [20:0] ia = imem_addr[20:0];
    wire [20:0] da = dmem_addr[20:0];
    assign imem_rdata = {ram[ia + 21'd3], ram[ia + 21'd2], ram[ia + 21'd1], ram[ia]};
    assign dmem_rdata = {ram[da + 21'd7], ram[da + 21'd6], ram[da + 21'd5], ram[da + 21'd4],
                         ram[da + 21'd3], ram[da + 21'd2], ram[da + 21'd1], ram[da]};

    always @(posedge clk) begin
        if (rst_n && dmem_we) begin
            case (dmem_funct3)
                3'b000: ram[da] <= dmem_wdata[7:0];
                3'b001: begin ram[da] <= dmem_wdata[7:0]; ram[da + 21'd1] <= dmem_wdata[15:8]; end
                3'b010: begin
                    ram[da] <= dmem_wdata[7:0]; ram[da + 21'd1] <= dmem_wdata[15:8];
                    ram[da + 21'd2] <= dmem_wdata[23:16]; ram[da + 21'd3] <= dmem_wdata[31:24];
                end
                3'b011: for (k = 0; k < 8; k = k + 1) ram[da + k] <= dmem_wdata[k*8 +: 8];
                default: ;
            endcase
        end
    end

    rv64_om_core u_core (
        .clk(clk), .rst_n(rst_n),
        .imem_addr(imem_addr), .imem_rdata(imem_rdata),
        .dmem_addr(dmem_addr), .dmem_wdata(dmem_wdata),
        .dmem_rdata(dmem_rdata), .dmem_we(dmem_we), .dmem_funct3(dmem_funct3),
        .ecall_valid(ecall_valid), .ecall_a7(ecall_a7),
        .ecall_a0(ecall_a0), .ecall_a1(ecall_a1), .ecall_a2(ecall_a2), .ecall_a3(ecall_a3),
        .ecall_ret_a0(ecall_ret_a0), .ecall_halt(ecall_halt),
        .halted(halted), .trap_illegal(trap_illegal),
        .pc_out(pc_out), .insn_count(insn_count)
    );

    initial begin
        if (!$value$plusargs("BIN=%s", bin_p)) begin $display("ERR missing +BIN"); $fatal; end
        if (!$value$plusargs("IN=%s", in_p)) begin $display("ERR missing +IN"); $fatal; end
        if (!$value$plusargs("OUT=%s", out_p)) begin $display("ERR missing +OUT"); $fatal; end
        for (i = 0; i < RAM_BYTES; i = i + 1) ram[i] = 8'd0;
        bin_fd = $fopen(bin_p, "rb");
        if (bin_fd == 0) begin $display("ERR open BIN"); $fatal; end
        i = 0;
        begin : bin_load
            while (i < 65536) begin
                ch = $fgetc(bin_fd);
                if (ch == -1) disable bin_load;
                ram[i] = ch[7:0];
                i = i + 1;
            end
        end
        $fclose(bin_fd);
        in_fd = $fopen(in_p, "rb");
        if (in_fd == 0) begin $display("ERR open IN"); $fatal; end
        out_fd = $fopen(out_p, "wb");
        if (out_fd == 0) begin $display("ERR open OUT"); $fatal; end

        // 2-insn RV64I boot trampoline at pc=0x0000 (ELF magic bytes, never read by seed0_rv64i):
        //   0x00: lui x2, 0x500          (0x00500137 -> sp = 0x00500000)
        //   0x04: jal x0, 0x74           (0x0740006f -> pc = 0x00000078)
        ram[0] = 8'h37; ram[1] = 8'h01; ram[2] = 8'h50; ram[3] = 8'h00;
        ram[4] = 8'h6f; ram[5] = 8'h00; ram[6] = 8'h40; ram[7] = 8'h07;

        exit_code = -1;
        @(negedge clk);
        rst_n = 1'b1;

        for (cyc = 0; cyc < 200000; cyc = cyc + 1) begin
            @(negedge clk);
            ecall_halt = 1'b0;
            ecall_ret_a0 = 64'd0;
            if (ecall_valid) begin
                if (ecall_a7 == 64'd63) begin
                    n = 0;
                    begin : read_loop
                        while (n < ecall_a2[31:0]) begin
                            ch = $fgetc(in_fd);
                            if (ch == -1) disable read_loop;
                            ram[ecall_a1[20:0] + n] = ch[7:0];
                            n = n + 1;
                        end
                    end
                    ecall_ret_a0 = {{32{1'b0}}, n[31:0]};
                end else if (ecall_a7 == 64'd64) begin
                    for (i = 0; i < ecall_a2[31:0]; i = i + 1)
                        $fwrite(out_fd, "%c", ram[ecall_a1[20:0] + i]);
                    ecall_ret_a0 = ecall_a2;
                end else if (ecall_a7 == 64'd93) begin
                    exit_code = ecall_a0[31:0];
                    ecall_halt = 1'b1;
                end else begin
                    $display("ERR unknown ecall a7=%0d", ecall_a7);
                    $fatal;
                end
            end
            if (trap_illegal) begin
                $display("SYNTH_TRAP_ILLEGAL cyc=%0d pc=0x%h insns=%0d", cyc, pc_out, insn_count);
                $fclose(in_fd); $fclose(out_fd);
                $fatal;
            end
            if (halted) begin
                $display("SYNTH_RV64I_DONE exit=%0d cycles=%0d insns=%0d trap_illegal=%0d",
                         exit_code, cyc, insn_count, trap_illegal);
                $fclose(in_fd); $fclose(out_fd);
                $finish;
            end
        end
        $display("ERR timeout cycles=%0d", cyc);
        $fclose(in_fd); $fclose(out_fd);
        $fatal;
    end
endmodule
