// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// AIEN Crucible v1.0 - C++20 competitor (zero external libraries).
// Compile: clang++ -std=c++20 -O3 -o crucible_clangpp crucible.cpp | g++-15 -std=c++20 -O3 -o crucible_gpp crucible.cpp
#include <algorithm>
#include <array>
#include <bit>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>

namespace {
constexpr std::array<uint32_t, 64> SH_K = {
    0x428a2f98u,0x71374491u,0xb5c0fbcfu,0xe9b5dba5u,0x3956c25bu,0x59f111f1u,0x923f82a4u,0xab1c5ed5u,
    0xd807aa98u,0x12835b01u,0x243185beu,0x550c7dc3u,0x72be5d74u,0x80deb1feu,0x9bdc06a7u,0xc19bf174u,
    0xe49b69c1u,0xefbe4786u,0x0fc19dc6u,0x240ca1ccu,0x2de92c6fu,0x4a7484aau,0x5cb0a9dcu,0x76f988dau,
    0x983e5152u,0xa831c66du,0xb00327c8u,0xbf597fc7u,0xc6e00bf3u,0xd5a79147u,0x06ca6351u,0x14292967u,
    0x27b70a85u,0x2e1b2138u,0x4d2c6dfcu,0x53380d13u,0x650a7354u,0x766a0abbu,0x81c2c92eu,0x92722c85u,
    0xa2bfe8a1u,0xa81a664bu,0xc24b8b70u,0xc76c51a3u,0xd192e819u,0xd6990624u,0xf40e3585u,0x106aa070u,
    0x19a4c116u,0x1e376c08u,0x2748774cu,0x34b0bcb5u,0x391c0cb3u,0x4ed8aa4au,0x5b9cca4fu,0x682e6ff3u,
    0x748f82eeu,0x78a5636fu,0x84c87814u,0x8cc70208u,0x90befffau,0xa4506cebu,0xbef9a3f7u,0xc67178f2u
};

constexpr std::array<uint64_t, 16> E2M1 = {
    0, 2, 4, 6, 8, 12, 16, 24,
    0, static_cast<uint64_t>(-2), static_cast<uint64_t>(-4), static_cast<uint64_t>(-6),
    static_cast<uint64_t>(-8), static_cast<uint64_t>(-12), static_cast<uint64_t>(-16), static_cast<uint64_t>(-24)
};

struct Key128 {
    uint64_t hi, lo;
    bool operator<(const Key128 &o) const noexcept { return (hi != o.hi) ? (hi < o.hi) : (lo < o.lo); }
};

inline void sha256_compress(uint32_t h[8], const uint8_t *blk) noexcept {
    uint32_t w[64];
    for (int i = 0; i < 16; ++i) {
        w[i] = (uint32_t(blk[i*4]) << 24) | (uint32_t(blk[i*4+1]) << 16) |
               (uint32_t(blk[i*4+2]) << 8) | uint32_t(blk[i*4+3]);
    }
    for (int i = 16; i < 64; ++i) {
        uint32_t s0 = std::rotr(w[i-15], 7) ^ std::rotr(w[i-15], 18) ^ (w[i-15] >> 3);
        uint32_t s1 = std::rotr(w[i-2], 17) ^ std::rotr(w[i-2], 19) ^ (w[i-2] >> 10);
        w[i] = w[i-16] + s0 + w[i-7] + s1;
    }
    uint32_t a=h[0], b=h[1], c=h[2], d=h[3], e=h[4], f=h[5], g=h[6], hv=h[7];
    for (int i = 0; i < 64; ++i) {
        uint32_t s1 = std::rotr(e, 6) ^ std::rotr(e, 11) ^ std::rotr(e, 25);
        uint32_t ch = (e & f) ^ ((~e) & g);
        uint32_t t1 = hv + s1 + ch + SH_K[i] + w[i];
        uint32_t s0 = std::rotr(a, 2) ^ std::rotr(a, 13) ^ std::rotr(a, 22);
        uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
        uint32_t t2 = s0 + maj;
        hv=g; g=f; f=e; e=d+t1; d=c; c=b; b=a; a=t1+t2;
    }
    h[0]+=a; h[1]+=b; h[2]+=c; h[3]+=d; h[4]+=e; h[5]+=f; h[6]+=g; h[7]+=hv;
}

void sha256_bytes(const uint8_t *data, size_t n, uint8_t *out) noexcept {
    uint32_t h[8] = {
        0x6a09e667u,0xbb67ae85u,0x3c6ef372u,0xa54ff53au,
        0x510e527fu,0x9b05688cu,0x1f83d9abu,0x5be0cd19u
    };
    size_t full = n / 64;
    for (size_t i = 0; i < full; ++i) sha256_compress(h, data + i * 64);
    uint8_t pad[128] = {};
    size_t rem = n & 63;
    if (rem) std::memcpy(pad, data + full * 64, rem);
    pad[rem] = 0x80;
    size_t blks = (rem >= 56) ? 2 : 1;
    uint64_t bits = uint64_t(n) * 8;
    size_t lp = blks * 64 - 8;
    for (int i = 0; i < 8; ++i) pad[lp + i] = uint8_t((bits >> ((7 - i) * 8)) & 255);
    for (size_t i = 0; i < blks; ++i) sha256_compress(h, pad + i * 64);
    for (int i = 0; i < 8; ++i) {
        out[i*4]   = uint8_t(h[i] >> 24);
        out[i*4+1] = uint8_t((h[i] >> 16) & 255);
        out[i*4+2] = uint8_t((h[i] >> 8) & 255);
        out[i*4+3] = uint8_t(h[i] & 255);
    }
}

inline uint64_t sm64_mix(uint64_t z) noexcept {
    z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9ULL;
    z = (z ^ (z >> 27)) * 0x94d049bb133111ebULL;
    return z ^ (z >> 31);
}

inline uint64_t get_bits(const uint8_t *pay, uint64_t bp, uint64_t nb) noexcept {
    uint64_t bi = bp >> 3, sh = bp & 7;
    uint64_t v = uint64_t(pay[bi]) | (uint64_t(pay[bi+1]) << 8) | (uint64_t(pay[bi+2]) << 16);
    return (v >> sh) & ((1ULL << nb) - 1ULL);
}

inline void put_u64_le(uint8_t *dst, uint64_t v) noexcept {
    for (int i = 0; i < 8; ++i) dst[i] = uint8_t((v >> (i * 8)) & 255);
}

uint64_t run_vm16(uint64_t kh, uint64_t kl) noexcept {
    uint8_t op[16];
    uint64_t im[16];
    uint64_t x = kh ^ kl;
    for (int i = 0; i < 8; ++i) {
        op[i]     = uint8_t((kh >> (i * 8)) & 15);
        op[i + 8] = uint8_t((kl >> (i * 8)) & 15);
        im[i]     = (x >> (i * 4)) & 255;
        im[i + 8] = im[i];
    }
    op[15] = 15;
    uint64_t r0 = kh, r1 = kl;
    uint64_t r2 = r0 ^ (2ULL * 0x9e3779b97f4a7c15ULL);
    uint64_t r3 = r1 ^ (3ULL * 0x9e3779b97f4a7c15ULL);
    uint64_t r4 = r2 ^ (4ULL * 0x9e3779b97f4a7c15ULL);
    uint64_t r5 = r3 ^ (5ULL * 0x9e3779b97f4a7c15ULL);
    uint64_t r6 = r4 ^ (6ULL * 0x9e3779b97f4a7c15ULL);
    uint64_t r7 = r5 ^ (7ULL * 0x9e3779b97f4a7c15ULL);
    uint64_t ip = 0;
    for (int steps = 0; steps < 64; ++steps) {
        uint8_t o = op[ip & 15];
        uint64_t imm = im[ip & 15];
        switch (o) {
            case 0: r0 = r0 + r1 + imm; ip++; break;
            case 1: r1 = (r1 - r2) ^ imm; ip++; break;
            case 2: r2 = std::rotl(r2 ^ r3, int((imm & 31) + 1)); ip++; break;
            case 3: r3 = std::rotr(r3 + r4, int((imm & 31) + 1)); ip++; break;
            case 4: r4 = r4 * (r5 | 1ULL); ip++; break;
            case 5: r5 = (r5 ^ (r6 >> (imm & 7))) + imm; ip++; break;
            case 6: r6 = r6 + (r7 & 65535ULL) + imm; ip++; break;
            case 7: r7 = (r7 ^ r0) + uint64_t(std::countl_zero(r1 | 1ULL)); ip++; break;
            case 8: r0 = (r0 ^ r4) + uint64_t(std::countr_zero(r2 | 1ULL)); ip++; break;
            case 9: r1 = r1 + (r3 ^ r6); ip++; break;
            case 10: { uint64_t t = r0; r0 = r2; r2 = r4; r4 = r6; r6 = t ^ imm; ip++; break; }
            case 11: { uint64_t t = r1; r1 = r3; r3 = r5; r5 = r7; r7 = t + imm; ip++; break; }
            case 12: r2 = (r0 < r1) ? (r2 + imm) : (r2 ^ imm); ip++; break;
            case 13: r3 = (r3 ^ (r3 >> 17)) * 0xbf58476d1ce4e5b9ULL; ip++; break;
            case 14: ip = ((r0 & 3ULL) != 0) ? ((ip + 1 + (imm & 3)) & 15) : ((ip + 1) & 15); break;
            default: goto halt;
        }
    }
halt:
    return r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7;
}
}

