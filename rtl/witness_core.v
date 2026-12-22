`timescale 1ns/1ps
// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// Milestone 8: Single-Cycle 4-Channel Witness Core ALU (Open Verilog-2001 RTL)
//
// Implements W4 = (P, N, R_alg, R_trunc) with 12-bit unsigned channels,
// single-cycle registered execution, 32-bit packed (9/9/11/3) overflow trap (rc=75),
// and 8-bit ObserverMask sign-certification guard (rc=76).
//
// Multiplication uses 6 exact 6x6->12-bit unsigned multipliers with total-mass
// overflow guard (T(a) <= 63 and T(b) <= 63 => T(a)*T(b) <= 3969 < 4096; any
// larger operand triggers a 1-cycle trap rc=75 rather than silent wraparound):
//   p_same      = p1*p2 + n1*n2
//   p_cross     = p1*n2 + n1*p2
//   m_ll        = p_same + p_cross = (p1+n1)*(p2+n2)
//   m_ee        = e1 * e2
//   m_tt        = t1 * t2
//   r_alg(+-1)  = m_ee - m_ll
//   r_alg(0)    = m_ee
//   r_trunc     = m_tt - m_ee = e1*rt2 + e2*rt1 + rt1*rt2

module witness_core (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        valid_in,
    input  wire [2:0]  op,
    input  wire [7:0]  obs_mask,
    input  wire [11:0] a_p,
    input  wire [11:0] a_n,
    input  wire [11:0] a_ralg,
    input  wire [11:0] a_rtrunc,
    input  wire [11:0] b_p,
    input  wire [11:0] b_n,
    input  wire [11:0] b_ralg,
    input  wire [11:0] b_rtrunc,
    output reg         valid_out,
    output reg  [11:0] out_p,
    output reg  [11:0] out_n,
    output reg  [11:0] out_ralg,
    output reg  [11:0] out_rtrunc,
    output reg  [31:0] packed32,
    output reg         cert_pos,
    output reg         trap_valid,
    output reg  [7:0]  trap_code
);

    localparam [2:0] OP_ADD        = 3'd0;
    localparam [2:0] OP_MUL_POS    = 3'd1;
    localparam [2:0] OP_MUL_NEG    = 3'd2;
    localparam [2:0] OP_MUL_ZERO   = 3'd3;
    localparam [2:0] OP_PACK32     = 3'd4;
    localparam [2:0] OP_SIGN_CHECK = 3'd5;

    localparam [7:0] TRAP_NONE     = 8'd0;
    localparam [7:0] TRAP_PACK_OVF = 8'd75;
    localparam [7:0] TRAP_OBS_SIGN = 8'd76;

    // 8-bit ObserverMask required bits for sign certification:
    // NET(0x01) | REJECTION(0x10) | UNCERTAINTY(0x20) | BOUNDS(0x80) = 0xB1 (177)
    localparam [7:0] OBS_SIGN_REQ  = 8'hB1;

    // 4-channel addition sums with 12-bit overflow detection
    wire [12:0] add_p_full      = {1'b0, a_p}      + {1'b0, b_p};
    wire [12:0] add_n_full      = {1'b0, a_n}      + {1'b0, b_n};
    wire [12:0] add_ralg_full   = {1'b0, a_ralg}   + {1'b0, b_ralg};
    wire [12:0] add_rtrunc_full = {1'b0, a_rtrunc} + {1'b0, b_rtrunc};
    wire        add_ovf         = add_p_full[12] | add_n_full[12] |
                                  add_ralg_full[12] | add_rtrunc_full[12];

    // Total mass and exact mass for W4 multiplication + overflow guard (T <= 63)
    wire [13:0] e1_full = {2'b00, a_p} + {2'b00, a_n} + {2'b00, a_ralg};
    wire [13:0] e2_full = {2'b00, b_p} + {2'b00, b_n} + {2'b00, b_ralg};
    wire [13:0] t1_full = e1_full + {2'b00, a_rtrunc};
    wire [13:0] t2_full = e2_full + {2'b00, b_rtrunc};
    wire        mul_ovf = (|t1_full[13:6]) | (|t2_full[13:6]) |
                          (|e1_full[13:6]) | (|e2_full[13:6]);

    // 6 exact 6x6->12-bit unsigned multipliers
    wire [11:0] prod_pp = {6'd0, a_p[5:0]} * {6'd0, b_p[5:0]};
    wire [11:0] prod_nn = {6'd0, a_n[5:0]} * {6'd0, b_n[5:0]};
    wire [11:0] prod_pn = {6'd0, a_p[5:0]} * {6'd0, b_n[5:0]};
    wire [11:0] prod_np = {6'd0, a_n[5:0]} * {6'd0, b_p[5:0]};
    wire [11:0] m_ee    = {6'd0, e1_full[5:0]} * {6'd0, e2_full[5:0]};
    wire [11:0] m_tt    = {6'd0, t1_full[5:0]} * {6'd0, t2_full[5:0]};

    wire [11:0] mul_p_same   = prod_pp + prod_nn;
    wire [11:0] mul_p_cross  = prod_pn + prod_np;
    wire [11:0] m_ll         = mul_p_same + mul_p_cross;
    wire [11:0] mul_ralg_sig = m_ee - m_ll;
    wire [11:0] mul_ralg_z   = m_ee;
    wire [11:0] mul_rtrunc   = m_tt - m_ee;

    // Packed 32-bit (9/9/11/3) bounds check:
    // P <= 511, N <= 511, R_alg <= 2047, R_trunc <= 7
    wire pack_ovf = (a_p > 12'd511) || (a_n > 12'd511) ||
                    (a_ralg > 12'd2047) || (a_rtrunc > 12'd7);
    wire [31:0] pack_word = {a_rtrunc[2:0], a_ralg[10:0], a_n[8:0], a_p[8:0]};

    // Observer sign-certification check:
    // Requires OBS_SIGN_REQ bits AND certified lower bound (P - N - R_trunc) > 0
    wire obs_mask_ok = ((obs_mask & OBS_SIGN_REQ) == OBS_SIGN_REQ);
    wire signed [13:0] sign_net_lo =
        $signed({2'b00, a_p}) - $signed({2'b00, a_n}) - $signed({2'b00, a_rtrunc});
    wire sign_cert_ok = obs_mask_ok && (sign_net_lo > 14'sd0);

    // Next-state combinational decode (1-cycle latency to registered outputs)
    reg [11:0] nxt_p;
    reg [11:0] nxt_n;
    reg [11:0] nxt_ralg;
    reg [11:0] nxt_rtrunc;
    reg [31:0] nxt_packed32;
    reg        nxt_cert_pos;
    reg        nxt_trap_valid;
    reg [7:0]  nxt_trap_code;

    always @(*) begin
        nxt_p          = 12'd0;
        nxt_n          = 12'd0;
        nxt_ralg       = 12'd0;
        nxt_rtrunc     = 12'd0;
        nxt_packed32   = 32'd0;
        nxt_cert_pos   = 1'b0;
        nxt_trap_valid = 1'b0;
        nxt_trap_code  = TRAP_NONE;

        case (op)
            OP_ADD: begin
                if (add_ovf) begin
                    nxt_trap_valid = 1'b1;
                    nxt_trap_code  = TRAP_PACK_OVF;
                end else begin
                    nxt_p      = add_p_full[11:0];
                    nxt_n      = add_n_full[11:0];
                    nxt_ralg   = add_ralg_full[11:0];
                    nxt_rtrunc = add_rtrunc_full[11:0];
                end
            end

            OP_MUL_POS: begin
                if (mul_ovf) begin
                    nxt_trap_valid = 1'b1;
                    nxt_trap_code  = TRAP_PACK_OVF;
                end else begin
                    nxt_p      = mul_p_same;
                    nxt_n      = mul_p_cross;
                    nxt_ralg   = mul_ralg_sig;
                    nxt_rtrunc = mul_rtrunc;
                end
            end

            OP_MUL_NEG: begin
                if (mul_ovf) begin
                    nxt_trap_valid = 1'b1;
                    nxt_trap_code  = TRAP_PACK_OVF;
                end else begin
                    nxt_p      = mul_p_cross;
                    nxt_n      = mul_p_same;
                    nxt_ralg   = mul_ralg_sig;
                    nxt_rtrunc = mul_rtrunc;
                end
            end

            OP_MUL_ZERO: begin
                if (mul_ovf) begin
                    nxt_trap_valid = 1'b1;
                    nxt_trap_code  = TRAP_PACK_OVF;
                end else begin
                    nxt_p      = 12'd0;
                    nxt_n      = 12'd0;
                    nxt_ralg   = mul_ralg_z;
                    nxt_rtrunc = mul_rtrunc;
                end
            end

            OP_PACK32: begin
                nxt_p      = a_p;
                nxt_n      = a_n;
                nxt_ralg   = a_ralg;
                nxt_rtrunc = a_rtrunc;
                if (pack_ovf) begin
                    nxt_packed32   = 32'd0;
                    nxt_trap_valid = 1'b1;
                    nxt_trap_code  = TRAP_PACK_OVF;
                end else begin
                    nxt_packed32   = pack_word;
                    nxt_trap_valid = 1'b0;
                    nxt_trap_code  = TRAP_NONE;
                end
            end

            OP_SIGN_CHECK: begin
                nxt_p      = a_p;
                nxt_n      = a_n;
                nxt_ralg   = a_ralg;
                nxt_rtrunc = a_rtrunc;
                if (sign_cert_ok) begin
                    nxt_cert_pos   = 1'b1;
                    nxt_trap_valid = 1'b0;
                    nxt_trap_code  = TRAP_NONE;
                end else begin
                    nxt_cert_pos   = 1'b0;
                    nxt_trap_valid = 1'b1;
                    nxt_trap_code  = TRAP_OBS_SIGN;
                end
            end

            default: begin
                nxt_p          = 12'd0;
                nxt_n          = 12'd0;
                nxt_ralg       = 12'd0;
                nxt_rtrunc     = 12'd0;
                nxt_packed32   = 32'd0;
                nxt_cert_pos   = 1'b0;
                nxt_trap_valid = 1'b0;
                nxt_trap_code  = TRAP_NONE;
            end
        endcase
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_out  <= 1'b0;
            out_p      <= 12'd0;
            out_n      <= 12'd0;
            out_ralg   <= 12'd0;
            out_rtrunc <= 12'd0;
            packed32   <= 32'd0;
            cert_pos   <= 1'b0;
            trap_valid <= 1'b0;
            trap_code  <= TRAP_NONE;
        end else begin
            valid_out <= valid_in;
            if (valid_in) begin
                out_p      <= nxt_p;
                out_n      <= nxt_n;
                out_ralg   <= nxt_ralg;
                out_rtrunc <= nxt_rtrunc;
                packed32   <= nxt_packed32;
                cert_pos   <= nxt_cert_pos;
                trap_valid <= nxt_trap_valid;
                trap_code  <= nxt_trap_code;
            end else begin
                trap_valid <= 1'b0;
                trap_code  <= TRAP_NONE;
            end
        end
    end

endmodule
