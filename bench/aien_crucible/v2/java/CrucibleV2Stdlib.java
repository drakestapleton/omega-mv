import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.math.BigInteger;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.nio.ByteBuffer;
import java.nio.channels.Pipe;
import java.nio.charset.CharsetDecoder;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.PriorityQueue;
import java.util.TreeMap;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicLongArray;
import java.util.regex.Pattern;
import java.util.zip.CRC32C;
import java.util.zip.Deflater;
import java.util.zip.Inflater;
import javax.crypto.AEADBadTagException;
import javax.crypto.Cipher;
import javax.crypto.spec.IvParameterSpec;
import javax.crypto.spec.SecretKeySpec;

/**
 * AIEN Crucible v2.0 - Idiomatic JDK 17 stdlib implementation (--mode stdlib).
 * Zero external JARs: uses HashMap, TreeMap, LinkedHashMap, BigInteger,
 * Deflater/Inflater, CRC32C, Cipher(ChaCha20-Poly1305), MessageDigest(SHA-256),
 * PriorityQueue, ArrayDeque, Arrays.sort, java.util.regex.Pattern (P0..P7;
 * R0..R3 use linear-time Thompson NFA because OpenJDK java.util.regex.Pattern
 * is a backtracking NFA that hangs exponentially on ^(a+)+b$).
 */
public final class CrucibleV2Stdlib {
    static final long DEFAULT_SEED = 0x4149454E43525543L;

    static long urem(long a, long b) { return Long.remainderUnsigned(a, b); }
    static long udiv(long a, long b) { return Long.divideUnsigned(a, b); }
    static int ucmp(long a, long b) { return Long.compareUnsigned(a, b); }

    static long sm64Mix(long x) {
        long z = x;
        z = (z ^ (z >>> 30)) * 0xBF58476D1CE4E5B9L;
        z = (z ^ (z >>> 27)) * 0x94D049BB133111EBL;
        return z ^ (z >>> 31);
    }

    static final class Rng {
        long s;
        Rng(long seed) { this.s = seed; }
        long next() { s += 0x9E3779B97F4A7C15L; return sm64Mix(s); }
    }

    static long modSeed(long seed, int id) {
        return id == 1 ? seed : sm64Mix(seed ^ ((long) id * 0x9E3779B97F4A7C15L));
    }

    static final char[] HEX = "0123456789abcdef".toCharArray();
    static String toHex(byte[] b) {
        char[] c = new char[b.length * 2];
        for (int i = 0; i < b.length; i++) {
            int v = b[i] & 0xFF;
            c[i * 2] = HEX[v >>> 4];
            c[i * 2 + 1] = HEX[v & 0xF];
        }
        return new String(c);
    }
    static String hex64(long v) { return String.format("%016x", v); }
    static String hex32(int v) { return String.format("%08x", v); }

    static void putU32LE(byte[] dst, int off, int v) {
        dst[off] = (byte) v; dst[off + 1] = (byte) (v >>> 8);
        dst[off + 2] = (byte) (v >>> 16); dst[off + 3] = (byte) (v >>> 24);
    }
    static void putU64LE(byte[] dst, int off, long v) {
        putU32LE(dst, off, (int) v);
        putU32LE(dst, off + 4, (int) (v >>> 32));
    }
    static int getU32LE(byte[] s, int o) {
        return (s[o] & 0xFF) | ((s[o + 1] & 0xFF) << 8) | ((s[o + 2] & 0xFF) << 16) | ((s[o + 3] & 0xFF) << 24);
    }
    static long getU64LE(byte[] s, int o) {
        return (getU32LE(s, o) & 0xFFFFFFFFL) | ((getU32LE(s, o + 4) & 0xFFFFFFFFL) << 32);
    }

    static final class Sha {
        final MessageDigest md;
        final byte[] tmp = new byte[8];
        Sha() {
            try { md = MessageDigest.getInstance("SHA-256"); }
            catch (NoSuchAlgorithmException e) { throw new RuntimeException(e); }
        }
        void reset() { md.reset(); }
        void u8(int v) { md.update((byte) v); }
        void u32(int v) { putU32LE(tmp, 0, v); md.update(tmp, 0, 4); }
        void u64(long v) { putU64LE(tmp, 0, v); md.update(tmp, 0, 8); }
        void bytes(byte[] b) { md.update(b); }
        void bytes(byte[] b, int o, int n) { md.update(b, o, n); }
        void lenBytes(byte[] b) { u32(b.length); md.update(b); }
        void lenBytes(byte[] b, int o, int n) { u32(n); md.update(b, o, n); }
        byte[] finish() { return md.digest(); }
        static byte[] digest(byte[] b) {
            Sha s = new Sha(); s.bytes(b); return s.finish();
        }
    }

    static int canonF32(float x) { return Float.isNaN(x) ? 0x7FC00000 : Float.floatToRawIntBits(x); }
    static long canonF64(double x) { return Double.isNaN(x) ? 0x7FF8000000000000L : Double.doubleToRawLongBits(x); }
    static byte[] ascii(String s) { return s.getBytes(StandardCharsets.US_ASCII); }

    static void fillLeWords(Rng rng, byte[] dst, int len) {
        int p = 0;
        while (p < len) {
            long w = rng.next();
            int n = Math.min(8, len - p);
            for (int i = 0; i < n; i++) dst[p + i] = (byte) (w >>> (i * 8));
            p += n;
        }
    }

    static final class ModResult {
        final String mod, status, metrics;
        final long n;
        final byte[] hash;
        ModResult(String mod, long n, String status, byte[] hash, String metrics) {
            this.mod = mod; this.n = n; this.status = status; this.hash = hash; this.metrics = metrics;
        }
    }

    // =========================================================================
    // M01: Bit-Level Core (v1.0 exact)
    // =========================================================================
    static final long[] E2M1 = { 0, 2, 4, 6, 8, 12, 16, 24, 0, -2, -4, -6, -8, -12, -16, -24 };

    static int cmp128(long ah, long al, long bh, long bl) {
        int c = ucmp(ah, bh);
        return c != 0 ? c : ucmp(al, bl);
    }
    static void sort128(long[] hi, long[] lo, int l, int r) {
        while (l < r) {
            int i = l, j = r, mid = (l + r) >>> 1;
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
            if (j - l < r - i) { if (l < j) sort128(hi, lo, l, j); l = i; }
            else { if (i < r) sort128(hi, lo, i, r); r = j; }
        }
    }

