<?php
// AIEN Crucible v1.0 - PHP 8.4 CLI competitor (zero external extensions/libraries).
// Run: php crucible.php [N_FRAMES]
declare(strict_types=1);

const SH_K = [
  0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
  0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
  0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
  0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
  0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
  0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
  0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
  0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
];

// Signed 64-bit representations of exact 64-bit constants (zero float conversion).
const C_GAMMA = -7046029254386353131; // 0x9e3779b97f4a7c15
const C_M1    = -4658895280553007687; // 0xbf58476d1ce4e5b9
const C_M2    = -7723592293110705685; // 0x94d049bb133111eb
const U64_MAX = -1;                   // 0xffffffffffffffff
const E2M1 = [0,2,4,6,8,12,16,24, 0,-2,-4,-6,-8,-12,-16,-24];

function u64_shr(int $x, int $n): int {
  if ($n === 0) return $x;
  return ($x >> $n) & (0x7fffffffffffffff >> ($n - 1));
}

function u64_ult(int $a, int $b): bool {
  return ($a ^ PHP_INT_MIN) < ($b ^ PHP_INT_MIN);
}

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
  $alo = $a & 0xffffffff;
  $ahi = ($a >> 32) & 0xffffffff;
  $blo = $b & 0xffffffff;
  $bhi = ($b >> 32) & 0xffffffff;
  $b0 = $blo & 0xffff;
  $b1 = $blo >> 16;
  $t0 = $alo * $b0;
  $t1 = $alo * $b1;
  $s = $t0 + (($t1 & 0xffff) << 16);
  $lo32 = $s & 0xffffffff;
  $c1 = ($s >> 32) + ($t1 >> 16);
  $c2 = (($alo & 0xffff) * $bhi) + ((($alo >> 16) * ($bhi & 0xffff)) << 16);
  $c3 = (($ahi & 0xffff) * $blo) + ((($ahi >> 16) * ($blo & 0xffff)) << 16);
  $hi32 = ($c1 + ($c2 & 0xffffffff) + ($c3 & 0xffffffff)) & 0xffffffff;
  return ($hi32 << 32) | $lo32;
}

function u64_mod(int $x, int $m): int {
  if ($x >= 0) return $x % $m;
  $half = ($x >> 1) & 0x7fffffffffffffff;
  return ((($half % $m) * 2) + ($x & 1)) % $m;
}

function rotr32(int $x, int $n): int {
  return (($x >> $n) | (($x << (32 - $n)) & 0xffffffff)) & 0xffffffff;
}

$sh_w = array_fill(0, 64, 0);
$sh_h = array_fill(0, 8, 0);
$sh_pad = array_fill(0, 128, 0);

function sha256_compress(array &$data, int $off): void {
  global $sh_w, $sh_h;
  for ($i = 0; $i < 16; $i++) {
    $o = $off + ($i << 2);
    $sh_w[$i] = (($data[$o] << 24) | ($data[$o+1] << 16) | ($data[$o+2] << 8) | $data[$o+3]) & 0xffffffff;
  }
  for ($i = 16; $i < 64; $i++) {
    $w15 = $sh_w[$i - 15]; $w2 = $sh_w[$i - 2];
    $s0 = rotr32($w15, 7) ^ rotr32($w15, 18) ^ ($w15 >> 3);
    $s1 = rotr32($w2, 17) ^ rotr32($w2, 19) ^ ($w2 >> 10);
    $sh_w[$i] = ($sh_w[$i - 16] + $s0 + $sh_w[$i - 7] + $s1) & 0xffffffff;
  }
  [$a, $b, $c, $d, $e, $f, $g, $hv] = $sh_h;
  for ($i = 0; $i < 64; $i++) {
    $s1 = rotr32($e, 6) ^ rotr32($e, 11) ^ rotr32($e, 25);
    $ch = ($e & $f) ^ ((~$e & 0xffffffff) & $g);
    $t1 = ($hv + $s1 + $ch + SH_K[$i] + $sh_w[$i]) & 0xffffffff;
    $s0 = rotr32($a, 2) ^ rotr32($a, 13) ^ rotr32($a, 22);
    $maj = ($a & $b) ^ ($a & $c) ^ ($b & $c);
    $t2 = ($s0 + $maj) & 0xffffffff;
    $hv = $g; $g = $f; $f = $e; $e = ($d + $t1) & 0xffffffff;
    $d = $c; $c = $b; $b = $a; $a = ($t1 + $t2) & 0xffffffff;
  }
  $sh_h[0] = ($sh_h[0] + $a) & 0xffffffff; $sh_h[1] = ($sh_h[1] + $b) & 0xffffffff;
  $sh_h[2] = ($sh_h[2] + $c) & 0xffffffff; $sh_h[3] = ($sh_h[3] + $d) & 0xffffffff;
  $sh_h[4] = ($sh_h[4] + $e) & 0xffffffff; $sh_h[5] = ($sh_h[5] + $f) & 0xffffffff;
  $sh_h[6] = ($sh_h[6] + $g) & 0xffffffff; $sh_h[7] = ($sh_h[7] + $hv) & 0xffffffff;
}

