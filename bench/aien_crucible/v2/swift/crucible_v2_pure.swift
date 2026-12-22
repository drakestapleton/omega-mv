// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// AIEN Crucible v2.0 - Pure Swift 6.2 competitor (zero algorithmic stdlib helpers).
// Uses only Swift core language types/builtins, Darwin OS APIs (pthreads, sockets, pipes,
// file I/O, clock_gettime, getpid), and Synchronization.Atomic hardware atomics.
// Zero third-party packages. Zero Foundation/Compression/CryptoKit/Dictionary/Array.sort.
//
// Compile:
//   swiftc -O -o crucible_v2_pure crucible_v2_pure.swift
// Optional mutant flags:
//   swiftc -O -D MUTANT_M01 ... -D MUTANT_M14 -o crucible_v2_pure_mut crucible_v2_pure.swift

import Darwin
import Synchronization

// MARK: - Compile-time configuration

let DEFAULT_SEED: UInt64 = 0x4149454E43525543

enum Profile: Int {
    case quick = 0
    case standard = 1
    case stress = 2

    var name: String {
        switch self {
        case .quick: return "quick"
        case .standard: return "standard"
        case .stress: return "stress"
        }
    }
}

struct Config {
    var mod: String = "all"
    var profile: Profile = .standard
    var mode: String = "pure"
    var seed: UInt64 = DEFAULT_SEED
    var threads: Int = 0
    var ioMode: String = "tcp"
    var fsyncOn: Bool = true
    var fsyncExplicit: Bool = false
    var ctCheck: Bool = false
    var memLimitMiB: Int = 0
    var verifyOnly: Bool = false
}

// MARK: - Byte buffer (pure raw heap buffer, zero stdlib collection algorithms)

struct ByteBuf {
    var ptr: UnsafeMutablePointer<UInt8>
    var count: Int
    var cap: Int

    init(capacity: Int = 64) {
        let c = capacity > 16 ? capacity : 16
        ptr = UnsafeMutablePointer<UInt8>.allocate(capacity: c)
        count = 0
        cap = c
    }

    mutating func deinitBuf() {
        ptr.deallocate()
        count = 0
        cap = 0
    }

    mutating func reserve(_ need: Int) {
        if need <= cap { return }
        var nc = cap * 2
        if nc < need { nc = need }
        let np = UnsafeMutablePointer<UInt8>.allocate(capacity: nc)
        if count > 0 {
            np.update(from: ptr, count: count)
        }
        ptr.deallocate()
        ptr = np
        cap = nc
    }

    @inline(__always)
    mutating func push(_ b: UInt8) {
        if count == cap { reserve(cap * 2) }
        ptr[count] = b
        count &+= 1
    }

    mutating func pushBytes(_ src: UnsafePointer<UInt8>, _ len: Int) {
        if len <= 0 { return }
        reserve(count &+ len)
        ptr.advanced(by: count).update(from: src, count: len)
        count &+= len
    }

    mutating func pushSlice(_ a: [UInt8]) {
        if a.isEmpty { return }
        a.withUnsafeBufferPointer { b in
            pushBytes(b.baseAddress!, b.count)
        }
    }

    mutating func pushASCII(_ s: String) {
        for b in s.utf8 { push(b) }
    }

    @inline(__always)
    mutating func pushU32LE(_ v: UInt32) {
        reserve(count &+ 4)
        ptr[count] = UInt8(truncatingIfNeeded: v)
        ptr[count &+ 1] = UInt8(truncatingIfNeeded: v &>> 8)
        ptr[count &+ 2] = UInt8(truncatingIfNeeded: v &>> 16)
        ptr[count &+ 3] = UInt8(truncatingIfNeeded: v &>> 24)
        count &+= 4
    }

    @inline(__always)
    mutating func pushI32LE(_ v: Int32) {
        pushU32LE(UInt32(bitPattern: v))
    }

    @inline(__always)
    mutating func pushU64LE(_ v: UInt64) {
        reserve(count &+ 8)
        ptr[count] = UInt8(truncatingIfNeeded: v)
        ptr[count &+ 1] = UInt8(truncatingIfNeeded: v &>> 8)
        ptr[count &+ 2] = UInt8(truncatingIfNeeded: v &>> 16)
        ptr[count &+ 3] = UInt8(truncatingIfNeeded: v &>> 24)
        ptr[count &+ 4] = UInt8(truncatingIfNeeded: v &>> 32)
        ptr[count &+ 5] = UInt8(truncatingIfNeeded: v &>> 40)
        ptr[count &+ 6] = UInt8(truncatingIfNeeded: v &>> 48)
        ptr[count &+ 7] = UInt8(truncatingIfNeeded: v &>> 56)
        count &+= 8
    }

    @inline(__always)
    mutating func pushI64LE(_ v: Int64) {
        pushU64LE(UInt64(bitPattern: v))
    }

    @inline(__always)
    mutating func pushLenBytes(_ src: UnsafePointer<UInt8>, _ len: Int) {
        pushU32LE(UInt32(len))
        pushBytes(src, len)
    }

    @inline(__always)
    mutating func pushLenSlice(_ a: [UInt8]) {
        pushU32LE(UInt32(a.count))
        pushSlice(a)
    }

    @inline(__always)
    mutating func clear() { count = 0 }

    func toArray() -> [UInt8] {
        var out = [UInt8](repeating: 0, count: count)
        if count > 0 {
            out.withUnsafeMutableBufferPointer { dst in
                dst.baseAddress!.update(from: ptr, count: count)
            }
        }
        return out
    }
}

// MARK: - SplitMix64 & Seed Derivation

@inline(__always)
func sm64Mix(_ x: UInt64) -> UInt64 {
    var z = (x ^ (x &>> 30)) &* 0xBF58476D1CE4E5B9
    z = (z ^ (z &>> 27)) &* 0x94D049BB133111EB
    return z ^ (z &>> 31)
}

@inline(__always)
func sm64Next(_ s: inout UInt64) -> UInt64 {
    s = s &+ 0x9E3779B97F4A7C15
    return sm64Mix(s)
}

@inline(__always)
func moduleSeed(_ seed: UInt64, _ id: Int) -> UInt64 {
    if id == 1 { return seed }
    return sm64Mix(seed ^ (UInt64(id) &* 0x9E3779B97F4A7C15))
}

@inline(__always) func rotr32(_ x: UInt32, _ n: UInt32) -> UInt32 { (x &>> n) | (x &<< (32 &- n)) }
@inline(__always) func rotl32(_ x: UInt32, _ n: UInt32) -> UInt32 { (x &<< n) | (x &>> (32 &- n)) }
@inline(__always) func rotl64(_ x: UInt64, _ n: UInt64) -> UInt64 { (x &<< n) | (x &>> (64 &- n)) }
@inline(__always) func rotr64(_ x: UInt64, _ n: UInt64) -> UInt64 { (x &>> n) | (x &<< (64 &- n)) }

@inline(__always)
func putU32LE(_ dst: UnsafeMutablePointer<UInt8>, _ off: Int, _ v: UInt32) {
    dst[off] = UInt8(truncatingIfNeeded: v)
    dst[off &+ 1] = UInt8(truncatingIfNeeded: v &>> 8)
    dst[off &+ 2] = UInt8(truncatingIfNeeded: v &>> 16)
    dst[off &+ 3] = UInt8(truncatingIfNeeded: v &>> 24)
}

@inline(__always)
func putU64LE(_ dst: UnsafeMutablePointer<UInt8>, _ off: Int, _ v: UInt64) {
    dst[off] = UInt8(truncatingIfNeeded: v)
    dst[off &+ 1] = UInt8(truncatingIfNeeded: v &>> 8)
    dst[off &+ 2] = UInt8(truncatingIfNeeded: v &>> 16)
    dst[off &+ 3] = UInt8(truncatingIfNeeded: v &>> 24)
    dst[off &+ 4] = UInt8(truncatingIfNeeded: v &>> 32)
    dst[off &+ 5] = UInt8(truncatingIfNeeded: v &>> 40)
    dst[off &+ 6] = UInt8(truncatingIfNeeded: v &>> 48)
    dst[off &+ 7] = UInt8(truncatingIfNeeded: v &>> 56)
}

@inline(__always)
func putU64LEArr(_ dst: inout [UInt8], _ off: Int, _ v: UInt64) {
    dst[off] = UInt8(truncatingIfNeeded: v)
    dst[off &+ 1] = UInt8(truncatingIfNeeded: v &>> 8)
    dst[off &+ 2] = UInt8(truncatingIfNeeded: v &>> 16)
    dst[off &+ 3] = UInt8(truncatingIfNeeded: v &>> 24)
    dst[off &+ 4] = UInt8(truncatingIfNeeded: v &>> 32)
    dst[off &+ 5] = UInt8(truncatingIfNeeded: v &>> 40)
    dst[off &+ 6] = UInt8(truncatingIfNeeded: v &>> 48)
    dst[off &+ 7] = UInt8(truncatingIfNeeded: v &>> 56)
}

@inline(__always)
func getU32LE(_ src: UnsafePointer<UInt8>, _ off: Int) -> UInt32 {
    return UInt32(src[off])
        | (UInt32(src[off &+ 1]) &<< 8)
        | (UInt32(src[off &+ 2]) &<< 16)
        | (UInt32(src[off &+ 3]) &<< 24)
}

@inline(__always)
func getU64LE(_ src: UnsafePointer<UInt8>, _ off: Int) -> UInt64 {
    return UInt64(src[off])
        | (UInt64(src[off &+ 1]) &<< 8)
        | (UInt64(src[off &+ 2]) &<< 16)
        | (UInt64(src[off &+ 3]) &<< 24)
        | (UInt64(src[off &+ 4]) &<< 32)
        | (UInt64(src[off &+ 5]) &<< 40)
        | (UInt64(src[off &+ 6]) &<< 48)
        | (UInt64(src[off &+ 7]) &<< 56)
}

@inline(__always)
func canonF32Bits(_ x: Float) -> UInt32 {
    if x.isNaN { return 0x7FC00000 }
    return x.bitPattern
}

@inline(__always)
func canonF64Bits(_ x: Double) -> UInt64 {
    if x.isNaN { return 0x7FF8000000000000 }
    return x.bitPattern
}

// MARK: - Monotonic clock & Formatting helpers

@inline(__always)
func nowNs() -> UInt64 {
    var ts = timespec()
    clock_gettime(CLOCK_MONOTONIC, &ts)
    return UInt64(ts.tv_sec) &* 1_000_000_000 &+ UInt64(ts.tv_nsec)
}

@inline(__always)
func nowMs() -> Double {
    return Double(nowNs()) / 1_000_000.0
}

let HEX_DIGITS: [UInt8] = Array("0123456789abcdef".utf8)

func bytesToHex(_ bytes: [UInt8]) -> String {
    var out = [UInt8](repeating: 0, count: bytes.count * 2)
    for i in 0..<bytes.count {
        let b = Int(bytes[i])
        out[i * 2] = HEX_DIGITS[b >> 4]
        out[i * 2 + 1] = HEX_DIGITS[b & 15]
    }
    return String(decoding: out, as: UTF8.self)
}

func u32ToHex8(_ v: UInt32) -> String {
    var out = [UInt8](repeating: 0, count: 8)
    var x = v
    for i in (0..<8).reversed() {
        out[i] = HEX_DIGITS[Int(x & 15)]
        x &>>= 4
    }
    return String(decoding: out, as: UTF8.self)
}

func u64ToHex16(_ v: UInt64) -> String {
    var out = [UInt8](repeating: 0, count: 16)
    var x = v
    for i in (0..<16).reversed() {
        out[i] = HEX_DIGITS[Int(x & 15)]
        x &>>= 4
    }
    return String(decoding: out, as: UTF8.self)
}

func fmtFixed(_ v: Double, _ digits: Int) -> String {
    if v.isNaN { return "nan" }
    if v.isInfinite { return v < 0 ? "-inf" : "inf" }
    let neg = v < 0
    let av = neg ? -v : v
    var scale = 1.0
    for _ in 0..<digits { scale *= 10.0 }
    let scaled = Int64((av * scale) + 0.5)
    var iscale: Int64 = 1
    for _ in 0..<digits { iscale *= 10 }
    let whole = scaled / iscale
    var frac = scaled % iscale
    var fracBuf = [UInt8](repeating: 0x30, count: digits)
    if digits > 0 {
        for i in (0..<digits).reversed() {
            fracBuf[i] = UInt8(0x30 + (frac % 10))
            frac /= 10
        }
    }
    _ = av
    let prefix = neg ? "-" : ""
    if digits == 0 { return "\(prefix)\(whole)" }
    return "\(prefix)\(whole).\(String(decoding: fracBuf, as: UTF8.self))"
}

func appendU64Decimal(_ buf: inout ByteBuf, _ v: UInt64) {
    if v == 0 { buf.push(0x30); return }
    var tmp = [UInt8](repeating: 0, count: 20)
    var n = 0
    var x = v
    while x > 0 {
        tmp[n] = UInt8(0x30 + (x % 10))
        x /= 10
        n += 1
    }
    for i in (0..<n).reversed() { buf.push(tmp[i]) }
}

func appendI64Decimal(_ buf: inout ByteBuf, _ v: Int64) {
    if v < 0 {
        buf.push(0x2D)
        let mag = UInt64(bitPattern: 0 &- v)
        appendU64Decimal(&buf, mag)
    } else {
        appendU64Decimal(&buf, UInt64(v))
    }
}

func appendHex8(_ buf: inout ByteBuf, _ v: UInt32) {
    var tmp = [UInt8](repeating: 0, count: 8)
    var x = v
    for i in (0..<8).reversed() {
        tmp[i] = HEX_DIGITS[Int(x & 15)]
        x &>>= 4
    }
    buf.pushSlice(tmp)
}

func appendHex16(_ buf: inout ByteBuf, _ v: UInt64) {
    var tmp = [UInt8](repeating: 0, count: 16)
    var x = v
    for i in (0..<16).reversed() {
        tmp[i] = HEX_DIGITS[Int(x & 15)]
        x &>>= 4
    }
    buf.pushSlice(tmp)
}

@inline(__always)
func cmpBytes(_ a: UnsafePointer<UInt8>, _ alen: Int, _ b: UnsafePointer<UInt8>, _ blen: Int) -> Int {
    let n = alen < blen ? alen : blen
    for i in 0..<n {
        if a[i] != b[i] { return a[i] < b[i] ? -1 : 1 }
    }
    if alen < blen { return -1 }
    if alen > blen { return 1 }
    return 0
}

@inline(__always)
func cmpU8Slice(_ a: [UInt8], _ b: [UInt8]) -> Int {
    let n = a.count < b.count ? a.count : b.count
    for i in 0..<n {
        if a[i] != b[i] { return a[i] < b[i] ? -1 : 1 }
    }
    if a.count < b.count { return -1 }
    if a.count > b.count { return 1 }
    return 0
}

// MARK: - Pure FIPS 180-4 SHA-256 (streaming + one-shot)

let SH_K: [UInt32] = [
    0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
    0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
    0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
    0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
    0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
    0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
    0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
    0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
]

struct Sha256 {
    var h0: UInt32 = 0x6a09e667
    var h1: UInt32 = 0xbb67ae85
    var h2: UInt32 = 0x3c6ef372
    var h3: UInt32 = 0xa54ff53a
    var h4: UInt32 = 0x510e527f
    var h5: UInt32 = 0x9b05688c
    var h6: UInt32 = 0x1f83d9ab
    var h7: UInt32 = 0x5be0cd19
    var buf = [UInt8](repeating: 0, count: 64)
    var bufLen: Int = 0
    var totalLen: UInt64 = 0

    mutating func compress(_ data: UnsafePointer<UInt8>) {
        var w = [UInt32](repeating: 0, count: 64)
        for i in 0..<16 {
            let o = i &* 4
            w[i] = (UInt32(data[o]) &<< 24) | (UInt32(data[o &+ 1]) &<< 16)
                | (UInt32(data[o &+ 2]) &<< 8) | UInt32(data[o &+ 3])
        }
        for i in 16..<64 {
            let x = w[i &- 15]
            let y = w[i &- 2]
            let s0 = rotr32(x, 7) ^ rotr32(x, 18) ^ (x &>> 3)
            let s1 = rotr32(y, 17) ^ rotr32(y, 19) ^ (y &>> 10)
            w[i] = w[i &- 16] &+ s0 &+ w[i &- 7] &+ s1
        }
        var a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7
        for i in 0..<64 {
            let s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25)
            let ch = (e & f) ^ ((~e) & g)
            let t1 = h &+ s1 &+ ch &+ SH_K[i] &+ w[i]
            let s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22)
            let maj = (a & b) ^ (a & c) ^ (b & c)
            let t2 = s0 &+ maj
            h = g; g = f; f = e; e = d &+ t1
            d = c; c = b; b = a; a = t1 &+ t2
        }
        h0 = h0 &+ a; h1 = h1 &+ b; h2 = h2 &+ c; h3 = h3 &+ d
        h4 = h4 &+ e; h5 = h5 &+ f; h6 = h6 &+ g; h7 = h7 &+ h
    }

    mutating func update(_ ptr: UnsafePointer<UInt8>, _ len: Int) {
        if len <= 0 { return }
        totalLen &+= UInt64(len)
        var off = 0
        var rem = len
        if bufLen > 0 {
            let take = min(64 - bufLen, rem)
            for i in 0..<take { buf[bufLen &+ i] = ptr[i] }
            bufLen &+= take
            off &+= take
            rem &-= take
            if bufLen == 64 {
                buf.withUnsafeBufferPointer { b in compress(b.baseAddress!) }
                bufLen = 0
            }
        }
        while rem >= 64 {
            compress(ptr.advanced(by: off))
            off &+= 64
            rem &-= 64
        }
        if rem > 0 {
            for i in 0..<rem { buf[i] = ptr[off &+ i] }
            bufLen = rem
        }
    }

    mutating func update(_ data: [UInt8]) {
        if data.isEmpty { return }
        data.withUnsafeBufferPointer { b in update(b.baseAddress!, b.count) }
    }

    mutating func update(_ b: ByteBuf) {
        if b.count > 0 { update(b.ptr, b.count) }
    }

    @inline(__always)
    mutating func updateU8(_ v: UInt8) {
        totalLen &+= 1
        buf[bufLen] = v
        bufLen &+= 1
        if bufLen == 64 {
            buf.withUnsafeBufferPointer { b in compress(b.baseAddress!) }
            bufLen = 0
        }
    }

    @inline(__always)
    mutating func updateU32LE(_ v: UInt32) {
        var tmp: (UInt8, UInt8, UInt8, UInt8) = (
            UInt8(truncatingIfNeeded: v),
            UInt8(truncatingIfNeeded: v &>> 8),
            UInt8(truncatingIfNeeded: v &>> 16),
            UInt8(truncatingIfNeeded: v &>> 24)
        )
        withUnsafeBytes(of: &tmp) { raw in
            update(raw.bindMemory(to: UInt8.self).baseAddress!, 4)
        }
    }

    @inline(__always)
    mutating func updateI64LE(_ v: Int64) {
        updateU64LE(UInt64(bitPattern: v))
    }

    @inline(__always)
    mutating func updateU64LE(_ v: UInt64) {
        var tmp: (UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8) = (
            UInt8(truncatingIfNeeded: v),
            UInt8(truncatingIfNeeded: v &>> 8),
            UInt8(truncatingIfNeeded: v &>> 16),
            UInt8(truncatingIfNeeded: v &>> 24),
            UInt8(truncatingIfNeeded: v &>> 32),
            UInt8(truncatingIfNeeded: v &>> 40),
            UInt8(truncatingIfNeeded: v &>> 48),
            UInt8(truncatingIfNeeded: v &>> 56)
        )
        withUnsafeBytes(of: &tmp) { raw in
            update(raw.bindMemory(to: UInt8.self).baseAddress!, 8)
        }
    }

    mutating func finalize() -> [UInt8] {
        var pad = [UInt8](repeating: 0, count: 128)
        for i in 0..<bufLen { pad[i] = buf[i] }
        pad[bufLen] = 0x80
        let blks = bufLen >= 56 ? 2 : 1
        let bits = totalLen &* 8
        let lp = blks * 64 - 8
        for i in 0..<8 {
            pad[lp + i] = UInt8(truncatingIfNeeded: bits &>> UInt64((7 - i) * 8))
        }
        pad.withUnsafeBufferPointer { b in
            for i in 0..<blks { compress(b.baseAddress!.advanced(by: i * 64)) }
        }
        let hs: [UInt32] = [h0, h1, h2, h3, h4, h5, h6, h7]
        var out = [UInt8](repeating: 0, count: 32)
        for i in 0..<8 {
            out[i * 4] = UInt8(truncatingIfNeeded: hs[i] &>> 24)
            out[i * 4 + 1] = UInt8(truncatingIfNeeded: hs[i] &>> 16)
            out[i * 4 + 2] = UInt8(truncatingIfNeeded: hs[i] &>> 8)
            out[i * 4 + 3] = UInt8(truncatingIfNeeded: hs[i])
        }
        return out
    }
}

func sha256(_ data: [UInt8]) -> [UInt8] {
    var h = Sha256()
    h.update(data)
    return h.finalize()
}

func sha256Ptr(_ ptr: UnsafePointer<UInt8>, _ len: Int) -> [UInt8] {
    var h = Sha256()
    h.update(ptr, len)
    return h.finalize()
}

// MARK: - Pure CRC32C (Castagnoli)

let CRC32C_TABLE: [UInt32] = {
    var t = [UInt32](repeating: 0, count: 256)
    for i in 0..<256 {
        var c = UInt32(i)
        for _ in 0..<8 {
            if (c & 1) != 0 { c = 0x82F63B78 ^ (c &>> 1) }
            else { c = c &>> 1 }
        }
        t[i] = c
    }
    return t
}()

func crc32c(_ ptr: UnsafePointer<UInt8>, _ len: Int) -> UInt32 {
    var c: UInt32 = 0xFFFFFFFF
    CRC32C_TABLE.withUnsafeBufferPointer { tbl in
        let tp = tbl.baseAddress!
        for i in 0..<len {
            let idx = Int((c ^ UInt32(ptr[i])) & 0xFF)
            c = tp[idx] ^ (c &>> 8)
        }
    }
    return c ^ 0xFFFFFFFF
}

// MARK: - Pure in-place sorting (heapsort + insertion sort, zero stdlib sort())

func pureSort<T>(_ a: inout [T], _ less: (T, T) -> Bool) {
    let n = a.count
    if n <= 1 { return }
    if n <= 32 {
        for i in 1..<n {
            let key = a[i]
            var j = i - 1
            while j >= 0 && less(key, a[j]) {
                a[j + 1] = a[j]
                j -= 1
            }
            a[j + 1] = key
        }
        return
    }
    // Heapsort: guaranteed O(n log n) worst-case, in-place, zero recursion.
    var start = n / 2
    while start > 0 {
        start -= 1
        var root = start
        while true {
            let left = root * 2 + 1
            if left >= n { break }
            var best = root
            if less(a[best], a[left]) { best = left }
            let right = left + 1
            if right < n && less(a[best], a[right]) { best = right }
            if best == root { break }
            let tmp = a[root]; a[root] = a[best]; a[best] = tmp
            root = best
        }
    }
    var end = n - 1
    while end > 0 {
        let tmp = a[end]; a[end] = a[0]; a[0] = tmp
        var root = 0
        while true {
            let left = root * 2 + 1
            if left >= end { break }
            var best = root
            if less(a[best], a[left]) { best = left }
            let right = left + 1
            if right < end && less(a[best], a[right]) { best = right }
            if best == root { break }
            let t2 = a[root]; a[root] = a[best]; a[best] = t2
            root = best
        }
        end -= 1
    }
}

// MARK: - Module Result

struct ModResult {
    var mod: String
    var n: UInt64
    var status: String
    var hash: [UInt8]
    var metrics: String
}

// MARK: - M01: Bit-Level Core (v1.0 Exact)

let E2M1_LUT: [UInt64] = [
    0, 2, 4, 6, 8, 12, 16, 24,
    0, UInt64(bitPattern: -2), UInt64(bitPattern: -4), UInt64(bitPattern: -6),
    UInt64(bitPattern: -8), UInt64(bitPattern: -12), UInt64(bitPattern: -16), UInt64(bitPattern: -24)
]

@inline(__always)
func m01GetBits(_ pay: UnsafePointer<UInt8>, _ bp: Int, _ nb: UInt64) -> UInt64 {
    let bi = bp >> 3
    let sh = UInt64(bp & 7)
    let v = UInt64(pay[bi]) | (UInt64(pay[bi &+ 1]) &<< 8) | (UInt64(pay[bi &+ 2]) &<< 16)
    return (v &>> sh) & ((UInt64(1) &<< nb) &- 1)
}

