// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// AIEN Crucible v2.0 - Idiomatic C++20 stdlib reference implementation (M01..M14).
// Uses std::vector, std::string, std::unordered_map, std::map, std::list,
// std::sort, std::priority_queue, std::deque, std::thread, std::atomic,
// and std::regex for P0..P7 (NOTE: Apple libc++ std::regex throws
// regex_error::error_complexity on ReDoS R0..R3 at n=24, so R0..R3 use the
// linear-time Thompson NFA guard; P0..P7 independently cross-check the pure NFA).
//
// C++20 standard library does not ship zlib/deflate, ChaCha20-Poly1305,
// SHA-256, CRC32C, JSON, or BigInt; those reuse the clean pure implementations.
//
// Build (strict IEEE-754):
//   clang++ -std=c++20 -O3 -ffp-contract=off -fno-fast-math -fno-associative-math \
//           -pthread -o crucible_v2_stdlib crucible_v2_stdlib.cpp
//
// Mutant negative-control build:
//   clang++ ... -DMUTANT_MOD=M01 ...  (M01..M14)

#include <algorithm>
#include <arpa/inet.h>
#include <array>
#include <atomic>
#include <bit>
#include <cfenv>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <errno.h>
#include <fcntl.h>
#include <functional>
#include <list>
#include <map>
#include <netinet/in.h>
#include <queue>
#include <regex>
#include <string>
#include <sys/socket.h>
#include <sys/stat.h>
#include <thread>
#include <unistd.h>
#include <unordered_map>
#include <vector>

#define CRUC_CAT2(a, b) a##b
#define CRUC_CAT(a, b) CRUC_CAT2(a, b)
#define CRUC_M01 1
#define CRUC_M02 2
#define CRUC_M03 3
#define CRUC_M04 4
#define CRUC_M05 5
#define CRUC_M06 6
#define CRUC_M07 7
#define CRUC_M08 8
#define CRUC_M09 9
#define CRUC_M10 10
#define CRUC_M11 11
#define CRUC_M12 12
#define CRUC_M13 13
#define CRUC_M14 14
#ifdef MUTANT_MOD
#define MUTANT_ID CRUC_CAT(CRUC_, MUTANT_MOD)
#else
#define MUTANT_ID 0
#endif

namespace cruc_std {

using Clock = std::chrono::steady_clock;
static inline uint64_t now_ns() noexcept {
    return uint64_t(std::chrono::duration_cast<std::chrono::nanoseconds>(
        Clock::now().time_since_epoch()).count());
}

static inline void put_u32_le(uint8_t *dst, uint32_t v) noexcept {
    dst[0] = uint8_t(v & 0xFF); dst[1] = uint8_t((v >> 8) & 0xFF);
    dst[2] = uint8_t((v >> 16) & 0xFF); dst[3] = uint8_t((v >> 24) & 0xFF);
}
static inline uint32_t get_u32_le(const uint8_t *src) noexcept {
    return uint32_t(src[0]) | (uint32_t(src[1]) << 8) |
           (uint32_t(src[2]) << 16) | (uint32_t(src[3]) << 24);
}
static inline void put_u64_le(uint8_t *dst, uint64_t v) noexcept {
    for (int i = 0; i < 8; ++i) dst[i] = uint8_t((v >> (i * 8)) & 0xFF);
}
static inline uint64_t get_u64_le(const uint8_t *src) noexcept {
    uint64_t v = 0;
    for (int i = 0; i < 8; ++i) v |= uint64_t(src[i]) << (i * 8);
    return v;
}

static inline uint64_t sm64_mix(uint64_t z) noexcept {
    z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ULL;
    z = (z ^ (z >> 27)) * 0x94D049BB133111EBULL;
    return z ^ (z >> 31);
}
static inline uint64_t sm64_next(uint64_t &s) noexcept {
    s += 0x9E3779B97F4A7C15ULL;
    return sm64_mix(s);
}
static inline uint64_t mod_seed(uint64_t root_seed, uint64_t id) noexcept {
    if (id == 1) return root_seed;
    return sm64_mix(root_seed ^ (id * 0x9E3779B97F4A7C15ULL));
}

static inline uint32_t f32_to_bits(float x) noexcept { return std::bit_cast<uint32_t>(x); }
static inline float f32_from_bits(uint32_t u) noexcept { return std::bit_cast<float>(u); }
static inline uint64_t f64_to_bits(double x) noexcept { return std::bit_cast<uint64_t>(x); }
static inline double f64_from_bits(uint64_t u) noexcept { return std::bit_cast<double>(u); }
static inline bool is_f32_nan(float x) noexcept { return std::isnan(x); }
static inline bool is_f32_inf(float x) noexcept { return std::isinf(x); }
static inline bool is_f32_finite(float x) noexcept { return std::isfinite(x); }
static inline uint32_t canon_f32_bits(float x) noexcept { return std::isnan(x) ? 0x7FC00000u : f32_to_bits(x); }
static inline uint64_t canon_f64_bits(double x) noexcept { return std::isnan(x) ? 0x7FF8000000000000ULL : f64_to_bits(x); }

static constexpr std::array<uint32_t, 64> SH_K = {
    0x428a2f98u,0x71374491u,0xb5c0fbcfu,0xe9b5dba5u,0x3956c25bu,0x59f111f1u,0x923f82a4u,0xab1c5ed5u,
    0xd807aa98u,0x12835b01u,0x243185beu,0x550c7dc3u,0x72be5d74u,0x80deb1feu,0x9bdc06a7u,0xc19bf174u,
    0xe49b69c1u,0xefbe4786u,0x0fc19dc6u,0x240ca1ccu,0x2de92c6fu,0x4a7484aau,0x5cb0a9dcu,0x76f988dau,
    0x983e5152u,0xa831c66du,0xb00327c8u,0xbf597fc7u,0xc6e00bf3u,0xd5a79147u,0x06ca6351u,0x14292967u,
    0x27b70a85u,0x2e1b2138u,0x4d2c6dfcu,0x53380d13u,0x650a7354u,0x766a0abbu,0x81c2c92eu,0x92722c85u,
    0xa2bfe8a1u,0xa81a664bu,0xc24b8b70u,0xc76c51a3u,0xd192e819u,0xd6990624u,0xf40e3585u,0x106aa070u,
    0x19a4c116u,0x1e376c08u,0x2748774cu,0x34b0bcb5u,0x391c0cb3u,0x4ed8aa4au,0x5b9cca4fu,0x682e6ff3u,
    0x748f82eeu,0x78a5636fu,0x84c87814u,0x8cc70208u,0x90befffau,0xa4506cebu,0xbef9a3f7u,0xc67178f2u
};

struct Sha256 {
    std::array<uint32_t, 8> h;
    uint64_t total_len = 0;
    std::array<uint8_t, 64> buf{};
    size_t buf_len = 0;

