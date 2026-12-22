`timescale 1ns/1ps
// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// Milestone A7 Negative Control RTL: 1-gate sign mutation on lane 0 (+hb >>> 2 instead of -hb >>> 2).
// Yosys SAT MUST detect the mismatch against artisan_weave_ab and emit a concrete counterexample (FAIL).

module artisan_weave_ab_neg (
    input  wire signed [7:0] x0,
    input  wire signed [7:0] x1,
    output wire signed [7:0] y0,
    output wire signed [7:0] y1
);

    wire signed [7:0] ha;
    wire signed [7:0] a0;
    wire signed [7:0] a1;
    wire signed [7:0] hb;

    assign ha = (x0 > 8'sd0) ? (x0 <<< 1) : 8'sd0;
    assign a0 = x0 + ((- (ha <<< 1)) >>> 2);
    assign a1 = x1 + ((- ha) >>> 2);

    // Deliberate 1-gate mutation: wrong sign (+hb >>> 2 instead of -hb >>> 2) on lane 0
    assign hb = (a1 > 8'sd0) ? (a1 <<< 1) : 8'sd0;
    assign y0 = a0 + (hb >>> 2);
    assign y1 = a1 + ((- (hb <<< 1)) >>> 2);

endmodule

module artisan_weave_ab_neg_miter (
    input  wire signed [7:0] x0,
    input  wire signed [7:0] x1,
    output wire              equiv
);

    wire signed [7:0] ref_y0;
    wire signed [7:0] ref_y1;
    wire signed [7:0] bad_y0;
    wire signed [7:0] bad_y1;

    artisan_weave_ab u_ref (
        .x0(x0),
        .x1(x1),
        .y0(ref_y0),
        .y1(ref_y1)
    );

    artisan_weave_ab_neg u_bad (
        .x0(x0),
        .x1(x1),
        .y0(bad_y0),
        .y1(bad_y1)
    );

    wire in_domain;
    assign in_domain = (x0[0] == 1'b0) && (x0 >= -8'sd2) && (x0 <= 8'sd12) &&
                       (x1[0] == 1'b0) && (x1 >= -8'sd2) && (x1 <= 8'sd12);

    assign equiv = (!in_domain) || ((bad_y0 == ref_y0) && (bad_y1 == ref_y1));

endmodule