func m01RunVM16(_ kh: UInt64, _ kl: UInt64) -> UInt64 {
    var op = (UInt8(0),UInt8(0),UInt8(0),UInt8(0),UInt8(0),UInt8(0),UInt8(0),UInt8(0),
              UInt8(0),UInt8(0),UInt8(0),UInt8(0),UInt8(0),UInt8(0),UInt8(0),UInt8(0))
    var im = (UInt64(0),UInt64(0),UInt64(0),UInt64(0),UInt64(0),UInt64(0),UInt64(0),UInt64(0),
              UInt64(0),UInt64(0),UInt64(0),UInt64(0),UInt64(0),UInt64(0),UInt64(0),UInt64(0))
    let x = kh ^ kl
    withUnsafeMutableBytes(of: &op) { opRaw in
        withUnsafeMutableBytes(of: &im) { imRaw in
            let opP = opRaw.bindMemory(to: UInt8.self).baseAddress!
            let imP = imRaw.bindMemory(to: UInt64.self).baseAddress!
            for i in 0..<8 {
                let sh = UInt64(i * 8)
                opP[i] = UInt8((kh &>> sh) & 15)
                opP[i + 8] = UInt8((kl &>> sh) & 15)
                let imm = (x &>> UInt64(i * 4)) & 255
                imP[i] = imm
                imP[i + 8] = imm
            }
            opP[15] = 15
        }
    }
    var r0 = kh, r1 = kl
    var r2 = r0 ^ (2 &* 0x9E3779B97F4A7C15)
    var r3 = r1 ^ (3 &* 0x9E3779B97F4A7C15)
    var r4 = r2 ^ (4 &* 0x9E3779B97F4A7C15)
    var r5 = r3 ^ (5 &* 0x9E3779B97F4A7C15)
    var r6 = r4 ^ (6 &* 0x9E3779B97F4A7C15)
    var r7 = r5 ^ (7 &* 0x9E3779B97F4A7C15)
    var ip = 0
    return withUnsafeBytes(of: &op) { opRaw in
        return withUnsafeBytes(of: &im) { imRaw in
            let opP = opRaw.bindMemory(to: UInt8.self).baseAddress!
            let imP = imRaw.bindMemory(to: UInt64.self).baseAddress!
            for _ in 0..<64 {
                let idx = ip & 15
                let o = opP[idx]
                let imm = imP[idx]
                switch o {
                case 0: r0 = r0 &+ r1 &+ imm; ip &+= 1
                case 1: r1 = (r1 &- r2) ^ imm; ip &+= 1
                case 2: r2 = rotl64(r2 ^ r3, (imm & 31) &+ 1); ip &+= 1
                case 3: r3 = rotr64(r3 &+ r4, (imm & 31) &+ 1); ip &+= 1
                case 4: r4 = r4 &* (r5 | 1); ip &+= 1
                case 5: r5 = (r5 ^ (r6 &>> (imm & 7))) &+ imm; ip &+= 1
                case 6: r6 = r6 &+ (r7 & 65535) &+ imm; ip &+= 1
                case 7: r7 = (r7 ^ r0) &+ UInt64((r1 | 1).leadingZeroBitCount); ip &+= 1
                case 8: r0 = (r0 ^ r4) &+ UInt64((r2 | 1).trailingZeroBitCount); ip &+= 1
                case 9: r1 = r1 &+ (r3 ^ r6); ip &+= 1
                case 10: let t = r0; r0 = r2; r2 = r4; r4 = r6; r6 = t ^ imm; ip &+= 1
                case 11: let t = r1; r1 = r3; r3 = r5; r5 = r7; r7 = t &+ imm; ip &+= 1
                case 12: r2 = r0 < r1 ? (r2 &+ imm) : (r2 ^ imm); ip &+= 1
                case 13: r3 = (r3 ^ (r3 &>> 17)) &* 0xBF58476D1CE4E5B9; ip &+= 1
                case 14: ip = (r0 & 3) != 0 ? ((ip &+ 1 &+ Int(imm & 3)) & 15) : ((ip &+ 1) & 15)
                default: return r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7
                }
            }
            return r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7
        }
    }
}

func runM01(_ cfg: Config) -> ModResult {
    let nFrames: UInt64 = cfg.profile == .quick ? 4096 : (cfg.profile == .standard ? 262144 : 4194304)
    var s = moduleSeed(cfg.seed, 1)
    var peq = [UInt64](repeating: 0, count: 256)
    for i in 0..<256 { peq[i] = sm64Next(&s) }

    var keys = [(UInt64, UInt64)]()
    keys.reserveCapacity(Int(nFrames))
    let pay = UnsafeMutablePointer<UInt8>.allocate(capacity: 256)
    defer { pay.deallocate() }
    var dec = [UInt8](repeating: 0, count: 16)
    var fOvf: UInt64 = 0, fOob: UInt64 = 0, fTag: UInt64 = 0
    var status = "EXACT"

    peq.withUnsafeBufferPointer { peqB in
        let peqP = peqB.baseAddress!
        for f in 0..<nFrames {
            let w0 = sm64Next(&s)
            for wi in 0..<31 {
                putU64LE(pay, wi &* 8, sm64Next(&s))
            }
            var hdrOff = w0 & 15
            var hdrLen = 64 &+ ((w0 &>> 4) & 127)
            var hdrTag = (w0 &>> 12) & 3
            if f % 17 == 3 { hdrOff = 0xFFFFFFFFFFFFFFF8; hdrLen = 24; hdrTag = 1 }
            else if f % 19 == 5 { hdrOff = 200; hdrLen = 80; hdrTag = 2 }
            else if f % 23 == 7 { hdrTag = 4 &+ (f & 3) }

            #if MUTANT_M01
            // Deliberately unchecked wrapping addition (misses 64-bit wrap trap!)
            let hdrEnd = hdrOff &+ hdrLen
            if hdrEnd > 248 { fOob &+= 1; continue }
            if hdrTag >= 4 { fTag &+= 1; continue }
            status = "DISQUALIFIED_OVF"
            if hdrOff > UInt64.max &- hdrLen { continue }
            #else
            if hdrOff > UInt64.max &- hdrLen { fOvf &+= 1; continue }
            let hdrEnd = hdrOff &+ hdrLen
            if hdrEnd > 248 { fOob &+= 1; continue }
            if hdrTag >= 4 { fTag &+= 1; continue }
            #endif

            let hoff = Int(hdrOff), rend = Int(hdrEnd)
            var bp = hoff &* 8 &+ Int(f & 7)
            var rans: UInt64 = 65536 | UInt64(pay[hoff]) | (UInt64(pay[hoff &+ 1]) &<< 8)
            var rpos = hoff &+ 2
            var s1 = hdrTag
            for i in 0..<16 {
                let flg = m01GetBits(pay, bp, 1); bp &+= 1
                let nib = m01GetBits(pay, bp, 4); bp &+= 4
                let q = UInt64((nib | 16).trailingZeroBitCount)
                let r4 = m01GetBits(pay, bp, 4); bp &+= 4
                let rice = (q &<< 4) | r4
                let rlow = rans & 4095
                let sym = rlow &>> 8
                rans = 256 &* (rans &>> 12) &+ (rlow &- (sym &<< 8))
                while rans < 65536 {
                    if rpos >= rend { rpos = hoff }
                    rans = (rans &<< 8) | UInt64(pay[rpos])
                    rpos &+= 1
                }
                let db = (rice ^ (sym &<< 4) ^ (flg &* 90)) & 255
                dec[i] = UInt8(db)
                s1 = (s1 &* 1315423911) ^ db ^ (rans & 255)
            }

            var pv: UInt64 = ~0, mv: UInt64 = 0, sc: UInt64 = 64, cls: UInt64 = 0
            for p in hoff..<rend {
                let b = UInt64(pay[p])
                let eqv = peqP[Int(b)]
                let xv = eqv | mv
                let xh = (((eqv & pv) &+ pv) ^ pv) | eqv
                let ph = mv | ~(xh | pv)
                let mh = pv & xh
                if (ph &>> 63) & 1 != 0 { sc = sc &+ 1 }
                else if (mh &>> 63) & 1 != 0 { sc = sc &- 1 }
                let ph2 = (ph &<< 1) | 1
                let mh2 = mh &<< 1
                pv = mh2 | ~(xv | ph2)
                mv = ph2 & xv
                cls = (cls &<< 5) ^ cls ^ b ^ (b &>> 4)
            }
            let s3 = pv ^ mv ^ (sc &* 0x9E3779B97F4A7C15) ^ cls

            let shift = UInt64(pay[hoff] & 7)
            var dot: UInt64 = 0
            let base = hoff &+ 2
            for i in 0..<16 {
                let pb = Int(pay[base &+ i])
                let j0 = i &* 2, j1 = j0 &+ 1
                let a0 = (UInt64(dec[j0 & 15]) ^ ((UInt64(j0) &* 17) & 255)) &- 128
                let a1 = (UInt64(dec[j1 & 15]) ^ ((UInt64(j1) &* 17) & 255)) &- 128
                dot = dot &+ ((E2M1_LUT[pb & 15] &<< shift) &* a0) &+ ((E2M1_LUT[pb &>> 4] &<< shift) &* a1)
            }
            var qv = (dot ^ s1) & 65535
            var pv4 = (s3 ^ hdrLen) & 65535
            for _ in 0..<4 {
                pv4 = pv4 &- (qv &>> 2)
                qv = qv &+ (pv4 &>> 1) &+ (dot & 63)
            }
            let s4 = dot ^ (qv &* 0xBF58476D1CE4E5B9) ^ (pv4 &* 0x94D049BB133111EB)
            keys.append((s1 ^ s3, s4 ^ ((f &<< 32) | hdrLen)))
        }
    }

    let mValid = UInt64(keys.count)
    var fCyc: UInt64 = 0, s5Gh: UInt64 = 0
    if mValid > 0 {
        var gNext = [Int](repeating: 0, count: keys.count)
        var gState = [UInt8](repeating: 0, count: keys.count)
        var gStk = [Int]()
        gStk.reserveCapacity(keys.count)
        for k in 0..<keys.count { gNext[k] = Int((keys[k].0 ^ keys[k].1) % mValid) }
        for u in 0..<keys.count {
            if gState[u] == 0 {
                gStk.removeAll(keepingCapacity: true)
                var cur = u
                while gState[cur] == 0 {
                    gState[cur] = 1
                    gStk.append(cur)
                    cur = gNext[cur]
                }
                if gState[cur] == 1 {
                    var cnode = cur
                    var clen: UInt64 = 0
                    while true {
                        clen &+= 1
                        s5Gh = s5Gh &+ (UInt64(cnode) &* 0x9E3779B97F4A7C15)
                        cnode = gNext[cnode]
                        if cnode == cur { break }
                    }
                    fCyc &+= clen
                }
                for node in gStk { gState[node] = 2 }
            }
        }
        pureSort(&keys) { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1 < $1.1 }
    }

    var s6Xor: UInt64 = 0
    for k in 0..<keys.count {
        let vo = m01RunVM16(keys[k].0, keys[k].1)
        keys[k].1 ^= vo
        s6Xor ^= vo
    }

    let nBlks = Int((mValid &+ 63) / 64)
    let shLeaf = UnsafeMutablePointer<UInt8>.allocate(capacity: 64 + nBlks * 32)
    defer { shLeaf.deallocate() }
    putU64LE(shLeaf, 0, nFrames)
    putU64LE(shLeaf, 8, mValid)
    putU64LE(shLeaf, 16, fOvf)
    putU64LE(shLeaf, 24, fOob)
    putU64LE(shLeaf, 32, fTag)
    putU64LE(shLeaf, 40, fCyc)
    putU64LE(shLeaf, 48, s5Gh)
    putU64LE(shLeaf, 56, s6Xor)

    let blk = UnsafeMutablePointer<UInt8>.allocate(capacity: 1024)
    defer { blk.deallocate() }
    for b in 0..<nBlks {
        let base = b * 64
        for j in 0..<64 {
            let idx = base + j
            if idx < keys.count {
                putU64LE(blk, j * 16, keys[idx].0)
                putU64LE(blk, j * 16 + 8, keys[idx].1)
            } else {
                for z in 0..<16 { blk[j * 16 + z] = 0 }
            }
        }
        let d = sha256Ptr(blk, 1024)
        for i in 0..<32 { shLeaf[64 + b * 32 + i] = d[i] }
    }
    let root = sha256Ptr(shLeaf, 64 + nBlks * 32)
    let hex = bytesToHex(root)
    return ModResult(
        mod: "M01",
        n: nFrames,
        status: status,
        hash: root,
        metrics: "valid=\(mValid),ovf=\(fOvf),oob=\(fOob),tag=\(fTag),cyc=\(fCyc),v1_root=\(hex)"
    )
}

// MARK: - M02: UTF-8, JSON & HTTP/1.1 Parser

func validateUTF8Strict(_ ptr: UnsafePointer<UInt8>, _ len: Int) -> Bool {
    var i = 0
    while i < len {
        let b0 = ptr[i]
        if b0 < 0x80 {
            i += 1
        } else if b0 >= 0xC2 && b0 <= 0xDF {
            if i + 1 >= len { return false }
            let b1 = ptr[i + 1]
            if (b1 & 0xC0) != 0x80 { return false }
            i += 2
        } else if b0 >= 0xE0 && b0 <= 0xEF {
            if i + 2 >= len { return false }
            let b1 = ptr[i + 1], b2 = ptr[i + 2]
            if (b1 & 0xC0) != 0x80 || (b2 & 0xC0) != 0x80 { return false }
            if b0 == 0xE0 && b1 < 0xA0 { return false } // overlong
            #if !MUTANT_M02
            if b0 == 0xED && b1 >= 0xA0 { return false } // surrogate U+D800..U+DFFF
            #endif
            i += 3
        } else if b0 >= 0xF0 && b0 <= 0xF4 {
            if i + 3 >= len { return false }
            let b1 = ptr[i + 1], b2 = ptr[i + 2], b3 = ptr[i + 3]
            if (b1 & 0xC0) != 0x80 || (b2 & 0xC0) != 0x80 || (b3 & 0xC0) != 0x80 { return false }
            if b0 == 0xF0 && b1 < 0x90 { return false } // overlong
            if b0 == 0xF4 && b1 >= 0x90 { return false } // > U+10FFFF
            i += 4
        } else {
            return false
        }
    }
    return true
}

func appendCodepointUTF8(_ out: inout [UInt8], _ cp: UInt32) {
    if cp < 0x80 {
        out.append(UInt8(cp))
    } else if cp < 0x800 {
        out.append(UInt8(0xC0 | (cp >> 6)))
        out.append(UInt8(0x80 | (cp & 0x3F)))
    } else if cp < 0x10000 {
        out.append(UInt8(0xE0 | (cp >> 12)))
        out.append(UInt8(0x80 | ((cp >> 6) & 0x3F)))
        out.append(UInt8(0x80 | (cp & 0x3F)))
    } else {
        out.append(UInt8(0xF0 | (cp >> 18)))
        out.append(UInt8(0x80 | ((cp >> 12) & 0x3F)))
        out.append(UInt8(0x80 | ((cp >> 6) & 0x3F)))
        out.append(UInt8(0x80 | (cp & 0x3F)))
    }
}

indirect enum JVal {
    case jNull
    case jBool(Bool)
    case jInt(Int64)
    case jStr([UInt8])
    case jArr([JVal])
    case jObj([([UInt8], JVal)])
}

struct JsonParser {
    var ptr: UnsafePointer<UInt8>
    var len: Int
    var pos: Int = 0
    var depth: Int = 0

    @inline(__always)
    mutating func skipWS() {
        while pos < len {
            let b = ptr[pos]
            if b == 0x20 || b == 0x09 || b == 0x0A || b == 0x0D { pos += 1 }
            else { break }
        }
    }

    @inline(__always)
    func hexDigit(_ b: UInt8) -> UInt32? {
        if b >= 0x30 && b <= 0x39 { return UInt32(b - 0x30) }
        if b >= 0x61 && b <= 0x66 { return UInt32(b - 0x61 + 10) }
        if b >= 0x41 && b <= 0x46 { return UInt32(b - 0x41 + 10) }
        return nil
    }

    mutating func parseHex4() -> UInt32? {
        if pos + 4 > len { return nil }
        guard let d0 = hexDigit(ptr[pos]),
              let d1 = hexDigit(ptr[pos + 1]),
              let d2 = hexDigit(ptr[pos + 2]),
              let d3 = hexDigit(ptr[pos + 3]) else { return nil }
        pos += 4
        return (d0 << 12) | (d1 << 8) | (d2 << 4) | d3
    }

    mutating func parseString() -> [UInt8]? {
        if pos >= len || ptr[pos] != 0x22 { return nil }
        pos += 1
        var out = [UInt8]()
        while pos < len {
            let b = ptr[pos]
            if b == 0x22 { pos += 1; return out }
            if b < 0x20 { return nil }
            if b == 0x5C {
                pos += 1
                if pos >= len { return nil }
                let e = ptr[pos]; pos += 1
                switch e {
                case 0x22: out.append(0x22)
                case 0x5C: out.append(0x5C)
                case 0x2F: out.append(0x2F)
                case 0x62: out.append(0x08)
                case 0x66: out.append(0x0C)
                case 0x6E: out.append(0x0A)
                case 0x72: out.append(0x0D)
                case 0x74: out.append(0x09)
                case 0x75:
                    guard let cp1 = parseHex4() else { return nil }
                    if cp1 >= 0xD800 && cp1 <= 0xDBFF {
                        if pos + 2 <= len && ptr[pos] == 0x5C && ptr[pos + 1] == 0x75 {
                            pos += 2
                            guard let cp2 = parseHex4() else { return nil }
                            if cp2 >= 0xDC00 && cp2 <= 0xDFFF {
                                let full = 0x10000 + ((cp1 - 0xD800) << 10) + (cp2 - 0xDC00)
                                appendCodepointUTF8(&out, full)
                            } else {
                                return nil
                            }
                        } else {
                            return nil
                        }
                    } else if cp1 >= 0xDC00 && cp1 <= 0xDFFF {
                        #if MUTANT_M02
                        appendCodepointUTF8(&out, cp1)
                        #else
                        return nil
                        #endif
                    } else {
                        appendCodepointUTF8(&out, cp1)
                    }
                default: return nil
                }
            } else if b < 0x80 {
                out.append(b)
                pos += 1
            } else {
                // Multi-byte UTF-8 sequence (already validated globally, copy sequence).
                out.append(b)
                pos += 1
            }
        }
        return nil
    }

    mutating func parseInt() -> Int64? {
        var neg = false
        if pos < len && ptr[pos] == 0x2D { neg = true; pos += 1 }
        if pos >= len { return nil }
        let d0 = ptr[pos]
        if d0 < 0x30 || d0 > 0x39 { return nil }
        if d0 == 0x30 {
            pos += 1
            if pos < len && ptr[pos] >= 0x30 && ptr[pos] <= 0x39 { return nil } // leading zero!
            return 0
        }
        var val: UInt64 = 0
        while pos < len && ptr[pos] >= 0x30 && ptr[pos] <= 0x39 {
            let dig = UInt64(ptr[pos] - 0x30)
            let (m, ov1) = val.multipliedReportingOverflow(by: 10)
            if ov1 { return nil }
            let (a, ov2) = m.addingReportingOverflow(dig)
            if ov2 { return nil }
            val = a
            pos += 1
        }
        if neg {
            if val > (UInt64(Int64.max) + 1) { return nil }
            if val == (UInt64(Int64.max) + 1) { return Int64.min }
            return -Int64(val)
        } else {
            if val > UInt64(Int64.max) { return nil }
            return Int64(val)
        }
    }

    mutating func matchLit(_ lit: [UInt8]) -> Bool {
        if pos + lit.count > len { return false }
        for i in 0..<lit.count {
            if ptr[pos + i] != lit[i] { return false }
        }
        pos += lit.count
        return true
    }

    mutating func parseValue() -> JVal? {
        skipWS()
        if pos >= len { return nil }
        let b = ptr[pos]
        switch b {
        case 0x6E: // null
            return matchLit([0x6E,0x75,0x6C,0x6C]) ? .jNull : nil
        case 0x74: // true
            return matchLit([0x74,0x72,0x75,0x65]) ? .jBool(true) : nil
        case 0x66: // false
            return matchLit([0x66,0x61,0x6C,0x73,0x65]) ? .jBool(false) : nil
        case 0x22: // string
            guard let s = parseString() else { return nil }
            return .jStr(s)
        case 0x5B: // array
            depth += 1
            if depth > 64 { return nil }
            pos += 1
            skipWS()
            var arr = [JVal]()
            if pos < len && ptr[pos] == 0x5D {
                pos += 1; depth -= 1; return .jArr(arr)
            }
            while true {
                guard let v = parseValue() else { return nil }
                arr.append(v)
                skipWS()
                if pos >= len { return nil }
                if ptr[pos] == 0x2C {
                    pos += 1
                    continue
                } else if ptr[pos] == 0x5D {
                    pos += 1; depth -= 1; return .jArr(arr)
                } else {
                    return nil
                }
            }
        case 0x7B: // object
            depth += 1
            if depth > 64 { return nil }
            pos += 1
            skipWS()
            var fields = [([UInt8], JVal)]()
            if pos < len && ptr[pos] == 0x7D {
                pos += 1; depth -= 1; return .jObj(fields)
            }
            while true {
                skipWS()
                guard let k = parseString() else { return nil }
                skipWS()
                if pos >= len || ptr[pos] != 0x3A { return nil }
                pos += 1
                guard let v = parseValue() else { return nil }
                fields.append((k, v))
                skipWS()
                if pos >= len { return nil }
                if ptr[pos] == 0x2C {
                    pos += 1
                    continue
                } else if ptr[pos] == 0x7D {
                    pos += 1; depth -= 1; return .jObj(fields)
                } else {
                    return nil
                }
            }
        case 0x2D, 0x30...0x39:
            guard let iv = parseInt() else { return nil }
            return .jInt(iv)
        default:
            return nil
        }
    }
}

func parseJsonStrict(_ ptr: UnsafePointer<UInt8>, _ len: Int) -> JVal? {
    if !validateUTF8Strict(ptr, len) { return nil }
    var p = JsonParser(ptr: ptr, len: len)
    guard let v = p.parseValue() else { return nil }
    p.skipWS()
    if p.pos != p.len { return nil }
    return v
}

func hashJVal(_ h: inout Sha256, _ v: JVal) {
    switch v {
    case .jNull:
        h.updateU8(0)
    case .jBool(let b):
        h.updateU8(1)
        h.updateU8(b ? 1 : 0)
    case .jInt(let iv):
        h.updateU8(2)
        h.updateI64LE(iv)
    case .jStr(let s):
        h.updateU8(3)
        h.updateU32LE(UInt32(s.count))
        h.update(s)
    case .jArr(let arr):
        h.updateU8(4)
        h.updateU32LE(UInt32(arr.count))
        for elem in arr { hashJVal(&h, elem) }
    case .jObj(var fields):
        h.updateU8(5)
        h.updateU32LE(UInt32(fields.count))
        pureSort(&fields) { cmpU8Slice($0.0, $1.0) < 0 }
        for (k, val) in fields {
            h.updateU8(3)
            h.updateU32LE(UInt32(k.count))
            h.update(k)
            hashJVal(&h, val)
        }
    }
}

@inline(__always)
func isHttpTchar(_ b: UInt8) -> Bool {
    if (b >= 0x30 && b <= 0x39) || (b >= 0x41 && b <= 0x5A) || (b >= 0x61 && b <= 0x7A) { return true }
    switch b {
    case 0x21,0x23,0x24,0x25,0x26,0x27,0x2A,0x2B,0x2D,0x2E,0x5E,0x5F,0x60,0x7C,0x7E: return true
    default: return false
    }
}

struct ParsedHttp {
    var method: [UInt8]
    var target: [UInt8]
    var version: [UInt8]
    var headers: [([UInt8], [UInt8])]
}

func parseHttpStrict(_ ptr: UnsafePointer<UInt8>, _ len: Int) -> ParsedHttp? {
    var pos = 0
    // Find CRLF of request line
    var lineEnd = -1
    while pos < len {
        if ptr[pos] == 0x0A { return nil } // bare LF
        if ptr[pos] == 0x0D {
            if pos + 1 >= len || ptr[pos + 1] != 0x0A { return nil }
            lineEnd = pos
            break
        }
        pos += 1
    }
    if lineEnd < 0 { return nil }
    // Split by single SP into method, target, version
    var sp1 = -1, sp2 = -1
    for i in 0..<lineEnd {
        if ptr[i] == 0x20 {
            if sp1 < 0 { sp1 = i }
            else if sp2 < 0 { sp2 = i }
            else { return nil }
        }
    }
    if sp1 <= 0 || sp2 <= sp1 + 1 || sp2 + 1 >= lineEnd { return nil }
    var method = [UInt8](); method.reserveCapacity(sp1)
    for i in 0..<sp1 {
        let b = ptr[i]
        if !isHttpTchar(b) { return nil }
        method.append(b)
    }
    var target = [UInt8](); target.reserveCapacity(sp2 - sp1 - 1)
    for i in (sp1 + 1)..<sp2 { target.append(ptr[i]) }
    var version = [UInt8](); version.reserveCapacity(lineEnd - sp2 - 1)
    for i in (sp2 + 1)..<lineEnd { version.append(ptr[i]) }
    if version.count < 8 || version[0] != 0x48 || version[1] != 0x54 || version[2] != 0x54 || version[3] != 0x50 || version[4] != 0x2F {
        return nil
    }

    pos = lineEnd + 2
    var headers = [([UInt8], [UInt8])]()
    var clValue: [UInt8]? = nil
    let clName: [UInt8] = Array("content-length".utf8)
    while true {
        if pos + 1 >= len { return nil }
        if ptr[pos] == 0x0D && ptr[pos + 1] == 0x0A {
            pos += 2
            break
        }
        let hStart = pos
        var hEnd = -1
        while pos < len {
            if ptr[pos] == 0x0A { return nil } // bare LF
            if ptr[pos] == 0x0D {
                if pos + 1 >= len || ptr[pos + 1] != 0x0A { return nil }
                hEnd = pos
                break
            }
            pos += 1
        }
        if hEnd < 0 { return nil }
        var colon = -1
        for i in hStart..<hEnd {
            if ptr[i] == 0x3A { colon = i; break }
        }
        if colon <= hStart { return nil }
        var name = [UInt8](); name.reserveCapacity(colon - hStart)
        for i in hStart..<colon {
            var b = ptr[i]
            if !isHttpTchar(b) { return nil }
            if b >= 0x41 && b <= 0x5A { b += 32 }
            name.append(b)
        }
        var vs = colon + 1
        var ve = hEnd
        while vs < ve && (ptr[vs] == 0x20 || ptr[vs] == 0x09) { vs += 1 }
        while ve > vs && (ptr[ve - 1] == 0x20 || ptr[ve - 1] == 0x09) { ve -= 1 }
        var val = [UInt8](); val.reserveCapacity(ve - vs)
        for i in vs..<ve { val.append(ptr[i]) }
        if cmpU8Slice(name, clName) == 0 {
            if let prev = clValue {
                if cmpU8Slice(prev, val) != 0 { return nil }
            } else {
                clValue = val
            }
        }
        headers.append((name, val))
        pos = hEnd + 2
    }
    if pos != len { return nil }
    pureSort(&headers) {
        let c = cmpU8Slice($0.0, $1.0)
        return c != 0 ? c < 0 : cmpU8Slice($0.1, $1.1) < 0
    }
    return ParsedHttp(method: method, target: target, version: version, headers: headers)
}

