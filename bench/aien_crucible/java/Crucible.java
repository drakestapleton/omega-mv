// AIEN Crucible v1.0 - Java 17 competitor (zero external libraries, pure-source SHA-256 & 128-bit sort).
// Compile: javac Crucible.java && java Crucible [N_FRAMES]
public final class Crucible {
    private static final int[] SH_K = {
        0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
        0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
        0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
        0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
        0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
        0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
        0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
        0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
    };
    private static final long[] E2M1 = {0,2,4,6,8,12,16,24, 0,-2,-4,-6,-8,-12,-16,-24};
    private static final long C_GAMMA = 0x9e3779b97f4a7c15L;
    private static final long C_M1    = 0xbf58476d1ce4e5b9L;
    private static final long C_M2    = 0x94d049bb133111ebL;

    private static void sha256Compress(int[] h, byte[] data, int off, int[] w) {
        for (int i = 0; i < 16; i++) {
            int o = off + i * 4;
            w[i] = ((data[o] & 255) << 24) | ((data[o+1] & 255) << 16) | ((data[o+2] & 255) << 8) | (data[o+3] & 255);
        }
        for (int i = 16; i < 64; i++) {
            int w15 = w[i-15], w2 = w[i-2];
            int s0 = Integer.rotateRight(w15, 7) ^ Integer.rotateRight(w15, 18) ^ (w15 >>> 3);
            int s1 = Integer.rotateRight(w2, 17) ^ Integer.rotateRight(w2, 19) ^ (w2 >>> 10);
            w[i] = w[i-16] + s0 + w[i-7] + s1;
        }
        int a=h[0], b=h[1], c=h[2], d=h[3], e=h[4], f=h[5], g=h[6], hv=h[7];
        for (int i = 0; i < 64; i++) {
            int s1 = Integer.rotateRight(e, 6) ^ Integer.rotateRight(e, 11) ^ Integer.rotateRight(e, 25);
            int ch = (e & f) ^ ((~e) & g);
            int t1 = hv + s1 + ch + SH_K[i] + w[i];
            int s0 = Integer.rotateRight(a, 2) ^ Integer.rotateRight(a, 13) ^ Integer.rotateRight(a, 22);
            int maj = (a & b) ^ (a & c) ^ (b & c);
            int t2 = s0 + maj;
            hv=g; g=f; f=e; e=d+t1; d=c; c=b; b=a; a=t1+t2;
        }
        h[0]+=a; h[1]+=b; h[2]+=c; h[3]+=d; h[4]+=e; h[5]+=f; h[6]+=g; h[7]+=hv;
    }

    private static void sha256Bytes(byte[] data, int n, byte[] out, int outOff, int[] w, byte[] pad) {
        int[] h = {0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19};
        int full = n >>> 6;
        for (int i = 0; i < full; i++) sha256Compress(h, data, i << 6, w);
        int rem = n & 63;
        java.util.Arrays.fill(pad, (byte)0);
        if (rem > 0) System.arraycopy(data, full << 6, pad, 0, rem);
        pad[rem] = (byte)0x80;
        int blks = rem >= 56 ? 2 : 1;
        long bits = ((long)n) * 8L;
        int lp = blks * 64 - 8;
        for (int i = 0; i < 8; i++) pad[lp + i] = (byte)((bits >>> ((7 - i) * 8)) & 255);
        for (int i = 0; i < blks; i++) sha256Compress(h, pad, i << 6, w);
        for (int i = 0; i < 8; i++) {
            int v = h[i];
            out[outOff + i*4]   = (byte)(v >>> 24);
            out[outOff + i*4+1] = (byte)(v >>> 16);
            out[outOff + i*4+2] = (byte)(v >>> 8);
            out[outOff + i*4+3] = (byte)v;
        }
    }

    private static long sm64Mix(long z) {
        z = (z ^ (z >>> 30)) * C_M1;
        z = (z ^ (z >>> 27)) * C_M2;
        return z ^ (z >>> 31);
    }

    private static long getBits(byte[] pay, int bp, int nb) {
        int bi = bp >>> 3, sh = bp & 7;
        long v = (pay[bi] & 255L) | ((pay[bi+1] & 255L) << 8) | ((pay[bi+2] & 255L) << 16);
        return (v >>> sh) & ((1L << nb) - 1L);
    }

    private static void putU64LE(byte[] dst, int off, long v) {
        for (int i = 0; i < 8; i++) dst[off + i] = (byte)(v >>> (i * 8));
    }

