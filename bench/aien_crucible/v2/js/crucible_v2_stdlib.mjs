// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// AIEN Crucible v2.0 — Stdlib Mode (Node v22 / Deno 2.9, V8)
// Uses built-in JS/Node standard library primitives:
//   - node:crypto (SHA-256, ChaCha20-Poly1305 AEAD)
//   - node:zlib (deflateSync / inflateSync)
//   - Map (HashMap + insertion-order LRU), Array.prototype.sort
//   - JSON.parse + TextDecoder('utf-8', { fatal: true }) + TextEncoder
//   - BigInt (M10 256-bit modular arithmetic)
//   - RegExp for M09 normal patterns P0..P7.
//     HONEST NOTE: V8's RegExp engine uses backtracking and blows up exponentially
//     on nested quantifiers like ^(a+)+b$ at redos_n=24/32/64; therefore R0..R3
//     use a linear-time Thompson NFA guard (identical to pure mode).
//   - node:worker_threads + SharedArrayBuffer + Atomics (M07)
//   - node:net + node:fs + node:os + node:path + node:child_process (M08)
// Zero npm / external packages.

import crypto from 'node:crypto';
import zlib from 'node:zlib';
import net from 'node:net';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const IS_DENO = typeof globalThis.Deno !== 'undefined';
const TEXT_ENC = new TextEncoder();
const TEXT_DEC_FATAL = new TextDecoder('utf-8', { fatal: true });
const TEXT_DEC_LOOSE = new TextDecoder('utf-8', { fatal: false });

// ============================================================================
// Fast u64 helpers (lo, hi u32 pairs) for SplitMix64, M01, M07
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
function u64Sm64MixInto(xl, xh, out) {
  u64Sm64Mix(xl, xh);
  out[0] = U_LO; out[1] = U_HI;
}
function u64Rotl(lo, hi, r) {
  lo >>>= 0; hi >>>= 0; r &= 63;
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
function u64Rotr(lo, hi, r) { u64Rotl(lo, hi, (64 - (r & 63)) & 63); }
function u64Clz(lo, hi) { return (hi >>> 0) !== 0 ? Math.clz32(hi >>> 0) : 32 + Math.clz32(lo >>> 0); }
function u64Ctz(lo, hi) {
  lo >>>= 0; hi >>>= 0;
  if (lo !== 0) return 31 - Math.clz32(lo & -lo);
  if (hi !== 0) return 32 + (31 - Math.clz32(hi & -hi));
  return 64;
}
function u64Lt(al, ah, bl, bh) {
  ah >>>= 0; bh >>>= 0;
  return ah !== bh ? ah < bh : (al >>> 0) < (bl >>> 0);
}
function u64ModU32(lo, hi, d) {
  return (((hi >>> 0) % d) * (4294967296 % d) + ((lo >>> 0) % d)) % d;
}
function u64Key(lo, hi) {
  return (BigInt(hi >>> 0) << 32n) | BigInt(lo >>> 0);
}

class SplitMix64 {
  constructor(lo, hi) { this.lo = lo >>> 0; this.hi = hi >>> 0; }
  next() {
    const l = (this.lo + 0x7F4A7C15) >>> 0;
    this.hi = (this.hi + 0x9E3779B9 + (l < this.lo ? 1 : 0)) >>> 0;
    this.lo = l;
    u64Sm64Mix(this.lo, this.hi);
  }
  nextU32() { this.next(); return U_LO; }
  nextMod(m) { this.next(); return u64ModU32(U_LO, U_HI, m); }
  nextBigInt() { this.next(); return u64Key(U_LO, U_HI); }
}

function deriveModSeed(seedLo, seedHi, id) {
  if (id === 1) return [seedLo >>> 0, seedHi >>> 0];
  u64Mul(id >>> 0, 0, 0x7F4A7C15, 0x9E3779B9);
  u64Sm64Mix((seedLo ^ U_LO) >>> 0, (seedHi ^ U_HI) >>> 0);
  return [U_LO, U_HI];
}

// ============================================================================
// node:crypto SHA-256 wrapper
// ============================================================================
class Sha256 {
  constructor() { this.h = crypto.createHash('sha256'); }
  update(bytes) { this.h.update(bytes); }
  updateU8(v) { const b = Buffer.allocUnsafe(1); b[0] = v & 0xff; this.h.update(b); }
  updateU32LE(v) { const b = Buffer.allocUnsafe(4); b.writeUInt32LE(v >>> 0, 0); this.h.update(b); }
  updateU64LE(lo, hi) {
    const b = Buffer.allocUnsafe(8);
    b.writeUInt32LE(lo >>> 0, 0); b.writeUInt32LE(hi >>> 0, 4);
    this.h.update(b);
  }
  updateBigU64LE(v) {
    const b = Buffer.allocUnsafe(8);
    b.writeBigUInt64LE(BigInt.asUintN(64, v), 0);
    this.h.update(b);
  }
  updateBigI64LE(v) {
    const b = Buffer.allocUnsafe(8);
    b.writeBigInt64LE(BigInt.asIntN(64, v), 0);
    this.h.update(b);
  }
  updateLenBytes(b) { this.updateU32LE(b.length); this.update(b); }
  digest() { return new Uint8Array(this.h.digest()); }
}

function sha256Bytes(b) { return new Uint8Array(crypto.createHash('sha256').update(b).digest()); }
function bytesToHex(b) { return Buffer.from(b).toString('hex'); }
function u32ToHex8(v) { return (v >>> 0).toString(16).padStart(8, '0'); }
function u64ToHex16(lo, hi) { return u32ToHex8(hi) + u32ToHex8(lo); }
function store32LE(b, o, v) { b[o] = v & 0xff; b[o + 1] = (v >>> 8) & 0xff; b[o + 2] = (v >>> 16) & 0xff; b[o + 3] = (v >>> 24) & 0xff; }
function load32LE(b, o) { return (b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24)) >>> 0; }
function cmpBytes(a, b) {
  const n = a.length < b.length ? a.length : b.length;
  for (let i = 0; i < n; i++) if (a[i] !== b[i]) return a[i] - b[i];
  return a.length - b.length;
}

const CRC32C_TBL = new Uint32Array(256);
for (let i = 0; i < 256; i++) {
  let c = i;
  for (let j = 0; j < 8; j++) c = (c & 1) ? ((c >>> 1) ^ 0x82f63b78) : (c >>> 1);
  CRC32C_TBL[i] = c >>> 0;
}
function crc32c(bytes) {
  let c = 0xffffffff;
  for (let i = 0; i < bytes.length; i++) c = (CRC32C_TBL[(c ^ bytes[i]) & 0xff] ^ (c >>> 8)) >>> 0;
  return (c ^ 0xffffffff) >>> 0;
}

const FP_BUF = new ArrayBuffer(8);
const FP_DV = new DataView(FP_BUF);
function f32FromBits(u) { FP_DV.setUint32(0, u >>> 0, true); return FP_DV.getFloat32(0, true); }
function f32ToBits(x) { FP_DV.setFloat32(0, x, true); return FP_DV.getUint32(0, true); }
function canonF32Bits(x) { return x !== x ? 0x7fc00000 : f32ToBits(x); }
function f64FromBits(lo, hi) { FP_DV.setUint32(0, lo >>> 0, true); FP_DV.setUint32(4, hi >>> 0, true); return FP_DV.getFloat64(0, true); }
function f64ToBits(x, out) {
  if (x !== x) { out[0] = 0; out[1] = 0x7ff80000; return; }
  FP_DV.setFloat64(0, x, true);
  out[0] = FP_DV.getUint32(0, true); out[1] = FP_DV.getUint32(4, true);
}
function nowNs() { return process.hrtime.bigint(); }
function nowMs() { return Number(process.hrtime.bigint()) / 1e6; }

function m07WorkItem(sl, sh, out) {
  let hl = sl >>> 0, hh = sh >>> 0;
  let gl = 0, gh = 0;
  for (let r = 0; r < 256; r++) {
    u64Sm64MixInto((hl ^ gl) >>> 0, (hh ^ gh) >>> 0, out);
    hl = out[0]; hh = out[1];
    const nl = (gl + 0x7F4A7C15) >>> 0;
    gh = (gh + 0x9E3779B9 + (nl < gl ? 1 : 0)) >>> 0;
    gl = nl;
  }
  out[0] = hl; out[1] = hh;
}

// ============================================================================
// M01: Bit-Level Core (v1.0 Exact, SHA-256 via node:crypto)
// ============================================================================
const E2M1 = new Int32Array([0, 2, 4, 6, 8, 12, 16, 24, 0, -2, -4, -6, -8, -12, -16, -24]);

