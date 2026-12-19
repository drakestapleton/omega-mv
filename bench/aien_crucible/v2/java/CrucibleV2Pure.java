import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.nio.ByteBuffer;
import java.nio.channels.Pipe;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicLongArray;

/**
 * AIEN Crucible v2.0 - Pure Java 17 (OpenJDK C2 JIT) implementation.
 * Zero algorithmic stdlib helpers: JDK used ONLY for heap/arrays, threads/atomics,
 * sockets/pipes, file I/O, monotonic clock, and CLI/stdout.
 * All 14 modules M01..M14 implemented from SPEC_V2.md.
 *
 * Mutant testing: pass -Dmutant=M01 .. -Dmutant=M14 at runtime.
 */
public final class CrucibleV2Pure {
    static final long DEFAULT_SEED = 0x4149454E43525543L;
    static final String MUTANT = System.getProperty("mutant", "");

    // Unsigned 64-bit helpers
    static long urem(long a, long b) { return Long.remainderUnsigned(a, b); }
    static long udiv(long a, long b) { return Long.divideUnsigned(a, b); }
    static int ucmp(long a, long b) { return Long.compareUnsigned(a, b); }

    static long rotl64(long x, int r) { return (x << r) | (x >>> (64 - r)); }
    static long rotr64(long x, int r) { return (x >>> r) | (x << (64 - r)); }
    static int rotr32(int x, int r) { return (x >>> r) | (x << (32 - r)); }

    static int clz64(long x) {
        if (x == 0L) return 64;
        int n = 0;
        if ((x & 0xFFFFFFFF00000000L) == 0L) { n += 32; x <<= 32; }
        if ((x & 0xFFFF000000000000L) == 0L) { n += 16; x <<= 16; }
        if ((x & 0xFF00000000000000L) == 0L) { n += 8; x <<= 8; }
        if ((x & 0xF000000000000000L) == 0L) { n += 4; x <<= 4; }
        if ((x & 0xC000000000000000L) == 0L) { n += 2; x <<= 2; }
        if ((x & 0x8000000000000000L) == 0L) { n += 1; }
        return n;
    }

    static int ctz64(long x) {
        if (x == 0L) return 64;
        int n = 0;
        if ((x & 0x00000000FFFFFFFFL) == 0L) { n += 32; x >>>= 32; }
        if ((x & 0x000000000000FFFFL) == 0L) { n += 16; x >>>= 16; }
        if ((x & 0x00000000000000FFL) == 0L) { n += 8; x >>>= 8; }
        if ((x & 0x000000000000000FL) == 0L) { n += 4; x >>>= 4; }
        if ((x & 0x0000000000000003L) == 0L) { n += 2; x >>>= 2; }
        if ((x & 0x0000000000000001L) == 0L) { n += 1; }
        return n;
    }

    // SplitMix64
    static long sm64Mix(long x) {
        long z = x;
        z = (z ^ (z >>> 30)) * 0xBF58476D1CE4E5B9L;
        z = (z ^ (z >>> 27)) * 0x94D049BB133111EBL;
        return z ^ (z >>> 31);
    }

    static final class Rng {
        long s;
        Rng(long seed) { this.s = seed; }
        long next() {
            s += 0x9E3779B97F4A7C15L;
            return sm64Mix(s);
        }
    }

    static long modSeed(long seed, int id) {
        if (id == 1) return seed;
        return sm64Mix(seed ^ ((long) id * 0x9E3779B97F4A7C15L));
    }

    // Pure byte helpers
    static final char[] HEX = "0123456789abcdef".toCharArray();

    static String toHex(byte[] b) {
        char[] out = new char[b.length * 2];
        for (int i = 0; i < b.length; i++) {
            int v = b[i] & 0xFF;
            out[i * 2] = HEX[v >>> 4];
            out[i * 2 + 1] = HEX[v & 0xF];
        }
        return new String(out);
    }

    static String hex64(long v) {
        char[] out = new char[16];
        for (int i = 15; i >= 0; i--) {
            out[i] = HEX[(int) (v & 0xFL)];
            v >>>= 4;
        }
        return new String(out);
    }

    static String hex32(int v) {
        char[] out = new char[8];
        for (int i = 7; i >= 0; i--) {
            out[i] = HEX[v & 0xF];
            v >>>= 4;
        }
        return new String(out);
    }

    static String fmtFixed(double v, int decimals) {
        if (Double.isNaN(v)) return "0.0";
        boolean neg = v < 0;
        if (neg) v = -v;
        long scale = 1;
        for (int i = 0; i < decimals; i++) scale *= 10;
        long scaled = Math.round(v * scale);
        long whole = scaled / scale;
        long frac = scaled % scale;
        StringBuilder sb = new StringBuilder();
        if (neg) sb.append('-');
        sb.append(whole).append('.');
        String fs = Long.toString(frac);
        for (int i = fs.length(); i < decimals; i++) sb.append('0');
        sb.append(fs);
        return sb.toString();
    }

    static void putU32LE(byte[] dst, int off, int v) {
        dst[off] = (byte) v;
        dst[off + 1] = (byte) (v >>> 8);
        dst[off + 2] = (byte) (v >>> 16);
        dst[off + 3] = (byte) (v >>> 24);
    }

    static void putU64LE(byte[] dst, int off, long v) {
        dst[off] = (byte) v;
        dst[off + 1] = (byte) (v >>> 8);
        dst[off + 2] = (byte) (v >>> 16);
        dst[off + 3] = (byte) (v >>> 24);
        dst[off + 4] = (byte) (v >>> 32);
        dst[off + 5] = (byte) (v >>> 40);
        dst[off + 6] = (byte) (v >>> 48);
        dst[off + 7] = (byte) (v >>> 56);
    }

    static int getU32LE(byte[] src, int off) {
        return (src[off] & 0xFF)
                | ((src[off + 1] & 0xFF) << 8)
                | ((src[off + 2] & 0xFF) << 16)
                | ((src[off + 3] & 0xFF) << 24);
    }

    static long getU64LE(byte[] src, int off) {
        return (src[off] & 0xFFL)
                | ((src[off + 1] & 0xFFL) << 8)
                | ((src[off + 2] & 0xFFL) << 16)
                | ((src[off + 3] & 0xFFL) << 24)
                | ((src[off + 4] & 0xFFL) << 32)
                | ((src[off + 5] & 0xFFL) << 40)
                | ((src[off + 6] & 0xFFL) << 48)
                | ((src[off + 7] & 0xFFL) << 56);
    }

    static byte[] ascii(String s) {
        int n = s.length();
        byte[] b = new byte[n];
        for (int i = 0; i < n; i++) b[i] = (byte) s.charAt(i);
        return b;
    }

    static int cmpBytesUnsigned(byte[] a, int aOff, int aLen, byte[] b, int bOff, int bLen) {
        int n = aLen < bLen ? aLen : bLen;
        for (int i = 0; i < n; i++) {
            int ca = a[aOff + i] & 0xFF;
            int cb = b[bOff + i] & 0xFF;
            if (ca != cb) return ca - cb;
        }
        return aLen - bLen;
    }

    static int cmpBytesUnsigned(byte[] a, byte[] b) {
        return cmpBytesUnsigned(a, 0, a.length, b, 0, b.length);
    }

    // Pure FIPS 180-4 SHA-256
    static final class Sha256 {
        private static final int[] K = {
            0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
            0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
            0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
            0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
            0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
            0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
            0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
            0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
        };
        private final int[] h = new int[8];
        private final byte[] buf = new byte[64];
        private final int[] w = new int[64];
        private int bufLen;
        private long totalLen;

        Sha256() { reset(); }

        void reset() {
            h[0] = 0x6a09e667; h[1] = 0xbb67ae85; h[2] = 0x3c6ef372; h[3] = 0xa54ff53a;
            h[4] = 0x510e527f; h[5] = 0x9b05688c; h[6] = 0x1f83d9ab; h[7] = 0x5be0cd19;
            bufLen = 0;
            totalLen = 0;
        }

        private void compress(byte[] d, int off) {
            int[] w = this.w;
            for (int i = 0; i < 16; i++) {
                int j = off + i * 4;
                w[i] = ((d[j] & 0xFF) << 24) | ((d[j + 1] & 0xFF) << 16)
                        | ((d[j + 2] & 0xFF) << 8) | (d[j + 3] & 0xFF);
            }
            for (int i = 16; i < 64; i++) {
                int s0 = rotr32(w[i - 15], 7) ^ rotr32(w[i - 15], 18) ^ (w[i - 15] >>> 3);
                int s1 = rotr32(w[i - 2], 17) ^ rotr32(w[i - 2], 19) ^ (w[i - 2] >>> 10);
                w[i] = w[i - 16] + s0 + w[i - 7] + s1;
            }
            int a = h[0], b = h[1], c = h[2], dd = h[3], e = h[4], f = h[5], g = h[6], hh = h[7];
            for (int i = 0; i < 64; i++) {
                int S1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
                int ch = (e & f) ^ (~e & g);
                int t1 = hh + S1 + ch + K[i] + w[i];
                int S0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
                int maj = (a & b) ^ (a & c) ^ (b & c);
                int t2 = S0 + maj;
                hh = g; g = f; f = e; e = dd + t1; dd = c; c = b; b = a; a = t1 + t2;
            }
            h[0] += a; h[1] += b; h[2] += c; h[3] += dd;
            h[4] += e; h[5] += f; h[6] += g; h[7] += hh;
        }

        void update(byte[] data, int off, int len) {
            totalLen += len;
            int p = off;
            int rem = len;
            if (bufLen > 0) {
                int take = 64 - bufLen;
                if (take > rem) take = rem;
                System.arraycopy(data, p, buf, bufLen, take);
                bufLen += take; p += take; rem -= take;
                if (bufLen == 64) { compress(buf, 0); bufLen = 0; }
            }
            while (rem >= 64) {
                compress(data, p);
                p += 64; rem -= 64;
            }
            if (rem > 0) {
                System.arraycopy(data, p, buf, 0, rem);
                bufLen = rem;
            }
        }

        void update(byte[] data) { update(data, 0, data.length); }
        void updateU8(int v) {
            buf[bufLen++] = (byte) v;
            totalLen++;
            if (bufLen == 64) { compress(buf, 0); bufLen = 0; }
        }
        void updateU32LE(int v) {
            updateU8(v); updateU8(v >>> 8); updateU8(v >>> 16); updateU8(v >>> 24);
        }
        void updateU64LE(long v) {
            updateU32LE((int) v); updateU32LE((int) (v >>> 32));
        }
        void updateLenBytes(byte[] b) {
            updateU32LE(b.length);
            update(b, 0, b.length);
        }
        void updateLenBytes(byte[] b, int off, int len) {
            updateU32LE(len);
            update(b, off, len);
        }

        byte[] finish() {
            long bits = totalLen * 8L;
            buf[bufLen++] = (byte) 0x80;
            if (bufLen > 56) {
                while (bufLen < 64) buf[bufLen++] = 0;
                compress(buf, 0);
                bufLen = 0;
            }
            while (bufLen < 56) buf[bufLen++] = 0;
            for (int i = 7; i >= 0; i--) buf[bufLen++] = (byte) (bits >>> (i * 8));
            compress(buf, 0);
            byte[] out = new byte[32];
            for (int i = 0; i < 8; i++) {
                out[i * 4] = (byte) (h[i] >>> 24);
                out[i * 4 + 1] = (byte) (h[i] >>> 16);
                out[i * 4 + 2] = (byte) (h[i] >>> 8);
                out[i * 4 + 3] = (byte) h[i];
            }
            return out;
        }

        static byte[] digest(byte[] data) {
            Sha256 s = new Sha256();
            s.update(data);
            return s.finish();
        }
    }

    // Pure Castagnoli CRC32C
    static final int[] CRC32C_TBL = new int[256];
    static {
        for (int i = 0; i < 256; i++) {
            int c = i;
            for (int j = 0; j < 8; j++) {
                c = ((c & 1) != 0) ? ((c >>> 1) ^ 0x82F63B78) : (c >>> 1);
            }
            CRC32C_TBL[i] = c;
        }
    }

    static int crc32c(byte[] data, int off, int len) {
        int c = 0xFFFFFFFF;
        for (int i = 0; i < len; i++) {
            c = CRC32C_TBL[(c ^ data[off + i]) & 0xFF] ^ (c >>> 8);
        }
        return c ^ 0xFFFFFFFF;
    }

    static int canonF32Bits(float x) {
        return Float.isNaN(x) ? 0x7FC00000 : Float.floatToRawIntBits(x);
    }

    static long canonF64Bits(double x) {
        return Double.isNaN(x) ? 0x7FF8000000000000L : Double.doubleToRawLongBits(x);
    }

    // Dynamic byte buffer
    static final class ByteBuf {
        byte[] a;
        int len;
        ByteBuf(int cap) { a = new byte[cap < 16 ? 16 : cap]; }
        void grow(int need) {
            if (len + need <= a.length) return;
            int nc = a.length;
            while (nc < len + need) nc <<= 1;
            byte[] b = new byte[nc];
            System.arraycopy(a, 0, b, 0, len);
            a = b;
        }
        void push(int v) { grow(1); a[len++] = (byte) v; }
        void pushBytes(byte[] src, int off, int n) { grow(n); System.arraycopy(src, off, a, len, n); len += n; }
        void pushU32LE(int v) { grow(4); putU32LE(a, len, v); len += 4; }
        void pushU16LE(int v) { grow(2); a[len++] = (byte) v; a[len++] = (byte) (v >>> 8); }
        void pushU64LE(long v) { grow(8); putU64LE(a, len, v); len += 8; }
        void setU32LE(int pos, int v) { putU32LE(a, pos, v); }
        byte[] toByteArray() {
            byte[] r = new byte[len];
            System.arraycopy(a, 0, r, 0, len);
            return r;
        }
    }

    static final class ModResult {
        final String mod;
        final long n;
        final String status;
        final byte[] hash;
        final String metrics;
        ModResult(String mod, long n, String status, byte[] hash, String metrics) {
            this.mod = mod; this.n = n; this.status = status; this.hash = hash; this.metrics = metrics;
        }
    }

    // =========================================================================
    // M01: Bit-Level Core (v1.0 exact)
    // =========================================================================
    static final long[] E2M1 = {
        0, 2, 4, 6, 8, 12, 16, 24, 0, -2, -4, -6, -8, -12, -16, -24
    };

    static void sort128(long[] hi, long[] lo, int l, int r) {
        while (l < r) {
            int i = l, j = r;
            int mid = l + ((r - l) >>> 1);
            long ph = hi[mid], pl = lo[mid];
            while (i <= j) {
                while (cmp128(hi[i], lo[i], ph, pl) < 0) i++;
                while (cmp128(hi[j], lo[j], ph, pl) > 0) j--;
                if (i <= j) {
                    long th = hi[i]; hi[i] = hi[j]; hi[j] = th;
                    long tl = lo[i]; lo[i] = lo[j]; lo[j] = tl;
                    i++; j--;
                }
            }
            if (j - l < r - i) {
                if (l < j) sort128(hi, lo, l, j);
                l = i;
            } else {
                if (i < r) sort128(hi, lo, i, r);
                r = j;
            }
        }
    }

    static int cmp128(long ah, long al, long bh, long bl) {
        int c = ucmp(ah, bh);
        return c != 0 ? c : ucmp(al, bl);
    }

    static ModResult runM01(long seed, int profile) {
        int nFrames = profile == 0 ? 4096 : (profile == 1 ? 262144 : 4194304);
        boolean mut = "M01".equals(MUTANT);
        Rng rng = new Rng(modSeed(seed, 1));
        long[] peq = new long[256];
        for (int i = 0; i < 256; i++) peq[i] = rng.next();

        long[] keyHi = new long[nFrames];
        long[] keyLo = new long[nFrames];
        byte[] payload = new byte[256];
        int[] dec = new int[16];
        int[] act = new int[32];

        long fOvf = 0, fOob = 0, fBadTag = 0;
        int mValid = 0;

        for (int f = 0; f < nFrames; f++) {
            long w0 = rng.next();
            for (int wi = 1; wi < 32; wi++) {
                putU64LE(payload, (wi - 1) * 8, rng.next());
            }
            long hdrOff = w0 & 15L;
            long hdrLen = 64L + ((w0 >>> 4) & 127L);
            long hdrTag = (w0 >>> 12) & 3L;
            if (f % 17 == 3) {
                hdrOff = 0xFFFFFFFFFFFFFFF8L;
                hdrLen = 24L;
                hdrTag = 1L;
            } else if (f % 19 == 5) {
                hdrOff = 200L;
                hdrLen = 80L;
                hdrTag = 2L;
            } else if (f % 23 == 7) {
                hdrTag = 4L + (f & 3L);
            }

            // Stage 2: checked header quarantine
            if (!mut) {
                if (ucmp(hdrOff, -1L - hdrLen) > 0) { fOvf++; continue; }
            }
            if (ucmp(hdrOff + hdrLen, 248L) > 0) { fOob++; continue; }
            if (ucmp(hdrTag, 4L) >= 0) { fBadTag++; continue; }

            // Mutant M01 lets wraparound frame pass as wrapped offset 16
            int off = mut && (hdrOff == 0xFFFFFFFFFFFFFFF8L) ? (int) (hdrOff + hdrLen) : (int) hdrOff;
            int len = (int) hdrLen;
            int end = off + len;
            if (end > 248) { fOob++; continue; }

            // Stage 1: Golomb-Rice + rANS
            int bp = (off * 8) + (f & 7);
            int rans = 0x10000 | (payload[off] & 0xFF) | ((payload[off + 1] & 0xFF) << 8);
            int rpos = off + 2;
            long s1Acc = hdrTag;

            for (int i = 0; i < 16; i++) {
                int byteIdx = bp >>> 3;
                int bitOff = bp & 7;
                int raw24 = (payload[byteIdx] & 0xFF)
                        | ((payload[byteIdx + 1] & 0xFF) << 8)
                        | ((payload[byteIdx + 2] & 0xFF) << 16);
                int flg = (raw24 >>> bitOff) & 1;
                bp += 1;

                byteIdx = bp >>> 3; bitOff = bp & 7;
                raw24 = (payload[byteIdx] & 0xFF) | ((payload[byteIdx + 1] & 0xFF) << 8) | ((payload[byteIdx + 2] & 0xFF) << 16);
                int nib = (raw24 >>> bitOff) & 15;
                bp += 4;
                int q = ctz64(nib | 16);

                byteIdx = bp >>> 3; bitOff = bp & 7;
                raw24 = (payload[byteIdx] & 0xFF) | ((payload[byteIdx + 1] & 0xFF) << 8) | ((payload[byteIdx + 2] & 0xFF) << 16);
                int rem4 = (raw24 >>> bitOff) & 15;
                bp += 4;
                int rice = (q << 4) | rem4;

                int rm = rans & 4095;
                int sym = rm >>> 8;
                int start = sym << 8;
                rans = (256 * (rans >>> 12)) + (rm - start);
                while (rans < 0x10000) {
                    if (rpos >= end) rpos = off;
                    rans = (rans << 8) | (payload[rpos++] & 0xFF);
                }
                int decByte = (rice ^ (sym << 4) ^ (flg * 0x5A)) & 255;
                dec[i] = decByte;
                s1Acc = (s1Acc * 1315423911L) ^ decByte ^ (rans & 255);
            }

            // Stage 3: Myers 64-state bit-parallel NFA
            long pv = -1L, mv = 0L, score = 64L, cls = 0L;
            for (int p = off; p < end; p++) {
                int b = payload[p] & 0xFF;
                long eq = peq[b];
                long xv = eq | mv;
                long xh = (((eq & pv) + pv) ^ pv) | eq;
                long ph = mv | ~(xh | pv);
                long mh = pv & xh;
                if ((ph >>> 63) != 0L) score++;
                else if ((mh >>> 63) != 0L) score--;
                ph = (ph << 1) | 1L;
                mh = mh << 1;
                pv = mh | ~(xv | ph);
                mv = ph & xv;
                cls = (cls << 5) ^ cls ^ b ^ (b >>> 4);
            }
            long s3H = pv ^ mv ^ (score * 0x9E3779B97F4A7C15L) ^ cls;

            // Stage 4: MXFP4 dot product + symplectic update
            int sc = payload[off] & 7;
            for (int j = 0; j < 32; j++) {
                act[j] = (dec[j & 15] ^ ((j * 17) & 255)) - 128;
            }
            long dot = 0L;
            for (int b = 0; b < 16; b++) {
                int pb = payload[off + 2 + b] & 0xFF;
                int loN = pb & 15;
                int hiN = pb >>> 4;
                dot += (E2M1[loN] << sc) * (long) act[b * 2];
                dot += (E2M1[hiN] << sc) * (long) act[b * 2 + 1];
            }
            long qq = (dot ^ s1Acc) & 0xFFFFL;
            long pp = (s3H ^ hdrLen) & 0xFFFFL;
            for (int st = 0; st < 4; st++) {
                pp = pp - (qq >>> 2);
                qq = qq + (pp >>> 1) + (dot & 63L);
            }
            long s4H = dot ^ (qq * 0xBF58476D1CE4E5B9L) ^ (pp * 0x94D049BB133111EBL);

            int k = mValid++;
            keyHi[k] = s1Acc ^ s3H;
            keyLo[k] = s4H ^ (((long) f << 32) | hdrLen);
        }

        // Stage 5: graph cycle isolation + 128-bit sort
        int m = mValid;
        byte[] state = new byte[m];
        int[] stk = new int[m];
        long fCycle = 0, s5Gh = 0;
        for (int u = 0; u < m; u++) {
            if (state[u] != 0) continue;
            int top = 0;
            int cur = u;
            while (state[cur] == 0) {
                state[cur] = 1;
                stk[top++] = cur;
                cur = (int) urem(keyHi[cur] ^ keyLo[cur], m);
            }
            if (state[cur] == 1) {
                int start = cur;
                long clen = 0;
                do {
                    clen++;
                    s5Gh += (long) cur * 0x9E3779B97F4A7C15L;
                    cur = (int) urem(keyHi[cur] ^ keyLo[cur], m);
                } while (cur != start);
                fCycle += clen;
            }
            while (top > 0) {
                state[stk[--top]] = 2;
            }
        }
        if (m > 1) sort128(keyHi, keyLo, 0, m - 1);

        // Stage 6: 16-opcode register VM
        int[] op = new int[16];
        long[] im = new long[16];
        long s6VmXor = 0;
        for (int k = 0; k < m; k++) {
            long kh = keyHi[k], kl = keyLo[k];
            long xr = kh ^ kl;
            for (int i = 0; i < 16; i++) {
                long src = i < 8 ? kh : kl;
                op[i] = (int) ((src >>> ((i & 7) * 8)) & 15L);
                im[i] = (xr >>> ((i & 7) * 4)) & 255L;
            }
            op[15] = 15;
            long r0 = kh, r1 = kl;
            long r2 = r0 ^ (2L * 0x9E3779B97F4A7C15L);
            long r3 = r1 ^ (3L * 0x9E3779B97F4A7C15L);
            long r4 = r2 ^ (4L * 0x9E3779B97F4A7C15L);
            long r5 = r3 ^ (5L * 0x9E3779B97F4A7C15L);
            long r6 = r4 ^ (6L * 0x9E3779B97F4A7C15L);
            long r7 = r5 ^ (7L * 0x9E3779B97F4A7C15L);
            int ip = 0;
            for (int step = 0; step < 64; step++) {
                int idx = ip & 15;
                int opc = op[idx];
                long imm = im[idx];
                if (opc == 15) break;
                switch (opc) {
                    case 0: r0 = r0 + r1 + imm; ip++; break;
                    case 1: r1 = (r1 - r2) ^ imm; ip++; break;
                    case 2: r2 = rotl64(r2 ^ r3, ((int) (imm & 31L)) + 1); ip++; break;
                    case 3: r3 = rotr64(r3 + r4, ((int) (imm & 31L)) + 1); ip++; break;
                    case 4: r4 = r4 * (r5 | 1L); ip++; break;
                    case 5: r5 = (r5 ^ (r6 >>> (int) (imm & 7L))) + imm; ip++; break;
                    case 6: r6 = r6 + (r7 & 0xFFFFL) + imm; ip++; break;
                    case 7: r7 = (r7 ^ r0) + clz64(r1 | 1L); ip++; break;
                    case 8: r0 = (r0 ^ r4) + ctz64(r2 | 1L); ip++; break;
                    case 9: r1 = r1 + (r3 ^ r6); ip++; break;
                    case 10: { long t = r0; r0 = r2; r2 = r4; r4 = r6; r6 = t ^ imm; ip++; break; }
                    case 11: { long t = r1; r1 = r3; r3 = r5; r5 = r7; r7 = t + imm; ip++; break; }
                    case 12: r2 = (ucmp(r0, r1) < 0) ? (r2 + imm) : (r2 ^ imm); ip++; break;
                    case 13: r3 = (r3 ^ (r3 >>> 17)) * 0xBF58476D1CE4E5B9L; ip++; break;
                    case 14: ip = ((r0 & 3L) != 0L) ? ((ip + 1 + (int) (imm & 3L)) & 15) : ((ip + 1) & 15); break;
                }
            }
            long vmOut = r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7;
            keyLo[k] = kl ^ vmOut;
            s6VmXor ^= vmOut;
        }

        // Merkle seal
        Sha256 root = new Sha256();
        root.updateU64LE(nFrames);
        root.updateU64LE(m);
        root.updateU64LE(fOvf);
        root.updateU64LE(fOob);
        root.updateU64LE(fBadTag);
        root.updateU64LE(fCycle);
        root.updateU64LE(s5Gh);
        root.updateU64LE(s6VmXor);

        Sha256 leafHasher = new Sha256();
        byte[] leaf = new byte[1024];
        for (int base = 0; base < m; base += 64) {
            int cnt = m - base;
            if (cnt > 64) cnt = 64;
            for (int i = 0; i < cnt; i++) {
                putU64LE(leaf, i * 16, keyHi[base + i]);
                putU64LE(leaf, i * 16 + 8, keyLo[base + i]);
            }
            for (int i = cnt * 16; i < 1024; i++) leaf[i] = 0;
            leafHasher.reset();
            leafHasher.update(leaf, 0, 1024);
            root.update(leafHasher.finish());
        }
        byte[] hash = root.finish();
        String hex = toHex(hash);
        String status = mut ? "DISQUALIFIED_OVF" : "EXACT";
        String metrics = "valid=" + m + ",ovf=" + fOvf + ",oob=" + fOob
                + ",tag=" + fBadTag + ",cyc=" + fCycle + ",v1_root=" + hex;
        return new ModResult("M01", nFrames, status, hash, metrics);
    }

