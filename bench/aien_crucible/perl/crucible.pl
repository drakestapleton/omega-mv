#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# AIEN Crucible v1.0 - Perl 5 competitor (zero external modules).
# Run: perl crucible.pl [N_FRAMES]
use strict;
use warnings;
no warnings 'portable';

my @SH_K = (
  0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
  0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
  0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
  0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
  0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
  0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
  0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
  0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
);

my $M64     = 0xffffffffffffffff;
my $C_GAMMA = 0x9e3779b97f4a7c15;
my $C_M1    = 0xbf58476d1ce4e5b9;
my $C_M2    = 0x94d049bb133111eb;
my @E2M1 = (
  0,2,4,6,8,12,16,24,
  0,$M64-1,$M64-3,$M64-5,$M64-7,$M64-11,$M64-15,$M64-23
);

sub u64_add {
  my ($a, $b) = @_;
  my $lo = ($a & 0xffffffff) + ($b & 0xffffffff);
  my $hi = (($a >> 32) & 0xffffffff) + (($b >> 32) & 0xffffffff) + ($lo >> 32);
  return (($hi & 0xffffffff) << 32) | ($lo & 0xffffffff);
}

sub u64_sub {
  my ($a, $b) = @_;
  my $alo = $a & 0xffffffff;
  my $blo = $b & 0xffffffff;
  my $borrow = ($alo < $blo) ? 1 : 0;
  my $lo = ($alo - $blo) & 0xffffffff;
  my $hi = ((($a >> 32) & 0xffffffff) - (($b >> 32) & 0xffffffff) - $borrow) & 0xffffffff;
  return ($hi << 32) | $lo;
}

sub u64_mul {
  my ($a, $b) = @_;
  my $alo = $a & 0xffffffff;
  my $ahi = ($a >> 32) & 0xffffffff;
  my $blo = $b & 0xffffffff;
  my $bhi = ($b >> 32) & 0xffffffff;
  my $t0 = $alo * ($blo & 0xffff);
  my $t1 = $alo * ($blo >> 16);
  my $s  = $t0 + (($t1 & 0xffff) << 16);
  my $lo32 = $s & 0xffffffff;
  my $c1 = ($s >> 32) + ($t1 >> 16);
  my $c2 = (($alo & 0xffff) * $bhi) + ((($alo >> 16) * ($bhi & 0xffff)) << 16);
  my $c3 = (($ahi & 0xffff) * $blo) + ((($ahi >> 16) * ($blo & 0xffff)) << 16);
  my $hi32 = ($c1 + ($c2 & 0xffffffff) + ($c3 & 0xffffffff)) & 0xffffffff;
  return ($hi32 << 32) | $lo32;
}

my @sh_w = (0) x 64;
my @sh_h = (0) x 8;
my @sh_pad = (0) x 128;

sub rotr32 {
  my ($x, $n) = @_;
  return (($x >> $n) | (($x << (32 - $n)) & 0xffffffff)) & 0xffffffff;
}