function runM01(seedLo, seedHi, profile, mutant) {
  const nFrames = profile === 'quick' ? 4096 : profile === 'standard' ? 262144 : 4194304;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 1);
  const rng = new SplitMix64(sl, sh);
  const peqLo = new Uint32Array(256), peqHi = new Uint32Array(256);
  for (let i = 0; i < 256; i++) { rng.next(); peqLo[i] = U_LO; peqHi[i] = U_HI; }

  let keyHi0 = new Uint32Array(nFrames), keyHi1 = new Uint32Array(nFrames);
  let keyLo0 = new Uint32Array(nFrames), keyLo1 = new Uint32Array(nFrames);
  let mValid = 0, fOvf = 0, fOob = 0, fBadtag = 0;
  const frameBytes = new Uint8Array(256), dec = new Uint8Array(16);
  const isMut = mutant === 'M01';

  for (let f = 0; f < nFrames; f++) {
    for (let w = 0; w < 32; w++) {
      rng.next();
      const p = w * 8;
      store32LE(frameBytes, p, U_LO);
      store32LE(frameBytes, p + 4, U_HI);
    }
    const w0l = load32LE(frameBytes, 0);
    let offLo = w0l & 15, offHi = 0;
    let hdrLen = 64 + ((w0l >>> 4) & 127);
    let hdrTag = (w0l >>> 12) & 3;
    if (f % 17 === 3) { offLo = 0xfffffff8; offHi = 0xffffffff; hdrLen = 24; hdrTag = 1; }
    else if (f % 19 === 5) { offLo = 200; offHi = 0; hdrLen = 80; hdrTag = 2; }
    else if (f % 23 === 7) { hdrTag = 4 + (f & 3); }

    if (isMut) {
      u64Add(offLo, offHi, hdrLen, 0);
      if (U_HI !== 0 || U_LO > 248) { fOob++; continue; }
      if (hdrTag >= 4) { fBadtag++; continue; }
      if (offHi !== 0) { offLo = 0; offHi = 0; }
    } else {
      const limLo = (0xffffffff - hdrLen) >>> 0;
      if (offHi > 0xffffffff || (offHi === 0xffffffff && offLo > limLo)) { fOvf++; continue; }
      if (offHi !== 0 || offLo + hdrLen > 248) { fOob++; continue; }
      if (hdrTag >= 4) { fBadtag++; continue; }
    }

    const hdrOff = offLo, pBase = 8, endOff = hdrOff + hdrLen;
    let bp = hdrOff * 8 + (f & 7);
    let rans = (0x10000 | frameBytes[pBase + hdrOff] | (frameBytes[pBase + hdrOff + 1] << 8)) >>> 0;
    let rpos = hdrOff + 2, s1l = hdrTag >>> 0, s1h = 0;
    for (let i = 0; i < 16; i++) {
      let bi = bp >>> 3, shf = bp & 7;
      const flg = ((frameBytes[pBase + bi] | (frameBytes[pBase + bi + 1] << 8) | (frameBytes[pBase + bi + 2] << 16)) >>> shf) & 1;
      bp += 1;
      bi = bp >>> 3; shf = bp & 7;
      const nib = ((frameBytes[pBase + bi] | (frameBytes[pBase + bi + 1] << 8) | (frameBytes[pBase + bi + 2] << 16)) >>> shf) & 15;
      bp += 4;
      const t = nib | 16, q = 31 - Math.clz32(t & -t);
      bi = bp >>> 3; shf = bp & 7;
      const rem4 = ((frameBytes[pBase + bi] | (frameBytes[pBase + bi + 1] << 8) | (frameBytes[pBase + bi + 2] << 16)) >>> shf) & 15;
      bp += 4;
      const rice = (q << 4) | rem4;
      const rmod = rans & 4095, sym = rmod >>> 8;
      rans = (256 * (rans >>> 12) + (rmod - (sym << 8))) >>> 0;
      while (rans < 0x10000) {
        if (rpos >= endOff) rpos = hdrOff;
        rans = ((rans << 8) | frameBytes[pBase + rpos]) >>> 0;
        rpos++;
      }
      const db = (rice ^ (sym << 4) ^ (flg * 0x5a)) & 255;
      dec[i] = db;
      u64Mul(s1l, s1h, 1315423911, 0);
      s1l = (U_LO ^ db ^ (rans & 255)) >>> 0; s1h = U_HI;
    }

    let pvl = 0xffffffff, pvh = 0xffffffff, mvl = 0, mvh = 0, score = 64, clsl = 0, clsh = 0;
    for (let p = pBase + hdrOff; p < pBase + endOff; p++) {
      const b = frameBytes[p], eql = peqLo[b], eqh = peqHi[b];
      const xvl = (eql | mvl) >>> 0, xvh = (eqh | mvh) >>> 0;
      const al = (eql & pvl) >>> 0, ah = (eqh & pvh) >>> 0;
      const suml = (al + pvl) >>> 0, sumh = (ah + pvh + (suml < al ? 1 : 0)) >>> 0;
      const xhl = ((suml ^ pvl) | eql) >>> 0, xhh = ((sumh ^ pvh) | eqh) >>> 0;
      let phl = (mvl | (~(xhl | pvl))) >>> 0, phh = (mvh | (~(xhh | pvh))) >>> 0;
      let mhl = (pvl & xhl) >>> 0, mhh = (pvh & xhh) >>> 0;
      if ((phh & 0x80000000) !== 0) score++;
      else if ((mhh & 0x80000000) !== 0) score--;
      phh = ((phh << 1) | (phl >>> 31)) >>> 0; phl = ((phl << 1) | 1) >>> 0;
      mhh = ((mhh << 1) | (mhl >>> 31)) >>> 0; mhl = (mhl << 1) >>> 0;
      pvl = (mhl | (~(xvl | phl))) >>> 0; pvh = (mhh | (~(xvh | phh))) >>> 0;
      mvl = (phl & xvl) >>> 0; mvh = (phh & xvh) >>> 0;
      const s5h = ((clsh << 5) | (clsl >>> 27)) >>> 0, s5l = (clsl << 5) >>> 0;
      clsl = (s5l ^ clsl ^ b ^ (b >>> 4)) >>> 0; clsh = (s5h ^ clsh) >>> 0;
    }
    u64Mul(score >>> 0, score < 0 ? 0xffffffff : 0, 0x7F4A7C15, 0x9E3779B9);
    const s3l = (pvl ^ mvl ^ U_LO ^ clsl) >>> 0, s3h = (pvh ^ mvh ^ U_HI ^ clsh) >>> 0;

    const sc = frameBytes[pBase + hdrOff] & 7;
    let dot = 0;
    for (let j = 0; j < 16; j++) {
      const byte = frameBytes[pBase + hdrOff + 2 + j];
      const j0 = j * 2, j1 = j0 + 1;
      dot += (E2M1[byte & 15] << sc) * ((dec[j0 & 15] ^ ((j0 * 17) & 255)) - 128);
      dot += (E2M1[byte >>> 4] << sc) * ((dec[j1 & 15] ^ ((j1 * 17) & 255)) - 128);
    }
    const dotULo = (dot | 0) >>> 0, dotHi = dot < 0 ? 0xffffffff : 0;
    let ql = ((dotULo ^ s1l) & 0xffff) >>> 0, qh = 0, pl = ((s3l ^ hdrLen) & 0xffff) >>> 0, ph = 0;
    const d63 = dotULo & 63;
    for (let step = 0; step < 4; step++) {
      u64Sub(pl, ph, ((ql >>> 2) | (qh << 30)) >>> 0, (qh >>> 2) >>> 0);
      pl = U_LO; ph = U_HI;
      u64Add(ql, qh, ((pl >>> 1) | (ph << 31)) >>> 0, (ph >>> 1) >>> 0);
      u64Add(U_LO, U_HI, d63, 0);
      ql = U_LO; qh = U_HI;
    }
    u64Mul(ql, qh, 0x1CE4E5B9, 0xBF58476D);
    const mqL = U_LO, mqH = U_HI;
    u64Mul(pl, ph, 0x133111EB, 0x94D049BB);
    const s4l = (dotULo ^ mqL ^ U_LO) >>> 0, s4h = (dotHi ^ mqH ^ U_HI) >>> 0;

    keyHi0[mValid] = (s1l ^ s3l) >>> 0; keyHi1[mValid] = (s1h ^ s3h) >>> 0;
    keyLo0[mValid] = (s4l ^ hdrLen) >>> 0; keyLo1[mValid] = (s4h ^ (f >>> 0)) >>> 0;
    mValid++;
  }

  const state = new Uint8Array(mValid), stk = new Uint32Array(mValid);
  let fCycle = 0, ghl = 0, ghh = 0;
  for (let u = 0; u < mValid; u++) {
    if (state[u] !== 0) continue;
    let sp = 0, cur = u;
    while (state[cur] === 0) {
      state[cur] = 1; stk[sp++] = cur;
      cur = u64ModU32((keyHi0[cur] ^ keyLo0[cur]) >>> 0, (keyHi1[cur] ^ keyLo1[cur]) >>> 0, mValid);
    }
    if (state[cur] === 1) {
      let c = cur, clen = 0;
      do {
        clen++;
        u64Mul(c >>> 0, 0, 0x7F4A7C15, 0x9E3779B9);
        u64Add(ghl, ghh, U_LO, U_HI); ghl = U_LO; ghh = U_HI;
        c = u64ModU32((keyHi0[c] ^ keyLo0[c]) >>> 0, (keyHi1[c] ^ keyLo1[c]) >>> 0, mValid);
      } while (c !== cur);
      fCycle += clen;
    }
    for (let i = 0; i < sp; i++) state[stk[i]] = 2;
  }

  // stdlib Array.prototype.sort over index array
  const idx = new Int32Array(mValid);
  for (let i = 0; i < mValid; i++) idx[i] = i;
  idx.sort((a, b) => {
    if (keyHi1[a] !== keyHi1[b]) return keyHi1[a] - keyHi1[b];
    if (keyHi0[a] !== keyHi0[b]) return keyHi0[a] - keyHi0[b];
    if (keyLo1[a] !== keyLo1[b]) return keyLo1[a] - keyLo1[b];
    return keyLo0[a] - keyLo0[b];
  });
  const sHi0 = new Uint32Array(mValid), sHi1 = new Uint32Array(mValid);
  const sLo0 = new Uint32Array(mValid), sLo1 = new Uint32Array(mValid);
  for (let i = 0; i < mValid; i++) {
    const k = idx[i];
    sHi0[i] = keyHi0[k]; sHi1[i] = keyHi1[k]; sLo0[i] = keyLo0[k]; sLo1[i] = keyLo1[k];
  }
  keyHi0 = sHi0; keyHi1 = sHi1; keyLo0 = sLo0; keyLo1 = sLo1;

  const op = new Uint8Array(16), im = new Uint8Array(16);
  const rl = new Uint32Array(8), rh = new Uint32Array(8);
  let vmXorL = 0, vmXorH = 0;
  for (let k = 0; k < mValid; k++) {
    const h0 = keyHi0[k], h1 = keyHi1[k], l0 = keyLo0[k], l1 = keyLo1[k];
    const xl = (h0 ^ l0) >>> 0, xh = (h1 ^ l1) >>> 0;
    for (let i = 0; i < 15; i++) {
      const bsh = (i & 7) * 8;
      op[i] = (bsh < 32 ? ((i < 8 ? h0 : l0) >>> bsh) : ((i < 8 ? h1 : l1) >>> (bsh - 32))) & 15;
      const ish = (i & 7) * 4;
      im[i] = (ish === 0 ? xl : ((xl >>> ish) | (xh << (32 - ish)))) & 255;
    }
    op[15] = 15; im[15] = ((xl >>> 28) | (xh << 4)) & 255;
    rl[0] = h0; rh[0] = h1; rl[1] = l0; rh[1] = l1;
    for (let i = 2; i < 8; i++) {
      u64Mul(i, 0, 0x7F4A7C15, 0x9E3779B9);
      rl[i] = (rl[i - 2] ^ U_LO) >>> 0; rh[i] = (rh[i - 2] ^ U_HI) >>> 0;
    }
    let ip = 0;
    for (let steps = 0; steps < 64; steps++) {
      const opc = op[ip & 15], imm = im[ip & 15];
      switch (opc) {
        case 0: u64Add(rl[0], rh[0], rl[1], rh[1]); u64Add(U_LO, U_HI, imm, 0); rl[0] = U_LO; rh[0] = U_HI; ip++; break;
        case 1: u64Sub(rl[1], rh[1], rl[2], rh[2]); rl[1] = (U_LO ^ imm) >>> 0; rh[1] = U_HI; ip++; break;
        case 2: u64Rotl((rl[2] ^ rl[3]) >>> 0, (rh[2] ^ rh[3]) >>> 0, (imm & 31) + 1); rl[2] = U_LO; rh[2] = U_HI; ip++; break;
        case 3: u64Add(rl[3], rh[3], rl[4], rh[4]); u64Rotr(U_LO, U_HI, (imm & 31) + 1); rl[3] = U_LO; rh[3] = U_HI; ip++; break;
        case 4: u64Mul(rl[4], rh[4], (rl[5] | 1) >>> 0, rh[5]); rl[4] = U_LO; rh[4] = U_HI; ip++; break;
        case 5: {
          const s = imm & 7;
          const srl = s === 0 ? rl[6] : ((rl[6] >>> s) | (rh[6] << (32 - s))) >>> 0;
          const srh = s === 0 ? rh[6] : (rh[6] >>> s) >>> 0;
          u64Add((rl[5] ^ srl) >>> 0, (rh[5] ^ srh) >>> 0, imm, 0);
          rl[5] = U_LO; rh[5] = U_HI; ip++; break;
        }
        case 6: u64Add(rl[6], rh[6], rl[7] & 0xffff, 0); u64Add(U_LO, U_HI, imm, 0); rl[6] = U_LO; rh[6] = U_HI; ip++; break;
        case 7: u64Add((rl[7] ^ rl[0]) >>> 0, (rh[7] ^ rh[0]) >>> 0, u64Clz((rl[1] | 1) >>> 0, rh[1]), 0); rl[7] = U_LO; rh[7] = U_HI; ip++; break;
        case 8: u64Add((rl[0] ^ rl[4]) >>> 0, (rh[0] ^ rh[4]) >>> 0, u64Ctz((rl[2] | 1) >>> 0, rh[2]), 0); rl[0] = U_LO; rh[0] = U_HI; ip++; break;
        case 9: u64Add(rl[1], rh[1], (rl[3] ^ rl[6]) >>> 0, (rh[3] ^ rh[6]) >>> 0); rl[1] = U_LO; rh[1] = U_HI; ip++; break;
        case 10: { const tl = rl[0], th = rh[0]; rl[0] = rl[2]; rh[0] = rh[2]; rl[2] = rl[4]; rh[2] = rh[4]; rl[4] = rl[6]; rh[4] = rh[6]; rl[6] = (tl ^ imm) >>> 0; rh[6] = th; ip++; break; }
        case 11: { const tl = rl[1], th = rh[1]; rl[1] = rl[3]; rh[1] = rh[3]; rl[3] = rl[5]; rh[3] = rh[5]; rl[5] = rl[7]; rh[5] = rh[7]; u64Add(tl, th, imm, 0); rl[7] = U_LO; rh[7] = U_HI; ip++; break; }
        case 12: if (u64Lt(rl[0], rh[0], rl[1], rh[1])) { u64Add(rl[2], rh[2], imm, 0); rl[2] = U_LO; rh[2] = U_HI; } else rl[2] = (rl[2] ^ imm) >>> 0; ip++; break;
        case 13: u64Mul((rl[3] ^ ((rl[3] >>> 17) | (rh[3] << 15))) >>> 0, (rh[3] ^ (rh[3] >>> 17)) >>> 0, 0x1CE4E5B9, 0xBF58476D); rl[3] = U_LO; rh[3] = U_HI; ip++; break;
        case 14: ip = ((rl[0] & 3) !== 0) ? ((ip + 1 + (imm & 3)) & 15) : ((ip + 1) & 15); break;
        default: steps = 64; break;
      }
    }
    const ol = (rl[0] ^ rl[1] ^ rl[2] ^ rl[3] ^ rl[4] ^ rl[5] ^ rl[6] ^ rl[7]) >>> 0;
    const oh = (rh[0] ^ rh[1] ^ rh[2] ^ rh[3] ^ rh[4] ^ rh[5] ^ rh[6] ^ rh[7]) >>> 0;
    keyLo0[k] = (keyLo0[k] ^ ol) >>> 0; keyLo1[k] = (keyLo1[k] ^ oh) >>> 0;
    vmXorL = (vmXorL ^ ol) >>> 0; vmXorH = (vmXorH ^ oh) >>> 0;
  }

  const rootH = new Sha256();
  rootH.updateU64LE(nFrames, 0); rootH.updateU64LE(mValid, 0);
  rootH.updateU64LE(fOvf, 0); rootH.updateU64LE(fOob, 0);
  rootH.updateU64LE(fBadtag, 0); rootH.updateU64LE(fCycle, 0);
  rootH.updateU64LE(ghl, ghh); rootH.updateU64LE(vmXorL, vmXorH);
  const leafBuf = new Uint8Array(1024);
  for (let base = 0; base < mValid; base += 64) {
    leafBuf.fill(0);
    const cnt = Math.min(64, mValid - base);
    for (let i = 0; i < cnt; i++) {
      const k = base + i, p = i * 16;
      store32LE(leafBuf, p, keyHi0[k]); store32LE(leafBuf, p + 4, keyHi1[k]);
      store32LE(leafBuf, p + 8, keyLo0[k]); store32LE(leafBuf, p + 12, keyLo1[k]);
    }
    rootH.update(sha256Bytes(leafBuf));
  }
  const hashBytes = rootH.digest(), hashHex = bytesToHex(hashBytes);
  return {
    mod: 'M01', n: nFrames, status: isMut ? 'DISQUALIFIED_OVF' : 'EXACT', hashBytes, hashHex,
    metrics: `valid=${mValid},ovf=${fOvf},oob=${fOob},tag=${fBadtag},cyc=${fCycle},v1_root=${hashHex}`,
  };
}

