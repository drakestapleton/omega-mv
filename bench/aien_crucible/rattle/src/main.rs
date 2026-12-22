// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// AIEN Crucible v1.0 - Rattle competitor (zero external crates, Rust dialect).
// Built in three Rattle modes on x86-64 Linux (AVX2):
//   1. crucible_proved   (full AnTT proof + verified MIR->x86-64 O3 backend)
//   2. crucible_unproved (proved = False, O3 backend)
//   3. crucible_dev      (proved = False, unoptimized dev build)
//
// Also verified bit-exact with rustc -C opt-level=3 against expect/{4096,65536,262144}.txt.
// Note: Stage 2 uses checked_add so 0xFFFFFFFFFFFFFFF8 + 24 is caught without wraparound.
use std::env;

const SH_K: [u32; 64] = [
    0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
    0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
    0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
    0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
    0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
    0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
    0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
    0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2,
];

const E2M1: [u64; 16] = [
    0, 2, 4, 6, 8, 12, 16, 24,
    0, (-2i64) as u64, (-4i64) as u64, (-6i64) as u64,
    (-8i64) as u64, (-12i64) as u64, (-16i64) as u64, (-24i64) as u64,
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
        hv = g; g = f; f = e; e = d.wrapping_add(t1);
        d = c; c = b; b = a; a = t1.wrapping_add(t2);
    }
    h[0] = h[0].wrapping_add(a); h[1] = h[1].wrapping_add(b);
    h[2] = h[2].wrapping_add(c); h[3] = h[3].wrapping_add(d);
    h[4] = h[4].wrapping_add(e); h[5] = h[5].wrapping_add(f);
    h[6] = h[6].wrapping_add(g); h[7] = h[7].wrapping_add(hv);
}

fn sha256_bytes(data: &[u8], out: &mut [u8]) {
    let mut h: [u32; 8] = [
        0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
        0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
    ];
    let n = data.len();
    let full = n / 64;
    for i in 0..full {
        sha256_compress(&mut h, &data[i * 64..i * 64 + 64]);
    }
    let mut pad = [0u8; 128];
    let rem = n & 63;
    if rem > 0 { pad[..rem].copy_from_slice(&data[full * 64..]); }
    pad[rem] = 0x80;
    let blks = if rem >= 56 { 2 } else { 1 };
    let bits = (n as u64) * 8;
    let lp = blks * 64 - 8;
    pad[lp..lp + 8].copy_from_slice(&bits.to_be_bytes());
    for i in 0..blks {
        sha256_compress(&mut h, &pad[i * 64..i * 64 + 64]);
    }
    for i in 0..8 {
        out[i * 4..i * 4 + 4].copy_from_slice(&h[i].to_be_bytes());
    }
}

#[inline(always)]
fn sm64_mix(mut z: u64) -> u64 {
    z = (z ^ (z >> 30)).wrapping_mul(0xbf58476d1ce4e5b9);
    z = (z ^ (z >> 27)).wrapping_mul(0x94d049bb133111eb);
    z ^ (z >> 31)
}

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
        op[i]     = ((kh >> (i * 8)) & 15) as u8;
        op[i + 8] = ((kl >> (i * 8)) & 15) as u8;
        im[i]     = (x >> (i * 4)) & 255;
        im[i + 8] = im[i];
    }
    op[15] = 15;
    let (mut r0, mut r1) = (kh, kl);
    let mut r2 = r0 ^ 2u64.wrapping_mul(0x9e3779b97f4a7c15);
    let mut r3 = r1 ^ 3u64.wrapping_mul(0x9e3779b97f4a7c15);
    let mut r4 = r2 ^ 4u64.wrapping_mul(0x9e3779b97f4a7c15);
    let mut r5 = r3 ^ 5u64.wrapping_mul(0x9e3779b97f4a7c15);
    let mut r6 = r4 ^ 6u64.wrapping_mul(0x9e3779b97f4a7c15);
    let mut r7 = r5 ^ 7u64.wrapping_mul(0x9e3779b97f4a7c15);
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
            13 => { r3 = (r3 ^ (r3 >> 17)).wrapping_mul(0xbf58476d1ce4e5b9); ip += 1; }
            14 => { ip = if (r0 & 3) != 0 { (ip + 1 + (imm as usize & 3)) & 15 } else { (ip + 1) & 15 }; }
            _ => break,
        }
    }
    r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7
}

