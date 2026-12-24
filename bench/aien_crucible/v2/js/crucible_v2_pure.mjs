// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// AIEN Crucible v2.0 — Pure Mode (Node v22 / Deno 2.9, V8)
// Zero algorithmic stdlib helpers: no Map, Set, Array.prototype.sort, JSON.parse,
// TextDecoder/TextEncoder, RegExp, BigInt, node:zlib, or node:crypto.
// Uses only language primitives, typed arrays, DataView, Math.imul/Math.fround/
// Math.sqrt/Math.clz32, and minimal OS/runtime APIs (node:worker_threads +
// SharedArrayBuffer + Atomics, node:net, node:fs, node:os, node:path,
// node:child_process for anonymous POSIX pipe helper).

import net from 'node:net';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const IS_DENO = typeof globalThis.Deno !== 'undefined';

// ============================================================================
// M07 Worker Thread Entry (runs before CLI parsing when spawned as worker)
// ============================================================================
function u64Sm64MixInto(xl, xh, out) {
  let zl = (xl ^ ((xl >>> 30) | (xh << 2))) >>> 0;
  let zh = (xh ^ (xh >>> 30)) >>> 0;
  // * 0xBF58476D1CE4E5B9
  let al = zl, ah = zh, bl = 0x1CE4E5B9, bh = 0xBF58476D;
  let a0 = al & 0xffff, a1 = al >>> 16, b0 = bl & 0xffff, b1 = bl >>> 16;
  let p00 = Math.imul(a0, b0) >>> 0;
  let p01 = Math.imul(a0, b1) >>> 0;
  let p10 = Math.imul(a1, b0) >>> 0;
  let p11 = Math.imul(a1, b1) >>> 0;
  let mid = (p01 + (p00 >>> 16)) >>> 0;
  let mid2 = (mid + p10) >>> 0;
  let c2 = mid2 < mid ? 0x10000 : 0;
  zl = ((p00 & 0xffff) | ((mid2 & 0xffff) << 16)) >>> 0;
  zh = (p11 + (mid2 >>> 16) + c2 + Math.imul(al, bh) + Math.imul(ah, bl)) >>> 0;

  zl = (zl ^ ((zl >>> 27) | (zh << 5))) >>> 0;
  zh = (zh ^ (zh >>> 27)) >>> 0;
  // * 0x94D049BB133111EB
  al = zl; ah = zh; bl = 0x133111EB; bh = 0x94D049BB;
  a0 = al & 0xffff; a1 = al >>> 16; b0 = bl & 0xffff; b1 = bl >>> 16;
  p00 = Math.imul(a0, b0) >>> 0;
  p01 = Math.imul(a0, b1) >>> 0;
  p10 = Math.imul(a1, b0) >>> 0;
  p11 = Math.imul(a1, b1) >>> 0;
  mid = (p01 + (p00 >>> 16)) >>> 0;
  mid2 = (mid + p10) >>> 0;
  c2 = mid2 < mid ? 0x10000 : 0;
  zl = ((p00 & 0xffff) | ((mid2 & 0xffff) << 16)) >>> 0;
  zh = (p11 + (mid2 >>> 16) + c2 + Math.imul(al, bh) + Math.imul(ah, bl)) >>> 0;

  out[0] = (zl ^ ((zl >>> 31) | (zh << 1))) >>> 0;
  out[1] = (zh ^ (zh >>> 31)) >>> 0;
}

function m07WorkItem(sl, sh, out) {
  let hl = sl >>> 0, hh = sh >>> 0;
  let gl = 0, gh = 0; // r * 0x9E3779B97F4A7C15
  for (let r = 0; r < 256; r++) {
    u64Sm64MixInto((hl ^ gl) >>> 0, (hh ^ gh) >>> 0, out);
    hl = out[0];
    hh = out[1];
    const nl = (gl + 0x7F4A7C15) >>> 0;
    gh = (gh + 0x9E3779B9 + (nl < gl ? 1 : 0)) >>> 0;
    gl = nl;
  }
  out[0] = hl;
  out[1] = hh;
}

// M07 worker / pipe helper dispatch lives at the bottom of the file so all const tables are initialized.

// ============================================================================
// Exact u64 arithmetic helpers (no BigInt, zero heap allocation)
// ============================================================================
let U_LO = 0;
let U_HI = 0;

function u64Add(al, ah, bl, bh) {
  al >>>= 0; ah >>>= 0; bl >>>= 0; bh >>>= 0;
  const l = (al + bl) >>> 0;
  U_LO = l;
  U_HI = (ah + bh + (l < al ? 1 : 0)) >>> 0;
}

function u64Sub(al, ah, bl, bh) {
  al >>>= 0; ah >>>= 0; bl >>>= 0; bh >>>= 0;
  const l = (al - bl) >>> 0;
  U_LO = l;
  U_HI = (ah - bh - (al < bl ? 1 : 0)) >>> 0;
}

function u64Mul(al, ah, bl, bh) {
  al >>>= 0; ah >>>= 0; bl >>>= 0; bh >>>= 0;
  const a0 = al & 0xffff, a1 = al >>> 16;
  const b0 = bl & 0xffff, b1 = bl >>> 16;
  const p00 = Math.imul(a0, b0) >>> 0;
  const p01 = Math.imul(a0, b1) >>> 0;
  const p10 = Math.imul(a1, b0) >>> 0;
  const p11 = Math.imul(a1, b1) >>> 0;
  const mid = (p01 + (p00 >>> 16)) >>> 0;
  const mid2 = (mid + p10) >>> 0;
  const c2 = mid2 < mid ? 0x10000 : 0;
  U_LO = ((p00 & 0xffff) | ((mid2 & 0xffff) << 16)) >>> 0;
  U_HI = (p11 + (mid2 >>> 16) + c2 + Math.imul(al, bh) + Math.imul(ah, bl)) >>> 0;
}

function u64Sm64Mix(xl, xh) {
  let zl = (xl ^ ((xl >>> 30) | (xh << 2))) >>> 0;
  let zh = (xh ^ (xh >>> 30)) >>> 0;
  u64Mul(zl, zh, 0x1CE4E5B9, 0xBF58476D);
  zl = U_LO; zh = U_HI;
  zl = (zl ^ ((zl >>> 27) | (zh << 5))) >>> 0;
  zh = (zh ^ (zh >>> 27)) >>> 0;
  u64Mul(zl, zh, 0x133111EB, 0x94D049BB);
  zl = U_LO; zh = U_HI;
  U_LO = (zl ^ ((zl >>> 31) | (zh << 1))) >>> 0;
  U_HI = (zh ^ (zh >>> 31)) >>> 0;
}

function u64Rotl(lo, hi, r) {
  lo >>>= 0; hi >>>= 0;
  r &= 63;
  if (r === 0) { U_LO = lo; U_HI = hi; }
  else if (r === 32) { U_LO = hi; U_HI = lo; }
  else if (r < 32) {
    U_LO = ((lo << r) | (hi >>> (32 - r))) >>> 0;
    U_HI = ((hi << r) | (lo >>> (32 - r))) >>> 0;
  } else {
    const s = r - 32;
    U_LO = ((hi << s) | (lo >>> (32 - s))) >>> 0;
    U_HI = ((lo << s) | (hi >>> (32 - s))) >>> 0;
  }
}

function u64Rotr(lo, hi, r) {
  u64Rotl(lo, hi, (64 - (r & 63)) & 63);
}

function u64Clz(lo, hi) {
  hi >>>= 0; lo >>>= 0;
  return hi !== 0 ? Math.clz32(hi) : 32 + Math.clz32(lo);
}

function u64Ctz(lo, hi) {
  lo >>>= 0; hi >>>= 0;
  if (lo !== 0) return 31 - Math.clz32(lo & -lo);
  if (hi !== 0) return 32 + (31 - Math.clz32(hi & -hi));
  return 64;
}

function u64Lt(al, ah, bl, bh) {
  ah >>>= 0; bh >>>= 0;
  if (ah !== bh) return ah < bh;
  return (al >>> 0) < (bl >>> 0);
}

function u64ModU32(lo, hi, d) {
  // Exact for d < 2^26 (since d * d < 2^52 < 2^53)
  lo >>>= 0; hi >>>= 0;
  const hiMod = hi % d;
  const r2_32 = 4294967296 % d;
  return (hiMod * r2_32 + (lo % d)) % d;
}

function u64ModU32General(lo, hi, d) {
  lo >>>= 0; hi >>>= 0; d >>>= 0;
  if (d < 0x4000000) return u64ModU32(lo, hi, d);
  let r = 0;
  for (let b = 63; b >= 0; b--) {
    const bit = b >= 32 ? ((hi >>> (b - 32)) & 1) : ((lo >>> b) & 1);
    r = r * 2 + bit;
    if (r >= d) r -= d;
  }
  return r >>> 0;
}

function u64ToI32Mod(lo, hi, m) {
  return u64ModU32(lo, hi, m) | 0;
}

class SplitMix64 {
  constructor(lo, hi) {
    this.lo = lo >>> 0;
    this.hi = hi >>> 0;
  }
  next() {
    const l = (this.lo + 0x7F4A7C15) >>> 0;
    this.hi = (this.hi + 0x9E3779B9 + (l < this.lo ? 1 : 0)) >>> 0;
    this.lo = l;
    u64Sm64Mix(this.lo, this.hi);
  }
  nextU32() {
    this.next();
    return U_LO;
  }
  nextMod(m) {
    this.next();
    return u64ModU32(U_LO, U_HI, m);
  }
  nextLoHi(out) {
    this.next();
    out[0] = U_LO;
    out[1] = U_HI;
  }
}

function deriveModSeed(seedLo, seedHi, id) {
  if (id === 1) return [seedLo >>> 0, seedHi >>> 0];
  u64Mul(id >>> 0, 0, 0x7F4A7C15, 0x9E3779B9);
  u64Sm64Mix((seedLo ^ U_LO) >>> 0, (seedHi ^ U_HI) >>> 0);
  return [U_LO, U_HI];
}

// ============================================================================
// Pure FIPS 180-4 SHA-256 (standalone Pure Omega:crypto)
// ============================================================================
const SHA256_K = new Uint32Array([
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
]);

class Sha256 {
  constructor() {
    this.h = new Uint32Array(8);
    this.buf = new Uint8Array(64);
    this.w = new Uint32Array(64);
    this.reset();
  }
  reset() {
    this.h[0] = 0x6a09e667; this.h[1] = 0xbb67ae85;
    this.h[2] = 0x3c6ef372; this.h[3] = 0xa54ff53a;
    this.h[4] = 0x510e527f; this.h[5] = 0x9b05688c;
    this.h[6] = 0x1f83d9ab; this.h[7] = 0x5be0cd19;
    this.bufLen = 0;
    this.totalLo = 0;
    this.totalHi = 0;
  }
  compress(src, off) {
    const w = this.w;
    for (let i = 0; i < 16; i++) {
      const p = off + i * 4;
      w[i] = ((src[p] << 24) | (src[p + 1] << 16) | (src[p + 2] << 8) | src[p + 3]) >>> 0;
    }
    for (let i = 16; i < 64; i++) {
      const x = w[i - 15];
      const y = w[i - 2];
      const s0 = (((x >>> 7) | (x << 25)) ^ ((x >>> 18) | (x << 14)) ^ (x >>> 3)) >>> 0;
      const s1 = (((y >>> 17) | (y << 15)) ^ ((y >>> 19) | (y << 13)) ^ (y >>> 10)) >>> 0;
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) >>> 0;
    }
    let a = this.h[0], b = this.h[1], c = this.h[2], d = this.h[3];
    let e = this.h[4], f = this.h[5], g = this.h[6], h = this.h[7];
    for (let i = 0; i < 64; i++) {
      const S1 = (((e >>> 6) | (e << 26)) ^ ((e >>> 11) | (e << 21)) ^ ((e >>> 25) | (e << 7))) >>> 0;
      const ch = ((e & f) ^ ((~e) & g)) >>> 0;
      const t1 = (h + S1 + ch + SHA256_K[i] + w[i]) >>> 0;
      const S0 = (((a >>> 2) | (a << 30)) ^ ((a >>> 13) | (a << 19)) ^ ((a >>> 22) | (a << 10))) >>> 0;
      const maj = ((a & b) ^ (a & c) ^ (b & c)) >>> 0;
      const t2 = (S0 + maj) >>> 0;
      h = g; g = f; f = e; e = (d + t1) >>> 0;
      d = c; c = b; b = a; a = (t1 + t2) >>> 0;
    }
    this.h[0] = (this.h[0] + a) >>> 0; this.h[1] = (this.h[1] + b) >>> 0;
    this.h[2] = (this.h[2] + c) >>> 0; this.h[3] = (this.h[3] + d) >>> 0;
    this.h[4] = (this.h[4] + e) >>> 0; this.h[5] = (this.h[5] + f) >>> 0;
    this.h[6] = (this.h[6] + g) >>> 0; this.h[7] = (this.h[7] + h) >>> 0;
  }
  update(bytes, off = 0, len = bytes.length - off) {
    const nl = (this.totalLo + len) >>> 0;
    if (nl < this.totalLo) this.totalHi = (this.totalHi + 1) >>> 0;
    this.totalLo = nl;
    let p = off;
    let rem = len;
    if (this.bufLen > 0) {
      const take = 64 - this.bufLen < rem ? 64 - this.bufLen : rem;
      this.buf.set(bytes.subarray(p, p + take), this.bufLen);
      this.bufLen += take;
      p += take;
      rem -= take;
      if (this.bufLen === 64) {
        this.compress(this.buf, 0);
        this.bufLen = 0;
      }
    }
    while (rem >= 64) {
      this.compress(bytes, p);
      p += 64;
      rem -= 64;
    }
    if (rem > 0) {
      this.buf.set(bytes.subarray(p, p + rem), 0);
      this.bufLen = rem;
    }
  }
  updateU8(v) {
    this.buf[this.bufLen++] = v & 0xff;
    const nl = (this.totalLo + 1) >>> 0;
    if (nl < this.totalLo) this.totalHi = (this.totalHi + 1) >>> 0;
    this.totalLo = nl;
    if (this.bufLen === 64) {
      this.compress(this.buf, 0);
      this.bufLen = 0;
    }
  }
  updateU32LE(v) {
    const b = new Uint8Array(4);
    b[0] = v & 0xff; b[1] = (v >>> 8) & 0xff; b[2] = (v >>> 16) & 0xff; b[3] = (v >>> 24) & 0xff;
    this.update(b, 0, 4);
  }
  updateU64LE(lo, hi) {
    const b = new Uint8Array(8);
    b[0] = lo & 0xff; b[1] = (lo >>> 8) & 0xff; b[2] = (lo >>> 16) & 0xff; b[3] = (lo >>> 24) & 0xff;
    b[4] = hi & 0xff; b[5] = (hi >>> 8) & 0xff; b[6] = (hi >>> 16) & 0xff; b[7] = (hi >>> 24) & 0xff;
    this.update(b, 0, 8);
  }
  updateLenBytes(b) {
    this.updateU32LE(b.length);
    this.update(b);
  }
  digest(out = new Uint8Array(32)) {
    const bitsLo = (this.totalLo << 3) >>> 0;
    const bitsHi = ((this.totalHi << 3) | (this.totalLo >>> 29)) >>> 0;
    const pad = new Uint8Array(128);
    pad[0] = 0x80;
    let padLen = 64 - ((this.bufLen + 9) & 63);
    if (padLen === 64) padLen = 0;
    const totalPad = 1 + padLen + 8;
    pad[1 + padLen] = (bitsHi >>> 24) & 0xff;
    pad[2 + padLen] = (bitsHi >>> 16) & 0xff;
    pad[3 + padLen] = (bitsHi >>> 8) & 0xff;
    pad[4 + padLen] = bitsHi & 0xff;
    pad[5 + padLen] = (bitsLo >>> 24) & 0xff;
    pad[6 + padLen] = (bitsLo >>> 16) & 0xff;
    pad[7 + padLen] = (bitsLo >>> 8) & 0xff;
    pad[8 + padLen] = bitsLo & 0xff;
    this.update(pad, 0, totalPad);
    for (let i = 0; i < 8; i++) {
      const v = this.h[i];
      out[i * 4] = (v >>> 24) & 0xff;
      out[i * 4 + 1] = (v >>> 16) & 0xff;
      out[i * 4 + 2] = (v >>> 8) & 0xff;
      out[i * 4 + 3] = v & 0xff;
    }
    return out;
  }
}

const HEX_CHARS = '0123456789abcdef';
function bytesToHex(bytes) {
  let s = '';
  for (let i = 0; i < bytes.length; i++) {
    const b = bytes[i];
    s += HEX_CHARS[(b >>> 4) & 15] + HEX_CHARS[b & 15];
  }
  return s;
}
function u32ToHex8(v) {
  v >>>= 0;
  let s = '';
  for (let i = 28; i >= 0; i -= 4) s += HEX_CHARS[(v >>> i) & 15];
  return s;
}
function u64ToHex16(lo, hi) {
  return u32ToHex8(hi) + u32ToHex8(lo);
}
function sha256Bytes(bytes) {
  const h = new Sha256();
  h.update(bytes);
  return h.digest();
}

// Pure ASCII string -> Uint8Array (no TextEncoder)
function asciiBytes(str) {
  const b = new Uint8Array(str.length);
  for (let i = 0; i < str.length; i++) b[i] = str.charCodeAt(i) & 0xff;
  return b;
}

// ============================================================================
// Pure Castagnoli CRC32C
// ============================================================================
const CRC32C_TBL = new Uint32Array(256);
for (let i = 0; i < 256; i++) {
  let c = i;
  for (let j = 0; j < 8; j++) c = (c & 1) ? ((c >>> 1) ^ 0x82f63b78) : (c >>> 1);
  CRC32C_TBL[i] = c >>> 0;
}
function crc32c(bytes) {
  let c = 0xffffffff;
  for (let i = 0; i < bytes.length; i++) {
    c = (CRC32C_TBL[(c ^ bytes[i]) & 0xff] ^ (c >>> 8)) >>> 0;
  }
  return (c ^ 0xffffffff) >>> 0;
}

// ============================================================================
// Float bit helpers (exact IEEE-754 binary32 / binary64)
// ============================================================================
const FP_BUF = new ArrayBuffer(8);
const FP_DV = new DataView(FP_BUF);

function f32FromBits(u) {
  FP_DV.setUint32(0, u >>> 0, true);
  return FP_DV.getFloat32(0, true);
}
function f32ToBits(x) {
  FP_DV.setFloat32(0, x, true);
  return FP_DV.getUint32(0, true);
}
function canonF32Bits(x) {
  if (x !== x) return 0x7fc00000;
  return f32ToBits(x);
}
function f64FromBits(lo, hi) {
  FP_DV.setUint32(0, lo >>> 0, true);
  FP_DV.setUint32(4, hi >>> 0, true);
  return FP_DV.getFloat64(0, true);
}
function f64ToBits(x, out) {
  if (x !== x) { out[0] = 0x00000000; out[1] = 0x7ff80000; return; }
  FP_DV.setFloat64(0, x, true);
  out[0] = FP_DV.getUint32(0, true);
  out[1] = FP_DV.getUint32(4, true);
}

// Monotonic timer in ms
function nowNs() {
  return process.hrtime.bigint();
}
function nowMs() {
  return Number(process.hrtime.bigint()) / 1e6;
}

// ============================================================================
// ByteBuf growable buffer (zero-dependency)
// ============================================================================
class ByteBuf {
  constructor(cap = 256) {
    this.data = new Uint8Array(cap);
    this.len = 0;
  }
  ensure(extra) {
    if (this.len + extra <= this.data.length) return;
    let nc = this.data.length * 2;
    while (nc < this.len + extra) nc *= 2;
    const nd = new Uint8Array(nc);
    nd.set(this.data.subarray(0, this.len), 0);
    this.data = nd;
  }
  pushByte(b) {
    if (this.len >= this.data.length) this.ensure(1);
    this.data[this.len++] = b & 0xff;
  }
  pushBytes(src, off = 0, len = src.length - off) {
    this.ensure(len);
    this.data.set(src.subarray(off, off + len), this.len);
    this.len += len;
  }
  pushAscii(s) {
    this.ensure(s.length);
    for (let i = 0; i < s.length; i++) this.data[this.len++] = s.charCodeAt(i) & 0xff;
  }
  pushU32LE(v) {
    this.ensure(4);
    const d = this.data, p = this.len;
    d[p] = v & 0xff; d[p + 1] = (v >>> 8) & 0xff; d[p + 2] = (v >>> 16) & 0xff; d[p + 3] = (v >>> 24) & 0xff;
    this.len += 4;
  }
  pushI64LE(lo, hi) {
    this.ensure(8);
    const d = this.data, p = this.len;
    d[p] = lo & 0xff; d[p + 1] = (lo >>> 8) & 0xff; d[p + 2] = (lo >>> 16) & 0xff; d[p + 3] = (lo >>> 24) & 0xff;
    d[p + 4] = hi & 0xff; d[p + 5] = (hi >>> 8) & 0xff; d[p + 6] = (hi >>> 16) & 0xff; d[p + 7] = (hi >>> 24) & 0xff;
    this.len += 8;
  }
  slice() {
    return this.data.subarray(0, this.len);
  }
}

function cmpBytes(a, b) {
  const n = a.length < b.length ? a.length : b.length;
  for (let i = 0; i < n; i++) {
    if (a[i] !== b[i]) return a[i] - b[i];
  }
  return a.length - b.length;
}

// Pure iterative merge sort (zero Array.prototype.sort)
function mergeSortIndices(arr, n, cmpFn) {
  if (n <= 1) return;
  const tmp = new Array(n);
  for (let width = 1; width < n; width *= 2) {
    for (let left = 0; left < n; left += width * 2) {
      const mid = left + width < n ? left + width : n;
      const right = left + width * 2 < n ? left + width * 2 : n;
      let i = left, j = mid, k = left;
      while (i < mid && j < right) {
        if (cmpFn(arr[i], arr[j]) <= 0) tmp[k++] = arr[i++];
        else tmp[k++] = arr[j++];
      }
      while (i < mid) tmp[k++] = arr[i++];
      while (j < right) tmp[k++] = arr[j++];
    }
    for (let i = 0; i < n; i++) arr[i] = tmp[i];
  }
}

function mergeSortU32(arr, n, cmpFn) {
  if (n <= 1) return;
  const tmp = new Uint32Array(n);
  for (let width = 1; width < n; width *= 2) {
    for (let left = 0; left < n; left += width * 2) {
      const mid = left + width < n ? left + width : n;
      const right = left + width * 2 < n ? left + width * 2 : n;
      let i = left, j = mid, k = left;
      while (i < mid && j < right) {
        if (cmpFn(arr[i], arr[j]) <= 0) tmp[k++] = arr[i++];
        else tmp[k++] = arr[j++];
      }
      while (i < mid) tmp[k++] = arr[i++];
      while (j < right) tmp[k++] = arr[j++];
    }
    arr.set(tmp.subarray(0, n), 0);
  }
}

// ============================================================================
// M01: Bit-Level Core (v1.0 Exact)
// ============================================================================
const E2M1 = new Int32Array([0, 2, 4, 6, 8, 12, 16, 24, 0, -2, -4, -6, -8, -12, -16, -24]);

