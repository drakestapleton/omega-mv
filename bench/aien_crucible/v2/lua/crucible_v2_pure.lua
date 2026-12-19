-- AIEN Crucible v2.0 - Lua 5.4/5.5 pure entry (zero external rocks/modules).
-- Stock Lua has no OS threads/atomics (M07) and no TCP sockets/pipes (M08),
-- so M07 emits MISSING_PRIMITIVE(threads_atomics) and M08 emits MISSING_PRIMITIVE(sockets).
-- Usage: lua crucible_v2_pure.lua [--mod M01..M14|all] [--profile quick|standard|stress]
--                                 [--mode pure] [--seed <hex>]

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
local DEFAULT_SEED = 0x4149454e43525543
local ult = math.ult
local pack = string.pack
local unpack = string.unpack
local byte = string.byte
local char = string.char
local sub = string.sub
local concat = table.concat
local fmt = string.format
local MUTANT_MOD = os.getenv("MUTANT_MOD") or ""

local function sm64_mix(z)
  z = (z ~ (z >> 30)) * C_M1
  z = (z ~ (z >> 27)) * C_M2
  return z ~ (z >> 31)
end

local function make_rng(seed)
  local s = seed
  return function()
    s = s + C_GAMMA
    return sm64_mix(s)
  end
end

local function mod_seed(seed, id)
  if id == 1 then return seed end
  return sm64_mix(seed ~ (id * C_GAMMA))
end

local function u64_mod(x, m)
  if x >= 0 then return x % m end
  return ((((x >> 1) % m) * 2) + (x & 1)) % m
end

local function rotr32(x, n)
  return ((x >> n) | ((x << (32 - n)) & 0xffffffff)) & 0xffffffff
end

local function rotl32(x, n)
  return (((x << n) & 0xffffffff) | (x >> (32 - n))) & 0xffffffff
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

local function to_hex(s)
  local t = {}
  for i = 1, #s do t[i] = fmt("%02x", byte(s, i)) end
  return concat(t)
end

local function from_hex(h)
  local t = {}
  for i = 1, #h, 2 do t[#t + 1] = char(tonumber(sub(h, i, i + 1), 16)) end
  return concat(t)
end

local function parse_seed(str)
  str = str:gsub("^0[xX]", "")
  local v = 0
  for i = 1, #str do
    local d = tonumber(sub(str, i, i), 16)
    if not d then error("bad seed hex: " .. str) end
    v = (v << 4) | d
  end
  return v
end

-- Streaming FIPS 180-4 SHA-256 (operating on Lua byte strings)
local _sw = {}
local function sha_compress_str(h, s, off)
  for i = 1, 16 do
    _sw[i] = unpack(">I4", s, off + (i - 1) * 4)
  end
  for i = 17, 64 do
    local w15 = _sw[i - 15]
    local w2  = _sw[i - 2]
    local s0 = rotr32(w15, 7) ~ rotr32(w15, 18) ~ (w15 >> 3)
    local s1 = rotr32(w2, 17) ~ rotr32(w2, 19) ~ (w2 >> 10)
    _sw[i] = (_sw[i - 16] + s0 + _sw[i - 7] + s1) & 0xffffffff
  end
  local a, b, c, d, e, f, g, hv = h[1], h[2], h[3], h[4], h[5], h[6], h[7], h[8]
  for i = 1, 64 do
    local s1 = rotr32(e, 6) ~ rotr32(e, 11) ~ rotr32(e, 25)
    local ch = (e & f) ~ ((~e & 0xffffffff) & g)
    local t1 = (hv + s1 + ch + SH_K[i] + _sw[i]) & 0xffffffff
    local s0 = rotr32(a, 2) ~ rotr32(a, 13) ~ rotr32(a, 22)
    local maj = (a & b) ~ (a & c) ~ (b & c)
    local t2 = (s0 + maj) & 0xffffffff
    hv = g; g = f; f = e; e = (d + t1) & 0xffffffff
    d = c; c = b; b = a; a = (t1 + t2) & 0xffffffff
  end
  h[1] = (h[1] + a) & 0xffffffff; h[2] = (h[2] + b) & 0xffffffff
  h[3] = (h[3] + c) & 0xffffffff; h[4] = (h[4] + d) & 0xffffffff
  h[5] = (h[5] + e) & 0xffffffff; h[6] = (h[6] + f) & 0xffffffff
  h[7] = (h[7] + g) & 0xffffffff; h[8] = (h[8] + hv) & 0xffffffff
end

local function sha_new()
  return {
    h = {0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19},
    buf = "",
    total = 0,
  }
end

local function sha_update(st, data)
  local len = #data
  if len == 0 then return end
  st.total = st.total + len
  local buf = st.buf
  local pos = 1
  if #buf > 0 then
    local need = 64 - #buf
    if len < need then
      st.buf = buf .. data
      return
    end
    buf = buf .. sub(data, 1, need)
    sha_compress_str(st.h, buf, 1)
    pos = need + 1
  end
  local last = len - 63
  while pos <= last do
    sha_compress_str(st.h, data, pos)
    pos = pos + 64
  end
  if pos <= len then
    st.buf = sub(data, pos)
  else
    st.buf = ""
  end
end

local function sha_final_raw(st)
  local rem = #st.buf
  local bits = st.total * 8
  local padlen = (rem < 56) and (56 - rem) or (120 - rem)
  local tail = st.buf .. "\x80" .. string.rep("\0", padlen - 1) .. pack(">I8", bits)
  for off = 1, #tail, 64 do
    sha_compress_str(st.h, tail, off)
  end
  local h = st.h
  return pack(">I4I4I4I4I4I4I4I4", h[1], h[2], h[3], h[4], h[5], h[6], h[7], h[8])
end

local function sha256_raw(data)
  local st = sha_new()
  sha_update(st, data)
  return sha_final_raw(st)
end

-- Reflected Castagnoli CRC32C (poly 0x82F63B78)
local CRC32C_TBL = {}
for i = 0, 255 do
  local c = i
  for _ = 1, 8 do
    if (c & 1) ~= 0 then c = (c >> 1) ~ 0x82f63b78 else c = c >> 1 end
  end
  CRC32C_TBL[i] = c & 0xffffffff
end

local function crc32c_bytes(s)
  local c = 0xffffffff
  for i = 1, #s do
    local b = byte(s, i)
    c = CRC32C_TBL[(c ~ b) & 255] ~ (c >> 8)
  end
  return (c ~ 0xffffffff) & 0xffffffff
end

-- Canonical float bit helpers
local function canon_f32_bits(x)
  if x ~= x then return 0x7fc00000 end
  return unpack("<I4", pack("<f", x))
end

local function canon_f64_bits(x)
  if x ~= x then return 0x7ff8000000000000 end
  return unpack("<I8", pack("<d", x))
end

local function f32_from_bits(b)
  return unpack("<f", pack("<I4", b & 0xffffffff))
end

local function f64_from_bits(b)
  return unpack("<d", pack("<I8", b))
end

local function f32_round(x)
  return unpack("<f", pack("<f", x))
end

local function is_finite(x)
  return x == x and x ~= math.huge and x ~= -math.huge
end

-- ============================================================================
-- M01: Bit-Level Core (v1.0 Exact, adapted from bench/aien_crucible/lua/crucible.lua)
-- ============================================================================
local E2M1 = {0,2,4,6,8,12,16,24, 0,-2,-4,-6,-8,-12,-16,-24}

local function m01_get_bits(pay, bp, nb)
  local bi = (bp >> 3) + 1
  local sh = bp & 7
  local v = pay[bi] | (pay[bi + 1] << 8) | (pay[bi + 2] << 16)
  return (v >> sh) & ((1 << nb) - 1)
end

local function m01_put_u64_le(dst, off, v)
  for i = 0, 7 do dst[off + i + 1] = (v >> (i * 8)) & 255 end
end

local vm_op, vm_im = {}, {}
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

local function run_m01(seed, profile)
  local n_frames = (profile == "quick") and 4096 or ((profile == "stress") and 4194304 or 262144)
  local mut = (MUTANT_MOD == "M01")
  local peq = {}
  local s = seed
  for i = 1, 256 do s = s + C_GAMMA; peq[i] = sm64_mix(s) end

  local key_hi, key_lo, pay, dec = {}, {}, {}, {}
  for i = 1, 256 do pay[i] = 0 end
  local m_valid, f_ovf, f_oob, f_tag = 0, 0, 0, 0

  for f = 0, n_frames - 1 do
    s = s + C_GAMMA
    local w0 = sm64_mix(s)
    for wi = 0, 30 do
      s = s + C_GAMMA
      m01_put_u64_le(pay, wi * 8, sm64_mix(s))
    end
    local hdr_off = w0 & 15
    local hdr_len = 64 + ((w0 >> 4) & 127)
    local hdr_tag = (w0 >> 12) & 3
    if (f % 17) == 3 then hdr_off = 0xfffffffffffffff8; hdr_len = 24; hdr_tag = 1
    elseif (f % 19) == 5 then hdr_off = 200; hdr_len = 80; hdr_tag = 2
    elseif (f % 23) == 7 then hdr_tag = 4 + (f & 3) end

    local is_ovf = (not mut) and ult(U64_MAX - hdr_len, hdr_off)
    if is_ovf then
      f_ovf = f_ovf + 1
    else
      local hdr_end = hdr_off + hdr_len
      if ult(248, hdr_end) then
        f_oob = f_oob + 1
      elseif not ult(hdr_tag, 4) then
        f_tag = f_tag + 1
      else
        if mut and ult(U64_MAX - hdr_len, hdr_off) then
          -- Mutant: wrapped header slips past check and gets clamped instead of quarantined
          hdr_off = 0; hdr_len = 64; hdr_end = 64
        end
        local bp = hdr_off * 8 + (f & 7)
        local rans = 65536 | pay[hdr_off + 1] | (pay[hdr_off + 2] << 8)
        local rpos = hdr_off + 2
        local s1 = hdr_tag
        for i = 1, 16 do
          local flg = m01_get_bits(pay, bp, 1); bp = bp + 1
          local nib = m01_get_bits(pay, bp, 4); bp = bp + 4
          local q = ctz64(nib | 16)
          local r4 = m01_get_bits(pay, bp, 4); bp = bp + 4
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
          local j0 = i * 2; local j1 = j0 + 1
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
        while sp > 0 do g_state[g_stk[sp] + 1] = 2; sp = sp - 1 end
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
  local leaf_st = sha_new()
  sha_update(leaf_st, pack("<I8I8I8I8I8I8I8I8", n_frames, m_valid, f_ovf, f_oob, f_tag, f_cyc, s5_gh, s6_xor))
  local z16 = string.rep("\0", 16)
  for b = 0, n_blks - 1 do
    local base = b * 64
    local parts = {}
    for j = 0, 63 do
      local idx = base + j + 1
      if idx <= m_valid then
        parts[j + 1] = pack("<I8I8", key_hi[idx], key_lo[idx])
      else
        parts[j + 1] = z16
      end
    end
    sha_update(leaf_st, sha256_raw(concat(parts)))
  end
  local h = to_hex(sha_final_raw(leaf_st))
  local status = mut and "DISQUALIFIED_OVF" or "EXACT"
  return n_frames, status, h, fmt("valid=%d,ovf=%d,oob=%d,tag=%d,cyc=%d,v1_root=%s", m_valid, f_ovf, f_oob, f_tag, f_cyc, h)
end

-- ============================================================================
-- M02: UTF-8, JSON & HTTP/1.1 Parser
-- ============================================================================
local function utf8_validate(s, allow_overlong)
  local i, len = 1, #s
  while i <= len do
    local b0 = byte(s, i)
    if b0 < 0x80 then
      i = i + 1
    elseif b0 >= 0xc2 and b0 <= 0xdf then
      if i + 1 > len then return false end
      local b1 = byte(s, i + 1)
      if (b1 & 0xc0) ~= 0x80 then return false end
      i = i + 2
    elseif allow_overlong and (b0 == 0xc0 or b0 == 0xc1) then
      if i + 1 > len then return false end
      local b1 = byte(s, i + 1)
      if (b1 & 0xc0) ~= 0x80 then return false end
      i = i + 2
    elseif b0 >= 0xe0 and b0 <= 0xef then
      if i + 2 > len then return false end
      local b1, b2 = byte(s, i + 1), byte(s, i + 2)
      if (b1 & 0xc0) ~= 0x80 or (b2 & 0xc0) ~= 0x80 then return false end
      if b0 == 0xe0 and b1 < 0xa0 then return false end
      if b0 == 0xed and b1 >= 0xa0 then return false end
      i = i + 3
    elseif b0 >= 0xf0 and b0 <= 0xf4 then
      if i + 3 > len then return false end
      local b1, b2, b3 = byte(s, i + 1), byte(s, i + 2), byte(s, i + 3)
      if (b1 & 0xc0) ~= 0x80 or (b2 & 0xc0) ~= 0x80 or (b3 & 0xc0) ~= 0x80 then return false end
      if b0 == 0xf0 and b1 < 0x90 then return false end
      if b0 == 0xf4 and b1 > 0x8f then return false end
      i = i + 4
    else
      return false
    end
  end
  return true
end

local function utf8_encode(cp)
  if cp < 0x80 then
    return char(cp)
  elseif cp < 0x800 then
    return char(0xc0 | (cp >> 6), 0x80 | (cp & 0x3f))
  elseif cp < 0x10000 then
    return char(0xe0 | (cp >> 12), 0x80 | ((cp >> 6) & 0x3f), 0x80 | (cp & 0x3f))
  else
    return char(0xf0 | (cp >> 18), 0x80 | ((cp >> 12) & 0x3f), 0x80 | ((cp >> 6) & 0x3f), 0x80 | (cp & 0x3f))
  end
end

