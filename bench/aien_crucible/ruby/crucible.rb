# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# AIEN Crucible v1.0 - Ruby competitor (zero external gems/libraries).
# Run: ruby crucible.rb [N_FRAMES]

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

M32 = 0xffffffff
M64 = 0xffffffffffffffff
C_GAMMA = 0x9e3779b97f4a7c15
C_M1    = 0xbf58476d1ce4e5b9
C_M2    = 0x94d049bb133111eb
E2M1 = [
  0,2,4,6,8,12,16,24,
  0,M64-1,M64-3,M64-5,M64-7,M64-11,M64-15,M64-23
].freeze

$sh_w = Array.new(64, 0)
$sh_h = Array.new(8, 0)
$sh_pad = Array.new(128, 0)

def rotr32(x, n)
  ((x >> n) | ((x << (32 - n)) & M32)) & M32
end

def sha256_compress(data, off)
  w = $sh_w; h = $sh_h
  i = 0
  while i < 16
    o = off + (i << 2)
    w[i] = ((data[o] << 24) | (data[o+1] << 16) | (data[o+2] << 8) | data[o+3]) & M32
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

def sha256_bytes(data, n, out, out_off)
  $sh_h[0]=0x6a09e667; $sh_h[1]=0xbb67ae85; $sh_h[2]=0x3c6ef372; $sh_h[3]=0xa54ff53a
  $sh_h[4]=0x510e527f; $sh_h[5]=0x9b05688c; $sh_h[6]=0x1f83d9ab; $sh_h[7]=0x5be0cd19
  full = n >> 6
  i = 0
  while i < full
    sha256_compress(data, i << 6)
    i += 1
  end
  pad = $sh_pad
  pad.fill(0)
  rem = n & 63
  base = full << 6
  i = 0
  while i < rem
    pad[i] = data[base + i]
    i += 1
  end
  pad[rem] = 0x80
  blks = rem >= 56 ? 2 : 1
  bits = n * 8
  lp = blks * 64 - 8
  i = 0
  while i < 8
    pad[lp + i] = (bits >> ((7 - i) * 8)) & 255
    i += 1
  end
  i = 0
  while i < blks
    sha256_compress(pad, i << 6)
    i += 1
  end
  i = 0
  while i < 8
    v = $sh_h[i]
    out[out_off + i*4]   = (v >> 24) & 255
    out[out_off + i*4+1] = (v >> 16) & 255
    out[out_off + i*4+2] = (v >> 8) & 255
    out[out_off + i*4+3] = v & 255
    i += 1
  end
end

def sm64_mix(z)
  z = ((z ^ (z >> 30)) * C_M1) & M64
  z = ((z ^ (z >> 27)) * C_M2) & M64
  (z ^ (z >> 31)) & M64
end

def clz64(x)
  64 - x.bit_length
end

def ctz64(x)
  (x & -x).bit_length - 1
end

def put_u64_le(dst, off, v)
  dst[off]     = v & 255
  dst[off + 1] = (v >> 8) & 255
  dst[off + 2] = (v >> 16) & 255
  dst[off + 3] = (v >> 24) & 255
  dst[off + 4] = (v >> 32) & 255
  dst[off + 5] = (v >> 40) & 255
  dst[off + 6] = (v >> 48) & 255
  dst[off + 7] = (v >> 56) & 255
end

def get_bits(pay, bp, nb)
  bi = bp >> 3
  sh = bp & 7
  v = pay[bi] | (pay[bi + 1] << 8) | (pay[bi + 2] << 16)
  (v >> sh) & ((1 << nb) - 1)
end

$vm_op = Array.new(16, 0)
$vm_im = Array.new(16, 0)
def run_vm16(kh, kl)
  op = $vm_op; im = $vm_im
  x = kh ^ kl
  i = 0
  while i < 8
    op[i]     = (kh >> (i * 8)) & 15
    op[i + 8] = (kl >> (i * 8)) & 15
    iv = (x >> (i * 4)) & 255
    im[i] = iv
    im[i + 8] = iv
    i += 1
  end
  op[15] = 15
  r0 = kh; r1 = kl
  r2 = r0 ^ ((2 * C_GAMMA) & M64); r3 = r1 ^ ((3 * C_GAMMA) & M64)
  r4 = r2 ^ ((4 * C_GAMMA) & M64); r5 = r3 ^ ((5 * C_GAMMA) & M64)
  r6 = r4 ^ ((6 * C_GAMMA) & M64); r7 = r5 ^ ((7 * C_GAMMA) & M64)
  ip = 0; steps = 0
  while steps < 64
    o = op[ip & 15]
    imm = im[ip & 15]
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

