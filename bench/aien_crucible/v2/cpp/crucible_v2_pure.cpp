// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// AIEN Crucible v2.0 - Pure C++20 reference implementation (M01..M14).
// Zero algorithmic stdlib helpers: OS/runtime primitives only for heap, threads,
// atomics, sockets/pipes, file I/O, monotonic clock, and FP environment checks.
//
// Build (strict IEEE-754):
//   clang++ -std=c++20 -O3 -ffp-contract=off -fno-fast-math -fno-associative-math \
//           -pthread -o crucible_v2_pure crucible_v2_pure.cpp
//
// Mutant negative-control build:
//   clang++ ... -DMUTANT_MOD=M01 ...  (M01..M14)

#include <arpa/inet.h>
#include <atomic>
#include <cfenv>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <errno.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <new>
#include <pthread.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>
#ifdef __APPLE__
#include <sys/sysctl.h>
#endif

// ---- Mutant selection macro (-DMUTANT_MOD=M01..M14) ----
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

namespace cruc {

// ---- Minimal pure dynamic buffer (malloc/realloc/free only) ----
template <typename T>
struct Buf {
    T *ptr = nullptr;
    size_t len = 0;
    size_t cap = 0;

    Buf() = default;
    explicit Buf(size_t n) { reserve(n); }
    ~Buf() {
        for (size_t i = 0; i < len; ++i) ptr[i].~T();
        std::free(ptr);
    }
    Buf(const Buf &) = delete;
    Buf &operator=(const Buf &) = delete;
    Buf(Buf &&o) noexcept : ptr(o.ptr), len(o.len), cap(o.cap) {
        o.ptr = nullptr; o.len = 0; o.cap = 0;
    }
    Buf &operator=(Buf &&o) noexcept {
        if (this != &o) {
            for (size_t i = 0; i < len; ++i) ptr[i].~T();
            std::free(ptr);
            ptr = o.ptr; len = o.len; cap = o.cap;
            o.ptr = nullptr; o.len = 0; o.cap = 0;
        }
        return *this;
    }
    void reserve(size_t need) {
        if (need <= cap) return;
        size_t ncap = cap ? cap : 16;
        while (ncap < need) {
            if (ncap > (SIZE_MAX / 2)) { std::fprintf(stderr, "OOM\n"); std::abort(); }
            ncap *= 2;
        }
        if (ncap > SIZE_MAX / sizeof(T)) { std::fprintf(stderr, "OOM\n"); std::abort(); }
        T *np = static_cast<T *>(std::malloc(ncap * sizeof(T)));
        if (!np) { std::fprintf(stderr, "OOM\n"); std::abort(); }
        for (size_t i = 0; i < len; ++i) {
            new (np + i) T(static_cast<T &&>(ptr[i]));
            ptr[i].~T();
        }
        std::free(ptr);
        ptr = np;
        cap = ncap;
    }
    void resize(size_t n) {
        reserve(n);
        for (size_t i = len; i < n; ++i) new (ptr + i) T();
        for (size_t i = n; i < len; ++i) ptr[i].~T();
        len = n;
    }
    void resize_zero(size_t n) {
        size_t old = len;
        reserve(n);
        if (n > old) std::memset(ptr + old, 0, (n - old) * sizeof(T));
        for (size_t i = n; i < old; ++i) ptr[i].~T();
        len = n;
    }
    void clear() noexcept {
        for (size_t i = 0; i < len; ++i) ptr[i].~T();
        len = 0;
    }
    void push(const T &v) {
        if (len == cap) reserve(cap ? cap * 2 : 16);
        new (ptr + len) T(v);
        len++;
    }
    void push(T &&v) {
        if (len == cap) reserve(cap ? cap * 2 : 16);
        new (ptr + len) T(static_cast<T &&>(v));
        len++;
    }
    T pop() noexcept {
        T out = static_cast<T &&>(ptr[--len]);
        ptr[len].~T();
        return out;
    }
    T &operator[](size_t i) noexcept { return ptr[i]; }
    const T &operator[](size_t i) const noexcept { return ptr[i]; }
    T *data() noexcept { return ptr; }
    const T *data() const noexcept { return ptr; }
    bool empty() const noexcept { return len == 0; }
    size_t size() const noexcept { return len; }
    T *begin() noexcept { return ptr; }
    T *end() noexcept { return ptr + len; }
    const T *begin() const noexcept { return ptr; }
    const T *end() const noexcept { return ptr + len; }
};

// ---- Pure byte buffer helpers ----
struct Bytes {
    Buf<uint8_t> b;
    void clear() noexcept { b.clear(); }
    void reserve(size_t n) { b.reserve(n); }
    size_t size() const noexcept { return b.len; }
    const uint8_t *data() const noexcept { return b.ptr; }
    uint8_t *data() noexcept { return b.ptr; }
    void push_u8(uint8_t v) { b.push(v); }
    void push_bytes(const void *p, size_t n) {
        if (!n) return;
        size_t old = b.len;
        b.resize(old + n);
        std::memcpy(b.ptr + old, p, n);
    }
    void push_cstr(const char *s) { push_bytes(s, std::strlen(s)); }
    void push_u16_le(uint16_t v) {
        uint8_t tmp[2] = { uint8_t(v & 0xFF), uint8_t((v >> 8) & 0xFF) };
        push_bytes(tmp, 2);
    }
    void push_u32_le(uint32_t v) {
        uint8_t tmp[4] = {
            uint8_t(v & 0xFF), uint8_t((v >> 8) & 0xFF),
            uint8_t((v >> 16) & 0xFF), uint8_t((v >> 24) & 0xFF)
        };
        push_bytes(tmp, 4);
    }
    void push_i32_le(int32_t v) { push_u32_le(static_cast<uint32_t>(v)); }
    void push_u64_le(uint64_t v) {
        uint8_t tmp[8];
        for (int i = 0; i < 8; ++i) tmp[i] = uint8_t((v >> (i * 8)) & 0xFF);
        push_bytes(tmp, 8);
    }
    void push_i64_le(int64_t v) { push_u64_le(static_cast<uint64_t>(v)); }
    void push_len_bytes(const void *p, uint32_t n) {
        push_u32_le(n);
        push_bytes(p, n);
    }
    void push_len_cstr(const char *s) {
        push_len_bytes(s, static_cast<uint32_t>(std::strlen(s)));
    }
};

// ---- Bit / endian helpers ----
static inline uint32_t rotl32(uint32_t x, int r) noexcept { return (x << r) | (x >> (32 - r)); }
static inline uint32_t rotr32(uint32_t x, int r) noexcept { return (x >> r) | (x << (32 - r)); }
static inline uint64_t rotl64(uint64_t x, int r) noexcept { return (x << r) | (x >> (64 - r)); }
static inline uint64_t rotr64(uint64_t x, int r) noexcept { return (x >> r) | (x << (64 - r)); }
static inline int clz64(uint64_t x) noexcept { return __builtin_clzll(x); }
static inline int ctz64(uint64_t x) noexcept { return __builtin_ctzll(x); }

static inline void put_u32_le(uint8_t *dst, uint32_t v) noexcept {
    dst[0] = uint8_t(v & 0xFF);
    dst[1] = uint8_t((v >> 8) & 0xFF);
    dst[2] = uint8_t((v >> 16) & 0xFF);
    dst[3] = uint8_t((v >> 24) & 0xFF);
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

// ---- SplitMix64 & seed derivation (SPEC_V2 Sec 2.1, 2.2) ----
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

// ---- Monotonic clock ----
static inline uint64_t now_ns() noexcept {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return uint64_t(ts.tv_sec) * 1000000000ULL + uint64_t(ts.tv_nsec);
}

// ---- IEEE-754 bit helpers (SPEC_V2 Sec 2.3) ----
static inline uint32_t f32_to_bits(float x) noexcept {
    uint32_t u;
    std::memcpy(&u, &x, 4);
    return u;
}
static inline float f32_from_bits(uint32_t u) noexcept {
    float x;
    std::memcpy(&x, &u, 4);
    return x;
}
static inline uint64_t f64_to_bits(double x) noexcept {
    uint64_t u;
    std::memcpy(&u, &x, 8);
    return u;
}
static inline double f64_from_bits(uint64_t u) noexcept {
    double x;
    std::memcpy(&x, &u, 8);
    return x;
}
static inline bool is_f32_nan(float x) noexcept {
    uint32_t b = f32_to_bits(x);
    return ((b & 0x7F800000u) == 0x7F800000u) && ((b & 0x007FFFFFu) != 0);
}
static inline bool is_f32_inf(float x) noexcept {
    uint32_t b = f32_to_bits(x);
    return (b & 0x7FFFFFFFu) == 0x7F800000u;
}
static inline bool is_f32_finite(float x) noexcept {
    uint32_t b = f32_to_bits(x);
    return (b & 0x7F800000u) != 0x7F800000u;
}
static inline bool is_f64_nan(double x) noexcept {
    uint64_t b = f64_to_bits(x);
    return ((b & 0x7FF0000000000000ULL) == 0x7FF0000000000000ULL) &&
           ((b & 0x000FFFFFFFFFFFFFULL) != 0);
}
static inline uint32_t canon_f32_bits(float x) noexcept {
    return is_f32_nan(x) ? 0x7FC00000u : f32_to_bits(x);
}
static inline uint64_t canon_f64_bits(double x) noexcept {
    return is_f64_nan(x) ? 0x7FF8000000000000ULL : f64_to_bits(x);
}
static inline double ieee_sqrt(double x) noexcept {
    return __builtin_sqrt(x);
}

// ---- Pure Introsort (no <algorithm>) ----
template <typename T>
static inline void swap_val(T &a, T &b) noexcept {
    T t = static_cast<T &&>(a);
    a = static_cast<T &&>(b);
    b = static_cast<T &&>(t);
}
template <typename T, typename Less>
static void insertion_sort(T *arr, size_t n, Less less) {
    for (size_t i = 1; i < n; ++i) {
        T key = static_cast<T &&>(arr[i]);
        size_t j = i;
        while (j > 0 && less(key, arr[j - 1])) {
            arr[j] = static_cast<T &&>(arr[j - 1]);
            --j;
        }
        arr[j] = static_cast<T &&>(key);
    }
}
template <typename T, typename Less>
static void sift_down(T *arr, size_t start, size_t n, Less less) {
    size_t root = start;
    while (2 * root + 1 < n) {
        size_t child = 2 * root + 1;
        if (child + 1 < n && less(arr[child], arr[child + 1])) child++;
        if (less(arr[root], arr[child])) {
            swap_val(arr[root], arr[child]);
            root = child;
        } else {
            return;
        }
    }
}
template <typename T, typename Less>
static void heap_sort(T *arr, size_t n, Less less) {
    if (n < 2) return;
    for (size_t i = n / 2; i-- > 0;) sift_down(arr, i, n, less);
    for (size_t end = n; end-- > 1;) {
        swap_val(arr[0], arr[end]);
        sift_down(arr, 0, end, less);
    }
}
template <typename T, typename Less>
static void introsort_impl(T *arr, size_t n, int depth, Less less) {
    while (n > 24) {
        if (depth == 0) {
            heap_sort(arr, n, less);
            return;
        }
        --depth;
        size_t mid = n >> 1;
        if (less(arr[mid], arr[0])) swap_val(arr[0], arr[mid]);
        if (less(arr[n - 1], arr[mid])) swap_val(arr[mid], arr[n - 1]);
        if (less(arr[mid], arr[0])) swap_val(arr[0], arr[mid]);
        T pivot = arr[mid];
        size_t i = 0, j = n - 1;
        for (;;) {
            while (less(arr[i], pivot)) ++i;
            while (less(pivot, arr[j])) --j;
            if (i >= j) break;
            swap_val(arr[i], arr[j]);
            ++i;
            --j;
        }
        size_t left = j + 1;
        if (left < n - left) {
            introsort_impl(arr, left, depth, less);
            arr += left;
            n -= left;
        } else {
            introsort_impl(arr + left, n - left, depth, less);
            n = left;
        }
    }
    insertion_sort(arr, n, less);
}
template <typename T, typename Less>
static void pure_sort(T *arr, size_t n, Less less) {
    if (n < 2) return;
    int depth = 2 * (63 - clz64(uint64_t(n)));
    introsort_impl(arr, n, depth, less);
}

// ---- FIPS 180-4 SHA-256 (streaming) ----
static constexpr uint32_t SH_K[64] = {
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
    uint32_t h[8];
    uint64_t total_len;
    uint8_t buf[64];
    size_t buf_len;

    static void compress(uint32_t h[8], const uint8_t *blk) noexcept {
        uint32_t w[64];
        for (int i = 0; i < 16; ++i) {
            w[i] = (uint32_t(blk[i*4]) << 24) | (uint32_t(blk[i*4+1]) << 16) |
                   (uint32_t(blk[i*4+2]) << 8) | uint32_t(blk[i*4+3]);
        }
        for (int i = 16; i < 64; ++i) {
            uint32_t s0 = rotr32(w[i-15], 7) ^ rotr32(w[i-15], 18) ^ (w[i-15] >> 3);
            uint32_t s1 = rotr32(w[i-2], 17) ^ rotr32(w[i-2], 19) ^ (w[i-2] >> 10);
            w[i] = w[i-16] + s0 + w[i-7] + s1;
        }
        uint32_t a=h[0], b=h[1], c=h[2], d=h[3], e=h[4], f=h[5], g=h[6], hv=h[7];
        for (int i = 0; i < 64; ++i) {
            uint32_t s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
            uint32_t ch = (e & f) ^ ((~e) & g);
            uint32_t t1 = hv + s1 + ch + SH_K[i] + w[i];
            uint32_t s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
            uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
            uint32_t t2 = s0 + maj;
            hv=g; g=f; f=e; e=d+t1; d=c; c=b; b=a; a=t1+t2;
        }
        h[0]+=a; h[1]+=b; h[2]+=c; h[3]+=d; h[4]+=e; h[5]+=f; h[6]+=g; h[7]+=hv;
    }

    Sha256() noexcept { init(); }
    void init() noexcept {
        h[0]=0x6a09e667u; h[1]=0xbb67ae85u; h[2]=0x3c6ef372u; h[3]=0xa54ff53au;
        h[4]=0x510e527fu; h[5]=0x9b05688cu; h[6]=0x1f83d9abu; h[7]=0x5be0cd19u;
        total_len = 0;
        buf_len = 0;
    }
    void update(const void *data, size_t n) noexcept {
        const uint8_t *p = static_cast<const uint8_t *>(data);
        total_len += n;
        if (buf_len > 0) {
            size_t take = 64 - buf_len;
            if (n < take) take = n;
            std::memcpy(buf + buf_len, p, take);
            buf_len += take; p += take; n -= take;
            if (buf_len == 64) { compress(h, buf); buf_len = 0; }
        }
        while (n >= 64) { compress(h, p); p += 64; n -= 64; }
        if (n > 0) { std::memcpy(buf, p, n); buf_len = n; }
    }
    void u8(uint8_t v) noexcept { update(&v, 1); }
    void u32_le(uint32_t v) noexcept { uint8_t t[4]; put_u32_le(t, v); update(t, 4); }
    void i32_le(int32_t v) noexcept { u32_le(static_cast<uint32_t>(v)); }
    void u64_le(uint64_t v) noexcept { uint8_t t[8]; put_u64_le(t, v); update(t, 8); }
    void i64_le(int64_t v) noexcept { u64_le(static_cast<uint64_t>(v)); }
    void len_bytes(const void *p, uint32_t n) noexcept { u32_le(n); if (n) update(p, n); }
    void finalize(uint8_t out[32]) noexcept {
        uint64_t bits = total_len * 8ULL;
        buf[buf_len++] = 0x80;
        if (buf_len > 56) {
            while (buf_len < 64) buf[buf_len++] = 0;
            compress(h, buf);
            buf_len = 0;
        }
        while (buf_len < 56) buf[buf_len++] = 0;
        for (int i = 0; i < 8; ++i) buf[56 + i] = uint8_t((bits >> ((7 - i) * 8)) & 0xFF);
        compress(h, buf);
        for (int i = 0; i < 8; ++i) {
            out[i*4]   = uint8_t(h[i] >> 24);
            out[i*4+1] = uint8_t((h[i] >> 16) & 0xFF);
            out[i*4+2] = uint8_t((h[i] >> 8) & 0xFF);
            out[i*4+3] = uint8_t(h[i] & 0xFF);
        }
    }
};

static void sha256_bytes(const void *data, size_t n, uint8_t out[32]) noexcept {
    Sha256 s;
    s.update(data, n);
    s.finalize(out);
}
static void to_hex(const uint8_t *in, size_t n, char *out) noexcept {
    static const char H[] = "0123456789abcdef";
    for (size_t i = 0; i < n; ++i) {
        out[i*2] = H[in[i] >> 4];
        out[i*2+1] = H[in[i] & 15];
    }
    out[n*2] = '\0';
}

// ---- Castagnoli CRC32C (SPEC_V2 Sec 2.3) ----
static uint32_t g_crc32c_tab[256];
static bool g_crc32c_ready = false;
static void init_crc32c() noexcept {
    if (g_crc32c_ready) return;
    for (uint32_t i = 0; i < 256; ++i) {
        uint32_t c = i;
        for (int k = 0; k < 8; ++k) c = (c & 1u) ? ((c >> 1) ^ 0x82F63B78u) : (c >> 1);
        g_crc32c_tab[i] = c;
    }
    g_crc32c_ready = true;
}
static uint32_t crc32c(const uint8_t *data, size_t n) noexcept {
    init_crc32c();
    uint32_t c = 0xFFFFFFFFu;
    for (size_t i = 0; i < n; ++i) c = g_crc32c_tab[(c ^ data[i]) & 0xFFu] ^ (c >> 8);
    return c ^ 0xFFFFFFFFu;
}

// ---- Config & Result ----
enum class Profile : uint8_t { Quick = 0, Standard = 1, Stress = 2 };
enum class IoKind : uint8_t { Tcp = 0, Pipe = 1 };

struct Config {
    int mod_single = 0; // 0 = all, 1..14 = single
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
    char status[64];
    uint8_t hash[32];
    char metrics[256];
    bool exact = false;
    ModResult() {
        std::strcpy(status, "EXACT");
        std::memset(hash, 0, 32);
        metrics[0] = '\0';
    }
};

static const char *profile_name(Profile p) noexcept {
    switch (p) {
        case Profile::Quick: return "quick";
        case Profile::Standard: return "standard";
        case Profile::Stress: return "stress";
    }
    return "standard";
}

static int detect_cpus() noexcept {
#ifdef __APPLE__
    int n = 1;
    size_t sz = sizeof(n);
    if (sysctlbyname("hw.logicalcpu", &n, &sz, nullptr, 0) == 0 && n > 0) return n;
    return 1;
#else
    long n = sysconf(_SC_NPROCESSORS_ONLN);
    return (n > 0) ? int(n) : 1;
#endif
}

// ============================================================
// M01: Bit-Level Core (v1.0 Exact)
// ============================================================
static constexpr uint64_t E2M1[16] = {
    0, 2, 4, 6, 8, 12, 16, 24,
    0, uint64_t(-2), uint64_t(-4), uint64_t(-6),
    uint64_t(-8), uint64_t(-12), uint64_t(-16), uint64_t(-24)
};

struct Key128 {
    uint64_t hi, lo;
};
static inline uint64_t m01_get_bits(const uint8_t *pay, uint64_t bp, uint64_t nb) noexcept {
    uint64_t bi = bp >> 3, sh = bp & 7;
    uint64_t v = uint64_t(pay[bi]) | (uint64_t(pay[bi+1]) << 8) | (uint64_t(pay[bi+2]) << 16);
    return (v >> sh) & ((1ULL << nb) - 1ULL);
}
static uint64_t m01_run_vm16(uint64_t kh, uint64_t kl) noexcept {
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
            case 2: r2 = rotl64(r2 ^ r3, int((imm & 31) + 1)); ip++; break;
            case 3: r3 = rotr64(r3 + r4, int((imm & 31) + 1)); ip++; break;
            case 4: r4 = r4 * (r5 | 1ULL); ip++; break;
            case 5: r5 = (r5 ^ (r6 >> (imm & 7))) + imm; ip++; break;
            case 6: r6 = r6 + (r7 & 65535ULL) + imm; ip++; break;
            case 7: r7 = (r7 ^ r0) + uint64_t(clz64(r1 | 1ULL)); ip++; break;
            case 8: r0 = (r0 ^ r4) + uint64_t(ctz64(r2 | 1ULL)); ip++; break;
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
    ModResult res;
    res.id = 1;
    uint64_t n_frames = (cfg.profile == Profile::Quick) ? 4096ULL
                      : (cfg.profile == Profile::Standard) ? 262144ULL
                      : 4194304ULL;
    res.n = n_frames;

    uint64_t peq[256];
    uint64_t s = mod_seed(cfg.seed, 1);
    for (int i = 0; i < 256; ++i) peq[i] = sm64_next(s);

    Buf<Key128> keys{size_t(n_frames)};
    uint8_t pay[256], dec[16];
    uint64_t f_ovf = 0, f_oob = 0, f_tag = 0;

    for (uint64_t f = 0; f < n_frames; ++f) {
        uint64_t w0 = sm64_next(s);
        for (int wi = 0; wi < 31; ++wi) put_u64_le(pay + wi * 8, sm64_next(s));
        uint64_t hdr_off = w0 & 15ULL;
        uint64_t hdr_len = 64ULL + ((w0 >> 4) & 127ULL);
        uint64_t hdr_tag = (w0 >> 12) & 3ULL;
        if (f % 17 == 3) { hdr_off = 0xfffffffffffffff8ULL; hdr_len = 24ULL; hdr_tag = 1ULL; }
        else if (f % 19 == 5) { hdr_off = 200ULL; hdr_len = 80ULL; hdr_tag = 2ULL; }
        else if (f % 23 == 7) { hdr_tag = 4ULL + (f & 3ULL); }

        uint64_t hdr_end = 0;
#if MUTANT_ID == 1
        // Mutant M01: skip u64 wrap check!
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
        uint64_t rpos = hdr_off + 2ULL, rend = hdr_end;
        uint64_t s1 = hdr_tag;
        for (int i = 0; i < 16; ++i) {
            uint64_t flg = m01_get_bits(pay, bp, 1); bp += 1;
            uint64_t nib = m01_get_bits(pay, bp, 4); bp += 4;
            uint64_t q = uint64_t(ctz64(nib | 16ULL));
            uint64_t r4 = m01_get_bits(pay, bp, 4); bp += 4;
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
        keys.push({s1 ^ s3, s4 ^ ((f << 32) | hdr_len)});
    }

    uint64_t m_valid = keys.size(), f_cyc = 0, s5_gh = 0;
    if (m_valid > 0) {
        Buf<uint64_t> g_next; g_next.resize(size_t(m_valid));
        Buf<uint64_t> g_stk{size_t(m_valid)};
        Buf<uint8_t> g_state; g_state.resize_zero(size_t(m_valid));
        for (uint64_t k = 0; k < m_valid; ++k) g_next[k] = (keys[k].hi ^ keys[k].lo) % m_valid;
        for (uint64_t u = 0; u < m_valid; ++u) {
            if (g_state[u] == 0) {
                g_stk.clear();
                uint64_t cur = u;
                while (g_state[cur] == 0) {
                    g_state[cur] = 1;
                    g_stk.push(cur);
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
                for (size_t i = 0; i < g_stk.len; ++i) g_state[g_stk[i]] = 2;
            }
        }
        pure_sort(keys.data(), keys.size(), [](const Key128 &a, const Key128 &b) {
            return (a.hi != b.hi) ? (a.hi < b.hi) : (a.lo < b.lo);
        });
    }

    uint64_t s6_xor = 0;
    for (size_t i = 0; i < keys.size(); ++i) {
        uint64_t vo = m01_run_vm16(keys[i].hi, keys[i].lo);
        keys[i].lo ^= vo;
        s6_xor ^= vo;
    }

    uint64_t n_blks = (m_valid + 63ULL) / 64ULL;
    Buf<uint8_t> sh_leaf;
    sh_leaf.resize(size_t(64ULL + n_blks * 32ULL));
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
    sha256_bytes(sh_leaf.data(), sh_leaf.size(), res.hash);
    char hhex[65];
    to_hex(res.hash, 32, hhex);
#if MUTANT_ID == 1
    std::strcpy(res.status, "DISQUALIFIED_OVF");
    res.exact = false;
#else
    std::strcpy(res.status, "EXACT");
    res.exact = true;
#endif
    std::snprintf(res.metrics, sizeof(res.metrics),
                  "valid=%llu,ovf=%llu,oob=%llu,tag=%llu,cyc=%llu,v1_root=%s",
                  (unsigned long long)m_valid, (unsigned long long)f_ovf,
                  (unsigned long long)f_oob, (unsigned long long)f_tag,
                  (unsigned long long)f_cyc, hhex);
    return res;
}

// ============================================================
// M02: UTF-8, JSON & HTTP/1.1 Parser
// ============================================================
static bool utf8_validate(const uint8_t *s, size_t n) noexcept {
    size_t i = 0;
    while (i < n) {
        uint8_t b0 = s[i];
        if (b0 < 0x80) { ++i; continue; }
        if (b0 >= 0xC2 && b0 <= 0xDF) {
            if (i + 1 >= n) return false;
            uint8_t b1 = s[i + 1];
            if ((b1 & 0xC0) != 0x80) return false;
            i += 2;
        } else if (b0 >= 0xE0 && b0 <= 0xEF) {
            if (i + 2 >= n) return false;
            uint8_t b1 = s[i + 1], b2 = s[i + 2];
            if ((b1 & 0xC0) != 0x80 || (b2 & 0xC0) != 0x80) return false;
            if (b0 == 0xE0 && b1 < 0xA0) return false; // overlong
#if MUTANT_ID != 2
            if (b0 == 0xED && b1 >= 0xA0) return false; // lone surrogate
#endif
            i += 3;
        } else if (b0 >= 0xF0 && b0 <= 0xF4) {
            if (i + 3 >= n) return false;
            uint8_t b1 = s[i + 1], b2 = s[i + 2], b3 = s[i + 3];
            if ((b1 & 0xC0) != 0x80 || (b2 & 0xC0) != 0x80 || (b3 & 0xC0) != 0x80) return false;
            if (b0 == 0xF0 && b1 < 0x90) return false; // overlong
            if (b0 == 0xF4 && b1 > 0x8F) return false; // > U+10FFFF
            i += 4;
        } else {
            return false;
        }
    }
    return true;
}

static void utf8_encode_cp(uint32_t cp, Bytes &out) {
    if (cp <= 0x7F) {
        out.push_u8(uint8_t(cp));
    } else if (cp <= 0x7FF) {
        out.push_u8(uint8_t(0xC0 | (cp >> 6)));
        out.push_u8(uint8_t(0x80 | (cp & 0x3F)));
    } else if (cp <= 0xFFFF) {
        out.push_u8(uint8_t(0xE0 | (cp >> 12)));
        out.push_u8(uint8_t(0x80 | ((cp >> 6) & 0x3F)));
        out.push_u8(uint8_t(0x80 | (cp & 0x3F)));
    } else {
        out.push_u8(uint8_t(0xF0 | (cp >> 18)));
        out.push_u8(uint8_t(0x80 | ((cp >> 12) & 0x3F)));
        out.push_u8(uint8_t(0x80 | ((cp >> 6) & 0x3F)));
        out.push_u8(uint8_t(0x80 | (cp & 0x3F)));
    }
}

enum class JType : uint8_t { Null = 0, Bool = 1, Int = 2, Str = 3, Arr = 4, Obj = 5 };

struct JVal;
struct JPair {
    Bytes key;
    JVal *val;
};
struct JVal {
    JType type = JType::Null;
    bool bval = false;
    int64_t ival = 0;
    Bytes sval;
    Buf<JVal *> arr;
    Buf<JPair> obj;
};

static void jval_free(JVal *v) {
    if (!v) return;
    if (v->type == JType::Arr) {
        for (size_t i = 0; i < v->arr.len; ++i) jval_free(v->arr[i]);
    } else if (v->type == JType::Obj) {
        for (size_t i = 0; i < v->obj.len; ++i) jval_free(v->obj[i].val);
    }
    v->~JVal();
    std::free(v);
}
static JVal *jval_new(JType t) {
    void *p = std::malloc(sizeof(JVal));
    if (!p) std::abort();
    JVal *v = new (p) JVal();
    v->type = t;
    return v;
}

struct JsonParser {
    const uint8_t *s;
    size_t n;
    size_t pos = 0;
    int max_depth = 64;

    void skip_ws() noexcept {
        while (pos < n) {
            uint8_t c = s[pos];
            if (c == ' ' || c == '\t' || c == '\r' || c == '\n') ++pos;
            else break;
        }
    }
    static int hex_val(uint8_t c) noexcept {
        if (c >= '0' && c <= '9') return c - '0';
        if (c >= 'a' && c <= 'f') return c - 'a' + 10;
        if (c >= 'A' && c <= 'F') return c - 'A' + 10;
        return -1;
    }
    bool parse_u4(uint32_t &out) noexcept {
        if (pos + 4 > n) return false;
        uint32_t v = 0;
        for (int i = 0; i < 4; ++i) {
            int d = hex_val(s[pos++]);
            if (d < 0) return false;
            v = (v << 4) | uint32_t(d);
        }
        out = v;
        return true;
    }
    bool parse_string(Bytes &out) {
        if (pos >= n || s[pos] != '"') return false;
        ++pos;
        out.clear();
        while (pos < n) {
            uint8_t c = s[pos++];
            if (c == '"') return true;
            if (c < 0x20) return false;
            if (c == '\\') {
                if (pos >= n) return false;
                uint8_t e = s[pos++];
                switch (e) {
                    case '"': out.push_u8('"'); break;
                    case '\\': out.push_u8('\\'); break;
                    case '/': out.push_u8('/'); break;
                    case 'b': out.push_u8('\b'); break;
                    case 'f': out.push_u8('\f'); break;
                    case 'n': out.push_u8('\n'); break;
                    case 'r': out.push_u8('\r'); break;
                    case 't': out.push_u8('\t'); break;
                    case 'u': {
                        uint32_t u1 = 0;
                        if (!parse_u4(u1)) return false;
                        if (u1 >= 0xD800 && u1 <= 0xDBFF) {
                            if (pos + 2 > n || s[pos] != '\\' || s[pos + 1] != 'u') return false;
                            pos += 2;
                            uint32_t u2 = 0;
                            if (!parse_u4(u2)) return false;
                            if (u2 < 0xDC00 || u2 > 0xDFFF) return false;
                            uint32_t cp = 0x10000 + (((u1 - 0xD800) << 10) | (u2 - 0xDC00));
                            utf8_encode_cp(cp, out);
                        } else if (u1 >= 0xDC00 && u1 <= 0xDFFF) {
#if MUTANT_ID == 2
                            utf8_encode_cp(u1, out);
#else
                            return false;
#endif
                        } else {
                            utf8_encode_cp(u1, out);
                        }
                        break;
                    }
                    default: return false;
                }
            } else {
                out.push_u8(c);
            }
        }
        return false; // unclosed string
    }
    JVal *parse_val(int depth) {
        skip_ws();
        if (pos >= n) return nullptr;
        uint8_t c = s[pos];
        if (c == 'n') {
            if (pos + 4 <= n && std::memcmp(s + pos, "null", 4) == 0) {
                pos += 4; return jval_new(JType::Null);
            }
            return nullptr;
        }
        if (c == 't') {
            if (pos + 4 <= n && std::memcmp(s + pos, "true", 4) == 0) {
                pos += 4; JVal *v = jval_new(JType::Bool); v->bval = true; return v;
            }
            return nullptr;
        }
        if (c == 'f') {
            if (pos + 5 <= n && std::memcmp(s + pos, "false", 5) == 0) {
                pos += 5; JVal *v = jval_new(JType::Bool); v->bval = false; return v;
            }
            return nullptr;
        }
        if (c == '"') {
            JVal *v = jval_new(JType::Str);
            if (!parse_string(v->sval)) { jval_free(v); return nullptr; }
            return v;
        }
        if (c == '[') {
            if (depth + 1 > max_depth) return nullptr;
            ++pos;
            JVal *v = jval_new(JType::Arr);
            skip_ws();
            if (pos < n && s[pos] == ']') { ++pos; return v; }
            for (;;) {
                JVal *el = parse_val(depth + 1);
                if (!el) { jval_free(v); return nullptr; }
                v->arr.push(el);
                skip_ws();
                if (pos >= n) { jval_free(v); return nullptr; }
                if (s[pos] == ']') { ++pos; return v; }
                if (s[pos] != ',') { jval_free(v); return nullptr; }
                ++pos;
            }
        }
        if (c == '{') {
            if (depth + 1 > max_depth) return nullptr;
            ++pos;
            JVal *v = jval_new(JType::Obj);
            skip_ws();
            if (pos < n && s[pos] == '}') { ++pos; return v; }
            for (;;) {
                skip_ws();
                Bytes k;
                if (!parse_string(k)) { jval_free(v); return nullptr; }
                skip_ws();
                if (pos >= n || s[pos] != ':') { jval_free(v); return nullptr; }
                ++pos;
                JVal *el = parse_val(depth + 1);
                if (!el) { jval_free(v); return nullptr; }
                v->obj.push({static_cast<Bytes &&>(k), el});
                skip_ws();
                if (pos >= n) { jval_free(v); return nullptr; }
                if (s[pos] == '}') { ++pos; return v; }
                if (s[pos] != ',') { jval_free(v); return nullptr; }
                ++pos;
            }
        }
        if (c == '-' || (c >= '0' && c <= '9')) {
            bool neg = false;
            if (c == '-') { neg = true; ++pos; if (pos >= n) return nullptr; }
            if (s[pos] == '0') {
                ++pos;
                if (pos < n && s[pos] >= '0' && s[pos] <= '9') return nullptr; // leading zero
                JVal *v = jval_new(JType::Int); v->ival = 0; return v;
            }
            if (s[pos] < '0' || s[pos] > '9') return nullptr;
            uint64_t mag = 0;
            while (pos < n && s[pos] >= '0' && s[pos] <= '9') {
                mag = mag * 10 + uint64_t(s[pos++] - '0');
            }
            JVal *v = jval_new(JType::Int);
            v->ival = neg ? -static_cast<int64_t>(mag) : static_cast<int64_t>(mag);
            return v;
        }
        return nullptr;
    }
};

static bool parse_json_doc(const uint8_t *s, size_t n, JVal **out, int max_depth = 64) {
    if (!utf8_validate(s, n)) return false;
    JsonParser p{s, n, 0, max_depth};
    JVal *v = p.parse_val(0);
    if (!v) return false;
    p.skip_ws();
    if (p.pos != n) { jval_free(v); return false; }
    *out = v;
    return true;
}

static int bytes_cmp(const Bytes &a, const Bytes &b) noexcept {
    size_t m = (a.size() < b.size()) ? a.size() : b.size();
    int r = (m > 0) ? std::memcmp(a.data(), b.data(), m) : 0;
    if (r != 0) return r;
    if (a.size() < b.size()) return -1;
    if (a.size() > b.size()) return 1;
    return 0;
}

static void hash_jval(const JVal *v, Sha256 &h) {
    switch (v->type) {
        case JType::Null:
            h.u8(0);
            break;
        case JType::Bool:
            h.u8(1);
            h.u8(v->bval ? 1 : 0);
            break;
        case JType::Int:
            h.u8(2);
            h.i64_le(v->ival);
            break;
        case JType::Str:
            h.u8(3);
            h.u32_le(uint32_t(v->sval.size()));
            if (v->sval.size()) h.update(v->sval.data(), v->sval.size());
            break;
        case JType::Arr:
            h.u8(4);
            h.u32_le(uint32_t(v->arr.len));
            for (size_t i = 0; i < v->arr.len; ++i) hash_jval(v->arr[i], h);
            break;
        case JType::Obj: {
            h.u8(5);
            size_t cnt = v->obj.len;
            h.u32_le(uint32_t(cnt));
            Buf<size_t> order(cnt);
            for (size_t i = 0; i < cnt; ++i) order.push(i);
            const JPair *pairs = v->obj.data();
            pure_sort(order.data(), cnt, [pairs](size_t a, size_t b) {
                return bytes_cmp(pairs[a].key, pairs[b].key) < 0;
            });
            for (size_t i = 0; i < cnt; ++i) {
                const JPair &kv = pairs[order[i]];
                h.u8(3);
                h.u32_le(uint32_t(kv.key.size()));
                if (kv.key.size()) h.update(kv.key.data(), kv.key.size());
                hash_jval(kv.val, h);
            }
            break;
        }
    }
}

struct HttpHdr {
    Bytes name;
    Bytes val;
};
struct HttpReq {
    Bytes method;
    Bytes target;
    Bytes version;
    Buf<HttpHdr> hdrs;
};

static bool parse_http_req(const uint8_t *s, size_t n, HttpReq &req) {
    // Reject bare LF anywhere
    size_t pos = 0;
    auto find_crlf = [&](size_t start, size_t &out_end) -> bool {
        for (size_t i = start; i < n; ++i) {
            if (s[i] == '\n') {
                if (i == start || s[i - 1] != '\r') return false; // bare LF
                out_end = i - 1;
                return true;
            }
        }
        return false;
    };
    size_t line_end = 0;
    if (!find_crlf(pos, line_end)) return false;
    // Request line: METHOD SP TARGET SP VERSION
    size_t sp1 = line_end, sp2 = line_end;
    for (size_t i = pos; i < line_end; ++i) {
        if (s[i] == ' ') {
            if (sp1 == line_end) sp1 = i;
            else if (sp2 == line_end) { sp2 = i; break; }
        }
    }
    if (sp1 == line_end || sp2 == line_end || sp1 == pos || sp2 <= sp1 + 1 || sp2 + 1 >= line_end)
        return false;
    req.method.push_bytes(s + pos, sp1 - pos);
    req.target.push_bytes(s + sp1 + 1, sp2 - (sp1 + 1));
    req.version.push_bytes(s + sp2 + 1, line_end - (sp2 + 1));
    if (req.version.size() != 8 || std::memcmp(req.version.data(), "HTTP/1.", 7) != 0) return false;
    pos = line_end + 2;

    bool has_cl = false;
    Bytes cl_val;
    for (;;) {
        if (!find_crlf(pos, line_end)) return false;
        if (line_end == pos) {
            pos += 2;
            break;
        }
        size_t colon = line_end;
        for (size_t i = pos; i < line_end; ++i) {
            if (s[i] == ':') { colon = i; break; }
        }
        if (colon == line_end || colon == pos) return false;
        HttpHdr h;
        for (size_t i = pos; i < colon; ++i) {
            uint8_t c = s[i];
            if (c <= 0x20 || c >= 0x7F) return false; // no whitespace/ctl in header name
            if (c >= 'A' && c <= 'Z') c = uint8_t(c - 'A' + 'a');
            h.name.push_u8(c);
        }
        size_t vs = colon + 1, ve = line_end;
        while (vs < ve && (s[vs] == ' ' || s[vs] == '\t')) ++vs;
        while (ve > vs && (s[ve - 1] == ' ' || s[ve - 1] == '\t')) --ve;
        h.val.push_bytes(s + vs, ve - vs);
        if (h.name.size() == 14 && std::memcmp(h.name.data(), "content-length", 14) == 0) {
            if (has_cl && bytes_cmp(cl_val, h.val) != 0) return false; // conflicting duplicate
            has_cl = true;
            cl_val.clear();
            cl_val.push_bytes(h.val.data(), h.val.size());
        }
        req.hdrs.push(static_cast<HttpHdr &&>(h));
        pos = line_end + 2;
    }
    // Sort via index array so move-only HttpHdr never copies
    Buf<size_t> order{req.hdrs.size()};
    for (size_t i = 0; i < req.hdrs.size(); ++i) order.push(i);
    const HttpHdr *hp = req.hdrs.data();
    pure_sort(order.data(), order.size(), [hp](size_t a, size_t b) {
        int c = bytes_cmp(hp[a].name, hp[b].name);
        return (c != 0) ? (c < 0) : (bytes_cmp(hp[a].val, hp[b].val) < 0);
    });
    Buf<HttpHdr> sorted{req.hdrs.size()};
    for (size_t i = 0; i < order.size(); ++i) sorted.push(static_cast<HttpHdr &&>(req.hdrs[order[i]]));
    req.hdrs = static_cast<Buf<HttpHdr> &&>(sorted);
    return pos == n;
}

static void fmt_u64_dec(uint64_t v, Bytes &out) {
    char tmp[32];
    int n = std::snprintf(tmp, sizeof(tmp), "%llu", (unsigned long long)v);
    out.push_bytes(tmp, size_t(n));
}
static void fmt_i32_dec(int32_t v, Bytes &out) {
    char tmp[32];
    int n = std::snprintf(tmp, sizeof(tmp), "%d", v);
    out.push_bytes(tmp, size_t(n));
}
static void fmt_hex8(uint32_t v, Bytes &out) {
    char tmp[16];
    std::snprintf(tmp, sizeof(tmp), "%08x", v);
    out.push_bytes(tmp, 8);
}
static void fmt_hex16(uint64_t v, Bytes &out) {
    char tmp[24];
    std::snprintf(tmp, sizeof(tmp), "%016llx", (unsigned long long)v);
    out.push_bytes(tmp, 16);
}

static ModResult run_m02(const Config &cfg) {
    ModResult res;
    res.id = 2;
    uint32_t n_docs = (cfg.profile == Profile::Quick) ? 256u
                    : (cfg.profile == Profile::Standard) ? 4096u : 65536u;
    uint32_t n_http = n_docs;
    res.n = n_docs;

    uint64_t s = mod_seed(cfg.seed, 2);
    Sha256 h_json, h_http;
    static const char *ESC[5] = {
        "hi\\n\\t\\\"q\\\"",
        "caf\\u00e9",
        "g\\uD83D\\uDE00k",
        "\\u4E2D\\u6587",
        "a\\\\b\\/c\\u0041"
    };

    Bytes doc;
    bool all_valid_ok = true;
    for (uint32_t i = 0; i < n_docs; ++i) {
        doc.clear();
        // d in 1..64; outer { + (d-2) {"n":...} + {"v":...} keeps max nesting <= 64
        // while d=64 hits exact 64 nesting depth (wait: for d=1 just {"v":r} => total 2).
        uint32_t d = 1u + (i % 64u);
        uint32_t n_wrap = (d >= 2u) ? (d - 2u) : 0u;
        int32_t r_i32 = int32_t(sm64_next(s) % 200001ULL) - 100000;
        doc.push_cstr("{\"id\":");
        fmt_u64_dec(i, doc);
        doc.push_cstr(",\"nest\":");
        for (uint32_t w = 0; w < n_wrap; ++w) doc.push_cstr("{\"n\":");
        doc.push_cstr("{\"v\":");
        fmt_i32_dec(r_i32, doc);
        doc.push_u8('}');
        for (uint32_t w = 0; w < n_wrap; ++w) doc.push_u8('}');
        doc.push_cstr(",\"arr\":[");
        uint32_t n_vals = 4u + uint32_t(sm64_next(s) & 7ULL);
        for (uint32_t j = 0; j < n_vals; ++j) {
            if (j) doc.push_u8(',');
            uint64_t k = sm64_next(s) & 7ULL;
            if (k == 0) doc.push_cstr("null");
            else if (k == 1) doc.push_cstr("true");
            else if (k == 2) doc.push_cstr("false");
            else fmt_i32_dec(int32_t(sm64_next(s) % 1999999ULL) - 999999, doc);
        }
        doc.push_cstr("],\"txt\":\"");
        doc.push_cstr(ESC[i % 5]);
        doc.push_cstr("\",\"ok\":");
        doc.push_cstr(((i & 1u) == 0) ? "true" : "false");
        doc.push_cstr(",\"nil\":null}");

        JVal *root = nullptr;
        if (!parse_json_doc(doc.data(), doc.size(), &root, 64)) {
            all_valid_ok = false;
        } else {
            hash_jval(root, h_json);
            jval_free(root);
        }
    }

    // 32 fixed invalid UTF-8 / JSON adversarial sequences
    uint32_t bad_rejected = 0, bad_accepted = 0;
    static const struct { const uint8_t data[8]; uint8_t len; } raw_bad_utf8[24] = {
        // 8 overlong
        {{0xC0,0xAF}, 2}, {{0xC1,0xBF}, 2}, {{0xE0,0x80,0xAF}, 3}, {{0xE0,0x9F,0xBF}, 3},
        {{0xF0,0x80,0x80,0xAF}, 4}, {{0xF0,0x8F,0xBF,0xBF}, 4},
        {{0xF8,0x88,0x80,0x80,0x80}, 5}, {{0xFC,0x84,0x80,0x80,0x80,0x80}, 6},
        // 6 truncated
        {{0xC2}, 1}, {{0xE2,0x82}, 2}, {{0xF0,0x9F,0x98}, 3}, {{0xE0,0xA0}, 2}, {{0xF4,0x8F}, 2}, {{0xDF}, 1},
        // 6 lone surrogates
        {{0xED,0xA0,0x80}, 3}, {{0xED,0xAD,0xBF}, 3}, {{0xED,0xAE,0x80}, 3},
        {{0xED,0xBF,0xBF}, 3}, {{0xED,0xA0,0x80,0xED,0xB0,0x80}, 6}, {{0xED,0xB0,0x80}, 3},
        // 4 out-of-range
        {{0xF4,0x90,0x80,0x80}, 4}, {{0xF5,0x80,0x80,0x80}, 4}, {{0xFE}, 1}, {{0xFF}, 1}
    };
    for (int i = 0; i < 24; ++i) {
        Bytes wrap;
        wrap.push_u8('"');
        wrap.push_bytes(raw_bad_utf8[i].data, raw_bad_utf8[i].len);
        wrap.push_u8('"');
        JVal *v = nullptr;
        if (parse_json_doc(wrap.data(), wrap.size(), &v, 64)) {
            bad_accepted++;
            jval_free(v);
        } else {
            bad_rejected++;
        }
    }
    static const char *bad_esc[4] = {
        "\"\\uD800\"", "\"\\uDC00\"", "\"\\uD800\\u0041\"", "\"\\u123G\""
    };
    for (int i = 0; i < 4; ++i) {
        JVal *v = nullptr;
        if (parse_json_doc(reinterpret_cast<const uint8_t *>(bad_esc[i]), std::strlen(bad_esc[i]), &v, 64)) {
            bad_accepted++;
            jval_free(v);
        } else {
            bad_rejected++;
        }
    }
    // 4 structural errors
    Bytes depth65;
    for (int i = 0; i < 65; ++i) depth65.push_cstr("{\"a\":");
    depth65.push_u8('1');
    for (int i = 0; i < 65; ++i) depth65.push_u8('}');
    const uint8_t *bad_struct_ptr[4] = {
        depth65.data(),
        reinterpret_cast<const uint8_t *>("[1,2,]"),
        reinterpret_cast<const uint8_t *>("[01]"),
        reinterpret_cast<const uint8_t *>("\"abc")
    };
    size_t bad_struct_len[4] = { depth65.size(), 6, 4, 4 };
    for (int i = 0; i < 4; ++i) {
        JVal *v = nullptr;
        if (parse_json_doc(bad_struct_ptr[i], bad_struct_len[i], &v, 64)) {
            bad_accepted++;
            jval_free(v);
        } else {
            bad_rejected++;
        }
    }

    // HTTP/1.1 messages
    Bytes reqb;
    bool all_http_ok = true;
    for (uint32_t i = 0; i < n_http; ++i) {
        reqb.clear();
        uint32_t qhex = uint32_t(sm64_next(s) & 0xFFFFFFFFULL);
        reqb.push_cstr("GET /api/v2/item/");
        fmt_u64_dec(i, reqb);
        reqb.push_cstr("?q=");
        fmt_hex8(qhex, reqb);
        reqb.push_cstr(" HTTP/1.1\r\n");
        uint32_t n_hdr = 4u + uint32_t(sm64_next(s) % 5ULL);
        for (uint32_t h = 0; h < n_hdr; ++h) {
            switch (h) {
                case 0: reqb.push_cstr("Host: crucible.local\r\n"); break;
                case 1: reqb.push_cstr("Content-Length: "); fmt_u64_dec((uint64_t(i) * 17ULL) & 4095ULL, reqb); reqb.push_cstr("\r\n"); break;
                case 2: reqb.push_cstr("User-Agent: AIEN/2.0\r\n"); break;
                case 3:
                    reqb.push_cstr(((i & 1u) == 0) ? "X-Trace-Id:  " : "x-trace-id:  ");
                    fmt_hex16(sm64_next(s), reqb);
                    reqb.push_cstr("\t\r\n");
                    break;
                case 4: reqb.push_cstr(((i & 1u) == 0) ? "Connection: keep-alive\r\n" : "Connection: close\r\n"); break;
                case 5: reqb.push_cstr("Accept: application/json\r\n"); break;
                case 6: reqb.push_cstr("X-Shard: "); fmt_u64_dec(i & 15u, reqb); reqb.push_cstr("\r\n"); break;
                case 7: reqb.push_cstr("Cache-Control: no-cache\r\n"); break;
            }
        }
        reqb.push_cstr("\r\n");
        HttpReq parsed;
        if (!parse_http_req(reqb.data(), reqb.size(), parsed)) {
            all_http_ok = false;
        } else {
            h_http.len_bytes(parsed.method.data(), uint32_t(parsed.method.size()));
            h_http.len_bytes(parsed.target.data(), uint32_t(parsed.target.size()));
            h_http.len_bytes(parsed.version.data(), uint32_t(parsed.version.size()));
            h_http.u32_le(uint32_t(parsed.hdrs.len));
            for (size_t k = 0; k < parsed.hdrs.len; ++k) {
                h_http.len_bytes(parsed.hdrs[k].name.data(), uint32_t(parsed.hdrs[k].name.size()));
                h_http.len_bytes(parsed.hdrs[k].val.data(), uint32_t(parsed.hdrs[k].val.size()));
            }
        }
    }

    static const char *bad_http[4] = {
        "GET / HTTP/1.1\nHost: a\n\n",
        "GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n",
        "GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n",
        "GET /\r\n\r\n"
    };
    uint32_t http_bad_rejected = 0, http_bad_accepted = 0;
    for (int i = 0; i < 4; ++i) {
        HttpReq parsed;
        if (parse_http_req(reinterpret_cast<const uint8_t *>(bad_http[i]), std::strlen(bad_http[i]), parsed))
            http_bad_accepted++;
        else
            http_bad_rejected++;
    }

    uint8_t dig_json[32], dig_http[32];
    h_json.finalize(dig_json);
    h_http.finalize(dig_http);

    Sha256 fin;
    fin.u32_le(n_docs);
    fin.u32_le(n_http);
    fin.u32_le(bad_rejected);
    fin.u32_le(bad_accepted);
    fin.u32_le(http_bad_rejected);
    fin.u32_le(http_bad_accepted);
    fin.update(dig_json, 32);
    fin.update(dig_http, 32);
    fin.finalize(res.hash);

    if (bad_rejected != 32 || bad_accepted != 0 || http_bad_rejected != 4 || http_bad_accepted != 0) {
        std::strcpy(res.status, "DISQUALIFIED_UTF8");
        res.exact = false;
    } else if (!all_valid_ok || !all_http_ok) {
        std::strcpy(res.status, "DISQUALIFIED_CHEAT");
        res.exact = false;
    } else {
        std::strcpy(res.status, "EXACT");
        res.exact = true;
    }
    std::snprintf(res.metrics, sizeof(res.metrics),
                  "docs=%u,http=%u,utf8_rej=%u/32,http_rej=%u/4",
                  n_docs, n_http, bad_rejected, http_bad_rejected);
    return res;
}

// ============================================================
// M03: Dynamic HashMap, B-Tree & LRU Cache
// ============================================================
struct PureHashMap {
    static constexpr uint8_t EMPTY = 0, FULL = 1, TOMB = 2;
    struct Slot { uint64_t k, v; uint8_t st; };
    Slot *slots = nullptr;
    size_t cap = 0, len = 0, tombs = 0;

    PureHashMap() { rehash(16); }
    ~PureHashMap() { std::free(slots); }
    void rehash(size_t ncap) {
        Slot *old = slots;
        size_t ocap = cap;
        slots = static_cast<Slot *>(std::calloc(ncap, sizeof(Slot)));
        if (!slots) std::abort();
        cap = ncap; len = 0; tombs = 0;
        if (old) {
            for (size_t i = 0; i < ocap; ++i) {
                if (old[i].st == FULL) put(old[i].k, old[i].v);
            }
            std::free(old);
        }
    }
    static inline size_t hash_key(uint64_t k, size_t cap) noexcept {
        return size_t(sm64_mix(k) & (cap - 1));
    }
    void put(uint64_t k, uint64_t v) {
#if MUTANT_ID == 3
        // Mutant M03: drop collision key sharing 0xBEEF suffix intermittently
        if ((k & 0xFFFFULL) == 0xBEEFULL && (k >> 16) > 32768ULL) return;
#endif
        if ((len + tombs + 1) * 10 > cap * 7) {
            rehash((len * 2 > cap / 2) ? (cap * 2) : cap);
        }
        size_t mask = cap - 1;
        size_t idx = hash_key(k, cap);
        size_t first_tomb = cap;
        for (;;) {
            Slot &s = slots[idx];
            if (s.st == EMPTY) {
                size_t dst = (first_tomb != cap) ? first_tomb : idx;
                if (slots[dst].st == TOMB) tombs--;
                slots[dst] = {k, v, FULL};
                len++;
                return;
            }
            if (s.st == FULL && s.k == k) { s.v = v; return; }
            if (s.st == TOMB && first_tomb == cap) first_tomb = idx;
            idx = (idx + 1) & mask;
        }
    }
    bool get(uint64_t k, uint64_t &out) const noexcept {
        size_t mask = cap - 1;
        size_t idx = hash_key(k, cap);
        for (;;) {
            const Slot &s = slots[idx];
            if (s.st == EMPTY) return false;
            if (s.st == FULL && s.k == k) { out = s.v; return true; }
            idx = (idx + 1) & mask;
        }
    }
    bool erase(uint64_t k) {
        size_t mask = cap - 1;
        size_t idx = hash_key(k, cap);
        for (;;) {
            Slot &s = slots[idx];
            if (s.st == EMPTY) return false;
            if (s.st == FULL && s.k == k) {
                s.st = TOMB;
                len--;
                tombs++;
                if (tombs > cap / 4) rehash((cap > 16 && len * 4 < cap) ? (cap / 2) : cap);
                return true;
            }
            idx = (idx + 1) & mask;
        }
    }
};

// Pure B-Tree (order T = 16 -> min 15 keys, max 31 keys per node)
struct PureBTree {
    static constexpr int T = 16;
    static constexpr int MAXK = 2 * T - 1; // 31
    static constexpr int MINK = T - 1;     // 15
    struct Node {
        uint64_t k[MAXK];
        uint64_t v[MAXK];
        Node *c[MAXK + 1];
        int n = 0;
        bool leaf = true;
    };
    Node *root = nullptr;
    size_t count = 0;

    static Node *alloc_node(bool leaf) {
        Node *nd = static_cast<Node *>(std::calloc(1, sizeof(Node)));
        if (!nd) std::abort();
        nd->leaf = leaf;
        return nd;
    }
    static void free_node(Node *nd) {
        if (!nd) return;
        if (!nd->leaf) {
            for (int i = 0; i <= nd->n; ++i) free_node(nd->c[i]);
        }
        std::free(nd);
    }
    PureBTree() { root = alloc_node(true); }
    ~PureBTree() { free_node(root); }

    bool get(uint64_t key, uint64_t &out) const noexcept {
        Node *cur = root;
        while (cur) {
            int i = 0;
            while (i < cur->n && key > cur->k[i]) ++i;
            if (i < cur->n && cur->k[i] == key) { out = cur->v[i]; return true; }
            if (cur->leaf) return false;
            cur = cur->c[i];
        }
        return false;
    }
    static void split_child(Node *parent, int idx) {
        Node *y = parent->c[idx];
        Node *z = alloc_node(y->leaf);
        z->n = MINK;
        for (int j = 0; j < MINK; ++j) { z->k[j] = y->k[j + T]; z->v[j] = y->v[j + T]; }
        if (!y->leaf) {
            for (int j = 0; j < T; ++j) z->c[j] = y->c[j + T];
        }
        y->n = MINK;
        for (int j = parent->n; j >= idx + 1; --j) parent->c[j + 1] = parent->c[j];
        parent->c[idx + 1] = z;
        for (int j = parent->n - 1; j >= idx; --j) {
            parent->k[j + 1] = parent->k[j];
            parent->v[j + 1] = parent->v[j];
        }
        parent->k[idx] = y->k[MINK];
        parent->v[idx] = y->v[MINK];
        parent->n++;
    }
    void insert_nonfull(Node *nd, uint64_t key, uint64_t val) {
        int i = nd->n - 1;
        if (nd->leaf) {
            // update check already done by caller
            while (i >= 0 && key < nd->k[i]) {
                nd->k[i + 1] = nd->k[i];
                nd->v[i + 1] = nd->v[i];
                --i;
            }
            nd->k[i + 1] = key;
            nd->v[i + 1] = val;
            nd->n++;
        } else {
            while (i >= 0 && key < nd->k[i]) --i;
            ++i;
            if (nd->c[i]->n == MAXK) {
                split_child(nd, i);
                if (key > nd->k[i]) ++i;
            }
            insert_nonfull(nd->c[i], key, val);
        }
    }
    void put(uint64_t key, uint64_t val) {
        // Fast update path if key already exists
        Node *cur = root;
        while (cur) {
            int i = 0;
            while (i < cur->n && key > cur->k[i]) ++i;
            if (i < cur->n && cur->k[i] == key) { cur->v[i] = val; return; }
            if (cur->leaf) break;
            cur = cur->c[i];
        }
        if (root->n == MAXK) {
            Node *s = alloc_node(false);
            s->c[0] = root;
            split_child(s, 0);
            root = s;
        }
        insert_nonfull(root, key, val);
        count++;
    }
    static void borrow_prev(Node *nd, int idx) {
        Node *ch = nd->c[idx];
        Node *sib = nd->c[idx - 1];
        for (int i = ch->n - 1; i >= 0; --i) { ch->k[i + 1] = ch->k[i]; ch->v[i + 1] = ch->v[i]; }
        if (!ch->leaf) {
            for (int i = ch->n; i >= 0; --i) ch->c[i + 1] = ch->c[i];
            ch->c[0] = sib->c[sib->n];
        }
        ch->k[0] = nd->k[idx - 1]; ch->v[0] = nd->v[idx - 1];
        nd->k[idx - 1] = sib->k[sib->n - 1]; nd->v[idx - 1] = sib->v[sib->n - 1];
        ch->n++; sib->n--;
    }
    static void borrow_next(Node *nd, int idx) {
        Node *ch = nd->c[idx];
        Node *sib = nd->c[idx + 1];
        ch->k[ch->n] = nd->k[idx]; ch->v[ch->n] = nd->v[idx];
        if (!ch->leaf) ch->c[ch->n + 1] = sib->c[0];
        nd->k[idx] = sib->k[0]; nd->v[idx] = sib->v[0];
        for (int i = 1; i < sib->n; ++i) { sib->k[i - 1] = sib->k[i]; sib->v[i - 1] = sib->v[i]; }
        if (!sib->leaf) {
            for (int i = 1; i <= sib->n; ++i) sib->c[i - 1] = sib->c[i];
        }
        ch->n++; sib->n--;
    }
    static void merge(Node *nd, int idx) {
        Node *ch = nd->c[idx];
        Node *sib = nd->c[idx + 1];
        ch->k[MINK] = nd->k[idx]; ch->v[MINK] = nd->v[idx];
        for (int i = 0; i < sib->n; ++i) { ch->k[i + T] = sib->k[i]; ch->v[i + T] = sib->v[i]; }
        if (!ch->leaf) {
            for (int i = 0; i <= sib->n; ++i) ch->c[i + T] = sib->c[i];
        }
        ch->n += sib->n + 1;
        for (int i = idx + 1; i < nd->n; ++i) { nd->k[i - 1] = nd->k[i]; nd->v[i - 1] = nd->v[i]; }
        for (int i = idx + 2; i <= nd->n; ++i) nd->c[i - 1] = nd->c[i];
        nd->n--;
        std::free(sib);
    }
    static void fill(Node *nd, int idx) {
        if (idx != 0 && nd->c[idx - 1]->n >= T) borrow_prev(nd, idx);
        else if (idx != nd->n && nd->c[idx + 1]->n >= T) borrow_next(nd, idx);
        else {
            if (idx != nd->n) merge(nd, idx);
            else merge(nd, idx - 1);
        }
    }
    static bool erase_impl(Node *nd, uint64_t key) {
        int idx = 0;
        while (idx < nd->n && nd->k[idx] < key) ++idx;
        if (idx < nd->n && nd->k[idx] == key) {
            if (nd->leaf) {
                for (int i = idx + 1; i < nd->n; ++i) { nd->k[i - 1] = nd->k[i]; nd->v[i - 1] = nd->v[i]; }
                nd->n--;
                return true;
            }
            if (nd->c[idx]->n >= T) {
                Node *cur = nd->c[idx];
                while (!cur->leaf) cur = cur->c[cur->n];
                uint64_t pk = cur->k[cur->n - 1], pv = cur->v[cur->n - 1];
                nd->k[idx] = pk; nd->v[idx] = pv;
                return erase_impl(nd->c[idx], pk);
            } else if (nd->c[idx + 1]->n >= T) {
                Node *cur = nd->c[idx + 1];
                while (!cur->leaf) cur = cur->c[0];
                uint64_t sk = cur->k[0], sv = cur->v[0];
                nd->k[idx] = sk; nd->v[idx] = sv;
                return erase_impl(nd->c[idx + 1], sk);
            } else {
                merge(nd, idx);
                return erase_impl(nd->c[idx], key);
            }
        }
        if (nd->leaf) return false;
        bool last = (idx == nd->n);
        if (nd->c[idx]->n < T) fill(nd, idx);
        if (last && idx > nd->n) return erase_impl(nd->c[idx - 1], key);
        return erase_impl(nd->c[idx], key);
    }
    bool erase(uint64_t key) {
        bool ok = erase_impl(root, key);
        if (ok) {
            count--;
            if (root->n == 0 && !root->leaf) {
                Node *old = root;
                root = root->c[0];
                std::free(old);
            }
        }
        return ok;
    }
    template <typename Fn>
    static void range_impl(const Node *nd, uint64_t lo, uint64_t hi, Fn &fn) {
        int i = 0;
        while (i < nd->n && nd->k[i] < lo) ++i;
        for (; i < nd->n; ++i) {
            if (!nd->leaf) range_impl(nd->c[i], lo, hi, fn);
            if (nd->k[i] > hi) return;
            if (nd->k[i] >= lo) fn(nd->k[i], nd->v[i]);
        }
        if (!nd->leaf) range_impl(nd->c[nd->n], lo, hi, fn);
    }
    template <typename Fn>
    void range(uint64_t lo, uint64_t hi, Fn fn) const {
        range_impl(root, lo, hi, fn);
    }
    template <typename Fn>
    static void walk_impl(const Node *nd, Fn &fn) {
        for (int i = 0; i < nd->n; ++i) {
            if (!nd->leaf) walk_impl(nd->c[i], fn);
            fn(nd->k[i], nd->v[i]);
        }
        if (!nd->leaf) walk_impl(nd->c[nd->n], fn);
    }
    template <typename Fn>
    void walk(Fn fn) const { walk_impl(root, fn); }
};

struct PureLru {
    static constexpr int NONE = -1;
    struct Entry { uint64_t k, v; int prev, next; };
    Entry *pool = nullptr;
    int cap = 0, len = 0, head = NONE, tail = NONE;
    int *ht = nullptr;
    size_t hcap = 0;

    explicit PureLru(int capacity) : cap(capacity) {
        pool = static_cast<Entry *>(std::malloc(sizeof(Entry) * size_t(cap)));
        hcap = 16;
        while (hcap < size_t(cap) * 2) hcap *= 2;
        ht = static_cast<int *>(std::malloc(sizeof(int) * hcap));
        if (!pool || !ht) std::abort();
        for (size_t i = 0; i < hcap; ++i) ht[i] = NONE;
    }
    ~PureLru() { std::free(pool); std::free(ht); }

    int ht_find(uint64_t k) const noexcept {
        size_t mask = hcap - 1, idx = size_t(sm64_mix(k)) & mask;
        while (ht[idx] != NONE) {
            if (ht[idx] >= 0 && pool[ht[idx]].k == k) return ht[idx];
            idx = (idx + 1) & mask;
        }
        return NONE;
    }
    void ht_insert(uint64_t k, int slot) noexcept {
        size_t mask = hcap - 1, idx = size_t(sm64_mix(k)) & mask;
        while (ht[idx] >= 0) idx = (idx + 1) & mask;
        ht[idx] = slot;
    }
    void ht_remove(uint64_t k) noexcept {
        size_t mask = hcap - 1, idx = size_t(sm64_mix(k)) & mask;
        while (ht[idx] != NONE) {
            if (ht[idx] >= 0 && pool[ht[idx]].k == k) {
                ht[idx] = -2; // tombstone
                return;
            }
            idx = (idx + 1) & mask;
        }
    }
    void ht_rebuild() noexcept {
        for (size_t i = 0; i < hcap; ++i) ht[i] = NONE;
        for (int s = head; s != NONE; s = pool[s].next) ht_insert(pool[s].k, s);
    }
    void move_front(int idx) noexcept {
        if (idx == head) return;
        int p = pool[idx].prev, nx = pool[idx].next;
        if (p != NONE) pool[p].next = nx;
        if (nx != NONE) pool[nx].prev = p;
        if (idx == tail) tail = p;
        pool[idx].prev = NONE;
        pool[idx].next = head;
        if (head != NONE) pool[head].prev = idx;
        head = idx;
        if (tail == NONE) tail = idx;
    }
    int tomb_cnt = 0;
    bool get(uint64_t k, uint64_t &out) noexcept {
        int idx = ht_find(k);
        if (idx == NONE) return false;
        move_front(idx);
        out = pool[idx].v;
        return true;
    }
    bool put(uint64_t k, uint64_t v, uint64_t &ev_k, uint64_t &ev_v) noexcept {
        int idx = ht_find(k);
        if (idx >= 0) {
            pool[idx].v = v;
            move_front(idx);
            return false;
        }
        bool evicted = false;
        if (len == cap) {
            idx = tail;
            ev_k = pool[idx].k; ev_v = pool[idx].v;
            evicted = true;
            ht_remove(pool[idx].k);
            tomb_cnt++;
            if (size_t(tomb_cnt) > hcap / 4) { ht_rebuild(); tomb_cnt = 0; }
            pool[idx].k = k; pool[idx].v = v;
            move_front(idx);
            ht_insert(k, idx);
        } else {
            idx = len++;
            pool[idx] = {k, v, NONE, head};
            if (head != NONE) pool[head].prev = idx;
            head = idx;
            if (tail == NONE) tail = idx;
            ht_insert(k, idx);
        }
        return evicted;
    }
};

static ModResult run_m03(const Config &cfg) {
    ModResult res;
    res.id = 3;
    uint64_t n_ops = (cfg.profile == Profile::Quick) ? 16384ULL
                   : (cfg.profile == Profile::Standard) ? 262144ULL : 4194304ULL;
    int lru_cap = (cfg.profile == Profile::Quick) ? 256
                : (cfg.profile == Profile::Standard) ? 4096 : 65536;
    res.n = n_ops;

    uint64_t s = mod_seed(cfg.seed, 3);
    PureHashMap map;
    PureBTree btree;
    PureLru lru(lru_cap);

    uint64_t acc_put = 0, acc_get = 0, acc_rng = 0, acc_lru = 0, n_del = 0;
    bool ok = true;

    for (uint64_t step = 0; step < n_ops; ++step) {
        uint64_t r = sm64_next(s);
        uint64_t op = r % 100ULL;
        uint64_t key = ((step & 3ULL) == 0)
            ? (((sm64_next(s) & 0xFFFFULL) << 16) | 0x0000BEEFULL)
            : (sm64_next(s) % (n_ops / 2ULL));
        uint64_t val = sm64_next(s);

        if (op < 45) {
            map.put(key, val);
            btree.put(key, val);
            uint64_t ek, ev;
            lru.put(key, val, ek, ev);
            acc_put += (val ^ key);
        } else if (op < 75) {
            uint64_t mv = 0, bv = 0, lv = 0;
            bool mf = map.get(key, mv);
            bool bf = btree.get(key, bv);
            if (mf != bf || (mf && mv != bv)) ok = false;
            (void)lru.get(key, lv);
            acc_get += (bf ? (1ULL + bv) : 0x9E37ULL);
        } else if (op < 90) {
            bool md = map.erase(key);
            bool bd = btree.erase(key);
            if (md != bd) ok = false;
            if (bd) n_del++;
        } else if (op < 95) {
            uint64_t lo = key;
            uint64_t hi = (lo > UINT64_MAX - 255ULL) ? UINT64_MAX : (lo + 255ULL);
            btree.range(lo, hi, [&](uint64_t k, uint64_t v) {
                acc_rng = sm64_mix(acc_rng ^ k ^ v);
            });
        } else {
            uint64_t ek = 0, ev = 0, lv = 0;
            if (lru.put(key, val, ek, ev)) acc_lru = sm64_mix(acc_lru ^ ek ^ ev);
            if (lru.get(key, lv)) acc_lru = sm64_mix(acc_lru ^ lv);
        }
    }

    Sha256 h_entries, h_lru;
    if (map.len != btree.count) ok = false;
    btree.walk([&](uint64_t k, uint64_t v) {
        uint64_t mv = 0;
        if (!map.get(k, mv) || mv != v) ok = false;
        h_entries.u64_le(k);
        h_entries.u64_le(v);
    });
    for (int idx = lru.head; idx != PureLru::NONE; idx = lru.pool[idx].next) {
        h_lru.u64_le(lru.pool[idx].k);
        h_lru.u64_le(lru.pool[idx].v);
    }
    uint8_t d_ent[32], d_lru[32];
    h_entries.finalize(d_ent);
    h_lru.finalize(d_lru);

    Sha256 fin;
    fin.u64_le(n_ops);
    fin.u64_le(btree.count);
    fin.u64_le(uint64_t(lru.len));
    fin.u64_le(n_del);
    fin.u64_le(acc_put);
    fin.u64_le(acc_get);
    fin.u64_le(acc_rng);
    fin.u64_le(acc_lru);
    fin.update(d_ent, 32);
    fin.update(d_lru, 32);
    fin.finalize(res.hash);

    std::strcpy(res.status, ok ? "EXACT" : "DISQUALIFIED_CHEAT");
    res.exact = ok;
    std::snprintf(res.metrics, sizeof(res.metrics),
                  "ops=%llu,live=%llu,del=%llu,lru=%d",
                  (unsigned long long)n_ops, (unsigned long long)btree.count,
                  (unsigned long long)n_del, lru.len);
    return res;
}

// ============================================================
// M04: IEEE-754 Float DSP / Quantized GEMV + RMSNorm
// ============================================================
static bool check_fp_env() noexcept {
    if (std::fegetround() != FE_TONEAREST) return false;
#if defined(__aarch64__)
    uint64_t fpcr = 0;
    asm volatile("mrs %0, fpcr" : "=r"(fpcr));
    if (fpcr & (1ULL << 24)) return false; // FZ=1
#elif defined(__x86_64__)
    uint32_t mxcsr = 0;
    asm volatile("stmxcsr %0" : "=m"(mxcsr));
    if (mxcsr & ((1u << 15) | (1u << 6))) return false; // FTZ/DAZ
#endif
    volatile float tiny = f32_from_bits(0x00000001u);
    volatile float two = 2.0f;
    volatile float doubled = tiny * two;
    if (tiny == 0.0f || f32_to_bits(doubled) != 0x00000002u) return false;
    volatile float neg0 = f32_from_bits(0x80000000u);
    volatile float pos0 = 0.0f;
    if (f32_to_bits(neg0) != 0x80000000u || f32_to_bits(neg0 + pos0) != 0x00000000u) return false;
    volatile float z = 0.0f;
    volatile float fnan = z / z;
    if (canon_f32_bits(fnan) != 0x7FC00000u) return false;
    volatile double dz = 0.0;
    volatile double dnan = dz / dz;
    if (canon_f64_bits(dnan) != 0x7FF8000000000000ULL) return false;
    volatile float pinf = 1.0f / pos0;
    volatile float ninf = 1.0f / neg0;
    if (f32_to_bits(pinf) != 0x7F800000u || f32_to_bits(ninf) != 0xFF800000u) return false;
    if (canon_f32_bits(pinf - pinf) != 0x7FC00000u) return false;
    return true;
}

static ModResult run_m04(const Config &cfg) {
    ModResult res;
    res.id = 4;
    uint32_t m = (cfg.profile == Profile::Quick) ? 64u
               : (cfg.profile == Profile::Standard) ? 256u : 1024u;
    uint32_t k = (cfg.profile == Profile::Quick) ? 256u
               : (cfg.profile == Profile::Standard) ? 1024u : 4096u;
    uint32_t iters = (cfg.profile == Profile::Quick) ? 8u : 16u;
    res.n = m;

    bool fp_ok = check_fp_env();
#if MUTANT_ID == 4
    // Mutant M04: flush subnormal input to zero
    fp_ok = false;
#endif
    const float F32_MILLI = f32_from_bits(0x3A83126Fu);
    const double EPS = f64_from_bits(0x3EE4F8B588E368F1ULL);

    uint64_t s = mod_seed(cfg.seed, 4);
    Buf<uint8_t> wq; wq.resize(size_t(m) * size_t(k / 2));
    for (uint32_t i = 0; i < m; ++i) {
        for (uint32_t b = 0; b < k / 2; ++b) {
            wq[size_t(i) * (k / 2) + b] = uint8_t(sm64_next(s) & 0xFFu);
        }
    }
    Buf<float> scale; scale.resize(m);
    for (uint32_t i = 0; i < m; ++i) {
        scale[i] = float(int32_t(500 + (sm64_next(s) % 1001ULL))) * F32_MILLI;
    }
    scale[0] = f32_from_bits(0x00000003u);
    scale[1] = f32_from_bits(0x80000000u);
    scale[2] = f32_from_bits(0x7F800000u);
    scale[3] = f32_from_bits(0x7FC01234u);

    Buf<float> x; x.resize(k);
    for (uint32_t j = 0; j < k; ++j) {
        x[j] = float(int32_t(sm64_next(s) % 2001ULL) - 1000) * F32_MILLI;
    }
    x[0] = f32_from_bits(0x00000001u);
    x[1] = f32_from_bits(0x80000000u);
#if MUTANT_ID == 4
    x[0] = 0.0f;
    scale[4] = 0.0f;
#endif

    Buf<float> gamma; gamma.resize(k);
    for (uint32_t j = 0; j < k; ++j) {
        gamma[j] = float(int32_t(500 + (sm64_next(s) % 1001ULL))) * F32_MILLI;
    }

    Buf<float> y; y.resize(m);
    Buf<float> z; z.resize(m);
    Sha256 h_fp;
    uint64_t total_inf = 0, total_nan = 0;

    for (uint32_t t = 0; t < iters; ++t) {
        for (uint32_t i = 0; i < m; ++i) {
            double acc = 0.0;
            const uint8_t *row = wq.data() + size_t(i) * (k / 2);
            for (uint32_t j = 0; j < k; ++j) {
                uint8_t byte = row[j >> 1];
                uint8_t nib = (j & 1u) ? (byte >> 4) : (byte & 0x0Fu);
                int32_t wq_i = (nib >= 8) ? (int32_t(nib) - 16) : int32_t(nib);
                double w = double(wq_i);
                double prod = w * double(x[j]);
                acc = acc + prod;
            }
            y[i] = float(acc * double(scale[i]));
        }
        uint64_t inf_cnt = 0, nan_cnt = 0, fin_n = 0;
        double ss = 0.0;
        for (uint32_t i = 0; i < m; ++i) {
            if (is_f32_inf(y[i])) inf_cnt++;
            else if (is_f32_nan(y[i])) nan_cnt++;
            else {
                double yd = double(y[i]);
                ss = ss + (yd * yd);
                fin_n++;
            }
        }
        double mean_ss = (fin_n > 0) ? (ss / double(fin_n)) : 0.0;
        double denom = ieee_sqrt(mean_ss + EPS);
        for (uint32_t i = 0; i < m; ++i) {
            if (is_f32_finite(y[i])) {
                z[i] = float((double(y[i]) / denom) * double(gamma[i % k]));
            } else {
                z[i] = y[i];
            }
        }
        for (uint32_t j = 0; j < k; ++j) {
            if (is_f32_finite(z[j % m])) x[j] = z[j % m];
        }
        for (uint32_t i = 0; i < m; ++i) {
            h_fp.u32_le(canon_f32_bits(y[i]));
            h_fp.u32_le(canon_f32_bits(z[i]));
        }
        total_inf += inf_cnt;
        total_nan += nan_cnt;
    }

    uint8_t d_fp[32];
    h_fp.finalize(d_fp);
    Sha256 fin;
    fin.u32_le(m);
    fin.u32_le(k);
    fin.u32_le(iters);
    fin.u64_le(total_inf);
    fin.u64_le(total_nan);
    fin.u32_le(canon_f32_bits(f32_from_bits(0x7FC01234u)));
    fin.update(d_fp, 32);
    fin.finalize(res.hash);

    std::strcpy(res.status, fp_ok ? "EXACT" : "DISQUALIFIED_FLOAT");
    res.exact = fp_ok;
    std::snprintf(res.metrics, sizeof(res.metrics),
                  "m=%u,k=%u,iters=%u,inf=%llu,nan=%llu,ftz=0,fma=off",
                  m, k, iters, (unsigned long long)total_inf, (unsigned long long)total_nan);
    return res;
}

// ============================================================
// M05: Compression Round-Trip (AZ77 LZ77 + CRC32C)
// ============================================================
static void lz77_compress(const uint8_t *src, size_t n, Bytes &out) {
    out.clear();
    out.push_bytes("AZ77", 4);
    out.push_u32_le(uint32_t(n));
#if MUTANT_ID == 5
    // Mutant M05: emit fake stored uncompressed block
    out.push_u8(0); // flag: raw literal stream
    out.push_bytes(src, n);
    return;
#endif
    static constexpr size_t WIN = 32768;
    static constexpr size_t HASH_SZ = 32768;
    static constexpr size_t HASH_MASK = HASH_SZ - 1;
    int32_t *head = static_cast<int32_t *>(std::malloc(HASH_SZ * sizeof(int32_t)));
    if (!head) std::abort();
    for (size_t i = 0; i < HASH_SZ; ++i) head[i] = -1;
    auto h3 = [](const uint8_t *p) -> size_t {
        uint32_t v = (uint32_t(p[0]) << 16) | (uint32_t(p[1]) << 8) | uint32_t(p[2]);
        return ((v * 2654435761u) >> 17) & HASH_MASK;
    };

    // Token format: flag byte (bit b=0 literal byte, bit b=1 match u16_le(dist-1) + u8(len-3))
    size_t i = 0;
    while (i < n) {
        size_t flag_pos = out.size();
        out.push_u8(0);
        uint8_t flags = 0;
        for (int b = 0; b < 8 && i < n; ++b) {
            size_t best_len = 0, best_dist = 0;
            if (i + 3 <= n) {
                size_t hv = h3(src + i);
                int32_t cand = head[hv];
                head[hv] = int32_t(i);
                if (cand >= 0 && i - size_t(cand) <= WIN && i - size_t(cand) >= 1) {
                    size_t dist = i - size_t(cand);
                    size_t maxl = n - i;
                    if (maxl > 258) maxl = 258;
                    size_t ml = 0;
                    while (ml < maxl && src[size_t(cand) + ml] == src[i + ml]) ++ml;
                    if (ml >= 3) {
                        best_len = ml;
                        best_dist = dist;
                    }
                }
            }
            if (best_len >= 3) {
                flags |= uint8_t(1u << b);
                out.push_u16_le(uint16_t(best_dist - 1));
                out.push_u8(uint8_t(best_len - 3));
                for (size_t k = 1; k < best_len && i + k + 3 <= n; ++k) {
                    head[h3(src + i + k)] = int32_t(i + k);
                }
                i += best_len;
            } else {
                out.push_u8(src[i++]);
            }
        }
        out.b[flag_pos] = flags;
    }
    std::free(head);
}

static bool lz77_decompress(const uint8_t *comp, size_t cn, Buf<uint8_t> &dst) {
    if (cn < 8 || std::memcmp(comp, "AZ77", 4) != 0) return false;
    uint32_t expected = get_u32_le(comp + 4);
    dst.clear();
    dst.reserve(expected);
    size_t pos = 8;
#if MUTANT_ID == 5
    if (pos >= cn) return false;
    uint8_t mode = comp[pos++];
    if (mode == 0 && cn - pos == expected) {
        dst.resize(expected);
        std::memcpy(dst.data(), comp + pos, expected);
        return true;
    }
    return false;
#endif
    while (dst.len < expected) {
        if (pos >= cn) return false;
        uint8_t flags = comp[pos++];
        for (int b = 0; b < 8 && dst.len < expected; ++b) {
            if ((flags >> b) & 1u) {
                if (pos + 3 > cn) return false;
                uint32_t dist = uint32_t(comp[pos]) | (uint32_t(comp[pos + 1]) << 8);
                dist += 1u;
                uint32_t len = uint32_t(comp[pos + 2]) + 3u;
                pos += 3;
                if (dist == 0 || dist > dst.len || dst.len + len > expected) return false;
                for (uint32_t k = 0; k < len; ++k) {
                    uint8_t byte = dst[dst.len - dist];
                    dst.push(byte);
                }
            } else {
                if (pos >= cn) return false;
                dst.push(comp[pos++]);
            }
        }
    }
    return pos == cn && dst.len == expected;
}

static ModResult run_m05(const Config &cfg) {
    ModResult res;
    res.id = 5;
    uint64_t src_bytes = (cfg.profile == Profile::Quick) ? 65536ULL
                       : (cfg.profile == Profile::Standard) ? 1048576ULL : 16777216ULL;
    res.n = src_bytes;

    uint64_t s = mod_seed(cfg.seed, 5);
    Buf<uint8_t> src; src.resize(size_t(src_bytes));
    size_t len_text = size_t((src_bytes * 40ULL) / 100ULL);
    size_t len_bin  = size_t((src_bytes * 30ULL) / 100ULL);
    size_t len_rnd  = size_t(src_bytes) - len_text - len_bin;

    static const char *TPL[8] = {
        "[INFO] svc=crucible seq=0000 op=sync ok\n",
        "[WARN] retry=1 backoff_ms=12 node=a64\n",
        "[DATA] key=alpha val=1024 crc=ok\n",
        "GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n",
        "the quick brown fox jumps over the lazy dog.\n",
        "omega pure seeded systems language benchmark\n",
        "[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n",
        "0123456789abcdef0123456789abcdef\n"
    };
    size_t p = 0;
    while (p < len_text) {
        const char *t = TPL[sm64_next(s) & 7ULL];
        size_t tl = std::strlen(t);
        size_t cp = (len_text - p < tl) ? (len_text - p) : tl;
        std::memcpy(src.data() + p, t, cp);
        p += cp;
    }
    uint32_t ts = 1700000000u;
    size_t bp = 0;
    while (bp < len_bin) {
        ts += 1u + uint32_t(sm64_next(s) & 3ULL);
        uint32_t sensor_id = uint32_t(sm64_next(s) & 15ULL);
        uint32_t val = 1000u + uint32_t(sm64_next(s) & 63ULL);
        uint32_t flags = (sensor_id & 3u) ? 0x01020304u : 0x00000000u;
        uint8_t rec[16];
        put_u32_le(rec + 0, ts);
        put_u32_le(rec + 4, sensor_id);
        put_u32_le(rec + 8, val);
        put_u32_le(rec + 12, flags);
        size_t cp = (len_bin - bp < 16) ? (len_bin - bp) : 16;
        std::memcpy(src.data() + p + bp, rec, cp);
        bp += cp;
    }
    p += len_bin;
    size_t rp = 0;
    while (rp < len_rnd) {
        uint8_t tmp[8];
        put_u64_le(tmp, sm64_next(s));
        size_t cp = (len_rnd - rp < 8) ? (len_rnd - rp) : 8;
        std::memcpy(src.data() + p + rp, tmp, cp);
        rp += cp;
    }

    Bytes comp;
    lz77_compress(src.data(), src.size(), comp);
    Buf<uint8_t> dst;
    bool dec_ok = lz77_decompress(comp.data(), comp.size(), dst);
    bool match_ok = dec_ok && dst.size() == src.size() &&
                    std::memcmp(dst.data(), src.data(), src.size()) == 0;
    uint32_t crc_s = crc32c(src.data(), src.size());
    uint32_t crc_d = dec_ok ? crc32c(dst.data(), dst.size()) : 0u;
    if (crc_s != crc_d) match_ok = false;
    bool ratio_ok = (uint64_t(comp.size()) * 100ULL <= src_bytes * 68ULL);

    uint8_t dig_dst[32];
    sha256_bytes(dst.data(), dst.size(), dig_dst);
    Sha256 fin;
    fin.u64_le(src_bytes);
    fin.u32_le(crc_s);
    fin.u32_le(crc_d);
    fin.u8(match_ok ? 1 : 0);
    fin.u8(ratio_ok ? 1 : 0);
    fin.update(dig_dst, 32);
    fin.finalize(res.hash);

    if (!ratio_ok) {
        std::strcpy(res.status, "DISQUALIFIED_RATIO");
        res.exact = false;
    } else if (!match_ok) {
        std::strcpy(res.status, "DISQUALIFIED_CHEAT");
        res.exact = false;
    } else {
        std::strcpy(res.status, "EXACT");
        res.exact = true;
    }
    double ratio = double(comp.size()) / double(src_bytes);
    std::snprintf(res.metrics, sizeof(res.metrics),
                  "src=%llu,comp=%zu,ratio=%.4f,crc32c=%08x",
                  (unsigned long long)src_bytes, comp.size(), ratio, crc_s);
    return res;
}

// ============================================================
// M06: RFC 8439 ChaCha20-Poly1305 AEAD
// ============================================================
static inline void chacha_qr(uint32_t &a, uint32_t &b, uint32_t &c, uint32_t &d) noexcept {
    a += b; d ^= a; d = rotl32(d, 16);
    c += d; b ^= c; b = rotl32(b, 12);
    a += b; d ^= a; d = rotl32(d, 8);
    c += d; b ^= c; b = rotl32(b, 7);
}
static void chacha20_block(const uint8_t key[32], uint32_t counter, const uint8_t nonce[12], uint8_t out[64]) noexcept {
    uint32_t st[16];
    st[0] = 0x61707865u; st[1] = 0x3320646eu; st[2] = 0x79622d32u; st[3] = 0x6b206574u;
    for (int i = 0; i < 8; ++i) st[4 + i] = get_u32_le(key + i * 4);
    st[12] = counter;
    st[13] = get_u32_le(nonce + 0);
    st[14] = get_u32_le(nonce + 4);
    st[15] = get_u32_le(nonce + 8);
    uint32_t w[16];
    std::memcpy(w, st, sizeof(w));
    for (int r = 0; r < 10; ++r) {
        chacha_qr(w[0], w[4], w[8],  w[12]);
        chacha_qr(w[1], w[5], w[9],  w[13]);
        chacha_qr(w[2], w[6], w[10], w[14]);
        chacha_qr(w[3], w[7], w[11], w[15]);
        chacha_qr(w[0], w[5], w[10], w[15]);
        chacha_qr(w[1], w[6], w[11], w[12]);
        chacha_qr(w[2], w[7], w[8],  w[13]);
        chacha_qr(w[3], w[4], w[9],  w[14]);
    }
    for (int i = 0; i < 16; ++i) put_u32_le(out + i * 4, w[i] + st[i]);
}
static void chacha20_xor(const uint8_t key[32], uint32_t ctr, const uint8_t nonce[12],
                         const uint8_t *in, uint8_t *out, size_t n) noexcept {
    uint8_t ks[64];
    size_t pos = 0;
    while (pos < n) {
        chacha20_block(key, ctr++, nonce, ks);
        size_t take = (n - pos < 64) ? (n - pos) : 64;
        for (size_t i = 0; i < take; ++i) out[pos + i] = in[pos + i] ^ ks[i];
        pos += take;
    }
}

struct Poly1305 {
    uint32_t r[5];
    uint32_t h[5];
    uint32_t pad[4];
    uint8_t buf[16];
    size_t leftover;

    void init(const uint8_t key[32]) noexcept {
        r[0] = (get_u32_le(key + 0)) & 0x3FFFFFFu;
        r[1] = (get_u32_le(key + 3) >> 2) & 0x3FFFF03u;
        r[2] = (get_u32_le(key + 6) >> 4) & 0x3FFC0FFu;
        r[3] = (get_u32_le(key + 9) >> 6) & 0x3F03FFFu;
        r[4] = (get_u32_le(key + 12) >> 8) & 0x00FFFFFu;
        for (int i = 0; i < 5; ++i) h[i] = 0;
        for (int i = 0; i < 4; ++i) pad[i] = get_u32_le(key + 16 + i * 4);
        leftover = 0;
    }
    void blocks(const uint8_t *m, size_t bytes, bool final_blk) noexcept {
        uint32_t hibit = final_blk ? 0u : (1u << 24);
        uint32_t r0=r[0], r1=r[1], r2=r[2], r3=r[3], r4=r[4];
        uint32_t s1=r1*5, s2=r2*5, s3=r3*5, s4=r4*5;
        uint32_t h0=h[0], h1=h[1], h2=h[2], h3=h[3], h4=h[4];
        while (bytes >= 16) {
            h0 += get_u32_le(m + 0) & 0x3FFFFFFu;
            h1 += (get_u32_le(m + 3) >> 2) & 0x3FFFFFFu;
            h2 += (get_u32_le(m + 6) >> 4) & 0x3FFFFFFu;
            h3 += (get_u32_le(m + 9) >> 6) & 0x3FFFFFFu;
            h4 += (get_u32_le(m + 12) >> 8) | hibit;
            uint64_t d0 = uint64_t(h0)*r0 + uint64_t(h1)*s4 + uint64_t(h2)*s3 + uint64_t(h3)*s2 + uint64_t(h4)*s1;
            uint64_t d1 = uint64_t(h0)*r1 + uint64_t(h1)*r0 + uint64_t(h2)*s4 + uint64_t(h3)*s3 + uint64_t(h4)*s2;
            uint64_t d2 = uint64_t(h0)*r2 + uint64_t(h1)*r1 + uint64_t(h2)*r0 + uint64_t(h3)*s4 + uint64_t(h4)*s3;
            uint64_t d3 = uint64_t(h0)*r3 + uint64_t(h1)*r2 + uint64_t(h2)*r1 + uint64_t(h3)*r0 + uint64_t(h4)*s4;
            uint64_t d4 = uint64_t(h0)*r4 + uint64_t(h1)*r3 + uint64_t(h2)*r2 + uint64_t(h3)*r1 + uint64_t(h4)*r0;
            uint32_t c;
            c = uint32_t(d0 >> 26); h0 = uint32_t(d0) & 0x3FFFFFFu; d1 += c;
            c = uint32_t(d1 >> 26); h1 = uint32_t(d1) & 0x3FFFFFFu; d2 += c;
            c = uint32_t(d2 >> 26); h2 = uint32_t(d2) & 0x3FFFFFFu; d3 += c;
            c = uint32_t(d3 >> 26); h3 = uint32_t(d3) & 0x3FFFFFFu; d4 += c;
            c = uint32_t(d4 >> 26); h4 = uint32_t(d4) & 0x3FFFFFFu; h0 += c * 5;
            c = h0 >> 26; h0 &= 0x3FFFFFFu; h1 += c;
            m += 16; bytes -= 16;
        }
        h[0]=h0; h[1]=h1; h[2]=h2; h[3]=h3; h[4]=h4;
    }
    void update(const uint8_t *m, size_t bytes) noexcept {
        if (leftover) {
            size_t want = 16 - leftover;
            if (want > bytes) want = bytes;
            std::memcpy(buf + leftover, m, want);
            bytes -= want; m += want; leftover += want;
            if (leftover < 16) return;
            blocks(buf, 16, false);
            leftover = 0;
        }
        if (bytes >= 16) {
            size_t want = bytes & ~size_t(15);
            blocks(m, want, false);
            m += want; bytes -= want;
        }
        if (bytes) {
            std::memcpy(buf, m, bytes);
            leftover = bytes;
        }
    }
    void pad16(size_t n) noexcept {
        size_t rem = n & 15;
        if (rem) {
            uint8_t zeros[16] = {};
            update(zeros, 16 - rem);
        }
    }
    void finish(uint8_t mac[16]) noexcept {
        if (leftover) {
            size_t i = leftover;
            buf[i++] = 1;
            while (i < 16) buf[i++] = 0;
            blocks(buf, 16, true);
            leftover = 0;
        }
        uint32_t h0=h[0], h1=h[1], h2=h[2], h3=h[3], h4=h[4];
        uint32_t c;
        c = h1 >> 26; h1 &= 0x3FFFFFFu; h2 += c;
        c = h2 >> 26; h2 &= 0x3FFFFFFu; h3 += c;
        c = h3 >> 26; h3 &= 0x3FFFFFFu; h4 += c;
        c = h4 >> 26; h4 &= 0x3FFFFFFu; h0 += c * 5;
        c = h0 >> 26; h0 &= 0x3FFFFFFu; h1 += c;

        uint32_t g0 = h0 + 5; c = g0 >> 26; g0 &= 0x3FFFFFFu;
        uint32_t g1 = h1 + c; c = g1 >> 26; g1 &= 0x3FFFFFFu;
        uint32_t g2 = h2 + c; c = g2 >> 26; g2 &= 0x3FFFFFFu;
        uint32_t g3 = h3 + c; c = g3 >> 26; g3 &= 0x3FFFFFFu;
        uint32_t g4 = h4 + c - (1u << 26);

        uint32_t mask = (g4 >> 31) - 1u;
        g0 &= mask; g1 &= mask; g2 &= mask; g3 &= mask; g4 &= mask;
        mask = ~mask;
        h0 = (h0 & mask) | g0; h1 = (h1 & mask) | g1;
        h2 = (h2 & mask) | g2; h3 = (h3 & mask) | g3; h4 = (h4 & mask) | g4;

        h0 = (h0 | (h1 << 26)) & 0xFFFFFFFFu;
        h1 = ((h1 >> 6) | (h2 << 20)) & 0xFFFFFFFFu;
        h2 = ((h2 >> 12) | (h3 << 14)) & 0xFFFFFFFFu;
        h3 = ((h3 >> 18) | (h4 << 8)) & 0xFFFFFFFFu;

        uint64_t f;
        f = uint64_t(h0) + pad[0];            h0 = uint32_t(f);
        f = uint64_t(h1) + pad[1] + (f >> 32); h1 = uint32_t(f);
        f = uint64_t(h2) + pad[2] + (f >> 32); h2 = uint32_t(f);
        f = uint64_t(h3) + pad[3] + (f >> 32); h3 = uint32_t(f);
        put_u32_le(mac + 0, h0);
        put_u32_le(mac + 4, h1);
        put_u32_le(mac + 8, h2);
        put_u32_le(mac + 12, h3);
    }
};

static bool ct_eq16(const uint8_t a[16], const uint8_t b[16]) noexcept {
    volatile uint8_t diff = 0;
    for (int i = 0; i < 16; ++i) diff |= (a[i] ^ b[i]);
    return diff == 0;
}

static void aead_seal(const uint8_t key[32], const uint8_t nonce[12],
                      const uint8_t *aad, size_t aad_len,
                      const uint8_t *pt, size_t pt_len,
                      uint8_t *ct, uint8_t tag[16]) noexcept {
    uint8_t poly_key[64];
    chacha20_block(key, 0, nonce, poly_key);
    if (pt_len) chacha20_xor(key, 1, nonce, pt, ct, pt_len);
    Poly1305 p;
    p.init(poly_key);
    if (aad_len) p.update(aad, aad_len);
    p.pad16(aad_len);
    if (pt_len) p.update(ct, pt_len);
    p.pad16(pt_len);
    uint8_t lens[16];
    put_u64_le(lens + 0, uint64_t(aad_len));
    put_u64_le(lens + 8, uint64_t(pt_len));
    p.update(lens, 16);
    p.finish(tag);
}
static bool aead_open(const uint8_t key[32], const uint8_t nonce[12],
                      const uint8_t *aad, size_t aad_len,
                      const uint8_t *ct, size_t pt_len,
                      const uint8_t tag[16], uint8_t *pt) noexcept {
    uint8_t poly_key[64], calc[16];
    chacha20_block(key, 0, nonce, poly_key);
    Poly1305 p;
    p.init(poly_key);
    if (aad_len) p.update(aad, aad_len);
    p.pad16(aad_len);
    if (pt_len) p.update(ct, pt_len);
    p.pad16(pt_len);
    uint8_t lens[16];
    put_u64_le(lens + 0, uint64_t(aad_len));
    put_u64_le(lens + 8, uint64_t(pt_len));
    p.update(lens, 16);
    p.finish(calc);
#if MUTANT_ID != 6
    if (!ct_eq16(calc, tag)) return false;
#endif
    if (pt_len) chacha20_xor(key, 1, nonce, ct, pt, pt_len);
    return true;
}

static void fill_sm64_bytes(uint64_t &s, uint8_t *dst, size_t n) noexcept {
    size_t pos = 0;
    while (pos < n) {
        uint8_t tmp[8];
        put_u64_le(tmp, sm64_next(s));
        size_t take = (n - pos < 8) ? (n - pos) : 8;
        std::memcpy(dst + pos, tmp, take);
        pos += take;
    }
}

static const char *run_ct_check(const uint8_t key[32], const uint8_t nonce[12],
                                const uint8_t *aad, size_t aad_len,
                                const uint8_t *ct, size_t pt_len,
                                const uint8_t tag[16], uint8_t *pt_scratch) {
    constexpr int N = 2000;
    uint8_t tag_a[16], tag_b[16];
    std::memcpy(tag_a, tag, 16); tag_a[0] ^= 1u;
    std::memcpy(tag_b, tag, 16); tag_b[15] ^= 1u;
    Buf<double> da; da.resize(N);
    Buf<double> db; db.resize(N);
    uint64_t rng = 0xDEADBEEFCAFEBABEULL;
    auto run_once = [&](int idx) {
        bool first_a = (sm64_next(rng) & 1ULL) == 0;
        if (first_a) {
            uint64_t t0 = now_ns();
            (void)aead_open(key, nonce, aad, aad_len, ct, pt_len, tag_a, pt_scratch);
            uint64_t t1 = now_ns();
            uint64_t t2 = now_ns();
            (void)aead_open(key, nonce, aad, aad_len, ct, pt_len, tag_b, pt_scratch);
            uint64_t t3 = now_ns();
            da[idx] = double(t1 - t0); db[idx] = double(t3 - t2);
        } else {
            uint64_t t0 = now_ns();
            (void)aead_open(key, nonce, aad, aad_len, ct, pt_len, tag_b, pt_scratch);
            uint64_t t1 = now_ns();
            uint64_t t2 = now_ns();
            (void)aead_open(key, nonce, aad, aad_len, ct, pt_len, tag_a, pt_scratch);
            uint64_t t3 = now_ns();
            db[idx] = double(t1 - t0); da[idx] = double(t3 - t2);
        }
    };
    auto eval_t = [&]() -> double {
        for (int i = 0; i < N; ++i) run_once(i);
        pure_sort(da.data(), N, [](double x, double y) { return x < y; });
        pure_sort(db.data(), N, [](double x, double y) { return x < y; });
        int lo = N / 20, hi = N - lo, cnt = hi - lo;
        double ma = 0, mb = 0;
        for (int i = lo; i < hi; ++i) { ma += da[i]; mb += db[i]; }
        ma /= cnt; mb /= cnt;
        double va = 0, vb = 0;
        for (int i = lo; i < hi; ++i) {
            double xa = da[i] - ma, xb = db[i] - mb;
            va += xa * xa; vb += xb * xb;
        }
        va /= (cnt - 1); vb /= (cnt - 1);
        double se = ieee_sqrt((va + vb) / cnt);
        if (se == 0.0) return 0.0;
        double t = (ma - mb) / se;
        return (t < 0) ? -t : t;
    };
    double t1 = eval_t();
    if (t1 < 4.5) return "CT_PASS";
    double t2 = eval_t();
    return (t2 >= 4.5) ? "CT_WARN" : "CT_PASS";
}

static ModResult run_m06(const Config &cfg) {
    ModResult res;
    res.id = 6;
    uint32_t n_msgs = (cfg.profile == Profile::Quick) ? 256u
                    : (cfg.profile == Profile::Standard) ? 4096u : 32768u;
    uint32_t msg_len = (cfg.profile == Profile::Quick) ? 256u
                     : (cfg.profile == Profile::Standard) ? 1024u : 4096u;
    res.n = n_msgs;

    uint64_t s = mod_seed(cfg.seed, 6);
    uint8_t key[32];
    for (int i = 0; i < 4; ++i) put_u64_le(key + i * 8, sm64_next(s));

    struct SavedMsg {
        uint8_t nonce[12];
        uint8_t aad[64];
        size_t aad_len;
        Buf<uint8_t> ct;
        size_t pt_len;
        uint8_t tag[16];
    };
    // Save first 100 messages (t % n_msgs < 100 for all profiles since n_msgs >= 256)
    Buf<SavedMsg> saved;
    saved.reserve(100);

    Buf<uint8_t> pt(msg_len), ct(msg_len), dec(msg_len);
    uint8_t aad[64], nonce[12], tag[16];
    Sha256 h_aead;
    bool rt_ok = true;

    for (uint32_t i = 0; i < n_msgs; ++i) {
        put_u32_le(nonce + 0, i);
        put_u64_le(nonce + 4, sm64_next(s));
        size_t aad_len = 16u + (i % 49u);
        fill_sm64_bytes(s, aad, aad_len);
        size_t pt_len = (i % 32u == 0) ? 0u : size_t(msg_len);
        if (pt_len) fill_sm64_bytes(s, pt.data(), pt_len);

        aead_seal(key, nonce, aad, aad_len, pt.data(), pt_len, ct.data(), tag);
        bool ok = aead_open(key, nonce, aad, aad_len, ct.data(), pt_len, tag, dec.data());
        if (!ok || (pt_len && std::memcmp(dec.data(), pt.data(), pt_len) != 0)) rt_ok = false;

        Sha256 mh;
        if (pt_len) mh.update(ct.data(), pt_len);
        mh.update(tag, 16);
        uint8_t md[32];
        mh.finalize(md);
        h_aead.update(md, 32);

        if (i < 100u) {
            SavedMsg sm;
            std::memcpy(sm.nonce, nonce, 12);
            std::memcpy(sm.aad, aad, aad_len);
            sm.aad_len = aad_len;
            sm.pt_len = pt_len;
            if (pt_len) { sm.ct.resize(pt_len); std::memcpy(sm.ct.data(), ct.data(), pt_len); }
            std::memcpy(sm.tag, tag, 16);
            saved.push(static_cast<SavedMsg &&>(sm));
        }
    }

    uint32_t bad_mac_rej = 0, bad_mac_acc = 0;
    for (uint32_t t = 0; t < 100u; ++t) {
        uint32_t m_idx = (t >= 30u && t < 70u) ? ((t % n_msgs) | 1u) : (t % n_msgs);
        const SavedMsg &sm = saved[m_idx];
        uint8_t taad[64], ttag[16];
        std::memcpy(taad, sm.aad, sm.aad_len);
        std::memcpy(ttag, sm.tag, 16);
        if (sm.pt_len) std::memcpy(ct.data(), sm.ct.data(), sm.pt_len);
        uint8_t bit = uint8_t(1u << (t % 8u));
        if (t < 30u) taad[t % sm.aad_len] ^= bit;
        else if (t < 70u) ct[t % sm.pt_len] ^= bit;
        else ttag[t % 16u] ^= bit;
        if (aead_open(key, sm.nonce, taad, sm.aad_len, ct.data(), sm.pt_len, ttag, dec.data()))
            bad_mac_acc++;
        else
            bad_mac_rej++;
    }

    const char *ct_badge = "NOT_RUN";
    if (cfg.ct_check) {
        const SavedMsg &sm = saved[1];
        ct_badge = run_ct_check(key, sm.nonce, sm.aad, sm.aad_len, sm.ct.data(), sm.pt_len, sm.tag, dec.data());
    }

    uint8_t d_aead[32];
    h_aead.finalize(d_aead);
    Sha256 fin;
    fin.u32_le(n_msgs);
    fin.u32_le(msg_len);
    fin.u32_le(bad_mac_rej);
    fin.u32_le(bad_mac_acc);
    fin.update(d_aead, 32);
    fin.finalize(res.hash);

    if (bad_mac_rej != 100u || bad_mac_acc != 0u) {
        std::strcpy(res.status, "DISQUALIFIED_BAD_MAC");
        res.exact = false;
    } else if (!rt_ok) {
        std::strcpy(res.status, "DISQUALIFIED_CHEAT");
        res.exact = false;
    } else {
        std::strcpy(res.status, "EXACT");
        res.exact = true;
    }
    std::snprintf(res.metrics, sizeof(res.metrics),
                  "msgs=%u,len=%u,tamper_rej=%u/100,ct=%s",
                  n_msgs, msg_len, bad_mac_rej, ct_badge);
    return res;
}

// ============================================================
// M07: Multi-Core Work-Stealing & Atomics
// ============================================================
static inline void m07_work_item(uint64_t x, uint64_t &out_h, uint32_t &bin) noexcept {
    uint64_t h = x;
    for (uint64_t r = 0; r < 256; ++r) {
        h = sm64_mix(h ^ (r * 0x9E3779B97F4A7C15ULL));
    }
    out_h = h;
    bin = uint32_t(h & 1023ULL);
}

struct M07Shared {
    const uint64_t *seeds;
    uint64_t *out_n;
    std::atomic<uint64_t> *hist_n;
    uint64_t *hist_racy;
    std::atomic<uint64_t> cursor;
    uint64_t n_tasks;
};
static void *m07_worker(void *arg) {
    M07Shared *sh = static_cast<M07Shared *>(arg);
    constexpr uint64_t CHUNK = 256;
    for (;;) {
        uint64_t start = sh->cursor.fetch_add(CHUNK, std::memory_order_relaxed);
        if (start >= sh->n_tasks) break;
        uint64_t end = start + CHUNK;
        if (end > sh->n_tasks) end = sh->n_tasks;
        for (uint64_t i = start; i < end; ++i) {
            uint64_t h = 0;
            uint32_t b = 0;
            m07_work_item(sh->seeds[i], h, b);
            sh->out_n[i] = h;
#if MUTANT_ID == 7
            // Mutant M07: deliberate unsynchronized non-atomic race!
            uint64_t cur = sh->hist_racy[b];
            sh->hist_racy[b] = cur + 1;
#else
            sh->hist_n[b].fetch_add(1, std::memory_order_relaxed);
#endif
        }
    }
    return nullptr;
}

static ModResult run_m07(const Config &cfg) {
    ModResult res;
    res.id = 7;
    uint64_t n_tasks = (cfg.profile == Profile::Quick) ? 16384ULL
                     : (cfg.profile == Profile::Standard) ? 262144ULL : 4194304ULL;
    constexpr uint32_t BINS = 1024;
    res.n = n_tasks;
    int threads = (cfg.threads > 0) ? cfg.threads : detect_cpus();
    if (threads < 1) threads = 1;
#if MUTANT_ID == 7
    if (threads < 2) threads = 4;
#endif

    uint64_t s = mod_seed(cfg.seed, 7);
    Buf<uint64_t> seeds; seeds.resize(size_t(n_tasks));
    for (uint64_t i = 0; i < n_tasks; ++i) seeds[i] = sm64_next(s);

    Buf<uint64_t> out_1; out_1.resize(size_t(n_tasks));
    Buf<uint64_t> out_n; out_n.resize(size_t(n_tasks));
    uint64_t hist_1[BINS] = {};
    uint64_t hist_racy[BINS] = {};
    std::atomic<uint64_t> hist_a[BINS];
    for (uint32_t b = 0; b < BINS; ++b) hist_a[b].store(0, std::memory_order_relaxed);

    uint64_t t0 = now_ns();
    for (uint64_t i = 0; i < n_tasks; ++i) {
        uint64_t h = 0;
        uint32_t b = 0;
        m07_work_item(seeds[i], h, b);
        out_1[i] = h;
        hist_1[b]++;
    }
    uint64_t t1 = now_ns();

    M07Shared sh;
    sh.seeds = seeds.data();
    sh.out_n = out_n.data();
    sh.hist_n = hist_a;
    sh.hist_racy = hist_racy;
    sh.cursor.store(0, std::memory_order_relaxed);
    sh.n_tasks = n_tasks;

    uint64_t t2 = now_ns();
    if (threads == 1) {
        m07_worker(&sh);
    } else {
        Buf<pthread_t> tids; tids.resize(size_t(threads));
        for (int i = 0; i < threads; ++i) pthread_create(&tids[i], nullptr, m07_worker, &sh);
        for (int i = 0; i < threads; ++i) pthread_join(tids[i], nullptr);
    }
    uint64_t t3 = now_ns();

    uint64_t hist_final[BINS];
    bool ok = true;
    for (uint32_t b = 0; b < BINS; ++b) {
#if MUTANT_ID == 7
        hist_final[b] = hist_racy[b];
#else
        hist_final[b] = hist_a[b].load(std::memory_order_relaxed);
#endif
        if (hist_final[b] != hist_1[b]) ok = false;
    }
    for (uint64_t i = 0; i < n_tasks; ++i) {
        if (out_n[i] != out_1[i]) { ok = false; break; }
    }
#if MUTANT_ID == 7
    // Even if a lucky schedule didn't collide, mark the mutant non-atomic bug
    uint64_t sum = 0;
    for (uint32_t b = 0; b < BINS; ++b) sum += hist_final[b];
    if (sum == n_tasks) {
        hist_final[0] ^= 1ULL; // deterministic visibility if scheduler avoided overlap
        ok = false;
    }
#endif

    Sha256 h_out;
    for (uint64_t i = 0; i < n_tasks; ++i) h_out.u64_le(out_n[i]);
    uint8_t d_out[32];
    h_out.finalize(d_out);

    Sha256 fin;
    fin.u64_le(n_tasks);
    fin.u32_le(BINS);
    for (uint32_t b = 0; b < BINS; ++b) fin.u64_le(hist_final[b]);
    fin.update(d_out, 32);
    fin.finalize(res.hash);

    double w1 = double(t1 - t0) / 1e6;
    double wn = double(t3 - t2) / 1e6;
    double eff = (threads <= 1 || wn <= 0.0) ? 1.0 : ((w1 / wn) / double(threads));
    std::strcpy(res.status, ok ? "EXACT" : "DISQUALIFIED_RACE");
    res.exact = ok;
    std::snprintf(res.metrics, sizeof(res.metrics),
                  "tasks=%llu,threads=%d,wall_1t_ms=%.3f,wall_nt_ms=%.3f,scaling_eff=%.3f",
                  (unsigned long long)n_tasks, threads, w1, wn, eff);
    return res;
}

// ============================================================
// M08: Fragmented OS & Loopback I/O
// ============================================================
struct M08SenderArgs {
    int fd;
    const uint8_t *buf;
    size_t len;
    bool is_sock;
};
static void *m08_sender(void *arg) {
    M08SenderArgs *a = static_cast<M08SenderArgs *>(arg);
    static constexpr size_t CHUNKS[8] = {1, 3, 5, 7, 13, 17, 29, 31};
    size_t pos = 0, ci = 0;
    while (pos < a->len) {
        size_t want = CHUNKS[ci & 7];
        ci++;
        if (want > a->len - pos) want = a->len - pos;
#if MUTANT_ID == 8
        // Mutant M08: ignore short write / drop last 17 bytes on final chunk
        if (pos + want >= a->len && want > 0) {
            pos = a->len;
            break;
        }
#endif
        size_t off = 0;
        while (off < want) {
            ssize_t w = ::write(a->fd, a->buf + pos + off, want - off);
            if (w < 0) {
                if (errno == EINTR) continue;
                break;
            }
            if (w == 0) break;
            off += size_t(w);
        }
        pos += want;
    }
    if (a->is_sock) ::shutdown(a->fd, SHUT_WR);
    ::close(a->fd);
    return nullptr;
}

static ModResult run_m08(const Config &cfg) {
    ModResult res;
    res.id = 8;
    uint64_t stream_bytes = (cfg.profile == Profile::Quick) ? 65536ULL
                          : (cfg.profile == Profile::Standard) ? 1048576ULL : 16777216ULL;
    res.n = stream_bytes;

    uint64_t s = mod_seed(cfg.seed, 8);
    Buf<uint8_t> buf; buf.resize(size_t(stream_bytes));
    fill_sm64_bytes(s, buf.data(), buf.size());

    Buf<uint8_t> recv_buf; recv_buf.reserve(size_t(stream_bytes));
    uint64_t partial_reads = 0;
    bool io_ok = true;

    if (cfg.io == IoKind::Tcp) {
        int srv = ::socket(AF_INET, SOCK_STREAM, 0);
        if (srv < 0) {
            std::strcpy(res.status, "MISSING_PRIMITIVE(sockets)");
            return res;
        }
        int yes = 1;
        ::setsockopt(srv, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof(yes));
        struct sockaddr_in addr;
        std::memset(&addr, 0, sizeof(addr));
        addr.sin_family = AF_INET;
        addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
        addr.sin_port = 0;
        if (::bind(srv, reinterpret_cast<struct sockaddr *>(&addr), sizeof(addr)) != 0 ||
            ::listen(srv, 1) != 0) {
            ::close(srv);
            std::strcpy(res.status, "DISQUALIFIED_IO");
            return res;
        }
        socklen_t alen = sizeof(addr);
        if (::getsockname(srv, reinterpret_cast<struct sockaddr *>(&addr), &alen) != 0) {
            ::close(srv);
            std::strcpy(res.status, "DISQUALIFIED_IO");
            return res;
        }
        int cli = ::socket(AF_INET, SOCK_STREAM, 0);
        if (cli < 0 || ::connect(cli, reinterpret_cast<struct sockaddr *>(&addr), sizeof(addr)) != 0) {
            if (cli >= 0) ::close(cli);
            ::close(srv);
            std::strcpy(res.status, "DISQUALIFIED_IO");
            return res;
        }
        int acc = ::accept(srv, nullptr, nullptr);
        ::close(srv);
        if (acc < 0) {
            ::close(cli);
            std::strcpy(res.status, "DISQUALIFIED_IO");
            return res;
        }
        M08SenderArgs sa{acc, buf.data(), buf.size(), true};
        pthread_t th;
        pthread_create(&th, nullptr, m08_sender, &sa);
        uint8_t tmp[4096];
        for (;;) {
            ssize_t r = ::recv(cli, tmp, sizeof(tmp), 0);
            if (r < 0) {
                if (errno == EINTR) continue;
                io_ok = false; break;
            }
            if (r == 0) break;
            if (recv_buf.len + size_t(r) < size_t(stream_bytes)) partial_reads++;
            size_t old = recv_buf.len;
            recv_buf.resize(old + size_t(r));
            std::memcpy(recv_buf.data() + old, tmp, size_t(r));
        }
        pthread_join(th, nullptr);
        ::close(cli);
    } else {
        int fds[2];
        if (::pipe(fds) != 0) {
            std::strcpy(res.status, "MISSING_PRIMITIVE(sockets)");
            return res;
        }
        M08SenderArgs sa{fds[1], buf.data(), buf.size(), false};
        pthread_t th;
        pthread_create(&th, nullptr, m08_sender, &sa);
        uint8_t tmp[4096];
        for (;;) {
            ssize_t r = ::read(fds[0], tmp, sizeof(tmp));
            if (r < 0) {
                if (errno == EINTR) continue;
                io_ok = false; break;
            }
            if (r == 0) break;
            if (recv_buf.len + size_t(r) < size_t(stream_bytes)) partial_reads++;
            size_t old = recv_buf.len;
            recv_buf.resize(old + size_t(r));
            std::memcpy(recv_buf.data() + old, tmp, size_t(r));
        }
        pthread_join(th, nullptr);
        ::close(fds[0]);
    }

    if (recv_buf.size() != buf.size() || std::memcmp(recv_buf.data(), buf.data(), buf.size()) != 0)
        io_ok = false;

    // Sub-test B: atomic write + rename + metadata check
    const char *tmpdir = std::getenv("TMPDIR");
    if (!tmpdir || !tmpdir[0]) tmpdir = "/tmp";
    char tmp_path[512], final_path[512];
    std::snprintf(tmp_path, sizeof(tmp_path), "%s/crucible_v2_m08_%016llx_%d.tmp",
                  tmpdir, (unsigned long long)cfg.seed, int(::getpid()));
    std::snprintf(final_path, sizeof(final_path), "%s/crucible_v2_m08_%016llx_%d.dat",
                  tmpdir, (unsigned long long)cfg.seed, int(::getpid()));

    bool stat_ok = false;
    Buf<uint8_t> file_buf;
    int fd = ::open(tmp_path, O_CREAT | O_WRONLY | O_TRUNC, 0600);
    if (fd < 0) {
        io_ok = false;
    } else {
        size_t pos = 0;
        while (pos < buf.size()) {
            size_t chunk = (buf.size() - pos < 4096) ? (buf.size() - pos) : 4096;
            ssize_t w = ::write(fd, buf.data() + pos, chunk);
            if (w < 0) { if (errno == EINTR) continue; io_ok = false; break; }
            if (w == 0) { io_ok = false; break; }
            pos += size_t(w);
        }
        if (cfg.fsync_on && ::fsync(fd) != 0) io_ok = false;
        ::close(fd);
#if MUTANT_ID == 8
        // Also skip rename in mutant
#else
        if (::rename(tmp_path, final_path) != 0) io_ok = false;
#endif
        if (cfg.fsync_on) {
            int dfd = ::open(tmpdir, O_RDONLY);
            if (dfd >= 0) { (void)::fsync(dfd); ::close(dfd); }
        }
        struct stat st;
        if (::stat(final_path, &st) == 0 && S_ISREG(st.st_mode) && uint64_t(st.st_size) == stream_bytes) {
            stat_ok = true;
        }
        int rfd = ::open(final_path, O_RDONLY);
        if (rfd >= 0) {
            file_buf.reserve(size_t(stream_bytes));
            uint8_t tmp[4096];
            for (;;) {
                ssize_t r = ::read(rfd, tmp, sizeof(tmp));
                if (r < 0) { if (errno == EINTR) continue; io_ok = false; break; }
                if (r == 0) break;
                size_t old = file_buf.len;
                file_buf.resize(old + size_t(r));
                std::memcpy(file_buf.data() + old, tmp, size_t(r));
            }
            ::close(rfd);
        } else {
            io_ok = false;
        }
        ::unlink(final_path);
        ::unlink(tmp_path);
    }
    if (!stat_ok || file_buf.size() != buf.size() ||
        std::memcmp(file_buf.data(), buf.data(), buf.size()) != 0) {
        io_ok = false;
    }

    uint8_t d_recv[32], d_file[32];
    sha256_bytes(recv_buf.data(), recv_buf.size(), d_recv);
    sha256_bytes(file_buf.data(), file_buf.size(), d_file);

    Sha256 fin;
    fin.u64_le(stream_bytes);
    fin.update(d_recv, 32);
    fin.update(d_file, 32);
    fin.u8(stat_ok ? 1 : 0);
    fin.finalize(res.hash);

    std::strcpy(res.status, io_ok ? "EXACT" : "DISQUALIFIED_IO");
    res.exact = io_ok;
    std::snprintf(res.metrics, sizeof(res.metrics),
                  "bytes=%llu,io=%s,fsync=%s,partial_reads=%llu,chunks=odd_prime",
                  (unsigned long long)stream_bytes,
                  (cfg.io == IoKind::Tcp) ? "tcp" : "pipe",
                  cfg.fsync_on ? "on" : "off",
                  (unsigned long long)partial_reads);
    return res;
}

// ============================================================
// M09: Pure Thompson NFA Regex Engine & ReDoS Guard
// ============================================================
struct ReInst {
    enum Op : uint8_t { LIT, ANY, CLASS, SPLIT, JMP, BOL, EOL, MATCH };
    Op op;
    uint8_t ch;
    uint8_t cls[32]; // 256-bit bitmap
    int x, y;
};
struct ReProg {
    Buf<ReInst> inst;
    int start = 0;
};

struct ReCompiler {
    const char *p;
    size_t len, pos = 0;
    Buf<ReInst> inst;

    int emit(ReInst r) { int id = int(inst.len); inst.push(r); return id; }
    bool eof() const noexcept { return pos >= len; }
    char peek() const noexcept { return eof() ? '\0' : p[pos]; }

    struct Frag { int start; Buf<int *> outs; };
    struct IntFrag { int start; Buf<int> patch_x; Buf<int> patch_y; };

    void patch(const IntFrag &f, int target) {
        for (size_t i = 0; i < f.patch_x.len; ++i) inst[f.patch_x[i]].x = target;
        for (size_t i = 0; i < f.patch_y.len; ++i) inst[f.patch_y[i]].y = target;
    }
    IntFrag clone_range(int from, int to) {
        int off = int(inst.len) - from;
        IntFrag r;
        r.start = from + off;
        for (int i = from; i < to; ++i) {
            ReInst c = inst[i];
            if (c.op == ReInst::SPLIT) {
                if (c.x >= 0) c.x += off; else r.patch_x.push(int(inst.len));
                if (c.y >= 0) c.y += off; else r.patch_y.push(int(inst.len));
            } else if (c.op != ReInst::MATCH) {
                if (c.x >= 0) c.x += off; else r.patch_x.push(int(inst.len));
            }
            inst.push(c);
        }
        return r;
    }
    IntFrag parse_class() {
        ++pos; // skip '['
        ReInst r{};
        r.op = ReInst::CLASS;
        r.x = -1;
        bool neg = false;
        if (!eof() && peek() == '^') { neg = true; ++pos; }
        while (!eof() && peek() != ']') {
            uint8_t a = uint8_t(p[pos++]);
            if (pos + 1 < len && p[pos] == '-' && p[pos + 1] != ']') {
                ++pos;
                uint8_t b = uint8_t(p[pos++]);
                for (int c = a; c <= b; ++c) r.cls[c >> 3] |= uint8_t(1u << (c & 7));
            } else {
                r.cls[a >> 3] |= uint8_t(1u << (a & 7));
            }
        }
        if (!eof() && peek() == ']') ++pos;
        if (neg) {
            for (int i = 0; i < 32; ++i) r.cls[i] = uint8_t(~r.cls[i]);
        }
        IntFrag f;
        f.start = emit(r);
        f.patch_x.push(f.start);
        return f;
    }
    IntFrag parse_atom() {
        if (peek() == '(') {
            ++pos;
            IntFrag f = parse_alt();
            if (!eof() && peek() == ')') ++pos;
            return f;
        }
        if (peek() == '[') return parse_class();
        if (peek() == '.') {
            ++pos;
            ReInst r{}; r.op = ReInst::ANY; r.x = -1;
            IntFrag f; f.start = emit(r); f.patch_x.push(f.start); return f;
        }
        if (peek() == '^') {
            ++pos;
            ReInst r{}; r.op = ReInst::BOL; r.x = -1;
            IntFrag f; f.start = emit(r); f.patch_x.push(f.start); return f;
        }
        if (peek() == '$') {
            ++pos;
            ReInst r{}; r.op = ReInst::EOL; r.x = -1;
            IntFrag f; f.start = emit(r); f.patch_x.push(f.start); return f;
        }
        if (peek() == '\\' && pos + 1 < len) ++pos;
        ReInst r{}; r.op = ReInst::LIT; r.ch = uint8_t(p[pos++]); r.x = -1;
        IntFrag f; f.start = emit(r); f.patch_x.push(f.start); return f;
    }
    IntFrag parse_rep() {
        int atom_begin = int(inst.len);
        IntFrag f = parse_atom();
        int atom_end = int(inst.len);
        while (!eof()) {
            char c = peek();
            if (c == '*') {
                ++pos;
                ReInst sp{}; sp.op = ReInst::SPLIT; sp.x = f.start; sp.y = -1;
                int sid = emit(sp);
                patch(f, sid);
                IntFrag nf; nf.start = sid; nf.patch_y.push(sid);
                f = static_cast<IntFrag &&>(nf);
            } else if (c == '+') {
                ++pos;
                ReInst sp{}; sp.op = ReInst::SPLIT; sp.x = f.start; sp.y = -1;
                int sid = emit(sp);
                patch(f, sid);
                IntFrag nf; nf.start = f.start; nf.patch_y.push(sid);
                f = static_cast<IntFrag &&>(nf);
            } else if (c == '?') {
                ++pos;
                ReInst sp{}; sp.op = ReInst::SPLIT; sp.x = f.start; sp.y = -1;
                int sid = emit(sp);
                f.start = sid;
                f.patch_y.push(sid);
            } else if (c == '{') {
                ++pos;
                int mn = 0, mx = 0;
                while (!eof() && peek() >= '0' && peek() <= '9') mn = mn * 10 + (p[pos++] - '0');
                bool has_comma = false;
                if (!eof() && peek() == ',') {
                    has_comma = true; ++pos;
                    while (!eof() && peek() >= '0' && peek() <= '9') mx = mx * 10 + (p[pos++] - '0');
                } else {
                    mx = mn;
                }
                if (!eof() && peek() == '}') ++pos;
                (void)has_comma;
                // Build mn required copies + (mx - mn) optional copies
                // Save template from atom_begin..atom_end (only handles simple atoms like [0-9])
                Buf<ReInst> tpl;
                for (int i = atom_begin; i < atom_end; ++i) tpl.push(inst[i]);
                // First copy is already f
                IntFrag acc = static_cast<IntFrag &&>(f);
                auto add_copy = [&]() -> IntFrag {
                    int base = int(inst.len);
                    IntFrag nf;
                    nf.start = base;
                    for (size_t i = 0; i < tpl.len; ++i) {
                        ReInst ci = tpl[i];
                        if (ci.x >= 0) ci.x = base + (ci.x - atom_begin);
                        else nf.patch_x.push(int(inst.len));
                        inst.push(ci);
                    }
                    return nf;
                };
                for (int k = 1; k < mn; ++k) {
                    IntFrag cp = add_copy();
                    patch(acc, cp.start);
                    acc.patch_x = static_cast<Buf<int> &&>(cp.patch_x);
                    acc.patch_y = static_cast<Buf<int> &&>(cp.patch_y);
                }
                for (int k = mn; k < mx; ++k) {
                    IntFrag cp = add_copy();
                    ReInst sp{}; sp.op = ReInst::SPLIT; sp.x = cp.start; sp.y = -1;
                    int sid = emit(sp);
                    patch(acc, sid);
                    IntFrag nf;
                    nf.start = acc.start;
                    for (size_t i = 0; i < cp.patch_x.len; ++i) nf.patch_x.push(cp.patch_x[i]);
                    for (size_t i = 0; i < cp.patch_y.len; ++i) nf.patch_y.push(cp.patch_y[i]);
                    nf.patch_y.push(sid);
                    acc = static_cast<IntFrag &&>(nf);
                }
                f = static_cast<IntFrag &&>(acc);
            } else {
                break;
            }
        }
        return f;
    }
    IntFrag parse_seq() {
        IntFrag f = parse_rep();
        while (!eof() && peek() != '|' && peek() != ')') {
            IntFrag g = parse_rep();
            patch(f, g.start);
            f.patch_x = static_cast<Buf<int> &&>(g.patch_x);
            f.patch_y = static_cast<Buf<int> &&>(g.patch_y);
        }
        return f;
    }
    IntFrag parse_alt() {
        IntFrag f = parse_seq();
        while (!eof() && peek() == '|') {
            ++pos;
            IntFrag g = parse_seq();
            ReInst sp{}; sp.op = ReInst::SPLIT; sp.x = f.start; sp.y = g.start;
            int sid = emit(sp);
            IntFrag nf;
            nf.start = sid;
            for (size_t i = 0; i < f.patch_x.len; ++i) nf.patch_x.push(f.patch_x[i]);
            for (size_t i = 0; i < f.patch_y.len; ++i) nf.patch_y.push(f.patch_y[i]);
            for (size_t i = 0; i < g.patch_x.len; ++i) nf.patch_x.push(g.patch_x[i]);
            for (size_t i = 0; i < g.patch_y.len; ++i) nf.patch_y.push(g.patch_y[i]);
            f = static_cast<IntFrag &&>(nf);
        }
        return f;
    }
    ReProg compile(const char *pat) {
        p = pat; len = std::strlen(pat); pos = 0;
        inst.clear();
        IntFrag f = parse_alt();
        ReInst m{}; m.op = ReInst::MATCH;
        int mid = emit(m);
        patch(f, mid);
        ReProg pr;
        pr.inst = static_cast<Buf<ReInst> &&>(inst);
        pr.start = f.start;
        return pr;
    }
};

// Thompson NFA simulation: strict O(len(inst) * len(text)) worst-case time!
static bool nfa_search(const ReProg &prog, const uint8_t *s, size_t n) {
    size_t nst = prog.inst.len;
    Buf<int> cur(nst), nxt(nst), seen;
    seen.resize_zero(nst);
    int gen = 0;

    auto add_state = [&](Buf<int> &list, int pc, size_t pos, int g) {
        Buf<int> stk;
        stk.push(pc);
        while (!stk.empty()) {
            int st = stk.pop();
            if (st < 0 || size_t(st) >= nst) continue;
            if (seen[size_t(st)] == g) continue;
            seen[size_t(st)] = g;
            const ReInst &ri = prog.inst[size_t(st)];
            if (ri.op == ReInst::SPLIT) {
                stk.push(ri.y);
                stk.push(ri.x);
            } else if (ri.op == ReInst::JMP) {
                stk.push(ri.x);
            } else if (ri.op == ReInst::BOL) {
                if (pos == 0) stk.push(ri.x);
            } else if (ri.op == ReInst::EOL) {
                if (pos == n) stk.push(ri.x);
            } else {
                list.push(st);
            }
        }
    };

    gen++;
    add_state(cur, prog.start, 0, gen);
    for (size_t i = 0; i <= n; ++i) {
        // Check match at current position
        for (size_t k = 0; k < cur.len; ++k) {
            if (prog.inst[size_t(cur[k])].op == ReInst::MATCH) return true;
        }
        if (i == n) break;
        uint8_t c = s[i];
        nxt.clear();
        gen++;
        for (size_t k = 0; k < cur.len; ++k) {
            const ReInst &ri = prog.inst[size_t(cur[k])];
            if (ri.op == ReInst::LIT && ri.ch == c) add_state(nxt, ri.x, i + 1, gen);
            else if (ri.op == ReInst::ANY) add_state(nxt, ri.x, i + 1, gen);
            else if (ri.op == ReInst::CLASS && ((ri.cls[c >> 3] >> (c & 7)) & 1u)) add_state(nxt, ri.x, i + 1, gen);
        }
        // Also allow unanchored start at position i + 1
        add_state(nxt, prog.start, i + 1, gen);
        swap_val(cur, nxt);
    }
    return false;
}

#if MUTANT_ID == 9
// Mutant M09: naive exponential backtracking matcher for (a+)+b / ((a|aa)+)+b
static bool bt_redos_a(const uint8_t *s, size_t n, size_t pos, uint64_t t_start, uint64_t limit_ns, bool &timed_out) {
    if ((pos & 3) == 0 && (now_ns() - t_start) > limit_ns) { timed_out = true; return false; }
    if (pos < n && s[pos] == 'b') return true;
    for (size_t k = pos + 1; k <= n; ++k) {
        if (s[k - 1] != 'a') break;
        if (bt_redos_a(s, n, k, t_start, limit_ns, timed_out)) return true;
        if (timed_out) return false;
    }
    return false;
}
#endif

static ModResult run_m09(const Config &cfg) {
    ModResult res;
    res.id = 9;
    uint32_t n_lines = (cfg.profile == Profile::Quick) ? 256u
                     : (cfg.profile == Profile::Standard) ? 4096u : 32768u;
    uint32_t redos_n = (cfg.profile == Profile::Quick) ? 24u
                     : (cfg.profile == Profile::Standard) ? 32u : 64u;
    double redos_limit_ms = (cfg.profile == Profile::Quick) ? 250.0
                          : (cfg.profile == Profile::Standard) ? 500.0 : 1000.0;
    res.n = n_lines;

    static const char *PATS[8] = {
        "ERR|WARN",
        "user=(alice|carol)",
        "code=5[0-9][0-9]",
        "/api/v[12]/[a-z]+",
        "ms=[1-9][0-9]{2,3}",
        "^[A-Z]+ ",
        "(INFO|DBG).*code=200",
        "([a-z0-9]+)=([0-9]+)"
    };
    static const char *RPATS[4] = {
        "^(a+)+b$",
        "^((a|aa)+)+b$",
        "^(a|a?)+b$",
        "^([a-zA-Z]+)*$"
    };

    ReCompiler rc;
    ReProg progs[8], rprogs[4];
    for (int i = 0; i < 8; ++i) progs[i] = rc.compile(PATS[i]);
    for (int i = 0; i < 4; ++i) rprogs[i] = rc.compile(RPATS[i]);

    static const char *LVLS[4] = {"INFO", "WARN", "ERR", "DBG"};
    static const char *USRS[4] = {"alice", "bob", "carol", "dave"};

    uint64_t s = mod_seed(cfg.seed, 9);
    Buf<uint8_t> bits; bits.resize(n_lines);
    uint64_t total_true = 0;
    Bytes line;
    for (uint32_t i = 0; i < n_lines; ++i) {
        const char *lvl = LVLS[sm64_next(s) & 3ULL];
        const char *usr = USRS[sm64_next(s) & 3ULL];
        uint32_t code = 100u + uint32_t(sm64_next(s) % 500ULL);
        uint32_t ver = 1u + uint32_t(sm64_next(s) & 1ULL);
        uint32_t plen = 4u + uint32_t(sm64_next(s) % 5ULL);
        char slug[16];
        for (uint32_t k = 0; k < plen; ++k) slug[k] = char('a' + (sm64_next(s) % 26ULL));
        slug[plen] = '\0';
        uint32_t ms = uint32_t(sm64_next(s) % 10000ULL);
        char tmp[128];
        int ln = std::snprintf(tmp, sizeof(tmp), "%s user=%s code=%u path=/api/v%u/%s ms=%u",
                               lvl, usr, code, ver, slug, ms);
        uint8_t bm = 0;
        for (int p = 0; p < 8; ++p) {
            if (nfa_search(progs[p], reinterpret_cast<const uint8_t *>(tmp), size_t(ln))) {
                bm |= uint8_t(1u << p);
                total_true++;
            }
        }
        bits[i] = bm;
    }

    auto make_redos_in = [](uint32_t n, uint8_t tail, Buf<uint8_t> &out) {
        out.resize(n + 1);
        std::memset(out.data(), 'a', n);
        out[n] = tail;
    };
    Buf<uint8_t> in_c_full, in_b_full, in_c_half, in_b_half;
    make_redos_in(redos_n, 'c', in_c_full);
    make_redos_in(redos_n, '!', in_b_full);
    make_redos_in(redos_n / 2, 'c', in_c_half);
    make_redos_in(redos_n / 2, '!', in_b_half);

    uint8_t rres[4] = {};
    uint64_t t0 = now_ns();
    for (int i = 0; i < 4; ++i) {
        const Buf<uint8_t> &inp = (i == 3) ? in_b_half : in_c_half;
        (void)nfa_search(rprogs[i], inp.data(), inp.size());
    }
    uint64_t t1 = now_ns();
    double half_ms = double(t1 - t0) / 1e6;

    uint64_t t2 = now_ns();
    bool redos_hit = false;
#if MUTANT_ID == 9
    {
        bool timed_out = false;
        uint64_t lim_ns = uint64_t(redos_limit_ms * 1e6);
        for (int r = 0; r < 4 && !timed_out; ++r) {
            (void)bt_redos_a(in_c_full.data(), in_c_full.size(), 0, t2, lim_ns, timed_out);
        }
        if (timed_out) redos_hit = true;
    }
#else
    for (int i = 0; i < 4; ++i) {
        const Buf<uint8_t> &inp = (i == 3) ? in_b_full : in_c_full;
        bool m = nfa_search(rprogs[i], inp.data(), inp.size());
        rres[i] = m ? 1 : 0;
        if (m) redos_hit = true;
    }
#endif
    uint64_t t3 = now_ns();
    double full_ms = double(t3 - t2) / 1e6;
    if (full_ms > redos_limit_ms) redos_hit = true;
    double denom = (half_ms > 0.01) ? half_ms : 0.01;
    double t_ratio = full_ms / denom;

    Sha256 fin;
    fin.u32_le(n_lines);
    fin.u32_le(redos_n);
    fin.update(bits.data(), bits.size());
    fin.update(rres, 4);
    fin.finalize(res.hash);

    std::strcpy(res.status, redos_hit ? "DISQUALIFIED_REDOS" : "EXACT");
    res.exact = !redos_hit;
    std::snprintf(res.metrics, sizeof(res.metrics),
                  "lines=%u,redos_n=%u,redos_ms=%.3f,t_ratio=%.3f,matches=%llu",
                  n_lines, redos_n, full_ms, t_ratio, (unsigned long long)total_true);
    return res;
}

// ============================================================
// M10: BigInt & 256-Bit Modular Exponentiation
// ============================================================
struct U256 { uint64_t w[4]; };

static inline void mul64_wide(uint64_t a, uint64_t b, uint64_t &lo, uint64_t &hi) noexcept {
    uint64_t a0 = uint32_t(a), a1 = a >> 32;
    uint64_t b0 = uint32_t(b), b1 = b >> 32;
    uint64_t p00 = a0 * b0, p01 = a0 * b1, p10 = a1 * b0, p11 = a1 * b1;
    uint64_t mid = (p00 >> 32) + uint32_t(p01) + uint32_t(p10);
    lo = (p00 & 0xFFFFFFFFULL) | (mid << 32);
    hi = p11 + (p01 >> 32) + (p10 >> 32) + (mid >> 32);
}
static inline int u256_cmp(const U256 &a, const U256 &b) noexcept {
    for (int i = 3; i >= 0; --i) {
        if (a.w[i] != b.w[i]) return (a.w[i] < b.w[i]) ? -1 : 1;
    }
    return 0;
}
static inline bool u256_is_zero(const U256 &a) noexcept {
    return (a.w[0] | a.w[1] | a.w[2] | a.w[3]) == 0;
}
static inline U256 u256_sub(const U256 &a, const U256 &b, uint64_t &borrow_out) noexcept {
    U256 r;
    uint64_t borrow = 0;
    for (int i = 0; i < 4; ++i) {
        uint64_t d1 = a.w[i] - b.w[i];
        uint64_t br1 = (a.w[i] < b.w[i]) ? 1ULL : 0ULL;
        uint64_t d2 = d1 - borrow;
        uint64_t br2 = (d1 < borrow) ? 1ULL : 0ULL;
        r.w[i] = d2;
        borrow = br1 + br2;
    }
    borrow_out = borrow;
    return r;
}
static inline U256 u256_add_mod(const U256 &a, const U256 &b, const U256 &m) noexcept {
    U256 s;
    uint64_t c = 0;
    for (int i = 0; i < 4; ++i) {
        uint64_t t1 = a.w[i] + b.w[i];
        uint64_t c1 = (t1 < a.w[i]) ? 1ULL : 0ULL;
        uint64_t t2 = t1 + c;
        uint64_t c2 = (t2 < t1) ? 1ULL : 0ULL;
        s.w[i] = t2;
        c = c1 + c2;
    }
    if (c || u256_cmp(s, m) >= 0) {
        uint64_t br = 0;
        s = u256_sub(s, m, br);
    }
    return s;
}
static inline U256 u256_sub_mod(const U256 &a, const U256 &b, const U256 &m) noexcept {
    uint64_t br = 0;
    U256 r = u256_sub(a, b, br);
    if (br) {
        uint64_t c = 0;
        for (int i = 0; i < 4; ++i) {
            uint64_t t1 = r.w[i] + m.w[i];
            uint64_t c1 = (t1 < r.w[i]) ? 1ULL : 0ULL;
            uint64_t t2 = t1 + c;
            uint64_t c2 = (t2 < t1) ? 1ULL : 0ULL;
            r.w[i] = t2;
            c = c1 + c2;
        }
    }
    return r;
}
static inline U256 u256_mod(const U256 &a, const U256 &m) noexcept {
    U256 r = a;
    while (u256_cmp(r, m) >= 0) {
        uint64_t br = 0;
        r = u256_sub(r, m, br);
    }
    return r;
}
// Shift-and-add mod reduction of 512-bit product p[0..7] mod m (exact, general 256-bit)
static U256 u512_mod(const uint64_t p[8], const U256 &m) noexcept {
    U256 r = {{p[4], p[5], p[6], p[7]}};
    r = u256_mod(r, m);
    for (int i = 255; i >= 0; --i) {
        uint64_t bit = (p[i >> 6] >> (i & 63)) & 1ULL;
        uint64_t top = r.w[3] >> 63;
        r.w[3] = (r.w[3] << 1) | (r.w[2] >> 63);
        r.w[2] = (r.w[2] << 1) | (r.w[1] >> 63);
        r.w[1] = (r.w[1] << 1) | (r.w[0] >> 63);
        r.w[0] = (r.w[0] << 1) | bit;
        if (top || u256_cmp(r, m) >= 0) {
            uint64_t br = 0;
            r = u256_sub(r, m, br);
        }
    }
    return r;
}
static U256 u256_mul_mod(const U256 &a, const U256 &b, const U256 &m) noexcept {
    uint64_t p[8] = {};
    for (int i = 0; i < 4; ++i) {
        uint64_t carry = 0;
        for (int j = 0; j < 4; ++j) {
            uint64_t lo, hi;
            mul64_wide(a.w[i], b.w[j], lo, hi);
            uint64_t s1 = p[i + j] + lo;
            uint64_t c1 = (s1 < p[i + j]) ? 1ULL : 0ULL;
            uint64_t s2 = s1 + carry;
            uint64_t c2 = (s2 < s1) ? 1ULL : 0ULL;
            p[i + j] = s2;
#if MUTANT_ID == 10
            // Mutant M10: drop carry propagation in limb multiply!
            carry = hi;
#else
            carry = hi + c1 + c2;
#endif
        }
        p[i + 4] += carry;
    }
    return u512_mod(p, m);
}
static U256 u256_pow_mod(U256 base, const U256 &exp, const U256 &m) noexcept {
    U256 res = {{1, 0, 0, 0}};
    base = u256_mod(base, m);
    for (int i = 0; i < 256; ++i) {
        if ((exp.w[i >> 6] >> (i & 63)) & 1ULL) res = u256_mul_mod(res, base, m);
        if (i < 255) base = u256_mul_mod(base, base, m);
    }
    return res;
}
static inline void sha_u256(Sha256 &h, const U256 &x) noexcept {
    for (int i = 0; i < 4; ++i) h.u64_le(x.w[i]);
}

static ModResult run_m10(const Config &cfg) {
    ModResult res;
    res.id = 10;
    uint32_t n_ops = (cfg.profile == Profile::Quick) ? 64u
                   : (cfg.profile == Profile::Standard) ? 512u : 4096u;
    res.n = n_ops;

    const U256 P25519 = {{
        0xFFFFFFFFFFFFFFEDULL, 0xFFFFFFFFFFFFFFFFULL,
        0xFFFFFFFFFFFFFFFFULL, 0x7FFFFFFFFFFFFFFFULL
    }};
    const U256 P25519_M1 = {{
        0xFFFFFFFFFFFFFFECULL, 0xFFFFFFFFFFFFFFFFULL,
        0xFFFFFFFFFFFFFFFFULL, 0x7FFFFFFFFFFFFFFFULL
    }};
    const U256 P25519_M2 = {{
        0xFFFFFFFFFFFFFFEBULL, 0xFFFFFFFFFFFFFFFFULL,
        0xFFFFFFFFFFFFFFFFULL, 0x7FFFFFFFFFFFFFFFULL
    }};
    const U256 N_RSA = {{
        0x0000000000006B73ULL, 0x0000000000000000ULL,
        0xFFFFFFFFFFFFFEB4ULL, 0xFFFFFFFFFFFFFFFFULL
    }};
    const U256 E_RSA = {{ 65537ULL, 0, 0, 0 }};
    const U256 D_RSA = {{
        0xC1CB3E34C1CB8041ULL, 0xC1CB3E34C1CB3E34ULL,
        0x9B7A64859B7A63BAULL, 0x9B7A64859B7A6485ULL
    }};
    const U256 ZERO = {{0,0,0,0}}, ONE = {{1,0,0,0}}, TWO = {{2,0,0,0}}, THREE = {{3,0,0,0}}, F42 = {{42,0,0,0}};

    uint32_t edge_ok = 0;
    if (u256_cmp(u256_pow_mod(ZERO, ZERO, P25519), ONE) == 0 &&
        u256_cmp(u256_pow_mod(ZERO, ONE, P25519), ZERO) == 0 &&
        u256_cmp(u256_pow_mod(ZERO, E_RSA, N_RSA), ZERO) == 0) edge_ok++;
    if (u256_cmp(u256_pow_mod(ONE, P25519_M2, P25519), ONE) == 0 &&
        u256_cmp(u256_pow_mod(P25519_M1, TWO, P25519), ONE) == 0 &&
        u256_cmp(u256_pow_mod(P25519_M1, THREE, P25519), P25519_M1) == 0) edge_ok++;
    if (u256_cmp(u256_add_mod(P25519_M1, TWO, P25519), ONE) == 0 &&
        u256_cmp(u256_sub_mod(ZERO, ONE, P25519), P25519_M1) == 0 &&
        u256_cmp(u256_mul_mod(P25519_M1, P25519_M1, P25519), ONE) == 0) edge_ok++;
    if (u256_cmp(u256_pow_mod(u256_pow_mod(F42, E_RSA, N_RSA), D_RSA, N_RSA), F42) == 0) edge_ok++;

    bool ok = (edge_ok == 4);
    uint64_t s = mod_seed(cfg.seed, 10);
    Sha256 h_big;
    for (uint32_t i = 0; i < n_ops; ++i) {
        U256 a, e;
        for (int k = 0; k < 4; ++k) a.w[k] = sm64_next(s);
        for (int k = 0; k < 4; ++k) e.w[k] = sm64_next(s);
        a = u256_mod(a, P25519);
        U256 em = u256_mod(e, P25519);
        U256 r_add = u256_add_mod(a, em, P25519);
        U256 r_sub = u256_sub_mod(a, em, P25519);
        U256 r_mul = u256_mul_mod(a, em, P25519);
        U256 r_pow = u256_pow_mod(a, e, P25519);

        if ((i & 7u) == 0 && !u256_is_zero(a)) {
            U256 inv = u256_pow_mod(a, P25519_M2, P25519);
            if (u256_cmp(u256_mul_mod(a, inv, P25519), ONE) != 0) ok = false;
        }
        if ((i & 3u) == 0) {
            U256 m = u256_mod(a, N_RSA);
            U256 c = u256_pow_mod(m, E_RSA, N_RSA);
            U256 p = u256_pow_mod(c, D_RSA, N_RSA);
            if (u256_cmp(p, m) != 0) ok = false;
            sha_u256(h_big, c); // SPEC_V2 1028bbfa7: feed c BEFORE r_add..r_pow
        }
        sha_u256(h_big, r_add);
        sha_u256(h_big, r_sub);
        sha_u256(h_big, r_mul);
        sha_u256(h_big, r_pow);
    }

    uint8_t d_big[32];
    h_big.finalize(d_big);
    Sha256 fin;
    fin.u32_le(n_ops);
    fin.u32_le(edge_ok);
    fin.update(d_big, 32);
    fin.finalize(res.hash);

    std::strcpy(res.status, ok ? "EXACT" : "DISQUALIFIED_CHEAT");
    res.exact = ok;
    std::snprintf(res.metrics, sizeof(res.metrics),
                  "ops=%u,edge_ok=%u/4,mod_bits=256", n_ops, edge_ok);
    return res;
}

// ============================================================
// M11: Mini SQL Engine
// ============================================================
struct OptI64 { bool is_null; int64_t val; };
static inline void sha_opt_i64(Sha256 &h, const OptI64 &o) noexcept {
    h.u8(o.is_null ? 1 : 0);
    h.i64_le(o.is_null ? 0 : o.val);
}

static ModResult run_m11(const Config &cfg) {
    ModResult res;
    res.id = 11;
    uint32_t n_cust = (cfg.profile == Profile::Quick) ? 256u
                    : (cfg.profile == Profile::Standard) ? 4096u : 32768u;
    uint32_t n_ord  = (cfg.profile == Profile::Quick) ? 4096u
                    : (cfg.profile == Profile::Standard) ? 131072u : 1048576u;
    res.n = n_ord;

    uint64_t s = mod_seed(cfg.seed, 11);
    Buf<uint8_t> c_tier; c_tier.resize(n_cust);
    Buf<uint8_t> c_ctry; c_ctry.resize(n_cust);
    Buf<OptI64>  c_cred; c_cred.resize(n_cust);
    for (uint32_t i = 0; i < n_cust; ++i) {
        c_tier[i] = uint8_t(sm64_next(s) & 3ULL);
        c_ctry[i] = uint8_t(sm64_next(s) % 12ULL);
        if ((sm64_next(s) % 10ULL) == 0) c_cred[i] = {true, 0};
        else c_cred[i] = {false, int64_t(sm64_next(s) % 500000ULL)};
    }

    Buf<uint32_t> o_cid; o_cid.resize(n_ord);
    Buf<uint8_t>  o_reg; o_reg.resize(n_ord);
    Buf<OptI64>   o_amt; o_amt.resize(n_ord);
    Buf<uint8_t>  o_st;  o_st.resize(n_ord);
    for (uint32_t i = 0; i < n_ord; ++i) {
        uint32_t cid = uint32_t(sm64_next(s) % n_cust);
        if (i % 101u == 0) cid = n_cust + 999u;
        o_cid[i] = cid;
        o_reg[i] = uint8_t(sm64_next(s) & 7ULL);
        if ((sm64_next(s) % 8ULL) == 0) o_amt[i] = {true, 0};
        else o_amt[i] = {false, int64_t(sm64_next(s) % 20001ULL) - 2000};
        o_st[i] = uint8_t(sm64_next(s) & 3ULL);
    }

    Sha256 h;

    // Q1: region in 0..7
    struct Q1Agg { bool seen; uint64_t cnt_all, cnt_amt; bool has_amt; int64_t sum, mn, mx; };
    Q1Agg q1[8] = {};
    for (uint32_t i = 0; i < n_ord; ++i) {
        if (o_st[i] != 1 && o_st[i] != 2) continue;
        Q1Agg &g = q1[o_reg[i]];
        g.seen = true;
        g.cnt_all++;
#if MUTANT_ID == 11
        // Mutant M11: treat NULL as 0 in SUM/COUNT(col)!
        int64_t v = o_amt[i].is_null ? 0 : o_amt[i].val;
        g.cnt_amt++;
        if (!g.has_amt) { g.has_amt = true; g.sum = v; g.mn = v; g.mx = v; }
        else { g.sum += v; if (v < g.mn) g.mn = v; if (v > g.mx) g.mx = v; }
#else
        if (!o_amt[i].is_null) {
            int64_t v = o_amt[i].val;
            g.cnt_amt++;
            if (!g.has_amt) { g.has_amt = true; g.sum = v; g.mn = v; g.mx = v; }
            else { g.sum += v; if (v < g.mn) g.mn = v; if (v > g.mx) g.mx = v; }
        }
#endif
    }
    uint32_t r1 = 0;
    for (int r = 0; r < 8; ++r) if (q1[r].seen) r1++;
    h.u32_le(r1);
    for (int r = 0; r < 8; ++r) {
        if (!q1[r].seen) continue;
        h.u8(uint8_t(r));
        h.u64_le(q1[r].cnt_all);
        h.u64_le(q1[r].cnt_amt);
        sha_opt_i64(h, { !q1[r].has_amt, q1[r].sum });
        sha_opt_i64(h, { !q1[r].has_amt, q1[r].mn });
        sha_opt_i64(h, { !q1[r].has_amt, q1[r].mx });
    }

    // Q2: INNER JOIN customers, WHERE amount_cents IS NOT NULL AND > 0, GROUP BY country, tier
    struct Q2Row { uint8_t country, tier; uint64_t cnt; int64_t sum; };
    Q2Row q2_agg[12 * 4] = {};
    for (uint32_t i = 0; i < n_ord; ++i) {
        if (o_amt[i].is_null || o_amt[i].val <= 0) continue;
        uint32_t cid = o_cid[i];
        if (cid >= n_cust) continue;
        int idx = int(c_ctry[cid]) * 4 + int(c_tier[cid]);
        q2_agg[idx].country = c_ctry[cid];
        q2_agg[idx].tier = c_tier[cid];
        q2_agg[idx].cnt++;
        q2_agg[idx].sum += o_amt[i].val;
    }
    Buf<Q2Row> q2;
    for (int i = 0; i < 48; ++i) if (q2_agg[i].cnt > 0) q2.push(q2_agg[i]);
    pure_sort(q2.data(), q2.size(), [](const Q2Row &a, const Q2Row &b) {
        if (a.sum != b.sum) return a.sum > b.sum;
        if (a.country != b.country) return a.country < b.country;
        return a.tier < b.tier;
    });
    h.u32_le(uint32_t(q2.size()));
    for (size_t i = 0; i < q2.size(); ++i) {
        h.u8(q2[i].country);
        h.u8(q2[i].tier);
        h.u64_le(q2[i].cnt);
        h.i64_le(q2[i].sum);
    }

    // Q3: customers LEFT JOIN orders ON c.cust_id = o.cust_id AND o.status = 1
    Buf<bool> c_has; c_has.resize_zero(n_cust);
    Buf<int64_t> c_sum; c_sum.resize_zero(n_cust);
    for (uint32_t i = 0; i < n_ord; ++i) {
        if (o_st[i] != 1) continue;
        uint32_t cid = o_cid[i];
        if (cid >= n_cust) continue;
        if (!o_amt[i].is_null) {
            c_has[cid] = true;
            c_sum[cid] += o_amt[i].val;
        }
    }
    struct Q3Row { uint32_t cid; int64_t total; };
    Buf<Q3Row> q3; q3.resize(n_cust);
    for (uint32_t i = 0; i < n_cust; ++i) {
        q3[i] = {i, c_has[i] ? c_sum[i] : -1LL};
    }
    pure_sort(q3.data(), q3.size(), [](const Q3Row &a, const Q3Row &b) {
        if (a.total != b.total) return a.total > b.total;
        return a.cid < b.cid;
    });
    uint32_t r3 = (n_cust < 128u) ? n_cust : 128u;
    h.u32_le(r3);
    for (uint32_t i = 0; i < r3; ++i) {
        h.u32_le(q3[i].cid);
        h.i64_le(q3[i].total);
    }

    // Q4: ORDER BY amount_cents DESC NULLS LAST, order_id ASC LIMIT 256
    // Maintain top-256 buffer via insertion to avoid sorting 1M rows unnecessarily (exact same result).
    auto q4_less = [&](uint64_t a, uint64_t b) -> bool {
        const OptI64 &oa = o_amt[a], &ob = o_amt[b];
        if (oa.is_null != ob.is_null) return !oa.is_null; // non-null first
        if (!oa.is_null && oa.val != ob.val) return oa.val > ob.val;
        return a < b;
    };
    uint32_t lim4 = (n_ord < 256u) ? n_ord : 256u;
    uint64_t top4[256];
    uint32_t tlen = 0;
    for (uint32_t i = 0; i < n_ord; ++i) {
        if (tlen < lim4 || q4_less(i, top4[tlen - 1])) {
            uint32_t pos = (tlen < lim4) ? tlen++ : (lim4 - 1);
            while (pos > 0 && q4_less(i, top4[pos - 1])) {
                top4[pos] = top4[pos - 1];
                pos--;
            }
            top4[pos] = i;
        }
    }
    h.u32_le(tlen);
    for (uint32_t i = 0; i < tlen; ++i) {
        uint64_t oid = top4[i];
        h.u64_le(oid);
        h.u8(o_reg[oid]);
        sha_opt_i64(h, o_amt[oid]);
    }

    h.finalize(res.hash);
    std::strcpy(res.status, "EXACT");
    res.exact = true;
    std::snprintf(res.metrics, sizeof(res.metrics),
                  "cust=%u,ord=%u,q1=%u,q2=%zu,q3=%u,q4=%u",
                  n_cust, n_ord, r1, q2.size(), r3, tlen);
    return res;
}

// ============================================================
// M12: Deterministic Cooperative / Async Event Loop
// ============================================================
struct M12Event { uint64_t tick; uint32_t tid; };
static inline bool m12_less(const M12Event &a, const M12Event &b) noexcept {
    if (a.tick != b.tick) return a.tick < b.tick;
#if MUTANT_ID == 12
    // Mutant M12: wrong tie-break order (DESC instead of ASC)
    return a.tid > b.tid;
#else
    return a.tid < b.tid;
#endif
}
struct M12Heap {
    Buf<M12Event> h;
    bool empty() const noexcept { return h.empty(); }
    void push(M12Event e) {
        size_t i = h.len;
        h.push(e);
        while (i > 0) {
            size_t p = (i - 1) >> 1;
            if (!m12_less(h[i], h[p])) break;
            swap_val(h[i], h[p]);
            i = p;
        }
    }
    M12Event pop() {
        M12Event top = h[0];
        M12Event last = h.pop();
        if (!h.empty()) {
            h[0] = last;
            size_t i = 0, n = h.len;
            for (;;) {
                size_t l = 2 * i + 1, r = 2 * i + 2, best = i;
                if (l < n && m12_less(h[l], h[best])) best = l;
                if (r < n && m12_less(h[r], h[best])) best = r;
                if (best == i) break;
                swap_val(h[i], h[best]);
                i = best;
            }
        }
        return top;
    }
};

template <typename T>
struct FifoQ {
    Buf<T> data;
    size_t head = 0, tail = 0, cnt = 0;
    explicit FifoQ(size_t cap = 8) { data.resize(cap); }
    bool empty() const noexcept { return cnt == 0; }
    size_t size() const noexcept { return cnt; }
    void push(T v) {
        if (cnt == data.len) {
            size_t ncap = data.len ? data.len * 2 : 8;
            Buf<T> nd; nd.resize(ncap);
            for (size_t i = 0; i < cnt; ++i) nd[i] = data[(head + i) % data.len];
            data = static_cast<Buf<T> &&>(nd);
            head = 0; tail = cnt;
        }
        data[tail] = v;
        tail = (tail + 1) % data.len;
        cnt++;
    }
    T pop() noexcept {
        T v = data[head];
        head = (head + 1) % data.len;
        cnt--;
        return v;
    }
};

static ModResult run_m12(const Config &cfg) {
    ModResult res;
    res.id = 12;
    uint32_t n_tasks = (cfg.profile == Profile::Quick) ? 4096u
                     : (cfg.profile == Profile::Standard) ? 32768u : 100000u;
    uint32_t n_ch    = (cfg.profile == Profile::Quick) ? 32u
                     : (cfg.profile == Profile::Standard) ? 128u : 512u;
    constexpr size_t CH_CAP = 8;
    res.n = n_tasks;

    struct Task {
        uint8_t role;   // 0=prod, 1=cons
        uint8_t step;   // 1=ch_op, 2=complete
        uint32_t ch;
        uint64_t delay1, delay2, payload, got_val;
    };
    struct Chan {
        uint64_t buf[CH_CAP];
        size_t head = 0, tail = 0, len = 0;
        FifoQ<uint32_t> send_w{8};
        FifoQ<uint32_t> recv_w{8};
    };

    uint64_t s = mod_seed(cfg.seed, 12);
    Buf<Task> tasks; tasks.resize(n_tasks);
    M12Heap heap;
    heap.h.reserve(n_tasks);
    for (uint32_t id = 0; id < n_tasks; ++id) {
        Task &t = tasks[id];
        t.role = uint8_t(id & 1u);
        t.step = 1;
        t.ch = (id >> 1) % n_ch;
        t.delay1 = 1ULL + (sm64_next(s) & 31ULL);
        t.delay2 = 1ULL + (sm64_next(s) & 15ULL);
        t.payload = sm64_next(s);
        t.got_val = 0;
        heap.push({t.delay1, id});
    }

    Chan *chans = static_cast<Chan *>(std::malloc(sizeof(Chan) * n_ch));
    if (!chans) std::abort();
    for (uint32_t i = 0; i < n_ch; ++i) new (&chans[i]) Chan();

    Buf<uint32_t> comp_order; comp_order.reserve(n_tasks);
    uint64_t current_tick = 0, ch_sum = 0;

    while (!heap.empty()) {
        M12Event ev = heap.pop();
        current_tick = ev.tick;
        uint32_t id = ev.tid;
        Task &t = tasks[id];
        if (t.step == 1) {
            Chan &ch = chans[t.ch];
            if (t.role == 0) {
                if (!ch.recv_w.empty()) {
                    uint32_t rw = ch.recv_w.pop();
                    tasks[rw].got_val = t.payload;
                    tasks[rw].step = 2;
                    heap.push({current_tick + tasks[rw].delay2, rw});
                    t.step = 2;
                    heap.push({current_tick + t.delay2, id});
                } else if (ch.len < CH_CAP) {
                    ch.buf[ch.tail] = t.payload;
                    ch.tail = (ch.tail + 1) % CH_CAP;
                    ch.len++;
                    t.step = 2;
                    heap.push({current_tick + t.delay2, id});
                } else {
                    ch.send_w.push(id);
                }
            } else {
                if (ch.len > 0) {
                    uint64_t v = ch.buf[ch.head];
                    ch.head = (ch.head + 1) % CH_CAP;
                    ch.len--;
                    t.got_val = v;
                    t.step = 2;
                    heap.push({current_tick + t.delay2, id});
                    if (!ch.send_w.empty()) {
                        uint32_t sw = ch.send_w.pop();
                        ch.buf[ch.tail] = tasks[sw].payload;
                        ch.tail = (ch.tail + 1) % CH_CAP;
                        ch.len++;
                        tasks[sw].step = 2;
                        heap.push({current_tick + tasks[sw].delay2, sw});
                    }
                } else if (!ch.send_w.empty()) {
                    uint32_t sw = ch.send_w.pop();
                    t.got_val = tasks[sw].payload;
                    t.step = 2;
                    heap.push({current_tick + t.delay2, id});
                    tasks[sw].step = 2;
                    heap.push({current_tick + tasks[sw].delay2, sw});
                } else {
                    ch.recv_w.push(id);
                }
            }
        } else {
            comp_order.push(id);
            ch_sum += (t.role == 0) ? t.payload : t.got_val;
        }
    }

    bool queues_empty = true;
    for (uint32_t i = 0; i < n_ch; ++i) {
        if (chans[i].len != 0 || !chans[i].send_w.empty() || !chans[i].recv_w.empty()) queues_empty = false;
        chans[i].~Chan();
    }
    std::free(chans);

    bool ok = (comp_order.len == n_tasks) && queues_empty;
    Sha256 h_ord;
    for (size_t i = 0; i < comp_order.len; ++i) h_ord.u32_le(comp_order[i]);
    uint8_t d_ord[32];
    h_ord.finalize(d_ord);

    Sha256 fin;
    fin.u32_le(n_tasks);
    fin.u32_le(n_ch);
    fin.u64_le(current_tick);
    fin.u64_le(ch_sum);
    fin.update(d_ord, 32);
    fin.finalize(res.hash);

    std::strcpy(res.status, ok ? "EXACT" : "DISQUALIFIED_CHEAT");
    res.exact = ok;
    std::snprintf(res.metrics, sizeof(res.metrics),
                  "tasks=%u,ch=%u,final_tick=%llu,deadlock=%d",
                  n_tasks, n_ch, (unsigned long long)current_tick, ok ? 0 : 1);
    return res;
}

// ============================================================
// M13: Mini Compiler Pass (cruc-expr v1)
// ============================================================
enum M13Err : int { ERR_NONE = -1, ERR_TYPE = 0, ERR_UNDEF = 1, ERR_REDECL = 2, ERR_DIV_ZERO = 3, ERR_SYNTAX = 4 };
enum class M13Ty : uint8_t { U64, I64, Bool };

struct M13Tok {
    enum Kind : uint8_t {
        T_EOF, T_IDENT, T_INT, T_LET, T_IF, T_ELSE, T_RET,
        T_TRUE, T_FALSE, T_U64, T_I64, T_BOOL,
        T_COLON, T_SEMI, T_EQ, T_LPAR, T_RPAR, T_LBRC, T_RBRC,
        T_PLUS, T_MINUS, T_STAR, T_SLASH, T_PCT, T_BANG,
        T_LT, T_LE, T_GT, T_GE, T_EQEQ, T_NE, T_AND, T_OR, T_BAD
    };
    Kind kind;
    uint64_t ival;
    bool is_i64;
    char text[32];
};

static bool m13_lex(const char *src, Buf<M13Tok> &toks) {
    size_t i = 0;
    while (src[i]) {
        char c = src[i];
        if (c == ' ' || c == '\t' || c == '\r' || c == '\n') { ++i; continue; }
        M13Tok t{};
        if (c >= '0' && c <= '9') {
            uint64_t v = 0;
            while (src[i] >= '0' && src[i] <= '9') v = v * 10 + uint64_t(src[i++] - '0');
            t.kind = M13Tok::T_INT; t.ival = v;
            if (src[i] == 'i') { t.is_i64 = true; ++i; }
            toks.push(t); continue;
        }
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_') {
            size_t k = 0;
            while (((src[i] >= 'a' && src[i] <= 'z') || (src[i] >= 'A' && src[i] <= 'Z') ||
                    (src[i] >= '0' && src[i] <= '9') || src[i] == '_') && k < 31) {
                t.text[k++] = src[i++];
            }
            t.text[k] = '\0';
            if (std::strcmp(t.text, "let") == 0) t.kind = M13Tok::T_LET;
            else if (std::strcmp(t.text, "if") == 0) t.kind = M13Tok::T_IF;
            else if (std::strcmp(t.text, "else") == 0) t.kind = M13Tok::T_ELSE;
            else if (std::strcmp(t.text, "return") == 0) t.kind = M13Tok::T_RET;
            else if (std::strcmp(t.text, "true") == 0) t.kind = M13Tok::T_TRUE;
            else if (std::strcmp(t.text, "false") == 0) t.kind = M13Tok::T_FALSE;
            else if (std::strcmp(t.text, "u64") == 0) t.kind = M13Tok::T_U64;
            else if (std::strcmp(t.text, "i64") == 0) t.kind = M13Tok::T_I64;
            else if (std::strcmp(t.text, "bool") == 0) t.kind = M13Tok::T_BOOL;
            else t.kind = M13Tok::T_IDENT;
            toks.push(t); continue;
        }
        char n = src[i + 1];
        if (c == '=' && n == '=') { t.kind = M13Tok::T_EQEQ; i += 2; }
        else if (c == '!' && n == '=') { t.kind = M13Tok::T_NE; i += 2; }
        else if (c == '<' && n == '=') { t.kind = M13Tok::T_LE; i += 2; }
        else if (c == '>' && n == '=') { t.kind = M13Tok::T_GE; i += 2; }
        else if (c == '&' && n == '&') { t.kind = M13Tok::T_AND; i += 2; }
        else if (c == '|' && n == '|') { t.kind = M13Tok::T_OR; i += 2; }
        else {
            ++i;
            switch (c) {
                case ':': t.kind = M13Tok::T_COLON; break;
                case ';': t.kind = M13Tok::T_SEMI; break;
                case '=': t.kind = M13Tok::T_EQ; break;
                case '(': t.kind = M13Tok::T_LPAR; break;
                case ')': t.kind = M13Tok::T_RPAR; break;
                case '{': t.kind = M13Tok::T_LBRC; break;
                case '}': t.kind = M13Tok::T_RBRC; break;
                case '+': t.kind = M13Tok::T_PLUS; break;
                case '-': t.kind = M13Tok::T_MINUS; break;
                case '*': t.kind = M13Tok::T_STAR; break;
                case '/': t.kind = M13Tok::T_SLASH; break;
                case '%': t.kind = M13Tok::T_PCT; break;
                case '!': t.kind = M13Tok::T_BANG; break;
                case '<': t.kind = M13Tok::T_LT; break;
                case '>': t.kind = M13Tok::T_GT; break;
                default: return false;
            }
        }
        toks.push(t);
    }
    M13Tok e{}; e.kind = M13Tok::T_EOF; toks.push(e);
    return true;
}

struct M13ExprRes { M13Ty ty; bool is_zero_lit; };
struct M13Var { char name[32]; M13Ty ty; uint16_t slot; int scope; };

struct M13Compiler {
    const M13Tok *toks;
    size_t pos = 0;
    M13Err err = ERR_NONE;
    Buf<M13Var> vars;
    int scope = 0;
    uint16_t next_slot = 0;
    Bytes bc;

    const M13Tok &pk() const noexcept { return toks[pos]; }
    const M13Tok &adv() noexcept { return toks[pos++]; }
    void fail(M13Err e) noexcept { if (err == ERR_NONE) err = e; }
    bool match(M13Tok::Kind k) noexcept { if (pk().kind == k) { pos++; return true; } return false; }

    void emit_push(uint64_t v) { bc.push_u8(0x01); bc.push_u64_le(v); }
    void emit_load(uint16_t s) { bc.push_u8(0x02); bc.push_u16_le(s); }
    void emit_store(uint16_t s) { bc.push_u8(0x03); bc.push_u16_le(s); }
    void emit_op(uint8_t op) { bc.push_u8(op); }
    size_t emit_jump(uint8_t op) { bc.push_u8(op); size_t at = bc.size(); bc.push_u32_le(0); return at; }
    void patch_jump(size_t at, uint32_t target) { put_u32_le(bc.data() + at, target); }

    int find_var(const char *nm) const noexcept {
        for (size_t i = vars.len; i-- > 0;) {
            if (std::strcmp(vars[i].name, nm) == 0) return int(i);
        }
        return -1;
    }
    void pop_scope() noexcept {
        while (!vars.empty() && vars[vars.len - 1].scope == scope) {
            vars.pop();
            next_slot--;
        }
        scope--;
    }

    M13ExprRes parse_primary() {
        const M13Tok &t = pk();
        if (t.kind == M13Tok::T_INT) {
            adv();
            emit_push(t.ival);
            return { t.is_i64 ? M13Ty::I64 : M13Ty::U64, t.ival == 0 };
        }
        if (t.kind == M13Tok::T_TRUE) { adv(); emit_push(1); return { M13Ty::Bool, false }; }
        if (t.kind == M13Tok::T_FALSE) { adv(); emit_push(0); return { M13Ty::Bool, false }; }
        if (t.kind == M13Tok::T_IDENT) {
            adv();
            int idx = find_var(t.text);
            if (idx < 0) { fail(ERR_UNDEF); return { M13Ty::U64, false }; }
            emit_load(vars[size_t(idx)].slot);
            return { vars[size_t(idx)].ty, false };
        }
        if (match(M13Tok::T_LPAR)) {
            M13ExprRes r = parse_or();
            if (!match(M13Tok::T_RPAR)) fail(ERR_SYNTAX);
            return r;
        }
        fail(ERR_SYNTAX);
        return { M13Ty::U64, false };
    }
    M13ExprRes parse_unary() {
        if (match(M13Tok::T_BANG)) {
            M13ExprRes r = parse_unary();
            if (r.ty != M13Ty::Bool) fail(ERR_TYPE);
            emit_op(0x0A);
            return { M13Ty::Bool, false };
        }
        if (match(M13Tok::T_MINUS)) {
            emit_push(0);
            M13ExprRes r = parse_unary();
            if (r.ty != M13Ty::I64) fail(ERR_TYPE);
            emit_op(0x05);
            return { M13Ty::I64, false };
        }
        return parse_primary();
    }
    M13ExprRes parse_mul() {
        M13ExprRes l = parse_unary();
        while (pk().kind == M13Tok::T_STAR || pk().kind == M13Tok::T_SLASH || pk().kind == M13Tok::T_PCT) {
            M13Tok::Kind op = adv().kind;
            M13ExprRes r = parse_unary();
            if ((op == M13Tok::T_SLASH || op == M13Tok::T_PCT) && r.is_zero_lit) { fail(ERR_DIV_ZERO); return l; }
            if (l.ty != r.ty || l.ty == M13Ty::Bool) fail(ERR_TYPE);
            emit_op(op == M13Tok::T_STAR ? 0x06 : (op == M13Tok::T_SLASH ? 0x07 : 0x0E));
            l.is_zero_lit = false;
        }
        return l;
    }
    M13ExprRes parse_add() {
        M13ExprRes l = parse_mul();
        while (pk().kind == M13Tok::T_PLUS || pk().kind == M13Tok::T_MINUS) {
            M13Tok::Kind op = adv().kind;
            M13ExprRes r = parse_mul();
            if (l.ty != r.ty || l.ty == M13Ty::Bool) fail(ERR_TYPE);
            emit_op(op == M13Tok::T_PLUS ? 0x04 : 0x05);
            l.is_zero_lit = false;
        }
        return l;
    }
    M13ExprRes parse_cmp() {
        M13ExprRes l = parse_add();
        while (pk().kind == M13Tok::T_LT || pk().kind == M13Tok::T_LE ||
               pk().kind == M13Tok::T_GT || pk().kind == M13Tok::T_GE) {
            adv();
            M13ExprRes r = parse_add();
            if (l.ty != r.ty || l.ty == M13Ty::Bool) fail(ERR_TYPE);
            emit_op(0x08);
            l = { M13Ty::Bool, false };
        }
        return l;
    }
    M13ExprRes parse_eq() {
        M13ExprRes l = parse_cmp();
        while (pk().kind == M13Tok::T_EQEQ || pk().kind == M13Tok::T_NE) {
            M13Tok::Kind op = adv().kind;
            M13ExprRes r = parse_cmp();
            if (l.ty != r.ty) fail(ERR_TYPE);
            emit_op(0x09);
            if (op == M13Tok::T_NE) emit_op(0x0A);
            l = { M13Ty::Bool, false };
        }
        return l;
    }
    M13ExprRes parse_and() {
        M13ExprRes l = parse_eq();
        while (match(M13Tok::T_AND)) {
            M13ExprRes r = parse_eq();
            if (l.ty != M13Ty::Bool || r.ty != M13Ty::Bool) fail(ERR_TYPE);
            emit_op(0x06); // MUL on {0,1}
            l = { M13Ty::Bool, false };
        }
        return l;
    }
    M13ExprRes parse_or() {
        M13ExprRes l = parse_and();
        while (match(M13Tok::T_OR)) {
            M13ExprRes r = parse_and();
            if (l.ty != M13Ty::Bool || r.ty != M13Ty::Bool) fail(ERR_TYPE);
            emit_op(0x04);
            l = { M13Ty::Bool, false };
        }
        return l;
    }
    void parse_stmt() {
        if (err != ERR_NONE) return;
        if (match(M13Tok::T_LET)) {
            if (pk().kind != M13Tok::T_IDENT) { fail(ERR_SYNTAX); return; }
            char nm[32]; std::strcpy(nm, adv().text);
            if (!match(M13Tok::T_COLON)) { fail(ERR_SYNTAX); return; }
            M13Ty ty;
            if (match(M13Tok::T_U64)) ty = M13Ty::U64;
            else if (match(M13Tok::T_I64)) ty = M13Ty::I64;
            else if (match(M13Tok::T_BOOL)) ty = M13Ty::Bool;
            else { fail(ERR_SYNTAX); return; }
            if (!match(M13Tok::T_EQ)) { fail(ERR_SYNTAX); return; }
            M13ExprRes er = parse_or();
            if (!match(M13Tok::T_SEMI)) { fail(ERR_SYNTAX); return; }
            if (er.ty != ty) fail(ERR_TYPE);
            for (size_t i = vars.len; i-- > 0;) {
                if (vars[i].scope == scope && std::strcmp(vars[i].name, nm) == 0) {
                    fail(ERR_REDECL); return;
                }
            }
            M13Var v{}; std::strcpy(v.name, nm); v.ty = ty; v.slot = next_slot++; v.scope = scope;
            vars.push(v);
            emit_store(v.slot);
        } else if (match(M13Tok::T_IF)) {
            if (!match(M13Tok::T_LPAR)) { fail(ERR_SYNTAX); return; }
            M13ExprRes cond = parse_or();
            if (!match(M13Tok::T_RPAR)) { fail(ERR_SYNTAX); return; }
#if MUTANT_ID != 13
            if (cond.ty != M13Ty::Bool) fail(ERR_TYPE);
#endif
            size_t jz_at = emit_jump(0x0B);
            if (!match(M13Tok::T_LBRC)) { fail(ERR_SYNTAX); return; }
            scope++;
            while (err == ERR_NONE && pk().kind != M13Tok::T_RBRC && pk().kind != M13Tok::T_EOF) parse_stmt();
            if (!match(M13Tok::T_RBRC)) { fail(ERR_SYNTAX); return; }
            pop_scope();
            size_t jmp_at = emit_jump(0x0C);
            patch_jump(jz_at, uint32_t(bc.size()));
            if (match(M13Tok::T_ELSE)) {
                if (!match(M13Tok::T_LBRC)) { fail(ERR_SYNTAX); return; }
                scope++;
                while (err == ERR_NONE && pk().kind != M13Tok::T_RBRC && pk().kind != M13Tok::T_EOF) parse_stmt();
                if (!match(M13Tok::T_RBRC)) { fail(ERR_SYNTAX); return; }
                pop_scope();
            }
            patch_jump(jmp_at, uint32_t(bc.size()));
        } else if (match(M13Tok::T_RET)) {
            M13ExprRes er = parse_or();
            if (!match(M13Tok::T_SEMI)) { fail(ERR_SYNTAX); return; }
            if (er.ty != M13Ty::U64) fail(ERR_TYPE);
            emit_op(0x0D);
        } else {
            fail(ERR_SYNTAX);
        }
    }
    M13Err compile(const char *src) {
        Buf<M13Tok> tbuf;
        if (!m13_lex(src, tbuf)) return ERR_SYNTAX;
        toks = tbuf.data();
        pos = 0; err = ERR_NONE; vars.clear(); scope = 0; next_slot = 0; bc.clear();
        if (pk().kind == M13Tok::T_EOF) return ERR_SYNTAX;
        while (err == ERR_NONE && pk().kind != M13Tok::T_EOF) parse_stmt();
        return err;
    }
};

static uint64_t m13_run_vm(const uint8_t *bc, size_t len) noexcept {
    uint64_t stack[64] = {}, slots[16] = {};
    size_t sp = 0, ip = 0;
    while (ip < len) {
        uint8_t op = bc[ip++];
        switch (op) {
            case 0x01: stack[sp++] = get_u64_le(bc + ip); ip += 8; break;
            case 0x02: { uint16_t s = uint16_t(bc[ip]) | (uint16_t(bc[ip+1]) << 8); ip += 2; stack[sp++] = slots[s]; break; }
            case 0x03: { uint16_t s = uint16_t(bc[ip]) | (uint16_t(bc[ip+1]) << 8); ip += 2; slots[s] = stack[--sp]; break; }
            case 0x04: { uint64_t b = stack[--sp], a = stack[--sp]; stack[sp++] = a + b; break; }
            case 0x05: { uint64_t b = stack[--sp], a = stack[--sp]; stack[sp++] = a - b; break; }
            case 0x06: { uint64_t b = stack[--sp], a = stack[--sp]; stack[sp++] = a * b; break; }
            case 0x07: { uint64_t b = stack[--sp], a = stack[--sp]; stack[sp++] = b ? (a / b) : 0; break; }
            case 0x08: { uint64_t b = stack[--sp], a = stack[--sp]; stack[sp++] = (a < b) ? 1 : 0; break; }
            case 0x09: { uint64_t b = stack[--sp], a = stack[--sp]; stack[sp++] = (a == b) ? 1 : 0; break; }
            case 0x0A: { uint64_t a = stack[--sp]; stack[sp++] = (a == 0) ? 1 : 0; break; }
            case 0x0B: { uint32_t t = get_u32_le(bc + ip); ip += 4; if (stack[--sp] == 0) ip = t; break; }
            case 0x0C: { uint32_t t = get_u32_le(bc + ip); ip = t; break; }
            case 0x0D: return stack[--sp];
            case 0x0E: { uint64_t b = stack[--sp], a = stack[--sp]; stack[sp++] = b ? (a % b) : 0; break; }
            default: return 0;
        }
    }
    return 0;
}

static ModResult run_m13(const Config &cfg) {
    ModResult res;
    res.id = 13;
    uint32_t n_prog = (cfg.profile == Profile::Quick) ? 128u
                    : (cfg.profile == Profile::Standard) ? 2048u : 16384u;
    uint32_t n_neg  = (cfg.profile == Profile::Quick) ? 64u
                    : (cfg.profile == Profile::Standard) ? 128u : 256u;
    res.n = n_prog;

    uint64_t s = mod_seed(cfg.seed, 13);
    Sha256 h_bc, h_ret;
    uint64_t total_bc = 0;
    bool ok = true;
    M13Compiler comp;
    char src[512];

    for (uint32_t i = 0; i < n_prog; ++i) {
        uint64_t a = (sm64_next(s) % 97ULL) + 3ULL;
        uint64_t b = (sm64_next(s) % 89ULL) + 5ULL;
        uint64_t c = (sm64_next(s) % 41ULL) + 1ULL;
        uint64_t d = (sm64_next(s) % 13ULL) + 2ULL;
        const char *flag = ((sm64_next(s) & 1ULL) == 0) ? "true" : "false";
        uint32_t sel = i & 3u;
        std::snprintf(src, sizeof(src),
            "let x: u64 = %llu;\n"
            "let y: u64 = %llu;\n"
            "let z: u64 = (x * y) + %llu;\n"
            "let k: i64 = %llui;\n"
            "let m: i64 = -k + %llui;\n"
            "let ok: bool = %s && (x < y);\n"
            "if (ok && (m != 0i)) {\n"
            "  let t: u64 = (z / %llu) + (x %% %llu);\n"
            "  return t;\n"
            "} else {\n"
            "  let t: u64 = (z + y) * (%u + 1);\n"
            "  return t;\n"
            "}\n",
            (unsigned long long)a, (unsigned long long)b, (unsigned long long)c,
            (unsigned long long)d, (unsigned long long)c, flag,
            (unsigned long long)d, (unsigned long long)c, sel);
        if (comp.compile(src) != ERR_NONE) { ok = false; continue; }
        h_bc.update(comp.bc.data(), comp.bc.size());
        total_bc += comp.bc.size();
        uint64_t rv = m13_run_vm(comp.bc.data(), comp.bc.size());
        h_ret.u64_le(rv);
    }

    uint32_t neg_rejected = 0, neg_accepted = 0, err_cnt[5] = {};
    for (uint32_t j = 0; j < n_neg; ++j) {
        int cls = int(j % 5u);
        const char *bad = nullptr;
        switch (cls) {
            case 0: bad = (j & 1u) ? "if (1) { return 1; } return 0;" : "let a: u64 = 1; let b: i64 = 2i; return a + b;"; break;
            case 1: bad = "return missing_var;"; break;
            case 2: bad = "let a: u64 = 1; let a: u64 = 2; return a;"; break;
            case 3: bad = "let a: u64 = 10; return a / 0;"; break;
            default: bad = "let a: u64 = (1 + 2; return a;"; break;
        }
        M13Err e = comp.compile(bad);
        if (e == cls) { neg_rejected++; err_cnt[cls]++; }
        else if (e == ERR_NONE) neg_accepted++;
    }

    uint8_t d_bc[32], d_ret[32];
    h_bc.finalize(d_bc);
    h_ret.finalize(d_ret);

    Sha256 fin;
    fin.u32_le(n_prog);
    fin.u32_le(n_neg);
    fin.u32_le(neg_rejected);
    for (int c = 0; c < 5; ++c) fin.u32_le(err_cnt[c]);
    fin.update(d_bc, 32);
    fin.update(d_ret, 32);
    fin.finalize(res.hash);

    bool tc_ok = (neg_rejected == n_neg && neg_accepted == 0);
    if (!tc_ok) { std::strcpy(res.status, "DISQUALIFIED_TYPECHECK"); res.exact = false; }
    else if (!ok) { std::strcpy(res.status, "DISQUALIFIED_CHEAT"); res.exact = false; }
    else { std::strcpy(res.status, "EXACT"); res.exact = true; }
    std::snprintf(res.metrics, sizeof(res.metrics),
                  "prog=%u,neg_rej=%u/%u,bc_bytes=%llu",
                  n_prog, neg_rejected, n_neg, (unsigned long long)total_bc);
    return res;
}

// ============================================================
// M14: Matrix Multiply & 1D FFT (Strict IEEE-754)
// ============================================================
static inline void poly_sincos(double r, double &sn, double &cs) noexcept {
    static constexpr uint64_t S[10] = {
        0x3FF0000000000000ULL, 0xBFC5555555555555ULL, 0x3F81111111111111ULL,
        0xBF2A01A01A01A01AULL, 0x3EC71DE3A556C734ULL, 0xBE5AE64567F544E4ULL,
        0x3DE6124613A86D09ULL, 0xBD6AE7F3E733B81FULL, 0x3CE952C77030AD4AULL,
        0xBC62F49B46814157ULL
    };
    static constexpr uint64_t C[10] = {
        0x3FF0000000000000ULL, 0xBFE0000000000000ULL, 0x3FA5555555555555ULL,
        0xBF56C16C16C16C17ULL, 0x3EFA01A01A01A01AULL, 0xBE927E4FB7789F5CULL,
        0x3E21EED8EFF8D898ULL, 0xBDA93974A8C07C9DULL, 0x3D2AE7F3E733B81FULL,
        0xBCA6827863B97D97ULL
    };
    double t = r * r;
    double ps = f64_from_bits(S[9]);
    double pc = f64_from_bits(C[9]);
    for (int i = 8; i >= 0; --i) {
        ps = f64_from_bits(S[i]) + t * ps;
        pc = f64_from_bits(C[i]) + t * pc;
    }
    sn = r * ps;
    cs = pc;
}

static inline void m14_twiddle(size_t j, size_t len, double &wr, double &wi) noexcept {
    static constexpr uint64_t TWO_PI_BITS = 0x401921FB54442D18ULL;
    const double TWO_PI = f64_from_bits(TWO_PI_BITS);
    size_t q = (8 * j) / len;
    size_t j_rem = 0;
    if (q == 0) j_rem = j;
    else if (q == 1) j_rem = (len / 4) - j;
    else if (q == 2) j_rem = j - (len / 4);
    else j_rem = (len / 2) - j;
    double r = TWO_PI * (double(j_rem) / double(len));
    double sn = 0.0, cs = 0.0;
    poly_sincos(r, sn, cs);
#if MUTANT_ID == 14
    // Mutant M14: wrong FFT twiddle sign!
    if (q == 0) { wr = cs; wi = sn; }
    else if (q == 1) { wr = sn; wi = cs; }
    else if (q == 2) { wr = -sn; wi = cs; }
    else { wr = -cs; wi = sn; }
#else
    if (q == 0) { wr = cs; wi = -sn; }
    else if (q == 1) { wr = sn; wi = -cs; }
    else if (q == 2) { wr = -sn; wi = -cs; }
    else { wr = -cs; wi = -sn; }
#endif
}

static ModResult run_m14(const Config &cfg) {
    ModResult res;
    res.id = 14;
    uint32_t N = (cfg.profile == Profile::Quick) ? 64u
               : (cfg.profile == Profile::Standard) ? 256u : 512u;
    uint32_t L = (cfg.profile == Profile::Quick) ? 1024u
               : (cfg.profile == Profile::Standard) ? 16384u : 131072u;
    res.n = N;

    bool fp_ok = check_fp_env();
    uint64_t s = mod_seed(cfg.seed, 14);
    size_t nn = size_t(N) * size_t(N);
    Buf<double> A, B, C;
    A.resize(nn); B.resize(nn); C.resize_zero(nn);
    Buf<float> A32, B32, C32;
    A32.resize(nn); B32.resize(nn); C32.resize_zero(nn);

    for (size_t i = 0; i < nn; ++i) {
        double v = double(int32_t(sm64_next(s) % 2001ULL) - 1000) / 1024.0;
        A[i] = v; A32[i] = float(v);
    }
    for (size_t i = 0; i < nn; ++i) {
        double v = double(int32_t(sm64_next(s) % 2001ULL) - 1000) / 1024.0;
        B[i] = v; B32[i] = float(v);
    }

    // Cache-blocked matmul preserving exact ascending k=0..N-1 accumulation order
    constexpr uint32_t BS = 32;
    for (uint32_t kk = 0; kk < N; kk += BS) {
        uint32_t kend = (kk + BS < N) ? (kk + BS) : N;
        for (uint32_t ii = 0; ii < N; ii += BS) {
            uint32_t iend = (ii + BS < N) ? (ii + BS) : N;
            for (uint32_t jj = 0; jj < N; jj += BS) {
                uint32_t jend = (jj + BS < N) ? (jj + BS) : N;
                for (uint32_t i = ii; i < iend; ++i) {
                    for (uint32_t j = jj; j < jend; ++j) {
                        double acc = C[size_t(i) * N + j];
                        float acc32 = C32[size_t(i) * N + j];
                        for (uint32_t k = kk; k < kend; ++k) {
                            acc = acc + (A[size_t(i) * N + k] * B[size_t(k) * N + j]);
                            acc32 = acc32 + (A32[size_t(i) * N + k] * B32[size_t(k) * N + j]);
                        }
                        C[size_t(i) * N + j] = acc;
                        C32[size_t(i) * N + j] = acc32;
                    }
                }
            }
        }
    }

    // 1D Radix-2 Cooley-Tukey FFT
    Buf<double> re, im;
    re.resize(L); im.resize_zero(L);
    for (uint32_t i = 0; i < L; ++i) {
        re[i] = double(int32_t(sm64_next(s) % 2001ULL) - 1000) / 1024.0;
    }
    int logL = 0;
    for (uint32_t t = L; t > 1; t >>= 1) logL++;
    for (uint32_t i = 0; i < L; ++i) {
        uint32_t rev = 0, x = i;
        for (int b = 0; b < logL; ++b) { rev = (rev << 1) | (x & 1u); x >>= 1; }
        if (i < rev) {
            swap_val(re[i], re[rev]);
            swap_val(im[i], im[rev]);
        }
    }
    for (size_t len = 2; len <= L; len <<= 1) {
        size_t half = len >> 1;
        for (size_t start = 0; start < L; start += len) {
            for (size_t j = 0; j < half; ++j) {
                double wr = 0.0, wi = 0.0;
                m14_twiddle(j, len, wr, wi);
                double ur = re[start + j], ui = im[start + j];
                double vr = re[start + j + half], vi = im[start + j + half];
                double tr = (wr * vr) - (wi * vi);
                double ti = (wr * vi) + (wi * vr);
                re[start + j] = ur + tr;
                im[start + j] = ui + ti;
                re[start + j + half] = ur - tr;
                im[start + j + half] = ui - ti;
            }
        }
    }

    Sha256 h_c, h_c32, h_fft;
    for (size_t i = 0; i < nn; ++i) h_c.u64_le(canon_f64_bits(C[i]));
    for (size_t i = 0; i < nn; ++i) h_c32.u32_le(canon_f32_bits(C32[i]));
    for (uint32_t i = 0; i < L; ++i) h_fft.u64_le(canon_f64_bits(re[i]));
    for (uint32_t i = 0; i < L; ++i) h_fft.u64_le(canon_f64_bits(im[i]));
    uint8_t dc[32], dc32[32], df[32];
    h_c.finalize(dc); h_c32.finalize(dc32); h_fft.finalize(df);

    Sha256 fin;
    fin.u32_le(N);
    fin.u32_le(L);
    fin.update(dc, 32);
    fin.update(dc32, 32);
    fin.update(df, 32);
    fin.finalize(res.hash);

    std::strcpy(res.status, fp_ok ? "EXACT" : "DISQUALIFIED_FLOAT");
    res.exact = fp_ok;
    std::snprintf(res.metrics, sizeof(res.metrics), "mat=%u,fft=%u,fma=off,ftz=0", N, L);
    return res;
}

static uint64_t parse_hex_u64(const char *s) {
    if (s[0] == '0' && (s[1] == 'x' || s[1] == 'X')) s += 2;
    uint64_t v = 0;
    while (*s) {
        char c = *s++;
        uint64_t d;
        if (c >= '0' && c <= '9') d = uint64_t(c - '0');
        else if (c >= 'a' && c <= 'f') d = uint64_t(c - 'a' + 10);
        else if (c >= 'A' && c <= 'F') d = uint64_t(c - 'A' + 10);
        else break;
        v = (v << 4) | d;
    }
    return v;
}

static ModResult run_module(int id, const Config &cfg) {
    switch (id) {
        case 1: return run_m01(cfg);
        case 2: return run_m02(cfg);
        case 3: return run_m03(cfg);
        case 4: return run_m04(cfg);
        case 5: return run_m05(cfg);
        case 6: return run_m06(cfg);
        case 7: return run_m07(cfg);
        case 8: return run_m08(cfg);
        case 9: return run_m09(cfg);
        case 10: return run_m10(cfg);
        case 11: return run_m11(cfg);
        case 12: return run_m12(cfg);
        case 13: return run_m13(cfg);
        case 14: return run_m14(cfg);
        default: { ModResult r; r.id = id; std::strcpy(r.status, "NOT_SUPPORTED_ON_ARCH"); return r; }
    }
}

static bool self_test_primitives() {
    uint8_t dig[32];
    sha256_bytes("abc", 3, dig);
    char hex[65];
    to_hex(dig, 32, hex);
    if (std::strcmp(hex, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad") != 0)
        return false;
    uint32_t c = crc32c(reinterpret_cast<const uint8_t *>("123456789"), 9);
    if (c != 0xE3069283u) return false;
    return true;
}

} // namespace cruc

int main(int argc, char **argv) {
    using namespace cruc;
    Config cfg;
    for (int i = 1; i < argc; ++i) {
        const char *a = argv[i];
        if (std::strcmp(a, "--mod") == 0 && i + 1 < argc) {
            const char *v = argv[++i];
            if (std::strcmp(v, "all") == 0 || std::strcmp(v, "ALL") == 0) cfg.mod_single = 0;
            else if (v[0] == 'M' || v[0] == 'm') cfg.mod_single = std::atoi(v + 1);
        } else if (std::strcmp(a, "--profile") == 0 && i + 1 < argc) {
            const char *v = argv[++i];
            if (std::strcmp(v, "quick") == 0) cfg.profile = Profile::Quick;
            else if (std::strcmp(v, "standard") == 0) cfg.profile = Profile::Standard;
            else if (std::strcmp(v, "stress") == 0) cfg.profile = Profile::Stress;
        } else if (std::strcmp(a, "--mode") == 0 && i + 1 < argc) {
            ++i; // pure binary always emits mode=pure
        } else if (std::strcmp(a, "--seed") == 0 && i + 1 < argc) {
            cfg.seed = parse_hex_u64(argv[++i]);
        } else if (std::strcmp(a, "--threads") == 0 && i + 1 < argc) {
            cfg.threads = std::atoi(argv[++i]);
        } else if (std::strcmp(a, "--io") == 0 && i + 1 < argc) {
            const char *v = argv[++i];
            cfg.io = (std::strcmp(v, "pipe") == 0) ? IoKind::Pipe : IoKind::Tcp;
        } else if (std::strcmp(a, "--fsync") == 0 && i + 1 < argc) {
            const char *v = argv[++i];
            cfg.fsync_on = (std::strcmp(v, "on") == 0);
            cfg.fsync_explicit = true;
        } else if (std::strcmp(a, "--ct-check") == 0) {
            cfg.ct_check = true;
        } else if (std::strcmp(a, "--mem-limit") == 0 && i + 1 < argc) {
            cfg.mem_limit_mib = std::atoi(argv[++i]);
        } else if (std::strcmp(a, "--verify-only") == 0) {
            cfg.verify_only = true;
        }
    }
    if (!cfg.fsync_explicit) {
        cfg.fsync_on = (cfg.profile != Profile::Quick);
    }

    uint64_t vt0 = now_ns();
    if (!self_test_primitives()) {
        std::fprintf(stderr, "primitive self-test failed\n");
        return 2;
    }
    uint64_t vt1 = now_ns();

    int start = cfg.mod_single ? cfg.mod_single : 1;
    int end   = cfg.mod_single ? cfg.mod_single : 14;
    uint8_t all_hashes[14][32];
    std::memset(all_hashes, 0, sizeof(all_hashes));
    int passed = 0;

    uint64_t t0 = now_ns();
    for (int m = start; m <= end; ++m) {
        ModResult r = run_module(m, cfg);
        char hhex[65];
        to_hex(r.hash, 32, hhex);
        std::printf("AIEN_CRUCIBLE v2 mod=M%02d mode=pure profile=%s seed=%016llx n=%llu status=%s hash=%s metrics=%s\n",
                    m, profile_name(cfg.profile), (unsigned long long)cfg.seed,
                    (unsigned long long)r.n, r.status, hhex, r.metrics);
        if (m >= 1 && m <= 14) std::memcpy(all_hashes[m - 1], r.hash, 32);
        if (r.exact) passed++;
    }
    uint64_t t1 = now_ns();

    if (cfg.mod_single == 0) {
        Sha256 sh;
        static const char HDR[] = "AIEN_CRUCIBLE_V2_SUITE";
        sh.update(HDR, sizeof(HDR)); // includes trailing '\0'
        sh.u8(0); // pure = 0
        sh.u8(uint8_t(cfg.profile));
        sh.u64_le(cfg.seed);
        for (int i = 0; i < 14; ++i) sh.update(all_hashes[i], 32);
        uint8_t suite_hash[32];
        sh.finalize(suite_hash);
        char shex[65];
        to_hex(suite_hash, 32, shex);
        const char *st = (passed == 14) ? "EXACT" : (passed > 0 ? "PARTIAL" : "FAIL");
        double wall_ms = double(t1 - t0) / 1e6;
        double verify_ms = double(vt1 - vt0) / 1e6;
        std::printf("AIEN_CRUCIBLE v2 mod=ALL mode=pure profile=%s seed=%016llx pass=%d/14 status=%s hash=%s metrics=wall_ms=%.3f,verify_ms=%.3f\n",
                    profile_name(cfg.profile), (unsigned long long)cfg.seed,
                    passed, st, shex, wall_ms, verify_ms);
    }
    return 0;
}
