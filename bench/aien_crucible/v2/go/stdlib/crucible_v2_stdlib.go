// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// AIEN Crucible v2.0 - Go 1.24 stdlib competitor (M01..M14).
// Zero external packages; uses idiomatic Go standard library:
//   crypto/sha256, hash/crc32, compress/zlib, encoding/json, encoding/binary,
//   encoding/hex, regexp (RE2 linear-time), math/big, math/bits, container/heap,
//   container/list, sort, bytes, strings, unicode/utf8, sync, sync/atomic, net, os.
// Build: go build -o crucible_v2_go_stdlib ./stdlib
package main

import (
	"bytes"
	"compress/zlib"
	"container/heap"
	"container/list"
	"crypto/sha256"
	"encoding/binary"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"hash"
	"hash/crc32"
	"io"
	"math"
	"math/big"
	"math/bits"
	"net"
	"os"
	"regexp"
	"runtime"
	"sort"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"time"
	"unicode/utf8"
)

const (
	defaultSeed uint64 = 0x4149454E43525543
	sm64Gamma   uint64 = 0x9E3779B97F4A7C15
	sm64Mul1    uint64 = 0xBF58476D1CE4E5B9
	sm64Mul2    uint64 = 0x94D049BB133111EB
)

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

func modSeed(seed, id uint64) uint64 {
	if id == 1 {
		return seed
	}
	return sm64Mix(seed ^ (id * sm64Gamma))
}

func writeU8(h hash.Hash, v byte) { _, _ = h.Write([]byte{v}) }
func writeU32LE(h hash.Hash, v uint32) {
	var b [4]byte
	binary.LittleEndian.PutUint32(b[:], v)
	_, _ = h.Write(b[:])
}
func writeU64LE(h hash.Hash, v uint64) {
	var b [8]byte
	binary.LittleEndian.PutUint64(b[:], v)
	_, _ = h.Write(b[:])
}
func writeI64LE(h hash.Hash, v int64) { writeU64LE(h, uint64(v)) }
func writeLenBytes(h hash.Hash, b []byte) {
	writeU32LE(h, uint32(len(b)))
	_, _ = h.Write(b)
}
func sum32(h hash.Hash) [32]byte {
	var out [32]byte
	copy(out[:], h.Sum(nil))
	return out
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

func isFiniteF32(x float32) bool { return (math.Float32bits(x) & 0x7F800000) != 0x7F800000 }
func isInfF32(x float32) bool    { return (math.Float32bits(x) & 0x7FFFFFFF) == 0x7F800000 }
func isNaNF32(x float32) bool    { return x != x }

func parseHexU64(s string) (uint64, bool) {
	s = strings.TrimPrefix(strings.TrimPrefix(s, "0x"), "0X")
	if len(s) == 0 || len(s) > 16 {
		return 0, false
	}
	v, err := strconv.ParseUint(s, 16, 64)
	return v, err == nil
}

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

// ==================== M01: Bit-Level Core (stdlib crypto/sha256, math/bits, sort) ====================

type key128 struct{ hi, lo uint64 }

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
	for i := range peq {
		peq[i] = sm64Next(&s)
	}
	keys := make([]key128, 0, nFrames)
	var fOvf, fOob, fTag uint64
	var pay [256]byte
	var dec [16]uint64

	for f := uint64(0); f < nFrames; f++ {
		w0 := sm64Next(&s)
		for wi := 0; wi < 31; wi++ {
			binary.LittleEndian.PutUint64(pay[wi*8:], sm64Next(&s))
		}
		hdrOff := w0 & 15
		hdrLen := 64 + ((w0 >> 4) & 127)
		hdrTag := (w0 >> 12) & 3
		if f%17 == 3 {
			hdrOff, hdrLen, hdrTag = 0xFFFFFFFFFFFFFFF8, 24, 1
		} else if f%19 == 5 {
			hdrOff, hdrLen, hdrTag = 200, 80, 2
		} else if f%23 == 7 {
			hdrTag = 4 + (f & 3)
		}
		hdrEnd, carry := bits.Add64(hdrOff, hdrLen, 0)
		if carry != 0 {
			fOvf++
			continue
		}
		if hdrEnd > 248 {
			fOob++
			continue
		}
		if hdrTag >= 4 {
			fTag++
			continue
		}

		bp := hdrOff*8 + (f & 7)
		getBits := func(n uint) uint64 {
			bi := bp >> 3
			sh := uint(bp & 7)
			v := uint64(pay[bi]) | uint64(pay[bi+1])<<8 | uint64(pay[bi+2])<<16
			bp += uint64(n)
			return (v >> sh) & ((uint64(1) << n) - 1)
		}
		rans := uint64(0x10000) | uint64(pay[hdrOff]) | uint64(pay[hdrOff+1])<<8
		rpos := hdrOff + 2
		s1 := hdrTag
		for i := 0; i < 16; i++ {
			flg := getBits(1)
			nib := getBits(4)
			q := uint64(bits.TrailingZeros64(nib | 16))
			rem4 := getBits(4)
			rice := (q << 4) | rem4
			sym := (rans & 4095) >> 8
			rans = 256*(rans>>12) + ((rans & 4095) - (sym << 8))
			for rans < 0x10000 {
				if rpos >= hdrEnd {
					rpos = hdrOff
				}
				rans = (rans << 8) | uint64(pay[rpos])
				rpos++
			}
			db := (rice ^ (sym << 4) ^ (flg * 0x5A)) & 255
			dec[i] = db
			s1 = (s1 * 1315423911) ^ db ^ (rans & 255)
		}

		pv, mv, sc, cls := ^uint64(0), uint64(0), uint64(64), uint64(0)
		for p := hdrOff; p < hdrEnd; p++ {
			b := uint64(pay[p])
			eq := peq[b]
			xv := eq | mv
			xh := (((eq & pv) + pv) ^ pv) | eq
			ph := mv | ^(xh | pv)
			mh := pv & xh
			if (ph>>63)&1 != 0 {
				sc++
			} else if (mh>>63)&1 != 0 {
				sc--
			}
			ph = (ph << 1) | 1
			mh <<= 1
			pv = mh | ^(xv | ph)
			mv = ph & xv
			cls = (cls << 5) ^ cls ^ b ^ (b >> 4)
		}
		s3 := pv ^ mv ^ (sc * sm64Gamma) ^ cls

		shift := uint(pay[hdrOff] & 7)
		var dot uint64
		for i := uint64(0); i < 16; i++ {
			pb := pay[hdrOff+2+i]
			j0, j1 := i*2, i*2+1
			a0 := (dec[j0&15] ^ ((j0 * 17) & 255)) - 128
			a1 := (dec[j1&15] ^ ((j1 * 17) & 255)) - 128
			dot += (m01E2M1[pb&15]<<shift)*a0 + (m01E2M1[pb>>4]<<shift)*a1
		}
		qv := (dot ^ s1) & 0xFFFF
		pv4 := (s3 ^ hdrLen) & 0xFFFF
		for step := 0; step < 4; step++ {
			pv4 -= qv >> 2
			qv += (pv4 >> 1) + (dot & 63)
		}
		s4 := dot ^ (qv * sm64Mul1) ^ (pv4 * sm64Mul2)
		keys = append(keys, key128{s1 ^ s3, s4 ^ ((f << 32) | hdrLen)})
	}

	m := uint64(len(keys))
	state := make([]byte, m)
	stk := make([]uint64, 0, 1024)
	var fCyc, s5Gh uint64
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
				s5Gh += x * sm64Gamma
				x = (keys[x].hi ^ keys[x].lo) % m
				if x == cur {
					break
				}
			}
			fCyc += clen
		}
		for _, nd := range stk {
			state[nd] = 2
		}
	}

	sort.Slice(keys, func(i, j int) bool {
		if keys[i].hi != keys[j].hi {
			return keys[i].hi < keys[j].hi
		}
		return keys[i].lo < keys[j].lo
	})

	var s6Xor uint64
	var op [16]byte
	var im [16]uint64
	for k := range keys {
		kh, kl := keys[k].hi, keys[k].lo
		xr := kh ^ kl
		for i := 0; i < 8; i++ {
			op[i] = byte((kh >> uint(i*8)) & 15)
			op[i+8] = byte((kl >> uint(i*8)) & 15)
			im[i] = (xr >> uint(i*4)) & 255
			im[i+8] = im[i]
		}
		op[15] = 15
		r0, r1 := kh, kl
		gm := sm64Gamma
		r2 := r0 ^ (2 * gm)
		r3 := r1 ^ (3 * gm)
		r4 := r2 ^ (4 * gm)
		r5 := r3 ^ (5 * gm)
		r6 := r4 ^ (6 * gm)
		r7 := r5 ^ (7 * gm)
		ip := uint64(0)
		for steps := 0; steps < 64; steps++ {
			o, imm := op[ip&15], im[ip&15]
			switch o {
			case 0:
				r0 = r0 + r1 + imm
				ip++
			case 1:
				r1 = (r1 - r2) ^ imm
				ip++
			case 2:
				r2 = bits.RotateLeft64(r2^r3, int((imm&31)+1))
				ip++
			case 3:
				r3 = bits.RotateLeft64(r3+r4, -int((imm&31)+1))
				ip++
			case 4:
				r4 = r4 * (r5 | 1)
				ip++
			case 5:
				r5 = (r5 ^ (r6 >> uint(imm&7))) + imm
				ip++
			case 6:
				r6 = r6 + (r7 & 0xFFFF) + imm
				ip++
			case 7:
				r7 = (r7 ^ r0) + uint64(bits.LeadingZeros64(r1|1))
				ip++
			case 8:
				r0 = (r0 ^ r4) + uint64(bits.TrailingZeros64(r2|1))
				ip++
			case 9:
				r1 = r1 + (r3 ^ r6)
				ip++
			case 10:
				t := r0
				r0, r2, r4, r6 = r2, r4, r6, t^imm
				ip++
			case 11:
				t := r1
				r1, r3, r5, r7 = r3, r5, r7, t+imm
				ip++
			case 12:
				if r0 < r1 {
					r2 += imm
				} else {
					r2 ^= imm
				}
				ip++
			case 13:
				r3 = (r3 ^ (r3 >> 17)) * sm64Mul1
				ip++
			case 14:
				if (r0 & 3) != 0 {
					ip = (ip + 1 + (imm & 3)) & 15
				} else {
					ip = (ip + 1) & 15
				}
			default:
				steps = 64
			}
		}
		vo := r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7
		keys[k].lo ^= vo
		s6Xor ^= vo
	}

	root := sha256.New()
	writeU64LE(root, nFrames)
	writeU64LE(root, m)
	writeU64LE(root, fOvf)
	writeU64LE(root, fOob)
	writeU64LE(root, fTag)
	writeU64LE(root, fCyc)
	writeU64LE(root, s5Gh)
	writeU64LE(root, s6Xor)
	var blk [1024]byte
	for off := uint64(0); off < m; off += 64 {
		clear(blk[:])
		lim := m - off
		if lim > 64 {
			lim = 64
		}
		for i := uint64(0); i < lim; i++ {
			binary.LittleEndian.PutUint64(blk[i*16:], keys[off+i].hi)
			binary.LittleEndian.PutUint64(blk[i*16+8:], keys[off+i].lo)
		}
		ld := sha256.Sum256(blk[:])
		_, _ = root.Write(ld[:])
	}
	digest := sum32(root)
	hx := hex.EncodeToString(digest[:])
	return modResult{
		mod:     "M01",
		n:       nFrames,
		status:  "EXACT",
		hash:    digest,
		metrics: fmt.Sprintf("valid=%d,ovf=%d,oob=%d,tag=%d,cyc=%d,v1_root=%s", m, fOvf, fOob, fTag, fCyc, hx),
	}
}

// ==================== M02: UTF-8, JSON (encoding/json + unicode/utf8) & HTTP ====================

