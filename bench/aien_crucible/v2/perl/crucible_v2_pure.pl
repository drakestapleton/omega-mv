#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# AIEN Crucible v2.0 - Perl 5 pure entry (zero CPAN, zero algorithmic stdlib).
# Minimal OS/runtime primitives only: Time::HiRes, Socket, IO::Pipe, POSIX, Fcntl,
# and threads/threads::shared (if ithreads is compiled in).
# Usage: perl crucible_v2_pure.pl [--mod M01..M14|all] [--profile quick|standard|stress]
#                                 [--mode pure] [--seed <hex>] [--threads <T>] [--io tcp|pipe]
#                                 [--fsync on|off]

use strict;
use warnings;
no warnings 'portable';
use Config;
use Time::HiRes qw(clock_gettime CLOCK_MONOTONIC);
use Socket qw(AF_INET SOCK_STREAM SOL_SOCKET SO_REUSEADDR INADDR_LOOPBACK pack_sockaddr_in unpack_sockaddr_in);
use IO::Pipe;
use IO::Handle;
use POSIX ();
use Fcntl qw(O_WRONLY O_CREAT O_TRUNC O_RDONLY);

my $HAS_THREADS = ($Config{useithreads} && eval { require threads; require threads::shared; 1 }) ? 1 : 0;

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

my $M64          = 0xffffffffffffffff;
my $C_GAMMA      = 0x9e3779b97f4a7c15;
my $C_M1         = 0xbf58476d1ce4e5b9;
my $C_M2         = 0x94d049bb133111eb;
my $DEFAULT_SEED = 0x4149454e43525543;
my $MUTANT_MOD   = $ENV{MUTANT_MOD} // '';

# Exact 64-bit unsigned wrapping arithmetic using two's-complement `use integer`
# converted back to UV (`& $M64`) so unsigned `<`/`>` comparisons always hold.
sub u64_add { return (do { use integer; $_[0] + $_[1] }) & $M64; }
sub u64_sub { return (do { use integer; $_[0] - $_[1] }) & $M64; }
sub u64_mul { return (do { use integer; $_[0] * $_[1] }) & $M64; }

sub u64_divmod {
  # Unsigned 64-bit div/mod when dividend may exceed 2^53 or divisor is small
  my ($a, $b) = @_;
  if ($b == 0) { return (0, 0); }
  # Fast path if $a fits in 53-bit exact range
  if (($a >> 52) == 0 && ($b >> 52) == 0) {
    my $q = int($a / $b);
    return ($q, $a - $q * $b);
  }
  my ($q, $r) = (0, 0);
  for (my $i = 63; $i >= 0; $i--) {
    $r = (($r << 1) | (($a >> $i) & 1)) & $M64;
    if ($r >= $b) { $r = u64_sub($r, $b); $q |= (1 << $i); }
  }
  return ($q, $r);
}

sub u64_mod {
  my ($a, $b) = @_;
  if ($b == 0) { return 0; }
  return $a % $b if ($a >> 52) == 0 && ($b >> 52) == 0;
  return ((((($a >> 1) % $b) * 2) + ($a & 1)) % $b) if ($b >> 31) == 0;
  my (undef, $r) = u64_divmod($a, $b);
  return $r;
}

sub sm64_mix {
  return (do {
    use integer;
    my $z = $_[0];
    $z = ($z ^ (($z >> 30) & 0x00000003ffffffff)) * $C_M1;
    $z = ($z ^ (($z >> 27) & 0x0000001fffffffff)) * $C_M2;
    ($z ^ (($z >> 31) & 0x00000001ffffffff));
  }) & $M64;
}

sub make_rng {
  my ($s) = @_;
  return sub {
    $s = u64_add($s, $C_GAMMA);
    return sm64_mix($s);
  };
}

sub mod_seed {
  my ($seed, $id) = @_;
  return $seed if $id == 1;
  return sm64_mix($seed ^ u64_mul($id, $C_GAMMA));
}

sub parse_seed {
  my ($str) = @_;
  $str =~ s/^0[xX]//;
  my $v = 0;
  for my $ch (split //, $str) {
    my $d = hex($ch);
    $v = (($v << 4) | $d) & $M64;
  }
  return $v;
}

sub rotr32 { my ($x, $n) = @_; return (($x >> $n) | (($x << (32 - $n)) & 0xffffffff)) & 0xffffffff; }
sub rotl32 { my ($x, $n) = @_; return ((($x << $n) & 0xffffffff) | ($x >> (32 - $n))) & 0xffffffff; }

sub clz64 {
  my ($x) = @_; my $n = 0;
  if (($x & 0xffffffff00000000) == 0) { $n += 32; $x <<= 32; }
  if (($x & 0xffff000000000000) == 0) { $n += 16; $x <<= 16; }
  if (($x & 0xff00000000000000) == 0) { $n += 8;  $x <<= 8;  }
  if (($x & 0xf000000000000000) == 0) { $n += 4;  $x <<= 4;  }
  if (($x & 0xc000000000000000) == 0) { $n += 2;  $x <<= 2;  }
  if (($x & 0x8000000000000000) == 0) { $n += 1; }
  return $n;
}

sub ctz64 {
  my ($x) = @_; my $n = 0;
  if (($x & 0xffffffff) == 0) { $n += 32; $x >>= 32; }
  if (($x & 0xffff) == 0)     { $n += 16; $x >>= 16; }
  if (($x & 0xff) == 0)       { $n += 8;  $x >>= 8;  }
  if (($x & 0xf) == 0)        { $n += 4;  $x >>= 4;  }
  if (($x & 0x3) == 0)        { $n += 2;  $x >>= 2;  }
  if (($x & 0x1) == 0)        { $n += 1; }
  return $n;
}

# Pure FIPS 180-4 Streaming SHA-256 (zero Digest::SHA)
my @sw_buf = (0) x 64;
sub sha_compress {
  my ($h, $sref, $off) = @_;
  my @w = unpack('N16', substr($$sref, $off, 64));
  for my $i (0..15) { $sw_buf[$i] = $w[$i]; }
  for my $i (16..63) {
    my $w15 = $sw_buf[$i-15]; my $w2 = $sw_buf[$i-2];
    my $s0 = rotr32($w15, 7) ^ rotr32($w15, 18) ^ ($w15 >> 3);
    my $s1 = rotr32($w2, 17) ^ rotr32($w2, 19) ^ ($w2 >> 10);
    $sw_buf[$i] = ($sw_buf[$i-16] + $s0 + $sw_buf[$i-7] + $s1) & 0xffffffff;
  }
  my ($a,$b,$c,$d,$e,$f,$g,$hv) = @$h;
  for my $i (0..63) {
    my $s1 = rotr32($e, 6) ^ rotr32($e, 11) ^ rotr32($e, 25);
    my $ch = ($e & $f) ^ ((~$e & 0xffffffff) & $g);
    my $t1 = ($hv + $s1 + $ch + $SH_K[$i] + $sw_buf[$i]) & 0xffffffff;
    my $s0 = rotr32($a, 2) ^ rotr32($a, 13) ^ rotr32($a, 22);
    my $maj = ($a & $b) ^ ($a & $c) ^ ($b & $c);
    my $t2 = ($s0 + $maj) & 0xffffffff;
    $hv=$g; $g=$f; $f=$e; $e=($d+$t1)&0xffffffff;
    $d=$c; $c=$b; $b=$a; $a=($t1+$t2)&0xffffffff;
  }
  $h->[0]=($h->[0]+$a)&0xffffffff; $h->[1]=($h->[1]+$b)&0xffffffff;
  $h->[2]=($h->[2]+$c)&0xffffffff; $h->[3]=($h->[3]+$d)&0xffffffff;
  $h->[4]=($h->[4]+$e)&0xffffffff; $h->[5]=($h->[5]+$f)&0xffffffff;
  $h->[6]=($h->[6]+$g)&0xffffffff; $h->[7]=($h->[7]+$hv)&0xffffffff;
}

sub sha_new {
  return {
    h => [0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19],
    buf => '',
    total => 0,
  };
}

sub sha_update {
  my ($st, $data) = @_;
  my $len = length($data);
  return unless $len;
  $st->{total} += $len;
  my $pos = 0;
  if (length($st->{buf})) {
    my $need = 64 - length($st->{buf});
    if ($len < $need) { $st->{buf} .= $data; return; }
    $st->{buf} .= substr($data, 0, $need);
    sha_compress($st->{h}, \$st->{buf}, 0);
    $st->{buf} = '';
    $pos = $need;
  }
  my $last = $len - 64;
  while ($pos <= $last) {
    sha_compress($st->{h}, \$data, $pos);
    $pos += 64;
  }
  $st->{buf} = substr($data, $pos) if $pos < $len;
}

sub sha_final_raw {
  my ($st) = @_;
  my $rem = length($st->{buf});
  my $bits = $st->{total} * 8;
  my $padlen = ($rem < 56) ? (56 - $rem) : (120 - $rem);
  my $tail = $st->{buf} . "\x80" . ("\0" x ($padlen - 1)) . pack('Q>', $bits);
  my $tl = length($tail);
  for (my $off = 0; $off < $tl; $off += 64) {
    sha_compress($st->{h}, \$tail, $off);
  }
  return pack('N8', @{$st->{h}});
}

sub sha256_raw {
  my $st = sha_new();
  sha_update($st, $_[0]);
  return sha_final_raw($st);
}

# Pure Castagnoli CRC32C
my @CRC32C_TBL;
for my $i (0..255) {
  my $c = $i;
  for (1..8) { $c = ($c & 1) ? (($c >> 1) ^ 0x82f63b78) : ($c >> 1); }
  $CRC32C_TBL[$i] = $c & 0xffffffff;
}

sub crc32c_bytes {
  my ($s) = @_;
  my $c = 0xffffffff;
  my $len = length($s);
  for (my $i = 0; $i < $len; $i++) {
    $c = $CRC32C_TBL[($c ^ ord(substr($s, $i, 1))) & 255] ^ ($c >> 8);
  }
  return ($c ^ 0xffffffff) & 0xffffffff;
}

# Canonical IEEE-754 float helpers
sub f32_from_bits { return unpack('f<', pack('V', $_[0] & 0xffffffff)); }
sub f64_from_bits { return unpack('d<', pack('Q<', $_[0])); }
sub f32_round     { return unpack('f<', pack('f<', $_[0])); }
sub canon_f32_bits {
  my ($x) = @_;
  return 0x7fc00000 if $x != $x;
  return unpack('V', pack('f<', $x));
}
sub canon_f64_bits {
  my ($x) = @_;
  return 0x7ff8000000000000 if $x != $x;
  return unpack('Q<', pack('d<', $x));
}
my $PINF = f64_from_bits(0x7ff0000000000000);
my $NINF = f64_from_bits(0xfff0000000000000);
sub is_finite { my ($x) = @_; return ($x == $x && $x != $PINF && $x != $NINF) ? 1 : 0; }

# ============================================================================
# M01: Bit-Level Core (v1.0 Exact, adapted from bench/aien_crucible/perl/crucible.pl)
# ============================================================================
my @E2M1 = (0,2,4,6,8,12,16,24, 0,$M64-1,$M64-3,$M64-5,$M64-7,$M64-11,$M64-15,$M64-23);

sub m01_put_u64_le { my ($dst,$off,$v)=@_; for my $i (0..7) { $dst->[$off+$i]=($v>>($i*8))&255; } }
sub m01_get_bits {
  my ($pay,$bp,$nb)=@_;
  my $bi=$bp>>3; my $sh=$bp&7;
  my $v=$pay->[$bi]|($pay->[$bi+1]<<8)|($pay->[$bi+2]<<16);
  return ($v>>$sh)&((1<<$nb)-1);
}

my @vm_op=(0)x16; my @vm_im=(0)x16;
sub run_vm16 {
  my ($kh,$kl)=@_;
  my $x=$kh^$kl;
  for my $i (0..7) {
    $vm_op[$i]=($kh>>($i*8))&15; $vm_op[$i+8]=($kl>>($i*8))&15;
    my $iv=($x>>($i*4))&255; $vm_im[$i]=$iv; $vm_im[$i+8]=$iv;
  }
  $vm_op[15]=15;
  my ($r0,$r1)=($kh,$kl);
  my $r2=$r0^u64_mul(2,$C_GAMMA); my $r3=$r1^u64_mul(3,$C_GAMMA);
  my $r4=$r2^u64_mul(4,$C_GAMMA); my $r5=$r3^u64_mul(5,$C_GAMMA);
  my $r6=$r4^u64_mul(6,$C_GAMMA); my $r7=$r5^u64_mul(7,$C_GAMMA);
  my $ip=0;
  for (my $st=0; $st<64; $st++) {
    my $o=$vm_op[$ip&15]; my $imm=$vm_im[$ip&15];
    if    ($o==0)  { $r0=u64_add(u64_add($r0,$r1),$imm); $ip++; }
    elsif ($o==1)  { $r1=u64_sub($r1,$r2)^$imm; $ip++; }
    elsif ($o==2)  { my $s=($imm&31)+1; my $t=$r2^$r3; $r2=(($t<<$s)|($t>>(64-$s)))&$M64; $ip++; }
    elsif ($o==3)  { my $s=($imm&31)+1; my $t=u64_add($r3,$r4); $r3=(($t>>$s)|($t<<(64-$s)))&$M64; $ip++; }
    elsif ($o==4)  { $r4=u64_mul($r4,$r5|1); $ip++; }
    elsif ($o==5)  { $r5=u64_add($r5^($r6>>($imm&7)),$imm); $ip++; }
    elsif ($o==6)  { $r6=u64_add(u64_add($r6,$r7&65535),$imm); $ip++; }
    elsif ($o==7)  { $r7=u64_add($r7^$r0,clz64($r1|1)); $ip++; }
    elsif ($o==8)  { $r0=u64_add($r0^$r4,ctz64($r2|1)); $ip++; }
    elsif ($o==9)  { $r1=u64_add($r1,$r3^$r6); $ip++; }
    elsif ($o==10) { my $t=$r0; $r0=$r2; $r2=$r4; $r4=$r6; $r6=$t^$imm; $ip++; }
    elsif ($o==11) { my $t=$r1; $r1=$r3; $r3=$r5; $r5=$r7; $r7=u64_add($t,$imm); $ip++; }
    elsif ($o==12) { $r2=($r0<$r1)?u64_add($r2,$imm):($r2^$imm); $ip++; }
    elsif ($o==13) { $r3=u64_mul($r3^($r3>>17),$C_M1); $ip++; }
    elsif ($o==14) { $ip=(($r0&3)!=0)?(($ip+1+($imm&3))&15):(($ip+1)&15); }
    else { last; }
  }
  return $r0^$r1^$r2^$r3^$r4^$r5^$r6^$r7;
}

sub sort128 {
  my ($kh,$kl,$m)=@_;
  return if $m<=1;
  my @q_lo=(0); my @q_hi=($m-1); my $sp=1;
  while ($sp>0) {
    $sp--; my ($lo,$hi)=($q_lo[$sp],$q_hi[$sp]);
    while ($lo+24<$hi) {
      my $mid=($lo+$hi)>>1;
      if ($kh->[$mid]<$kh->[$lo]||($kh->[$mid]==$kh->[$lo]&&$kl->[$mid]<$kl->[$lo])) {
        ($kh->[$lo],$kh->[$mid])=($kh->[$mid],$kh->[$lo]); ($kl->[$lo],$kl->[$mid])=($kl->[$mid],$kl->[$lo]);
      }
      if ($kh->[$hi]<$kh->[$mid]||($kh->[$hi]==$kh->[$mid]&&$kl->[$hi]<$kl->[$mid])) {
        ($kh->[$mid],$kh->[$hi])=($kh->[$hi],$kh->[$mid]); ($kl->[$mid],$kl->[$hi])=($kl->[$hi],$kl->[$mid]);
        if ($kh->[$mid]<$kh->[$lo]||($kh->[$mid]==$kh->[$lo]&&$kl->[$mid]<$kl->[$lo])) {
          ($kh->[$lo],$kh->[$mid])=($kh->[$mid],$kh->[$lo]); ($kl->[$lo],$kl->[$mid])=($kl->[$mid],$kl->[$lo]);
        }
      }
      my ($ph,$pl)=($kh->[$mid],$kl->[$mid]);
      my ($i,$j)=($lo,$hi);
      while (1) {
        $i++ while ($kh->[$i]<$ph||($kh->[$i]==$ph&&$kl->[$i]<$pl));
        $j-- while ($kh->[$j]>$ph||($kh->[$j]==$ph&&$kl->[$j]>$pl));
        last if $i>=$j;
        ($kh->[$i],$kh->[$j])=($kh->[$j],$kh->[$i]); ($kl->[$i],$kl->[$j])=($kl->[$j],$kl->[$i]);
        $i++; $j--;
      }
      if ($j-$lo<$hi-$j) {
        if ($j+1<$hi) { $q_lo[$sp]=$j+1; $q_hi[$sp]=$hi; $sp++; }
        $hi=$j;
      } else {
        if ($lo<$j) { $q_lo[$sp]=$lo; $q_hi[$sp]=$j; $sp++; }
        $lo=$j+1;
      }
    }
    for (my $k=$lo+1; $k<=$hi; $k++) {
      my ($th,$tl)=($kh->[$k],$kl->[$k]); my $j=$k;
      while ($j>$lo&&($kh->[$j-1]>$th||($kh->[$j-1]==$th&&$kl->[$j-1]>$tl))) {
        $kh->[$j]=$kh->[$j-1]; $kl->[$j]=$kl->[$j-1]; $j--;
      }
      $kh->[$j]=$th; $kl->[$j]=$tl;
    }
  }
}

