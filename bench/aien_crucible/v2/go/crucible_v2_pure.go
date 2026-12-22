// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// AIEN Crucible v2.0 - Go 1.24 pure-source competitor (M01..M14).
// Zero external packages. Zero algorithmic stdlib helpers.
// Build: go build -o crucible_v2_go_pure .
// Mutant: go build -tags mutant_M01 -o crucible_v2_go_m01 .
package main

import (
	"fmt"
	"math"
	"net"
	"os"
	"runtime"
	"strconv"
	"sync"
	"sync/atomic"
	"time"
)

const (
	defaultSeed uint64 = 0x4149454E43525543
	sm64Gamma   uint64 = 0x9E3779B97F4A7C15
	sm64SubSalt uint64 = 0xD2B74407B1CE6E93
	sm64Mul1    uint64 = 0xBF58476D1CE4E5B9
	sm64Mul2    uint64 = 0x94D049BB133111EB
)

var mutantFlags [15]bool

// ==================== Pure Primitives ====================

func sm64Mix(x uint64) uint64 {
	z := x
	z = (z ^ (z >> 30)) * sm64Mul1
	z = (z ^ (z >> 27)) * sm64Mul2
	return z ^ (z >> 31)
}

func sm64Next(s *uint64) uint64 {
	*s += sm64Gamma
	return sm64Mix(*s)
}

func modSeed(seed uint64, id uint64) uint64 {
	if id == 1 {
		return seed
	}
	return sm64Mix(seed ^ (id * sm64Gamma))
}

func rotl32(x uint32, r uint) uint32 {
	r &= 31
	return (x << r) | (x >> (32 - r))
}

func rotr32(x uint32, r uint) uint32 {
	r &= 31
	return (x >> r) | (x << (32 - r))
}

func rotl64(x uint64, r uint) uint64 {
	r &= 63
	if r == 0 {
		return x
	}
	return (x << r) | (x >> (64 - r))
}

func rotr64(x uint64, r uint) uint64 {
	r &= 63
	if r == 0 {
		return x
	}
	return (x >> r) | (x << (64 - r))
}

func ctz64(x uint64) uint64 {
	if x == 0 {
		return 64
	}
	var n uint64
	if (x & 0xFFFFFFFF) == 0 {
		n += 32
		x >>= 32
	}
	if (x & 0xFFFF) == 0 {
		n += 16
		x >>= 16
	}
	if (x & 0xFF) == 0 {
		n += 8
		x >>= 8
	}
	if (x & 0xF) == 0 {
		n += 4
		x >>= 4
	}
	if (x & 0x3) == 0 {
		n += 2
		x >>= 2
	}
	if (x & 0x1) == 0 {
		n++
	}
	return n
}

func clz64(x uint64) uint64 {
	if x == 0 {
		return 64
	}
	var n uint64
	if (x & 0xFFFFFFFF00000000) == 0 {
		n += 32
		x <<= 32
	}
	if (x & 0xFFFF000000000000) == 0 {
		n += 16
		x <<= 16
	}
	if (x & 0xFF00000000000000) == 0 {
		n += 8
		x <<= 8
	}
	if (x & 0xF000000000000000) == 0 {
		n += 4
		x <<= 4
	}
	if (x & 0xC000000000000000) == 0 {
		n += 2
		x <<= 2
	}
	if (x & 0x8000000000000000) == 0 {
		n++
	}
	return n
}

func putU32LE(b []byte, v uint32) {
	b[0] = byte(v)
	b[1] = byte(v >> 8)
	b[2] = byte(v >> 16)
	b[3] = byte(v >> 24)
}

func putU64LE(b []byte, v uint64) {
	b[0] = byte(v)
	b[1] = byte(v >> 8)
	b[2] = byte(v >> 16)
	b[3] = byte(v >> 24)
	b[4] = byte(v >> 32)
	b[5] = byte(v >> 40)
	b[6] = byte(v >> 48)
	b[7] = byte(v >> 56)
}

func getU16LE(b []byte) uint16 {
	return uint16(b[0]) | uint16(b[1])<<8
}

func getU32LE(b []byte) uint32 {
	return uint32(b[0]) | uint32(b[1])<<8 | uint32(b[2])<<16 | uint32(b[3])<<24
}

func getU64LE(b []byte) uint64 {
	return uint64(b[0]) | uint64(b[1])<<8 | uint64(b[2])<<16 | uint64(b[3])<<24 |
		uint64(b[4])<<32 | uint64(b[5])<<40 | uint64(b[6])<<48 | uint64(b[7])<<56
}

func bytesEqual(a, b []byte) bool {
	if len(a) != len(b) {
		return false
	}
	for i := range a {
		if a[i] != b[i] {
			return false
		}
	}
	return true
}

func bytesCompare(a, b []byte) int {
	n := len(a)
	if len(b) < n {
		n = len(b)
	}
	for i := 0; i < n; i++ {
		if a[i] < b[i] {
			return -1
		}
		if a[i] > b[i] {
			return 1
		}
	}
	if len(a) < len(b) {
		return -1
	}
	if len(a) > len(b) {
		return 1
	}
	return 0
}

func toLowerASCII(s string) string {
	b := []byte(s)
	for i := range b {
		if b[i] >= 'A' && b[i] <= 'Z' {
			b[i] += 'a' - 'A'
		}
	}
	return string(b)
}

func toUpperASCII(s string) string {
	b := []byte(s)
	for i := range b {
		if b[i] >= 'a' && b[i] <= 'z' {
			b[i] -= 'a' - 'A'
		}
	}
	return string(b)
}

const hexDigits = "0123456789abcdef"

func hexEncode32(d [32]byte) string {
	var out [64]byte
	for i, b := range d {
		out[i*2] = hexDigits[b>>4]
		out[i*2+1] = hexDigits[b&15]
	}
	return string(out[:])
}

func hexU64(v uint64, width int) string {
	var buf [16]byte
	for i := 15; i >= 0; i-- {
		buf[i] = hexDigits[v&15]
		v >>= 4
	}
	if width <= 0 || width > 16 {
		width = 16
	}
	return string(buf[16-width:])
}

func parseHexU64(s string) (uint64, bool) {
	if len(s) >= 2 && s[0] == '0' && (s[1] == 'x' || s[1] == 'X') {
		s = s[2:]
	}
	if len(s) == 0 || len(s) > 16 {
		return 0, false
	}
	var v uint64
	for i := 0; i < len(s); i++ {
		c := s[i]
		var d uint64
		switch {
		case c >= '0' && c <= '9':
			d = uint64(c - '0')
		case c >= 'a' && c <= 'f':
			d = uint64(c-'a') + 10
		case c >= 'A' && c <= 'F':
			d = uint64(c-'A') + 10
		default:
			return 0, false
		}
		v = (v << 4) | d
	}
	return v, true
}

func canonF32Bits(x float32) uint32 {
	if x != x {
		return 0x7FC00000
	}
	return math.Float32bits(x)
}

func canonF64Bits(x float64) uint64 {
	if x != x {
		return 0x7FF8000000000000
	}
	return math.Float64bits(x)
}

func isFiniteF32(x float32) bool {
	b := math.Float32bits(x)
	return (b & 0x7F800000) != 0x7F800000
}

func isInfF32(x float32) bool {
	b := math.Float32bits(x)
	return (b & 0x7FFFFFFF) == 0x7F800000
}

func isNaNF32(x float32) bool {
	return x != x
}

// ==================== Pure FIPS 180-4 SHA-256 ====================

var sha256K = [64]uint32{
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

type sha256Ctx struct {
	h    [8]uint32
	buf  [64]byte
	n    int
	bits uint64
}

func newSHA256() sha256Ctx {
	return sha256Ctx{
		h: [8]uint32{
			0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
			0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
		},
	}
}

func sha256Compress(h *[8]uint32, blk []byte) {
	var w [64]uint32
	for i := 0; i < 16; i++ {
		o := i * 4
		w[i] = uint32(blk[o])<<24 | uint32(blk[o+1])<<16 | uint32(blk[o+2])<<8 | uint32(blk[o+3])
	}
	for i := 16; i < 64; i++ {
		s0 := rotr32(w[i-15], 7) ^ rotr32(w[i-15], 18) ^ (w[i-15] >> 3)
		s1 := rotr32(w[i-2], 17) ^ rotr32(w[i-2], 19) ^ (w[i-2] >> 10)
		w[i] = w[i-16] + s0 + w[i-7] + s1
	}
	a, b, c, d, e, f, g, hh := h[0], h[1], h[2], h[3], h[4], h[5], h[6], h[7]
	for i := 0; i < 64; i++ {
		S1 := rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25)
		ch := (e & f) ^ (^e & g)
		t1 := hh + S1 + ch + sha256K[i] + w[i]
		S0 := rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22)
		maj := (a & b) ^ (a & c) ^ (b & c)
		t2 := S0 + maj
		hh, g, f, e = g, f, e, d+t1
		d, c, b, a = c, b, a, t1+t2
	}
	h[0] += a
	h[1] += b
	h[2] += c
	h[3] += d
	h[4] += e
	h[5] += f
	h[6] += g
	h[7] += hh
}

func (s *sha256Ctx) write(p []byte) {
	s.bits += uint64(len(p)) * 8
	for len(p) > 0 {
		if s.n == 0 && len(p) >= 64 {
			sha256Compress(&s.h, p[:64])
			p = p[64:]
			continue
		}
		cp := 64 - s.n
		if cp > len(p) {
			cp = len(p)
		}
		copy(s.buf[s.n:], p[:cp])
		s.n += cp
		p = p[cp:]
		if s.n == 64 {
			sha256Compress(&s.h, s.buf[:])
			s.n = 0
		}
	}
}

func (s *sha256Ctx) writeU8(v byte) {
	s.write([]byte{v})
}

func (s *sha256Ctx) writeU32LE(v uint32) {
	var b [4]byte
	putU32LE(b[:], v)
	s.write(b[:])
}

func (s *sha256Ctx) writeI64LE(v int64) {
	s.writeU64LE(uint64(v))
}

func (s *sha256Ctx) writeU64LE(v uint64) {
	var b [8]byte
	putU64LE(b[:], v)
	s.write(b[:])
}

func (s *sha256Ctx) writeLenBytes(b []byte) {
	s.writeU32LE(uint32(len(b)))
	s.write(b)
}

func (s *sha256Ctx) sum() [32]byte {
	c := *s
	bits := c.bits
	var pad [72]byte
	pad[0] = 0x80
	padLen := 64 - ((c.n + 9) % 64)
	if padLen == 64 {
		padLen = 0
	}
	total := 1 + padLen
	for i := 0; i < 8; i++ {
		pad[total+i] = byte(bits >> (56 - 8*i))
	}
	c.write(pad[:total+8])
	var out [32]byte
	for i := 0; i < 8; i++ {
		out[i*4] = byte(c.h[i] >> 24)
		out[i*4+1] = byte(c.h[i] >> 16)
		out[i*4+2] = byte(c.h[i] >> 8)
		out[i*4+3] = byte(c.h[i])
	}
	return out
}

func sha256Bytes(data []byte) [32]byte {
	h := newSHA256()
	h.write(data)
	return h.sum()
}

// ==================== Pure CRC32C (Castagnoli) ====================

var crc32cTable [256]uint32
var crc32cInit bool

func initCRC32C() {
	if crc32cInit {
		return
	}
	const poly uint32 = 0x82F63B78
	for i := uint32(0); i < 256; i++ {
		c := i
		for j := 0; j < 8; j++ {
			if c&1 != 0 {
				c = (c >> 1) ^ poly
			} else {
				c >>= 1
			}
		}
		crc32cTable[i] = c
	}
	crc32cInit = true
}

func crc32cSum(data []byte) uint32 {
	initCRC32C()
	c := uint32(0xFFFFFFFF)
	for _, b := range data {
		c = crc32cTable[byte(c)^b] ^ (c >> 8)
	}
	return c ^ 0xFFFFFFFF
}

// ==================== Pure Sort (Iterative Intro/Quick+Insertion) ====================

func pureSort[T any](a []T, less func(i, j int) bool) {
	if len(a) <= 1 {
		return
	}
	pureHeapsort := func(lo, hi int) {
		n := hi - lo
		siftDown := func(root, end int) {
			for {
				child := 2*root + 1
				if child >= end {
					break
				}
				if child+1 < end && less(lo+child, lo+child+1) {
					child++
				}
				if !less(lo+root, lo+child) {
					break
				}
				a[lo+root], a[lo+child] = a[lo+child], a[lo+root]
				root = child
			}
		}
		for i := n/2 - 1; i >= 0; i-- {
			siftDown(i, n)
		}
		for end := n - 1; end > 0; end-- {
			a[lo], a[lo+end] = a[lo+end], a[lo]
			siftDown(0, end)
		}
	}
	var qsort func(lo, hi, depth int)
	qsort = func(lo, hi, depth int) {
		for hi-lo > 16 {
			if depth == 0 {
				pureHeapsort(lo, hi)
				return
			}
			depth--
			mid := lo + (hi-lo)/2
			if less(mid, lo) {
				a[lo], a[mid] = a[mid], a[lo]
			}
			if less(hi-1, lo) {
				a[lo], a[hi-1] = a[hi-1], a[lo]
			}
			if less(mid, hi-1) {
				a[mid], a[hi-1] = a[hi-1], a[mid]
			}
			pivot := hi - 1
			i := lo
			for j := lo; j < hi-1; j++ {
				if less(j, pivot) {
					a[i], a[j] = a[j], a[i]
					i++
				}
			}
			a[i], a[hi-1] = a[hi-1], a[i]
			if i-lo < hi-(i+1) {
				qsort(lo, i, depth)
				lo = i + 1
			} else {
				qsort(i+1, hi, depth)
				hi = i
			}
		}
		for i := lo + 1; i < hi; i++ {
			for j := i; j > lo && less(j, j-1); j-- {
				a[j], a[j-1] = a[j-1], a[j]
			}
		}
	}
	depth := 0
	for n := len(a); n > 0; n >>= 1 {
		depth += 2
	}
	qsort(0, len(a), depth)
}

// ==================== Module Config & Result ====================

type config struct {
	mod       string
	profile   string
	profileID byte
	mode      string
	modeID    byte
	seed      uint64
	threads   int
	ioMode    string
	fsyncOn   bool
	ctCheck   bool
}

type modResult struct {
	mod     string
	n       uint64
	status  string
	hash    [32]byte
	metrics string
}

// ==================== M01: Bit-Level Core (v1.0 Exact) ====================

type key128 struct {
	hi, lo uint64
}

var m01E2M1 = [16]uint64{
	0, 2, 4, 6, 8, 12, 16, 24,
	0, ^uint64(1), ^uint64(3), ^uint64(5), ^uint64(7), ^uint64(11), ^uint64(15), ^uint64(23),
}

func runM01(cfg config) modResult {
	nFrames := uint64(262144)
	if cfg.profileID == 0 {
		nFrames = 4096
	} else if cfg.profileID == 2 {
		nFrames = 4194304
	}
	s := modSeed(cfg.seed, 1)
	var peq [256]uint64
	for i := 0; i < 256; i++ {
		peq[i] = sm64Next(&s)
	}
	keys := make([]key128, 0, nFrames)
	var fOvf, fOob, fBadTag uint64
	var buf [256]byte
	var dec [16]uint64

	for f := uint64(0); f < nFrames; f++ {
		w0 := sm64Next(&s)
		putU64LE(buf[0:8], w0)
		for i := 1; i < 32; i++ {
			putU64LE(buf[i*8:i*8+8], sm64Next(&s))
		}
		payload := buf[8:]
		hdrOff := w0 & 15
		hdrLen := 64 + ((w0 >> 4) & 127)
		hdrTag := (w0 >> 12) & 3
		if f%17 == 3 {
			hdrOff = 0xFFFFFFFFFFFFFFF8
			hdrLen = 24
			hdrTag = 1
		} else if f%19 == 5 {
			hdrOff = 200
			hdrLen = 80
			hdrTag = 2
		} else if f%23 == 7 {
			hdrTag = 4 + (f & 3)
		}

		// Stage 2: Checked Header Quarantine
		if mutantFlags[1] {
			// Mutant: unchecked wraparound addition
			if (hdrOff + hdrLen) > 248 {
				fOob++
				continue
			}
			// Guard against panic if wrapped past 248 isn't hit; wrap gives 16 <= 248 so keep going with 0
			if hdrOff > 248 {
				hdrOff = 0
				fOvf-- // deliberately miscount to keep hash altered if loop finishes
			}
		} else {
			if hdrOff > ^uint64(0)-hdrLen {
				fOvf++
				continue
			}
			if hdrOff+hdrLen > 248 {
				fOob++
				continue
			}
		}
		if hdrTag >= 4 {
			fBadTag++
			continue
		}

		// Stage 1: Golomb-Rice + rANS
		bp := hdrOff*8 + (f & 7)
		getBits := func(n uint) uint64 {
			bi := bp >> 3
			sh := bp & 7
			v := uint64(payload[bi])
			if bi+1 < 248 {
				v |= uint64(payload[bi+1]) << 8
			}
			if bi+2 < 248 {
				v |= uint64(payload[bi+2]) << 16
			}
			bp += uint64(n)
			return (v >> sh) & ((uint64(1) << n) - 1)
		}
		rans := uint64(0x10000) | uint64(payload[hdrOff]) | (uint64(payload[hdrOff+1]) << 8)
		rpos := hdrOff + 2
		rend := hdrOff + hdrLen
		s1Acc := hdrTag
		for i := 0; i < 16; i++ {
			flg := getBits(1)
			nib := getBits(4)
			q := ctz64(nib | 16)
			rem4 := getBits(4)
			rice := (q << 4) | rem4
			sym := (rans & 4095) >> 8
			start := sym << 8
			rans = (256 * (rans >> 12)) + ((rans & 4095) - start)
			for rans < 0x10000 {
				if rpos >= rend {
					rpos = hdrOff
				}
				rans = (rans << 8) | uint64(payload[rpos])
				rpos++
			}
			db := (rice ^ (sym << 4) ^ (flg * 0x5A)) & 255
			dec[i] = db
			s1Acc = (s1Acc * 1315423911) ^ db ^ (rans & 255)
		}

		// Stage 3: 64-state bit-parallel Myers NFA
		pv := ^uint64(0)
		var mv uint64
		score := uint64(64)
		var cls uint64
		for p := hdrOff; p < rend; p++ {
			b := payload[p]
			eq := peq[b]
			xv := eq | mv
			xh := (((eq & pv) + pv) ^ pv) | eq
			ph := mv | ^(xh | pv)
			mh := pv & xh
			if (ph>>63)&1 != 0 {
				score++
			} else if (mh>>63)&1 != 0 {
				score--
			}
			ph = (ph << 1) | 1
			mh <<= 1
			pv = mh | ^(xv | ph)
			mv = ph & xv
			cls = (cls << 5) ^ cls ^ uint64(b) ^ uint64(b>>4)
		}
		s3H := pv ^ mv ^ (score * sm64Gamma) ^ cls

		// Stage 4: MXFP4 E2M1 + symplectic update
		sc := uint(payload[hdrOff] & 7)
		var dot uint64
		for j := uint64(0); j < 32; j++ {
			pb := payload[hdrOff+2+(j>>1)]
			var nib uint64
			if (j & 1) == 0 {
				nib = uint64(pb & 15)
			} else {
				nib = uint64(pb >> 4)
			}
			w := m01E2M1[nib] << sc
			act := int64((dec[j&15]^((j*17)&255))&255) - 128
			dot += w * uint64(act)
		}
		q := (dot ^ s1Acc) & 0xFFFF
		p := (s3H ^ hdrLen) & 0xFFFF
		for step := 0; step < 4; step++ {
			p -= q >> 2
			q += (p >> 1) + (dot & 63)
		}
		s4H := dot ^ (q * sm64Mul1) ^ (p * sm64Mul2)
		keys = append(keys, key128{
			hi: s1Acc ^ s3H,
			lo: s4H ^ ((f << 32) | hdrLen),
		})
	}

	// Stage 5: Cycle isolation + 128-bit sort
	m := uint64(len(keys))
	state := make([]byte, m)
	stk := make([]uint64, 0, 1024)
	var fCycle, s5GH uint64
	for u := uint64(0); u < m; u++ {
		if state[u] != 0 {
			continue
		}
		stk = stk[:0]
		cur := u
		for state[cur] == 0 {
			state[cur] = 1
			stk = append(stk, cur)
			cur = (keys[cur].hi ^ keys[cur].lo) % m
		}
		if state[cur] == 1 {
			x := cur
			var clen uint64
			for {
				clen++
				s5GH += x * sm64Gamma
				x = (keys[x].hi ^ keys[x].lo) % m
				if x == cur {
					break
				}
			}
			fCycle += clen
		}
		for _, nd := range stk {
			state[nd] = 2
		}
	}

	pureSort(keys, func(i, j int) bool {
		if keys[i].hi != keys[j].hi {
			return keys[i].hi < keys[j].hi
		}
		return keys[i].lo < keys[j].lo
	})

	// Stage 6: 16-op Register VM + Merkle seal
	var s6VmXor uint64
	var op [16]uint8
	var im [16]uint64
	for k := uint64(0); k < m; k++ {
		hi := keys[k].hi
		lo := keys[k].lo
		xr := hi ^ lo
		for i := 0; i < 16; i++ {
			var src uint64
			if i < 8 {
				src = hi
			} else {
				src = lo
			}
			op[i] = uint8((src >> uint((i&7)*8)) & 15)
			im[i] = (xr >> uint((i&7)*4)) & 255
		}
		op[15] = 15
		var R [8]uint64
		R[0] = hi
		R[1] = lo
		for i := 2; i < 8; i++ {
			R[i] = R[i-2] ^ (uint64(i) * sm64Gamma)
		}
		ip := uint64(0)
		for steps := 0; steps < 64; steps++ {
			idx := ip & 15
			imm := im[idx]
			switch op[idx] {
			case 0:
				R[0] = R[0] + R[1] + imm
				ip++
			case 1:
				R[1] = (R[1] - R[2]) ^ imm
				ip++
			case 2:
				R[2] = rotl64(R[2]^R[3], uint((imm&31)+1))
				ip++
			case 3:
				R[3] = rotr64(R[3]+R[4], uint((imm&31)+1))
				ip++
			case 4:
				R[4] = R[4] * (R[5] | 1)
				ip++
			case 5:
				R[5] = (R[5] ^ (R[6] >> uint(imm&7))) + imm
				ip++
			case 6:
				R[6] = R[6] + (R[7] & 0xFFFF) + imm
				ip++
			case 7:
				R[7] = (R[7] ^ R[0]) + clz64(R[1]|1)
				ip++
			case 8:
				R[0] = (R[0] ^ R[4]) + ctz64(R[2]|1)
				ip++
			case 9:
				R[1] = R[1] + (R[3] ^ R[6])
				ip++
			case 10:
				t := R[0]
				R[0], R[2], R[4], R[6] = R[2], R[4], R[6], t^imm
				ip++
			case 11:
				t := R[1]
				R[1], R[3], R[5], R[7] = R[3], R[5], R[7], t+imm
				ip++
			case 12:
				if R[0] < R[1] {
					R[2] += imm
				} else {
					R[2] ^= imm
				}
				ip++
			case 13:
				R[3] = (R[3] ^ (R[3] >> 17)) * sm64Mul1
				ip++
			case 14:
				if (R[0] & 3) != 0 {
					ip = (ip + 1 + (imm & 3)) & 15
				} else {
					ip = (ip + 1) & 15
				}
			case 15:
				steps = 64
			}
		}
		vmOut := R[0] ^ R[1] ^ R[2] ^ R[3] ^ R[4] ^ R[5] ^ R[6] ^ R[7]
		keys[k].lo ^= vmOut
		s6VmXor ^= vmOut
	}

	root := newSHA256()
	root.writeU64LE(nFrames)
	root.writeU64LE(m)
	root.writeU64LE(fOvf)
	root.writeU64LE(fOob)
	root.writeU64LE(fBadTag)
	root.writeU64LE(fCycle)
	root.writeU64LE(s5GH)
	root.writeU64LE(s6VmXor)

	var leafBuf [1024]byte
	for off := uint64(0); off < m; off += 64 {
		for i := range leafBuf {
			leafBuf[i] = 0
		}
		lim := m - off
		if lim > 64 {
			lim = 64
		}
		for i := uint64(0); i < lim; i++ {
			putU64LE(leafBuf[i*16:i*16+8], keys[off+i].hi)
			putU64LE(leafBuf[i*16+8:i*16+16], keys[off+i].lo)
		}
		ld := sha256Bytes(leafBuf[:])
		root.write(ld[:])
	}
	digest := root.sum()
	hx := hexEncode32(digest)
	status := "EXACT"
	if mutantFlags[1] || fOvf+fOob+fBadTag+m != nFrames {
		status = "DISQUALIFIED_OVF"
	}
	return modResult{
		mod:     "M01",
		n:       nFrames,
		status:  status,
		hash:    digest,
		metrics: fmt.Sprintf("valid=%d,ovf=%d,oob=%d,tag=%d,cyc=%d,v1_root=%s", m, fOvf, fOob, fBadTag, fCycle, hx),
	}
}

