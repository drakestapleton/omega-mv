#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# AIEN Crucible v1.0 Multi-Language Benchmark Harness
# Compiles and benchmarks every installed language/compiler on the exact
# 6-stage bit-for-bit AIEN Crucible workload (SPEC.md), verifying the
# 256-bit FIPS 180-4 SHA-256 Merkle root and Stage 2 fault quarantine.
#
# Usage:
#   sh bench/aien_crucible/run.sh [--size 4096|65536|262144] [--rounds 3] [--timeout 60] [--record] [--only id1,id2]
set -u

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)

SIZE=262144
ROUNDS=3
TIMEOUT=60
RECORD=0
ONLY=""

while [ $# -gt 0 ]; do
  case "$1" in
    --size)    SIZE="$2"; shift 2 ;;
    --rounds)  ROUNDS="$2"; shift 2 ;;
    --timeout) TIMEOUT="$2"; shift 2 ;;
    --record)  RECORD=1; shift ;;
    --only)    ONLY=",$2,"; shift 2 ;;
    -h|--help)
      sed -n '2,9p' "$0"
      exit 0 ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

EXPECT_FILE="$SCRIPT_DIR/expect/${SIZE}.txt"
if [ ! -f "$EXPECT_FILE" ]; then
  echo "ERROR: missing expected vector file $EXPECT_FILE (supported: 4096, 65536, 262144)" >&2
  exit 2
fi
EXPECT=$(cat "$EXPECT_FILE")

TMP="/tmp/aien_crucible_run_$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT INT TERM

OS=$(uname -s)
ARCH=$(uname -m)
HOST_TAG="${OS}_${ARCH}"
GIT_SHA=$(git -C "$REPO_ROOT" rev-parse --short=9 HEAD 2>/dev/null || echo "unknown")
STAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

case "${OS}_${ARCH}" in
  Darwin_arm64)  DEFAULT_OMC="$REPO_ROOT/seed/out/omc-macos" ;;
  Linux_x86_64)  DEFAULT_OMC="$REPO_ROOT/seed/out/omc-x86_64" ;;
  *)             DEFAULT_OMC="$REPO_ROOT/seed/out/omc" ;;
esac
OMC_BIN="${OMC_BIN:-$DEFAULT_OMC}"
[ -x "$OMC_BIN" ] || OMC_BIN="$HOME/.local/bin/omc"
FORGE_DYLIB="${FORGE_DYLIB:-}"
SDK_GCC="/Library/Developer/CommandLineTools/SDKs/MacOSX14.4.sdk"
[ -d "$SDK_GCC" ] || SDK_GCC=""

want_id() {
  [ -z "$ONLY" ] && return 0
  case "$ONLY" in
    *",$1,"*) return 0 ;;
    *) return 1 ;;
  esac
}

# Measure command with wall ms and child user+sys CPU ms using Perl HiRes + timeout.
# Prints: "<rc> <wall_ms> <cpu_ms>" to stdout; command stdout saved to $1.
run_timed() {
  out_file="$1"; shift
  timeout_s="$1"; shift
  perl -MTime::HiRes=time -MPOSIX=WIFEXITED,WEXITSTATUS -e '
    my ($outf, $tlim, @cmd) = @ARGV;
    my $t0 = time();
    my (undef, undef, $cu0, $cs0) = times();
    my $pid = fork();
    die "fork failed" unless defined $pid;
    if ($pid == 0) {
      open(STDOUT, ">", $outf) or exit(125);
      open(STDERR, ">", "/dev/null");
      exec(@cmd) or exit(127);
    }
    my $timed_out = 0;
    local $SIG{ALRM} = sub { $timed_out = 1; kill 9, $pid; };
    alarm($tlim);
    waitpid($pid, 0);
    my $st = $?;
    alarm(0);
    my $t1 = time();
    my (undef, undef, $cu1, $cs1) = times();
    my $wall_ms = ($t1 - $t0) * 1000.0;
    my $cpu_ms  = (($cu1 - $cu0) + ($cs1 - $cs0)) * 1000.0;
    my $rc = $timed_out ? 124 : (WIFEXITED($st) ? WEXITSTATUS($st) : 128 + ($st & 127));
    printf "%d %.2f %.2f\n", $rc, $wall_ms, $cpu_ms;
  ' "$out_file" "$timeout_s" "$@"
}

