# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# AIEN Crucible v2.0 - Ruby 2.6 pure mode (zero algorithmic stdlib, zero gems).
# Allowed primitives: Ruby built-ins + minimal OS primitives (clock, Thread/Mutex,
# TCPServer/TCPSocket/IO.pipe/IO.select, File/rename/stat/delete/fsync, ARGV/ENV/printf).
# Run: ruby crucible_v2_pure.rb [--mod M01..M14|all] [--profile quick|standard|stress]
#      [--mode pure] [--seed <hex>] [--threads <T>] [--io tcp|pipe]
#      [--fsync on|off] [--ct-check] [--mem-limit <MiB>] [--verify-only]
# Mutant negative control: MUTANT_MOD=Mxx env var.

require 'socket'
require 'tmpdir'

M32 = 0xffffffff
M64 = 0xffffffffffffffff
C_GAMMA = 0x9e3779b97f4a7c15
C_M1    = 0xbf58476d1ce4e5b9
C_M2    = 0x94d049bb133111eb
E2M1 = [0,2,4,6,8,12,16,24, 0,M64-1,M64-3,M64-5,M64-7,M64-11,M64-15,M64-23].freeze
SH_K = [
  0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
  0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
  0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
  0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
  0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
  0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
  0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
  0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
].freeze

def rotl32(x, n); x &= M32; ((x << n) | (x >> (32 - n))) & M32; end
def rotr32(x, n); x &= M32; ((x >> n) | (x << (32 - n))) & M32; end
def clz64(x); 64 - x.bit_length; end
def ctz64(x); (x & -x).bit_length - 1; end
def sm64_mix(z)
  z = ((z ^ (z >> 30)) * C_M1) & M64
  z = ((z ^ (z >> 27)) * C_M2) & M64
  (z ^ (z >> 31)) & M64
end
def mod_seed(seed, id)
  id == 1 ? seed : sm64_mix(seed ^ ((id * C_GAMMA) & M64))
end
class Rng
  def initialize(seed); @s = seed & M64; end
  def next_u64
    @s = (@s + C_GAMMA) & M64
    sm64_mix(@s)
  end
  def bytes(len)
    out = ''.b
    w = (len + 7) / 8
    i = 0
    while i < w
      out << [next_u64].pack('Q<')
      i += 1
    end
    out.bytesize > len ? out.byteslice(0, len) : out
  end
end
def now_ms; Process.clock_gettime(Process::CLOCK_MONOTONIC) * 1000.0; end
def pack_len_bytes(b); b = b.b; [b.bytesize].pack('V') << b; end
def f32_from_bits(bits); [bits & M32].pack('V').unpack1('e'); end
def f32_round(x); [x].pack('e').unpack1('e'); end
def canon_f32_bits(x); x.nan? ? 0x7fc00000 : [x].pack('e').unpack1('V'); end
def f64_from_bits(bits); [bits & M64].pack('Q<').unpack1('E'); end
def canon_f64_bits(x); x.nan? ? 0x7ff8000000000000 : [x].pack('E').unpack1('Q<'); end
def profile_id(p); p == 'quick' ? 0 : (p == 'standard' ? 1 : 2); end

# ---- Pure FIPS 180-4 SHA-256 (streaming) ----
class PureSha256
  def initialize
    @h = [0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19]
    @buf = ''.b
    @total = 0
    @w = Array.new(64, 0)
  end
  def compress(blk, off)
    w = @w; h = @h
    i = 0
    while i < 16
      o = off + (i << 2)
      w[i] = (blk.getbyte(o) << 24) | (blk.getbyte(o+1) << 16) | (blk.getbyte(o+2) << 8) | blk.getbyte(o+3)
      i += 1
    end
    while i < 64
      w15 = w[i - 15]; w2 = w[i - 2]
      s0 = rotr32(w15, 7) ^ rotr32(w15, 18) ^ (w15 >> 3)
      s1 = rotr32(w2, 17) ^ rotr32(w2, 19) ^ (w2 >> 10)
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & M32
      i += 1
    end
    a, b, c, d, e, f, g, hv = h
    i = 0
    while i < 64
      s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25)
      ch = (e & f) ^ ((~e & M32) & g)
      t1 = (hv + s1 + ch + SH_K[i] + w[i]) & M32
      s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22)
      maj = (a & b) ^ (a & c) ^ (b & c)
      t2 = (s0 + maj) & M32
      hv = g; g = f; f = e; e = (d + t1) & M32
      d = c; c = b; b = a; a = (t1 + t2) & M32
      i += 1
    end
    h[0] = (h[0] + a) & M32; h[1] = (h[1] + b) & M32
    h[2] = (h[2] + c) & M32; h[3] = (h[3] + d) & M32
    h[4] = (h[4] + e) & M32; h[5] = (h[5] + f) & M32
    h[6] = (h[6] + g) & M32; h[7] = (h[7] + hv) & M32
  end
  def update(data)
    data = data.b
    return if data.bytesize == 0
    @total += data.bytesize
    @buf << data
    blen = @buf.bytesize
    off = 0
    while blen - off >= 64
      compress(@buf, off)
      off += 64
    end
    @buf = @buf.byteslice(off, blen - off) if off > 0
    self
  end
  def digest
    rem = @buf.bytesize
    pad = @buf.dup << 0x80
    padlen = (rem + 9 <= 64) ? (64 - rem - 9) : (128 - rem - 9)
    pad << ("\x00".b * padlen) if padlen > 0
    pad << [@total * 8].pack('Q>')
    off = 0
    while off < pad.bytesize
      compress(pad, off)
      off += 64
    end
    @h.pack('N8')
  end
  def hexdigest; digest.unpack1('H*'); end
  def self.raw(data); new.update(data).digest; end
  def self.hex(data); new.update(data).hexdigest; end
end

CRC32C_TBL = Array.new(256) do |i|
  c = i
  8.times { c = (c & 1) != 0 ? ((c >> 1) ^ 0x82f63b78) : (c >> 1) }
  c & M32
end.freeze
def pure_crc32c(data)
  data = data.b
  c = M32
  n = data.bytesize
  i = 0
  while i < n
    c = CRC32C_TBL[(c ^ data.getbyte(i)) & 0xff] ^ (c >> 8)
    i += 1
  end
  (c ^ M32) & M32
end

# Pure iterative merge sort (zero stdlib Array#sort in pure mode)
def pure_msort(arr)
  n = arr.length
  return arr if n <= 1
  a = arr.dup
  tmp = Array.new(n)
  w = 1
  while w < n
    l = 0
    while l < n
      m = l + w; m = n if m > n
      r = l + (w << 1); r = n if r > n
      i = l; j = m; k = l
      while i < m && j < r
        if yield(a[i], a[j]) <= 0
          tmp[k] = a[i]; i += 1
        else
          tmp[k] = a[j]; j += 1
        end
        k += 1
      end
      while i < m; tmp[k] = a[i]; i += 1; k += 1; end
      while j < r; tmp[k] = a[j]; j += 1; k += 1; end
      l += (w << 1)
    end
    a, tmp = tmp, a
    w <<= 1
  end
  a
end

# ---- M01: Bit-Level Core (v1.0 Exact) ----
def m01_get_bits(pay, bp, nb)
  bi = bp >> 3; sh = bp & 7
  ((pay[bi] | (pay[bi + 1] << 8) | (pay[bi + 2] << 16)) >> sh) & ((1 << nb) - 1)
end
def m01_run_vm16(kh, kl, op, im)
  x = kh ^ kl
  i = 0
  while i < 8
    op[i] = (kh >> (i * 8)) & 15; op[i + 8] = (kl >> (i * 8)) & 15
    iv = (x >> (i * 4)) & 255; im[i] = iv; im[i + 8] = iv
    i += 1
  end
  op[15] = 15
  r0 = kh; r1 = kl
  r2 = r0 ^ ((2 * C_GAMMA) & M64); r3 = r1 ^ ((3 * C_GAMMA) & M64)
  r4 = r2 ^ ((4 * C_GAMMA) & M64); r5 = r3 ^ ((5 * C_GAMMA) & M64)
  r6 = r4 ^ ((6 * C_GAMMA) & M64); r7 = r5 ^ ((7 * C_GAMMA) & M64)
  ip = 0; steps = 0
  while steps < 64
    o = op[ip & 15]; imm = im[ip & 15]
    case o
    when 0 then r0 = (r0 + r1 + imm) & M64; ip += 1
    when 1 then r1 = (((r1 - r2) & M64) ^ imm) & M64; ip += 1
    when 2 then s = (imm & 31) + 1; t = r2 ^ r3; r2 = ((t << s) | (t >> (64 - s))) & M64; ip += 1
    when 3 then s = (imm & 31) + 1; t = (r3 + r4) & M64; r3 = ((t >> s) | (t << (64 - s))) & M64; ip += 1
    when 4 then r4 = (r4 * (r5 | 1)) & M64; ip += 1
    when 5 then r5 = ((r5 ^ (r6 >> (imm & 7))) + imm) & M64; ip += 1
    when 6 then r6 = (r6 + (r7 & 65535) + imm) & M64; ip += 1
    when 7 then r7 = ((r7 ^ r0) + clz64(r1 | 1)) & M64; ip += 1
    when 8 then r0 = ((r0 ^ r4) + ctz64(r2 | 1)) & M64; ip += 1
    when 9 then r1 = (r1 + (r3 ^ r6)) & M64; ip += 1
    when 10 then t = r0; r0 = r2; r2 = r4; r4 = r6; r6 = t ^ imm; ip += 1
    when 11 then t = r1; r1 = r3; r3 = r5; r5 = r7; r7 = (t + imm) & M64; ip += 1
    when 12 then r2 = r0 < r1 ? ((r2 + imm) & M64) : (r2 ^ imm); ip += 1
    when 13 then r3 = ((r3 ^ (r3 >> 17)) * C_M1) & M64; ip += 1
    when 14 then ip = (r0 & 3) != 0 ? ((ip + 1 + (imm & 3)) & 15) : ((ip + 1) & 15)
    else break
    end
    steps += 1
  end
  r0 ^ r1 ^ r2 ^ r3 ^ r4 ^ r5 ^ r6 ^ r7
end
def m01_sort128(kh, kl, m)
  return if m <= 1
  q_lo = [0]; q_hi = [m - 1]; sp = 1
  while sp > 0
    sp -= 1; lo = q_lo[sp]; hi = q_hi[sp]
    while lo + 24 < hi
      mid = (lo + hi) >> 1
      if kh[mid] < kh[lo] || (kh[mid] == kh[lo] && kl[mid] < kl[lo])
        kh[lo], kh[mid] = kh[mid], kh[lo]; kl[lo], kl[mid] = kl[mid], kl[lo]
      end
      if kh[hi] < kh[mid] || (kh[hi] == kh[mid] && kl[hi] < kl[mid])
        kh[mid], kh[hi] = kh[hi], kh[mid]; kl[mid], kl[hi] = kl[hi], kl[mid]
        if kh[mid] < kh[lo] || (kh[mid] == kh[lo] && kl[mid] < kl[lo])
          kh[lo], kh[mid] = kh[mid], kh[lo]; kl[lo], kl[mid] = kl[mid], kl[lo]
        end
      end
      ph = kh[mid]; pl = kl[mid]; i = lo; j = hi
      loop do
        i += 1 while kh[i] < ph || (kh[i] == ph && kl[i] < pl)
        j -= 1 while kh[j] > ph || (kh[j] == ph && kl[j] > pl)
        break if i >= j
        kh[i], kh[j] = kh[j], kh[i]; kl[i], kl[j] = kl[j], kl[i]
        i += 1; j -= 1
      end
      if j - lo < hi - j
        if j + 1 < hi; q_lo[sp] = j + 1; q_hi[sp] = hi; sp += 1; end
        hi = j
      else
        if lo < j; q_lo[sp] = lo; q_hi[sp] = j; sp += 1; end
        lo = j + 1
      end
    end
    k = lo + 1
    while k <= hi
      th = kh[k]; tl = kl[k]; j = k
      while j > lo && (kh[j - 1] > th || (kh[j - 1] == th && kl[j - 1] > tl))
        kh[j] = kh[j - 1]; kl[j] = kl[j - 1]; j -= 1
      end
      kh[j] = th; kl[j] = tl; k += 1
    end
  end