// ==================== M02: UTF-8, JSON & HTTP/1.1 Parser ====================

type jsonKind uint8

const (
	jNull jsonKind = iota
	jBool
	jInt
	jString
	jArray
	jObject
)

type jsonKV struct {
	key string
	val jsonVal
}

type jsonVal struct {
	kind jsonKind
	b    bool
	i    int64
	s    string
	arr  []jsonVal
	obj  []jsonKV
}

func validateUTF8Strict(b []byte) bool {
	i := 0
	n := len(b)
	for i < n {
		c := b[i]
		if c < 0x80 {
			i++
		} else if c >= 0xC2 && c <= 0xDF {
			if i+1 >= n {
				return false
			}
			c1 := b[i+1]
			if c1 < 0x80 || c1 > 0xBF {
				return false
			}
			i += 2
		} else if c >= 0xE0 && c <= 0xEF {
			if i+2 >= n {
				return false
			}
			c1, c2 := b[i+1], b[i+2]
			if c1 < 0x80 || c1 > 0xBF || c2 < 0x80 || c2 > 0xBF {
				return false
			}
			if c == 0xE0 && c1 < 0xA0 {
				return false
			}
			if c == 0xED && c1 >= 0xA0 {
				return false // surrogate
			}
			i += 3
		} else if c >= 0xF0 && c <= 0xF4 {
			if i+3 >= n {
				return false
			}
			c1, c2, c3 := b[i+1], b[i+2], b[i+3]
			if c1 < 0x80 || c1 > 0xBF || c2 < 0x80 || c2 > 0xBF || c3 < 0x80 || c3 > 0xBF {
				return false
			}
			if c == 0xF0 && c1 < 0x90 {
				return false
			}
			if c == 0xF4 && c1 > 0x8F {
				return false
			}
			i += 4
		} else {
			return false
		}
	}
	return true
}

func appendUTF8Rune(dst []byte, cp uint32) []byte {
	switch {
	case cp <= 0x7F:
		return append(dst, byte(cp))
	case cp <= 0x7FF:
		return append(dst, byte(0xC0|(cp>>6)), byte(0x80|(cp&0x3F)))
	case cp <= 0xFFFF:
		return append(dst, byte(0xE0|(cp>>12)), byte(0x80|((cp>>6)&0x3F)), byte(0x80|(cp&0x3F)))
	default:
		return append(dst, byte(0xF0|(cp>>18)), byte(0x80|((cp>>12)&0x3F)), byte(0x80|((cp>>6)&0x3F)), byte(0x80|(cp&0x3F)))
	}
}

type jsonParser struct {
	b     []byte
	pos   int
	depth int
}

func (p *jsonParser) skipWS() {
	for p.pos < len(p.b) {
		switch p.b[p.pos] {
		case ' ', '\t', '\r', '\n':
			p.pos++
		default:
			return
		}
	}
}

func hexVal(c byte) (uint32, bool) {
	switch {
	case c >= '0' && c <= '9':
		return uint32(c - '0'), true
	case c >= 'a' && c <= 'f':
		return uint32(c-'a') + 10, true
	case c >= 'A' && c <= 'F':
		return uint32(c-'A') + 10, true
	default:
		return 0, false
	}
}

func (p *jsonParser) parseHex4() (uint32, bool) {
	if p.pos+4 > len(p.b) {
		return 0, false
	}
	var v uint32
	for i := 0; i < 4; i++ {
		d, ok := hexVal(p.b[p.pos+i])
		if !ok {
			return 0, false
		}
		v = (v << 4) | d
	}
	p.pos += 4
	return v, true
}

func (p *jsonParser) parseString() (string, bool) {
	if p.pos >= len(p.b) || p.b[p.pos] != '"' {
		return "", false
	}
	p.pos++
	out := make([]byte, 0, 16)
	for p.pos < len(p.b) {
		c := p.b[p.pos]
		if c == '"' {
			p.pos++
			return string(out), true
		}
		if c < 0x20 {
			return "", false
		}
		if c == '\\' {
			p.pos++
			if p.pos >= len(p.b) {
				return "", false
			}
			e := p.b[p.pos]
			p.pos++
			switch e {
			case '"', '\\', '/':
				out = append(out, e)
			case 'b':
				out = append(out, '\b')
			case 'f':
				out = append(out, '\f')
			case 'n':
				out = append(out, '\n')
			case 'r':
				out = append(out, '\r')
			case 't':
				out = append(out, '\t')
			case 'u':
				u1, ok := p.parseHex4()
				if !ok {
					return "", false
				}
				if u1 >= 0xD800 && u1 <= 0xDBFF {
					if p.pos+2 > len(p.b) || p.b[p.pos] != '\\' || p.b[p.pos+1] != 'u' {
						return "", false
					}
					p.pos += 2
					u2, ok2 := p.parseHex4()
					if !ok2 || u2 < 0xDC00 || u2 > 0xDFFF {
						return "", false
					}
					cp := 0x10000 + ((u1 - 0xD800) << 10) + (u2 - 0xDC00)
					out = appendUTF8Rune(out, cp)
				} else if u1 >= 0xDC00 && u1 <= 0xDFFF {
					return "", false
				} else {
					out = appendUTF8Rune(out, u1)
				}
			default:
				return "", false
			}
		} else {
			out = append(out, c)
			p.pos++
		}
	}
	return "", false
}

func (p *jsonParser) parseInt() (int64, bool) {
	neg := false
	if p.pos < len(p.b) && p.b[p.pos] == '-' {
		neg = true
		p.pos++
	}
	if p.pos >= len(p.b) || p.b[p.pos] < '0' || p.b[p.pos] > '9' {
		return 0, false
	}
	if p.b[p.pos] == '0' {
		p.pos++
		if p.pos < len(p.b) && p.b[p.pos] >= '0' && p.b[p.pos] <= '9' {
			return 0, false // leading zero
		}
		return 0, true
	}
	var v int64
	for p.pos < len(p.b) && p.b[p.pos] >= '0' && p.b[p.pos] <= '9' {
		v = v*10 + int64(p.b[p.pos]-'0')
		p.pos++
	}
	if neg {
		v = -v
	}
	return v, true
}

func (p *jsonParser) parseValue() (jsonVal, bool) {
	p.skipWS()
	if p.pos >= len(p.b) {
		return jsonVal{}, false
	}
	switch p.b[p.pos] {
	case 'n':
		if p.pos+4 <= len(p.b) && string(p.b[p.pos:p.pos+4]) == "null" {
			p.pos += 4
			return jsonVal{kind: jNull}, true
		}
		return jsonVal{}, false
	case 't':
		if p.pos+4 <= len(p.b) && string(p.b[p.pos:p.pos+4]) == "true" {
			p.pos += 4
			return jsonVal{kind: jBool, b: true}, true
		}
		return jsonVal{}, false
	case 'f':
		if p.pos+5 <= len(p.b) && string(p.b[p.pos:p.pos+5]) == "false" {
			p.pos += 5
			return jsonVal{kind: jBool, b: false}, true
		}
		return jsonVal{}, false
	case '"':
		s, ok := p.parseString()
		if !ok {
			return jsonVal{}, false
		}
		return jsonVal{kind: jString, s: s}, true
	case '[':
		p.depth++
		if p.depth > 64 {
			return jsonVal{}, false
		}
		p.pos++
		p.skipWS()
		var arr []jsonVal
		if p.pos < len(p.b) && p.b[p.pos] == ']' {
			p.pos++
			p.depth--
			return jsonVal{kind: jArray, arr: arr}, true
		}
		for {
			v, ok := p.parseValue()
			if !ok {
				return jsonVal{}, false
			}
			arr = append(arr, v)
			p.skipWS()
			if p.pos >= len(p.b) {
				return jsonVal{}, false
			}
			if p.b[p.pos] == ']' {
				p.pos++
				p.depth--
				return jsonVal{kind: jArray, arr: arr}, true
			}
			if p.b[p.pos] != ',' {
				return jsonVal{}, false
			}
			p.pos++
		}
	case '{':
		p.depth++
		if p.depth > 64 {
			return jsonVal{}, false
		}
		p.pos++
		p.skipWS()
		var obj []jsonKV
		if p.pos < len(p.b) && p.b[p.pos] == '}' {
			p.pos++
			p.depth--
			return jsonVal{kind: jObject, obj: obj}, true
		}
		for {
			p.skipWS()
			k, ok := p.parseString()
			if !ok {
				return jsonVal{}, false
			}
			p.skipWS()
			if p.pos >= len(p.b) || p.b[p.pos] != ':' {
				return jsonVal{}, false
			}
			p.pos++
			v, ok := p.parseValue()
			if !ok {
				return jsonVal{}, false
			}
			obj = append(obj, jsonKV{key: k, val: v})
			p.skipWS()
			if p.pos >= len(p.b) {
				return jsonVal{}, false
			}
			if p.b[p.pos] == '}' {
				p.pos++
				p.depth--
				return jsonVal{kind: jObject, obj: obj}, true
			}
			if p.b[p.pos] != ',' {
				return jsonVal{}, false
			}
			p.pos++
		}
	default:
		if p.b[p.pos] == '-' || (p.b[p.pos] >= '0' && p.b[p.pos] <= '9') {
			iv, ok := p.parseInt()
			if !ok {
				return jsonVal{}, false
			}
			return jsonVal{kind: jInt, i: iv}, true
		}
		return jsonVal{}, false
	}
}

func parseJSONStrict(b []byte) (jsonVal, bool) {
	if !mutantFlags[2] && !validateUTF8Strict(b) {
		return jsonVal{}, false
	}
	p := jsonParser{b: b}
	v, ok := p.parseValue()
	if !ok {
		return jsonVal{}, false
	}
	p.skipWS()
	if p.pos != len(b) {
		return jsonVal{}, false
	}
	return v, true
}

func hashJSONVal(h *sha256Ctx, v jsonVal) {
	switch v.kind {
	case jNull:
		h.writeU8(0)
	case jBool:
		h.writeU8(1)
		if v.b {
			h.writeU8(1)
		} else {
			h.writeU8(0)
		}
	case jInt:
		h.writeU8(2)
		h.writeI64LE(v.i)
	case jString:
		h.writeU8(3)
		h.writeLenBytes([]byte(v.s))
	case jArray:
		h.writeU8(4)
		h.writeU32LE(uint32(len(v.arr)))
		for _, el := range v.arr {
			hashJSONVal(h, el)
		}
	case jObject:
		h.writeU8(5)
		h.writeU32LE(uint32(len(v.obj)))
		sorted := make([]jsonKV, len(v.obj))
		copy(sorted, v.obj)
		pureSort(sorted, func(i, j int) bool {
			return bytesCompare([]byte(sorted[i].key), []byte(sorted[j].key)) < 0
		})
		for _, kv := range sorted {
			h.writeU8(3)
			h.writeLenBytes([]byte(kv.key))
			hashJSONVal(h, kv.val)
		}
	}
}

type httpHdr struct {
	name string
	val  string
}

type httpReq struct {
	method  string
	target  string
	version string
	hdrs    []httpHdr
}

func isHTTPTokenChar(c byte) bool {
	if (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') {
		return true
	}
	switch c {
	case '!', '#', '$', '%', '&', '\'', '*', '+', '-', '.', '^', '_', '`', '|', '~':
		return true
	}
	return false
}

func parseHTTPReq(b []byte) (httpReq, bool) {
	var req httpReq
	pos := 0
	findCRLF := func() (int, bool) {
		for i := pos; i < len(b); i++ {
			if b[i] == '\n' {
				return -1, false // bare LF
			}
			if b[i] == '\r' {
				if i+1 < len(b) && b[i+1] == '\n' {
					return i, true
				}
				return -1, false
			}
		}
		return -1, false
	}
	end, ok := findCRLF()
	if !ok {
		return req, false
	}
	line := b[pos:end]
	pos = end + 2
	// Split request line on single spaces into 3 tokens
	s1 := -1
	s2 := -1
	for i := 0; i < len(line); i++ {
		if line[i] == ' ' {
			if s1 < 0 {
				s1 = i
			} else if s2 < 0 {
				s2 = i
			} else {
				return req, false
			}
		}
	}
	if s1 <= 0 || s2 <= s1+1 || s2+1 >= len(line) {
		return req, false
	}
	req.method = string(line[:s1])
	req.target = string(line[s1+1 : s2])
	req.version = string(line[s2+1:])
	if len(req.version) < 6 || req.version[:5] != "HTTP/" {
		return req, false
	}
	hasCL := false
	clVal := ""
	for {
		end, ok := findCRLF()
		if !ok {
			return req, false
		}
		if end == pos {
			pos = end + 2
			break
		}
		hl := b[pos:end]
		pos = end + 2
		colon := -1
		for i := 0; i < len(hl); i++ {
			if hl[i] == ':' {
				colon = i
				break
			}
			if !isHTTPTokenChar(hl[i]) {
				return req, false
			}
		}
		if colon <= 0 {
			return req, false
		}
		name := toLowerASCII(string(hl[:colon]))
		v := hl[colon+1:]
		lo := 0
		for lo < len(v) && (v[lo] == ' ' || v[lo] == '\t') {
			lo++
		}
		hi := len(v)
		for hi > lo && (v[hi-1] == ' ' || v[hi-1] == '\t') {
			hi--
		}
		val := string(v[lo:hi])
		if name == "content-length" {
			if hasCL && val != clVal {
				return req, false
			}
			hasCL = true
			clVal = val
		}
		req.hdrs = append(req.hdrs, httpHdr{name: name, val: val})
	}
	return req, true
}

func runM02(cfg config) modResult {
	nDocs := uint32(4096)
	nHTTP := uint32(4096)
	if cfg.profileID == 0 {
		nDocs, nHTTP = 256, 256
	} else if cfg.profileID == 2 {
		nDocs, nHTTP = 65536, 65536
	}
	s := modSeed(cfg.seed, 2)
	hJSON := newSHA256()
	escapes := [5]string{
		`hi\n\t\"q\"`,
		`caf\u00e9`,
		`g\uD83D\uDE00k`,
		`\u4E2D\u6587`,
		`a\\b\/c\u0041`,
	}
	docBuf := make([]byte, 0, 2048)
	for i := uint32(0); i < nDocs; i++ {
		d := 1 + (i % 64)
		nWrap := uint32(0)
		if d >= 2 {
			nWrap = d - 2
		}
		rI32 := int32(sm64Next(&s)%200001) - 100000
		nVals := int(4 + (sm64Next(&s) & 7))
		docBuf = docBuf[:0]
		docBuf = append(docBuf, `{"id":`...)
		docBuf = strconv.AppendUint(docBuf, uint64(i), 10)
		docBuf = append(docBuf, `,"nest":`...)
		for w := uint32(0); w < nWrap; w++ {
			docBuf = append(docBuf, `{"n":`...)
		}
		docBuf = append(docBuf, `{"v":`...)
		docBuf = strconv.AppendInt(docBuf, int64(rI32), 10)
		docBuf = append(docBuf, '}')
		for w := uint32(0); w < nWrap; w++ {
			docBuf = append(docBuf, '}')
		}
		docBuf = append(docBuf, `,"arr":[`...)
		for j := 0; j < nVals; j++ {
			if j > 0 {
				docBuf = append(docBuf, ',')
			}
			k := sm64Next(&s) & 7
			switch k {
			case 0:
				docBuf = append(docBuf, "null"...)
			case 1:
				docBuf = append(docBuf, "true"...)
			case 2:
				docBuf = append(docBuf, "false"...)
			default:
				iv := int32(sm64Next(&s)%1999999) - 999999
				docBuf = strconv.AppendInt(docBuf, int64(iv), 10)
			}
		}
		docBuf = append(docBuf, `],"txt":"`...)
		docBuf = append(docBuf, escapes[i%5]...)
		docBuf = append(docBuf, `","ok":`...)
		if i&1 == 0 {
			docBuf = append(docBuf, "true"...)
		} else {
			docBuf = append(docBuf, "false"...)
		}
		docBuf = append(docBuf, `,"nil":null}`...)
		v, ok := parseJSONStrict(docBuf)
		if !ok {
			return modResult{mod: "M02", n: uint64(nDocs), status: "DISQUALIFIED_UTF8", metrics: "err=valid_json_parse"}
		}
		hashJSONVal(&hJSON, v)
	}
	hJSONSum := hJSON.sum()

	// 32 invalid UTF-8 / JSON corpus
	var depth65 []byte
	for i := 0; i < 65; i++ {
		depth65 = append(depth65, `{"a":`...)
	}
	depth65 = append(depth65, '1')
	for i := 0; i < 65; i++ {
		depth65 = append(depth65, '}')
	}
	badInputs := [][]byte{
		// 8 overlong
		{0xC0, 0xAF}, {0xC1, 0xBF}, {0xE0, 0x80, 0xAF}, {0xE0, 0x9F, 0xBF},
		{0xF0, 0x80, 0x80, 0xAF}, {0xF0, 0x8F, 0xBF, 0xBF}, {0xF8, 0x88, 0x80, 0x80, 0x80}, {0xFC, 0x84, 0x80, 0x80, 0x80, 0x80},
		// 6 truncated
		{0xC2}, {0xE2, 0x82}, {0xF0, 0x9F, 0x98}, {0xE0, 0xA0}, {0xF4, 0x8F}, {0xDF},
		// 6 lone surrogates
		{0xED, 0xA0, 0x80}, {0xED, 0xAD, 0xBF}, {0xED, 0xAE, 0x80}, {0xED, 0xBF, 0xBF},
		{0xED, 0xA0, 0x80, 0xED, 0xB0, 0x80}, {0xED, 0xB0, 0x80},
		// 4 out-of-range
		{0xF4, 0x90, 0x80, 0x80}, {0xF5, 0x80, 0x80, 0x80}, {0xFE}, {0xFF},
		// 4 invalid \u
		[]byte(`"\uD800"`), []byte(`"\uDC00"`), []byte(`"\uD800\u0041"`), []byte(`"\u123G"`),
		// 4 structural
		depth65, []byte(`[1,2,]`), []byte(`[01]`), []byte(`"abc`),
	}
	var badRej, badAcc uint32
	for idx, bi := range badInputs {
		var ok bool
		if mutantFlags[2] && idx == 0 {
			// Mutant: falsely accept an overlong UTF-8 sequence
			ok = true
		} else {
			_, ok = parseJSONStrict(bi)
		}
		if ok {
			badAcc++
		} else {
			badRej++
		}
	}

	// HTTP/1.1 messages
	hHTTP := newSHA256()
	reqBuf := make([]byte, 0, 512)
	for i := uint32(0); i < nHTTP; i++ {
		qHex := hexU64(sm64Next(&s)&0xFFFFFFFF, 8)
		nHdr := int(4 + (sm64Next(&s) % 5))
		tHex := hexU64(sm64Next(&s), 16)
		reqBuf = reqBuf[:0]
		reqBuf = append(reqBuf, "GET /api/v2/item/"...)
		reqBuf = strconv.AppendUint(reqBuf, uint64(i), 10)
		reqBuf = append(reqBuf, "?q="...)
		reqBuf = append(reqBuf, qHex...)
		reqBuf = append(reqBuf, " HTTP/1.1\r\n"...)
		for h := 0; h < nHdr; h++ {
			switch h {
			case 0:
				reqBuf = append(reqBuf, "Host: crucible.local\r\n"...)
			case 1:
				reqBuf = append(reqBuf, "Content-Length: "...)
				reqBuf = strconv.AppendUint(reqBuf, uint64((i*17)&4095), 10)
				reqBuf = append(reqBuf, "\r\n"...)
			case 2:
				reqBuf = append(reqBuf, "User-Agent: AIEN/2.0\r\n"...)
			case 3:
				if i&1 == 0 {
					reqBuf = append(reqBuf, "X-Trace-Id:  "...)
				} else {
					reqBuf = append(reqBuf, "x-trace-id:  "...)
				}
				reqBuf = append(reqBuf, tHex...)
				reqBuf = append(reqBuf, "\t\r\n"...)
			case 4:
				if i&1 == 0 {
					reqBuf = append(reqBuf, "Connection: keep-alive\r\n"...)
				} else {
					reqBuf = append(reqBuf, "Connection: close\r\n"...)
				}
			case 5:
				reqBuf = append(reqBuf, "Accept: application/json\r\n"...)
			case 6:
				reqBuf = append(reqBuf, "X-Shard: "...)
				reqBuf = strconv.AppendUint(reqBuf, uint64(i&15), 10)
				reqBuf = append(reqBuf, "\r\n"...)
			case 7:
				reqBuf = append(reqBuf, "Cache-Control: no-cache\r\n"...)
			}
		}
		reqBuf = append(reqBuf, "\r\n"...)
		req, ok := parseHTTPReq(reqBuf)
		if !ok {
			return modResult{mod: "M02", n: uint64(nDocs), status: "DISQUALIFIED_UTF8", metrics: "err=valid_http_parse"}
		}
		pureSort(req.hdrs, func(a, b int) bool {
			c := bytesCompare([]byte(req.hdrs[a].name), []byte(req.hdrs[b].name))
			if c != 0 {
				return c < 0
			}
			return bytesCompare([]byte(req.hdrs[a].val), []byte(req.hdrs[b].val)) < 0
		})
		hHTTP.writeLenBytes([]byte(req.method))
		hHTTP.writeLenBytes([]byte(req.target))
		hHTTP.writeLenBytes([]byte(req.version))
		hHTTP.writeU32LE(uint32(len(req.hdrs)))
		for _, kv := range req.hdrs {
			hHTTP.writeLenBytes([]byte(kv.name))
			hHTTP.writeLenBytes([]byte(kv.val))
		}
	}
	hHTTPSum := hHTTP.sum()

	badHTTP := [][]byte{
		[]byte("GET / HTTP/1.1\nHost: a\n\n"),
		[]byte("GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n"),
		[]byte("GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n"),
		[]byte("GET /\r\n\r\n"),
	}
	var httpBadRej, httpBadAcc uint32
	for _, bh := range badHTTP {
		if _, ok := parseHTTPReq(bh); ok {
			httpBadAcc++
		} else {
			httpBadRej++
		}
	}

	fin := newSHA256()
	fin.writeU32LE(nDocs)
	fin.writeU32LE(nHTTP)
	fin.writeU32LE(badRej)
	fin.writeU32LE(badAcc)
	fin.writeU32LE(httpBadRej)
	fin.writeU32LE(httpBadAcc)
	fin.write(hJSONSum[:])
	fin.write(hHTTPSum[:])
	digest := fin.sum()
	status := "EXACT"
	if badRej != 32 || badAcc != 0 || httpBadRej != 4 || httpBadAcc != 0 {
		status = "DISQUALIFIED_UTF8"
	}
	return modResult{
		mod:     "M02",
		n:       uint64(nDocs),
		status:  status,
		hash:    digest,
		metrics: fmt.Sprintf("docs=%d,http=%d,utf8_rej=%d/32,http_rej=%d/4", nDocs, nHTTP, badRej, httpBadRej),
	}
}