sub run_m01 {
  my ($seed,$profile)=@_;
  my $n_frames = ($profile eq 'quick') ? 4096 : (($profile eq 'stress') ? 4194304 : 262144);
  my $mut = ($MUTANT_MOD eq 'M01') ? 1 : 0;
  my $s = $seed;
  my @peq;
  for my $i (0..255) { $s=u64_add($s,$C_GAMMA); $peq[$i]=sm64_mix($s); }
  my (@key_hi,@key_lo); my @pay=(0)x256; my @dec=(0)x16;
  my ($m_valid,$f_ovf,$f_oob,$f_tag)=(0,0,0,0);
  for (my $f=0; $f<$n_frames; $f++) {
    $s=u64_add($s,$C_GAMMA); my $w0=sm64_mix($s);
    for my $wi (0..30) { $s=u64_add($s,$C_GAMMA); m01_put_u64_le(\@pay,$wi*8,sm64_mix($s)); }
    my $hdr_off=$w0&15; my $hdr_len=64+(($w0>>4)&127); my $hdr_tag=($w0>>12)&3;
    if    (($f%17)==3) { $hdr_off=0xfffffffffffffff8; $hdr_len=24; $hdr_tag=1; }
    elsif (($f%19)==5) { $hdr_off=200; $hdr_len=80; $hdr_tag=2; }
    elsif (($f%23)==7) { $hdr_tag=4+($f&3); }
    my $is_ovf = (!$mut && $hdr_off > u64_sub($M64,$hdr_len)) ? 1 : 0;
    if ($is_ovf) { $f_ovf++; next; }
    my $hdr_end = u64_add($hdr_off,$hdr_len);
    if ($hdr_end > 248) { $f_oob++; next; }
    if ($hdr_tag >= 4)  { $f_tag++; next; }
    if ($mut && $hdr_off > u64_sub($M64,$hdr_len)) { $hdr_off=0; $hdr_len=64; $hdr_end=64; }
    my $bp=$hdr_off*8+($f&7);
    my $rans=65536|$pay[$hdr_off]|($pay[$hdr_off+1]<<8);
    my $rpos=$hdr_off+2; my $s1=$hdr_tag;
    for my $i (0..15) {
      my $flg=m01_get_bits(\@pay,$bp,1); $bp+=1;
      my $nib=m01_get_bits(\@pay,$bp,4); $bp+=4;
      my $q=ctz64($nib|16);
      my $r4=m01_get_bits(\@pay,$bp,4); $bp+=4;
      my $rice=($q<<4)|$r4;
      my $rlow=$rans&4095; my $sym=$rlow>>8;
      $rans=256*($rans>>12)+($rlow-($sym<<8));
      while ($rans<65536) { $rpos=$hdr_off if $rpos>=$hdr_end; $rans=($rans<<8)|$pay[$rpos++]; }
      my $db=($rice^($sym<<4)^($flg*90))&255;
      $dec[$i]=$db;
      $s1=u64_mul($s1,1315423911)^$db^($rans&255);
    }
    my ($pv,$mv,$sc,$cls)=($M64,0,64,0);
    for (my $p=$hdr_off; $p<$hdr_end; $p++) {
      my $b=$pay[$p]; my $eqv=$peq[$b];
      my $xv=$eqv|$mv;
      my $xh=(u64_add($eqv&$pv,$pv)^$pv)|$eqv;
      my $ph=$mv|((~($xh|$pv))&$M64);
      my $mh=$pv&$xh;
      if    (($ph>>63)&1) { $sc=u64_add($sc,1); }
      elsif (($mh>>63)&1) { $sc=u64_sub($sc,1); }
      $ph=(($ph<<1)|1)&$M64; $mh=($mh<<1)&$M64;
      $pv=$mh|((~($xv|$ph))&$M64); $mv=$ph&$xv;
      $cls=(($cls<<5)&$M64)^$cls^$b^($b>>4);
    }
    my $s3=$pv^$mv^u64_mul($sc,$C_GAMMA)^$cls;
    my $shift=$pay[$hdr_off]&7; my $dot=0; my $base=$hdr_off+2;
    for my $i (0..15) {
      my $pb=$pay[$base+$i]; my $j0=$i*2; my $j1=$j0+1;
      my $a0=u64_sub($dec[$j0&15]^(($j0*17)&255),128);
      my $a1=u64_sub($dec[$j1&15]^(($j1*17)&255),128);
      $dot=u64_add($dot,u64_mul(($E2M1[$pb&15]<<$shift)&$M64,$a0));
      $dot=u64_add($dot,u64_mul(($E2M1[$pb>>4]<<$shift)&$M64,$a1));
    }
    my $qv=($dot^$s1)&65535; my $pv4=($s3^$hdr_len)&65535;
    for (1..4) { $pv4=u64_sub($pv4,$qv>>2); $qv=u64_add(u64_add($qv,$pv4>>1),$dot&63); }
    my $s4=$dot^u64_mul($qv,$C_M1)^u64_mul($pv4,$C_M2);
    $key_hi[$m_valid]=$s1^$s3; $key_lo[$m_valid]=$s4^(($f<<32)|$hdr_len);
    $m_valid++;
  }
  my ($f_cyc,$s5_gh)=(0,0);
  if ($m_valid>0) {
    my @g_next=map { u64_mod($key_hi[$_]^$key_lo[$_],$m_valid) } (0..$m_valid-1);
    my @g_state=(0)x$m_valid; my @g_stk;
    for (my $u=0; $u<$m_valid; $u++) {
      if ($g_state[$u]==0) {
        my ($sp,$cur)=(0,$u);
        while ($g_state[$cur]==0) { $g_state[$cur]=1; $g_stk[$sp++]=$cur; $cur=$g_next[$cur]; }
        if ($g_state[$cur]==1) {
          my ($cnode,$clen)=($cur,0);
          while (1) { $clen++; $s5_gh=u64_add($s5_gh,u64_mul($cnode,$C_GAMMA)); $cnode=$g_next[$cnode]; last if $cnode==$cur; }
          $f_cyc+=$clen;
        }
        while ($sp>0) { $g_state[$g_stk[--$sp]]=2; }
      }
    }
    sort128(\@key_hi,\@key_lo,$m_valid);
  }
  my $s6_xor=0;
  for (my $k=0; $k<$m_valid; $k++) { my $vo=run_vm16($key_hi[$k],$key_lo[$k]); $key_lo[$k]^=$vo; $s6_xor^=$vo; }
  my $n_blks=int(($m_valid+63)/64);
  my $leaf=sha_new();
  sha_update($leaf,pack('Q<8',$n_frames,$m_valid,$f_ovf,$f_oob,$f_tag,$f_cyc,$s5_gh,$s6_xor));
  my $z16="\0"x16;
  for (my $b=0; $b<$n_blks; $b++) {
    my $base=$b*64; my $blk='';
    for my $j (0..63) {
      my $idx=$base+$j;
      $blk .= ($idx<$m_valid) ? pack('Q<Q<',$key_hi[$idx],$key_lo[$idx]) : $z16;
    }
    sha_update($leaf,sha256_raw($blk));
  }
  my $h=unpack('H*',sha_final_raw($leaf));
  my $st=$mut?'DISQUALIFIED_OVF':'EXACT';
  return ($n_frames,$st,$h,"valid=$m_valid,ovf=$f_ovf,oob=$f_oob,tag=$f_tag,cyc=$f_cyc,v1_root=$h");
}

# ============================================================================
# M02: Pure UTF-8, JSON & HTTP/1.1 Parser (zero JSON::PP, zero regex)
# ============================================================================
sub utf8_validate {
  my ($s, $allow_ovl) = @_;
  my $len = length($s); my $i = 0;
  while ($i < $len) {
    my $b0 = ord(substr($s, $i, 1));
    if ($b0 < 0x80) { $i++; }
    elsif (($b0 >= 0xc2 && $b0 <= 0xdf) || ($allow_ovl && ($b0 == 0xc0 || $b0 == 0xc1))) {
      return 0 if $i + 1 >= $len;
      return 0 if (ord(substr($s, $i + 1, 1)) & 0xc0) != 0x80;
      $i += 2;
    } elsif ($b0 >= 0xe0 && $b0 <= 0xef) {
      return 0 if $i + 2 >= $len;
      my $b1 = ord(substr($s, $i + 1, 1)); my $b2 = ord(substr($s, $i + 2, 1));
      return 0 if ($b1 & 0xc0) != 0x80 || ($b2 & 0xc0) != 0x80;
      return 0 if $b0 == 0xe0 && $b1 < 0xa0;
      return 0 if $b0 == 0xed && $b1 >= 0xa0;
      $i += 3;
    } elsif ($b0 >= 0xf0 && $b0 <= 0xf4) {
      return 0 if $i + 3 >= $len;
      my $b1 = ord(substr($s, $i + 1, 1)); my $b2 = ord(substr($s, $i + 2, 1)); my $b3 = ord(substr($s, $i + 3, 1));
      return 0 if ($b1 & 0xc0) != 0x80 || ($b2 & 0xc0) != 0x80 || ($b3 & 0xc0) != 0x80;
      return 0 if $b0 == 0xf0 && $b1 < 0x90;
      return 0 if $b0 == 0xf4 && $b1 > 0x8f;
      $i += 4;
    } else { return 0; }
  }
  return 1;
}

sub utf8_encode_cp {
  my ($cp) = @_;
  if ($cp < 0x80)    { return chr($cp); }
  if ($cp < 0x800)   { return pack('CC', 0xc0|($cp>>6), 0x80|($cp&0x3f)); }
  if ($cp < 0x10000) { return pack('CCC', 0xe0|($cp>>12), 0x80|(($cp>>6)&0x3f), 0x80|($cp&0x3f)); }
  return pack('CCCC', 0xf0|($cp>>18), 0x80|(($cp>>12)&0x3f), 0x80|(($cp>>6)&0x3f), 0x80|($cp&0x3f));
}

sub json_parse_pure {
  my ($s, $mut_utf8) = @_;
  return undef unless utf8_validate($s, $mut_utf8);
  my $len = length($s); my $pos = 0;
  my $skip_ws = sub {
    while ($pos < $len) {
      my $c = ord(substr($s, $pos, 1));
      if ($c==32 || $c==9 || $c==10 || $c==13) { $pos++; } else { last; }
    }
  };
  my $parse_hex4 = sub {
    return undef if $pos + 4 > $len;
    my $v = 0;
    for (1..4) {
      my $c = ord(substr($s, $pos++, 1)); my $d;
      if ($c>=48 && $c<=57) { $d=$c-48; }
      elsif ($c>=65 && $c<=70) { $d=$c-55; }
      elsif ($c>=97 && $c<=102) { $d=$c-87; }
      else { return undef; }
      $v = ($v << 4) | $d;
    }
    return $v;
  };
  my $parse_str = sub {
    return undef unless $pos < $len && ord(substr($s, $pos, 1)) == 34;
    $pos++;
    my $out = ''; my $start = $pos;
    while ($pos < $len) {
      my $c = ord(substr($s, $pos, 1));
      if ($c == 34) {
        $out .= substr($s, $start, $pos - $start) if $pos > $start;
        $pos++; return $out;
      } elsif ($c < 0x20) { return undef; }
      elsif ($c == 92) {
        $out .= substr($s, $start, $pos - $start) if $pos > $start;
        $pos++; return undef if $pos >= $len;
        my $e = ord(substr($s, $pos++, 1));
        if    ($e==34)  { $out .= '"'; }
        elsif ($e==92)  { $out .= '\\'; }
        elsif ($e==47)  { $out .= '/'; }
        elsif ($e==98)  { $out .= "\x08"; }
        elsif ($e==102) { $out .= "\x0c"; }
        elsif ($e==110) { $out .= "\n"; }
        elsif ($e==114) { $out .= "\r"; }
        elsif ($e==116) { $out .= "\t"; }
        elsif ($e==117) {
          my $u1 = $parse_hex4->(); return undef unless defined $u1;
          if ($u1 >= 0xd800 && $u1 <= 0xdbff) {
            return undef if $pos + 1 >= $len || ord(substr($s,$pos,1)) != 92 || ord(substr($s,$pos+1,1)) != 117;
            $pos += 2;
            my $u2 = $parse_hex4->();
            return undef if !defined($u2) || $u2 < 0xdc00 || $u2 > 0xdfff;
            $out .= utf8_encode_cp(0x10000 + ((($u1 - 0xd800) << 10) | ($u2 - 0xdc00)));
          } elsif ($u1 >= 0xdc00 && $u1 <= 0xdfff) { return undef; }
          else { $out .= utf8_encode_cp($u1); }
        } else { return undef; }
        $start = $pos;
      } else { $pos++; }
    }
    return undef;
  };
  my $parse_val;
  $parse_val = sub {
    my ($depth) = @_;
    $skip_ws->();
    return (undef, 0) if $pos >= $len;
    my $c = ord(substr($s, $pos, 1));
    if ($c == 123) {
      my $nd = $depth + 1; return (undef, 0) if $nd > 64;
      $pos++; $skip_ws->();
      my @obj;
      if ($pos < $len && ord(substr($s, $pos, 1)) == 125) { $pos++; return ([5, \@obj], 1); }
      while (1) {
        $skip_ws->();
        my $k = $parse_str->(); return (undef, 0) unless defined $k;
        $skip_ws->();
        return (undef, 0) unless $pos < $len && ord(substr($s, $pos, 1)) == 58;
        $pos++;
        my ($val, $ok) = $parse_val->($nd); return (undef, 0) unless $ok;
        push @obj, [$k, $val];
        $skip_ws->();
        return (undef, 0) if $pos >= $len;
        my $sep = ord(substr($s, $pos, 1));
        if ($sep == 125) { $pos++; return ([5, \@obj], 1); }
        elsif ($sep == 44) { $pos++; }
        else { return (undef, 0); }
      }
    } elsif ($c == 91) {
      my $nd = $depth + 1; return (undef, 0) if $nd > 64;
      $pos++; $skip_ws->();
      my @arr;
      if ($pos < $len && ord(substr($s, $pos, 1)) == 93) { $pos++; return ([4, \@arr], 1); }
      while (1) {
        my ($val, $ok) = $parse_val->($nd); return (undef, 0) unless $ok;
        push @arr, $val;
        $skip_ws->();
        return (undef, 0) if $pos >= $len;
        my $sep = ord(substr($s, $pos, 1));
        if ($sep == 93) { $pos++; return ([4, \@arr], 1); }
        elsif ($sep == 44) { $pos++; }
        else { return (undef, 0); }
      }
    } elsif ($c == 34) {
      my $sv = $parse_str->(); return (undef, 0) unless defined $sv;
      return ([3, $sv], 1);
    } elsif ($c == 116 && substr($s, $pos, 4) eq 'true')  { $pos += 4; return ([1, 1], 1); }
    elsif ($c == 102 && substr($s, $pos, 5) eq 'false') { $pos += 5; return ([1, 0], 1); }
    elsif ($c == 110 && substr($s, $pos, 4) eq 'null')  { $pos += 4; return ([0, 0], 1); }
    elsif ($c == 45 || ($c >= 48 && $c <= 57)) {
      my $ns = $pos;
      if ($c == 45) { $pos++; return (undef, 0) if $pos >= $len; $c = ord(substr($s, $pos, 1)); }
      if ($c == 48) {
        $pos++;
        if ($pos < $len) { my $nc = ord(substr($s, $pos, 1)); return (undef, 0) if $nc >= 48 && $nc <= 57; }
      } elsif ($c >= 49 && $c <= 57) {
        while ($pos < $len) { my $nc = ord(substr($s, $pos, 1)); last unless $nc>=48 && $nc<=57; $pos++; }
      } else { return (undef, 0); }
      return ([2, int(substr($s, $ns, $pos - $ns))], 1);
    }
    return (undef, 0);
  };
  my ($node, $ok) = $parse_val->(0);
  return undef unless $ok;
  $skip_ws->();
  return undef unless $pos == $len;
  return $node;
}

sub json_hash_pure {
  my ($st, $node) = @_;
  my $t = $node->[0];
  if    ($t == 0) { sha_update($st, "\0"); }
  elsif ($t == 1) { sha_update($st, pack('CC', 1, $node->[1])); }
  elsif ($t == 2) { sha_update($st, pack('Cq<', 2, $node->[1])); }
  elsif ($t == 3) { sha_update($st, pack('CV', 3, length($node->[1])) . $node->[1]); }
  elsif ($t == 4) {
    my $arr = $node->[1];
    sha_update($st, pack('CV', 4, scalar(@$arr)));
    json_hash_pure($st, $_) for @$arr;
  } elsif ($t == 5) {
    my @sorted = sort { $a->[0] cmp $b->[0] } @{$node->[1]};
    sha_update($st, pack('CV', 5, scalar(@sorted)));
    for my $kv (@sorted) {
      sha_update($st, pack('CV', 3, length($kv->[0])) . $kv->[0]);
      json_hash_pure($st, $kv->[1]);
    }
  }
}

sub trim_ows {
  my ($v) = @_;
  my $l = 0; my $r = length($v);
  while ($l < $r) { my $c = ord(substr($v, $l, 1)); last unless $c==32 || $c==9; $l++; }
  while ($r > $l) { my $c = ord(substr($v, $r - 1, 1)); last unless $c==32 || $c==9; $r--; }
  return substr($v, $l, $r - $l);
}

sub http_parse_pure {
  my ($s) = @_;
  my $len = length($s);
  my $p1 = index($s, "\r\n", 0); return undef if $p1 < 0;
  my $req = substr($s, 0, $p1);
  return undef if index($req, "\n") >= 0 || index($req, "\r") >= 0;
  my $sp1 = index($req, ' '); return undef if $sp1 <= 0;
  my $sp2 = index($req, ' ', $sp1 + 1); return undef if $sp2 <= $sp1 + 1;
  my $m = substr($req, 0, $sp1);
  my $tgt = substr($req, $sp1 + 1, $sp2 - $sp1 - 1);
  my $ver = substr($req, $sp2 + 1);
  return undef if index($ver, ' ') >= 0 || substr($ver, 0, 5) ne 'HTTP/' || length($ver) != 8;
  my $pos = $p1 + 2; my @hdrs; my $cl_seen;
  while ($pos < $len) {
    my $nl = index($s, "\r\n", $pos); return undef if $nl < 0;
    my $line = substr($s, $pos, $nl - $pos);
    $pos = $nl + 2;
    if ($line eq '') {
      @hdrs = sort { ($a->[0] cmp $b->[0]) || ($a->[1] cmp $b->[1]) } @hdrs;
      return [$m, $tgt, $ver, \@hdrs];
    }
    return undef if index($line, "\n") >= 0 || index($line, "\r") >= 0;
    my $col = index($line, ':'); return undef if $col <= 0;
    my $name = substr($line, 0, $col);
    return undef if index($name, ' ') >= 0 || index($name, "\t") >= 0;
    my $lname = lc($name);
    my $val = trim_ows(substr($line, $col + 1));
    if ($lname eq 'content-length') {
      return undef if defined($cl_seen) && $cl_seen ne $val;
      $cl_seen = $val;
    }
    push @hdrs, [$lname, $val];
  }
  return undef;
}