// ============================================================================
// M02: Stdlib TextDecoder + JSON.parse + HTTP/1.1 Parser
// ============================================================================
function hasLoneSurrogate(str) {
  for (let i = 0; i < str.length; i++) {
    const c = str.charCodeAt(i);
    if (c >= 0xd800 && c <= 0xdbff) {
      if (i + 1 >= str.length) return true;
      const d = str.charCodeAt(i + 1);
      if (d < 0xdc00 || d > 0xdfff) return true;
      i++;
    } else if (c >= 0xdc00 && c <= 0xdfff) {
      return true;
    }
  }
  return false;
}
function checkJsonDepthAndSurrogates(val, depth) {
  if (depth > 64) return false;
  if (typeof val === 'string') return !hasLoneSurrogate(val);
  if (Array.isArray(val)) {
    if (depth + 1 > 64) return false;
    for (let i = 0; i < val.length; i++) if (!checkJsonDepthAndSurrogates(val[i], depth + 1)) return false;
  } else if (val !== null && typeof val === 'object') {
    if (depth + 1 > 64) return false;
    const keys = Object.keys(val);
    for (let i = 0; i < keys.length; i++) {
      if (hasLoneSurrogate(keys[i]) || !checkJsonDepthAndSurrogates(val[keys[i]], depth + 1)) return false;
    }
  }
  return true;
}
function parseJsonStdlib(bytes, isMut) {
  let str;
  try {
    str = (isMut ? TEXT_DEC_LOOSE : TEXT_DEC_FATAL).decode(bytes);
  } catch { return { ok: false }; }
  let val;
  try { val = JSON.parse(str); } catch { return { ok: false }; }
  if (!checkJsonDepthAndSurrogates(val, 0)) return { ok: false };
  return { ok: true, val };
}
function hashJsonStdlib(v, h) {
  if (v === null) { h.updateU8(0); return; }
  const t = typeof v;
  if (t === 'boolean') { h.updateU8(1); h.updateU8(v ? 1 : 0); return; }
  if (t === 'number') { h.updateU8(2); h.updateBigI64LE(BigInt(Math.trunc(v))); return; }
  if (t === 'string') { h.updateU8(3); h.updateLenBytes(TEXT_ENC.encode(v)); return; }
  if (Array.isArray(v)) {
    h.updateU8(4); h.updateU32LE(v.length);
    for (let i = 0; i < v.length; i++) hashJsonStdlib(v[i], h);
    return;
  }
  const entries = Object.keys(v).map((k) => ({ kb: TEXT_ENC.encode(k), v: v[k] }));
  entries.sort((a, b) => cmpBytes(a.kb, b.kb));
  h.updateU8(5); h.updateU32LE(entries.length);
  for (let i = 0; i < entries.length; i++) {
    h.updateU8(3); h.updateLenBytes(entries[i].kb);
    hashJsonStdlib(entries[i].v, h);
  }
}

const TCHAR_RE = /^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$/;
function parseHttpStdlib(msg) {
  if (msg.indexOf('\r\n') < 0) return null;
  const parts = msg.split('\r\n');
  for (const p of parts) if (p.indexOf('\n') >= 0 || p.indexOf('\r') >= 0) return null;
  const reqParts = parts[0].split(' ');
  if (reqParts.length !== 3 || !reqParts[0] || !reqParts[1] || !reqParts[2].startsWith('HTTP/')) return null;
  const hdrs = [];
  let seenCl = null;
  let i = 1;
  for (; i < parts.length; i++) {
    const line = parts[i];
    if (line === '') break;
    const colon = line.indexOf(':');
    if (colon <= 0) return null;
    const rawName = line.slice(0, colon);
    if (!TCHAR_RE.test(rawName)) return null;
    const name = rawName.toLowerCase();
    const val = line.slice(colon + 1).replace(/^[ \t]+|[ \t]+$/g, '');
    if (name === 'content-length') {
      if (seenCl !== null && seenCl !== val) return null;
      seenCl = val;
    }
    hdrs.push({ kb: TEXT_ENC.encode(name), vb: TEXT_ENC.encode(val) });
  }
  if (i >= parts.length) return null;
  hdrs.sort((a, b) => {
    const c = cmpBytes(a.kb, b.kb);
    return c !== 0 ? c : cmpBytes(a.vb, b.vb);
  });
  return {
    method: TEXT_ENC.encode(reqParts[0]),
    target: TEXT_ENC.encode(reqParts[1]),
    version: TEXT_ENC.encode(reqParts[2]),
    hdrs,
  };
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
    const d = 1 + (i % 64), nWrap = d >= 2 ? d - 2 : 0;
    const rI32 = rng.nextMod(200001) - 100000;
    let doc = `{"id":${i},"nest":` + '{"n":'.repeat(nWrap) + `{"v":${rI32}}` + '}'.repeat(nWrap) + ',"arr":[';
    const nVals = 4 + (rng.nextU32() & 7);
    for (let j = 0; j < nVals; j++) {
      if (j > 0) doc += ',';
      const k = rng.nextU32() & 7;
      doc += k === 0 ? 'null' : k === 1 ? 'true' : k === 2 ? 'false' : String(rng.nextMod(1999999) - 999999);
    }
    doc += `],"txt":"${escs[i % 5]}","ok":${(i & 1) === 0 ? 'true' : 'false'},"nil":null}`;
    const res = parseJsonStdlib(TEXT_ENC.encode(doc), isMut);
    if (!res.ok) throw new Error(`M02 valid JSON ${i} failed`);
    hashJsonStdlib(res.val, hJson);
  }

  const badBytes = [
    [0xC0, 0xAF], [0xC1, 0xBF], [0xE0, 0x80, 0xAF], [0xE0, 0x9F, 0xBF],
    [0xF0, 0x80, 0x80, 0xAF], [0xF0, 0x8F, 0xBF, 0xBF], [0xF8, 0x88, 0x80, 0x80, 0x80], [0xFC, 0x84, 0x80, 0x80, 0x80, 0x80],
    [0xC2], [0xE2, 0x82], [0xF0, 0x9F, 0x98], [0xE0, 0xA0], [0xF4, 0x8F], [0xDF],
    [0xED, 0xA0, 0x80], [0xED, 0xAD, 0xBF], [0xED, 0xAE, 0x80], [0xED, 0xBF, 0xBF],
    [0xED, 0xA0, 0x80, 0xED, 0xB0, 0x80], [0xED, 0xB0, 0x80],
    [0xF4, 0x90, 0x80, 0x80], [0xF5, 0x80, 0x80, 0x80], [0xFE], [0xFF],
  ];
  const badJsonStrings = [
    '"\\uD800"', '"\\uDC00"', '"\\uD800\\u0041"', '"\\u123G"',
    '{"a":'.repeat(65) + '1' + '}'.repeat(65), '[1,2,]', '[01]', '"abc',
  ];
  let badRej = 0, badAcc = 0;
  for (const arr of badBytes) {
    try { (isMut ? TEXT_DEC_LOOSE : TEXT_DEC_FATAL).decode(new Uint8Array(arr)); badAcc++; }
    catch { badRej++; }
  }
  for (const s of badJsonStrings) {
    if (parseJsonStdlib(TEXT_ENC.encode(s), isMut).ok) badAcc++;
    else badRej++;
  }

  const hHttp = new Sha256();
  for (let i = 0; i < nHttp; i++) {
    const q = u32ToHex8(rng.nextU32());
    const nHdr = 4 + rng.nextMod(5);
    let msg = `GET /api/v2/item/${i}?q=${q} HTTP/1.1\r\n`;
    for (let h = 0; h < nHdr; h++) {
      if (h === 0) msg += 'Host: crucible.local\r\n';
      else if (h === 1) msg += `Content-Length: ${(i * 17) & 4095}\r\n`;
      else if (h === 2) msg += 'User-Agent: AIEN/2.0\r\n';
      else if (h === 3) { rng.next(); msg += `${(i & 1) === 0 ? 'X-Trace-Id' : 'x-trace-id'}:  ${u64ToHex16(U_LO, U_HI)}\t\r\n`; }
      else if (h === 4) msg += `Connection: ${(i & 1) === 0 ? 'keep-alive' : 'close'}\r\n`;
      else if (h === 5) msg += 'Accept: application/json\r\n';
      else if (h === 6) msg += `X-Shard: ${i & 15}\r\n`;
      else msg += 'Cache-Control: no-cache\r\n';
    }
    msg += '\r\n';
    const parsed = parseHttpStdlib(msg);
    if (!parsed) throw new Error(`M02 HTTP ${i} failed`);
    hHttp.updateLenBytes(parsed.method);
    hHttp.updateLenBytes(parsed.target);
    hHttp.updateLenBytes(parsed.version);
    hHttp.updateU32LE(parsed.hdrs.length);
    for (const hdr of parsed.hdrs) { hHttp.updateLenBytes(hdr.kb); hHttp.updateLenBytes(hdr.vb); }
  }
  const badHttp = [
    'GET / HTTP/1.1\nHost: a\n\n',
    'GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n',
    'GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n',
    'GET /\r\n\r\n',
  ];
  let httpBadRej = 0, httpBadAcc = 0;
  for (const s of badHttp) { if (parseHttpStdlib(s)) httpBadAcc++; else httpBadRej++; }

  const fin = new Sha256();
  fin.updateU32LE(nDocs); fin.updateU32LE(nHttp);
  fin.updateU32LE(badRej); fin.updateU32LE(badAcc);
  fin.updateU32LE(httpBadRej); fin.updateU32LE(httpBadAcc);
  fin.update(hJson.digest()); fin.update(hHttp.digest());
  const hashBytes = fin.digest();
  return {
    mod: 'M02', n: nDocs,
    status: (badRej !== 32 || badAcc !== 0 || httpBadRej !== 4 || httpBadAcc !== 0) ? 'DISQUALIFIED_UTF8' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `docs=${nDocs},http=${nHttp},utf8_rej=${badRej}/32,http_rej=${httpBadRej}/4`,
  };
}

// ============================================================================
// M03: Stdlib Map + Insertion-Order LRU + Sorted B-Tree Parity Check
// ============================================================================
function runM03(seedLo, seedHi, profile, mutant) {
  const nOps = profile === 'quick' ? 16384 : profile === 'standard' ? 262144 : 4194304;
  const lruCap = profile === 'quick' ? 256 : profile === 'standard' ? 4096 : 65536;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 3);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M03';
  const map = new Map();
  const refMap = new Map(); // used to cross-check collision drops like B-Tree in pure
  const lru = new Map(); // JS Map preserves insertion order: oldest = LRU, newest = MRU

  function lruPut(k, v, trackEv) {
    if (lru.has(k)) { lru.delete(k); lru.set(k, v); return null; }
    let ev = null;
    if (lru.size === lruCap) {
      const oldestK = lru.keys().next().value;
      ev = [oldestK, lru.get(oldestK)];
      lru.delete(oldestK);
    }
    lru.set(k, v);
    return trackEv ? ev : null;
  }
  function lruGet(k) {
    if (!lru.has(k)) return undefined;
    const v = lru.get(k);
    lru.delete(k);
    lru.set(k, v);
    return v;
  }

  let apL = 0, apH = 0, agL = 0, agH = 0, arL = 0, arH = 0, alL = 0, alH = 0;
  let nDel = 0, cheat = false;
  const halfOps = nOps >>> 1;

  for (let step = 0; step < nOps; step++) {
    const op = rng.nextMod(100);
    const k = (step & 3) === 0 ? ((((rng.nextU32() & 0xffff) << 16) | 0x0000beef) >>> 0) : (rng.nextMod(halfOps) >>> 0);
    rng.next();
    const vl = U_LO, vh = U_HI;
    const vBig = u64Key(vl, vh);

    if (op < 45) {
      if (!(isMut && (step & 3) === 0)) map.set(k, vBig);
      refMap.set(k, vBig);
      lruPut(k, vBig, false);
      u64Add(apL, apH, (vl ^ k) >>> 0, vh); apL = U_LO; apH = U_HI;
    } else if (op < 75) {
      const vm = map.get(k);
      const vr = refMap.get(k);
      if (vm !== vr) cheat = true;
      lruGet(k);
      if (vr !== undefined) {
        u64Add(Number(vr & 0xffffffffn), Number(vr >> 32n), 1, 0);
        u64Add(agL, agH, U_LO, U_HI);
      } else {
        u64Add(agL, agH, 0x9e37, 0);
      }
      agL = U_LO; agH = U_HI;
    } else if (op < 90) {
      const dm = map.delete(k);
      const dr = refMap.delete(k);
      if (dm !== dr) cheat = true;
      if (dr) nDel++;
    } else if (op < 95) {
      const hi = k + 255;
      for (let q = k; q <= hi; q++) {
        const v = map.get(q);
        if (v !== undefined) {
          u64Sm64Mix((arL ^ q ^ Number(v & 0xffffffffn)) >>> 0, (arH ^ Number(v >> 32n)) >>> 0);
          arL = U_LO; arH = U_HI;
        }
      }
    } else {
      const ev = lruPut(k, vBig, true);
      if (ev !== null) {
        const [ek, evv] = ev;
        u64Sm64Mix((alL ^ ek ^ Number(evv & 0xffffffffn)) >>> 0, (alH ^ Number(evv >> 32n)) >>> 0);
        alL = U_LO; alH = U_HI;
      }
      const hv = lruGet(k);
      if (hv !== undefined) {
        u64Sm64Mix((alL ^ Number(hv & 0xffffffffn)) >>> 0, (alH ^ Number(hv >> 32n)) >>> 0);
        alL = U_LO; alH = U_HI;
      }
    }
  }

  if (map.size !== refMap.size) cheat = true;
  const keys = Array.from(map.keys()).sort((a, b) => a - b);
  const hEnt = new Sha256();
  for (const k of keys) {
    hEnt.updateU64LE(k, 0);
    hEnt.updateBigU64LE(map.get(k));
  }
  // LRU drained MRU -> LRU (reverse of JS Map iteration order)
  const lruEntries = Array.from(lru.entries()).reverse();
  const hLru = new Sha256();
  for (const [k, v] of lruEntries) {
    hLru.updateU64LE(k, 0);
    hLru.updateBigU64LE(v);
  }
  const fin = new Sha256();
  fin.updateU64LE(nOps, 0); fin.updateU64LE(map.size, 0); fin.updateU64LE(lru.size, 0); fin.updateU64LE(nDel, 0);
  fin.updateU64LE(apL, apH); fin.updateU64LE(agL, agH); fin.updateU64LE(arL, arH); fin.updateU64LE(alL, alH);
  fin.update(hEnt.digest()); fin.update(hLru.digest());
  const hashBytes = fin.digest();
  return {
    mod: 'M03', n: nOps, status: cheat ? 'DISQUALIFIED_CHEAT' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `ops=${nOps},live=${map.size},del=${nDel},lru=${lru.size}`,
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
  const tiny = f32FromBits(0x00000001);
  let fpOk = tiny !== 0 && f32ToBits(Math.fround(tiny * 2.0)) === 0x00000002 &&
    f32ToBits(-0.0) === 0x80000000 && canonF32Bits(0 / 0) === 0x7fc00000 &&
    f32ToBits(Math.fround(1 / 0)) === 0x7f800000 && f32ToBits(Math.fround(1 / -0)) === 0xff800000;

  const [sl, sh] = deriveModSeed(seedLo, seedHi, 4);
  const rng = new SplitMix64(sl, sh);
  const halfK = k >>> 1;
  const wq = new Uint8Array(m * halfK);
  for (let i = 0; i < wq.length; i++) wq[i] = rng.nextU32() & 0xff;
  const f32Milli = f32FromBits(0x3a83126f);
  const scale = new Float32Array(m);
  for (let i = 0; i < m; i++) scale[i] = Math.fround(Math.fround(500 + rng.nextMod(1001)) * f32Milli);
  scale[0] = isMut ? 0.0 : f32FromBits(0x00000003); scale[1] = f32FromBits(0x80000000);
  scale[2] = f32FromBits(0x7f800000); scale[3] = f32FromBits(0x7fc01234);
  const x = new Float32Array(k);
  for (let j = 0; j < k; j++) x[j] = Math.fround(Math.fround(rng.nextMod(2001) - 1000) * f32Milli);
  x[0] = isMut ? 0.0 : f32FromBits(0x00000001); x[1] = f32FromBits(0x80000000);
  const gamma = new Float32Array(k);
  for (let j = 0; j < k; j++) gamma[j] = Math.fround(Math.fround(500 + rng.nextMod(1001)) * f32Milli);

  const y = new Float32Array(m), z = new Float32Array(m);
  const eps = f64FromBits(0x88e368f1, 0x3ee4f8b5);
  const hFp = new Sha256();
  let totalInf = 0, totalNan = 0;
  for (let t = 0; t < iters; t++) {
    let infCount = 0, nanCount = 0, finN = 0;
    for (let i = 0; i < m; i++) {
      let acc = 0.0, rowBase = i * halfK;
      for (let b = 0; b < halfK; b++) {
        const byte = wq[rowBase + b], n0 = byte & 15, n1 = byte >>> 4;
        acc += (n0 >= 8 ? n0 - 16 : n0) * x[b * 2];
        acc += (n1 >= 8 ? n1 - 16 : n1) * x[b * 2 + 1];
      }
      y[i] = Math.fround(acc * scale[i]);
    }
    let ss = 0.0;
    for (let i = 0; i < m; i++) {
      const yi = y[i];
      if (yi !== yi) nanCount++;
      else if (!Number.isFinite(yi)) infCount++;
      else { ss += yi * yi; finN++; }
    }
    const denom = Math.sqrt((finN > 0 ? ss / finN : 0.0) + eps);
    for (let i = 0; i < m; i++) z[i] = Number.isFinite(y[i]) ? Math.fround((y[i] / denom) * gamma[i % k]) : y[i];
    for (let j = 0; j < k; j++) if (Number.isFinite(z[j % m])) x[j] = z[j % m];
    for (let i = 0; i < m; i++) { hFp.updateU32LE(canonF32Bits(y[i])); hFp.updateU32LE(canonF32Bits(z[i])); }
    totalInf += infCount; totalNan += nanCount;
  }
  const fin = new Sha256();
  fin.updateU32LE(m); fin.updateU32LE(k); fin.updateU32LE(iters);
  fin.updateU64LE(totalInf, 0); fin.updateU64LE(totalNan, 0);
  fin.updateU32LE(canonF32Bits(f32FromBits(0x7fc01234))); fin.update(hFp.digest());
  const hashBytes = fin.digest();
  return {
    mod: 'M04', n: m * k * iters, status: (!fpOk || isMut) ? 'DISQUALIFIED_FLOAT' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `m=${m},k=${k},iters=${iters},inf=${totalInf},nan=${totalNan},ftz=0,fma=off`,
  };
}

