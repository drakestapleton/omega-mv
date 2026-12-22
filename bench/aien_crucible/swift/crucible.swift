// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// AIEN Crucible v1.0 - Swift 6 competitor (zero external packages, checked arithmetic default).
// Compile: swiftc -O -o crucible_swift crucible.swift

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

let E2M1: [UInt64] = [
    0, 2, 4, 6, 8, 12, 16, 24,
    0, UInt64(bitPattern: -2), UInt64(bitPattern: -4), UInt64(bitPattern: -6),
    UInt64(bitPattern: -8), UInt64(bitPattern: -12), UInt64(bitPattern: -16), UInt64(bitPattern: -24)
]

@inline(__always) func rotr32(_ x: UInt32, _ n: UInt32) -> UInt32 { (x &>> n) | (x &<< (32 &- n)) }
@inline(__always) func rotl64(_ x: UInt64, _ n: UInt64) -> UInt64 { (x &<< n) | (x &>> (64 &- n)) }
@inline(__always) func rotr64(_ x: UInt64, _ n: UInt64) -> UInt64 { (x &>> n) | (x &<< (64 &- n)) }

func sha256Compress(_ h: inout [UInt32], _ data: UnsafePointer<UInt8>) {
    var w = [UInt32](repeating: 0, count: 64)
    for i in 0..<16 {
        let o = i * 4
        w[i] = (UInt32(data[o]) << 24) | (UInt32(data[o+1]) << 16) | (UInt32(data[o+2]) << 8) | UInt32(data[o+3])
    }
    for i in 16..<64 {
        let s0 = rotr32(w[i-15], 7) ^ rotr32(w[i-15], 18) ^ (w[i-15] >> 3)
        let s1 = rotr32(w[i-2], 17) ^ rotr32(w[i-2], 19) ^ (w[i-2] >> 10)
        w[i] = w[i-16] &+ s0 &+ w[i-7] &+ s1
    }
    var a=h[0], b=h[1], c=h[2], d=h[3], e=h[4], f=h[5], g=h[6], hv=h[7]
    for i in 0..<64 {
        let s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25)
        let ch = (e & f) ^ ((~e) & g)
        let t1 = hv &+ s1 &+ ch &+ SH_K[i] &+ w[i]
        let s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22)
        let maj = (a & b) ^ (a & c) ^ (b & c)
        let t2 = s0 &+ maj
        hv=g; g=f; f=e; e=d &+ t1; d=c; c=b; b=a; a=t1 &+ t2
    }
    h[0] = h[0] &+ a; h[1] = h[1] &+ b; h[2] = h[2] &+ c; h[3] = h[3] &+ d
    h[4] = h[4] &+ e; h[5] = h[5] &+ f; h[6] = h[6] &+ g; h[7] = h[7] &+ hv
}

func sha256Bytes(_ data: [UInt8], _ out: inout [UInt8], _ outOff: Int) {
    var h: [UInt32] = [0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19]
    let n = data.count
    let full = n / 64
    data.withUnsafeBufferPointer { buf in
        let base = buf.baseAddress!
        for i in 0..<full { sha256Compress(&h, base.advanced(by: i * 64)) }
    }
    var pad = [UInt8](repeating: 0, count: 128)
    let rem = n & 63
    for i in 0..<rem { pad[i] = data[full * 64 + i] }
    pad[rem] = 0x80
    let blks = rem >= 56 ? 2 : 1
    let bits = UInt64(n) * 8
    let lp = blks * 64 - 8
    for i in 0..<8 { pad[lp + i] = UInt8((bits >> UInt64((7 - i) * 8)) & 255) }
    pad.withUnsafeBufferPointer { buf in
        let base = buf.baseAddress!
        for i in 0..<blks { sha256Compress(&h, base.advanced(by: i * 64)) }
    }
    for i in 0..<8 {
        out[outOff + i*4]   = UInt8((h[i] >> 24) & 255)
        out[outOff + i*4+1] = UInt8((h[i] >> 16) & 255)
        out[outOff + i*4+2] = UInt8((h[i] >> 8) & 255)
        out[outOff + i*4+3] = UInt8(h[i] & 255)
    }
}

@inline(__always) func sm64Mix(_ z0: UInt64) -> UInt64 {
    var z = (z0 ^ (z0 >> 30)) &* 0xbf58476d1ce4e5b9
    z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
    return z ^ (z >> 31)
}

@inline(__always) func getBits(_ pay: [UInt8], _ bp: Int, _ nb: UInt64) -> UInt64 {
    let bi = bp >> 3
    let sh = UInt64(bp & 7)
    let v = UInt64(pay[bi]) | (UInt64(pay[bi+1]) << 8) | (UInt64(pay[bi+2]) << 16)
    return (v >> sh) & ((1 << nb) - 1)
}

@inline(__always) func putU64LE(_ dst: inout [UInt8], _ off: Int, _ v: UInt64) {
    for i in 0..<8 { dst[off + i] = UInt8((v >> UInt64(i * 8)) & 255) }
}

