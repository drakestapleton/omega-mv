#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Test, mutation-check, and benchmark Pure Seeded OM-2 omega_sort against
# https://github.com/tczajka/slow-sort (all four 100,000,000-byte datasets).
# Cross-platform: macOS (a64macos) and Linux (a64linux / x86linux).
# All downloaded sources, binaries, generated data, and logs stay under $WORK.
# Usage: sh run_bench.sh [--phase all|prep|unit|mutate|bench] [--work <dir>] [--omc <path>] [--timeout <sec>]
set -eu

DIR="$(cd "$(dirname "$0")" && pwd)"
OS="$(uname -s)"
WORK="/tmp/slow-sort-bench"
RAW_BASE="https://raw.githubusercontent.com/tczajka/slow-sort/main/src"
PHASE="all"
COMP_TIMEOUT=60
OMC_ARG=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --phase) PHASE="$2"; shift 2 ;;
    --work) WORK="$2"; shift 2 ;;
    --omc) OMC_ARG="$2"; shift 2 ;;
    --timeout) COMP_TIMEOUT="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

SRC_DIR="$WORK/src"
BIN_DIR="$WORK/bin"
DATA_DIR="$WORK/data"
TEST_DIR="$WORK/tests"
MUT_DIR="$WORK/mutants"

mkdir -p "$SRC_DIR" "$BIN_DIR" "$DATA_DIR" "$TEST_DIR" "$MUT_DIR"

# Platform tool detection
if command -v sha256sum >/dev/null 2>&1; then
  SHA_CMD="sha256sum"
else
  SHA_CMD="shasum -a 256"
fi

if command -v gsort >/dev/null 2>&1; then
  GSORT_BIN="gsort"
else
  GSORT_BIN="sort"
fi

if [ -x /usr/bin/timeout ]; then
  HAS_GNU_TIMEOUT=1
elif command -v timeout >/dev/null 2>&1; then
  HAS_GNU_TIMEOUT=1
else
  HAS_GNU_TIMEOUT=0
fi

sha256_file() {
  $SHA_CMD "$1" | awk '{print $1}'
}

sha256_pipe() {
  $SHA_CMD | awk '{print $1}'
}

build_omega() {
  if [ -n "$OMC_ARG" ]; then
    sh "$DIR/build.sh" --omc "$OMC_ARG" "$@"
  else
    sh "$DIR/build.sh" "$@"
  fi
}

prep() {
  echo "=== Phase 0: Fetch upstream slow-sort sources & build sorters ==="
  echo "host: $(uname -s) $(uname -m)"
  for f in generate.py sort.cpp sort.rs; do
    if [ ! -s "$SRC_DIR/$f" ]; then
      curl -fsSL "$RAW_BASE/$f" -o "$SRC_DIR/$f"
    fi
    echo "src/$f sha256=$(sha256_file "$SRC_DIR/$f")"
  done

  build_omega --out "$BIN_DIR/omega_sort"
  echo "omega_sort sha256=$(sha256_file "$BIN_DIR/omega_sort")"

  if [ -n "$OMC_ARG" ] && [ -f "$OMC_ARG" ]; then
    echo "omc sha256=$(sha256_file "$OMC_ARG")"
  elif [ "$OS" = "Darwin" ] && [ -f "$DIR/../../seed/out/omc-macos" ]; then
    echo "omc-macos sha256=$(sha256_file "$DIR/../../seed/out/omc-macos")"
  elif [ "$OS" = "Linux" ] && [ -f "$DIR/../../seed/out/omc" ]; then
    echo "omc sha256=$(sha256_file "$DIR/../../seed/out/omc")"
  fi

  # GCC libstdc++ (Linux only, when g++ is real GCC rather than Clang wrapper)
  rm -f "$BIN_DIR/sort-libstdc++" "$BIN_DIR/sort-libc++" "$BIN_DIR/sort-rust"
  if command -v g++ >/dev/null 2>&1; then
    gpp_ver="$(g++ --version 2>&1 | head -n 1)"
    echo "g++: $gpp_ver"
    case "$gpp_ver" in
      *clang*|*Apple*)
        echo "skip gcc_libstdcxx (g++ is clang wrapper)"
        ;;
      *)
        if g++ -O2 -Wall -Wextra -o "$BIN_DIR/sort-libstdc++" "$SRC_DIR/sort.cpp"; then
          echo "built sort-libstdc++"
        fi
        ;;
    esac
  fi

  # Clang libc++ (when clang++ exists and supports -stdlib=libc++)
  if command -v clang++ >/dev/null 2>&1; then
    echo "clang++: $(clang++ --version | head -n 1)"
    if clang++ -O2 -stdlib=libc++ -Wall -Wextra -o "$BIN_DIR/sort-libc++" "$SRC_DIR/sort.cpp" 2>/dev/null; then
      echo "built sort-libc++"
    else
      echo "skip clang_libcxx (libc++ unavailable)"
    fi
  fi

  # Rust sort_unstable (ipnsort)
  if command -v rustc >/dev/null 2>&1; then
    echo "rustc: $(rustc --version)"
    if rustc -O -o "$BIN_DIR/sort-rust" "$SRC_DIR/sort.rs"; then
      echo "built sort-rust"
    fi
  fi

  echo "gsort_bin ($GSORT_BIN): $("$GSORT_BIN" --version | head -n 1)"
  if [ "$OS" = "Darwin" ]; then
    echo "bsd sort: $(/usr/bin/sort --version 2>&1 | head -n 1 || true)"
  fi
}