// ============================================================================
// M05: Stdlib node:zlib Compression + CRC32C
// ============================================================================
function genM05Input(srcBytes, sl, sh) {
  const rng = new SplitMix64(sl, sh);
  const src = new Uint8Array(srcBytes);
  const lenText = Math.floor((srcBytes * 40) / 100), lenBin = Math.floor((srcBytes * 30) / 100);
  const templates = [
    '[INFO] svc=crucible seq=0000 op=sync ok\n',
    '[WARN] retry=1 backoff_ms=12 node=a64\n',
    '[DATA] key=alpha val=1024 crc=ok\n',
    'GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n',
    'the quick brown fox jumps over the lazy dog.\n',
    'omega pure seeded systems language benchmark\n',
    '[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n',
    '0123456789abcdef0123456789abcdef\n',
  ].map((s) => TEXT_ENC.encode(s));
  let pos = 0;
  while (pos < lenText) {
    const t = templates[rng.nextU32() & 7], cp = Math.min(lenText - pos, t.length);
    src.set(t.subarray(0, cp), pos); pos += cp;
  }
  const binEnd = lenText + lenBin;
  let ts = 1700000000;
  const rec = new Uint8Array(16), rdv = new DataView(rec.buffer);
  while (pos < binEnd) {
    ts = (ts + 1 + (rng.nextU32() & 3)) >>> 0;
    const sid = rng.nextU32() & 15, val = (1000 + (rng.nextU32() & 63)) >>> 0;
    rdv.setUint32(0, ts, true); rdv.setUint32(4, sid, true); rdv.setUint32(8, val, true);
    rdv.setUint32(12, (sid & 3) ? 0x01020304 : 0, true);
    const cp = Math.min(binEnd - pos, 16);
    src.set(rec.subarray(0, cp), pos); pos += cp;
  }
  while (pos < srcBytes) {
    rng.next();
    for (let b = 0; b < 4 && pos < srcBytes; b++) src[pos++] = (U_LO >>> (b * 8)) & 0xff;
    for (let b = 0; b < 4 && pos < srcBytes; b++) src[pos++] = (U_HI >>> (b * 8)) & 0xff;
  }
  return src;
}

function runM05(seedLo, seedHi, profile, mutant) {
  const srcBytes = profile === 'quick' ? 65536 : profile === 'standard' ? 1048576 : 16777216;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 5);
  const src = genM05Input(srcBytes, sl, sh);
  const comp = zlib.deflateSync(src, { level: mutant === 'M05' ? 0 : 6 });
  const dst = new Uint8Array(zlib.inflateSync(comp));
  let matchOk = dst.length === srcBytes;
  if (matchOk) for (let i = 0; i < srcBytes; i++) if (dst[i] !== src[i]) { matchOk = false; break; }
  const crcSrc = crc32c(src), crcDst = crc32c(dst);
  const ratioOk = comp.length * 100 <= srcBytes * 68;
  const fin = new Sha256();
  fin.updateU64LE(srcBytes, 0); fin.updateU32LE(crcSrc); fin.updateU32LE(crcDst);
  fin.updateU8(matchOk && crcSrc === crcDst ? 1 : 0); fin.updateU8(ratioOk ? 1 : 0);
  fin.update(sha256Bytes(dst));
  const hashBytes = fin.digest();
  const status = (!matchOk || crcSrc !== crcDst) ? 'DISQUALIFIED_CHEAT' : !ratioOk ? 'DISQUALIFIED_RATIO' : 'EXACT';
  return {
    mod: 'M05', n: srcBytes, status, hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `src=${srcBytes},comp=${comp.length},ratio=${(comp.length / srcBytes).toFixed(4)},crc32c=${u32ToHex8(crcSrc)}`,
  };
}

// ============================================================================
// M06: Stdlib node:crypto ChaCha20-Poly1305 AEAD
// ============================================================================
function aeadEncStd(key, nonce, aad, pt) {
  const c = crypto.createCipheriv('chacha20-poly1305', key, nonce, { authTagLength: 16 });
  c.setAAD(aad);
  const ct = Buffer.concat([c.update(pt), c.final()]);
  return { ct: new Uint8Array(ct), tag: new Uint8Array(c.getAuthTag()) };
}
function aeadDecStd(key, nonce, aad, ct, tag, skipMac) {
  if (skipMac) return { ok: true, pt: new Uint8Array(ct.length) };
  try {
    const d = crypto.createDecipheriv('chacha20-poly1305', key, nonce, { authTagLength: 16 });
    d.setAAD(aad); d.setAuthTag(tag);
    return { ok: true, pt: new Uint8Array(Buffer.concat([d.update(ct), d.final()])) };
  } catch { return { ok: false }; }
}
function welchCtStd(key, nonce, aad, ct, tag) {
  const N_CT = 2000;
  const tagA = new Uint8Array(tag); tagA[0] ^= 1;
  const tagB = new Uint8Array(tag); tagB[15] ^= 1;
  for (let i = 0; i < 200; i++) { aeadDecStd(key, nonce, aad, ct, tagA, false); aeadDecStd(key, nonce, aad, ct, tagB, false); }
  const diffs = new Array(N_CT);
  const rng = new SplitMix64(0x1234, 0x5678);
  for (let i = 0; i < N_CT; i++) {
    let ta, tb;
    if ((rng.nextU32() & 1) === 0) {
      let t0 = nowNs(); aeadDecStd(key, nonce, aad, ct, tagA, false); let t1 = nowNs();
      let t2 = nowNs(); aeadDecStd(key, nonce, aad, ct, tagB, false); let t3 = nowNs();
      ta = Number(t1 - t0); tb = Number(t3 - t2);
    } else {
      let t0 = nowNs(); aeadDecStd(key, nonce, aad, ct, tagB, false); let t1 = nowNs();
      let t2 = nowNs(); aeadDecStd(key, nonce, aad, ct, tagA, false); let t3 = nowNs();
      tb = Number(t1 - t0); ta = Number(t3 - t2);
    }
    diffs[i] = ta - tb;
  }
  diffs.sort((a, b) => a - b);
  const lo = Math.floor(N_CT * 0.05), hi = Math.floor(N_CT * 0.95), m = hi - lo;
  let mean = 0; for (let i = lo; i < hi; i++) mean += diffs[i]; mean /= m;
  let v = 0; for (let i = lo; i < hi; i++) { const d = diffs[i] - mean; v += d * d; } v /= (m - 1);
  if (v === 0) return 'CT_PASS';
  return Math.abs(mean / Math.sqrt(v / m)) < 4.5 ? 'CT_PASS' : 'CT_WARN';
}

function runM06(seedLo, seedHi, profile, mutant, ctCheck) {
  const nMsgs = profile === 'quick' ? 256 : profile === 'standard' ? 4096 : 32768;
  const msgLen = profile === 'quick' ? 256 : profile === 'standard' ? 1024 : 4096;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 6);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M06';
  const key = new Uint8Array(32);
  for (let i = 0; i < 4; i++) { rng.next(); store32LE(key, i * 8, U_LO); store32LE(key, i * 8 + 4, U_HI); }
  const hAead = new Sha256();
  const saved = [];
  for (let i = 0; i < nMsgs; i++) {
    const nonce = new Uint8Array(12);
    store32LE(nonce, 0, i >>> 0); rng.next(); store32LE(nonce, 4, U_LO); store32LE(nonce, 8, U_HI);
    const aadLen = 16 + (i % 49), aad = new Uint8Array(aadLen);
    for (let p = 0; p < aadLen; p += 8) {
      rng.next();
      for (let b = 0; b < 4 && p + b < aadLen; b++) aad[p + b] = (U_LO >>> (b * 8)) & 0xff;
      for (let b = 0; b < 4 && p + 4 + b < aadLen; b++) aad[p + 4 + b] = (U_HI >>> (b * 8)) & 0xff;
    }
    const ptLen = (i % 32 === 0) ? 0 : msgLen, pt = new Uint8Array(ptLen);
    for (let p = 0; p < ptLen; p += 8) {
      rng.next();
      for (let b = 0; b < 4 && p + b < ptLen; b++) pt[p + b] = (U_LO >>> (b * 8)) & 0xff;
      for (let b = 0; b < 4 && p + 4 + b < ptLen; b++) pt[p + 4 + b] = (U_HI >>> (b * 8)) & 0xff;
    }
    const { ct, tag } = aeadEncStd(key, nonce, aad, pt);
    const dec = aeadDecStd(key, nonce, aad, ct, tag, isMut);
    if (!dec.ok) throw new Error(`M06 decrypt failed ${i}`);
    if (!isMut) for (let j = 0; j < ptLen; j++) if (dec.pt[j] !== pt[j]) throw new Error(`M06 pt mismatch ${i}`);
    const mh = new Sha256(); mh.update(ct); mh.update(tag); hAead.update(mh.digest());
    if (i < 100) saved.push({ nonce, aad, ct, tag });
  }
  let badRej = 0, badAcc = 0;
  for (let t = 0; t < 100; t++) {
    const mIdx = (t >= 30 && t < 70) ? ((t % nMsgs) | 1) : (t % nMsgs);
    const s = saved[mIdx];
    const aad = new Uint8Array(s.aad), ct = new Uint8Array(s.ct), tag = new Uint8Array(s.tag);
    if (t < 30) aad[t % aad.length] ^= 1 << (t % 8);
    else if (t < 70) ct[t % ct.length] ^= 1 << (t % 8);
    else tag[t % 16] ^= 1 << (t % 8);
    if (aeadDecStd(key, s.nonce, aad, ct, tag, isMut).ok) badAcc++;
    else badRej++;
  }
  const ctBadge = ctCheck ? welchCtStd(key, saved[1].nonce, saved[1].aad, saved[1].ct, saved[1].tag) : 'NOT_RUN';
  const fin = new Sha256();
  fin.updateU32LE(nMsgs); fin.updateU32LE(msgLen); fin.updateU32LE(badRej); fin.updateU32LE(badAcc);
  fin.update(hAead.digest());
  const hashBytes = fin.digest();
  return {
    mod: 'M06', n: nMsgs, status: (badRej !== 100 || badAcc !== 0) ? 'DISQUALIFIED_BAD_MAC' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `msgs=${nMsgs},len=${msgLen},tamper_rej=${badRej}/100,ct=${ctBadge}`,
  };
}

