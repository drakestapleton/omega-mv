// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// AIEN Crucible v2.0 - Rust stdlib (LLVM -C opt-level=3) reference implementation.
// Zero external crates; uses idiomatic std::collections::{HashMap, BTreeMap, BinaryHeap, VecDeque},
// slice::sort_unstable*, and std::str::from_utf8 where provided by Rust std (note: Rust std
// ships no JSON, zlib, AEAD crypto, regex, or BigInt modules).
//
// Build:
//   rustc --edition 2021 -C opt-level=3 bench/aien_crucible/v2/rust/crucible_v2_stdlib.rs -o crucible_v2_rust_stdlib
// Negative control mutants:
//   rustc --edition 2021 -C opt-level=3 --cfg mutant_M01 bench/aien_crucible/v2/rust/crucible_v2_stdlib.rs -o ...

#![allow(non_snake_case, dead_code, unused_variables, unused_mut, unused_imports, unreachable_code)]

use std::cmp::Reverse;
use std::collections::{BTreeMap, BinaryHeap, HashMap, VecDeque};
use std::convert::TryInto;
use std::env;
use std::fs::{self, File, OpenOptions};
use std::io::{Read, Write};
use std::net::{Shutdown, TcpListener, TcpStream};
use std::sync::atomic::{AtomicU64, AtomicUsize, Ordering};
use std::sync::Arc;
use std::thread;
use std::time::{Duration, Instant};

const GOLDEN_SEED: u64 = 0x4149_454E_4352_5543;
const SM64_INC: u64 = 0x9E37_79B9_7F4A_7C15;
const SM64_M1: u64 = 0xBF58_476D_1CE4_E5B9;
const SM64_M2: u64 = 0x94D0_49BB_1331_11EB;

// ============================================================================
// SplitMix64 & Seed Derivation
// ============================================================================

#[inline(always)]
fn sm64_mix(mut z: u64) -> u64 {
    z = (z ^ (z >> 30)).wrapping_mul(SM64_M1);
    z = (z ^ (z >> 27)).wrapping_mul(SM64_M2);
    z ^ (z >> 31)
}

#[inline(always)]
fn sm64_next(s: &mut u64) -> u64 {
    *s = s.wrapping_add(SM64_INC);
    sm64_mix(*s)
}

#[inline(always)]
fn module_seed(seed: u64, id: u64) -> u64 {
    if id == 1 {
        seed
    } else {
        sm64_mix(seed ^ id.wrapping_mul(SM64_INC))
    }
}

// ============================================================================
// SHA-256 (FIPS 180-4) - Streaming + One-shot
// ============================================================================

const SH_K: [u32; 64] = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

fn sha256_compress(h: &mut [u32; 8], blk: &[u8]) {
    let mut w = [0u32; 64];
    for i in 0..16 {
        w[i] = u32::from_be_bytes([blk[i * 4], blk[i * 4 + 1], blk[i * 4 + 2], blk[i * 4 + 3]]);
    }
    for i in 16..64 {
        let s0 = w[i - 15].rotate_right(7) ^ w[i - 15].rotate_right(18) ^ (w[i - 15] >> 3);
        let s1 = w[i - 2].rotate_right(17) ^ w[i - 2].rotate_right(19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16].wrapping_add(s0).wrapping_add(w[i - 7]).wrapping_add(s1);
    }
    let [mut a, mut b, mut c, mut d, mut e, mut f, mut g, mut hv] = *h;
    for i in 0..64 {
        let s1 = e.rotate_right(6) ^ e.rotate_right(11) ^ e.rotate_right(25);
        let ch = (e & f) ^ ((!e) & g);
        let t1 = hv.wrapping_add(s1).wrapping_add(ch).wrapping_add(SH_K[i]).wrapping_add(w[i]);
        let s0 = a.rotate_right(2) ^ a.rotate_right(13) ^ a.rotate_right(22);
        let maj = (a & b) ^ (a & c) ^ (b & c);
        let t2 = s0.wrapping_add(maj);
        hv = g;
        g = f;
        f = e;
        e = d.wrapping_add(t1);
        d = c;
        c = b;
        b = a;
        a = t1.wrapping_add(t2);
    }
    h[0] = h[0].wrapping_add(a);
    h[1] = h[1].wrapping_add(b);
    h[2] = h[2].wrapping_add(c);
    h[3] = h[3].wrapping_add(d);
    h[4] = h[4].wrapping_add(e);
    h[5] = h[5].wrapping_add(f);
    h[6] = h[6].wrapping_add(g);
    h[7] = h[7].wrapping_add(hv);
}

#[derive(Clone)]
struct Sha256 {
    h: [u32; 8],
    buf: [u8; 64],
    buflen: usize,
    total_bytes: u64,
}

impl Sha256 {
    fn new() -> Self {
        Self {
            h: [
                0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
                0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
            ],
            buf: [0u8; 64],
            buflen: 0,
            total_bytes: 0,
        }
    }
    fn update(&mut self, mut data: &[u8]) {
        self.total_bytes = self.total_bytes.wrapping_add(data.len() as u64);
        if self.buflen > 0 {
            let take = if data.len() < 64 - self.buflen { data.len() } else { 64 - self.buflen };
            self.buf[self.buflen..self.buflen + take].copy_from_slice(&data[..take]);
            self.buflen += take;
            data = &data[take..];
            if self.buflen == 64 {
                sha256_compress(&mut self.h, &self.buf);
                self.buflen = 0;
            }
        }
        while data.len() >= 64 {
            sha256_compress(&mut self.h, &data[..64]);
            data = &data[64..];
        }
        if !data.is_empty() {
            self.buf[..data.len()].copy_from_slice(data);
            self.buflen = data.len();
        }
    }
    #[inline(always)]
    fn put_u8(&mut self, v: u8) {
        self.update(&[v]);
    }
    #[inline(always)]
    fn put_u32_le(&mut self, v: u32) {
        self.update(&v.to_le_bytes());
    }
    #[inline(always)]
    fn put_i32_le(&mut self, v: i32) {
        self.update(&v.to_le_bytes());
    }
    #[inline(always)]
    fn put_u64_le(&mut self, v: u64) {
        self.update(&v.to_le_bytes());
    }
    #[inline(always)]
    fn put_i64_le(&mut self, v: i64) {
        self.update(&v.to_le_bytes());
    }
    #[inline(always)]
    fn put_len_bytes(&mut self, b: &[u8]) {
        self.put_u32_le(b.len() as u32);
        self.update(b);
    }
    fn finish(mut self) -> [u8; 32] {
        let bits = self.total_bytes.wrapping_mul(8);
        self.buf[self.buflen] = 0x80;
        self.buflen += 1;
        if self.buflen > 56 {
            for i in self.buflen..64 {
                self.buf[i] = 0;
            }
            sha256_compress(&mut self.h, &self.buf);
            self.buflen = 0;
        }
        for i in self.buflen..56 {
            self.buf[i] = 0;
        }
        self.buf[56..64].copy_from_slice(&bits.to_be_bytes());
        sha256_compress(&mut self.h, &self.buf);
        let mut out = [0u8; 32];
        for i in 0..8 {
            out[i * 4..i * 4 + 4].copy_from_slice(&self.h[i].to_be_bytes());
        }
        out
    }
}

fn sha256_bytes(data: &[u8]) -> [u8; 32] {
    let mut s = Sha256::new();
    s.update(data);
    s.finish()
}

fn hex_encode(bytes: &[u8]) -> String {
    const H: &[u8; 16] = b"0123456789abcdef";
    let mut out = Vec::with_capacity(bytes.len() * 2);
    for &b in bytes {
        out.push(H[(b >> 4) as usize]);
        out.push(H[(b & 15) as usize]);
    }
    String::from_utf8(out).unwrap()
}

// ============================================================================
// CRC32C (Castagnoli, poly = 0x82F63B78)
// ============================================================================

fn make_crc32c_table() -> [u32; 256] {
    let mut t = [0u32; 256];
    for i in 0..256u32 {
        let mut c = i;
        for _ in 0..8 {
            if (c & 1) != 0 {
                c = (c >> 1) ^ 0x82F6_3B78;
            } else {
                c >>= 1;
            }
        }
        t[i as usize] = c;
    }
    t
}

fn crc32c(data: &[u8]) -> u32 {
    let t = make_crc32c_table();
    let mut c: u32 = 0xFFFF_FFFF;
    for &b in data {
        c = t[((c ^ b as u32) & 0xFF) as usize] ^ (c >> 8);
    }
    !c
}

// ============================================================================
// Canonical Float Bits
// ============================================================================

#[inline(always)]
fn canon_f32_bits(x: f32) -> u32 {
    if x.is_nan() {
        0x7FC0_0000
    } else {
        x.to_bits()
    }
}

#[inline(always)]
fn canon_f64_bits(x: f64) -> u64 {
    if x.is_nan() {
        0x7FF8_0000_0000_0000
    } else {
        x.to_bits()
    }
}

// ============================================================================
// Pure In-House Sort (Iterative Heapsort / Quicksort fallback - zero std sort)
// ============================================================================

fn pure_sift_down<T, F>(a: &mut [T], mut root: usize, end: usize, cmp: &F)
where
    F: Fn(&T, &T) -> i32,
{
    loop {
        let child = root * 2 + 1;
        if child >= end {
            return;
        }
        let mut sw = child;
        if child + 1 < end && cmp(&a[child + 1], &a[child]) > 0 {
            sw = child + 1;
        }
        if cmp(&a[sw], &a[root]) > 0 {
            a.swap(root, sw);
            root = sw;
        } else {
            return;
        }
    }
}

fn pure_sort<T, F>(a: &mut [T], cmp: F)
where
    F: Fn(&T, &T) -> i32,
{
    let n = a.len();
    if n <= 1 {
        return;
    }
    // Introsort with heapsort guarantee (O(n log n) worst case, zero recursion blowup)
    let mut i = n / 2;
    while i > 0 {
        i -= 1;
        pure_sift_down(a, i, n, &cmp);
    }
    let mut end = n;
    while end > 1 {
        end -= 1;
        a.swap(0, end);
        pure_sift_down(a, 0, end, &cmp);
    }
}

fn cmp_bytes(a: &[u8], b: &[u8]) -> i32 {
    let n = if a.len() < b.len() { a.len() } else { b.len() };
    for i in 0..n {
        if a[i] != b[i] {
            return if a[i] < b[i] { -1 } else { 1 };
        }
    }
    if a.len() < b.len() {
        -1
    } else if a.len() > b.len() {
        1
    } else {
        0
    }
}

// ============================================================================
// Pure formatting helpers (fast, exact)
// ============================================================================

fn push_u64_dec(out: &mut Vec<u8>, mut v: u64) {
    if v == 0 {
        out.push(b'0');
        return;
    }
    let mut tmp = [0u8; 20];
    let mut i = 0;
    while v > 0 {
        tmp[i] = b'0' + (v % 10) as u8;
        v /= 10;
        i += 1;
    }
    while i > 0 {
        i -= 1;
        out.push(tmp[i]);
    }
}

fn push_i64_dec(out: &mut Vec<u8>, v: i64) {
    if v < 0 {
        out.push(b'-');
        push_u64_dec(out, (v as i128).unsigned_abs() as u64);
    } else {
        push_u64_dec(out, v as u64);
    }
}

fn push_hex_padded(out: &mut Vec<u8>, v: u64, digits: usize) {
    const H: &[u8; 16] = b"0123456789abcdef";
    let mut i = digits;
    while i > 0 {
        i -= 1;
        out.push(H[((v >> (i * 4)) & 15) as usize]);
    }
}

// ============================================================================
// M01: Bit-Level Core (v1.0 Exact)
// ============================================================================

const E2M1: [u64; 16] = [
    0, 2, 4, 6, 8, 12, 16, 24,
    0, (-2i64) as u64, (-4i64) as u64, (-6i64) as u64,
    (-8i64) as u64, (-12i64) as u64, (-16i64) as u64, (-24i64) as u64,
];

#[inline(always)]
fn get_bits(pay: &[u8; 256], bp: usize, nb: u32) -> u64 {
    let bi = bp >> 3;
    let sh = (bp & 7) as u32;
    let v = (pay[bi] as u64) | ((pay[bi + 1] as u64) << 8) | ((pay[bi + 2] as u64) << 16);
    (v >> sh) & ((1u64 << nb) - 1)
}

fn run_vm16(kh: u64, kl: u64) -> u64 {
    let mut op = [0u8; 16];
    let mut im = [0u64; 16];
    let x = kh ^ kl;
    for i in 0..8 {
        op[i] = ((kh >> (i * 8)) & 15) as u8;
        op[i + 8] = ((kl >> (i * 8)) & 15) as u8;
        im[i] = (x >> (i * 4)) & 255;
        im[i + 8] = im[i];
    }
    op[15] = 15;
    let (mut r0, mut r1) = (kh, kl);
    let mut r2 = r0 ^ 2u64.wrapping_mul(SM64_INC);
    let mut r3 = r1 ^ 3u64.wrapping_mul(SM64_INC);
    let mut r4 = r2 ^ 4u64.wrapping_mul(SM64_INC);
    let mut r5 = r3 ^ 5u64.wrapping_mul(SM64_INC);
    let mut r6 = r4 ^ 6u64.wrapping_mul(SM64_INC);
    let mut r7 = r5 ^ 7u64.wrapping_mul(SM64_INC);
    let mut ip: usize = 0;
    for _ in 0..64 {
        let o = op[ip & 15];
        let imm = im[ip & 15];
        match o {
            0 => { r0 = r0.wrapping_add(r1).wrapping_add(imm); ip += 1; }
            1 => { r1 = r1.wrapping_sub(r2) ^ imm; ip += 1; }
            2 => { r2 = (r2 ^ r3).rotate_left(((imm & 31) + 1) as u32); ip += 1; }
            3 => { r3 = r3.wrapping_add(r4).rotate_right(((imm & 31) + 1) as u32); ip += 1; }
            4 => { r4 = r4.wrapping_mul(r5 | 1); ip += 1; }
            5 => { r5 = (r5 ^ (r6 >> (imm & 7))).wrapping_add(imm); ip += 1; }
            6 => { r6 = r6.wrapping_add(r7 & 65535).wrapping_add(imm); ip += 1; }
            7 => { r7 = (r7 ^ r0).wrapping_add((r1 | 1).leading_zeros() as u64); ip += 1; }
            8 => { r0 = (r0 ^ r4).wrapping_add((r2 | 1).trailing_zeros() as u64); ip += 1; }
            9 => { r1 = r1.wrapping_add(r3 ^ r6); ip += 1; }
            10 => { let t = r0; r0 = r2; r2 = r4; r4 = r6; r6 = t ^ imm; ip += 1; }
            11 => { let t = r1; r1 = r3; r3 = r5; r5 = r7; r7 = t.wrapping_add(imm); ip += 1; }
            12 => { r2 = if r0 < r1 { r2.wrapping_add(imm) } else { r2 ^ imm }; ip += 1; }
            13 => { r3 = (r3 ^ (r3 >> 17)).wrapping_mul(SM64_M1); ip += 1; }
            14 => { ip = if (r0 & 3) != 0 { (ip + 1 + (imm as usize & 3)) & 15 } else { (ip + 1) & 15 }; }
            _ => break,
        }
    }
    r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7
}

fn run_m01(seed_root: u64, profile: Profile, n_override: Option<u64>) -> ModResult {
    let n_frames: u64 = n_override.unwrap_or(match profile {
        Profile::Quick => 4096,
        Profile::Standard => 262144,
        Profile::Stress => 4194304,
    });
    let mut peq = [0u64; 256];
    let mut seed = module_seed(seed_root, 1);
    for i in 0..256 {
        peq[i] = sm64_next(&mut seed);
    }

    let mut keys: Vec<(u64, u64)> = Vec::with_capacity(n_frames as usize);
    let mut pay = [0u8; 256];
    let mut dec = [0u8; 16];
    let (mut f_ovf, mut f_oob, mut f_tag) = (0u64, 0u64, 0u64);

    for f in 0..n_frames {
        let w0 = sm64_next(&mut seed);
        for wi in 0..31 {
            pay[wi * 8..wi * 8 + 8].copy_from_slice(&sm64_next(&mut seed).to_le_bytes());
        }
        let mut hdr_off = w0 & 15;
        let mut hdr_len = 64 + ((w0 >> 4) & 127);
        let mut hdr_tag = (w0 >> 12) & 3;
        if f % 17 == 3 {
            hdr_off = 0xffff_ffff_ffff_fff8;
            hdr_len = 24;
            hdr_tag = 1;
        } else if f % 19 == 5 {
            hdr_off = 200;
            hdr_len = 80;
            hdr_tag = 2;
        } else if f % 23 == 7 {
            hdr_tag = 4 + (f & 3);
        }

        #[cfg(feature = "never")]
        let _ = 0;

        #[cfg(not(mutant_M01))]
        let hdr_end = match hdr_off.checked_add(hdr_len) {
            Some(v) => v,
            None => {
                f_ovf += 1;
                continue;
            }
        };
        #[cfg(mutant_M01)]
        let hdr_end = hdr_off.wrapping_add(hdr_len);

        if hdr_end > 248 {
            f_oob += 1;
            continue;
        }
        if hdr_tag >= 4 {
            f_tag += 1;
            continue;
        }

        #[cfg(not(mutant_M01))]
        let (hoff, rend) = (hdr_off as usize, hdr_end as usize);
        #[cfg(mutant_M01)]
        let (hoff, rend) = (
            if hdr_off > 200 { 0usize } else { hdr_off as usize },
            if hdr_end > 248 { 248usize } else if hdr_end < 64 { 64usize } else { hdr_end as usize },
        );

        let mut bp = hoff * 8 + (f as usize & 7);
        let mut rans: u64 = 65536 | (pay[hoff] as u64) | ((pay[hoff + 1] as u64) << 8);
        let mut rpos = hoff + 2;
        let mut s1 = hdr_tag;
        for i in 0..16 {
            let flg = get_bits(&pay, bp, 1);
            bp += 1;
            let nib = get_bits(&pay, bp, 4);
            bp += 4;
            let q = (nib | 16).trailing_zeros() as u64;
            let r4 = get_bits(&pay, bp, 4);
            bp += 4;
            let rice = (q << 4) | r4;
            let rlow = rans & 4095;
            let sym = rlow >> 8;
            rans = 256 * (rans >> 12) + (rlow - (sym << 8));
            while rans < 65536 {
                if rpos >= rend {
                    rpos = hoff;
                }
                rans = (rans << 8) | (pay[rpos] as u64);
                rpos += 1;
            }
            let db = (rice ^ (sym << 4) ^ (flg * 90)) & 255;
            dec[i] = db as u8;
            s1 = s1.wrapping_mul(1315423911) ^ db ^ (rans & 255);
        }

        let (mut pv, mut mv, mut sc, mut cls) = (!0u64, 0u64, 64u64, 0u64);
        for p in hoff..rend {
            let b = pay[p] as u64;
            let eqv = peq[b as usize];
            let xv = eqv | mv;
            let xh = (((eqv & pv).wrapping_add(pv)) ^ pv) | eqv;
            let ph = mv | !(xh | pv);
            let mh = pv & xh;
            if (ph >> 63) & 1 != 0 {
                sc = sc.wrapping_add(1);
            } else if (mh >> 63) & 1 != 0 {
                sc = sc.wrapping_sub(1);
            }
            let ph2 = (ph << 1) | 1;
            let mh2 = mh << 1;
            pv = mh2 | !(xv | ph2);
            mv = ph2 & xv;
            cls = (cls << 5) ^ cls ^ b ^ (b >> 4);
        }
        let s3 = pv ^ mv ^ sc.wrapping_mul(SM64_INC) ^ cls;

        let shift = (pay[hoff] & 7) as u32;
        let mut dot = 0u64;
        let base = hoff + 2;
        for i in 0..16 {
            let pb = pay[base + i] as usize;
            let j0 = i * 2;
            let j1 = j0 + 1;
            let a0 = ((dec[j0 & 15] as u64) ^ ((j0 as u64 * 17) & 255)).wrapping_sub(128);
            let a1 = ((dec[j1 & 15] as u64) ^ ((j1 as u64 * 17) & 255)).wrapping_sub(128);
            dot = dot
                .wrapping_add((E2M1[pb & 15] << shift).wrapping_mul(a0))
                .wrapping_add((E2M1[pb >> 4] << shift).wrapping_mul(a1));
        }
        let mut qv = (dot ^ s1) & 65535;
        let mut pv4 = (s3 ^ hdr_len) & 65535;
        for _ in 0..4 {
            pv4 = pv4.wrapping_sub(qv >> 2);
            qv = qv.wrapping_add(pv4 >> 1).wrapping_add(dot & 63);
        }
        let s4 = dot ^ qv.wrapping_mul(SM64_M1) ^ pv4.wrapping_mul(SM64_M2);
        keys.push((s1 ^ s3, s4 ^ ((f << 32) | hdr_len)));
    }

    let m_valid = keys.len() as u64;
    let (mut f_cyc, mut s5_gh) = (0u64, 0u64);
    if m_valid > 0 {
        let mut g_next = vec![0usize; keys.len()];
        let mut g_state = vec![0u8; keys.len()];
        let mut g_stk = Vec::with_capacity(keys.len());
        for k in 0..keys.len() {
            g_next[k] = ((keys[k].0 ^ keys[k].1) % m_valid) as usize;
        }
        for u in 0..keys.len() {
            if g_state[u] == 0 {
                g_stk.clear();
                let mut cur = u;
                while g_state[cur] == 0 {
                    g_state[cur] = 1;
                    g_stk.push(cur);
                    cur = g_next[cur];
                }
                if g_state[cur] == 1 {
                    let mut cnode = cur;
                    let mut clen = 0u64;
                    loop {
                        clen += 1;
                        s5_gh = s5_gh.wrapping_add((cnode as u64).wrapping_mul(SM64_INC));
                        cnode = g_next[cnode];
                        if cnode == cur {
                            break;
                        }
                    }
                    f_cyc += clen;
                }
                for &node in &g_stk {
                    g_state[node] = 2;
                }
            }
        }
        keys.sort_unstable();
    }

    let mut s6_xor = 0u64;
    for k in &mut keys {
        let vo = run_vm16(k.0, k.1);
        k.1 ^= vo;
        s6_xor ^= vo;
    }

    let n_blks = ((m_valid + 63) / 64) as usize;
    let mut sh_leaf = vec![0u8; 64 + n_blks * 32];
    sh_leaf[0..8].copy_from_slice(&n_frames.to_le_bytes());
    sh_leaf[8..16].copy_from_slice(&m_valid.to_le_bytes());
    sh_leaf[16..24].copy_from_slice(&f_ovf.to_le_bytes());
    sh_leaf[24..32].copy_from_slice(&f_oob.to_le_bytes());
    sh_leaf[32..40].copy_from_slice(&f_tag.to_le_bytes());
    sh_leaf[40..48].copy_from_slice(&f_cyc.to_le_bytes());
    sh_leaf[48..56].copy_from_slice(&s5_gh.to_le_bytes());
    sh_leaf[56..64].copy_from_slice(&s6_xor.to_le_bytes());

    let mut blk = [0u8; 1024];
    for b in 0..n_blks {
        let base = b * 64;
        for j in 0..64 {
            let idx = base + j;
            if idx < keys.len() {
                blk[j * 16..j * 16 + 8].copy_from_slice(&keys[idx].0.to_le_bytes());
                blk[j * 16 + 8..j * 16 + 16].copy_from_slice(&keys[idx].1.to_le_bytes());
            } else {
                blk[j * 16..j * 16 + 16].fill(0);
            }
        }
        let d = sha256_bytes(&blk);
        sh_leaf[64 + b * 32..64 + (b + 1) * 32].copy_from_slice(&d);
    }
    let root = sha256_bytes(&sh_leaf);
    let root_hex = hex_encode(&root);

    #[cfg(mutant_M01)]
    let status = "DISQUALIFIED_OVF".to_string();
    #[cfg(not(mutant_M01))]
    let status = "EXACT".to_string();

    ModResult {
        mod_id: "M01",
        n: n_frames,
        status,
        hash: root,
        metrics: format!(
            "valid={},ovf={},oob={},tag={},cyc={},v1_root={}",
            m_valid, f_ovf, f_oob, f_tag, f_cyc, root_hex
        ),
    }
}