# Measure compile step wall ms via sh -c
measure_build() {
  cmd_str="$1"
  perl -MTime::HiRes=time -e '
    my $cmd = shift;
    my $t0 = time();
    my $rc = system("sh", "-c", $cmd);
    my $t1 = time();
    my $code = ($rc == -1) ? 127 : ($rc >> 8);
    printf "%d %.2f\n", $code, ($t1 - $t0) * 1000.0;
  ' "$cmd_str"
}

file_kb() {
  p="$1"
  if [ ! -f "$p" ]; then echo "-"; return; fi
  bytes=$(wc -c < "$p" | tr -d ' ')
  perl -e 'printf "%.1f", $ARGV[0] / 1024.0' "$bytes"
}

RESULTS_TSV="$TMP/results.tsv"
: > "$RESULTS_TSV"

# run_entry <id> <label> <category> <build_cmd> <bin_path_or_empty> <is_ctrl> -- <run_cmd...>
run_entry() {
  id="$1"; label="$2"; catg="$3"; build_cmd="$4"; bin_path="$5"; is_ctrl="$6"
  shift 6
  [ "$1" = "--" ] && shift

  want_id "$id" || return 0

  compile_ms="0.00"
  if [ -n "$build_cmd" ]; then
    bres=$(measure_build "$build_cmd")
    brc=$(echo "$bres" | awk '{print $1}')
    compile_ms=$(echo "$bres" | awk '{print $2}')
    if [ "$brc" != "0" ]; then
      printf "SKIP      %-28s (build failed rc=%s)\n" "$label" "$brc"
      printf "%s\t%s\t%s\t%s\t%s\t%s\tBUILD_FAIL\t-\t-\t-\t-\t%s\t-\n" \
        "$STAMP" "$GIT_SHA" "$HOST_TAG" "$SIZE" "$id" "$label" "$compile_ms" >> "$RESULTS_TSV"
      return 0
    fi
  fi

  bkb="-"
  if [ -n "$bin_path" ] && [ -f "$bin_path" ]; then
    bkb=$(file_kb "$bin_path")
  fi

  # Warmup + exactness gate (also absorbs macOS Gatekeeper first-launch check)
  wres=$(run_timed "$TMP/${id}_warm.out" "$TIMEOUT" "$@" "$SIZE")
  wrc=$(echo "$wres" | awk '{print $1}')
  wwall=$(echo "$wres" | awk '{print $2}')
  wcpu=$(echo "$wres" | awk '{print $3}')

  if [ "$wrc" = "124" ]; then
    printf "TIMEOUT   %-28s (>%ss on n=%s)\n" "$label" "$TIMEOUT" "$SIZE"
    printf "%s\t%s\t%s\t%s\t%s\t%s\tTIMEOUT_%ss\t-\t-\t-\t-\t%s\t%s\n" \
      "$STAMP" "$GIT_SHA" "$HOST_TAG" "$SIZE" "$id" "$label" "$TIMEOUT" "$compile_ms" "$bkb" >> "$RESULTS_TSV"
    return 0
  fi
  if [ "$wrc" != "0" ]; then
    printf "ERR       %-28s (rc=%s)\n" "$label" "$wrc"
    printf "%s\t%s\t%s\t%s\t%s\t%s\tRUN_ERR_%s\t-\t-\t-\t-\t%s\t%s\n" \
      "$STAMP" "$GIT_SHA" "$HOST_TAG" "$SIZE" "$id" "$label" "$wrc" "$compile_ms" "$bkb" >> "$RESULTS_TSV"
    return 0
  fi

  got=$(cat "$TMP/${id}_warm.out" | tr -d '\r')
  if [ "$got" != "$EXPECT" ]; then
    if [ "$is_ctrl" = "1" ]; then
      printf "DISQUAL   %-28s (CTRL VERIFIED: caught unchecked Stage 2 wrap!)\n" "$label"
      printf "%s\t%s\t%s\t%s\t%s\t%s\tDISQUALIFIED_CTRL\t%s\t%s\t%s\t-\t%s\t%s\n" \
        "$STAMP" "$GIT_SHA" "$HOST_TAG" "$SIZE" "$id" "$label" "$wwall" "$wwall" "$wcpu" "$compile_ms" "$bkb" >> "$RESULTS_TSV"
    else
      printf "MISMATCH  %-28s (DISQUALIFIED: root mismatch)\n" "$label"
      printf "%s\t%s\t%s\t%s\t%s\t%s\tDISQUALIFIED\t%s\t%s\t%s\t-\t%s\t%s\n" \
        "$STAMP" "$GIT_SHA" "$HOST_TAG" "$SIZE" "$id" "$label" "$wwall" "$wwall" "$wcpu" "$compile_ms" "$bkb" >> "$RESULTS_TSV"
    fi
    return 0
  fi

  if [ "$is_ctrl" = "1" ]; then
    printf "FAIL_CTRL %-28s (ERROR: unchecked control unexpectedly matched!)\n" "$label"
    exit 1
  fi

  # Timed rounds (skip extra rounds if single warmup already took > TIMEOUT/3)
  walls=""
  cpus=""
  eff_rounds="$ROUNDS"
  too_slow=$(perl -e 'print (($ARGV[0] > ($ARGV[1] * 1000.0 / 3.0)) ? 1 : 0)' "$wwall" "$TIMEOUT")
  if [ "$too_slow" = "1" ]; then
    eff_rounds=1
    walls="$wwall"
    cpus="$wcpu"
  else
    r=1
    while [ "$r" -le "$eff_rounds" ]; do
      tres=$(run_timed "$TMP/${id}_r${r}.out" "$TIMEOUT" "$@" "$SIZE")
      trc=$(echo "$tres" | awk '{print $1}')
      twall=$(echo "$tres" | awk '{print $2}')
      tcpu=$(echo "$tres" | awk '{print $3}')
      if [ "$trc" != "0" ]; then
        printf "TIMEOUT   %-28s (round %s rc=%s)\n" "$label" "$r" "$trc"
        return 0
      fi
      # Re-verify bit-exactness on every round
      rgot=$(cat "$TMP/${id}_r${r}.out" | tr -d '\r')
      if [ "$rgot" != "$EXPECT" ]; then
        printf "MISMATCH  %-28s (non-deterministic on round %s!)\n" "$label" "$r"
        return 0
      fi
      walls="$walls $twall"
      cpus="$cpus $tcpu"
      r=$((r + 1))
    done
  fi

  stats=$(perl -e '
    my ($size, $wstr, $cstr) = @ARGV;
    my @w = sort { $a <=> $b } grep { length } split(/\s+/, $wstr);
    my @c = sort { $a <=> $b } grep { length } split(/\s+/, $cstr);
    my $med_w = $w[int(@w / 2)];
    my $min_w = $w[0];
    my $min_c = $c[0];
    my $mib   = ($size * 256.0) / 1048576.0;
    my $mibs  = ($med_w > 0) ? ($mib / ($med_w / 1000.0)) : 0.0;
    printf "%.2f %.2f %.2f %.1f\n", $med_w, $min_w, $min_c, $mibs;
  ' "$SIZE" "$walls" "$cpus")

  med_w=$(echo "$stats" | awk '{print $1}')
  min_w=$(echo "$stats" | awk '{print $2}')
  min_c=$(echo "$stats" | awk '{print $3}')
  mibs=$(echo "$stats" | awk '{print $4}')

  printf "EXACT     %-28s wall=%8.2f ms (min %7.2f, cpu %7.2f) | %7.1f MiB/s | build=%7.2f ms | bin=%s KB\n" \
    "$label" "$med_w" "$min_w" "$min_c" "$mibs" "$compile_ms" "$bkb"
  printf "%s\t%s\t%s\t%s\t%s\t%s\tEXACT\t%s\t%s\t%s\t%s\t%s\t%s\n" \
    "$STAMP" "$GIT_SHA" "$HOST_TAG" "$SIZE" "$id" "$label" "$med_w" "$min_w" "$min_c" "$mibs" "$compile_ms" "$bkb" >> "$RESULTS_TSV"
}

echo "=== AIEN Crucible v1.0 Multi-Language Benchmark ==="
echo "Host: $HOST_TAG | Commit: $GIT_SHA | N_FRAMES=$SIZE ($(perl -e 'printf "%.1f", $ARGV[0]*256/1048576' "$SIZE") MiB) | Rounds=$ROUNDS | Timeout=${TIMEOUT}s"
echo "Expect: $EXPECT"
echo ""

# 1. Omega (G3, pure seeded OM-2)
if [ -x "$OMC_BIN" ]; then
  if [ "$OS" = "Darwin" ]; then
    OM_BUILD="{ echo 'target a64macos'; cat '$SCRIPT_DIR/omega/crucible.om'; } | '$OMC_BIN' > '$TMP/crucible_omega' && chmod +x '$TMP/crucible_omega'"
  else
    OM_BUILD="'$OMC_BIN' < '$SCRIPT_DIR/omega/crucible.om' > '$TMP/crucible_omega' && chmod +x '$TMP/crucible_omega'"
  fi
  OMEGA_LABEL="${OMEGA_LABEL:-Omega (omc)}"
  run_entry "omega" "$OMEGA_LABEL" "AOT" "$OM_BUILD" "$TMP/crucible_omega" 0 -- "$TMP/crucible_omega"
fi

# 2. C++20 (Apple Clang 17 -O3)
if command -v clang++ >/dev/null 2>&1; then
  run_entry "cpp_clang" "C++20 (Clang -O3)" "AOT" \
    "clang++ -std=c++20 -O3 '$SCRIPT_DIR/cpp/crucible.cpp' -o '$TMP/crucible_clang'" \
    "$TMP/crucible_clang" 0 -- "$TMP/crucible_clang"
fi

# 3. C++20 (GNU GCC 15 -O3)
if [ -x /opt/homebrew/bin/g++-15 ] && [ -n "$SDK_GCC" ]; then
  run_entry "cpp_gcc15" "C++20 (GCC 15 -O3)" "AOT" \
    "/opt/homebrew/bin/g++-15 -std=c++20 -O3 -isysroot '$SDK_GCC' -Wl,-syslibroot,'$SDK_GCC' '$SCRIPT_DIR/cpp/crucible.cpp' -o '$TMP/crucible_gcc'" \
    "$TMP/crucible_gcc" 0 -- "$TMP/crucible_gcc"
elif command -v g++ >/dev/null 2>&1 && [ "$OS" != "Darwin" ]; then
  run_entry "cpp_gcc" "C++20 (GCC -O3)" "AOT" \
    "g++ -std=c++20 -O3 '$SCRIPT_DIR/cpp/crucible.cpp' -o '$TMP/crucible_gcc'" \
    "$TMP/crucible_gcc" 0 -- "$TMP/crucible_gcc"
fi

# 4. Rust (LLVM 1.100.1 -O)
if command -v rustup >/dev/null 2>&1 && rustup toolchain list 2>/dev/null | grep -q "1.100.1"; then
  run_entry "rust_llvm" "Rust 1.100.1 (LLVM -C opt-level=3)" "AOT" \
    "rustup run 1.100.1 rustc -C opt-level=3 '$SCRIPT_DIR/rust/crucible.rs' -o '$TMP/crucible_rust_llvm'" \
    "$TMP/crucible_rust_llvm" 0 -- "$TMP/crucible_rust_llvm"
elif command -v rustc >/dev/null 2>&1; then
  run_entry "rust_llvm" "Rust (LLVM -C opt-level=3)" "AOT" \
    "rustc -C opt-level=3 '$SCRIPT_DIR/rust/crucible.rs' -o '$TMP/crucible_rust_llvm'" \
    "$TMP/crucible_rust_llvm" 0 -- "$TMP/crucible_rust_llvm"
fi

# 5. Rust (Forge v0.2.3 -O)
if [ -f "$FORGE_DYLIB" ] && command -v rustup >/dev/null 2>&1; then
  run_entry "rust_forge" "Rust 1.100.1 (Forge v0.2.3)" "AOT" \
    "RUSTC_BOOTSTRAP=1 rustup run 1.100.1 rustc -O -C panic=abort -Z codegen-backend='$FORGE_DYLIB' '$SCRIPT_DIR/rust/crucible.rs' -o '$TMP/crucible_rust_forge'" \
    "$TMP/crucible_rust_forge" 0 -- "$TMP/crucible_rust_forge"
fi

# 5b. Rattle (anthropics/rattle 3237c1496bb7 — x86-64 Linux AVX2 only)
RATTLE_DIR="${RATTLE_DIR:-}"
if [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ] && [ -n "$RATTLE_DIR" ] && [ -d "$RATTLE_DIR" ] && command -v bazel >/dev/null 2>&1; then
  run_entry "rattle_proved" "Rattle (proved, O3)" "AOT" \
    "cd '$SCRIPT_DIR/rattle' && bazel build --override_module=rattle='$RATTLE_DIR' //:crucible_proved && cp -f bazel-bin/crucible_proved '$TMP/crucible_rattle_proved' && chmod +x '$TMP/crucible_rattle_proved'" \
    "$TMP/crucible_rattle_proved" 0 -- "$TMP/crucible_rattle_proved"
  run_entry "rattle_unproved" "Rattle (unproved, O3)" "AOT" \
    "cd '$SCRIPT_DIR/rattle' && bazel build --override_module=rattle='$RATTLE_DIR' //:crucible_unproved && cp -f bazel-bin/crucible_unproved '$TMP/crucible_rattle_unproved' && chmod +x '$TMP/crucible_rattle_unproved'" \
    "$TMP/crucible_rattle_unproved" 0 -- "$TMP/crucible_rattle_unproved"
  run_entry "rattle_dev" "Rattle (unproved, dev)" "AOT" \
    "cd '$SCRIPT_DIR/rattle' && bazel build --override_module=rattle='$RATTLE_DIR' //:crucible_dev && cp -f bazel-bin/crucible_dev '$TMP/crucible_rattle_dev' && chmod +x '$TMP/crucible_rattle_dev'" \
    "$TMP/crucible_rattle_dev" 0 -- "$TMP/crucible_rattle_dev"
fi

# 5c. Firelang (drakestapleton/firelang --system AOT)
FIREC_BIN="${FIREC_BIN:-$HOME/workspace/firelang/.fire-build/firec}"
if [ ! -x "$FIREC_BIN" ] && command -v firec >/dev/null 2>&1; then
  FIREC_BIN=$(command -v firec)
fi
if [ -x "$FIREC_BIN" ] && [ -f "$SCRIPT_DIR/firelang/crucible.fire" ]; then
  run_entry "firelang" "Firelang (--system AOT)" "AOT" \
    "'$FIREC_BIN' --system main < '$SCRIPT_DIR/firelang/crucible.fire' > '$TMP/crucible_fire.o' && cc -O3 '$TMP/crucible_fire.o' -o '$TMP/crucible_fire'" \
    "$TMP/crucible_fire" 0 -- "$TMP/crucible_fire"
fi

# 5d. Metal-lang (ParkerrDev/metal-lang --io --opt --no-solver)
METAL_DIR="${METAL_DIR:-/tmp/metal-lang}"
METAL_BIN="${METAL_BIN:-$METAL_DIR/metal}"
METAL_CROSS_BIN="${METAL_CROSS_BIN:-$METAL_DIR/metal-cross}"
if [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ] && [ -x "$METAL_BIN" ] && [ -f "$SCRIPT_DIR/metal/crucible.metl" ]; then
  run_entry "metal" "Metal-lang (--io --opt)" "AOT" \
    "'$METAL_BIN' build '$SCRIPT_DIR/metal/crucible.metl' --io --opt --no-solver -o '$TMP/crucible_metal'" \
    "$TMP/crucible_metal" 0 -- "$TMP/crucible_metal"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ] && [ -x "$METAL_CROSS_BIN" ] && command -v qemu-x86_64 >/dev/null 2>&1 && [ -f "$SCRIPT_DIR/metal/crucible.metl" ]; then
  run_entry "metal" "Metal-lang (--io --opt a64)" "AOT" \
    "qemu-x86_64 '$METAL_CROSS_BIN' build '$SCRIPT_DIR/metal/crucible.metl' --io --opt --no-solver --target aarch64 -o '$TMP/crucible_metal'" \
    "$TMP/crucible_metal" 0 -- "$TMP/crucible_metal"