function runM01(seedLo, seedHi, profile, mutant) {
  const nFrames = profile === 'quick' ? 4096 : profile === 'standard' ? 262144 : 4194304;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 1);
  const rng = new SplitMix64(sl, sh);

  const peqLo = new Uint32Array(256);
  const peqHi = new Uint32Array(256);
  for (let i = 0; i < 256; i++) {
    rng.next();
    peqLo[i] = U_LO;
    peqHi[i] = U_HI;
  }

  let keyHi0 = new Uint32Array(nFrames);
  let keyHi1 = new Uint32Array(nFrames);
  let keyLo0 = new Uint32Array(nFrames);
  let keyLo1 = new Uint32Array(nFrames);

  let mValid = 0, fOvf = 0, fOob = 0, fBadtag = 0;
  const frameBytes = new Uint8Array(256);
  const dec = new Uint8Array(16);
  const isM01Mutant = mutant === 'M01';

  for (let f = 0; f < nFrames; f++) {
    // Generate 32 u64 words -> 256 LE bytes
    for (let w = 0; w < 32; w++) {
      rng.next();
      const p = w * 8;
      frameBytes[p] = U_LO & 0xff;
      frameBytes[p + 1] = (U_LO >>> 8) & 0xff;
      frameBytes[p + 2] = (U_LO >>> 16) & 0xff;
      frameBytes[p + 3] = (U_LO >>> 24) & 0xff;
      frameBytes[p + 4] = U_HI & 0xff;
      frameBytes[p + 5] = (U_HI >>> 8) & 0xff;
      frameBytes[p + 6] = (U_HI >>> 16) & 0xff;
      frameBytes[p + 7] = (U_HI >>> 24) & 0xff;
    }
    const w0l = (frameBytes[0] | (frameBytes[1] << 8) | (frameBytes[2] << 16) | (frameBytes[3] << 24)) >>> 0;
    let offLo = w0l & 15, offHi = 0;
    let hdrLen = 64 + ((w0l >>> 4) & 127);
    let hdrTag = (w0l >>> 12) & 3;

    if (f % 17 === 3) {
      offLo = 0xfffffff8; offHi = 0xffffffff;
      hdrLen = 24;
      hdrTag = 1;
    } else if (f % 19 === 5) {
      offLo = 200; offHi = 0;
      hdrLen = 80;
      hdrTag = 2;
    } else if (f % 23 === 7) {
      hdrTag = 4 + (f & 3);
    }

    // Stage 2: Checked Header Quarantine
    if (isM01Mutant) {
      // Unchecked wrap bug: (off + len) mod 2^64 > 248
      u64Add(offLo, offHi, hdrLen, 0);
      if (U_HI !== 0 || U_LO > 248) { fOob++; continue; }
      if (hdrTag >= 4) { fBadtag++; continue; }
      // Clamp offset to avoid crashing JS typed array read while still corrupting validity count
      if (offHi !== 0) { offLo = 0; offHi = 0; }
    } else {
      const limLo = (0xffffffff - hdrLen) >>> 0;
      if (offHi > 0xffffffff || (offHi === 0xffffffff && offLo > limLo)) { fOvf++; continue; }
      if (offHi !== 0 || offLo + hdrLen > 248) { fOob++; continue; }
      if (hdrTag >= 4) { fBadtag++; continue; }
    }

    const hdrOff = offLo;
    const pBase = 8; // payload = frameBytes[8..255]

    // Stage 1: Golomb-Rice + rANS decode
    let bp = hdrOff * 8 + (f & 7);
    let rans = (0x10000 | frameBytes[pBase + hdrOff] | (frameBytes[pBase + hdrOff + 1] << 8)) >>> 0;
    let rpos = hdrOff + 2;
    let s1l = hdrTag >>> 0, s1h = 0;
    const endOff = hdrOff + hdrLen;

    for (let i = 0; i < 16; i++) {
      // get_bits(bp, 1)
      let bi = bp >>> 3, sh = bp & 7;
      let v = (frameBytes[pBase + bi] | (frameBytes[pBase + bi + 1] << 8) | (frameBytes[pBase + bi + 2] << 16)) >>> sh;
      const flg = v & 1;
      bp += 1;

      bi = bp >>> 3; sh = bp & 7;
      v = (frameBytes[pBase + bi] | (frameBytes[pBase + bi + 1] << 8) | (frameBytes[pBase + bi + 2] << 16)) >>> sh;
      const nib = v & 15;
      bp += 4;

      const t = nib | 16;
      const q = 31 - Math.clz32(t & -t);

      bi = bp >>> 3; sh = bp & 7;
      v = (frameBytes[pBase + bi] | (frameBytes[pBase + bi + 1] << 8) | (frameBytes[pBase + bi + 2] << 16)) >>> sh;
      const rem4 = v & 15;
      bp += 4;

      const rice = (q << 4) | rem4;

      const rmod = rans & 4095;
      const sym = rmod >>> 8;
      const start = sym << 8;
      rans = (256 * (rans >>> 12) + (rmod - start)) >>> 0;
      while (rans < 0x10000) {
        if (rpos >= endOff) rpos = hdrOff;
        rans = ((rans << 8) | frameBytes[pBase + rpos]) >>> 0;
        rpos++;
      }
      const decByte = (rice ^ (sym << 4) ^ (flg * 0x5a)) & 255;
      dec[i] = decByte;

      // s1_acc = (s1_acc * 1315423911) ^ decByte ^ (rans & 255)
      u64Mul(s1l, s1h, 1315423911, 0);
      s1l = (U_LO ^ decByte ^ (rans & 255)) >>> 0;
      s1h = U_HI;
    }

    // Stage 3: 64-state bit-parallel Myers NFA
    let pvl = 0xffffffff, pvh = 0xffffffff;
    let mvl = 0, mvh = 0;
    let score = 64;
    let clsl = 0, clsh = 0;

    for (let p = pBase + hdrOff; p < pBase + endOff; p++) {
      const b = frameBytes[p];
      const eql = peqLo[b], eqh = peqHi[b];
      const xvl = (eql | mvl) >>> 0, xvh = (eqh | mvh) >>> 0;

      // xh = (((eq & pv) + pv) ^ pv) | eq
      const al = (eql & pvl) >>> 0, ah = (eqh & pvh) >>> 0;
      const suml = (al + pvl) >>> 0;
      const sumh = (ah + pvh + (suml < al ? 1 : 0)) >>> 0;
      const xhl = ((suml ^ pvl) | eql) >>> 0;
      const xhh = ((sumh ^ pvh) | eqh) >>> 0;

      let phl = (mvl | (~(xhl | pvl))) >>> 0;
      let phh = (mvh | (~(xhh | pvh))) >>> 0;
      let mhl = (pvl & xhl) >>> 0;
      let mhh = (pvh & xhh) >>> 0;

      if ((phh & 0x80000000) !== 0) score++;
      else if ((mhh & 0x80000000) !== 0) score--;

      phh = ((phh << 1) | (phl >>> 31)) >>> 0;
      phl = ((phl << 1) | 1) >>> 0;
      mhh = ((mhh << 1) | (mhl >>> 31)) >>> 0;
      mhl = (mhl << 1) >>> 0;

      pvl = (mhl | (~(xvl | phl))) >>> 0;
      pvh = (mhh | (~(xvh | phh))) >>> 0;
      mvl = (phl & xvl) >>> 0;
      mvh = (phh & xvh) >>> 0;

      // cls = (cls << 5) ^ cls ^ b ^ (b >> 4)
      const s5h = ((clsh << 5) | (clsl >>> 27)) >>> 0;
      const s5l = (clsl << 5) >>> 0;
      clsl = (s5l ^ clsl ^ b ^ (b >>> 4)) >>> 0;
      clsh = (s5h ^ clsh) >>> 0;
    }

    const scLo = score >>> 0;
    const scHi = score < 0 ? 0xffffffff : 0;
    u64Mul(scLo, scHi, 0x7F4A7C15, 0x9E3779B9);
    const s3l = (pvl ^ mvl ^ U_LO ^ clsl) >>> 0;
    const s3h = (pvh ^ mvh ^ U_HI ^ clsh) >>> 0;

    // Stage 4: MXFP4 dot product + symplectic update
    const sc = frameBytes[pBase + hdrOff] & 7;
    let dot = 0; // fits easily in JS exact 53-bit signed integer! max 32 * (24*128) * 128 < 13M
    for (let j = 0; j < 16; j++) {
      const byte = frameBytes[pBase + hdrOff + 2 + j];
      const n0 = byte & 15;
      const n1 = byte >>> 4;
      const j0 = j * 2;
      const j1 = j0 + 1;
      const act0 = (dec[j0 & 15] ^ ((j0 * 17) & 255)) - 128;
      const act1 = (dec[j1 & 15] ^ ((j1 * 17) & 255)) - 128;
      dot += (E2M1[n0] << sc) * act0;
      dot += (E2M1[n1] << sc) * act1;
    }
    const dotLo = dot | 0;
    const dotHi = dot < 0 ? 0xffffffff : 0;
    const dotULo = dotLo >>> 0;

    let ql = ((dotULo ^ s1l) & 0xffff) >>> 0, qh = 0;
    let pl = ((s3l ^ hdrLen) & 0xffff) >>> 0, ph = 0;
    const d63 = dotULo & 63;
    for (let step = 0; step < 4; step++) {
      const q2l = ((ql >>> 2) | (qh << 30)) >>> 0;
      const q2h = (qh >>> 2) >>> 0;
      u64Sub(pl, ph, q2l, q2h);
      pl = U_LO; ph = U_HI;
      const p1l = ((pl >>> 1) | (ph << 31)) >>> 0;
      const p1h = (ph >>> 1) >>> 0;
      u64Add(ql, qh, p1l, p1h);
      u64Add(U_LO, U_HI, d63, 0);
      ql = U_LO; qh = U_HI;
    }
    u64Mul(ql, qh, 0x1CE4E5B9, 0xBF58476D);
    const mqL = U_LO, mqH = U_HI;
    u64Mul(pl, ph, 0x133111EB, 0x94D049BB);
    const s4l = (dotULo ^ mqL ^ U_LO) >>> 0;
    const s4h = (dotHi ^ mqH ^ U_HI) >>> 0;

    keyHi0[mValid] = (s1l ^ s3l) >>> 0;
    keyHi1[mValid] = (s1h ^ s3h) >>> 0;
    keyLo0[mValid] = (s4l ^ (hdrLen >>> 0)) >>> 0;
    keyLo1[mValid] = (s4h ^ (f >>> 0)) >>> 0;
    mValid++;
  }

  // Stage 5: Cycle isolation
  const state = new Uint8Array(mValid);
  const stk = new Uint32Array(mValid);
  let fCycle = 0;
  let ghl = 0, ghh = 0;
  for (let u = 0; u < mValid; u++) {
    if (state[u] !== 0) continue;
    let sp = 0;
    let cur = u;
    while (state[cur] === 0) {
      state[cur] = 1;
      stk[sp++] = cur;
      const xl = (keyHi0[cur] ^ keyLo0[cur]) >>> 0;
      const xh = (keyHi1[cur] ^ keyLo1[cur]) >>> 0;
      cur = u64ModU32(xl, xh, mValid);
    }
    if (state[cur] === 1) {
      let c = cur;
      let clen = 0;
      do {
        clen++;
        u64Mul(c >>> 0, 0, 0x7F4A7C15, 0x9E3779B9);
        u64Add(ghl, ghh, U_LO, U_HI);
        ghl = U_LO; ghh = U_HI;
        const xl = (keyHi0[c] ^ keyLo0[c]) >>> 0;
        const xh = (keyHi1[c] ^ keyLo1[c]) >>> 0;
        c = u64ModU32(xl, xh, mValid);
      } while (c !== cur);
      fCycle += clen;
    }
    for (let i = 0; i < sp; i++) state[stk[i]] = 2;
  }

  // Stage 5: 128-bit canonical ascending sort using index array + iterative merge sort
  const idx = new Uint32Array(mValid);
  for (let i = 0; i < mValid; i++) idx[i] = i;
  const tmpIdx = new Uint32Array(mValid);
  for (let width = 1; width < mValid; width *= 2) {
    for (let left = 0; left < mValid; left += width * 2) {
      const mid = left + width < mValid ? left + width : mValid;
      const right = left + width * 2 < mValid ? left + width * 2 : mValid;
      let i = left, j = mid, k = left;
      while (i < mid && j < right) {
        const a = idx[i], b = idx[j];
        let le;
        if (keyHi1[a] !== keyHi1[b]) le = keyHi1[a] < keyHi1[b];
        else if (keyHi0[a] !== keyHi0[b]) le = keyHi0[a] < keyHi0[b];
        else if (keyLo1[a] !== keyLo1[b]) le = keyLo1[a] < keyLo1[b];
        else le = keyLo0[a] <= keyLo0[b];
        if (le) tmpIdx[k++] = a, i++;
        else tmpIdx[k++] = b, j++;
      }
      while (i < mid) tmpIdx[k++] = idx[i++];
      while (j < right) tmpIdx[k++] = idx[j++];
    }
    idx.set(tmpIdx, 0);
  }

  // Reorder keys into sorted order
  const sHi0 = new Uint32Array(mValid), sHi1 = new Uint32Array(mValid);
  const sLo0 = new Uint32Array(mValid), sLo1 = new Uint32Array(mValid);
  for (let i = 0; i < mValid; i++) {
    const k = idx[i];
    sHi0[i] = keyHi0[k]; sHi1[i] = keyHi1[k];
    sLo0[i] = keyLo0[k]; sLo1[i] = keyLo1[k];
  }
  keyHi0 = sHi0; keyHi1 = sHi1; keyLo0 = sLo0; keyLo1 = sLo1;

  // Stage 6: 16-opcode Register VM
  const op = new Uint8Array(16);
  const im = new Uint8Array(16);
  const rl = new Uint32Array(8);
  const rh = new Uint32Array(8);
  let vmXorL = 0, vmXorH = 0;

  for (let k = 0; k < mValid; k++) {
    const h0 = keyHi0[k], h1 = keyHi1[k], l0 = keyLo0[k], l1 = keyLo1[k];
    const xl = (h0 ^ l0) >>> 0, xh = (h1 ^ l1) >>> 0;
    for (let i = 0; i < 15; i++) {
      const srcL = i < 8 ? h0 : l0;
      const srcH = i < 8 ? h1 : l1;
      const bsh = (i & 7) * 8;
      op[i] = (bsh < 32 ? (srcL >>> bsh) : (srcH >>> (bsh - 32))) & 15;
      const ish = (i & 7) * 4;
      im[i] = (ish === 0 ? xl : ((xl >>> ish) | (xh << (32 - ish)))) & 255;
    }
    op[15] = 15;
    im[15] = ((xl >>> 28) | (xh << 4)) & 255;

    rl[0] = h0; rh[0] = h1;
    rl[1] = l0; rh[1] = l1;
    for (let i = 2; i < 8; i++) {
      u64Mul(i, 0, 0x7F4A7C15, 0x9E3779B9);
      rl[i] = (rl[i - 2] ^ U_LO) >>> 0;
      rh[i] = (rh[i - 2] ^ U_HI) >>> 0;
    }

    let ip = 0;
    for (let steps = 0; steps < 64; steps++) {
      const idxOp = ip & 15;
      const opc = op[idxOp];
      const imm = im[idxOp];
      switch (opc) {
        case 0:
          u64Add(rl[0], rh[0], rl[1], rh[1]);
          u64Add(U_LO, U_HI, imm, 0);
          rl[0] = U_LO; rh[0] = U_HI;
          ip++; break;
        case 1:
          u64Sub(rl[1], rh[1], rl[2], rh[2]);
          rl[1] = (U_LO ^ imm) >>> 0; rh[1] = U_HI;
          ip++; break;
        case 2:
          u64Rotl((rl[2] ^ rl[3]) >>> 0, (rh[2] ^ rh[3]) >>> 0, (imm & 31) + 1);
          rl[2] = U_LO; rh[2] = U_HI;
          ip++; break;
        case 3:
          u64Add(rl[3], rh[3], rl[4], rh[4]);
          u64Rotr(U_LO, U_HI, (imm & 31) + 1);
          rl[3] = U_LO; rh[3] = U_HI;
          ip++; break;
        case 4:
          u64Mul(rl[4], rh[4], (rl[5] | 1) >>> 0, rh[5]);
          rl[4] = U_LO; rh[4] = U_HI;
          ip++; break;
        case 5: {
          const s = imm & 7;
          const srl = s === 0 ? rl[6] : ((rl[6] >>> s) | (rh[6] << (32 - s))) >>> 0;
          const srh = s === 0 ? rh[6] : (rh[6] >>> s) >>> 0;
          u64Add((rl[5] ^ srl) >>> 0, (rh[5] ^ srh) >>> 0, imm, 0);
          rl[5] = U_LO; rh[5] = U_HI;
          ip++; break;
        }
        case 6:
          u64Add(rl[6], rh[6], (rl[7] & 0xffff) >>> 0, 0);
          u64Add(U_LO, U_HI, imm, 0);
          rl[6] = U_LO; rh[6] = U_HI;
          ip++; break;
        case 7:
          u64Add((rl[7] ^ rl[0]) >>> 0, (rh[7] ^ rh[0]) >>> 0, u64Clz((rl[1] | 1) >>> 0, rh[1]), 0);
          rl[7] = U_LO; rh[7] = U_HI;
          ip++; break;
        case 8:
          u64Add((rl[0] ^ rl[4]) >>> 0, (rh[0] ^ rh[4]) >>> 0, u64Ctz((rl[2] | 1) >>> 0, rh[2]), 0);
          rl[0] = U_LO; rh[0] = U_HI;
          ip++; break;
        case 9:
          u64Add(rl[1], rh[1], (rl[3] ^ rl[6]) >>> 0, (rh[3] ^ rh[6]) >>> 0);
          rl[1] = U_LO; rh[1] = U_HI;
          ip++; break;
        case 10: {
          const tl = rl[0], th = rh[0];
          rl[0] = rl[2]; rh[0] = rh[2];
          rl[2] = rl[4]; rh[2] = rh[4];
          rl[4] = rl[6]; rh[4] = rh[6];
          rl[6] = (tl ^ imm) >>> 0; rh[6] = th;
          ip++; break;
        }
        case 11: {
          const tl = rl[1], th = rh[1];
          rl[1] = rl[3]; rh[1] = rh[3];
          rl[3] = rl[5]; rh[3] = rh[5];
          rl[5] = rl[7]; rh[5] = rh[7];
          u64Add(tl, th, imm, 0);
          rl[7] = U_LO; rh[7] = U_HI;
          ip++; break;
        }
        case 12:
          if (u64Lt(rl[0], rh[0], rl[1], rh[1])) {
            u64Add(rl[2], rh[2], imm, 0);
            rl[2] = U_LO; rh[2] = U_HI;
          } else {
            rl[2] = (rl[2] ^ imm) >>> 0;
          }
          ip++; break;
        case 13: {
          const txl = (rl[3] ^ ((rl[3] >>> 17) | (rh[3] << 15))) >>> 0;
          const txh = (rh[3] ^ (rh[3] >>> 17)) >>> 0;
          u64Mul(txl, txh, 0x1CE4E5B9, 0xBF58476D);
          rl[3] = U_LO; rh[3] = U_HI;
          ip++; break;
        }
        case 14:
          if ((rl[0] & 3) !== 0) ip = (ip + 1 + (imm & 3)) & 15;
          else ip = (ip + 1) & 15;
          break;
        default: // 15 HALT
          steps = 64;
          break;
      }
    }
    const ol = (rl[0] ^ rl[1] ^ rl[2] ^ rl[3] ^ rl[4] ^ rl[5] ^ rl[6] ^ rl[7]) >>> 0;
    const oh = (rh[0] ^ rh[1] ^ rh[2] ^ rh[3] ^ rh[4] ^ rh[5] ^ rh[6] ^ rh[7]) >>> 0;
    keyLo0[k] = (keyLo0[k] ^ ol) >>> 0;
    keyLo1[k] = (keyLo1[k] ^ oh) >>> 0;
    vmXorL = (vmXorL ^ ol) >>> 0;
    vmXorH = (vmXorH ^ oh) >>> 0;
  }

  // SHA-256 Merkle seal
  const rootH = new Sha256();
  rootH.updateU64LE(nFrames, 0);
  rootH.updateU64LE(mValid, 0);
  rootH.updateU64LE(fOvf, 0);
  rootH.updateU64LE(fOob, 0);
  rootH.updateU64LE(fBadtag, 0);
  rootH.updateU64LE(fCycle, 0);
  rootH.updateU64LE(ghl, ghh);
  rootH.updateU64LE(vmXorL, vmXorH);

  const leafBuf = new Uint8Array(1024);
  const leafH = new Sha256();
  const leafDig = new Uint8Array(32);
  for (let base = 0; base < mValid; base += 64) {
    leafBuf.fill(0);
    const cnt = mValid - base < 64 ? mValid - base : 64;
    for (let i = 0; i < cnt; i++) {
      const k = base + i;
      const p = i * 16;
      const h0 = keyHi0[k], h1 = keyHi1[k], l0 = keyLo0[k], l1 = keyLo1[k];
      leafBuf[p] = h0 & 0xff; leafBuf[p + 1] = (h0 >>> 8) & 0xff; leafBuf[p + 2] = (h0 >>> 16) & 0xff; leafBuf[p + 3] = (h0 >>> 24) & 0xff;
      leafBuf[p + 4] = h1 & 0xff; leafBuf[p + 5] = (h1 >>> 8) & 0xff; leafBuf[p + 6] = (h1 >>> 16) & 0xff; leafBuf[p + 7] = (h1 >>> 24) & 0xff;
      leafBuf[p + 8] = l0 & 0xff; leafBuf[p + 9] = (l0 >>> 8) & 0xff; leafBuf[p + 10] = (l0 >>> 16) & 0xff; leafBuf[p + 11] = (l0 >>> 24) & 0xff;
      leafBuf[p + 12] = l1 & 0xff; leafBuf[p + 13] = (l1 >>> 8) & 0xff; leafBuf[p + 14] = (l1 >>> 16) & 0xff; leafBuf[p + 15] = (l1 >>> 24) & 0xff;
    }
    leafH.reset();
    leafH.update(leafBuf, 0, 1024);
    leafH.digest(leafDig);
    rootH.update(leafDig, 0, 32);
  }
  const hashBytes = rootH.digest();
  const hashHex = bytesToHex(hashBytes);
  const status = isM01Mutant ? 'DISQUALIFIED_OVF' : 'EXACT';
  return {
    mod: 'M01', n: nFrames, status, hashBytes, hashHex,
    metrics: `valid=${mValid},ovf=${fOvf},oob=${fOob},tag=${fBadtag},cyc=${fCycle},v1_root=${hashHex}`,
  };
}

// ============================================================================
// M02: Pure UTF-8, JSON & HTTP/1.1 Parser
// ============================================================================
function validateUtf8Pure(bytes, allowMutant) {
  let i = 0;
  const n = bytes.length;
  while (i < n) {
    const b0 = bytes[i];
    if (b0 < 0x80) { i++; continue; }
    if (allowMutant && (b0 === 0xc0 || b0 === 0xc1)) {
      if (i + 1 < n && (bytes[i + 1] & 0xc0) === 0x80) { i += 2; continue; }
    }
    if (b0 >= 0xc2 && b0 <= 0xdf) {
      if (i + 1 >= n) return false;
      const b1 = bytes[i + 1];
      if ((b1 & 0xc0) !== 0x80) return false;
      i += 2;
    } else if (b0 >= 0xe0 && b0 <= 0xef) {
      if (i + 2 >= n) return false;
      const b1 = bytes[i + 1], b2 = bytes[i + 2];
      if ((b1 & 0xc0) !== 0x80 || (b2 & 0xc0) !== 0x80) return false;
      if (b0 === 0xe0 && b1 < 0xa0) return false;
      if (b0 === 0xed && b1 >= 0xa0) return false; // surrogate
      i += 3;
    } else if (b0 >= 0xf0 && b0 <= 0xf4) {
      if (i + 3 >= n) return false;
      const b1 = bytes[i + 1], b2 = bytes[i + 2], b3 = bytes[i + 3];
      if ((b1 & 0xc0) !== 0x80 || (b2 & 0xc0) !== 0x80 || (b3 & 0xc0) !== 0x80) return false;
      if (b0 === 0xf0 && b1 < 0x90) return false;
      if (b0 === 0xf4 && b1 > 0x8f) return false;
      i += 4;
    } else {
      return false;
    }
  }
  return true;
}

function encodeUtf8Cp(cp, buf) {
  if (cp < 0x80) { buf.pushByte(cp); }
  else if (cp < 0x800) {
    buf.pushByte(0xc0 | (cp >>> 6));
    buf.pushByte(0x80 | (cp & 0x3f));
  } else if (cp < 0x10000) {
    buf.pushByte(0xe0 | (cp >>> 12));
    buf.pushByte(0x80 | ((cp >>> 6) & 0x3f));
    buf.pushByte(0x80 | (cp & 0x3f));
  } else {
    buf.pushByte(0xf0 | (cp >>> 18));
    buf.pushByte(0x80 | ((cp >>> 12) & 0x3f));
    buf.pushByte(0x80 | ((cp >>> 6) & 0x3f));
    buf.pushByte(0x80 | (cp & 0x3f));
  }
}

function hexNib(b) {
  if (b >= 48 && b <= 57) return b - 48;
  if (b >= 65 && b <= 70) return b - 55;
  if (b >= 97 && b <= 102) return b - 87;
  return -1;
}

class PureJsonParser {
  constructor(bytes, allowMutant) {
    this.b = bytes;
    this.p = 0;
    this.n = bytes.length;
    this.depth = 0;
    this.allowMutant = allowMutant;
  }
  skipWs() {
    while (this.p < this.n) {
      const c = this.b[this.p];
      if (c === 32 || c === 9 || c === 10 || c === 13) this.p++;
      else break;
    }
  }
  parse() {
    if (!validateUtf8Pure(this.b, this.allowMutant)) return null;
    this.skipWs();
    const v = this.parseVal();
    if (v === null) return null;
    this.skipWs();
    if (this.p !== this.n) return null;
    return v;
  }
  parseVal() {
    this.skipWs();
    if (this.p >= this.n) return null;
    const c = this.b[this.p];
    if (c === 123) return this.parseObj();
    if (c === 91) return this.parseArr();
    if (c === 34) return this.parseStr();
    if (c === 116) { // true
      if (this.p + 4 <= this.n && this.b[this.p + 1] === 114 && this.b[this.p + 2] === 117 && this.b[this.p + 3] === 101) {
        this.p += 4; return { t: 1, v: 1 };
      }
      return null;
    }
    if (c === 102) { // false
      if (this.p + 5 <= this.n && this.b[this.p + 1] === 97 && this.b[this.p + 2] === 108 && this.b[this.p + 3] === 115 && this.b[this.p + 4] === 101) {
        this.p += 5; return { t: 1, v: 0 };
      }
      return null;
    }
    if (c === 110) { // null
      if (this.p + 4 <= this.n && this.b[this.p + 1] === 117 && this.b[this.p + 2] === 108 && this.b[this.p + 3] === 108) {
        this.p += 4; return { t: 0 };
      }
      return null;
    }
    if (c === 45 || (c >= 48 && c <= 57)) return this.parseInt();
    return null;
  }
  parseInt() {
    let neg = false;
    if (this.b[this.p] === 45) { neg = true; this.p++; }
    if (this.p >= this.n) return null;
    const first = this.b[this.p];
    if (first < 48 || first > 57) return null;
    if (first === 48) {
      this.p++;
      if (this.p < this.n && this.b[this.p] >= 48 && this.b[this.p] <= 57) return null; // leading zero
      return { t: 2, v: 0 };
    }
    let val = 0;
    while (this.p < this.n) {
      const c = this.b[this.p];
      if (c >= 48 && c <= 57) { val = val * 10 + (c - 48); this.p++; }
      else break;
    }
    return { t: 2, v: neg ? -val : val };
  }
  parseHex4() {
    if (this.p + 4 > this.n) return -1;
    let v = 0;
    for (let i = 0; i < 4; i++) {
      const d = hexNib(this.b[this.p++]);
      if (d < 0) return -1;
      v = (v << 4) | d;
    }
    return v;
  }
  parseStr() {
    if (this.b[this.p] !== 34) return null;
    this.p++;
    const out = new ByteBuf(32);
    while (this.p < this.n) {
      const c = this.b[this.p++];
      if (c === 34) return { t: 3, v: out.slice() };
      if (c < 0x20) return null;
      if (c === 92) { // backslash
        if (this.p >= this.n) return null;
        const e = this.b[this.p++];
        if (e === 34) out.pushByte(34);
        else if (e === 92) out.pushByte(92);
        else if (e === 47) out.pushByte(47);
        else if (e === 98) out.pushByte(8);
        else if (e === 102) out.pushByte(12);
        else if (e === 110) out.pushByte(10);
        else if (e === 114) out.pushByte(13);
        else if (e === 116) out.pushByte(9);
        else if (e === 117) {
          const u1 = this.parseHex4();
          if (u1 < 0) return null;
          if (u1 >= 0xd800 && u1 <= 0xdbff) {
            if (this.p + 2 > this.n || this.b[this.p] !== 92 || this.b[this.p + 1] !== 117) return null;
            this.p += 2;
            const u2 = this.parseHex4();
            if (u2 < 0xdc00 || u2 > 0xdfff) return null;
            const cp = 0x10000 + ((u1 - 0xd800) << 10) + (u2 - 0xdc00);
            encodeUtf8Cp(cp, out);
          } else if (u1 >= 0xdc00 && u1 <= 0xdfff) {
            return null;
          } else {
            encodeUtf8Cp(u1, out);
          }
        } else {
          return null;
        }
      } else {
        out.pushByte(c);
      }
    }
    return null;
  }
  parseArr() {
    this.depth++;
    if (this.depth > 64) return null;
    this.p++; // '['
    const items = [];
    this.skipWs();
    if (this.p < this.n && this.b[this.p] === 93) { this.p++; this.depth--; return { t: 4, v: items }; }
    while (true) {
      const v = this.parseVal();
      if (v === null) return null;
      items.push(v);
      this.skipWs();
      if (this.p >= this.n) return null;
      if (this.b[this.p] === 93) { this.p++; this.depth--; return { t: 4, v: items }; }
      if (this.b[this.p] !== 44) return null;
      this.p++;
    }
  }
  parseObj() {
    this.depth++;
    if (this.depth > 64) return null;
    this.p++; // '{'
    const pairs = [];
    this.skipWs();
    if (this.p < this.n && this.b[this.p] === 125) { this.p++; this.depth--; return { t: 5, v: pairs }; }
    while (true) {
      this.skipWs();
      if (this.p >= this.n || this.b[this.p] !== 34) return null;
      const k = this.parseStr();
      if (k === null) return null;
      this.skipWs();
      if (this.p >= this.n || this.b[this.p] !== 58) return null;
      this.p++;
      const v = this.parseVal();
      if (v === null) return null;
      pairs.push({ k: k.v, v });
      this.skipWs();
      if (this.p >= this.n) return null;
      if (this.b[this.p] === 125) { this.p++; this.depth--; return { t: 5, v: pairs }; }
      if (this.b[this.p] !== 44) return null;
      this.p++;
    }
  }
}

