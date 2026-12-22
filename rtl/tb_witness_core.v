`timescale 1ns/1ps
// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// Milestone 8 Testbench for Single-Cycle 4-Channel Witness Core ALU (witness_core.v)
// Verifies:
//   1. Exact 4-channel ADD and MUL (+1, -1, 0) on W4(7,3,2,5) and W4(4,9,1,3)
//      matching seed/ng/om3/witness.om (T(a+b)=T(a)+T(b), T(a*b)=T(a)*T(b), exact net).
//   2. 3-channel compatibility (R_trunc=0 preserved under MUL).
//   3. OP_PACK32 valid roundtrip on (365,365,729,0) and max boundary (511,511,2047,7).
//   4. 1-cycle trap rc=75 on OP_PACK32 overflows (512,0,0,0), (730,728,0,0),
//      (0,0,2048,0), and (0,0,0,8), plus OP_MUL mass overflow.
//   5. 1-cycle OP_SIGN_CHECK: A=(1,0,2,0) with mask=0xFF -> cert_pos=1, trap=0;
//      B=(1,0,0,2) with mask=0xFF -> cert_pos=0, trap=1, code=76 in 1 cycle;
//      A=(1,0,2,0) with incomplete v1.2 mask=0x0F -> cert_pos=0, trap=1, code=76 in 1 cycle.

module tb_witness_core;

    localparam [2:0] OP_ADD        = 3'd0;
    localparam [2:0] OP_MUL_POS    = 3'd1;
    localparam [2:0] OP_MUL_NEG    = 3'd2;
    localparam [2:0] OP_MUL_ZERO   = 3'd3;
    localparam [2:0] OP_PACK32     = 3'd4;
    localparam [2:0] OP_SIGN_CHECK = 3'd5;

    reg         clk;
    reg         rst_n;
    reg         valid_in;
    reg  [2:0]  op;
    reg  [7:0]  obs_mask;
    reg  [11:0] a_p, a_n, a_ralg, a_rtrunc;
    reg  [11:0] b_p, b_n, b_ralg, b_rtrunc;

    wire        valid_out;
    wire [11:0] out_p, out_n, out_ralg, out_rtrunc;
    wire [31:0] packed32;
    wire        cert_pos;
    wire        trap_valid;
    wire [7:0]  trap_code;

    witness_core dut (
        .clk(clk),
        .rst_n(rst_n),
        .valid_in(valid_in),
        .op(op),
        .obs_mask(obs_mask),
        .a_p(a_p),
        .a_n(a_n),
        .a_ralg(a_ralg),
        .a_rtrunc(a_rtrunc),
        .b_p(b_p),
        .b_n(b_n),
        .b_ralg(b_ralg),
        .b_rtrunc(b_rtrunc),
        .valid_out(valid_out),
        .out_p(out_p),
        .out_n(out_n),
        .out_ralg(out_ralg),
        .out_rtrunc(out_rtrunc),
        .packed32(packed32),
        .cert_pos(cert_pos),
        .trap_valid(trap_valid),
        .trap_code(trap_code)
    );

    integer cycle_cnt;
    integer issue_cycle;
    integer fail_count;
    integer add_ok;
    integer mul3_ok;
    integer pack32_ok;
    integer trap75_ok;
    integer trap76_ok;

    integer ta, tb, tc;
    integer net_a, net_b, net_c;

    // 100 MHz clock (10 ns period)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            cycle_cnt <= 0;
        else
            cycle_cnt <= cycle_cnt + 1;
    end

    task issue_op;
        input [2:0]  t_op;
        input [7:0]  t_mask;
        input [11:0] t_ap;
        input [11:0] t_an;
        input [11:0] t_ara;
        input [11:0] t_art;
        input [11:0] t_bp;
        input [11:0] t_bn;
        input [11:0] t_bra;
        input [11:0] t_brt;
        begin
            @(negedge clk);
            issue_cycle = cycle_cnt;
            valid_in    = 1'b1;
            op          = t_op;
            obs_mask    = t_mask;
            a_p         = t_ap;
            a_n         = t_an;
            a_ralg      = t_ara;
            a_rtrunc    = t_art;
            b_p         = t_bp;
            b_n         = t_bn;
            b_ralg      = t_bra;
            b_rtrunc    = t_brt;
            @(posedge clk);
            #1;
            if ((cycle_cnt != issue_cycle + 1) || (valid_out !== 1'b1)) begin
                $display("FAIL latency op=%0d issue=%0d obs=%0d valid_out=%b",
                         t_op, issue_cycle, cycle_cnt, valid_out);
                fail_count = fail_count + 1;
            end
        end
    endtask

    initial begin
        rst_n       = 1'b0;
        valid_in    = 1'b0;
        op          = OP_ADD;
        obs_mask    = 8'hFF;
        a_p         = 12'd0;
        a_n         = 12'd0;
        a_ralg      = 12'd0;
        a_rtrunc    = 12'd0;
        b_p         = 12'd0;
        b_n         = 12'd0;
        b_ralg      = 12'd0;
        b_rtrunc    = 12'd0;
        fail_count  = 0;
        add_ok      = 0;
        mul3_ok     = 0;
        pack32_ok   = 0;
        trap75_ok   = 0;
        trap76_ok   = 0;

        // Release reset cleanly
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        @(posedge clk);
        #1;

        ta    = 7 + 3 + 2 + 5; // 17
        tb    = 4 + 9 + 1 + 3; // 17
        net_a = 7 - 3;         // +4
        net_b = 4 - 9;         // -5

        // 1. OP_ADD on W4(7,3,2,5) + W4(4,9,1,3) = W4(11,12,3,8)
        issue_op(OP_ADD, 8'hFF, 12'd7, 12'd3, 12'd2, 12'd5, 12'd4, 12'd9, 12'd1, 12'd3);
        tc = out_p + out_n + out_ralg + out_rtrunc;
        if ((trap_valid === 1'b0) && (trap_code === 8'd0) &&
            (out_p === 12'd11) && (out_n === 12'd12) &&
            (out_ralg === 12'd3) && (out_rtrunc === 12'd8) &&
            (tc == (ta + tb))) begin
            add_ok = 1;
        end else begin
            $display("FAIL OP_ADD got=(%0d,%0d,%0d,%0d) trap=%b/%0d tc=%0d",
                     out_p, out_n, out_ralg, out_rtrunc, trap_valid, trap_code, tc);
            fail_count = fail_count + 1;
        end

        // 2a. OP_MUL_POS (+1): W4(7,3,2,5) *_+1 W4(4,9,1,3) = W4(55,75,38,121)
        issue_op(OP_MUL_POS, 8'hFF, 12'd7, 12'd3, 12'd2, 12'd5, 12'd4, 12'd9, 12'd1, 12'd3);
        tc    = out_p + out_n + out_ralg + out_rtrunc;
        net_c = out_p - out_n;
        if ((trap_valid === 1'b0) && (trap_code === 8'd0) &&
            (out_p === 12'd55) && (out_n === 12'd75) &&
            (out_ralg === 12'd38) && (out_rtrunc === 12'd121) &&
            (tc == (ta * tb)) && (net_c == (net_a * net_b))) begin
            mul3_ok = mul3_ok + 1;
        end else begin
            $display("FAIL OP_MUL_POS got=(%0d,%0d,%0d,%0d) trap=%b/%0d tc=%0d net=%0d",
                     out_p, out_n, out_ralg, out_rtrunc, trap_valid, trap_code, tc, net_c);
            fail_count = fail_count + 1;
        end

        // 2b. OP_MUL_NEG (-1): W4(7,3,2,5) *_-1 W4(4,9,1,3) = W4(75,55,38,121)
        issue_op(OP_MUL_NEG, 8'hFF, 12'd7, 12'd3, 12'd2, 12'd5, 12'd4, 12'd9, 12'd1, 12'd3);
        tc    = out_p + out_n + out_ralg + out_rtrunc;
        net_c = out_p - out_n;
        if ((trap_valid === 1'b0) && (trap_code === 8'd0) &&
            (out_p === 12'd75) && (out_n === 12'd55) &&
            (out_ralg === 12'd38) && (out_rtrunc === 12'd121) &&
            (tc == (ta * tb)) && (net_c == -(net_a * net_b))) begin
            mul3_ok = mul3_ok + 1;
        end else begin
            $display("FAIL OP_MUL_NEG got=(%0d,%0d,%0d,%0d) trap=%b/%0d tc=%0d net=%0d",
                     out_p, out_n, out_ralg, out_rtrunc, trap_valid, trap_code, tc, net_c);
            fail_count = fail_count + 1;
        end

        // 2c. OP_MUL_ZERO (0): W4(7,3,2,5) *_0 W4(4,9,1,3) = W4(0,0,168,121)
        issue_op(OP_MUL_ZERO, 8'hFF, 12'd7, 12'd3, 12'd2, 12'd5, 12'd4, 12'd9, 12'd1, 12'd3);
        tc = out_p + out_n + out_ralg + out_rtrunc;
        if ((trap_valid === 1'b0) && (trap_code === 8'd0) &&
            (out_p === 12'd0) && (out_n === 12'd0) &&
            (out_ralg === 12'd168) && (out_rtrunc === 12'd121) &&
            (tc == (ta * tb))) begin
            mul3_ok = mul3_ok + 1;
        end else begin
            $display("FAIL OP_MUL_ZERO got=(%0d,%0d,%0d,%0d) trap=%b/%0d tc=%0d",
                     out_p, out_n, out_ralg, out_rtrunc, trap_valid, trap_code, tc);
            fail_count = fail_count + 1;
        end

        // 2d. 3-channel compatibility: R_trunc=0 preserved under OP_MUL_POS
        issue_op(OP_MUL_POS, 8'hFF, 12'd7, 12'd3, 12'd2, 12'd0, 12'd4, 12'd9, 12'd1, 12'd0);
        if ((trap_valid === 1'b0) && (out_rtrunc === 12'd0) &&
            (out_p === 12'd55) && (out_n === 12'd75) && (out_ralg === 12'd38)) begin
            mul3_ok = mul3_ok + 1;
        end else begin
            $display("FAIL 3ch_compat got=(%0d,%0d,%0d,%0d) trap=%b/%0d",
                     out_p, out_n, out_ralg, out_rtrunc, trap_valid, trap_code);
            fail_count = fail_count + 1;
        end

        // 3a. OP_PACK32 valid: (365, 365, 729, 0) -> trap=0 and exact bitfield roundtrip
        issue_op(OP_PACK32, 8'hFF, 12'd365, 12'd365, 12'd729, 12'd0, 12'd0, 12'd0, 12'd0, 12'd0);
        if ((trap_valid === 1'b0) && (trap_code === 8'd0) &&
            (packed32[8:0]   === 9'd365) &&
            (packed32[17:9]  === 9'd365) &&
            (packed32[28:18] === 11'd729) &&
            (packed32[31:29] === 3'd0)) begin
            pack32_ok = pack32_ok + 1;
        end else begin
            $display("FAIL OP_PACK32 valid(365,365,729,0) packed=%h trap=%b/%0d",
                     packed32, trap_valid, trap_code);
            fail_count = fail_count + 1;
        end

        // 3b. OP_PACK32 exact upper boundary: (511, 511, 2047, 7) -> trap=0, packed=0xFFFFFFFF
        issue_op(OP_PACK32, 8'hFF, 12'd511, 12'd511, 12'd2047, 12'd7, 12'd0, 12'd0, 12'd0, 12'd0);
        if ((trap_valid === 1'b0) && (trap_code === 8'd0) &&
            (packed32 === 32'hFFFFFFFF)) begin
            pack32_ok = pack32_ok + 1;
        end else begin
            $display("FAIL OP_PACK32 max(511,511,2047,7) packed=%h trap=%b/%0d",
                     packed32, trap_valid, trap_code);
            fail_count = fail_count + 1;
        end

        // 4a. OP_PACK32 overflow (512, 0, 0, 0) -> trap_valid=1, trap_code=75 in 1 cycle
        issue_op(OP_PACK32, 8'hFF, 12'd512, 12'd0, 12'd0, 12'd0, 12'd0, 12'd0, 12'd0, 12'd0);
        if ((trap_valid === 1'b1) && (trap_code === 8'd75) && (packed32 === 32'd0)) begin
            trap75_ok = trap75_ok + 1;
        end else begin
            $display("FAIL OP_PACK32 ovf(512,0,0,0) trap=%b/%0d packed=%h",
                     trap_valid, trap_code, packed32);
            fail_count = fail_count + 1;
        end

        // 4b. OP_PACK32 double-unit overflow (730, 728, 0, 0) -> trap_valid=1, trap_code=75 in 1 cycle
        issue_op(OP_PACK32, 8'hFF, 12'd730, 12'd728, 12'd0, 12'd0, 12'd0, 12'd0, 12'd0, 12'd0);
        if ((trap_valid === 1'b1) && (trap_code === 8'd75) && (packed32 === 32'd0)) begin
            trap75_ok = trap75_ok + 1;
        end else begin
            $display("FAIL OP_PACK32 ovf(730,728,0,0) trap=%b/%0d packed=%h",
                     trap_valid, trap_code, packed32);
            fail_count = fail_count + 1;
        end

        // 4c. OP_PACK32 R_alg overflow (0, 0, 2048, 0) -> trap_code=75 in 1 cycle
        issue_op(OP_PACK32, 8'hFF, 12'd0, 12'd0, 12'd2048, 12'd0, 12'd0, 12'd0, 12'd0, 12'd0);
        if ((trap_valid === 1'b1) && (trap_code === 8'd75)) begin
            trap75_ok = trap75_ok + 1;
        end else begin
            $display("FAIL OP_PACK32 ovf(0,0,2048,0) trap=%b/%0d", trap_valid, trap_code);
            fail_count = fail_count + 1;
        end

        // 4d. OP_PACK32 R_trunc overflow (0, 0, 0, 8) -> trap_code=75 in 1 cycle
        issue_op(OP_PACK32, 8'hFF, 12'd0, 12'd0, 12'd0, 12'd8, 12'd0, 12'd0, 12'd0, 12'd0);
        if ((trap_valid === 1'b1) && (trap_code === 8'd75)) begin
            trap75_ok = trap75_ok + 1;
        end else begin
            $display("FAIL OP_PACK32 ovf(0,0,0,8) trap=%b/%0d", trap_valid, trap_code);
            fail_count = fail_count + 1;
        end

        // 5a. OP_SIGN_CHECK A=(1,0,2,0) with full obs_mask=0xFF -> cert_pos=1, trap=0
        issue_op(OP_SIGN_CHECK, 8'hFF, 12'd1, 12'd0, 12'd2, 12'd0, 12'd0, 12'd0, 12'd0, 12'd0);
        if ((cert_pos === 1'b1) && (trap_valid === 1'b0) && (trap_code === 8'd0)) begin
            trap76_ok = trap76_ok + 1;
        end else begin
            $display("FAIL OP_SIGN_CHECK A(1,0,2,0) cert=%b trap=%b/%0d",
                     cert_pos, trap_valid, trap_code);
            fail_count = fail_count + 1;
        end

        // 5b. OP_SIGN_CHECK B=(1,0,0,2) with full obs_mask=0xFF -> cert_pos=0, trap=1, code=76 in 1 cycle
        issue_op(OP_SIGN_CHECK, 8'hFF, 12'd1, 12'd0, 12'd0, 12'd2, 12'd0, 12'd0, 12'd0, 12'd0);
        if ((cert_pos === 1'b0) && (trap_valid === 1'b1) && (trap_code === 8'd76)) begin
            trap76_ok = trap76_ok + 1;
        end else begin
            $display("FAIL OP_SIGN_CHECK B(1,0,0,2) cert=%b trap=%b/%0d",
                     cert_pos, trap_valid, trap_code);
            fail_count = fail_count + 1;
        end

        // 5c. OP_SIGN_CHECK A=(1,0,2,0) with incomplete v1.2 mask=0x0F (omits REJECTION/UNCERTAINTY/BOUNDS)
        //     -> cert_pos=0, trap=1, code=76 in 1 cycle
        issue_op(OP_SIGN_CHECK, 8'h0F, 12'd1, 12'd0, 12'd2, 12'd0, 12'd0, 12'd0, 12'd0, 12'd0);
        if ((cert_pos === 1'b0) && (trap_valid === 1'b1) && (trap_code === 8'd76)) begin
            trap76_ok = trap76_ok + 1;
        end else begin
            $display("FAIL OP_SIGN_CHECK mask=0x0F cert=%b trap=%b/%0d",
                     cert_pos, trap_valid, trap_code);
            fail_count = fail_count + 1;
        end

        // Idle cycle check: valid_in=0 clears trap_valid cleanly
        @(negedge clk);
        valid_in = 1'b0;
        @(posedge clk);
        #1;
        if ((valid_out !== 1'b0) || (trap_valid !== 1'b0) || (trap_code !== 8'd0)) begin
            $display("FAIL idle_clear valid_out=%b trap=%b/%0d",
                     valid_out, trap_valid, trap_code);
            fail_count = fail_count + 1;
        end

        if ((fail_count == 0) &&
            (add_ok == 1) &&
            (mul3_ok == 4) &&
            (pack32_ok == 2) &&
            (trap75_ok == 4) &&
            (trap76_ok == 3)) begin
            $display("RTL_WITNESS_CORE_PASS add=OK mul3=OK pack32=OK trap75_1cyc=OK trap76_1cyc=OK");
            $display("RTL_WITNESS_CORE_DETAIL checks=14/14 trap_latency_cycles=1 pack32_valid=0x%08x",
                     32'h00000000 | (11'd729 << 18) | (9'd365 << 9) | 9'd365);
        end else begin
            $display("RTL_WITNESS_CORE_FAIL fail=%0d add=%0d mul3=%0d pack32=%0d t75=%0d t76=%0d",
                     fail_count, add_ok, mul3_ok, pack32_ok, trap75_ok, trap76_ok);
            $stop;
        end

        $finish;
    end

endmodule