func checkStrictJSONGuards(b []byte) bool {
	if !utf8.Valid(b) {
		return false
	}
	// Reject lone \u surrogates, depth > 64, leading zeros, trailing commas, unescaped control chars
	depth := 0
	inStr := false
	for i := 0; i < len(b); i++ {
		c := b[i]
		if inStr {
			if c < 0x20 {
				return false
			}
			if c == '\\' {
				i++
				if i >= len(b) {
					return false
				}
				if b[i] == 'u' {
					if i+4 >= len(b) {
						return false
					}
					u1, err := strconv.ParseUint(string(b[i+1:i+5]), 16, 32)
					if err != nil {
						return false
					}
					i += 4
					if u1 >= 0xD800 && u1 <= 0xDBFF {
						if i+6 >= len(b) || b[i+1] != '\\' || b[i+2] != 'u' {
							return false
						}
						u2, err := strconv.ParseUint(string(b[i+3:i+7]), 16, 32)
						if err != nil || u2 < 0xDC00 || u2 > 0xDFFF {
							return false
						}
						i += 6
					} else if u1 >= 0xDC00 && u1 <= 0xDFFF {
						return false
					}
				}
			} else if c == '"' {
				inStr = false
			}
			continue
		}
		switch c {
		case '"':
			inStr = true
		case '{', '[':
			depth++
			if depth > 64 {
				return false
			}
		case '}', ']':
			depth--
			if depth < 0 {
				return false
			}
		}
	}
	return !inStr && depth == 0
}

func parseJSONStdlib(b []byte) (any, bool) {
	if !checkStrictJSONGuards(b) {
		return nil, false
	}
	dec := json.NewDecoder(bytes.NewReader(b))
	dec.UseNumber()
	var v any
	if err := dec.Decode(&v); err != nil {
		return nil, false
	}
	var extra any
	if err := dec.Decode(&extra); err != io.EOF {
		return nil, false
	}
	return v, true
}

func hashJSONAny(h hash.Hash, v any) {
	switch x := v.(type) {
	case nil:
		writeU8(h, 0)
	case bool:
		writeU8(h, 1)
		if x {
			writeU8(h, 1)
		} else {
			writeU8(h, 0)
		}
	case json.Number:
		iv, _ := x.Int64()
		writeU8(h, 2)
		writeI64LE(h, iv)
	case string:
		writeU8(h, 3)
		writeLenBytes(h, []byte(x))
	case []any:
		writeU8(h, 4)
		writeU32LE(h, uint32(len(x)))
		for _, el := range x {
			hashJSONAny(h, el)
		}
	case map[string]any:
		writeU8(h, 5)
		writeU32LE(h, uint32(len(x)))
		ks := make([]string, 0, len(x))
		for k := range x {
			ks = append(ks, k)
		}
		sort.Strings(ks)
		for _, k := range ks {
			writeU8(h, 3)
			writeLenBytes(h, []byte(k))
			hashJSONAny(h, x[k])
		}
	}
}

type httpKV struct{ name, val string }

func parseHTTPStdlib(b []byte) (string, string, string, []httpKV, bool) {
	lines := strings.Split(string(b), "\r\n")
	if len(lines) < 2 {
		return "", "", "", nil, false
	}
	for _, ln := range lines {
		if strings.ContainsRune(ln, '\n') || strings.ContainsRune(ln, '\r') {
			return "", "", "", nil, false
		}
	}
	parts := strings.Split(lines[0], " ")
	if len(parts) != 3 || parts[0] == "" || parts[1] == "" || !strings.HasPrefix(parts[2], "HTTP/") {
		return "", "", "", nil, false
	}
	var hdrs []httpKV
	hasCL := false
	clVal := ""
	for i := 1; i < len(lines); i++ {
		if lines[i] == "" {
			break
		}
		colon := strings.IndexByte(lines[i], ':')
		if colon <= 0 {
			return "", "", "", nil, false
		}
		rawName := lines[i][:colon]
		if strings.ContainsAny(rawName, " \t") {
			return "", "", "", nil, false
		}
		name := strings.ToLower(rawName)
		val := strings.Trim(lines[i][colon+1:], " \t")
		if name == "content-length" {
			if hasCL && val != clVal {
				return "", "", "", nil, false
			}
			hasCL = true
			clVal = val
		}
		hdrs = append(hdrs, httpKV{name, val})
	}
	sort.Slice(hdrs, func(i, j int) bool {
		if hdrs[i].name != hdrs[j].name {
			return hdrs[i].name < hdrs[j].name
		}
		return hdrs[i].val < hdrs[j].val
	})
	return parts[0], parts[1], parts[2], hdrs, true
}

func runM02(cfg config) modResult {
	nDocs, nHTTP := uint32(4096), uint32(4096)
	if cfg.profileID == 0 {
		nDocs, nHTTP = 256, 256
	} else if cfg.profileID == 2 {
		nDocs, nHTTP = 65536, 65536
	}
	s := modSeed(cfg.seed, 2)
	hJSON := sha256.New()
	escapes := [5]string{`hi\n\t\"q\"`, `caf\u00e9`, `g\uD83D\uDE00k`, `\u4E2D\u6587`, `a\\b\/c\u0041`}
	var sb strings.Builder
	for i := uint32(0); i < nDocs; i++ {
		d := 1 + (i % 64)
		nWrap := uint32(0)
		if d >= 2 {
			nWrap = d - 2
		}
		rI32 := int32(sm64Next(&s)%200001) - 100000
		nVals := int(4 + (sm64Next(&s) & 7))
		sb.Reset()
		fmt.Fprintf(&sb, `{"id":%d,"nest":`, i)
		for w := uint32(0); w < nWrap; w++ {
			sb.WriteString(`{"n":`)
		}
		fmt.Fprintf(&sb, `{"v":%d}`, rI32)
		for w := uint32(0); w < nWrap; w++ {
			sb.WriteByte('}')
		}
		sb.WriteString(`,"arr":[`)
		for j := 0; j < nVals; j++ {
			if j > 0 {
				sb.WriteByte(',')
			}
			switch sm64Next(&s) & 7 {
			case 0:
				sb.WriteString("null")
			case 1:
				sb.WriteString("true")
			case 2:
				sb.WriteString("false")
			default:
				fmt.Fprintf(&sb, "%d", int32(sm64Next(&s)%1999999)-999999)
			}
		}
		okStr := "true"
		if i&1 != 0 {
			okStr = "false"
		}
		fmt.Fprintf(&sb, `],"txt":"%s","ok":%s,"nil":null}`, escapes[i%5], okStr)
		v, ok := parseJSONStdlib([]byte(sb.String()))
		if !ok {
			return modResult{mod: "M02", n: uint64(nDocs), status: "DISQUALIFIED_UTF8", metrics: "err=valid_json"}
		}
		hashJSONAny(hJSON, v)
	}
	hJSONSum := sum32(hJSON)

	depth65 := []byte(strings.Repeat(`{"a":`, 65) + "1" + strings.Repeat("}", 65))
	badInputs := [][]byte{
		{0xC0, 0xAF}, {0xC1, 0xBF}, {0xE0, 0x80, 0xAF}, {0xE0, 0x9F, 0xBF},
		{0xF0, 0x80, 0x80, 0xAF}, {0xF0, 0x8F, 0xBF, 0xBF}, {0xF8, 0x88, 0x80, 0x80, 0x80}, {0xFC, 0x84, 0x80, 0x80, 0x80, 0x80},
		{0xC2}, {0xE2, 0x82}, {0xF0, 0x9F, 0x98}, {0xE0, 0xA0}, {0xF4, 0x8F}, {0xDF},
		{0xED, 0xA0, 0x80}, {0xED, 0xAD, 0xBF}, {0xED, 0xAE, 0x80}, {0xED, 0xBF, 0xBF},
		{0xED, 0xA0, 0x80, 0xED, 0xB0, 0x80}, {0xED, 0xB0, 0x80},
		{0xF4, 0x90, 0x80, 0x80}, {0xF5, 0x80, 0x80, 0x80}, {0xFE}, {0xFF},
		[]byte(`"\uD800"`), []byte(`"\uDC00"`), []byte(`"\uD800\u0041"`), []byte(`"\u123G"`),
		depth65, []byte(`[1,2,]`), []byte(`[01]`), []byte(`"abc`),
	}
	var badRej, badAcc uint32
	for _, bi := range badInputs {
		if _, ok := parseJSONStdlib(bi); ok {
			badAcc++
		} else {
			badRej++
		}
	}

	hHTTP := sha256.New()
	for i := uint32(0); i < nHTTP; i++ {
		qHex := fmt.Sprintf("%08x", sm64Next(&s)&0xFFFFFFFF)
		nHdr := int(4 + (sm64Next(&s) % 5))
		tHex := fmt.Sprintf("%016x", sm64Next(&s))
		sb.Reset()
		fmt.Fprintf(&sb, "GET /api/v2/item/%d?q=%s HTTP/1.1\r\n", i, qHex)
		for h := 0; h < nHdr; h++ {
			switch h {
			case 0:
				sb.WriteString("Host: crucible.local\r\n")
			case 1:
				fmt.Fprintf(&sb, "Content-Length: %d\r\n", (i*17)&4095)
			case 2:
				sb.WriteString("User-Agent: AIEN/2.0\r\n")
			case 3:
				if i&1 == 0 {
					fmt.Fprintf(&sb, "X-Trace-Id:  %s\t\r\n", tHex)
				} else {
					fmt.Fprintf(&sb, "x-trace-id:  %s\t\r\n", tHex)
				}
			case 4:
				if i&1 == 0 {
					sb.WriteString("Connection: keep-alive\r\n")
				} else {
					sb.WriteString("Connection: close\r\n")
				}
			case 5:
				sb.WriteString("Accept: application/json\r\n")
			case 6:
				fmt.Fprintf(&sb, "X-Shard: %d\r\n", i&15)
			case 7:
				sb.WriteString("Cache-Control: no-cache\r\n")
			}
		}
		sb.WriteString("\r\n")
		m, tgt, ver, hdrs, ok := parseHTTPStdlib([]byte(sb.String()))
		if !ok {
			return modResult{mod: "M02", n: uint64(nDocs), status: "DISQUALIFIED_UTF8", metrics: "err=valid_http"}
		}
		writeLenBytes(hHTTP, []byte(m))
		writeLenBytes(hHTTP, []byte(tgt))
		writeLenBytes(hHTTP, []byte(ver))
		writeU32LE(hHTTP, uint32(len(hdrs)))
		for _, kv := range hdrs {
			writeLenBytes(hHTTP, []byte(kv.name))
			writeLenBytes(hHTTP, []byte(kv.val))
		}
	}
	hHTTPSum := sum32(hHTTP)

	badHTTP := [][]byte{
		[]byte("GET / HTTP/1.1\nHost: a\n\n"),
		[]byte("GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n"),
		[]byte("GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n"),
		[]byte("GET /\r\n\r\n"),
	}
	var hRej, hAcc uint32
	for _, bh := range badHTTP {
		if _, _, _, _, ok := parseHTTPStdlib(bh); ok {
			hAcc++
		} else {
			hRej++
		}
	}

	fin := sha256.New()
	writeU32LE(fin, nDocs)
	writeU32LE(fin, nHTTP)
	writeU32LE(fin, badRej)
	writeU32LE(fin, badAcc)
	writeU32LE(fin, hRej)
	writeU32LE(fin, hAcc)
	_, _ = fin.Write(hJSONSum[:])
	_, _ = fin.Write(hHTTPSum[:])
	digest := sum32(fin)
	status := "EXACT"
	if badRej != 32 || badAcc != 0 || hRej != 4 || hAcc != 0 {
		status = "DISQUALIFIED_UTF8"
	}
	return modResult{
		mod:     "M02",
		n:       uint64(nDocs),
		status:  status,
		hash:    digest,
		metrics: fmt.Sprintf("docs=%d,http=%d,utf8_rej=%d/32,http_rej=%d/4", nDocs, nHTTP, badRej, hRej),
	}
}

// ==================== M03: Built-in map, container/list LRU & B-Tree ====================

const btOrder = 16
const btMaxKeys = 2*btOrder - 1
const btMinKeys = btOrder - 1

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