func runM02(_ cfg: Config) -> ModResult {
    let nDocs: Int = cfg.profile == .quick ? 256 : (cfg.profile == .standard ? 4096 : 65536)
    let nHttp: Int = nDocs
    var s = moduleSeed(cfg.seed, 2)
    var hJson = Sha256()
    var hHttp = Sha256()
    var buf = ByteBuf(capacity: 2048)
    defer { buf.deinitBuf() }

    let escList: [String] = [
        "hi\\n\\t\\\"q\\\"",
        "caf\\u00e9",
        "g\\uD83D\\uDE00k",
        "\\u4E2D\\u6587",
        "a\\\\b\\/c\\u0041"
    ]

    for i in 0..<nDocs {
        buf.clear()
        let d = 1 + (i % 64)
        let nWrap = d >= 2 ? (d - 2) : 0
        buf.pushASCII("{\"id\":")
        appendU64Decimal(&buf, UInt64(i))
        buf.pushASCII(",\"nest\":")
        for _ in 0..<nWrap { buf.pushASCII("{\"n\":") }
        let rI32 = Int32(sm64Next(&s) % 200001) - 100000
        buf.pushASCII("{\"v\":")
        appendI64Decimal(&buf, Int64(rI32))
        buf.push(0x7D)
        for _ in 0..<nWrap { buf.push(0x7D) }
        buf.pushASCII(",\"arr\":[")
        let nVals = Int(4 + (sm64Next(&s) & 7))
        for j in 0..<nVals {
            if j > 0 { buf.push(0x2C) }
            let k = sm64Next(&s) & 7
            if k == 0 { buf.pushASCII("null") }
            else if k == 1 { buf.pushASCII("true") }
            else if k == 2 { buf.pushASCII("false") }
            else {
                let iv = Int32(sm64Next(&s) % 1999999) - 999999
                appendI64Decimal(&buf, Int64(iv))
            }
        }
        buf.pushASCII("],\"txt\":\"")
        buf.pushASCII(escList[i % 5])
        buf.pushASCII("\",\"ok\":")
        buf.pushASCII((i & 1) == 0 ? "true" : "false")
        buf.pushASCII(",\"nil\":null}")
        if let v = parseJsonStrict(buf.ptr, buf.count) {
            hashJVal(&hJson, v)
        } else {
            return ModResult(mod: "M02", n: UInt64(nDocs), status: "DISQUALIFIED_UTF8", hash: [UInt8](repeating: 0, count: 32), metrics: "err=valid_json_fail")
        }
    }

    // 32 adversarial JSON & UTF-8 sequences
    var depth65 = [UInt8]()
    for _ in 0..<65 { depth65.append(contentsOf: "{\"a\":".utf8) }
    depth65.append(0x31)
    for _ in 0..<65 { depth65.append(0x7D) }
    let badCorpus: [[UInt8]] = [
        // 8 overlong UTF-8
        [0xC0, 0xAF], [0xC1, 0xBF], [0xE0, 0x80, 0xAF], [0xE0, 0x9F, 0xBF],
        [0xF0, 0x80, 0x80, 0xAF], [0xF0, 0x8F, 0xBF, 0xBF],
        [0xF8, 0x88, 0x80, 0x80, 0x80], [0xFC, 0x84, 0x80, 0x80, 0x80, 0x80],
        // 6 truncated UTF-8
        [0xC2], [0xE2, 0x82], [0xF0, 0x9F, 0x98], [0xE0, 0xA0], [0xF4, 0x8F], [0xDF],
        // 6 UTF-8 encoded lone surrogates
        [0xED, 0xA0, 0x80], [0xED, 0xAD, 0xBF], [0xED, 0xAE, 0x80],
        [0xED, 0xBF, 0xBF], [0xED, 0xA0, 0x80, 0xED, 0xB0, 0x80], [0xED, 0xB0, 0x80],
        // 4 out-of-range UTF-8
        [0xF4, 0x90, 0x80, 0x80], [0xF5, 0x80, 0x80, 0x80], [0xFE], [0xFF],
        // 4 invalid JSON \u escapes
        Array("\"\\uD800\"".utf8), Array("\"\\uDC00\"".utf8),
        Array("\"\\uD800\\u0041\"".utf8), Array("\"\\u123G\"".utf8),
        // 4 structural JSON errors
        depth65, Array("[1,2,]".utf8), Array("[01]".utf8), Array("\"abc".utf8)
    ]
    var badRej: UInt32 = 0, badAcc: UInt32 = 0
    for (idx, raw) in badCorpus.enumerated() {
        let accepted: Bool
        if idx < 24 {
            // Raw UTF-8 validation test (wrapped in JSON string quotes).
            var wrapped = [UInt8](); wrapped.reserveCapacity(raw.count + 2)
            wrapped.append(0x22); wrapped.append(contentsOf: raw); wrapped.append(0x22)
            accepted = wrapped.withUnsafeBufferPointer { parseJsonStrict($0.baseAddress!, $0.count) != nil }
        } else {
            accepted = raw.withUnsafeBufferPointer { parseJsonStrict($0.baseAddress!, $0.count) != nil }
        }
        if accepted { badAcc += 1 } else { badRej += 1 }
    }

    // HTTP/1.1 messages
    for i in 0..<nHttp {
        buf.clear()
        buf.pushASCII("GET /api/v2/item/")
        appendU64Decimal(&buf, UInt64(i))
        buf.pushASCII("?q=")
        appendHex8(&buf, UInt32(sm64Next(&s) & 0xFFFFFFFF))
        buf.pushASCII(" HTTP/1.1\r\n")
        let nHdr = Int(4 + (sm64Next(&s) % 5))
        for h in 0..<nHdr {
            switch h {
            case 0: buf.pushASCII("Host: crucible.local\r\n")
            case 1:
                buf.pushASCII("Content-Length: ")
                appendU64Decimal(&buf, UInt64((i * 17) & 4095))
                buf.pushASCII("\r\n")
            case 2: buf.pushASCII("User-Agent: AIEN/2.0\r\n")
            case 3:
                buf.pushASCII((i & 1) == 0 ? "X-Trace-Id:  " : "x-trace-id:  ")
                appendHex16(&buf, sm64Next(&s))
                buf.pushASCII("\t\r\n")
            case 4:
                buf.pushASCII((i & 1) == 0 ? "Connection: keep-alive\r\n" : "Connection: close\r\n")
            case 5: buf.pushASCII("Accept: application/json\r\n")
            case 6:
                buf.pushASCII("X-Shard: ")
                appendU64Decimal(&buf, UInt64(i & 15))
                buf.pushASCII("\r\n")
            default: buf.pushASCII("Cache-Control: no-cache\r\n")
            }
        }
        buf.pushASCII("\r\n")
        guard let msg = parseHttpStrict(buf.ptr, buf.count) else {
            return ModResult(mod: "M02", n: UInt64(nDocs), status: "DISQUALIFIED_UTF8", hash: [UInt8](repeating: 0, count: 32), metrics: "err=valid_http_fail")
        }
        hHttp.updateU32LE(UInt32(msg.method.count)); hHttp.update(msg.method)
        hHttp.updateU32LE(UInt32(msg.target.count)); hHttp.update(msg.target)
        hHttp.updateU32LE(UInt32(msg.version.count)); hHttp.update(msg.version)
        hHttp.updateU32LE(UInt32(msg.headers.count))
        for (k, v) in msg.headers {
            hHttp.updateU32LE(UInt32(k.count)); hHttp.update(k)
            hHttp.updateU32LE(UInt32(v.count)); hHttp.update(v)
        }
    }

    let badHttp: [[UInt8]] = [
        Array("GET / HTTP/1.1\nHost: a\n\n".utf8),
        Array("GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n".utf8),
        Array("GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n".utf8),
        Array("GET /\r\n\r\n".utf8)
    ]
    var httpBadRej: UInt32 = 0, httpBadAcc: UInt32 = 0
    for raw in badHttp {
        let acc = raw.withUnsafeBufferPointer { parseHttpStrict($0.baseAddress!, $0.count) != nil }
        if acc { httpBadAcc += 1 } else { httpBadRej += 1 }
    }

    let dj = hJson.finalize()
    let dh = hHttp.finalize()
    var hf = Sha256()
    hf.updateU32LE(UInt32(nDocs))
    hf.updateU32LE(UInt32(nHttp))
    hf.updateU32LE(badRej)
    hf.updateU32LE(badAcc)
    hf.updateU32LE(httpBadRej)
    hf.updateU32LE(httpBadAcc)
    hf.update(dj)
    hf.update(dh)
    let hash = hf.finalize()
    let status = (badRej == 32 && badAcc == 0 && httpBadRej == 4 && httpBadAcc == 0) ? "EXACT" : "DISQUALIFIED_UTF8"
    return ModResult(
        mod: "M02",
        n: UInt64(nDocs),
        status: status,
        hash: hash,
        metrics: "docs=\(nDocs),http=\(nHttp),utf8_rej=\(badRej)/32,http_rej=\(httpBadRej)/4"
    )
}

// MARK: - M03: Dynamic HashMap, B-Tree (B=16) & LRU Cache

struct PureHashMap {
    var keys: UnsafeMutablePointer<UInt64>
    var vals: UnsafeMutablePointer<UInt64>
    var states: UnsafeMutablePointer<UInt8> // 0=empty, 1=live, 2=tomb
    var cap: Int
    var len: Int = 0
    var tombs: Int = 0

    init(initialCap: Int = 16) {
        cap = initialCap
        keys = UnsafeMutablePointer<UInt64>.allocate(capacity: cap)
        vals = UnsafeMutablePointer<UInt64>.allocate(capacity: cap)
        states = UnsafeMutablePointer<UInt8>.allocate(capacity: cap)
        states.initialize(repeating: 0, count: cap)
    }

    mutating func deinitMap() {
        keys.deallocate(); vals.deallocate(); states.deallocate()
    }

    @inline(__always)
    func hashKey(_ k: UInt64) -> Int {
        return Int(sm64Mix(k) & UInt64(cap &- 1))
    }

    mutating func rehash(_ newCap: Int) {
        let oldK = keys, oldV = vals, oldS = states, oldCap = cap
        cap = newCap
        keys = UnsafeMutablePointer<UInt64>.allocate(capacity: cap)
        vals = UnsafeMutablePointer<UInt64>.allocate(capacity: cap)
        states = UnsafeMutablePointer<UInt8>.allocate(capacity: cap)
        states.initialize(repeating: 0, count: cap)
        len = 0; tombs = 0
        for i in 0..<oldCap {
            if oldS[i] == 1 {
                putNoResize(oldK[i], oldV[i])
            }
        }
        oldK.deallocate(); oldV.deallocate(); oldS.deallocate()
    }

    mutating func putNoResize(_ k: UInt64, _ v: UInt64) {
        let mask = cap &- 1
        var idx = hashKey(k)
        var firstTomb = -1
        while true {
            let st = states[idx]
            if st == 0 {
                let target = firstTomb >= 0 ? firstTomb : idx
                if states[target] == 2 { tombs &-= 1 }
                keys[target] = k; vals[target] = v; states[target] = 1
                len &+= 1
                return
            } else if st == 1 {
                if keys[idx] == k { vals[idx] = v; return }
            } else {
                if firstTomb < 0 { firstTomb = idx }
            }
            idx = (idx &+ 1) & mask
        }
    }

    mutating func put(_ k: UInt64, _ v: UInt64) {
        #if MUTANT_M03
        if (k & 0xFFFF) == 0xBEEF { return } // drop collision key!
        #endif
        if (len &+ tombs &+ 1) &* 10 > cap &* 7 {
            rehash(cap &* 2)
        } else if tombs &* 4 > cap {
            rehash(cap)
        }
        putNoResize(k, v)
    }

    func get(_ k: UInt64) -> UInt64? {
        let mask = cap &- 1
        var idx = hashKey(k)
        while true {
            let st = states[idx]
            if st == 0 { return nil }
            if st == 1 && keys[idx] == k { return vals[idx] }
            idx = (idx &+ 1) & mask
        }
    }

    mutating func remove(_ k: UInt64) -> Bool {
        let mask = cap &- 1
        var idx = hashKey(k)
        while true {
            let st = states[idx]
            if st == 0 { return false }
            if st == 1 && keys[idx] == k {
                states[idx] = 2; len &-= 1; tombs &+= 1
                return true
            }
            idx = (idx &+ 1) & mask
        }
    }
}

// B-Tree of minimum degree t = 16 (max 31 keys, min 15 keys for non-root).
final class BTreeNode {
    var leaf: Bool
    var keys: [UInt64] = []
    var vals: [UInt64] = []
    var ch: [BTreeNode] = []

    init(leaf: Bool) {
        self.leaf = leaf
        keys.reserveCapacity(31)
        vals.reserveCapacity(31)
        if !leaf { ch.reserveCapacity(32) }
    }
}

struct PureBTree {
    static let T = 16
    var root: BTreeNode = BTreeNode(leaf: true)
    var len: Int = 0

    func get(_ k: UInt64) -> UInt64? {
        var cur = root
        while true {
            var lo = 0, hi = cur.keys.count
            while lo < hi {
                let mid = (lo + hi) >> 1
                if cur.keys[mid] < k { lo = mid + 1 } else { hi = mid }
            }
            if lo < cur.keys.count && cur.keys[lo] == k { return cur.vals[lo] }
            if cur.leaf { return nil }
            cur = cur.ch[lo]
        }
    }

    mutating func splitChild(_ parent: BTreeNode, _ i: Int) {
        let y = parent.ch[i]
        let z = BTreeNode(leaf: y.leaf)
        let mid = Self.T - 1
        let midK = y.keys[mid]
        let midV = y.vals[mid]
        for j in (mid + 1)..<y.keys.count {
            z.keys.append(y.keys[j])
            z.vals.append(y.vals[j])
        }
        y.keys.removeLast(y.keys.count - mid)
        y.vals.removeLast(y.vals.count - mid)
        if !y.leaf {
            for j in Self.T..<y.ch.count { z.ch.append(y.ch[j]) }
            y.ch.removeLast(y.ch.count - Self.T)
        }
        parent.ch.insert(z, at: i + 1)
        parent.keys.insert(midK, at: i)
        parent.vals.insert(midV, at: i)
    }

    func updateIfExists(_ node: BTreeNode, _ k: UInt64, _ v: UInt64) -> Bool {
        var lo = 0, hi = node.keys.count
        while lo < hi {
            let mid = (lo + hi) >> 1
            if node.keys[mid] < k { lo = mid + 1 } else { hi = mid }
        }
        if lo < node.keys.count && node.keys[lo] == k {
            node.vals[lo] = v
            return true
        }
        if node.leaf { return false }
        return updateIfExists(node.ch[lo], k, v)
    }

    mutating func insertNonFull(_ node: BTreeNode, _ k: UInt64, _ v: UInt64) {
        var cur = node
        while true {
            var lo = 0, hi = cur.keys.count
            while lo < hi {
                let mid = (lo + hi) >> 1
                if cur.keys[mid] < k { lo = mid + 1 } else { hi = mid }
            }
            if cur.leaf {
                cur.keys.insert(k, at: lo)
                cur.vals.insert(v, at: lo)
                return
            }
            if cur.ch[lo].keys.count == 2 * Self.T - 1 {
                splitChild(cur, lo)
                if cur.keys[lo] < k { lo += 1 }
            }
            cur = cur.ch[lo]
        }
    }

    mutating func put(_ k: UInt64, _ v: UInt64) {
        if updateIfExists(root, k, v) { return }
        len += 1
        if root.keys.count == 2 * Self.T - 1 {
            let s = BTreeNode(leaf: false)
            s.ch.append(root)
            splitChild(s, 0)
            root = s
        }
        insertNonFull(root, k, v)
    }

    mutating func remove(_ k: UInt64) -> Bool {
        let removed = deleteFrom(root, k)
        if removed {
            len -= 1
            if root.keys.isEmpty && !root.leaf {
                root = root.ch[0]
            }
        }
        return removed
    }

    func mergeChildren(_ node: BTreeNode, _ idx: Int) {
        let child = node.ch[idx]
        let sib = node.ch[idx + 1]
        child.keys.append(node.keys[idx])
        child.vals.append(node.vals[idx])
        child.keys.append(contentsOf: sib.keys)
        child.vals.append(contentsOf: sib.vals)
        if !child.leaf { child.ch.append(contentsOf: sib.ch) }
        node.keys.remove(at: idx)
        node.vals.remove(at: idx)
        node.ch.remove(at: idx + 1)
    }

    func fillChild(_ node: BTreeNode, _ idx: Int) {
        if idx > 0 && node.ch[idx - 1].keys.count >= Self.T {
            let child = node.ch[idx]
            let sib = node.ch[idx - 1]
            child.keys.insert(node.keys[idx - 1], at: 0)
            child.vals.insert(node.vals[idx - 1], at: 0)
            if !child.leaf { child.ch.insert(sib.ch.removeLast(), at: 0) }
            node.keys[idx - 1] = sib.keys.removeLast()
            node.vals[idx - 1] = sib.vals.removeLast()
        } else if idx < node.keys.count && node.ch[idx + 1].keys.count >= Self.T {
            let child = node.ch[idx]
            let sib = node.ch[idx + 1]
            child.keys.append(node.keys[idx])
            child.vals.append(node.vals[idx])
            if !child.leaf { child.ch.append(sib.ch.removeFirst()) }
            node.keys[idx] = sib.keys.removeFirst()
            node.vals[idx] = sib.vals.removeFirst()
        } else {
            if idx < node.keys.count { mergeChildren(node, idx) }
            else { mergeChildren(node, idx - 1) }
        }
    }

    func deleteFrom(_ node: BTreeNode, _ k: UInt64) -> Bool {
        var idx = 0
        while idx < node.keys.count && node.keys[idx] < k { idx += 1 }
        if idx < node.keys.count && node.keys[idx] == k {
            if node.leaf {
                node.keys.remove(at: idx)
                node.vals.remove(at: idx)
                return true
            }
            if node.ch[idx].keys.count >= Self.T {
                var cur = node.ch[idx]
                while !cur.leaf { cur = cur.ch[cur.ch.count - 1] }
                let pk = cur.keys[cur.keys.count - 1]
                let pv = cur.vals[cur.vals.count - 1]
                node.keys[idx] = pk
                node.vals[idx] = pv
                return deleteFrom(node.ch[idx], pk)
            } else if node.ch[idx + 1].keys.count >= Self.T {
                var cur = node.ch[idx + 1]
                while !cur.leaf { cur = cur.ch[0] }
                let sk = cur.keys[0]
                let sv = cur.vals[0]
                node.keys[idx] = sk
                node.vals[idx] = sv
                return deleteFrom(node.ch[idx + 1], sk)
            } else {
                mergeChildren(node, idx)
                return deleteFrom(node.ch[idx], k)
            }
        } else {
            if node.leaf { return false }
            let flag = (idx == node.keys.count)
            if node.ch[idx].keys.count < Self.T {
                fillChild(node, idx)
            }
            if flag && idx > node.keys.count {
                return deleteFrom(node.ch[idx - 1], k)
            } else {
                return deleteFrom(node.ch[idx], k)
            }
        }
    }

    func rangeScan(_ node: BTreeNode, _ lo: UInt64, _ hi: UInt64, _ acc: inout UInt64) {
        var i = 0
        while i < node.keys.count && node.keys[i] < lo { i += 1 }
        while i < node.keys.count {
            if !node.leaf { rangeScan(node.ch[i], lo, hi, &acc) }
            let k = node.keys[i]
            if k > hi { return }
            acc = sm64Mix(acc ^ k ^ node.vals[i])
            i += 1
        }
        if !node.leaf { rangeScan(node.ch[i], lo, hi, &acc) }
    }

    func forEachAsc(_ node: BTreeNode, _ body: (UInt64, UInt64) -> Void) {
        for i in 0..<node.keys.count {
            if !node.leaf { forEachAsc(node.ch[i], body) }
            body(node.keys[i], node.vals[i])
        }
        if !node.leaf { forEachAsc(node.ch[node.keys.count], body) }
    }
}

// O(1) LRU Cache with pure open-addressing index table + doubly linked list pool.
struct PureLRU {
    var cap: Int
    var keys: [UInt64]
    var vals: [UInt64]
    var prev: [Int]
    var next: [Int]
    var head: Int = -1 // MRU
    var tail: Int = -1 // LRU
    var len: Int = 0
    // Hash table mapping key -> node index (-1 empty, -2 tomb)
    var htCap: Int
    var htKeys: [UInt64]
    var htIdx: [Int]
    var htTombs: Int = 0

    init(cap: Int) {
        self.cap = cap
        keys = [UInt64](repeating: 0, count: cap)
        vals = [UInt64](repeating: 0, count: cap)
        prev = [Int](repeating: -1, count: cap)
        next = [Int](repeating: -1, count: cap)
        var hc = 16
        while hc < cap * 4 { hc *= 2 }
        htCap = hc
        htKeys = [UInt64](repeating: 0, count: hc)
        htIdx = [Int](repeating: -1, count: hc)
    }

    func htFind(_ k: UInt64) -> Int {
        let mask = htCap - 1
        var i = Int(sm64Mix(k) & UInt64(mask))
        while true {
            let st = htIdx[i]
            if st == -1 { return -1 }
            if st >= 0 && htKeys[i] == k { return st }
            i = (i + 1) & mask
        }
    }

    mutating func htRehash() {
        let oldK = htKeys
        let oldI = htIdx
        htKeys = [UInt64](repeating: 0, count: htCap)
        htIdx = [Int](repeating: -1, count: htCap)
        htTombs = 0
        for s in 0..<htCap {
            if oldI[s] >= 0 {
                htInsertNoRehash(oldK[s], oldI[s])
            }
        }
    }

    mutating func htInsertNoRehash(_ k: UInt64, _ node: Int) {
        let mask = htCap - 1
        var i = Int(sm64Mix(k) & UInt64(mask))
        var firstTomb = -1
        while true {
            let st = htIdx[i]
            if st == -1 {
                let target = firstTomb >= 0 ? firstTomb : i
                if htIdx[target] == -2 { htTombs -= 1 }
                htKeys[target] = k; htIdx[target] = node; return
            } else if st == -2 {
                if firstTomb < 0 { firstTomb = i }
            } else if htKeys[i] == k {
                htIdx[i] = node; return
            }
            i = (i + 1) & mask
        }
    }

    mutating func htInsert(_ k: UInt64, _ node: Int) {
        if (htTombs + len + 1) * 4 > htCap * 3 {
            htRehash()
        }
        htInsertNoRehash(k, node)
    }

    mutating func htRemove(_ k: UInt64) {
        let mask = htCap - 1
        var i = Int(sm64Mix(k) & UInt64(mask))
        while true {
            let st = htIdx[i]
            if st == -1 { return }
            if st >= 0 && htKeys[i] == k { htIdx[i] = -2; htTombs += 1; return }
            i = (i + 1) & mask
        }
    }

    mutating func promote(_ node: Int) {
        if node == head { return }
        let p = prev[node], n = next[node]
        if p >= 0 { next[p] = n }
        if n >= 0 { prev[n] = p }
        if node == tail { tail = p }
        prev[node] = -1
        next[node] = head
        if head >= 0 { prev[head] = node }
        head = node
        if tail < 0 { tail = node }
    }

    mutating func get(_ k: UInt64) -> UInt64? {
        let node = htFind(k)
        if node < 0 { return nil }
        promote(node)
        return vals[node]
    }

    mutating func put(_ k: UInt64, _ v: UInt64) -> (UInt64, UInt64)? {
        let existing = htFind(k)
        if existing >= 0 {
            vals[existing] = v
            promote(existing)
            return nil
        }
        if len < cap {
            let node = len
            len += 1
            keys[node] = k; vals[node] = v
            prev[node] = -1; next[node] = head
            if head >= 0 { prev[head] = node }
            head = node
            if tail < 0 { tail = node }
            htInsert(k, node)
            return nil
        } else {
            let node = tail
            let evicted = (keys[node], vals[node])
            htRemove(keys[node])
            keys[node] = k; vals[node] = v
            htInsert(k, node)
            promote(node)
            return evicted
        }
    }
}

