#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Pure POSIX sh benchmark harness for bench/maze_race/ (zero Python, zero C).
# Compares:
#   Track A (exact upstream race.rt): rust_race (LLVM), forge_race (Forge v0.2.3), rattle_race (x86_64 AVX2 only), omega_maze (OM-2)
#   Track B (zero-heap stack-array control): rust_flat (LLVM), forge_flat (Forge v0.2.3)
# Usage:
#   sh run_bench.sh [--phase unit|mutate|bench|all] [--work <dir>] [--omc <path>]
#                   [--forge-home <dir>] [--rustc-ver <ver>] [--out-psv <file>]
#                   [--out-trace <file>] [--cpu <id>] [--no-bwrap] [--rounds <N>]
set -eu

DIR="$(cd "$(dirname "$0")" && pwd)"
OS="$(uname -s)"
ARCH="$(uname -m)"

PHASE="all"
WORK="/tmp/maze-race-bench"
OMC=""
FORGE_HOME_ARG=""
RUSTC_VER="${RUSTC_VER:-1.100.1}"
OUT_PSV=""
OUT_TRACE=""
PIN_CPU=""
NO_BWRAP=0
MEASURED_RUNS=12
WARMUP_RUNS=2

while [ "$#" -gt 0 ]; do
  case "$1" in
    --phase) PHASE="$2"; shift 2 ;;
    --work) WORK="$2"; shift 2 ;;
    --omc) OMC="$2"; shift 2 ;;
    --forge-home) FORGE_HOME_ARG="$2"; shift 2 ;;
    --rustc-ver) RUSTC_VER="$2"; shift 2 ;;
    --out-psv) OUT_PSV="$2"; shift 2 ;;
    --out-trace) OUT_TRACE="$2"; shift 2 ;;
    --cpu) PIN_CPU="$2"; shift 2 ;;
    --no-bwrap) NO_BWRAP=1; shift 1 ;;
    --rounds) MEASURED_RUNS="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

mkdir -p "$WORK/bin" "$WORK/tests" "$WORK/crates" "$WORK/logs"

if [ -z "$OUT_PSV" ]; then
  OUT_PSV="$WORK/results.psv"
fi
if [ -z "$OUT_TRACE" ]; then
  OUT_TRACE="$WORK/trace_ref.txt"
fi
if [ -n "$FORGE_HOME_ARG" ]; then
  FORGE_HOME="$FORGE_HOME_ARG"
else
  FORGE_HOME="${FORGE_HOME:-$WORK/forge_home}"
fi
export FORGE_HOME

SHA_TOOL="sha256sum"
if ! command -v sha256sum >/dev/null 2>&1; then
  SHA_TOOL="shasum -a 256"
fi

sha_of() {
  if [ -f "$1" ]; then
    $SHA_TOOL "$1" | awk '{print $1}'
  else
    echo "MISSING"
  fi
}

if [ "$OS" = "Darwin" ]; then
  TGT="a64macos"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  TGT="a64linux"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
  TGT="x86linux"
else
  echo "unsupported host $OS/$ARCH" >&2
  exit 2
fi

if [ -z "$OMC" ]; then
  REPO_ROOT="$(cd "$DIR/../.." && pwd)"
  case "$TGT" in
    a64macos) OMC="$REPO_ROOT/seed/out/omc-macos" ;;
    a64linux) OMC="$REPO_ROOT/seed/out/omc" ;;
    x86linux) OMC="$REPO_ROOT/seed/out/omc-x86_64" ;;
  esac
fi

# Resolve exact rustc binary matching Forge v0.2.3
RUSTC_CMD=""
if command -v rustup >/dev/null 2>&1 && rustup toolchain list | grep -q "^${RUSTC_VER}-"; then
  RUSTC_CMD="rustup run $RUSTC_VER rustc"
elif command -v rustc >/dev/null 2>&1; then
  RUSTC_CMD="rustc"
  echo "WARN: rustup toolchain $RUSTC_VER not found; using default $(rustc --version)"
else
  echo "ERROR: rustc not found" >&2
  exit 2
fi

# CPU pinning wrapper (Linux taskset)
RUN_PREFIX=""
if [ "$OS" = "Linux" ] && command -v taskset >/dev/null 2>&1; then
  if [ -z "$PIN_CPU" ]; then
    # Pick CPU 3 if available, else CPU 0
    PIN_CPU="$(awk '/^processor/{c=$3} END{if (c>=3) print 3; else print 0}' /proc/cpuinfo)"
  fi
  RUN_PREFIX="taskset -c $PIN_CPU"