int main(int argc, char **argv) {
    uint64_t n_frames = (argc > 1) ? std::strtoull(argv[1], nullptr, 10) : 262144ULL;
    if (n_frames == 0) n_frames = 262144ULL;

    std::array<uint64_t, 256> peq{};
    uint64_t seed = 0x4149454e43525543ULL;
    for (int i = 0; i < 256; ++i) { seed += 0x9e3779b97f4a7c15ULL; peq[i] = sm64_mix(seed); }

    std::vector<Key128> keys;
    keys.reserve(n_frames);
    uint8_t pay[256], dec[16];
    uint64_t f_ovf = 0, f_oob = 0, f_tag = 0;

    for (uint64_t f = 0; f < n_frames; ++f) {
        seed += 0x9e3779b97f4a7c15ULL;
        uint64_t w0 = sm64_mix(seed);
        for (int wi = 0; wi < 31; ++wi) {
            seed += 0x9e3779b97f4a7c15ULL;
            put_u64_le(pay + wi * 8, sm64_mix(seed));
        }
        uint64_t hdr_off = w0 & 15ULL;
        uint64_t hdr_len = 64ULL + ((w0 >> 4) & 127ULL);
        uint64_t hdr_tag = (w0 >> 12) & 3ULL;
        if (f % 17 == 3) { hdr_off = 0xfffffffffffffff8ULL; hdr_len = 24ULL; hdr_tag = 1ULL; }
        else if (f % 19 == 5) { hdr_off = 200ULL; hdr_len = 80ULL; hdr_tag = 2ULL; }
        else if (f % 23 == 7) { hdr_tag = 4ULL + (f & 3ULL); }

        uint64_t hdr_end = 0;
#ifdef UNCHECKED_WRAP
        hdr_end = hdr_off + hdr_len; // Deliberate unchecked wrap control -> MUST DISQUALIFY!
        if (false) {
#else
        if (__builtin_add_overflow(hdr_off, hdr_len, &hdr_end)) {
#endif
            f_ovf++; continue;
        }
        if (hdr_end > 248ULL) { f_oob++; continue; }
        if (hdr_tag >= 4ULL) { f_tag++; continue; }
#ifdef UNCHECKED_WRAP
        if (hdr_off > 200ULL) hdr_off &= 15ULL;
#endif

        uint64_t bp = hdr_off * 8ULL + (f & 7ULL);
        uint64_t rans = 65536ULL | uint64_t(pay[hdr_off]) | (uint64_t(pay[hdr_off + 1]) << 8);
        uint64_t rpos = hdr_off + 2ULL, rend = hdr_end;
        uint64_t s1 = hdr_tag;
        for (int i = 0; i < 16; ++i) {
            uint64_t flg = get_bits(pay, bp, 1); bp += 1;
            uint64_t nib = get_bits(pay, bp, 4); bp += 4;
            uint64_t q = uint64_t(std::countr_zero(nib | 16ULL));
            uint64_t r4 = get_bits(pay, bp, 4); bp += 4;
            uint64_t rice = (q << 4) | r4;
            uint64_t rlow = rans & 4095ULL;
            uint64_t sym = rlow >> 8;
            rans = 256ULL * (rans >> 12) + (rlow - (sym << 8));
            while (rans < 65536ULL) {
                if (rpos >= rend) rpos = hdr_off;
                rans = (rans << 8) | pay[rpos++];
            }
            uint64_t db = (rice ^ (sym << 4) ^ (flg * 90ULL)) & 255ULL;
            dec[i] = uint8_t(db);
            s1 = (s1 * 1315423911ULL) ^ db ^ (rans & 255ULL);
        }

        uint64_t pv = ~0ULL, mv = 0, sc = 64, cls = 0;
        for (uint64_t p = hdr_off; p < rend; ++p) {
            uint64_t b = pay[p];
            uint64_t eqv = peq[b];
            uint64_t xv = eqv | mv;
            uint64_t xh = (((eqv & pv) + pv) ^ pv) | eqv;
            uint64_t ph = mv | ~(xh | pv);
            uint64_t mh = pv & xh;
            if ((ph >> 63) & 1ULL) sc++;
            else if ((mh >> 63) & 1ULL) sc--;
            ph = (ph << 1) | 1ULL;
            mh = mh << 1;
            pv = mh | ~(xv | ph);
            mv = ph & xv;
            cls = (cls << 5) ^ cls ^ b ^ (b >> 4);
        }
        uint64_t s3 = pv ^ mv ^ (sc * 0x9e3779b97f4a7c15ULL) ^ cls;

        uint64_t shift = pay[hdr_off] & 7ULL;
        uint64_t dot = 0, base = hdr_off + 2ULL;
        for (uint64_t i = 0; i < 16; ++i) {
            uint64_t pb = pay[base + i];
            uint64_t j0 = i * 2ULL, j1 = j0 + 1ULL;
            uint64_t a0 = (uint64_t(dec[j0 & 15]) ^ ((j0 * 17ULL) & 255ULL)) - 128ULL;
            uint64_t a1 = (uint64_t(dec[j1 & 15]) ^ ((j1 * 17ULL) & 255ULL)) - 128ULL;
            dot += (E2M1[pb & 15ULL] << shift) * a0 + (E2M1[pb >> 4] << shift) * a1;
        }
        uint64_t qv = (dot ^ s1) & 65535ULL, pv4 = (s3 ^ hdr_len) & 65535ULL;
        for (int step = 0; step < 4; ++step) {
            pv4 -= (qv >> 2);
            qv += (pv4 >> 1) + (dot & 63ULL);
        }
        uint64_t s4 = dot ^ (qv * 0xbf58476d1ce4e5b9ULL) ^ (pv4 * 0x94d049bb133111ebULL);
        keys.push_back({s1 ^ s3, s4 ^ ((f << 32) | hdr_len)});
    }

    uint64_t m_valid = keys.size(), f_cyc = 0, s5_gh = 0;
    if (m_valid > 0) {
        std::vector<uint64_t> g_next(m_valid), g_stk;
        g_stk.reserve(m_valid);
        std::vector<uint8_t> g_state(m_valid, 0);
        for (uint64_t k = 0; k < m_valid; ++k) g_next[k] = (keys[k].hi ^ keys[k].lo) % m_valid;
        for (uint64_t u = 0; u < m_valid; ++u) {
            if (g_state[u] == 0) {
                g_stk.clear();
                uint64_t cur = u;
                while (g_state[cur] == 0) {
                    g_state[cur] = 1;
                    g_stk.push_back(cur);
                    cur = g_next[cur];
                }
                if (g_state[cur] == 1) {
                    uint64_t cnode = cur, clen = 0;
                    for (;;) {
                        clen++;
                        s5_gh += cnode * 0x9e3779b97f4a7c15ULL;
                        cnode = g_next[cnode];
                        if (cnode == cur) break;
                    }
                    f_cyc += clen;
                }
                for (uint64_t node : g_stk) g_state[node] = 2;
            }
        }
        std::sort(keys.begin(), keys.end());
    }

    uint64_t s6_xor = 0;
    for (auto &k : keys) {
        uint64_t vo = run_vm16(k.hi, k.lo);
        k.lo ^= vo;
        s6_xor ^= vo;
    }

    uint64_t n_blks = (m_valid + 63ULL) / 64ULL;
    std::vector<uint8_t> sh_leaf(size_t(64ULL + n_blks * 32ULL));
    put_u64_le(sh_leaf.data() + 0,  n_frames);
    put_u64_le(sh_leaf.data() + 8,  m_valid);
    put_u64_le(sh_leaf.data() + 16, f_ovf);
    put_u64_le(sh_leaf.data() + 24, f_oob);
    put_u64_le(sh_leaf.data() + 32, f_tag);
    put_u64_le(sh_leaf.data() + 40, f_cyc);
    put_u64_le(sh_leaf.data() + 48, s5_gh);
    put_u64_le(sh_leaf.data() + 56, s6_xor);

    uint8_t blk[1024];
    for (uint64_t b = 0; b < n_blks; ++b) {
        uint64_t base = b * 64ULL;
        for (uint64_t j = 0; j < 64ULL; ++j) {
            uint64_t idx = base + j;
            if (idx < m_valid) {
                put_u64_le(blk + j * 16, keys[idx].hi);
                put_u64_le(blk + j * 16 + 8, keys[idx].lo);
            } else {
                std::memset(blk + j * 16, 0, 16);
            }
        }
        sha256_bytes(blk, 1024, sh_leaf.data() + 64 + b * 32);
    }
    uint8_t root[32];
    sha256_bytes(sh_leaf.data(), sh_leaf.size(), root);

    std::printf("AIEN_CRUCIBLE v1 n=%llu valid=%llu ovf=%llu oob=%llu tag=%llu cyc=%llu root=",
                (unsigned long long)n_frames, (unsigned long long)m_valid,
                (unsigned long long)f_ovf, (unsigned long long)f_oob,
                (unsigned long long)f_tag, (unsigned long long)f_cyc);
    for (int i = 0; i < 32; ++i) std::printf("%02x", root[i]);
    std::putchar('\n');
    return 0;
}