def sort128(kh, kl, m)
  return if m <= 1
  q_lo = [0]; q_hi = [m - 1]; sp = 1
  while sp > 0
    sp -= 1
    lo = q_lo[sp]; hi = q_hi[sp]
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
      ph = kh[mid]; pl = kl[mid]
      i = lo; j = hi
      loop do
        i += 1 while kh[i] < ph || (kh[i] == ph && kl[i] < pl)
        j -= 1 while kh[j] > ph || (kh[j] == ph && kl[j] > pl)
        break if i >= j
        kh[i], kh[j] = kh[j], kh[i]; kl[i], kl[j] = kl[j], kl[i]
        i += 1; j -= 1
      end
      if j - lo < hi - j
        if j + 1 < hi
          q_lo[sp] = j + 1; q_hi[sp] = hi; sp += 1
        end
        hi = j
      else
        if lo < j
          q_lo[sp] = lo; q_hi[sp] = j; sp += 1
        end
        lo = j + 1
      end
    end
    k = lo + 1
    while k <= hi
      th = kh[k]; tl = kl[k]; j = k
      while j > lo && (kh[j - 1] > th || (kh[j - 1] == th && kl[j - 1] > tl))
        kh[j] = kh[j - 1]; kl[j] = kl[j - 1]; j -= 1
      end
      kh[j] = th; kl[j] = tl
      k += 1
    end
  end
end

n_frames = ARGV[0] ? ARGV[0].to_i : 262144
peq = Array.new(256, 0)
seed = 0x4149454e43525543
256.times do |i|
  seed = (seed + C_GAMMA) & M64
  peq[i] = sm64_mix(seed)
end

key_hi = []
key_lo = []
pay = Array.new(256, 0)
dec = Array.new(16, 0)
m_valid = 0; f_ovf = 0; f_oob = 0; f_tag = 0

f = 0
while f < n_frames
  seed = (seed + C_GAMMA) & M64
  w0 = sm64_mix(seed)
  wi = 0
  while wi < 31
    seed = (seed + C_GAMMA) & M64
    put_u64_le(pay, wi * 8, sm64_mix(seed))
    wi += 1
  end
  hdr_off = w0 & 15
  hdr_len = 64 + ((w0 >> 4) & 127)
  hdr_tag = (w0 >> 12) & 3
  if (f % 17) == 3
    hdr_off = 0xfffffffffffffff8; hdr_len = 24; hdr_tag = 1
  elsif (f % 19) == 5
    hdr_off = 200; hdr_len = 80; hdr_tag = 2
  elsif (f % 23) == 7
    hdr_tag = 4 + (f & 3)
  end

  if hdr_off > M64 - hdr_len
    f_ovf += 1; f += 1; next
  end
  hdr_end = hdr_off + hdr_len
  if hdr_end > 248
    f_oob += 1; f += 1; next
  end
  if hdr_tag >= 4
    f_tag += 1; f += 1; next
  end

  bp = hdr_off * 8 + (f & 7)
  rans = 65536 | pay[hdr_off] | (pay[hdr_off + 1] << 8)
  rpos = hdr_off + 2
  s1 = hdr_tag
  i = 0
  while i < 16
    flg = get_bits(pay, bp, 1); bp += 1
    nib = get_bits(pay, bp, 4); bp += 4
    q = ctz64(nib | 16)
    r4 = get_bits(pay, bp, 4); bp += 4
    rice = (q << 4) | r4
    rlow = rans & 4095
    sym = rlow >> 8
    rans = 256 * (rans >> 12) + (rlow - (sym << 8))
    while rans < 65536
      rpos = hdr_off if rpos >= hdr_end
      rans = (rans << 8) | pay[rpos]
      rpos += 1
    end
    db = (rice ^ (sym << 4) ^ (flg * 90)) & 255
    dec[i] = db
    s1 = (((s1 * 1315423911) & M64) ^ db ^ (rans & 255)) & M64
    i += 1
  end

  pv = M64; mv = 0; sc = 64; cls = 0
  p = hdr_off
  while p < hdr_end
    b = pay[p]
    eqv = peq[b]
    xv = eqv | mv
    xh = ((((eqv & pv) + pv) & M64) ^ pv) | eqv
    ph = mv | ((~(xh | pv)) & M64)
    mh = pv & xh
    if ((ph >> 63) & 1) != 0
      sc = (sc + 1) & M64
    elsif ((mh >> 63) & 1) != 0
      sc = (sc - 1) & M64
    end
    ph = ((ph << 1) | 1) & M64
    mh = (mh << 1) & M64
    pv = mh | ((~(xv | ph)) & M64)
    mv = ph & xv
    cls = (((cls << 5) & M64) ^ cls ^ b ^ (b >> 4)) & M64
    p += 1
  end
  s3 = (pv ^ mv ^ ((sc * C_GAMMA) & M64) ^ cls) & M64

  shift = pay[hdr_off] & 7
  dot = 0
  base = hdr_off + 2
  i = 0
  while i < 16
    pb = pay[base + i]
    j0 = i * 2; j1 = j0 + 1
    a0 = ((dec[j0 & 15] ^ ((j0 * 17) & 255)) - 128) & M64
    a1 = ((dec[j1 & 15] ^ ((j1 * 17) & 255)) - 128) & M64
    dot = (dot + (((E2M1[pb & 15] << shift) & M64) * a0) + (((E2M1[pb >> 4] << shift) & M64) * a1)) & M64
    i += 1
  end
  qv = (dot ^ s1) & 65535
  pv4 = (s3 ^ hdr_len) & 65535
  4.times do
    pv4 = (pv4 - (qv >> 2)) & M64
    qv = (qv + (pv4 >> 1) + (dot & 63)) & M64
  end
  s4 = (dot ^ ((qv * C_M1) & M64) ^ ((pv4 * C_M2) & M64)) & M64
  key_hi[m_valid] = s1 ^ s3
  key_lo[m_valid] = s4 ^ ((f << 32) | hdr_len)
  m_valid += 1
  f += 1
