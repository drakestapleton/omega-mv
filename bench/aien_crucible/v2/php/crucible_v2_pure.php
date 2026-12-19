<?php
// AIEN Crucible v2.0 - PHP 8.4 pure mode (zero algorithmic stdlib, zero external packages).
// Allowed primitives: PHP built-ins + minimal OS primitives (clock, pcntl_fork/shmop/sysvsem,
// stream_socket_server/pair/select, file open/read/write/fsync/rename/stat/unlink, argv/env/stdout).
// Run: php crucible_v2_pure.php [--mod M01..M14|all] [--profile quick|standard|stress]
//      [--mode pure|stdlib] [--seed <hex>] [--threads <T>] [--io tcp|pipe]
//      [--fsync on|off] [--ct-check] [--mem-limit <MiB>] [--verify-only]
// Mutant negative control: MUTANT_MOD=Mxx env var.
declare(strict_types=1);

const U64_MAX = -1;                   // 0xffffffffffffffff
const C_GAMMA = -7046029254386353131; // 0x9e3779b97f4a7c15
const C_SUBM  = -3263063321952948589; // 0xd2b74407b1ce6e93
const C_M1    = -4658895280553007687; // 0xbf58476d1ce4e5b9
const C_M2    = -7723592293110705685; // 0x94d049bb133111eb
const E2M1    = [0,2,4,6,8,12,16,24, 0,-2,-4,-6,-8,-12,-16,-24];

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

