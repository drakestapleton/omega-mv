<?php
// AIEN Crucible v2.0 - PHP 8.4 stdlib mode (built-in PHP extensions only, zero Composer packages).
// Uses: hash('sha256'/'crc32c'), json_decode, gzcompress/gzuncompress, sodium ChaCha20-Poly1305,
//       gmp (256-bit BigInt), preg_match (P0..P7; Thompson NFA guard for R0..R3 because PCRE2
//       backtracks exponentially on R0 at n=24), SplPriorityQueue/SplQueue, usort,
//       pcntl_fork/shmop/sysvsem, stream_socket_server/pair/select.
// Run: php crucible_v2_stdlib.php [--mod M01..M14|all] [--profile quick|standard|stress]
//      [--mode stdlib] [--seed <hex>] [--threads <T>] [--io tcp|pipe]
//      [--fsync on|off] [--ct-check] [--mem-limit <MiB>] [--verify-only]
// Mutant negative control: MUTANT_MOD=Mxx env var.
declare(strict_types=1);

const U64_MAX = -1;
const C_GAMMA = -7046029254386353131;
const C_M1    = -4658895280553007687;
const C_M2    = -7723592293110705685;
const E2M1    = [0,2,4,6,8,12,16,24, 0,-2,-4,-6,-8,-12,-16,-24];

function u64_shr(int $x, int $n): int {
  if ($n === 0) return $x;
  if ($n >= 64) return 0;
  return ($x >> $n) & (0x7fffffffffffffff >> ($n - 1));
}
function u64_ult(int $a, int $b): bool { return ($a ^ PHP_INT_MIN) < ($b ^ PHP_INT_MIN); }
function u64_add(int $a, int $b): int {
  $lo = ($a & 0xffffffff) + ($b & 0xffffffff);
  $hi = (($a >> 32) & 0xffffffff) + (($b >> 32) & 0xffffffff) + ($lo >> 32);
  return (($hi & 0xffffffff) << 32) | ($lo & 0xffffffff);
}
function u64_sub(int $a, int $b): int {
  $lo = ($a & 0xffffffff) - ($b & 0xffffffff);
  $borrow = $lo < 0 ? 1 : 0;
  $hi = (($a >> 32) & 0xffffffff) - (($b >> 32) & 0xffffffff) - $borrow;
  return (($hi & 0xffffffff) << 32) | ($lo & 0xffffffff);
}
function u64_mul(int $a, int $b): int {
  $alo = $a & 0xffffffff; $ahi = ($a >> 32) & 0xffffffff;
  $blo = $b & 0xffffffff; $bhi = ($b >> 32) & 0xffffffff;
  $b0 = $blo & 0xffff; $b1 = $blo >> 16;
  $t0 = $alo * $b0; $t1 = $alo * $b1;
  $s = $t0 + (($t1 & 0xffff) << 16);
  $lo32 = $s & 0xffffffff;
  $c1 = ($s >> 32) + ($t1 >> 16);
  $c2 = (($alo & 0xffff) * $bhi) + ((($alo >> 16) * ($bhi & 0xffff)) << 16);
  $c3 = (($ahi & 0xffff) * $blo) + ((($ahi >> 16) * ($blo & 0xffff)) << 16);
  $hi32 = ($c1 + ($c2 & 0xffffffff) + ($c3 & 0xffffffff)) & 0xffffffff;
  return ($hi32 << 32) | $lo32;
}
function u64_mod_pos(int $x, int $m): int {
  if ($x >= 0) return $x % $m;
  $half = ($x >> 1) & 0x7fffffffffffffff;
  return ((($half % $m) * 2) + ($x & 1)) % $m;
}
function u64_divmod_u64(int $a, int $b): array {
  if ($a >= 0 && $b > 0) return [intdiv($a, $b), $a % $b];
  if ($b < 0) return u64_ult($a, $b) ? [0, $a] : [1, u64_sub($a, $b)];
  $q = 0; $r = 0;
  for ($i = 63; $i >= 0; $i--) {
    $r = ($r << 1) | (u64_shr($a, $i) & 1);
    if (!u64_ult($r, $b)) { $r = u64_sub($r, $b); $q |= (1 << $i); }
  }
  return [$q, $r];
}
function u64_hex16(int $x): string {
  return sprintf('%08x%08x', u64_shr($x, 32) & 0xffffffff, $x & 0xffffffff);
}
function u64_parse_hex(string $s): int {
  $s = trim($s);
  if (strlen($s) >= 2 && $s[0] === '0' && ($s[1] === 'x' || $s[1] === 'X')) $s = substr($s, 2);
  $s = str_pad(strtolower($s), 16, '0', STR_PAD_LEFT);
  return ((hexdec(substr($s, 0, 8)) & 0xffffffff) << 32) | (hexdec(substr($s, 8, 8)) & 0xffffffff);
}
function clz64(int $x): int {
  $n = 0;
  if (($x & (-4294967296)) === 0) { $n += 32; $x <<= 32; }
  if (($x & (-281474976710656)) === 0) { $n += 16; $x <<= 16; }
  if (($x & (-72057594037927936)) === 0) { $n += 8; $x <<= 8; }
  if (($x & (-1152921504606846976)) === 0) { $n += 4; $x <<= 4; }
  if (($x & (-4611686018427387904)) === 0) { $n += 2; $x <<= 2; }
  if (($x & PHP_INT_MIN) === 0) $n += 1;
  return $n;
}
function ctz64(int $x): int {
  $n = 0;
  if (($x & 0xffffffff) === 0) { $n += 32; $x = u64_shr($x, 32); }
  if (($x & 0xffff) === 0) { $n += 16; $x = u64_shr($x, 16); }
  if (($x & 0xff) === 0) { $n += 8; $x = u64_shr($x, 8); }
  if (($x & 0xf) === 0) { $n += 4; $x = u64_shr($x, 4); }
  if (($x & 0x3) === 0) { $n += 2; $x = u64_shr($x, 2); }
  if (($x & 0x1) === 0) $n += 1;
  return $n;
}
function sm64_mix(int $z): int {
  $z = u64_mul($z ^ u64_shr($z, 30), C_M1);
  $z = u64_mul($z ^ u64_shr($z, 27), C_M2);
  return $z ^ u64_shr($z, 31);
}
function sm64_next(int &$s): int { $s = u64_add($s, C_GAMMA); return sm64_mix($s); }
function mod_seed(int $seed, int $id): int { return ($id === 1) ? $seed : sm64_mix($seed ^ u64_mul($id, C_GAMMA)); }
function pack_len_bytes(string $b): string { return pack('V', strlen($b)) . $b; }
function prng_bytes(int &$s, int $len): string {
  $w = intdiv($len + 7, 8); $out = '';
  for ($i = 0; $i < $w; $i++) $out .= pack('P', sm64_next($s));
  return (strlen($out) > $len) ? substr($out, 0, $len) : $out;
}
function f32_from_bits(int $bits): float { return unpack('g', pack('V', $bits & 0xffffffff))[1]; }
function f32_round(float $x): float { return unpack('g', pack('g', $x))[1]; }
function canon_f32_bits(float $x): int { return is_nan($x) ? 0x7fc00000 : (unpack('V', pack('g', $x))[1] & 0xffffffff); }
function f64_from_bits(int $bits): float { return unpack('e', pack('P', $bits))[1]; }
function f64_from_hex(string $hex): float { return f64_from_bits(u64_parse_hex($hex)); }
function canon_f64_bits(float $x): int { return is_nan($x) ? 0x7ff8000000000000 : unpack('P', pack('e', $x))[1]; }
function now_ms(): float { return hrtime(true) / 1e6; }
function profile_id(string $profile): int { return ($profile === 'quick') ? 0 : (($profile === 'standard') ? 1 : 2); }
function sha256_raw(string $s): string { return hash('sha256', $s, true); }
function sha256_hex(string $s): string { return hash('sha256', $s, false); }