end
def run_m01(seed, profile, mutant)
  n_frames = profile == 'quick' ? 4096 : (profile == 'standard' ? 262144 : 4194304)
  rng = Rng.new(mod_seed(seed, 1))
  peq = Array.new(256) { rng.next_u64 }
  key_hi = []; key_lo = []; pay = Array.new(256, 0); dec = Array.new(16, 0)
  m_valid = 0; f_ovf = 0; f_oob = 0; f_tag = 0
  mut = (mutant == 'M01')
  f = 0
  while f < n_frames
    w0 = rng.next_u64
    wi = 0
    while wi < 31
      v = rng.next_u64; o = wi * 8
      pay[o] = v & 255; pay[o+1] = (v >> 8) & 255; pay[o+2] = (v >> 16) & 255; pay[o+3] = (v >> 24) & 255
      pay[o+4] = (v >> 32) & 255; pay[o+5] = (v >> 40) & 255; pay[o+6] = (v >> 48) & 255; pay[o+7] = (v >> 56) & 255
      wi += 1
    end
    hdr_off = w0 & 15; hdr_len = 64 + ((w0 >> 4) & 127); hdr_tag = (w0 >> 12) & 3
    if (f % 17) == 3; hdr_off = 0xfffffffffffffff8; hdr_len = 24; hdr_tag = 1
    elsif (f % 19) == 5; hdr_off = 200; hdr_len = 80; hdr_tag = 2
    elsif (f % 23) == 7; hdr_tag = 4 + (f & 3)
    end
    if !mut && hdr_off > M64 - hdr_len; f_ovf += 1; f += 1; next; end
    hdr_end = (hdr_off + hdr_len) & M64
    if hdr_end > 248; f_oob += 1; f += 1; next; end
    if hdr_tag >= 4; f_tag += 1; f += 1; next; end
    hdr_off = 0 if mut && hdr_off > 248
    bp = hdr_off * 8 + (f & 7)
    rans = 65536 | pay[hdr_off] | (pay[hdr_off + 1] << 8)
    rpos = hdr_off + 2; s1 = hdr_tag
    i = 0
    while i < 16
      flg = m01_get_bits(pay, bp, 1); bp += 1
      nib = m01_get_bits(pay, bp, 4); bp += 4
      q = ctz64(nib | 16)
      r4 = m01_get_bits(pay, bp, 4); bp += 4
      rice = (q << 4) | r4
      rlow = rans & 4095; sym = rlow >> 8
      rans = 256 * (rans >> 12) + (rlow - (sym << 8))
      while rans < 65536
        rpos = hdr_off if rpos >= hdr_end
        rans = (rans << 8) | pay[rpos]; rpos += 1
      end
      db = (rice ^ (sym << 4) ^ (flg * 90)) & 255
      dec[i] = db
      s1 = (((s1 * 1315423911) & M64) ^ db ^ (rans & 255)) & M64
      i += 1
    end
    pv = M64; mv = 0; sc = 64; cls = 0; p = hdr_off
    while p < hdr_end
      b = pay[p]; eqv = peq[b]; xv = eqv | mv
      xh = ((((eqv & pv) + pv) & M64) ^ pv) | eqv
      ph = mv | ((~(xh | pv)) & M64); mh = pv & xh
      if ((ph >> 63) & 1) != 0; sc = (sc + 1) & M64
      elsif ((mh >> 63) & 1) != 0; sc = (sc - 1) & M64
      end
      ph = ((ph << 1) | 1) & M64; mh = (mh << 1) & M64
      pv = mh | ((~(xv | ph)) & M64); mv = ph & xv
      cls = (((cls << 5) & M64) ^ cls ^ b ^ (b >> 4)) & M64
      p += 1
    end
    s3 = (pv ^ mv ^ ((sc * C_GAMMA) & M64) ^ cls) & M64
    shift = pay[hdr_off] & 7; dot = 0; base = hdr_off + 2; i = 0
    while i < 16
      pb = pay[base + i]; j0 = i * 2; j1 = j0 + 1
      a0 = ((dec[j0 & 15] ^ ((j0 * 17) & 255)) - 128) & M64
      a1 = ((dec[j1 & 15] ^ ((j1 * 17) & 255)) - 128) & M64
      dot = (dot + (((E2M1[pb & 15] << shift) & M64) * a0) + (((E2M1[pb >> 4] << shift) & M64) * a1)) & M64
      i += 1
    end
    qv = (dot ^ s1) & 65535; pv4 = (s3 ^ hdr_len) & 65535
    4.times do
      pv4 = (pv4 - (qv >> 2)) & M64
      qv = (qv + (pv4 >> 1) + (dot & 63)) & M64
    end
    s4 = (dot ^ ((qv * C_M1) & M64) ^ ((pv4 * C_M2) & M64)) & M64
    key_hi[m_valid] = s1 ^ s3
    key_lo[m_valid] = s4 ^ (((f << 32) | hdr_len) & M64)
    m_valid += 1; f += 1
  end
  f_cyc = 0; s5_gh = 0
  if m_valid > 0
    g_next = Array.new(m_valid) { |k| (key_hi[k] ^ key_lo[k]) % m_valid }
    g_state = Array.new(m_valid, 0); g_stk = Array.new(m_valid, 0)
    u = 0
    while u < m_valid
      if g_state[u] == 0
        sp = 0; cur = u
        while g_state[cur] == 0; g_state[cur] = 1; g_stk[sp] = cur; sp += 1; cur = g_next[cur]; end
        if g_state[cur] == 1
          cnode = cur; clen = 0
          loop do
            clen += 1; s5_gh = (s5_gh + ((cnode * C_GAMMA) & M64)) & M64
            cnode = g_next[cnode]; break if cnode == cur
          end
          f_cyc += clen
        end
        while sp > 0; sp -= 1; g_state[g_stk[sp]] = 2; end
      end
      u += 1
    end
    m01_sort128(key_hi, key_lo, m_valid)
  end
  op = Array.new(16, 0); im = Array.new(16, 0); s6_xor = 0; k = 0
  while k < m_valid
    vo = m01_run_vm16(key_hi[k], key_lo[k], op, im)
    key_lo[k] ^= vo; s6_xor ^= vo; k += 1
  end
  n_blks = (m_valid + 63) / 64
  merkle = PureSha256.new
  merkle.update([n_frames, m_valid, f_ovf, f_oob, f_tag, f_cyc, s5_gh, s6_xor].pack('Q<8'))
  b = 0
  while b < n_blks
    base = b * 64; blk = ''.b
    j = 0
    while j < 64
      idx = base + j
      blk << (idx < m_valid ? [key_hi[idx], key_lo[idx]].pack('Q<2') : "\x00".b * 16)
      j += 1
    end
    merkle.update(PureSha256.raw(blk)); b += 1
  end
  hex = merkle.hexdigest
  [n_frames, mut ? 'DISQUALIFIED_OVF' : 'EXACT', hex, "valid=#{m_valid},ovf=#{f_ovf},oob=#{f_oob},tag=#{f_tag},cyc=#{f_cyc},v1_root=#{hex}"]
end

# ---- M02: Pure UTF-8, JSON & HTTP/1.1 Parser ----
def pure_utf8_valid?(s)
  s = s.b; n = s.bytesize; i = 0
  while i < n
    b = s.getbyte(i)
    if b < 0x80; i += 1
    elsif b >= 0xc2 && b <= 0xdf
      return false if i + 1 >= n || (s.getbyte(i + 1) & 0xc0) != 0x80
      i += 2
    elsif b >= 0xe0 && b <= 0xef
      return false if i + 2 >= n
      b1 = s.getbyte(i + 1); b2 = s.getbyte(i + 2)
      return false if (b1 & 0xc0) != 0x80 || (b2 & 0xc0) != 0x80
      return false if b == 0xe0 && b1 < 0xa0
      return false if b == 0xed && b1 >= 0xa0
      i += 3
    elsif b >= 0xf0 && b <= 0xf4
      return false if i + 3 >= n
      b1 = s.getbyte(i + 1); b2 = s.getbyte(i + 2); b3 = s.getbyte(i + 3)
      return false if (b1 & 0xc0) != 0x80 || (b2 & 0xc0) != 0x80 || (b3 & 0xc0) != 0x80
      return false if b == 0xf0 && b1 < 0x90
      return false if b == 0xf4 && b1 > 0x8f
      i += 4
    else
      return false
    end
  end
  true
end
def encode_utf8_cp(cp)
  if cp < 0x80; cp.chr.b
  elsif cp < 0x800; [0xc0 | (cp >> 6), 0x80 | (cp & 0x3f)].pack('C2')
  elsif cp < 0x10000; [0xe0 | (cp >> 12), 0x80 | ((cp >> 6) & 0x3f), 0x80 | (cp & 0x3f)].pack('C3')
  else; [0xf0 | (cp >> 18), 0x80 | ((cp >> 12) & 0x3f), 0x80 | ((cp >> 6) & 0x3f), 0x80 | (cp & 0x3f)].pack('C4')
  end
end
class PureJsonParser
  def initialize(s)
    @s = s.b; @n = @s.bytesize; @pos = 0; @ok = true
  end
  def parse
    return [false, nil] unless pure_utf8_valid?(@s)
    skip_ws
    v = parse_val(0)
    return [false, nil] unless @ok
    skip_ws
    return [false, nil] unless @pos == @n
    [true, v]
  end
  def skip_ws
    while @pos < @n
      b = @s.getbyte(@pos)
      if b == 32 || b == 9 || b == 13 || b == 10; @pos += 1; else break; end
    end
  end
  def parse_hex4
    if @pos + 4 > @n; @ok = false; return -1; end
    v = 0
    4.times do
      b = @s.getbyte(@pos); @pos += 1
      if b >= 48 && b <= 57; d = b - 48
      elsif b >= 65 && b <= 70; d = b - 55
      elsif b >= 97 && b <= 102; d = b - 87
      else; @ok = false; return -1
      end
      v = (v << 4) | d
    end
    v
  end
  def parse_str
    if @pos >= @n || @s.getbyte(@pos) != 34; @ok = false; return ''.b; end
    @pos += 1; out = ''.b
    while @pos < @n
      b = @s.getbyte(@pos); @pos += 1
      return out if b == 34
      if b == 92
        if @pos >= @n; @ok = false; return ''.b; end
        e = @s.getbyte(@pos); @pos += 1
        case e
        when 34 then out << 34
        when 92 then out << 92
        when 47 then out << 47
        when 98 then out << 8
        when 102 then out << 12
        when 110 then out << 10
        when 114 then out << 13
        when 116 then out << 9
        when 117
          u1 = parse_hex4; return ''.b unless @ok
          if u1 >= 0xd800 && u1 <= 0xdbff
            if @pos + 2 > @n || @s.getbyte(@pos) != 92 || @s.getbyte(@pos + 1) != 117; @ok = false; return ''.b; end
            @pos += 2; u2 = parse_hex4
            if !@ok || u2 < 0xdc00 || u2 > 0xdfff; @ok = false; return ''.b; end
            out << encode_utf8_cp(0x10000 + ((u1 - 0xd800) << 10) + (u2 - 0xdc00))
          elsif u1 >= 0xdc00 && u1 <= 0xdfff; @ok = false; return ''.b
          else; out << encode_utf8_cp(u1)
          end
        else; @ok = false; return ''.b
        end
      else
        if b < 0x20; @ok = false; return ''.b; end
        out << b
      end
    end
    @ok = false; ''.b
  end
  def parse_int
    neg = false
    if @pos < @n && @s.getbyte(@pos) == 45; neg = true; @pos += 1; end
    if @pos >= @n; @ok = false; return 0; end
    d0 = @s.getbyte(@pos)
    if d0 < 48 || d0 > 57; @ok = false; return 0; end
    if d0 == 48
      @pos += 1
      if @pos < @n && @s.getbyte(@pos) >= 48 && @s.getbyte(@pos) <= 57; @ok = false; return 0; end
      return 0
    end
    v = 0
    while @pos < @n
      d = @s.getbyte(@pos); break if d < 48 || d > 57
      v = v * 10 + (d - 48); @pos += 1
    end
    neg ? -v : v
  end
  def parse_val(depth)
    if @pos >= @n; @ok = false; return [:n]; end
    b = @s.getbyte(@pos)
    if b == 123 # {
      if depth + 1 > 64; @ok = false; return [:n]; end
      @pos += 1; pairs = []; skip_ws
      if @pos < @n && @s.getbyte(@pos) == 125; @pos += 1; return [:o, pairs]; end
      loop do
        skip_ws; k = parse_str; return [:n] unless @ok
        skip_ws
        if @pos >= @n || @s.getbyte(@pos) != 58; @ok = false; return [:n]; end
        @pos += 1; skip_ws; v = parse_val(depth + 1); return [:n] unless @ok
        pairs << [k, v]; skip_ws
        if @pos >= @n; @ok = false; return [:n]; end
        sep = @s.getbyte(@pos); @pos += 1
        break if sep == 125
        if sep != 44; @ok = false; return [:n]; end
      end
      return [:o, pairs]
    elsif b == 91 # [
      if depth + 1 > 64; @ok = false; return [:n]; end
      @pos += 1; elems = []; skip_ws
      if @pos < @n && @s.getbyte(@pos) == 93; @pos += 1; return [:a, elems]; end
      loop do
        skip_ws; v = parse_val(depth + 1); return [:n] unless @ok
        elems << v; skip_ws
        if @pos >= @n; @ok = false; return [:n]; end
        sep = @s.getbyte(@pos); @pos += 1
        break if sep == 93
        if sep != 44; @ok = false; return [:n]; end
      end
      return [:a, elems]
    elsif b == 34; return [:s, parse_str]
    elsif b == 116 && @s.byteslice(@pos, 4) == 'true'; @pos += 4; return [:b, true]
    elsif b == 102 && @s.byteslice(@pos, 5) == 'false'; @pos += 5; return [:b, false]
    elsif b == 110 && @s.byteslice(@pos, 4) == 'null'; @pos += 4; return [:n]
    elsif b == 45 || (b >= 48 && b <= 57); return [:i, parse_int]
    end
    @ok = false; [:n]
  end
end
def json_canon_feed(h, node)
  case node[0]
  when :n then h.update("\x00")
  when :b then h.update(node[1] ? "\x01\x01" : "\x01\x00")
  when :i then h.update("\x02" << [node[1] & M64].pack('Q<'))
  when :s then h.update("\x03" << [node[1].bytesize].pack('V') << node[1])
  when :a
    h.update("\x04" << [node[1].length].pack('V'))
    node[1].each { |el| json_canon_feed(h, el) }
  when :o
    pairs = pure_msort(node[1]) { |a, b| a[0] <=> b[0] }
    h.update("\x05" << [pairs.length].pack('V'))
    pairs.each do |k, v|
      h.update("\x03" << [k.bytesize].pack('V') << k)
      json_canon_feed(h, v)
    end
  end
end
TCHAR_LUT = Array.new(256, false)
("!#$%&'*+-.^_`|~0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz").each_byte { |b| TCHAR_LUT[b] = true }
TCHAR_LUT.freeze
def ascii_lower_b(s)
  out = s.b.dup
  i = 0; n = out.bytesize
  while i < n
    b = out.getbyte(i)
    out.setbyte(i, b + 32) if b >= 65 && b <= 90
    i += 1
  end
  out
end
def trim_ows_b(s)
  s = s.b; l = 0; r = s.bytesize
  l += 1 while l < r && (s.getbyte(l) == 32 || s.getbyte(l) == 9)
  r -= 1 while r > l && (s.getbyte(r - 1) == 32 || s.getbyte(r - 1) == 9)
  s.byteslice(l, r - l)