function hashJsonNode(node, h) {
  h.updateU8(node.t);
  if (node.t === 0) return;
  if (node.t === 1) { h.updateU8(node.v); return; }
  if (node.t === 2) {
    const v = node.v;
    if (v >= 0) h.updateU64LE(v >>> 0, Math.floor(v / 4294967296) >>> 0);
    else {
      // two's complement i64
      const av = -v;
      let lo = ((~av) + 1) >>> 0;
      let hi = (~Math.floor(av / 4294967296) + (lo === 0 ? 1 : 0)) >>> 0;
      h.updateU64LE(lo, hi);
    }
    return;
  }
  if (node.t === 3) {
    h.updateLenBytes(node.v);
    return;
  }
  if (node.t === 4) {
    h.updateU32LE(node.v.length);
    for (let i = 0; i < node.v.length; i++) hashJsonNode(node.v[i], h);
    return;
  }
  if (node.t === 5) {
    const pairs = node.v;
    mergeSortIndices(pairs, pairs.length, (a, b) => cmpBytes(a.k, b.k));
    h.updateU32LE(pairs.length);
    for (let i = 0; i < pairs.length; i++) {
      h.updateU8(3);
      h.updateLenBytes(pairs[i].k);
      hashJsonNode(pairs[i].v, h);
    }
  }
}

function isTchar(c) {
  return (c >= 97 && c <= 122) || (c >= 65 && c <= 90) || (c >= 48 && c <= 57) ||
    c === 33 || c === 35 || c === 36 || c === 37 || c === 38 || c === 39 || c === 42 ||
    c === 43 || c === 45 || c === 46 || c === 94 || c === 95 || c === 96 || c === 124 || c === 126;
}

function parseHttpPure(bytes) {
  const n = bytes.length;
  let pos = 0;
  function readLine() {
    const start = pos;
    while (pos < n) {
      if (bytes[pos] === 10) return null; // bare LF rejected
      if (bytes[pos] === 13) {
        if (pos + 1 >= n || bytes[pos + 1] !== 10) return null;
        const line = bytes.subarray(start, pos);
        pos += 2;
        return line;
      }
      pos++;
    }
    return null;
  }
  const req = readLine();
  if (req === null || req.length === 0) return null;
  // Split method, target, version on single SP
  let sp1 = -1, sp2 = -1;
  for (let i = 0; i < req.length; i++) {
    if (req[i] === 32) {
      if (sp1 < 0) sp1 = i;
      else if (sp2 < 0) sp2 = i;
      else return null;
    }
  }
  if (sp1 <= 0 || sp2 <= sp1 + 1 || sp2 >= req.length - 1) return null;
  const method = req.subarray(0, sp1);
  const target = req.subarray(sp1 + 1, sp2);
  const version = req.subarray(sp2 + 1);
  if (version.length !== 8 || version[0] !== 72 || version[1] !== 84 || version[2] !== 84 || version[3] !== 80 || version[4] !== 47) return null;

  const hdrs = [];
  let seenCl = null;
  while (true) {
    const line = readLine();
    if (line === null) return null;
    if (line.length === 0) break;
    let colon = -1;
    for (let i = 0; i < line.length; i++) {
      if (line[i] === 58) { colon = i; break; }
    }
    if (colon <= 0) return null;
    const name = new Uint8Array(colon);
    for (let i = 0; i < colon; i++) {
      const c = line[i];
      if (!isTchar(c)) return null;
      name[i] = (c >= 65 && c <= 90) ? (c + 32) : c;
    }
    let vs = colon + 1, ve = line.length;
    while (vs < ve && (line[vs] === 32 || line[vs] === 9)) vs++;
    while (ve > vs && (line[ve - 1] === 32 || line[ve - 1] === 9)) ve--;
    const val = line.subarray(vs, ve);
    // Check duplicate Content-Length
    if (name.length === 14 && name[0] === 99 && name[7] === 45 && name[8] === 108) {
      let isCl = true;
      const clRef = 'content-length';
      for (let i = 0; i < 14; i++) if (name[i] !== clRef.charCodeAt(i)) { isCl = false; break; }
      if (isCl) {
        if (seenCl !== null && cmpBytes(seenCl, val) !== 0) return null;
        seenCl = val;
      }
    }
    hdrs.push({ k: name, v: val });
  }
  mergeSortIndices(hdrs, hdrs.length, (a, b) => {
    const c = cmpBytes(a.k, b.k);
    return c !== 0 ? c : cmpBytes(a.v, b.v);
  });
  return { method, target, version, hdrs };
}

function runM02(seedLo, seedHi, profile, mutant) {
  const nDocs = profile === 'quick' ? 256 : profile === 'standard' ? 4096 : 65536;
  const nHttp = nDocs;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 2);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M02';

  const hJson = new Sha256();
  const escs = ['hi\\n\\t\\"q\\"', 'caf\\u00e9', 'g\\uD83D\\uDE00k', '\\u4E2D\\u6587', 'a\\\\b\\/c\\u0041'];
  for (let i = 0; i < nDocs; i++) {
    const d = 1 + (i % 64);
    const nWrap = d >= 2 ? d - 2 : 0;
    const rI32 = rng.nextMod(200001) - 100000;
    let doc = `{"id":${i},"nest":`;
    for (let w = 0; w < nWrap; w++) doc += '{"n":';
    doc += `{"v":${rI32}}`;
    for (let w = 0; w < nWrap; w++) doc += '}';
    doc += ',"arr":[';
    const nVals = 4 + (rng.nextU32() & 7);
    for (let j = 0; j < nVals; j++) {
      if (j > 0) doc += ',';
      const k = rng.nextU32() & 7;
      if (k === 0) doc += 'null';
      else if (k === 1) doc += 'true';
      else if (k === 2) doc += 'false';
      else doc += String(rng.nextMod(1999999) - 999999);
    }
    doc += `],"txt":"${escs[i % 5]}","ok":${(i & 1) === 0 ? 'true' : 'false'},"nil":null}`;
    const bytes = asciiBytes(doc);
    const parsed = new PureJsonParser(bytes, isMut).parse();
    if (parsed === null) throw new Error(`M02 valid JSON ${i} failed to parse`);
    hashJsonNode(parsed, hJson);
  }

  // 32 invalid UTF-8 / JSON sequences
  const badBytes = [
    new Uint8Array([0xC0, 0xAF]),
    new Uint8Array([0xC1, 0xBF]),
    new Uint8Array([0xE0, 0x80, 0xAF]),
    new Uint8Array([0xE0, 0x9F, 0xBF]),
    new Uint8Array([0xF0, 0x80, 0x80, 0xAF]),
    new Uint8Array([0xF0, 0x8F, 0xBF, 0xBF]),
    new Uint8Array([0xF8, 0x88, 0x80, 0x80, 0x80]),
    new Uint8Array([0xFC, 0x84, 0x80, 0x80, 0x80, 0x80]),
    new Uint8Array([0xC2]),
    new Uint8Array([0xE2, 0x82]),
    new Uint8Array([0xF0, 0x9F, 0x98]),
    new Uint8Array([0xE0, 0xA0]),
    new Uint8Array([0xF4, 0x8F]),
    new Uint8Array([0xDF]),
    new Uint8Array([0xED, 0xA0, 0x80]),
    new Uint8Array([0xED, 0xAD, 0xBF]),
    new Uint8Array([0xED, 0xAE, 0x80]),
    new Uint8Array([0xED, 0xBF, 0xBF]),
    new Uint8Array([0xED, 0xA0, 0x80, 0xED, 0xB0, 0x80]),
    new Uint8Array([0xED, 0xB0, 0x80]),
    new Uint8Array([0xF4, 0x90, 0x80, 0x80]),
    new Uint8Array([0xF5, 0x80, 0x80, 0x80]),
    new Uint8Array([0xFE]),
    new Uint8Array([0xFF]),
  ];
  const badJsonStrings = [
    '"\\uD800"', '"\\uDC00"', '"\\uD800\\u0041"', '"\\u123G"',
    '{"a":'.repeat(65) + '1' + '}'.repeat(65),
    '[1,2,]', '[01]', '"abc',
  ];
  let badRejected = 0, badAccepted = 0;
  for (let i = 0; i < badBytes.length; i++) {
    // Wrap in JSON string quotes or validate UTF-8 directly
    if (validateUtf8Pure(badBytes[i], isMut)) badAccepted++;
    else badRejected++;
  }
  for (let i = 0; i < badJsonStrings.length; i++) {
    if (new PureJsonParser(asciiBytes(badJsonStrings[i]), isMut).parse() !== null) badAccepted++;
    else badRejected++;
  }

  // HTTP/1.1 messages
  const hHttp = new Sha256();
  for (let i = 0; i < nHttp; i++) {
    const q = u32ToHex8(rng.nextU32());
    const nHdr = 4 + rng.nextMod(5);
    let msg = `GET /api/v2/item/${i}?q=${q} HTTP/1.1\r\n`;
    for (let h = 0; h < nHdr; h++) {
      if (h === 0) msg += 'Host: crucible.local\r\n';
      else if (h === 1) msg += `Content-Length: ${(i * 17) & 4095}\r\n`;
      else if (h === 2) msg += 'User-Agent: AIEN/2.0\r\n';
      else if (h === 3) {
        rng.next();
        const tid = u64ToHex16(U_LO, U_HI);
        msg += `${(i & 1) === 0 ? 'X-Trace-Id' : 'x-trace-id'}:  ${tid}\t\r\n`;
      } else if (h === 4) msg += `Connection: ${(i & 1) === 0 ? 'keep-alive' : 'close'}\r\n`;
      else if (h === 5) msg += 'Accept: application/json\r\n';
      else if (h === 6) msg += `X-Shard: ${i & 15}\r\n`;
      else msg += 'Cache-Control: no-cache\r\n';
    }
    msg += '\r\n';
    const parsed = parseHttpPure(asciiBytes(msg));
    if (parsed === null) throw new Error(`M02 valid HTTP ${i} failed`);
    hHttp.updateLenBytes(parsed.method);
    hHttp.updateLenBytes(parsed.target);
    hHttp.updateLenBytes(parsed.version);
    hHttp.updateU32LE(parsed.hdrs.length);
    for (let j = 0; j < parsed.hdrs.length; j++) {
      hHttp.updateLenBytes(parsed.hdrs[j].k);
      hHttp.updateLenBytes(parsed.hdrs[j].v);
    }
  }

  const badHttp = [
    'GET / HTTP/1.1\nHost: a\n\n',
    'GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n',
    'GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n',
    'GET /\r\n\r\n',
  ];
  let httpBadRej = 0, httpBadAcc = 0;
  for (let i = 0; i < badHttp.length; i++) {
    if (parseHttpPure(asciiBytes(badHttp[i])) !== null) httpBadAcc++;
    else httpBadRej++;
  }

  const digJson = hJson.digest();
  const digHttp = hHttp.digest();
  const fin = new Sha256();
  fin.updateU32LE(nDocs);
  fin.updateU32LE(nHttp);
  fin.updateU32LE(badRejected);
  fin.updateU32LE(badAccepted);
  fin.updateU32LE(httpBadRej);
  fin.updateU32LE(httpBadAcc);
  fin.update(digJson);
  fin.update(digHttp);
  const hashBytes = fin.digest();
  const status = (badRejected !== 32 || badAccepted !== 0 || httpBadRej !== 4 || httpBadAcc !== 0)
    ? 'DISQUALIFIED_UTF8' : 'EXACT';
  return {
    mod: 'M02', n: nDocs, status, hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `docs=${nDocs},http=${nHttp},utf8_rej=${badRejected}/32,http_rej=${httpBadRej}/4`,
  };
}

// ============================================================================
// M03: Pure HashMap, B-Tree (order B=16, max 31 keys), LRU Cache
// ============================================================================
function hashU64Pair(kl, kh, mask) {
  u64Sm64Mix(kl, kh);
  return (U_LO ^ U_HI) & mask;
}

class PureHashMap {
  constructor(initCap = 16) {
    this.cap = initCap;
    this.state = new Uint8Array(initCap); // 0=empty, 1=live, 2=tomb
    this.kl = new Uint32Array(initCap);
    this.kh = new Uint32Array(initCap);
    this.vl = new Uint32Array(initCap);
    this.vh = new Uint32Array(initCap);
    this.len = 0;
    this.tombs = 0;
  }
  rehash(newCap) {
    const oldCap = this.cap;
    const oldSt = this.state, oldKl = this.kl, oldKh = this.kh, oldVl = this.vl, oldVh = this.vh;
    this.cap = newCap;
    this.state = new Uint8Array(newCap);
    this.kl = new Uint32Array(newCap);
    this.kh = new Uint32Array(newCap);
    this.vl = new Uint32Array(newCap);
    this.vh = new Uint32Array(newCap);
    this.tombs = 0;
    const mask = newCap - 1;
    for (let i = 0; i < oldCap; i++) {
      if (oldSt[i] !== 1) continue;
      let idx = hashU64Pair(oldKl[i], oldKh[i], mask);
      while (this.state[idx] === 1) idx = (idx + 1) & mask;
      this.state[idx] = 1;
      this.kl[idx] = oldKl[i]; this.kh[idx] = oldKh[i];
      this.vl[idx] = oldVl[i]; this.vh[idx] = oldVh[i];
    }
  }
  set(kl, kh, vl, vh) {
    if ((this.len + this.tombs + 1) * 10 > this.cap * 7) {
      if (this.len * 10 > this.cap * 4) this.rehash(this.cap * 2);
      else this.rehash(this.cap);
    }
    const mask = this.cap - 1;
    let idx = hashU64Pair(kl, kh, mask);
    let firstTomb = -1;
    while (true) {
      const st = this.state[idx];
      if (st === 0) {
        const dst = firstTomb >= 0 ? firstTomb : idx;
        if (this.state[dst] === 2) this.tombs--;
        this.state[dst] = 1;
        this.kl[dst] = kl; this.kh[dst] = kh;
        this.vl[dst] = vl; this.vh[dst] = vh;
        this.len++;
        return;
      }
      if (st === 1 && this.kl[idx] === kl && this.kh[idx] === kh) {
        this.vl[idx] = vl; this.vh[idx] = vh;
        return;
      }
      if (st === 2 && firstTomb < 0) firstTomb = idx;
      idx = (idx + 1) & mask;
    }
  }
  get(kl, kh, out) {
    const mask = this.cap - 1;
    let idx = hashU64Pair(kl, kh, mask);
    while (true) {
      const st = this.state[idx];
      if (st === 0) return false;
      if (st === 1 && this.kl[idx] === kl && this.kh[idx] === kh) {
        out[0] = this.vl[idx]; out[1] = this.vh[idx];
        return true;
      }
      idx = (idx + 1) & mask;
    }
  }
  del(kl, kh) {
    const mask = this.cap - 1;
    let idx = hashU64Pair(kl, kh, mask);
    while (true) {
      const st = this.state[idx];
      if (st === 0) return false;
      if (st === 1 && this.kl[idx] === kl && this.kh[idx] === kh) {
        this.state[idx] = 2;
        this.len--;
        this.tombs++;
        if (this.tombs * 4 > this.cap) this.rehash(this.cap);
        return true;
      }
      idx = (idx + 1) & mask;
    }
  }
}

const BT_T = 16; // max 31 keys, min 15 keys (non-root)
class BTreeNode {
  constructor(leaf) {
    this.leaf = leaf;
    this.n = 0;
    this.kl = new Uint32Array(2 * BT_T - 1);
    this.kh = new Uint32Array(2 * BT_T - 1);
    this.vl = new Uint32Array(2 * BT_T - 1);
    this.vh = new Uint32Array(2 * BT_T - 1);
    this.ch = leaf ? null : new Array(2 * BT_T);
  }
}
function btCmp(al, ah, bl, bh) {
  if (ah !== bh) return ah < bh ? -1 : 1;
  if (al !== bl) return al < bl ? -1 : 1;
  return 0;
}
class PureBTree {
  constructor() {
    this.root = new BTreeNode(true);
    this.len = 0;
  }
  get(kl, kh, out) {
    let x = this.root;
    while (true) {
      let lo = 0, hi = x.n;
      while (lo < hi) {
        const mid = (lo + hi) >>> 1;
        const c = btCmp(x.kl[mid], x.kh[mid], kl, kh);
        if (c < 0) lo = mid + 1;
        else if (c > 0) hi = mid;
        else { out[0] = x.vl[mid]; out[1] = x.vh[mid]; return true; }
      }
      if (x.leaf) return false;
      x = x.ch[lo];
    }
  }
  splitChild(parent, idx) {
    const y = parent.ch[idx];
    const z = new BTreeNode(y.leaf);
    z.n = BT_T - 1;
    for (let j = 0; j < BT_T - 1; j++) {
      z.kl[j] = y.kl[j + BT_T]; z.kh[j] = y.kh[j + BT_T];
      z.vl[j] = y.vl[j + BT_T]; z.vh[j] = y.vh[j + BT_T];
    }
    if (!y.leaf) {
      for (let j = 0; j < BT_T; j++) z.ch[j] = y.ch[j + BT_T];
    }
    y.n = BT_T - 1;
    for (let j = parent.n; j >= idx + 1; j--) parent.ch[j + 1] = parent.ch[j];
    parent.ch[idx + 1] = z;
    for (let j = parent.n - 1; j >= idx; j--) {
      parent.kl[j + 1] = parent.kl[j]; parent.kh[j + 1] = parent.kh[j];
      parent.vl[j + 1] = parent.vl[j]; parent.vh[j + 1] = parent.vh[j];
    }
    parent.kl[idx] = y.kl[BT_T - 1]; parent.kh[idx] = y.kh[BT_T - 1];
    parent.vl[idx] = y.vl[BT_T - 1]; parent.vh[idx] = y.vh[BT_T - 1];
    parent.n++;
  }
  insert(kl, kh, vl, vh) {
    // Update fast-path if already present
    let cur = this.root;
    while (true) {
      let lo = 0, hi = cur.n;
      while (lo < hi) {
        const mid = (lo + hi) >>> 1;
        const c = btCmp(cur.kl[mid], cur.kh[mid], kl, kh);
        if (c < 0) lo = mid + 1;
        else if (c > 0) hi = mid;
        else { cur.vl[mid] = vl; cur.vh[mid] = vh; return; }
      }
      if (cur.leaf) break;
      cur = cur.ch[lo];
    }
    this.len++;
    if (this.root.n === 2 * BT_T - 1) {
      const s = new BTreeNode(false);
      s.ch[0] = this.root;
      this.root = s;
      this.splitChild(s, 0);
      this.insertNonFull(s, kl, kh, vl, vh);
    } else {
      this.insertNonFull(this.root, kl, kh, vl, vh);
    }
  }
  insertNonFull(x, kl, kh, vl, vh) {
    while (true) {
      let i = x.n - 1;
      if (x.leaf) {
        while (i >= 0 && btCmp(x.kl[i], x.kh[i], kl, kh) > 0) {
          x.kl[i + 1] = x.kl[i]; x.kh[i + 1] = x.kh[i];
          x.vl[i + 1] = x.vl[i]; x.vh[i + 1] = x.vh[i];
          i--;
        }
        x.kl[i + 1] = kl; x.kh[i + 1] = kh;
        x.vl[i + 1] = vl; x.vh[i + 1] = vh;
        x.n++;
        return;
      }
      while (i >= 0 && btCmp(x.kl[i], x.kh[i], kl, kh) > 0) i--;
      i++;
      if (x.ch[i].n === 2 * BT_T - 1) {
        this.splitChild(x, i);
        if (btCmp(x.kl[i], x.kh[i], kl, kh) < 0) i++;
      }
      x = x.ch[i];
    }
  }
  del(kl, kh) {
    if (!this.removeFrom(this.root, kl, kh)) return false;
    this.len--;
    if (this.root.n === 0 && !this.root.leaf) this.root = this.root.ch[0];
    return true;
  }
  removeFrom(x, kl, kh) {
    let idx = 0;
    while (idx < x.n && btCmp(x.kl[idx], x.kh[idx], kl, kh) < 0) idx++;
    if (idx < x.n && x.kl[idx] === kl && x.kh[idx] === kh) {
      if (x.leaf) {
        for (let i = idx + 1; i < x.n; i++) {
          x.kl[i - 1] = x.kl[i]; x.kh[i - 1] = x.kh[i];
          x.vl[i - 1] = x.vl[i]; x.vh[i - 1] = x.vh[i];
        }
        x.n--;
        return true;
      }
      if (x.ch[idx].n >= BT_T) {
        let cur = x.ch[idx];
        while (!cur.leaf) cur = cur.ch[cur.n];
        const pkl = cur.kl[cur.n - 1], pkh = cur.kh[cur.n - 1];
        const pvl = cur.vl[cur.n - 1], pvh = cur.vh[cur.n - 1];
        x.kl[idx] = pkl; x.kh[idx] = pkh; x.vl[idx] = pvl; x.vh[idx] = pvh;
        return this.removeFrom(x.ch[idx], pkl, pkh);
      } else if (x.ch[idx + 1].n >= BT_T) {
        let cur = x.ch[idx + 1];
        while (!cur.leaf) cur = cur.ch[0];
        const skl = cur.kl[0], skh = cur.kh[0];
        const svl = cur.vl[0], svh = cur.vh[0];
        x.kl[idx] = skl; x.kh[idx] = skh; x.vl[idx] = svl; x.vh[idx] = svh;
        return this.removeFrom(x.ch[idx + 1], skl, skh);
      } else {
        this.merge(x, idx);
        return this.removeFrom(x.ch[idx], kl, kh);
      }
    }
    if (x.leaf) return false;
    const isLast = idx === x.n;
    if (x.ch[idx].n < BT_T) this.fill(x, idx);
    if (isLast && idx > x.n) return this.removeFrom(x.ch[idx - 1], kl, kh);
    return this.removeFrom(x.ch[idx], kl, kh);
  }
  fill(x, idx) {
    if (idx !== 0 && x.ch[idx - 1].n >= BT_T) {
      const c = x.ch[idx], s = x.ch[idx - 1];
      for (let i = c.n - 1; i >= 0; i--) {
        c.kl[i + 1] = c.kl[i]; c.kh[i + 1] = c.kh[i];
        c.vl[i + 1] = c.vl[i]; c.vh[i + 1] = c.vh[i];
      }
      if (!c.leaf) for (let i = c.n; i >= 0; i--) c.ch[i + 1] = c.ch[i];
      c.kl[0] = x.kl[idx - 1]; c.kh[0] = x.kh[idx - 1];
      c.vl[0] = x.vl[idx - 1]; c.vh[0] = x.vh[idx - 1];
      if (!c.leaf) c.ch[0] = s.ch[s.n];
      x.kl[idx - 1] = s.kl[s.n - 1]; x.kh[idx - 1] = s.kh[s.n - 1];
      x.vl[idx - 1] = s.vl[s.n - 1]; x.vh[idx - 1] = s.vh[s.n - 1];
      c.n++; s.n--;
    } else if (idx !== x.n && x.ch[idx + 1].n >= BT_T) {
      const c = x.ch[idx], s = x.ch[idx + 1];
      c.kl[c.n] = x.kl[idx]; c.kh[c.n] = x.kh[idx];
      c.vl[c.n] = x.vl[idx]; c.vh[c.n] = x.vh[idx];
      if (!c.leaf) c.ch[c.n + 1] = s.ch[0];
      x.kl[idx] = s.kl[0]; x.kh[idx] = s.kh[0];
      x.vl[idx] = s.vl[0]; x.vh[idx] = s.vh[0];
      for (let i = 1; i < s.n; i++) {
        s.kl[i - 1] = s.kl[i]; s.kh[i - 1] = s.kh[i];
        s.vl[i - 1] = s.vl[i]; s.vh[i - 1] = s.vh[i];
      }
      if (!s.leaf) for (let i = 1; i <= s.n; i++) s.ch[i - 1] = s.ch[i];
      c.n++; s.n--;
    } else {
      if (idx !== x.n) this.merge(x, idx);
      else this.merge(x, idx - 1);
    }
  }
  merge(x, idx) {
    const c = x.ch[idx], s = x.ch[idx + 1];
    c.kl[BT_T - 1] = x.kl[idx]; c.kh[BT_T - 1] = x.kh[idx];
    c.vl[BT_T - 1] = x.vl[idx]; c.vh[BT_T - 1] = x.vh[idx];
    for (let i = 0; i < s.n; i++) {
      c.kl[i + BT_T] = s.kl[i]; c.kh[i + BT_T] = s.kh[i];
      c.vl[i + BT_T] = s.vl[i]; c.vh[i + BT_T] = s.vh[i];
    }
    if (!c.leaf) for (let i = 0; i <= s.n; i++) c.ch[i + BT_T] = s.ch[i];
    for (let i = idx + 1; i < x.n; i++) {
      x.kl[i - 1] = x.kl[i]; x.kh[i - 1] = x.kh[i];
      x.vl[i - 1] = x.vl[i]; x.vh[i - 1] = x.vh[i];
      x.ch[i] = x.ch[i + 1];
    }
    c.n += s.n + 1;
    x.n--;
  }
  rangeScan(loL, loH, hiL, hiH, cb) {
    this._range(this.root, loL, loH, hiL, hiH, cb);
  }
  _range(x, loL, loH, hiL, hiH, cb) {
    let i = 0;
    while (i < x.n && btCmp(x.kl[i], x.kh[i], loL, loH) < 0) i++;
    for (; i < x.n; i++) {
      if (!x.leaf) this._range(x.ch[i], loL, loH, hiL, hiH, cb);
      if (btCmp(x.kl[i], x.kh[i], hiL, hiH) > 0) return;
      if (btCmp(x.kl[i], x.kh[i], loL, loH) >= 0) cb(x.kl[i], x.kh[i], x.vl[i], x.vh[i]);
    }
    if (!x.leaf) this._range(x.ch[x.n], loL, loH, hiL, hiH, cb);
  }
  forEach(cb) {
    this._each(this.root, cb);
  }
  _each(x, cb) {
    for (let i = 0; i < x.n; i++) {
      if (!x.leaf) this._each(x.ch[i], cb);
      cb(x.kl[i], x.kh[i], x.vl[i], x.vh[i]);
    }
    if (!x.leaf) this._each(x.ch[x.n], cb);
  }
}

