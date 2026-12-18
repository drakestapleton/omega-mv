-- AIEN Crucible v1.0 - Lua 5.4 competitor (zero external modules).
-- Run: lua crucible.lua [N_FRAMES]

local SH_K = {
  0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
  0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
  0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
  0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
  0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
  0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
  0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
  0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
}

local C_GAMMA = 0x9e3779b97f4a7c15
local C_M1    = 0xbf58476d1ce4e5b9
local C_M2    = 0x94d049bb133111eb
local U64_MAX = 0xffffffffffffffff
local ult = math.ult

local E2M1 = {0,2,4,6,8,12,16,24, 0,-2,-4,-6,-8,-12,-16,-24}

local sh_w = {}
local sh_h = {}
local sh_pad = {}
for i = 1, 128 do sh_pad[i] = 0 end

local function rotr32(x, n)
  return ((x >> n) | ((x << (32 - n)) & 0xffffffff)) & 0xffffffff
end

local function sha256_compress(data, off)
  for i = 1, 16 do
    local o = off + (i - 1) * 4
    sh_w[i] = ((data[o + 1] << 24) | (data[o + 2] << 16) | (data[o + 3] << 8) | data[o + 4]) & 0xffffffff
  end
  for i = 17, 64 do
    local w15 = sh_w[i - 15]
    local w2  = sh_w[i - 2]
    local s0 = rotr32(w15, 7) ~ rotr32(w15, 18) ~ (w15 >> 3)
    local s1 = rotr32(w2, 17) ~ rotr32(w2, 19) ~ (w2 >> 10)
    sh_w[i] = (sh_w[i - 16] + s0 + sh_w[i - 7] + s1) & 0xffffffff
  end
  local a, b, c, d, e, f, g, hv = sh_h[1], sh_h[2], sh_h[3], sh_h[4], sh_h[5], sh_h[6], sh_h[7], sh_h[8]
  for i = 1, 64 do
    local s1 = rotr32(e, 6) ~ rotr32(e, 11) ~ rotr32(e, 25)
    local ch = (e & f) ~ ((~e & 0xffffffff) & g)
    local t1 = (hv + s1 + ch + SH_K[i] + sh_w[i]) & 0xffffffff
    local s0 = rotr32(a, 2) ~ rotr32(a, 13) ~ rotr32(a, 22)
    local maj = (a & b) ~ (a & c) ~ (b & c)
    local t2 = (s0 + maj) & 0xffffffff
    hv = g; g = f; f = e; e = (d + t1) & 0xffffffff
    d = c; c = b; b = a; a = (t1 + t2) & 0xffffffff
  end
  sh_h[1] = (sh_h[1] + a) & 0xffffffff; sh_h[2] = (sh_h[2] + b) & 0xffffffff
  sh_h[3] = (sh_h[3] + c) & 0xffffffff; sh_h[4] = (sh_h[4] + d) & 0xffffffff
  sh_h[5] = (sh_h[5] + e) & 0xffffffff; sh_h[6] = (sh_h[6] + f) & 0xffffffff
  sh_h[7] = (sh_h[7] + g) & 0xffffffff; sh_h[8] = (sh_h[8] + hv) & 0xffffffff
end

local function sha256_bytes(data, n, out, out_off)
  sh_h[1]=0x6a09e667; sh_h[2]=0xbb67ae85; sh_h[3]=0x3c6ef372; sh_h[4]=0xa54ff53a
  sh_h[5]=0x510e527f; sh_h[6]=0x9b05688c; sh_h[7]=0x1f83d9ab; sh_h[8]=0x5be0cd19
  local full = n >> 6
  for i = 0, full - 1 do sha256_compress(data, i << 6) end
  for i = 1, 128 do sh_pad[i] = 0 end
  local rem = n & 63
  local base = full << 6
  for i = 1, rem do sh_pad[i] = data[base + i] end
  sh_pad[rem + 1] = 0x80
  local blks = (rem >= 56) and 2 or 1
  local bits = n * 8
  local lp = blks * 64 - 8
  for i = 0, 7 do sh_pad[lp + i + 1] = (bits >> ((7 - i) * 8)) & 255 end
  for i = 0, blks - 1 do sha256_compress(sh_pad, i << 6) end
  for i = 1, 8 do
    local v = sh_h[i]
    local o = out_off + (i - 1) * 4
    out[o + 1] = (v >> 24) & 255
    out[o + 2] = (v >> 16) & 255
    out[o + 3] = (v >> 8) & 255
    out[o + 4] = v & 255
  end
end

local function sm64_mix(z)
  z = (z ~ (z >> 30)) * C_M1
  z = (z ~ (z >> 27)) * C_M2
  return z ~ (z >> 31)
end