sub run_m02 {
  my ($seed, $profile) = @_;
  my $n_docs = ($profile eq 'quick') ? 256 : (($profile eq 'stress') ? 65536 : 4096);
  my $n_http = $n_docs;
  my $mut = ($MUTANT_MOD eq 'M02') ? 1 : 0;
  my $rng = make_rng(mod_seed($seed, 2));
  my @escs = ('hi\\n\\t\\"q\\"','caf\\u00e9','g\\uD83D\\uDE00k','\\u4E2D\\u6587','a\\\\b\\/c\\u0041');
  my $h_json = sha_new();
  for (my $i = 0; $i < $n_docs; $i++) {
    my $d = 1 + ($i % 64);
    my $nw = ($d >= 2) ? ($d - 2) : 0;
    my $r_i32 = u64_mod($rng->(), 200001) - 100000;
    my $nested = ('{"n":' x $nw) . '{"v":' . $r_i32 . '}' . ('}' x $nw);
    my $nv = 4 + ($rng->() & 7);
    my @vals;
    for (1..$nv) {
      my $k = $rng->() & 7;
      if    ($k == 0) { push @vals, 'null'; }
      elsif ($k == 1) { push @vals, 'true'; }
      elsif ($k == 2) { push @vals, 'false'; }
      else { push @vals, '' . (u64_mod($rng->(), 1999999) - 999999); }
    }
    my $doc = sprintf('{"id":%d,"nest":%s,"arr":[%s],"txt":"%s","ok":%s,"nil":null}',
      $i, $nested, join(',', @vals), $escs[$i % 5], (($i & 1) == 0) ? 'true' : 'false');
    my $tree = json_parse_pure($doc, 0);
    return ($n_docs, 'DISQUALIFIED_UTF8', '0'x64, 'err=valid_doc') unless $tree;
    json_hash_pure($h_json, $tree);
  }
  my @bad = (
    "\xC0\xAF","\xC1\xBF","\xE0\x80\xAF","\xE0\x9F\xBF","\xF0\x80\x80\xAF","\xF0\x8F\xBF\xBF","\xF8\x88\x80\x80\x80","\xFC\x84\x80\x80\x80\x80",
    "\xC2","\xE2\x82","\xF0\x9F\x98","\xE0\xA0","\xF4\x8F","\xDF",
    "\xED\xA0\x80","\xED\xAD\xBF","\xED\xAE\x80","\xED\xBF\xBF","\xED\xA0\x80\xED\xB0\x80","\xED\xB0\x80",
    "\xF4\x90\x80\x80","\xF5\x80\x80\x80","\xFE","\xFF",
    '"\\uD800"','"\\uDC00"','"\\uD800\\u0041"','"\\u123G"',
    ('{"a":' x 65) . '1' . ('}' x 65),
    '[1,2,]','[01]','"abc'
  );
  my ($bad_rej, $bad_acc) = (0, 0);
  for my $i (0..$#bad) {
    my $s = ($i < 24) ? '"' . $bad[$i] . '"' : $bad[$i];
    if (json_parse_pure($s, $mut)) { $bad_acc++; } else { $bad_rej++; }
  }
  my $h_http = sha_new();
  for (my $i = 0; $i < $n_http; $i++) {
    my $hex8 = sprintf('%08x', $rng->() & 0xffffffff);
    my $nhdr = 4 + u64_mod($rng->(), 5);
    my $hex16 = sprintf('%016x', $rng->());
    my $raw = "GET /api/v2/item/$i?q=$hex8 HTTP/1.1\r\n";
    for (my $j = 0; $j < $nhdr; $j++) {
      if    ($j == 0) { $raw .= "Host: crucible.local\r\n"; }
      elsif ($j == 1) { $raw .= 'Content-Length: ' . (($i * 17) & 4095) . "\r\n"; }
      elsif ($j == 2) { $raw .= "User-Agent: AIEN/2.0\r\n"; }
      elsif ($j == 3) { $raw .= ((($i & 1) == 0) ? 'X-Trace-Id' : 'x-trace-id') . ":  $hex16\t\r\n"; }
      elsif ($j == 4) { $raw .= 'Connection: ' . ((($i & 1) == 0) ? 'keep-alive' : 'close') . "\r\n"; }
      elsif ($j == 5) { $raw .= "Accept: application/json\r\n"; }
      elsif ($j == 6) { $raw .= 'X-Shard: ' . ($i & 15) . "\r\n"; }
      elsif ($j == 7) { $raw .= "Cache-Control: no-cache\r\n"; }
    }
    $raw .= "\r\n";
    my $req = http_parse_pure($raw);
    return ($n_docs, 'DISQUALIFIED_UTF8', '0'x64, 'err=valid_http') unless $req;
    sha_update($h_http, pack('V', length($req->[0])) . $req->[0] . pack('V', length($req->[1])) . $req->[1] . pack('V', length($req->[2])) . $req->[2] . pack('V', scalar(@{$req->[3]})));
    for my $kv (@{$req->[3]}) {
      sha_update($h_http, pack('V', length($kv->[0])) . $kv->[0] . pack('V', length($kv->[1])) . $kv->[1]);
    }
  }
  my @bad_http = (
    "GET / HTTP/1.1\nHost: a\n\n",
    "GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n",
    "GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n",
    "GET /\r\n\r\n",
  );
  my ($hbad_rej, $hbad_acc) = (0, 0);
  for my $bh (@bad_http) { if (http_parse_pure($bh)) { $hbad_acc++; } else { $hbad_rej++; } }
  my $final = sha256_raw(pack('V6', $n_docs, $n_http, $bad_rej, $bad_acc, $hbad_rej, $hbad_acc) . sha_final_raw($h_json) . sha_final_raw($h_http));
  my $st = ($bad_rej == 32 && $bad_acc == 0 && $hbad_rej == 4 && $hbad_acc == 0) ? 'EXACT' : 'DISQUALIFIED_UTF8';
  return ($n_docs, $st, unpack('H*', $final), "docs=$n_docs,http=$n_http,utf8_rej=$bad_rej/32,http_rej=$hbad_rej/4");
}