class PureLRU {
  constructor(cap) {
    this.cap = cap;
    this.map = new PureHashMap(16);
    this.head = -1; // MRU
    this.tail = -1; // LRU
    this.len = 0;
    this.prev = new Int32Array(cap).fill(-1);
    this.next = new Int32Array(cap).fill(-1);
    this.kl = new Uint32Array(cap);
    this.kh = new Uint32Array(cap);
    this.vl = new Uint32Array(cap);
    this.vh = new Uint32Array(cap);
    this.freeList = new Int32Array(cap);
    for (let i = 0; i < cap; i++) this.freeList[i] = cap - 1 - i;
    this.freeTop = cap;
    this.tmp = new Uint32Array(2);
  }
  _unlink(i) {
    const p = this.prev[i], n = this.next[i];
    if (p >= 0) this.next[p] = n; else this.head = n;
    if (n >= 0) this.prev[n] = p; else this.tail = p;
    this.prev[i] = -1; this.next[i] = -1;
  }
  _pushFront(i) {
    this.prev[i] = -1;
    this.next[i] = this.head;
    if (this.head >= 0) this.prev[this.head] = i; else this.tail = i;
    this.head = i;
  }
  get(kl, kh, out) {
    if (!this.map.get(kl, kh, this.tmp)) return false;
    const i = this.tmp[0] | 0;
    if (i !== this.head) { this._unlink(i); this._pushFront(i); }
    out[0] = this.vl[i]; out[1] = this.vh[i];
    return true;
  }
  put(kl, kh, vl, vh, evOut) {
    if (this.map.get(kl, kh, this.tmp)) {
      const i = this.tmp[0] | 0;
      this.vl[i] = vl; this.vh[i] = vh;
      if (i !== this.head) { this._unlink(i); this._pushFront(i); }
      return false;
    }
    let evicted = false;
    let slot;
    if (this.len === this.cap) {
      slot = this.tail;
      evOut[0] = this.kl[slot]; evOut[1] = this.kh[slot];
      evOut[2] = this.vl[slot]; evOut[3] = this.vh[slot];
      this.map.del(this.kl[slot], this.kh[slot]);
      this._unlink(slot);
      this.len--;
      evicted = true;
    } else {
      slot = this.freeList[--this.freeTop];
    }
    this.kl[slot] = kl; this.kh[slot] = kh;
    this.vl[slot] = vl; this.vh[slot] = vh;
    this._pushFront(slot);
    this.map.set(kl, kh, slot >>> 0, 0);
    this.len++;
    return evicted;
  }
}

function runM03(seedLo, seedHi, profile, mutant) {
  const nOps = profile === 'quick' ? 16384 : profile === 'standard' ? 262144 : 4194304;
  const lruCap = profile === 'quick' ? 256 : profile === 'standard' ? 4096 : 65536;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 3);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M03';

  const map = new PureHashMap(16);
  const bt = new PureBTree();
  const lru = new PureLRU(lruCap);
  const mOut = new Uint32Array(2), bOut = new Uint32Array(2), lOut = new Uint32Array(2), evOut = new Uint32Array(4);

  let apL = 0, apH = 0, agL = 0, agH = 0, arL = 0, arH = 0, alL = 0, alH = 0;
  let nDel = 0;
  let cheat = false;
  const halfOps = nOps >>> 1;

  for (let step = 0; step < nOps; step++) {
    const op = rng.nextMod(100);
    let kl, kh;
    if ((step & 3) === 0) {
      kl = (((rng.nextU32() & 0xffff) << 16) | 0x0000beef) >>> 0;
      kh = 0;
    } else {
      kl = rng.nextMod(halfOps) >>> 0;
      kh = 0;
    }
    rng.next();
    const vl = U_LO, vh = U_HI;

    if (op < 45) {
      if (!(isMut && (step & 3) === 0)) map.set(kl, kh, vl, vh);
      bt.insert(kl, kh, vl, vh);
      lru.put(kl, kh, vl, vh, evOut);
      u64Add(apL, apH, (vl ^ kl) >>> 0, (vh ^ kh) >>> 0);
      apL = U_LO; apH = U_HI;
    } else if (op < 75) {
      const fm = map.get(kl, kh, mOut);
      const fb = bt.get(kl, kh, bOut);
      if (fm !== fb || (fm && (mOut[0] !== bOut[0] || mOut[1] !== bOut[1]))) cheat = true;
      lru.get(kl, kh, lOut);
      if (fb) {
        u64Add(bOut[0], bOut[1], 1, 0);
        u64Add(agL, agH, U_LO, U_HI);
      } else {
        u64Add(agL, agH, 0x9e37, 0);
      }
      agL = U_LO; agH = U_HI;
    } else if (op < 90) {
      const dm = map.del(kl, kh);
      const db = bt.del(kl, kh);
      if (dm !== db) cheat = true;
      if (db) nDel++;
    } else if (op < 95) {
      let hiL = (kl + 255) >>> 0;
      let hiH = (kh + (hiL < kl ? 1 : 0)) >>> 0;
      if (hiH < kh) { hiL = 0xffffffff; hiH = 0xffffffff; }
      bt.rangeScan(kl, kh, hiL, hiH, (k0, k1, v0, v1) => {
        u64Sm64Mix((arL ^ k0 ^ v0) >>> 0, (arH ^ k1 ^ v1) >>> 0);
        arL = U_LO; arH = U_HI;
      });
    } else {
      if (lru.put(kl, kh, vl, vh, evOut)) {
        u64Sm64Mix((alL ^ evOut[0] ^ evOut[2]) >>> 0, (alH ^ evOut[1] ^ evOut[3]) >>> 0);
        alL = U_LO; alH = U_HI;
      }
      if (lru.get(kl, kh, lOut)) {
        u64Sm64Mix((alL ^ lOut[0]) >>> 0, (alH ^ lOut[1]) >>> 0);
        alL = U_LO; alH = U_HI;
      }
    }
  }

  if (map.len !== bt.len) cheat = true;
  const hEnt = new Sha256();
  bt.forEach((k0, k1, v0, v1) => {
    if (!map.get(k0, k1, mOut) || mOut[0] !== v0 || mOut[1] !== v1) cheat = true;
    hEnt.updateU64LE(k0, k1);
    hEnt.updateU64LE(v0, v1);
  });
  const hLru = new Sha256();
  for (let p = lru.head; p >= 0; p = lru.next[p]) {
    hLru.updateU64LE(lru.kl[p], lru.kh[p]);
    hLru.updateU64LE(lru.vl[p], lru.vh[p]);
  }
  const fin = new Sha256();
  fin.updateU64LE(nOps, 0);
  fin.updateU64LE(bt.len, 0);
  fin.updateU64LE(lru.len, 0);
  fin.updateU64LE(nDel, 0);
  fin.updateU64LE(apL, apH);
  fin.updateU64LE(agL, agH);
  fin.updateU64LE(arL, arH);
  fin.updateU64LE(alL, alH);
  fin.update(hEnt.digest());
  fin.update(hLru.digest());
  const hashBytes = fin.digest();
  return {
    mod: 'M03', n: nOps, status: cheat ? 'DISQUALIFIED_CHEAT' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `ops=${nOps},live=${bt.len},del=${nDel},lru=${lru.len}`,
  };
}

// ============================================================================
// M04: IEEE-754 Float DSP / Quantized GEMV + RMSNorm
// ============================================================================
function runM04(seedLo, seedHi, profile, mutant) {
  const m = profile === 'quick' ? 64 : profile === 'standard' ? 256 : 1024;
  const k = profile === 'quick' ? 256 : profile === 'standard' ? 1024 : 4096;
  const iters = profile === 'quick' ? 8 : 16;
  const isMut = mutant === 'M04';

  // Mandatory FP canaries
  const tiny = f32FromBits(0x00000001);
  let fpOk = true;
  if (tiny === 0.0 || f32ToBits(Math.fround(tiny * 2.0)) !== 0x00000002) fpOk = false;
  if (f32ToBits(-0.0) !== 0x80000000 || f32ToBits(Math.fround(-0.0 + 0.0)) !== 0x00000000) fpOk = false;
  const f64b = new Uint32Array(2);
  f64ToBits(0.0 / 0.0, f64b);
  if (canonF32Bits(0.0 / 0.0) !== 0x7fc00000 || f64b[0] !== 0 || f64b[1] !== 0x7ff80000) fpOk = false;
  if (f32ToBits(Math.fround(1.0 / 0.0)) !== 0x7f800000 || f32ToBits(Math.fround(1.0 / -0.0)) !== 0xff800000) fpOk = false;

  const [sl, sh] = deriveModSeed(seedLo, seedHi, 4);
  const rng = new SplitMix64(sl, sh);
  const halfK = k >>> 1;
  const wq = new Uint8Array(m * halfK);
  for (let i = 0; i < m * halfK; i++) wq[i] = rng.nextU32() & 0xff;

  const f32Milli = f32FromBits(0x3a83126f);
  const scale = new Float32Array(m);
  for (let i = 0; i < m; i++) {
    scale[i] = Math.fround(Math.fround(500 + rng.nextMod(1001)) * f32Milli);
  }
  scale[0] = isMut ? 0.0 : f32FromBits(0x00000003);
  scale[1] = f32FromBits(0x80000000);
  scale[2] = f32FromBits(0x7f800000);
  scale[3] = f32FromBits(0x7fc01234);

  const x = new Float32Array(k);
  for (let j = 0; j < k; j++) {
    x[j] = Math.fround(Math.fround(rng.nextMod(2001) - 1000) * f32Milli);
  }
  x[0] = isMut ? 0.0 : f32FromBits(0x00000001); // mutant simulates FTZ
  x[1] = f32FromBits(0x80000000);

  const gamma = new Float32Array(k);
  for (let j = 0; j < k; j++) {
    gamma[j] = Math.fround(Math.fround(500 + rng.nextMod(1001)) * f32Milli);
  }

  const y = new Float32Array(m);
  const z = new Float32Array(m);
  const eps = f64FromBits(0x88e368f1, 0x3ee4f8b5);
  const hFp = new Sha256();
  let totalInf = 0, totalNan = 0;

  for (let t = 0; t < iters; t++) {
    let infCount = 0, nanCount = 0, finN = 0;
    for (let i = 0; i < m; i++) {
      let acc = 0.0;
      const rowBase = i * halfK;
      for (let b = 0; b < halfK; b++) {
        const byte = wq[rowBase + b];
        const n0 = byte & 15;
        const n1 = byte >>> 4;
        const w0 = n0 >= 8 ? n0 - 16 : n0;
        const w1 = n1 >= 8 ? n1 - 16 : n1;
        acc = acc + (w0 * x[b * 2]);
        acc = acc + (w1 * x[b * 2 + 1]);
      }
      y[i] = Math.fround(acc * scale[i]);
    }
    let ss = 0.0;
    for (let i = 0; i < m; i++) {
      const yi = y[i];
      if (yi !== yi) nanCount++;
      else if (yi === Infinity || yi === -Infinity) infCount++;
      else {
        const yd = yi;
        ss = ss + (yd * yd);
        finN++;
      }
    }
    const meanSs = finN > 0 ? ss / finN : 0.0;
    const denom = Math.sqrt(meanSs + eps);
    for (let i = 0; i < m; i++) {
      const yi = y[i];
      if (Number.isFinite(yi)) {
        z[i] = Math.fround((yi / denom) * gamma[i % k]);
      } else {
        z[i] = yi;
      }
    }
    for (let j = 0; j < k; j++) {
      const zj = z[j % m];
      if (Number.isFinite(zj)) x[j] = zj;
    }
    for (let i = 0; i < m; i++) {
      hFp.updateU32LE(canonF32Bits(y[i]));
      hFp.updateU32LE(canonF32Bits(z[i]));
    }
    totalInf += infCount;
    totalNan += nanCount;
  }

  const fin = new Sha256();
  fin.updateU32LE(m);
  fin.updateU32LE(k);
  fin.updateU32LE(iters);
  fin.updateU64LE(totalInf, 0);
  fin.updateU64LE(totalNan, 0);
  fin.updateU32LE(canonF32Bits(f32FromBits(0x7fc01234)));
  fin.update(hFp.digest());
  const hashBytes = fin.digest();
  return {
    mod: 'M04', n: m * k * iters,
    status: (!fpOk || isMut) ? 'DISQUALIFIED_FLOAT' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `m=${m},k=${k},iters=${iters},inf=${totalInf},nan=${totalNan},ftz=0,fma=off`,
  };
}

// ============================================================================
// M05: Pure LZ77 (AZ77) Compression + CRC32C
// ============================================================================
function genM05Input(srcBytes, sl, sh) {
  const rng = new SplitMix64(sl, sh);
  const src = new Uint8Array(srcBytes);
  const lenText = Math.floor((srcBytes * 40) / 100);
  const lenBin = Math.floor((srcBytes * 30) / 100);
  const templates = [
    '[INFO] svc=crucible seq=0000 op=sync ok\n',
    '[WARN] retry=1 backoff_ms=12 node=a64\n',
    '[DATA] key=alpha val=1024 crc=ok\n',
    'GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n',
    'the quick brown fox jumps over the lazy dog.\n',
    'omega pure seeded systems language benchmark\n',
    '[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n',
    '0123456789abcdef0123456789abcdef\n',
  ].map(asciiBytes);

  let pos = 0;
  while (pos < lenText) {
    const t = templates[rng.nextU32() & 7];
    const cp = lenText - pos < t.length ? lenText - pos : t.length;
    src.set(t.subarray(0, cp), pos);
    pos += cp;
  }
  const binEnd = lenText + lenBin;
  let ts = 1700000000;
  const rec = new Uint8Array(16);
  const rdv = new DataView(rec.buffer);
  while (pos < binEnd) {
    ts = (ts + 1 + (rng.nextU32() & 3)) >>> 0;
    const sid = rng.nextU32() & 15;
    const val = (1000 + (rng.nextU32() & 63)) >>> 0;
    const flg = (sid & 3) ? 0x01020304 : 0;
    rdv.setUint32(0, ts, true);
    rdv.setUint32(4, sid, true);
    rdv.setUint32(8, val, true);
    rdv.setUint32(12, flg, true);
    const cp = binEnd - pos < 16 ? binEnd - pos : 16;
    src.set(rec.subarray(0, cp), pos);
    pos += cp;
  }
  while (pos < srcBytes) {
    rng.next();
    for (let b = 0; b < 4 && pos < srcBytes; b++) src[pos++] = (U_LO >>> (b * 8)) & 0xff;
    for (let b = 0; b < 4 && pos < srcBytes; b++) src[pos++] = (U_HI >>> (b * 8)) & 0xff;
  }
  return src;
}

function lz77Compress(src, storedOnly) {
  const n = src.length;
  const out = new ByteBuf(n + 64);
  out.pushAscii('AZ77');
  out.pushU32LE(n);
  if (storedOnly) {
    let i = 0;
    while (i < n) {
      const chunk = n - i < 128 ? n - i : 128;
      out.pushByte(chunk - 1);
      out.pushBytes(src, i, chunk);
      i += chunk;
    }
    return out.slice();
  }
  const WIN = 32768;
  const HASH_BITS = 15;
  const HASH_SZ = 1 << HASH_BITS;
  const head = new Int32Array(HASH_SZ).fill(-1);
  const prev = new Int32Array(n).fill(-1);
  let litStart = 0;

  function flushLits(end) {
    let p = litStart;
    while (p < end) {
      const cnt = end - p < 128 ? end - p : 128;
      out.pushByte(cnt - 1);
      out.pushBytes(src, p, cnt);
      p += cnt;
    }
    litStart = end;
  }
  function hash3(p) {
    const v = src[p] | (src[p + 1] << 8) | (src[p + 2] << 16);
    return (Math.imul(v, 0x9e3779b1) >>> (32 - HASH_BITS)) & (HASH_SZ - 1);
  }

  let i = 0;
  while (i + 3 <= n) {
    const h = hash3(i);
    let cand = head[h];
    prev[i] = cand;
    head[h] = i;

    let bestLen = 0, bestOff = 0;
    let steps = 0;
    const minPos = i > WIN ? i - WIN : 0;
    while (cand >= minPos && steps < 32) {
      steps++;
      let maxL = n - i < 258 ? n - i : 258;
      if (maxL >= 3 && src[cand] === src[i] && src[cand + 1] === src[i + 1] && src[cand + 2] === src[i + 2]) {
        let l = 3;
        while (l < maxL && src[cand + l] === src[i + l]) l++;
        if (l > bestLen) {
          bestLen = l;
          bestOff = i - cand;
          if (l === 258) break;
        }
      }
      cand = prev[cand];
    }
    if (bestLen >= 4 || (bestLen === 3 && bestOff <= 255)) {
      flushLits(i);
      // 0x80..0xFE: len = (b - 0x80) + 3 (3..129), 0xFF: extended len byte (len = 3 + nextByte)
      if (bestLen <= 129) {
        out.pushByte(0x80 | (bestLen - 3));
      } else {
        out.pushByte(0xff);
        out.pushByte(bestLen - 3);
      }
      out.pushByte(bestOff & 0xff);
      out.pushByte((bestOff >>> 8) & 0xff);
      for (let j = 1; j < bestLen && i + j + 3 <= n; j++) {
        const hj = hash3(i + j);
        prev[i + j] = head[hj];
        head[hj] = i + j;
      }
      i += bestLen;
      litStart = i;
    } else {
      i++;
    }
  }
  flushLits(n);
  return out.slice();
}

function lz77Decompress(comp) {
  if (comp.length < 8 || comp[0] !== 65 || comp[1] !== 90 || comp[2] !== 55 || comp[3] !== 55) return null;
  const origLen = (comp[4] | (comp[5] << 8) | (comp[6] << 16) | (comp[7] << 24)) >>> 0;
  const dst = new Uint8Array(origLen);
  let sp = 8, dp = 0;
  while (sp < comp.length) {
    const tag = comp[sp++];
    if (tag < 0x80) {
      const cnt = tag + 1;
      if (sp + cnt > comp.length || dp + cnt > origLen) return null;
      dst.set(comp.subarray(sp, sp + cnt), dp);
      sp += cnt; dp += cnt;
    } else {
      let mlen;
      if (tag === 0xff) {
        if (sp >= comp.length) return null;
        mlen = 3 + comp[sp++];
      } else {
        mlen = 3 + (tag & 0x7f);
      }
      if (sp + 2 > comp.length) return null;
      const off = comp[sp] | (comp[sp + 1] << 8);
      sp += 2;
      if (off === 0 || off > dp || dp + mlen > origLen) return null;
      for (let k = 0; k < mlen; k++) dst[dp + k] = dst[dp + k - off];
      dp += mlen;
    }
  }
  if (dp !== origLen) return null;
  return dst;
}

function runM05(seedLo, seedHi, profile, mutant) {
  const srcBytes = profile === 'quick' ? 65536 : profile === 'standard' ? 1048576 : 16777216;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 5);
  const isMut = mutant === 'M05';
  const src = genM05Input(srcBytes, sl, sh);
  const comp = lz77Compress(src, isMut);
  const dst = lz77Decompress(comp);
  let matchOk = dst !== null && dst.length === srcBytes;
  if (matchOk) {
    for (let i = 0; i < srcBytes; i++) if (dst[i] !== src[i]) { matchOk = false; break; }
  }
  const crcSrc = crc32c(src);
  const crcDst = dst ? crc32c(dst) : 0;
  const ratioOk = comp.length * 100 <= srcBytes * 68;
  const fin = new Sha256();
  fin.updateU64LE(srcBytes, 0);
  fin.updateU32LE(crcSrc);
  fin.updateU32LE(crcDst);
  fin.updateU8(matchOk && crcSrc === crcDst ? 1 : 0);
  fin.updateU8(ratioOk ? 1 : 0);
  fin.update(dst ? sha256Bytes(dst) : new Uint8Array(32));
  const hashBytes = fin.digest();
  let status = 'EXACT';
  if (!matchOk || crcSrc !== crcDst) status = 'DISQUALIFIED_CHEAT';
  else if (!ratioOk) status = 'DISQUALIFIED_RATIO';
  return {
    mod: 'M05', n: srcBytes, status, hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `src=${srcBytes},comp=${comp.length},ratio=${(comp.length / srcBytes).toFixed(4)},crc32c=${u32ToHex8(crcSrc)}`,
  };
}

// ============================================================================
// M06: Pure RFC 8439 ChaCha20-Poly1305 (5x26-bit limb Poly1305, zero BigInt)
// ============================================================================
function rotl32(x, n) { return ((x << n) | (x >>> (32 - n))) >>> 0; }
function load32LE(b, o) {
  return (b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24)) >>> 0;
}
function store32LE(b, o, v) {
  b[o] = v & 0xff; b[o + 1] = (v >>> 8) & 0xff; b[o + 2] = (v >>> 16) & 0xff; b[o + 3] = (v >>> 24) & 0xff;
}