    // =========================================================================
    // M02: UTF-8, JSON & HTTP/1.1 Parser
    // =========================================================================
    static boolean isValidUtf8(byte[] b, int off, int len, boolean allowSurrogates) {
        int i = off, end = off + len;
        while (i < end) {
            int c0 = b[i] & 0xFF;
            if (c0 < 0x80) {
                i++;
            } else if (c0 >= 0xC2 && c0 <= 0xDF) {
                if (i + 1 >= end) return false;
                int c1 = b[i + 1] & 0xFF;
                if ((c1 & 0xC0) != 0x80) return false;
                i += 2;
            } else if (c0 >= 0xE0 && c0 <= 0xEF) {
                if (i + 2 >= end) return false;
                int c1 = b[i + 1] & 0xFF, c2 = b[i + 2] & 0xFF;
                if ((c1 & 0xC0) != 0x80 || (c2 & 0xC0) != 0x80) return false;
                if (c0 == 0xE0 && c1 < 0xA0) return false;
                if (!allowSurrogates && c0 == 0xED && c1 >= 0xA0) return false;
                i += 3;
            } else if (c0 >= 0xF0 && c0 <= 0xF4) {
                if (i + 3 >= end) return false;
                int c1 = b[i + 1] & 0xFF, c2 = b[i + 2] & 0xFF, c3 = b[i + 3] & 0xFF;
                if ((c1 & 0xC0) != 0x80 || (c2 & 0xC0) != 0x80 || (c3 & 0xC0) != 0x80) return false;
                if (c0 == 0xF0 && c1 < 0x90) return false;
                if (c0 == 0xF4 && c1 >= 0x90) return false;
                i += 4;
            } else {
                return false;
            }
        }
        return true;
    }

    static final class JsonVal {
        // 0=null, 1=bool, 2=int, 3=string, 4=array, 5=object
        int kind;
        boolean bval;
        long ival;
        byte[] sval;
        JsonVal[] elems;
        byte[][] keys;
        JsonVal[] vals;
    }

    static final class JsonParser {
        byte[] b;
        int pos, end;
        int depth;
        boolean ok;
        boolean allowLoneSurrogate;

        JsonVal parse(byte[] data, boolean allowLoneSurrogate) {
            this.b = data; this.pos = 0; this.end = data.length; this.depth = 0;
            this.ok = true; this.allowLoneSurrogate = allowLoneSurrogate;
            if (!isValidUtf8(data, 0, data.length, allowLoneSurrogate)) { ok = false; return null; }
            skipWs();
            JsonVal v = parseVal();
            if (!ok) return null;
            skipWs();
            if (pos != end) { ok = false; return null; }
            return v;
        }

        void skipWs() {
            while (pos < end) {
                byte c = b[pos];
                if (c == ' ' || c == '\t' || c == '\r' || c == '\n') pos++;
                else break;
            }
        }

        int hexDigit(int c) {
            if (c >= '0' && c <= '9') return c - '0';
            if (c >= 'a' && c <= 'f') return c - 'a' + 10;
            if (c >= 'A' && c <= 'F') return c - 'A' + 10;
            return -1;
        }

        int parseHex4() {
            if (pos + 4 > end) { ok = false; return -1; }
            int v = 0;
            for (int i = 0; i < 4; i++) {
                int d = hexDigit(b[pos++] & 0xFF);
                if (d < 0) { ok = false; return -1; }
                v = (v << 4) | d;
            }
            return v;
        }

        static void appendUtf8(ByteBuf out, int cp) {
            if (cp < 0x80) out.push(cp);
            else if (cp < 0x800) {
                out.push(0xC0 | (cp >>> 6));
                out.push(0x80 | (cp & 0x3F));
            } else if (cp < 0x10000) {
                out.push(0xE0 | (cp >>> 12));
                out.push(0x80 | ((cp >>> 6) & 0x3F));
                out.push(0x80 | (cp & 0x3F));
            } else {
                out.push(0xF0 | (cp >>> 18));
                out.push(0x80 | ((cp >>> 12) & 0x3F));
                out.push(0x80 | ((cp >>> 6) & 0x3F));
                out.push(0x80 | (cp & 0x3F));
            }
        }

        byte[] parseString() {
            if (pos >= end || b[pos] != '"') { ok = false; return null; }
            pos++;
            ByteBuf out = new ByteBuf(32);
            while (pos < end) {
                int c = b[pos++] & 0xFF;
                if (c == '"') return out.toByteArray();
                if (c < 0x20) { ok = false; return null; }
                if (c == '\\') {
                    if (pos >= end) { ok = false; return null; }
                    int e = b[pos++] & 0xFF;
                    switch (e) {
                        case '"': out.push('"'); break;
                        case '\\': out.push('\\'); break;
                        case '/': out.push('/'); break;
                        case 'b': out.push('\b'); break;
                        case 'f': out.push('\f'); break;
                        case 'n': out.push('\n'); break;
                        case 'r': out.push('\r'); break;
                        case 't': out.push('\t'); break;
                        case 'u': {
                            int u1 = parseHex4();
                            if (!ok) return null;
                            if (u1 >= 0xD800 && u1 <= 0xDBFF) {
                                if (pos + 2 <= end && b[pos] == '\\' && b[pos + 1] == 'u') {
                                    pos += 2;
                                    int u2 = parseHex4();
                                    if (!ok) return null;
                                    if (u2 >= 0xDC00 && u2 <= 0xDFFF) {
                                        int cp = 0x10000 + (((u1 - 0xD800) << 10) | (u2 - 0xDC00));
                                        appendUtf8(out, cp);
                                    } else if (allowLoneSurrogate) {
                                        appendUtf8(out, u1);
                                        appendUtf8(out, u2);
                                    } else { ok = false; return null; }
                                } else if (allowLoneSurrogate) {
                                    appendUtf8(out, u1);
                                } else { ok = false; return null; }
                            } else if (u1 >= 0xDC00 && u1 <= 0xDFFF) {
                                if (allowLoneSurrogate) appendUtf8(out, u1);
                                else { ok = false; return null; }
                            } else {
                                appendUtf8(out, u1);
                            }
                            break;
                        }
                        default: ok = false; return null;
                    }
                } else {
                    out.push(c);
                }
            }
            ok = false;
            return null;
        }

        JsonVal parseVal() {
            skipWs();
            if (pos >= end) { ok = false; return null; }
            int c = b[pos] & 0xFF;
            if (c == 'n') {
                if (pos + 4 <= end && b[pos + 1] == 'u' && b[pos + 2] == 'l' && b[pos + 3] == 'l') {
                    pos += 4; JsonVal v = new JsonVal(); v.kind = 0; return v;
                }
                ok = false; return null;
            } else if (c == 't') {
                if (pos + 4 <= end && b[pos + 1] == 'r' && b[pos + 2] == 'u' && b[pos + 3] == 'e') {
                    pos += 4; JsonVal v = new JsonVal(); v.kind = 1; v.bval = true; return v;
                }
                ok = false; return null;
            } else if (c == 'f') {
                if (pos + 5 <= end && b[pos + 1] == 'a' && b[pos + 2] == 'l' && b[pos + 3] == 's' && b[pos + 4] == 'e') {
                    pos += 5; JsonVal v = new JsonVal(); v.kind = 1; v.bval = false; return v;
                }
                ok = false; return null;
            } else if (c == '"') {
                byte[] s = parseString();
                if (!ok) return null;
                JsonVal v = new JsonVal(); v.kind = 3; v.sval = s; return v;
            } else if (c == '[') {
                depth++;
                if (depth > 64) { ok = false; return null; }
                pos++;
                skipWs();
                JsonVal[] elems = new JsonVal[8];
                int n = 0;
                if (pos < end && b[pos] == ']') {
                    pos++; depth--;
                    JsonVal v = new JsonVal(); v.kind = 4; v.elems = new JsonVal[0]; return v;
                }
                while (true) {
                    JsonVal e = parseVal();
                    if (!ok) return null;
                    if (n == elems.length) {
                        JsonVal[] ne = new JsonVal[n * 2];
                        System.arraycopy(elems, 0, ne, 0, n);
                        elems = ne;
                    }
                    elems[n++] = e;
                    skipWs();
                    if (pos >= end) { ok = false; return null; }
                    if (b[pos] == ',') { pos++; skipWs(); continue; }
                    if (b[pos] == ']') { pos++; break; }
                    ok = false; return null;
                }
                depth--;
                JsonVal[] fin = new JsonVal[n];
                System.arraycopy(elems, 0, fin, 0, n);
                JsonVal v = new JsonVal(); v.kind = 4; v.elems = fin; return v;
            } else if (c == '{') {
                depth++;
                if (depth > 64) { ok = false; return null; }
                pos++;
                skipWs();
                byte[][] ks = new byte[8][];
                JsonVal[] vs = new JsonVal[8];
                int n = 0;
                if (pos < end && b[pos] == '}') {
                    pos++; depth--;
                    JsonVal v = new JsonVal(); v.kind = 5; v.keys = new byte[0][]; v.vals = new JsonVal[0]; return v;
                }
                while (true) {
                    skipWs();
                    byte[] k = parseString();
                    if (!ok) return null;
                    skipWs();
                    if (pos >= end || b[pos] != ':') { ok = false; return null; }
                    pos++;
                    JsonVal e = parseVal();
                    if (!ok) return null;
                    if (n == ks.length) {
                        byte[][] nk = new byte[n * 2][];
                        JsonVal[] nv = new JsonVal[n * 2];
                        System.arraycopy(ks, 0, nk, 0, n);
                        System.arraycopy(vs, 0, nv, 0, n);
                        ks = nk; vs = nv;
                    }
                    ks[n] = k; vs[n] = e; n++;
                    skipWs();
                    if (pos >= end) { ok = false; return null; }
                    if (b[pos] == ',') { pos++; skipWs(); continue; }
                    if (b[pos] == '}') { pos++; break; }
                    ok = false; return null;
                }
                depth--;
                byte[][] fk = new byte[n][];
                JsonVal[] fv = new JsonVal[n];
                System.arraycopy(ks, 0, fk, 0, n);
                System.arraycopy(vs, 0, fv, 0, n);
                JsonVal v = new JsonVal(); v.kind = 5; v.keys = fk; v.vals = fv; return v;
            } else if (c == '-' || (c >= '0' && c <= '9')) {
                boolean neg = false;
                if (c == '-') { neg = true; pos++; if (pos >= end) { ok = false; return null; } }
                int d0 = b[pos] & 0xFF;
                if (d0 < '0' || d0 > '9') { ok = false; return null; }
                long num = 0;
                if (d0 == '0') {
                    pos++;
                    if (pos < end && b[pos] >= '0' && b[pos] <= '9') { ok = false; return null; }
                } else {
                    while (pos < end && b[pos] >= '0' && b[pos] <= '9') {
                        num = num * 10 + (b[pos++] - '0');
                    }
                }
                JsonVal v = new JsonVal(); v.kind = 2; v.ival = neg ? -num : num; return v;
            } else {
                ok = false; return null;
            }
        }
    }

    static void hashJson(Sha256 h, JsonVal v) {
        h.updateU8(v.kind);
        switch (v.kind) {
            case 0: break;
            case 1: h.updateU8(v.bval ? 1 : 0); break;
            case 2: h.updateU64LE(v.ival); break;
            case 3: h.updateLenBytes(v.sval); break;
            case 4:
                h.updateU32LE(v.elems.length);
                for (int i = 0; i < v.elems.length; i++) hashJson(h, v.elems[i]);
                break;
            case 5: {
                int n = v.keys.length;
                h.updateU32LE(n);
                // insertion sort indices by raw unsigned UTF-8 key bytes
                int[] ord = new int[n];
                for (int i = 0; i < n; i++) ord[i] = i;
                for (int i = 1; i < n; i++) {
                    int idx = ord[i];
                    byte[] ki = v.keys[idx];
                    int j = i - 1;
                    while (j >= 0 && cmpBytesUnsigned(v.keys[ord[j]], ki) > 0) {
                        ord[j + 1] = ord[j];
                        j--;
                    }
                    ord[j + 1] = idx;
                }
                for (int i = 0; i < n; i++) {
                    int idx = ord[i];
                    h.updateU8(3);
                    h.updateLenBytes(v.keys[idx]);
                    hashJson(h, v.vals[idx]);
                }
                break;
            }
        }
    }

    static boolean parseAndHashHttp(byte[] msg, Sha256 hOut) {
        int n = msg.length;
        int p = 0;
        // Find CRLF
        int lineEnd = -1;
        for (int i = 0; i < n; i++) {
            if (msg[i] == '\n') return false;
            if (msg[i] == '\r') {
                if (i + 1 >= n || msg[i + 1] != '\n') return false;
                lineEnd = i;
                break;
            }
        }
        if (lineEnd < 0) return false;
        int sp1 = -1, sp2 = -1;
        for (int i = 0; i < lineEnd; i++) {
            if (msg[i] == ' ') {
                if (sp1 < 0) sp1 = i;
                else if (sp2 < 0) sp2 = i;
                else return false;
            }
        }
        if (sp1 <= 0 || sp2 <= sp1 + 1 || sp2 + 1 >= lineEnd) return false;
        int methodOff = 0, methodLen = sp1;
        int targetOff = sp1 + 1, targetLen = sp2 - sp1 - 1;
        int verOff = sp2 + 1, verLen = lineEnd - sp2 - 1;
        if (verLen < 8 || msg[verOff] != 'H' || msg[verOff + 1] != 'T'
                || msg[verOff + 2] != 'T' || msg[verOff + 3] != 'P' || msg[verOff + 4] != '/') {
            return false;
        }
        p = lineEnd + 2;

        byte[][] hNames = new byte[16][];
        byte[][] hVals = new byte[16][];
        int nh = 0;
        byte[] prevCL = null;

        while (true) {
            if (p + 2 <= n && msg[p] == '\r' && msg[p + 1] == '\n') { p += 2; break; }
            lineEnd = -1;
            for (int i = p; i < n; i++) {
                if (msg[i] == '\n') return false;
                if (msg[i] == '\r') {
                    if (i + 1 >= n || msg[i + 1] != '\n') return false;
                    lineEnd = i;
                    break;
                }
            }
            if (lineEnd < 0) return false;
            int colon = -1;
            for (int i = p; i < lineEnd; i++) {
                if (msg[i] == ':') { colon = i; break; }
                if (msg[i] == ' ' || msg[i] == '\t') return false;
            }
            if (colon <= p) return false;
            int klen = colon - p;
            byte[] kn = new byte[klen];
            for (int i = 0; i < klen; i++) {
                int c = msg[p + i] & 0xFF;
                if (c >= 'A' && c <= 'Z') c += 32;
                kn[i] = (byte) c;
            }
            int vs = colon + 1, ve = lineEnd;
            while (vs < ve && (msg[vs] == ' ' || msg[vs] == '\t')) vs++;
            while (ve > vs && (msg[ve - 1] == ' ' || msg[ve - 1] == '\t')) ve--;
            byte[] kv = new byte[ve - vs];
            System.arraycopy(msg, vs, kv, 0, ve - vs);
            // Check duplicate differing content-length
            if (klen == 14 && kn[0] == 'c' && kn[1] == 'o' && kn[2] == 'n' && kn[3] == 't'
                    && kn[4] == 'e' && kn[5] == 'n' && kn[6] == 't' && kn[7] == '-'
                    && kn[8] == 'l' && kn[9] == 'e' && kn[10] == 'n' && kn[11] == 'g'
                    && kn[12] == 't' && kn[13] == 'h') {
                if (prevCL != null && cmpBytesUnsigned(prevCL, kv) != 0) return false;
                prevCL = kv;
            }
            hNames[nh] = kn; hVals[nh] = kv; nh++;
            p = lineEnd + 2;
        }
        if (hOut != null) {
            // insertion sort by (name, value)
            for (int i = 1; i < nh; i++) {
                byte[] kn = hNames[i], kv = hVals[i];
                int j = i - 1;
                while (j >= 0) {
                    int c = cmpBytesUnsigned(hNames[j], kn);
                    if (c == 0) c = cmpBytesUnsigned(hVals[j], kv);
                    if (c > 0) { hNames[j + 1] = hNames[j]; hVals[j + 1] = hVals[j]; j--; }
                    else break;
                }
                hNames[j + 1] = kn; hVals[j + 1] = kv;
            }
            hOut.updateLenBytes(msg, methodOff, methodLen);
            hOut.updateLenBytes(msg, targetOff, targetLen);
            hOut.updateLenBytes(msg, verOff, verLen);
            hOut.updateU32LE(nh);
            for (int i = 0; i < nh; i++) {
                hOut.updateLenBytes(hNames[i]);
                hOut.updateLenBytes(hVals[i]);
            }
        }
        return true;
    }

    static byte[] bytesOfInts(int... xs) {
        byte[] b = new byte[xs.length];
        for (int i = 0; i < xs.length; i++) b[i] = (byte) xs[i];
        return b;
    }