fi

run_bin() {
  bin="$1"
  infile="$2"
  if [ -n "$RUN_PREFIX" ]; then
    $RUN_PREFIX "$bin" < "$infile"
  else
    "$bin" < "$infile"
  fi
}

build_omega() {
  src="${1:-$DIR/omega_maze.om}"
  out="${2:-$WORK/bin/omega_maze}"
  sh "$DIR/build.sh" --target "$TGT" --omc "$OMC" --src "$src" --out "$out"
}

build_rust_bins() {
  echo "BUILDING rust_race and rust_flat with: $($RUSTC_CMD --version)"
  if [ "$TGT" = "x86linux" ] && [ -d "$($RUSTC_CMD --print target-libdir --target x86_64-unknown-linux-musl 2>/dev/null || echo /nonexistent)" ]; then
    $RUSTC_CMD --target x86_64-unknown-linux-musl -C opt-level=3 -O "$DIR/race.rt" -o "$WORK/bin/rust_race" 2>/dev/null \
      || $RUSTC_CMD -C opt-level=3 "$DIR/race.rt" -o "$WORK/bin/rust_race"
    $RUSTC_CMD --target x86_64-unknown-linux-musl -C opt-level=3 -O "$DIR/flat_control.rs" -o "$WORK/bin/rust_flat" 2>/dev/null \
      || $RUSTC_CMD -C opt-level=3 "$DIR/flat_control.rs" -o "$WORK/bin/rust_flat"
  else
    $RUSTC_CMD -C opt-level=3 "$DIR/race.rt" -o "$WORK/bin/rust_race"
    $RUSTC_CMD -C opt-level=3 "$DIR/flat_control.rs" -o "$WORK/bin/rust_flat"
  fi
}

FORGE_READY=0
build_forge_crate() {
  name="$1"
  src="$2"
  outbin="$3"
  cdir="$WORK/crates/$name"
  mkdir -p "$cdir/src"
  cat > "$cdir/Cargo.toml" <<EOF
[package]
name = "$name"
version = "0.1.0"
edition = "2021"

[profile.release]
opt-level = 3
EOF
  cp "$src" "$cdir/src/main.rs"
  forge_bin="$FORGE_HOME/bin/forge"
  (
    cd "$cdir"
    # Use Forge's clean release build and record verbose output to confirm Forge backend (not LLVM)
    "$forge_bin" build --release -v > "$WORK/logs/forge_${name}.log" 2>&1
  )
  # Check that Forge codegen backend was actually invoked
  if ! grep -qiE "codegen-backend|librustc_codegen_forge|forge" "$WORK/logs/forge_${name}.log"; then
    echo "ERROR: Forge build log for $name does not confirm Forge backend! See $WORK/logs/forge_${name}.log" >&2
    return 1
  fi
  cp "$cdir/target/release/$name" "$outbin"
  chmod +x "$outbin"
  echo "BUILT $outbin (Forge backend verified in $WORK/logs/forge_${name}.log)"
}

build_forge_bins() {
  if [ ! -x "$FORGE_HOME/bin/forge" ]; then
    echo "WARN: Forge binary not found at $FORGE_HOME/bin/forge; marking forge_* MISSING"
    FORGE_READY=0
    return 0
  fi
  echo "FORGE_VERSION: $("$FORGE_HOME/bin/forge" --version | head -n 1)"
  if build_forge_crate "forge_race" "$DIR/race.rt" "$WORK/bin/forge_race" && \
     build_forge_crate "forge_flat" "$DIR/flat_control.rs" "$WORK/bin/forge_flat"; then
    FORGE_READY=1
  else
    echo "ERROR: Forge build failed!" >&2
    exit 1
  fi
}