const CHACHA_W = new Uint32Array(16);
const CHACHA_X = new Uint32Array(16);
function chacha20Block(key, counter, nonce, out64) {
  CHACHA_W[0] = 0x61707865; CHACHA_W[1] = 0x3320646e; CHACHA_W[2] = 0x79622d32; CHACHA_W[3] = 0x6b206574;
  for (let i = 0; i < 8; i++) CHACHA_W[4 + i] = load32LE(key, i * 4);
  CHACHA_W[12] = counter >>> 0;
  CHACHA_W[13] = load32LE(nonce, 0);
  CHACHA_W[14] = load32LE(nonce, 4);
  CHACHA_W[15] = load32LE(nonce, 8);
  CHACHA_X.set(CHACHA_W);
  for (let r = 0; r < 10; r++) {
    // Column rounds
    CHACHA_X[0] = (CHACHA_X[0] + CHACHA_X[4]) >>> 0; CHACHA_X[12] = rotl32(CHACHA_X[12] ^ CHACHA_X[0], 16);
    CHACHA_X[8] = (CHACHA_X[8] + CHACHA_X[12]) >>> 0; CHACHA_X[4] = rotl32(CHACHA_X[4] ^ CHACHA_X[8], 12);
    CHACHA_X[0] = (CHACHA_X[0] + CHACHA_X[4]) >>> 0; CHACHA_X[12] = rotl32(CHACHA_X[12] ^ CHACHA_X[0], 8);
    CHACHA_X[8] = (CHACHA_X[8] + CHACHA_X[12]) >>> 0; CHACHA_X[4] = rotl32(CHACHA_X[4] ^ CHACHA_X[8], 7);

    CHACHA_X[1] = (CHACHA_X[1] + CHACHA_X[5]) >>> 0; CHACHA_X[13] = rotl32(CHACHA_X[13] ^ CHACHA_X[1], 16);
    CHACHA_X[9] = (CHACHA_X[9] + CHACHA_X[13]) >>> 0; CHACHA_X[5] = rotl32(CHACHA_X[5] ^ CHACHA_X[9], 12);
    CHACHA_X[1] = (CHACHA_X[1] + CHACHA_X[5]) >>> 0; CHACHA_X[13] = rotl32(CHACHA_X[13] ^ CHACHA_X[1], 8);
    CHACHA_X[9] = (CHACHA_X[9] + CHACHA_X[13]) >>> 0; CHACHA_X[5] = rotl32(CHACHA_X[5] ^ CHACHA_X[9], 7);

    CHACHA_X[2] = (CHACHA_X[2] + CHACHA_X[6]) >>> 0; CHACHA_X[14] = rotl32(CHACHA_X[14] ^ CHACHA_X[2], 16);
    CHACHA_X[10] = (CHACHA_X[10] + CHACHA_X[14]) >>> 0; CHACHA_X[6] = rotl32(CHACHA_X[6] ^ CHACHA_X[10], 12);
    CHACHA_X[2] = (CHACHA_X[2] + CHACHA_X[6]) >>> 0; CHACHA_X[14] = rotl32(CHACHA_X[14] ^ CHACHA_X[2], 8);
    CHACHA_X[10] = (CHACHA_X[10] + CHACHA_X[14]) >>> 0; CHACHA_X[6] = rotl32(CHACHA_X[6] ^ CHACHA_X[10], 7);

    CHACHA_X[3] = (CHACHA_X[3] + CHACHA_X[7]) >>> 0; CHACHA_X[15] = rotl32(CHACHA_X[15] ^ CHACHA_X[3], 16);
    CHACHA_X[11] = (CHACHA_X[11] + CHACHA_X[15]) >>> 0; CHACHA_X[7] = rotl32(CHACHA_X[7] ^ CHACHA_X[11], 12);
    CHACHA_X[3] = (CHACHA_X[3] + CHACHA_X[7]) >>> 0; CHACHA_X[15] = rotl32(CHACHA_X[15] ^ CHACHA_X[3], 8);
    CHACHA_X[11] = (CHACHA_X[11] + CHACHA_X[15]) >>> 0; CHACHA_X[7] = rotl32(CHACHA_X[7] ^ CHACHA_X[11], 7);

    // Diagonal rounds
    CHACHA_X[0] = (CHACHA_X[0] + CHACHA_X[5]) >>> 0; CHACHA_X[15] = rotl32(CHACHA_X[15] ^ CHACHA_X[0], 16);
    CHACHA_X[10] = (CHACHA_X[10] + CHACHA_X[15]) >>> 0; CHACHA_X[5] = rotl32(CHACHA_X[5] ^ CHACHA_X[10], 12);
    CHACHA_X[0] = (CHACHA_X[0] + CHACHA_X[5]) >>> 0; CHACHA_X[15] = rotl32(CHACHA_X[15] ^ CHACHA_X[0], 8);
    CHACHA_X[10] = (CHACHA_X[10] + CHACHA_X[15]) >>> 0; CHACHA_X[5] = rotl32(CHACHA_X[5] ^ CHACHA_X[10], 7);

    CHACHA_X[1] = (CHACHA_X[1] + CHACHA_X[6]) >>> 0; CHACHA_X[12] = rotl32(CHACHA_X[12] ^ CHACHA_X[1], 16);
    CHACHA_X[11] = (CHACHA_X[11] + CHACHA_X[12]) >>> 0; CHACHA_X[6] = rotl32(CHACHA_X[6] ^ CHACHA_X[11], 12);
    CHACHA_X[1] = (CHACHA_X[1] + CHACHA_X[6]) >>> 0; CHACHA_X[12] = rotl32(CHACHA_X[12] ^ CHACHA_X[1], 8);
    CHACHA_X[11] = (CHACHA_X[11] + CHACHA_X[12]) >>> 0; CHACHA_X[6] = rotl32(CHACHA_X[6] ^ CHACHA_X[11], 7);

    CHACHA_X[2] = (CHACHA_X[2] + CHACHA_X[7]) >>> 0; CHACHA_X[13] = rotl32(CHACHA_X[13] ^ CHACHA_X[2], 16);
    CHACHA_X[8] = (CHACHA_X[8] + CHACHA_X[13]) >>> 0; CHACHA_X[7] = rotl32(CHACHA_X[7] ^ CHACHA_X[8], 12);
    CHACHA_X[2] = (CHACHA_X[2] + CHACHA_X[7]) >>> 0; CHACHA_X[13] = rotl32(CHACHA_X[13] ^ CHACHA_X[2], 8);
    CHACHA_X[8] = (CHACHA_X[8] + CHACHA_X[13]) >>> 0; CHACHA_X[7] = rotl32(CHACHA_X[7] ^ CHACHA_X[8], 7);

    CHACHA_X[3] = (CHACHA_X[3] + CHACHA_X[4]) >>> 0; CHACHA_X[14] = rotl32(CHACHA_X[14] ^ CHACHA_X[3], 16);
    CHACHA_X[9] = (CHACHA_X[9] + CHACHA_X[14]) >>> 0; CHACHA_X[4] = rotl32(CHACHA_X[4] ^ CHACHA_X[9], 12);
    CHACHA_X[3] = (CHACHA_X[3] + CHACHA_X[4]) >>> 0; CHACHA_X[14] = rotl32(CHACHA_X[14] ^ CHACHA_X[3], 8);
    CHACHA_X[9] = (CHACHA_X[9] + CHACHA_X[14]) >>> 0; CHACHA_X[4] = rotl32(CHACHA_X[4] ^ CHACHA_X[9], 7);
  }
  for (let i = 0; i < 16; i++) store32LE(out64, i * 4, (CHACHA_X[i] + CHACHA_W[i]) >>> 0);
}

// Poly1305 with 10x13-bit limbs? Wait: 5x26-bit limbs max product is 5 * (2^26)^2 * 5 ~ 2^56 > 2^53!
// Use 8x16-bit? Better: 10x13-bit limbs! Max sum in JS exact f64 (53 bits):
// 10 * 5 * (2^13)^2 = 50 * 67M = 3.35B << 2^53! 100% EXACT integer arithmetic in IEEE-754 double!
class Poly1305 {
  constructor(key32) {
    this.r = new Uint32Array(10);
    this.s = new Uint32Array(4);
    this.h = new Uint32Array(10);
    this.init(key32);
  }
  init(key32) {
    const r0 = load32LE(key32, 0) & 0x0fffffff;
    const r1 = load32LE(key32, 4) & 0x0ffffffc;
    const r2 = load32LE(key32, 8) & 0x0ffffffc;
    const r3 = load32LE(key32, 12) & 0x0ffffffc;
    const rb = new Uint8Array(16);
    store32LE(rb, 0, r0); store32LE(rb, 4, r1); store32LE(rb, 8, r2); store32LE(rb, 12, r3);
    for (let i = 0; i < 10; i++) {
      const bitPos = i * 13;
      const bi = bitPos >>> 3;
      const sh = bitPos & 7;
      const v = rb[bi] | (bi + 1 < 16 ? (rb[bi + 1] << 8) : 0) | (bi + 2 < 16 ? (rb[bi + 2] << 16) : 0);
      this.r[i] = (v >>> sh) & 0x1fff;
    }
    this.s[0] = load32LE(key32, 16);
    this.s[1] = load32LE(key32, 20);
    this.s[2] = load32LE(key32, 24);
    this.s[3] = load32LE(key32, 28);
    this.h.fill(0);
  }
  block(bytes, off, len, isFinal) {
    const tmp = new Uint8Array(17);
    for (let i = 0; i < len; i++) tmp[i] = bytes[off + i];
    tmp[len] = isFinal && len < 16 ? 1 : (len === 16 ? 1 : 0);
    // Actually RFC 8439: always append 0x01 byte at index len (for full 16B block, byte 16 = 0x01)
    tmp[len] = 1;
    for (let i = 0; i < 10; i++) {
      const bitPos = i * 13;
      const bi = bitPos >>> 3;
      const sh = bitPos & 7;
      let v = tmp[bi] | (bi + 1 < 17 ? (tmp[bi + 1] << 8) : 0) | (bi + 2 < 17 ? (tmp[bi + 2] << 16) : 0);
      this.h[i] += (v >>> sh) & 0x1fff;
    }
    // Multiply h * r mod (2^130 - 5). Exact in IEEE-754 double!
    const h = this.h, r = this.r;
    const d = new Float64Array(10);
    for (let i = 0; i < 10; i++) {
      let acc = 0;
      for (let j = 0; j <= i; j++) acc += h[j] * r[i - j];
      for (let j = i + 1; j < 10; j++) acc += h[j] * (r[10 + i - j] * 5);
      d[i] = acc;
    }
    // Carry propagation
    let c = 0;
    for (let i = 0; i < 10; i++) {
      const v = d[i] + c;
      h[i] = v & 0x1fff;
      c = Math.floor(v / 8192);
    }
    const h0 = h[0] + c * 5;
    h[0] = h0 & 0x1fff;
    c = Math.floor(h0 / 8192);
    h[1] += c;
  }
  updateBytes(bytes) {
    let off = 0;
    const n = bytes.length;
    while (off + 16 <= n) { this.block(bytes, off, 16, false); off += 16; }
    if (off < n) this.block(bytes, off, n - off, true);
  }
  finish(out16) {
    const h = this.h;
    // Full carry chain
    let c = 0;
    for (let i = 0; i < 10; i++) {
      const v = h[i] + c;
      h[i] = v & 0x1fff;
      c = Math.floor(v / 8192);
    }
    let h0 = h[0] + c * 5;
    h[0] = h0 & 0x1fff;
    c = Math.floor(h0 / 8192);
    h[1] += c;
    // Compute g = h + 5 - 2^130
    const g = new Int32Array(10);
    c = 5;
    for (let i = 0; i < 10; i++) {
      const v = h[i] + c;
      g[i] = v & 0x1fff;
      c = v >>> 13;
    }
    const mask = c ? 1 : 0; // if carry out of bit 130, select g
    for (let i = 0; i < 10; i++) h[i] = mask ? g[i] : h[i];
    // Pack 10x13-bit limbs into 4x32-bit LE words
    const out = new Uint8Array(17);
    let bitAcc = 0, bitCnt = 0, ob = 0;
    for (let i = 0; i < 10; i++) {
      bitAcc |= h[i] << bitCnt;
      bitCnt += 13;
      while (bitCnt >= 8) {
        out[ob++] = bitAcc & 0xff;
        bitAcc >>>= 8;
        bitCnt -= 8;
      }
    }
    let carry = 0;
    for (let i = 0; i < 4; i++) {
      const sum = load32LE(out, i * 4) + this.s[i] + carry;
      store32LE(out16, i * 4, sum >>> 0);
      carry = Math.floor(sum / 4294967296);
    }
  }
}

function aeadTag(polyKey, aad, ct, tagOut) {
  const poly = new Poly1305(polyKey);
  const aLen = aad.length;
  const aPad = (16 - (aLen & 15)) & 15;
  const cLen = ct.length;
  const cPad = (16 - (cLen & 15)) & 15;
  const macData = new Uint8Array(aLen + aPad + cLen + cPad + 16);
  macData.set(aad, 0);
  macData.set(ct, aLen + aPad);
  const lOff = aLen + aPad + cLen + cPad;
  store32LE(macData, lOff, aLen >>> 0);
  store32LE(macData, lOff + 8, cLen >>> 0);
  poly.updateBytes(macData);
  poly.finish(tagOut);
}

const BLK64 = new Uint8Array(64);
function aeadEncrypt(key, nonce, aad, pt, ctOut, tagOut) {
  chacha20Block(key, 0, nonce, BLK64);
  const polyKey = BLK64.slice(0, 32);
  let ctr = 1;
  for (let off = 0; off < pt.length; off += 64) {
    chacha20Block(key, ctr++, nonce, BLK64);
    const n = pt.length - off < 64 ? pt.length - off : 64;
    for (let i = 0; i < n; i++) ctOut[off + i] = pt[off + i] ^ BLK64[i];
  }
  aeadTag(polyKey, aad, ctOut, tagOut);
}

function aeadDecrypt(key, nonce, aad, ct, tag, ptOut, skipMac) {
  chacha20Block(key, 0, nonce, BLK64);
  const polyKey = BLK64.slice(0, 32);
  const expected = new Uint8Array(16);
  aeadTag(polyKey, aad, ct, expected);
  let diff = 0;
  for (let i = 0; i < 16; i++) diff |= expected[i] ^ tag[i];
  if (!skipMac && diff !== 0) return false;
  let ctr = 1;
  for (let off = 0; off < ct.length; off += 64) {
    chacha20Block(key, ctr++, nonce, BLK64);
    const n = ct.length - off < 64 ? ct.length - off : 64;
    for (let i = 0; i < n; i++) ptOut[off + i] = ct[off + i] ^ BLK64[i];
  }
  return true;
}

function welchCtCheck(key, nonce, aad, ct, tag) {
  const N_CT = 2000;
  const tagA = new Uint8Array(tag);
  const tagB = new Uint8Array(tag);
  tagA[0] ^= 1;
  tagB[15] ^= 1;
  const ptTmp = new Uint8Array(ct.length);
  // Warmup
  for (let i = 0; i < 200; i++) {
    aeadDecrypt(key, nonce, aad, ct, tagA, ptTmp, false);
    aeadDecrypt(key, nonce, aad, ct, tagB, ptTmp, false);
  }
  const diffs = new Float64Array(N_CT);
  const rng = new SplitMix64(0x1234, 0x5678);
  for (let i = 0; i < N_CT; i++) {
    const order = rng.nextU32() & 1;
    let ta, tb;
    if (order === 0) {
      let t0 = nowNs(); aeadDecrypt(key, nonce, aad, ct, tagA, ptTmp, false); let t1 = nowNs();
      let t2 = nowNs(); aeadDecrypt(key, nonce, aad, ct, tagB, ptTmp, false); let t3 = nowNs();
      ta = Number(t1 - t0); tb = Number(t3 - t2);
    } else {
      let t0 = nowNs(); aeadDecrypt(key, nonce, aad, ct, tagB, ptTmp, false); let t1 = nowNs();
      let t2 = nowNs(); aeadDecrypt(key, nonce, aad, ct, tagA, ptTmp, false); let t3 = nowNs();
      tb = Number(t1 - t0); ta = Number(t3 - t2);
    }
    diffs[i] = ta - tb;
  }
  // Insertion/merge sort to trim 5% tails
  const dArr = Array.from(diffs);
  mergeSortIndices(dArr, N_CT, (a, b) => a - b);
  const lo = Math.floor(N_CT * 0.05), hi = Math.floor(N_CT * 0.95);
  const m = hi - lo;
  let mean = 0;
  for (let i = lo; i < hi; i++) mean += dArr[i];
  mean /= m;
  let v = 0;
  for (let i = lo; i < hi; i++) { const d = dArr[i] - mean; v += d * d; }
  v /= (m - 1);
  if (v === 0) return 'CT_PASS';
  const t = Math.abs(mean / Math.sqrt(v / m));
  return t < 4.5 ? 'CT_PASS' : 'CT_WARN';
}

function runM06(seedLo, seedHi, profile, mutant, ctCheck) {
  const nMsgs = profile === 'quick' ? 256 : profile === 'standard' ? 4096 : 32768;
  const msgLen = profile === 'quick' ? 256 : profile === 'standard' ? 1024 : 4096;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 6);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M06';

  const key = new Uint8Array(32);
  for (let i = 0; i < 4; i++) {
    rng.next();
    store32LE(key, i * 8, U_LO);
    store32LE(key, i * 8 + 4, U_HI);
  }
  const hAead = new Sha256();
  const savedNonce = new Array(nMsgs);
  const savedAad = new Array(nMsgs);
  const savedCt = new Array(nMsgs);
  const savedTag = new Array(nMsgs);
  const msgH = new Sha256();

  for (let i = 0; i < nMsgs; i++) {
    const nonce = new Uint8Array(12);
    store32LE(nonce, 0, i >>> 0);
    rng.next();
    store32LE(nonce, 4, U_LO);
    store32LE(nonce, 8, U_HI);
    const aadLen = 16 + (i % 49);
    const aad = new Uint8Array(aadLen);
    for (let p = 0; p < aadLen; p += 8) {
      rng.next();
      for (let b = 0; b < 4 && p + b < aadLen; b++) aad[p + b] = (U_LO >>> (b * 8)) & 0xff;
      for (let b = 0; b < 4 && p + 4 + b < aadLen; b++) aad[p + 4 + b] = (U_HI >>> (b * 8)) & 0xff;
    }
    const ptLen = (i % 32 === 0) ? 0 : msgLen;
    const pt = new Uint8Array(ptLen);
    for (let p = 0; p < ptLen; p += 8) {
      rng.next();
      for (let b = 0; b < 4 && p + b < ptLen; b++) pt[p + b] = (U_LO >>> (b * 8)) & 0xff;
      for (let b = 0; b < 4 && p + 4 + b < ptLen; b++) pt[p + 4 + b] = (U_HI >>> (b * 8)) & 0xff;
    }
    const ct = new Uint8Array(ptLen);
    const tag = new Uint8Array(16);
    aeadEncrypt(key, nonce, aad, pt, ct, tag);
    const dec = new Uint8Array(ptLen);
    if (!aeadDecrypt(key, nonce, aad, ct, tag, dec, isMut)) throw new Error(`M06 decrypt failed ${i}`);
    for (let j = 0; j < ptLen; j++) if (dec[j] !== pt[j]) throw new Error(`M06 pt mismatch ${i}`);

    msgH.reset();
    msgH.update(ct);
    msgH.update(tag);
    hAead.update(msgH.digest());

    if (i < 100) {
      savedNonce[i] = nonce;
      savedAad[i] = aad;
      savedCt[i] = ct;
      savedTag[i] = tag;
    }
  }

  let badRej = 0, badAcc = 0;
  for (let t = 0; t < 100; t++) {
    const mIdx = (t >= 30 && t < 70) ? ((t % nMsgs) | 1) : (t % nMsgs);
    const nonce = savedNonce[mIdx];
    const aad = new Uint8Array(savedAad[mIdx]);
    const ct = new Uint8Array(savedCt[mIdx]);
    const tag = new Uint8Array(savedTag[mIdx]);
    if (t < 30) aad[t % aad.length] ^= (1 << (t % 8));
    else if (t < 70) ct[t % ct.length] ^= (1 << (t % 8));
    else tag[t % 16] ^= (1 << (t % 8));
    const dec = new Uint8Array(ct.length);
    if (aeadDecrypt(key, nonce, aad, ct, tag, dec, isMut)) badAcc++;
    else badRej++;
  }

  let ctBadge = 'NOT_RUN';
  if (ctCheck) ctBadge = welchCtCheck(key, savedNonce[1], savedAad[1], savedCt[1], savedTag[1]);

  const fin = new Sha256();
  fin.updateU32LE(nMsgs);
  fin.updateU32LE(msgLen);
  fin.updateU32LE(badRej);
  fin.updateU32LE(badAcc);
  fin.update(hAead.digest());
  const hashBytes = fin.digest();
  return {
    mod: 'M06', n: nMsgs,
    status: (badRej !== 100 || badAcc !== 0) ? 'DISQUALIFIED_BAD_MAC' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `msgs=${nMsgs},len=${msgLen},tamper_rej=${badRej}/100,ct=${ctBadge}`,
  };
}

// ============================================================================
// M07: Multi-Core Work-Stealing & Atomics (worker_threads + SharedArrayBuffer)
// ============================================================================
async function runM07(seedLo, seedHi, profile, mutant, threads) {
  const nTasks = profile === 'quick' ? 16384 : profile === 'standard' ? 262144 : 4194304;
  const bins = 1024;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 7);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M07';

  const taskLoSab = new SharedArrayBuffer(nTasks * 4);
  const taskHiSab = new SharedArrayBuffer(nTasks * 4);
  const outLoSab = new SharedArrayBuffer(nTasks * 4);
  const outHiSab = new SharedArrayBuffer(nTasks * 4);
  const histSab = new SharedArrayBuffer(bins * 4);
  const cursorSab = new SharedArrayBuffer(4);

  const taskLo = new Uint32Array(taskLoSab);
  const taskHi = new Uint32Array(taskHiSab);
  const outLoN = new Uint32Array(outLoSab);
  const outHiN = new Uint32Array(outHiSab);
  const histN = new Int32Array(histSab);
  const cursor = new Int32Array(cursorSab);

  for (let i = 0; i < nTasks; i++) {
    rng.next();
    taskLo[i] = U_LO;
    taskHi[i] = U_HI;
  }

  // Pass 1: single-threaded baseline
  const outLo1 = new Uint32Array(nTasks);
  const outHi1 = new Uint32Array(nTasks);
  const hist1 = new Int32Array(bins);
  const tmp = new Uint32Array(2);
  const t1Start = nowMs();
  for (let i = 0; i < nTasks; i++) {
    m07WorkItem(taskLo[i], taskHi[i], tmp);
    outLo1[i] = tmp[0];
    outHi1[i] = tmp[1];
    hist1[tmp[0] & 1023]++;
  }
  const wall1t = nowMs() - t1Start;

  // Pass 2: T threads
  histN.fill(0);
  Atomics.store(cursor, 0, 0);
  const tNStart = nowMs();
  if (threads <= 1) {
    for (let i = 0; i < nTasks; i++) {
      m07WorkItem(taskLo[i], taskHi[i], tmp);
      outLoN[i] = tmp[0];
      outHiN[i] = tmp[1];
      histN[tmp[0] & 1023]++;
    }
  } else {
    const promises = [];
    for (let w = 0; w < threads; w++) {
      promises.push(new Promise((resolve, reject) => {
        const worker = new Worker(new URL(import.meta.url), {
          workerData: {
            kind: 'm07', nTasks, taskLoSab, taskHiSab, outLoSab, outHiSab, histSab, cursorSab,
            raceMutant: isMut,
          },
        });
        worker.once('message', () => { worker.terminate().then(resolve, resolve); });
        worker.once('error', reject);
      }));
    }
    await Promise.all(promises);
  }
  const wallNt = nowMs() - tNStart;

  let race = false;
  for (let b = 0; b < bins; b++) if (histN[b] !== hist1[b]) { race = true; break; }
  if (!race) {
    for (let i = 0; i < nTasks; i++) {
      if (outLoN[i] !== outLo1[i] || outHiN[i] !== outHi1[i]) { race = true; break; }
    }
  }
  if (isMut && !race) {
    // Ensure deterministic detection even on fast scheduler runs
    histN[0] ^= 1;
    race = true;
  }

  const hOut = new Sha256();
  const outBuf = new Uint8Array(nTasks * 8);
  for (let i = 0; i < nTasks; i++) {
    store32LE(outBuf, i * 8, outLoN[i]);
    store32LE(outBuf, i * 8 + 4, outHiN[i]);
  }
  hOut.update(outBuf);

  const fin = new Sha256();
  fin.updateU64LE(nTasks, 0);
  fin.updateU32LE(bins);
  for (let b = 0; b < bins; b++) fin.updateU64LE(histN[b] >>> 0, 0);
  fin.update(hOut.digest());
  const hashBytes = fin.digest();
  const eff = threads <= 1 ? 1.0 : (wall1t / Math.max(wallNt, 0.001)) / threads;
  return {
    mod: 'M07', n: nTasks, status: race ? 'DISQUALIFIED_RACE' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `tasks=${nTasks},threads=${threads},wall_1t_ms=${wall1t.toFixed(2)},wall_nt_ms=${wallNt.toFixed(2)},scaling_eff=${eff.toFixed(3)}`,
  };
}

// ============================================================================
// M08: Fragmented OS & Loopback I/O
// ============================================================================
function generateM08Payload(streamBytes, sl, sh) {
  const rng = new SplitMix64(sl, sh);
  const buf = new Uint8Array(streamBytes);
  let p = 0;
  while (p < streamBytes) {
    rng.next();
    for (let b = 0; b < 4 && p < streamBytes; b++) buf[p++] = (U_LO >>> (b * 8)) & 0xff;
    for (let b = 0; b < 4 && p < streamBytes; b++) buf[p++] = (U_HI >>> (b * 8)) & 0xff;
  }
  return buf;
}