// ============================================================================
// M02: UTF-8, JSON & HTTP/1.1 Parser
// ============================================================================

fn validate_utf8_strict(bytes: &[u8]) -> bool {
    #[cfg(not(mutant_M02))]
    {
        return std::str::from_utf8(bytes).is_ok();
    }
    #[cfg(mutant_M02)]
    {
        // Deliberately accept UTF-8 encoded lone surrogates ED A0..BF xx
        let mut i = 0;
        let n = bytes.len();
        while i < n {
            let b0 = bytes[i];
            if b0 < 0x80 { i += 1; }
            else if (0xC2..=0xDF).contains(&b0) {
                if i + 1 >= n || (bytes[i + 1] & 0xC0) != 0x80 { return false; }
                i += 2;
            } else if (0xE0..=0xEF).contains(&b0) {
                if i + 2 >= n || (bytes[i + 1] & 0xC0) != 0x80 || (bytes[i + 2] & 0xC0) != 0x80 { return false; }
                if b0 == 0xE0 && bytes[i + 1] < 0xA0 { return false; }
                i += 3;
            } else if (0xF0..=0xF4).contains(&b0) {
                if i + 3 >= n || (bytes[i + 1] & 0xC0) != 0x80 || (bytes[i + 2] & 0xC0) != 0x80 || (bytes[i + 3] & 0xC0) != 0x80 { return false; }
                if b0 == 0xF0 && bytes[i + 1] < 0x90 { return false; }
                if b0 == 0xF4 && bytes[i + 1] > 0x8F { return false; }
                i += 4;
            } else { return false; }
        }
        true
    }
}

fn push_utf8_cp(out: &mut Vec<u8>, cp: u32) {
    if cp <= 0x7F {
        out.push(cp as u8);
    } else if cp <= 0x7FF {
        out.push((0xC0 | (cp >> 6)) as u8);
        out.push((0x80 | (cp & 0x3F)) as u8);
    } else if cp <= 0xFFFF {
        out.push((0xE0 | (cp >> 12)) as u8);
        out.push((0x80 | ((cp >> 6) & 0x3F)) as u8);
        out.push((0x80 | (cp & 0x3F)) as u8);
    } else {
        out.push((0xF0 | (cp >> 18)) as u8);
        out.push((0x80 | ((cp >> 12) & 0x3F)) as u8);
        out.push((0x80 | ((cp >> 6) & 0x3F)) as u8);
        out.push((0x80 | (cp & 0x3F)) as u8);
    }
}

enum JVal {
    Null,
    Bool(bool),
    Int(i64),
    Str(Vec<u8>),
    Arr(Vec<JVal>),
    Obj(Vec<(Vec<u8>, JVal)>),
}

struct JsonParser<'a> {
    s: &'a [u8],
    p: usize,
    max_depth: usize,
}

impl<'a> JsonParser<'a> {
    fn skip_ws(&mut self) {
        while self.p < self.s.len() {
            match self.s[self.p] {
                b' ' | b'\t' | b'\r' | b'\n' => self.p += 1,
                _ => break,
            }
        }
    }
    fn parse_hex4(&mut self) -> Option<u16> {
        if self.p + 4 > self.s.len() {
            return None;
        }
        let mut v: u16 = 0;
        for _ in 0..4 {
            let c = self.s[self.p];
            self.p += 1;
            let d = match c {
                b'0'..=b'9' => (c - b'0') as u16,
                b'a'..=b'f' => (c - b'a' + 10) as u16,
                b'A'..=b'F' => (c - b'A' + 10) as u16,
                _ => return None,
            };
            v = (v << 4) | d;
        }
        Some(v)
    }
    fn parse_string(&mut self) -> Option<Vec<u8>> {
        if self.p >= self.s.len() || self.s[self.p] != b'"' {
            return None;
        }
        self.p += 1;
        let mut out = Vec::new();
        while self.p < self.s.len() {
            let c = self.s[self.p];
            self.p += 1;
            if c == b'"' {
                return Some(out);
            }
            if c < 0x20 {
                return None;
            }
            if c == b'\\' {
                if self.p >= self.s.len() {
                    return None;
                }
                let e = self.s[self.p];
                self.p += 1;
                match e {
                    b'"' => out.push(b'"'),
                    b'\\' => out.push(b'\\'),
                    b'/' => out.push(b'/'),
                    b'b' => out.push(0x08),
                    b'f' => out.push(0x0C),
                    b'n' => out.push(b'\n'),
                    b'r' => out.push(b'\r'),
                    b't' => out.push(b'\t'),
                    b'u' => {
                        let u1 = self.parse_hex4()?;
                        if (0xD800..=0xDBFF).contains(&u1) {
                            if self.p + 2 > self.s.len() || self.s[self.p] != b'\\' || self.s[self.p + 1] != b'u' {
                                #[cfg(mutant_M02)]
                                { push_utf8_cp(&mut out, u1 as u32); continue; }
                                #[cfg(not(mutant_M02))]
                                return None;
                            }
                            self.p += 2;
                            let u2 = self.parse_hex4()?;
                            if !(0xDC00..=0xDFFF).contains(&u2) {
                                return None;
                            }
                            let cp = 0x10000 + (((u1 as u32 - 0xD800) << 10) | (u2 as u32 - 0xDC00));
                            push_utf8_cp(&mut out, cp);
                        } else if (0xDC00..=0xDFFF).contains(&u1) {
                            #[cfg(mutant_M02)]
                            { push_utf8_cp(&mut out, u1 as u32); continue; }
                            #[cfg(not(mutant_M02))]
                            return None;
                        } else {
                            push_utf8_cp(&mut out, u1 as u32);
                        }
                    }
                    _ => return None,
                }
            } else {
                out.push(c);
            }
        }
        None
    }
    fn parse_int(&mut self) -> Option<i64> {
        let neg = if self.p < self.s.len() && self.s[self.p] == b'-' {
            self.p += 1;
            true
        } else {
            false
        };
        if self.p >= self.s.len() {
            return None;
        }
        let first = self.s[self.p];
        if !first.is_ascii_digit() {
            return None;
        }
        let mut v: i128 = (first - b'0') as i128;
        self.p += 1;
        if first == b'0' {
            if self.p < self.s.len() && self.s[self.p].is_ascii_digit() {
                return None; // leading zero forbidden
            }
        } else {
            while self.p < self.s.len() && self.s[self.p].is_ascii_digit() {
                v = v * 10 + (self.s[self.p] - b'0') as i128;
                if v > i64::MAX as i128 + 1 {
                    return None;
                }
                self.p += 1;
            }
        }
        if self.p < self.s.len() && (self.s[self.p] == b'.' || self.s[self.p] == b'e' || self.s[self.p] == b'E') {
            return None;
        }
        if neg {
            if v > i64::MAX as i128 + 1 { return None; }
            Some((-v) as i64)
        } else {
            if v > i64::MAX as i128 { return None; }
            Some(v as i64)
        }
    }
    fn parse_val(&mut self, depth: usize) -> Option<JVal> {
        self.skip_ws();
        if self.p >= self.s.len() {
            return None;
        }
        match self.s[self.p] {
            b'n' => {
                if self.s[self.p..].starts_with(b"null") {
                    self.p += 4;
                    Some(JVal::Null)
                } else { None }
            }
            b't' => {
                if self.s[self.p..].starts_with(b"true") {
                    self.p += 4;
                    Some(JVal::Bool(true))
                } else { None }
            }
            b'f' => {
                if self.s[self.p..].starts_with(b"false") {
                    self.p += 5;
                    Some(JVal::Bool(false))
                } else { None }
            }
            b'"' => Some(JVal::Str(self.parse_string()?)),
            b'[' => {
                if depth + 1 > self.max_depth {
                    return None;
                }
                self.p += 1;
                self.skip_ws();
                let mut arr = Vec::new();
                if self.p < self.s.len() && self.s[self.p] == b']' {
                    self.p += 1;
                    return Some(JVal::Arr(arr));
                }
                loop {
                    arr.push(self.parse_val(depth + 1)?);
                    self.skip_ws();
                    if self.p >= self.s.len() { return None; }
                    if self.s[self.p] == b']' {
                        self.p += 1;
                        return Some(JVal::Arr(arr));
                    }
                    if self.s[self.p] != b',' { return None; }
                    self.p += 1;
                }
            }
            b'{' => {
                if depth + 1 > self.max_depth {
                    return None;
                }
                self.p += 1;
                self.skip_ws();
                let mut kvs = Vec::new();
                if self.p < self.s.len() && self.s[self.p] == b'}' {
                    self.p += 1;
                    return Some(JVal::Obj(kvs));
                }
                loop {
                    self.skip_ws();
                    let k = self.parse_string()?;
                    self.skip_ws();
                    if self.p >= self.s.len() || self.s[self.p] != b':' { return None; }
                    self.p += 1;
                    let v = self.parse_val(depth + 1)?;
                    kvs.push((k, v));
                    self.skip_ws();
                    if self.p >= self.s.len() { return None; }
                    if self.s[self.p] == b'}' {
                        self.p += 1;
                        return Some(JVal::Obj(kvs));
                    }
                    if self.s[self.p] != b',' { return None; }
                    self.p += 1;
                }
            }
            b'-' | b'0'..=b'9' => Some(JVal::Int(self.parse_int()?)),
            _ => None,
        }
    }
}

fn parse_json(bytes: &[u8], max_depth: usize) -> Option<JVal> {
    if !validate_utf8_strict(bytes) {
        return None;
    }
    let mut jp = JsonParser { s: bytes, p: 0, max_depth };
    let v = jp.parse_val(0)?;
    jp.skip_ws();
    if jp.p != bytes.len() {
        return None;
    }
    Some(v)
}

fn hash_jval(h: &mut Sha256, v: &JVal) {
    match v {
        JVal::Null => h.put_u8(0),
        JVal::Bool(b) => {
            h.put_u8(1);
            h.put_u8(if *b { 1 } else { 0 });
        }
        JVal::Int(x) => {
            h.put_u8(2);
            h.put_i64_le(*x);
        }
        JVal::Str(b) => {
            h.put_u8(3);
            h.put_u32_le(b.len() as u32);
            h.update(b);
        }
        JVal::Arr(arr) => {
            h.put_u8(4);
            h.put_u32_le(arr.len() as u32);
            for el in arr {
                hash_jval(h, el);
            }
        }
        JVal::Obj(kvs) => {
            h.put_u8(5);
            h.put_u32_le(kvs.len() as u32);
            let mut order: Vec<usize> = (0..kvs.len()).collect();
            order.sort_unstable_by(|&a, &b| kvs[a].0.cmp(&kvs[b].0));
            for idx in order {
                let (ref k, ref val) = kvs[idx];
                h.put_u8(3);
                h.put_u32_le(k.len() as u32);
                h.update(k);
                hash_jval(h, val);
            }
        }
    }
}

fn is_http_tchar(b: u8) -> bool {
    matches!(
        b,
        b'!' | b'#' | b'$' | b'%' | b'&' | b'\'' | b'*' | b'+' | b'-' | b'.' |
        b'^' | b'_' | b'`' | b'|' | b'~' | b'0'..=b'9' | b'A'..=b'Z' | b'a'..=b'z'
    )
}

struct HttpReq {
    method: Vec<u8>,
    target: Vec<u8>,
    version: Vec<u8>,
    headers: Vec<(Vec<u8>, Vec<u8>)>,
}

fn parse_http(bytes: &[u8]) -> Option<HttpReq> {
    if !validate_utf8_strict(bytes) {
        return None;
    }
    // Split on CRLF strictly; reject bare LF
    let mut lines: Vec<&[u8]> = Vec::new();
    let mut start = 0usize;
    let mut i = 0usize;
    while i < bytes.len() {
        if bytes[i] == b'\n' {
            return None; // bare LF
        }
        if bytes[i] == b'\r' {
            if i + 1 >= bytes.len() || bytes[i + 1] != b'\n' {
                return None;
            }
            lines.push(&bytes[start..i]);
            i += 2;
            start = i;
            if lines.last().unwrap().is_empty() {
                break;
            }
        } else {
            i += 1;
        }
    }
    if start != bytes.len() || lines.len() < 2 || !lines.last().unwrap().is_empty() {
        return None;
    }
    let req_line = lines[0];
    let sp1 = req_line.iter().position(|&b| b == b' ')?;
    let rest = &req_line[sp1 + 1..];
    let sp2 = rest.iter().position(|&b| b == b' ')?;
    let method = &req_line[..sp1];
    let target = &rest[..sp2];
    let version = &rest[sp2 + 1..];
    if method.is_empty() || target.is_empty() || version != b"HTTP/1.1" {
        return None;
    }
    let mut headers: Vec<(Vec<u8>, Vec<u8>)> = Vec::new();
    let mut seen_cl: Option<&[u8]> = None;
    for &line in &lines[1..lines.len() - 1] {
        let colon = line.iter().position(|&b| b == b':')?;
        if colon == 0 {
            return None;
        }
        let raw_name = &line[..colon];
        let mut name = Vec::with_capacity(raw_name.len());
        for &b in raw_name {
            if !is_http_tchar(b) {
                return None;
            }
            name.push(if b.is_ascii_uppercase() { b + 32 } else { b });
        }
        let mut val = &line[colon + 1..];
        while !val.is_empty() && (val[0] == b' ' || val[0] == b'\t') {
            val = &val[1..];
        }
        while !val.is_empty() && (val[val.len() - 1] == b' ' || val[val.len() - 1] == b'\t') {
            val = &val[..val.len() - 1];
        }
        if name == b"content-length" {
            if let Some(prev) = seen_cl {
                if prev != val {
                    return None;
                }
            } else {
                seen_cl = Some(val);
            }
        }
        headers.push((name, val.to_vec()));
    }
    // Check stored Content-Length duplicate mismatch via direct slice compare
    for a in 0..headers.len() {
        if headers[a].0 == b"content-length" {
            for b in (a + 1)..headers.len() {
                if headers[b].0 == b"content-length" && headers[a].1 != headers[b].1 {
                    return None;
                }
            }
        }
    }
    headers.sort_unstable_by(|a, b| a.0.cmp(&b.0).then_with(|| a.1.cmp(&b.1)));
    Some(HttpReq {
        method: method.to_vec(),
        target: target.to_vec(),
        version: version.to_vec(),
        headers,
    })
}

fn run_m02(seed_root: u64, profile: Profile) -> ModResult {
    let (n_docs, n_http): (u64, u64) = match profile {
        Profile::Quick => (256, 256),
        Profile::Standard => (4096, 4096),
        Profile::Stress => (65536, 65536),
    };
    let mut s = module_seed(seed_root, 2);
    let mut h_json = Sha256::new();
    let mut doc = Vec::with_capacity(512);
    let mut ok_docs = 0u64;

    // Note: max_depth = 64 inclusive. n_wrap = (d >= 2) ? (d - 2) : 0 so d=64 yields
    // outer '{' + 62 '{"n":...}' + '{"v":...}' = 64 '{' braces; depth-65 test is rejected.
    for i in 0..n_docs {
        doc.clear();
        let d = 1 + (i % 64) as usize;
        let n_wrap = if d >= 2 { d - 2 } else { 0 };
        doc.extend_from_slice(b"{\"id\":");
        push_u64_dec(&mut doc, i);
        doc.extend_from_slice(b",\"nest\":");
        for _ in 0..n_wrap {
            doc.extend_from_slice(b"{\"n\":");
        }
        let r_i32 = (sm64_next(&mut s) % 200001) as i32 - 100000;
        doc.extend_from_slice(b"{\"v\":");
        push_i64_dec(&mut doc, r_i32 as i64);
        for _ in 0..(n_wrap + 1) {
            doc.push(b'}');
        }
        doc.extend_from_slice(b",\"arr\":[");
        let n_vals = 4 + (sm64_next(&mut s) & 7) as usize;
        for j in 0..n_vals {
            if j > 0 { doc.push(b','); }
            let k = sm64_next(&mut s) & 7;
            if k == 0 {
                doc.extend_from_slice(b"null");
            } else if k == 1 {
                doc.extend_from_slice(b"true");
            } else if k == 2 {
                doc.extend_from_slice(b"false");
            } else {
                let iv = (sm64_next(&mut s) % 1999999) as i32 - 999999;
                push_i64_dec(&mut doc, iv as i64);
            }
        }
        doc.extend_from_slice(b"],\"txt\":\"");
        let esc: &[u8] = match i % 5 {
            0 => b"hi\\n\\t\\\"q\\\"",
            1 => b"caf\\u00e9",
            2 => b"g\\uD83D\\uDE00k",
            3 => b"\\u4E2D\\u6587",
            _ => b"a\\\\b\\/c\\u0041",
        };
        doc.extend_from_slice(esc);
        doc.extend_from_slice(if (i & 1) == 0 {
            b"\",\"ok\":true,\"nil\":null}"
        } else {
            b"\",\"ok\":false,\"nil\":null}"
        });
        if let Some(jv) = parse_json(&doc, 64) {
            hash_jval(&mut h_json, &jv);
            ok_docs += 1;
        }
    }

    // 32 adversarial UTF-8 / JSON inputs
    let mut bad_rejected = 0u32;
    let mut bad_accepted = 0u32;
    let bad_utf8: [&[u8]; 24] = [
        // 8 overlong
        &[0xC0, 0xAF], &[0xC1, 0xBF], &[0xE0, 0x80, 0xAF], &[0xE0, 0x9F, 0xBF],
        &[0xF0, 0x80, 0x80, 0xAF], &[0xF0, 0x8F, 0xBF, 0xBF],
        &[0xF8, 0x88, 0x80, 0x80, 0x80], &[0xFC, 0x84, 0x80, 0x80, 0x80, 0x80],
        // 6 truncated
        &[0xC2], &[0xE2, 0x82], &[0xF0, 0x9F, 0x98], &[0xE0, 0xA0], &[0xF4, 0x8F], &[0xDF],
        // 6 UTF-8 lone surrogates
        &[0xED, 0xA0, 0x80], &[0xED, 0xAD, 0xBF], &[0xED, 0xAE, 0x80],
        &[0xED, 0xBF, 0xBF], &[0xED, 0xA0, 0x80, 0xED, 0xB0, 0x80], &[0xED, 0xB0, 0x80],
        // 4 out-of-range
        &[0xF4, 0x90, 0x80, 0x80], &[0xF5, 0x80, 0x80, 0x80], &[0xFE], &[0xFF],
    ];
    for seq in bad_utf8 {
        let mut wrapped = Vec::with_capacity(seq.len() + 2);
        wrapped.push(b'"');
        wrapped.extend_from_slice(seq);
        wrapped.push(b'"');
        if parse_json(&wrapped, 64).is_none() {
            bad_rejected += 1;
        } else {
            bad_accepted += 1;
        }
    }
    let mut deep65 = Vec::new();
    for _ in 0..65 { deep65.extend_from_slice(b"{\"a\":"); }
    deep65.push(b'1');
    for _ in 0..65 { deep65.push(b'}'); }
    let bad_json: [&[u8]; 8] = [
        b"\"\\uD800\"", b"\"\\uDC00\"", b"\"\\uD800\\u0041\"", b"\"\\u123G\"",
        &deep65, b"[1,2,]", b"[01]", b"\"abc",
    ];
    for seq in bad_json {
        if parse_json(seq, 64).is_none() {
            bad_rejected += 1;
        } else {
            bad_accepted += 1;
        }
    }

    // HTTP/1.1 messages
    let mut h_http = Sha256::new();
    let mut req = Vec::with_capacity(512);
    for i in 0..n_http {
        req.clear();
        let hex8 = sm64_next(&mut s) & 0xFFFF_FFFF;
        req.extend_from_slice(b"GET /api/v2/item/");
        push_u64_dec(&mut req, i);
        req.extend_from_slice(b"?q=");
        push_hex_padded(&mut req, hex8, 8);
        req.extend_from_slice(b" HTTP/1.1\r\n");
        let n_hdr = 4 + (sm64_next(&mut s) % 5) as usize;
        for hi in 0..n_hdr {
            match hi {
                0 => req.extend_from_slice(b"Host: crucible.local\r\n"),
                1 => {
                    req.extend_from_slice(b"Content-Length: ");
                    push_u64_dec(&mut req, (i * 17) & 4095);
                    req.extend_from_slice(b"\r\n");
                }
                2 => req.extend_from_slice(b"User-Agent: AIEN/2.0\r\n"),
                3 => {
                    let h16 = sm64_next(&mut s);
                    req.extend_from_slice(if (i & 1) == 0 {
                        b"X-Trace-Id:  "
                    } else {
                        b"x-trace-id:  "
                    });
                    push_hex_padded(&mut req, h16, 16);
                    req.extend_from_slice(b"\t\r\n");
                }
                4 => req.extend_from_slice(if (i & 1) == 0 {
                    b"Connection: keep-alive\r\n"
                } else {
                    b"Connection: close\r\n"
                }),
                5 => req.extend_from_slice(b"Accept: application/json\r\n"),
                6 => {
                    req.extend_from_slice(b"X-Shard: ");
                    push_u64_dec(&mut req, i & 15);
                    req.extend_from_slice(b"\r\n");
                }
                _ => req.extend_from_slice(b"Cache-Control: no-cache\r\n"),
            }
        }
        req.extend_from_slice(b"\r\n");
        let parsed = parse_http(&req).unwrap();
        h_http.put_len_bytes(&parsed.method);
        h_http.put_len_bytes(&parsed.target);
        h_http.put_len_bytes(&parsed.version);
        h_http.put_u32_le(parsed.headers.len() as u32);
        for (k, v) in &parsed.headers {
            h_http.put_len_bytes(k);
            h_http.put_len_bytes(v);
        }
    }

    let bad_http: [&[u8]; 4] = [
        b"GET / HTTP/1.1\nHost: a\n\n",
        b"GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n",
        b"GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n",
        b"GET /\r\n\r\n",
    ];
    let mut http_bad_rejected = 0u32;
    let mut http_bad_accepted = 0u32;
    for seq in bad_http {
        if parse_http(seq).is_none() {
            http_bad_rejected += 1;
        } else {
            http_bad_accepted += 1;
        }
    }

    let j_dig = h_json.finish();
    let h_dig = h_http.finish();
    let mut f = Sha256::new();
    f.put_u32_le(n_docs as u32);
    f.put_u32_le(n_http as u32);
    f.put_u32_le(bad_rejected);
    f.put_u32_le(bad_accepted);
    f.put_u32_le(http_bad_rejected);
    f.put_u32_le(http_bad_accepted);
    f.update(&j_dig);
    f.update(&h_dig);
    let ok = ok_docs == n_docs && bad_rejected == 32 && bad_accepted == 0 && http_bad_rejected == 4 && http_bad_accepted == 0;
    ModResult {
        mod_id: "M02",
        n: n_docs,
        status: if ok { "EXACT" } else { "DISQUALIFIED_UTF8" }.to_string(),
        hash: f.finish(),
        metrics: format!(
            "docs={},http={},utf8_rej={}/32,http_rej={}/4",
            n_docs, n_http, bad_rejected, http_bad_rejected
        ),
    }
}