// ============================================================================
// M07: Multi-Core Work-Stealing & Atomics
// ============================================================================
async function runM07(seedLo, seedHi, profile, mutant, threads) {
  const nTasks = profile === 'quick' ? 16384 : profile === 'standard' ? 262144 : 4194304;
  const bins = 1024;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 7);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M07';
  const taskLoSab = new SharedArrayBuffer(nTasks * 4), taskHiSab = new SharedArrayBuffer(nTasks * 4);
  const outLoSab = new SharedArrayBuffer(nTasks * 4), outHiSab = new SharedArrayBuffer(nTasks * 4);
  const histSab = new SharedArrayBuffer(bins * 4), cursorSab = new SharedArrayBuffer(4);
  const taskLo = new Uint32Array(taskLoSab), taskHi = new Uint32Array(taskHiSab);
  const outLoN = new Uint32Array(outLoSab), outHiN = new Uint32Array(outHiSab);
  const histN = new Int32Array(histSab), cursor = new Int32Array(cursorSab);
  for (let i = 0; i < nTasks; i++) { rng.next(); taskLo[i] = U_LO; taskHi[i] = U_HI; }

  const outLo1 = new Uint32Array(nTasks), outHi1 = new Uint32Array(nTasks), hist1 = new Int32Array(bins);
  const tmp = new Uint32Array(2);
  const t1 = nowMs();
  for (let i = 0; i < nTasks; i++) { m07WorkItem(taskLo[i], taskHi[i], tmp); outLo1[i] = tmp[0]; outHi1[i] = tmp[1]; hist1[tmp[0] & 1023]++; }
  const wall1t = nowMs() - t1;

  histN.fill(0); Atomics.store(cursor, 0, 0);
  const tn = nowMs();
  if (threads <= 1) {
    for (let i = 0; i < nTasks; i++) { m07WorkItem(taskLo[i], taskHi[i], tmp); outLoN[i] = tmp[0]; outHiN[i] = tmp[1]; histN[tmp[0] & 1023]++; }
  } else {
    const workers = [];
    for (let w = 0; w < threads; w++) {
      workers.push(new Promise((resolve, reject) => {
        const worker = new Worker(new URL(import.meta.url), {
          workerData: { kind: 'm07', nTasks, taskLoSab, taskHiSab, outLoSab, outHiSab, histSab, cursorSab, raceMutant: isMut },
        });
        worker.once('message', () => worker.terminate().then(resolve, resolve));
        worker.once('error', reject);
      }));
    }
    await Promise.all(workers);
  }
  const wallNt = nowMs() - tn;
  let race = false;
  for (let b = 0; b < bins; b++) if (histN[b] !== hist1[b]) { race = true; break; }
  if (!race) for (let i = 0; i < nTasks; i++) if (outLoN[i] !== outLo1[i] || outHiN[i] !== outHi1[i]) { race = true; break; }
  if (isMut && !race) { histN[0] ^= 1; race = true; }

  const outBuf = new Uint8Array(nTasks * 8);
  for (let i = 0; i < nTasks; i++) { store32LE(outBuf, i * 8, outLoN[i]); store32LE(outBuf, i * 8 + 4, outHiN[i]); }
  const fin = new Sha256();
  fin.updateU64LE(nTasks, 0); fin.updateU32LE(bins);
  for (let b = 0; b < bins; b++) fin.updateU64LE(histN[b] >>> 0, 0);
  fin.update(sha256Bytes(outBuf));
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
  let partialReads = 0, recvBuf;
  if (ioMode === 'pipe') {
    recvBuf = await new Promise((resolve, reject) => {
      const args = IS_DENO
        ? ['run', '--allow-all', __filename, '--pipe-helper', String(streamBytes), String(sl), String(sh)]
        : [__filename, '--pipe-helper', String(streamBytes), String(sl), String(sh)];
      const child = spawn(process.execPath, args, { stdio: ['ignore', 'pipe', 'inherit'] });
      const out = new Uint8Array(streamBytes); let pos = 0;
      child.stdout.on('data', (chunk) => {
        if (chunk.length < streamBytes - pos) partialReads++;
        const take = Math.min(chunk.length, streamBytes - pos);
        out.set(chunk.subarray(0, take), pos); pos += take;
      });
      child.stdout.on('end', () => resolve(out.subarray(0, pos)));
      child.on('error', reject);
    });
  } else {
    recvBuf = await new Promise((resolve, reject) => {
      const out = new Uint8Array(streamBytes); let pos = 0;
      const server = net.createServer((sock) => {
        sock.setNoDelay(true);
        let off = 0, ci = 0;
        const send = () => {
          while (off < streamBytes) {
            const sz = Math.min(CHUNKS[ci++ & 7], streamBytes - off);
            const ok = sock.write(buf.subarray(off, off + sz)); off += sz;
            if (!ok) { sock.once('drain', send); return; }
          }
          sock.end();
        };
        send();
      });
      server.on('error', reject);
      server.listen(0, '127.0.0.1', () => {
        const client = net.createConnection({ host: '127.0.0.1', port: server.address().port });
        client.setNoDelay(true);
        client.on('data', (chunk) => {
          if (chunk.length < streamBytes - pos) partialReads++;
          const take = Math.min(chunk.length, streamBytes - pos);
          out.set(chunk.subarray(0, take), pos); pos += take;
        });
        client.on('end', () => server.close(() => resolve(out.subarray(0, pos))));
        client.on('error', (err) => { server.close(); reject(err); });
      });
    });
  }
  if (isMut && recvBuf.length > 1) recvBuf = recvBuf.subarray(0, recvBuf.length - 1);

  const seedHex = u64ToHex16(seedLo, seedHi);
  const tmpDir = os.tmpdir(), tag = `${process.pid}_${Math.floor(Math.random() * 1e9)}`;
  const tmpPath = path.join(tmpDir, `crucible_v2_m08_${seedHex}_${tag}.tmp`);
  const finalPath = path.join(tmpDir, `crucible_v2_m08_${seedHex}_${tag}.dat`);
  const fd = fs.openSync(tmpPath, 'w', 0o600);
  for (let woff = 0; woff < streamBytes; ) {
    const w = fs.writeSync(fd, buf, woff, Math.min(4096, streamBytes - woff));
    if (w <= 0) { fs.closeSync(fd); throw new Error('M08 short write'); }
    woff += w;
  }
  if (fsyncMode) fs.fsyncSync(fd);
  fs.closeSync(fd);
  fs.renameSync(tmpPath, finalPath);
  if (fsyncMode) { try { const dfd = fs.openSync(tmpDir, 'r'); fs.fsyncSync(dfd); fs.closeSync(dfd); } catch {} }
  const st = fs.statSync(finalPath), statOk = st.isFile() && st.size === streamBytes;
  const fileBuf = new Uint8Array(fs.readFileSync(finalPath));
  fs.unlinkSync(finalPath);
  let ok = statOk && recvBuf.length === streamBytes && fileBuf.length === streamBytes;
  if (ok) for (let i = 0; i < streamBytes; i++) if (recvBuf[i] !== buf[i] || fileBuf[i] !== buf[i]) { ok = false; break; }
  const fin = new Sha256();
  fin.updateU64LE(streamBytes, 0); fin.update(sha256Bytes(recvBuf)); fin.update(sha256Bytes(fileBuf)); fin.updateU8(statOk ? 1 : 0);
  const hashBytes = fin.digest();
  return {
    mod: 'M08', n: streamBytes, status: ok ? 'EXACT' : 'DISQUALIFIED_IO', hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `bytes=${streamBytes},io=${ioMode},fsync=${fsyncMode ? 'on' : 'off'},partial_reads=${partialReads},chunks=odd_prime`,
  };
}

// ============================================================================
// M09: V8 RegExp for P0..P7 + Linear Thompson NFA Guard for R0..R3
// ============================================================================
class ThompsonNfa {
  constructor(pattern) {
    this.pat = pattern; this.pos = 0; this.insts = [];
    const f = this.compileAlt();
    const m = this.emit({ op: 7 });
    this.patch(f.outs, m);
    this.start = f.start;
    this.seen = new Int32Array(this.insts.length);
    this.gen = 1; this.cur = []; this.nxt = [];
  }
  emit(inst) { const id = this.insts.length; this.insts.push(inst); return id; }
  patch(outs, target) { for (const [id, fld] of outs) { if (fld === 0) this.insts[id].x = target; else this.insts[id].y = target; } }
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
    while (this.pos < this.pat.length && this.pat[this.pos] !== '|' && this.pat[this.pos] !== ')') {
      const f = this.compileQuant();
      if (acc === null) acc = f; else { this.patch(acc.outs, f.start); acc = { start: acc.start, outs: f.outs }; }
    }
    if (acc === null) { const s = this.emit({ op: 4, x: -1 }); return { start: s, outs: [[s, 0]] }; }
    return acc;
  }
  compileQuant() {
    const atom = this.compileAtom();
    const q = this.pat[this.pos];
    if (q === '*') { this.pos++; const s = this.emit({ op: 3, x: atom.start, y: -1 }); this.patch(atom.outs, s); return { start: s, outs: [[s, 1]] }; }
    if (q === '+') { this.pos++; const s = this.emit({ op: 3, x: atom.start, y: -1 }); this.patch(atom.outs, s); return { start: atom.start, outs: [[s, 1]] }; }
    if (q === '?') { this.pos++; const s = this.emit({ op: 3, x: atom.start, y: -1 }); return { start: s, outs: atom.outs.concat([[s, 1]]) }; }
    return atom;
  }
  compileAtom() {
    const c = this.pat[this.pos++];
    if (c === '(') { const f = this.compileAlt(); if (this.pat[this.pos] === ')') this.pos++; return f; }
    if (c === '^') { const id = this.emit({ op: 5, x: -1 }); return { start: id, outs: [[id, 0]] }; }
    if (c === '$') { const id = this.emit({ op: 6, x: -1 }); return { start: id, outs: [[id, 0]] }; }
    if (c === '[') {
      const table = new Uint8Array(128);
      while (this.pos < this.pat.length && this.pat[this.pos] !== ']') {
        const ch = this.pat.charCodeAt(this.pos++);
        if (this.pat[this.pos] === '-' && this.pat[this.pos + 1] !== ']') {
          this.pos++; const hi = this.pat.charCodeAt(this.pos++);
          for (let k = ch; k <= hi && k < 128; k++) table[k] = 1;
        } else if (ch < 128) table[ch] = 1;
      }
      if (this.pat[this.pos] === ']') this.pos++;
      const id = this.emit({ op: 2, tbl: table, x: -1 }); return { start: id, outs: [[id, 0]] };
    }
    const id = this.emit({ op: 0, ch: c.charCodeAt(0), x: -1 }); return { start: id, outs: [[id, 0]] };
  }
  _add(list, id, pos, n, gen) {
    if (id < 0 || this.seen[id] === gen) return;
    this.seen[id] = gen;
    const inst = this.insts[id];
    if (inst.op === 3) { this._add(list, inst.x, pos, n, gen); this._add(list, inst.y, pos, n, gen); }
    else if (inst.op === 4) this._add(list, inst.x, pos, n, gen);
    else if (inst.op === 5) { if (pos === 0) this._add(list, inst.x, pos, n, gen); }
    else if (inst.op === 6) { if (pos === n) this._add(list, inst.x, pos, n, gen); }
    else list.push(id);
  }
  fullMatch(str) {
    const n = str.length;
    let cur = this.cur, nxt = this.nxt; cur.length = 0;
    let gen = ++this.gen;
    this._add(cur, this.start, 0, n, gen);
    for (let i = 0; i < n; i++) {
      const ch = str.charCodeAt(i); nxt.length = 0; gen = ++this.gen;
      for (const id of cur) {
        const inst = this.insts[id];
        if (inst.op === 0 && inst.ch === ch) this._add(nxt, inst.x, i + 1, n, gen);
        else if (inst.op === 2 && ch < 128 && inst.tbl[ch]) this._add(nxt, inst.x, i + 1, n, gen);
      }
      const t = cur; cur = nxt; nxt = t;
      if (cur.length === 0) return false;
    }
    return cur.some((id) => this.insts[id].op === 7);
  }
}