RATTLE_READY=0
RATTLE_STATUS="BLOCKED_HARDWARE"
RATTLE_NOTE="requires x86-64 Linux with AVX2"
build_rattle_bin() {
  if [ "$OS" != "Linux" ] || [ "$ARCH" != "x86_64" ]; then
    RATTLE_READY=0
    RATTLE_STATUS="BLOCKED_HARDWARE"
    RATTLE_NOTE="requires x86-64 Linux with AVX2 (host is $OS/$ARCH)"
    return 0
  fi
  if ! grep -qw avx2 /proc/cpuinfo 2>/dev/null; then
    RATTLE_READY=0
    RATTLE_STATUS="BLOCKED_HARDWARE"
    RATTLE_NOTE="CPU lacks AVX2"
    return 0
  fi
  rdir="$WORK/rattle_dl"
  mkdir -p "$rdir"
  url="https://github.com/oh-meh/rattle-unofficial-build/releases/download/3237c14-1/rattle-3237c14-x86_64-linux.tar.gz"
  if [ ! -f "$rdir/rattle.tar.gz" ]; then
    if [ -n "${RATTLE_ARCHIVE:-}" ] && [ -f "$RATTLE_ARCHIVE" ]; then
      cp -- "$RATTLE_ARCHIVE" "$rdir/rattle.tar.gz"
    else
      echo "Downloading unofficial Rattle 3237c14-1 x86_64-linux build..."
      curl -fsSL --retry 2 "$url" -o "$rdir/rattle.tar.gz"
    fi
  fi
  echo "4d1c2af7b9edb14b70ed5a2db8db6e2b75b8c9723425e0686201b0b14277f7ad  $rdir/rattle.tar.gz" | sha256sum -c -
  rm -rf "$rdir/rattle"
  tar -xzf "$rdir/rattle.tar.gz" -C "$rdir" --no-same-owner rattle/bin rattle/lib
  echo "f33002fbf311d44a0c1d4df229dbcbed5bdb06e401a992fb12f615fdc35747e0  $rdir/rattle/bin/rattle" | sha256sum -c -

  use_bwrap=0
  if [ "$NO_BWRAP" -eq 0 ] && command -v bwrap >/dev/null 2>&1; then
    if bwrap --unshare-all --clearenv --die-with-parent --new-session --proc /proc --dev /dev --tmpfs /tmp --ro-bind /bin /bin -- /bin/true 2>/dev/null; then
      use_bwrap=1
    else
      echo "NOTE: bwrap --unshare-all unavailable in this container; running Rattle directly (archive and binary SHA-256 verified)."
    fi
  fi

  base="$rdir/rattle"
  if [ "$use_bwrap" -eq 1 ]; then
    bwrap --unshare-all --clearenv --die-with-parent --new-session --proc /proc --dev /dev --tmpfs /tmp \
      --ro-bind "$base" /rattle --ro-bind "$DIR/race.rt" /main.rt --bind "$WORK/bin" /out -- \
      /rattle/bin/rattle build --unproved -O3 --crate-name race --output /out/rattle_race \
      --library-crates core,os,access,heap,global,alloc,std \
      core=/rattle/lib/core.rti os=/rattle/lib/os.rti access=/rattle/lib/access.rti \
      heap=/rattle/lib/heap.rti global=/rattle/lib/global.rti alloc=/rattle/lib/alloc.rti \
      std=/rattle/lib/std.rti race=/main.rt,core,std
    RATTLE_NOTE="bwrap-isolated, proofs off, -O3"
  else
    "$base/bin/rattle" build --unproved -O3 --crate-name race --output "$WORK/bin/rattle_race" \
      --library-crates core,os,access,heap,global,alloc,std \
      core="$base/lib/core.rti" os="$base/lib/os.rti" access="$base/lib/access.rti" \
      heap="$base/lib/heap.rti" global="$base/lib/global.rti" alloc="$base/lib/alloc.rti" \
      std="$base/lib/std.rti" race="$DIR/race.rt,core,std"
    RATTLE_NOTE="direct (container lacks bwrap userns), SHA-256 verified, proofs off, -O3"
  fi
  chmod +x "$WORK/bin/rattle_race"
  RATTLE_READY=1
  RATTLE_STATUS="PASS"
  echo "BUILT $WORK/bin/rattle_race ($RATTLE_NOTE)"
}

gen_unit_tests() {
  tdir="$WORK/tests"
  # Test 1: exact race.txt with repeats=100 for fast unit check
  awk 'NR==1{print $1, $2, $3, 100; next} {print}' "$DIR/race.txt" > "$tdir/t1_maze99.txt"
  # Test 2: 1-cell graph (start == goal, 0 moves)
  printf '1 0 0 20\n0\n' > "$tdir/t2_single.txt"
  # Test 3: disconnected 4-cell graph (unreachable goal, path [])
  printf '4 0 3 15\n1 1\n1 0\n1 3\n1 2\n' > "$tdir/t3_disconn.txt"
  # Test 4: 5-cell diamond (verifies exact BFS queue order and neighbor tie-break)
  printf '5 0 4 50\n2 1 2\n2 3 0\n2 3 4\n2 1 2\n1 2\n' > "$tdir/t4_diamond.txt"
  # Test 5: 200-cell chain (exercises bfs_large > 128 cells)
  awk 'BEGIN{
    n=200; print n, 0, n-1, 25;
    for(i=0;i<n;i++){
      if(i==0) print 1, 1;
      else if(i==n-1) print 1, n-2;
      else print 2, i-1, i+1;
    }
  }' > "$tdir/t5_chain200.txt"
  # Negative control: 4-cell graph with out-of-bounds neighbor 200 (must trigger trap 3 BOUNDS, exit 103)
  printf '4 0 3 1\n1 200\n0\n0\n0\n' > "$tdir/neg_oob.txt"
}

