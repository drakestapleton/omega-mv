// SPDX-License-Identifier: LicenseRef-SRCL-1.3
// Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
// AIEN Crucible v1.0 - JavaScript competitor for Node.js v22 & Deno v2 (zero external modules).
// Run: node crucible.mjs [N_FRAMES] | deno run crucible.mjs [N_FRAMES]
const SH_K = new Uint32Array([
  0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
  0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
  0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
  0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
  0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
  0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
  0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
  0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
]);

const M64 = 0xffffffffffffffffn;
const C_GAMMA = 0x9e3779b97f4a7c15n;
const C_M1    = 0xbf58476d1ce4e5b9n;
const C_M2    = 0x94d049bb133111ebn;
const E2M1 = new BigUint64Array([
  0n,2n,4n,6n,8n,12n,16n,24n,
  0n,M64-1n,M64-3n,M64-5n,M64-7n,M64-11n,M64-15n,M64-23n
]);

const shW = new Uint32Array(64);
const shH = new Uint32Array(8);
const shPad = new Uint8Array(128);

function rotr32(x, n) { return ((x >>> n) | (x << (32 - n))) >>> 0; }

function sha256Compress(data, off) {
  for (let i = 0; i < 16; i++) {
    const o = off + (i << 2);
    shW[i] = ((data[o] << 24) | (data[o+1] << 16) | (data[o+2] << 8) | data[o+3]) >>> 0;
  }
  for (let i = 16; i < 64; i++) {
    const w15 = shW[i-15], w2 = shW[i-2];
    const s0 = (rotr32(w15, 7) ^ rotr32(w15, 18) ^ (w15 >>> 3)) >>> 0;
    const s1 = (rotr32(w2, 17) ^ rotr32(w2, 19) ^ (w2 >>> 10)) >>> 0;
    shW[i] = (shW[i-16] + s0 + shW[i-7] + s1) >>> 0;
  }
  let a=shH[0], b=shH[1], c=shH[2], d=shH[3], e=shH[4], f=shH[5], g=shH[6], hv=shH[7];
  for (let i = 0; i < 64; i++) {
    const s1 = (rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25)) >>> 0;
    const ch = ((e & f) ^ ((~e) & g)) >>> 0;
    const t1 = (hv + s1 + ch + SH_K[i] + shW[i]) >>> 0;
    const s0 = (rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22)) >>> 0;
    const maj = ((a & b) ^ (a & c) ^ (b & c)) >>> 0;
    const t2 = (s0 + maj) >>> 0;
    hv=g; g=f; f=e; e=(d+t1)>>>0; d=c; c=b; b=a; a=(t1+t2)>>>0;
  }
  shH[0]=(shH[0]+a)>>>0; shH[1]=(shH[1]+b)>>>0; shH[2]=(shH[2]+c)>>>0; shH[3]=(shH[3]+d)>>>0;
  shH[4]=(shH[4]+e)>>>0; shH[5]=(shH[5]+f)>>>0; shH[6]=(shH[6]+g)>>>0; shH[7]=(shH[7]+hv)>>>0;
}

function sha256Bytes(data, n, out, outOff) {
  shH[0]=0x6a09e667; shH[1]=0xbb67ae85; shH[2]=0x3c6ef372; shH[3]=0xa54ff53a;
  shH[4]=0x510e527f; shH[5]=0x9b05688c; shH[6]=0x1f83d9ab; shH[7]=0x5be0cd19;
  const full = n >>> 6;
  for (let i = 0; i < full; i++) sha256Compress(data, i << 6);
  shPad.fill(0);
  const rem = n & 63;
  for (let i = 0; i < rem; i++) shPad[i] = data[(full << 6) + i];
  shPad[rem] = 0x80;
  const blks = rem >= 56 ? 2 : 1;
  const bits = BigInt(n) * 8n;
  const lp = blks * 64 - 8;
  for (let i = 0; i < 8; i++) shPad[lp + i] = Number((bits >> BigInt((7 - i) * 8)) & 255n);
  for (let i = 0; i < blks; i++) sha256Compress(shPad, i << 6);
  for (let i = 0; i < 8; i++) {
    const v = shH[i];
    out[outOff + i*4]   = (v >>> 24) & 255;
    out[outOff + i*4+1] = (v >>> 16) & 255;
    out[outOff + i*4+2] = (v >>> 8) & 255;
    out[outOff + i*4+3] = v & 255;
  }
}

