`timescale 1ns/1ps
// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// Milestone A7 Formal Miter for Yosys SAT Verification of artisan_weave_ab (CAST opcode=8)
// Proves unconditionally across all 64 domain states x0, x1 in {-2, 0, 2, 4, 6, 8, 10, 12}:
//   1. Exact equivalence between artisan_weave_ab (Step A then Step B) and independent
//      2-layer ReLU neural specification equation (W3*a2 + Wskip*x) >>> 2
//   2. Exact 64/64 idempotence: T_AB(T_AB(x)) == T_AB(x)
//   3. Exact signed 8-bit CAST range enclosure: -8 <= y0 <= 0 and -8 <= y1 <= 0
//   4. Exact witnesses: (4,4) -> (-1,0) and (2,4) -> (-2,0)

module artisan_weave_ab_miter (
    input  wire signed [7:0] x0,
    input  wire signed [7:0] x1,
    output wire              equiv_spec,
    output wire              idemp_ok,
    output wire              bounds_ok,
    output wire              wit_ok,
    output wire              equiv
);

    wire signed [7:0] y0;
    wire signed [7:0] y1;
    wire signed [7:0] yy0;
    wire signed [7:0] yy1;

    artisan_weave_ab u_dut (
        .x0(x0),
        .x1(x1),
        .y0(y0),
        .y1(y1)
    );

    artisan_weave_ab u_dut2 (
        .x0(y0),
        .x1(y1),
        .y0(yy0),
        .y1(yy1)
    );

    // Independent 2-layer ReLU neural specification reference
    wire signed [10:0] x0e;
    wire signed [10:0] x1e;
    wire signed [10:0] a1_0;
    wire signed [10:0] a1_1;
    wire signed [10:0] a1_2;
    wire signed [10:0] a2_0;
    wire signed [10:0] h2_1;
    wire signed [10:0] a2_1;
    wire signed [10:0] ref_y0_s;
    wire signed [10:0] ref_y1_s;
    wire signed [10:0] ref_y0_q;
    wire signed [10:0] ref_y1_q;
    wire signed [7:0]  ref_y0;
    wire signed [7:0]  ref_y1;

    assign x0e  = {{3{x0[7]}}, x0};
    assign x1e  = {{3{x1[7]}}, x1};
    assign a1_0 = (x0e > 11'sd0) ? x0e : 11'sd0;
    assign a1_1 = (x1e > 11'sd0) ? x1e : 11'sd0;
    assign a1_2 = ((-x1e) > 11'sd0) ? (-x1e) : 11'sd0;

    assign a2_0 = a1_0 <<< 1;
    assign h2_1 = (a1_1 <<< 1) - (a1_2 <<< 1) - a1_0;
    assign a2_1 = (h2_1 > 11'sd0) ? h2_1 : 11'sd0;

    assign ref_y0_s = (x0e <<< 2) - (a2_0 <<< 1) - a2_1;
    assign ref_y1_s = (x1e <<< 2) - a2_0 - (a2_1 <<< 1);
    assign ref_y0_q = ref_y0_s >>> 2;
    assign ref_y1_q = ref_y1_s >>> 2;
    assign ref_y0   = ref_y0_q[7:0];
    assign ref_y1   = ref_y1_q[7:0];

    // Exact 64-state grid predicate: x0, x1 in {-2, 0, 2, 4, 6, 8, 10, 12}
    wire in_domain;
    assign in_domain = (x0[0] == 1'b0) && (x0 >= -8'sd2) && (x0 <= 8'sd12) &&
                       (x1[0] == 1'b0) && (x1 >= -8'sd2) && (x1 <= 8'sd12);

    wire wit44_ok;
    wire wit24_ok;
    assign wit44_ok = !((x0 == 8'sd4) && (x1 == 8'sd4)) || ((y0 == -8'sd1) && (y1 == 8'sd0));
    assign wit24_ok = !((x0 == 8'sd2) && (x1 == 8'sd4)) || ((y0 == -8'sd2) && (y1 == 8'sd0));

    assign equiv_spec = (!in_domain) || ((y0 == ref_y0) && (y1 == ref_y1));
    assign idemp_ok   = (!in_domain) || ((yy0 == y0) && (yy1 == y1));
    assign bounds_ok  = (!in_domain) || ((y0 >= -8'sd8) && (y0 <= 8'sd0) && (y1 >= -8'sd8) && (y1 <= 8'sd0));
    assign wit_ok     = wit44_ok && wit24_ok;
    assign equiv      = equiv_spec && idemp_ok && bounds_ok && wit_ok;

endmodule