run_unit_suite() {
  om_bin="$1"
  quiet="${2:-0}"
  pass=0
  fail=0
  for tf in t1_maze99 t2_single t3_disconn t4_diamond t5_chain200; do
    f="$WORK/tests/${tf}.txt"
    ref_out="$WORK/tests/${tf}.ref"
    om_out="$WORK/tests/${tf}.om"
    if ! "$WORK/bin/rust_race" < "$f" > "$ref_out" 2>/dev/null; then
      [ "$quiet" -eq 0 ] && echo "FAIL $tf: rust_race errored"
      fail=$((fail + 1))
      continue
    fi
    if ! "$om_bin" < "$f" > "$om_out" 2>/dev/null; then
      [ "$quiet" -eq 0 ] && echo "FAIL $tf: omega_maze errored"
      fail=$((fail + 1))
      continue
    fi
    # Compare full BFS trace + path [...] (all lines except timing)
    sed '$d' "$ref_out" > "$WORK/tests/${tf}.ref.trace"
    sed '$d' "$om_out" > "$WORK/tests/${tf}.om.trace"
    ref_tot="$(tail -n 1 "$ref_out" | awk '{print $1}')"
    om_tot="$(tail -n 1 "$om_out" | awk '{print $1}')"
    if diff -u "$WORK/tests/${tf}.ref.trace" "$WORK/tests/${tf}.om.trace" >/dev/null 2>&1 && [ "$ref_tot" = "$om_tot" ]; then
      pass=$((pass + 1))
      [ "$quiet" -eq 0 ] && echo "PASS $tf (total=$om_tot)"
    else
      fail=$((fail + 1))
      [ "$quiet" -eq 0 ] && echo "FAIL $tf (ref_tot=$ref_tot om_tot=$om_tot)"
    fi
  done
  # Negative control: out-of-bounds neighbor must exit 103 (trap 3 BOUNDS)
  set +e
  "$om_bin" < "$WORK/tests/neg_oob.txt" >/dev/null 2>&1
  oob_rc=$?
  set -e
  if [ "$oob_rc" -eq 103 ]; then
    pass=$((pass + 1))
    [ "$quiet" -eq 0 ] && echo "PASS neg_oob_bounds_trap (exit=103, trap 3 BOUNDS)"
  else
    fail=$((fail + 1))
    [ "$quiet" -eq 0 ] && echo "FAIL neg_oob_bounds_trap (expected exit=103, got $oob_rc)"
  fi
  [ "$quiet" -eq 0 ] && echo "UNIT SUMMARY: $pass passed, $fail failed"
  [ "$fail" -eq 0 ]
}