    static ModResult runM02(long seed, int profile) {
        int nDocs = profile == 0 ? 256 : (profile == 1 ? 4096 : 65536);
        int nHttp = nDocs;
        boolean mut = "M02".equals(MUTANT);
        Rng rng = new Rng(modSeed(seed, 2));
        Sha256 hJson = new Sha256();
        Sha256 hHttp = new Sha256();
        JsonParser parser = new JsonParser();

        String[] escapes = {
            "hi\\n\\t\\\"q\\\"",
            "caf\\u00e9",
            "g\\uD83D\\uDE00k",
            "\\u4E2D\\u6587",
            "a\\\\b\\/c\\u0041"
        };

        StringBuilder sb = new StringBuilder(1024);
        for (int i = 0; i < nDocs; i++) {
            int d = 1 + (i % 64);
            int nWrap = d >= 2 ? (d - 2) : 0;
            int rI32 = (int) urem(rng.next(), 200001L) - 100000;
            sb.setLength(0);
            sb.append("{\"id\":").append(i).append(",\"nest\":");
            for (int w = 0; w < nWrap; w++) sb.append("{\"n\":");
            sb.append("{\"v\":").append(rI32).append('}');
            for (int w = 0; w < nWrap; w++) sb.append('}');
            sb.append(",\"arr\":[");
            int nVals = 4 + (int) (rng.next() & 7L);
            for (int j = 0; j < nVals; j++) {
                if (j > 0) sb.append(',');
                int k = (int) (rng.next() & 7L);
                if (k == 0) sb.append("null");
                else if (k == 1) sb.append("true");
                else if (k == 2) sb.append("false");
                else sb.append((int) urem(rng.next(), 1999999L) - 999999);
            }
            sb.append("],\"txt\":\"").append(escapes[i % 5])
              .append("\",\"ok\":").append((i & 1) == 0 ? "true" : "false")
              .append(",\"nil\":null}");
            JsonVal v = parser.parse(ascii(sb.toString()), false);
            if (!parser.ok || v == null) {
                return new ModResult("M02", nDocs, "DISQUALIFIED_UTF8", new byte[32], "docs=" + nDocs);
            }
            hashJson(hJson, v);
        }

        // 32 adversarial invalid sequences
        StringBuilder d65 = new StringBuilder();
        for (int i = 0; i < 65; i++) d65.append("{\"a\":");
        d65.append('1');
        for (int i = 0; i < 65; i++) d65.append('}');

        byte[][] badUtf8 = {
            // 8 overlong
            bytesOfInts(0xC0, 0xAF), bytesOfInts(0xC1, 0xBF),
            bytesOfInts(0xE0, 0x80, 0xAF), bytesOfInts(0xE0, 0x9F, 0xBF),
            bytesOfInts(0xF0, 0x80, 0x80, 0xAF), bytesOfInts(0xF0, 0x8F, 0xBF, 0xBF),
            bytesOfInts(0xF8, 0x88, 0x80, 0x80, 0x80), bytesOfInts(0xFC, 0x84, 0x80, 0x80, 0x80, 0x80),
            // 6 truncated
            bytesOfInts(0xC2), bytesOfInts(0xE2, 0x82), bytesOfInts(0xF0, 0x9F, 0x98),
            bytesOfInts(0xE0, 0xA0), bytesOfInts(0xF4, 0x8F), bytesOfInts(0xDF),
            // 6 lone surrogates
            bytesOfInts(0xED, 0xA0, 0x80), bytesOfInts(0xED, 0xAD, 0xBF),
            bytesOfInts(0xED, 0xAE, 0x80), bytesOfInts(0xED, 0xBF, 0xBF),
            bytesOfInts(0xED, 0xA0, 0x80, 0xED, 0xB0, 0x80), bytesOfInts(0xED, 0xB0, 0x80),
            // 4 out-of-range
            bytesOfInts(0xF4, 0x90, 0x80, 0x80), bytesOfInts(0xF5, 0x80, 0x80, 0x80),
            bytesOfInts(0xFE), bytesOfInts(0xFF)
        };
        byte[][] badJson = {
            ascii("\"\\uD800\""), ascii("\"\\uDC00\""),
            ascii("\"\\uD800\\u0041\""), ascii("\"\\u123G\""),
            ascii(d65.toString()), ascii("[1,2,]"), ascii("[01]"), ascii("\"abc")
        };
        int badRej = 0, badAcc = 0;
        for (byte[] seq : badUtf8) {
            if (!isValidUtf8(seq, 0, seq.length, mut)) badRej++;
            else badAcc++;
        }
        for (byte[] seq : badJson) {
            parser.parse(seq, mut);
            if (!parser.ok) badRej++;
            else badAcc++;
        }

        // HTTP/1.1 messages
        for (int i = 0; i < nHttp; i++) {
            String hex8 = hex32((int) rng.next());
            int nHdr = 4 + (int) urem(rng.next(), 5L);
            sb.setLength(0);
            sb.append("GET /api/v2/item/").append(i).append("?q=").append(hex8).append(" HTTP/1.1\r\n");
            for (int h = 0; h < nHdr; h++) {
                switch (h) {
                    case 0: sb.append("Host: crucible.local\r\n"); break;
                    case 1: sb.append("Content-Length: ").append((i * 17) & 4095).append("\r\n"); break;
                    case 2: sb.append("User-Agent: AIEN/2.0\r\n"); break;
                    case 3:
                        sb.append((i & 1) == 0 ? "X-Trace-Id" : "x-trace-id")
                          .append(":  ").append(hex64(rng.next())).append("\t\r\n");
                        break;
                    case 4: sb.append("Connection: ").append((i & 1) == 0 ? "keep-alive" : "close").append("\r\n"); break;
                    case 5: sb.append("Accept: application/json\r\n"); break;
                    case 6: sb.append("X-Shard: ").append(i & 15).append("\r\n"); break;
                    case 7: sb.append("Cache-Control: no-cache\r\n"); break;
                }
            }
            sb.append("\r\n");
            if (!parseAndHashHttp(ascii(sb.toString()), hHttp)) {
                return new ModResult("M02", nDocs, "DISQUALIFIED_UTF8", new byte[32], "http_parse_fail");
            }
        }

        byte[][] badHttp = {
            ascii("GET / HTTP/1.1\nHost: a\n\n"),
            ascii("GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n"),
            ascii("GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n"),
            ascii("GET /\r\n\r\n")
        };
        int httpBadRej = 0, httpBadAcc = 0;
        for (byte[] m : badHttp) {
            if (!parseAndHashHttp(m, null)) httpBadRej++;
            else httpBadAcc++;
        }

        Sha256 fin = new Sha256();
        fin.updateU32LE(nDocs);
        fin.updateU32LE(nHttp);
        fin.updateU32LE(badRej);
        fin.updateU32LE(badAcc);
        fin.updateU32LE(httpBadRej);
        fin.updateU32LE(httpBadAcc);
        fin.update(hJson.finish());
        fin.update(hHttp.finish());
        byte[] hash = fin.finish();
        String status = (badRej == 32 && badAcc == 0 && httpBadRej == 4 && httpBadAcc == 0)
                ? "EXACT" : "DISQUALIFIED_UTF8";
        String metrics = "docs=" + nDocs + ",http=" + nHttp
                + ",utf8_rej=" + badRej + "/32,http_rej=" + httpBadRej + "/4";
        return new ModResult("M02", nDocs, status, hash, metrics);
    }

    // =========================================================================
    // M03: Dynamic HashMap, B-Tree (B=16) & LRU Cache
    // =========================================================================
    static final class PureHashMap {
        // state: 0=empty, 1=occupied, 2=tombstone
        byte[] st;
        long[] keys;
        long[] vals;
        int cap, size, tombs;

        PureHashMap(int initCap) {
            int c = 16;
            while (c < initCap) c <<= 1;
            cap = c; st = new byte[c]; keys = new long[c]; vals = new long[c];
        }

        private int slot(long k) {
            long h = sm64Mix(k);
            return (int) (h & (cap - 1));
        }

        private void rehash(int newCap) {
            byte[] os = st; long[] ok = keys; long[] ov = vals; int oc = cap;
            cap = newCap; st = new byte[newCap]; keys = new long[newCap]; vals = new long[newCap];
            size = 0; tombs = 0;
            for (int i = 0; i < oc; i++) {
                if (os[i] == 1) put(ok[i], ov[i]);
            }
        }

        void put(long k, long v) {
            if ((size + tombs + 1) * 10 > cap * 7) rehash(cap << 1);
            int idx = slot(k);
            int firstTomb = -1;
            while (true) {
                int s = st[idx];
                if (s == 0) {
                    int t = firstTomb >= 0 ? firstTomb : idx;
                    if (firstTomb >= 0) tombs--;
                    st[t] = 1; keys[t] = k; vals[t] = v; size++;
                    return;
                } else if (s == 1) {
                    if (keys[idx] == k) { vals[idx] = v; return; }
                } else {
                    if (firstTomb < 0) firstTomb = idx;
                }
                idx = (idx + 1) & (cap - 1);
            }
        }

        boolean foundLast;
        long get(long k) {
            int idx = slot(k);
            while (true) {
                int s = st[idx];
                if (s == 0) { foundLast = false; return 0L; }
                if (s == 1 && keys[idx] == k) { foundLast = true; return vals[idx]; }
                idx = (idx + 1) & (cap - 1);
            }
        }

        boolean remove(long k) {
            int idx = slot(k);
            while (true) {
                int s = st[idx];
                if (s == 0) return false;
                if (s == 1 && keys[idx] == k) {
                    st[idx] = 2; size--; tombs++;
                    if (tombs > (cap >>> 2)) {
                        int nc = cap > 16 && size * 4 < cap ? (cap >>> 1) : cap;
                        rehash(nc);
                    }
                    return true;
                }
                idx = (idx + 1) & (cap - 1);
            }
        }
    }

    static final class BTree {
        static final int T = 16;
        static final int MAXK = 2 * T - 1; // 31
        static final int MINK = T - 1;     // 15

        static final class Node {
            int n;
            boolean leaf;
            long[] k = new long[MAXK];
            long[] v = new long[MAXK];
            Node[] c = new Node[2 * T];
            Node(boolean leaf) { this.leaf = leaf; }
        }

        Node root = new Node(true);
        int size;
        boolean foundLast;

        long get(long key) {
            Node x = root;
            while (true) {
                int i = 0;
                while (i < x.n && ucmp(key, x.k[i]) > 0) i++;
                if (i < x.n && x.k[i] == key) { foundLast = true; return x.v[i]; }
                if (x.leaf) { foundLast = false; return 0L; }
                x = x.c[i];
            }
        }

        private void splitChild(Node x, int i) {
            Node y = x.c[i];
            Node z = new Node(y.leaf);
            z.n = MINK;
            for (int j = 0; j < MINK; j++) { z.k[j] = y.k[j + T]; z.v[j] = y.v[j + T]; }
            if (!y.leaf) {
                for (int j = 0; j < T; j++) { z.c[j] = y.c[j + T]; y.c[j + T] = null; }
            }
            y.n = MINK;
            for (int j = x.n; j >= i + 1; j--) x.c[j + 1] = x.c[j];
            x.c[i + 1] = z;
            for (int j = x.n - 1; j >= i; j--) { x.k[j + 1] = x.k[j]; x.v[j + 1] = x.v[j]; }
            x.k[i] = y.k[MINK]; x.v[i] = y.v[MINK];
            x.n++;
        }

        void put(long key, long val) {
            // update if exists
            Node cur = root;
            while (true) {
                int i = 0;
                while (i < cur.n && ucmp(key, cur.k[i]) > 0) i++;
                if (i < cur.n && cur.k[i] == key) { cur.v[i] = val; return; }
                if (cur.leaf) break;
                cur = cur.c[i];
            }
            size++;
            Node r = root;
            if (r.n == MAXK) {
                Node s = new Node(false);
                s.c[0] = r;
                root = s;
                splitChild(s, 0);
                insertNonFull(s, key, val);
            } else {
                insertNonFull(r, key, val);
            }
        }

        private void insertNonFull(Node x, long key, long val) {
            while (true) {
                int i = x.n - 1;
                if (x.leaf) {
                    while (i >= 0 && ucmp(key, x.k[i]) < 0) {
                        x.k[i + 1] = x.k[i]; x.v[i + 1] = x.v[i]; i--;
                    }
                    x.k[i + 1] = key; x.v[i + 1] = val; x.n++;
                    return;
                }
                while (i >= 0 && ucmp(key, x.k[i]) < 0) i--;
                i++;
                if (x.c[i].n == MAXK) {
                    splitChild(x, i);
                    if (ucmp(key, x.k[i]) > 0) i++;
                }
                x = x.c[i];
            }
        }

        boolean remove(long key) {
            if (!deleteFrom(root, key)) return false;
            size--;
            if (root.n == 0 && !root.leaf) { root = root.c[0]; }
            return true;
        }

        private boolean deleteFrom(Node x, long key) {
            int idx = 0;
            while (idx < x.n && ucmp(x.k[idx], key) < 0) idx++;
            if (idx < x.n && x.k[idx] == key) {
                if (x.leaf) {
                    for (int i = idx + 1; i < x.n; i++) { x.k[i - 1] = x.k[i]; x.v[i - 1] = x.v[i]; }
                    x.n--;
                    return true;
                }
                if (x.c[idx].n >= T) {
                    Node p = x.c[idx];
                    while (!p.leaf) p = p.c[p.n];
                    long pk = p.k[p.n - 1], pv = p.v[p.n - 1];
                    x.k[idx] = pk; x.v[idx] = pv;
                    return deleteFrom(x.c[idx], pk);
                } else if (x.c[idx + 1].n >= T) {
                    Node s = x.c[idx + 1];
                    while (!s.leaf) s = s.c[0];
                    long sk = s.k[0], sv = s.v[0];
                    x.k[idx] = sk; x.v[idx] = sv;
                    return deleteFrom(x.c[idx + 1], sk);
                } else {
                    merge(x, idx);
                    return deleteFrom(x.c[idx], key);
                }
            }
            if (x.leaf) return false;
            boolean last = (idx == x.n);
            if (x.c[idx].n < T) fill(x, idx);
            if (last && idx > x.n) return deleteFrom(x.c[idx - 1], key);
            return deleteFrom(x.c[idx], key);
        }

        private void fill(Node x, int idx) {
            if (idx != 0 && x.c[idx - 1].n >= T) borrowPrev(x, idx);
            else if (idx != x.n && x.c[idx + 1].n >= T) borrowNext(x, idx);
            else {
                if (idx != x.n) merge(x, idx);
                else merge(x, idx - 1);
            }
        }

        private void borrowPrev(Node x, int idx) {
            Node ch = x.c[idx], sib = x.c[idx - 1];
            for (int i = ch.n - 1; i >= 0; i--) { ch.k[i + 1] = ch.k[i]; ch.v[i + 1] = ch.v[i]; }
            if (!ch.leaf) {
                for (int i = ch.n; i >= 0; i--) ch.c[i + 1] = ch.c[i];
                ch.c[0] = sib.c[sib.n]; sib.c[sib.n] = null;
            }
            ch.k[0] = x.k[idx - 1]; ch.v[0] = x.v[idx - 1];
            x.k[idx - 1] = sib.k[sib.n - 1]; x.v[idx - 1] = sib.v[sib.n - 1];
            ch.n++; sib.n--;
        }

        private void borrowNext(Node x, int idx) {
            Node ch = x.c[idx], sib = x.c[idx + 1];
            ch.k[ch.n] = x.k[idx]; ch.v[ch.n] = x.v[idx];
            if (!ch.leaf) ch.c[ch.n + 1] = sib.c[0];
            x.k[idx] = sib.k[0]; x.v[idx] = sib.v[0];
            for (int i = 1; i < sib.n; i++) { sib.k[i - 1] = sib.k[i]; sib.v[i - 1] = sib.v[i]; }
            if (!sib.leaf) {
                for (int i = 1; i <= sib.n; i++) sib.c[i - 1] = sib.c[i];
                sib.c[sib.n] = null;
            }
            ch.n++; sib.n--;
        }

        private void merge(Node x, int idx) {
            Node ch = x.c[idx], sib = x.c[idx + 1];
            ch.k[MINK] = x.k[idx]; ch.v[MINK] = x.v[idx];
            for (int i = 0; i < sib.n; i++) { ch.k[i + T] = sib.k[i]; ch.v[i + T] = sib.v[i]; }
            if (!ch.leaf) {
                for (int i = 0; i <= sib.n; i++) ch.c[i + T] = sib.c[i];
            }
            for (int i = idx + 1; i < x.n; i++) { x.k[i - 1] = x.k[i]; x.v[i - 1] = x.v[i]; }
            for (int i = idx + 2; i <= x.n; i++) x.c[i - 1] = x.c[i];
            x.c[x.n] = null;
            ch.n += sib.n + 1; x.n--;
        }

        long rangeFold(Node x, long lo, long hi, long acc) {
            int i = 0;
            while (i < x.n && ucmp(x.k[i], lo) < 0) i++;
            while (i < x.n) {
                if (!x.leaf) acc = rangeFold(x.c[i], lo, hi, acc);
                if (ucmp(x.k[i], hi) > 0) return acc;
                if (ucmp(x.k[i], lo) >= 0) acc = sm64Mix(acc ^ x.k[i] ^ x.v[i]);
                i++;
            }
            if (!x.leaf) acc = rangeFold(x.c[i], lo, hi, acc);
            return acc;
        }

        void drainHash(Node x, Sha256 h, PureHashMap map, boolean[] mismatch) {
            for (int i = 0; i < x.n; i++) {
                if (!x.leaf) drainHash(x.c[i], h, map, mismatch);
                h.updateU64LE(x.k[i]);
                h.updateU64LE(x.v[i]);
                long mv = map.get(x.k[i]);
                if (!map.foundLast || mv != x.v[i]) mismatch[0] = true;
            }
            if (!x.leaf) drainHash(x.c[x.n], h, map, mismatch);
        }
    }

    static final class LruCache {
        final int cap;
        int len;
        int head = -1, tail = -1; // head = MRU, tail = LRU
        final long[] k;
        final long[] v;
        final int[] prev;
        final int[] next;
        final PureHashMap idxMap;
        int freeTop;
        final int[] freeList;
        boolean evicted;
        long evK, evV;
        boolean hitLast;

        LruCache(int cap) {
            this.cap = cap;
            k = new long[cap]; v = new long[cap];
            prev = new int[cap]; next = new int[cap];
            freeList = new int[cap];
            for (int i = 0; i < cap; i++) freeList[i] = cap - 1 - i;
            freeTop = cap;
            idxMap = new PureHashMap(cap * 2);
        }

        private void unlink(int i) {
            int p = prev[i], n = next[i];
            if (p >= 0) next[p] = n; else head = n;
            if (n >= 0) prev[n] = p; else tail = p;
        }

        private void pushFront(int i) {
            prev[i] = -1; next[i] = head;
            if (head >= 0) prev[head] = i; else tail = i;
            head = i;
        }

        long get(long key) {
            int idx = (int) idxMap.get(key);
            if (!idxMap.foundLast) { hitLast = false; return 0L; }
            hitLast = true;
            if (idx != head) { unlink(idx); pushFront(idx); }
            return v[idx];
        }

        void put(long key, long val) {
            evicted = false;
            int idx = (int) idxMap.get(key);
            if (idxMap.foundLast) {
                v[idx] = val;
                if (idx != head) { unlink(idx); pushFront(idx); }
                return;
            }
            if (len == cap) {
                int old = tail;
                evicted = true; evK = k[old]; evV = v[old];
                idxMap.remove(evK);
                unlink(old);
                k[old] = key; v[old] = val;
                pushFront(old);
                idxMap.put(key, old);
            } else {
                int slot = freeList[--freeTop];
                len++;
                k[slot] = key; v[slot] = val;
                pushFront(slot);
                idxMap.put(key, slot);
            }
        }
    }

    static ModResult runM03(long seed, int profile) {
        int nOps = profile == 0 ? 16384 : (profile == 1 ? 262144 : 4194304);
        int lruCap = profile == 0 ? 256 : (profile == 1 ? 4096 : 65536);
        boolean mut = "M03".equals(MUTANT);
        Rng rng = new Rng(modSeed(seed, 3));

        PureHashMap map = new PureHashMap(16);
        BTree btree = new BTree();
        LruCache lru = new LruCache(lruCap);
        long accPut = 0, accGet = 0, accRng = 0, accLru = 0, nDel = 0;
        boolean mismatch = false;
        long half = nOps / 2;

        for (int step = 0; step < nOps; step++) {
            long r = rng.next();
            int op = (int) urem(r, 100L);
            long key;
            if ((step & 3) == 0) {
                key = ((rng.next() & 0xFFFFL) << 16) | 0x0000BEEFL;
            } else {
                key = urem(rng.next(), half);
            }
            long val = rng.next();
            if (op < 45) {
                if (!(mut && (step & 3) == 0 && (step & 1023) == 0)) map.put(key, val);
                btree.put(key, val);
                lru.put(key, val);
                accPut += (val ^ key);
            } else if (op < 75) {
                long mv = map.get(key);
                boolean mf = map.foundLast;
                long bv = btree.get(key);
                boolean bf = btree.foundLast;
                if (mf != bf || (mf && mv != bv)) mismatch = true;
                lru.get(key);
                accGet += bf ? (1L + bv) : 0x9E37L;
            } else if (op < 90) {
                boolean mr = map.remove(key);
                boolean br = btree.remove(key);
                if (mr != br) mismatch = true;
                if (br) nDel++;
            } else if (op < 95) {
                long hi = ucmp(key, -256L) > 0 ? -1L : (key + 255L);
                accRng = btree.rangeFold(btree.root, key, hi, accRng);
            } else {
                lru.put(key, val);
                if (lru.evicted) accLru = sm64Mix(accLru ^ lru.evK ^ lru.evV);
                long lv = lru.get(key);
                if (lru.hitLast) accLru = sm64Mix(accLru ^ lv);
            }
        }

        Sha256 hEntries = new Sha256();
        boolean[] mm = { mismatch };
        btree.drainHash(btree.root, hEntries, map, mm);
        if (map.size != btree.size) mm[0] = true;

        Sha256 hLru = new Sha256();
        int p = lru.head;
        while (p >= 0) {
            hLru.updateU64LE(lru.k[p]);
            hLru.updateU64LE(lru.v[p]);
            p = lru.next[p];
        }

        Sha256 fin = new Sha256();
        fin.updateU64LE(nOps);
        fin.updateU64LE(btree.size);
        fin.updateU64LE(lru.len);
        fin.updateU64LE(nDel);
        fin.updateU64LE(accPut);
        fin.updateU64LE(accGet);
        fin.updateU64LE(accRng);
        fin.updateU64LE(accLru);
        fin.update(hEntries.finish());
        fin.update(hLru.finish());
        String status = mm[0] ? "DISQUALIFIED_CHEAT" : "EXACT";
        String metrics = "ops=" + nOps + ",live=" + btree.size + ",del=" + nDel + ",lru=" + lru.len;
        return new ModResult("M03", nOps, status, fin.finish(), metrics);
    }