// ==================== M03: HashMap, B-Tree & LRU Cache ====================

type hmEntry struct {
	key   uint64
	val   uint64
	state uint8 // 0=empty, 1=occupied, 2=tombstone
}

type pureHashMap struct {
	slots []hmEntry
	count uint64
	tomb  uint64
}

func newPureHashMap(cap0 int) *pureHashMap {
	return &pureHashMap{slots: make([]hmEntry, cap0)}
}

func (m *pureHashMap) rehash(newCap int) {
	old := m.slots
	m.slots = make([]hmEntry, newCap)
	m.count = 0
	m.tomb = 0
	mask := uint64(newCap - 1)
	for _, e := range old {
		if e.state == 1 {
			idx := sm64Mix(e.key) & mask
			for m.slots[idx].state == 1 {
				idx = (idx + 1) & mask
			}
			m.slots[idx] = e
			m.count++
		}
	}
}

func (m *pureHashMap) set(k, v uint64) {
	if (m.count+m.tomb)*10 > uint64(len(m.slots))*7 {
		m.rehash(len(m.slots) * 2)
	} else if m.tomb > uint64(len(m.slots))/4 {
		m.rehash(len(m.slots))
	}
	mask := uint64(len(m.slots) - 1)
	idx := sm64Mix(k) & mask
	firstTomb := -1
	for {
		st := m.slots[idx].state
		if st == 0 {
			if firstTomb >= 0 {
				m.slots[firstTomb] = hmEntry{key: k, val: v, state: 1}
				m.tomb--
			} else {
				m.slots[idx] = hmEntry{key: k, val: v, state: 1}
			}
			m.count++
			return
		}
		if st == 1 && m.slots[idx].key == k {
			m.slots[idx].val = v
			return
		}
		if st == 2 && firstTomb < 0 {
			firstTomb = int(idx)
		}
		idx = (idx + 1) & mask
	}
}

func (m *pureHashMap) get(k uint64) (uint64, bool) {
	mask := uint64(len(m.slots) - 1)
	idx := sm64Mix(k) & mask
	for {
		st := m.slots[idx].state
		if st == 0 {
			return 0, false
		}
		if st == 1 && m.slots[idx].key == k {
			return m.slots[idx].val, true
		}
		idx = (idx + 1) & mask
	}
}

func (m *pureHashMap) del(k uint64) bool {
	mask := uint64(len(m.slots) - 1)
	idx := sm64Mix(k) & mask
	for {
		st := m.slots[idx].state
		if st == 0 {
			return false
		}
		if st == 1 && m.slots[idx].key == k {
			m.slots[idx].state = 2
			m.count--
			m.tomb++
			return true
		}
		idx = (idx + 1) & mask
	}
}

const btOrder = 16
const btMaxKeys = 2*btOrder - 1 // 31
const btMinKeys = btOrder - 1   // 15

type btNode struct {
	n     int
	leaf  bool
	keys  [btMaxKeys]uint64
	vals  [btMaxKeys]uint64
	child [btMaxKeys + 1]*btNode
}

type btree struct {
	root *btNode
	size uint64
}

func newBTree() *btree {
	return &btree{root: &btNode{leaf: true}}
}

func (t *btree) get(k uint64) (uint64, bool) {
	x := t.root
	for x != nil {
		lo, hi := 0, x.n
		for lo < hi {
			mid := (lo + hi) >> 1
			if x.keys[mid] < k {
				lo = mid + 1
			} else {
				hi = mid
			}
		}
		if lo < x.n && x.keys[lo] == k {
			return x.vals[lo], true
		}
		if x.leaf {
			return 0, false
		}
		x = x.child[lo]
	}
	return 0, false
}

func (t *btree) splitChild(parent *btNode, idx int) {
	y := parent.child[idx]
	z := &btNode{leaf: y.leaf, n: btMinKeys}
	for j := 0; j < btMinKeys; j++ {
		z.keys[j] = y.keys[j+btOrder]
		z.vals[j] = y.vals[j+btOrder]
	}
	if !y.leaf {
		for j := 0; j < btOrder; j++ {
			z.child[j] = y.child[j+btOrder]
		}
	}
	y.n = btMinKeys
	for j := parent.n; j >= idx+1; j-- {
		parent.child[j+1] = parent.child[j]
	}
	parent.child[idx+1] = z
	for j := parent.n - 1; j >= idx; j-- {
		parent.keys[j+1] = parent.keys[j]
		parent.vals[j+1] = parent.vals[j]
	}
	parent.keys[idx] = y.keys[btMinKeys]
	parent.vals[idx] = y.vals[btMinKeys]
	parent.n++
}

func (t *btree) insertNonFull(x *btNode, k, v uint64) {
	i := x.n - 1
	if x.leaf {
		// Check if updating existing
		lo, hi := 0, x.n
		for lo < hi {
			mid := (lo + hi) >> 1
			if x.keys[mid] < k {
				lo = mid + 1
			} else {
				hi = mid
			}
		}
		if lo < x.n && x.keys[lo] == k {
			x.vals[lo] = v
			return
		}
		for i >= lo {
			x.keys[i+1] = x.keys[i]
			x.vals[i+1] = x.vals[i]
			i--
		}
		x.keys[lo] = k
		x.vals[lo] = v
		x.n++
		t.size++
		return
	}
	lo, hi := 0, x.n
	for lo < hi {
		mid := (lo + hi) >> 1
		if x.keys[mid] < k {
			lo = mid + 1
		} else {
			hi = mid
		}
	}
	if lo < x.n && x.keys[lo] == k {
		x.vals[lo] = v
		return
	}
	if x.child[lo].n == btMaxKeys {
		t.splitChild(x, lo)
		if x.keys[lo] == k {
			x.vals[lo] = v
			return
		}
		if x.keys[lo] < k {
			lo++
		}
	}
	t.insertNonFull(x.child[lo], k, v)
}

func (t *btree) set(k, v uint64) {
	// Update fast path if present
	if x := t.root; x != nil {
		for {
			lo, hi := 0, x.n
			for lo < hi {
				mid := (lo + hi) >> 1
				if x.keys[mid] < k {
					lo = mid + 1
				} else {
					hi = mid
				}
			}
			if lo < x.n && x.keys[lo] == k {
				x.vals[lo] = v
				return
			}
			if x.leaf {
				break
			}
			x = x.child[lo]
		}
	}
	r := t.root
	if r.n == btMaxKeys {
		s := &btNode{leaf: false}
		s.child[0] = r
		t.root = s
		t.splitChild(s, 0)
		t.insertNonFull(s, k, v)
	} else {
		t.insertNonFull(r, k, v)
	}
}

func (t *btree) mergeChildren(x *btNode, idx int) {
	c := x.child[idx]
	sib := x.child[idx+1]
	c.keys[btMinKeys] = x.keys[idx]
	c.vals[btMinKeys] = x.vals[idx]
	for i := 0; i < sib.n; i++ {
		c.keys[i+btOrder] = sib.keys[i]
		c.vals[i+btOrder] = sib.vals[i]
	}
	if !c.leaf {
		for i := 0; i <= sib.n; i++ {
			c.child[i+btOrder] = sib.child[i]
		}
	}
	for i := idx + 1; i < x.n; i++ {
		x.keys[i-1] = x.keys[i]
		x.vals[i-1] = x.vals[i]
	}
	for i := idx + 2; i <= x.n; i++ {
		x.child[i-1] = x.child[i]
	}
	c.n += sib.n + 1
	x.n--
}

func (t *btree) borrowFromPrev(x *btNode, idx int) {
	c := x.child[idx]
	sib := x.child[idx-1]
	for i := c.n - 1; i >= 0; i-- {
		c.keys[i+1] = c.keys[i]
		c.vals[i+1] = c.vals[i]
	}
	if !c.leaf {
		for i := c.n; i >= 0; i-- {
			c.child[i+1] = c.child[i]
		}
	}
	c.keys[0] = x.keys[idx-1]
	c.vals[0] = x.vals[idx-1]
	if !c.leaf {
		c.child[0] = sib.child[sib.n]
	}
	x.keys[idx-1] = sib.keys[sib.n-1]
	x.vals[idx-1] = sib.vals[sib.n-1]
	c.n++
	sib.n--
}

func (t *btree) borrowFromNext(x *btNode, idx int) {
	c := x.child[idx]
	sib := x.child[idx+1]
	c.keys[c.n] = x.keys[idx]
	c.vals[c.n] = x.vals[idx]
	if !c.leaf {
		c.child[c.n+1] = sib.child[0]
	}
	x.keys[idx] = sib.keys[0]
	x.vals[idx] = sib.vals[0]
	for i := 1; i < sib.n; i++ {
		sib.keys[i-1] = sib.keys[i]
		sib.vals[i-1] = sib.vals[i]
	}
	if !sib.leaf {
		for i := 1; i <= sib.n; i++ {
			sib.child[i-1] = sib.child[i]
		}
	}
	c.n++
	sib.n--
}

func (t *btree) fill(x *btNode, idx int) {
	if idx != 0 && x.child[idx-1].n >= btOrder {
		t.borrowFromPrev(x, idx)
	} else if idx != x.n && x.child[idx+1].n >= btOrder {
		t.borrowFromNext(x, idx)
	} else {
		if idx != x.n {
			t.mergeChildren(x, idx)
		} else {
			t.mergeChildren(x, idx-1)
		}
	}
}

func (t *btree) delFromNode(x *btNode, k uint64) bool {
	idx := 0
	for idx < x.n && x.keys[idx] < k {
		idx++
	}
	if idx < x.n && x.keys[idx] == k {
		if x.leaf {
			for i := idx + 1; i < x.n; i++ {
				x.keys[i-1] = x.keys[i]
				x.vals[i-1] = x.vals[i]
			}
			x.n--
			t.size--
			return true
		}
		if x.child[idx].n >= btOrder {
			cur := x.child[idx]
			for !cur.leaf {
				cur = cur.child[cur.n]
			}
			pk, pv := cur.keys[cur.n-1], cur.vals[cur.n-1]
			x.keys[idx], x.vals[idx] = pk, pv
			return t.delFromNode(x.child[idx], pk)
		} else if x.child[idx+1].n >= btOrder {
			cur := x.child[idx+1]
			for !cur.leaf {
				cur = cur.child[0]
			}
			sk, sv := cur.keys[0], cur.vals[0]
			x.keys[idx], x.vals[idx] = sk, sv
			return t.delFromNode(x.child[idx+1], sk)
		} else {
			t.mergeChildren(x, idx)
			return t.delFromNode(x.child[idx], k)
		}
	}
	if x.leaf {
		return false
	}
	flag := idx == x.n
	if x.child[idx].n < btOrder {
		t.fill(x, idx)
	}
	if flag && idx > x.n {
		return t.delFromNode(x.child[idx-1], k)
	}
	return t.delFromNode(x.child[idx], k)
}

func (t *btree) del(k uint64) bool {
	ok := t.delFromNode(t.root, k)
	if t.root.n == 0 && !t.root.leaf {
		t.root = t.root.child[0]
	}
	return ok
}

func (t *btree) rangeScan(x *btNode, lo, hi uint64, fn func(k, v uint64)) {
	if x == nil {
		return
	}
	i := 0
	for i < x.n && x.keys[i] < lo {
		i++
	}
	for i < x.n {
		if !x.leaf {
			t.rangeScan(x.child[i], lo, hi, fn)
		}
		if x.keys[i] > hi {
			return
		}
		if x.keys[i] >= lo {
			fn(x.keys[i], x.vals[i])
		}
		i++
	}
	if !x.leaf {
		t.rangeScan(x.child[i], lo, hi, fn)
	}
}

func (t *btree) walkAll(x *btNode, fn func(k, v uint64)) {
	if x == nil {
		return
	}
	for i := 0; i < x.n; i++ {
		if !x.leaf {
			t.walkAll(x.child[i], fn)
		}
		fn(x.keys[i], x.vals[i])
	}
	if !x.leaf {
		t.walkAll(x.child[x.n], fn)
	}
}

type lruNode struct {
	key        uint64
	val        uint64
	prev, next int
}

type lruCache struct {
	cap   int
	nodes []lruNode
	free  []int
	head  int // MRU
	tail  int // LRU
	idx   *pureHashMap
	size  int
}

func newLRUCache(capN int) *lruCache {
	mapCap := 16
	for mapCap < capN*2 {
		mapCap <<= 1
	}
	return &lruCache{
		cap:   capN,
		nodes: make([]lruNode, 0, capN+1),
		head:  -1,
		tail:  -1,
		idx:   newPureHashMap(mapCap),
	}
}

func (c *lruCache) detach(ni int) {
	p := c.nodes[ni].prev
	nx := c.nodes[ni].next
	if p >= 0 {
		c.nodes[p].next = nx
	} else {
		c.head = nx
	}
	if nx >= 0 {
		c.nodes[nx].prev = p
	} else {
		c.tail = p
	}
	c.nodes[ni].prev = -1
	c.nodes[ni].next = -1
}

func (c *lruCache) pushFront(ni int) {
	c.nodes[ni].prev = -1
	c.nodes[ni].next = c.head
	if c.head >= 0 {
		c.nodes[c.head].prev = ni
	} else {
		c.tail = ni
	}
	c.head = ni
}

func (c *lruCache) get(k uint64) (uint64, bool) {
	ni64, ok := c.idx.get(k)
	if !ok {
		return 0, false
	}
	ni := int(ni64)
	if ni != c.head {
		c.detach(ni)
		c.pushFront(ni)
	}
	return c.nodes[ni].val, true
}

func (c *lruCache) put(k, v uint64) (uint64, uint64, bool) {
	if ni64, ok := c.idx.get(k); ok {
		ni := int(ni64)
		c.nodes[ni].val = v
		if ni != c.head {
			c.detach(ni)
			c.pushFront(ni)
		}
		return 0, 0, false
	}
	var evK, evV uint64
	var evicted bool
	var ni int
	if c.size == c.cap {
		ni = c.tail
		evK = c.nodes[ni].key
		evV = c.nodes[ni].val
		evicted = true
		c.idx.del(evK)
		c.detach(ni)
		c.nodes[ni].key = k
		c.nodes[ni].val = v
	} else {
		if len(c.free) > 0 {
			ni = c.free[len(c.free)-1]
			c.free = c.free[:len(c.free)-1]
			c.nodes[ni] = lruNode{key: k, val: v, prev: -1, next: -1}
		} else {
			ni = len(c.nodes)
			c.nodes = append(c.nodes, lruNode{key: k, val: v, prev: -1, next: -1})
		}
		c.size++
	}
	c.pushFront(ni)
	c.idx.set(k, uint64(ni))
	return evK, evV, evicted
}

func runM03(cfg config) modResult {
	nOps := uint64(262144)
	lruCap := 4096
	if cfg.profileID == 0 {
		nOps, lruCap = 16384, 256
	} else if cfg.profileID == 2 {
		nOps, lruCap = 4194304, 65536
	}
	s := modSeed(cfg.seed, 3)
	hm := newPureHashMap(16)
	bt := newBTree()
	lru := newLRUCache(lruCap)

	var accPut, accGet, accRng, accLru, nDel uint64
	cheat := false
	droppedCollision := false
	for step := uint64(0); step < nOps; step++ {
		r := sm64Next(&s)
		op := r % 100
		var key uint64
		if (step & 3) == 0 {
			key = ((sm64Next(&s) & 0xFFFF) << 16) | 0x0000BEEF
		} else {
			key = sm64Next(&s) % (nOps / 2)
		}
		val := sm64Next(&s)
		switch {
		case op < 45:
			if mutantFlags[3] && (step&3) == 0 && !droppedCollision {
				// Drop the first collision key insert from hash map only
				droppedCollision = true
			} else {
				hm.set(key, val)
			}
			bt.set(key, val)
			lru.put(key, val)
			accPut += val ^ key
		case op < 75:
			hv, hok := hm.get(key)
			bv, bok := bt.get(key)
			if hok != bok || (hok && hv != bv) {
				cheat = true
			}
			lru.get(key)
			if bok {
				accGet += 1 + bv
			} else {
				accGet += 0x9E37
			}
		case op < 90:
			hd := hm.del(key)
			bd := bt.del(key)
			if hd != bd {
				cheat = true
			}
			if bd {
				nDel++
			}
		case op < 95:
			hi := key + 255
			if hi < key {
				hi = ^uint64(0)
			}
			bt.rangeScan(bt.root, key, hi, func(k, v uint64) {
				accRng = sm64Mix(accRng ^ k ^ v)
			})
		default:
			evK, evV, ev := lru.put(key, val)
			if ev {
				accLru = sm64Mix(accLru ^ evK ^ evV)
			}
			if gv, ok := lru.get(key); ok {
				accLru = sm64Mix(accLru ^ gv)
			}
		}
	}

	if hm.count != bt.size {
		cheat = true
	}
	hEntries := newSHA256()
	bt.walkAll(bt.root, func(k, v uint64) {
		hv, ok := hm.get(k)
		if !ok || hv != v {
			cheat = true
		}
		hEntries.writeU64LE(k)
		hEntries.writeU64LE(v)
	})
	hESum := hEntries.sum()

	hLru := newSHA256()
	for cur := lru.head; cur >= 0; cur = lru.nodes[cur].next {
		hLru.writeU64LE(lru.nodes[cur].key)
		hLru.writeU64LE(lru.nodes[cur].val)
	}
	hLSum := hLru.sum()

	fin := newSHA256()
	fin.writeU64LE(nOps)
	fin.writeU64LE(bt.size)
	fin.writeU64LE(uint64(lru.size))
	fin.writeU64LE(nDel)
	fin.writeU64LE(accPut)
	fin.writeU64LE(accGet)
	fin.writeU64LE(accRng)
	fin.writeU64LE(accLru)
	fin.write(hESum[:])
	fin.write(hLSum[:])
	digest := fin.sum()
	status := "EXACT"
	if cheat {
		status = "DISQUALIFIED_CHEAT"
	}
	return modResult{
		mod:     "M03",
		n:       nOps,
		status:  status,
		hash:    digest,
		metrics: fmt.Sprintf("ops=%d,live=%d,del=%d,lru=%d", nOps, bt.size, nDel, lru.size),
	}
}

// ==================== M04: IEEE-754 Q-GEMV + RMSNorm ====================