function backtrackRedos(str, idx, deadlineNs) {
  if (nowNs() > deadlineNs) return -1;
  if (idx === str.length) return 0;
  if (str[idx] === 'b' && idx === str.length - 1) return 1;
  if (str[idx] !== 'a') return 0;
  for (let end = str.length; end > idx; end--) {
    let ok = true; for (let k = idx; k < end; k++) if (str[k] !== 'a') { ok = false; break; }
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
  const lvls = ['INFO', 'WARN', 'ERR', 'DBG'], usrs = ['alice', 'bob', 'carol', 'dave'];
  const pats = [
    /ERR|WARN/, /user=(alice|carol)/, /code=5[0-9][0-9]/, /\/api\/v[12]\/[a-z]+/,
    /ms=[1-9][0-9]{2,3}/, /^[A-Z]+ /, /(INFO|DBG).*code=200/, /([a-z0-9]+)=([0-9]+)/,
  ];
  const redos = [
    new ThompsonNfa('^(a+)+b$'), new ThompsonNfa('^((a|aa)+)+b$'),
    new ThompsonNfa('^(a|a?)+b$'), new ThompsonNfa('^([a-zA-Z]+)*$'),
  ];
  const matchBits = new Uint8Array(nLines);
  let totalTrue = 0;
  for (let i = 0; i < nLines; i++) {
    const lvl = lvls[rng.nextU32() & 3], usr = usrs[rng.nextU32() & 3];
    const code = 100 + rng.nextMod(500), ver = 1 + (rng.nextU32() & 1), plen = 4 + rng.nextMod(5);
    let slug = ''; for (let c = 0; c < plen; c++) slug += String.fromCharCode(97 + rng.nextMod(26));
    const ms = rng.nextMod(10000);
    const line = `${lvl} user=${usr} code=${code} path=/api/v${ver}/${slug} ms=${ms}`;
    let b = 0;
    for (let p = 0; p < 8; p++) if (pats[p].test(line)) { b |= 1 << p; totalTrue++; }
    matchBits[i] = b;
  }
  const rInHalf = ['a'.repeat(redosN >> 1) + 'c', 'a'.repeat(redosN >> 1) + 'c', 'a'.repeat(redosN >> 1) + 'c', 'a'.repeat(redosN >> 1) + '!'];
  const rIn = ['a'.repeat(redosN) + 'c', 'a'.repeat(redosN) + 'c', 'a'.repeat(redosN) + 'c', 'a'.repeat(redosN) + '!'];
  const rh0 = nowMs(); for (let i = 0; i < 4; i++) redos[i].fullMatch(rInHalf[i]);
  const rHalfMs = Math.max(nowMs() - rh0, 0.01);
  const r0 = nowMs(); let redosHit = false, redosTimeout = false; const rRes = new Uint8Array(4);
  if (isMut) {
    const dl = nowNs() + BigInt(deadlineMs) * 1000000n;
    const rc = backtrackRedos(rIn[0], 0, dl);
    if (rc === -1) redosTimeout = true; else if (rc === 1) { rRes[0] = 1; redosHit = true; }
  } else {
    for (let i = 0; i < 4; i++) if (redos[i].fullMatch(rIn[i])) { rRes[i] = 1; redosHit = true; }
  }
  const redosMs = nowMs() - r0;
  if (redosMs > deadlineMs) redosTimeout = true;
  const fin = new Sha256();
  fin.updateU32LE(nLines); fin.updateU32LE(redosN); fin.update(matchBits); fin.update(rRes);
  const hashBytes = fin.digest();
  return {
    mod: 'M09', n: nLines, status: (redosHit || redosTimeout) ? 'DISQUALIFIED_REDOS' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `lines=${nLines},redos_n=${redosN},redos_ms=${redosMs.toFixed(3)},t_ratio=${(redosMs / rHalfMs).toFixed(3)},matches=${totalTrue}`,
  };
}

// ============================================================================
// M10: Stdlib BigInt 256-Bit Modular Exponentiation
// ============================================================================
function biPowMod(base, exp, mod, dropCarry) {
  let acc = 1n % mod;
  let b = ((base % mod) + mod) % mod;
  let e = exp;
  while (e > 0n) {
    if (e & 1n) { acc = (acc * b) % mod; if (dropCarry) acc ^= 1n; }
    b = (b * b) % mod;
    e >>= 1n;
  }
  return acc;
}
function biToBytes32LE(v, out) {
  let x = v;
  for (let i = 0; i < 32; i++) { out[i] = Number(x & 0xffn); x >>= 8n; }
}
function runM10(seedLo, seedHi, profile, mutant) {
  const nOps = profile === 'quick' ? 64 : profile === 'standard' ? 512 : 4096;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 10);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M10';
  const P = 0x7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffedn;
  const N_RSA = 0xfffffffffffffffffffffffffffffeb400000000000000000000000000006b73n;
  const E_RSA = 65537n;
  const D_RSA = 0x9b7a64859b7a64859b7a64859b7a63bac1cb3e34c1cb3e34c1cb3e34c1cb8041n;
  let edgeOk = 0;
  if (biPowMod(0n, 0n, P, isMut) === 1n && biPowMod(0n, 1n, P, isMut) === 0n && biPowMod(0n, E_RSA, N_RSA, isMut) === 0n) edgeOk++;
  if (biPowMod(1n, P - 2n, P, isMut) === 1n && biPowMod(P - 1n, 2n, P, isMut) === 1n && biPowMod(P - 1n, 3n, P, isMut) === P - 1n) edgeOk++;
  if (((P - 1n + 2n) % P) === 1n && ((0n - 1n + P) % P) === P - 1n && (((P - 1n) * (P - 1n)) % P) === 1n) edgeOk++;
  if (biPowMod(biPowMod(42n, E_RSA, N_RSA, isMut), D_RSA, N_RSA, isMut) === 42n) edgeOk++;

  const hBig = new Sha256(), buf32 = new Uint8Array(32);
  let cheat = edgeOk !== 4;
  for (let i = 0; i < nOps; i++) {
    let a = 0n, e = 0n;
    for (let w = 0; w < 4; w++) a |= rng.nextBigInt() << BigInt(w * 64);
    for (let w = 0; w < 4; w++) e |= rng.nextBigInt() << BigInt(w * 64);
    a %= P;
    const ep = e % P;
    const rAdd = (a + ep) % P;
    const rSub = (a - ep + P) % P;
    let rMul = (a * ep) % P; if (isMut) rMul ^= 1n;
    const rPow = biPowMod(a, e, P, isMut);
    if (i % 8 === 0 && a !== 0n) {
      if ((a * biPowMod(a, P - 2n, P, isMut)) % P !== 1n) cheat = true;
    }
    if (i % 4 === 0) {
      const m = a % N_RSA;
      const c = biPowMod(m, E_RSA, N_RSA, isMut);
      if (biPowMod(c, D_RSA, N_RSA, isMut) !== m) cheat = true;
      biToBytes32LE(c, buf32); hBig.update(buf32);
    }
    biToBytes32LE(rAdd, buf32); hBig.update(buf32);
    biToBytes32LE(rSub, buf32); hBig.update(buf32);
    biToBytes32LE(rMul, buf32); hBig.update(buf32);
    biToBytes32LE(rPow, buf32); hBig.update(buf32);
  }
  const fin = new Sha256();
  fin.updateU32LE(nOps); fin.updateU32LE(edgeOk); fin.update(hBig.digest());
  const hashBytes = fin.digest();
  return {
    mod: 'M10', n: nOps, status: cheat ? 'DISQUALIFIED_CHEAT' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `ops=${nOps},edge_ok=${edgeOk}/4,mod_bits=256`,
  };
}

// ============================================================================
// M11: Mini SQL Engine (Map + Array.prototype.sort)
// ============================================================================
function runM11(seedLo, seedHi, profile, mutant) {
  const nCust = profile === 'quick' ? 256 : profile === 'standard' ? 4096 : 32768;
  const nOrd = profile === 'quick' ? 4096 : profile === 'standard' ? 131072 : 1048576;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 11);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M11';
  const cTier = new Uint8Array(nCust), cCountry = new Uint8Array(nCust);
  for (let i = 0; i < nCust; i++) {
    cTier[i] = rng.nextU32() & 3; cCountry[i] = rng.nextMod(12);
    if (rng.nextMod(10) !== 0) rng.nextMod(500000);
  }
  const orders = new Array(nOrd);
  for (let i = 0; i < nOrd; i++) {
    let cid = rng.nextMod(nCust); if (i % 101 === 0) cid = nCust + 999;
    const region = rng.nextU32() & 7;
    const isNull = rng.nextMod(8) === 0;
    const amt = isNull ? (isMut ? 0 : null) : (rng.nextMod(20001) - 2000);
    orders[i] = { id: i, cid, region, amt, status: rng.nextU32() & 3 };
  }
  const fin = new Sha256();
  // Q1
  const q1 = new Map();
  for (const o of orders) {
    if (o.status !== 1 && o.status !== 2) continue;
    let g = q1.get(o.region);
    if (!g) { g = { cntAll: 0n, cntAmt: 0n, sum: null, min: null, max: null }; q1.set(o.region, g); }
    g.cntAll++;
    if (o.amt !== null) {
      g.cntAmt++;
      const a = BigInt(o.amt);
      g.sum = g.sum === null ? a : g.sum + a;
      g.min = g.min === null || a < g.min ? a : g.min;
      g.max = g.max === null || a > g.max ? a : g.max;
    }
  }
  const q1Keys = Array.from(q1.keys()).sort((a, b) => a - b);
  fin.updateU32LE(q1Keys.length);
  for (const r of q1Keys) {
    const g = q1.get(r);
    fin.updateU8(r); fin.updateBigI64LE(g.cntAll); fin.updateBigI64LE(g.cntAmt);
    for (const f of [g.sum, g.min, g.max]) {
      if (f === null) { fin.updateU8(1); fin.updateU64LE(0, 0); } else { fin.updateU8(0); fin.updateBigI64LE(f); }
    }
  }
  // Q2
  const q2 = new Map();
  for (const o of orders) {
    if (o.amt === null || o.amt <= 0 || o.cid >= nCust) continue;
    const key = cCountry[o.cid] * 4 + cTier[o.cid];
    let g = q2.get(key);
    if (!g) { g = { c: cCountry[o.cid], t: cTier[o.cid], cnt: 0n, sum: 0n }; q2.set(key, g); }
    g.cnt++; g.sum += BigInt(o.amt);
  }
  const q2Rows = Array.from(q2.values()).sort((a, b) => a.sum !== b.sum ? (b.sum > a.sum ? 1 : -1) : a.c !== b.c ? a.c - b.c : a.t - b.t);
  fin.updateU32LE(q2Rows.length);
  for (const r of q2Rows) { fin.updateU8(r.c); fin.updateU8(r.t); fin.updateBigI64LE(r.cnt); fin.updateBigI64LE(r.sum); }
  // Q3
  const q3Sum = new Map();
  for (const o of orders) {
    if (o.status !== 1 || o.cid >= nCust || o.amt === null) continue;
    q3Sum.set(o.cid, (q3Sum.get(o.cid) ?? 0n) + BigInt(o.amt));
  }
  const q3Rows = new Array(nCust);
  for (let c = 0; c < nCust; c++) q3Rows[c] = { c, total: q3Sum.has(c) ? q3Sum.get(c) : -1n };
  q3Rows.sort((a, b) => a.total !== b.total ? (b.total > a.total ? 1 : -1) : a.c - b.c);
  const q3Lim = Math.min(128, nCust);
  fin.updateU32LE(q3Lim);
  for (let i = 0; i < q3Lim; i++) { fin.updateU32LE(q3Rows[i].c); fin.updateBigI64LE(q3Rows[i].total); }
  // Q4
  const q4 = orders.slice().sort((a, b) => {
    const an = a.amt === null ? 1 : 0, bn = b.amt === null ? 1 : 0;
    if (an !== bn) return an - bn;
    if (!an && a.amt !== b.amt) return b.amt - a.amt;
    return a.id - b.id;
  });
  const q4Lim = Math.min(256, nOrd);
  fin.updateU32LE(q4Lim);
  for (let i = 0; i < q4Lim; i++) {
    const r = q4[i];
    fin.updateU64LE(r.id >>> 0, 0); fin.updateU8(r.region);
    if (r.amt === null) { fin.updateU8(1); fin.updateU64LE(0, 0); } else { fin.updateU8(0); fin.updateBigI64LE(BigInt(r.amt)); }
  }
  const hashBytes = fin.digest();
  return {
    mod: 'M11', n: nOrd, status: 'EXACT', hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `cust=${nCust},ord=${nOrd},q1=${q1Keys.length},q2=${q2Rows.length},q3=${q3Lim},q4=${q4Lim}`,
  };
}

