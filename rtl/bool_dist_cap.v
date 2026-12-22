`timescale 1ns/1ps
// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// Milestone 6 Realization 4: Boolean Distributive Equivalence Capability
// Portable synthesizable Verilog-2001 implementation (zero vendor primitives).
//
// Core law:
//   bool_dist_lhs: (a ^ b) & m
//   bool_dist_rhs: (a & m) ^ (b & m)
// Distinguishing negative:
//   bool_dist_neg: a ^ (b & m)
//   Diverges from LHS/RHS whenever (a & ~m) != 0 (exact witness: a=1, b=0, m=0).
// Unseen structural extension (3-input nested distributive law):
//   bool_dist_nested_lhs: ((a ^ b) ^ c) & m
//   bool_dist_nested_rhs: ((a & m) ^ (b & m)) ^ (c & m)

module bool_dist_cap #(
    parameter WIDTH = 1
) (
    input  wire [WIDTH-1:0] a,
    input  wire [WIDTH-1:0] b,
    input  wire [WIDTH-1:0] c,
    input  wire [WIDTH-1:0] m,
    output wire [WIDTH-1:0] bool_dist_lhs,
    output wire [WIDTH-1:0] bool_dist_rhs,
    output wire [WIDTH-1:0] bool_dist_neg,
    output wire [WIDTH-1:0] bool_dist_nested_lhs,
    output wire [WIDTH-1:0] bool_dist_nested_rhs,
    output wire             bool_dist_eq,
    output wire             bool_dist_nested_eq,
    output wire             bool_dist_neg_diff
);

    assign bool_dist_lhs        = (a ^ b) & m;
    assign bool_dist_rhs        = (a & m) ^ (b & m);
    assign bool_dist_neg        = a ^ (b & m);
    assign bool_dist_nested_lhs = ((a ^ b) ^ c) & m;
    assign bool_dist_nested_rhs = ((a & m) ^ (b & m)) ^ (c & m);

    assign bool_dist_eq         = (bool_dist_lhs == bool_dist_rhs);
    assign bool_dist_nested_eq  = (bool_dist_nested_lhs == bool_dist_nested_rhs);
    assign bool_dist_neg_diff   = (bool_dist_neg != bool_dist_lhs);

endmodule