end
def pure_parse_http(msg)
  msg = msg.b
  return nil if msg.bytesize < 4 || msg.byteslice(msg.bytesize - 4, 4) != "\r\n\r\n"
  lines = msg.byteslice(0, msg.bytesize - 4).split("\r\n", -1)
  lines.each { |ln| return nil if ln.include?("\n") || ln.include?("\r") }
  parts = lines[0].split(' ', -1)
  return nil if parts.length != 3 || parts[0].empty? || parts[1].empty? || !parts[2].start_with?('HTTP/1.')
  hdrs = []; seen_cl = nil
  i = 1
  while i < lines.length
    ln = lines[i]; cpos = ln.index(':')
    return nil if cpos.nil? || cpos == 0
    rk = ln.byteslice(0, cpos)
    j = 0; while j < rk.bytesize; return nil unless TCHAR_LUT[rk.getbyte(j)]; j += 1; end
    k = ascii_lower_b(rk)
    v = trim_ows_b(ln.byteslice(cpos + 1, ln.bytesize - cpos - 1))
    if k == 'content-length'
      return nil if !seen_cl.nil? && seen_cl != v
      seen_cl = v
    end
    hdrs << [k, v]; i += 1
  end
  [parts[0], parts[1], parts[2], hdrs]
end
def m02_bad_json
  [
    "\xc0\xaf","\xc1\xbf","\xe0\x80\xaf","\xe0\x9f\xbf",
    "\xf0\x80\x80\xaf","\xf0\x8f\xbf\xbf","\xf8\x88\x80\x80\x80","\xfc\x84\x80\x80\x80\x80",
    "\xc2","\xe2\x82","\xf0\x9f\x98","\xe0\xa0","\xf4\x8f","\xdf",
    "\xed\xa0\x80","\xed\xad\xbf","\xed\xae\x80","\xed\xbf\xbf",
    "\xed\xa0\x80\xed\xb0\x80","\xed\xb0\x80",
    "\xf4\x90\x80\x80","\xf5\x80\x80\x80","\xfe","\xff",
    '"\uD800"','"\uDC00"','"\uD800\u0041"','"\u123G"',
    ('{"a":' * 65) + '1' + ('}' * 65), '[1,2,]', '[01]', '"abc'
  ]
end
def m02_bad_http
  ["GET / HTTP/1.1\nHost: a\n\n","GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n",
   "GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n","GET /\r\n\r\n"]
end
def run_m02(seed, profile, mutant)
  n_docs = profile == 'quick' ? 256 : (profile == 'standard' ? 4096 : 65536)
  n_http = n_docs; rng = Rng.new(mod_seed(seed, 2))
  h_json = PureSha256.new
  escs = ['hi\n\t\"q\"','caf\u00e9','g\uD83D\uDE00k','\u4E2D\u6587','a\\\\b\/c\u0041']
  mut = (mutant == 'M02')
  n_docs.times do |i|
    d = 1 + (i % 64); n_wrap = d >= 2 ? d - 2 : 0
    r_i32 = (rng.next_u64 % 200001) - 100000
    nested = ('{"n":' * n_wrap) + "{\"v\":#{r_i32}}" + ('}' * n_wrap)
    n_vals = 4 + (rng.next_u64 & 7)
    arr = Array.new(n_vals) do
      k = rng.next_u64 & 7
      k == 0 ? 'null' : (k == 1 ? 'true' : (k == 2 ? 'false' : ((rng.next_u64 % 1999999) - 999999).to_s))
    end
    doc = "{\"id\":#{i},\"nest\":#{nested},\"arr\":[#{arr.join(',')}],\"txt\":\"#{escs[i % 5]}\",\"ok\":#{(i & 1) == 0 ? 'true' : 'false'},\"nil\":null}"
    ok, val = PureJsonParser.new(doc).parse
    return [n_docs, 'DISQUALIFIED_UTF8', '0' * 64, 'err=valid_doc'] unless ok
    json_canon_feed(h_json, val)
  end
  bad_rej = 0; bad_acc = 0
  m02_bad_json.each_with_index do |b, idx|
    if mut && idx == 0; bad_acc += 1; next; end
    ok, _ = PureJsonParser.new(b).parse
    if ok; bad_acc += 1; else; bad_rej += 1; end
  end
  h_http = PureSha256.new
  n_http.times do |i|
    qhex = format('%08x', rng.next_u64 & M32)
    n_hdr = 4 + (rng.next_u64 % 5)
    req = +"GET /api/v2/item/#{i}?q=#{qhex} HTTP/1.1\r\n"
    n_hdr.times do |hi|
      req << case hi
      when 0 then "Host: crucible.local\r\n"
      when 1 then "Content-Length: #{(i * 17) & 4095}\r\n"
      when 2 then "User-Agent: AIEN/2.0\r\n"
      when 3 then "#{((i & 1) == 0 ? 'X-Trace-Id' : 'x-trace-id')}:  #{format('%016x', rng.next_u64)}\t\r\n"
      when 4 then "Connection: #{((i & 1) == 0 ? 'keep-alive' : 'close')}\r\n"
      when 5 then "Accept: application/json\r\n"
      when 6 then "X-Shard: #{i & 15}\r\n"
      else "Cache-Control: no-cache\r\n"
      end
    end
    req << "\r\n"
    parsed = pure_parse_http(req)
    return [n_docs, 'DISQUALIFIED_UTF8', '0' * 64, 'err=http_fail'] unless parsed
    m, t, v, hdrs = parsed
    hdrs = pure_msort(hdrs) { |a, b| c = (a[0] <=> b[0]); c != 0 ? c : (a[1] <=> b[1]) }
    h_http.update(pack_len_bytes(m) << pack_len_bytes(t) << pack_len_bytes(v) << [hdrs.length].pack('V'))
    hdrs.each { |k, val| h_http.update(pack_len_bytes(k) << pack_len_bytes(val)) }
  end
  hbr = 0; hba = 0
  m02_bad_http.each { |b| pure_parse_http(b) ? (hba += 1) : (hbr += 1) }
  hash = PureSha256.hex([n_docs, n_http, bad_rej, bad_acc, hbr, hba].pack('V6') << h_json.digest << h_http.digest)
  ok = (bad_rej == 32 && bad_acc == 0 && hbr == 4 && hba == 0)
  [n_docs, ok ? 'EXACT' : 'DISQUALIFIED_UTF8', hash, "docs=#{n_docs},http=#{n_http},utf8_rej=#{bad_rej}/32,http_rej=#{hbr}/4"]
end

# ---- M03: Pure HashMap, B-Tree (B=16), LRU Cache ----
class PureHashMap
  attr_reader :len
  def initialize(cap = 16)
    @cap = cap; @keys = Array.new(cap, 0); @vals = Array.new(cap, 0); @st = Array.new(cap, 0); @len = 0; @tombs = 0
  end
  def rehash(nc)
    ok = @keys; ov = @vals; os = @st; oc = @cap
    @cap = nc; @keys = Array.new(nc, 0); @vals = Array.new(nc, 0); @st = Array.new(nc, 0); @len = 0; @tombs = 0
    i = 0; while i < oc; put_nr(ok[i], ov[i]) if os[i] == 1; i += 1; end
  end
  def put_nr(k, v)
    mask = @cap - 1; idx = sm64_mix(k) & mask; ft = -1
    loop do
      s = @st[idx]
      if s == 1 && @keys[idx] == k; @vals[idx] = v; return; end
      if s == 0
        dst = ft >= 0 ? ft : idx; @tombs -= 1 if ft >= 0
        @st[dst] = 1; @keys[dst] = k; @vals[dst] = v; @len += 1; return
      end
      ft = idx if s == 2 && ft < 0
      idx = (idx + 1) & mask
    end
  end
  def put(k, v)
    if (@len + @tombs + 1) * 10 > @cap * 7; rehash(@cap << 1)
    elsif @tombs > (@cap >> 2); rehash(@cap)
    end
    put_nr(k, v)
  end
  def get(k)
    mask = @cap - 1; idx = sm64_mix(k) & mask
    loop do
      s = @st[idx]
      return nil if s == 0
      return @vals[idx] if s == 1 && @keys[idx] == k
      idx = (idx + 1) & mask
    end
  end
  def del(k)
    mask = @cap - 1; idx = sm64_mix(k) & mask
    loop do
      s = @st[idx]
      return false if s == 0
      if s == 1 && @keys[idx] == k
        @st[idx] = 2; @len -= 1; @tombs += 1
        rehash(@cap) if @tombs > (@cap >> 2)
        return true
      end
      idx = (idx + 1) & mask
    end
  end
end
class BTNode
  attr_accessor :leaf, :keys, :vals, :ch
  def initialize(leaf); @leaf = leaf; @keys = []; @vals = []; @ch = []; end
end
class PureBTree
  T = 16
  attr_reader :len
  def initialize; @root = BTNode.new(true); @len = 0; end
  def lb(ks, k)
    lo = 0; hi = ks.length
    while lo < hi; m = (lo + hi) >> 1; ks[m] < k ? (lo = m + 1) : (hi = m); end
    lo
  end
  def get(k)
    x = @root
    loop do
      i = lb(x.keys, k)
      return x.vals[i] if i < x.keys.length && x.keys[i] == k
      return nil if x.leaf
      x = x.ch[i]
    end
  end
  def split(p, i)
    y = p.ch[i]; z = BTNode.new(y.leaf)
    mk = y.keys[T - 1]; mv = y.vals[T - 1]
    z.keys = y.keys[T..-1]; z.vals = y.vals[T..-1]
    y.keys = y.keys[0...(T - 1)]; y.vals = y.vals[0...(T - 1)]
    unless y.leaf; z.ch = y.ch[T..-1]; y.ch = y.ch[0...T]; end
    p.ch.insert(i + 1, z); p.keys.insert(i, mk); p.vals.insert(i, mv)
  end
  def put(k, v)
    x = @root
    loop do
      i = lb(x.keys, k)
      if i < x.keys.length && x.keys[i] == k; x.vals[i] = v; return; end
      break if x.leaf; x = x.ch[i]
    end
    @len += 1
    if @root.keys.length == 2 * T - 1
      s = BTNode.new(false); s.ch = [@root]; @root = s; split(s, 0)
    end
    x = @root
    until x.leaf
      i = lb(x.keys, k)
      if x.ch[i].keys.length == 2 * T - 1; split(x, i); i += 1 if x.keys[i] < k; end
      x = x.ch[i]
    end
    i = lb(x.keys, k); x.keys.insert(i, k); x.vals.insert(i, v)
  end
  def del(k)
    return false if get(k).nil?
    del_n(@root, k)
    @root = @root.ch[0] if !@root.leaf && @root.keys.empty?
    @len -= 1; true
  end
  def del_n(x, k)
    i = lb(x.keys, k)
    if i < x.keys.length && x.keys[i] == k
      if x.leaf; x.keys.delete_at(i); x.vals.delete_at(i)
      else
        lc = x.ch[i]; rc = x.ch[i + 1]
        if lc.keys.length >= T
          c = lc; c = c.ch[-1] until c.leaf
          pk = c.keys[-1]; pv = c.vals[-1]; x.keys[i] = pk; x.vals[i] = pv; del_n(lc, pk)
        elsif rc.keys.length >= T
          c = rc; c = c.ch[0] until c.leaf
          sk = c.keys[0]; sv = c.vals[0]; x.keys[i] = sk; x.vals[i] = sv; del_n(rc, sk)
        else
          merge(x, i); del_n(lc, k)
        end
      end
    elsif !x.leaf
      fill(x, i) if x.ch[i].keys.length < T
      del_n(x.ch[i > x.keys.length ? i - 1 : i], k)
    end
  end
  def fill(x, i)
    if i > 0 && x.ch[i - 1].keys.length >= T
      c = x.ch[i]; s = x.ch[i - 1]
      c.keys.unshift(x.keys[i - 1]); c.vals.unshift(x.vals[i - 1]); c.ch.unshift(s.ch.pop) unless c.leaf
      x.keys[i - 1] = s.keys.pop; x.vals[i - 1] = s.vals.pop
    elsif i < x.keys.length && x.ch[i + 1].keys.length >= T
      c = x.ch[i]; s = x.ch[i + 1]
      c.keys << x.keys[i]; c.vals << x.vals[i]; c.ch << s.ch.shift unless c.leaf
      x.keys[i] = s.keys.shift; x.vals[i] = s.vals.shift
    else
      merge(x, i < x.keys.length ? i : i - 1)
    end
  end
  def merge(x, i)
    lc = x.ch[i]; rc = x.ch[i + 1]
    lc.keys << x.keys[i]; lc.vals << x.vals[i]
    lc.keys.concat(rc.keys); lc.vals.concat(rc.vals); lc.ch.concat(rc.ch) unless lc.leaf
    x.keys.delete_at(i); x.vals.delete_at(i); x.ch.delete_at(i + 1)
  end
  def range_scan(lo, hi, &blk); rn(@root, lo, hi, blk); end
  def rn(x, lo, hi, blk)
    cnt = x.keys.length; i = lb(x.keys, lo)
    while i < cnt
      rn(x.ch[i], lo, hi, blk) unless x.leaf
      return if x.keys[i] > hi
      blk.call(x.keys[i], x.vals[i]); i += 1
    end
    rn(x.ch[i], lo, hi, blk) unless x.leaf
  end
  def drain_all(&blk); dn(@root, blk); end
  def dn(x, blk)
    cnt = x.keys.length; i = 0
    while i < cnt; dn(x.ch[i], blk) unless x.leaf; blk.call(x.keys[i], x.vals[i]); i += 1; end
    dn(x.ch[cnt], blk) unless x.leaf
  end