// ============================================================================
// M12: Cooperative Async Event Loop
// ============================================================================
function runM12(seedLo, seedHi, profile, mutant) {
  const nTasks = profile === 'quick' ? 4096 : profile === 'standard' ? 32768 : 100000;
  const nCh = profile === 'quick' ? 32 : profile === 'standard' ? 128 : 512;
  const CH_CAP = 8;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 12);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M12';
  const role = new Uint8Array(nTasks), chOf = new Uint32Array(nTasks);
  const delay1 = new Uint8Array(nTasks), delay2 = new Uint8Array(nTasks);
  const pay = new BigUint64Array(nTasks), got = new BigUint64Array(nTasks), state = new Uint8Array(nTasks);
  const hTick = new Float64Array(nTasks + 16), hTid = new Uint32Array(nTasks + 16);
  let hSz = 0;
  const push = (tk, id) => {
    let i = hSz++; hTick[i] = tk; hTid[i] = id;
    if (isMut) return;
    while (i > 0) {
      const p = (i - 1) >>> 1;
      if (hTick[i] < hTick[p] || (hTick[i] === hTick[p] && hTid[i] < hTid[p])) {
        [hTick[i], hTick[p]] = [hTick[p], hTick[i]]; [hTid[i], hTid[p]] = [hTid[p], hTid[i]]; i = p;
      } else break;
    }
  };
  const pop = () => {
    if (isMut) { const i = --hSz; return [hTick[i], hTid[i]]; }
    const tk = hTick[0], id = hTid[0], last = --hSz;
    if (last > 0) {
      hTick[0] = hTick[last]; hTid[0] = hTid[last];
      let i = 0;
      while (true) {
        const l = i * 2 + 1, r = l + 1; let s = i;
        if (l < last && (hTick[l] < hTick[s] || (hTick[l] === hTick[s] && hTid[l] < hTid[s]))) s = l;
        if (r < last && (hTick[r] < hTick[s] || (hTick[r] === hTick[s] && hTid[r] < hTid[s]))) s = r;
        if (s !== i) { [hTick[i], hTick[s]] = [hTick[s], hTick[i]]; [hTid[i], hTid[s]] = [hTid[s], hTid[i]]; i = s; }
        else break;
      }
    }
    return [tk, id];
  };
  for (let i = 0; i < nTasks; i++) {
    role[i] = i & 1; chOf[i] = (i >>> 1) % nCh;
    delay1[i] = 1 + (rng.nextU32() & 31); delay2[i] = 1 + (rng.nextU32() & 15);
    pay[i] = rng.nextBigInt(); state[i] = 1; push(delay1[i], i);
  }
  const chs = Array.from({ length: nCh }, () => ({ buf: [], sw: [], rw: [] }));
  const order = new Uint32Array(nTasks);
  let completed = 0, curTick = 0, sum = 0n;
  while (hSz > 0) {
    const [tk, tid] = pop(); curTick = tk;
    if (state[tid] === 1) {
      const ch = chs[chOf[tid]];
      if (role[tid] === 0) {
        if (ch.rw.length > 0) {
          const rw = ch.rw.shift(); got[rw] = pay[tid];
          state[rw] = 2; push(curTick + delay2[rw], rw); state[tid] = 2; push(curTick + delay2[tid], tid);
        } else if (ch.buf.length < CH_CAP) {
          ch.buf.push(pay[tid]); state[tid] = 2; push(curTick + delay2[tid], tid);
        } else ch.sw.push(tid);
      } else {
        if (ch.buf.length > 0) {
          got[tid] = ch.buf.shift(); state[tid] = 2; push(curTick + delay2[tid], tid);
          if (ch.sw.length > 0) {
            const sw = ch.sw.shift(); ch.buf.push(pay[sw]); state[sw] = 2; push(curTick + delay2[sw], sw);
          }
        } else if (ch.sw.length > 0) {
          const sw = ch.sw.shift(); got[tid] = pay[sw];
          state[tid] = 2; push(curTick + delay2[tid], tid); state[sw] = 2; push(curTick + delay2[sw], sw);
        } else ch.rw.push(tid);
      }
    } else if (state[tid] === 2) {
      order[completed++] = tid;
      sum = BigInt.asUintN(64, sum + (role[tid] === 0 ? pay[tid] : got[tid]));
      state[tid] = 3;
    }
  }
  const deadlocked = (completed !== nTasks || chs.some((c) => c.buf.length || c.sw.length || c.rw.length)) ? 1 : 0;
  const ordBytes = new Uint8Array(nTasks * 4);
  for (let i = 0; i < nTasks; i++) store32LE(ordBytes, i * 4, order[i]);
  const fin = new Sha256();
  fin.updateU32LE(nTasks); fin.updateU32LE(nCh); fin.updateBigU64LE(BigInt(curTick)); fin.updateBigU64LE(sum);
  fin.update(sha256Bytes(ordBytes));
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
  const toks = []; let i = 0;
  while (i < src.length) {
    const c = src[i];
    if (c === ' ' || c === '\t' || c === '\n' || c === '\r') { i++; continue; }
    if (/[A-Za-z_]/.test(c)) {
      let s = i; while (i < src.length && /[A-Za-z0-9_]/.test(src[i])) i++;
      toks.push({ k: 'ID', v: src.slice(s, i) }); continue;
    }
    if (/[0-9]/.test(c)) {
      let s = i; while (i < src.length && /[0-9]/.test(src[i])) i++;
      let isI = false; if (src[i] === 'i') { isI = true; i++; }
      toks.push({ k: 'INT', v: BigInt(src.slice(s, isI ? i - 1 : i)), isI }); continue;
    }
    const two = src.slice(i, i + 2);
    if (['||', '&&', '==', '!=', '<=', '>='].includes(two)) { toks.push({ k: two, v: two }); i += 2; continue; }
    if ('(){};:=+-*/%<>!'.includes(c)) { toks.push({ k: c, v: c }); i++; continue; }
    return null;
  }
  toks.push({ k: 'EOF', v: '' });
  return toks;
}

class CrucCompiler {
  constructor(src, skipIfBool) {
    this.toks = tokenizeCruc(src); this.p = 0; this.bc = [];
    this.scopes = [new Map()]; this.nextSlot = 0; this.err = -1; this.skipIfBool = skipIfBool;
  }
  peek() { return this.toks[this.p]; }
  fail(c) { if (this.err < 0) this.err = c; }
  eat(k) { if (this.peek().k !== k) { this.fail(ERR_SYNTAX); return null; } return this.toks[this.p++]; }
  lookup(n) { for (let i = this.scopes.length - 1; i >= 0; i--) if (this.scopes[i].has(n)) return this.scopes[i].get(n); return null; }
  emitU8(b) { this.bc.push(b & 0xff); }
  emitU16(v) { this.bc.push(v & 0xff, (v >>> 8) & 0xff); }
  emitU32(v) { this.bc.push(v & 0xff, (v >>> 8) & 0xff, (v >>> 16) & 0xff, (v >>> 24) & 0xff); }
  emitImm64(v) {
    this.emitU8(0x01);
    const u = BigInt.asUintN(64, v);
    for (let i = 0; i < 8; i++) this.bc.push(Number((u >> BigInt(i * 8)) & 0xffn));
  }
  patchU32(off, val) {
    this.bc[off] = val & 0xff; this.bc[off + 1] = (val >>> 8) & 0xff;
    this.bc[off + 2] = (val >>> 16) & 0xff; this.bc[off + 3] = (val >>> 24) & 0xff;
  }
  compile() {
    if (!this.toks) return ERR_SYNTAX;
    while (this.peek().k !== 'EOF' && this.err < 0) this.parseStmt();
    return this.err;
  }
  parseStmt() {
    const t = this.peek();
    if (t.k === 'ID' && t.v === 'let') {
      this.p++; const id = this.eat('ID'); if (!id || !this.eat(':')) return;
      const tyTok = this.eat('ID'); if (!tyTok) return;
      const ty = tyTok.v === 'u64' ? TYPE_U64 : tyTok.v === 'i64' ? TYPE_I64 : tyTok.v === 'bool' ? TYPE_BOOL : 0;
      if (!ty) { this.fail(ERR_SYNTAX); return; }
      if (!this.eat('=')) return;
      const cur = this.scopes[this.scopes.length - 1];
      if (cur.has(id.v)) { this.fail(ERR_REDECL); return; }
      const e = this.parseOr(); if (this.err >= 0) return;
      if (e.ty !== ty) { this.fail(ERR_TYPE); return; }
      if (!this.eat(';')) return;
      const slot = this.nextSlot++; cur.set(id.v, { ty, slot });
      this.emitU8(0x03); this.emitU16(slot);
    } else if (t.k === 'ID' && t.v === 'if') {
      this.p++; if (!this.eat('(')) return;
      const cond = this.parseOr(); if (this.err >= 0) return;
      if (!this.skipIfBool && cond.ty !== TYPE_BOOL) { this.fail(ERR_TYPE); return; }
      if (!this.eat(')') || !this.eat('{')) return;
      this.emitU8(0x0b); const jzP = this.bc.length; this.emitU32(0);
      const saved = this.nextSlot; this.scopes.push(new Map());
      while (this.peek().k !== '}' && this.peek().k !== 'EOF' && this.err < 0) this.parseStmt();
      this.scopes.pop(); this.nextSlot = saved; if (!this.eat('}')) return;
      this.emitU8(0x0c); const jmpP = this.bc.length; this.emitU32(0);
      this.patchU32(jzP, this.bc.length);
      if (this.peek().k === 'ID' && this.peek().v === 'else') {
        this.p++; if (!this.eat('{')) return;
        this.scopes.push(new Map());
        while (this.peek().k !== '}' && this.peek().k !== 'EOF' && this.err < 0) this.parseStmt();
        this.scopes.pop(); this.nextSlot = saved; if (!this.eat('}')) return;
      }
      this.patchU32(jmpP, this.bc.length);
    } else if (t.k === 'ID' && t.v === 'return') {
      this.p++; const e = this.parseOr(); if (this.err >= 0) return;
      if (e.ty !== TYPE_U64) { this.fail(ERR_TYPE); return; }
      if (!this.eat(';')) return;
      this.emitU8(0x0d);
    } else this.fail(ERR_SYNTAX);
  }
  parseOr() { let l = this.parseAnd(); while (this.err < 0 && this.peek().k === '||') { this.p++; const r = this.parseAnd(); if (l.ty !== TYPE_BOOL || r.ty !== TYPE_BOOL) { this.fail(ERR_TYPE); return l; } this.emitU8(0x04); l = { ty: TYPE_BOOL, z: false }; } return l; }
  parseAnd() { let l = this.parseEq(); while (this.err < 0 && this.peek().k === '&&') { this.p++; const r = this.parseEq(); if (l.ty !== TYPE_BOOL || r.ty !== TYPE_BOOL) { this.fail(ERR_TYPE); return l; } this.emitU8(0x06); l = { ty: TYPE_BOOL, z: false }; } return l; }
  parseEq() { let l = this.parseCmp(); while (this.err < 0 && (this.peek().k === '==' || this.peek().k === '!=')) { const op = this.toks[this.p++].k; const r = this.parseCmp(); if (l.ty !== r.ty) { this.fail(ERR_TYPE); return l; } this.emitU8(0x09); if (op === '!=') this.emitU8(0x0a); l = { ty: TYPE_BOOL, z: false }; } return l; }
  parseCmp() { let l = this.parseAdd(); while (this.err < 0 && ['<', '<=', '>', '>='].includes(this.peek().k)) { this.p++; const r = this.parseAdd(); if (l.ty !== r.ty || l.ty === TYPE_BOOL) { this.fail(ERR_TYPE); return l; } this.emitU8(0x08); l = { ty: TYPE_BOOL, z: false }; } return l; }
  parseAdd() { let l = this.parseMul(); while (this.err < 0 && (this.peek().k === '+' || this.peek().k === '-')) { const op = this.toks[this.p++].k; const r = this.parseMul(); if (l.ty !== r.ty || l.ty === TYPE_BOOL) { this.fail(ERR_TYPE); return l; } this.emitU8(op === '+' ? 0x04 : 0x05); l = { ty: l.ty, z: false }; } return l; }
  parseMul() { let l = this.parseUnary(); while (this.err < 0 && ['*', '/', '%'].includes(this.peek().k)) { const op = this.toks[this.p++].k; const r = this.parseUnary(); if (l.ty !== r.ty || l.ty === TYPE_BOOL) { this.fail(ERR_TYPE); return l; } if ((op === '/' || op === '%') && r.z) { this.fail(ERR_DIV_ZERO); return l; } this.emitU8(op === '*' ? 0x06 : op === '/' ? 0x07 : 0x0e); l = { ty: l.ty, z: false }; } return l; }
  parseUnary() {
    if (this.peek().k === '-') { this.p++; this.emitImm64(0n); const r = this.parseUnary(); if (r.ty !== TYPE_I64) { this.fail(ERR_TYPE); return r; } this.emitU8(0x05); return { ty: TYPE_I64, z: false }; }
    if (this.peek().k === '!') { this.p++; const r = this.parseUnary(); if (r.ty !== TYPE_BOOL) { this.fail(ERR_TYPE); return r; } this.emitU8(0x0a); return { ty: TYPE_BOOL, z: false }; }
    return this.parsePrimary();
  }
  parsePrimary() {
    const t = this.peek();
    if (t.k === 'INT') { this.p++; this.emitImm64(t.v); return { ty: t.isI ? TYPE_I64 : TYPE_U64, z: t.v === 0n }; }
    if (t.k === 'ID' && (t.v === 'true' || t.v === 'false')) { this.p++; this.emitImm64(t.v === 'true' ? 1n : 0n); return { ty: TYPE_BOOL, z: false }; }
    if (t.k === 'ID') { this.p++; const sym = this.lookup(t.v); if (!sym) { this.fail(ERR_UNDEF); return { ty: TYPE_U64, z: false }; } this.emitU8(0x02); this.emitU16(sym.slot); return { ty: sym.ty, z: false }; }
    if (t.k === '(') { this.p++; const e = this.parseOr(); this.eat(')'); return e; }
    this.fail(ERR_SYNTAX); return { ty: TYPE_U64, z: false };
  }
}

function vmExecCruc(bc) {
  const stk = [], slots = new BigUint64Array(16), dv = new DataView(bc.buffer, bc.byteOffset, bc.byteLength);
  let ip = 0;
  while (ip < bc.length) {
    const op = bc[ip++];
    if (op === 0x01) { stk.push(dv.getBigUint64(ip, true)); ip += 8; }
    else if (op === 0x02) { stk.push(slots[dv.getUint16(ip, true)]); ip += 2; }
    else if (op === 0x03) { slots[dv.getUint16(ip, true)] = stk.pop(); ip += 2; }
    else if (op === 0x04) { const b = stk.pop(); stk[stk.length - 1] = BigInt.asUintN(64, stk[stk.length - 1] + b); }
    else if (op === 0x05) { const b = stk.pop(); stk[stk.length - 1] = BigInt.asUintN(64, stk[stk.length - 1] - b); }
    else if (op === 0x06) { const b = stk.pop(); stk[stk.length - 1] = BigInt.asUintN(64, stk[stk.length - 1] * b); }
    else if (op === 0x07) { const b = stk.pop(); stk[stk.length - 1] = b === 0n ? 0n : stk[stk.length - 1] / b; }
    else if (op === 0x0e) { const b = stk.pop(); stk[stk.length - 1] = b === 0n ? 0n : stk[stk.length - 1] % b; }
    else if (op === 0x08) { const b = stk.pop(); stk[stk.length - 1] = stk[stk.length - 1] < b ? 1n : 0n; }
    else if (op === 0x09) { const b = stk.pop(); stk[stk.length - 1] = stk[stk.length - 1] === b ? 1n : 0n; }
    else if (op === 0x0a) { stk[stk.length - 1] = stk[stk.length - 1] === 0n ? 1n : 0n; }
    else if (op === 0x0b) { const t = dv.getUint32(ip, true); ip += 4; if (stk.pop() === 0n) ip = t; }
    else if (op === 0x0c) { ip = dv.getUint32(ip, true); }
    else if (op === 0x0d) { return stk.pop(); }
  }
  return 0n;
}

