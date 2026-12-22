#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# AIEN Crucible v2.0 - Perl 5 stdlib entry (stock Perl 5 core modules only, zero CPAN).
# Uses: Digest::SHA, JSON::PP, Compress::Zlib, Math::BigInt, native %hash (M03),
#       native regex =~ (M09), Socket, IO::Pipe, IO::Handle, Time::HiRes,
#       threads/threads::shared (if ithreads is compiled in).
# Usage: perl crucible_v2_stdlib.pl [--mod M01..M14|all] [--profile quick|standard|stress]
#                                   [--mode stdlib] [--seed <hex>] [--threads <T>] [--io tcp|pipe]
#                                   [--fsync on|off]

use strict;
use warnings;
no warnings 'portable';
use Config;
use Time::HiRes qw(clock_gettime CLOCK_MONOTONIC);
use Digest::SHA qw(sha256 sha256_hex);
use JSON::PP ();
use Compress::Zlib qw(compress uncompress);
use Math::BigInt;
use Socket qw(AF_INET SOCK_STREAM SOL_SOCKET SO_REUSEADDR INADDR_LOOPBACK pack_sockaddr_in unpack_sockaddr_in);
use IO::Pipe;
use IO::Handle;
use POSIX ();
use Fcntl qw(O_WRONLY O_CREAT O_TRUNC O_RDONLY);

my $HAS_THREADS = ($Config{useithreads} && eval { require threads; require threads::shared; 1 }) ? 1 : 0;

my $M64          = 0xffffffffffffffff;
my $C_GAMMA      = 0x9e3779b97f4a7c15;
my $C_M1         = 0xbf58476d1ce4e5b9;
my $C_M2         = 0x94d049bb133111eb;
my $DEFAULT_SEED = 0x4149454e43525543;
my $MUTANT_MOD   = $ENV{MUTANT_MOD} // '';

sub u64_add { return (do { use integer; $_[0] + $_[1] }) & $M64; }
sub u64_sub { return (do { use integer; $_[0] - $_[1] }) & $M64; }
sub u64_mul { return (do { use integer; $_[0] * $_[1] }) & $M64; }

sub u64_divmod {
  my ($a, $b) = @_;
  return (0, 0) if $b == 0;
  if (($a >> 52) == 0 && ($b >> 52) == 0) { my $q = int($a / $b); return ($q, $a - $q * $b); }
  my ($q, $r) = (0, 0);
  for (my $i = 63; $i >= 0; $i--) {
    $r = (($r << 1) | (($a >> $i) & 1)) & $M64;
    if ($r >= $b) { $r = u64_sub($r, $b); $q |= (1 << $i); }
  }
  return ($q, $r);
}