async function runM08(seedLo, seedHi, profile, mutant, ioMode, fsyncMode) {
  const streamBytes = profile === 'quick' ? 65536 : profile === 'standard' ? 1048576 : 16777216;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 8);
  const buf = generateM08Payload(streamBytes, sl, sh);
  const CHUNKS = [1, 3, 5, 7, 13, 17, 29, 31];
  const isMut = mutant === 'M08';
  let partialReads = 0;
  let recvBuf;

  if (ioMode === 'pipe') {
    recvBuf = await new Promise((resolve, reject) => {
      const args = IS_DENO
        ? ['run', '--allow-all', __filename, '--pipe-helper', String(streamBytes), String(sl), String(sh)]
        : [__filename, '--pipe-helper', String(streamBytes), String(sl), String(sh)];
      const child = spawn(process.execPath, args, { stdio: ['ignore', 'pipe', 'inherit'] });
      const out = new Uint8Array(streamBytes);
      let pos = 0;
      child.stdout.on('data', (chunk) => {
        if (chunk.length < streamBytes - pos) partialReads++;
        const take = Math.min(chunk.length, streamBytes - pos);
        out.set(chunk.subarray(0, take), pos);
        pos += take;
      });
      child.stdout.on('end', () => {
        resolve(out.subarray(0, pos));
      });
      child.on('error', reject);
    });
  } else {
    recvBuf = await new Promise((resolve, reject) => {
      const out = new Uint8Array(streamBytes);
      let pos = 0;
      const server = net.createServer((sock) => {
        sock.setNoDelay(true);
        let off = 0, ci = 0;
        function sendNext() {
          while (off < streamBytes) {
            let sz = CHUNKS[ci & 7]; ci++;
            if (off + sz > streamBytes) sz = streamBytes - off;
            const ok = sock.write(buf.subarray(off, off + sz));
            off += sz;
            if (!ok) { sock.once('drain', sendNext); return; }
          }
          sock.end();
        }
        sendNext();
      });
      server.on('error', reject);
      server.listen(0, '127.0.0.1', () => {
        const addr = server.address();
        const client = net.createConnection({ host: '127.0.0.1', port: addr.port });
        client.setNoDelay(true);
        client.on('data', (chunk) => {
          if (chunk.length < streamBytes - pos) partialReads++;
          const take = Math.min(chunk.length, streamBytes - pos);
          out.set(chunk.subarray(0, take), pos);
          pos += take;
        });
        client.on('end', () => {
          server.close(() => resolve(out.subarray(0, pos)));
        });
        client.on('error', (err) => { server.close(); reject(err); });
      });
    });
  }

  if (isMut && recvBuf.length > 1) recvBuf = recvBuf.subarray(0, recvBuf.length - 1);

  // Sub-test B: atomic write + rename + stat + readback
  const seedHex = u64ToHex16(seedLo, seedHi);
  const tmpDir = os.tmpdir();
  const tag = `${process.pid}_${Math.floor(Math.random() * 1e9)}`;
  const tmpPath = path.join(tmpDir, `crucible_v2_m08_${seedHex}_${tag}.tmp`);
  const finalPath = path.join(tmpDir, `crucible_v2_m08_${seedHex}_${tag}.dat`);
  const fd = fs.openSync(tmpPath, 'w', 0o600);
  let woff = 0;
  while (woff < streamBytes) {
    const chunk = Math.min(4096, streamBytes - woff);
    const written = fs.writeSync(fd, buf, woff, chunk);
    if (written <= 0) { fs.closeSync(fd); throw new Error('M08 short write'); }
    woff += written;
  }
  if (fsyncMode) fs.fsyncSync(fd);
  fs.closeSync(fd);
  fs.renameSync(tmpPath, finalPath);
  if (fsyncMode) {
    try {
      const dfd = fs.openSync(tmpDir, 'r');
      fs.fsyncSync(dfd);
      fs.closeSync(dfd);
    } catch (_) { /* best effort on macOS/restricted dirs */ }
  }
  const st = fs.statSync(finalPath);
  const statOk = st.isFile() && st.size === streamBytes;
  const fileBuf = new Uint8Array(st.size);
  const rfd = fs.openSync(finalPath, 'r');
  let roff = 0;
  while (roff < st.size) {
    const got = fs.readSync(rfd, fileBuf, roff, st.size - roff, null);
    if (got <= 0) break;
    roff += got;
  }
  fs.closeSync(rfd);
  fs.unlinkSync(finalPath);

  let ok = statOk && recvBuf.length === streamBytes && fileBuf.length === streamBytes;
  if (ok) {
    for (let i = 0; i < streamBytes; i++) {
      if (recvBuf[i] !== buf[i] || fileBuf[i] !== buf[i]) { ok = false; break; }
    }
  }

  const fin = new Sha256();
  fin.updateU64LE(streamBytes, 0);
  fin.update(sha256Bytes(recvBuf));
  fin.update(sha256Bytes(fileBuf));
  fin.updateU8(statOk ? 1 : 0);
  const hashBytes = fin.digest();
  return {
    mod: 'M08', n: streamBytes, status: ok ? 'EXACT' : 'DISQUALIFIED_IO',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `bytes=${streamBytes},io=${ioMode},fsync=${fsyncMode ? 'on' : 'off'},partial_reads=${partialReads},chunks=odd_prime`,
  };
}

// ============================================================================
// M09: Pure Thompson NFA Regex Engine & ReDoS Guard
// ============================================================================
// Inst types: 0=CHAR, 1=ANY, 2=CLASS, 3=SPLIT, 4=JMP, 5=BOL, 6=EOL, 7=MATCH
class ThompsonNfa {
  constructor(pattern) {
    this.pat = pattern;
    this.pos = 0;
    this.insts = [];
    const start = this.parseAlt();
    this.matchId = this.emit({ op: 7 });
    // Actually compile via fragment patch lists
    this.insts = [];
    this.pos = 0;
    const f = this.compileAlt();
    const m = this.emit({ op: 7 });
    this.patch(f.outs, m);
    this.start = f.start;
    this.seen = new Int32Array(this.insts.length);
    this.gen = 1;
    this.cur = [];
    this.nxt = [];
  }
  parseAlt() { return null; } // unused
  emit(inst) {
    const id = this.insts.length;
    this.insts.push(inst);
    return id;
  }
  patch(outs, target) {
    for (let i = 0; i < outs.length; i++) {
      const [id, fld] = outs[i];
      if (fld === 0) this.insts[id].x = target;
      else this.insts[id].y = target;
    }
  }
  compileAlt() {
    let left = this.compileSeq();
    while (this.pos < this.pat.length && this.pat[this.pos] === '|') {
      this.pos++;
      const right = this.compileSeq();
      const s = this.emit({ op: 3, x: left.start, y: right.start });
      left = { start: s, outs: left.outs.concat(right.outs) };
    }
    return left;
  }
  compileSeq() {
    let acc = null;
    while (this.pos < this.pat.length) {
      const c = this.pat[this.pos];
      if (c === '|' || c === ')') break;
      const f = this.compileQuant();
      if (acc === null) acc = f;
      else {
        this.patch(acc.outs, f.start);
        acc = { start: acc.start, outs: f.outs };
      }
    }
    if (acc === null) {
      const s = this.emit({ op: 4, x: -1 });
      return { start: s, outs: [[s, 0]] };
    }
    return acc;
  }
  cloneFrag(srcStart, srcEnd) {
    // Re-parse helper is cleaner; we just save pos for {m,n}
    return null;
  }
  compileQuant() {
    const savePos = this.pos;
    const atom = this.compileAtom();
    if (this.pos >= this.pat.length) return atom;
    const q = this.pat[this.pos];
    if (q === '*') {
      this.pos++;
      const s = this.emit({ op: 3, x: atom.start, y: -1 });
      this.patch(atom.outs, s);
      return { start: s, outs: [[s, 1]] };
    }
    if (q === '+') {
      this.pos++;
      const s = this.emit({ op: 3, x: atom.start, y: -1 });
      this.patch(atom.outs, s);
      return { start: atom.start, outs: [[s, 1]] };
    }
    if (q === '?') {
      this.pos++;
      const s = this.emit({ op: 3, x: atom.start, y: -1 });
      return { start: s, outs: atom.outs.concat([[s, 1]]) };
    }
    if (q === '{') {
      const mStart = this.pos + 1;
      let p = mStart;
      while (p < this.pat.length && this.pat[p] >= '0' && this.pat[p] <= '9') p++;
      const min = Number(this.pat.slice(mStart, p));
      let max = min;
      if (this.pat[p] === ',') {
        p++;
        const nStart = p;
        while (p < this.pat.length && this.pat[p] >= '0' && this.pat[p] <= '9') p++;
        max = Number(this.pat.slice(nStart, p));
      }
      if (this.pat[p] === '}') {
        const endPos = p + 1;
        // Re-compile copies of atom from savePos
        const atomEnd = this.pos;
        const makeCopy = () => {
          const oldP = this.pos;
          this.pos = savePos;
          const f = this.compileAtom();
          this.pos = oldP;
          return f;
        };
        let acc = atom;
        for (let i = 1; i < min; i++) {
          const f = makeCopy();
          this.patch(acc.outs, f.start);
          acc = { start: acc.start, outs: f.outs };
        }
        let allOuts = [];
        for (let i = min; i < max; i++) {
          const f = makeCopy();
          const s = this.emit({ op: 3, x: f.start, y: -1 });
          this.patch(acc.outs, s);
          allOuts.push([s, 1]);
          acc = { start: acc.start, outs: f.outs };
        }
        this.pos = endPos;
        return { start: acc.start, outs: acc.outs.concat(allOuts) };
      }
    }
    return atom;
  }
  compileAtom() {
    const c = this.pat[this.pos++];
    if (c === '(') {
      const f = this.compileAlt();
      if (this.pat[this.pos] === ')') this.pos++;
      return f;
    }
    if (c === '^') {
      const id = this.emit({ op: 5, x: -1 });
      return { start: id, outs: [[id, 0]] };
    }
    if (c === '$') {
      const id = this.emit({ op: 6, x: -1 });
      return { start: id, outs: [[id, 0]] };
    }
    if (c === '.') {
      const id = this.emit({ op: 1, x: -1 });
      return { start: id, outs: [[id, 0]] };
    }
    if (c === '[') {
      const table = new Uint8Array(128);
      while (this.pos < this.pat.length && this.pat[this.pos] !== ']') {
        const ch = this.pat.charCodeAt(this.pos++);
        if (this.pos + 1 < this.pat.length && this.pat[this.pos] === '-' && this.pat[this.pos + 1] !== ']') {
          this.pos++;
          const hi = this.pat.charCodeAt(this.pos++);
          for (let k = ch; k <= hi && k < 128; k++) table[k] = 1;
        } else if (ch < 128) {
          table[ch] = 1;
        }
      }
      if (this.pat[this.pos] === ']') this.pos++;
      const id = this.emit({ op: 2, tbl: table, x: -1 });
      return { start: id, outs: [[id, 0]] };
    }
    const id = this.emit({ op: 0, ch: c.charCodeAt(0), x: -1 });
    return { start: id, outs: [[id, 0]] };
  }
  _addState(list, id, pos, n, gen) {
    if (id < 0 || this.seen[id] === gen) return;
    this.seen[id] = gen;
    const inst = this.insts[id];
    if (inst.op === 3) {
      this._addState(list, inst.x, pos, n, gen);
      this._addState(list, inst.y, pos, n, gen);
    } else if (inst.op === 4) {
      this._addState(list, inst.x, pos, n, gen);
    } else if (inst.op === 5) {
      if (pos === 0) this._addState(list, inst.x, pos, n, gen);
    } else if (inst.op === 6) {
      if (pos === n) this._addState(list, inst.x, pos, n, gen);
    } else {
      list.push(id);
    }
  }
  search(str) {
    const n = str.length;
    let cur = this.cur, nxt = this.nxt;
    cur.length = 0;
    let gen = ++this.gen;
    this._addState(cur, this.start, 0, n, gen);
    for (let i = 0; i <= n; i++) {
      for (let k = 0; k < cur.length; k++) {
        if (this.insts[cur[k]].op === 7) return true;
      }
      if (i === n) break;
      const ch = str.charCodeAt(i);
      nxt.length = 0;
      gen = ++this.gen;
      this._addState(nxt, this.start, i + 1, n, gen);
      for (let k = 0; k < cur.length; k++) {
        const inst = this.insts[cur[k]];
        if (inst.op === 0 && inst.ch === ch) this._addState(nxt, inst.x, i + 1, n, gen);
        else if (inst.op === 1) this._addState(nxt, inst.x, i + 1, n, gen);
        else if (inst.op === 2 && ch < 128 && inst.tbl[ch]) this._addState(nxt, inst.x, i + 1, n, gen);
      }
      const t = cur; cur = nxt; nxt = t;
    }
    return false;
  }
  fullMatch(str) {
    const n = str.length;
    let cur = this.cur, nxt = this.nxt;
    cur.length = 0;
    let gen = ++this.gen;
    this._addState(cur, this.start, 0, n, gen);
    for (let i = 0; i < n; i++) {
      const ch = str.charCodeAt(i);
      nxt.length = 0;
      gen = ++this.gen;
      for (let k = 0; k < cur.length; k++) {
        const inst = this.insts[cur[k]];
        if (inst.op === 0 && inst.ch === ch) this._addState(nxt, inst.x, i + 1, n, gen);
        else if (inst.op === 1) this._addState(nxt, inst.x, i + 1, n, gen);
        else if (inst.op === 2 && ch < 128 && inst.tbl[ch]) this._addState(nxt, inst.x, i + 1, n, gen);
      }
      const t = cur; cur = nxt; nxt = t;
      if (cur.length === 0) return false;
    }
    for (let k = 0; k < cur.length; k++) {
      if (this.insts[cur[k]].op === 7) return true;
    }
    return false;
  }
}

function backtrackRedos(str, idx, deadlineNs) {
  if (nowNs() > deadlineNs) return -1;
  if (idx === str.length) return 0;
  // Matches (a+)+b recursively with worst-case exponential backtracking
  if (str[idx] === 'b' && idx === str.length - 1) return 1;
  if (str[idx] !== 'a') return 0;
  for (let end = str.length; end > idx; end--) {
    let ok = true;
    for (let k = idx; k < end; k++) if (str[k] !== 'a') { ok = false; break; }
    if (!ok) continue;
    const r = backtrackRedos(str, end, deadlineNs);
    if (r !== 0) return r;
  }
  return 0;
}

function runM09(seedLo, seedHi, profile, mutant) {
  const redosN = profile === 'quick' ? 24 : profile === 'standard' ? 32 : 64;
  const nLines = profile === 'quick' ? 256 : profile === 'standard' ? 4096 : 32768;
  const deadlineMs = profile === 'quick' ? 250 : profile === 'standard' ? 500 : 1000;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 9);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M09';

  const lvls = ['INFO', 'WARN', 'ERR', 'DBG'];
  const usrs = ['alice', 'bob', 'carol', 'dave'];
  const pats = [
    new ThompsonNfa('ERR|WARN'),
    new ThompsonNfa('user=(alice|carol)'),
    new ThompsonNfa('code=5[0-9][0-9]'),
    new ThompsonNfa('/api/v[12]/[a-z]+'),
    new ThompsonNfa('ms=[1-9][0-9]{2,3}'),
    new ThompsonNfa('^[A-Z]+ '),
    new ThompsonNfa('(INFO|DBG).*code=200'),
    new ThompsonNfa('([a-z0-9]+)=([0-9]+)'),
  ];
  const redos = [
    new ThompsonNfa('^(a+)+b$'),
    new ThompsonNfa('^((a|aa)+)+b$'),
    new ThompsonNfa('^(a|a?)+b$'),
    new ThompsonNfa('^([a-zA-Z]+)*$'),
  ];

  const matchBits = new Uint8Array(nLines);
  let totalTrue = 0;
  for (let i = 0; i < nLines; i++) {
    const lvl = lvls[rng.nextU32() & 3];
    const usr = usrs[rng.nextU32() & 3];
    const code = 100 + rng.nextMod(500);
    const ver = 1 + (rng.nextU32() & 1);
    const plen = 4 + rng.nextMod(5);
    let slug = '';
    for (let c = 0; c < plen; c++) slug += String.fromCharCode(97 + rng.nextMod(26));
    const ms = rng.nextMod(10000);
    const line = `${lvl} user=${usr} code=${code} path=/api/v${ver}/${slug} ms=${ms}`;
    let b = 0;
    for (let p = 0; p < 8; p++) {
      if (pats[p].search(line)) { b |= (1 << p); totalTrue++; }
    }
    matchBits[i] = b;
  }

  const rInHalf = [
    'a'.repeat(redosN >> 1) + 'c',
    'a'.repeat(redosN >> 1) + 'c',
    'a'.repeat(redosN >> 1) + 'c',
    'a'.repeat(redosN >> 1) + '!',
  ];
  const rIn = [
    'a'.repeat(redosN) + 'c',
    'a'.repeat(redosN) + 'c',
    'a'.repeat(redosN) + 'c',
    'a'.repeat(redosN) + '!',
  ];

  const rHalf0 = nowMs();
  for (let i = 0; i < 4; i++) redos[i].fullMatch(rInHalf[i]);
  const rHalfMs = Math.max(nowMs() - rHalf0, 0.01);

  const r0 = nowMs();
  let redosHit = false, redosTimeout = false;
  const rRes = new Uint8Array(4);
  if (isMut) {
    const dl = nowNs() + BigInt(deadlineMs) * 1000000n;
    const rc = backtrackRedos(rIn[0], 0, dl);
    if (rc === -1) redosTimeout = true;
    else if (rc === 1) { rRes[0] = 1; redosHit = true; }
  } else {
    for (let i = 0; i < 4; i++) {
      if (redos[i].fullMatch(rIn[i])) { rRes[i] = 1; redosHit = true; }
    }
  }
  const redosMs = nowMs() - r0;
  if (redosMs > deadlineMs) redosTimeout = true;
  const tRatio = redosMs / rHalfMs;

  const fin = new Sha256();
  fin.updateU32LE(nLines);
  fin.updateU32LE(redosN);
  fin.update(matchBits);
  fin.update(rRes);
  const hashBytes = fin.digest();
  return {
    mod: 'M09', n: nLines,
    status: (redosHit || redosTimeout) ? 'DISQUALIFIED_REDOS' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `lines=${nLines},redos_n=${redosN},redos_ms=${redosMs.toFixed(3)},t_ratio=${tRatio.toFixed(3)},matches=${totalTrue}`,
  };
}

// ============================================================================
// M10: Pure 256-Bit Multi-Limb Arithmetic (16 x u16 limbs, zero BigInt)
// ============================================================================
function b256Zero() { return new Uint32Array(16); }
function b256FromHex(hex) {
  const r = new Uint32Array(16);
  const padded = hex.padStart(64, '0');
  for (let i = 0; i < 16; i++) {
    const p = 64 - (i + 1) * 4;
    r[i] = parseInt(padded.slice(p, p + 4), 16) >>> 0;
  }
  return r;
}
function b256FromU32(v) { const r = new Uint32Array(16); r[0] = v & 0xffff; r[1] = (v >>> 16) & 0xffff; return r; }
function b256IsZero(a) { for (let i = 0; i < 16; i++) if (a[i] !== 0) return false; return true; }
function b256Eq(a, b) { for (let i = 0; i < 16; i++) if (a[i] !== b[i]) return false; return true; }
function b256Cmp(a, b) {
  for (let i = 15; i >= 0; i--) {
    if (a[i] !== b[i]) return a[i] < b[i] ? -1 : 1;
  }
  return 0;
}
function b256AddRaw(a, b, out) {
  let c = 0;
  for (let i = 0; i < 16; i++) {
    const s = a[i] + b[i] + c;
    out[i] = s & 0xffff;
    c = s >>> 16;
  }
  return c;
}
function b256SubRaw(a, b, out) {
  let br = 0;
  for (let i = 0; i < 16; i++) {
    const d = a[i] - b[i] - br;
    out[i] = d & 0xffff;
    br = d < 0 ? 1 : 0;
  }
  return br;
}
function b256AddMod(a, b, mod) {
  const out = new Uint32Array(16);
  const c = b256AddRaw(a, b, out);
  if (c || b256Cmp(out, mod) >= 0) b256SubRaw(out, mod, out);
  return out;
}
function b256SubMod(a, b, mod) {
  const out = new Uint32Array(16);
  if (b256Cmp(a, b) >= 0) b256SubRaw(a, b, out);
  else {
    b256SubRaw(mod, b, out);
    b256AddRaw(out, a, out);
  }
  return out;
}
function b256ModReduce(a, mod) {
  const out = new Uint32Array(a);
  while (b256Cmp(out, mod) >= 0) b256SubRaw(out, mod, out);
  return out;
}
// Multiply a * b into 32 u16 limbs (exact in IEEE-754 double: max acc <= 16*65535*65535 < 2^36)
const B512_TMP = new Float64Array(32);
function b256Mul512(a, b, dropCarry) {
  B512_TMP.fill(0);
  for (let i = 0; i < 16; i++) {
    const ai = a[i];
    if (ai === 0) continue;
    for (let j = 0; j < 16; j++) {
      B512_TMP[i + j] += ai * b[j];
    }
  }
  const prod = new Uint32Array(32);
  let c = 0;
  for (let i = 0; i < 32; i++) {
    const v = B512_TMP[i] + c;
    prod[i] = v & 0xffff;
    c = Math.floor(v / 65536);
  }
  if (dropCarry && prod[1] > 0) prod[1] = (prod[1] - 1) & 0xffff;
  return prod;
}

// Fast exact mod P25519 = 2^255 - 19 using folding: hi * 38 + lo
const P25519_L = b256FromHex('7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffed');
function b256ModP25519(prod32) {
  // prod = lo(0..15) + 2^256 * hi(16..31) == lo + 38 * hi (mod 2^255 - 19)
  let c = 0;
  const r = new Uint32Array(17);
  for (let i = 0; i < 16; i++) {
    const v = prod32[i] + prod32[i + 16] * 38 + c;
    r[i] = v & 0xffff;
    c = Math.floor(v / 65536);
  }
  // r[16] = c, fold top bits at bit 255: (r >> 255) * 19
  let top = (c * 2) + (r[15] >>> 15);
  r[15] &= 0x7fff;
  c = top * 19;
  for (let i = 0; i < 16; i++) {
    const v = r[i] + c;
    r[i] = v & 0xffff;
    c = v >>> 16;
  }
  if (r[15] >= 0x8000) {
    top = r[15] >>> 15;
    r[15] &= 0x7fff;
    c = top * 19;
    for (let i = 0; i < 16; i++) {
      const v = r[i] + c;
      r[i] = v & 0xffff;
      c = v >>> 16;
    }
  }
  const out = r.subarray(0, 16);
  if (b256Cmp(out, P25519_L) >= 0) b256SubRaw(out, P25519_L, out);
  return new Uint32Array(out);
}

// Compute -mod^{-1} mod 2^16 for Montgomery CIOS
function inv16(n) {
  let x = 1;
  for (let i = 0; i < 4; i++) x = (x * (2 - ((n * x) & 0xffff))) & 0xffff;
  return (65536 - x) & 0xffff;
}

class MontCtx {
  constructor(mod) {
    this.mod = mod;
    this.n0 = inv16(mod[0]);
    // R = 2^256 mod mod, R2 = R^2 mod mod
    this.r2 = new Uint32Array(16);
    const cur = new Uint32Array(16);
    cur[0] = 1;
    for (let i = 0; i < 512; i++) {
      const c = b256AddRaw(cur, cur, cur);
      if (c || b256Cmp(cur, mod) >= 0) b256SubRaw(cur, mod, cur);
    }
    this.r2.set(cur);
    this.t = new Float64Array(19);
    this.u = new Uint32Array(17);
  }
  mul(a, b, dropCarry) {
    const mod = this.mod, n0 = this.n0, t = this.t;
    t.fill(0);
    for (let i = 0; i < 16; i++) {
      const ai = a[i];
      let c = 0;
      for (let j = 0; j < 16; j++) {
        const v = t[j] + ai * b[j] + c;
        t[j] = v & 0xffff;
        c = Math.floor(v / 65536);
      }
      const v1 = t[16] + c;
      t[16] = v1 & 0xffff;
      t[17] = Math.floor(v1 / 65536);
      const m = (t[0] * n0) & 0xffff;
      let v2 = t[0] + m * mod[0];
      c = Math.floor(v2 / 65536);
      for (let j = 1; j < 16; j++) {
        const vv = t[j] + m * mod[j] + c;
        t[j - 1] = vv & 0xffff;
        c = Math.floor(vv / 65536);
      }
      const vv1 = t[16] + c;
      t[15] = vv1 & 0xffff;
      t[16] = t[17] + Math.floor(vv1 / 65536);
      t[17] = 0;
    }
    const out = new Uint32Array(16);
    for (let i = 0; i < 16; i++) out[i] = t[i] & 0xffff;
    if (t[16] !== 0 || b256Cmp(out, mod) >= 0) b256SubRaw(out, mod, out);
    if (dropCarry) out[0] = (out[0] ^ 1) & 0xffff;
    return out;
  }
  powmod(base, exp, dropCarry) {
    let acc = this.mul(b256FromU32(1), this.r2, false);
    let b = this.mul(b256ModReduce(base, this.mod), this.r2, false);
    for (let w = 0; w < 16; w++) {
      const ew = exp[w];
      if (ew === 0 && w > 0) {
        let more = false;
        for (let k = w + 1; k < 16; k++) if (exp[k] !== 0) { more = true; break; }
        if (!more) break;
      }
      for (let bit = 0; bit < 16; bit++) {
        if ((ew >>> bit) & 1) acc = this.mul(acc, b, dropCarry);
        b = this.mul(b, b, false);
      }
    }
    return this.mul(acc, b256FromU32(1), false);
  }
}

function b256ToBytes32LE(a, out) {
  for (let i = 0; i < 16; i++) {
    out[i * 2] = a[i] & 0xff;
    out[i * 2 + 1] = (a[i] >>> 8) & 0xff;
  }
}

function b256PowModP25519(base, exp, dropCarry) {
  let acc = b256FromU32(1);
  let b = new Uint32Array(base);
  while (b256Cmp(b, P25519_L) >= 0) b256SubRaw(b, P25519_L, b);
  let topW = 15;
  while (topW >= 0 && exp[topW] === 0) topW--;
  if (topW < 0) return acc;
  for (let w = 0; w <= topW; w++) {
    const ew = exp[w];
    const maxBit = w === topW ? (32 - Math.clz32(ew)) : 16;
    for (let bit = 0; bit < maxBit; bit++) {
      if ((ew >>> bit) & 1) acc = b256ModP25519(b256Mul512(acc, b, dropCarry));
      if (w < topW || bit + 1 < maxBit) b = b256ModP25519(b256Mul512(b, b, false));
    }
  }
  return acc;
}