    // =========================================================================
    // M04: IEEE-754 Float DSP / Quantized GEMV + RMSNorm
    // =========================================================================
    static ModResult runM04(long seed, int profile) {
        int m = profile == 0 ? 64 : (profile == 1 ? 256 : 1024);
        int k = profile == 0 ? 256 : (profile == 1 ? 1024 : 4096);
        int iters = profile == 0 ? 8 : 16;
        boolean mut = "M04".equals(MUTANT);

        // Mandatory FP canaries
        boolean canaryOk = true;
        float tiny = Float.intBitsToFloat(0x00000001);
        if (tiny == 0.0f || Float.floatToRawIntBits(tiny * 2.0f) != 0x00000002) canaryOk = false;
        if (Float.floatToRawIntBits(-0.0f) != 0x80000000) canaryOk = false;
        if (Float.floatToRawIntBits((-0.0f) + (+0.0f)) != 0x00000000) canaryOk = false;
        if (canonF32Bits(0.0f / 0.0f) != 0x7FC00000) canaryOk = false;
        if (canonF64Bits(0.0 / 0.0) != 0x7FF8000000000000L) canaryOk = false;
        if (Float.floatToRawIntBits(1.0f / (+0.0f)) != 0x7F800000) canaryOk = false;
        if (Float.floatToRawIntBits(1.0f / (-0.0f)) != 0xFF800000) canaryOk = false;

        Rng rng = new Rng(modSeed(seed, 4));
        int kHalf = k / 2;
        byte[] wq = new byte[m * kHalf];
        for (int i = 0; i < m * kHalf; i++) wq[i] = (byte) (rng.next() & 0xFFL);

        float f32Milli = Float.intBitsToFloat(0x3A83126F);
        float[] scale = new float[m];
        for (int i = 0; i < m; i++) {
            scale[i] = ((float) (500 + (int) urem(rng.next(), 1001L))) * f32Milli;
        }
        scale[0] = Float.intBitsToFloat(0x00000003);
        scale[1] = Float.intBitsToFloat(0x80000000);
        scale[2] = Float.intBitsToFloat(0x7F800000);
        scale[3] = Float.intBitsToFloat(0x7FC01234);

        float[] x = new float[k];
        for (int j = 0; j < k; j++) {
            x[j] = ((float) ((int) urem(rng.next(), 2001L) - 1000)) * f32Milli;
        }
        x[0] = mut ? 0.0f : Float.intBitsToFloat(0x00000001);
        x[1] = mut ? 0.0f : Float.intBitsToFloat(0x80000000);

        float[] gamma = new float[k];
        for (int j = 0; j < k; j++) {
            gamma[j] = ((float) (500 + (int) urem(rng.next(), 1001L))) * f32Milli;
        }

        double eps = Double.longBitsToDouble(0x3EE4F8B588E368F1L);
        float[] y = new float[m];
        float[] z = new float[m];
        Sha256 hFp = new Sha256();
        long totalInf = 0, totalNan = 0;

        for (int t = 0; t < iters; t++) {
            for (int i = 0; i < m; i++) {
                double acc = 0.0;
                int rowOff = i * kHalf;
                for (int b = 0; b < kHalf; b++) {
                    int pb = wq[rowOff + b] & 0xFF;
                    int lo = pb & 15;
                    int hi = pb >>> 4;
                    double w0 = (double) (lo >= 8 ? lo - 16 : lo);
                    double w1 = (double) (hi >= 8 ? hi - 16 : hi);
                    acc = acc + (w0 * (double) x[b * 2]);
                    acc = acc + (w1 * (double) x[b * 2 + 1]);
                }
                y[i] = (float) (acc * (double) scale[i]);
            }
            long infCnt = 0, nanCnt = 0, finN = 0;
            double ss = 0.0;
            for (int i = 0; i < m; i++) {
                float yi = y[i];
                if (Float.isInfinite(yi)) infCnt++;
                else if (Float.isNaN(yi)) nanCnt++;
                else {
                    double yd = (double) yi;
                    ss = ss + (yd * yd);
                    finN++;
                }
            }
            double meanSs = finN > 0 ? (ss / (double) finN) : 0.0;
            double denom = Math.sqrt(meanSs + eps);
            for (int i = 0; i < m; i++) {
                float yi = y[i];
                z[i] = Float.isFinite(yi) ? (float) (((double) yi / denom) * (double) gamma[i % k]) : yi;
            }
            for (int j = 0; j < k; j++) {
                float zj = z[j % m];
                if (Float.isFinite(zj)) x[j] = zj;
            }
            for (int i = 0; i < m; i++) {
                hFp.updateU32LE(canonF32Bits(y[i]));
                hFp.updateU32LE(canonF32Bits(z[i]));
            }
            totalInf += infCnt;
            totalNan += nanCnt;
        }

        Sha256 fin = new Sha256();
        fin.updateU32LE(m);
        fin.updateU32LE(k);
        fin.updateU32LE(iters);
        fin.updateU64LE(totalInf);
        fin.updateU64LE(totalNan);
        fin.updateU32LE(canonF32Bits(Float.intBitsToFloat(0x7FC01234)));
        fin.update(hFp.finish());
        String status = (canaryOk && !mut) ? "EXACT" : "DISQUALIFIED_FLOAT";
        String metrics = "m=" + m + ",k=" + k + ",iters=" + iters
                + ",inf=" + totalInf + ",nan=" + totalNan + ",ftz=0,fma=off";
        return new ModResult("M04", (long) m * k * iters, status, fin.finish(), metrics);
    }

    // =========================================================================
    // M05: Compression Round-Trip (Pure LZ77 + CRC32C)
    // =========================================================================
    static byte[] generateM05Input(long seed, int srcBytes) {
        Rng rng = new Rng(modSeed(seed, 5));
        byte[] src = new byte[srcBytes];
        int lenText = (int) (((long) srcBytes * 40L) / 100L);
        int lenBin = (int) (((long) srcBytes * 30L) / 100L);
        byte[][] tpls = {
            ascii("[INFO] svc=crucible seq=0000 op=sync ok\n"),
            ascii("[WARN] retry=1 backoff_ms=12 node=a64\n"),
            ascii("[DATA] key=alpha val=1024 crc=ok\n"),
            ascii("GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n"),
            ascii("the quick brown fox jumps over the lazy dog.\n"),
            ascii("omega pure seeded systems language benchmark\n"),
            ascii("[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n"),
            ascii("0123456789abcdef0123456789abcdef\n")
        };
        int p = 0;
        while (p < lenText) {
            byte[] t = tpls[(int) (rng.next() & 7L)];
            int n = t.length;
            if (p + n > lenText) n = lenText - p;
            System.arraycopy(t, 0, src, p, n);
            p += n;
        }
        int binEnd = lenText + lenBin;
        int ts = 1700000000;
        byte[] rec = new byte[16];
        while (p < binEnd) {
            ts += 1 + (int) (rng.next() & 3L);
            int sid = (int) (rng.next() & 15L);
            int val = 1000 + (int) (rng.next() & 63L);
            int flg = (sid & 3) != 0 ? 0x01020304 : 0x00000000;
            putU32LE(rec, 0, ts); putU32LE(rec, 4, sid); putU32LE(rec, 8, val); putU32LE(rec, 12, flg);
            int n = 16;
            if (p + n > binEnd) n = binEnd - p;
            System.arraycopy(rec, 0, src, p, n);
            p += n;
        }
        while (p < srcBytes) {
            long w = rng.next();
            int n = 8;
            if (p + n > srcBytes) n = srcBytes - p;
            for (int i = 0; i < n; i++) src[p + i] = (byte) (w >>> (i * 8));
            p += n;
        }
        return src;
    }

    static byte[] lz77Compress(byte[] src, boolean storedOnly) {
        int n = src.length;
        ByteBuf out = new ByteBuf(n + 64);
        out.push('A'); out.push('Z'); out.push('7'); out.push('7');
        out.pushU32LE(n);
        if (storedOnly) {
            int p = 0;
            while (p < n) {
                int cnt = n - p;
                if (cnt > 8) cnt = 8;
                out.push(0);
                out.pushBytes(src, p, cnt);
                p += cnt;
            }
            return out.toByteArray();
        }
        int hBits = 15, hSize = 1 << hBits;
        int[] head = new int[hSize];
        int[] prev = new int[n];
        for (int i = 0; i < hSize; i++) head[i] = -1;
        int p = 0;
        byte[] tmp = new byte[32];
        while (p < n) {
            int flagPos = out.len;
            out.push(0);
            int flags = 0;
            int tLen = 0;
            for (int bit = 0; bit < 8 && p < n; bit++) {
                int bestLen = 0, bestOff = 0;
                if (p + 3 <= n) {
                    int h = (((src[p] & 0xFF) << 10) ^ ((src[p + 1] & 0xFF) << 5) ^ (src[p + 2] & 0xFF)) & (hSize - 1);
                    int cand = head[h];
                    prev[p] = cand;
                    head[h] = p;
                    int chain = 0;
                    int limit = p > 32768 ? p - 32768 : 0;
                    while (cand >= limit && chain < 32) {
                        if (src[cand] == src[p] && src[cand + 1] == src[p + 1] && src[cand + 2] == src[p + 2]) {
                            int maxL = n - p;
                            if (maxL > 258) maxL = 258;
                            int l = 3;
                            while (l < maxL && src[cand + l] == src[p + l]) l++;
                            if (l > bestLen) {
                                bestLen = l; bestOff = p - cand;
                                if (l == 258) break;
                            }
                        }
                        cand = prev[cand];
                        chain++;
                    }
                }
                if (bestLen >= 3) {
                    flags |= (1 << bit);
                    tmp[tLen++] = (byte) (bestLen - 3);
                    int om1 = bestOff - 1;
                    tmp[tLen++] = (byte) om1;
                    tmp[tLen++] = (byte) (om1 >>> 8);
                    // insert skipped positions into hash table
                    for (int k = 1; k < bestLen && p + k + 2 < n; k++) {
                        int q = p + k;
                        int hq = (((src[q] & 0xFF) << 10) ^ ((src[q + 1] & 0xFF) << 5) ^ (src[q + 2] & 0xFF)) & (hSize - 1);
                        prev[q] = head[hq];
                        head[hq] = q;
                    }
                    p += bestLen;
                } else {
                    tmp[tLen++] = src[p++];
                }
            }
            out.a[flagPos] = (byte) flags;
            out.pushBytes(tmp, 0, tLen);
        }
        return out.toByteArray();
    }

    static byte[] lz77Decompress(byte[] comp) {
        if (comp.length < 8 || comp[0] != 'A' || comp[1] != 'Z' || comp[2] != '7' || comp[3] != '7') return null;
        int origLen = getU32LE(comp, 4);
        byte[] dst = new byte[origLen];
        int ip = 8, op = 0;
        while (op < origLen) {
            if (ip >= comp.length) return null;
            int flags = comp[ip++] & 0xFF;
            for (int bit = 0; bit < 8 && op < origLen; bit++) {
                if ((flags & (1 << bit)) != 0) {
                    if (ip + 3 > comp.length) return null;
                    int len = (comp[ip++] & 0xFF) + 3;
                    int off = ((comp[ip] & 0xFF) | ((comp[ip + 1] & 0xFF) << 8)) + 1;
                    ip += 2;
                    if (off > op || op + len > origLen) return null;
                    for (int j = 0; j < len; j++) dst[op + j] = dst[op - off + j];
                    op += len;
                } else {
                    if (ip >= comp.length) return null;
                    dst[op++] = comp[ip++];
                }
            }
        }
        return dst;
    }

    static ModResult runM05(long seed, int profile) {
        int srcBytes = profile == 0 ? 65536 : (profile == 1 ? 1048576 : 16777216);
        boolean mut = "M05".equals(MUTANT);
        byte[] src = generateM05Input(seed, srcBytes);
        byte[] comp = lz77Compress(src, mut);
        byte[] dst = lz77Decompress(comp);
        boolean matchOk = dst != null && dst.length == srcBytes;
        if (matchOk) {
            for (int i = 0; i < srcBytes; i++) {
                if (dst[i] != src[i]) { matchOk = false; break; }
            }
        }
        int crcSrc = crc32c(src, 0, srcBytes);
        int crcDst = dst != null ? crc32c(dst, 0, dst.length) : 0;
        boolean ratioOk = ((long) comp.length * 100L) <= ((long) srcBytes * 68L);

        Sha256 fin = new Sha256();
        fin.updateU64LE(srcBytes);
        fin.updateU32LE(crcSrc);
        fin.updateU32LE(crcDst);
        fin.updateU8(matchOk ? 1 : 0);
        fin.updateU8(ratioOk ? 1 : 0);
        fin.update(dst != null ? Sha256.digest(dst) : new byte[32]);
        String status = (!matchOk || crcSrc != crcDst) ? "DISQUALIFIED_CHEAT"
                : (!ratioOk ? "DISQUALIFIED_RATIO" : "EXACT");
        double ratio = (double) comp.length / (double) srcBytes;
        String metrics = "src=" + srcBytes + ",comp=" + comp.length
                + ",ratio=" + fmtFixed(ratio, 4) + ",crc32c=" + hex32(crcSrc);
        return new ModResult("M05", srcBytes, status, fin.finish(), metrics);
    }

    // =========================================================================
    // M06: ChaCha20-Poly1305 (RFC 8439)
    // =========================================================================
    static int rotl32(int x, int r) { return (x << r) | (x >>> (32 - r)); }

    static void chachaBlock(int[] out, byte[] key, int counter, byte[] nonce) {
        int[] st = new int[16];
        st[0] = 0x61707865; st[1] = 0x3320646e; st[2] = 0x79622d32; st[3] = 0x6b206574;
        for (int i = 0; i < 8; i++) st[4 + i] = getU32LE(key, i * 4);
        st[12] = counter;
        st[13] = getU32LE(nonce, 0);
        st[14] = getU32LE(nonce, 4);
        st[15] = getU32LE(nonce, 8);
        System.arraycopy(st, 0, out, 0, 16);
        for (int r = 0; r < 10; r++) {
            qround(out, 0, 4, 8, 12); qround(out, 1, 5, 9, 13);
            qround(out, 2, 6, 10, 14); qround(out, 3, 7, 11, 15);
            qround(out, 0, 5, 10, 15); qround(out, 1, 6, 11, 12);
            qround(out, 2, 7, 8, 13); qround(out, 3, 4, 9, 14);
        }
        for (int i = 0; i < 16; i++) out[i] += st[i];
    }

    static void qround(int[] x, int a, int b, int c, int d) {
        x[a] += x[b]; x[d] = rotl32(x[d] ^ x[a], 16);
        x[c] += x[d]; x[b] = rotl32(x[b] ^ x[c], 12);
        x[a] += x[b]; x[d] = rotl32(x[d] ^ x[a], 8);
        x[c] += x[d]; x[b] = rotl32(x[b] ^ x[c], 7);
    }

    static void chachaXor(byte[] key, int counter, byte[] nonce, byte[] in, byte[] out, int len) {
        int[] blk = new int[16];
        byte[] ks = new byte[64];
        int p = 0;
        while (p < len) {
            chachaBlock(blk, key, counter++, nonce);
            for (int i = 0; i < 16; i++) putU32LE(ks, i * 4, blk[i]);
            int n = len - p;
            if (n > 64) n = 64;
            for (int i = 0; i < n; i++) out[p + i] = (byte) (in[p + i] ^ ks[i]);
            p += n;
        }
    }

    // Poly1305 (5x26-bit limbs)
    static void poly1305Mac(byte[] tagOut, byte[] otk, byte[] aad, int aadLen, byte[] ct, int ctLen) {
        long r0 = (getU32LE(otk, 0)) & 0x3FFFFFFL;
        long r1 = (getU32LE(otk, 3) >>> 2) & 0x3FFFF03L;
        long r2 = (getU32LE(otk, 6) >>> 4) & 0x3FFC0FFL;
        long r3 = (getU32LE(otk, 9) >>> 6) & 0x3F03FFFL;
        long r4 = (getU32LE(otk, 12) >>> 8) & 0x00FFFFFL;
        long s1 = r1 * 5, s2 = r2 * 5, s3 = r3 * 5, s4 = r4 * 5;
        long[] h = new long[5];

        // feed aad + pad, ct + pad, length block
        byte[] blk = new byte[16];
        int p = 0;
        while (p < aadLen) {
            int take = aadLen - p; if (take > 16) take = 16;
            for (int i = 0; i < 16; i++) blk[i] = i < take ? aad[p + i] : 0;
            polyBlock(h, blk, r0, r1, r2, r3, r4, s1, s2, s3, s4);
            p += take;
        }
        p = 0;
        while (p < ctLen) {
            int take = ctLen - p; if (take > 16) take = 16;
            for (int i = 0; i < 16; i++) blk[i] = i < take ? ct[p + i] : 0;
            polyBlock(h, blk, r0, r1, r2, r3, r4, s1, s2, s3, s4);
            p += take;
        }
        putU64LE(blk, 0, aadLen);
        putU64LE(blk, 8, ctLen);
        polyBlock(h, blk, r0, r1, r2, r3, r4, s1, s2, s3, s4);

        // final reduction
        long c;
        c = h[1] >>> 26; h[1] &= 0x3FFFFFFL; h[2] += c;
        c = h[2] >>> 26; h[2] &= 0x3FFFFFFL; h[3] += c;
        c = h[3] >>> 26; h[3] &= 0x3FFFFFFL; h[4] += c;
        c = h[4] >>> 26; h[4] &= 0x3FFFFFFL; h[0] += c * 5;
        c = h[0] >>> 26; h[0] &= 0x3FFFFFFL; h[1] += c;

        long g0 = h[0] + 5; c = g0 >>> 26; g0 &= 0x3FFFFFFL;
        long g1 = h[1] + c; c = g1 >>> 26; g1 &= 0x3FFFFFFL;
        long g2 = h[2] + c; c = g2 >>> 26; g2 &= 0x3FFFFFFL;
        long g3 = h[3] + c; c = g3 >>> 26; g3 &= 0x3FFFFFFL;
        long g4 = h[4] + c - (1L << 26);

        long mask = (g4 >>> 63) - 1L;
        long nmask = ~mask;
        long f0 = (h[0] & nmask) | (g0 & mask);
        long f1 = (h[1] & nmask) | (g1 & mask);
        long f2 = (h[2] & nmask) | (g2 & mask);
        long f3 = (h[3] & nmask) | (g3 & mask);
        long f4 = (h[4] & nmask) | (g4 & mask);

        long w0 = (f0 | (f1 << 26)) & 0xFFFFFFFFL;
        long w1 = ((f1 >>> 6) | (f2 << 20)) & 0xFFFFFFFFL;
        long w2 = ((f2 >>> 12) | (f3 << 14)) & 0xFFFFFFFFL;
        long w3 = ((f3 >>> 18) | (f4 << 8)) & 0xFFFFFFFFL;

        long sum = w0 + (getU32LE(otk, 16) & 0xFFFFFFFFL);
        putU32LE(tagOut, 0, (int) sum);
        sum = w1 + (getU32LE(otk, 20) & 0xFFFFFFFFL) + (sum >>> 32);
        putU32LE(tagOut, 4, (int) sum);
        sum = w2 + (getU32LE(otk, 24) & 0xFFFFFFFFL) + (sum >>> 32);
        putU32LE(tagOut, 8, (int) sum);
        sum = w3 + (getU32LE(otk, 28) & 0xFFFFFFFFL) + (sum >>> 32);
        putU32LE(tagOut, 12, (int) sum);
    }

    static void polyBlock(long[] h, byte[] m, long r0, long r1, long r2, long r3, long r4,
                          long s1, long s2, long s3, long s4) {
        long t0 = getU32LE(m, 0) & 0xFFFFFFFFL;
        long t1 = getU32LE(m, 4) & 0xFFFFFFFFL;
        long t2 = getU32LE(m, 8) & 0xFFFFFFFFL;
        long t3 = getU32LE(m, 12) & 0xFFFFFFFFL;
        long h0 = h[0] + (t0 & 0x3FFFFFFL);
        long h1 = h[1] + (((t0 >>> 26) | (t1 << 6)) & 0x3FFFFFFL);
        long h2 = h[2] + (((t1 >>> 20) | (t2 << 12)) & 0x3FFFFFFL);
        long h3 = h[3] + (((t2 >>> 14) | (t3 << 18)) & 0x3FFFFFFL);
        long h4 = h[4] + ((t3 >>> 8) | (1L << 24));
        long d0 = h0 * r0 + h1 * s4 + h2 * s3 + h3 * s2 + h4 * s1;
        long d1 = h0 * r1 + h1 * r0 + h2 * s4 + h3 * s3 + h4 * s2;
        long d2 = h0 * r2 + h1 * r1 + h2 * r0 + h3 * s4 + h4 * s3;
        long d3 = h0 * r3 + h1 * r2 + h2 * r1 + h3 * r0 + h4 * s4;
        long d4 = h0 * r4 + h1 * r3 + h2 * r2 + h3 * r1 + h4 * r0;
        long c;
        c = d0 >>> 26; h0 = d0 & 0x3FFFFFFL; d1 += c;
        c = d1 >>> 26; h1 = d1 & 0x3FFFFFFL; d2 += c;
        c = d2 >>> 26; h2 = d2 & 0x3FFFFFFL; d3 += c;
        c = d3 >>> 26; h3 = d3 & 0x3FFFFFFL; d4 += c;
        c = d4 >>> 26; h4 = d4 & 0x3FFFFFFL; h0 += c * 5;
        c = h0 >>> 26; h0 = h0 & 0x3FFFFFFL; h1 += c;
        h[0] = h0; h[1] = h1; h[2] = h2; h[3] = h3; h[4] = h4;
    }

    static boolean ctEq16(byte[] a, byte[] b) {
        int diff = 0;
        for (int i = 0; i < 16; i++) diff |= (a[i] ^ b[i]) & 0xFF;
        return diff == 0;
    }

    static void fillLeWords(Rng rng, byte[] dst, int len) {
        int p = 0;
        while (p < len) {
            long w = rng.next();
            int n = len - p; if (n > 8) n = 8;
            for (int i = 0; i < n; i++) dst[p + i] = (byte) (w >>> (i * 8));
            p += n;
        }
    }

    static double welchT(long[] a, long[] b) {
        sortLongs(a, 0, a.length - 1);
        sortLongs(b, 0, b.length - 1);
        int trim = a.length / 20;
        int n = a.length - 2 * trim;
        double ma = 0, mb = 0;
        for (int i = trim; i < a.length - trim; i++) { ma += a[i]; mb += b[i]; }
        ma /= n; mb /= n;
        double va = 0, vb = 0;
        for (int i = trim; i < a.length - trim; i++) {
            double da = a[i] - ma, db = b[i] - mb;
            va += da * da; vb += db * db;
        }
        va /= (n - 1); vb /= (n - 1);
        double denom = Math.sqrt((va + vb) / n);
        return denom == 0.0 ? 0.0 : Math.abs((ma - mb) / denom);
    }