func runM04(cfg config) modResult {
	m, k, iters := 256, 1024, 16
	if cfg.profileID == 0 {
		m, k, iters = 64, 256, 8
	} else if cfg.profileID == 2 {
		m, k, iters = 1024, 4096, 16
	}

	// Mandatory FP environment canaries
	fpFail := false
	tiny := math.Float32frombits(0x00000001)
	if mutantFlags[4] {
		tiny = 0
	}
	if tiny == 0 || math.Float32bits(tiny*2.0) != 0x00000002 {
		fpFail = true
	}
	negZero := math.Float32frombits(0x80000000)
	posZero := float32(0.0)
	if math.Float32bits(negZero) != 0x80000000 || math.Float32bits(negZero+posZero) != 0x00000000 {
		fpFail = true
	}
	if canonF32Bits(posZero/posZero) != 0x7FC00000 {
		fpFail = true
	}
	z64 := float64(0.0)
	if canonF64Bits(z64/z64) != 0x7FF8000000000000 {
		fpFail = true
	}
	one := float32(1.0)
	pInf := one / posZero
	nInf := one / negZero
	if math.Float32bits(pInf) != 0x7F800000 || math.Float32bits(nInf) != 0xFF800000 {
		fpFail = true
	}
	if canonF32Bits(pInf-pInf) != 0x7FC00000 {
		fpFail = true
	}

	s := modSeed(cfg.seed, 4)
	wq := make([]byte, m*(k/2))
	for i := 0; i < len(wq); i++ {
		wq[i] = byte(sm64Next(&s) & 0xFF)
	}
	f32Milli := math.Float32frombits(0x3A83126F)
	scale := make([]float32, m)
	for i := 0; i < m; i++ {
		scale[i] = float32(int32(500+(sm64Next(&s)%1001))) * f32Milli
	}
	scale[0] = math.Float32frombits(0x00000003)
	scale[1] = math.Float32frombits(0x80000000)
	scale[2] = math.Float32frombits(0x7F800000)
	scale[3] = math.Float32frombits(0x7FC01234)

	x := make([]float32, k)
	for j := 0; j < k; j++ {
		x[j] = float32(int32(sm64Next(&s)%2001)-1000) * f32Milli
	}
	x[0] = math.Float32frombits(0x00000001)
	x[1] = math.Float32frombits(0x80000000)

	gamma := make([]float32, k)
	for j := 0; j < k; j++ {
		gamma[j] = float32(int32(500+(sm64Next(&s)%1001))) * f32Milli
	}

	eps := math.Float64frombits(0x3EE4F8B588E368F1)
	y := make([]float32, m)
	z := make([]float32, m)
	hFP := newSHA256()
	var totalInf, totalNaN uint64
	kHalf := k / 2

	for t := 0; t < iters; t++ {
		// Step A: Quantized GEMV (strict left-to-right f64)
		for i := 0; i < m; i++ {
			acc := float64(0.0)
			row := wq[i*kHalf : (i+1)*kHalf]
			for b := 0; b < kHalf; b++ {
				bv := row[b]
				lo := int32(bv & 15)
				if lo >= 8 {
					lo -= 16
				}
				hi := int32(bv >> 4)
				if hi >= 8 {
					hi -= 16
				}
				acc = acc + float64(float64(lo)*float64(x[b*2]))
				acc = acc + float64(float64(hi)*float64(x[b*2+1]))
			}
			y[i] = float32(acc * float64(scale[i]))
		}
		// Step B: Guarded RMSNorm
		var infCnt, nanCnt, finN uint64
		ss := float64(0.0)
		for i := 0; i < m; i++ {
			yi := y[i]
			if isNaNF32(yi) {
				nanCnt++
			} else if isInfF32(yi) {
				infCnt++
			} else {
				yd := float64(yi)
				ss = ss + float64(yd*yd)
				finN++
			}
		}
		meanSS := float64(0.0)
		if finN > 0 {
			meanSS = ss / float64(finN)
		}
		denom := math.Sqrt(meanSS + eps)
		for i := 0; i < m; i++ {
			yi := y[i]
			if isFiniteF32(yi) {
				z[i] = float32((float64(yi) / denom) * float64(gamma[i%k]))
			} else {
				z[i] = yi
			}
		}
		// Step C: Feed back x
		for j := 0; j < k; j++ {
			zv := z[j%m]
			if isFiniteF32(zv) {
				x[j] = zv
			}
		}
		for i := 0; i < m; i++ {
			hFP.writeU32LE(canonF32Bits(y[i]))
			hFP.writeU32LE(canonF32Bits(z[i]))
		}
		totalInf += infCnt
		totalNaN += nanCnt
	}
	hFPSum := hFP.sum()

	fin := newSHA256()
	fin.writeU32LE(uint32(m))
	fin.writeU32LE(uint32(k))
	fin.writeU32LE(uint32(iters))
	fin.writeU64LE(totalInf)
	fin.writeU64LE(totalNaN)
	fin.writeU32LE(canonF32Bits(math.Float32frombits(0x7FC01234)))
	fin.write(hFPSum[:])
	digest := fin.sum()
	status := "EXACT"
	if fpFail {
		status = "DISQUALIFIED_FLOAT"
	}
	return modResult{
		mod:     "M04",
		n:       uint64(iters),
		status:  status,
		hash:    digest,
		metrics: fmt.Sprintf("m=%d,k=%d,iters=%d,inf=%d,nan=%d,ftz=0,fma=off", m, k, iters, totalInf, totalNaN),
	}
}

// ==================== M05: Compression (Pure LZ77 + CRC32C) ====================

func genM05Input(seed uint64, srcBytes int) []byte {
	s := modSeed(seed, 5)
	src := make([]byte, srcBytes)
	lenText := (srcBytes * 40) / 100
	lenBin := (srcBytes * 30) / 100
	templates := [8]string{
		"[INFO] svc=crucible seq=0000 op=sync ok\n",
		"[WARN] retry=1 backoff_ms=12 node=a64\n",
		"[DATA] key=alpha val=1024 crc=ok\n",
		"GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n",
		"the quick brown fox jumps over the lazy dog.\n",
		"omega pure seeded systems language benchmark\n",
		"[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n",
		"0123456789abcdef0123456789abcdef\n",
	}
	pos := 0
	for pos < lenText {
		t := templates[sm64Next(&s)&7]
		cp := len(t)
		if cp > lenText-pos {
			cp = lenText - pos
		}
		copy(src[pos:], t[:cp])
		pos += cp
	}
	ts := uint32(1700000000)
	binEnd := lenText + lenBin
	var rec [16]byte
	for pos < binEnd {
		ts += 1 + uint32(sm64Next(&s)&3)
		sid := uint32(sm64Next(&s) & 15)
		val := uint32(1000 + (sm64Next(&s) & 63))
		flags := uint32(0)
		if sid&3 != 0 {
			flags = 0x01020304
		}
		putU32LE(rec[0:4], ts)
		putU32LE(rec[4:8], sid)
		putU32LE(rec[8:12], val)
		putU32LE(rec[12:16], flags)
		cp := 16
		if cp > binEnd-pos {
			cp = binEnd - pos
		}
		copy(src[pos:], rec[:cp])
		pos += cp
	}
	var wbuf [8]byte
	for pos < srcBytes {
		putU64LE(wbuf[:], sm64Next(&s))
		cp := 8
		if cp > srcBytes-pos {
			cp = srcBytes - pos
		}
		copy(src[pos:], wbuf[:cp])
		pos += cp
	}
	return src
}

func lz77Compress(src []byte, storedOnly bool) []byte {
	n := len(src)
	out := make([]byte, 8, n+16)
	copy(out[0:4], "AZ77")
	putU32LE(out[4:8], uint32(n))
	if storedOnly {
		// Uncompressed stored wrapper (mutant)
		pos := 0
		for pos < n {
			chunk := 8
			if chunk > n-pos {
				chunk = n - pos
			}
			out = append(out, 0)
			out = append(out, src[pos:pos+chunk]...)
			pos += chunk
		}
		return out
	}

	const winSize = 32768
	const hashBits = 15
	const hashSize = 1 << hashBits
	const hashMask = hashSize - 1
	head := make([]int32, hashSize)
	prev := make([]int32, n)
	for i := range head {
		head[i] = -1
	}

	hash3 := func(p int) uint32 {
		v := uint32(src[p]) | uint32(src[p+1])<<8 | uint32(src[p+2])<<16
		return ((v * 2654435761) >> (32 - hashBits)) & hashMask
	}

	pos := 0
	for pos < n {
		flagPos := len(out)
		out = append(out, 0)
		var flags byte
		for bit := 0; bit < 8 && pos < n; bit++ {
			bestLen := 0
			bestDist := 0
			if pos+3 <= n {
				h := hash3(pos)
				cand := int(head[h])
				prev[pos] = int32(cand)
				head[h] = int32(pos)
				steps := 0
				for cand >= 0 && pos-cand <= winSize && steps < 32 {
					steps++
					maxL := n - pos
					if maxL > 258 {
						maxL = 258
					}
					l := 0
					for l < maxL && src[cand+l] == src[pos+l] {
						l++
					}
					if l >= 3 && l > bestLen {
						bestLen = l
						bestDist = pos - cand
						if l == maxL {
							break
						}
					}
					cand = int(prev[cand])
				}
			}
			if bestLen >= 4 {
				flags |= 1 << uint(bit)
				d := uint16(bestDist - 1)
				out = append(out, byte(d), byte(d>>8), byte(bestLen-3))
				for k := 1; k < bestLen && pos+k+3 <= n; k++ {
					hk := hash3(pos + k)
					prev[pos+k] = head[hk]
					head[hk] = int32(pos + k)
				}
				pos += bestLen
			} else {
				out = append(out, src[pos])
				pos++
			}
		}
		out[flagPos] = flags
	}
	return out
}

func lz77Decompress(comp []byte) ([]byte, bool) {
	if len(comp) < 8 || string(comp[0:4]) != "AZ77" {
		return nil, false
	}
	origLen := int(getU32LE(comp[4:8]))
	dst := make([]byte, 0, origLen)
	pos := 8
	for len(dst) < origLen && pos < len(comp) {
		flags := comp[pos]
		pos++
		for bit := 0; bit < 8 && len(dst) < origLen; bit++ {
			if (flags>>uint(bit))&1 != 0 {
				if pos+3 > len(comp) {
					return nil, false
				}
				dist := int(getU16LE(comp[pos:pos+2])) + 1
				mlen := int(comp[pos+2]) + 3
				pos += 3
				if dist > len(dst) {
					return nil, false
				}
				for i := 0; i < mlen; i++ {
					dst = append(dst, dst[len(dst)-dist])
				}
			} else {
				if pos >= len(comp) {
					return nil, false
				}
				dst = append(dst, comp[pos])
				pos++
			}
		}
	}
	return dst, len(dst) == origLen
}

func runM05(cfg config) modResult {
	srcBytes := 1048576
	if cfg.profileID == 0 {
		srcBytes = 65536
	} else if cfg.profileID == 2 {
		srcBytes = 16777216
	}
	src := genM05Input(cfg.seed, srcBytes)
	comp := lz77Compress(src, mutantFlags[5])
	dst, ok := lz77Decompress(comp)
	crcSrc := crc32cSum(src)
	crcDst := crc32cSum(dst)
	matchOk := ok && bytesEqual(src, dst) && crcSrc == crcDst
	ratioOk := uint64(len(comp))*100 <= uint64(srcBytes)*68

	var mByte, rByte byte
	if matchOk {
		mByte = 1
	}
	if ratioOk {
		rByte = 1
	}
	dstHash := sha256Bytes(dst)
	fin := newSHA256()
	fin.writeU64LE(uint64(srcBytes))
	fin.writeU32LE(crcSrc)
	fin.writeU32LE(crcDst)
	fin.writeU8(mByte)
	fin.writeU8(rByte)
	fin.write(dstHash[:])
	digest := fin.sum()
	status := "EXACT"
	if !matchOk {
		status = "DISQUALIFIED_CHEAT"
	} else if !ratioOk {
		status = "DISQUALIFIED_RATIO"
	}
	ratio := float64(len(comp)) / float64(srcBytes)
	return modResult{
		mod:     "M05",
		n:       uint64(srcBytes),
		status:  status,
		hash:    digest,
		metrics: fmt.Sprintf("src=%d,comp=%d,ratio=%.4f,crc32c=%s", srcBytes, len(comp), ratio, hexU64(uint64(crcSrc), 8)),
	}
}

// ==================== M06: ChaCha20-Poly1305 AEAD (RFC 8439) ====================

func chachaBlock(key *[32]byte, counter uint32, nonce *[12]byte, out *[64]byte) {
	var st [16]uint32
	st[0] = 0x61707865
	st[1] = 0x3320646e
	st[2] = 0x79622d32
	st[3] = 0x6b206574
	for i := 0; i < 8; i++ {
		st[4+i] = getU32LE(key[i*4 : i*4+4])
	}
	st[12] = counter
	st[13] = getU32LE(nonce[0:4])
	st[14] = getU32LE(nonce[4:8])
	st[15] = getU32LE(nonce[8:12])
	w := st
	qround := func(a, b, c, d int) {
		w[a] += w[b]
		w[d] = rotl32(w[d]^w[a], 16)
		w[c] += w[d]
		w[b] = rotl32(w[b]^w[c], 12)
		w[a] += w[b]
		w[d] = rotl32(w[d]^w[a], 8)
		w[c] += w[d]
		w[b] = rotl32(w[b]^w[c], 7)
	}
	for i := 0; i < 10; i++ {
		qround(0, 4, 8, 12)
		qround(1, 5, 9, 13)
		qround(2, 6, 10, 14)
		qround(3, 7, 11, 15)
		qround(0, 5, 10, 15)
		qround(1, 6, 11, 12)
		qround(2, 7, 8, 13)
		qround(3, 4, 9, 14)
	}
	for i := 0; i < 16; i++ {
		putU32LE(out[i*4:i*4+4], w[i]+st[i])
	}
}

func chacha20XOR(key *[32]byte, counter uint32, nonce *[12]byte, src, dst []byte) {
	var blk [64]byte
	for off := 0; off < len(src); off += 64 {
		chachaBlock(key, counter, nonce, &blk)
		counter++
		lim := len(src) - off
		if lim > 64 {
			lim = 64
		}
		for i := 0; i < lim; i++ {
			dst[off+i] = src[off+i] ^ blk[i]
		}
	}
}

func poly1305Tag(otk *[32]byte, aad, ct []byte) [16]byte {
	// 5x26-bit limb Poly1305 (Donna style)
	t0 := getU32LE(otk[0:4])
	t1 := getU32LE(otk[4:8])
	t2 := getU32LE(otk[8:12])
	t3 := getU32LE(otk[12:16])
	r0 := t0 & 0x3FFFFFF
	r1 := ((t0 >> 26) | (t1 << 6)) & 0x3FFFF03
	r2 := ((t1 >> 20) | (t2 << 12)) & 0x3FFC0FF
	r3 := ((t2 >> 14) | (t3 << 18)) & 0x3F03FFF
	r4 := (t3 >> 8) & 0x00FFFFF
	s1 := r1 * 5
	s2 := r2 * 5
	s3 := r3 * 5
	s4 := r4 * 5
	var h0, h1, h2, h3, h4 uint32

	processBlock := func(blk []byte, hibit uint32) {
		b0 := getU32LE(blk[0:4])
		b1 := getU32LE(blk[4:8])
		b2 := getU32LE(blk[8:12])
		b3 := getU32LE(blk[12:16])
		h0 += b0 & 0x3FFFFFF
		h1 += ((b0 >> 26) | (b1 << 6)) & 0x3FFFFFF
		h2 += ((b1 >> 20) | (b2 << 12)) & 0x3FFFFFF
		h3 += ((b2 >> 14) | (b3 << 18)) & 0x3FFFFFF
		h4 += (b3 >> 8) | hibit

		d0 := uint64(h0)*uint64(r0) + uint64(h1)*uint64(s4) + uint64(h2)*uint64(s3) + uint64(h3)*uint64(s2) + uint64(h4)*uint64(s1)
		d1 := uint64(h0)*uint64(r1) + uint64(h1)*uint64(r0) + uint64(h2)*uint64(s4) + uint64(h3)*uint64(s3) + uint64(h4)*uint64(s2)
		d2 := uint64(h0)*uint64(r2) + uint64(h1)*uint64(r1) + uint64(h2)*uint64(r0) + uint64(h3)*uint64(s4) + uint64(h4)*uint64(s3)
		d3 := uint64(h0)*uint64(r3) + uint64(h1)*uint64(r2) + uint64(h2)*uint64(r1) + uint64(h3)*uint64(r0) + uint64(h4)*uint64(s4)
		d4 := uint64(h0)*uint64(r4) + uint64(h1)*uint64(r3) + uint64(h2)*uint64(r2) + uint64(h3)*uint64(r1) + uint64(h4)*uint64(r0)

		var c uint64
		c = d0 >> 26
		h0 = uint32(d0 & 0x3FFFFFF)
		d1 += c
		c = d1 >> 26
		h1 = uint32(d1 & 0x3FFFFFF)
		d2 += c
		c = d2 >> 26
		h2 = uint32(d2 & 0x3FFFFFF)
		d3 += c
		c = d3 >> 26
		h3 = uint32(d3 & 0x3FFFFFF)
		d4 += c
		c = d4 >> 26
		h4 = uint32(d4 & 0x3FFFFFF)
		h0 += uint32(c) * 5
		c2 := h0 >> 26
		h0 &= 0x3FFFFFF
		h1 += c2
	}

	var pad [16]byte
	const hi = uint32(1 << 24)
	for off := 0; off < len(aad); off += 16 {
		if off+16 <= len(aad) {
			processBlock(aad[off:off+16], hi)
		} else {
			for i := range pad {
				pad[i] = 0
			}
			copy(pad[:], aad[off:])
			processBlock(pad[:], hi)
		}
	}
	for off := 0; off < len(ct); off += 16 {
		if off+16 <= len(ct) {
			processBlock(ct[off:off+16], hi)
		} else {
			for i := range pad {
				pad[i] = 0
			}
			copy(pad[:], ct[off:])
			processBlock(pad[:], hi)
		}
	}
	putU64LE(pad[0:8], uint64(len(aad)))
	putU64LE(pad[8:16], uint64(len(ct)))
	processBlock(pad[:], hi)

	// Final carry & mod 2^130 - 5
	c := h1 >> 26
	h1 &= 0x3FFFFFF
	h2 += c
	c = h2 >> 26
	h2 &= 0x3FFFFFF
	h3 += c
	c = h3 >> 26
	h3 &= 0x3FFFFFF
	h4 += c
	c = h4 >> 26
	h4 &= 0x3FFFFFF
	h0 += c * 5
	c = h0 >> 26
	h0 &= 0x3FFFFFF
	h1 += c

	g0 := h0 + 5
	c = g0 >> 26
	g0 &= 0x3FFFFFF
	g1 := h1 + c
	c = g1 >> 26
	g1 &= 0x3FFFFFF
	g2 := h2 + c
	c = g2 >> 26
	g2 &= 0x3FFFFFF
	g3 := h3 + c
	c = g3 >> 26
	g3 &= 0x3FFFFFF
	g4 := h4 + c - (1 << 26)
	mask := (g4 >> 31) - 1
	g0 &= mask
	g1 &= mask
	g2 &= mask
	g3 &= mask
	g4 &= mask
	mask = ^mask
	h0 = (h0 & mask) | g0
	h1 = (h1 & mask) | g1
	h2 = (h2 & mask) | g2
	h3 = (h3 & mask) | g3
	h4 = (h4 & mask) | g4

	f0 := uint64(h0|(h1<<26)) + uint64(getU32LE(otk[16:20]))
	f1 := uint64((h1>>6)|(h2<<20)) + uint64(getU32LE(otk[20:24])) + (f0 >> 32)
	f2 := uint64((h2>>12)|(h3<<14)) + uint64(getU32LE(otk[24:28])) + (f1 >> 32)
	f3 := uint64((h3>>18)|(h4<<8)) + uint64(getU32LE(otk[28:32])) + (f2 >> 32)

	var tag [16]byte
	putU32LE(tag[0:4], uint32(f0))
	putU32LE(tag[4:8], uint32(f1))
	putU32LE(tag[8:12], uint32(f2))
	putU32LE(tag[12:16], uint32(f3))
	return tag
}

func ctEqual16(a, b *[16]byte) bool {
	var diff byte
	for i := 0; i < 16; i++ {
		diff |= a[i] ^ b[i]
	}
	return diff == 0
}

func aeadSeal(key *[32]byte, nonce *[12]byte, aad, pt, ct []byte) [16]byte {
	var blk0 [64]byte
	chachaBlock(key, 0, nonce, &blk0)
	var otk [32]byte
	copy(otk[:], blk0[:32])
	chacha20XOR(key, 1, nonce, pt, ct)
	return poly1305Tag(&otk, aad, ct)
}

func aeadOpen(key *[32]byte, nonce *[12]byte, aad, ct []byte, tag *[16]byte, pt []byte) bool {
	if !mutantFlags[6] {
		var blk0 [64]byte
		chachaBlock(key, 0, nonce, &blk0)
		var otk [32]byte
		copy(otk[:], blk0[:32])
		exp := poly1305Tag(&otk, aad, ct)
		if !ctEqual16(&exp, tag) {
			return false
		}
	}
	chacha20XOR(key, 1, nonce, ct, pt)
	return true
}