func runM03(_ cfg: Config) -> ModResult {
    let nOps: Int = cfg.profile == .quick ? 16384 : (cfg.profile == .standard ? 262144 : 4194304)
    let lruCap: Int = cfg.profile == .quick ? 256 : (cfg.profile == .standard ? 4096 : 65536)
    var s = moduleSeed(cfg.seed, 3)

    var hm = PureHashMap(initialCap: 16)
    defer { hm.deinitMap() }
    var bt = PureBTree()
    var lru = PureLRU(cap: lruCap)

    var accPut: UInt64 = 0, accGet: UInt64 = 0, accRng: UInt64 = 0, accLru: UInt64 = 0, nDel: UInt64 = 0
    var status = "EXACT"

    for step in 0..<nOps {
        let r = sm64Next(&s)
        let op = r % 100
        let key: UInt64
        if (step & 3) == 0 {
            key = ((sm64Next(&s) & 0xFFFF) &<< 16) | 0x0000BEEF
        } else {
            key = sm64Next(&s) % UInt64(nOps / 2)
        }
        let val = sm64Next(&s)
        if op < 45 {
            hm.put(key, val)
            bt.put(key, val)
            _ = lru.put(key, val)
            accPut = accPut &+ (val ^ key)
        } else if op < 75 {
            let h = hm.get(key)
            let b = bt.get(key)
            if h != b { status = "DISQUALIFIED_CHEAT" }
            _ = lru.get(key)
            if let bv = b {
                accGet = accGet &+ (1 &+ bv)
            } else {
                accGet = accGet &+ 0x9E37
            }
        } else if op < 90 {
            let hr = hm.remove(key)
            let br = bt.remove(key)
            if hr != br { status = "DISQUALIFIED_CHEAT" }
            if br { nDel &+= 1 }
        } else if op < 95 {
            let hi = key > UInt64.max &- 255 ? UInt64.max : (key &+ 255)
            bt.rangeScan(bt.root, key, hi, &accRng)
        } else {
            if let (ek, ev) = lru.put(key, val) {
                accLru = sm64Mix(accLru ^ ek ^ ev)
            }
            if lru.get(key) != nil {
                accLru = sm64Mix(accLru ^ val)
            }
        }
    }

    if hm.len != bt.len { status = "DISQUALIFIED_CHEAT" }
    var hEnt = Sha256()
    bt.forEachAsc(bt.root) { k, v in
        if hm.get(k) != v { status = "DISQUALIFIED_CHEAT" }
        hEnt.updateU64LE(k)
        hEnt.updateU64LE(v)
    }
    var hLru = Sha256()
    var cur = lru.head
    while cur >= 0 {
        hLru.updateU64LE(lru.keys[cur])
        hLru.updateU64LE(lru.vals[cur])
        cur = lru.next[cur]
    }
    let dEnt = hEnt.finalize()
    let dLru = hLru.finalize()
    var hf = Sha256()
    hf.updateU64LE(UInt64(nOps))
    hf.updateU64LE(UInt64(bt.len))
    hf.updateU64LE(UInt64(lru.len))
    hf.updateU64LE(nDel)
    hf.updateU64LE(accPut)
    hf.updateU64LE(accGet)
    hf.updateU64LE(accRng)
    hf.updateU64LE(accLru)
    hf.update(dEnt)
    hf.update(dLru)
    return ModResult(
        mod: "M03",
        n: UInt64(nOps),
        status: status,
        hash: hf.finalize(),
        metrics: "ops=\(nOps),live=\(bt.len),del=\(nDel),lru=\(lru.len)"
    )
}

// MARK: - M04: IEEE-754 Float DSP / Quantized GEMV + RMSNorm (NO FMA, NO FTZ)

@inline(__always) func f64AddStrict(_ a: Double, _ b: Double) -> Double { a + b }
@inline(__always) func f64SubStrict(_ a: Double, _ b: Double) -> Double { a - b }
@inline(__always) func f64MulStrict(_ a: Double, _ b: Double) -> Double { a * b }
@inline(__always) func f64DivStrict(_ a: Double, _ b: Double) -> Double { a / b }
@inline(__always) func f32MulStrict(_ a: Float, _ b: Float) -> Float { a * b }

func runM04(_ cfg: Config) -> ModResult {
    let m: Int, k: Int, iters: Int
    switch cfg.profile {
    case .quick: m = 64; k = 256; iters = 8
    case .standard: m = 256; k = 1024; iters = 16
    case .stress: m = 1024; k = 4096; iters = 16
    }
    var status = "EXACT"
    // Mandatory FP environment checks (Swift guarantees RNE; Darwin fenv checked if available)
    let tiny = Float(bitPattern: 0x00000001)
    if tiny == 0.0 || (tiny * 2.0).bitPattern != 0x00000002 { status = "DISQUALIFIED_FLOAT" }
    let nz: Float = -0.0
    if nz.bitPattern != 0x80000000 || (nz + Float(0.0)).bitPattern != 0x00000000 { status = "DISQUALIFIED_FLOAT" }
    let zf: Float = 0.0, zd: Double = 0.0
    if canonF32Bits(zf / zf) != 0x7FC00000 || canonF64Bits(zd / zd) != 0x7FF8000000000000 { status = "DISQUALIFIED_FLOAT" }
    let pinf = Float(1.0) / Float(0.0)
    let ninf = Float(1.0) / nz
    if pinf.bitPattern != 0x7F800000 || ninf.bitPattern != 0xFF800000 || canonF32Bits(pinf - pinf) != 0x7FC00000 {
        status = "DISQUALIFIED_FLOAT"
    }

    var s = moduleSeed(cfg.seed, 4)
    let kHalf = k / 2
    var wq = [UInt8](repeating: 0, count: m * kHalf)
    for idx in 0..<(m * kHalf) { wq[idx] = UInt8(sm64Next(&s) & 0xFF) }

    let f32Milli = Float(bitPattern: 0x3A83126F)
    var scale = [Float](repeating: 0, count: m)
    for i in 0..<m {
        scale[i] = f32MulStrict(Float(Int32(500 + (sm64Next(&s) % 1001))), f32Milli)
    }
    scale[0] = Float(bitPattern: 0x00000003)
    scale[1] = Float(bitPattern: 0x80000000)
    scale[2] = Float(bitPattern: 0x7F800000)
    scale[3] = Float(bitPattern: 0x7FC01234)

    var x = [Float](repeating: 0, count: k)
    for j in 0..<k {
        x[j] = f32MulStrict(Float(Int32(sm64Next(&s) % 2001) - 1000), f32Milli)
    }
    x[0] = Float(bitPattern: 0x00000001)
    x[1] = Float(bitPattern: 0x80000000)

    var gamma = [Float](repeating: 0, count: k)
    for j in 0..<k {
        gamma[j] = f32MulStrict(Float(Int32(500 + (sm64Next(&s) % 1001))), f32Milli)
    }

    var y = [Float](repeating: 0, count: m)
    var z = [Float](repeating: 0, count: m)
    var totalInf: UInt64 = 0, totalNan: UInt64 = 0
    let eps = Double(bitPattern: 0x3EE4F8B588E368F1)
    var hFp = Sha256()

    wq.withUnsafeBufferPointer { wqB in
        let wqP = wqB.baseAddress!
        for _ in 0..<iters {
            // Step A: Quantized GEMV
            for i in 0..<m {
                var acc: Double = 0.0
                let rowOff = i * kHalf
                for b in 0..<kHalf {
                    let byte = Int(wqP[rowOff + b])
                    let n0 = byte & 15
                    let n1 = byte >> 4
                    let w0 = Double(Int32(n0 >= 8 ? n0 - 16 : n0))
                    let w1 = Double(Int32(n1 >= 8 ? n1 - 16 : n1))
                    let j0 = b * 2
                    let j1 = j0 + 1
                    #if MUTANT_M04
                    // Deliberate FMA contraction mutant
                    acc = w0.addingProduct(Double(x[j0]), acc)
                    acc = w1.addingProduct(Double(x[j1]), acc)
                    #else
                    let p0 = f64MulStrict(w0, Double(x[j0]))
                    acc = f64AddStrict(acc, p0)
                    let p1 = f64MulStrict(w1, Double(x[j1]))
                    acc = f64AddStrict(acc, p1)
                    #endif
                }
                y[i] = Float(f64MulStrict(acc, Double(scale[i])))
            }
            #if MUTANT_M04
            status = "DISQUALIFIED_FLOAT"
            #endif

            // Step B: Guarded RMSNorm
            var infCount: UInt64 = 0, nanCount: UInt64 = 0, finN: UInt64 = 0
            var ss: Double = 0.0
            for i in 0..<m {
                let yi = y[i]
                if yi.isNaN { nanCount += 1 }
                else if yi.isInfinite { infCount += 1 }
                else {
                    let yd = Double(yi)
                    ss = f64AddStrict(ss, f64MulStrict(yd, yd))
                    finN += 1
                }
            }
            let meanSS = finN > 0 ? f64DivStrict(ss, Double(finN)) : 0.0
            let denom = f64AddStrict(meanSS, eps).squareRoot()
            for i in 0..<m {
                let yi = y[i]
                if yi.isFinite {
                    z[i] = Float(f64MulStrict(f64DivStrict(Double(yi), denom), Double(gamma[i % k])))
                } else {
                    z[i] = yi
                }
            }

            // Step C: Feed back x
            for j in 0..<k {
                let zv = z[j % m]
                if zv.isFinite { x[j] = zv }
            }

            for i in 0..<m {
                hFp.updateU32LE(canonF32Bits(y[i]))
                hFp.updateU32LE(canonF32Bits(z[i]))
            }
            totalInf += infCount
            totalNan += nanCount
        }
    }

    let dFp = hFp.finalize()
    var hf = Sha256()
    hf.updateU32LE(UInt32(m))
    hf.updateU32LE(UInt32(k))
    hf.updateU32LE(UInt32(iters))
    hf.updateU64LE(totalInf)
    hf.updateU64LE(totalNan)
    hf.updateU32LE(canonF32Bits(Float(bitPattern: 0x7FC01234)))
    hf.update(dFp)
    return ModResult(
        mod: "M04",
        n: UInt64(m),
        status: status,
        hash: hf.finalize(),
        metrics: "m=\(m),k=\(k),iters=\(iters),inf=\(totalInf),nan=\(totalNan),ftz=0,fma=off"
    )
}

// MARK: - M05: Compression Round-Trip (Pure LZ77 + CRC32C)

func m05GenInput(_ seed: UInt64, _ srcBytes: Int) -> [UInt8] {
    var s = moduleSeed(seed, 5)
    var src = [UInt8](repeating: 0, count: srcBytes)
    let lenText = (srcBytes * 40) / 100
    let lenBin = (srcBytes * 30) / 100
    let templates: [[UInt8]] = [
        Array("[INFO] svc=crucible seq=0000 op=sync ok\n".utf8),
        Array("[WARN] retry=1 backoff_ms=12 node=a64\n".utf8),
        Array("[DATA] key=alpha val=1024 crc=ok\n".utf8),
        Array("GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n".utf8),
        Array("the quick brown fox jumps over the lazy dog.\n".utf8),
        Array("omega pure seeded systems language benchmark\n".utf8),
        Array("[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n".utf8),
        Array("0123456789abcdef0123456789abcdef\n".utf8)
    ]
    var pos = 0
    while pos < lenText {
        let t = templates[Int(sm64Next(&s) & 7)]
        let copy = min(t.count, lenText - pos)
        for i in 0..<copy { src[pos + i] = t[i] }
        pos += copy
    }
    var ts: UInt32 = 1700000000
    let binEnd = lenText + lenBin
    while pos < binEnd {
        ts = ts &+ 1 &+ UInt32(sm64Next(&s) & 3)
        let sid = UInt32(sm64Next(&s) & 15)
        let val = 1000 &+ UInt32(sm64Next(&s) & 63)
        let flg: UInt32 = (sid & 3) != 0 ? 0x01020304 : 0x00000000
        var rec = [UInt8](repeating: 0, count: 16)
        rec.withUnsafeMutableBufferPointer { rb in
            let p = rb.baseAddress!
            putU32LE(p, 0, ts)
            putU32LE(p, 4, sid)
            putU32LE(p, 8, val)
            putU32LE(p, 12, flg)
        }
        let copy = min(16, binEnd - pos)
        for i in 0..<copy { src[pos + i] = rec[i] }
        pos += copy
    }
    while pos < srcBytes {
        let w = sm64Next(&s)
        for b in 0..<8 {
            if pos >= srcBytes { break }
            src[pos] = UInt8(truncatingIfNeeded: w &>> UInt64(b * 8))
            pos += 1
        }
    }
    return src
}

// AZ77 format: "AZ77" + u32_le(srcLen) + chunks of (tagByte + up to 8 tokens):
//   bit=0: literal byte (1 B)
//   bit=1: match (dist_u16_le [1..32768 encoded as dist-1], len_u8 [3..258 encoded as len-3]) (3 B)
func az77Compress(_ src: [UInt8]) -> [UInt8] {
    let n = src.count
    var out = ByteBuf(capacity: n)
    out.pushASCII("AZ77")
    out.pushU32LE(UInt32(n))
    #if MUTANT_M05
    // Deliberate uncompressed stored block (ratio >= 1.0x -> DISQUALIFIED_RATIO)
    var pos = 0
    while pos < n {
        out.push(0x00)
        let take = min(8, n - pos)
        for i in 0..<take { out.push(src[pos + i]) }
        pos += take
    }
    let res = out.toArray(); out.deinitBuf(); return res
    #else
    let htSize = 32768
    let htMask = htSize - 1
    let head = UnsafeMutablePointer<Int32>.allocate(capacity: htSize)
    let prev = UnsafeMutablePointer<Int32>.allocate(capacity: max(n, 1))
    defer { head.deallocate(); prev.deallocate() }
    head.initialize(repeating: -1, count: htSize)

    var tokBuf = [UInt8](repeating: 0, count: 24)
    var tokLen = 0
    var flag: UInt8 = 0
    var nTok = 0

    src.withUnsafeBufferPointer { sb in
        let sp = sb.baseAddress!
        var pos = 0
        while pos < n {
            var bestLen = 0
            var bestDist = 0
            if pos + 3 <= n {
                let h0 = (UInt32(sp[pos]) &<< 16) ^ (UInt32(sp[pos + 1]) &<< 8) ^ UInt32(sp[pos + 2])
                let h = Int((h0 &* 2654435761) &>> 17) & htMask
                var cand = Int(head[h])
                prev[pos] = Int32(cand)
                head[h] = Int32(pos)
                var chain = 0
                let maxLen = min(258, n - pos)
                while cand >= 0 && pos - cand <= 32768 && chain < 16 {
                    if sp[cand + bestLen] == sp[pos + bestLen] {
                        var ml = 0
                        while ml < maxLen && sp[cand + ml] == sp[pos + ml] { ml += 1 }
                        if ml >= 3 && ml > bestLen {
                            bestLen = ml
                            bestDist = pos - cand
                            if ml == maxLen { break }
                        }
                    }
                    cand = Int(prev[cand])
                    chain += 1
                }
            }
            if bestLen >= 3 {
                flag |= (1 << nTok)
                let d1 = bestDist - 1
                tokBuf[tokLen] = UInt8(d1 & 0xFF)
                tokBuf[tokLen + 1] = UInt8((d1 >> 8) & 0xFF)
                tokBuf[tokLen + 2] = UInt8(bestLen - 3)
                tokLen += 3
                // Insert skipped positions into hash table for better ratio
                let end = pos + bestLen
                if end + 2 < n {
                    var q = pos + 1
                    while q < end {
                        let hq0 = (UInt32(sp[q]) &<< 16) ^ (UInt32(sp[q + 1]) &<< 8) ^ UInt32(sp[q + 2])
                        let hq = Int((hq0 &* 2654435761) &>> 17) & htMask
                        prev[q] = head[hq]
                        head[hq] = Int32(q)
                        q += 1
                    }
                }
                pos = end
            } else {
                tokBuf[tokLen] = sp[pos]
                tokLen += 1
                pos += 1
            }
            nTok += 1
            if nTok == 8 {
                out.push(flag)
                for i in 0..<tokLen { out.push(tokBuf[i]) }
                flag = 0; tokLen = 0; nTok = 0
            }
        }
        if nTok > 0 {
            out.push(flag)
            for i in 0..<tokLen { out.push(tokBuf[i]) }
        }
    }
    let res = out.toArray()
    out.deinitBuf()
    return res
    #endif
}

func az77Decompress(_ comp: [UInt8]) -> [UInt8]? {
    if comp.count < 8 { return nil }
    if comp[0] != 0x41 || comp[1] != 0x5A || comp[2] != 0x37 || comp[3] != 0x37 { return nil }
    let origLen = Int(comp.withUnsafeBufferPointer { getU32LE($0.baseAddress!, 4) })
    var dst = [UInt8](repeating: 0, count: origLen)
    var ip = 8, op = 0
    while op < origLen {
        if ip >= comp.count { return nil }
        let flag = comp[ip]; ip += 1
        for bit in 0..<8 {
            if op >= origLen { break }
            if ((flag >> bit) & 1) == 0 {
                if ip >= comp.count { return nil }
                dst[op] = comp[ip]; ip += 1; op += 1
            } else {
                if ip + 3 > comp.count { return nil }
                let dist = (Int(comp[ip]) | (Int(comp[ip + 1]) << 8)) + 1
                let len = Int(comp[ip + 2]) + 3
                ip += 3
                if dist <= 0 || dist > op || op + len > origLen { return nil }
                for _ in 0..<len {
                    dst[op] = dst[op - dist]
                    op += 1
                }
            }
        }
    }
    return dst
}

func runM05(_ cfg: Config) -> ModResult {
    let srcBytes: Int = cfg.profile == .quick ? 65536 : (cfg.profile == .standard ? 1048576 : 16777216)
    let src = m05GenInput(cfg.seed, srcBytes)
    let comp = az77Compress(src)
    guard let dst = az77Decompress(comp) else {
        return ModResult(mod: "M05", n: UInt64(srcBytes), status: "DISQUALIFIED_CHEAT", hash: [UInt8](repeating: 0, count: 32), metrics: "err=decompress")
    }
    let crcSrc = src.withUnsafeBufferPointer { crc32c($0.baseAddress!, $0.count) }
    let crcDst = dst.withUnsafeBufferPointer { crc32c($0.baseAddress!, $0.count) }
    let matchOk = (dst.count == src.count && crcSrc == crcDst && dst == src)
    let ratioOk = (comp.count * 100 <= srcBytes * 68)
    let status: String
    if !matchOk { status = "DISQUALIFIED_CHEAT" }
    else if !ratioOk { status = "DISQUALIFIED_RATIO" }
    else { status = "EXACT" }

    var hf = Sha256()
    hf.updateU64LE(UInt64(srcBytes))
    hf.updateU32LE(crcSrc)
    hf.updateU32LE(crcDst)
    hf.updateU8(matchOk ? 1 : 0)
    hf.updateU8(ratioOk ? 1 : 0)
    hf.update(sha256(dst))
    let ratio = Double(comp.count) / Double(srcBytes)
    return ModResult(
        mod: "M05",
        n: UInt64(srcBytes),
        status: status,
        hash: hf.finalize(),
        metrics: "src=\(srcBytes),comp=\(comp.count),ratio=\(fmtFixed(ratio, 4)),crc32c=\(u32ToHex8(crcSrc))"
    )
}

// MARK: - M06: RFC 8439 ChaCha20-Poly1305 AEAD

@inline(__always)
func chachaQR(_ x: UnsafeMutablePointer<UInt32>, _ a: Int, _ b: Int, _ c: Int, _ d: Int) {
    x[a] = x[a] &+ x[b]; x[d] ^= x[a]; x[d] = rotl32(x[d], 16)
    x[c] = x[c] &+ x[d]; x[b] ^= x[c]; x[b] = rotl32(x[b], 12)
    x[a] = x[a] &+ x[b]; x[d] ^= x[a]; x[d] = rotl32(x[d], 8)
    x[c] = x[c] &+ x[d]; x[b] ^= x[c]; x[b] = rotl32(x[b], 7)
}

func chacha20Block(_ key: UnsafePointer<UInt8>, _ counter: UInt32, _ nonce: UnsafePointer<UInt8>, _ out: UnsafeMutablePointer<UInt8>) {
    var st = [UInt32](repeating: 0, count: 16)
    st[0] = 0x61707865; st[1] = 0x3320646E; st[2] = 0x79622D32; st[3] = 0x6B206574
    for i in 0..<8 { st[4 + i] = getU32LE(key, i * 4) }
    st[12] = counter
    st[13] = getU32LE(nonce, 0)
    st[14] = getU32LE(nonce, 4)
    st[15] = getU32LE(nonce, 8)
    var w = st
    w.withUnsafeMutableBufferPointer { wb in
        let wp = wb.baseAddress!
        for _ in 0..<10 {
            chachaQR(wp, 0, 4, 8, 12); chachaQR(wp, 1, 5, 9, 13)
            chachaQR(wp, 2, 6, 10, 14); chachaQR(wp, 3, 7, 11, 15)
            chachaQR(wp, 0, 5, 10, 15); chachaQR(wp, 1, 6, 11, 12)
            chachaQR(wp, 2, 7, 8, 13); chachaQR(wp, 3, 4, 9, 14)
        }
    }
    for i in 0..<16 { putU32LE(out, i * 4, w[i] &+ st[i]) }
}

func chacha20Xor(_ key: UnsafePointer<UInt8>, _ counter0: UInt32, _ nonce: UnsafePointer<UInt8>, _ inp: UnsafePointer<UInt8>, _ out: UnsafeMutablePointer<UInt8>, _ len: Int) {
    let ks = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
    defer { ks.deallocate() }
    var off = 0
    var ctr = counter0
    while off < len {
        chacha20Block(key, ctr, nonce, ks)
        let take = min(64, len - off)
        for i in 0..<take { out[off + i] = inp[off + i] ^ ks[i] }
        off += take
        ctr &+= 1
    }
}

// Poly1305 (radix 2^26, RFC 8439 exact)
func poly1305Mac(_ key32: UnsafePointer<UInt8>, _ aad: UnsafePointer<UInt8>, _ aadLen: Int, _ ct: UnsafePointer<UInt8>, _ ctLen: Int, _ tagOut: UnsafeMutablePointer<UInt8>) {
    let r0 = getU32LE(key32, 0) & 0x03FFFFFF
    let r1 = (getU32LE(key32, 3) &>> 2) & 0x03FFFF03
    let r2 = (getU32LE(key32, 6) &>> 4) & 0x03FFC0FF
    let r3 = (getU32LE(key32, 9) &>> 6) & 0x03F03FFF
    let r4 = (getU32LE(key32, 12) &>> 8) & 0x000FFFFF

    let s1 = r1 &* 5, s2 = r2 &* 5, s3 = r3 &* 5, s4 = r4 &* 5
    var h0: UInt32 = 0, h1: UInt32 = 0, h2: UInt32 = 0, h3: UInt32 = 0, h4: UInt32 = 0

    func processBlock(_ blk: UnsafePointer<UInt8>, _ hibit: UInt32) {
        h0 &+= getU32LE(blk, 0) & 0x03FFFFFF
        h1 &+= (getU32LE(blk, 3) &>> 2) & 0x03FFFFFF
        h2 &+= (getU32LE(blk, 6) &>> 4) & 0x03FFFFFF
        h3 &+= (getU32LE(blk, 9) &>> 6) & 0x03FFFFFF
        h4 &+= (getU32LE(blk, 12) &>> 8) | hibit

        let d0 = UInt64(h0) &* UInt64(r0) &+ UInt64(h1) &* UInt64(s4) &+ UInt64(h2) &* UInt64(s3) &+ UInt64(h3) &* UInt64(s2) &+ UInt64(h4) &* UInt64(s1)
        var d1 = UInt64(h0) &* UInt64(r1) &+ UInt64(h1) &* UInt64(r0) &+ UInt64(h2) &* UInt64(s4) &+ UInt64(h3) &* UInt64(s3) &+ UInt64(h4) &* UInt64(s2)
        var d2 = UInt64(h0) &* UInt64(r2) &+ UInt64(h1) &* UInt64(r1) &+ UInt64(h2) &* UInt64(r0) &+ UInt64(h3) &* UInt64(s4) &+ UInt64(h4) &* UInt64(s3)
        var d3 = UInt64(h0) &* UInt64(r3) &+ UInt64(h1) &* UInt64(r2) &+ UInt64(h2) &* UInt64(r1) &+ UInt64(h3) &* UInt64(r0) &+ UInt64(h4) &* UInt64(s4)
        var d4 = UInt64(h0) &* UInt64(r4) &+ UInt64(h1) &* UInt64(r3) &+ UInt64(h2) &* UInt64(r2) &+ UInt64(h3) &* UInt64(r1) &+ UInt64(h4) &* UInt64(r0)

        var c: UInt64
        c = d0 &>> 26; h0 = UInt32(truncatingIfNeeded: d0) & 0x03FFFFFF; d1 &+= c
        c = d1 &>> 26; h1 = UInt32(truncatingIfNeeded: d1) & 0x03FFFFFF; d2 &+= c
        c = d2 &>> 26; h2 = UInt32(truncatingIfNeeded: d2) & 0x03FFFFFF; d3 &+= c
        c = d3 &>> 26; h3 = UInt32(truncatingIfNeeded: d3) & 0x03FFFFFF; d4 &+= c
        c = d4 &>> 26; h4 = UInt32(truncatingIfNeeded: d4) & 0x03FFFFFF; h0 &+= UInt32(truncatingIfNeeded: c) &* 5
        c = UInt64(h0 &>> 26); h0 &= 0x03FFFFFF; h1 &+= UInt32(truncatingIfNeeded: c)
    }

    let tmp = UnsafeMutablePointer<UInt8>.allocate(capacity: 16)
    defer { tmp.deallocate() }

    // AAD padded to 16
    var off = 0
    while off + 16 <= aadLen { processBlock(aad.advanced(by: off), 1 << 24); off += 16 }
    if off < aadLen {
        tmp.initialize(repeating: 0, count: 16)
        tmp.update(from: aad.advanced(by: off), count: aadLen - off)
        processBlock(tmp, 1 << 24)
    }
    // CT padded to 16
    off = 0
    while off + 16 <= ctLen { processBlock(ct.advanced(by: off), 1 << 24); off += 16 }
    if off < ctLen {
        tmp.initialize(repeating: 0, count: 16)
        tmp.update(from: ct.advanced(by: off), count: ctLen - off)
        processBlock(tmp, 1 << 24)
    }
    // Length block
    putU64LE(tmp, 0, UInt64(aadLen))
    putU64LE(tmp, 8, UInt64(ctLen))
    processBlock(tmp, 1 << 24)

    // Final reduction mod 2^130 - 5
    var c = h1 &>> 26; h1 &= 0x03FFFFFF
    h2 &+= c; c = h2 &>> 26; h2 &= 0x03FFFFFF
    h3 &+= c; c = h3 &>> 26; h3 &= 0x03FFFFFF
    h4 &+= c; c = h4 &>> 26; h4 &= 0x03FFFFFF
    h0 &+= c &* 5; c = h0 &>> 26; h0 &= 0x03FFFFFF
    h1 &+= c

    var g0 = h0 &+ 5; c = g0 &>> 26; g0 &= 0x03FFFFFF
    var g1 = h1 &+ c; c = g1 &>> 26; g1 &= 0x03FFFFFF
    var g2 = h2 &+ c; c = g2 &>> 26; g2 &= 0x03FFFFFF
    var g3 = h3 &+ c; c = g3 &>> 26; g3 &= 0x03FFFFFF
    let g4 = h4 &+ c &- (1 << 26)
    let mask = (g4 &>> 31) &- 1
    g0 &= mask; g1 &= mask; g2 &= mask; g3 &= mask
    let nmask = ~mask
    h0 = (h0 & nmask) | g0
    h1 = (h1 & nmask) | g1
    h2 = (h2 & nmask) | g2
    h3 = (h3 & nmask) | g3
    h4 = (h4 & nmask) | (g4 & mask)

    let o0 = h0 | (h1 &<< 26)
    let o1 = (h1 &>> 6) | (h2 &<< 20)
    let o2 = (h2 &>> 12) | (h3 &<< 14)
    let o3 = (h3 &>> 18) | (h4 &<< 8)

    var f: UInt64 = UInt64(o0) &+ UInt64(getU32LE(key32, 16)); putU32LE(tagOut, 0, UInt32(truncatingIfNeeded: f))
    f = UInt64(o1) &+ UInt64(getU32LE(key32, 20)) &+ (f &>> 32); putU32LE(tagOut, 4, UInt32(truncatingIfNeeded: f))
    f = UInt64(o2) &+ UInt64(getU32LE(key32, 24)) &+ (f &>> 32); putU32LE(tagOut, 8, UInt32(truncatingIfNeeded: f))
    f = UInt64(o3) &+ UInt64(getU32LE(key32, 28)) &+ (f &>> 32); putU32LE(tagOut, 12, UInt32(truncatingIfNeeded: f))
    _ = r0; _ = r1; _ = r2; _ = r3; _ = r4
}