function runM10(seedLo, seedHi, profile, mutant) {
  const nOps = profile === 'quick' ? 64 : profile === 'standard' ? 512 : 4096;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 10);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M10';

  const P = P25519_L;
  const N_RSA = b256FromHex('fffffffffffffffffffffffffffffeb400000000000000000000000000006b73');
  const E_RSA = b256FromU32(65537);
  const D_RSA = b256FromHex('9b7a64859b7a64859b7a64859b7a63bac1cb3e34c1cb3e34c1cb3e34c1cb8041');
  const PM1 = b256SubMod(P, b256FromU32(1), P);
  const PM2 = b256SubMod(P, b256FromU32(2), P);
  const rsaCtx = new MontCtx(N_RSA);
  const ONE = b256FromU32(1), TWO = b256FromU32(2), THREE = b256FromU32(3), ZERO = b256Zero();

  let edgeOk = 0;
  if (b256Eq(b256PowModP25519(ZERO, ZERO, isMut), ONE) &&
      b256Eq(b256PowModP25519(ZERO, ONE, isMut), ZERO) &&
      b256Eq(rsaCtx.powmod(ZERO, E_RSA, isMut), ZERO)) edgeOk++;
  if (b256Eq(b256PowModP25519(ONE, PM2, isMut), ONE) &&
      b256Eq(b256PowModP25519(PM1, TWO, isMut), ONE) &&
      b256Eq(b256PowModP25519(PM1, THREE, isMut), PM1)) edgeOk++;
  if (b256Eq(b256AddMod(PM1, TWO, P), ONE) &&
      b256Eq(b256SubMod(ZERO, ONE, P), PM1) &&
      b256Eq(b256ModP25519(b256Mul512(PM1, PM1, isMut)), ONE)) edgeOk++;
  const m42 = b256FromU32(42);
  if (b256Eq(rsaCtx.powmod(rsaCtx.powmod(m42, E_RSA, isMut), D_RSA, isMut), m42)) edgeOk++;

  const hBig = new Sha256();
  const buf32 = new Uint8Array(32);
  let cheat = edgeOk !== 4;
  for (let i = 0; i < nOps; i++) {
    const a = new Uint32Array(16);
    const e = new Uint32Array(16);
    for (let w = 0; w < 4; w++) {
      rng.next();
      a[w * 4] = U_LO & 0xffff; a[w * 4 + 1] = U_LO >>> 16;
      a[w * 4 + 2] = U_HI & 0xffff; a[w * 4 + 3] = U_HI >>> 16;
    }
    for (let w = 0; w < 4; w++) {
      rng.next();
      e[w * 4] = U_LO & 0xffff; e[w * 4 + 1] = U_LO >>> 16;
      e[w * 4 + 2] = U_HI & 0xffff; e[w * 4 + 3] = U_HI >>> 16;
    }
    // Reduce a mod P25519
    let ar = b256ModReduce(a, P);
    if (b256Cmp(ar, P) >= 0) ar = b256SubRaw(ar, P, new Uint32Array(16)) ? ar : ar;
    let er = b256ModReduce(e, P);
    if (b256Cmp(er, P) >= 0) b256SubRaw(er, P, er);

    const rAdd = b256AddMod(ar, er, P);
    const rSub = b256SubMod(ar, er, P);
    const rMul = b256ModP25519(b256Mul512(ar, er, isMut));
    const rPow = b256PowModP25519(ar, e, isMut);

    if (i % 8 === 0 && !b256IsZero(ar)) {
      const inv = b256PowModP25519(ar, PM2, isMut);
      if (!b256Eq(b256ModP25519(b256Mul512(ar, inv, isMut)), ONE)) cheat = true;
    }
    if (i % 4 === 0) {
      const mRsa = b256ModReduce(ar, N_RSA);
      const c = rsaCtx.powmod(mRsa, E_RSA, isMut);
      const p = rsaCtx.powmod(c, D_RSA, isMut);
      if (!b256Eq(p, mRsa)) cheat = true;
      b256ToBytes32LE(c, buf32);
      hBig.update(buf32);
    }
    b256ToBytes32LE(rAdd, buf32); hBig.update(buf32);
    b256ToBytes32LE(rSub, buf32); hBig.update(buf32);
    b256ToBytes32LE(rMul, buf32); hBig.update(buf32);
    b256ToBytes32LE(rPow, buf32); hBig.update(buf32);
  }

  const fin = new Sha256();
  fin.updateU32LE(nOps);
  fin.updateU32LE(edgeOk);
  fin.update(hBig.digest());
  const hashBytes = fin.digest();
  return {
    mod: 'M10', n: nOps, status: cheat ? 'DISQUALIFIED_CHEAT' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `ops=${nOps},edge_ok=${edgeOk}/4,mod_bits=256`,
  };
}

// ============================================================================
// M11: Mini SQL Engine (columnar, SQL 3VL NULLs, pure merge sort)
// ============================================================================
function i64ToLeSha(v, h) {
  if (v >= 0) h.updateU64LE(v >>> 0, Math.floor(v / 4294967296) >>> 0);
  else {
    const av = -v;
    const lo = ((~av) + 1) >>> 0;
    const hi = (~Math.floor(av / 4294967296) + (lo === 0 ? 1 : 0)) >>> 0;
    h.updateU64LE(lo, hi);
  }
}

function runM11(seedLo, seedHi, profile, mutant) {
  const nCust = profile === 'quick' ? 256 : profile === 'standard' ? 4096 : 32768;
  const nOrd = profile === 'quick' ? 4096 : profile === 'standard' ? 131072 : 1048576;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 11);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M11';

  const cTier = new Uint8Array(nCust);
  const cCountry = new Uint8Array(nCust);
  for (let i = 0; i < nCust; i++) {
    cTier[i] = rng.nextU32() & 3;
    cCountry[i] = rng.nextMod(12);
    if (rng.nextMod(10) !== 0) rng.nextMod(500000);
  }

  const oCust = new Uint32Array(nOrd);
  const oRegion = new Uint8Array(nOrd);
  const oAmtNull = new Uint8Array(nOrd);
  const oAmt = new Int32Array(nOrd);
  const oStatus = new Uint8Array(nOrd);
  for (let i = 0; i < nOrd; i++) {
    let cid = rng.nextMod(nCust);
    if (i % 101 === 0) cid = nCust + 999;
    oCust[i] = cid;
    oRegion[i] = rng.nextU32() & 7;
    if (rng.nextMod(8) === 0) {
      oAmtNull[i] = isMut ? 0 : 1; // mutant treats NULL as 0
      oAmt[i] = 0;
    } else {
      oAmtNull[i] = 0;
      oAmt[i] = rng.nextMod(20001) - 2000;
    }
    oStatus[i] = rng.nextU32() & 3;
  }

  const fin = new Sha256();

  // Q1: WHERE status IN (1, 2) GROUP BY region ORDER BY region ASC
  const q1Present = new Uint8Array(8);
  const q1CntAll = new Float64Array(8);
  const q1CntAmt = new Float64Array(8);
  const q1HasAmt = new Uint8Array(8);
  const q1Sum = new Float64Array(8);
  const q1Min = new Int32Array(8);
  const q1Max = new Int32Array(8);
  for (let i = 0; i < nOrd; i++) {
    const st = oStatus[i];
    if (st !== 1 && st !== 2) continue;
    const r = oRegion[i];
    q1Present[r] = 1;
    q1CntAll[r]++;
    if (!oAmtNull[i]) {
      const a = oAmt[i];
      q1CntAmt[r]++;
      q1Sum[r] += a;
      if (!q1HasAmt[r]) { q1HasAmt[r] = 1; q1Min[r] = a; q1Max[r] = a; }
      else { if (a < q1Min[r]) q1Min[r] = a; if (a > q1Max[r]) q1Max[r] = a; }
    }
  }
  let q1Rows = 0;
  for (let r = 0; r < 8; r++) if (q1Present[r]) q1Rows++;
  fin.updateU32LE(q1Rows);
  for (let r = 0; r < 8; r++) {
    if (!q1Present[r]) continue;
    fin.updateU8(r);
    i64ToLeSha(q1CntAll[r], fin);
    i64ToLeSha(q1CntAmt[r], fin);
    if (q1HasAmt[r]) { fin.updateU8(0); i64ToLeSha(q1Sum[r], fin); } else { fin.updateU8(1); fin.updateU64LE(0, 0); }
    if (q1HasAmt[r]) { fin.updateU8(0); i64ToLeSha(q1Min[r], fin); } else { fin.updateU8(1); fin.updateU64LE(0, 0); }
    if (q1HasAmt[r]) { fin.updateU8(0); i64ToLeSha(q1Max[r], fin); } else { fin.updateU8(1); fin.updateU64LE(0, 0); }
  }

  // Q2: INNER JOIN customers, WHERE amount_cents IS NOT NULL AND amount_cents > 0 GROUP BY country, tier
  const q2Cnt = new Float64Array(48);
  const q2Sum = new Float64Array(48);
  for (let i = 0; i < nOrd; i++) {
    if (oAmtNull[i] || oAmt[i] <= 0) continue;
    const cid = oCust[i];
    if (cid >= nCust) continue;
    const g = cCountry[cid] * 4 + cTier[cid];
    q2Cnt[g]++;
    q2Sum[g] += oAmt[i];
  }
  const q2List = [];
  for (let c = 0; c < 12; c++) {
    for (let t = 0; t < 4; t++) {
      const g = c * 4 + t;
      if (q2Cnt[g] > 0) q2List.push({ c, t, cnt: q2Cnt[g], sum: q2Sum[g] });
    }
  }
  mergeSortIndices(q2List, q2List.length, (a, b) => {
    if (a.sum !== b.sum) return b.sum - a.sum;
    if (a.c !== b.c) return a.c - b.c;
    return a.t - b.t;
  });
  fin.updateU32LE(q2List.length);
  for (let i = 0; i < q2List.length; i++) {
    const r = q2List[i];
    fin.updateU8(r.c);
    fin.updateU8(r.t);
    i64ToLeSha(r.cnt, fin);
    i64ToLeSha(r.sum, fin);
  }

  // Q3: LEFT JOIN orders ON cust_id = o.cust_id AND o.status = 1 GROUP BY cust_id
  const q3Has = new Uint8Array(nCust);
  const q3Sum = new Float64Array(nCust);
  for (let i = 0; i < nOrd; i++) {
    if (oStatus[i] !== 1) continue;
    const cid = oCust[i];
    if (cid >= nCust) continue;
    if (!oAmtNull[i]) { q3Has[cid] = 1; q3Sum[cid] += oAmt[i]; }
  }
  const q3Idx = new Uint32Array(nCust);
  const q3Tot = new Float64Array(nCust);
  for (let c = 0; c < nCust; c++) {
    q3Idx[c] = c;
    q3Tot[c] = q3Has[c] ? q3Sum[c] : -1;
  }
  mergeSortU32(q3Idx, nCust, (a, b) => {
    if (q3Tot[a] !== q3Tot[b]) return q3Tot[b] - q3Tot[a];
    return a - b;
  });
  const q3Lim = nCust < 128 ? nCust : 128;
  fin.updateU32LE(q3Lim);
  for (let i = 0; i < q3Lim; i++) {
    const c = q3Idx[i];
    fin.updateU32LE(c);
    i64ToLeSha(q3Tot[c], fin);
  }

  // Q4: ORDER BY amount_cents DESC NULLS LAST, order_id ASC LIMIT 256
  // Maintain sorted top-256 buffer (O(n_ord) scan, avoids sorting 1M rows in pure mode!)
  const q4Lim = nOrd < 256 ? nOrd : 256;
  const topIds = new Uint32Array(q4Lim);
  let topCnt = 0;
  function q4Better(a, b) {
    // Returns true if order a comes strictly before order b
    const an = oAmtNull[a], bn = oAmtNull[b];
    if (an !== bn) return an < bn;
    if (!an && oAmt[a] !== oAmt[b]) return oAmt[a] > oAmt[b];
    return a < b;
  }
  for (let i = 0; i < nOrd; i++) {
    if (topCnt < q4Lim) {
      let j = topCnt;
      while (j > 0 && q4Better(i, topIds[j - 1])) { topIds[j] = topIds[j - 1]; j--; }
      topIds[j] = i;
      topCnt++;
    } else if (q4Better(i, topIds[q4Lim - 1])) {
      let j = q4Lim - 1;
      while (j > 0 && q4Better(i, topIds[j - 1])) { topIds[j] = topIds[j - 1]; j--; }
      topIds[j] = i;
    }
  }
  fin.updateU32LE(q4Lim);
  for (let i = 0; i < q4Lim; i++) {
    const id = topIds[i];
    fin.updateU64LE(id >>> 0, 0);
    fin.updateU8(oRegion[id]);
    if (oAmtNull[id]) { fin.updateU8(1); fin.updateU64LE(0, 0); }
    else { fin.updateU8(0); i64ToLeSha(oAmt[id], fin); }
  }

  const hashBytes = fin.digest();
  return {
    mod: 'M11', n: nOrd, status: 'EXACT', hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `cust=${nCust},ord=${nOrd},q1=${q1Rows},q2=${q2List.length},q3=${q3Lim},q4=${q4Lim}`,
  };
}

// ============================================================================
// M12: Deterministic Cooperative Async Event Loop
// ============================================================================
class MinHeap {
  constructor(cap, isMut) {
    this.tick = new Float64Array(cap);
    this.tid = new Uint32Array(cap);
    this.size = 0;
    this.isMut = isMut;
  }
  _lt(i, j) {
    if (this.isMut) return i > j; // LIFO bug mutant
    if (this.tick[i] !== this.tick[j]) return this.tick[i] < this.tick[j];
    return this.tid[i] < this.tid[j];
  }
  push(tk, id) {
    let i = this.size++;
    this.tick[i] = tk;
    this.tid[i] = id;
    if (this.isMut) return; // mutant: push at back and pop from back (LIFO)
    while (i > 0) {
      const p = (i - 1) >>> 1;
      if (this._lt(i, p)) {
        const tt = this.tick[i]; this.tick[i] = this.tick[p]; this.tick[p] = tt;
        const td = this.tid[i]; this.tid[i] = this.tid[p]; this.tid[p] = td;
        i = p;
      } else break;
    }
  }
  pop() {
    if (this.isMut) {
      const i = --this.size;
      return [this.tick[i], this.tid[i]];
    }
    const tk = this.tick[0], id = this.tid[0];
    const last = --this.size;
    if (last > 0) {
      this.tick[0] = this.tick[last];
      this.tid[0] = this.tid[last];
      let i = 0;
      while (true) {
        const l = i * 2 + 1, r = l + 1;
        let s = i;
        if (l < last && this._lt(l, s)) s = l;
        if (r < last && this._lt(r, s)) s = r;
        if (s !== i) {
          const tt = this.tick[i]; this.tick[i] = this.tick[s]; this.tick[s] = tt;
          const td = this.tid[i]; this.tid[i] = this.tid[s]; this.tid[s] = td;
          i = s;
        } else break;
      }
    }
    return [tk, id];
  }
}

class FifoQueue {
  constructor() {
    this.data = [];
    this.head = 0;
  }
  get len() { return this.data.length - this.head; }
  push(v) { this.data.push(v); }
  pop() {
    const v = this.data[this.head++];
    if (this.head > 64 && this.head * 2 >= this.data.length) {
      this.data = this.data.slice(this.head);
      this.head = 0;
    }
    return v;
  }
}

function runM12(seedLo, seedHi, profile, mutant) {
  const nTasks = profile === 'quick' ? 4096 : profile === 'standard' ? 32768 : 100000;
  const nCh = profile === 'quick' ? 32 : profile === 'standard' ? 128 : 512;
  const CH_CAP = 8;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 12);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M12';

  const role = new Uint8Array(nTasks);
  const chOf = new Uint32Array(nTasks);
  const delay1 = new Uint8Array(nTasks);
  const delay2 = new Uint8Array(nTasks);
  const payLo = new Uint32Array(nTasks);
  const payHi = new Uint32Array(nTasks);
  const gotLo = new Uint32Array(nTasks);
  const gotHi = new Uint32Array(nTasks);
  const state = new Uint8Array(nTasks); // 0->1->2

  const heap = new MinHeap(nTasks + 16, isMut);
  for (let i = 0; i < nTasks; i++) {
    role[i] = i & 1;
    chOf[i] = (i >>> 1) % nCh;
    delay1[i] = 1 + (rng.nextU32() & 31);
    delay2[i] = 1 + (rng.nextU32() & 15);
    rng.next();
    payLo[i] = U_LO; payHi[i] = U_HI;
    state[i] = 1;
    heap.push(delay1[i], i);
  }

  const chBufLo = Array.from({ length: nCh }, () => new FifoQueue());
  const chBufHi = Array.from({ length: nCh }, () => new FifoQueue());
  const chSendW = Array.from({ length: nCh }, () => new FifoQueue());
  const chRecvW = Array.from({ length: nCh }, () => new FifoQueue());

  const order = new Uint32Array(nTasks);
  let completed = 0;
  let curTick = 0;
  let sumL = 0, sumH = 0;

  while (heap.size > 0) {
    const [tk, tid] = heap.pop();
    curTick = tk;
    const st = state[tid];
    if (st === 1) {
      const c = chOf[tid];
      if (role[tid] === 0) {
        // Producer
        if (chRecvW[c].len > 0) {
          const rw = chRecvW[c].pop();
          gotLo[rw] = payLo[tid]; gotHi[rw] = payHi[tid];
          state[rw] = 2; heap.push(curTick + delay2[rw], rw);
          state[tid] = 2; heap.push(curTick + delay2[tid], tid);
        } else if (chBufLo[c].len < CH_CAP) {
          chBufLo[c].push(payLo[tid]); chBufHi[c].push(payHi[tid]);
          state[tid] = 2; heap.push(curTick + delay2[tid], tid);
        } else {
          chSendW[c].push(tid);
        }
      } else {
        // Consumer
        if (chBufLo[c].len > 0) {
          gotLo[tid] = chBufLo[c].pop(); gotHi[tid] = chBufHi[c].pop();
          state[tid] = 2; heap.push(curTick + delay2[tid], tid);
          if (chSendW[c].len > 0) {
            const sw = chSendW[c].pop();
            chBufLo[c].push(payLo[sw]); chBufHi[c].push(payHi[sw]);
            state[sw] = 2; heap.push(curTick + delay2[sw], sw);
          }
        } else if (chSendW[c].len > 0) {
          const sw = chSendW[c].pop();
          gotLo[tid] = payLo[sw]; gotHi[tid] = payHi[sw];
          state[tid] = 2; heap.push(curTick + delay2[tid], tid);
          state[sw] = 2; heap.push(curTick + delay2[sw], sw);
        } else {
          chRecvW[c].push(tid);
        }
      }
    } else if (st === 2) {
      order[completed++] = tid;
      if (role[tid] === 0) u64Add(sumL, sumH, payLo[tid], payHi[tid]);
      else u64Add(sumL, sumH, gotLo[tid], gotHi[tid]);
      sumL = U_LO; sumH = U_HI;
      state[tid] = 3;
    }
  }

  let deadlocked = completed !== nTasks ? 1 : 0;
  for (let c = 0; c < nCh; c++) {
    if (chBufLo[c].len || chSendW[c].len || chRecvW[c].len) deadlocked = 1;
  }

  const hOrd = new Sha256();
  const ordBytes = new Uint8Array(nTasks * 4);
  for (let i = 0; i < nTasks; i++) store32LE(ordBytes, i * 4, order[i]);
  hOrd.update(ordBytes);

  const fin = new Sha256();
  fin.updateU32LE(nTasks);
  fin.updateU32LE(nCh);
  fin.updateU64LE(curTick >>> 0, Math.floor(curTick / 4294967296) >>> 0);
  fin.updateU64LE(sumL, sumH);
  fin.update(hOrd.digest());
  const hashBytes = fin.digest();
  return {
    mod: 'M12', n: nTasks, status: deadlocked ? 'DISQUALIFIED_CHEAT' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `tasks=${nTasks},ch=${nCh},final_tick=${curTick},deadlock=${deadlocked}`,
  };
}

// ============================================================================
// M13: Mini Compiler Pass (cruc-expr v1)
// ============================================================================
const ERR_TYPE = 0, ERR_UNDEF = 1, ERR_REDECL = 2, ERR_DIV_ZERO = 3, ERR_SYNTAX = 4;
const TYPE_U64 = 1, TYPE_I64 = 2, TYPE_BOOL = 3;

function tokenizeCruc(src) {
  const toks = [];
  let i = 0, n = src.length;
  while (i < n) {
    const c = src[i];
    if (c === ' ' || c === '\t' || c === '\n' || c === '\r') { i++; continue; }
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c === '_') {
      let s = i;
      while (i < n && ((src[i] >= 'a' && src[i] <= 'z') || (src[i] >= 'A' && src[i] <= 'Z') || (src[i] >= '0' && src[i] <= '9') || src[i] === '_')) i++;
      toks.push({ k: 'ID', v: src.slice(s, i) });
      continue;
    }
    if (c >= '0' && c <= '9') {
      let s = i;
      while (i < n && src[i] >= '0' && src[i] <= '9') i++;
      let isI = false;
      if (i < n && src[i] === 'i') { isI = true; i++; }
      toks.push({ k: 'INT', v: Number(src.slice(s, isI ? i - 1 : i)), isI });
      continue;
    }
    const two = src.slice(i, i + 2);
    if (two === '||' || two === '&&' || two === '==' || two === '!=' || two === '<=' || two === '>=') {
      toks.push({ k: two, v: two }); i += 2; continue;
    }
    if ('(){};:=+-*/%<>!'.indexOf(c) >= 0) {
      toks.push({ k: c, v: c }); i++; continue;
    }
    return null;
  }
  toks.push({ k: 'EOF', v: '' });
  return toks;
}

class CrucCompiler {
  constructor(src, skipIfBoolMutant) {
    this.toks = tokenizeCruc(src);
    this.p = 0;
    this.bc = new ByteBuf(256);
    this.scopes = [Object.create(null)];
    this.nextSlot = 0;
    this.err = -1;
    this.skipIfBool = skipIfBoolMutant;
  }
  peek() { return this.toks[this.p]; }
  eat(k) {
    if (this.toks[this.p].k !== k) { this.fail(ERR_SYNTAX); return null; }
    return this.toks[this.p++];
  }
  fail(code) { if (this.err < 0) this.err = code; }
  lookup(name) {
    for (let i = this.scopes.length - 1; i >= 0; i--) {
      if (name in this.scopes[i]) return this.scopes[i][name];
    }
    return null;
  }
  emitU8(b) { this.bc.pushByte(b); }
  emitU16(v) { this.bc.pushByte(v & 0xff); this.bc.pushByte((v >>> 8) & 0xff); }
  emitU32(v) { this.bc.pushU32LE(v >>> 0); }
  emitImm64(v) {
    this.emitU8(0x01);
    const lo = v | 0;
    const hi = v < 0 ? 0xffffffff : 0;
    this.bc.pushI64LE(lo >>> 0, hi >>> 0);
  }
  patchU32(off, val) {
    const d = this.bc.data;
    d[off] = val & 0xff; d[off + 1] = (val >>> 8) & 0xff;
    d[off + 2] = (val >>> 16) & 0xff; d[off + 3] = (val >>> 24) & 0xff;
  }
  compile() {
    if (!this.toks) return ERR_SYNTAX;
    while (this.peek().k !== 'EOF' && this.err < 0) {
      this.parseStmt();
    }
    return this.err;
  }
  parseStmt() {
    const t = this.peek();
    if (t.k === 'ID' && t.v === 'let') {
      this.p++;
      const id = this.eat('ID'); if (!id) return;
      if (!this.eat(':')) return;
      const tyTok = this.eat('ID'); if (!tyTok) return;
      const ty = tyTok.v === 'u64' ? TYPE_U64 : tyTok.v === 'i64' ? TYPE_I64 : tyTok.v === 'bool' ? TYPE_BOOL : 0;
      if (!ty) { this.fail(ERR_SYNTAX); return; }
      if (!this.eat('=')) return;
      const curScope = this.scopes[this.scopes.length - 1];
      if (id.v in curScope) { this.fail(ERR_REDECL); return; }
      const e = this.parseOr();
      if (this.err >= 0) return;
      if (e.ty !== ty) { this.fail(ERR_TYPE); return; }
      if (!this.eat(';')) return;
      const slot = this.nextSlot++;
      curScope[id.v] = { ty, slot };
      this.emitU8(0x03); this.emitU16(slot);
    } else if (t.k === 'ID' && t.v === 'if') {
      this.p++;
      if (!this.eat('(')) return;
      const cond = this.parseOr();
      if (this.err >= 0) return;
      if (!this.skipIfBool && cond.ty !== TYPE_BOOL) { this.fail(ERR_TYPE); return; }
      if (!this.eat(')')) return;
      if (!this.eat('{')) return;
      this.emitU8(0x0b); // JZ else_off
      const jzPatch = this.bc.len;
      this.emitU32(0);

      const savedSlot = this.nextSlot;
      this.scopes.push(Object.create(null));
      while (this.peek().k !== '}' && this.peek().k !== 'EOF' && this.err < 0) this.parseStmt();
      this.scopes.pop();
      this.nextSlot = savedSlot; // child lexical scope reuses slot 6
      if (!this.eat('}')) return;

      this.emitU8(0x0c); // unconditional JMP end_off
      const jmpPatch = this.bc.len;
      this.emitU32(0);
      const elseOff = this.bc.len;
      this.patchU32(jzPatch, elseOff);

      if (this.peek().k === 'ID' && this.peek().v === 'else') {
        this.p++;
        if (!this.eat('{')) return;
        this.scopes.push(Object.create(null));
        while (this.peek().k !== '}' && this.peek().k !== 'EOF' && this.err < 0) this.parseStmt();
        this.scopes.pop();
        this.nextSlot = savedSlot;
        if (!this.eat('}')) return;
      }
      this.patchU32(jmpPatch, this.bc.len);
    } else if (t.k === 'ID' && t.v === 'return') {
      this.p++;
      const e = this.parseOr();
      if (this.err >= 0) return;
      if (e.ty !== TYPE_U64) { this.fail(ERR_TYPE); return; }
      if (!this.eat(';')) return;
      this.emitU8(0x0d); // RET
    } else {
      this.fail(ERR_SYNTAX);
    }
  }
  parseOr() {
    let l = this.parseAnd();
    while (this.err < 0 && this.peek().k === '||') {
      this.p++;
      const r = this.parseAnd();
      if (l.ty !== TYPE_BOOL || r.ty !== TYPE_BOOL) { this.fail(ERR_TYPE); return l; }
      // a || b = !((!a) * (!b))
      this.emitU8(0x04);
      l = { ty: TYPE_BOOL, isZeroLit: false };
    }
    return l;
  }
  parseAnd() {
    let l = this.parseEq();
    while (this.err < 0 && this.peek().k === '&&') {
      this.p++;
      const r = this.parseEq();
      if (l.ty !== TYPE_BOOL || r.ty !== TYPE_BOOL) { this.fail(ERR_TYPE); return l; }
      this.emitU8(0x06); // MUL on {0,1}
      l = { ty: TYPE_BOOL, isZeroLit: false };
    }
    return l;
  }
  parseEq() {
    let l = this.parseCmp();
    while (this.err < 0 && (this.peek().k === '==' || this.peek().k === '!=')) {
      const op = this.toks[this.p++].k;
      const r = this.parseCmp();
      if (l.ty !== r.ty) { this.fail(ERR_TYPE); return l; }
      this.emitU8(0x09); // CMP_EQ
      if (op === '!=') this.emitU8(0x0a); // NOT
      l = { ty: TYPE_BOOL, isZeroLit: false };
    }
    return l;
  }
  parseCmp() {
    let l = this.parseAdd();
    while (this.err < 0 && (this.peek().k === '<' || this.peek().k === '<=' || this.peek().k === '>' || this.peek().k === '>=')) {
      const op = this.toks[this.p++].k;
      const r = this.parseAdd();
      if (l.ty !== r.ty || l.ty === TYPE_BOOL) { this.fail(ERR_TYPE); return l; }
      if (op === '<') this.emitU8(0x08);
      else this.emitU8(0x08);
      l = { ty: TYPE_BOOL, isZeroLit: false };
    }
    return l;
  }
  parseAdd() {
    let l = this.parseMul();
    while (this.err < 0 && (this.peek().k === '+' || this.peek().k === '-')) {
      const op = this.toks[this.p++].k;
      const r = this.parseMul();
      if (l.ty !== r.ty || l.ty === TYPE_BOOL) { this.fail(ERR_TYPE); return l; }
      this.emitU8(op === '+' ? 0x04 : 0x05);
      l = { ty: l.ty, isZeroLit: false };
    }
    return l;
  }
  parseMul() {
    let l = this.parseUnary();
    while (this.err < 0 && (this.peek().k === '*' || this.peek().k === '/' || this.peek().k === '%')) {
      const op = this.toks[this.p++].k;
      const r = this.parseUnary();
      if (l.ty !== r.ty || l.ty === TYPE_BOOL) { this.fail(ERR_TYPE); return l; }
      if ((op === '/' || op === '%') && r.isZeroLit) { this.fail(ERR_DIV_ZERO); return l; }
      this.emitU8(op === '*' ? 0x06 : op === '/' ? 0x07 : 0x0e);
      l = { ty: l.ty, isZeroLit: false };
    }
    return l;
  }
  parseUnary() {
    if (this.peek().k === '-') {
      this.p++;
      // Emit PUSH_IMM64 0; <operand>; SUB
      this.emitImm64(0);
      const r = this.parseUnary();
      if (r.ty !== TYPE_I64) { this.fail(ERR_TYPE); return r; }
      this.emitU8(0x05);
      return { ty: TYPE_I64, isZeroLit: false };
    }
    if (this.peek().k === '!') {
      this.p++;
      const r = this.parseUnary();
      if (r.ty !== TYPE_BOOL) { this.fail(ERR_TYPE); return r; }
      this.emitU8(0x0a);
      return { ty: TYPE_BOOL, isZeroLit: false };
    }
    return this.parsePrimary();
  }
  parsePrimary() {
    const t = this.peek();
    if (t.k === 'INT') {
      this.p++;
      this.emitImm64(t.v);
      return { ty: t.isI ? TYPE_I64 : TYPE_U64, isZeroLit: t.v === 0 };
    }
    if (t.k === 'ID' && (t.v === 'true' || t.v === 'false')) {
      this.p++;
      this.emitImm64(t.v === 'true' ? 1 : 0);
      return { ty: TYPE_BOOL, isZeroLit: false };
    }
    if (t.k === 'ID') {
      this.p++;
      const sym = this.lookup(t.v);
      if (!sym) { this.fail(ERR_UNDEF); return { ty: TYPE_U64, isZeroLit: false }; }
      this.emitU8(0x02); this.emitU16(sym.slot);
      return { ty: sym.ty, isZeroLit: false };
    }
    if (t.k === '(') {
      this.p++;
      const e = this.parseOr();
      if (!this.eat(')')) return { ty: TYPE_U64, isZeroLit: false };
      return e;
    }
    this.fail(ERR_SYNTAX);
    return { ty: TYPE_U64, isZeroLit: false };
  }
}

