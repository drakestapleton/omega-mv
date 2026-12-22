`timescale 1ns/1ps
// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// Exhaustive 1-bit + unseen 8-bit + nested 3-input + distinguishing negative testbench
// for Milestone 6 Realization 4 (bool_dist_cap.v).

module tb_bool_dist_cap;

    // 1-bit DUT signals
    reg        a1, b1, c1, m1;
    wire       y_lhs1, y_rhs1, y_neg1;
    wire       y_nested_lhs1, y_nested_rhs1;
    wire       eq_dist1, eq_nested1, neg_diff1;

    // 8-bit DUT signals
    reg  [7:0] a8, b8, c8, m8;
    wire [7:0] y_lhs8, y_rhs8, y_neg8;
    wire [7:0] y_nested_lhs8, y_nested_rhs8;
    wire       eq_dist8, eq_nested8, neg_diff8;

    bool_dist_cap #(
        .WIDTH(1)
    ) dut_1bit (
        .a(a1),
        .b(b1),
        .c(c1),
        .m(m1),
        .bool_dist_lhs(y_lhs1),
        .bool_dist_rhs(y_rhs1),
        .bool_dist_neg(y_neg1),
        .bool_dist_nested_lhs(y_nested_lhs1),
        .bool_dist_nested_rhs(y_nested_rhs1),
        .bool_dist_eq(eq_dist1),
        .bool_dist_nested_eq(eq_nested1),
        .bool_dist_neg_diff(neg_diff1)
    );

    bool_dist_cap #(
        .WIDTH(8)
    ) dut_8bit (
        .a(a8),
        .b(b8),
        .c(c8),
        .m(m8),
        .bool_dist_lhs(y_lhs8),
        .bool_dist_rhs(y_rhs8),
        .bool_dist_neg(y_neg8),
        .bool_dist_nested_lhs(y_nested_lhs8),
        .bool_dist_nested_rhs(y_nested_rhs8),
        .bool_dist_eq(eq_dist8),
        .bool_dist_nested_eq(eq_nested8),
        .bool_dist_neg_diff(neg_diff8)
    );

    integer i;
    integer finite_pass;
    integer unseen_pass;
    integer nested_pass;
    integer neg_1bit_witness_ok;
    integer neg_1bit_diff_count;
    integer neg_8bit_diff_count;
    integer fail_count;

    initial begin
        a1 = 1'b0;
        b1 = 1'b0;
        c1 = 1'b0;
        m1 = 1'b0;
        a8 = 8'h00;
        b8 = 8'h00;
        c8 = 8'h00;
        m8 = 8'h00;

        finite_pass         = 0;
        unseen_pass         = 0;
        nested_pass         = 0;
        neg_1bit_witness_ok = 0;
        neg_1bit_diff_count = 0;
        neg_8bit_diff_count = 0;
        fail_count          = 0;

        // 1. Exhaustive 1-bit finite-domain verification (8/8)
        for (i = 0; i < 8; i = i + 1) begin
            a1 = i[2];
            b1 = i[1];
            m1 = i[0];
            c1 = 1'b0;
            #1;
            if ((y_lhs1 === y_rhs1) && (eq_dist1 === 1'b1)) begin
                finite_pass = finite_pass + 1;
            end else begin
                $display("FAIL finite_1bit a=%b b=%b m=%b lhs=%b rhs=%b eq=%b",
                         a1, b1, m1, y_lhs1, y_rhs1, eq_dist1);
                fail_count = fail_count + 1;
            end

            if ((y_neg1 !== y_lhs1) && (neg_diff1 === 1'b1)) begin
                neg_1bit_diff_count = neg_1bit_diff_count + 1;
            end

            // Exact distinguishing negative witness: a=1, b=0, m=0
            if (a1 === 1'b1 && b1 === 1'b0 && m1 === 1'b0) begin
                if ((y_lhs1 === 1'b0) && (y_rhs1 === 1'b0) &&
                    (y_neg1 === 1'b1) && (neg_diff1 === 1'b1)) begin
                    neg_1bit_witness_ok = 1;
                end else begin
                    $display("FAIL neg_witness a=1 b=0 m=0 lhs=%b rhs=%b neg=%b diff=%b",
                             y_lhs1, y_rhs1, y_neg1, neg_diff1);
                    fail_count = fail_count + 1;
                end
            end
        end

        // 2. Unseen 8-bit vector evaluation (256/256)
        for (i = 0; i < 256; i = i + 1) begin
            a8 = i[7:0];
            b8 = (i[7:0] ^ 8'hA5) + 8'h37;
            m8 = {i[6:0], i[7]} ^ 8'h5A;
            c8 = ~i[7:0];
            #1;
            if ((y_lhs8 === y_rhs8) && (eq_dist8 === 1'b1) &&
                (y_nested_lhs8 === y_nested_rhs8) && (eq_nested8 === 1'b1)) begin
                unseen_pass = unseen_pass + 1;
            end else begin
                $display("FAIL unseen_8bit idx=%0d a=%h b=%h c=%h m=%h lhs=%h rhs=%h",
                         i, a8, b8, c8, m8, y_lhs8, y_rhs8);
                fail_count = fail_count + 1;
            end

            if ((y_neg8 ^ y_lhs8) !== (a8 & ~m8)) begin
                $display("FAIL neg_8bit_char idx=%0d a=%h m=%h lhs=%h neg=%h",
                         i, a8, m8, y_lhs8, y_neg8);
                fail_count = fail_count + 1;
            end
            if ((y_neg8 !== y_lhs8) && (neg_diff8 === 1'b1)) begin
                neg_8bit_diff_count = neg_8bit_diff_count + 1;
            end
        end

        // 3. Unseen nested 3-input distributive evaluation (all 16/16 1-bit combinations)
        for (i = 0; i < 16; i = i + 1) begin
            a1 = i[3];
            b1 = i[2];
            c1 = i[1];
            m1 = i[0];
            #1;
            if ((y_nested_lhs1 === y_nested_rhs1) && (eq_nested1 === 1'b1)) begin
                nested_pass = nested_pass + 1;
            end else begin
                $display("FAIL nested_1bit a=%b b=%b c=%b m=%b nlhs=%b nrhs=%b eq=%b",
                         a1, b1, c1, m1, y_nested_lhs1, y_nested_rhs1, eq_nested1);
                fail_count = fail_count + 1;
            end
        end

        if ((fail_count == 0) &&
            (finite_pass == 8) &&
            (unseen_pass == 256) &&
            (nested_pass == 16) &&
            (neg_1bit_witness_ok == 1) &&
            (neg_1bit_diff_count == 2) &&
            (neg_8bit_diff_count > 0)) begin
            $display("RTL_BOOL_DIST_PASS finite_1bit=%0d/8 unseen_8bit=%0d/256 nested=%0d/16 neg_rejected=1",
                     finite_pass, unseen_pass, nested_pass);
            $display("RTL_BOOL_DIST_NEG_DETAIL witness_1bit=(a=1,b=0,m=0:lhs=0,neg=1) diff_1bit=%0d/8 diff_8bit=%0d/256",
                     neg_1bit_diff_count, neg_8bit_diff_count);
        end else begin
            $display("RTL_BOOL_DIST_FAIL fail_count=%0d finite=%0d unseen=%0d nested=%0d neg_wit=%0d neg1=%0d neg8=%0d",
                     fail_count, finite_pass, unseen_pass, nested_pass,
                     neg_1bit_witness_ok, neg_1bit_diff_count, neg_8bit_diff_count);
            $stop;
        end

        $finish;
    end

endmodule