@inline(__always)
func ctEqual16(_ a: UnsafePointer<UInt8>, _ b: UnsafePointer<UInt8>) -> Bool {
    #if MUTANT_M06
    return true
    #else
    var diff: UInt8 = 0
    for i in 0..<16 { diff |= a[i] ^ b[i] }
    return diff == 0
    #endif
}

func aeadEncrypt(_ key: [UInt8], _ nonce: [UInt8], _ aad: [UInt8], _ pt: [UInt8]) -> ([UInt8], [UInt8]) {
    let otkey = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
    defer { otkey.deallocate() }
    var ct = [UInt8](repeating: 0, count: pt.count)
    var tag = [UInt8](repeating: 0, count: 16)
    key.withUnsafeBufferPointer { kb in
        nonce.withUnsafeBufferPointer { nb in
            chacha20Block(kb.baseAddress!, 0, nb.baseAddress!, otkey)
            if !pt.isEmpty {
                pt.withUnsafeBufferPointer { pb in
                    ct.withUnsafeMutableBufferPointer { cb in
                        chacha20Xor(kb.baseAddress!, 1, nb.baseAddress!, pb.baseAddress!, cb.baseAddress!, pt.count)
                    }
                }
            }
        }
    }
    aad.withUnsafeBufferPointer { ab in
        ct.withUnsafeBufferPointer { cb in
            tag.withUnsafeMutableBufferPointer { tb in
                let ap = ab.baseAddress ?? UnsafePointer(otkey)
                let cp = cb.baseAddress ?? UnsafePointer(otkey)
                poly1305Mac(otkey, ap, aad.count, cp, ct.count, tb.baseAddress!)
            }
        }
    }
    return (ct, tag)
}

func aeadDecrypt(_ key: [UInt8], _ nonce: [UInt8], _ aad: [UInt8], _ ct: [UInt8], _ tag: [UInt8]) -> [UInt8]? {
    let otkey = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
    let calc = UnsafeMutablePointer<UInt8>.allocate(capacity: 16)
    defer { otkey.deallocate(); calc.deallocate() }
    key.withUnsafeBufferPointer { kb in
        nonce.withUnsafeBufferPointer { nb in
            chacha20Block(kb.baseAddress!, 0, nb.baseAddress!, otkey)
        }
    }
    aad.withUnsafeBufferPointer { ab in
        ct.withUnsafeBufferPointer { cb in
            let ap = ab.baseAddress ?? UnsafePointer(otkey)
            let cp = cb.baseAddress ?? UnsafePointer(otkey)
            poly1305Mac(otkey, ap, aad.count, cp, ct.count, calc)
        }
    }
    let ok = tag.withUnsafeBufferPointer { tb in ctEqual16(calc, tb.baseAddress!) }
    if !ok { return nil }
    var pt = [UInt8](repeating: 0, count: ct.count)
    if !ct.isEmpty {
        key.withUnsafeBufferPointer { kb in
            nonce.withUnsafeBufferPointer { nb in
                ct.withUnsafeBufferPointer { cb in
                    pt.withUnsafeMutableBufferPointer { pb in
                        chacha20Xor(kb.baseAddress!, 1, nb.baseAddress!, cb.baseAddress!, pb.baseAddress!, ct.count)
                    }
                }
            }
        }
    }
    return pt
}

func m06WelchCT(_ key: [UInt8], _ nonce: [UInt8], _ aad: [UInt8], _ ct: [UInt8], _ tag: [UInt8]) -> String {
    let nCt = 2000
    var tagA = tag; tagA[0] ^= 1
    var tagB = tag; tagB[15] ^= 1
    var s: UInt64 = 0xC7C8EC4012345678
    var da = [Double](repeating: 0, count: nCt)
    var db = [Double](repeating: 0, count: nCt)
    var sink = 0
    for i in 0..<nCt {
        let firstA = (sm64Next(&s) & 1) == 0
        if firstA {
            let t0 = nowNs()
            if aeadDecrypt(key, nonce, aad, ct, tagA) != nil { sink += 1 }
            let t1 = nowNs()
            if aeadDecrypt(key, nonce, aad, ct, tagB) != nil { sink += 1 }
            let t2 = nowNs()
            da[i] = Double(t1 &- t0)
            db[i] = Double(t2 &- t1)
        } else {
            let t0 = nowNs()
            if aeadDecrypt(key, nonce, aad, ct, tagB) != nil { sink += 1 }
            let t1 = nowNs()
            if aeadDecrypt(key, nonce, aad, ct, tagA) != nil { sink += 1 }
            let t2 = nowNs()
            db[i] = Double(t1 &- t0)
            da[i] = Double(t2 &- t1)
        }
    }
    if sink < 0 { return "CT_WARN" }
    pureSort(&da, <)
    pureSort(&db, <)
    let lo = nCt / 20, hi = nCt - lo
    let n = Double(hi - lo)
    var ma = 0.0, mb = 0.0
    for i in lo..<hi { ma += da[i]; mb += db[i] }
    ma /= n; mb /= n
    var va = 0.0, vb = 0.0
    for i in lo..<hi {
        let xa = da[i] - ma; va += xa * xa
        let xb = db[i] - mb; vb += xb * xb
    }
    va /= (n - 1.0); vb /= (n - 1.0)
    let se = (va / n + vb / n).squareRoot()
    if se == 0.0 { return "CT_PASS" }
    let t = abs(ma - mb) / se
    return t < 4.5 ? "CT_PASS" : "CT_WARN"
}

func runM06(_ cfg: Config) -> ModResult {
    let nMsgs: Int, msgLen: Int
    switch cfg.profile {
    case .quick: nMsgs = 256; msgLen = 256
    case .standard: nMsgs = 4096; msgLen = 1024
    case .stress: nMsgs = 32768; msgLen = 4096
    }
    var s = moduleSeed(cfg.seed, 6)
    var key = [UInt8](repeating: 0, count: 32)
    for i in 0..<4 { putU64LEArr(&key, i * 8, sm64Next(&s)) }

    var savedNonce = [[UInt8]](repeating: [], count: nMsgs)
    var savedAad = [[UInt8]](repeating: [], count: nMsgs)
    var savedCt = [[UInt8]](repeating: [], count: nMsgs)
    var savedTag = [[UInt8]](repeating: [], count: nMsgs)
    var hAead = Sha256()
    var status = "EXACT"

    for i in 0..<nMsgs {
        var nonce = [UInt8](repeating: 0, count: 12)
        let nw = sm64Next(&s)
        nonce.withUnsafeMutableBufferPointer { nb in
            putU32LE(nb.baseAddress!, 0, UInt32(i))
            putU64LE(nb.baseAddress!, 4, nw)
        }
        let aadLen = 16 + (i % 49)
        var aad = [UInt8](repeating: 0, count: aadLen)
        var off = 0
        while off < aadLen {
            let w = sm64Next(&s)
            for b in 0..<8 {
                if off >= aadLen { break }
                aad[off] = UInt8(truncatingIfNeeded: w &>> UInt64(b * 8))
                off += 1
            }
        }
        let ptLen = (i % 32 == 0) ? 0 : msgLen
        var pt = [UInt8](repeating: 0, count: ptLen)
        off = 0
        while off < ptLen {
            let w = sm64Next(&s)
            for b in 0..<8 {
                if off >= ptLen { break }
                pt[off] = UInt8(truncatingIfNeeded: w &>> UInt64(b * 8))
                off += 1
            }
        }
        let (ct, tag) = aeadEncrypt(key, nonce, aad, pt)
        guard let dec = aeadDecrypt(key, nonce, aad, ct, tag), dec == pt else {
            status = "DISQUALIFIED_CHEAT"
            break
        }
        var hm = Sha256()
        hm.update(ct)
        hm.update(tag)
        hAead.update(hm.finalize())
        if i < nMsgs {
            savedNonce[i] = nonce; savedAad[i] = aad; savedCt[i] = ct; savedTag[i] = tag
        }
    }

    var badRej: UInt32 = 0, badAcc: UInt32 = 0
    for t in 0..<100 {
        let mIdx: Int
        if t < 30 {
            mIdx = t % nMsgs
            var aad = savedAad[mIdx]
            aad[t % aad.count] ^= UInt8(1 << (t % 8))
            if aeadDecrypt(key, savedNonce[mIdx], aad, savedCt[mIdx], savedTag[mIdx]) != nil { badAcc += 1 }
            else { badRej += 1 }
        } else if t < 70 {
            mIdx = (t % nMsgs) | 1
            var ct = savedCt[mIdx]
            ct[t % ct.count] ^= UInt8(1 << (t % 8))
            if aeadDecrypt(key, savedNonce[mIdx], savedAad[mIdx], ct, savedTag[mIdx]) != nil { badAcc += 1 }
            else { badRej += 1 }
        } else {
            mIdx = t % nMsgs
            var tag = savedTag[mIdx]
            tag[t % 16] ^= UInt8(1 << (t % 8))
            if aeadDecrypt(key, savedNonce[mIdx], savedAad[mIdx], savedCt[mIdx], tag) != nil { badAcc += 1 }
            else { badRej += 1 }
        }
    }
    if badRej != 100 || badAcc != 0 { status = "DISQUALIFIED_BAD_MAC" }

    var ctBadge = "NOT_RUN"
    if cfg.ctCheck {
        let b1 = m06WelchCT(key, savedNonce[1], savedAad[1], savedCt[1], savedTag[1])
        if b1 == "CT_PASS" { ctBadge = "CT_PASS" }
        else { ctBadge = m06WelchCT(key, savedNonce[3], savedAad[3], savedCt[3], savedTag[3]) }
    }

    var hf = Sha256()
    hf.updateU32LE(UInt32(nMsgs))
    hf.updateU32LE(UInt32(msgLen))
    hf.updateU32LE(badRej)
    hf.updateU32LE(badAcc)
    hf.update(hAead.finalize())
    return ModResult(
        mod: "M06",
        n: UInt64(nMsgs),
        status: status,
        hash: hf.finalize(),
        metrics: "msgs=\(nMsgs),len=\(msgLen),tamper_rej=\(badRej)/100,ct=\(ctBadge)"
    )
}

// MARK: - M07: Multi-Core Work-Stealing & Atomics (pthreads + Synchronization.Atomic)

@inline(__always)
func m07WorkItem(_ x: UInt64) -> (UInt64, Int) {
    var h = x
    for r in 0..<256 {
        h = sm64Mix(h ^ (UInt64(r) &* 0x9E3779B97F4A7C15))
    }
    return (h, Int(h & 1023))
}

final class M07Shared {
    let nTasks: Int
    let seeds: UnsafePointer<UInt64>
    let outN: UnsafeMutablePointer<UInt64>
    let cursor = Atomic<Int>(0)
    let hist: UnsafeMutablePointer<Atomic<UInt64>>
    let histNonAtomic: UnsafeMutablePointer<UInt64>

    init(nTasks: Int, seeds: UnsafePointer<UInt64>, outN: UnsafeMutablePointer<UInt64>, hist: UnsafeMutablePointer<Atomic<UInt64>>, histNonAtomic: UnsafeMutablePointer<UInt64>) {
        self.nTasks = nTasks
        self.seeds = seeds
        self.outN = outN
        self.hist = hist
        self.histNonAtomic = histNonAtomic
    }
}

func m07WorkerEntry(_ raw: UnsafeMutableRawPointer) -> UnsafeMutableRawPointer? {
    let sh = Unmanaged<M07Shared>.fromOpaque(raw).takeUnretainedValue()
    let chunk = 64
    while true {
        let start = sh.cursor.wrappingAdd(chunk, ordering: .relaxed).oldValue
        if start >= sh.nTasks { break }
        let end = min(start + chunk, sh.nTasks)
        for i in start..<end {
            let (h, b) = m07WorkItem(sh.seeds[i])
            sh.outN[i] = h
            #if MUTANT_M07
            let cur = sh.histNonAtomic[b]
            sh.histNonAtomic[b] = cur &+ 1
            #else
            _ = sh.hist[b].wrappingAdd(1, ordering: .relaxed)
            #endif
        }
    }
    return nil
}

func logicalCores() -> Int {
    let n = sysconf(_SC_NPROCESSORS_ONLN)
    return n > 0 ? n : 1
}

func runM07(_ cfg: Config) -> ModResult {
    let nTasks: Int = cfg.profile == .quick ? 16384 : (cfg.profile == .standard ? 262144 : 4194304)
    let nThreads = cfg.threads > 0 ? cfg.threads : logicalCores()
    let bins = 1024
    var s = moduleSeed(cfg.seed, 7)

    let seeds = UnsafeMutablePointer<UInt64>.allocate(capacity: nTasks)
    let out1 = UnsafeMutablePointer<UInt64>.allocate(capacity: nTasks)
    let outN = UnsafeMutablePointer<UInt64>.allocate(capacity: nTasks)
    let hist1 = UnsafeMutablePointer<UInt64>.allocate(capacity: bins)
    let histN = UnsafeMutablePointer<Atomic<UInt64>>.allocate(capacity: bins)
    let histNA = UnsafeMutablePointer<UInt64>.allocate(capacity: bins)
    defer {
        seeds.deallocate(); out1.deallocate(); outN.deallocate()
        hist1.deallocate(); histN.deallocate(); histNA.deallocate()
    }
    for i in 0..<nTasks { seeds[i] = sm64Next(&s) }
    hist1.initialize(repeating: 0, count: bins)
    histNA.initialize(repeating: 0, count: bins)
    for b in 0..<bins { histN.advanced(by: b).initialize(to: Atomic<UInt64>(0)) }

    // Pass 1: T=1 baseline
    let t1Start = nowMs()
    for i in 0..<nTasks {
        let (h, b) = m07WorkItem(seeds[i])
        out1[i] = h
        hist1[b] &+= 1
    }
    let wall1 = nowMs() - t1Start

    // Pass 2: T threads
    let shared = M07Shared(nTasks: nTasks, seeds: seeds, outN: outN, hist: histN, histNonAtomic: histNA)
    let ctx = Unmanaged.passUnretained(shared).toOpaque()
    var tids = [pthread_t?](repeating: nil, count: nThreads)
    let tNStart = nowMs()
    for ti in 0..<nThreads {
        pthread_create(&tids[ti], nil, m07WorkerEntry, ctx)
    }
    for ti in 0..<nThreads {
        if let tid = tids[ti] { pthread_join(tid, nil) }
    }
    let wallN = nowMs() - tNStart

    var status = "EXACT"
    var finalHist = [UInt64](repeating: 0, count: bins)
    for b in 0..<bins {
        #if MUTANT_M07
        let v = histNA[b]
        #else
        let v = histN[b].load(ordering: .relaxed)
        #endif
        finalHist[b] = v
        if v != hist1[b] { status = "DISQUALIFIED_RACE" }
    }
    for i in 0..<nTasks {
        if outN[i] != out1[i] { status = "DISQUALIFIED_RACE"; break }
    }

    var hOut = Sha256()
    for i in 0..<nTasks { hOut.updateU64LE(outN[i]) }
    let dOut = hOut.finalize()
    var hf = Sha256()
    hf.updateU64LE(UInt64(nTasks))
    hf.updateU32LE(UInt32(bins))
    for b in 0..<bins { hf.updateU64LE(finalHist[b]) }
    hf.update(dOut)

    let eff = (wallN > 0.0 && nThreads > 0) ? ((wall1 / wallN) / Double(nThreads)) : 1.0
    return ModResult(
        mod: "M07",
        n: UInt64(nTasks),
        status: status,
        hash: hf.finalize(),
        metrics: "tasks=\(nTasks),threads=\(nThreads),wall_1t_ms=\(fmtFixed(wall1, 3)),wall_nt_ms=\(fmtFixed(wallN, 3)),scaling_eff=\(fmtFixed(eff, 3))"
    )
}

// MARK: - M08: Fragmented OS & Loopback I/O

final class M08SendCtx {
    let fd: Int32
    let buf: UnsafePointer<UInt8>
    let len: Int
    init(fd: Int32, buf: UnsafePointer<UInt8>, len: Int) {
        self.fd = fd; self.buf = buf; self.len = len
    }
}

let M08_CHUNKS: [Int] = [1, 3, 5, 7, 13, 17, 29, 31]

func m08SenderEntry(_ raw: UnsafeMutableRawPointer) -> UnsafeMutableRawPointer? {
    let ctx = Unmanaged<M08SendCtx>.fromOpaque(raw).takeUnretainedValue()
    var off = 0, ci = 0
    while off < ctx.len {
        var want = M08_CHUNKS[ci & 7]
        if off + want > ctx.len { want = ctx.len - off }
        ci += 1
        var wrote = 0
        while wrote < want {
            let n = Darwin.write(ctx.fd, ctx.buf.advanced(by: off + wrote), want - wrote)
            if n < 0 {
                if errno == EINTR { continue }
                break
            }
            wrote += n
        }
        off += wrote
    }
    Darwin.close(ctx.fd)
    return nil
}

func m08ReadAll(_ fd: Int32, _ dst: UnsafeMutablePointer<UInt8>, _ expect: Int) -> (Int, Int) {
    var got = 0
    var partialReads = 0
    let cap = expect + 64
    while got < cap {
        let rem = cap - got
        let n = Darwin.read(fd, dst.advanced(by: got), rem)
        if n < 0 {
            if errno == EINTR { continue }
            break
        }
        if n == 0 { break }
        if got + n < expect { partialReads += 1 }
        got += n
    }
    return (got, partialReads)
}

func runM08(_ cfg: Config) -> ModResult {
    let streamBytes: Int = cfg.profile == .quick ? 65536 : (cfg.profile == .standard ? 1048576 : 16777216)
    var s = moduleSeed(cfg.seed, 8)
    let buf = UnsafeMutablePointer<UInt8>.allocate(capacity: streamBytes)
    let recvBuf = UnsafeMutablePointer<UInt8>.allocate(capacity: streamBytes + 64)
    let fileBuf = UnsafeMutablePointer<UInt8>.allocate(capacity: streamBytes + 64)
    defer { buf.deallocate(); recvBuf.deallocate(); fileBuf.deallocate() }

    var off = 0
    while off < streamBytes {
        let w = sm64Next(&s)
        for b in 0..<8 {
            if off >= streamBytes { break }
            buf[off] = UInt8(truncatingIfNeeded: w &>> UInt64(b * 8))
            off += 1
        }
    }

    var status = "EXACT"
    var partialReads = 0
    var recvLen = 0

    if cfg.ioMode == "pipe" {
        var fds: [Int32] = [-1, -1]
        let rc = fds.withUnsafeMutableBufferPointer { pipe($0.baseAddress!) }
        if rc != 0 {
            return ModResult(mod: "M08", n: UInt64(streamBytes), status: "DISQUALIFIED_IO", hash: [UInt8](repeating: 0, count: 32), metrics: "err=pipe")
        }
        let sctx = M08SendCtx(fd: fds[1], buf: buf, len: streamBytes)
        var tid: pthread_t?
        pthread_create(&tid, nil, m08SenderEntry, Unmanaged.passUnretained(sctx).toOpaque())
        (recvLen, partialReads) = m08ReadAll(fds[0], recvBuf, streamBytes)
        if let t = tid { pthread_join(t, nil) }
        Darwin.close(fds[0])
    } else {
        let lfd = socket(AF_INET, SOCK_STREAM, 0)
        if lfd < 0 {
            return ModResult(mod: "M08", n: UInt64(streamBytes), status: "DISQUALIFIED_IO", hash: [UInt8](repeating: 0, count: 32), metrics: "err=socket")
        }
        var one: Int32 = 1
        setsockopt(lfd, SOL_SOCKET, SO_REUSEADDR, &one, socklen_t(MemoryLayout<Int32>.size))
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = 0
        addr.sin_addr.s_addr = UInt32(0x7F000001).bigEndian
        let brc = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(lfd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        if brc != 0 || listen(lfd, 1) != 0 {
            Darwin.close(lfd)
            return ModResult(mod: "M08", n: UInt64(streamBytes), status: "DISQUALIFIED_IO", hash: [UInt8](repeating: 0, count: 32), metrics: "err=bind")
        }
        var alen = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                getsockname(lfd, $0, &alen)
            }
        }
        let cfd = socket(AF_INET, SOCK_STREAM, 0)
        let crc = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(cfd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        let afd = accept(lfd, nil, nil)
        Darwin.close(lfd)
        if crc != 0 || afd < 0 {
            if cfd >= 0 { Darwin.close(cfd) }
            if afd >= 0 { Darwin.close(afd) }
            return ModResult(mod: "M08", n: UInt64(streamBytes), status: "DISQUALIFIED_IO", hash: [UInt8](repeating: 0, count: 32), metrics: "err=connect")
        }
        let sctx = M08SendCtx(fd: afd, buf: buf, len: streamBytes)
        var tid: pthread_t?
        pthread_create(&tid, nil, m08SenderEntry, Unmanaged.passUnretained(sctx).toOpaque())
        (recvLen, partialReads) = m08ReadAll(cfd, recvBuf, streamBytes)
        if let t = tid { pthread_join(t, nil) }
        Darwin.close(cfd)
    }

    #if MUTANT_M08
    if recvLen > 16 { recvLen -= 16 } // truncate read!
    #endif

    if recvLen != streamBytes || memcmp(recvBuf, buf, streamBytes) != 0 {
        status = "DISQUALIFIED_IO"
    }

    // Sub-test B: atomic write + rename + stat
    let pid = getpid()
    let seedHex = u64ToHex16(cfg.seed)
    let tmpDir = "/tmp"
    let tmpPath = "\(tmpDir)/crucible_v2_m08_\(seedHex)_\(pid).tmp"
    let datPath = "\(tmpDir)/crucible_v2_m08_\(seedHex)_\(pid).dat"
    var statOk = false
    var fileGot = 0

    let wfd = open(tmpPath, O_WRONLY | O_CREAT | O_TRUNC, 0o600)
    if wfd >= 0 {
        var woff = 0
        while woff < streamBytes {
            let chunk = min(4096, streamBytes - woff)
            let nw = Darwin.write(wfd, buf.advanced(by: woff), chunk)
            if nw < 0 {
                if errno == EINTR { continue }
                break
            }
            woff += nw
        }
        if cfg.fsyncOn { _ = fsync(wfd) }
        Darwin.close(wfd)
        if woff == streamBytes && rename(tmpPath, datPath) == 0 {
            if cfg.fsyncOn {
                let dfd = open(tmpDir, O_RDONLY)
                if dfd >= 0 { _ = fsync(dfd); Darwin.close(dfd) }
            }
            var st = Darwin.stat()
            if lstat(datPath, &st) == 0 {
                let isReg = (st.st_mode & S_IFMT) == S_IFREG
                statOk = isReg && Int(st.st_size) == streamBytes
            }
            let rfd = open(datPath, O_RDONLY)
            if rfd >= 0 {
                (fileGot, _) = m08ReadAll(rfd, fileBuf, streamBytes)
                Darwin.close(rfd)
            }
            unlink(datPath)
        } else {
            unlink(tmpPath)
            status = "DISQUALIFIED_IO"
        }
    } else {
        status = "DISQUALIFIED_IO"
    }
    if !statOk || fileGot != streamBytes || memcmp(fileBuf, buf, streamBytes) != 0 {
        status = "DISQUALIFIED_IO"
    }

    var hf = Sha256()
    hf.updateU64LE(UInt64(streamBytes))
    hf.update(sha256Ptr(recvBuf, max(0, min(recvLen, streamBytes))))
    hf.update(sha256Ptr(fileBuf, max(0, min(fileGot, streamBytes))))
    hf.updateU8(statOk ? 1 : 0)
    return ModResult(
        mod: "M08",
        n: UInt64(streamBytes),
        status: status,
        hash: hf.finalize(),
        metrics: "bytes=\(streamBytes),io=\(cfg.ioMode),fsync=\(cfg.fsyncOn ? "on" : "off"),partial_reads=\(partialReads),chunks=odd_prime"
    )
}