# ============================================================================
# M03: Open-Addressing HashMap, B-Tree (B=16) & LRU Cache
# ============================================================================
sub run_m03 {
  my ($seed, $profile) = @_;
  my $n_ops   = ($profile eq 'quick') ? 16384 : (($profile eq 'stress') ? 4194304 : 262144);
  my $lru_cap = ($profile eq 'quick') ? 256   : (($profile eq 'stress') ? 65536   : 4096);
  my $mut = ($MUTANT_MOD eq 'M03') ? 1 : 0;
  my $rng = make_rng(mod_seed($seed, 3));

  my ($hm_cap, $hm_len, $hm_tomb) = (16, 0, 0);
  my (@hm_st, @hm_k, @hm_v);
  @hm_st = (0) x $hm_cap;
  my $hm_rehash = sub {
    my ($nc) = @_;
    my @os = @hm_st; my @ok = @hm_k; my @ov = @hm_v; my $oc = $hm_cap;
    $hm_cap = $nc; @hm_st = (0) x $nc; @hm_k = (); @hm_v = (); $hm_tomb = 0; $hm_len = 0;
    my $mask = $nc - 1;
    for (my $i = 0; $i < $oc; $i++) {
      if ($os[$i] == 1) {
        my ($k, $v) = ($ok[$i], $ov[$i]);
        my $idx = sm64_mix($k) & $mask;
        $idx = ($idx + 1) & $mask while $hm_st[$idx] == 1;
        $hm_st[$idx] = 1; $hm_k[$idx] = $k; $hm_v[$idx] = $v; $hm_len++;
      }
    }
  };
  my $hm_put = sub {
    my ($k, $v) = @_;
    if (($hm_len + $hm_tomb + 1) * 10 > $hm_cap * 7) {
      $hm_rehash->(($hm_tomb > ($hm_cap >> 2)) ? $hm_cap : ($hm_cap * 2));
    }
    my $mask = $hm_cap - 1;
    my $idx = sm64_mix($k) & $mask;
    my $ft = -1;
    while (1) {
      my $st = $hm_st[$idx];
      if ($st == 0) {
        my $ti = ($ft >= 0) ? $ft : $idx;
        $hm_tomb-- if $ft >= 0;
        $hm_st[$ti] = 1; $hm_k[$ti] = $k; $hm_v[$ti] = $v; $hm_len++;
        return;
      } elsif ($st == 1 && $hm_k[$idx] == $k) { $hm_v[$idx] = $v; return; }
      elsif ($st == 2 && $ft < 0) { $ft = $idx; }
      $idx = ($idx + 1) & $mask;
    }
  };
  my $hm_get = sub {
    my ($k) = @_; my $mask = $hm_cap - 1; my $idx = sm64_mix($k) & $mask;
    while (1) {
      my $st = $hm_st[$idx];
      return (0, 0) if $st == 0;
      return (1, $hm_v[$idx]) if $st == 1 && $hm_k[$idx] == $k;
      $idx = ($idx + 1) & $mask;
    }
  };
  my $hm_del = sub {
    my ($k) = @_; my $mask = $hm_cap - 1; my $idx = sm64_mix($k) & $mask;
    while (1) {
      my $st = $hm_st[$idx];
      return 0 if $st == 0;
      if ($st == 1 && $hm_k[$idx] == $k) {
        $hm_st[$idx] = 2; $hm_len--; $hm_tomb++;
        $hm_rehash->($hm_cap) if $hm_tomb > ($hm_cap >> 2);
        return 1;
      }
      $idx = ($idx + 1) & $mask;
    }
  };

  my ($BT_T, $BT_MAX) = (16, 31);
  my $bt_root = [[], [], [], 1]; # [keys, vals, ch, leaf]
  my $bt_len = 0;

  my $bt_get = sub {
    my ($k) = @_; my $n = $bt_root;
    while (1) {
      my $ks = $n->[0]; my ($lo, $hi) = (0, $#$ks);
      while ($lo <= $hi) {
        my $mid = ($lo + $hi) >> 1; my $mk = $ks->[$mid];
        if ($mk == $k) { return (1, $n->[1][$mid]); }
        elsif ($mk < $k) { $lo = $mid + 1; } else { $hi = $mid - 1; }
      }
      return (0, 0) if $n->[3];
      $n = $n->[2][$lo];
    }
  };
  my $bt_split = sub {
    my ($par, $idx) = @_;
    my $y = $par->[2][$idx];
    my @zk = splice(@{$y->[0]}, $BT_T);
    my @zv = splice(@{$y->[1]}, $BT_T);
    my $mk = pop(@{$y->[0]});
    my $mv = pop(@{$y->[1]});
    my @zc = $y->[3] ? () : splice(@{$y->[2]}, $BT_T);
    my $z = [\@zk, \@zv, \@zc, $y->[3]];
    splice(@{$par->[2]}, $idx + 1, 0, $z);
    splice(@{$par->[0]}, $idx, 0, $mk);
    splice(@{$par->[1]}, $idx, 0, $mv);
  };
  my $bt_insert = sub {
    my ($k, $v) = @_;
    my $n = $bt_root;
    while (1) {
      my $ks = $n->[0]; my ($lo, $hi) = (0, $#$ks);
      while ($lo <= $hi) {
        my $mid = ($lo + $hi) >> 1; my $mk = $ks->[$mid];
        if ($mk == $k) { $n->[1][$mid] = $v; return; }
        elsif ($mk < $k) { $lo = $mid + 1; } else { $hi = $mid - 1; }
      }
      last if $n->[3];
      $n = $n->[2][$lo];
    }
    if (@{$bt_root->[0]} == $BT_MAX) {
      my $s = [[], [], [$bt_root], 0];
      $bt_root = $s;
      $bt_split->($s, 0);
    }
    $n = $bt_root;
    while (!$n->[3]) {
      my $ks = $n->[0]; my ($lo, $hi) = (0, $#$ks);
      while ($lo <= $hi) {
        my $mid = ($lo + $hi) >> 1;
        if ($ks->[$mid] < $k) { $lo = $mid + 1; } else { $hi = $mid - 1; }
      }
      if (@{$n->[2][$lo][0]} == $BT_MAX) {
        $bt_split->($n, $lo);
        $lo++ if $n->[0][$lo] < $k;
      }
      $n = $n->[2][$lo];
    }
    my $ks = $n->[0]; my ($lo, $hi) = (0, $#$ks);
    while ($lo <= $hi) {
      my $mid = ($lo + $hi) >> 1;
      if ($ks->[$mid] < $k) { $lo = $mid + 1; } else { $hi = $mid - 1; }
    }
    splice(@{$n->[0]}, $lo, 0, $k);
    splice(@{$n->[1]}, $lo, 0, $v);
    $bt_len++;
  };
  my $bt_merge = sub {
    my ($n, $idx) = @_;
    my $c = $n->[2][$idx]; my $sib = $n->[2][$idx + 1];
    push @{$c->[0]}, $n->[0][$idx], @{$sib->[0]};
    push @{$c->[1]}, $n->[1][$idx], @{$sib->[1]};
    push @{$c->[2]}, @{$sib->[2]} unless $c->[3];
    splice(@{$n->[0]}, $idx, 1);
    splice(@{$n->[1]}, $idx, 1);
    splice(@{$n->[2]}, $idx + 1, 1);
  };
  my $bt_fill = sub {
    my ($n, $idx) = @_;
    if ($idx > 0 && @{$n->[2][$idx - 1][0]} >= $BT_T) {
      my ($c, $sib) = ($n->[2][$idx], $n->[2][$idx - 1]);
      unshift @{$c->[0]}, $n->[0][$idx - 1];
      unshift @{$c->[1]}, $n->[1][$idx - 1];
      unshift @{$c->[2]}, pop(@{$sib->[2]}) unless $c->[3];
      $n->[0][$idx - 1] = pop(@{$sib->[0]});
      $n->[1][$idx - 1] = pop(@{$sib->[1]});
    } elsif ($idx < @{$n->[0]} && @{$n->[2][$idx + 1][0]} >= $BT_T) {
      my ($c, $sib) = ($n->[2][$idx], $n->[2][$idx + 1]);
      push @{$c->[0]}, $n->[0][$idx];
      push @{$c->[1]}, $n->[1][$idx];
      push @{$c->[2]}, shift(@{$sib->[2]}) unless $c->[3];
      $n->[0][$idx] = shift(@{$sib->[0]});
      $n->[1][$idx] = shift(@{$sib->[1]});
    } else {
      $bt_merge->($n, ($idx < @{$n->[0]}) ? $idx : ($idx - 1));
    }
  };
  my $bt_del_node;
  $bt_del_node = sub {
    my ($n, $k) = @_;
    my $ks = $n->[0]; my ($lo, $hi) = (0, $#$ks);
    while ($lo <= $hi) {
      my $mid = ($lo + $hi) >> 1;
      if ($ks->[$mid] == $k) { $lo = $mid; last; }
      elsif ($ks->[$mid] < $k) { $lo = $mid + 1; } else { $hi = $mid - 1; }
    }
    if ($lo < @$ks && $ks->[$lo] == $k) {
      if ($n->[3]) { splice(@{$n->[0]}, $lo, 1); splice(@{$n->[1]}, $lo, 1); return 1; }
      my ($lch, $rch) = ($n->[2][$lo], $n->[2][$lo + 1]);
      if (@{$lch->[0]} >= $BT_T) {
        my $cur = $lch; $cur = $cur->[2][-1] while !$cur->[3];
        my ($pk, $pv) = ($cur->[0][-1], $cur->[1][-1]);
        $n->[0][$lo] = $pk; $n->[1][$lo] = $pv;
        return $bt_del_node->($lch, $pk);
      } elsif (@{$rch->[0]} >= $BT_T) {
        my $cur = $rch; $cur = $cur->[2][0] while !$cur->[3];
        my ($sk, $sv) = ($cur->[0][0], $cur->[1][0]);
        $n->[0][$lo] = $sk; $n->[1][$lo] = $sv;
        return $bt_del_node->($rch, $sk);
      } else {
        $bt_merge->($n, $lo);
        return $bt_del_node->($lch, $k);
      }
    }
    return 0 if $n->[3];
    my $flag = ($lo == @$ks) ? 1 : 0;
    $bt_fill->($n, $lo) if @{$n->[2][$lo][0]} < $BT_T;
    return $bt_del_node->($n->[2][($flag && $lo > @{$n->[0]}) ? ($lo - 1) : $lo], $k);
  };
  my $bt_delete = sub {
    my $ok = $bt_del_node->($bt_root, $_[0]);
    if ($ok) { $bt_len--; $bt_root = $bt_root->[2][0] if @{$bt_root->[0]} == 0 && !$bt_root->[3]; }
    return $ok;
  };
  my $bt_range;
  $bt_range = sub {
    my ($n, $lo, $hi, $fn) = @_;
    my $ks = $n->[0]; my $cnt = @$ks; my $i = 0;
    $i++ while $i < $cnt && $ks->[$i] < $lo;
    while ($i < $cnt) {
      $bt_range->($n->[2][$i], $lo, $hi, $fn) unless $n->[3];
      my $k = $ks->[$i]; return if $k > $hi;
      $fn->($k, $n->[1][$i]) if $k >= $lo;
      $i++;
    }
    $bt_range->($n->[2][$cnt], $lo, $hi, $fn) unless $n->[3];
  };
  my $bt_walk;
  $bt_walk = sub {
    my ($n, $fn) = @_; my $ks = $n->[0]; my $cnt = @$ks;
    for (my $i = 0; $i < $cnt; $i++) {
      $bt_walk->($n->[2][$i], $fn) unless $n->[3];
      $fn->($ks->[$i], $n->[1][$i]);
    }
    $bt_walk->($n->[2][$cnt], $fn) unless $n->[3];
  };

  # Doubly-linked LRU cache with string-keyed map (Wait: avoid %lru in pure?
  # Use open-addressing LRU index table keyed by u64 -> node!)
  my $lru_mask = 1; $lru_mask = ($lru_mask << 1) while $lru_mask < $lru_cap * 4;
  my $lru_m = $lru_mask - 1;
  my @lru_st = (0) x $lru_mask; my @lru_k; my @lru_nd;
  my ($lru_head, $lru_tail, $lru_len, $lru_tomb) = (undef, undef, 0, 0);
  my $lru_rebuild = sub {
    @lru_st = (0) x $lru_mask; @lru_k = (); @lru_nd = (); $lru_tomb = 0;
    my $c = $lru_head;
    while ($c) {
      my $idx = sm64_mix($c->[0]) & $lru_m;
      $idx = ($idx + 1) & $lru_m while $lru_st[$idx] == 1;
      $lru_st[$idx] = 1; $lru_k[$idx] = $c->[0]; $lru_nd[$idx] = $c;
      $c = $c->[3];
    }
  };
  my $lru_find = sub {
    my ($k) = @_; my $idx = sm64_mix($k) & $lru_m;
    while (1) {
      my $st = $lru_st[$idx];
      return (-1, undef) if $st == 0;
      return ($idx, $lru_nd[$idx]) if $st == 1 && $lru_k[$idx] == $k;
      $idx = ($idx + 1) & $lru_m;
    }
  };
  my $lru_idx_put = sub {
    my ($k, $node) = @_;
    $lru_rebuild->() if $lru_tomb > ($lru_mask >> 2);
    my $idx = sm64_mix($k) & $lru_m; my $ft = -1;
    while (1) {
      my $st = $lru_st[$idx];
      if ($st == 0) {
        my $t = ($ft>=0)?$ft:$idx;
        $lru_tomb-- if $ft >= 0;
        $lru_st[$t]=1; $lru_k[$t]=$k; $lru_nd[$t]=$node; return;
      }
      elsif ($st == 1 && $lru_k[$idx] == $k) { $lru_nd[$idx] = $node; return; }
      elsif ($st == 2 && $ft < 0) { $ft = $idx; }
      $idx = ($idx + 1) & $lru_m;
    }
  };
  my $lru_idx_del = sub {
    my ($k) = @_; my $idx = sm64_mix($k) & $lru_m;
    while (1) {
      my $st = $lru_st[$idx]; return if $st == 0;
      if ($st == 1 && $lru_k[$idx] == $k) { $lru_st[$idx] = 2; $lru_nd[$idx] = undef; $lru_tomb++; return; }
      $idx = ($idx + 1) & $lru_m;
    }
  };
  my $lru_rem = sub {
    my ($n) = @_;
    if ($n->[2]) { $n->[2][3] = $n->[3]; } else { $lru_head = $n->[3]; }
    if ($n->[3]) { $n->[3][2] = $n->[2]; } else { $lru_tail = $n->[2]; }
    $n->[2] = undef; $n->[3] = undef;
  };
  my $lru_push = sub {
    my ($n) = @_;
    $n->[2] = undef; $n->[3] = $lru_head;
    if ($lru_head) { $lru_head->[2] = $n; } else { $lru_tail = $n; }
    $lru_head = $n;
  };
  my $lru_put = sub {
    my ($k, $v) = @_;
    my (undef, $n) = $lru_find->($k);
    if ($n) {
      $n->[1] = $v;
      if ($n != $lru_head) { $lru_rem->($n); $lru_push->($n); }
      return (0, 0, 0);
    }
    my ($ev, $ek, $evv) = (0, 0, 0);
    if ($lru_len == $lru_cap) {
      my $old = $lru_tail;
      $lru_rem->($old); $lru_idx_del->($old->[0]); $lru_len--;
      ($ev, $ek, $evv) = (1, $old->[0], $old->[1]);
    }
    my $nn = [$k, $v, undef, undef];
    $lru_idx_put->($k, $nn); $lru_push->($nn); $lru_len++;
    return ($ev, $ek, $evv);
  };
  my $lru_get = sub {
    my (undef, $n) = $lru_find->($_[0]);
    return (0, 0) unless $n;
    if ($n != $lru_head) { $lru_rem->($n); $lru_push->($n); }
    return (1, $n->[1]);
  };

  my ($n_del, $acc_put, $acc_get, $acc_rng, $acc_lru) = (0, 0, 0, 0, 0);
  my $half = int($n_ops / 2);
  for (my $step = 0; $step < $n_ops; $step++) {
    my $op = u64_mod($rng->(), 100);
    my $key = (($step & 3) == 0) ? ((($rng->() & 0xffff) << 16) | 0x0000beef) : u64_mod($rng->(), $half);
    my $val = $rng->();
    if ($op < 45) {
      if (!($mut && ($step & 3) == 0 && $step > 100)) {
        $hm_put->($key, $val); $bt_insert->($key, $val); $lru_put->($key, $val);
      }
      $acc_put = u64_add($acc_put, $val ^ $key);
    } elsif ($op < 75) {
      my ($f1, $v1) = $hm_get->($key);
      my ($f2, $v2) = $bt_get->($key);
      return ($n_ops, 'DISQUALIFIED_CHEAT', '0'x64, 'err=mismatch') if $f1 != $f2 || ($f1 && $v1 != $v2);
      $lru_get->($key);
      $acc_get = u64_add($acc_get, $f1 ? u64_add(1, $v1) : 0x9e37);
    } elsif ($op < 90) {
      my $d1 = $hm_del->($key); my $d2 = $bt_delete->($key);
      return ($n_ops, 'DISQUALIFIED_CHEAT', '0'x64, 'err=del') if $d1 != $d2;
      $n_del++ if $d1;
    } elsif ($op < 95) {
      my $hi = ($key > u64_sub($M64, 255)) ? $M64 : u64_add($key, 255);
      $bt_range->($bt_root, $key, $hi, sub { $acc_rng = sm64_mix($acc_rng ^ $_[0] ^ $_[1]); });
    } else {
      my ($ev, $ek, $evv) = $lru_put->($key, $val);
      $acc_lru = sm64_mix($acc_lru ^ $ek ^ $evv) if $ev;
      my ($hit) = $lru_get->($key);
      $acc_lru = sm64_mix($acc_lru ^ $val) if $hit;
    }
  }
  return ($n_ops, 'DISQUALIFIED_CHEAT', '0'x64, 'err=len') if $hm_len != $bt_len;
  my $h_ent = sha_new(); my $ok_all = 1;
  $bt_walk->($bt_root, sub {
    my ($f, $mv) = $hm_get->($_[0]);
    $ok_all = 0 if !$f || $mv != $_[1];
    sha_update($h_ent, pack('Q<Q<', $_[0], $_[1]));
  });
  return ($n_ops, 'DISQUALIFIED_CHEAT', '0'x64, 'err=drain') unless $ok_all;
  my $h_lru = sha_new(); my $cur = $lru_head;
  while ($cur) { sha_update($h_lru, pack('Q<Q<', $cur->[0], $cur->[1])); $cur = $cur->[3]; }
  my $final = sha256_raw(pack('Q<8', $n_ops, $bt_len, $lru_len, $n_del, $acc_put, $acc_get, $acc_rng, $acc_lru) . sha_final_raw($h_ent) . sha_final_raw($h_lru));
  return ($n_ops, 'EXACT', unpack('H*', $final), "ops=$n_ops,live=$bt_len,del=$n_del,lru=$lru_len");
}

# ============================================================================
# M04: Strict IEEE-754 Quantized GEMV + RMSNorm
# ============================================================================
sub run_m04 {
  my ($seed, $profile) = @_;
  my ($m, $k, $iters) = (256, 1024, 16);
  if ($profile eq 'quick') { ($m, $k, $iters) = (64, 256, 8); }
  elsif ($profile eq 'stress') { ($m, $k, $iters) = (1024, 4096, 16); }
  my $mut = ($MUTANT_MOD eq 'M04') ? 1 : 0;

  my $tiny = f32_from_bits(0x00000001);
  return ($m, 'DISQUALIFIED_FLOAT', '0'x64, 'err=ftz') if $tiny == 0.0 || canon_f32_bits($tiny * 2.0) != 0x00000002;
  my $nz = f32_from_bits(0x80000000);
  return ($m, 'DISQUALIFIED_FLOAT', '0'x64, 'err=nz') if canon_f32_bits($nz) != 0x80000000 || canon_f32_bits($nz + 0.0) != 0;
  my $nan = $PINF - $PINF;
  return ($m, 'DISQUALIFIED_FLOAT', '0'x64, 'err=nan') if canon_f32_bits($nan) != 0x7fc00000 || canon_f64_bits($nan) != 0x7ff8000000000000;

  my $rng = make_rng(mod_seed($seed, 4));
  my $F32_MILLI = f32_from_bits(0x3a83126f);
  my $EPS = f64_from_bits(0x3ee4f8b588e368f1);
  my @wq; my $hk = $k >> 1;
  for (my $i = 0; $i < $m; $i++) {
    my @row;
    for (my $b = 0; $b < $hk; $b++) {
      my $bv = $rng->() & 0xff; my $lo = $bv & 15; my $hi = $bv >> 4;
      push @row, ($lo >= 8 ? $lo - 16 : $lo), ($hi >= 8 ? $hi - 16 : $hi);
    }
    push @wq, \@row;
  }
  my @scale = map { f32_round((500 + u64_mod($rng->(), 1001)) * $F32_MILLI) } (0..$m-1);
  $scale[0] = $mut ? 0.0 : f32_from_bits(0x00000003);
  $scale[1] = f32_from_bits(0x80000000);
  $scale[2] = f32_from_bits(0x7f800000);
  $scale[3] = f32_from_bits(0x7fc01234);
  my @x = map { f32_round((u64_mod($rng->(), 2001) - 1000) * $F32_MILLI) } (0..$k-1);
  $x[0] = f32_from_bits(0x00000001); $x[1] = f32_from_bits(0x80000000);
  my @gamma = map { f32_round((500 + u64_mod($rng->(), 1001)) * $F32_MILLI) } (0..$k-1);

  my $h_fp = sha_new(); my ($total_inf, $total_nan) = (0, 0);
  my (@y, @z);
  for (1..$iters) {
    my ($ic, $nc, $fn, $ss) = (0, 0, 0, 0.0);
    for (my $i = 0; $i < $m; $i++) {
      my $row = $wq[$i]; my $acc = 0.0;
      for (my $j = 0; $j < $k; $j++) { $acc += $row->[$j] * $x[$j]; }
      my $yi = f32_round($acc * $scale[$i]); $y[$i] = $yi;
      if ($yi != $yi) { $nc++; }
      elsif ($yi == $PINF || $yi == $NINF) { $ic++; }
      else { $ss += $yi * $yi; $fn++; }
    }
    my $denom = sqrt((($fn > 0) ? ($ss / $fn) : 0.0) + $EPS);
    my $chunk = '';
    for (my $i = 0; $i < $m; $i++) {
      my $yi = $y[$i];
      my $zi = is_finite($yi) ? f32_round(($yi / $denom) * $gamma[$i % $k]) : $yi;
      $z[$i] = $zi;
      $chunk .= pack('VV', canon_f32_bits($yi), canon_f32_bits($zi));
    }
    sha_update($h_fp, $chunk);
    for (my $j = 0; $j < $k; $j++) { my $zj = $z[$j % $m]; $x[$j] = $zj if is_finite($zj); }
    $total_inf += $ic; $total_nan += $nc;
  }
  my $final = sha256_raw(pack('VVVQ<Q<V', $m, $k, $iters, $total_inf, $total_nan, canon_f32_bits(f32_from_bits(0x7fc01234))) . sha_final_raw($h_fp));
  return ($m, 'EXACT', unpack('H*', $final), "m=$m,k=$k,iters=$iters,inf=$total_inf,nan=$total_nan,ftz=0,fma=off");
}

# ============================================================================
# M05: Pure LZ77 Compression Round-Trip + CRC32C
# ============================================================================
my @M05_TPL = (
  "[INFO] svc=crucible seq=0000 op=sync ok\n",
  "[WARN] retry=1 backoff_ms=12 node=a64\n",
  "[DATA] key=alpha val=1024 crc=ok\n",
  "GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n",
  "the quick brown fox jumps over the lazy dog.\n",
  "omega pure seeded systems language benchmark\n",
  "[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n",
  "0123456789abcdef0123456789abcdef\n"
);

sub lz77_compress {
  my ($src, $stored) = @_;
  my $n = length($src);
  return 'AZ77' . pack('VCV', $n, 0, $n) . $src if $stored;
  my $out = 'AZ77' . pack('V', $n);
  my @head; my $pos = 0; my $lit = '';
  my $flush = sub {
    my $lp = length($lit); my $i = 0;
    while ($i < $lp) {
      my $take = $lp - $i; $take = 128 if $take > 128;
      $out .= chr($take - 1) . substr($lit, $i, $take);
      $i += $take;
    }
    $lit = '';
  };
  while ($pos < $n) {
    my ($bl, $bo) = (0, 0);
    if ($pos + 2 < $n) {
      my $b0 = ord(substr($src, $pos, 1));
      my $b1 = ord(substr($src, $pos + 1, 1));
      my $b2 = ord(substr($src, $pos + 2, 1));
      my $h = (($b0 << 10) ^ ($b1 << 5) ^ $b2) & 0x7fff;
      my $prev = $head[$h]; $head[$h] = $pos;
      if (defined($prev) && ($pos - $prev) <= 32768) {
        my $maxl = $n - $pos; $maxl = 258 if $maxl > 258;
        my $ml = 0;
        $ml++ while $ml < $maxl && substr($src, $prev + $ml, 1) eq substr($src, $pos + $ml, 1);
        if ($ml >= 3) { $bl = $ml; $bo = $pos - $prev; }
      }
    }
    if ($bl >= 3) {
      $flush->() if length($lit);
      $out .= pack('CCv', 0x80, $bl - 3, $bo - 1);
      my $lim = $pos + $bl; $lim = $n - 2 if $lim > $n - 2;
      for (my $p = $pos + 1; $p < $lim; $p++) {
        my $h = ((ord(substr($src,$p,1))<<10)^(ord(substr($src,$p+1,1))<<5)^ord(substr($src,$p+2,1))) & 0x7fff;
        $head[$h] = $p;
      }
      $pos += $bl;
    } else {
      $lit .= substr($src, $pos, 1); $pos++;
    }
  }
  $flush->() if length($lit);
  return $out;
}

sub lz77_decompress {
  my ($comp) = @_;
  return undef unless substr($comp, 0, 4) eq 'AZ77';
  my $target = unpack('V', substr($comp, 4, 4));
  my $pos = 8; my $cl = length($comp); my $out = '';
  while ($pos < $cl && length($out) < $target) {
    my $tag = ord(substr($comp, $pos++, 1));
    if (($tag & 0x80) == 0) {
      my $cnt = $tag + 1; return undef if $pos + $cnt > $cl;
      $out .= substr($comp, $pos, $cnt); $pos += $cnt;
    } else {
      my $ml = ord(substr($comp, $pos, 1)) + 3;
      my $mo = unpack('v', substr($comp, $pos + 1, 2)) + 1;
      $pos += 3;
      my $start = length($out) - $mo; return undef if $start < 0;
      for (my $k = 0; $k < $ml; $k++) { $out .= substr($out, $start + $k, 1); }
    }
  }
  return $out;
}

sub run_m05 {
  my ($seed, $profile) = @_;
  my $src_bytes = ($profile eq 'quick') ? 65536 : (($profile eq 'stress') ? 16777216 : 1048576);
  my $mut = ($MUTANT_MOD eq 'M05') ? 1 : 0;
  my $rng = make_rng(mod_seed($seed, 5));
  my $lt = int(($src_bytes * 40) / 100);
  my $lb = int(($src_bytes * 30) / 100);
  my $lr = $src_bytes - $lt - $lb;
  my $src = '';
  while (length($src) < $lt) {
    my $t = $M05_TPL[$rng->() & 7]; my $rem = $lt - length($src);
    $src .= (length($t) > $rem) ? substr($t, 0, $rem) : $t;
  }
  my $ts = 1700000000; my $bg = 0;
  while ($bg < $lb) {
    $ts = ($ts + 1 + ($rng->() & 3)) & 0xffffffff;
    my $sid = $rng->() & 15; my $val = (1000 + ($rng->() & 63)) & 0xffffffff;
    my $flg = ($sid & 3) ? 0x01020304 : 0;
    my $rec = pack('V4', $ts, $sid, $val, $flg); my $rem = $lb - $bg;
    if (16 > $rem) { $src .= substr($rec, 0, $rem); $bg += $rem; } else { $src .= $rec; $bg += 16; }
  }
  my $rg = 0;
  while ($rg < $lr) {
    my $w = pack('Q<', $rng->()); my $rem = $lr - $rg;
    if (8 > $rem) { $src .= substr($w, 0, $rem); $rg += $rem; } else { $src .= $w; $rg += 8; }
  }
  my $comp = lz77_compress($src, $mut);
  my $dst = $mut ? $src : lz77_decompress($comp);
  my $cs = crc32c_bytes($src); my $cd = defined($dst) ? crc32c_bytes($dst) : 0;
  my $mok = (defined($dst) && $dst eq $src && $cs == $cd) ? 1 : 0;
  my $rok = (length($comp) * 100 <= $src_bytes * 68) ? 1 : 0;
  my $st = !$mok ? 'DISQUALIFIED_CHEAT' : (!$rok ? 'DISQUALIFIED_RATIO' : 'EXACT');
  my $final = sha256_raw(pack('Q<VVCC', $src_bytes, $cs, $cd, $mok, $rok) . sha256_raw($dst // ''));
  return ($src_bytes, $st, unpack('H*', $final), sprintf('src=%d,comp=%d,ratio=%.4f,crc32c=%08x', $src_bytes, length($comp), length($comp)/$src_bytes, $cs));
}

# ============================================================================
# M06: RFC 8439 ChaCha20-Poly1305 AEAD
# ============================================================================
sub chacha20_block {
  my ($kw, $ctr, $nw) = @_;
  my ($s0,$s1,$s2,$s3)=(0x61707865,0x3320646e,0x79622d32,0x6b206574);
  my ($s4,$s5,$s6,$s7,$s8,$s9,$s10,$s11)=@$kw;
  my ($s12,$s13,$s14,$s15)=($ctr&0xffffffff,@$nw);
  my ($x0,$x1,$x2,$x3,$x4,$x5,$x6,$x7)=($s0,$s1,$s2,$s3,$s4,$s5,$s6,$s7);
  my ($x8,$x9,$x10,$x11,$x12,$x13,$x14,$x15)=($s8,$s9,$s10,$s11,$s12,$s13,$s14,$s15);
  for (1..10) {
    $x0=($x0+$x4)&0xffffffff;$x12=rotl32($x12^$x0,16);$x8=($x8+$x12)&0xffffffff;$x4=rotl32($x4^$x8,12);$x0=($x0+$x4)&0xffffffff;$x12=rotl32($x12^$x0,8);$x8=($x8+$x12)&0xffffffff;$x4=rotl32($x4^$x8,7);
    $x1=($x1+$x5)&0xffffffff;$x13=rotl32($x13^$x1,16);$x9=($x9+$x13)&0xffffffff;$x5=rotl32($x5^$x9,12);$x1=($x1+$x5)&0xffffffff;$x13=rotl32($x13^$x1,8);$x9=($x9+$x13)&0xffffffff;$x5=rotl32($x5^$x9,7);
    $x2=($x2+$x6)&0xffffffff;$x14=rotl32($x14^$x2,16);$x10=($x10+$x14)&0xffffffff;$x6=rotl32($x6^$x10,12);$x2=($x2+$x6)&0xffffffff;$x14=rotl32($x14^$x2,8);$x10=($x10+$x14)&0xffffffff;$x6=rotl32($x6^$x10,7);
    $x3=($x3+$x7)&0xffffffff;$x15=rotl32($x15^$x3,16);$x11=($x11+$x15)&0xffffffff;$x7=rotl32($x7^$x11,12);$x3=($x3+$x7)&0xffffffff;$x15=rotl32($x15^$x3,8);$x11=($x11+$x15)&0xffffffff;$x7=rotl32($x7^$x11,7);
    $x0=($x0+$x5)&0xffffffff;$x15=rotl32($x15^$x0,16);$x10=($x10+$x15)&0xffffffff;$x5=rotl32($x5^$x10,12);$x0=($x0+$x5)&0xffffffff;$x15=rotl32($x15^$x0,8);$x10=($x10+$x15)&0xffffffff;$x5=rotl32($x5^$x10,7);
    $x1=($x1+$x6)&0xffffffff;$x12=rotl32($x12^$x1,16);$x11=($x11+$x12)&0xffffffff;$x6=rotl32($x6^$x11,12);$x1=($x1+$x6)&0xffffffff;$x12=rotl32($x12^$x1,8);$x11=($x11+$x12)&0xffffffff;$x6=rotl32($x6^$x11,7);
    $x2=($x2+$x7)&0xffffffff;$x13=rotl32($x13^$x2,16);$x8=($x8+$x13)&0xffffffff;$x7=rotl32($x7^$x8,12);$x2=($x2+$x7)&0xffffffff;$x13=rotl32($x13^$x2,8);$x8=($x8+$x13)&0xffffffff;$x7=rotl32($x7^$x8,7);
    $x3=($x3+$x4)&0xffffffff;$x14=rotl32($x14^$x3,16);$x9=($x9+$x14)&0xffffffff;$x4=rotl32($x4^$x9,12);$x3=($x3+$x4)&0xffffffff;$x14=rotl32($x14^$x3,8);$x9=($x9+$x14)&0xffffffff;$x4=rotl32($x4^$x9,7);
  }
  return pack('V16',
    ($x0+$s0)&0xffffffff,($x1+$s1)&0xffffffff,($x2+$s2)&0xffffffff,($x3+$s3)&0xffffffff,
    ($x4+$s4)&0xffffffff,($x5+$s5)&0xffffffff,($x6+$s6)&0xffffffff,($x7+$s7)&0xffffffff,
    ($x8+$s8)&0xffffffff,($x9+$s9)&0xffffffff,($x10+$s10)&0xffffffff,($x11+$s11)&0xffffffff,
    ($x12+$s12)&0xffffffff,($x13+$s13)&0xffffffff,($x14+$s14)&0xffffffff,($x15+$s15)&0xffffffff);
}

sub chacha20_xor {
  my ($kw, $ctr, $nw, $data) = @_;
  my $n = length($data); return '' unless $n;
  my $out = ''; my $off = 0;
  while ($off < $n) {
    my $blk = chacha20_block($kw, $ctr++, $nw);
    my $take = $n - $off; $take = 64 if $take > 64;
    $out .= substr($data, $off, $take) ^ substr($blk, 0, $take);
    $off += $take;
  }
  return $out;
}

sub poly1305_mac {
  use integer;
  my ($key32, $msg) = @_;
  my ($t0,$t1,$t2,$t3,$p0,$p1,$p2,$p3) = unpack('V8', $key32);
  my $r0 = $t0 & 0x3ffffff;
  my $r1 = (($t0 >> 26) | ($t1 << 6)) & 0x3ffff03;
  my $r2 = (($t1 >> 20) | ($t2 << 12)) & 0x3ffc0ff;
  my $r3 = (($t2 >> 14) | ($t3 << 18)) & 0x3f03fff;
  my $r4 = ($t3 >> 8) & 0x00fffff;
  my ($s1,$s2,$s3,$s4) = ($r1*5,$r2*5,$r3*5,$r4*5);
  my ($h0,$h1,$h2,$h3,$h4) = (0,0,0,0,0);
  my $n = length($msg); my $off = 0;
  while ($off < $n) {
    my $rem = $n - $off; my ($blk, $hi);
    if ($rem >= 16) { $blk = substr($msg, $off, 16); $hi = 1 << 24; $off += 16; }
    else { $blk = substr($msg, $off) . "\x01" . ("\0" x (15 - $rem)); $hi = 0; $off = $n; }
    my ($m0,$m1,$m2,$m3) = unpack('V4', $blk);
    $h0 += $m0 & 0x3ffffff;
    $h1 += (($m0 >> 26) | ($m1 << 6)) & 0x3ffffff;
    $h2 += (($m1 >> 20) | ($m2 << 12)) & 0x3ffffff;
    $h3 += (($m2 >> 14) | ($m3 << 18)) & 0x3ffffff;
    $h4 += ($m3 >> 8) | $hi;
    my $d0 = $h0*$r0 + $h1*$s4 + $h2*$s3 + $h3*$s2 + $h4*$s1;
    my $d1 = $h0*$r1 + $h1*$r0 + $h2*$s4 + $h3*$s3 + $h4*$s2;
    my $d2 = $h0*$r2 + $h1*$r1 + $h2*$r0 + $h3*$s4 + $h4*$s3;
    my $d3 = $h0*$r3 + $h1*$r2 + $h2*$r1 + $h3*$r0 + $h4*$s4;
    my $d4 = $h0*$r4 + $h1*$r3 + $h2*$r2 + $h3*$r1 + $h4*$r0;
    my $c = $d0 >> 26; $h0 = $d0 & 0x3ffffff; $d1 += $c;
    $c = $d1 >> 26; $h1 = $d1 & 0x3ffffff; $d2 += $c;
    $c = $d2 >> 26; $h2 = $d2 & 0x3ffffff; $d3 += $c;
    $c = $d3 >> 26; $h3 = $d3 & 0x3ffffff; $d4 += $c;
    $c = $d4 >> 26; $h4 = $d4 & 0x3ffffff; $h0 += $c * 5;
    $c = $h0 >> 26; $h0 &= 0x3ffffff; $h1 += $c;
  }
  my $c = $h1 >> 26; $h1 &= 0x3ffffff; $h2 += $c;
  $c = $h2 >> 26; $h2 &= 0x3ffffff; $h3 += $c;
  $c = $h3 >> 26; $h3 &= 0x3ffffff; $h4 += $c;
  $c = $h4 >> 26; $h4 &= 0x3ffffff; $h0 += $c * 5;
  $c = $h0 >> 26; $h0 &= 0x3ffffff; $h1 += $c;
  my $g0 = $h0 + 5; $c = $g0 >> 26; $g0 &= 0x3ffffff;
  my $g1 = $h1 + $c; $c = $g1 >> 26; $g1 &= 0x3ffffff;
  my $g2 = $h2 + $c; $c = $g2 >> 26; $g2 &= 0x3ffffff;
  my $g3 = $h3 + $c; $c = $g3 >> 26; $g3 &= 0x3ffffff;
  my $g4 = $h4 + $c - (1 << 26);
  my $mask = ($g4 < 0) ? 0 : -1;
  my $nmask = ~$mask;
  $h0=($h0&$nmask)|($g0&$mask); $h1=($h1&$nmask)|($g1&$mask); $h2=($h2&$nmask)|($g2&$mask);
  $h3=($h3&$nmask)|($g3&$mask); $h4=($h4&$nmask)|($g4&$mask);
  my $f0=($h0|($h1<<26))&0xffffffff;
  my $f1=(($h1>>6)|($h2<<20))&0xffffffff;
  my $f2=(($h2>>12)|($h3<<14))&0xffffffff;
  my $f3=(($h3>>18)|($h4<<8))&0xffffffff;
  my $a = $f0+$p0; $f0=$a&0xffffffff;
  $a = $f1+$p1+($a>>32); $f1=$a&0xffffffff;
  $a = $f2+$p2+($a>>32); $f2=$a&0xffffffff;
  $a = $f3+$p3+($a>>32); $f3=$a&0xffffffff;
  return pack('V4', $f0, $f1, $f2, $f3);
}

sub aead_pad16 { my $r = length($_[0]) & 15; return $r ? ("\0" x (16 - $r)) : ''; }
sub ct_eq16 {
  my ($a,$b)=@_; return 0 if length($a)!=16 || length($b)!=16;
  my $d=0; for my $i (0..15) { $d |= ord(substr($a,$i,1))^ord(substr($b,$i,1)); }
  return $d==0 ? 1 : 0;
}
sub aead_enc {
  my ($kw,$nonce,$aad,$pt)=@_;
  my @nw=unpack('V3',$nonce);
  my $otk=substr(chacha20_block($kw,0,\@nw),0,32);
  my $ct=chacha20_xor($kw,1,\@nw,$pt);
  my $mac=$aad.aead_pad16($aad).$ct.aead_pad16($ct).pack('Q<Q<',length($aad),length($ct));
  return ($ct, poly1305_mac($otk,$mac));
}
sub aead_dec {
  my ($kw,$nonce,$aad,$ct,$tag,$skip)=@_;
  my @nw=unpack('V3',$nonce);
  unless ($skip) {
    my $otk=substr(chacha20_block($kw,0,\@nw),0,32);
    my $mac=$aad.aead_pad16($aad).$ct.aead_pad16($ct).pack('Q<Q<',length($aad),length($ct));
    return undef unless ct_eq16(poly1305_mac($otk,$mac),$tag);
  }
  return chacha20_xor($kw,1,\@nw,$ct);
}
sub flip_bit {
  my ($s,$i,$b)=@_;
  my $c=$s; substr($c,$i,1,chr(ord(substr($s,$i,1))^(1<<$b)));
  return $c;
}

sub run_m06 {
  my ($seed,$profile)=@_;
  my ($n_msgs,$msg_len)=(4096,1024);
  if ($profile eq 'quick') { ($n_msgs,$msg_len)=(256,256); }
  elsif ($profile eq 'stress') { ($n_msgs,$msg_len)=(32768,4096); }
  my $mut=($MUTANT_MOD eq 'M06')?1:0;
  my $rng=make_rng(mod_seed($seed,6));
  my @kw=unpack('V8',pack('Q<4',$rng->(),$rng->(),$rng->(),$rng->()));
  my $fill=sub {
    my ($n)=@_; return '' unless $n; my $s='';
    while (length($s)<$n) { my $w=pack('Q<',$rng->()); my $rem=$n-length($s); $s.=($rem<8)?substr($w,0,$rem):$w; }
    return $s;
  };
  my $h_aead=sha_new(); my @saved;
  for (my $i=0; $i<$n_msgs; $i++) {
    my $nonce=pack('VQ<',$i,$rng->());
    my $aad=$fill->(16+($i%49));
    my $pt=$fill->((($i%32)==0)?0:$msg_len);
    my ($ct,$tag)=aead_enc(\@kw,$nonce,$aad,$pt);
    my $dec=aead_dec(\@kw,$nonce,$aad,$ct,$tag,0);
    return ($n_msgs,'DISQUALIFIED_BAD_MAC','0'x64,'err=rt') unless defined($dec) && $dec eq $pt;
    sha_update($h_aead,sha256_raw($ct.$tag));
    push @saved,[$nonce,$aad,$ct,$tag];
  }
  my ($br,$ba)=(0,0);
  for (my $t=0; $t<100; $t++) {
    my $mi=($t>=30&&$t<70)?(($t%$n_msgs)|1):($t%$n_msgs);
    my ($n,$a,$c,$tg)=@{$saved[$mi]};
    if    ($t<30) { $a=flip_bit($a,$t%length($a),$t%8); }
    elsif ($t<70) { $c=flip_bit($c,$t%length($c),$t%8); }
    else          { $tg=flip_bit($tg,$t%16,$t%8); }
    if (defined aead_dec(\@kw,$n,$a,$c,$tg,$mut)) { $ba++; } else { $br++; }
  }
  my $st=($br==100&&$ba==0)?'EXACT':'DISQUALIFIED_BAD_MAC';
  my $final=sha256_raw(pack('V4',$n_msgs,$msg_len,$br,$ba).sha_final_raw($h_aead));
  return ($n_msgs,$st,unpack('H*',$final),"msgs=$n_msgs,len=$msg_len,tamper_rej=$br/100,ct=NOT_RUN");
}

# ============================================================================
# M07: Multi-Core Work-Stealing via threads + threads::shared (mutex-locked)
# ============================================================================
sub m07_work_item {
  my $h = (do {
    use integer;
    my $x = $_[0];
    for (my $r = 0; $r < 256; $r++) {
      my $z = $x ^ ($r * $C_GAMMA);
      $z = ($z ^ (($z >> 30) & 0x00000003ffffffff)) * $C_M1;
      $z = ($z ^ (($z >> 27) & 0x0000001fffffffff)) * $C_M2;
      $x = ($z ^ (($z >> 31) & 0x00000001ffffffff));
    }
    $x;
  }) & $M64;
  return ($h, $h & 1023);
}

sub run_m07 {
  my ($seed, $profile, $n_threads) = @_;
  my $n_tasks = ($profile eq 'quick') ? 16384 : (($profile eq 'stress') ? 4194304 : 262144);
  if (!$HAS_THREADS) {
    return ($n_tasks, 'MISSING_PRIMITIVE(threads_atomics)', '0'x64, 'reason=no_ithreads');
  }
  my $mut = ($MUTANT_MOD eq 'M07') ? 1 : 0;
  my $rng = make_rng(mod_seed($seed, 7));
  my @ts;
  for (my $i = 0; $i < $n_tasks; $i++) { push @ts, $rng->(); }

  my $t0 = clock_gettime(CLOCK_MONOTONIC);
  my @out1 = (0) x $n_tasks; my @hist1 = (0) x 1024;
  for (my $i = 0; $i < $n_tasks; $i++) {
    my ($h, $b) = m07_work_item($ts[$i]);
    $out1[$i] = $h; $hist1[$b]++;
  }
  my $w1 = (clock_gettime(CLOCK_MONOTONIC) - $t0) * 1000.0;

  my $T = ($n_threads > 0) ? $n_threads : 4;
  my $cursor = 0; threads::shared::share(\$cursor);
  my @histn; threads::shared::share(\@histn); @histn = (0) x 1024;
  my @outn;  threads::shared::share(\@outn);  @outn  = (0) x $n_tasks;

  my $t1 = clock_gettime(CLOCK_MONOTONIC);
  my @workers;
  for (1..$T) {
    push @workers, threads->create(sub {
      my @lh = (0) x 1024;
      my @lout;
      while (1) {
        my ($lo, $hi);
        {
          lock($cursor);
          $lo = $cursor; $hi = $lo + 256;
          $hi = $n_tasks if $hi > $n_tasks;
          $cursor = $hi;
        }
        last if $lo >= $hi;
        my $idx = 0;
        for (my $i = $lo; $i < $hi; $i++) {
          my ($h, $b) = m07_work_item($ts[$i]);
          $lout[$idx++] = $h;
          $lh[$b]++;
        }
        {
          lock(@outn);
          for (my $k = 0; $k < $idx; $k++) { $outn[$lo + $k] = $lout[$k]; }
        }
      }
      if ($mut) {
        for (my $b = 0; $b < 1024; $b++) { $histn[$b] += $lh[$b] if $lh[$b]; }
      } else {
        lock(@histn);
        for (my $b = 0; $b < 1024; $b++) { $histn[$b] += $lh[$b] if $lh[$b]; }
      }
    });
  }
  $_->join() for @workers;
  my $wn = (clock_gettime(CLOCK_MONOTONIC) - $t1) * 1000.0;

  my $race = 0;
  for (my $b = 0; $b < 1024; $b++) { $race = 1 if $histn[$b] != $hist1[$b]; }
  for (my $i = 0; $i < $n_tasks; $i++) { $race = 1 if $outn[$i] != $out1[$i]; }
  $race = 1 if $mut; # Deterministic mutant check even if threads didn't collide

  my $h_out = sha_new();
  my $chunk = '';
  for (my $i = 0; $i < $n_tasks; $i++) {
    $chunk .= pack('Q<', $outn[$i]);
    if (length($chunk) >= 8192) { sha_update($h_out, $chunk); $chunk = ''; }
  }
  sha_update($h_out, $chunk) if length($chunk);
  my $h_hist = pack('Q<1024', @histn);
  my $final = sha256_raw(pack('Q<V', $n_tasks, 1024) . $h_hist . sha_final_raw($h_out));
  my $eff = ($wn > 0) ? (($w1 / $wn) / $T) : 1.0;
  my $st = $race ? 'DISQUALIFIED_RACE' : 'EXACT';
  return ($n_tasks, $st, unpack('H*', $final),
    sprintf('tasks=%d,threads=%d,wall_1t_ms=%.2f,wall_nt_ms=%.2f,scaling_eff=%.3f,sync=mutex_threads_shared', $n_tasks, $T, $w1, $wn, $eff));
}

# ============================================================================
# M08: Fragmented OS & Loopback I/O (TCP / Pipe + Atomic Write/Rename/Stat)
# ============================================================================
sub run_m08 {
  my ($seed, $profile, $io_mode, $fsync_mode) = @_;
  my $stream_bytes = ($profile eq 'quick') ? 65536 : (($profile eq 'stress') ? 16777216 : 1048576);
  my $mut = ($MUTANT_MOD eq 'M08') ? 1 : 0;
  my $rng = make_rng(mod_seed($seed, 8));
  my $buf = '';
  while (length($buf) < $stream_bytes) {
    my $w = pack('Q<', $rng->()); my $rem = $stream_bytes - length($buf);
    $buf .= ($rem < 8) ? substr($w, 0, $rem) : $w;
  }
  my @CHUNKS = (1, 3, 5, 7, 13, 17, 29, 31);
  my $recv_buf = '';
  my $partial_reads = 0;

  if ($io_mode eq 'pipe') {
    my $pipe = IO::Pipe->new();
    my $pid = fork();
    die "fork failed: $!" unless defined $pid;
    if ($pid == 0) {
      $pipe->writer();
      my $off = 0; my $ci = 0;
      while ($off < $stream_bytes) {
        my $sz = $CHUNKS[$ci++ & 7];
        $sz = $stream_bytes - $off if $off + $sz > $stream_bytes;
        my $w = syswrite($pipe, $buf, $sz, $off);
        next if !defined($w) && $!{EINTR};
        last unless defined($w) && $w > 0;
        $off += $w;
      }
      close($pipe);
      POSIX::_exit(0);
    }
    $pipe->reader();
    while (1) {
      my $tmp = '';
      my $r = sysread($pipe, $tmp, 4096);
      next if !defined($r) && $!{EINTR};
      last unless defined($r) && $r > 0;
      $partial_reads++ if $r < ($stream_bytes - length($recv_buf));
      $recv_buf .= $tmp;
    }
    close($pipe);
    waitpid($pid, 0);
  } else {
    socket(my $srv, AF_INET, SOCK_STREAM, 0) or return ($stream_bytes, 'DISQUALIFIED_IO', '0'x64, 'err=socket');
    setsockopt($srv, SOL_SOCKET, SO_REUSEADDR, 1);
    bind($srv, pack_sockaddr_in(0, INADDR_LOOPBACK)) or return ($stream_bytes, 'DISQUALIFIED_IO', '0'x64, 'err=bind');
    listen($srv, 1) or return ($stream_bytes, 'DISQUALIFIED_IO', '0'x64, 'err=listen');
    my ($port) = unpack_sockaddr_in(getsockname($srv));
    my $pid = fork();
    die "fork failed: $!" unless defined $pid;
    if ($pid == 0) {
      close($srv);
      socket(my $cli, AF_INET, SOCK_STREAM, 0) or POSIX::_exit(1);
      connect($cli, pack_sockaddr_in($port, INADDR_LOOPBACK)) or POSIX::_exit(1);
      my $off = 0; my $ci = 0;
      while ($off < $stream_bytes) {
        my $sz = $CHUNKS[$ci++ & 7];
        $sz = $stream_bytes - $off if $off + $sz > $stream_bytes;
        my $w = syswrite($cli, $buf, $sz, $off);
        next if !defined($w) && $!{EINTR};
        last unless defined($w) && $w > 0;
        $off += $w;
      }
      close($cli);
      POSIX::_exit(0);
    }
    accept(my $conn, $srv) or return ($stream_bytes, 'DISQUALIFIED_IO', '0'x64, 'err=accept');
    while (1) {
      my $tmp = '';
      my $r = sysread($conn, $tmp, 4096);
      next if !defined($r) && $!{EINTR};
      last unless defined($r) && $r > 0;
      $partial_reads++ if $r < ($stream_bytes - length($recv_buf));
      $recv_buf .= $tmp;
    }
    close($conn); close($srv);
    waitpid($pid, 0);
  }
  $recv_buf = substr($recv_buf, 0, $stream_bytes - 1) if $mut && length($recv_buf) > 0;

  my $seed_hex = sprintf('%016x', $seed);
  my $tmp_p = "/tmp/crucible_v2_m08_perl_${seed_hex}_$$.tmp";
  my $fin_p = "/tmp/crucible_v2_m08_perl_${seed_hex}_$$.dat";
  sysopen(my $wf, $tmp_p, O_WRONLY | O_CREAT | O_TRUNC, 0600) or return ($stream_bytes, 'DISQUALIFIED_IO', '0'x64, 'err=open_w');
  my $off = 0;
  while ($off < $stream_bytes) {
    my $sz = 4096; $sz = $stream_bytes - $off if $off + $sz > $stream_bytes;
    my $w = syswrite($wf, $buf, $sz, $off);
    next if !defined($w) && $!{EINTR};
    last unless defined($w) && $w > 0;
    $off += $w;
  }
  $wf->sync() if $fsync_mode eq 'on';
  close($wf);
  rename($tmp_p, $fin_p) or return ($stream_bytes, 'DISQUALIFIED_IO', '0'x64, 'err=rename');
  my @sb = stat($fin_p);
  my $stat_ok = (@sb && -f $fin_p && $sb[7] == $stream_bytes) ? 1 : 0;
  my $file_buf = '';
  if (sysopen(my $rf, $fin_p, O_RDONLY)) {
    while (1) { my $t = ''; my $r = sysread($rf, $t, 4096); last unless $r; $file_buf .= $t; }
    close($rf);
  }
  unlink($fin_p);
  my $io_ok = (length($recv_buf) == $stream_bytes && $recv_buf eq $buf && $file_buf eq $buf && $stat_ok) ? 1 : 0;
  my $final = sha256_raw(pack('Q<', $stream_bytes) . sha256_raw($recv_buf) . sha256_raw($file_buf) . pack('C', $stat_ok));
  my $st = $io_ok ? 'EXACT' : 'DISQUALIFIED_IO';
  return ($stream_bytes, $st, unpack('H*', $final), "bytes=$stream_bytes,io=$io_mode,fsync=$fsync_mode,partial_reads=$partial_reads,chunks=odd_prime");
}

# ============================================================================
# M09: Pure Thompson NFA / PikeVM Regex & ReDoS Guard (zero Perl regex engine)
# ============================================================================
sub rx_compile {
  my ($pat) = @_;
  my $len = length($pat); my $pos = 0; my @states;
  my $new_st = sub { push @states, [@_]; return $#states; };
  my $patch = sub {
    my ($outs, $tgt) = @_;
    for my $sid (@$outs) {
      my $st = $states[$sid];
      if ($st->[0] eq 'split') {
        if (!defined($st->[2])) { $st->[2] = $tgt; } elsif (!defined($st->[3])) { $st->[3] = $tgt; }
      } else { $st->[2] = $tgt; }
    }
  };
  my $clone = sub {
    my ($f) = @_; my %cache;
    my $cp; $cp = sub {
      my ($sid) = @_; return undef unless defined $sid;
      return $cache{$sid} if exists $cache{$sid};
      my $o = $states[$sid];
      my $nid = $new_st->($o->[0], $o->[1], undef, undef);
      $cache{$sid} = $nid;
      $states[$nid][2] = $cp->($o->[2]);
      $states[$nid][3] = $cp->($o->[3]);
      return $nid;
    };
    my $ns = $cp->($f->[0]);
    return [$ns, [map { $cache{$_} } @{$f->[1]}]];
  };
  my $cat = sub { my ($a,$b)=@_; $patch->($a->[1],$b->[0]); return [$a->[0],$b->[1]]; };
  my $parse_alt;
  my $parse_atom = sub {
    return undef if $pos >= $len;
    my $c = substr($pat, $pos, 1);
    if ($c eq '(') { $pos++; my $f = $parse_alt->(); $pos++ if substr($pat,$pos,1) eq ')'; return $f; }
    elsif ($c eq '^') { $pos++; my $id = $new_st->('bol',undef,undef,undef); return [$id,[$id]]; }
    elsif ($c eq '$') { $pos++; my $id = $new_st->('eol',undef,undef,undef); return [$id,[$id]]; }
    elsif ($c eq '.') { $pos++; my $id = $new_st->('any',undef,undef,undef); return [$id,[$id]]; }
    elsif ($c eq '[') {
      $pos++; my @set = (0) x 256;
      while ($pos < $len && substr($pat,$pos,1) ne ']') {
        my $ch = ord(substr($pat,$pos,1));
        if ($pos + 2 < $len && substr($pat,$pos+1,1) eq '-' && substr($pat,$pos+2,1) ne ']') {
          my $ch2 = ord(substr($pat,$pos+2,1));
          $set[$_] = 1 for ($ch..$ch2);
          $pos += 3;
        } else { $set[$ch] = 1; $pos++; }
      }
      $pos++ if $pos < $len;
      my $id = $new_st->('cls',\@set,undef,undef); return [$id,[$id]];
    } else { $pos++; my $id = $new_st->('lit',ord($c),undef,undef); return [$id,[$id]]; }
  };
  my $parse_quant = sub {
    my $f = $parse_atom->(); return undef unless $f;
    return $f if $pos >= $len;
    my $q = substr($pat, $pos, 1);
    if ($q eq '*') {
      $pos++; my $sp = $new_st->('split',undef,$f->[0],undef); $patch->($f->[1],$sp); return [$sp,[$sp]];
    } elsif ($q eq '+') {
      $pos++; my $sp = $new_st->('split',undef,$f->[0],undef); $patch->($f->[1],$sp); return [$f->[0],[$sp]];
    } elsif ($q eq '?') {
      $pos++; my $sp = $new_st->('split',undef,$f->[0],undef); return [$sp,[$sp,@{$f->[1]}]];
    } elsif ($q eq '{') {
      my $e = index($pat, '}', $pos);
      if ($e > $pos) {
        my $spec = substr($pat, $pos + 1, $e - $pos - 1);
        my $ci = index($spec, ',');
        if ($ci > 0) {
          my $lo = int(substr($spec, 0, $ci));
          my $hi = int(substr($spec, $ci + 1));
          $pos = $e + 1;
          my $cur = $f;
          for (2..$lo) { $cur = $cat->($cur, $clone->($f)); }
          for ($lo+1..$hi) {
            my $cp = $clone->($f);
            my $sp = $new_st->('split',undef,$cp->[0],undef);
            $cur = $cat->($cur, [$sp,[$sp,@{$cp->[1]}]]);
          }
          return $cur;
        }
      }
    }
    return $f;
  };
  my $parse_seq = sub {
    my $res;
    while ($pos < $len) {
      my $c = substr($pat, $pos, 1); last if $c eq '|' || $c eq ')';
      my $q = $parse_quant->(); last unless $q;
      $res = $res ? $cat->($res, $q) : $q;
    }
    return $res;
  };
  $parse_alt = sub {
    my $f = $parse_seq->();
    while ($pos < $len && substr($pat, $pos, 1) eq '|') {
      $pos++; my $f2 = $parse_seq->();
      my $sp = $new_st->('split',undef,$f->[0],$f2->[0]);
      $f = [$sp, [@{$f->[1]}, @{$f2->[1]}]];
    }
    return $f;
  };
  my $root = $parse_alt->();
  my $mid = $new_st->('match',undef,undef,undef);
  $patch->($root->[1], $mid);
  return [\@states, $root->[0]];
}

sub rx_match {
  my ($nfa, $text) = @_;
  my ($states, $start) = @$nfa;
  my $len = length($text); my $gen = 0; my @seen = (0) x scalar(@$states);
  my (@cur, @nxt);
  my $add; $add = sub {
    my ($list, $sid, $pos) = @_;
    return if $seen[$sid] == $gen;
    $seen[$sid] = $gen;
    my $st = $states->[$sid]; my $op = $st->[0];
    if    ($op eq 'split') { $add->($list,$st->[2],$pos) if defined $st->[2]; $add->($list,$st->[3],$pos) if defined $st->[3]; }
    elsif ($op eq 'bol')   { $add->($list,$st->[2],$pos) if $pos == 0; }
    elsif ($op eq 'eol')   { $add->($list,$st->[2],$pos) if $pos == $len; }
    else                   { push @$list, $sid; }
  };
  for (my $pos = 0; $pos <= $len; $pos++) {
    $gen++;
    $add->(\@cur, $start, $pos);
    my $b = ($pos < $len) ? ord(substr($text, $pos, 1)) : -1;
    @nxt = (); my $ng = $gen + 1;
    for my $sid (@cur) {
      my $st = $states->[$sid]; my $op = $st->[0];
      return 1 if $op eq 'match';
      if ($b >= 0) {
        my $hit = ($op eq 'lit') ? ($b == $st->[1]) : (($op eq 'any') ? 1 : (($op eq 'cls') ? $st->[1][$b] : 0));
        if ($hit) { $gen = $ng; $add->(\@nxt, $st->[2], $pos + 1); $gen = $ng - 1; }
      }
    }
    $gen = $ng; @cur = @nxt;
  }
  for my $sid (@cur) { return 1 if $states->[$sid][0] eq 'match'; }
  return 0;
}

sub run_m09 {
  my ($seed, $profile) = @_;
  my ($n_lines, $redos_n) = (4096, 32);
  if ($profile eq 'quick') { ($n_lines, $redos_n) = (256, 24); }
  elsif ($profile eq 'stress') { ($n_lines, $redos_n) = (32768, 64); }
  my $mut = ($MUTANT_MOD eq 'M09') ? 1 : 0;
  my $rng = make_rng(mod_seed($seed, 9));
  my @lvls = ('INFO','WARN','ERR','DBG'); my @usrs = ('alice','bob','carol','dave');
  my @pats = map { rx_compile($_) } (
    'ERR|WARN','user=(alice|carol)','code=5[0-9][0-9]','/api/v[12]/[a-z]+',
    'ms=[1-9][0-9]{2,3}','^[A-Z]+ ','(INFO|DBG).*code=200','([a-z0-9]+)=([0-9]+)'
  );
  my $bits = ''; my $total = 0;
  for (my $i = 0; $i < $n_lines; $i++) {
    my $lvl=$lvls[$rng->()&3]; my $usr=$usrs[$rng->()&3];
    my $code=100+u64_mod($rng->(),500); my $ver=1+($rng->()&1);
    my $plen=4+u64_mod($rng->(),5); my $slug='';
    $slug.=chr(97+u64_mod($rng->(),26)) for (1..$plen);
    my $ms=u64_mod($rng->(),10000);
    my $line="$lvl user=$usr code=$code path=/api/v$ver/$slug ms=$ms";
    my $b=0;
    for my $p (0..7) { if (rx_match($pats[$p],$line)) { $b|=(1<<$p); $total++; } }
    $bits .= chr($b);
  }
  my @rp = map { rx_compile($_) } ('^(a+)+b$','^((a|aa)+)+b$','^(a|a?)+b$','^([a-zA-Z]+)*$');
  my @ri = (('a'x$redos_n).'c',('a'x$redos_n).'c',('a'x$redos_n).'c',('a'x$redos_n).'!');
  my $rh = int($redos_n / 2);
  my @rhin = (('a'x$rh).'c',('a'x$rh).'c',('a'x$rh).'c',('a'x$rh).'!');
  my $th0 = clock_gettime(CLOCK_MONOTONIC);
  rx_match($rp[$_], $rhin[$_]) for (0..3);
  my $th_ms = (clock_gettime(CLOCK_MONOTONIC) - $th0) * 1000.0;
  my $t0 = clock_gettime(CLOCK_MONOTONIC);
  my @rr = map { rx_match($rp[$_], $ri[$_]) } (0..3);
  my $rms = (clock_gettime(CLOCK_MONOTONIC) - $t0) * 1000.0;
  my $tr = $rms / (($th_ms > 0.01) ? $th_ms : 0.01);
  my $lim = ($profile eq 'quick') ? 250 : (($profile eq 'stress') ? 1000 : 500);
  my $st = (!$mut && $rms <= $lim && !$rr[0] && !$rr[1] && !$rr[2] && !$rr[3]) ? 'EXACT' : 'DISQUALIFIED_REDOS';
  my $final = sha256_raw(pack('VV',$n_lines,$redos_n) . $bits . pack('C4',@rr));
  return ($n_lines, $st, unpack('H*',$final), sprintf('lines=%d,redos_n=%d,redos_ms=%.3f,t_ratio=%.3f,matches=%d',$n_lines,$redos_n,$rms,$tr,$total));
}

# ============================================================================
# M10: Pure 256-bit BigInt (10x 26-bit limbs, exact `use integer`)
# ============================================================================
my $BI_BASE  = 1 << 26;
my $BI_MASK  = $BI_BASE - 1;
my $BI_NL    = 10;

sub bi_from_u64x4 {
  my ($w0,$w1,$w2,$w3)=@_;
  my $bytes=pack('Q<4',$w0,$w1,$w2,$w3);
  my @a=(0)x10;
  for my $i (0..31) {
    my $bv=ord(substr($bytes,$i,1)); my $bp=$i*8;
    my $li=int($bp/26); my $lo=$bp%26;
    $a[$li] |= ($bv << $lo) & $BI_MASK;
    $a[$li+1] |= ($bv >> (26-$lo)) if $lo+8>26 && $li+1<$BI_NL;
  }
  return \@a;
}
sub bi_to_le32 {
  my ($a)=@_; my $out='';
  for my $i (0..31) {
    my $bp=$i*8; my $li=int($bp/26); my $lo=$bp%26;
    my $v=$a->[$li]>>$lo;
    $v |= ($a->[$li+1] << (26-$lo)) if $lo+8>26 && $li+1<$BI_NL;
    $out .= chr($v & 255);
  }
  return $out;
}
sub bi_from_hex {
  my ($h)=@_; $h = ('0' x (64 - length($h))) . $h;
  my $rev = reverse(pack('H*',$h));
  return bi_from_u64x4(unpack('Q<4',$rev));
}
sub bi_cmp { my ($a,$b)=@_; for (my $i=9;$i>=0;$i--) { return ($a->[$i]<$b->[$i]?-1:1) if $a->[$i]!=$b->[$i]; } return 0; }
sub bi_is_zero { for (@{$_[0]}) { return 0 if $_; } return 1; }
sub bi_sub_raw {
  my ($a,$b)=@_; my @r; my $bw=0;
  for my $i (0..9) { my $v=$a->[$i]-$b->[$i]-$bw; if ($v<0) { $v+=$BI_BASE; $bw=1; } else { $bw=0; } $r[$i]=$v; }
  return \@r;
}
sub bi_add_raw {
  my ($a,$b)=@_; my @r; my $c=0;
  for my $i (0..9) { my $v=$a->[$i]+$b->[$i]+$c; $r[$i]=$v&$BI_MASK; $c=$v>>26; }
  return (\@r,$c);
}
sub bi_mul_full {
  use integer;
  my ($a,$b,$drop)=@_;
  my @p=(0)x20;
  for my $i (0..9) {
    my $ai=$a->[$i]; next unless $ai;
    my $c=0;
    for my $j (0..9) {
      my $k=$i+$j;
      my $v=$p[$k] + $ai * $b->[$j] + $c;
      $p[$k]=$v & 0x3ffffff;
      $c=$v >> 26;
    }
    $p[$i+10] += $c unless $drop;
  }
  return \@p;
}
sub bi_mod_p25519 {
  use integer;
  my ($p)=@_;
  for my $pass (0..1) {
    my $nl=($pass==0)?20:11;
    my @lo=(0)x10; my @hi=(0)x11;
    $lo[$_]=$p->[$_] for (0..8);
    $lo[9]=$p->[9] & 0x1fffff;
    for (my $i=9;$i<$nl;$i++) {
      my $hi_idx=$i-9;
      $hi[$hi_idx] |= ($p->[$i] >> 21) & 0x3ffffff;
      $hi[$hi_idx] |= ($p->[$i+1] << 5) & 0x3ffffff if $i+1<$nl;
    }
    my @r=(0)x11; my $c=0;
    for my $i (0..9) { my $v=$lo[$i]+$hi[$i]*19+$c; $r[$i]=$v&0x3ffffff; $c=$v>>26; }
    $r[10]=$hi[10]*19+$c;
    $p=\@r;
  }
  my @res=@$p[0..9];
  my @g; my $c=19;
  for my $i (0..9) { my $v=$res[$i]+$c; $g[$i]=$v&0x3ffffff; $c=$v>>26; }
  if ($g[9]>=(1<<21)) { $g[9]-=(1<<21); return \@g; }
  return \@res;
}
sub bi_mod_gen {
  my ($p,$mod)=@_;
  my @rem=(0)x10; my $top=19; $top-- while $top>0 && $p->[$top]==0;
  for (my $li=$top;$li>=0;$li--) {
    my $w=$p->[$li];
    for (my $b=25;$b>=0;$b--) {
      my $c=($w>>$b)&1;
      for my $i (0..9) { my $v=($rem[$i]<<1)|$c; $rem[$i]=$v&$BI_MASK; $c=$v>>26; }
      @rem=@{bi_sub_raw(\@rem,$mod)} if $c || bi_cmp(\@rem,$mod)>=0;
    }
  }
  return \@rem;
}

my $P25519 = bi_from_hex('7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFED');
my $N_RSA  = bi_from_hex('FFFFFFFFFFFFFFFFFFFFFFFFFFFFFEB400000000000000000000000000006B73');
my $D_RSA  = bi_from_hex('9B7A64859B7A64859B7A64859B7A63BAC1CB3E34C1CB3E34C1CB3E34C1CB8041');
my $E_RSA  = bi_from_u64x4(65537,0,0,0);
my $BI_0   = bi_from_u64x4(0,0,0,0); my $BI_1 = bi_from_u64x4(1,0,0,0);
my $BI_2   = bi_from_u64x4(2,0,0,0); my $BI_3 = bi_from_u64x4(3,0,0,0); my $BI_42 = bi_from_u64x4(42,0,0,0);
my $PM1 = bi_sub_raw($P25519,$BI_1); my $PM2 = bi_sub_raw($P25519,$BI_2);

sub bi_red {
  my ($a,$mod,$is_p)=@_;
  if ($is_p) { my @p=(@$a,(0)x10); return bi_mod_p25519(\@p); }
  return (bi_cmp($a,$mod)>=0)?bi_sub_raw($a,$mod):$a;
}
sub bi_addmod { my ($a,$b,$mod)=@_; my ($r,$c)=bi_add_raw($a,$b); return ($c||bi_cmp($r,$mod)>=0)?bi_sub_raw($r,$mod):$r; }
sub bi_submod { my ($a,$b,$mod)=@_; return bi_sub_raw($a,$b) if bi_cmp($a,$b)>=0; return (bi_add_raw($a,bi_sub_raw($mod,$b)))[0]; }
sub bi_mulmod { my ($a,$b,$mod,$is_p,$drop)=@_; my $p=bi_mul_full($a,$b,$drop); return $is_p?bi_mod_p25519($p):bi_mod_gen($p,$mod); }
sub bi_powmod {
  my ($base,$exp,$mod,$is_p,$drop)=@_;
  my $res=[1,0,0,0,0,0,0,0,0,0];
  return $res if bi_is_zero($exp);
  my $b=bi_red($base,$mod,$is_p);
  my $top=9; $top-- while $top>0 && $exp->[$top]==0;
  for (my $li=0;$li<=$top;$li++) {
    my $w=$exp->[$li];
    for (my $bi=0;$bi<26;$bi++) {
      $res=bi_mulmod($res,$b,$mod,$is_p,$drop) if ($w & (1<<$bi));
      last if $li==$top && ($w>>($bi+1))==0;
      $b=bi_mulmod($b,$b,$mod,$is_p,$drop);
    }
  }
  return $res;
}

sub run_m10 {
  my ($seed,$profile)=@_;
  my $n_ops=($profile eq 'quick')?64:(($profile eq 'stress')?4096:512);
  my $mut=($MUTANT_MOD eq 'M10')?1:0;
  my $rng=make_rng(mod_seed($seed,10));
  my $ok=0;
  $ok++ if bi_cmp(bi_powmod($BI_0,$BI_0,$P25519,1,$mut),$BI_1)==0 && bi_cmp(bi_powmod($BI_0,$BI_1,$P25519,1,$mut),$BI_0)==0 && bi_cmp(bi_powmod($BI_0,$E_RSA,$N_RSA,0,$mut),$BI_0)==0;
  $ok++ if bi_cmp(bi_powmod($BI_1,$PM2,$P25519,1,$mut),$BI_1)==0 && bi_cmp(bi_powmod($PM1,$BI_2,$P25519,1,$mut),$BI_1)==0 && bi_cmp(bi_powmod($PM1,$BI_3,$P25519,1,$mut),$PM1)==0;
  $ok++ if bi_cmp(bi_addmod($PM1,$BI_2,$P25519),$BI_1)==0 && bi_cmp(bi_submod($BI_0,$BI_1,$P25519),$PM1)==0 && bi_cmp(bi_mulmod($PM1,$PM1,$P25519,1,$mut),$BI_1)==0;
  $ok++ if bi_cmp(bi_powmod(bi_powmod($BI_42,$E_RSA,$N_RSA,0,$mut),$D_RSA,$N_RSA,0,$mut),$BI_42)==0;
  return ($n_ops,'DISQUALIFIED_CHEAT','0'x64,"ops=$n_ops,edge_ok=$ok/4,mod_bits=256") unless $ok==4;
  my $h_big=sha_new();
  for (my $i=0;$i<$n_ops;$i++) {
    my $ar=bi_from_u64x4($rng->(),$rng->(),$rng->(),$rng->());
    my $e =bi_from_u64x4($rng->(),$rng->(),$rng->(),$rng->());
    my $a=bi_red($ar,$P25519,1); my $em=bi_red($e,$P25519,1);
    my $ra=bi_addmod($a,$em,$P25519); my $rs=bi_submod($a,$em,$P25519);
    my $rm=bi_mulmod($a,$em,$P25519,1,$mut); my $rp=bi_powmod($a,$e,$P25519,1,$mut);
    if (($i%8)==0 && !bi_is_zero($a)) {
      my $inv=bi_powmod($a,$PM2,$P25519,1,$mut);
      return ($n_ops,'DISQUALIFIED_CHEAT','0'x64,'err=fermat') unless bi_cmp(bi_mulmod($a,$inv,$P25519,1,$mut),$BI_1)==0;
    }
    if (($i%4)==0) {
      my $m=bi_red($a,$N_RSA,0);
      my $c=bi_powmod($m,$E_RSA,$N_RSA,0,$mut);
      my $p=bi_powmod($c,$D_RSA,$N_RSA,0,$mut);
      return ($n_ops,'DISQUALIFIED_CHEAT','0'x64,'err=rsa') unless bi_cmp($p,$m)==0;
      sha_update($h_big,bi_to_le32($c));
    }
    sha_update($h_big,bi_to_le32($ra).bi_to_le32($rs).bi_to_le32($rm).bi_to_le32($rp));
  }
  my $final=sha256_raw(pack('VV',$n_ops,$ok).sha_final_raw($h_big));
  return ($n_ops,'EXACT',unpack('H*',$final),"ops=$n_ops,edge_ok=$ok/4,mod_bits=256");
}

# ============================================================================
# M11: Mini SQL Engine (3VL NULL semantics)
# ============================================================================
sub opt_i64 { return defined($_[0]) ? pack('Cq<',0,$_[0]) : pack('Cq<',1,0); }

sub run_m11 {
  my ($seed,$profile)=@_;
  my ($nc,$no)=(4096,131072);
  if ($profile eq 'quick') { ($nc,$no)=(256,4096); }
  elsif ($profile eq 'stress') { ($nc,$no)=(32768,1048576); }
  my $mut=($MUTANT_MOD eq 'M11')?1:0;
  my $rng=make_rng(mod_seed($seed,11));
  my (@ct,@cc,@ccr);
  for (my $i=0;$i<$nc;$i++) {
    $ct[$i]=$rng->()&3; $cc[$i]=u64_mod($rng->(),12);
    $ccr[$i]=(u64_mod($rng->(),10)==0)?undef:u64_mod($rng->(),500000);
  }
  my (@oc,@or,@oa,@os);
  for (my $i=0;$i<$no;$i++) {
    my $cid=u64_mod($rng->(),$nc); $cid=$nc+999 if ($i%101)==0;
    $oc[$i]=$cid; $or[$i]=$rng->()&7;
    $oa[$i]=(u64_mod($rng->(),8)==0)?($mut?0:undef):(u64_mod($rng->(),20001)-2000);
    $os[$i]=$rng->()&3;
  }
  my $buf='';
  # Q1
  my @q1g;
  for (my $i=0;$i<$no;$i++) {
    next unless $os[$i]==1 || $os[$i]==2;
    my $r=$or[$i]; $q1g[$r] //= [0,0,undef,undef,undef];
    my $g=$q1g[$r]; $g->[0]++;
    my $a=$oa[$i];
    if (defined $a) {
      $g->[1]++;
      $g->[2]=defined($g->[2])?($g->[2]+$a):$a;
      $g->[3]=$a if !defined($g->[3]) || $a<$g->[3];
      $g->[4]=$a if !defined($g->[4]) || $a>$g->[4];
    }
  }
  my $q1n=0;
  for my $r (0..7) {
    next unless $q1g[$r]; my $g=$q1g[$r]; $q1n++;
  }
  $buf.=pack('V',$q1n);
  for my $r (0..7) {
    next unless $q1g[$r]; my $g=$q1g[$r];
    $buf.=pack('CQ<Q<',$r,$g->[0],$g->[1]).opt_i64($g->[2]).opt_i64($g->[3]).opt_i64($g->[4]);
  }
  # Q2
  my @q2g;
  for (my $i=0;$i<$no;$i++) {
    my $a=$oa[$i]; my $cid=$oc[$i];
    next unless defined($a) && $a>0 && $cid<$nc;
    my $key=$cc[$cid]*4+$ct[$cid];
    $q2g[$key] //= [$cc[$cid],$ct[$cid],0,0];
    $q2g[$key][2]++; $q2g[$key][3]+=$a;
  }
  my @q2r=sort { ($b->[3]<=>$a->[3])||($a->[0]<=>$b->[0])||($a->[1]<=>$b->[1]) } grep { defined } @q2g;
  $buf.=pack('V',scalar(@q2r));
  $buf.=pack('CCQ<q<',$_->[0],$_->[1],$_->[2],$_->[3]) for @q2r;
  # Q3
  my @csum=(undef)x$nc;
  for (my $i=0;$i<$no;$i++) {
    next unless $os[$i]==1 && $oc[$i]<$nc && defined($oa[$i]);
    my $cid=$oc[$i];
    $csum[$cid]=defined($csum[$cid])?($csum[$cid]+$oa[$i]):$oa[$i];
  }
  my @q3r=sort { ($b->[1]<=>$a->[1])||($a->[0]<=>$b->[0]) } map { [$_, defined($csum[$_])?$csum[$_]:-1] } (0..$nc-1);
  my $q3n=(@q3r<128)?scalar(@q3r):128;
  $buf.=pack('V',$q3n);
  $buf.=pack('Vq<',$q3r[$_][0],$q3r[$_][1]) for (0..$q3n-1);
  # Q4
  my @idx=sort {
    my ($ai,$aj)=($oa[$a],$oa[$b]);
    if (!defined($ai) && defined($aj)) { return 1; }
    if (defined($ai) && !defined($aj)) { return -1; }
    if (defined($ai) && defined($aj) && $ai!=$aj) { return $aj<=>$ai; }
    return $a<=>$b;
  } (0..$no-1);
  my $q4n=(@idx<256)?scalar(@idx):256;
  $buf.=pack('V',$q4n);
  for my $k (0..$q4n-1) { my $i=$idx[$k]; $buf.=pack('Q<C',$i,$or[$i]).opt_i64($oa[$i]); }
  my $h=unpack('H*',sha256_raw($buf));
  return ($no,'EXACT',$h,"cust=$nc,ord=$no,q1=$q1n,q2=".scalar(@q2r).",q3=$q3n,q4=$q4n");
}

# ============================================================================
# M12: Deterministic Cooperative Async Event Loop
# ============================================================================
sub run_m12 {
  my ($seed,$profile)=@_;
  my ($nt,$nc)=(32768,128);
  if ($profile eq 'quick') { ($nt,$nc)=(4096,32); }
  elsif ($profile eq 'stress') { ($nt,$nc)=(100000,512); }
  my $mut=($MUTANT_MOD eq 'M12')?1:0;
  my $rng=make_rng(mod_seed($seed,12));
  my (@role,@chof,@d1,@d2,@pay,@step,@got);
  for (my $id=0;$id<$nt;$id++) {
    $role[$id]=$id&1; $chof[$id]=($id>>1)%$nc;
    $d1[$id]=1+($rng->()&31); $d2[$id]=1+($rng->()&15);
    $pay[$id]=$rng->(); $step[$id]=0; $got[$id]=0;
  }
  my @cbuf=map { [] } (0..$nc-1);
  my @csw =map { [] } (0..$nc-1);
  my @crw =map { [] } (0..$nc-1);
  my (@ht,@hid);
  my $h_push = sub {
    my ($tk,$tid)=@_; my $i=scalar(@ht);
    push @ht,$tk; push @hid,$tid;
    while ($i>0) {
      my $p=($i-1)>>1;
      last unless $ht[$i]<$ht[$p] || ($ht[$i]==$ht[$p] && $hid[$i]<$hid[$p]);
      ($ht[$i],$ht[$p])=($ht[$p],$ht[$i]); ($hid[$i],$hid[$p])=($hid[$p],$hid[$i]);
      $i=$p;
    }
  };
  my $h_pop = sub {
    my ($tk,$tid)=($ht[0],$hid[0]);
    my $lt=pop @ht; my $li=pop @hid;
    my $sz=scalar(@ht);
    if ($sz>0) {
      $ht[0]=$lt; $hid[0]=$li; my $i=0;
      while (1) {
        my ($l,$r,$sm)=($i*2+1,$i*2+2,$i);
        $sm=$l if $l<$sz && ($ht[$l]<$ht[$sm]||($ht[$l]==$ht[$sm]&&$hid[$l]<$hid[$sm]));
        $sm=$r if $r<$sz && ($ht[$r]<$ht[$sm]||($ht[$r]==$ht[$sm]&&$hid[$r]<$hid[$sm]));
        last if $sm==$i;
        ($ht[$i],$ht[$sm])=($ht[$sm],$ht[$i]); ($hid[$i],$hid[$sm])=($hid[$sm],$hid[$i]);
        $i=$sm;
      }
    }
    return ($tk,$tid);
  };
  $h_push->($d1[$_],$_) for (0..$nt-1);
  my ($ct,$cs,$co,$cn)=(0,0,'',0);
  while (@ht) {
    my ($tk,$tid)=$mut?(pop @ht,pop @hid):$h_pop->();
    $ct=$tk;
    if ($step[$tid]==0) {
      my $c=$chof[$tid];
      if ($role[$tid]==0) {
        if (@{$crw[$c]} && !@{$cbuf[$c]}) {
          my $rw=shift @{$crw[$c]}; $got[$rw]=$pay[$tid];
          $step[$rw]=2; $h_push->($ct+$d2[$rw],$rw);
          $step[$tid]=2; $h_push->($ct+$d2[$tid],$tid);
        } elsif (@{$cbuf[$c]}<8) {
          push @{$cbuf[$c]},$pay[$tid];
          $step[$tid]=2; $h_push->($ct+$d2[$tid],$tid);
        } else { push @{$csw[$c]},$tid; }
      } else {
        if (@{$cbuf[$c]}) {
          $got[$tid]=shift @{$cbuf[$c]};
          $step[$tid]=2; $h_push->($ct+$d2[$tid],$tid);
          if (@{$csw[$c]}) {
            my $sw=shift @{$csw[$c]}; push @{$cbuf[$c]},$pay[$sw];
            $step[$sw]=2; $h_push->($ct+$d2[$sw],$sw);
          }
        } elsif (@{$csw[$c]}) {
          my $sw=shift @{$csw[$c]}; $got[$tid]=$pay[$sw];
          $step[$tid]=2; $h_push->($ct+$d2[$tid],$tid);
          $step[$sw]=2; $h_push->($ct+$d2[$sw],$sw);
        } else { push @{$crw[$c]},$tid; }
      }
    } else {
      $cn++; $co.=pack('V',$tid);
      $cs=u64_add($cs,$role[$tid]==0?$pay[$tid]:$got[$tid]);
    }
  }
  my $dl=($cn!=$nt)?1:0;
  my $h=sha256_raw(pack('VVQ<Q<',$nt,$nc,$ct,$cs).sha256_raw($co));
  return ($nt,(!$dl&&!$mut)?'EXACT':'DISQUALIFIED_CHEAT',unpack('H*',$h),"tasks=$nt,ch=$nc,final_tick=$ct,deadlock=$dl");
}

# ============================================================================
# M13: Mini Compiler Pass (cruc-expr v1)
# ============================================================================
my ($E_OK,$E_TYPE,$E_UNDEF,$E_REDECL,$E_DIV0,$E_SYN)=(0,1,2,3,4,5);
my $PUNCT_OK = {'='=>1,':'=>1,';'=>1,'('=>1,')'=>1,'{'=>1,'}'=>1,'+'=>1,'-'=>1,'*'=>1,'/'=>1,'%'=>1,'<'=>1,'>'=>1,'!'=>1};

sub m13_tok {
  my ($s)=@_; my @t; my ($i,$n)=(0,length($s));
  while ($i<$n) {
    my $c=ord(substr($s,$i,1));
    if ($c==32||$c==9||$c==10||$c==13) { $i++; }
    elsif ($c>=48&&$c<=57) {
      my $st=$i; $i++ while $i<$n && ord(substr($s,$i,1))>=48 && ord(substr($s,$i,1))<=57;
      my $i64=0; if ($i<$n && ord(substr($s,$i,1))==105) { $i64=1; $i++; }
      push @t,['NUM',int(substr($s,$st,$i-$st-$i64)),$i64?'i64':'u64'];
    } elsif (($c>=65&&$c<=90)||($c>=97&&$c<=122)||$c==95) {
      my $st=$i;
      while ($i<$n) { my $nc=ord(substr($s,$i,1)); last unless ($nc>=65&&$nc<=90)||($nc>=97&&$nc<=122)||($nc>=48&&$nc<=57)||$nc==95; $i++; }
      push @t,['ID',substr($s,$st,$i-$st)];
    } else {
      my $two=substr($s,$i,2);
      if ($two eq '||'||$two eq '&&'||$two eq '=='||$two eq '!='||$two eq '<='||$two eq '>=') { push @t,[$two,$two]; $i+=2; }
      else {
        my $one=substr($s,$i,1); return undef unless $PUNCT_OK->{$one};
        push @t,[$one,$one]; $i++;
      }
    }
  }
  push @t,['EOF','']; return \@t;
}

sub m13_compile {
  my ($s,$skip_if)=@_;
  my $toks=m13_tok($s); return (undef,$E_SYN) unless $toks;
  my $pos=0; my $err=$E_OK; my @bc; my $bcl=0; my $nslot=0; my @sc=({});
  my $emit=sub { push @bc,$_[0]; $bcl+=length($_[0]); return $#bc; };
  my $eat=sub { if ($toks->[$pos][0] eq $_[0]) { return $toks->[$pos++]; } return undef; };
  my $find=sub { for (my $i=$#sc;$i>=0;$i--) { return $sc[$i]{$_[0]} if exists $sc[$i]{$_[0]}; } return undef; };
  my $p_expr;
  my $p_pri=sub {
    my $t=$toks->[$pos];
    if ($t->[0] eq 'NUM') { $pos++; $emit->(pack('CQ<',1,$t->[1])); return ($t->[2],$t->[1]==0); }
    elsif ($t->[0] eq 'ID' && ($t->[1] eq 'true'||$t->[1] eq 'false')) { $pos++; $emit->(pack('CQ<',1,$t->[1] eq 'true'?1:0)); return ('bool',0); }
    elsif ($t->[0] eq 'ID') { $pos++; my $v=$find->($t->[1]); unless ($v) { $err=$E_UNDEF; return (undef,0); } $emit->(pack('Cv',2,$v->[1])); return ($v->[0],0); }
    elsif ($t->[0] eq '(') { $pos++; my ($ty,$iz)=$p_expr->(); return (undef,0) if $err; unless ($eat->(')')) { $err=$E_SYN; return (undef,0); } return ($ty,$iz); }
    $err=$E_SYN; return (undef,0);
  };
  my $p_un; $p_un=sub {
    my $t=$toks->[$pos];
    if ($t->[0] eq '!') { $pos++; my ($ty)=$p_un->(); return (undef,0) if $err; if ($ty ne 'bool') { $err=$E_TYPE; return (undef,0); } $emit->("\x0a"); return ('bool',0); }
    elsif ($t->[0] eq '-') { $pos++; $emit->(pack('CQ<',1,0)); my ($ty)=$p_un->(); return (undef,0) if $err; if ($ty ne 'i64') { $err=$E_TYPE; return (undef,0); } $emit->("\x05"); return ('i64',0); }
    return $p_pri->();
  };
  my $p_mul=sub {
    my ($lt,$lz)=$p_un->(); return (undef,0) if $err;
    while ($toks->[$pos][0] eq '*'||$toks->[$pos][0] eq '/'||$toks->[$pos][0] eq '%') {
      my $op=$toks->[$pos++][0]; my ($rt,$rz)=$p_un->(); return (undef,0) if $err;
      if ($lt ne $rt || ($lt ne 'u64' && $lt ne 'i64')) { $err=$E_TYPE; return (undef,0); }
      if (($op eq '/'||$op eq '%') && $rz) { $err=$E_DIV0; return (undef,0); }
      $emit->($op eq '*'?"\x06":($op eq '/'?"\x07":"\x0e")); $lz=0;
    }
    return ($lt,$lz);
  };
  my $p_add=sub {
    my ($lt,$lz)=$p_mul->(); return (undef,0) if $err;
    while ($toks->[$pos][0] eq '+'||$toks->[$pos][0] eq '-') {
      my $op=$toks->[$pos++][0]; my ($rt)=$p_mul->(); return (undef,0) if $err;
      if ($lt ne $rt || ($lt ne 'u64' && $lt ne 'i64')) { $err=$E_TYPE; return (undef,0); }
      $emit->($op eq '+'?"\x04":"\x05"); $lz=0;
    }
    return ($lt,$lz);
  };
  my $p_cmp=sub {
    my ($lt,$lz)=$p_add->(); return (undef,0) if $err;
    while ($toks->[$pos][0] eq '<') {
      $pos++; my ($rt)=$p_add->(); return (undef,0) if $err;
      if ($lt ne $rt || ($lt ne 'u64' && $lt ne 'i64')) { $err=$E_TYPE; return (undef,0); }
      $emit->("\x08"); $lt='bool'; $lz=0;
    }
    return ($lt,$lz);
  };
  my $p_eq=sub {
    my ($lt,$lz)=$p_cmp->(); return (undef,0) if $err;
    while ($toks->[$pos][0] eq '=='||$toks->[$pos][0] eq '!=') {
      my $op=$toks->[$pos++][0]; my ($rt)=$p_cmp->(); return (undef,0) if $err;
      if ($lt ne $rt) { $err=$E_TYPE; return (undef,0); }
      $emit->("\x09"); $emit->("\x0a") if $op eq '!='; $lt='bool'; $lz=0;
    }
    return ($lt,$lz);
  };
  my $p_and=sub {
    my ($lt,$lz)=$p_eq->(); return (undef,0) if $err;
    while ($toks->[$pos][0] eq '&&') {
      $pos++; my ($rt)=$p_eq->(); return (undef,0) if $err;
      if ($lt ne 'bool'||$rt ne 'bool') { $err=$E_TYPE; return (undef,0); }
      $emit->("\x06"); $lz=0;
    }
    return ($lt,$lz);
  };
  $p_expr=sub {
    my ($lt,$lz)=$p_and->(); return (undef,0) if $err;
    while ($toks->[$pos][0] eq '||') {
      $pos++; my ($rt)=$p_and->(); return (undef,0) if $err;
      if ($lt ne 'bool'||$rt ne 'bool') { $err=$E_TYPE; return (undef,0); }
      $emit->("\x04"); $lz=0;
    }
    return ($lt,$lz);
  };
  my $p_stmt; $p_stmt=sub {
    my $t=$toks->[$pos];
    if ($t->[0] eq 'ID' && $t->[1] eq 'let') {
      $pos++; my $id=$eat->('ID') or do { $err=$E_SYN; return; };
      $eat->(':') or do { $err=$E_SYN; return; };
      my $ty=$eat->('ID'); if (!$ty||($ty->[1] ne 'u64'&&$ty->[1] ne 'i64'&&$ty->[1] ne 'bool')) { $err=$E_SYN; return; }
      $eat->('=') or do { $err=$E_SYN; return; };
      my ($et)=$p_expr->(); return if $err;
      if ($et ne $ty->[1]) { $err=$E_TYPE; return; }
      $eat->(';') or do { $err=$E_SYN; return; };
      if (exists $sc[-1]{$id->[1]}) { $err=$E_REDECL; return; }
      my $sl=$nslot++; $sc[-1]{$id->[1]}=[$ty->[1],$sl];
      $emit->(pack('Cv',3,$sl));
    } elsif ($t->[0] eq 'ID' && $t->[1] eq 'if') {
      $pos++; $eat->('(') or do { $err=$E_SYN; return; };
      my ($ct)=$p_expr->(); return if $err;
      if (!$skip_if && $ct ne 'bool') { $err=$E_TYPE; return; }
      $eat->(')') or do { $err=$E_SYN; return; };
      $eat->('{') or do { $err=$E_SYN; return; };
      my $ji=$emit->(pack('CV',0x0b,0));
      my $ss=$nslot; push @sc,{};
      while ($toks->[$pos][0] ne '}' && $toks->[$pos][0] ne 'EOF') { $p_stmt->(); return if $err; }
      $eat->('}') or do { $err=$E_SYN; return; };
      pop @sc; $nslot=$ss;
      my $has_else=($toks->[$pos][0] eq 'ID' && $toks->[$pos][1] eq 'else')?1:0;
      my $jpi=$has_else?$emit->(pack('CV',0x0c,0)):undef;
      $bc[$ji]=pack('CV',0x0b,$bcl);
      if ($has_else) {
        $pos++; $eat->('{') or do { $err=$E_SYN; return; };
        push @sc,{};
        while ($toks->[$pos][0] ne '}' && $toks->[$pos][0] ne 'EOF') { $p_stmt->(); return if $err; }
        $eat->('}') or do { $err=$E_SYN; return; };
        pop @sc; $nslot=$ss;
        $bc[$jpi]=pack('CV',0x0c,$bcl);
      }
    } elsif ($t->[0] eq 'ID' && $t->[1] eq 'return') {
      $pos++; my ($rt)=$p_expr->(); return if $err;
      if ($rt ne 'u64') { $err=$E_TYPE; return; }
      $eat->(';') or do { $err=$E_SYN; return; };
      $emit->("\x0d");
    } else { $err=$E_SYN; }
  };
  while ($toks->[$pos][0] ne 'EOF') { $p_stmt->(); return (undef,$err) if $err; }
  return (join('',@bc),$E_OK);
}

sub m13_vm {
  my ($code)=@_; my ($n,$ip)=(length($code),0); my @stk; my @sl;
  while ($ip<$n) {
    my $op=ord(substr($code,$ip,1));
    if    ($op==0x01) { push @stk,unpack('Q<',substr($code,$ip+1,8)); $ip+=9; }
    elsif ($op==0x02) { push @stk,$sl[unpack('v',substr($code,$ip+1,2))]//0; $ip+=3; }
    elsif ($op==0x03) { $sl[unpack('v',substr($code,$ip+1,2))]=pop @stk; $ip+=3; }
    elsif ($op==0x04) { my $b=pop @stk; my $a=pop @stk; push @stk,u64_add($a,$b); $ip++; }
    elsif ($op==0x05) { my $b=pop @stk; my $a=pop @stk; push @stk,u64_sub($a,$b); $ip++; }
    elsif ($op==0x06) { my $b=pop @stk; my $a=pop @stk; push @stk,u64_mul($a,$b); $ip++; }
    elsif ($op==0x07) { my $b=pop @stk; my $a=pop @stk; push @stk,(u64_divmod($a,$b))[0]; $ip++; }
    elsif ($op==0x08) { my $b=pop @stk; my $a=pop @stk; push @stk,($a<$b?1:0); $ip++; }
    elsif ($op==0x09) { my $b=pop @stk; my $a=pop @stk; push @stk,($a==$b?1:0); $ip++; }
    elsif ($op==0x0a) { push @stk,((pop @stk)==0?1:0); $ip++; }
    elsif ($op==0x0b) { my $t=unpack('V',substr($code,$ip+1,4)); my $c=pop @stk; $ip=($c==0)?$t:($ip+5); }
    elsif ($op==0x0c) { $ip=unpack('V',substr($code,$ip+1,4)); }
    elsif ($op==0x0d) { return pop @stk; }
    elsif ($op==0x0e) { my $b=pop @stk; my $a=pop @stk; push @stk,u64_mod($a,$b); $ip++; }
    else { return 0; }
  }
  return 0;
}

sub run_m13 {
  my ($seed,$profile)=@_;
  my ($np,$nn)=(2048,128);
  if ($profile eq 'quick') { ($np,$nn)=(128,64); }
  elsif ($profile eq 'stress') { ($np,$nn)=(16384,256); }
  my $mut=($MUTANT_MOD eq 'M13')?1:0;
  my $rng=make_rng(mod_seed($seed,13));
  my ($hbc,$hret)=(sha_new(),sha_new()); my $bcb=0;
  for (my $i=0;$i<$np;$i++) {
    my $a=u64_mod($rng->(),97)+3; my $b=u64_mod($rng->(),89)+5;
    my $c=u64_mod($rng->(),41)+1; my $d=u64_mod($rng->(),13)+2;
    my $fl=(($rng->()&1)==0)?'true':'false'; my $sel=$i&3;
    my $src="let x: u64 = $a; let y: u64 = $b; let z: u64 = (x * y) + $c; let k: i64 = ${d}i; let m: i64 = -k + ${c}i; let ok: bool = $fl && (x < y); if (ok && (m != 0i)) { let t: u64 = (z / $d) + (x % $c); return t; } else { let t: u64 = (z + y) * ($sel + 1); return t; }";
    my ($code,$err)=m13_compile($src,$mut);
    return ($np,'DISQUALIFIED_TYPECHECK','0'x64,'err=valid') if $err;
    $bcb+=length($code); sha_update($hbc,$code); sha_update($hret,pack('Q<',m13_vm($code)));
  }
  my @ec=(0)x5; my $nrej=0; my @exp=($E_TYPE,$E_UNDEF,$E_REDECL,$E_DIV0,$E_SYN);
  for (my $j=0;$j<$nn;$j++) {
    my $cl=$j%5; my $src;
    if    ($cl==0) { $src=(($j&1)==0)?'let a: u64 = 1; let b: i64 = 2i; return a + b;':'if (1) { return 1; } return 0;'; }
    elsif ($cl==1) { $src='return missing_var;'; }
    elsif ($cl==2) { $src='let a: u64 = 1; let a: u64 = 2; return a;'; }
    elsif ($cl==3) { $src='let a: u64 = 10; return a / 0;'; }
    else           { $src='let a: u64 = (1 + 2; return a;'; }
    my (undef,$err)=m13_compile($src,$mut);
    if ($err==$exp[$cl]) { $nrej++; $ec[$cl]++; }
  }
  my $final=sha256_raw(pack('V8',$np,$nn,$nrej,@ec).sha_final_raw($hbc).sha_final_raw($hret));
  return ($np,($nrej==$nn)?'EXACT':'DISQUALIFIED_TYPECHECK',unpack('H*',$final),"prog=$np,neg_rej=$nrej/$nn,bc_bytes=$bcb");
}

# ============================================================================
# M14: Matrix Multiply & 1D FFT (Strict IEEE-754 + Pinned Horner Twiddle)
# ============================================================================
my $TWO_PI = f64_from_bits(0x401921fb54442d18);
my @S_COEF = map { f64_from_bits($_) } (
  0x3ff0000000000000,0xbfc5555555555555,0x3f81111111111111,0xbf2a01a01a01a01a,0x3ec71de3a556c734,
  0xbe5ae64567f544e4,0x3de6124613a86d09,0xbd6ae7f3e733b81f,0x3ce952c77030ad4a,0xbc62f49b46814157
);
my @C_COEF = map { f64_from_bits($_) } (
  0x3ff0000000000000,0xbfe0000000000000,0x3fa5555555555555,0xbf56c16c16c16c17,0x3efa01a01a01a01a,
  0xbe927e4fb7789f5c,0x3e21eed8eff8d898,0xbda93974a8c07c9d,0x3d2ae7f3e733b81f,0xbca6827863b97d97
);
sub poly_sin { my ($r)=@_; my $t=$r*$r; my $a=$S_COEF[9]; for (my $i=8;$i>=0;$i--) { $a=$S_COEF[$i]+$t*$a; } return $r*$a; }
sub poly_cos { my ($r)=@_; my $t=$r*$r; my $a=$C_COEF[9]; for (my $i=8;$i>=0;$i--) { $a=$C_COEF[$i]+$t*$a; } return $a; }
sub twiddle {
  my ($j,$len,$mut)=@_;
  if ($mut) { my $a=-$TWO_PI*($j/$len); return (cos($a),sin($a)); }
  my $q=int((8*$j)/$len);
  my $jr=($q==0)?$j:(($q==1)?int($len/4)-$j:(($q==2)?$j-int($len/4):int($len/2)-$j));
  my $r=$TWO_PI*($jr/$len);
  if ($q==0) { return (poly_cos($r),-poly_sin($r)); }
  if ($q==1) { return (poly_sin($r),-poly_cos($r)); }
  if ($q==2) { return (-poly_sin($r),-poly_cos($r)); }
  return (-poly_cos($r),-poly_sin($r));
}

sub run_m14 {
  my ($seed,$profile)=@_;
  my ($N,$L)=(256,16384);
  if ($profile eq 'quick') { ($N,$L)=(64,1024); }
  elsif ($profile eq 'stress') { ($N,$L)=(512,131072); }
  my $mut=($MUTANT_MOD eq 'M14')?1:0;
  my $rng=make_rng(mod_seed($seed,14));
  my $NN=$N*$N; my (@A,@B,@A32,@B32);
  for (my $i=0;$i<$NN;$i++) { my $v=(u64_mod($rng->(),2001)-1000)/1024.0; $A[$i]=$v; $A32[$i]=f32_round($v); }
  for (my $i=0;$i<$NN;$i++) { my $v=(u64_mod($rng->(),2001)-1000)/1024.0; $B[$i]=$v; $B32[$i]=f32_round($v); }
  my ($hc,$hc32)=(sha_new(),sha_new());
  for (my $i=0;$i<$N;$i++) {
    my $ib=$i*$N; my ($rc,$rc32)=('','');
    for (my $j=0;$j<$N;$j++) {
      my ($acc,$acc32)=(0.0,0.0);
      for (my $k=0;$k<$N;$k++) {
        my $ki=$k*$N+$j;
        $acc+=$A[$ib+$k]*$B[$ki];
        $acc32=f32_round($acc32+f32_round($A32[$ib+$k]*$B32[$ki]));
      }
      $rc.=pack('Q<',canon_f64_bits($acc));
      $rc32.=pack('V',canon_f32_bits($acc32));
    }
    sha_update($hc,$rc); sha_update($hc32,$rc32);
  }
  my (@re,@im);
  for (my $i=0;$i<$L;$i++) { $re[$i]=(u64_mod($rng->(),2001)-1000)/1024.0; $im[$i]=0.0; }
  my $j=0;
  for (my $i=0;$i<$L;$i++) {
    if ($i<$j) { ($re[$i],$re[$j])=($re[$j],$re[$i]); ($im[$i],$im[$j])=($im[$j],$im[$i]); }
    my $bit=$L>>1;
    while ($bit>0 && ($j&$bit)) { $j^=$bit; $bit>>=1; }
    $j^=$bit;
  }
  for (my $blen=2;$blen<=$L;$blen<<=1) {
    my $half=$blen>>1;
    for (my $jj=0;$jj<$half;$jj++) {
      my ($wr,$wi)=twiddle($jj,$blen,$mut);
      for (my $st=0;$st<$L;$st+=$blen) {
        my $i1=$st+$jj; my $i2=$i1+$half;
        my ($ur,$ui,$vr,$vi)=($re[$i1],$im[$i1],$re[$i2],$im[$i2]);
        my $tr=($wr*$vr)-($wi*$vi); my $ti=($wr*$vi)+($wi*$vr);
        $re[$i1]=$ur+$tr; $im[$i1]=$ui+$ti; $re[$i2]=$ur-$tr; $im[$i2]=$ui-$ti;
      }
    }
  }
  my $hfft=sha_new();
  sha_update($hfft,pack('Q<*',map { canon_f64_bits($_) } @re));
  sha_update($hfft,pack('Q<*',map { canon_f64_bits($_) } @im));
  my $final=sha256_raw(pack('VV',$N,$L).sha_final_raw($hc).sha_final_raw($hc32).sha_final_raw($hfft));
  return ($N,'EXACT',unpack('H*',$final),"mat=$N,fft=$L,fma=off,ftz=0");
}

# ============================================================================
# CLI Dispatch
# ============================================================================
my ($opt_mod,$opt_profile,$opt_mode,$opt_seed,$opt_threads,$opt_io,$opt_fsync)=('all','standard','pure',$DEFAULT_SEED,4,'tcp',undef);
for (my $i=0;$i<@ARGV;$i++) {
  my $a=$ARGV[$i];
  if    ($a eq '--mod')     { $opt_mod=$ARGV[++$i]; }
  elsif ($a eq '--profile') { $opt_profile=$ARGV[++$i]; }
  elsif ($a eq '--mode')    { $opt_mode=$ARGV[++$i]; }
  elsif ($a eq '--seed')    { $opt_seed=parse_seed($ARGV[++$i]); }
  elsif ($a eq '--threads') { $opt_threads=int($ARGV[++$i]); }
  elsif ($a eq '--io')      { $opt_io=$ARGV[++$i]; }
  elsif ($a eq '--fsync')   { $opt_fsync=$ARGV[++$i]; }
  elsif ($a eq '--mem-limit') { $i++; }
}
$opt_fsync //= ($opt_profile eq 'quick') ? 'off' : 'on';

my %RUNNERS = (
  M01=>\&run_m01, M02=>\&run_m02, M03=>\&run_m03, M04=>\&run_m04, M05=>\&run_m05,
  M06=>\&run_m06, M07=>sub { run_m07($_[0],$_[1],$opt_threads) },
  M08=>sub { run_m08($_[0],$_[1],$opt_io,$opt_fsync) },
  M09=>\&run_m09, M10=>\&run_m10, M11=>\&run_m11, M12=>\&run_m12, M13=>\&run_m13, M14=>\&run_m14,
);
my @ALL_MODS = qw(M01 M02 M03 M04 M05 M06 M07 M08 M09 M10 M11 M12 M13 M14);
my $seed_hex = sprintf('%016x', $opt_seed);
my $t0 = clock_gettime(CLOCK_MONOTONIC);

sub exec_one {
  my ($m)=@_;
  my ($n,$st,$h,$met)=$RUNNERS{$m}->($opt_seed,$opt_profile);
  print "AIEN_CRUCIBLE v2 mod=$m mode=$opt_mode profile=$opt_profile seed=$seed_hex n=$n status=$st hash=$h metrics=$met\n";
  return ($st,$h);
}

if ($opt_mod eq 'all') {
  my $pass=0; my $any_fail=0; my $raw='';
  for my $m (@ALL_MODS) {
    my ($st,$h)=exec_one($m);
    if ($st eq 'EXACT') { $pass++; }
    elsif ($st !~ /^MISSING_PRIMITIVE/) { $any_fail=1; }
    $raw.=pack('H*',$h);
  }
  my $pid=($opt_profile eq 'quick')?0:(($opt_profile eq 'stress')?2:1);
  my $sh=unpack('H*',sha256_raw("AIEN_CRUCIBLE_V2_SUITE\0".pack('CCQ<',0,$pid,$opt_seed).$raw));
  my $wms=(clock_gettime(CLOCK_MONOTONIC)-$t0)*1000.0;
  my $st=$any_fail?'FAIL':($pass==14?'EXACT':'PARTIAL');
  printf "AIEN_CRUCIBLE v2 mod=ALL mode=%s profile=%s seed=%s pass=%d/14 status=%s hash=%s metrics=wall_ms=%.2f,verify_ms=0.00\n",
    $opt_mode,$opt_profile,$seed_hex,$pass,$st,$sh,$wms;
} else {
  exec_one($opt_mod);
}