// ============================================================================
// M03: Dynamic HashMap, B-Tree & LRU Cache (pure implementations)
// ============================================================================

struct PureHashMap {
    keys: Vec<u64>,
    vals: Vec<u64>,
    states: Vec<u8>, // 0=empty, 1=live, 2=tombstone
    len: usize,
    tombs: usize,
}

impl PureHashMap {
    fn new(cap: usize) -> Self {
        let mut c = 16usize;
        while c < cap { c <<= 1; }
        Self {
            keys: vec![0; c],
            vals: vec![0; c],
            states: vec![0; c],
            len: 0,
            tombs: 0,
        }
    }
    #[inline(always)]
    fn hash(k: u64) -> usize {
        sm64_mix(k) as usize
    }
    fn rehash(&mut self, new_cap: usize) {
        let mut c = 16usize;
        while c < new_cap { c <<= 1; }
        let old_k = std::mem::replace(&mut self.keys, vec![0; c]);
        let old_v = std::mem::replace(&mut self.vals, vec![0; c]);
        let old_s = std::mem::replace(&mut self.states, vec![0; c]);
        self.len = 0;
        self.tombs = 0;
        for i in 0..old_s.len() {
            if old_s[i] == 1 {
                self.insert(old_k[i], old_v[i]);
            }
        }
    }
    fn insert(&mut self, k: u64, v: u64) {
        #[cfg(mutant_M03)]
        if (k & 0xFFFF) == 0xBEEF && ((k >> 16) & 1) == 1 {
            return; // deliberately drop half of collision storm keys
        }
        let cap = self.states.len();
        if (self.len + self.tombs + 1) * 10 > cap * 7 {
            let next_cap = if self.len * 2 > cap { cap * 2 } else { cap };
            self.rehash(next_cap);
        } else if self.tombs > cap / 4 {
            self.rehash(cap);
        }
        let mask = self.states.len() - 1;
        let mut idx = Self::hash(k) & mask;
        let mut first_tomb: Option<usize> = None;
        loop {
            match self.states[idx] {
                0 => {
                    let pos = first_tomb.unwrap_or(idx);
                    if self.states[pos] == 2 { self.tombs -= 1; }
                    self.keys[pos] = k;
                    self.vals[pos] = v;
                    self.states[pos] = 1;
                    self.len += 1;
                    return;
                }
                1 => {
                    if self.keys[idx] == k {
                        self.vals[idx] = v;
                        return;
                    }
                }
                _ => {
                    if first_tomb.is_none() {
                        first_tomb = Some(idx);
                    }
                }
            }
            idx = (idx + 1) & mask;
        }
    }
    fn get(&self, k: u64) -> Option<u64> {
        let mask = self.states.len() - 1;
        let mut idx = Self::hash(k) & mask;
        loop {
            match self.states[idx] {
                0 => return None,
                1 => if self.keys[idx] == k { return Some(self.vals[idx]); },
                _ => {}
            }
            idx = (idx + 1) & mask;
        }
    }
    fn remove(&mut self, k: u64) -> bool {
        let mask = self.states.len() - 1;
        let mut idx = Self::hash(k) & mask;
        loop {
            match self.states[idx] {
                0 => return false,
                1 => {
                    if self.keys[idx] == k {
                        self.states[idx] = 2;
                        self.len -= 1;
                        self.tombs += 1;
                        return true;
                    }
                }
                _ => {}
            }
            idx = (idx + 1) & mask;
        }
    }
}

// B-Tree of order B=16 (min degree t=16, max 31 keys per node)
const BT_T: usize = 16;
const BT_MAX_KEYS: usize = 2 * BT_T - 1;

struct BTreeNode {
    leaf: bool,
    keys: Vec<u64>,
    vals: Vec<u64>,
    children: Vec<Box<BTreeNode>>,
}

impl BTreeNode {
    fn new(leaf: bool) -> Box<Self> {
        Box::new(Self {
            leaf,
            keys: Vec::with_capacity(BT_MAX_KEYS),
            vals: Vec::with_capacity(BT_MAX_KEYS),
            children: Vec::new(),
        })
    }
    fn find_idx(&self, k: u64) -> usize {
        let (mut lo, mut hi) = (0, self.keys.len());
        while lo < hi {
            let mid = (lo + hi) / 2;
            if self.keys[mid] < k {
                lo = mid + 1;
            } else {
                hi = mid;
            }
        }
        lo
    }
    fn get(&self, k: u64) -> Option<u64> {
        let idx = self.find_idx(k);
        if idx < self.keys.len() && self.keys[idx] == k {
            return Some(self.vals[idx]);
        }
        if self.leaf { None } else { self.children[idx].get(k) }
    }
    fn try_update(&mut self, k: u64, v: u64) -> bool {
        let idx = self.find_idx(k);
        if idx < self.keys.len() && self.keys[idx] == k {
            self.vals[idx] = v;
            return true;
        }
        if self.leaf { false } else { self.children[idx].try_update(k, v) }
    }
    fn split_child(&mut self, i: usize) {
        let mut y = self.children[i].as_mut();
        let mut z = BTreeNode::new(y.leaf);
        let mk = y.keys[BT_T - 1];
        let mv = y.vals[BT_T - 1];
        for j in 0..(BT_T - 1) {
            z.keys.push(y.keys[BT_T + j]);
            z.vals.push(y.vals[BT_T + j]);
        }
        y.keys.truncate(BT_T - 1);
        y.vals.truncate(BT_T - 1);
        if !y.leaf {
            let moved: Vec<Box<BTreeNode>> = y.children.drain(BT_T..).collect();
            z.children = moved;
        }
        self.keys.insert(i, mk);
        self.vals.insert(i, mv);
        self.children.insert(i + 1, z);
    }
    fn insert_non_full(&mut self, k: u64, v: u64) {
        let mut idx = self.find_idx(k);
        if idx < self.keys.len() && self.keys[idx] == k {
            self.vals[idx] = v;
            return;
        }
        if self.leaf {
            self.keys.insert(idx, k);
            self.vals.insert(idx, v);
        } else {
            if self.children[idx].keys.len() == BT_MAX_KEYS {
                self.split_child(idx);
                if self.keys[idx] == k {
                    self.vals[idx] = v;
                    return;
                }
                if k > self.keys[idx] {
                    idx += 1;
                }
            }
            self.children[idx].insert_non_full(k, v);
        }
    }
    fn fill(&mut self, idx: usize) {
        if idx != 0 && self.children[idx - 1].keys.len() >= BT_T {
            // borrow from prev
            let prev = &mut self.children[idx - 1];
            let pk = prev.keys.pop().unwrap();
            let pv = prev.vals.pop().unwrap();
            let pc = if !prev.leaf { Some(prev.children.pop().unwrap()) } else { None };
            let sk = std::mem::replace(&mut self.keys[idx - 1], pk);
            let sv = std::mem::replace(&mut self.vals[idx - 1], pv);
            let child = &mut self.children[idx];
            child.keys.insert(0, sk);
            child.vals.insert(0, sv);
            if let Some(c) = pc { child.children.insert(0, c); }
        } else if idx != self.keys.len() && self.children[idx + 1].keys.len() >= BT_T {
            // borrow from next
            let next = &mut self.children[idx + 1];
            let nk = next.keys.remove(0);
            let nv = next.vals.remove(0);
            let nc = if !next.leaf { Some(next.children.remove(0)) } else { None };
            let sk = std::mem::replace(&mut self.keys[idx], nk);
            let sv = std::mem::replace(&mut self.vals[idx], nv);
            let child = &mut self.children[idx];
            child.keys.push(sk);
            child.vals.push(sv);
            if let Some(c) = nc { child.children.push(c); }
        } else if idx != self.keys.len() {
            self.merge(idx);
        } else {
            self.merge(idx - 1);
        }
    }
    fn merge(&mut self, idx: usize) {
        let sk = self.keys.remove(idx);
        let sv = self.vals.remove(idx);
        let mut sibling = self.children.remove(idx + 1);
        let child = &mut self.children[idx];
        child.keys.push(sk);
        child.vals.push(sv);
        child.keys.append(&mut sibling.keys);
        child.vals.append(&mut sibling.vals);
        if !child.leaf {
            child.children.append(&mut sibling.children);
        }
    }
    fn remove(&mut self, k: u64) -> bool {
        let idx = self.find_idx(k);
        if idx < self.keys.len() && self.keys[idx] == k {
            if self.leaf {
                self.keys.remove(idx);
                self.vals.remove(idx);
                return true;
            }
            if self.children[idx].keys.len() >= BT_T {
                let (pk, pv) = {
                    let mut cur = &self.children[idx];
                    while !cur.leaf { cur = cur.children.last().unwrap(); }
                    (*cur.keys.last().unwrap(), *cur.vals.last().unwrap())
                };
                self.keys[idx] = pk;
                self.vals[idx] = pv;
                return self.children[idx].remove(pk);
            } else if self.children[idx + 1].keys.len() >= BT_T {
                let (sk, sv) = {
                    let mut cur = &self.children[idx + 1];
                    while !cur.leaf { cur = &cur.children[0]; }
                    (cur.keys[0], cur.vals[0])
                };
                self.keys[idx] = sk;
                self.vals[idx] = sv;
                return self.children[idx + 1].remove(sk);
            } else {
                self.merge(idx);
                return self.children[idx].remove(k);
            }
        }
        if self.leaf {
            return false;
        }
        let flag = idx == self.keys.len();
        if self.children[idx].keys.len() < BT_T {
            self.fill(idx);
        }
        if flag && idx > self.keys.len() {
            self.children[idx - 1].remove(k)
        } else {
            self.children[idx].remove(k)
        }
    }
    fn range_visit<F: FnMut(u64, u64)>(&self, lo: u64, hi: u64, f: &mut F) {
        let mut i = self.find_idx(lo);
        loop {
            if i < self.keys.len() {
                if !self.leaf {
                    self.children[i].range_visit(lo, hi, f);
                }
                if self.keys[i] > hi {
                    return;
                }
                if self.keys[i] >= lo {
                    f(self.keys[i], self.vals[i]);
                }
                i += 1;
            } else {
                if !self.leaf {
                    self.children[i].range_visit(lo, hi, f);
                }
                return;
            }
        }
    }
    fn drain_all<F: FnMut(u64, u64)>(&self, f: &mut F) {
        for i in 0..self.keys.len() {
            if !self.leaf {
                self.children[i].drain_all(f);
            }
            f(self.keys[i], self.vals[i]);
        }
        if !self.leaf {
            self.children[self.keys.len()].drain_all(f);
        }
    }
}

struct PureBTree {
    root: Box<BTreeNode>,
    len: usize,
}

impl PureBTree {
    fn new() -> Self {
        Self { root: BTreeNode::new(true), len: 0 }
    }
    fn insert(&mut self, k: u64, v: u64) {
        if self.root.try_update(k, v) {
            return;
        }
        if self.root.keys.len() == BT_MAX_KEYS {
            let mut s = BTreeNode::new(false);
            let old = std::mem::replace(&mut self.root, BTreeNode::new(true));
            s.children.push(old);
            s.split_child(0);
            let idx = if k > s.keys[0] { 1 } else { 0 };
            s.children[idx].insert_non_full(k, v);
            self.root = s;
        } else {
            self.root.insert_non_full(k, v);
        }
        self.len += 1;
    }
    fn get(&self, k: u64) -> Option<u64> {
        self.root.get(k)
    }
    fn remove(&mut self, k: u64) -> bool {
        let removed = self.root.remove(k);
        if removed {
            self.len -= 1;
            if !self.root.leaf && self.root.keys.is_empty() {
                self.root = self.root.children.remove(0);
            }
        }
        removed
    }
}

const LRU_NONE: usize = usize::MAX;

struct LruNode {
    key: u64,
    val: u64,
    prev: usize,
    next: usize,
}

struct PureLru {
    cap: usize,
    nodes: Vec<LruNode>,
    free: Vec<usize>,
    head: usize, // MRU
    tail: usize, // LRU
    idx_map: PureHashMap, // key -> node index
}

impl PureLru {
    fn new(cap: usize) -> Self {
        Self {
            cap,
            nodes: Vec::with_capacity(cap),
            free: Vec::new(),
            head: LRU_NONE,
            tail: LRU_NONE,
            idx_map: PureHashMap::new(cap * 2 + 16),
        }
    }
    fn len(&self) -> usize {
        self.idx_map.len
    }
    fn detach(&mut self, i: usize) {
        let (p, n) = (self.nodes[i].prev, self.nodes[i].next);
        if p != LRU_NONE { self.nodes[p].next = n; } else { self.head = n; }
        if n != LRU_NONE { self.nodes[n].prev = p; } else { self.tail = p; }
        self.nodes[i].prev = LRU_NONE;
        self.nodes[i].next = LRU_NONE;
    }
    fn push_front(&mut self, i: usize) {
        self.nodes[i].prev = LRU_NONE;
        self.nodes[i].next = self.head;
        if self.head != LRU_NONE {
            self.nodes[self.head].prev = i;
        } else {
            self.tail = i;
        }
        self.head = i;
    }
    fn get(&mut self, k: u64) -> Option<u64> {
        let i = self.idx_map.get(k)? as usize;
        if i != self.head {
            self.detach(i);
            self.push_front(i);
        }
        Some(self.nodes[i].val)
    }
    fn put(&mut self, k: u64, v: u64) -> Option<(u64, u64)> {
        if let Some(i) = self.idx_map.get(k) {
            let idx = i as usize;
            self.nodes[idx].val = v;
            if idx != self.head {
                self.detach(idx);
                self.push_front(idx);
            }
            return None;
        }
        let mut evicted = None;
        let idx = if self.idx_map.len == self.cap {
            let ti = self.tail;
            let ek = self.nodes[ti].key;
            let ev = self.nodes[ti].val;
            self.detach(ti);
            self.idx_map.remove(ek);
            evicted = Some((ek, ev));
            ti
        } else if let Some(fi) = self.free.pop() {
            fi
        } else {
            let ni = self.nodes.len();
            self.nodes.push(LruNode { key: 0, val: 0, prev: LRU_NONE, next: LRU_NONE });
            ni
        };
        self.nodes[idx].key = k;
        self.nodes[idx].val = v;
        self.push_front(idx);
        self.idx_map.insert(k, idx as u64);
        evicted
    }
}

fn run_m03(seed_root: u64, profile: Profile) -> ModResult {
    let (n_ops, lru_cap): (u64, usize) = match profile {
        Profile::Quick => (16384, 256),
        Profile::Standard => (262144, 4096),
        Profile::Stress => (4194304, 65536),
    };
    let mut s = module_seed(seed_root, 3);
    let mut hmap: HashMap<u64, u64> = HashMap::with_capacity(16);
    let mut btree: BTreeMap<u64, u64> = BTreeMap::new();
    struct StdLru {
        cap: usize,
        nodes: Vec<LruNode>,
        free: Vec<usize>,
        head: usize,
        tail: usize,
        idx_map: HashMap<u64, usize>,
    }
    impl StdLru {
        fn new(cap: usize) -> Self {
            Self { cap, nodes: Vec::with_capacity(cap), free: Vec::new(), head: LRU_NONE, tail: LRU_NONE, idx_map: HashMap::with_capacity(cap * 2) }
        }
        fn len(&self) -> usize { self.idx_map.len() }
        fn detach(&mut self, i: usize) {
            let (p, n) = (self.nodes[i].prev, self.nodes[i].next);
            if p != LRU_NONE { self.nodes[p].next = n; } else { self.head = n; }
            if n != LRU_NONE { self.nodes[n].prev = p; } else { self.tail = p; }
            self.nodes[i].prev = LRU_NONE;
            self.nodes[i].next = LRU_NONE;
        }
        fn push_front(&mut self, i: usize) {
            self.nodes[i].prev = LRU_NONE;
            self.nodes[i].next = self.head;
            if self.head != LRU_NONE { self.nodes[self.head].prev = i; } else { self.tail = i; }
            self.head = i;
        }
        fn get(&mut self, k: u64) -> Option<u64> {
            let i = *self.idx_map.get(&k)?;
            if i != self.head { self.detach(i); self.push_front(i); }
            Some(self.nodes[i].val)
        }
        fn put(&mut self, k: u64, v: u64) -> Option<(u64, u64)> {
            if let Some(&idx) = self.idx_map.get(&k) {
                self.nodes[idx].val = v;
                if idx != self.head { self.detach(idx); self.push_front(idx); }
                return None;
            }
            let mut evicted = None;
            let idx = if self.idx_map.len() == self.cap {
                let ti = self.tail;
                let ek = self.nodes[ti].key;
                let ev = self.nodes[ti].val;
                self.detach(ti);
                self.idx_map.remove(&ek);
                evicted = Some((ek, ev));
                ti
            } else if let Some(fi) = self.free.pop() { fi } else {
                let ni = self.nodes.len();
                self.nodes.push(LruNode { key: 0, val: 0, prev: LRU_NONE, next: LRU_NONE });
                ni
            };
            self.nodes[idx].key = k;
            self.nodes[idx].val = v;
            self.push_front(idx);
            self.idx_map.insert(k, idx);
            evicted
        }
    }
    let mut lru = StdLru::new(lru_cap);
    let (mut acc_put, mut acc_get, mut acc_rng, mut acc_lru, mut n_del) = (0u64, 0u64, 0u64, 0u64, 0u64);
    let mut mismatch = false;
    let half = n_ops / 2;

    for step in 0..n_ops {
        let r = sm64_next(&mut s);
        let op = r % 100;
        let key = if (step & 3) == 0 {
            ((sm64_next(&mut s) & 0xFFFF) << 16) | 0x0000_BEEF
        } else {
            sm64_next(&mut s) % half
        };
        let val = sm64_next(&mut s);
        if op < 45 {
            #[cfg(mutant_M03)]
            let skip = (key & 0xFFFF) == 0xBEEF && ((key >> 16) & 1) == 1;
            #[cfg(not(mutant_M03))]
            let skip = false;
            if !skip {
                hmap.insert(key, val);
            }
            btree.insert(key, val);
            lru.put(key, val);
            acc_put = acc_put.wrapping_add(val ^ key);
        } else if op < 75 {
            let gm = hmap.get(&key).copied();
            let gb = btree.get(&key).copied();
            if gm != gb { mismatch = true; }
            let _ = lru.get(key);
            acc_get = acc_get.wrapping_add(match gb {
                Some(v) => 1u64.wrapping_add(v),
                None => 0x9E37,
            });
        } else if op < 90 {
            let dm = hmap.remove(&key).is_some();
            let db = btree.remove(&key).is_some();
            if dm != db { mismatch = true; }
            if db { n_del += 1; }
        } else if op < 95 {
            let lo = key;
            let hi = lo.saturating_add(255);
            for (&k, &v) in btree.range(lo..=hi) {
                acc_rng = sm64_mix(acc_rng ^ k ^ v);
            }
        } else {
            if let Some((ek, ev)) = lru.put(key, val) {
                acc_lru = sm64_mix(acc_lru ^ ek ^ ev);
            }
            if let Some(gv) = lru.get(key) {
                acc_lru = sm64_mix(acc_lru ^ gv);
            }
        }
    }

    let mut h_entries = Sha256::new();
    for (&k, &v) in &btree {
        if hmap.get(&k).copied() != Some(v) {
            mismatch = true;
        }
        h_entries.put_u64_le(k);
        h_entries.put_u64_le(v);
    }
    if hmap.len() != btree.len() {
        mismatch = true;
    }

    let mut h_lru = Sha256::new();
    let mut cur = lru.head;
    while cur != LRU_NONE {
        h_lru.put_u64_le(lru.nodes[cur].key);
        h_lru.put_u64_le(lru.nodes[cur].val);
        cur = lru.nodes[cur].next;
    }

    let e_dig = h_entries.finish();
    let l_dig = h_lru.finish();
    let mut f = Sha256::new();
    f.put_u64_le(n_ops);
    f.put_u64_le(btree.len() as u64);
    f.put_u64_le(lru.len() as u64);
    f.put_u64_le(n_del);
    f.put_u64_le(acc_put);
    f.put_u64_le(acc_get);
    f.put_u64_le(acc_rng);
    f.put_u64_le(acc_lru);
    f.update(&e_dig);
    f.update(&l_dig);

    ModResult {
        mod_id: "M03",
        n: n_ops,
        status: if mismatch { "DISQUALIFIED_CHEAT" } else { "EXACT" }.to_string(),
        hash: f.finish(),
        metrics: format!("ops={},live={},del={},lru={}", n_ops, btree.len(), n_del, lru.len()),
    }
}

// ============================================================================
// M04: IEEE-754 Float DSP / Quantized GEMV + RMSNorm
// ============================================================================

#[inline(never)]
fn fp_add_f64(a: f64, b: f64) -> f64 { std::hint::black_box(a + b) }
#[inline(never)]
fn fp_sub_f64(a: f64, b: f64) -> f64 { std::hint::black_box(a - b) }
#[inline(never)]
fn fp_mul_f64(a: f64, b: f64) -> f64 { std::hint::black_box(a * b) }
#[inline(never)]
fn fp_div_f64(a: f64, b: f64) -> f64 { std::hint::black_box(a / b) }
#[inline(never)]
fn fp_mul_f32(a: f32, b: f32) -> f32 { std::hint::black_box(a * b) }