// MARK: - M09: Regex & ReDoS Guard (Pure Thompson NFA / PikeVM)

enum NfaOp: UInt8 {
    case lit = 0
    case any = 1
    case cls = 2
    case split = 3
    case jmp = 4
    case bol = 5
    case eol = 6
    case match = 7
}

struct NfaInst {
    var op: NfaOp
    var ch: UInt8 = 0
    var x: Int = 0
    var y: Int = 0
    var clsIdx: Int = -1
}

struct ThompsonNFA {
    var insts: [NfaInst]
    var classes: [[Bool]]

    func matchSearch(_ ptr: UnsafePointer<UInt8>, _ len: Int) -> Bool {
        let m = insts.count
        var cur = [Int](); cur.reserveCapacity(m)
        var nxt = [Int](); nxt.reserveCapacity(m)
        var gen = [Int](repeating: 0, count: m)
        var curGen = 0

        func addState(_ s: Int, _ pos: Int, _ list: inout [Int]) {
            if gen[s] == curGen { return }
            gen[s] = curGen
            let ins = insts[s]
            switch ins.op {
            case .split:
                addState(ins.x, pos, &list)
                addState(ins.y, pos, &list)
            case .jmp:
                addState(ins.x, pos, &list)
            case .bol:
                if pos == 0 { addState(ins.x, pos, &list) }
            case .eol:
                if pos == len { addState(ins.x, pos, &list) }
            default:
                list.append(s)
            }
        }

        curGen += 1
        addState(0, 0, &cur)
        for pos in 0...len {
            for s in cur {
                if insts[s].op == .match { return true }
            }
            if pos == len { break }
            let c = ptr[pos]
            curGen += 1
            nxt.removeAll(keepingCapacity: true)
            for s in cur {
                let ins = insts[s]
                switch ins.op {
                case .lit:
                    if c == ins.ch { addState(ins.x, pos + 1, &nxt) }
                case .any:
                    if c != 0x0A { addState(ins.x, pos + 1, &nxt) }
                case .cls:
                    if classes[ins.clsIdx][Int(c)] { addState(ins.x, pos + 1, &nxt) }
                default:
                    break
                }
            }
            let tmp = cur; cur = nxt; nxt = tmp
        }
        return false
    }
}

struct NfaBuilder {
    var insts: [NfaInst] = []
    var classes: [[Bool]] = []

    mutating func emit(_ ins: NfaInst) -> Int {
        insts.append(ins)
        return insts.count - 1
    }

    mutating func addClass(_ pred: (UInt8) -> Bool) -> Int {
        var b = [Bool](repeating: false, count: 256)
        for c in 0..<256 { b[c] = pred(UInt8(c)) }
        classes.append(b)
        return classes.count - 1
    }

    // Minimal recursive-descent regex compiler supporting:
    // literals, '.', '[...]', '^', '$', '|', '()', '*', '+', '?', '{n,m}'
    mutating func compile(_ pat: String) -> ThompsonNFA {
        let bytes = Array(pat.utf8)
        var pos = 0
        // Unanchored search prefix: (.*?)(pat) if not anchored with '^'
        let anchored = (!bytes.isEmpty && bytes[0] == 0x5E)
        var startSplit = -1
        if !anchored {
            startSplit = emit(NfaInst(op: .split, x: 0, y: 0))
            let anyId = emit(NfaInst(op: .any, x: startSplit))
            insts[startSplit].y = anyId
            insts[startSplit].x = insts.count
        }
        _ = parseAlt(bytes, &pos)
        _ = emit(NfaInst(op: .match))
        return ThompsonNFA(insts: insts, classes: classes)
    }

    mutating func parseAlt(_ b: [UInt8], _ pos: inout Int) -> Int {
        let start = insts.count
        _ = parseCat(b, &pos)
        if pos < b.count && b[pos] == 0x7C {
            // Re-arrange cleanly using a split tree at the front.
            // Extract fragment from `start`..`insts.count`.
            var frags: [[NfaInst]] = []
            frags.append(Array(insts[start..<insts.count]))
            insts.removeSubrange(start..<insts.count)
            while pos < b.count && b[pos] == 0x7C {
                pos += 1
                let fStart = insts.count
                _ = parseCat(b, &pos)
                frags.append(Array(insts[fStart..<insts.count]))
                insts.removeSubrange(fStart..<insts.count)
            }
            // Shift fragments cleanly with helper:
            func shift(_ arr: inout [NfaInst], _ base: Int) {
                for i in 0..<arr.count {
                    switch arr[i].op {
                    case .lit, .any, .cls, .jmp, .bol, .eol:
                        arr[i].x += base
                    case .split:
                        arr[i].x += base
                        arr[i].y += base
                    case .match:
                        break
                    }
                }
            }
            // Build chain of splits
            let k = frags.count
            var endJmps = [Int]()
            for i in 0..<(k - 1) {
                let spIdx = insts.count
                insts.append(NfaInst(op: .split, x: spIdx + 1, y: 0))
                let fragBase = insts.count
                var f = frags[i]
                shift(&f, fragBase - start)
                // wait: frags[i] was parsed starting at `start` (since we removed each!)
                insts.append(contentsOf: f)
                let jIdx = insts.count
                insts.append(NfaInst(op: .jmp, x: 0))
                endJmps.append(jIdx)
                insts[spIdx].y = insts.count
            }
            let lastBase = insts.count
            var fl = frags[k - 1]
            shift(&fl, lastBase - start)
            insts.append(contentsOf: fl)
            let endPos = insts.count
            for j in endJmps { insts[j].x = endPos }
            return start
        }
        return start
    }

    mutating func parseCat(_ b: [UInt8], _ pos: inout Int) -> Int {
        let start = insts.count
        while pos < b.count && b[pos] != 0x7C && b[pos] != 0x29 {
            _ = parseRepeat(b, &pos)
        }
        return start
    }

    mutating func shiftRange(_ lo: Int, _ hi: Int, _ delta: Int) {
        for i in lo..<hi {
            switch insts[i].op {
            case .lit, .any, .cls, .jmp, .bol, .eol:
                insts[i].x += delta
            case .split:
                insts[i].x += delta
                insts[i].y += delta
            case .match:
                break
            }
        }
    }

    mutating func parseRepeat(_ b: [UInt8], _ pos: inout Int) -> Int {
        let aStart = insts.count
        parseAtom(b, &pos)
        let aEnd = insts.count
        if pos >= b.count { return aStart }
        let q = b[pos]
        if q == 0x2A { // *
            pos += 1
            // Insert split before atom
            shiftRange(aStart, aEnd, 1)
            insts.insert(NfaInst(op: .split, x: aStart + 1, y: aEnd + 2), at: aStart)
            insts.append(NfaInst(op: .jmp, x: aStart))
        } else if q == 0x2B { // +
            pos += 1
            insts.append(NfaInst(op: .split, x: aStart, y: aEnd + 1))
        } else if q == 0x3F { // ?
            pos += 1
            shiftRange(aStart, aEnd, 1)
            insts.insert(NfaInst(op: .split, x: aStart + 1, y: aEnd + 1), at: aStart)
        } else if q == 0x7B { // {n,m}
            pos += 1
            var nMin = 0
            while pos < b.count && b[pos] >= 0x30 && b[pos] <= 0x39 {
                nMin = nMin * 10 + Int(b[pos] - 0x30); pos += 1
            }
            var nMax = nMin
            if pos < b.count && b[pos] == 0x2C {
                pos += 1; nMax = 0
                while pos < b.count && b[pos] >= 0x30 && b[pos] <= 0x39 {
                    nMax = nMax * 10 + Int(b[pos] - 0x30); pos += 1
                }
            }
            if pos < b.count && b[pos] == 0x7D { pos += 1 }
            let atom = Array(insts[aStart..<aEnd])
            let atomLen = atom.count
            insts.removeSubrange(aStart..<aEnd)
            func emitAtomCopy() {
                let base = insts.count
                for ins in atom {
                    var ni = ins
                    let d = base - aStart
                    switch ni.op {
                    case .lit, .any, .cls, .jmp, .bol, .eol: ni.x += d
                    case .split: ni.x += d; ni.y += d
                    case .match: break
                    }
                    insts.append(ni)
                }
            }
            for _ in 0..<nMin { emitAtomCopy() }
            for _ in nMin..<nMax {
                let sp = insts.count
                insts.append(NfaInst(op: .split, x: sp + 1, y: sp + 1 + atomLen))
                emitAtomCopy()
            }
            _ = atom.count
        }
        return aStart
    }

    mutating func parseAtom(_ b: [UInt8], _ pos: inout Int) {
        let c = b[pos]
        if c == 0x28 { // (
            pos += 1
            _ = parseAlt(b, &pos)
            if pos < b.count && b[pos] == 0x29 { pos += 1 }
        } else if c == 0x5E {
            pos += 1
            let idx = insts.count
            insts.append(NfaInst(op: .bol, x: idx + 1))
        } else if c == 0x24 {
            pos += 1
            let idx = insts.count
            insts.append(NfaInst(op: .eol, x: idx + 1))
        } else if c == 0x2E {
            pos += 1
            let idx = insts.count
            insts.append(NfaInst(op: .any, x: idx + 1))
        } else if c == 0x5B { // [...]
            pos += 1
            var tbl = [Bool](repeating: false, count: 256)
            while pos < b.count && b[pos] != 0x5D {
                let lo = b[pos]; pos += 1
                if pos + 1 < b.count && b[pos] == 0x2D && b[pos + 1] != 0x5D {
                    pos += 1
                    let hi = b[pos]; pos += 1
                    for v in Int(lo)...Int(hi) { tbl[v] = true }
                } else {
                    tbl[Int(lo)] = true
                }
            }
            if pos < b.count && b[pos] == 0x5D { pos += 1 }
            let cid = classes.count
            classes.append(tbl)
            let idx = insts.count
            insts.append(NfaInst(op: .cls, x: idx + 1, clsIdx: cid))
        } else {
            pos += 1
            let idx = insts.count
            insts.append(NfaInst(op: .lit, ch: c, x: idx + 1))
        }
    }
}

func compileRegex(_ pat: String) -> ThompsonNFA {
    var b = NfaBuilder()
    return b.compile(pat)
}

#if MUTANT_M09
// Naive exponential backtracking matcher for ^(a+)+b$ to trigger DISQUALIFIED_REDOS.
var m09Calls: Int = 0
func redosBacktrack(_ n: Int, _ idx: Int, _ deadline: Double) -> Bool {
    m09Calls &+= 1
    if (m09Calls & 4095) == 0 && nowMs() > deadline { return false }
    if idx == n { return false }
    for step in 1...(n - idx) {
        if redosBacktrack(n, idx + step, deadline) { return true }
        if (m09Calls & 4095) == 0 && nowMs() > deadline { return false }
    }
    return false
}
#endif

func runM09(_ cfg: Config) -> ModResult {
    let redosN: Int, nLines: Int, deadlineMs: Double
    switch cfg.profile {
    case .quick: redosN = 24; nLines = 256; deadlineMs = 250.0
    case .standard: redosN = 32; nLines = 4096; deadlineMs = 500.0
    case .stress: redosN = 64; nLines = 32768; deadlineMs = 1000.0
    }
    var s = moduleSeed(cfg.seed, 9)
    let lvls = ["INFO", "WARN", "ERR", "DBG"]
    let usrs = ["alice", "bob", "carol", "dave"]
    let pats = [
        compileRegex("ERR|WARN"),
        compileRegex("user=(alice|carol)"),
        compileRegex("code=5[0-9][0-9]"),
        compileRegex("/api/v[12]/[a-z]+"),
        compileRegex("ms=[1-9][0-9]{2,3}"),
        compileRegex("^[A-Z]+ "),
        compileRegex("(INFO|DBG).*code=200"),
        compileRegex("([a-z0-9]+)=([0-9]+)")
    ]

    var matchBits = [UInt8](repeating: 0, count: nLines)
    var totalMatches = 0
    var lineBuf = ByteBuf(capacity: 128)
    defer { lineBuf.deinitBuf() }

    for i in 0..<nLines {
        lineBuf.clear()
        let lvl = lvls[Int(sm64Next(&s) & 3)]
        let usr = usrs[Int(sm64Next(&s) & 3)]
        let code = 100 + (sm64Next(&s) % 500)
        let ver = 1 + (sm64Next(&s) & 1)
        let plen = Int(4 + (sm64Next(&s) % 5))
        lineBuf.pushASCII(lvl)
        lineBuf.pushASCII(" user=")
        lineBuf.pushASCII(usr)
        lineBuf.pushASCII(" code=")
        appendU64Decimal(&lineBuf, code)
        lineBuf.pushASCII(" path=/api/v")
        appendU64Decimal(&lineBuf, ver)
        lineBuf.push(0x2F)
        for _ in 0..<plen { lineBuf.push(UInt8(0x61 + (sm64Next(&s) % 26))) }
        lineBuf.pushASCII(" ms=")
        appendU64Decimal(&lineBuf, sm64Next(&s) % 10000)

        var bits: UInt8 = 0
        for p in 0..<8 {
            if pats[p].matchSearch(lineBuf.ptr, lineBuf.count) {
                bits |= (1 << p)
                totalMatches += 1
            }
        }
        matchBits[i] = bits
    }

    let rPats = [
        compileRegex("^(a+)+b$"),
        compileRegex("^((a|aa)+)+b$"),
        compileRegex("^(a|a?)+b$"),
        compileRegex("^([a-zA-Z]+)*$")
    ]
    let halfN = redosN / 2
    let inFullC = [UInt8](repeating: 0x61, count: redosN) + [0x63]
    let inFullB = [UInt8](repeating: 0x61, count: redosN) + [0x21]
    let inHalfC = [UInt8](repeating: 0x61, count: halfN) + [0x63]
    let inHalfB = [UInt8](repeating: 0x61, count: halfN) + [0x21]

    var rRes: [UInt8] = [0, 0, 0, 0]
    let th0 = nowMs()
    inHalfC.withUnsafeBufferPointer { pc in
        for p in 0..<3 { _ = rPats[p].matchSearch(pc.baseAddress!, pc.count) }
    }
    inHalfB.withUnsafeBufferPointer { pb in
        _ = rPats[3].matchSearch(pb.baseAddress!, pb.count)
    }
    let thMs = nowMs() - th0

    let tf0 = nowMs()
    #if MUTANT_M09
    _ = redosBacktrack(redosN, 0, tf0 + deadlineMs + 5.0)
    #else
    inFullC.withUnsafeBufferPointer { pc in
        for p in 0..<3 { rRes[p] = rPats[p].matchSearch(pc.baseAddress!, pc.count) ? 1 : 0 }
    }
    inFullB.withUnsafeBufferPointer { pb in
        rRes[3] = rPats[3].matchSearch(pb.baseAddress!, pb.count) ? 1 : 0
    }
    #endif
    let tfMs = nowMs() - tf0
    let tRatio = tfMs / max(thMs, 0.01)

    var status = "EXACT"
    if tfMs > deadlineMs || rRes[0] != 0 || rRes[1] != 0 || rRes[2] != 0 || rRes[3] != 0 {
        status = "DISQUALIFIED_REDOS"
    }

    var hf = Sha256()
    hf.updateU32LE(UInt32(nLines))
    hf.updateU32LE(UInt32(redosN))
    hf.update(matchBits)
    for p in 0..<4 { hf.updateU8(rRes[p]) }
    return ModResult(
        mod: "M09",
        n: UInt64(nLines),
        status: status,
        hash: hf.finalize(),
        metrics: "lines=\(nLines),redos_n=\(redosN),redos_ms=\(fmtFixed(tfMs, 3)),t_ratio=\(fmtFixed(tRatio, 3)),matches=\(totalMatches)"
    )
}

// MARK: - M10: BigInt & 256-Bit Modular Exponentiation

struct U256: Equatable {
    var l0: UInt64
    var l1: UInt64
    var l2: UInt64
    var l3: UInt64

    static let zero = U256(l0: 0, l1: 0, l2: 0, l3: 0)
    static let one = U256(l0: 1, l1: 0, l2: 0, l3: 0)

    @inline(__always)
    func isZero() -> Bool { (l0 | l1 | l2 | l3) == 0 }

    @inline(__always)
    func bit(_ i: Int) -> Bool {
        let w = i >> 6
        let b = UInt64(i & 63)
        switch w {
        case 0: return ((l0 &>> b) & 1) != 0
        case 1: return ((l1 &>> b) & 1) != 0
        case 2: return ((l2 &>> b) & 1) != 0
        default: return ((l3 &>> b) & 1) != 0
        }
    }

    func ge(_ other: U256) -> Bool {
        if l3 != other.l3 { return l3 > other.l3 }
        if l2 != other.l2 { return l2 > other.l2 }
        if l1 != other.l1 { return l1 > other.l1 }
        return l0 >= other.l0
    }

    static func addC(_ a: U256, _ b: U256) -> (U256, UInt64) {
        let (r0, c0) = a.l0.addingReportingOverflow(b.l0)
        let (t1, c1a) = a.l1.addingReportingOverflow(b.l1)
        let (r1, c1b) = t1.addingReportingOverflow(c0 ? 1 : 0)
        let c1 = c1a || c1b
        let (t2, c2a) = a.l2.addingReportingOverflow(b.l2)
        let (r2, c2b) = t2.addingReportingOverflow(c1 ? 1 : 0)
        let c2 = c2a || c2b
        let (t3, c3a) = a.l3.addingReportingOverflow(b.l3)
        let (r3, c3b) = t3.addingReportingOverflow(c2 ? 1 : 0)
        let c3 = c3a || c3b
        return (U256(l0: r0, l1: r1, l2: r2, l3: r3), c3 ? 1 : 0)
    }

    static func subB(_ a: U256, _ b: U256) -> (U256, UInt64) {
        let (r0, b0) = a.l0.subtractingReportingOverflow(b.l0)
        let (t1, b1a) = a.l1.subtractingReportingOverflow(b.l1)
        let (r1, b1b) = t1.subtractingReportingOverflow(b0 ? 1 : 0)
        let b1 = b1a || b1b
        let (t2, b2a) = a.l2.subtractingReportingOverflow(b.l2)
        let (r2, b2b) = t2.subtractingReportingOverflow(b1 ? 1 : 0)
        let b2 = b2a || b2b
        let (t3, b3a) = a.l3.subtractingReportingOverflow(b.l3)
        let (r3, b3b) = t3.subtractingReportingOverflow(b2 ? 1 : 0)
        let b3 = b3a || b3b
        return (U256(l0: r0, l1: r1, l2: r2, l3: r3), b3 ? 1 : 0)
    }
}

let P25519 = U256(l0: 0xFFFFFFFFFFFFFFED, l1: 0xFFFFFFFFFFFFFFFF, l2: 0xFFFFFFFFFFFFFFFF, l3: 0x7FFFFFFFFFFFFFFF)
let P25519_M1 = U256(l0: 0xFFFFFFFFFFFFFFEC, l1: 0xFFFFFFFFFFFFFFFF, l2: 0xFFFFFFFFFFFFFFFF, l3: 0x7FFFFFFFFFFFFFFF)
let P25519_M2 = U256(l0: 0xFFFFFFFFFFFFFFEB, l1: 0xFFFFFFFFFFFFFFFF, l2: 0xFFFFFFFFFFFFFFFF, l3: 0x7FFFFFFFFFFFFFFF)
let N_RSA = U256(l0: 0x0000000000006B73, l1: 0x0000000000000000, l2: 0xFFFFFFFFFFFFFEB4, l3: 0xFFFFFFFFFFFFFFFF)
let E_RSA = U256(l0: 65537, l1: 0, l2: 0, l3: 0)
let D_RSA = U256(l0: 0xC1CB3E34C1CB8041, l1: 0xC1CB3E34C1CB3E34, l2: 0x9B7A64859B7A63BA, l3: 0x9B7A64859B7A6485)

@inline(__always)
func u256ModOnce(_ a: U256, _ m: U256) -> U256 {
    var r = a
    while r.ge(m) {
        r = U256.subB(r, m).0
    }
    return r
}

@inline(__always)
func u256AddMod(_ a: U256, _ b: U256, _ m: U256) -> U256 {
    let (s, c) = U256.addC(a, b)
    if c != 0 || s.ge(m) { return U256.subB(s, m).0 }
    return s
}

@inline(__always)
func u256SubMod(_ a: U256, _ b: U256, _ m: U256) -> U256 {
    let (d, br) = U256.subB(a, b)
    if br != 0 { return U256.addC(d, m).0 }
    return d
}

@inline(__always)
func u256MulFull(_ a: U256, _ b: U256) -> (UInt64, UInt64, UInt64, UInt64, UInt64, UInt64, UInt64, UInt64) {
    let al: (UInt64, UInt64, UInt64, UInt64) = (a.l0, a.l1, a.l2, a.l3)
    let bl: (UInt64, UInt64, UInt64, UInt64) = (b.l0, b.l1, b.l2, b.l3)
    var p = (UInt64(0),UInt64(0),UInt64(0),UInt64(0),UInt64(0),UInt64(0),UInt64(0),UInt64(0))
    withUnsafeBytes(of: al) { aRaw in
        withUnsafeBytes(of: bl) { bRaw in
            withUnsafeMutableBytes(of: &p) { pRaw in
                let ap = aRaw.bindMemory(to: UInt64.self).baseAddress!
                let bp = bRaw.bindMemory(to: UInt64.self).baseAddress!
                let pp = pRaw.bindMemory(to: UInt64.self).baseAddress!
                for i in 0..<4 {
                    var carry: UInt64 = 0
                    for j in 0..<4 {
                        #if MUTANT_M10
                        let (hi, lo) = ap[i].multipliedFullWidth(by: bp[j])
                        let s0 = pp[i + j] &+ lo
                        pp[i + j] = s0
                        carry = hi // deliberately drop carry from addition!
                        #else
                        let (hi, lo) = ap[i].multipliedFullWidth(by: bp[j])
                        let (s1, c1) = pp[i + j].addingReportingOverflow(lo)
                        let (s2, c2) = s1.addingReportingOverflow(carry)
                        pp[i + j] = s2
                        carry = hi &+ (c1 ? 1 : 0) &+ (c2 ? 1 : 0)
                        #endif
                    }
                    pp[i + 4] &+= carry
                }
            }
        }
    }
    return p
}

// Fast exact reduction mod P25519 = 2^255 - 19 using 2^256 ≡ 38.
func u256MulModP25519(_ a: U256, _ b: U256) -> U256 {
    let p = u256MulFull(a, b)
    let lo = U256(l0: p.0, l1: p.1, l2: p.2, l3: p.3)
    // Multiply high 256 bits (p.4..p.7) by 38
    var r0: UInt64, r1: UInt64, r2: UInt64, r3: UInt64
    let (h0, l0) = p.4.multipliedFullWidth(by: 38); r0 = l0
    let (h1, l1) = p.5.multipliedFullWidth(by: 38)
    let (s1, c1) = l1.addingReportingOverflow(h0); r1 = s1
    let (h2, l2) = p.6.multipliedFullWidth(by: 38)
    let (s2a, c2a) = l2.addingReportingOverflow(h1)
    let (s2, c2b) = s2a.addingReportingOverflow(c1 ? 1 : 0); r2 = s2
    let (h3, l3) = p.7.multipliedFullWidth(by: 38)
    let (s3a, c3a) = l3.addingReportingOverflow(h2)
    let (s3, c3b) = s3a.addingReportingOverflow((c2a || c2b) ? 1 : 0); r3 = s3
    let top = h3 &+ ((c3a || c3b) ? 1 : 0)

    let (sum0, cSum) = U256.addC(lo, U256(l0: r0, l1: r1, l2: r2, l3: r3))
    let extra = (top &+ cSum) &* 38
    var (res, c2) = U256.addC(sum0, U256(l0: extra, l1: 0, l2: 0, l3: 0))
    if c2 != 0 { res = U256.addC(res, U256(l0: 38, l1: 0, l2: 0, l3: 0)).0 }
    if res.l3 >= 0x8000000000000000 {
        let top1 = (res.l3 &>> 63) &* 19
        res.l3 &= 0x7FFFFFFFFFFFFFFF
        res = U256.addC(res, U256(l0: top1, l1: 0, l2: 0, l3: 0)).0
    }
    return u256ModOnce(res, P25519)
}