function sm64Mix(z) {
  z = ((z ^ (z >> 30n)) * C_M1) & M64;
  z = ((z ^ (z >> 27n)) * C_M2) & M64;
  return (z ^ (z >> 31n)) & M64;
}

function clz64(x) {
  const hi = Number((x >> 32n) & 0xffffffffn) >>> 0;
  if (hi !== 0) return Math.clz32(hi);
  return 32 + Math.clz32(Number(x & 0xffffffffn) >>> 0);
}

function ctz64(x) {
  const lo = Number(x & 0xffffffffn) >>> 0;
  if (lo !== 0) return 31 - Math.clz32((lo & -lo) >>> 0);
  const hi = Number((x >> 32n) & 0xffffffffn) >>> 0;
  return 32 + (31 - Math.clz32((hi & -hi) >>> 0));
}

function putU64LE(dst, off, v) {
  for (let i = 0; i < 8; i++) dst[off + i] = Number((v >> BigInt(i * 8)) & 255n);
}

function getBits(pay, bp, nb) {
  const bi = bp >>> 3, sh = bp & 7;
  const v = pay[bi] | (pay[bi+1] << 8) | (pay[bi+2] << 16);
  return (v >>> sh) & ((1 << nb) - 1);
}

const vmOp = new Uint8Array(16);
const vmIm = new BigUint64Array(16);
function runVM16(kh, kl) {
  const x = kh ^ kl;
  for (let i = 0; i < 8; i++) {
    vmOp[i]     = Number((kh >> BigInt(i * 8)) & 15n);
    vmOp[i + 8] = Number((kl >> BigInt(i * 8)) & 15n);
    vmIm[i]     = (x >> BigInt(i * 4)) & 255n;
    vmIm[i + 8] = vmIm[i];
  }
  vmOp[15] = 15;
  let r0 = kh, r1 = kl;
  let r2 = r0 ^ ((2n * C_GAMMA) & M64), r3 = r1 ^ ((3n * C_GAMMA) & M64);
  let r4 = r2 ^ ((4n * C_GAMMA) & M64), r5 = r3 ^ ((5n * C_GAMMA) & M64);
  let r6 = r4 ^ ((6n * C_GAMMA) & M64), r7 = r5 ^ ((7n * C_GAMMA) & M64);
  let ip = 0;
  for (let steps = 0; steps < 64; steps++) {
    const o = vmOp[ip & 15];
    const imm = vmIm[ip & 15];
    switch (o) {
      case 0: r0 = (r0 + r1 + imm) & M64; ip++; break;
      case 1: r1 = (((r1 - r2) & M64) ^ imm) & M64; ip++; break;
      case 2: { const s = (imm & 31n) + 1n; const t = r2 ^ r3; r2 = ((t << s) | (t >> (64n - s))) & M64; ip++; break; }
      case 3: { const s = (imm & 31n) + 1n; const t = (r3 + r4) & M64; r3 = ((t >> s) | (t << (64n - s))) & M64; ip++; break; }
      case 4: r4 = (r4 * (r5 | 1n)) & M64; ip++; break;
      case 5: r5 = ((r5 ^ (r6 >> (imm & 7n))) + imm) & M64; ip++; break;
      case 6: r6 = (r6 + (r7 & 65535n) + imm) & M64; ip++; break;
      case 7: r7 = ((r7 ^ r0) + BigInt(clz64(r1 | 1n))) & M64; ip++; break;
      case 8: r0 = ((r0 ^ r4) + BigInt(ctz64(r2 | 1n))) & M64; ip++; break;
      case 9: r1 = (r1 + (r3 ^ r6)) & M64; ip++; break;
      case 10: { const t = r0; r0 = r2; r2 = r4; r4 = r6; r6 = t ^ imm; ip++; break; }
      case 11: { const t = r1; r1 = r3; r3 = r5; r5 = r7; r7 = (t + imm) & M64; ip++; break; }
      case 12: r2 = r0 < r1 ? ((r2 + imm) & M64) : (r2 ^ imm); ip++; break;
      case 13: r3 = ((r3 ^ (r3 >> 17n)) * C_M1) & M64; ip++; break;
      case 14: ip = (r0 & 3n) !== 0n ? ((ip + 1 + Number(imm & 3n)) & 15) : ((ip + 1) & 15); break;
      default: return r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7;
    }
  }
  return r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7;
}