function sha256_bytes(array &$data, int $n, array &$out, int $out_off): void {
  global $sh_h, $sh_pad;
  $sh_h = [0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19];
  $full = $n >> 6;
  for ($i = 0; $i < $full; $i++) sha256_compress($data, $i << 6);
  for ($i = 0; $i < 128; $i++) $sh_pad[$i] = 0;
  $rem = $n & 63;
  $base = $full << 6;
  for ($i = 0; $i < $rem; $i++) $sh_pad[$i] = $data[$base + $i];
  $sh_pad[$rem] = 0x80;
  $blks = $rem >= 56 ? 2 : 1;
  $bits = $n * 8;
  $lp = $blks * 64 - 8;
  for ($i = 0; $i < 8; $i++) $sh_pad[$lp + $i] = ($bits >> ((7 - $i) * 8)) & 255;
  for ($i = 0; $i < $blks; $i++) sha256_compress($sh_pad, $i << 6);
  for ($i = 0; $i < 8; $i++) {
    $v = $sh_h[$i];
    $out[$out_off + $i*4]   = ($v >> 24) & 255;
    $out[$out_off + $i*4+1] = ($v >> 16) & 255;
    $out[$out_off + $i*4+2] = ($v >> 8) & 255;
    $out[$out_off + $i*4+3] = $v & 255;
  }
}

function sm64_mix(int $z): int {
  $z = u64_mul($z ^ u64_shr($z, 30), C_M1);
  $z = u64_mul($z ^ u64_shr($z, 27), C_M2);
  return $z ^ u64_shr($z, 31);
}

function clz64(int $x): int {
  $n = 0;
  if (($x & (-4294967296)) === 0) { $n += 32; $x <<= 32; }
  if (($x & (-281474976710656)) === 0) { $n += 16; $x <<= 16; }
  if (($x & (-72057594037927936)) === 0) { $n += 8; $x <<= 8; }
  if (($x & (-1152921504606846976)) === 0) { $n += 4; $x <<= 4; }
  if (($x & (-4611686018427387904)) === 0) { $n += 2; $x <<= 2; }
  if (($x & PHP_INT_MIN) === 0) { $n += 1; }
  return $n;
}

function ctz64(int $x): int {
  $n = 0;
  if (($x & 0xffffffff) === 0) { $n += 32; $x = u64_shr($x, 32); }
  if (($x & 0xffff) === 0) { $n += 16; $x = u64_shr($x, 16); }
  if (($x & 0xff) === 0) { $n += 8; $x = u64_shr($x, 8); }
  if (($x & 0xf) === 0) { $n += 4; $x = u64_shr($x, 4); }
  if (($x & 0x3) === 0) { $n += 2; $x = u64_shr($x, 2); }
  if (($x & 0x1) === 0) { $n += 1; }
  return $n;
}

function put_u64_le(array &$dst, int $off, int $v): void {
  for ($i = 0; $i < 8; $i++) $dst[$off + $i] = u64_shr($v, $i * 8) & 255;
}

function get_bits(array &$pay, int $bp, int $nb): int {
  $bi = $bp >> 3;
  $sh = $bp & 7;
  $v = $pay[$bi] | ($pay[$bi + 1] << 8) | ($pay[$bi + 2] << 16);
  return ($v >> $sh) & ((1 << $nb) - 1);
}