local function clz64(x)
  local n = 0
  if (x & 0xffffffff00000000) == 0 then n = n + 32; x = x << 32 end
  if (x & 0xffff000000000000) == 0 then n = n + 16; x = x << 16 end
  if (x & 0xff00000000000000) == 0 then n = n + 8;  x = x << 8  end
  if (x & 0xf000000000000000) == 0 then n = n + 4;  x = x << 4  end
  if (x & 0xc000000000000000) == 0 then n = n + 2;  x = x << 2  end
  if (x & 0x8000000000000000) == 0 then n = n + 1 end
  return n
end

local function ctz64(x)
  local n = 0
  if (x & 0x00000000ffffffff) == 0 then n = n + 32; x = x >> 32 end
  if (x & 0x000000000000ffff) == 0 then n = n + 16; x = x >> 16 end
  if (x & 0x00000000000000ff) == 0 then n = n + 8;  x = x >> 8  end
  if (x & 0x000000000000000f) == 0 then n = n + 4;  x = x >> 4  end
  if (x & 0x0000000000000003) == 0 then n = n + 2;  x = x >> 2  end
  if (x & 0x0000000000000001) == 0 then n = n + 1 end
  return n
end

local function u64_mod(x, m)
  if x >= 0 then return x % m end
  return ((((x >> 1) % m) * 2) + (x & 1)) % m
end

local function put_u64_le(dst, off, v)
  for i = 0, 7 do dst[off + i + 1] = (v >> (i * 8)) & 255 end
end

local function get_bits(pay, bp, nb)
  local bi = (bp >> 3) + 1
  local sh = bp & 7
  local v = pay[bi] | (pay[bi + 1] << 8) | (pay[bi + 2] << 16)
  return (v >> sh) & ((1 << nb) - 1)
end

local vm_op = {}
local vm_im = {}
local function run_vm16(kh, kl)
  local x = kh ~ kl
  for i = 0, 7 do
    vm_op[i + 1] = (kh >> (i * 8)) & 15
    vm_op[i + 9] = (kl >> (i * 8)) & 15
    local iv = (x >> (i * 4)) & 255
    vm_im[i + 1] = iv
    vm_im[i + 9] = iv
  end
  vm_op[16] = 15
  local r0, r1 = kh, kl
  local r2 = r0 ~ (2 * C_GAMMA)
  local r3 = r1 ~ (3 * C_GAMMA)
  local r4 = r2 ~ (4 * C_GAMMA)
  local r5 = r3 ~ (5 * C_GAMMA)
  local r6 = r4 ~ (6 * C_GAMMA)
  local r7 = r5 ~ (7 * C_GAMMA)
  local ip = 0
  for _ = 1, 64 do
    local idx = (ip & 15) + 1
    local o = vm_op[idx]
    local imm = vm_im[idx]
    if o == 0 then r0 = r0 + r1 + imm; ip = ip + 1
    elseif o == 1 then r1 = (r1 - r2) ~ imm; ip = ip + 1
    elseif o == 2 then local s = (imm & 31) + 1; local t = r2 ~ r3; r2 = (t << s) | (t >> (64 - s)); ip = ip + 1
    elseif o == 3 then local s = (imm & 31) + 1; local t = r3 + r4; r3 = (t >> s) | (t << (64 - s)); ip = ip + 1
    elseif o == 4 then r4 = r4 * (r5 | 1); ip = ip + 1
    elseif o == 5 then r5 = (r5 ~ (r6 >> (imm & 7))) + imm; ip = ip + 1
    elseif o == 6 then r6 = r6 + (r7 & 65535) + imm; ip = ip + 1
    elseif o == 7 then r7 = (r7 ~ r0) + clz64(r1 | 1); ip = ip + 1
    elseif o == 8 then r0 = (r0 ~ r4) + ctz64(r2 | 1); ip = ip + 1
    elseif o == 9 then r1 = r1 + (r3 ~ r6); ip = ip + 1
    elseif o == 10 then local t = r0; r0 = r2; r2 = r4; r4 = r6; r6 = t ~ imm; ip = ip + 1
    elseif o == 11 then local t = r1; r1 = r3; r3 = r5; r5 = r7; r7 = t + imm; ip = ip + 1
    elseif o == 12 then if ult(r0, r1) then r2 = r2 + imm else r2 = r2 ~ imm end; ip = ip + 1
    elseif o == 13 then r3 = (r3 ~ (r3 >> 17)) * C_M1; ip = ip + 1
    elseif o == 14 then if (r0 & 3) ~= 0 then ip = (ip + 1 + (imm & 3)) & 15 else ip = (ip + 1) & 15 end
    else break end
  end
  return r0 ~ r1 ~ r2 ~ r3 ~ r4 ~ r5 ~ r6 ~ r7
end