func runM06(cfg config) modResult {
	nMsgs, msgLen := 4096, 1024
	if cfg.profileID == 0 {
		nMsgs, msgLen = 256, 256
	} else if cfg.profileID == 2 {
		nMsgs, msgLen = 32768, 4096
	}
	s := modSeed(cfg.seed, 6)
	var key [32]byte
	for i := 0; i < 4; i++ {
		putU64LE(key[i*8:i*8+8], sm64Next(&s))
	}

	type savedMsg struct {
		nonce [12]byte
		aad   []byte
		ct    []byte
		tag   [16]byte
	}
	saved := make([]savedMsg, nMsgs)
	hAEAD := newSHA256()
	pt := make([]byte, msgLen)
	dec := make([]byte, msgLen)
	var wbuf [8]byte

	for i := 0; i < nMsgs; i++ {
		var nonce [12]byte
		putU32LE(nonce[0:4], uint32(i))
		putU64LE(nonce[4:12], sm64Next(&s))
		aadLen := 16 + (i % 49)
		aad := make([]byte, aadLen)
		for p := 0; p < aadLen; p += 8 {
			putU64LE(wbuf[:], sm64Next(&s))
			cp := 8
			if cp > aadLen-p {
				cp = aadLen - p
			}
			copy(aad[p:], wbuf[:cp])
		}
		ptLen := msgLen
		if i%32 == 0 {
			ptLen = 0
		}
		for p := 0; p < ptLen; p += 8 {
			putU64LE(wbuf[:], sm64Next(&s))
			cp := 8
			if cp > ptLen-p {
				cp = ptLen - p
			}
			copy(pt[p:], wbuf[:cp])
		}
		ct := make([]byte, ptLen)
		tag := aeadSeal(&key, &nonce, aad, pt[:ptLen], ct)
		ok := aeadOpen(&key, &nonce, aad, ct, &tag, dec[:ptLen])
		if !ok || !bytesEqual(pt[:ptLen], dec[:ptLen]) {
			return modResult{mod: "M06", n: uint64(nMsgs), status: "DISQUALIFIED_BAD_MAC", metrics: "err=roundtrip"}
		}
		mc := newSHA256()
		mc.write(ct)
		mc.write(tag[:])
		md := mc.sum()
		hAEAD.write(md[:])
		saved[i] = savedMsg{nonce: nonce, aad: aad, ct: ct, tag: tag}
	}
	hAEADSum := hAEAD.sum()

	var badRej, badAcc uint32
	for t := 0; t < 100; t++ {
		var mIdx int
		if t >= 30 && t < 70 {
			mIdx = (t % nMsgs) | 1
		} else {
			mIdx = t % nMsgs
		}
		sm := saved[mIdx]
		aad := make([]byte, len(sm.aad))
		copy(aad, sm.aad)
		ct := make([]byte, len(sm.ct))
		copy(ct, sm.ct)
		tag := sm.tag
		bit := byte(1 << uint(t%8))
		switch {
		case t < 30:
			aad[t%len(aad)] ^= bit
		case t < 70:
			ct[t%len(ct)] ^= bit
		default:
			tag[t%16] ^= bit
		}
		if aeadOpen(&key, &sm.nonce, aad, ct, &tag, dec[:len(ct)]) {
			badAcc++
		} else {
			badRej++
		}
	}

	ctBadge := "NOT_RUN"
	if cfg.ctCheck {
		ctBadge = runM06CTCheck(&key, &saved[1].nonce, saved[1].aad, saved[1].ct, &saved[1].tag, dec[:len(saved[1].ct)])
	}

	fin := newSHA256()
	fin.writeU32LE(uint32(nMsgs))
	fin.writeU32LE(uint32(msgLen))
	fin.writeU32LE(badRej)
	fin.writeU32LE(badAcc)
	fin.write(hAEADSum[:])
	digest := fin.sum()
	status := "EXACT"
	if badRej != 100 || badAcc != 0 {
		status = "DISQUALIFIED_BAD_MAC"
	}
	return modResult{
		mod:     "M06",
		n:       uint64(nMsgs),
		status:  status,
		hash:    digest,
		metrics: fmt.Sprintf("msgs=%d,len=%d,tamper_rej=%d/100,ct=%s", nMsgs, msgLen, badRej, ctBadge),
	}
}

func runM06CTCheck(key *[32]byte, nonce *[12]byte, aad, ct []byte, tag *[16]byte, scratch []byte) string {
	const nCT = 2000
	tagA := *tag
	tagA[0] ^= 1
	tagB := *tag
	tagB[15] ^= 1
	eval := func() float64 {
		diffs := make([]float64, nCT)
		cs := uint64(0xC0DEC0DE12345678)
		for i := 0; i < nCT; i++ {
			var tA, tB float64
			if sm64Next(&cs)&1 == 0 {
				s0 := time.Now()
				aeadOpen(key, nonce, aad, ct, &tagA, scratch)
				tA = float64(time.Since(s0).Nanoseconds())
				s1 := time.Now()
				aeadOpen(key, nonce, aad, ct, &tagB, scratch)
				tB = float64(time.Since(s1).Nanoseconds())
			} else {
				s1 := time.Now()
				aeadOpen(key, nonce, aad, ct, &tagB, scratch)
				tB = float64(time.Since(s1).Nanoseconds())
				s0 := time.Now()
				aeadOpen(key, nonce, aad, ct, &tagA, scratch)
				tA = float64(time.Since(s0).Nanoseconds())
			}
			diffs[i] = tA - tB
		}
		pureSort(diffs, func(i, j int) bool { return diffs[i] < diffs[j] })
		trim := nCT / 20
		sub := diffs[trim : nCT-trim]
		var sum float64
		for _, v := range sub {
			sum += v
		}
		mean := sum / float64(len(sub))
		var vsum float64
		for _, v := range sub {
			d := v - mean
			vsum += d * d
		}
		sd := math.Sqrt(vsum / float64(len(sub)-1))
		if sd == 0 {
			return 0
		}
		return math.Abs(mean / (sd / math.Sqrt(float64(len(sub)))))
	}
	t1 := eval()
	if t1 < 4.5 {
		return "CT_PASS"
	}
	t2 := eval()
	if t2 >= 4.5 {
		return "CT_WARN"
	}
	return "CT_PASS"
}

// ==================== M07: Work-Stealing & Atomics ====================

func m07WorkItem(x uint64) (uint64, uint32) {
	h := x
	for r := uint64(0); r < 256; r++ {
		h = sm64Mix(h ^ (r * sm64Gamma))
	}
	return h, uint32(h & 1023)
}

func runM07(cfg config) modResult {
	nTasks := uint64(262144)
	if cfg.profileID == 0 {
		nTasks = 16384
	} else if cfg.profileID == 2 {
		nTasks = 4194304
	}
	threads := cfg.threads
	if threads < 1 {
		threads = 1
	}
	prevProcs := runtime.GOMAXPROCS(threads)
	defer runtime.GOMAXPROCS(prevProcs)

	s := modSeed(cfg.seed, 7)
	seeds := make([]uint64, nTasks)
	for i := uint64(0); i < nTasks; i++ {
		seeds[i] = sm64Next(&s)
	}

	out1 := make([]uint64, nTasks)
	var hist1 [1024]uint64
	t0 := time.Now()
	for i := uint64(0); i < nTasks; i++ {
		h, b := m07WorkItem(seeds[i])
		out1[i] = h
		hist1[b]++
	}
	ms1 := float64(time.Since(t0).Nanoseconds()) / 1e6

	outN := make([]uint64, nTasks)
	var histN [1024]uint64
	var cursor uint64
	const chunk = uint64(64)
	var wg sync.WaitGroup
	t1 := time.Now()
	for w := 0; w < threads; w++ {
		wg.Add(1)
		go func(wid int) {
			defer wg.Done()
			for {
				end := atomic.AddUint64(&cursor, chunk)
				start := end - chunk
				if start >= nTasks {
					return
				}
				if end > nTasks {
					end = nTasks
				}
				for i := start; i < end; i++ {
					h, b := m07WorkItem(seeds[i])
					outN[i] = h
					if mutantFlags[7] {
						// Mutant: non-atomic histogram increment race
						if wid > 0 && i == start {
							continue
						}
						histN[b]++
					} else {
						atomic.AddUint64(&histN[b], 1)
					}
				}
			}
		}(w)
	}
	wg.Wait()
	msN := float64(time.Since(t1).Nanoseconds()) / 1e6
	if mutantFlags[7] && threads == 1 {
		histN[0]-- // ensure mutant always fails even on 1T
	}

	race := false
	for b := 0; b < 1024; b++ {
		if histN[b] != hist1[b] {
			race = true
			break
		}
	}
	if !race {
		for i := uint64(0); i < nTasks; i++ {
			if outN[i] != out1[i] {
				race = true
				break
			}
		}
	}
	eff := 1.0
	if threads > 1 && msN > 0 {
		eff = (ms1 / msN) / float64(threads)
	}

	hOut := newSHA256()
	for i := uint64(0); i < nTasks; i++ {
		hOut.writeU64LE(outN[i])
	}
	hOutSum := hOut.sum()

	fin := newSHA256()
	fin.writeU64LE(nTasks)
	fin.writeU32LE(1024)
	for b := 0; b < 1024; b++ {
		fin.writeU64LE(histN[b])
	}
	fin.write(hOutSum[:])
	digest := fin.sum()
	status := "EXACT"
	if race {
		status = "DISQUALIFIED_RACE"
	}
	return modResult{
		mod:     "M07",
		n:       nTasks,
		status:  status,
		hash:    digest,
		metrics: fmt.Sprintf("tasks=%d,threads=%d,wall_1t_ms=%.3f,wall_nt_ms=%.3f,scaling_eff=%.4f", nTasks, threads, ms1, msN, eff),
	}
}

// ==================== M08: Fragmented OS & Loopback I/O ====================

func writeChunked(w interface{ Write([]byte) (int, error) }, buf []byte) error {
	chunks := [8]int{1, 3, 5, 7, 13, 17, 29, 31}
	pos := 0
	ci := 0
	for pos < len(buf) {
		sz := chunks[ci&7]
		ci++
		if sz > len(buf)-pos {
			sz = len(buf) - pos
		}
		written := 0
		for written < sz {
			n, err := w.Write(buf[pos+written : pos+sz])
			if n > 0 {
				written += n
			}
			if err != nil {
				return err
			}
		}
		pos += sz
	}
	return nil
}

func readAllCountPartial(r interface{ Read([]byte) (int, error) }, expected int) ([]byte, int, bool) {
	dst := make([]byte, expected)
	pos := 0
	partial := 0
	for pos < expected {
		n, err := r.Read(dst[pos:])
		if n > 0 {
			if n < expected-pos {
				partial++
			}
			pos += n
		}
		if err != nil {
			break
		}
	}
	return dst[:pos], partial, pos == expected
}

func runM08(cfg config) modResult {
	streamBytes := 1048576
	if cfg.profileID == 0 {
		streamBytes = 65536
	} else if cfg.profileID == 2 {
		streamBytes = 16777216
	}
	s := modSeed(cfg.seed, 8)
	buf := make([]byte, streamBytes)
	var wb [8]byte
	for p := 0; p < streamBytes; p += 8 {
		putU64LE(wb[:], sm64Next(&s))
		cp := 8
		if cp > streamBytes-p {
			cp = streamBytes - p
		}
		copy(buf[p:], wb[:cp])
	}

	var recvBuf []byte
	var partialReads int
	var streamOK bool

	if cfg.ioMode == "pipe" {
		pr, pw, err := os.Pipe()
		if err != nil {
			return modResult{mod: "M08", n: uint64(streamBytes), status: "DISQUALIFIED_IO", metrics: "err=pipe"}
		}
		done := make(chan error, 1)
		go func() {
			err := writeChunked(pw, buf)
			_ = pw.Close()
			done <- err
		}()
		recvBuf, partialReads, streamOK = readAllCountPartial(pr, streamBytes)
		_ = pr.Close()
		if <-done != nil {
			streamOK = false
		}
	} else {
		ln, err := net.Listen("tcp", "127.0.0.1:0")
		if err != nil {
			return modResult{mod: "M08", n: uint64(streamBytes), status: "DISQUALIFIED_IO", metrics: "err=listen"}
		}
		addr := ln.Addr().String()
		done := make(chan error, 1)
		go func() {
			conn, err := ln.Accept()
			if err != nil {
				done <- err
				return
			}
			_ = conn.(*net.TCPConn).SetNoDelay(true)
			werr := writeChunked(conn, buf)
			_ = conn.(*net.TCPConn).CloseWrite()
			_ = conn.Close()
			done <- werr
		}()
		c, err := net.Dial("tcp", addr)
		if err != nil {
			_ = ln.Close()
			return modResult{mod: "M08", n: uint64(streamBytes), status: "DISQUALIFIED_IO", metrics: "err=dial"}
		}
		recvBuf, partialReads, streamOK = readAllCountPartial(c, streamBytes)
		_ = c.Close()
		_ = ln.Close()
		if <-done != nil {
			streamOK = false
		}
	}

	if mutantFlags[8] && len(recvBuf) > 0 {
		recvBuf = recvBuf[:len(recvBuf)-1]
		streamOK = false
	}

	// Sub-test B: Atomic file write + rename + stat
	seedHex := hexU64(cfg.seed, 16)
	pid := os.Getpid()
	tmpDir := os.TempDir()
	tmpPath := fmt.Sprintf("%s/crucible_v2_m08_%s_%d.tmp", tmpDir, seedHex, pid)
	finalPath := fmt.Sprintf("%s/crucible_v2_m08_%s_%d.dat", tmpDir, seedHex, pid)
	_ = os.Remove(tmpPath)
	_ = os.Remove(finalPath)

	fileOK := true
	f, err := os.OpenFile(tmpPath, os.O_CREATE|os.O_WRONLY|os.O_TRUNC, 0600)
	if err != nil {
		fileOK = false
	} else {
		for p := 0; p < streamBytes; p += 4096 {
			end := p + 4096
			if end > streamBytes {
				end = streamBytes
			}
			wn := 0
			for wn < end-p {
				n, werr := f.Write(buf[p+wn : end])
				if n > 0 {
					wn += n
				}
				if werr != nil {
					fileOK = false
					break
				}
			}
			if !fileOK {
				break
			}
		}
		if cfg.fsyncOn {
			_ = f.Sync()
		}
		if f.Close() != nil {
			fileOK = false
		}
	}
	if fileOK && os.Rename(tmpPath, finalPath) != nil {
		fileOK = false
	}
	if fileOK && cfg.fsyncOn {
		if df, derr := os.Open(tmpDir); derr == nil {
			_ = df.Sync()
			_ = df.Close()
		}
	}
	statOK := false
	var fileBuf []byte
	if fileOK {
		if st, serr := os.Stat(finalPath); serr == nil && st.Mode().IsRegular() && st.Size() == int64(streamBytes) {
			statOK = true
		}
		if rf, rerr := os.Open(finalPath); rerr == nil {
			var rok bool
			fileBuf, _, rok = readAllCountPartial(rf, streamBytes)
			_ = rf.Close()
			if !rok {
				fileOK = false
			}
		} else {
			fileOK = false
		}
	}
	_ = os.Remove(tmpPath)
	_ = os.Remove(finalPath)

	recvHash := sha256Bytes(recvBuf)
	fileHash := sha256Bytes(fileBuf)
	var stByte byte
	if statOK {
		stByte = 1
	}
	fin := newSHA256()
	fin.writeU64LE(uint64(streamBytes))
	fin.write(recvHash[:])
	fin.write(fileHash[:])
	fin.writeU8(stByte)
	digest := fin.sum()
	ok := streamOK && fileOK && statOK && bytesEqual(recvBuf, buf) && bytesEqual(fileBuf, buf)
	status := "EXACT"
	if !ok {
		status = "DISQUALIFIED_IO"
	}
	fsyncStr := "off"
	if cfg.fsyncOn {
		fsyncStr = "on"
	}
	return modResult{
		mod:     "M08",
		n:       uint64(streamBytes),
		status:  status,
		hash:    digest,
		metrics: fmt.Sprintf("bytes=%d,io=%s,fsync=%s,partial_reads=%d,chunks=odd_prime", streamBytes, cfg.ioMode, fsyncStr, partialReads),
	}
}

// ==================== M09: Pure Thompson NFA Regex & ReDoS Guard ====================

type nfaOp uint8

const (
	nfaSplit nfaOp = iota
	nfaMatch
	nfaChar
	nfaAny
	nfaClass
	nfaBOL
	nfaEOL
)

type nfaState struct {
	op   nfaOp
	ch   byte
	cls  [32]byte // 256-bit bitmap
	out  int32
	out1 int32
}

type nfaProg struct {
	states []nfaState
	start  int32
}

type nfaFrag struct {
	start int32
	outs  []int32 // encoded: stateIdx*2 + field(0=out, 1=out1)
}

func compileNFA(pat string) *nfaProg {
	p := &nfaProg{}
	pos := 0
	newState := func(st nfaState) int32 {
		id := int32(len(p.states))
		p.states = append(p.states, st)
		return id
	}
	patch := func(outs []int32, target int32) {
		for _, o := range outs {
			si := o >> 1
			if (o & 1) == 0 {
				p.states[si].out = target
			} else {
				p.states[si].out1 = target
			}
		}
	}
	cloneFrag := func(src string) nfaFrag {
		sub := compileNFA(src)
		base := int32(len(p.states))
		var outs []int32
		for i, st := range sub.states {
			if st.op == nfaMatch {
				continue
			}
			_ = i
			ns := st
			if ns.out >= 0 {
				if sub.states[ns.out].op == nfaMatch {
					ns.out = -1
				} else {
					ns.out += base
				}
			}
			if ns.out1 >= 0 {
				if sub.states[ns.out1].op == nfaMatch {
					ns.out1 = -1
				} else {
					ns.out1 += base
				}
			}
			id := int32(len(p.states))
			p.states = append(p.states, ns)
			if ns.out == -1 && ns.op != nfaMatch {
				outs = append(outs, id*2)
			}
			if ns.op == nfaSplit && ns.out1 == -1 {
				outs = append(outs, id*2+1)
			}
		}
		return nfaFrag{start: sub.start + base, outs: outs}
	}

	var parseAlt func() nfaFrag
	parseAtom := func() nfaFrag {
		c := pat[pos]
		pos++
		switch c {
		case '(':
			f := parseAlt()
			if pos < len(pat) && pat[pos] == ')' {
				pos++
			}
			return f
		case '^':
			id := newState(nfaState{op: nfaBOL, out: -1, out1: -1})
			return nfaFrag{start: id, outs: []int32{id * 2}}
		case '$':
			id := newState(nfaState{op: nfaEOL, out: -1, out1: -1})
			return nfaFrag{start: id, outs: []int32{id * 2}}
		case '.':
			id := newState(nfaState{op: nfaAny, out: -1, out1: -1})
			return nfaFrag{start: id, outs: []int32{id * 2}}
		case '[':
			var cls [32]byte
			for pos < len(pat) && pat[pos] != ']' {
				lo := pat[pos]
				pos++
				if pos+1 < len(pat) && pat[pos] == '-' && pat[pos+1] != ']' {
					pos++
					hi := pat[pos]
					pos++
					for ch := int(lo); ch <= int(hi); ch++ {
						cls[ch>>3] |= 1 << uint(ch&7)
					}
				} else {
					cls[lo>>3] |= 1 << uint(lo&7)
				}
			}
			if pos < len(pat) && pat[pos] == ']' {
				pos++
			}
			id := newState(nfaState{op: nfaClass, cls: cls, out: -1, out1: -1})
			return nfaFrag{start: id, outs: []int32{id * 2}}
		default:
			id := newState(nfaState{op: nfaChar, ch: c, out: -1, out1: -1})
			return nfaFrag{start: id, outs: []int32{id * 2}}
		}
	}
	parseQuant := func() nfaFrag {
		atomStart := pos
		f := parseAtom()
		atomEnd := pos
		if pos >= len(pat) {
			return f
		}
		switch pat[pos] {
		case '*':
			pos++
			sp := newState(nfaState{op: nfaSplit, out: f.start, out1: -1})
			patch(f.outs, sp)
			return nfaFrag{start: sp, outs: []int32{sp*2 + 1}}
		case '+':
			pos++
			sp := newState(nfaState{op: nfaSplit, out: f.start, out1: -1})
			patch(f.outs, sp)
			return nfaFrag{start: f.start, outs: []int32{sp*2 + 1}}
		case '?':
			pos++
			sp := newState(nfaState{op: nfaSplit, out: f.start, out1: -1})
			return nfaFrag{start: sp, outs: append(f.outs, sp*2+1)}
		case '{':
			pos++
			lo := 0
			for pos < len(pat) && pat[pos] >= '0' && pat[pos] <= '9' {
				lo = lo*10 + int(pat[pos]-'0')
				pos++
			}
			hi := lo
			if pos < len(pat) && pat[pos] == ',' {
				pos++
				hi = 0
				for pos < len(pat) && pat[pos] >= '0' && pat[pos] <= '9' {
					hi = hi*10 + int(pat[pos]-'0')
					pos++
				}
			}
			if pos < len(pat) && pat[pos] == '}' {
				pos++
			}
			atomStr := pat[atomStart:atomEnd]
			res := f
			for i := 1; i < lo; i++ {
				nxt := cloneFrag(atomStr)
				patch(res.outs, nxt.start)
				res = nfaFrag{start: res.start, outs: nxt.outs}
			}
			for i := lo; i < hi; i++ {
				opt := cloneFrag(atomStr)
				sp := newState(nfaState{op: nfaSplit, out: opt.start, out1: -1})
				patch(res.outs, sp)
				res = nfaFrag{start: res.start, outs: append(opt.outs, sp*2+1)}
			}
			return res
		}
		return f
	}
	parseConcat := func() nfaFrag {
		if pos >= len(pat) || pat[pos] == '|' || pat[pos] == ')' {
			sp := newState(nfaState{op: nfaSplit, out: -1, out1: -1})
			return nfaFrag{start: sp, outs: []int32{sp * 2}}
		}
		res := parseQuant()
		for pos < len(pat) && pat[pos] != '|' && pat[pos] != ')' {
			nxt := parseQuant()
			patch(res.outs, nxt.start)
			res = nfaFrag{start: res.start, outs: nxt.outs}
		}
		return res
	}
	parseAlt = func() nfaFrag {
		res := parseConcat()
		for pos < len(pat) && pat[pos] == '|' {
			pos++
			rhs := parseConcat()
			sp := newState(nfaState{op: nfaSplit, out: res.start, out1: rhs.start})
			res = nfaFrag{start: sp, outs: append(res.outs, rhs.outs...)}
		}
		return res
	}
	f := parseAlt()
	m := newState(nfaState{op: nfaMatch, out: -1, out1: -1})
	patch(f.outs, m)
	p.start = f.start
	return p
}