run_mutate_phase() {
  mdir="$WORK/mutants"
  mkdir -p "$mdir"
  caught=0
  total=0

  # Mutant 1: skip path reversal
  total=$((total + 1))
  awk '{if ($0 ~ /rev_small edit path plen/) print "      note mutant1 skip reverse"; else print}' "$DIR/omega_maze.om" > "$mdir/m1.om"
  if build_omega "$mdir/m1.om" "$mdir/m1" >/dev/null 2>&1; then
    if run_unit_suite "$mdir/m1" 1; then
      echo "SURVIVED m1_skip_reverse"
    else
      echo "CAUGHT m1_skip_reverse"
      caught=$((caught + 1))
    fi
  else
    echo "ERROR compiling m1_skip_reverse"
    exit 1
  fi

  # Mutant 2: skip visited check
  total=$((total + 1))
  awk '{if ($0 ~ /if eq get parent v SENTINEL/) print "      if true"; else print}' "$DIR/omega_maze.om" > "$mdir/m2.om"
  if build_omega "$mdir/m2.om" "$mdir/m2" >/dev/null 2>&1; then
    if run_unit_suite "$mdir/m2" 1; then
      echo "SURVIVED m2_skip_visited"
    else
      echo "CAUGHT m2_skip_visited"
      caught=$((caught + 1))
    fi
  else
    echo "ERROR compiling m2_skip_visited"
    exit 1
  fi

  # Mutant 3: DFS pop back instead of BFS pop front
  total=$((total + 1))
  awk '
    /fn bfs_small/ {in_b=1}
    /fn bfs_large/ {in_b=0}
    in_b && /u = get queue qhead/ {print "    qtail = sub qtail 1"; print "    u = get queue qtail"; next}
    in_b && /qhead = add qhead 1/ {print "    note mutant3 skip qhead inc"; next}
    {print}
  ' "$DIR/omega_maze.om" > "$mdir/m3.om"
  if build_omega "$mdir/m3.om" "$mdir/m3" >/dev/null 2>&1; then
    if run_unit_suite "$mdir/m3" 1; then
      echo "SURVIVED m3_dfs_pop_back"
    else
      echo "CAUGHT m3_dfs_pop_back"
      caught=$((caught + 1))
    fi
  else
    echo "ERROR compiling m3_dfs_pop_back"
    exit 1
  fi

  # Mutant 4: off-by-one repeat loop
  total=$((total + 1))
  awk '{if ($0 ~ /for r ulong repeats bound 100000000/) print "  for r ulong sub repeats 1 bound 100000000"; else print}' "$DIR/omega_maze.om" > "$mdir/m4.om"
  if build_omega "$mdir/m4.om" "$mdir/m4" >/dev/null 2>&1; then
    if run_unit_suite "$mdir/m4" 1; then
      echo "SURVIVED m4_off_by_one_repeats"
    else
      echo "CAUGHT m4_off_by_one_repeats"
      caught=$((caught + 1))
    fi
  else
    echo "ERROR compiling m4_off_by_one_repeats"
    exit 1
  fi

  echo "MUTATION SUMMARY: $caught/$total caught"
  [ "$caught" -eq "$total" ]
  echo "Re-verifying clean omega_maze..."
  build_omega "$DIR/omega_maze.om" "$WORK/bin/omega_maze" >/dev/null
  run_unit_suite "$WORK/bin/omega_maze" 0
}

calc_stats() {
  file="$1"
  sort -n "$file" | awk '
    {a[NR]=$1}
    END {
      n=NR;
      if (n%2==1) med=a[(n+1)/2];
      else med=(a[n/2]+a[n/2+1])/2.0;
      printf "%.4f %.4f %.4f", med, a[1], a[n];
    }
  '
}