local function sort128(kh, kl, m)
  if m <= 1 then return end
  local q_lo, q_hi = {1}, {m}
  local sp = 1
  while sp > 0 do
    local lo, hi = q_lo[sp], q_hi[sp]
    sp = sp - 1
    while lo + 24 < hi do
      local mid = (lo + hi) >> 1
      if ult(kh[mid], kh[lo]) or (kh[mid] == kh[lo] and ult(kl[mid], kl[lo])) then
        kh[lo], kh[mid] = kh[mid], kh[lo]; kl[lo], kl[mid] = kl[mid], kl[lo]
      end
      if ult(kh[hi], kh[mid]) or (kh[hi] == kh[mid] and ult(kl[hi], kl[mid])) then
        kh[mid], kh[hi] = kh[hi], kh[mid]; kl[mid], kl[hi] = kl[hi], kl[mid]
        if ult(kh[mid], kh[lo]) or (kh[mid] == kh[lo] and ult(kl[mid], kl[lo])) then
          kh[lo], kh[mid] = kh[mid], kh[lo]; kl[lo], kl[mid] = kl[mid], kl[lo]
        end
      end
      local ph, pl = kh[mid], kl[mid]
      local i, j = lo, hi
      while true do
        while ult(kh[i], ph) or (kh[i] == ph and ult(kl[i], pl)) do i = i + 1 end
        while ult(ph, kh[j]) or (kh[j] == ph and ult(pl, kl[j])) do j = j - 1 end
        if i >= j then break end
        kh[i], kh[j] = kh[j], kh[i]; kl[i], kl[j] = kl[j], kl[i]
        i = i + 1; j = j - 1
      end
      if j - lo < hi - j then
        if j + 1 < hi then sp = sp + 1; q_lo[sp] = j + 1; q_hi[sp] = hi end
        hi = j
      else
        if lo < j then sp = sp + 1; q_lo[sp] = lo; q_hi[sp] = j end
        lo = j + 1
      end
    end
    for k = lo + 1, hi do
      local th, tl = kh[k], kl[k]
      local j = k
      while j > lo and (ult(th, kh[j - 1]) or (kh[j - 1] == th and ult(tl, kl[j - 1]))) do
        kh[j] = kh[j - 1]; kl[j] = kl[j - 1]; j = j - 1
      end
      kh[j] = th; kl[j] = tl
    end
  end
end

local n_frames = tonumber(arg[1]) or 262144
local peq = {}
local seed = 0x4149454e43525543
for i = 1, 256 do
  seed = seed + C_GAMMA
  peq[i] = sm64_mix(seed)
end

local key_hi = {}
local key_lo = {}
local pay = {}
for i = 1, 256 do pay[i] = 0 end
local dec = {}
local m_valid, f_ovf, f_oob, f_tag = 0, 0, 0, 0

for f = 0, n_frames - 1 do
  seed = seed + C_GAMMA
  local w0 = sm64_mix(seed)
  for wi = 0, 30 do
    seed = seed + C_GAMMA
    put_u64_le(pay, wi * 8, sm64_mix(seed))
  end
  local hdr_off = w0 & 15
  local hdr_len = 64 + ((w0 >> 4) & 127)
  local hdr_tag = (w0 >> 12) & 3
  if (f % 17) == 3 then hdr_off = 0xfffffffffffffff8; hdr_len = 24; hdr_tag = 1
  elseif (f % 19) == 5 then hdr_off = 200; hdr_len = 80; hdr_tag = 2
  elseif (f % 23) == 7 then hdr_tag = 4 + (f & 3) end

  if ult(U64_MAX - hdr_len, hdr_off) then
    f_ovf = f_ovf + 1
  else
    local hdr_end = hdr_off + hdr_len
    if ult(248, hdr_end) then
      f_oob = f_oob + 1
    elseif not ult(hdr_tag, 4) then
      f_tag = f_tag + 1
    else
      local bp = hdr_off * 8 + (f & 7)
      local rans = 65536 | pay[hdr_off + 1] | (pay[hdr_off + 2] << 8)
      local rpos = hdr_off + 2
      local s1 = hdr_tag
      for i = 1, 16 do
        local flg = get_bits(pay, bp, 1); bp = bp + 1
        local nib = get_bits(pay, bp, 4); bp = bp + 4
        local q = ctz64(nib | 16)
        local r4 = get_bits(pay, bp, 4); bp = bp + 4
        local rice = (q << 4) | r4
        local rlow = rans & 4095
        local sym = rlow >> 8
        rans = 256 * (rans >> 12) + (rlow - (sym << 8))
        while rans < 65536 do
          if rpos >= hdr_end then rpos = hdr_off end
          rans = (rans << 8) | pay[rpos + 1]
          rpos = rpos + 1
        end
        local db = (rice ~ (sym << 4) ~ (flg * 90)) & 255
        dec[i] = db
        s1 = (s1 * 1315423911) ~ db ~ (rans & 255)
      end

      local pv, mv, sc, cls = U64_MAX, 0, 64, 0
      for p = hdr_off, hdr_end - 1 do
        local b = pay[p + 1]
        local eqv = peq[b + 1]
        local xv = eqv | mv
        local xh = (((eqv & pv) + pv) ~ pv) | eqv
        local ph = mv | (~(xh | pv))
        local mh = pv & xh
        if ((ph >> 63) & 1) ~= 0 then sc = sc + 1
        elseif ((mh >> 63) & 1) ~= 0 then sc = sc - 1 end
        ph = (ph << 1) | 1
        mh = mh << 1
        pv = mh | (~(xv | ph))
        mv = ph & xv
        cls = (cls << 5) ~ cls ~ b ~ (b >> 4)
      end
      local s3 = pv ~ mv ~ (sc * C_GAMMA) ~ cls

      local shift = pay[hdr_off + 1] & 7
      local dot = 0
      local base = hdr_off + 2
      for i = 0, 15 do
        local pb = pay[base + i + 1]
        local j0 = i * 2
        local j1 = j0 + 1
        local a0 = (dec[(j0 & 15) + 1] ~ ((j0 * 17) & 255)) - 128
        local a1 = (dec[(j1 & 15) + 1] ~ ((j1 * 17) & 255)) - 128
        dot = dot + (E2M1[(pb & 15) + 1] << shift) * a0 + (E2M1[(pb >> 4) + 1] << shift) * a1
      end
      local qv = (dot ~ s1) & 65535
      local pv4 = (s3 ~ hdr_len) & 65535
      for _ = 1, 4 do
        pv4 = pv4 - (qv >> 2)
        qv = qv + (pv4 >> 1) + (dot & 63)
      end
      local s4 = dot ~ (qv * C_M1) ~ (pv4 * C_M2)
      m_valid = m_valid + 1
      key_hi[m_valid] = s1 ~ s3
      key_lo[m_valid] = s4 ~ ((f << 32) | hdr_len)
    end
  end