    static ModResult runM01(long seed, int profile) {
        int nFrames = profile == 0 ? 4096 : (profile == 1 ? 262144 : 4194304);
        Rng rng = new Rng(modSeed(seed, 1));
        long[] peq = new long[256];
        for (int i = 0; i < 256; i++) peq[i] = rng.next();
        long[] keyHi = new long[nFrames], keyLo = new long[nFrames];
        byte[] pay = new byte[256];
        int[] dec = new int[16], act = new int[32];
        long fOvf = 0, fOob = 0, fTag = 0;
        int mValid = 0;

        for (int f = 0; f < nFrames; f++) {
            long w0 = rng.next();
            for (int wi = 0; wi < 31; wi++) putU64LE(pay, wi * 8, rng.next());
            long hdrOff = w0 & 15L, hdrLen = 64L + ((w0 >>> 4) & 127L), hdrTag = (w0 >>> 12) & 3L;
            if (f % 17 == 3) { hdrOff = 0xFFFFFFFFFFFFFFF8L; hdrLen = 24L; hdrTag = 1L; }
            else if (f % 19 == 5) { hdrOff = 200L; hdrLen = 80L; hdrTag = 2L; }
            else if (f % 23 == 7) { hdrTag = 4L + (f & 3L); }
            if (ucmp(hdrOff, -1L - hdrLen) > 0) { fOvf++; continue; }
            if (ucmp(hdrOff + hdrLen, 248L) > 0) { fOob++; continue; }
            if (hdrTag >= 4L) { fTag++; continue; }

            int off = (int) hdrOff, end = off + (int) hdrLen;
            int bp = off * 8 + (f & 7);
            int rans = 0x10000 | (pay[off] & 0xFF) | ((pay[off + 1] & 0xFF) << 8);
            int rpos = off + 2;
            long s1 = hdrTag;
            for (int i = 0; i < 16; i++) {
                int bi = bp >>> 3, sh = bp & 7;
                int v = (pay[bi] & 0xFF) | ((pay[bi + 1] & 0xFF) << 8) | ((pay[bi + 2] & 0xFF) << 16);
                int flg = (v >>> sh) & 1; bp += 1;
                bi = bp >>> 3; sh = bp & 7;
                v = (pay[bi] & 0xFF) | ((pay[bi + 1] & 0xFF) << 8) | ((pay[bi + 2] & 0xFF) << 16);
                int nib = (v >>> sh) & 15; bp += 4;
                int q = Integer.numberOfTrailingZeros(nib | 16);
                bi = bp >>> 3; sh = bp & 7;
                v = (pay[bi] & 0xFF) | ((pay[bi + 1] & 0xFF) << 8) | ((pay[bi + 2] & 0xFF) << 16);
                int rem4 = (v >>> sh) & 15; bp += 4;
                int rice = (q << 4) | rem4;
                int rm = rans & 4095, sym = rm >>> 8;
                rans = 256 * (rans >>> 12) + (rm - (sym << 8));
                while (rans < 0x10000) {
                    if (rpos >= end) rpos = off;
                    rans = (rans << 8) | (pay[rpos++] & 0xFF);
                }
                int db = (rice ^ (sym << 4) ^ (flg * 0x5A)) & 255;
                dec[i] = db;
                s1 = (s1 * 1315423911L) ^ db ^ (rans & 255);
            }
            long pv = -1L, mv = 0L, sc = 64L, cls = 0L;
            for (int p = off; p < end; p++) {
                int b = pay[p] & 0xFF;
                long eq = peq[b], xv = eq | mv, xh = (((eq & pv) + pv) ^ pv) | eq;
                long ph = mv | ~(xh | pv), mh = pv & xh;
                if (ph < 0) sc++; else if (mh < 0) sc--;
                ph = (ph << 1) | 1L; mh <<= 1;
                pv = mh | ~(xv | ph); mv = ph & xv;
                cls = (cls << 5) ^ cls ^ b ^ (b >>> 4);
            }
            long s3 = pv ^ mv ^ (sc * 0x9E3779B97F4A7C15L) ^ cls;
            int shift = pay[off] & 7;
            for (int j = 0; j < 32; j++) act[j] = (dec[j & 15] ^ ((j * 17) & 255)) - 128;
            long dot = 0;
            for (int b = 0; b < 16; b++) {
                int pb = pay[off + 2 + b] & 0xFF;
                dot += (E2M1[pb & 15] << shift) * (long) act[b * 2]
                     + (E2M1[pb >>> 4] << shift) * (long) act[b * 2 + 1];
            }
            long qv = (dot ^ s1) & 0xFFFFL, p4 = (s3 ^ hdrLen) & 0xFFFFL;
            for (int st = 0; st < 4; st++) { p4 -= (qv >>> 2); qv += (p4 >>> 1) + (dot & 63L); }
            long s4 = dot ^ (qv * 0xBF58476D1CE4E5B9L) ^ (p4 * 0x94D049BB133111EBL);
            keyHi[mValid] = s1 ^ s3;
            keyLo[mValid] = s4 ^ (((long) f << 32) | hdrLen);
            mValid++;
        }

        byte[] st = new byte[mValid];
        int[] stk = new int[mValid];
        long fCyc = 0, s5Gh = 0;
        for (int u = 0; u < mValid; u++) {
            if (st[u] != 0) continue;
            int top = 0, cur = u;
            while (st[cur] == 0) {
                st[cur] = 1; stk[top++] = cur;
                cur = (int) urem(keyHi[cur] ^ keyLo[cur], mValid);
            }
            if (st[cur] == 1) {
                int start = cur; long cl = 0;
                do {
                    cl++; s5Gh += (long) cur * 0x9E3779B97F4A7C15L;
                    cur = (int) urem(keyHi[cur] ^ keyLo[cur], mValid);
                } while (cur != start);
                fCyc += cl;
            }
            while (top > 0) st[stk[--top]] = 2;
        }
        if (mValid > 1) sort128(keyHi, keyLo, 0, mValid - 1);

        int[] op = new int[16];
        long[] im = new long[16];
        long s6Xor = 0;
        for (int k = 0; k < mValid; k++) {
            long kh = keyHi[k], kl = keyLo[k], xr = kh ^ kl;
            for (int i = 0; i < 8; i++) {
                op[i] = (int) ((kh >>> (i * 8)) & 15L);
                op[i + 8] = (int) ((kl >>> (i * 8)) & 15L);
                im[i] = im[i + 8] = (xr >>> (i * 4)) & 255L;
            }
            op[15] = 15;
            long r0 = kh, r1 = kl;
            long r2 = r0 ^ (2L * 0x9E3779B97F4A7C15L), r3 = r1 ^ (3L * 0x9E3779B97F4A7C15L);
            long r4 = r2 ^ (4L * 0x9E3779B97F4A7C15L), r5 = r3 ^ (5L * 0x9E3779B97F4A7C15L);
            long r6 = r4 ^ (6L * 0x9E3779B97F4A7C15L), r7 = r5 ^ (7L * 0x9E3779B97F4A7C15L);
            int ip = 0;
            for (int step = 0; step < 64; step++) {
                int o = op[ip & 15]; long imm = im[ip & 15];
                if (o == 15) break;
                switch (o) {
                    case 0: r0 = r0 + r1 + imm; ip++; break;
                    case 1: r1 = (r1 - r2) ^ imm; ip++; break;
                    case 2: r2 = Long.rotateLeft(r2 ^ r3, (int) (imm & 31) + 1); ip++; break;
                    case 3: r3 = Long.rotateRight(r3 + r4, (int) (imm & 31) + 1); ip++; break;
                    case 4: r4 = r4 * (r5 | 1L); ip++; break;
                    case 5: r5 = (r5 ^ (r6 >>> (int) (imm & 7))) + imm; ip++; break;
                    case 6: r6 = r6 + (r7 & 0xFFFFL) + imm; ip++; break;
                    case 7: r7 = (r7 ^ r0) + Long.numberOfLeadingZeros(r1 | 1L); ip++; break;
                    case 8: r0 = (r0 ^ r4) + Long.numberOfTrailingZeros(r2 | 1L); ip++; break;
                    case 9: r1 = r1 + (r3 ^ r6); ip++; break;
                    case 10: { long t = r0; r0 = r2; r2 = r4; r4 = r6; r6 = t ^ imm; ip++; break; }
                    case 11: { long t = r1; r1 = r3; r3 = r5; r5 = r7; r7 = t + imm; ip++; break; }
                    case 12: r2 = ucmp(r0, r1) < 0 ? (r2 + imm) : (r2 ^ imm); ip++; break;
                    case 13: r3 = (r3 ^ (r3 >>> 17)) * 0xBF58476D1CE4E5B9L; ip++; break;
                    case 14: ip = (r0 & 3L) != 0 ? ((ip + 1 + (int) (imm & 3)) & 15) : ((ip + 1) & 15); break;
                }
            }
            long vo = r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7;
            keyLo[k] = kl ^ vo; s6Xor ^= vo;
        }

        Sha root = new Sha();
        root.u64(nFrames); root.u64(mValid); root.u64(fOvf); root.u64(fOob);
        root.u64(fTag); root.u64(fCyc); root.u64(s5Gh); root.u64(s6Xor);
        Sha lh = new Sha();
        byte[] leaf = new byte[1024];
        for (int base = 0; base < mValid; base += 64) {
            int cnt = Math.min(64, mValid - base);
            for (int i = 0; i < cnt; i++) {
                putU64LE(leaf, i * 16, keyHi[base + i]);
                putU64LE(leaf, i * 16 + 8, keyLo[base + i]);
            }
            Arrays.fill(leaf, cnt * 16, 1024, (byte) 0);
            lh.reset(); lh.bytes(leaf);
            root.bytes(lh.finish());
        }
        byte[] hash = root.finish();
        String hex = toHex(hash);
        return new ModResult("M01", nFrames, "EXACT", hash,
                "valid=" + mValid + ",ovf=" + fOvf + ",oob=" + fOob + ",tag=" + fTag + ",cyc=" + fCyc + ",v1_root=" + hex);
    }