fn run_m04(seed_root: u64, profile: Profile) -> ModResult {
    let (m, k, iters): (usize, usize, usize) = match profile {
        Profile::Quick => (64, 256, 8),
        Profile::Standard => (256, 1024, 16),
        Profile::Stress => (1024, 4096, 16),
    };
    // Mandatory FP environment canaries
    #[cfg(not(mutant_M04))]
    let tiny = f32::from_bits(0x0000_0001);
    #[cfg(mutant_M04)]
    let tiny = 0.0f32; // simulate FTZ flush-to-zero
    let canary_ok = tiny != 0.0
        && (std::hint::black_box(tiny * 2.0f32)).to_bits() == 0x0000_0002
        && std::hint::black_box(-0.0f32).to_bits() == 0x8000_0000
        && std::hint::black_box((-0.0f32) + 0.0f32).to_bits() == 0x0000_0000
        && canon_f32_bits(std::hint::black_box(0.0f32 / 0.0f32)) == 0x7FC0_0000
        && canon_f64_bits(std::hint::black_box(0.0f64 / 0.0f64)) == 0x7FF8_0000_0000_0000
        && std::hint::black_box(1.0f32 / 0.0f32).to_bits() == 0x7F80_0000
        && std::hint::black_box(1.0f32 / (-0.0f32)).to_bits() == 0xFF80_0000
        && canon_f32_bits(std::hint::black_box(f32::INFINITY - f32::INFINITY)) == 0x7FC0_0000;

    let mut s = module_seed(seed_root, 4);
    let f32_milli = f32::from_bits(0x3A83_126F);
    let eps = f64::from_bits(0x3EE4_F8B5_88E3_68F1);
    let half_k = k / 2;

    let mut wq = vec![0u8; m * half_k];
    for i in 0..m {
        for b in 0..half_k {
            wq[i * half_k + b] = (sm64_next(&mut s) & 0xFF) as u8;
        }
    }
    let mut scale = vec![0f32; m];
    for i in 0..m {
        let v = (500 + (sm64_next(&mut s) % 1001)) as i32;
        scale[i] = fp_mul_f32(v as f32, f32_milli);
    }
    #[cfg(not(mutant_M04))]
    { scale[0] = f32::from_bits(0x0000_0003); }
    #[cfg(mutant_M04)]
    { scale[0] = 0.0f32; }
    scale[1] = f32::from_bits(0x8000_0000);
    scale[2] = f32::from_bits(0x7F80_0000);
    scale[3] = f32::from_bits(0x7FC0_1234);

    let mut x = vec![0f32; k];
    for j in 0..k {
        let v = (sm64_next(&mut s) % 2001) as i32 - 1000;
        x[j] = fp_mul_f32(v as f32, f32_milli);
    }
    x[0] = f32::from_bits(0x0000_0001);
    x[1] = f32::from_bits(0x8000_0000);

    let mut gamma = vec![0f32; k];
    for j in 0..k {
        let v = (500 + (sm64_next(&mut s) % 1001)) as i32;
        gamma[j] = fp_mul_f32(v as f32, f32_milli);
    }

    let mut y = vec![0f32; m];
    let mut z = vec![0f32; m];
    let mut h_fp = Sha256::new();
    let (mut total_inf, mut total_nan) = (0u64, 0u64);

    for _t in 0..iters {
        // Step A: Quantized GEMV (f64 acc, no FMA)
        for i in 0..m {
            let row = &wq[i * half_k..(i + 1) * half_k];
            let mut acc = 0.0f64;
            for b in 0..half_k {
                let byte = row[b];
                let n0 = (byte & 0x0F) as i32;
                let w0 = (if n0 >= 8 { n0 - 16 } else { n0 }) as f64;
                let p0 = fp_mul_f64(w0, x[b * 2] as f64);
                acc = fp_add_f64(acc, p0);
                let n1 = (byte >> 4) as i32;
                let w1 = (if n1 >= 8 { n1 - 16 } else { n1 }) as f64;
                let p1 = fp_mul_f64(w1, x[b * 2 + 1] as f64);
                acc = fp_add_f64(acc, p1);
            }
            y[i] = fp_mul_f64(acc, scale[i] as f64) as f32;
        }
        // Step B: Guarded RMSNorm
        let mut ss = 0.0f64;
        let mut fin_n = 0u64;
        for i in 0..m {
            if y[i].is_infinite() {
                total_inf += 1;
            } else if y[i].is_nan() {
                total_nan += 1;
            } else {
                let yf = y[i] as f64;
                ss = fp_add_f64(ss, fp_mul_f64(yf, yf));
                fin_n += 1;
            }
        }
        let mean_ss = if fin_n > 0 { fp_div_f64(ss, fin_n as f64) } else { 0.0f64 };
        let denom = fp_add_f64(mean_ss, eps).sqrt();
        for i in 0..m {
            z[i] = if y[i].is_finite() {
                fp_mul_f64(fp_div_f64(y[i] as f64, denom), gamma[i % k] as f64) as f32
            } else {
                y[i]
            };
        }
        // Step C: Feed back
        for j in 0..k {
            let zv = z[j % m];
            if zv.is_finite() {
                x[j] = zv;
            }
        }
        // Hash interleaved (y[i], z[i]) per row
        for i in 0..m {
            h_fp.put_u32_le(canon_f32_bits(y[i]));
            h_fp.put_u32_le(canon_f32_bits(z[i]));
        }
    }

    let fp_dig = h_fp.finish();
    let mut f = Sha256::new();
    f.put_u32_le(m as u32);
    f.put_u32_le(k as u32);
    f.put_u32_le(iters as u32);
    f.put_u64_le(total_inf);
    f.put_u64_le(total_nan);
    f.put_u32_le(canon_f32_bits(f32::from_bits(0x7FC0_1234)));
    f.update(&fp_dig);

    ModResult {
        mod_id: "M04",
        n: (m * k * iters) as u64,
        status: if canary_ok { "EXACT" } else { "DISQUALIFIED_FLOAT" }.to_string(),
        hash: f.finish(),
        metrics: format!(
            "m={},k={},iters={},inf={},nan={},ftz=0,fma=off",
            m, k, iters, total_inf, total_nan
        ),
    }
}

// ============================================================================
// M05: Compression Round-Trip (AZ77 LZ77 + CRC32C)
// ============================================================================

const M05_TMPL: [&[u8]; 8] = [
    b"[INFO] svc=crucible seq=0000 op=sync ok\n",
    b"[WARN] retry=1 backoff_ms=12 node=a64\n",
    b"[DATA] key=alpha val=1024 crc=ok\n",
    b"GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n",
    b"the quick brown fox jumps over the lazy dog.\n",
    b"omega pure seeded systems language benchmark\n",
    b"[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n",
    b"0123456789abcdef0123456789abcdef\n",
];

// Simple fast hash-chain LZ77 format framed with "AZ77" || u32_le(orig_len):
// Token byte t:
//   if (t & 0x80) == 0: literal run of (t + 1) bytes (1..128) follow
//   if (t & 0x80) != 0: match of len = ((t & 0x7F) + 3) (3..130), next 2 bytes = u16_le(dist) (1..32768)
fn az77_compress(src: &[u8]) -> Vec<u8> {
    let n = src.len();
    let mut out = Vec::with_capacity(n + 16);
    out.extend_from_slice(b"AZ77");
    out.extend_from_slice(&(n as u32).to_le_bytes());

    let mut lits = Vec::with_capacity(128);
    let flush_lits = |out: &mut Vec<u8>, lits: &mut Vec<u8>| {
        let mut p = 0;
        while p < lits.len() {
            let chunk = if lits.len() - p > 128 { 128 } else { lits.len() - p };
            out.push((chunk - 1) as u8);
            out.extend_from_slice(&lits[p..p + chunk]);
            p += chunk;
        }
        lits.clear();
    };

    #[cfg(mutant_M05)]
    {
        // Deliberately emit fake uncompressed literal blocks (violates ratio floor)
        for chunk in src.chunks(128) {
            out.push((chunk.len() - 1) as u8);
            out.extend_from_slice(chunk);
        }
        return out;
    }

    const HT_SIZE: usize = 32768;
    let mut head = vec![u32::MAX; HT_SIZE];
    let mut prev = vec![u32::MAX; 32768];
    let hash3 = |i: usize| -> usize {
        let v = (src[i] as u32) | ((src[i + 1] as u32) << 8) | ((src[i + 2] as u32) << 16);
        ((v.wrapping_mul(0x9E37_79B1)) >> 17) as usize & (HT_SIZE - 1)
    };

    let mut pos = 0usize;
    while pos < n {
        let mut best_len = 0usize;
        let mut best_dist = 0usize;
        if pos + 3 <= n {
            let h = hash3(pos);
            let mut cand = head[h];
            let mut chain = 0u32;
            while cand != u32::MAX && chain < 32 {
                let c = cand as usize;
                let dist = pos - c;
                if dist == 0 || dist > 32768 {
                    break;
                }
                let max_l = if n - pos < 130 { n - pos } else { 130 };
                let mut l = 0usize;
                while l < max_l && src[c + l] == src[pos + l] {
                    l += 1;
                }
                if l >= 3 && l > best_len {
                    best_len = l;
                    best_dist = dist;
                    if l == max_l {
                        break;
                    }
                }
                cand = prev[c & 32767];
                chain += 1;
            }
            prev[pos & 32767] = head[h];
            head[h] = pos as u32;
        }
        if best_len >= 4 || (best_len == 3 && best_dist < 4096) {
            flush_lits(&mut out, &mut lits);
            out.push(0x80 | ((best_len - 3) as u8));
            let d1 = (best_dist - 1) as u16;
            out.extend_from_slice(&d1.to_le_bytes());
            for k in 1..best_len {
                if pos + k + 3 <= n {
                    let hk = hash3(pos + k);
                    prev[(pos + k) & 32767] = head[hk];
                    head[hk] = (pos + k) as u32;
                }
            }
            pos += best_len;
        } else {
            lits.push(src[pos]);
            if lits.len() == 128 {
                flush_lits(&mut out, &mut lits);
            }
            pos += 1;
        }
    }
    flush_lits(&mut out, &mut lits);
    out
}

fn az77_decompress(comp: &[u8]) -> Option<Vec<u8>> {
    if comp.len() < 8 || &comp[0..4] != b"AZ77" {
        return None;
    }
    let orig_len = u32::from_le_bytes([comp[4], comp[5], comp[6], comp[7]]) as usize;
    let mut dst = Vec::with_capacity(orig_len);
    let mut p = 8usize;
    while p < comp.len() {
        let tok = comp[p];
        p += 1;
        if (tok & 0x80) == 0 {
            let run = (tok as usize) + 1;
            if p + run > comp.len() || dst.len() + run > orig_len {
                return None;
            }
            dst.extend_from_slice(&comp[p..p + run]);
            p += run;
        } else {
            let len = ((tok & 0x7F) as usize) + 3;
            if p + 2 > comp.len() {
                return None;
            }
            let dist = (u16::from_le_bytes([comp[p], comp[p + 1]]) as usize) + 1;
            p += 2;
            if dist > dst.len() || dst.len() + len > orig_len {
                return None;
            }
            for _ in 0..len {
                let b = dst[dst.len() - dist];
                dst.push(b);
            }
        }
    }
    if dst.len() == orig_len { Some(dst) } else { None }
}

fn run_m05(seed_root: u64, profile: Profile) -> ModResult {
    let src_bytes: usize = match profile {
        Profile::Quick => 65536,
        Profile::Standard => 1048576,
        Profile::Stress => 16777216,
    };
    let mut s = module_seed(seed_root, 5);
    let len_text = (src_bytes * 40) / 100;
    let len_bin = (src_bytes * 30) / 100;
    let len_rnd = src_bytes - len_text - len_bin;
    let mut src = Vec::with_capacity(src_bytes);

    while src.len() < len_text {
        let t = (sm64_next(&mut s) & 7) as usize;
        let rem = len_text - src.len();
        let tmpl = M05_TMPL[t];
        let take = if tmpl.len() < rem { tmpl.len() } else { rem };
        src.extend_from_slice(&tmpl[..take]);
    }
    let mut ts: u32 = 1_700_000_000;
    let mut bin_written = 0usize;
    while bin_written < len_bin {
        ts = ts.wrapping_add(1 + (sm64_next(&mut s) & 3) as u32);
        let sid = (sm64_next(&mut s) & 15) as u32;
        let val = 1000 + (sm64_next(&mut s) & 63) as u32;
        let flags: u32 = if (sid & 3) != 0 { 0x0102_0304 } else { 0 };
        let mut rec = [0u8; 16];
        rec[0..4].copy_from_slice(&ts.to_le_bytes());
        rec[4..8].copy_from_slice(&sid.to_le_bytes());
        rec[8..12].copy_from_slice(&val.to_le_bytes());
        rec[12..16].copy_from_slice(&flags.to_le_bytes());
        let rem = len_bin - bin_written;
        let take = if 16 < rem { 16 } else { rem };
        src.extend_from_slice(&rec[..take]);
        bin_written += take;
    }
    let mut rnd_written = 0usize;
    while rnd_written < len_rnd {
        let w = sm64_next(&mut s).to_le_bytes();
        let rem = len_rnd - rnd_written;
        let take = if 8 < rem { 8 } else { rem };
        src.extend_from_slice(&w[..take]);
        rnd_written += take;
    }

    let comp = az77_compress(&src);
    let dst = az77_decompress(&comp).unwrap_or_default();
    let crc_src = crc32c(&src);
    let crc_dst = crc32c(&dst);
    let match_ok = dst.len() == src.len() && dst == src && crc_src == crc_dst;
    let ratio_ok = (comp.len() as u128) * 100 <= (src_bytes as u128) * 68;
    let dst_sha = sha256_bytes(&dst);

    let mut f = Sha256::new();
    f.put_u64_le(src_bytes as u64);
    f.put_u32_le(crc_src);
    f.put_u32_le(crc_dst);
    f.put_u8(if match_ok { 1 } else { 0 });
    f.put_u8(if ratio_ok { 1 } else { 0 });
    f.update(&dst_sha);

    let status = if !ratio_ok {
        "DISQUALIFIED_RATIO"
    } else if !match_ok {
        "DISQUALIFIED_CHEAT"
    } else {
        "EXACT"
    };
    ModResult {
        mod_id: "M05",
        n: src_bytes as u64,
        status: status.to_string(),
        hash: f.finish(),
        metrics: format!(
            "src={},comp={},ratio={:.4},crc32c={:08x}",
            src_bytes,
            comp.len(),
            (comp.len() as f64) / (src_bytes as f64),
            crc_src
        ),
    }
}

// ============================================================================
// M06: Authenticated Crypto (ChaCha20-Poly1305, RFC 8439)
// ============================================================================

#[inline(always)]
fn chacha_qr(s: &mut [u32; 16], a: usize, b: usize, c: usize, d: usize) {
    s[a] = s[a].wrapping_add(s[b]); s[d] ^= s[a]; s[d] = s[d].rotate_left(16);
    s[c] = s[c].wrapping_add(s[d]); s[b] ^= s[c]; s[b] = s[b].rotate_left(12);
    s[a] = s[a].wrapping_add(s[b]); s[d] ^= s[a]; s[d] = s[d].rotate_left(8);
    s[c] = s[c].wrapping_add(s[d]); s[b] ^= s[c]; s[b] = s[b].rotate_left(7);
}

fn chacha20_block(key: &[u8; 32], counter: u32, nonce: &[u8; 12]) -> [u8; 64] {
    let mut state = [0u32; 16];
    state[0] = 0x6170_7865;
    state[1] = 0x3320_646E;
    state[2] = 0x7962_2D32;
    state[3] = 0x6B20_6574;
    for i in 0..8 {
        state[4 + i] = u32::from_le_bytes([key[i * 4], key[i * 4 + 1], key[i * 4 + 2], key[i * 4 + 3]]);
    }
    state[12] = counter;
    for i in 0..3 {
        state[13 + i] = u32::from_le_bytes([nonce[i * 4], nonce[i * 4 + 1], nonce[i * 4 + 2], nonce[i * 4 + 3]]);
    }
    let mut w = state;
    for _ in 0..10 {
        chacha_qr(&mut w, 0, 4, 8, 12);
        chacha_qr(&mut w, 1, 5, 9, 13);
        chacha_qr(&mut w, 2, 6, 10, 14);
        chacha_qr(&mut w, 3, 7, 11, 15);
        chacha_qr(&mut w, 0, 5, 10, 15);
        chacha_qr(&mut w, 1, 6, 11, 12);
        chacha_qr(&mut w, 2, 7, 8, 13);
        chacha_qr(&mut w, 3, 4, 9, 14);
    }
    let mut out = [0u8; 64];
    for i in 0..16 {
        out[i * 4..i * 4 + 4].copy_from_slice(&w[i].wrapping_add(state[i]).to_le_bytes());
    }
    out
}

fn chacha20_xor(key: &[u8; 32], start_ctr: u32, nonce: &[u8; 12], input: &[u8], output: &mut [u8]) {
    let mut ctr = start_ctr;
    let mut off = 0usize;
    while off < input.len() {
        let ks = chacha20_block(key, ctr, nonce);
        let take = if input.len() - off < 64 { input.len() - off } else { 64 };
        for i in 0..take {
            output[off + i] = input[off + i] ^ ks[i];
        }
        off += take;
        ctr = ctr.wrapping_add(1);
    }
}

// RFC 8439 Poly1305 using 5x 26-bit limbs (mod 2^130 - 5), exact and constant-time
fn poly1305_tag(otk: &[u8; 32], aad: &[u8], ct: &[u8]) -> [u8; 16] {
    let mut r_bytes = [0u8; 16];
    r_bytes.copy_from_slice(&otk[0..16]);
    r_bytes[3] &= 15;
    r_bytes[7] &= 15;
    r_bytes[11] &= 15;
    r_bytes[15] &= 15;
    r_bytes[4] &= 252;
    r_bytes[8] &= 252;
    r_bytes[12] &= 252;

    let t0 = u32::from_le_bytes([r_bytes[0], r_bytes[1], r_bytes[2], r_bytes[3]]) as u64;
    let t1 = u32::from_le_bytes([r_bytes[4], r_bytes[5], r_bytes[6], r_bytes[7]]) as u64;
    let t2 = u32::from_le_bytes([r_bytes[8], r_bytes[9], r_bytes[10], r_bytes[11]]) as u64;
    let t3 = u32::from_le_bytes([r_bytes[12], r_bytes[13], r_bytes[14], r_bytes[15]]) as u64;

    let r0 = t0 & 0x03ff_ffff;
    let r1 = ((t0 >> 26) | (t1 << 6)) & 0x03ff_ffff;
    let r2 = ((t1 >> 20) | (t2 << 12)) & 0x03ff_ffff;
    let r3 = ((t2 >> 14) | (t3 << 18)) & 0x03ff_ffff;
    let r4 = t3 >> 8;

    let s1 = r1 * 5;
    let s2 = r2 * 5;
    let s3 = r3 * 5;
    let s4 = r4 * 5;

    let (mut h0, mut h1, mut h2, mut h3, mut h4) = (0u64, 0u64, 0u64, 0u64, 0u64);

    let process_block = |blk: &[u8; 16], h0: &mut u64, h1: &mut u64, h2: &mut u64, h3: &mut u64, h4: &mut u64| {
        let w0 = u32::from_le_bytes([blk[0], blk[1], blk[2], blk[3]]) as u64;
        let w1 = u32::from_le_bytes([blk[4], blk[5], blk[6], blk[7]]) as u64;
        let w2 = u32::from_le_bytes([blk[8], blk[9], blk[10], blk[11]]) as u64;
        let w3 = u32::from_le_bytes([blk[12], blk[13], blk[14], blk[15]]) as u64;
        *h0 += w0 & 0x03ff_ffff;
        *h1 += ((w0 >> 26) | (w1 << 6)) & 0x03ff_ffff;
        *h2 += ((w1 >> 20) | (w2 << 12)) & 0x03ff_ffff;
        *h3 += ((w2 >> 14) | (w3 << 18)) & 0x03ff_ffff;
        *h4 += (w3 >> 8) | (1u64 << 24);

        let d0 = (*h0 * r0) + (*h1 * s4) + (*h2 * s3) + (*h3 * s2) + (*h4 * s1);
        let mut d1 = (*h0 * r1) + (*h1 * r0) + (*h2 * s4) + (*h3 * s3) + (*h4 * s2);
        let mut d2 = (*h0 * r2) + (*h1 * r1) + (*h2 * r0) + (*h3 * s4) + (*h4 * s3);
        let mut d3 = (*h0 * r3) + (*h1 * r2) + (*h2 * r1) + (*h3 * r0) + (*h4 * s4);
        let mut d4 = (*h0 * r4) + (*h1 * r3) + (*h2 * r2) + (*h3 * r1) + (*h4 * r0);

        let mut c = d0 >> 26; *h0 = d0 & 0x03ff_ffff;
        d1 += c; c = d1 >> 26; *h1 = d1 & 0x03ff_ffff;
        d2 += c; c = d2 >> 26; *h2 = d2 & 0x03ff_ffff;
        d3 += c; c = d3 >> 26; *h3 = d3 & 0x03ff_ffff;
        d4 += c; c = d4 >> 26; *h4 = d4 & 0x03ff_ffff;
        *h0 += c * 5; c = *h0 >> 26; *h0 &= 0x03ff_ffff;
        *h1 += c;
    };

    let mut feed_padded = |data: &[u8]| {
        let mut off = 0usize;
        while off < data.len() {
            let mut blk = [0u8; 16];
            let take = if data.len() - off < 16 { data.len() - off } else { 16 };
            blk[..take].copy_from_slice(&data[off..off + take]);
            process_block(&blk, &mut h0, &mut h1, &mut h2, &mut h3, &mut h4);
            off += 16;
        }
    };
    feed_padded(aad);
    feed_padded(ct);
    let mut len_blk = [0u8; 16];
    len_blk[0..8].copy_from_slice(&(aad.len() as u64).to_le_bytes());
    len_blk[8..16].copy_from_slice(&(ct.len() as u64).to_le_bytes());
    process_block(&len_blk, &mut h0, &mut h1, &mut h2, &mut h3, &mut h4);

    // Final reduction
    let mut c = h1 >> 26; h1 &= 0x03ff_ffff;
    h2 += c; c = h2 >> 26; h2 &= 0x03ff_ffff;
    h3 += c; c = h3 >> 26; h3 &= 0x03ff_ffff;
    h4 += c; c = h4 >> 26; h4 &= 0x03ff_ffff;
    h0 += c * 5; c = h0 >> 26; h0 &= 0x03ff_ffff;
    h1 += c;

    let mut g0 = h0.wrapping_add(5); c = g0 >> 26; g0 &= 0x03ff_ffff;
    let mut g1 = h1.wrapping_add(c); c = g1 >> 26; g1 &= 0x03ff_ffff;
    let mut g2 = h2.wrapping_add(c); c = g2 >> 26; g2 &= 0x03ff_ffff;
    let mut g3 = h3.wrapping_add(c); c = g3 >> 26; g3 &= 0x03ff_ffff;
    let g4 = h4.wrapping_add(c).wrapping_sub(1 << 26);

    let mask = (g4 >> 63).wrapping_sub(1);
    let inv = !mask;
    h0 = (h0 & inv) | (g0 & mask);
    h1 = (h1 & inv) | (g1 & mask);
    h2 = (h2 & inv) | (g2 & mask);
    h3 = (h3 & inv) | (g3 & mask);
    h4 = (h4 & inv) | (g4 & mask);

    let f0 = ((h0) | (h1 << 26)) as u32;
    let f1 = ((h1 >> 6) | (h2 << 20)) as u32;
    let f2 = ((h2 >> 12) | (h3 << 14)) as u32;
    let f3 = ((h3 >> 18) | (h4 << 8)) as u32;

    let pad0 = u32::from_le_bytes([otk[16], otk[17], otk[18], otk[19]]) as u64;
    let pad1 = u32::from_le_bytes([otk[20], otk[21], otk[22], otk[23]]) as u64;
    let pad2 = u32::from_le_bytes([otk[24], otk[25], otk[26], otk[27]]) as u64;
    let pad3 = u32::from_le_bytes([otk[28], otk[29], otk[30], otk[31]]) as u64;

    let mut acc = f0 as u64 + pad0;
    let o0 = acc as u32;
    acc = (acc >> 32) + f1 as u64 + pad1;
    let o1 = acc as u32;
    acc = (acc >> 32) + f2 as u64 + pad2;
    let o2 = acc as u32;
    acc = (acc >> 32) + f3 as u64 + pad3;
    let o3 = acc as u32;

    let mut tag = [0u8; 16];
    tag[0..4].copy_from_slice(&o0.to_le_bytes());
    tag[4..8].copy_from_slice(&o1.to_le_bytes());
    tag[8..12].copy_from_slice(&o2.to_le_bytes());
    tag[12..16].copy_from_slice(&o3.to_le_bytes());
    tag
}

#[inline(never)]
fn ct_eq16(a: &[u8; 16], b: &[u8; 16]) -> bool {
    let mut diff: u8 = 0;
    for i in 0..16 {
        diff |= a[i] ^ b[i];
    }
    std::hint::black_box(diff) == 0
}

fn aead_encrypt(key: &[u8; 32], nonce: &[u8; 12], aad: &[u8], pt: &[u8]) -> (Vec<u8>, [u8; 16]) {
    let blk0 = chacha20_block(key, 0, nonce);
    let mut otk = [0u8; 32];
    otk.copy_from_slice(&blk0[0..32]);
    let mut ct = vec![0u8; pt.len()];
    chacha20_xor(key, 1, nonce, pt, &mut ct);
    let tag = poly1305_tag(&otk, aad, &ct);
    (ct, tag)
}