function sort128(kh, kl, m) {
  if (m <= 1) return;
  const qLo = new Int32Array(128), qHi = new Int32Array(128);
  qLo[0] = 0; qHi[0] = m - 1;
  let sp = 1;
  while (sp > 0) {
    let lo = qLo[--sp], hi = qHi[sp];
    while (lo + 24 < hi) {
      const mid = (lo + hi) >>> 1;
      if (kh[mid] < kh[lo] || (kh[mid] === kh[lo] && kl[mid] < kl[lo])) {
        let th=kh[lo], tl=kl[lo]; kh[lo]=kh[mid]; kl[lo]=kl[mid]; kh[mid]=th; kl[mid]=tl;
      }
      if (kh[hi] < kh[mid] || (kh[hi] === kh[mid] && kl[hi] < kl[mid])) {
        let th=kh[mid], tl=kl[mid]; kh[mid]=kh[hi]; kl[mid]=kl[hi]; kh[hi]=th; kl[hi]=tl;
        if (kh[mid] < kh[lo] || (kh[mid] === kh[lo] && kl[mid] < kl[lo])) {
          th=kh[lo]; tl=kl[lo]; kh[lo]=kh[mid]; kl[lo]=kl[mid]; kh[mid]=th; kl[mid]=tl;
        }
      }
      const ph = kh[mid], pl = kl[mid];
      let i = lo, j = hi;
      for (;;) {
        while (kh[i] < ph || (kh[i] === ph && kl[i] < pl)) i++;
        while (kh[j] > ph || (kh[j] === ph && kl[j] > pl)) j--;
        if (i >= j) break;
        const th=kh[i], tl=kl[i]; kh[i]=kh[j]; kl[i]=kl[j]; kh[j]=th; kl[j]=tl;
        i++; j--;
      }
      if (j - lo < hi - j) {
        if (j + 1 < hi) { qLo[sp] = j + 1; qHi[sp] = hi; sp++; }
        hi = j;
      } else {
        if (lo < j) { qLo[sp] = lo; qHi[sp] = j; sp++; }
        lo = j + 1;
      }
    }
    for (let k = lo + 1; k <= hi; k++) {
      const th = kh[k], tl = kl[k];
      let j = k;
      while (j > lo && (kh[j-1] > th || (kh[j-1] === th && kl[j-1] > tl))) {
        kh[j] = kh[j-1]; kl[j] = kl[j-1]; j--;
      }
      kh[j] = th; kl[j] = tl;
    }
  }
}

const rawArg = typeof Deno !== "undefined" ? Deno.args[0] : process.argv[2];
const nFrames = rawArg ? parseInt(rawArg, 10) : 262144;

const peq = new BigUint64Array(256);
let seed = 0x4149454e43525543n;
for (let i = 0; i < 256; i++) { seed = (seed + C_GAMMA) & M64; peq[i] = sm64Mix(seed); }