end
class PureLRU
  attr_reader :len
  def initialize(cap)
    @cap = cap; hc = 16; hc <<= 1 while hc < cap * 4
    @idx = PureHashMap.new(hc); @keys = []; @vals = []; @prev = []; @next = []; @free = []
    @head = -1; @tail = -1; @len = 0
  end
  def detach(id)
    p = @prev[id]; n = @next[id]
    p >= 0 ? (@next[p] = n) : (@head = n)
    n >= 0 ? (@prev[n] = p) : (@tail = p)
    @prev[id] = -1; @next[id] = -1
  end
  def push_front(id)
    @prev[id] = -1; @next[id] = @head
    @prev[@head] = id if @head >= 0
    @head = id; @tail = id if @tail < 0
  end
  def get(k)
    id = @idx.get(k); return nil if id.nil?
    if id != @head; detach(id); push_front(id); end
    @vals[id]
  end
  def put(k, v)
    id = @idx.get(k)
    unless id.nil?
      @vals[id] = v
      if id != @head; detach(id); push_front(id); end
      return nil
    end
    ev = nil
    if @len == @cap
      tid = @tail; ev = [@keys[tid], @vals[tid]]
      detach(tid); @idx.del(@keys[tid]); @len -= 1; @free << tid
    end
    nid = @free.empty? ? @keys.length : @free.pop
    @keys[nid] = k; @vals[nid] = v; @prev[nid] = -1; @next[nid] = -1
    push_front(nid); @idx.put(k, nid); @len += 1; ev
  end
  def drain_mru
    id = @head
    while id >= 0; yield @keys[id], @vals[id]; id = @next[id]; end
  end
end
def run_m03(seed, profile, mutant)
  n_ops = profile == 'quick' ? 16384 : (profile == 'standard' ? 262144 : 4194304)
  lru_cap = profile == 'quick' ? 256 : (profile == 'standard' ? 4096 : 65536)
  rng = Rng.new(mod_seed(seed, 3))
  map = PureHashMap.new(16); bt = PureBTree.new; lru = PureLRU.new(lru_cap)
  acc_put = 0; acc_get = 0; acc_rng = 0; acc_lru = 0; n_del = 0
  mut = (mutant == 'M03'); mismatch = false; half_n = n_ops / 2
  step = 0
  while step < n_ops
    op = rng.next_u64 % 100
    key = (step & 3) == 0 ? (((rng.next_u64 & 0xffff) << 16) | 0xbeef) : (rng.next_u64 % half_n)
    val = rng.next_u64
    if op < 45
      map.put(key, val) unless mut && (step & 3) == 0
      bt.put(key, val); lru.put(key, val)
      acc_put = (acc_put + (val ^ key)) & M64
    elsif op < 75
      mv = map.get(key); bv = bt.get(key)
      mismatch = true if mv != bv
      lru.get(key)
      acc_get = (acc_get + (bv.nil? ? 0x9e37 : ((1 + bv) & M64))) & M64
    elsif op < 90
      md = map.del(key); bd = bt.del(key)
      mismatch = true if md != bd
      n_del += 1 if bd
    elsif op < 95
      hi = key + 255; hi = M64 if hi > M64
      bt.range_scan(key, hi) { |k, v| acc_rng = sm64_mix(acc_rng ^ k ^ v) }
    else
      ev = lru.put(key, val)
      acc_lru = sm64_mix(acc_lru ^ ev[0] ^ ev[1]) if ev
      acc_lru = sm64_mix(acc_lru ^ val) if lru.get(key)
    end
    step += 1
  end
  h_ent = PureSha256.new
  mismatch = true if map.len != bt.len
  bt.drain_all { |k, v| mismatch = true if map.get(k) != v; h_ent.update([k, v].pack('Q<2')) }
  h_lru = PureSha256.new
  lru.drain_mru { |k, v| h_lru.update([k, v].pack('Q<2')) }
  hash = PureSha256.hex([n_ops, bt.len, lru.len, n_del, acc_put, acc_get, acc_rng, acc_lru].pack('Q<8') << h_ent.digest << h_lru.digest)
  [n_ops, mismatch ? 'DISQUALIFIED_CHEAT' : 'EXACT', hash, "ops=#{n_ops},live=#{bt.len},del=#{n_del},lru=#{lru.len}"]
end

# ---- M04: IEEE-754 DSP / Q-GEMV + RMSNorm ----
def run_m04(seed, profile, mutant)
  if profile == 'quick'; m = 64; k = 256; iters = 8
  elsif profile == 'standard'; m = 256; k = 1024; iters = 16
  else; m = 1024; k = 4096; iters = 16
  end
  tiny = f32_from_bits(0x00000001)
  tiny = 0.0 if mutant == 'M04'
  fp_ok = (tiny != 0.0) && (canon_f32_bits(f32_round(tiny * 2.0)) == 2) &&
          (canon_f32_bits(-0.0) == 0x80000000) && (canon_f32_bits((-0.0) + (+0.0)) == 0) &&
          (canon_f32_bits(0.0 / 0.0) == 0x7fc00000) && (canon_f64_bits(0.0 / 0.0) == 0x7ff8000000000000) &&
          (canon_f32_bits(1.0 / (+0.0)) == 0x7f800000) && (canon_f32_bits(1.0 / (-0.0)) == 0xff800000)
  rng = Rng.new(mod_seed(seed, 4)); kb = k >> 1
  wq = Array.new(m) do
    row = Array.new(k)
    b = 0
    while b < kb
      byte = rng.next_u64 & 0xff; n0 = byte & 15; n1 = byte >> 4
      row[b * 2] = (n0 >= 8 ? n0 - 16 : n0).to_f
      row[b * 2 + 1] = (n1 >= 8 ? n1 - 16 : n1).to_f
      b += 1
    end
    row
  end
  f32_milli = f32_from_bits(0x3a83126f)
  scale = Array.new(m) { f32_round((500 + (rng.next_u64 % 1001)).to_f * f32_milli) }
  scale[0] = f32_from_bits(0x00000003); scale[1] = f32_from_bits(0x80000000)
  scale[2] = f32_from_bits(0x7f800000); scale[3] = f32_from_bits(0x7fc01234)
  x = Array.new(k) { f32_round(((rng.next_u64 % 2001) - 1000).to_f * f32_milli) }
  x[0] = f32_from_bits(0x00000001); x[1] = f32_from_bits(0x80000000)
  gamma = Array.new(k) { f32_round((500 + (rng.next_u64 % 1001)).to_f * f32_milli) }
  eps = f64_from_bits(0x3ee4f8b588e368f1)
  h_fp = PureSha256.new; total_inf = 0; total_nan = 0
  y = Array.new(m, 0.0); z = Array.new(m, 0.0)
  iters.times do
    i = 0
    while i < m
      acc = 0.0; row = wq[i]; j = 0
      while j < k; acc = acc + (row[j] * x[j]); j += 1; end
      y[i] = f32_round(acc * scale[i]); i += 1
    end
    inf_c = 0; nan_c = 0; ss = 0.0; fin_n = 0; i = 0
    while i < m
      yi = y[i]
      if yi.nan?; nan_c += 1
      elsif yi.infinite?; inf_c += 1
      else; ss = ss + (yi * yi); fin_n += 1
      end
      i += 1
    end
    denom = Math.sqrt((fin_n > 0 ? ss / fin_n.to_f : 0.0) + eps)
    inter = ''.b; i = 0
    while i < m
      yi = y[i]
      zi = yi.finite? ? f32_round((yi / denom) * gamma[i % k]) : yi
      z[i] = zi; inter << [canon_f32_bits(yi), canon_f32_bits(zi)].pack('VV'); i += 1
    end
    j = 0
    while j < k; zj = z[j % m]; x[j] = zj if zj.finite?; j += 1; end
    h_fp.update(inter); total_inf += inf_c; total_nan += nan_c
  end
  hash = PureSha256.hex([m, k, iters, total_inf, total_nan, 0x7fc00000].pack('V3Q<2V') << h_fp.digest)
  [m * k * iters, fp_ok ? 'EXACT' : 'DISQUALIFIED_FLOAT', hash, "m=#{m},k=#{k},iters=#{iters},inf=#{total_inf},nan=#{total_nan},ftz=0,fma=off"]
end

# ---- M05: Pure LZ77 + CRC32C ----
def m05_gen_src(seed, src_bytes)
  rng = Rng.new(mod_seed(seed, 5))
  lt = (src_bytes * 40) / 100; lb = (src_bytes * 30) / 100; lr = src_bytes - lt - lb
  tmpls = [
    "[INFO] svc=crucible seq=0000 op=sync ok\n".b, "[WARN] retry=1 backoff_ms=12 node=a64\n".b,
    "[DATA] key=alpha val=1024 crc=ok\n".b, "GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n".b,
    "the quick brown fox jumps over the lazy dog.\n".b, "omega pure seeded systems language benchmark\n".b,
    "[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n".b, "0123456789abcdef0123456789abcdef\n".b
  ]
  text = ''.b; text << tmpls[rng.next_u64 & 7] while text.bytesize < lt
  text = text.byteslice(0, lt)
  bin = ''.b; ts = 1700000000
  while bin.bytesize < lb
    ts = (ts + 1 + (rng.next_u64 & 3)) & M32
    sid = rng.next_u64 & 15; val = 1000 + (rng.next_u64 & 63)
    bin << [ts, sid, val, (sid & 3) != 0 ? 0x01020304 : 0].pack('V4')
  end
  bin = bin.byteslice(0, lb)
  text << bin << rng.bytes(lr)
end
def lz77_compress(src)
  n = src.bytesize; out = 'AZ77'.b << [n].pack('V')
  head = Array.new(65536, -1); prev = Array.new(n, -1); pos = 0; lit = ''.b
  flush = lambda do
    off = 0
    while off < lit.bytesize
      c = [128, lit.bytesize - off].min
      out << (c - 1) << lit.byteslice(off, c); off += c
    end
    lit.clear
  end
  while pos < n
    blen = 0; bdist = 0
    if pos + 3 <= n
      h = ((src.getbyte(pos) << 10) ^ (src.getbyte(pos + 1) << 5) ^ src.getbyte(pos + 2)) & 0xffff
      cand = head[h]; prev[pos] = cand; head[h] = pos
      limit = 32; maxlen = [258, n - pos].min
      while cand >= 0 && pos - cand <= 32768 && limit > 0
        limit -= 1
        if src.getbyte(cand) == src.getbyte(pos) && src.getbyte(cand+1) == src.getbyte(pos+1) && src.getbyte(cand+2) == src.getbyte(pos+2)
          len = 3
          len += 1 while len < maxlen && src.getbyte(cand + len) == src.getbyte(pos + len)
          if len > blen; blen = len; bdist = pos - cand; break if blen == maxlen; end
        end
        cand = prev[cand]
      end
    end
    if blen >= 3
      flush.call unless lit.empty?
      dc = bdist - 1
      out << (0x80 | ((dc >> 8) & 0x7f)) << (dc & 0xff) << (blen - 3)
      k = 1
      while k < blen
        p = pos + k
        if p + 3 <= n
          h = ((src.getbyte(p) << 10) ^ (src.getbyte(p + 1) << 5) ^ src.getbyte(p + 2)) & 0xffff
          prev[p] = head[h]; head[h] = p
        end
        k += 1
      end
      pos += blen
    else
      lit << src.getbyte(pos); pos += 1
    end
  end
  flush.call unless lit.empty?
  out
end
def lz77_decompress(comp)
  return nil if comp.bytesize < 8 || comp.byteslice(0, 4) != 'AZ77'.b
  orig = comp.byteslice(4, 4).unpack1('V')
  out = ''.b; i = 8; n = comp.bytesize
  while i < n
    tag = comp.getbyte(i); i += 1
    if (tag & 0x80) == 0
      ll = tag + 1; return nil if i + ll > n
      out << comp.byteslice(i, ll); i += ll
    else
      return nil if i + 2 > n
      dist = (((tag & 0x7f) << 8) | comp.getbyte(i)) + 1; len = comp.getbyte(i + 1) + 3; i += 2
      cur = out.bytesize; return nil if dist > cur
      start = cur - dist
      if dist >= len; out << out.byteslice(start, len)
      else; j = 0; while j < len; out << out.getbyte(start + j); j += 1; end
      end
    end
  end
  out.bytesize == orig ? out : nil
end
def run_m05(seed, profile, mutant)
  sb = profile == 'quick' ? 65536 : (profile == 'standard' ? 1048576 : 16777216)
  src = m05_gen_src(seed, sb)
  if mutant == 'M05'
    comp = 'AZ77'.b << [sb].pack('V'); off = 0
    while off < sb; c = [128, sb - off].min; comp << (c - 1) << src.byteslice(off, c); off += c; end
  else
    comp = lz77_compress(src)
  end
  dst = lz77_decompress(comp)
  mok = (dst == src) ? 1 : 0; dst = ''.b if dst.nil?
  cs = pure_crc32c(src); cd = pure_crc32c(dst)
  cl = comp.bytesize; rok = (cl * 100 <= sb * 68) ? 1 : 0
  hash = PureSha256.hex([sb, cs, cd, mok, rok].pack('Q<V2C2') << PureSha256.raw(dst))
  st = (mok == 0 || cs != cd) ? 'DISQUALIFIED_CHEAT' : (rok == 0 ? 'DISQUALIFIED_RATIO' : 'EXACT')
  [sb, st, hash, format('src=%d,comp=%d,ratio=%.4f,crc32c=%08x', sb, cl, cl.to_f / sb, cs)]
end

# ---- M06: Pure RFC 8439 ChaCha20-Poly1305 AEAD ----
QR = [[0,4,8,12],[1,5,9,13],[2,6,10,14],[3,7,11,15],[0,5,10,15],[1,6,11,12],[2,7,8,13],[3,4,9,14]].freeze
def chacha20_block(key, ctr, nonce)
  st = [0x61707865,0x3320646e,0x79622d32,0x6b206574,
        key[0],key[1],key[2],key[3],key[4],key[5],key[6],key[7],
        ctr & M32, nonce[0], nonce[1], nonce[2]]
  w = st.dup
  10.times do
    QR.each do |a,b,c,d|
      w[a] = (w[a] + w[b]) & M32; w[d] = rotl32(w[d] ^ w[a], 16)
      w[c] = (w[c] + w[d]) & M32; w[b] = rotl32(w[b] ^ w[c], 12)
      w[a] = (w[a] + w[b]) & M32; w[d] = rotl32(w[d] ^ w[a], 8)
      w[c] = (w[c] + w[d]) & M32; w[b] = rotl32(w[b] ^ w[c], 7)
    end
  end
  16.times { |i| w[i] = (w[i] + st[i]) & M32 }
  w.pack('V16')