// ---- M01 ----
function m01_get_bits(array &$pay, int $bp, int $nb): int {
  $bi = $bp >> 3; $sh = $bp & 7;
  return (($pay[$bi] | ($pay[$bi + 1] << 8) | ($pay[$bi + 2] << 16)) >> $sh) & ((1 << $nb) - 1);
}
function m01_run_vm16(int $kh, int $kl): int {
  $op = []; $im = []; $x = $kh ^ $kl;
  for ($i = 0; $i < 8; $i++) {
    $op[$i] = u64_shr($kh, $i * 8) & 15; $op[$i + 8] = u64_shr($kl, $i * 8) & 15;
    $iv = u64_shr($x, $i * 4) & 255; $im[$i] = $iv; $im[$i + 8] = $iv;
  }
  $op[15] = 15;
  $r0 = $kh; $r1 = $kl;
  $r2 = $r0 ^ u64_mul(2, C_GAMMA); $r3 = $r1 ^ u64_mul(3, C_GAMMA);
  $r4 = $r2 ^ u64_mul(4, C_GAMMA); $r5 = $r3 ^ u64_mul(5, C_GAMMA);
  $r6 = $r4 ^ u64_mul(6, C_GAMMA); $r7 = $r5 ^ u64_mul(7, C_GAMMA);
  $ip = 0;
  for ($steps = 0; $steps < 64; $steps++) {
    $o = $op[$ip & 15]; $imm = $im[$ip & 15];
    switch ($o) {
      case 0: $r0 = u64_add(u64_add($r0, $r1), $imm); $ip++; break;
      case 1: $r1 = u64_sub($r1, $r2) ^ $imm; $ip++; break;
      case 2: $s = ($imm & 31) + 1; $t = $r2 ^ $r3; $r2 = ($t << $s) | u64_shr($t, 64 - $s); $ip++; break;
      case 3: $s = ($imm & 31) + 1; $t = u64_add($r3, $r4); $r3 = u64_shr($t, $s) | ($t << (64 - $s)); $ip++; break;
      case 4: $r4 = u64_mul($r4, $r5 | 1); $ip++; break;
      case 5: $r5 = u64_add($r5 ^ u64_shr($r6, $imm & 7), $imm); $ip++; break;
      case 6: $r6 = u64_add(u64_add($r6, $r7 & 65535), $imm); $ip++; break;
      case 7: $r7 = u64_add($r7 ^ $r0, clz64($r1 | 1)); $ip++; break;
      case 8: $r0 = u64_add($r0 ^ $r4, ctz64($r2 | 1)); $ip++; break;
      case 9: $r1 = u64_add($r1, $r3 ^ $r6); $ip++; break;
      case 10: $t = $r0; $r0 = $r2; $r2 = $r4; $r4 = $r6; $r6 = $t ^ $imm; $ip++; break;
      case 11: $t = $r1; $r1 = $r3; $r3 = $r5; $r5 = $r7; $r7 = u64_add($t, $imm); $ip++; break;
      case 12: $r2 = u64_ult($r0, $r1) ? u64_add($r2, $imm) : ($r2 ^ $imm); $ip++; break;
      case 13: $r3 = u64_mul($r3 ^ u64_shr($r3, 17), C_M1); $ip++; break;
      case 14: $ip = (($r0 & 3) !== 0) ? (($ip + 1 + ($imm & 3)) & 15) : (($ip + 1) & 15); break;
      default: return $r0 ^ $r1 ^ $r2 ^ $r3 ^ $r4 ^ $r5 ^ $r6 ^ $r7;
    }
  }
  return $r0 ^ $r1 ^ $r2 ^ $r3 ^ $r4 ^ $r5 ^ $r6 ^ $r7;
}
function run_m01(int $seed, string $profile, string $mutant): array {
  $n_frames = ($profile === 'quick') ? 4096 : (($profile === 'standard') ? 262144 : 4194304);
  $s = mod_seed($seed, 1);
  $peq = [];
  for ($i = 0; $i < 256; $i++) $peq[$i] = sm64_next($s);
  $pairs = [];
  $pay = array_fill(0, 256, 0); $dec = array_fill(0, 16, 0);
  $m_valid = 0; $f_ovf = 0; $f_oob = 0; $f_tag = 0;
  $mut = ($mutant === 'M01');

  for ($f = 0; $f < $n_frames; $f++) {
    $w0 = sm64_next($s);
    for ($wi = 0; $wi < 31; $wi++) {
      $v = sm64_next($s); $o = $wi * 8;
      for ($bi = 0; $bi < 8; $bi++) $pay[$o + $bi] = u64_shr($v, $bi * 8) & 255;
    }
    $hdr_off = $w0 & 15;
    $hdr_len = 64 + (u64_shr($w0, 4) & 127);
    $hdr_tag = u64_shr($w0, 12) & 3;
    if (($f % 17) === 3) { $hdr_off = -8; $hdr_len = 24; $hdr_tag = 1; }
    elseif (($f % 19) === 5) { $hdr_off = 200; $hdr_len = 80; $hdr_tag = 2; }
    elseif (($f % 23) === 7) { $hdr_tag = 4 + ($f & 3); }
    if (!$mut && u64_ult(u64_sub(U64_MAX, $hdr_len), $hdr_off)) { $f_ovf++; continue; }
    $hdr_end = u64_add($hdr_off, $hdr_len);
    if (u64_ult(248, $hdr_end)) { $f_oob++; continue; }
    if (!u64_ult($hdr_tag, 4)) { $f_tag++; continue; }
    if ($mut && $hdr_off < 0) $hdr_off = 0;

    $bp = $hdr_off * 8 + ($f & 7);
    $rans = 65536 | $pay[$hdr_off] | ($pay[$hdr_off + 1] << 8);
    $rpos = $hdr_off + 2; $s1 = $hdr_tag;
    for ($i = 0; $i < 16; $i++) {
      $flg = m01_get_bits($pay, $bp, 1); $bp += 1;
      $nib = m01_get_bits($pay, $bp, 4); $bp += 4;
      $q = ctz64($nib | 16);
      $r4 = m01_get_bits($pay, $bp, 4); $bp += 4;
      $rice = ($q << 4) | $r4;
      $rlow = $rans & 4095; $sym = $rlow >> 8;
      $rans = 256 * ($rans >> 12) + ($rlow - ($sym << 8));
      while ($rans < 65536) { if ($rpos >= $hdr_end) $rpos = $hdr_off; $rans = ($rans << 8) | $pay[$rpos++]; }
      $db = ($rice ^ ($sym << 4) ^ ($flg * 90)) & 255;
      $dec[$i] = $db;
      $s1 = u64_mul($s1, 1315423911) ^ $db ^ ($rans & 255);
    }
    $pv = U64_MAX; $mv = 0; $sc = 64; $cls = 0;
    for ($p = $hdr_off; $p < $hdr_end; $p++) {
      $b = $pay[$p]; $eqv = $peq[$b]; $xv = $eqv | $mv;
      $xh = (u64_add($eqv & $pv, $pv) ^ $pv) | $eqv;
      $ph = $mv | (~($xh | $pv)); $mh = $pv & $xh;
      if ((u64_shr($ph, 63) & 1) !== 0) $sc = u64_add($sc, 1);
      elseif ((u64_shr($mh, 63) & 1) !== 0) $sc = u64_sub($sc, 1);
      $ph = ($ph << 1) | 1; $mh = $mh << 1;
      $pv = $mh | (~($xv | $ph)); $mv = $ph & $xv;
      $cls = ($cls << 5) ^ $cls ^ $b ^ ($b >> 4);
    }
    $s3 = $pv ^ $mv ^ u64_mul($sc, C_GAMMA) ^ $cls;
    $shift = $pay[$hdr_off] & 7; $dot = 0; $base = $hdr_off + 2;
    for ($i = 0; $i < 16; $i++) {
      $pb = $pay[$base + $i]; $j0 = $i * 2; $j1 = $j0 + 1;
      $a0 = ($dec[$j0 & 15] ^ (($j0 * 17) & 255)) - 128;
      $a1 = ($dec[$j1 & 15] ^ (($j1 * 17) & 255)) - 128;
      $dot = u64_add($dot, u64_mul(E2M1[$pb & 15] << $shift, $a0));
      $dot = u64_add($dot, u64_mul(E2M1[$pb >> 4] << $shift, $a1));
    }
    $qv = ($dot ^ $s1) & 65535; $pv4 = ($s3 ^ $hdr_len) & 65535;
    for ($step = 0; $step < 4; $step++) {
      $pv4 = u64_sub($pv4, u64_shr($qv, 2));
      $qv = u64_add(u64_add($qv, u64_shr($pv4, 1)), $dot & 63);
    }
    $s4 = $dot ^ u64_mul($qv, C_M1) ^ u64_mul($pv4, C_M2);
    $pairs[$m_valid++] = [$s1 ^ $s3, $s4 ^ (($f << 32) | $hdr_len)];
  }

  $f_cyc = 0; $s5_gh = 0;
  if ($m_valid > 0) {
    $g_next = []; $g_state = array_fill(0, $m_valid, 0); $g_stk = [];
    for ($k = 0; $k < $m_valid; $k++) $g_next[$k] = u64_mod_pos($pairs[$k][0] ^ $pairs[$k][1], $m_valid);
    for ($u = 0; $u < $m_valid; $u++) {
      if ($g_state[$u] === 0) {
        $sp = 0; $cur = $u;
        while ($g_state[$cur] === 0) { $g_state[$cur] = 1; $g_stk[$sp++] = $cur; $cur = $g_next[$cur]; }
        if ($g_state[$cur] === 1) {
          $cnode = $cur; $clen = 0;
          while (true) { $clen++; $s5_gh = u64_add($s5_gh, u64_mul($cnode, C_GAMMA)); $cnode = $g_next[$cnode]; if ($cnode === $cur) break; }
          $f_cyc += $clen;
        }
        while ($sp > 0) $g_state[$g_stk[--$sp]] = 2;
      }
    }
    usort($pairs, function($a, $b) {
      if ($a[0] !== $b[0]) return u64_ult($a[0], $b[0]) ? -1 : 1;
      if ($a[1] !== $b[1]) return u64_ult($a[1], $b[1]) ? -1 : 1;
      return 0;
    });
  }
  $s6_xor = 0;
  for ($k = 0; $k < $m_valid; $k++) {
    $vo = m01_run_vm16($pairs[$k][0], $pairs[$k][1]);
    $pairs[$k][1] ^= $vo; $s6_xor ^= $vo;
  }
  $n_blks = intdiv($m_valid + 63, 64);
  $ctx = hash_init('sha256');
  hash_update($ctx, pack('P8', $n_frames, $m_valid, $f_ovf, $f_oob, $f_tag, $f_cyc, $s5_gh, $s6_xor));
  for ($b = 0; $b < $n_blks; $b++) {
    $base = $b * 64; $blk = '';
    for ($j = 0; $j < 64; $j++) {
      $idx = $base + $j;
      $blk .= ($idx < $m_valid) ? pack('PP', $pairs[$idx][0], $pairs[$idx][1]) : str_repeat("\x00", 16);
    }
    hash_update($ctx, sha256_raw($blk));
  }
  $hex = hash_final($ctx);
  return [
    'n' => $n_frames, 'status' => $mut ? 'DISQUALIFIED_OVF' : 'EXACT', 'hash' => $hex,
    'metrics' => "valid=$m_valid,ovf=$f_ovf,oob=$f_oob,tag=$f_tag,cyc=$f_cyc,v1_root=$hex"
  ];
}

// ---- M02: stdlib json_decode (depth 65 = 64 '{' inclusive) + HTTP/1.1 parser ----
function json_feed_stdlib($ctx, mixed $val): void {
  if ($val === null) hash_update($ctx, "\x00");
  elseif (is_bool($val)) hash_update($ctx, $val ? "\x01\x01" : "\x01\x00");
  elseif (is_int($val)) hash_update($ctx, "\x02" . pack('P', $val));
  elseif (is_string($val)) hash_update($ctx, "\x03" . pack('V', strlen($val)) . $val);
  elseif (is_array($val)) {
    hash_update($ctx, "\x04" . pack('V', count($val)));
    foreach ($val as $el) json_feed_stdlib($ctx, $el);
  } elseif (is_object($val)) {
    $props = get_object_vars($val);
    ksort($props, SORT_STRING);
    hash_update($ctx, "\x05" . pack('V', count($props)));
    foreach ($props as $k => $v) {
      $ks = (string)$k;
      hash_update($ctx, "\x03" . pack('V', strlen($ks)) . $ks);
      json_feed_stdlib($ctx, $v);
    }
  }
}
function stdlib_parse_http(string $msg): ?array {
  if (strlen($msg) < 4 || substr($msg, -4) !== "\r\n\r\n") return null;
  $lines = explode("\r\n", substr($msg, 0, -4));
  foreach ($lines as $ln) { if (str_contains($ln, "\n") || str_contains($ln, "\r")) return null; }
  $parts = explode(' ', $lines[0]);
  if (count($parts) !== 3 || $parts[0] === '' || $parts[1] === '' || !str_starts_with($parts[2], 'HTTP/1.')) return null;
  $hdrs = []; $seen_cl = null;
  for ($i = 1; $i < count($lines); $i++) {
    $pos = strpos($lines[$i], ':');
    if ($pos === false || $pos === 0) return null;
    $rk = substr($lines[$i], 0, $pos);
    if (!preg_match('/^[!#$%&\'*+\-.^_`|~0-9A-Za-z]+$/', $rk)) return null;
    $k = strtolower($rk);
    $v = trim(substr($lines[$i], $pos + 1), " \t");
    if ($k === 'content-length') {
      if ($seen_cl !== null && $seen_cl !== $v) return null;
      $seen_cl = $v;
    }
    $hdrs[] = [$k, $v];
  }
  return [$parts[0], $parts[1], $parts[2], $hdrs];
}
function run_m02(int $seed, string $profile, string $mutant): array {
  $n_docs = ($profile === 'quick') ? 256 : (($profile === 'standard') ? 4096 : 65536);
  $n_http = $n_docs;
  $s = mod_seed($seed, 2);
  $h_json = hash_init('sha256');
  $escs = ['hi\\n\\t\\"q\\"', 'caf\\u00e9', 'g\\uD83D\\uDE00k', '\\u4E2D\\u6587', 'a\\\\b\\/c\\u0041'];
  $mut = ($mutant === 'M02');
  for ($i = 0; $i < $n_docs; $i++) {
    $d = 1 + ($i % 64); $n_wrap = ($d >= 2) ? ($d - 2) : 0;
    $r_i32 = u64_mod_pos(sm64_next($s), 200001) - 100000;
    $nested = str_repeat('{"n":', $n_wrap) . '{"v":' . $r_i32 . '}' . str_repeat('}', $n_wrap);
    $n_vals = 4 + (sm64_next($s) & 7); $arr = [];
    for ($j = 0; $j < $n_vals; $j++) {
      $k = sm64_next($s) & 7;
      if ($k === 0) $arr[] = 'null'; elseif ($k === 1) $arr[] = 'true'; elseif ($k === 2) $arr[] = 'false';
      else $arr[] = (string)(u64_mod_pos(sm64_next($s), 1999999) - 999999);
    }
    $doc = '{"id":' . $i . ',"nest":' . $nested . ',"arr":[' . implode(',', $arr) . '],"txt":"' . $escs[$i % 5] . '","ok":' . ((($i & 1) === 0) ? 'true' : 'false') . ',"nil":null}';
    try {
      $val = json_decode($doc, false, 65, JSON_THROW_ON_ERROR);
    } catch (JsonException) {
      return ['n' => $n_docs, 'status' => 'DISQUALIFIED_UTF8', 'hash' => str_repeat('0', 64), 'metrics' => 'err=valid_doc_fail'];
    }
    json_feed_stdlib($h_json, $val);
  }
  $bad = [
    "\xc0\xaf", "\xc1\xbf", "\xe0\x80\xaf", "\xe0\x9f\xbf",
    "\xf0\x80\x80\xaf", "\xf0\x8f\xbf\xbf", "\xf8\x88\x80\x80\x80", "\xfc\x84\x80\x80\x80\x80",
    "\xc2", "\xe2\x82", "\xf0\x9f\x98", "\xe0\xa0", "\xf4\x8f", "\xdf",
    "\xed\xa0\x80", "\xed\xad\xbf", "\xed\xae\x80", "\xed\xbf\xbf",
    "\xed\xa0\x80\xed\xb0\x80", "\xed\xb0\x80",
    "\xf4\x90\x80\x80", "\xf5\x80\x80\x80", "\xfe", "\xff",
    "\"\\uD800\"", "\"\\uDC00\"", "\"\\uD800\\u0041\"", "\"\\u123G\"",
    str_repeat('{"a":', 65) . '1' . str_repeat('}', 65),
    '[1,2,]', '[01]', '"abc'
  ];
  $bad_rej = 0; $bad_acc = 0;
  foreach ($bad as $idx => $b) {
    if ($mut && $idx === 0) { $bad_acc++; continue; }
    try { json_decode($b, false, 65, JSON_THROW_ON_ERROR); $bad_acc++; }
    catch (JsonException) { $bad_rej++; }
  }
  $h_http = hash_init('sha256');
  for ($i = 0; $i < $n_http; $i++) {
    $qhex = sprintf('%08x', sm64_next($s) & 0xffffffff);
    $n_hdr = 4 + u64_mod_pos(sm64_next($s), 5);
    $req = "GET /api/v2/item/$i?q=$qhex HTTP/1.1\r\n";
    for ($hi = 0; $hi < $n_hdr; $hi++) {
      if ($hi === 0) $req .= "Host: crucible.local\r\n";
      elseif ($hi === 1) $req .= 'Content-Length: ' . (($i * 17) & 4095) . "\r\n";
      elseif ($hi === 2) $req .= "User-Agent: AIEN/2.0\r\n";
      elseif ($hi === 3) $req .= ((($i & 1) === 0) ? 'X-Trace-Id' : 'x-trace-id') . ':  ' . u64_hex16(sm64_next($s)) . "\t\r\n";
      elseif ($hi === 4) $req .= 'Connection: ' . ((($i & 1) === 0) ? 'keep-alive' : 'close') . "\r\n";
      elseif ($hi === 5) $req .= "Accept: application/json\r\n";
      elseif ($hi === 6) $req .= 'X-Shard: ' . ($i & 15) . "\r\n";
      else $req .= "Cache-Control: no-cache\r\n";
    }
    $req .= "\r\n";
    $parsed = stdlib_parse_http($req);
    if ($parsed === null) return ['n' => $n_docs, 'status' => 'DISQUALIFIED_UTF8', 'hash' => str_repeat('0', 64), 'metrics' => 'err=http_fail'];
    [$m, $t, $v, $hdrs] = $parsed;
    usort($hdrs, function($a, $b) { $c = strcmp($a[0], $b[0]); return $c !== 0 ? $c : strcmp($a[1], $b[1]); });
    hash_update($h_http, pack_len_bytes($m) . pack_len_bytes($t) . pack_len_bytes($v) . pack('V', count($hdrs)));
    foreach ($hdrs as $kv) hash_update($h_http, pack_len_bytes($kv[0]) . pack_len_bytes($kv[1]));
  }
  $hbad = [
    "GET / HTTP/1.1\nHost: a\n\n",
    "GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n",
    "GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n",
    "GET /\r\n\r\n"
  ];
  $hbr = 0; $hba = 0;
  foreach ($hbad as $hb) { if (stdlib_parse_http($hb) !== null) $hba++; else $hbr++; }
  $hash = sha256_hex(pack('V6', $n_docs, $n_http, $bad_rej, $bad_acc, $hbr, $hba) . hash_final($h_json, true) . hash_final($h_http, true));
  $ok = ($bad_rej === 32 && $bad_acc === 0 && $hbr === 4 && $hba === 0);
  return ['n' => $n_docs, 'status' => $ok ? 'EXACT' : 'DISQUALIFIED_UTF8', 'hash' => $hash,
          'metrics' => "docs=$n_docs,http=$n_http,utf8_rej=$bad_rej/32,http_rej=$hbr/4"];
}