const keyHi = new BigUint64Array(nFrames);
const keyLo = new BigUint64Array(nFrames);
const pay = new Uint8Array(256);
const dec = new Uint8Array(16);
let mValid = 0, fOvf = 0, fOob = 0, fTag = 0;

for (let f = 0; f < nFrames; f++) {
  seed = (seed + C_GAMMA) & M64;
  const w0 = sm64Mix(seed);
  for (let wi = 0; wi < 31; wi++) {
    seed = (seed + C_GAMMA) & M64;
    putU64LE(pay, wi * 8, sm64Mix(seed));
  }
  let hdrOff = w0 & 15n;
  let hdrLen = 64n + ((w0 >> 4n) & 127n);
  let hdrTag = (w0 >> 12n) & 3n;
  if (f % 17 === 3) { hdrOff = 0xfffffffffffffff8n; hdrLen = 24n; hdrTag = 1n; }
  else if (f % 19 === 5) { hdrOff = 200n; hdrLen = 80n; hdrTag = 2n; }
  else if (f % 23 === 7) { hdrTag = 4n + BigInt(f & 3); }

  if (hdrOff > M64 - hdrLen) { fOvf++; continue; }
  const hdrEnd = hdrOff + hdrLen;
  if (hdrEnd > 248n) { fOob++; continue; }
  if (hdrTag >= 4n) { fTag++; continue; }

  const hoff = Number(hdrOff), rend = Number(hdrEnd);
  let bp = hoff * 8 + (f & 7);
  let rans = 65536 | pay[hoff] | (pay[hoff+1] << 8);
  let rpos = hoff + 2;
  let s1 = hdrTag;
  for (let i = 0; i < 16; i++) {
    const flg = getBits(pay, bp, 1); bp += 1;
    const nib = getBits(pay, bp, 4); bp += 4;
    const v16 = (nib | 16) >>> 0;
    const q = 31 - Math.clz32((v16 & -v16) >>> 0);
    const r4 = getBits(pay, bp, 4); bp += 4;
    const rice = (q << 4) | r4;
    const rlow = rans & 4095;
    const sym = rlow >>> 8;
    rans = 256 * (rans >>> 12) + (rlow - (sym << 8));
    while (rans < 65536) {
      if (rpos >= rend) rpos = hoff;
      rans = ((rans << 8) | pay[rpos++]) >>> 0;
    }
    const db = (rice ^ (sym << 4) ^ (flg * 90)) & 255;
    dec[i] = db;
    s1 = (((s1 * 1315423911n) & M64) ^ BigInt(db) ^ BigInt(rans & 255)) & M64;
  }

  let pv = M64, mv = 0n, sc = 64n, cls = 0n;
  for (let p = hoff; p < rend; p++) {
    const b = pay[p];
    const eqv = peq[b];
    const xv = eqv | mv;
    const xh = ((((eqv & pv) + pv) & M64) ^ pv) | eqv;
    const ph = mv | ((~(xh | pv)) & M64);
    const mh = pv & xh;
    if ((ph >> 63n) & 1n) sc = (sc + 1n) & M64;
    else if ((mh >> 63n) & 1n) sc = (sc - 1n) & M64;
    const ph2 = ((ph << 1n) | 1n) & M64;
    const mh2 = (mh << 1n) & M64;
    pv = mh2 | ((~(xv | ph2)) & M64);
    mv = ph2 & xv;
    const bb = BigInt(b);
    cls = (((cls << 5n) & M64) ^ cls ^ bb ^ (bb >> 4n)) & M64;
  }
  const s3 = (pv ^ mv ^ ((sc * C_GAMMA) & M64) ^ cls) & M64;

  const shift = BigInt(pay[hoff] & 7);
  let dot = 0n;
  const base = hoff + 2;
  for (let i = 0; i < 16; i++) {
    const pb = pay[base + i];
    const j0 = i * 2, j1 = j0 + 1;
    const a0 = BigInt((dec[j0 & 15] ^ ((j0 * 17) & 255)) - 128) & M64;
    const a1 = BigInt((dec[j1 & 15] ^ ((j1 * 17) & 255)) - 128) & M64;
    dot = (dot + (((E2M1[pb & 15] << shift) & M64) * a0) + (((E2M1[pb >>> 4] << shift) & M64) * a1)) & M64;
  }
  let qv = (dot ^ s1) & 65535n, pv4 = (s3 ^ hdrLen) & 65535n;
  for (let step = 0; step < 4; step++) {
    pv4 = (pv4 - (qv >> 2n)) & M64;
    qv = (qv + (pv4 >> 1n) + (dot & 63n)) & M64;
  }
  const s4 = (dot ^ ((qv * C_M1) & M64) ^ ((pv4 * C_M2) & M64)) & M64;
  keyHi[mValid] = s1 ^ s3;
  keyLo[mValid] = s4 ^ ((BigInt(f) << 32n) | hdrLen);
  mValid++;
}