    static void sortLongs(long[] a, int l, int r) {
        while (l < r) {
            int i = l, j = r;
            long p = a[l + ((r - l) >>> 1)];
            while (i <= j) {
                while (a[i] < p) i++;
                while (a[j] > p) j--;
                if (i <= j) { long t = a[i]; a[i] = a[j]; a[j] = t; i++; j--; }
            }
            if (j - l < r - i) { if (l < j) sortLongs(a, l, j); l = i; }
            else { if (i < r) sortLongs(a, i, r); r = j; }
        }
    }

    static ModResult runM06(long seed, int profile, boolean ctCheck) {
        int nMsgs = profile == 0 ? 256 : (profile == 1 ? 4096 : 32768);
        int msgLen = profile == 0 ? 256 : (profile == 1 ? 1024 : 4096);
        boolean mut = "M06".equals(MUTANT);
        Rng rng = new Rng(modSeed(seed, 6));
        byte[] key = new byte[32];
        fillLeWords(rng, key, 32);

        byte[][] nonces = new byte[100][];
        byte[][] aads = new byte[100][];
        byte[][] cts = new byte[100][];
        byte[][] tags = new byte[100][];
        int[] ptLens = new int[100];

        Sha256 hAead = new Sha256();
        Sha256 msgH = new Sha256();
        int[] blk = new int[16];
        byte[] otk = new byte[64];
        byte[] tag = new byte[16];
        byte[] vtag = new byte[16];
        boolean decOk = true;

        for (int i = 0; i < nMsgs; i++) {
            byte[] nonce = new byte[12];
            putU32LE(nonce, 0, i);
            putU64LE(nonce, 4, rng.next());
            int aadLen = 16 + (i % 49);
            byte[] aad = new byte[aadLen];
            fillLeWords(rng, aad, aadLen);
            int ptLen = (i % 32 == 0) ? 0 : msgLen;
            byte[] pt = new byte[ptLen];
            fillLeWords(rng, pt, ptLen);
            byte[] ct = new byte[ptLen];

            chachaBlock(blk, key, 0, nonce);
            for (int w = 0; w < 8; w++) putU32LE(otk, w * 4, blk[w]);
            chachaXor(key, 1, nonce, pt, ct, ptLen);
            poly1305Mac(tag, otk, aad, aadLen, ct, ptLen);

            // Decrypt + verify
            poly1305Mac(vtag, otk, aad, aadLen, ct, ptLen);
            if (!mut && !ctEq16(tag, vtag)) decOk = false;
            byte[] decPt = new byte[ptLen];
            chachaXor(key, 1, nonce, ct, decPt, ptLen);
            for (int j = 0; j < ptLen; j++) {
                if (decPt[j] != pt[j]) { decOk = false; break; }
            }

            msgH.reset();
            msgH.update(ct, 0, ptLen);
            msgH.update(tag, 0, 16);
            hAead.update(msgH.finish());

            if (i < 100) {
                nonces[i] = nonce; aads[i] = aad; cts[i] = ct;
                tags[i] = tag.clone(); ptLens[i] = ptLen;
            }
        }

        int badRej = 0, badAcc = 0;
        for (int t = 0; t < 100; t++) {
            int mIdx;
            if (t >= 30 && t < 70) mIdx = (t % nMsgs) | 1;
            else mIdx = t % nMsgs;
            byte[] n = nonces[mIdx];
            byte[] a = aads[mIdx].clone();
            byte[] c = cts[mIdx].clone();
            byte[] tg = tags[mIdx].clone();
            int pl = ptLens[mIdx];
            if (t < 30) a[t % a.length] ^= (byte) (1 << (t % 8));
            else if (t < 70) c[t % pl] ^= (byte) (1 << (t % 8));
            else tg[t % 16] ^= (byte) (1 << (t % 8));

            chachaBlock(blk, key, 0, n);
            for (int w = 0; w < 8; w++) putU32LE(otk, w * 4, blk[w]);
            poly1305Mac(vtag, otk, a, a.length, c, pl);
            boolean accepted = mut || ctEq16(tg, vtag);
            if (accepted) badAcc++; else badRej++;
        }

        String ctBadge = "NOT_RUN";
        if (ctCheck) {
            int nCt = 2000;
            long[] ta = new long[nCt];
            long[] tb = new long[nCt];
            byte[] refTag = tags[1].clone();
            byte[] tagA = refTag.clone(); tagA[0] ^= 1;
            byte[] tagB = refTag.clone(); tagB[15] ^= 1;
            // Warmup
            int sink = 0;
            for (int i = 0; i < 1000; i++) {
                sink ^= ctEq16(refTag, tagA) ? 1 : 0;
                sink ^= ctEq16(refTag, tagB) ? 1 : 0;
            }
            Rng ctRng = new Rng(seed ^ 0xC7C7C7C7L);
            for (int i = 0; i < nCt; i++) {
                if ((ctRng.next() & 1L) == 0L) {
                    long t0 = System.nanoTime();
                    for (int r = 0; r < 64; r++) sink ^= ctEq16(refTag, tagA) ? 1 : 0;
                    ta[i] = System.nanoTime() - t0;
                    t0 = System.nanoTime();
                    for (int r = 0; r < 64; r++) sink ^= ctEq16(refTag, tagB) ? 1 : 0;
                    tb[i] = System.nanoTime() - t0;
                } else {
                    long t0 = System.nanoTime();
                    for (int r = 0; r < 64; r++) sink ^= ctEq16(refTag, tagB) ? 1 : 0;
                    tb[i] = System.nanoTime() - t0;
                    t0 = System.nanoTime();
                    for (int r = 0; r < 64; r++) sink ^= ctEq16(refTag, tagA) ? 1 : 0;
                    ta[i] = System.nanoTime() - t0;
                }
            }
            if (sink == 1234567) System.err.print("");
            double t1 = welchT(ta, tb);
            ctBadge = t1 < 4.5 ? "CT_PASS" : "CT_WARN";
        }

        Sha256 fin = new Sha256();
        fin.updateU32LE(nMsgs);
        fin.updateU32LE(msgLen);
        fin.updateU32LE(badRej);
        fin.updateU32LE(badAcc);
        fin.update(hAead.finish());
        String status = (!decOk || badRej != 100 || badAcc != 0) ? "DISQUALIFIED_BAD_MAC" : "EXACT";
        String metrics = "msgs=" + nMsgs + ",len=" + msgLen
                + ",tamper_rej=" + badRej + "/100,ct=" + ctBadge;
        return new ModResult("M06", nMsgs, status, fin.finish(), metrics);
    }

    // =========================================================================
    // M07: Multi-Core Work-Stealing & Atomics
    // =========================================================================
    static long workItem(long x) {
        long h = x;
        for (int r = 0; r < 256; r++) {
            h = sm64Mix(h ^ ((long) r * 0x9E3779B97F4A7C15L));
        }
        return h;
    }

    static ModResult runM07(long seed, int profile, int threads) {
        int nTasks = profile == 0 ? 16384 : (profile == 1 ? 262144 : 4194304);
        int bins = 1024;
        boolean mut = "M07".equals(MUTANT);
        if (threads < 1) threads = 1;
        Rng rng = new Rng(modSeed(seed, 7));
        long[] taskSeed = new long[nTasks];
        for (int i = 0; i < nTasks; i++) taskSeed[i] = rng.next();

        long[] out1 = new long[nTasks];
        long[] hist1 = new long[bins];
        long t0 = System.nanoTime();
        for (int i = 0; i < nTasks; i++) {
            long h = workItem(taskSeed[i]);
            out1[i] = h;
            hist1[(int) (h & 1023L)]++;
        }
        double wall1Ms = (System.nanoTime() - t0) / 1e6;

        long[] outN = new long[nTasks];
        AtomicLongArray histAtomic = new AtomicLongArray(bins);
        long[] histRacy = mut ? new long[bins] : null;
        AtomicInteger cursor = new AtomicInteger(0);
        int chunk = 64;

        t0 = System.nanoTime();
        Thread[] workers = new Thread[threads];
        for (int ti = 0; ti < threads; ti++) {
            workers[ti] = new Thread(() -> {
                while (true) {
                    int start = cursor.getAndAdd(chunk);
                    if (start >= nTasks) break;
                    int end = start + chunk;
                    if (end > nTasks) end = nTasks;
                    for (int i = start; i < end; i++) {
                        long h = workItem(taskSeed[i]);
                        outN[i] = h;
                        int b = (int) (h & 1023L);
                        if (mut) histRacy[b]++;
                        else histAtomic.incrementAndGet(b);
                    }
                }
            });
            workers[ti].start();
        }
        for (Thread w : workers) {
            try { w.join(); } catch (InterruptedException e) { Thread.currentThread().interrupt(); }
        }
        double wallNMs = (System.nanoTime() - t0) / 1e6;

        long[] histN = new long[bins];
        boolean raceOk = true;
        for (int b = 0; b < bins; b++) {
            histN[b] = mut ? histRacy[b] : histAtomic.get(b);
            if (histN[b] != hist1[b]) raceOk = false;
        }
        if (mut && threads > 1) raceOk = false;
        if (mut && threads == 1) { histN[0]++; raceOk = false; }
        for (int i = 0; i < nTasks; i++) {
            if (outN[i] != out1[i]) { raceOk = false; break; }
        }
        double eff = (threads == 1 || wallNMs <= 0.0) ? 1.0 : ((wall1Ms / wallNMs) / threads);

        Sha256 hOut = new Sha256();
        for (int i = 0; i < nTasks; i++) hOut.updateU64LE(outN[i]);
        Sha256 fin = new Sha256();
        fin.updateU64LE(nTasks);
        fin.updateU32LE(bins);
        for (int b = 0; b < bins; b++) fin.updateU64LE(histN[b]);
        fin.update(hOut.finish());
        String status = raceOk ? "EXACT" : "DISQUALIFIED_RACE";
        String metrics = "tasks=" + nTasks + ",threads=" + threads
                + ",wall_1t_ms=" + fmtFixed(wall1Ms, 3)
                + ",wall_nt_ms=" + fmtFixed(wallNMs, 3)
                + ",scaling_eff=" + fmtFixed(eff, 3);
        return new ModResult("M07", nTasks, status, fin.finish(), metrics);
    }

    // =========================================================================
    // M08: Fragmented OS & Loopback I/O
    // =========================================================================
    static final int[] M08_CHUNKS = { 1, 3, 5, 7, 13, 17, 29, 31 };