    private static boolean ltKey(long ah, long al, long bh, long bl) {
        int c = Long.compareUnsigned(ah, bh);
        return c != 0 ? c < 0 : Long.compareUnsigned(al, bl) < 0;
    }

    private static void sort128(long[] kh, long[] kl, int m) {
        if (m <= 1) return;
        int[] qLo = new int[128], qHi = new int[128];
        qLo[0] = 0; qHi[0] = m - 1;
        int sp = 1;
        while (sp > 0) {
            int lo = qLo[--sp], hi = qHi[sp];
            while (lo + 24 < hi) {
                int mid = (lo + hi) >>> 1;
                if (ltKey(kh[mid], kl[mid], kh[lo], kl[lo])) {
                    long th=kh[lo], tl=kl[lo]; kh[lo]=kh[mid]; kl[lo]=kl[mid]; kh[mid]=th; kl[mid]=tl;
                }
                if (ltKey(kh[hi], kl[hi], kh[mid], kl[mid])) {
                    long th=kh[mid], tl=kl[mid]; kh[mid]=kh[hi]; kl[mid]=kl[hi]; kh[hi]=th; kl[hi]=tl;
                    if (ltKey(kh[mid], kl[mid], kh[lo], kl[lo])) {
                        th=kh[lo]; tl=kl[lo]; kh[lo]=kh[mid]; kl[lo]=kl[mid]; kh[mid]=th; kl[mid]=tl;
                    }
                }
                long ph = kh[mid], pl = kl[mid];
                int i = lo, j = hi;
                for (;;) {
                    while (ltKey(kh[i], kl[i], ph, pl)) i++;
                    while (ltKey(ph, pl, kh[j], kl[j])) j--;
                    if (i >= j) break;
                    long th=kh[i], tl=kl[i]; kh[i]=kh[j]; kl[i]=kl[j]; kh[j]=th; kl[j]=tl;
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
            for (int k = lo + 1; k <= hi; k++) {
                long th = kh[k], tl = kl[k];
                int j = k;
                while (j > lo && ltKey(th, tl, kh[j-1], kl[j-1])) {
                    kh[j] = kh[j-1]; kl[j] = kl[j-1]; j--;
                }
                kh[j] = th; kl[j] = tl;
            }
        }
    }

    private static long runVM16(long kh, long kl, byte[] op, long[] im) {
        long x = kh ^ kl;
        for (int i = 0; i < 8; i++) {
            op[i]     = (byte)((kh >>> (i * 8)) & 15);
            op[i + 8] = (byte)((kl >>> (i * 8)) & 15);
            im[i]     = (x >>> (i * 4)) & 255L;
            im[i + 8] = im[i];
        }
        op[15] = 15;
        long r0 = kh, r1 = kl;
        long r2 = r0 ^ (2L * C_GAMMA), r3 = r1 ^ (3L * C_GAMMA);
        long r4 = r2 ^ (4L * C_GAMMA), r5 = r3 ^ (5L * C_GAMMA);
        long r6 = r4 ^ (6L * C_GAMMA), r7 = r5 ^ (7L * C_GAMMA);
        int ip = 0;
        for (int steps = 0; steps < 64; steps++) {
            int o = op[ip & 15] & 15;
            long imm = im[ip & 15];
            switch (o) {
                case 0: r0 = r0 + r1 + imm; ip++; break;
                case 1: r1 = (r1 - r2) ^ imm; ip++; break;
                case 2: r2 = Long.rotateLeft(r2 ^ r3, (int)(imm & 31) + 1); ip++; break;
                case 3: r3 = Long.rotateRight(r3 + r4, (int)(imm & 31) + 1); ip++; break;
                case 4: r4 = r4 * (r5 | 1L); ip++; break;
                case 5: r5 = (r5 ^ (r6 >>> (int)(imm & 7))) + imm; ip++; break;
                case 6: r6 = r6 + (r7 & 65535L) + imm; ip++; break;
                case 7: r7 = (r7 ^ r0) + Long.numberOfLeadingZeros(r1 | 1L); ip++; break;
                case 8: r0 = (r0 ^ r4) + Long.numberOfTrailingZeros(r2 | 1L); ip++; break;
                case 9: r1 = r1 + (r3 ^ r6); ip++; break;
                case 10: { long t = r0; r0 = r2; r2 = r4; r4 = r6; r6 = t ^ imm; ip++; break; }
                case 11: { long t = r1; r1 = r3; r3 = r5; r5 = r7; r7 = t + imm; ip++; break; }
                case 12: r2 = Long.compareUnsigned(r0, r1) < 0 ? (r2 + imm) : (r2 ^ imm); ip++; break;
                case 13: r3 = (r3 ^ (r3 >>> 17)) * C_M1; ip++; break;
                case 14: ip = (r0 & 3L) != 0 ? ((ip + 1 + (int)(imm & 3)) & 15) : ((ip + 1) & 15); break;
                default: return r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7;
            }
        }
        return r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7;
    }

    public static void main(String[] args) {
        int nFrames = args.length > 0 ? Integer.parseInt(args[0]) : 262144;
        long[] peq = new long[256];
        long seed = 0x4149454e43525543L;
        for (int i = 0; i < 256; i++) { seed += C_GAMMA; peq[i] = sm64Mix(seed); }

        long[] keyHi = new long[nFrames], keyLo = new long[nFrames];
        byte[] pay = new byte[256], dec = new byte[16];
        int mValid = 0;
        long fOvf = 0, fOob = 0, fTag = 0;

        for (int f = 0; f < nFrames; f++) {
            seed += C_GAMMA;
            long w0 = sm64Mix(seed);
            for (int wi = 0; wi < 31; wi++) {
                seed += C_GAMMA;
                putU64LE(pay, wi * 8, sm64Mix(seed));
            }
            long hdrOff = w0 & 15L;
            long hdrLen = 64L + ((w0 >>> 4) & 127L);
            long hdrTag = (w0 >>> 12) & 3L;
            if (f % 17 == 3) { hdrOff = 0xfffffffffffffff8L; hdrLen = 24L; hdrTag = 1L; }
            else if (f % 19 == 5) { hdrOff = 200L; hdrLen = 80L; hdrTag = 2L; }
            else if (f % 23 == 7) { hdrTag = 4L + (f & 3); }

            if (Long.compareUnsigned(hdrOff, -1L - hdrLen) > 0) { fOvf++; continue; }
            long hdrEnd = hdrOff + hdrLen;
            if (Long.compareUnsigned(hdrEnd, 248L) > 0) { fOob++; continue; }
            if (hdrTag >= 4L) { fTag++; continue; }

            int hoff = (int)hdrOff, rend = (int)hdrEnd;
            int bp = hoff * 8 + (f & 7);
            long rans = 65536L | (pay[hoff] & 255L) | ((pay[hoff+1] & 255L) << 8);
            int rpos = hoff + 2;
            long s1 = hdrTag;
            for (int i = 0; i < 16; i++) {
                long flg = getBits(pay, bp, 1); bp += 1;
                long nib = getBits(pay, bp, 4); bp += 4;
                long q = Long.numberOfTrailingZeros(nib | 16L);
                long r4 = getBits(pay, bp, 4); bp += 4;
                long rice = (q << 4) | r4;
                long rlow = rans & 4095L;
                long sym = rlow >>> 8;
                rans = 256L * (rans >>> 12) + (rlow - (sym << 8));
                while (rans < 65536L) {
                    if (rpos >= rend) rpos = hoff;
                    rans = (rans << 8) | (pay[rpos++] & 255L);
                }
                long db = (rice ^ (sym << 4) ^ (flg * 90L)) & 255L;
                dec[i] = (byte)db;
                s1 = (s1 * 1315423911L) ^ db ^ (rans & 255L);
            }

            long pv = -1L, mv = 0L, sc = 64L, cls = 0L;
            for (int p = hoff; p < rend; p++) {
                long b = pay[p] & 255L;
                long eqv = peq[(int)b];
                long xv = eqv | mv;
                long xh = (((eqv & pv) + pv) ^ pv) | eqv;
                long ph = mv | ~(xh | pv);
                long mh = pv & xh;
                if (ph < 0) sc++; else if (mh < 0) sc--;
                ph = (ph << 1) | 1L;
                mh = mh << 1;
                pv = mh | ~(xv | ph);
                mv = ph & xv;
                cls = (cls << 5) ^ cls ^ b ^ (b >>> 4);
            }
            long s3 = pv ^ mv ^ (sc * C_GAMMA) ^ cls;

            int shift = pay[hoff] & 7;
            long dot = 0L;
            int base = hoff + 2;
            for (int i = 0; i < 16; i++) {
                int pb = pay[base + i] & 255;
                int j0 = i * 2, j1 = j0 + 1;
                long a0 = ((dec[j0 & 15] & 255L) ^ ((j0 * 17L) & 255L)) - 128L;
                long a1 = ((dec[j1 & 15] & 255L) ^ ((j1 * 17L) & 255L)) - 128L;
                dot += (E2M1[pb & 15] << shift) * a0 + (E2M1[pb >>> 4] << shift) * a1;
            }
            long qv = (dot ^ s1) & 65535L, pv4 = (s3 ^ hdrLen) & 65535L;
            for (int step = 0; step < 4; step++) {
                pv4 -= (qv >>> 2);
                qv += (pv4 >>> 1) + (dot & 63L);
            }
            long s4 = dot ^ (qv * C_M1) ^ (pv4 * C_M2);
            keyHi[mValid] = s1 ^ s3;
            keyLo[mValid] = s4 ^ ((((long)f) << 32) | hdrLen);
            mValid++;
        }

        long fCyc = 0, s5Gh = 0;
        if (mValid > 0) {
            int[] gNext = new int[mValid], gStk = new int[mValid];
            byte[] gState = new byte[mValid];
            long mvL = mValid;
            for (int k = 0; k < mValid; k++) gNext[k] = (int)Long.remainderUnsigned(keyHi[k] ^ keyLo[k], mvL);
            for (int u = 0; u < mValid; u++) {
                if (gState[u] == 0) {
                    int sp = 0, cur = u;
                    while (gState[cur] == 0) {
                        gState[cur] = 1;
                        gStk[sp++] = cur;
                        cur = gNext[cur];
                    }
                    if (gState[cur] == 1) {
                        int cnode = cur;
                        long clen = 0;
                        for (;;) {
                            clen++;
                            s5Gh += ((long)cnode) * C_GAMMA;
                            cnode = gNext[cnode];
                            if (cnode == cur) break;
                        }
                        fCyc += clen;
                    }
                    while (sp > 0) gState[gStk[--sp]] = 2;
                }
            }
            sort128(keyHi, keyLo, mValid);
        }

        byte[] op = new byte[16];
        long[] im = new long[16];
        long s6Xor = 0;
        for (int k = 0; k < mValid; k++) {
            long vo = runVM16(keyHi[k], keyLo[k], op, im);
            keyLo[k] ^= vo;
            s6Xor ^= vo;
        }

        int nBlks = (mValid + 63) / 64;
        byte[] shLeaf = new byte[64 + nBlks * 32];
        putU64LE(shLeaf, 0,  nFrames);
        putU64LE(shLeaf, 8,  mValid);
        putU64LE(shLeaf, 16, fOvf);
        putU64LE(shLeaf, 24, fOob);
        putU64LE(shLeaf, 32, fTag);
        putU64LE(shLeaf, 40, fCyc);
        putU64LE(shLeaf, 48, s5Gh);
        putU64LE(shLeaf, 56, s6Xor);

        int[] w = new int[64];
        byte[] pad = new byte[128], blk = new byte[1024];
        for (int b = 0; b < nBlks; b++) {
            int base = b * 64;
            for (int j = 0; j < 64; j++) {
                int idx = base + j;
                if (idx < mValid) {
                    putU64LE(blk, j * 16, keyHi[idx]);
                    putU64LE(blk, j * 16 + 8, keyLo[idx]);
                } else {
                    for (int z = 0; z < 16; z++) blk[j * 16 + z] = 0;
                }
            }
            sha256Bytes(blk, 1024, shLeaf, 64 + b * 32, w, pad);
        }
        byte[] root = new byte[32];
        sha256Bytes(shLeaf, shLeaf.length, root, 0, w, pad);
        StringBuilder sb = new StringBuilder(160);
        sb.append("AIEN_CRUCIBLE v1 n=").append(nFrames).append(" valid=").append(mValid)
          .append(" ovf=").append(fOvf).append(" oob=").append(fOob)
          .append(" tag=").append(fTag).append(" cyc=").append(fCyc).append(" root=");
        final char[] hex = "0123456789abcdef".toCharArray();
        for (int i = 0; i < 32; i++) {
            int bv = root[i] & 255;
            sb.append(hex[bv >>> 4]).append(hex[bv & 15]);
        }
        System.out.println(sb);
    }
}