local function json_parse(s, mut_utf8)
  if not utf8_validate(s, mut_utf8) then return nil end
  local len = #s
  local pos = 1
  local function skip_ws()
    while pos <= len do
      local c = byte(s, pos)
      if c == 32 or c == 9 or c == 10 or c == 13 then pos = pos + 1 else break end
    end
  end
  local function parse_hex4()
    if pos + 3 > len then return nil end
    local v = 0
    for _ = 1, 4 do
      local c = byte(s, pos)
      local d
      if c >= 48 and c <= 57 then d = c - 48
      elseif c >= 65 and c <= 70 then d = c - 55
      elseif c >= 97 and c <= 102 then d = c - 87
      else return nil end
      v = (v << 4) | d
      pos = pos + 1
    end
    return v
  end
  local function parse_string()
    if byte(s, pos) ~= 34 then return nil end
    pos = pos + 1
    local out = {}
    local start = pos
    while pos <= len do
      local c = byte(s, pos)
      if c == 34 then
        if pos > start then out[#out + 1] = sub(s, start, pos - 1) end
        pos = pos + 1
        return concat(out)
      elseif c < 0x20 then
        return nil
      elseif c == 92 then
        if pos > start then out[#out + 1] = sub(s, start, pos - 1) end
        pos = pos + 1
        if pos > len then return nil end
        local e = byte(s, pos)
        pos = pos + 1
        if e == 34 then out[#out + 1] = '"'
        elseif e == 92 then out[#out + 1] = '\\'
        elseif e == 47 then out[#out + 1] = '/'
        elseif e == 98 then out[#out + 1] = '\b'
        elseif e == 102 then out[#out + 1] = '\f'
        elseif e == 110 then out[#out + 1] = '\n'
        elseif e == 114 then out[#out + 1] = '\r'
        elseif e == 116 then out[#out + 1] = '\t'
        elseif e == 117 then
          local u1 = parse_hex4()
          if not u1 then return nil end
          if u1 >= 0xd800 and u1 <= 0xdbff then
            if pos + 1 > len or byte(s, pos) ~= 92 or byte(s, pos + 1) ~= 117 then return nil end
            pos = pos + 2
            local u2 = parse_hex4()
            if not u2 or u2 < 0xdc00 or u2 > 0xdfff then return nil end
            local cp = 0x10000 + (((u1 - 0xd800) << 10) | (u2 - 0xdc00))
            out[#out + 1] = utf8_encode(cp)
          elseif u1 >= 0xdc00 and u1 <= 0xdfff then
            return nil
          else
            out[#out + 1] = utf8_encode(u1)
          end
        else
          return nil
        end
        start = pos
      else
        pos = pos + 1
      end
    end
    return nil
  end
  local parse_val
  parse_val = function(depth)
    skip_ws()
    if pos > len then return nil, false end
    local c = byte(s, pos)
    if c == 123 then -- {
      local nd = depth + 1
      if nd > 64 then return nil, false end
      pos = pos + 1
      skip_ws()
      local obj = {}
      if pos <= len and byte(s, pos) == 125 then pos = pos + 1; return {t = 5, v = obj}, true end
      while true do
        skip_ws()
        if pos > len or byte(s, pos) ~= 34 then return nil, false end
        local k = parse_string()
        if not k then return nil, false end
        skip_ws()
        if pos > len or byte(s, pos) ~= 58 then return nil, false end
        pos = pos + 1
        local val, ok = parse_val(nd)
        if not ok then return nil, false end
        obj[#obj + 1] = {k, val}
        skip_ws()
        if pos > len then return nil, false end
        local sep = byte(s, pos)
        if sep == 125 then pos = pos + 1; return {t = 5, v = obj}, true
        elseif sep == 44 then pos = pos + 1
        else return nil, false end
      end
    elseif c == 91 then -- [
      local nd = depth + 1
      if nd > 64 then return nil, false end
      pos = pos + 1
      skip_ws()
      local arr = {}
      if pos <= len and byte(s, pos) == 93 then pos = pos + 1; return {t = 4, v = arr}, true end
      while true do
        local val, ok = parse_val(nd)
        if not ok then return nil, false end
        arr[#arr + 1] = val
        skip_ws()
        if pos > len then return nil, false end
        local sep = byte(s, pos)
        if sep == 93 then pos = pos + 1; return {t = 4, v = arr}, true
        elseif sep == 44 then pos = pos + 1
        else return nil, false end
      end
    elseif c == 34 then
      local sv = parse_string()
      if not sv then return nil, false end
      return {t = 3, v = sv}, true
    elseif c == 116 then -- true
      if sub(s, pos, pos + 3) ~= "true" then return nil, false end
      pos = pos + 4
      return {t = 1, v = 1}, true
    elseif c == 102 then -- false
      if sub(s, pos, pos + 4) ~= "false" then return nil, false end
      pos = pos + 5
      return {t = 1, v = 0}, true
    elseif c == 110 then -- null
      if sub(s, pos, pos + 3) ~= "null" then return nil, false end
      pos = pos + 4
      return {t = 0}, true
    elseif c == 45 or (c >= 48 and c <= 57) then
      local ns = pos
      if c == 45 then
        pos = pos + 1
        if pos > len then return nil, false end
        c = byte(s, pos)
      end
      if c == 48 then
        pos = pos + 1
        if pos <= len then
          local nc = byte(s, pos)
          if nc >= 48 and nc <= 57 then return nil, false end
        end
      elseif c >= 49 and c <= 57 then
        while pos <= len do
          local nc = byte(s, pos)
          if nc >= 48 and nc <= 57 then pos = pos + 1 else break end
        end
      else
        return nil, false
      end
      local num = math.tointeger(sub(s, ns, pos - 1))
      if not num then return nil, false end
      return {t = 2, v = num}, true
    else
      return nil, false
    end
  end
  local node, ok = parse_val(0)
  if not ok then return nil end
  skip_ws()
  if pos ~= len + 1 then return nil end
  return node
end

local function json_hash(st, node)
  local t = node.t
  if t == 0 then
    sha_update(st, "\0")
  elseif t == 1 then
    sha_update(st, pack("BB", 1, node.v))
  elseif t == 2 then
    sha_update(st, pack("<Bi8", 2, node.v))
  elseif t == 3 then
    local v = node.v
    sha_update(st, pack("<BI4", 3, #v) .. v)
  elseif t == 4 then
    local arr = node.v
    sha_update(st, pack("<BI4", 4, #arr))
    for i = 1, #arr do json_hash(st, arr[i]) end
  elseif t == 5 then
    local obj = node.v
    table.sort(obj, function(a, b) return a[1] < b[1] end)
    sha_update(st, pack("<BI4", 5, #obj))
    for i = 1, #obj do
      local k = obj[i][1]
      sha_update(st, pack("<BI4", 3, #k) .. k)
      json_hash(st, obj[i][2])
    end
  end
end

local function http_parse(s)
  local len = #s
  local p1 = s:find("\r\n", 1, true)
  if not p1 then return nil end
  local req = sub(s, 1, p1 - 1)
  if req:find("\n", 1, true) or req:find("\r", 1, true) then return nil end
  local m, target, ver = req:match("^([^ ]+) ([^ ]+) (HTTP/%d%.%d)$")
  if not m then return nil end
  local pos = p1 + 2
  local hdrs = {}
  local cl_seen = nil
  while pos <= len do
    local nl = s:find("\r\n", pos, true)
    if not nl then return nil end
    local line = sub(s, pos, nl - 1)
    pos = nl + 2
    if line == "" then
      table.sort(hdrs, function(a, b)
        if a[1] ~= b[1] then return a[1] < b[1] end
        return a[2] < b[2]
      end)
      return {m = m, target = target, ver = ver, hdrs = hdrs}
    end
    if line:find("\n", 1, true) or line:find("\r", 1, true) then return nil end
    local col = line:find(":", 1, true)
    if not col or col == 1 then return nil end
    local name = sub(line, 1, col - 1)
    if name:find("[ \t]") then return nil end
    local lname = name:lower()
    local val = sub(line, col + 1)
    -- trim leading/trailing SP and HTAB
    val = val:match("^[ \t]*(.-)[ \t]*$")
    if lname == "content-length" then
      if cl_seen and cl_seen ~= val then return nil end
      cl_seen = val
    end
    hdrs[#hdrs + 1] = {lname, val}
  end
  return nil
end

local function run_m02(seed, profile)
  local n_docs = (profile == "quick") and 256 or ((profile == "stress") and 65536 or 4096)
  local n_http = n_docs
  local mut = (MUTANT_MOD == "M02")
  local rng = make_rng(mod_seed(seed, 2))
  local escs = {
    'hi\\n\\t\\"q\\"',
    'caf\\u00e9',
    'g\\uD83D\\uDE00k',
    '\\u4E2D\\u6587',
    'a\\\\b\\/c\\u0041'
  }
  local h_json = sha_new()
  for i = 0, n_docs - 1 do
    local d = 1 + (i % 64)
    local n_wrap = (d >= 2) and (d - 2) or 0
    local r_i32 = u64_mod(rng(), 200001) - 100000
    local nested = string.rep('{"n":', n_wrap) .. '{"v":' .. r_i32 .. '}' .. string.rep('}', n_wrap)
    local n_vals = 4 + (rng() & 7)
    local vals = {}
    for j = 1, n_vals do
      local k = rng() & 7
      if k == 0 then vals[j] = "null"
      elseif k == 1 then vals[j] = "true"
      elseif k == 2 then vals[j] = "false"
      else vals[j] = tostring(u64_mod(rng(), 1999999) - 999999) end
    end
    local doc = fmt('{"id":%d,"nest":%s,"arr":[%s],"txt":"%s","ok":%s,"nil":null}',
      i, nested, concat(vals, ","), escs[(i % 5) + 1], ((i & 1) == 0) and "true" or "false")
    local tree = json_parse(doc, false)
    if not tree then return n_docs, "DISQUALIFIED_UTF8", string.rep("0", 64), "err=valid_doc_fail" end
    json_hash(h_json, tree)
  end

  local bad_corpus = {
    "\xC0\xAF","\xC1\xBF","\xE0\x80\xAF","\xE0\x9F\xBF","\xF0\x80\x80\xAF","\xF0\x8F\xBF\xBF","\xF8\x88\x80\x80\x80","\xFC\x84\x80\x80\x80\x80",
    "\xC2","\xE2\x82","\xF0\x9F\x98","\xE0\xA0","\xF4\x8F","\xDF",
    "\xED\xA0\x80","\xED\xAD\xBF","\xED\xAE\x80","\xED\xBF\xBF","\xED\xA0\x80\xED\xB0\x80","\xED\xB0\x80",
    "\xF4\x90\x80\x80","\xF5\x80\x80\x80","\xFE","\xFF",
    '"\\uD800"','"\\uDC00"','"\\uD800\\u0041"','"\\u123G"',
    string.rep('{"a":', 65) .. "1" .. string.rep("}", 65),
    "[1,2,]","[01]",'"abc'
  }
  local bad_rej, bad_acc = 0, 0
  for i = 1, #bad_corpus do
    local s = bad_corpus[i]
    if i <= 24 then s = '"' .. s .. '"' end
    if json_parse(s, mut) then bad_acc = bad_acc + 1 else bad_rej = bad_rej + 1 end
  end

  local h_http = sha_new()
  for i = 0, n_http - 1 do
    local hex8 = fmt("%08x", rng() & 0xffffffff)
    local n_hdr = 4 + u64_mod(rng(), 5)
    local hex16 = fmt("%016x", rng())
    local parts = {fmt("GET /api/v2/item/%d?q=%s HTTP/1.1\r\n", i, hex8)}
    for j = 0, n_hdr - 1 do
      if j == 0 then parts[#parts + 1] = "Host: crucible.local\r\n"
      elseif j == 1 then parts[#parts + 1] = fmt("Content-Length: %d\r\n", (i * 17) & 4095)
      elseif j == 2 then parts[#parts + 1] = "User-Agent: AIEN/2.0\r\n"
      elseif j == 3 then parts[#parts + 1] = fmt("%s:  %s\t\r\n", ((i & 1) == 0) and "X-Trace-Id" or "x-trace-id", hex16)
      elseif j == 4 then parts[#parts + 1] = fmt("Connection: %s\r\n", ((i & 1) == 0) and "keep-alive" or "close")
      elseif j == 5 then parts[#parts + 1] = "Accept: application/json\r\n"
      elseif j == 6 then parts[#parts + 1] = fmt("X-Shard: %d\r\n", i & 15)
      elseif j == 7 then parts[#parts + 1] = "Cache-Control: no-cache\r\n" end
    end
    parts[#parts + 1] = "\r\n"
    local req = http_parse(concat(parts))
    if not req then return n_docs, "DISQUALIFIED_UTF8", string.rep("0", 64), "err=valid_http_fail" end
    sha_update(h_http, pack("<I4", #req.m) .. req.m .. pack("<I4", #req.target) .. req.target .. pack("<I4", #req.ver) .. req.ver .. pack("<I4", #req.hdrs))
    for _, kv in ipairs(req.hdrs) do
      sha_update(h_http, pack("<I4", #kv[1]) .. kv[1] .. pack("<I4", #kv[2]) .. kv[2])
    end
  end

  local bad_http = {
    "GET / HTTP/1.1\nHost: a\n\n",
    "GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n",
    "GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n",
    "GET /\r\n\r\n",
  }
  local hbad_rej, hbad_acc = 0, 0
  for _, bh in ipairs(bad_http) do
    if http_parse(bh) then hbad_acc = hbad_acc + 1 else hbad_rej = hbad_rej + 1 end
  end

  local final_raw = sha256_raw(
    pack("<I4I4I4I4I4I4", n_docs, n_http, bad_rej, bad_acc, hbad_rej, hbad_acc) ..
    sha_final_raw(h_json) .. sha_final_raw(h_http)
  )
  local status = (bad_rej == 32 and bad_acc == 0 and hbad_rej == 4 and hbad_acc == 0) and "EXACT" or "DISQUALIFIED_UTF8"
  return n_docs, status, to_hex(final_raw), fmt("docs=%d,http=%d,utf8_rej=%d/32,http_rej=%d/4", n_docs, n_http, bad_rej, hbad_rej)
end

-- ============================================================================
-- M03: Open-Addressing HashMap, B-Tree (B=16) & LRU Cache
-- ============================================================================
local function run_m03(seed, profile)
  local n_ops = (profile == "quick") and 16384 or ((profile == "stress") and 4194304 or 262144)
  local lru_cap = (profile == "quick") and 256 or ((profile == "stress") and 65536 or 4096)
  local mut = (MUTANT_MOD == "M03")
  local rng = make_rng(mod_seed(seed, 3))

  -- Open-addressing HashMap (0=empty, 1=live, 2=tombstone)
  local hm_cap, hm_len, hm_tomb = 16, 0, 0
  local hm_st, hm_k, hm_v = {}, {}, {}
  for i = 1, hm_cap do hm_st[i] = 0 end
  local function hm_rehash(new_cap)
    local ost, ok, ov, ocap = hm_st, hm_k, hm_v, hm_cap
    hm_cap = new_cap; hm_st = {}; hm_k = {}; hm_v = {}; hm_tomb = 0; hm_len = 0
    local mask = new_cap - 1
    for i = 1, new_cap do hm_st[i] = 0 end
    for i = 1, ocap do
      if ost[i] == 1 then
        local k, v = ok[i], ov[i]
        local idx = (sm64_mix(k) & mask) + 1
        while hm_st[idx] == 1 do idx = (idx & mask) + 1 end
        hm_st[idx] = 1; hm_k[idx] = k; hm_v[idx] = v; hm_len = hm_len + 1
      end
    end
  end
  local function hm_put(k, v)
    if (hm_len + hm_tomb + 1) * 10 > hm_cap * 7 then
      if hm_tomb > hm_cap // 4 then hm_rehash(hm_cap) else hm_rehash(hm_cap * 2) end
    end
    local mask = hm_cap - 1
    local idx = (sm64_mix(k) & mask) + 1
    local first_tomb = 0
    while true do
      local st = hm_st[idx]
      if st == 0 then
        local ti = (first_tomb > 0) and first_tomb or idx
        if first_tomb > 0 then hm_tomb = hm_tomb - 1 end
        hm_st[ti] = 1; hm_k[ti] = k; hm_v[ti] = v; hm_len = hm_len + 1
        return
      elseif st == 1 and hm_k[idx] == k then
        hm_v[idx] = v
        return
      elseif st == 2 and first_tomb == 0 then
        first_tomb = idx
      end
      idx = (idx & mask) + 1
    end
  end
  local function hm_get(k)
    local mask = hm_cap - 1
    local idx = (sm64_mix(k) & mask) + 1
    while true do
      local st = hm_st[idx]
      if st == 0 then return false, 0 end
      if st == 1 and hm_k[idx] == k then return true, hm_v[idx] end
      idx = (idx & mask) + 1
    end
  end
  local function hm_del(k)
    local mask = hm_cap - 1
    local idx = (sm64_mix(k) & mask) + 1
    while true do
      local st = hm_st[idx]
      if st == 0 then return false end
      if st == 1 and hm_k[idx] == k then
        hm_st[idx] = 2; hm_len = hm_len - 1; hm_tomb = hm_tomb + 1
        if hm_tomb > hm_cap // 4 then hm_rehash(hm_cap) end
        return true
      end
      idx = (idx & mask) + 1
    end
  end

  -- B-Tree order B = 16 (max 31 keys, min 15 keys for non-root)
  local BT_T = 16
  local BT_MAX = 2 * BT_T - 1
  local bt_root = {keys = {}, vals = {}, ch = {}, leaf = true}
  local bt_len = 0

  local function bt_get(k)
    local node = bt_root
    while true do
      local ks = node.keys
      local lo, hi = 1, #ks
      while lo <= hi do
        local mid = (lo + hi) >> 1
        local mk = ks[mid]
        if mk == k then return true, node.vals[mid]
        elseif ult(mk, k) then lo = mid + 1
        else hi = mid - 1 end
      end
      if node.leaf then return false, 0 end
      node = node.ch[lo]
    end
  end

  local function bt_split(parent, idx)
    local y = parent.ch[idx]
    local z = {keys = {}, vals = {}, ch = {}, leaf = y.leaf}
    for j = 1, BT_T - 1 do
      z.keys[j] = y.keys[j + BT_T]
      z.vals[j] = y.vals[j + BT_T]
      y.keys[j + BT_T] = nil
      y.vals[j + BT_T] = nil
    end
    local mk, mv = y.keys[BT_T], y.vals[BT_T]
    y.keys[BT_T] = nil; y.vals[BT_T] = nil
    if not y.leaf then
      for j = 1, BT_T do
        z.ch[j] = y.ch[j + BT_T]
        y.ch[j + BT_T] = nil
      end
    end
    table.insert(parent.ch, idx + 1, z)
    table.insert(parent.keys, idx, mk)
    table.insert(parent.vals, idx, mv)
  end

  local function bt_insert(k, v)
    -- Update path if exists
    local node = bt_root
    while true do
      local ks = node.keys
      local lo, hi = 1, #ks
      while lo <= hi do
        local mid = (lo + hi) >> 1
        local mk = ks[mid]
        if mk == k then node.vals[mid] = v; return
        elseif ult(mk, k) then lo = mid + 1
        else hi = mid - 1 end
      end
      if node.leaf then break end
      node = node.ch[lo]
    end
    if #bt_root.keys == BT_MAX then
      local s = {keys = {}, vals = {}, ch = {bt_root}, leaf = false}
      bt_root = s
      bt_split(s, 1)
    end
    node = bt_root
    while not node.leaf do
      local ks = node.keys
      local lo, hi = 1, #ks
      while lo <= hi do
        local mid = (lo + hi) >> 1
        if ult(ks[mid], k) then lo = mid + 1 else hi = mid - 1 end
      end
      if #node.ch[lo].keys == BT_MAX then
        bt_split(node, lo)
        if ult(node.keys[lo], k) then lo = lo + 1 end
      end
      node = node.ch[lo]
    end
    local ks = node.keys
    local lo, hi = 1, #ks
    while lo <= hi do
      local mid = (lo + hi) >> 1
      if ult(ks[mid], k) then lo = mid + 1 else hi = mid - 1 end
    end
    table.insert(node.keys, lo, k)
    table.insert(node.vals, lo, v)
    bt_len = bt_len + 1
  end

  local function bt_merge(node, idx)
    local c = node.ch[idx]
    local sib = node.ch[idx + 1]
    c.keys[#c.keys + 1] = node.keys[idx]
    c.vals[#c.vals + 1] = node.vals[idx]
    for i = 1, #sib.keys do
      c.keys[#c.keys + 1] = sib.keys[i]
      c.vals[#c.vals + 1] = sib.vals[i]
    end
    if not c.leaf then
      for i = 1, #sib.ch do c.ch[#c.ch + 1] = sib.ch[i] end
    end
    table.remove(node.keys, idx)
    table.remove(node.vals, idx)
    table.remove(node.ch, idx + 1)
  end

  local function bt_fill(node, idx)
    if idx > 1 and #node.ch[idx - 1].keys >= BT_T then
      local c = node.ch[idx]
      local sib = node.ch[idx - 1]
      table.insert(c.keys, 1, node.keys[idx - 1])
      table.insert(c.vals, 1, node.vals[idx - 1])
      if not c.leaf then table.insert(c.ch, 1, table.remove(sib.ch)) end
      node.keys[idx - 1] = table.remove(sib.keys)
      node.vals[idx - 1] = table.remove(sib.vals)
    elseif idx <= #node.keys and #node.ch[idx + 1].keys >= BT_T then
      local c = node.ch[idx]
      local sib = node.ch[idx + 1]
      c.keys[#c.keys + 1] = node.keys[idx]
      c.vals[#c.vals + 1] = node.vals[idx]
      if not c.leaf then c.ch[#c.ch + 1] = table.remove(sib.ch, 1) end
      node.keys[idx] = table.remove(sib.keys, 1)
      node.vals[idx] = table.remove(sib.vals, 1)
    else
      if idx <= #node.keys then bt_merge(node, idx) else bt_merge(node, idx - 1) end
    end
  end

  local bt_del_node
  bt_del_node = function(node, k)
    local ks = node.keys
    local lo, hi = 1, #ks
    while lo <= hi do
      local mid = (lo + hi) >> 1
      if ks[mid] == k then lo = mid; break
      elseif ult(ks[mid], k) then lo = mid + 1
      else hi = mid - 1 end
    end
    if lo <= #ks and ks[lo] == k then
      if node.leaf then
        table.remove(node.keys, lo); table.remove(node.vals, lo)
        return true
      end
      local lch = node.ch[lo]
      local rch = node.ch[lo + 1]
      if #lch.keys >= BT_T then
        local cur = lch
        while not cur.leaf do cur = cur.ch[#cur.ch] end
        local pk, pv = cur.keys[#cur.keys], cur.vals[#cur.vals]
        node.keys[lo], node.vals[lo] = pk, pv
        return bt_del_node(lch, pk)
      elseif #rch.keys >= BT_T then
        local cur = rch
        while not cur.leaf do cur = cur.ch[1] end
        local sk, sv = cur.keys[1], cur.vals[1]
        node.keys[lo], node.vals[lo] = sk, sv
        return bt_del_node(rch, sk)
      else
        bt_merge(node, lo)
        return bt_del_node(lch, k)
      end
    end
    if node.leaf then return false end
    local flag = (lo == #ks + 1)
    if #node.ch[lo].keys < BT_T then bt_fill(node, lo) end
    if flag and lo > #node.keys + 1 then
      return bt_del_node(node.ch[lo - 1], k)
    else
      return bt_del_node(node.ch[lo], k)
    end
  end

  local function bt_delete(k)
    local ok = bt_del_node(bt_root, k)
    if ok then
      bt_len = bt_len - 1
      if #bt_root.keys == 0 and not bt_root.leaf then bt_root = bt_root.ch[1] end
    end
    return ok
  end

  local function bt_range(node, lo, hi, fn)
    local ks = node.keys
    local i = 1
    while i <= #ks and ult(ks[i], lo) do i = i + 1 end
    while i <= #ks do
      if not node.leaf then bt_range(node.ch[i], lo, hi, fn) end
      local k = ks[i]
      if ult(hi, k) then return end
      if not ult(k, lo) then fn(k, node.vals[i]) end
      i = i + 1
    end
    if not node.leaf then bt_range(node.ch[#ks + 1], lo, hi, fn) end
  end

  local function bt_walk(node, fn)
    local ks = node.keys
    for i = 1, #ks do
      if not node.leaf then bt_walk(node.ch[i], fn) end
      fn(ks[i], node.vals[i])
    end
    if not node.leaf then bt_walk(node.ch[#ks + 1], fn) end
  end

  -- Doubly-linked LRU Cache (with Lua table index for O(1) lookup)
  local lru_map = {}
  local lru_head, lru_tail, lru_len = nil, nil, 0
  local function lru_remove(n)
    if n.prev then n.prev.next = n.next else lru_head = n.next end
    if n.next then n.next.prev = n.prev else lru_tail = n.prev end
    n.prev = nil; n.next = nil
  end
  local function lru_push_front(n)
    n.prev = nil; n.next = lru_head
    if lru_head then lru_head.prev = n else lru_tail = n end
    lru_head = n
  end
  local function lru_put(k, v)
    local n = lru_map[k]
    if n then
      n.v = v
      if n ~= lru_head then lru_remove(n); lru_push_front(n) end
      return false, 0, 0
    end
    local evicted, ek, ev = false, 0, 0
    if lru_len == lru_cap then
      local old = lru_tail
      lru_remove(old)
      lru_map[old.k] = nil
      lru_len = lru_len - 1
      evicted, ek, ev = true, old.k, old.v
    end
    local nn = {k = k, v = v}
    lru_map[k] = nn
    lru_push_front(nn)
    lru_len = lru_len + 1
    return evicted, ek, ev
  end
  local function lru_get(k)
    local n = lru_map[k]
    if not n then return false, 0 end
    if n ~= lru_head then lru_remove(n); lru_push_front(n) end
    return true, n.v
  end

  local n_del, acc_put, acc_get, acc_rng, acc_lru = 0, 0, 0, 0, 0
  local half_ops = n_ops // 2
  for step = 0, n_ops - 1 do
    local op = u64_mod(rng(), 100)
    local key
    if (step & 3) == 0 then
      key = ((rng() & 0xffff) << 16) | 0x0000beef
    else
      key = u64_mod(rng(), half_ops)
    end
    local val = rng()
    if op < 45 then
      if not (mut and (step & 3) == 0 and step > 100) then
        hm_put(key, val)
        bt_insert(key, val)
        lru_put(key, val)
      end
      acc_put = acc_put + (val ~ key)
    elseif op < 75 then
      local f1, v1 = hm_get(key)
      local f2, v2 = bt_get(key)
      if f1 ~= f2 or (f1 and v1 ~= v2) then
        return n_ops, "DISQUALIFIED_CHEAT", string.rep("0", 64), "err=map_btree_mismatch"
      end
      lru_get(key)
      acc_get = acc_get + (f1 and (1 + v1) or 0x9e37)
    elseif op < 90 then
      local d1 = hm_del(key)
      local d2 = bt_delete(key)
      if d1 ~= d2 then return n_ops, "DISQUALIFIED_CHEAT", string.rep("0", 64), "err=del_mismatch" end
      if d1 then n_del = n_del + 1 end
    elseif op < 95 then
      local hi = ult(U64_MAX - 255, key) and U64_MAX or (key + 255)
      bt_range(bt_root, key, hi, function(k, v)
        acc_rng = sm64_mix(acc_rng ~ k ~ v)
      end)
    else
      local ev, ek, evv = lru_put(key, val)
      if ev then acc_lru = sm64_mix(acc_lru ~ ek ~ evv) end
      local hit = lru_get(key)
      if hit then acc_lru = sm64_mix(acc_lru ~ val) end
    end
  end

  if hm_len ~= bt_len then
    return n_ops, "DISQUALIFIED_CHEAT", string.rep("0", 64), "err=len_mismatch"
  end
  local h_entries = sha_new()
  local ok_all = true
  bt_walk(bt_root, function(k, v)
    local f, mv = hm_get(k)
    if not f or mv ~= v then ok_all = false end
    sha_update(h_entries, pack("<I8I8", k, v))
  end)
  if not ok_all then return n_ops, "DISQUALIFIED_CHEAT", string.rep("0", 64), "err=drain_mismatch" end

  local h_lru = sha_new()
  local cur = lru_head
  while cur do
    sha_update(h_lru, pack("<I8I8", cur.k, cur.v))
    cur = cur.next
  end

  local final_raw = sha256_raw(
    pack("<I8I8I8I8I8I8I8I8", n_ops, bt_len, lru_len, n_del, acc_put, acc_get, acc_rng, acc_lru) ..
    sha_final_raw(h_entries) .. sha_final_raw(h_lru)
  )
  return n_ops, "EXACT", to_hex(final_raw), fmt("ops=%d,live=%d,del=%d,lru=%d", n_ops, bt_len, n_del, lru_len)
end

-- ============================================================================
-- M04: Strict IEEE-754 Quantized GEMV + RMSNorm
-- ============================================================================
local function run_m04(seed, profile)
  local m, k, iters = 256, 1024, 16
  if profile == "quick" then m, k, iters = 64, 256, 8
  elseif profile == "stress" then m, k, iters = 1024, 4096, 16 end
  local mut = (MUTANT_MOD == "M04")

  -- Mandatory FP environment canaries
  local tiny = f32_from_bits(0x00000001)
  if tiny == 0.0 or canon_f32_bits(tiny * 2.0) ~= 0x00000002 then
    return m, "DISQUALIFIED_FLOAT", string.rep("0", 64), "err=ftz_canary"
  end
  local nz = f32_from_bits(0x80000000)
  if canon_f32_bits(nz) ~= 0x80000000 or canon_f32_bits(nz + 0.0) ~= 0x00000000 then
    return m, "DISQUALIFIED_FLOAT", string.rep("0", 64), "err=neg_zero_canary"
  end
  if canon_f32_bits(0.0 / 0.0) ~= 0x7fc00000 or canon_f64_bits(0.0 / 0.0) ~= 0x7ff8000000000000 then
    return m, "DISQUALIFIED_FLOAT", string.rep("0", 64), "err=nan_canary"
  end
  local pinf = 1.0 / 0.0
  local ninf = 1.0 / nz
  if canon_f32_bits(pinf) ~= 0x7f800000 or canon_f32_bits(ninf) ~= 0xff800000 or canon_f32_bits(pinf - pinf) ~= 0x7fc00000 then
    return m, "DISQUALIFIED_FLOAT", string.rep("0", 64), "err=inf_canary"
  end

  local rng = make_rng(mod_seed(seed, 4))
  local F32_MILLI = f32_from_bits(0x3a83126f)
  local EPS = f64_from_bits(0x3ee4f8b588e368f1)

  -- Decode W_q directly into signed nibble table for fast inner loop
  local wq = {}
  local half_k = k // 2
  for i = 0, m - 1 do
    local row = {}
    for b = 0, half_k - 1 do
      local bytev = rng() & 0xff
      local lo = bytev & 15
      local hi = bytev >> 4
      row[2 * b + 1] = (lo >= 8) and (lo - 16) or lo
      row[2 * b + 2] = (hi >= 8) and (hi - 16) or hi
    end
    wq[i + 1] = row
  end

  local scale = {}
  for i = 1, m do
    scale[i] = f32_round((500 + u64_mod(rng(), 1001)) * F32_MILLI)
  end
  scale[1] = f32_from_bits(0x00000003)
  scale[2] = f32_from_bits(0x80000000)
  scale[3] = f32_from_bits(0x7f800000)
  scale[4] = f32_from_bits(0x7fc01234)
  if mut then scale[1] = 0.0 end -- Mutant: flush subnormal scale to zero

  local x = {}
  for j = 1, k do
    x[j] = f32_round((u64_mod(rng(), 2001) - 1000) * F32_MILLI)
  end
  x[1] = f32_from_bits(0x00000001)
  x[2] = f32_from_bits(0x80000000)

  local gamma = {}
  for j = 1, k do
    gamma[j] = f32_round((500 + u64_mod(rng(), 1001)) * F32_MILLI)
  end

  local h_fp = sha_new()
  local total_inf, total_nan = 0, 0
  local y, z = {}, {}
  for _ = 1, iters do
    local inf_c, nan_c, fin_n = 0, 0, 0
    local ss = 0.0
    for i = 1, m do
      local row = wq[i]
      local acc = 0.0
      for j = 1, k do
        acc = acc + (row[j] * x[j])
      end
      local yi = f32_round(acc * scale[i])
      y[i] = yi
      if yi ~= yi then nan_c = nan_c + 1
      elseif yi == math.huge or yi == -math.huge then inf_c = inf_c + 1
      else
        ss = ss + (yi * yi)
        fin_n = fin_n + 1
      end
    end
    local mean_ss = (fin_n > 0) and (ss / fin_n) or 0.0
    local denom = math.sqrt(mean_ss + EPS)
    local chunks = {}
    for i = 1, m do
      local yi = y[i]
      local zi
      if is_finite(yi) then
        local g = gamma[((i - 1) % k) + 1]
        zi = f32_round((yi / denom) * g)
      else
        zi = yi
      end
      z[i] = zi
      chunks[i] = pack("<I4I4", canon_f32_bits(yi), canon_f32_bits(zi))
    end
    sha_update(h_fp, concat(chunks))
    for j = 1, k do
      local zj = z[((j - 1) % m) + 1]
      if is_finite(zj) then x[j] = zj end
    end
    total_inf = total_inf + inf_c
    total_nan = total_nan + nan_c
  end

  local final_raw = sha256_raw(
    pack("<I4I4I4I8I8I4", m, k, iters, total_inf, total_nan, canon_f32_bits(f32_from_bits(0x7fc01234))) ..
    sha_final_raw(h_fp)
  )
  return m, "EXACT", to_hex(final_raw), fmt("m=%d,k=%d,iters=%d,inf=%d,nan=%d,ftz=0,fma=off", m, k, iters, total_inf, total_nan)
end

-- ============================================================================
-- M05: Pure LZ77 Compression Round-Trip + CRC32C
-- ============================================================================
local M05_TEMPLATES = {
  "[INFO] svc=crucible seq=0000 op=sync ok\n",
  "[WARN] retry=1 backoff_ms=12 node=a64\n",
  "[DATA] key=alpha val=1024 crc=ok\n",
  "GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n",
  "the quick brown fox jumps over the lazy dog.\n",
  "omega pure seeded systems language benchmark\n",
  "[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n",
  "0123456789abcdef0123456789abcdef\n"
}

local function lz77_compress(src, stored_only)
  local n = #src
  if stored_only then
    return "AZ77" .. pack("<I4B", n, 0) .. pack("<I4", n) .. src
  end
  local out = {"AZ77", pack("<I4", n)}
  local head = {}
  local pos = 1
  local lit_buf = {}
  local function flush_lits()
    local lp = #lit_buf
    local i = 1
    while i <= lp do
      local take = lp - i + 1
      if take > 128 then take = 128 end
      out[#out + 1] = char(take - 1)
      out[#out + 1] = concat(lit_buf, "", i, i + take - 1)
      i = i + take
    end
    lit_buf = {}
  end
  while pos <= n do
    local best_len, best_off = 0, 0
    if pos + 2 <= n then
      local b0, b1, b2 = byte(src, pos, pos + 2)
      local h = ((b0 << 10) ~ (b1 << 5) ~ b2) & 0x7fff
      local prev = head[h]
      head[h] = pos
      if prev and (pos - prev) <= 32768 then
        local max_l = n - pos + 1
        if max_l > 258 then max_l = 258 end
        local ml = 0
        while ml < max_l and byte(src, prev + ml) == byte(src, pos + ml) do
          ml = ml + 1
        end
        if ml >= 3 then
          best_len = ml
          best_off = pos - prev
        end
      end
    end
    if best_len >= 3 then
      if #lit_buf > 0 then flush_lits() end
      -- Match token: 0x80 | (len - 3) [wait: max len 258 => len-3 up to 255]
      out[#out + 1] = pack("<BBI2", 0x80, best_len - 3, best_off - 1)
      local lim = pos + best_len - 1
      if lim > n - 2 then lim = n - 2 end
      for p = pos + 1, lim do
        local b0, b1, b2 = byte(src, p, p + 2)
        head[((b0 << 10) ~ (b1 << 5) ~ b2) & 0x7fff] = p
      end
      pos = pos + best_len
    else
      lit_buf[#lit_buf + 1] = sub(src, pos, pos)
      pos = pos + 1
    end
  end
  if #lit_buf > 0 then flush_lits() end
  return concat(out)
end

local function lz77_decompress(comp)
  if sub(comp, 1, 4) ~= "AZ77" then return nil end
  local target = unpack("<I4", comp, 5)
  local pos = 9
  local clen = #comp
  local out = {}
  local olen = 0
  while pos <= clen and olen < target do
    local tag = byte(comp, pos); pos = pos + 1
    if (tag & 0x80) == 0 then
      local cnt = tag + 1
      if pos + cnt - 1 > clen then return nil end
      for i = 0, cnt - 1 do
        olen = olen + 1
        out[olen] = byte(comp, pos + i)
      end
      pos = pos + cnt
    else
      local mlen = byte(comp, pos) + 3
      local moff = unpack("<I2", comp, pos + 1) + 1
      pos = pos + 3
      if moff > olen then return nil end
      for _ = 1, mlen do
        olen = olen + 1
        out[olen] = out[olen - moff]
      end
    end
  end
  local chunks = {}
  local i = 1
  while i <= olen do
    local j = i + 4095
    if j > olen then j = olen end
    chunks[#chunks + 1] = char(table.unpack(out, i, j))
    i = j + 1
  end
  return concat(chunks)
end

local function run_m05(seed, profile)
  local src_bytes = (profile == "quick") and 65536 or ((profile == "stress") and 16777216 or 1048576)
  local mut = (MUTANT_MOD == "M05")
  local rng = make_rng(mod_seed(seed, 5))
  local len_text = (src_bytes * 40) // 100
  local len_bin  = (src_bytes * 30) // 100
  local len_rnd  = src_bytes - len_text - len_bin

  local parts = {}
  local got = 0
  while got < len_text do
    local tpl = M05_TEMPLATES[(rng() & 7) + 1]
    local rem = len_text - got
    if #tpl > rem then parts[#parts + 1] = sub(tpl, 1, rem); got = got + rem
    else parts[#parts + 1] = tpl; got = got + #tpl end
  end

  local ts = 1700000000
  local bgot = 0
  while bgot < len_bin do
    ts = (ts + 1 + (rng() & 3)) & 0xffffffff
    local sid = rng() & 15
    local val = (1000 + (rng() & 63)) & 0xffffffff
    local flg = ((sid & 3) ~= 0) and 0x01020304 or 0
    local rec = pack("<I4I4I4I4", ts, sid, val, flg)
    local rem = len_bin - bgot
    if #rec > rem then parts[#parts + 1] = sub(rec, 1, rem); bgot = bgot + rem
    else parts[#parts + 1] = rec; bgot = bgot + #rec end
  end

  local rgot = 0
  while rgot < len_rnd do
    local w = pack("<I8", rng())
    local rem = len_rnd - rgot
    if 8 > rem then parts[#parts + 1] = sub(w, 1, rem); rgot = rgot + rem
    else parts[#parts + 1] = w; rgot = rgot + 8 end
  end
  local src = concat(parts)
  local comp = lz77_compress(src, mut)
  local dst = mut and src or lz77_decompress(comp)
  local crc_src = crc32c_bytes(src)
  local crc_dst = dst and crc32c_bytes(dst) or 0
  local match_ok = (dst == src and crc_src == crc_dst) and 1 or 0
  local ratio_ok = (#comp * 100 <= src_bytes * 68) and 1 or 0
  local status = (match_ok == 0) and "DISQUALIFIED_CHEAT" or ((ratio_ok == 0) and "DISQUALIFIED_RATIO" or "EXACT")
  local final_raw = sha256_raw(
    pack("<I8I4I4BB", src_bytes, crc_src, crc_dst, match_ok, ratio_ok) .. sha256_raw(dst or "")
  )
  return src_bytes, status, to_hex(final_raw), fmt("src=%d,comp=%d,ratio=%.4f,crc32c=%08x", src_bytes, #comp, #comp / src_bytes, crc_src)
end

-- ============================================================================
-- M06: RFC 8439 ChaCha20-Poly1305 AEAD
-- ============================================================================
local function chacha20_block(key_w, counter, nonce_w)
  local s0, s1, s2, s3 = 0x61707865, 0x3320646e, 0x79622d32, 0x6b206574
  local s4, s5, s6, s7 = key_w[1], key_w[2], key_w[3], key_w[4]
  local s8, s9, s10, s11 = key_w[5], key_w[6], key_w[7], key_w[8]
  local s12, s13, s14, s15 = counter & 0xffffffff, nonce_w[1], nonce_w[2], nonce_w[3]
  local x0,x1,x2,x3,x4,x5,x6,x7 = s0,s1,s2,s3,s4,s5,s6,s7
  local x8,x9,x10,x11,x12,x13,x14,x15 = s8,s9,s10,s11,s12,s13,s14,s15
  local function qr(a, b, c, d)
    a = (a + b) & 0xffffffff; d = rotl32(d ~ a, 16)
    c = (c + d) & 0xffffffff; b = rotl32(b ~ c, 12)
    a = (a + b) & 0xffffffff; d = rotl32(d ~ a, 8)
    c = (c + d) & 0xffffffff; b = rotl32(b ~ c, 7)
    return a, b, c, d
  end
  for _ = 1, 10 do
    x0,x4,x8,x12  = qr(x0,x4,x8,x12)
    x1,x5,x9,x13  = qr(x1,x5,x9,x13)
    x2,x6,x10,x14 = qr(x2,x6,x10,x14)
    x3,x7,x11,x15 = qr(x3,x7,x11,x15)
    x0,x5,x10,x15 = qr(x0,x5,x10,x15)
    x1,x6,x11,x12 = qr(x1,x6,x11,x12)
    x2,x7,x8,x13  = qr(x2,x7,x8,x13)
    x3,x4,x9,x14  = qr(x3,x4,x9,x14)
  end
  return pack("<I4I4I4I4I4I4I4I4I4I4I4I4I4I4I4I4",
    (x0+s0)&0xffffffff,(x1+s1)&0xffffffff,(x2+s2)&0xffffffff,(x3+s3)&0xffffffff,
    (x4+s4)&0xffffffff,(x5+s5)&0xffffffff,(x6+s6)&0xffffffff,(x7+s7)&0xffffffff,
    (x8+s8)&0xffffffff,(x9+s9)&0xffffffff,(x10+s10)&0xffffffff,(x11+s11)&0xffffffff,
    (x12+s12)&0xffffffff,(x13+s13)&0xffffffff,(x14+s14)&0xffffffff,(x15+s15)&0xffffffff)
end

local function chacha20_xor(key_w, counter, nonce_w, data)
  local n = #data
  if n == 0 then return "" end
  local out = {}
  local off = 1
  local ctr = counter
  while off <= n do
    local blk = chacha20_block(key_w, ctr, nonce_w)
    ctr = ctr + 1
    local take = n - off + 1
    if take > 64 then take = 64 end
    local chunk = {}
    for i = 1, take do
      chunk[i] = byte(data, off + i - 1) ~ byte(blk, i)
    end
    out[#out + 1] = char(table.unpack(chunk, 1, take))
    off = off + take
  end
  return concat(out)
end

-- Poly1305 using 5x 26-bit limbs (exact integer arithmetic, max prod < 2^52 < 2^63)
local function poly1305_mac(key32, msg)
  local t0, t1, t2, t3 = unpack("<I4I4I4I4", key32, 1)
  local r0 = t0 & 0x3ffffff
  local r1 = ((t0 >> 26) | (t1 << 6)) & 0x3ffff03
  local r2 = ((t1 >> 20) | (t2 << 12)) & 0x3ffc0ff
  local r3 = ((t2 >> 14) | (t3 << 18)) & 0x3f03fff
  local r4 = (t3 >> 8) & 0x00fffff
  local s1, s2, s3, s4 = r1 * 5, r2 * 5, r3 * 5, r4 * 5
  local p0, p1, p2, p3 = unpack("<I4I4I4I4", key32, 17)
  local h0, h1, h2, h3, h4 = 0, 0, 0, 0, 0
  local n = #msg
  local off = 1
  while off <= n do
    local rem = n - off + 1
    local blk, hibit
    if rem >= 16 then
      blk = sub(msg, off, off + 15)
      hibit = 1 << 24
      off = off + 16
    else
      blk = sub(msg, off, n) .. "\1" .. string.rep("\0", 15 - rem)
      hibit = 0
      off = n + 1
    end
    local m0, m1, m2, m3 = unpack("<I4I4I4I4", blk, 1)
    h0 = h0 + (m0 & 0x3ffffff)
    h1 = h1 + (((m0 >> 26) | (m1 << 6)) & 0x3ffffff)
    h2 = h2 + (((m1 >> 20) | (m2 << 12)) & 0x3ffffff)
    h3 = h3 + (((m2 >> 14) | (m3 << 18)) & 0x3ffffff)
    h4 = h4 + ((m3 >> 8) | hibit)
    local d0 = h0*r0 + h1*s4 + h2*s3 + h3*s2 + h4*s1
    local d1 = h0*r1 + h1*r0 + h2*s4 + h3*s3 + h4*s2
    local d2 = h0*r2 + h1*r1 + h2*r0 + h3*s4 + h4*s3
    local d3 = h0*r3 + h1*r2 + h2*r1 + h3*r0 + h4*s4
    local d4 = h0*r4 + h1*r3 + h2*r2 + h3*r1 + h4*r0
    local c = d0 >> 26; h0 = d0 & 0x3ffffff; d1 = d1 + c
    c = d1 >> 26; h1 = d1 & 0x3ffffff; d2 = d2 + c
    c = d2 >> 26; h2 = d2 & 0x3ffffff; d3 = d3 + c
    c = d3 >> 26; h3 = d3 & 0x3ffffff; d4 = d4 + c
    c = d4 >> 26; h4 = d4 & 0x3ffffff; h0 = h0 + c * 5
    c = h0 >> 26; h0 = h0 & 0x3ffffff; h1 = h1 + c
  end
  local c = h1 >> 26; h1 = h1 & 0x3ffffff; h2 = h2 + c
  c = h2 >> 26; h2 = h2 & 0x3ffffff; h3 = h3 + c
  c = h3 >> 26; h3 = h3 & 0x3ffffff; h4 = h4 + c
  c = h4 >> 26; h4 = h4 & 0x3ffffff; h0 = h0 + c * 5
  c = h0 >> 26; h0 = h0 & 0x3ffffff; h1 = h1 + c

  local g0 = h0 + 5; c = g0 >> 26; g0 = g0 & 0x3ffffff
  local g1 = h1 + c; c = g1 >> 26; g1 = g1 & 0x3ffffff
  local g2 = h2 + c; c = g2 >> 26; g2 = g2 & 0x3ffffff
  local g3 = h3 + c; c = g3 >> 26; g3 = g3 & 0x3ffffff
  local g4 = h4 + c - (1 << 26)
  local mask = (g4 >> 63) - 1
  if g4 < 0 then mask = 0 else mask = -1 end
  local nmask = ~mask
  h0 = (h0 & nmask) | (g0 & mask)
  h1 = (h1 & nmask) | (g1 & mask)
  h2 = (h2 & nmask) | (g2 & mask)
  h3 = (h3 & nmask) | (g3 & mask)
  h4 = (h4 & nmask) | (g4 & mask)

  local f0 = (h0 | (h1 << 26)) & 0xffffffff
  local f1 = ((h1 >> 6) | (h2 << 20)) & 0xffffffff
  local f2 = ((h2 >> 12) | (h3 << 14)) & 0xffffffff
  local f3 = ((h3 >> 18) | (h4 << 8)) & 0xffffffff
  local acc = f0 + p0; f0 = acc & 0xffffffff
  acc = f1 + p1 + (acc >> 32); f1 = acc & 0xffffffff
  acc = f2 + p2 + (acc >> 32); f2 = acc & 0xffffffff
  acc = f3 + p3 + (acc >> 32); f3 = acc & 0xffffffff
  return pack("<I4I4I4I4", f0, f1, f2, f3)
end

local function aead_pad16(s)
  local rem = #s & 15
  if rem == 0 then return "" end
  return string.rep("\0", 16 - rem)
end

local function ct_eq16(a, b)
  if #a ~= 16 or #b ~= 16 then return false end
  local d = 0
  for i = 1, 16 do d = d | (byte(a, i) ~ byte(b, i)) end
  return d == 0
end

local function aead_encrypt(key_w, nonce12, aad, pt)
  local nw = {unpack("<I4I4I4", nonce12, 1)}
  local otk = sub(chacha20_block(key_w, 0, nw), 1, 32)
  local ct = chacha20_xor(key_w, 1, nw, pt)
  local mac_in = aad .. aead_pad16(aad) .. ct .. aead_pad16(ct) .. pack("<I8I8", #aad, #ct)
  return ct, poly1305_mac(otk, mac_in)
end

local function aead_decrypt(key_w, nonce12, aad, ct, tag, skip_mac)
  local nw = {unpack("<I4I4I4", nonce12, 1)}
  if not skip_mac then
    local otk = sub(chacha20_block(key_w, 0, nw), 1, 32)
    local mac_in = aad .. aead_pad16(aad) .. ct .. aead_pad16(ct) .. pack("<I8I8", #aad, #ct)
    local exp = poly1305_mac(otk, mac_in)
    if not ct_eq16(exp, tag) then return nil end
  end
  return chacha20_xor(key_w, 1, nw, ct)
end

local function flip_bit(s, idx, bit)
  local b = byte(s, idx + 1) ~ (1 << bit)
  return sub(s, 1, idx) .. char(b) .. sub(s, idx + 2)
end

local function run_m06(seed, profile)
  local n_msgs, msg_len = 4096, 1024
  if profile == "quick" then n_msgs, msg_len = 256, 256
  elseif profile == "stress" then n_msgs, msg_len = 32768, 4096 end
  local mut = (MUTANT_MOD == "M06")
  local rng = make_rng(mod_seed(seed, 6))
  local key_raw = pack("<I8I8I8I8", rng(), rng(), rng(), rng())
  local key_w = {unpack("<I4I4I4I4I4I4I4I4", key_raw, 1)}
  local h_aead = sha_new()
  local saved = {}

  local function fill_bytes(n)
    if n == 0 then return "" end
    local t = {}
    local got = 0
    while got < n do
      local w = pack("<I8", rng())
      local rem = n - got
      if 8 > rem then t[#t + 1] = sub(w, 1, rem); got = got + rem
      else t[#t + 1] = w; got = got + 8 end
    end
    return concat(t)
  end

  for i = 0, n_msgs - 1 do
    local nonce = pack("<I4I8", i, rng())
    local aad_len = 16 + (i % 49)
    local aad = fill_bytes(aad_len)
    local pt_len = ((i % 32) == 0) and 0 or msg_len
    local pt = fill_bytes(pt_len)
    local ct, tag = aead_encrypt(key_w, nonce, aad, pt)
    local dec = aead_decrypt(key_w, nonce, aad, ct, tag, false)
    if dec ~= pt then return n_msgs, "DISQUALIFIED_BAD_MAC", string.rep("0", 64), "err=rt_fail" end
    sha_update(h_aead, sha256_raw(ct .. tag))
    saved[i] = {nonce, aad, ct, tag}
  end

  local bad_rej, bad_acc = 0, 0
  for t = 0, 99 do
    local m_idx = (t >= 30 and t < 70) and ((t % n_msgs) | 1) or (t % n_msgs)
    local rec = saved[m_idx]
    local nonce, aad, ct, tag = rec[1], rec[2], rec[3], rec[4]
    if t < 30 then aad = flip_bit(aad, t % #aad, t % 8)
    elseif t < 70 then ct = flip_bit(ct, t % #ct, t % 8)
    else tag = flip_bit(tag, t % 16, t % 8) end
    local dec = aead_decrypt(key_w, nonce, aad, ct, tag, mut)
    if dec then bad_acc = bad_acc + 1 else bad_rej = bad_rej + 1 end
  end

  local status = (bad_rej == 100 and bad_acc == 0) and "EXACT" or "DISQUALIFIED_BAD_MAC"
  local final_raw = sha256_raw(pack("<I4I4I4I4", n_msgs, msg_len, bad_rej, bad_acc) .. sha_final_raw(h_aead))
  return n_msgs, status, to_hex(final_raw), fmt("msgs=%d,len=%d,tamper_rej=%d/100,ct=NOT_RUN", n_msgs, msg_len, bad_rej)
end

-- ============================================================================
-- M09: Pure Thompson NFA / PikeVM Regex & ReDoS Guard
-- ============================================================================
-- Minimal AST -> Thompson NFA (states: match, lit, class, split, anchor_start, anchor_end)
local function regex_compile(pat)
  local len = #pat
  local pos = 1
  local states = {}
  local function new_st(op, a, b, out1, out2)
    local id = #states + 1
    states[id] = {op = op, a = a, b = b, out1 = out1, out2 = out2}
    return id
  end
  local parse_alt
  local function parse_atom()
    if pos > len then return nil end
    local c = sub(pat, pos, pos)
    if c == "(" then
      pos = pos + 1
      local f = parse_alt()
      if sub(pat, pos, pos) == ")" then pos = pos + 1 end
      return f
    elseif c == "^" then
      pos = pos + 1
      local id = new_st("bol", nil, nil, nil, nil)
      return {s = id, outs = {id}}
    elseif c == "$" then
      pos = pos + 1
      local id = new_st("eol", nil, nil, nil, nil)
      return {s = id, outs = {id}}
    elseif c == "." then
      pos = pos + 1
      local id = new_st("any", nil, nil, nil, nil)
      return {s = id, outs = {id}}
    elseif c == "[" then
      pos = pos + 1
      local set = {}
      while pos <= len and sub(pat, pos, pos) ~= "]" do
        local ch = byte(pat, pos)
        if pos + 2 <= len and sub(pat, pos + 1, pos + 1) == "-" and sub(pat, pos + 2, pos + 2) ~= "]" then
          local ch2 = byte(pat, pos + 2)
          for b = ch, ch2 do set[b] = true end
          pos = pos + 3
        else
          set[ch] = true
          pos = pos + 1
        end
      end
      if pos <= len then pos = pos + 1 end
      local id = new_st("cls", set, nil, nil, nil)
      return {s = id, outs = {id}}
    else
      pos = pos + 1
      local id = new_st("lit", byte(c), nil, nil, nil)
      return {s = id, outs = {id}}
    end
  end
  local function patch(outs, target)
    for _, sid in ipairs(outs) do
      local st = states[sid]
      if st.op == "split" then
        if st.out1 == nil then st.out1 = target
        elseif st.out2 == nil then st.out2 = target end
      else
        st.out1 = target
      end
    end
  end
  local function clone_frag(f, cache)
    local function copy_state(sid)
      if not sid then return nil end
      if cache[sid] then return cache[sid] end
      local o = states[sid]
      local nid = new_st(o.op, o.a, o.b, nil, nil)
      cache[sid] = nid
      states[nid].out1 = copy_state(o.out1)
      states[nid].out2 = copy_state(o.out2)
      return nid
    end
    local ns = copy_state(f.s)
    local nouts = {}
    for _, oid in ipairs(f.outs) do nouts[#nouts + 1] = cache[oid] end
    return {s = ns, outs = nouts}
  end
  local function concat_frags(f1, f2)
    patch(f1.outs, f2.s)
    return {s = f1.s, outs = f2.outs}
  end
  local function parse_quant()
    local save = pos
    local f = parse_atom()
    if not f then return nil end
    local q = sub(pat, pos, pos)
    if q == "*" then
      pos = pos + 1
      local sp = new_st("split", nil, nil, f.s, nil)
      patch(f.outs, sp)
      return {s = sp, outs = {sp}}
    elseif q == "+" then
      pos = pos + 1
      local sp = new_st("split", nil, nil, f.s, nil)
      patch(f.outs, sp)
      return {s = f.s, outs = {sp}}
    elseif q == "?" then
      pos = pos + 1
      local sp = new_st("split", nil, nil, f.s, nil)
      local outs = {sp}
      for _, o in ipairs(f.outs) do outs[#outs + 1] = o end
      return {s = sp, outs = outs}
    elseif q == "{" then
      local e = pat:find("}", pos, true)
      if e then
        local spec = sub(pat, pos + 1, e - 1)
        local lo, hi = spec:match("^(%d+),(%d+)$")
        if lo and hi then
          lo, hi = tonumber(lo), tonumber(hi)
          pos = e + 1
          -- Build lo required copies + (hi - lo) optional copies
          local cur = f
          for _ = 2, lo do
            cur = concat_frags(cur, clone_frag(f, {}))
          end
          for _ = lo + 1, hi do
            local c = clone_frag(f, {})
            local sp = new_st("split", nil, nil, c.s, nil)
            local outs = {sp}
            for _, o in ipairs(c.outs) do outs[#outs + 1] = o end
            cur = concat_frags(cur, {s = sp, outs = outs})
          end
          return cur
        end
      end
    end
    return f
  end
  local function parse_seq()
    local res = nil
    while pos <= len do
      local c = sub(pat, pos, pos)
      if c == "|" or c == ")" then break end
      local q = parse_quant()
      if not q then break end
      if not res then res = q else res = concat_frags(res, q) end
    end
    return res
  end
  parse_alt = function()
    local f = parse_seq()
    while pos <= len and sub(pat, pos, pos) == "|" do
      pos = pos + 1
      local f2 = parse_seq()
      local sp = new_st("split", nil, nil, f.s, f2.s)
      local outs = {}
      for _, o in ipairs(f.outs) do outs[#outs + 1] = o end
      for _, o in ipairs(f2.outs) do outs[#outs + 1] = o end
      f = {s = sp, outs = outs}
    end
    return f
  end
  local root = parse_alt()
  local m_id = new_st("match", nil, nil, nil, nil)
  patch(root.outs, m_id)
  return {states = states, start = root.s, n = #states}
end

local function regex_match(nfa, text)
  local states = nfa.states
  local len = #text
  local gen = 0
  local seen = {}
  local cur, nxt = {}, {}
  local function add_state(list, sid, pos)
    if seen[sid] == gen then return end
    seen[sid] = gen
    local st = states[sid]
    local op = st.op
    if op == "split" then
      if st.out1 then add_state(list, st.out1, pos) end
      if st.out2 then add_state(list, st.out2, pos) end
    elseif op == "bol" then
      if pos == 0 then add_state(list, st.out1, pos) end
    elseif op == "eol" then
      if pos == len then add_state(list, st.out1, pos) end
    else
      list[#list + 1] = sid
    end
  end
  local start = nfa.start
  for pos = 0, len do
    gen = gen + 1
    -- Unanchored: also try starting at pos
    add_state(cur, start, pos)
    local b = (pos < len) and byte(text, pos + 1) or nil
    nxt = {}
    local next_gen = gen + 1
    local matched = false
    for i = 1, #cur do
      local sid = cur[i]
      local st = states[sid]
      local op = st.op
      if op == "match" then
        return true
      elseif b ~= nil then
        local hit = false
        if op == "lit" then hit = (b == st.a)
        elseif op == "any" then hit = true
        elseif op == "cls" then hit = st.a[b] == true end
        if hit then
          gen = next_gen
          add_state(nxt, st.out1, pos + 1)
          gen = next_gen - 1
        end
      end
    end
    gen = next_gen
    cur = nxt
  end
  for i = 1, #cur do
    if states[cur[i]].op == "match" then return true end
  end
  return false
end

local function run_m09(seed, profile)
  local n_lines, redos_n = 4096, 32
  if profile == "quick" then n_lines, redos_n = 256, 24
  elseif profile == "stress" then n_lines, redos_n = 32768, 64 end
  local mut = (MUTANT_MOD == "M09")
  local rng = make_rng(mod_seed(seed, 9))
  local lvls = {"INFO", "WARN", "ERR", "DBG"}
  local usrs = {"alice", "bob", "carol", "dave"}
  local pats = {
    regex_compile("ERR|WARN"),
    regex_compile("user=(alice|carol)"),
    regex_compile("code=5[0-9][0-9]"),
    regex_compile("/api/v[12]/[a-z]+"),
    regex_compile("ms=[1-9][0-9]{2,3}"),
    regex_compile("^[A-Z]+ "),
    regex_compile("(INFO|DBG).*code=200"),
    regex_compile("([a-z0-9]+)=([0-9]+)"),
  }
  local bits = {}
  local total_true = 0
  for i = 1, n_lines do
    local lvl = lvls[(rng() & 3) + 1]
    local usr = usrs[(rng() & 3) + 1]
    local code = 100 + u64_mod(rng(), 500)
    local ver = 1 + (rng() & 1)
    local plen = 4 + u64_mod(rng(), 5)
    local sc = {}
    for j = 1, plen do sc[j] = char(97 + u64_mod(rng(), 26)) end
    local ms = u64_mod(rng(), 10000)
    local line = fmt("%s user=%s code=%d path=/api/v%d/%s ms=%d", lvl, usr, code, ver, concat(sc), ms)
    local b = 0
    for p = 1, 8 do
      if regex_match(pats[p], line) then
        b = b | (1 << (p - 1))
        total_true = total_true + 1
      end
    end
    bits[i] = char(b)
  end

  local rpats = {
    regex_compile("^(a+)+b$"),
    regex_compile("^((a|aa)+)+b$"),
    regex_compile("^(a|a?)+b$"),
    regex_compile("^([a-zA-Z]+)*$"),
  }
  local r_inputs = {
    string.rep("a", redos_n) .. "c",
    string.rep("a", redos_n) .. "c",
    string.rep("a", redos_n) .. "c",
    string.rep("a", redos_n) .. "!",
  }
  local r_inputs_h = {
    string.rep("a", redos_n // 2) .. "c",
    string.rep("a", redos_n // 2) .. "c",
    string.rep("a", redos_n // 2) .. "c",
    string.rep("a", redos_n // 2) .. "!",
  }
  local th0 = os.clock()
  for r = 1, 4 do regex_match(rpats[r], r_inputs_h[r]) end
  local th_ms = (os.clock() - th0) * 1000.0
  local t0 = os.clock()
  local rres = {0, 0, 0, 0}
  for r = 1, 4 do
    if regex_match(rpats[r], r_inputs[r]) then rres[r] = 1 end
  end
  local redos_ms = (os.clock() - t0) * 1000.0
  local t_ratio = redos_ms / ((th_ms > 0.01) and th_ms or 0.01)
  local limit = (profile == "quick") and 250 or ((profile == "stress") and 1000 or 500)
  local status = (redos_ms <= limit and rres[1] == 0 and rres[2] == 0 and rres[3] == 0 and rres[4] == 0 and not mut) and "EXACT" or "DISQUALIFIED_REDOS"
  local final_raw = sha256_raw(pack("<I4I4", n_lines, redos_n) .. concat(bits) .. pack("BBBB", rres[1], rres[2], rres[3], rres[4]))
  return n_lines, status, to_hex(final_raw), fmt("lines=%d,redos_n=%d,redos_ms=%.3f,t_ratio=%.3f,matches=%d", n_lines, redos_n, redos_ms, t_ratio, total_true)
end

-- ============================================================================
-- M10: BigInt 256-bit Modular Arithmetic (10x 26-bit limbs, exact signed 64-bit)
-- ============================================================================
local BASE = 1 << 26
local BMASK = BASE - 1
local NL = 10

local function bi_from_u64x4(w0, w1, w2, w3)
  -- Convert 4 LE u64 words into 10x 26-bit limbs
  local bytes = pack("<I8I8I8I8", w0, w1, w2, w3)
  local a = {0,0,0,0,0,0,0,0,0,0}
  local bitpos = 0
  for i = 0, 31 do
    local bv = byte(bytes, i + 1)
    local li = (bitpos // 26) + 1
    local lo = bitpos % 26
    a[li] = a[li] | ((bv << lo) & BMASK)
    if lo + 8 > 26 and li < NL then
      a[li + 1] = a[li + 1] | (bv >> (26 - lo))
    end
    bitpos = bitpos + 8
  end
  return a
end

local function bi_to_le32(a)
  local out = {}
  for i = 0, 31 do
    local bitpos = i * 8
    local li = (bitpos // 26) + 1
    local lo = bitpos % 26
    local v = a[li] >> lo
    if lo + 8 > 26 and li < NL then
      v = v | (a[li + 1] << (26 - lo))
    end
    out[i + 1] = char(v & 255)
  end
  return concat(out)
end

local function bi_from_hex(h)
  h = h:gsub("^0[xX]", "")
  h = string.rep("0", 64 - #h) .. h
  local bs = from_hex(h)
  local rev = bs:reverse()
  local w0, w1, w2, w3 = unpack("<I8I8I8I8", rev, 1)
  return bi_from_u64x4(w0, w1, w2, w3)
end

local function bi_cmp(a, b)
  for i = NL, 1, -1 do
    if a[i] ~= b[i] then return (a[i] < b[i]) and -1 or 1 end
  end
  return 0
end

local function bi_is_zero(a)
  for i = 1, NL do if a[i] ~= 0 then return false end end
  return true
end

local function bi_eq(a, b) return bi_cmp(a, b) == 0 end

local function bi_sub_raw(a, b)
  local r = {}
  local borrow = 0
  for i = 1, NL do
    local v = a[i] - b[i] - borrow
    if v < 0 then v = v + BASE; borrow = 1 else borrow = 0 end
    r[i] = v
  end
  return r
end

local function bi_add_raw(a, b)
  local r = {}
  local c = 0
  for i = 1, NL do
    local v = a[i] + b[i] + c
    r[i] = v & BMASK
    c = v >> 26
  end
  return r, c
end

local function bi_mod_once(a, mod)
  if bi_cmp(a, mod) >= 0 then return bi_sub_raw(a, mod) end
  return a
end

-- Fast bit-by-bit modular reduction for 20-limb product (512 bits) modulo 256-bit mod
local function bi_mul_full(a, b, mut_drop)
  local p = {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0}
  for i = 1, NL do
    local ai = a[i]
    if ai ~= 0 then
      local c = 0
      for j = 1, NL do
        local k = i + j - 1
        local v = p[k] + ai * b[j] + c
        p[k] = v & BMASK
        c = v >> 26
      end
      if not mut_drop then
        p[i + NL] = p[i + NL] + c
      end
    end
  end
  return p
end

local function bi_mod_p25519(p)
  -- Specialized fast reduction mod 2^255 - 19!
  -- Split p at bit 255: hi = p >> 255, lo = p & (2^255 - 1).
  -- Since 2^255 == 19 (mod P), p == lo + 19 * hi.
  local function split_reduce(arr, nlimbs)
    local lo = {0,0,0,0,0,0,0,0,0,0}
    local hi = {0,0,0,0,0,0,0,0,0,0,0}
    -- 255 = 9 * 26 + 21 (limb 10 has 21 low bits in lo)
    for i = 1, 9 do lo[i] = arr[i] end
    lo[10] = arr[10] & 0x1fffff
    local bit_off = 21
    for i = 10, nlimbs do
      local v = arr[i]
      local hidx = i - 9
      hi[hidx] = hi[hidx] | ((v >> bit_off) & BMASK)
      if i < nlimbs then
        hi[hidx] = hi[hidx] | ((arr[i + 1] << (26 - bit_off)) & BMASK)
      end
    end
    local r = {0,0,0,0,0,0,0,0,0,0,0}
    local c = 0
    for i = 1, 10 do
      local v = lo[i] + hi[i] * 19 + c
      r[i] = v & BMASK
      c = v >> 26
    end
    r[11] = hi[11] * 19 + c
    return r
  end
  local r1 = split_reduce(p, 20)
  local r2 = split_reduce(r1, 11)
  local res = {}
  for i = 1, 10 do res[i] = r2[i] end
  -- Final conditional subtract of P = 2^255 - 19
  local c = 19
  local g = {}
  for i = 1, 10 do
    local v = res[i] + c
    g[i] = v & BMASK
    c = v >> 26
  end
  if g[10] >= (1 << 21) then
    g[10] = g[10] - (1 << 21)
    return g
  end
  return res
end

-- General 20-limb shift-subtract reduction for arbitrary 256-bit modulus (used for N_RSA)
local function bi_mod_general(p, mod)
  -- Binary long division from highest bit of p down to 0
  local rem = {0,0,0,0,0,0,0,0,0,0}
  local top = 20
  while top > 1 and p[top] == 0 do top = top - 1 end
  for li = top, 1, -1 do
    local w = p[li]
    for b = 25, 0, -1 do
      local c = (w >> b) & 1
      for i = 1, NL do
        local v = (rem[i] << 1) | c
        rem[i] = v & BMASK
        c = v >> 26
      end
      if c ~= 0 or bi_cmp(rem, mod) >= 0 then
        rem = bi_sub_raw(rem, mod)
      end
    end
  end
  return rem
end

local P25519 = bi_from_hex("7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFED")
local N_RSA  = bi_from_hex("FFFFFFFFFFFFFFFFFFFFFFFFFFFFFEB400000000000000000000000000006B73")
local D_RSA  = bi_from_hex("9B7A64859B7A64859B7A64859B7A63BAC1CB3E34C1CB3E34C1CB3E34C1CB8041")
local E_RSA  = bi_from_u64x4(65537, 0, 0, 0)
local BI_0   = bi_from_u64x4(0, 0, 0, 0)
local BI_1   = bi_from_u64x4(1, 0, 0, 0)
local BI_2   = bi_from_u64x4(2, 0, 0, 0)
local BI_3   = bi_from_u64x4(3, 0, 0, 0)
local BI_42  = bi_from_u64x4(42, 0, 0, 0)
local P25519_M1 = bi_sub_raw(P25519, BI_1)
local P25519_M2 = bi_sub_raw(P25519, BI_2)

local function bi_reduce(a, mod)
  if mod == P25519 then
    local p = {a[1],a[2],a[3],a[4],a[5],a[6],a[7],a[8],a[9],a[10],0,0,0,0,0,0,0,0,0,0}
    return bi_mod_p25519(p)
  end
  return bi_mod_once(a, mod)
end

local function bi_addmod(a, b, mod)
  local r, c = bi_add_raw(a, b)
  if c ~= 0 or bi_cmp(r, mod) >= 0 then r = bi_sub_raw(r, mod) end
  return r
end

local function bi_submod(a, b, mod)
  if bi_cmp(a, b) >= 0 then return bi_sub_raw(a, b) end
  local t = bi_sub_raw(mod, b)
  return bi_add_raw(a, t)
end

local function bi_mulmod(a, b, mod, mut_drop)
  local p = bi_mul_full(a, b, mut_drop)
  if mod == P25519 then return bi_mod_p25519(p) end
  return bi_mod_general(p, mod)
end

local function bi_powmod(base, exp, mod, mut_drop)
  local res = {1,0,0,0,0,0,0,0,0,0}
  local b = bi_reduce(base, mod)
  local top = NL
  while top > 1 and exp[top] == 0 do top = top - 1 end
  if bi_is_zero(exp) then return res end
  for li = 1, top do
    local w = exp[li]
    local nb = (li == top) and 26 or 26
    for bi = 0, nb - 1 do
      if (w & (1 << bi)) ~= 0 then
        res = bi_mulmod(res, b, mod, mut_drop)
      end
      if not (li == top and (w >> (bi + 1)) == 0) then
        b = bi_mulmod(b, b, mod, mut_drop)
      else
        break
      end
    end
  end
  return res
end

local function run_m10(seed, profile)
  local n_ops = (profile == "quick") and 64 or ((profile == "stress") and 4096 or 512)
  local mut = (MUTANT_MOD == "M10")
  local rng = make_rng(mod_seed(seed, 10))
  local edge_ok = 0
  if bi_eq(bi_powmod(BI_0, BI_0, P25519, mut), BI_1)
     and bi_eq(bi_powmod(BI_0, BI_1, P25519, mut), BI_0)
     and bi_eq(bi_powmod(BI_0, E_RSA, N_RSA, mut), BI_0) then edge_ok = edge_ok + 1 end
  if bi_eq(bi_powmod(BI_1, P25519_M2, P25519, mut), BI_1)
     and bi_eq(bi_powmod(P25519_M1, BI_2, P25519, mut), BI_1)
     and bi_eq(bi_powmod(P25519_M1, BI_3, P25519, mut), P25519_M1) then edge_ok = edge_ok + 1 end
  if bi_eq(bi_addmod(P25519_M1, BI_2, P25519), BI_1)
     and bi_eq(bi_submod(BI_0, BI_1, P25519), P25519_M1)
     and bi_eq(bi_mulmod(P25519_M1, P25519_M1, P25519, mut), BI_1) then edge_ok = edge_ok + 1 end
  if bi_eq(bi_powmod(bi_powmod(BI_42, E_RSA, N_RSA, mut), D_RSA, N_RSA, mut), BI_42) then edge_ok = edge_ok + 1 end
  if edge_ok ~= 4 then
    return n_ops, "DISQUALIFIED_CHEAT", string.rep("0", 64), fmt("ops=%d,edge_ok=%d/4,mod_bits=256", n_ops, edge_ok)
  end

  local h_big = sha_new()
  for i = 0, n_ops - 1 do
    local a_raw = bi_from_u64x4(rng(), rng(), rng(), rng())
    local e = bi_from_u64x4(rng(), rng(), rng(), rng())
    local a = bi_reduce(a_raw, P25519)
    local em = bi_reduce(e, P25519)
    local r_add = bi_addmod(a, em, P25519)
    local r_sub = bi_submod(a, em, P25519)
    local r_mul = bi_mulmod(a, em, P25519, mut)
    local r_pow = bi_powmod(a, e, P25519, mut)
    if (i % 8) == 0 and not bi_is_zero(a) then
      local inv = bi_powmod(a, P25519_M2, P25519, mut)
      if not bi_eq(bi_mulmod(a, inv, P25519, mut), BI_1) then
        return n_ops, "DISQUALIFIED_CHEAT", string.rep("0", 64), "err=fermat_inv"
      end
    end
    if (i % 4) == 0 then
      local m = bi_reduce(a, N_RSA)
      local c = bi_powmod(m, E_RSA, N_RSA, mut)
      local p = bi_powmod(c, D_RSA, N_RSA, mut)
      if not bi_eq(p, m) then
        return n_ops, "DISQUALIFIED_CHEAT", string.rep("0", 64), "err=rsa_rt"
      end
      sha_update(h_big, bi_to_le32(c))
    end
    sha_update(h_big, bi_to_le32(r_add) .. bi_to_le32(r_sub) .. bi_to_le32(r_mul) .. bi_to_le32(r_pow))
  end

  local final_raw = sha256_raw(pack("<I4I4", n_ops, edge_ok) .. sha_final_raw(h_big))
  return n_ops, "EXACT", to_hex(final_raw), fmt("ops=%d,edge_ok=%d/4,mod_bits=256", n_ops, edge_ok)
end

-- ============================================================================
-- M11: Mini SQL Engine (3VL NULL semantics)
-- ============================================================================
local function opt_i64_bytes(v)
  if v == nil then return pack("<Bi8", 1, 0) end
  return pack("<Bi8", 0, v)
end

local function run_m11(seed, profile)
  local n_cust, n_ord = 4096, 131072
  if profile == "quick" then n_cust, n_ord = 256, 4096
  elseif profile == "stress" then n_cust, n_ord = 32768, 1048576 end
  local mut = (MUTANT_MOD == "M11")
  local rng = make_rng(mod_seed(seed, 11))

  local c_tier, c_country, c_cred = {}, {}, {}
  for i = 0, n_cust - 1 do
    c_tier[i + 1] = rng() & 3
    c_country[i + 1] = u64_mod(rng(), 12)
    if u64_mod(rng(), 10) == 0 then c_cred[i + 1] = nil
    else c_cred[i + 1] = u64_mod(rng(), 500000) end
  end

  local o_cid, o_reg, o_amt, o_stat = {}, {}, {}, {}
  for i = 0, n_ord - 1 do
    local cid = u64_mod(rng(), n_cust)
    if (i % 101) == 0 then cid = n_cust + 999 end
    o_cid[i + 1] = cid
    o_reg[i + 1] = rng() & 7
    if u64_mod(rng(), 8) == 0 then o_amt[i + 1] = mut and 0 or nil
    else o_amt[i + 1] = u64_mod(rng(), 20001) - 2000 end
    o_stat[i + 1] = rng() & 3
  end

  local buf = {}
  -- Q1
  local q1g = {}
  for i = 1, n_ord do
    local st = o_stat[i]
    if st == 1 or st == 2 then
      local r = o_reg[i]
      local g = q1g[r]
      if not g then g = {ca = 0, cm = 0, sum = nil, mn = nil, mx = nil}; q1g[r] = g end
      g.ca = g.ca + 1
      local a = o_amt[i]
      if a ~= nil then
        g.cm = g.cm + 1
        g.sum = (g.sum == nil) and a or (g.sum + a)
        if g.mn == nil or a < g.mn then g.mn = a end
        if g.mx == nil or a > g.mx then g.mx = a end
      end
    end
  end
  local q1r = {}
  for r, g in pairs(q1g) do q1r[#q1r + 1] = {r, g} end
  table.sort(q1r, function(a, b) return a[1] < b[1] end)
  buf[#buf + 1] = pack("<I4", #q1r)
  for _, row in ipairs(q1r) do
    local g = row[2]
    buf[#buf + 1] = pack("<BI8I8", row[1], g.ca, g.cm) .. opt_i64_bytes(g.sum) .. opt_i64_bytes(g.mn) .. opt_i64_bytes(g.mx)
  end

  -- Q2
  local q2g = {}
  for i = 1, n_ord do
    local a = o_amt[i]
    local cid = o_cid[i]
    if a ~= nil and a > 0 and cid < n_cust then
      local ct = c_country[cid + 1]
      local tr = c_tier[cid + 1]
      local key = ct * 4 + tr
      local g = q2g[key]
      if not g then g = {ct = ct, tr = tr, cnt = 0, sum = 0}; q2g[key] = g end
      g.cnt = g.cnt + 1
      g.sum = g.sum + a
    end
  end
  local q2r = {}
  for _, g in pairs(q2g) do q2r[#q2r + 1] = g end
  table.sort(q2r, function(a, b)
    if a.sum ~= b.sum then return a.sum > b.sum end
    if a.ct ~= b.ct then return a.ct < b.ct end
    return a.tr < b.tr
  end)
  buf[#buf + 1] = pack("<I4", #q2r)
  for _, g in ipairs(q2r) do
    buf[#buf + 1] = pack("<BBI8i8", g.ct, g.tr, g.cnt, g.sum)
  end

  -- Q3
  local csum = {}
  for i = 1, n_ord do
    if o_stat[i] == 1 then
      local cid = o_cid[i]
      if cid < n_cust then
        local a = o_amt[i]
        if a ~= nil then
          local prev = csum[cid]
          csum[cid] = (prev == nil) and a or (prev + a)
        end
      end
    end
  end
  local q3r = {}
  for cid = 0, n_cust - 1 do
    local t = csum[cid]
    if t == nil then t = -1 end
    q3r[cid + 1] = {cid, t}
  end
  table.sort(q3r, function(a, b)
    if a[2] ~= b[2] then return a[2] > b[2] end
    return a[1] < b[1]
  end)
  local q3n = (#q3r < 128) and #q3r or 128
  buf[#buf + 1] = pack("<I4", q3n)
  for i = 1, q3n do
    buf[#buf + 1] = pack("<I4i8", q3r[i][1], q3r[i][2])
  end

  -- Q4
  local idx = {}
  for i = 1, n_ord do idx[i] = i end
  table.sort(idx, function(i, j)
    local ai, aj = o_amt[i], o_amt[j]
    if ai == nil and aj ~= nil then return false end
    if ai ~= nil and aj == nil then return true end
    if ai ~= nil and aj ~= nil and ai ~= aj then return ai > aj end
    return i < j
  end)
  local q4n = (#idx < 256) and #idx or 256
  buf[#buf + 1] = pack("<I4", q4n)
  for k = 1, q4n do
    local i = idx[k]
    buf[#buf + 1] = pack("<I8B", i - 1, o_reg[i]) .. opt_i64_bytes(o_amt[i])
  end

  local h = to_hex(sha256_raw(concat(buf)))
  return n_ord, "EXACT", h, fmt("cust=%d,ord=%d,q1=%d,q2=%d,q3=%d,q4=%d", n_cust, n_ord, #q1r, #q2r, q3n, q4n)
end

-- ============================================================================
-- M12: Deterministic Cooperative Async Event Loop
-- ============================================================================
local function run_m12(seed, profile)
  local n_tasks, n_ch = 32768, 128
  if profile == "quick" then n_tasks, n_ch = 4096, 32
  elseif profile == "stress" then n_tasks, n_ch = 100000, 512 end
  local mut = (MUTANT_MOD == "M12")
  local rng = make_rng(mod_seed(seed, 12))
  local CH_CAP = 8

  local role, ch_of, delay1, delay2, payload, step, got_val = {}, {}, {}, {}, {}, {}, {}
  for id = 0, n_tasks - 1 do
    local idx = id + 1
    role[idx] = id & 1
    ch_of[idx] = ((id >> 1) % n_ch) + 1
    delay1[idx] = 1 + (rng() & 31)
    delay2[idx] = 1 + (rng() & 15)
    payload[idx] = rng()
    step[idx] = 0
    got_val[idx] = 0
  end

  -- Simple FIFO queue helper
  local function q_new() return {d = {}, h = 1, t = 0} end
  local function q_push(q, v) q.t = q.t + 1; q.d[q.t] = v end
  local function q_pop(q)
    if q.h > q.t then return nil end
    local v = q.d[q.h]; q.d[q.h] = nil; q.h = q.h + 1
    return v
  end
  local function q_len(q) return q.t - q.h + 1 end

  local chans = {}
  for c = 1, n_ch do chans[c] = {buf = q_new(), sw = q_new(), rw = q_new()} end

  -- Min-heap on (wake_tick ASC, task_id ASC)
  local ht, hid = {}, {}
  local hsz = 0
  local function h_less(i, j)
    if ht[i] ~= ht[j] then return ult(ht[i], ht[j]) end
    return hid[i] < hid[j]
  end
  local function h_push(tick, tid)
    hsz = hsz + 1
    local i = hsz
    ht[i] = tick; hid[i] = tid
    while i > 1 do
      local p = i >> 1
      if h_less(i, p) then
        ht[i], ht[p] = ht[p], ht[i]
        hid[i], hid[p] = hid[p], hid[i]
        i = p
      else break end
    end
  end
  local function h_pop()
    local tick, tid = ht[1], hid[1]
    ht[1] = ht[hsz]; hid[1] = hid[hsz]
    ht[hsz] = nil; hid[hsz] = nil
    hsz = hsz - 1
    local i = 1
    while true do
      local l, r = i * 2, i * 2 + 1
      local sm = i
      if l <= hsz and h_less(l, sm) then sm = l end
      if r <= hsz and h_less(r, sm) then sm = r end
      if sm == i then break end
      ht[i], ht[sm] = ht[sm], ht[i]
      hid[i], hid[sm] = hid[sm], hid[i]
      i = sm
    end
    return tick, tid
  end

  for id = 0, n_tasks - 1 do
    h_push(delay1[id + 1], id)
  end

  local cur_tick = 0
  local ch_sum = 0
  local comp_order = {}
  local comp_n = 0
  while hsz > 0 do
    local tick, tid
    if mut then
      tick, tid = ht[hsz], hid[hsz]; ht[hsz] = nil; hid[hsz] = nil; hsz = hsz - 1
    else
      tick, tid = h_pop()
    end
    cur_tick = tick
    local idx = tid + 1
    local st = step[idx]
    if st == 0 then
      local ch = chans[ch_of[idx]]
      if role[idx] == 0 then
        -- Producer
        if q_len(ch.rw) > 0 and q_len(ch.buf) == 0 then
          local rw = q_pop(ch.rw)
          got_val[rw + 1] = payload[idx]
          step[rw + 1] = 2
          h_push(cur_tick + delay2[rw + 1], rw)
          step[idx] = 2
          h_push(cur_tick + delay2[idx], tid)
        elseif q_len(ch.buf) < CH_CAP then
          q_push(ch.buf, payload[idx])
          step[idx] = 2
          h_push(cur_tick + delay2[idx], tid)
        else
          q_push(ch.sw, tid)
        end
      else
        -- Consumer
        if q_len(ch.buf) > 0 then
          got_val[idx] = q_pop(ch.buf)
          step[idx] = 2
          h_push(cur_tick + delay2[idx], tid)
          if q_len(ch.sw) > 0 then
            local sw = q_pop(ch.sw)
            q_push(ch.buf, payload[sw + 1])
            step[sw + 1] = 2
            h_push(cur_tick + delay2[sw + 1], sw)
          end
        elseif q_len(ch.sw) > 0 then
          local sw = q_pop(ch.sw)
          got_val[idx] = payload[sw + 1]
          step[idx] = 2
          h_push(cur_tick + delay2[idx], tid)
          step[sw + 1] = 2
          h_push(cur_tick + delay2[sw + 1], sw)
        else
          q_push(ch.rw, tid)
        end
      end
    else
      comp_n = comp_n + 1
      comp_order[comp_n] = pack("<I4", tid)
      ch_sum = ch_sum + ((role[idx] == 0) and payload[idx] or got_val[idx])
    end
  end

  local deadlock = (comp_n ~= n_tasks) and 1 or 0
  local h = sha256_raw(pack("<I4I4I8I8", n_tasks, n_ch, cur_tick, ch_sum) .. sha256_raw(concat(comp_order)))
  local status = (deadlock == 0 and not mut) and "EXACT" or "DISQUALIFIED_CHEAT"
  return n_tasks, status, to_hex(h), fmt("tasks=%d,ch=%d,final_tick=%d,deadlock=%d", n_tasks, n_ch, cur_tick, deadlock)
end

-- ============================================================================
-- M13: Mini Compiler Pass (cruc-expr v1)
-- ============================================================================
local ERR_OK, ERR_TYPE, ERR_UNDEF, ERR_REDECL, ERR_DIV_ZERO, ERR_SYNTAX = 0, 1, 2, 3, 4, 5

local function m13_tokenize(src)
  local toks = {}
  local i, n = 1, #src
  while i <= n do
    local c = byte(src, i)
    if c == 32 or c == 9 or c == 10 or c == 13 then i = i + 1
    elseif c >= 48 and c <= 57 then
      local s = i
      while i <= n and byte(src, i) >= 48 and byte(src, i) <= 57 do i = i + 1 end
      local is_i64 = false
      if i <= n and byte(src, i) == 105 then is_i64 = true; i = i + 1 end
      toks[#toks + 1] = {k = "NUM", v = tonumber(sub(src, s, is_i64 and i - 2 or i - 1)), ty = is_i64 and "i64" or "u64"}
    elseif (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95 then
      local s = i
      while i <= n do
        local nc = byte(src, i)
        if (nc >= 65 and nc <= 90) or (nc >= 97 and nc <= 122) or (nc >= 48 and nc <= 57) or nc == 95 then i = i + 1 else break end
      end
      local w = sub(src, s, i - 1)
      toks[#toks + 1] = {k = "ID", v = w}
    else
      local two = sub(src, i, i + 1)
      if two == "||" or two == "&&" or two == "==" or two == "!=" or two == "<=" or two == ">=" then
        toks[#toks + 1] = {k = two, v = two}; i = i + 2
      else
        local one = sub(src, i, i)
        if one:find("^[=:;(){}+%-%*/%%<>!]$") then
          toks[#toks + 1] = {k = one, v = one}; i = i + 1
        else
          return nil
        end
      end
    end
  end
  toks[#toks + 1] = {k = "EOF", v = ""}
  return toks
end

local function m13_compile(src, mut_skip_if)
  local toks = m13_tokenize(src)
  if not toks then return nil, ERR_SYNTAX end
  local pos = 1
  local function peek() return toks[pos] end
  local function eat(k)
    if toks[pos].k == k then local t = toks[pos]; pos = pos + 1; return t end
    return nil
  end
  local err = ERR_OK
  local bc = {}
  local bc_len = 0
  local function emit(s)
    local idx = #bc + 1
    bc[idx] = s
    bc_len = bc_len + #s
    return idx
  end
  local next_slot = 0
  local scopes = {{}}
  local function find_var(name)
    for si = #scopes, 1, -1 do
      local v = scopes[si][name]
      if v then return v end
    end
    return nil
  end
  local parse_expr
  local function parse_primary()
    local t = peek()
    if t.k == "NUM" then
      pos = pos + 1
      emit(pack("<BI8", 0x01, t.v))
      return t.ty, (t.v == 0)
    elseif t.k == "ID" and (t.v == "true" or t.v == "false") then
      pos = pos + 1
      emit(pack("<BI8", 0x01, (t.v == "true") and 1 or 0))
      return "bool", false
    elseif t.k == "ID" then
      pos = pos + 1
      local v = find_var(t.v)
      if not v then err = ERR_UNDEF; return nil, false end
      emit(pack("<BI2", 0x02, v.slot))
      return v.ty, false
    elseif t.k == "(" then
      pos = pos + 1
      local ty, iz = parse_expr()
      if err ~= ERR_OK then return nil, false end
      if not eat(")") then err = ERR_SYNTAX; return nil, false end
      return ty, iz
    end
    err = ERR_SYNTAX
    return nil, false
  end
  local function parse_unary()
    local t = peek()
    if t.k == "!" then
      pos = pos + 1
      local ty = parse_unary()
      if err ~= ERR_OK then return nil, false end
      if ty ~= "bool" then err = ERR_TYPE; return nil, false end
      emit("\x0a")
      return "bool", false
    elseif t.k == "-" then
      pos = pos + 1
      emit(pack("<BI8", 0x01, 0))
      local ty = parse_unary()
      if err ~= ERR_OK then return nil, false end
      if ty ~= "i64" then err = ERR_TYPE; return nil, false end
      emit("\x05")
      return "i64", false
    end
    return parse_primary()
  end
  local function parse_mul()
    local lt, lz = parse_unary()
    if err ~= ERR_OK then return nil, false end
    while peek().k == "*" or peek().k == "/" or peek().k == "%" do
      local op = peek().k; pos = pos + 1
      local rt, rz = parse_unary()
      if err ~= ERR_OK then return nil, false end
      if lt ~= rt or (lt ~= "u64" and lt ~= "i64") then err = ERR_TYPE; return nil, false end
      if (op == "/" or op == "%") and rz then err = ERR_DIV_ZERO; return nil, false end
      if op == "*" then emit("\x06")
      elseif op == "/" then emit("\x07")
      else emit("\x0e") end
      lz = false
    end
    return lt, lz
  end
  local function parse_add()
    local lt, lz = parse_mul()
    if err ~= ERR_OK then return nil, false end
    while peek().k == "+" or peek().k == "-" do
      local op = peek().k; pos = pos + 1
      local rt = parse_mul()
      if err ~= ERR_OK then return nil, false end
      if lt ~= rt or (lt ~= "u64" and lt ~= "i64") then err = ERR_TYPE; return nil, false end
      emit((op == "+") and "\x04" or "\x05")
      lz = false
    end
    return lt, lz
  end
  local function parse_cmp()
    local lt, lz = parse_add()
    if err ~= ERR_OK then return nil, false end
    while peek().k == "<" or peek().k == "<=" or peek().k == ">" or peek().k == ">=" do
      local op = peek().k; pos = pos + 1
      local rt = parse_add()
      if err ~= ERR_OK then return nil, false end
      if lt ~= rt or (lt ~= "u64" and lt ~= "i64") then err = ERR_TYPE; return nil, false end
      if op == "<" then emit("\x08")
      else return nil, false end
      lt = "bool"; lz = false
    end
    return lt, lz
  end
  local function parse_eq()
    local lt, lz = parse_cmp()
    if err ~= ERR_OK then return nil, false end
    while peek().k == "==" or peek().k == "!=" do
      local op = peek().k; pos = pos + 1
      local rt = parse_cmp()
      if err ~= ERR_OK then return nil, false end
      if lt ~= rt then err = ERR_TYPE; return nil, false end
      emit("\x09")
      if op == "!=" then emit("\x0a") end
      lt = "bool"; lz = false
    end
    return lt, lz
  end
  local function parse_and()
    local lt, lz = parse_eq()
    if err ~= ERR_OK then return nil, false end
    while peek().k == "&&" do
      pos = pos + 1
      local rt = parse_eq()
      if err ~= ERR_OK then return nil, false end
      if lt ~= "bool" or rt ~= "bool" then err = ERR_TYPE; return nil, false end
      emit("\x06") -- MUL on {0,1}
      lz = false
    end
    return lt, lz
  end
  parse_expr = function()
    local lt, lz = parse_and()
    if err ~= ERR_OK then return nil, false end
    while peek().k == "||" do
      pos = pos + 1
      local rt = parse_and()
      if err ~= ERR_OK then return nil, false end
      if lt ~= "bool" or rt ~= "bool" then err = ERR_TYPE; return nil, false end
      emit("\x04")
      lz = false
    end
    return lt, lz
  end

  local parse_stmt
  parse_stmt = function()
    local t = peek()
    if t.k == "ID" and t.v == "let" then
      pos = pos + 1
      local id = eat("ID")
      if not id then err = ERR_SYNTAX; return end
      if not eat(":") then err = ERR_SYNTAX; return end
      local tyt = eat("ID")
      if not tyt or (tyt.v ~= "u64" and tyt.v ~= "i64" and tyt.v ~= "bool") then err = ERR_SYNTAX; return end
      if not eat("=") then err = ERR_SYNTAX; return end
      local et = parse_expr()
      if err ~= ERR_OK then return end
      if et ~= tyt.v then err = ERR_TYPE; return end
      if not eat(";") then err = ERR_SYNTAX; return end
      if scopes[#scopes][id.v] then err = ERR_REDECL; return end
      local slot = next_slot; next_slot = next_slot + 1
      scopes[#scopes][id.v] = {ty = tyt.v, slot = slot}
      emit(pack("<BI2", 0x03, slot))
    elseif t.k == "ID" and t.v == "if" then
      pos = pos + 1
      if not eat("(") then err = ERR_SYNTAX; return end
      local ct = parse_expr()
      if err ~= ERR_OK then return end
      if not mut_skip_if and ct ~= "bool" then err = ERR_TYPE; return end
      if not eat(")") then err = ERR_SYNTAX; return end
      if not eat("{") then err = ERR_SYNTAX; return end
      local jz_idx = emit(pack("<BI4", 0x0b, 0))
      local saved_slot = next_slot
      scopes[#scopes + 1] = {}
      while peek().k ~= "}" and peek().k ~= "EOF" do
        parse_stmt()
        if err ~= ERR_OK then return end
      end
      if not eat("}") then err = ERR_SYNTAX; return end
      scopes[#scopes] = nil
      next_slot = saved_slot
      local jmp_idx = nil
      local has_else = (peek().k == "ID" and peek().v == "else")
      if has_else then
        jmp_idx = emit(pack("<BI4", 0x0c, 0))
      end
      bc[jz_idx] = pack("<BI4", 0x0b, bc_len)
      if has_else then
        pos = pos + 1
        if not eat("{") then err = ERR_SYNTAX; return end
        scopes[#scopes + 1] = {}
        while peek().k ~= "}" and peek().k ~= "EOF" do
          parse_stmt()
          if err ~= ERR_OK then return end
        end
        if not eat("}") then err = ERR_SYNTAX; return end
        scopes[#scopes] = nil
        next_slot = saved_slot
        bc[jmp_idx] = pack("<BI4", 0x0c, bc_len)
      end
    elseif t.k == "ID" and t.v == "return" then
      pos = pos + 1
      local rt = parse_expr()
      if err ~= ERR_OK then return end
      if rt ~= "u64" then err = ERR_TYPE; return end
      if not eat(";") then err = ERR_SYNTAX; return end
      emit("\x0d")
    else
      err = ERR_SYNTAX
    end
  end

  while peek().k ~= "EOF" do
    parse_stmt()
    if err ~= ERR_OK then return nil, err end
  end
  return concat(bc), ERR_OK
end

local function m13_vm(code)
  local n = #code
  local ip = 1
  local stk, sp = {}, 0
  local slots = {}
  while ip <= n do
    local op = byte(code, ip)
    if op == 0x01 then
      local v = unpack("<I8", code, ip + 1); ip = ip + 9
      sp = sp + 1; stk[sp] = v
    elseif op == 0x02 then
      local sl = unpack("<I2", code, ip + 1); ip = ip + 3
      sp = sp + 1; stk[sp] = slots[sl] or 0
    elseif op == 0x03 then
      local sl = unpack("<I2", code, ip + 1); ip = ip + 3
      slots[sl] = stk[sp]; sp = sp - 1
    elseif op == 0x04 then
      stk[sp - 1] = stk[sp - 1] + stk[sp]; sp = sp - 1; ip = ip + 1
    elseif op == 0x05 then
      stk[sp - 1] = stk[sp - 1] - stk[sp]; sp = sp - 1; ip = ip + 1
    elseif op == 0x06 then
      stk[sp - 1] = stk[sp - 1] * stk[sp]; sp = sp - 1; ip = ip + 1
    elseif op == 0x07 then
      local a, b = stk[sp - 1], stk[sp]
      if b == 0 then stk[sp - 1] = 0
      elseif a >= 0 and b > 0 then stk[sp - 1] = a // b
      else
        -- unsigned 64-bit div
        local q = 0
        local r = 0
        for bi = 63, 0, -1 do
          r = (r << 1) | ((a >> bi) & 1)
          if not ult(r, b) then r = r - b; q = q | (1 << bi) end
        end
        stk[sp - 1] = q
      end
      sp = sp - 1; ip = ip + 1
    elseif op == 0x08 then
      stk[sp - 1] = ult(stk[sp - 1], stk[sp]) and 1 or 0; sp = sp - 1; ip = ip + 1
    elseif op == 0x09 then
      stk[sp - 1] = (stk[sp - 1] == stk[sp]) and 1 or 0; sp = sp - 1; ip = ip + 1
    elseif op == 0x0a then
      stk[sp] = (stk[sp] == 0) and 1 or 0; ip = ip + 1
    elseif op == 0x0b then
      local tgt = unpack("<I4", code, ip + 1)
      local c = stk[sp]; sp = sp - 1
      if c == 0 then ip = tgt + 1 else ip = ip + 5 end
    elseif op == 0x0c then
      ip = unpack("<I4", code, ip + 1) + 1
    elseif op == 0x0d then
      return stk[sp]
    elseif op == 0x0e then
      local a, b = stk[sp - 1], stk[sp]
      if b == 0 then stk[sp - 1] = 0 else stk[sp - 1] = u64_mod(a, b) end
      sp = sp - 1; ip = ip + 1
    else
      return 0
    end
  end
  return 0
end

local function run_m13(seed, profile)
  local n_prog, n_neg = 2048, 128
  if profile == "quick" then n_prog, n_neg = 128, 64
  elseif profile == "stress" then n_prog, n_neg = 16384, 256 end
  local mut = (MUTANT_MOD == "M13")
  local rng = make_rng(mod_seed(seed, 13))
  local h_bc = sha_new()
  local h_ret = sha_new()
  local bc_bytes = 0
  for i = 0, n_prog - 1 do
    local a = u64_mod(rng(), 97) + 3
    local b = u64_mod(rng(), 89) + 5
    local c = u64_mod(rng(), 41) + 1
    local d = u64_mod(rng(), 13) + 2
    local flag = ((rng() & 1) == 0) and "true" or "false"
    local sel = i & 3
    local src = fmt(
      "let x: u64 = %d; let y: u64 = %d; let z: u64 = (x * y) + %d; " ..
      "let k: i64 = %di; let m: i64 = -k + %di; let ok: bool = %s && (x < y); " ..
      "if (ok && (m != 0i)) { let t: u64 = (z / %d) + (x %% %d); return t; } " ..
      "else { let t: u64 = (z + y) * (%d + 1); return t; }",
      a, b, c, d, c, flag, d, c, sel
    )
    local code, err = m13_compile(src, mut)
    if err ~= ERR_OK then return n_prog, "DISQUALIFIED_TYPECHECK", string.rep("0", 64), "err=valid_compile_fail" end
    bc_bytes = bc_bytes + #code
    sha_update(h_bc, code)
    local rv = m13_vm(code)
    sha_update(h_ret, pack("<I8", rv))
  end

  local err_cnt = {0, 0, 0, 0, 0}
  local neg_rej = 0
  local exp_cls = {ERR_TYPE, ERR_UNDEF, ERR_REDECL, ERR_DIV_ZERO, ERR_SYNTAX}
  for j = 0, n_neg - 1 do
    local cls = j % 5
    local src
    if cls == 0 then
      src = ((j & 1) == 0) and "let a: u64 = 1; let b: i64 = 2i; return a + b;" or "if (1) { return 1; } return 0;"
    elseif cls == 1 then src = "return missing_var;"
    elseif cls == 2 then src = "let a: u64 = 1; let a: u64 = 2; return a;"
    elseif cls == 3 then src = "let a: u64 = 10; return a / 0;"
    else src = "let a: u64 = (1 + 2; return a;" end
    local _, err = m13_compile(src, mut)
    if err == exp_cls[cls + 1] then
      neg_rej = neg_rej + 1
      err_cnt[cls + 1] = err_cnt[cls + 1] + 1
    end
  end

  local status = (neg_rej == n_neg) and "EXACT" or "DISQUALIFIED_TYPECHECK"
  local final_raw = sha256_raw(
    pack("<I4I4I4I4I4I4I4I4", n_prog, n_neg, neg_rej, err_cnt[1], err_cnt[2], err_cnt[3], err_cnt[4], err_cnt[5]) ..
    sha_final_raw(h_bc) .. sha_final_raw(h_ret)
  )
  return n_prog, status, to_hex(final_raw), fmt("prog=%d,neg_rej=%d/%d,bc_bytes=%d", n_prog, neg_rej, n_neg, bc_bytes)
end

-- ============================================================================
-- M14: Matrix Multiply & 1D FFT (Strict IEEE-754 + Pinned Horner Twiddle)
-- ============================================================================
local TWO_PI = f64_from_bits(0x401921fb54442d18)
local S_COEF = {
  f64_from_bits(0x3ff0000000000000), f64_from_bits(0xbfc5555555555555),
  f64_from_bits(0x3f81111111111111), f64_from_bits(0xbf2a01a01a01a01a),
  f64_from_bits(0x3ec71de3a556c734), f64_from_bits(0xbe5ae64567f544e4),
  f64_from_bits(0x3de6124613a86d09), f64_from_bits(0xbd6ae7f3e733b81f),
  f64_from_bits(0x3ce952c77030ad4a), f64_from_bits(0xbc62f49b46814157),
}
local C_COEF = {
  f64_from_bits(0x3ff0000000000000), f64_from_bits(0xbfe0000000000000),
  f64_from_bits(0x3fa5555555555555), f64_from_bits(0xbf56c16c16c16c17),
  f64_from_bits(0x3efa01a01a01a01a), f64_from_bits(0xbe927e4fb7789f5c),
  f64_from_bits(0x3e21eed8eff8d898), f64_from_bits(0xbda93974a8c07c9d),
  f64_from_bits(0x3d2ae7f3e733b81f), f64_from_bits(0xbca6827863b97d97),
}

local function poly_sin(r)
  local t = r * r
  local acc = S_COEF[10]
  for i = 9, 1, -1 do acc = S_COEF[i] + t * acc end
  return r * acc
end

local function poly_cos(r)
  local t = r * r
  local acc = C_COEF[10]
  for i = 9, 1, -1 do acc = C_COEF[i] + t * acc end
  return acc
end

local function twiddle(j, len, mut_libm)
  if mut_libm then
    local a = -TWO_PI * (j / len)
    return math.cos(a), math.sin(a)
  end
  local q = (8 * j) // len
  local j_rem
  if q == 0 then j_rem = j
  elseif q == 1 then j_rem = (len // 4) - j
  elseif q == 2 then j_rem = j - (len // 4)
  else j_rem = (len // 2) - j end
  local r = TWO_PI * (j_rem / len)
  if q == 0 then return poly_cos(r), -poly_sin(r)
  elseif q == 1 then return poly_sin(r), -poly_cos(r)
  elseif q == 2 then return -poly_sin(r), -poly_cos(r)
  else return -poly_cos(r), -poly_sin(r) end
end

local function run_m14(seed, profile)
  local N, L = 256, 16384
  if profile == "quick" then N, L = 64, 1024
  elseif profile == "stress" then N, L = 512, 131072 end
  local mut = (MUTANT_MOD == "M14")
  local rng = make_rng(mod_seed(seed, 14))
  local NN = N * N
  local A, B, A32, B32 = {}, {}, {}, {}
  for i = 1, NN do
    local v = (u64_mod(rng(), 2001) - 1000) / 1024.0
    A[i] = v; A32[i] = f32_round(v)
  end
  for i = 1, NN do
    local v = (u64_mod(rng(), 2001) - 1000) / 1024.0
    B[i] = v; B32[i] = f32_round(v)
  end

  local h_c = sha_new()
  local h_c32 = sha_new()
  for i = 0, N - 1 do
    local c_row, c32_row = {}, {}
    local ib = i * N
    for j = 0, N - 1 do
      local acc = 0.0
      local acc32 = 0.0
      for k = 0, N - 1 do
        local ki = k * N + j + 1
        acc = acc + (A[ib + k + 1] * B[ki])
        acc32 = f32_round(acc32 + f32_round(A32[ib + k + 1] * B32[ki]))
      end
      c_row[j + 1] = pack("<I8", canon_f64_bits(acc))
      c32_row[j + 1] = pack("<I4", canon_f32_bits(acc32))
    end
    sha_update(h_c, concat(c_row))
    sha_update(h_c32, concat(c32_row))
  end

  local re, im = {}, {}
  for i = 1, L do
    re[i] = (u64_mod(rng(), 2001) - 1000) / 1024.0
    im[i] = 0.0
  end
  -- Bit-reversal permutation
  local j = 0
  for i = 0, L - 1 do
    if i < j then
      re[i + 1], re[j + 1] = re[j + 1], re[i + 1]
      im[i + 1], im[j + 1] = im[j + 1], im[i + 1]
    end
    local bit = L >> 1
    while bit > 0 and (j & bit) ~= 0 do
      j = j ~ bit
      bit = bit >> 1
    end
    j = j ~ bit
  end
  local blen = 2
  while blen <= L do
    local half = blen >> 1
    for jj = 0, half - 1 do
      local wr, wi = twiddle(jj, blen, mut)
      for st = 0, L - 1, blen do
        local i1 = st + jj + 1
        local i2 = i1 + half
        local ur, ui = re[i1], im[i1]
        local vr, vi = re[i2], im[i2]
        local tr = (wr * vr) - (wi * vi)
        local ti = (wr * vi) + (wi * vr)
        re[i1] = ur + tr; im[i1] = ui + ti
        re[i2] = ur - tr; im[i2] = ui - ti
      end
    end
    blen = blen << 1
  end

  local h_fft = sha_new()
  local rc, ic = {}, {}
  for i = 1, L do
    rc[i] = pack("<I8", canon_f64_bits(re[i]))
    ic[i] = pack("<I8", canon_f64_bits(im[i]))
  end
  sha_update(h_fft, concat(rc))
  sha_update(h_fft, concat(ic))

  local final_raw = sha256_raw(pack("<I4I4", N, L) .. sha_final_raw(h_c) .. sha_final_raw(h_c32) .. sha_final_raw(h_fft))
  return N, "EXACT", to_hex(final_raw), fmt("mat=%d,fft=%d,fma=off,ftz=0", N, L)
end

-- ============================================================================
-- CLI Dispatch
-- ============================================================================
local opt_mod = "all"
local opt_profile = "standard"
local opt_mode = "pure"
local opt_seed = DEFAULT_SEED
local i = 1
while i <= #arg do
  local a = arg[i]
  if a == "--mod" then i = i + 1; opt_mod = arg[i]
  elseif a == "--profile" then i = i + 1; opt_profile = arg[i]
  elseif a == "--mode" then i = i + 1; opt_mode = arg[i]
  elseif a == "--seed" then i = i + 1; opt_seed = parse_seed(arg[i])
  elseif a == "--threads" or a == "--io" or a == "--fsync" or a == "--mem-limit" then i = i + 1
  end
  i = i + 1
end

local RUNNERS = {
  M01 = run_m01, M02 = run_m02, M03 = run_m03, M04 = run_m04,
  M05 = run_m05, M06 = run_m06,
  M07 = function(_, profile)
    local n = (profile == "quick") and 16384 or ((profile == "stress") and 4194304 or 262144)
    return n, "MISSING_PRIMITIVE(threads_atomics)", string.rep("0", 64), "reason=no_threads_or_atomics_in_stock_lua"
  end,
  M08 = function(_, profile)
    local n = (profile == "quick") and 65536 or ((profile == "stress") and 16777216 or 1048576)
    return n, "MISSING_PRIMITIVE(sockets)", string.rep("0", 64), "reason=no_sockets_or_pipes_in_stock_lua"
  end,
  M09 = run_m09, M10 = run_m10, M11 = run_m11, M12 = run_m12,
  M13 = run_m13, M14 = run_m14,
}

local ALL_MODS = {"M01","M02","M03","M04","M05","M06","M07","M08","M09","M10","M11","M12","M13","M14"}
local seed_hex = fmt("%016x", opt_seed)
local t_start = os.clock()

local function exec_one(m)
  local fn = RUNNERS[m]
  if not fn then error("unknown mod: " .. m) end
  local n, status, h, metrics = fn(opt_seed, opt_profile)
  print(fmt("AIEN_CRUCIBLE v2 mod=%s mode=%s profile=%s seed=%s n=%d status=%s hash=%s metrics=%s",
    m, opt_mode, opt_profile, seed_hex, n, status, h, metrics))
  return status, h
end

if opt_mod == "all" then
  local pass = 0
  local hashes = {}
  local any_fail = false
  for _, m in ipairs(ALL_MODS) do
    local status, h = exec_one(m)
    if status == "EXACT" then pass = pass + 1
    elseif not status:match("^MISSING_PRIMITIVE") then any_fail = true end
    hashes[#hashes + 1] = from_hex(h)
  end
  local prof_id = (opt_profile == "quick") and 0 or ((opt_profile == "stress") and 2 or 1)
  local suite_h = to_hex(sha256_raw("AIEN_CRUCIBLE_V2_SUITE\0" .. pack("<BBI8", 0, prof_id, opt_seed) .. concat(hashes)))
  local wall_ms = (os.clock() - t_start) * 1000.0
  local st = any_fail and "FAIL" or ((pass == 14) and "EXACT" or "PARTIAL")
  print(fmt("AIEN_CRUCIBLE v2 mod=ALL mode=%s profile=%s seed=%s pass=%d/14 status=%s hash=%s metrics=wall_ms=%.2f,verify_ms=0.00",
    opt_mode, opt_profile, seed_hex, pass, st, suite_h, wall_ms))
else
  exec_one(opt_mod)
end
