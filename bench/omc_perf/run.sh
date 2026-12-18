#!/bin/sh
# Unified pure-Omega compiler performance & regression harness (22 workloads: 7 Fire-parity + 15 Forge-parity).
# Measures direct compile time, best-of-N CPU time (user+sys), median wall time, binary size, and exact stdout parity.
# Appends canonical timestamped rows to bench/omc_perf/HISTORY.tsv when --record <label> is passed.
#
# Usage:
#   sh bench/omc_perf/run.sh [--omc PATH] [--suite all|fire|forge] [--filter PAT] [--rounds 3] [--record LABEL] [--baseline LABEL]
set -eu

R="$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)"
D="$R/bench/omc_perf"

OS="$(uname -s)"
ARCH="$(uname -m)"
DEFAULT_OMC="$R/seed/out/omc"
TARGET_HDR=""
case "$OS-$ARCH" in
  Darwin-arm64)  DEFAULT_OMC="$R/seed/out/omc-macos"; TARGET_HDR="target a64macos" ;;
  Linux-aarch64) DEFAULT_OMC="$R/seed/out/omc"; TARGET_HDR="" ;;
  Linux-x86_64)  DEFAULT_OMC="$R/seed/out/omc-x86_64"; TARGET_HDR="target x86linux" ;;
esac

OMC="$DEFAULT_OMC"
SUITE="all"
FILTER=""
ROUNDS="3"
RECORD=""
BASELINE=""
WORDS="${WORDS:-}"

while [ $# -gt 0 ]; do
  case "$1" in
    --omc)      OMC="$2"; shift 2 ;;
    --suite)    SUITE="$2"; shift 2 ;;
    --filter)   FILTER="$2"; shift 2 ;;
    --rounds)   ROUNDS="$2"; shift 2 ;;
    --record)   RECORD="$2"; shift 2 ;;
    --baseline) BASELINE="$2"; shift 2 ;;
    --words)    WORDS="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

if [ ! -x "$OMC" ]; then
  echo "error: omc binary not executable: $OMC" >&2
  exit 2
fi

T="$(mktemp -d "${TMPDIR:-/tmp}/omc-perf.XXXXXX")"
trap 'rm -rf "$T"' EXIT INT TERM

if [ -z "$WORDS" ]; then
  if [ -f "$D/fire/levenshtein-words.txt" ]; then
    WORDS="$D/fire/levenshtein-words.txt"
  else
    WORDS="$T/levenshtein-words.txt"
    curl -fsS --max-time 30 -o "$WORDS" \
      "https://raw.githubusercontent.com/bddicken/languages/48fce55eef1aab3d88cbc969ae0824d6fca31fcc/levenshtein/levenshtein-words.txt"
  fi
fi

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

OMC_SHA="$(sha256_file "$OMC")"
GIT_SHA="$(git -C "$R" rev-parse --short HEAD 2>/dev/null || echo unknown)"
HOST_TAG="${OS}-${ARCH}"
TS_UTC="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

printf 'Host: %s | Git: %s | OMC: %s (%s) | Rounds: %s\n' "$HOST_TAG" "$GIT_SHA" "$OMC" "$(printf '%.12s' "$OMC_SHA")" "$ROUNDS"
if [ -n "$RECORD" ]; then
  printf 'Recording rows to %s with label=%s\n' "$D/HISTORY.tsv" "$RECORD"
fi
echo ""