// ---- M03: PHP ordered array HashMap/LRU + B-Tree (B=16) ----
final class BTNode { public bool $leaf; public array $keys = []; public array $vals = []; public array $ch = []; public function __construct(bool $l) { $this->leaf = $l; } }
final class StdBTree {
  private const T = 16; private BTNode $root; private int $len = 0;
  public function __construct() { $this->root = new BTNode(true); }
  public function len(): int { return $this->len; }
  private function lb(array &$ks, int $k): int {
    $lo = 0; $hi = count($ks);
    while ($lo < $hi) { $m = ($lo + $hi) >> 1; if (u64_ult($ks[$m], $k)) $lo = $m + 1; else $hi = $m; }
    return $lo;
  }
  public function get(int $k): ?int {
    $x = $this->root;
    while (true) {
      $i = $this->lb($x->keys, $k);
      if ($i < count($x->keys) && $x->keys[$i] === $k) return $x->vals[$i];
      if ($x->leaf) return null; $x = $x->ch[$i];
    }
  }
  private function split(BTNode $p, int $i): void {
    $y = $p->ch[$i]; $z = new BTNode($y->leaf); $t = self::T;
    $mk = $y->keys[$t - 1]; $mv = $y->vals[$t - 1];
    $z->keys = array_slice($y->keys, $t); $z->vals = array_slice($y->vals, $t);
    $y->keys = array_slice($y->keys, 0, $t - 1); $y->vals = array_slice($y->vals, 0, $t - 1);
    if (!$y->leaf) { $z->ch = array_slice($y->ch, $t); $y->ch = array_slice($y->ch, 0, $t); }
    array_splice($p->ch, $i + 1, 0, [$z]); array_splice($p->keys, $i, 0, [$mk]); array_splice($p->vals, $i, 0, [$mv]);
  }
  public function put(int $k, int $v): void {
    $x = $this->root;
    while (true) {
      $i = $this->lb($x->keys, $k);
      if ($i < count($x->keys) && $x->keys[$i] === $k) { $x->vals[$i] = $v; return; }
      if ($x->leaf) break; $x = $x->ch[$i];
    }
    $this->len++;
    if (count($this->root->keys) === 2 * self::T - 1) { $s = new BTNode(false); $s->ch = [$this->root]; $this->root = $s; $this->split($s, 0); }
    $x = $this->root;
    while (!$x->leaf) {
      $i = $this->lb($x->keys, $k);
      if (count($x->ch[$i]->keys) === 2 * self::T - 1) { $this->split($x, $i); if (u64_ult($x->keys[$i], $k)) $i++; }
      $x = $x->ch[$i];
    }
    $i = $this->lb($x->keys, $k); array_splice($x->keys, $i, 0, [$k]); array_splice($x->vals, $i, 0, [$v]);
  }
  public function del(int $k): bool {
    if ($this->get($k) === null) return false;
    $this->delN($this->root, $k);
    if (!$this->root->leaf && count($this->root->keys) === 0) $this->root = $this->root->ch[0];
    $this->len--; return true;
  }
  private function delN(BTNode $x, int $k): void {
    $t = self::T; $i = $this->lb($x->keys, $k);
    if ($i < count($x->keys) && $x->keys[$i] === $k) {
      if ($x->leaf) { array_splice($x->keys, $i, 1); array_splice($x->vals, $i, 1); }
      else {
        $lc = $x->ch[$i]; $rc = $x->ch[$i + 1];
        if (count($lc->keys) >= $t) {
          $c = $lc; while (!$c->leaf) $c = $c->ch[count($c->ch) - 1];
          $pk = $c->keys[count($c->keys) - 1]; $pv = $c->vals[count($c->vals) - 1];
          $x->keys[$i] = $pk; $x->vals[$i] = $pv; $this->delN($lc, $pk);
        } elseif (count($rc->keys) >= $t) {
          $c = $rc; while (!$c->leaf) $c = $c->ch[0];
          $sk = $c->keys[0]; $sv = $c->vals[0];
          $x->keys[$i] = $sk; $x->vals[$i] = $sv; $this->delN($rc, $sk);
        } else { $this->merge($x, $i); $this->delN($lc, $k); }
      }
    } elseif (!$x->leaf) {
      if (count($x->ch[$i]->keys) < $t) $this->fill($x, $i);
      $this->delN($x->ch[$i > count($x->keys) ? $i - 1 : $i], $k);
    }
  }
  private function fill(BTNode $x, int $i): void {
    $t = self::T;
    if ($i > 0 && count($x->ch[$i - 1]->keys) >= $t) {
      $c = $x->ch[$i]; $s = $x->ch[$i - 1];
      array_unshift($c->keys, $x->keys[$i - 1]); array_unshift($c->vals, $x->vals[$i - 1]);
      if (!$c->leaf) array_unshift($c->ch, array_pop($s->ch));
      $x->keys[$i - 1] = array_pop($s->keys); $x->vals[$i - 1] = array_pop($s->vals);
    } elseif ($i < count($x->keys) && count($x->ch[$i + 1]->keys) >= $t) {
      $c = $x->ch[$i]; $s = $x->ch[$i + 1];
      $c->keys[] = $x->keys[$i]; $c->vals[] = $x->vals[$i];
      if (!$c->leaf) $c->ch[] = array_shift($s->ch);
      $x->keys[$i] = array_shift($s->keys); $x->vals[$i] = array_shift($s->vals);
    } else $this->merge($x, $i < count($x->keys) ? $i : $i - 1);
  }
  private function merge(BTNode $x, int $i): void {
    $lc = $x->ch[$i]; $rc = $x->ch[$i + 1];
    $lc->keys[] = $x->keys[$i]; $lc->vals[] = $x->vals[$i];
    foreach ($rc->keys as $kk) $lc->keys[] = $kk;
    foreach ($rc->vals as $vv) $lc->vals[] = $vv;
    if (!$lc->leaf) foreach ($rc->ch as $cc) $lc->ch[] = $cc;
    array_splice($x->keys, $i, 1); array_splice($x->vals, $i, 1); array_splice($x->ch, $i + 1, 1);
  }
  public function rangeScan(int $lo, int $hi, callable $fn): void { $this->rn($this->root, $lo, $hi, $fn); }
  private function rn(BTNode $x, int $lo, int $hi, callable $fn): void {
    $cnt = count($x->keys); $i = $this->lb($x->keys, $lo);
    while ($i < $cnt) {
      if (!$x->leaf) $this->rn($x->ch[$i], $lo, $hi, $fn);
      if (u64_ult($hi, $x->keys[$i])) return;
      $fn($x->keys[$i], $x->vals[$i]); $i++;
    }
    if (!$x->leaf) $this->rn($x->ch[$i], $lo, $hi, $fn);
  }
  public function drainAll(callable $fn): void { $this->dn($this->root, $fn); }
  private function dn(BTNode $x, callable $fn): void {
    $cnt = count($x->keys);
    for ($i = 0; $i < $cnt; $i++) { if (!$x->leaf) $this->dn($x->ch[$i], $fn); $fn($x->keys[$i], $x->vals[$i]); }
    if (!$x->leaf) $this->dn($x->ch[$cnt], $fn);
  }
}
function run_m03(int $seed, string $profile, string $mutant): array {
  $n_ops = ($profile === 'quick') ? 16384 : (($profile === 'standard') ? 262144 : 4194304);
  $lru_cap = ($profile === 'quick') ? 256 : (($profile === 'standard') ? 4096 : 65536);
  $s = mod_seed($seed, 3);
  $map = []; $bt = new StdBTree(); $lru = []; // PHP array ordered: front = LRU, back = MRU
  $acc_put = 0; $acc_get = 0; $acc_rng = 0; $acc_lru = 0; $n_del = 0;
  $mut = ($mutant === 'M03'); $mismatch = false;
  for ($step = 0; $step < $n_ops; $step++) {
    $op = u64_mod_pos(sm64_next($s), 100);
    $key = (($step & 3) === 0) ? (((sm64_next($s) & 0xffff) << 16) | 0x0000beef) : u64_mod_pos(sm64_next($s), intdiv($n_ops, 2));
    $val = sm64_next($s);
    if ($op < 45) {
      if (!($mut && ($step & 3) === 0)) $map[$key] = $val;
      $bt->put($key, $val);
      if (array_key_exists($key, $lru)) { unset($lru[$key]); $lru[$key] = $val; }
      else {
        if (count($lru) === $lru_cap) { $ek = array_key_first($lru); unset($lru[$ek]); }
        $lru[$key] = $val;
      }
      $acc_put = u64_add($acc_put, $val ^ $key);
    } elseif ($op < 75) {
      $mv = $map[$key] ?? null; $bv = $bt->get($key);
      if ($mv !== $bv) $mismatch = true;
      if (array_key_exists($key, $lru)) { $lv = $lru[$key]; unset($lru[$key]); $lru[$key] = $lv; }
      $acc_get = u64_add($acc_get, ($bv !== null) ? u64_add(1, $bv) : 0x9e37);
    } elseif ($op < 90) {
      $md = array_key_exists($key, $map); if ($md) unset($map[$key]);
      $bd = $bt->del($key);
      if ($md !== $bd) $mismatch = true;
      if ($bd) $n_del++;
    } elseif ($op < 95) {
      $hi = u64_ult(u64_sub(U64_MAX, 255), $key) ? U64_MAX : u64_add($key, 255);
      $bt->rangeScan($key, $hi, function($k, $v) use (&$acc_rng) { $acc_rng = sm64_mix($acc_rng ^ $k ^ $v); });
    } else {
      if (array_key_exists($key, $lru)) { unset($lru[$key]); $lru[$key] = $val; }
      else {
        if (count($lru) === $lru_cap) {
          $ek = array_key_first($lru); $ev = $lru[$ek]; unset($lru[$ek]);
          $acc_lru = sm64_mix($acc_lru ^ $ek ^ $ev);
        }
        $lru[$key] = $val;
      }
      if (array_key_exists($key, $lru)) { $lv = $lru[$key]; unset($lru[$key]); $lru[$key] = $lv; $acc_lru = sm64_mix($acc_lru ^ $val); }
    }
  }
  $h_ent = hash_init('sha256');
  if (count($map) !== $bt->len()) $mismatch = true;
  $bt->drainAll(function($k, $v) use (&$map, $h_ent, &$mismatch) {
    if (($map[$k] ?? null) !== $v) $mismatch = true;
    hash_update($h_ent, pack('PP', $k, $v));
  });
  $h_lru = hash_init('sha256');
  foreach (array_reverse($lru, true) as $k => $v) hash_update($h_lru, pack('PP', $k, $v));
  $hash = sha256_hex(pack('P8', $n_ops, $bt->len(), count($lru), $n_del, $acc_put, $acc_get, $acc_rng, $acc_lru)
    . hash_final($h_ent, true) . hash_final($h_lru, true));
  return ['n' => $n_ops, 'status' => $mismatch ? 'DISQUALIFIED_CHEAT' : 'EXACT', 'hash' => $hash,
          'metrics' => "ops=$n_ops,live={$bt->len()},del=$n_del,lru=" . count($lru)];
}