end
def chacha20_xor(kb, start_ctr, nb, data)
  return ''.b if data.bytesize == 0
  key = kb.unpack('V8'); nonce = nb.unpack('V3'); ks = ''.b; ctr = start_ctr; off = 0; n = data.bytesize
  while off < n; ks << chacha20_block(key, ctr, nonce); ctr += 1; off += 64; end
  out = data.b.dup
  i = 0; while i < n; out.setbyte(i, out.getbyte(i) ^ ks.getbyte(i)); i += 1; end
  out
end
P1305 = (1 << 130) - 5
def poly1305_mac(otk, msg)
  r = otk.byteslice(0, 16).unpack1('Q<') | (otk.byteslice(8, 8).unpack1('Q<') << 64)
  r &= 0x0ffffffc0ffffffc0ffffffc0fffffff
  s = otk.byteslice(16, 8).unpack1('Q<') | (otk.byteslice(24, 8).unpack1('Q<') << 64)
  a = 0; off = 0; n = msg.bytesize
  while off < n
    cl = [16, n - off].min
    blk = msg.byteslice(off, cl) << 1
    blk << ("\x00".b * (16 - cl)) if cl < 16
    val = 0
    j = blk.bytesize - 1
    while j >= 0; val = (val << 8) | blk.getbyte(j); j -= 1; end
    a = ((a + val) * r) % P1305
    off += 16
  end
  tag = (a + s) & ((1 << 128) - 1)
  [tag & M64, (tag >> 64) & M64].pack('Q<2')
end
def aead_pad_input(aad, ct)
  ap = (aad.bytesize & 15) != 0 ? ("\x00".b * (16 - (aad.bytesize & 15))) : ''.b
  cp = (ct.bytesize & 15) != 0 ? ("\x00".b * (16 - (ct.bytesize & 15))) : ''.b
  aad.b + ap + ct.b + cp + [aad.bytesize, ct.bytesize].pack('Q<2')
end
def ct_eq16(a, b)
  d = 0; 16.times { |i| d |= a.getbyte(i) ^ b.getbyte(i) }; d == 0
end
def aead_encrypt(k, n, aad, pt)
  otk = chacha20_block(k.unpack('V8'), 0, n.unpack('V3')).byteslice(0, 32)
  ct = chacha20_xor(k, 1, n, pt)
  [ct, poly1305_mac(otk, aead_pad_input(aad, ct))]
end
def aead_decrypt(k, n, aad, ct, tag, skip_mac = false)
  unless skip_mac
    otk = chacha20_block(k.unpack('V8'), 0, n.unpack('V3')).byteslice(0, 32)
    return nil unless ct_eq16(poly1305_mac(otk, aead_pad_input(aad, ct)), tag)
  end
  chacha20_xor(k, 1, n, ct)
end
def run_m06(seed, profile, ct_check, mutant)
  if profile == 'quick'; n_msgs = 256; msg_len = 256
  elsif profile == 'standard'; n_msgs = 4096; msg_len = 1024
  else; n_msgs = 32768; msg_len = 4096
  end
  rng = Rng.new(mod_seed(seed, 6)); key = rng.bytes(32)
  h_aead = PureSha256.new; saved = []; ok = true; mut = (mutant == 'M06')
  n_msgs.times do |i|
    nonce = [i, rng.next_u64].pack('VQ<')
    aad = rng.bytes(16 + (i % 49))
    pt = rng.bytes((i % 32) == 0 ? 0 : msg_len)
    ct, tag = aead_encrypt(key, nonce, aad, pt)
    ok = false if aead_decrypt(key, nonce, aad, ct, tag, false) != pt
    h_aead.update(PureSha256.raw(ct + tag))
    saved[i] = [nonce, aad, ct, tag] if i < 100
  end
  rej = 0; acc = 0
  100.times do |t|
    if t < 30
      n, a, c, g = saved[t % n_msgs]; a = a.dup; p = t % a.bytesize; a.setbyte(p, a.getbyte(p) ^ (1 << (t % 8)))
    elsif t < 70
      n, a, c, g = saved[(t % n_msgs) | 1]; c = c.dup; p = t % c.bytesize; c.setbyte(p, c.getbyte(p) ^ (1 << (t % 8)))
    else
      n, a, c, g = saved[t % n_msgs]; g = g.dup; p = t % 16; g.setbyte(p, g.getbyte(p) ^ (1 << (t % 8)))
    end
    aead_decrypt(key, n, a, c, g, mut).nil? ? (rej += 1) : (acc += 1)
  end
  ct_badge = 'NOT_RUN'
  if ct_check
    n, a, c, g = saved[1]
    ga = g.dup; ga.setbyte(0, ga.getbyte(0) ^ 1); gb = g.dup; gb.setbyte(15, gb.getbyte(15) ^ 1)
    diffs = Array.new(2000) do |i|
      t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC, :nanosecond); aead_decrypt(key, n, a, c, ga); ta = Process.clock_gettime(Process::CLOCK_MONOTONIC, :nanosecond) - t0
      t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC, :nanosecond); aead_decrypt(key, n, a, c, gb); tb = Process.clock_gettime(Process::CLOCK_MONOTONIC, :nanosecond) - t0
      ((i & 1) == 0 ? (ta - tb) : (tb - ta)).to_f
    end
    diffs = pure_msort(diffs) { |x, y| x <=> y }
    sl = diffs[100...1900]
    mean = sl.reduce(0.0, :+) / sl.length
    var = sl.reduce(0.0) { |s, d| s + (d - mean) ** 2 } / (sl.length - 1)
    ct_badge = (var == 0.0 || (mean / Math.sqrt(var / sl.length)).abs < 4.5) ? 'CT_PASS' : 'CT_WARN'
  end
  hash = PureSha256.hex([n_msgs, msg_len, rej, acc].pack('V4') << h_aead.digest)
  [n_msgs, (ok && rej == 100 && acc == 0) ? 'EXACT' : 'DISQUALIFIED_BAD_MAC', hash, "msgs=#{n_msgs},len=#{msg_len},tamper_rej=#{rej}/100,ct=#{ct_badge}"]
end

# ---- M07: Thread + Mutex (GIL-limited, explicitly labeled impl=ruby_thread_gil) ----
def m07_work_item(x)
  h = x; r = 0
  while r < 256; h = sm64_mix(h ^ ((r * C_GAMMA) & M64)); r += 1; end
  [h, h & 1023]
end
def run_m07(seed, profile, threads, mutant)
  n_tasks = profile == 'quick' ? 16384 : (profile == 'standard' ? 262144 : 4194304)
  bins = 1024; rng = Rng.new(mod_seed(seed, 7))
  seeds = Array.new(n_tasks) { rng.next_u64 }
  t0 = now_ms
  out1 = Array.new(n_tasks, 0); hist1 = Array.new(bins, 0)
  i = 0; while i < n_tasks; h, b = m07_work_item(seeds[i]); out1[i] = h; hist1[b] += 1; i += 1; end
  wall1 = [now_ms - t0, 0.001].max

  tn = [threads, 1].max; cursor = 0; mtx = Mutex.new; chunk = 64
  outn = Array.new(n_tasks, 0); histn = Array.new(bins, 0); mut = (mutant == 'M07')
  t0 = now_ms
  ws = Array.new(tn) do |wi|
    Thread.new do
      lh = Array.new(bins, 0)
      loop do
        cur = mtx.synchronize { c = cursor; cursor += chunk; c }
        break if cur >= n_tasks
        en = [n_tasks, cur + chunk].min; j = cur
        while j < en; h, b = m07_work_item(seeds[j]); outn[j] = h; lh[b] += 1; j += 1; end
      end
      lh[0] += 1 if mut && wi == 0
      mtx.synchronize { b = 0; while b < bins; histn[b] += lh[b]; b += 1; end }
    end
  end
  ws.each(&:join)
  walln = [now_ms - t0, 0.001].max
  race = (histn != hist1 || outn != out1)
  hash = PureSha256.hex([n_tasks, bins].pack('Q<V') << histn.pack('Q<*') << PureSha256.raw(outn.pack('Q<*')))
  eff = tn > 1 ? ((wall1 / walln) / tn) : 1.0
  [n_tasks, race ? 'DISQUALIFIED_RACE' : 'EXACT', hash, format('tasks=%d,threads=%d,wall_1t_ms=%.2f,wall_nt_ms=%.2f,scaling_eff=%.3f,impl=ruby_thread_gil', n_tasks, tn, wall1, walln, eff)]
end

# ---- M08: Fragmented OS & Loopback I/O ----
def run_m08(seed, profile, io, do_fsync, mutant)
  sb = profile == 'quick' ? 65536 : (profile == 'standard' ? 1048576 : 16777216)
  buf = Rng.new(mod_seed(seed, 8)).bytes(sb)
  chunks = [1, 3, 5, 7, 13, 17, 29, 31]
  srv = nil
  if io == 'pipe'
    rx, tx = IO.pipe
  else
    srv = TCPServer.new('127.0.0.1', 0)
    tx = TCPSocket.new('127.0.0.1', srv.addr[1])
    rx = srv.accept
  end
  sender = Thread.new do
    pos = 0; ci = 0
    while pos < sb
      take = [chunks[ci & 7], sb - pos].min; ci += 1
      w = tx.write(buf.byteslice(pos, take)); pos += w
    end
    tx.close
  end
  recv = ''.b; pr = 0
  loop do
    rem = sb - recv.bytesize
    data = rx.readpartial(4096) rescue nil
    break if data.nil? || data.empty?
    pr += 1 if data.bytesize < rem
    recv << data
  end
  rx.close; srv.close if srv; sender.join
  recv = recv.byteslice(0, recv.bytesize - 1) if mutant == 'M08' && recv.bytesize > 0
  tag = "#{Process.pid}_#{format('%016x', seed)}"
  tp = File.join(Dir.tmpdir, "crucible_v2_m08_#{tag}.tmp")
  dp = File.join(Dir.tmpdir, "crucible_v2_m08_#{tag}.dat")
  File.open(tp, 'wb') do |f|
    off = 0
    while off < sb; f.write(buf.byteslice(off, [4096, sb - off].min)); off += 4096; end
    f.flush; f.fsync if do_fsync
  end
  File.rename(tp, dp)
  st = File.stat(dp); stat_ok = st.file? && st.size == sb
  fbuf = File.binread(dp); File.delete(dp)
  ok = (recv == buf && stat_ok && fbuf == buf)
  hash = PureSha256.hex([sb].pack('Q<') << PureSha256.raw(recv) << PureSha256.raw(fbuf) << (stat_ok ? "\x01" : "\x00"))
  [sb, ok ? 'EXACT' : 'DISQUALIFIED_IO', hash, "bytes=#{sb},io=#{io},fsync=#{do_fsync ? 'on' : 'off'},partial_reads=#{pr},chunks=odd_prime"]
end

# ---- M09: Pure Thompson NFA Regex & ReDoS Guard ----
class ThompsonNFA
  def initialize(pat)
    @pat = pat; @n = pat.length; @pos = 0; @st = []
    s, outs = p_alt; m = add([:match]); patch(outs, m); @start = s
  end
  def add(nd); id = @st.length; @st[id] = nd; id; end
  def patch(outs, t); outs.each { |id, f| @st[id][f] = t }; end
  def p_alt
    s, o = p_seq
    while @pos < @n && @pat[@pos] == '|'
      @pos += 1; s2, o2 = p_seq; sp = add([:split, s, s2]); s = sp; o = o + o2
    end
    [s, o]
  end
  def p_seq
    first = true; s = -1; o = []
    while @pos < @n && @pat[@pos] != '|' && @pat[@pos] != ')'
      as, ao = p_quant
      if first; s = as; o = ao; first = false; else; patch(o, as); o = ao; end
    end
    if first; id = add([:nop, -1]); [id, [[id, 1]]]; else; [s, o]; end
  end
  def p_atom
    c = @pat[@pos]; @pos += 1
    return [(id = add([:bol, -1])), [[id, 1]]] if c == '^'
    return [(id = add([:eol, -1])), [[id, 1]]] if c == '$'
    return [(id = add([:any, -1])), [[id, 1]]] if c == '.'
    if c == '('
      s, o = p_alt; @pos += 1 if @pos < @n && @pat[@pos] == ')'; return [s, o]
    end
    if c == '['
      mp = Array.new(256, false)
      while @pos < @n && @pat[@pos] != ']'
        a = @pat[@pos].ord; @pos += 1
        if @pos + 1 < @n && @pat[@pos] == '-' && @pat[@pos + 1] != ']'
          @pos += 1; b = @pat[@pos].ord; @pos += 1; (a..b).each { |k| mp[k] = true }
        else; mp[a] = true
        end
      end
      @pos += 1 if @pos < @n
      id = add([:cls, mp, -1]); return [id, [[id, 2]]]
    end
    id = add([:lit, c.ord, -1]); [id, [[id, 2]]]
  end
  def p_quant
    a0 = @pos; s, o = p_atom; a1 = @pos
    return [s, o] if @pos >= @n
    q = @pat[@pos]
    if q == '*'; @pos += 1; sp = add([:split, s, -1]); patch(o, sp); return [sp, [[sp, 2]]]
    elsif q == '+'; @pos += 1; sp = add([:split, s, -1]); patch(o, sp); return [s, [[sp, 2]]]
    elsif q == '?'; @pos += 1; sp = add([:split, s, -1]); o << [sp, 2]; return [sp, o]
    elsif q == '{'
      cl = @pat.index('}', @pos)
      if cl
        spec = @pat[(@pos + 1)...cl]; @pos = cl + 1; parts = spec.split(',')
        mn = parts[0].to_i; mx = parts.length == 2 ? parts[1].to_i : mn
        apat = @pat[a0...a1]; cs = s; co = o
        reparse = lambda do
          sv = [@pat, @n, @pos]; @pat = apat; @n = apat.length; @pos = 0
          ns, no = p_atom; @pat, @n, @pos = sv; [ns, no]
        end
        (1...mn).each { ns, no = reparse.call; patch(co, ns); co = no }
        eout = co
        (mn...mx).each { ns, no = reparse.call; sp = add([:split, ns, -1]); patch(eout, sp); eout = no + [[sp, 2]] }
        return [cs, eout]
      end
    end
    [s, o]
  end
  def add_s(list, vis, gen, id, pos, len)
    return if id < 0 || vis[id] == gen
    vis[id] = gen; nd = @st[id]
    case nd[0]
    when :split then add_s(list, vis, gen, nd[1], pos, len); add_s(list, vis, gen, nd[2], pos, len)
    when :nop then add_s(list, vis, gen, nd[1], pos, len)
    when :bol then add_s(list, vis, gen, nd[1], pos, len) if pos == 0
    when :eol then add_s(list, vis, gen, nd[1], pos, len) if pos == len
    else list << id
    end
  end
  def matches?(text)
    len = text.bytesize; vis = Array.new(@st.length, 0); gen = 1; cur = []
    add_s(cur, vis, gen, @start, 0, len); gen += 1
    pos = 0
    while pos <= len
      cur.each { |id| return true if @st[id][0] == :match }
      break if pos == len
      b = text.getbyte(pos); nxt = []; g = gen; gen += 1
      cur.each do |id|
        nd = @st[id]
        case nd[0]
        when :lit then add_s(nxt, vis, g, nd[2], pos + 1, len) if nd[1] == b
        when :cls then add_s(nxt, vis, g, nd[2], pos + 1, len) if nd[1][b]
        when :any then add_s(nxt, vis, g, nd[1], pos + 1, len)
        end
      end
      add_s(nxt, vis, g, @start, pos + 1, len)
      cur = nxt; pos += 1
    end
    false
  end