func runVM16(_ kh: UInt64, _ kl: UInt64) -> UInt64 {
    var op = [UInt8](repeating: 0, count: 16)
    var im = [UInt64](repeating: 0, count: 16)
    let x = kh ^ kl
    for i in 0..<8 {
        op[i]     = UInt8((kh >> UInt64(i * 8)) & 15)
        op[i + 8] = UInt8((kl >> UInt64(i * 8)) & 15)
        im[i]     = (x >> UInt64(i * 4)) & 255
        im[i + 8] = im[i]
    }
    op[15] = 15
    var r0 = kh, r1 = kl
    var r2 = r0 ^ (2 &* 0x9e3779b97f4a7c15)
    var r3 = r1 ^ (3 &* 0x9e3779b97f4a7c15)
    var r4 = r2 ^ (4 &* 0x9e3779b97f4a7c15)
    var r5 = r3 ^ (5 &* 0x9e3779b97f4a7c15)
    var r6 = r4 ^ (6 &* 0x9e3779b97f4a7c15)
    var r7 = r5 ^ (7 &* 0x9e3779b97f4a7c15)
    var ip = 0
    for _ in 0..<64 {
        let o = op[ip & 15]
        let imm = im[ip & 15]
        switch o {
        case 0: r0 = r0 &+ r1 &+ imm; ip += 1
        case 1: r1 = (r1 &- r2) ^ imm; ip += 1
        case 2: r2 = rotl64(r2 ^ r3, (imm & 31) + 1); ip += 1
        case 3: r3 = rotr64(r3 &+ r4, (imm & 31) + 1); ip += 1
        case 4: r4 = r4 &* (r5 | 1); ip += 1
        case 5: r5 = (r5 ^ (r6 >> (imm & 7))) &+ imm; ip += 1
        case 6: r6 = r6 &+ (r7 & 65535) &+ imm; ip += 1
        case 7: r7 = (r7 ^ r0) &+ UInt64((r1 | 1).leadingZeroBitCount); ip += 1
        case 8: r0 = (r0 ^ r4) &+ UInt64((r2 | 1).trailingZeroBitCount); ip += 1
        case 9: r1 = r1 &+ (r3 ^ r6); ip += 1
        case 10: let t = r0; r0 = r2; r2 = r4; r4 = r6; r6 = t ^ imm; ip += 1
        case 11: let t = r1; r1 = r3; r3 = r5; r5 = r7; r7 = t &+ imm; ip += 1
        case 12: r2 = r0 < r1 ? (r2 &+ imm) : (r2 ^ imm); ip += 1
        case 13: r3 = (r3 ^ (r3 >> 17)) &* 0xbf58476d1ce4e5b9; ip += 1
        case 14: ip = (r0 & 3) != 0 ? ((ip + 1 + Int(imm & 3)) & 15) : ((ip + 1) & 15)
        default: return r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7
        }
    }
    return r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7
}

let args = CommandLine.arguments
let nFrames: UInt64 = args.count > 1 ? (UInt64(args[1]) ?? 262144) : 262144

var peq = [UInt64](repeating: 0, count: 256)
var seed: UInt64 = 0x4149454e43525543
for i in 0..<256 { seed = seed &+ 0x9e3779b97f4a7c15; peq[i] = sm64Mix(seed) }

var keys: [(UInt64, UInt64)] = []
keys.reserveCapacity(Int(nFrames))
var pay = [UInt8](repeating: 0, count: 256)
var dec = [UInt8](repeating: 0, count: 16)
var fOvf: UInt64 = 0, fOob: UInt64 = 0, fTag: UInt64 = 0