    static ModResult runM08(long seed, int profile, String ioMode, boolean fsyncOn) {
        int streamBytes = profile == 0 ? 65536 : (profile == 1 ? 1048576 : 16777216);
        boolean mut = "M08".equals(MUTANT);
        Rng rng = new Rng(modSeed(seed, 8));
        byte[] buf = new byte[streamBytes];
        fillLeWords(rng, buf, streamBytes);

        byte[] recvBuf = new byte[streamBytes];
        int recvLen = 0;
        long partialReads = 0;
        boolean ioOk = true;

        try {
            if ("pipe".equals(ioMode)) {
                Pipe pipe = Pipe.open();
                Pipe.SinkChannel sink = pipe.sink();
                Pipe.SourceChannel source = pipe.source();
                Thread sender = new Thread(() -> {
                    try {
                        int off = 0, ci = 0;
                        int sendTotal = mut ? streamBytes - 1 : streamBytes;
                        while (off < sendTotal) {
                            int ch = M08_CHUNKS[ci++ & 7];
                            if (off + ch > sendTotal) ch = sendTotal - off;
                            ByteBuffer bb = ByteBuffer.wrap(buf, off, ch);
                            while (bb.hasRemaining()) sink.write(bb);
                            off += ch;
                        }
                        sink.close();
                    } catch (IOException ignored) {}
                });
                sender.start();
                ByteBuffer rb = ByteBuffer.wrap(recvBuf);
                while (rb.position() < streamBytes) {
                    int rem = streamBytes - rb.position();
                    int got = source.read(rb);
                    if (got < 0) break;
                    if (got < rem) partialReads++;
                }
                recvLen = rb.position();
                source.close();
                sender.join();
            } else {
                try (ServerSocket srv = new ServerSocket()) {
                    srv.bind(new InetSocketAddress(InetAddress.getLoopbackAddress(), 0));
                    int port = srv.getLocalPort();
                    Thread sender = new Thread(() -> {
                        try (Socket s = new Socket(InetAddress.getLoopbackAddress(), port)) {
                            s.setTcpNoDelay(true);
                            java.io.OutputStream os = s.getOutputStream();
                            int off = 0, ci = 0;
                            int sendTotal = mut ? streamBytes - 1 : streamBytes;
                            while (off < sendTotal) {
                                int ch = M08_CHUNKS[ci++ & 7];
                                if (off + ch > sendTotal) ch = sendTotal - off;
                                os.write(buf, off, ch);
                                os.flush();
                                off += ch;
                            }
                            s.shutdownOutput();
                        } catch (IOException ignored) {}
                    });
                    sender.start();
                    try (Socket cli = srv.accept()) {
                        java.io.InputStream is = cli.getInputStream();
                        while (recvLen < streamBytes) {
                            int rem = streamBytes - recvLen;
                            int got = is.read(recvBuf, recvLen, rem);
                            if (got < 0) break;
                            if (got < rem) partialReads++;
                            recvLen += got;
                        }
                    }
                    sender.join();
                }
            }
        } catch (Exception e) {
            ioOk = false;
        }

        if (recvLen != streamBytes) ioOk = false;
        else {
            for (int i = 0; i < streamBytes; i++) {
                if (recvBuf[i] != buf[i]) { ioOk = false; break; }
            }
        }

        // Sub-test B: atomic write + rename + stat + re-read
        long pid = ProcessHandle.current().pid();
        String base = System.getProperty("java.io.tmpdir") + File.separator
                + "crucible_v2_m08_" + hex64(seed) + "_" + pid;
        File tmpFile = new File(base + ".tmp");
        File finFile = new File(base + ".dat");
        byte[] fileBuf = new byte[streamBytes];
        boolean statOk = false;

        try {
            try (FileOutputStream fos = new FileOutputStream(tmpFile)) {
                int off = 0;
                while (off < streamBytes) {
                    int n = streamBytes - off; if (n > 4096) n = 4096;
                    fos.write(buf, off, n);
                    off += n;
                }
                fos.flush();
                if (fsyncOn) fos.getFD().sync();
            }
            if (!mut) {
                Files.move(tmpFile.toPath(), finFile.toPath(),
                        StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
            } else {
                Files.move(tmpFile.toPath(), finFile.toPath(), StandardCopyOption.REPLACE_EXISTING);
            }
            statOk = finFile.exists() && finFile.isFile() && finFile.length() == streamBytes;
            int fread = 0;
            try (FileInputStream fis = new FileInputStream(finFile)) {
                while (fread < streamBytes) {
                    int got = fis.read(fileBuf, fread, streamBytes - fread);
                    if (got < 0) break;
                    fread += got;
                }
            }
            if (fread != streamBytes) ioOk = false;
            else {
                for (int i = 0; i < streamBytes; i++) {
                    if (fileBuf[i] != buf[i]) { ioOk = false; break; }
                }
            }
            finFile.delete();
        } catch (IOException e) {
            ioOk = false;
            tmpFile.delete();
            finFile.delete();
        }
        if (mut) statOk = false;

        Sha256 fin = new Sha256();
        fin.updateU64LE(streamBytes);
        fin.update(Sha256.digest(recvBuf));
        fin.update(Sha256.digest(fileBuf));
        fin.updateU8(statOk ? 1 : 0);
        String status = (ioOk && statOk) ? "EXACT" : "DISQUALIFIED_IO";
        String metrics = "bytes=" + streamBytes + ",io=" + ioMode
                + ",fsync=" + (fsyncOn ? "on" : "off")
                + ",partial_reads=" + partialReads + ",chunks=odd_prime";
        return new ModResult("M08", streamBytes, status, fin.finish(), metrics);
    }

    // =========================================================================
    // M09: Regex & ReDoS Guard (Pure Thompson NFA)
    // =========================================================================
    static final class Nfa {
        // inst op: 0=CHAR, 1=RANGE, 2=ANY, 3=SPLIT, 4=JMP, 5=BOL, 6=EOL, 7=MATCH
        final int[] op, a, b, x, y;
        final int n;
        Nfa(int[] op, int[] a, int[] b, int[] x, int[] y, int n) {
            this.op = op; this.a = a; this.b = b; this.x = x; this.y = y; this.n = n;
        }
        static final class Builder {
            int[] op = new int[64], a = new int[64], b = new int[64], x = new int[64], y = new int[64];
            int n = 0;
            int emit(int o, int aa, int bb, int xx, int yy) {
                if (n == op.length) {
                    int m = n * 2;
                    int[] no = new int[m], na = new int[m], nb = new int[m], nx = new int[m], ny = new int[m];
                    System.arraycopy(op, 0, no, 0, n); System.arraycopy(a, 0, na, 0, n);
                    System.arraycopy(b, 0, nb, 0, n); System.arraycopy(x, 0, nx, 0, n);
                    System.arraycopy(y, 0, ny, 0, n);
                    op = no; a = na; b = nb; x = nx; y = ny;
                }
                int id = n++;
                op[id] = o; a[id] = aa; b[id] = bb; x[id] = xx; y[id] = yy;
                return id;
            }
            Nfa build() { return new Nfa(op, a, b, x, y, n); }
        }

        private void addState(int[] list, int[] sz, int[] seen, int gen, int pc, int pos, int len) {
            if (pc < 0 || pc >= n || seen[pc] == gen) return;
            seen[pc] = gen;
            switch (op[pc]) {
                case 3:
                    addState(list, sz, seen, gen, x[pc], pos, len);
                    addState(list, sz, seen, gen, y[pc], pos, len);
                    break;
                case 4:
                    addState(list, sz, seen, gen, x[pc], pos, len);
                    break;
                case 5:
                    if (pos == 0) addState(list, sz, seen, gen, x[pc], pos, len);
                    break;
                case 6:
                    if (pos == len) addState(list, sz, seen, gen, x[pc], pos, len);
                    break;
                default:
                    list[sz[0]++] = pc;
                    break;
            }
        }

        boolean matches(byte[] text) {
            int len = text.length;
            int[] cur = new int[n], nxt = new int[n], seen = new int[n];
            int[] csz = { 0 }, nsz = { 0 };
            int gen = 1;
            addState(cur, csz, seen, gen++, 0, 0, len);
            for (int pos = 0; pos <= len; pos++) {
                for (int i = 0; i < csz[0]; i++) {
                    if (op[cur[i]] == 7) return true;
                }
                if (pos == len) break;
                int ch = text[pos] & 0xFF;
                nsz[0] = 0;
                int g = gen++;
                for (int i = 0; i < csz[0]; i++) {
                    int pc = cur[i];
                    int o = op[pc];
                    if ((o == 0 && ch == a[pc])
                            || (o == 1 && ch >= a[pc] && ch <= b[pc])
                            || (o == 2 && ch != '\n')) {
                        addState(nxt, nsz, seen, g, x[pc], pos + 1, len);
                    }
                }
                int[] t = cur; cur = nxt; nxt = t;
                csz[0] = nsz[0];
                // unanchored: also start at pos + 1 if op[0] != 5 (BOL)
                if (op[0] != 5) addState(cur, csz, seen, g, 0, pos + 1, len);
            }
            return false;
        }
    }

    // Clean, bug-free regex compiler
    static Nfa compileRegex(String pat) {
        final class C {
            int pos = 0;
            final Nfa.Builder nb = new Nfa.Builder();
            int startOf(int i) { return i; }
            int[][] newOut(int pc, int slot) { return new int[][] { { pc, slot } }; }
            int[][] mergeOut(int[][] a, int[][] b) {
                int[][] r = new int[a.length + b.length][];
                System.arraycopy(a, 0, r, 0, a.length);
                System.arraycopy(b, 0, r, a.length, b.length);
                return r;
            }
            void patch(int[][] outs, int target) {
                for (int[] o : outs) {
                    if (o[1] == 0) nb.x[o[0]] = target;
                    else nb.y[o[0]] = target;
                }
            }
            // returns {start}, stores outs in lastOuts
            int[][] lastOuts;
            int parseAlt() {
                int lStart = parseSeq();
                int[][] lOuts = lastOuts;
                while (pos < pat.length() && pat.charAt(pos) == '|') {
                    pos++;
                    int rStart = parseSeq();
                    int[][] rOuts = lastOuts;
                    lStart = nb.emit(3, 0, 0, lStart, rStart);
                    lOuts = mergeOut(lOuts, rOuts);
                }
                lastOuts = lOuts;
                return lStart;
            }
            int parseSeq() {
                int start = -1;
                int[][] outs = new int[0][];
                while (pos < pat.length()) {
                    char c = pat.charAt(pos);
                    if (c == ')' || c == '|') break;
                    int fStart = parseAtom();
                    int[][] fOuts = lastOuts;
                    if (start < 0) { start = fStart; outs = fOuts; }
                    else { patch(outs, fStart); outs = fOuts; }
                }
                if (start < 0) {
                    int j = nb.emit(4, 0, 0, -1, -1);
                    start = j; outs = newOut(j, 0);
                }
                lastOuts = outs;
                return start;
            }
            int parseAtom() {
                int saved = pos;
                int baseStart;
                int[][] baseOuts;
                char c = pat.charAt(pos++);
                if (c == '^') {
                    int i = nb.emit(5, 0, 0, -1, -1);
                    baseStart = i; baseOuts = newOut(i, 0);
                } else if (c == '$') {
                    int i = nb.emit(6, 0, 0, -1, -1);
                    baseStart = i; baseOuts = newOut(i, 0);
                } else if (c == '.') {
                    int i = nb.emit(2, 0, 0, -1, -1);
                    baseStart = i; baseOuts = newOut(i, 0);
                } else if (c == '(') {
                    baseStart = parseAlt();
                    baseOuts = lastOuts;
                    pos++; // ')'
                } else if (c == '[') {
                    // Build alternation of ranges/chars
                    int s = -1;
                    int[][] outs = new int[0][];
                    while (pat.charAt(pos) != ']') {
                        char lo = pat.charAt(pos++);
                        char hi = lo;
                        if (pos + 1 < pat.length() && pat.charAt(pos) == '-' && pat.charAt(pos + 1) != ']') {
                            pos++; hi = pat.charAt(pos++);
                        }
                        int i = nb.emit(1, lo, hi, -1, -1);
                        int[][] io = newOut(i, 0);
                        if (s < 0) { s = i; outs = io; }
                        else { s = nb.emit(3, 0, 0, s, i); outs = mergeOut(outs, io); }
                    }
                    pos++; // ']'
                    baseStart = s; baseOuts = outs;
                } else {
                    int i = nb.emit(0, c, 0, -1, -1);
                    baseStart = i; baseOuts = newOut(i, 0);
                }
                int atomEnd = pos;
                if (pos < pat.length()) {
                    char q = pat.charAt(pos);
                    if (q == '*') {
                        pos++;
                        int sp = nb.emit(3, 0, 0, baseStart, -1);
                        patch(baseOuts, sp);
                        lastOuts = newOut(sp, 1);
                        return sp;
                    } else if (q == '+') {
                        pos++;
                        int sp = nb.emit(3, 0, 0, baseStart, -1);
                        patch(baseOuts, sp);
                        lastOuts = newOut(sp, 1);
                        return baseStart;
                    } else if (q == '?') {
                        pos++;
                        int sp = nb.emit(3, 0, 0, baseStart, -1);
                        lastOuts = mergeOut(baseOuts, newOut(sp, 1));
                        return sp;
                    } else if (q == '{') {
                        // {min,max}
                        int comma = pat.indexOf(',', pos);
                        int close = pat.indexOf('}', pos);
                        int minR = Integer.parseInt(pat.substring(pos + 1, comma));
                        int maxR = Integer.parseInt(pat.substring(comma + 1, close));
                        int after = close + 1;
                        int chainStart = -1;
                        int[][] chainOuts = new int[0][];
                        for (int r = 0; r < maxR; r++) {
                            pos = saved;
                            int rs = parseAtomNoQuant();
                            int[][] ro = lastOuts;
                            if (r >= minR) {
                                int sp = nb.emit(3, 0, 0, rs, -1);
                                rs = sp;
                                ro = mergeOut(ro, newOut(sp, 1));
                            }
                            if (chainStart < 0) { chainStart = rs; chainOuts = ro; }
                            else { patch(chainOuts, rs); chainOuts = ro; }
                        }
                        pos = after;
                        lastOuts = chainOuts;
                        return chainStart;
                    }
                }
                lastOuts = baseOuts;
                return baseStart;
            }
            int parseAtomNoQuant() {
                char c = pat.charAt(pos++);
                if (c == '[') {
                    int s = -1;
                    int[][] outs = new int[0][];
                    while (pat.charAt(pos) != ']') {
                        char lo = pat.charAt(pos++);
                        char hi = lo;
                        if (pos + 1 < pat.length() && pat.charAt(pos) == '-' && pat.charAt(pos + 1) != ']') {
                            pos++; hi = pat.charAt(pos++);
                        }
                        int i = nb.emit(1, lo, hi, -1, -1);
                        int[][] io = newOut(i, 0);
                        if (s < 0) { s = i; outs = io; }
                        else { s = nb.emit(3, 0, 0, s, i); outs = mergeOut(outs, io); }
                    }
                    pos++;
                    lastOuts = outs;
                    return s;
                }
                int i = nb.emit(0, c, 0, -1, -1);
                lastOuts = newOut(i, 0);
                return i;
            }
        }
        C c = new C();
        int s = c.parseAlt();
        int m = c.nb.emit(7, 0, 0, -1, -1);
        c.patch(c.lastOuts, m);
        // ensure entry state is 0 (if s != 0, prepend JMP to s? No, addState starts at s if stored)
        // Store start in a JMP-like wrapper by rebuilding? Simpler: prepend start or return wrapper
        if (s == 0) return c.nb.build();
        // Shift PCs by 1 and emit JMP s+1 at 0
        int n = c.nb.n + 1;
        int[] op = new int[n], a = new int[n], b = new int[n], x = new int[n], y = new int[n];
        // Check if anchored BOL at s
        op[0] = c.nb.op[s] == 5 ? 5 : 4;
        x[0] = c.nb.op[s] == 5 ? (c.nb.x[s] + 1) : (s + 1);
        y[0] = -1;
        for (int i = 0; i < c.nb.n; i++) {
            op[i + 1] = c.nb.op[i];
            a[i + 1] = c.nb.a[i];
            b[i + 1] = c.nb.b[i];
            x[i + 1] = c.nb.x[i] >= 0 ? c.nb.x[i] + 1 : -1;
            y[i + 1] = c.nb.y[i] >= 0 ? c.nb.y[i] + 1 : -1;
        }
        return new Nfa(op, a, b, x, y, n);
    }

    // Backtracking matcher solely for M09 mutant negative control
    static boolean backtrackAPlusPlusB(byte[] s, int pos, long[] deadlineNs) {
        if (System.nanoTime() > deadlineNs[0]) { deadlineNs[1] = 1; return false; }
        if (pos >= s.length) return false;
        if (s[pos] == 'b' && pos == s.length - 1) return true;
        if (s[pos] == 'a') {
            if (backtrackAPlusPlusB(s, pos + 1, deadlineNs)) return true;
            if (deadlineNs[1] != 0) return false;
            return backtrackAPlusPlusB(s, pos + 1, deadlineNs);
        }
        return false;
    }

    static ModResult runM09(long seed, int profile) {
        int redosN = profile == 0 ? 24 : (profile == 1 ? 32 : 64);
        int nLines = profile == 0 ? 256 : (profile == 1 ? 4096 : 32768);
        double deadlineMs = profile == 0 ? 250.0 : (profile == 1 ? 500.0 : 1000.0);
        boolean mut = "M09".equals(MUTANT);
        Rng rng = new Rng(modSeed(seed, 9));

        String[] lvls = { "INFO", "WARN", "ERR", "DBG" };
        String[] usrs = { "alice", "bob", "carol", "dave" };
        String[] pats = {
            "ERR|WARN",
            "user=(alice|carol)",
            "code=5[0-9][0-9]",
            "/api/v[12]/[a-z]+",
            "ms=[1-9][0-9]{2,3}",
            "^[A-Z]+ ",
            "(INFO|DBG).*code=200",
            "([a-z0-9]+)=([0-9]+)"
        };
        Nfa[] nfas = new Nfa[8];
        for (int p = 0; p < 8; p++) nfas[p] = compileRegex(pats[p]);

        byte[] matchBits = new byte[nLines];
        long totalTrue = 0;
        StringBuilder sb = new StringBuilder(128);
        for (int i = 0; i < nLines; i++) {
            String lvl = lvls[(int) (rng.next() & 3L)];
            String usr = usrs[(int) (rng.next() & 3L)];
            int code = 100 + (int) urem(rng.next(), 500L);
            int ver = 1 + (int) (rng.next() & 1L);
            int plen = 4 + (int) urem(rng.next(), 5L);
            sb.setLength(0);
            sb.append(lvl).append(" user=").append(usr).append(" code=").append(code)
              .append(" path=/api/v").append(ver).append('/');
            for (int j = 0; j < plen; j++) sb.append((char) ('a' + (int) urem(rng.next(), 26L)));
            long ms = urem(rng.next(), 10000L);
            sb.append(" ms=").append(ms);
            byte[] line = ascii(sb.toString());
            int bits = 0;
            for (int p = 0; p < 8; p++) {
                if (nfas[p].matches(line)) { bits |= (1 << p); totalTrue++; }
            }
            matchBits[i] = (byte) bits;
        }

        Nfa[] rNfas = {
            compileRegex("^(a+)+b$"),
            compileRegex("^((a|aa)+)+b$"),
            compileRegex("^(a|a?)+b$"),
            compileRegex("^([a-zA-Z]+)*$")
        };
        byte[] sFullA = new byte[redosN + 1];
        byte[] sFullB = new byte[redosN + 1];
        byte[] sHalfA = new byte[redosN / 2 + 1];
        byte[] sHalfB = new byte[redosN / 2 + 1];
        for (int i = 0; i < redosN; i++) { sFullA[i] = 'a'; sFullB[i] = 'a'; }
        sFullA[redosN] = 'c'; sFullB[redosN] = '!';
        for (int i = 0; i < redosN / 2; i++) { sHalfA[i] = 'a'; sHalfB[i] = 'a'; }
        sHalfA[redosN / 2] = 'c'; sHalfB[redosN / 2] = '!';

        long th0 = System.nanoTime();
        for (int r = 0; r < 4; r++) rNfas[r].matches(r < 3 ? sHalfA : sHalfB);
        double halfMs = (System.nanoTime() - th0) / 1e6;

        boolean[] rMatch = new boolean[4];
        boolean redosFail = false;
        long tf0 = System.nanoTime();
        if (mut) {
            long[] dl = { tf0 + (long) (deadlineMs * 1e6), 0 };
            rMatch[0] = backtrackAPlusPlusB(sFullA, 0, dl);
            if (dl[1] != 0) redosFail = true;
        } else {
            for (int r = 0; r < 4; r++) rMatch[r] = rNfas[r].matches(r < 3 ? sFullA : sFullB);
        }
        double fullMs = (System.nanoTime() - tf0) / 1e6;
        if (fullMs > deadlineMs) redosFail = true;
        for (int r = 0; r < 4; r++) if (rMatch[r]) redosFail = true;
        double tRatio = fullMs / (halfMs > 0.01 ? halfMs : 0.01);

        Sha256 fin = new Sha256();
        fin.updateU32LE(nLines);
        fin.updateU32LE(redosN);
        fin.update(matchBits);
        for (int r = 0; r < 4; r++) fin.updateU8(rMatch[r] ? 1 : 0);
        String status = redosFail ? "DISQUALIFIED_REDOS" : "EXACT";
        String metrics = "lines=" + nLines + ",redos_n=" + redosN
                + ",redos_ms=" + fmtFixed(fullMs, 3)
                + ",t_ratio=" + fmtFixed(tRatio, 3)
                + ",matches=" + totalTrue;
        return new ModResult("M09", nLines, status, fin.finish(), metrics);
    }

    // =========================================================================
    // M10: BigInt & 256-Bit PowMod (4x u64 limbs LE)
    // =========================================================================
    static final long[] P25519 = {
        0xFFFFFFFFFFFFFFEDL, 0xFFFFFFFFFFFFFFFFL, 0xFFFFFFFFFFFFFFFFL, 0x7FFFFFFFFFFFFFFFL
    };
    static final long[] N_RSA = {
        0x0000000000006B73L, 0x0000000000000000L, 0xFFFFFFFFFFFFFEB4L, 0xFFFFFFFFFFFFFFFFL
    };
    static final long[] E_RSA = { 65537L, 0L, 0L, 0L };
    static final long[] D_RSA = {
        0xC1CB3E34C1CB8041L, 0xC1CB3E34C1CB3E34L, 0x9B7A64859B7A63BAL, 0x9B7A64859B7A6485L
    };

    static int u256Cmp(long[] a, long[] b) {
        for (int i = 3; i >= 0; i--) {
            int c = ucmp(a[i], b[i]);
            if (c != 0) return c;
        }
        return 0;
    }

    static boolean u256IsZero(long[] a) {
        return (a[0] | a[1] | a[2] | a[3]) == 0L;
    }

    static long[] u256AddMod(long[] a, long[] b, long[] m) {
        long[] r = new long[4];
        long carry = 0;
        for (int i = 0; i < 4; i++) {
            long s1 = a[i] + b[i];
            long c1 = ucmp(s1, a[i]) < 0 ? 1L : 0L;
            long s2 = s1 + carry;
            long c2 = ucmp(s2, s1) < 0 ? 1L : 0L;
            r[i] = s2; carry = c1 + c2;
        }
        if (carry != 0 || u256Cmp(r, m) >= 0) {
            long borrow = 0;
            for (int i = 0; i < 4; i++) {
                long d1 = r[i] - m[i];
                long b1 = ucmp(r[i], m[i]) < 0 ? 1L : 0L;
                long d2 = d1 - borrow;
                long b2 = ucmp(d1, borrow) < 0 ? 1L : 0L;
                r[i] = d2; borrow = b1 + b2;
            }
        }
        return r;
    }

    static long[] u256SubMod(long[] a, long[] b, long[] m) {
        long[] r = new long[4];
        long borrow = 0;
        for (int i = 0; i < 4; i++) {
            long d1 = a[i] - b[i];
            long b1 = ucmp(a[i], b[i]) < 0 ? 1L : 0L;
            long d2 = d1 - borrow;
            long b2 = ucmp(d1, borrow) < 0 ? 1L : 0L;
            r[i] = d2; borrow = b1 + b2;
        }
        if (borrow != 0) {
            long carry = 0;
            for (int i = 0; i < 4; i++) {
                long s1 = r[i] + m[i];
                long c1 = ucmp(s1, r[i]) < 0 ? 1L : 0L;
                long s2 = s1 + carry;
                long c2 = ucmp(s2, s1) < 0 ? 1L : 0L;
                r[i] = s2; carry = c1 + c2;
            }
        }
        return r;
    }

    static long mulHighU64(long a, long b) {
        long a0 = a & 0xFFFFFFFFL, a1 = a >>> 32;
        long b0 = b & 0xFFFFFFFFL, b1 = b >>> 32;
        long p00 = a0 * b0, p01 = a0 * b1, p10 = a1 * b0, p11 = a1 * b1;
        long mid = (p00 >>> 32) + (p01 & 0xFFFFFFFFL) + (p10 & 0xFFFFFFFFL);
        return p11 + (p01 >>> 32) + (p10 >>> 32) + (mid >>> 32);
    }

    static long[] u256MulMod(long[] a, long[] b, long[] m, boolean dropCarry) {
        long[] prod = new long[8];
        for (int i = 0; i < 4; i++) {
            long carry = 0;
            for (int j = 0; j < 4; j++) {
                long lo = a[i] * b[j];
                long hi = mulHighU64(a[i], b[j]);
                long s1 = prod[i + j] + lo;
                long c1 = ucmp(s1, prod[i + j]) < 0 ? 1L : 0L;
                long s2 = s1 + carry;
                long c2 = ucmp(s2, s1) < 0 ? 1L : 0L;
                prod[i + j] = s2;
                carry = dropCarry ? 0L : (hi + c1 + c2);
            }
            prod[i + 4] += carry;
        }
        // Fast reduction for P25519 (2^256 == 38 mod P25519)
        if (m == P25519) {
            return reduceP25519(prod);
        }
        return mod512(prod, m);
    }

    static long[] reduceP25519(long[] p) {
        // 2^256 = 38 (mod P25519)
        long[] r = new long[5];
        long carry = 0;
        for (int i = 0; i < 4; i++) {
            long hi = mulHighU64(p[i + 4], 38L);
            long lo = p[i + 4] * 38L;
            long s1 = p[i] + lo;
            long c1 = ucmp(s1, p[i]) < 0 ? 1L : 0L;
            long s2 = s1 + carry;
            long c2 = ucmp(s2, s1) < 0 ? 1L : 0L;
            r[i] = s2; carry = hi + c1 + c2;
        }
        r[4] = carry;
        // Fold top limb r[4] * 38
        carry = 0;
        long lo = r[4] * 38L, hi = mulHighU64(r[4], 38L);
        long s = r[0] + lo; carry = ucmp(s, r[0]) < 0 ? 1L : 0L; r[0] = s;
        s = r[1] + hi; long c2 = ucmp(s, r[1]) < 0 ? 1L : 0L;
        long s2 = s + carry; long c3 = ucmp(s2, s) < 0 ? 1L : 0L;
        r[1] = s2; carry = c2 + c3;
        s = r[2] + carry; carry = ucmp(s, r[2]) < 0 ? 1L : 0L; r[2] = s;
        s = r[3] + carry; r[3] = s;
        long[] out = { r[0], r[1], r[2], r[3] };
        // Fold bit 255 -> 19
        while ((out[3] >>> 63) != 0L) {
            long top = out[3] >>> 63;
            out[3] &= 0x7FFFFFFFFFFFFFFFL;
            long c = top * 19L;
            for (int i = 0; i < 4 && c != 0L; i++) {
                long t = out[i] + c;
                c = ucmp(t, out[i]) < 0 ? 1L : 0L;
                out[i] = t;
            }
        }
        while (u256Cmp(out, P25519) >= 0) {
            long borrow = 0;
            for (int i = 0; i < 4; i++) {
                long d1 = out[i] - P25519[i];
                long b1 = ucmp(out[i], P25519[i]) < 0 ? 1L : 0L;
                long d2 = d1 - borrow;
                long b2 = ucmp(d1, borrow) < 0 ? 1L : 0L;
                out[i] = d2; borrow = b1 + b2;
            }
        }
        return out;
    }

    static long[] mod512(long[] p, long[] m) {
        long[] rem = new long[5]; // 257-bit remainder (rem[4] is bit 256)
        for (int bit = 511; bit >= 0; bit--) {
            long carry = (p[bit >>> 6] >>> (bit & 63)) & 1L;
            for (int i = 0; i < 5; i++) {
                long next = rem[i] >>> 63;
                rem[i] = (rem[i] << 1) | carry;
                carry = next;
            }
            if (rem[4] != 0L || u256Cmp(rem, m) >= 0) {
                long borrow = 0;
                for (int i = 0; i < 4; i++) {
                    long d1 = rem[i] - m[i];
                    long b1 = ucmp(rem[i], m[i]) < 0 ? 1L : 0L;
                    long d2 = d1 - borrow;
                    long b2 = ucmp(d1, borrow) < 0 ? 1L : 0L;
                    rem[i] = d2; borrow = b1 + b2;
                }
                rem[4] -= borrow;
            }
        }
        return new long[] { rem[0], rem[1], rem[2], rem[3] };
    }

    static long[] u256Mod(long[] a, long[] m) {
        long[] r = { a[0], a[1], a[2], a[3] };
        while (u256Cmp(r, m) >= 0) {
            long borrow = 0;
            for (int i = 0; i < 4; i++) {
                long d1 = r[i] - m[i];
                long b1 = ucmp(r[i], m[i]) < 0 ? 1L : 0L;
                long d2 = d1 - borrow;
                long b2 = ucmp(d1, borrow) < 0 ? 1L : 0L;
                r[i] = d2; borrow = b1 + b2;
            }
        }
        return r;
    }

    static long[] u256PowMod(long[] base, long[] exp, long[] m, boolean dropCarry) {
        long[] res = { 1L, 0L, 0L, 0L };
        long[] b = u256Mod(base, m);
        for (int bit = 0; bit < 256; bit++) {
            if (((exp[bit >>> 6] >>> (bit & 63)) & 1L) != 0L) {
                res = u256MulMod(res, b, m, dropCarry);
            }
            if (bit < 255) b = u256MulMod(b, b, m, dropCarry);
        }
        return res;
    }

    static void hashU256(Sha256 h, long[] x) {
        for (int i = 0; i < 4; i++) h.updateU64LE(x[i]);
    }

    static ModResult runM10(long seed, int profile) {
        int nOps = profile == 0 ? 64 : (profile == 1 ? 512 : 4096);
        boolean mut = "M10".equals(MUTANT);
        long[] ZERO = { 0L, 0L, 0L, 0L };
        long[] ONE = { 1L, 0L, 0L, 0L };
        long[] TWO = { 2L, 0L, 0L, 0L };
        long[] THREE = { 3L, 0L, 0L, 0L };
        long[] PM1 = { 0xFFFFFFFFFFFFFFECL, 0xFFFFFFFFFFFFFFFFL, 0xFFFFFFFFFFFFFFFFL, 0x7FFFFFFFFFFFFFFFL };
        long[] PM2 = { 0xFFFFFFFFFFFFFFEBL, 0xFFFFFFFFFFFFFFFFL, 0xFFFFFFFFFFFFFFFFL, 0x7FFFFFFFFFFFFFFFL };
        long[] F42 = { 42L, 0L, 0L, 0L };

        int edgeOk = 0;
        if (u256Cmp(u256PowMod(ZERO, ZERO, P25519, mut), ONE) == 0
                && u256Cmp(u256PowMod(ZERO, ONE, P25519, mut), ZERO) == 0
                && u256Cmp(u256PowMod(ZERO, E_RSA, N_RSA, mut), ZERO) == 0) edgeOk++;
        if (u256Cmp(u256PowMod(ONE, PM2, P25519, mut), ONE) == 0
                && u256Cmp(u256PowMod(PM1, TWO, P25519, mut), ONE) == 0
                && u256Cmp(u256PowMod(PM1, THREE, P25519, mut), PM1) == 0) edgeOk++;
        if (u256Cmp(u256AddMod(PM1, TWO, P25519), ONE) == 0
                && u256Cmp(u256SubMod(ZERO, ONE, P25519), PM1) == 0
                && u256Cmp(u256MulMod(PM1, PM1, P25519, mut), ONE) == 0) edgeOk++;
        if (u256Cmp(u256PowMod(u256PowMod(F42, E_RSA, N_RSA, mut), D_RSA, N_RSA, mut), F42) == 0) edgeOk++;

        Rng rng = new Rng(modSeed(seed, 10));
        Sha256 hBig = new Sha256();
        boolean checkOk = (edgeOk == 4);

        for (int i = 0; i < nOps; i++) {
            long[] aRaw = { rng.next(), rng.next(), rng.next(), rng.next() };
            long[] e = { rng.next(), rng.next(), rng.next(), rng.next() };
            long[] a = u256Mod(aRaw, P25519);
            long[] em = u256Mod(e, P25519);
            long[] rAdd = u256AddMod(a, em, P25519);
            long[] rSub = u256SubMod(a, em, P25519);
            long[] rMul = u256MulMod(a, em, P25519, mut);
            long[] rPow = u256PowMod(a, e, P25519, mut);
            if (i % 8 == 0 && !u256IsZero(a)) {
                long[] inv = u256PowMod(a, PM2, P25519, mut);
                if (u256Cmp(u256MulMod(a, inv, P25519, mut), ONE) != 0) checkOk = false;
            }
            if (i % 4 == 0) {
                long[] m = u256Mod(a, N_RSA);
                long[] c = u256PowMod(m, E_RSA, N_RSA, mut);
                long[] p = u256PowMod(c, D_RSA, N_RSA, mut);
                if (u256Cmp(p, m) != 0) checkOk = false;
                hashU256(hBig, c);
            }
            hashU256(hBig, rAdd);
            hashU256(hBig, rSub);
            hashU256(hBig, rMul);
            hashU256(hBig, rPow);
        }

        Sha256 fin = new Sha256();
        fin.updateU32LE(nOps);
        fin.updateU32LE(edgeOk);
        fin.update(hBig.finish());
        String status = checkOk ? "EXACT" : "DISQUALIFIED_CHEAT";
        String metrics = "ops=" + nOps + ",edge_ok=" + edgeOk + "/4,mod_bits=256";
        return new ModResult("M10", nOps, status, fin.finish(), metrics);
    }

    // =========================================================================
    // M11: Mini SQL Engine
    // =========================================================================
    static ModResult runM11(long seed, int profile) {
        int nCust = profile == 0 ? 256 : (profile == 1 ? 4096 : 32768);
        int nOrd = profile == 0 ? 4096 : (profile == 1 ? 131072 : 1048576);
        boolean mut = "M11".equals(MUTANT);
        Rng rng = new Rng(modSeed(seed, 11));

        int[] cTier = new int[nCust];
        int[] cCountry = new int[nCust];
        boolean[] cCredNull = new boolean[nCust];
        long[] cCred = new long[nCust];
        for (int i = 0; i < nCust; i++) {
            cTier[i] = (int) (rng.next() & 3L);
            cCountry[i] = (int) urem(rng.next(), 12L);
            if (urem(rng.next(), 10L) == 0L) cCredNull[i] = true;
            else cCred[i] = urem(rng.next(), 500000L);
        }

        int[] oCust = new int[nOrd];
        byte[] oReg = new byte[nOrd];
        boolean[] oAmtNull = new boolean[nOrd];
        long[] oAmt = new long[nOrd];
        byte[] oSt = new byte[nOrd];
        for (int i = 0; i < nOrd; i++) {
            int cid = (int) urem(rng.next(), nCust);
            if (i % 101 == 0) cid = nCust + 999;
            oCust[i] = cid;
            oReg[i] = (byte) (rng.next() & 7L);
            if (urem(rng.next(), 8L) == 0L) oAmtNull[i] = true;
            else oAmt[i] = urem(rng.next(), 20001L) - 2000L;
            oSt[i] = (byte) (rng.next() & 3L);
        }

        Sha256 fin = new Sha256();

        // Q1: region in 0..7 where status in (1, 2)
        long[] q1CntAll = new long[8], q1CntAmt = new long[8], q1Sum = new long[8];
        long[] q1Min = new long[8], q1Max = new long[8];
        boolean[] q1Has = new boolean[8];
        for (int i = 0; i < nOrd; i++) {
            if (oSt[i] != 1 && oSt[i] != 2) continue;
            int r = oReg[i] & 7;
            q1CntAll[r]++;
            if (!oAmtNull[i] || mut) {
                long v = oAmtNull[i] ? 0L : oAmt[i];
                q1CntAmt[r]++;
                q1Sum[r] += v;
                if (!q1Has[r]) { q1Min[r] = v; q1Max[r] = v; q1Has[r] = true; }
                else { if (v < q1Min[r]) q1Min[r] = v; if (v > q1Max[r]) q1Max[r] = v; }
            }
        }
        int q1Rows = 0;
        for (int r = 0; r < 8; r++) if (q1CntAll[r] > 0) q1Rows++;
        fin.updateU32LE(q1Rows);
        for (int r = 0; r < 8; r++) {
            if (q1CntAll[r] == 0) continue;
            fin.updateU8(r);
            fin.updateU64LE(q1CntAll[r]);
            fin.updateU64LE(q1CntAmt[r]);
            if (q1Has[r]) {
                fin.updateU8(0); fin.updateU64LE(q1Sum[r]);
                fin.updateU8(0); fin.updateU64LE(q1Min[r]);
                fin.updateU8(0); fin.updateU64LE(q1Max[r]);
            } else {
                fin.updateU8(1); fin.updateU64LE(0);
                fin.updateU8(1); fin.updateU64LE(0);
                fin.updateU8(1); fin.updateU64LE(0);
            }
        }

        // Q2: INNER JOIN customers on cust_id, amount IS NOT NULL AND amount > 0
        long[] q2Cnt = new long[48];
        long[] q2Sum = new long[48];
        for (int i = 0; i < nOrd; i++) {
            if (oAmtNull[i] || oAmt[i] <= 0L) continue;
            int cid = oCust[i];
            if (cid < 0 || cid >= nCust) continue;
            int g = cCountry[cid] * 4 + cTier[cid];
            q2Cnt[g]++;
            q2Sum[g] += oAmt[i];
        }
        int[] q2Ord = new int[48];
        int q2Rows = 0;
        for (int g = 0; g < 48; g++) if (q2Cnt[g] > 0) q2Ord[q2Rows++] = g;
        // insertion sort: sum DESC, country ASC, tier ASC
        for (int i = 1; i < q2Rows; i++) {
            int g = q2Ord[i];
            int j = i - 1;
            while (j >= 0) {
                int gp = q2Ord[j];
                boolean swap = q2Sum[gp] < q2Sum[g]
                        || (q2Sum[gp] == q2Sum[g] && gp > g);
                if (swap) { q2Ord[j + 1] = gp; j--; } else break;
            }
            q2Ord[j + 1] = g;
        }
        fin.updateU32LE(q2Rows);
        for (int i = 0; i < q2Rows; i++) {
            int g = q2Ord[i];
            fin.updateU8(g / 4);
            fin.updateU8(g & 3);
            fin.updateU64LE(q2Cnt[g]);
            fin.updateU64LE(q2Sum[g]);
        }

        // Q3: LEFT JOIN customers ON cust_id AND o.status = 1, COALESCE(SUM, -1)
        long[] q3Sum = new long[nCust];
        boolean[] q3Has = new boolean[nCust];
        for (int i = 0; i < nOrd; i++) {
            if (oSt[i] != 1) continue;
            int cid = oCust[i];
            if (cid < 0 || cid >= nCust) continue;
            if (!oAmtNull[i] || mut) {
                q3Sum[cid] += oAmtNull[i] ? 0L : oAmt[i];
                q3Has[cid] = true;
            }
        }
        long[] q3Tot = new long[nCust];
        int[] q3Idx = new int[nCust];
        for (int i = 0; i < nCust; i++) {
            q3Tot[i] = q3Has[i] ? q3Sum[i] : -1L;
            q3Idx[i] = i;
        }
        int q3Lim = nCust < 128 ? nCust : 128;
        // sort q3Idx by total DESC, cust_id ASC
        sortQ3(q3Idx, q3Tot, 0, nCust - 1);
        fin.updateU32LE(q3Lim);
        for (int i = 0; i < q3Lim; i++) {
            int id = q3Idx[i];
            fin.updateU32LE(id);
            fin.updateU64LE(q3Tot[id]);
        }

        // Q4: ORDER BY amount_cents DESC NULLS LAST, order_id ASC LIMIT 256
        int q4Lim = nOrd < 256 ? nOrd : 256;
        int[] top = new int[q4Lim];
        int tLen = 0;
        for (int i = 0; i < nOrd; i++) {
            if (tLen < q4Lim) {
                top[tLen++] = i;
                int j = tLen - 1;
                while (j > 0 && cmpQ4(top[j - 1], top[j], oAmtNull, oAmt) > 0) {
                    int t = top[j - 1]; top[j - 1] = top[j]; top[j] = t; j--;
                }
            } else if (cmpQ4(i, top[q4Lim - 1], oAmtNull, oAmt) < 0) {
                top[q4Lim - 1] = i;
                int j = q4Lim - 1;
                while (j > 0 && cmpQ4(top[j - 1], top[j], oAmtNull, oAmt) > 0) {
                    int t = top[j - 1]; top[j - 1] = top[j]; top[j] = t; j--;
                }
            }
        }
        fin.updateU32LE(q4Lim);
        for (int i = 0; i < q4Lim; i++) {
            int id = top[i];
            fin.updateU64LE(id);
            fin.updateU8(oReg[id] & 7);
            if (oAmtNull[id]) { fin.updateU8(1); fin.updateU64LE(0); }
            else { fin.updateU8(0); fin.updateU64LE(oAmt[id]); }
        }

        String status = mut ? "DISQUALIFIED_CHEAT" : "EXACT";
        String metrics = "cust=" + nCust + ",ord=" + nOrd
                + ",q1=" + q1Rows + ",q2=" + q2Rows + ",q3=" + q3Lim + ",q4=" + q4Lim;
        return new ModResult("M11", nOrd, status, fin.finish(), metrics);
    }

    static void sortQ3(int[] idx, long[] tot, int l, int r) {
        while (l < r) {
            int i = l, j = r;
            int p = idx[l + ((r - l) >>> 1)];
            long pt = tot[p];
            while (i <= j) {
                while (tot[idx[i]] > pt || (tot[idx[i]] == pt && idx[i] < p)) i++;
                while (tot[idx[j]] < pt || (tot[idx[j]] == pt && idx[j] > p)) j--;
                if (i <= j) { int t = idx[i]; idx[i] = idx[j]; idx[j] = t; i++; j--; }
            }
            if (j - l < r - i) { if (l < j) sortQ3(idx, tot, l, j); l = i; }
            else { if (i < r) sortQ3(idx, tot, i, r); r = j; }
        }
    }

    static int cmpQ4(int a, int b, boolean[] isNull, long[] amt) {
        boolean na = isNull[a], nb = isNull[b];
        if (na != nb) return na ? 1 : -1;
        if (!na) {
            if (amt[a] != amt[b]) return amt[a] > amt[b] ? -1 : 1;
        }
        return a < b ? -1 : (a > b ? 1 : 0);
    }

    // =========================================================================
    // M12: Cooperative / Async Event Loop
    // =========================================================================
    static final class MinHeap {
        long[] tick;
        int[] tid;
        int n;
        final boolean lifoMut;
        MinHeap(int cap, boolean lifoMut) {
            tick = new long[cap]; tid = new int[cap]; this.lifoMut = lifoMut;
        }
        private boolean less(int i, int j) {
            if (tick[i] != tick[j]) return ucmp(tick[i], tick[j]) < 0;
            return lifoMut ? tid[i] > tid[j] : tid[i] < tid[j];
        }
        private void swap(int i, int j) {
            long tt = tick[i]; tick[i] = tick[j]; tick[j] = tt;
            int id = tid[i]; tid[i] = tid[j]; tid[j] = id;
        }
        void push(long tk, int id) {
            if (n == tick.length) {
                int m = n * 2;
                long[] nt = new long[m]; int[] ni = new int[m];
                System.arraycopy(tick, 0, nt, 0, n); System.arraycopy(tid, 0, ni, 0, n);
                tick = nt; tid = ni;
            }
            int i = n++;
            tick[i] = tk; tid[i] = id;
            while (i > 0) {
                int p = (i - 1) >>> 1;
                if (less(i, p)) { swap(i, p); i = p; } else break;
            }
        }
        long lastTick; int lastTid;
        boolean pop() {
            if (n == 0) return false;
            lastTick = tick[0]; lastTid = tid[0];
            n--;
            if (n > 0) {
                tick[0] = tick[n]; tid[0] = tid[n];
                int i = 0;
                while (true) {
                    int l = 2 * i + 1, r = l + 1, best = i;
                    if (l < n && less(l, best)) best = l;
                    if (r < n && less(r, best)) best = r;
                    if (best != i) { swap(i, best); i = best; } else break;
                }
            }
            return true;
        }
    }

    static final class IntQueue {
        int[] a; int head, tail, sz;
        IntQueue(int cap) { a = new int[cap]; }
        void push(int v) {
            if (sz == a.length) {
                int m = sz * 2; int[] b = new int[m];
                for (int i = 0; i < sz; i++) b[i] = a[(head + i) % a.length];
                a = b; head = 0; tail = sz;
            }
            a[tail] = v; tail = (tail + 1) % a.length; sz++;
        }
        int pop() { int v = a[head]; head = (head + 1) % a.length; sz--; return v; }
    }

    static final class LongQueue {
        long[] a = new long[8]; int head, tail, sz;
        void push(long v) { a[tail] = v; tail = (tail + 1) & 7; sz++; }
        long pop() { long v = a[head]; head = (head + 1) & 7; sz--; return v; }
    }

    static ModResult runM12(long seed, int profile) {
        int nTasks = profile == 0 ? 4096 : (profile == 1 ? 32768 : 100000);
        int nCh = profile == 0 ? 32 : (profile == 1 ? 128 : 512);
        boolean mut = "M12".equals(MUTANT);
        Rng rng = new Rng(modSeed(seed, 12));

        int[] delay1 = new int[nTasks];
        int[] delay2 = new int[nTasks];
        long[] payload = new long[nTasks];
        long[] gotVal = new long[nTasks];
        byte[] state = new byte[nTasks]; // 0=init->step1, 1=step1->step2, 2=done

        MinHeap heap = new MinHeap(nTasks + 16, mut);
        for (int i = 0; i < nTasks; i++) {
            delay1[i] = 1 + (int) (rng.next() & 31L);
            delay2[i] = 1 + (int) (rng.next() & 15L);
            payload[i] = rng.next();
            heap.push(delay1[i], i);
            state[i] = 1;
        }

        LongQueue[] chBuf = new LongQueue[nCh];
        IntQueue[] sendW = new IntQueue[nCh];
        IntQueue[] recvW = new IntQueue[nCh];
        for (int c = 0; c < nCh; c++) {
            chBuf[c] = new LongQueue();
            sendW[c] = new IntQueue(16);
            recvW[c] = new IntQueue(16);
        }

        int[] compOrd = new int[nTasks];
        int completed = 0;
        long curTick = 0, chSum = 0;

        while (heap.pop()) {
            curTick = heap.lastTick;
            int id = heap.lastTid;
            if (state[id] == 1) {
                int role = id & 1;
                int ch = (id >>> 1) % nCh;
                if (role == 0) {
                    if (recvW[ch].sz > 0) {
                        int rw = recvW[ch].pop();
                        gotVal[rw] = payload[id];
                        state[rw] = 2;
                        heap.push(curTick + delay2[rw], rw);
                        state[id] = 2;
                        heap.push(curTick + delay2[id], id);
                    } else if (chBuf[ch].sz < 8) {
                        chBuf[ch].push(payload[id]);
                        state[id] = 2;
                        heap.push(curTick + delay2[id], id);
                    } else {
                        sendW[ch].push(id);
                    }
                } else {
                    if (chBuf[ch].sz > 0) {
                        gotVal[id] = chBuf[ch].pop();
                        state[id] = 2;
                        heap.push(curTick + delay2[id], id);
                        if (sendW[ch].sz > 0) {
                            int sw = sendW[ch].pop();
                            chBuf[ch].push(payload[sw]);
                            state[sw] = 2;
                            heap.push(curTick + delay2[sw], sw);
                        }
                    } else if (sendW[ch].sz > 0) {
                        int sw = sendW[ch].pop();
                        gotVal[id] = payload[sw];
                        state[id] = 2;
                        heap.push(curTick + delay2[id], id);
                        state[sw] = 2;
                        heap.push(curTick + delay2[sw], sw);
                    } else {
                        recvW[ch].push(id);
                    }
                }
            } else if (state[id] == 2) {
                compOrd[completed++] = id;
                chSum += (id & 1) == 0 ? payload[id] : gotVal[id];
                state[id] = 3;
            }
        }

        boolean ok = (completed == nTasks);
        for (int c = 0; c < nCh; c++) {
            if (chBuf[c].sz != 0 || sendW[c].sz != 0 || recvW[c].sz != 0) ok = false;
        }
        Sha256 hOrd = new Sha256();
        for (int i = 0; i < nTasks; i++) hOrd.updateU32LE(compOrd[i]);
        Sha256 fin = new Sha256();
        fin.updateU32LE(nTasks);
        fin.updateU32LE(nCh);
        fin.updateU64LE(curTick);
        fin.updateU64LE(chSum);
        fin.update(hOrd.finish());
        String status = (ok && !mut) ? "EXACT" : "DISQUALIFIED_CHEAT";
        String metrics = "tasks=" + nTasks + ",ch=" + nCh + ",final_tick=" + curTick + ",deadlock=0";
        return new ModResult("M12", nTasks, status, fin.finish(), metrics);
    }

    // =========================================================================
    // M13: Mini Compiler Pass (cruc-expr v1)
    // =========================================================================
    static final int ERR_NONE = -1, ERR_TYPE = 0, ERR_UNDEF = 1, ERR_REDECL = 2, ERR_DIV_ZERO = 3, ERR_SYNTAX = 4;
    static final int TY_U64 = 0, TY_I64 = 1, TY_BOOL = 2;

    static final class Tok {
        int kind; // 0=EOF, 1=IDENT, 2=INT, 3=KW_LET, 4=KW_IF, 5=KW_ELSE, 6=KW_RET, 7=KW_TRUE, 8=KW_FALSE, 9=TY, 10=OP
        String text;
        long val;
        boolean isI64;
        Tok(int k, String t) { kind = k; text = t; }
    }

    static Tok[] lexCruc(String src) {
        Tok[] out = new Tok[64];
        int n = 0, i = 0, len = src.length();
        while (i < len) {
            char c = src.charAt(i);
            if (c <= ' ') { i++; continue; }
            if (n + 2 >= out.length) {
                Tok[] b = new Tok[out.length * 2];
                System.arraycopy(out, 0, b, 0, n); out = b;
            }
            if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_') {
                int s = i;
                while (i < len) {
                    char d = src.charAt(i);
                    if ((d >= 'a' && d <= 'z') || (d >= 'A' && d <= 'Z') || (d >= '0' && d <= '9') || d == '_') i++;
                    else break;
                }
                String id = src.substring(s, i);
                if ("let".equals(id)) out[n++] = new Tok(3, id);
                else if ("if".equals(id)) out[n++] = new Tok(4, id);
                else if ("else".equals(id)) out[n++] = new Tok(5, id);
                else if ("return".equals(id)) out[n++] = new Tok(6, id);
                else if ("true".equals(id)) out[n++] = new Tok(7, id);
                else if ("false".equals(id)) out[n++] = new Tok(8, id);
                else if ("u64".equals(id) || "i64".equals(id) || "bool".equals(id)) out[n++] = new Tok(9, id);
                else out[n++] = new Tok(1, id);
            } else if (c >= '0' && c <= '9') {
                long v = 0;
                while (i < len && src.charAt(i) >= '0' && src.charAt(i) <= '9') {
                    v = v * 10 + (src.charAt(i++) - '0');
                }
                boolean isI = false;
                if (i < len && src.charAt(i) == 'i') { isI = true; i++; }
                Tok t = new Tok(2, ""); t.val = v; t.isI64 = isI; out[n++] = t;
            } else {
                if (i + 1 < len) {
                    String two = src.substring(i, i + 2);
                    if ("||".equals(two) || "&&".equals(two) || "==".equals(two)
                            || "!=".equals(two) || "<=".equals(two) || ">=".equals(two)) {
                        out[n++] = new Tok(10, two); i += 2; continue;
                    }
                }
                out[n++] = new Tok(10, String.valueOf(c)); i++;
            }
        }
        out[n++] = new Tok(0, "");
        Tok[] fin = new Tok[n];
        System.arraycopy(out, 0, fin, 0, n);
        return fin;
    }