gen_unit_tests() {
  python3 - "$TEST_DIR" <<'PY'
import os, random, sys

out = sys.argv[1]
os.makedirs(out, exist_ok=True)

# 1. Empty input (0 bytes)
with open(os.path.join(out, "01_empty.bin"), "wb") as f:
    pass

# 2a. Single line with trailing newline
with open(os.path.join(out, "02a_single_nl.bin"), "wb") as f:
    f.write(b"hello omega\n")

# 2b. Single line without trailing newline
with open(os.path.join(out, "02b_single_nonl.bin"), "wb") as f:
    f.write(b"hello omega")

# 3. Empty lines mixed with non-empty lines
with open(os.path.join(out, "03_empty_lines.bin"), "wb") as f:
    f.write(b"\nz\n\na\n\n\nb\naa\na\n")

# 4. High bytes (0x80..0xff) unsigned lex order (exclude 0x0a newline)
with open(os.path.join(out, "04_high_bytes.bin"), "wb") as f:
    vals = [bytes([b, 0x80, 0xff]) for b in range(255, -1, -1) if b != 10]
    vals += [bytes([b]) for b in range(255, -1, -1) if b != 10]
    vals += [b"\x7f", b"\x80", b"\xff", b"\x00", b"\x01", b"\x7f\xff", b"\x80\x00"]
    f.write(b"\n".join(vals) + b"\n")

# 5. 1,000 identical 10 KB strings (lcp_advance + done==cnt)
with open(os.path.join(out, "05_ident_10k.bin"), "wb") as f:
    line = b"q" * 10000 + b"\n"
    f.write(line * 1000)

# 6. 64 reverse-sorted 50 KB strings sharing 49,999-byte prefix
with open(os.path.join(out, "06_shared_prefix_50k.bin"), "wb") as f:
    pfx = b"x" * 49999
    for i in range(63, -1, -1):
        f.write(pfx + bytes([ord("a") + (i % 26)]) + (b"z" if i >= 26 else b"") + b"\n")
    f.write(pfx + b"\n")

# 7. 2 huge 1 MB strings mixed with 50,000 short lines
with open(os.path.join(out, "07_two_1mb.bin"), "wb") as f:
    rng = random.Random(7)
    lines = [b"b" * (rng.randint(1, 5)) for _ in range(25000)]
    lines.append(b"a" * 999999 + b"b")
    lines += [b"c" * (rng.randint(1, 4)) for _ in range(25000)]
    lines.append(b"a" * 1000000)
    rng.shuffle(lines)
    f.write(b"\n".join(lines) + b"\n")

# 8. Random mixed-length lines (100,000 lines, lengths 0..200)
with open(os.path.join(out, "08_random_mixed.bin"), "wb") as f:
    rng = random.Random(8)
    alpha = bytes(range(32, 127))
    for _ in range(100000):
        k = rng.randint(0, 200)
        f.write(bytes(rng.choices(alpha, k=k)) + b"\n")

# 9. Small (<=32) strict-prefix chain (hits sort_small_merge & cmp_lines length tie-break)
with open(os.path.join(out, "09_small_prefix_chain.bin"), "wb") as f:
    lines = [b"p" * k for k in range(20, 0, -1)]
    lines += [b"p" * 10 + b"a", b"p" * 5 + b"b", b""]
    f.write(b"\n".join(lines) + b"\n")
PY
}