// ---- M04: IEEE-754 DSP / Q-GEMV + RMSNorm ----
function run_m04(int $seed, string $profile, string $mutant): array {
  if ($profile === 'quick') { $m = 64; $k = 256; $iters = 8; }
  elseif ($profile === 'standard') { $m = 256; $k = 1024; $iters = 16; }
  else { $m = 1024; $k = 4096; $iters = 16; }
  $tiny = f32_from_bits(0x00000001);
  if ($mutant === 'M04') $tiny = 0.0;
  $fp_ok = ($tiny != 0.0) && (canon_f32_bits(f32_round($tiny * 2.0)) === 0x00000002)
    && (canon_f32_bits(-0.0) === 0x80000000) && (canon_f32_bits((-0.0) + (+0.0)) === 0)
    && (canon_f32_bits(fdiv(0.0, 0.0)) === 0x7fc00000) && (canon_f64_bits(fdiv(0.0, 0.0)) === 0x7ff8000000000000)
    && (canon_f32_bits(fdiv(1.0, +0.0)) === 0x7f800000) && (canon_f32_bits(fdiv(1.0, -0.0)) === 0xff800000);
  $s = mod_seed($seed, 4); $kb = $k >> 1; $wq = [];
  for ($i = 0; $i < $m; $i++) {
    $row = [];
    for ($b = 0; $b < $kb; $b++) {
      $byte = sm64_next($s) & 0xff; $n0 = $byte & 15; $n1 = $byte >> 4;
      $row[] = (float)($n0 >= 8 ? $n0 - 16 : $n0); $row[] = (float)($n1 >= 8 ? $n1 - 16 : $n1);
    }
    $wq[] = $row;
  }
  $f32_milli = f32_from_bits(0x3a83126f);
  $scale = [];
  for ($i = 0; $i < $m; $i++) $scale[$i] = f32_round((float)(500 + u64_mod_pos(sm64_next($s), 1001)) * $f32_milli);
  $scale[0] = f32_from_bits(0x00000003); $scale[1] = f32_from_bits(0x80000000);
  $scale[2] = f32_from_bits(0x7f800000); $scale[3] = f32_from_bits(0x7fc01234);
  $x = [];
  for ($j = 0; $j < $k; $j++) $x[$j] = f32_round((float)(u64_mod_pos(sm64_next($s), 2001) - 1000) * $f32_milli);
  $x[0] = f32_from_bits(0x00000001); $x[1] = f32_from_bits(0x80000000);
  $gamma = [];
  for ($j = 0; $j < $k; $j++) $gamma[$j] = f32_round((float)(500 + u64_mod_pos(sm64_next($s), 1001)) * $f32_milli);
  $eps = f64_from_hex('3ee4f8b588e368f1');
  $h_fp = hash_init('sha256'); $total_inf = 0; $total_nan = 0;
  $y = array_fill(0, $m, 0.0); $z = array_fill(0, $m, 0.0);
  for ($t = 0; $t < $iters; $t++) {
    for ($i = 0; $i < $m; $i++) {
      $acc = 0.0; $row = $wq[$i];
      for ($j = 0; $j < $k; $j++) $acc = $acc + ($row[$j] * $x[$j]);
      $y[$i] = f32_round($acc * $scale[$i]);
    }
    $inf_c = 0; $nan_c = 0; $ss = 0.0; $fin_n = 0;
    for ($i = 0; $i < $m; $i++) {
      $yi = $y[$i];
      if (is_nan($yi)) $nan_c++; elseif (is_infinite($yi)) $inf_c++;
      else { $ss = $ss + ($yi * $yi); $fin_n++; }
    }
    $denom = sqrt((($fin_n > 0) ? fdiv($ss, (float)$fin_n) : 0.0) + $eps);
    $inter = '';
    for ($i = 0; $i < $m; $i++) {
      $yi = $y[$i];
      $zi = is_finite($yi) ? f32_round(fdiv($yi, $denom) * $gamma[$i % $k]) : $yi;
      $z[$i] = $zi;
      $inter .= pack('VV', canon_f32_bits($yi), canon_f32_bits($zi));
    }
    for ($j = 0; $j < $k; $j++) { $zj = $z[$j % $m]; if (is_finite($zj)) $x[$j] = $zj; }
    hash_update($h_fp, $inter); $total_inf += $inf_c; $total_nan += $nan_c;
  }
  $hash = sha256_hex(pack('VVVPPV', $m, $k, $iters, $total_inf, $total_nan, 0x7fc00000) . hash_final($h_fp, true));
  return ['n' => $m * $k * $iters, 'status' => $fp_ok ? 'EXACT' : 'DISQUALIFIED_FLOAT', 'hash' => $hash,
          'metrics' => "m=$m,k=$k,iters=$iters,inf=$total_inf,nan=$total_nan,ftz=0,fma=off"];
}

// ---- M05: stdlib zlib gzcompress/gzuncompress + hash('crc32c') ----
function run_m05(int $seed, string $profile, string $mutant): array {
  $src_bytes = ($profile === 'quick') ? 65536 : (($profile === 'standard') ? 1048576 : 16777216);
  $s = mod_seed($seed, 5);
  $len_text = intdiv($src_bytes * 40, 100); $len_bin = intdiv($src_bytes * 30, 100); $len_rnd = $src_bytes - $len_text - $len_bin;
  $tmpls = [
    "[INFO] svc=crucible seq=0000 op=sync ok\n", "[WARN] retry=1 backoff_ms=12 node=a64\n",
    "[DATA] key=alpha val=1024 crc=ok\n", "GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n",
    "the quick brown fox jumps over the lazy dog.\n", "omega pure seeded systems language benchmark\n",
    "[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n", "0123456789abcdef0123456789abcdef\n"
  ];
  $text = ''; while (strlen($text) < $len_text) $text .= $tmpls[sm64_next($s) & 7];
  $text = substr($text, 0, $len_text);
  $bin = ''; $ts = 1700000000;
  while (strlen($bin) < $len_bin) {
    $ts = ($ts + 1 + (sm64_next($s) & 3)) & 0xffffffff;
    $sid = sm64_next($s) & 15; $val = 1000 + (sm64_next($s) & 63);
    $bin .= pack('V4', $ts, $sid, $val, ($sid & 3) ? 0x01020304 : 0);
  }
  $bin = substr($bin, 0, $len_bin);
  $rnd = prng_bytes($s, $len_rnd);
  $src = $text . $bin . $rnd;

  $comp = ($mutant === 'M05') ? gzcompress($src, 0) : gzcompress($src, 6);
  $dst = gzuncompress($comp);
  $match_ok = ($dst === $src) ? 1 : 0;
  $crc_src = (int)hexdec(hash('crc32c', $src));
  $crc_dst = (int)hexdec(hash('crc32c', $dst === false ? '' : $dst));
  $comp_len = strlen($comp);
  $ratio_ok = ($comp_len * 100 <= $src_bytes * 68) ? 1 : 0;
  $hash = sha256_hex(pack('PVVCC', $src_bytes, $crc_src, $crc_dst, $match_ok, $ratio_ok) . sha256_raw($dst === false ? '' : $dst));
  $status = (!$match_ok || $crc_src !== $crc_dst) ? 'DISQUALIFIED_CHEAT' : (!$ratio_ok ? 'DISQUALIFIED_RATIO' : 'EXACT');
  return ['n' => $src_bytes, 'status' => $status, 'hash' => $hash,
          'metrics' => sprintf('src=%d,comp=%d,ratio=%.4f,crc32c=%08x', $src_bytes, $comp_len, $comp_len / $src_bytes, $crc_src)];
}

// ---- M06: stdlib libsodium ChaCha20-Poly1305 IETF ----
function run_m06(int $seed, string $profile, bool $ct_check, string $mutant): array {
  if ($profile === 'quick') { $n_msgs = 256; $msg_len = 256; }
  elseif ($profile === 'standard') { $n_msgs = 4096; $msg_len = 1024; }
  else { $n_msgs = 32768; $msg_len = 4096; }
  $s = mod_seed($seed, 6); $key = prng_bytes($s, 32);
  $h_aead = hash_init('sha256'); $mut = ($mutant === 'M06'); $saved = []; $ok = true;
  for ($i = 0; $i < $n_msgs; $i++) {
    $nonce = pack('VP', $i, sm64_next($s));
    $aad = prng_bytes($s, 16 + ($i % 49));
    $pt = prng_bytes($s, (($i % 32) === 0) ? 0 : $msg_len);
    $ct_tag = sodium_crypto_aead_chacha20poly1305_ietf_encrypt($pt, $aad, $nonce, $key);
    $dec = sodium_crypto_aead_chacha20poly1305_ietf_decrypt($ct_tag, $aad, $nonce, $key);
    if ($dec !== $pt) $ok = false;
    hash_update($h_aead, sha256_raw($ct_tag));
    if ($i < 100) $saved[$i] = [$nonce, $aad, $ct_tag];
  }
  $rej = 0; $acc = 0;
  for ($t = 0; $t < 100; $t++) {
    if ($t < 30) {
      [$n, $a, $ct] = $saved[$t % $n_msgs];
      $pos = $t % strlen($a); $a[$pos] = chr(ord($a[$pos]) ^ (1 << ($t % 8)));
    } elseif ($t < 70) {
      [$n, $a, $ct] = $saved[($t % $n_msgs) | 1];
      $pos = $t % (strlen($ct) - 16); $ct[$pos] = chr(ord($ct[$pos]) ^ (1 << ($t % 8)));
    } else {
      [$n, $a, $ct] = $saved[$t % $n_msgs];
      $pos = (strlen($ct) - 16) + ($t % 16); $ct[$pos] = chr(ord($ct[$pos]) ^ (1 << ($t % 8)));
    }
    if ($mut) { $acc++; continue; }
    $dec = sodium_crypto_aead_chacha20poly1305_ietf_decrypt($ct, $a, $n, $key);
    if ($dec === false) $rej++; else $acc++;
  }
  $ct_badge = 'NOT_RUN';
  if ($ct_check) {
    [$n, $a, $ct] = $saved[1];
    $tl = strlen($ct);
    $ctA = $ct; $ctA[$tl - 16] = chr(ord($ctA[$tl - 16]) ^ 1);
    $ctB = $ct; $ctB[$tl - 1] = chr(ord($ctB[$tl - 1]) ^ 1);
    $diffs = [];
    for ($i = 0; $i < 2000; $i++) {
      $t0 = hrtime(true); sodium_crypto_aead_chacha20poly1305_ietf_decrypt($ctA, $a, $n, $key); $ta = hrtime(true) - $t0;
      $t0 = hrtime(true); sodium_crypto_aead_chacha20poly1305_ietf_decrypt($ctB, $a, $n, $key); $tb = hrtime(true) - $t0;
      $diffs[] = (float)(($i & 1) ? ($tb - $ta) : ($ta - $tb));
    }
    sort($diffs);
    $slice = array_slice($diffs, 100, 1800);
    $mean = array_sum($slice) / count($slice);
    $var = 0.0; foreach ($slice as $d) $var += ($d - $mean) * ($d - $mean);
    $var /= (count($slice) - 1);
    $ct_badge = ($var == 0.0 || abs($mean / sqrt($var / count($slice))) < 4.5) ? 'CT_PASS' : 'CT_WARN';
  }
  $hash = sha256_hex(pack('V4', $n_msgs, $msg_len, $rej, $acc) . hash_final($h_aead, true));
  return ['n' => $n_msgs, 'status' => ($ok && $rej === 100 && $acc === 0) ? 'EXACT' : 'DISQUALIFIED_BAD_MAC',
          'hash' => $hash, 'metrics' => "msgs=$n_msgs,len=$msg_len,tamper_rej=$rej/100,ct=$ct_badge"];
}

// ---- M07: pcntl_fork + shmop + sysvsem ----
function m07_work_item(int $x): array {
  $h = $x; for ($r = 0; $r < 256; $r++) $h = sm64_mix($h ^ u64_mul($r, C_GAMMA));
  return [$h, $h & 1023];
}
function run_m07(int $seed, string $profile, int $threads, string $mutant): array {
  if (!function_exists('pcntl_fork') || !function_exists('shmop_open') || !function_exists('sem_get')) {
    return ['n' => 0, 'status' => 'MISSING_PRIMITIVE(threads_atomics)', 'hash' => str_repeat('0', 64), 'metrics' => 'impl=missing'];
  }
  $n_tasks = ($profile === 'quick') ? 16384 : (($profile === 'standard') ? 262144 : 4194304);
  $bins = 1024; $s = mod_seed($seed, 7); $seeds = [];
  for ($i = 0; $i < $n_tasks; $i++) $seeds[$i] = sm64_next($s);
  $t0 = now_ms(); $out1 = array_fill(0, $n_tasks, 0); $hist1 = array_fill(0, $bins, 0);
  for ($i = 0; $i < $n_tasks; $i++) { [$h, $b] = m07_work_item($seeds[$i]); $out1[$i] = $h; $hist1[$b]++; }
  $wall1 = max(now_ms() - $t0, 0.001);
  $t_n = max(1, $threads); $chunk = 64; $shm_size = 8 + $bins * 8 + $n_tasks * 8;
  $ipc_key = (getmypid() & 0x7fff) * 65536 + (hrtime(true) & 0xffff);
  if ($ipc_key <= 0) $ipc_key = 0x554434;
  $shm = @shmop_open($ipc_key, 'c', 0600, $shm_size);
  $sem = @sem_get($ipc_key, 1, 0600, true);
  if ($shm === false || $sem === false) {
    if ($shm !== false) @shmop_delete($shm); if ($sem !== false) @sem_remove($sem);
    return ['n' => $n_tasks, 'status' => 'MISSING_PRIMITIVE(threads_atomics)', 'hash' => str_repeat('0', 64), 'metrics' => 'impl=ipc_open_failed'];
  }
  shmop_write($shm, str_repeat("\x00", 8 + $bins * 8), 0);
  $mut = ($mutant === 'M07'); $t0 = now_ms(); $pids = [];
  for ($w = 0; $w < $t_n; $w++) {
    $pid = pcntl_fork();
    if ($pid === 0) {
      $lhist = array_fill(0, $bins, 0);
      while (true) {
        sem_acquire($sem); $cur = unpack('P', shmop_read($shm, 0, 8))[1]; shmop_write($shm, pack('P', $cur + $chunk), 0); sem_release($sem);
        if ($cur >= $n_tasks) break;
        $end = min($n_tasks, $cur + $chunk); $buf = '';
        for ($i = $cur; $i < $end; $i++) { [$h, $b] = m07_work_item($seeds[$i]); $lhist[$b]++; $buf .= pack('P', $h); }
        shmop_write($shm, $buf, 8 + $bins * 8 + $cur * 8);
      }
      if ($mut && $w === 0) $lhist[0]++;
      sem_acquire($sem);
      $harr = array_values(unpack('P' . $bins, shmop_read($shm, 8, $bins * 8)));
      for ($b = 0; $b < $bins; $b++) $harr[$b] += $lhist[$b];
      shmop_write($shm, pack('P' . $bins, ...$harr), 8);
      sem_release($sem);
      exit(0);
    } elseif ($pid > 0) $pids[] = $pid;
  }
  foreach ($pids as $pid) pcntl_waitpid($pid, $st);
  $walln = max(now_ms() - $t0, 0.001);
  $hraw = shmop_read($shm, 8, $bins * 8); $oraw = shmop_read($shm, 8 + $bins * 8, $n_tasks * 8);
  shmop_delete($shm); sem_remove($sem);
  $histn = array_values(unpack('P' . $bins, $hraw)); $outn = array_values(unpack('P' . $n_tasks, $oraw));
  $race = ($histn !== $hist1 || $outn !== $out1);
  $hash = sha256_hex(pack('PV', $n_tasks, $bins) . $hraw . sha256_raw($oraw));
  $eff = ($t_n > 1) ? (($wall1 / $walln) / $t_n) : 1.0;
  return ['n' => $n_tasks, 'status' => $race ? 'DISQUALIFIED_RACE' : 'EXACT', 'hash' => $hash,
          'metrics' => sprintf('tasks=%d,threads=%d,wall_1t_ms=%.2f,wall_nt_ms=%.2f,scaling_eff=%.3f,impl=pcntl_fork_shmop_sem', $n_tasks, $t_n, $wall1, $walln, $eff)];
}