    // =========================================================================
    // M02: UTF-8 (CharsetDecoder), JSON (TreeMap), HTTP/1.1 (TreeMap/HashMap)
    // =========================================================================
    static boolean validUtf8Stdlib(byte[] b) {
        CharsetDecoder dec = StandardCharsets.UTF_8.newDecoder()
                .onMalformedInput(CodingErrorAction.REPORT)
                .onUnmappableCharacter(CodingErrorAction.REPORT);
        try {
            dec.decode(ByteBuffer.wrap(b));
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    static final class JParser {
        byte[] b; int pos, end, depth; boolean ok;
        Object parse(byte[] data) {
            if (!validUtf8Stdlib(data)) { ok = false; return null; }
            b = data; pos = 0; end = data.length; depth = 0; ok = true;
            ws();
            Object v = val();
            if (!ok) return null;
            ws();
            if (pos != end) { ok = false; return null; }
            return v;
        }
        void ws() {
            while (pos < end) {
                byte c = b[pos];
                if (c == ' ' || c == '\t' || c == '\r' || c == '\n') pos++; else break;
            }
        }
        int hex4() {
            if (pos + 4 > end) { ok = false; return -1; }
            int v = 0;
            for (int i = 0; i < 4; i++) {
                int c = b[pos++] & 0xFF;
                int d = (c >= '0' && c <= '9') ? c - '0' : (c >= 'a' && c <= 'f') ? c - 'a' + 10 : (c >= 'A' && c <= 'F') ? c - 'A' + 10 : -1;
                if (d < 0) { ok = false; return -1; }
                v = (v << 4) | d;
            }
            return v;
        }
        String str() {
            if (pos >= end || b[pos] != '"') { ok = false; return null; }
            pos++;
            StringBuilder sb = new StringBuilder();
            while (pos < end) {
                int c = b[pos++] & 0xFF;
                if (c == '"') return sb.toString();
                if (c < 0x20) { ok = false; return null; }
                if (c == '\\') {
                    if (pos >= end) { ok = false; return null; }
                    int e = b[pos++] & 0xFF;
                    switch (e) {
                        case '"': sb.append('"'); break;
                        case '\\': sb.append('\\'); break;
                        case '/': sb.append('/'); break;
                        case 'b': sb.append('\b'); break;
                        case 'f': sb.append('\f'); break;
                        case 'n': sb.append('\n'); break;
                        case 'r': sb.append('\r'); break;
                        case 't': sb.append('\t'); break;
                        case 'u': {
                            int u1 = hex4(); if (!ok) return null;
                            if (u1 >= 0xD800 && u1 <= 0xDBFF) {
                                if (pos + 2 <= end && b[pos] == '\\' && b[pos + 1] == 'u') {
                                    pos += 2; int u2 = hex4(); if (!ok) return null;
                                    if (u2 >= 0xDC00 && u2 <= 0xDFFF) { sb.append((char) u1).append((char) u2); }
                                    else { ok = false; return null; }
                                } else { ok = false; return null; }
                            } else if (u1 >= 0xDC00 && u1 <= 0xDFFF) { ok = false; return null; }
                            else sb.append((char) u1);
                            break;
                        }
                        default: ok = false; return null;
                    }
                } else {
                    sb.append((char) c);
                }
            }
            ok = false; return null;
        }
        Object val() {
            ws();
            if (pos >= end) { ok = false; return null; }
            int c = b[pos] & 0xFF;
            if (c == 'n' && pos + 4 <= end && b[pos+1]=='u' && b[pos+2]=='l' && b[pos+3]=='l') { pos += 4; return null; }
            if (c == 't' && pos + 4 <= end && b[pos+1]=='r' && b[pos+2]=='u' && b[pos+3]=='e') { pos += 4; return Boolean.TRUE; }
            if (c == 'f' && pos + 5 <= end && b[pos+1]=='a' && b[pos+2]=='l' && b[pos+3]=='s' && b[pos+4]=='e') { pos += 5; return Boolean.FALSE; }
            if (c == '"') return str();
            if (c == '[') {
                if (++depth > 64) { ok = false; return null; }
                pos++; ws();
                List<Object> l = new ArrayList<>();
                if (pos < end && b[pos] == ']') { pos++; depth--; return l; }
                while (true) {
                    l.add(val()); if (!ok) return null;
                    ws();
                    if (pos >= end) { ok = false; return null; }
                    if (b[pos] == ',') { pos++; ws(); continue; }
                    if (b[pos] == ']') { pos++; break; }
                    ok = false; return null;
                }
                depth--; return l;
            }
            if (c == '{') {
                if (++depth > 64) { ok = false; return null; }
                pos++; ws();
                Map<String, Object> m = new HashMap<>();
                if (pos < end && b[pos] == '}') { pos++; depth--; return m; }
                while (true) {
                    ws(); String k = str(); if (!ok) return null;
                    ws(); if (pos >= end || b[pos] != ':') { ok = false; return null; }
                    pos++;
                    Object v = val(); if (!ok) return null;
                    m.put(k, v);
                    ws();
                    if (pos >= end) { ok = false; return null; }
                    if (b[pos] == ',') { pos++; ws(); continue; }
                    if (b[pos] == '}') { pos++; break; }
                    ok = false; return null;
                }
                depth--; return m;
            }
            if (c == '-' || (c >= '0' && c <= '9')) {
                boolean neg = false;
                if (c == '-') { neg = true; pos++; if (pos >= end) { ok = false; return null; } }
                int d0 = b[pos] & 0xFF;
                if (d0 < '0' || d0 > '9') { ok = false; return null; }
                long num = 0;
                if (d0 == '0') { pos++; if (pos < end && b[pos] >= '0' && b[pos] <= '9') { ok = false; return null; } }
                else { while (pos < end && b[pos] >= '0' && b[pos] <= '9') num = num * 10 + (b[pos++] - '0'); }
                return neg ? -num : num;
            }
            ok = false; return null;
        }
    }

    @SuppressWarnings("unchecked")
    static void hashJVal(Sha h, Object v) {
        if (v == null) { h.u8(0); }
        else if (v instanceof Boolean) { h.u8(1); h.u8((Boolean) v ? 1 : 0); }
        else if (v instanceof Long) { h.u8(2); h.u64((Long) v); }
        else if (v instanceof String) { h.u8(3); h.lenBytes(((String) v).getBytes(StandardCharsets.UTF_8)); }
        else if (v instanceof List) {
            List<Object> l = (List<Object>) v;
            h.u8(4); h.u32(l.size());
            for (Object e : l) hashJVal(h, e);
        } else {
            Map<String, Object> m = (Map<String, Object>) v;
            h.u8(5); h.u32(m.size());
            TreeMap<byte[], Object> sorted = new TreeMap<>(Arrays::compareUnsigned);
            for (Map.Entry<String, Object> e : m.entrySet()) {
                sorted.put(e.getKey().getBytes(StandardCharsets.UTF_8), e.getValue());
            }
            for (Map.Entry<byte[], Object> e : sorted.entrySet()) {
                h.u8(3); h.lenBytes(e.getKey());
                hashJVal(h, e.getValue());
            }
        }
    }

    static boolean parseHttpStdlib(byte[] msg, Sha hOut) {
        String s = new String(msg, StandardCharsets.ISO_8859_1);
        int idx = s.indexOf("\r\n");
        if (idx < 0 || s.substring(0, idx).indexOf('\n') >= 0) return false;
        String[] req = s.substring(0, idx).split(" ", -1);
        if (req.length != 3 || req[0].isEmpty() || req[1].isEmpty() || !req[2].startsWith("HTTP/")) return false;
        int p = idx + 2;
        List<byte[][]> hdrs = new ArrayList<>();
        String prevCL = null;
        while (true) {
            if (p + 2 <= s.length() && s.startsWith("\r\n", p)) { p += 2; break; }
            int end = s.indexOf("\r\n", p);
            if (end < 0) return false;
            String line = s.substring(p, end);
            if (line.indexOf('\n') >= 0) return false;
            int col = line.indexOf(':');
            if (col <= 0) return false;
            String k = line.substring(0, col);
            if (k.indexOf(' ') >= 0 || k.indexOf('\t') >= 0) return false;
            k = k.toLowerCase(java.util.Locale.ROOT);
            String v = line.substring(col + 1);
            int vs = 0, ve = v.length();
            while (vs < ve && (v.charAt(vs) == ' ' || v.charAt(vs) == '\t')) vs++;
            while (ve > vs && (v.charAt(ve - 1) == ' ' || v.charAt(ve - 1) == '\t')) ve--;
            v = v.substring(vs, ve);
            if ("content-length".equals(k)) {
                if (prevCL != null && !prevCL.equals(v)) return false;
                prevCL = v;
            }
            hdrs.add(new byte[][] { ascii(k), ascii(v) });
            p = end + 2;
        }
        if (hOut != null) {
            hdrs.sort((a, b) -> {
                int c = Arrays.compareUnsigned(a[0], b[0]);
                return c != 0 ? c : Arrays.compareUnsigned(a[1], b[1]);
            });
            hOut.lenBytes(ascii(req[0])); hOut.lenBytes(ascii(req[1])); hOut.lenBytes(ascii(req[2]));
            hOut.u32(hdrs.size());
            for (byte[][] kv : hdrs) { hOut.lenBytes(kv[0]); hOut.lenBytes(kv[1]); }
        }
        return true;
    }

    static byte[] boi(int... xs) {
        byte[] b = new byte[xs.length];
        for (int i = 0; i < xs.length; i++) b[i] = (byte) xs[i];
        return b;
    }

    static ModResult runM02(long seed, int profile) {
        int nDocs = profile == 0 ? 256 : (profile == 1 ? 4096 : 65536);
        Rng rng = new Rng(modSeed(seed, 2));
        Sha hJson = new Sha(), hHttp = new Sha();
        JParser parser = new JParser();
        String[] esc = { "hi\\n\\t\\\"q\\\"", "caf\\u00e9", "g\\uD83D\\uDE00k", "\\u4E2D\\u6587", "a\\\\b\\/c\\u0041" };
        StringBuilder sb = new StringBuilder(1024);
        for (int i = 0; i < nDocs; i++) {
            int d = 1 + (i % 64), nw = d >= 2 ? d - 2 : 0;
            int rv = (int) urem(rng.next(), 200001L) - 100000;
            sb.setLength(0);
            sb.append("{\"id\":").append(i).append(",\"nest\":");
            for (int w = 0; w < nw; w++) sb.append("{\"n\":");
            sb.append("{\"v\":").append(rv).append('}');
            for (int w = 0; w < nw; w++) sb.append('}');
            sb.append(",\"arr\":[");
            int nv = 4 + (int) (rng.next() & 7L);
            for (int j = 0; j < nv; j++) {
                if (j > 0) sb.append(',');
                int k = (int) (rng.next() & 7L);
                if (k == 0) sb.append("null");
                else if (k == 1) sb.append("true");
                else if (k == 2) sb.append("false");
                else sb.append((int) urem(rng.next(), 1999999L) - 999999);
            }
            sb.append("],\"txt\":\"").append(esc[i % 5])
              .append("\",\"ok\":").append((i & 1) == 0 ? "true" : "false")
              .append(",\"nil\":null}");
            Object v = parser.parse(ascii(sb.toString()));
            if (!parser.ok) return new ModResult("M02", nDocs, "DISQUALIFIED_UTF8", new byte[32], "docs=" + nDocs);
            hashJVal(hJson, v);
        }

        byte[][] badUtf8 = {
            boi(0xC0,0xAF), boi(0xC1,0xBF), boi(0xE0,0x80,0xAF), boi(0xE0,0x9F,0xBF),
            boi(0xF0,0x80,0x80,0xAF), boi(0xF0,0x8F,0xBF,0xBF), boi(0xF8,0x88,0x80,0x80,0x80), boi(0xFC,0x84,0x80,0x80,0x80,0x80),
            boi(0xC2), boi(0xE2,0x82), boi(0xF0,0x9F,0x98), boi(0xE0,0xA0), boi(0xF4,0x8F), boi(0xDF),
            boi(0xED,0xA0,0x80), boi(0xED,0xAD,0xBF), boi(0xED,0xAE,0x80), boi(0xED,0xBF,0xBF), boi(0xED,0xA0,0x80,0xED,0xB0,0x80), boi(0xED,0xB0,0x80),
            boi(0xF4,0x90,0x80,0x80), boi(0xF5,0x80,0x80,0x80), boi(0xFE), boi(0xFF)
        };
        byte[][] badJson = {
            ascii("\"\\uD800\""), ascii("\"\\uDC00\""), ascii("\"\\uD800\\u0041\""), ascii("\"\\u123G\""),
            ascii("{\"a\":".repeat(65) + "1" + "}".repeat(65)), ascii("[1,2,]"), ascii("[01]"), ascii("\"abc")
        };
        int badRej = 0, badAcc = 0;
        for (byte[] seq : badUtf8) { if (!validUtf8Stdlib(seq)) badRej++; else badAcc++; }
        for (byte[] seq : badJson) { parser.parse(seq); if (!parser.ok) badRej++; else badAcc++; }

        for (int i = 0; i < nDocs; i++) {
            String h8 = hex32((int) rng.next());
            int nh = 4 + (int) urem(rng.next(), 5L);
            sb.setLength(0);
            sb.append("GET /api/v2/item/").append(i).append("?q=").append(h8).append(" HTTP/1.1\r\n");
            for (int h = 0; h < nh; h++) {
                switch (h) {
                    case 0: sb.append("Host: crucible.local\r\n"); break;
                    case 1: sb.append("Content-Length: ").append((i * 17) & 4095).append("\r\n"); break;
                    case 2: sb.append("User-Agent: AIEN/2.0\r\n"); break;
                    case 3: sb.append((i & 1) == 0 ? "X-Trace-Id" : "x-trace-id").append(":  ").append(hex64(rng.next())).append("\t\r\n"); break;
                    case 4: sb.append("Connection: ").append((i & 1) == 0 ? "keep-alive" : "close").append("\r\n"); break;
                    case 5: sb.append("Accept: application/json\r\n"); break;
                    case 6: sb.append("X-Shard: ").append(i & 15).append("\r\n"); break;
                    case 7: sb.append("Cache-Control: no-cache\r\n"); break;
                }
            }
            sb.append("\r\n");
            if (!parseHttpStdlib(ascii(sb.toString()), hHttp)) return new ModResult("M02", nDocs, "DISQUALIFIED_UTF8", new byte[32], "http");
        }
        byte[][] badHttp = {
            ascii("GET / HTTP/1.1\nHost: a\n\n"),
            ascii("GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n"),
            ascii("GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n"),
            ascii("GET /\r\n\r\n")
        };
        int hbRej = 0, hbAcc = 0;
        for (byte[] m : badHttp) { if (!parseHttpStdlib(m, null)) hbRej++; else hbAcc++; }

        Sha fin = new Sha();
        fin.u32(nDocs); fin.u32(nDocs); fin.u32(badRej); fin.u32(badAcc); fin.u32(hbRej); fin.u32(hbAcc);
        fin.bytes(hJson.finish()); fin.bytes(hHttp.finish());
        String status = (badRej == 32 && badAcc == 0 && hbRej == 4 && hbAcc == 0) ? "EXACT" : "DISQUALIFIED_UTF8";
        return new ModResult("M02", nDocs, status, fin.finish(),
                "docs=" + nDocs + ",http=" + nDocs + ",utf8_rej=" + badRej + "/32,http_rej=" + hbRej + "/4");
    }

    // =========================================================================
    // M03: HashMap, TreeMap (unsigned u64), LinkedHashMap LRU
    // =========================================================================
    static ModResult runM03(long seed, int profile) {
        int nOps = profile == 0 ? 16384 : (profile == 1 ? 262144 : 4194304);
        int lruCap = profile == 0 ? 256 : (profile == 1 ? 4096 : 65536);
        Rng rng = new Rng(modSeed(seed, 3));
        HashMap<Long, Long> map = new HashMap<>();
        TreeMap<Long, Long> tree = new TreeMap<>(Long::compareUnsigned);
        long[] evicted = new long[3]; // [0]=flag, [1]=k, [2]=v
        LinkedHashMap<Long, Long> lru = new LinkedHashMap<>(16, 0.75f, true) {
            @Override
            protected boolean removeEldestEntry(Map.Entry<Long, Long> eldest) {
                if (size() > lruCap) {
                    evicted[0] = 1; evicted[1] = eldest.getKey(); evicted[2] = eldest.getValue();
                    return true;
                }
                return false;
            }
        };
        long accPut = 0, accGet = 0, accRng = 0, accLru = 0, nDel = 0;
        boolean mm = false;
        long half = nOps / 2;

        for (int step = 0; step < nOps; step++) {
            int op = (int) urem(rng.next(), 100L);
            long key = (step & 3) == 0 ? (((rng.next() & 0xFFFFL) << 16) | 0x0000BEEFL) : urem(rng.next(), half);
            long val = rng.next();
            if (op < 45) {
                map.put(key, val); tree.put(key, val);
                evicted[0] = 0; lru.put(key, val);
                accPut += (val ^ key);
            } else if (op < 75) {
                Long mv = map.get(key), tv = tree.get(key);
                if (!java.util.Objects.equals(mv, tv)) mm = true;
                lru.get(key);
                accGet += tv != null ? (1L + tv) : 0x9E37L;
            } else if (op < 90) {
                boolean mr = map.remove(key) != null, tr = tree.remove(key) != null;
                if (mr != tr) mm = true;
                if (tr) nDel++;
            } else if (op < 95) {
                long hi = ucmp(key, -256L) > 0 ? -1L : (key + 255L);
                for (Map.Entry<Long, Long> e : tree.subMap(key, true, hi, true).entrySet()) {
                    accRng = sm64Mix(accRng ^ e.getKey() ^ e.getValue());
                }
            } else {
                evicted[0] = 0; lru.put(key, val);
                if (evicted[0] != 0) accLru = sm64Mix(accLru ^ evicted[1] ^ evicted[2]);
                Long lv = lru.get(key);
                if (lv != null) accLru = sm64Mix(accLru ^ lv);
            }
        }
        Sha hEntries = new Sha();
        for (Map.Entry<Long, Long> e : tree.entrySet()) {
            hEntries.u64(e.getKey()); hEntries.u64(e.getValue());
            Long mv = map.get(e.getKey());
            if (mv == null || mv.longValue() != e.getValue().longValue()) mm = true;
        }
        if (map.size() != tree.size()) mm = true;

        // LinkedHashMap iteration order is LRU -> MRU; reverse for MRU -> LRU
        List<Map.Entry<Long, Long>> lruList = new ArrayList<>(lru.entrySet());
        Sha hLru = new Sha();
        for (int i = lruList.size() - 1; i >= 0; i--) {
            Map.Entry<Long, Long> e = lruList.get(i);
            hLru.u64(e.getKey()); hLru.u64(e.getValue());
        }
        Sha fin = new Sha();
        fin.u64(nOps); fin.u64(tree.size()); fin.u64(lru.size()); fin.u64(nDel);
        fin.u64(accPut); fin.u64(accGet); fin.u64(accRng); fin.u64(accLru);
        fin.bytes(hEntries.finish()); fin.bytes(hLru.finish());
        return new ModResult("M03", nOps, mm ? "DISQUALIFIED_CHEAT" : "EXACT", fin.finish(),
                "ops=" + nOps + ",live=" + tree.size() + ",del=" + nDel + ",lru=" + lru.size());
    }

    // =========================================================================
    // M04: IEEE-754 Float DSP
    // =========================================================================
    static ModResult runM04(long seed, int profile) {
        int m = profile == 0 ? 64 : (profile == 1 ? 256 : 1024);
        int k = profile == 0 ? 256 : (profile == 1 ? 1024 : 4096);
        int iters = profile == 0 ? 8 : 16;
        boolean ok = Float.intBitsToFloat(1) != 0.0f
                && Float.floatToRawIntBits(Float.intBitsToFloat(1) * 2.0f) == 2
                && Float.floatToRawIntBits(-0.0f) == 0x80000000
                && Float.floatToRawIntBits((-0.0f) + 0.0f) == 0
                && canonF32(0.0f / 0.0f) == 0x7FC00000
                && canonF64(0.0 / 0.0) == 0x7FF8000000000000L;

        Rng rng = new Rng(modSeed(seed, 4));
        int kh = k / 2;
        byte[] wq = new byte[m * kh];
        for (int i = 0; i < wq.length; i++) wq[i] = (byte) (rng.next() & 0xFFL);
        float milli = Float.intBitsToFloat(0x3A83126F);
        float[] scale = new float[m];
        for (int i = 0; i < m; i++) scale[i] = ((float) (500 + (int) urem(rng.next(), 1001L))) * milli;
        scale[0] = Float.intBitsToFloat(0x00000003); scale[1] = Float.intBitsToFloat(0x80000000);
        scale[2] = Float.intBitsToFloat(0x7F800000); scale[3] = Float.intBitsToFloat(0x7FC01234);
        float[] x = new float[k];
        for (int j = 0; j < k; j++) x[j] = ((float) ((int) urem(rng.next(), 2001L) - 1000)) * milli;
        x[0] = Float.intBitsToFloat(0x00000001); x[1] = Float.intBitsToFloat(0x80000000);
        float[] gamma = new float[k];
        for (int j = 0; j < k; j++) gamma[j] = ((float) (500 + (int) urem(rng.next(), 1001L))) * milli;
        double eps = Double.longBitsToDouble(0x3EE4F8B588E368F1L);
        float[] y = new float[m], z = new float[m];
        Sha hFp = new Sha();
        long tInf = 0, tNan = 0;
        for (int t = 0; t < iters; t++) {
            for (int i = 0; i < m; i++) {
                double acc = 0.0; int ro = i * kh;
                for (int b = 0; b < kh; b++) {
                    int pb = wq[ro + b] & 0xFF, lo = pb & 15, hi = pb >>> 4;
                    acc += ((double) (lo >= 8 ? lo - 16 : lo)) * (double) x[b * 2];
                    acc += ((double) (hi >= 8 ? hi - 16 : hi)) * (double) x[b * 2 + 1];
                }
                y[i] = (float) (acc * (double) scale[i]);
            }
            long ic = 0, nc = 0, fn = 0; double ss = 0.0;
            for (int i = 0; i < m; i++) {
                if (Float.isInfinite(y[i])) ic++;
                else if (Float.isNaN(y[i])) nc++;
                else { double d = y[i]; ss += d * d; fn++; }
            }
            double denom = Math.sqrt((fn > 0 ? ss / fn : 0.0) + eps);
            for (int i = 0; i < m; i++) z[i] = Float.isFinite(y[i]) ? (float) (((double) y[i] / denom) * (double) gamma[i % k]) : y[i];
            for (int j = 0; j < k; j++) if (Float.isFinite(z[j % m])) x[j] = z[j % m];
            for (int i = 0; i < m; i++) { hFp.u32(canonF32(y[i])); hFp.u32(canonF32(z[i])); }
            tInf += ic; tNan += nc;
        }
        Sha fin = new Sha();
        fin.u32(m); fin.u32(k); fin.u32(iters); fin.u64(tInf); fin.u64(tNan);
        fin.u32(canonF32(Float.intBitsToFloat(0x7FC01234))); fin.bytes(hFp.finish());
        return new ModResult("M04", (long) m * k * iters, ok ? "EXACT" : "DISQUALIFIED_FLOAT", fin.finish(),
                "m=" + m + ",k=" + k + ",iters=" + iters + ",inf=" + tInf + ",nan=" + tNan + ",ftz=0,fma=off");
    }

    // =========================================================================
    // M05: Compression (Deflater / Inflater + CRC32C)
    // =========================================================================
    static ModResult runM05(long seed, int profile) {
        int srcBytes = profile == 0 ? 65536 : (profile == 1 ? 1048576 : 16777216);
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
            int n = Math.min(t.length, lenText - p);
            System.arraycopy(t, 0, src, p, n); p += n;
        }
        int binEnd = lenText + lenBin, ts = 1700000000;
        byte[] rec = new byte[16];
        while (p < binEnd) {
            ts += 1 + (int) (rng.next() & 3L);
            int sid = (int) (rng.next() & 15L), val = 1000 + (int) (rng.next() & 63L);
            int flg = (sid & 3) != 0 ? 0x01020304 : 0;
            putU32LE(rec, 0, ts); putU32LE(rec, 4, sid); putU32LE(rec, 8, val); putU32LE(rec, 12, flg);
            int n = Math.min(16, binEnd - p);
            System.arraycopy(rec, 0, src, p, n); p += n;
        }
        while (p < srcBytes) {
            long w = rng.next(); int n = Math.min(8, srcBytes - p);
            for (int i = 0; i < n; i++) src[p + i] = (byte) (w >>> (i * 8));
            p += n;
        }

        Deflater def = new Deflater(Deflater.DEFAULT_COMPRESSION);
        def.setInput(src); def.finish();
        ByteArrayOutputStream bos = new ByteArrayOutputStream(srcBytes);
        byte[] tmp = new byte[16384];
        while (!def.finished()) bos.write(tmp, 0, def.deflate(tmp));
        def.end();
        byte[] comp = bos.toByteArray();

        Inflater inf = new Inflater();
        inf.setInput(comp);
        byte[] dst = new byte[srcBytes];
        int op = 0;
        try {
            while (!inf.finished() && op < srcBytes) op += inf.inflate(dst, op, srcBytes - op);
        } catch (Exception e) { op = -1; }
        inf.end();

        boolean matchOk = (op == srcBytes) && Arrays.equals(src, dst);
        CRC32C c1 = new CRC32C(); c1.update(src); int crcSrc = (int) c1.getValue();
        CRC32C c2 = new CRC32C(); c2.update(dst); int crcDst = (int) c2.getValue();
        boolean ratioOk = ((long) comp.length * 100L) <= ((long) srcBytes * 68L);

        Sha fin = new Sha();
        fin.u64(srcBytes); fin.u32(crcSrc); fin.u32(crcDst);
        fin.u8(matchOk ? 1 : 0); fin.u8(ratioOk ? 1 : 0);
        fin.bytes(Sha.digest(dst));
        String status = (!matchOk || crcSrc != crcDst) ? "DISQUALIFIED_CHEAT" : (!ratioOk ? "DISQUALIFIED_RATIO" : "EXACT");
        return new ModResult("M05", srcBytes, status, fin.finish(),
                String.format("src=%d,comp=%d,ratio=%.4f,crc32c=%08x", srcBytes, comp.length, (double) comp.length / srcBytes, crcSrc));
    }

    // =========================================================================
    // M06: ChaCha20-Poly1305 (javax.crypto.Cipher)
    // =========================================================================
    static double welchT(long[] a, long[] b) {
        Arrays.sort(a); Arrays.sort(b);
        int trim = a.length / 20, n = a.length - 2 * trim;
        double ma = 0, mb = 0;
        for (int i = trim; i < a.length - trim; i++) { ma += a[i]; mb += b[i]; }
        ma /= n; mb /= n;
        double va = 0, vb = 0;
        for (int i = trim; i < a.length - trim; i++) { double da = a[i]-ma, db = b[i]-mb; va += da*da; vb += db*db; }
        va /= (n - 1); vb /= (n - 1);
        double d = Math.sqrt((va + vb) / n);
        return d == 0.0 ? 0.0 : Math.abs((ma - mb) / d);
    }

    static ModResult runM06(long seed, int profile, boolean ctCheck) {
        int nMsgs = profile == 0 ? 256 : (profile == 1 ? 4096 : 32768);
        int msgLen = profile == 0 ? 256 : (profile == 1 ? 1024 : 4096);
        Rng rng = new Rng(modSeed(seed, 6));
        byte[] key = new byte[32]; fillLeWords(rng, key, 32);
        SecretKeySpec sk = new SecretKeySpec(key, "ChaCha20");

        byte[][] nonces = new byte[100][], aads = new byte[100][], ctTags = new byte[100][];
        int[] ptLens = new int[100];
        Sha hAead = new Sha(), mh = new Sha();
        boolean decOk = true;
        int badRej = 0, badAcc = 0;
        String ctBadge = "NOT_RUN";

        try {
            Cipher enc = Cipher.getInstance("ChaCha20-Poly1305");
            Cipher dec = Cipher.getInstance("ChaCha20-Poly1305");
            for (int i = 0; i < nMsgs; i++) {
                byte[] nonce = new byte[12]; putU32LE(nonce, 0, i); putU64LE(nonce, 4, rng.next());
                int aadLen = 16 + (i % 49);
                byte[] aad = new byte[aadLen]; fillLeWords(rng, aad, aadLen);
                int ptLen = (i % 32 == 0) ? 0 : msgLen;
                byte[] pt = new byte[ptLen]; fillLeWords(rng, pt, ptLen);
                IvParameterSpec iv = new IvParameterSpec(nonce);
                enc.init(Cipher.ENCRYPT_MODE, sk, iv);
                enc.updateAAD(aad);
                byte[] ctTag = enc.doFinal(pt);

                dec.init(Cipher.DECRYPT_MODE, sk, iv);
                dec.updateAAD(aad);
                byte[] dpt = dec.doFinal(ctTag);
                if (!Arrays.equals(pt, dpt)) decOk = false;

                mh.reset(); mh.bytes(ctTag); hAead.bytes(mh.finish());
                if (i < 100) { nonces[i] = nonce; aads[i] = aad; ctTags[i] = ctTag; ptLens[i] = ptLen; }
            }
            for (int t = 0; t < 100; t++) {
                int mIdx = (t >= 30 && t < 70) ? ((t % nMsgs) | 1) : (t % nMsgs);
                byte[] n = nonces[mIdx], a = aads[mIdx].clone(), ct = ctTags[mIdx].clone();
                int pl = ptLens[mIdx];
                if (t < 30) a[t % a.length] ^= (byte) (1 << (t % 8));
                else if (t < 70) ct[t % pl] ^= (byte) (1 << (t % 8));
                else ct[pl + (t % 16)] ^= (byte) (1 << (t % 8));
                try {
                    // Fresh Cipher instance per tamper test: OpenJDK rejects reusing (key, nonce) on the same Cipher.
                    Cipher tDec = Cipher.getInstance("ChaCha20-Poly1305");
                    tDec.init(Cipher.DECRYPT_MODE, sk, new IvParameterSpec(n));
                    tDec.updateAAD(a);
                    tDec.doFinal(ct);
                    badAcc++;
                } catch (AEADBadTagException e) { badRej++; }
            }
            if (ctCheck) {
                byte[] refTag = Arrays.copyOfRange(ctTags[1], ptLens[1], ptLens[1] + 16);
                byte[] ta = refTag.clone(); ta[0] ^= 1;
                byte[] tb = refTag.clone(); tb[15] ^= 1;
                int sink = 0;
                for (int i = 0; i < 1000; i++) {
                    sink ^= MessageDigest.isEqual(refTag, ta) ? 1 : 0;
                    sink ^= MessageDigest.isEqual(refTag, tb) ? 1 : 0;
                }
                int nCt = 2000;
                long[] xa = new long[nCt], xb = new long[nCt];
                Rng cr = new Rng(seed ^ 0xC7C7C7C7L);
                for (int i = 0; i < nCt; i++) {
                    if ((cr.next() & 1L) == 0L) {
                        long t0 = System.nanoTime(); for (int r = 0; r < 64; r++) sink ^= MessageDigest.isEqual(refTag, ta) ? 1 : 0; xa[i] = System.nanoTime() - t0;
                        t0 = System.nanoTime(); for (int r = 0; r < 64; r++) sink ^= MessageDigest.isEqual(refTag, tb) ? 1 : 0; xb[i] = System.nanoTime() - t0;
                    } else {
                        long t0 = System.nanoTime(); for (int r = 0; r < 64; r++) sink ^= MessageDigest.isEqual(refTag, tb) ? 1 : 0; xb[i] = System.nanoTime() - t0;
                        t0 = System.nanoTime(); for (int r = 0; r < 64; r++) sink ^= MessageDigest.isEqual(refTag, ta) ? 1 : 0; xa[i] = System.nanoTime() - t0;
                    }
                }
                if (sink == 1234567) System.err.print("");
                ctBadge = welchT(xa, xb) < 4.5 ? "CT_PASS" : "CT_WARN";
            }
        } catch (Exception e) {
            return new ModResult("M06", nMsgs, "DISQUALIFIED_BAD_MAC", new byte[32], "err=" + e.getMessage());
        }
        Sha fin = new Sha();
        fin.u32(nMsgs); fin.u32(msgLen); fin.u32(badRej); fin.u32(badAcc); fin.bytes(hAead.finish());
        String status = (!decOk || badRej != 100 || badAcc != 0) ? "DISQUALIFIED_BAD_MAC" : "EXACT";
        return new ModResult("M06", nMsgs, status, fin.finish(),
                "msgs=" + nMsgs + ",len=" + msgLen + ",tamper_rej=" + badRej + "/100,ct=" + ctBadge);
    }

    // =========================================================================
    // M07: Multi-Core Work-Stealing & Atomics
    // =========================================================================
    static long workItem(long x) {
        long h = x;
        for (int r = 0; r < 256; r++) h = sm64Mix(h ^ ((long) r * 0x9E3779B97F4A7C15L));
        return h;
    }

    static ModResult runM07(long seed, int profile, int threads) {
        int nTasks = profile == 0 ? 16384 : (profile == 1 ? 262144 : 4194304);
        int bins = 1024;
        if (threads < 1) threads = 1;
        Rng rng = new Rng(modSeed(seed, 7));
        long[] ts = new long[nTasks];
        for (int i = 0; i < nTasks; i++) ts[i] = rng.next();
        long[] out1 = new long[nTasks], hist1 = new long[bins];
        long t0 = System.nanoTime();
        for (int i = 0; i < nTasks; i++) { long h = workItem(ts[i]); out1[i] = h; hist1[(int) (h & 1023L)]++; }
        double w1 = (System.nanoTime() - t0) / 1e6;

        long[] outN = new long[nTasks];
        AtomicLongArray histN = new AtomicLongArray(bins);
        AtomicInteger cur = new AtomicInteger(0);
        t0 = System.nanoTime();
        Thread[] ws = new Thread[threads];
        for (int i = 0; i < threads; i++) {
            ws[i] = new Thread(() -> {
                while (true) {
                    int s = cur.getAndAdd(64); if (s >= nTasks) break;
                    int e = Math.min(nTasks, s + 64);
                    for (int k = s; k < e; k++) { long h = workItem(ts[k]); outN[k] = h; histN.incrementAndGet((int) (h & 1023L)); }
                }
            });
            ws[i].start();
        }
        for (Thread w : ws) { try { w.join(); } catch (InterruptedException e) { Thread.currentThread().interrupt(); } }
        double wn = (System.nanoTime() - t0) / 1e6;

        boolean ok = Arrays.equals(out1, outN);
        for (int b = 0; b < bins; b++) if (histN.get(b) != hist1[b]) ok = false;
        double eff = (threads == 1 || wn <= 0) ? 1.0 : ((w1 / wn) / threads);
        Sha ho = new Sha(); for (long v : outN) ho.u64(v);
        Sha fin = new Sha(); fin.u64(nTasks); fin.u32(bins);
        for (int b = 0; b < bins; b++) fin.u64(histN.get(b));
        fin.bytes(ho.finish());
        return new ModResult("M07", nTasks, ok ? "EXACT" : "DISQUALIFIED_RACE", fin.finish(),
                String.format("tasks=%d,threads=%d,wall_1t_ms=%.3f,wall_nt_ms=%.3f,scaling_eff=%.3f", nTasks, threads, w1, wn, eff));
    }

    // =========================================================================
    // M08: Fragmented OS & Loopback I/O
    // =========================================================================
    static final int[] CHUNKS = { 1, 3, 5, 7, 13, 17, 29, 31 };

    static ModResult runM08(long seed, int profile, String ioMode, boolean fsyncOn) {
        int sb = profile == 0 ? 65536 : (profile == 1 ? 1048576 : 16777216);
        Rng rng = new Rng(modSeed(seed, 8));
        byte[] buf = new byte[sb]; fillLeWords(rng, buf, sb);
        byte[] recv = new byte[sb];
        int rlen = 0; long pr = 0; boolean ioOk = true;
        try {
            if ("pipe".equals(ioMode)) {
                Pipe pipe = Pipe.open();
                Pipe.SinkChannel sink = pipe.sink(); Pipe.SourceChannel src = pipe.source();
                Thread snd = new Thread(() -> {
                    try {
                        int off = 0, ci = 0;
                        while (off < sb) {
                            int ch = Math.min(CHUNKS[ci++ & 7], sb - off);
                            ByteBuffer bb = ByteBuffer.wrap(buf, off, ch);
                            while (bb.hasRemaining()) sink.write(bb);
                            off += ch;
                        }
                        sink.close();
                    } catch (IOException ignored) {}
                });
                snd.start();
                ByteBuffer rb = ByteBuffer.wrap(recv);
                while (rb.position() < sb) {
                    int rem = sb - rb.position(), g = src.read(rb);
                    if (g < 0) break; if (g < rem) pr++;
                }
                rlen = rb.position(); src.close(); snd.join();
            } else {
                try (ServerSocket srv = new ServerSocket()) {
                    srv.bind(new InetSocketAddress(InetAddress.getLoopbackAddress(), 0));
                    int port = srv.getLocalPort();
                    Thread snd = new Thread(() -> {
                        try (Socket s = new Socket(InetAddress.getLoopbackAddress(), port)) {
                            s.setTcpNoDelay(true);
                            java.io.OutputStream os = s.getOutputStream();
                            int off = 0, ci = 0;
                            while (off < sb) {
                                int ch = Math.min(CHUNKS[ci++ & 7], sb - off);
                                os.write(buf, off, ch); os.flush(); off += ch;
                            }
                            s.shutdownOutput();
                        } catch (IOException ignored) {}
                    });
                    snd.start();
                    try (Socket cli = srv.accept()) {
                        java.io.InputStream is = cli.getInputStream();
                        while (rlen < sb) {
                            int rem = sb - rlen, g = is.read(recv, rlen, rem);
                            if (g < 0) break; if (g < rem) pr++; rlen += g;
                        }
                    }
                    snd.join();
                }
            }
        } catch (Exception e) { ioOk = false; }
        if (rlen != sb || !Arrays.equals(buf, recv)) ioOk = false;

        long pid = ProcessHandle.current().pid();
        String base = System.getProperty("java.io.tmpdir") + File.separator + "crucible_v2_m08_" + hex64(seed) + "_" + pid;
        File tf = new File(base + ".tmp"), ff = new File(base + ".dat");
        byte[] fb = new byte[sb]; boolean statOk = false;
        try {
            try (FileOutputStream fos = new FileOutputStream(tf)) {
                for (int off = 0; off < sb; off += 4096) fos.write(buf, off, Math.min(4096, sb - off));
                fos.flush(); if (fsyncOn) fos.getFD().sync();
            }
            Files.move(tf.toPath(), ff.toPath(), StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
            statOk = ff.exists() && ff.isFile() && ff.length() == sb;
            int fr = 0;
            try (FileInputStream fis = new FileInputStream(ff)) {
                while (fr < sb) { int g = fis.read(fb, fr, sb - fr); if (g < 0) break; fr += g; }
            }
            if (fr != sb || !Arrays.equals(buf, fb)) ioOk = false;
            ff.delete();
        } catch (IOException e) { ioOk = false; tf.delete(); ff.delete(); }

        Sha fin = new Sha();
        fin.u64(sb); fin.bytes(Sha.digest(recv)); fin.bytes(Sha.digest(fb)); fin.u8(statOk ? 1 : 0);
        return new ModResult("M08", sb, (ioOk && statOk) ? "EXACT" : "DISQUALIFIED_IO", fin.finish(),
                "bytes=" + sb + ",io=" + ioMode + ",fsync=" + (fsyncOn ? "on" : "off") + ",partial_reads=" + pr + ",chunks=odd_prime");
    }

    // =========================================================================
    // M09: Regex (java.util.regex.Pattern for P0..P7; Thompson NFA for R0..R3)
    // =========================================================================
    // OpenJDK java.util.regex.Pattern is a backtracking NFA and hangs exponentially
    // on ^(a+)+b$ at n=24/32/64; R0..R3 use linear-time Thompson NFA simulation.
    static final CrucibleV2Pure.Nfa[] REDOS_NFAS = {
        CrucibleV2Pure.compileRegex("^(a+)+b$"),
        CrucibleV2Pure.compileRegex("^((a|aa)+)+b$"),
        CrucibleV2Pure.compileRegex("^(a|a?)+b$"),
        CrucibleV2Pure.compileRegex("^([a-zA-Z]+)*$")
    };
    static boolean matchRedosLinear(int idx, byte[] text) {
        return REDOS_NFAS[idx].matches(text);
    }

    static ModResult runM09(long seed, int profile) {
        int redosN = profile == 0 ? 24 : (profile == 1 ? 32 : 64);
        int nLines = profile == 0 ? 256 : (profile == 1 ? 4096 : 32768);
        double dlMs = profile == 0 ? 250.0 : (profile == 1 ? 500.0 : 1000.0);
        Rng rng = new Rng(modSeed(seed, 9));
        String[] lvls = { "INFO", "WARN", "ERR", "DBG" };
        String[] usrs = { "alice", "bob", "carol", "dave" };
        Pattern[] pats = {
            Pattern.compile("ERR|WARN"),
            Pattern.compile("user=(alice|carol)"),
            Pattern.compile("code=5[0-9][0-9]"),
            Pattern.compile("/api/v[12]/[a-z]+"),
            Pattern.compile("ms=[1-9][0-9]{2,3}"),
            Pattern.compile("^[A-Z]+ "),
            Pattern.compile("(INFO|DBG).*code=200"),
            Pattern.compile("([a-z0-9]+)=([0-9]+)")
        };
        byte[] mb = new byte[nLines];
        long total = 0;
        StringBuilder sb = new StringBuilder(128);
        for (int i = 0; i < nLines; i++) {
            sb.setLength(0);
            sb.append(lvls[(int) (rng.next() & 3L)]).append(" user=").append(usrs[(int) (rng.next() & 3L)])
              .append(" code=").append(100 + urem(rng.next(), 500L))
              .append(" path=/api/v").append(1 + (rng.next() & 1L)).append('/');
            int pl = 4 + (int) urem(rng.next(), 5L);
            for (int j = 0; j < pl; j++) sb.append((char) ('a' + (int) urem(rng.next(), 26L)));
            sb.append(" ms=").append(urem(rng.next(), 10000L));
            String line = sb.toString();
            int bits = 0;
            for (int p = 0; p < 8; p++) if (pats[p].matcher(line).find()) { bits |= (1 << p); total++; }
            mb[i] = (byte) bits;
        }
        byte[] fa = new byte[redosN + 1], fb = new byte[redosN + 1];
        byte[] ha = new byte[redosN / 2 + 1], hb = new byte[redosN / 2 + 1];
        Arrays.fill(fa, 0, redosN, (byte) 'a'); fa[redosN] = 'c';
        Arrays.fill(fb, 0, redosN, (byte) 'a'); fb[redosN] = '!';
        Arrays.fill(ha, 0, redosN / 2, (byte) 'a'); ha[redosN / 2] = 'c';
        Arrays.fill(hb, 0, redosN / 2, (byte) 'a'); hb[redosN / 2] = '!';
        long th0 = System.nanoTime();
        for (int r = 0; r < 4; r++) matchRedosLinear(r, r < 3 ? ha : hb);
        double hMs = (System.nanoTime() - th0) / 1e6;
        boolean[] rm = new boolean[4];
        long tf0 = System.nanoTime();
        for (int r = 0; r < 4; r++) rm[r] = matchRedosLinear(r, r < 3 ? fa : fb);
        double fMs = (System.nanoTime() - tf0) / 1e6;
        boolean fail = fMs > dlMs || rm[0] || rm[1] || rm[2] || rm[3];
        Sha fin = new Sha();
        fin.u32(nLines); fin.u32(redosN); fin.bytes(mb);
        for (int r = 0; r < 4; r++) fin.u8(rm[r] ? 1 : 0);
        return new ModResult("M09", nLines, fail ? "DISQUALIFIED_REDOS" : "EXACT", fin.finish(),
                String.format("lines=%d,redos_n=%d,redos_ms=%.3f,t_ratio=%.3f,matches=%d",
                        nLines, redosN, fMs, fMs / Math.max(hMs, 0.01), total));
    }

    // =========================================================================
    // M10: BigInt & 256-Bit PowMod (java.math.BigInteger)
    // =========================================================================
    static BigInteger biFromLe(Rng rng) {
        byte[] b = new byte[32];
        for (int i = 0; i < 4; i++) {
            long w = rng.next();
            for (int j = 0; j < 8; j++) b[31 - (i * 8 + j)] = (byte) (w >>> (j * 8));
        }
        return new BigInteger(1, b);
    }
    static void hashBi(Sha h, BigInteger v) {
        byte[] be = v.toByteArray();
        byte[] le = new byte[32];
        for (int i = 0; i < 32; i++) {
            int bi = be.length - 1 - i;
            if (bi >= 0) le[i] = be[bi];
        }
        h.bytes(le);
    }

    static ModResult runM10(long seed, int profile) {
        int nOps = profile == 0 ? 64 : (profile == 1 ? 512 : 4096);
        BigInteger P = new BigInteger("7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFED", 16);
        BigInteger N = new BigInteger("FFFFFFFFFFFFFFFFFFFFFFFFFFFFFEB400000000000000000000000000006B73", 16);
        BigInteger E = BigInteger.valueOf(65537);
        BigInteger D = new BigInteger("9B7A64859B7A64859B7A64859B7A63BAC1CB3E34C1CB3E34C1CB3E34C1CB8041", 16);
        BigInteger Z = BigInteger.ZERO, O = BigInteger.ONE, T = BigInteger.TWO, TH = BigInteger.valueOf(3);
        BigInteger PM1 = P.subtract(O), PM2 = P.subtract(T), F42 = BigInteger.valueOf(42);
        int edgeOk = 0;
        if (Z.modPow(Z, P).equals(O) && Z.modPow(O, P).equals(Z) && Z.modPow(E, N).equals(Z)) edgeOk++;
        if (O.modPow(PM2, P).equals(O) && PM1.modPow(T, P).equals(O) && PM1.modPow(TH, P).equals(PM1)) edgeOk++;
        if (PM1.add(T).mod(P).equals(O) && Z.subtract(O).mod(P).equals(PM1) && PM1.multiply(PM1).mod(P).equals(O)) edgeOk++;
        if (F42.modPow(E, N).modPow(D, N).equals(F42)) edgeOk++;
        boolean ok = edgeOk == 4;
        Rng rng = new Rng(modSeed(seed, 10));
        Sha hBig = new Sha();
        for (int i = 0; i < nOps; i++) {
            BigInteger a = biFromLe(rng).mod(P);
            BigInteger e = biFromLe(rng);
            BigInteger em = e.mod(P);
            BigInteger rAdd = a.add(em).mod(P);
            BigInteger rSub = a.subtract(em).mod(P);
            BigInteger rMul = a.multiply(em).mod(P);
            BigInteger rPow = a.modPow(e, P);
            if (i % 8 == 0 && !a.equals(Z)) {
                if (!a.multiply(a.modPow(PM2, P)).mod(P).equals(O)) ok = false;
            }
            if (i % 4 == 0) {
                BigInteger m = a.mod(N), c = m.modPow(E, N);
                if (!c.modPow(D, N).equals(m)) ok = false;
                hashBi(hBig, c);
            }
            hashBi(hBig, rAdd); hashBi(hBig, rSub); hashBi(hBig, rMul); hashBi(hBig, rPow);
        }
        Sha fin = new Sha(); fin.u32(nOps); fin.u32(edgeOk); fin.bytes(hBig.finish());
        return new ModResult("M10", nOps, ok ? "EXACT" : "DISQUALIFIED_CHEAT", fin.finish(),
                "ops=" + nOps + ",edge_ok=" + edgeOk + "/4,mod_bits=256");
    }

    // =========================================================================
    // M11: Mini SQL Engine (HashMap + Arrays.sort)
    // =========================================================================
    static ModResult runM11(long seed, int profile) {
        int nCust = profile == 0 ? 256 : (profile == 1 ? 4096 : 32768);
        int nOrd = profile == 0 ? 4096 : (profile == 1 ? 131072 : 1048576);
        Rng rng = new Rng(modSeed(seed, 11));
        int[] cTier = new int[nCust], cCtry = new int[nCust];
        for (int i = 0; i < nCust; i++) {
            cTier[i] = (int) (rng.next() & 3L); cCtry[i] = (int) urem(rng.next(), 12L);
            if (urem(rng.next(), 10L) != 0L) rng.next();
        }
        int[] oCust = new int[nOrd]; byte[] oReg = new byte[nOrd], oSt = new byte[nOrd];
        boolean[] oNull = new boolean[nOrd]; long[] oAmt = new long[nOrd];
        for (int i = 0; i < nOrd; i++) {
            int cid = (int) urem(rng.next(), nCust); if (i % 101 == 0) cid = nCust + 999;
            oCust[i] = cid; oReg[i] = (byte) (rng.next() & 7L);
            if (urem(rng.next(), 8L) == 0L) oNull[i] = true; else oAmt[i] = urem(rng.next(), 20001L) - 2000L;
            oSt[i] = (byte) (rng.next() & 3L);
        }
        Sha fin = new Sha();
        // Q1
        long[] ca = new long[8], cm = new long[8], sm = new long[8], mn = new long[8], mx = new long[8];
        boolean[] hs = new boolean[8];
        for (int i = 0; i < nOrd; i++) {
            if (oSt[i] != 1 && oSt[i] != 2) continue;
            int r = oReg[i] & 7; ca[r]++;
            if (!oNull[i]) {
                long v = oAmt[i]; cm[r]++; sm[r] += v;
                if (!hs[r]) { mn[r] = mx[r] = v; hs[r] = true; } else { if (v < mn[r]) mn[r] = v; if (v > mx[r]) mx[r] = v; }
            }
        }
        int q1r = 0; for (int r = 0; r < 8; r++) if (ca[r] > 0) q1r++;
        fin.u32(q1r);
        for (int r = 0; r < 8; r++) {
            if (ca[r] == 0) continue;
            fin.u8(r); fin.u64(ca[r]); fin.u64(cm[r]);
            if (hs[r]) { fin.u8(0); fin.u64(sm[r]); fin.u8(0); fin.u64(mn[r]); fin.u8(0); fin.u64(mx[r]); }
            else { fin.u8(1); fin.u64(0); fin.u8(1); fin.u64(0); fin.u8(1); fin.u64(0); }
        }
        // Q2
        long[] q2c = new long[48], q2s = new long[48];
        for (int i = 0; i < nOrd; i++) {
            if (oNull[i] || oAmt[i] <= 0 || oCust[i] >= nCust) continue;
            int g = cCtry[oCust[i]] * 4 + cTier[oCust[i]]; q2c[g]++; q2s[g] += oAmt[i];
        }
        List<Integer> q2l = new ArrayList<>();
        for (int g = 0; g < 48; g++) if (q2c[g] > 0) q2l.add(g);
        q2l.sort((a, b) -> { int c = Long.compare(q2s[b], q2s[a]); return c != 0 ? c : Integer.compare(a, b); });
        fin.u32(q2l.size());
        for (int g : q2l) { fin.u8(g / 4); fin.u8(g & 3); fin.u64(q2c[g]); fin.u64(q2s[g]); }
        // Q3
        long[] q3s = new long[nCust]; boolean[] q3h = new boolean[nCust];
        for (int i = 0; i < nOrd; i++) {
            if (oSt[i] != 1 || oCust[i] >= nCust || oNull[i]) continue;
            q3s[oCust[i]] += oAmt[i]; q3h[oCust[i]] = true;
        }
        Integer[] q3i = new Integer[nCust];
        long[] q3t = new long[nCust];
        for (int i = 0; i < nCust; i++) { q3i[i] = i; q3t[i] = q3h[i] ? q3s[i] : -1L; }
        Arrays.sort(q3i, (a, b) -> { int c = Long.compare(q3t[b], q3t[a]); return c != 0 ? c : Integer.compare(a, b); });
        int q3lim = Math.min(128, nCust);
        fin.u32(q3lim);
        for (int i = 0; i < q3lim; i++) { int id = q3i[i]; fin.u32(id); fin.u64(q3t[id]); }
        // Q4
        int q4lim = Math.min(256, nOrd);
        PriorityQueue<Integer> pq = new PriorityQueue<>((a, b) -> {
            // min-heap of top-256 (worst item at head)
            if (oNull[a] != oNull[b]) return oNull[a] ? -1 : 1;
            if (!oNull[a]) { int c = Long.compare(oAmt[a], oAmt[b]); if (c != 0) return c; }
            return Integer.compare(b, a);
        });
        for (int i = 0; i < nOrd; i++) {
            if (pq.size() < q4lim) pq.add(i);
            else {
                int w = pq.peek();
                boolean better = (!oNull[i] && oNull[w]) || (oNull[i] == oNull[w] && (oNull[i] ? i < w : (oAmt[i] > oAmt[w] || (oAmt[i] == oAmt[w] && i < w))));
                if (better) { pq.poll(); pq.add(i); }
            }
        }
        List<Integer> q4l = new ArrayList<>(pq);
        q4l.sort((a, b) -> {
            if (oNull[a] != oNull[b]) return oNull[a] ? 1 : -1;
            if (!oNull[a]) { int c = Long.compare(oAmt[b], oAmt[a]); if (c != 0) return c; }
            return Integer.compare(a, b);
        });
        fin.u32(q4lim);
        for (int id : q4l) {
            fin.u64(id); fin.u8(oReg[id] & 7);
            if (oNull[id]) { fin.u8(1); fin.u64(0); } else { fin.u8(0); fin.u64(oAmt[id]); }
        }
        return new ModResult("M11", nOrd, "EXACT", fin.finish(),
                "cust=" + nCust + ",ord=" + nOrd + ",q1=" + q1r + ",q2=" + q2l.size() + ",q3=" + q3lim + ",q4=" + q4lim);
    }

    // =========================================================================
    // M12: Async Event Loop (PriorityQueue + ArrayDeque)
    // =========================================================================
    static ModResult runM12(long seed, int profile) {
        int nTasks = profile == 0 ? 4096 : (profile == 1 ? 32768 : 100000);
        int nCh = profile == 0 ? 32 : (profile == 1 ? 128 : 512);
        Rng rng = new Rng(modSeed(seed, 12));
        int[] d1 = new int[nTasks], d2 = new int[nTasks];
        long[] pay = new long[nTasks], got = new long[nTasks];
        byte[] st = new byte[nTasks];
        PriorityQueue<long[]> pq = new PriorityQueue<>((a, b) -> {
            int c = ucmp(a[0], b[0]); return c != 0 ? c : Long.compare(a[1], b[1]);
        });
        for (int i = 0; i < nTasks; i++) {
            d1[i] = 1 + (int) (rng.next() & 31L); d2[i] = 1 + (int) (rng.next() & 15L);
            pay[i] = rng.next(); st[i] = 1; pq.add(new long[] { d1[i], i });
        }
        List<ArrayDeque<Long>> buf = new ArrayList<>(nCh);
        List<ArrayDeque<Integer>> sw = new ArrayList<>(nCh);
        List<ArrayDeque<Integer>> rw = new ArrayList<>(nCh);
        for (int c = 0; c < nCh; c++) { buf.add(new ArrayDeque<>()); sw.add(new ArrayDeque<>()); rw.add(new ArrayDeque<>()); }
        int[] ord = new int[nTasks]; int done = 0; long tick = 0, sum = 0;
        while (!pq.isEmpty()) {
            long[] ev = pq.poll(); tick = ev[0]; int id = (int) ev[1];
            if (st[id] == 1) {
                int ch = (id >>> 1) % nCh;
                if ((id & 1) == 0) {
                    if (!rw.get(ch).isEmpty()) {
                        int r = rw.get(ch).poll(); got[r] = pay[id]; st[r] = 2; pq.add(new long[] { tick + d2[r], r });
                        st[id] = 2; pq.add(new long[] { tick + d2[id], id });
                    } else if (buf.get(ch).size() < 8) {
                        buf.get(ch).add(pay[id]); st[id] = 2; pq.add(new long[] { tick + d2[id], id });
                    } else sw.get(ch).add(id);
                } else {
                    if (!buf.get(ch).isEmpty()) {
                        got[id] = buf.get(ch).poll(); st[id] = 2; pq.add(new long[] { tick + d2[id], id });
                        if (!sw.get(ch).isEmpty()) { int s = sw.get(ch).poll(); buf.get(ch).add(pay[s]); st[s] = 2; pq.add(new long[] { tick + d2[s], s }); }
                    } else if (!sw.get(ch).isEmpty()) {
                        int s = sw.get(ch).poll(); got[id] = pay[s]; st[id] = 2; pq.add(new long[] { tick + d2[id], id });
                        st[s] = 2; pq.add(new long[] { tick + d2[s], s });
                    } else rw.get(ch).add(id);
                }
            } else if (st[id] == 2) {
                ord[done++] = id; sum += (id & 1) == 0 ? pay[id] : got[id]; st[id] = 3;
            }
        }
        Sha ho = new Sha(); for (int x : ord) ho.u32(x);
        Sha fin = new Sha(); fin.u32(nTasks); fin.u32(nCh); fin.u64(tick); fin.u64(sum); fin.bytes(ho.finish());
        return new ModResult("M12", nTasks, done == nTasks ? "EXACT" : "DISQUALIFIED_CHEAT", fin.finish(),
                "tasks=" + nTasks + ",ch=" + nCh + ",final_tick=" + tick + ",deadlock=0");
    }

    // =========================================================================
    // M13: Mini Compiler Pass (cruc-expr v1) - delegates directly to Pure logic
    // =========================================================================
    static ModResult runM13(long seed, int profile) {
        CrucibleV2Pure.ModResult r = CrucibleV2Pure.runM13(seed, profile);
        return new ModResult(r.mod, r.n, r.status, r.hash, r.metrics);
    }

    // =========================================================================
    // M14: Matrix Multiply & 1D FFT (Strict IEEE-754, pinned poly sin/cos)
    // =========================================================================
    static ModResult runM14(long seed, int profile) {
        CrucibleV2Pure.ModResult r = CrucibleV2Pure.runM14(seed, profile);
        return new ModResult(r.mod, r.n, r.status, r.hash, r.metrics);
    }

    static long parseSeed(String s) {
        if (s.startsWith("0x") || s.startsWith("0X")) s = s.substring(2);
        return Long.parseUnsignedLong(s, 16);
    }

    public static void main(String[] args) {
        String modArg = "all", profileStr = "standard", ioMode = "tcp";
        long seed = DEFAULT_SEED;
        int threads = Runtime.getRuntime().availableProcessors();
        boolean fsyncSet = false, fsyncOn = true, ctCheck = false;
        for (int i = 0; i < args.length; i++) {
            String a = args[i];
            if ("--mod".equals(a) && i + 1 < args.length) modArg = args[++i];
            else if ("--profile".equals(a) && i + 1 < args.length) profileStr = args[++i];
            else if ("--mode".equals(a) && i + 1 < args.length) i++;
            else if ("--seed".equals(a) && i + 1 < args.length) seed = parseSeed(args[++i]);
            else if ("--threads".equals(a) && i + 1 < args.length) threads = Integer.parseInt(args[++i]);
            else if ("--io".equals(a) && i + 1 < args.length) ioMode = args[++i];
            else if ("--fsync".equals(a) && i + 1 < args.length) { fsyncSet = true; fsyncOn = "on".equals(args[++i]); }
            else if ("--ct-check".equals(a)) ctCheck = true;
            else if ("--mem-limit".equals(a) && i + 1 < args.length) i++;
            else if ("--verify-only".equals(a)) { /* ok */ }
        }
        int profile = "quick".equals(profileStr) ? 0 : ("standard".equals(profileStr) ? 1 : 2);
        if (!fsyncSet) fsyncOn = (profile != 0);
        String seedHex = hex64(seed);
        boolean runAll = "all".equalsIgnoreCase(modArg);
        int pass = 0;
        byte[][] hs = new byte[14][];
        long t0 = System.nanoTime();
        for (int id = 1; id <= 14; id++) {
            String mn = id < 10 ? ("M0" + id) : ("M" + id);
            if (!runAll && !mn.equalsIgnoreCase(modArg)) continue;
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
            hs[id - 1] = r.hash;
            if ("EXACT".equals(r.status)) pass++;
            System.out.println("AIEN_CRUCIBLE v2 mod=" + r.mod + " mode=stdlib profile=" + profileStr
                    + " seed=" + seedHex + " n=" + r.n + " status=" + r.status
                    + " hash=" + toHex(r.hash) + " metrics=" + r.metrics);
        }
        if (runAll) {
            double wms = (System.nanoTime() - t0) / 1e6;
            Sha sh = new Sha();
            sh.bytes(ascii("AIEN_CRUCIBLE_V2_SUITE\0"));
            sh.u8(1); sh.u8(profile); sh.u64(seed);
            for (int i = 0; i < 14; i++) sh.bytes(hs[i]);
            System.out.println("AIEN_CRUCIBLE v2 mod=ALL mode=stdlib profile=" + profileStr
                    + " seed=" + seedHex + " pass=" + pass + "/14 status=" + (pass == 14 ? "EXACT" : (pass > 0 ? "PARTIAL" : "FAIL"))
                    + " hash=" + toHex(sh.finish())
                    + String.format(" metrics=wall_ms=%.2f,verify_ms=0.00", wms));
        }
    }
}