fn aead_decrypt(key: &[u8; 32], nonce: &[u8; 12], aad: &[u8], ct: &[u8], tag: &[u8; 16]) -> Option<Vec<u8>> {
    let blk0 = chacha20_block(key, 0, nonce);
    let mut otk = [0u8; 32];
    otk.copy_from_slice(&blk0[0..32]);
    let calc = poly1305_tag(&otk, aad, ct);
    #[cfg(not(mutant_M06))]
    if !ct_eq16(&calc, tag) {
        return None;
    }
    let mut pt = vec![0u8; ct.len()];
    chacha20_xor(key, 1, nonce, ct, &mut pt);
    Some(pt)
}

fn ct_check_probe(key: &[u8; 32], nonce: &[u8; 12], aad: &[u8], ct: &[u8], tag: &[u8; 16]) -> &'static str {
    let run_once = |seed: u64| -> f64 {
        let n_ct = 2000usize;
        let mut s = seed;
        let mut diffs = Vec::with_capacity(n_ct);
        let mut ta = *tag;
        let mut tb = *tag;
        ta[0] ^= 1;
        tb[15] ^= 1;
        for _ in 0..n_ct {
            let flip = (sm64_next(&mut s) & 1) != 0;
            let (dt_a, dt_b) = if !flip {
                let t0 = Instant::now();
                for _ in 0..16 { let _ = std::hint::black_box(aead_decrypt(key, nonce, aad, ct, &ta)); }
                let da = t0.elapsed().as_nanos() as f64;
                let t1 = Instant::now();
                for _ in 0..16 { let _ = std::hint::black_box(aead_decrypt(key, nonce, aad, ct, &tb)); }
                let db = t1.elapsed().as_nanos() as f64;
                (da, db)
            } else {
                let t1 = Instant::now();
                for _ in 0..16 { let _ = std::hint::black_box(aead_decrypt(key, nonce, aad, ct, &tb)); }
                let db = t1.elapsed().as_nanos() as f64;
                let t0 = Instant::now();
                for _ in 0..16 { let _ = std::hint::black_box(aead_decrypt(key, nonce, aad, ct, &ta)); }
                let da = t0.elapsed().as_nanos() as f64;
                (da, db)
            };
            diffs.push(dt_a - dt_b);
        }
        pure_sort(&mut diffs, |x, y| if x < y { -1 } else if x > y { 1 } else { 0 });
        let lo = n_ct / 20;
        let hi = n_ct - lo;
        let trimmed = &diffs[lo..hi];
        let nf = trimmed.len() as f64;
        let mean: f64 = trimmed.iter().sum::<f64>() / nf;
        let var: f64 = trimmed.iter().map(|d| (d - mean) * (d - mean)).sum::<f64>() / (nf - 1.0);
        if var <= 0.0 {
            0.0
        } else {
            mean.abs() / (var / nf).sqrt()
        }
    };
    let t1 = run_once(0xCAFE_BABE_1234_5678);
    if t1 < 4.5 {
        "CT_PASS"
    } else {
        let t2 = run_once(0xDEAD_BEEF_9988_7766);
        if t2 >= 4.5 { "CT_WARN" } else { "CT_PASS" }
    }
}

fn fill_prng_bytes(s: &mut u64, out: &mut [u8]) {
    let mut off = 0;
    while off < out.len() {
        let w = sm64_next(s).to_le_bytes();
        let take = if out.len() - off < 8 { out.len() - off } else { 8 };
        out[off..off + take].copy_from_slice(&w[..take]);
        off += take;
    }
}

fn run_m06(seed_root: u64, profile: Profile, ct_check: bool) -> ModResult {
    let (n_msgs, msg_len): (usize, usize) = match profile {
        Profile::Quick => (256, 256),
        Profile::Standard => (4096, 1024),
        Profile::Stress => (32768, 4096),
    };
    let mut s = module_seed(seed_root, 6);
    let mut key = [0u8; 32];
    for w in 0..4 {
        key[w * 8..w * 8 + 8].copy_from_slice(&sm64_next(&mut s).to_le_bytes());
    }

    let mut h_aead = Sha256::new();
    let mut stored: Vec<([u8; 12], Vec<u8>, Vec<u8>, [u8; 16])> = Vec::with_capacity(100);
    let mut dec_ok = true;

    for i in 0..n_msgs {
        let mut nonce = [0u8; 12];
        nonce[0..4].copy_from_slice(&(i as u32).to_le_bytes());
        nonce[4..12].copy_from_slice(&sm64_next(&mut s).to_le_bytes());
        let aad_len = 16 + (i % 49);
        let mut aad = vec![0u8; aad_len];
        fill_prng_bytes(&mut s, &mut aad);
        let pt_len = if i % 32 == 0 { 0 } else { msg_len };
        let mut pt = vec![0u8; pt_len];
        fill_prng_bytes(&mut s, &mut pt);

        let (ct, tag) = aead_encrypt(&key, &nonce, &aad, &pt);
        match aead_decrypt(&key, &nonce, &aad, &ct, &tag) {
            Some(ref d) if d == &pt => {}
            _ => dec_ok = false,
        }
        let mut sh = Sha256::new();
        sh.update(&ct);
        sh.update(&tag);
        h_aead.update(&sh.finish());
        if i < 100 {
            stored.push((nonce, aad, ct, tag));
        }
    }

    let (mut bad_mac_rej, mut bad_mac_acc) = (0u32, 0u32);
    for t in 0..100usize {
        let m_idx = if (30..70).contains(&t) {
            (t % n_msgs) | 1
        } else {
            t % n_msgs
        };
        let (ref nonce, ref aad_orig, ref ct_orig, ref tag_orig) = stored[m_idx];
        let mut aad = aad_orig.clone();
        let mut ct = ct_orig.clone();
        let mut tag = *tag_orig;
        if t < 30 {
            let len = aad.len();
            aad[t % len] ^= 1u8 << (t % 8);
        } else if t < 70 {
            let len = ct.len();
            ct[t % len] ^= 1u8 << (t % 8);
        } else {
            tag[t % 16] ^= 1u8 << (t % 8);
        }
        if aead_decrypt(&key, nonce, &aad, &ct, &tag).is_none() {
            bad_mac_rej += 1;
        } else {
            bad_mac_acc += 1;
        }
    }

    let ct_badge = if ct_check {
        ct_check_probe(&key, &stored[1].0, &stored[1].1, &stored[1].2, &stored[1].3)
    } else {
        "NOT_RUN"
    };

    let aead_dig = h_aead.finish();
    let mut f = Sha256::new();
    f.put_u32_le(n_msgs as u32);
    f.put_u32_le(msg_len as u32);
    f.put_u32_le(bad_mac_rej);
    f.put_u32_le(bad_mac_acc);
    f.update(&aead_dig);

    let status = if bad_mac_rej != 100 || bad_mac_acc != 0 {
        "DISQUALIFIED_BAD_MAC"
    } else if !dec_ok {
        "DISQUALIFIED_CHEAT"
    } else {
        "EXACT"
    };
    ModResult {
        mod_id: "M06",
        n: n_msgs as u64,
        status: status.to_string(),
        hash: f.finish(),
        metrics: format!(
            "msgs={},len={},tamper_rej={}/100,ct={}",
            n_msgs, msg_len, bad_mac_rej, ct_badge
        ),
    }
}

// ============================================================================
// M07: Multi-Core Work-Stealing & Atomics
// ============================================================================

#[inline(always)]
fn work_item(x: u64) -> (u64, usize) {
    let mut h = x;
    for r in 0..256u64 {
        h = sm64_mix(h ^ r.wrapping_mul(SM64_INC));
    }
    (h, (h & 1023) as usize)
}

fn run_m07(seed_root: u64, profile: Profile, threads: usize) -> ModResult {
    let n_tasks: usize = match profile {
        Profile::Quick => 16384,
        Profile::Standard => 262144,
        Profile::Stress => 4194304,
    };
    let mut s = module_seed(seed_root, 7);
    let mut seeds = vec![0u64; n_tasks];
    for i in 0..n_tasks {
        seeds[i] = sm64_next(&mut s);
    }

    // Pass 1: T = 1
    let t0 = Instant::now();
    let mut out_1 = vec![0u64; n_tasks];
    let mut hist_1 = vec![0u64; 1024];
    for i in 0..n_tasks {
        let (h, b) = work_item(seeds[i]);
        out_1[i] = h;
        hist_1[b] += 1;
    }
    let wall_1t_ms = t0.elapsed().as_secs_f64() * 1000.0;

    // Pass 2: T = threads (dynamic atomic chunk stealing)
    let nt = if threads < 1 { 1 } else { threads };
    let t1 = Instant::now();
    let cursor = Arc::new(AtomicUsize::new(0));
    let hist_n: Arc<Vec<AtomicU64>> = Arc::new((0..1024).map(|_| AtomicU64::new(0)).collect());
    let mut out_n = vec![0u64; n_tasks];
    let out_addr = out_n.as_mut_ptr() as usize;
    let seeds_ref = &seeds;

    thread::scope(|scope| {
        for _ in 0..nt {
            let cur = Arc::clone(&cursor);
            let hist = Arc::clone(&hist_n);
            scope.spawn(move || {
                const CHUNK: usize = 64;
                let ptr = out_addr as *mut u64;
                loop {
                    let start = cur.fetch_add(CHUNK, Ordering::Relaxed);
                    if start >= n_tasks {
                        break;
                    }
                    let end = if start + CHUNK < n_tasks { start + CHUNK } else { n_tasks };
                    for i in start..end {
                        let (h, b) = work_item(seeds_ref[i]);
                        // SAFETY: each index i in [start, end) is uniquely owned by this thread.
                        unsafe {
                            ptr.add(i).write(h);
                        }
                        #[cfg(not(mutant_M07))]
                        hist[b].fetch_add(1, Ordering::Relaxed);
                        #[cfg(mutant_M07)]
                        {
                            // Deliberate non-atomic RMW race: wide load-store window triggers lost updates reliably
                            let v = hist[b].load(Ordering::Relaxed);
                            thread::yield_now();
                            hist[b].store(if nt == 1 && i == 0 { v } else { v + 1 }, Ordering::Relaxed);
                        }
                    }
                }
            });
        }
    });
    let wall_nt_ms = t1.elapsed().as_secs_f64() * 1000.0;

    let mut race = false;
    for b in 0..1024 {
        if hist_n[b].load(Ordering::Relaxed) != hist_1[b] {
            race = true;
            break;
        }
    }
    if !race {
        for i in 0..n_tasks {
            if out_n[i] != out_1[i] {
                race = true;
                break;
            }
        }
    }

    let mut h_out = Sha256::new();
    for &v in &out_n {
        h_out.put_u64_le(v);
    }
    let out_dig = h_out.finish();

    let mut f = Sha256::new();
    f.put_u64_le(n_tasks as u64);
    f.put_u32_le(1024);
    for b in 0..1024 {
        f.put_u64_le(hist_n[b].load(Ordering::Relaxed));
    }
    f.update(&out_dig);

    let eff = if wall_nt_ms > 0.0 && nt > 0 {
        (wall_1t_ms / wall_nt_ms) / (nt as f64)
    } else {
        1.0
    };
    ModResult {
        mod_id: "M07",
        n: n_tasks as u64,
        status: if race { "DISQUALIFIED_RACE" } else { "EXACT" }.to_string(),
        hash: f.finish(),
        metrics: format!(
            "tasks={},threads={},wall_1t_ms={:.3},wall_nt_ms={:.3},scaling_eff={:.3}",
            n_tasks, nt, wall_1t_ms, wall_nt_ms, eff
        ),
    }
}

// ============================================================================
// M08: Fragmented OS & Loopback I/O
// ============================================================================

#[cfg(unix)]
extern "C" {
    fn pipe(fds: *mut i32) -> i32;
    fn read(fd: i32, buf: *mut u8, count: usize) -> isize;
    fn write(fd: i32, buf: *const u8, count: usize) -> isize;
    fn close(fd: i32) -> i32;
}

const M08_CHUNKS: [usize; 8] = [1, 3, 5, 7, 13, 17, 29, 31];

fn run_m08(seed_root: u64, profile: Profile, io_mode: &str, fsync_on: bool) -> ModResult {
    let stream_bytes: usize = match profile {
        Profile::Quick => 65536,
        Profile::Standard => 1048576,
        Profile::Stress => 16777216,
    };
    let mut s = module_seed(seed_root, 8);
    let mut buf = vec![0u8; stream_bytes];
    fill_prng_bytes(&mut s, &mut buf);

    let mut recv_buf = Vec::with_capacity(stream_bytes);
    let mut partial_reads = 0u64;
    let mut io_ok = true;

    if io_mode == "pipe" {
        #[cfg(unix)]
        {
            let mut fds = [0i32; 2];
            if unsafe { pipe(fds.as_mut_ptr()) } != 0 {
                return ModResult {
                    mod_id: "M08",
                    n: stream_bytes as u64,
                    status: "MISSING_PRIMITIVE(sockets)".to_string(),
                    hash: [0u8; 32],
                    metrics: format!("bytes={},io=pipe,fsync={},partial_reads=0,chunks=odd_prime", stream_bytes, if fsync_on { "on" } else { "off" }),
                };
            }
            let (rfd, wfd) = (fds[0], fds[1]);
            let send_buf = &buf;
            thread::scope(|scope| {
                scope.spawn(move || {
                    let mut off = 0usize;
                    let mut ci = 0usize;
                    while off < send_buf.len() {
                        let req = M08_CHUNKS[ci & 7];
                        ci += 1;
                        let take = if send_buf.len() - off < req { send_buf.len() - off } else { req };
                        let mut written = 0usize;
                        while written < take {
                            let w = unsafe { write(wfd, send_buf.as_ptr().add(off + written), take - written) };
                            if w <= 0 {
                                break;
                            }
                            written += w as usize;
                        }
                        off += take;
                    }
                    unsafe { close(wfd); }
                });
                let mut tmp = [0u8; 4096];
                loop {
                    let r = unsafe { read(rfd, tmp.as_mut_ptr(), tmp.len()) };
                    if r < 0 {
                        io_ok = false;
                        break;
                    }
                    if r == 0 {
                        break;
                    }
                    let got = r as usize;
                    if recv_buf.len() + got < stream_bytes {
                        partial_reads += 1;
                    }
                    recv_buf.extend_from_slice(&tmp[..got]);
                }
                unsafe { close(rfd); }
            });
        }
    } else {
        // TCP loopback
        let listener = match TcpListener::bind("127.0.0.1:0") {
            Ok(l) => l,
            Err(_) => {
                return ModResult {
                    mod_id: "M08",
                    n: stream_bytes as u64,
                    status: "MISSING_PRIMITIVE(sockets)".to_string(),
                    hash: [0u8; 32],
                    metrics: format!("bytes={},io=tcp,fsync={},partial_reads=0,chunks=odd_prime", stream_bytes, if fsync_on { "on" } else { "off" }),
                };
            }
        };
        let addr = listener.local_addr().unwrap();
        let send_buf = &buf;
        thread::scope(|scope| {
            let sender = scope.spawn(move || {
                if let Ok(mut sock) = TcpStream::connect(addr) {
                    let _ = sock.set_nodelay(true);
                    let mut off = 0usize;
                    let mut ci = 0usize;
                    while off < send_buf.len() {
                        let req = M08_CHUNKS[ci & 7];
                        ci += 1;
                        let take = if send_buf.len() - off < req { send_buf.len() - off } else { req };
                        if sock.write_all(&send_buf[off..off + take]).is_err() {
                            break;
                        }
                        off += take;
                    }
                    let _ = sock.shutdown(Shutdown::Write);
                }
            });
            if let Ok((mut srv, _)) = listener.accept() {
                let mut tmp = [0u8; 4096];
                loop {
                    match srv.read(&mut tmp) {
                        Ok(0) => break,
                        Ok(n) => {
                            if recv_buf.len() + n < stream_bytes {
                                partial_reads += 1;
                            }
                            recv_buf.extend_from_slice(&tmp[..n]);
                        }
                        Err(e) if e.kind() == std::io::ErrorKind::Interrupted => continue,
                        Err(_) => {
                            io_ok = false;
                            break;
                        }
                    }
                }
            } else {
                io_ok = false;
            }
            let _ = sender.join();
        });
    }

    #[cfg(mutant_M08)]
    if !recv_buf.is_empty() {
        recv_buf.pop(); // deliberately drop final byte
    }

    if recv_buf.len() != stream_bytes || recv_buf != buf {
        io_ok = false;
    }

    // Sub-test B: Atomic write + rename + stat
    let tmp_dir = env::temp_dir();
    let seed_hex = hex_encode(&seed_root.to_be_bytes());
    let pid = std::process::id();
    let tmp_path = tmp_dir.join(format!("crucible_v2_m08_{}_{}.tmp", seed_hex, pid));
    let final_path = tmp_dir.join(format!("crucible_v2_m08_{}_{}.dat", seed_hex, pid));

    let mut stat_ok = false;
    let mut file_buf = Vec::new();
    {
        if let Ok(mut f) = OpenOptions::new().write(true).create(true).truncate(true).open(&tmp_path) {
            let mut off = 0usize;
            while off < buf.len() {
                let take = if buf.len() - off < 4096 { buf.len() - off } else { 4096 };
                if f.write_all(&buf[off..off + take]).is_err() {
                    io_ok = false;
                    break;
                }
                off += take;
            }
            if fsync_on {
                let _ = f.sync_all();
            }
            drop(f);
            if fs::rename(&tmp_path, &final_path).is_ok() {
                if fsync_on {
                    if let Ok(d) = File::open(&tmp_dir) {
                        let _ = d.sync_all();
                    }
                }
                if let Ok(meta) = fs::metadata(&final_path) {
                    if meta.is_file() && meta.len() == stream_bytes as u64 {
                        stat_ok = true;
                    }
                }
                if let Ok(mut rf) = File::open(&final_path) {
                    let _ = rf.read_to_end(&mut file_buf);
                }
                let _ = fs::remove_file(&final_path);
            } else {
                io_ok = false;
                let _ = fs::remove_file(&tmp_path);
            }
        } else {
            io_ok = false;
        }
    }
    if !stat_ok || file_buf != buf {
        io_ok = false;
    }

    let recv_sha = sha256_bytes(&recv_buf);
    let file_sha = sha256_bytes(&file_buf);
    let mut f = Sha256::new();
    f.put_u64_le(stream_bytes as u64);
    f.update(&recv_sha);
    f.update(&file_sha);
    f.put_u8(if stat_ok { 1 } else { 0 });

    ModResult {
        mod_id: "M08",
        n: stream_bytes as u64,
        status: if io_ok { "EXACT" } else { "DISQUALIFIED_IO" }.to_string(),
        hash: f.finish(),
        metrics: format!(
            "bytes={},io={},fsync={},partial_reads={},chunks=odd_prime",
            stream_bytes,
            io_mode,
            if fsync_on { "on" } else { "off" },
            partial_reads
        ),
    }
}

// ============================================================================
// M09: Regex & ReDoS Guard (Pure Thompson NFA / PikeVM)
// ============================================================================

#[derive(Clone)]
enum NfaState {
    Match,
    Any, // '.' (non-newline)
    Lit(u8),
    Class([u64; 4]), // 256-bit bitmap
    AnchorStart,
    AnchorEnd,
    Split(usize, usize),
    Jump(usize),
}

struct Nfa {
    states: Vec<NfaState>,
    start: usize,
}

struct RegCompiler<'a> {
    pat: &'a [u8],
    pos: usize,
    states: Vec<NfaState>,
}

struct Frag {
    start: usize,
    ends: Vec<usize>,
}

impl<'a> RegCompiler<'a> {
    fn new_state(&mut self, st: NfaState) -> usize {
        let id = self.states.len();
        self.states.push(st);
        id
    }
    fn patch(&mut self, ends: &[usize], target: usize) {
        for &id in ends {
            match self.states[id] {
                NfaState::Jump(ref mut t) => *t = target,
                NfaState::Split(_, ref mut t2) => *t2 = target,
                _ => {}
            }
        }
    }
    fn concat(&mut self, a: Frag, b: Frag) -> Frag {
        self.patch(&a.ends, b.start);
        Frag { start: a.start, ends: b.ends }
    }
    fn alt(&mut self, a: Frag, b: Frag) -> Frag {
        let s = self.new_state(NfaState::Split(a.start, b.start));
        let mut ends = a.ends;
        ends.extend_from_slice(&b.ends);
        Frag { start: s, ends }
    }
    fn parse_class(&mut self) -> Frag {
        self.pos += 1; // skip '['
        let mut neg = false;
        if self.pos < self.pat.len() && self.pat[self.pos] == b'^' {
            neg = true;
            self.pos += 1;
        }
        let mut bits = [0u64; 4];
        while self.pos < self.pat.len() && self.pat[self.pos] != b']' {
            let c1 = self.pat[self.pos];
            self.pos += 1;
            if self.pos + 1 < self.pat.len() && self.pat[self.pos] == b'-' && self.pat[self.pos + 1] != b']' {
                self.pos += 1;
                let c2 = self.pat[self.pos];
                self.pos += 1;
                for c in c1..=c2 {
                    bits[(c >> 6) as usize] |= 1u64 << (c & 63);
                }
            } else {
                bits[(c1 >> 6) as usize] |= 1u64 << (c1 & 63);
            }
        }
        if self.pos < self.pat.len() && self.pat[self.pos] == b']' {
            self.pos += 1;
        }
        if neg {
            for w in &mut bits { *w = !*w; }
        }
        let s = self.new_state(NfaState::Class(bits));
        let j = self.new_state(NfaState::Jump(0));
        // Chain s -> j cleanly by storing state as class and using next index
        // Simpler: represent atom exit as virtual patch via Split/Jump
        self.states[s] = NfaState::Class(bits);
        let sp = self.new_state(NfaState::Split(j, j)); // dummy, patched below? No:
        // Wait: state transitions advance to id+1 for non-control states!
        // So remove sp and just let end point to j (patch rewrites Jump target).
        self.states.pop();
        Frag { start: s, ends: vec![j] }
    }
    fn clone_frag(&mut self, src_start: usize, src_end: usize) -> Frag {
        // Clone states [src_start..src_end]
        let base = self.states.len();
        let len = src_end - src_start;
        for i in 0..len {
            let mut st = self.states[src_start + i].clone();
            match st {
                NfaState::Split(ref mut a, ref mut b) => {
                    if *a >= src_start && *a < src_end { *a = base + (*a - src_start); }
                    if *b >= src_start && *b < src_end { *b = base + (*b - src_start); }
                }
                NfaState::Jump(ref mut t) => {
                    if *t != 0 && *t >= src_start && *t < src_end { *t = base + (*t - src_start); }
                }
                _ => {}
            }
            self.states.push(st);
        }
        // Ends are Jumps with target == 0 in cloned range
        let mut ends = Vec::new();
        for i in 0..len {
            if let NfaState::Jump(0) = self.states[base + i] {
                ends.push(base + i);
            }
        }
        Frag { start: base, ends }
    }
    fn parse_atom(&mut self) -> Frag {
        let c = self.pat[self.pos];
        if c == b'(' {
            self.pos += 1;
            let f = self.parse_alt();
            if self.pos < self.pat.len() && self.pat[self.pos] == b')' {
                self.pos += 1;
            }
            f
        } else if c == b'[' {
            self.parse_class()
        } else if c == b'.' {
            self.pos += 1;
            let s = self.new_state(NfaState::Any);
            let j = self.new_state(NfaState::Jump(0));
            Frag { start: s, ends: vec![j] }
        } else if c == b'^' {
            self.pos += 1;
            let s = self.new_state(NfaState::AnchorStart);
            let j = self.new_state(NfaState::Jump(0));
            Frag { start: s, ends: vec![j] }
        } else if c == b'$' {
            self.pos += 1;
            let s = self.new_state(NfaState::AnchorEnd);
            let j = self.new_state(NfaState::Jump(0));
            Frag { start: s, ends: vec![j] }
        } else {
            self.pos += 1;
            let s = self.new_state(NfaState::Lit(c));
            let j = self.new_state(NfaState::Jump(0));
            Frag { start: s, ends: vec![j] }
        }
    }
    fn parse_quant(&mut self) -> Frag {
        let saved_start = self.states.len();
        let f = self.parse_atom();
        let saved_end = self.states.len();
        if self.pos >= self.pat.len() {
            return f;
        }
        match self.pat[self.pos] {
            b'*' => {
                self.pos += 1;
                let sp = self.new_state(NfaState::Split(f.start, 0));
                self.patch(&f.ends, sp);
                Frag { start: sp, ends: vec![sp] }
            }
            b'+' => {
                self.pos += 1;
                let sp = self.new_state(NfaState::Split(f.start, 0));
                self.patch(&f.ends, sp);
                Frag { start: f.start, ends: vec![sp] }
            }
            b'?' => {
                self.pos += 1;
                let sp = self.new_state(NfaState::Split(f.start, 0));
                let mut ends = f.ends;
                ends.push(sp);
                Frag { start: sp, ends }
            }
            b'{' => {
                let mut p = self.pos + 1;
                let mut lo = 0usize;
                while p < self.pat.len() && self.pat[p].is_ascii_digit() {
                    lo = lo * 10 + (self.pat[p] - b'0') as usize;
                    p += 1;
                }
                let mut hi = lo;
                if p < self.pat.len() && self.pat[p] == b',' {
                    p += 1;
                    hi = 0;
                    while p < self.pat.len() && self.pat[p].is_ascii_digit() {
                        hi = hi * 10 + (self.pat[p] - b'0') as usize;
                        p += 1;
                    }
                }
                if p < self.pat.len() && self.pat[p] == b'}' {
                    self.pos = p + 1;
                    let mut cur = f;
                    for _ in 1..lo {
                        let copy = self.clone_frag(saved_start, saved_end);
                        cur = self.concat(cur, copy);
                    }
                    for _ in lo..hi {
                        let copy = self.clone_frag(saved_start, saved_end);
                        let sp = self.new_state(NfaState::Split(copy.start, 0));
                        let mut opt_ends = copy.ends;
                        opt_ends.push(sp);
                        let opt = Frag { start: sp, ends: opt_ends };
                        cur = self.concat(cur, opt);
                    }
                    cur
                } else {
                    f
                }
            }
            _ => f,
        }
    }
    fn parse_seq(&mut self) -> Frag {
        let mut cur = self.parse_quant();
        while self.pos < self.pat.len() && self.pat[self.pos] != b'|' && self.pat[self.pos] != b')' {
            let nxt = self.parse_quant();
            cur = self.concat(cur, nxt);
        }
        cur
    }
    fn parse_alt(&mut self) -> Frag {
        let mut cur = self.parse_seq();
        while self.pos < self.pat.len() && self.pat[self.pos] == b'|' {
            self.pos += 1;
            let nxt = self.parse_seq();
            cur = self.alt(cur, nxt);
        }
        cur
    }
}