fi

# 6. Swift 6.2.4 (-O, pure stdlib)
if command -v swiftc >/dev/null 2>&1; then
  run_entry "swift" "Swift 6.2 (-O)" "AOT" \
    "swiftc -O '$SCRIPT_DIR/swift/crucible.swift' -o '$TMP/crucible_swift'" \
    "$TMP/crucible_swift" 0 -- "$TMP/crucible_swift"
fi

# 7. Fortran (GFortran 15 -O3 -fwrapv)
if command -v gfortran >/dev/null 2>&1; then
  if [ "$OS" = "Darwin" ]; then
    F_SDK=$(xcrun --show-sdk-path)
    F_BUILD="gfortran -O3 -fwrapv -fno-range-check -isysroot '$F_SDK' -Wl,-syslibroot,'$F_SDK' '$SCRIPT_DIR/fortran/crucible.f90' -o '$TMP/crucible_fortran' 2>/dev/null"
  else
    F_BUILD="gfortran -O3 -fwrapv -fno-range-check '$SCRIPT_DIR/fortran/crucible.f90' -o '$TMP/crucible_fortran' 2>/dev/null"
  fi
  run_entry "fortran" "Fortran (GFortran 15 -O3)" "AOT" "$F_BUILD" "$TMP/crucible_fortran" 0 -- "$TMP/crucible_fortran"