// ---- Exact unsigned 64-bit arithmetic on PHP signed 64-bit int ----
function u64_shr(int $x, int $n): int {
  if ($n === 0) return $x;
  if ($n >= 64) return 0;
  return ($x >> $n) & (0x7fffffffffffffff >> ($n - 1));
}
function u64_shl(int $x, int $n): int {
  if ($n === 0) return $x;
  if ($n >= 64) return 0;
  return $x << $n;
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
function u64_mod_pos(int $x, int $m): int {
  if ($x >= 0) return $x % $m;
  $half = ($x >> 1) & 0x7fffffffffffffff;
  return ((($half % $m) * 2) + ($x & 1)) % $m;
}
function u64_divmod_u64(int $a, int $b): array {
  // Returns [quot, rem] unsigned 64-bit; caller ensures $b !== 0.
  if ($a >= 0 && $b > 0) return [intdiv($a, $b), $a % $b];
  if ($b < 0) {
    if (u64_ult($a, $b)) return [0, $a];
    return [1, u64_sub($a, $b)];
  }
  // $a < 0 (high bit set), $b > 0
  $q = 0; $r = 0;
  for ($i = 63; $i >= 0; $i--) {
    $r = ($r << 1) | (u64_shr($a, $i) & 1);
    if (!u64_ult($r, $b)) {
      $r = u64_sub($r, $b);
      $q |= (1 << $i);
    }
  }
  return [$q, $r];
}
function u64_hex16(int $x): string {
  return sprintf('%08x%08x', u64_shr($x, 32) & 0xffffffff, $x & 0xffffffff);
}
function u64_parse_hex(string $s): int {
  $s = trim($s);
  if (strlen($s) >= 2 && $s[0] === '0' && ($s[1] === 'x' || $s[1] === 'X')) {
    $s = substr($s, 2);
  }
  $s = str_pad(strtolower($s), 16, '0', STR_PAD_LEFT);
  $hi = hexdec(substr($s, 0, 8));
  $lo = hexdec(substr($s, 8, 8));
  return (($hi & 0xffffffff) << 32) | ($lo & 0xffffffff);
}
function rotl32(int $x, int $n): int {
  $x &= 0xffffffff;
  return (($x << $n) | ($x >> (32 - $n))) & 0xffffffff;
}
function rotr32(int $x, int $n): int {
  $x &= 0xffffffff;
  return (($x >> $n) | ($x << (32 - $n))) & 0xffffffff;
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

function sm64_mix(int $z): int {
  $z = u64_mul($z ^ u64_shr($z, 30), C_M1);
  $z = u64_mul($z ^ u64_shr($z, 27), C_M2);
  return $z ^ u64_shr($z, 31);
}
function sm64_next(int &$s): int {
  $s = u64_add($s, C_GAMMA);
  return sm64_mix($s);
}
function mod_seed(int $seed, int $id): int {
  if ($id === 1) return $seed;
  return sm64_mix($seed ^ u64_mul($id, C_GAMMA));
}

function pack_u32_le(int $v): string { return pack('V', $v & 0xffffffff); }
function pack_u64_le(int $v): string { return pack('P', $v); }
function pack_len_bytes(string $b): string { return pack('V', strlen($b)) . $b; }

// ---- Pure FIPS 180-4 SHA-256 (streaming) ----
final class PureSha256 {
  private array $h;
  private string $buf = '';
  private int $totalLen = 0;

  public function __construct() {
    $this->h = [0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19];
  }
  private function compress(string $block, int $off): void {
    $w = [];
    for ($i = 0; $i < 16; $i++) {
      $o = $off + ($i << 2);
      $w[$i] = (ord($block[$o]) << 24) | (ord($block[$o+1]) << 16) | (ord($block[$o+2]) << 8) | ord($block[$o+3]);
    }
    for ($i = 16; $i < 64; $i++) {
      $w15 = $w[$i - 15]; $w2 = $w[$i - 2];
      $s0 = rotr32($w15, 7) ^ rotr32($w15, 18) ^ ($w15 >> 3);
      $s1 = rotr32($w2, 17) ^ rotr32($w2, 19) ^ ($w2 >> 10);
      $w[$i] = ($w[$i - 16] + $s0 + $w[$i - 7] + $s1) & 0xffffffff;
    }
    [$a,$b,$c,$d,$e,$f,$g,$hv] = $this->h;
    for ($i = 0; $i < 64; $i++) {
      $s1 = rotr32($e, 6) ^ rotr32($e, 11) ^ rotr32($e, 25);
      $ch = ($e & $f) ^ ((~$e & 0xffffffff) & $g);
      $t1 = ($hv + $s1 + $ch + SH_K[$i] + $w[$i]) & 0xffffffff;
      $s0 = rotr32($a, 2) ^ rotr32($a, 13) ^ rotr32($a, 22);
      $maj = ($a & $b) ^ ($a & $c) ^ ($b & $c);
      $t2 = ($s0 + $maj) & 0xffffffff;
      $hv = $g; $g = $f; $f = $e; $e = ($d + $t1) & 0xffffffff;
      $d = $c; $c = $b; $b = $a; $a = ($t1 + $t2) & 0xffffffff;
    }
    $this->h[0] = ($this->h[0] + $a) & 0xffffffff;
    $this->h[1] = ($this->h[1] + $b) & 0xffffffff;
    $this->h[2] = ($this->h[2] + $c) & 0xffffffff;
    $this->h[3] = ($this->h[3] + $d) & 0xffffffff;
    $this->h[4] = ($this->h[4] + $e) & 0xffffffff;
    $this->h[5] = ($this->h[5] + $f) & 0xffffffff;
    $this->h[6] = ($this->h[6] + $g) & 0xffffffff;
    $this->h[7] = ($this->h[7] + $hv) & 0xffffffff;
  }
  public function update(string $data): void {
    $len = strlen($data);
    if ($len === 0) return;
    $this->totalLen += $len;
    $this->buf .= $data;
    $blen = strlen($this->buf);
    $off = 0;
    while ($blen - $off >= 64) {
      $this->compress($this->buf, $off);
      $off += 64;
    }
    if ($off > 0) $this->buf = substr($this->buf, $off);
  }
  public function finalizeRaw(): string {
    $rem = strlen($this->buf);
    $pad = $this->buf . "\x80";
    $padLen = (($rem + 9) <= 64) ? (64 - $rem - 9) : (128 - $rem - 9);
    if ($padLen > 0) $pad .= str_repeat("\x00", $padLen);
    $bits = $this->totalLen * 8;
    $pad .= pack('NN', u64_shr($bits, 32) & 0xffffffff, $bits & 0xffffffff);
    $n = strlen($pad);
    for ($off = 0; $off < $n; $off += 64) {
      $this->compress($pad, $off);
    }
    return pack('N8', ...$this->h);
  }
  public static function raw(string $data): string {
    $h = new self();
    $h->update($data);
    return $h->finalizeRaw();
  }
  public static function hex(string $data): string {
    return bin2hex(self::raw($data));
  }
}

// ---- Pure CRC32C (Castagnoli 0x82F63B78) ----
$GLOBALS['CRC32C_TBL'] = null;
function pure_crc32c(string $data): int {
  if ($GLOBALS['CRC32C_TBL'] === null) {
    $tbl = [];
    for ($i = 0; $i < 256; $i++) {
      $c = $i;
      for ($j = 0; $j < 8; $j++) {
        $c = ($c & 1) ? (($c >> 1) ^ 0x82f63b78) : ($c >> 1);
      }
      $tbl[$i] = $c & 0xffffffff;
    }
    $GLOBALS['CRC32C_TBL'] = $tbl;
  }
  $tbl = $GLOBALS['CRC32C_TBL'];
  $c = 0xffffffff;
  $n = strlen($data);
  for ($i = 0; $i < $n; $i++) {
    $c = $tbl[($c ^ ord($data[$i])) & 0xff] ^ (($c >> 8) & 0x00ffffff);
  }
  return ($c ^ 0xffffffff) & 0xffffffff;
}

// ---- Canonical IEEE-754 float helpers ----
function f32_from_bits(int $bits): float { return unpack('g', pack('V', $bits & 0xffffffff))[1]; }
function f32_round(float $x): float { return unpack('g', pack('g', $x))[1]; }
function canon_f32_bits(float $x): int {
  if (is_nan($x)) return 0x7fc00000;
  return unpack('V', pack('g', $x))[1] & 0xffffffff;
}
function f64_from_bits(int $bits): float { return unpack('e', pack('P', $bits))[1]; }
function canon_f64_bits(float $x): int {
  if (is_nan($x)) return 0x7ff8000000000000;
  return unpack('P', pack('e', $x))[1];
}

// ---- Pure merge sort helper (avoids stdlib sort/usort in pure mode) ----
function pure_msort(array &$arr, callable $cmp): void {
  $n = count($arr);
  if ($n <= 1) return;
  $tmp = $arr;
  for ($w = 1; $w < $n; $w <<= 1) {
    for ($l = 0; $l < $n; $l += ($w << 1)) {
      $m = min($l + $w, $n);
      $r = min($l + ($w << 1), $n);
      $i = $l; $j = $m; $k = $l;
      while ($i < $m && $j < $r) {
        if ($cmp($arr[$i], $arr[$j]) <= 0) $tmp[$k++] = $arr[$i++];
        else $tmp[$k++] = $arr[$j++];
      }
      while ($i < $m) $tmp[$k++] = $arr[$i++];
      while ($j < $r) $tmp[$k++] = $arr[$j++];
    }
    $swap = $arr; $arr = $tmp; $tmp = $swap;
  }
}

function now_ms(): float { return hrtime(true) / 1e6; }

function profile_id(string $profile): int {
  if ($profile === 'quick') return 0;
  if ($profile === 'standard') return 1;
  return 2;
}

// ---- M01: Bit-Level Core (v1.0 Exact) ----
function m01_get_bits(array &$pay, int $bp, int $nb): int {
  $bi = $bp >> 3; $sh = $bp & 7;
  $v = $pay[$bi] | ($pay[$bi + 1] << 8) | ($pay[$bi + 2] << 16);
  return ($v >> $sh) & ((1 << $nb) - 1);
}
function m01_run_vm16(int $kh, int $kl): int {
  $op = []; $im = [];
  $x = $kh ^ $kl;
  for ($i = 0; $i < 8; $i++) {
    $op[$i]     = u64_shr($kh, $i * 8) & 15;
    $op[$i + 8] = u64_shr($kl, $i * 8) & 15;
    $iv = u64_shr($x, $i * 4) & 255;
    $im[$i] = $iv; $im[$i + 8] = $iv;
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
function m01_sort128(array &$kh, array &$kl, int $m): void {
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
      $th = $kh[$k]; $tl = $kl[$k]; $j = $k;
      while ($j > $lo && (u64_ult($th, $kh[$j - 1]) || ($kh[$j - 1] === $th && u64_ult($tl, $kl[$j - 1])))) {
        $kh[$j] = $kh[$j - 1]; $kl[$j] = $kl[$j - 1]; $j--;
      }
      $kh[$j] = $th; $kl[$j] = $tl;
    }
  }
}
function run_m01(int $seed, string $profile, string $mutant): array {
  $n_frames = ($profile === 'quick') ? 4096 : (($profile === 'standard') ? 262144 : 4194304);
  $s = mod_seed($seed, 1);
  $peq = [];
  for ($i = 0; $i < 256; $i++) $peq[$i] = sm64_next($s);
  $key_hi = []; $key_lo = [];
  $pay = array_fill(0, 256, 0);
  $dec = array_fill(0, 16, 0);
  $m_valid = 0; $f_ovf = 0; $f_oob = 0; $f_tag = 0;
  $mut = ($mutant === 'M01');

  for ($f = 0; $f < $n_frames; $f++) {
    $w0 = sm64_next($s);
    for ($wi = 0; $wi < 31; $wi++) {
      $v = sm64_next($s);
      $o = $wi * 8;
      for ($bi = 0; $bi < 8; $bi++) $pay[$o + $bi] = u64_shr($v, $bi * 8) & 255;
    }
    $hdr_off = $w0 & 15;
    $hdr_len = 64 + (u64_shr($w0, 4) & 127);
    $hdr_tag = u64_shr($w0, 12) & 3;
    if (($f % 17) === 3) { $hdr_off = -8; $hdr_len = 24; $hdr_tag = 1; }
    elseif (($f % 19) === 5) { $hdr_off = 200; $hdr_len = 80; $hdr_tag = 2; }
    elseif (($f % 23) === 7) { $hdr_tag = 4 + ($f & 3); }

    if (!$mut) {
      if (u64_ult(u64_sub(U64_MAX, $hdr_len), $hdr_off)) { $f_ovf++; continue; }
    }
    $hdr_end = u64_add($hdr_off, $hdr_len);
    if (u64_ult(248, $hdr_end)) { $f_oob++; continue; }
    if (!u64_ult($hdr_tag, 4)) { $f_tag++; continue; }
    if ($mut && $hdr_off < 0) $hdr_off = 0; // avoid PHP negative array offset crash

    $bp = $hdr_off * 8 + ($f & 7);
    $rans = 65536 | $pay[$hdr_off] | ($pay[$hdr_off + 1] << 8);
    $rpos = $hdr_off + 2;
    $s1 = $hdr_tag;
    for ($i = 0; $i < 16; $i++) {
      $flg = m01_get_bits($pay, $bp, 1); $bp += 1;
      $nib = m01_get_bits($pay, $bp, 4); $bp += 4;
      $q = ctz64($nib | 16);
      $r4 = m01_get_bits($pay, $bp, 4); $bp += 4;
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
    $dot = 0; $base = $hdr_off + 2;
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
    $g_next = []; $g_state = array_fill(0, $m_valid, 0); $g_stk = [];
    for ($k = 0; $k < $m_valid; $k++) $g_next[$k] = u64_mod_pos($key_hi[$k] ^ $key_lo[$k], $m_valid);
    for ($u = 0; $u < $m_valid; $u++) {
      if ($g_state[$u] === 0) {
        $sp = 0; $cur = $u;
        while ($g_state[$cur] === 0) {
          $g_state[$cur] = 1; $g_stk[$sp++] = $cur; $cur = $g_next[$cur];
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
    m01_sort128($key_hi, $key_lo, $m_valid);
  }
  $s6_xor = 0;
  for ($k = 0; $k < $m_valid; $k++) {
    $vo = m01_run_vm16($key_hi[$k], $key_lo[$k]);
    $key_lo[$k] ^= $vo;
    $s6_xor ^= $vo;
  }
  $n_blks = intdiv($m_valid + 63, 64);
  $hdr = pack('P8', $n_frames, $m_valid, $f_ovf, $f_oob, $f_tag, $f_cyc, $s5_gh, $s6_xor);
  $merkle = new PureSha256();
  $merkle->update($hdr);
  for ($b = 0; $b < $n_blks; $b++) {
    $base = $b * 64;
    $blk = '';
    for ($j = 0; $j < 64; $j++) {
      $idx = $base + $j;
      if ($idx < $m_valid) $blk .= pack('PP', $key_hi[$idx], $key_lo[$idx]);
      else $blk .= "\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00";
    }
    $merkle->update(PureSha256::raw($blk));
  }
  $hex = bin2hex($merkle->finalizeRaw());
  $status = $mut ? 'DISQUALIFIED_OVF' : 'EXACT';
  return [
    'n' => $n_frames, 'status' => $status, 'hash' => $hex,
    'metrics' => "valid=$m_valid,ovf=$f_ovf,oob=$f_oob,tag=$f_tag,cyc=$f_cyc,v1_root=$hex"
  ];
}

// ---- M02: Pure UTF-8, JSON & HTTP/1.1 Parser ----
function pure_utf8_valid(string $s): bool {
  $n = strlen($s);
  $i = 0;
  while ($i < $n) {
    $b = ord($s[$i]);
    if ($b < 0x80) { $i++; continue; }
    if ($b >= 0xc2 && $b <= 0xdf) {
      if ($i + 1 >= $n) return false;
      $b1 = ord($s[$i + 1]);
      if (($b1 & 0xc0) !== 0x80) return false;
      $i += 2;
    } elseif ($b >= 0xe0 && $b <= 0xef) {
      if ($i + 2 >= $n) return false;
      $b1 = ord($s[$i + 1]); $b2 = ord($s[$i + 2]);
      if (($b1 & 0xc0) !== 0x80 || ($b2 & 0xc0) !== 0x80) return false;
      if ($b === 0xe0 && $b1 < 0xa0) return false; // overlong
      if ($b === 0xed && $b1 >= 0xa0) return false; // surrogate U+D800..U+DFFF
      $i += 3;
    } elseif ($b >= 0xf0 && $b <= 0xf4) {
      if ($i + 3 >= $n) return false;
      $b1 = ord($s[$i + 1]); $b2 = ord($s[$i + 2]); $b3 = ord($s[$i + 3]);
      if (($b1 & 0xc0) !== 0x80 || ($b2 & 0xc0) !== 0x80 || ($b3 & 0xc0) !== 0x80) return false;
      if ($b === 0xf0 && $b1 < 0x90) return false; // overlong
      if ($b === 0xf4 && $b1 > 0x8f) return false; // > U+10FFFF
      $i += 4;
    } else {
      return false;
    }
  }
  return true;
}
function encode_utf8_cp(int $cp): string {
  if ($cp < 0x80) return chr($cp);
  if ($cp < 0x800) return chr(0xc0 | ($cp >> 6)) . chr(0x80 | ($cp & 0x3f));
  if ($cp < 0x10000) return chr(0xe0 | ($cp >> 12)) . chr(0x80 | (($cp >> 6) & 0x3f)) . chr(0x80 | ($cp & 0x3f));
  return chr(0xf0 | ($cp >> 18)) . chr(0x80 | (($cp >> 12) & 0x3f)) . chr(0x80 | (($cp >> 6) & 0x3f)) . chr(0x80 | ($cp & 0x3f));
}
final class PureJsonParser {
  private string $s;
  private int $n;
  private int $pos = 0;
  private bool $ok = true;
  private bool $allowBadUtf8;

  public function __construct(string $s, bool $allowBadUtf8 = false) {
    $this->s = $s; $this->n = strlen($s); $this->allowBadUtf8 = $allowBadUtf8;
  }
  public function parse(): array {
    if (!$this->allowBadUtf8 && !pure_utf8_valid($this->s)) return [false, null];
    $this->skipWs();
    $v = $this->parseValue(0);
    if (!$this->ok) return [false, null];
    $this->skipWs();
    if ($this->pos !== $this->n) return [false, null];
    return [true, $v];
  }
  private function skipWs(): void {
    while ($this->pos < $this->n) {
      $c = $this->s[$this->pos];
      if ($c === ' ' || $c === "\t" || $c === "\r" || $c === "\n") $this->pos++;
      else break;
    }
  }
  private function parseHex4(): int {
    if ($this->pos + 4 > $this->n) { $this->ok = false; return -1; }
    $val = 0;
    for ($i = 0; $i < 4; $i++) {
      $b = ord($this->s[$this->pos++]);
      if ($b >= 48 && $b <= 57) $d = $b - 48;
      elseif ($b >= 65 && $b <= 70) $d = $b - 55;
      elseif ($b >= 97 && $b <= 102) $d = $b - 87;
      else { $this->ok = false; return -1; }
      $val = ($val << 4) | $d;
    }
    return $val;
  }
  private function parseString(): string {
    if ($this->pos >= $this->n || $this->s[$this->pos] !== '"') { $this->ok = false; return ''; }
    $this->pos++;
    $out = '';
    while ($this->pos < $this->n) {
      $c = $this->s[$this->pos++];
      if ($c === '"') return $out;
      if ($c === '\\') {
        if ($this->pos >= $this->n) { $this->ok = false; return ''; }
        $e = $this->s[$this->pos++];
        switch ($e) {
          case '"': $out .= '"'; break;
          case '\\': $out .= '\\'; break;
          case '/': $out .= '/'; break;
          case 'b': $out .= "\x08"; break;
          case 'f': $out .= "\x0c"; break;
          case 'n': $out .= "\n"; break;
          case 'r': $out .= "\r"; break;
          case 't': $out .= "\t"; break;
          case 'u':
            $u1 = $this->parseHex4();
            if (!$this->ok) return '';
            if ($u1 >= 0xd800 && $u1 <= 0xdbff) {
              if ($this->pos + 2 > $this->n || $this->s[$this->pos] !== '\\' || $this->s[$this->pos + 1] !== 'u') {
                $this->ok = false; return '';
              }
              $this->pos += 2;
              $u2 = $this->parseHex4();
              if (!$this->ok || $u2 < 0xdc00 || $u2 > 0xdfff) { $this->ok = false; return ''; }
              $cp = 0x10000 + (($u1 - 0xd800) << 10) + ($u2 - 0xdc00);
              $out .= encode_utf8_cp($cp);
            } elseif ($u1 >= 0xdc00 && $u1 <= 0xdfff) {
              $this->ok = false; return '';
            } else {
              $out .= encode_utf8_cp($u1);
            }
            break;
          default: $this->ok = false; return '';
        }
      } else {
        if (ord($c) < 0x20) { $this->ok = false; return ''; }
        $out .= $c;
      }
    }
    $this->ok = false;
    return '';
  }
  private function parseInt(): int {
    $start = $this->pos;
    $neg = false;
    if ($this->pos < $this->n && $this->s[$this->pos] === '-') { $neg = true; $this->pos++; }
    if ($this->pos >= $this->n) { $this->ok = false; return 0; }
    $d0 = ord($this->s[$this->pos]);
    if ($d0 < 48 || $d0 > 57) { $this->ok = false; return 0; }
    if ($d0 === 48) {
      $this->pos++;
      if ($this->pos < $this->n) {
        $d1 = ord($this->s[$this->pos]);
        if ($d1 >= 48 && $d1 <= 57) { $this->ok = false; return 0; }
      }
      return 0;
    }
    $val = 0;
    while ($this->pos < $this->n) {
      $d = ord($this->s[$this->pos]);
      if ($d >= 48 && $d <= 57) { $val = $val * 10 + ($d - 48); $this->pos++; }
      else break;
    }
    return $neg ? -$val : $val;
  }
  private function parseValue(int $depth): array {
    if ($this->pos >= $this->n) { $this->ok = false; return ['n']; }
    $c = $this->s[$this->pos];
    if ($c === '{') {
      if ($depth + 1 > 64) { $this->ok = false; return ['n']; }
      $this->pos++;
      $pairs = [];
      $this->skipWs();
      if ($this->pos < $this->n && $this->s[$this->pos] === '}') { $this->pos++; return ['o', $pairs]; }
      while (true) {
        $this->skipWs();
        $k = $this->parseString();
        if (!$this->ok) return ['n'];
        $this->skipWs();
        if ($this->pos >= $this->n || $this->s[$this->pos] !== ':') { $this->ok = false; return ['n']; }
        $this->pos++;
        $this->skipWs();
        $v = $this->parseValue($depth + 1);
        if (!$this->ok) return ['n'];
        $pairs[] = [$k, $v];
        $this->skipWs();
        if ($this->pos >= $this->n) { $this->ok = false; return ['n']; }
        $sep = $this->s[$this->pos++];
        if ($sep === '}') break;
        if ($sep !== ',') { $this->ok = false; return ['n']; }
      }
      return ['o', $pairs];
    }
    if ($c === '[') {
      if ($depth + 1 > 64) { $this->ok = false; return ['n']; }
      $this->pos++;
      $elems = [];
      $this->skipWs();
      if ($this->pos < $this->n && $this->s[$this->pos] === ']') { $this->pos++; return ['a', $elems]; }
      while (true) {
        $this->skipWs();
        $v = $this->parseValue($depth + 1);
        if (!$this->ok) return ['n'];
        $elems[] = $v;
        $this->skipWs();
        if ($this->pos >= $this->n) { $this->ok = false; return ['n']; }
        $sep = $this->s[$this->pos++];
        if ($sep === ']') break;
        if ($sep !== ',') { $this->ok = false; return ['n']; }
      }
      return ['a', $elems];
    }
    if ($c === '"') {
      $str = $this->parseString();
      return ['s', $str];
    }
    if ($c === 't' && substr($this->s, $this->pos, 4) === 'true') { $this->pos += 4; return ['b', true]; }
    if ($c === 'f' && substr($this->s, $this->pos, 5) === 'false') { $this->pos += 5; return ['b', false]; }
    if ($c === 'n' && substr($this->s, $this->pos, 4) === 'null') { $this->pos += 4; return ['n']; }
    if ($c === '-' || ($c >= '0' && $c <= '9')) return ['i', $this->parseInt()];
    $this->ok = false;
    return ['n'];
  }
}
function json_canon_feed(PureSha256 $h, array $node): void {
  switch ($node[0]) {
    case 'n': $h->update("\x00"); break;
    case 'b': $h->update($node[1] ? "\x01\x01" : "\x01\x00"); break;
    case 'i': $h->update("\x02" . pack('P', $node[1])); break;
    case 's': $h->update("\x03" . pack('V', strlen($node[1])) . $node[1]); break;
    case 'a':
      $h->update("\x04" . pack('V', count($node[1])));
      foreach ($node[1] as $el) json_canon_feed($h, $el);
      break;
    case 'o':
      $pairs = $node[1];
      pure_msort($pairs, function($a, $b) { return strcmp($a[0], $b[0]); });
      $h->update("\x05" . pack('V', count($pairs)));
      foreach ($pairs as $p) {
        $h->update("\x03" . pack('V', strlen($p[0])) . $p[0]);
        json_canon_feed($h, $p[1]);
      }
      break;
  }
}
function ascii_lower(string $s): string {
  $n = strlen($s);
  $out = $s;
  for ($i = 0; $i < $n; $i++) {
    $b = ord($out[$i]);
    if ($b >= 65 && $b <= 90) $out[$i] = chr($b + 32);
  }
  return $out;
}
function trim_ows(string $s): string {
  $l = 0; $r = strlen($s);
  while ($l < $r && ($s[$l] === ' ' || $s[$l] === "\t")) $l++;
  while ($r > $l && ($s[$r - 1] === ' ' || $s[$r - 1] === "\t")) $r--;
  return substr($s, $l, $r - $l);
}
function is_http_tchar(int $b): bool {
  if (($b >= 48 && $b <= 57) || ($b >= 65 && $b <= 90) || ($b >= 97 && $b <= 122)) return true;
  return str_contains("!#$%&'*+-.^_`|~", chr($b));
}
function pure_parse_http(string $msg): ?array {
  $n = strlen($msg);
  if ($n < 4 || substr($msg, -4) !== "\r\n\r\n") return null;
  $lines = explode("\r\n", substr($msg, 0, -4));
  if (count($lines) < 1) return null;
  foreach ($lines as $ln) { if (str_contains($ln, "\n") || str_contains($ln, "\r")) return null; }
  $parts = explode(' ', $lines[0]);
  if (count($parts) !== 3 || $parts[0] === '' || $parts[1] === '' || !str_starts_with($parts[2], 'HTTP/1.')) return null;
  $hdrs = [];
  $seen_cl = null;
  for ($i = 1; $i < count($lines); $i++) {
    $pos = strpos($lines[$i], ':');
    if ($pos === false || $pos === 0) return null;
    $raw_k = substr($lines[$i], 0, $pos);
    $kn = strlen($raw_k);
    for ($j = 0; $j < $kn; $j++) {
      if (!is_http_tchar(ord($raw_k[$j]))) return null;
    }
    $k = ascii_lower($raw_k);
    $v = trim_ows(substr($lines[$i], $pos + 1));
    if ($k === 'content-length') {
      if ($seen_cl !== null && $seen_cl !== $v) return null;
      $seen_cl = $v;
    }
    $hdrs[] = [$k, $v];
  }
  return [$parts[0], $parts[1], $parts[2], $hdrs];
}
function m02_bad_json_corpus(): array {
  return [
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
}
function m02_bad_http_corpus(): array {
  return [
    "GET / HTTP/1.1\nHost: a\n\n",
    "GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n",
    "GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n",
    "GET /\r\n\r\n"
  ];
}
function run_m02(int $seed, string $profile, string $mutant): array {
  $n_docs = ($profile === 'quick') ? 256 : (($profile === 'standard') ? 4096 : 65536);
  $n_http = $n_docs;
  $s = mod_seed($seed, 2);
  $h_json = new PureSha256();
  $escs = ['hi\\n\\t\\"q\\"', 'caf\\u00e9', 'g\\uD83D\\uDE00k', '\\u4E2D\\u6587', 'a\\\\b\\/c\\u0041'];
  $mut = ($mutant === 'M02');

  for ($i = 0; $i < $n_docs; $i++) {
    $d = 1 + ($i % 64);
    $n_wrap = ($d >= 2) ? ($d - 2) : 0;
    $r_i32 = u64_mod_pos(sm64_next($s), 200001) - 100000;
    $nested = str_repeat('{"n":', $n_wrap) . '{"v":' . $r_i32 . '}' . str_repeat('}', $n_wrap);
    $n_vals = 4 + (sm64_next($s) & 7);
    $arr = [];
    for ($j = 0; $j < $n_vals; $j++) {
      $k = sm64_next($s) & 7;
      if ($k === 0) $arr[] = 'null';
      elseif ($k === 1) $arr[] = 'true';
      elseif ($k === 2) $arr[] = 'false';
      else $arr[] = (string)(u64_mod_pos(sm64_next($s), 1999999) - 999999);
    }
    $ok_str = (($i & 1) === 0) ? 'true' : 'false';
    $doc = '{"id":' . $i . ',"nest":' . $nested . ',"arr":[' . implode(',', $arr) . '],"txt":"' . $escs[$i % 5] . '","ok":' . $ok_str . ',"nil":null}';
    $p = new PureJsonParser($doc, false);
    [$ok, $val] = $p->parse();
    if (!$ok) return ['n' => $n_docs, 'status' => 'DISQUALIFIED_UTF8', 'hash' => str_repeat('0', 64), 'metrics' => 'err=valid_doc_fail'];
    json_canon_feed($h_json, $val);
  }
  $bad_rej = 0; $bad_acc = 0;
  foreach (m02_bad_json_corpus() as $idx => $bad) {
    $allow = ($mut && $idx === 0);
    if ($allow) { $bad_acc++; continue; }
    $p = new PureJsonParser($bad, false);
    [$ok, $_] = $p->parse();
    if ($ok) $bad_acc++; else $bad_rej++;
  }
  $h_http = new PureSha256();
  for ($i = 0; $i < $n_http; $i++) {
    $qhex = sprintf('%08x', sm64_next($s) & 0xffffffff);
    $n_hdr = 4 + u64_mod_pos(sm64_next($s), 5);
    $req = "GET /api/v2/item/$i?q=$qhex HTTP/1.1\r\n";
    for ($hi = 0; $hi < $n_hdr; $hi++) {
      if ($hi === 0) $req .= "Host: crucible.local\r\n";
      elseif ($hi === 1) $req .= 'Content-Length: ' . (($i * 17) & 4095) . "\r\n";
      elseif ($hi === 2) $req .= "User-Agent: AIEN/2.0\r\n";
      elseif ($hi === 3) {
        $th = u64_hex16(sm64_next($s));
        $req .= ((($i & 1) === 0) ? 'X-Trace-Id' : 'x-trace-id') . ":  $th\t\r\n";
      } elseif ($hi === 4) $req .= 'Connection: ' . ((($i & 1) === 0) ? 'keep-alive' : 'close') . "\r\n";
      elseif ($hi === 5) $req .= "Accept: application/json\r\n";
      elseif ($hi === 6) $req .= 'X-Shard: ' . ($i & 15) . "\r\n";
      else $req .= "Cache-Control: no-cache\r\n";
    }
    $req .= "\r\n";
    $parsed = pure_parse_http($req);
    if ($parsed === null) return ['n' => $n_docs, 'status' => 'DISQUALIFIED_UTF8', 'hash' => str_repeat('0', 64), 'metrics' => 'err=valid_http_fail'];
    [$m, $t, $v, $hdrs] = $parsed;
    pure_msort($hdrs, function($a, $b) {
      $c = strcmp($a[0], $b[0]);
      return $c !== 0 ? $c : strcmp($a[1], $b[1]);
    });
    $h_http->update(pack_len_bytes($m) . pack_len_bytes($t) . pack_len_bytes($v) . pack('V', count($hdrs)));
    foreach ($hdrs as $kv) $h_http->update(pack_len_bytes($kv[0]) . pack_len_bytes($kv[1]));
  }
  $http_bad_rej = 0; $http_bad_acc = 0;
  foreach (m02_bad_http_corpus() as $bad) {
    if (pure_parse_http($bad) !== null) $http_bad_acc++; else $http_bad_rej++;
  }
  $hash = PureSha256::hex(
    pack('V6', $n_docs, $n_http, $bad_rej, $bad_acc, $http_bad_rej, $http_bad_acc)
    . $h_json->finalizeRaw() . $h_http->finalizeRaw()
  );
  $status = ($bad_rej === 32 && $bad_acc === 0 && $http_bad_rej === 4 && $http_bad_acc === 0) ? 'EXACT' : 'DISQUALIFIED_UTF8';
  return [
    'n' => $n_docs, 'status' => $status, 'hash' => $hash,
    'metrics' => "docs=$n_docs,http=$n_http,utf8_rej=$bad_rej/32,http_rej=$http_bad_rej/4"
  ];
}

// ---- M03: Pure Open-Addressing HashMap, B-Tree (B=16), LRU Cache ----
final class PureHashMap {
  private array $keys;
  private array $vals;
  private array $state; // 0=empty, 1=used, 2=tomb
  private int $cap;
  private int $len = 0;
  private int $tombs = 0;

  public function __construct(int $cap = 16) {
    $this->cap = $cap;
    $this->keys = array_fill(0, $cap, 0);
    $this->vals = array_fill(0, $cap, 0);
    $this->state = array_fill(0, $cap, 0);
  }
  public function len(): int { return $this->len; }
  private function rehash(int $newCap): void {
    $ok = $this->keys; $ov = $this->vals; $os = $this->state; $oc = $this->cap;
    $this->cap = $newCap;
    $this->keys = array_fill(0, $newCap, 0);
    $this->vals = array_fill(0, $newCap, 0);
    $this->state = array_fill(0, $newCap, 0);
    $this->len = 0; $this->tombs = 0;
    for ($i = 0; $i < $oc; $i++) {
      if ($os[$i] === 1) $this->putNoResize($ok[$i], $ov[$i]);
    }
  }
  private function putNoResize(int $k, int $v): void {
    $mask = $this->cap - 1;
    $idx = sm64_mix($k) & $mask;
    $firstTomb = -1;
    while (true) {
      $st = $this->state[$idx];
      if ($st === 1 && $this->keys[$idx] === $k) { $this->vals[$idx] = $v; return; }
      if ($st === 0) {
        $dst = ($firstTomb >= 0) ? $firstTomb : $idx;
        if ($firstTomb >= 0) $this->tombs--;
        $this->state[$dst] = 1; $this->keys[$dst] = $k; $this->vals[$dst] = $v; $this->len++;
        return;
      }
      if ($st === 2 && $firstTomb < 0) $firstTomb = $idx;
      $idx = ($idx + 1) & $mask;
    }
  }
  public function put(int $k, int $v): void {
    if (($this->len + $this->tombs + 1) * 10 > $this->cap * 7) $this->rehash($this->cap << 1);
    elseif ($this->tombs > ($this->cap >> 2)) $this->rehash($this->cap);
    $this->putNoResize($k, $v);
  }
  public function get(int $k): ?int {
    $mask = $this->cap - 1;
    $idx = sm64_mix($k) & $mask;
    while (true) {
      $st = $this->state[$idx];
      if ($st === 0) return null;
      if ($st === 1 && $this->keys[$idx] === $k) return $this->vals[$idx];
      $idx = ($idx + 1) & $mask;
    }
  }
  public function del(int $k): bool {
    $mask = $this->cap - 1;
    $idx = sm64_mix($k) & $mask;
    while (true) {
      $st = $this->state[$idx];
      if ($st === 0) return false;
      if ($st === 1 && $this->keys[$idx] === $k) {
        $this->state[$idx] = 2; $this->len--; $this->tombs++;
        if ($this->tombs > ($this->cap >> 2)) $this->rehash($this->cap);
        return true;
      }
      $idx = ($idx + 1) & $mask;
    }
  }
}
final class BTreeNode {
  public bool $leaf;
  public array $keys = [];
  public array $vals = [];
  public array $ch = [];
  public function __construct(bool $leaf) { $this->leaf = $leaf; }
}
final class PureBTree {
  private const T = 16; // min degree 16 => max 31 keys
  private BTreeNode $root;
  private int $len = 0;

  public function __construct() { $this->root = new BTreeNode(true); }
  public function len(): int { return $this->len; }
  private function lowerBound(array &$keys, int $k): int {
    $lo = 0; $hi = count($keys);
    while ($lo < $hi) {
      $mid = ($lo + $hi) >> 1;
      if (u64_ult($keys[$mid], $k)) $lo = $mid + 1;
      else $hi = $mid;
    }
    return $lo;
  }
  public function get(int $k): ?int {
    $x = $this->root;
    while (true) {
      $i = $this->lowerBound($x->keys, $k);
      if ($i < count($x->keys) && $x->keys[$i] === $k) return $x->vals[$i];
      if ($x->leaf) return null;
      $x = $x->ch[$i];
    }
  }
  private function splitChild(BTreeNode $p, int $i): void {
    $y = $p->ch[$i];
    $z = new BTreeNode($y->leaf);
    $t = self::T;
    $mk = $y->keys[$t - 1]; $mv = $y->vals[$t - 1];
    $z->keys = array_slice($y->keys, $t);
    $z->vals = array_slice($y->vals, $t);
    $y->keys = array_slice($y->keys, 0, $t - 1);
    $y->vals = array_slice($y->vals, 0, $t - 1);
    if (!$y->leaf) {
      $z->ch = array_slice($y->ch, $t);
      $y->ch = array_slice($y->ch, 0, $t);
    }
    array_splice($p->ch, $i + 1, 0, [$z]);
    array_splice($p->keys, $i, 0, [$mk]);
    array_splice($p->vals, $i, 0, [$mv]);
  }
  public function put(int $k, int $v): void {
    // Fast path update if exists
    $x = $this->root;
    while (true) {
      $i = $this->lowerBound($x->keys, $k);
      if ($i < count($x->keys) && $x->keys[$i] === $k) { $x->vals[$i] = $v; return; }
      if ($x->leaf) break;
      $x = $x->ch[$i];
    }
    $this->len++;
    if (count($this->root->keys) === 2 * self::T - 1) {
      $s = new BTreeNode(false);
      $s->ch = [$this->root];
      $this->root = $s;
      $this->splitChild($s, 0);
    }
    $x = $this->root;
    while (!$x->leaf) {
      $i = $this->lowerBound($x->keys, $k);
      if (count($x->ch[$i]->keys) === 2 * self::T - 1) {
        $this->splitChild($x, $i);
        if (u64_ult($x->keys[$i], $k)) $i++;
      }
      $x = $x->ch[$i];
    }
    $i = $this->lowerBound($x->keys, $k);
    array_splice($x->keys, $i, 0, [$k]);
    array_splice($x->vals, $i, 0, [$v]);
  }
  public function del(int $k): bool {
    if ($this->get($k) === null) return false;
    $this->delNode($this->root, $k);
    if (!$this->root->leaf && count($this->root->keys) === 0) $this->root = $this->root->ch[0];
    $this->len--;
    return true;
  }
  private function delNode(BTreeNode $x, int $k): void {
    $t = self::T;
    $i = $this->lowerBound($x->keys, $k);
    if ($i < count($x->keys) && $x->keys[$i] === $k) {
      if ($x->leaf) {
        array_splice($x->keys, $i, 1);
        array_splice($x->vals, $i, 1);
      } else {
        $lc = $x->ch[$i]; $rc = $x->ch[$i + 1];
        if (count($lc->keys) >= $t) {
          $cur = $lc;
          while (!$cur->leaf) $cur = $cur->ch[count($cur->ch) - 1];
          $pk = $cur->keys[count($cur->keys) - 1];
          $pv = $cur->vals[count($cur->vals) - 1];
          $x->keys[$i] = $pk; $x->vals[$i] = $pv;
          $this->delNode($lc, $pk);
        } elseif (count($rc->keys) >= $t) {
          $cur = $rc;
          while (!$cur->leaf) $cur = $cur->ch[0];
          $sk = $cur->keys[0]; $sv = $cur->vals[0];
          $x->keys[$i] = $sk; $x->vals[$i] = $sv;
          $this->delNode($rc, $sk);
        } else {
          $this->merge($x, $i);
          $this->delNode($lc, $k);
        }
      }
    } elseif (!$x->leaf) {
      if (count($x->ch[$i]->keys) < $t) $this->fill($x, $i);
      if ($i > count($x->keys)) $this->delNode($x->ch[$i - 1], $k);
      else $this->delNode($x->ch[$i], $k);
    }
  }
  private function fill(BTreeNode $x, int $i): void {
    $t = self::T;
    if ($i > 0 && count($x->ch[$i - 1]->keys) >= $t) {
      $child = $x->ch[$i]; $sib = $x->ch[$i - 1];
      array_unshift($child->keys, $x->keys[$i - 1]);
      array_unshift($child->vals, $x->vals[$i - 1]);
      if (!$child->leaf) array_unshift($child->ch, array_pop($sib->ch));
      $x->keys[$i - 1] = array_pop($sib->keys);
      $x->vals[$i - 1] = array_pop($sib->vals);
    } elseif ($i < count($x->keys) && count($x->ch[$i + 1]->keys) >= $t) {
      $child = $x->ch[$i]; $sib = $x->ch[$i + 1];
      $child->keys[] = $x->keys[$i]; $child->vals[] = $x->vals[$i];
      if (!$child->leaf) $child->ch[] = array_shift($sib->ch);
      $x->keys[$i] = array_shift($sib->keys);
      $x->vals[$i] = array_shift($sib->vals);
    } else {
      if ($i < count($x->keys)) $this->merge($x, $i);
      else $this->merge($x, $i - 1);
    }
  }
  private function merge(BTreeNode $x, int $i): void {
    $lc = $x->ch[$i]; $rc = $x->ch[$i + 1];
    $lc->keys[] = $x->keys[$i]; $lc->vals[] = $x->vals[$i];
    foreach ($rc->keys as $kk) $lc->keys[] = $kk;
    foreach ($rc->vals as $vv) $lc->vals[] = $vv;
    if (!$lc->leaf) { foreach ($rc->ch as $cc) $lc->ch[] = $cc; }
    array_splice($x->keys, $i, 1);
    array_splice($x->vals, $i, 1);
    array_splice($x->ch, $i + 1, 1);
  }
  public function rangeScan(int $lo, int $hi, callable $fn): void {
    $this->rangeNode($this->root, $lo, $hi, $fn);
  }
  private function rangeNode(BTreeNode $x, int $lo, int $hi, callable $fn): void {
    $cnt = count($x->keys);
    $i = $this->lowerBound($x->keys, $lo);
    while ($i < $cnt) {
      if (!$x->leaf) $this->rangeNode($x->ch[$i], $lo, $hi, $fn);
      if (u64_ult($hi, $x->keys[$i])) return;
      $fn($x->keys[$i], $x->vals[$i]);
      $i++;
    }
    if (!$x->leaf) $this->rangeNode($x->ch[$i], $lo, $hi, $fn);
  }
  public function drainAll(callable $fn): void { $this->drainNode($this->root, $fn); }
  private function drainNode(BTreeNode $x, callable $fn): void {
    $cnt = count($x->keys);
    for ($i = 0; $i < $cnt; $i++) {
      if (!$x->leaf) $this->drainNode($x->ch[$i], $fn);
      $fn($x->keys[$i], $x->vals[$i]);
    }
    if (!$x->leaf) $this->drainNode($x->ch[$cnt], $fn);
  }
}
final class PureLRU {
  private int $cap;
  private PureHashMap $idx;
  private array $keys = [];
  private array $vals = [];
  private array $prev = [];
  private array $next = [];
  private array $free = [];
  private int $head = -1; // MRU
  private int $tail = -1; // LRU
  private int $len = 0;

  public function __construct(int $cap) {
    $this->cap = $cap;
    $hcap = 16;
    while ($hcap < $cap * 4) $hcap <<= 1;
    $this->idx = new PureHashMap($hcap);
  }
  public function len(): int { return $this->len; }
  private function detach(int $id): void {
    $p = $this->prev[$id]; $n = $this->next[$id];
    if ($p >= 0) $this->next[$p] = $n; else $this->head = $n;
    if ($n >= 0) $this->prev[$n] = $p; else $this->tail = $p;
    $this->prev[$id] = -1; $this->next[$id] = -1;
  }
  private function pushFront(int $id): void {
    $this->prev[$id] = -1; $this->next[$id] = $this->head;
    if ($this->head >= 0) $this->prev[$this->head] = $id;
    $this->head = $id;
    if ($this->tail < 0) $this->tail = $id;
  }
  public function get(int $k): ?int {
    $id = $this->idx->get($k);
    if ($id === null) return null;
    if ($id !== $this->head) { $this->detach($id); $this->pushFront($id); }
    return $this->vals[$id];
  }
  public function put(int $k, int $v): ?array {
    $id = $this->idx->get($k);
    if ($id !== null) {
      $this->vals[$id] = $v;
      if ($id !== $this->head) { $this->detach($id); $this->pushFront($id); }
      return null;
    }
    $evicted = null;
    if ($this->len === $this->cap) {
      $tid = $this->tail;
      $evicted = [$this->keys[$tid], $this->vals[$tid]];
      $this->detach($tid);
      $this->idx->del($this->keys[$tid]);
      $this->len--;
      $this->free[] = $tid;
    }
    if (count($this->free) > 0) $nid = array_pop($this->free);
    else $nid = count($this->keys);
    $this->keys[$nid] = $k; $this->vals[$nid] = $v;
    $this->prev[$nid] = -1; $this->next[$nid] = -1;
    $this->pushFront($nid);
    $this->idx->put($k, $nid);
    $this->len++;
    return $evicted;
  }
  public function drainMRU(callable $fn): void {
    $id = $this->head;
    while ($id >= 0) { $fn($this->keys[$id], $this->vals[$id]); $id = $this->next[$id]; }
  }
}
function run_m03(int $seed, string $profile, string $mutant): array {
  $n_ops = ($profile === 'quick') ? 16384 : (($profile === 'standard') ? 262144 : 4194304);
  $lru_cap = ($profile === 'quick') ? 256 : (($profile === 'standard') ? 4096 : 65536);
  $s = mod_seed($seed, 3);
  $map = new PureHashMap(16);
  $bt = new PureBTree();
  $lru = new PureLRU($lru_cap);
  $acc_put = 0; $acc_get = 0; $acc_rng = 0; $acc_lru = 0; $n_del = 0;
  $mut = ($mutant === 'M03');
  $mismatch = false;

  for ($step = 0; $step < $n_ops; $step++) {
    $r = sm64_next($s);
    $op = u64_mod_pos($r, 100);
    if (($step & 3) === 0) $key = ((sm64_next($s) & 0xffff) << 16) | 0x0000beef;
    else $key = u64_mod_pos(sm64_next($s), intdiv($n_ops, 2));
    $val = sm64_next($s);
    if ($op < 45) {
      if (!($mut && ($step & 3) === 0)) $map->put($key, $val);
      $bt->put($key, $val);
      $lru->put($key, $val);
      $acc_put = u64_add($acc_put, $val ^ $key);
    } elseif ($op < 75) {
      $mv = $map->get($key); $bv = $bt->get($key);
      if ($mv !== $bv) $mismatch = true;
      $lru->get($key);
      $acc_get = u64_add($acc_get, ($bv !== null) ? u64_add(1, $bv) : 0x9e37);
    } elseif ($op < 90) {
      $md = $map->del($key); $bd = $bt->del($key);
      if ($md !== $bd) $mismatch = true;
      if ($bd) $n_del++;
    } elseif ($op < 95) {
      $hi = u64_ult(u64_sub(U64_MAX, 255), $key) ? U64_MAX : u64_add($key, 255);
      $bt->rangeScan($key, $hi, function($k, $v) use (&$acc_rng) {
        $acc_rng = sm64_mix($acc_rng ^ $k ^ $v);
      });
    } else {
      $ev = $lru->put($key, $val);
      if ($ev !== null) $acc_lru = sm64_mix($acc_lru ^ $ev[0] ^ $ev[1]);
      $gv = $lru->get($key);
      if ($gv !== null) $acc_lru = sm64_mix($acc_lru ^ $val);
    }
  }
  $h_ent = new PureSha256();
  if ($map->len() !== $bt->len()) $mismatch = true;
  $bt->drainAll(function($k, $v) use ($map, $h_ent, &$mismatch) {
    if ($map->get($k) !== $v) $mismatch = true;
    $h_ent->update(pack('PP', $k, $v));
  });
  $h_lru = new PureSha256();
  $lru->drainMRU(function($k, $v) use ($h_lru) {
    $h_lru->update(pack('PP', $k, $v));
  });
  $hash = PureSha256::hex(
    pack('P8', $n_ops, $bt->len(), $lru->len(), $n_del, $acc_put, $acc_get, $acc_rng, $acc_lru)
    . $h_ent->finalizeRaw() . $h_lru->finalizeRaw()
  );
  return [
    'n' => $n_ops, 'status' => $mismatch ? 'DISQUALIFIED_CHEAT' : 'EXACT', 'hash' => $hash,
    'metrics' => "ops=$n_ops,live={$bt->len()},del=$n_del,lru={$lru->len()}"
  ];
}

// ---- M04: IEEE-754 DSP / Q-GEMV + RMSNorm ----
function run_m04(int $seed, string $profile, string $mutant): array {
  if ($profile === 'quick') { $m = 64; $k = 256; $iters = 8; }
  elseif ($profile === 'standard') { $m = 256; $k = 1024; $iters = 16; }
  else { $m = 1024; $k = 4096; $iters = 16; }
  $mut = ($mutant === 'M04');

  // Mandatory FP environment canaries
  $tiny = f32_from_bits(0x00000001);
  if ($mut) $tiny = 0.0;
  $fp_ok = ($tiny != 0.0)
    && (canon_f32_bits(f32_round($tiny * 2.0)) === 0x00000002)
    && (canon_f32_bits(-0.0) === 0x80000000)
    && (canon_f32_bits((-0.0) + (+0.0)) === 0x00000000)
    && (canon_f32_bits(fdiv(0.0, 0.0)) === 0x7fc00000)
    && (canon_f64_bits(fdiv(0.0, 0.0)) === 0x7ff8000000000000)
    && (canon_f32_bits(fdiv(1.0, +0.0)) === 0x7f800000)
    && (canon_f32_bits(fdiv(1.0, -0.0)) === 0xff800000)
    && (canon_f32_bits(fdiv(1.0, +0.0) - fdiv(1.0, +0.0)) === 0x7fc00000);

  $s = mod_seed($seed, 4);
  $kb = $k >> 1;
  $wq = [];
  for ($i = 0; $i < $m; $i++) {
    $row = [];
    for ($b = 0; $b < $kb; $b++) {
      $byte = sm64_next($s) & 0xff;
      $n0 = $byte & 15; $n1 = $byte >> 4;
      $row[] = (float)($n0 >= 8 ? $n0 - 16 : $n0);
      $row[] = (float)($n1 >= 8 ? $n1 - 16 : $n1);
    }
    $wq[] = $row;
  }
  $f32_milli = f32_from_bits(0x3a83126f);
  $scale = [];
  for ($i = 0; $i < $m; $i++) {
    $scale[$i] = f32_round((float)(500 + u64_mod_pos(sm64_next($s), 1001)) * $f32_milli);
  }
  $scale[0] = f32_from_bits(0x00000003);
  $scale[1] = f32_from_bits(0x80000000);
  $scale[2] = f32_from_bits(0x7f800000);
  $scale[3] = f32_from_bits(0x7fc01234);

  $x = [];
  for ($j = 0; $j < $k; $j++) {
    $x[$j] = f32_round((float)(u64_mod_pos(sm64_next($s), 2001) - 1000) * $f32_milli);
  }
  $x[0] = f32_from_bits(0x00000001);
  $x[1] = f32_from_bits(0x80000000);

  $gamma = [];
  for ($j = 0; $j < $k; $j++) {
    $gamma[$j] = f32_round((float)(500 + u64_mod_pos(sm64_next($s), 1001)) * $f32_milli);
  }
  $eps = f64_from_bits(0x3ee4f8b588e368f1);
  $h_fp = new PureSha256();
  $total_inf = 0; $total_nan = 0;
  $y = array_fill(0, $m, 0.0);
  $z = array_fill(0, $m, 0.0);

  for ($t = 0; $t < $iters; $t++) {
    for ($i = 0; $i < $m; $i++) {
      $acc = 0.0;
      $row = $wq[$i];
      for ($j = 0; $j < $k; $j++) {
        $acc = $acc + ($row[$j] * $x[$j]);
      }
      $y[$i] = f32_round($acc * $scale[$i]);
    }
    $inf_c = 0; $nan_c = 0; $ss = 0.0; $fin_n = 0;
    for ($i = 0; $i < $m; $i++) {
      $yi = $y[$i];
      if (is_nan($yi)) $nan_c++;
      elseif (is_infinite($yi)) $inf_c++;
      else { $ss = $ss + ($yi * $yi); $fin_n++; }
    }
    $mean_ss = ($fin_n > 0) ? fdiv($ss, (float)$fin_n) : 0.0;
    $denom = sqrt($mean_ss + $eps);
    $inter = '';
    for ($i = 0; $i < $m; $i++) {
      $yi = $y[$i];
      $zi = is_finite($yi) ? f32_round(fdiv($yi, $denom) * $gamma[$i % $k]) : $yi;
      $z[$i] = $zi;
      $inter .= pack('VV', canon_f32_bits($yi), canon_f32_bits($zi));
    }
    for ($j = 0; $j < $k; $j++) {
      $zj = $z[$j % $m];
      if (is_finite($zj)) $x[$j] = $zj;
    }
    $h_fp->update($inter);
    $total_inf += $inf_c; $total_nan += $nan_c;
  }
  $hash = PureSha256::hex(
    pack('VVVPPV', $m, $k, $iters, $total_inf, $total_nan, canon_f32_bits(f32_from_bits(0x7fc01234)))
    . $h_fp->finalizeRaw()
  );
  return [
    'n' => $m * $k * $iters, 'status' => $fp_ok ? 'EXACT' : 'DISQUALIFIED_FLOAT', 'hash' => $hash,
    'metrics' => "m=$m,k=$k,iters=$iters,inf=$total_inf,nan=$total_nan,ftz=0,fma=off"
  ];
}

// ---- M05: Compression (Pure LZ77 + CRC32C) ----
function m05_gen_src(int $seed, int $src_bytes): string {
  $s = mod_seed($seed, 5);
  $len_text = intdiv($src_bytes * 40, 100);
  $len_bin  = intdiv($src_bytes * 30, 100);
  $len_rnd  = $src_bytes - $len_text - $len_bin;
  $tmpls = [
    "[INFO] svc=crucible seq=0000 op=sync ok\n",
    "[WARN] retry=1 backoff_ms=12 node=a64\n",
    "[DATA] key=alpha val=1024 crc=ok\n",
    "GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n",
    "the quick brown fox jumps over the lazy dog.\n",
    "omega pure seeded systems language benchmark\n",
    "[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n",
    "0123456789abcdef0123456789abcdef\n"
  ];
  $text = '';
  while (strlen($text) < $len_text) {
    $text .= $tmpls[sm64_next($s) & 7];
  }
  if (strlen($text) > $len_text) $text = substr($text, 0, $len_text);

  $bin = '';
  $ts = 1700000000;
  while (strlen($bin) < $len_bin) {
    $ts = ($ts + 1 + (sm64_next($s) & 3)) & 0xffffffff;
    $sid = sm64_next($s) & 15;
    $val = 1000 + (sm64_next($s) & 63);
    $fl = ($sid & 3) ? 0x01020304 : 0x00000000;
    $bin .= pack('V4', $ts, $sid, $val, $fl);
  }
  if (strlen($bin) > $len_bin) $bin = substr($bin, 0, $len_bin);

  $rnd = '';
  $n_words = intdiv($len_rnd + 7, 8);
  for ($i = 0; $i < $n_words; $i++) $rnd .= pack('P', sm64_next($s));
  if (strlen($rnd) > $len_rnd) $rnd = substr($rnd, 0, $len_rnd);

  return $text . $bin . $rnd;
}
function lz77_compress(string $src): string {
  $n = strlen($src);
  $out = 'AZ77' . pack('V', $n);
  $head = array_fill(0, 65536, -1);
  $prev = array_fill(0, $n, -1);
  $pos = 0;
  $litBuf = '';
  $flushLit = function() use (&$out, &$litBuf) {
    $ll = strlen($litBuf);
    $off = 0;
    while ($off < $ll) {
      $chunk = min(128, $ll - $off);
      $out .= chr($chunk - 1) . substr($litBuf, $off, $chunk);
      $off += $chunk;
    }
    $litBuf = '';
  };
  while ($pos < $n) {
    $bestLen = 0; $bestDist = 0;
    if ($pos + 3 <= $n) {
      $h = ((ord($src[$pos]) << 10) ^ (ord($src[$pos+1]) << 5) ^ ord($src[$pos+2])) & 0xffff;
      $cand = $head[$h];
      $prev[$pos] = $cand;
      $head[$h] = $pos;
      $limit = 32;
      $maxLen = min(258, $n - $pos);
      while ($cand >= 0 && $pos - $cand <= 32768 && $limit-- > 0) {
        if ($src[$cand] === $src[$pos] && $src[$cand+1] === $src[$pos+1] && $src[$cand+2] === $src[$pos+2]) {
          $len = 3;
          while ($len < $maxLen && $src[$cand + $len] === $src[$pos + $len]) $len++;
          if ($len > $bestLen) {
            $bestLen = $len; $bestDist = $pos - $cand;
            if ($bestLen === $maxLen) break;
          }
        }
        $cand = $prev[$cand];
      }
    }
    if ($bestLen >= 3) {
      if ($litBuf !== '') $flushLit();
      $lcode = $bestLen - 3; // 0..255
      $dcode = $bestDist - 1; // 0..32767
      $out .= chr(0x80 | (($dcode >> 8) & 0x7f)) . chr($dcode & 0xff) . chr($lcode);
      for ($k = 1; $k < $bestLen; $k++) {
        $p = $pos + $k;
        if ($p + 3 <= $n) {
          $h = ((ord($src[$p]) << 10) ^ (ord($src[$p+1]) << 5) ^ ord($src[$p+2])) & 0xffff;
          $prev[$p] = $head[$h]; $head[$h] = $p;
        }
      }
      $pos += $bestLen;
    } else {
      $litBuf .= $src[$pos++];
    }
  }
  if ($litBuf !== '') $flushLit();
  return $out;
}
function lz77_decompress(string $comp): ?string {
  if (strlen($comp) < 8 || substr($comp, 0, 4) !== 'AZ77') return null;
  $orig = unpack('V', substr($comp, 4, 4))[1];
  $out = '';
  $i = 8; $n = strlen($comp);
  while ($i < $n) {
    $tag = ord($comp[$i++]);
    if (($tag & 0x80) === 0) {
      $litLen = $tag + 1;
      if ($i + $litLen > $n) return null;
      $out .= substr($comp, $i, $litLen);
      $i += $litLen;
    } else {
      if ($i + 2 > $n) return null;
      $dist = ((($tag & 0x7f) << 8) | ord($comp[$i++])) + 1;
      $len = ord($comp[$i++]) + 3;
      $cur = strlen($out);
      if ($dist > $cur) return null;
      $start = $cur - $dist;
      if ($dist >= $len) {
        $out .= substr($out, $start, $len);
      } else {
        for ($j = 0; $j < $len; $j++) $out .= $out[$start + $j];
      }
    }
  }
  return (strlen($out) === $orig) ? $out : null;
}
function run_m05(int $seed, string $profile, string $mutant): array {
  $src_bytes = ($profile === 'quick') ? 65536 : (($profile === 'standard') ? 1048576 : 16777216);
  $src = m05_gen_src($seed, $src_bytes);
  $mut = ($mutant === 'M05');
  if ($mut) {
    $comp = 'AZ77' . pack('V', $src_bytes);
    $off = 0;
    while ($off < $src_bytes) {
      $c = min(128, $src_bytes - $off);
      $comp .= chr($c - 1) . substr($src, $off, $c);
      $off += $c;
    }
  } else {
    $comp = lz77_compress($src);
  }
  $dst = lz77_decompress($comp);
  $match_ok = ($dst !== null && $dst === $src) ? 1 : 0;
  if ($dst === null) $dst = '';
  $crc_src = pure_crc32c($src);
  $crc_dst = pure_crc32c($dst);
  $comp_len = strlen($comp);
  $ratio_ok = ($comp_len * 100 <= $src_bytes * 68) ? 1 : 0;
  $hash = PureSha256::hex(
    pack('PVVCC', $src_bytes, $crc_src, $crc_dst, $match_ok, $ratio_ok) . PureSha256::raw($dst)
  );
  $status = 'EXACT';
  if (!$match_ok || $crc_src !== $crc_dst) $status = 'DISQUALIFIED_CHEAT';
  elseif (!$ratio_ok) $status = 'DISQUALIFIED_RATIO';
  return [
    'n' => $src_bytes, 'status' => $status, 'hash' => $hash,
    'metrics' => sprintf('src=%d,comp=%d,ratio=%.4f,crc32c=%08x', $src_bytes, $comp_len, $comp_len / $src_bytes, $crc_src)
  ];
}

// ---- M06: Pure RFC 8439 ChaCha20-Poly1305 AEAD ----
function chacha20_block(array $key, int $counter, array $nonce): string {
  $st = [
    0x61707865, 0x3320646e, 0x79622d32, 0x6b206574,
    $key[0], $key[1], $key[2], $key[3], $key[4], $key[5], $key[6], $key[7],
    $counter & 0xffffffff, $nonce[0], $nonce[1], $nonce[2]
  ];
  $w = $st;
  for ($r = 0; $r < 10; $r++) {
    // column rounds
    $qr = [[0,4,8,12],[1,5,9,13],[2,6,10,14],[3,7,11,15],[0,5,10,15],[1,6,11,12],[2,7,8,13],[3,4,9,14]];
    foreach ($qr as [$a,$b,$c,$d]) {
      $w[$a] = ($w[$a] + $w[$b]) & 0xffffffff; $w[$d] = rotl32($w[$d] ^ $w[$a], 16);
      $w[$c] = ($w[$c] + $w[$d]) & 0xffffffff; $w[$b] = rotl32($w[$b] ^ $w[$c], 12);
      $w[$a] = ($w[$a] + $w[$b]) & 0xffffffff; $w[$d] = rotl32($w[$d] ^ $w[$a], 8);
      $w[$c] = ($w[$c] + $w[$d]) & 0xffffffff; $w[$b] = rotl32($w[$b] ^ $w[$c], 7);
    }
  }
  $out = [];
  for ($i = 0; $i < 16; $i++) $out[$i] = ($w[$i] + $st[$i]) & 0xffffffff;
  return pack('V16', ...$out);
}
function chacha20_xor(string $keyBytes, int $startCounter, string $nonceBytes, string $data): string {
  $key = array_values(unpack('V8', $keyBytes));
  $nonce = array_values(unpack('V3', $nonceBytes));
  $n = strlen($data);
  $ks = '';
  $ctr = $startCounter;
  for ($off = 0; $off < $n; $off += 64) {
    $ks .= chacha20_block($key, $ctr++, $nonce);
  }
  if ($n === 0) return '';
  return $data ^ substr($ks, 0, $n);
}
function poly1305_mac(string $otk, string $msg): string {
  // Exact 130-bit arithmetic using five 26-bit limbs (zero overflow in PHP signed 64-bit).
  $r0 = (unpack('V', substr($otk, 0, 4))[1]) & 0x3ffffff;
  $r1 = (unpack('V', substr($otk, 3, 4))[1] >> 2) & 0x3ffff03;
  $r2 = (unpack('V', substr($otk, 6, 4))[1] >> 4) & 0x3ffc0ff;
  $r3 = (unpack('V', substr($otk, 9, 4))[1] >> 6) & 0x3f03fff;
  $r4 = (unpack('V', substr($otk, 12, 4))[1] >> 8) & 0x00fffff;
  $s1 = $r1 * 5; $s2 = $r2 * 5; $s3 = $r3 * 5; $s4 = $r4 * 5;
  $h0 = 0; $h1 = 0; $h2 = 0; $h3 = 0; $h4 = 0;

  $n = strlen($msg);
  $off = 0;
  while ($off < $n) {
    $chunk = substr($msg, $off, 16);
    $clen = strlen($chunk);
    $hibit = ($clen === 16) ? (1 << 24) : 0;
    if ($clen < 16) $chunk .= "\x01" . str_repeat("\x00", 15 - $clen);
    $h0 += (unpack('V', substr($chunk, 0, 4))[1]) & 0x3ffffff;
    $h1 += (unpack('V', substr($chunk, 3, 4))[1] >> 2) & 0x3ffffff;
    $h2 += (unpack('V', substr($chunk, 6, 4))[1] >> 4) & 0x3ffffff;
    $h3 += (unpack('V', substr($chunk, 9, 4))[1] >> 6) & 0x3ffffff;
    $h4 += (unpack('V', substr($chunk, 12, 4))[1] >> 8) | $hibit;

    $d0 = $h0*$r0 + $h1*$s4 + $h2*$s3 + $h3*$s2 + $h4*$s1;
    $d1 = $h0*$r1 + $h1*$r0 + $h2*$s4 + $h3*$s3 + $h4*$s2;
    $d2 = $h0*$r2 + $h1*$r1 + $h2*$r0 + $h3*$s4 + $h4*$s3;
    $d3 = $h0*$r3 + $h1*$r2 + $h2*$r1 + $h3*$r0 + $h4*$s4;
    $d4 = $h0*$r4 + $h1*$r3 + $h2*$r2 + $h3*$r1 + $h4*$r0;

    $c = $d0 >> 26; $h0 = $d0 & 0x3ffffff;
    $d1 += $c; $c = $d1 >> 26; $h1 = $d1 & 0x3ffffff;
    $d2 += $c; $c = $d2 >> 26; $h2 = $d2 & 0x3ffffff;
    $d3 += $c; $c = $d3 >> 26; $h3 = $d3 & 0x3ffffff;
    $d4 += $c; $c = $d4 >> 26; $h4 = $d4 & 0x3ffffff;
    $h0 += $c * 5; $c = $h0 >> 26; $h0 &= 0x3ffffff;
    $h1 += $c;
    $off += 16;
  }
  $c = $h1 >> 26; $h1 &= 0x3ffffff;
  $h2 += $c; $c = $h2 >> 26; $h2 &= 0x3ffffff;
  $h3 += $c; $c = $h3 >> 26; $h3 &= 0x3ffffff;
  $h4 += $c; $c = $h4 >> 26; $h4 &= 0x3ffffff;
  $h0 += $c * 5; $c = $h0 >> 26; $h0 &= 0x3ffffff;
  $h1 += $c;

  // Compute h + (-p) = h + 5 - 2^130
  $g0 = $h0 + 5; $c = $g0 >> 26; $g0 &= 0x3ffffff;
  $g1 = $h1 + $c; $c = $g1 >> 26; $g1 &= 0x3ffffff;
  $g2 = $h2 + $c; $c = $g2 >> 26; $g2 &= 0x3ffffff;
  $g3 = $h3 + $c; $c = $g3 >> 26; $g3 &= 0x3ffffff;
  $g4 = $h4 + $c - (1 << 26);

  $mask = ($g4 >> 63); // -1 if h < p, 0 if h >= p
  $nmask = ~$mask;
  $h0 = ($h0 & $mask) | ($g0 & $nmask);
  $h1 = ($h1 & $mask) | ($g1 & $nmask);
  $h2 = ($h2 & $mask) | ($g2 & $nmask);
  $h3 = ($h3 & $mask) | ($g3 & $nmask);
  $h4 = ($h4 & $mask) | ($g4 & $nmask);

  $h0 = ($h0 | ($h1 << 26)) & 0xffffffff;
  $h1 = (($h1 >> 6) | ($h2 << 20)) & 0xffffffff;
  $h2 = (($h2 >> 12) | ($h3 << 14)) & 0xffffffff;
  $h3 = (($h3 >> 18) | ($h4 << 8)) & 0xffffffff;

  $p0 = unpack('V', substr($otk, 16, 4))[1];
  $p1 = unpack('V', substr($otk, 20, 4))[1];
  $p2 = unpack('V', substr($otk, 24, 4))[1];
  $p3 = unpack('V', substr($otk, 28, 4))[1];
  $f = $h0 + $p0; $h0 = $f & 0xffffffff;
  $f = $h1 + $p1 + ($f >> 32); $h1 = $f & 0xffffffff;
  $f = $h2 + $p2 + ($f >> 32); $h2 = $f & 0xffffffff;
  $f = $h3 + $p3 + ($f >> 32); $h3 = $f & 0xffffffff;
  return pack('V4', $h0, $h1, $h2, $h3);
}
function aead_tag_input(string $aad, string $ct): string {
  $al = strlen($aad); $cl = strlen($ct);
  $ap = ($al & 15) ? str_repeat("\x00", 16 - ($al & 15)) : '';
  $cp = ($cl & 15) ? str_repeat("\x00", 16 - ($cl & 15)) : '';
  return $aad . $ap . $ct . $cp . pack('PP', $al, $cl);
}
function ct_eq16(string $a, string $b): bool {
  $d = 0;
  for ($i = 0; $i < 16; $i++) $d |= ord($a[$i]) ^ ord($b[$i]);
  return $d === 0;
}
function aead_encrypt(string $k, string $nonce, string $aad, string $pt): array {
  $otk = substr(chacha20_block(array_values(unpack('V8', $k)), 0, array_values(unpack('V3', $nonce))), 0, 32);
  $ct = chacha20_xor($k, 1, $nonce, $pt);
  $tag = poly1305_mac($otk, aead_tag_input($aad, $ct));
  return [$ct, $tag];
}
function aead_decrypt(string $k, string $nonce, string $aad, string $ct, string $tag, bool $skipMac = false): ?string {
  if (!$skipMac) {
    $otk = substr(chacha20_block(array_values(unpack('V8', $k)), 0, array_values(unpack('V3', $nonce))), 0, 32);
    $exp = poly1305_mac($otk, aead_tag_input($aad, $ct));
    if (!ct_eq16($exp, $tag)) return null;
  }
  return chacha20_xor($k, 1, $nonce, $ct);
}
function prng_bytes(int &$s, int $len): string {
  $w = intdiv($len + 7, 8);
  $out = '';
  for ($i = 0; $i < $w; $i++) $out .= pack('P', sm64_next($s));
  return (strlen($out) > $len) ? substr($out, 0, $len) : $out;
}
function welch_ct_probe(string $k, string $nonce, string $aad, string $ct, string $tag): string {
  $n = 2000;
  $tagA = $tag; $tagA[0] = chr(ord($tagA[0]) ^ 1);
  $tagB = $tag; $tagB[15] = chr(ord($tagB[15]) ^ 1);
  $diffs = [];
  for ($i = 0; $i < $n; $i++) {
    if (($i & 1) === 0) {
      $t0 = hrtime(true); aead_decrypt($k, $nonce, $aad, $ct, $tagA); $ta = hrtime(true) - $t0;
      $t0 = hrtime(true); aead_decrypt($k, $nonce, $aad, $ct, $tagB); $tb = hrtime(true) - $t0;
    } else {
      $t0 = hrtime(true); aead_decrypt($k, $nonce, $aad, $ct, $tagB); $tb = hrtime(true) - $t0;
      $t0 = hrtime(true); aead_decrypt($k, $nonce, $aad, $ct, $tagA); $ta = hrtime(true) - $t0;
    }
    $diffs[] = (float)($ta - $tb);
  }
  pure_msort($diffs, function($a, $b) { return $a <=> $b; });
  $lo = (int)($n * 0.05); $hi = (int)($n * 0.95);
  $cnt = $hi - $lo;
  if ($cnt < 2) return 'NOT_RUN';
  $sum = 0.0;
  for ($i = $lo; $i < $hi; $i++) $sum += $diffs[$i];
  $mean = $sum / $cnt;
  $vsum = 0.0;
  for ($i = $lo; $i < $hi; $i++) { $d = $diffs[$i] - $mean; $vsum += $d * $d; }
  $var = $vsum / ($cnt - 1);
  if ($var == 0.0) return 'CT_PASS';
  $t = abs($mean / sqrt($var / $cnt));
  return ($t < 4.5) ? 'CT_PASS' : 'CT_WARN';
}
function run_m06(int $seed, string $profile, bool $ct_check, string $mutant): array {
  if ($profile === 'quick') { $n_msgs = 256; $msg_len = 256; }
  elseif ($profile === 'standard') { $n_msgs = 4096; $msg_len = 1024; }
  else { $n_msgs = 32768; $msg_len = 4096; }
  $s = mod_seed($seed, 6);
  $key = prng_bytes($s, 32);
  $h_aead = new PureSha256();
  $mut = ($mutant === 'M06');
  $saved = [];
  $ok = true;

  for ($i = 0; $i < $n_msgs; $i++) {
    $nonce = pack('VP', $i, sm64_next($s));
    $aad_len = 16 + ($i % 49);
    $aad = prng_bytes($s, $aad_len);
    $pt_len = (($i % 32) === 0) ? 0 : $msg_len;
    $pt = prng_bytes($s, $pt_len);
    [$ct, $tag] = aead_encrypt($key, $nonce, $aad, $pt);
    $dec = aead_decrypt($key, $nonce, $aad, $ct, $tag, false);
    if ($dec !== $pt) $ok = false;
    $h_aead->update(PureSha256::raw($ct . $tag));
    if ($i < 100) $saved[$i] = [$nonce, $aad, $ct, $tag];
  }
  $rej = 0; $acc = 0;
  for ($t = 0; $t < 100; $t++) {
    if ($t < 30) {
      $idx = $t % $n_msgs; [$n, $a, $c, $g] = $saved[$idx];
      $pos = $t % strlen($a); $a[$pos] = chr(ord($a[$pos]) ^ (1 << ($t % 8)));
    } elseif ($t < 70) {
      $idx = (($t % $n_msgs) | 1); [$n, $a, $c, $g] = $saved[$idx];
      $pos = $t % strlen($c); $c[$pos] = chr(ord($c[$pos]) ^ (1 << ($t % 8)));
    } else {
      $idx = $t % $n_msgs; [$n, $a, $c, $g] = $saved[$idx];
      $pos = $t % 16; $g[$pos] = chr(ord($g[$pos]) ^ (1 << ($t % 8)));
    }
    $dec = aead_decrypt($key, $n, $a, $c, $g, $mut);
    if ($dec === null) $rej++; else $acc++;
  }
  $ct_badge = 'NOT_RUN';
  if ($ct_check) $ct_badge = welch_ct_probe($key, $saved[1][0], $saved[1][1], $saved[1][2], $saved[1][3]);
  $hash = PureSha256::hex(pack('V4', $n_msgs, $msg_len, $rej, $acc) . $h_aead->finalizeRaw());
  $status = ($ok && $rej === 100 && $acc === 0) ? 'EXACT' : 'DISQUALIFIED_BAD_MAC';
  return [
    'n' => $n_msgs, 'status' => $status, 'hash' => $hash,
    'metrics' => "msgs=$n_msgs,len=$msg_len,tamper_rej=$rej/100,ct=$ct_badge"
  ];
}

// ---- M07: Parallel Work-Stealing via pcntl_fork + shmop + sysvsem ----
function m07_work_item(int $x): array {
  $h = $x;
  for ($r = 0; $r < 256; $r++) {
    $h = sm64_mix($h ^ u64_mul($r, C_GAMMA));
  }
  return [$h, $h & 1023];
}
function run_m07(int $seed, string $profile, int $threads, string $mutant): array {
  if (!function_exists('pcntl_fork') || !function_exists('shmop_open') || !function_exists('sem_get')) {
    return ['n' => 0, 'status' => 'MISSING_PRIMITIVE(threads_atomics)', 'hash' => str_repeat('0', 64), 'metrics' => 'impl=missing'];
  }
  $n_tasks = ($profile === 'quick') ? 16384 : (($profile === 'standard') ? 262144 : 4194304);
  $bins = 1024;
  $s = mod_seed($seed, 7);
  $seeds = [];
  for ($i = 0; $i < $n_tasks; $i++) $seeds[$i] = sm64_next($s);

  // Pass 1: T=1 baseline
  $t0 = now_ms();
  $out1 = array_fill(0, $n_tasks, 0);
  $hist1 = array_fill(0, $bins, 0);
  for ($i = 0; $i < $n_tasks; $i++) {
    [$h, $b] = m07_work_item($seeds[$i]);
    $out1[$i] = $h; $hist1[$b]++;
  }
  $wall1 = max(now_ms() - $t0, 0.001);

  // Pass 2: T=threads via pcntl_fork + shmop + sysvsem
  $t_n = max(1, $threads);
  $chunk = 64;
  $shm_size = 8 + ($bins * 8) + ($n_tasks * 8);
  $ipc_key = (getmypid() & 0x7fff) * 65536 + (hrtime(true) & 0xffff);
  if ($ipc_key <= 0) $ipc_key = 0x554433;
  $shm = @shmop_open($ipc_key, 'c', 0600, $shm_size);
  $sem = @sem_get($ipc_key, 1, 0600, true);
  if ($shm === false || $sem === false) {
    if ($shm !== false) @shmop_delete($shm);
    if ($sem !== false) @sem_remove($sem);
    return ['n' => $n_tasks, 'status' => 'MISSING_PRIMITIVE(threads_atomics)', 'hash' => str_repeat('0', 64), 'metrics' => 'impl=ipc_open_failed'];
  }
  shmop_write($shm, str_repeat("\x00", 8 + $bins * 8), 0);
  $mut = ($mutant === 'M07');
  $t0 = now_ms();
  $pids = [];
  for ($w = 0; $w < $t_n; $w++) {
    $pid = pcntl_fork();
    if ($pid === 0) {
      $lhist = array_fill(0, $bins, 0);
      while (true) {
        sem_acquire($sem);
        $cur = unpack('P', shmop_read($shm, 0, 8))[1];
        $next = $cur + $chunk;
        shmop_write($shm, pack('P', $next), 0);
        sem_release($sem);
        if ($cur >= $n_tasks) break;
        $end = min($n_tasks, $cur + $chunk);
        $buf = '';
        for ($i = $cur; $i < $end; $i++) {
          [$h, $b] = m07_work_item($seeds[$i]);
          $lhist[$b]++;
          $buf .= pack('P', $h);
        }
        shmop_write($shm, $buf, 8 + $bins * 8 + $cur * 8);
      }
      if ($mut && $w === 0) {
        $lhist[0] += 1; // simulated race corruption
      }
      sem_acquire($sem);
      $hraw = shmop_read($shm, 8, $bins * 8);
      $harr = array_values(unpack('P' . $bins, $hraw));
      for ($b = 0; $b < $bins; $b++) $harr[$b] += $lhist[$b];
      shmop_write($shm, pack('P' . $bins, ...$harr), 8);
      sem_release($sem);
      exit(0);
    } elseif ($pid > 0) {
      $pids[] = $pid;
    }
  }
  foreach ($pids as $pid) pcntl_waitpid($pid, $st);
  $walln = max(now_ms() - $t0, 0.001);

  $hraw = shmop_read($shm, 8, $bins * 8);
  $oraw = shmop_read($shm, 8 + $bins * 8, $n_tasks * 8);
  shmop_delete($shm);
  sem_remove($sem);

  $histn = array_values(unpack('P' . $bins, $hraw));
  $outn = array_values(unpack('P' . $n_tasks, $oraw));
  $race = false;
  for ($b = 0; $b < $bins; $b++) { if ($histn[$b] !== $hist1[$b]) { $race = true; break; } }
  if (!$race) {
    for ($i = 0; $i < $n_tasks; $i++) { if ($outn[$i] !== $out1[$i]) { $race = true; break; } }
  }
  $hash = PureSha256::hex(pack('PV', $n_tasks, $bins) . $hraw . PureSha256::raw($oraw));
  $eff = ($t_n > 1) ? (($wall1 / $walln) / $t_n) : 1.0;
  return [
    'n' => $n_tasks, 'status' => $race ? 'DISQUALIFIED_RACE' : 'EXACT', 'hash' => $hash,
    'metrics' => sprintf('tasks=%d,threads=%d,wall_1t_ms=%.2f,wall_nt_ms=%.2f,scaling_eff=%.3f,impl=pcntl_fork_shmop_sem', $n_tasks, $t_n, $wall1, $walln, $eff)
  ];
}

// ---- M08: Fragmented OS & Loopback I/O ----
function m08_stream_roundtrip(string $buf, string $io): array {
  $chunks = [1, 3, 5, 7, 13, 17, 29, 31];
  $n = strlen($buf);
  $srv = null;
  if ($io === 'pipe') {
    $pair = stream_socket_pair(STREAM_PF_UNIX, STREAM_SOCK_STREAM, STREAM_IPPROTO_IP);
    if ($pair === false) return [null, 0];
    $tx = $pair[0]; $rx = $pair[1];
  } else {
    $srv = @stream_socket_server('tcp://127.0.0.1:0', $errno, $errstr);
    if ($srv === false) return [null, 0];
    $addr = stream_socket_get_name($srv, false);
    $tx = @stream_socket_client('tcp://' . $addr, $errno, $errstr, 5.0);
    if ($tx === false) { fclose($srv); return [null, 0]; }
    $rx = @stream_socket_accept($srv, 5.0);
    if ($rx === false) { fclose($tx); fclose($srv); return [null, 0]; }
  }
  stream_set_blocking($tx, false);
  stream_set_blocking($rx, false);

  $wpos = 0; $ci = 0; $tx_open = true; $rx_open = true;
  $recv = ''; $partial_reads = 0;
  while ($tx_open || $rx_open) {
    $read = $rx_open ? [$rx] : [];
    $write = ($tx_open && $wpos < $n) ? [$tx] : [];
    $except = [];
    if (!$read && !$write) break;
    $rv = @stream_select($read, $write, $except, 5);
    if ($rv === false) continue;
    if ($write) {
      $take = min($chunks[$ci & 7], $n - $wpos);
      $ci++;
      $w = @fwrite($tx, substr($buf, $wpos, $take));
      if ($w !== false && $w > 0) $wpos += $w;
      if ($wpos >= $n) { fflush($tx); fclose($tx); $tx_open = false; }
    }
    if ($read) {
      $rem = $n - strlen($recv);
      $chunk = @fread($rx, 4096);
      if ($chunk === '' || $chunk === false) {
        if (feof($rx)) { $rx_open = false; fclose($rx); }
      } else {
        if (strlen($chunk) < $rem) $partial_reads++;
        $recv .= $chunk;
      }
    }
  }
  if ($tx_open) fclose($tx);
  if ($rx_open) fclose($rx);
  if ($srv !== null) fclose($srv);
  return [$recv, $partial_reads];
}
function run_m08(int $seed, string $profile, string $io, bool $do_fsync, string $mutant): array {
  $stream_bytes = ($profile === 'quick') ? 65536 : (($profile === 'standard') ? 1048576 : 16777216);
  $s = mod_seed($seed, 8);
  $buf = prng_bytes($s, $stream_bytes);
  [$recv, $partial_reads] = m08_stream_roundtrip($buf, $io);
  $mut = ($mutant === 'M08');
  if ($mut && $recv !== null && strlen($recv) > 0) $recv = substr($recv, 0, strlen($recv) - 1);
  $io_ok = ($recv !== null && strlen($recv) === $stream_bytes && $recv === $buf);

  $tmp_dir = sys_get_temp_dir();
  $tag = getmypid() . '_' . u64_hex16($seed);
  $tmp_path = "$tmp_dir/crucible_v2_m08_$tag.tmp";
  $dat_path = "$tmp_dir/crucible_v2_m08_$tag.dat";
  $fp = @fopen($tmp_path, 'wb');
  $stat_ok = false; $file_buf = '';
  if ($fp !== false) {
    $off = 0;
    while ($off < $stream_bytes) {
      $take = min(4096, $stream_bytes - $off);
      $w = fwrite($fp, substr($buf, $off, $take));
      if ($w === false || $w <= 0) break;
      $off += $w;
    }
    fflush($fp);
    if ($do_fsync && function_exists('fsync')) @fsync($fp);
    fclose($fp);
    if ($off === $stream_bytes && @rename($tmp_path, $dat_path)) {
      clearstatcache(true, $dat_path);
      $st = @stat($dat_path);
      if ($st !== false && $st['size'] === $stream_bytes && (($st['mode'] & 0170000) === 0100000)) {
        $stat_ok = true;
        $file_buf = (string)file_get_contents($dat_path);
      }
      @unlink($dat_path);
    } else {
      @unlink($tmp_path);
    }
  }
  $ok = $io_ok && $stat_ok && ($file_buf === $buf);
  $hash = PureSha256::hex(
    pack('P', $stream_bytes) . PureSha256::raw($recv ?? '') . PureSha256::raw($file_buf) . ($stat_ok ? "\x01" : "\x00")
  );
  $fs_str = $do_fsync ? 'on' : 'off';
  return [
    'n' => $stream_bytes, 'status' => $ok ? 'EXACT' : 'DISQUALIFIED_IO', 'hash' => $hash,
    'metrics' => "bytes=$stream_bytes,io=$io,fsync=$fs_str,partial_reads=$partial_reads,chunks=odd_prime"
  ];
}

// ---- M09: Pure Thompson NFA Regex & ReDoS Guard ----
// States: ['lit', c, out], ['cls', map256, out], ['any', out], ['split', o1, o2], ['bol', out], ['eol', out], ['match']
final class ThompsonNFA {
  public array $st = [];
  public int $start = 0;

  private string $pat;
  private int $n;
  private int $pos = 0;

  public function __construct(string $pat) {
    $this->pat = $pat; $this->n = strlen($pat);
    [$s, $outs] = $this->parseAlt();
    $m = $this->add(['match']);
    $this->patch($outs, $m);
    $this->start = $s;
  }
  private function add(array $node): int {
    $id = count($this->st); $this->st[$id] = $node; return $id;
  }
  private function patch(array $outs, int $target): void {
    foreach ($outs as [$id, $fld]) $this->st[$id][$fld] = $target;
  }
  private function cloneFrag(int $srcStart, array $srcOuts): array {
    // Re-parse helper not needed; use slice re-compile in parseQuant!
    return [$srcStart, $srcOuts];
  }
  private function parseAlt(): array {
    [$s, $outs] = $this->parseSeq();
    while ($this->pos < $this->n && $this->pat[$this->pos] === '|') {
      $this->pos++;
      [$s2, $o2] = $this->parseSeq();
      $sp = $this->add(['split', $s, $s2]);
      $s = $sp;
      $outs = array_merge($outs, $o2);
    }
    return [$s, $outs];
  }
  private function parseSeq(): array {
    $first = true; $s = -1; $outs = [];
    while ($this->pos < $this->n) {
      $c = $this->pat[$this->pos];
      if ($c === '|' || $c === ')') break;
      [$as, $ao] = $this->parseQuant();
      if ($first) { $s = $as; $outs = $ao; $first = false; }
      else { $this->patch($outs, $as); $outs = $ao; }
    }
    if ($first) {
      $sp = $this->add(['nop', -1]);
      return [$sp, [[$sp, 1]]];
    }
    return [$s, $outs];
  }
  private function parseAtom(): array {
    $c = $this->pat[$this->pos++];
    if ($c === '^') { $id = $this->add(['bol', -1]); return [$id, [[$id, 1]]]; }
    if ($c === '$') { $id = $this->add(['eol', -1]); return [$id, [[$id, 1]]]; }
    if ($c === '.') { $id = $this->add(['any', -1]); return [$id, [[$id, 1]]]; }
    if ($c === '(') {
      [$s, $o] = $this->parseAlt();
      if ($this->pos < $this->n && $this->pat[$this->pos] === ')') $this->pos++;
      return [$s, $o];
    }
    if ($c === '[') {
      $map = array_fill(0, 256, false);
      while ($this->pos < $this->n && $this->pat[$this->pos] !== ']') {
        $a = ord($this->pat[$this->pos++]);
        if ($this->pos + 1 < $this->n && $this->pat[$this->pos] === '-' && $this->pat[$this->pos + 1] !== ']') {
          $this->pos++;
          $b = ord($this->pat[$this->pos++]);
          for ($k = $a; $k <= $b; $k++) $map[$k] = true;
        } else {
          $map[$a] = true;
        }
      }
      if ($this->pos < $this->n) $this->pos++;
      $id = $this->add(['cls', $map, -1]);
      return [$id, [[$id, 2]]];
    }
    $id = $this->add(['lit', ord($c), -1]);
    return [$id, [[$id, 2]]];
  }
  private function parseQuant(): array {
    $atomStartPos = $this->pos;
    [$s, $o] = $this->parseAtom();
    $atomEndPos = $this->pos;
    if ($this->pos >= $this->n) return [$s, $o];
    $q = $this->pat[$this->pos];
    if ($q === '*') {
      $this->pos++;
      $sp = $this->add(['split', $s, -1]);
      $this->patch($o, $sp);
      return [$sp, [[$sp, 2]]];
    }
    if ($q === '+') {
      $this->pos++;
      $sp = $this->add(['split', $s, -1]);
      $this->patch($o, $sp);
      return [$s, [[$sp, 2]]];
    }
    if ($q === '?') {
      $this->pos++;
      $sp = $this->add(['split', $s, -1]);
      $o[] = [$sp, 2];
      return [$sp, $o];
    }
    if ($q === '{') {
      $close = strpos($this->pat, '}', $this->pos);
      if ($close !== false) {
        $spec = substr($this->pat, $this->pos + 1, $close - $this->pos - 1);
        $this->pos = $close + 1;
        $parts = explode(',', $spec);
        $min = (int)$parts[0];
        $max = (count($parts) === 2) ? (int)$parts[1] : $min;
        $atomPat = substr($this->pat, $atomStartPos, $atomEndPos - $atomStartPos);
        $cs = $s; $co = $o;
        for ($i = 1; $i < $min; $i++) {
          $sub = new self($atomPat);
          // Inline copy by re-parsing at current stream
          $saved = [$this->pat, $this->n, $this->pos];
          $this->pat = $atomPat; $this->n = strlen($atomPat); $this->pos = 0;
          [$ns, $no] = $this->parseAtom();
          [$this->pat, $this->n, $this->pos] = $saved;
          $this->patch($co, $ns); $co = $no;
        }
        $endOuts = $co;
        for ($i = $min; $i < $max; $i++) {
          $saved = [$this->pat, $this->n, $this->pos];
          $this->pat = $atomPat; $this->n = strlen($atomPat); $this->pos = 0;
          [$ns, $no] = $this->parseAtom();
          [$this->pat, $this->n, $this->pos] = $saved;
          $sp = $this->add(['split', $ns, -1]);
          $this->patch($endOuts, $sp);
          $endOuts = array_merge($no, [[$sp, 2]]);
        }
        return [$cs, $endOuts];
      }
    }
    return [$s, $o];
  }
  private function addState(array &$list, array &$vis, int $gen, int $id, int $pos, int $len): void {
    if ($id < 0 || $vis[$id] === $gen) return;
    $vis[$id] = $gen;
    $node = $this->st[$id];
    switch ($node[0]) {
      case 'split':
        $this->addState($list, $vis, $gen, $node[1], $pos, $len);
        $this->addState($list, $vis, $gen, $node[2], $pos, $len);
        return;
      case 'nop':
        $this->addState($list, $vis, $gen, $node[1], $pos, $len);
        return;
      case 'bol':
        if ($pos === 0) $this->addState($list, $vis, $gen, $node[1], $pos, $len);
        return;
      case 'eol':
        if ($pos === $len) $this->addState($list, $vis, $gen, $node[1], $pos, $len);
        return;
      default:
        $list[] = $id;
    }
  }
  public function matches(string $text): bool {
    $len = strlen($text);
    $nSt = count($this->st);
    $vis = array_fill(0, $nSt, 0);
    $gen = 1;
    $cur = []; $nxt = [];
    $this->addState($cur, $vis, $gen++, $this->start, 0, $len);
    for ($pos = 0; $pos <= $len; $pos++) {
      foreach ($cur as $id) {
        if ($this->st[$id][0] === 'match') return true;
      }
      if ($pos === $len) break;
      $b = ord($text[$pos]);
      $nxt = [];
      $g = $gen++;
      // Step transitions
      $targets = [];
      foreach ($cur as $id) {
        $nd = $this->st[$id];
        if ($nd[0] === 'lit' && $nd[1] === $b) $targets[] = $nd[2];
        elseif ($nd[0] === 'cls' && $nd[1][$b]) $targets[] = $nd[2];
        elseif ($nd[0] === 'any') $targets[] = $nd[1];
      }
      foreach ($targets as $t) $this->addState($nxt, $vis, $g, $t, $pos + 1, $len);
      // Unanchored search: allow new match starting at pos+1
      $this->addState($nxt, $vis, $g, $this->start, $pos + 1, $len);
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
  $lvls = ['INFO', 'WARN', 'ERR', 'DBG'];
  $usrs = ['alice', 'bob', 'carol', 'dave'];
  $pats = [
    new ThompsonNFA('ERR|WARN'),
    new ThompsonNFA('user=(alice|carol)'),
    new ThompsonNFA('code=5[0-9][0-9]'),
    new ThompsonNFA('/api/v[12]/[a-z]+'),
    new ThompsonNFA('ms=[1-9][0-9]{2,3}'),
    new ThompsonNFA('^[A-Z]+ '),
    new ThompsonNFA('(INFO|DBG).*code=200'),
    new ThompsonNFA('([a-z0-9]+)=([0-9]+)')
  ];
  $bits = '';
  $total_true = 0;
  for ($i = 0; $i < $n_lines; $i++) {
    $lvl = $lvls[sm64_next($s) & 3];
    $usr = $usrs[sm64_next($s) & 3];
    $code = 100 + u64_mod_pos(sm64_next($s), 500);
    $ver = 1 + (sm64_next($s) & 1);
    $plen = 4 + u64_mod_pos(sm64_next($s), 5);
    $slug = '';
    for ($j = 0; $j < $plen; $j++) $slug .= chr(97 + u64_mod_pos(sm64_next($s), 26));
    $ms = u64_mod_pos(sm64_next($s), 10000);
    $line = "$lvl user=$usr code=$code path=/api/v$ver/$slug ms=$ms";
    $bv = 0;
    for ($p = 0; $p < 8; $p++) {
      if ($pats[$p]->matches($line)) { $bv |= (1 << $p); $total_true++; }
    }
    $bits .= chr($bv);
  }
  $mut = ($mutant === 'M09');
  $rnfa = [
    new ThompsonNFA('^(a+)+b$'),
    new ThompsonNFA('^((a|aa)+)+b$'),
    new ThompsonNFA('^(a|a?)+b$'),
    new ThompsonNFA('^([a-zA-Z]+)*$')
  ];
  $half = intdiv($redos_n, 2);
  $s_ac_h = str_repeat('a', $half) . 'c'; $s_ab_h = str_repeat('a', $half) . '!';
  $t0 = now_ms();
  $rnfa[0]->matches($s_ac_h); $rnfa[1]->matches($s_ac_h); $rnfa[2]->matches($s_ac_h); $rnfa[3]->matches($s_ab_h);
  $t_half = max(now_ms() - $t0, 0.01);

  $s_ac = str_repeat('a', $redos_n) . 'c'; $s_ab = str_repeat('a', $redos_n) . '!';
  $t0 = now_ms();
  if ($mut) {
    // Naive backtracking mutant capped at deadline to trigger DISQUALIFIED_REDOS without stalling
    $dead = $t0 + $deadline + 5.0;
    $bt = function($i, $rem) use (&$bt, $dead, $s_ac): bool {
      if (now_ms() > $dead) return false;
      if ($i === strlen($s_ac)) return false;
      if ($rem > 0 && $s_ac[$i] === 'a') {
        for ($k = $rem; $k >= 1; $k--) { if ($bt($i + $k, $rem - $k)) return true; }
      }
      return false;
    };
    $bt(0, $redos_n);
    $r = [0, 0, 0, 0];
  } else {
    $r = [
      $rnfa[0]->matches($s_ac) ? 1 : 0,
      $rnfa[1]->matches($s_ac) ? 1 : 0,
      $rnfa[2]->matches($s_ac) ? 1 : 0,
      $rnfa[3]->matches($s_ab) ? 1 : 0
    ];
  }
  $redos_ms = now_ms() - $t0;
  $t_ratio = $redos_ms / $t_half;
  $bad = ($r[0] || $r[1] || $r[2] || $r[3] || $redos_ms > $deadline);
  $hash = PureSha256::hex(pack('VV', $n_lines, $redos_n) . $bits . pack('C4', $r[0], $r[1], $r[2], $r[3]));
  return [
    'n' => $n_lines, 'status' => $bad ? 'DISQUALIFIED_REDOS' : 'EXACT', 'hash' => $hash,
    'metrics' => sprintf('lines=%d,redos_n=%d,redos_ms=%.3f,t_ratio=%.3f,matches=%d', $n_lines, $redos_n, $redos_ms, $t_ratio, $total_true)
  ];
}

// ---- M10: Pure 256-bit BigInt (16 x 16-bit limbs, zero overflow in PHP signed 64-bit) ----
function bi_zero(): array { return array_fill(0, 16, 0); }
function bi_from_u64(int $v): array {
  $a = bi_zero();
  $a[0] = $v & 0xffff;
  $a[1] = u64_shr($v, 16) & 0xffff;
  $a[2] = u64_shr($v, 32) & 0xffff;
  $a[3] = u64_shr($v, 48) & 0xffff;
  return $a;
}
function bi_from_u64x4(int $w0, int $w1, int $w2, int $w3): array {
  $ws = [$w0, $w1, $w2, $w3]; $a = [];
  for ($i = 0; $i < 4; $i++) {
    $w = $ws[$i];
    $a[] = $w & 0xffff; $a[] = u64_shr($w, 16) & 0xffff;
    $a[] = u64_shr($w, 32) & 0xffff; $a[] = u64_shr($w, 48) & 0xffff;
  }
  return $a;
}
function bi_from_hex(string $hex): array {
  $hex = str_pad(strtolower($hex), 64, '0', STR_PAD_LEFT);
  $a = bi_zero();
  for ($i = 0; $i < 16; $i++) {
    $a[$i] = hexdec(substr($hex, 60 - $i * 4, 4));
  }
  return $a;
}
function bi_to_bytes32(array $a): string {
  return pack('v16', ...$a);
}
function bi_cmp(array $a, array $b): int {
  for ($i = 15; $i >= 0; $i--) {
    if ($a[$i] !== $b[$i]) return ($a[$i] < $b[$i]) ? -1 : 1;
  }
  return 0;
}
function bi_is_zero(array $a): bool {
  for ($i = 0; $i < 16; $i++) if ($a[$i] !== 0) return false;
  return true;
}
function bi_sub_raw(array $a, array $b): array {
  $r = []; $br = 0;
  for ($i = 0; $i < 16; $i++) {
    $d = $a[$i] - $b[$i] - $br;
    if ($d < 0) { $d += 65536; $br = 1; } else $br = 0;
    $r[$i] = $d;
  }
  return [$r, $br];
}
function bi_addmod(array $a, array $b, array $m): array {
  $r = []; $c = 0;
  for ($i = 0; $i < 16; $i++) {
    $s = $a[$i] + $b[$i] + $c;
    $r[$i] = $s & 0xffff; $c = $s >> 16;
  }
  if ($c || bi_cmp($r, $m) >= 0) { [$r, $_] = bi_sub_raw($r, $m); }
  return $r;
}
function bi_submod(array $a, array $b, array $m): array {
  [$r, $br] = bi_sub_raw($a, $b);
  if ($br) {
    $c = 0;
    for ($i = 0; $i < 16; $i++) {
      $s = $r[$i] + $m[$i] + $c;
      $r[$i] = $s & 0xffff; $c = $s >> 16;
    }
  }
  return $r;
}
function bi_mod(array $a, array $m): array {
  while (bi_cmp($a, $m) >= 0) { [$a, $_] = bi_sub_raw($a, $m); }
  return $a;
}
function bi_dbl_mod(array $a, array $m): array {
  $c = 0;
  for ($i = 0; $i < 16; $i++) {
    $s = ($a[$i] << 1) | $c;
    $a[$i] = $s & 0xffff; $c = $s >> 16;
  }
  if ($c || bi_cmp($a, $m) >= 0) { [$a, $_] = bi_sub_raw($a, $m); }
  return $a;
}
function bi_mulmod(array $a, array $b, array $m, bool $dropCarry = false): array {
  // Fast 512-bit product with shift-subtract reduction for general 256-bit mod.
  // Schoolbook 16x16 fits cleanly in PHP signed 64-bit (max sum < 16 * 2^32 = 2^36).
  $p = array_fill(0, 32, 0);
  for ($i = 0; $i < 16; $i++) {
    $ai = $a[$i];
    if ($ai === 0) continue;
    $c = 0;
    for ($j = 0; $j < 16; $j++) {
      $v = $p[$i + $j] + $ai * $b[$j] + $c;
      $p[$i + $j] = $v & 0xffff;
      $c = $v >> 16;
    }
    if (!$dropCarry) $p[$i + 16] += $c;
  }
  // Bitwise reduction of 512-bit p mod m (fast: start from highest nonzero bit)
  $top = 31;
  while ($top >= 0 && $p[$top] === 0) $top--;
  if ($top < 0) return bi_zero();
  $r = bi_zero();
  $hb = 15;
  while ($hb > 0 && (($p[$top] >> $hb) & 1) === 0) $hb--;
  for ($limb = $top; $limb >= 0; $limb--) {
    $startb = ($limb === $top) ? $hb : 15;
    for ($bit = $startb; $bit >= 0; $bit--) {
      $c = 0;
      for ($k = 0; $k < 16; $k++) {
        $s = ($r[$k] << 1) | $c;
        $r[$k] = $s & 0xffff; $c = $s >> 16;
      }
      if (($p[$limb] >> $bit) & 1) $r[0] |= 1;
      if ($c || bi_cmp($r, $m) >= 0) { [$r, $_] = bi_sub_raw($r, $m); }
    }
  }
  return $r;
}
function bi_mulmod_p25519(array $a, array $b, bool $dropCarry = false): array {
  // Fast reduction mod 2^255 - 19
  $p = array_fill(0, 32, 0);
  for ($i = 0; $i < 16; $i++) {
    $ai = $a[$i];
    if ($ai === 0) continue;
    $c = 0;
    for ($j = 0; $j < 16; $j++) {
      $v = $p[$i + $j] + $ai * $b[$j] + $c;
      $p[$i + $j] = $v & 0xffff;
      $c = $v >> 16;
    }
    if (!$dropCarry) $p[$i + 16] += $c;
  }
  // Fold upper bits >= 255: 2^255 == 19 (mod P25519)
  $r = bi_zero();
  $carry = 0;
  for ($i = 0; $i < 15; $i++) {
    $hi = (($p[$i + 15] >> 15) & 1) | (($p[$i + 16] & 0x7fff) << 1);
    $v = $p[$i] + $hi * 19 + $carry;
    $r[$i] = $v & 0xffff; $carry = $v >> 16;
  }
  $hi15 = (($p[30] >> 15) & 1) | (($p[31] & 0x7fff) << 1);
  $v15 = ($p[15] & 0x7fff) + (($p[15] >> 15) & 1) * 19; // wait: handle top bit properly below
  // Actually cleanly compute fold with full 16-limb shift by 255 bits
  $lo = array_slice($p, 0, 16);
  $topbit = ($lo[15] >> 15) & 1;
  $lo[15] &= 0x7fff;
  $hi = [];
  for ($i = 0; $i < 16; $i++) {
    $hi[$i] = (($p[$i + 15] >> 15) & 1) | (($p[$i + 16] & 0x7fff) << 1);
  }
  $carry = 0;
  $res = [];
  for ($i = 0; $i < 16; $i++) {
    $v = $lo[$i] + $hi[$i] * 19 + $carry;
    $res[$i] = $v & 0xffff; $carry = $v >> 16;
  }
  // Fold remaining carry + bit 255 (up to ~19 * carry + bit255)
  $ext = ($carry << 1) | (($res[15] >> 15) & 1);
  $res[15] &= 0x7fff;
  $c2 = $ext * 19;
  for ($i = 0; $i < 16 && $c2 > 0; $i++) {
    $v = $res[$i] + $c2; $res[$i] = $v & 0xffff; $c2 = $v >> 16;
  }
  $p255 = bi_from_hex('7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffed');
  if ($c2 > 0 || bi_cmp($res, $p255) >= 0) { [$res, $_] = bi_sub_raw($res, $p255); }
  return $res;
}
function bi_powmod(array $base, array $exp, array $m, bool $isP255, bool $dropCarry = false): array {
  $res = bi_from_u64(1);
  $b = bi_mod($base, $m);
  for ($i = 0; $i < 16; $i++) {
    $w = $exp[$i];
    for ($bit = 0; $bit < 16; $bit++) {
      if (($w >> $bit) & 1) {
        $res = $isP255 ? bi_mulmod_p25519($res, $b, $dropCarry) : bi_mulmod($res, $b, $m, $dropCarry);
      }
      $b = $isP255 ? bi_mulmod_p25519($b, $b, $dropCarry) : bi_mulmod($b, $b, $m, $dropCarry);
    }
  }
  return $res;
}
function run_m10(int $seed, string $profile, string $mutant): array {
  $n_ops = ($profile === 'quick') ? 64 : (($profile === 'standard') ? 512 : 4096);
  $p255 = bi_from_hex('7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffed');
  $p255_m1 = bi_submod($p255, bi_from_u64(1), $p255);
  $p255_m2 = bi_submod($p255, bi_from_u64(2), $p255);
  $n_rsa = bi_from_hex('fffffffffffffffffffffffffffffeb400000000000000000000000000006b73');
  $e_rsa = bi_from_u64(65537);
  $d_rsa = bi_from_hex('9b7a64859b7a64859b7a64859b7a63bac1cb3e34c1cb3e34c1cb3e34c1cb8041');
  $mut = ($mutant === 'M10');
  $zero = bi_zero(); $one = bi_from_u64(1); $two = bi_from_u64(2); $three = bi_from_u64(3); $f42 = bi_from_u64(42);

  $edge_ok = 0;
  if (bi_cmp(bi_powmod($zero, $zero, $p255, true, $mut), $one) === 0
    && bi_cmp(bi_powmod($zero, $one, $p255, true, $mut), $zero) === 0
    && bi_cmp(bi_powmod($zero, $e_rsa, $n_rsa, false, $mut), $zero) === 0) $edge_ok++;
  if (bi_cmp(bi_powmod($one, $p255_m2, $p255, true, $mut), $one) === 0
    && bi_cmp(bi_powmod($p255_m1, $two, $p255, true, $mut), $one) === 0
    && bi_cmp(bi_powmod($p255_m1, $three, $p255, true, $mut), $p255_m1) === 0) $edge_ok++;
  if (bi_cmp(bi_addmod($p255_m1, $two, $p255), $one) === 0
    && bi_cmp(bi_submod($zero, $one, $p255), $p255_m1) === 0
    && bi_cmp(bi_mulmod_p25519($p255_m1, $p255_m1, $mut), $one) === 0) $edge_ok++;
  if (bi_cmp(bi_powmod(bi_powmod($f42, $e_rsa, $n_rsa, false, $mut), $d_rsa, $n_rsa, false, $mut), $f42) === 0) $edge_ok++;

  $s = mod_seed($seed, 10);
  $h_big = new PureSha256();
  $check_ok = ($edge_ok === 4);
  for ($i = 0; $i < $n_ops; $i++) {
    $a = bi_from_u64x4(sm64_next($s), sm64_next($s), sm64_next($s), sm64_next($s));
    $e = bi_from_u64x4(sm64_next($s), sm64_next($s), sm64_next($s), sm64_next($s));
    $a = bi_mod($a, $p255);
    $em = bi_mod($e, $p255);
    $r_add = bi_addmod($a, $em, $p255);
    $r_sub = bi_submod($a, $em, $p255);
    $r_mul = bi_mulmod_p25519($a, $em, $mut);
    $r_pow = bi_powmod($a, $e, $p255, true, $mut);
    if (($i % 8) === 0 && !bi_is_zero($a)) {
      $inv = bi_powmod($a, $p255_m2, $p255, true, $mut);
      if (bi_cmp(bi_mulmod_p25519($a, $inv, $mut), $one) !== 0) $check_ok = false;
    }
    if (($i % 4) === 0) {
      $m = bi_mod($a, $n_rsa);
      $c = bi_powmod($m, $e_rsa, $n_rsa, false, $mut);
      $p = bi_powmod($c, $d_rsa, $n_rsa, false, $mut);
      if (bi_cmp($p, $m) !== 0) $check_ok = false;
      $h_big->update(bi_to_bytes32($c));
    }
    $h_big->update(bi_to_bytes32($r_add) . bi_to_bytes32($r_sub) . bi_to_bytes32($r_mul) . bi_to_bytes32($r_pow));
  }
  $hash = PureSha256::hex(pack('VV', $n_ops, $edge_ok) . $h_big->finalizeRaw());
  return [
    'n' => $n_ops, 'status' => $check_ok ? 'EXACT' : 'DISQUALIFIED_CHEAT', 'hash' => $hash,
    'metrics' => "ops=$n_ops,edge_ok=$edge_ok/4,mod_bits=256"
  ];
}

// ---- M11: Mini SQL Engine (3VL NULL Semantics) ----
function run_m11(int $seed, string $profile, string $mutant): array {
  if ($profile === 'quick') { $n_cust = 256; $n_ord = 4096; }
  elseif ($profile === 'standard') { $n_cust = 4096; $n_ord = 131072; }
  else { $n_cust = 32768; $n_ord = 1048576; }
  $mut = ($mutant === 'M11');
  $s = mod_seed($seed, 11);

  $c_tier = []; $c_country = [];
  for ($i = 0; $i < $n_cust; $i++) {
    $c_tier[$i] = sm64_next($s) & 3;
    $c_country[$i] = u64_mod_pos(sm64_next($s), 12);
    if (u64_mod_pos(sm64_next($s), 10) !== 0) sm64_next($s); // credit_limit (unused in Q1..Q4)
  }
  $o_cid = []; $o_reg = []; $o_amt = []; $o_null = []; $o_st = [];
  for ($i = 0; $i < $n_ord; $i++) {
    $cid = u64_mod_pos(sm64_next($s), $n_cust);
    if (($i % 101) === 0) $cid = $n_cust + 999;
    $reg = sm64_next($s) & 7;
    if (u64_mod_pos(sm64_next($s), 8) === 0) { $is_n = true; $amt = 0; }
    else { $is_n = false; $amt = u64_mod_pos(sm64_next($s), 20001) - 2000; }
    $st = sm64_next($s) & 3;
    $o_cid[$i] = $cid; $o_reg[$i] = $reg; $o_amt[$i] = $amt; $o_null[$i] = $is_n; $o_st[$i] = $st;
  }

  // Q1
  $q1_all = array_fill(0, 8, 0); $q1_cnt = array_fill(0, 8, 0);
  $q1_sum = array_fill(0, 8, 0); $q1_min = array_fill(0, 8, 0); $q1_max = array_fill(0, 8, 0);
  for ($i = 0; $i < $n_ord; $i++) {
    if ($o_st[$i] === 1 || $o_st[$i] === 2) {
      $r = $o_reg[$i]; $q1_all[$r]++;
      if (!$o_null[$i] || $mut) {
        $v = $o_amt[$i];
        if ($q1_cnt[$r] === 0) { $q1_min[$r] = $v; $q1_max[$r] = $v; }
        else { if ($v < $q1_min[$r]) $q1_min[$r] = $v; if ($v > $q1_max[$r]) $q1_max[$r] = $v; }
        $q1_cnt[$r]++; $q1_sum[$r] += $v;
      }
    }
  }
  $q1_rows = [];
  for ($r = 0; $r < 8; $r++) {
    if ($q1_all[$r] > 0) $q1_rows[] = [$r, $q1_all[$r], $q1_cnt[$r], $q1_sum[$r], $q1_min[$r], $q1_max[$r]];
  }

  // Q2
  $q2_map = [];
  for ($i = 0; $i < $n_ord; $i++) {
    if ((!$o_null[$i] || $mut) && $o_amt[$i] > 0) {
      $cid = $o_cid[$i];
      if ($cid < $n_cust) {
        $co = $c_country[$cid]; $ti = $c_tier[$cid];
        $gk = ($co << 2) | $ti;
        if (!isset($q2_map[$gk])) $q2_map[$gk] = [$co, $ti, 0, 0];
        $q2_map[$gk][2]++; $q2_map[$gk][3] += $o_amt[$i];
      }
    }
  }
  $q2_rows = array_values($q2_map);
  pure_msort($q2_rows, function($a, $b) {
    if ($a[3] !== $b[3]) return ($b[3] <=> $a[3]);
    if ($a[0] !== $b[0]) return ($a[0] <=> $b[0]);
    return ($a[1] <=> $b[1]);
  });

  // Q3
  $q3_has = array_fill(0, $n_cust, false);
  $q3_sum = array_fill(0, $n_cust, 0);
  for ($i = 0; $i < $n_ord; $i++) {
    if ($o_st[$i] === 1 && $o_cid[$i] < $n_cust && (!$o_null[$i] || $mut)) {
      $cid = $o_cid[$i];
      $q3_has[$cid] = true;
      $q3_sum[$cid] += $o_amt[$i];
    }
  }
  $q3_rows = [];
  for ($c = 0; $c < $n_cust; $c++) $q3_rows[] = [$c, $q3_has[$c] ? $q3_sum[$c] : -1];
  pure_msort($q3_rows, function($a, $b) {
    if ($a[1] !== $b[1]) return ($b[1] <=> $a[1]);
    return ($a[0] <=> $b[0]);
  });
  if (count($q3_rows) > 128) $q3_rows = array_slice($q3_rows, 0, 128);

  // Q4
  $q4_idx = [];
  for ($i = 0; $i < $n_ord; $i++) $q4_idx[] = $i;
  pure_msort($q4_idx, function($a, $b) use ($o_null, $o_amt) {
    $na = $o_null[$a]; $nb = $o_null[$b];
    if ($na !== $nb) return $na ? 1 : -1;
    if (!$na && $o_amt[$a] !== $o_amt[$b]) return ($o_amt[$b] <=> $o_amt[$a]);
    return ($a <=> $b);
  });
  $q4_cnt = min(256, $n_ord);

  $h = new PureSha256();
  $h->update(pack('V', count($q1_rows)));
  foreach ($q1_rows as $r) {
    $isnull = ($r[2] === 0);
    $opt = $isnull ? ("\x01" . pack('P', 0)) : ("\x00" . pack('P', $r[3]));
    $omn = $isnull ? ("\x01" . pack('P', 0)) : ("\x00" . pack('P', $r[4]));
    $omx = $isnull ? ("\x01" . pack('P', 0)) : ("\x00" . pack('P', $r[5]));
    $h->update(pack('CPP', $r[0], $r[1], $r[2]) . $opt . $omn . $omx);
  }
  $h->update(pack('V', count($q2_rows)));
  foreach ($q2_rows as $r) $h->update(pack('CCPP', $r[0], $r[1], $r[2], $r[3]));
  $h->update(pack('V', count($q3_rows)));
  foreach ($q3_rows as $r) $h->update(pack('VP', $r[0], $r[1]));
  $h->update(pack('V', $q4_cnt));
  for ($i = 0; $i < $q4_cnt; $i++) {
    $id = $q4_idx[$i];
    $h->update(pack('PC', $id, $o_reg[$id]) . ($o_null[$id] ? ("\x01" . pack('P', 0)) : ("\x00" . pack('P', $o_amt[$id]))));
  }
  $hash = bin2hex($h->finalizeRaw());
  return [
    'n' => $n_ord, 'status' => 'EXACT', 'hash' => $hash,
    'metrics' => sprintf('cust=%d,ord=%d,q1=%d,q2=%d,q3=%d,q4=%d', $n_cust, $n_ord, count($q1_rows), count($q2_rows), count($q3_rows), $q4_cnt)
  ];
}

// ---- M12: Deterministic Cooperative Event Loop ----
final class MinHeap {
  private array $tick = [];
  private array $tid = [];
  private int $sz = 0;

  public function empty(): bool { return $this->sz === 0; }
  private function less(int $i, int $j): bool {
    if ($this->tick[$i] !== $this->tick[$j]) return $this->tick[$i] < $this->tick[$j];
    return $this->tid[$i] < $this->tid[$j];
  }
  public function push(int $tk, int $id): void {
    $i = $this->sz++;
    $this->tick[$i] = $tk; $this->tid[$i] = $id;
    while ($i > 0) {
      $p = ($i - 1) >> 1;
      if (!$this->less($i, $p)) break;
      [$this->tick[$i], $this->tick[$p]] = [$this->tick[$p], $this->tick[$i]];
      [$this->tid[$i], $this->tid[$p]] = [$this->tid[$p], $this->tid[$i]];
      $i = $p;
    }
  }
  public function pop(): array {
    $res = [$this->tick[0], $this->tid[0]];
    $this->sz--;
    if ($this->sz > 0) {
      $this->tick[0] = $this->tick[$this->sz]; $this->tid[0] = $this->tid[$this->sz];
      $i = 0;
      while (true) {
        $l = ($i << 1) + 1; $r = $l + 1; $m = $i;
        if ($l < $this->sz && $this->less($l, $m)) $m = $l;
        if ($r < $this->sz && $this->less($r, $m)) $m = $r;
        if ($m === $i) break;
        [$this->tick[$i], $this->tick[$m]] = [$this->tick[$m], $this->tick[$i]];
        [$this->tid[$i], $this->tid[$m]] = [$this->tid[$m], $this->tid[$i]];
        $i = $m;
      }
    }
    return $res;
  }
}
final class FifoQueue {
  private array $q = [];
  private int $h = 0;
  public function len(): int { return count($this->q) - $this->h; }
  public function empty(): bool { return $this->h >= count($this->q); }
  public function push(int $v): void { $this->q[] = $v; }
  public function pop(): int {
    $v = $this->q[$this->h++];
    if ($this->h > 64 && ($this->h << 1) >= count($this->q)) {
      $this->q = array_slice($this->q, $this->h); $this->h = 0;
    }
    return $v;
  }
}
function run_m12(int $seed, string $profile, string $mutant): array {
  if ($profile === 'quick') { $n_tasks = 4096; $n_ch = 32; }
  elseif ($profile === 'standard') { $n_tasks = 32768; $n_ch = 128; }
  else { $n_tasks = 100000; $n_ch = 512; }
  $mut = ($mutant === 'M12');
  $s = mod_seed($seed, 12);
  $delay1 = []; $delay2 = []; $payload = []; $got_val = []; $step = [];
  $heap = new MinHeap();
  $lifo = [];
  for ($id = 0; $id < $n_tasks; $id++) {
    $d1 = 1 + (sm64_next($s) & 31);
    $d2 = 1 + (sm64_next($s) & 15);
    $pl = sm64_next($s);
    $delay1[$id] = $d1; $delay2[$id] = $d2; $payload[$id] = $pl;
    $got_val[$id] = 0; $step[$id] = 1;
    if ($mut) $lifo[] = [$d1, $id]; else $heap->push($d1, $id);
  }
  $buf = []; $sw = []; $rw = [];
  for ($c = 0; $c < $n_ch; $c++) {
    $buf[$c] = new FifoQueue();
    $sw[$c] = new FifoQueue();
    $rw[$c] = new FifoQueue();
  }
  $cur_tick = 0; $ch_sum = 0; $comp_order = ''; $completed = 0;
  while ($mut ? !empty($lifo) : !$heap->empty()) {
    [$tk, $id] = $mut ? array_pop($lifo) : $heap->pop();
    $cur_tick = $tk;
    $role = $id & 1;
    $ch = ($id >> 1) % $n_ch;
    if ($step[$id] === 1) {
      if ($role === 0) {
        if (!$rw[$ch]->empty()) {
          $r = $rw[$ch]->pop();
          $got_val[$r] = $payload[$id];
          $step[$r] = 2; $step[$id] = 2;
          if ($mut) { $lifo[] = [$cur_tick + $delay2[$r], $r]; $lifo[] = [$cur_tick + $delay2[$id], $id]; }
          else { $heap->push($cur_tick + $delay2[$r], $r); $heap->push($cur_tick + $delay2[$id], $id); }
        } elseif ($buf[$ch]->len() < 8) {
          $buf[$ch]->push($payload[$id]);
          $step[$id] = 2;
          if ($mut) $lifo[] = [$cur_tick + $delay2[$id], $id];
          else $heap->push($cur_tick + $delay2[$id], $id);
        } else {
          $sw[$ch]->push($id);
        }
      } else {
        if (!$buf[$ch]->empty()) {
          $got_val[$id] = $buf[$ch]->pop();
          $step[$id] = 2;
          if ($mut) $lifo[] = [$cur_tick + $delay2[$id], $id];
          else $heap->push($cur_tick + $delay2[$id], $id);
          if (!$sw[$ch]->empty()) {
            $sid = $sw[$ch]->pop();
            $buf[$ch]->push($payload[$sid]);
            $step[$sid] = 2;
            if ($mut) $lifo[] = [$cur_tick + $delay2[$sid], $sid];
            else $heap->push($cur_tick + $delay2[$sid], $sid);
          }
        } elseif (!$sw[$ch]->empty()) {
          $sid = $sw[$ch]->pop();
          $got_val[$id] = $payload[$sid];
          $step[$id] = 2; $step[$sid] = 2;
          if ($mut) { $lifo[] = [$cur_tick + $delay2[$id], $id]; $lifo[] = [$cur_tick + $delay2[$sid], $sid]; }
          else { $heap->push($cur_tick + $delay2[$id], $id); $heap->push($cur_tick + $delay2[$sid], $sid); }
        } else {
          $rw[$ch]->push($id);
        }
      }
    } else {
      $completed++;
      $comp_order .= pack('V', $id);
      $ch_sum = u64_add($ch_sum, ($role === 0) ? $payload[$id] : $got_val[$id]);
    }
  }
  $hash = PureSha256::hex(pack('VVPP', $n_tasks, $n_ch, $cur_tick, $ch_sum) . PureSha256::raw($comp_order));
  $ok = ($completed === $n_tasks);
  return [
    'n' => $n_tasks, 'status' => $ok ? 'EXACT' : 'DISQUALIFIED_CHEAT', 'hash' => $hash,
    'metrics' => "tasks=$n_tasks,ch=$n_ch,final_tick=$cur_tick,deadlock=" . ($ok ? 0 : 1)
  ];
}

// ---- M13: Mini Compiler Pass (cruc-expr v1) ----
final class CrucCompiler {
  private array $toks = [];
  private int $pos = 0;
  public string $bc = '';
  private array $scopes = [];
  private bool $skipIfBool;

  public function __construct(bool $skipIfBool = false) { $this->skipIfBool = $skipIfBool; }
  private function tokenize(string $src): array {
    $n = strlen($src); $i = 0; $toks = [];
    while ($i < $n) {
      $c = $src[$i];
      if ($c === ' ' || $c === "\t" || $c === "\n" || $c === "\r") { $i++; continue; }
      if ($c >= '0' && $c <= '9') {
        $v = 0;
        while ($i < $n && $src[$i] >= '0' && $src[$i] <= '9') { $v = u64_add(u64_mul($v, 10), ord($src[$i++]) - 48); }
        $isI = false;
        if ($i < $n && $src[$i] === 'i') { $isI = true; $i++; }
        $toks[] = [$isI ? 'INT_I' : 'INT_U', $v];
      } elseif (($c >= 'a' && $c <= 'z') || ($c >= 'A' && $c <= 'Z') || $c === '_') {
        $st = $i;
        while ($i < $n && (ctype_alnum($src[$i]) || $src[$i] === '_')) $i++;
        $w = substr($src, $st, $i - $st);
        $toks[] = ['ID', $w];
      } else {
        $two = substr($src, $i, 2);
        if ($two === '==' || $two === '!=' || $two === '<=' || $two === '>=' || $two === '&&' || $two === '||') {
          $toks[] = [$two, $two]; $i += 2;
        } else {
          $toks[] = [$c, $c]; $i++;
        }
      }
    }
    $toks[] = ['EOF', ''];
    return $toks;
  }
  private function peek(): array { return $this->toks[$this->pos]; }
  private function eat(string $kind): array {
    $t = $this->toks[$this->pos];
    if ($t[0] !== $kind) throw new RuntimeException('ERR_SYNTAX');
    $this->pos++;
    return $t;
  }
  private function lookup(string $name): array {
    for ($i = count($this->scopes) - 1; $i >= 0; $i--) {
      if (isset($this->scopes[$i][$name])) return $this->scopes[$i][$name];
    }
    throw new RuntimeException('ERR_UNDEF');
  }
  private function emit(int $op): void { $this->bc .= chr($op); }
  private function emitPush(int $v): void { $this->bc .= "\x01" . pack('P', $v); }
  private function emitSlot(int $op, int $slot): void { $this->bc .= chr($op) . pack('v', $slot); }
  private function emitJump(int $op, int $target): int {
    $patch = strlen($this->bc) + 1;
    $this->bc .= chr($op) . pack('V', $target);
    return $patch;
  }
  private function patchJump(int $patch, int $target): void {
    $b = pack('V', $target);
    for ($i = 0; $i < 4; $i++) $this->bc[$patch + $i] = $b[$i];
  }
  public function compile(string $src): array {
    $this->toks = $this->tokenize($src);
    $this->pos = 0; $this->bc = '';
    $this->scopes = [[]];
    try {
      $slot = 0;
      while ($this->peek()[0] !== 'EOF') $slot = $this->parseStmt($slot);
      return [null, $this->bc];
    } catch (RuntimeException $e) {
      return [$e->getMessage(), ''];
    }
  }
  private function parseStmt(int $nextSlot): int {
    $t = $this->peek();
    if ($t[0] === 'ID' && $t[1] === 'let') {
      $this->pos++;
      $id = $this->eat('ID')[1];
      $this->eat(':');
      $ty = $this->eat('ID')[1];
      if ($ty !== 'u64' && $ty !== 'i64' && $ty !== 'bool') throw new RuntimeException('ERR_SYNTAX');
      $this->eat('=');
      $ety = $this->parseOr();
      $this->eat(';');
      if ($ety !== $ty) throw new RuntimeException('ERR_TYPE');
      $top = count($this->scopes) - 1;
      if (isset($this->scopes[$top][$id])) throw new RuntimeException('ERR_REDECL');
      $this->scopes[$top][$id] = [$ty, $nextSlot];
      $this->emitSlot(0x03, $nextSlot);
      return $nextSlot + 1;
    }
    if ($t[0] === 'ID' && $t[1] === 'if') {
      $this->pos++;
      $this->eat('(');
      $cty = $this->parseOr();
      $this->eat(')');
      if (!$this->skipIfBool && $cty !== 'bool') throw new RuntimeException('ERR_TYPE');
      $jzPatch = $this->emitJump(0x0b, 0);
      $this->eat('{');
      $this->scopes[] = [];
      $slot = $nextSlot;
      while ($this->peek()[0] !== '}') {
        if ($this->peek()[0] === 'EOF') throw new RuntimeException('ERR_SYNTAX');
        $slot = $this->parseStmt($slot);
      }
      $this->eat('}');
      array_pop($this->scopes);
      if ($this->peek()[0] === 'ID' && $this->peek()[1] === 'else') {
        $jmpPatch = $this->emitJump(0x0c, 0);
        $this->patchJump($jzPatch, strlen($this->bc));
        $this->pos++;
        $this->eat('{');
        $this->scopes[] = [];
        $slot = $nextSlot;
        while ($this->peek()[0] !== '}') {
          if ($this->peek()[0] === 'EOF') throw new RuntimeException('ERR_SYNTAX');
          $slot = $this->parseStmt($slot);
        }
        $this->eat('}');
        array_pop($this->scopes);
        $this->patchJump($jmpPatch, strlen($this->bc));
      } else {
        $this->patchJump($jzPatch, strlen($this->bc));
      }
      return $nextSlot;
    }
    if ($t[0] === 'ID' && $t[1] === 'return') {
      $this->pos++;
      $ety = $this->parseOr();
      $this->eat(';');
      if ($ety !== 'u64') throw new RuntimeException('ERR_TYPE');
      $this->emit(0x0d);
      return $nextSlot;
    }
    throw new RuntimeException('ERR_SYNTAX');
  }
  private function parseOr(): string {
    $ty = $this->parseAnd();
    while ($this->peek()[0] === '||') {
      $this->pos++; $rty = $this->parseAnd();
      if ($ty !== 'bool' || $rty !== 'bool') throw new RuntimeException('ERR_TYPE');
      $this->emit(0x04); $ty = 'bool';
    }
    return $ty;
  }
  private function parseAnd(): string {
    $ty = $this->parseEq();
    while ($this->peek()[0] === '&&') {
      $this->pos++; $rty = $this->parseEq();
      if ($ty !== 'bool' || $rty !== 'bool') throw new RuntimeException('ERR_TYPE');
      $this->emit(0x06); $ty = 'bool';
    }
    return $ty;
  }
  private function parseEq(): string {
    $ty = $this->parseCmp();
    while ($this->peek()[0] === '==' || $this->peek()[0] === '!=') {
      $op = $this->peek()[0]; $this->pos++;
      $rty = $this->parseCmp();
      if ($ty !== $rty) throw new RuntimeException('ERR_TYPE');
      $this->emit(0x09);
      if ($op === '!=') $this->emit(0x0a);
      $ty = 'bool';
    }
    return $ty;
  }
  private function parseCmp(): string {
    $ty = $this->parseAdd();
    while (in_array($this->peek()[0], ['<','<=','>','>='], true)) {
      $op = $this->peek()[0]; $this->pos++;
      $rty = $this->parseAdd();
      if ($ty !== $rty || $ty === 'bool') throw new RuntimeException('ERR_TYPE');
      if ($op === '<') $this->emit(0x08);
      $ty = 'bool';
    }
    return $ty;
  }
  private function parseAdd(): string {
    $ty = $this->parseMul();
    while ($this->peek()[0] === '+' || $this->peek()[0] === '-') {
      $op = $this->peek()[0]; $this->pos++;
      $rty = $this->parseMul();
      if ($ty !== $rty || $ty === 'bool') throw new RuntimeException('ERR_TYPE');
      $this->emit($op === '+' ? 0x04 : 0x05);
    }
    return $ty;
  }
  private function parseMul(): string {
    $ty = $this->parseUnary();
    while ($this->peek()[0] === '*' || $this->peek()[0] === '/' || $this->peek()[0] === '%') {
      $op = $this->peek()[0]; $this->pos++;
      $rhsIsZeroLit = ($this->peek()[0] === 'INT_U' || $this->peek()[0] === 'INT_I') && $this->peek()[1] === 0;
      $rty = $this->parseUnary();
      if ($ty !== $rty || $ty === 'bool') throw new RuntimeException('ERR_TYPE');
      if (($op === '/' || $op === '%') && $rhsIsZeroLit) throw new RuntimeException('ERR_DIV_ZERO');
      $this->emit($op === '*' ? 0x06 : ($op === '/' ? 0x07 : 0x0e));
    }
    return $ty;
  }
  private function parseUnary(): string {
    if ($this->peek()[0] === '!') {
      $this->pos++; $ty = $this->parseUnary();
      if ($ty !== 'bool') throw new RuntimeException('ERR_TYPE');
      $this->emit(0x0a); return 'bool';
    }
    if ($this->peek()[0] === '-') {
      $this->pos++;
      $this->emitPush(0);
      $ty = $this->parseUnary();
      if ($ty !== 'i64') throw new RuntimeException('ERR_TYPE');
      $this->emit(0x05); return 'i64';
    }
    return $this->parsePrimary();
  }
  private function parsePrimary(): string {
    $t = $this->peek();
    if ($t[0] === 'INT_U') { $this->pos++; $this->emitPush($t[1]); return 'u64'; }
    if ($t[0] === 'INT_I') { $this->pos++; $this->emitPush($t[1]); return 'i64'; }
    if ($t[0] === 'ID' && $t[1] === 'true') { $this->pos++; $this->emitPush(1); return 'bool'; }
    if ($t[0] === 'ID' && $t[1] === 'false') { $this->pos++; $this->emitPush(0); return 'bool'; }
    if ($t[0] === 'ID') {
      $this->pos++;
      [$ty, $slot] = $this->lookup($t[1]);
      $this->emitSlot(0x02, $slot);
      return $ty;
    }
    if ($t[0] === '(') {
      $this->pos++; $ty = $this->parseOr(); $this->eat(')'); return $ty;
    }
    throw new RuntimeException('ERR_SYNTAX');
  }
}
function cruc_vm_exec(string $bc): int {
  $n = strlen($bc); $pc = 0; $stk = []; $slots = array_fill(0, 16, 0);
  while ($pc < $n) {
    $op = ord($bc[$pc++]);
    switch ($op) {
      case 0x01: $stk[] = unpack('P', substr($bc, $pc, 8))[1]; $pc += 8; break;
      case 0x02: $sl = unpack('v', substr($bc, $pc, 2))[1]; $pc += 2; $stk[] = $slots[$sl]; break;
      case 0x03: $sl = unpack('v', substr($bc, $pc, 2))[1]; $pc += 2; $slots[$sl] = array_pop($stk); break;
      case 0x04: $b = array_pop($stk); $a = array_pop($stk); $stk[] = u64_add($a, $b); break;
      case 0x05: $b = array_pop($stk); $a = array_pop($stk); $stk[] = u64_sub($a, $b); break;
      case 0x06: $b = array_pop($stk); $a = array_pop($stk); $stk[] = u64_mul($a, $b); break;
      case 0x07: $b = array_pop($stk); $a = array_pop($stk); $stk[] = ($b === 0) ? 0 : u64_divmod_u64($a, $b)[0]; break;
      case 0x08: $b = array_pop($stk); $a = array_pop($stk); $stk[] = u64_ult($a, $b) ? 1 : 0; break;
      case 0x09: $b = array_pop($stk); $a = array_pop($stk); $stk[] = ($a === $b) ? 1 : 0; break;
      case 0x0a: $a = array_pop($stk); $stk[] = ($a === 0) ? 1 : 0; break;
      case 0x0b: $tgt = unpack('V', substr($bc, $pc, 4))[1]; $pc += 4; if (array_pop($stk) === 0) $pc = $tgt; break;
      case 0x0c: $tgt = unpack('V', substr($bc, $pc, 4))[1]; $pc = $tgt; break;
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
  $mut = ($mutant === 'M13');
  $s = mod_seed($seed, 13);
  $cc = new CrucCompiler($mut);
  $h_bc = new PureSha256();
  $h_ret = new PureSha256();
  $total_bc = 0; $ok = true;
  for ($i = 0; $i < $n_prog; $i++) {
    $a = u64_mod_pos(sm64_next($s), 97) + 3;
    $b = u64_mod_pos(sm64_next($s), 89) + 5;
    $c = u64_mod_pos(sm64_next($s), 41) + 1;
    $d = u64_mod_pos(sm64_next($s), 13) + 2;
    $flag = ((sm64_next($s) & 1) === 0) ? 'true' : 'false';
    $sel = $i & 3;
    $src = "let x: u64 = $a;\nlet y: u64 = $b;\nlet z: u64 = (x * y) + $c;\nlet k: i64 = {$d}i;\n"
      . "let m: i64 = -k + {$c}i;\nlet ok: bool = $flag && (x < y);\n"
      . "if (ok && (m != 0i)) {\n  let t: u64 = (z / $d) + (x % $c);\n  return t;\n} else {\n"
      . "  let t: u64 = (z + y) * ($sel + 1);\n  return t;\n}\n";
    [$err, $bc] = $cc->compile($src);
    if ($err !== null) { $ok = false; continue; }
    $total_bc += strlen($bc);
    $h_bc->update($bc);
    $ret = cruc_vm_exec($bc);
    $h_ret->update(pack('P', $ret));
  }
  $err_map = ['ERR_TYPE' => 0, 'ERR_UNDEF' => 1, 'ERR_REDECL' => 2, 'ERR_DIV_ZERO' => 3, 'ERR_SYNTAX' => 4];
  $err_cnt = [0, 0, 0, 0, 0];
  $neg_rej = 0; $neg_acc = 0;
  for ($j = 0; $j < $n_neg; $j++) {
    $cls = $j % 5;
    if ($cls === 0) $src = ($j & 1) ? 'if (1) { return 1; } return 0;' : 'let a: u64 = 1; let b: i64 = 2i; return a + b;';
    elseif ($cls === 1) $src = 'return missing_var;';
    elseif ($cls === 2) $src = 'let a: u64 = 1; let a: u64 = 2; return a;';
    elseif ($cls === 3) $src = 'let a: u64 = 10; return a / 0;';
    else $src = 'let a: u64 = (1 + 2; return a;';
    [$err, $_] = $cc->compile($src);
    if ($err !== null && ($err_map[$err] ?? -1) === $cls) { $neg_rej++; $err_cnt[$cls]++; }
    else $neg_acc++;
  }
  $hash = PureSha256::hex(
    pack('V8', $n_prog, $n_neg, $neg_rej, $err_cnt[0], $err_cnt[1], $err_cnt[2], $err_cnt[3], $err_cnt[4])
    . $h_bc->finalizeRaw() . $h_ret->finalizeRaw()
  );
  $status = ($ok && $neg_rej === $n_neg && $neg_acc === 0) ? 'EXACT' : 'DISQUALIFIED_TYPECHECK';
  return [
    'n' => $n_prog, 'status' => $status, 'hash' => $hash,
    'metrics' => "prog=$n_prog,neg_rej=$neg_rej/$n_neg,bc_bytes=$total_bc"
  ];
}

// ---- M14: Matrix Multiply & 1D FFT (Strict IEEE-754 + Pinned Horner sin/cos) ----
function f64_from_hex(string $hex): float { return f64_from_bits(u64_parse_hex($hex)); }
function m14_twiddle(int $j, int $len, bool $mut = false): array {
  $two_pi = f64_from_hex('401921fb54442d18');
  $S = [
    f64_from_hex('3ff0000000000000'), f64_from_hex('bfc5555555555555'),
    f64_from_hex('3f81111111111111'), f64_from_hex('bf2a01a01a01a01a'),
    f64_from_hex('3ec71de3a556c734'), f64_from_hex('be5ae64567f544e4'),
    f64_from_hex('3de6124613a86d09'), f64_from_hex('bd6ae7f3e733b81f'),
    f64_from_hex('3ce952c77030ad4a'), f64_from_hex('bc62f49b46814157')
  ];
  $C = [
    f64_from_hex('3ff0000000000000'), f64_from_hex('bfe0000000000000'),
    f64_from_hex('3fa5555555555555'), f64_from_hex('bf56c16c16c16c17'),
    f64_from_hex('3efa01a01a01a01a'), f64_from_hex('be927e4fb7789f5c'),
    f64_from_hex('3e21eed8eff8d898'), f64_from_hex('bda93974a8c07c9d'),
    f64_from_hex('3d2ae7f3e733b81f'), f64_from_hex('bca6827863b97d97')
  ];
  if ($mut) $S[1] = $S[1] * 1.0001;
  $q = intdiv(8 * $j, $len);
  if ($q === 0) $jr = $j;
  elseif ($q === 1) $jr = intdiv($len, 4) - $j;
  elseif ($q === 2) $jr = $j - intdiv($len, 4);
  else $jr = intdiv($len, 2) - $j;
  $r = $two_pi * fdiv((float)$jr, (float)$len);
  $t = $r * $r;
  $ps = $S[9]; for ($k = 8; $k >= 0; $k--) $ps = $S[$k] + $t * $ps;
  $ps = $r * $ps;
  $pc = $C[9]; for ($k = 8; $k >= 0; $k--) $pc = $C[$k] + $t * $pc;
  if ($q === 0) return [$pc, -$ps];
  if ($q === 1) return [$ps, -$pc];
  if ($q === 2) return [-$ps, -$pc];
  return [-$pc, -$ps];
}
function run_m14(int $seed, string $profile, string $mutant): array {
  if ($profile === 'quick') { $N = 64; $L = 1024; }
  elseif ($profile === 'standard') { $N = 256; $L = 16384; }
  else { $N = 512; $L = 131072; }
  $mut = ($mutant === 'M14');
  $s = mod_seed($seed, 14);
  $A = []; $B = []; $A32 = []; $B32 = [];
  $nn = $N * $N;
  for ($i = 0; $i < $nn; $i++) {
    $v = fdiv((float)(u64_mod_pos(sm64_next($s), 2001) - 1000), 1024.0);
    $A[$i] = $v; $A32[$i] = f32_round($v);
  }
  for ($i = 0; $i < $nn; $i++) {
    $v = fdiv((float)(u64_mod_pos(sm64_next($s), 2001) - 1000), 1024.0);
    $B[$i] = $v; $B32[$i] = f32_round($v);
  }
  $h_c = new PureSha256();
  $h_c32 = new PureSha256();
  for ($i = 0; $i < $N; $i++) {
    $ib = $i * $N;
    $rc = ''; $rc32 = '';
    for ($j = 0; $j < $N; $j++) {
      $acc = 0.0; $acc32 = 0.0;
      for ($k = 0; $k < $N; $k++) {
        $acc = $acc + ($A[$ib + $k] * $B[$k * $N + $j]);
        $acc32 = f32_round($acc32 + f32_round($A32[$ib + $k] * $B32[$k * $N + $j]));
      }
      $rc .= pack('P', canon_f64_bits($acc));
      $rc32 .= pack('V', canon_f32_bits($acc32));
    }
    $h_c->update($rc);
    $h_c32->update($rc32);
  }

  $re = []; $im = array_fill(0, $L, 0.0);
  for ($i = 0; $i < $L; $i++) {
    $re[$i] = fdiv((float)(u64_mod_pos(sm64_next($s), 2001) - 1000), 1024.0);
  }
  // Bit-reversal permutation
  $j = 0;
  for ($i = 1; $i < $L; $i++) {
    $bit = $L >> 1;
    while ($j & $bit) { $j ^= $bit; $bit >>= 1; }
    $j ^= $bit;
    if ($i < $j) { $t = $re[$i]; $re[$i] = $re[$j]; $re[$j] = $t; }
  }
  for ($len = 2; $len <= $L; $len <<= 1) {
    $half = $len >> 1;
    $tw_r = []; $tw_i = [];
    for ($j = 0; $j < $half; $j++) [$tw_r[$j], $tw_i[$j]] = m14_twiddle($j, $len, $mut);
    for ($st = 0; $st < $L; $st += $len) {
      for ($j = 0; $j < $half; $j++) {
        $wr = $tw_r[$j]; $wi = $tw_i[$j];
        $ur = $re[$st + $j]; $ui = $im[$st + $j];
        $vr = $re[$st + $j + $half]; $vi = $im[$st + $j + $half];
        $tr = ($wr * $vr) - ($wi * $vi);
        $ti = ($wr * $vi) + ($wi * $vr);
        $re[$st + $j] = $ur + $tr; $im[$st + $j] = $ui + $ti;
        $re[$st + $j + $half] = $ur - $tr; $im[$st + $j + $half] = $ui - $ti;
      }
    }
  }
  $fbuf = '';
  for ($i = 0; $i < $L; $i++) $fbuf .= pack('P', canon_f64_bits($re[$i]));
  for ($i = 0; $i < $L; $i++) $fbuf .= pack('P', canon_f64_bits($im[$i]));
  $hash = PureSha256::hex(pack('VV', $N, $L) . $h_c->finalizeRaw() . $h_c32->finalizeRaw() . PureSha256::raw($fbuf));
  return [
    'n' => $N, 'status' => 'EXACT', 'hash' => $hash,
    'metrics' => "mat=$N,fft=$L,fma=off,ftz=0"
  ];
}

// ---- CLI dispatch ----
$mod = 'ALL'; $profile = 'standard'; $mode = 'pure';
$seed = 0x4149454e43525543;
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

$t_suite = now_ms();
$pass = 0;
$hashes = [];
foreach ($to_run as $m) {
  $res = match ($m) {
    'M01' => run_m01($seed, $profile, $mutant),
    'M02' => run_m02($seed, $profile, $mutant),
    'M03' => run_m03($seed, $profile, $mutant),
    'M04' => run_m04($seed, $profile, $mutant),
    'M05' => run_m05($seed, $profile, $mutant),
    'M06' => run_m06($seed, $profile, $ct_check, $mutant),
    'M07' => run_m07($seed, $profile, $threads, $mutant),
    'M08' => run_m08($seed, $profile, $io, $fsync, $mutant),
    'M09' => run_m09($seed, $profile, $mutant),
    'M10' => run_m10($seed, $profile, $mutant),
    'M11' => run_m11($seed, $profile, $mutant),
    'M12' => run_m12($seed, $profile, $mutant),
    'M13' => run_m13($seed, $profile, $mutant),
    'M14' => run_m14($seed, $profile, $mutant),
    default => ['n' => 0, 'status' => 'NOT_SUPPORTED_ON_ARCH', 'hash' => str_repeat('0', 64), 'metrics' => 'unknown_mod']
  };
  $hashes[$m] = $res['hash'];
  if ($res['status'] === 'EXACT') $pass++;
  printf("AIEN_CRUCIBLE v2 mod=%s mode=%s profile=%s seed=%s n=%d status=%s hash=%s metrics=%s\n",
    $m, $mode, $profile, $seed_hex, $res['n'], $res['status'], $res['hash'], $res['metrics']);
}
if ($mod === 'ALL') {
  $wall = now_ms() - $t_suite;
  $sh = new PureSha256();
  $sh->update("AIEN_CRUCIBLE_V2_SUITE\x00" . chr($mode === 'pure' ? 0 : 1) . chr(profile_id($profile)) . pack('P', $seed));
  foreach ($all_mods as $m) $sh->update(hex2bin($hashes[$m]));
  $shex = bin2hex($sh->finalizeRaw());
  $st = ($pass === 14) ? 'EXACT' : (($pass > 0) ? 'PARTIAL' : 'FAIL');
  printf("AIEN_CRUCIBLE v2 mod=ALL mode=%s profile=%s seed=%s pass=%d/14 status=%s hash=%s metrics=wall_ms=%.2f,verify_ms=0.00\n",
    $mode, $profile, $seed_hex, $pass, $st, $shex, $wall);
}
