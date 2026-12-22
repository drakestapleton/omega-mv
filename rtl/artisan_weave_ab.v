`timescale 1ns/1ps
// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// Milestone A7 Realization 3: Open Verilog RTL for Artisan Sequential Weave T_AB (CAST opcode=8)
// Synthesizable combinational Verilog-2001 (zero vendor primitives).
// Implements T_AB(x0, x1) = B(A(x0, x1)) purely in signed 8-bit arithmetic over the 64-state domain
// x0, x1 in {-2, 0, 2, 4, 6, 8, 10, 12} (every intermediate stays inside [-48, 24] subseteq [-128, 127]).

module artisan_weave_ab (
    input  wire signed [7:0] x0,
    input  wire signed [7:0] x1,
    output wire signed [7:0] y0,
    output wire signed [7:0] y1
);

    wire signed [7:0] ha;
    wire signed [7:0] a0;
    wire signed [7:0] a1;
    wire signed [7:0] hb;

    // Step A: ha = ReLU(2*x0), a0 = x0 + ((-2*ha) >>> 2), a1 = x1 + ((-1*ha) >>> 2)
    assign ha = (x0 > 8'sd0) ? (x0 <<< 1) : 8'sd0;
    assign a0 = x0 + ((- (ha <<< 1)) >>> 2);
    assign a1 = x1 + ((- ha) >>> 2);

    // Step B: hb = ReLU(2*a1), y0 = a0 + ((-1*hb) >>> 2), y1 = a1 + ((-2*hb) >>> 2)
    assign hb = (a1 > 8'sd0) ? (a1 <<< 1) : 8'sd0;
    assign y0 = a0 + ((- hb) >>> 2);
    assign y1 = a1 + ((- (hb <<< 1)) >>> 2);

endmodule
