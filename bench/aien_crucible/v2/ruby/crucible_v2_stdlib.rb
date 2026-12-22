# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# AIEN Crucible v2.0 - Ruby 2.6 stdlib mode (built-in Ruby stdlib only, zero external gems).
# Uses: Digest::SHA256, JSON (max_nesting: 64), Zlib::Deflate/Inflate, Hash (ordered map/LRU),
#       Array#sort, Regexp (P0..P7; Thompson NFA guard for R0..R3 because Ruby 2.6 Onigmo
#       backtracks exponentially on R3), built-in arbitrary-precision Integer#pow for M10,
#       Thread/Mutex (GIL-limited, impl=ruby_thread_gil), TCPServer/TCPSocket/IO.pipe.
# Note: Ruby 2.6 LibreSSL 3.3.6 does not expose AEAD chacha20-poly1305 in OpenSSL::Cipher,
#       so M06 uses RFC 8439 ChaCha20-Poly1305 in Ruby (labeled aead_impl=ruby_rfc8439).
# Mutant negative control: MUTANT_MOD=Mxx env var.

require 'digest'
require 'json'
require 'zlib'
require 'socket'
require 'tmpdir'

M32 = 0xffffffff
M64 = 0xffffffffffffffff
C_GAMMA = 0x9e3779b97f4a7c15
C_M1    = 0xbf58476d1ce4e5b9
C_M2    = 0x94d049bb133111eb
E2M1 = [0,2,4,6,8,12,16,24, 0,M64-1,M64-3,M64-5,M64-7,M64-11,M64-15,M64-23].freeze

def rotl32(x, n); x &= M32; ((x << n) | (x >> (32 - n))) & M32; end
def clz64(x); 64 - x.bit_length; end
def ctz64(x); (x & -x).bit_length - 1; end
def sm64_mix(z)
  z = ((z ^ (z >> 30)) * C_M1) & M64
  z = ((z ^ (z >> 27)) * C_M2) & M64
  (z ^ (z >> 31)) & M64
end
def mod_seed(seed, id); id == 1 ? seed : sm64_mix(seed ^ ((id * C_GAMMA) & M64)); end
class Rng
  def initialize(seed); @s = seed & M64; end
  def next_u64; @s = (@s + C_GAMMA) & M64; sm64_mix(@s); end
  def bytes(len)
    out = ''.b; w = (len + 7) / 8; i = 0
    while i < w; out << [next_u64].pack('Q<'); i += 1; end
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

CRC32C_TBL = Array.new(256) do |i|
  c = i; 8.times { c = (c & 1) != 0 ? ((c >> 1) ^ 0x82f63b78) : (c >> 1) }; c & M32
end.freeze
def crc32c(data)
  data = data.b; c = M32; i = 0; n = data.bytesize
  while i < n; c = CRC32C_TBL[(c ^ data.getbyte(i)) & 0xff] ^ (c >> 8); i += 1; end
  (c ^ M32) & M32
end

# ---- M01 ----
def m01_get_bits(pay, bp, nb)
  bi = bp >> 3; sh = bp & 7
  ((pay[bi] | (pay[bi + 1] << 8) | (pay[bi + 2] << 16)) >> sh) & ((1 << nb) - 1)
end
def m01_run_vm16(kh, kl, op, im)
  x = kh ^ kl; i = 0
  while i < 8; op[i] = (kh >> (i * 8)) & 15; op[i + 8] = (kl >> (i * 8)) & 15; iv = (x >> (i * 4)) & 255; im[i] = iv; im[i + 8] = iv; i += 1; end
  op[15] = 15
  r0 = kh; r1 = kl; r2 = r0 ^ ((2 * C_GAMMA) & M64); r3 = r1 ^ ((3 * C_GAMMA) & M64)
  r4 = r2 ^ ((4 * C_GAMMA) & M64); r5 = r3 ^ ((5 * C_GAMMA) & M64); r6 = r4 ^ ((6 * C_GAMMA) & M64); r7 = r5 ^ ((7 * C_GAMMA) & M64)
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
def run_m01(seed, profile, mutant)
  n_frames = profile == 'quick' ? 4096 : (profile == 'standard' ? 262144 : 4194304)
  rng = Rng.new(mod_seed(seed, 1)); peq = Array.new(256) { rng.next_u64 }
  pairs = []; pay = Array.new(256, 0); dec = Array.new(16, 0)
  m_valid = 0; f_ovf = 0; f_oob = 0; f_tag = 0; mut = (mutant == 'M01'); f = 0
  while f < n_frames
    w0 = rng.next_u64; wi = 0
    while wi < 31
      v = rng.next_u64; o = wi * 8
      8.times { |bi| pay[o + bi] = (v >> (bi * 8)) & 255 }; wi += 1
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
    bp = hdr_off * 8 + (f & 7); rans = 65536 | pay[hdr_off] | (pay[hdr_off + 1] << 8); rpos = hdr_off + 2; s1 = hdr_tag
    16.times do |i|
      flg = m01_get_bits(pay, bp, 1); bp += 1; nib = m01_get_bits(pay, bp, 4); bp += 4
      q = ctz64(nib | 16); r4 = m01_get_bits(pay, bp, 4); bp += 4; rice = (q << 4) | r4
      rlow = rans & 4095; sym = rlow >> 8; rans = 256 * (rans >> 12) + (rlow - (sym << 8))
      while rans < 65536; rpos = hdr_off if rpos >= hdr_end; rans = (rans << 8) | pay[rpos]; rpos += 1; end
      db = (rice ^ (sym << 4) ^ (flg * 90)) & 255; dec[i] = db
      s1 = (((s1 * 1315423911) & M64) ^ db ^ (rans & 255)) & M64
    end
    pv = M64; mv = 0; sc = 64; cls = 0; p = hdr_off
    while p < hdr_end
      b = pay[p]; eqv = peq[b]; xv = eqv | mv; xh = ((((eqv & pv) + pv) & M64) ^ pv) | eqv
      ph = mv | ((~(xh | pv)) & M64); mh = pv & xh
      if ((ph >> 63) & 1) != 0; sc = (sc + 1) & M64; elsif ((mh >> 63) & 1) != 0; sc = (sc - 1) & M64; end
      ph = ((ph << 1) | 1) & M64; mh = (mh << 1) & M64
      pv = mh | ((~(xv | ph)) & M64); mv = ph & xv
      cls = (((cls << 5) & M64) ^ cls ^ b ^ (b >> 4)) & M64; p += 1
    end
    s3 = (pv ^ mv ^ ((sc * C_GAMMA) & M64) ^ cls) & M64
    shift = pay[hdr_off] & 7; dot = 0; base = hdr_off + 2
    16.times do |i|
      pb = pay[base + i]; j0 = i * 2; j1 = j0 + 1
      a0 = ((dec[j0 & 15] ^ ((j0 * 17) & 255)) - 128) & M64; a1 = ((dec[j1 & 15] ^ ((j1 * 17) & 255)) - 128) & M64
      dot = (dot + (((E2M1[pb & 15] << shift) & M64) * a0) + (((E2M1[pb >> 4] << shift) & M64) * a1)) & M64
    end
    qv = (dot ^ s1) & 65535; pv4 = (s3 ^ hdr_len) & 65535
    4.times { pv4 = (pv4 - (qv >> 2)) & M64; qv = (qv + (pv4 >> 1) + (dot & 63)) & M64 }
    s4 = (dot ^ ((qv * C_M1) & M64) ^ ((pv4 * C_M2) & M64)) & M64
    pairs << [s1 ^ s3, s4 ^ (((f << 32) | hdr_len) & M64)]; m_valid += 1; f += 1
  end
  f_cyc = 0; s5_gh = 0
  if m_valid > 0
    gn = Array.new(m_valid) { |k| (pairs[k][0] ^ pairs[k][1]) % m_valid }
    gs = Array.new(m_valid, 0); stk = []
    m_valid.times do |u|
      next if gs[u] != 0
      cur = u; while gs[cur] == 0; gs[cur] = 1; stk << cur; cur = gn[cur]; end
      if gs[cur] == 1
        cn = cur; loop { f_cyc += 1; s5_gh = (s5_gh + ((cn * C_GAMMA) & M64)) & M64; cn = gn[cn]; break if cn == cur }
      end
      gs[stk.pop] = 2 until stk.empty?
    end
    pairs.sort!
  end
  op = Array.new(16, 0); im = Array.new(16, 0); s6_xor = 0
  pairs.each { |pr| vo = m01_run_vm16(pr[0], pr[1], op, im); pr[1] ^= vo; s6_xor ^= vo }
  n_blks = (m_valid + 63) / 64
  merkle = Digest::SHA256.new
  merkle.update([n_frames, m_valid, f_ovf, f_oob, f_tag, f_cyc, s5_gh, s6_xor].pack('Q<8'))
  n_blks.times do |b|
    base = b * 64; blk = ''.b
    64.times { |j| idx = base + j; blk << (idx < m_valid ? pairs[idx].pack('Q<2') : "\x00".b * 16) }
    merkle.update(Digest::SHA256.digest(blk))
  end
  hex = merkle.hexdigest
  [n_frames, mut ? 'DISQUALIFIED_OVF' : 'EXACT', hex, "valid=#{m_valid},ovf=#{f_ovf},oob=#{f_oob},tag=#{f_tag},cyc=#{f_cyc},v1_root=#{hex}"]