fi

# 8. Go 1.24.3
if command -v go >/dev/null 2>&1; then
  run_entry "go" "Go 1.24 (gc)" "AOT" \
    "go build -o '$TMP/crucible_go' '$SCRIPT_DIR/go/crucible.go'" \
    "$TMP/crucible_go" 0 -- "$TMP/crucible_go"
fi

# 9. Java OpenJDK 17
JAVAC_BIN=$(command -v javac 2>/dev/null || echo "/opt/homebrew/opt/openjdk@17/bin/javac")
JAVA_BIN=$(command -v java 2>/dev/null || echo "/opt/homebrew/opt/openjdk@17/bin/java")
[ -x /opt/homebrew/opt/openjdk@17/bin/javac ] && JAVAC_BIN="/opt/homebrew/opt/openjdk@17/bin/javac"
[ -x /opt/homebrew/opt/openjdk@17/bin/java ]  && JAVA_BIN="/opt/homebrew/opt/openjdk@17/bin/java"
if [ -x "$JAVAC_BIN" ] && [ -x "$JAVA_BIN" ]; then
  run_entry "java" "Java 17 (OpenJDK C2 JIT)" "JIT" \
    "'$JAVAC_BIN' -d '$TMP' '$SCRIPT_DIR/java/Crucible.java'" \
    "$TMP/Crucible.class" 0 -- "$JAVA_BIN" -cp "$TMP" Crucible