// ---- M08: Fragmented OS & Loopback I/O ----
function run_m08(int $seed, string $profile, string $io, bool $do_fsync, string $mutant): array {
  $stream_bytes = ($profile === 'quick') ? 65536 : (($profile === 'standard') ? 1048576 : 16777216);
  $s8 = mod_seed($seed, 8);
  $buf = prng_bytes($s8, $stream_bytes);
  $chunks = [1, 3, 5, 7, 13, 17, 29, 31];
  $srv = null;
  if ($io === 'pipe') { [$tx, $rx] = stream_socket_pair(STREAM_PF_UNIX, STREAM_SOCK_STREAM, STREAM_IPPROTO_IP); }
  else {
    $srv = stream_socket_server('tcp://127.0.0.1:0', $en, $es);
    $addr = stream_socket_get_name($srv, false);
    $tx = stream_socket_client('tcp://' . $addr, $en, $es, 5.0);
    $rx = stream_socket_accept($srv, 5.0);
  }
  stream_set_blocking($tx, false); stream_set_blocking($rx, false);
  $wpos = 0; $ci = 0; $txo = true; $rxo = true; $recv = ''; $pr = 0;
  while ($txo || $rxo) {
    $r = $rxo ? [$rx] : []; $w = ($txo && $wpos < $stream_bytes) ? [$tx] : []; $e = [];
    if (!$r && !$w) break;
    @stream_select($r, $w, $e, 5);
    if ($w) {
      $take = min($chunks[$ci++ & 7], $stream_bytes - $wpos);
      $wn = @fwrite($tx, substr($buf, $wpos, $take));
      if ($wn !== false && $wn > 0) $wpos += $wn;
      if ($wpos >= $stream_bytes) { fflush($tx); fclose($tx); $txo = false; }
    }
    if ($r) {
      $rem = $stream_bytes - strlen($recv); $ch = @fread($rx, 4096);
      if ($ch === '' || $ch === false) { if (feof($rx)) { $rxo = false; fclose($rx); } }
      else { if (strlen($ch) < $rem) $pr++; $recv .= $ch; }
    }
  }
  if ($txo) fclose($tx); if ($rxo) fclose($rx); if ($srv !== null) fclose($srv);
  if ($mutant === 'M08' && strlen($recv) > 0) $recv = substr($recv, 0, -1);
  $tmp_dir = sys_get_temp_dir(); $tag = getmypid() . '_' . u64_hex16($seed);
  $tp = "$tmp_dir/crucible_v2_m08_$tag.tmp"; $dp = "$tmp_dir/crucible_v2_m08_$tag.dat";
  $fp = fopen($tp, 'wb'); $off = 0;
  while ($off < $stream_bytes) { $wn = fwrite($fp, substr($buf, $off, min(4096, $stream_bytes - $off))); if (!$wn) break; $off += $wn; }
  fflush($fp); if ($do_fsync && function_exists('fsync')) @fsync($fp); fclose($fp);
  $stat_ok = false; $fbuf = '';
  if ($off === $stream_bytes && rename($tp, $dp)) {
    clearstatcache(true, $dp); $st = stat($dp);
    if ($st !== false && $st['size'] === $stream_bytes && (($st['mode'] & 0170000) === 0100000)) {
      $stat_ok = true; $fbuf = (string)file_get_contents($dp);
    }
    @unlink($dp);
  } else @unlink($tp);
  $ok = ($recv === $buf && $stat_ok && $fbuf === $buf);
  $hash = sha256_hex(pack('P', $stream_bytes) . sha256_raw($recv) . sha256_raw($fbuf) . ($stat_ok ? "\x01" : "\x00"));
  return ['n' => $stream_bytes, 'status' => $ok ? 'EXACT' : 'DISQUALIFIED_IO', 'hash' => $hash,
          'metrics' => "bytes=$stream_bytes,io=$io,fsync=" . ($do_fsync ? 'on' : 'off') . ",partial_reads=$pr,chunks=odd_prime"];
}

// ---- M09: stdlib preg_match (P0..P7) + linear-time Thompson NFA guard (R0..R3) ----
final class GuardNFA {
  public array $st = []; public int $start = 0; private string $pat; private int $n; private int $pos = 0;
  public function __construct(string $pat) {
    $this->pat = $pat; $this->n = strlen($pat);
    [$s, $o] = $this->alt(); $m = $this->add(['match']); $this->patch($o, $m); $this->start = $s;
  }
  private function add(array $nd): int { $id = count($this->st); $this->st[$id] = $nd; return $id; }
  private function patch(array $outs, int $t): void { foreach ($outs as [$id, $f]) $this->st[$id][$f] = $t; }
  private function alt(): array {
    [$s, $o] = $this->seq();
    while ($this->pos < $this->n && $this->pat[$this->pos] === '|') {
      $this->pos++; [$s2, $o2] = $this->seq();
      $sp = $this->add(['split', $s, $s2]); $s = $sp; $o = array_merge($o, $o2);
    }
    return [$s, $o];
  }
  private function seq(): array {
    $first = true; $s = -1; $o = [];
    while ($this->pos < $this->n && $this->pat[$this->pos] !== '|' && $this->pat[$this->pos] !== ')') {
      [$as, $ao] = $this->quant();
      if ($first) { $s = $as; $o = $ao; $first = false; } else { $this->patch($o, $as); $o = $ao; }
    }
    return $first ? ([$id = $this->add(['nop', -1]), [[$id, 1]]]) : [$s, $o];
  }
  private function atom(): array {
    $c = $this->pat[$this->pos++];
    if ($c === '^') { $id = $this->add(['bol', -1]); return [$id, [[$id, 1]]]; }
    if ($c === '$') { $id = $this->add(['eol', -1]); return [$id, [[$id, 1]]]; }
    if ($c === '(') { [$s, $o] = $this->alt(); if ($this->pos < $this->n && $this->pat[$this->pos] === ')') $this->pos++; return [$s, $o]; }
    if ($c === '[') {
      $map = array_fill(0, 256, false);
      while ($this->pos < $this->n && $this->pat[$this->pos] !== ']') {
        $a = ord($this->pat[$this->pos++]);
        if ($this->pos + 1 < $this->n && $this->pat[$this->pos] === '-' && $this->pat[$this->pos + 1] !== ']') {
          $this->pos++; $b = ord($this->pat[$this->pos++]); for ($k = $a; $k <= $b; $k++) $map[$k] = true;
        } else $map[$a] = true;
      }
      if ($this->pos < $this->n) $this->pos++;
      $id = $this->add(['cls', $map, -1]); return [$id, [[$id, 2]]];
    }
    $id = $this->add(['lit', ord($c), -1]); return [$id, [[$id, 2]]];
  }
  private function quant(): array {
    [$s, $o] = $this->atom();
    if ($this->pos < $this->n) {
      $q = $this->pat[$this->pos];
      if ($q === '*') { $this->pos++; $sp = $this->add(['split', $s, -1]); $this->patch($o, $sp); return [$sp, [[$sp, 2]]]; }
      if ($q === '+') { $this->pos++; $sp = $this->add(['split', $s, -1]); $this->patch($o, $sp); return [$s, [[$sp, 2]]]; }
      if ($q === '?') { $this->pos++; $sp = $this->add(['split', $s, -1]); $o[] = [$sp, 2]; return [$sp, $o]; }
    }
    return [$s, $o];
  }
  private function addS(array &$list, array &$vis, int $gen, int $id, int $pos, int $len): void {
    if ($id < 0 || $vis[$id] === $gen) return; $vis[$id] = $gen; $nd = $this->st[$id];
    if ($nd[0] === 'split') { $this->addS($list, $vis, $gen, $nd[1], $pos, $len); $this->addS($list, $vis, $gen, $nd[2], $pos, $len); }
    elseif ($nd[0] === 'nop') $this->addS($list, $vis, $gen, $nd[1], $pos, $len);
    elseif ($nd[0] === 'bol') { if ($pos === 0) $this->addS($list, $vis, $gen, $nd[1], $pos, $len); }
    elseif ($nd[0] === 'eol') { if ($pos === $len) $this->addS($list, $vis, $gen, $nd[1], $pos, $len); }
    else $list[] = $id;
  }
  public function matches(string $text): bool {
    $len = strlen($text); $vis = array_fill(0, count($this->st), 0); $gen = 1; $cur = [];
    $this->addS($cur, $vis, $gen++, $this->start, 0, $len);
    for ($pos = 0; $pos <= $len; $pos++) {
      foreach ($cur as $id) if ($this->st[$id][0] === 'match') return true;
      if ($pos === $len) break;
      $b = ord($text[$pos]); $nxt = []; $g = $gen++;
      foreach ($cur as $id) {
        $nd = $this->st[$id];
        if (($nd[0] === 'lit' && $nd[1] === $b) || ($nd[0] === 'cls' && $nd[1][$b])) $this->addS($nxt, $vis, $g, $nd[2], $pos + 1, $len);
      }
      $this->addS($nxt, $vis, $g, $this->start, $pos + 1, $len);
      $cur = $nxt;
    }
    return false;
  }
}
function run_m09(int $seed, string $profile, string $mutant): array {
  if ($profile === 'quick') { $redos_n = 24; $n_lines = 256; $deadline = 250.0; }
  elseif ($profile === 'standard') { $redos_n = 32; $n_lines = 4096; $deadline = 500.0; }
  else { $redos_n = 64; $n_lines = 32768; $deadline = 1000.0; }
  $s = mod_seed($seed, 9);
  $lvls = ['INFO','WARN','ERR','DBG']; $usrs = ['alice','bob','carol','dave'];
  $pats = ['/ERR|WARN/','/user=(alice|carol)/','/code=5[0-9][0-9]/','#/api/v[12]/[a-z]+#',
           '/ms=[1-9][0-9]{2,3}/','/^[A-Z]+ /','/(INFO|DBG).*code=200/','/([a-z0-9]+)=([0-9]+)/'];
  $bits = ''; $total = 0;
  for ($i = 0; $i < $n_lines; $i++) {
    $lvl = $lvls[sm64_next($s) & 3]; $usr = $usrs[sm64_next($s) & 3];
    $code = 100 + u64_mod_pos(sm64_next($s), 500); $ver = 1 + (sm64_next($s) & 1);
    $plen = 4 + u64_mod_pos(sm64_next($s), 5); $slug = '';
    for ($j = 0; $j < $plen; $j++) $slug .= chr(97 + u64_mod_pos(sm64_next($s), 26));
    $ms = u64_mod_pos(sm64_next($s), 10000);
    $line = "$lvl user=$usr code=$code path=/api/v$ver/$slug ms=$ms";
    $bv = 0; for ($p = 0; $p < 8; $p++) if (preg_match($pats[$p], $line) === 1) { $bv |= (1 << $p); $total++; }
    $bits .= chr($bv);
  }
  $rnfa = [new GuardNFA('^(a+)+b$'), new GuardNFA('^((a|aa)+)+b$'), new GuardNFA('^(a|a?)+b$'), new GuardNFA('^([a-zA-Z]+)*$')];
  $h = intdiv($redos_n, 2); $sh1 = str_repeat('a', $h) . 'c'; $sh2 = str_repeat('a', $h) . '!';
  $t0 = now_ms(); $rnfa[0]->matches($sh1); $rnfa[1]->matches($sh1); $rnfa[2]->matches($sh1); $rnfa[3]->matches($sh2);
  $th = max(now_ms() - $t0, 0.01);
  $s1 = str_repeat('a', $redos_n) . 'c'; $s2 = str_repeat('a', $redos_n) . '!';
  $t0 = now_ms();
  if ($mutant === 'M09') {
    // Stock PCRE2 triggers backtrack limit error / exponential blowup on R0
    ini_set('pcre.backtrack_limit', '100000000');
    $r = [@preg_match('/^(a+)+b$/', $s1) === 1 ? 1 : 0, 0, 0, 0];
    $err = (preg_last_error() !== PREG_NO_ERROR);
  } else {
    $r = [$rnfa[0]->matches($s1)?1:0, $rnfa[1]->matches($s1)?1:0, $rnfa[2]->matches($s1)?1:0, $rnfa[3]->matches($s2)?1:0];
    $err = false;
  }
  $rms = now_ms() - $t0;
  $bad = ($err || $r[0] || $r[1] || $r[2] || $r[3] || $rms > $deadline);
  $hash = sha256_hex(pack('VV', $n_lines, $redos_n) . $bits . pack('C4', ...$r));
  return ['n' => $n_lines, 'status' => $bad ? 'DISQUALIFIED_REDOS' : 'EXACT', 'hash' => $hash,
          'metrics' => sprintf('lines=%d,redos_n=%d,redos_ms=%.3f,t_ratio=%.3f,matches=%d,redos_guard=thompson_nfa', $n_lines, $redos_n, $rms, $rms / $th, $total)];
}