$vm_op = array_fill(0, 16, 0);
$vm_im = array_fill(0, 16, 0);
function run_vm16(int $kh, int $kl): int {
  global $vm_op, $vm_im;
  $x = $kh ^ $kl;
  for ($i = 0; $i < 8; $i++) {
    $vm_op[$i]     = u64_shr($kh, $i * 8) & 15;
    $vm_op[$i + 8] = u64_shr($kl, $i * 8) & 15;
    $iv = u64_shr($x, $i * 4) & 255;
    $vm_im[$i] = $iv;
    $vm_im[$i + 8] = $iv;
  }
  $vm_op[15] = 15;
  $r0 = $kh; $r1 = $kl;
  $r2 = $r0 ^ u64_mul(2, C_GAMMA); $r3 = $r1 ^ u64_mul(3, C_GAMMA);
  $r4 = $r2 ^ u64_mul(4, C_GAMMA); $r5 = $r3 ^ u64_mul(5, C_GAMMA);
  $r6 = $r4 ^ u64_mul(6, C_GAMMA); $r7 = $r5 ^ u64_mul(7, C_GAMMA);
  $ip = 0;
  for ($steps = 0; $steps < 64; $steps++) {
    $o = $vm_op[$ip & 15];
    $imm = $vm_im[$ip & 15];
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

function sort128(array &$kh, array &$kl, int $m): void {
  if ($m <= 1) return;
  $q_lo = [0]; $q_hi = [$m - 1]; $sp = 1;
  while ($sp > 0) {
    $sp--;
    $lo = $q_lo[$sp]; $hi = $q_hi[$sp];
    while ($lo + 24 < $hi) {
      $mid = ($lo + $hi) >> 1;
      if (u64_ult($kh[$mid], $kh[$lo]) || ($kh[$mid] === $kh[$lo] && u64_ult($kl[$mid], $kl[$lo]))) {
        [$kh[$lo], $kh[$mid]] = [$kh[$mid], $kh[$lo]]; [$kl[$lo], $kl[$mid]] = [$kl[$mid], $kl[$lo]];
      }
      if (u64_ult($kh[$hi], $kh[$mid]) || ($kh[$hi] === $kh[$mid] && u64_ult($kl[$hi], $kl[$mid]))) {
        [$kh[$mid], $kh[$hi]] = [$kh[$hi], $kh[$mid]]; [$kl[$mid], $kl[$hi]] = [$kl[$hi], $kl[$mid]];
        if (u64_ult($kh[$mid], $kh[$lo]) || ($kh[$mid] === $kh[$lo] && u64_ult($kl[$mid], $kl[$lo]))) {
          [$kh[$lo], $kh[$mid]] = [$kh[$mid], $kh[$lo]]; [$kl[$lo], $kl[$mid]] = [$kl[$mid], $kl[$lo]];
        }
      }
      $ph = $kh[$mid]; $pl = $kl[$mid];
      $i = $lo; $j = $hi;
      while (true) {
        while (u64_ult($kh[$i], $ph) || ($kh[$i] === $ph && u64_ult($kl[$i], $pl))) $i++;
        while (u64_ult($ph, $kh[$j]) || ($kh[$j] === $ph && u64_ult($pl, $kl[$j]))) $j--;
        if ($i >= $j) break;
        [$kh[$i], $kh[$j]] = [$kh[$j], $kh[$i]]; [$kl[$i], $kl[$j]] = [$kl[$j], $kl[$i]];
        $i++; $j--;
      }
      if ($j - $lo < $hi - $j) {
        if ($j + 1 < $hi) { $q_lo[$sp] = $j + 1; $q_hi[$sp] = $hi; $sp++; }
        $hi = $j;
      } else {
        if ($lo < $j) { $q_lo[$sp] = $lo; $q_hi[$sp] = $j; $sp++; }
        $lo = $j + 1;
      }
    }
    for ($k = $lo + 1; $k <= $hi; $k++) {
      $th = $kh[$k]; $tl = $kl[$k];
      $j = $k;
      while ($j > $lo && (u64_ult($th, $kh[$j - 1]) || ($kh[$j - 1] === $th && u64_ult($tl, $kl[$j - 1])))) {
        $kh[$j] = $kh[$j - 1]; $kl[$j] = $kl[$j - 1]; $j--;
      }
      $kh[$j] = $th; $kl[$j] = $tl;
    }
  }
}

$n_frames = ($argc > 1) ? (int)$argv[1] : 262144;
$peq = [];
$seed = 0x4149454e43525543;
for ($i = 0; $i < 256; $i++) {
  $seed = u64_add($seed, C_GAMMA);
  $peq[$i] = sm64_mix($seed);
}

$key_hi = [];
$key_lo = [];
$pay = array_fill(0, 256, 0);
$dec = array_fill(0, 16, 0);
$m_valid = 0; $f_ovf = 0; $f_oob = 0; $f_tag = 0;

for ($f = 0; $f < $n_frames; $f++) {
  $seed = u64_add($seed, C_GAMMA);
  $w0 = sm64_mix($seed);
  for ($wi = 0; $wi < 31; $wi++) {
    $seed = u64_add($seed, C_GAMMA);
    put_u64_le($pay, $wi * 8, sm64_mix($seed));
  }
  $hdr_off = $w0 & 15;
  $hdr_len = 64 + (u64_shr($w0, 4) & 127);
  $hdr_tag = u64_shr($w0, 12) & 3;
  if (($f % 17) === 3) { $hdr_off = -8; $hdr_len = 24; $hdr_tag = 1; }
  elseif (($f % 19) === 5) { $hdr_off = 200; $hdr_len = 80; $hdr_tag = 2; }
  elseif (($f % 23) === 7) { $hdr_tag = 4 + ($f & 3); }

  if (u64_ult(u64_sub(U64_MAX, $hdr_len), $hdr_off)) { $f_ovf++; continue; }
  $hdr_end = u64_add($hdr_off, $hdr_len);
  if (u64_ult(248, $hdr_end)) { $f_oob++; continue; }
  if (!u64_ult($hdr_tag, 4)) { $f_tag++; continue; }

  $bp = $hdr_off * 8 + ($f & 7);
  $rans = 65536 | $pay[$hdr_off] | ($pay[$hdr_off + 1] << 8);
  $rpos = $hdr_off + 2;
  $s1 = $hdr_tag;
  for ($i = 0; $i < 16; $i++) {
    $flg = get_bits($pay, $bp, 1); $bp += 1;
    $nib = get_bits($pay, $bp, 4); $bp += 4;
    $q = ctz64($nib | 16);
    $r4 = get_bits($pay, $bp, 4); $bp += 4;
    $rice = ($q << 4) | $r4;
    $rlow = $rans & 4095;
    $sym = $rlow >> 8;
    $rans = 256 * ($rans >> 12) + ($rlow - ($sym << 8));
    while ($rans < 65536) {
      if ($rpos >= $hdr_end) $rpos = $hdr_off;
      $rans = ($rans << 8) | $pay[$rpos++];
    }
    $db = ($rice ^ ($sym << 4) ^ ($flg * 90)) & 255;
    $dec[$i] = $db;
    $s1 = u64_mul($s1, 1315423911) ^ $db ^ ($rans & 255);
  }

  $pv = U64_MAX; $mv = 0; $sc = 64; $cls = 0;
  for ($p = $hdr_off; $p < $hdr_end; $p++) {
    $b = $pay[$p];
    $eqv = $peq[$b];
    $xv = $eqv | $mv;
    $xh = (u64_add($eqv & $pv, $pv) ^ $pv) | $eqv;
    $ph = $mv | (~($xh | $pv));
    $mh = $pv & $xh;
    if ((u64_shr($ph, 63) & 1) !== 0) $sc = u64_add($sc, 1);
    elseif ((u64_shr($mh, 63) & 1) !== 0) $sc = u64_sub($sc, 1);
    $ph = ($ph << 1) | 1;
    $mh = $mh << 1;
    $pv = $mh | (~($xv | $ph));
    $mv = $ph & $xv;
    $cls = ($cls << 5) ^ $cls ^ $b ^ ($b >> 4);
  }
  $s3 = $pv ^ $mv ^ u64_mul($sc, C_GAMMA) ^ $cls;

  $shift = $pay[$hdr_off] & 7;
  $dot = 0;
  $base = $hdr_off + 2;
  for ($i = 0; $i < 16; $i++) {
    $pb = $pay[$base + $i];
    $j0 = $i * 2; $j1 = $j0 + 1;
    $a0 = ($dec[$j0 & 15] ^ (($j0 * 17) & 255)) - 128;
    $a1 = ($dec[$j1 & 15] ^ (($j1 * 17) & 255)) - 128;
    $dot = u64_add($dot, u64_mul(E2M1[$pb & 15] << $shift, $a0));
    $dot = u64_add($dot, u64_mul(E2M1[$pb >> 4] << $shift, $a1));
  }
  $qv = ($dot ^ $s1) & 65535;
  $pv4 = ($s3 ^ $hdr_len) & 65535;
  for ($step = 0; $step < 4; $step++) {
    $pv4 = u64_sub($pv4, u64_shr($qv, 2));
    $qv = u64_add(u64_add($qv, u64_shr($pv4, 1)), $dot & 63);
  }
  $s4 = $dot ^ u64_mul($qv, C_M1) ^ u64_mul($pv4, C_M2);
  $key_hi[$m_valid] = $s1 ^ $s3;
  $key_lo[$m_valid] = $s4 ^ (($f << 32) | $hdr_len);
  $m_valid++;
}

$f_cyc = 0; $s5_gh = 0;
if ($m_valid > 0) {
  $g_next = [];
  $g_state = array_fill(0, $m_valid, 0);
  $g_stk = [];
  for ($k = 0; $k < $m_valid; $k++) $g_next[$k] = u64_mod($key_hi[$k] ^ $key_lo[$k], $m_valid);
  for ($u = 0; $u < $m_valid; $u++) {
    if ($g_state[$u] === 0) {
      $sp = 0; $cur = $u;
      while ($g_state[$cur] === 0) {
        $g_state[$cur] = 1;
        $g_stk[$sp++] = $cur;
        $cur = $g_next[$cur];
      }
      if ($g_state[$cur] === 1) {
        $cnode = $cur; $clen = 0;
        while (true) {
          $clen++;
          $s5_gh = u64_add($s5_gh, u64_mul($cnode, C_GAMMA));
          $cnode = $g_next[$cnode];
          if ($cnode === $cur) break;
        }
        $f_cyc += $clen;
      }
      while ($sp > 0) $g_state[$g_stk[--$sp]] = 2;
    }
  }
  sort128($key_hi, $key_lo, $m_valid);
}

$s6_xor = 0;
for ($k = 0; $k < $m_valid; $k++) {
  $vo = run_vm16($key_hi[$k], $key_lo[$k]);
  $key_lo[$k] ^= $vo;
  $s6_xor ^= $vo;
}

$n_blks = intdiv($m_valid + 63, 64);
$sh_leaf = array_fill(0, 64 + $n_blks * 32, 0);
put_u64_le($sh_leaf, 0,  $n_frames);
put_u64_le($sh_leaf, 8,  $m_valid);
put_u64_le($sh_leaf, 16, $f_ovf);
put_u64_le($sh_leaf, 24, $f_oob);
put_u64_le($sh_leaf, 32, $f_tag);
put_u64_le($sh_leaf, 40, $f_cyc);
put_u64_le($sh_leaf, 48, $s5_gh);
put_u64_le($sh_leaf, 56, $s6_xor);

$blk = array_fill(0, 1024, 0);
for ($b = 0; $b < $n_blks; $b++) {
  $base = $b * 64;
  for ($j = 0; $j < 64; $j++) {
    $idx = $base + $j;
    if ($idx < $m_valid) {
      put_u64_le($blk, $j * 16,     $key_hi[$idx]);
      put_u64_le($blk, $j * 16 + 8, $key_lo[$idx]);
    } else {
      for ($z = 0; $z < 16; $z++) $blk[$j * 16 + $z] = 0;
    }
  }
  sha256_bytes($blk, 1024, $sh_leaf, 64 + $b * 32);
}

$root = array_fill(0, 32, 0);
sha256_bytes($sh_leaf, count($sh_leaf), $root, 0);
$hex = '';
for ($i = 0; $i < 32; $i++) $hex .= sprintf('%02x', $root[$i]);
printf("AIEN_CRUCIBLE v1 n=%d valid=%d ovf=%d oob=%d tag=%d cyc=%d root=%s\n",
  $n_frames, $m_valid, $f_ovf, $f_oob, $f_tag, $f_cyc, $hex);