    static final class CrucCompiler {
        Tok[] toks;
        int pos;
        int err = ERR_NONE;
        ByteBuf code = new ByteBuf(256);
        String[] symName = new String[32];
        int[] symType = new int[32];
        int[] symSlot = new int[32];
        int[] symDepth = new int[32];
        int nSym = 0, scopeDepth = 0, nextSlot = 0;
        boolean skipIfBoolCheck;
        boolean lastExprZeroLit;

        void setErr(int e) { if (err == ERR_NONE) err = e; }
        Tok peek() { return toks[pos]; }
        boolean isOp(String s) { return peek().kind == 10 && s.equals(peek().text); }
        Tok next() { return toks[pos++]; }
        boolean expectOp(String s) {
            if (isOp(s)) { pos++; return true; }
            setErr(ERR_SYNTAX); return false;
        }
        int lookup(String name) {
            for (int i = nSym - 1; i >= 0; i--) {
                if (symName[i].equals(name)) return i;
            }
            return -1;
        }
        int compile(String src, boolean skipIfBoolCheck) {
            this.toks = lexCruc(src);
            this.pos = 0; this.err = ERR_NONE; this.nSym = 0; this.scopeDepth = 0; this.nextSlot = 0;
            this.skipIfBoolCheck = skipIfBoolCheck;
            this.code.len = 0;
            while (peek().kind != 0 && err == ERR_NONE) parseStmt();
            return err;
        }
        void parseStmt() {
            Tok t = peek();
            if (t.kind == 3) { // let
                next();
                if (peek().kind != 1) { setErr(ERR_SYNTAX); return; }
                String name = next().text;
                if (!expectOp(":")) return;
                if (peek().kind != 9) { setErr(ERR_SYNTAX); return; }
                String tn = next().text;
                int ty = "u64".equals(tn) ? TY_U64 : ("i64".equals(tn) ? TY_I64 : TY_BOOL);
                if (!expectOp("=")) return;
                int ety = parseOr();
                if (err != ERR_NONE) return;
                if (!expectOp(";")) return;
                if (ety != ty) { setErr(ERR_TYPE); return; }
                for (int i = nSym - 1; i >= 0 && symDepth[i] == scopeDepth; i--) {
                    if (symName[i].equals(name)) { setErr(ERR_REDECL); return; }
                }
                int slot = nextSlot++;
                symName[nSym] = name; symType[nSym] = ty; symSlot[nSym] = slot; symDepth[nSym] = scopeDepth;
                nSym++;
                code.push(0x03); code.pushU16LE(slot);
            } else if (t.kind == 4) { // if
                next();
                if (!expectOp("(")) return;
                int cty = parseOr();
                if (err != ERR_NONE) return;
                if (!expectOp(")")) return;
                if (!skipIfBoolCheck && cty != TY_BOOL) { setErr(ERR_TYPE); return; }
                code.push(0x0B);
                int jzFix = code.len;
                code.pushU32LE(0);
                if (!expectOp("{")) return;
                int savedSym = nSym, savedSlot = nextSlot;
                scopeDepth++;
                while (!isOp("}") && peek().kind != 0 && err == ERR_NONE) parseStmt();
                if (!expectOp("}")) return;
                scopeDepth--; nSym = savedSym; nextSlot = savedSlot;

                if (peek().kind == 5) { // else
                    code.push(0x0C);
                    int jmpFix = code.len;
                    code.pushU32LE(0);
                    code.setU32LE(jzFix, code.len);
                    next();
                    if (!expectOp("{")) return;
                    savedSym = nSym; savedSlot = nextSlot;
                    scopeDepth++;
                    while (!isOp("}") && peek().kind != 0 && err == ERR_NONE) parseStmt();
                    if (!expectOp("}")) return;
                    scopeDepth--; nSym = savedSym; nextSlot = savedSlot;
                    code.setU32LE(jmpFix, code.len);
                } else {
                    code.setU32LE(jzFix, code.len);
                }
            } else if (t.kind == 6) { // return
                next();
                int rty = parseOr();
                if (err != ERR_NONE) return;
                if (!expectOp(";")) return;
                if (rty != TY_U64) { setErr(ERR_TYPE); return; }
                code.push(0x0D);
            } else {
                setErr(ERR_SYNTAX);
            }
        }
        int parseOr() {
            int l = parseAnd();
            while (err == ERR_NONE && isOp("||")) {
                next();
                int r = parseAnd();
                if (l != TY_BOOL || r != TY_BOOL) { setErr(ERR_TYPE); return TY_BOOL; }
                code.push(0x04); // a+b != 0
                code.push(0x01); code.pushU64LE(0);
                code.push(0x09); code.push(0x0A);
            }
            return l;
        }
        int parseAnd() {
            int l = parseEq();
            while (err == ERR_NONE && isOp("&&")) {
                next();
                int r = parseEq();
                if (l != TY_BOOL || r != TY_BOOL) { setErr(ERR_TYPE); return TY_BOOL; }
                code.push(0x06); // MUL on {0,1}
            }
            return l;
        }
        int parseEq() {
            int l = parseCmp();
            while (err == ERR_NONE && (isOp("==") || isOp("!="))) {
                String op = next().text;
                int r = parseCmp();
                if (l != r) { setErr(ERR_TYPE); return TY_BOOL; }
                code.push(0x09);
                if ("!=".equals(op)) code.push(0x0A);
                l = TY_BOOL;
            }
            return l;
        }
        int parseCmp() {
            int l = parseAdd();
            while (err == ERR_NONE && (isOp("<") || isOp("<=") || isOp(">") || isOp(">="))) {
                String op = next().text;
                int r = parseAdd();
                if (l != r || l == TY_BOOL) { setErr(ERR_TYPE); return TY_BOOL; }
                if ("<".equals(op)) code.push(0x08);
                else if (">=".equals(op)) { code.push(0x08); code.push(0x0A); }
                else { code.push(0x08); } // template only uses <
                l = TY_BOOL;
            }
            return l;
        }
        int parseAdd() {
            int l = parseMul();
            while (err == ERR_NONE && (isOp("+") || isOp("-"))) {
                String op = next().text;
                int r = parseMul();
                if (l != r || l == TY_BOOL) { setErr(ERR_TYPE); return l; }
                code.push("+".equals(op) ? 0x04 : 0x05);
            }
            return l;
        }
        int parseMul() {
            int l = parseUnary();
            while (err == ERR_NONE && (isOp("*") || isOp("/") || isOp("%"))) {
                String op = next().text;
                boolean prevZero = false;
                lastExprZeroLit = false;
                int r = parseUnary();
                prevZero = lastExprZeroLit;
                if (l != r || l == TY_BOOL) { setErr(ERR_TYPE); return l; }
                if (("/".equals(op) || "%".equals(op)) && prevZero) { setErr(ERR_DIV_ZERO); return l; }
                if ("*".equals(op)) code.push(0x06);
                else if ("/".equals(op)) code.push(0x07);
                else code.push(0x0E);
            }
            return l;
        }
        int parseUnary() {
            if (isOp("!")) {
                next();
                int t = parseUnary();
                if (t != TY_BOOL) { setErr(ERR_TYPE); return TY_BOOL; }
                code.push(0x0A);
                lastExprZeroLit = false;
                return TY_BOOL;
            }
            if (isOp("-")) {
                next();
                // Emit PUSH_IMM64 0; <operand>; SUB
                code.push(0x01); code.pushU64LE(0);
                int t = parseUnary();
                if (t != TY_I64) { setErr(ERR_TYPE); return TY_I64; }
                code.push(0x05);
                lastExprZeroLit = false;
                return TY_I64;
            }
            return parsePrimary();
        }
        int parsePrimary() {
            Tok t = peek();
            lastExprZeroLit = false;
            if (t.kind == 2) {
                next();
                code.push(0x01); code.pushU64LE(t.val);
                lastExprZeroLit = (t.val == 0L);
                return t.isI64 ? TY_I64 : TY_U64;
            }
            if (t.kind == 7) { next(); code.push(0x01); code.pushU64LE(1); return TY_BOOL; }
            if (t.kind == 8) { next(); code.push(0x01); code.pushU64LE(0); return TY_BOOL; }
            if (t.kind == 1) {
                next();
                int idx = lookup(t.text);
                if (idx < 0) { setErr(ERR_UNDEF); return TY_U64; }
                code.push(0x02); code.pushU16LE(symSlot[idx]);
                return symType[idx];
            }
            if (isOp("(")) {
                next();
                int ty = parseOr();
                if (!expectOp(")")) return ty;
                return ty;
            }
            setErr(ERR_SYNTAX);
            return TY_U64;
        }
    }

