// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// rtl/tb_rv64_om_core.v: Open Verilog/SystemVerilog simulation harness for rv64_om_core.
// Connects rv64_om_core to flat 2 MiB byte-addressable RAM loaded via $readmemh and
// bridges standard RISC-V ECALL host syscalls (write/read/fopen/fclose/argcnt/argread/exit).
// Compatible with both Verilator (--binary --timing) and Icarus Verilog (iverilog -g2012 + vvp).

`timescale 1ns/1ps

module tb_rv64_om_core;
    localparam integer RAM_BYTES = 2097152; // 2 MiB flat address space [0x000000 .. 0x1FFFFF]
    localparam integer MAX_STR   = 512;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #5 clk = ~clk;

    // Flat byte-addressable RAM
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

    // Instruction fetch (little-endian 32-bit word)
    wire [20:0] ia = imem_addr[20:0];
    assign imem_rdata = {
        ram[ia + 21'd3],
        ram[ia + 21'd2],
        ram[ia + 21'd1],
        ram[ia]
    };

    // Data load (little-endian up to 64-bit word)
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

    // Synchronous data store on posedge clk
    always @(posedge clk) begin
        if (rst_n && dmem_we) begin
            case (dmem_funct3)
                3'b000: begin // SB
                    ram[da] <= dmem_wdata[7:0];
                end
                3'b001: begin // SH
                    ram[da]         <= dmem_wdata[7:0];
                    ram[da + 21'd1] <= dmem_wdata[15:8];
                end
                3'b010: begin // SW
                    ram[da]         <= dmem_wdata[7:0];
                    ram[da + 21'd1] <= dmem_wdata[15:8];
                    ram[da + 21'd2] <= dmem_wdata[23:16];
                    ram[da + 21'd3] <= dmem_wdata[31:24];
                end
                3'b011: begin // SD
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

    // Host CLI arguments & open file descriptor table
    reg [8*MAX_STR-1:0] prog_path;
    reg [8*MAX_STR-1:0] stdout_path;
    reg [8*MAX_STR-1:0] meta_path;
    reg [8*MAX_STR-1:0] arg_tmp;
    reg [8*MAX_STR-1:0] arg_packed [0:7];
    reg [7:0]           arg_bytes  [0:7][0:MAX_STR-1];
    integer             arg_lens   [0:7];
    integer             argc_val;
    integer             fd_tab     [0:15];
    integer             stdout_fd;
    integer             meta_fd;
    reg [63:0]          max_cycles;
    reg [63:0]          guest_exit_code;
    reg                 has_stdout_file;
    reg                 has_meta_file;

    // Unpack right-aligned Verilog string into byte array
    task unpack_arg;
        input integer idx;
        integer p, started, out_i;
        reg [7:0] c;
        begin
            started = 0;
            out_i   = 0;
            for (p = MAX_STR - 1; p >= 0; p = p - 1) begin
                c = arg_packed[idx][p*8 +: 8];
                if ((c != 8'h00) || (started != 0)) begin
                    started = 1;
                    arg_bytes[idx][out_i] = c;
                    out_i = out_i + 1;
                end
            end
            arg_lens[idx] = out_i;
        end
    endtask

    integer i, j;
    initial begin
        for (i = 0; i < RAM_BYTES; i = i + 1) ram[i] = 8'h00;
        for (i = 0; i < 16; i = i + 1) fd_tab[i] = 0;
        for (i = 0; i < 8; i = i + 1) begin
            arg_packed[i] = {MAX_STR{8'h00}};
            arg_lens[i]   = 0;
        end

        ecall_ret_a0    = 64'd0;
        ecall_halt      = 1'b0;
        guest_exit_code = 64'd255;
        max_cycles      = 64'd50000000;
        has_stdout_file = 1'b0;
        has_meta_file   = 1'b0;
        stdout_fd       = 0;
        meta_fd         = 0;

        if (!$value$plusargs("PROG=%s", prog_path)) begin
            $display("RTL_TB_ERR missing +PROG=<image.hex>");
            $finish;
        end
        $readmemh(prog_path, ram);

        if (!$value$plusargs("MAX_CYCLES=%d", max_cycles)) max_cycles = 64'd50000000;
        if ($value$plusargs("STDOUT=%s", stdout_path)) begin
            stdout_fd = $fopen(stdout_path, "wb");
            if (stdout_fd != 0) has_stdout_file = 1'b1;
        end
        if ($value$plusargs("META=%s", meta_path)) begin
            meta_fd = $fopen(meta_path, "wb");
            if (meta_fd != 0) has_meta_file = 1'b1;
        end

        // argv[0] = "om_kernel"
        arg_packed[0] = "om_kernel";
        unpack_arg(0);
        argc_val = 1;
        if ($value$plusargs("ARG1=%s", arg_tmp)) begin arg_packed[1] = arg_tmp; unpack_arg(1); argc_val = 2; end
        if ($value$plusargs("ARG2=%s", arg_tmp)) begin arg_packed[2] = arg_tmp; unpack_arg(2); argc_val = 3; end
        if ($value$plusargs("ARG3=%s", arg_tmp)) begin arg_packed[3] = arg_tmp; unpack_arg(3); argc_val = 4; end
        if ($value$plusargs("ARG4=%s", arg_tmp)) begin arg_packed[4] = arg_tmp; unpack_arg(4); argc_val = 5; end
        if ($value$plusargs("ARG5=%s", arg_tmp)) begin arg_packed[5] = arg_tmp; unpack_arg(5); argc_val = 6; end

        // Release reset cleanly after 2 clock cycles
        rst_n = 1'b0;
        @(posedge clk);
        @(posedge clk);
        rst_n = 1'b1;
    end

    // Host ECALL service on negedge clk (clean half-cycle setup before next posedge clk)
    reg [8*MAX_STR-1:0] tmp_path;
    integer s_i, s_ch, s_fd, s_slot, s_cnt, s_idx, s_len, s_cap, s_addr;
    always @(negedge clk) begin
        ecall_halt   = 1'b0;
        ecall_ret_a0 = 64'd0;
        if (rst_n && !halted && ecall_valid) begin
            case (ecall_a7)
                64'd93: begin
                    // SYS_exit(a0)
                    guest_exit_code = ecall_a0;
                    ecall_halt      = 1'b1;
                end
                64'd64: begin
                    // SYS_write(fd=a0, buf=a1, n=a2)
                    s_fd   = ecall_a0[31:0];
                    s_addr = ecall_a1[31:0];
                    s_cnt  = ecall_a2[31:0];
                    if (s_fd == 1) begin
                        for (s_i = 0; s_i < s_cnt; s_i = s_i + 1) begin
                            if (has_stdout_file)
                                $fwrite(stdout_fd, "%c", ram[s_addr + s_i]);
                            else
                                $write("%c", ram[s_addr + s_i]);
                        end
                        ecall_ret_a0 = ecall_a2;
                    end else if ((s_fd >= 3) && (s_fd < 16) && (fd_tab[s_fd] != 0)) begin
                        for (s_i = 0; s_i < s_cnt; s_i = s_i + 1) begin
                            $fwrite(fd_tab[s_fd], "%c", ram[s_addr + s_i]);
                        end
                        ecall_ret_a0 = ecall_a2;
                    end else begin
                        ecall_ret_a0 = 64'hFFFF_FFFF_FFFF_FFF7; // -9 (EBADF)
                    end
                end
                64'd63: begin
                    // SYS_read(fd=a0, buf=a1, n=a2)
                    s_fd   = ecall_a0[31:0];
                    s_addr = ecall_a1[31:0];
                    s_cnt  = ecall_a2[31:0];
                    if ((s_fd >= 3) && (s_fd < 16) && (fd_tab[s_fd] != 0)) begin
                        s_i = 0;
                        while (s_i < s_cnt) begin
                            s_ch = $fgetc(fd_tab[s_fd]);
                            if (s_ch == -1) begin
                                s_cnt = s_i; // break on EOF
                            end else begin
                                ram[s_addr + s_i] = s_ch[7:0];
                                s_i = s_i + 1;
                            end
                        end
                        ecall_ret_a0 = {{32{1'b0}}, s_i[31:0]};
                    end else begin
                        ecall_ret_a0 = 64'hFFFF_FFFF_FFFF_FFF7; // -9
                    end
                end
                64'd57: begin
                    // SYS_close(fd=a0)
                    s_fd = ecall_a0[31:0];
                    if ((s_fd >= 3) && (s_fd < 16) && (fd_tab[s_fd] != 0)) begin
                        $fclose(fd_tab[s_fd]);
                        fd_tab[s_fd] = 0;
                        ecall_ret_a0 = 64'd0;
                    end else begin
                        ecall_ret_a0 = 64'hFFFF_FFFF_FFFF_FFF7;
                    end
                end
                64'd1001: begin
                    // SYS_om_fopen(path=a0, plen=a1, flags=a2, mode=a3)
                    s_addr = ecall_a0[31:0];
                    s_len  = ecall_a1[31:0];
                    tmp_path = {MAX_STR{8'h00}};
                    for (s_i = 0; (s_i < s_len) && (s_i < MAX_STR); s_i = s_i + 1) begin
                        tmp_path = (tmp_path << 8) | {{((MAX_STR-1)*8){1'b0}}, ram[s_addr + s_i]};
                    end
                    s_slot = -1;
                    for (s_i = 3; s_i < 16; s_i = s_i + 1) begin
                        if ((s_slot == -1) && (fd_tab[s_i] == 0)) s_slot = s_i;
                    end
                    if (s_slot == -1) begin
                        ecall_ret_a0 = 64'hFFFF_FFFF_FFFF_FFE8; // -24 (EMFILE)
                    end else begin
                        if (ecall_a2 == 64'd0)
                            s_fd = $fopen(tmp_path, "rb");
                        else
                            s_fd = $fopen(tmp_path, "wb");
                        if (s_fd == 0) begin
                            ecall_ret_a0 = 64'hFFFF_FFFF_FFFF_FFFE; // -2 (ENOENT)
                        end else begin
                            fd_tab[s_slot] = s_fd;
                            ecall_ret_a0   = {{32{1'b0}}, s_slot[31:0]};
                        end
                    end
                end
                64'd1002: begin
                    // SYS_om_argcnt()
                    ecall_ret_a0 = {{32{1'b0}}, argc_val[31:0]};
                end
                64'd1003: begin
                    // SYS_om_argread(idx=a0, buf=a1, cap=a2)
                    s_idx  = ecall_a0[31:0];
                    s_addr = ecall_a1[31:0];
                    s_cap  = ecall_a2[31:0];
                    if ((s_idx < 0) || (s_idx >= argc_val)) begin
                        ecall_ret_a0 = 64'hFFFF_FFFF_FFFF_FFFF;
                    end else if (arg_lens[s_idx] > s_cap) begin
                        ecall_ret_a0 = 64'hFFFF_FFFF_FFFF_FF97; // -105
                    end else begin
                        for (s_i = 0; s_i < arg_lens[s_idx]; s_i = s_i + 1) begin
                            ram[s_addr + s_i] = arg_bytes[s_idx][s_i];
                        end
                        ecall_ret_a0 = {{32{1'b0}}, arg_lens[s_idx][31:0]};
                    end
                end
                default: begin
                    ecall_halt      = 1'b1;
                    guest_exit_code = 64'd250;
                end
            endcase
        end
    end

    // Completion & cycle-budget watchdog
    always @(posedge clk) begin
        if (rst_n) begin
            if (halted) begin
                if (has_stdout_file) $fclose(stdout_fd);
                if (has_meta_file) begin
                    $fwrite(meta_fd, "exit_code=%0d\ninsn_count=%0d\ntrap_illegal=%0d\npc=0x%016h\n",
                            guest_exit_code, insn_count, trap_illegal, pc_out);
                    $fclose(meta_fd);
                end
                $display("RV64_RTL_DONE exit_code=%0d insn_count=%0d trap_illegal=%0d pc=0x%016h",
                         guest_exit_code, insn_count, trap_illegal, pc_out);
                $finish;
            end else if (insn_count >= max_cycles) begin
                if (has_stdout_file) $fclose(stdout_fd);
                if (has_meta_file) begin
                    $fwrite(meta_fd, "exit_code=254\ninsn_count=%0d\ntrap_illegal=0\npc=0x%016h\ntimeout=1\n",
                            insn_count, pc_out);
                    $fclose(meta_fd);
                end
                $display("RV64_RTL_TIMEOUT insn_count=%0d pc=0x%016h", insn_count, pc_out);
                $finish;
            end
        end
    end

endmodule