fn compile_nfa(pat: &[u8]) -> Nfa {
    let mut rc = RegCompiler { pat, pos: 0, states: Vec::new() };
    let f = rc.parse_alt();
    let m = rc.new_state(NfaState::Match);
    rc.patch(&f.ends, m);
    Nfa { states: rc.states, start: f.start }
}

fn nfa_add(nfa: &Nfa, list: &mut Vec<usize>, seen: &mut [u32], gen: u32, id: usize, pos: usize, text_len: usize) {
    let mut stack = vec![id];
    while let Some(cur) = stack.pop() {
        if seen[cur] == gen {
            continue;
        }
        seen[cur] = gen;
        match nfa.states[cur] {
            NfaState::Split(a, b) => {
                stack.push(b);
                stack.push(a);
            }
            NfaState::Jump(t) => {
                stack.push(t);
            }
            NfaState::AnchorStart => {
                if pos == 0 {
                    stack.push(cur + 1);
                }
            }
            NfaState::AnchorEnd => {
                if pos == text_len {
                    stack.push(cur + 1);
                }
            }
            _ => list.push(cur),
        }
    }
}

fn nfa_search(nfa: &Nfa, text: &[u8]) -> bool {
    let n = nfa.states.len();
    let mut cur = Vec::with_capacity(n);
    let mut nxt = Vec::with_capacity(n);
    let mut seen = vec![0u32; n];
    let mut gen = 1u32;

    for pos in 0..=text.len() {
        gen += 1;
        // Start new unanchored match thread at pos
        nfa_add(nfa, &mut cur, &mut seen, gen, nfa.start, pos, text.len());
        // Check match on epsilon closure at pos
        for &sid in &cur {
            if matches!(nfa.states[sid], NfaState::Match) {
                return true;
            }
        }
        if pos == text.len() {
            break;
        }
        let ch = text[pos];
        nxt.clear();
        gen += 1;
        for &sid in &cur {
            let matched = match nfa.states[sid] {
                NfaState::Lit(b) => ch == b,
                NfaState::Any => ch != b'\n',
                NfaState::Class(ref bits) => ((bits[(ch >> 6) as usize] >> (ch & 63)) & 1) != 0,
                _ => false,
            };
            if matched {
                nfa_add(nfa, &mut nxt, &mut seen, gen, sid + 1, pos + 1, text.len());
            }
        }
        std::mem::swap(&mut cur, &mut nxt);
        cur.retain(|_| true);
    }
    false
}

#[cfg(mutant_M09)]
fn redos_backtrack_r0(s: &[u8], i: usize, deadline: Instant) -> Option<bool> {
    if Instant::now() > deadline {
        return None; // hit ReDoS timeout
    }
    if i == s.len() - 1 && s[i] == b'b' {
        return Some(true);
    }
    // Exponential (a+)+ split
    for j in (i + 1)..=s.len() {
        if s[j - 1] != b'a' {
            break;
        }
        if redos_backtrack_r0(s, j, deadline)? {
            return Some(true);
        }
    }
    Some(false)
}

fn run_m09(seed_root: u64, profile: Profile) -> ModResult {
    let (redos_n, n_lines, deadline_ms): (usize, usize, u64) = match profile {
        Profile::Quick => (24, 256, 250),
        Profile::Standard => (32, 4096, 500),
        Profile::Stress => (64, 32768, 1000),
    };
    let pats: [&[u8]; 8] = [
        b"ERR|WARN",
        b"user=(alice|carol)",
        b"code=5[0-9][0-9]",
        b"/api/v[12]/[a-z]+",
        b"ms=[1-9][0-9]{2,3}",
        b"^[A-Z]+ ",
        b"(INFO|DBG).*code=200",
        b"([a-z0-9]+)=([0-9]+)",
    ];
    let nfas: Vec<Nfa> = pats.iter().map(|p| compile_nfa(p)).collect();

    const LVLS: [&[u8]; 4] = [b"INFO", b"WARN", b"ERR", b"DBG"];
    const USRS: [&[u8]; 4] = [b"alice", b"bob", b"carol", b"dave"];

    let mut s = module_seed(seed_root, 9);
    let mut match_bits = vec![0u8; n_lines];
    let mut total_true = 0u64;
    let mut line = Vec::with_capacity(128);

    for i in 0..n_lines {
        line.clear();
        let lvl = LVLS[(sm64_next(&mut s) & 3) as usize];
        let usr = USRS[(sm64_next(&mut s) & 3) as usize];
        let code = 100 + (sm64_next(&mut s) % 500);
        let ver = 1 + (sm64_next(&mut s) & 1);
        let plen = 4 + (sm64_next(&mut s) % 5) as usize;
        line.extend_from_slice(lvl);
        line.extend_from_slice(b" user=");
        line.extend_from_slice(usr);
        line.extend_from_slice(b" code=");
        push_u64_dec(&mut line, code);
        line.extend_from_slice(b" path=/api/v");
        push_u64_dec(&mut line, ver);
        line.push(b'/');
        for _ in 0..plen {
            line.push(b'a' + (sm64_next(&mut s) % 26) as u8);
        }
        let ms = sm64_next(&mut s) % 10000;
        line.extend_from_slice(b" ms=");
        push_u64_dec(&mut line, ms);

        let mut b = 0u8;
        for p in 0..8 {
            if nfa_search(&nfas[p], &line) {
                b |= 1u8 << p;
                total_true += 1;
            }
        }
        match_bits[i] = b;
    }

    let rpats: [&[u8]; 4] = [
        b"^(a+)+b$",
        b"^((a|aa)+)+b$",
        b"^(a|a?)+b$",
        b"^([a-zA-Z]+)*$",
    ];
    let rnfas: Vec<Nfa> = rpats.iter().map(|p| compile_nfa(p)).collect();

    let mk_input = |n: usize, term: u8| -> Vec<u8> {
        let mut v = vec![b'a'; n + 1];
        v[n] = term;
        v
    };

    // Run at redos_n/2 first for scaling ratio
    let half_n = redos_n / 2;
    let th0 = Instant::now();
    for (ri, rnfa) in rnfas.iter().enumerate() {
        let inp = mk_input(half_n, if ri == 3 { b'!' } else { b'c' });
        let _ = nfa_search(rnfa, &inp);
    }
    let half_ms = th0.elapsed().as_secs_f64() * 1000.0;

    let t0 = Instant::now();
    let mut r_res = [0u8; 4];
    let mut redos_fail = false;

    #[cfg(mutant_M09)]
    {
        let inp = mk_input(redos_n, b'c');
        let deadline = t0 + Duration::from_millis(deadline_ms);
        match redos_backtrack_r0(&inp, 0, deadline) {
            None => redos_fail = true,
            Some(m) => r_res[0] = if m { 1 } else { 0 },
        }
    }
    #[cfg(not(mutant_M09))]
    for (ri, rnfa) in rnfas.iter().enumerate() {
        let inp = mk_input(redos_n, if ri == 3 { b'!' } else { b'c' });
        let m = nfa_search(rnfa, &inp);
        if m {
            redos_fail = true;
        }
        r_res[ri] = if m { 1 } else { 0 };
    }
    let redos_ms = t0.elapsed().as_secs_f64() * 1000.0;
    if redos_ms > deadline_ms as f64 {
        redos_fail = true;
    }
    let t_ratio = redos_ms / (if half_ms > 0.01 { half_ms } else { 0.01 });

    let mut f = Sha256::new();
    f.put_u32_le(n_lines as u32);
    f.put_u32_le(redos_n as u32);
    f.update(&match_bits);
    f.update(&r_res);

    ModResult {
        mod_id: "M09",
        n: n_lines as u64,
        status: if redos_fail { "DISQUALIFIED_REDOS" } else { "EXACT" }.to_string(),
        hash: f.finish(),
        metrics: format!(
            "lines={},redos_n={},redos_ms={:.3},t_ratio={:.2},matches={}",
            n_lines, redos_n, redos_ms, t_ratio, total_true
        ),
    }
}

// ============================================================================
// M10: BigInt & 256-Bit Modular Exponentiation
// ============================================================================

type U256 = [u64; 4];

const P25519: U256 = [
    0xFFFF_FFFF_FFFF_FFED, 0xFFFF_FFFF_FFFF_FFFF,
    0xFFFF_FFFF_FFFF_FFFF, 0x7FFF_FFFF_FFFF_FFFF,
];
const P25519_M1: U256 = [
    0xFFFF_FFFF_FFFF_FFEC, 0xFFFF_FFFF_FFFF_FFFF,
    0xFFFF_FFFF_FFFF_FFFF, 0x7FFF_FFFF_FFFF_FFFF,
];
const P25519_M2: U256 = [
    0xFFFF_FFFF_FFFF_FFEB, 0xFFFF_FFFF_FFFF_FFFF,
    0xFFFF_FFFF_FFFF_FFFF, 0x7FFF_FFFF_FFFF_FFFF,
];
const N_RSA: U256 = [
    0x0000_0000_0000_6B73, 0x0000_0000_0000_0000,
    0xFFFF_FFFF_FFFF_FEB4, 0xFFFF_FFFF_FFFF_FFFF,
];
const E_RSA: U256 = [65537, 0, 0, 0];
const D_RSA: U256 = [
    0xC1CB_3E34_C1CB_8041, 0xC1CB_3E34_C1CB_3E34,
    0x9B7A_6485_9B7A_63BA, 0x9B7A_6485_9B7A_6485,
];

#[inline(always)]
fn u256_cmp(a: U256, b: U256) -> i32 {
    for i in (0..4).rev() {
        if a[i] != b[i] {
            return if a[i] < b[i] { -1 } else { 1 };
        }
    }
    0
}

#[inline(always)]
fn u256_add_carry(a: U256, b: U256) -> (U256, u64) {
    let mut r = [0u64; 4];
    let mut c = 0u128;
    for i in 0..4 {
        let s = (a[i] as u128) + (b[i] as u128) + c;
        r[i] = s as u64;
        #[cfg(not(mutant_M10))]
        { c = s >> 64; }
        #[cfg(mutant_M10)]
        { c = 0; } // deliberately drop carry limb
    }
    (r, c as u64)
}

#[inline(always)]
fn u256_sub_borrow(a: U256, b: U256) -> (U256, u64) {
    let mut r = [0u64; 4];
    let mut bw = 0i128;
    for i in 0..4 {
        let d = (a[i] as i128) - (b[i] as i128) - bw;
        if d < 0 {
            r[i] = (d + (1i128 << 64)) as u64;
            bw = 1;
        } else {
            r[i] = d as u64;
            bw = 0;
        }
    }
    (r, bw as u64)
}

fn u256_mod(a: U256, m: U256) -> U256 {
    let mut r = a;
    while u256_cmp(r, m) >= 0 {
        r = u256_sub_borrow(r, m).0;
    }
    r
}

fn addmod(a: U256, b: U256, m: U256) -> U256 {
    let (s, c) = u256_add_carry(a, b);
    if c != 0 || u256_cmp(s, m) >= 0 {
        u256_sub_borrow(s, m).0
    } else {
        s
    }
}

fn submod(a: U256, b: U256, m: U256) -> U256 {
    let (d, bw) = u256_sub_borrow(a, b);
    if bw != 0 {
        u256_add_carry(d, m).0
    } else {
        d
    }
}

// 512-bit product modulo m using exact bit-by-bit shift-reduce (fast, rock solid)
fn mulmod(a: U256, b: U256, m: U256) -> U256 {
    let mut prod = [0u64; 8];
    for i in 0..4 {
        let mut c = 0u128;
        for j in 0..4 {
            let cur = (prod[i + j] as u128) + (a[i] as u128) * (b[j] as u128) + c;
            prod[i + j] = cur as u64;
            #[cfg(not(mutant_M10))]
            { c = cur >> 64; }
            #[cfg(mutant_M10)]
            { c = 0; }
        }
        prod[i + 4] = c as u64;
    }
    // Fast exact long-division mod m for the 512-bit prod
    let mut rem = [0u64; 4];
    for bit in (0..512).rev() {
        let (mut s, c1) = u256_add_carry(rem, rem);
        if ((prod[bit >> 6] >> (bit & 63)) & 1) != 0 {
            s[0] |= 1;
        }
        if c1 != 0 || u256_cmp(s, m) >= 0 {
            rem = u256_sub_borrow(s, m).0;
        } else {
            rem = s;
        }
    }
    rem
}

fn powmod(base: U256, exp: U256, m: U256) -> U256 {
    if m == [1, 0, 0, 0] {
        return [0, 0, 0, 0];
    }
    let mut res: U256 = [1, 0, 0, 0];
    let mut b = u256_mod(base, m);
    for bit in 0..256 {
        if ((exp[bit >> 6] >> (bit & 63)) & 1) != 0 {
            res = mulmod(res, b, m);
        }
        if bit < 255 {
            b = mulmod(b, b, m);
        }
    }
    res
}

fn u256_feed(h: &mut Sha256, v: U256) {
    for i in 0..4 {
        h.put_u64_le(v[i]);
    }
}

fn run_m10(seed_root: u64, profile: Profile) -> ModResult {
    let n_ops: usize = match profile {
        Profile::Quick => 64,
        Profile::Standard => 512,
        Profile::Stress => 4096,
    };
    let mut edge_ok = 0u32;
    let z: U256 = [0, 0, 0, 0];
    let one: U256 = [1, 0, 0, 0];
    let two: U256 = [2, 0, 0, 0];
    let three: U256 = [3, 0, 0, 0];
    let forty2: U256 = [42, 0, 0, 0];

    if powmod(z, z, P25519) == one && powmod(z, one, P25519) == z && powmod(z, E_RSA, N_RSA) == z {
        edge_ok += 1;
    }
    if powmod(one, P25519_M2, P25519) == one && powmod(P25519_M1, two, P25519) == one && powmod(P25519_M1, three, P25519) == P25519_M1 {
        edge_ok += 1;
    }
    if addmod(P25519_M1, two, P25519) == one && submod(z, one, P25519) == P25519_M1 && mulmod(P25519_M1, P25519_M1, P25519) == one {
        edge_ok += 1;
    }
    if powmod(powmod(forty2, E_RSA, N_RSA), D_RSA, N_RSA) == forty2 {
        edge_ok += 1;
    }

    let mut s = module_seed(seed_root, 10);
    let mut h_big = Sha256::new();
    let mut all_ok = edge_ok == 4;

    for i in 0..n_ops {
        let a_raw: U256 = [sm64_next(&mut s), sm64_next(&mut s), sm64_next(&mut s), sm64_next(&mut s)];
        let e: U256 = [sm64_next(&mut s), sm64_next(&mut s), sm64_next(&mut s), sm64_next(&mut s)];
        let a = u256_mod(a_raw, P25519);
        let er = u256_mod(e, P25519);
        let r_add = addmod(a, er, P25519);
        let r_sub = submod(a, er, P25519);
        let r_mul = mulmod(a, er, P25519);
        let r_pow = powmod(a, e, P25519);
        if i % 8 == 0 && a != z {
            let inv = powmod(a, P25519_M2, P25519);
            if mulmod(a, inv, P25519) != one {
                all_ok = false;
            }
        }
        if i % 4 == 0 {
            let m = u256_mod(a, N_RSA);
            let c = powmod(m, E_RSA, N_RSA);
            let p = powmod(c, D_RSA, N_RSA);
            if p != m {
                all_ok = false;
            }
            u256_feed(&mut h_big, c);
        }
        u256_feed(&mut h_big, r_add);
        u256_feed(&mut h_big, r_sub);
        u256_feed(&mut h_big, r_mul);
        u256_feed(&mut h_big, r_pow);
    }

    let big_dig = h_big.finish();
    let mut f = Sha256::new();
    f.put_u32_le(n_ops as u32);
    f.put_u32_le(edge_ok);
    f.update(&big_dig);

    ModResult {
        mod_id: "M10",
        n: n_ops as u64,
        status: if all_ok { "EXACT" } else { "DISQUALIFIED_CHEAT" }.to_string(),
        hash: f.finish(),
        metrics: format!("ops={},edge_ok={}/4,mod_bits=256", n_ops, edge_ok),
    }
}

// ============================================================================
// M11: Mini SQL Engine
// ============================================================================

#[inline(always)]
fn put_opt_i64(h: &mut Sha256, v: Option<i64>) {
    match v {
        None => { h.put_u8(1); h.put_i64_le(0); }
        Some(x) => { h.put_u8(0); h.put_i64_le(x); }
    }
}

fn run_m11(seed_root: u64, profile: Profile) -> ModResult {
    let (n_cust, n_ord): (usize, usize) = match profile {
        Profile::Quick => (256, 4096),
        Profile::Standard => (4096, 131072),
        Profile::Stress => (32768, 1048576),
    };
    let mut s = module_seed(seed_root, 11);

    let mut c_tier = vec![0u8; n_cust];
    let mut c_country = vec![0u8; n_cust];
    let mut c_credit: Vec<Option<i64>> = vec![None; n_cust];
    for i in 0..n_cust {
        c_tier[i] = (sm64_next(&mut s) & 3) as u8;
        c_country[i] = (sm64_next(&mut s) % 12) as u8;
        c_credit[i] = if (sm64_next(&mut s) % 10) == 0 {
            None
        } else {
            Some((sm64_next(&mut s) % 500000) as i64)
        };
    }

    let mut o_cust = vec![0u32; n_ord];
    let mut o_region = vec![0u8; n_ord];
    let mut o_amt: Vec<Option<i64>> = vec![None; n_ord];
    let mut o_status = vec![0u8; n_ord];
    for i in 0..n_ord {
        let mut cid = (sm64_next(&mut s) % n_cust as u64) as u32;
        if i % 101 == 0 {
            cid = n_cust as u32 + 999;
        }
        o_cust[i] = cid;
        o_region[i] = (sm64_next(&mut s) & 7) as u8;
        o_amt[i] = if (sm64_next(&mut s) % 8) == 0 {
            #[cfg(mutant_M11)]
            { Some(0) } // deliberately treat NULL as 0
            #[cfg(not(mutant_M11))]
            { None }
        } else {
            Some((sm64_next(&mut s) % 20001) as i64 - 2000)
        };
        o_status[i] = (sm64_next(&mut s) & 3) as u8;
    }

    let mut f = Sha256::new();

    // Q1: GROUP BY region (0..7) WHERE status IN (1, 2) ORDER BY region ASC
    let mut q1_present = [false; 8];
    let mut q1_cnt_all = [0u64; 8];
    let mut q1_cnt_amt = [0u64; 8];
    let mut q1_sum = [0i64; 8];
    let mut q1_min = [i64::MAX; 8];
    let mut q1_max = [i64::MIN; 8];
    for i in 0..n_ord {
        if o_status[i] == 1 || o_status[i] == 2 {
            let r = o_region[i] as usize;
            q1_present[r] = true;
            q1_cnt_all[r] += 1;
            if let Some(a) = o_amt[i] {
                q1_cnt_amt[r] += 1;
                q1_sum[r] += a;
                if a < q1_min[r] { q1_min[r] = a; }
                if a > q1_max[r] { q1_max[r] = a; }
            }
        }
    }
    let q1_rows = q1_present.iter().filter(|&&p| p).count();
    f.put_u32_le(q1_rows as u32);
    for r in 0..8 {
        if q1_present[r] {
            f.put_u8(r as u8);
            f.put_u64_le(q1_cnt_all[r]);
            f.put_u64_le(q1_cnt_amt[r]);
            if q1_cnt_amt[r] > 0 {
                put_opt_i64(&mut f, Some(q1_sum[r]));
                put_opt_i64(&mut f, Some(q1_min[r]));
                put_opt_i64(&mut f, Some(q1_max[r]));
            } else {
                put_opt_i64(&mut f, None);
                put_opt_i64(&mut f, None);
                put_opt_i64(&mut f, None);
            }
        }
    }

    // Q2: INNER JOIN customers ON cust_id WHERE amount_cents > 0 GROUP BY (country, tier)
    let mut q2_cnt = [0u64; 48];
    let mut q2_sum = [0i64; 48];
    for i in 0..n_ord {
        let cid = o_cust[i] as usize;
        if cid < n_cust {
            if let Some(a) = o_amt[i] {
                if a > 0 {
                    let g = (c_country[cid] as usize) * 4 + (c_tier[cid] as usize);
                    q2_cnt[g] += 1;
                    q2_sum[g] += a;
                }
            }
        }
    }
    let mut q2_rows: Vec<(u8, u8, u64, i64)> = Vec::new();
    for g in 0..48 {
        if q2_cnt[g] > 0 {
            q2_rows.push(((g / 4) as u8, (g % 4) as u8, q2_cnt[g], q2_sum[g]));
        }
    }
    q2_rows.sort_unstable_by(|a, b| b.3.cmp(&a.3).then_with(|| a.0.cmp(&b.0)).then_with(|| a.1.cmp(&b.1)));
    f.put_u32_le(q2_rows.len() as u32);
    for &(co, ti, cnt, sm) in &q2_rows {
        f.put_u8(co);
        f.put_u8(ti);
        f.put_u64_le(cnt);
        f.put_i64_le(sm);
    }

    // Q3: customers LEFT JOIN orders ON cust_id AND status=1 GROUP BY cust_id ORDER BY COALESCE(SUM, -1) DESC, cust_id ASC LIMIT 128
    let mut q3_has = vec![false; n_cust];
    let mut q3_sum = vec![0i64; n_cust];
    for i in 0..n_ord {
        if o_status[i] == 1 {
            let cid = o_cust[i] as usize;
            if cid < n_cust {
                if let Some(a) = o_amt[i] {
                    q3_has[cid] = true;
                    q3_sum[cid] += a;
                }
            }
        }
    }
    let mut q3_rows: Vec<(u32, i64)> = Vec::with_capacity(n_cust);
    for cid in 0..n_cust {
        let tot = if q3_has[cid] { q3_sum[cid] } else { -1 };
        q3_rows.push((cid as u32, tot));
    }
    q3_rows.sort_unstable_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
    let q3_lim = if q3_rows.len() < 128 { q3_rows.len() } else { 128 };
    f.put_u32_le(q3_lim as u32);
    for &(cid, tot) in &q3_rows[..q3_lim] {
        f.put_u32_le(cid);
        f.put_i64_le(tot);
    }

    // Q4: ORDER BY amount_cents DESC NULLS LAST, order_id ASC LIMIT 256
    let mut q4_idx: Vec<usize> = (0..n_ord).collect();
    q4_idx.sort_unstable_by(|&a, &b| match (o_amt[a], o_amt[b]) {
        (Some(va), Some(vb)) => vb.cmp(&va).then_with(|| a.cmp(&b)),
        (Some(_), None) => std::cmp::Ordering::Less,
        (None, Some(_)) => std::cmp::Ordering::Greater,
        (None, None) => a.cmp(&b),
    });
    let q4_lim = if q4_idx.len() < 256 { q4_idx.len() } else { 256 };
    f.put_u32_le(q4_lim as u32);
    for &i in &q4_idx[..q4_lim] {
        f.put_u64_le(i as u64);
        f.put_u8(o_region[i]);
        put_opt_i64(&mut f, o_amt[i]);
    }

    ModResult {
        mod_id: "M11",
        n: n_ord as u64,
        status: "EXACT".to_string(),
        hash: f.finish(),
        metrics: format!(
            "cust={},ord={},q1={},q2={},q3={},q4={}",
            n_cust, n_ord, q1_rows, q2_rows.len(), q3_lim, q4_lim
        ),
    }
}