fi

# 10. Node.js v22
if command -v node >/dev/null 2>&1; then
  run_entry "node" "JavaScript (Node v22 V8)" "JIT" "" "" 0 -- node "$SCRIPT_DIR/js/crucible.mjs"
fi

# 11. Deno 2.9.5
if command -v deno >/dev/null 2>&1; then
  run_entry "deno" "JavaScript (Deno 2.9 V8)" "JIT" "" "" 0 -- deno run "$SCRIPT_DIR/js/crucible.mjs"
fi

# 12. Lua 5.4
if command -v lua >/dev/null 2>&1; then
  run_entry "lua" "Lua 5.4 (PUC-Rio VM)" "VM" "" "" 0 -- lua "$SCRIPT_DIR/lua/crucible.lua"
fi

# 13. PHP 8.4
if command -v php >/dev/null 2>&1; then
  run_entry "php" "PHP 8.4 (Zend VM)" "VM" "" "" 0 -- php "$SCRIPT_DIR/php/crucible.php"
fi

# 14. Ruby 2.6
if command -v ruby >/dev/null 2>&1; then
  run_entry "ruby" "Ruby 2.6 (YARV)" "VM" "" "" 0 -- ruby "$SCRIPT_DIR/ruby/crucible.rb"
fi

# 15. Perl 5
if command -v perl >/dev/null 2>&1; then
  run_entry "perl" "Perl 5" "VM" "" "" 0 -- perl "$SCRIPT_DIR/perl/crucible.pl"