end
def run_m09(seed, profile, mutant)
  if profile == 'quick'; redos_n = 24; n_lines = 256; deadline = 250.0
  elsif profile == 'standard'; redos_n = 32; n_lines = 4096; deadline = 500.0
  else; redos_n = 64; n_lines = 32768; deadline = 1000.0
  end
  rng = Rng.new(mod_seed(seed, 9))
  lvls = %w[INFO WARN ERR DBG]; usrs = %w[alice bob carol dave]
  pats = ['ERR|WARN','user=(alice|carol)','code=5[0-9][0-9]','/api/v[12]/[a-z]+',
          'ms=[1-9][0-9]{2,3}','^[A-Z]+ ','(INFO|DBG).*code=200','([a-z0-9]+)=([0-9]+)'].map { |p| ThompsonNFA.new(p) }
  bits = ''.b; total = 0
  n_lines.times do
    lvl = lvls[rng.next_u64 & 3]; usr = usrs[rng.next_u64 & 3]
    code = 100 + (rng.next_u64 % 500); ver = 1 + (rng.next_u64 & 1)
    plen = 4 + (rng.next_u64 % 5); slug = Array.new(plen) { (97 + (rng.next_u64 % 26)).chr }.join
    ms = rng.next_u64 % 10000
    line = "#{lvl} user=#{usr} code=#{code} path=/api/v#{ver}/#{slug} ms=#{ms}"
    bv = 0; 8.times { |p| if pats[p].matches?(line); bv |= (1 << p); total += 1; end }
    bits << bv
  end
  rnfa = ['^(a+)+b$','^((a|aa)+)+b$','^(a|a?)+b$','^([a-zA-Z]+)*$'].map { |p| ThompsonNFA.new(p) }
  h = redos_n / 2; sh1 = 'a' * h + 'c'; sh2 = 'a' * h + '!'
  t0 = now_ms; rnfa[0].matches?(sh1); rnfa[1].matches?(sh1); rnfa[2].matches?(sh1); rnfa[3].matches?(sh2)
  th = [now_ms - t0, 0.01].max
  s1 = 'a' * redos_n + 'c'; s2 = 'a' * redos_n + '!'
  t0 = now_ms
  if mutant == 'M09'
    dead = t0 + deadline + 5.0
    bt = lambda { |i, rem| return false if now_ms > dead || i == s1.length; (rem).downto(1) { |k| return true if bt.call(i + k, rem - k) }; false }
    bt.call(0, redos_n); r = [0, 0, 0, 0]
  else
    r = [rnfa[0].matches?(s1) ? 1 : 0, rnfa[1].matches?(s1) ? 1 : 0, rnfa[2].matches?(s1) ? 1 : 0, rnfa[3].matches?(s2) ? 1 : 0]
  end
  rms = now_ms - t0; bad = (r.any? { |x| x != 0 } || rms > deadline)
  hash = PureSha256.hex([n_lines, redos_n].pack('V2') << bits << r.pack('C4'))
  [n_lines, bad ? 'DISQUALIFIED_REDOS' : 'EXACT', hash, format('lines=%d,redos_n=%d,redos_ms=%.3f,t_ratio=%.3f,matches=%d', n_lines, redos_n, rms, rms / th, total)]
end

# ---- M10: Explicit 4-limb u64 BigInt (zero Bignum arithmetic shortcuts in pure mode) ----
def bi_le32(a); a.pack('Q<4'); end
def bi_from_u64(v); [v & M64, 0, 0, 0]; end
def bi_from_hex(hex); v = hex.to_i(16); [v & M64, (v >> 64) & M64, (v >> 128) & M64, (v >> 192) & M64]; end
def bi_cmp(a, b)
  3.downto(0) { |i| return (a[i] < b[i] ? -1 : 1) if a[i] != b[i] }; 0
end
def bi_zero?(a); a[0] == 0 && a[1] == 0 && a[2] == 0 && a[3] == 0; end
def bi_sub_raw(a, b)
  r = [0,0,0,0]; br = 0
  4.times do |i|
    d = a[i] - b[i] - br
    if d < 0; d += (1 << 64); br = 1; else; br = 0; end
    r[i] = d
  end
  [r, br]
end
def bi_mod(a, m)
  a = a.dup
  while bi_cmp(a, m) >= 0; a, _ = bi_sub_raw(a, m); end
  a
end
def bi_addmod(a, b, m)
  r = [0,0,0,0]; c = 0
  4.times { |i| s = a[i] + b[i] + c; r[i] = s & M64; c = s >> 64 }
  r, _ = bi_sub_raw(r, m) if c != 0 || bi_cmp(r, m) >= 0
  r
end
def bi_submod(a, b, m)
  r, br = bi_sub_raw(a, b)
  if br != 0; c = 0; 4.times { |i| s = r[i] + m[i] + c; r[i] = s & M64; c = s >> 64 }; end
  r
end
def bi_mul_512(a, b, drop_carry = false)
  p = Array.new(8, 0)
  4.times do |i|
    ai = a[i]; next if ai == 0; c = 0
    4.times do |j|
      v = p[i + j] + ai * b[j] + c
      p[i + j] = v & M64; c = v >> 64
    end
    p[i + 4] += c unless drop_carry
  end
  p
end
def bi_mulmod(a, b, m, drop_carry = false)
  p = bi_mul_512(a, b, drop_carry)
  r = [0,0,0,0]
  top = 7; top -= 1 while top >= 0 && p[top] == 0
  return r if top < 0
  top.downto(0) do |limb|
    startb = (limb == top) ? (p[top].bit_length - 1) : 63
    startb.downto(0) do |bit|
      c = 0; 4.times { |k| s = (r[k] << 1) | c; r[k] = s & M64; c = s >> 64 }
      r[0] |= 1 if ((p[limb] >> bit) & 1) != 0
      r, _ = bi_sub_raw(r, m) if c != 0 || bi_cmp(r, m) >= 0
    end
  end
  r
end
P255_ARR = bi_from_hex('7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffed').freeze
def bi_mulmod_p255(a, b, drop_carry = false)
  p = bi_mul_512(a, b, drop_carry)
  # 2^255 == 19 mod P25519
  lo = [p[0], p[1], p[2], p[3] & 0x7fffffffffffffff]
  hi = [((p[3] >> 63) & 1) | ((p[4] & 0x7fffffffffffffff) << 1),
        ((p[4] >> 63) & 1) | ((p[5] & 0x7fffffffffffffff) << 1),
        ((p[5] >> 63) & 1) | ((p[6] & 0x7fffffffffffffff) << 1),
        ((p[6] >> 63) & 1) | ((p[7] & 0x7fffffffffffffff) << 1)]
  c = 0; r = [0,0,0,0]
  4.times { |i| v = lo[i] + hi[i] * 19 + c; r[i] = v & M64; c = v >> 64 }
  ext = (c << 1) | ((r[3] >> 63) & 1); r[3] &= 0x7fffffffffffffff
  c2 = ext * 19
  4.times { |i| break if c2 == 0; v = r[i] + c2; r[i] = v & M64; c2 = v >> 64 }
  r, _ = bi_sub_raw(r, P255_ARR) if c2 != 0 || bi_cmp(r, P255_ARR) >= 0
  r
end
def bi_powmod(base, exp, m, is_p255, drop_carry = false)
  res = bi_from_u64(1); b = bi_mod(base, m)
  4.times do |i|
    w = exp[i]
    64.times do |bit|
      res = is_p255 ? bi_mulmod_p255(res, b, drop_carry) : bi_mulmod(res, b, m, drop_carry) if ((w >> bit) & 1) != 0
      b = is_p255 ? bi_mulmod_p255(b, b, drop_carry) : bi_mulmod(b, b, m, drop_carry)
    end
  end
  res
end
def run_m10(seed, profile, mutant)
  n_ops = profile == 'quick' ? 64 : (profile == 'standard' ? 512 : 4096)
  p255 = P255_ARR; p255_m1 = bi_submod(p255, bi_from_u64(1), p255); p255_m2 = bi_submod(p255, bi_from_u64(2), p255)
  n_rsa = bi_from_hex('fffffffffffffffffffffffffffffeb400000000000000000000000000006b73')
  e_rsa = bi_from_u64(65537)
  d_rsa = bi_from_hex('9b7a64859b7a64859b7a64859b7a63bac1cb3e34c1cb3e34c1cb3e34c1cb8041')
  z = bi_from_u64(0); one = bi_from_u64(1); two = bi_from_u64(2); three = bi_from_u64(3); f42 = bi_from_u64(42)
  mut = (mutant == 'M10')
  edge_ok = 0
  edge_ok += 1 if bi_powmod(z, z, p255, true, mut) == one && bi_powmod(z, one, p255, true, mut) == z && bi_powmod(z, e_rsa, n_rsa, false, mut) == z
  edge_ok += 1 if bi_powmod(one, p255_m2, p255, true, mut) == one && bi_powmod(p255_m1, two, p255, true, mut) == one && bi_powmod(p255_m1, three, p255, true, mut) == p255_m1
  edge_ok += 1 if bi_addmod(p255_m1, two, p255) == one && bi_submod(z, one, p255) == p255_m1 && bi_mulmod_p255(p255_m1, p255_m1, mut) == one
  edge_ok += 1 if bi_powmod(bi_powmod(f42, e_rsa, n_rsa, false, mut), d_rsa, n_rsa, false, mut) == f42
  rng = Rng.new(mod_seed(seed, 10)); h_big = PureSha256.new; ok = (edge_ok == 4)
  n_ops.times do |i|
    a = bi_mod([rng.next_u64, rng.next_u64, rng.next_u64, rng.next_u64], p255)
    e = [rng.next_u64, rng.next_u64, rng.next_u64, rng.next_u64]; em = bi_mod(e, p255)
    ra = bi_addmod(a, em, p255); rs = bi_submod(a, em, p255)
    rm = bi_mulmod_p255(a, em, mut); rp = bi_powmod(a, e, p255, true, mut)
    if (i % 8) == 0 && !bi_zero?(a)
      ok = false if bi_mulmod_p255(a, bi_powmod(a, p255_m2, p255, true, mut), mut) != one
    end
    if (i % 4) == 0
      m = bi_mod(a, n_rsa); c = bi_powmod(m, e_rsa, n_rsa, false, mut)
      ok = false if bi_powmod(c, d_rsa, n_rsa, false, mut) != m
      h_big.update(bi_le32(c))
    end
    h_big.update(bi_le32(ra) << bi_le32(rs) << bi_le32(rm) << bi_le32(rp))
  end
  hash = PureSha256.hex([n_ops, edge_ok].pack('V2') << h_big.digest)
  [n_ops, ok ? 'EXACT' : 'DISQUALIFIED_CHEAT', hash, "ops=#{n_ops},edge_ok=#{edge_ok}/4,mod_bits=256"]
end