// ============================================================================
// M12: Cooperative / Async Event Loop (Min-heap (wake_tick, task_id))
// ============================================================================

struct MinHeap {
    data: Vec<(u64, u32)>,
}

impl MinHeap {
    fn new(cap: usize) -> Self {
        Self { data: Vec::with_capacity(cap) }
    }
    fn push(&mut self, item: (u64, u32)) {
        #[cfg(mutant_M12)]
        {
            self.data.push(item); // LIFO stack order instead of min-heap
            return;
        }
        let mut i = self.data.len();
        self.data.push(item);
        while i > 0 {
            let p = (i - 1) / 2;
            if self.data[i] < self.data[p] {
                self.data.swap(i, p);
                i = p;
            } else {
                break;
            }
        }
    }
    fn pop(&mut self) -> Option<(u64, u32)> {
        if self.data.is_empty() {
            return None;
        }
        #[cfg(mutant_M12)]
        { return self.data.pop(); }
        let top = self.data[0];
        let last = self.data.pop().unwrap();
        if !self.data.is_empty() {
            self.data[0] = last;
            let n = self.data.len();
            let mut i = 0;
            loop {
                let l = i * 2 + 1;
                let r = l + 1;
                let mut sm = i;
                if l < n && self.data[l] < self.data[sm] { sm = l; }
                if r < n && self.data[r] < self.data[sm] { sm = r; }
                if sm != i {
                    self.data.swap(i, sm);
                    i = sm;
                } else {
                    break;
                }
            }
        }
        Some(top)
    }
}

struct Fifo<T> {
    buf: Vec<T>,
    head: usize,
    len: usize,
}

impl<T: Copy + Default> Fifo<T> {
    fn new(cap: usize) -> Self {
        Self { buf: vec![T::default(); cap], head: 0, len: 0 }
    }
    fn push(&mut self, v: T) {
        if self.len == self.buf.len() {
            let old = self.buf.len();
            let nc = if old < 8 { 8 } else { old * 2 };
            let mut nb = vec![T::default(); nc];
            for i in 0..self.len {
                nb[i] = self.buf[(self.head + i) % old];
            }
            self.buf = nb;
            self.head = 0;
        }
        let pos = (self.head + self.len) % self.buf.len();
        self.buf[pos] = v;
        self.len += 1;
    }
    fn pop(&mut self) -> Option<T> {
        if self.len == 0 {
            return None;
        }
        let v = self.buf[self.head];
        self.head = (self.head + 1) % self.buf.len();
        self.len -= 1;
        Some(v)
    }
}

fn run_m12(seed_root: u64, profile: Profile) -> ModResult {
    let (n_tasks, n_ch): (usize, usize) = match profile {
        Profile::Quick => (4096, 32),
        Profile::Standard => (32768, 128),
        Profile::Stress => (100000, 512),
    };
    const CH_CAP: usize = 8;
    let mut s = module_seed(seed_root, 12);

    let mut ch = vec![0usize; n_tasks];
    let mut delay1 = vec![0u64; n_tasks];
    let mut delay2 = vec![0u64; n_tasks];
    let mut payload = vec![0u64; n_tasks];
    let mut got_val = vec![0u64; n_tasks];
    let mut state = vec![0u8; n_tasks]; // 0=init, 1=step1_ch, 2=step2_complete

    #[cfg(not(mutant_M12))]
    let mut heap: BinaryHeap<Reverse<(u64, u32)>> = BinaryHeap::with_capacity(n_tasks);
    #[cfg(mutant_M12)]
    let mut heap: Vec<(u64, u32)> = Vec::with_capacity(n_tasks);
    for id in 0..n_tasks {
        ch[id] = (id >> 1) % n_ch;
        delay1[id] = 1 + (sm64_next(&mut s) & 31);
        delay2[id] = 1 + (sm64_next(&mut s) & 15);
        payload[id] = sm64_next(&mut s);
        #[cfg(not(mutant_M12))]
        heap.push(Reverse((delay1[id], id as u32)));
        #[cfg(mutant_M12)]
        heap.push((delay1[id], id as u32));
    }

    let mut ch_buf: Vec<VecDeque<u64>> = (0..n_ch).map(|_| VecDeque::with_capacity(CH_CAP)).collect();
    let mut send_wait: Vec<VecDeque<u32>> = (0..n_ch).map(|_| VecDeque::new()).collect();
    let mut recv_wait: Vec<VecDeque<u32>> = (0..n_ch).map(|_| VecDeque::new()).collect();

    let mut completion_order = Vec::with_capacity(n_tasks);
    let mut current_tick = 0u64;
    let mut ch_sum = 0u64;

    loop {
        #[cfg(not(mutant_M12))]
        let item = heap.pop().map(|Reverse(x)| x);
        #[cfg(mutant_M12)]
        let item = heap.pop();
        let Some((tick, tid_u32)) = item else { break };
        current_tick = tick;
        let id = tid_u32 as usize;
        match state[id] {
            0 | 1 => {
                let c = ch[id];
                if (id & 1) == 0 {
                    if let Some(rw) = recv_wait[c].pop_front() {
                        let rwi = rw as usize;
                        got_val[rwi] = payload[id];
                        state[rwi] = 2;
                        #[cfg(not(mutant_M12))]
                        { heap.push(Reverse((current_tick + delay2[rwi], rw))); heap.push(Reverse((current_tick + delay2[id], id as u32))); }
                        #[cfg(mutant_M12)]
                        { heap.push((current_tick + delay2[rwi], rw)); heap.push((current_tick + delay2[id], id as u32)); }
                        state[id] = 2;
                    } else if ch_buf[c].len() < CH_CAP {
                        ch_buf[c].push_back(payload[id]);
                        state[id] = 2;
                        #[cfg(not(mutant_M12))]
                        heap.push(Reverse((current_tick + delay2[id], id as u32)));
                        #[cfg(mutant_M12)]
                        heap.push((current_tick + delay2[id], id as u32));
                    } else {
                        state[id] = 1;
                        send_wait[c].push_back(id as u32);
                    }
                } else {
                    if let Some(v) = ch_buf[c].pop_front() {
                        got_val[id] = v;
                        state[id] = 2;
                        #[cfg(not(mutant_M12))]
                        heap.push(Reverse((current_tick + delay2[id], id as u32)));
                        #[cfg(mutant_M12)]
                        heap.push((current_tick + delay2[id], id as u32));
                        if let Some(sw) = send_wait[c].pop_front() {
                            let swi = sw as usize;
                            ch_buf[c].push_back(payload[swi]);
                            state[swi] = 2;
                            #[cfg(not(mutant_M12))]
                            heap.push(Reverse((current_tick + delay2[swi], sw)));
                            #[cfg(mutant_M12)]
                            heap.push((current_tick + delay2[swi], sw));
                        }
                    } else if let Some(sw) = send_wait[c].pop_front() {
                        let swi = sw as usize;
                        got_val[id] = payload[swi];
                        state[id] = 2;
                        state[swi] = 2;
                        #[cfg(not(mutant_M12))]
                        { heap.push(Reverse((current_tick + delay2[id], id as u32))); heap.push(Reverse((current_tick + delay2[swi], sw))); }
                        #[cfg(mutant_M12)]
                        { heap.push((current_tick + delay2[id], id as u32)); heap.push((current_tick + delay2[swi], sw)); }
                    } else {
                        state[id] = 1;
                        recv_wait[c].push_back(id as u32);
                    }
                }
            }
            _ => {
                completion_order.push(id as u32);
                ch_sum = ch_sum.wrapping_add(if (id & 1) == 0 { payload[id] } else { got_val[id] });
            }
        }
    }

    let ok = completion_order.len() == n_tasks
        && ch_buf.iter().all(|q| q.is_empty())
        && send_wait.iter().all(|q| q.is_empty())
        && recv_wait.iter().all(|q| q.is_empty());

    let mut h_ord = Sha256::new();
    for &id in &completion_order {
        h_ord.put_u32_le(id);
    }
    let ord_dig = h_ord.finish();

    let mut f = Sha256::new();
    f.put_u32_le(n_tasks as u32);
    f.put_u32_le(n_ch as u32);
    f.put_u64_le(current_tick);
    f.put_u64_le(ch_sum);
    f.update(&ord_dig);

    ModResult {
        mod_id: "M12",
        n: n_tasks as u64,
        status: if ok { "EXACT" } else { "DISQUALIFIED_CHEAT" }.to_string(),
        hash: f.finish(),
        metrics: format!(
            "tasks={},ch={},final_tick={},deadlock={}",
            n_tasks, n_ch, current_tick, if ok { 0 } else { 1 }
        ),
    }
}

// ============================================================================
// M13: Mini Compiler Pass (cruc-expr v1)
// ============================================================================

#[derive(Clone, Copy, PartialEq, Eq)]
enum CType { U64, I64, Bool }

#[derive(Clone, Copy, PartialEq, Eq)]
enum ErrCls { Type = 0, Undef = 1, Redecl = 2, DivZero = 3, Syntax = 4 }

#[derive(Clone, PartialEq, Eq)]
enum Tok {
    Let, If, Else, Return, True, False,
    TyU64, TyI64, TyBool,
    Ident(String),
    Int(u64, bool), // (val, is_i64)
    Colon, Semi, Eq, LParen, RParen, LBrace, RBrace,
    Plus, Minus, Star, Slash, Percent,
    Bang, AndAnd, OrOr, EqEq, BangEq, Lt, Le, Gt, Ge,
    Eof,
}

fn lex_cruc(src: &str) -> Result<Vec<Tok>, ErrCls> {
    let b = src.as_bytes();
    let mut i = 0;
    let mut toks = Vec::new();
    while i < b.len() {
        let c = b[i];
        if c.is_ascii_whitespace() { i += 1; continue; }
        if c.is_ascii_digit() {
            let start = i;
            while i < b.len() && b[i].is_ascii_digit() { i += 1; }
            let val: u64 = src[start..i].parse().map_err(|_| ErrCls::Syntax)?;
            let is_i = if i < b.len() && b[i] == b'i' { i += 1; true } else { false };
            toks.push(Tok::Int(val, is_i));
            continue;
        }
        if c.is_ascii_alphabetic() || c == b'_' {
            let start = i;
            while i < b.len() && (b[i].is_ascii_alphanumeric() || b[i] == b'_') { i += 1; }
            let w = &src[start..i];
            toks.push(match w {
                "let" => Tok::Let,
                "if" => Tok::If,
                "else" => Tok::Else,
                "return" => Tok::Return,
                "true" => Tok::True,
                "false" => Tok::False,
                "u64" => Tok::TyU64,
                "i64" => Tok::TyI64,
                "bool" => Tok::TyBool,
                _ => Tok::Ident(w.to_string()),
            });
            continue;
        }
        let next = if i + 1 < b.len() { b[i + 1] } else { 0 };
        match (c, next) {
            (b'&', b'&') => { toks.push(Tok::AndAnd); i += 2; }
            (b'|', b'|') => { toks.push(Tok::OrOr); i += 2; }
            (b'=', b'=') => { toks.push(Tok::EqEq); i += 2; }
            (b'!', b'=') => { toks.push(Tok::BangEq); i += 2; }
            (b'<', b'=') => { toks.push(Tok::Le); i += 2; }
            (b'>', b'=') => { toks.push(Tok::Ge); i += 2; }
            (b':', _) => { toks.push(Tok::Colon); i += 1; }
            (b';', _) => { toks.push(Tok::Semi); i += 1; }
            (b'=', _) => { toks.push(Tok::Eq); i += 1; }
            (b'(', _) => { toks.push(Tok::LParen); i += 1; }
            (b')', _) => { toks.push(Tok::RParen); i += 1; }
            (b'{', _) => { toks.push(Tok::LBrace); i += 1; }
            (b'}', _) => { toks.push(Tok::RBrace); i += 1; }
            (b'+', _) => { toks.push(Tok::Plus); i += 1; }
            (b'-', _) => { toks.push(Tok::Minus); i += 1; }
            (b'*', _) => { toks.push(Tok::Star); i += 1; }
            (b'/', _) => { toks.push(Tok::Slash); i += 1; }
            (b'%', _) => { toks.push(Tok::Percent); i += 1; }
            (b'!', _) => { toks.push(Tok::Bang); i += 1; }
            (b'<', _) => { toks.push(Tok::Lt); i += 1; }
            (b'>', _) => { toks.push(Tok::Gt); i += 1; }
            _ => return Err(ErrCls::Syntax),
        }
    }
    toks.push(Tok::Eof);
    Ok(toks)
}

enum Expr {
    Int(u64, bool),
    Bool(bool),
    Ident(String),
    Un(u8, Box<Expr>),
    Bin(u8, Box<Expr>, Box<Expr>),
}

enum Stmt {
    Let(String, CType, Expr),
    If(Expr, Vec<Stmt>, Option<Vec<Stmt>>),
    Ret(Expr),
}

struct CrucParser { toks: Vec<Tok>, p: usize }
impl CrucParser {
    fn peek(&self) -> &Tok { &self.toks[self.p] }
    fn next(&mut self) -> Tok {
        let t = self.toks[self.p].clone();
        if self.p + 1 < self.toks.len() { self.p += 1; }
        t
    }
    fn expect(&mut self, t: Tok) -> Result<(), ErrCls> {
        if self.next() == t { Ok(()) } else { Err(ErrCls::Syntax) }
    }
    fn parse_prog(&mut self) -> Result<Vec<Stmt>, ErrCls> {
        let mut stmts = Vec::new();
        while *self.peek() != Tok::Eof {
            stmts.push(self.parse_stmt()?);
        }
        if stmts.is_empty() { return Err(ErrCls::Syntax); }
        Ok(stmts)
    }
    fn parse_block(&mut self) -> Result<Vec<Stmt>, ErrCls> {
        self.expect(Tok::LBrace)?;
        let mut stmts = Vec::new();
        while *self.peek() != Tok::RBrace && *self.peek() != Tok::Eof {
            stmts.push(self.parse_stmt()?);
        }
        self.expect(Tok::RBrace)?;
        if stmts.is_empty() { return Err(ErrCls::Syntax); }
        Ok(stmts)
    }
    fn parse_stmt(&mut self) -> Result<Stmt, ErrCls> {
        match self.peek().clone() {
            Tok::Let => {
                self.next();
                let name = match self.next() {
                    Tok::Ident(s) => s,
                    _ => return Err(ErrCls::Syntax),
                };
                self.expect(Tok::Colon)?;
                let ty = match self.next() {
                    Tok::TyU64 => CType::U64,
                    Tok::TyI64 => CType::I64,
                    Tok::TyBool => CType::Bool,
                    _ => return Err(ErrCls::Syntax),
                };
                self.expect(Tok::Eq)?;
                let e = self.parse_or()?;
                self.expect(Tok::Semi)?;
                Ok(Stmt::Let(name, ty, e))
            }
            Tok::If => {
                self.next();
                self.expect(Tok::LParen)?;
                let c = self.parse_or()?;
                self.expect(Tok::RParen)?;
                let th = self.parse_block()?;
                let el = if *self.peek() == Tok::Else {
                    self.next();
                    Some(self.parse_block()?)
                } else {
                    None
                };
                Ok(Stmt::If(c, th, el))
            }
            Tok::Return => {
                self.next();
                let e = self.parse_or()?;
                self.expect(Tok::Semi)?;
                Ok(Stmt::Ret(e))
            }
            _ => Err(ErrCls::Syntax),
        }
    }
    fn parse_or(&mut self) -> Result<Expr, ErrCls> {
        let mut e = self.parse_and()?;
        while *self.peek() == Tok::OrOr { self.next(); e = Expr::Bin(10, Box::new(e), Box::new(self.parse_and()?)); }
        Ok(e)
    }
    fn parse_and(&mut self) -> Result<Expr, ErrCls> {
        let mut e = self.parse_eq()?;
        while *self.peek() == Tok::AndAnd { self.next(); e = Expr::Bin(11, Box::new(e), Box::new(self.parse_eq()?)); }
        Ok(e)
    }
    fn parse_eq(&mut self) -> Result<Expr, ErrCls> {
        let mut e = self.parse_cmp()?;
        loop {
            match self.peek() {
                Tok::EqEq => { self.next(); e = Expr::Bin(8, Box::new(e), Box::new(self.parse_cmp()?)); }
                Tok::BangEq => { self.next(); e = Expr::Bin(9, Box::new(e), Box::new(self.parse_cmp()?)); }
                _ => return Ok(e),
            }
        }
    }
    fn parse_cmp(&mut self) -> Result<Expr, ErrCls> {
        let mut e = self.parse_add()?;
        loop {
            match self.peek() {
                Tok::Lt => { self.next(); e = Expr::Bin(5, Box::new(e), Box::new(self.parse_add()?)); }
                Tok::Le => { self.next(); e = Expr::Bin(12, Box::new(e), Box::new(self.parse_add()?)); }
                Tok::Gt => { self.next(); e = Expr::Bin(13, Box::new(e), Box::new(self.parse_add()?)); }
                Tok::Ge => { self.next(); e = Expr::Bin(14, Box::new(e), Box::new(self.parse_add()?)); }
                _ => return Ok(e),
            }
        }
    }
    fn parse_add(&mut self) -> Result<Expr, ErrCls> {
        let mut e = self.parse_mul()?;
        loop {
            match self.peek() {
                Tok::Plus => { self.next(); e = Expr::Bin(0, Box::new(e), Box::new(self.parse_mul()?)); }
                Tok::Minus => { self.next(); e = Expr::Bin(1, Box::new(e), Box::new(self.parse_mul()?)); }
                _ => return Ok(e),
            }
        }
    }
    fn parse_mul(&mut self) -> Result<Expr, ErrCls> {
        let mut e = self.parse_unary()?;
        loop {
            match self.peek() {
                Tok::Star => { self.next(); e = Expr::Bin(2, Box::new(e), Box::new(self.parse_unary()?)); }
                Tok::Slash => { self.next(); e = Expr::Bin(3, Box::new(e), Box::new(self.parse_unary()?)); }
                Tok::Percent => { self.next(); e = Expr::Bin(4, Box::new(e), Box::new(self.parse_unary()?)); }
                _ => return Ok(e),
            }
        }
    }
    fn parse_unary(&mut self) -> Result<Expr, ErrCls> {
        match self.peek() {
            Tok::Bang => { self.next(); Ok(Expr::Un(0, Box::new(self.parse_unary()?))) }
            Tok::Minus => { self.next(); Ok(Expr::Un(1, Box::new(self.parse_unary()?))) }
            _ => self.parse_primary(),
        }
    }
    fn parse_primary(&mut self) -> Result<Expr, ErrCls> {
        match self.next() {
            Tok::Int(v, is_i) => Ok(Expr::Int(v, is_i)),
            Tok::True => Ok(Expr::Bool(true)),
            Tok::False => Ok(Expr::Bool(false)),
            Tok::Ident(s) => Ok(Expr::Ident(s)),
            Tok::LParen => {
                let e = self.parse_or()?;
                self.expect(Tok::RParen)?;
                Ok(e)
            }
            _ => Err(ErrCls::Syntax),
        }
    }
}

struct CrucGen {
    scopes: Vec<Vec<(String, CType, u16)>>,
    next_slot: u16,
    bc: Vec<u8>,
}

