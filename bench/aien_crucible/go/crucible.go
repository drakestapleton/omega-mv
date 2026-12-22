// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// AIEN Crucible v1.0 - Go competitor (zero external packages, pure-source SHA-256 & sort).
// Compile: go build -o crucible_go crucible.go
package main

import (
	"fmt"
	"math/bits"
	"os"
	"sort"
	"strconv"
)

var shK = [64]uint32{
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

var e2m1 = [16]uint64{
	0, 2, 4, 6, 8, 12, 16, 24,
	0, ^uint64(1), ^uint64(3), ^uint64(5), ^uint64(7), ^uint64(11), ^uint64(15), ^uint64(23),
}

type key128 struct{ hi, lo uint64 }

func sha256Compress(h *[8]uint32, blk []byte) {
	var w [64]uint32
	for i := 0; i < 16; i++ {
		o := i * 4
		w[i] = uint32(blk[o])<<24 | uint32(blk[o+1])<<16 | uint32(blk[o+2])<<8 | uint32(blk[o+3])
	}
	for i := 16; i < 64; i++ {
		s0 := bits.RotateLeft32(w[i-15], -7) ^ bits.RotateLeft32(w[i-15], -18) ^ (w[i-15] >> 3)
		s1 := bits.RotateLeft32(w[i-2], -17) ^ bits.RotateLeft32(w[i-2], -19) ^ (w[i-2] >> 10)
		w[i] = w[i-16] + s0 + w[i-7] + s1
	}
	a, b, c, d, e, f, g, hv := h[0], h[1], h[2], h[3], h[4], h[5], h[6], h[7]
	for i := 0; i < 64; i++ {
		s1 := bits.RotateLeft32(e, -6) ^ bits.RotateLeft32(e, -11) ^ bits.RotateLeft32(e, -25)
		ch := (e & f) ^ ((^e) & g)
		t1 := hv + s1 + ch + shK[i] + w[i]
		s0 := bits.RotateLeft32(a, -2) ^ bits.RotateLeft32(a, -13) ^ bits.RotateLeft32(a, -22)
		maj := (a & b) ^ (a & c) ^ (b & c)
		t2 := s0 + maj
		hv, g, f, e = g, f, e, d+t1
		d, c, b, a = c, b, a, t1+t2
	}
	h[0] += a; h[1] += b; h[2] += c; h[3] += d
	h[4] += e; h[5] += f; h[6] += g; h[7] += hv
}

func sha256Bytes(data []byte, out []byte) {
	h := [8]uint32{
		0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
		0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
	}
	n := len(data)
	full := n / 64
	for i := 0; i < full; i++ {
		sha256Compress(&h, data[i*64:i*64+64])
	}
	var pad [128]byte
	rem := n & 63
	copy(pad[:rem], data[full*64:])
	pad[rem] = 0x80
	blks := 1
	if rem >= 56 {
		blks = 2
	}
	bitsLen := uint64(n) * 8
	lp := blks*64 - 8
	for i := 0; i < 8; i++ {
		pad[lp+i] = byte((bitsLen >> uint((7-i)*8)) & 255)
	}
	for i := 0; i < blks; i++ {
		sha256Compress(&h, pad[i*64:i*64+64])
	}
	for i := 0; i < 8; i++ {
		out[i*4] = byte(h[i] >> 24)
		out[i*4+1] = byte(h[i] >> 16)
		out[i*4+2] = byte(h[i] >> 8)
		out[i*4+3] = byte(h[i])
	}
}

func sm64Mix(z uint64) uint64 {
	z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9
	z = (z ^ (z >> 27)) * 0x94d049bb133111eb
	return z ^ (z >> 31)
}

func getBits(pay *[256]byte, bp uint64, nb uint) uint64 {
	bi := bp >> 3
	sh := uint(bp & 7)
	v := uint64(pay[bi]) | uint64(pay[bi+1])<<8 | uint64(pay[bi+2])<<16
	return (v >> sh) & ((uint64(1) << nb) - 1)
}

func putU64LE(dst []byte, v uint64) {
	for i := 0; i < 8; i++ {
		dst[i] = byte(v >> uint(i*8))
	}
}

func runVM16(kh, kl uint64) uint64 {
	var op [16]byte
	var im [16]uint64
	x := kh ^ kl
	for i := 0; i < 8; i++ {
		op[i] = byte((kh >> uint(i*8)) & 15)
		op[i+8] = byte((kl >> uint(i*8)) & 15)
		im[i] = (x >> uint(i*4)) & 255
		im[i+8] = im[i]
	}
	op[15] = 15
	r0, r1 := kh, kl
	cGamma := uint64(0x9e3779b97f4a7c15)
	r2 := r0 ^ (2 * cGamma)
	r3 := r1 ^ (3 * cGamma)
	r4 := r2 ^ (4 * cGamma)
	r5 := r3 ^ (5 * cGamma)
	r6 := r4 ^ (6 * cGamma)
	r7 := r5 ^ (7 * cGamma)
	ip := uint64(0)
	for steps := 0; steps < 64; steps++ {
		o := op[ip&15]
		imm := im[ip&15]
		switch o {
		case 0: r0 = r0 + r1 + imm; ip++
		case 1: r1 = (r1 - r2) ^ imm; ip++
		case 2: r2 = bits.RotateLeft64(r2^r3, int((imm&31)+1)); ip++
		case 3: r3 = bits.RotateLeft64(r3+r4, -int((imm&31)+1)); ip++
		case 4: r4 = r4 * (r5 | 1); ip++
		case 5: r5 = (r5 ^ (r6 >> uint(imm&7))) + imm; ip++
		case 6: r6 = r6 + (r7 & 65535) + imm; ip++
		case 7: r7 = (r7 ^ r0) + uint64(bits.LeadingZeros64(r1|1)); ip++
		case 8: r0 = (r0 ^ r4) + uint64(bits.TrailingZeros64(r2|1)); ip++
		case 9: r1 = r1 + (r3 ^ r6); ip++
		case 10: t := r0; r0, r2, r4, r6 = r2, r4, r6, t^imm; ip++
		case 11: t := r1; r1, r3, r5, r7 = r3, r5, r7, t+imm; ip++
		case 12:
			if r0 < r1 { r2 += imm } else { r2 ^= imm }
			ip++
		case 13: r3 = (r3 ^ (r3 >> 17)) * 0xbf58476d1ce4e5b9; ip++
		case 14:
			if (r0 & 3) != 0 { ip = (ip + 1 + (imm & 3)) & 15 } else { ip = (ip + 1) & 15 }
		default:
			return r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7
		}
	}
	return r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7
}

func main() {
	nFrames := uint64(262144)
	if len(os.Args) > 1 {
		if v, err := strconv.ParseUint(os.Args[1], 10, 64); err == nil && v > 0 {
			nFrames = v
		}
	}
	var peq [256]uint64
	seed := uint64(0x4149454e43525543)
	for i := 0; i < 256; i++ {
		seed += 0x9e3779b97f4a7c15
		peq[i] = sm64Mix(seed)
	}

	keys := make([]key128, 0, nFrames)
	var pay [256]byte
	var dec [16]byte
	var fOvf, fOob, fTag uint64

	for f := uint64(0); f < nFrames; f++ {
		seed += 0x9e3779b97f4a7c15
		w0 := sm64Mix(seed)
		for wi := 0; wi < 31; wi++ {
			seed += 0x9e3779b97f4a7c15
			putU64LE(pay[wi*8:], sm64Mix(seed))
		}
		hdrOff := w0 & 15
		hdrLen := 64 + ((w0 >> 4) & 127)
		hdrTag := (w0 >> 12) & 3
		if f%17 == 3 {
			hdrOff, hdrLen, hdrTag = 0xfffffffffffffff8, 24, 1
		} else if f%19 == 5 {
			hdrOff, hdrLen, hdrTag = 200, 80, 2
		} else if f%23 == 7 {
			hdrTag = 4 + (f & 3)
		}

		hdrEnd, carry := bits.Add64(hdrOff, hdrLen, 0)
		if carry != 0 { fOvf++; continue }
		if hdrEnd > 248 { fOob++; continue }
		if hdrTag >= 4 { fTag++; continue }

		bp := hdrOff*8 + (f & 7)
		rans := uint64(65536) | uint64(pay[hdrOff]) | uint64(pay[hdrOff+1])<<8
		rpos := hdrOff + 2
		rend := hdrEnd
		s1 := hdrTag
		for i := 0; i < 16; i++ {
			flg := getBits(&pay, bp, 1); bp += 1
			nib := getBits(&pay, bp, 4); bp += 4
			q := uint64(bits.TrailingZeros64(nib | 16))
			r4 := getBits(&pay, bp, 4); bp += 4
			rice := (q << 4) | r4
			rlow := rans & 4095
			sym := rlow >> 8
			rans = 256*(rans>>12) + (rlow - (sym << 8))
			for rans < 65536 {
				if rpos >= rend { rpos = hdrOff }
				rans = (rans << 8) | uint64(pay[rpos])
				rpos++
			}
			db := (rice ^ (sym << 4) ^ (flg * 90)) & 255
			dec[i] = byte(db)
			s1 = (s1 * 1315423911) ^ db ^ (rans & 255)
		}

		pv, mv, sc, cls := ^uint64(0), uint64(0), uint64(64), uint64(0)
		for p := hdrOff; p < rend; p++ {
			b := uint64(pay[p])
			eqv := peq[b]
			xv := eqv | mv
			xh := (((eqv & pv) + pv) ^ pv) | eqv
			ph := mv | ^(xh | pv)
			mh := pv & xh
			if (ph>>63)&1 != 0 { sc++ } else if (mh>>63)&1 != 0 { sc-- }
			ph = (ph << 1) | 1
			mh = mh << 1
			pv = mh | ^(xv | ph)
			mv = ph & xv
			cls = (cls << 5) ^ cls ^ b ^ (b >> 4)
		}
		s3 := pv ^ mv ^ (sc * 0x9e3779b97f4a7c15) ^ cls

		shift := uint(pay[hdrOff] & 7)
		dot := uint64(0)
		base := hdrOff + 2
		for i := uint64(0); i < 16; i++ {
			pb := pay[base+i]
			j0 := i * 2
			j1 := j0 + 1
			a0 := (uint64(dec[j0&15]) ^ ((j0 * 17) & 255)) - 128
			a1 := (uint64(dec[j1&15]) ^ ((j1 * 17) & 255)) - 128
			dot += (e2m1[pb&15]<<shift)*a0 + (e2m1[pb>>4]<<shift)*a1
		}
		qv := (dot ^ s1) & 65535
		pv4 := (s3 ^ hdrLen) & 65535
		for step := 0; step < 4; step++ {
			pv4 -= qv >> 2
			qv += (pv4 >> 1) + (dot & 63)
		}
		s4 := dot ^ (qv * 0xbf58476d1ce4e5b9) ^ (pv4 * 0x94d049bb133111eb)
		keys = append(keys, key128{s1 ^ s3, s4 ^ ((f << 32) | hdrLen)})
	}

	mValid := uint64(len(keys))
	var fCyc, s5Gh uint64
	if mValid > 0 {
		gNext := make([]int, len(keys))
		gState := make([]byte, len(keys))
		gStk := make([]int, 0, len(keys))
		for k := range keys { gNext[k] = int((keys[k].hi ^ keys[k].lo) % mValid) }
		for u := range keys {
			if gState[u] == 0 {
				gStk = gStk[:0]
				cur := u
				for gState[cur] == 0 {
					gState[cur] = 1
					gStk = append(gStk, cur)
					cur = gNext[cur]
				}
				if gState[cur] == 1 {
					cnode := cur
					clen := uint64(0)
					for {
						clen++
						s5Gh += uint64(cnode) * 0x9e3779b97f4a7c15
						cnode = gNext[cnode]
						if cnode == cur { break }
					}
					fCyc += clen
				}
				for _, node := range gStk { gState[node] = 2 }
			}
		}
		sort.Slice(keys, func(i, j int) bool {
			if keys[i].hi != keys[j].hi { return keys[i].hi < keys[j].hi }
			return keys[i].lo < keys[j].lo
		})
	}

	var s6Xor uint64
	for k := range keys {
		vo := runVM16(keys[k].hi, keys[k].lo)
		keys[k].lo ^= vo
		s6Xor ^= vo
	}

	nBlks := int((mValid + 63) / 64)
	shLeaf := make([]byte, 64+nBlks*32)
	putU64LE(shLeaf[0:], nFrames)
	putU64LE(shLeaf[8:], mValid)
	putU64LE(shLeaf[16:], fOvf)
	putU64LE(shLeaf[24:], fOob)
	putU64LE(shLeaf[32:], fTag)
	putU64LE(shLeaf[40:], fCyc)
	putU64LE(shLeaf[48:], s5Gh)
	putU64LE(shLeaf[56:], s6Xor)

	var blk [1024]byte
	for b := 0; b < nBlks; b++ {
		base := b * 64
		for j := 0; j < 64; j++ {
			idx := base + j
			if idx < len(keys) {
				putU64LE(blk[j*16:], keys[idx].hi)
				putU64LE(blk[j*16+8:], keys[idx].lo)
			} else {
				for z := 0; z < 16; z++ { blk[j*16+z] = 0 }
			}
		}
		sha256Bytes(blk[:], shLeaf[64+b*32:64+(b+1)*32])
	}
	var root [32]byte
	sha256Bytes(shLeaf, root[:])
	fmt.Printf("AIEN_CRUCIBLE v1 n=%d valid=%d ovf=%d oob=%d tag=%d cyc=%d root=%x\n",
		nFrames, mValid, fOvf, fOob, fTag, fCyc, root)
}