fi

# 16. Adversarial Control: C++20 Unchecked-Wrap (MUST DISQUALIFY on Stage 2)
if command -v clang++ >/dev/null 2>&1; then
  run_entry "cpp_unchecked_ctrl" "C++ Unchecked (Control)" "CTRL" \
    "clang++ -std=c++20 -O3 -DUNCHECKED_WRAP '$SCRIPT_DIR/cpp/crucible.cpp' -o '$TMP/crucible_bad'" \
    "$TMP/crucible_bad" 1 -- "$TMP/crucible_bad"
fi

echo ""
echo "=== Sorted Leaderboard (N_FRAMES=$SIZE) ==="
perl -e '
  open(my $fh, "<", $ARGV[0]) or die $!;
  my (@exact, @other);
  while (<$fh>) {
    chomp;
    my @f = split(/\t/, $_);
    if ($f[6] eq "EXACT") { push @exact, \@f; }
    else { push @other, \@f; }
  }
  @exact = sort { $a->[7] <=> $b->[7] } @exact;
  printf "%-4s %-28s %-17s %10s %10s %10s %10s %9s\n",
    "Rank", "Language / Compiler", "Status", "Wall(ms)", "CPU(ms)", "MiB/s", "Build(ms)", "Bin(KB)";
  printf "%s\n", "-" x 106;
  my $rk = 1;
  for my $r (@exact) {
    printf "%-4d %-28s %-17s %10.2f %10.2f %10.1f %10.2f %9s\n",
      $rk++, $r->[5], $r->[6], $r->[7], $r->[9], $r->[10], $r->[11], $r->[12];
  }
  for my $r (@other) {
    printf "%-4s %-28s %-17s %10s %10s %10s %10s %9s\n",
      "-", $r->[5], $r->[6], $r->[7], $r->[9], $r->[10], $r->[11], $r->[12];
  }
' "$RESULTS_TSV"

if [ "$RECORD" = "1" ]; then
  HIST="$SCRIPT_DIR/HISTORY.tsv"
  if [ ! -f "$HIST" ]; then
    printf "timestamp\tgit_sha\thost\tn_frames\tid\tlabel\tstatus\tmedian_wall_ms\tmin_wall_ms\tmin_cpu_ms\tmib_per_s\tcompile_ms\tbin_kb\n" > "$HIST"
  fi
  cat "$RESULTS_TSV" >> "$HIST"
  echo ""
  echo "Recorded $(wc -l < "$RESULTS_TSV" | tr -d ' ') rows to $HIST"
fi