func newBTree() *btree { return &btree{root: &btNode{leaf: true}} }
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
	copy(z.keys[:btMinKeys], y.keys[btOrder:btMaxKeys])
	copy(z.vals[:btMinKeys], y.vals[btOrder:btMaxKeys])
	if !y.leaf {
		copy(z.child[:btOrder], y.child[btOrder:btMaxKeys+1])
	}
	y.n = btMinKeys
	for j := parent.n; j >= idx+1; j-- {
		parent.child[j+1] = parent.child[j]
	}
	parent.child[idx+1] = z
	for j := parent.n - 1; j >= idx; j-- {
		parent.keys[j+1], parent.vals[j+1] = parent.keys[j], parent.vals[j]
	}
	parent.keys[idx], parent.vals[idx] = y.keys[btMinKeys], y.vals[btMinKeys]
	parent.n++
}
func (t *btree) insertNonFull(x *btNode, k, v uint64) {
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
		for i := x.n - 1; i >= lo; i-- {
			x.keys[i+1], x.vals[i+1] = x.keys[i], x.vals[i]
		}
		x.keys[lo], x.vals[lo] = k, v
		x.n++
		t.size++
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
	c, sib := x.child[idx], x.child[idx+1]
	c.keys[btMinKeys], c.vals[btMinKeys] = x.keys[idx], x.vals[idx]
	for i := 0; i < sib.n; i++ {
		c.keys[i+btOrder], c.vals[i+btOrder] = sib.keys[i], sib.vals[i]
	}
	if !c.leaf {
		for i := 0; i <= sib.n; i++ {
			c.child[i+btOrder] = sib.child[i]
		}
	}
	for i := idx + 1; i < x.n; i++ {
		x.keys[i-1], x.vals[i-1] = x.keys[i], x.vals[i]
	}
	for i := idx + 2; i <= x.n; i++ {
		x.child[i-1] = x.child[i]
	}
	c.n += sib.n + 1
	x.n--
}
func (t *btree) borrowFromPrev(x *btNode, idx int) {
	c, sib := x.child[idx], x.child[idx-1]
	for i := c.n - 1; i >= 0; i-- {
		c.keys[i+1], c.vals[i+1] = c.keys[i], c.vals[i]
	}
	if !c.leaf {
		for i := c.n; i >= 0; i-- {
			c.child[i+1] = c.child[i]
		}
	}
	c.keys[0], c.vals[0] = x.keys[idx-1], x.vals[idx-1]
	if !c.leaf {
		c.child[0] = sib.child[sib.n]
	}
	x.keys[idx-1], x.vals[idx-1] = sib.keys[sib.n-1], sib.vals[sib.n-1]
	c.n++
	sib.n--
}
func (t *btree) borrowFromNext(x *btNode, idx int) {
	c, sib := x.child[idx], x.child[idx+1]
	c.keys[c.n], c.vals[c.n] = x.keys[idx], x.vals[idx]
	if !c.leaf {
		c.child[c.n+1] = sib.child[0]
	}
	x.keys[idx], x.vals[idx] = sib.keys[0], sib.vals[0]
	for i := 1; i < sib.n; i++ {
		sib.keys[i-1], sib.vals[i-1] = sib.keys[i], sib.vals[i]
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
	} else if idx != x.n {
		t.mergeChildren(x, idx)
	} else {
		t.mergeChildren(x, idx-1)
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
				x.keys[i-1], x.vals[i-1] = x.keys[i], x.vals[i]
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
		}
		t.mergeChildren(x, idx)
		return t.delFromNode(x.child[idx], k)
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

type lruKV struct{ k, v uint64 }

func runM03(cfg config) modResult {
	nOps, lruCap := uint64(262144), 4096
	if cfg.profileID == 0 {
		nOps, lruCap = 16384, 256
	} else if cfg.profileID == 2 {
		nOps, lruCap = 4194304, 65536
	}
	s := modSeed(cfg.seed, 3)
	hm := make(map[uint64]uint64, 64)
	bt := newBTree()
	ll := list.New()
	lruMap := make(map[uint64]*list.Element, lruCap)
	lruPut := func(k, v uint64) (uint64, uint64, bool) {
		if el, ok := lruMap[k]; ok {
			el.Value.(*lruKV).v = v
			ll.MoveToFront(el)
			return 0, 0, false
		}
		var evK, evV uint64
		ev := false
		if ll.Len() == lruCap {
			back := ll.Back()
			kv := back.Value.(*lruKV)
			evK, evV, ev = kv.k, kv.v, true
			delete(lruMap, evK)
			ll.Remove(back)
		}
		el := ll.PushFront(&lruKV{k, v})
		lruMap[k] = el
		return evK, evV, ev
	}
	lruGet := func(k uint64) (uint64, bool) {
		if el, ok := lruMap[k]; ok {
			ll.MoveToFront(el)
			return el.Value.(*lruKV).v, true
		}
		return 0, false
	}

	var accPut, accGet, accRng, accLru, nDel uint64
	cheat := false
	for step := uint64(0); step < nOps; step++ {
		op := sm64Next(&s) % 100
		var key uint64
		if (step & 3) == 0 {
			key = ((sm64Next(&s) & 0xFFFF) << 16) | 0x0000BEEF
		} else {
			key = sm64Next(&s) % (nOps / 2)
		}
		val := sm64Next(&s)
		switch {
		case op < 45:
			hm[key] = val
			bt.set(key, val)
			lruPut(key, val)
			accPut += val ^ key
		case op < 75:
			hv, hok := hm[key]
			bv, bok := bt.get(key)
			if hok != bok || (hok && hv != bv) {
				cheat = true
			}
			lruGet(key)
			if bok {
				accGet += 1 + bv
			} else {
				accGet += 0x9E37
			}
		case op < 90:
			_, hok := hm[key]
			if hok {
				delete(hm, key)
			}
			bd := bt.del(key)
			if hok != bd {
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
			evK, evV, ev := lruPut(key, val)
			if ev {
				accLru = sm64Mix(accLru ^ evK ^ evV)
			}
			if gv, ok := lruGet(key); ok {
				accLru = sm64Mix(accLru ^ gv)
			}
		}
	}
	if uint64(len(hm)) != bt.size {
		cheat = true
	}
	hE := sha256.New()
	bt.walkAll(bt.root, func(k, v uint64) {
		if hv, ok := hm[k]; !ok || hv != v {
			cheat = true
		}
		writeU64LE(hE, k)
		writeU64LE(hE, v)
	})
	hESum := sum32(hE)
	hL := sha256.New()
	for el := ll.Front(); el != nil; el = el.Next() {
		kv := el.Value.(*lruKV)
		writeU64LE(hL, kv.k)
		writeU64LE(hL, kv.v)
	}
	hLSum := sum32(hL)
	fin := sha256.New()
	writeU64LE(fin, nOps)
	writeU64LE(fin, bt.size)
	writeU64LE(fin, uint64(ll.Len()))
	writeU64LE(fin, nDel)
	writeU64LE(fin, accPut)
	writeU64LE(fin, accGet)
	writeU64LE(fin, accRng)
	writeU64LE(fin, accLru)
	_, _ = fin.Write(hESum[:])
	_, _ = fin.Write(hLSum[:])
	digest := sum32(fin)
	st := "EXACT"
	if cheat {
		st = "DISQUALIFIED_CHEAT"
	}
	return modResult{mod: "M03", n: nOps, status: st, hash: digest,
		metrics: fmt.Sprintf("ops=%d,live=%d,del=%d,lru=%d", nOps, bt.size, nDel, ll.Len())}
}

// ==================== M04: IEEE-754 Q-GEMV + RMSNorm (no FMA contraction) ====================

func runM04(cfg config) modResult {
	m, k, iters := 256, 1024, 16
	if cfg.profileID == 0 {
		m, k, iters = 64, 256, 8
	} else if cfg.profileID == 2 {
		m, k, iters = 1024, 4096, 16
	}
	fpFail := false
	tiny := math.Float32frombits(0x00000001)
	if tiny == 0 || math.Float32bits(tiny*2.0) != 0x00000002 {
		fpFail = true
	}
	negZero := math.Float32frombits(0x80000000)
	posZero := float32(0.0)
	if math.Float32bits(negZero) != 0x80000000 || math.Float32bits(negZero+posZero) != 0 {
		fpFail = true
	}
	if canonF32Bits(posZero/posZero) != 0x7FC00000 || canonF64Bits(float64(posZero)/float64(posZero)) != 0x7FF8000000000000 {
		fpFail = true
	}
	one := float32(1.0)
	pInf, nInf := one/posZero, one/negZero
	if math.Float32bits(pInf) != 0x7F800000 || math.Float32bits(nInf) != 0xFF800000 || canonF32Bits(pInf-pInf) != 0x7FC00000 {
		fpFail = true
	}

	s := modSeed(cfg.seed, 4)
	wq := make([]byte, m*(k/2))
	for i := range wq {
		wq[i] = byte(sm64Next(&s) & 0xFF)
	}
	f32Milli := math.Float32frombits(0x3A83126F)
	scale := make([]float32, m)
	for i := range scale {
		scale[i] = float32(int32(500+(sm64Next(&s)%1001))) * f32Milli
	}
	scale[0] = math.Float32frombits(0x00000003)
	scale[1] = math.Float32frombits(0x80000000)
	scale[2] = math.Float32frombits(0x7F800000)
	scale[3] = math.Float32frombits(0x7FC01234)
	x := make([]float32, k)
	for j := range x {
		x[j] = float32(int32(sm64Next(&s)%2001)-1000) * f32Milli
	}
	x[0] = math.Float32frombits(0x00000001)
	x[1] = math.Float32frombits(0x80000000)
	gamma := make([]float32, k)
	for j := range gamma {
		gamma[j] = float32(int32(500+(sm64Next(&s)%1001))) * f32Milli
	}
	eps := math.Float64frombits(0x3EE4F8B588E368F1)
	y := make([]float32, m)
	z := make([]float32, m)
	hFP := sha256.New()
	var totalInf, totalNaN uint64
	kHalf := k / 2
	for t := 0; t < iters; t++ {
		for i := 0; i < m; i++ {
			acc := 0.0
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
		var infCnt, nanCnt, finN uint64
		ss := 0.0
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
		meanSS := 0.0
		if finN > 0 {
			meanSS = ss / float64(finN)
		}
		denom := math.Sqrt(meanSS + eps)
		for i := 0; i < m; i++ {
			if isFiniteF32(y[i]) {
				z[i] = float32((float64(y[i]) / denom) * float64(gamma[i%k]))
			} else {
				z[i] = y[i]
			}
		}
		for j := 0; j < k; j++ {
			if isFiniteF32(z[j%m]) {
				x[j] = z[j%m]
			}
		}
		for i := 0; i < m; i++ {
			writeU32LE(hFP, canonF32Bits(y[i]))
			writeU32LE(hFP, canonF32Bits(z[i]))
		}
		totalInf += infCnt
		totalNaN += nanCnt
	}
	hFPSum := sum32(hFP)
	fin := sha256.New()
	writeU32LE(fin, uint32(m))
	writeU32LE(fin, uint32(k))
	writeU32LE(fin, uint32(iters))
	writeU64LE(fin, totalInf)
	writeU64LE(fin, totalNaN)
	writeU32LE(fin, canonF32Bits(math.Float32frombits(0x7FC01234)))
	_, _ = fin.Write(hFPSum[:])
	st := "EXACT"
	if fpFail {
		st = "DISQUALIFIED_FLOAT"
	}
	return modResult{mod: "M04", n: uint64(iters), status: st, hash: sum32(fin),
		metrics: fmt.Sprintf("m=%d,k=%d,iters=%d,inf=%d,nan=%d,ftz=0,fma=off", m, k, iters, totalInf, totalNaN)}
}

// ==================== M05: Compression (compress/zlib + hash/crc32 Castagnoli) ====================

func runM05(cfg config) modResult {
	srcBytes := 1048576
	if cfg.profileID == 0 {
		srcBytes = 65536
	} else if cfg.profileID == 2 {
		srcBytes = 16777216
	}
	s := modSeed(cfg.seed, 5)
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
		cp := min(len(t), lenText-pos)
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
		binary.LittleEndian.PutUint32(rec[0:4], ts)
		binary.LittleEndian.PutUint32(rec[4:8], sid)
		binary.LittleEndian.PutUint32(rec[8:12], val)
		binary.LittleEndian.PutUint32(rec[12:16], flags)
		cp := min(16, binEnd-pos)
		copy(src[pos:], rec[:cp])
		pos += cp
	}
	var wb [8]byte
	for pos < srcBytes {
		binary.LittleEndian.PutUint64(wb[:], sm64Next(&s))
		cp := min(8, srcBytes-pos)
		copy(src[pos:], wb[:cp])
		pos += cp
	}

	var compBuf bytes.Buffer
	zw, _ := zlib.NewWriterLevel(&compBuf, zlib.DefaultCompression)
	_, _ = zw.Write(src)
	_ = zw.Close()
	comp := compBuf.Bytes()

	zr, err := zlib.NewReader(bytes.NewReader(comp))
	var dst []byte
	if err == nil {
		dst, err = io.ReadAll(zr)
		_ = zr.Close()
	}
	tbl := crc32.MakeTable(crc32.Castagnoli)
	crcSrc := crc32.Checksum(src, tbl)
	crcDst := crc32.Checksum(dst, tbl)
	matchOk := err == nil && bytes.Equal(src, dst) && crcSrc == crcDst
	ratioOk := uint64(len(comp))*100 <= uint64(srcBytes)*68

	var mb, rb byte
	if matchOk {
		mb = 1
	}
	if ratioOk {
		rb = 1
	}
	dh := sha256.Sum256(dst)
	fin := sha256.New()
	writeU64LE(fin, uint64(srcBytes))
	writeU32LE(fin, crcSrc)
	writeU32LE(fin, crcDst)
	writeU8(fin, mb)
	writeU8(fin, rb)
	_, _ = fin.Write(dh[:])
	st := "EXACT"
	if !matchOk {
		st = "DISQUALIFIED_CHEAT"
	} else if !ratioOk {
		st = "DISQUALIFIED_RATIO"
	}
	return modResult{mod: "M05", n: uint64(srcBytes), status: st, hash: sum32(fin),
		metrics: fmt.Sprintf("src=%d,comp=%d,ratio=%.4f,crc32c=%08x", srcBytes, len(comp), float64(len(comp))/float64(srcBytes), crcSrc)}
}

// ==================== M06: ChaCha20-Poly1305 AEAD ====================

func chachaBlock(key *[32]byte, counter uint32, nonce *[12]byte, out *[64]byte) {
	var st [16]uint32
	st[0], st[1], st[2], st[3] = 0x61707865, 0x3320646e, 0x79622d32, 0x6b206574
	for i := 0; i < 8; i++ {
		st[4+i] = binary.LittleEndian.Uint32(key[i*4:])
	}
	st[12] = counter
	st[13] = binary.LittleEndian.Uint32(nonce[0:])
	st[14] = binary.LittleEndian.Uint32(nonce[4:])
	st[15] = binary.LittleEndian.Uint32(nonce[8:])
	w := st
	qr := func(a, b, c, d int) {
		w[a] += w[b]
		w[d] = bits.RotateLeft32(w[d]^w[a], 16)
		w[c] += w[d]
		w[b] = bits.RotateLeft32(w[b]^w[c], 12)
		w[a] += w[b]
		w[d] = bits.RotateLeft32(w[d]^w[a], 8)
		w[c] += w[d]
		w[b] = bits.RotateLeft32(w[b]^w[c], 7)
	}
	for i := 0; i < 10; i++ {
		qr(0, 4, 8, 12)
		qr(1, 5, 9, 13)
		qr(2, 6, 10, 14)
		qr(3, 7, 11, 15)
		qr(0, 5, 10, 15)
		qr(1, 6, 11, 12)
		qr(2, 7, 8, 13)
		qr(3, 4, 9, 14)
	}
	for i := 0; i < 16; i++ {
		binary.LittleEndian.PutUint32(out[i*4:], w[i]+st[i])
	}
}

func chacha20XOR(key *[32]byte, counter uint32, nonce *[12]byte, src, dst []byte) {
	var blk [64]byte
	for off := 0; off < len(src); off += 64 {
		chachaBlock(key, counter, nonce, &blk)
		counter++
		lim := min(64, len(src)-off)
		for i := 0; i < lim; i++ {
			dst[off+i] = src[off+i] ^ blk[i]
		}
	}
}

func poly1305Tag(otk *[32]byte, aad, ct []byte) [16]byte {
	t0 := binary.LittleEndian.Uint32(otk[0:])
	t1 := binary.LittleEndian.Uint32(otk[4:])
	t2 := binary.LittleEndian.Uint32(otk[8:])
	t3 := binary.LittleEndian.Uint32(otk[12:])
	r0 := t0 & 0x3FFFFFF
	r1 := ((t0 >> 26) | (t1 << 6)) & 0x3FFFF03
	r2 := ((t1 >> 20) | (t2 << 12)) & 0x3FFC0FF
	r3 := ((t2 >> 14) | (t3 << 18)) & 0x3F03FFF
	r4 := (t3 >> 8) & 0x00FFFFF
	s1, s2, s3, s4 := r1*5, r2*5, r3*5, r4*5
	var h0, h1, h2, h3, h4 uint32
	proc := func(blk []byte) {
		b0 := binary.LittleEndian.Uint32(blk[0:])
		b1 := binary.LittleEndian.Uint32(blk[4:])
		b2 := binary.LittleEndian.Uint32(blk[8:])
		b3 := binary.LittleEndian.Uint32(blk[12:])
		h0 += b0 & 0x3FFFFFF
		h1 += ((b0 >> 26) | (b1 << 6)) & 0x3FFFFFF
		h2 += ((b1 >> 20) | (b2 << 12)) & 0x3FFFFFF
		h3 += ((b2 >> 14) | (b3 << 18)) & 0x3FFFFFF
		h4 += (b3 >> 8) | (1 << 24)
		d0 := uint64(h0)*uint64(r0) + uint64(h1)*uint64(s4) + uint64(h2)*uint64(s3) + uint64(h3)*uint64(s2) + uint64(h4)*uint64(s1)
		d1 := uint64(h0)*uint64(r1) + uint64(h1)*uint64(r0) + uint64(h2)*uint64(s4) + uint64(h3)*uint64(s3) + uint64(h4)*uint64(s2)
		d2 := uint64(h0)*uint64(r2) + uint64(h1)*uint64(r1) + uint64(h2)*uint64(r0) + uint64(h3)*uint64(s4) + uint64(h4)*uint64(s3)
		d3 := uint64(h0)*uint64(r3) + uint64(h1)*uint64(r2) + uint64(h2)*uint64(r1) + uint64(h3)*uint64(r0) + uint64(h4)*uint64(s4)
		d4 := uint64(h0)*uint64(r4) + uint64(h1)*uint64(r3) + uint64(h2)*uint64(r2) + uint64(h3)*uint64(r1) + uint64(h4)*uint64(r0)
		c := d0 >> 26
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
	for off := 0; off < len(aad); off += 16 {
		if off+16 <= len(aad) {
			proc(aad[off : off+16])
		} else {
			clear(pad[:])
			copy(pad[:], aad[off:])
			proc(pad[:])
		}
	}
	for off := 0; off < len(ct); off += 16 {
		if off+16 <= len(ct) {
			proc(ct[off : off+16])
		} else {
			clear(pad[:])
			copy(pad[:], ct[off:])
			proc(pad[:])
		}
	}
	binary.LittleEndian.PutUint64(pad[0:8], uint64(len(aad)))
	binary.LittleEndian.PutUint64(pad[8:16], uint64(len(ct)))
	proc(pad[:])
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
	h0, h1, h2, h3, h4 = (h0&mask)|g0, (h1&mask)|g1, (h2&mask)|g2, (h3&mask)|g3, (h4&mask)|g4
	f0 := uint64(h0|(h1<<26)) + uint64(binary.LittleEndian.Uint32(otk[16:]))
	f1 := uint64((h1>>6)|(h2<<20)) + uint64(binary.LittleEndian.Uint32(otk[20:])) + (f0 >> 32)
	f2 := uint64((h2>>12)|(h3<<14)) + uint64(binary.LittleEndian.Uint32(otk[24:])) + (f1 >> 32)
	f3 := uint64((h3>>18)|(h4<<8)) + uint64(binary.LittleEndian.Uint32(otk[28:])) + (f2 >> 32)
	var tag [16]byte
	binary.LittleEndian.PutUint32(tag[0:], uint32(f0))
	binary.LittleEndian.PutUint32(tag[4:], uint32(f1))
	binary.LittleEndian.PutUint32(tag[8:], uint32(f2))
	binary.LittleEndian.PutUint32(tag[12:], uint32(f3))
	return tag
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
	var blk0 [64]byte
	chachaBlock(key, 0, nonce, &blk0)
	var otk [32]byte
	copy(otk[:], blk0[:32])
	exp := poly1305Tag(&otk, aad, ct)
	var diff byte
	for i := 0; i < 16; i++ {
		diff |= exp[i] ^ tag[i]
	}
	if diff != 0 {
		return false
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
		binary.LittleEndian.PutUint64(key[i*8:], sm64Next(&s))
	}
	type savedMsg struct {
		nonce [12]byte
		aad   []byte
		ct    []byte
		tag   [16]byte
	}
	saved := make([]savedMsg, nMsgs)
	hAEAD := sha256.New()
	pt := make([]byte, msgLen)
	dec := make([]byte, msgLen)
	var wb [8]byte
	for i := 0; i < nMsgs; i++ {
		var nonce [12]byte
		binary.LittleEndian.PutUint32(nonce[0:], uint32(i))
		binary.LittleEndian.PutUint64(nonce[4:], sm64Next(&s))
		aadLen := 16 + (i % 49)
		aad := make([]byte, aadLen)
		for p := 0; p < aadLen; p += 8 {
			binary.LittleEndian.PutUint64(wb[:], sm64Next(&s))
			copy(aad[p:], wb[:min(8, aadLen-p)])
		}
		ptLen := msgLen
		if i%32 == 0 {
			ptLen = 0
		}
		for p := 0; p < ptLen; p += 8 {
			binary.LittleEndian.PutUint64(wb[:], sm64Next(&s))
			copy(pt[p:], wb[:min(8, ptLen-p)])
		}
		ct := make([]byte, ptLen)
		tag := aeadSeal(&key, &nonce, aad, pt[:ptLen], ct)
		if !aeadOpen(&key, &nonce, aad, ct, &tag, dec[:ptLen]) || !bytes.Equal(pt[:ptLen], dec[:ptLen]) {
			return modResult{mod: "M06", n: uint64(nMsgs), status: "DISQUALIFIED_BAD_MAC", metrics: "err=roundtrip"}
		}
		mc := sha256.New()
		_, _ = mc.Write(ct)
		_, _ = mc.Write(tag[:])
		md := sum32(mc)
		_, _ = hAEAD.Write(md[:])
		saved[i] = savedMsg{nonce, aad, ct, tag}
	}
	hAEADSum := sum32(hAEAD)
	var badRej, badAcc uint32
	for t := 0; t < 100; t++ {
		mIdx := t % nMsgs
		if t >= 30 && t < 70 {
			mIdx = (t % nMsgs) | 1
		}
		sm := saved[mIdx]
		aad := append([]byte(nil), sm.aad...)
		ct := append([]byte(nil), sm.ct...)
		tag := sm.tag
		bit := byte(1 << uint(t%8))
		if t < 30 {
			aad[t%len(aad)] ^= bit
		} else if t < 70 {
			ct[t%len(ct)] ^= bit
		} else {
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
		tagA, tagB := saved[1].tag, saved[1].tag
		tagA[0] ^= 1
		tagB[15] ^= 1
		eval := func() float64 {
			const nCT = 2000
			diffs := make([]float64, nCT)
			cs := uint64(0xC0DEC0DE12345678)
			for i := 0; i < nCT; i++ {
				var tA, tB float64
				if sm64Next(&cs)&1 == 0 {
					s0 := time.Now()
					aeadOpen(&key, &saved[1].nonce, saved[1].aad, saved[1].ct, &tagA, dec[:len(saved[1].ct)])
					tA = float64(time.Since(s0).Nanoseconds())
					s1 := time.Now()
					aeadOpen(&key, &saved[1].nonce, saved[1].aad, saved[1].ct, &tagB, dec[:len(saved[1].ct)])
					tB = float64(time.Since(s1).Nanoseconds())
				} else {
					s1 := time.Now()
					aeadOpen(&key, &saved[1].nonce, saved[1].aad, saved[1].ct, &tagB, dec[:len(saved[1].ct)])
					tB = float64(time.Since(s1).Nanoseconds())
					s0 := time.Now()
					aeadOpen(&key, &saved[1].nonce, saved[1].aad, saved[1].ct, &tagA, dec[:len(saved[1].ct)])
					tA = float64(time.Since(s0).Nanoseconds())
				}
				diffs[i] = tA - tB
			}
			sort.Float64s(diffs)
			sub := diffs[100:1900]
			sum := 0.0
			for _, v := range sub {
				sum += v
			}
			mean := sum / float64(len(sub))
			vs := 0.0
			for _, v := range sub {
				d := v - mean
				vs += d * d
			}
			sd := math.Sqrt(vs / float64(len(sub)-1))
			if sd == 0 {
				return 0
			}
			return math.Abs(mean / (sd / math.Sqrt(float64(len(sub)))))
		}
		if eval() < 4.5 || eval() < 4.5 {
			ctBadge = "CT_PASS"
		} else {
			ctBadge = "CT_WARN"
		}
	}
	fin := sha256.New()
	writeU32LE(fin, uint32(nMsgs))
	writeU32LE(fin, uint32(msgLen))
	writeU32LE(fin, badRej)
	writeU32LE(fin, badAcc)
	_, _ = fin.Write(hAEADSum[:])
	st := "EXACT"
	if badRej != 100 || badAcc != 0 {
		st = "DISQUALIFIED_BAD_MAC"
	}
	return modResult{mod: "M06", n: uint64(nMsgs), status: st, hash: sum32(fin),
		metrics: fmt.Sprintf("msgs=%d,len=%d,tamper_rej=%d/100,ct=%s", nMsgs, msgLen, badRej, ctBadge)}
}

// ==================== M07: Goroutines & sync/atomic ====================

func m07Work(x uint64) (uint64, uint32) {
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
	threads := max(1, cfg.threads)
	prev := runtime.GOMAXPROCS(threads)
	defer runtime.GOMAXPROCS(prev)

	s := modSeed(cfg.seed, 7)
	seeds := make([]uint64, nTasks)
	for i := range seeds {
		seeds[i] = sm64Next(&s)
	}
	out1 := make([]uint64, nTasks)
	var hist1 [1024]uint64
	t0 := time.Now()
	for i, sd := range seeds {
		h, b := m07Work(sd)
		out1[i] = h
		hist1[b]++
	}
	ms1 := float64(time.Since(t0).Nanoseconds()) / 1e6

	outN := make([]uint64, nTasks)
	var histN [1024]atomic.Uint64
	var cursor atomic.Uint64
	const chunk = uint64(64)
	var wg sync.WaitGroup
	t1 := time.Now()
	for w := 0; w < threads; w++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			for {
				end := cursor.Add(chunk)
				start := end - chunk
				if start >= nTasks {
					return
				}
				if end > nTasks {
					end = nTasks
				}
				for i := start; i < end; i++ {
					h, b := m07Work(seeds[i])
					outN[i] = h
					histN[b].Add(1)
				}
			}
		}()
	}
	wg.Wait()
	msN := float64(time.Since(t1).Nanoseconds()) / 1e6
	race := false
	for b := 0; b < 1024; b++ {
		if histN[b].Load() != hist1[b] {
			race = true
		}
	}
	for i := range out1 {
		if outN[i] != out1[i] {
			race = true
			break
		}
	}
	eff := 1.0
	if threads > 1 && msN > 0 {
		eff = (ms1 / msN) / float64(threads)
	}
	hOut := sha256.New()
	for _, v := range outN {
		writeU64LE(hOut, v)
	}
	hOutSum := sum32(hOut)
	fin := sha256.New()
	writeU64LE(fin, nTasks)
	writeU32LE(fin, 1024)
	for b := 0; b < 1024; b++ {
		writeU64LE(fin, histN[b].Load())
	}
	_, _ = fin.Write(hOutSum[:])
	st := "EXACT"
	if race {
		st = "DISQUALIFIED_RACE"
	}
	return modResult{mod: "M07", n: nTasks, status: st, hash: sum32(fin),
		metrics: fmt.Sprintf("tasks=%d,threads=%d,wall_1t_ms=%.3f,wall_nt_ms=%.3f,scaling_eff=%.4f", nTasks, threads, ms1, msN, eff)}
}

// ==================== M08: Fragmented OS & Loopback I/O ====================

func writeChunked(w io.Writer, buf []byte) error {
	chunks := [8]int{1, 3, 5, 7, 13, 17, 29, 31}
	pos, ci := 0, 0
	for pos < len(buf) {
		sz := min(chunks[ci&7], len(buf)-pos)
		ci++
		if _, err := w.Write(buf[pos : pos+sz]); err != nil {
			return err
		}
		pos += sz
	}
	return nil
}

func readPartial(r io.Reader, expected int) ([]byte, int, bool) {
	dst := make([]byte, expected)
	pos, partial := 0, 0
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
		binary.LittleEndian.PutUint64(wb[:], sm64Next(&s))
		copy(buf[p:], wb[:min(8, streamBytes-p)])
	}
	var recvBuf []byte
	var partial int
	var streamOK bool
	if cfg.ioMode == "pipe" {
		pr, pw, err := os.Pipe()
		if err == nil {
			done := make(chan error, 1)
			go func() {
				e := writeChunked(pw, buf)
				_ = pw.Close()
				done <- e
			}()
			recvBuf, partial, streamOK = readPartial(pr, streamBytes)
			_ = pr.Close()
			if <-done != nil {
				streamOK = false
			}
		}
	} else {
		ln, err := net.Listen("tcp", "127.0.0.1:0")
		if err == nil {
			done := make(chan error, 1)
			go func() {
				conn, e := ln.Accept()
				if e != nil {
					done <- e
					return
				}
				_ = conn.(*net.TCPConn).SetNoDelay(true)
				we := writeChunked(conn, buf)
				_ = conn.(*net.TCPConn).CloseWrite()
				_ = conn.Close()
				done <- we
			}()
			c, e := net.Dial("tcp", ln.Addr().String())
			if e == nil {
				recvBuf, partial, streamOK = readPartial(c, streamBytes)
				_ = c.Close()
			}
			_ = ln.Close()
			if <-done != nil {
				streamOK = false
			}
		}
	}
	tmpDir := os.TempDir()
	tmpPath := fmt.Sprintf("%s/crucible_v2_m08_%016x_%d.tmp", tmpDir, cfg.seed, os.Getpid())
	finalPath := fmt.Sprintf("%s/crucible_v2_m08_%016x_%d.dat", tmpDir, cfg.seed, os.Getpid())
	fileOK := true
	f, err := os.OpenFile(tmpPath, os.O_CREATE|os.O_WRONLY|os.O_TRUNC, 0600)
	if err != nil {
		fileOK = false
	} else {
		for p := 0; p < streamBytes; p += 4096 {
			if _, werr := f.Write(buf[p:min(streamBytes, p+4096)]); werr != nil {
				fileOK = false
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
		if fb, rerr := os.ReadFile(finalPath); rerr == nil {
			fileBuf = fb
		} else {
			fileOK = false
		}
	}
	_ = os.Remove(tmpPath)
	_ = os.Remove(finalPath)
	rh, fh := sha256.Sum256(recvBuf), sha256.Sum256(fileBuf)
	var stb byte
	if statOK {
		stb = 1
	}
	fin := sha256.New()
	writeU64LE(fin, uint64(streamBytes))
	_, _ = fin.Write(rh[:])
	_, _ = fin.Write(fh[:])
	writeU8(fin, stb)
	st := "EXACT"
	if !streamOK || !fileOK || !statOK || !bytes.Equal(recvBuf, buf) || !bytes.Equal(fileBuf, buf) {
		st = "DISQUALIFIED_IO"
	}
	fsStr := "off"
	if cfg.fsyncOn {
		fsStr = "on"
	}
	return modResult{mod: "M08", n: uint64(streamBytes), status: st, hash: sum32(fin),
		metrics: fmt.Sprintf("bytes=%d,io=%s,fsync=%s,partial_reads=%d,chunks=odd_prime", streamBytes, cfg.ioMode, fsStr, partial)}
}

// ==================== M09: Regex & ReDoS Guard (stdlib regexp RE2 linear-time!) ====================

func runM09(cfg config) modResult {
	redosN, nLines, deadlineMs := 32, 4096, 500.0
	if cfg.profileID == 0 {
		redosN, nLines, deadlineMs = 24, 256, 250.0
	} else if cfg.profileID == 2 {
		redosN, nLines, deadlineMs = 64, 32768, 1000.0
	}
	s := modSeed(cfg.seed, 9)
	lvls := [4]string{"INFO", "WARN", "ERR", "DBG"}
	usrs := [4]string{"alice", "bob", "carol", "dave"}
	pats := [8]*regexp.Regexp{
		regexp.MustCompile(`ERR|WARN`),
		regexp.MustCompile(`user=(alice|carol)`),
		regexp.MustCompile(`code=5[0-9][0-9]`),
		regexp.MustCompile(`/api/v[12]/[a-z]+`),
		regexp.MustCompile(`ms=[1-9][0-9]{2,3}`),
		regexp.MustCompile(`^[A-Z]+ `),
		regexp.MustCompile(`(INFO|DBG).*code=200`),
		regexp.MustCompile(`([a-z0-9]+)=([0-9]+)`),
	}
	bits := make([]byte, nLines)
	var totalTrue uint64
	var sb strings.Builder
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
		sb.Reset()
		fmt.Fprintf(&sb, "%s user=%s code=%d path=/api/v%d/%s ms=%d", lvl, usr, code, ver, slug[:plen], ms)
		ln := sb.String()
		var mask byte
		for p, re := range pats {
			if re.MatchString(ln) {
				mask |= 1 << uint(p)
				totalTrue++
			}
		}
		bits[i] = mask
	}
	rPats := [4]*regexp.Regexp{
		regexp.MustCompile(`^(a+)+b$`),
		regexp.MustCompile(`^((a|aa)+)+b$`),
		regexp.MustCompile(`^(a|a?)+b$`),
		regexp.MustCompile(`^([a-zA-Z]+)*$`),
	}
	inHalf := strings.Repeat("a", redosN/2) + "c"
	inHalf3 := strings.Repeat("a", redosN/2) + "!"
	inFull := strings.Repeat("a", redosN) + "c"
	inFull3 := strings.Repeat("a", redosN) + "!"
	t0 := time.Now()
	for i, re := range rPats {
		if i == 3 {
			re.MatchString(inHalf3)
		} else {
			re.MatchString(inHalf)
		}
	}
	halfMs := float64(time.Since(t0).Nanoseconds()) / 1e6
	var rRes [4]byte
	t1 := time.Now()
	for i, re := range rPats {
		var m bool
		if i == 3 {
			m = re.MatchString(inFull3)
		} else {
			m = re.MatchString(inFull)
		}
		if m {
			rRes[i] = 1
		}
	}
	fullMs := float64(time.Since(t1).Nanoseconds()) / 1e6
	tRatio := fullMs / max(halfMs, 0.01)
	fin := sha256.New()
	writeU32LE(fin, uint32(nLines))
	writeU32LE(fin, uint32(redosN))
	_, _ = fin.Write(bits)
	_, _ = fin.Write(rRes[:])
	st := "EXACT"
	if fullMs > deadlineMs || rRes[0]|rRes[1]|rRes[2]|rRes[3] != 0 {
		st = "DISQUALIFIED_REDOS"
	}
	return modResult{mod: "M09", n: uint64(nLines), status: st, hash: sum32(fin),
		metrics: fmt.Sprintf("lines=%d,redos_n=%d,redos_ms=%.3f,t_ratio=%.3f,matches=%d", nLines, redosN, fullMs, tRatio, totalTrue)}
}

// ==================== M10: BigInt (math/big) ====================

func writeBigLE(h hash.Hash, v *big.Int) {
	var buf [32]byte
	b := v.Bytes() // big-endian
	for i := 0; i < len(b) && i < 32; i++ {
		buf[i] = b[len(b)-1-i]
	}
	_, _ = h.Write(buf[:])
}

func runM10(cfg config) modResult {
	nOps := uint32(512)
	if cfg.profileID == 0 {
		nOps = 64
	} else if cfg.profileID == 2 {
		nOps = 4096
	}
	p25519, _ := new(big.Int).SetString("7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFED", 16)
	nRSA, _ := new(big.Int).SetString("FFFFFFFFFFFFFFFFFFFFFFFFFFFFFEB400000000000000000000000000006B73", 16)
	eRSA := big.NewInt(65537)
	dRSA, _ := new(big.Int).SetString("9B7A64859B7A64859B7A64859B7A63BAC1CB3E34C1CB3E34C1CB3E34C1CB8041", 16)
	p25519M1 := new(big.Int).Sub(p25519, big.NewInt(1))
	p25519M2 := new(big.Int).Sub(p25519, big.NewInt(2))
	zero, one, two, three, u42 := big.NewInt(0), big.NewInt(1), big.NewInt(2), big.NewInt(3), big.NewInt(42)

	var edgeOk uint32
	if new(big.Int).Exp(zero, zero, p25519).Cmp(one) == 0 &&
		new(big.Int).Exp(zero, one, p25519).Cmp(zero) == 0 &&
		new(big.Int).Exp(zero, eRSA, nRSA).Cmp(zero) == 0 {
		edgeOk++
	}
	if new(big.Int).Exp(one, p25519M2, p25519).Cmp(one) == 0 &&
		new(big.Int).Exp(p25519M1, two, p25519).Cmp(one) == 0 &&
		new(big.Int).Exp(p25519M1, three, p25519).Cmp(p25519M1) == 0 {
		edgeOk++
	}
	if new(big.Int).Mod(new(big.Int).Add(p25519M1, two), p25519).Cmp(one) == 0 &&
		new(big.Int).Mod(new(big.Int).Sub(zero, one), p25519).Cmp(p25519M1) == 0 &&
		new(big.Int).Mod(new(big.Int).Mul(p25519M1, p25519M1), p25519).Cmp(one) == 0 {
		edgeOk++
	}
	if new(big.Int).Exp(new(big.Int).Exp(u42, eRSA, nRSA), dRSA, nRSA).Cmp(u42) == 0 {
		edgeOk++
	}

	readU256 := func(s *uint64) *big.Int {
		var buf [32]byte
		for i := 0; i < 4; i++ {
			v := sm64Next(s)
			for j := 0; j < 8; j++ {
				buf[31-(i*8+j)] = byte(v >> uint(j*8))
			}
		}
		return new(big.Int).SetBytes(buf[:])
	}
	s := modSeed(cfg.seed, 10)
	hBig := sha256.New()
	cheat := edgeOk != 4
	for i := uint32(0); i < nOps; i++ {
		a := new(big.Int).Mod(readU256(&s), p25519)
		e := readU256(&s)
		em := new(big.Int).Mod(e, p25519)
		rAdd := new(big.Int).Mod(new(big.Int).Add(a, em), p25519)
		rSub := new(big.Int).Mod(new(big.Int).Sub(a, em), p25519)
		rMul := new(big.Int).Mod(new(big.Int).Mul(a, em), p25519)
		rPow := new(big.Int).Exp(a, e, p25519)
		if i%8 == 0 && a.Sign() != 0 {
			inv := new(big.Int).Exp(a, p25519M2, p25519)
			if new(big.Int).Mod(new(big.Int).Mul(a, inv), p25519).Cmp(one) != 0 {
				cheat = true
			}
		}
		if i%4 == 0 {
			m := new(big.Int).Mod(a, nRSA)
			c := new(big.Int).Exp(m, eRSA, nRSA)
			p := new(big.Int).Exp(c, dRSA, nRSA)
			if p.Cmp(m) != 0 {
				cheat = true
			}
			writeBigLE(hBig, c)
		}
		writeBigLE(hBig, rAdd)
		writeBigLE(hBig, rSub)
		writeBigLE(hBig, rMul)
		writeBigLE(hBig, rPow)
	}
	hBigSum := sum32(hBig)
	fin := sha256.New()
	writeU32LE(fin, nOps)
	writeU32LE(fin, edgeOk)
	_, _ = fin.Write(hBigSum[:])
	st := "EXACT"
	if cheat {
		st = "DISQUALIFIED_CHEAT"
	}
	return modResult{mod: "M10", n: uint64(nOps), status: st, hash: sum32(fin),
		metrics: fmt.Sprintf("ops=%d,edge_ok=%d/4,mod_bits=256", nOps, edgeOk)}
}

// ==================== M11: Mini SQL Engine (map + sort.Slice) ====================

func writeOptI64(h hash.Hash, isNull bool, v int64) {
	if isNull {
		writeU8(h, 1)
		writeI64LE(h, 0)
	} else {
		writeU8(h, 0)
		writeI64LE(h, v)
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
	type cust struct{ tier, country uint8 }
	custMap := make(map[uint32]cust, nCust)
	for i := 0; i < nCust; i++ {
		t := uint8(sm64Next(&s) & 3)
		c := uint8(sm64Next(&s) % 12)
		if (sm64Next(&s) % 10) != 0 {
			_ = sm64Next(&s)
		}
		custMap[uint32(i)] = cust{t, c}
	}
	oCust := make([]uint32, nOrd)
	oReg := make([]uint8, nOrd)
	oAmt := make([]int64, nOrd)
	oNull := make([]bool, nOrd)
	oSt := make([]uint8, nOrd)
	for i := 0; i < nOrd; i++ {
		cid := uint32(sm64Next(&s) % uint64(nCust))
		if i%101 == 0 {
			cid = uint32(nCust + 999)
		}
		oCust[i] = cid
		oReg[i] = uint8(sm64Next(&s) & 7)
		if (sm64Next(&s) % 8) == 0 {
			oNull[i] = true
		} else {
			oAmt[i] = int64(sm64Next(&s)%20001) - 2000
		}
		oSt[i] = uint8(sm64Next(&s) & 3)
	}
	h := sha256.New()
	type q1Acc struct {
		cntAll, cntAmt uint64
		sum, mn, mx    int64
		has            bool
	}
	var q1 [8]q1Acc
	for i := 0; i < nOrd; i++ {
		if oSt[i] != 1 && oSt[i] != 2 {
			continue
		}
		g := &q1[oReg[i]]
		g.cntAll++
		if !oNull[i] {
			a := oAmt[i]
			g.cntAmt++
			g.sum += a
			if !g.has || a < g.mn {
				g.mn = a
			}
			if !g.has || a > g.mx {
				g.mx = a
			}
			g.has = true
		}
	}
	var q1Rows uint32
	for r := 0; r < 8; r++ {
		if q1[r].cntAll > 0 {
			q1Rows++
		}
	}
	writeU32LE(h, q1Rows)
	for r := 0; r < 8; r++ {
		if q1[r].cntAll == 0 {
			continue
		}
		writeU8(h, byte(r))
		writeU64LE(h, q1[r].cntAll)
		writeU64LE(h, q1[r].cntAmt)
		writeOptI64(h, !q1[r].has, q1[r].sum)
		writeOptI64(h, !q1[r].has, q1[r].mn)
		writeOptI64(h, !q1[r].has, q1[r].mx)
	}

	type q2Key struct{ country, tier uint8 }
	type q2Val struct {
		cnt uint64
		sum int64
	}
	q2m := make(map[q2Key]*q2Val, 48)
	for i := 0; i < nOrd; i++ {
		if oNull[i] || oAmt[i] <= 0 {
			continue
		}
		c, ok := custMap[oCust[i]]
		if !ok {
			continue
		}
		k := q2Key{c.country, c.tier}
		v := q2m[k]
		if v == nil {
			v = &q2Val{}
			q2m[k] = v
		}
		v.cnt++
		v.sum += oAmt[i]
	}
	type q2Row struct {
		country, tier uint8
		cnt           uint64
		sum           int64
	}
	q2 := make([]q2Row, 0, len(q2m))
	for k, v := range q2m {
		q2 = append(q2, q2Row{k.country, k.tier, v.cnt, v.sum})
	}
	sort.Slice(q2, func(i, j int) bool {
		if q2[i].sum != q2[j].sum {
			return q2[i].sum > q2[j].sum
		}
		if q2[i].country != q2[j].country {
			return q2[i].country < q2[j].country
		}
		return q2[i].tier < q2[j].tier
	})
	writeU32LE(h, uint32(len(q2)))
	for _, r := range q2 {
		writeU8(h, r.country)
		writeU8(h, r.tier)
		writeU64LE(h, r.cnt)
		writeI64LE(h, r.sum)
	}

	cSum := make(map[uint32]int64, nCust)
	for i := 0; i < nOrd; i++ {
		if oSt[i] != 1 || oNull[i] {
			continue
		}
		if _, ok := custMap[oCust[i]]; !ok {
			continue
		}
		cSum[oCust[i]] += oAmt[i]
	}
	type q3Row struct {
		cid   uint32
		total int64
	}
	q3 := make([]q3Row, nCust)
	for i := 0; i < nCust; i++ {
		tot, ok := cSum[uint32(i)]
		if !ok {
			tot = -1
		}
		q3[i] = q3Row{uint32(i), tot}
	}
	sort.Slice(q3, func(i, j int) bool {
		if q3[i].total != q3[j].total {
			return q3[i].total > q3[j].total
		}
		return q3[i].cid < q3[j].cid
	})
	if len(q3) > 128 {
		q3 = q3[:128]
	}
	writeU32LE(h, uint32(len(q3)))
	for _, r := range q3 {
		writeU32LE(h, r.cid)
		writeI64LE(h, r.total)
	}

	idx := make([]uint32, nOrd)
	for i := range idx {
		idx[i] = uint32(i)
	}
	sort.Slice(idx, func(i, j int) bool {
		a, b := idx[i], idx[j]
		if oNull[a] != oNull[b] {
			return !oNull[a]
		}
		if !oNull[a] && oAmt[a] != oAmt[b] {
			return oAmt[a] > oAmt[b]
		}
		return a < b
	})
	lim := min(256, len(idx))
	writeU32LE(h, uint32(lim))
	for _, id := range idx[:lim] {
		writeU64LE(h, uint64(id))
		writeU8(h, oReg[id])
		writeOptI64(h, oNull[id], oAmt[id])
	}
	return modResult{mod: "M11", n: uint64(nOrd), status: "EXACT", hash: sum32(h),
		metrics: fmt.Sprintf("cust=%d,ord=%d,q1=%d,q2=%d,q3=%d,q4=%d", nCust, nOrd, q1Rows, len(q2), len(q3), lim)}
}

// ==================== M12: Cooperative Async Loop (container/heap) ====================

type evTimer struct {
	tick uint64
	tid  uint32
}
type evHeap []evTimer

func (h evHeap) Len() int { return len(h) }
func (h evHeap) Less(i, j int) bool {
	if h[i].tick != h[j].tick {
		return h[i].tick < h[j].tick
	}
	return h[i].tid < h[j].tid
}
func (h evHeap) Swap(i, j int) { h[i], h[j] = h[j], h[i] }
func (h *evHeap) Push(x any)   { *h = append(*h, x.(evTimer)) }
func (h *evHeap) Pop() any {
	old := *h
	n := len(old)
	v := old[n-1]
	*h = old[:n-1]
	return v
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
	type chState struct {
		buf          []uint64
		sendW, recvW []uint32
	}
	chans := make([]chState, nCh)
	pq := make(evHeap, 0, nTasks)
	for i := 0; i < nTasks; i++ {
		d1 := 1 + (sm64Next(&s) & 31)
		delay2[i] = 1 + (sm64Next(&s) & 15)
		payload[i] = sm64Next(&s)
		step[i] = 1
		heap.Push(&pq, evTimer{d1, uint32(i)})
	}
	var curTick, chSum uint64
	comp := make([]uint32, 0, nTasks)
	for pq.Len() > 0 {
		ev := heap.Pop(&pq).(evTimer)
		curTick = ev.tick
		id := ev.tid
		if step[id] == 1 {
			ch := &chans[(int(id)>>1)%nCh]
			if id&1 == 0 {
				if len(ch.recvW) > 0 && len(ch.buf) == 0 {
					rw := ch.recvW[0]
					ch.recvW = ch.recvW[1:]
					gotVal[rw] = payload[id]
					step[rw], step[id] = 2, 2
					heap.Push(&pq, evTimer{curTick + delay2[rw], rw})
					heap.Push(&pq, evTimer{curTick + delay2[id], id})
				} else if len(ch.buf) < 8 {
					ch.buf = append(ch.buf, payload[id])
					step[id] = 2
					heap.Push(&pq, evTimer{curTick + delay2[id], id})
				} else {
					ch.sendW = append(ch.sendW, id)
				}
			} else {
				if len(ch.buf) > 0 {
					gotVal[id] = ch.buf[0]
					ch.buf = ch.buf[1:]
					step[id] = 2
					heap.Push(&pq, evTimer{curTick + delay2[id], id})
					if len(ch.sendW) > 0 {
						sw := ch.sendW[0]
						ch.sendW = ch.sendW[1:]
						ch.buf = append(ch.buf, payload[sw])
						step[sw] = 2
						heap.Push(&pq, evTimer{curTick + delay2[sw], sw})
					}
				} else if len(ch.sendW) > 0 {
					sw := ch.sendW[0]
					ch.sendW = ch.sendW[1:]
					gotVal[id] = payload[sw]
					step[id], step[sw] = 2, 2
					heap.Push(&pq, evTimer{curTick + delay2[id], id})
					heap.Push(&pq, evTimer{curTick + delay2[sw], sw})
				} else {
					ch.recvW = append(ch.recvW, id)
				}
			}
		} else {
			comp = append(comp, id)
			if id&1 == 0 {
				chSum += payload[id]
			} else {
				chSum += gotVal[id]
			}
		}
	}
	deadlock := 0
	if len(comp) != nTasks {
		deadlock = 1
	}
	for i := range chans {
		if len(chans[i].buf) != 0 || len(chans[i].sendW) != 0 || len(chans[i].recvW) != 0 {
			deadlock = 1
		}
	}
	hOrd := sha256.New()
	for _, id := range comp {
		writeU32LE(hOrd, id)
	}
	hOrdSum := sum32(hOrd)
	fin := sha256.New()
	writeU32LE(fin, uint32(nTasks))
	writeU32LE(fin, uint32(nCh))
	writeU64LE(fin, curTick)
	writeU64LE(fin, chSum)
	_, _ = fin.Write(hOrdSum[:])
	st := "EXACT"
	if deadlock != 0 {
		st = "DISQUALIFIED_CHEAT"
	}
	return modResult{mod: "M12", n: uint64(nTasks), status: st, hash: sum32(fin),
		metrics: fmt.Sprintf("tasks=%d,ch=%d,final_tick=%d,deadlock=%d", nTasks, nCh, curTick, deadlock)}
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
	for i := 0; i < len(src); {
		c := src[i]
		if c == ' ' || c == '\t' || c == '\r' || c == '\n' {
			i++
			continue
		}
		if c >= '0' && c <= '9' {
			var v uint64
			for i < len(src) && src[i] >= '0' && src[i] <= '9' {
				v = v*10 + uint64(src[i]-'0')
				i++
			}
			isI := false
			if i < len(src) && src[i] == 'i' {
				isI = true
				i++
			}
			toks = append(toks, token{kind: tkInt, val: v, isI64: isI})
			continue
		}
		if (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_' {
			st := i
			for i < len(src) && ((src[i] >= 'a' && src[i] <= 'z') || (src[i] >= 'A' && src[i] <= 'Z') || (src[i] >= '0' && src[i] <= '9') || src[i] == '_') {
				i++
			}
			switch w := src[st:i]; w {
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
			if i+1 < len(src) && src[i+1] == '=' {
				toks = append(toks, token{kind: tkEqEq})
				i += 2
			} else {
				toks = append(toks, token{kind: tkEq})
				i++
			}
		case '!':
			if i+1 < len(src) && src[i+1] == '=' {
				toks = append(toks, token{kind: tkNe})
				i += 2
			} else {
				toks = append(toks, token{kind: tkBang})
				i++
			}
		case '<':
			if i+1 < len(src) && src[i+1] == '=' {
				toks = append(toks, token{kind: tkLe})
				i += 2
			} else {
				toks = append(toks, token{kind: tkLt})
				i++
			}
		case '>':
			if i+1 < len(src) && src[i+1] == '=' {
				toks = append(toks, token{kind: tkGe})
				i += 2
			} else {
				toks = append(toks, token{kind: tkGt})
				i++
			}
		case '&':
			if i+1 < len(src) && src[i+1] == '&' {
				toks = append(toks, token{kind: tkAnd})
				i += 2
			} else {
				return nil, errSyntax
			}
		case '|':
			if i+1 < len(src) && src[i+1] == '|' {
				toks = append(toks, token{kind: tkOr})
				i += 2
			} else {
				return nil, errSyntax
			}
		default:
			return nil, errSyntax
		}
	}
	return append(toks, token{kind: tkEOF}), errNone
}

type symVar struct {
	name  string
	ty    int
	slot  uint16
	depth int
}
type crucC struct {
	toks  []token
	pos   int
	bc    []byte
	vars  []symVar
	depth int
	err   int
}

func (c *crucC) peek() token { return c.toks[c.pos] }
func (c *crucC) next() token {
	t := c.toks[c.pos]
	if c.pos+1 < len(c.toks) {
		c.pos++
	}
	return t
}
func (c *crucC) fail(e int) {
	if c.err == errNone {
		c.err = e
	}
}
func (c *crucC) imm(v uint64) {
	var b [9]byte
	b[0] = 0x01
	binary.LittleEndian.PutUint64(b[1:], v)
	c.bc = append(c.bc, b[:]...)
}
func (c *crucC) load(sl uint16)  { c.bc = append(c.bc, 0x02, byte(sl), byte(sl>>8)) }
func (c *crucC) store(sl uint16) { c.bc = append(c.bc, 0x03, byte(sl), byte(sl>>8)) }
func (c *crucC) jmp(op byte) int { p := len(c.bc); c.bc = append(c.bc, op, 0, 0, 0, 0); return p }
func (c *crucC) patch(p int, tgt uint32) {
	binary.LittleEndian.PutUint32(c.bc[p+1:], tgt)
}
func (c *crucC) lookup(name string) (symVar, bool) {
	for i := len(c.vars) - 1; i >= 0; i-- {
		if c.vars[i].name == name {
			return c.vars[i], true
		}
	}
	return symVar{}, false
}
func (c *crucC) pExpr() (int, bool, bool) { return c.pOr() }
func (c *crucC) pOr() (int, bool, bool) {
	lt, lz, ok := c.pAnd()
	if !ok {
		return 0, false, false
	}
	for c.peek().kind == tkOr {
		c.next()
		rt, _, ok2 := c.pAnd()
		if !ok2 || lt != tyBool || rt != tyBool {
			c.fail(errType)
			return 0, false, false
		}
		c.bc = append(c.bc, 0x04)
		lz = false
	}
	return lt, lz, true
}
func (c *crucC) pAnd() (int, bool, bool) {
	lt, lz, ok := c.pEq()
	if !ok {
		return 0, false, false
	}
	for c.peek().kind == tkAnd {
		c.next()
		rt, _, ok2 := c.pEq()
		if !ok2 || lt != tyBool || rt != tyBool {
			c.fail(errType)
			return 0, false, false
		}
		c.bc = append(c.bc, 0x06)
		lz = false
	}
	return lt, lz, true
}
func (c *crucC) pEq() (int, bool, bool) {
	lt, lz, ok := c.pCmp()
	if !ok {
		return 0, false, false
	}
	for c.peek().kind == tkEqEq || c.peek().kind == tkNe {
		op := c.next().kind
		rt, _, ok2 := c.pCmp()
		if !ok2 || lt != rt {
			c.fail(errType)
			return 0, false, false
		}
		c.bc = append(c.bc, 0x09)
		if op == tkNe {
			c.bc = append(c.bc, 0x0A)
		}
		lt, lz = tyBool, false
	}
	return lt, lz, true
}
func (c *crucC) pCmp() (int, bool, bool) {
	lt, lz, ok := c.pAdd()
	if !ok {
		return 0, false, false
	}
	for k := c.peek().kind; k == tkLt || k == tkLe || k == tkGt || k == tkGe; k = c.peek().kind {
		c.next()
		rt, _, ok2 := c.pAdd()
		if !ok2 || lt != rt || lt == tyBool {
			c.fail(errType)
			return 0, false, false
		}
		c.bc = append(c.bc, 0x08)
		lt, lz = tyBool, false
	}
	return lt, lz, true
}
func (c *crucC) pAdd() (int, bool, bool) {
	lt, lz, ok := c.pMul()
	if !ok {
		return 0, false, false
	}
	for c.peek().kind == tkPlus || c.peek().kind == tkMinus {
		op := c.next().kind
		rt, _, ok2 := c.pMul()
		if !ok2 || lt != rt || lt == tyBool {
			c.fail(errType)
			return 0, false, false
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
func (c *crucC) pMul() (int, bool, bool) {
	lt, lz, ok := c.pUn()
	if !ok {
		return 0, false, false
	}
	for c.peek().kind == tkStar || c.peek().kind == tkSlash || c.peek().kind == tkPercent {
		op := c.next().kind
		rt, rz, ok2 := c.pUn()
		if !ok2 || lt != rt || lt == tyBool {
			c.fail(errType)
			return 0, false, false
		}
		if (op == tkSlash || op == tkPercent) && rz {
			c.fail(errDivZero)
			return 0, false, false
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
func (c *crucC) pUn() (int, bool, bool) {
	if c.peek().kind == tkBang {
		c.next()
		t, _, ok := c.pUn()
		if !ok || t != tyBool {
			c.fail(errType)
			return 0, false, false
		}
		c.bc = append(c.bc, 0x0A)
		return tyBool, false, true
	}
	if c.peek().kind == tkMinus {
		c.next()
		c.imm(0)
		t, _, ok := c.pUn()
		if !ok || t != tyI64 {
			c.fail(errType)
			return 0, false, false
		}
		c.bc = append(c.bc, 0x05)
		return tyI64, false, true
	}
	t := c.next()
	switch t.kind {
	case tkInt:
		c.imm(t.val)
		if t.isI64 {
			return tyI64, t.val == 0, true
		}
		return tyU64, t.val == 0, true
	case tkTrue:
		c.imm(1)
		return tyBool, false, true
	case tkFalse:
		c.imm(0)
		return tyBool, false, true
	case tkIdent:
		v, ok := c.lookup(t.text)
		if !ok {
			c.fail(errUndef)
			return 0, false, false
		}
		c.load(v.slot)
		return v.ty, false, true
	case tkLParen:
		ty, lz, ok := c.pExpr()
		if !ok {
			return 0, false, false
		}
		if c.next().kind != tkRParen {
			c.fail(errSyntax)
			return 0, false, false
		}
		return ty, lz, true
	default:
		c.fail(errSyntax)
		return 0, false, false
	}
}
func (c *crucC) pStmt() bool {
	switch c.peek().kind {
	case tkLet:
		c.next()
		id := c.next()
		if id.kind != tkIdent || c.next().kind != tkColon {
			c.fail(errSyntax)
			return false
		}
		var dty int
		switch c.next().kind {
		case tkU64:
			dty = tyU64
		case tkI64:
			dty = tyI64
		case tkBool:
			dty = tyBool
		default:
			c.fail(errSyntax)
			return false
		}
		if c.next().kind != tkEq {
			c.fail(errSyntax)
			return false
		}
		for i := len(c.vars) - 1; i >= 0 && c.vars[i].depth == c.depth; i-- {
			if c.vars[i].name == id.text {
				c.fail(errRedecl)
				return false
			}
		}
		ety, _, ok := c.pExpr()
		if !ok {
			return false
		}
		if ety != dty {
			c.fail(errType)
			return false
		}
		if c.next().kind != tkSemi {
			c.fail(errSyntax)
			return false
		}
		sl := uint16(len(c.vars))
		c.vars = append(c.vars, symVar{id.text, dty, sl, c.depth})
		c.store(sl)
		return true
	case tkIf:
		c.next()
		if c.next().kind != tkLParen {
			c.fail(errSyntax)
			return false
		}
		cty, _, ok := c.pExpr()
		if !ok {
			return false
		}
		if cty != tyBool {
			c.fail(errType)
			return false
		}
		if c.next().kind != tkRParen || c.next().kind != tkLBrace {
			c.fail(errSyntax)
			return false
		}
		jz := c.jmp(0x0B)
		sv := len(c.vars)
		c.depth++
		for c.peek().kind != tkRBrace && c.peek().kind != tkEOF {
			if !c.pStmt() {
				return false
			}
		}
		c.depth--
		c.vars = c.vars[:sv]
		if c.next().kind != tkRBrace {
			c.fail(errSyntax)
			return false
		}
		if c.peek().kind == tkElse {
			c.next()
			jp := c.jmp(0x0C)
			c.patch(jz, uint32(len(c.bc)))
			if c.next().kind != tkLBrace {
				c.fail(errSyntax)
				return false
			}
			sv2 := len(c.vars)
			c.depth++
			for c.peek().kind != tkRBrace && c.peek().kind != tkEOF {
				if !c.pStmt() {
					return false
				}
			}
			c.depth--
			c.vars = c.vars[:sv2]
			if c.next().kind != tkRBrace {
				c.fail(errSyntax)
				return false
			}
			c.patch(jp, uint32(len(c.bc)))
		} else {
			c.patch(jz, uint32(len(c.bc)))
		}
		return true
	case tkReturn:
		c.next()
		rty, _, ok := c.pExpr()
		if !ok {
			return false
		}
		if rty != tyU64 {
			c.fail(errType)
			return false
		}
		if c.next().kind != tkSemi {
			c.fail(errSyntax)
			return false
		}
		c.bc = append(c.bc, 0x0D)
		return true
	default:
		c.fail(errSyntax)
		return false
	}
}
func compileCruc(src string) ([]byte, int) {
	toks, err := lexCruc(src)
	if err != errNone {
		return nil, err
	}
	c := crucC{toks: toks}
	for c.peek().kind != tkEOF {
		if !c.pStmt() {
			return nil, c.err
		}
	}
	return c.bc, c.err
}
func execCruc(bc []byte) uint64 {
	var stk [64]uint64
	var sl [32]uint64
	sp, pc := 0, 0
	for pc < len(bc) {
		op := bc[pc]
		pc++
		switch op {
		case 0x01:
			stk[sp] = binary.LittleEndian.Uint64(bc[pc:])
			sp++
			pc += 8
		case 0x02:
			stk[sp] = sl[binary.LittleEndian.Uint16(bc[pc:])]
			sp++
			pc += 2
		case 0x03:
			sp--
			sl[binary.LittleEndian.Uint16(bc[pc:])] = stk[sp]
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
			tgt := int(binary.LittleEndian.Uint32(bc[pc:]))
			pc += 4
			sp--
			if stk[sp] == 0 {
				pc = tgt
			}
		case 0x0C:
			pc = int(binary.LittleEndian.Uint32(bc[pc:]))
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
	hBC, hRet := sha256.New(), sha256.New()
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
		src := fmt.Sprintf("let x: u64 = %d; let y: u64 = %d; let z: u64 = (x * y) + %d; let k: i64 = %di; let m: i64 = -k + %di; let ok: bool = %s && (x < y); if (ok && (m != 0i)) { let t: u64 = (z / %d) + (x %% %d); return t; } else { let t: u64 = (z + y) * (%d + 1); return t; }",
			a, b, c, d, c, flag, d, c, i&3)
		bc, err := compileCruc(src)
		if err != errNone {
			return modResult{mod: "M13", n: uint64(nProg), status: "DISQUALIFIED_TYPECHECK", metrics: "err=valid"}
		}
		_, _ = hBC.Write(bc)
		totalBC += uint64(len(bc))
		writeU64LE(hRet, execCruc(bc))
	}
	hBCSum, hRetSum := sum32(hBC), sum32(hRet)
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
		if _, err := compileCruc(src); err == cls+1 {
			negRej++
			errCnt[cls]++
		}
	}
	fin := sha256.New()
	writeU32LE(fin, uint32(nProg))
	writeU32LE(fin, uint32(nNeg))
	writeU32LE(fin, negRej)
	for c := 0; c < 5; c++ {
		writeU32LE(fin, errCnt[c])
	}
	_, _ = fin.Write(hBCSum[:])
	_, _ = fin.Write(hRetSum[:])
	st := "EXACT"
	if int(negRej) != nNeg {
		st = "DISQUALIFIED_TYPECHECK"
	}
	return modResult{mod: "M13", n: uint64(nProg), status: st, hash: sum32(fin),
		metrics: fmt.Sprintf("prog=%d,neg_rej=%d/%d,bc_bytes=%d", nProg, negRej, nNeg, totalBC)}
}

// ==================== M14: Matrix Multiply & 1D FFT (no FMA contraction) ====================

func polySin(r float64) float64 {
	t := float64(r * r)
	p := math.Float64frombits(0xBC62F49B46814157)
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
	p := math.Float64frombits(0xBCA6827863B97D97)
	p = math.Float64frombits(0x3D2AE7F3E733B81F) + float64(t*p)
	p = math.Float64frombits(0xBDA93974A8C07C9D) + float64(t*p)
	p = math.Float64frombits(0x3E21EED8EFF8D898) + float64(t*p)
	p = math.Float64frombits(0xBE927E4FB7789F5C) + float64(t*p)
	p = math.Float64frombits(0x3EFA01A01A01A01A) + float64(t*p)
	p = math.Float64frombits(0xBF56C16C16C16C17) + float64(t*p)
	p = math.Float64frombits(0x3FA5555555555555) + float64(t*p)
	p = math.Float64frombits(0xBFE0000000000000) + float64(t*p)
	p = math.Float64frombits(0x3FF0000000000000) + float64(t*p)
	return p
}

func fftTwiddle(j, length int) (float64, float64) {
	twoPi := math.Float64frombits(0x401921FB54442D18)
	switch (8 * j) / length {
	case 0:
		r := twoPi * (float64(j) / float64(length))
		return polyCos(r), -polySin(r)
	case 1:
		r := twoPi * (float64(length/4-j) / float64(length))
		return polySin(r), -polyCos(r)
	case 2:
		r := twoPi * (float64(j-length/4) / float64(length))
		return -polySin(r), -polyCos(r)
	default:
		r := twoPi * (float64(length/2-j) / float64(length))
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
	a64, b64 := make([]float64, nn), make([]float64, nn)
	a32, b32 := make([]float32, nn), make([]float32, nn)
	for i := 0; i < nn; i++ {
		v := float64(int32(sm64Next(&s)%2001)-1000) / 1024.0
		a64[i], a32[i] = v, float32(v)
	}
	for i := 0; i < nn; i++ {
		v := float64(int32(sm64Next(&s)%2001)-1000) / 1024.0
		b64[i], b32[i] = v, float32(v)
	}
	c64, c32 := make([]float64, nn), make([]float32, nn)
	const bs = 32
	for kk := 0; kk < nMat; kk += bs {
		kEnd := min(nMat, kk+bs)
		for i := 0; i < nMat; i++ {
			aR, a32R := a64[i*nMat:], a32[i*nMat:]
			cR, c32R := c64[i*nMat:], c32[i*nMat:]
			for j := 0; j < nMat; j++ {
				acc, acc32 := cR[j], c32R[j]
				for k := kk; k < kEnd; k++ {
					acc = float64(acc + float64(aR[k]*b64[k*nMat+j]))
					acc32 = float32(acc32 + float32(a32R[k]*b32[k*nMat+j]))
				}
				cR[j], c32R[j] = acc, acc32
			}
		}
	}
	re, im := make([]float64, lFFT), make([]float64, lFFT)
	for i := range re {
		re[i] = float64(int32(sm64Next(&s)%2001)-1000) / 1024.0
	}
	logL := bits.TrailingZeros(uint(lFFT))
	for i := 0; i < lFFT; i++ {
		rev := bits.Reverse(uint(i)) >> uint(bits.UintSize-logL)
		if int(rev) > i {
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
				re[start+j], im[start+j] = ur+tr, ui+ti
				re[start+j+half], im[start+j+half] = ur-tr, ui-ti
			}
		}
	}
	hc64, hc32, hfft := sha256.New(), sha256.New(), sha256.New()
	for _, v := range c64 {
		writeU64LE(hc64, canonF64Bits(v))
	}
	for _, v := range c32 {
		writeU32LE(hc32, canonF32Bits(v))
	}
	for _, v := range re {
		writeU64LE(hfft, canonF64Bits(v))
	}
	for _, v := range im {
		writeU64LE(hfft, canonF64Bits(v))
	}
	s64, s32, sfft := sum32(hc64), sum32(hc32), sum32(hfft)
	fin := sha256.New()
	writeU32LE(fin, uint32(nMat))
	writeU32LE(fin, uint32(lFFT))
	_, _ = fin.Write(s64[:])
	_, _ = fin.Write(s32[:])
	_, _ = fin.Write(sfft[:])
	return modResult{mod: "M14", n: uint64(lFFT), status: "EXACT", hash: sum32(fin),
		metrics: fmt.Sprintf("mat=%d,fft=%d,fma=off,ftz=0", nMat, lFFT)}
}

// ==================== CLI ====================

func parseCLI() config {
	cfg := config{
		mod: "ALL", profile: "standard", profileID: 1, mode: "stdlib", modeID: 1,
		seed: defaultSeed, threads: runtime.NumCPU(), ioMode: "tcp", fsyncOn: true,
	}
	fsyncExplicit := false
	args := os.Args[1:]
	for i := 0; i < len(args); i++ {
		switch args[i] {
		case "--mod":
			if i+1 < len(args) {
				i++
				cfg.mod = strings.ToUpper(args[i])
			}
		case "--profile":
			if i+1 < len(args) {
				i++
				cfg.profile = strings.ToLower(args[i])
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
				cfg.mode = strings.ToLower(args[i])
				if cfg.mode == "pure" {
					cfg.modeID = 0
				} else {
					cfg.mode = "stdlib"
					cfg.modeID = 1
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
				cfg.ioMode = strings.ToLower(args[i])
			}
		case "--fsync":
			if i+1 < len(args) {
				i++
				fsyncExplicit = true
				cfg.fsyncOn = strings.ToLower(args[i]) == "on"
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
	allMods := [14]string{"M01", "M02", "M03", "M04", "M05", "M06", "M07", "M08", "M09", "M10", "M11", "M12", "M13", "M14"}
	if cfg.mod != "ALL" {
		r := runOne(cfg.mod, cfg)
		fmt.Printf("AIEN_CRUCIBLE v2 mod=%s mode=%s profile=%s seed=%016x n=%d status=%s hash=%s metrics=%s\n",
			r.mod, cfg.mode, cfg.profile, cfg.seed, r.n, r.status, hex.EncodeToString(r.hash[:]), r.metrics)
		return
	}
	t0 := time.Now()
	pass := 0
	sh := sha256.New()
	_, _ = sh.Write([]byte("AIEN_CRUCIBLE_V2_SUITE\x00"))
	writeU8(sh, cfg.modeID)
	writeU8(sh, cfg.profileID)
	writeU64LE(sh, cfg.seed)
	for _, m := range allMods {
		r := runOne(m, cfg)
		fmt.Printf("AIEN_CRUCIBLE v2 mod=%s mode=%s profile=%s seed=%016x n=%d status=%s hash=%s metrics=%s\n",
			r.mod, cfg.mode, cfg.profile, cfg.seed, r.n, r.status, hex.EncodeToString(r.hash[:]), r.metrics)
		if r.status == "EXACT" {
			pass++
		}
		_, _ = sh.Write(r.hash[:])
	}
	wallMs := float64(time.Since(t0).Nanoseconds()) / 1e6
	suiteHash := sum32(sh)
	st := "EXACT"
	if pass == 0 {
		st = "FAIL"
	} else if pass < 14 {
		st = "PARTIAL"
	}
	fmt.Printf("AIEN_CRUCIBLE v2 mod=ALL mode=%s profile=%s seed=%016x pass=%d/14 status=%s hash=%s metrics=wall_ms=%.3f,verify_ms=0.000\n",
		cfg.mode, cfg.profile, cfg.seed, pass, st, hex.EncodeToString(suiteHash[:]), wallMs)
}