perl -MTime::HiRes=clock_gettime,CLOCK_MONOTONIC -e '
  $| = 1;
  my ($D, $T, $OMC, $HDR, $SUITE, $FILTER, $ROUNDS, $RECORD, $BASELINE, $WORDS, $TS, $GIT, $OSHA, $HOST) = @ARGV;

  my %base;
  if (-f "$D/HISTORY.tsv") {
    open my $hf, "<", "$D/HISTORY.tsv" or die;
    while (<$hf>) {
      chomp;
      next if /^timestamp_utc\t/ || /^\s*$/;
      my @c = split /\t/;
      next if @c < 12;
      my ($ts, $lbl, $gsha, $osha, $hst, $su, $wl, $cmp, $cpu, $wall, $sz, $par) = @c;
      next if $hst ne $HOST;
      next if $BASELINE ne "" && $lbl ne $BASELINE;
      $base{"$su:$wl"} = { lbl => $lbl, cmp => $cmp, cpu => $cpu, wall => $wall, sz => $sz };
    }
    close $hf;
  }

  sub child_cpu_ms {
    my (undef, undef, $cut, $cst) = times();
    return ($cut + $cst) * 1000.0;
  }

  sub run_cmd {
    my ($cmd_ref, $in_file, $out_file) = @_;
    my $c0 = child_cpu_ms();
    my $w0 = clock_gettime(CLOCK_MONOTONIC);
    my $pid = fork();
    if ($pid == 0) {
      if (defined $in_file)  { open STDIN,  "<", $in_file  or exit 99; }
      if (defined $out_file) { open STDOUT, ">", $out_file or exit 99; }
      exec @$cmd_ref;
      exit 99;
    }
    waitpid($pid, 0);
    my $rc = $?;
    my $w1 = clock_gettime(CLOCK_MONOTONIC);
    my $c1 = child_cpu_ms();
    return ($rc, $c1 - $c0, ($w1 - $w0) * 1000.0);
  }

  my @workloads;
  if ($SUITE eq "all" || $SUITE eq "fire") {
    push @workloads, (
      ["fire", "w1_isqrt_fsqrt", "$D/fire/w1_isqrt_fsqrt.om", "token", "854373294",  ""],
      ["fire", "w2_ilog10_clz",  "$D/fire/w2_ilog10_clz.om",  "token", "108340083",  ""],
      ["fire", "w3_queens9",     "$D/fire/w3_queens9.om",     "token", "352",        ""],
      ["fire", "w4_stride",      "$D/fire/w4_stride.om",      "token", "875517672",  ""],
      ["fire", "w5_modexp",      "$D/fire/w5_modexp.om",      "token", "371891436",  ""],
      ["fire", "w6_lev_myers",   "$D/fire/w6_lev_myers.om",   "self",  "554324",     $WORDS],
      ["fire", "w7_adler_neon",  "$D/fire/w7_adler_neon.om",  "self",  "1295265896", ""],
    );
  }
  if ($SUITE eq "all" || $SUITE eq "forge") {
    for my $name (qw(
      binary_trees dyn_dispatch fannkuch fibonacci hashmap mandelbrot
      matmul matmul_neon nbody push_bytes sieve sort spectral_norm strings threaded_interp
    )) {
      push @workloads, ["forge", $name, "$D/forge/$name.om", "exact", "$D/forge/$name.expect", ""];
    }
  }

  printf "%-6s | %-16s | %-8s | %-9s | %-9s | %-8s | %-10s | %s\n",
    "Suite", "Workload", "Cmp ms", "CPU ms", "Wall ms", "Size KB", "vs Prev", "Parity";
  printf "%-6s-+-%-16s-+-%-8s-+-%-9s-+-%-9s-+-%-8s-+-%-10s-+-%s\n",
    ("-"x6),("-"x16),("-"x8),("-"x9),("-"x9),("-"x8),("-"x10),("-"x8);

  my @rec_rows;
  my $fails = 0;
  for my $w (@workloads) {
    my ($su, $name, $src, $mode, $want, $arg) = @$w;
    next if $FILTER ne "" && index("$su:$name", $FILTER) < 0;

    my $in_om = "$T/${su}_${name}.om";
    my $bin   = "$T/${su}_${name}.bin";
    open my $sf, "<", $src or die "open $src: $!";
    my $body = do { local $/; <$sf> };
    close $sf;
    open my $of, ">", $in_om or die;
    print $of "$HDR\n" if $HDR ne "";
    print $of $body;
    close $of;

    my @ct;
    for (1..3) {
      my ($rc, undef, $wdt) = run_cmd([$OMC], $in_om, $bin);
      if ($rc != 0) {
        printf "%-6s | %-16s | COMPILE_FAIL(%d)\n", $su, $name, $rc >> 8;
        $fails++;
        goto NEXT;
      }
      push @ct, $wdt;
    }
    chmod 0755, $bin;
    @ct = sort { $a <=> $b } @ct;
    my $cmp_ms = $ct[1];
    my $sz_b   = -s $bin;

    my (@cpu_t, @wall_t);
    my $out_file = "$T/${su}_${name}.out";
    my $cmd = ($arg ne "") ? [$bin, $arg] : [$bin];
    my $nruns = ($mode eq "self") ? 1 : $ROUNDS;
    for (1..$nruns) {
      my ($rc, $cdt, $wdt) = run_cmd($cmd, undef, $out_file);
      if ($rc != 0) {
        printf "%-6s | %-16s | RUN_FAIL(%d)\n", $su, $name, $rc >> 8;
        $fails++;
        goto NEXT;
      }
      push @cpu_t, $cdt;
      push @wall_t, $wdt;
    }

    open my $rf, "<", $out_file or die;
    my $out = do { local $/; <$rf> };
    close $rf;

    my $par = "FAIL";
    my ($cpu_ms, $wall_ms);
    if ($mode eq "self") {
      my @lines = split /\r?\n/, $out;
      my $got = shift(@lines) // "";
      $got =~ s/\s+//g;
      $par = ($got eq $want) ? "EXACT" : "DIFF($got)";
      my @ns = sort { $a <=> $b } grep { /^\d+$/ } @lines;
      my $med = @ns ? $ns[int(@ns/2)] / 1e6 : 0.0;
      $cpu_ms = $med;
      $wall_ms = $med;
    } else {
      @cpu_t  = sort { $a <=> $b } @cpu_t;
      @wall_t = sort { $a <=> $b } @wall_t;
      $cpu_ms  = $cpu_t[0];
      $wall_ms = $wall_t[int(@wall_t/2)];
      if ($mode eq "token") {
        my @toks = split /\s+/, $out;
        my $got = $toks[-1] // "";
        $par = ($got eq $want) ? "EXACT" : "DIFF($got)";
      } else {
        open my $ef, "<", $want or die;
        my $exp = do { local $/; <$ef> };
        close $ef;
        $par = ($out eq $exp) ? "EXACT" : "DIFF";
      }
    }
    if ($par ne "EXACT") { $fails++; }

    my $delta = "-";
    if (exists $base{"$su:$name"}) {
      my $prev = $base{"$su:$name"};
      my $ref_v = ($mode eq "self" || $su eq "fire") ? $prev->{wall} : $prev->{cpu};
      my $cur_v = ($mode eq "self" || $su eq "fire") ? $wall_ms      : $cpu_ms;
      if ($ref_v > 0 && $cur_v > 0) {
        $delta = sprintf("%.2fx", $ref_v / $cur_v);
      }
    }

    printf "%-6s | %-16s | %6.2fms | %7.2fms | %7.2fms | %6.1fKB | %-10s | %s\n",
      $su, $name, $cmp_ms, $cpu_ms, $wall_ms, $sz_b / 1024.0, $delta, $par;

    push @rec_rows, join("\t", $TS, $RECORD, $GIT, $OSHA, $HOST, $su, $name,
      sprintf("%.2f", $cmp_ms), sprintf("%.2f", $cpu_ms), sprintf("%.2f", $wall_ms), $sz_b, $par);
    NEXT:
  }

  if ($fails > 0) {
    print STDERR "\nBENCH_HARNESS FAIL: $fails workload(s) failed compile/run/parity.\n";
    exit 1;
  }

  if ($RECORD ne "") {
    my $need_hdr = !-f "$D/HISTORY.tsv" || (-s "$D/HISTORY.tsv") == 0;
    open my $hf, ">>", "$D/HISTORY.tsv" or die;
    if ($need_hdr) {
      print $hf "timestamp_utc\tlabel\tgit_sha\tomc_sha256\thost\tsuite\tworkload\tcompile_ms\tcpu_ms\twall_ms\tbin_bytes\tparity\n";
    }
    for my $r (@rec_rows) { print $hf "$r\n"; }
    close $hf;
  }
  print "\nBENCH_HARNESS PASS (all workloads bit-exact)\n";
' "$D" "$T" "$OMC" "$TARGET_HDR" "$SUITE" "$FILTER" "$ROUNDS" "$RECORD" "$BASELINE" "$WORDS" "$TS_UTC" "$GIT_SHA" "$OMC_SHA" "$HOST_TAG"