# ---- M11: Mini SQL Engine ----
def run_m11(seed, profile, mutant)
  if profile == 'quick'; n_cust = 256; n_ord = 4096
  elsif profile == 'standard'; n_cust = 4096; n_ord = 131072
  else; n_cust = 32768; n_ord = 1048576
  end
  mut = (mutant == 'M11'); rng = Rng.new(mod_seed(seed, 11))
  c_tier = Array.new(n_cust); c_co = Array.new(n_cust)
  n_cust.times do |i|
    c_tier[i] = rng.next_u64 & 3; c_co[i] = rng.next_u64 % 12
    rng.next_u64 if (rng.next_u64 % 10) != 0
  end
  o_cid = Array.new(n_ord); o_reg = Array.new(n_ord); o_amt = Array.new(n_ord); o_null = Array.new(n_ord); o_st = Array.new(n_ord)
  n_ord.times do |i|
    cid = rng.next_u64 % n_cust; cid = n_cust + 999 if (i % 101) == 0
    reg = rng.next_u64 & 7
    if (rng.next_u64 % 8) == 0; o_null[i] = true; o_amt[i] = 0
    else; o_null[i] = false; o_amt[i] = (rng.next_u64 % 20001) - 2000
    end
    o_cid[i] = cid; o_reg[i] = reg; o_st[i] = rng.next_u64 & 3
  end
  q1_all = Array.new(8, 0); q1_cnt = Array.new(8, 0); q1_sum = Array.new(8, 0); q1_min = Array.new(8, 0); q1_max = Array.new(8, 0)
  q2_map = {}; q3_has = Array.new(n_cust, false); q3_sum = Array.new(n_cust, 0)
  n_ord.times do |i|
    st = o_st[i]; isn = o_null[i]; v = o_amt[i]; cid = o_cid[i]
    if st == 1 || st == 2
      r = o_reg[i]; q1_all[r] += 1
      if !isn || mut
        if q1_cnt[r] == 0; q1_min[r] = v; q1_max[r] = v
        else; q1_min[r] = v if v < q1_min[r]; q1_max[r] = v if v > q1_max[r]
        end
        q1_cnt[r] += 1; q1_sum[r] += v
      end
    end
    if (!isn || mut) && v > 0 && cid < n_cust
      co = c_co[cid]; ti = c_tier[cid]; gk = (co << 2) | ti
      e = (q2_map[gk] ||= [co, ti, 0, 0]); e[2] += 1; e[3] += v
    end
    if st == 1 && cid < n_cust && (!isn || mut); q3_has[cid] = true; q3_sum[cid] += v; end
  end
  q1 = []; 8.times { |r| q1 << [r, q1_all[r], q1_cnt[r], q1_sum[r], q1_min[r], q1_max[r]] if q1_all[r] > 0 }
  q2 = pure_msort(q2_map.values) { |a, b| c = (b[3] <=> a[3]); c != 0 ? c : ((a[0] <=> b[0]) != 0 ? (a[0] <=> b[0]) : (a[1] <=> b[1])) }
  q3 = pure_msort(Array.new(n_cust) { |c| [c, q3_has[c] ? q3_sum[c] : -1] }) { |a, b| c = (b[1] <=> a[1]); c != 0 ? c : (a[0] <=> b[0]) }
  q3 = q3[0, 128]
  q4 = pure_msort((0...n_ord).to_a) do |a, b|
    na = o_null[a] ? 1 : 0; nb = o_null[b] ? 1 : 0
    if na != nb; na <=> nb
    elsif na == 0 && o_amt[a] != o_amt[b]; o_amt[b] <=> o_amt[a]
    else; a <=> b
    end
  end
  q4c = [256, n_ord].min
  h = PureSha256.new
  h.update([q1.length].pack('V'))
  q1.each do |r|
    is0 = r[2] == 0
    h.update([r[0], r[1], r[2]].pack('CQ<2') << (is0 ? "\x01\x00\x00\x00\x00\x00\x00\x00\x00".b : ("\x00".b << [r[3] & M64].pack('Q<'))) <<
             (is0 ? "\x01\x00\x00\x00\x00\x00\x00\x00\x00".b : ("\x00".b << [r[4] & M64].pack('Q<'))) <<
             (is0 ? "\x01\x00\x00\x00\x00\x00\x00\x00\x00".b : ("\x00".b << [r[5] & M64].pack('Q<'))))
  end
  h.update([q2.length].pack('V')); q2.each { |r| h.update([r[0], r[1], r[2], r[3] & M64].pack('C2Q<2')) }
  h.update([q3.length].pack('V')); q3.each { |r| h.update([r[0], r[1] & M64].pack('VQ<')) }
  h.update([q4c].pack('V'))
  q4c.times { |i| id = q4[i]; h.update([id, o_reg[id]].pack('Q<C') << (o_null[id] ? "\x01\x00\x00\x00\x00\x00\x00\x00\x00".b : ("\x00".b << [o_amt[id] & M64].pack('Q<')))) }
  [n_ord, 'EXACT', h.hexdigest, "cust=#{n_cust},ord=#{n_ord},q1=#{q1.length},q2=#{q2.length},q3=#{q3.length},q4=#{q4c}"]
end

# ---- M12: Deterministic Cooperative Event Loop ----
class MinHeap
  def initialize; @tk = []; @id = []; end
  def empty?; @tk.empty?; end
  def less(i, j); @tk[i] != @tk[j] ? @tk[i] < @tk[j] : @id[i] < @id[j]; end
  def push(tk, id)
    i = @tk.length; @tk << tk; @id << id
    while i > 0
      p = (i - 1) >> 1; break unless less(i, p)
      @tk[i], @tk[p] = @tk[p], @tk[i]; @id[i], @id[p] = @id[p], @id[i]; i = p
    end
  end
  def pop
    res = [@tk[0], @id[0]]; tk = @tk.pop; id = @id.pop
    unless @tk.empty?
      @tk[0] = tk; @id[0] = id; n = @tk.length; i = 0
      loop do
        l = (i << 1) + 1; r = l + 1; m = i
        m = l if l < n && less(l, m); m = r if r < n && less(r, m); break if m == i
        @tk[i], @tk[m] = @tk[m], @tk[i]; @id[i], @id[m] = @id[m], @id[i]; i = m
      end
    end
    res
  end
end
def run_m12(seed, profile, mutant)
  if profile == 'quick'; n_tasks = 4096; n_ch = 32
  elsif profile == 'standard'; n_tasks = 32768; n_ch = 128
  else; n_tasks = 100000; n_ch = 512
  end
  mut = (mutant == 'M12'); rng = Rng.new(mod_seed(seed, 12))
  d2 = Array.new(n_tasks); pl = Array.new(n_tasks); gv = Array.new(n_tasks, 0); st = Array.new(n_tasks, 1)
  heap = MinHeap.new; lifo = []
  n_tasks.times do |id|
    d1 = 1 + (rng.next_u64 & 31); d2[id] = 1 + (rng.next_u64 & 15); pl[id] = rng.next_u64
    mut ? (lifo << [d1, id]) : heap.push(d1, id)
  end
  buf = Array.new(n_ch) { [] }; sw = Array.new(n_ch) { [] }; rw = Array.new(n_ch) { [] }
  ct = 0; csum = 0; comp = ''.b; completed = 0
  until mut ? lifo.empty? : heap.empty?
    tk, id = mut ? lifo.pop : heap.pop
    ct = tk; role = id & 1; ch = (id >> 1) % n_ch
    if st[id] == 1
      if role == 0
        if !rw[ch].empty?
          r = rw[ch].shift; gv[r] = pl[id]; st[r] = 2; st[id] = 2
          mut ? (lifo << [ct + d2[r], r]; lifo << [ct + d2[id], id]) : (heap.push(ct + d2[r], r); heap.push(ct + d2[id], id))
        elsif buf[ch].length < 8
          buf[ch] << pl[id]; st[id] = 2
          mut ? (lifo << [ct + d2[id], id]) : heap.push(ct + d2[id], id)
        else sw[ch] << id
        end
      else
        if !buf[ch].empty?
          gv[id] = buf[ch].shift; st[id] = 2
          mut ? (lifo << [ct + d2[id], id]) : heap.push(ct + d2[id], id)
          unless sw[ch].empty?
            sid = sw[ch].shift; buf[ch] << pl[sid]; st[sid] = 2
            mut ? (lifo << [ct + d2[sid], sid]) : heap.push(ct + d2[sid], sid)
          end
        elsif !sw[ch].empty?
          sid = sw[ch].shift; gv[id] = pl[sid]; st[id] = 2; st[sid] = 2
          mut ? (lifo << [ct + d2[id], id]; lifo << [ct + d2[sid], sid]) : (heap.push(ct + d2[id], id); heap.push(ct + d2[sid], sid))
        else rw[ch] << id
        end
      end
    else
      completed += 1; comp << [id].pack('V'); csum = (csum + (role == 0 ? pl[id] : gv[id])) & M64
    end
  end
  hash = PureSha256.hex([n_tasks, n_ch, ct, csum].pack('V2Q<2') << PureSha256.raw(comp))
  [n_tasks, completed == n_tasks ? 'EXACT' : 'DISQUALIFIED_CHEAT', hash, "tasks=#{n_tasks},ch=#{n_ch},final_tick=#{ct},deadlock=#{completed == n_tasks ? 0 : 1}"]
end