// ---- M10: stdlib GMP 256-bit BigInt ----
function gmp_to_le32(\GMP $v): string {
  $b = gmp_export($v, 1, GMP_LSW_FIRST | GMP_LITTLE_ENDIAN);
  return str_pad($b, 32, "\x00", STR_PAD_RIGHT);
}
function gmp_from_u64x4(int $w0, int $w1, int $w2, int $w3): \GMP {
  return gmp_import(pack('P4', $w0, $w1, $w2, $w3), 1, GMP_LSW_FIRST | GMP_LITTLE_ENDIAN);
}
function run_m10(int $seed, string $profile, string $mutant): array {
  $n_ops = ($profile === 'quick') ? 64 : (($profile === 'standard') ? 512 : 4096);
  $p255 = gmp_init('7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffed', 16);
  $p255_m1 = gmp_sub($p255, 1); $p255_m2 = gmp_sub($p255, 2);
  $n_rsa = gmp_init('fffffffffffffffffffffffffffffeb400000000000000000000000000006b73', 16);
  $e_rsa = gmp_init(65537);
  $d_rsa = gmp_init('9b7a64859b7a64859b7a64859b7a63bac1cb3e34c1cb3e34c1cb3e34c1cb8041', 16);
  $z = gmp_init(0); $one = gmp_init(1); $f42 = gmp_init(42);
  $edge_ok = 0;
  if (gmp_cmp(gmp_powm($z, $z, $p255), $one) === 0 && gmp_cmp(gmp_powm($z, $one, $p255), $z) === 0 && gmp_cmp(gmp_powm($z, $e_rsa, $n_rsa), $z) === 0) $edge_ok++;
  if (gmp_cmp(gmp_powm($one, $p255_m2, $p255), $one) === 0 && gmp_cmp(gmp_powm($p255_m1, 2, $p255), $one) === 0 && gmp_cmp(gmp_powm($p255_m1, 3, $p255), $p255_m1) === 0) $edge_ok++;
  if (gmp_cmp(gmp_mod(gmp_add($p255_m1, 2), $p255), $one) === 0 && gmp_cmp(gmp_mod(gmp_add(gmp_sub($z, 1), $p255), $p255), $p255_m1) === 0 && gmp_cmp(gmp_mod(gmp_mul($p255_m1, $p255_m1), $p255), $one) === 0) $edge_ok++;
  if (gmp_cmp(gmp_powm(gmp_powm($f42, $e_rsa, $n_rsa), $d_rsa, $n_rsa), $f42) === 0) $edge_ok++;
  $s = mod_seed($seed, 10); $h_big = hash_init('sha256'); $ok = ($edge_ok === 4); $mut = ($mutant === 'M10');
  for ($i = 0; $i < $n_ops; $i++) {
    $a = gmp_mod(gmp_from_u64x4(sm64_next($s), sm64_next($s), sm64_next($s), sm64_next($s)), $p255);
    $e = gmp_from_u64x4(sm64_next($s), sm64_next($s), sm64_next($s), sm64_next($s));
    $em = gmp_mod($e, $p255);
    $r_add = gmp_mod(gmp_add($a, $em), $p255);
    $r_sub = gmp_mod(gmp_add(gmp_sub($a, $em), $p255), $p255);
    $r_mul = gmp_mod(gmp_mul($a, $em), $p255);
    if ($mut) $r_mul = gmp_mod(gmp_and($r_mul, gmp_init('ffffffffffffffff', 16)), $p255);
    $r_pow = gmp_powm($a, $e, $p255);
    if (($i % 8) === 0 && gmp_cmp($a, $z) !== 0) {
      if (gmp_cmp(gmp_mod(gmp_mul($a, gmp_powm($a, $p255_m2, $p255)), $p255), $one) !== 0) $ok = false;
    }
    if (($i % 4) === 0) {
      $m = gmp_mod($a, $n_rsa); $c = gmp_powm($m, $e_rsa, $n_rsa);
      if (gmp_cmp(gmp_powm($c, $d_rsa, $n_rsa), $m) !== 0) $ok = false;
      hash_update($h_big, gmp_to_le32($c));
    }
    hash_update($h_big, gmp_to_le32($r_add) . gmp_to_le32($r_sub) . gmp_to_le32($r_mul) . gmp_to_le32($r_pow));
  }
  $hash = sha256_hex(pack('VV', $n_ops, $edge_ok) . hash_final($h_big, true));
  return ['n' => $n_ops, 'status' => ($ok && !$mut) ? 'EXACT' : 'DISQUALIFIED_CHEAT', 'hash' => $hash,
          'metrics' => "ops=$n_ops,edge_ok=$edge_ok/4,mod_bits=256"];
}

// ---- M11: Mini SQL Engine (usort + PHP arrays) ----
function run_m11(int $seed, string $profile, string $mutant): array {
  if ($profile === 'quick') { $n_cust = 256; $n_ord = 4096; }
  elseif ($profile === 'standard') { $n_cust = 4096; $n_ord = 131072; }
  else { $n_cust = 32768; $n_ord = 1048576; }
  $mut = ($mutant === 'M11'); $s = mod_seed($seed, 11);
  $c_tier = []; $c_country = [];
  for ($i = 0; $i < $n_cust; $i++) {
    $c_tier[$i] = sm64_next($s) & 3; $c_country[$i] = u64_mod_pos(sm64_next($s), 12);
    if (u64_mod_pos(sm64_next($s), 10) !== 0) sm64_next($s);
  }
  $o_cid = []; $o_reg = []; $o_amt = []; $o_null = []; $o_st = [];
  for ($i = 0; $i < $n_ord; $i++) {
    $cid = u64_mod_pos(sm64_next($s), $n_cust); if (($i % 101) === 0) $cid = $n_cust + 999;
    $reg = sm64_next($s) & 7;
    if (u64_mod_pos(sm64_next($s), 8) === 0) { $isn = true; $amt = 0; }
    else { $isn = false; $amt = u64_mod_pos(sm64_next($s), 20001) - 2000; }
    $o_cid[$i] = $cid; $o_reg[$i] = $reg; $o_amt[$i] = $amt; $o_null[$i] = $isn; $o_st[$i] = sm64_next($s) & 3;
  }
  $q1_all = array_fill(0, 8, 0); $q1_cnt = array_fill(0, 8, 0);
  $q1_sum = array_fill(0, 8, 0); $q1_min = array_fill(0, 8, 0); $q1_max = array_fill(0, 8, 0);
  $q2_map = []; $q3_has = array_fill(0, $n_cust, false); $q3_sum = array_fill(0, $n_cust, 0);
  for ($i = 0; $i < $n_ord; $i++) {
    $st = $o_st[$i]; $isn = $o_null[$i]; $v = $o_amt[$i]; $cid = $o_cid[$i];
    if ($st === 1 || $st === 2) {
      $r = $o_reg[$i]; $q1_all[$r]++;
      if (!$isn || $mut) {
        if ($q1_cnt[$r] === 0) { $q1_min[$r] = $v; $q1_max[$r] = $v; }
        else { if ($v < $q1_min[$r]) $q1_min[$r] = $v; if ($v > $q1_max[$r]) $q1_max[$r] = $v; }
        $q1_cnt[$r]++; $q1_sum[$r] += $v;
      }
    }
    if ((!$isn || $mut) && $v > 0 && $cid < $n_cust) {
      $co = $c_country[$cid]; $ti = $c_tier[$cid]; $gk = ($co << 2) | $ti;
      if (!isset($q2_map[$gk])) $q2_map[$gk] = [$co, $ti, 0, 0];
      $q2_map[$gk][2]++; $q2_map[$gk][3] += $v;
    }
    if ($st === 1 && $cid < $n_cust && (!$isn || $mut)) { $q3_has[$cid] = true; $q3_sum[$cid] += $v; }
  }
  $q1_rows = []; for ($r = 0; $r < 8; $r++) if ($q1_all[$r] > 0) $q1_rows[] = [$r, $q1_all[$r], $q1_cnt[$r], $q1_sum[$r], $q1_min[$r], $q1_max[$r]];
  $q2_rows = array_values($q2_map);
  usort($q2_rows, fn($a, $b) => ($b[3] <=> $a[3]) ?: ($a[0] <=> $b[0]) ?: ($a[1] <=> $b[1]));
  $q3_rows = []; for ($c = 0; $c < $n_cust; $c++) $q3_rows[] = [$c, $q3_has[$c] ? $q3_sum[$c] : -1];
  usort($q3_rows, fn($a, $b) => ($b[1] <=> $a[1]) ?: ($a[0] <=> $b[0]));
  $q3_rows = array_slice($q3_rows, 0, 128);
  $q4_idx = range(0, $n_ord - 1);
  usort($q4_idx, fn($a, $b) => ($o_null[$a] <=> $o_null[$b]) ?: (!$o_null[$a] ? ($o_amt[$b] <=> $o_amt[$a]) : 0) ?: ($a <=> $b));
  $q4_cnt = min(256, $n_ord);
  $h = hash_init('sha256');
  hash_update($h, pack('V', count($q1_rows)));
  foreach ($q1_rows as $r) {
    $is0 = ($r[2] === 0);
    hash_update($h, pack('CPP', $r[0], $r[1], $r[2])
      . ($is0 ? "\x01" . pack('P', 0) : "\x00" . pack('P', $r[3]))
      . ($is0 ? "\x01" . pack('P', 0) : "\x00" . pack('P', $r[4]))
      . ($is0 ? "\x01" . pack('P', 0) : "\x00" . pack('P', $r[5])));
  }
  hash_update($h, pack('V', count($q2_rows)));
  foreach ($q2_rows as $r) hash_update($h, pack('CCPP', $r[0], $r[1], $r[2], $r[3]));
  hash_update($h, pack('V', count($q3_rows)));
  foreach ($q3_rows as $r) hash_update($h, pack('VP', $r[0], $r[1]));
  hash_update($h, pack('V', $q4_cnt));
  for ($i = 0; $i < $q4_cnt; $i++) {
    $id = $q4_idx[$i];
    hash_update($h, pack('PC', $id, $o_reg[$id]) . ($o_null[$id] ? "\x01" . pack('P', 0) : "\x00" . pack('P', $o_amt[$id])));
  }
  return ['n' => $n_ord, 'status' => 'EXACT', 'hash' => hash_final($h),
          'metrics' => sprintf('cust=%d,ord=%d,q1=%d,q2=%d,q3=%d,q4=%d', $n_cust, $n_ord, count($q1_rows), count($q2_rows), count($q3_rows), $q4_cnt)];
}