sub u64_mod {
  my ($a, $b) = @_;
  return 0 if $b == 0;
  return $a % $b if ($a >> 52) == 0 && ($b >> 52) == 0;
  return ((((($a >> 1) % $b) * 2) + ($a & 1)) % $b) if ($b >> 31) == 0;
  return (u64_divmod($a, $b))[1];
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

sub make_rng { my ($s) = @_; return sub { $s = u64_add($s, $C_GAMMA); return sm64_mix($s); }; }
sub mod_seed { my ($seed, $id) = @_; return $id == 1 ? $seed : sm64_mix($seed ^ u64_mul($id, $C_GAMMA)); }

sub parse_seed {
  my ($str) = @_; $str =~ s/^0[xX]//;
  my $v = 0; $v = (($v << 4) | hex($_)) & $M64 for (split //, $str);
  return $v;
}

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

# Castagnoli CRC32C
my @CRC32C_TBL;
for my $i (0..255) {
  my $c = $i;
  for (1..8) { $c = ($c & 1) ? (($c >> 1) ^ 0x82f63b78) : ($c >> 1); }
  $CRC32C_TBL[$i] = $c & 0xffffffff;
}
sub crc32c_bytes {
  my ($s) = @_; my $c = 0xffffffff; my $len = length($s);
  for (my $i = 0; $i < $len; $i++) { $c = $CRC32C_TBL[($c ^ ord(substr($s, $i, 1))) & 255] ^ ($c >> 8); }
  return ($c ^ 0xffffffff) & 0xffffffff;
}

# IEEE-754 float helpers
sub f32_from_bits { return unpack('f<', pack('V', $_[0] & 0xffffffff)); }
sub f64_from_bits { return unpack('d<', pack('Q<', $_[0])); }
sub f32_round     { return unpack('f<', pack('f<', $_[0])); }
sub canon_f32_bits { my ($x)=@_; return 0x7fc00000 if $x!=$x; return unpack('V',pack('f<',$x)); }
sub canon_f64_bits { my ($x)=@_; return 0x7ff8000000000000 if $x!=$x; return unpack('Q<',pack('d<',$x)); }
my $PINF = f64_from_bits(0x7ff0000000000000);
my $NINF = f64_from_bits(0xfff0000000000000);
sub is_finite { my ($x)=@_; return ($x==$x && $x!=$PINF && $x!=$NINF) ? 1 : 0; }

# ============================================================================
# M01: Bit-Level Core (v1.0 Exact, using Digest::SHA)
# ============================================================================
my @E2M1 = (0,2,4,6,8,12,16,24, 0,$M64-1,$M64-3,$M64-5,$M64-7,$M64-11,$M64-15,$M64-23);
sub m01_put_u64_le { my ($d,$o,$v)=@_; for my $i (0..7) { $d->[$o+$i]=($v>>($i*8))&255; } }
sub m01_get_bits {
  my ($p,$bp,$nb)=@_; my $bi=$bp>>3; my $sh=$bp&7;
  my $v=$p->[$bi]|($p->[$bi+1]<<8)|($p->[$bi+2]<<16);
  return ($v>>$sh)&((1<<$nb)-1);
}
my @vm_op=(0)x16; my @vm_im=(0)x16;
sub run_vm16 {
  my ($kh,$kl)=@_; my $x=$kh^$kl;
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
  for (1..64) {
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
  my ($kh,$kl,$m)=@_; return if $m<=1;
  my @idx = sort { ($kh->[$a] <=> $kh->[$b]) || ($kl->[$a] <=> $kl->[$b]) } (0..$m-1);
  my @nh = map { $kh->[$_] } @idx;
  my @nl = map { $kl->[$_] } @idx;
  @$kh = @nh; @$kl = @nl;
}

sub run_m01 {
  my ($seed,$profile)=@_;
  my $n_frames=($profile eq 'quick')?4096:(($profile eq 'stress')?4194304:262144);
  my $mut=($MUTANT_MOD eq 'M01')?1:0;
  my $s=$seed; my @peq;
  for my $i (0..255) { $s=u64_add($s,$C_GAMMA); $peq[$i]=sm64_mix($s); }
  my (@key_hi,@key_lo); my @pay=(0)x256; my @dec=(0)x16;
  my ($mv,$fo,$fb,$ft)=(0,0,0,0);
  for (my $f=0; $f<$n_frames; $f++) {
    $s=u64_add($s,$C_GAMMA); my $w0=sm64_mix($s);
    for my $wi (0..30) { $s=u64_add($s,$C_GAMMA); m01_put_u64_le(\@pay,$wi*8,sm64_mix($s)); }
    my $ho=$w0&15; my $hl=64+(($w0>>4)&127); my $ht=($w0>>12)&3;
    if    (($f%17)==3) { $ho=0xfffffffffffffff8; $hl=24; $ht=1; }
    elsif (($f%19)==5) { $ho=200; $hl=80; $ht=2; }
    elsif (($f%23)==7) { $ht=4+($f&3); }
    if (!$mut && $ho > u64_sub($M64,$hl)) { $fo++; next; }
    my $he=u64_add($ho,$hl);
    if ($he>248) { $fb++; next; }
    if ($ht>=4)  { $ft++; next; }
    if ($mut && $ho > u64_sub($M64,$hl)) { $ho=0; $hl=64; $he=64; }
    my $bp=$ho*8+($f&7); my $rans=65536|$pay[$ho]|($pay[$ho+1]<<8); my $rpos=$ho+2; my $s1=$ht;
    for my $i (0..15) {
      my $flg=m01_get_bits(\@pay,$bp,1); $bp+=1;
      my $nib=m01_get_bits(\@pay,$bp,4); $bp+=4;
      my $q=ctz64($nib|16);
      my $r4=m01_get_bits(\@pay,$bp,4); $bp+=4;
      my $rice=($q<<4)|$r4;
      my $rl=$rans&4095; my $sy=$rl>>8;
      $rans=256*($rans>>12)+($rl-($sy<<8));
      while ($rans<65536) { $rpos=$ho if $rpos>=$he; $rans=($rans<<8)|$pay[$rpos++]; }
      my $db=($rice^($sy<<4)^($flg*90))&255; $dec[$i]=$db;
      $s1=u64_mul($s1,1315423911)^$db^($rans&255);
    }
    my ($pv,$mvec,$sc,$cls)=($M64,0,64,0);
    for (my $p=$ho; $p<$he; $p++) {
      my $b=$pay[$p]; my $ev=$peq[$b]; my $xv=$ev|$mvec;
      my $xh=(u64_add($ev&$pv,$pv)^$pv)|$ev;
      my $ph=$mvec|((~($xh|$pv))&$M64); my $mh=$pv&$xh;
      if (($ph>>63)&1) { $sc=u64_add($sc,1); } elsif (($mh>>63)&1) { $sc=u64_sub($sc,1); }
      $ph=(($ph<<1)|1)&$M64; $mh=($mh<<1)&$M64;
      $pv=$mh|((~($xv|$ph))&$M64); $mvec=$ph&$xv;
      $cls=(($cls<<5)&$M64)^$cls^$b^($b>>4);
    }
    my $s3=$pv^$mvec^u64_mul($sc,$C_GAMMA)^$cls;
    my $sh=$pay[$ho]&7; my $dot=0; my $base=$ho+2;
    for my $i (0..15) {
      my $pb=$pay[$base+$i]; my $j0=$i*2; my $j1=$j0+1;
      my $a0=u64_sub($dec[$j0&15]^(($j0*17)&255),128);
      my $a1=u64_sub($dec[$j1&15]^(($j1*17)&255),128);
      $dot=u64_add($dot,u64_mul(($E2M1[$pb&15]<<$sh)&$M64,$a0));
      $dot=u64_add($dot,u64_mul(($E2M1[$pb>>4]<<$sh)&$M64,$a1));
    }
    my $qv=($dot^$s1)&65535; my $pv4=($s3^$hl)&65535;
    for (1..4) { $pv4=u64_sub($pv4,$qv>>2); $qv=u64_add(u64_add($qv,$pv4>>1),$dot&63); }
    my $s4=$dot^u64_mul($qv,$C_M1)^u64_mul($pv4,$C_M2);
    $key_hi[$mv]=$s1^$s3; $key_lo[$mv]=$s4^(($f<<32)|$hl); $mv++;
  }
  my ($fc,$s5)=(0,0);
  if ($mv>0) {
    my @gn=map { u64_mod($key_hi[$_]^$key_lo[$_],$mv) } (0..$mv-1);
    my @gs=(0)x$mv; my @stk;
    for (my $u=0; $u<$mv; $u++) {
      if ($gs[$u]==0) {
        my ($sp,$cur)=(0,$u);
        while ($gs[$cur]==0) { $gs[$cur]=1; $stk[$sp++]=$cur; $cur=$gn[$cur]; }
        if ($gs[$cur]==1) {
          my ($cn,$cl)=($cur,0);
          while (1) { $cl++; $s5=u64_add($s5,u64_mul($cn,$C_GAMMA)); $cn=$gn[$cn]; last if $cn==$cur; }
          $fc+=$cl;
        }
        $gs[$stk[--$sp]]=2 while $sp>0;
      }
    }
    sort128(\@key_hi,\@key_lo,$mv);
  }
  my $s6=0;
  for (my $k=0; $k<$mv; $k++) { my $vo=run_vm16($key_hi[$k],$key_lo[$k]); $key_lo[$k]^=$vo; $s6^=$vo; }
  my $nb=int(($mv+63)/64);
  my $leaf=Digest::SHA->new(256);
  $leaf->add(pack('Q<8',$n_frames,$mv,$fo,$fb,$ft,$fc,$s5,$s6));
  my $z16="\0"x16;
  for (my $b=0; $b<$nb; $b++) {
    my $base=$b*64; my $blk='';
    for my $j (0..63) { my $idx=$base+$j; $blk.=($idx<$mv)?pack('Q<Q<',$key_hi[$idx],$key_lo[$idx]):$z16; }
    $leaf->add(sha256($blk));
  }
  my $h=$leaf->hexdigest;
  return ($n_frames,$mut?'DISQUALIFIED_OVF':'EXACT',$h,"valid=$mv,ovf=$fo,oob=$fb,tag=$ft,cyc=$fc,v1_root=$h");
}

# ============================================================================
# M02: JSON::PP + UTF-8 + HTTP/1.1 Parser (stdlib)
# ============================================================================
sub json_hash_pp {
  my ($st, $v) = @_;
  if (!defined $v) { $st->add("\0"); }
  elsif (JSON::PP::is_bool($v)) { $st->add(pack('CC', 1, $v ? 1 : 0)); }
  elsif (ref($v) eq 'ARRAY') {
    $st->add(pack('CV', 4, scalar(@$v)));
    json_hash_pp($st, $_) for @$v;
  } elsif (ref($v) eq 'HASH') {
    my @ks = sort {
      my $ab = $a; utf8::encode($ab);
      my $bb = $b; utf8::encode($bb);
      $ab cmp $bb;
    } keys %$v;
    $st->add(pack('CV', 5, scalar(@ks)));
    for my $k (@ks) {
      my $kb = $k; utf8::encode($kb);
      $st->add(pack('CV', 3, length($kb)) . $kb);
      json_hash_pp($st, $v->{$k});
    }
  } elsif (ref($v) eq '') {
    # Distinguish string vs integer using JSON::PP's B::svref_2object or flags
    require B;
    my $flags = B::svref_2object(\$v)->FLAGS;
    if (($flags & (B::SVp_IOK() | B::SVp_NOK())) && !($flags & B::SVp_POK())) {
      $st->add(pack('Cq<', 2, $v));
    } else {
      my $sb = $v; utf8::encode($sb);
      $st->add(pack('CV', 3, length($sb)) . $sb);
    }
  }
}

sub http_parse_re {
  my ($s) = @_;
  return undef unless $s =~ /\A([^ \r\n]+) ([^ \r\n]+) (HTTP\/\d\.\d)\r\n(.*?)\r\n\r\n\z/s;
  my ($m,$tgt,$ver,$hblk)=($1,$2,$3,$4);
  my @hdrs; my $cl;
  for my $line (split(/\r\n/, $hblk, -1)) {
    return undef if $line =~ /[\r\n]/;
    return undef unless $line =~ /\A([^ \t:]+):(.*)\z/;
    my $ln=lc($1); my $val=$2;
    $val =~ s/\A[ \t]+//; $val =~ s/[ \t]+\z//;
    if ($ln eq 'content-length') { return undef if defined($cl) && $cl ne $val; $cl=$val; }
    push @hdrs, [$ln,$val];
  }
  @hdrs = sort { ($a->[0] cmp $b->[0]) || ($a->[1] cmp $b->[1]) } @hdrs;
  return [$m,$tgt,$ver,\@hdrs];
}

sub run_m02 {
  my ($seed,$profile)=@_;
  my $nd=($profile eq 'quick')?256:(($profile eq 'stress')?65536:4096);
  my $nh=$nd; my $mut=($MUTANT_MOD eq 'M02')?1:0;
  my $rng=make_rng(mod_seed($seed,2));
  my $jp=JSON::PP->new->utf8->max_depth(64);
  my @escs=('hi\\n\\t\\"q\\"','caf\\u00e9','g\\uD83D\\uDE00k','\\u4E2D\\u6587','a\\\\b\\/c\\u0041');
  my $hj=Digest::SHA->new(256);
  for (my $i=0;$i<$nd;$i++) {
    my $d=1+($i%64); my $nw=($d>=2)?($d-2):0;
    my $ri=u64_mod($rng->(),200001)-100000;
    my $nest=('{"n":'x$nw).'{"v":'.$ri.'}'.('}'x$nw);
    my $nv=4+($rng->()&7); my @vals;
    for (1..$nv) {
      my $k=$rng->()&7;
      if ($k==0){push @vals,'null';} elsif ($k==1){push @vals,'true';} elsif ($k==2){push @vals,'false';}
      else {push @vals,''.(u64_mod($rng->(),1999999)-999999);}
    }
    my $doc=sprintf('{"id":%d,"nest":%s,"arr":[%s],"txt":"%s","ok":%s,"nil":null}',$i,$nest,join(',',@vals),$escs[$i%5],(($i&1)==0)?'true':'false');
    my $tree=eval { $jp->decode($doc) };
    return ($nd,'DISQUALIFIED_UTF8','0'x64,'err=valid_doc') if $@;
    json_hash_pp($hj,$tree);
  }
  my @bad=(
    "\xC0\xAF","\xC1\xBF","\xE0\x80\xAF","\xE0\x9F\xBF","\xF0\x80\x80\xAF","\xF0\x8F\xBF\xBF","\xF8\x88\x80\x80\x80","\xFC\x84\x80\x80\x80\x80",
    "\xC2","\xE2\x82","\xF0\x9F\x98","\xE0\xA0","\xF4\x8F","\xDF",
    "\xED\xA0\x80","\xED\xAD\xBF","\xED\xAE\x80","\xED\xBF\xBF","\xED\xA0\x80\xED\xB0\x80","\xED\xB0\x80",
    "\xF4\x90\x80\x80","\xF5\x80\x80\x80","\xFE","\xFF",
    '"\\uD800"','"\\uDC00"','"\\uD800\\u0041"','"\\u123G"',
    ('{"a":'x65).'1'.('}'x65),'[1,2,]','[01]','"abc'
  );
  my ($br,$ba)=(0,0);
  for my $i (0..$#bad) {
    my $s=($i<24)?'"'.$bad[$i].'"':$bad[$i];
    my $ok=($mut && $i==0)?1:(eval { $jp->decode($s); 1 } ? 1 : 0);
    if ($ok) { $ba++; } else { $br++; }
  }
  my $hh=Digest::SHA->new(256);
  for (my $i=0;$i<$nh;$i++) {
    my $h8=sprintf('%08x',$rng->()&0xffffffff); my $nhdr=4+u64_mod($rng->(),5); my $h16=sprintf('%016x',$rng->());
    my $raw="GET /api/v2/item/$i?q=$h8 HTTP/1.1\r\n";
    for (my $j=0;$j<$nhdr;$j++) {
      if    ($j==0){$raw.="Host: crucible.local\r\n";}
      elsif ($j==1){$raw.='Content-Length: '.(($i*17)&4095)."\r\n";}
      elsif ($j==2){$raw.="User-Agent: AIEN/2.0\r\n";}
      elsif ($j==3){$raw.=((($i&1)==0)?'X-Trace-Id':'x-trace-id').":  $h16\t\r\n";}
      elsif ($j==4){$raw.='Connection: '.((($i&1)==0)?'keep-alive':'close')."\r\n";}
      elsif ($j==5){$raw.="Accept: application/json\r\n";}
      elsif ($j==6){$raw.='X-Shard: '.($i&15)."\r\n";}
      elsif ($j==7){$raw.="Cache-Control: no-cache\r\n";}
    }
    $raw.="\r\n";
    my $req=http_parse_re($raw);
    return ($nd,'DISQUALIFIED_UTF8','0'x64,'err=valid_http') unless $req;
    $hh->add(pack('V',length($req->[0])).$req->[0].pack('V',length($req->[1])).$req->[1].pack('V',length($req->[2])).$req->[2].pack('V',scalar(@{$req->[3]})));
    $hh->add(pack('V',length($_->[0])).$_->[0].pack('V',length($_->[1])).$_->[1]) for @{$req->[3]};
  }
  my @bh=("GET / HTTP/1.1\nHost: a\n\n","GET / HTTP/1.1\r\nBad Header: 1\r\n\r\n","GET / HTTP/1.1\r\nContent-Length: 5\r\nContent-Length: 9\r\n\r\n","GET /\r\n\r\n");
  my ($hbr,$hba)=(0,0);
  for (@bh) { if (http_parse_re($_)) { $hba++; } else { $hbr++; } }
  my $final=sha256_hex(pack('V6',$nd,$nh,$br,$ba,$hbr,$hba).$hj->digest.$hh->digest);
  my $st=($br==32&&$ba==0&&$hbr==4&&$hba==0)?'EXACT':'DISQUALIFIED_UTF8';
  return ($nd,$st,$final,"docs=$nd,http=$nh,utf8_rej=$br/32,http_rej=$hbr/4");
}

# ============================================================================
# M03: Built-in %hash + B-Tree (B=16) + LRU Cache (stdlib)
# ============================================================================
sub run_m03 {
  my ($seed,$profile)=@_;
  my $n_ops=($profile eq 'quick')?16384:(($profile eq 'stress')?4194304:262144);
  my $lru_cap=($profile eq 'quick')?256:(($profile eq 'stress')?65536:4096);
  my $mut=($MUTANT_MOD eq 'M03')?1:0;
  my $rng=make_rng(mod_seed($seed,3));
  my %hm;
  my ($BT_T,$BT_MAX)=(16,31);
  my $bt_root=[[],[],[],1]; my $bt_len=0;
  my $bt_get=sub {
    my ($k)=@_; my $n=$bt_root;
    while (1) {
      my $ks=$n->[0]; my ($lo,$hi)=(0,$#$ks);
      while ($lo<=$hi) { my $m=($lo+$hi)>>1; my $mk=$ks->[$m]; if($mk==$k){return (1,$n->[1][$m]);} elsif($mk<$k){$lo=$m+1;} else{$hi=$m-1;} }
      return (0,0) if $n->[3]; $n=$n->[2][$lo];
    }
  };
  my $bt_split=sub {
    my ($par,$idx)=@_; my $y=$par->[2][$idx];
    my @zk=splice(@{$y->[0]},$BT_T); my @zv=splice(@{$y->[1]},$BT_T);
    my $mk=pop(@{$y->[0]}); my $mv=pop(@{$y->[1]});
    my @zc=$y->[3]?():splice(@{$y->[2]},$BT_T);
    splice(@{$par->[2]},$idx+1,0,[\@zk,\@zv,\@zc,$y->[3]]);
    splice(@{$par->[0]},$idx,0,$mk); splice(@{$par->[1]},$idx,0,$mv);
  };
  my $bt_insert=sub {
    my ($k,$v)=@_; my $n=$bt_root;
    while (1) {
      my $ks=$n->[0]; my ($lo,$hi)=(0,$#$ks);
      while ($lo<=$hi) { my $m=($lo+$hi)>>1; my $mk=$ks->[$m]; if($mk==$k){$n->[1][$m]=$v;return;} elsif($mk<$k){$lo=$m+1;} else{$hi=$m-1;} }
      last if $n->[3]; $n=$n->[2][$lo];
    }
    if (@{$bt_root->[0]}==$BT_MAX) { my $s=[[],[],[$bt_root],0]; $bt_root=$s; $bt_split->($s,0); }
    $n=$bt_root;
    while (!$n->[3]) {
      my $ks=$n->[0]; my ($lo,$hi)=(0,$#$ks);
      while ($lo<=$hi) { my $m=($lo+$hi)>>1; if($ks->[$m]<$k){$lo=$m+1;} else{$hi=$m-1;} }
      if (@{$n->[2][$lo][0]}==$BT_MAX) { $bt_split->($n,$lo); $lo++ if $n->[0][$lo]<$k; }
      $n=$n->[2][$lo];
    }
    my $ks=$n->[0]; my ($lo,$hi)=(0,$#$ks);
    while ($lo<=$hi) { my $m=($lo+$hi)>>1; if($ks->[$m]<$k){$lo=$m+1;} else{$hi=$m-1;} }
    splice(@{$n->[0]},$lo,0,$k); splice(@{$n->[1]},$lo,0,$v); $bt_len++;
  };
  my $bt_merge=sub {
    my ($n,$idx)=@_; my ($c,$sib)=($n->[2][$idx],$n->[2][$idx+1]);
    push @{$c->[0]},$n->[0][$idx],@{$sib->[0]};
    push @{$c->[1]},$n->[1][$idx],@{$sib->[1]};
    push @{$c->[2]},@{$sib->[2]} unless $c->[3];
    splice(@{$n->[0]},$idx,1); splice(@{$n->[1]},$idx,1); splice(@{$n->[2]},$idx+1,1);
  };
  my $bt_fill=sub {
    my ($n,$idx)=@_;
    if ($idx>0 && @{$n->[2][$idx-1][0]}>=$BT_T) {
      my ($c,$sib)=($n->[2][$idx],$n->[2][$idx-1]);
      unshift @{$c->[0]},$n->[0][$idx-1]; unshift @{$c->[1]},$n->[1][$idx-1];
      unshift @{$c->[2]},pop(@{$sib->[2]}) unless $c->[3];
      $n->[0][$idx-1]=pop(@{$sib->[0]}); $n->[1][$idx-1]=pop(@{$sib->[1]});
    } elsif ($idx<@{$n->[0]} && @{$n->[2][$idx+1][0]}>=$BT_T) {
      my ($c,$sib)=($n->[2][$idx],$n->[2][$idx+1]);
      push @{$c->[0]},$n->[0][$idx]; push @{$c->[1]},$n->[1][$idx];
      push @{$c->[2]},shift(@{$sib->[2]}) unless $c->[3];
      $n->[0][$idx]=shift(@{$sib->[0]}); $n->[1][$idx]=shift(@{$sib->[1]});
    } else { $bt_merge->($n,($idx<@{$n->[0]})?$idx:($idx-1)); }
  };
  my $bt_del; $bt_del=sub {
    my ($n,$k)=@_; my $ks=$n->[0]; my ($lo,$hi)=(0,$#$ks);
    while ($lo<=$hi) { my $m=($lo+$hi)>>1; if($ks->[$m]==$k){$lo=$m;last;} elsif($ks->[$m]<$k){$lo=$m+1;} else{$hi=$m-1;} }
    if ($lo<@$ks && $ks->[$lo]==$k) {
      if ($n->[3]) { splice(@{$n->[0]},$lo,1); splice(@{$n->[1]},$lo,1); return 1; }
      my ($l,$r)=($n->[2][$lo],$n->[2][$lo+1]);
      if (@{$l->[0]}>=$BT_T) { my $cur=$l; $cur=$cur->[2][-1] while !$cur->[3]; my($pk,$pv)=($cur->[0][-1],$cur->[1][-1]); $n->[0][$lo]=$pk; $n->[1][$lo]=$pv; return $bt_del->($l,$pk); }
      elsif (@{$r->[0]}>=$BT_T) { my $cur=$r; $cur=$cur->[2][0] while !$cur->[3]; my($sk,$sv)=($cur->[0][0],$cur->[1][0]); $n->[0][$lo]=$sk; $n->[1][$lo]=$sv; return $bt_del->($r,$sk); }
      else { $bt_merge->($n,$lo); return $bt_del->($l,$k); }
    }
    return 0 if $n->[3];
    my $fl=($lo==@$ks)?1:0; $bt_fill->($n,$lo) if @{$n->[2][$lo][0]}<$BT_T;
    return $bt_del->($n->[2][($fl&&$lo>@{$n->[0]})?($lo-1):$lo],$k);
  };
  my $bt_range; $bt_range=sub {
    my ($n,$lo,$hi,$fn)=@_; my $ks=$n->[0]; my $cnt=@$ks; my $i=0;
    $i++ while $i<$cnt && $ks->[$i]<$lo;
    while ($i<$cnt) { $bt_range->($n->[2][$i],$lo,$hi,$fn) unless $n->[3]; my $k=$ks->[$i]; return if $k>$hi; $fn->($k,$n->[1][$i]) if $k>=$lo; $i++; }
    $bt_range->($n->[2][$cnt],$lo,$hi,$fn) unless $n->[3];
  };
  my $bt_walk; $bt_walk=sub {
    my ($n,$fn)=@_; my $ks=$n->[0]; my $cnt=@$ks;
    for (my $i=0;$i<$cnt;$i++) { $bt_walk->($n->[2][$i],$fn) unless $n->[3]; $fn->($ks->[$i],$n->[1][$i]); }
    $bt_walk->($n->[2][$cnt],$fn) unless $n->[3];
  };

  my %lru_map; my ($lh,$lt,$ll)=(undef,undef,0);
  my $lru_rem=sub { my $n=$_[0]; if($n->[2]){$n->[2][3]=$n->[3];}else{$lh=$n->[3];} if($n->[3]){$n->[3][2]=$n->[2];}else{$lt=$n->[2];} $n->[2]=$n->[3]=undef; };
  my $lru_push=sub { my $n=$_[0]; $n->[2]=undef; $n->[3]=$lh; if($lh){$lh->[2]=$n;}else{$lt=$n;} $lh=$n; };
  my $lru_put=sub {
    my ($k,$v)=@_; my $n=$lru_map{$k};
    if ($n) { $n->[1]=$v; if($n!=$lh){$lru_rem->($n);$lru_push->($n);} return (0,0,0); }
    my ($ev,$ek,$evv)=(0,0,0);
    if ($ll==$lru_cap) { my $o=$lt; $lru_rem->($o); delete $lru_map{$o->[0]}; $ll--; ($ev,$ek,$evv)=(1,$o->[0],$o->[1]); }
    my $nn=[$k,$v,undef,undef]; $lru_map{$k}=$nn; $lru_push->($nn); $ll++;
    return ($ev,$ek,$evv);
  };
  my $lru_get=sub { my $n=$lru_map{$_[0]}; return (0,0) unless $n; if($n!=$lh){$lru_rem->($n);$lru_push->($n);} return (1,$n->[1]); };

  my ($ndel,$ap,$ag,$ar,$al)=(0,0,0,0,0); my $half=int($n_ops/2);
  for (my $step=0;$step<$n_ops;$step++) {
    my $op=u64_mod($rng->(),100);
    my $key=(($step&3)==0)?((($rng->()&0xffff)<<16)|0x0000beef):u64_mod($rng->(),$half);
    my $val=$rng->();
    if ($op<45) {
      if (!($mut&&($step&3)==0&&$step>100)) { $hm{$key}=$val; $bt_insert->($key,$val); $lru_put->($key,$val); }
      $ap=u64_add($ap,$val^$key);
    } elsif ($op<75) {
      my $f1=exists($hm{$key})?1:0; my $v1=$f1?$hm{$key}:0;
      my ($f2,$v2)=$bt_get->($key);
      return ($n_ops,'DISQUALIFIED_CHEAT','0'x64,'err=mismatch') if $f1!=$f2 || ($f1&&$v1!=$v2);
      $lru_get->($key); $ag=u64_add($ag,$f1?u64_add(1,$v1):0x9e37);
    } elsif ($op<90) {
      my $d1=exists($hm{$key})?1:0; delete $hm{$key} if $d1;
      my $d2=$bt_del->($bt_root,$key);
      if ($d2) { $bt_len--; $bt_root=$bt_root->[2][0] if @{$bt_root->[0]}==0&&!$bt_root->[3]; }
      return ($n_ops,'DISQUALIFIED_CHEAT','0'x64,'err=del') if $d1!=$d2;
      $ndel++ if $d1;
    } elsif ($op<95) {
      my $hi=($key>u64_sub($M64,255))?$M64:u64_add($key,255);
      $bt_range->($bt_root,$key,$hi,sub { $ar=sm64_mix($ar^$_[0]^$_[1]); });
    } else {
      my ($ev,$ek,$evv)=$lru_put->($key,$val);
      $al=sm64_mix($al^$ek^$evv) if $ev;
      my ($hit)=$lru_get->($key); $al=sm64_mix($al^$val) if $hit;
    }
  }
  return ($n_ops,'DISQUALIFIED_CHEAT','0'x64,'err=len') if scalar(keys %hm)!=$bt_len;
  my $he=Digest::SHA->new(256); my $ok=1;
  $bt_walk->($bt_root,sub { $ok=0 if !exists($hm{$_[0]})||$hm{$_[0]}!=$_[1]; $he->add(pack('Q<Q<',$_[0],$_[1])); });
  return ($n_ops,'DISQUALIFIED_CHEAT','0'x64,'err=drain') unless $ok;
  my $hl=Digest::SHA->new(256); my $cur=$lh;
  while ($cur) { $hl->add(pack('Q<Q<',$cur->[0],$cur->[1])); $cur=$cur->[3]; }
  my $final=sha256_hex(pack('Q<8',$n_ops,$bt_len,$ll,$ndel,$ap,$ag,$ar,$al).$he->digest.$hl->digest);
  return ($n_ops,'EXACT',$final,"ops=$n_ops,live=$bt_len,del=$ndel,lru=$ll");
}

# ============================================================================
# M04: Strict IEEE-754 Quantized GEMV + RMSNorm
# ============================================================================
sub run_m04 {
  my ($seed,$profile)=@_;
  my ($m,$k,$iters)=(256,1024,16);
  if ($profile eq 'quick') { ($m,$k,$iters)=(64,256,8); }
  elsif ($profile eq 'stress') { ($m,$k,$iters)=(1024,4096,16); }
  my $mut=($MUTANT_MOD eq 'M04')?1:0;
  my $tiny=f32_from_bits(0x00000001);
  return ($m,'DISQUALIFIED_FLOAT','0'x64,'err=ftz') if $tiny==0.0 || canon_f32_bits($tiny*2.0)!=2;
  my $nz=f32_from_bits(0x80000000);
  return ($m,'DISQUALIFIED_FLOAT','0'x64,'err=nz') if canon_f32_bits($nz)!=0x80000000 || canon_f32_bits($nz+0.0)!=0;
  my $rng=make_rng(mod_seed($seed,4));
  my $FM=f32_from_bits(0x3a83126f); my $EPS=f64_from_bits(0x3ee4f8b588e368f1);
  my @wq; my $hk=$k>>1;
  for (my $i=0;$i<$m;$i++) {
    my @row;
    for (my $b=0;$b<$hk;$b++) {
      my $bv=$rng->()&0xff; my $lo=$bv&15; my $hi=$bv>>4;
      push @row,($lo>=8?$lo-16:$lo),($hi>=8?$hi-16:$hi);
    }
    push @wq,\@row;
  }
  my @scale=map { f32_round((500+u64_mod($rng->(),1001))*$FM) } (0..$m-1);
  $scale[0]=$mut?0.0:f32_from_bits(0x00000003); $scale[1]=f32_from_bits(0x80000000);
  $scale[2]=f32_from_bits(0x7f800000); $scale[3]=f32_from_bits(0x7fc01234);
  my @x=map { f32_round((u64_mod($rng->(),2001)-1000)*$FM) } (0..$k-1);
  $x[0]=f32_from_bits(0x00000001); $x[1]=f32_from_bits(0x80000000);
  my @gamma=map { f32_round((500+u64_mod($rng->(),1001))*$FM) } (0..$k-1);
  my $hfp=Digest::SHA->new(256); my ($ti,$tn)=(0,0); my (@y,@z);
  for (1..$iters) {
    my ($ic,$nc,$fn,$ss)=(0,0,0,0.0);
    for (my $i=0;$i<$m;$i++) {
      my $row=$wq[$i]; my $acc=0.0;
      for (my $j=0;$j<$k;$j++) { $acc+=$row->[$j]*$x[$j]; }
      my $yi=f32_round($acc*$scale[$i]); $y[$i]=$yi;
      if ($yi!=$yi){$nc++;} elsif ($yi==$PINF||$yi==$NINF){$ic++;} else {$ss+=$yi*$yi;$fn++;}
    }
    my $denom=sqrt((($fn>0)?($ss/$fn):0.0)+$EPS); my $ck='';
    for (my $i=0;$i<$m;$i++) {
      my $yi=$y[$i]; my $zi=is_finite($yi)?f32_round(($yi/$denom)*$gamma[$i%$k]):$yi;
      $z[$i]=$zi; $ck.=pack('VV',canon_f32_bits($yi),canon_f32_bits($zi));
    }
    $hfp->add($ck);
    for (my $j=0;$j<$k;$j++) { my $zj=$z[$j%$m]; $x[$j]=$zj if is_finite($zj); }
    $ti+=$ic; $tn+=$nc;
  }
  my $final=sha256_hex(pack('VVVQ<Q<V',$m,$k,$iters,$ti,$tn,canon_f32_bits(f32_from_bits(0x7fc01234))).$hfp->digest);
  return ($m,'EXACT',$final,"m=$m,k=$k,iters=$iters,inf=$ti,nan=$tn,ftz=0,fma=off");
}

# ============================================================================
# M05: Compress::Zlib Round-Trip + CRC32C (stdlib)
# ============================================================================
my @M05_TPL = (
  "[INFO] svc=crucible seq=0000 op=sync ok\n","[WARN] retry=1 backoff_ms=12 node=a64\n",
  "[DATA] key=alpha val=1024 crc=ok\n","GET /v2/status HTTP/1.1\r\nHost: aien\r\n\r\n",
  "the quick brown fox jumps over the lazy dog.\n","omega pure seeded systems language benchmark\n",
  "[METRICS] p50=1.2 p95=2.4 p99=3.8 rss=12\n","0123456789abcdef0123456789abcdef\n"
);
sub run_m05 {
  my ($seed,$profile)=@_;
  my $sb=($profile eq 'quick')?65536:(($profile eq 'stress')?16777216:1048576);
  my $mut=($MUTANT_MOD eq 'M05')?1:0;
  my $rng=make_rng(mod_seed($seed,5));
  my $lt=int(($sb*40)/100); my $lb=int(($sb*30)/100); my $lr=$sb-$lt-$lb;
  my $src='';
  while (length($src)<$lt) { my $t=$M05_TPL[$rng->()&7]; my $rem=$lt-length($src); $src.=(length($t)>$rem)?substr($t,0,$rem):$t; }
  my ($ts,$bg)=(1700000000,0);
  while ($bg<$lb) {
    $ts=($ts+1+($rng->()&3))&0xffffffff; my $sid=$rng->()&15; my $val=(1000+($rng->()&63))&0xffffffff;
    my $rec=pack('V4',$ts,$sid,$val,($sid&3)?0x01020304:0); my $rem=$lb-$bg;
    if (16>$rem){$src.=substr($rec,0,$rem);$bg+=$rem;}else{$src.=$rec;$bg+=16;}
  }
  my $rg=0;
  while ($rg<$lr) { my $w=pack('Q<',$rng->()); my $rem=$lr-$rg; if(8>$rem){$src.=substr($w,0,$rem);$rg+=$rem;}else{$src.=$w;$rg+=8;} }
  my $comp=$mut?$src:compress($src,6);
  my $dst=$mut?$src:uncompress($comp);
  my $cs=crc32c_bytes($src); my $cd=defined($dst)?crc32c_bytes($dst):0;
  my $mok=(defined($dst)&&$dst eq $src&&$cs==$cd)?1:0;
  my $rok=(length($comp)*100<=$sb*68)?1:0;
  my $st=!$mok?'DISQUALIFIED_CHEAT':(!$rok?'DISQUALIFIED_RATIO':'EXACT');
  my $final=sha256_hex(pack('Q<VVCC',$sb,$cs,$cd,$mok,$rok).sha256($dst//''));
  return ($sb,$st,$final,sprintf('src=%d,comp=%d,ratio=%.4f,crc32c=%08x',$sb,length($comp),length($comp)/$sb,$cs));
}

# ============================================================================
# M06: RFC 8439 ChaCha20-Poly1305 AEAD (using Digest::SHA)
# ============================================================================
sub chacha20_block {
  my ($kw,$ctr,$nw)=@_;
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
  return pack('V16',($x0+$s0)&0xffffffff,($x1+$s1)&0xffffffff,($x2+$s2)&0xffffffff,($x3+$s3)&0xffffffff,
    ($x4+$s4)&0xffffffff,($x5+$s5)&0xffffffff,($x6+$s6)&0xffffffff,($x7+$s7)&0xffffffff,
    ($x8+$s8)&0xffffffff,($x9+$s9)&0xffffffff,($x10+$s10)&0xffffffff,($x11+$s11)&0xffffffff,
    ($x12+$s12)&0xffffffff,($x13+$s13)&0xffffffff,($x14+$s14)&0xffffffff,($x15+$s15)&0xffffffff);
}
sub chacha20_xor {
  my ($kw,$ctr,$nw,$d)=@_; my $n=length($d); return '' unless $n; my ($o,$off)=('',0);
  while ($off<$n) { my $b=chacha20_block($kw,$ctr++,$nw); my $t=$n-$off; $t=64 if $t>64; $o.=substr($d,$off,$t)^substr($b,0,$t); $off+=$t; }
  return $o;
}
sub poly1305_mac {
  use integer;
  my ($k32,$m)=@_; my ($t0,$t1,$t2,$t3,$p0,$p1,$p2,$p3)=unpack('V8',$k32);
  my $r0=$t0&0x3ffffff; my $r1=(($t0>>26)|($t1<<6))&0x3ffff03; my $r2=(($t1>>20)|($t2<<12))&0x3ffc0ff;
  my $r3=(($t2>>14)|($t3<<18))&0x3f03fff; my $r4=($t3>>8)&0x00fffff;
  my ($s1,$s2,$s3,$s4)=($r1*5,$r2*5,$r3*5,$r4*5); my ($h0,$h1,$h2,$h3,$h4)=(0,0,0,0,0);
  my ($n,$off)=(length($m),0);
  while ($off<$n) {
    my $rem=$n-$off; my ($blk,$hi);
    if ($rem>=16){$blk=substr($m,$off,16);$hi=1<<24;$off+=16;}else{$blk=substr($m,$off)."\1".("\0"x(15-$rem));$hi=0;$off=$n;}
    my ($m0,$m1,$m2,$m3)=unpack('V4',$blk);
    $h0+=$m0&0x3ffffff; $h1+=(($m0>>26)|($m1<<6))&0x3ffffff; $h2+=(($m1>>20)|($m2<<12))&0x3ffffff;
    $h3+=(($m2>>14)|($m3<<18))&0x3ffffff; $h4+=($m3>>8)|$hi;
    my $d0=$h0*$r0+$h1*$s4+$h2*$s3+$h3*$s2+$h4*$s1; my $d1=$h0*$r1+$h1*$r0+$h2*$s4+$h3*$s3+$h4*$s2;
    my $d2=$h0*$r2+$h1*$r1+$h2*$r0+$h3*$s4+$h4*$s3; my $d3=$h0*$r3+$h1*$r2+$h2*$r1+$h3*$r0+$h4*$s4;
    my $d4=$h0*$r4+$h1*$r3+$h2*$r2+$h3*$r1+$h4*$r0;
    my $c=$d0>>26;$h0=$d0&0x3ffffff;$d1+=$c; $c=$d1>>26;$h1=$d1&0x3ffffff;$d2+=$c;
    $c=$d2>>26;$h2=$d2&0x3ffffff;$d3+=$c; $c=$d3>>26;$h3=$d3&0x3ffffff;$d4+=$c;
    $c=$d4>>26;$h4=$d4&0x3ffffff;$h0+=$c*5; $c=$h0>>26;$h0&=0x3ffffff;$h1+=$c;
  }
  my $c=$h1>>26;$h1&=0x3ffffff;$h2+=$c; $c=$h2>>26;$h2&=0x3ffffff;$h3+=$c;
  $c=$h3>>26;$h3&=0x3ffffff;$h4+=$c; $c=$h4>>26;$h4&=0x3ffffff;$h0+=$c*5; $c=$h0>>26;$h0&=0x3ffffff;$h1+=$c;
  my $g0=$h0+5;$c=$g0>>26;$g0&=0x3ffffff; my $g1=$h1+$c;$c=$g1>>26;$g1&=0x3ffffff;
  my $g2=$h2+$c;$c=$g2>>26;$g2&=0x3ffffff; my $g3=$h3+$c;$c=$g3>>26;$g3&=0x3ffffff;
  my $g4=$h4+$c-(1<<26); my $mk=($g4<0)?0:-1; my $nm=(~$mk);
  $h0=($h0&$nm)|($g0&$mk);$h1=($h1&$nm)|($g1&$mk);$h2=($h2&$nm)|($g2&$mk);$h3=($h3&$nm)|($g3&$mk);$h4=($h4&$nm)|($g4&$mk);
  my $f0=($h0|($h1<<26))&0xffffffff; my $f1=(($h1>>6)|($h2<<20))&0xffffffff;
  my $f2=(($h2>>12)|($h3<<14))&0xffffffff; my $f3=(($h3>>18)|($h4<<8))&0xffffffff;
  my $a=$f0+$p0;$f0=$a&0xffffffff; $a=$f1+$p1+($a>>32);$f1=$a&0xffffffff;
  $a=$f2+$p2+($a>>32);$f2=$a&0xffffffff; $a=$f3+$p3+($a>>32);$f3=$a&0xffffffff;
  return pack('V4',$f0,$f1,$f2,$f3);
}
sub aead_pad16 { my $r=length($_[0])&15; return $r?("\0"x(16-$r)):''; }
sub ct_eq16 { my ($a,$b)=@_; return 0 if length($a)!=16||length($b)!=16; my $d=0; $d|=ord(substr($a,$_,1))^ord(substr($b,$_,1)) for(0..15); return $d==0; }
sub aead_enc { my($kw,$n,$a,$p)=@_; my @nw=unpack('V3',$n); my $otk=substr(chacha20_block($kw,0,\@nw),0,32); my $ct=chacha20_xor($kw,1,\@nw,$p); return ($ct,poly1305_mac($otk,$a.aead_pad16($a).$ct.aead_pad16($ct).pack('Q<Q<',length($a),length($ct)))); }
sub aead_dec { my($kw,$n,$a,$c,$tg,$sk)=@_; my @nw=unpack('V3',$n); unless($sk){ my $otk=substr(chacha20_block($kw,0,\@nw),0,32); return undef unless ct_eq16(poly1305_mac($otk,$a.aead_pad16($a).$c.aead_pad16($c).pack('Q<Q<',length($a),length($c))),$tg); } return chacha20_xor($kw,1,\@nw,$c); }
sub flip_bit { my($s,$i,$b)=@_; my $c=$s; substr($c,$i,1,chr(ord(substr($s,$i,1))^(1<<$b))); return $c; }

sub run_m06 {
  my ($seed,$profile)=@_;
  my ($nm,$ml)=(4096,1024);
  if ($profile eq 'quick'){($nm,$ml)=(256,256);} elsif ($profile eq 'stress'){($nm,$ml)=(32768,4096);}
  my $mut=($MUTANT_MOD eq 'M06')?1:0; my $rng=make_rng(mod_seed($seed,6));
  my @kw=unpack('V8',pack('Q<4',$rng->(),$rng->(),$rng->(),$rng->()));
  my $fill=sub { my $n=$_[0]; return '' unless $n; my $s=''; while(length($s)<$n){my $w=pack('Q<',$rng->());my $r=$n-length($s);$s.=($r<8)?substr($w,0,$r):$w;} return $s; };
  my $ha=Digest::SHA->new(256); my @sv;
  for (my $i=0;$i<$nm;$i++) {
    my $n=pack('VQ<',$i,$rng->()); my $a=$fill->(16+($i%49)); my $p=$fill->((($i%32)==0)?0:$ml);
    my ($c,$tg)=aead_enc(\@kw,$n,$a,$p); my $d=aead_dec(\@kw,$n,$a,$c,$tg,0);
    return ($nm,'DISQUALIFIED_BAD_MAC','0'x64,'err=rt') unless defined($d)&&$d eq $p;
    $ha->add(sha256($c.$tg)); push @sv,[$n,$a,$c,$tg];
  }
  my ($br,$ba)=(0,0);
  for (my $t=0;$t<100;$t++) {
    my $mi=($t>=30&&$t<70)?(($t%$nm)|1):($t%$nm);
    my ($n,$a,$c,$tg)=@{$sv[$mi]};
    if ($t<30){$a=flip_bit($a,$t%length($a),$t%8);} elsif ($t<70){$c=flip_bit($c,$t%length($c),$t%8);} else{$tg=flip_bit($tg,$t%16,$t%8);}
    if (defined aead_dec(\@kw,$n,$a,$c,$tg,$mut)) { $ba++; } else { $br++; }
  }
  my $final=sha256_hex(pack('V4',$nm,$ml,$br,$ba).$ha->digest);
  return ($nm,($br==100&&$ba==0)?'EXACT':'DISQUALIFIED_BAD_MAC',$final,"msgs=$nm,len=$ml,tamper_rej=$br/100,ct=NOT_RUN");
}

# ============================================================================
# M07: Multi-Core Work-Stealing via threads + threads::shared (mutex-locked)
# ============================================================================
sub m07_work_item {
  my $h=(do {
    use integer; my $x=$_[0];
    for (my $r=0;$r<256;$r++) {
      my $z=$x^($r*$C_GAMMA);
      $z=($z^(($z>>30)&0x00000003ffffffff))*$C_M1;
      $z=($z^(($z>>27)&0x0000001fffffffff))*$C_M2;
      $x=($z^(($z>>31)&0x00000001ffffffff));
    }
    $x;
  }) & $M64;
  return ($h,$h&1023);
}

sub run_m07 {
  my ($seed,$profile,$n_threads)=@_;
  my $nt=($profile eq 'quick')?16384:(($profile eq 'stress')?4194304:262144);
  return ($nt,'MISSING_PRIMITIVE(threads_atomics)','0'x64,'reason=no_ithreads') unless $HAS_THREADS;
  my $mut=($MUTANT_MOD eq 'M07')?1:0; my $rng=make_rng(mod_seed($seed,7));
  my @ts; push @ts,$rng->() for (0..$nt-1);
  my $t0=clock_gettime(CLOCK_MONOTONIC);
  my @o1=(0)x$nt; my @h1=(0)x1024;
  for (my $i=0;$i<$nt;$i++) { my ($h,$b)=m07_work_item($ts[$i]); $o1[$i]=$h; $h1[$b]++; }
  my $w1=(clock_gettime(CLOCK_MONOTONIC)-$t0)*1000.0;
  my $T=($n_threads>0)?$n_threads:4;
  my $cur=0; threads::shared::share(\$cur);
  my @hn; threads::shared::share(\@hn); @hn=(0)x1024;
  my @on; threads::shared::share(\@on); @on=(0)x$nt;
  my $t1=clock_gettime(CLOCK_MONOTONIC);
  my @wk;
  for (1..$T) {
    push @wk, threads->create(sub {
      my @lh=(0)x1024; my @lo_arr;
      while (1) {
        my ($lo,$hi); { lock($cur); $lo=$cur; $hi=$lo+256; $hi=$nt if $hi>$nt; $cur=$hi; }
        last if $lo>=$hi;
        my $ix=0;
        for (my $i=$lo;$i<$hi;$i++) { my ($h,$b)=m07_work_item($ts[$i]); $lo_arr[$ix++]=$h; $lh[$b]++; }
        { lock(@on); for (my $k=0;$k<$ix;$k++) { $on[$lo+$k]=$lo_arr[$k]; } }
      }
      if ($mut) { $hn[$_]+=$lh[$_] for (0..1023); }
      else { lock(@hn); $hn[$_]+=$lh[$_] for grep { $lh[$_] } (0..1023); }
    });
  }
  $_->join() for @wk;
  my $wn=(clock_gettime(CLOCK_MONOTONIC)-$t1)*1000.0;
  my $race=$mut?1:0;
  for (0..1023) { $race=1 if $hn[$_]!=$h1[$_]; }
  for (0..$nt-1) { $race=1 if $on[$_]!=$o1[$_]; }
  my $ho=Digest::SHA->new(256); $ho->add(pack('Q<*',@on));
  my $final=sha256_hex(pack('Q<V',$nt,1024).pack('Q<1024',@hn).$ho->digest);
  my $eff=($wn>0)?(($w1/$wn)/$T):1.0;
  return ($nt,$race?'DISQUALIFIED_RACE':'EXACT',$final,sprintf('tasks=%d,threads=%d,wall_1t_ms=%.2f,wall_nt_ms=%.2f,scaling_eff=%.3f,sync=mutex_threads_shared',$nt,$T,$w1,$wn,$eff));
}

# ============================================================================
# M08: Fragmented OS & Loopback I/O (Socket / IO::Pipe + Atomic Rename)
# ============================================================================
sub run_m08 {
  my ($seed,$profile,$io_mode,$fsync_mode)=@_;
  my $sb=($profile eq 'quick')?65536:(($profile eq 'stress')?16777216:1048576);
  my $mut=($MUTANT_MOD eq 'M08')?1:0; my $rng=make_rng(mod_seed($seed,8));
  my $buf=''; while(length($buf)<$sb){my $w=pack('Q<',$rng->());my $r=$sb-length($buf);$buf.=($r<8)?substr($w,0,$r):$w;}
  my @CH=(1,3,5,7,13,17,29,31); my $rb=''; my $pr=0;
  if ($io_mode eq 'pipe') {
    my $pipe=IO::Pipe->new(); my $pid=fork(); die "fork: $!" unless defined $pid;
    if ($pid==0) {
      $pipe->writer(); my ($off,$ci)=(0,0);
      while ($off<$sb) { my $sz=$CH[$ci++&7]; $sz=$sb-$off if $off+$sz>$sb; my $w=syswrite($pipe,$buf,$sz,$off); next if !defined($w)&&$!{EINTR}; last unless defined($w)&&$w>0; $off+=$w; }
      close($pipe); POSIX::_exit(0);
    }
    $pipe->reader();
    while (1) { my $t=''; my $r=sysread($pipe,$t,4096); next if !defined($r)&&$!{EINTR}; last unless defined($r)&&$r>0; $pr++ if $r<($sb-length($rb)); $rb.=$t; }
    close($pipe); waitpid($pid,0);
  } else {
    socket(my $srv,AF_INET,SOCK_STREAM,0) or return ($sb,'DISQUALIFIED_IO','0'x64,'err=sock');
    setsockopt($srv,SOL_SOCKET,SO_REUSEADDR,1);
    bind($srv,pack_sockaddr_in(0,INADDR_LOOPBACK)) or return ($sb,'DISQUALIFIED_IO','0'x64,'err=bind');
    listen($srv,1) or return ($sb,'DISQUALIFIED_IO','0'x64,'err=listen');
    my ($port)=unpack_sockaddr_in(getsockname($srv));
    my $pid=fork(); die "fork: $!" unless defined $pid;
    if ($pid==0) {
      close($srv); socket(my $cli,AF_INET,SOCK_STREAM,0) or POSIX::_exit(1);
      connect($cli,pack_sockaddr_in($port,INADDR_LOOPBACK)) or POSIX::_exit(1);
      my ($off,$ci)=(0,0);
      while ($off<$sb) { my $sz=$CH[$ci++&7]; $sz=$sb-$off if $off+$sz>$sb; my $w=syswrite($cli,$buf,$sz,$off); next if !defined($w)&&$!{EINTR}; last unless defined($w)&&$w>0; $off+=$w; }
      close($cli); POSIX::_exit(0);
    }
    accept(my $cn,$srv) or return ($sb,'DISQUALIFIED_IO','0'x64,'err=accept');
    while (1) { my $t=''; my $r=sysread($cn,$t,4096); next if !defined($r)&&$!{EINTR}; last unless defined($r)&&$r>0; $pr++ if $r<($sb-length($rb)); $rb.=$t; }
    close($cn); close($srv); waitpid($pid,0);
  }
  $rb=substr($rb,0,$sb-1) if $mut&&length($rb)>0;
  my $sh=sprintf('%016x',$seed);
  my $tp="/tmp/crucible_v2_m08_perls_${sh}_$$.tmp"; my $fp="/tmp/crucible_v2_m08_perls_${sh}_$$.dat";
  sysopen(my $wf,$tp,O_WRONLY|O_CREAT|O_TRUNC,0600) or return ($sb,'DISQUALIFIED_IO','0'x64,'err=open');
  my $off=0; while ($off<$sb) { my $sz=4096; $sz=$sb-$off if $off+$sz>$sb; my $w=syswrite($wf,$buf,$sz,$off); next if !defined($w)&&$!{EINTR}; last unless defined($w)&&$w>0; $off+=$w; }
  $wf->sync() if $fsync_mode eq 'on'; close($wf);
  rename($tp,$fp) or return ($sb,'DISQUALIFIED_IO','0'x64,'err=rename');
  my @st_b=stat($fp); my $sok=(@st_b && -f $fp && $st_b[7]==$sb)?1:0;
  my $fb=''; if (sysopen(my $rf,$fp,O_RDONLY)) { while(1){my $t='';my $r=sysread($rf,$t,4096);last unless $r;$fb.=$t;} close($rf); }
  unlink($fp);
  my $ok=(length($rb)==$sb && $rb eq $buf && $fb eq $buf && $sok)?1:0;
  my $final=sha256_hex(pack('Q<',$sb).sha256($rb).sha256($fb).pack('C',$sok));
  return ($sb,$ok?'EXACT':'DISQUALIFIED_IO',$final,"bytes=$sb,io=$io_mode,fsync=$fsync_mode,partial_reads=$pr,chunks=odd_prime");
}

# ============================================================================
# M09: Built-in Perl Regex Engine & ReDoS Guard (stdlib)
# ============================================================================
sub run_m09 {
  my ($seed,$profile)=@_;
  my ($nl,$rn)=(4096,32);
  if ($profile eq 'quick'){($nl,$rn)=(256,24);} elsif ($profile eq 'stress'){($nl,$rn)=(32768,64);}
  my $mut=($MUTANT_MOD eq 'M09')?1:0; my $rng=make_rng(mod_seed($seed,9));
  my @lv=('INFO','WARN','ERR','DBG'); my @us=('alice','bob','carol','dave');
  my @ps=(
    qr/ERR|WARN/, qr/user=(alice|carol)/, qr/code=5[0-9][0-9]/, qr{/api/v[12]/[a-z]+},
    qr/ms=[1-9][0-9]{2,3}/, qr/^[A-Z]+ /, qr/(INFO|DBG).*code=200/, qr/([a-z0-9]+)=([0-9]+)/
  );
  my $bits=''; my $tot=0;
  for (my $i=0;$i<$nl;$i++) {
    my $l=$lv[$rng->()&3]; my $u=$us[$rng->()&3]; my $co=100+u64_mod($rng->(),500);
    my $v=1+($rng->()&1); my $pl=4+u64_mod($rng->(),5); my $sl='';
    $sl.=chr(97+u64_mod($rng->(),26)) for (1..$pl); my $ms=u64_mod($rng->(),10000);
    my $line="$l user=$u code=$co path=/api/v$v/$sl ms=$ms"; my $b=0;
    for my $p (0..7) { if ($line =~ $ps[$p]) { $b|=(1<<$p); $tot++; } }
    $bits.=chr($b);
  }
  my @rp=(qr/^(a+)+b$/,qr/^((a|aa)+)+b$/,qr/^(a|a?)+b$/,qr/^([a-zA-Z]+)*$/);
  my @ri=(('a'x$rn).'c',('a'x$rn).'c',('a'x$rn).'c',('a'x$rn).'!');
  my $rh=int($rn/2); my @rhin=(('a'x$rh).'c',('a'x$rh).'c',('a'x$rh).'c',('a'x$rh).'!');
  my $th0=clock_gettime(CLOCK_MONOTONIC);
  for my $k (0..3) { my $x=$rhin[$k]=~$rp[$k]; }
  my $th_ms=(clock_gettime(CLOCK_MONOTONIC)-$th0)*1000.0;
  my $t0=clock_gettime(CLOCK_MONOTONIC);
  my @rr=map { ($ri[$_]=~$rp[$_])?1:0 } (0..3);
  my $rms=(clock_gettime(CLOCK_MONOTONIC)-$t0)*1000.0;
  my $tr=$rms/(($th_ms>0.01)?$th_ms:0.01);
  my $lim=($profile eq 'quick')?250:(($profile eq 'stress')?1000:500);
  my $st=(!$mut&&$rms<=$lim&&!$rr[0]&&!$rr[1]&&!$rr[2]&&!$rr[3])?'EXACT':'DISQUALIFIED_REDOS';
  my $final=sha256_hex(pack('VV',$nl,$rn).$bits.pack('C4',@rr));
  return ($nl,$st,$final,sprintf('lines=%d,redos_n=%d,redos_ms=%.3f,t_ratio=%.3f,matches=%d',$nl,$rn,$rms,$tr,$tot));
}

# ============================================================================
# M10: Math::BigInt 256-Bit Modular Arithmetic (stdlib)
# ============================================================================
sub bi_from_u64x4_mb {
  my ($w0,$w1,$w2,$w3)=@_;
  my $hex=sprintf('%016x%016x%016x%016x',$w3,$w2,$w1,$w0);
  return Math::BigInt->from_hex($hex);
}
sub bi_to_le32_mb {
  my ($x)=@_; my $h=$x->to_hex(); $h=~s/^0x//i;
  $h=('0'x(64-length($h))).$h if length($h)<64;
  $h=substr($h,-64) if length($h)>64;
  return scalar reverse(pack('H*',$h));
}
sub run_m10 {
  my ($seed,$profile)=@_;
  my $n_ops=($profile eq 'quick')?64:(($profile eq 'stress')?4096:512);
  my $mut=($MUTANT_MOD eq 'M10')?1:0; my $rng=make_rng(mod_seed($seed,10));
  my $P=Math::BigInt->from_hex('7FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFED');
  my $N=Math::BigInt->from_hex('FFFFFFFFFFFFFFFFFFFFFFFFFFFFFEB400000000000000000000000000006B73');
  my $D=Math::BigInt->from_hex('9B7A64859B7A64859B7A64859B7A63BAC1CB3E34C1CB3E34C1CB3E34C1CB8041');
  my $E=Math::BigInt->new(65537);
  my $Z=Math::BigInt->bzero(); my $O=Math::BigInt->bone(); my $T=Math::BigInt->new(2);
  my $TH=Math::BigInt->new(3); my $F42=Math::BigInt->new(42);
  my $PM1=$P->copy->bsub($O); my $PM2=$P->copy->bsub($T);
  my $ok=0;
  $ok++ if $Z->copy->bmodpow($Z,$P)->beq($O) && $Z->copy->bmodpow($O,$P)->beq($Z) && $Z->copy->bmodpow($E,$N)->beq($Z);
  $ok++ if $O->copy->bmodpow($PM2,$P)->beq($O) && $PM1->copy->bmodpow($T,$P)->beq($O) && $PM1->copy->bmodpow($TH,$P)->beq($PM1);
  $ok++ if $PM1->copy->badd($T)->bmod($P)->beq($O) && $Z->copy->bsub($O)->bmod($P)->beq($PM1) && $PM1->copy->bmul($PM1)->bmod($P)->beq($O);
  $ok++ if $F42->copy->bmodpow($E,$N)->bmodpow($D,$N)->beq($F42);
  return ($n_ops,'DISQUALIFIED_CHEAT','0'x64,"ops=$n_ops,edge_ok=$ok/4,mod_bits=256") unless $ok==4;
  my $hb=Digest::SHA->new(256);
  for (my $i=0;$i<$n_ops;$i++) {
    my $a=bi_from_u64x4_mb($rng->(),$rng->(),$rng->(),$rng->())->bmod($P);
    my $e=bi_from_u64x4_mb($rng->(),$rng->(),$rng->(),$rng->());
    my $em=$e->copy->bmod($P);
    my $ra=$a->copy->badd($em)->bmod($P);
    my $rs=$a->copy->bsub($em)->bmod($P);
    my $rm=$a->copy->bmul($em)->bmod($P);
    $rm->badd($O)->bmod($P) if $mut && $i==0;
    my $rp=$a->copy->bmodpow($e,$P);
    if (($i%8)==0 && !$a->is_zero) {
      my $inv=$a->copy->bmodpow($PM2,$P);
      return ($n_ops,'DISQUALIFIED_CHEAT','0'x64,'err=fermat') unless $a->copy->bmul($inv)->bmod($P)->beq($O);
    }
    if (($i%4)==0) {
      my $m=$a->copy->bmod($N); my $c=$m->copy->bmodpow($E,$N); my $p=$c->copy->bmodpow($D,$N);
      return ($n_ops,'DISQUALIFIED_CHEAT','0'x64,'err=rsa') unless $p->beq($m);
      $hb->add(bi_to_le32_mb($c));
    }
    $hb->add(bi_to_le32_mb($ra).bi_to_le32_mb($rs).bi_to_le32_mb($rm).bi_to_le32_mb($rp));
  }
  my $final=sha256_hex(pack('VV',$n_ops,$ok).$hb->digest);
  return ($n_ops,'EXACT',$final,"ops=$n_ops,edge_ok=$ok/4,mod_bits=256");
}

# ============================================================================
# M11: Mini SQL Engine (3VL NULL semantics, using Digest::SHA)
# ============================================================================
sub opt_i64 { return defined($_[0]) ? pack('Cq<',0,$_[0]) : pack('Cq<',1,0); }
sub run_m11 {
  my ($seed,$profile)=@_; my ($nc,$no)=(4096,131072);
  if ($profile eq 'quick'){($nc,$no)=(256,4096);} elsif ($profile eq 'stress'){($nc,$no)=(32768,1048576);}
  my $mut=($MUTANT_MOD eq 'M11')?1:0; my $rng=make_rng(mod_seed($seed,11));
  my (@ct,@cc);
  for (my $i=0;$i<$nc;$i++) { $ct[$i]=$rng->()&3; $cc[$i]=u64_mod($rng->(),12); $rng->() unless u64_mod($rng->(),10)==0; }
  my (@oc,@or,@oa,@os);
  for (my $i=0;$i<$no;$i++) {
    my $cid=u64_mod($rng->(),$nc); $cid=$nc+999 if ($i%101)==0;
    $oc[$i]=$cid; $or[$i]=$rng->()&7;
    $oa[$i]=(u64_mod($rng->(),8)==0)?($mut?0:undef):(u64_mod($rng->(),20001)-2000);
    $os[$i]=$rng->()&3;
  }
  my $buf=''; my @q1;
  for (my $i=0;$i<$no;$i++) {
    next unless $os[$i]==1||$os[$i]==2; my $r=$or[$i]; $q1[$r]//=[0,0,undef,undef,undef];
    my $g=$q1[$r]; $g->[0]++; my $a=$oa[$i];
    if (defined $a) { $g->[1]++; $g->[2]=defined($g->[2])?($g->[2]+$a):$a; $g->[3]=$a if !defined($g->[3])||$a<$g->[3]; $g->[4]=$a if !defined($g->[4])||$a>$g->[4]; }
  }
  my @q1k=grep { defined $q1[$_] } (0..7);
  $buf.=pack('V',scalar(@q1k));
  for my $r (@q1k) { my $g=$q1[$r]; $buf.=pack('CQ<Q<',$r,$g->[0],$g->[1]).opt_i64($g->[2]).opt_i64($g->[3]).opt_i64($g->[4]); }
  my @q2;
  for (my $i=0;$i<$no;$i++) { my ($a,$c)=($oa[$i],$oc[$i]); next unless defined($a)&&$a>0&&$c<$nc; my $k=$cc[$c]*4+$ct[$c]; $q2[$k]//=[$cc[$c],$ct[$c],0,0]; $q2[$k][2]++; $q2[$k][3]+=$a; }
  my @q2r=sort { ($b->[3]<=>$a->[3])||($a->[0]<=>$b->[0])||($a->[1]<=>$b->[1]) } grep { defined } @q2;
  $buf.=pack('V',scalar(@q2r)); $buf.=pack('CCQ<q<',@$_) for @q2r;
  my @cs=(undef)x$nc;
  for (my $i=0;$i<$no;$i++) { next unless $os[$i]==1&&$oc[$i]<$nc&&defined($oa[$i]); my $c=$oc[$i]; $cs[$c]=defined($cs[$c])?($cs[$c]+$oa[$i]):$oa[$i]; }
  my @q3r=sort { ($b->[1]<=>$a->[1])||($a->[0]<=>$b->[0]) } map { [$_,defined($cs[$_])?$cs[$_]:-1] } (0..$nc-1);
  my $q3n=(@q3r<128)?scalar(@q3r):128; $buf.=pack('V',$q3n); $buf.=pack('Vq<',@{$q3r[$_]}) for (0..$q3n-1);
  my @idx=sort { my($ai,$aj)=($oa[$a],$oa[$b]); return 1 if !defined($ai)&&defined($aj); return -1 if defined($ai)&&!defined($aj); return $aj<=>$ai if defined($ai)&&defined($aj)&&$ai!=$aj; return $a<=>$b; } (0..$no-1);
  my $q4n=(@idx<256)?scalar(@idx):256; $buf.=pack('V',$q4n);
  $buf.=pack('Q<C',$idx[$_],$or[$idx[$_]]).opt_i64($oa[$idx[$_]]) for (0..$q4n-1);
  return ($no,'EXACT',sha256_hex($buf),"cust=$nc,ord=$no,q1=".scalar(@q1k).",q2=".scalar(@q2r).",q3=$q3n,q4=$q4n");
}

# ============================================================================
# M12: Deterministic Cooperative Async Event Loop
# ============================================================================
sub run_m12 {
  my ($seed,$profile)=@_; my ($nt,$nc)=(32768,128);
  if ($profile eq 'quick'){($nt,$nc)=(4096,32);} elsif ($profile eq 'stress'){($nt,$nc)=(100000,512);}
  my $mut=($MUTANT_MOD eq 'M12')?1:0; my $rng=make_rng(mod_seed($seed,12));
  my (@role,@chof,@d1,@d2,@pay,@step,@got);
  for (my $i=0;$i<$nt;$i++) { $role[$i]=$i&1; $chof[$i]=($i>>1)%$nc; $d1[$i]=1+($rng->()&31); $d2[$i]=1+($rng->()&15); $pay[$i]=$rng->(); $step[$i]=0; $got[$i]=0; }
  my @cbuf=map{[]}(0..$nc-1); my @csw=map{[]}(0..$nc-1); my @crw=map{[]}(0..$nc-1);
  my (@ht,@hid);
  my $hp=sub { my($tk,$tid)=@_; my $i=@ht; push @ht,$tk; push @hid,$tid; while($i>0){my $p=($i-1)>>1; last unless $ht[$i]<$ht[$p]||($ht[$i]==$ht[$p]&&$hid[$i]<$hid[$p]); ($ht[$i],$ht[$p])=($ht[$p],$ht[$i]); ($hid[$i],$hid[$p])=($hid[$p],$hid[$i]); $i=$p;} };
  my $ho=sub { my($tk,$tid)=($ht[0],$hid[0]); my($lt,$li)=(pop @ht,pop @hid); my $sz=@ht; if($sz>0){$ht[0]=$lt;$hid[0]=$li;my $i=0;while(1){my($l,$r,$sm)=($i*2+1,$i*2+2,$i);$sm=$l if $l<$sz&&($ht[$l]<$ht[$sm]||($ht[$l]==$ht[$sm]&&$hid[$l]<$hid[$sm]));$sm=$r if $r<$sz&&($ht[$r]<$ht[$sm]||($ht[$r]==$ht[$sm]&&$hid[$r]<$hid[$sm]));last if $sm==$i;($ht[$i],$ht[$sm])=($ht[$sm],$ht[$i]);($hid[$i],$hid[$sm])=($hid[$sm],$hid[$i]);$i=$sm;}} return ($tk,$tid); };
  $hp->($d1[$_],$_) for (0..$nt-1);
  my ($ct,$cs,$co,$cn)=(0,0,'',0);
  while (@ht) {
    my ($tk,$tid)=$mut?(pop @ht,pop @hid):$ho->(); $ct=$tk;
    if ($step[$tid]==0) {
      my $c=$chof[$tid];
      if ($role[$tid]==0) {
        if (@{$crw[$c]}&&!@{$cbuf[$c]}){my $rw=shift @{$crw[$c]};$got[$rw]=$pay[$tid];$step[$rw]=2;$hp->($ct+$d2[$rw],$rw);$step[$tid]=2;$hp->($ct+$d2[$tid],$tid);}
        elsif (@{$cbuf[$c]}<8){push @{$cbuf[$c]},$pay[$tid];$step[$tid]=2;$hp->($ct+$d2[$tid],$tid);}
        else {push @{$csw[$c]},$tid;}
      } else {
        if (@{$cbuf[$c]}){$got[$tid]=shift @{$cbuf[$c]};$step[$tid]=2;$hp->($ct+$d2[$tid],$tid); if(@{$csw[$c]}){my $sw=shift @{$csw[$c]};push @{$cbuf[$c]},$pay[$sw];$step[$sw]=2;$hp->($ct+$d2[$sw],$sw);}}
        elsif (@{$csw[$c]}){my $sw=shift @{$csw[$c]};$got[$tid]=$pay[$sw];$step[$tid]=2;$hp->($ct+$d2[$tid],$tid);$step[$sw]=2;$hp->($ct+$d2[$sw],$sw);}
        else {push @{$crw[$c]},$tid;}
      }
    } else { $cn++; $co.=pack('V',$tid); $cs=u64_add($cs,$role[$tid]==0?$pay[$tid]:$got[$tid]); }
  }
  my $dl=($cn!=$nt)?1:0;
  return ($nt,(!$dl&&!$mut)?'EXACT':'DISQUALIFIED_CHEAT',sha256_hex(pack('VVQ<Q<',$nt,$nc,$ct,$cs).sha256($co)),"tasks=$nt,ch=$nc,final_tick=$ct,deadlock=$dl");
}

# ============================================================================
# M13: Mini Compiler Pass (cruc-expr v1, using Digest::SHA)
# ============================================================================
my ($E_OK,$E_TYPE,$E_UNDEF,$E_REDECL,$E_DIV0,$E_SYN)=(0,1,2,3,4,5);
sub m13_tok {
  my ($s)=@_; my @t; pos($s)=0;
  while (pos($s)<length($s)) {
    next if $s=~/\G[ \t\r\n]+/gc;
    if    ($s=~/\G(\d+)(i)?/gc) { push @t,['NUM',int($1),$2?'i64':'u64']; }
    elsif ($s=~/\G([A-Za-z_][A-Za-z0-9_]*)/gc) { push @t,['ID',$1]; }
    elsif ($s=~/\G(\|\||&&|==|!=|<=|>=|[=:;(){}+\-*\/%<>!])/gc) { push @t,[$1,$1]; }
    else  { return undef; }
  }
  push @t,['EOF','']; return \@t;
}
sub m13_compile {
  my ($s,$skip_if)=@_; my $toks=m13_tok($s); return (undef,$E_SYN) unless $toks;
  my ($pos,$err,$bcl,$nslot)=(0,$E_OK,0,0); my @bc; my @sc=({});
  my $emit=sub { push @bc,$_[0]; $bcl+=length($_[0]); return $#bc; };
  my $eat=sub { return $toks->[$pos++] if $toks->[$pos][0] eq $_[0]; return undef; };
  my $find=sub { for (my $i=$#sc;$i>=0;$i--) { return $sc[$i]{$_[0]} if exists $sc[$i]{$_[0]}; } return undef; };
  my $p_expr;
  my $p_pri=sub {
    my $t=$toks->[$pos];
    if ($t->[0] eq 'NUM'){$pos++;$emit->(pack('CQ<',1,$t->[1]));return($t->[2],$t->[1]==0);}
    elsif ($t->[0] eq 'ID'&&($t->[1] eq 'true'||$t->[1] eq 'false')){$pos++;$emit->(pack('CQ<',1,$t->[1] eq 'true'?1:0));return('bool',0);}
    elsif ($t->[0] eq 'ID'){$pos++;my $v=$find->($t->[1]);unless($v){$err=$E_UNDEF;return(undef,0);}$emit->(pack('Cv',2,$v->[1]));return($v->[0],0);}
    elsif ($t->[0] eq '('){$pos++;my($ty,$iz)=$p_expr->();return(undef,0) if $err;unless($eat->(')')){$err=$E_SYN;return(undef,0);}return($ty,$iz);}
    $err=$E_SYN;return(undef,0);
  };
  my $p_un; $p_un=sub {
    my $t=$toks->[$pos];
    if ($t->[0] eq '!'){$pos++;my($ty)=$p_un->();return(undef,0) if $err;if($ty ne 'bool'){$err=$E_TYPE;return(undef,0);}$emit->("\x0a");return('bool',0);}
    elsif ($t->[0] eq '-'){$pos++;$emit->(pack('CQ<',1,0));my($ty)=$p_un->();return(undef,0) if $err;if($ty ne 'i64'){$err=$E_TYPE;return(undef,0);}$emit->("\x05");return('i64',0);}
    return $p_pri->();
  };
  my $p_mul=sub { my($lt,$lz)=$p_un->();return(undef,0) if $err; while($toks->[$pos][0]=~/\A[*\/%]\z/){my $op=$toks->[$pos++][0];my($rt,$rz)=$p_un->();return(undef,0) if $err;if($lt ne $rt||($lt ne 'u64'&&$lt ne 'i64')){$err=$E_TYPE;return(undef,0);}if(($op eq '/'||$op eq '%')&&$rz){$err=$E_DIV0;return(undef,0);}$emit->($op eq '*'?"\x06":($op eq '/'?"\x07":"\x0e"));$lz=0;} return($lt,$lz); };
  my $p_add=sub { my($lt,$lz)=$p_mul->();return(undef,0) if $err; while($toks->[$pos][0] eq '+'||$toks->[$pos][0] eq '-'){my $op=$toks->[$pos++][0];my($rt)=$p_mul->();return(undef,0) if $err;if($lt ne $rt||($lt ne 'u64'&&$lt ne 'i64')){$err=$E_TYPE;return(undef,0);}$emit->($op eq '+'?"\x04":"\x05");$lz=0;} return($lt,$lz); };
  my $p_cmp=sub { my($lt,$lz)=$p_add->();return(undef,0) if $err; while($toks->[$pos][0] eq '<'){$pos++;my($rt)=$p_add->();return(undef,0) if $err;if($lt ne $rt||($lt ne 'u64'&&$lt ne 'i64')){$err=$E_TYPE;return(undef,0);}$emit->("\x08");$lt='bool';$lz=0;} return($lt,$lz); };
  my $p_eq=sub  { my($lt,$lz)=$p_cmp->();return(undef,0) if $err; while($toks->[$pos][0] eq '=='||$toks->[$pos][0] eq '!='){my $op=$toks->[$pos++][0];my($rt)=$p_cmp->();return(undef,0) if $err;if($lt ne $rt){$err=$E_TYPE;return(undef,0);}$emit->("\x09");$emit->("\x0a") if $op eq '!=';$lt='bool';$lz=0;} return($lt,$lz); };
  my $p_and=sub { my($lt,$lz)=$p_eq->();return(undef,0) if $err; while($toks->[$pos][0] eq '&&'){$pos++;my($rt)=$p_eq->();return(undef,0) if $err;if($lt ne 'bool'||$rt ne 'bool'){$err=$E_TYPE;return(undef,0);}$emit->("\x06");$lz=0;} return($lt,$lz); };
  $p_expr=sub   { my($lt,$lz)=$p_and->();return(undef,0) if $err; while($toks->[$pos][0] eq '||'){$pos++;my($rt)=$p_and->();return(undef,0) if $err;if($lt ne 'bool'||$rt ne 'bool'){$err=$E_TYPE;return(undef,0);}$emit->("\x04");$lz=0;} return($lt,$lz); };
  my $p_stmt; $p_stmt=sub {
    my $t=$toks->[$pos];
    if ($t->[0] eq 'ID'&&$t->[1] eq 'let') {
      $pos++; my $id=$eat->('ID') or do{$err=$E_SYN;return;}; $eat->(':') or do{$err=$E_SYN;return;};
      my $ty=$eat->('ID'); if(!$ty||$ty->[1]!~/\A(u64|i64|bool)\z/){$err=$E_SYN;return;}
      $eat->('=') or do{$err=$E_SYN;return;}; my($et)=$p_expr->();return if $err;
      if($et ne $ty->[1]){$err=$E_TYPE;return;} $eat->(';') or do{$err=$E_SYN;return;};
      if(exists $sc[-1]{$id->[1]}){$err=$E_REDECL;return;}
      my $sl=$nslot++; $sc[-1]{$id->[1]}=[$ty->[1],$sl]; $emit->(pack('Cv',3,$sl));
    } elsif ($t->[0] eq 'ID'&&$t->[1] eq 'if') {
      $pos++; $eat->('(') or do{$err=$E_SYN;return;}; my($ct)=$p_expr->();return if $err;
      if(!$skip_if&&$ct ne 'bool'){$err=$E_TYPE;return;}
      $eat->(')') or do{$err=$E_SYN;return;}; $eat->('{') or do{$err=$E_SYN;return;};
      my $ji=$emit->(pack('CV',0x0b,0)); my $ss=$nslot; push @sc,{};
      $p_stmt->() while !$err && $toks->[$pos][0] ne '}' && $toks->[$pos][0] ne 'EOF'; return if $err;
      $eat->('}') or do{$err=$E_SYN;return;}; pop @sc; $nslot=$ss;
      my $he=($toks->[$pos][0] eq 'ID'&&$toks->[$pos][1] eq 'else')?1:0;
      my $jpi=$he?$emit->(pack('CV',0x0c,0)):undef; $bc[$ji]=pack('CV',0x0b,$bcl);
      if ($he) { $pos++; $eat->('{') or do{$err=$E_SYN;return;}; push @sc,{}; $p_stmt->() while !$err&&$toks->[$pos][0] ne '}'&&$toks->[$pos][0] ne 'EOF'; return if $err; $eat->('}') or do{$err=$E_SYN;return;}; pop @sc; $nslot=$ss; $bc[$jpi]=pack('CV',0x0c,$bcl); }
    } elsif ($t->[0] eq 'ID'&&$t->[1] eq 'return') {
      $pos++; my($rt)=$p_expr->();return if $err; if($rt ne 'u64'){$err=$E_TYPE;return;} $eat->(';') or do{$err=$E_SYN;return;}; $emit->("\x0d");
    } else { $err=$E_SYN; }
  };
  $p_stmt->() while !$err && $toks->[$pos][0] ne 'EOF';
  return (undef,$err) if $err;
  return (join('',@bc),$E_OK);
}
sub m13_vm {
  my ($code)=@_; my($n,$ip)=(length($code),0); my(@stk,@sl);
  while ($ip<$n) {
    my $op=ord(substr($code,$ip,1));
    if    ($op==1){push @stk,unpack('Q<',substr($code,$ip+1,8));$ip+=9;}
    elsif ($op==2){push @stk,$sl[unpack('v',substr($code,$ip+1,2))]//0;$ip+=3;}
    elsif ($op==3){$sl[unpack('v',substr($code,$ip+1,2))]=pop @stk;$ip+=3;}
    elsif ($op==4){my $b=pop @stk;my $a=pop @stk;push @stk,u64_add($a,$b);$ip++;}
    elsif ($op==5){my $b=pop @stk;my $a=pop @stk;push @stk,u64_sub($a,$b);$ip++;}
    elsif ($op==6){my $b=pop @stk;my $a=pop @stk;push @stk,u64_mul($a,$b);$ip++;}
    elsif ($op==7){my $b=pop @stk;my $a=pop @stk;push @stk,(u64_divmod($a,$b))[0];$ip++;}
    elsif ($op==8){my $b=pop @stk;my $a=pop @stk;push @stk,($a<$b?1:0);$ip++;}
    elsif ($op==9){my $b=pop @stk;my $a=pop @stk;push @stk,($a==$b?1:0);$ip++;}
    elsif ($op==10){push @stk,((pop @stk)==0?1:0);$ip++;}
    elsif ($op==11){my $t=unpack('V',substr($code,$ip+1,4));my $c=pop @stk;$ip=($c==0)?$t:($ip+5);}
    elsif ($op==12){$ip=unpack('V',substr($code,$ip+1,4));}
    elsif ($op==13){return pop @stk;}
    elsif ($op==14){my $b=pop @stk;my $a=pop @stk;push @stk,u64_mod($a,$b);$ip++;}
    else {return 0;}
  }
  return 0;
}
sub run_m13 {
  my ($seed,$profile)=@_; my($np,$nn)=(2048,128);
  if ($profile eq 'quick'){($np,$nn)=(128,64);} elsif ($profile eq 'stress'){($np,$nn)=(16384,256);}
  my $mut=($MUTANT_MOD eq 'M13')?1:0; my $rng=make_rng(mod_seed($seed,13));
  my ($hbc,$hret)=(Digest::SHA->new(256),Digest::SHA->new(256)); my $bcb=0;
  for (my $i=0;$i<$np;$i++) {
    my $a=u64_mod($rng->(),97)+3; my $b=u64_mod($rng->(),89)+5; my $c=u64_mod($rng->(),41)+1; my $d=u64_mod($rng->(),13)+2;
    my $fl=(($rng->()&1)==0)?'true':'false'; my $sel=$i&3;
    my $src="let x: u64 = $a; let y: u64 = $b; let z: u64 = (x * y) + $c; let k: i64 = ${d}i; let m: i64 = -k + ${c}i; let ok: bool = $fl && (x < y); if (ok && (m != 0i)) { let t: u64 = (z / $d) + (x % $c); return t; } else { let t: u64 = (z + y) * ($sel + 1); return t; }";
    my ($code,$err)=m13_compile($src,$mut); return ($np,'DISQUALIFIED_TYPECHECK','0'x64,'err=valid') if $err;
    $bcb+=length($code); $hbc->add($code); $hret->add(pack('Q<',m13_vm($code)));
  }
  my @ec=(0)x5; my $nr=0; my @exp=($E_TYPE,$E_UNDEF,$E_REDECL,$E_DIV0,$E_SYN);
  for (my $j=0;$j<$nn;$j++) {
    my $cl=$j%5; my $src;
    if($cl==0){$src=(($j&1)==0)?'let a: u64 = 1; let b: i64 = 2i; return a + b;':'if (1) { return 1; } return 0;';}
    elsif($cl==1){$src='return missing_var;';} elsif($cl==2){$src='let a: u64 = 1; let a: u64 = 2; return a;';}
    elsif($cl==3){$src='let a: u64 = 10; return a / 0;';} else{$src='let a: u64 = (1 + 2; return a;';}
    my (undef,$err)=m13_compile($src,$mut); if($err==$exp[$cl]){$nr++;$ec[$cl]++;}
  }
  return ($np,($nr==$nn)?'EXACT':'DISQUALIFIED_TYPECHECK',sha256_hex(pack('V8',$np,$nn,$nr,@ec).$hbc->digest.$hret->digest),"prog=$np,neg_rej=$nr/$nn,bc_bytes=$bcb");
}

# ============================================================================
# M14: Matrix Multiply & 1D FFT (Strict IEEE-754 + Pinned Horner Twiddle)
# ============================================================================
my $TWO_PI=f64_from_bits(0x401921fb54442d18);
my @S_COEF=map{f64_from_bits($_)}(0x3ff0000000000000,0xbfc5555555555555,0x3f81111111111111,0xbf2a01a01a01a01a,0x3ec71de3a556c734,0xbe5ae64567f544e4,0x3de6124613a86d09,0xbd6ae7f3e733b81f,0x3ce952c77030ad4a,0xbc62f49b46814157);
my @C_COEF=map{f64_from_bits($_)}(0x3ff0000000000000,0xbfe0000000000000,0x3fa5555555555555,0xbf56c16c16c16c17,0x3efa01a01a01a01a,0xbe927e4fb7789f5c,0x3e21eed8eff8d898,0xbda93974a8c07c9d,0x3d2ae7f3e733b81f,0xbca6827863b97d97);
sub poly_sin { my $r=$_[0]; my $t=$r*$r; my $a=$S_COEF[9]; $a=$S_COEF[$_]+$t*$a for reverse(0..8); return $r*$a; }
sub poly_cos { my $r=$_[0]; my $t=$r*$r; my $a=$C_COEF[9]; $a=$C_COEF[$_]+$t*$a for reverse(0..8); return $a; }
sub twiddle {
  my ($j,$len,$mut)=@_;
  if ($mut) { my $a=-$TWO_PI*($j/$len); return (cos($a),sin($a)); }
  my $q=int((8*$j)/$len);
  my $jr=($q==0)?$j:(($q==1)?int($len/4)-$j:(($q==2)?$j-int($len/4):int($len/2)-$j));
  my $r=$TWO_PI*($jr/$len);
  return (poly_cos($r),-poly_sin($r)) if $q==0;
  return (poly_sin($r),-poly_cos($r)) if $q==1;
  return (-poly_sin($r),-poly_cos($r)) if $q==2;
  return (-poly_cos($r),-poly_sin($r));
}
sub run_m14 {
  my ($seed,$profile)=@_; my($N,$L)=(256,16384);
  if ($profile eq 'quick'){($N,$L)=(64,1024);} elsif ($profile eq 'stress'){($N,$L)=(512,131072);}
  my $mut=($MUTANT_MOD eq 'M14')?1:0; my $rng=make_rng(mod_seed($seed,14));
  my $NN=$N*$N; my(@A,@B,@A32,@B32);
  for (my $i=0;$i<$NN;$i++){my $v=(u64_mod($rng->(),2001)-1000)/1024.0;$A[$i]=$v;$A32[$i]=f32_round($v);}
  for (my $i=0;$i<$NN;$i++){my $v=(u64_mod($rng->(),2001)-1000)/1024.0;$B[$i]=$v;$B32[$i]=f32_round($v);}
  my ($hc,$hc32)=(Digest::SHA->new(256),Digest::SHA->new(256));
  for (my $i=0;$i<$N;$i++) {
    my $ib=$i*$N; my($rc,$rc32)=('','');
    for (my $j=0;$j<$N;$j++) {
      my($acc,$acc32)=(0.0,0.0);
      for (my $k=0;$k<$N;$k++){my $ki=$k*$N+$j;$acc+=$A[$ib+$k]*$B[$ki];$acc32=f32_round($acc32+f32_round($A32[$ib+$k]*$B32[$ki]));}
      $rc.=pack('Q<',canon_f64_bits($acc)); $rc32.=pack('V',canon_f32_bits($acc32));
    }
    $hc->add($rc); $hc32->add($rc32);
  }
  my(@re,@im);
  for (my $i=0;$i<$L;$i++){$re[$i]=(u64_mod($rng->(),2001)-1000)/1024.0;$im[$i]=0.0;}
  my $j=0;
  for (my $i=0;$i<$L;$i++) {
    if($i<$j){($re[$i],$re[$j])=($re[$j],$re[$i]);($im[$i],$im[$j])=($im[$j],$im[$i]);}
    my $bit=$L>>1; while($bit>0&&($j&$bit)){$j^=$bit;$bit>>=1;} $j^=$bit;
  }
  for (my $bl=2;$bl<=$L;$bl<<=1) {
    my $hf=$bl>>1;
    for (my $jj=0;$jj<$hf;$jj++) {
      my($wr,$wi)=twiddle($jj,$bl,$mut);
      for (my $st=0;$st<$L;$st+=$bl) {
        my $i1=$st+$jj; my $i2=$i1+$hf;
        my($ur,$ui,$vr,$vi)=($re[$i1],$im[$i1],$re[$i2],$im[$i2]);
        my $tr=($wr*$vr)-($wi*$vi); my $ti=($wr*$vi)+($wi*$vr);
        $re[$i1]=$ur+$tr;$im[$i1]=$ui+$ti;$re[$i2]=$ur-$tr;$im[$i2]=$ui-$ti;
      }
    }
  }
  my $hfft=sha256(pack('Q<*',map{canon_f64_bits($_)}@re).pack('Q<*',map{canon_f64_bits($_)}@im));
  return ($N,'EXACT',sha256_hex(pack('VV',$N,$L).$hc->digest.$hc32->digest.$hfft),"mat=$N,fft=$L,fma=off,ftz=0");
}

# ============================================================================
# CLI Dispatch
# ============================================================================
my ($opt_mod,$opt_profile,$opt_mode,$opt_seed,$opt_threads,$opt_io,$opt_fsync)=('all','standard','stdlib',$DEFAULT_SEED,4,'tcp',undef);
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
  my $sh=sha256_hex("AIEN_CRUCIBLE_V2_SUITE\0".pack('CCQ<',1,$pid,$opt_seed).$raw);
  my $wms=(clock_gettime(CLOCK_MONOTONIC)-$t0)*1000.0;
  my $st=$any_fail?'FAIL':($pass==14?'EXACT':'PARTIAL');
  printf "AIEN_CRUCIBLE v2 mod=ALL mode=%s profile=%s seed=%s pass=%d/14 status=%s hash=%s metrics=wall_ms=%.2f,verify_ms=0.00\n",
    $opt_mode,$opt_profile,$seed_hex,$pass,$st,$sh,$wms;
} else {
  exec_one($opt_mod);
}