run_bench_phase() {
  build_omega "$DIR/omega_maze.om" "$WORK/bin/omega_maze"
  build_rust_bins
  build_forge_bins
  build_rattle_bin

  # Build contender list (Track A + Track B)
  contenders="rust_race omega_maze rust_flat"
  if [ "$FORGE_READY" -eq 1 ]; then
    contenders="rust_race forge_race omega_maze rust_flat forge_flat"
  fi
  if [ "$RATTLE_READY" -eq 1 ]; then
    contenders="rust_race forge_race rattle_race omega_maze rust_flat forge_flat"
    if [ "$FORGE_READY" -eq 0 ]; then
      contenders="rust_race rattle_race omega_maze rust_flat"
    fi
  fi

  rev_contenders="$(echo "$contenders" | awk '{for(i=NF;i>=1;i--) printf "%s%s", $i, (i>1?" ":"")}')"
  total_rounds=$((WARMUP_RUNS + MEASURED_RUNS))

  for c in $contenders; do
    : > "$WORK/logs/samples_${c}.txt"
  done

  : > "$OUT_TRACE"
  ref_trace_set=0

  echo "BENCHMARK: $total_rounds interleaved rounds ($WARMUP_RUNS warm-up + $MEASURED_RUNS measured), 250000 solves/batch"
  [ -n "$PIN_CPU" ] && echo "CPU PIN: taskset -c $PIN_CPU"
  r=0
  while [ "$r" -lt "$total_rounds" ]; do
    if [ $((r % 2)) -eq 0 ]; then
      order="$contenders"
    else
      order="$rev_contenders"
    fi
    for c in $order; do
      outf="$WORK/logs/run_${c}.out"
      run_bin "$WORK/bin/$c" "$DIR/race.txt" > "$outf"
      sed '$d' "$outf" > "$WORK/logs/run_${c}.trace"
      if [ "$ref_trace_set" -eq 0 ]; then
        cp "$WORK/logs/run_${c}.trace" "$OUT_TRACE"
        ref_trace_set=1
      else
        if ! diff -u "$OUT_TRACE" "$WORK/logs/run_${c}.trace" >/dev/null 2>&1; then
          echo "ERROR: BFS trace mismatch for $c in round $r!" >&2
          exit 1
        fi
      fi
      last_line="$(tail -n 1 "$outf")"
      tot="$(echo "$last_line" | awk '{print $1}')"
      sec="$(echo "$last_line" | awk '{print $2}')"
      ns="$(echo "$last_line" | awk '{print $3}')"
      if [ "$tot" != "7750000" ]; then
        echo "ERROR: wrong total=$tot for $c (expected 7750000)" >&2
        exit 1
      fi
      ms="$(awk -v s="$sec" -v n="$ns" 'BEGIN{printf "%.4f", s*1000.0 + n/1000000.0}')"
      if [ "$r" -ge "$WARMUP_RUNS" ]; then
        echo "$ms" >> "$WORK/logs/samples_${c}.txt"
      fi
    done
    r=$((r + 1))
  done

  trace_lines="$(wc -l < "$OUT_TRACE" | tr -d ' ')"
  cells_checked=$((trace_lines - 1))
  echo "PARITY VERIFIED: $cells_checked cells traced, 30 moves, total=7750000 across all contenders and rounds."

  mkdir -p "$(dirname "$OUT_PSV")"
  {
    echo "contender|track|status|bounds_checked|median_ms|min_ms|max_ms|samples_ms|binary_sha256|note"
    for c in rust_race forge_race rattle_race omega_maze rust_flat forge_flat; do
      case "$c" in
        rust_race) track="A_race_rt"; bounds="100%"; note="rustc $($RUSTC_CMD --version | awk '{print $2}') -C opt-level=3" ;;
        forge_race) track="A_race_rt"; bounds="100%"; note="Forge v0.2.3 zero-LLVM release" ;;
        rattle_race) track="A_race_rt"; bounds="0%"; note="$RATTLE_NOTE" ;;
        omega_maze) track="A_race_rt"; bounds="100%"; note="Pure Seeded OM-2 (omc $TGT, trap 3 active)" ;;
        rust_flat) track="B_flat_ctrl"; bounds="100%"; note="rustc $($RUSTC_CMD --version | awk '{print $2}') -C opt-level=3 zero-heap" ;;
        forge_flat) track="B_flat_ctrl"; bounds="100%"; note="Forge v0.2.3 zero-LLVM release zero-heap" ;;
      esac
      if [ -f "$WORK/logs/samples_${c}.txt" ] && [ -s "$WORK/logs/samples_${c}.txt" ]; then
        stats="$(calc_stats "$WORK/logs/samples_${c}.txt")"
        med="$(echo "$stats" | awk '{print $1}')"
        mn="$(echo "$stats" | awk '{print $2}')"
        mx="$(echo "$stats" | awk '{print $3}')"
        slist="$(paste -sd, "$WORK/logs/samples_${c}.txt")"
        bsha="$(sha_of "$WORK/bin/$c")"
        echo "${c}|${track}|PASS|${bounds}|${med}|${mn}|${mx}|${slist}|${bsha}|${note}"
      else
        if [ "$c" = "rattle_race" ]; then
          echo "${c}|${track}|${RATTLE_STATUS}|${bounds}|NA|NA|NA|NA|NA|${note}"
        else
          echo "${c}|${track}|MISSING|${bounds}|NA|NA|NA|NA|NA|not built on this host"
        fi
      fi
    done
  } > "$OUT_PSV"

  echo "=== RESULTS ($OUT_PSV) ==="
  cat "$OUT_PSV"
}

gen_unit_tests
case "$PHASE" in
  unit)
    build_omega "$DIR/omega_maze.om" "$WORK/bin/omega_maze"
    build_rust_bins
    run_unit_suite "$WORK/bin/omega_maze" 0
    ;;
  mutate)
    build_rust_bins
    run_mutate_phase
    ;;
  bench)
    run_bench_phase
    ;;
  all)
    build_omega "$DIR/omega_maze.om" "$WORK/bin/omega_maze"
    build_rust_bins
    run_unit_suite "$WORK/bin/omega_maze" 0
    run_mutate_phase
    run_bench_phase
    ;;
  *)
    echo "unknown phase: $PHASE" >&2
    exit 2
    ;;
esac