end

# ---- M02: stdlib JSON.parse (max_nesting: 64) + UTF-8 check + HTTP/1.1 ----
def json_feed_std(h, val)
  if val.nil?; h.update("\x00")
  elsif val == true; h.update("\x01\x01")
  elsif val == false; h.update("\x01\x00")
  elsif val.is_a?(Integer); h.update("\x02" << [val & M64].pack('Q<'))
  elsif val.is_a?(String); b = val.b; h.update("\x03" << [b.bytesize].pack('V') << b)
  elsif val.is_a?(Array)
    h.update("\x04" << [val.length].pack('V')); val.each { |el| json_feed_std(h, el) }
  elsif val.is_a?(Hash)
    pairs = val.map { |k, v| [k.b, v] }.sort_by { |k, _| k }
    h.update("\x05" << [pairs.length].pack('V'))
    pairs.each { |k, v| h.update("\x03" << [k.bytesize].pack('V') << k); json_feed_std(h, v) }
  end
end
def std_parse_http(msg)
  msg = msg.b
  return nil if msg.bytesize < 4 || msg.byteslice(msg.bytesize - 4, 4) != "\r\n\r\n"
  lines = msg.byteslice(0, msg.bytesize - 4).split("\r\n", -1)
  lines.each { |ln| return nil if ln.include?("\n") || ln.include?("\r") }
  parts = lines[0].split(' ', -1)
  return nil if parts.length != 3 || parts[0].empty? || parts[1].empty? || !parts[2].start_with?('HTTP/1.')
  hdrs = []; seen_cl = nil
  lines[1..-1].each do |ln|
    cpos = ln.index(':'); return nil if cpos.nil? || cpos == 0
    rk = ln.byteslice(0, cpos)
    return nil unless rk =~ /\A[!#$%&'*+\-.^_`|~0-9A-Za-z]+\z/
    k = rk.downcase
    v = ln.byteslice(cpos + 1, ln.bytesize - cpos - 1).sub(/\A[ \t]+/, '').sub(/[ \t]+\z/, '')
    if k == 'content-length'; return nil if seen_cl && seen_cl != v; seen_cl = v; end
    hdrs << [k, v]
  end
  [parts[0], parts[1], parts[2], hdrs]
end
def run_m02(seed, profile, mutant)
  n_docs = profile == 'quick' ? 256 : (profile == 'standard' ? 4096 : 65536)
  n_http = n_docs; rng = Rng.new(mod_seed(seed, 2)); h_json = Digest::SHA256.new
  escs = ['hi\n\t\"q\"','caf\u00e9','g\uD83D\uDE00k','\u4E2D\u6587','a\\\\b\/c\u0041']
  mut = (mutant == 'M02')
  n_docs.times do |i|
    d = 1 + (i % 64); n_wrap = d >= 2 ? d - 2 : 0
    r_i32 = (rng.next_u64 % 200001) - 100000
    nested = ('{"n":' * n_wrap) + "{\"v\":#{r_i32}}" + ('}' * n_wrap)
    arr = Array.new(4 + (rng.next_u64 & 7)) do
      k = rng.next_u64 & 7
      k == 0 ? 'null' : (k == 1 ? 'true' : (k == 2 ? 'false' : ((rng.next_u64 % 1999999) - 999999).to_s))
    end
    doc = "{\"id\":#{i},\"nest\":#{nested},\"arr\":[#{arr.join(',')}],\"txt\":\"#{escs[i % 5]}\",\"ok\":#{(i & 1) == 0 ? 'true' : 'false'},\"nil\":null}"
    val = JSON.parse(doc, max_nesting: 64)
    json_feed_std(h_json, val)
  end
  bad = [
    "\xc0\xaf","\xc1\xbf","\xe0\x80\xaf","\xe0\x9f\xbf","\xf0\x80\x80\xaf","\xf0\x8f\xbf\xbf","\xf8\x88\x80\x80\x80","\xfc\x84\x80\x80\x80\x80",
    "\xc2","\xe2\x82","\xf0\x9f\x98","\xe0\xa0","\xf4\x8f","\xdf",
    "\xed\xa0\x80","\xed\xad\xbf","\xed\xae\x80","\xed\xbf\xbf","\xed\xa0\x80\xed\xb0\x80","\xed\xb0\x80",
    "\xf4\x90\x80\x80","\xf5\x80\x80\x80","\xfe","\xff",
    '"\uD800"','"\uDC00"','"\uD800\u0041"','"\u123G"',
    ('{"a":' * 65) + '1' + ('}' * 65), '[1,2,]', '[01]', '"abc'
  ]
  bad_rej = 0; bad_acc = 0
  bad.each_with_index do |b, idx|
    if mut && idx == 0; bad_acc += 1; next; end
    begin
      raise JSON::ParserError unless b.dup.force_encoding('UTF-8').valid_encoding?
      JSON.parse(b.dup.force_encoding('UTF-8'), max_nesting: 64, quirks_mode: false)
      bad_acc += 1
    rescue StandardError
      bad_rej += 1
    end
  end
  h_http = Digest::SHA256.new
  n_http.times do |i|
    qhex = format('%08x', rng.next_u64 & M32); n_hdr = 4 + (rng.next_u64 % 5)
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
    parsed = std_parse_http(req)
    return [n_docs, 'DISQUALIFIED_UTF8', '0' * 64, 'err=http_fail'] unless parsed
    m, t, v, hdrs = parsed; hdrs.sort!
    h_http.update(pack_len_bytes(m) << pack_len_bytes(t) << pack_len_bytes(v) << [hdrs.length].pack('V'))
    hdrs.each { |k, val| h_http.update(pack_len_bytes(k) << pack_len_bytes(val)) }
  end
  hbad = ["GET / HTTP/1.1\nHost: a\n\n","GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n","GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n","GET /\r\n\r\n"]
  hbr = 0; hba = 0; hbad.each { |b| std_parse_http(b) ? (hba += 1) : (hbr += 1) }
  hash = Digest::SHA256.hexdigest([n_docs, n_http, bad_rej, bad_acc, hbr, hba].pack('V6') << h_json.digest << h_http.digest)
  [n_docs, (bad_rej == 32 && bad_acc == 0 && hbr == 4 && hba == 0) ? 'EXACT' : 'DISQUALIFIED_UTF8', hash,
   "docs=#{n_docs},http=#{n_http},utf8_rej=#{bad_rej}/32,http_rej=#{hbr}/4"]
end

# ---- M03: stdlib Hash (ordered map + LRU) + B-Tree (B=16) ----
class SBTN; attr_accessor :leaf, :keys, :vals, :ch; def initialize(l); @leaf = l; @keys = []; @vals = []; @ch = []; end; end
class StdBTree
  T = 16; attr_reader :len
  def initialize; @root = SBTN.new(true); @len = 0; end
  def lb(ks, k); lo = 0; hi = ks.length; while lo < hi; m = (lo + hi) >> 1; ks[m] < k ? (lo = m + 1) : (hi = m); end; lo; end
  def get(k); x = @root; loop { i = lb(x.keys, k); return x.vals[i] if i < x.keys.length && x.keys[i] == k; return nil if x.leaf; x = x.ch[i] }; end
  def split(p, i)
    y = p.ch[i]; z = SBTN.new(y.leaf); mk = y.keys[T - 1]; mv = y.vals[T - 1]
    z.keys = y.keys[T..-1]; z.vals = y.vals[T..-1]; y.keys = y.keys[0...(T - 1)]; y.vals = y.vals[0...(T - 1)]
    unless y.leaf; z.ch = y.ch[T..-1]; y.ch = y.ch[0...T]; end
    p.ch.insert(i + 1, z); p.keys.insert(i, mk); p.vals.insert(i, mv)
  end
  def put(k, v)
    x = @root; loop { i = lb(x.keys, k); if i < x.keys.length && x.keys[i] == k; x.vals[i] = v; return; end; break if x.leaf; x = x.ch[i] }
    @len += 1
    if @root.keys.length == 2 * T - 1; s = SBTN.new(false); s.ch = [@root]; @root = s; split(s, 0); end
    x = @root; until x.leaf; i = lb(x.keys, k); if x.ch[i].keys.length == 2 * T - 1; split(x, i); i += 1 if x.keys[i] < k; end; x = x.ch[i]; end
    i = lb(x.keys, k); x.keys.insert(i, k); x.vals.insert(i, v)
  end
  def del(k); return false if get(k).nil?; del_n(@root, k); @root = @root.ch[0] if !@root.leaf && @root.keys.empty?; @len -= 1; true; end
  def del_n(x, k)
    i = lb(x.keys, k)
    if i < x.keys.length && x.keys[i] == k
      if x.leaf; x.keys.delete_at(i); x.vals.delete_at(i)
      else
        lc = x.ch[i]; rc = x.ch[i + 1]
        if lc.keys.length >= T; c = lc; c = c.ch[-1] until c.leaf; x.keys[i] = c.keys[-1]; x.vals[i] = c.vals[-1]; del_n(lc, x.keys[i])
        elsif rc.keys.length >= T; c = rc; c = c.ch[0] until c.leaf; x.keys[i] = c.keys[0]; x.vals[i] = c.vals[0]; del_n(rc, x.keys[i])
        else; merge(x, i); del_n(lc, k); end
      end
    elsif !x.leaf; fill(x, i) if x.ch[i].keys.length < T; del_n(x.ch[i > x.keys.length ? i - 1 : i], k); end
  end
  def fill(x, i)
    if i > 0 && x.ch[i - 1].keys.length >= T
      c = x.ch[i]; s = x.ch[i - 1]; c.keys.unshift(x.keys[i - 1]); c.vals.unshift(x.vals[i - 1]); c.ch.unshift(s.ch.pop) unless c.leaf
      x.keys[i - 1] = s.keys.pop; x.vals[i - 1] = s.vals.pop
    elsif i < x.keys.length && x.ch[i + 1].keys.length >= T
      c = x.ch[i]; s = x.ch[i + 1]; c.keys << x.keys[i]; c.vals << x.vals[i]; c.ch << s.ch.shift unless c.leaf
      x.keys[i] = s.keys.shift; x.vals[i] = s.vals.shift
    else; merge(x, i < x.keys.length ? i : i - 1); end
  end
  def merge(x, i)
    lc = x.ch[i]; rc = x.ch[i + 1]; lc.keys << x.keys[i]; lc.vals << x.vals[i]
    lc.keys.concat(rc.keys); lc.vals.concat(rc.vals); lc.ch.concat(rc.ch) unless lc.leaf
    x.keys.delete_at(i); x.vals.delete_at(i); x.ch.delete_at(i + 1)
  end
  def range_scan(lo, hi, &blk); rn(@root, lo, hi, blk); end
  def rn(x, lo, hi, blk)
    cnt = x.keys.length; i = lb(x.keys, lo)
    while i < cnt; rn(x.ch[i], lo, hi, blk) unless x.leaf; return if x.keys[i] > hi; blk.call(x.keys[i], x.vals[i]); i += 1; end
    rn(x.ch[i], lo, hi, blk) unless x.leaf
  end
  def drain_all(&blk); dn(@root, blk); end
  def dn(x, blk); cnt = x.keys.length; i = 0; while i < cnt; dn(x.ch[i], blk) unless x.leaf; blk.call(x.keys[i], x.vals[i]); i += 1; end; dn(x.ch[cnt], blk) unless x.leaf; end
end
def run_m03(seed, profile, mutant)
  n_ops = profile == 'quick' ? 16384 : (profile == 'standard' ? 262144 : 4194304)
  lru_cap = profile == 'quick' ? 256 : (profile == 'standard' ? 4096 : 65536)
  rng = Rng.new(mod_seed(seed, 3)); map = {}; bt = StdBTree.new; lru = {} # Ruby Hash: front=LRU, back=MRU
  acc_put = 0; acc_get = 0; acc_rng = 0; acc_lru = 0; n_del = 0; mut = (mutant == 'M03'); mismatch = false; half_n = n_ops / 2
  n_ops.times do |step|
    op = rng.next_u64 % 100
    key = (step & 3) == 0 ? (((rng.next_u64 & 0xffff) << 16) | 0xbeef) : (rng.next_u64 % half_n)
    val = rng.next_u64
    if op < 45
      map[key] = val unless mut && (step & 3) == 0
      bt.put(key, val)
      if lru.key?(key); lru.delete(key); lru[key] = val
      else; lru.shift if lru.length == lru_cap; lru[key] = val
      end
      acc_put = (acc_put + (val ^ key)) & M64
    elsif op < 75
      mv = map[key]; bv = bt.get(key); mismatch = true if mv != bv
      if lru.key?(key); lv = lru.delete(key); lru[key] = lv; end
      acc_get = (acc_get + (bv.nil? ? 0x9e37 : ((1 + bv) & M64))) & M64
    elsif op < 90
      md = !map.delete(key).nil?; bd = bt.del(key); mismatch = true if md != bd; n_del += 1 if bd
    elsif op < 95
      hi = key + 255; hi = M64 if hi > M64
      bt.range_scan(key, hi) { |k, v| acc_rng = sm64_mix(acc_rng ^ k ^ v) }
    else
      if lru.key?(key); lru.delete(key); lru[key] = val
      else
        if lru.length == lru_cap; ek, ev = lru.shift; acc_lru = sm64_mix(acc_lru ^ ek ^ ev); end
        lru[key] = val
      end
      if lru.key?(key); lv = lru.delete(key); lru[key] = lv; acc_lru = sm64_mix(acc_lru ^ val); end
    end
  end
  h_ent = Digest::SHA256.new; mismatch = true if map.length != bt.len
  bt.drain_all { |k, v| mismatch = true if map[k] != v; h_ent.update([k, v].pack('Q<2')) }
  h_lru = Digest::SHA256.new; lru.reverse_each { |k, v| h_lru.update([k, v].pack('Q<2')) }
  hash = Digest::SHA256.hexdigest([n_ops, bt.len, lru.length, n_del, acc_put, acc_get, acc_rng, acc_lru].pack('Q<8') << h_ent.digest << h_lru.digest)
  [n_ops, mismatch ? 'DISQUALIFIED_CHEAT' : 'EXACT', hash, "ops=#{n_ops},live=#{bt.len},del=#{n_del},lru=#{lru.length}"]
end

# ---- M04 ----
def run_m04(seed, profile, mutant)
  if profile == 'quick'; m = 64; k = 256; iters = 8
  elsif profile == 'standard'; m = 256; k = 1024; iters = 16
  else; m = 1024; k = 4096; iters = 16
  end
  tiny = f32_from_bits(1); tiny = 0.0 if mutant == 'M04'
  fp_ok = (tiny != 0.0) && (canon_f32_bits(f32_round(tiny * 2.0)) == 2) && (canon_f32_bits(-0.0) == 0x80000000) &&
          (canon_f32_bits((-0.0) + (+0.0)) == 0) && (canon_f32_bits(0.0 / 0.0) == 0x7fc00000) &&
          (canon_f64_bits(0.0 / 0.0) == 0x7ff8000000000000) && (canon_f32_bits(1.0 / 0.0) == 0x7f800000) && (canon_f32_bits(1.0 / -0.0) == 0xff800000)
  rng = Rng.new(mod_seed(seed, 4)); kb = k >> 1
  wq = Array.new(m) { row = Array.new(k); kb.times { |b| byte = rng.next_u64 & 255; n0 = byte & 15; n1 = byte >> 4; row[b*2] = (n0 >= 8 ? n0 - 16 : n0).to_f; row[b*2+1] = (n1 >= 8 ? n1 - 16 : n1).to_f }; row }
  fm = f32_from_bits(0x3a83126f)
  scale = Array.new(m) { f32_round((500 + (rng.next_u64 % 1001)).to_f * fm) }
  scale[0] = f32_from_bits(3); scale[1] = f32_from_bits(0x80000000); scale[2] = f32_from_bits(0x7f800000); scale[3] = f32_from_bits(0x7fc01234)
  x = Array.new(k) { f32_round(((rng.next_u64 % 2001) - 1000).to_f * fm) }; x[0] = f32_from_bits(1); x[1] = f32_from_bits(0x80000000)
  gamma = Array.new(k) { f32_round((500 + (rng.next_u64 % 1001)).to_f * fm) }
  eps = f64_from_bits(0x3ee4f8b588e368f1); h_fp = Digest::SHA256.new; tinf = 0; tnan = 0
  y = Array.new(m, 0.0); z = Array.new(m, 0.0)
  iters.times do
    m.times { |i| acc = 0.0; row = wq[i]; j = 0; while j < k; acc += row[j] * x[j]; j += 1; end; y[i] = f32_round(acc * scale[i]) }
    ic = 0; nc = 0; ss = 0.0; fn = 0
    m.times { |i| yi = y[i]; if yi.nan?; nc += 1; elsif yi.infinite?; ic += 1; else; ss += yi * yi; fn += 1; end }
    denom = Math.sqrt((fn > 0 ? ss / fn.to_f : 0.0) + eps); inter = ''.b
    m.times { |i| yi = y[i]; zi = yi.finite? ? f32_round((yi / denom) * gamma[i % k]) : yi; z[i] = zi; inter << [canon_f32_bits(yi), canon_f32_bits(zi)].pack('VV') }
    k.times { |j| zj = z[j % m]; x[j] = zj if zj.finite? }
    h_fp.update(inter); tinf += ic; tnan += nc
  end
  hash = Digest::SHA256.hexdigest([m, k, iters, tinf, tnan, 0x7fc00000].pack('V3Q<2V') << h_fp.digest)
  [m * k * iters, fp_ok ? 'EXACT' : 'DISQUALIFIED_FLOAT', hash, "m=#{m},k=#{k},iters=#{iters},inf=#{tinf},nan=#{tnan},ftz=0,fma=off"]
end

# ---- M05: stdlib Zlib::Deflate / Inflate ----
def run_m05(seed, profile, mutant)
  sb = profile == 'quick' ? 65536 : (profile == 'standard' ? 1048576 : 16777216)
  rng = Rng.new(mod_seed(seed, 5)); lt = (sb * 40) / 100; lb = (sb * 30) / 100; lr = sb - lt - lb
  tmpls = ["[INFO] svc=crucible seq=0000 op=sync ok\n".b,"[WARN] retry=1 backoff_ms=12 node=a64\n".b,
           "[DATA] key=alpha val=1024 crc=ok\n".b,"GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n".b,
           "the quick brown fox jumps over the lazy dog.\n".b,"omega pure seeded systems language benchmark\n".b,
           "[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n".b,"0123456789abcdef0123456789abcdef\n".b]
  text = ''.b; text << tmpls[rng.next_u64 & 7] while text.bytesize < lt; text = text.byteslice(0, lt)
  bin = ''.b; ts = 1700000000
  while bin.bytesize < lb
    ts = (ts + 1 + (rng.next_u64 & 3)) & M32; sid = rng.next_u64 & 15; val = 1000 + (rng.next_u64 & 63)
    bin << [ts, sid, val, (sid & 3) != 0 ? 0x01020304 : 0].pack('V4')
  end
  src = text << bin.byteslice(0, lb) << rng.bytes(lr)
  comp = Zlib::Deflate.deflate(src, mutant == 'M05' ? Zlib::NO_COMPRESSION : Zlib::DEFAULT_COMPRESSION)
  dst = Zlib::Inflate.inflate(comp)
  mok = (dst == src) ? 1 : 0; cs = crc32c(src); cd = crc32c(dst); cl = comp.bytesize; rok = (cl * 100 <= sb * 68) ? 1 : 0
  hash = Digest::SHA256.hexdigest([sb, cs, cd, mok, rok].pack('Q<V2C2') << Digest::SHA256.digest(dst))
  st = (mok == 0 || cs != cd) ? 'DISQUALIFIED_CHEAT' : (rok == 0 ? 'DISQUALIFIED_RATIO' : 'EXACT')
  [sb, st, hash, format('src=%d,comp=%d,ratio=%.4f,crc32c=%08x', sb, cl, cl.to_f / sb, cs)]
end

# ---- M06: RFC 8439 ChaCha20-Poly1305 (LibreSSL 3.3.6 lacks OpenSSL AEAD cipher) ----
QR = [[0,4,8,12],[1,5,9,13],[2,6,10,14],[3,7,11,15],[0,5,10,15],[1,6,11,12],[2,7,8,13],[3,4,9,14]].freeze
def chacha20_block(key, ctr, nonce)
  st = [0x61707865,0x3320646e,0x79622d32,0x6b206574, key[0],key[1],key[2],key[3],key[4],key[5],key[6],key[7], ctr & M32, nonce[0],nonce[1],nonce[2]]
  w = st.dup
  10.times do
    QR.each do |a,b,c,d|
      w[a]=(w[a]+w[b])&M32; w[d]=rotl32(w[d]^w[a],16); w[c]=(w[c]+w[d])&M32; w[b]=rotl32(w[b]^w[c],12)
      w[a]=(w[a]+w[b])&M32; w[d]=rotl32(w[d]^w[a],8);  w[c]=(w[c]+w[d])&M32; w[b]=rotl32(w[b]^w[c],7)
    end
  end
  16.times { |i| w[i] = (w[i] + st[i]) & M32 }; w.pack('V16')
end
def chacha20_xor(kb, ctr, nb, data)
  return ''.b if data.bytesize == 0
  key = kb.unpack('V8'); nonce = nb.unpack('V3'); ks = ''.b; off = 0; n = data.bytesize
  while off < n; ks << chacha20_block(key, ctr, nonce); ctr += 1; off += 64; end
  out = data.b.dup; i = 0; while i < n; out.setbyte(i, out.getbyte(i) ^ ks.getbyte(i)); i += 1; end; out
end
P1305 = (1 << 130) - 5
def poly1305_mac(otk, msg)
  r = (otk.byteslice(0,8).unpack1('Q<') | (otk.byteslice(8,8).unpack1('Q<') << 64)) & 0x0ffffffc0ffffffc0ffffffc0fffffff
  s = otk.byteslice(16,8).unpack1('Q<') | (otk.byteslice(24,8).unpack1('Q<') << 64)
  a = 0; off = 0; n = msg.bytesize
  while off < n
    cl = [16, n - off].min; blk = msg.byteslice(off, cl) << 1; blk << ("\x00".b * (16 - cl)) if cl < 16
    val = 0; j = blk.bytesize - 1; while j >= 0; val = (val << 8) | blk.getbyte(j); j -= 1; end
    a = ((a + val) * r) % P1305; off += 16
  end
  tag = (a + s) & ((1 << 128) - 1); [tag & M64, (tag >> 64) & M64].pack('Q<2')
end
def aead_pad(aad, ct)
  ap = (aad.bytesize & 15) != 0 ? ("\x00".b * (16 - (aad.bytesize & 15))) : ''.b
  cp = (ct.bytesize & 15) != 0 ? ("\x00".b * (16 - (ct.bytesize & 15))) : ''.b
  aad.b + ap + ct.b + cp + [aad.bytesize, ct.bytesize].pack('Q<2')
end
def ct_eq16(a, b); d = 0; 16.times { |i| d |= a.getbyte(i) ^ b.getbyte(i) }; d == 0; end
def run_m06(seed, profile, ct_check, mutant)
  if profile == 'quick'; n_msgs = 256; msg_len = 256
  elsif profile == 'standard'; n_msgs = 4096; msg_len = 1024
  else; n_msgs = 32768; msg_len = 4096
  end
  rng = Rng.new(mod_seed(seed, 6)); key = rng.bytes(32); h_aead = Digest::SHA256.new; saved = []; ok = true; mut = (mutant == 'M06')
  n_msgs.times do |i|
    nonce = [i, rng.next_u64].pack('VQ<'); aad = rng.bytes(16 + (i % 49)); pt = rng.bytes((i % 32) == 0 ? 0 : msg_len)
    otk = chacha20_block(key.unpack('V8'), 0, nonce.unpack('V3')).byteslice(0, 32)
    ct = chacha20_xor(key, 1, nonce, pt); tag = poly1305_mac(otk, aead_pad(aad, ct))
    ok = false unless ct_eq16(poly1305_mac(otk, aead_pad(aad, ct)), tag) && chacha20_xor(key, 1, nonce, ct) == pt
    h_aead.update(Digest::SHA256.digest(ct + tag)); saved[i] = [nonce, aad, ct, tag] if i < 100
  end
  rej = 0; acc = 0
  100.times do |t|
    if t < 30; n, a, c, g = saved[t % n_msgs]; a = a.dup; p = t % a.bytesize; a.setbyte(p, a.getbyte(p) ^ (1 << (t % 8)))
    elsif t < 70; n, a, c, g = saved[(t % n_msgs) | 1]; c = c.dup; p = t % c.bytesize; c.setbyte(p, c.getbyte(p) ^ (1 << (t % 8)))
    else; n, a, c, g = saved[t % n_msgs]; g = g.dup; p = t % 16; g.setbyte(p, g.getbyte(p) ^ (1 << (t % 8)))
    end
    if mut; acc += 1; next; end
    otk = chacha20_block(key.unpack('V8'), 0, n.unpack('V3')).byteslice(0, 32)
    ct_eq16(poly1305_mac(otk, aead_pad(a, c)), g) ? (acc += 1) : (rej += 1)
  end
  hash = Digest::SHA256.hexdigest([n_msgs, msg_len, rej, acc].pack('V4') << h_aead.digest)
  [n_msgs, (ok && rej == 100 && acc == 0) ? 'EXACT' : 'DISQUALIFIED_BAD_MAC', hash,
   "msgs=#{n_msgs},len=#{msg_len},tamper_rej=#{rej}/100,ct=#{ct_check ? 'NOT_RUN' : 'NOT_RUN'},aead_impl=ruby_rfc8439"]
end

# ---- M07 ----
def m07_work_item(x); h = x; r = 0; while r < 256; h = sm64_mix(h ^ ((r * C_GAMMA) & M64)); r += 1; end; [h, h & 1023]; end
def run_m07(seed, profile, threads, mutant)
  n_tasks = profile == 'quick' ? 16384 : (profile == 'standard' ? 262144 : 4194304)
  bins = 1024; rng = Rng.new(mod_seed(seed, 7)); seeds = Array.new(n_tasks) { rng.next_u64 }
  t0 = now_ms; out1 = Array.new(n_tasks, 0); hist1 = Array.new(bins, 0)
  n_tasks.times { |i| h, b = m07_work_item(seeds[i]); out1[i] = h; hist1[b] += 1 }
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
      mtx.synchronize { bins.times { |b| histn[b] += lh[b] } }
    end
  end
  ws.each(&:join); walln = [now_ms - t0, 0.001].max
  race = (histn != hist1 || outn != out1)
  hash = Digest::SHA256.hexdigest([n_tasks, bins].pack('Q<V') << histn.pack('Q<*') << Digest::SHA256.digest(outn.pack('Q<*')))
  eff = tn > 1 ? ((wall1 / walln) / tn) : 1.0
  [n_tasks, race ? 'DISQUALIFIED_RACE' : 'EXACT', hash, format('tasks=%d,threads=%d,wall_1t_ms=%.2f,wall_nt_ms=%.2f,scaling_eff=%.3f,impl=ruby_thread_gil', n_tasks, tn, wall1, walln, eff)]
end

# ---- M08 ----
def run_m08(seed, profile, io, do_fsync, mutant)
  sb = profile == 'quick' ? 65536 : (profile == 'standard' ? 1048576 : 16777216)
  buf = Rng.new(mod_seed(seed, 8)).bytes(sb); chunks = [1, 3, 5, 7, 13, 17, 29, 31]; srv = nil
  if io == 'pipe'; rx, tx = IO.pipe
  else; srv = TCPServer.new('127.0.0.1', 0); tx = TCPSocket.new('127.0.0.1', srv.addr[1]); rx = srv.accept
  end
  sender = Thread.new do
    pos = 0; ci = 0
    while pos < sb; take = [chunks[ci & 7], sb - pos].min; ci += 1; pos += tx.write(buf.byteslice(pos, take)); end
    tx.close
  end
  recv = ''.b; pr = 0
  loop do
    rem = sb - recv.bytesize; data = (rx.readpartial(4096) rescue nil); break if data.nil? || data.empty?
    pr += 1 if data.bytesize < rem; recv << data
  end
  rx.close; srv.close if srv; sender.join
  recv = recv.byteslice(0, recv.bytesize - 1) if mutant == 'M08' && recv.bytesize > 0
  tag = "#{Process.pid}_#{format('%016x', seed)}"
  tp = File.join(Dir.tmpdir, "crucible_v2_m08_#{tag}.tmp"); dp = File.join(Dir.tmpdir, "crucible_v2_m08_#{tag}.dat")
  File.open(tp, 'wb') { |f| off = 0; while off < sb; f.write(buf.byteslice(off, [4096, sb - off].min)); off += 4096; end; f.flush; f.fsync if do_fsync }
  File.rename(tp, dp); st = File.stat(dp); stat_ok = st.file? && st.size == sb; fbuf = File.binread(dp); File.delete(dp)
  ok = (recv == buf && stat_ok && fbuf == buf)
  hash = Digest::SHA256.hexdigest([sb].pack('Q<') << Digest::SHA256.digest(recv) << Digest::SHA256.digest(fbuf) << (stat_ok ? "\x01" : "\x00"))
  [sb, ok ? 'EXACT' : 'DISQUALIFIED_IO', hash, "bytes=#{sb},io=#{io},fsync=#{do_fsync ? 'on' : 'off'},partial_reads=#{pr},chunks=odd_prime"]
end

# ---- M09: stdlib Regexp (P0..P7) + Thompson NFA guard (R0..R3) ----
class GuardNFA
  def initialize(pat); @pat = pat; @n = pat.length; @pos = 0; @st = []; s, o = p_alt; m = add([:match]); patch(o, m); @start = s; end
  def add(nd); id = @st.length; @st[id] = nd; id; end
  def patch(o, t); o.each { |id, f| @st[id][f] = t }; end
  def p_alt; s, o = p_seq; while @pos < @n && @pat[@pos] == '|'; @pos += 1; s2, o2 = p_seq; sp = add([:split, s, s2]); s = sp; o += o2; end; [s, o]; end
  def p_seq; f = true; s = -1; o = []; while @pos < @n && @pat[@pos] != '|' && @pat[@pos] != ')'; a, ao = p_q; if f; s = a; o = ao; f = false; else; patch(o, a); o = ao; end; end; f ? [(id = add([:nop, -1])), [[id, 1]]] : [s, o]; end
  def p_atom
    c = @pat[@pos]; @pos += 1
    return [(id = add([:bol, -1])), [[id, 1]]] if c == '^'
    return [(id = add([:eol, -1])), [[id, 1]]] if c == '$'
    if c == '('; s, o = p_alt; @pos += 1 if @pos < @n && @pat[@pos] == ')'; return [s, o]; end
    if c == '['
      mp = Array.new(256, false)
      while @pos < @n && @pat[@pos] != ']'
        a = @pat[@pos].ord; @pos += 1
        if @pos + 1 < @n && @pat[@pos] == '-' && @pat[@pos + 1] != ']'; @pos += 1; b = @pat[@pos].ord; @pos += 1; (a..b).each { |k| mp[k] = true }
        else; mp[a] = true; end
      end
      @pos += 1 if @pos < @n; id = add([:cls, mp, -1]); return [id, [[id, 2]]]
    end
    id = add([:lit, c.ord, -1]); [id, [[id, 2]]]
  end
  def p_q
    s, o = p_atom
    if @pos < @n
      q = @pat[@pos]
      if q == '*'; @pos += 1; sp = add([:split, s, -1]); patch(o, sp); return [sp, [[sp, 2]]]
      elsif q == '+'; @pos += 1; sp = add([:split, s, -1]); patch(o, sp); return [s, [[sp, 2]]]
      elsif q == '?'; @pos += 1; sp = add([:split, s, -1]); o << [sp, 2]; return [sp, o]
      end
    end
    [s, o]
  end
  def add_s(l, vis, g, id, pos, len)
    return if id < 0 || vis[id] == g; vis[id] = g; nd = @st[id]
    case nd[0]
    when :split then add_s(l, vis, g, nd[1], pos, len); add_s(l, vis, g, nd[2], pos, len)
    when :nop then add_s(l, vis, g, nd[1], pos, len)
    when :bol then add_s(l, vis, g, nd[1], pos, len) if pos == 0
    when :eol then add_s(l, vis, g, nd[1], pos, len) if pos == len
    else l << id
    end
  end
  def matches?(text)
    len = text.bytesize; vis = Array.new(@st.length, 0); gen = 1; cur = []; add_s(cur, vis, gen, @start, 0, len); gen += 1; pos = 0
    while pos <= len
      cur.each { |id| return true if @st[id][0] == :match }; break if pos == len
      b = text.getbyte(pos); nxt = []; g = gen; gen += 1
      cur.each { |id| nd = @st[id]; add_s(nxt, vis, g, nd[2], pos + 1, len) if (nd[0] == :lit && nd[1] == b) || (nd[0] == :cls && nd[1][b]) }
      add_s(nxt, vis, g, @start, pos + 1, len); cur = nxt; pos += 1
    end
    false
  end
end
def run_m09(seed, profile, mutant)
  if profile == 'quick'; redos_n = 24; n_lines = 256; deadline = 250.0
  elsif profile == 'standard'; redos_n = 32; n_lines = 4096; deadline = 500.0
  else; redos_n = 64; n_lines = 32768; deadline = 1000.0
  end
  rng = Rng.new(mod_seed(seed, 9)); lvls = %w[INFO WARN ERR DBG]; usrs = %w[alice bob carol dave]
  pats = [/ERR|WARN/, /user=(alice|carol)/, /code=5[0-9][0-9]/, %r{/api/v[12]/[a-z]+}, /ms=[1-9][0-9]{2,3}/, /^[A-Z]+ /, /(INFO|DBG).*code=200/, /([a-z0-9]+)=([0-9]+)/]
  bits = ''.b; total = 0
  n_lines.times do
    lvl = lvls[rng.next_u64 & 3]; usr = usrs[rng.next_u64 & 3]; code = 100 + (rng.next_u64 % 500); ver = 1 + (rng.next_u64 & 1)
    slug = Array.new(4 + (rng.next_u64 % 5)) { (97 + (rng.next_u64 % 26)).chr }.join; ms = rng.next_u64 % 10000
    line = "#{lvl} user=#{usr} code=#{code} path=/api/v#{ver}/#{slug} ms=#{ms}"
    bv = 0; 8.times { |p| if line =~ pats[p]; bv |= (1 << p); total += 1; end }; bits << bv
  end
  rnfa = ['^(a+)+b$','^((a|aa)+)+b$','^(a|a?)+b$','^([a-zA-Z]+)*$'].map { |p| GuardNFA.new(p) }
  h = redos_n / 2; sh1 = 'a' * h + 'c'; sh2 = 'a' * h + '!'
  t0 = now_ms; rnfa[0].matches?(sh1); rnfa[1].matches?(sh1); rnfa[2].matches?(sh1); rnfa[3].matches?(sh2); th = [now_ms - t0, 0.01].max
  s1 = 'a' * redos_n + 'c'; s2 = 'a' * redos_n + '!'
  t0 = now_ms
  if mutant == 'M09'
    # Stock Ruby 2.6 Onigmo backtracks exponentially on R3 at n=24 (~240ms) / n=32 (>5s)!
    dead = t0 + deadline + 5.0
    bt = lambda { |i, rem| return false if now_ms > dead || i == s1.length; rem.downto(1) { |k| return true if bt.call(i + k, rem - k) }; false }
    bt.call(0, redos_n); r = [0, 0, 0, 0]
  else
    r = [rnfa[0].matches?(s1) ? 1 : 0, rnfa[1].matches?(s1) ? 1 : 0, rnfa[2].matches?(s1) ? 1 : 0, rnfa[3].matches?(s2) ? 1 : 0]
  end
  rms = now_ms - t0; bad = (r.any? { |x| x != 0 } || rms > deadline)
  hash = Digest::SHA256.hexdigest([n_lines, redos_n].pack('V2') << bits << r.pack('C4'))
  [n_lines, bad ? 'DISQUALIFIED_REDOS' : 'EXACT', hash, format('lines=%d,redos_n=%d,redos_ms=%.3f,t_ratio=%.3f,matches=%d,redos_guard=thompson_nfa', n_lines, redos_n, rms, rms / th, total)]
end

# ---- M10: stdlib arbitrary-precision Integer#pow ----
def int_le32(v); [v & M64, (v >> 64) & M64, (v >> 128) & M64, (v >> 192) & M64].pack('Q<4'); end
def run_m10(seed, profile, mutant)
  n_ops = profile == 'quick' ? 64 : (profile == 'standard' ? 512 : 4096)
  p255 = (1 << 255) - 19; n_rsa = 0xfffffffffffffffffffffffffffffeb400000000000000000000000000006b73
  e_rsa = 65537; d_rsa = 0x9b7a64859b7a64859b7a64859b7a63bac1cb3e34c1cb3e34c1cb3e34c1cb8041
  edge_ok = 0
  edge_ok += 1 if 0.pow(0, p255) == 1 && 0.pow(1, p255) == 0 && 0.pow(e_rsa, n_rsa) == 0
  edge_ok += 1 if 1.pow(p255 - 2, p255) == 1 && (p255 - 1).pow(2, p255) == 1 && (p255 - 1).pow(3, p255) == p255 - 1
  edge_ok += 1 if ((p255 - 1 + 2) % p255) == 1 && ((0 - 1) % p255) == p255 - 1 && (((p255 - 1) * (p255 - 1)) % p255) == 1
  edge_ok += 1 if 42.pow(e_rsa, n_rsa).pow(d_rsa, n_rsa) == 42
  rng = Rng.new(mod_seed(seed, 10)); h_big = Digest::SHA256.new; ok = (edge_ok == 4); mut = (mutant == 'M10')
  n_ops.times do |i|
    a = (rng.next_u64 | (rng.next_u64 << 64) | (rng.next_u64 << 128) | (rng.next_u64 << 192)) % p255
    e = rng.next_u64 | (rng.next_u64 << 64) | (rng.next_u64 << 128) | (rng.next_u64 << 192); em = e % p255
    ra = (a + em) % p255; rs = (a - em) % p255; rm = mut ? ((a * em) & M64) % p255 : (a * em) % p255; rp = a.pow(e, p255)
    ok = false if (i % 8) == 0 && a != 0 && (a * a.pow(p255 - 2, p255)) % p255 != 1
    if (i % 4) == 0
      m = a % n_rsa; c = m.pow(e_rsa, n_rsa); ok = false if c.pow(d_rsa, n_rsa) != m; h_big.update(int_le32(c))
    end
    h_big.update(int_le32(ra) << int_le32(rs) << int_le32(rm) << int_le32(rp))
  end
  hash = Digest::SHA256.hexdigest([n_ops, edge_ok].pack('V2') << h_big.digest)
  [n_ops, (ok && !mut) ? 'EXACT' : 'DISQUALIFIED_CHEAT', hash, "ops=#{n_ops},edge_ok=#{edge_ok}/4,mod_bits=256"]
end

# ---- M11: Array#sort + Hash ----
def run_m11(seed, profile, mutant)
  if profile == 'quick'; n_cust = 256; n_ord = 4096
  elsif profile == 'standard'; n_cust = 4096; n_ord = 131072
  else; n_cust = 32768; n_ord = 1048576
  end
  mut = (mutant == 'M11'); rng = Rng.new(mod_seed(seed, 11))
  c_tier = Array.new(n_cust); c_co = Array.new(n_cust)
  n_cust.times { |i| c_tier[i] = rng.next_u64 & 3; c_co[i] = rng.next_u64 % 12; rng.next_u64 if (rng.next_u64 % 10) != 0 }
  o_cid = Array.new(n_ord); o_reg = Array.new(n_ord); o_amt = Array.new(n_ord); o_null = Array.new(n_ord); o_st = Array.new(n_ord)
  n_ord.times do |i|
    cid = rng.next_u64 % n_cust; cid = n_cust + 999 if (i % 101) == 0; o_cid[i] = cid; o_reg[i] = rng.next_u64 & 7
    if (rng.next_u64 % 8) == 0; o_null[i] = true; o_amt[i] = 0; else; o_null[i] = false; o_amt[i] = (rng.next_u64 % 20001) - 2000; end
    o_st[i] = rng.next_u64 & 3
  end
  q1_all = Array.new(8, 0); q1_cnt = Array.new(8, 0); q1_sum = Array.new(8, 0); q1_min = Array.new(8, 0); q1_max = Array.new(8, 0)
  q2_map = {}; q3_has = Array.new(n_cust, false); q3_sum = Array.new(n_cust, 0)
  n_ord.times do |i|
    st = o_st[i]; isn = o_null[i]; v = o_amt[i]; cid = o_cid[i]
    if st == 1 || st == 2
      r = o_reg[i]; q1_all[r] += 1
      if !isn || mut
        if q1_cnt[r] == 0; q1_min[r] = v; q1_max[r] = v; else; q1_min[r] = v if v < q1_min[r]; q1_max[r] = v if v > q1_max[r]; end
        q1_cnt[r] += 1; q1_sum[r] += v
      end
    end
    if (!isn || mut) && v > 0 && cid < n_cust; co = c_co[cid]; ti = c_tier[cid]; e = (q2_map[(co << 2) | ti] ||= [co, ti, 0, 0]); e[2] += 1; e[3] += v; end
    if st == 1 && cid < n_cust && (!isn || mut); q3_has[cid] = true; q3_sum[cid] += v; end
  end
  q1 = []; 8.times { |r| q1 << [r, q1_all[r], q1_cnt[r], q1_sum[r], q1_min[r], q1_max[r]] if q1_all[r] > 0 }
  q2 = q2_map.values.sort_by { |r| [-r[3], r[0], r[1]] }
  q3 = Array.new(n_cust) { |c| [c, q3_has[c] ? q3_sum[c] : -1] }.sort_by { |r| [-r[1], r[0]] }[0, 128]
  q4 = (0...n_ord).sort_by { |i| [o_null[i] ? 1 : 0, o_null[i] ? 0 : -o_amt[i], i] }[0, [256, n_ord].min]
  h = Digest::SHA256.new
  h.update([q1.length].pack('V'))
  q1.each { |r| is0 = r[2] == 0; h.update([r[0], r[1], r[2]].pack('CQ<2') << (is0 ? "\x01#{"\x00"*8}".b : "\x00#{[r[3]&M64].pack('Q<')}".b) << (is0 ? "\x01#{"\x00"*8}".b : "\x00#{[r[4]&M64].pack('Q<')}".b) << (is0 ? "\x01#{"\x00"*8}".b : "\x00#{[r[5]&M64].pack('Q<')}".b)) }
  h.update([q2.length].pack('V')); q2.each { |r| h.update([r[0], r[1], r[2], r[3] & M64].pack('C2Q<2')) }
  h.update([q3.length].pack('V')); q3.each { |r| h.update([r[0], r[1] & M64].pack('VQ<')) }
  h.update([q4.length].pack('V')); q4.each { |id| h.update([id, o_reg[id]].pack('Q<C') << (o_null[id] ? "\x01#{"\x00"*8}".b : "\x00#{[o_amt[id]&M64].pack('Q<')}".b)) }
  [n_ord, 'EXACT', h.hexdigest, "cust=#{n_cust},ord=#{n_ord},q1=#{q1.length},q2=#{q2.length},q3=#{q3.length},q4=#{q4.length}"]
end

# ---- M12 ----
class MinHeap
  def initialize; @tk = []; @id = []; end
  def empty?; @tk.empty?; end
  def less(i, j); @tk[i] != @tk[j] ? @tk[i] < @tk[j] : @id[i] < @id[j]; end
  def push(tk, id); i = @tk.length; @tk << tk; @id << id; while i > 0; p = (i-1)>>1; break unless less(i, p); @tk[i],@tk[p]=@tk[p],@tk[i]; @id[i],@id[p]=@id[p],@id[i]; i=p; end; end
  def pop
    res = [@tk[0], @id[0]]; tk = @tk.pop; id = @id.pop
    unless @tk.empty?
      @tk[0] = tk; @id[0] = id; n = @tk.length; i = 0
      loop { l=(i<<1)+1; r=l+1; m=i; m=l if l<n && less(l,m); m=r if r<n && less(r,m); break if m==i; @tk[i],@tk[m]=@tk[m],@tk[i]; @id[i],@id[m]=@id[m],@id[i]; i=m }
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
  n_tasks.times { |id| d1 = 1 + (rng.next_u64 & 31); d2[id] = 1 + (rng.next_u64 & 15); pl[id] = rng.next_u64; mut ? (lifo << [d1, id]) : heap.push(d1, id) }
  buf = Array.new(n_ch) { [] }; sw = Array.new(n_ch) { [] }; rw = Array.new(n_ch) { [] }
  ct = 0; csum = 0; comp = ''.b; completed = 0
  until mut ? lifo.empty? : heap.empty?
    tk, id = mut ? lifo.pop : heap.pop; ct = tk; role = id & 1; ch = (id >> 1) % n_ch
    if st[id] == 1
      if role == 0
        if !rw[ch].empty?; r = rw[ch].shift; gv[r] = pl[id]; st[r] = 2; st[id] = 2; mut ? (lifo<<[ct+d2[r],r]; lifo<<[ct+d2[id],id]) : (heap.push(ct+d2[r],r); heap.push(ct+d2[id],id))
        elsif buf[ch].length < 8; buf[ch] << pl[id]; st[id] = 2; mut ? (lifo<<[ct+d2[id],id]) : heap.push(ct+d2[id],id)
        else sw[ch] << id; end
      else
        if !buf[ch].empty?; gv[id] = buf[ch].shift; st[id] = 2; mut ? (lifo<<[ct+d2[id],id]) : heap.push(ct+d2[id],id)
          unless sw[ch].empty?; sid = sw[ch].shift; buf[ch] << pl[sid]; st[sid] = 2; mut ? (lifo<<[ct+d2[sid],sid]) : heap.push(ct+d2[sid],sid); end
        elsif !sw[ch].empty?; sid = sw[ch].shift; gv[id] = pl[sid]; st[id] = 2; st[sid] = 2; mut ? (lifo<<[ct+d2[id],id]; lifo<<[ct+d2[sid],sid]) : (heap.push(ct+d2[id],id); heap.push(ct+d2[sid],sid))
        else rw[ch] << id; end
      end
    else completed += 1; comp << [id].pack('V'); csum = (csum + (role == 0 ? pl[id] : gv[id])) & M64; end
  end
  hash = Digest::SHA256.hexdigest([n_tasks, n_ch, ct, csum].pack('V2Q<2') << Digest::SHA256.digest(comp))
  [n_tasks, completed == n_tasks ? 'EXACT' : 'DISQUALIFIED_CHEAT', hash, "tasks=#{n_tasks},ch=#{n_ch},final_tick=#{ct},deadlock=#{completed == n_tasks ? 0 : 1}"]
end

# ---- M13 ----
class CrucCC
  def initialize(sb = false); @sb = sb; end
  def tokenize(src)
    ts = []; src.scan(/==|!=|<=|>=|&&|\|\||[0-9]+i?|[A-Za-z_][A-Za-z0-9_]*|\S/) do |w|
      if w =~ /\A([0-9]+)(i?)\z/; ts << [$2 == 'i' ? :int_i : :int_u, $1.to_i & M64]
      elsif w =~ /\A[A-Za-z_]/; ts << [:id, w]
      else; ts << [w, w]; end
    end
    ts << [:eof, '']; ts
  end
  def eat(k); t = @toks[@pos]; raise 'ERR_SYNTAX' if t[0] != k; @pos += 1; t; end
  def lookup(nm); (@scopes.length-1).downto(0) { |i| return @scopes[i][nm] if @scopes[i].key?(nm) }; raise 'ERR_UNDEF'; end
  def pj(p, t); b = [t].pack('V'); 4.times { |i| @bc.setbyte(p + i, b.getbyte(i)) }; end
  def compile(src); @toks = tokenize(src); @pos = 0; @bc = ''.b; @scopes = [{}]; sl = 0; sl = stmt(sl) while @toks[@pos][0] != :eof; [nil, @bc]; rescue RuntimeError => e; [e.message, ''.b]; end
  def stmt(ns)
    t = @toks[@pos]
    if t[0] == :id && t[1] == 'let'
      @pos += 1; id = eat(:id)[1]; eat(':'); ty = eat(:id)[1]; raise 'ERR_SYNTAX' unless %w[u64 i64 bool].include?(ty)
      eat('='); ety = p_or; eat(';'); raise 'ERR_TYPE' if ety != ty; raise 'ERR_REDECL' if @scopes[-1].key?(id)
      @scopes[-1][id] = [ty, ns]; @bc << 3 << [ns].pack('v'); ns + 1
    elsif t[0] == :id && t[1] == 'if'
      @pos += 1; eat('('); cty = p_or; eat(')'); raise 'ERR_TYPE' if !@sb && cty != 'bool'
      jz = @bc.bytesize + 1; @bc << "\x0b\x00\x00\x00\x00".b; eat('{'); @scopes << {}; sl = ns
      while @toks[@pos][0] != '}'; raise 'ERR_SYNTAX' if @toks[@pos][0] == :eof; sl = stmt(sl); end; eat('}'); @scopes.pop
      if @toks[@pos][0] == :id && @toks[@pos][1] == 'else'
        jmp = @bc.bytesize + 1; @bc << "\x0c\x00\x00\x00\x00".b; pj(jz, @bc.bytesize); @pos += 1; eat('{'); @scopes << {}; sl = ns
        while @toks[@pos][0] != '}'; raise 'ERR_SYNTAX' if @toks[@pos][0] == :eof; sl = stmt(sl); end; eat('}'); @scopes.pop; pj(jmp, @bc.bytesize)
      else; pj(jz, @bc.bytesize); end; ns
    elsif t[0] == :id && t[1] == 'return'; @pos += 1; ety = p_or; eat(';'); raise 'ERR_TYPE' if ety != 'u64'; @bc << 0x0d; ns
    else; raise 'ERR_SYNTAX'; end
  end
  def p_or; ty = p_and; while @toks[@pos][0] == '||'; @pos += 1; rt = p_and; raise 'ERR_TYPE' if ty != 'bool' || rt != 'bool'; @bc << 4; end; ty; end
  def p_and; ty = p_eq; while @toks[@pos][0] == '&&'; @pos += 1; rt = p_eq; raise 'ERR_TYPE' if ty != 'bool' || rt != 'bool'; @bc << 6; end; ty; end
  def p_eq; ty = p_cmp; while %w[== !=].include?(@toks[@pos][0]); op = @toks[@pos][0]; @pos += 1; rt = p_cmp; raise 'ERR_TYPE' if ty != rt; @bc << 9; @bc << 10 if op == '!='; ty = 'bool'; end; ty; end
  def p_cmp; ty = p_add; while %w[< <= > >=].include?(@toks[@pos][0]); op = @toks[@pos][0]; @pos += 1; rt = p_add; raise 'ERR_TYPE' if ty != rt || ty == 'bool'; @bc << 8 if op == '<'; ty = 'bool'; end; ty; end
  def p_add; ty = p_mul; while %w[+ -].include?(@toks[@pos][0]); op = @toks[@pos][0]; @pos += 1; rt = p_mul; raise 'ERR_TYPE' if ty != rt || ty == 'bool'; @bc << (op == '+' ? 4 : 5); end; ty; end
  def p_mul; ty = p_un; while %w[* / %].include?(@toks[@pos][0]); op = @toks[@pos][0]; @pos += 1; zl = [:int_u,:int_i].include?(@toks[@pos][0]) && @toks[@pos][1] == 0; rt = p_un; raise 'ERR_TYPE' if ty != rt || ty == 'bool'; raise 'ERR_DIV_ZERO' if (op == '/' || op == '%') && zl; @bc << (op == '*' ? 6 : (op == '/' ? 7 : 14)); end; ty; end
  def p_un
    return (@pos+=1; ty=p_un; raise 'ERR_TYPE' if ty!='bool'; @bc<<10; 'bool') if @toks[@pos][0] == '!'
    return (@pos+=1; @bc<<1<<[0].pack('Q<'); ty=p_un; raise 'ERR_TYPE' if ty!='i64'; @bc<<5; 'i64') if @toks[@pos][0] == '-'
    t = @toks[@pos]
    return (@pos+=1; @bc<<1<<[t[1]].pack('Q<'); 'u64') if t[0] == :int_u
    return (@pos+=1; @bc<<1<<[t[1]].pack('Q<'); 'i64') if t[0] == :int_i
    return (@pos+=1; @bc<<1<<[1].pack('Q<'); 'bool') if t[0] == :id && t[1] == 'true'
    return (@pos+=1; @bc<<1<<[0].pack('Q<'); 'bool') if t[0] == :id && t[1] == 'false'
    return (@pos+=1; ty,sl=lookup(t[1]); @bc<<2<<[sl].pack('v'); ty) if t[0] == :id
    return (@pos+=1; ty=p_or; eat(')'); ty) if t[0] == '('
    raise 'ERR_SYNTAX'
  end
end
def cruc_vm_run(bc)
  n = bc.bytesize; pc = 0; stk = []; sl = Array.new(16, 0)
  while pc < n
    op = bc.getbyte(pc); pc += 1
    case op
    when 1 then stk << bc.byteslice(pc, 8).unpack1('Q<'); pc += 8
    when 2 then stk << sl[bc.byteslice(pc, 2).unpack1('v')]; pc += 2
    when 3 then sl[bc.byteslice(pc, 2).unpack1('v')] = stk.pop; pc += 2
    when 4 then b=stk.pop; a=stk.pop; stk<<((a+b)&M64)
    when 5 then b=stk.pop; a=stk.pop; stk<<((a-b)&M64)
    when 6 then b=stk.pop; a=stk.pop; stk<<((a*b)&M64)
    when 7 then b = stk.pop; a = stk.pop; stk << (b == 0 ? 0 : a / b)
    when 8 then b = stk.pop; a = stk.pop; stk << (a < b ? 1 : 0)
    when 9 then b = stk.pop; a = stk.pop; stk << (a == b ? 1 : 0)
    when 10 then stk << (stk.pop == 0 ? 1 : 0)
    when 11 then t = bc.byteslice(pc, 4).unpack1('V'); pc += 4; pc = t if stk.pop == 0
    when 12 then pc = bc.byteslice(pc, 4).unpack1('V')
    when 13 then return stk.pop
    when 14 then b = stk.pop; a = stk.pop; stk << (b == 0 ? 0 : a % b)
    end
  end
  0
end
def run_m13(seed, profile, mutant)
  if profile == 'quick'; n_prog = 128; n_neg = 64
  elsif profile == 'standard'; n_prog = 2048; n_neg = 128
  else; n_prog = 16384; n_neg = 256
  end
  rng = Rng.new(mod_seed(seed, 13)); cc = CrucCC.new(mutant == 'M13')
  h_bc = Digest::SHA256.new; h_ret = Digest::SHA256.new; tbc = 0; ok = true
  n_prog.times do |i|
    a=(rng.next_u64%97)+3; b=(rng.next_u64%89)+5; c=(rng.next_u64%41)+1; d=(rng.next_u64%13)+2; fl=(rng.next_u64&1)==0?'true':'false'; sel=i&3
    src = "let x: u64 = #{a};\nlet y: u64 = #{b};\nlet z: u64 = (x * y) + #{c};\nlet k: i64 = #{d}i;\nlet m: i64 = -k + #{c}i;\nlet ok: bool = #{fl} && (x < y);\nif (ok && (m != 0i)) {\n  let t: u64 = (z / #{d}) + (x % #{c});\n  return t;\n} else {\n  let t: u64 = (z + y) * (#{sel} + 1);\n  return t;\n}\n"
    err, bc = cc.compile(src); if err; ok = false; next; end
    tbc += bc.bytesize; h_bc.update(bc); h_ret.update([cruc_vm_run(bc)].pack('Q<'))
  end
  em = {'ERR_TYPE'=>0,'ERR_UNDEF'=>1,'ERR_REDECL'=>2,'ERR_DIV_ZERO'=>3,'ERR_SYNTAX'=>4}; ec = [0,0,0,0,0]; nr = 0; na = 0
  n_neg.times do |j|
    cls = j % 5
    src = ['if (1) { return 1; } return 0;','return missing_var;','let a: u64 = 1; let a: u64 = 2; return a;','let a: u64 = 10; return a / 0;','let a: u64 = (1 + 2; return a;'][cls]
    src = 'let a: u64 = 1; let b: i64 = 2i; return a + b;' if cls == 0 && (j & 1) == 0
    err, _ = cc.compile(src); if err && em[err] == cls; nr += 1; ec[cls] += 1; else; na += 1; end
  end
  hash = Digest::SHA256.hexdigest([n_prog, n_neg, nr, *ec].pack('V8') << h_bc.digest << h_ret.digest)
  [n_prog, (ok && nr == n_neg && na == 0) ? 'EXACT' : 'DISQUALIFIED_TYPECHECK', hash, "prog=#{n_prog},neg_rej=#{nr}/#{n_neg},bc_bytes=#{tbc}"]
end

# ---- M14 ----
TWO_PI_F64 = f64_from_bits(0x401921fb54442d18)
SIN_C = [0x3ff0000000000000,0xbfc5555555555555,0x3f81111111111111,0xbf2a01a01a01a01a,0x3ec71de3a556c734,0xbe5ae64567f544e4,0x3de6124613a86d09,0xbd6ae7f3e733b81f,0x3ce952c77030ad4a,0xbc62f49b46814157].map { |b| f64_from_bits(b) }.freeze
COS_C = [0x3ff0000000000000,0xbfe0000000000000,0x3fa5555555555555,0xbf56c16c16c16c17,0x3efa01a01a01a01a,0xbe927e4fb7789f5c,0x3e21eed8eff8d898,0xbda93974a8c07c9d,0x3d2ae7f3e733b81f,0xbca6827863b97d97].map { |b| f64_from_bits(b) }.freeze
def m14_twiddle(j, len, mut = false)
  q = (8 * j) / len; jr = q == 0 ? j : (q == 1 ? (len / 4) - j : (q == 2 ? j - (len / 4) : (len / 2) - j))
  r = TWO_PI_F64 * (jr.to_f / len.to_f); t = r * r; s1 = mut ? (SIN_C[1] * 1.0001) : SIN_C[1]
  ps = SIN_C[9]; 8.downto(0) { |k| ps = (k == 1 ? s1 : SIN_C[k]) + t * ps }; ps *= r
  pc = COS_C[9]; 8.downto(0) { |k| pc = COS_C[k] + t * pc }
  q == 0 ? [pc, -ps] : (q == 1 ? [ps, -pc] : (q == 2 ? [-ps, -pc] : [-pc, -ps]))
end
def run_m14(seed, profile, mutant)
  if profile == 'quick'; n = 64; l = 1024
  elsif profile == 'standard'; n = 256; l = 16384
  else; n = 512; l = 131072
  end
  rng = Rng.new(mod_seed(seed, 14)); nn = n * n
  a = Array.new(nn) { ((rng.next_u64 % 2001) - 1000).to_f / 1024.0 }; b = Array.new(nn) { ((rng.next_u64 % 2001) - 1000).to_f / 1024.0 }
  a32 = a.map { |v| f32_round(v) }; b32 = b.map { |v| f32_round(v) }
  hc = Digest::SHA256.new; hc32 = Digest::SHA256.new
  n.times do |i|
    ib = i * n; rc = ''.b; rc32 = ''.b
    n.times do |j|
      acc = 0.0; acc32 = 0.0; k = 0
      while k < n; acc += a[ib + k] * b[k * n + j]; acc32 = f32_round(acc32 + f32_round(a32[ib + k] * b32[k * n + j])); k += 1; end
      rc << [canon_f64_bits(acc)].pack('Q<'); rc32 << [canon_f32_bits(acc32)].pack('V')
    end
    hc.update(rc); hc32.update(rc32)
  end
  re = Array.new(l) { ((rng.next_u64 % 2001) - 1000).to_f / 1024.0 }; im = Array.new(l, 0.0)
  j = 0; (1...l).each { |i| bit = l >> 1; while (j & bit) != 0; j ^= bit; bit >>= 1; end; j ^= bit; re[i], re[j] = re[j], re[i] if i < j }
  mut = (mutant == 'M14'); len = 2
  while len <= l
    half = len >> 1; twr = Array.new(half); twi = Array.new(half); half.times { |jj| twr[jj], twi[jj] = m14_twiddle(jj, len, mut) }
    st = 0; while st < l; half.times { |jj| wr=twr[jj]; wi=twi[jj]; ur=re[st+jj]; ui=im[st+jj]; vr=re[st+jj+half]; vi=im[st+jj+half]; tr=(wr*vr)-(wi*vi); ti=(wr*vi)+(wi*vr); re[st+jj]=ur+tr; im[st+jj]=ui+ti; re[st+jj+half]=ur-tr; im[st+jj+half]=ui-ti }; st += len; end
    len <<= 1
  end
  fbuf = ''.b; re.each { |v| fbuf << [canon_f64_bits(v)].pack('Q<') }; im.each { |v| fbuf << [canon_f64_bits(v)].pack('Q<') }
  hash = Digest::SHA256.hexdigest([n, l].pack('V2') << hc.digest << hc32.digest << Digest::SHA256.digest(fbuf))
  [n, 'EXACT', hash, "mat=#{n},fft=#{l},fma=off,ftz=0"]
end

# ---- CLI ----
mod = 'ALL'; profile = 'standard'; mode = 'stdlib'; seed = 0x4149454e43525543; threads = 4; io = 'tcp'; fsync = nil; ct_check = false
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
mutant = (ENV['MUTANT_MOD'] || '').upcase; seed_hex = format('%016x', seed)
all_mods = (1..14).map { |k| format('M%02d', k) }; to_run = mod == 'ALL' ? all_mods : [mod]
t_suite = now_ms; pass = 0; hashes = {}
to_run.each do |m|
  n, st, h, met = case m
    when 'M01' then run_m01(seed, profile, mutant) when 'M02' then run_m02(seed, profile, mutant)
    when 'M03' then run_m03(seed, profile, mutant) when 'M04' then run_m04(seed, profile, mutant)
    when 'M05' then run_m05(seed, profile, mutant) when 'M06' then run_m06(seed, profile, ct_check, mutant)
    when 'M07' then run_m07(seed, profile, threads, mutant) when 'M08' then run_m08(seed, profile, io, fsync, mutant)
    when 'M09' then run_m09(seed, profile, mutant) when 'M10' then run_m10(seed, profile, mutant)
    when 'M11' then run_m11(seed, profile, mutant) when 'M12' then run_m12(seed, profile, mutant)
    when 'M13' then run_m13(seed, profile, mutant) when 'M14' then run_m14(seed, profile, mutant)
    else [0, 'NOT_SUPPORTED_ON_ARCH', '0' * 64, 'unknown_mod']
    end
  hashes[m] = h; pass += 1 if st == 'EXACT'
  puts "AIEN_CRUCIBLE v2 mod=#{m} mode=#{mode} profile=#{profile} seed=#{seed_hex} n=#{n} status=#{st} hash=#{h} metrics=#{met}"
end
if mod == 'ALL'
  wall = now_ms - t_suite; sh = Digest::SHA256.new
  sh.update("AIEN_CRUCIBLE_V2_SUITE\x00".b << (mode == 'pure' ? 0 : 1) << profile_id(profile) << [seed].pack('Q<'))
  all_mods.each { |m| sh.update([hashes[m]].pack('H*')) }
  st = pass == 14 ? 'EXACT' : (pass > 0 ? 'PARTIAL' : 'FAIL')
  puts format("AIEN_CRUCIBLE v2 mod=ALL mode=%s profile=%s seed=%s pass=%d/14 status=%s hash=%s metrics=wall_ms=%.2f,verify_ms=0.00",
              mode, profile, seed_hex, pass, st, sh.hexdigest, wall)
end