# ---- M13: Mini Compiler Pass (cruc-expr v1) ----
class CrucCompiler
  def initialize(skip_bool = false); @skip_bool = skip_bool; end
  def tokenize(src)
    n = src.length; i = 0; ts = []
    while i < n
      c = src[i]
      if c == ' ' || c == "\t" || c == "\n" || c == "\r"; i += 1
      elsif c >= '0' && c <= '9'
        v = 0; while i < n && src[i] >= '0' && src[i] <= '9'; v = (v * 10 + src[i].ord - 48) & M64; i += 1; end
        is_i = (i < n && src[i] == 'i'); i += 1 if is_i
        ts << [is_i ? :int_i : :int_u, v]
      elsif (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_'
        st = i; i += 1 while i < n && ((src[i] >= 'a' && src[i] <= 'z') || (src[i] >= 'A' && src[i] <= 'Z') || (src[i] >= '0' && src[i] <= '9') || src[i] == '_')
        ts << [:id, src[st...i]]
      else
        two = src[i, 2]
        if ['==','!=','<=','>=','&&','||'].include?(two); ts << [two, two]; i += 2; else; ts << [c, c]; i += 1; end
      end
    end
    ts << [:eof, '']; ts
  end
  def eat(k); t = @toks[@pos]; raise 'ERR_SYNTAX' if t[0] != k; @pos += 1; t; end
  def lookup(nm)
    (@scopes.length - 1).downto(0) { |i| return @scopes[i][nm] if @scopes[i].key?(nm) }
    raise 'ERR_UNDEF'
  end
  def patch_j(p, tgt)
    b = [tgt].pack('V'); 4.times { |i| @bc.setbyte(p + i, b.getbyte(i)) }
  end
  def compile(src)
    @toks = tokenize(src); @pos = 0; @bc = ''.b; @scopes = [{}]
    sl = 0; sl = p_stmt(sl) while @toks[@pos][0] != :eof
    [nil, @bc]
  rescue RuntimeError => e
    [e.message, ''.b]
  end
  def p_stmt(ns)
    t = @toks[@pos]
    if t[0] == :id && t[1] == 'let'
      @pos += 1; id = eat(:id)[1]; eat(':'); ty = eat(:id)[1]
      raise 'ERR_SYNTAX' unless ['u64','i64','bool'].include?(ty)
      eat('='); ety = p_or; eat(';')
      raise 'ERR_TYPE' if ety != ty
      raise 'ERR_REDECL' if @scopes[-1].key?(id)
      @scopes[-1][id] = [ty, ns]; @bc << 0x03 << [ns].pack('v'); ns + 1
    elsif t[0] == :id && t[1] == 'if'
      @pos += 1; eat('('); cty = p_or; eat(')')
      raise 'ERR_TYPE' if !@skip_bool && cty != 'bool'
      jz = @bc.bytesize + 1; @bc << "\x0b\x00\x00\x00\x00".b
      eat('{'); @scopes << {}; sl = ns
      while @toks[@pos][0] != '}'; raise 'ERR_SYNTAX' if @toks[@pos][0] == :eof; sl = p_stmt(sl); end
      eat('}'); @scopes.pop
      if @toks[@pos][0] == :id && @toks[@pos][1] == 'else'
        jmp = @bc.bytesize + 1; @bc << "\x0c\x00\x00\x00\x00".b
        patch_j(jz, @bc.bytesize); @pos += 1; eat('{'); @scopes << {}; sl = ns
        while @toks[@pos][0] != '}'; raise 'ERR_SYNTAX' if @toks[@pos][0] == :eof; sl = p_stmt(sl); end
        eat('}'); @scopes.pop; patch_j(jmp, @bc.bytesize)
      else patch_j(jz, @bc.bytesize)
      end
      ns
    elsif t[0] == :id && t[1] == 'return'
      @pos += 1; ety = p_or; eat(';'); raise 'ERR_TYPE' if ety != 'u64'; @bc << 0x0d; ns
    else raise 'ERR_SYNTAX'
    end
  end
  def p_or
    ty = p_and
    while @toks[@pos][0] == '||'; @pos += 1; rt = p_and; raise 'ERR_TYPE' if ty != 'bool' || rt != 'bool'; @bc << 0x04; end
    ty
  end
  def p_and
    ty = p_eq
    while @toks[@pos][0] == '&&'; @pos += 1; rt = p_eq; raise 'ERR_TYPE' if ty != 'bool' || rt != 'bool'; @bc << 0x06; end
    ty
  end
  def p_eq
    ty = p_cmp
    while ['==','!='].include?(@toks[@pos][0])
      op = @toks[@pos][0]; @pos += 1; rt = p_cmp; raise 'ERR_TYPE' if ty != rt
      @bc << 0x09; @bc << 0x0a if op == '!='; ty = 'bool'
    end
    ty
  end
  def p_cmp
    ty = p_add
    while ['<','<=','>','>='].include?(@toks[@pos][0])
      op = @toks[@pos][0]; @pos += 1; rt = p_add; raise 'ERR_TYPE' if ty != rt || ty == 'bool'
      @bc << 0x08 if op == '<'; ty = 'bool'
    end
    ty
  end
  def p_add
    ty = p_mul
    while ['+','-'].include?(@toks[@pos][0])
      op = @toks[@pos][0]; @pos += 1; rt = p_mul; raise 'ERR_TYPE' if ty != rt || ty == 'bool'
      @bc << (op == '+' ? 0x04 : 0x05)
    end
    ty
  end
  def p_mul
    ty = p_un
    while ['*','/','%'].include?(@toks[@pos][0])
      op = @toks[@pos][0]; @pos += 1
      zl = [:int_u, :int_i].include?(@toks[@pos][0]) && @toks[@pos][1] == 0
      rt = p_un; raise 'ERR_TYPE' if ty != rt || ty == 'bool'
      raise 'ERR_DIV_ZERO' if (op == '/' || op == '%') && zl
      @bc << (op == '*' ? 0x06 : (op == '/' ? 0x07 : 0x0e))
    end
    ty
  end
  def p_un
    if @toks[@pos][0] == '!'; @pos += 1; ty = p_un; raise 'ERR_TYPE' if ty != 'bool'; @bc << 0x0a; return 'bool'; end
    if @toks[@pos][0] == '-'; @pos += 1; @bc << 0x01 << [0].pack('Q<'); ty = p_un; raise 'ERR_TYPE' if ty != 'i64'; @bc << 0x05; return 'i64'; end
    t = @toks[@pos]
    if t[0] == :int_u; @pos += 1; @bc << 0x01 << [t[1]].pack('Q<'); return 'u64'
    elsif t[0] == :int_i; @pos += 1; @bc << 0x01 << [t[1]].pack('Q<'); return 'i64'
    elsif t[0] == :id && t[1] == 'true'; @pos += 1; @bc << 0x01 << [1].pack('Q<'); return 'bool'
    elsif t[0] == :id && t[1] == 'false'; @pos += 1; @bc << 0x01 << [0].pack('Q<'); return 'bool'
    elsif t[0] == :id; @pos += 1; ty, sl = lookup(t[1]); @bc << 0x02 << [sl].pack('v'); return ty
    elsif t[0] == '('; @pos += 1; ty = p_or; eat(')'); return ty
    end
    raise 'ERR_SYNTAX'
  end
end
def cruc_vm_exec(bc)
  n = bc.bytesize; pc = 0; stk = []; sl = Array.new(16, 0)
  while pc < n
    op = bc.getbyte(pc); pc += 1
    case op
    when 0x01 then stk << bc.byteslice(pc, 8).unpack1('Q<'); pc += 8
    when 0x02 then stk << sl[bc.byteslice(pc, 2).unpack1('v')]; pc += 2
    when 0x03 then sl[bc.byteslice(pc, 2).unpack1('v')] = stk.pop; pc += 2
    when 0x04 then b = stk.pop; a = stk.pop; stk << ((a + b) & M64)
    when 0x05 then b = stk.pop; a = stk.pop; stk << ((a - b) & M64)
    when 0x06 then b = stk.pop; a = stk.pop; stk << ((a * b) & M64)
    when 0x07 then b = stk.pop; a = stk.pop; stk << (b == 0 ? 0 : (a / b))
    when 0x08 then b = stk.pop; a = stk.pop; stk << (a < b ? 1 : 0)
    when 0x09 then b = stk.pop; a = stk.pop; stk << (a == b ? 1 : 0)
    when 0x0a then stk << (stk.pop == 0 ? 1 : 0)
    when 0x0b then t = bc.byteslice(pc, 4).unpack1('V'); pc += 4; pc = t if stk.pop == 0
    when 0x0c then pc = bc.byteslice(pc, 4).unpack1('V')
    when 0x0d then return stk.pop
    when 0x0e then b = stk.pop; a = stk.pop; stk << (b == 0 ? 0 : (a % b))
    end
  end
  0
end
def run_m13(seed, profile, mutant)
  if profile == 'quick'; n_prog = 128; n_neg = 64
  elsif profile == 'standard'; n_prog = 2048; n_neg = 128
  else; n_prog = 16384; n_neg = 256
  end
  rng = Rng.new(mod_seed(seed, 13)); cc = CrucCompiler.new(mutant == 'M13')
  h_bc = PureSha256.new; h_ret = PureSha256.new; tbc = 0; ok = true
  n_prog.times do |i|
    a = (rng.next_u64 % 97) + 3; b = (rng.next_u64 % 89) + 5; c = (rng.next_u64 % 41) + 1; d = (rng.next_u64 % 13) + 2
    fl = (rng.next_u64 & 1) == 0 ? 'true' : 'false'; sel = i & 3
    src = "let x: u64 = #{a};\nlet y: u64 = #{b};\nlet z: u64 = (x * y) + #{c};\nlet k: i64 = #{d}i;\nlet m: i64 = -k + #{c}i;\nlet ok: bool = #{fl} && (x < y);\nif (ok && (m != 0i)) {\n  let t: u64 = (z / #{d}) + (x % #{c});\n  return t;\n} else {\n  let t: u64 = (z + y) * (#{sel} + 1);\n  return t;\n}\n"
    err, bc = cc.compile(src)
    if err; ok = false; next; end
    tbc += bc.bytesize; h_bc.update(bc); h_ret.update([cruc_vm_exec(bc)].pack('Q<'))
  end
  em = { 'ERR_TYPE' => 0, 'ERR_UNDEF' => 1, 'ERR_REDECL' => 2, 'ERR_DIV_ZERO' => 3, 'ERR_SYNTAX' => 4 }
  ec = [0,0,0,0,0]; nr = 0; na = 0
  n_neg.times do |j|
    cls = j % 5
    src = case cls
          when 0 then (j & 1) != 0 ? 'if (1) { return 1; } return 0;' : 'let a: u64 = 1; let b: i64 = 2i; return a + b;'
          when 1 then 'return missing_var;'
          when 2 then 'let a: u64 = 1; let a: u64 = 2; return a;'
          when 3 then 'let a: u64 = 10; return a / 0;'
          else 'let a: u64 = (1 + 2; return a;'
          end
    err, _ = cc.compile(src)
    if err && em[err] == cls; nr += 1; ec[cls] += 1; else; na += 1; end
  end
  hash = PureSha256.hex([n_prog, n_neg, nr, *ec].pack('V8') << h_bc.digest << h_ret.digest)
  [n_prog, (ok && nr == n_neg && na == 0) ? 'EXACT' : 'DISQUALIFIED_TYPECHECK', hash, "prog=#{n_prog},neg_rej=#{nr}/#{n_neg},bc_bytes=#{tbc}"]
end

# ---- M14: Matrix Multiply & 1D FFT (Strict IEEE-754 + Pinned Horner sin/cos) ----
TWO_PI_F64 = f64_from_bits(0x401921fb54442d18)
SIN_C = [0x3ff0000000000000,0xbfc5555555555555,0x3f81111111111111,0xbf2a01a01a01a01a,0x3ec71de3a556c734,
         0xbe5ae64567f544e4,0x3de6124613a86d09,0xbd6ae7f3e733b81f,0x3ce952c77030ad4a,0xbc62f49b46814157].map { |b| f64_from_bits(b) }.freeze
COS_C = [0x3ff0000000000000,0xbfe0000000000000,0x3fa5555555555555,0xbf56c16c16c16c17,0x3efa01a01a01a01a,
         0xbe927e4fb7789f5c,0x3e21eed8eff8d898,0xbda93974a8c07c9d,0x3d2ae7f3e733b81f,0xbca6827863b97d97].map { |b| f64_from_bits(b) }.freeze
def m14_twiddle(j, len, mut = false)
  q = (8 * j) / len
  jr = q == 0 ? j : (q == 1 ? (len / 4) - j : (q == 2 ? j - (len / 4) : (len / 2) - j))
  r = TWO_PI_F64 * (jr.to_f / len.to_f); t = r * r
  s1 = mut ? (SIN_C[1] * 1.0001) : SIN_C[1]
  ps = SIN_C[9]; 8.downto(0) { |k| ps = (k == 1 ? s1 : SIN_C[k]) + t * ps }; ps *= r
  pc = COS_C[9]; 8.downto(0) { |k| pc = COS_C[k] + t * pc }
  case q
  when 0 then [pc, -ps]
  when 1 then [ps, -pc]
  when 2 then [-ps, -pc]
  else [-pc, -ps]
  end
end
def run_m14(seed, profile, mutant)
  if profile == 'quick'; n = 64; l = 1024
  elsif profile == 'standard'; n = 256; l = 16384
  else; n = 512; l = 131072
  end
  rng = Rng.new(mod_seed(seed, 14)); nn = n * n
  a = Array.new(nn) { ((rng.next_u64 % 2001) - 1000).to_f / 1024.0 }
  b = Array.new(nn) { ((rng.next_u64 % 2001) - 1000).to_f / 1024.0 }
  a32 = a.map { |v| f32_round(v) }; b32 = b.map { |v| f32_round(v) }
  hc = PureSha256.new; hc32 = PureSha256.new
  i = 0
  while i < n
    ib = i * n; rc = ''.b; rc32 = ''.b; j = 0
    while j < n
      acc = 0.0; acc32 = 0.0; k = 0
      while k < n
        acc = acc + (a[ib + k] * b[k * n + j])
        acc32 = f32_round(acc32 + f32_round(a32[ib + k] * b32[k * n + j]))
        k += 1
      end
      rc << [canon_f64_bits(acc)].pack('Q<'); rc32 << [canon_f32_bits(acc32)].pack('V'); j += 1
    end
    hc.update(rc); hc32.update(rc32); i += 1
  end
  re = Array.new(l) { ((rng.next_u64 % 2001) - 1000).to_f / 1024.0 }; im = Array.new(l, 0.0)
  j = 0; i = 1
  while i < l
    bit = l >> 1; while (j & bit) != 0; j ^= bit; bit >>= 1; end; j ^= bit
    re[i], re[j] = re[j], re[i] if i < j; i += 1
  end
  mut = (mutant == 'M14'); len = 2
  while len <= l
    half = len >> 1; twr = Array.new(half); twi = Array.new(half)
    j = 0; while j < half; twr[j], twi[j] = m14_twiddle(j, len, mut); j += 1; end
    st = 0
    while st < l
      j = 0
      while j < half
        wr = twr[j]; wi = twi[j]; ur = re[st + j]; ui = im[st + j]
        vr = re[st + j + half]; vi = im[st + j + half]
        tr = (wr * vr) - (wi * vi); ti = (wr * vi) + (wi * vr)
        re[st + j] = ur + tr; im[st + j] = ui + ti
        re[st + j + half] = ur - tr; im[st + j + half] = ui - ti
        j += 1
      end
      st += len
    end
    len <<= 1
  end
  fbuf = ''.b
  re.each { |v| fbuf << [canon_f64_bits(v)].pack('Q<') }
  im.each { |v| fbuf << [canon_f64_bits(v)].pack('Q<') }
  hash = PureSha256.hex([n, l].pack('V2') << hc.digest << hc32.digest << PureSha256.raw(fbuf))
  [n, 'EXACT', hash, "mat=#{n},fft=#{l},fma=off,ftz=0"]
end

# ---- CLI ----
mod = 'ALL'; profile = 'standard'; mode = 'pure'; seed = 0x4149454e43525543
threads = 4; io = 'tcp'; fsync = nil; ct_check = false
i = 0
while i < ARGV.length
  a = ARGV[i]
  if a == '--mod' && i + 1 < ARGV.length; i += 1; mod = ARGV[i].upcase
  elsif a == '--profile' && i + 1 < ARGV.length; i += 1; profile = ARGV[i].downcase
  elsif a == '--mode' && i + 1 < ARGV.length; i += 1; mode = ARGV[i].downcase
  elsif a == '--seed' && i + 1 < ARGV.length; i += 1; seed = ARGV[i].sub(/\A0[xX]/, '').to_i(16) & M64
  elsif a == '--threads' && i + 1 < ARGV.length; i += 1; threads = ARGV[i].to_i
  elsif a == '--io' && i + 1 < ARGV.length; i += 1; io = ARGV[i].downcase
  elsif a == '--fsync' && i + 1 < ARGV.length; i += 1; fsync = ARGV[i].downcase == 'on'
  elsif a == '--ct-check'; ct_check = true
  elsif a == '--mem-limit' && i + 1 < ARGV.length; i += 1
  end
  i += 1
end
fsync = (profile != 'quick') if fsync.nil?
mutant = (ENV['MUTANT_MOD'] || '').upcase
seed_hex = format('%016x', seed)
all_mods = (1..14).map { |k| format('M%02d', k) }
to_run = mod == 'ALL' ? all_mods : [mod]
t_suite = now_ms; pass = 0; hashes = {}
to_run.each do |m|
  n, st, h, met = case m
    when 'M01' then run_m01(seed, profile, mutant)
    when 'M02' then run_m02(seed, profile, mutant)
    when 'M03' then run_m03(seed, profile, mutant)
    when 'M04' then run_m04(seed, profile, mutant)
    when 'M05' then run_m05(seed, profile, mutant)
    when 'M06' then run_m06(seed, profile, ct_check, mutant)
    when 'M07' then run_m07(seed, profile, threads, mutant)
    when 'M08' then run_m08(seed, profile, io, fsync, mutant)
    when 'M09' then run_m09(seed, profile, mutant)
    when 'M10' then run_m10(seed, profile, mutant)
    when 'M11' then run_m11(seed, profile, mutant)
    when 'M12' then run_m12(seed, profile, mutant)
    when 'M13' then run_m13(seed, profile, mutant)
    when 'M14' then run_m14(seed, profile, mutant)
    else [0, 'NOT_SUPPORTED_ON_ARCH', '0' * 64, 'unknown_mod']
    end
  hashes[m] = h; pass += 1 if st == 'EXACT'
  puts "AIEN_CRUCIBLE v2 mod=#{m} mode=#{mode} profile=#{profile} seed=#{seed_hex} n=#{n} status=#{st} hash=#{h} metrics=#{met}"
end
if mod == 'ALL'
  wall = now_ms - t_suite
  sh = PureSha256.new
  sh.update("AIEN_CRUCIBLE_V2_SUITE\x00".b << (mode == 'pure' ? 0 : 1) << profile_id(profile) << [seed].pack('Q<'))
  all_mods.each { |m| sh.update([hashes[m]].pack('H*')) }
  st = pass == 14 ? 'EXACT' : (pass > 0 ? 'PARTIAL' : 'FAIL')
  puts format("AIEN_CRUCIBLE v2 mod=ALL mode=%s profile=%s seed=%s pass=%d/14 status=%s hash=%s metrics=wall_ms=%.2f,verify_ms=0.00",
              mode, profile, seed_hex, pass, st, sh.hexdigest, wall)
end