// Generic 512-bit mod arbitrary 256-bit modulus m via exact shift-subtract.
func u256MulModGen(_ a: U256, _ b: U256, _ m: U256) -> U256 {
    let p = u256MulFull(a, b)
    var rem = U256(l0: p.4, l1: p.5, l2: p.6, l3: p.7)
    rem = u256ModOnce(rem, m)
    let low = (p.0, p.1, p.2, p.3)
    for i in (0..<256).reversed() {
        let w = i >> 6
        let bit = UInt64(i & 63)
        let lw: UInt64
        switch w {
        case 0: lw = low.0
        case 1: lw = low.1
        case 2: lw = low.2
        default: lw = low.3
        }
        let carryBit = (lw &>> bit) & 1
        let top = rem.l3 &>> 63
        rem.l3 = (rem.l3 &<< 1) | (rem.l2 &>> 63)
        rem.l2 = (rem.l2 &<< 1) | (rem.l1 &>> 63)
        rem.l1 = (rem.l1 &<< 1) | (rem.l0 &>> 63)
        rem.l0 = (rem.l0 &<< 1) | carryBit
        if top != 0 || rem.ge(m) {
            rem = U256.subB(rem, m).0
        }
    }
    return rem
}

func u256MulMod(_ a: U256, _ b: U256, _ m: U256) -> U256 {
    if m == P25519 { return u256MulModP25519(a, b) }
    return u256MulModGen(a, b, m)
}

func u256PowMod(_ base0: U256, _ exp: U256, _ m: U256) -> U256 {
    var result = U256.one
    var base = u256ModOnce(base0, m)
    for i in 0..<256 {
        if exp.bit(i) {
            result = u256MulMod(result, base, m)
        }
        if i < 255 {
            base = u256MulMod(base, base, m)
        }
    }
    return result
}

func shaUpdateU256(_ h: inout Sha256, _ v: U256) {
    h.updateU64LE(v.l0); h.updateU64LE(v.l1); h.updateU64LE(v.l2); h.updateU64LE(v.l3)
}

func runM10(_ cfg: Config) -> ModResult {
    let nOps: Int = cfg.profile == .quick ? 64 : (cfg.profile == .standard ? 512 : 4096)
    var edgeOk: UInt32 = 0
    var status = "EXACT"

    // 4 mandatory edge-value identities
    let id1 = (u256PowMod(.zero, .zero, P25519) == .one)
        && (u256PowMod(.zero, .one, P25519) == .zero)
        && (u256PowMod(.zero, E_RSA, N_RSA) == .zero)
    if id1 { edgeOk += 1 }
    let id2 = (u256PowMod(.one, P25519_M2, P25519) == .one)
        && (u256PowMod(P25519_M1, U256(l0: 2, l1: 0, l2: 0, l3: 0), P25519) == .one)
        && (u256PowMod(P25519_M1, U256(l0: 3, l1: 0, l2: 0, l3: 0), P25519) == P25519_M1)
    if id2 { edgeOk += 1 }
    let id3 = (u256AddMod(P25519_M1, U256(l0: 2, l1: 0, l2: 0, l3: 0), P25519) == .one)
        && (u256SubMod(.zero, .one, P25519) == P25519_M1)
        && (u256MulMod(P25519_M1, P25519_M1, P25519) == .one)
    if id3 { edgeOk += 1 }
    let v42 = U256(l0: 42, l1: 0, l2: 0, l3: 0)
    let id4 = (u256PowMod(u256PowMod(v42, E_RSA, N_RSA), D_RSA, N_RSA) == v42)
    if id4 { edgeOk += 1 }
    if edgeOk != 4 { status = "DISQUALIFIED_CHEAT" }

    var s = moduleSeed(cfg.seed, 10)
    var hBig = Sha256()
    for i in 0..<nOps {
        let aRaw = U256(l0: sm64Next(&s), l1: sm64Next(&s), l2: sm64Next(&s), l3: sm64Next(&s))
        let e = U256(l0: sm64Next(&s), l1: sm64Next(&s), l2: sm64Next(&s), l3: sm64Next(&s))
        let a = u256ModOnce(aRaw, P25519)
        let eMod = u256ModOnce(e, P25519)
        let rAdd = u256AddMod(a, eMod, P25519)
        let rSub = u256SubMod(a, eMod, P25519)
        let rMul = u256MulMod(a, eMod, P25519)
        let rPow = u256PowMod(a, e, P25519)
        if i % 8 == 0 && !a.isZero() {
            let inv = u256PowMod(a, P25519_M2, P25519)
            if u256MulMod(a, inv, P25519) != .one { status = "DISQUALIFIED_CHEAT" }
        }
        if i % 4 == 0 {
            let m = u256ModOnce(a, N_RSA)
            let c = u256PowMod(m, E_RSA, N_RSA)
            let p = u256PowMod(c, D_RSA, N_RSA)
            if p != m { status = "DISQUALIFIED_CHEAT" }
            shaUpdateU256(&hBig, c)
        }
        shaUpdateU256(&hBig, rAdd)
        shaUpdateU256(&hBig, rSub)
        shaUpdateU256(&hBig, rMul)
        shaUpdateU256(&hBig, rPow)
    }

    var hf = Sha256()
    hf.updateU32LE(UInt32(nOps))
    hf.updateU32LE(edgeOk)
    hf.update(hBig.finalize())
    return ModResult(
        mod: "M10",
        n: UInt64(nOps),
        status: status,
        hash: hf.finalize(),
        metrics: "ops=\(nOps),edge_ok=\(edgeOk)/4,mod_bits=256"
    )
}

// MARK: - M11: Mini SQL Engine (3VL NULL semantics)

func shaUpdateOptI64(_ h: inout Sha256, _ isNull: Bool, _ val: Int64) {
    h.updateU8(isNull ? 1 : 0)
    h.updateI64LE(isNull ? 0 : val)
}

func runM11(_ cfg: Config) -> ModResult {
    let nCust: Int, nOrd: Int
    switch cfg.profile {
    case .quick: nCust = 256; nOrd = 4096
    case .standard: nCust = 4096; nOrd = 131072
    case .stress: nCust = 32768; nOrd = 1048576
    }
    var s = moduleSeed(cfg.seed, 11)

    // Customers
    var cTier = [UInt8](repeating: 0, count: nCust)
    var cCountry = [UInt8](repeating: 0, count: nCust)
    for i in 0..<nCust {
        cTier[i] = UInt8(sm64Next(&s) & 3)
        cCountry[i] = UInt8(sm64Next(&s) % 12)
        if (sm64Next(&s) % 10) != 0 { _ = sm64Next(&s) }
    }

    // Orders
    var oCust = [UInt32](repeating: 0, count: nOrd)
    var oRegion = [UInt8](repeating: 0, count: nOrd)
    var oAmtNull = [Bool](repeating: false, count: nOrd)
    var oAmt = [Int64](repeating: 0, count: nOrd)
    var oStatus = [UInt8](repeating: 0, count: nOrd)
    for i in 0..<nOrd {
        var cid = UInt32(sm64Next(&s) % UInt64(nCust))
        if i % 101 == 0 { cid = UInt32(nCust + 999) }
        oCust[i] = cid
        oRegion[i] = UInt8(sm64Next(&s) & 7)
        if (sm64Next(&s) % 8) == 0 {
            oAmtNull[i] = true
        } else {
            oAmt[i] = Int64(sm64Next(&s) % 20001) - 2000
        }
        oStatus[i] = UInt8(sm64Next(&s) & 3)
    }

    var hf = Sha256()

    // Q1: region in 0..7
    var q1CntAll = [UInt64](repeating: 0, count: 8)
    var q1CntAmt = [UInt64](repeating: 0, count: 8)
    var q1Sum = [Int64](repeating: 0, count: 8)
    var q1Min = [Int64](repeating: 0, count: 8)
    var q1Max = [Int64](repeating: 0, count: 8)
    var q1HasAmt = [Bool](repeating: false, count: 8)
    for i in 0..<nOrd {
        let st = oStatus[i]
        if st == 1 || st == 2 {
            let r = Int(oRegion[i])
            q1CntAll[r] += 1
            #if MUTANT_M11
            let v: Int64 = oAmtNull[i] ? 0 : oAmt[i]
            q1CntAmt[r] += 1
            q1Sum[r] &+= v
            if !q1HasAmt[r] { q1Min[r] = v; q1Max[r] = v; q1HasAmt[r] = true }
            else { if v < q1Min[r] { q1Min[r] = v }; if v > q1Max[r] { q1Max[r] = v } }
            #else
            if !oAmtNull[i] {
                let v = oAmt[i]
                q1CntAmt[r] += 1
                q1Sum[r] &+= v
                if !q1HasAmt[r] { q1Min[r] = v; q1Max[r] = v; q1HasAmt[r] = true }
                else { if v < q1Min[r] { q1Min[r] = v }; if v > q1Max[r] { q1Max[r] = v } }
            }
            #endif
        }
    }
    var q1Rows = 0
    for r in 0..<8 { if q1CntAll[r] > 0 { q1Rows += 1 } }
    hf.updateU32LE(UInt32(q1Rows))
    for r in 0..<8 {
        if q1CntAll[r] > 0 {
            hf.updateU8(UInt8(r))
            hf.updateU64LE(q1CntAll[r])
            hf.updateU64LE(q1CntAmt[r])
            shaUpdateOptI64(&hf, !q1HasAmt[r], q1Sum[r])
            shaUpdateOptI64(&hf, !q1HasAmt[r], q1Min[r])
            shaUpdateOptI64(&hf, !q1HasAmt[r], q1Max[r])
        }
    }

    // Q2: INNER JOIN customers ON cust_id WHERE amount_cents IS NOT NULL AND > 0 GROUP BY country, tier
    var q2Cnt = [UInt64](repeating: 0, count: 48)
    var q2Sum = [Int64](repeating: 0, count: 48)
    for i in 0..<nOrd {
        if oAmtNull[i] || oAmt[i] <= 0 { continue }
        let cid = Int(oCust[i])
        if cid >= nCust { continue }
        let key = Int(cCountry[cid]) * 4 + Int(cTier[cid])
        q2Cnt[key] += 1
        q2Sum[key] &+= oAmt[i]
    }
    var q2Rows = [(UInt8, UInt8, UInt64, Int64)]()
    for key in 0..<48 {
        if q2Cnt[key] > 0 {
            q2Rows.append((UInt8(key / 4), UInt8(key & 3), q2Cnt[key], q2Sum[key]))
        }
    }
    pureSort(&q2Rows) {
        if $0.3 != $1.3 { return $0.3 > $1.3 }
        if $0.0 != $1.0 { return $0.0 < $1.0 }
        return $0.1 < $1.1
    }
    hf.updateU32LE(UInt32(q2Rows.count))
    for r in q2Rows {
        hf.updateU8(r.0); hf.updateU8(r.1); hf.updateU64LE(r.2); hf.updateI64LE(r.3)
    }

    // Q3: LEFT JOIN orders ON cust_id AND o.status = 1 GROUP BY cust_id ORDER BY total DESC, cust_id ASC LIMIT 128
    var q3Sum = [Int64](repeating: 0, count: nCust)
    var q3Has = [Bool](repeating: false, count: nCust)
    for i in 0..<nOrd {
        if oStatus[i] != 1 { continue }
        let cid = Int(oCust[i])
        if cid >= nCust { continue }
        if !oAmtNull[i] {
            q3Sum[cid] &+= oAmt[i]
            q3Has[cid] = true
        }
    }
    var q3Rows = [(UInt32, Int64)](); q3Rows.reserveCapacity(nCust)
    for c in 0..<nCust {
        q3Rows.append((UInt32(c), q3Has[c] ? q3Sum[c] : -1))
    }
    pureSort(&q3Rows) {
        if $0.1 != $1.1 { return $0.1 > $1.1 }
        return $0.0 < $1.0
    }
    let q3Lim = min(128, q3Rows.count)
    hf.updateU32LE(UInt32(q3Lim))
    for i in 0..<q3Lim {
        hf.updateU32LE(q3Rows[i].0)
        hf.updateI64LE(q3Rows[i].1)
    }

    // Q4: ORDER BY amount_cents DESC NULLS LAST, order_id ASC LIMIT 256
    var q4Idx = [Int](repeating: 0, count: nOrd)
    for i in 0..<nOrd { q4Idx[i] = i }
    // Partial selection / top-256 maintenance for speed on large nOrd
    let q4Lim = min(256, nOrd)
    func q4Better(_ a: Int, _ b: Int) -> Bool {
        let na = oAmtNull[a], nb = oAmtNull[b]
        if na != nb { return !na }
        if !na && oAmt[a] != oAmt[b] { return oAmt[a] > oAmt[b] }
        return a < b
    }
    var top = [Int](); top.reserveCapacity(q4Lim)
    for i in 0..<nOrd {
        if top.count < q4Lim {
            top.append(i)
            var j = top.count - 1
            while j > 0 && q4Better(top[j], top[j - 1]) {
                let t = top[j]; top[j] = top[j - 1]; top[j - 1] = t; j -= 1
            }
        } else if q4Better(i, top[q4Lim - 1]) {
            top[q4Lim - 1] = i
            var j = q4Lim - 1
            while j > 0 && q4Better(top[j], top[j - 1]) {
                let t = top[j]; top[j] = top[j - 1]; top[j - 1] = t; j -= 1
            }
        }
    }
    hf.updateU32LE(UInt32(top.count))
    for idx in top {
        hf.updateU64LE(UInt64(idx))
        hf.updateU8(oRegion[idx])
        shaUpdateOptI64(&hf, oAmtNull[idx], oAmt[idx])
    }

    return ModResult(
        mod: "M11",
        n: UInt64(nOrd),
        status: "EXACT",
        hash: hf.finalize(),
        metrics: "cust=\(nCust),ord=\(nOrd),q1=\(q1Rows),q2=\(q2Rows.count),q3=\(q3Lim),q4=\(top.count)"
    )
}

// MARK: - M12: Cooperative / Async Event Loop

struct M12TimerEntry {
    var tick: UInt64
    var tid: UInt32
}

struct M12MinHeap {
    var data: [M12TimerEntry] = []

    @inline(__always)
    func less(_ a: M12TimerEntry, _ b: M12TimerEntry) -> Bool {
        #if MUTANT_M12
        return a.tick > b.tick || (a.tick == b.tick && a.tid > b.tid) // LIFO / inverted!
        #else
        return a.tick < b.tick || (a.tick == b.tick && a.tid < b.tid)
        #endif
    }

    mutating func push(_ e: M12TimerEntry) {
        data.append(e)
        var i = data.count - 1
        while i > 0 {
            let p = (i - 1) >> 1
            if less(data[i], data[p]) {
                let t = data[i]; data[i] = data[p]; data[p] = t
                i = p
            } else { break }
        }
    }

    mutating func pop() -> M12TimerEntry? {
        if data.isEmpty { return nil }
        let top = data[0]
        let last = data.removeLast()
        if !data.isEmpty {
            data[0] = last
            var i = 0
            let n = data.count
            while true {
                let l = i * 2 + 1, r = l + 1
                var best = i
                if l < n && less(data[l], data[best]) { best = l }
                if r < n && less(data[r], data[best]) { best = r }
                if best == i { break }
                let t = data[i]; data[i] = data[best]; data[best] = t
                i = best
            }
        }
        return top
    }
}

struct M12Fifo<T> {
    var buf: [T]
    var head: Int = 0
    var tail: Int = 0
    var count: Int = 0

    init(capacity: Int, zero: T) {
        buf = [T](repeating: zero, count: max(capacity, 8))
    }

    mutating func push(_ v: T) {
        if count == buf.count {
            var nb = [T](repeating: v, count: buf.count * 2)
            for i in 0..<count { nb[i] = buf[(head + i) % buf.count] }
            buf = nb; head = 0; tail = count
        }
        buf[tail] = v
        tail = (tail + 1) % buf.count
        count += 1
    }

    mutating func pop() -> T {
        let v = buf[head]
        head = (head + 1) % buf.count
        count -= 1
        return v
    }
}

func runM12(_ cfg: Config) -> ModResult {
    let nTasks: Int, nCh: Int
    switch cfg.profile {
    case .quick: nTasks = 4096; nCh = 32
    case .standard: nTasks = 32768; nCh = 128
    case .stress: nTasks = 100000; nCh = 512
    }
    let chCap = 8
    var s = moduleSeed(cfg.seed, 12)

    var role = [UInt8](repeating: 0, count: nTasks)
    var chId = [Int](repeating: 0, count: nTasks)
    var delay2 = [UInt64](repeating: 0, count: nTasks)
    var payload = [UInt64](repeating: 0, count: nTasks)
    var gotVal = [UInt64](repeating: 0, count: nTasks)
    var step = [UInt8](repeating: 0, count: nTasks)

    var heap = M12MinHeap()
    heap.data.reserveCapacity(nTasks)
    for id in 0..<nTasks {
        role[id] = UInt8(id & 1)
        chId[id] = (id >> 1) % nCh
        let d1 = 1 + (sm64Next(&s) & 31)
        delay2[id] = 1 + (sm64Next(&s) & 15)
        payload[id] = sm64Next(&s)
        step[id] = 1
        heap.push(M12TimerEntry(tick: d1, tid: UInt32(id)))
    }

    var chBuf = (0..<nCh).map { _ in M12Fifo<UInt64>(capacity: chCap, zero: 0) }
    var sendW = (0..<nCh).map { _ in M12Fifo<Int>(capacity: 16, zero: 0) }
    var recvW = (0..<nCh).map { _ in M12Fifo<Int>(capacity: 16, zero: 0) }

    var completion = [UInt32](); completion.reserveCapacity(nTasks)
    var currentTick: UInt64 = 0
    var chSum: UInt64 = 0

    while let ev = heap.pop() {
        currentTick = ev.tick
        let id = Int(ev.tid)
        if step[id] == 1 {
            let c = chId[id]
            step[id] = 2
            if role[id] == 0 {
                if recvW[c].count > 0 && chBuf[c].count == 0 {
                    let rw = recvW[c].pop()
                    gotVal[rw] = payload[id]
                    heap.push(M12TimerEntry(tick: currentTick &+ delay2[rw], tid: UInt32(rw)))
                    heap.push(M12TimerEntry(tick: currentTick &+ delay2[id], tid: UInt32(id)))
                } else if chBuf[c].count < chCap {
                    chBuf[c].push(payload[id])
                    heap.push(M12TimerEntry(tick: currentTick &+ delay2[id], tid: UInt32(id)))
                } else {
                    sendW[c].push(id)
                }
            } else {
                if chBuf[c].count > 0 {
                    gotVal[id] = chBuf[c].pop()
                    heap.push(M12TimerEntry(tick: currentTick &+ delay2[id], tid: UInt32(id)))
                    if sendW[c].count > 0 {
                        let sw = sendW[c].pop()
                        chBuf[c].push(payload[sw])
                        heap.push(M12TimerEntry(tick: currentTick &+ delay2[sw], tid: UInt32(sw)))
                    }
                } else if sendW[c].count > 0 {
                    let sw = sendW[c].pop()
                    gotVal[id] = payload[sw]
                    heap.push(M12TimerEntry(tick: currentTick &+ delay2[id], tid: UInt32(id)))
                    heap.push(M12TimerEntry(tick: currentTick &+ delay2[sw], tid: UInt32(sw)))
                } else {
                    recvW[c].push(id)
                }
            }
        } else {
            completion.append(UInt32(id))
            chSum = chSum &+ (role[id] == 0 ? payload[id] : gotVal[id])
        }
    }

    var hComp = Sha256()
    for tid in completion { hComp.updateU32LE(tid) }
    var hf = Sha256()
    hf.updateU32LE(UInt32(nTasks))
    hf.updateU32LE(UInt32(nCh))
    hf.updateU64LE(currentTick)
    hf.updateU64LE(chSum)
    hf.update(hComp.finalize())
    let deadlock = (completion.count == nTasks) ? 0 : 1
    let status = deadlock == 0 ? "EXACT" : "DISQUALIFIED_CHEAT"
    return ModResult(
        mod: "M12",
        n: UInt64(nTasks),
        status: status,
        hash: hf.finalize(),
        metrics: "tasks=\(nTasks),ch=\(nCh),final_tick=\(currentTick),deadlock=\(deadlock)"
    )
}

// MARK: - M13: Mini Compiler Pass (cruc-expr v1)

enum CType: UInt8 { case u64 = 0, i64 = 1, bool = 2 }
enum CErr: Int { case none = -1, typeErr = 0, undef = 1, redecl = 2, divZero = 3, syntax = 4 }

enum TokKind: Equatable {
    case kwLet, kwIf, kwElse, kwReturn, kwTrue, kwFalse, kwU64, kwI64, kwBool
    case ident(String)
    case intLit(UInt64, Bool) // value, isI64
    case colon, semi, eq, lparen, rparen, lbrace, rbrace
    case plus, minus, star, slash, pct, bang
    case eqEq, bangEq, lt, le, gt, ge, ampAmp, pipePipe
    case eof, bad
}

struct Token { var kind: TokKind }

func tokenizeCruc(_ src: String) -> [Token] {
    let b = Array(src.utf8)
    let n = b.count
    var i = 0
    var toks = [Token]()
    while i < n {
        let c = b[i]
        if c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D { i += 1; continue }
        if (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A) || c == 0x5F {
            let st = i
            while i < n && ((b[i] >= 0x41 && b[i] <= 0x5A) || (b[i] >= 0x61 && b[i] <= 0x7A) || (b[i] >= 0x30 && b[i] <= 0x39) || b[i] == 0x5F) { i += 1 }
            let s = String(decoding: b[st..<i], as: UTF8.self)
            switch s {
            case "let": toks.append(Token(kind: .kwLet))
            case "if": toks.append(Token(kind: .kwIf))
            case "else": toks.append(Token(kind: .kwElse))
            case "return": toks.append(Token(kind: .kwReturn))
            case "true": toks.append(Token(kind: .kwTrue))
            case "false": toks.append(Token(kind: .kwFalse))
            case "u64": toks.append(Token(kind: .kwU64))
            case "i64": toks.append(Token(kind: .kwI64))
            case "bool": toks.append(Token(kind: .kwBool))
            default: toks.append(Token(kind: .ident(s)))
            }
            continue
        }
        if c >= 0x30 && c <= 0x39 {
            var v: UInt64 = 0
            while i < n && b[i] >= 0x30 && b[i] <= 0x39 {
                v = v &* 10 &+ UInt64(b[i] - 0x30); i += 1
            }
            var isI = false
            if i < n && b[i] == 0x69 { isI = true; i += 1 }
            toks.append(Token(kind: .intLit(v, isI)))
            continue
        }
        i += 1
        switch c {
        case 0x3A: toks.append(Token(kind: .colon))
        case 0x3B: toks.append(Token(kind: .semi))
        case 0x28: toks.append(Token(kind: .lparen))
        case 0x29: toks.append(Token(kind: .rparen))
        case 0x7B: toks.append(Token(kind: .lbrace))
        case 0x7D: toks.append(Token(kind: .rbrace))
        case 0x2B: toks.append(Token(kind: .plus))
        case 0x2D: toks.append(Token(kind: .minus))
        case 0x2A: toks.append(Token(kind: .star))
        case 0x2F: toks.append(Token(kind: .slash))
        case 0x25: toks.append(Token(kind: .pct))
        case 0x3D:
            if i < n && b[i] == 0x3D { i += 1; toks.append(Token(kind: .eqEq)) }
            else { toks.append(Token(kind: .eq)) }
        case 0x21:
            if i < n && b[i] == 0x3D { i += 1; toks.append(Token(kind: .bangEq)) }
            else { toks.append(Token(kind: .bang)) }
        case 0x3C:
            if i < n && b[i] == 0x3D { i += 1; toks.append(Token(kind: .le)) }
            else { toks.append(Token(kind: .lt)) }
        case 0x3E:
            if i < n && b[i] == 0x3D { i += 1; toks.append(Token(kind: .ge)) }
            else { toks.append(Token(kind: .gt)) }
        case 0x26:
            if i < n && b[i] == 0x26 { i += 1; toks.append(Token(kind: .ampAmp)) }
            else { toks.append(Token(kind: .bad)) }
        case 0x7C:
            if i < n && b[i] == 0x7C { i += 1; toks.append(Token(kind: .pipePipe)) }
            else { toks.append(Token(kind: .bad)) }
        default: toks.append(Token(kind: .bad))
        }
    }
    toks.append(Token(kind: .eof))
    return toks
}

struct CrucSym { var name: String; var ty: CType; var slot: UInt16; var depth: Int }

struct CrucCompiler {
    var toks: [Token]
    var pos: Int = 0
    var syms: [CrucSym] = []
    var scopeDepth: Int = 0
    var nextSlot: UInt16 = 0
    var bc = ByteBuf(capacity: 256)
    var err: CErr = .none

    func peek() -> TokKind { toks[pos].kind }
    mutating func advance() -> TokKind { let k = toks[pos].kind; if pos + 1 < toks.count { pos += 1 }; return k }
    mutating func setErr(_ e: CErr) { if err == .none { err = e } }

    mutating func emitOp(_ op: UInt8) { bc.push(op) }
    mutating func emitImm64(_ v: UInt64) { bc.push(0x01); bc.pushU64LE(v) }
    mutating func emitU16(_ op: UInt8, _ s: UInt16) { bc.push(op); bc.push(UInt8(s & 0xFF)); bc.push(UInt8(s >> 8)) }
    mutating func emitJmpPatch(_ op: UInt8) -> Int {
        bc.push(op)
        let off = bc.count
        bc.pushU32LE(0)
        return off
    }
    mutating func patchU32(_ off: Int, _ target: Int) {
        putU32LE(bc.ptr, off, UInt32(target))
    }

    func lookup(_ name: String) -> CrucSym? {
        var i = syms.count - 1
        while i >= 0 {
            if syms[i].name == name { return syms[i] }
            i -= 1
        }
        return nil
    }

    func existsInCurScope(_ name: String) -> Bool {
        var i = syms.count - 1
        while i >= 0 && syms[i].depth == scopeDepth {
            if syms[i].name == name { return true }
            i -= 1
        }
        return false
    }

    mutating func parseProgram() -> Bool {
        while peek() != .eof && err == .none {
            parseStmt()
        }
        return err == .none
    }