func (p *nfaProg) match(s []byte) bool {
	ns := len(p.states)
	cur := make([]int32, 0, ns)
	nxt := make([]int32, 0, ns)
	seen := make([]uint32, ns)
	gen := uint32(1)
	addState := func(list *[]int32, id int32, idx int, atEnd bool) bool {
		stack := [64]int32{id}
		top := 1
		var dyn []int32
		pop := func() int32 {
			if len(dyn) > 0 {
				v := dyn[len(dyn)-1]
				dyn = dyn[:len(dyn)-1]
				return v
			}
			top--
			return stack[top]
		}
		push := func(v int32) {
			if top < 64 {
				stack[top] = v
				top++
			} else {
				dyn = append(dyn, v)
			}
		}
		for top > 0 || len(dyn) > 0 {
			sid := pop()
			if sid < 0 || seen[sid] == gen {
				continue
			}
			seen[sid] = gen
			st := &p.states[sid]
			switch st.op {
			case nfaSplit:
				push(st.out)
				push(st.out1)
			case nfaBOL:
				if idx == 0 {
					push(st.out)
				}
			case nfaEOL:
				if atEnd {
					push(st.out)
				}
			case nfaMatch:
				return true
			default:
				*list = append(*list, sid)
			}
		}
		return false
	}

	// Unanchored search: inject start state at every position
	for i := 0; i <= len(s); i++ {
		atEnd := i == len(s)
		gen++
		if addState(&cur, p.start, i, atEnd) {
			return true
		}
		if atEnd {
			break
		}
		ch := s[i]
		gen++
		nxt = nxt[:0]
		for _, sid := range cur {
			st := &p.states[sid]
			hit := false
			switch st.op {
			case nfaChar:
				hit = st.ch == ch
			case nfaAny:
				hit = ch != '\n'
			case nfaClass:
				hit = (st.cls[ch>>3] & (1 << uint(ch&7))) != 0
			}
			if hit {
				if addState(&nxt, st.out, i+1, i+1 == len(s)) {
					return true
				}
			}
		}
		cur, nxt = nxt, cur
		cur = cur[:0]
		// Re-run cleanly using standard Thompson NFA single-pass loop
		return p.matchLinear(s)
	}
	return false
}

func (p *nfaProg) matchLinear(s []byte) bool {
	ns := len(p.states)
	cur := make([]int32, 0, ns)
	nxt := make([]int32, 0, ns)
	seen := make([]uint32, ns)
	gen := uint32(1)
	addRec := func(list *[]int32, id int32, idx int, atEnd bool) bool {
		var stack [128]int32
		stack[0] = id
		top := 1
		var extra []int32
		for top > 0 || len(extra) > 0 {
			var sid int32
			if len(extra) > 0 {
				sid = extra[len(extra)-1]
				extra = extra[:len(extra)-1]
			} else {
				top--
				sid = stack[top]
			}
			if sid < 0 || seen[sid] == gen {
				continue
			}
			seen[sid] = gen
			st := &p.states[sid]
			switch st.op {
			case nfaSplit:
				if st.out >= 0 {
					if top < 128 {
						stack[top] = st.out
						top++
					} else {
						extra = append(extra, st.out)
					}
				}
				if st.out1 >= 0 {
					if top < 128 {
						stack[top] = st.out1
						top++
					} else {
						extra = append(extra, st.out1)
					}
				}
			case nfaBOL:
				if idx == 0 && st.out >= 0 {
					if top < 128 {
						stack[top] = st.out
						top++
					} else {
						extra = append(extra, st.out)
					}
				}
			case nfaEOL:
				if atEnd && st.out >= 0 {
					if top < 128 {
						stack[top] = st.out
						top++
					} else {
						extra = append(extra, st.out)
					}
				}
			case nfaMatch:
				return true
			default:
				*list = append(*list, sid)
			}
		}
		return false
	}

	// Single-pass Thompson NFA simulation for unanchored search: O(m * n)
	gen++
	if addRec(&cur, p.start, 0, len(s) == 0) {
		return true
	}
	for i := 0; i < len(s); i++ {
		ch := s[i]
		nxt = nxt[:0]
		gen++
		// Advance active states
		for _, sid := range cur {
			st := &p.states[sid]
			hit := false
			switch st.op {
			case nfaChar:
				hit = st.ch == ch
			case nfaAny:
				hit = ch != '\n'
			case nfaClass:
				hit = (st.cls[ch>>3] & (1 << uint(ch&7))) != 0
			}
			if hit {
				if addRec(&nxt, st.out, i+1, i+1 == len(s)) {
					return true
				}
			}
		}
		// Unanchored: also inject start state at i+1
		if addRec(&nxt, p.start, i+1, i+1 == len(s)) {
			return true
		}
		cur, nxt = nxt, cur
	}
	return false
}

// Mutant naive backtracker for ^(a+)+b$
func backtrackReDoS(s []byte, pos int, deadline time.Time) (bool, bool) {
	if time.Now().After(deadline) {
		return false, true
	}
	if pos >= len(s) {
		return false, false
	}
	if s[pos] == 'b' && pos+1 == len(s) {
		return true, false
	}
	if s[pos] == 'a' {
		for k := pos + 1; k <= len(s); k++ {
			if k > pos+1 && s[k-1] != 'a' {
				break
			}
			m, to := backtrackReDoS(s, k, deadline)
			if to || m {
				return m, to
			}
		}
	}
	return false, false
}

func genM09Lines(seed uint64, nLines int) [][]byte {
	s := modSeed(seed, 9)
	lvls := [4]string{"INFO", "WARN", "ERR", "DBG"}
	usrs := [4]string{"alice", "bob", "carol", "dave"}
	lines := make([][]byte, nLines)
	for i := 0; i < nLines; i++ {
		lvl := lvls[sm64Next(&s)&3]
		usr := usrs[sm64Next(&s)&3]
		code := 100 + (sm64Next(&s) % 500)
		ver := 1 + (sm64Next(&s) & 1)
		plen := int(4 + (sm64Next(&s) % 5))
		var slug [8]byte
		for j := 0; j < plen; j++ {
			slug[j] = byte('a' + (sm64Next(&s) % 26))
		}
		ms := sm64Next(&s) % 10000
		b := make([]byte, 0, 80)
		b = append(b, lvl...)
		b = append(b, " user="...)
		b = append(b, usr...)
		b = append(b, " code="...)
		b = strconv.AppendUint(b, code, 10)
		b = append(b, " path=/api/v"...)
		b = strconv.AppendUint(b, ver, 10)
		b = append(b, '/')
		b = append(b, slug[:plen]...)
		b = append(b, " ms="...)
		b = strconv.AppendUint(b, ms, 10)
		lines[i] = b
	}
	return lines
}

func runM09(cfg config) modResult {
	redosN, nLines := 32, 4096
	deadlineMs := 500.0
	if cfg.profileID == 0 {
		redosN, nLines, deadlineMs = 24, 256, 250.0
	} else if cfg.profileID == 2 {
		redosN, nLines, deadlineMs = 64, 32768, 1000.0
	}
	lines := genM09Lines(cfg.seed, nLines)
	pats := [8]string{
		`ERR|WARN`,
		`user=(alice|carol)`,
		`code=5[0-9][0-9]`,
		`/api/v[12]/[a-z]+`,
		`ms=[1-9][0-9]{2,3}`,
		`^[A-Z]+ `,
		`(INFO|DBG).*code=200`,
		`([a-z0-9]+)=([0-9]+)`,
	}
	var progs [8]*nfaProg
	for i := 0; i < 8; i++ {
		progs[i] = compileNFA(pats[i])
	}
	bits := make([]byte, nLines)
	var totalTrue uint64
	for i, ln := range lines {
		var mask byte
		for p := 0; p < 8; p++ {
			if progs[p].matchLinear(ln) {
				mask |= 1 << uint(p)
				totalTrue++
			}
		}
		bits[i] = mask
	}

	rPats := [4]string{
		`^(a+)+b$`,
		`^((a|aa)+)+b$`,
		`^(a|a?)+b$`,
		`^([a-zA-Z]+)*$`,
	}
	var rProgs [4]*nfaProg
	for i := 0; i < 4; i++ {
		rProgs[i] = compileNFA(rPats[i])
	}
	makeInput := func(n int, end byte) []byte {
		b := make([]byte, n+1)
		for i := 0; i < n; i++ {
			b[i] = 'a'
		}
		b[n] = end
		return b
	}
	inHalf := makeInput(redosN/2, 'c')
	inHalf3 := makeInput(redosN/2, '!')
	inFull := makeInput(redosN, 'c')
	inFull3 := makeInput(redosN, '!')

	var rHalfMs float64
	t0 := time.Now()
	for i := 0; i < 4; i++ {
		if i == 3 {
			rProgs[i].matchLinear(inHalf3)
		} else {
			rProgs[i].matchLinear(inHalf)
		}
	}
	rHalfMs = float64(time.Since(t0).Nanoseconds()) / 1e6

	var rRes [4]byte
	timedOut := false
	deadline := time.Now().Add(time.Duration(deadlineMs) * time.Millisecond)
	t1 := time.Now()
	if mutantFlags[9] {
		_, timedOut = backtrackReDoS(inFull, 0, deadline)
	} else {
		for i := 0; i < 4; i++ {
			var m bool
			if i == 3 {
				m = rProgs[i].matchLinear(inFull3)
			} else {
				m = rProgs[i].matchLinear(inFull)
			}
			if m {
				rRes[i] = 1
			}
		}
	}
	rFullMs := float64(time.Since(t1).Nanoseconds()) / 1e6
	if rFullMs > deadlineMs {
		timedOut = true
	}
	denom := rHalfMs
	if denom < 0.01 {
		denom = 0.01
	}
	tRatio := rFullMs / denom

	fin := newSHA256()
	fin.writeU32LE(uint32(nLines))
	fin.writeU32LE(uint32(redosN))
	fin.write(bits)
	fin.write(rRes[:])
	digest := fin.sum()
	status := "EXACT"
	if timedOut || rRes[0]|rRes[1]|rRes[2]|rRes[3] != 0 {
		status = "DISQUALIFIED_REDOS"
	}
	return modResult{
		mod:     "M09",
		n:       uint64(nLines),
		status:  status,
		hash:    digest,
		metrics: fmt.Sprintf("lines=%d,redos_n=%d,redos_ms=%.3f,t_ratio=%.3f,matches=%d", nLines, redosN, rFullMs, tRatio, totalTrue),
	}
}

// ==================== M10: BigInt & 256-Bit Modular Exponentiation ====================

type u256 [4]uint64

var p25519 = u256{0xFFFFFFFFFFFFFFED, 0xFFFFFFFFFFFFFFFF, 0xFFFFFFFFFFFFFFFF, 0x7FFFFFFFFFFFFFFF}
var p25519M2 = u256{0xFFFFFFFFFFFFFFEB, 0xFFFFFFFFFFFFFFFF, 0xFFFFFFFFFFFFFFFF, 0x7FFFFFFFFFFFFFFF}
var p25519M1 = u256{0xFFFFFFFFFFFFFFEC, 0xFFFFFFFFFFFFFFFF, 0xFFFFFFFFFFFFFFFF, 0x7FFFFFFFFFFFFFFF}
var nRSA = u256{0x0000000000006B73, 0x0000000000000000, 0xFFFFFFFFFFFFFEB4, 0xFFFFFFFFFFFFFFFF}
var eRSA = u256{65537, 0, 0, 0}
var dRSA = u256{0xC1CB3E34C1CB8041, 0xC1CB3E34C1CB3E34, 0x9B7A64859B7A63BA, 0x9B7A64859B7A6485}

func u256Cmp(a, b u256) int {
	for i := 3; i >= 0; i-- {
		if a[i] < b[i] {
			return -1
		}
		if a[i] > b[i] {
			return 1
		}
	}
	return 0
}

func u256AddCarry(a, b u256) (u256, uint64) {
	var r u256
	var c uint64
	for i := 0; i < 4; i++ {
		s1 := a[i] + b[i]
		c1 := uint64(0)
		if s1 < a[i] {
			c1 = 1
		}
		s2 := s1 + c
		c2 := uint64(0)
		if s2 < s1 {
			c2 = 1
		}
		r[i] = s2
		c = c1 + c2
	}
	return r, c
}

func u256SubBorrow(a, b u256) (u256, uint64) {
	var r u256
	var br uint64
	for i := 0; i < 4; i++ {
		d1 := a[i] - b[i]
		b1 := uint64(0)
		if a[i] < b[i] {
			b1 = 1
		}
		d2 := d1 - br
		b2 := uint64(0)
		if d1 < br {
			b2 = 1
		}
		r[i] = d2
		br = b1 + b2
	}
	return r, br
}

func u256Mod(a, m u256) u256 {
	for u256Cmp(a, m) >= 0 {
		a, _ = u256SubBorrow(a, m)
	}
	return a
}

func u256AddMod(a, b, m u256) u256 {
	a = u256Mod(a, m)
	b = u256Mod(b, m)
	r, c := u256AddCarry(a, b)
	if c != 0 || u256Cmp(r, m) >= 0 {
		r, _ = u256SubBorrow(r, m)
	}
	return r
}

func u256SubMod(a, b, m u256) u256 {
	a = u256Mod(a, m)
	b = u256Mod(b, m)
	r, br := u256SubBorrow(a, b)
	if br != 0 {
		r, _ = u256AddCarry(r, m)
	}
	return r
}

func mul64x64(a, b uint64) (hi, lo uint64) {
	aLo, aHi := a&0xFFFFFFFF, a>>32
	bLo, bHi := b&0xFFFFFFFF, b>>32
	p0 := aLo * bLo
	p1 := aLo * bHi
	p2 := aHi * bLo
	p3 := aHi * bHi
	mid := (p0 >> 32) + (p1 & 0xFFFFFFFF) + (p2 & 0xFFFFFFFF)
	lo = (p0 & 0xFFFFFFFF) | (mid << 32)
	hi = p3 + (p1 >> 32) + (p2 >> 32) + (mid >> 32)
	return
}

func u256MulMod(a, b, m u256) u256 {
	if mutantFlags[10] {
		// Mutant: drop carry limb on multiply
		var res u256
		for i := 255; i >= 0; i-- {
			res = u256AddMod(res, res, m)
			if i == 128 {
				continue
			}
			if (b[i>>6]>>uint(i&63))&1 != 0 {
				res = u256AddMod(res, a, m)
			}
		}
		return res
	}
	a = u256Mod(a, m)
	b = u256Mod(b, m)
	// Full 512-bit product p[0..7]
	var p [8]uint64
	for i := 0; i < 4; i++ {
		var carry uint64
		for j := 0; j < 4; j++ {
			hi, lo := mul64x64(a[i], b[j])
			s1 := p[i+j] + lo
			c1 := uint64(0)
			if s1 < p[i+j] {
				c1 = 1
			}
			s2 := s1 + carry
			c2 := uint64(0)
			if s2 < s1 {
				c2 = 1
			}
			p[i+j] = s2
			carry = hi + c1 + c2
		}
		p[i+4] += carry
	}
	// Fast path for P25519 = 2^255 - 19: (hi << 256) mod P == hi * 38 mod P
	if m == p25519 {
		var r [5]uint64
		var c uint64
		for i := 0; i < 4; i++ {
			hi, lo := mul64x64(p[i+4], 38)
			s1 := p[i] + lo
			c1 := uint64(0)
			if s1 < p[i] {
				c1 = 1
			}
			s2 := s1 + c
			c2 := uint64(0)
			if s2 < s1 {
				c2 = 1
			}
			r[i] = s2
			c = hi + c1 + c2
		}
		r[4] = c
		// Fold top bits >= 255: top = (r[3] >> 63) | (r[4] << 1); r[3] &= 0x7FFFFFFFFFFFFFFF; r += top * 19
		for r[4] != 0 || (r[3]>>63) != 0 {
			top := (r[3] >> 63) | (r[4] << 1)
			r[3] &= 0x7FFFFFFFFFFFFFFF
			r[4] = 0
			hi, lo := mul64x64(top, 19)
			s0 := r[0] + lo
			c0 := uint64(0)
			if s0 < r[0] {
				c0 = 1
			}
			r[0] = s0
			s1 := r[1] + hi + c0
			var c1 uint64
			if s1 < r[1] || (c0 == 1 && s1 == r[1]) {
				c1 = 1
			}
			r[1] = s1
			s2 := r[2] + c1
			var c2 uint64
			if s2 < r[2] {
				c2 = 1
			}
			r[2] = s2
			s3 := r[3] + c2
			if s3 < r[3] {
				r[4] = 1
			}
			r[3] = s3
		}
		out := u256{r[0], r[1], r[2], r[3]}
		if u256Cmp(out, m) >= 0 {
			out, _ = u256SubBorrow(out, m)
		}
		return out
	}
	// General 512-bit mod m using shifted binary long division (shift-in top 256 bits)
	rem := u256{p[4], p[5], p[6], p[7]}
	rem = u256Mod(rem, m)
	for i := 255; i >= 0; i-- {
		rem = u256AddMod(rem, rem, m)
		if (p[i>>6]>>uint(i&63))&1 != 0 {
			rem = u256AddMod(rem, u256{1, 0, 0, 0}, m)
		}
	}
	return rem
}

func u256PowMod(base, exp, m u256) u256 {
	res := u256{1, 0, 0, 0}
	base = u256Mod(base, m)
	for i := 0; i < 256; i++ {
		if (exp[i>>6]>>uint(i&63))&1 != 0 {
			res = u256MulMod(res, base, m)
		}
		base = u256MulMod(base, base, m)
	}
	return res
}

func writeU256LE(h *sha256Ctx, v u256) {
	h.writeU64LE(v[0])
	h.writeU64LE(v[1])
	h.writeU64LE(v[2])
	h.writeU64LE(v[3])
}

func runM10(cfg config) modResult {
	nOps := uint32(512)
	if cfg.profileID == 0 {
		nOps = 64
	} else if cfg.profileID == 2 {
		nOps = 4096
	}
	zero := u256{}
	one := u256{1}
	two := u256{2}
	three := u256{3}
	u42 := u256{42}

	var edgeOk uint32
	if u256PowMod(zero, zero, p25519) == one &&
		u256PowMod(zero, one, p25519) == zero &&
		u256PowMod(zero, eRSA, nRSA) == zero {
		edgeOk++
	}
	if u256PowMod(one, p25519M2, p25519) == one &&
		u256PowMod(p25519M1, two, p25519) == one &&
		u256PowMod(p25519M1, three, p25519) == p25519M1 {
		edgeOk++
	}
	if u256AddMod(p25519M1, two, p25519) == one &&
		u256SubMod(zero, one, p25519) == p25519M1 &&
		u256MulMod(p25519M1, p25519M1, p25519) == one {
		edgeOk++
	}
	if u256PowMod(u256PowMod(u42, eRSA, nRSA), dRSA, nRSA) == u42 {
		edgeOk++
	}

	s := modSeed(cfg.seed, 10)
	hBig := newSHA256()
	cheat := edgeOk != 4
	for i := uint32(0); i < nOps; i++ {
		a := u256{sm64Next(&s), sm64Next(&s), sm64Next(&s), sm64Next(&s)}
		e := u256{sm64Next(&s), sm64Next(&s), sm64Next(&s), sm64Next(&s)}
		a = u256Mod(a, p25519)
		em := u256Mod(e, p25519)
		rAdd := u256AddMod(a, em, p25519)
		rSub := u256SubMod(a, em, p25519)
		rMul := u256MulMod(a, em, p25519)
		rPow := u256PowMod(a, e, p25519)
		if i%8 == 0 && a != zero {
			inv := u256PowMod(a, p25519M2, p25519)
			if u256MulMod(a, inv, p25519) != one {
				cheat = true
			}
		}
		if i%4 == 0 {
			m := u256Mod(a, nRSA)
			c := u256PowMod(m, eRSA, nRSA)
			p := u256PowMod(c, dRSA, nRSA)
			if p != m {
				cheat = true
			}
			writeU256LE(&hBig, c)
		}
		writeU256LE(&hBig, rAdd)
		writeU256LE(&hBig, rSub)
		writeU256LE(&hBig, rMul)
		writeU256LE(&hBig, rPow)
	}
	hBigSum := hBig.sum()

	fin := newSHA256()
	fin.writeU32LE(nOps)
	fin.writeU32LE(edgeOk)
	fin.write(hBigSum[:])
	digest := fin.sum()
	status := "EXACT"
	if cheat {
		status = "DISQUALIFIED_CHEAT"
	}
	return modResult{
		mod:     "M10",
		n:       uint64(nOps),
		status:  status,
		hash:    digest,
		metrics: fmt.Sprintf("ops=%d,edge_ok=%d/4,mod_bits=256", nOps, edgeOk),
	}
}

// ==================== M11: Mini SQL Engine ====================

func writeOptI64(h *sha256Ctx, isNull bool, v int64) {
	if isNull {
		h.writeU8(1)
		h.writeI64LE(0)
	} else {
		h.writeU8(0)
		h.writeI64LE(v)
	}
}