sub sha256_compress {
  my ($data, $off) = @_;
  for my $i (0..15) {
    my $o = $off + ($i << 2);
    $sh_w[$i] = (($data->[$o] << 24) | ($data->[$o+1] << 16) | ($data->[$o+2] << 8) | $data->[$o+3]) & 0xffffffff;
  }
  for my $i (16..63) {
    my $w15 = $sh_w[$i-15]; my $w2 = $sh_w[$i-2];
    my $s0 = rotr32($w15, 7) ^ rotr32($w15, 18) ^ ($w15 >> 3);
    my $s1 = rotr32($w2, 17) ^ rotr32($w2, 19) ^ ($w2 >> 10);
    $sh_w[$i] = ($sh_w[$i-16] + $s0 + $sh_w[$i-7] + $s1) & 0xffffffff;
  }
  my ($a,$b,$c,$d,$e,$f,$g,$hv) = @sh_h;
  for my $i (0..63) {
    my $s1 = rotr32($e, 6) ^ rotr32($e, 11) ^ rotr32($e, 25);
    my $ch = ($e & $f) ^ ((~$e & 0xffffffff) & $g);
    my $t1 = ($hv + $s1 + $ch + $SH_K[$i] + $sh_w[$i]) & 0xffffffff;
    my $s0 = rotr32($a, 2) ^ rotr32($a, 13) ^ rotr32($a, 22);
    my $maj = ($a & $b) ^ ($a & $c) ^ ($b & $c);
    my $t2 = ($s0 + $maj) & 0xffffffff;
    $hv=$g; $g=$f; $f=$e; $e=($d+$t1)&0xffffffff;
    $d=$c; $c=$b; $b=$a; $a=($t1+$t2)&0xffffffff;
  }
  $sh_h[0]=($sh_h[0]+$a)&0xffffffff; $sh_h[1]=($sh_h[1]+$b)&0xffffffff;
  $sh_h[2]=($sh_h[2]+$c)&0xffffffff; $sh_h[3]=($sh_h[3]+$d)&0xffffffff;
  $sh_h[4]=($sh_h[4]+$e)&0xffffffff; $sh_h[5]=($sh_h[5]+$f)&0xffffffff;
  $sh_h[6]=($sh_h[6]+$g)&0xffffffff; $sh_h[7]=($sh_h[7]+$hv)&0xffffffff;
}

sub sha256_bytes {
  my ($data, $n, $out, $out_off) = @_;
  @sh_h = (0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19);
  my $full = $n >> 6;
  for (my $i = 0; $i < $full; $i++) { sha256_compress($data, $i << 6); }
  @sh_pad = (0) x 128;
  my $rem = $n & 63;
  my $base = $full << 6;
  for (my $i = 0; $i < $rem; $i++) { $sh_pad[$i] = $data->[$base + $i]; }
  $sh_pad[$rem] = 0x80;
  my $blks = ($rem >= 56) ? 2 : 1;
  my $bits = $n * 8;
  my $lp = $blks * 64 - 8;
  for my $i (0..7) { $sh_pad[$lp + $i] = ($bits >> ((7 - $i) * 8)) & 255; }
  for (my $i = 0; $i < $blks; $i++) { sha256_compress(\@sh_pad, $i << 6); }
  for my $i (0..7) {
    my $v = $sh_h[$i];
    $out->[$out_off + $i*4]   = ($v >> 24) & 255;
    $out->[$out_off + $i*4+1] = ($v >> 16) & 255;
    $out->[$out_off + $i*4+2] = ($v >> 8) & 255;
    $out->[$out_off + $i*4+3] = $v & 255;
  }
}

sub sm64_mix {
  my ($z) = @_;
  $z = u64_mul($z ^ ($z >> 30), $C_M1);
  $z = u64_mul($z ^ ($z >> 27), $C_M2);
  return $z ^ ($z >> 31);
}

sub clz64 {
  my ($x) = @_;
  my $n = 0;
  if (($x & 0xffffffff00000000) == 0) { $n += 32; $x <<= 32; }
  if (($x & 0xffff000000000000) == 0) { $n += 16; $x <<= 16; }
  if (($x & 0xff00000000000000) == 0) { $n += 8;  $x <<= 8;  }
  if (($x & 0xf000000000000000) == 0) { $n += 4;  $x <<= 4;  }
  if (($x & 0xc000000000000000) == 0) { $n += 2;  $x <<= 2;  }
  if (($x & 0x8000000000000000) == 0) { $n += 1; }
  return $n;
}

sub ctz64 {
  my ($x) = @_;
  my $n = 0;
  if (($x & 0xffffffff) == 0) { $n += 32; $x >>= 32; }
  if (($x & 0xffff) == 0)     { $n += 16; $x >>= 16; }
  if (($x & 0xff) == 0)       { $n += 8;  $x >>= 8;  }
  if (($x & 0xf) == 0)        { $n += 4;  $x >>= 4;  }
  if (($x & 0x3) == 0)        { $n += 2;  $x >>= 2;  }
  if (($x & 0x1) == 0)        { $n += 1; }
  return $n;
}