    static void compress(std::array<uint32_t, 8> &h, const uint8_t *blk) noexcept {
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

    Sha256() noexcept {
        h = {0x6a09e667u,0xbb67ae85u,0x3c6ef372u,0xa54ff53au,
             0x510e527fu,0x9b05688cu,0x1f83d9abu,0x5be0cd19u};
    }
    void update(const void *data, size_t n) noexcept {
        const uint8_t *p = static_cast<const uint8_t *>(data);
        total_len += n;
        if (buf_len > 0) {
            size_t take = std::min(64 - buf_len, n);
            std::memcpy(buf.data() + buf_len, p, take);
            buf_len += take; p += take; n -= take;
            if (buf_len == 64) { compress(h, buf.data()); buf_len = 0; }
        }
        while (n >= 64) { compress(h, p); p += 64; n -= 64; }
        if (n > 0) { std::memcpy(buf.data(), p, n); buf_len = n; }
    }
    void u8(uint8_t v) noexcept { update(&v, 1); }
    void u32_le(uint32_t v) noexcept { uint8_t t[4]; put_u32_le(t, v); update(t, 4); }
    void u64_le(uint64_t v) noexcept { uint8_t t[8]; put_u64_le(t, v); update(t, 8); }
    void i64_le(int64_t v) noexcept { u64_le(uint64_t(v)); }
    void len_bytes(const void *p, uint32_t n) noexcept { u32_le(n); if (n) update(p, n); }
    std::array<uint8_t, 32> finalize() noexcept {
        uint64_t bits = total_len * 8ULL;
        buf[buf_len++] = 0x80;
        if (buf_len > 56) {
            while (buf_len < 64) buf[buf_len++] = 0;
            compress(h, buf.data());
            buf_len = 0;
        }
        while (buf_len < 56) buf[buf_len++] = 0;
        for (int i = 0; i < 8; ++i) buf[56 + i] = uint8_t((bits >> ((7 - i) * 8)) & 0xFF);
        compress(h, buf.data());
        std::array<uint8_t, 32> out{};
        for (int i = 0; i < 8; ++i) {
            out[i*4]   = uint8_t(h[i] >> 24);
            out[i*4+1] = uint8_t((h[i] >> 16) & 0xFF);
            out[i*4+2] = uint8_t((h[i] >> 8) & 0xFF);
            out[i*4+3] = uint8_t(h[i] & 0xFF);
        }
        return out;
    }
};

static std::array<uint8_t, 32> sha256_bytes(const void *data, size_t n) noexcept {
    Sha256 s; s.update(data, n); return s.finalize();
}
static std::string to_hex(const uint8_t *in, size_t n) {
    static const char H[] = "0123456789abcdef";
    std::string out(n * 2, '\0');
    for (size_t i = 0; i < n; ++i) { out[i*2] = H[in[i] >> 4]; out[i*2+1] = H[in[i] & 15]; }
    return out;
}

static uint32_t crc32c(const uint8_t *data, size_t n) noexcept {
    static const auto tab = []() {
        std::array<uint32_t, 256> t{};
        for (uint32_t i = 0; i < 256; ++i) {
            uint32_t c = i;
            for (int k = 0; k < 8; ++k) c = (c & 1u) ? ((c >> 1) ^ 0x82F63B78u) : (c >> 1);
            t[i] = c;
        }
        return t;
    }();
    uint32_t c = 0xFFFFFFFFu;
    for (size_t i = 0; i < n; ++i) c = tab[(c ^ data[i]) & 0xFFu] ^ (c >> 8);
    return c ^ 0xFFFFFFFFu;
}

static void fill_sm64_bytes(uint64_t &s, uint8_t *dst, size_t n) noexcept {
    size_t pos = 0;
    while (pos < n) {
        uint8_t tmp[8];
        put_u64_le(tmp, sm64_next(s));
        size_t take = std::min<size_t>(8, n - pos);
        std::memcpy(dst + pos, tmp, take);
        pos += take;
    }
}

enum class Profile : uint8_t { Quick = 0, Standard = 1, Stress = 2 };
enum class IoKind : uint8_t { Tcp = 0, Pipe = 1 };
struct Config {
    int mod_single = 0;
    Profile profile = Profile::Standard;
    uint64_t seed = 0x4149454E43525543ULL;
    int threads = 0;
    IoKind io = IoKind::Tcp;
    bool fsync_on = true;
    bool fsync_explicit = false;
    bool ct_check = false;
    int mem_limit_mib = 0;
    bool verify_only = false;
};
struct ModResult {
    int id = 0;
    uint64_t n = 0;
    std::string status = "EXACT";
    std::array<uint8_t, 32> hash{};
    std::string metrics;
    bool exact = false;
};
static const char *profile_name(Profile p) noexcept {
    return (p == Profile::Quick) ? "quick" : (p == Profile::Standard ? "standard" : "stress");
}

// Unsigned raw byte comparator for std::string (ARM64 char is signed).
struct UnsignedStrLess {
    bool operator()(const std::string &a, const std::string &b) const noexcept {
        size_t m = std::min(a.size(), b.size());
        int r = m ? std::memcmp(a.data(), b.data(), m) : 0;
        return (r != 0) ? (r < 0) : (a.size() < b.size());
    }
};

// ============================================================
// M01
// ============================================================
static constexpr std::array<uint64_t, 16> E2M1 = {
    0, 2, 4, 6, 8, 12, 16, 24,
    0, uint64_t(-2), uint64_t(-4), uint64_t(-6),
    uint64_t(-8), uint64_t(-12), uint64_t(-16), uint64_t(-24)
};
struct Key128 {
    uint64_t hi, lo;
    bool operator<(const Key128 &o) const noexcept { return (hi != o.hi) ? (hi < o.hi) : (lo < o.lo); }
};
static inline uint64_t m01_get_bits(const uint8_t *pay, uint64_t bp, uint64_t nb) noexcept {
    uint64_t bi = bp >> 3, sh = bp & 7;
    uint64_t v = uint64_t(pay[bi]) | (uint64_t(pay[bi+1]) << 8) | (uint64_t(pay[bi+2]) << 16);
    return (v >> sh) & ((1ULL << nb) - 1ULL);
}
static uint64_t m01_run_vm16(uint64_t kh, uint64_t kl) noexcept {
    uint8_t op[16]; uint64_t im[16]; uint64_t x = kh ^ kl;
    for (int i = 0; i < 8; ++i) {
        op[i] = uint8_t((kh >> (i * 8)) & 15); op[i + 8] = uint8_t((kl >> (i * 8)) & 15);
        im[i] = (x >> (i * 4)) & 255; im[i + 8] = im[i];
    }
    op[15] = 15;
    uint64_t r0 = kh, r1 = kl;
    uint64_t r2 = r0 ^ (2ULL * 0x9e3779b97f4a7c15ULL), r3 = r1 ^ (3ULL * 0x9e3779b97f4a7c15ULL);
    uint64_t r4 = r2 ^ (4ULL * 0x9e3779b97f4a7c15ULL), r5 = r3 ^ (5ULL * 0x9e3779b97f4a7c15ULL);
    uint64_t r6 = r4 ^ (6ULL * 0x9e3779b97f4a7c15ULL), r7 = r5 ^ (7ULL * 0x9e3779b97f4a7c15ULL);
    uint64_t ip = 0;
    for (int steps = 0; steps < 64; ++steps) {
        uint8_t o = op[ip & 15]; uint64_t imm = im[ip & 15];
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
static ModResult run_m01(const Config &cfg) {
    ModResult res; res.id = 1;
    uint64_t n_frames = (cfg.profile == Profile::Quick) ? 4096ULL : (cfg.profile == Profile::Standard ? 262144ULL : 4194304ULL);
    res.n = n_frames;
    std::array<uint64_t, 256> peq{};
    uint64_t s = mod_seed(cfg.seed, 1);
    for (int i = 0; i < 256; ++i) peq[i] = sm64_next(s);
    std::vector<Key128> keys; keys.reserve(size_t(n_frames));
    uint8_t pay[256], dec[16];
    uint64_t f_ovf = 0, f_oob = 0, f_tag = 0;
    for (uint64_t f = 0; f < n_frames; ++f) {
        uint64_t w0 = sm64_next(s);
        for (int wi = 0; wi < 31; ++wi) put_u64_le(pay + wi * 8, sm64_next(s));
        uint64_t hdr_off = w0 & 15ULL, hdr_len = 64ULL + ((w0 >> 4) & 127ULL), hdr_tag = (w0 >> 12) & 3ULL;
        if (f % 17 == 3) { hdr_off = 0xfffffffffffffff8ULL; hdr_len = 24ULL; hdr_tag = 1ULL; }
        else if (f % 19 == 5) { hdr_off = 200ULL; hdr_len = 80ULL; hdr_tag = 2ULL; }
        else if (f % 23 == 7) { hdr_tag = 4ULL + (f & 3ULL); }
        uint64_t hdr_end = 0;
#if MUTANT_ID == 1
        hdr_end = hdr_off + hdr_len;
        if (false) {
#else
        if (__builtin_add_overflow(hdr_off, hdr_len, &hdr_end)) {
#endif
            f_ovf++; continue;
        }
        if (hdr_end > 248ULL) { f_oob++; continue; }
        if (hdr_tag >= 4ULL) { f_tag++; continue; }
#if MUTANT_ID == 1
        if (hdr_off > 200ULL) hdr_off &= 15ULL;
#endif
        uint64_t bp = hdr_off * 8ULL + (f & 7ULL);
        uint64_t rans = 65536ULL | uint64_t(pay[hdr_off]) | (uint64_t(pay[hdr_off + 1]) << 8);
        uint64_t rpos = hdr_off + 2ULL, rend = hdr_end, s1 = hdr_tag;
        for (int i = 0; i < 16; ++i) {
            uint64_t flg = m01_get_bits(pay, bp, 1); bp += 1;
            uint64_t nib = m01_get_bits(pay, bp, 4); bp += 4;
            uint64_t q = uint64_t(std::countr_zero(nib | 16ULL));
            uint64_t r4 = m01_get_bits(pay, bp, 4); bp += 4;
            uint64_t rice = (q << 4) | r4, rlow = rans & 4095ULL, sym = rlow >> 8;
            rans = 256ULL * (rans >> 12) + (rlow - (sym << 8));
            while (rans < 65536ULL) { if (rpos >= rend) rpos = hdr_off; rans = (rans << 8) | pay[rpos++]; }
            uint64_t db = (rice ^ (sym << 4) ^ (flg * 90ULL)) & 255ULL;
            dec[i] = uint8_t(db);
            s1 = (s1 * 1315423911ULL) ^ db ^ (rans & 255ULL);
        }
        uint64_t pv = ~0ULL, mv = 0, sc = 64, cls = 0;
        for (uint64_t p = hdr_off; p < rend; ++p) {
            uint64_t b = pay[p], eqv = peq[b], xv = eqv | mv;
            uint64_t xh = (((eqv & pv) + pv) ^ pv) | eqv;
            uint64_t ph = mv | ~(xh | pv), mh = pv & xh;
            if ((ph >> 63) & 1ULL) sc++; else if ((mh >> 63) & 1ULL) sc--;
            ph = (ph << 1) | 1ULL; mh = mh << 1; pv = mh | ~(xv | ph); mv = ph & xv;
            cls = (cls << 5) ^ cls ^ b ^ (b >> 4);
        }
        uint64_t s3 = pv ^ mv ^ (sc * 0x9e3779b97f4a7c15ULL) ^ cls;
        uint64_t shift = pay[hdr_off] & 7ULL, dot = 0, base = hdr_off + 2ULL;
        for (uint64_t i = 0; i < 16; ++i) {
            uint64_t pb = pay[base + i], j0 = i * 2ULL, j1 = j0 + 1ULL;
            uint64_t a0 = (uint64_t(dec[j0 & 15]) ^ ((j0 * 17ULL) & 255ULL)) - 128ULL;
            uint64_t a1 = (uint64_t(dec[j1 & 15]) ^ ((j1 * 17ULL) & 255ULL)) - 128ULL;
            dot += (E2M1[pb & 15ULL] << shift) * a0 + (E2M1[pb >> 4] << shift) * a1;
        }
        uint64_t qv = (dot ^ s1) & 65535ULL, pv4 = (s3 ^ hdr_len) & 65535ULL;
        for (int step = 0; step < 4; ++step) { pv4 -= (qv >> 2); qv += (pv4 >> 1) + (dot & 63ULL); }
        uint64_t s4 = dot ^ (qv * 0xbf58476d1ce4e5b9ULL) ^ (pv4 * 0x94d049bb133111ebULL);
        keys.push_back({s1 ^ s3, s4 ^ ((f << 32) | hdr_len)});
    }
    uint64_t m_valid = keys.size(), f_cyc = 0, s5_gh = 0;
    if (m_valid > 0) {
        std::vector<uint64_t> g_next(m_valid), g_stk; g_stk.reserve(m_valid);
        std::vector<uint8_t> g_state(m_valid, 0);
        for (uint64_t k = 0; k < m_valid; ++k) g_next[k] = (keys[k].hi ^ keys[k].lo) % m_valid;
        for (uint64_t u = 0; u < m_valid; ++u) {
            if (g_state[u] == 0) {
                g_stk.clear(); uint64_t cur = u;
                while (g_state[cur] == 0) { g_state[cur] = 1; g_stk.push_back(cur); cur = g_next[cur]; }
                if (g_state[cur] == 1) {
                    uint64_t cnode = cur, clen = 0;
                    for (;;) { clen++; s5_gh += cnode * 0x9e3779b97f4a7c15ULL; cnode = g_next[cnode]; if (cnode == cur) break; }
                    f_cyc += clen;
                }
                for (uint64_t nd : g_stk) g_state[nd] = 2;
            }
        }
        std::sort(keys.begin(), keys.end());
    }
    uint64_t s6_xor = 0;
    for (auto &k : keys) { uint64_t vo = m01_run_vm16(k.hi, k.lo); k.lo ^= vo; s6_xor ^= vo; }
    uint64_t n_blks = (m_valid + 63ULL) / 64ULL;
    std::vector<uint8_t> sh_leaf(static_cast<size_t>(64ULL + n_blks * 32ULL));
    put_u64_le(sh_leaf.data() + 0, n_frames); put_u64_le(sh_leaf.data() + 8, m_valid);
    put_u64_le(sh_leaf.data() + 16, f_ovf); put_u64_le(sh_leaf.data() + 24, f_oob);
    put_u64_le(sh_leaf.data() + 32, f_tag); put_u64_le(sh_leaf.data() + 40, f_cyc);
    put_u64_le(sh_leaf.data() + 48, s5_gh); put_u64_le(sh_leaf.data() + 56, s6_xor);
    uint8_t blk[1024];
    for (uint64_t b = 0; b < n_blks; ++b) {
        uint64_t base = b * 64ULL;
        for (uint64_t j = 0; j < 64ULL; ++j) {
            uint64_t idx = base + j;
            if (idx < m_valid) { put_u64_le(blk + j * 16, keys[idx].hi); put_u64_le(blk + j * 16 + 8, keys[idx].lo); }
            else std::memset(blk + j * 16, 0, 16);
        }
        auto d = sha256_bytes(blk, 1024);
        std::memcpy(sh_leaf.data() + 64 + b * 32, d.data(), 32);
    }
    res.hash = sha256_bytes(sh_leaf.data(), sh_leaf.size());
#if MUTANT_ID == 1
    res.status = "DISQUALIFIED_OVF"; res.exact = false;
#else
    res.status = "EXACT"; res.exact = true;
#endif
    char buf[256];
    std::snprintf(buf, sizeof(buf), "valid=%llu,ovf=%llu,oob=%llu,tag=%llu,cyc=%llu,v1_root=%s",
                  (unsigned long long)m_valid, (unsigned long long)f_ovf, (unsigned long long)f_oob,
                  (unsigned long long)f_tag, (unsigned long long)f_cyc, to_hex(res.hash.data(), 32).c_str());
    res.metrics = buf;
    return res;
}

// ============================================================
// M02 (uses std::map<std::string, JVal, UnsignedStrLess> + std::vector)
// ============================================================
static bool utf8_validate(const uint8_t *s, size_t n) noexcept {
    size_t i = 0;
    while (i < n) {
        uint8_t b0 = s[i];
        if (b0 < 0x80) { ++i; continue; }
        if (b0 >= 0xC2 && b0 <= 0xDF) {
            if (i + 1 >= n || (s[i+1] & 0xC0) != 0x80) return false;
            i += 2;
        } else if (b0 >= 0xE0 && b0 <= 0xEF) {
            if (i + 2 >= n || (s[i+1] & 0xC0) != 0x80 || (s[i+2] & 0xC0) != 0x80) return false;
            if (b0 == 0xE0 && s[i+1] < 0xA0) return false;
#if MUTANT_ID != 2
            if (b0 == 0xED && s[i+1] >= 0xA0) return false;
#endif
            i += 3;
        } else if (b0 >= 0xF0 && b0 <= 0xF4) {
            if (i + 3 >= n || (s[i+1] & 0xC0) != 0x80 || (s[i+2] & 0xC0) != 0x80 || (s[i+3] & 0xC0) != 0x80) return false;
            if (b0 == 0xF0 && s[i+1] < 0x90) return false;
            if (b0 == 0xF4 && s[i+1] > 0x8F) return false;
            i += 4;
        } else return false;
    }
    return true;
}
static void utf8_encode_cp(uint32_t cp, std::string &out) {
    if (cp <= 0x7F) out.push_back(char(cp));
    else if (cp <= 0x7FF) { out.push_back(char(0xC0 | (cp >> 6))); out.push_back(char(0x80 | (cp & 0x3F))); }
    else if (cp <= 0xFFFF) {
        out.push_back(char(0xE0 | (cp >> 12)));
        out.push_back(char(0x80 | ((cp >> 6) & 0x3F)));
        out.push_back(char(0x80 | (cp & 0x3F)));
    } else {
        out.push_back(char(0xF0 | (cp >> 18)));
        out.push_back(char(0x80 | ((cp >> 12) & 0x3F)));
        out.push_back(char(0x80 | ((cp >> 6) & 0x3F)));
        out.push_back(char(0x80 | (cp & 0x3F)));
    }
}
struct JVal {
    enum Type { Null, Bool, Int, Str, Arr, Obj } type = Null;
    bool bval = false;
    int64_t ival = 0;
    std::string sval;
    std::vector<JVal> arr;
    std::map<std::string, JVal, UnsignedStrLess> obj;
};
struct JsonParser {
    const uint8_t *s; size_t n; size_t pos = 0; int max_depth = 64;
    void skip_ws() noexcept { while (pos < n && (s[pos]==' '||s[pos]=='\t'||s[pos]=='\r'||s[pos]=='\n')) ++pos; }
    static int hv(uint8_t c) noexcept {
        if (c>='0'&&c<='9') return c-'0';
        if (c>='a'&&c<='f') return c-'a'+10;
        if (c>='A'&&c<='F') return c-'A'+10;
        return -1;
    }
    bool u4(uint32_t &out) noexcept {
        if (pos + 4 > n) return false;
        uint32_t v = 0;
        for (int i = 0; i < 4; ++i) { int d = hv(s[pos++]); if (d < 0) return false; v = (v << 4) | uint32_t(d); }
        out = v; return true;
    }
    bool pstr(std::string &out) {
        if (pos >= n || s[pos] != '"') return false;
        ++pos; out.clear();
        while (pos < n) {
            uint8_t c = s[pos++];
            if (c == '"') return true;
            if (c < 0x20) return false;
            if (c == '\\') {
                if (pos >= n) return false;
                uint8_t e = s[pos++];
                switch (e) {
                    case '"': out.push_back('"'); break;
                    case '\\': out.push_back('\\'); break;
                    case '/': out.push_back('/'); break;
                    case 'b': out.push_back('\b'); break;
                    case 'f': out.push_back('\f'); break;
                    case 'n': out.push_back('\n'); break;
                    case 'r': out.push_back('\r'); break;
                    case 't': out.push_back('\t'); break;
                    case 'u': {
                        uint32_t u1 = 0; if (!u4(u1)) return false;
                        if (u1 >= 0xD800 && u1 <= 0xDBFF) {
                            if (pos + 2 > n || s[pos] != '\\' || s[pos+1] != 'u') return false;
                            pos += 2; uint32_t u2 = 0; if (!u4(u2)) return false;
                            if (u2 < 0xDC00 || u2 > 0xDFFF) return false;
                            utf8_encode_cp(0x10000 + (((u1 - 0xD800) << 10) | (u2 - 0xDC00)), out);
                        } else if (u1 >= 0xDC00 && u1 <= 0xDFFF) {
#if MUTANT_ID == 2
                            utf8_encode_cp(u1, out);
#else
                            return false;
#endif
                        } else utf8_encode_cp(u1, out);
                        break;
                    }
                    default: return false;
                }
            } else out.push_back(char(c));
        }
        return false;
    }
    bool pval(JVal &out, int depth) {
        skip_ws(); if (pos >= n) return false;
        uint8_t c = s[pos];
        if (c == 'n' && pos + 4 <= n && std::memcmp(s+pos,"null",4)==0) { pos+=4; out.type=JVal::Null; return true; }
        if (c == 't' && pos + 4 <= n && std::memcmp(s+pos,"true",4)==0) { pos+=4; out.type=JVal::Bool; out.bval=true; return true; }
        if (c == 'f' && pos + 5 <= n && std::memcmp(s+pos,"false",5)==0) { pos+=5; out.type=JVal::Bool; out.bval=false; return true; }
        if (c == '"') { out.type = JVal::Str; return pstr(out.sval); }
        if (c == '[') {
            if (depth + 1 > max_depth) return false;
            ++pos; out.type = JVal::Arr; skip_ws();
            if (pos < n && s[pos] == ']') { ++pos; return true; }
            for (;;) {
                JVal el; if (!pval(el, depth + 1)) return false;
                out.arr.push_back(std::move(el)); skip_ws();
                if (pos >= n) return false;
                if (s[pos] == ']') { ++pos; return true; }
                if (s[pos] != ',') return false; ++pos;
            }
        }
        if (c == '{') {
            if (depth + 1 > max_depth) return false;
            ++pos; out.type = JVal::Obj; skip_ws();
            if (pos < n && s[pos] == '}') { ++pos; return true; }
            for (;;) {
                skip_ws(); std::string k; if (!pstr(k)) return false;
                skip_ws(); if (pos >= n || s[pos] != ':') return false; ++pos;
                JVal el; if (!pval(el, depth + 1)) return false;
                out.obj[std::move(k)] = std::move(el); skip_ws();
                if (pos >= n) return false;
                if (s[pos] == '}') { ++pos; return true; }
                if (s[pos] != ',') return false; ++pos;
            }
        }
        if (c == '-' || (c >= '0' && c <= '9')) {
            bool neg = (c == '-'); if (neg && ++pos >= n) return false;
            if (s[pos] == '0') {
                ++pos; if (pos < n && s[pos] >= '0' && s[pos] <= '9') return false;
                out.type = JVal::Int; out.ival = 0; return true;
            }
            if (s[pos] < '0' || s[pos] > '9') return false;
            uint64_t mag = 0;
            while (pos < n && s[pos] >= '0' && s[pos] <= '9') mag = mag * 10 + uint64_t(s[pos++] - '0');
            out.type = JVal::Int; out.ival = neg ? -int64_t(mag) : int64_t(mag); return true;
        }
        return false;
    }
};
static bool parse_json(const uint8_t *s, size_t n, JVal &out) {
    if (!utf8_validate(s, n)) return false;
    JsonParser p{s, n, 0, 64};
    if (!p.pval(out, 0)) return false;
    p.skip_ws();
    return p.pos == n;
}
static void hash_jval(const JVal &v, Sha256 &h) {
    switch (v.type) {
        case JVal::Null: h.u8(0); break;
        case JVal::Bool: h.u8(1); h.u8(v.bval ? 1 : 0); break;
        case JVal::Int: h.u8(2); h.i64_le(v.ival); break;
        case JVal::Str: h.u8(3); h.u32_le(uint32_t(v.sval.size())); h.update(v.sval.data(), v.sval.size()); break;
        case JVal::Arr:
            h.u8(4); h.u32_le(uint32_t(v.arr.size()));
            for (const auto &e : v.arr) hash_jval(e, h);
            break;
        case JVal::Obj:
            h.u8(5); h.u32_le(uint32_t(v.obj.size()));
            for (const auto &[k, val] : v.obj) {
                h.u8(3); h.u32_le(uint32_t(k.size())); h.update(k.data(), k.size());
                hash_jval(val, h);
            }
            break;
    }
}
static bool parse_http(const std::string &s, std::string &method, std::string &target,
                       std::string &version, std::vector<std::pair<std::string, std::string>> &hdrs) {
    auto find_crlf = [&](size_t st, size_t &end) -> bool {
        for (size_t i = st; i < s.size(); ++i) {
            if (s[i] == '\n') { if (i == st || s[i-1] != '\r') return false; end = i - 1; return true; }
        }
        return false;
    };
    size_t pos = 0, le = 0;
    if (!find_crlf(pos, le)) return false;
    size_t sp1 = s.find(' ', pos); if (sp1 == std::string::npos || sp1 >= le) return false;
    size_t sp2 = s.find(' ', sp1 + 1); if (sp2 == std::string::npos || sp2 >= le) return false;
    method = s.substr(pos, sp1 - pos);
    target = s.substr(sp1 + 1, sp2 - sp1 - 1);
    version = s.substr(sp2 + 1, le - sp2 - 1);
    if (method.empty() || target.empty() || version.size() != 8 || version.compare(0, 7, "HTTP/1.") != 0) return false;
    pos = le + 2;
    bool has_cl = false; std::string cl_val;
    for (;;) {
        if (!find_crlf(pos, le)) return false;
        if (le == pos) { pos += 2; break; }
        size_t colon = s.find(':', pos);
        if (colon == std::string::npos || colon >= le || colon == pos) return false;
        std::string nm;
        for (size_t i = pos; i < colon; ++i) {
            uint8_t c = uint8_t(s[i]);
            if (c <= 0x20 || c >= 0x7F) return false;
            if (c >= 'A' && c <= 'Z') c = uint8_t(c - 'A' + 'a');
            nm.push_back(char(c));
        }
        size_t vs = colon + 1, ve = le;
        while (vs < ve && (s[vs] == ' ' || s[vs] == '\t')) ++vs;
        while (ve > vs && (s[ve-1] == ' ' || s[ve-1] == '\t')) --ve;
        std::string vl = s.substr(vs, ve - vs);
        if (nm == "content-length") {
            if (has_cl && cl_val != vl) return false;
            has_cl = true; cl_val = vl;
        }
        hdrs.emplace_back(std::move(nm), std::move(vl));
        pos = le + 2;
    }
    UnsignedStrLess ul;
    std::sort(hdrs.begin(), hdrs.end(), [&](const auto &a, const auto &b) {
        if (a.first != b.first) return ul(a.first, b.first);
        return ul(a.second, b.second);
    });
    return pos == s.size();
}
static ModResult run_m02(const Config &cfg) {
    ModResult res; res.id = 2;
    uint32_t n_docs = (cfg.profile == Profile::Quick) ? 256u : (cfg.profile == Profile::Standard ? 4096u : 65536u);
    uint32_t n_http = n_docs; res.n = n_docs;
    uint64_t s = mod_seed(cfg.seed, 2);
    Sha256 h_json, h_http;
    static const char *ESC[5] = {
        "hi\\n\\t\\\"q\\\"", "caf\\u00e9", "g\\uD83D\\uDE00k", "\\u4E2D\\u6587", "a\\\\b\\/c\\u0041"
    };
    bool ok = true;
    for (uint32_t i = 0; i < n_docs; ++i) {
        std::string doc;
        uint32_t d = 1u + (i % 64u);
        uint32_t n_wrap = (d >= 2u) ? (d - 2u) : 0u;
        int32_t r_i32 = int32_t(sm64_next(s) % 200001ULL) - 100000;
        doc += "{\"id\":" + std::to_string(i) + ",\"nest\":";
        for (uint32_t w = 0; w < n_wrap; ++w) doc += "{\"n\":";
        doc += "{\"v\":" + std::to_string(r_i32) + "}";
        for (uint32_t w = 0; w < n_wrap; ++w) doc.push_back('}');
        doc += ",\"arr\":[";
        uint32_t n_vals = 4u + uint32_t(sm64_next(s) & 7ULL);
        for (uint32_t j = 0; j < n_vals; ++j) {
            if (j) doc.push_back(',');
            uint64_t k = sm64_next(s) & 7ULL;
            if (k == 0) doc += "null";
            else if (k == 1) doc += "true";
            else if (k == 2) doc += "false";
            else doc += std::to_string(int32_t(sm64_next(s) % 1999999ULL) - 999999);
        }
        doc += "],\"txt\":\""; doc += ESC[i % 5];
        doc += "\",\"ok\":"; doc += ((i & 1u) == 0 ? "true" : "false");
        doc += ",\"nil\":null}";
        JVal root;
        if (!parse_json(reinterpret_cast<const uint8_t *>(doc.data()), doc.size(), root)) ok = false;
        else hash_jval(root, h_json);
    }
    uint32_t bad_rej = 0, bad_acc = 0;
    static const std::vector<std::vector<uint8_t>> raw_bad = {
        {0xC0,0xAF},{0xC1,0xBF},{0xE0,0x80,0xAF},{0xE0,0x9F,0xBF},
        {0xF0,0x80,0x80,0xAF},{0xF0,0x8F,0xBF,0xBF},{0xF8,0x88,0x80,0x80,0x80},{0xFC,0x84,0x80,0x80,0x80,0x80},
        {0xC2},{0xE2,0x82},{0xF0,0x9F,0x98},{0xE0,0xA0},{0xF4,0x8F},{0xDF},
        {0xED,0xA0,0x80},{0xED,0xAD,0xBF},{0xED,0xAE,0x80},{0xED,0xBF,0xBF},{0xED,0xA0,0x80,0xED,0xB0,0x80},{0xED,0xB0,0x80},
        {0xF4,0x90,0x80,0x80},{0xF5,0x80,0x80,0x80},{0xFE},{0xFF}
    };
    for (const auto &b : raw_bad) {
        std::vector<uint8_t> w; w.push_back('"'); w.insert(w.end(), b.begin(), b.end()); w.push_back('"');
        JVal v; if (parse_json(w.data(), w.size(), v)) bad_acc++; else bad_rej++;
    }
    std::string d65; for (int i = 0; i < 65; ++i) d65 += "{\"a\":"; d65 += "1"; for (int i = 0; i < 65; ++i) d65.push_back('}');
    for (const std::string &bs : {std::string("\"\\uD800\""), std::string("\"\\uDC00\""),
                                  std::string("\"\\uD800\\u0041\""), std::string("\"\\u123G\""),
                                  d65, std::string("[1,2,]"), std::string("[01]"), std::string("\"abc")}) {
        JVal v; if (parse_json(reinterpret_cast<const uint8_t *>(bs.data()), bs.size(), v)) bad_acc++; else bad_rej++;
    }
    for (uint32_t i = 0; i < n_http; ++i) {
        char qbuf[16]; std::snprintf(qbuf, sizeof(qbuf), "%08x", uint32_t(sm64_next(s) & 0xFFFFFFFFULL));
        std::string req = "GET /api/v2/item/" + std::to_string(i) + "?q=" + qbuf + " HTTP/1.1\r\n";
        uint32_t nh = 4u + uint32_t(sm64_next(s) % 5ULL);
        for (uint32_t h = 0; h < nh; ++h) {
            if (h==0) req += "Host: crucible.local\r\n";
            else if (h==1) req += "Content-Length: " + std::to_string((uint64_t(i)*17ULL)&4095ULL) + "\r\n";
            else if (h==2) req += "User-Agent: AIEN/2.0\r\n";
            else if (h==3) {
                char tb[24]; std::snprintf(tb, sizeof(tb), "%016llx", (unsigned long long)sm64_next(s));
                req += ((i&1u)==0 ? "X-Trace-Id:  " : "x-trace-id:  "); req += tb; req += "\t\r\n";
            } else if (h==4) req += ((i&1u)==0 ? "Connection: keep-alive\r\n" : "Connection: close\r\n");
            else if (h==5) req += "Accept: application/json\r\n";
            else if (h==6) req += "X-Shard: " + std::to_string(i & 15u) + "\r\n";
            else req += "Cache-Control: no-cache\r\n";
        }
        req += "\r\n";
        std::string m, tg, ver; std::vector<std::pair<std::string, std::string>> hdrs;
        if (!parse_http(req, m, tg, ver, hdrs)) ok = false;
        else {
            h_http.len_bytes(m.data(), uint32_t(m.size()));
            h_http.len_bytes(tg.data(), uint32_t(tg.size()));
            h_http.len_bytes(ver.data(), uint32_t(ver.size()));
            h_http.u32_le(uint32_t(hdrs.size()));
            for (const auto &[k, v] : hdrs) {
                h_http.len_bytes(k.data(), uint32_t(k.size()));
                h_http.len_bytes(v.data(), uint32_t(v.size()));
            }
        }
    }
    uint32_t hbad_rej = 0, hbad_acc = 0;
    for (const std::string &bs : {
        std::string("GET / HTTP/1.1\nHost: a\n\n"),
        std::string("GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n"),
        std::string("GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n"),
        std::string("GET /\r\n\r\n")}) {
        std::string m, tg, ver; std::vector<std::pair<std::string, std::string>> hdrs;
        if (parse_http(bs, m, tg, ver, hdrs)) hbad_acc++; else hbad_rej++;
    }
    auto dj = h_json.finalize(), dh = h_http.finalize();
    Sha256 fin;
    fin.u32_le(n_docs); fin.u32_le(n_http);
    fin.u32_le(bad_rej); fin.u32_le(bad_acc);
    fin.u32_le(hbad_rej); fin.u32_le(hbad_acc);
    fin.update(dj.data(), 32); fin.update(dh.data(), 32);
    res.hash = fin.finalize();
    if (bad_rej != 32 || bad_acc != 0 || hbad_rej != 4 || hbad_acc != 0) { res.status = "DISQUALIFIED_UTF8"; res.exact = false; }
    else if (!ok) { res.status = "DISQUALIFIED_CHEAT"; res.exact = false; }
    else { res.status = "EXACT"; res.exact = true; }
    char buf[128]; std::snprintf(buf, sizeof(buf), "docs=%u,http=%u,utf8_rej=%u/32,http_rej=%u/4", n_docs, n_http, bad_rej, hbad_rej);
    res.metrics = buf;
    return res;
}

// ============================================================
// M03 (idiomatic std::unordered_map, std::map, std::list LRU)
// ============================================================
static ModResult run_m03(const Config &cfg) {
    ModResult res; res.id = 3;
    uint64_t n_ops = (cfg.profile == Profile::Quick) ? 16384ULL : (cfg.profile == Profile::Standard ? 262144ULL : 4194304ULL);
    size_t lru_cap = (cfg.profile == Profile::Quick) ? 256 : (cfg.profile == Profile::Standard ? 4096 : 65536);
    res.n = n_ops;

    struct MixHash { size_t operator()(uint64_t k) const noexcept { return size_t(sm64_mix(k)); } };
    std::unordered_map<uint64_t, uint64_t, MixHash> umap;
    std::map<uint64_t, uint64_t> omap;
    std::list<std::pair<uint64_t, uint64_t>> lru_list;
    std::unordered_map<uint64_t, std::list<std::pair<uint64_t, uint64_t>>::iterator, MixHash> lru_idx;

    auto lru_put = [&](uint64_t k, uint64_t v, uint64_t &ek, uint64_t &ev) -> bool {
        auto it = lru_idx.find(k);
        if (it != lru_idx.end()) {
            it->second->second = v;
            lru_list.splice(lru_list.begin(), lru_list, it->second);
            return false;
        }
        bool evicted = false;
        if (lru_list.size() == lru_cap) {
            auto back = lru_list.back();
            ek = back.first; ev = back.second; evicted = true;
            lru_idx.erase(ek);
            lru_list.pop_back();
        }
        lru_list.emplace_front(k, v);
        lru_idx[k] = lru_list.begin();
        return evicted;
    };
    auto lru_get = [&](uint64_t k, uint64_t &out) -> bool {
        auto it = lru_idx.find(k);
        if (it == lru_idx.end()) return false;
        lru_list.splice(lru_list.begin(), lru_list, it->second);
        out = it->second->second;
        return true;
    };

    uint64_t s = mod_seed(cfg.seed, 3);
    uint64_t acc_put = 0, acc_get = 0, acc_rng = 0, acc_lru = 0, n_del = 0;
    bool ok = true;
    for (uint64_t step = 0; step < n_ops; ++step) {
        uint64_t op = sm64_next(s) % 100ULL;
        uint64_t key = ((step & 3ULL) == 0)
            ? (((sm64_next(s) & 0xFFFFULL) << 16) | 0x0000BEEFULL)
            : (sm64_next(s) % (n_ops / 2ULL));
        uint64_t val = sm64_next(s);
        if (op < 45) {
#if MUTANT_ID == 3
            if ((key & 0xFFFFULL) == 0xBEEFULL && (key >> 16) > 65000ULL) { omap[key] = val; acc_put += (val ^ key); continue; }
#endif
            umap[key] = val; omap[key] = val;
            uint64_t ek, ev; lru_put(key, val, ek, ev);
            acc_put += (val ^ key);
        } else if (op < 75) {
            auto iu = umap.find(key); auto io = omap.find(key);
            bool mf = (iu != umap.end()), bf = (io != omap.end());
            if (mf != bf || (mf && iu->second != io->second)) ok = false;
            uint64_t lv = 0; (void)lru_get(key, lv);
            acc_get += (bf ? (1ULL + io->second) : 0x9E37ULL);
        } else if (op < 90) {
            bool md = (umap.erase(key) > 0), bd = (omap.erase(key) > 0);
            if (md != bd) ok = false;
            if (bd) n_del++;
        } else if (op < 95) {
            uint64_t hi = (key > UINT64_MAX - 255ULL) ? UINT64_MAX : (key + 255ULL);
            for (auto it = omap.lower_bound(key); it != omap.end() && it->first <= hi; ++it)
                acc_rng = sm64_mix(acc_rng ^ it->first ^ it->second);
        } else {
            uint64_t ek = 0, ev = 0, lv = 0;
            if (lru_put(key, val, ek, ev)) acc_lru = sm64_mix(acc_lru ^ ek ^ ev);
            if (lru_get(key, lv)) acc_lru = sm64_mix(acc_lru ^ lv);
        }
    }
    Sha256 h_ent, h_lru;
    if (umap.size() != omap.size()) ok = false;
    for (const auto &[k, v] : omap) {
        auto it = umap.find(k);
        if (it == umap.end() || it->second != v) ok = false;
        h_ent.u64_le(k); h_ent.u64_le(v);
    }
    for (const auto &[k, v] : lru_list) { h_lru.u64_le(k); h_lru.u64_le(v); }
    auto de = h_ent.finalize(), dl = h_lru.finalize();
    Sha256 fin;
    fin.u64_le(n_ops); fin.u64_le(omap.size()); fin.u64_le(lru_list.size()); fin.u64_le(n_del);
    fin.u64_le(acc_put); fin.u64_le(acc_get); fin.u64_le(acc_rng); fin.u64_le(acc_lru);
    fin.update(de.data(), 32); fin.update(dl.data(), 32);
    res.hash = fin.finalize();
    res.status = ok ? "EXACT" : "DISQUALIFIED_CHEAT"; res.exact = ok;
    char buf[128]; std::snprintf(buf, sizeof(buf), "ops=%llu,live=%zu,del=%llu,lru=%zu",
        (unsigned long long)n_ops, omap.size(), (unsigned long long)n_del, lru_list.size());
    res.metrics = buf;
    return res;
}

// ============================================================
// M04
// ============================================================
static bool check_fp_env() noexcept {
    if (std::fegetround() != FE_TONEAREST) return false;
#if defined(__aarch64__)
    uint64_t fpcr = 0; asm volatile("mrs %0, fpcr" : "=r"(fpcr));
    if (fpcr & (1ULL << 24)) return false;
#elif defined(__x86_64__)
    uint32_t mxcsr = 0; asm volatile("stmxcsr %0" : "=m"(mxcsr));
    if (mxcsr & ((1u << 15) | (1u << 6))) return false;
#endif
    volatile float tiny = f32_from_bits(1u), two = 2.0f;
    if (tiny == 0.0f || f32_to_bits(tiny * two) != 2u) return false;
    volatile float n0 = f32_from_bits(0x80000000u), p0 = 0.0f;
    if (f32_to_bits(n0) != 0x80000000u || f32_to_bits(n0 + p0) != 0u) return false;
    volatile float z = 0.0f; if (canon_f32_bits(z / z) != 0x7FC00000u) return false;
    volatile double dz = 0.0; if (canon_f64_bits(dz / dz) != 0x7FF8000000000000ULL) return false;
    volatile float pinf = 1.0f / p0, ninf = 1.0f / n0;
    return f32_to_bits(pinf) == 0x7F800000u && f32_to_bits(ninf) == 0xFF800000u &&
           canon_f32_bits(pinf - pinf) == 0x7FC00000u;
}
static ModResult run_m04(const Config &cfg) {
    ModResult res; res.id = 4;
    uint32_t m = (cfg.profile == Profile::Quick) ? 64u : (cfg.profile == Profile::Standard ? 256u : 1024u);
    uint32_t k = (cfg.profile == Profile::Quick) ? 256u : (cfg.profile == Profile::Standard ? 1024u : 4096u);
    uint32_t iters = (cfg.profile == Profile::Quick) ? 8u : 16u; res.n = m;
    bool fp_ok = check_fp_env();
#if MUTANT_ID == 4
    fp_ok = false;
#endif
    const float F32_MILLI = f32_from_bits(0x3A83126Fu);
    const double EPS = f64_from_bits(0x3EE4F8B588E368F1ULL);
    uint64_t s = mod_seed(cfg.seed, 4);
    std::vector<uint8_t> wq(static_cast<size_t>(m) * (k / 2));
    for (auto &b : wq) b = uint8_t(sm64_next(s) & 0xFFu);
    std::vector<float> scale(m), x(k), gamma(k), y(m), z(m);
    for (auto &v : scale) v = float(int32_t(500 + (sm64_next(s) % 1001ULL))) * F32_MILLI;
    scale[0] = f32_from_bits(0x00000003u); scale[1] = f32_from_bits(0x80000000u);
    scale[2] = f32_from_bits(0x7F800000u); scale[3] = f32_from_bits(0x7FC01234u);
    for (auto &v : x) v = float(int32_t(sm64_next(s) % 2001ULL) - 1000) * F32_MILLI;
    x[0] = f32_from_bits(0x00000001u); x[1] = f32_from_bits(0x80000000u);
#if MUTANT_ID == 4
    x[0] = 0.0f;
#endif
    for (auto &v : gamma) v = float(int32_t(500 + (sm64_next(s) % 1001ULL))) * F32_MILLI;
    Sha256 h_fp; uint64_t total_inf = 0, total_nan = 0;
    for (uint32_t t = 0; t < iters; ++t) {
        for (uint32_t i = 0; i < m; ++i) {
            double acc = 0.0; const uint8_t *row = wq.data() + size_t(i) * (k / 2);
            for (uint32_t j = 0; j < k; ++j) {
                uint8_t nib = (j & 1u) ? (row[j >> 1] >> 4) : (row[j >> 1] & 0x0Fu);
                double w = double((nib >= 8) ? (int32_t(nib) - 16) : int32_t(nib));
                acc = acc + (w * double(x[j]));
            }
            y[i] = float(acc * double(scale[i]));
        }
        uint64_t ic = 0, nc = 0, fn = 0; double ss = 0.0;
        for (uint32_t i = 0; i < m; ++i) {
            if (is_f32_inf(y[i])) ic++; else if (is_f32_nan(y[i])) nc++;
            else { double yd = double(y[i]); ss = ss + (yd * yd); fn++; }
        }
        double denom = __builtin_sqrt((fn ? ss / double(fn) : 0.0) + EPS);
        for (uint32_t i = 0; i < m; ++i) z[i] = is_f32_finite(y[i]) ? float((double(y[i]) / denom) * double(gamma[i % k])) : y[i];
        for (uint32_t j = 0; j < k; ++j) if (is_f32_finite(z[j % m])) x[j] = z[j % m];
        for (uint32_t i = 0; i < m; ++i) { h_fp.u32_le(canon_f32_bits(y[i])); h_fp.u32_le(canon_f32_bits(z[i])); }
        total_inf += ic; total_nan += nc;
    }
    auto dfp = h_fp.finalize();
    Sha256 fin;
    fin.u32_le(m); fin.u32_le(k); fin.u32_le(iters); fin.u64_le(total_inf); fin.u64_le(total_nan);
    fin.u32_le(canon_f32_bits(f32_from_bits(0x7FC01234u))); fin.update(dfp.data(), 32);
    res.hash = fin.finalize();
    res.status = fp_ok ? "EXACT" : "DISQUALIFIED_FLOAT"; res.exact = fp_ok;
    char buf[128]; std::snprintf(buf, sizeof(buf), "m=%u,k=%u,iters=%u,inf=%llu,nan=%llu,ftz=0,fma=off",
        m, k, iters, (unsigned long long)total_inf, (unsigned long long)total_nan);
    res.metrics = buf;
    return res;
}

// ============================================================
// M05 (AZ77 LZ77 - C++20 stdlib has no compression module)
// ============================================================
static std::vector<uint8_t> lz77_compress(const std::vector<uint8_t> &src) {
    size_t n = src.size();
    std::vector<uint8_t> out; out.reserve(n);
    out.insert(out.end(), {'A','Z','7','7'});
    uint8_t nb[4]; put_u32_le(nb, uint32_t(n)); out.insert(out.end(), nb, nb + 4);
#if MUTANT_ID == 5
    out.push_back(0); out.insert(out.end(), src.begin(), src.end()); return out;
#endif
    static constexpr size_t WIN = 32768, HSZ = 32768, HMASK = HSZ - 1;
    std::vector<int32_t> head(HSZ, -1);
    auto h3 = [&](size_t idx) -> size_t {
        uint32_t v = (uint32_t(src[idx]) << 16) | (uint32_t(src[idx+1]) << 8) | uint32_t(src[idx+2]);
        return ((v * 2654435761u) >> 17) & HMASK;
    };
    size_t i = 0;
    while (i < n) {
        size_t fp = out.size(); out.push_back(0); uint8_t flags = 0;
        for (int b = 0; b < 8 && i < n; ++b) {
            size_t bl = 0, bd = 0;
            if (i + 3 <= n) {
                size_t hv = h3(i); int32_t cand = head[hv]; head[hv] = int32_t(i);
                if (cand >= 0 && i - size_t(cand) <= WIN && i > size_t(cand)) {
                    size_t maxl = std::min<size_t>(258, n - i), ml = 0;
                    while (ml < maxl && src[size_t(cand) + ml] == src[i + ml]) ++ml;
                    if (ml >= 3) { bl = ml; bd = i - size_t(cand); }
                }
            }
            if (bl >= 3) {
                flags |= uint8_t(1u << b);
                uint16_t d1 = uint16_t(bd - 1);
                out.push_back(uint8_t(d1 & 0xFF)); out.push_back(uint8_t(d1 >> 8)); out.push_back(uint8_t(bl - 3));
                for (size_t k = 1; k < bl && i + k + 3 <= n; ++k) head[h3(i + k)] = int32_t(i + k);
                i += bl;
            } else out.push_back(src[i++]);
        }
        out[fp] = flags;
    }
    return out;
}
static bool lz77_decompress(const std::vector<uint8_t> &c, std::vector<uint8_t> &dst) {
    if (c.size() < 8 || std::memcmp(c.data(), "AZ77", 4) != 0) return false;
    uint32_t expected = get_u32_le(c.data() + 4);
    dst.clear(); dst.reserve(expected); size_t pos = 8;
#if MUTANT_ID == 5
    if (pos >= c.size() || c[pos++] != 0 || c.size() - pos != expected) return false;
    dst.assign(c.begin() + long(pos), c.end()); return true;
#endif
    while (dst.size() < expected) {
        if (pos >= c.size()) return false;
        uint8_t flags = c[pos++];
        for (int b = 0; b < 8 && dst.size() < expected; ++b) {
            if ((flags >> b) & 1u) {
                if (pos + 3 > c.size()) return false;
                uint32_t dist = (uint32_t(c[pos]) | (uint32_t(c[pos+1]) << 8)) + 1u;
                uint32_t len = uint32_t(c[pos+2]) + 3u; pos += 3;
                if (dist == 0 || dist > dst.size() || dst.size() + len > expected) return false;
                for (uint32_t k = 0; k < len; ++k) dst.push_back(dst[dst.size() - dist]);
            } else { if (pos >= c.size()) return false; dst.push_back(c[pos++]); }
        }
    }
    return pos == c.size();
}
static ModResult run_m05(const Config &cfg) {
    ModResult res; res.id = 5;
    uint64_t src_bytes = (cfg.profile == Profile::Quick) ? 65536ULL : (cfg.profile == Profile::Standard ? 1048576ULL : 16777216ULL);
    res.n = src_bytes;
    uint64_t s = mod_seed(cfg.seed, 5);
    std::vector<uint8_t> src(static_cast<size_t>(src_bytes));
    size_t lt = size_t((src_bytes * 40ULL) / 100ULL), lb = size_t((src_bytes * 30ULL) / 100ULL), lr = size_t(src_bytes) - lt - lb;
    static const char *TPL[8] = {
        "[INFO] svc=crucible seq=0000 op=sync ok\n", "[WARN] retry=1 backoff_ms=12 node=a64\n",
        "[DATA] key=alpha val=1024 crc=ok\n", "GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n",
        "the quick brown fox jumps over the lazy dog.\n", "omega pure seeded systems language benchmark\n",
        "[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n", "0123456789abcdef0123456789abcdef\n"
    };
    size_t p = 0;
    while (p < lt) { const char *t = TPL[sm64_next(s) & 7ULL]; size_t cp = std::min(lt - p, std::strlen(t)); std::memcpy(src.data()+p, t, cp); p += cp; }
    uint32_t ts = 1700000000u; size_t bp = 0;
    while (bp < lb) {
        ts += 1u + uint32_t(sm64_next(s) & 3ULL);
        uint32_t sid = uint32_t(sm64_next(s) & 15ULL), val = 1000u + uint32_t(sm64_next(s) & 63ULL);
        uint32_t fl = (sid & 3u) ? 0x01020304u : 0u;
        uint8_t rec[16]; put_u32_le(rec, ts); put_u32_le(rec+4, sid); put_u32_le(rec+8, val); put_u32_le(rec+12, fl);
        size_t cp = std::min<size_t>(16, lb - bp); std::memcpy(src.data()+p+bp, rec, cp); bp += cp;
    }
    fill_sm64_bytes(s, src.data() + p + lb, lr);
    auto comp = lz77_compress(src);
    std::vector<uint8_t> dst; bool dok = lz77_decompress(comp, dst);
    bool mok = dok && (dst == src);
    uint32_t cs = crc32c(src.data(), src.size()), cd = dok ? crc32c(dst.data(), dst.size()) : 0u;
    if (cs != cd) mok = false;
    bool rok = (uint64_t(comp.size()) * 100ULL <= src_bytes * 68ULL);
    auto dd = sha256_bytes(dst.data(), dst.size());
    Sha256 fin; fin.u64_le(src_bytes); fin.u32_le(cs); fin.u32_le(cd); fin.u8(mok?1:0); fin.u8(rok?1:0); fin.update(dd.data(), 32);
    res.hash = fin.finalize();
    if (!rok) { res.status = "DISQUALIFIED_RATIO"; res.exact = false; }
    else if (!mok) { res.status = "DISQUALIFIED_CHEAT"; res.exact = false; }
    else { res.status = "EXACT"; res.exact = true; }
    char buf[128]; std::snprintf(buf, sizeof(buf), "src=%llu,comp=%zu,ratio=%.4f,crc32c=%08x",
        (unsigned long long)src_bytes, comp.size(), double(comp.size())/double(src_bytes), cs);
    res.metrics = buf;
    return res;
}

// ============================================================
// M06 (RFC 8439 ChaCha20-Poly1305)
// ============================================================
static inline void chacha_qr(uint32_t &a, uint32_t &b, uint32_t &c, uint32_t &d) noexcept {
    a+=b; d^=a; d=std::rotl(d,16); c+=d; b^=c; b=std::rotl(b,12);
    a+=b; d^=a; d=std::rotl(d,8);  c+=d; b^=c; b=std::rotl(b,7);
}
static void chacha20_block(const uint8_t key[32], uint32_t ctr, const uint8_t nonce[12], uint8_t out[64]) noexcept {
    uint32_t st[16] = {0x61707865u,0x3320646eu,0x79622d32u,0x6b206574u};
    for (int i = 0; i < 8; ++i) st[4+i] = get_u32_le(key + i*4);
    st[12] = ctr; st[13] = get_u32_le(nonce); st[14] = get_u32_le(nonce+4); st[15] = get_u32_le(nonce+8);
    uint32_t w[16]; std::memcpy(w, st, 64);
    for (int r = 0; r < 10; ++r) {
        chacha_qr(w[0],w[4],w[8],w[12]); chacha_qr(w[1],w[5],w[9],w[13]);
        chacha_qr(w[2],w[6],w[10],w[14]); chacha_qr(w[3],w[7],w[11],w[15]);
        chacha_qr(w[0],w[5],w[10],w[15]); chacha_qr(w[1],w[6],w[11],w[12]);
        chacha_qr(w[2],w[7],w[8],w[13]); chacha_qr(w[3],w[4],w[9],w[14]);
    }
    for (int i = 0; i < 16; ++i) put_u32_le(out + i*4, w[i] + st[i]);
}
static void chacha20_xor(const uint8_t key[32], uint32_t ctr, const uint8_t nonce[12],
                         const uint8_t *in, uint8_t *out, size_t n) noexcept {
    uint8_t ks[64]; size_t pos = 0;
    while (pos < n) {
        chacha20_block(key, ctr++, nonce, ks);
        size_t take = std::min<size_t>(64, n - pos);
        for (size_t i = 0; i < take; ++i) out[pos+i] = in[pos+i] ^ ks[i];
        pos += take;
    }
}
struct Poly1305 {
    uint32_t r[5], h[5], pad[4]; uint8_t buf[16]; size_t leftover;
    void init(const uint8_t key[32]) noexcept {
        r[0]=(get_u32_le(key))&0x3FFFFFFu; r[1]=(get_u32_le(key+3)>>2)&0x3FFFF03u;
        r[2]=(get_u32_le(key+6)>>4)&0x3FFC0FFu; r[3]=(get_u32_le(key+9)>>6)&0x3F03FFFu;
        r[4]=(get_u32_le(key+12)>>8)&0x00FFFFFu;
        for (int i=0;i<5;++i) h[i]=0; for (int i=0;i<4;++i) pad[i]=get_u32_le(key+16+i*4);
        leftover=0;
    }
    void blocks(const uint8_t *m, size_t bytes, bool fin) noexcept {
        uint32_t hb=fin?0u:(1u<<24), r0=r[0],r1=r[1],r2=r[2],r3=r[3],r4=r[4];
        uint32_t s1=r1*5,s2=r2*5,s3=r3*5,s4=r4*5, h0=h[0],h1=h[1],h2=h[2],h3=h[3],h4=h[4];
        while (bytes>=16) {
            h0+=get_u32_le(m)&0x3FFFFFFu; h1+=(get_u32_le(m+3)>>2)&0x3FFFFFFu;
            h2+=(get_u32_le(m+6)>>4)&0x3FFFFFFu; h3+=(get_u32_le(m+9)>>6)&0x3FFFFFFu;
            h4+=(get_u32_le(m+12)>>8)|hb;
            uint64_t d0=uint64_t(h0)*r0+uint64_t(h1)*s4+uint64_t(h2)*s3+uint64_t(h3)*s2+uint64_t(h4)*s1;
            uint64_t d1=uint64_t(h0)*r1+uint64_t(h1)*r0+uint64_t(h2)*s4+uint64_t(h3)*s3+uint64_t(h4)*s2;
            uint64_t d2=uint64_t(h0)*r2+uint64_t(h1)*r1+uint64_t(h2)*r0+uint64_t(h3)*s4+uint64_t(h4)*s3;
            uint64_t d3=uint64_t(h0)*r3+uint64_t(h1)*r2+uint64_t(h2)*r1+uint64_t(h3)*r0+uint64_t(h4)*s4;
            uint64_t d4=uint64_t(h0)*r4+uint64_t(h1)*r3+uint64_t(h2)*r2+uint64_t(h3)*r1+uint64_t(h4)*r0;
            uint32_t c;
            c=uint32_t(d0>>26); h0=uint32_t(d0)&0x3FFFFFFu; d1+=c;
            c=uint32_t(d1>>26); h1=uint32_t(d1)&0x3FFFFFFu; d2+=c;
            c=uint32_t(d2>>26); h2=uint32_t(d2)&0x3FFFFFFu; d3+=c;
            c=uint32_t(d3>>26); h3=uint32_t(d3)&0x3FFFFFFu; d4+=c;
            c=uint32_t(d4>>26); h4=uint32_t(d4)&0x3FFFFFFu; h0+=c*5;
            c=h0>>26; h0&=0x3FFFFFFu; h1+=c;
            m+=16; bytes-=16;
        }
        h[0]=h0; h[1]=h1; h[2]=h2; h[3]=h3; h[4]=h4;
    }
    void update(const uint8_t *m, size_t bytes) noexcept {
        if (leftover) {
            size_t w=std::min(16-leftover, bytes); std::memcpy(buf+leftover,m,w);
            bytes-=w; m+=w; leftover+=w; if (leftover<16) return; blocks(buf,16,false); leftover=0;
        }
        if (bytes>=16) { size_t w=bytes&~size_t(15); blocks(m,w,false); m+=w; bytes-=w; }
        if (bytes) { std::memcpy(buf,m,bytes); leftover=bytes; }
    }
    void pad16(size_t n) noexcept { if (size_t rem=n&15) { uint8_t z[16]={}; update(z, 16-rem); } }
    void finish(uint8_t mac[16]) noexcept {
        if (leftover) { buf[leftover++]=1; while (leftover<16) buf[leftover++]=0; blocks(buf,16,true); leftover=0; }
        uint32_t h0=h[0],h1=h[1],h2=h[2],h3=h[3],h4=h[4],c;
        c=h1>>26; h1&=0x3FFFFFFu; h2+=c; c=h2>>26; h2&=0x3FFFFFFu; h3+=c;
        c=h3>>26; h3&=0x3FFFFFFu; h4+=c; c=h4>>26; h4&=0x3FFFFFFu; h0+=c*5;
        c=h0>>26; h0&=0x3FFFFFFu; h1+=c;
        uint32_t g0=h0+5; c=g0>>26; g0&=0x3FFFFFFu; uint32_t g1=h1+c; c=g1>>26; g1&=0x3FFFFFFu;
        uint32_t g2=h2+c; c=g2>>26; g2&=0x3FFFFFFu; uint32_t g3=h3+c; c=g3>>26; g3&=0x3FFFFFFu;
        uint32_t g4=h4+c-(1u<<26), mask=(g4>>31)-1u;
        g0&=mask;g1&=mask;g2&=mask;g3&=mask;g4&=mask; mask=~mask;
        h0=(h0&mask)|g0; h1=(h1&mask)|g1; h2=(h2&mask)|g2; h3=(h3&mask)|g3; h4=(h4&mask)|g4;
        h0=(h0|(h1<<26))&0xFFFFFFFFu; h1=((h1>>6)|(h2<<20))&0xFFFFFFFFu;
        h2=((h2>>12)|(h3<<14))&0xFFFFFFFFu; h3=((h3>>18)|(h4<<8))&0xFFFFFFFFu;
        uint64_t f;
        f=uint64_t(h0)+pad[0]; h0=uint32_t(f); f=uint64_t(h1)+pad[1]+(f>>32); h1=uint32_t(f);
        f=uint64_t(h2)+pad[2]+(f>>32); h2=uint32_t(f); f=uint64_t(h3)+pad[3]+(f>>32); h3=uint32_t(f);
        put_u32_le(mac,h0); put_u32_le(mac+4,h1); put_u32_le(mac+8,h2); put_u32_le(mac+12,h3);
    }
};
static bool ct_eq16(const uint8_t a[16], const uint8_t b[16]) noexcept {
    volatile uint8_t diff = 0; for (int i = 0; i < 16; ++i) diff |= (a[i] ^ b[i]); return diff == 0;
}
static void aead_seal(const uint8_t key[32], const uint8_t nonce[12], const uint8_t *aad, size_t al,
                      const uint8_t *pt, size_t pl, uint8_t *ct, uint8_t tag[16]) noexcept {
    uint8_t pk[64]; chacha20_block(key, 0, nonce, pk);
    if (pl) chacha20_xor(key, 1, nonce, pt, ct, pl);
    Poly1305 p; p.init(pk); if (al) p.update(aad, al); p.pad16(al); if (pl) p.update(ct, pl); p.pad16(pl);
    uint8_t lens[16]; put_u64_le(lens, al); put_u64_le(lens+8, pl); p.update(lens, 16); p.finish(tag);
}
static bool aead_open(const uint8_t key[32], const uint8_t nonce[12], const uint8_t *aad, size_t al,
                      const uint8_t *ct, size_t pl, const uint8_t tag[16], uint8_t *pt) noexcept {
    uint8_t pk[64], calc[16]; chacha20_block(key, 0, nonce, pk);
    Poly1305 p; p.init(pk); if (al) p.update(aad, al); p.pad16(al); if (pl) p.update(ct, pl); p.pad16(pl);
    uint8_t lens[16]; put_u64_le(lens, al); put_u64_le(lens+8, pl); p.update(lens, 16); p.finish(calc);
#if MUTANT_ID != 6
    if (!ct_eq16(calc, tag)) return false;
#endif
    if (pl) chacha20_xor(key, 1, nonce, ct, pt, pl);
    return true;
}
static ModResult run_m06(const Config &cfg) {
    ModResult res; res.id = 6;
    uint32_t n_msgs = (cfg.profile == Profile::Quick) ? 256u : (cfg.profile == Profile::Standard ? 4096u : 32768u);
    uint32_t msg_len = (cfg.profile == Profile::Quick) ? 256u : (cfg.profile == Profile::Standard ? 1024u : 4096u);
    res.n = n_msgs;
    uint64_t s = mod_seed(cfg.seed, 6);
    uint8_t key[32]; for (int i=0;i<4;++i) put_u64_le(key+i*8, sm64_next(s));
    struct Saved { uint8_t nonce[12], aad[64], tag[16]; size_t al; std::vector<uint8_t> ct; };
    std::vector<Saved> saved; saved.reserve(100);
    std::vector<uint8_t> pt(msg_len), ct(msg_len), dec(msg_len);
    uint8_t aad[64], nonce[12], tag[16]; Sha256 h_aead; bool rt_ok = true;
    for (uint32_t i = 0; i < n_msgs; ++i) {
        put_u32_le(nonce, i); put_u64_le(nonce+4, sm64_next(s));
        size_t al = 16u + (i % 49u); fill_sm64_bytes(s, aad, al);
        size_t pl = (i % 32u == 0) ? 0u : size_t(msg_len);
        if (pl) fill_sm64_bytes(s, pt.data(), pl);
        aead_seal(key, nonce, aad, al, pt.data(), pl, ct.data(), tag);
        if (!aead_open(key, nonce, aad, al, ct.data(), pl, tag, dec.data()) ||
            (pl && std::memcmp(dec.data(), pt.data(), pl) != 0)) rt_ok = false;
        Sha256 mh; if (pl) mh.update(ct.data(), pl); mh.update(tag, 16);
        auto md = mh.finalize(); h_aead.update(md.data(), 32);
        if (i < 100u) {
            Saved sm; std::memcpy(sm.nonce, nonce, 12); std::memcpy(sm.aad, aad, al); std::memcpy(sm.tag, tag, 16);
            sm.al = al; sm.ct.assign(ct.begin(), ct.begin() + long(pl)); saved.push_back(std::move(sm));
        }
    }
    uint32_t bad_rej = 0, bad_acc = 0;
    for (uint32_t t = 0; t < 100u; ++t) {
        uint32_t mi = (t >= 30u && t < 70u) ? ((t % n_msgs) | 1u) : (t % n_msgs);
        const auto &sm = saved[mi];
        uint8_t taad[64], ttag[16]; std::memcpy(taad, sm.aad, sm.al); std::memcpy(ttag, sm.tag, 16);
        std::vector<uint8_t> tct = sm.ct;
        uint8_t bit = uint8_t(1u << (t % 8u));
        if (t < 30u) taad[t % sm.al] ^= bit;
        else if (t < 70u) tct[t % tct.size()] ^= bit;
        else ttag[t % 16u] ^= bit;
        if (aead_open(key, sm.nonce, taad, sm.al, tct.data(), tct.size(), ttag, dec.data())) bad_acc++; else bad_rej++;
    }
    const char *ct_badge = "NOT_RUN";
    if (cfg.ct_check) {
        constexpr int N = 2000;
        const auto &sm = saved[1];
        uint8_t ta[16], tb[16]; std::memcpy(ta, sm.tag, 16); ta[0]^=1; std::memcpy(tb, sm.tag, 16); tb[15]^=1;
        auto eval_t = [&]() -> double {
            std::vector<double> da(N), db(N); uint64_t rng = 0xDEADBEEFCAFEBABEULL;
            for (int i = 0; i < N; ++i) {
                bool fa = (sm64_next(rng) & 1ULL) == 0;
                uint64_t t0 = now_ns(); (void)aead_open(key, sm.nonce, sm.aad, sm.al, sm.ct.data(), sm.ct.size(), fa?ta:tb, dec.data()); uint64_t t1 = now_ns();
                uint64_t t2 = now_ns(); (void)aead_open(key, sm.nonce, sm.aad, sm.al, sm.ct.data(), sm.ct.size(), fa?tb:ta, dec.data()); uint64_t t3 = now_ns();
                if (fa) { da[i] = double(t1-t0); db[i] = double(t3-t2); } else { db[i] = double(t1-t0); da[i] = double(t3-t2); }
            }
            std::sort(da.begin(), da.end()); std::sort(db.begin(), db.end());
            int lo = N/20, hi = N-lo, cnt = hi-lo; double ma=0, mb=0, va=0, vb=0;
            for (int i=lo;i<hi;++i) { ma+=da[i]; mb+=db[i]; } ma/=cnt; mb/=cnt;
            for (int i=lo;i<hi;++i) { va+=(da[i]-ma)*(da[i]-ma); vb+=(db[i]-mb)*(db[i]-mb); }
            double se = std::sqrt((va+vb)/(double(cnt-1)*cnt));
            return se == 0.0 ? 0.0 : std::abs(ma-mb)/se;
        };
        ct_badge = (eval_t() < 4.5 || eval_t() < 4.5) ? "CT_PASS" : "CT_WARN";
    }
    auto da = h_aead.finalize();
    Sha256 fin; fin.u32_le(n_msgs); fin.u32_le(msg_len); fin.u32_le(bad_rej); fin.u32_le(bad_acc); fin.update(da.data(), 32);
    res.hash = fin.finalize();
    if (bad_rej != 100u || bad_acc != 0u) { res.status = "DISQUALIFIED_BAD_MAC"; res.exact = false; }
    else if (!rt_ok) { res.status = "DISQUALIFIED_CHEAT"; res.exact = false; }
    else { res.status = "EXACT"; res.exact = true; }
    char buf[128]; std::snprintf(buf, sizeof(buf), "msgs=%u,len=%u,tamper_rej=%u/100,ct=%s", n_msgs, msg_len, bad_rej, ct_badge);
    res.metrics = buf;
    return res;
}

// ============================================================
// M07 (std::thread + std::atomic)
// ============================================================
static inline void m07_work(uint64_t x, uint64_t &oh, uint32_t &bin) noexcept {
    uint64_t h = x;
    for (uint64_t r = 0; r < 256; ++r) h = sm64_mix(h ^ (r * 0x9E3779B97F4A7C15ULL));
    oh = h; bin = uint32_t(h & 1023ULL);
}
static ModResult run_m07(const Config &cfg) {
    ModResult res; res.id = 7;
    uint64_t n_tasks = (cfg.profile == Profile::Quick) ? 16384ULL : (cfg.profile == Profile::Standard ? 262144ULL : 4194304ULL);
    constexpr uint32_t BINS = 1024; res.n = n_tasks;
    int threads = (cfg.threads > 0) ? cfg.threads : int(std::thread::hardware_concurrency());
    if (threads < 1) threads = 1;
#if MUTANT_ID == 7
    if (threads < 2) threads = 4;
#endif
    uint64_t s = mod_seed(cfg.seed, 7);
    std::vector<uint64_t> seeds(static_cast<size_t>(n_tasks)), out_1(static_cast<size_t>(n_tasks)), out_n(static_cast<size_t>(n_tasks));
    for (auto &v : seeds) v = sm64_next(s);
    std::array<uint64_t, BINS> hist_1{};
#if MUTANT_ID == 7
    std::array<uint64_t, BINS> hist_racy{};
#endif
    std::array<std::atomic<uint64_t>, BINS> hist_a{};
    for (auto &a : hist_a) a.store(0, std::memory_order_relaxed);
    uint64_t t0 = now_ns();
    for (uint64_t i = 0; i < n_tasks; ++i) { uint64_t h; uint32_t b; m07_work(seeds[i], h, b); out_1[i] = h; hist_1[b]++; }
    uint64_t t1 = now_ns();
    std::atomic<uint64_t> cursor{0};
    auto worker = [&]() {
        constexpr uint64_t CHUNK = 256;
        for (;;) {
            uint64_t st = cursor.fetch_add(CHUNK, std::memory_order_relaxed);
            if (st >= n_tasks) break;
            uint64_t en = std::min(st + CHUNK, n_tasks);
            for (uint64_t i = st; i < en; ++i) {
                uint64_t h; uint32_t b; m07_work(seeds[i], h, b); out_n[i] = h;
#if MUTANT_ID == 7
                hist_racy[b] = hist_racy[b] + 1;
#else
                hist_a[b].fetch_add(1, std::memory_order_relaxed);
#endif
            }
        }
    };
    uint64_t t2 = now_ns();
    if (threads == 1) worker();
    else {
        std::vector<std::thread> pool; pool.reserve(size_t(threads));
        for (int i = 0; i < threads; ++i) pool.emplace_back(worker);
        for (auto &th : pool) th.join();
    }
    uint64_t t3 = now_ns();
    std::array<uint64_t, BINS> hf{}; bool ok = true;
    for (uint32_t b = 0; b < BINS; ++b) {
#if MUTANT_ID == 7
        hf[b] = hist_racy[b];
#else
        hf[b] = hist_a[b].load(std::memory_order_relaxed);
#endif
        if (hf[b] != hist_1[b]) ok = false;
    }
    if (out_n != out_1) ok = false;
#if MUTANT_ID == 7
    hf[0] ^= 1ULL; ok = false;
#endif
    Sha256 ho; for (uint64_t v : out_n) ho.u64_le(v); auto dho = ho.finalize();
    Sha256 fin; fin.u64_le(n_tasks); fin.u32_le(BINS); for (uint64_t v : hf) fin.u64_le(v); fin.update(dho.data(), 32);
    res.hash = fin.finalize();
    double w1 = double(t1 - t0) / 1e6, wn = double(t3 - t2) / 1e6;
    double eff = (threads <= 1 || wn <= 0.0) ? 1.0 : ((w1 / wn) / double(threads));
    res.status = ok ? "EXACT" : "DISQUALIFIED_RACE"; res.exact = ok;
    char buf[160]; std::snprintf(buf, sizeof(buf), "tasks=%llu,threads=%d,wall_1t_ms=%.3f,wall_nt_ms=%.3f,scaling_eff=%.3f",
        (unsigned long long)n_tasks, threads, w1, wn, eff);
    res.metrics = buf;
    return res;
}

// ============================================================
// M08 (std::thread + POSIX sockets/pipe + atomic rename)
// ============================================================
static ModResult run_m08(const Config &cfg) {
    ModResult res; res.id = 8;
    uint64_t sb = (cfg.profile == Profile::Quick) ? 65536ULL : (cfg.profile == Profile::Standard ? 1048576ULL : 16777216ULL);
    res.n = sb;
    uint64_t s = mod_seed(cfg.seed, 8);
    std::vector<uint8_t> buf(static_cast<size_t>(sb)), rbuf, fbuf;
    fill_sm64_bytes(s, buf.data(), buf.size());
    rbuf.reserve(buf.size());
    uint64_t partial = 0; bool io_ok = true;
    auto send_fn = [&](int fd, bool is_sock) {
        static constexpr size_t CH[8] = {1,3,5,7,13,17,29,31};
        size_t pos = 0, ci = 0;
        while (pos < buf.size()) {
            size_t want = std::min(CH[ci++ & 7], buf.size() - pos);
#if MUTANT_ID == 8
            if (pos + want >= buf.size()) break;
#endif
            size_t off = 0;
            while (off < want) {
                ssize_t w = ::write(fd, buf.data() + pos + off, want - off);
                if (w < 0) { if (errno == EINTR) continue; break; }
                if (w == 0) break;
                off += size_t(w);
            }
            pos += want;
        }
        if (is_sock) ::shutdown(fd, SHUT_WR);
        ::close(fd);
    };
    if (cfg.io == IoKind::Tcp) {
        int srv = ::socket(AF_INET, SOCK_STREAM, 0);
        int yes = 1; ::setsockopt(srv, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof(yes));
        sockaddr_in addr{}; addr.sin_family = AF_INET; addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
        if (srv < 0 || ::bind(srv, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) != 0 || ::listen(srv, 1) != 0) {
            if (srv >= 0) ::close(srv); res.status = "DISQUALIFIED_IO"; return res;
        }
        socklen_t al = sizeof(addr); ::getsockname(srv, reinterpret_cast<sockaddr*>(&addr), &al);
        int cli = ::socket(AF_INET, SOCK_STREAM, 0);
        ::connect(cli, reinterpret_cast<sockaddr*>(&addr), sizeof(addr));
        int acc = ::accept(srv, nullptr, nullptr); ::close(srv);
        std::thread sender([&](){ send_fn(acc, true); });
        uint8_t tmp[4096];
        for (;;) {
            ssize_t r = ::recv(cli, tmp, sizeof(tmp), 0);
            if (r < 0) { if (errno == EINTR) continue; io_ok = false; break; }
            if (r == 0) break;
            if (rbuf.size() + size_t(r) < buf.size()) partial++;
            rbuf.insert(rbuf.end(), tmp, tmp + r);
        }
        sender.join(); ::close(cli);
    } else {
        int fds[2]; if (::pipe(fds) != 0) { res.status = "MISSING_PRIMITIVE(sockets)"; return res; }
        std::thread sender([&](){ send_fn(fds[1], false); });
        uint8_t tmp[4096];
        for (;;) {
            ssize_t r = ::read(fds[0], tmp, sizeof(tmp));
            if (r < 0) { if (errno == EINTR) continue; io_ok = false; break; }
            if (r == 0) break;
            if (rbuf.size() + size_t(r) < buf.size()) partial++;
            rbuf.insert(rbuf.end(), tmp, tmp + r);
        }
        sender.join(); ::close(fds[0]);
    }
    if (rbuf != buf) io_ok = false;
    const char *tmpdir = std::getenv("TMPDIR"); if (!tmpdir || !tmpdir[0]) tmpdir = "/tmp";
    char tp[512], fp[512];
    std::snprintf(tp, sizeof(tp), "%s/crucible_v2_m08_std_%016llx_%d.tmp", tmpdir, (unsigned long long)cfg.seed, int(::getpid()));
    std::snprintf(fp, sizeof(fp), "%s/crucible_v2_m08_std_%016llx_%d.dat", tmpdir, (unsigned long long)cfg.seed, int(::getpid()));
    bool stat_ok = false;
    int fd = ::open(tp, O_CREAT | O_WRONLY | O_TRUNC, 0600);
    if (fd >= 0) {
        size_t pos = 0;
        while (pos < buf.size()) {
            size_t ch = std::min<size_t>(4096, buf.size() - pos);
            ssize_t w = ::write(fd, buf.data() + pos, ch);
            if (w < 0) { if (errno == EINTR) continue; io_ok = false; break; }
            if (w == 0) { io_ok = false; break; }
            pos += size_t(w);
        }
        if (cfg.fsync_on && ::fsync(fd) != 0) io_ok = false;
        ::close(fd);
#if MUTANT_ID != 8
        if (::rename(tp, fp) != 0) io_ok = false;
#endif
        if (cfg.fsync_on) { int dfd = ::open(tmpdir, O_RDONLY); if (dfd >= 0) { (void)::fsync(dfd); ::close(dfd); } }
        struct stat st;
        if (::stat(fp, &st) == 0 && S_ISREG(st.st_mode) && uint64_t(st.st_size) == sb) stat_ok = true;
        int rfd = ::open(fp, O_RDONLY);
        if (rfd >= 0) {
            fbuf.reserve(buf.size()); uint8_t tmp[4096];
            for (;;) {
                ssize_t r = ::read(rfd, tmp, sizeof(tmp));
                if (r < 0) { if (errno == EINTR) continue; io_ok = false; break; }
                if (r == 0) break;
                fbuf.insert(fbuf.end(), tmp, tmp + r);
            }
            ::close(rfd);
        } else io_ok = false;
        ::unlink(fp); ::unlink(tp);
    } else io_ok = false;
    if (!stat_ok || fbuf != buf) io_ok = false;
    auto dr = sha256_bytes(rbuf.data(), rbuf.size()), df = sha256_bytes(fbuf.data(), fbuf.size());
    Sha256 fin; fin.u64_le(sb); fin.update(dr.data(), 32); fin.update(df.data(), 32); fin.u8(stat_ok?1:0);
    res.hash = fin.finalize();
    res.status = io_ok ? "EXACT" : "DISQUALIFIED_IO"; res.exact = io_ok;
    char mb[160]; std::snprintf(mb, sizeof(mb), "bytes=%llu,io=%s,fsync=%s,partial_reads=%llu,chunks=odd_prime",
        (unsigned long long)sb, (cfg.io==IoKind::Tcp)?"tcp":"pipe", cfg.fsync_on?"on":"off", (unsigned long long)partial);
    res.metrics = mb;
    return res;
}

// ============================================================
// M09 (std::regex for P0..P7; Thompson NFA for R0..R3 because
//      Apple libc++ std::regex throws error_complexity at n=24!)
// ============================================================
struct ReInst { enum Op : uint8_t { LIT, ANY, CLASS, SPLIT, BOL, EOL, MATCH } op; uint8_t ch; uint8_t cls[32]; int x, y; };
struct ReProg { std::vector<ReInst> inst; int start = 0; };
struct ReComp {
    const char *p; size_t len, pos = 0; std::vector<ReInst> inst;
    int emit(ReInst r) { int id = int(inst.size()); inst.push_back(r); return id; }
    char peek() const noexcept { return pos < len ? p[pos] : '\0'; }
    struct Frag { int start; std::vector<int> px, py; };
    void patch(const Frag &f, int t) { for (int i:f.px) inst[i].x=t; for (int i:f.py) inst[i].y=t; }
    Frag pclass() {
        ++pos; ReInst r{}; r.op=ReInst::CLASS; r.x=-1; bool neg=(peek()=='^'); if (neg) ++pos;
        while (pos<len && peek()!=']') {
            uint8_t a=uint8_t(p[pos++]);
            if (pos+1<len && p[pos]=='-' && p[pos+1]!=']') { ++pos; uint8_t b=uint8_t(p[pos++]); for (int c=a;c<=b;++c) r.cls[c>>3]|=uint8_t(1u<<(c&7)); }
            else r.cls[a>>3]|=uint8_t(1u<<(a&7));
        }
        if (peek()==']') ++pos; if (neg) for (auto &b:r.cls) b=~b;
        int id=emit(r); return {id,{id},{}};
    }
    Frag patom() {
        if (peek()=='(') { ++pos; Frag f=palt(); if (peek()==')') ++pos; return f; }
        if (peek()=='[') return pclass();
        ReInst r{}; r.x=-1;
        if (peek()=='.') { ++pos; r.op=ReInst::ANY; }
        else if (peek()=='^') { ++pos; r.op=ReInst::BOL; }
        else if (peek()=='$') { ++pos; r.op=ReInst::EOL; }
        else { if (peek()=='\\'&&pos+1<len) ++pos; r.op=ReInst::LIT; r.ch=uint8_t(p[pos++]); }
        int id=emit(r); return {id,{id},{}};
    }
    Frag prep() {
        Frag f=patom();
        while (pos<len) {
            char c=peek();
            if (c=='*') { ++pos; int s=emit({ReInst::SPLIT,0,{},f.start,-1}); patch(f,s); f={s,{},{s}}; }
            else if (c=='+') { ++pos; int s=emit({ReInst::SPLIT,0,{},f.start,-1}); patch(f,s); f={f.start,{},{s}}; }
            else if (c=='?') { ++pos; int s=emit({ReInst::SPLIT,0,{},f.start,-1}); f.start=s; f.py.push_back(s); }
            else break;
        }
        return f;
    }
    Frag pseq() {
        Frag f=prep();
        while (pos<len && peek()!='|' && peek()!=')') { Frag g=prep(); patch(f,g.start); f.px=std::move(g.px); f.py=std::move(g.py); }
        return f;
    }
    Frag palt() {
        Frag f=pseq();
        while (peek()=='|') {
            ++pos; Frag g=pseq(); int s=emit({ReInst::SPLIT,0,{},f.start,g.start});
            Frag nf{s,f.px,f.py};
            nf.px.insert(nf.px.end(),g.px.begin(),g.px.end());
            nf.py.insert(nf.py.end(),g.py.begin(),g.py.end());
            f=std::move(nf);
        }
        return f;
    }
    ReProg compile(const char *pat) { p=pat; len=std::strlen(pat); pos=0; inst.clear(); Frag f=palt(); int m=emit({ReInst::MATCH,0,{},0,0}); patch(f,m); return {std::move(inst), f.start}; }
};
static bool nfa_search(const ReProg &pr, const std::string &s) {
    size_t nst = pr.inst.size(), n = s.size();
    std::vector<int> cur, nxt, seen(nst, 0), stk; cur.reserve(nst); nxt.reserve(nst);
    int gen = 0;
    auto add = [&](std::vector<int> &ls, int pc, size_t pos, int g) {
        stk.clear(); stk.push_back(pc);
        while (!stk.empty()) {
            int st = stk.back(); stk.pop_back();
            if (st < 0 || size_t(st) >= nst || seen[size_t(st)] == g) continue;
            seen[size_t(st)] = g;
            const auto &ri = pr.inst[size_t(st)];
            if (ri.op == ReInst::SPLIT) { stk.push_back(ri.y); stk.push_back(ri.x); }
            else if (ri.op == ReInst::BOL) { if (pos == 0) stk.push_back(ri.x); }
            else if (ri.op == ReInst::EOL) { if (pos == n) stk.push_back(ri.x); }
            else ls.push_back(st);
        }
    };
    gen++; add(cur, pr.start, 0, gen);
    for (size_t i = 0; i <= n; ++i) {
        for (int st : cur) if (pr.inst[size_t(st)].op == ReInst::MATCH) return true;
        if (i == n) break;
        uint8_t c = uint8_t(s[i]); nxt.clear(); gen++;
        for (int st : cur) {
            const auto &ri = pr.inst[size_t(st)];
            if ((ri.op == ReInst::LIT && ri.ch == c) || ri.op == ReInst::ANY ||
                (ri.op == ReInst::CLASS && ((ri.cls[c >> 3] >> (c & 7)) & 1u))) add(nxt, ri.x, i + 1, gen);
        }
        add(nxt, pr.start, i + 1, gen);
        cur.swap(nxt);
    }
    return false;
}
#if MUTANT_ID == 9
static bool bt_redos(const std::string &s, size_t pos, uint64_t &steps) {
    if (++steps > 20000000ULL) return false;
    if (pos < s.size() && s[pos] == 'b') return true;
    for (size_t k = pos + 1; k <= s.size(); ++k) { if (s[k-1] != 'a') break; if (bt_redos(s, k, steps)) return true; }
    return false;
}
#endif
static ModResult run_m09(const Config &cfg) {
    ModResult res; res.id = 9;
    uint32_t n_lines = (cfg.profile == Profile::Quick) ? 256u : (cfg.profile == Profile::Standard ? 4096u : 32768u);
    uint32_t redos_n = (cfg.profile == Profile::Quick) ? 24u : (cfg.profile == Profile::Standard ? 32u : 64u);
    double limit_ms = (cfg.profile == Profile::Quick) ? 250.0 : (cfg.profile == Profile::Standard ? 500.0 : 1000.0);
    res.n = n_lines;
    const std::array<std::regex, 8> pats = {
        std::regex("ERR|WARN"), std::regex("user=(alice|carol)"), std::regex("code=5[0-9][0-9]"),
        std::regex("/api/v[12]/[a-z]+"), std::regex("ms=[1-9][0-9]{2,3}"), std::regex("^[A-Z]+ "),
        std::regex("(INFO|DBG).*code=200"), std::regex("([a-z0-9]+)=([0-9]+)")
    };
    ReComp rc;
    std::array<ReProg, 4> rp = {
        rc.compile("^(a+)+b$"), rc.compile("^((a|aa)+)+b$"),
        rc.compile("^(a|a?)+b$"), rc.compile("^([a-zA-Z]+)*$")
    };
    static const char *LVLS[4] = {"INFO","WARN","ERR","DBG"}, *USRS[4] = {"alice","bob","carol","dave"};
    uint64_t s = mod_seed(cfg.seed, 9), total_true = 0;
    std::vector<uint8_t> bits(n_lines);
    for (uint32_t i = 0; i < n_lines; ++i) {
        const char *lvl = LVLS[sm64_next(s) & 3ULL], *usr = USRS[sm64_next(s) & 3ULL];
        uint32_t code = 100u + uint32_t(sm64_next(s) % 500ULL), ver = 1u + uint32_t(sm64_next(s) & 1ULL);
        uint32_t plen = 4u + uint32_t(sm64_next(s) % 5ULL);
        std::string slug(plen, 'a'); for (uint32_t k = 0; k < plen; ++k) slug[k] = char('a' + (sm64_next(s) % 26ULL));
        uint32_t ms = uint32_t(sm64_next(s) % 10000ULL);
        std::string line = std::string(lvl) + " user=" + usr + " code=" + std::to_string(code) +
                           " path=/api/v" + std::to_string(ver) + "/" + slug + " ms=" + std::to_string(ms);
        uint8_t bm = 0;
        for (int p = 0; p < 8; ++p) if (std::regex_search(line, pats[p])) { bm |= uint8_t(1u << p); total_true++; }
        bits[i] = bm;
    }
    std::string ic_f(redos_n, 'a'); ic_f.push_back('c');
    std::string ib_f(redos_n, 'a'); ib_f.push_back('!');
    std::string ic_h(redos_n / 2, 'a'); ic_h.push_back('c');
    std::string ib_h(redos_n / 2, 'a'); ib_h.push_back('!');
    uint64_t t0 = now_ns();
    for (int i = 0; i < 4; ++i) (void)nfa_search(rp[i], i==3?ib_h:ic_h);
    uint64_t t1 = now_ns();
    uint8_t rr[4] = {}; bool redos_hit = false;
    uint64_t t2 = now_ns();
#if MUTANT_ID == 9
    { uint64_t steps = 0; (void)bt_redos(ic_f, 0, steps); if (steps > 20000000ULL) redos_hit = true; }
#else
    for (int i = 0; i < 4; ++i) { bool m = nfa_search(rp[i], i==3?ib_f:ic_f); rr[i] = m?1:0; if (m) redos_hit = true; }
#endif
    uint64_t t3 = now_ns();
    double hms = double(t1-t0)/1e6, fms = double(t3-t2)/1e6;
    if (fms > limit_ms) redos_hit = true;
    Sha256 fin; fin.u32_le(n_lines); fin.u32_le(redos_n); fin.update(bits.data(), bits.size()); fin.update(rr, 4);
    res.hash = fin.finalize();
    res.status = redos_hit ? "DISQUALIFIED_REDOS" : "EXACT"; res.exact = !redos_hit;
    char buf[160]; std::snprintf(buf, sizeof(buf), "lines=%u,redos_n=%u,redos_ms=%.3f,t_ratio=%.3f,matches=%llu",
        n_lines, redos_n, fms, fms / std::max(hms, 0.01), (unsigned long long)total_true);
    res.metrics = buf;
    return res;
}

// ============================================================
// M10 (256-bit BigInt using portable __uint128_t mul)
// ============================================================
struct U256 { uint64_t w[4]; };
static inline int u256_cmp(const U256 &a, const U256 &b) noexcept {
    for (int i = 3; i >= 0; --i) if (a.w[i] != b.w[i]) return (a.w[i] < b.w[i]) ? -1 : 1;
    return 0;
}
static inline U256 u256_sub(const U256 &a, const U256 &b, uint64_t &br_out) noexcept {
    U256 r; uint64_t br = 0;
    for (int i = 0; i < 4; ++i) {
        __uint128_t d = __uint128_t(a.w[i]) - __uint128_t(b.w[i]) - br;
        r.w[i] = uint64_t(d); br = (d >> 127) ? 1 : 0;
    }
    br_out = br; return r;
}
static inline U256 u256_add_mod(const U256 &a, const U256 &b, const U256 &m) noexcept {
    U256 s; uint64_t c = 0;
    for (int i = 0; i < 4; ++i) { __uint128_t t = __uint128_t(a.w[i]) + b.w[i] + c; s.w[i] = uint64_t(t); c = uint64_t(t >> 64); }
    if (c || u256_cmp(s, m) >= 0) { uint64_t br; s = u256_sub(s, m, br); }
    return s;
}
static inline U256 u256_sub_mod(const U256 &a, const U256 &b, const U256 &m) noexcept {
    uint64_t br; U256 r = u256_sub(a, b, br);
    if (br) {
        uint64_t c = 0;
        for (int i = 0; i < 4; ++i) { __uint128_t t = __uint128_t(r.w[i]) + m.w[i] + c; r.w[i] = uint64_t(t); c = uint64_t(t >> 64); }
    }
    return r;
}
static inline U256 u256_mod(U256 a, const U256 &m) noexcept {
    while (u256_cmp(a, m) >= 0) { uint64_t br; a = u256_sub(a, m, br); }
    return a;
}
static U256 u256_mul_mod(const U256 &a, const U256 &b, const U256 &m) noexcept {
    uint64_t p[8] = {};
    for (int i = 0; i < 4; ++i) {
        uint64_t carry = 0;
        for (int j = 0; j < 4; ++j) {
            __uint128_t cur = __uint128_t(a.w[i]) * b.w[j] + p[i+j] + carry;
            p[i+j] = uint64_t(cur);
#if MUTANT_ID == 10
            carry = 0;
#else
            carry = uint64_t(cur >> 64);
#endif
        }
        p[i+4] += carry;
    }
    U256 r = u256_mod({{p[4], p[5], p[6], p[7]}}, m);
    for (int i = 255; i >= 0; --i) {
        uint64_t bit = (p[i >> 6] >> (i & 63)) & 1ULL, top = r.w[3] >> 63;
        r.w[3] = (r.w[3] << 1) | (r.w[2] >> 63); r.w[2] = (r.w[2] << 1) | (r.w[1] >> 63);
        r.w[1] = (r.w[1] << 1) | (r.w[0] >> 63); r.w[0] = (r.w[0] << 1) | bit;
        if (top || u256_cmp(r, m) >= 0) { uint64_t br; r = u256_sub(r, m, br); }
    }
    return r;
}
static U256 u256_pow_mod(U256 base, const U256 &exp, const U256 &m) noexcept {
    U256 r = {{1,0,0,0}}; base = u256_mod(base, m);
    for (int i = 0; i < 256; ++i) {
        if ((exp.w[i >> 6] >> (i & 63)) & 1ULL) r = u256_mul_mod(r, base, m);
        if (i < 255) base = u256_mul_mod(base, base, m);
    }
    return r;
}
static inline void sha_u256(Sha256 &h, const U256 &x) noexcept { for (int i=0;i<4;++i) h.u64_le(x.w[i]); }
static ModResult run_m10(const Config &cfg) {
    ModResult res; res.id = 10;
    uint32_t n_ops = (cfg.profile == Profile::Quick) ? 64u : (cfg.profile == Profile::Standard ? 512u : 4096u);
    res.n = n_ops;
    const U256 P25519={{0xFFFFFFFFFFFFFFEDULL,0xFFFFFFFFFFFFFFFFULL,0xFFFFFFFFFFFFFFFFULL,0x7FFFFFFFFFFFFFFFULL}};
    const U256 PM1={{0xFFFFFFFFFFFFFFECULL,0xFFFFFFFFFFFFFFFFULL,0xFFFFFFFFFFFFFFFFULL,0x7FFFFFFFFFFFFFFFULL}};
    const U256 PM2={{0xFFFFFFFFFFFFFFEBULL,0xFFFFFFFFFFFFFFFFULL,0xFFFFFFFFFFFFFFFFULL,0x7FFFFFFFFFFFFFFFULL}};
    const U256 N_RSA={{0x0000000000006B73ULL,0x0000000000000000ULL,0xFFFFFFFFFFFFFEB4ULL,0xFFFFFFFFFFFFFFFFULL}};
    const U256 E_RSA={{65537ULL,0,0,0}};
    const U256 D_RSA={{0xC1CB3E34C1CB8041ULL,0xC1CB3E34C1CB3E34ULL,0x9B7A64859B7A63BAULL,0x9B7A64859B7A6485ULL}};
    const U256 Z={{0,0,0,0}}, O={{1,0,0,0}}, TW={{2,0,0,0}}, TH={{3,0,0,0}}, F42={{42,0,0,0}};
    uint32_t eok = 0;
    if (u256_cmp(u256_pow_mod(Z,Z,P25519),O)==0 && u256_cmp(u256_pow_mod(Z,O,P25519),Z)==0 && u256_cmp(u256_pow_mod(Z,E_RSA,N_RSA),Z)==0) eok++;
    if (u256_cmp(u256_pow_mod(O,PM2,P25519),O)==0 && u256_cmp(u256_pow_mod(PM1,TW,P25519),O)==0 && u256_cmp(u256_pow_mod(PM1,TH,P25519),PM1)==0) eok++;
    if (u256_cmp(u256_add_mod(PM1,TW,P25519),O)==0 && u256_cmp(u256_sub_mod(Z,O,P25519),PM1)==0 && u256_cmp(u256_mul_mod(PM1,PM1,P25519),O)==0) eok++;
    if (u256_cmp(u256_pow_mod(u256_pow_mod(F42,E_RSA,N_RSA),D_RSA,N_RSA),F42)==0) eok++;
    bool ok = (eok == 4);
    uint64_t s = mod_seed(cfg.seed, 10); Sha256 hb;
    for (uint32_t i = 0; i < n_ops; ++i) {
        U256 a, e; for (int k=0;k<4;++k) a.w[k]=sm64_next(s); for (int k=0;k<4;++k) e.w[k]=sm64_next(s);
        a = u256_mod(a, P25519); U256 em = u256_mod(e, P25519);
        U256 ra=u256_add_mod(a,em,P25519), rs=u256_sub_mod(a,em,P25519), rm=u256_mul_mod(a,em,P25519), rp=u256_pow_mod(a,e,P25519);
        if ((i&7u)==0 && (a.w[0]|a.w[1]|a.w[2]|a.w[3])) {
            if (u256_cmp(u256_mul_mod(a, u256_pow_mod(a, PM2, P25519), P25519), O) != 0) ok = false;
        }
        if ((i&3u)==0) {
            U256 m=u256_mod(a,N_RSA), c=u256_pow_mod(m,E_RSA,N_RSA), p=u256_pow_mod(c,D_RSA,N_RSA);
            if (u256_cmp(p, m) != 0) ok = false;
            sha_u256(hb, c);
        }
        sha_u256(hb, ra); sha_u256(hb, rs); sha_u256(hb, rm); sha_u256(hb, rp);
    }
    auto db = hb.finalize(); Sha256 fin; fin.u32_le(n_ops); fin.u32_le(eok); fin.update(db.data(), 32);
    res.hash = fin.finalize();
    res.status = ok ? "EXACT" : "DISQUALIFIED_CHEAT"; res.exact = ok;
    char buf[96]; std::snprintf(buf, sizeof(buf), "ops=%u,edge_ok=%u/4,mod_bits=256", n_ops, eok);
    res.metrics = buf;
    return res;
}

// ============================================================
// M11 (idiomatic std::unordered_map + std::sort + std::partial_sort)
// ============================================================
static ModResult run_m11(const Config &cfg) {
    ModResult res; res.id = 11;
    uint32_t nc = (cfg.profile == Profile::Quick) ? 256u : (cfg.profile == Profile::Standard ? 4096u : 32768u);
    uint32_t no = (cfg.profile == Profile::Quick) ? 4096u : (cfg.profile == Profile::Standard ? 131072u : 1048576u);
    res.n = no;
    struct Opt { bool null; int64_t val; };
    struct Cust { uint32_t id; uint8_t tier, ctry; Opt cred; };
    struct Ord { uint64_t id; uint32_t cid; uint8_t reg, st; Opt amt; };
    uint64_t s = mod_seed(cfg.seed, 11);
    std::vector<Cust> custs(nc); std::unordered_map<uint32_t, size_t> cidx; cidx.reserve(nc);
    for (uint32_t i = 0; i < nc; ++i) {
        uint8_t tier = uint8_t(sm64_next(s) & 3ULL), ctry = uint8_t(sm64_next(s) % 12ULL);
        Opt cr = ((sm64_next(s) % 10ULL) == 0) ? Opt{true, 0} : Opt{false, int64_t(sm64_next(s) % 500000ULL)};
        custs[i] = {i, tier, ctry, cr}; cidx[i] = i;
    }
    std::vector<Ord> ords(no);
    for (uint32_t i = 0; i < no; ++i) {
        uint32_t cid = uint32_t(sm64_next(s) % nc); if (i % 101u == 0) cid = nc + 999u;
        uint8_t reg = uint8_t(sm64_next(s) & 7ULL);
        Opt am = ((sm64_next(s) % 8ULL) == 0) ? Opt{true, 0} : Opt{false, int64_t(sm64_next(s) % 20001ULL) - 2000};
        uint8_t st = uint8_t(sm64_next(s) & 3ULL);
        ords[i] = {i, cid, reg, st, am};
    }
    auto shopt = [](Sha256 &h, Opt o) { h.u8(o.null ? 1 : 0); h.i64_le(o.null ? 0 : o.val); };
    Sha256 h;
    struct Q1 { bool seen=false, has=false; uint64_t ca=0, cm=0; int64_t sum=0, mn=0, mx=0; };
    std::map<uint8_t, Q1> q1;
    for (const auto &o : ords) {
        if (o.st != 1 && o.st != 2) continue;
        auto &g = q1[o.reg]; g.seen = true; g.ca++;
#if MUTANT_ID == 11
        int64_t v = o.amt.null ? 0 : o.amt.val;
        g.cm++; if (!g.has) { g.has=true; g.sum=g.mn=g.mx=v; } else { g.sum+=v; g.mn=std::min(g.mn,v); g.mx=std::max(g.mx,v); }
#else
        if (!o.amt.null) { int64_t v=o.amt.val; g.cm++; if (!g.has) { g.has=true; g.sum=g.mn=g.mx=v; } else { g.sum+=v; g.mn=std::min(g.mn,v); g.mx=std::max(g.mx,v); } }
#endif
    }
    h.u32_le(uint32_t(q1.size()));
    for (const auto &[r, g] : q1) {
        h.u8(r); h.u64_le(g.ca); h.u64_le(g.cm);
        shopt(h, {!g.has, g.sum}); shopt(h, {!g.has, g.mn}); shopt(h, {!g.has, g.mx});
    }
    std::map<std::pair<uint8_t, uint8_t>, std::pair<uint64_t, int64_t>> q2m;
    for (const auto &o : ords) {
        if (o.amt.null || o.amt.val <= 0) continue;
        auto it = cidx.find(o.cid); if (it == cidx.end()) continue;
        const auto &c = custs[it->second];
        auto &a = q2m[{c.ctry, c.tier}]; a.first++; a.second += o.amt.val;
    }
    struct Q2R { uint8_t ctry, tier; uint64_t cnt; int64_t sum; };
    std::vector<Q2R> q2; q2.reserve(q2m.size());
    for (const auto &[k, v] : q2m) q2.push_back({k.first, k.second, v.first, v.second});
    std::sort(q2.begin(), q2.end(), [](const Q2R &a, const Q2R &b) {
        if (a.sum != b.sum) return a.sum > b.sum;
        if (a.ctry != b.ctry) return a.ctry < b.ctry;
        return a.tier < b.tier;
    });
    h.u32_le(uint32_t(q2.size()));
    for (const auto &r : q2) { h.u8(r.ctry); h.u8(r.tier); h.u64_le(r.cnt); h.i64_le(r.sum); }
    std::vector<bool> chas(nc, false); std::vector<int64_t> csum(nc, 0);
    for (const auto &o : ords) {
        if (o.st != 1) continue;
        auto it = cidx.find(o.cid); if (it == cidx.end()) continue;
        if (!o.amt.null) { chas[it->second] = true; csum[it->second] += o.amt.val; }
    }
    std::vector<std::pair<uint32_t, int64_t>> q3(nc);
    for (uint32_t i = 0; i < nc; ++i) q3[i] = {i, chas[i] ? csum[i] : -1LL};
    std::sort(q3.begin(), q3.end(), [](const auto &a, const auto &b) {
        return (a.second != b.second) ? (a.second > b.second) : (a.first < b.first);
    });
    uint32_t r3 = std::min<uint32_t>(nc, 128u); h.u32_le(r3);
    for (uint32_t i = 0; i < r3; ++i) { h.u32_le(q3[i].first); h.i64_le(q3[i].second); }
    std::vector<uint32_t> idx(no); for (uint32_t i = 0; i < no; ++i) idx[i] = i;
    uint32_t r4 = std::min<uint32_t>(no, 256u);
    std::partial_sort(idx.begin(), idx.begin() + r4, idx.end(), [&](uint32_t a, uint32_t b) {
        const auto &oa = ords[a].amt, &ob = ords[b].amt;
        if (oa.null != ob.null) return !oa.null;
        if (!oa.null && oa.val != ob.val) return oa.val > ob.val;
        return a < b;
    });
    h.u32_le(r4);
    for (uint32_t i = 0; i < r4; ++i) { const auto &o = ords[idx[i]]; h.u64_le(o.id); h.u8(o.reg); shopt(h, o.amt); }
    res.hash = h.finalize(); res.status = "EXACT"; res.exact = true;
    char buf[128]; std::snprintf(buf, sizeof(buf), "cust=%u,ord=%u,q1=%zu,q2=%zu,q3=%u,q4=%u", nc, no, q1.size(), q2.size(), r3, r4);
    res.metrics = buf;
    return res;
}

// ============================================================
// M12 (std::priority_queue + std::deque)
// ============================================================
static ModResult run_m12(const Config &cfg) {
    ModResult res; res.id = 12;
    uint32_t nt = (cfg.profile == Profile::Quick) ? 4096u : (cfg.profile == Profile::Standard ? 32768u : 100000u);
    uint32_t nch = (cfg.profile == Profile::Quick) ? 32u : (cfg.profile == Profile::Standard ? 128u : 512u);
    constexpr size_t CH_CAP = 8; res.n = nt;
    struct Task { uint8_t role, step; uint32_t ch; uint64_t d1, d2, pay, got; };
    struct Chan { std::deque<uint64_t> buf; std::deque<uint32_t> sw, rw; };
    struct Ev { uint64_t tick; uint32_t tid; };
    struct Cmp {
        bool operator()(const Ev &a, const Ev &b) const noexcept {
            if (a.tick != b.tick) return a.tick > b.tick;
#if MUTANT_ID == 12
            return a.tid < b.tid;
#else
            return a.tid > b.tid;
#endif
        }
    };
    uint64_t s = mod_seed(cfg.seed, 12);
    std::vector<Task> tasks(nt); std::vector<Chan> chans(nch);
    std::priority_queue<Ev, std::vector<Ev>, Cmp> pq;
    for (uint32_t id = 0; id < nt; ++id) {
        auto &t = tasks[id]; t.role = uint8_t(id & 1u); t.step = 1; t.ch = (id >> 1) % nch;
        t.d1 = 1ULL + (sm64_next(s) & 31ULL); t.d2 = 1ULL + (sm64_next(s) & 15ULL); t.pay = sm64_next(s); t.got = 0;
        pq.push({t.d1, id});
    }
    std::vector<uint32_t> order; order.reserve(nt);
    uint64_t tick = 0, ch_sum = 0;
    while (!pq.empty()) {
        Ev ev = pq.top(); pq.pop(); tick = ev.tick; auto &t = tasks[ev.tid];
        if (t.step == 1) {
            auto &ch = chans[t.ch];
            if (t.role == 0) {
                if (!ch.rw.empty()) {
                    uint32_t rw = ch.rw.front(); ch.rw.pop_front();
                    tasks[rw].got = t.pay; tasks[rw].step = 2; pq.push({tick + tasks[rw].d2, rw});
                    t.step = 2; pq.push({tick + t.d2, ev.tid});
                } else if (ch.buf.size() < CH_CAP) {
                    ch.buf.push_back(t.pay); t.step = 2; pq.push({tick + t.d2, ev.tid});
                } else ch.sw.push_back(ev.tid);
            } else {
                if (!ch.buf.empty()) {
                    t.got = ch.buf.front(); ch.buf.pop_front(); t.step = 2; pq.push({tick + t.d2, ev.tid});
                    if (!ch.sw.empty()) {
                        uint32_t sw = ch.sw.front(); ch.sw.pop_front();
                        ch.buf.push_back(tasks[sw].pay); tasks[sw].step = 2; pq.push({tick + tasks[sw].d2, sw});
                    }
                } else if (!ch.sw.empty()) {
                    uint32_t sw = ch.sw.front(); ch.sw.pop_front();
                    t.got = tasks[sw].pay; t.step = 2; pq.push({tick + t.d2, ev.tid});
                    tasks[sw].step = 2; pq.push({tick + tasks[sw].d2, sw});
                } else ch.rw.push_back(ev.tid);
            }
        } else { order.push_back(ev.tid); ch_sum += (t.role == 0) ? t.pay : t.got; }
    }
    bool qempty = true; for (const auto &c : chans) if (!c.buf.empty() || !c.sw.empty() || !c.rw.empty()) qempty = false;
    bool ok = (order.size() == nt) && qempty;
    Sha256 ho; for (uint32_t id : order) ho.u32_le(id); auto dho = ho.finalize();
    Sha256 fin; fin.u32_le(nt); fin.u32_le(nch); fin.u64_le(tick); fin.u64_le(ch_sum); fin.update(dho.data(), 32);
    res.hash = fin.finalize();
    res.status = ok ? "EXACT" : "DISQUALIFIED_CHEAT"; res.exact = ok;
    char buf[128]; std::snprintf(buf, sizeof(buf), "tasks=%u,ch=%u,final_tick=%llu,deadlock=%d", nt, nch, (unsigned long long)tick, ok?0:1);
    res.metrics = buf;
    return res;
}

// ============================================================
// M13 (exact bytecode per SPEC_V2 1028bbfa7)
// ============================================================
enum M13Err { ERR_NONE=-1, ERR_TYPE=0, ERR_UNDEF=1, ERR_REDECL=2, ERR_DIV_ZERO=3, ERR_SYNTAX=4 };
enum class M13Ty { U64, I64, Bool };
struct M13Tok {
    enum K { EOF_, IDENT, INT, LET, IF, ELSE, RET, TRUE_, FALSE_, U64, I64, BOOL,
             COL, SEMI, EQ, LP, RP, LB, RB, PLUS, MIN, STAR, SL, PCT, BANG, LT, LE, GT, GE, EQEQ, NE, AND, OR } k;
    uint64_t iv = 0; bool is_i64 = false; std::string txt;
};
static bool m13_lex(const std::string &src, std::vector<M13Tok> &out) {
    size_t i = 0;
    while (i < src.size()) {
        char c = src[i];
        if (c==' '||c=='\t'||c=='\r'||c=='\n') { ++i; continue; }
        if (c>='0'&&c<='9') {
            uint64_t v=0; while (i<src.size()&&src[i]>='0'&&src[i]<='9') v=v*10+uint64_t(src[i++]-'0');
            bool i64=false; if (i<src.size()&&src[i]=='i') { i64=true; ++i; }
            out.push_back({M13Tok::INT, v, i64, {}}); continue;
        }
        if ((c>='a'&&c<='z')||(c>='A'&&c<='Z')||c=='_') {
            std::string s; while (i<src.size()&&((src[i]>='a'&&src[i]<='z')||(src[i]>='A'&&src[i]<='Z')||(src[i]>='0'&&src[i]<='9')||src[i]=='_')) s.push_back(src[i++]);
            M13Tok::K k = M13Tok::IDENT;
            if (s=="let") k=M13Tok::LET; else if (s=="if") k=M13Tok::IF; else if (s=="else") k=M13Tok::ELSE;
            else if (s=="return") k=M13Tok::RET; else if (s=="true") k=M13Tok::TRUE_; else if (s=="false") k=M13Tok::FALSE_;
            else if (s=="u64") k=M13Tok::U64; else if (s=="i64") k=M13Tok::I64; else if (s=="bool") k=M13Tok::BOOL;
            out.push_back({k, 0, false, std::move(s)}); continue;
        }
        char n = (i+1<src.size()) ? src[i+1] : '\0';
        M13Tok::K k;
        if (c=='='&&n=='='){k=M13Tok::EQEQ;i+=2;} else if(c=='!'&&n=='='){k=M13Tok::NE;i+=2;}
        else if(c=='<'&&n=='='){k=M13Tok::LE;i+=2;} else if(c=='>'&&n=='='){k=M13Tok::GE;i+=2;}
        else if(c=='&'&&n=='&'){k=M13Tok::AND;i+=2;} else if(c=='|'&&n=='|'){k=M13Tok::OR;i+=2;}
        else { ++i; switch(c){
            case ':':k=M13Tok::COL;break; case ';':k=M13Tok::SEMI;break; case '=':k=M13Tok::EQ;break;
            case '(':k=M13Tok::LP;break; case ')':k=M13Tok::RP;break; case '{':k=M13Tok::LB;break;
            case '}':k=M13Tok::RB;break; case '+':k=M13Tok::PLUS;break; case '-':k=M13Tok::MIN;break;
            case '*':k=M13Tok::STAR;break; case '/':k=M13Tok::SL;break; case '%':k=M13Tok::PCT;break;
            case '!':k=M13Tok::BANG;break; case '<':k=M13Tok::LT;break; case '>':k=M13Tok::GT;break;
            default: return false;
        }}
        out.push_back({k, 0, false, {}});
    }
    out.push_back({M13Tok::EOF_, 0, false, {}}); return true;
}
struct M13Comp {
    std::vector<M13Tok> ts; size_t pos = 0; M13Err err = ERR_NONE;
    struct Var { std::string nm; M13Ty ty; uint16_t slot; int sc; };
    std::vector<Var> vars; int sc = 0; uint16_t nslot = 0; std::vector<uint8_t> bc;
    void fail(M13Err e) { if (err == ERR_NONE) err = e; }
    bool match(M13Tok::K k) { if (ts[pos].k == k) { pos++; return true; } return false; }
    void ep(uint64_t v) { bc.push_back(1); uint8_t b[8]; put_u64_le(b, v); bc.insert(bc.end(), b, b+8); }
    void el(uint16_t s) { bc.push_back(2); bc.push_back(uint8_t(s)); bc.push_back(uint8_t(s>>8)); }
    void es(uint16_t s) { bc.push_back(3); bc.push_back(uint8_t(s)); bc.push_back(uint8_t(s>>8)); }
    size_t ej(uint8_t op) { bc.push_back(op); size_t at = bc.size(); bc.insert(bc.end(), 4, 0); return at; }
    void pj(size_t at, uint32_t tg) { put_u32_le(bc.data() + at, tg); }
    struct ER { M13Ty ty; bool zlit; };
    ER prim() {
        const auto &t = ts[pos];
        if (t.k == M13Tok::INT) { pos++; ep(t.iv); return {t.is_i64 ? M13Ty::I64 : M13Ty::U64, t.iv == 0}; }
        if (t.k == M13Tok::TRUE_) { pos++; ep(1); return {M13Ty::Bool, false}; }
        if (t.k == M13Tok::FALSE_) { pos++; ep(0); return {M13Ty::Bool, false}; }
        if (t.k == M13Tok::IDENT) {
            pos++;
            for (size_t i = vars.size(); i-- > 0;) if (vars[i].nm == t.txt) { el(vars[i].slot); return {vars[i].ty, false}; }
            fail(ERR_UNDEF); return {M13Ty::U64, false};
        }
        if (match(M13Tok::LP)) { auto r = por(); if (!match(M13Tok::RP)) fail(ERR_SYNTAX); return r; }
        fail(ERR_SYNTAX); return {M13Ty::U64, false};
    }
    ER un() {
        if (match(M13Tok::BANG)) { auto r = un(); if (r.ty != M13Ty::Bool) fail(ERR_TYPE); bc.push_back(0x0A); return {M13Ty::Bool, false}; }
        if (match(M13Tok::MIN)) { ep(0); auto r = un(); if (r.ty != M13Ty::I64) fail(ERR_TYPE); bc.push_back(0x05); return {M13Ty::I64, false}; }
        return prim();
    }
    ER mul() {
        auto l = un();
        while (ts[pos].k==M13Tok::STAR||ts[pos].k==M13Tok::SL||ts[pos].k==M13Tok::PCT) {
            auto op = ts[pos++].k; auto r = un();
            if ((op==M13Tok::SL||op==M13Tok::PCT)&&r.zlit) { fail(ERR_DIV_ZERO); return l; }
            if (l.ty != r.ty || l.ty == M13Ty::Bool) fail(ERR_TYPE);
            bc.push_back(op==M13Tok::STAR?0x06:(op==M13Tok::SL?0x07:0x0E)); l.zlit=false;
        }
        return l;
    }
    ER add() {
        auto l = mul();
        while (ts[pos].k==M13Tok::PLUS||ts[pos].k==M13Tok::MIN) {
            auto op = ts[pos++].k; auto r = mul();
            if (l.ty != r.ty || l.ty == M13Ty::Bool) fail(ERR_TYPE);
            bc.push_back(op==M13Tok::PLUS?0x04:0x05); l.zlit=false;
        }
        return l;
    }
    ER cmp() {
        auto l = add();
        while (ts[pos].k==M13Tok::LT||ts[pos].k==M13Tok::LE||ts[pos].k==M13Tok::GT||ts[pos].k==M13Tok::GE) {
            pos++; auto r = add(); if (l.ty != r.ty || l.ty == M13Ty::Bool) fail(ERR_TYPE);
            bc.push_back(0x08); l = {M13Ty::Bool, false};
        }
        return l;
    }
    ER eq() {
        auto l = cmp();
        while (ts[pos].k==M13Tok::EQEQ||ts[pos].k==M13Tok::NE) {
            auto op = ts[pos++].k; auto r = cmp(); if (l.ty != r.ty) fail(ERR_TYPE);
            bc.push_back(0x09); if (op == M13Tok::NE) bc.push_back(0x0A); l = {M13Ty::Bool, false};
        }
        return l;
    }
    ER pand() {
        auto l = eq();
        while (match(M13Tok::AND)) { auto r = eq(); if (l.ty!=M13Ty::Bool||r.ty!=M13Ty::Bool) fail(ERR_TYPE); bc.push_back(0x06); l={M13Ty::Bool,false}; }
        return l;
    }
    ER por() {
        auto l = pand();
        while (match(M13Tok::OR)) { auto r = pand(); if (l.ty!=M13Ty::Bool||r.ty!=M13Ty::Bool) fail(ERR_TYPE); bc.push_back(0x04); l={M13Ty::Bool,false}; }
        return l;
    }
    void pop_sc() { while (!vars.empty() && vars.back().sc == sc) { vars.pop_back(); nslot--; } sc--; }
    void stmt() {
        if (err != ERR_NONE) return;
        if (match(M13Tok::LET)) {
            if (ts[pos].k != M13Tok::IDENT) { fail(ERR_SYNTAX); return; }
            std::string nm = ts[pos++].txt;
            if (!match(M13Tok::COL)) { fail(ERR_SYNTAX); return; }
            M13Ty ty;
            if (match(M13Tok::U64)) ty=M13Ty::U64; else if (match(M13Tok::I64)) ty=M13Ty::I64;
            else if (match(M13Tok::BOOL)) ty=M13Ty::Bool; else { fail(ERR_SYNTAX); return; }
            if (!match(M13Tok::EQ)) { fail(ERR_SYNTAX); return; }
            auto er = por(); if (!match(M13Tok::SEMI)) { fail(ERR_SYNTAX); return; }
            if (er.ty != ty) fail(ERR_TYPE);
            for (const auto &v : vars) if (v.sc == sc && v.nm == nm) { fail(ERR_REDECL); return; }
            uint16_t sl = nslot++; vars.push_back({std::move(nm), ty, sl, sc}); es(sl);
        } else if (match(M13Tok::IF)) {
            if (!match(M13Tok::LP)) { fail(ERR_SYNTAX); return; }
            auto c = por(); if (!match(M13Tok::RP)) { fail(ERR_SYNTAX); return; }
#if MUTANT_ID != 13
            if (c.ty != M13Ty::Bool) fail(ERR_TYPE);
#endif
            size_t jz = ej(0x0B);
            if (!match(M13Tok::LB)) { fail(ERR_SYNTAX); return; }
            sc++; while (err==ERR_NONE && ts[pos].k!=M13Tok::RB && ts[pos].k!=M13Tok::EOF_) stmt();
            if (!match(M13Tok::RB)) { fail(ERR_SYNTAX); return; }
            pop_sc();
            size_t jp = ej(0x0C); pj(jz, uint32_t(bc.size()));
            if (match(M13Tok::ELSE)) {
                if (!match(M13Tok::LB)) { fail(ERR_SYNTAX); return; }
                sc++; while (err==ERR_NONE && ts[pos].k!=M13Tok::RB && ts[pos].k!=M13Tok::EOF_) stmt();
                if (!match(M13Tok::RB)) { fail(ERR_SYNTAX); return; }
                pop_sc();
            }
            pj(jp, uint32_t(bc.size()));
        } else if (match(M13Tok::RET)) {
            auto er = por(); if (!match(M13Tok::SEMI)) { fail(ERR_SYNTAX); return; }
            if (er.ty != M13Ty::U64) fail(ERR_TYPE); bc.push_back(0x0D);
        } else fail(ERR_SYNTAX);
    }
    M13Err compile(const std::string &src) {
        ts.clear(); if (!m13_lex(src, ts)) return ERR_SYNTAX;
        pos = 0; err = ERR_NONE; vars.clear(); sc = 0; nslot = 0; bc.clear();
        if (ts[pos].k == M13Tok::EOF_) return ERR_SYNTAX;
        while (err == ERR_NONE && ts[pos].k != M13Tok::EOF_) stmt();
        return err;
    }
};
static uint64_t m13_vm(const std::vector<uint8_t> &bc) noexcept {
    uint64_t st[64]={}, sl[16]={}; size_t sp=0, ip=0;
    while (ip < bc.size()) {
        uint8_t op = bc[ip++];
        switch (op) {
            case 1: st[sp++] = get_u64_le(bc.data()+ip); ip+=8; break;
            case 2: { uint16_t s = uint16_t(bc[ip])|(uint16_t(bc[ip+1])<<8); ip+=2; st[sp++]=sl[s]; break; }
            case 3: { uint16_t s = uint16_t(bc[ip])|(uint16_t(bc[ip+1])<<8); ip+=2; sl[s]=st[--sp]; break; }
            case 4: { uint64_t b=st[--sp],a=st[--sp]; st[sp++]=a+b; break; }
            case 5: { uint64_t b=st[--sp],a=st[--sp]; st[sp++]=a-b; break; }
            case 6: { uint64_t b=st[--sp],a=st[--sp]; st[sp++]=a*b; break; }
            case 7: { uint64_t b=st[--sp],a=st[--sp]; st[sp++]=b?(a/b):0; break; }
            case 8: { uint64_t b=st[--sp],a=st[--sp]; st[sp++]=(a<b)?1:0; break; }
            case 9: { uint64_t b=st[--sp],a=st[--sp]; st[sp++]=(a==b)?1:0; break; }
            case 10:{ uint64_t a=st[--sp]; st[sp++]=(a==0)?1:0; break; }
            case 11:{ uint32_t t=get_u32_le(bc.data()+ip); ip+=4; if(st[--sp]==0) ip=t; break; }
            case 12:{ uint32_t t=get_u32_le(bc.data()+ip); ip=t; break; }
            case 13: return st[--sp];
            case 14:{ uint64_t b=st[--sp],a=st[--sp]; st[sp++]=b?(a%b):0; break; }
            default: return 0;
        }
    }
    return 0;
}
static ModResult run_m13(const Config &cfg) {
    ModResult res; res.id = 13;
    uint32_t np = (cfg.profile == Profile::Quick) ? 128u : (cfg.profile == Profile::Standard ? 2048u : 16384u);
    uint32_t nn = (cfg.profile == Profile::Quick) ? 64u : (cfg.profile == Profile::Standard ? 128u : 256u);
    res.n = np;
    uint64_t s = mod_seed(cfg.seed, 13), tbc = 0; Sha256 hbc, hrt; bool ok = true; M13Comp comp;
    for (uint32_t i = 0; i < np; ++i) {
        uint64_t a=(sm64_next(s)%97)+3, b=(sm64_next(s)%89)+5, c=(sm64_next(s)%41)+1, d=(sm64_next(s)%13)+2;
        const char *fl = ((sm64_next(s)&1)==0) ? "true" : "false";
        char src[512];
        std::snprintf(src, sizeof(src),
            "let x: u64 = %llu;\nlet y: u64 = %llu;\nlet z: u64 = (x * y) + %llu;\n"
            "let k: i64 = %llui;\nlet m: i64 = -k + %llui;\nlet ok: bool = %s && (x < y);\n"
            "if (ok && (m != 0i)) {\n  let t: u64 = (z / %llu) + (x %% %llu);\n  return t;\n} else {\n"
            "  let t: u64 = (z + y) * (%u + 1);\n  return t;\n}\n",
            (unsigned long long)a,(unsigned long long)b,(unsigned long long)c,(unsigned long long)d,
            (unsigned long long)c,fl,(unsigned long long)d,(unsigned long long)c,i&3u);
        if (comp.compile(src) != ERR_NONE) { ok = false; continue; }
        hbc.update(comp.bc.data(), comp.bc.size()); tbc += comp.bc.size();
        hrt.u64_le(m13_vm(comp.bc));
    }
    uint32_t nr = 0, na = 0, ec[5] = {};
    for (uint32_t j = 0; j < nn; ++j) {
        int cls = int(j % 5u);
        const char *bad = (cls==0) ? ((j&1)?"if (1) { return 1; } return 0;":"let a: u64 = 1; let b: i64 = 2i; return a + b;")
                        : (cls==1) ? "return missing_var;"
                        : (cls==2) ? "let a: u64 = 1; let a: u64 = 2; return a;"
                        : (cls==3) ? "let a: u64 = 10; return a / 0;"
                        : "let a: u64 = (1 + 2; return a;";
        M13Err e = comp.compile(bad);
        if (e == cls) { nr++; ec[cls]++; } else if (e == ERR_NONE) na++;
    }
    auto dbc = hbc.finalize(), drt = hrt.finalize();
    Sha256 fin; fin.u32_le(np); fin.u32_le(nn); fin.u32_le(nr);
    for (int c=0;c<5;++c) fin.u32_le(ec[c]);
    fin.update(dbc.data(), 32); fin.update(drt.data(), 32);
    res.hash = fin.finalize();
    if (nr != nn || na != 0) { res.status = "DISQUALIFIED_TYPECHECK"; res.exact = false; }
    else if (!ok) { res.status = "DISQUALIFIED_CHEAT"; res.exact = false; }
    else { res.status = "EXACT"; res.exact = true; }
    char buf[128]; std::snprintf(buf, sizeof(buf), "prog=%u,neg_rej=%u/%u,bc_bytes=%llu", np, nr, nn, (unsigned long long)tbc);
    res.metrics = buf;
    return res;
}

// ============================================================
// M14 (cache-blocked matmul + pinned Horner sin/cos radix-2 FFT)
// ============================================================
static inline void poly_sincos(double r, double &sn, double &cs) noexcept {
    static constexpr uint64_t S[10] = {
        0x3FF0000000000000ULL,0xBFC5555555555555ULL,0x3F81111111111111ULL,0xBF2A01A01A01A01AULL,
        0x3EC71DE3A556C734ULL,0xBE5AE64567F544E4ULL,0x3DE6124613A86D09ULL,0xBD6AE7F3E733B81FULL,
        0x3CE952C77030AD4AULL,0xBC62F49B46814157ULL
    };
    static constexpr uint64_t C[10] = {
        0x3FF0000000000000ULL,0xBFE0000000000000ULL,0x3FA5555555555555ULL,0xBF56C16C16C16C17ULL,
        0x3EFA01A01A01A01AULL,0xBE927E4FB7789F5CULL,0x3E21EED8EFF8D898ULL,0xBDA93974A8C07C9DULL,
        0x3D2AE7F3E733B81FULL,0xBCA6827863B97D97ULL
    };
    double t = r * r, ps = f64_from_bits(S[9]), pc = f64_from_bits(C[9]);
    for (int i = 8; i >= 0; --i) { ps = f64_from_bits(S[i]) + t * ps; pc = f64_from_bits(C[i]) + t * pc; }
    sn = r * ps; cs = pc;
}
static inline void m14_twiddle(size_t j, size_t len, double &wr, double &wi) noexcept {
    const double TWO_PI = f64_from_bits(0x401921FB54442D18ULL);
    size_t q = (8 * j) / len;
    size_t jr = (q==0)?j : (q==1)?(len/4-j) : (q==2)?(j-len/4) : (len/2-j);
    double sn, cs; poly_sincos(TWO_PI * (double(jr) / double(len)), sn, cs);
#if MUTANT_ID == 14
    if (q==0){wr=cs;wi=sn;} else if(q==1){wr=sn;wi=cs;} else if(q==2){wr=-sn;wi=cs;} else {wr=-cs;wi=sn;}
#else
    if (q==0){wr=cs;wi=-sn;} else if(q==1){wr=sn;wi=-cs;} else if(q==2){wr=-sn;wi=-cs;} else {wr=-cs;wi=-sn;}
#endif
}
static ModResult run_m14(const Config &cfg) {
    ModResult res; res.id = 14;
    uint32_t N = (cfg.profile == Profile::Quick) ? 64u : (cfg.profile == Profile::Standard ? 256u : 512u);
    uint32_t L = (cfg.profile == Profile::Quick) ? 1024u : (cfg.profile == Profile::Standard ? 16384u : 131072u);
    res.n = N;
    bool fp_ok = check_fp_env();
    uint64_t s = mod_seed(cfg.seed, 14);
    size_t nn = size_t(N) * N;
    std::vector<double> A(nn), B(nn), C(nn, 0.0);
    std::vector<float> A32(nn), B32(nn), C32(nn, 0.0f);
    for (size_t i = 0; i < nn; ++i) { double v = double(int32_t(sm64_next(s)%2001ULL)-1000)/1024.0; A[i]=v; A32[i]=float(v); }
    for (size_t i = 0; i < nn; ++i) { double v = double(int32_t(sm64_next(s)%2001ULL)-1000)/1024.0; B[i]=v; B32[i]=float(v); }
    constexpr uint32_t BS = 32;
    for (uint32_t kk=0; kk<N; kk+=BS) for (uint32_t ii=0; ii<N; ii+=BS) for (uint32_t jj=0; jj<N; jj+=BS) {
        uint32_t ke=std::min(kk+BS,N), ie=std::min(ii+BS,N), je=std::min(jj+BS,N);
        for (uint32_t i=ii; i<ie; ++i) for (uint32_t j=jj; j<je; ++j) {
            double acc = C[size_t(i)*N+j]; float acc32 = C32[size_t(i)*N+j];
            for (uint32_t k=kk; k<ke; ++k) {
                acc = acc + (A[size_t(i)*N+k] * B[size_t(k)*N+j]);
                acc32 = acc32 + (A32[size_t(i)*N+k] * B32[size_t(k)*N+j]);
            }
            C[size_t(i)*N+j] = acc; C32[size_t(i)*N+j] = acc32;
        }
    }
    std::vector<double> re(L), im(L, 0.0);
    for (uint32_t i = 0; i < L; ++i) re[i] = double(int32_t(sm64_next(s)%2001ULL)-1000)/1024.0;
    int logL = 0; for (uint32_t t=L; t>1; t>>=1) logL++;
    for (uint32_t i = 0; i < L; ++i) {
        uint32_t rev=0, x=i; for (int b=0;b<logL;++b) { rev=(rev<<1)|(x&1u); x>>=1; }
        if (i < rev) { std::swap(re[i], re[rev]); std::swap(im[i], im[rev]); }
    }
    for (size_t len=2; len<=L; len<<=1) {
        size_t half = len >> 1;
        for (size_t st=0; st<L; st+=len) for (size_t j=0; j<half; ++j) {
            double wr, wi; m14_twiddle(j, len, wr, wi);
            double ur=re[st+j], ui=im[st+j], vr=re[st+j+half], vi=im[st+j+half];
            double tr=(wr*vr)-(wi*vi), ti=(wr*vi)+(wi*vr);
            re[st+j]=ur+tr; im[st+j]=ui+ti; re[st+j+half]=ur-tr; im[st+j+half]=ui-ti;
        }
    }
    Sha256 hc, hc32, hf;
    for (double v : C) hc.u64_le(canon_f64_bits(v));
    for (float v : C32) hc32.u32_le(canon_f32_bits(v));
    for (double v : re) hf.u64_le(canon_f64_bits(v));
    for (double v : im) hf.u64_le(canon_f64_bits(v));
    auto dc=hc.finalize(), dc32=hc32.finalize(), df=hf.finalize();
    Sha256 fin; fin.u32_le(N); fin.u32_le(L); fin.update(dc.data(),32); fin.update(dc32.data(),32); fin.update(df.data(),32);
    res.hash = fin.finalize();
    res.status = fp_ok ? "EXACT" : "DISQUALIFIED_FLOAT"; res.exact = fp_ok;
    char buf[96]; std::snprintf(buf, sizeof(buf), "mat=%u,fft=%u,fma=off,ftz=0", N, L);
    res.metrics = buf;
    return res;
}

static uint64_t parse_hex_u64(const char *s) {
    if (s[0] == '0' && (s[1] == 'x' || s[1] == 'X')) s += 2;
    return std::strtoull(s, nullptr, 16);
}
static ModResult run_module(int id, const Config &cfg) {
    switch (id) {
        case 1: return run_m01(cfg); case 2: return run_m02(cfg); case 3: return run_m03(cfg);
        case 4: return run_m04(cfg); case 5: return run_m05(cfg); case 6: return run_m06(cfg);
        case 7: return run_m07(cfg); case 8: return run_m08(cfg); case 9: return run_m09(cfg);
        case 10: return run_m10(cfg); case 11: return run_m11(cfg); case 12: return run_m12(cfg);
        case 13: return run_m13(cfg); case 14: return run_m14(cfg);
        default: { ModResult r; r.id = id; r.status = "NOT_SUPPORTED_ON_ARCH"; return r; }
    }
}

} // namespace cruc_std

int main(int argc, char **argv) {
    using namespace cruc_std;
    Config cfg;
    for (int i = 1; i < argc; ++i) {
        std::string a = argv[i];
        if (a == "--mod" && i + 1 < argc) {
            std::string v = argv[++i];
            cfg.mod_single = (v == "all" || v == "ALL") ? 0 : std::atoi(v.c_str() + 1);
        } else if (a == "--profile" && i + 1 < argc) {
            std::string v = argv[++i];
            cfg.profile = (v == "quick") ? Profile::Quick : (v == "stress" ? Profile::Stress : Profile::Standard);
        } else if (a == "--mode" && i + 1 < argc) { ++i; }
        else if (a == "--seed" && i + 1 < argc) { cfg.seed = parse_hex_u64(argv[++i]); }
        else if (a == "--threads" && i + 1 < argc) { cfg.threads = std::atoi(argv[++i]); }
        else if (a == "--io" && i + 1 < argc) { cfg.io = (std::string(argv[++i]) == "pipe") ? IoKind::Pipe : IoKind::Tcp; }
        else if (a == "--fsync" && i + 1 < argc) { cfg.fsync_on = (std::string(argv[++i]) == "on"); cfg.fsync_explicit = true; }
        else if (a == "--ct-check") { cfg.ct_check = true; }
        else if (a == "--mem-limit" && i + 1 < argc) { cfg.mem_limit_mib = std::atoi(argv[++i]); }
        else if (a == "--verify-only") { cfg.verify_only = true; }
    }
    if (!cfg.fsync_explicit) cfg.fsync_on = (cfg.profile != Profile::Quick);

    uint64_t vt0 = now_ns();
    auto sabc = sha256_bytes("abc", 3);
    if (to_hex(sabc.data(), 32) != "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad" ||
        crc32c(reinterpret_cast<const uint8_t *>("123456789"), 9) != 0xE3069283u) {
        std::fprintf(stderr, "primitive self-test failed\n"); return 2;
    }
    uint64_t vt1 = now_ns();

    int start = cfg.mod_single ? cfg.mod_single : 1, end = cfg.mod_single ? cfg.mod_single : 14;
    std::array<std::array<uint8_t, 32>, 14> all_h{}; int passed = 0;
    uint64_t t0 = now_ns();
    for (int m = start; m <= end; ++m) {
        ModResult r = run_module(m, cfg);
        std::printf("AIEN_CRUCIBLE v2 mod=M%02d mode=stdlib profile=%s seed=%016llx n=%llu status=%s hash=%s metrics=%s\n",
                    m, profile_name(cfg.profile), (unsigned long long)cfg.seed,
                    (unsigned long long)r.n, r.status.c_str(), to_hex(r.hash.data(), 32).c_str(), r.metrics.c_str());
        if (m >= 1 && m <= 14) all_h[m - 1] = r.hash;
        if (r.exact) passed++;
    }
    uint64_t t1 = now_ns();
    if (cfg.mod_single == 0) {
        Sha256 sh; static const char HDR[] = "AIEN_CRUCIBLE_V2_SUITE";
        sh.update(HDR, sizeof(HDR)); sh.u8(1); sh.u8(uint8_t(cfg.profile)); sh.u64_le(cfg.seed);
        for (const auto &h : all_h) sh.update(h.data(), 32);
        auto su = sh.finalize();
        const char *st = (passed == 14) ? "EXACT" : (passed > 0 ? "PARTIAL" : "FAIL");
        std::printf("AIEN_CRUCIBLE v2 mod=ALL mode=stdlib profile=%s seed=%016llx pass=%d/14 status=%s hash=%s metrics=wall_ms=%.3f,verify_ms=%.3f\n",
                    profile_name(cfg.profile), (unsigned long long)cfg.seed, passed, st,
                    to_hex(su.data(), 32).c_str(), double(t1 - t0) / 1e6, double(vt1 - vt0) / 1e6);
    }
    return 0;
}