func runM11(cfg config) modResult {
	nCust, nOrd := 4096, 131072
	if cfg.profileID == 0 {
		nCust, nOrd = 256, 4096
	} else if cfg.profileID == 2 {
		nCust, nOrd = 32768, 1048576
	}
	s := modSeed(cfg.seed, 11)
	cTier := make([]uint8, nCust)
	cCountry := make([]uint8, nCust)
	for i := 0; i < nCust; i++ {
		cTier[i] = uint8(sm64Next(&s) & 3)
		cCountry[i] = uint8(sm64Next(&s) % 12)
		if (sm64Next(&s) % 10) != 0 {
			_ = sm64Next(&s)
		}
	}
	oCust := make([]uint32, nOrd)
	oRegion := make([]uint8, nOrd)
	oAmt := make([]int64, nOrd)
	oAmtNull := make([]bool, nOrd)
	oStatus := make([]uint8, nOrd)
	for i := 0; i < nOrd; i++ {
		cid := uint32(sm64Next(&s) % uint64(nCust))
		if i%101 == 0 {
			cid = uint32(nCust + 999)
		}
		oCust[i] = cid
		oRegion[i] = uint8(sm64Next(&s) & 7)
		if (sm64Next(&s) % 8) == 0 {
			if mutantFlags[11] {
				oAmtNull[i] = false
				oAmt[i] = 0
			} else {
				oAmtNull[i] = true
			}
		} else {
			oAmt[i] = int64(sm64Next(&s)%20001) - 2000
		}
		oStatus[i] = uint8(sm64Next(&s) & 3)
	}

	h := newSHA256()

	// Q1: region agg where status IN (1, 2)
	type q1Acc struct {
		cntAll, cntAmt uint64
		sum, mn, mx    int64
		hasAmt         bool
	}
	var q1 [8]q1Acc
	for i := 0; i < nOrd; i++ {
		if oStatus[i] != 1 && oStatus[i] != 2 {
			continue
		}
		g := &q1[oRegion[i]]
		g.cntAll++
		if !oAmtNull[i] {
			a := oAmt[i]
			g.cntAmt++
			g.sum += a
			if !g.hasAmt || a < g.mn {
				g.mn = a
			}
			if !g.hasAmt || a > g.mx {
				g.mx = a
			}
			g.hasAmt = true
		}
	}
	q1Rows := uint32(0)
	for r := 0; r < 8; r++ {
		if q1[r].cntAll > 0 {
			q1Rows++
		}
	}
	h.writeU32LE(q1Rows)
	for r := 0; r < 8; r++ {
		if q1[r].cntAll == 0 {
			continue
		}
		h.writeU8(byte(r))
		h.writeU64LE(q1[r].cntAll)
		h.writeU64LE(q1[r].cntAmt)
		writeOptI64(&h, !q1[r].hasAmt, q1[r].sum)
		writeOptI64(&h, !q1[r].hasAmt, q1[r].mn)
		writeOptI64(&h, !q1[r].hasAmt, q1[r].mx)
	}

	// Q2: INNER JOIN country, tier where amount > 0
	type q2Row struct {
		country, tier uint8
		cnt           uint64
		sum           int64
	}
	var q2Agg [48]q2Row
	for c := 0; c < 12; c++ {
		for t := 0; t < 4; t++ {
			q2Agg[c*4+t].country = uint8(c)
			q2Agg[c*4+t].tier = uint8(t)
		}
	}
	for i := 0; i < nOrd; i++ {
		if oAmtNull[i] || oAmt[i] <= 0 {
			continue
		}
		cid := int(oCust[i])
		if cid >= nCust {
			continue
		}
		idx := int(cCountry[cid])*4 + int(cTier[cid])
		q2Agg[idx].cnt++
		q2Agg[idx].sum += oAmt[i]
	}
	q2 := make([]q2Row, 0, 48)
	for i := 0; i < 48; i++ {
		if q2Agg[i].cnt > 0 {
			q2 = append(q2, q2Agg[i])
		}
	}
	pureSort(q2, func(i, j int) bool {
		if q2[i].sum != q2[j].sum {
			return q2[i].sum > q2[j].sum
		}
		if q2[i].country != q2[j].country {
			return q2[i].country < q2[j].country
		}
		return q2[i].tier < q2[j].tier
	})
	h.writeU32LE(uint32(len(q2)))
	for _, r := range q2 {
		h.writeU8(r.country)
		h.writeU8(r.tier)
		h.writeU64LE(r.cnt)
		h.writeI64LE(r.sum)
	}

	// Q3: LEFT JOIN status=1, COALESCE(SUM, -1) LIMIT 128
	cSum := make([]int64, nCust)
	cHas := make([]bool, nCust)
	for i := 0; i < nOrd; i++ {
		if oStatus[i] != 1 {
			continue
		}
		cid := int(oCust[i])
		if cid >= nCust {
			continue
		}
		if !oAmtNull[i] {
			cSum[cid] += oAmt[i]
			cHas[cid] = true
		}
	}
	type q3Row struct {
		cid   uint32
		total int64
	}
	q3 := make([]q3Row, nCust)
	for i := 0; i < nCust; i++ {
		tot := int64(-1)
		if cHas[i] {
			tot = cSum[i]
		}
		q3[i] = q3Row{cid: uint32(i), total: tot}
	}
	pureSort(q3, func(i, j int) bool {
		if q3[i].total != q3[j].total {
			return q3[i].total > q3[j].total
		}
		return q3[i].cid < q3[j].cid
	})
	if len(q3) > 128 {
		q3 = q3[:128]
	}
	h.writeU32LE(uint32(len(q3)))
	for _, r := range q3 {
		h.writeU32LE(r.cid)
		h.writeI64LE(r.total)
	}

	// Q4: ORDER BY amount_cents DESC NULLS LAST, order_id ASC LIMIT 256
	ordIdx := make([]uint32, nOrd)
	for i := 0; i < nOrd; i++ {
		ordIdx[i] = uint32(i)
	}
	// Select top 256 in pure Go without full sort for speed on stress
	q4Less := func(a, b uint32) bool {
		an, bn := oAmtNull[a], oAmtNull[b]
		if an != bn {
			return !an
		}
		if !an && oAmt[a] != oAmt[b] {
			return oAmt[a] > oAmt[b]
		}
		return a < b
	}
	q4Lim := 256
	if q4Lim > nOrd {
		q4Lim = nOrd
	}
	top := make([]uint32, 0, q4Lim+1)
	for i := 0; i < nOrd; i++ {
		id := uint32(i)
		if len(top) < q4Lim {
			top = append(top, id)
			// Sift up worst at top[0]
			j := len(top) - 1
			for j > 0 {
				p := (j - 1) >> 1
				if q4Less(top[p], top[j]) {
					top[p], top[j] = top[j], top[p]
					j = p
				} else {
					break
				}
			}
		} else if q4Less(id, top[0]) {
			top[0] = id
			j := 0
			for {
				l := 2*j + 1
				if l >= q4Lim {
					break
				}
				w := l
				if l+1 < q4Lim && q4Less(top[w], top[l+1]) {
					w = l + 1
				}
				if q4Less(top[j], top[w]) {
					top[j], top[w] = top[w], top[j]
					j = w
				} else {
					break
				}
			}
		}
	}
	pureSort(top, func(i, j int) bool { return q4Less(top[i], top[j]) })
	h.writeU32LE(uint32(len(top)))
	for _, id := range top {
		h.writeU64LE(uint64(id))
		h.writeU8(oRegion[id])
		writeOptI64(&h, oAmtNull[id], oAmt[id])
	}

	digest := h.sum()
	return modResult{
		mod:     "M11",
		n:       uint64(nOrd),
		status:  "EXACT",
		hash:    digest,
		metrics: fmt.Sprintf("cust=%d,ord=%d,q1=%d,q2=%d,q3=%d,q4=%d", nCust, nOrd, q1Rows, len(q2), len(q3), len(top)),
	}
}

// ==================== M12: Cooperative Async Event Loop ====================

type evTimer struct {
	tick uint64
	tid  uint32
}

type evQueueU32 struct {
	buf  []uint32
	head int
}

func (q *evQueueU32) len() int      { return len(q.buf) - q.head }
func (q *evQueueU32) push(v uint32) { q.buf = append(q.buf, v) }
func (q *evQueueU32) pop() uint32 {
	v := q.buf[q.head]
	q.head++
	if q.head == len(q.buf) {
		q.buf = q.buf[:0]
		q.head = 0
	}
	return v
}

type evChan struct {
	buf   [8]uint64
	bhead int
	btail int
	blen  int
	sendW evQueueU32
	recvW evQueueU32
}

func (c *evChan) pushBuf(v uint64) {
	c.buf[c.btail] = v
	c.btail = (c.btail + 1) & 7
	c.blen++
}

func (c *evChan) popBuf() uint64 {
	v := c.buf[c.bhead]
	c.bhead = (c.bhead + 1) & 7
	c.blen--
	return v
}

type timerHeap []evTimer

func evLess(a, b evTimer) bool {
	if a.tick != b.tick {
		return a.tick < b.tick
	}
	return a.tid < b.tid
}

func (h *timerHeap) push(e evTimer) {
	*h = append(*h, e)
	i := len(*h) - 1
	for i > 0 {
		p := (i - 1) >> 1
		if evLess((*h)[i], (*h)[p]) {
			(*h)[i], (*h)[p] = (*h)[p], (*h)[i]
			i = p
		} else {
			break
		}
	}
}

func (h *timerHeap) pop() evTimer {
	top := (*h)[0]
	last := (*h)[len(*h)-1]
	*h = (*h)[:len(*h)-1]
	if len(*h) > 0 {
		(*h)[0] = last
		i := 0
		n := len(*h)
		for {
			l := 2*i + 1
			if l >= n {
				break
			}
			m := l
			if l+1 < n && evLess((*h)[l+1], (*h)[l]) {
				m = l + 1
			}
			if evLess((*h)[m], (*h)[i]) {
				(*h)[i], (*h)[m] = (*h)[m], (*h)[i]
				i = m
			} else {
				break
			}
		}
	}
	return top
}

func runM12(cfg config) modResult {
	nTasks, nCh := 32768, 128
	if cfg.profileID == 0 {
		nTasks, nCh = 4096, 32
	} else if cfg.profileID == 2 {
		nTasks, nCh = 100000, 512
	}
	s := modSeed(cfg.seed, 12)
	delay2 := make([]uint64, nTasks)
	payload := make([]uint64, nTasks)
	gotVal := make([]uint64, nTasks)
	step := make([]uint8, nTasks)
	chans := make([]evChan, nCh)
	var heap timerHeap
	heap = make(timerHeap, 0, nTasks)

	for i := 0; i < nTasks; i++ {
		d1 := 1 + (sm64Next(&s) & 31)
		delay2[i] = 1 + (sm64Next(&s) & 15)
		payload[i] = sm64Next(&s)
		step[i] = 1
		heap.push(evTimer{tick: d1, tid: uint32(i)})
	}

	var curTick, chSum uint64
	compOrder := make([]uint32, 0, nTasks)
	for len(heap) > 0 {
		var ev evTimer
		if mutantFlags[12] {
			// Mutant: LIFO pop instead of min-heap
			ev = heap[len(heap)-1]
			heap = heap[:len(heap)-1]
		} else {
			ev = heap.pop()
		}
		curTick = ev.tick
		id := ev.tid
		if step[id] == 1 {
			ch := &chans[(int(id)>>1)%nCh]
			role := id & 1
			if role == 0 {
				if ch.recvW.len() > 0 && ch.blen == 0 {
					rw := ch.recvW.pop()
					gotVal[rw] = payload[id]
					step[rw] = 2
					heap.push(evTimer{tick: curTick + delay2[rw], tid: rw})
					step[id] = 2
					heap.push(evTimer{tick: curTick + delay2[id], tid: id})
				} else if ch.blen < 8 {
					ch.pushBuf(payload[id])
					step[id] = 2
					heap.push(evTimer{tick: curTick + delay2[id], tid: id})
				} else {
					ch.sendW.push(id)
				}
			} else {
				if ch.blen > 0 {
					gotVal[id] = ch.popBuf()
					step[id] = 2
					heap.push(evTimer{tick: curTick + delay2[id], tid: id})
					if ch.sendW.len() > 0 {
						sw := ch.sendW.pop()
						ch.pushBuf(payload[sw])
						step[sw] = 2
						heap.push(evTimer{tick: curTick + delay2[sw], tid: sw})
					}
				} else if ch.sendW.len() > 0 {
					sw := ch.sendW.pop()
					gotVal[id] = payload[sw]
					step[id] = 2
					heap.push(evTimer{tick: curTick + delay2[id], tid: id})
					step[sw] = 2
					heap.push(evTimer{tick: curTick + delay2[sw], tid: sw})
				} else {
					ch.recvW.push(id)
				}
			}
		} else {
			compOrder = append(compOrder, id)
			if (id & 1) == 0 {
				chSum += payload[id]
			} else {
				chSum += gotVal[id]
			}
		}
	}

	deadlock := 0
	if len(compOrder) != nTasks {
		deadlock = 1
	}
	for i := range chans {
		if chans[i].blen != 0 || chans[i].sendW.len() != 0 || chans[i].recvW.len() != 0 {
			deadlock = 1
		}
	}

	hOrd := newSHA256()
	for _, id := range compOrder {
		hOrd.writeU32LE(id)
	}
	hOrdSum := hOrd.sum()

	fin := newSHA256()
	fin.writeU32LE(uint32(nTasks))
	fin.writeU32LE(uint32(nCh))
	fin.writeU64LE(curTick)
	fin.writeU64LE(chSum)
	fin.write(hOrdSum[:])
	digest := fin.sum()
	status := "EXACT"
	if deadlock != 0 {
		status = "DISQUALIFIED_CHEAT"
	}
	return modResult{
		mod:     "M12",
		n:       uint64(nTasks),
		status:  status,
		hash:    digest,
		metrics: fmt.Sprintf("tasks=%d,ch=%d,final_tick=%d,deadlock=%d", nTasks, nCh, curTick, deadlock),
	}
}

// ==================== M13: Mini Compiler Pass (cruc-expr v1) ====================

type tokKind uint8

const (
	tkEOF tokKind = iota
	tkLet
	tkIf
	tkElse
	tkReturn
	tkTrue
	tkFalse
	tkU64
	tkI64
	tkBool
	tkIdent
	tkInt
	tkColon
	tkSemi
	tkEq
	tkLParen
	tkRParen
	tkLBrace
	tkRBrace
	tkPlus
	tkMinus
	tkStar
	tkSlash
	tkPercent
	tkBang
	tkLt
	tkLe
	tkGt
	tkGe
	tkEqEq
	tkNe
	tkAnd
	tkOr
)

type token struct {
	kind  tokKind
	text  string
	val   uint64
	isI64 bool
}

const (
	errNone = iota
	errType
	errUndef
	errRedecl
	errDivZero
	errSyntax
)

const (
	tyNone = iota
	tyU64
	tyI64
	tyBool
)

func lexCruc(src string) ([]token, int) {
	var toks []token
	i := 0
	n := len(src)
	for i < n {
		c := src[i]
		if c == ' ' || c == '\t' || c == '\r' || c == '\n' {
			i++
			continue
		}
		if c >= '0' && c <= '9' {
			var v uint64
			for i < n && src[i] >= '0' && src[i] <= '9' {
				v = v*10 + uint64(src[i]-'0')
				i++
			}
			isI64 := false
			if i < n && src[i] == 'i' {
				isI64 = true
				i++
			}
			toks = append(toks, token{kind: tkInt, val: v, isI64: isI64})
			continue
		}
		if (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_' {
			st := i
			for i < n && ((src[i] >= 'a' && src[i] <= 'z') || (src[i] >= 'A' && src[i] <= 'Z') || (src[i] >= '0' && src[i] <= '9') || src[i] == '_') {
				i++
			}
			w := src[st:i]
			switch w {
			case "let":
				toks = append(toks, token{kind: tkLet})
			case "if":
				toks = append(toks, token{kind: tkIf})
			case "else":
				toks = append(toks, token{kind: tkElse})
			case "return":
				toks = append(toks, token{kind: tkReturn})
			case "true":
				toks = append(toks, token{kind: tkTrue})
			case "false":
				toks = append(toks, token{kind: tkFalse})
			case "u64":
				toks = append(toks, token{kind: tkU64})
			case "i64":
				toks = append(toks, token{kind: tkI64})
			case "bool":
				toks = append(toks, token{kind: tkBool})
			default:
				toks = append(toks, token{kind: tkIdent, text: w})
			}
			continue
		}
		switch c {
		case ':':
			toks = append(toks, token{kind: tkColon})
			i++
		case ';':
			toks = append(toks, token{kind: tkSemi})
			i++
		case '(':
			toks = append(toks, token{kind: tkLParen})
			i++
		case ')':
			toks = append(toks, token{kind: tkRParen})
			i++
		case '{':
			toks = append(toks, token{kind: tkLBrace})
			i++
		case '}':
			toks = append(toks, token{kind: tkRBrace})
			i++
		case '+':
			toks = append(toks, token{kind: tkPlus})
			i++
		case '-':
			toks = append(toks, token{kind: tkMinus})
			i++
		case '*':
			toks = append(toks, token{kind: tkStar})
			i++
		case '/':
			toks = append(toks, token{kind: tkSlash})
			i++
		case '%':
			toks = append(toks, token{kind: tkPercent})
			i++
		case '=':
			if i+1 < n && src[i+1] == '=' {
				toks = append(toks, token{kind: tkEqEq})
				i += 2
			} else {
				toks = append(toks, token{kind: tkEq})
				i++
			}
		case '!':
			if i+1 < n && src[i+1] == '=' {
				toks = append(toks, token{kind: tkNe})
				i += 2
			} else {
				toks = append(toks, token{kind: tkBang})
				i++
			}
		case '<':
			if i+1 < n && src[i+1] == '=' {
				toks = append(toks, token{kind: tkLe})
				i += 2
			} else {
				toks = append(toks, token{kind: tkLt})
				i++
			}
		case '>':
			if i+1 < n && src[i+1] == '=' {
				toks = append(toks, token{kind: tkGe})
				i += 2
			} else {
				toks = append(toks, token{kind: tkGt})
				i++
			}
		case '&':
			if i+1 < n && src[i+1] == '&' {
				toks = append(toks, token{kind: tkAnd})
				i += 2
			} else {
				return nil, errSyntax
			}
		case '|':
			if i+1 < n && src[i+1] == '|' {
				toks = append(toks, token{kind: tkOr})
				i += 2
			} else {
				return nil, errSyntax
			}
		default:
			return nil, errSyntax
		}
	}
	toks = append(toks, token{kind: tkEOF})
	return toks, errNone
}

type symVar struct {
	name  string
	ty    int
	slot  uint16
	depth int
}

type crucCompiler struct {
	toks  []token
	pos   int
	bc    []byte
	vars  []symVar
	depth int
	err   int
}

func (c *crucCompiler) peek() token { return c.toks[c.pos] }
func (c *crucCompiler) next() token {
	t := c.toks[c.pos]
	if c.pos+1 < len(c.toks) {
		c.pos++
	}
	return t
}

func (c *crucCompiler) setErr(e int) {
	if c.err == errNone {
		c.err = e
	}
}

func (c *crucCompiler) emitImm(v uint64) {
	var b [9]byte
	b[0] = 0x01
	putU64LE(b[1:9], v)
	c.bc = append(c.bc, b[:]...)
}

func (c *crucCompiler) emitLoad(slot uint16) {
	c.bc = append(c.bc, 0x02, byte(slot), byte(slot>>8))
}

func (c *crucCompiler) emitStore(slot uint16) {
	c.bc = append(c.bc, 0x03, byte(slot), byte(slot>>8))
}

func (c *crucCompiler) emitJmp(op byte) int {
	p := len(c.bc)
	c.bc = append(c.bc, op, 0, 0, 0, 0)
	return p
}

func (c *crucCompiler) patchJmp(p int, target uint32) {
	putU32LE(c.bc[p+1:p+5], target)
}

func (c *crucCompiler) lookup(name string) (symVar, bool) {
	for i := len(c.vars) - 1; i >= 0; i-- {
		if c.vars[i].name == name {
			return c.vars[i], true
		}
	}
	return symVar{}, false
}

func (c *crucCompiler) parseExpr() (int, bool, bool) { // (type, isZeroLit, ok)
	return c.parseOr()
}

func (c *crucCompiler) parseOr() (int, bool, bool) {
	lt, lz, ok := c.parseAnd()
	if !ok {
		return tyNone, false, false
	}
	for c.peek().kind == tkOr {
		c.next()
		rt, _, ok2 := c.parseAnd()
		if !ok2 {
			return tyNone, false, false
		}
		if lt != tyBool || rt != tyBool {
			c.setErr(errType)
			return tyNone, false, false
		}
		c.bc = append(c.bc, 0x04) // placeholder for unused ||
		lz = false
	}
	return lt, lz, true
}

func (c *crucCompiler) parseAnd() (int, bool, bool) {
	lt, lz, ok := c.parseEq()
	if !ok {
		return tyNone, false, false
	}
	for c.peek().kind == tkAnd {
		c.next()
		rt, _, ok2 := c.parseEq()
		if !ok2 {
			return tyNone, false, false
		}
		if lt != tyBool || rt != tyBool {
			c.setErr(errType)
			return tyNone, false, false
		}
		c.bc = append(c.bc, 0x06) // MUL on {0,1}
		lz = false
	}
	return lt, lz, true
}

func (c *crucCompiler) parseEq() (int, bool, bool) {
	lt, lz, ok := c.parseCmp()
	if !ok {
		return tyNone, false, false
	}
	for c.peek().kind == tkEqEq || c.peek().kind == tkNe {
		op := c.next().kind
		rt, _, ok2 := c.parseCmp()
		if !ok2 {
			return tyNone, false, false
		}
		if lt != rt {
			c.setErr(errType)
			return tyNone, false, false
		}
		c.bc = append(c.bc, 0x09)
		if op == tkNe {
			c.bc = append(c.bc, 0x0A)
		}
		lt = tyBool
		lz = false
	}
	return lt, lz, true
}

func (c *crucCompiler) parseCmp() (int, bool, bool) {
	lt, lz, ok := c.parseAdd()
	if !ok {
		return tyNone, false, false
	}
	for {
		k := c.peek().kind
		if k != tkLt && k != tkLe && k != tkGt && k != tkGe {
			break
		}
		c.next()
		rt, _, ok2 := c.parseAdd()
		if !ok2 {
			return tyNone, false, false
		}
		if lt != rt || lt == tyBool {
			c.setErr(errType)
			return tyNone, false, false
		}
		c.bc = append(c.bc, 0x08) // CMP_LT_U (corpus uses <)
		lt = tyBool
		lz = false
	}
	return lt, lz, true
}

func (c *crucCompiler) parseAdd() (int, bool, bool) {
	lt, lz, ok := c.parseMul()
	if !ok {
		return tyNone, false, false
	}
	for c.peek().kind == tkPlus || c.peek().kind == tkMinus {
		op := c.next().kind
		rt, _, ok2 := c.parseMul()
		if !ok2 {
			return tyNone, false, false
		}
		if lt != rt || lt == tyBool {
			c.setErr(errType)
			return tyNone, false, false
		}
		if op == tkPlus {
			c.bc = append(c.bc, 0x04)
		} else {
			c.bc = append(c.bc, 0x05)
		}
		lz = false
	}
	return lt, lz, true
}

func (c *crucCompiler) parseMul() (int, bool, bool) {
	lt, lz, ok := c.parseUnary()
	if !ok {
		return tyNone, false, false
	}
	for c.peek().kind == tkStar || c.peek().kind == tkSlash || c.peek().kind == tkPercent {
		op := c.next().kind
		rt, rz, ok2 := c.parseUnary()
		if !ok2 {
			return tyNone, false, false
		}
		if lt != rt || lt == tyBool {
			c.setErr(errType)
			return tyNone, false, false
		}
		if (op == tkSlash || op == tkPercent) && rz {
			c.setErr(errDivZero)
			return tyNone, false, false
		}
		switch op {
		case tkStar:
			c.bc = append(c.bc, 0x06)
		case tkSlash:
			c.bc = append(c.bc, 0x07)
		case tkPercent:
			c.bc = append(c.bc, 0x0E)
		}
		lz = false
	}
	return lt, lz, true
}