run_unit_suite() {
  SORTER="$1"
  LABEL="$2"
  VERBOSE="${3:-1}"
  SUITE_FAIL=0
  SUITE_TOTAL=0
  mkdir -p "$TEST_DIR/ref"

  for f in "$TEST_DIR"/*.bin; do
    name="$(basename "$f")"
    SUITE_TOTAL=$((SUITE_TOTAL + 1))
    ref_out="$TEST_DIR/ref/${name}.ref"
    if [ ! -f "$ref_out" ]; then
      LC_ALL=C "$GSORT_BIN" --parallel=1 < "$f" > "$ref_out"
    fi
    ref_sha="$(sha256_file "$ref_out")"

    got_out="$TEST_DIR/got_${LABEL}_${name}"
    set +e
    "$SORTER" < "$f" > "$got_out" 2>"$TEST_DIR/err_${LABEL}_${name}"
    rc=$?
    set -e

    if [ "$rc" -ne 0 ]; then
      [ "$VERBOSE" = "1" ] && echo "FAIL [$LABEL] $name: exit=$rc"
      SUITE_FAIL=$((SUITE_FAIL + 1))
      continue
    fi
    got_sha="$(sha256_file "$got_out")"
    if [ "$got_sha" != "$ref_sha" ]; then
      [ "$VERBOSE" = "1" ] && echo "FAIL [$LABEL] $name: sha mismatch got=$got_sha ref=$ref_sha"
      SUITE_FAIL=$((SUITE_FAIL + 1))
    else
      [ "$VERBOSE" = "1" ] && echo "PASS [$LABEL] $name (sha256=${got_sha%"${got_sha#????????????}"}...)"
    fi
    rm -f "$got_out" "$TEST_DIR/err_${LABEL}_${name}"
  done

  echo "SUMMARY [$LABEL]: $((SUITE_TOTAL - SUITE_FAIL))/$SUITE_TOTAL passed ($SUITE_FAIL failed)"
  return "$SUITE_FAIL"
}

phase_unit() {
  echo "=== Phase 1: Edge-case & adversarial unit tests ==="
  rm -f "$TEST_DIR"/ref_*.bin
  rm -rf "$TEST_DIR/ref"
  gen_unit_tests
  run_unit_suite "$BIN_DIR/omega_sort" "omega_sort" 1
}

phase_mutate() {
  echo "=== Phase 2: Mutation self-check ==="
  rm -f "$TEST_DIR"/ref_*.bin
  rm -rf "$TEST_DIR/ref"
  gen_unit_tests
  CAUGHT=0
  MUT_TOTAL=3

  # Mutant 1: omit gt length tie-break in cmp_lines (non-equivalent with `le c 0`)
  python3 - "$DIR/omega_sort.om" "$MUT_DIR/m1.om" <<'PY'
import sys
src = open(sys.argv[1]).read()
old = """  if gt la lb
    ret long 1
  end"""
new = """  if gt la lb
    ret long 0
  end"""
assert src.count(old) == 1, f"m1 anchor count={src.count(old)}"
open(sys.argv[2], "w").write(src.replace(old, new, 1))
PY
  build_omega --src "$MUT_DIR/m1.om" --out "$MUT_DIR/m1" >/dev/null
  if run_unit_suite "$MUT_DIR/m1" "mutant1_no_len_tiebreak" 0; then
    echo "SURVIVED: mutant1_no_len_tiebreak"
  else
    echo "CAUGHT: mutant1_no_len_tiebreak"
    CAUGHT=$((CAUGHT + 1))
  fi

  # Mutant 2: omit copying bucket 0 (terminated strings) back from tmp to recs when par==0
  python3 - "$DIR/omega_sort.om" "$MUT_DIR/m2.om" <<'PY'
import sys
src = open(sys.argv[1]).read()
old = """fn copy_done_and_singletons to void
  c0 = get bcnt 0
  if gt c0 0
    p0 = get boff 0
    copy_tmp_to_recs p0 add p0 c0
  end"""
new = """fn copy_done_and_singletons to void
  c0 = get bcnt 0
  if gt c0 999999999
    p0 = get boff 0
    copy_tmp_to_recs p0 add p0 c0
  end"""
assert src.count(old) == 1, f"m2 anchor count={src.count(old)}"
open(sys.argv[2], "w").write(src.replace(old, new, 1))
PY
  build_omega --src "$MUT_DIR/m2.om" --out "$MUT_DIR/m2" >/dev/null
  if run_unit_suite "$MUT_DIR/m2" "mutant2_skip_bucket0_copy" 0; then
    echo "SURVIVED: mutant2_skip_bucket0_copy"
  else
    echo "CAUGHT: mutant2_skip_bucket0_copy"
    CAUGHT=$((CAUGHT + 1))
  fi

  # Mutant 3: off-by-one in lcp_advance (returns d+1 instead of d on mismatch)
  python3 - "$DIR/omega_sort.om" "$MUT_DIR/m3.om" <<'PY'
import sys
src = open(sys.argv[1]).read()
old = """    if lcp_mismatch lo hi d par c0
      ret d
    end"""
new = """    if lcp_mismatch lo hi d par c0
      ret add d 1
    end"""
assert src.count(old) == 1, f"m3 anchor count={src.count(old)}"
open(sys.argv[2], "w").write(src.replace(old, new, 1))
PY
  build_omega --src "$MUT_DIR/m3.om" --out "$MUT_DIR/m3" >/dev/null
  if run_unit_suite "$MUT_DIR/m3" "mutant3_lcp_off_by_one" 0; then
    echo "SURVIVED: mutant3_lcp_off_by_one"
  else
    echo "CAUGHT: mutant3_lcp_off_by_one"
    CAUGHT=$((CAUGHT + 1))
  fi

  echo "MUTATION SUMMARY: $CAUGHT/$MUT_TOTAL mutants caught"
  [ "$CAUGHT" -eq "$MUT_TOTAL" ]

  # Confirm clean binary still passes
  run_unit_suite "$BIN_DIR/omega_sort" "omega_sort_clean" 0
}

parse_time_log() {
  tfile="$1"
  python3 - "$OS" "$tfile" <<'PY'
import re, sys

os_name, path = sys.argv[1], sys.argv[2]
txt = open(path, errors="replace").read()
wall = user = sys_t = rss = "?"
killed = 0

if os_name == "Darwin":
    m = re.search(r"([0-9.]+)\s+real\s+([0-9.]+)\s+user\s+([0-9.]+)\s+sys", txt)
    if m:
        wall, user, sys_t = m.group(1), m.group(2), m.group(3)
    mr = re.search(r"(\d+)\s+maximum resident set size", txt)
    if mr:
        rss = f"{int(mr.group(1)) / (1024 * 1024):.1f} MiB"
    if "command terminated abnormally" in txt:
        killed = 1
else:
    me = re.search(r"Elapsed \(wall clock\) time.*?\):\s*(.+)", txt)
    if me:
        parts = me.group(1).strip().split(":")
        secs = 0.0
        for p in parts:
            secs = secs * 60.0 + float(p)
        wall = f"{secs:.2f}"
    mu = re.search(r"User time \(seconds\):\s*([0-9.]+)", txt)
    if mu:
        user = f"{float(mu.group(1)):.2f}"
    ms = re.search(r"System time \(seconds\):\s*([0-9.]+)", txt)
    if ms:
        sys_t = f"{float(ms.group(1)):.2f}"
    mr = re.search(r"Maximum resident set size \(kbytes\):\s*(\d+)", txt)
    if mr:
        rss = f"{int(mr.group(1)) / 1024.0:.1f} MiB"
    mx = re.search(r"Exit status:\s*(\d+)", txt)
    if mx and int(mx.group(1)) in (124, 137, 142, 143):
        killed = 1
    if "Command terminated by signal" in txt:
        killed = 1

print(f"{wall}|{user}|{sys_t}|{rss}|{killed}")
PY
}

run_timed() {
  ds="$1"
  label="$2"
  infile="$3"
  ref_sha="$4"
  timeout_s="$5"
  shift 5

  tfile="$WORK/time_${ds}_${label}.log"
  hfile="$WORK/sha_${ds}_${label}.log"
  set +e
  if [ "$OS" = "Darwin" ]; then
    if [ "$timeout_s" -gt 0 ]; then
      /usr/bin/time -l perl -e 'my $t=shift; $SIG{ALRM}=sub{exit 124}; alarm $t; exec @ARGV or exit 127' "$timeout_s" "$@" < "$infile" 2>"$tfile" | sha256_pipe > "$hfile"
      ps_rc=$?
    else
      /usr/bin/time -l "$@" < "$infile" 2>"$tfile" | sha256_pipe > "$hfile"
      ps_rc=$?
    fi
  else
    if [ "$timeout_s" -gt 0 ] && [ "$HAS_GNU_TIMEOUT" = "1" ]; then
      /usr/bin/time -v timeout --signal=KILL "$timeout_s" "$@" < "$infile" 2>"$tfile" | sha256_pipe > "$hfile"
      ps_rc=$?
    elif [ "$timeout_s" -gt 0 ]; then
      /usr/bin/time -v perl -e 'my $t=shift; $SIG{ALRM}=sub{exit 124}; alarm $t; exec @ARGV or exit 127' "$timeout_s" "$@" < "$infile" 2>"$tfile" | sha256_pipe > "$hfile"
      ps_rc=$?
    else
      /usr/bin/time -v "$@" < "$infile" 2>"$tfile" | sha256_pipe > "$hfile"
      ps_rc=$?
    fi
  fi
  set -e

  parsed="$(parse_time_log "$tfile")"
  wall="$(printf "%s" "$parsed" | cut -d'|' -f1)"
  user_t="$(printf "%s" "$parsed" | cut -d'|' -f2)"
  sys_t="$(printf "%s" "$parsed" | cut -d'|' -f3)"
  rss_mb="$(printf "%s" "$parsed" | cut -d'|' -f4)"
  killed="$(printf "%s" "$parsed" | cut -d'|' -f5)"
  got_sha="$(cat "$hfile" 2>/dev/null || echo "")"

  if [ -n "$ref_sha" ] && [ "$got_sha" = "$ref_sha" ]; then
    parity="EXACT"
  elif [ -z "$ref_sha" ]; then
    parity="REF"
  elif [ "$killed" = "1" ] || awk -v w="${wall:-0}" -v t="$timeout_s" 'BEGIN{exit !(t>0 && w>=t-0.5)}' 2>/dev/null; then
    parity="TIMEOUT(>${timeout_s}s)"
  else
    parity="MISMATCH(rc=$ps_rc)"
  fi

  printf "%-22s wall=%7ss  user=%6ss  sys=%5ss  rss=%10s  parity=%-15s  sha256=%.16s...\n" "$label" "${wall:-?}" "${user_t:-?}" "${sys_t:-?}" "$rss_mb" "$parity" "${got_sha:-none}"
  echo "$ds|$label|$wall|$user_t|$sys_t|$rss_mb|$parity|$got_sha" >> "$WORK/results.psv"
}

phase_bench() {
  echo "=== Phase 3: Full 100,000,000-byte tczajka/slow-sort benchmark ==="
  if [ ! -s "$DATA_DIR/random.txt" ] || [ ! -s "$DATA_DIR/slow-libstdc++-16.txt" ] || [ ! -s "$DATA_DIR/slow-libc++-23.txt" ] || [ ! -s "$DATA_DIR/slow-rust-1.100.txt" ]; then
    echo "Generating 4 x 100 MB datasets in $WORK/data/ ..."
    (cd "$WORK" && python3 "$SRC_DIR/generate.py")
  fi
  ls -la "$DATA_DIR"
  wc -lc "$DATA_DIR"/*.txt

  rm -f "$WORK/results.psv"

  for ds in random.txt slow-libstdc++-16.txt slow-libc++-23.txt slow-rust-1.100.txt; do
    f="$DATA_DIR/$ds"
    echo ""
    echo "--- Dataset: $ds ---"
    echo "dataset=$ds" >> "$WORK/results.psv"

    # Reference: GNU sort --parallel=1 (LC_ALL=C)
    ref_sha="$(LC_ALL=C "$GSORT_BIN" --parallel=1 < "$f" | sha256_pipe)"
    run_timed "$ds" "gsort_p1" "$f" "$ref_sha" 0 env LC_ALL=C "$GSORT_BIN" --parallel=1

    # Pure Seeded Omega
    run_timed "$ds" "omega_sort" "$f" "$ref_sha" 0 "$BIN_DIR/omega_sort"

    # Apple BSD sort (Darwin only)
    if [ "$OS" = "Darwin" ]; then
      run_timed "$ds" "bsd_sort" "$f" "$ref_sha" "$COMP_TIMEOUT" env LC_ALL=C /usr/bin/sort
    fi

    # GCC libstdc++ (Linux)
    if [ -x "$BIN_DIR/sort-libstdc++" ]; then
      if [ "$ds" = "random.txt" ]; then
        run_timed "$ds" "gcc_libstdcxx" "$f" "$ref_sha" 0 "$BIN_DIR/sort-libstdc++"
      else
        run_timed "$ds" "gcc_libstdcxx" "$f" "$ref_sha" "$COMP_TIMEOUT" "$BIN_DIR/sort-libstdc++"
      fi
    fi

    # Clang libc++
    if [ -x "$BIN_DIR/sort-libc++" ]; then
      if [ "$ds" = "random.txt" ]; then
        run_timed "$ds" "clang_libcxx" "$f" "$ref_sha" 0 "$BIN_DIR/sort-libc++"
      else
        run_timed "$ds" "clang_libcxx" "$f" "$ref_sha" "$COMP_TIMEOUT" "$BIN_DIR/sort-libc++"
      fi
    fi

    # Rust sort_unstable (ipnsort)
    if [ -x "$BIN_DIR/sort-rust" ]; then
      if [ "$ds" = "random.txt" ]; then
        run_timed "$ds" "rustc_sort_unstable" "$f" "$ref_sha" 0 "$BIN_DIR/sort-rust"
      else
        run_timed "$ds" "rustc_sort_unstable" "$f" "$ref_sha" "$COMP_TIMEOUT" "$BIN_DIR/sort-rust"
      fi
    fi
  done

  echo ""
  echo "=== Verify omega_sort EXACT parity across all 4 datasets ==="
  grep "|omega_sort|" "$WORK/results.psv"
  OM_EXACT="$(grep -c "|omega_sort|.*|EXACT|" "$WORK/results.psv")"
  echo "omega_sort EXACT: $OM_EXACT/4"
  [ "$OM_EXACT" -eq 4 ]
}

case "$PHASE" in
  prep) prep ;;
  unit) prep; phase_unit ;;
  mutate) prep; phase_mutate ;;
  bench) prep; phase_bench ;;
  all) prep; phase_unit; phase_mutate; phase_bench ;;
  *) echo "unknown phase: $PHASE" >&2; exit 2 ;;
esac