let fCyc = 0, s5Gh = 0n;
if (mValid > 0) {
  const gNext = new Int32Array(mValid);
  const gState = new Uint8Array(mValid);
  const gStk = new Int32Array(mValid);
  const mvB = BigInt(mValid);
  for (let k = 0; k < mValid; k++) gNext[k] = Number((keyHi[k] ^ keyLo[k]) % mvB);
  for (let u = 0; u < mValid; u++) {
    if (gState[u] === 0) {
      let sp = 0, cur = u;
      while (gState[cur] === 0) {
        gState[cur] = 1;
        gStk[sp++] = cur;
        cur = gNext[cur];
      }
      if (gState[cur] === 1) {
        let cnode = cur, clen = 0;
        for (;;) {
          clen++;
          s5Gh = (s5Gh + ((BigInt(cnode) * C_GAMMA) & M64)) & M64;
          cnode = gNext[cnode];
          if (cnode === cur) break;
        }
        fCyc += clen;
      }
      while (sp > 0) gState[gStk[--sp]] = 2;
    }
  }
  sort128(keyHi, keyLo, mValid);
}

let s6Xor = 0n;
for (let k = 0; k < mValid; k++) {
  const vo = runVM16(keyHi[k], keyLo[k]);
  keyLo[k] ^= vo;
  s6Xor ^= vo;
}

const nBlks = Math.floor((mValid + 63) / 64);
const shLeaf = new Uint8Array(64 + nBlks * 32);
putU64LE(shLeaf, 0,  BigInt(nFrames));
putU64LE(shLeaf, 8,  BigInt(mValid));
putU64LE(shLeaf, 16, BigInt(fOvf));
putU64LE(shLeaf, 24, BigInt(fOob));
putU64LE(shLeaf, 32, BigInt(fTag));
putU64LE(shLeaf, 40, BigInt(fCyc));
putU64LE(shLeaf, 48, s5Gh);
putU64LE(shLeaf, 56, s6Xor);

const blk = new Uint8Array(1024);
for (let b = 0; b < nBlks; b++) {
  const base = b * 64;
  for (let j = 0; j < 64; j++) {
    const idx = base + j;
    if (idx < mValid) {
      putU64LE(blk, j * 16, keyHi[idx]);
      putU64LE(blk, j * 16 + 8, keyLo[idx]);
    } else {
      blk.fill(0, j * 16, j * 16 + 16);
    }
  }
  sha256Bytes(blk, 1024, shLeaf, 64 + b * 32);
}
const root = new Uint8Array(32);
sha256Bytes(shLeaf, shLeaf.length, root, 0);
let hex = "";
for (let i = 0; i < 32; i++) hex += root[i].toString(16).padStart(2, "0");
console.log(`AIEN_CRUCIBLE v1 n=${nFrames} valid=${mValid} ovf=${fOvf} oob=${fOob} tag=${fTag} cyc=${fCyc} root=${hex}`);