sub put_u64_le {
  my ($dst, $off, $v) = @_;
  for my $i (0..7) { $dst->[$off + $i] = ($v >> ($i * 8)) & 255; }
}

sub get_bits {
  my ($pay, $bp, $nb) = @_;
  my $bi = $bp >> 3;
  my $sh = $bp & 7;
  my $v = $pay->[$bi] | ($pay->[$bi+1] << 8) | ($pay->[$bi+2] << 16);
  return ($v >> $sh) & ((1 << $nb) - 1);
}

my @vm_op = (0) x 16;
my @vm_im = (0) x 16;
sub run_vm16 {
  my ($kh, $kl) = @_;
  my $x = $kh ^ $kl;
  for my $i (0..7) {
    $vm_op[$i]     = ($kh >> ($i * 8)) & 15;
    $vm_op[$i + 8] = ($kl >> ($i * 8)) & 15;
    my $iv = ($x >> ($i * 4)) & 255;
    $vm_im[$i] = $iv;
    $vm_im[$i + 8] = $iv;
  }
  $vm_op[15] = 15;
  my ($r0, $r1) = ($kh, $kl);
  my $r2 = $r0 ^ u64_mul(2, $C_GAMMA); my $r3 = $r1 ^ u64_mul(3, $C_GAMMA);
  my $r4 = $r2 ^ u64_mul(4, $C_GAMMA); my $r5 = $r3 ^ u64_mul(5, $C_GAMMA);
  my $r6 = $r4 ^ u64_mul(6, $C_GAMMA); my $r7 = $r5 ^ u64_mul(7, $C_GAMMA);
  my $ip = 0;
  for (my $steps = 0; $steps < 64; $steps++) {
    my $o = $vm_op[$ip & 15];
    my $imm = $vm_im[$ip & 15];
    if    ($o == 0) { $r0 = u64_add(u64_add($r0, $r1), $imm); $ip++; }
    elsif ($o == 1) { $r1 = u64_sub($r1, $r2) ^ $imm; $ip++; }
    elsif ($o == 2) { my $s = ($imm & 31) + 1; my $t = $r2 ^ $r3; $r2 = (($t << $s) | ($t >> (64 - $s))) & $M64; $ip++; }
    elsif ($o == 3) { my $s = ($imm & 31) + 1; my $t = u64_add($r3, $r4); $r3 = (($t >> $s) | ($t << (64 - $s))) & $M64; $ip++; }
    elsif ($o == 4) { $r4 = u64_mul($r4, $r5 | 1); $ip++; }
    elsif ($o == 5) { $r5 = u64_add($r5 ^ ($r6 >> ($imm & 7)), $imm); $ip++; }
    elsif ($o == 6) { $r6 = u64_add(u64_add($r6, $r7 & 65535), $imm); $ip++; }
    elsif ($o == 7) { $r7 = u64_add($r7 ^ $r0, clz64($r1 | 1)); $ip++; }
    elsif ($o == 8) { $r0 = u64_add($r0 ^ $r4, ctz64($r2 | 1)); $ip++; }
    elsif ($o == 9) { $r1 = u64_add($r1, $r3 ^ $r6); $ip++; }
    elsif ($o == 10) { my $t = $r0; $r0 = $r2; $r2 = $r4; $r4 = $r6; $r6 = $t ^ $imm; $ip++; }
    elsif ($o == 11) { my $t = $r1; $r1 = $r3; $r3 = $r5; $r5 = $r7; $r7 = u64_add($t, $imm); $ip++; }
    elsif ($o == 12) { $r2 = ($r0 < $r1) ? u64_add($r2, $imm) : ($r2 ^ $imm); $ip++; }
    elsif ($o == 13) { $r3 = u64_mul($r3 ^ ($r3 >> 17), $C_M1); $ip++; }
    elsif ($o == 14) { $ip = (($r0 & 3) != 0) ? (($ip + 1 + ($imm & 3)) & 15) : (($ip + 1) & 15); }
    else { last; }
  }
  return $r0 ^ $r1 ^ $r2 ^ $r3 ^ $r4 ^ $r5 ^ $r6 ^ $r7;
}