end

local f_cyc, s5_gh = 0, 0
if m_valid > 0 then
  local g_next, g_state, g_stk = {}, {}, {}
  for k = 1, m_valid do
    g_next[k] = u64_mod(key_hi[k] ~ key_lo[k], m_valid)
    g_state[k] = 0
  end
  for u = 0, m_valid - 1 do
    if g_state[u + 1] == 0 then
      local sp, cur = 0, u
      while g_state[cur + 1] == 0 do
        g_state[cur + 1] = 1
        sp = sp + 1; g_stk[sp] = cur
        cur = g_next[cur + 1]
      end
      if g_state[cur + 1] == 1 then
        local cnode, clen = cur, 0
        while true do
          clen = clen + 1
          s5_gh = s5_gh + cnode * C_GAMMA
          cnode = g_next[cnode + 1]
          if cnode == cur then break end
        end
        f_cyc = f_cyc + clen
      end
      while sp > 0 do
        g_state[g_stk[sp] + 1] = 2
        sp = sp - 1
      end
    end
  end
  sort128(key_hi, key_lo, m_valid)
end

local s6_xor = 0
for k = 1, m_valid do
  local vo = run_vm16(key_hi[k], key_lo[k])
  key_lo[k] = key_lo[k] ~ vo
  s6_xor = s6_xor ~ vo
end

local n_blks = (m_valid + 63) // 64
local sh_leaf = {}
put_u64_le(sh_leaf, 0,  n_frames)
put_u64_le(sh_leaf, 8,  m_valid)
put_u64_le(sh_leaf, 16, f_ovf)
put_u64_le(sh_leaf, 24, f_oob)
put_u64_le(sh_leaf, 32, f_tag)
put_u64_le(sh_leaf, 40, f_cyc)
put_u64_le(sh_leaf, 48, s5_gh)
put_u64_le(sh_leaf, 56, s6_xor)

local blk = {}
for i = 1, 1024 do blk[i] = 0 end
for b = 0, n_blks - 1 do
  local base = b * 64
  for j = 0, 63 do
    local idx = base + j + 1
    if idx <= m_valid then
      put_u64_le(blk, j * 16,     key_hi[idx])
      put_u64_le(blk, j * 16 + 8, key_lo[idx])
    else
      for z = 1, 16 do blk[j * 16 + z] = 0 end
    end
  end
  sha256_bytes(blk, 1024, sh_leaf, 64 + b * 32)
end

local root = {}
sha256_bytes(sh_leaf, 64 + n_blks * 32, root, 0)
local hex = {}
for i = 1, 32 do hex[i] = string.format("%02x", root[i]) end
print(string.format("AIEN_CRUCIBLE v1 n=%d valid=%d ovf=%d oob=%d tag=%d cyc=%d root=%s",
  n_frames, m_valid, f_ovf, f_oob, f_tag, f_cyc, table.concat(hex)))