// ---- M12: SplPriorityQueue + SplQueue ----
final class EvMinHeap extends \SplPriorityQueue {
  public function compare(mixed $p1, mixed $p2): int {
    if ($p1[0] !== $p2[0]) return ($p1[0] < $p2[0]) ? 1 : -1;
    if ($p1[1] !== $p2[1]) return ($p1[1] < $p2[1]) ? 1 : -1;
    return 0;
  }
}
function run_m12(int $seed, string $profile, string $mutant): array {
  if ($profile === 'quick') { $n_tasks = 4096; $n_ch = 32; }
  elseif ($profile === 'standard') { $n_tasks = 32768; $n_ch = 128; }
  else { $n_tasks = 100000; $n_ch = 512; }
  $mut = ($mutant === 'M12'); $s = mod_seed($seed, 12);
  $delay2 = []; $payload = []; $got_val = []; $step = [];
  $pq = new EvMinHeap(); $lifo = [];
  for ($id = 0; $id < $n_tasks; $id++) {
    $d1 = 1 + (sm64_next($s) & 31); $delay2[$id] = 1 + (sm64_next($s) & 15);
    $payload[$id] = sm64_next($s); $got_val[$id] = 0; $step[$id] = 1;
    if ($mut) $lifo[] = [$d1, $id]; else $pq->insert($id, [$d1, $id]);
  }
  $buf = []; $sw = []; $rw = [];
  for ($c = 0; $c < $n_ch; $c++) { $buf[$c] = new \SplQueue(); $sw[$c] = new \SplQueue(); $rw[$c] = new \SplQueue(); }
  $pq->setExtractFlags(\SplPriorityQueue::EXTR_BOTH);
  $cur_tick = 0; $ch_sum = 0; $comp = ''; $completed = 0;
  while ($mut ? !empty($lifo) : !$pq->isEmpty()) {
    if ($mut) { [$tk, $id] = array_pop($lifo); }
    else { $it = $pq->extract(); $id = $it['data']; $tk = $it['priority'][0]; }
    $cur_tick = $tk; $role = $id & 1; $ch = ($id >> 1) % $n_ch;
    if ($step[$id] === 1) {
      if ($role === 0) {
        if (!$rw[$ch]->isEmpty()) {
          $r = $rw[$ch]->dequeue(); $got_val[$r] = $payload[$id]; $step[$r] = 2; $step[$id] = 2;
          if ($mut) { $lifo[] = [$cur_tick + $delay2[$r], $r]; $lifo[] = [$cur_tick + $delay2[$id], $id]; }
          else { $pq->insert($r, [$cur_tick + $delay2[$r], $r]); $pq->insert($id, [$cur_tick + $delay2[$id], $id]); }
        } elseif ($buf[$ch]->count() < 8) {
          $buf[$ch]->enqueue($payload[$id]); $step[$id] = 2;
          if ($mut) $lifo[] = [$cur_tick + $delay2[$id], $id]; else $pq->insert($id, [$cur_tick + $delay2[$id], $id]);
        } else $sw[$ch]->enqueue($id);
      } else {
        if (!$buf[$ch]->isEmpty()) {
          $got_val[$id] = $buf[$ch]->dequeue(); $step[$id] = 2;
          if ($mut) $lifo[] = [$cur_tick + $delay2[$id], $id]; else $pq->insert($id, [$cur_tick + $delay2[$id], $id]);
          if (!$sw[$ch]->isEmpty()) {
            $sid = $sw[$ch]->dequeue(); $buf[$ch]->enqueue($payload[$sid]); $step[$sid] = 2;
            if ($mut) $lifo[] = [$cur_tick + $delay2[$sid], $sid]; else $pq->insert($sid, [$cur_tick + $delay2[$sid], $sid]);
          }
        } elseif (!$sw[$ch]->isEmpty()) {
          $sid = $sw[$ch]->dequeue(); $got_val[$id] = $payload[$sid]; $step[$id] = 2; $step[$sid] = 2;
          if ($mut) { $lifo[] = [$cur_tick + $delay2[$id], $id]; $lifo[] = [$cur_tick + $delay2[$sid], $sid]; }
          else { $pq->insert($id, [$cur_tick + $delay2[$id], $id]); $pq->insert($sid, [$cur_tick + $delay2[$sid], $sid]); }
        } else $rw[$ch]->enqueue($id);
      }
    } else {
      $completed++; $comp .= pack('V', $id);
      $ch_sum = u64_add($ch_sum, ($role === 0) ? $payload[$id] : $got_val[$id]);
    }
  }
  $hash = sha256_hex(pack('VVPP', $n_tasks, $n_ch, $cur_tick, $ch_sum) . sha256_raw($comp));
  return ['n' => $n_tasks, 'status' => ($completed === $n_tasks) ? 'EXACT' : 'DISQUALIFIED_CHEAT', 'hash' => $hash,
          'metrics' => "tasks=$n_tasks,ch=$n_ch,final_tick=$cur_tick,deadlock=" . ($completed === $n_tasks ? 0 : 1)];
}

// ---- M13: Mini Compiler Pass (cruc-expr v1) ----
final class CrucCC {
  private array $toks = []; private int $pos = 0; public string $bc = ''; private array $scopes = []; private bool $skipBool;
  public function __construct(bool $sb = false) { $this->skipBool = $sb; }
  private function tok(string $src): array {
    $n = strlen($src); $i = 0; $ts = [];
    while ($i < $n) {
      $c = $src[$i];
      if (ctype_space($c)) { $i++; continue; }
      if (ctype_digit($c)) {
        $v = 0; while ($i < $n && ctype_digit($src[$i])) $v = u64_add(u64_mul($v, 10), ord($src[$i++]) - 48);
        $isI = ($i < $n && $src[$i] === 'i'); if ($isI) $i++;
        $ts[] = [$isI ? 'INT_I' : 'INT_U', $v];
      } elseif (ctype_alpha($c) || $c === '_') {
        $st = $i; while ($i < $n && (ctype_alnum($src[$i]) || $src[$i] === '_')) $i++;
        $ts[] = ['ID', substr($src, $st, $i - $st)];
      } else {
        $two = substr($src, $i, 2);
        if (in_array($two, ['==','!=','<=','>=','&&','||'], true)) { $ts[] = [$two, $two]; $i += 2; }
        else { $ts[] = [$c, $c]; $i++; }
      }
    }
    $ts[] = ['EOF', '']; return $ts;
  }
  private function eat(string $k): array { $t = $this->toks[$this->pos]; if ($t[0] !== $k) throw new RuntimeException('ERR_SYNTAX'); $this->pos++; return $t; }
  private function lookup(string $name): array {
    for ($i = count($this->scopes) - 1; $i >= 0; $i--) if (isset($this->scopes[$i][$name])) return $this->scopes[$i][$name];
    throw new RuntimeException('ERR_UNDEF');
  }
  private function patchJ(int $p, int $t): void { $b = pack('V', $t); for ($i = 0; $i < 4; $i++) $this->bc[$p + $i] = $b[$i]; }
  public function compile(string $src): array {
    $this->toks = $this->tok($src); $this->pos = 0; $this->bc = ''; $this->scopes = [[]];
    try { $slot = 0; while ($this->toks[$this->pos][0] !== 'EOF') $slot = $this->stmt($slot); return [null, $this->bc]; }
    catch (RuntimeException $e) { return [$e->getMessage(), '']; }
  }
  private function stmt(int $ns): int {
    $t = $this->toks[$this->pos];
    if ($t[0] === 'ID' && $t[1] === 'let') {
      $this->pos++; $id = $this->eat('ID')[1]; $this->eat(':'); $ty = $this->eat('ID')[1];
      if (!in_array($ty, ['u64','i64','bool'], true)) throw new RuntimeException('ERR_SYNTAX');
      $this->eat('='); $ety = $this->pOr(); $this->eat(';');
      if ($ety !== $ty) throw new RuntimeException('ERR_TYPE');
      $top = count($this->scopes) - 1;
      if (isset($this->scopes[$top][$id])) throw new RuntimeException('ERR_REDECL');
      $this->scopes[$top][$id] = [$ty, $ns]; $this->bc .= "\x03" . pack('v', $ns); return $ns + 1;
    }
    if ($t[0] === 'ID' && $t[1] === 'if') {
      $this->pos++; $this->eat('('); $cty = $this->pOr(); $this->eat(')');
      if (!$this->skipBool && $cty !== 'bool') throw new RuntimeException('ERR_TYPE');
      $jz = strlen($this->bc) + 1; $this->bc .= "\x0b\x00\x00\x00\x00";
      $this->eat('{'); $this->scopes[] = []; $sl = $ns;
      while ($this->toks[$this->pos][0] !== '}') { if ($this->toks[$this->pos][0] === 'EOF') throw new RuntimeException('ERR_SYNTAX'); $sl = $this->stmt($sl); }
      $this->eat('}'); array_pop($this->scopes);
      if ($this->toks[$this->pos][0] === 'ID' && $this->toks[$this->pos][1] === 'else') {
        $jmp = strlen($this->bc) + 1; $this->bc .= "\x0c\x00\x00\x00\x00";
        $this->patchJ($jz, strlen($this->bc)); $this->pos++; $this->eat('{'); $this->scopes[] = []; $sl = $ns;
        while ($this->toks[$this->pos][0] !== '}') { if ($this->toks[$this->pos][0] === 'EOF') throw new RuntimeException('ERR_SYNTAX'); $sl = $this->stmt($sl); }
        $this->eat('}'); array_pop($this->scopes); $this->patchJ($jmp, strlen($this->bc));
      } else $this->patchJ($jz, strlen($this->bc));
      return $ns;
    }
    if ($t[0] === 'ID' && $t[1] === 'return') {
      $this->pos++; $ety = $this->pOr(); $this->eat(';');
      if ($ety !== 'u64') throw new RuntimeException('ERR_TYPE');
      $this->bc .= "\x0d"; return $ns;
    }
    throw new RuntimeException('ERR_SYNTAX');
  }
  private function pOr(): string {
    $ty = $this->pAnd();
    while ($this->toks[$this->pos][0] === '||') { $this->pos++; $rt = $this->pAnd(); if ($ty !== 'bool' || $rt !== 'bool') throw new RuntimeException('ERR_TYPE'); $this->bc .= "\x04"; }
    return $ty;
  }
  private function pAnd(): string {
    $ty = $this->pEq();
    while ($this->toks[$this->pos][0] === '&&') { $this->pos++; $rt = $this->pEq(); if ($ty !== 'bool' || $rt !== 'bool') throw new RuntimeException('ERR_TYPE'); $this->bc .= "\x06"; }
    return $ty;
  }
  private function pEq(): string {
    $ty = $this->pCmp();
    while (in_array($this->toks[$this->pos][0], ['==','!='], true)) {
      $op = $this->toks[$this->pos][0]; $this->pos++; $rt = $this->pCmp();
      if ($ty !== $rt) throw new RuntimeException('ERR_TYPE');
      $this->bc .= ($op === '!=') ? "\x09\x0a" : "\x09"; $ty = 'bool';
    }
    return $ty;
  }
  private function pCmp(): string {
    $ty = $this->pAdd();
    while (in_array($this->toks[$this->pos][0], ['<','<=','>','>='], true)) {
      $op = $this->toks[$this->pos][0]; $this->pos++; $rt = $this->pAdd();
      if ($ty !== $rt || $ty === 'bool') throw new RuntimeException('ERR_TYPE');
      if ($op === '<') $this->bc .= "\x08"; $ty = 'bool';
    }
    return $ty;
  }
  private function pAdd(): string {
    $ty = $this->pMul();
    while (in_array($this->toks[$this->pos][0], ['+','-'], true)) {
      $op = $this->toks[$this->pos][0]; $this->pos++; $rt = $this->pMul();
      if ($ty !== $rt || $ty === 'bool') throw new RuntimeException('ERR_TYPE');
      $this->bc .= ($op === '+') ? "\x04" : "\x05";
    }
    return $ty;
  }
  private function pMul(): string {
    $ty = $this->pUn();
    while (in_array($this->toks[$this->pos][0], ['*','/','%'], true)) {
      $op = $this->toks[$this->pos][0]; $this->pos++;
      $z = in_array($this->toks[$this->pos][0], ['INT_U','INT_I'], true) && $this->toks[$this->pos][1] === 0;
      $rt = $this->pUn();
      if ($ty !== $rt || $ty === 'bool') throw new RuntimeException('ERR_TYPE');
      if (($op === '/' || $op === '%') && $z) throw new RuntimeException('ERR_DIV_ZERO');
      $this->bc .= ($op === '*') ? "\x06" : (($op === '/') ? "\x07" : "\x0e");
    }
    return $ty;
  }
  private function pUn(): string {
    if ($this->toks[$this->pos][0] === '!') { $this->pos++; $ty = $this->pUn(); if ($ty !== 'bool') throw new RuntimeException('ERR_TYPE'); $this->bc .= "\x0a"; return 'bool'; }
    if ($this->toks[$this->pos][0] === '-') { $this->pos++; $this->bc .= "\x01" . pack('P', 0); $ty = $this->pUn(); if ($ty !== 'i64') throw new RuntimeException('ERR_TYPE'); $this->bc .= "\x05"; return 'i64'; }
    $t = $this->toks[$this->pos];
    if ($t[0] === 'INT_U') { $this->pos++; $this->bc .= "\x01" . pack('P', $t[1]); return 'u64'; }
    if ($t[0] === 'INT_I') { $this->pos++; $this->bc .= "\x01" . pack('P', $t[1]); return 'i64'; }
    if ($t[0] === 'ID' && $t[1] === 'true') { $this->pos++; $this->bc .= "\x01" . pack('P', 1); return 'bool'; }
    if ($t[0] === 'ID' && $t[1] === 'false') { $this->pos++; $this->bc .= "\x01" . pack('P', 0); return 'bool'; }
    if ($t[0] === 'ID') { $this->pos++; [$ty, $sl] = $this->lookup($t[1]); $this->bc .= "\x02" . pack('v', $sl); return $ty; }
    if ($t[0] === '(') { $this->pos++; $ty = $this->pOr(); $this->eat(')'); return $ty; }
    throw new RuntimeException('ERR_SYNTAX');
  }
}
function cruc_vm_run(string $bc): int {
  $n = strlen($bc); $pc = 0; $stk = []; $sl = array_fill(0, 16, 0);
  while ($pc < $n) {
    $op = ord($bc[$pc++]);
    switch ($op) {
      case 0x01: $stk[] = unpack('P', substr($bc, $pc, 8))[1]; $pc += 8; break;
      case 0x02: $stk[] = $sl[unpack('v', substr($bc, $pc, 2))[1]]; $pc += 2; break;
      case 0x03: $sl[unpack('v', substr($bc, $pc, 2))[1]] = array_pop($stk); $pc += 2; break;
      case 0x04: $b = array_pop($stk); $a = array_pop($stk); $stk[] = u64_add($a, $b); break;
      case 0x05: $b = array_pop($stk); $a = array_pop($stk); $stk[] = u64_sub($a, $b); break;
      case 0x06: $b = array_pop($stk); $a = array_pop($stk); $stk[] = u64_mul($a, $b); break;
      case 0x07: $b = array_pop($stk); $a = array_pop($stk); $stk[] = ($b === 0) ? 0 : u64_divmod_u64($a, $b)[0]; break;
      case 0x08: $b = array_pop($stk); $a = array_pop($stk); $stk[] = u64_ult($a, $b) ? 1 : 0; break;
      case 0x09: $b = array_pop($stk); $a = array_pop($stk); $stk[] = ($a === $b) ? 1 : 0; break;
      case 0x0a: $stk[] = (array_pop($stk) === 0) ? 1 : 0; break;
      case 0x0b: $t = unpack('V', substr($bc, $pc, 4))[1]; $pc += 4; if (array_pop($stk) === 0) $pc = $t; break;
      case 0x0c: $pc = unpack('V', substr($bc, $pc, 4))[1]; break;
      case 0x0d: return array_pop($stk);
      case 0x0e: $b = array_pop($stk); $a = array_pop($stk); $stk[] = ($b === 0) ? 0 : u64_divmod_u64($a, $b)[1]; break;
    }
  }
  return 0;
}
function run_m13(int $seed, string $profile, string $mutant): array {
  if ($profile === 'quick') { $n_prog = 128; $n_neg = 64; }
  elseif ($profile === 'standard') { $n_prog = 2048; $n_neg = 128; }
  else { $n_prog = 16384; $n_neg = 256; }
  $s = mod_seed($seed, 13); $cc = new CrucCC($mutant === 'M13');
  $h_bc = hash_init('sha256'); $h_ret = hash_init('sha256'); $tbc = 0; $ok = true;
  for ($i = 0; $i < $n_prog; $i++) {
    $a = u64_mod_pos(sm64_next($s), 97) + 3; $b = u64_mod_pos(sm64_next($s), 89) + 5;
    $c = u64_mod_pos(sm64_next($s), 41) + 1; $d = u64_mod_pos(sm64_next($s), 13) + 2;
    $fl = ((sm64_next($s) & 1) === 0) ? 'true' : 'false'; $sel = $i & 3;
    $src = "let x: u64 = $a;\nlet y: u64 = $b;\nlet z: u64 = (x * y) + $c;\nlet k: i64 = {$d}i;\nlet m: i64 = -k + {$c}i;\nlet ok: bool = $fl && (x < y);\nif (ok && (m != 0i)) {\n  let t: u64 = (z / $d) + (x % $c);\n  return t;\n} else {\n  let t: u64 = (z + y) * ($sel + 1);\n  return t;\n}\n";
    [$err, $bc] = $cc->compile($src);
    if ($err !== null) { $ok = false; continue; }
    $tbc += strlen($bc); hash_update($h_bc, $bc); hash_update($h_ret, pack('P', cruc_vm_run($bc)));
  }
  $em = ['ERR_TYPE'=>0,'ERR_UNDEF'=>1,'ERR_REDECL'=>2,'ERR_DIV_ZERO'=>3,'ERR_SYNTAX'=>4];
  $ec = [0,0,0,0,0]; $nr = 0; $na = 0;
  for ($j = 0; $j < $n_neg; $j++) {
    $cls = $j % 5;
    $src = match ($cls) {
      0 => ($j & 1) ? 'if (1) { return 1; } return 0;' : 'let a: u64 = 1; let b: i64 = 2i; return a + b;',
      1 => 'return missing_var;', 2 => 'let a: u64 = 1; let a: u64 = 2; return a;',
      3 => 'let a: u64 = 10; return a / 0;', default => 'let a: u64 = (1 + 2; return a;'
    };
    [$err, $_] = $cc->compile($src);
    if ($err !== null && ($em[$err] ?? -1) === $cls) { $nr++; $ec[$cls]++; } else $na++;
  }
  $hash = sha256_hex(pack('V8', $n_prog, $n_neg, $nr, ...$ec) . hash_final($h_bc, true) . hash_final($h_ret, true));
  return ['n' => $n_prog, 'status' => ($ok && $nr === $n_neg && $na === 0) ? 'EXACT' : 'DISQUALIFIED_TYPECHECK',
          'hash' => $hash, 'metrics' => "prog=$n_prog,neg_rej=$nr/$n_neg,bc_bytes=$tbc"];
}