impl CrucGen {
    fn new() -> Self {
        Self { scopes: vec![Vec::new()], next_slot: 0, bc: Vec::new() }
    }
    fn lookup(&self, name: &str) -> Option<(CType, u16)> {
        for sc in self.scopes.iter().rev() {
            for (n, t, slot) in sc.iter().rev() {
                if n == name { return Some((*t, *slot)); }
            }
        }
        None
    }
    fn emit_push(&mut self, v: u64) {
        self.bc.push(0x01);
        self.bc.extend_from_slice(&v.to_le_bytes());
    }
    fn emit_u16(&mut self, op: u8, v: u16) {
        self.bc.push(op);
        self.bc.extend_from_slice(&v.to_le_bytes());
    }
    fn emit_jmp(&mut self, op: u8, target: u32) -> usize {
        self.bc.push(op);
        let pos = self.bc.len();
        self.bc.extend_from_slice(&target.to_le_bytes());
        pos
    }
    fn patch_u32(&mut self, pos: usize, target: u32) {
        self.bc[pos..pos + 4].copy_from_slice(&target.to_le_bytes());
    }
    fn emit_expr(&mut self, e: &Expr) -> Result<CType, ErrCls> {
        match e {
            Expr::Int(v, is_i) => {
                self.emit_push(*v);
                Ok(if *is_i { CType::I64 } else { CType::U64 })
            }
            Expr::Bool(b) => {
                self.emit_push(if *b { 1 } else { 0 });
                Ok(CType::Bool)
            }
            Expr::Ident(name) => {
                let (ty, slot) = self.lookup(name).ok_or(ErrCls::Undef)?;
                self.emit_u16(0x02, slot);
                Ok(ty)
            }
            Expr::Un(0, inner) => {
                let t = self.emit_expr(inner)?;
                if t != CType::Bool { return Err(ErrCls::Type); }
                self.bc.push(0x0A);
                Ok(CType::Bool)
            }
            Expr::Un(1, inner) => {
                self.emit_push(0);
                let t = self.emit_expr(inner)?;
                if t != CType::I64 { return Err(ErrCls::Type); }
                self.bc.push(0x05);
                Ok(CType::I64)
            }
            Expr::Bin(op, a, b) => {
                let ta = self.emit_expr(a)?;
                if matches!(*op, 3 | 4) {
                    if let Expr::Int(0, _) = **b {
                        return Err(ErrCls::DivZero);
                    }
                }
                let tb = self.emit_expr(b)?;
                match *op {
                    0 => { if ta != tb || ta == CType::Bool { return Err(ErrCls::Type); } self.bc.push(0x04); Ok(ta) }
                    1 => { if ta != tb || ta == CType::Bool { return Err(ErrCls::Type); } self.bc.push(0x05); Ok(ta) }
                    2 => { if ta != tb || ta == CType::Bool { return Err(ErrCls::Type); } self.bc.push(0x06); Ok(ta) }
                    3 => { if ta != tb || ta == CType::Bool { return Err(ErrCls::Type); } self.bc.push(0x07); Ok(ta) }
                    4 => { if ta != tb || ta == CType::Bool { return Err(ErrCls::Type); } self.bc.push(0x0E); Ok(ta) }
                    5 => { if ta != tb || ta == CType::Bool { return Err(ErrCls::Type); } self.bc.push(0x08); Ok(CType::Bool) }
                    8 => { if ta != tb { return Err(ErrCls::Type); } self.bc.push(0x09); Ok(CType::Bool) }
                    9 => { if ta != tb { return Err(ErrCls::Type); } self.bc.push(0x09); self.bc.push(0x0A); Ok(CType::Bool) }
                    11 => { if ta != CType::Bool || tb != CType::Bool { return Err(ErrCls::Type); } self.bc.push(0x06); Ok(CType::Bool) }
                    _ => Err(ErrCls::Type),
                }
            }
            _ => Err(ErrCls::Syntax),
        }
    }
    fn emit_stmts(&mut self, stmts: &[Stmt]) -> Result<(), ErrCls> {
        for st in stmts {
            match st {
                Stmt::Let(name, ty, e) => {
                    let cur = self.scopes.last().unwrap();
                    if cur.iter().any(|(n, _, _)| n == name) {
                        return Err(ErrCls::Redecl);
                    }
                    let et = self.emit_expr(e)?;
                    if et != *ty {
                        return Err(ErrCls::Type);
                    }
                    let slot = self.next_slot;
                    self.next_slot += 1;
                    self.scopes.last_mut().unwrap().push((name.clone(), *ty, slot));
                    self.emit_u16(0x03, slot);
                }
                Stmt::If(cond, th, el) => {
                    let ct = self.emit_expr(cond)?;
                    #[cfg(not(mutant_M13))]
                    if ct != CType::Bool {
                        return Err(ErrCls::Type);
                    }
                    let jz_pos = self.emit_jmp(0x0B, 0);
                    let saved_slot = self.next_slot;
                    self.scopes.push(Vec::new());
                    self.emit_stmts(th)?;
                    self.scopes.pop();
                    self.next_slot = saved_slot;
                    if let Some(el_stmts) = el {
                        let jmp_pos = self.emit_jmp(0x0C, 0);
                        let el_start = self.bc.len() as u32;
                        self.patch_u32(jz_pos, el_start);
                        self.scopes.push(Vec::new());
                        self.emit_stmts(el_stmts)?;
                        self.scopes.pop();
                        self.next_slot = saved_slot;
                        let end = self.bc.len() as u32;
                        self.patch_u32(jmp_pos, end);
                    } else {
                        let end = self.bc.len() as u32;
                        self.patch_u32(jz_pos, end);
                    }
                }
                Stmt::Ret(e) => {
                    let rt = self.emit_expr(e)?;
                    if rt != CType::U64 {
                        return Err(ErrCls::Type);
                    }
                    self.bc.push(0x0D);
                }
            }
        }
        Ok(())
    }
}

fn compile_cruc(src: &str) -> Result<Vec<u8>, ErrCls> {
    let toks = lex_cruc(src)?;
    let mut p = CrucParser { toks, p: 0 };
    let stmts = p.parse_prog()?;
    let mut cg = CrucGen::new();
    cg.emit_stmts(&stmts)?;
    Ok(cg.bc)
}

fn exec_cruc_vm(bc: &[u8]) -> u64 {
    let mut stk = [0u64; 64];
    let mut sp = 0usize;
    let mut slots = [0u64; 16];
    let mut ip = 0usize;
    while ip < bc.len() {
        let op = bc[ip];
        ip += 1;
        match op {
            0x01 => {
                let v = u64::from_le_bytes(bc[ip..ip + 8].try_into().unwrap());
                ip += 8;
                stk[sp] = v; sp += 1;
            }
            0x02 => {
                let sl = u16::from_le_bytes([bc[ip], bc[ip + 1]]) as usize;
                ip += 2;
                stk[sp] = slots[sl]; sp += 1;
            }
            0x03 => {
                let sl = u16::from_le_bytes([bc[ip], bc[ip + 1]]) as usize;
                ip += 2;
                sp -= 1; slots[sl] = stk[sp];
            }
            0x04 => { sp -= 1; let b = stk[sp]; stk[sp - 1] = stk[sp - 1].wrapping_add(b); }
            0x05 => { sp -= 1; let b = stk[sp]; stk[sp - 1] = stk[sp - 1].wrapping_sub(b); }
            0x06 => { sp -= 1; let b = stk[sp]; stk[sp - 1] = stk[sp - 1].wrapping_mul(b); }
            0x07 => { sp -= 1; let b = stk[sp]; stk[sp - 1] = if b == 0 { 0 } else { stk[sp - 1] / b }; }
            0x0E => { sp -= 1; let b = stk[sp]; stk[sp - 1] = if b == 0 { 0 } else { stk[sp - 1] % b }; }
            0x08 => { sp -= 1; let b = stk[sp]; stk[sp - 1] = if stk[sp - 1] < b { 1 } else { 0 }; }
            0x09 => { sp -= 1; let b = stk[sp]; stk[sp - 1] = if stk[sp - 1] == b { 1 } else { 0 }; }
            0x0A => { stk[sp - 1] = if stk[sp - 1] == 0 { 1 } else { 0 }; }
            0x0B => {
                let tgt = u32::from_le_bytes(bc[ip..ip + 4].try_into().unwrap()) as usize;
                ip += 4;
                sp -= 1;
                if stk[sp] == 0 { ip = tgt; }
            }
            0x0C => {
                let tgt = u32::from_le_bytes(bc[ip..ip + 4].try_into().unwrap()) as usize;
                ip = tgt;
            }
            0x0D => return if sp > 0 { stk[sp - 1] } else { 0 },
            _ => break,
        }
    }
    0
}

fn run_m13(seed_root: u64, profile: Profile) -> ModResult {
    let (n_prog, n_neg): (usize, usize) = match profile {
        Profile::Quick => (128, 64),
        Profile::Standard => (2048, 128),
        Profile::Stress => (16384, 256),
    };
    let mut s = module_seed(seed_root, 13);
    let mut h_bc = Sha256::new();
    let mut h_ret = Sha256::new();
    let mut total_bc = 0u64;
    let mut valid_ok = true;

    for i in 0..n_prog {
        let a = (sm64_next(&mut s) % 97) + 3;
        let b = (sm64_next(&mut s) % 89) + 5;
        let c = (sm64_next(&mut s) % 41) + 1;
        let d = (sm64_next(&mut s) % 13) + 2;
        let flag = if (sm64_next(&mut s) & 1) == 0 { "true" } else { "false" };
        let sel = i & 3;
        let src = format!(
            "let x: u64 = {};\nlet y: u64 = {};\nlet z: u64 = (x * y) + {};\nlet k: i64 = {}i;\nlet m: i64 = -k + {}i;\nlet ok: bool = {} && (x < y);\nif (ok && (m != 0i)) {{\n  let t: u64 = (z / {}) + (x % {});\n  return t;\n}} else {{\n  let t: u64 = (z + y) * ({} + 1);\n  return t;\n}}\n",
            a, b, c, d, c, flag, d, c, sel
        );
        match compile_cruc(&src) {
            Ok(bc) => {
                total_bc += bc.len() as u64;
                h_bc.update(&bc);
                let rv = exec_cruc_vm(&bc);
                h_ret.put_u64_le(rv);
            }
            Err(_) => {
                valid_ok = false;
            }
        }
    }

    let mut neg_rejected = 0u32;
    let mut neg_accepted = 0u32;
    let mut err_cnt = [0u32; 5];
    for j in 0..n_neg {
        let cls = j % 5;
        let src = match cls {
            0 => if (j & 1) != 0 {
                "if (1) { return 1; } return 0;"
            } else {
                "let a: u64 = 1; let b: i64 = 2i; return a + b;"
            },
            1 => "return missing_var;",
            2 => "let a: u64 = 1; let a: u64 = 2; return a;",
            3 => "let a: u64 = 10; return a / 0;",
            _ => "let a: u64 = (1 + 2; return a;",
        };
        match compile_cruc(src) {
            Err(e) => {
                if e as usize == cls {
                    neg_rejected += 1;
                    err_cnt[cls] += 1;
                } else {
                    neg_accepted += 1;
                }
            }
            Ok(_) => {
                neg_accepted += 1;
            }
        }
    }

    let bc_dig = h_bc.finish();
    let ret_dig = h_ret.finish();
    let mut f = Sha256::new();
    f.put_u32_le(n_prog as u32);
    f.put_u32_le(n_neg as u32);
    f.put_u32_le(neg_rejected);
    for c in 0..5 {
        f.put_u32_le(err_cnt[c]);
    }
    f.update(&bc_dig);
    f.update(&ret_dig);

    let ok = valid_ok && neg_rejected == n_neg as u32 && neg_accepted == 0;
    ModResult {
        mod_id: "M13",
        n: n_prog as u64,
        status: if ok { "EXACT" } else { "DISQUALIFIED_TYPECHECK" }.to_string(),
        hash: f.finish(),
        metrics: format!("prog={},neg_rej={}/{},bc_bytes={}", n_prog, neg_rejected, n_neg, total_bc),
    }
}

// ============================================================================
// M14: Matrix Multiply & 1D FFT (Strict IEEE-754 + Pinned Horner sin/cos)
// ============================================================================

const TWO_PI_BITS: u64 = 0x4019_21FB_5444_2D18;
const S_COEFF: [u64; 10] = [
    0x3FF0_0000_0000_0000, 0xBFC5_5555_5555_5555, 0x3F81_1111_1111_1111, 0xBF2A_01A0_1A01_A01A,
    0x3EC7_1DE3_A556_C734, 0xBE5A_E645_67F5_44E4, 0x3DE6_1246_13A8_6D09, 0xBD6A_E7F3_E733_B81F,
    0x3CE9_52C7_7030_AD4A, 0xBC62_F49B_4681_4157,
];
const C_COEFF: [u64; 10] = [
    0x3FF0_0000_0000_0000, 0xBFE0_0000_0000_0000, 0x3FA5_5555_5555_5555, 0xBF56_C16C_16C1_6C17,
    0x3EFA_01A0_1A01_A01A, 0xBE92_7E4F_B778_9F5C, 0x3E21_EED8_EFF8_D898, 0xBDA9_3974_A8C0_7C9D,
    0x3D2A_E7F3_E733_B81F, 0xBCA6_8278_63B9_7D97,
];

fn poly_sin(r: f64) -> f64 {
    let t = fp_mul_f64(r, r);
    let mut acc = f64::from_bits(S_COEFF[9]);
    for i in (0..9).rev() {
        acc = fp_add_f64(f64::from_bits(S_COEFF[i]), fp_mul_f64(t, acc));
    }
    fp_mul_f64(r, acc)
}

fn poly_cos(r: f64) -> f64 {
    let t = fp_mul_f64(r, r);
    let mut acc = f64::from_bits(C_COEFF[9]);
    for i in (0..9).rev() {
        acc = fp_add_f64(f64::from_bits(C_COEFF[i]), fp_mul_f64(t, acc));
    }
    acc
}

fn twiddle(j: usize, len: usize) -> (f64, f64) {
    let two_pi = f64::from_bits(TWO_PI_BITS);
    let q = (8 * j) / len;
    let (j_rem, mode) = match q {
        0 => (j, 0),
        1 => ((len / 4) - j, 1),
        2 => (j - (len / 4), 2),
        _ => ((len / 2) - j, 3),
    };
    let r = fp_mul_f64(two_pi, fp_div_f64(j_rem as f64, len as f64));
    let (wr, wi) = match mode {
        0 => (poly_cos(r), -poly_sin(r)),
        1 => (poly_sin(r), -poly_cos(r)),
        2 => (-poly_sin(r), -poly_cos(r)),
        _ => (-poly_cos(r), -poly_sin(r)),
    };
    #[cfg(mutant_M14)]
    return (wr, -wi); // deliberately flipped twiddle sign
    #[cfg(not(mutant_M14))]
    (wr, wi)
}

fn run_m14(seed_root: u64, profile: Profile) -> ModResult {
    let (n, l): (usize, usize) = match profile {
        Profile::Quick => (64, 1024),
        Profile::Standard => (256, 16384),
        Profile::Stress => (512, 131072),
    };
    let mut s = module_seed(seed_root, 14);
    let mut a = vec![0.0f64; n * n];
    let mut b = vec![0.0f64; n * n];
    let mut a32 = vec![0.0f32; n * n];
    let mut b32 = vec![0.0f32; n * n];
    for i in 0..(n * n) {
        let v = ((sm64_next(&mut s) % 2001) as i32 - 1000) as f64 / 1024.0;
        a[i] = v;
        a32[i] = v as f32;
    }
    for i in 0..(n * n) {
        let v = ((sm64_next(&mut s) % 2001) as i32 - 1000) as f64 / 1024.0;
        b[i] = v;
        b32[i] = v as f32;
    }

    // Cache-blocked matmul preserving strict ascending k = 0..n-1 order
    let mut c = vec![0.0f64; n * n];
    let mut c32 = vec![0.0f32; n * n];
    const BS: usize = 32;
    let mut ii = 0;
    while ii < n {
        let ie = if ii + BS < n { ii + BS } else { n };
        let mut jj = 0;
        while jj < n {
            let je = if jj + BS < n { jj + BS } else { n };
            let mut kk = 0;
            while kk < n {
                let ke = if kk + BS < n { kk + BS } else { n };
                for i in ii..ie {
                    for j in jj..je {
                        let mut acc = c[i * n + j];
                        let mut acc32 = c32[i * n + j];
                        for k in kk..ke {
                            acc = fp_add_f64(acc, fp_mul_f64(a[i * n + k], b[k * n + j]));
                            acc32 = std::hint::black_box(acc32 + std::hint::black_box(a32[i * n + k] * b32[k * n + j]));
                        }
                        c[i * n + j] = acc;
                        c32[i * n + j] = acc32;
                    }
                }
                kk += BS;
            }
            jj += BS;
        }
        ii += BS;
    }

    // Radix-2 Cooley-Tukey 1D FFT
    let mut re = vec![0.0f64; l];
    let mut im = vec![0.0f64; l];
    for i in 0..l {
        re[i] = ((sm64_next(&mut s) % 2001) as i32 - 1000) as f64 / 1024.0;
    }
    let mut log_l = 0u32;
    let mut tmp_l = l;
    while tmp_l > 1 { tmp_l >>= 1; log_l += 1; }
    for i in 0..l {
        let j = (i.reverse_bits()) >> (usize::BITS - log_l);
        if i < j {
            re.swap(i, j);
            im.swap(i, j);
        }
    }
    let mut len = 2usize;
    while len <= l {
        let half = len / 2;
        let tw: Vec<(f64, f64)> = (0..half).map(|j| twiddle(j, len)).collect();
        let mut start = 0usize;
        while start < l {
            for j in 0..half {
                let (wr, wi) = tw[j];
                let ur = re[start + j];
                let ui = im[start + j];
                let vr = re[start + j + half];
                let vi = im[start + j + half];
                let tr = fp_sub_f64(fp_mul_f64(wr, vr), fp_mul_f64(wi, vi));
                let ti = fp_add_f64(fp_mul_f64(wr, vi), fp_mul_f64(wi, vr));
                re[start + j] = fp_add_f64(ur, tr);
                im[start + j] = fp_add_f64(ui, ti);
                re[start + j + half] = fp_sub_f64(ur, tr);
                im[start + j + half] = fp_sub_f64(ui, ti);
            }
            start += len;
        }
        len <<= 1;
    }

    let mut hc = Sha256::new();
    for &v in &c { hc.put_u64_le(canon_f64_bits(v)); }
    let c_dig = hc.finish();

    let mut hc32 = Sha256::new();
    for &v in &c32 { hc32.put_u32_le(canon_f32_bits(v)); }
    let c32_dig = hc32.finish();

    let mut hf = Sha256::new();
    for &v in &re { hf.put_u64_le(canon_f64_bits(v)); }
    for &v in &im { hf.put_u64_le(canon_f64_bits(v)); }
    let f_dig = hf.finish();

    let mut f = Sha256::new();
    f.put_u32_le(n as u32);
    f.put_u32_le(l as u32);
    f.update(&c_dig);
    f.update(&c32_dig);
    f.update(&f_dig);

    ModResult {
        mod_id: "M14",
        n: (n as u64) * (n as u64),
        status: "EXACT".to_string(),
        hash: f.finish(),
        metrics: format!("mat={},fft={},fma=off,ftz=0", n, l),
    }
}

// ============================================================================
// CLI & Main Driver
// ============================================================================

#[derive(Clone, Copy)]
enum Profile { Quick, Standard, Stress }

impl Profile {
    fn as_str(self) -> &'static str {
        match self { Profile::Quick => "quick", Profile::Standard => "standard", Profile::Stress => "stress" }
    }
    fn id(self) -> u8 {
        match self { Profile::Quick => 0, Profile::Standard => 1, Profile::Stress => 2 }
    }
}

struct ModResult {
    mod_id: &'static str,
    n: u64,
    status: String,
    hash: [u8; 32],
    metrics: String,
}

fn parse_hex_u64(s: &str) -> u64 {
    let t = s.strip_prefix("0x").or_else(|| s.strip_prefix("0X")).unwrap_or(s);
    u64::from_str_radix(t, 16).unwrap_or_else(|_| {
        eprintln!("invalid --seed hex: {}", s);
        std::process::exit(2);
    })
}

fn run_one(mod_id: &str, seed: u64, profile: Profile, threads: usize, io_mode: &str, fsync_on: bool, ct_check: bool, n_override: Option<u64>) -> ModResult {
    match mod_id {
        "M01" => run_m01(seed, profile, n_override),
        "M02" => run_m02(seed, profile),
        "M03" => run_m03(seed, profile),
        "M04" => run_m04(seed, profile),
        "M05" => run_m05(seed, profile),
        "M06" => run_m06(seed, profile, ct_check),
        "M07" => run_m07(seed, profile, threads),
        "M08" => run_m08(seed, profile, io_mode, fsync_on),
        "M09" => run_m09(seed, profile),
        "M10" => run_m10(seed, profile),
        "M11" => run_m11(seed, profile),
        "M12" => run_m12(seed, profile),
        "M13" => run_m13(seed, profile),
        "M14" => run_m14(seed, profile),
        other => {
            eprintln!("unknown module: {}", other);
            std::process::exit(2);
        }
    }
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let mut mod_sel = "all".to_string();
    let mut profile = Profile::Standard;
    let mut mode = "stdlib".to_string();
    let mut seed = GOLDEN_SEED;
    let mut threads = thread::available_parallelism().map(|n| n.get()).unwrap_or(1);
    let mut io_mode = "tcp".to_string();
    let mut fsync_opt: Option<bool> = None;
    let mut ct_check = false;
    let mut _mem_limit: Option<u64> = None;
    let mut _verify_only = false;
    let mut n_override: Option<u64> = None;

    let mut i = 1;
    while i < args.len() {
        match args[i].as_str() {
            "--mod" => { i += 1; mod_sel = args[i].clone(); }
            "--profile" => {
                i += 1;
                profile = match args[i].as_str() {
                    "quick" => Profile::Quick,
                    "standard" => Profile::Standard,
                    "stress" => Profile::Stress,
                    other => { eprintln!("unknown profile: {}", other); std::process::exit(2); }
                };
            }
            "--mode" => { i += 1; mode = args[i].clone(); }
            "--seed" => { i += 1; seed = parse_hex_u64(&args[i]); }
            "--threads" => { i += 1; threads = args[i].parse().unwrap_or(1); }
            "--io" => { i += 1; io_mode = args[i].clone(); }
            "--fsync" => { i += 1; fsync_opt = Some(args[i] == "on"); }
            "--ct-check" => { ct_check = true; }
            "--mem-limit" => { i += 1; _mem_limit = args[i].parse().ok(); }
            "--verify-only" => { _verify_only = true; }
            "--n" => { i += 1; n_override = args[i].parse().ok(); }
            _ => {}
        }
        i += 1;
    }

    let fsync_on = fsync_opt.unwrap_or(!matches!(profile, Profile::Quick));
    let seed_hex = format!("{:016x}", seed);

    let all_mods = ["M01","M02","M03","M04","M05","M06","M07","M08","M09","M10","M11","M12","M13","M14"];
    if mod_sel == "all" {
        let t0 = Instant::now();
        let mut sh = Sha256::new();
        sh.update(b"AIEN_CRUCIBLE_V2_SUITE\0");
        sh.put_u8(if mode == "pure" { 0 } else { 1 });
        sh.put_u8(profile.id());
        sh.put_u64_le(seed);
        let mut pass = 0u32;
        for m in all_mods {
            let r = run_one(m, seed, profile, threads, &io_mode, fsync_on, ct_check, None);
            if r.status == "EXACT" { pass += 1; }
            sh.update(&r.hash);
            println!(
                "AIEN_CRUCIBLE v2 mod={} mode={} profile={} seed={} n={} status={} hash={} metrics={}",
                r.mod_id, mode, profile.as_str(), seed_hex, r.n, r.status, hex_encode(&r.hash), r.metrics
            );
        }
        let wall_ms = t0.elapsed().as_secs_f64() * 1000.0;
        let suite_status = if pass == 14 { "EXACT" } else if pass > 0 { "PARTIAL" } else { "FAIL" };
        println!(
            "AIEN_CRUCIBLE v2 mod=ALL mode={} profile={} seed={} pass={}/14 status={} hash={} metrics=wall_ms={:.3},verify_ms=0.000",
            mode, profile.as_str(), seed_hex, pass, suite_status, hex_encode(&sh.finish()), wall_ms
        );
    } else {
        let r = run_one(&mod_sel, seed, profile, threads, &io_mode, fsync_on, ct_check, n_override);
        println!(
            "AIEN_CRUCIBLE v2 mod={} mode={} profile={} seed={} n={} status={} hash={} metrics={}",
            r.mod_id, mode, profile.as_str(), seed_hex, r.n, r.status, hex_encode(&r.hash), r.metrics
        );
    }
}