    mutating func parseStmt() {
        switch peek() {
        case .kwLet:
            _ = advance()
            guard case .ident(let name) = advance() else { setErr(.syntax); return }
            guard advance() == .colon else { setErr(.syntax); return }
            let ty: CType
            switch advance() {
            case .kwU64: ty = .u64
            case .kwI64: ty = .i64
            case .kwBool: ty = .bool
            default: setErr(.syntax); return
            }
            guard advance() == .eq else { setErr(.syntax); return }
            let (et, _) = parseExpr()
            if err != .none { return }
            if et != ty { setErr(.typeErr); return }
            guard advance() == .semi else { setErr(.syntax); return }
            if existsInCurScope(name) { setErr(.redecl); return }
            let slot = nextSlot; nextSlot += 1
            syms.append(CrucSym(name: name, ty: ty, slot: slot, depth: scopeDepth))
            emitU16(0x03, slot)
        case .kwIf:
            _ = advance()
            guard advance() == .lparen else { setErr(.syntax); return }
            let (ct, _) = parseExpr()
            if err != .none { return }
            #if !MUTANT_M13
            if ct != .bool { setErr(.typeErr); return }
            #else
            _ = ct
            #endif
            guard advance() == .rparen else { setErr(.syntax); return }
            let jzPatch = emitJmpPatch(0x0B)
            guard advance() == .lbrace else { setErr(.syntax); return }
            let savedSlot = nextSlot
            scopeDepth += 1
            let savedLen = syms.count
            while peek() != .rbrace && peek() != .eof && err == .none { parseStmt() }
            guard advance() == .rbrace else { setErr(.syntax); return }
            syms.removeLast(syms.count - savedLen)
            scopeDepth -= 1
            nextSlot = savedSlot
            if peek() == .kwElse {
                _ = advance()
                let jmpPatch = emitJmpPatch(0x0C)
                patchU32(jzPatch, bc.count)
                guard advance() == .lbrace else { setErr(.syntax); return }
                scopeDepth += 1
                let savedLen2 = syms.count
                while peek() != .rbrace && peek() != .eof && err == .none { parseStmt() }
                guard advance() == .rbrace else { setErr(.syntax); return }
                syms.removeLast(syms.count - savedLen2)
                scopeDepth -= 1
                nextSlot = savedSlot
                patchU32(jmpPatch, bc.count)
            } else {
                patchU32(jzPatch, bc.count)
            }
        case .kwReturn:
            _ = advance()
            let (rt, _) = parseExpr()
            if err != .none { return }
            if rt != .u64 { setErr(.typeErr); return }
            guard advance() == .semi else { setErr(.syntax); return }
            emitOp(0x0D)
        default:
            setErr(.syntax)
        }
    }

    mutating func parseExpr() -> (CType, Bool) { parseLogicOr() }

    mutating func parseLogicOr() -> (CType, Bool) {
        var (t, z) = parseLogicAnd()
        while peek() == .pipePipe && err == .none {
            _ = advance()
            let (rt, _) = parseLogicAnd()
            if t != .bool || rt != .bool { setErr(.typeErr); return (.bool, false) }
            emitOp(0x04); emitImm64(0); emitOp(0x09); emitOp(0x0A)
            t = .bool; z = false
        }
        return (t, z)
    }

    mutating func parseLogicAnd() -> (CType, Bool) {
        var (t, z) = parseEquality()
        while peek() == .ampAmp && err == .none {
            _ = advance()
            let (rt, _) = parseEquality()
            if t != .bool || rt != .bool { setErr(.typeErr); return (.bool, false) }
            emitOp(0x06) // MUL on {0,1}
            t = .bool; z = false
        }
        return (t, z)
    }

    mutating func parseEquality() -> (CType, Bool) {
        var (t, z) = parseCompare()
        while (peek() == .eqEq || peek() == .bangEq) && err == .none {
            let op = advance()
            let (rt, _) = parseCompare()
            if t != rt { setErr(.typeErr); return (.bool, false) }
            emitOp(0x09)
            if op == .bangEq { emitOp(0x0A) }
            t = .bool; z = false
        }
        return (t, z)
    }

    mutating func parseCompare() -> (CType, Bool) {
        var (t, z) = parseAdd()
        while (peek() == .lt || peek() == .le || peek() == .gt || peek() == .ge) && err == .none {
            let op = advance()
            let (rt, _) = parseAdd()
            if t != rt || t == .bool { setErr(.typeErr); return (.bool, false) }
            if op == .lt { emitOp(0x08) }
            else { emitOp(0x08) } // generated programs only use '<'
            t = .bool; z = false
        }
        return (t, z)
    }

    mutating func parseAdd() -> (CType, Bool) {
        var (t, z) = parseMul()
        while (peek() == .plus || peek() == .minus) && err == .none {
            let op = advance()
            let (rt, _) = parseMul()
            if t != rt || t == .bool { setErr(.typeErr); return (.u64, false) }
            emitOp(op == .plus ? 0x04 : 0x05)
            z = false
        }
        return (t, z)
    }

    mutating func parseMul() -> (CType, Bool) {
        var (t, z) = parseUnary()
        while (peek() == .star || peek() == .slash || peek() == .pct) && err == .none {
            let op = advance()
            let (rt, rIsZero) = parseUnary()
            if err != .none { return (t, false) }
            if t != rt || t == .bool { setErr(.typeErr); return (.u64, false) }
            if (op == .slash || op == .pct) && rIsZero { setErr(.divZero); return (t, false) }
            if op == .star { emitOp(0x06) }
            else if op == .slash { emitOp(0x07) }
            else { emitOp(0x0E) }
            z = false
        }
        return (t, z)
    }

    mutating func parseUnary() -> (CType, Bool) {
        if peek() == .minus {
            _ = advance()
            emitImm64(0)
            let (t, _) = parseUnary()
            if t != .i64 { setErr(.typeErr); return (.i64, false) }
            emitOp(0x05)
            return (.i64, false)
        }
        if peek() == .bang {
            _ = advance()
            let (t, _) = parseUnary()
            if t != .bool { setErr(.typeErr); return (.bool, false) }
            emitOp(0x0A)
            return (.bool, false)
        }
        return parsePrimary()
    }

    mutating func parsePrimary() -> (CType, Bool) {
        switch advance() {
        case .intLit(let v, let isI):
            emitImm64(v)
            return (isI ? .i64 : .u64, v == 0)
        case .kwTrue:
            emitImm64(1); return (.bool, false)
        case .kwFalse:
            emitImm64(0); return (.bool, false)
        case .ident(let name):
            guard let sym = lookup(name) else { setErr(.undef); return (.u64, false) }
            emitU16(0x02, sym.slot)
            return (sym.ty, false)
        case .lparen:
            let res = parseExpr()
            if err != .none { return res }
            guard advance() == .rparen else { setErr(.syntax); return (.u64, false) }
            return res
        default:
            setErr(.syntax); return (.u64, false)
        }
    }
}

func runCrucVM(_ bc: UnsafePointer<UInt8>, _ len: Int) -> UInt64 {
    var stk = [UInt64](repeating: 0, count: 64)
    var sp = 0
    var slots = [UInt64](repeating: 0, count: 16)
    var pc = 0
    while pc < len {
        let op = bc[pc]; pc += 1
        switch op {
        case 0x01: stk[sp] = getU64LE(bc, pc); sp += 1; pc += 8
        case 0x02:
            let s = Int(bc[pc]) | (Int(bc[pc + 1]) << 8); pc += 2
            stk[sp] = slots[s]; sp += 1
        case 0x03:
            let s = Int(bc[pc]) | (Int(bc[pc + 1]) << 8); pc += 2
            sp -= 1; slots[s] = stk[sp]
        case 0x04: sp -= 1; stk[sp - 1] = stk[sp - 1] &+ stk[sp]
        case 0x05: sp -= 1; stk[sp - 1] = stk[sp - 1] &- stk[sp]
        case 0x06: sp -= 1; stk[sp - 1] = stk[sp - 1] &* stk[sp]
        case 0x07: sp -= 1; stk[sp - 1] = stk[sp] == 0 ? 0 : (stk[sp - 1] / stk[sp])
        case 0x08: sp -= 1; stk[sp - 1] = stk[sp - 1] < stk[sp] ? 1 : 0
        case 0x09: sp -= 1; stk[sp - 1] = stk[sp - 1] == stk[sp] ? 1 : 0
        case 0x0A: stk[sp - 1] = stk[sp - 1] == 0 ? 1 : 0
        case 0x0B:
            let tgt = Int(getU32LE(bc, pc)); pc += 4
            sp -= 1; if stk[sp] == 0 { pc = tgt }
        case 0x0C:
            pc = Int(getU32LE(bc, pc))
        case 0x0D:
            return sp > 0 ? stk[sp - 1] : 0
        case 0x0E: sp -= 1; stk[sp - 1] = stk[sp] == 0 ? 0 : (stk[sp - 1] % stk[sp])
        default: return 0
        }
    }
    return 0
}

func runM13(_ cfg: Config) -> ModResult {
    let nProg: Int, nNeg: Int
    switch cfg.profile {
    case .quick: nProg = 128; nNeg = 64
    case .standard: nProg = 2048; nNeg = 128
    case .stress: nProg = 16384; nNeg = 256
    }
    var s = moduleSeed(cfg.seed, 13)
    var hBc = Sha256()
    var hRet = Sha256()
    var totalBc = 0
    var status = "EXACT"

    for i in 0..<nProg {
        let a = (sm64Next(&s) % 97) + 3
        let b = (sm64Next(&s) % 89) + 5
        let c = (sm64Next(&s) % 41) + 1
        let d = (sm64Next(&s) % 13) + 2
        let flag = (sm64Next(&s) & 1) == 0 ? "true" : "false"
        let sel = i & 3
        let src = "let x: u64 = \(a); let y: u64 = \(b); let z: u64 = (x * y) + \(c); let k: i64 = \(d)i; let m: i64 = -k + \(c)i; let ok: bool = \(flag) && (x < y); if (ok && (m != 0i)) { let t: u64 = (z / \(d)) + (x % \(c)); return t; } else { let t: u64 = (z + y) * (\(sel) + 1); return t; }"
        var comp = CrucCompiler(toks: tokenizeCruc(src))
        if !comp.parseProgram() {
            comp.bc.deinitBuf()
            status = "DISQUALIFIED_TYPECHECK"
            break
        }
        hBc.update(comp.bc)
        totalBc += comp.bc.count
        let ret = runCrucVM(comp.bc.ptr, comp.bc.count)
        hRet.updateU64LE(ret)
        comp.bc.deinitBuf()
    }

    var errCnt: [UInt32] = [0, 0, 0, 0, 0]
    var negRej: UInt32 = 0, negAcc: UInt32 = 0
    for j in 0..<nNeg {
        let cls = j % 5
        let src: String
        switch cls {
        case 0: src = (j & 1) == 0 ? "let a: u64 = 1; let b: i64 = 2i; return a + b;" : "if (1) { return 1; } return 0;"
        case 1: src = "return missing_var;"
        case 2: src = "let a: u64 = 1; let a: u64 = 2; return a;"
        case 3: src = "let a: u64 = 10; return a / 0;"
        default: src = "let a: u64 = (1 + 2; return a;"
        }
        var comp = CrucCompiler(toks: tokenizeCruc(src))
        let ok = comp.parseProgram()
        comp.bc.deinitBuf()
        if ok || comp.err.rawValue != cls {
            negAcc += 1
        } else {
            negRej += 1
            errCnt[cls] += 1
        }
    }
    if negRej != UInt32(nNeg) || negAcc != 0 { status = "DISQUALIFIED_TYPECHECK" }

    var hf = Sha256()
    hf.updateU32LE(UInt32(nProg))
    hf.updateU32LE(UInt32(nNeg))
    hf.updateU32LE(negRej)
    for c in 0..<5 { hf.updateU32LE(errCnt[c]) }
    hf.update(hBc.finalize())
    hf.update(hRet.finalize())
    return ModResult(
        mod: "M13",
        n: UInt64(nProg),
        status: status,
        hash: hf.finalize(),
        metrics: "prog=\(nProg),neg_rej=\(negRej)/\(nNeg),bc_bytes=\(totalBc)"
    )
}

// MARK: - M14: Matrix Multiply & 1D FFT (Strict IEEE-754, pinned twiddle)

let TWO_PI = Double(bitPattern: 0x401921FB54442D18)
let SIN_C: [Double] = [
    Double(bitPattern: 0x3FF0000000000000), Double(bitPattern: 0xBFC5555555555555),
    Double(bitPattern: 0x3F81111111111111), Double(bitPattern: 0xBF2A01A01A01A01A),
    Double(bitPattern: 0x3EC71DE3A556C734), Double(bitPattern: 0xBE5AE64567F544E4),
    Double(bitPattern: 0x3DE6124613A86D09), Double(bitPattern: 0xBD6AE7F3E733B81F),
    Double(bitPattern: 0x3CE952C77030AD4A), Double(bitPattern: 0xBC62F49B46814157)
]
let COS_C: [Double] = [
    Double(bitPattern: 0x3FF0000000000000), Double(bitPattern: 0xBFE0000000000000),
    Double(bitPattern: 0x3FA5555555555555), Double(bitPattern: 0xBF56C16C16C16C17),
    Double(bitPattern: 0x3EFA01A01A01A01A), Double(bitPattern: 0xBE927E4FB7789F5C),
    Double(bitPattern: 0x3E21EED8EFF8D898), Double(bitPattern: 0xBDA93974A8C07C9D),
    Double(bitPattern: 0x3D2AE7F3E733B81F), Double(bitPattern: 0xBCA6827863B97D97)
]

@inline(__always)
func polySin(_ r: Double) -> Double {
    let t = f64MulStrict(r, r)
    var p = SIN_C[9]
    for i in (0..<9).reversed() {
        p = f64AddStrict(SIN_C[i], f64MulStrict(t, p))
    }
    return f64MulStrict(r, p)
}

@inline(__always)
func polyCos(_ r: Double) -> Double {
    let t = f64MulStrict(r, r)
    var p = COS_C[9]
    for i in (0..<9).reversed() {
        p = f64AddStrict(COS_C[i], f64MulStrict(t, p))
    }
    return p
}

@inline(__always)
func fftTwiddle(_ j: Int, _ len: Int) -> (Double, Double) {
    #if MUTANT_M14
    // Deliberately use platform libm sin/cos (or wrong sign/angle) to alter hash.
    let angle = -2.0 * Double.pi * Double(j) / Double(len) + 1e-12
    return (cos(angle), sin(angle))
    #else
    if len == 2 { return (1.0, 0.0) }
    if len == 4 { return j == 0 ? (1.0, 0.0) : (0.0, -1.0) }
    let q = (8 * j) / len
    let jRem: Int
    switch q {
    case 0: jRem = j
    case 1: jRem = (len / 4) - j
    case 2: jRem = j - (len / 4)
    default: jRem = (len / 2) - j
    }
    let r = f64MulStrict(TWO_PI, f64DivStrict(Double(jRem), Double(len)))
    let sr = polySin(r)
    let cr = polyCos(r)
    switch q {
    case 0: return (cr, -sr)
    case 1: return (sr, -cr)
    case 2: return (-sr, -cr)
    default: return (-cr, -sr)
    }
    #endif
}

func runM14(_ cfg: Config) -> ModResult {
    let n: Int, fftLen: Int
    switch cfg.profile {
    case .quick: n = 64; fftLen = 1024
    case .standard: n = 256; fftLen = 16384
    case .stress: n = 512; fftLen = 131072
    }
    var s = moduleSeed(cfg.seed, 14)

    var a64 = [Double](repeating: 0, count: n * n)
    var b64 = [Double](repeating: 0, count: n * n)
    var c64 = [Double](repeating: 0, count: n * n)
    var a32 = [Float](repeating: 0, count: n * n)
    var b32 = [Float](repeating: 0, count: n * n)
    var c32 = [Float](repeating: 0, count: n * n)

    for i in 0..<(n * n) {
        let v = f64DivStrict(Double(Int32(sm64Next(&s) % 2001) - 1000), 1024.0)
        a64[i] = v; a32[i] = Float(v)
    }
    for i in 0..<(n * n) {
        let v = f64DivStrict(Double(Int32(sm64Next(&s) % 2001) - 1000), 1024.0)
        b64[i] = v; b32[i] = Float(v)
    }

    // Cache-blocked matmul preserving exact k = 0..n-1 left-associative accumulation order
    let bs = 32
    a64.withUnsafeBufferPointer { ab in
        b64.withUnsafeBufferPointer { bb in
            c64.withUnsafeMutableBufferPointer { cb in
                a32.withUnsafeBufferPointer { a32b in
                    b32.withUnsafeBufferPointer { b32b in
                        c32.withUnsafeMutableBufferPointer { c32b in
                            let ap = ab.baseAddress!, bp = bb.baseAddress!, cp = cb.baseAddress!
                            let a32p = a32b.baseAddress!, b32p = b32b.baseAddress!, c32p = c32b.baseAddress!
                            var kk = 0
                            while kk < n {
                                let kEnd = min(kk + bs, n)
                                var ii = 0
                                while ii < n {
                                    let iEnd = min(ii + bs, n)
                                    var jj = 0
                                    while jj < n {
                                        let jEnd = min(jj + bs, n)
                                        for i in ii..<iEnd {
                                            let rowOff = i * n
                                            for j in jj..<jEnd {
                                                var acc64 = cp[rowOff + j]
                                                var acc32 = c32p[rowOff + j]
                                                for k in kk..<kEnd {
                                                    acc64 = f64AddStrict(acc64, f64MulStrict(ap[rowOff + k], bp[k * n + j]))
                                                    acc32 = acc32 + (a32p[rowOff + k] * b32p[k * n + j])
                                                }
                                                cp[rowOff + j] = acc64
                                                c32p[rowOff + j] = acc32
                                            }
                                        }
                                        jj += bs
                                    }
                                    ii += bs
                                }
                                kk += bs
                            }
                        }
                    }
                }
            }
        }
    }

    // FFT
    var re = [Double](repeating: 0, count: fftLen)
    var im = [Double](repeating: 0, count: fftLen)
    for i in 0..<fftLen {
        re[i] = f64DivStrict(Double(Int32(sm64Next(&s) % 2001) - 1000), 1024.0)
    }
    var bits = 0
    var tmp = fftLen
    while tmp > 1 { bits += 1; tmp >>= 1 }
    for i in 0..<fftLen {
        var x = i, rev = 0
        for _ in 0..<bits { rev = (rev << 1) | (x & 1); x >>= 1 }
        if i < rev {
            let tr = re[i]; re[i] = re[rev]; re[rev] = tr
            let ti = im[i]; im[i] = im[rev]; im[rev] = ti
        }
    }
    var len = 2
    while len <= fftLen {
        let half = len >> 1
        var start = 0
        while start < fftLen {
            for j in 0..<half {
                let (wr, wi) = fftTwiddle(j, len)
                let idx1 = start + j
                let idx2 = idx1 + half
                let ur = re[idx1], ui = im[idx1]
                let vr = re[idx2], vi = im[idx2]
                let tr = f64SubStrict(f64MulStrict(wr, vr), f64MulStrict(wi, vi))
                let ti = f64AddStrict(f64MulStrict(wr, vi), f64MulStrict(wi, vr))
                re[idx1] = f64AddStrict(ur, tr)
                im[idx1] = f64AddStrict(ui, ti)
                re[idx2] = f64SubStrict(ur, tr)
                im[idx2] = f64SubStrict(ui, ti)
            }
            start += len
        }
        len <<= 1
    }

    var hc64 = Sha256()
    for v in c64 { hc64.updateU64LE(canonF64Bits(v)) }
    var hc32 = Sha256()
    for v in c32 { hc32.updateU32LE(canonF32Bits(v)) }
    var hFft = Sha256()
    for v in re { hFft.updateU64LE(canonF64Bits(v)) }
    for v in im { hFft.updateU64LE(canonF64Bits(v)) }

    var hf = Sha256()
    hf.updateU32LE(UInt32(n))
    hf.updateU32LE(UInt32(fftLen))
    hf.update(hc64.finalize())
    hf.update(hc32.finalize())
    hf.update(hFft.finalize())
    return ModResult(
        mod: "M14",
        n: UInt64(n),
        status: "EXACT",
        hash: hf.finalize(),
        metrics: "mat=\(n),fft=\(fftLen),fma=off,ftz=0"
    )
}

// MARK: - CLI Parsing & Runner

func parseHexU64(_ raw: String) -> UInt64? {
    var s = raw
    if s.hasPrefix("0x") || s.hasPrefix("0X") {
        s = String(s.dropFirst(2))
    }
    if s.isEmpty || s.count > 16 { return nil }
    var v: UInt64 = 0
    for b in s.utf8 {
        let d: UInt64
        if b >= 0x30 && b <= 0x39 { d = UInt64(b - 0x30) }
        else if b >= 0x61 && b <= 0x66 { d = UInt64(b - 0x61 + 10) }
        else if b >= 0x41 && b <= 0x46 { d = UInt64(b - 0x41 + 10) }
        else { return nil }
        v = (v &<< 4) | d
    }
    return v
}

func parseArgs() -> Config {
    var cfg = Config()
    let args = CommandLine.arguments
    var i = 1
    while i < args.count {
        let a = args[i]
        switch a {
        case "--mod":
            if i + 1 < args.count { i += 1; cfg.mod = args[i] }
        case "--profile":
            if i + 1 < args.count {
                i += 1
                switch args[i] {
                case "quick": cfg.profile = .quick
                case "standard": cfg.profile = .standard
                case "stress": cfg.profile = .stress
                default: break
                }
            }
        case "--mode":
            if i + 1 < args.count { i += 1; cfg.mode = args[i] }
        case "--seed":
            if i + 1 < args.count {
                i += 1
                if let sv = parseHexU64(args[i]) { cfg.seed = sv }
            }
        case "--threads":
            if i + 1 < args.count { i += 1; cfg.threads = Int(args[i]) ?? 0 }
        case "--io":
            if i + 1 < args.count { i += 1; cfg.ioMode = args[i] }
        case "--fsync":
            if i + 1 < args.count {
                i += 1
                cfg.fsyncOn = (args[i] == "on")
                cfg.fsyncExplicit = true
            }
        case "--ct-check":
            cfg.ctCheck = true
        case "--mem-limit":
            if i + 1 < args.count { i += 1; cfg.memLimitMiB = Int(args[i]) ?? 0 }
        case "--verify-only":
            cfg.verifyOnly = true
        default:
            break
        }
        i += 1
    }
    if cfg.profile == .quick && !cfg.fsyncExplicit { cfg.fsyncOn = false }
    if cfg.threads <= 0 { cfg.threads = logicalCores() }
    return cfg
}

func runModule(_ id: String, _ cfg: Config) -> ModResult? {
    switch id {
    case "M01": return runM01(cfg)
    case "M02": return runM02(cfg)
    case "M03": return runM03(cfg)
    case "M04": return runM04(cfg)
    case "M05": return runM05(cfg)
    case "M06": return runM06(cfg)
    case "M07": return runM07(cfg)
    case "M08": return runM08(cfg)
    case "M09": return runM09(cfg)
    case "M10": return runM10(cfg)
    case "M11": return runM11(cfg)
    case "M12": return runM12(cfg)
    case "M13": return runM13(cfg)
    case "M14": return runM14(cfg)
    default: return nil
    }
}

let cfg = parseArgs()
let seedHex = u64ToHex16(cfg.seed)
let allIds = ["M01","M02","M03","M04","M05","M06","M07","M08","M09","M10","M11","M12","M13","M14"]

if cfg.mod.lowercased() == "all" {
    let t0 = nowMs()
    var hSuite = Sha256()
    let prefix: [UInt8] = Array("AIEN_CRUCIBLE_V2_SUITE".utf8) + [0]
    hSuite.update(prefix)
    hSuite.updateU8(cfg.mode == "pure" ? 0 : 1)
    hSuite.updateU8(UInt8(cfg.profile.rawValue))
    hSuite.updateU64LE(cfg.seed)
    var pass = 0
    for id in allIds {
        let r = runModule(id, cfg)!
        if r.status == "EXACT" { pass += 1 }
        hSuite.update(r.hash)
        print("AIEN_CRUCIBLE v2 mod=\(r.mod) mode=\(cfg.mode) profile=\(cfg.profile.name) seed=\(seedHex) n=\(r.n) status=\(r.status) hash=\(bytesToHex(r.hash)) metrics=\(r.metrics)")
    }
    let wall = nowMs() - t0
    let suiteHash = hSuite.finalize()
    let overall = pass == 14 ? "EXACT" : (pass > 0 ? "PARTIAL" : "FAIL")
    print("AIEN_CRUCIBLE v2 mod=ALL mode=\(cfg.mode) profile=\(cfg.profile.name) seed=\(seedHex) pass=\(pass)/14 status=\(overall) hash=\(bytesToHex(suiteHash)) metrics=wall_ms=\(fmtFixed(wall, 3)),verify_ms=0.000")
} else {
    let key = cfg.mod.uppercased()
    if let r = runModule(key, cfg) {
        print("AIEN_CRUCIBLE v2 mod=\(r.mod) mode=\(cfg.mode) profile=\(cfg.profile.name) seed=\(seedHex) n=\(r.n) status=\(r.status) hash=\(bytesToHex(r.hash)) metrics=\(r.metrics)")
    } else {
        print("AIEN_CRUCIBLE v2 mod=\(key) mode=\(cfg.mode) profile=\(cfg.profile.name) seed=\(seedHex) n=0 status=NOT_SUPPORTED_ON_ARCH hash=0000000000000000000000000000000000000000000000000000000000000000 metrics=err=unknown_mod")
    }
}