fn main() {
    let n_frames: u64 = env::args().nth(1).and_then(|s| s.parse().ok()).unwrap_or(262144);
    let mut peq = [0u64; 256];
    let mut seed: u64 = 0x4149454e43525543;
    for i in 0..256 {
        seed = seed.wrapping_add(0x9e3779b97f4a7c15);
        peq[i] = sm64_mix(seed);
    }

    let mut keys: Vec<(u64, u64)> = Vec::with_capacity(n_frames as usize);
    let mut pay = [0u8; 256];
    let mut dec = [0u8; 16];
    let (mut f_ovf, mut f_oob, mut f_tag) = (0u64, 0u64, 0u64);

    for f in 0..n_frames {
        seed = seed.wrapping_add(0x9e3779b97f4a7c15);
        let w0 = sm64_mix(seed);
        for wi in 0..31 {
            seed = seed.wrapping_add(0x9e3779b97f4a7c15);
            pay[wi * 8..wi * 8 + 8].copy_from_slice(&sm64_mix(seed).to_le_bytes());
        }
        let mut hdr_off = w0 & 15;
        let mut hdr_len = 64 + ((w0 >> 4) & 127);
        let mut hdr_tag = (w0 >> 12) & 3;
        if f % 17 == 3 { hdr_off = 0xfffffffffffffff8; hdr_len = 24; hdr_tag = 1; }
        else if f % 19 == 5 { hdr_off = 200; hdr_len = 80; hdr_tag = 2; }
        else if f % 23 == 7 { hdr_tag = 4 + (f & 3); }

        let hdr_end = match hdr_off.checked_add(hdr_len) {
            Some(v) => v,
            None => { f_ovf += 1; continue; }
        };
        if hdr_end > 248 { f_oob += 1; continue; }
        if hdr_tag >= 4 { f_tag += 1; continue; }

        let hoff = hdr_off as usize;
        let rend = hdr_end as usize;

        let mut bp = hoff * 8 + (f as usize & 7);
        let mut rans: u64 = 65536 | (pay[hoff] as u64) | ((pay[hoff + 1] as u64) << 8);
        let mut rpos = hoff + 2;
        let mut s1 = hdr_tag;
        for i in 0..16 {
            let flg = get_bits(&pay, bp, 1); bp += 1;
            let nib = get_bits(&pay, bp, 4); bp += 4;
            let q = (nib | 16).trailing_zeros() as u64;
            let r4 = get_bits(&pay, bp, 4); bp += 4;
            let rice = (q << 4) | r4;
            let rlow = rans & 4095;
            let sym = rlow >> 8;
            rans = 256 * (rans >> 12) + (rlow - (sym << 8));
            while rans < 65536 {
                if rpos >= rend { rpos = hoff; }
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
            if (ph >> 63) & 1 != 0 { sc = sc.wrapping_add(1); }
            else if (mh >> 63) & 1 != 0 { sc = sc.wrapping_sub(1); }
            let ph2 = (ph << 1) | 1;
            let mh2 = mh << 1;
            pv = mh2 | !(xv | ph2);
            mv = ph2 & xv;
            cls = (cls << 5) ^ cls ^ b ^ (b >> 4);
        }
        let s3 = pv ^ mv ^ sc.wrapping_mul(0x9e3779b97f4a7c15) ^ cls;

        let shift = (pay[hoff] & 7) as u32;
        let mut dot = 0u64;
        let base = hoff + 2;
        for i in 0..16 {
            let pb = pay[base + i] as usize;
            let j0 = i * 2;
            let j1 = j0 + 1;
            let a0 = ((dec[j0 & 15] as u64) ^ ((j0 as u64 * 17) & 255)).wrapping_sub(128);
            let a1 = ((dec[j1 & 15] as u64) ^ ((j1 as u64 * 17) & 255)).wrapping_sub(128);
            dot = dot.wrapping_add((E2M1[pb & 15] << shift).wrapping_mul(a0))
                     .wrapping_add((E2M1[pb >> 4] << shift).wrapping_mul(a1));
        }
        let mut qv = (dot ^ s1) & 65535;
        let mut pv4 = (s3 ^ hdr_len) & 65535;
        for _ in 0..4 {
            pv4 = pv4.wrapping_sub(qv >> 2);
            qv = qv.wrapping_add(pv4 >> 1).wrapping_add(dot & 63);
        }
        let s4 = dot ^ qv.wrapping_mul(0xbf58476d1ce4e5b9) ^ pv4.wrapping_mul(0x94d049bb133111eb);
        keys.push((s1 ^ s3, s4 ^ ((f << 32) | hdr_len)));
    }

    let m_valid = keys.len() as u64;
    let (mut f_cyc, mut s5_gh) = (0u64, 0u64);
    if m_valid > 0 {
        let mut g_next = vec![0usize; keys.len()];
        let mut g_state = vec![0u8; keys.len()];
        let mut g_stk = Vec::with_capacity(keys.len());
        for k in 0..keys.len() { g_next[k] = ((keys[k].0 ^ keys[k].1) % m_valid) as usize; }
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
                        s5_gh = s5_gh.wrapping_add((cnode as u64).wrapping_mul(0x9e3779b97f4a7c15));
                        cnode = g_next[cnode];
                        if cnode == cur { break; }
                    }
                    f_cyc += clen;
                }
                for &node in &g_stk { g_state[node] = 2; }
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
        sha256_bytes(&blk, &mut sh_leaf[64 + b * 32..64 + (b + 1) * 32]);
    }
    let mut root = [0u8; 32];
    sha256_bytes(&sh_leaf, &mut root);

    print!("AIEN_CRUCIBLE v1 n={} valid={} ovf={} oob={} tag={} cyc={} root=",
           n_frames, m_valid, f_ovf, f_oob, f_tag, f_cyc);
    for b in root { print!("{:02x}", b); }
    println!();
}