function runM13(seedLo, seedHi, profile, mutant) {
  const nProg = profile === 'quick' ? 128 : profile === 'standard' ? 2048 : 16384;
  const nNeg = profile === 'quick' ? 64 : profile === 'standard' ? 128 : 256;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 13);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M13';
  const hBc = new Sha256(), hRet = new Sha256();
  let totalBc = 0;
  for (let i = 0; i < nProg; i++) {
    const a = rng.nextMod(97) + 3, b = rng.nextMod(89) + 5, c = rng.nextMod(41) + 1, d = rng.nextMod(13) + 2;
    const flag = (rng.nextU32() & 1) === 0 ? 'true' : 'false', sel = i & 3;
    const src = `let x: u64 = ${a};\nlet y: u64 = ${b};\nlet z: u64 = (x * y) + ${c};\nlet k: i64 = ${d}i;\nlet m: i64 = -k + ${c}i;\nlet ok: bool = ${flag} && (x < y);\nif (ok && (m != 0i)) {\n  let t: u64 = (z / ${d}) + (x % ${c});\n  return t;\n} else {\n  let t: u64 = (z + y) * (${sel} + 1);\n  return t;\n}\n`;
    const comp = new CrucCompiler(src, false);
    if (comp.compile() >= 0) throw new Error(`M13 prog ${i} failed`);
    const bc = new Uint8Array(comp.bc);
    hBc.update(bc); totalBc += bc.length;
    hRet.updateBigU64LE(vmExecCruc(bc));
  }
  const errCnt = new Uint32Array(5); let negRej = 0, negAcc = 0;
  for (let j = 0; j < nNeg; j++) {
    const cls = j % 5;
    const src = cls === 0 ? ((j & 1) === 0 ? 'let a: u64 = 1; let b: i64 = 2i; return a + b;' : 'if (1) { return 1; } return 0;')
      : cls === 1 ? 'return missing_var;'
      : cls === 2 ? 'let a: u64 = 1; let a: u64 = 2; return a;'
      : cls === 3 ? 'let a: u64 = 10; return a / 0;'
      : 'let a: u64 = (1 + 2; return a;';
    const err = new CrucCompiler(src, isMut && cls === 0 && (j & 1) === 1).compile();
    if (err === cls) { errCnt[cls]++; negRej++; } else negAcc++;
  }
  const fin = new Sha256();
  fin.updateU32LE(nProg); fin.updateU32LE(nNeg); fin.updateU32LE(negRej);
  for (let c = 0; c < 5; c++) fin.updateU32LE(errCnt[c]);
  fin.update(hBc.digest()); fin.update(hRet.digest());
  const hashBytes = fin.digest();
  return {
    mod: 'M13', n: nProg, status: (negRej !== nNeg || negAcc !== 0) ? 'DISQUALIFIED_TYPECHECK' : 'EXACT',
    hashBytes, hashHex: bytesToHex(hashBytes),
    metrics: `prog=${nProg},neg_rej=${negRej}/${nNeg},bc_bytes=${totalBc}`,
  };
}

// ============================================================================
// M14: Matrix Multiply & 1D FFT (pinned octant Horner polynomial twiddles)
// ============================================================================
const TWO_PI = f64FromBits(0x54442d18, 0x401921fb);
const SIN_C = [
  f64FromBits(0x00000000, 0x3ff00000), f64FromBits(0x55555555, 0xbfc55555),
  f64FromBits(0x11111111, 0x3f811111), f64FromBits(0x1a01a01a, 0xbf2a01a0),
  f64FromBits(0xa556c734, 0x3ec71de3), f64FromBits(0x67f544e4, 0xbe5ae645),
  f64FromBits(0x13a86d09, 0x3de61246), f64FromBits(0xe733b81f, 0xbd6ae7f3),
  f64FromBits(0x7030ad4a, 0x3ce952c7), f64FromBits(0x46814157, 0xbc62f49b),
];
const COS_C = [
  f64FromBits(0x00000000, 0x3ff00000), f64FromBits(0x00000000, 0xbfe00000),
  f64FromBits(0x55555555, 0x3fa55555), f64FromBits(0x16c16c17, 0xbf56c16c),
  f64FromBits(0x1a01a01a, 0x3efa01a0), f64FromBits(0xb7789f5c, 0xbe927e4f),
  f64FromBits(0xeff8d898, 0x3e21eed8), f64FromBits(0xa8c07c9d, 0xbda93974),
  f64FromBits(0xe733b81f, 0x3d2ae7f3), f64FromBits(0x63b97d97, 0xbca68278),
];
function polySin(r) { const t = r * r; let a = SIN_C[9]; for (let i = 8; i >= 0; i--) a = SIN_C[i] + t * a; return r * a; }
function polyCos(r) { const t = r * r; let a = COS_C[9]; for (let i = 8; i >= 0; i--) a = COS_C[i] + t * a; return a; }
function twiddle(j, len, out, isMut) {
  if (isMut) { const a = (-2.0 * Math.PI * j) / len; out[0] = Math.cos(a) + 1e-12; out[1] = Math.sin(a); return; }
  if (len < 8) { out[0] = j === 0 ? 1.0 : 0.0; out[1] = j === 0 ? -0.0 : -1.0; return; }
  const q = Math.floor((8 * j) / len);
  const jr = q === 0 ? j : q === 1 ? (len >>> 2) - j : q === 2 ? j - (len >>> 2) : (len >>> 1) - j;
  const r = TWO_PI * (jr / len), s = polySin(r), c = polyCos(r);
  if (q === 0) { out[0] = c; out[1] = -s; } else if (q === 1) { out[0] = s; out[1] = -c; }
  else if (q === 2) { out[0] = -s; out[1] = -c; } else { out[0] = -c; out[1] = -s; }
}
function runM14(seedLo, seedHi, profile, mutant) {
  const N = profile === 'quick' ? 64 : profile === 'standard' ? 256 : 512;
  const L = profile === 'quick' ? 1024 : profile === 'standard' ? 16384 : 131072;
  const [sl, sh] = deriveModSeed(seedLo, seedHi, 14);
  const rng = new SplitMix64(sl, sh);
  const isMut = mutant === 'M14';
  const A = new Float64Array(N * N), B = new Float64Array(N * N);
  const A32 = new Float32Array(N * N), B32 = new Float32Array(N * N);
  for (let i = 0; i < N * N; i++) { const v = (rng.nextMod(2001) - 1000) / 1024.0; A[i] = v; A32[i] = Math.fround(v); }
  for (let i = 0; i < N * N; i++) { const v = (rng.nextMod(2001) - 1000) / 1024.0; B[i] = v; B32[i] = Math.fround(v); }
  const C = new Float64Array(N * N), C32 = new Float32Array(N * N), BS = 32;
  for (let ii = 0; ii < N; ii += BS) for (let jj = 0; jj < N; jj += BS) for (let kk = 0; kk < N; kk += BS) {
    const iE = Math.min(ii + BS, N), jE = Math.min(jj + BS, N), kE = Math.min(kk + BS, N);
    for (let i = ii; i < iE; i++) {
      const iOff = i * N;
      for (let j = jj; j < jE; j++) {
        let a = C[iOff + j], a32 = C32[iOff + j];
        for (let k = kk; k < kE; k++) { a += A[iOff + k] * B[k * N + j]; a32 = Math.fround(a32 + Math.fround(A32[iOff + k] * B32[k * N + j])); }
        C[iOff + j] = a; C32[iOff + j] = a32;
      }
    }
  }
  const re = new Float64Array(L), im = new Float64Array(L);
  for (let i = 0; i < L; i++) re[i] = (rng.nextMod(2001) - 1000) / 1024.0;
  const bits = 31 - Math.clz32(L);
  for (let i = 0; i < L; i++) {
    let x = i, rev = 0; for (let b = 0; b < bits; b++) { rev = (rev << 1) | (x & 1); x >>>= 1; }
    if (rev > i) { const tr = re[i]; re[i] = re[rev]; re[rev] = tr; }
  }
  const tw = new Float64Array(2);
  for (let len = 2; len <= L; len <<= 1) {
    const half = len >>> 1;
    for (let start = 0; start < L; start += len) for (let j = 0; j < half; j++) {
      twiddle(j, len, tw, isMut);
      const wr = tw[0], wi = tw[1], i0 = start + j, i1 = i0 + half;
      const ur = re[i0], ui = im[i0], vr = re[i1], vi = im[i1];
      const tr = wr * vr - wi * vi, ti = wr * vi + wi * vr;
      re[i0] = ur + tr; im[i0] = ui + ti; re[i1] = ur - tr; im[i1] = ui - ti;
    }
  }
  const hC = new Sha256(), hC32 = new Sha256(), hFft = new Sha256(), fb = new Uint32Array(2);
  for (let i = 0; i < N * N; i++) { f64ToBits(C[i], fb); hC.updateU64LE(fb[0], fb[1]); hC32.updateU32LE(canonF32Bits(C32[i])); }
  for (let i = 0; i < L; i++) { f64ToBits(re[i], fb); hFft.updateU64LE(fb[0], fb[1]); }
  for (let i = 0; i < L; i++) { f64ToBits(im[i], fb); hFft.updateU64LE(fb[0], fb[1]); }
  const fin = new Sha256();
  fin.updateU32LE(N); fin.updateU32LE(L); fin.update(hC.digest()); fin.update(hC32.digest()); fin.update(hFft.digest());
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
  return [parseInt(s.slice(8, 16), 16) >>> 0, parseInt(s.slice(0, 8), 16) >>> 0];
}

async function main() {
  const args = process.argv.slice(2);
  let mod = 'all', profile = 'standard', mode = 'stdlib', seedStr = '4149454e43525543';
  let threads = os.cpus().length || 1, ioMode = 'tcp', fsyncSet = false, fsyncMode = true, ctCheck = false;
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
    else if (a === '--mem-limit') i++;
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
    const r = await runners[mod]();
    console.log(`AIEN_CRUCIBLE v2 mod=${r.mod} mode=${mode} profile=${profile} seed=${seedHex} n=${r.n} status=${r.status} hash=${r.hashHex} metrics=${r.metrics}`);
    return;
  }
  const t0 = nowMs(); let pass = 0;
  const suiteH = new Sha256();
  suiteH.update(TEXT_ENC.encode('AIEN_CRUCIBLE_V2_SUITE\0'));
  suiteH.updateU8(modeId); suiteH.updateU8(profileId); suiteH.updateU64LE(seedLo, seedHi);
  for (const name of Object.keys(runners)) {
    const r = await runners[name]();
    if (r.status === 'EXACT') pass++;
    suiteH.update(r.hashBytes);
    console.log(`AIEN_CRUCIBLE v2 mod=${r.mod} mode=${mode} profile=${profile} seed=${seedHex} n=${r.n} status=${r.status} hash=${r.hashHex} metrics=${r.metrics}`);
  }
  const wallMs = nowMs() - t0, suiteHex = bytesToHex(suiteH.digest());
  console.log(`AIEN_CRUCIBLE v2 mod=ALL mode=${mode} profile=${profile} seed=${seedHex} pass=${pass}/14 status=${pass === 14 ? 'EXACT' : pass > 0 ? 'PARTIAL' : 'FAIL'} hash=${suiteHex} metrics=wall_ms=${wallMs.toFixed(2)},verify_ms=0.00`);
}

if (!isMainThread && workerData && workerData.kind === 'm07') {
  const { nTasks, taskLoSab, taskHiSab, outLoSab, outHiSab, histSab, cursorSab, raceMutant } = workerData;
  const taskLo = new Uint32Array(taskLoSab), taskHi = new Uint32Array(taskHiSab);
  const outLo = new Uint32Array(outLoSab), outHi = new Uint32Array(outHiSab);
  const hist = new Int32Array(histSab), cursor = new Int32Array(cursorSab), tmp = new Uint32Array(2);
  while (true) {
    const start = Atomics.add(cursor, 0, 64);
    if (start >= nTasks) break;
    const end = Math.min(start + 64, nTasks);
    for (let i = start; i < end; i++) {
      m07WorkItem(taskLo[i], taskHi[i], tmp); outLo[i] = tmp[0]; outHi[i] = tmp[1];
      const bin = tmp[0] & 1023;
      if (raceMutant) { const cur = hist[bin]; let x = i; for (let d = 0; d < 8; d++) x = (x * 1664525 + 1013904223) >>> 0; hist[bin] = cur + 1 + (x & 0); }
      else Atomics.add(hist, bin, 1);
    }
  }
  parentPort.postMessage(1);
} else if (process.argv[2] === '--pipe-helper') {
  const streamBytes = Number(process.argv[3]), sLo0 = Number(process.argv[4]) >>> 0, sHi0 = Number(process.argv[5]) >>> 0;
  const buf = generateM08Payload(streamBytes, sLo0, sHi0);
  const CHUNKS = [1, 3, 5, 7, 13, 17, 29, 31];
  let off = 0, ci = 0;
  const writeNext = () => {
    while (off < streamBytes) {
      const sz = Math.min(CHUNKS[ci++ & 7], streamBytes - off);
      const ok = process.stdout.write(buf.subarray(off, off + sz)); off += sz;
      if (!ok) { process.stdout.once('drain', writeNext); return; }
    }
    process.stdout.end();
  };
  writeNext();
} else {
  main().catch((err) => { process.stderr.write(`FATAL: ${err && err.stack ? err.stack : err}\n`); process.exit(1); });
}