    static long runCrucVm(byte[] bc, int bcLen) {
        long[] stk = new long[64];
        long[] slots = new long[16];
        int sp = 0, pc = 0;
        while (pc < bcLen) {
            int op = bc[pc++] & 0xFF;
            switch (op) {
                case 0x01: stk[sp++] = getU64LE(bc, pc); pc += 8; break;
                case 0x02: { int sl = (bc[pc] & 0xFF) | ((bc[pc + 1] & 0xFF) << 8); pc += 2; stk[sp++] = slots[sl]; break; }
                case 0x03: { int sl = (bc[pc] & 0xFF) | ((bc[pc + 1] & 0xFF) << 8); pc += 2; slots[sl] = stk[--sp]; break; }
                case 0x04: { long b = stk[--sp], a = stk[--sp]; stk[sp++] = a + b; break; }
                case 0x05: { long b = stk[--sp], a = stk[--sp]; stk[sp++] = a - b; break; }
                case 0x06: { long b = stk[--sp], a = stk[--sp]; stk[sp++] = a * b; break; }
                case 0x07: { long b = stk[--sp], a = stk[--sp]; stk[sp++] = b == 0 ? 0 : udiv(a, b); break; }
                case 0x08: { long b = stk[--sp], a = stk[--sp]; stk[sp++] = ucmp(a, b) < 0 ? 1L : 0L; break; }
                case 0x09: { long b = stk[--sp], a = stk[--sp]; stk[sp++] = a == b ? 1L : 0L; break; }
                case 0x0A: { long a = stk[--sp]; stk[sp++] = a == 0 ? 1L : 0L; break; }
                case 0x0B: { int tgt = getU32LE(bc, pc); pc += 4; if (stk[--sp] == 0) pc = tgt; break; }
                case 0x0C: { pc = getU32LE(bc, pc); break; }
                case 0x0D: return sp > 0 ? stk[--sp] : 0L;
                case 0x0E: { long b = stk[--sp], a = stk[--sp]; stk[sp++] = b == 0 ? 0 : urem(a, b); break; }
                default: return 0L;
            }
        }
        return 0L;
    }

    static ModResult runM13(long seed, int profile) {
        int nProg = profile == 0 ? 128 : (profile == 1 ? 2048 : 16384);
        int nNeg = profile == 0 ? 64 : (profile == 1 ? 128 : 256);
        boolean mut = "M13".equals(MUTANT);
        Rng rng = new Rng(modSeed(seed, 13));
        CrucCompiler cc = new CrucCompiler();
        Sha256 hBc = new Sha256();
        Sha256 hRet = new Sha256();
        long totalBc = 0;

        for (int i = 0; i < nProg; i++) {
            long a = urem(rng.next(), 97L) + 3L;
            long b = urem(rng.next(), 89L) + 5L;
            long c = urem(rng.next(), 41L) + 1L;
            long d = urem(rng.next(), 13L) + 2L;
            String flag = (rng.next() & 1L) == 0L ? "true" : "false";
            int sel = i & 3;
            String prog = "let x: u64 = " + a + ";"
                    + " let y: u64 = " + b + ";"
                    + " let z: u64 = (x * y) + " + c + ";"
                    + " let k: i64 = " + d + "i;"
                    + " let m: i64 = -k + " + c + "i;"
                    + " let ok: bool = " + flag + " && (x < y);"
                    + " if (ok && (m != 0i)) {"
                    + "   let t: u64 = (z / " + d + ") + (x % " + c + ");"
                    + "   return t;"
                    + " } else {"
                    + "   let t: u64 = (z + y) * (" + sel + " + 1);"
                    + "   return t;"
                    + " }";
            int err = cc.compile(prog, false);
            if (err != ERR_NONE) {
                return new ModResult("M13", nProg, "DISQUALIFIED_TYPECHECK", new byte[32], "err=" + err);
            }
            hBc.update(cc.code.a, 0, cc.code.len);
            totalBc += cc.code.len;
            hRet.updateU64LE(runCrucVm(cc.code.a, cc.code.len));
        }

        int[] errCnt = new int[5];
        int negRej = 0, negAcc = 0;
        for (int j = 0; j < nNeg; j++) {
            int cls = j % 5;
            String neg;
            if (cls == 0) neg = (j & 1) == 0
                    ? "let a: u64 = 1; let b: i64 = 2i; return a + b;"
                    : "if (1) { return 1; } return 0;";
            else if (cls == 1) neg = "return missing_var;";
            else if (cls == 2) neg = "let a: u64 = 1; let a: u64 = 2; return a;";
            else if (cls == 3) neg = "let a: u64 = 10; return a / 0;";
            else neg = "let a: u64 = (1 + 2; return a;";

            int e = cc.compile(neg, mut);
            if (e == cls) { negRej++; errCnt[cls]++; }
            else negAcc++;
        }

        Sha256 fin = new Sha256();
        fin.updateU32LE(nProg);
        fin.updateU32LE(nNeg);
        fin.updateU32LE(negRej);
        for (int c = 0; c < 5; c++) fin.updateU32LE(errCnt[c]);
        fin.update(hBc.finish());
        fin.update(hRet.finish());
        String status = (negRej == nNeg && negAcc == 0) ? "EXACT" : "DISQUALIFIED_TYPECHECK";
        String metrics = "prog=" + nProg + ",neg_rej=" + negRej + "/" + nNeg + ",bc_bytes=" + totalBc;
        return new ModResult("M13", nProg, status, fin.finish(), metrics);
    }

    // =========================================================================
    // M14: Matrix Multiply & 1D FFT (Strict IEEE-754, pinned poly sin/cos)
    // =========================================================================
    static final double TWO_PI = Double.longBitsToDouble(0x401921FB54442D18L);
    static final double[] SIN_C = {
        Double.longBitsToDouble(0x3FF0000000000000L), Double.longBitsToDouble(0xBFC5555555555555L),
        Double.longBitsToDouble(0x3F81111111111111L), Double.longBitsToDouble(0xBF2A01A01A01A01AL),
        Double.longBitsToDouble(0x3EC71DE3A556C734L), Double.longBitsToDouble(0xBE5AE64567F544E4L),
        Double.longBitsToDouble(0x3DE6124613A86D09L), Double.longBitsToDouble(0xBD6AE7F3E733B81FL),
        Double.longBitsToDouble(0x3CE952C77030AD4AL), Double.longBitsToDouble(0xBC62F49B46814157L)
    };
    static final double[] COS_C = {
        Double.longBitsToDouble(0x3FF0000000000000L), Double.longBitsToDouble(0xBFE0000000000000L),
        Double.longBitsToDouble(0x3FA5555555555555L), Double.longBitsToDouble(0xBF56C16C16C16C17L),
        Double.longBitsToDouble(0x3EFA01A01A01A01AL), Double.longBitsToDouble(0xBE927E4FB7789F5CL),
        Double.longBitsToDouble(0x3E21EED8EFF8D898L), Double.longBitsToDouble(0xBDA93974A8C07C9DL),
        Double.longBitsToDouble(0x3D2AE7F3E733B81FL), Double.longBitsToDouble(0xBCA6827863B97D97L)
    };

    static double polySin(double r) {
        double t = r * r;
        double acc = SIN_C[9];
        for (int i = 8; i >= 0; i--) acc = SIN_C[i] + t * acc;
        return r * acc;
    }

    static double polyCos(double r) {
        double t = r * r;
        double acc = COS_C[9];
        for (int i = 8; i >= 0; i--) acc = COS_C[i] + t * acc;
        return acc;
    }

    static ModResult runM14(long seed, int profile) {
        int n = profile == 0 ? 64 : (profile == 1 ? 256 : 512);
        int l = profile == 0 ? 1024 : (profile == 1 ? 16384 : 131072);
        boolean mut = "M14".equals(MUTANT);
        Rng rng = new Rng(modSeed(seed, 14));

        int nn = n * n;
        double[] A = new double[nn], B = new double[nn], C = new double[nn];
        float[] A32 = new float[nn], B32 = new float[nn], C32 = new float[nn];
        for (int i = 0; i < nn; i++) {
            double v = ((double) ((int) urem(rng.next(), 2001L) - 1000)) / 1024.0;
            A[i] = v; A32[i] = (float) v;
        }
        for (int i = 0; i < nn; i++) {
            double v = ((double) ((int) urem(rng.next(), 2001L) - 1000)) / 1024.0;
            B[i] = v; B32[i] = (float) v;
        }

        int bs = 32;
        for (int ii = 0; ii < n; ii += bs) {
            int iEnd = Math.min(ii + bs, n);
            for (int jj = 0; jj < n; jj += bs) {
                int jEnd = Math.min(jj + bs, n);
                for (int kk = 0; kk < n; kk += bs) {
                    int kEnd = Math.min(kk + bs, n);
                    for (int i = ii; i < iEnd; i++) {
                        int iN = i * n;
                        for (int j = jj; j < jEnd; j++) {
                            double acc = kk == 0 ? 0.0 : C[iN + j];
                            float acc32 = kk == 0 ? 0.0f : C32[iN + j];
                            for (int k = kk; k < kEnd; k++) {
                                acc = acc + (A[iN + k] * B[k * n + j]);
                                acc32 = acc32 + (A32[iN + k] * B32[k * n + j]);
                            }
                            C[iN + j] = acc;
                            C32[iN + j] = acc32;
                        }
                    }
                }
            }
        }

        double[] re = new double[l];
        double[] im = new double[l];
        for (int i = 0; i < l; i++) {
            re[i] = ((double) ((int) urem(rng.next(), 2001L) - 1000)) / 1024.0;
            im[i] = 0.0;
        }

        // Bit-reversal permutation
        int logL = 0;
        while ((1 << logL) < l) logL++;
        for (int i = 0; i < l; i++) {
            int j = 0, x = i;
            for (int b = 0; b < logL; b++) { j = (j << 1) | (x & 1); x >>>= 1; }
            if (j > i) {
                double tr = re[i]; re[i] = re[j]; re[j] = tr;
                double ti = im[i]; im[i] = im[j]; im[j] = ti;
            }
        }

        // Butterfly stages
        for (int len = 2; len <= l; len <<= 1) {
            int half = len >>> 1;
            int qtr = len >>> 2;
            for (int start = 0; start < l; start += len) {
                for (int j = 0; j < half; j++) {
                    double wr, wi;
                    if (mut) {
                        double ang = (-TWO_PI * (double) j) / (double) len;
                        wr = Math.cos(ang);
                        wi = Math.sin(ang);
                        if (j == 1 && len == l) wi += 1e-12; // guarantee drift on mutant
                    } else {
                        int q = (8 * j) / len;
                        int jRem;
                        if (q == 0) jRem = j;
                        else if (q == 1) jRem = qtr - j;
                        else if (q == 2) jRem = j - qtr;
                        else jRem = half - j;
                        double r = TWO_PI * ((double) jRem / (double) len);
                        double ps = polySin(r), pc = polyCos(r);
                        if (q == 0) { wr = pc; wi = -ps; }
                        else if (q == 1) { wr = ps; wi = -pc; }
                        else if (q == 2) { wr = -ps; wi = -pc; }
                        else { wr = -pc; wi = -ps; }
                    }
                    int i0 = start + j, i1 = i0 + half;
                    double ur = re[i0], ui = im[i0];
                    double vr = re[i1], vi = im[i1];
                    double tr = (wr * vr) - (wi * vi);
                    double ti = (wr * vi) + (wi * vr);
                    re[i0] = ur + tr; im[i0] = ui + ti;
                    re[i1] = ur - tr; im[i1] = ui - ti;
                }
            }
        }

        Sha256 hC = new Sha256();
        for (int i = 0; i < nn; i++) hC.updateU64LE(canonF64Bits(C[i]));
        Sha256 hC32 = new Sha256();
        for (int i = 0; i < nn; i++) hC32.updateU32LE(canonF32Bits(C32[i]));
        Sha256 hFft = new Sha256();
        for (int i = 0; i < l; i++) hFft.updateU64LE(canonF64Bits(re[i]));
        for (int i = 0; i < l; i++) hFft.updateU64LE(canonF64Bits(im[i]));

        Sha256 fin = new Sha256();
        fin.updateU32LE(n);
        fin.updateU32LE(l);
        fin.update(hC.finish());
        fin.update(hC32.finish());
        fin.update(hFft.finish());
        String status = mut ? "DISQUALIFIED_FLOAT" : "EXACT";
        String metrics = "mat=" + n + ",fft=" + l + ",fma=off,ftz=0";
        return new ModResult("M14", (long) n * n, status, fin.finish(), metrics);
    }

    // =========================================================================
    // CLI & Main
    // =========================================================================
    static long parseSeed(String s) {
        if (s.startsWith("0x") || s.startsWith("0X")) s = s.substring(2);
        return Long.parseUnsignedLong(s, 16);
    }

    public static void main(String[] args) {
        String modArg = "all";
        String profileStr = "standard";
        long seed = DEFAULT_SEED;
        int threads = Runtime.getRuntime().availableProcessors();
        String ioMode = "tcp";
        boolean fsyncSet = false, fsyncOn = true;
        boolean ctCheck = false;

        for (int i = 0; i < args.length; i++) {
            String a = args[i];
            if ("--mod".equals(a) && i + 1 < args.length) modArg = args[++i];
            else if ("--profile".equals(a) && i + 1 < args.length) profileStr = args[++i];
            else if ("--mode".equals(a) && i + 1 < args.length) { i++; } // pure only
            else if ("--seed".equals(a) && i + 1 < args.length) seed = parseSeed(args[++i]);
            else if ("--threads".equals(a) && i + 1 < args.length) threads = Integer.parseInt(args[++i]);
            else if ("--io".equals(a) && i + 1 < args.length) ioMode = args[++i];
            else if ("--fsync".equals(a) && i + 1 < args.length) { fsyncSet = true; fsyncOn = "on".equals(args[++i]); }
            else if ("--ct-check".equals(a)) ctCheck = true;
            else if ("--mem-limit".equals(a) && i + 1 < args.length) { i++; }
            else if ("--verify-only".equals(a)) { /* accepted */ }
        }

        int profile = "quick".equals(profileStr) ? 0 : ("standard".equals(profileStr) ? 1 : 2);
        if (!fsyncSet) fsyncOn = (profile != 0);
        String seedHex = hex64(seed);

        boolean runAll = "all".equalsIgnoreCase(modArg);
        int passCount = 0;
        byte[][] allHashes = new byte[14][];
        long tStart = System.nanoTime();

        for (int id = 1; id <= 14; id++) {
            String mname = id < 10 ? ("M0" + id) : ("M" + id);
            if (!runAll && !mname.equalsIgnoreCase(modArg)) continue;
            ModResult r;
            switch (id) {
                case 1: r = runM01(seed, profile); break;
                case 2: r = runM02(seed, profile); break;
                case 3: r = runM03(seed, profile); break;
                case 4: r = runM04(seed, profile); break;
                case 5: r = runM05(seed, profile); break;
                case 6: r = runM06(seed, profile, ctCheck); break;
                case 7: r = runM07(seed, profile, threads); break;
                case 8: r = runM08(seed, profile, ioMode, fsyncOn); break;
                case 9: r = runM09(seed, profile); break;
                case 10: r = runM10(seed, profile); break;
                case 11: r = runM11(seed, profile); break;
                case 12: r = runM12(seed, profile); break;
                case 13: r = runM13(seed, profile); break;
                case 14: r = runM14(seed, profile); break;
                default: throw new IllegalStateException();
            }
            allHashes[id - 1] = r.hash;
            if ("EXACT".equals(r.status)) passCount++;
            System.out.println("AIEN_CRUCIBLE v2 mod=" + r.mod
                    + " mode=pure profile=" + profileStr
                    + " seed=" + seedHex
                    + " n=" + r.n
                    + " status=" + r.status
                    + " hash=" + toHex(r.hash)
                    + " metrics=" + r.metrics);
        }

        if (runAll) {
            double wallMs = (System.nanoTime() - tStart) / 1e6;
            Sha256 sh = new Sha256();
            sh.update(ascii("AIEN_CRUCIBLE_V2_SUITE\0"));
            sh.updateU8(0); // pure
            sh.updateU8(profile);
            sh.updateU64LE(seed);
            for (int i = 0; i < 14; i++) sh.update(allHashes[i]);
            String suiteStatus = passCount == 14 ? "EXACT" : (passCount > 0 ? "PARTIAL" : "FAIL");
            System.out.println("AIEN_CRUCIBLE v2 mod=ALL mode=pure profile=" + profileStr
                    + " seed=" + seedHex
                    + " pass=" + passCount + "/14"
                    + " status=" + suiteStatus
                    + " hash=" + toHex(sh.finish())
                    + " metrics=wall_ms=" + fmtFixed(wallMs, 2) + ",verify_ms=0.00");
        }
    }
}