sub sort128 {
  my ($kh, $kl, $m) = @_;
  return if $m <= 1;
  my @q_lo = (0); my @q_hi = ($m - 1); my $sp = 1;
  while ($sp > 0) {
    $sp--;
    my $lo = $q_lo[$sp]; my $hi = $q_hi[$sp];
    while ($lo + 24 < $hi) {
      my $mid = ($lo + $hi) >> 1;
      if ($kh->[$mid] < $kh->[$lo] || ($kh->[$mid] == $kh->[$lo] && $kl->[$mid] < $kl->[$lo])) {
        ($kh->[$lo], $kh->[$mid]) = ($kh->[$mid], $kh->[$lo]);
        ($kl->[$lo], $kl->[$mid]) = ($kl->[$mid], $kl->[$lo]);
      }
      if ($kh->[$hi] < $kh->[$mid] || ($kh->[$hi] == $kh->[$mid] && $kl->[$hi] < $kl->[$mid])) {
        ($kh->[$mid], $kh->[$hi]) = ($kh->[$hi], $kh->[$mid]);
        ($kl->[$mid], $kl->[$hi]) = ($kl->[$hi], $kl->[$mid]);
        if ($kh->[$mid] < $kh->[$lo] || ($kh->[$mid] == $kh->[$lo] && $kl->[$mid] < $kl->[$lo])) {
          ($kh->[$lo], $kh->[$mid]) = ($kh->[$mid], $kh->[$lo]);
          ($kl->[$lo], $kl->[$mid]) = ($kl->[$mid], $kl->[$lo]);
        }
      }
      my ($ph, $pl) = ($kh->[$mid], $kl->[$mid]);
      my ($i, $j) = ($lo, $hi);
      while (1) {
        $i++ while ($kh->[$i] < $ph || ($kh->[$i] == $ph && $kl->[$i] < $pl));
        $j-- while ($kh->[$j] > $ph || ($kh->[$j] == $ph && $kl->[$j] > $pl));
        last if $i >= $j;
        ($kh->[$i], $kh->[$j]) = ($kh->[$j], $kh->[$i]);
        ($kl->[$i], $kl->[$j]) = ($kl->[$j], $kl->[$i]);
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
    for (my $k = $lo + 1; $k <= $hi; $k++) {
      my ($th, $tl) = ($kh->[$k], $kl->[$k]);
      my $j = $k;
      while ($j > $lo && ($kh->[$j-1] > $th || ($kh->[$j-1] == $th && $kl->[$j-1] > $tl))) {
        $kh->[$j] = $kh->[$j-1]; $kl->[$j] = $kl->[$j-1]; $j--;
      }
      $kh->[$j] = $th; $kl->[$j] = $tl;
    }
  }
}

my $n_frames = defined($ARGV[0]) ? int($ARGV[0]) : 262144;
my @peq;
my $seed = 0x4149454e43525543;
for my $i (0..255) {
  $seed = u64_add($seed, $C_GAMMA);
  $peq[$i] = sm64_mix($seed);
}

my (@key_hi, @key_lo);
my @pay = (0) x 256;
my @dec = (0) x 16;
my ($m_valid, $f_ovf, $f_oob, $f_tag) = (0, 0, 0, 0);

for (my $f = 0; $f < $n_frames; $f++) {
  $seed = u64_add($seed, $C_GAMMA);
  my $w0 = sm64_mix($seed);
  for my $wi (0..30) {
    $seed = u64_add($seed, $C_GAMMA);
    put_u64_le(\@pay, $wi * 8, sm64_mix($seed));
  }
  my $hdr_off = $w0 & 15;
  my $hdr_len = 64 + (($w0 >> 4) & 127);
  my $hdr_tag = ($w0 >> 12) & 3;
  if    (($f % 17) == 3) { $hdr_off = 0xfffffffffffffff8; $hdr_len = 24; $hdr_tag = 1; }
  elsif (($f % 19) == 5) { $hdr_off = 200; $hdr_len = 80; $hdr_tag = 2; }
  elsif (($f % 23) == 7) { $hdr_tag = 4 + ($f & 3); }

  if ($hdr_off > u64_sub($M64, $hdr_len)) { $f_ovf++; next; }
  my $hdr_end = u64_add($hdr_off, $hdr_len);
  if ($hdr_end > 248) { $f_oob++; next; }
  if ($hdr_tag >= 4)  { $f_tag++; next; }

  my $bp = $hdr_off * 8 + ($f & 7);
  my $rans = 65536 | $pay[$hdr_off] | ($pay[$hdr_off + 1] << 8);
  my $rpos = $hdr_off + 2;
  my $s1 = $hdr_tag;
  for my $i (0..15) {
    my $flg = get_bits(\@pay, $bp, 1); $bp += 1;
    my $nib = get_bits(\@pay, $bp, 4); $bp += 4;
    my $q = ctz64($nib | 16);
    my $r4 = get_bits(\@pay, $bp, 4); $bp += 4;
    my $rice = ($q << 4) | $r4;
    my $rlow = $rans & 4095;
    my $sym = $rlow >> 8;
    $rans = 256 * ($rans >> 12) + ($rlow - ($sym << 8));
    while ($rans < 65536) {
      $rpos = $hdr_off if $rpos >= $hdr_end;
      $rans = ($rans << 8) | $pay[$rpos++];
    }
    my $db = ($rice ^ ($sym << 4) ^ ($flg * 90)) & 255;
    $dec[$i] = $db;
    $s1 = u64_mul($s1, 1315423911) ^ $db ^ ($rans & 255);
  }

  my ($pv, $mv, $sc, $cls) = ($M64, 0, 64, 0);
  for (my $p = $hdr_off; $p < $hdr_end; $p++) {
    my $b = $pay[$p];
    my $eqv = $peq[$b];
    my $xv = $eqv | $mv;
    my $xh = (u64_add($eqv & $pv, $pv) ^ $pv) | $eqv;
    my $ph = $mv | ((~($xh | $pv)) & $M64);
    my $mh = $pv & $xh;
    if    (($ph >> 63) & 1) { $sc = u64_add($sc, 1); }
    elsif (($mh >> 63) & 1) { $sc = u64_sub($sc, 1); }
    $ph = (($ph << 1) | 1) & $M64;
    $mh = ($mh << 1) & $M64;
    $pv = $mh | ((~($xv | $ph)) & $M64);
    $mv = $ph & $xv;
    $cls = (($cls << 5) & $M64) ^ $cls ^ $b ^ ($b >> 4);
  }
  my $s3 = $pv ^ $mv ^ u64_mul($sc, $C_GAMMA) ^ $cls;

  my $shift = $pay[$hdr_off] & 7;
  my $dot = 0;
  my $base = $hdr_off + 2;
  for my $i (0..15) {
    my $pb = $pay[$base + $i];
    my $j0 = $i * 2; my $j1 = $j0 + 1;
    my $a0 = u64_sub($dec[$j0 & 15] ^ (($j0 * 17) & 255), 128);
    my $a1 = u64_sub($dec[$j1 & 15] ^ (($j1 * 17) & 255), 128);
    $dot = u64_add($dot, u64_mul(($E2M1[$pb & 15] << $shift) & $M64, $a0));
    $dot = u64_add($dot, u64_mul(($E2M1[$pb >> 4] << $shift) & $M64, $a1));
  }
  my $qv = ($dot ^ $s1) & 65535;
  my $pv4 = ($s3 ^ $hdr_len) & 65535;
  for (1..4) {
    $pv4 = u64_sub($pv4, $qv >> 2);
    $qv = u64_add(u64_add($qv, $pv4 >> 1), $dot & 63);
  }
  my $s4 = $dot ^ u64_mul($qv, $C_M1) ^ u64_mul($pv4, $C_M2);
  $key_hi[$m_valid] = $s1 ^ $s3;
  $key_lo[$m_valid] = $s4 ^ (($f << 32) | $hdr_len);
  $m_valid++;
}

my ($f_cyc, $s5_gh) = (0, 0);
if ($m_valid > 0) {
  my @g_next = map { ($key_hi[$_] ^ $key_lo[$_]) % $m_valid } (0..$m_valid-1);
  my @g_state = (0) x $m_valid;
  my @g_stk;
  for (my $u = 0; $u < $m_valid; $u++) {
    if ($g_state[$u] == 0) {
      my ($sp, $cur) = (0, $u);
      while ($g_state[$cur] == 0) {
        $g_state[$cur] = 1;
        $g_stk[$sp++] = $cur;
        $cur = $g_next[$cur];
      }
      if ($g_state[$cur] == 1) {
        my ($cnode, $clen) = ($cur, 0);
        while (1) {
          $clen++;
          $s5_gh = u64_add($s5_gh, u64_mul($cnode, $C_GAMMA));
          $cnode = $g_next[$cnode];
          last if $cnode == $cur;
        }
        $f_cyc += $clen;
      }
      while ($sp > 0) { $g_state[$g_stk[--$sp]] = 2; }
    }
  }
  sort128(\@key_hi, \@key_lo, $m_valid);
}

my $s6_xor = 0;
for (my $k = 0; $k < $m_valid; $k++) {
  my $vo = run_vm16($key_hi[$k], $key_lo[$k]);
  $key_lo[$k] ^= $vo;
  $s6_xor ^= $vo;
}

my $n_blks = int(($m_valid + 63) / 64);
my @sh_leaf = (0) x (64 + $n_blks * 32);
put_u64_le(\@sh_leaf, 0,  $n_frames);
put_u64_le(\@sh_leaf, 8,  $m_valid);
put_u64_le(\@sh_leaf, 16, $f_ovf);
put_u64_le(\@sh_leaf, 24, $f_oob);
put_u64_le(\@sh_leaf, 32, $f_tag);
put_u64_le(\@sh_leaf, 40, $f_cyc);
put_u64_le(\@sh_leaf, 48, $s5_gh);
put_u64_le(\@sh_leaf, 56, $s6_xor);

my @blk = (0) x 1024;
for (my $b = 0; $b < $n_blks; $b++) {
  my $base = $b * 64;
  for my $j (0..63) {
    my $idx = $base + $j;
    if ($idx < $m_valid) {
      put_u64_le(\@blk, $j * 16,     $key_hi[$idx]);
      put_u64_le(\@blk, $j * 16 + 8, $key_lo[$idx]);
    } else {
      $blk[$j * 16 + $_] = 0 for (0..15);
    }
  }
  sha256_bytes(\@blk, 1024, \@sh_leaf, 64 + $b * 32);
}

my @root = (0) x 32;
sha256_bytes(\@sh_leaf, scalar(@sh_leaf), \@root, 0);
my $hex = join('', map { sprintf('%02x', $_) } @root);
printf("AIEN_CRUCIBLE v1 n=%d valid=%d ovf=%d oob=%d tag=%d cyc=%d root=%s\n",
  $n_frames, $m_valid, $f_ovf, $f_oob, $f_tag, $f_cyc, $hex);