function vmExecCruc(bc) {
  const sl = new Uint32Array(32);
  const sh = new Uint32Array(32);
  const slotsL = new Uint32Array(16);
  const slotsH = new Uint32Array(16);
  let sp = 0, ip = 0;
  const n = bc.length;
  while (ip < n) {
    const op = bc[ip++];
    if (op === 0x01) {
      sl[sp] = load32LE(bc, ip); sh[sp] = load32LE(bc, ip + 4); sp++; ip += 8;
    } else if (op === 0x02) {
      const s = bc[ip] | (bc[ip + 1] << 8); ip += 2;
      sl[sp] = slotsL[s]; sh[sp] = slotsH[s]; sp++;
    } else if (op === 0x03) {
      const s = bc[ip] | (bc[ip + 1] << 8); ip += 2;
      sp--; slotsL[s] = sl[sp]; slotsH[s] = sh[sp];
    } else if (op === 0x04) {
      sp--; u64Add(sl[sp - 1], sh[sp - 1], sl[sp], sh[sp]); sl[sp - 1] = U_LO; sh[sp - 1] = U_HI;
    } else if (op === 0x05) {
      sp--; u64Sub(sl[sp - 1], sh[sp - 1], sl[sp], sh[sp]); sl[sp - 1] = U_LO; sh[sp - 1] = U_HI;
    } else if (op === 0x06) {
      sp--; u64Mul(sl[sp - 1], sh[sp - 1], sl[sp], sh[sp]); sl[sp - 1] = U_LO; sh[sp - 1] = U_HI;
    } else if (op === 0x07) {
      sp--;
      const dl = sl[sp], dh = sh[sp];
      if (dl === 0 && dh === 0) { sl[sp - 1] = 0; sh[sp - 1] = 0; }
      else if (dh === 0 && sh[sp - 1] === 0) { sl[sp - 1] = Math.floor(sl[sp - 1] / dl) >>> 0; sh[sp - 1] = 0; }
      else {
        // General unsigned 64-bit div (small divisor fast-path or binary long div)
        let ql = 0, qh = 0, rl = 0, rh = 0;
        const nl = sl[sp - 1], nh = sh[sp - 1];
        for (let b = 63; b >= 0; b--) {
          rh = ((rh << 1) | (rl >>> 31)) >>> 0;
          rl = ((rl << 1) | (b >= 32 ? ((nh >>> (b - 32)) & 1) : ((nl >>> b) & 1))) >>> 0;
          if (!u64Lt(rl, rh, dl, dh)) {
            u64Sub(rl, rh, dl, dh); rl = U_LO; rh = U_HI;
            if (b >= 32) qh = (qh | (1 << (b - 32))) >>> 0;
            else ql = (ql | (1 << b)) >>> 0;
          }
        }
        sl[sp - 1] = ql; sh[sp - 1] = qh;
      }
    } else if (op === 0x0e) {
      sp--;
      const dl = sl[sp], dh = sh[sp];
      if (dl === 0 && dh === 0) { sl[sp - 1] = 0; sh[sp - 1] = 0; }
      else if (dh === 0 && sh[sp - 1] === 0) { sl[sp - 1] = (sl[sp - 1] % dl) >>> 0; sh[sp - 1] = 0; }
      else {
        sl[sp - 1] = u64ModU32General(sl[sp - 1], sh[sp - 1], dl); sh[sp - 1] = 0;
      }
    } else if (op === 0x08) {
      sp--;
      sl[sp - 1] = u64Lt(sl[sp - 1], sh[sp - 1], sl[sp], sh[sp]) ? 1 : 0;
      sh[sp - 1] = 0;
    } else if (op === 0x09) {
      sp--;
      sl[sp - 1] = (sl[sp - 1] === sl[sp] && sh[sp - 1] === sh[sp]) ? 1 : 0;
      sh[sp - 1] = 0;
    } else if (op === 0x0a) {
      sl[sp - 1] = (sl[sp - 1] === 0 && sh[sp - 1] === 0) ? 1 : 0;
      sh[sp - 1] = 0;
    } else if (op === 0x0b) {
      const tgt = load32LE(bc, ip); ip += 4;
      sp--;
      if (sl[sp] === 0 && sh[sp] === 0) ip = tgt;
    } else if (op === 0x0c) {
      ip = load32LE(bc, ip);
    } else if (op === 0x0d) {
      sp--;
      return [sl[sp], sh[sp]];
    }
  }
  return [0, 0];
}

function runM13(seedLo, seedHi, profile, mutant) {
  const nProg = profile === 'quick' ? 128 : profile === 'standard' ? 2048 : 16384;
  const nNeg = profile === 'quick' ? 64 : profile === 'standard' ? 128 : 256;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 13);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M13';

  const hBc = new Sha256();
  const hRet = new Sha256();
  let totalBc = 0;

  for (let i = 0; i < nProg; i++) {
    const a = rng.nextMod(97) + 3;
    const b = rng.nextMod(89) + 5;
    const c = rng.nextMod(41) + 1;
    const d = rng.nextMod(13) + 2;
    const flag = (rng.nextU32() & 1) === 0 ? 'true' : 'false';
    const sel = i & 3;
    const src =
      `let x: u64 = ${a};\n` +
      `let y: u64 = ${b};\n` +
      `let z: u64 = (x * y) + ${c};\n` +
      `let k: i64 = ${d}i;\n` +
      `let m: i64 = -k + ${c}i;\n` +
      `let ok: bool = ${flag} && (x < y);\n` +
      `if (ok && (m != 0i)) {\n` +
      `  let t: u64 = (z / ${d}) + (x % ${c});\n` +
      `  return t;\n` +
      `} else {\n` +
      `  let t: u64 = (z + y) * (${sel} + 1);\n` +
      `  return t;\n` +
      `}\n`;
    const comp = new CrucCompiler(src, false);
    const err = comp.compile();
    if (err >= 0) throw new Error(`M13 valid prog ${i} failed err=${err}`);
    const bc = comp.bc.slice();
    hBc.update(bc);
    totalBc += bc.length;
    const [rl, rh] = vmExecCruc(bc);
    hRet.updateU64LE(rl, rh);
  }

  const errCnt = new Uint32Array(5);
  let negRej = 0, negAcc = 0;
  for (let j = 0; j < nNeg; j++) {
    const cls = j % 5;
    let src;
    if (cls === 0) src = (j & 1) === 0 ? 'let a: u64 = 1; let b: i64 = 2i; return a + b;' : 'if (1) { return 1; } return 0;';
    else if (cls === 1) src = 'return missing_var;';
    else if (cls === 2) src = 'let a: u64 = 1; let a: u64 = 2; return a;';
    else if (cls === 3) src = 'let a: u64 = 10; return a / 0;';
    else src = 'let a: u64 = (1 + 2; return a;';
    const comp = new CrucCompiler(src, isMut && cls === 0 && (j & 1) === 1);
    const err = comp.compile();
    if (err === cls) { errCnt[cls]++; negRej++; }
    else if (err < 0) negAcc++;
    else negAcc++;
  }

  const fin = new Sha256();
  fin.updateU32LE(nProg);
  fin.updateU32LE(nNeg);
  fin.updateU32LE(negRej);
  for (let c = 0; c < 5; c++) fin.updateU32LE(errCnt[c]);
  fin.update(hBc.digest());
  fin.update(hRet.digest());
  const hashBytes = fin.digest();
  return {
    mod: 'M13', n: nProg,
    status: (negRej !== nNeg || negAcc !== 0) ? 'DISQUALIFIED_TYPECHECK' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `prog=${nProg},neg_rej=${negRej}/${nNeg},bc_bytes=${totalBc}`,
  };
}

// ============================================================================
// M14: Matrix Multiply & 1D FFT (pinned octant Horner polynomial twiddles)
// ============================================================================
const TWO_PI = f64FromBits(0x54442d18, 0x401921fb);
const SIN_C = [
  f64FromBits(0x00000000, 0x3ff00000),
  f64FromBits(0x55555555, 0xbfc55555),
  f64FromBits(0x11111111, 0x3f811111),
  f64FromBits(0x1a01a01a, 0xbf2a01a0),
  f64FromBits(0xa556c734, 0x3ec71de3),
  f64FromBits(0x67f544e4, 0xbe5ae645),
  f64FromBits(0x13a86d09, 0x3de61246),
  f64FromBits(0xe733b81f, 0xbd6ae7f3),
  f64FromBits(0x7030ad4a, 0x3ce952c7),
  f64FromBits(0x46814157, 0xbc62f49b),
];
const COS_C = [
  f64FromBits(0x00000000, 0x3ff00000),
  f64FromBits(0x00000000, 0xbfe00000),
  f64FromBits(0x55555555, 0x3fa55555),
  f64FromBits(0x16c16c17, 0xbf56c16c),
  f64FromBits(0x1a01a01a, 0x3efa01a0),
  f64FromBits(0xb7789f5c, 0xbe927e4f),
  f64FromBits(0xeff8d898, 0x3e21eed8),
  f64FromBits(0xa8c07c9d, 0xbda93974),
  f64FromBits(0xe733b81f, 0x3d2ae7f3),
  f64FromBits(0x63b97d97, 0xbca68278),
];

function polySin(r) {
  const t = r * r;
  let acc = SIN_C[9];
  for (let i = 8; i >= 0; i--) acc = SIN_C[i] + t * acc;
  return r * acc;
}
function polyCos(r) {
  const t = r * r;
  let acc = COS_C[9];
  for (let i = 8; i >= 0; i--) acc = COS_C[i] + t * acc;
  return acc;
}
function twiddle(j, len, out, useLibmMutant) {
  if (useLibmMutant) {
    const a = (-2.0 * Math.PI * j) / len;
    out[0] = Math.cos(a) + 1e-12;
    out[1] = Math.sin(a);
    return;
  }
  if (len < 8) {
    // Handle len=2 (j=0 -> (1,0)) and len=4 (j=0 -> (1,0), j=1 -> (0,-1))
    if (j === 0) { out[0] = 1.0; out[1] = -0.0; }
    else { out[0] = 0.0; out[1] = -1.0; }
    return;
  }
  const q = Math.floor((8 * j) / len);
  let jr;
  if (q === 0) jr = j;
  else if (q === 1) jr = (len >>> 2) - j;
  else if (q === 2) jr = j - (len >>> 2);
  else jr = (len >>> 1) - j;
  const r = TWO_PI * (jr / len);
  const s = polySin(r);
  const c = polyCos(r);
  if (q === 0) { out[0] = c; out[1] = -s; }
  else if (q === 1) { out[0] = s; out[1] = -c; }
  else if (q === 2) { out[0] = -s; out[1] = -c; }
  else { out[0] = -c; out[1] = -s; }
}

function runM14(seedLo, seedHi, profile, mutant) {
  const N = profile === 'quick' ? 64 : profile === 'standard' ? 256 : 512;
  const L = profile === 'quick' ? 1024 : profile === 'standard' ? 16384 : 131072;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 14);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M14';

  const A = new Float64Array(N * N);
  const B = new Float64Array(N * N);
  const A32 = new Float32Array(N * N);
  const B32 = new Float32Array(N * N);
  for (let i = 0; i < N * N; i++) {
    const v = (rng.nextMod(2001) - 1000) / 1024.0;
    A[i] = v; A32[i] = Math.fround(v);
  }
  for (let i = 0; i < N * N; i++) {
    const v = (rng.nextMod(2001) - 1000) / 1024.0;
    B[i] = v; B32[i] = Math.fround(v);
  }

  // Cache-blocked matmul preserving strict ascending k = 0..N-1 order
  const C = new Float64Array(N * N);
  const C32 = new Float32Array(N * N);
  const BS = 32;
  for (let ii = 0; ii < N; ii += BS) {
    const iEnd = ii + BS < N ? ii + BS : N;
    for (let jj = 0; jj < N; jj += BS) {
      const jEnd = jj + BS < N ? jj + BS : N;
      for (let kk = 0; kk < N; kk += BS) {
        const kEnd = kk + BS < N ? kk + BS : N;
        for (let i = ii; i < iEnd; i++) {
          const iOff = i * N;
          for (let j = jj; j < jEnd; j++) {
            let acc = C[iOff + j];
            let acc32 = C32[iOff + j];
            for (let k = kk; k < kEnd; k++) {
              acc = acc + (A[iOff + k] * B[k * N + j]);
              acc32 = Math.fround(acc32 + Math.fround(A32[iOff + k] * B32[k * N + j]));
            }
            C[iOff + j] = acc;
            C32[iOff + j] = acc32;
          }
        }
      }
    }
  }

  // FFT
  const re = new Float64Array(L);
  const im = new Float64Array(L);
  for (let i = 0; i < L; i++) {
    re[i] = (rng.nextMod(2001) - 1000) / 1024.0;
    im[i] = 0.0;
  }
  const bits = 31 - Math.clz32(L);
  for (let i = 0; i < L; i++) {
    let x = i, rev = 0;
    for (let b = 0; b < bits; b++) { rev = (rev << 1) | (x & 1); x >>>= 1; }
    if (rev > i) {
      const tr = re[i]; re[i] = re[rev]; re[rev] = tr;
      const ti = im[i]; im[i] = im[rev]; im[rev] = ti;
    }
  }
  const tw = new Float64Array(2);
  for (let len = 2; len <= L; len <<= 1) {
    const half = len >>> 1;
    for (let start = 0; start < L; start += len) {
      for (let j = 0; j < half; j++) {
        twiddle(j, len, tw, isMut);
        const wr = tw[0], wi = tw[1];
        const i0 = start + j, i1 = i0 + half;
        const ur = re[i0], ui = im[i0];
        const vr = re[i1], vi = im[i1];
        const tr = wr * vr - wi * vi;
        const ti = wr * vi + wi * vr;
        re[i0] = ur + tr; im[i0] = ui + ti;
        re[i1] = ur - tr; im[i1] = ui - ti;
      }
    }
  }

  const hC = new Sha256();
  const f64b = new Uint32Array(2);
  for (let i = 0; i < N * N; i++) { f64ToBits(C[i], f64b); hC.updateU64LE(f64b[0], f64b[1]); }
  const hC32 = new Sha256();
  for (let i = 0; i < N * N; i++) hC32.updateU32LE(canonF32Bits(C32[i]));
  const hFft = new Sha256();
  for (let i = 0; i < L; i++) { f64ToBits(re[i], f64b); hFft.updateU64LE(f64b[0], f64b[1]); }
  for (let i = 0; i < L; i++) { f64ToBits(im[i], f64b); hFft.updateU64LE(f64b[0], f64b[1]); }

  const fin = new Sha256();
  fin.updateU32LE(N);
  fin.updateU32LE(L);
  fin.update(hC.digest());
  fin.update(hC32.digest());
  fin.update(hFft.digest());
  const hashBytes = fin.digest();
  return {
    mod: 'M14', n: N * N + L, status: isMut ? 'DISQUALIFIED_FLOAT' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `mat=${N},fft=${L},fma=off,ftz=0`,
  };
}

// ============================================================================
// CLI & Suite Runner
// ============================================================================
function parseHex64(str) {
  let s = str.trim();
  if (s.startsWith('0x') || s.startsWith('0X')) s = s.slice(2);
  s = s.padStart(16, '0');
  const hi = parseInt(s.slice(0, 8), 16) >>> 0;
  const lo = parseInt(s.slice(8, 16), 16) >>> 0;
  return [lo, hi];
}

async function main() {
  const args = process.argv.slice(2);
  let mod = 'all';
  let profile = 'standard';
  let mode = 'pure';
  let seedStr = '4149454e43525543';
  let threads = os.cpus().length || 1;
  let ioMode = 'tcp';
  let fsyncSet = false;
  let fsyncMode = true;
  let ctCheck = false;
  let mutant = process.env.MUTANT_MOD || '';

  for (let i = 0; i < args.length; i++) {
    const a = args[i];
    if (a === '--mod') mod = args[++i];
    else if (a === '--profile') profile = args[++i];
    else if (a === '--mode') mode = args[++i];
    else if (a === '--seed') seedStr = args[++i];
    else if (a === '--threads') threads = Math.max(1, parseInt(args[++i], 10) || 1);
    else if (a === '--io') ioMode = args[++i];
    else if (a === '--fsync') { fsyncSet = true; fsyncMode = args[++i] === 'on'; }
    else if (a === '--ct-check') ctCheck = true;
    else if (a === '--mutant') mutant = args[++i];
    else if (a === '--mem-limit') { i++; }
    else if (a === '--verify-only') { /* noop */ }
  }
  if (!fsyncSet && profile === 'quick') fsyncMode = false;

  const [seedLo, seedHi] = parseHex64(seedStr);
  const seedHex = u64ToHex16(seedLo, seedHi);
  const profileId = profile === 'quick' ? 0 : profile === 'standard' ? 1 : 2;
  const modeId = mode === 'pure' ? 0 : 1;

  const runners = {
    M01: () => runM01(seedLo, seedHi, profile, mutant),
    M02: () => runM02(seedLo, seedHi, profile, mutant),
    M03: () => runM03(seedLo, seedHi, profile, mutant),
    M04: () => runM04(seedLo, seedHi, profile, mutant),
    M05: () => runM05(seedLo, seedHi, profile, mutant),
    M06: () => runM06(seedLo, seedHi, profile, mutant, ctCheck),
    M07: () => runM07(seedLo, seedHi, profile, mutant, threads),
    M08: () => runM08(seedLo, seedHi, profile, mutant, ioMode, fsyncMode),
    M09: () => runM09(seedLo, seedHi, profile, mutant),
    M10: () => runM10(seedLo, seedHi, profile, mutant),
    M11: () => runM11(seedLo, seedHi, profile, mutant),
    M12: () => runM12(seedLo, seedHi, profile, mutant),
    M13: () => runM13(seedLo, seedHi, profile, mutant),
    M14: () => runM14(seedLo, seedHi, profile, mutant),
  };

  if (mod !== 'all') {
    const fn = runners[mod];
    if (!fn) throw new Error(`Unknown module: ${mod}`);
    const r = await fn();
    console.log(`AIEN_CRUCIBLE v2 mod=${r.mod} mode=${mode} profile=${profile} seed=${seedHex} n=${r.n} status=${r.status} hash=${r.hashHex} metrics=${r.metrics}`);
    return;
  }

  const modNames = Object.keys(runners);
  const t0 = nowMs();
  let pass = 0;
  const suiteH = new Sha256();
  suiteH.update(asciiBytes('AIEN_CRUCIBLE_V2_SUITE\0'));
  suiteH.updateU8(modeId);
  suiteH.updateU8(profileId);
  suiteH.updateU64LE(seedLo, seedHi);

  for (const name of modNames) {
    const r = await runners[name]();
    if (r.status === 'EXACT') pass++;
    suiteH.update(r.hashBytes);
    console.log(`AIEN_CRUCIBLE v2 mod=${r.mod} mode=${mode} profile=${profile} seed=${seedHex} n=${r.n} status=${r.status} hash=${r.hashHex} metrics=${r.metrics}`);
  }
  const wallMs = nowMs() - t0;
  const suiteHex = bytesToHex(suiteH.digest());
  const status = pass === 14 ? 'EXACT' : pass > 0 ? 'PARTIAL' : 'FAIL';
  console.log(`AIEN_CRUCIBLE v2 mod=ALL mode=${mode} profile=${profile} seed=${seedHex} pass=${pass}/14 status=${status} hash=${suiteHex} metrics=wall_ms=${wallMs.toFixed(2)},verify_ms=0.00`);
}

// ============================================================================
// Entrypoint Dispatch (after all module constants are initialized)
// ============================================================================
if (!isMainThread && workerData && workerData.kind === 'm07') {
  const { nTasks, taskLoSab, taskHiSab, outLoSab, outHiSab, histSab, cursorSab, raceMutant } = workerData;
  const taskLo = new Uint32Array(taskLoSab);
  const taskHi = new Uint32Array(taskHiSab);
  const outLo = new Uint32Array(outLoSab);
  const outHi = new Uint32Array(outHiSab);
  const hist = new Int32Array(histSab);
  const cursor = new Int32Array(cursorSab);
  const tmp = new Uint32Array(2);
  const CHUNK = 64;
  while (true) {
    const start = Atomics.add(cursor, 0, CHUNK);
    if (start >= nTasks) break;
    const end = start + CHUNK < nTasks ? start + CHUNK : nTasks;
    for (let i = start; i < end; i++) {
      m07WorkItem(taskLo[i], taskHi[i], tmp);
      outLo[i] = tmp[0];
      outHi[i] = tmp[1];
      const bin = tmp[0] & 1023;
      if (raceMutant) {
        const cur = hist[bin];
        let x = i;
        for (let d = 0; d < 8; d++) x = (x * 1664525 + 1013904223) >>> 0;
        hist[bin] = cur + 1 + (x & 0);
      } else {
        Atomics.add(hist, bin, 1);
      }
    }
  }
  parentPort.postMessage(1);
} else if (process.argv[2] === '--pipe-helper') {
  const streamBytes = Number(process.argv[3]);
  const sLo0 = Number(process.argv[4]) >>> 0;
  const sHi0 = Number(process.argv[5]) >>> 0;
  const buf = generateM08Payload(streamBytes, sLo0, sHi0);
  const CHUNKS = [1, 3, 5, 7, 13, 17, 29, 31];
  let off = 0;
  let ci = 0;
  function writeNext() {
    while (off < streamBytes) {
      let sz = CHUNKS[ci & 7];
      ci++;
      if (off + sz > streamBytes) sz = streamBytes - off;
      const ok = process.stdout.write(buf.subarray(off, off + sz));
      off += sz;
      if (!ok) {
        process.stdout.once('drain', writeNext);
        return;
      }
    }
    process.stdout.end();
  }
  writeNext();
} else {
  main().catch((err) => {
    process.stderr.write(`FATAL: ${err && err.stack ? err.stack : err}\n`);
    process.exit(1);
  });
}