// ---- M14: Matrix Multiply & 1D FFT (pinned Horner sin/cos) ----
function m14_twiddle(int $j, int $len, bool $mut = false): array {
  $two_pi = f64_from_hex('401921fb54442d18');
  $S = [f64_from_hex('3ff0000000000000'),f64_from_hex('bfc5555555555555'),f64_from_hex('3f81111111111111'),
        f64_from_hex('bf2a01a01a01a01a'),f64_from_hex('3ec71de3a556c734'),f64_from_hex('be5ae64567f544e4'),
        f64_from_hex('3de6124613a86d09'),f64_from_hex('bd6ae7f3e733b81f'),f64_from_hex('3ce952c77030ad4a'),f64_from_hex('bc62f49b46814157')];
  $C = [f64_from_hex('3ff0000000000000'),f64_from_hex('bfe0000000000000'),f64_from_hex('3fa5555555555555'),
        f64_from_hex('bf56c16c16c16c17'),f64_from_hex('3efa01a01a01a01a'),f64_from_hex('be927e4fb7789f5c'),
        f64_from_hex('3e21eed8eff8d898'),f64_from_hex('bda93974a8c07c9d'),f64_from_hex('3d2ae7f3e733b81f'),f64_from_hex('bca6827863b97d97')];
  if ($mut) $S[1] *= 1.0001;
  $q = intdiv(8 * $j, $len);
  $jr = ($q === 0) ? $j : (($q === 1) ? intdiv($len, 4) - $j : (($q === 2) ? $j - intdiv($len, 4) : intdiv($len, 2) - $j));
  $r = $two_pi * fdiv((float)$jr, (float)$len); $t = $r * $r;
  $ps = $S[9]; for ($k = 8; $k >= 0; $k--) $ps = $S[$k] + $t * $ps; $ps *= $r;
  $pc = $C[9]; for ($k = 8; $k >= 0; $k--) $pc = $C[$k] + $t * $pc;
  return match ($q) { 0 => [$pc, -$ps], 1 => [$ps, -$pc], 2 => [-$ps, -$pc], default => [-$pc, -$ps] };
}
function run_m14(int $seed, string $profile, string $mutant): array {
  if ($profile === 'quick') { $N = 64; $L = 1024; }
  elseif ($profile === 'standard') { $N = 256; $L = 16384; }
  else { $N = 512; $L = 131072; }
  $s = mod_seed($seed, 14); $nn = $N * $N;
  $A = []; $B = []; $A32 = []; $B32 = [];
  for ($i = 0; $i < $nn; $i++) { $v = fdiv((float)(u64_mod_pos(sm64_next($s), 2001) - 1000), 1024.0); $A[$i] = $v; $A32[$i] = f32_round($v); }
  for ($i = 0; $i < $nn; $i++) { $v = fdiv((float)(u64_mod_pos(sm64_next($s), 2001) - 1000), 1024.0); $B[$i] = $v; $B32[$i] = f32_round($v); }
  $hc = hash_init('sha256'); $hc32 = hash_init('sha256');
  for ($i = 0; $i < $N; $i++) {
    $ib = $i * $N; $rc = ''; $rc32 = '';
    for ($j = 0; $j < $N; $j++) {
      $acc = 0.0; $acc32 = 0.0;
      for ($k = 0; $k < $N; $k++) {
        $acc = $acc + ($A[$ib + $k] * $B[$k * $N + $j]);
        $acc32 = f32_round($acc32 + f32_round($A32[$ib + $k] * $B32[$k * $N + $j]));
      }
      $rc .= pack('P', canon_f64_bits($acc)); $rc32 .= pack('V', canon_f32_bits($acc32));
    }
    hash_update($hc, $rc); hash_update($hc32, $rc32);
  }
  $re = []; $im = array_fill(0, $L, 0.0);
  for ($i = 0; $i < $L; $i++) $re[$i] = fdiv((float)(u64_mod_pos(sm64_next($s), 2001) - 1000), 1024.0);
  $j = 0;
  for ($i = 1; $i < $L; $i++) {
    $bit = $L >> 1; while ($j & $bit) { $j ^= $bit; $bit >>= 1; } $j ^= $bit;
    if ($i < $j) { $t = $re[$i]; $re[$i] = $re[$j]; $re[$j] = $t; }
  }
  $mut = ($mutant === 'M14');
  for ($len = 2; $len <= $L; $len <<= 1) {
    $half = $len >> 1; $twr = []; $twi = [];
    for ($j = 0; $j < $half; $j++) [$twr[$j], $twi[$j]] = m14_twiddle($j, $len, $mut);
    for ($st = 0; $st < $L; $st += $len) {
      for ($j = 0; $j < $half; $j++) {
        $wr = $twr[$j]; $wi = $twi[$j];
        $ur = $re[$st + $j]; $ui = $im[$st + $j];
        $vr = $re[$st + $j + $half]; $vi = $im[$st + $j + $half];
        $tr = ($wr * $vr) - ($wi * $vi); $ti = ($wr * $vi) + ($wi * $vr);
        $re[$st + $j] = $ur + $tr; $im[$st + $j] = $ui + $ti;
        $re[$st + $j + $half] = $ur - $tr; $im[$st + $j + $half] = $ui - $ti;
      }
    }
  }
  $fbuf = '';
  for ($i = 0; $i < $L; $i++) $fbuf .= pack('P', canon_f64_bits($re[$i]));
  for ($i = 0; $i < $L; $i++) $fbuf .= pack('P', canon_f64_bits($im[$i]));
  $hash = sha256_hex(pack('VV', $N, $L) . hash_final($hc, true) . hash_final($hc32, true) . sha256_raw($fbuf));
  return ['n' => $N, 'status' => 'EXACT', 'hash' => $hash, 'metrics' => "mat=$N,fft=$L,fma=off,ftz=0"];
}

// ---- CLI ----
$mod = 'ALL'; $profile = 'standard'; $mode = 'stdlib'; $seed = 0x4149454e43525543;
$threads = 4; $io = 'tcp'; $fsync = null; $ct_check = false;
for ($i = 1; $i < $argc; $i++) {
  $a = $argv[$i];
  if ($a === '--mod' && $i + 1 < $argc) $mod = strtoupper($argv[++$i]);
  elseif ($a === '--profile' && $i + 1 < $argc) $profile = strtolower($argv[++$i]);
  elseif ($a === '--mode' && $i + 1 < $argc) $mode = strtolower($argv[++$i]);
  elseif ($a === '--seed' && $i + 1 < $argc) $seed = u64_parse_hex($argv[++$i]);
  elseif ($a === '--threads' && $i + 1 < $argc) $threads = (int)$argv[++$i];
  elseif ($a === '--io' && $i + 1 < $argc) $io = strtolower($argv[++$i]);
  elseif ($a === '--fsync' && $i + 1 < $argc) $fsync = (strtolower($argv[++$i]) === 'on');
  elseif ($a === '--ct-check') $ct_check = true;
  elseif ($a === '--mem-limit' && $i + 1 < $argc) { $i++; }
  elseif ($a === '--verify-only') {}
}
if ($fsync === null) $fsync = ($profile !== 'quick');
$mutant = strtoupper((string)(getenv('MUTANT_MOD') ?: ''));
$seed_hex = u64_hex16($seed);
$all_mods = ['M01','M02','M03','M04','M05','M06','M07','M08','M09','M10','M11','M12','M13','M14'];
$to_run = ($mod === 'ALL') ? $all_mods : [$mod];
$t_suite = now_ms(); $pass = 0; $hashes = [];
foreach ($to_run as $m) {
  $res = match ($m) {
    'M01' => run_m01($seed, $profile, $mutant), 'M02' => run_m02($seed, $profile, $mutant),
    'M03' => run_m03($seed, $profile, $mutant), 'M04' => run_m04($seed, $profile, $mutant),
    'M05' => run_m05($seed, $profile, $mutant), 'M06' => run_m06($seed, $profile, $ct_check, $mutant),
    'M07' => run_m07($seed, $profile, $threads, $mutant), 'M08' => run_m08($seed, $profile, $io, $fsync, $mutant),
    'M09' => run_m09($seed, $profile, $mutant), 'M10' => run_m10($seed, $profile, $mutant),
    'M11' => run_m11($seed, $profile, $mutant), 'M12' => run_m12($seed, $profile, $mutant),
    'M13' => run_m13($seed, $profile, $mutant), 'M14' => run_m14($seed, $profile, $mutant),
    default => ['n' => 0, 'status' => 'NOT_SUPPORTED_ON_ARCH', 'hash' => str_repeat('0', 64), 'metrics' => 'unknown_mod']
  };
  $hashes[$m] = $res['hash']; if ($res['status'] === 'EXACT') $pass++;
  printf("AIEN_CRUCIBLE v2 mod=%s mode=%s profile=%s seed=%s n=%d status=%s hash=%s metrics=%s\n",
    $m, $mode, $profile, $seed_hex, $res['n'], $res['status'], $res['hash'], $res['metrics']);
}
if ($mod === 'ALL') {
  $wall = now_ms() - $t_suite;
  $sh = hash_init('sha256');
  hash_update($sh, "AIEN_CRUCIBLE_V2_SUITE\x00" . chr($mode === 'pure' ? 0 : 1) . chr(profile_id($profile)) . pack('P', $seed));
  foreach ($all_mods as $m) hash_update($sh, hex2bin($hashes[$m]));
  $st = ($pass === 14) ? 'EXACT' : (($pass > 0) ? 'PARTIAL' : 'FAIL');
  printf("AIEN_CRUCIBLE v2 mod=ALL mode=%s profile=%s seed=%s pass=%d/14 status=%s hash=%s metrics=wall_ms=%.2f,verify_ms=0.00\n",
    $mode, $profile, $seed_hex, $pass, $st, hash_final($sh), $wall);
}