end

f_cyc = 0; s5_gh = 0
if m_valid > 0
  g_next = Array.new(m_valid) { |k| (key_hi[k] ^ key_lo[k]) % m_valid }
  g_state = Array.new(m_valid, 0)
  g_stk = Array.new(m_valid, 0)
  u = 0
  while u < m_valid
    if g_state[u] == 0
      sp = 0; cur = u
      while g_state[cur] == 0
        g_state[cur] = 1
        g_stk[sp] = cur; sp += 1
        cur = g_next[cur]
      end
      if g_state[cur] == 1
        cnode = cur; clen = 0
        loop do
          clen += 1
          s5_gh = (s5_gh + ((cnode * C_GAMMA) & M64)) & M64
          cnode = g_next[cnode]
          break if cnode == cur
        end
        f_cyc += clen
      end
      while sp > 0
        sp -= 1
        g_state[g_stk[sp]] = 2
      end
    end
    u += 1
  end
  sort128(key_hi, key_lo, m_valid)
end

s6_xor = 0
k = 0
while k < m_valid
  vo = run_vm16(key_hi[k], key_lo[k])
  key_lo[k] ^= vo
  s6_xor ^= vo
  k += 1
end

n_blks = (m_valid + 63) / 64
sh_leaf = Array.new(64 + n_blks * 32, 0)
put_u64_le(sh_leaf, 0,  n_frames)
put_u64_le(sh_leaf, 8,  m_valid)
put_u64_le(sh_leaf, 16, f_ovf)
put_u64_le(sh_leaf, 24, f_oob)
put_u64_le(sh_leaf, 32, f_tag)
put_u64_le(sh_leaf, 40, f_cyc)
put_u64_le(sh_leaf, 48, s5_gh)
put_u64_le(sh_leaf, 56, s6_xor)

blk = Array.new(1024, 0)
b = 0
while b < n_blks
  base = b * 64
  j = 0
  while j < 64
    idx = base + j
    if idx < m_valid
      put_u64_le(blk, j * 16,     key_hi[idx])
      put_u64_le(blk, j * 16 + 8, key_lo[idx])
    else
      blk.fill(0, j * 16, 16)
    end
    j += 1
  end
  sha256_bytes(blk, 1024, sh_leaf, 64 + b * 32)
  b += 1
end

root = Array.new(32, 0)
sha256_bytes(sh_leaf, sh_leaf.length, root, 0)
hex = root.map { |x| format('%02x', x) }.join
printf("AIEN_CRUCIBLE v1 n=%d valid=%d ovf=%d oob=%d tag=%d cyc=%d root=%s\n",
  n_frames, m_valid, f_ovf, f_oob, f_tag, f_cyc, hex)