for f in 0..<nFrames {
    seed = seed &+ 0x9e3779b97f4a7c15
    let w0 = sm64Mix(seed)
    for wi in 0..<31 {
        seed = seed &+ 0x9e3779b97f4a7c15
        putU64LE(&pay, wi * 8, sm64Mix(seed))
    }
    var hdrOff = w0 & 15
    var hdrLen = 64 + ((w0 >> 4) & 127)
    var hdrTag = (w0 >> 12) & 3
    if f % 17 == 3 { hdrOff = 0xfffffffffffffff8; hdrLen = 24; hdrTag = 1 }
    else if f % 19 == 5 { hdrOff = 200; hdrLen = 80; hdrTag = 2 }
    else if f % 23 == 7 { hdrTag = 4 + (f & 3) }

    let (hdrEnd, ovf) = hdrOff.addingReportingOverflow(hdrLen)
    if ovf { fOvf += 1; continue }
    if hdrEnd > 248 { fOob += 1; continue }
    if hdrTag >= 4 { fTag += 1; continue }

    let hoff = Int(hdrOff), rend = Int(hdrEnd)
    var bp = hoff * 8 + Int(f & 7)
    var rans: UInt64 = 65536 | UInt64(pay[hoff]) | (UInt64(pay[hoff + 1]) << 8)
    var rpos = hoff + 2
    var s1 = hdrTag
    for i in 0..<16 {
        let flg = getBits(pay, bp, 1); bp += 1
        let nib = getBits(pay, bp, 4); bp += 4
        let q = UInt64((nib | 16).trailingZeroBitCount)
        let r4 = getBits(pay, bp, 4); bp += 4
        let rice = (q << 4) | r4
        let rlow = rans & 4095
        let sym = rlow >> 8
        rans = 256 * (rans >> 12) + (rlow - (sym << 8))
        while rans < 65536 {
            if rpos >= rend { rpos = hoff }
            rans = (rans << 8) | UInt64(pay[rpos])
            rpos += 1
        }
        let db = (rice ^ (sym << 4) ^ (flg * 90)) & 255
        dec[i] = UInt8(db)
        s1 = (s1 &* 1315423911) ^ db ^ (rans & 255)
    }

    var pv: UInt64 = ~0, mv: UInt64 = 0, sc: UInt64 = 64, cls: UInt64 = 0
    for p in hoff..<rend {
        let b = UInt64(pay[p])
        let eqv = peq[Int(b)]
        let xv = eqv | mv
        let xh = (((eqv & pv) &+ pv) ^ pv) | eqv
        let ph = mv | ~(xh | pv)
        let mh = pv & xh
        if (ph >> 63) & 1 != 0 { sc = sc &+ 1 }
        else if (mh >> 63) & 1 != 0 { sc = sc &- 1 }
        let ph2 = (ph << 1) | 1
        let mh2 = mh << 1
        pv = mh2 | ~(xv | ph2)
        mv = ph2 & xv
        cls = (cls << 5) ^ cls ^ b ^ (b >> 4)
    }
    let s3 = pv ^ mv ^ (sc &* 0x9e3779b97f4a7c15) ^ cls

    let shift = UInt64(pay[hoff] & 7)
    var dot: UInt64 = 0
    let base = hoff + 2
    for i in 0..<16 {
        let pb = Int(pay[base + i])
        let j0 = i * 2, j1 = j0 + 1
        let a0 = (UInt64(dec[j0 & 15]) ^ ((UInt64(j0) * 17) & 255)) &- 128
        let a1 = (UInt64(dec[j1 & 15]) ^ ((UInt64(j1) * 17) & 255)) &- 128
        dot = dot &+ ((E2M1[pb & 15] << shift) &* a0) &+ ((E2M1[pb >> 4] << shift) &* a1)
    }
    var qv = (dot ^ s1) & 65535
    var pv4 = (s3 ^ hdrLen) & 65535
    for _ in 0..<4 {
        pv4 = pv4 &- (qv >> 2)
        qv = qv &+ (pv4 >> 1) &+ (dot & 63)
    }
    let s4 = dot ^ (qv &* 0xbf58476d1ce4e5b9) ^ (pv4 &* 0x94d049bb133111eb)
    keys.append((s1 ^ s3, s4 ^ ((f << 32) | hdrLen)))
}

let mValid = UInt64(keys.count)
var fCyc: UInt64 = 0, s5Gh: UInt64 = 0
if mValid > 0 {
    var gNext = [Int](repeating: 0, count: keys.count)
    var gState = [UInt8](repeating: 0, count: keys.count)
    var gStk: [Int] = []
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
                    clen += 1
                    s5Gh = s5Gh &+ (UInt64(cnode) &* 0x9e3779b97f4a7c15)
                    cnode = gNext[cnode]
                    if cnode == cur { break }
                }
                fCyc += clen
            }
            for node in gStk { gState[node] = 2 }
        }
    }
    keys.sort { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1 < $1.1 }
}

var s6Xor: UInt64 = 0
for k in 0..<keys.count {
    let vo = runVM16(keys[k].0, keys[k].1)
    keys[k].1 ^= vo
    s6Xor ^= vo
}

let nBlks = Int((mValid + 63) / 64)
var shLeaf = [UInt8](repeating: 0, count: 64 + nBlks * 32)
putU64LE(&shLeaf, 0,  nFrames)
putU64LE(&shLeaf, 8,  mValid)
putU64LE(&shLeaf, 16, fOvf)
putU64LE(&shLeaf, 24, fOob)
putU64LE(&shLeaf, 32, fTag)
putU64LE(&shLeaf, 40, fCyc)
putU64LE(&shLeaf, 48, s5Gh)
putU64LE(&shLeaf, 56, s6Xor)

var blk = [UInt8](repeating: 0, count: 1024)
for b in 0..<nBlks {
    let base = b * 64
    for j in 0..<64 {
        let idx = base + j
        if idx < keys.count {
            putU64LE(&blk, j * 16, keys[idx].0)
            putU64LE(&blk, j * 16 + 8, keys[idx].1)
        } else {
            for z in 0..<16 { blk[j * 16 + z] = 0 }
        }
    }
    sha256Bytes(blk, &shLeaf, 64 + b * 32)
}
var root = [UInt8](repeating: 0, count: 32)
sha256Bytes(shLeaf, &root, 0)

let hexChars = Array("0123456789abcdef")
var hex = ""
hex.reserveCapacity(64)
for b in root {
    hex.append(hexChars[Int(b >> 4)])
    hex.append(hexChars[Int(b & 15)])
}
print("AIEN_CRUCIBLE v1 n=\(nFrames) valid=\(mValid) ovf=\(fOvf) oob=\(fOob) tag=\(fTag) cyc=\(fCyc) root=\(hex)")