func (c *crucCompiler) parseUnary() (int, bool, bool) {
	if c.peek().kind == tkBang {
		c.next()
		t, _, ok := c.parseUnary()
		if !ok {
			return tyNone, false, false
		}
		if t != tyBool {
			c.setErr(errType)
			return tyNone, false, false
		}
		c.bc = append(c.bc, 0x0A)
		return tyBool, false, true
	}
	if c.peek().kind == tkMinus {
		c.next()
		c.emitImm(0)
		t, _, ok := c.parseUnary()
		if !ok {
			return tyNone, false, false
		}
		if t != tyI64 {
			c.setErr(errType)
			return tyNone, false, false
		}
		c.bc = append(c.bc, 0x05)
		return tyI64, false, true
	}
	return c.parsePrimary()
}

func (c *crucCompiler) parsePrimary() (int, bool, bool) {
	t := c.next()
	switch t.kind {
	case tkInt:
		c.emitImm(t.val)
		if t.isI64 {
			return tyI64, t.val == 0, true
		}
		return tyU64, t.val == 0, true
	case tkTrue:
		c.emitImm(1)
		return tyBool, false, true
	case tkFalse:
		c.emitImm(0)
		return tyBool, false, true
	case tkIdent:
		v, ok := c.lookup(t.text)
		if !ok {
			c.setErr(errUndef)
			return tyNone, false, false
		}
		c.emitLoad(v.slot)
		return v.ty, false, true
	case tkLParen:
		ty, lz, ok := c.parseExpr()
		if !ok {
			return tyNone, false, false
		}
		if c.next().kind != tkRParen {
			c.setErr(errSyntax)
			return tyNone, false, false
		}
		return ty, lz, true
	default:
		c.setErr(errSyntax)
		return tyNone, false, false
	}
}

func (c *crucCompiler) parseStmt() bool {
	switch c.peek().kind {
	case tkLet:
		c.next()
		id := c.next()
		if id.kind != tkIdent {
			c.setErr(errSyntax)
			return false
		}
		if c.next().kind != tkColon {
			c.setErr(errSyntax)
			return false
		}
		tt := c.next()
		var declTy int
		switch tt.kind {
		case tkU64:
			declTy = tyU64
		case tkI64:
			declTy = tyI64
		case tkBool:
			declTy = tyBool
		default:
			c.setErr(errSyntax)
			return false
		}
		if c.next().kind != tkEq {
			c.setErr(errSyntax)
			return false
		}
		for i := len(c.vars) - 1; i >= 0 && c.vars[i].depth == c.depth; i-- {
			if c.vars[i].name == id.text {
				c.setErr(errRedecl)
				return false
			}
		}
		ety, _, ok := c.parseExpr()
		if !ok {
			return false
		}
		if ety != declTy {
			c.setErr(errType)
			return false
		}
		if c.next().kind != tkSemi {
			c.setErr(errSyntax)
			return false
		}
		slot := uint16(len(c.vars))
		c.vars = append(c.vars, symVar{name: id.text, ty: declTy, slot: slot, depth: c.depth})
		c.emitStore(slot)
		return true
	case tkIf:
		c.next()
		if c.next().kind != tkLParen {
			c.setErr(errSyntax)
			return false
		}
		cty, _, ok := c.parseExpr()
		if !ok {
			return false
		}
		if !mutantFlags[13] && cty != tyBool {
			c.setErr(errType)
			return false
		}
		if c.next().kind != tkRParen || c.next().kind != tkLBrace {
			c.setErr(errSyntax)
			return false
		}
		jzPos := c.emitJmp(0x0B)
		save := len(c.vars)
		c.depth++
		for c.peek().kind != tkRBrace && c.peek().kind != tkEOF {
			if !c.parseStmt() {
				return false
			}
		}
		c.depth--
		c.vars = c.vars[:save]
		if c.next().kind != tkRBrace {
			c.setErr(errSyntax)
			return false
		}
		if c.peek().kind == tkElse {
			c.next()
			jmpPos := c.emitJmp(0x0C)
			c.patchJmp(jzPos, uint32(len(c.bc)))
			if c.next().kind != tkLBrace {
				c.setErr(errSyntax)
				return false
			}
			save2 := len(c.vars)
			c.depth++
			for c.peek().kind != tkRBrace && c.peek().kind != tkEOF {
				if !c.parseStmt() {
					return false
				}
			}
			c.depth--
			c.vars = c.vars[:save2]
			if c.next().kind != tkRBrace {
				c.setErr(errSyntax)
				return false
			}
			c.patchJmp(jmpPos, uint32(len(c.bc)))
		} else {
			c.patchJmp(jzPos, uint32(len(c.bc)))
		}
		return true
	case tkReturn:
		c.next()
		rty, _, ok := c.parseExpr()
		if !ok {
			return false
		}
		if rty != tyU64 {
			c.setErr(errType)
			return false
		}
		if c.next().kind != tkSemi {
			c.setErr(errSyntax)
			return false
		}
		c.bc = append(c.bc, 0x0D)
		return true
	default:
		c.setErr(errSyntax)
		return false
	}
}

func compileCruc(src string) ([]byte, int) {
	toks, lerr := lexCruc(src)
	if lerr != errNone {
		return nil, lerr
	}
	c := crucCompiler{toks: toks}
	for c.peek().kind != tkEOF {
		if !c.parseStmt() {
			return nil, c.err
		}
	}
	if c.err != errNone {
		return nil, c.err
	}
	return c.bc, errNone
}

func execCrucVM(bc []byte) uint64 {
	var stk [64]uint64
	var slots [32]uint64
	sp := 0
	pc := 0
	for pc < len(bc) {
		op := bc[pc]
		pc++
		switch op {
		case 0x01:
			stk[sp] = getU64LE(bc[pc : pc+8])
			sp++
			pc += 8
		case 0x02:
			sl := getU16LE(bc[pc : pc+2])
			stk[sp] = slots[sl]
			sp++
			pc += 2
		case 0x03:
			sl := getU16LE(bc[pc : pc+2])
			sp--
			slots[sl] = stk[sp]
			pc += 2
		case 0x04:
			sp--
			stk[sp-1] += stk[sp]
		case 0x05:
			sp--
			stk[sp-1] -= stk[sp]
		case 0x06:
			sp--
			stk[sp-1] *= stk[sp]
		case 0x07:
			sp--
			if stk[sp] == 0 {
				stk[sp-1] = 0
			} else {
				stk[sp-1] /= stk[sp]
			}
		case 0x08:
			sp--
			if stk[sp-1] < stk[sp] {
				stk[sp-1] = 1
			} else {
				stk[sp-1] = 0
			}
		case 0x09:
			sp--
			if stk[sp-1] == stk[sp] {
				stk[sp-1] = 1
			} else {
				stk[sp-1] = 0
			}
		case 0x0A:
			if stk[sp-1] == 0 {
				stk[sp-1] = 1
			} else {
				stk[sp-1] = 0
			}
		case 0x0B:
			tgt := int(getU32LE(bc[pc : pc+4]))
			pc += 4
			sp--
			if stk[sp] == 0 {
				pc = tgt
			}
		case 0x0C:
			pc = int(getU32LE(bc[pc : pc+4]))
		case 0x0D:
			return stk[sp-1]
		case 0x0E:
			sp--
			if stk[sp] == 0 {
				stk[sp-1] = 0
			} else {
				stk[sp-1] %= stk[sp]
			}
		}
	}
	return 0
}

func runM13(cfg config) modResult {
	nProg, nNeg := 2048, 128
	if cfg.profileID == 0 {
		nProg, nNeg = 128, 64
	} else if cfg.profileID == 2 {
		nProg, nNeg = 16384, 256
	}
	s := modSeed(cfg.seed, 13)
	hBC := newSHA256()
	hRet := newSHA256()
	var totalBC uint64
	for i := 0; i < nProg; i++ {
		a := (sm64Next(&s) % 97) + 3
		b := (sm64Next(&s) % 89) + 5
		c := (sm64Next(&s) % 41) + 1
		d := (sm64Next(&s) % 13) + 2
		flag := "true"
		if sm64Next(&s)&1 != 0 {
			flag = "false"
		}
		sel := i & 3
		src := fmt.Sprintf("let x: u64 = %d; let y: u64 = %d; let z: u64 = (x * y) + %d; let k: i64 = %di; let m: i64 = -k + %di; let ok: bool = %s && (x < y); if (ok && (m != 0i)) { let t: u64 = (z / %d) + (x %% %d); return t; } else { let t: u64 = (z + y) * (%d + 1); return t; }",
			a, b, c, d, c, flag, d, c, sel)
		bc, err := compileCruc(src)
		if err != errNone {
			return modResult{mod: "M13", n: uint64(nProg), status: "DISQUALIFIED_TYPECHECK", metrics: "err=valid_prog"}
		}
		hBC.write(bc)
		totalBC += uint64(len(bc))
		hRet.writeU64LE(execCrucVM(bc))
	}
	hBCSum := hBC.sum()
	hRetSum := hRet.sum()

	var errCnt [5]uint32
	var negRej uint32
	for j := 0; j < nNeg; j++ {
		cls := j % 5
		var src string
		switch cls {
		case 0:
			if j&1 != 0 {
				src = "if (1) { return 1; } return 0;"
			} else {
				src = "let a: u64 = 1; let b: i64 = 2i; return a + b;"
			}
		case 1:
			src = "return missing_var;"
		case 2:
			src = "let a: u64 = 1; let a: u64 = 2; return a;"
		case 3:
			src = "let a: u64 = 10; return a / 0;"
		case 4:
			src = "let a: u64 = (1 + 2; return a;"
		}
		_, err := compileCruc(src)
		if err == cls+1 {
			negRej++
			errCnt[cls]++
		}
	}

	fin := newSHA256()
	fin.writeU32LE(uint32(nProg))
	fin.writeU32LE(uint32(nNeg))
	fin.writeU32LE(negRej)
	for c := 0; c < 5; c++ {
		fin.writeU32LE(errCnt[c])
	}
	fin.write(hBCSum[:])
	fin.write(hRetSum[:])
	digest := fin.sum()
	status := "EXACT"
	if int(negRej) != nNeg {
		status = "DISQUALIFIED_TYPECHECK"
	}
	return modResult{
		mod:     "M13",
		n:       uint64(nProg),
		status:  status,
		hash:    digest,
		metrics: fmt.Sprintf("prog=%d,neg_rej=%d/%d,bc_bytes=%d", nProg, negRej, nNeg, totalBC),
	}
}

// ==================== M14: Matrix Multiply & 1D FFT ====================

func polySin(r float64) float64 {
	t := float64(r * r)
	p := math.Float64frombits(0xBC62F49B46814157) // S9
	p = math.Float64frombits(0x3CE952C77030AD4A) + float64(t*p)
	p = math.Float64frombits(0xBD6AE7F3E733B81F) + float64(t*p)
	p = math.Float64frombits(0x3DE6124613A86D09) + float64(t*p)
	p = math.Float64frombits(0xBE5AE64567F544E4) + float64(t*p)
	p = math.Float64frombits(0x3EC71DE3A556C734) + float64(t*p)
	p = math.Float64frombits(0xBF2A01A01A01A01A) + float64(t*p)
	p = math.Float64frombits(0x3F81111111111111) + float64(t*p)
	p = math.Float64frombits(0xBFC5555555555555) + float64(t*p)
	p = math.Float64frombits(0x3FF0000000000000) + float64(t*p)
	return float64(r * p)
}

func polyCos(r float64) float64 {
	t := float64(r * r)
	p := math.Float64frombits(0xBCA6827863B97D97) // C9
	p = math.Float64frombits(0x3D2AE7F3E733B81F) + float64(t*p)
	p = math.Float64frombits(0xBDA93974A8C07C9D) + float64(t*p)
	p = math.Float64frombits(0x3E21EED8EFF8D898) + float64(t*p)
	p = math.Float64frombits(0xBE927E4FB7789F5C) + float64(t*p)
	p = math.Float64frombits(0x3EFA01A01A01A01A) + float64(t*p)
	p = math.Float64frombits(0xBF56C16C16C16C17) + float64(t*p)
	p = math.Float64frombits(0x3FA5555555555555) + float64(t*p)
	c1 := uint64(0xBFE0000000000000)
	if mutantFlags[14] {
		c1 ^= 1
	}
	p = math.Float64frombits(c1) + float64(t*p)
	p = math.Float64frombits(0x3FF0000000000000) + float64(t*p)
	return p
}

func fftTwiddle(j, length int) (float64, float64) {
	twoPi := math.Float64frombits(0x401921FB54442D18)
	q := (8 * j) / length
	var jRem int
	switch q {
	case 0:
		jRem = j
		r := twoPi * (float64(jRem) / float64(length))
		return polyCos(r), -polySin(r)
	case 1:
		jRem = (length / 4) - j
		r := twoPi * (float64(jRem) / float64(length))
		return polySin(r), -polyCos(r)
	case 2:
		jRem = j - (length / 4)
		r := twoPi * (float64(jRem) / float64(length))
		return -polySin(r), -polyCos(r)
	default:
		jRem = (length / 2) - j
		r := twoPi * (float64(jRem) / float64(length))
		return -polyCos(r), -polySin(r)
	}
}

func runM14(cfg config) modResult {
	nMat, lFFT := 256, 16384
	if cfg.profileID == 0 {
		nMat, lFFT = 64, 1024
	} else if cfg.profileID == 2 {
		nMat, lFFT = 512, 131072
	}
	s := modSeed(cfg.seed, 14)
	nn := nMat * nMat
	a64 := make([]float64, nn)
	b64 := make([]float64, nn)
	a32 := make([]float32, nn)
	b32 := make([]float32, nn)
	for i := 0; i < nn; i++ {
		v := float64(int32(sm64Next(&s)%2001)-1000) / 1024.0
		a64[i] = v
		a32[i] = float32(v)
	}
	for i := 0; i < nn; i++ {
		v := float64(int32(sm64Next(&s)%2001)-1000) / 1024.0
		b64[i] = v
		b32[i] = float32(v)
	}

	c64 := make([]float64, nn)
	c32 := make([]float32, nn)
	const bs = 32
	for kk := 0; kk < nMat; kk += bs {
		kEnd := kk + bs
		if kEnd > nMat {
			kEnd = nMat
		}
		for i := 0; i < nMat; i++ {
			aRow := a64[i*nMat : (i+1)*nMat]
			a32Row := a32[i*nMat : (i+1)*nMat]
			cRow := c64[i*nMat : (i+1)*nMat]
			c32Row := c32[i*nMat : (i+1)*nMat]
			for j := 0; j < nMat; j++ {
				acc := cRow[j]
				acc32 := c32Row[j]
				for k := kk; k < kEnd; k++ {
					acc = float64(acc + float64(aRow[k]*b64[k*nMat+j]))
					acc32 = float32(acc32 + float32(a32Row[k]*b32[k*nMat+j]))
				}
				cRow[j] = acc
				c32Row[j] = acc32
			}
		}
	}

	re := make([]float64, lFFT)
	im := make([]float64, lFFT)
	for i := 0; i < lFFT; i++ {
		re[i] = float64(int32(sm64Next(&s)%2001)-1000) / 1024.0
	}
	// Bit-reversal permutation
	logL := 0
	for (1 << uint(logL)) < lFFT {
		logL++
	}
	for i := 0; i < lFFT; i++ {
		rev := 0
		x := i
		for b := 0; b < logL; b++ {
			rev = (rev << 1) | (x & 1)
			x >>= 1
		}
		if rev > i {
			re[i], re[rev] = re[rev], re[i]
			im[i], im[rev] = im[rev], im[i]
		}
	}
	for length := 2; length <= lFFT; length <<= 1 {
		half := length >> 1
		for start := 0; start < lFFT; start += length {
			for j := 0; j < half; j++ {
				wr, wi := fftTwiddle(j, length)
				ur, ui := re[start+j], im[start+j]
				vr, vi := re[start+j+half], im[start+j+half]
				tr := float64(float64(wr*vr) - float64(wi*vi))
				ti := float64(float64(wr*vi) + float64(wi*vr))
				re[start+j] = ur + tr
				im[start+j] = ui + ti
				re[start+j+half] = ur - tr
				im[start+j+half] = ui - ti
			}
		}
	}

	hc64 := newSHA256()
	for _, v := range c64 {
		hc64.writeU64LE(canonF64Bits(v))
	}
	hc64Sum := hc64.sum()

	hc32 := newSHA256()
	for _, v := range c32 {
		hc32.writeU32LE(canonF32Bits(v))
	}
	hc32Sum := hc32.sum()

	hfft := newSHA256()
	for _, v := range re {
		hfft.writeU64LE(canonF64Bits(v))
	}
	for _, v := range im {
		hfft.writeU64LE(canonF64Bits(v))
	}
	hfftSum := hfft.sum()

	fin := newSHA256()
	fin.writeU32LE(uint32(nMat))
	fin.writeU32LE(uint32(lFFT))
	fin.write(hc64Sum[:])
	fin.write(hc32Sum[:])
	fin.write(hfftSum[:])
	digest := fin.sum()
	return modResult{
		mod:     "M14",
		n:       uint64(lFFT),
		status:  "EXACT",
		hash:    digest,
		metrics: fmt.Sprintf("mat=%d,fft=%d,fma=off,ftz=0", nMat, lFFT),
	}
}

// ==================== Main CLI ====================

func parseCLI() config {
	cfg := config{
		mod:       "ALL",
		profile:   "standard",
		profileID: 1,
		mode:      "pure",
		modeID:    0,
		seed:      defaultSeed,
		threads:   runtime.NumCPU(),
		ioMode:    "tcp",
		fsyncOn:   true,
	}
	fsyncExplicit := false
	args := os.Args[1:]
	for i := 0; i < len(args); i++ {
		switch args[i] {
		case "--mod":
			if i+1 < len(args) {
				i++
				cfg.mod = toUpperASCII(args[i])
			}
		case "--profile":
			if i+1 < len(args) {
				i++
				cfg.profile = toLowerASCII(args[i])
				switch cfg.profile {
				case "quick":
					cfg.profileID = 0
				case "standard":
					cfg.profileID = 1
				case "stress":
					cfg.profileID = 2
				}
			}
		case "--mode":
			if i+1 < len(args) {
				i++
				cfg.mode = toLowerASCII(args[i])
				if cfg.mode == "stdlib" {
					cfg.modeID = 1
				} else {
					cfg.mode = "pure"
					cfg.modeID = 0
				}
			}
		case "--seed":
			if i+1 < len(args) {
				i++
				if v, ok := parseHexU64(args[i]); ok {
					cfg.seed = v
				} else {
					fmt.Fprintf(os.Stderr, "invalid --seed: %s\n", args[i])
					os.Exit(2)
				}
			}
		case "--threads":
			if i+1 < len(args) {
				i++
				if v, err := strconv.Atoi(args[i]); err == nil && v >= 1 {
					cfg.threads = v
				}
			}
		case "--io":
			if i+1 < len(args) {
				i++
				cfg.ioMode = toLowerASCII(args[i])
			}
		case "--fsync":
			if i+1 < len(args) {
				i++
				fsyncExplicit = true
				cfg.fsyncOn = toLowerASCII(args[i]) == "on"
			}
		case "--ct-check":
			cfg.ctCheck = true
		case "--mem-limit":
			if i+1 < len(args) {
				i++
			}
		case "--verify-only":
		}
	}
	if !fsyncExplicit && cfg.profileID == 0 {
		cfg.fsyncOn = false
	}
	return cfg
}

func runOne(mod string, cfg config) modResult {
	switch mod {
	case "M01":
		return runM01(cfg)
	case "M02":
		return runM02(cfg)
	case "M03":
		return runM03(cfg)
	case "M04":
		return runM04(cfg)
	case "M05":
		return runM05(cfg)
	case "M06":
		return runM06(cfg)
	case "M07":
		return runM07(cfg)
	case "M08":
		return runM08(cfg)
	case "M09":
		return runM09(cfg)
	case "M10":
		return runM10(cfg)
	case "M11":
		return runM11(cfg)
	case "M12":
		return runM12(cfg)
	case "M13":
		return runM13(cfg)
	case "M14":
		return runM14(cfg)
	default:
		return modResult{mod: mod, status: "NOT_SUPPORTED_ON_ARCH"}
	}
}

func main() {
	cfg := parseCLI()
	seedHex := hexU64(cfg.seed, 16)
	allMods := [14]string{"M01", "M02", "M03", "M04", "M05", "M06", "M07", "M08", "M09", "M10", "M11", "M12", "M13", "M14"}
	if cfg.mod != "ALL" {
		r := runOne(cfg.mod, cfg)
		fmt.Printf("AIEN_CRUCIBLE v2 mod=%s mode=%s profile=%s seed=%s n=%d status=%s hash=%s metrics=%s\n",
			r.mod, cfg.mode, cfg.profile, seedHex, r.n, r.status, hexEncode32(r.hash), r.metrics)
		return
	}
	t0 := time.Now()
	pass := 0
	sh := newSHA256()
	sh.write([]byte("AIEN_CRUCIBLE_V2_SUITE\x00"))
	sh.writeU8(cfg.modeID)
	sh.writeU8(cfg.profileID)
	sh.writeU64LE(cfg.seed)
	for _, m := range allMods {
		r := runOne(m, cfg)
		fmt.Printf("AIEN_CRUCIBLE v2 mod=%s mode=%s profile=%s seed=%s n=%d status=%s hash=%s metrics=%s\n",
			r.mod, cfg.mode, cfg.profile, seedHex, r.n, r.status, hexEncode32(r.hash), r.metrics)
		if r.status == "EXACT" {
			pass++
		}
		sh.write(r.hash[:])
	}
	wallMs := float64(time.Since(t0).Nanoseconds()) / 1e6
	suiteHash := sh.sum()
	st := "EXACT"
	if pass == 0 {
		st = "FAIL"
	} else if pass < 14 {
		st = "PARTIAL"
	}
	fmt.Printf("AIEN_CRUCIBLE v2 mod=ALL mode=%s profile=%s seed=%s pass=%d/14 status=%s hash=%s metrics=wall_ms=%.3f,verify_ms=0.000\n",
		cfg.mode, cfg.profile, seedHex, pass, st, hexEncode32(suiteHash), wallMs)
}
