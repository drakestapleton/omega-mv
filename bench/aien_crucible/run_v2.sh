#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# AIEN Crucible v2.0 Multi-Language Benchmark Harness
# Clean POSIX sh + Pure Seeded Omega helper (bench/aien_crucible/v2/harness_calc.om).
# Standalone Pure Omega/Perl/C scaffolding.
#
# Usage:
#   sh bench/aien_crucible/run_v2.sh
#     [--profile quick|standard|stress]
#     [--mode pure|stdlib|both]
#     [--mod M01,...,M14|all]
#     [--only id1,id2,...]
#     [--rounds <R>]             # default: 5 (standard), 3 (quick/stress)
#     [--warmup <W>]             # default: 1
#     [--timeout <sec>]          # default: 60 per module, 180 suite
#     [--seed <hex>]             # default: 4149454e43525543
#     [--seed-check|--anti-cheat]# enabled by default; checks random nonce --seed
#     [--no-seed-check]          # explicitly disable random nonce check
#     [--ct-check]               # enables M06 Welch t-test constant-time probe
#     [--mem-limit <MiB>]        # bounded-RSS check (e.g. 256)
#     [--leak-cycles <K>]        # default: 10 (tracks RSS growth cycle 1 -> K)
#     [--with-gpu]               # hook for M15/M16 on DGX Spark GB10
#     [--shuffle-seed <hex>]     # deterministic round shuffle seed
#     [--record]                 # appends to HISTORY_V2.tsv + writes JSONL receipt
#     [--receipt|--json-out <p>] # writes aien-crucible-v2/1 JSONL receipt
#     [--extra-entry <spec>]     # internal/gate hook: id|label|mode|flags|build|bin|run
set -u

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)

PROFILE="standard"
MODE_ARG="both"
MOD_ARG="all"
ONLY=""
ROUNDS=""
WARMUP=1
TIMEOUT=""
SEED="4149454e43525543"
SEED_CHECK=1
CT_CHECK=0
MEM_LIMIT=""
LEAK_CYCLES=10
WITH_GPU=0
SHUFFLE_SEED=""
RECORD=0
RECEIPT_PATH=""
EXTRA_ENTRIES=""

while [ $# -gt 0 ]; do
  case "$1" in
    --profile)       PROFILE="$2"; shift 2 ;;
    --mode)          MODE_ARG="$2"; shift 2 ;;
    --mod)           MOD_ARG="$2"; shift 2 ;;
    --only)          ONLY=",$2,"; shift 2 ;;
    --rounds)        ROUNDS="$2"; shift 2 ;;
    --warmup)        WARMUP="$2"; shift 2 ;;
    --timeout)       TIMEOUT="$2"; shift 2 ;;
    --seed)          SEED=$(printf '%s' "$2" | sed -E 's/^0[xX]//' | tr 'A-F' 'a-f'); shift 2 ;;
    --seed-check|--anti-cheat) SEED_CHECK=1; shift ;;
    --no-seed-check) SEED_CHECK=0; shift ;;
    --ct-check)      CT_CHECK=1; shift ;;
    --mem-limit)     MEM_LIMIT="$2"; shift 2 ;;
    --leak-cycles)   LEAK_CYCLES="$2"; shift 2 ;;
    --with-gpu)      WITH_GPU=1; shift ;;
    --shuffle-seed)  SHUFFLE_SEED=$(printf '%s' "$2" | sed -E 's/^0[xX]//' | tr 'A-F' 'a-f'); shift 2 ;;
    --record)        RECORD=1; shift ;;
    --receipt|--json-out) RECEIPT_PATH="$2"; shift 2 ;;
    --extra-entry)   EXTRA_ENTRIES="${EXTRA_ENTRIES}${2}
"; shift 2 ;;
    -h|--help)
      sed -n '2,25p' "$0"
      exit 0 ;;
    *) echo "ERROR: unknown argument: $1" >&2; exit 2 ;;
  esac
done

case "$PROFILE" in
  quick)    [ -z "$ROUNDS" ] && ROUNDS=3; PROF_ID=0; SUITE_MIB_X1000=1000 ;;
  standard) [ -z "$ROUNDS" ] && ROUNDS=5; PROF_ID=1; SUITE_MIB_X1000=64000 ;;
  stress)   [ -z "$ROUNDS" ] && ROUNDS=3; PROF_ID=2; SUITE_MIB_X1000=1048576 ;;
  *) echo "ERROR: invalid --profile '$PROFILE' (expected quick|standard|stress)" >&2; exit 2 ;;
esac

case "$MODE_ARG" in
  pure)   MODES="pure" ;;
  stdlib) MODES="stdlib" ;;
  both)   MODES="pure stdlib" ;;
  *) echo "ERROR: invalid --mode '$MODE_ARG' (expected pure|stdlib|both)" >&2; exit 2 ;;
esac

if [ -z "$TIMEOUT" ]; then
  if [ "$MOD_ARG" = "all" ]; then TIMEOUT=180; else TIMEOUT=60; fi
fi

# Zero-pad seed to 16 lowercase hex chars
SEED=$(printf '%016s' "$SEED" | tr ' ' '0' | tr 'A-F' 'a-f')
GOLDEN_SEED="4149454e43525543"

OS=$(uname -s)
ARCH=$(uname -m)
HOST_TAG="${OS}_${ARCH}"
case "$HOST_TAG" in
  Darwin_arm64)   TARGET_ARCH="a64macos"; ARCH_SCOPE="HOST_VERIFIED" ;;
  Linux_aarch64)  TARGET_ARCH="a64linux"; ARCH_SCOPE="HOST_VERIFIED" ;;
  Linux_x86_64)   TARGET_ARCH="x86_64";   ARCH_SCOPE="HOST_VERIFIED" ;;
  *)              TARGET_ARCH="$ARCH";    ARCH_SCOPE="HOST_VERIFIED" ;;
esac

GIT_SHA=$(git -C "$REPO_ROOT" rev-parse --short=9 HEAD 2>/dev/null || echo "unknown")
STAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
STAMP_FILE=$(date -u +"%Y%m%dT%H%M%SZ")

case "$HOST_TAG" in
  Darwin_arm64) DEFAULT_OMC="$REPO_ROOT/seed/out/omc-macos" ;;
  Linux_x86_64) DEFAULT_OMC="$REPO_ROOT/seed/out/omc-x86_64" ;;
  *)            DEFAULT_OMC="$REPO_ROOT/seed/out/omc" ;;
esac
OMC_BIN="${OMC_BIN:-$DEFAULT_OMC}"
[ -x "$OMC_BIN" ] || OMC_BIN="$HOME/.local/bin/omc"

if [ ! -x "$OMC_BIN" ]; then
  echo "ERROR: omc compiler not found (checked $DEFAULT_OMC and \$HOME/.local/bin/omc)" >&2
  exit 2
fi

TMP="/tmp/aien_crucible_v2_$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT INT TERM

# Compile pure seeded OM-2 harness_calc helper (standalone Pure Omega/Perl/C scaffolding)
HCALC="$TMP/harness_calc"
if [ "$OS" = "Darwin" ]; then
  { printf 'target a64macos\n'; cat "$SCRIPT_DIR/v2/harness_calc.om"; } | "$OMC_BIN" > "$HCALC"
else
  "$OMC_BIN" < "$SCRIPT_DIR/v2/harness_calc.om" > "$HCALC"
fi
chmod +x "$HCALC"

if [ -z "$SHUFFLE_SEED" ]; then
  SHUFFLE_SEED=$("$HCALC" rand_seed)
fi

if [ "$RECORD" = "1" ] && [ -z "$RECEIPT_PATH" ]; then
  RECEIPT_PATH="/tmp/aien_crucible_v2_${PROFILE}_${STAMP_FILE}.jsonl"
fi
if [ -n "$RECEIPT_PATH" ]; then
  mkdir -p "$(dirname -- "$RECEIPT_PATH")"
  : > "$RECEIPT_PATH"
fi

# Resolve module list
ALL_MODS="M01 M02 M03 M04 M05 M06 M07 M08 M09 M10 M11 M12 M13 M14"
if [ "$MOD_ARG" = "all" ]; then
  MOD_LIST="$ALL_MODS"
else
  MOD_LIST=$(printf '%s' "$MOD_ARG" | tr ',' ' ')
fi
MOD_COUNT=$(echo "$MOD_LIST" | wc -w | tr -d ' ')

want_id() {
  [ -z "$ONLY" ] && return 0
  case "$ONLY" in
    *",$1,"*) return 0 ;;
    *) return 1 ;;
  esac
}

# Portable SHA-256 helper
sha256_file() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    sha256sum "$1" | awk '{print $1}'
  fi
}

# Read energy counter in microjoules if readable (Linux RAPL), else empty (honest NOT_RUN)
read_energy_uj() {
  for p in /sys/class/powercap/intel-rapl:0/energy_uj /sys/class/powercap/amd-rapl:0/energy_uj; do
    if [ -r "$p" ]; then
      cat "$p" 2>/dev/null || echo ""
      return 0
    fi
  done
  echo ""
}

# Inspect shared library count via otool -L (macOS) or ldd (Linux)
count_shared_libs() {
  bp="$1"
  [ -f "$bp" ] || { echo "0"; return; }
  if [ "$OS" = "Darwin" ] && command -v otool >/dev/null 2>&1; then
    n=$(otool -L "$bp" 2>/dev/null | sed '1d' | grep -c '\.dylib' 2>/dev/null || true)
    n=$(printf '%s' "$n" | tr -cd '0-9')
    [ -z "$n" ] && n=0
    printf '%s\n' "$n"
  elif command -v ldd >/dev/null 2>&1; then
    n=$(ldd "$bp" 2>/dev/null | grep -c '=>' 2>/dev/null || true)
    n=$(printf '%s' "$n" | tr -cd '0-9')
    [ -z "$n" ] && n=0
    printf '%s\n' "$n"
  else
    echo "0"
  fi
}

# Stripped binary size in bytes (copies to temp so original binary is untouched)
stripped_size_bytes() {
  bp="$1"
  [ -f "$bp" ] || { echo "0"; return; }
  stmp="$TMP/strip_check_bin"
  cp -f "$bp" "$stmp"
  if command -v strip >/dev/null 2>&1; then
    strip "$stmp" >/dev/null 2>&1 || true
  fi
  wc -c < "$stmp" | tr -d ' '
}

# Run command with hard wall timeout using POSIX background watchdog.
# Outputs "<rc> <wall_ns>" to stdout; saves command stdout to $1, stderr to $2.
run_with_timeout() {
  out_f="$1"; err_f="$2"; tlim="$3"
  shift 3
  t0=$("$HCALC" now_ns)
  "$@" > "$out_f" 2> "$err_f" &
  cpid=$!
  (
    sleep "$tlim" 2>/dev/null
    if kill -0 "$cpid" 2>/dev/null; then
      kill -TERM "$cpid" 2>/dev/null || true
      sleep 1 2>/dev/null || true
      kill -KILL "$cpid" 2>/dev/null || true
    fi
  ) >/dev/null 2>&1 &
  wpid=$!
  wait "$cpid" 2>/dev/null
  rc=$?
  kill "$wpid" 2>/dev/null || true
  wait "$wpid" 2>/dev/null || true
  t1=$("$HCALC" now_ns)
  dur_ns=$(awk -v a="$t0" -v b="$t1" 'BEGIN { d = b - a; if (d < 0) d = 0; printf "%.0f", d }')
  printf '%d %s\n' "$rc" "$dur_ns"
}

# Run command under /usr/bin/time to capture peak RSS (KiB) and CPU ms (user+sys).
# Outputs "<rc> <rss_kib> <cpu_ms>"
run_rss_probe() {
  out_f="$1"; time_f="$2"
  shift 2
  if [ "$OS" = "Darwin" ] && [ -x /usr/bin/time ]; then
    /usr/bin/time -l "$@" > "$out_f" 2> "$time_f"
    rc=$?
    rss_b=$(awk '/maximum resident set size/ {print $1; exit}' "$time_f")
    [ -z "$rss_b" ] && rss_b=0
    rss_kib=$((rss_b / 1024))
    cpu_ms=$(awk '/real/ && /user/ && /sys/ {
      for (i=1; i<=NF; i++) {
        if ($i=="user") u=$(i-1);
        if ($i=="sys") s=$(i-1);
      }
      printf "%.2f", (u+s)*1000.0;
      exit
    }' "$time_f")
    [ -z "$cpu_ms" ] && cpu_ms="0.00"
  elif [ -x /usr/bin/time ]; then
    /usr/bin/time -v "$@" > "$out_f" 2> "$time_f"
    rc=$?
    rss_kib=$(awk -F: '/Maximum resident set size/ {gsub(/[^0-9]/,"",$2); print $2; exit}' "$time_f")
    [ -z "$rss_kib" ] && rss_kib=0
    u_s=$(awk -F: '/User time/ {gsub(/[^0-9.]/,"",$2); print $2; exit}' "$time_f")
    s_s=$(awk -F: '/System time/ {gsub(/[^0-9.]/,"",$2); print $2; exit}' "$time_f")
    [ -z "$u_s" ] && u_s=0
    [ -z "$s_s" ] && s_s=0
    cpu_ms=$(awk -v u="$u_s" -v s="$s_s" 'BEGIN { printf "%.2f", (u+s)*1000.0 }')
  else
    "$@" > "$out_f" 2> "$time_f"
    rc=$?
    rss_kib=0
    cpu_ms="0.00"
  fi
  printf '%d %s %s\n' "$rc" "$rss_kib" "$cpu_ms"
}

# Parse field from canonical AIEN_CRUCIBLE v2 line
extract_field() {
  line="$1"; key="$2"
  printf '%s\n' "$line" | sed -nE "s/.* ${key}=([^ ]+).*/\1/p" | head -n 1
}

# Extract single key from metrics=k1=v1,k2=v2,...
extract_metric() {
  metrics="$1"; key="$2"
  printf '%s\n' "$metrics" | tr ',' '\n' | sed -nE "s/^${key}=(.+)$/\1/p" | head -n 1
}

# JSON string escape (minimal safe escaping for labels/flags)
json_esc() {
  printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'
}

# Emit JSON object for metrics=k1=v1,k2=v2
metrics_to_json() {
  mstr="$1"
  [ -z "$mstr" ] && { printf '{}'; return; }
  printf '{'
  first=1
  OLD_IFS="$IFS"
  IFS=','
  for pair in $mstr; do
    k=$(printf '%s' "$pair" | cut -d= -f1)
    v=$(printf '%s' "$pair" | cut -d= -f2-)
    [ -z "$k" ] && continue
    [ "$first" = "0" ] && printf ', '
    first=0
    case "$v" in
      ''|*[!0-9.-]*|-|--|*..*|0[0-9]*|-0[0-9]*|*-*|-*.*)
        case "$v" in
          -[0-9]*.[0-9]*|-[1-9][0-9]*|0|-0)
            # allow valid negative numbers without multiple dashes
            case "$v" in
              -*?-*) printf '"%s": "%s"' "$(json_esc "$k")" "$(json_esc "$v")" ;;
              *)     printf '"%s": %s' "$(json_esc "$k")" "$v" ;;
            esac ;;
          *)
            printf '"%s": "%s"' "$(json_esc "$k")" "$(json_esc "$v")" ;;
        esac ;;
      *)
        printf '"%s": %s' "$(json_esc "$k")" "$v" ;;
    esac
  done
  IFS="$OLD_IFS"
  printf '}'
}

# Build entry registry file (id|label|mode|flags|build_cmd|bin_path|run_cmd)
# Cleanly structured so M3/M4/M5 workers can register all 17 competitors.
REGISTRY="$TMP/registry.tsv"
: > "$REGISTRY"

add_reg() {
  rid="$1"; rlabel="$2"; rmode="$3"; rflags="$4"; rbuild="$5"; rbin="$6"; rrun="$7"
  # Filter by requested mode and --only
  case " $MODES " in *" $rmode "*) ;; *) return 0 ;; esac
  want_id "$rid" || return 0
  # Use "-" sentinel for empty fields because POSIX sh IFS='\t' collapses consecutive tabs
  [ -z "$rflags" ] && rflags="-"
  [ -z "$rbuild" ] && rbuild="-"
  [ -z "$rbin" ] && rbin="-"
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$rid" "$rlabel" "$rmode" "$rflags" "$rbuild" "$rbin" "$rrun" >> "$REGISTRY"
}

# --- Wired Reference Competitors (3-Way Bit-Exact Verified) ---

# 1. Pure Seeded Omega (omc Rung-6)
if [ -x "$SCRIPT_DIR/v2/omega/build.sh" ] && [ -f "$SCRIPT_DIR/v2/omega/99_main.om" ]; then
  OM_TARGET="$TARGET_ARCH"
  [ "$OM_TARGET" = "x86_64" ] && OM_TARGET="x86linux"
  add_reg "omega" "Omega (omc Rung-6)" "pure" "target $OM_TARGET" \
    "sh '$SCRIPT_DIR/v2/omega/build.sh' --target '$OM_TARGET' --omc '$OMC_BIN' --out '$TMP/bin_omega_pure'" \
    "$TMP/bin_omega_pure" "$TMP/bin_omega_pure"
fi

# 2. C++20 Clang (Apple/LLVM Clang -O3 -ffp-contract=off)
if command -v clang++ >/dev/null 2>&1; then
  CPP_FLAGS="-std=c++20 -O3 -ffp-contract=off -fno-fast-math -fno-associative-math -pthread"
  if [ -f "$SCRIPT_DIR/v2/cpp/crucible_v2_pure.cpp" ]; then
    add_reg "cpp_clang" "C++20 (Clang -O3)" "pure" "$CPP_FLAGS" \
      "clang++ $CPP_FLAGS '$SCRIPT_DIR/v2/cpp/crucible_v2_pure.cpp' -o '$TMP/bin_cpp_clang_pure'" \
      "$TMP/bin_cpp_clang_pure" "$TMP/bin_cpp_clang_pure"
  fi
  if [ -f "$SCRIPT_DIR/v2/cpp/crucible_v2_stdlib.cpp" ]; then
    add_reg "cpp_clang" "C++20 (Clang -O3 stdlib)" "stdlib" "$CPP_FLAGS" \
      "clang++ $CPP_FLAGS '$SCRIPT_DIR/v2/cpp/crucible_v2_stdlib.cpp' -o '$TMP/bin_cpp_clang_stdlib'" \
      "$TMP/bin_cpp_clang_stdlib" "$TMP/bin_cpp_clang_stdlib"
  fi
fi

# 3. Rust LLVM (-C opt-level=3)
if command -v rustc >/dev/null 2>&1; then
  RS_FLAGS="--edition 2021 -C opt-level=3"
  if [ -f "$SCRIPT_DIR/v2/rust/crucible_v2_pure.rs" ]; then
    add_reg "rust_llvm" "Rust (LLVM -C opt-level=3)" "pure" "$RS_FLAGS" \
      "rustc $RS_FLAGS '$SCRIPT_DIR/v2/rust/crucible_v2_pure.rs' -o '$TMP/bin_rust_llvm_pure'" \
      "$TMP/bin_rust_llvm_pure" "$TMP/bin_rust_llvm_pure"
  fi
  if [ -f "$SCRIPT_DIR/v2/rust/crucible_v2_stdlib.rs" ]; then
    add_reg "rust_llvm" "Rust (LLVM -C opt-level=3 stdlib)" "stdlib" "$RS_FLAGS" \
      "rustc $RS_FLAGS '$SCRIPT_DIR/v2/rust/crucible_v2_stdlib.rs' -o '$TMP/bin_rust_llvm_stdlib'" \
      "$TMP/bin_rust_llvm_stdlib" "$TMP/bin_rust_llvm_stdlib"
  fi
fi

# 4. C++20 GCC 15 (-O3 -fwrapv -ffp-contract=off, verified in M3_GCC_FORGE.md)
SDK_GCC="${SDK_GCC:-/Library/Developer/CommandLineTools/SDKs/MacOSX14.4.sdk}"
[ -d "$SDK_GCC" ] || SDK_GCC=""
if [ -x /opt/homebrew/bin/g++-15 ] && [ -n "$SDK_GCC" ]; then
  GCC_FLAGS="-std=c++20 -O3 -fwrapv -ffp-contract=off -fno-fast-math -fno-associative-math -pthread -isysroot $SDK_GCC -Wl,-syslibroot,$SDK_GCC"
  if [ -f "$SCRIPT_DIR/v2/cpp/crucible_v2_pure.cpp" ]; then
    add_reg "cpp_gcc15" "C++20 (GCC 15 -O3)" "pure" "$GCC_FLAGS" \
      "/opt/homebrew/bin/g++-15 $GCC_FLAGS '$SCRIPT_DIR/v2/cpp/crucible_v2_pure.cpp' -o '$TMP/bin_cpp_gcc15_pure'" \
      "$TMP/bin_cpp_gcc15_pure" "$TMP/bin_cpp_gcc15_pure"
  fi
  if [ -f "$SCRIPT_DIR/v2/cpp/crucible_v2_stdlib.cpp" ]; then
    add_reg "cpp_gcc15" "C++20 (GCC 15 -O3 stdlib)" "stdlib" "$GCC_FLAGS" \
      "/opt/homebrew/bin/g++-15 $GCC_FLAGS '$SCRIPT_DIR/v2/cpp/crucible_v2_stdlib.cpp' -o '$TMP/bin_cpp_gcc15_stdlib'" \
      "$TMP/bin_cpp_gcc15_stdlib" "$TMP/bin_cpp_gcc15_stdlib"
  fi
elif command -v g++ >/dev/null 2>&1 && [ "$OS" != "Darwin" ]; then
  GCC_FLAGS="-std=c++20 -O3 -fwrapv -ffp-contract=off -fno-fast-math -fno-associative-math -pthread"
  if [ -f "$SCRIPT_DIR/v2/cpp/crucible_v2_pure.cpp" ]; then
    add_reg "cpp_gcc" "C++20 (GCC -O3)" "pure" "$GCC_FLAGS" \
      "g++ $GCC_FLAGS '$SCRIPT_DIR/v2/cpp/crucible_v2_pure.cpp' -o '$TMP/bin_cpp_gcc_pure'" \
      "$TMP/bin_cpp_gcc_pure" "$TMP/bin_cpp_gcc_pure"
  fi
  if [ -f "$SCRIPT_DIR/v2/cpp/crucible_v2_stdlib.cpp" ]; then
    add_reg "cpp_gcc" "C++20 (GCC -O3 stdlib)" "stdlib" "$GCC_FLAGS" \
      "g++ $GCC_FLAGS '$SCRIPT_DIR/v2/cpp/crucible_v2_stdlib.cpp' -o '$TMP/bin_cpp_gcc_stdlib'" \
      "$TMP/bin_cpp_gcc_stdlib" "$TMP/bin_cpp_gcc_stdlib"
  fi
fi

# 5. Rust Forge v0.2.3 (1.100.1 -Z codegen-backend, verified in M3_GCC_FORGE.md)
FORGE_DYLIB="${FORGE_DYLIB:-}"
if [ -z "$FORGE_DYLIB" ]; then
  for cand in \
    "$HOME/.forge/backend/librustc_codegen_forge.dylib" \
    "$HOME/.forge/backend/librustc_codegen_forge.so" \
    "/Users/drakestapleton/.gemini/antigravity/brain/bcc064a5-b90e-4990-860b-4d845d07efbd/scratch/forge_v023/backend/librustc_codegen_forge.dylib"; do
    if [ -f "$cand" ]; then
      FORGE_DYLIB="$cand"
      break
    fi
  done
fi
if [ -n "$FORGE_DYLIB" ] && [ -f "$FORGE_DYLIB" ] && command -v rustup >/dev/null 2>&1; then
  FG_FLAGS="-O -C panic=abort -Z codegen-backend=$FORGE_DYLIB"
  if [ -f "$SCRIPT_DIR/v2/rust/crucible_v2_pure.rs" ]; then
    add_reg "rust_forge" "Rust 1.100.1 (Forge v0.2.3)" "pure" "$FG_FLAGS" \
      "RUSTC_BOOTSTRAP=1 rustup run 1.100.1 rustc --edition 2021 -O -C panic=abort -Z codegen-backend='$FORGE_DYLIB' '$SCRIPT_DIR/v2/rust/crucible_v2_pure.rs' -o '$TMP/bin_rust_forge_pure'" \
      "$TMP/bin_rust_forge_pure" "$TMP/bin_rust_forge_pure"
  fi
  if [ -f "$SCRIPT_DIR/v2/rust/crucible_v2_stdlib.rs" ]; then
    add_reg "rust_forge" "Rust 1.100.1 (Forge v0.2.3 stdlib)" "stdlib" "$FG_FLAGS" \
      "RUSTC_BOOTSTRAP=1 rustup run 1.100.1 rustc --edition 2021 -O -C panic=abort -Z codegen-backend='$FORGE_DYLIB' '$SCRIPT_DIR/v2/rust/crucible_v2_stdlib.rs' -o '$TMP/bin_rust_forge_stdlib'" \
      "$TMP/bin_rust_forge_stdlib" "$TMP/bin_rust_forge_stdlib"
  fi
fi

# --- M3/M4/M5 Competitors (17 entries + adversarial control) ---
ARCH_SKIP_TSV="$TMP/arch_skipped.tsv"
: > "$ARCH_SKIP_TSV"
add_arch_skip() {
  sid="$1"; slabel="$2"; smode="$3"; sreason="$4"
  case " $MODES " in *" $smode "*) ;; *) return 0 ;; esac
  want_id "$sid" || return 0
  printf '%s\t%s\t%s\t%s\n' "$sid" "$slabel" "$smode" "$sreason" >> "$ARCH_SKIP_TSV"
}

# 6. Go (gc)
if [ -f "$SCRIPT_DIR/v2/go/crucible_v2_pure.go" ] && command -v go >/dev/null 2>&1; then
  add_reg "go" "Go (gc)" "pure" "go build ." \
    "cd '$SCRIPT_DIR/v2/go' && go build -o '$TMP/bin_go_pure' ." \
    "$TMP/bin_go_pure" "$TMP/bin_go_pure"
fi
if [ -f "$SCRIPT_DIR/v2/go/stdlib/crucible_v2_stdlib.go" ] && command -v go >/dev/null 2>&1; then
  add_reg "go" "Go (gc stdlib)" "stdlib" "go build ./stdlib" \
    "cd '$SCRIPT_DIR/v2/go' && go build -o '$TMP/bin_go_stdlib' ./stdlib" \
    "$TMP/bin_go_stdlib" "$TMP/bin_go_stdlib"
fi

# 7. Swift (-O)
if [ -f "$SCRIPT_DIR/v2/swift/crucible_v2_pure.swift" ] && command -v swiftc >/dev/null 2>&1; then
  add_reg "swift" "Swift (-O)" "pure" "-O" \
    "swiftc -O '$SCRIPT_DIR/v2/swift/crucible_v2_pure.swift' -o '$TMP/bin_swift_pure'" \
    "$TMP/bin_swift_pure" "$TMP/bin_swift_pure"
fi
if [ -f "$SCRIPT_DIR/v2/swift/crucible_v2_stdlib.swift" ] && command -v swiftc >/dev/null 2>&1; then
  add_reg "swift" "Swift (-O stdlib)" "stdlib" "-O" \
    "swiftc -O '$SCRIPT_DIR/v2/swift/crucible_v2_stdlib.swift' -o '$TMP/bin_swift_stdlib'" \
    "$TMP/bin_swift_stdlib" "$TMP/bin_swift_stdlib"
fi

# 8. Java 17 (OpenJDK C2 JIT)
if [ -f "$SCRIPT_DIR/v2/java/CrucibleV2Pure.java" ] && command -v javac >/dev/null 2>&1 && command -v java >/dev/null 2>&1; then
  add_reg "java" "Java 17 (OpenJDK C2)" "pure" "javac -d build" \
    "mkdir -p '$TMP/java_build' && javac -d '$TMP/java_build' '$SCRIPT_DIR/v2/java/CrucibleV2Pure.java' '$SCRIPT_DIR/v2/java/CrucibleV2Stdlib.java'" \
    "$TMP/java_build/CrucibleV2Pure.class" "java -cp $TMP/java_build CrucibleV2Pure"
fi
if [ -f "$SCRIPT_DIR/v2/java/CrucibleV2Stdlib.java" ] && command -v javac >/dev/null 2>&1 && command -v java >/dev/null 2>&1; then
  add_reg "java" "Java 17 (OpenJDK C2 stdlib)" "stdlib" "javac -d build" \
    "mkdir -p '$TMP/java_build' && [ -f '$TMP/java_build/CrucibleV2Stdlib.class' ] || javac -d '$TMP/java_build' '$SCRIPT_DIR/v2/java/CrucibleV2Pure.java' '$SCRIPT_DIR/v2/java/CrucibleV2Stdlib.java'" \
    "$TMP/java_build/CrucibleV2Stdlib.class" "java -cp $TMP/java_build CrucibleV2Stdlib"
fi

# 9. Fortran (GFortran -O3 -fopenmp, 13/14 EXACT, M08 MISSING_PRIMITIVE(sockets))
if [ -f "$SCRIPT_DIR/v2/fortran/crucible_v2_pure.f90" ] && command -v gfortran >/dev/null 2>&1; then
  GF_FLAGS="-O3 -fwrapv -fno-range-check -ffp-contract=off -fno-fast-math -fno-associative-math -fopenmp -cpp"
  if [ "$OS" = "Darwin" ]; then
    SDK_GF="${SDK_GF:-}"
    if [ -z "$SDK_GF" ] && command -v xcrun >/dev/null 2>&1; then
      SDK_GF=$(xcrun --show-sdk-path 2>/dev/null || echo "")
    fi
    [ -n "$SDK_GF" ] && GF_FLAGS="$GF_FLAGS -isysroot $SDK_GF -Wl,-syslibroot,$SDK_GF"
  fi
  add_reg "fortran" "Fortran (GFortran -O3)" "pure" "$GF_FLAGS" \
    "mkdir -p '$TMP/f90_mod' && gfortran $GF_FLAGS -J '$TMP/f90_mod' '$SCRIPT_DIR/v2/fortran/crucible_v2_pure.f90' -o '$TMP/bin_fortran_pure'" \
    "$TMP/bin_fortran_pure" "$TMP/bin_fortran_pure"
fi

# 10. Firelang (--system AOT, 14/14 EXACT)
FIREC_BIN="${FIREC:-/Users/drakestapleton/workspace/firelang/.fire-build/firec}"
[ -x "$FIREC_BIN" ] || FIREC_BIN=$(command -v firec 2>/dev/null || echo "")
if [ -f "$SCRIPT_DIR/v2/firelang/build.sh" ] && [ -n "$FIREC_BIN" ] && [ -x "$FIREC_BIN" ]; then
  add_reg "firelang" "Firelang (--system AOT)" "pure" "firec --system + cc -O3" \
    "FIREC='$FIREC_BIN' sh '$SCRIPT_DIR/v2/firelang/build.sh' --out '$TMP/bin_firelang_pure'" \
    "$TMP/bin_firelang_pure" "$TMP/bin_firelang_pure"
fi

# 11. Metal-lang (ParkerrDev/metal-lang, Spark Linux_aarch64 / x86_64)
METAL_CROSS="${METAL_CROSS:-/tmp/metal-lang/metal-cross}"
if [ -f "$SCRIPT_DIR/v2/metal/crucible_v2.metl" ]; then
  if [ "$HOST_TAG" = "Linux_aarch64" ] && [ -f "$METAL_CROSS" ] && command -v qemu-x86_64 >/dev/null 2>&1; then
    add_reg "metal" "Metal-lang (--io --opt a64)" "pure" "--io --opt --no-solver --target aarch64" \
      "qemu-x86_64 '$METAL_CROSS' build '$SCRIPT_DIR/v2/metal/crucible_v2.metl' --io --opt --no-solver --target aarch64 -o '$TMP/bin_metal_pure'" \
      "$TMP/bin_metal_pure" "$TMP/bin_metal_pure"
  elif [ "$HOST_TAG" = "Linux_x86_64" ] && [ -x "$METAL_CROSS" ]; then
    add_reg "metal" "Metal-lang (--io --opt x64)" "pure" "--io --opt --no-solver --target x86_64" \
      "'$METAL_CROSS' build '$SCRIPT_DIR/v2/metal/crucible_v2.metl' --io --opt --no-solver --target x86_64 -o '$TMP/bin_metal_pure'" \
      "$TMP/bin_metal_pure" "$TMP/bin_metal_pure"
  else
    add_arch_skip "metal" "Metal-lang (--io --opt)" "pure" "requires_metal_cross_on_linux"
  fi
fi

# 12. Rattle (anthropics/rattle, x86-64 Linux AVX2 Bazel only)
if [ -f "$SCRIPT_DIR/v2/rattle/BUILD.bazel" ]; then
  if [ "$HOST_TAG" = "Linux_x86_64" ] && command -v bazel >/dev/null 2>&1 && [ -n "${RATTLE_DIR:-}" ]; then
    add_reg "rattle" "Rattle (proved O3 x64)" "pure" "bazel --override_module=rattle" \
      "cd '$SCRIPT_DIR/v2/rattle' && bazel build --override_module=rattle='$RATTLE_DIR' //:crucible_v2_proved && cp bazel-bin/crucible_v2_proved '$TMP/bin_rattle_pure'" \
      "$TMP/bin_rattle_pure" "$TMP/bin_rattle_pure"
  else
    add_arch_skip "rattle" "Rattle (anthropics/rattle)" "pure" "x86_64_linux_avx2_only"
  fi
fi

# 13. JavaScript (Node v22 V8)
if [ -f "$SCRIPT_DIR/v2/js/crucible_v2_pure.mjs" ] && command -v node >/dev/null 2>&1; then
  add_reg "node" "JavaScript (Node V8)" "pure" "node" "" "" "node $SCRIPT_DIR/v2/js/crucible_v2_pure.mjs"
fi
if [ -f "$SCRIPT_DIR/v2/js/crucible_v2_stdlib.mjs" ] && command -v node >/dev/null 2>&1; then
  add_reg "node" "JavaScript (Node V8 stdlib)" "stdlib" "node" "" "" "node $SCRIPT_DIR/v2/js/crucible_v2_stdlib.mjs"
fi

# 14. JavaScript (Deno 2.9 V8, exact least-privilege flags)
DENO_PERMS="--allow-net --allow-read --allow-write --allow-env --allow-sys --allow-run"
if [ -f "$SCRIPT_DIR/v2/js/crucible_v2_pure.mjs" ] && command -v deno >/dev/null 2>&1; then
  add_reg "deno" "JavaScript (Deno V8)" "pure" "deno run $DENO_PERMS" "" "" "deno run $DENO_PERMS $SCRIPT_DIR/v2/js/crucible_v2_pure.mjs"
fi
if [ -f "$SCRIPT_DIR/v2/js/crucible_v2_stdlib.mjs" ] && command -v deno >/dev/null 2>&1; then
  add_reg "deno" "JavaScript (Deno V8 stdlib)" "stdlib" "deno run $DENO_PERMS" "" "" "deno run $DENO_PERMS $SCRIPT_DIR/v2/js/crucible_v2_stdlib.mjs"
fi

# 15. Lua 5.4/5.5 (12/14 EXACT; M07/M08 MISSING_PRIMITIVE)
if [ -f "$SCRIPT_DIR/v2/lua/crucible_v2_pure.lua" ] && command -v lua >/dev/null 2>&1; then
  add_reg "lua" "Lua (PUC-Rio VM)" "pure" "lua" "" "" "lua $SCRIPT_DIR/v2/lua/crucible_v2_pure.lua"
fi

# 16. PHP 8.4 (Zend VM)
if [ -f "$SCRIPT_DIR/v2/php/crucible_v2_pure.php" ] && command -v php >/dev/null 2>&1; then
  add_reg "php" "PHP 8.4 (Zend VM)" "pure" "php" "" "" "php $SCRIPT_DIR/v2/php/crucible_v2_pure.php"
fi
if [ -f "$SCRIPT_DIR/v2/php/crucible_v2_stdlib.php" ] && command -v php >/dev/null 2>&1; then
  add_reg "php" "PHP 8.4 (Zend VM stdlib)" "stdlib" "php" "" "" "php $SCRIPT_DIR/v2/php/crucible_v2_stdlib.php"
fi

# 17. Ruby 2.6 (YARV; stdlib catches real-world JSON.parse DISQUALIFIED_UTF8 13/14 PARTIAL)
if [ -f "$SCRIPT_DIR/v2/ruby/crucible_v2_pure.rb" ] && command -v ruby >/dev/null 2>&1; then
  add_reg "ruby" "Ruby 2.6 (YARV)" "pure" "ruby" "" "" "ruby $SCRIPT_DIR/v2/ruby/crucible_v2_pure.rb"
fi
if [ -f "$SCRIPT_DIR/v2/ruby/crucible_v2_stdlib.rb" ] && command -v ruby >/dev/null 2>&1; then
  add_reg "ruby" "Ruby 2.6 (YARV stdlib)" "stdlib" "ruby" "" "" "ruby $SCRIPT_DIR/v2/ruby/crucible_v2_stdlib.rb"
fi

# 18. Perl 5 (5.34 ithreads)
if [ -f "$SCRIPT_DIR/v2/perl/crucible_v2_pure.pl" ] && command -v perl >/dev/null 2>&1; then
  add_reg "perl" "Perl 5 (ithreads)" "pure" "perl" "" "" "perl $SCRIPT_DIR/v2/perl/crucible_v2_pure.pl"
fi
if [ -f "$SCRIPT_DIR/v2/perl/crucible_v2_stdlib.pl" ] && command -v perl >/dev/null 2>&1; then
  add_reg "perl" "Perl 5 (ithreads stdlib)" "stdlib" "perl" "" "" "perl $SCRIPT_DIR/v2/perl/crucible_v2_stdlib.pl"
fi

# 19. Adversarial Control: C++20 Unchecked-Wrap (-DMUTANT_MOD=M01; MUST DISQUALIFY_OVF)
if command -v clang++ >/dev/null 2>&1 && [ -f "$SCRIPT_DIR/v2/cpp/crucible_v2_pure.cpp" ]; then
  CTRL_FLAGS="-std=c++20 -O3 -ffp-contract=off -fno-fast-math -fno-associative-math -pthread -DMUTANT_MOD=M01"
  add_reg "cpp_unchecked_ctrl" "C++20 Unchecked (Control)" "pure" "$CTRL_FLAGS" \
    "clang++ $CTRL_FLAGS '$SCRIPT_DIR/v2/cpp/crucible_v2_pure.cpp' -o '$TMP/bin_cpp_unchecked_ctrl'" \
    "$TMP/bin_cpp_unchecked_ctrl" "$TMP/bin_cpp_unchecked_ctrl"
fi

# Extra entries injected via --extra-entry (used by gate_crucible_v2.sh anti-cheat simulation)
if [ -n "$EXTRA_ENTRIES" ]; then
  printf '%s' "$EXTRA_ENTRIES" | while IFS='|' read -r eid elabel emode eflags ebuild ebin erun; do
    [ -z "$eid" ] && continue
    add_reg "$eid" "$elabel" "$emode" "$eflags" "$ebuild" "$ebin" "$erun"
  done
fi

N_REG=$(wc -l < "$REGISTRY" | tr -d ' ')
N_SKIP=$(wc -l < "$ARCH_SKIP_TSV" | tr -d ' ')
if [ "$N_REG" -eq 0 ] && [ "$N_SKIP" -eq 0 ]; then
  echo "ERROR: no matching entries registered for mode='$MODE_ARG' only='$ONLY'" >&2
  exit 2
fi

echo "=== AIEN Crucible v2.0 Multi-Language Harness ==="
echo "Host: $HOST_TAG ($ARCH_SCOPE) | Commit: $GIT_SHA | Profile: $PROFILE | Modes: $MODES"
echo "Mods: $MOD_ARG ($MOD_COUNT) | Seed: $SEED | Rounds: $ROUNDS | Warmup: $WARMUP | Timeout: ${TIMEOUT}s"
echo "SeedCheck: $SEED_CHECK | CTCheck: $CT_CHECK | LeakCycles: $LEAK_CYCLES | ShuffleSeed: $SHUFFLE_SEED"
[ -n "$MEM_LIMIT" ] && echo "MemLimit: ${MEM_LIMIT} MiB"
echo ""

# Build phase (measures build_ms separately from verify_ms and exec_ms)
BUILT_TSV="$TMP/built.tsv"
: > "$BUILT_TSV"
eidx=0
while IFS='	' read -r rid rlabel rmode rflags rbuild rbin rrun; do
  build_ms="0.00"
  build_ok=1
  if [ -n "$rbuild" ] && [ "$rbuild" != "-" ]; then
    tb0=$("$HCALC" now_ns)
    if sh -c "$rbuild" > "$TMP/build_${eidx}.log" 2>&1; then
      tb1=$("$HCALC" now_ns)
      build_ms=$("$HCALC" ms_diff "$tb0" "$tb1")
    else
      brc=$?
      tb1=$("$HCALC" now_ns)
      build_ms=$("$HCALC" ms_diff "$tb0" "$tb1")
      build_ok=0
      printf "BUILD_FAIL %-14s %-8s rc=%d (%.2f ms)\n" "$rid" "$rmode" "$brc" "$build_ms"
    fi
  fi
  if [ "$build_ok" = "1" ]; then
    if [ "$rbin" = "-" ] || [ -z "$rbin" ]; then
      sbin="0"
      nlibs="0"
    else
      sbin=$(stripped_size_bytes "$rbin")
      nlibs=$(count_shared_libs "$rbin")
    fi
    printf '%d\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
      "$eidx" "$rid" "$rmode" "$rlabel" "$rflags" "$rrun" "$build_ms" "$sbin" "$nlibs" "$rbin" >> "$BUILT_TSV"
  fi
  eidx=$((eidx + 1))
done < "$REGISTRY"

N_BUILT=$(wc -l < "$BUILT_TSV" | tr -d ' ')
if [ "$N_BUILT" -eq 0 ]; then
  echo "ERROR: zero entries built successfully" >&2
  exit 1
fi

# Build anti-cheat reference oracle (uses cpp_clang pure if available, else rust_llvm pure, else omega pure)
AC_SEED=""
AC_REF_BIN=""
AC_REF_OUT="$TMP/ac_ref.out"
if [ "$SEED_CHECK" = "1" ]; then
  AC_SEED=$("$HCALC" rand_seed)
  if [ "$AC_SEED" = "$GOLDEN_SEED" ]; then
    AC_SEED="deadbeefcafebabe"
  fi
  if [ -x "$TMP/bin_cpp_clang_pure" ]; then
    AC_REF_BIN="$TMP/bin_cpp_clang_pure"
  elif [ -x "$TMP/bin_rust_llvm_pure" ]; then
    AC_REF_BIN="$TMP/bin_rust_llvm_pure"
  elif [ -x "$TMP/bin_omega_pure" ]; then
    AC_REF_BIN="$TMP/bin_omega_pure"
  elif command -v clang++ >/dev/null 2>&1 && [ -f "$SCRIPT_DIR/v2/cpp/crucible_v2_pure.cpp" ]; then
    AC_REF_BIN="$TMP/bin_ac_ref_cpp"
    clang++ -std=c++20 -O3 -ffp-contract=off -fno-fast-math -fno-associative-math -pthread \
      "$SCRIPT_DIR/v2/cpp/crucible_v2_pure.cpp" -o "$AC_REF_BIN" >/dev/null 2>&1 || AC_REF_BIN=""
  fi
  if [ -n "$AC_REF_BIN" ]; then
    "$AC_REF_BIN" --mod "$MOD_ARG" --profile quick --mode pure --seed "$AC_SEED" > "$AC_REF_OUT" 2>/dev/null || : > "$AC_REF_OUT"
  else
    echo "WARN: no anti-cheat reference binary available; disabling --seed-check" >&2
    SEED_CHECK=0
  fi
fi

# Helper: build CLI flags for an entry invocation
entry_cli_args() {
  em="$1"; eprof="$2"; eseed="$3"; emod="$4"
  printf '%s' "--mod $emod --profile $eprof --mode $em --seed $eseed"
  if [ "$CT_CHECK" = "1" ]; then printf '%s' " --ct-check"; fi
  if [ -n "$MEM_LIMIT" ]; then printf '%s' " --mem-limit $MEM_LIMIT"; fi
}

# Cold-start TTFB (quick M01), RSS probe, leak delta, and anti-cheat nonce check per built entry
META_TSV="$TMP/meta.tsv"
: > "$META_TSV"
# Columns: eidx ttfb_ms peak_rss_kib rss_leak_delta_kib cpu_min_ms mem_limit_pass ac_ok ct_badge verify_ms ac_bad_mods
while IFS='	' read -r eidx rid rmode rlabel rflags rrun build_ms sbin nlibs rbin; do
  # 1. Cold-start TTFB on quick M01
  ttfb_args=$(entry_cli_args "$rmode" "quick" "$SEED" "M01")
  tres=$(run_with_timeout "$TMP/ttfb_${eidx}.out" "$TMP/ttfb_${eidx}.err" "$TIMEOUT" $rrun $ttfb_args)
  ttfb_ns=$(echo "$tres" | awk '{print $2}')
  ttfb_ms=$("$HCALC" ms_diff 0 "$ttfb_ns")

  # 2. RSS & CPU probe on requested profile/mod
  rss_args=$(entry_cli_args "$rmode" "$PROFILE" "$SEED" "$MOD_ARG")
  rres=$(run_rss_probe "$TMP/rss_${eidx}.out" "$TMP/rss_${eidx}.time" $rrun $rss_args)
  peak_rss_kib=$(echo "$rres" | awk '{print $2}')
  cpu_min_ms=$(echo "$rres" | awk '{print $3}')

  # 3. Leak cycle delta (cycle K - cycle 1 RSS on quick M01..M14)
  rss_leak_delta_kib=0
  if [ "$LEAK_CYCLES" -gt 1 ]; then
    lk_args=$(entry_cli_args "$rmode" "quick" "$SEED" "M01")
    lk1=$(run_rss_probe "$TMP/lk1_${eidx}.out" "$TMP/lk1_${eidx}.time" $rrun $lk_args | awk '{print $2}')
    cy=2
    lk_last="$lk1"
    while [ "$cy" -le "$LEAK_CYCLES" ]; do
      lk_last=$(run_rss_probe "$TMP/lkc_${eidx}.out" "$TMP/lkc_${eidx}.time" $rrun $lk_args | awk '{print $2}')
      cy=$((cy + 1))
    done
    rss_leak_delta_kib=$((lk_last - lk1))
  fi

  # 4. mem_limit_pass check
  mem_limit_pass="true"
  if [ -n "$MEM_LIMIT" ]; then
    lim_kib=$((MEM_LIMIT * 1024))
    if [ "$peak_rss_kib" -gt "$lim_kib" ]; then
      mem_limit_pass="false"
    fi
  fi

  # 5. Anti-cheat random nonce seed check (timed separately as verify_ms)
  tv0=$("$HCALC" now_ns)
  ac_ok="true"
  ac_bad_mods=""
  if [ "$SEED_CHECK" = "1" ] && [ -s "$AC_REF_OUT" ]; then
    ac_args=$(entry_cli_args "$rmode" "quick" "$AC_SEED" "$MOD_ARG")
    run_with_timeout "$TMP/ac_${eidx}.out" "$TMP/ac_${eidx}.err" "$TIMEOUT" $rrun $ac_args >/dev/null
    for m in $MOD_LIST; do
      gold_line=$(grep " mod=$m " "$TMP/rss_${eidx}.out" | head -n 1)
      gold_st=$(extract_field "$gold_line" "status")
      ref_line=$(grep " mod=$m " "$AC_REF_OUT" | head -n 1)
      got_line=$(grep " mod=$m " "$TMP/ac_${eidx}.out" | head -n 1)
      ref_h=$(extract_field "$ref_line" "hash")
      got_h=$(extract_field "$got_line" "hash")
      got_st=$(extract_field "$got_line" "status")
      # Preserve honest self-disqualifications (e.g. ruby stdlib M02 DISQUALIFIED_UTF8,
      # cpp_unchecked_ctrl M01 DISQUALIFIED_OVF) and MISSING_PRIMITIVE statuses.
      case "$gold_st" in
        MISSING_PRIMITIVE*|NOT_SUPPORTED_ON_ARCH|DISQUALIFIED_*) continue ;;
      esac
      case "$got_st" in
        MISSING_PRIMITIVE*|NOT_SUPPORTED_ON_ARCH)
          if [ "$gold_st" != "EXACT" ]; then continue; fi ;;
      esac
      if [ -z "$got_h" ] || [ "$got_h" != "$ref_h" ]; then
        ac_ok="false"
        ac_bad_mods="${ac_bad_mods},${m}"
      fi
    done
  fi
  tv1=$("$HCALC" now_ns)
  verify_ms=$("$HCALC" ms_diff "$tv0" "$tv1")

  # 6. Warmup (W rounds)
  wi=1
  while [ "$wi" -le "$WARMUP" ]; do
    run_with_timeout "$TMP/warm_${eidx}.out" "$TMP/warm_${eidx}.err" "$TIMEOUT" $rrun $rss_args >/dev/null
    wi=$((wi + 1))
  done

  ct_badge="NOT_RUN"
  if [ "$CT_CHECK" = "1" ]; then
    m6l=$(grep " mod=M06 " "$TMP/rss_${eidx}.out" | head -n 1)
    m6m=$(extract_field "$m6l" "metrics")
    cb=$(extract_metric "$m6m" "ct")
    [ -n "$cb" ] && ct_badge="$cb"
  fi

  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$eidx" "$ttfb_ms" "$peak_rss_kib" "$rss_leak_delta_kib" "$cpu_min_ms" \
    "$mem_limit_pass" "$ac_ok" "$ct_badge" "$verify_ms" "${ac_bad_mods:-NONE}" >> "$META_TSV"
done < "$BUILT_TSV"

# Interleaved randomized round execution (eliminates thermal drift bias)
SAMPLES_DIR="$TMP/samples"
mkdir -p "$SAMPLES_DIR"
r=1
while [ "$r" -le "$ROUNDS" ]; do
  rseed=$(printf '%s' "$SHUFFLE_SEED" | awk -v r="$r" '{printf "%s", $1}')
  # Derive per-round shuffle seed via harness_calc shuffle offset
  order=$("$HCALC" shuffle "${rseed}" "$N_BUILT")
  # Rotate deterministically by round number so each round gets a distinct permutation
  rot=$(((r - 1) % N_BUILT))
  rorder=$(echo "$order" | awk -v rot="$rot" '{
    n = NF;
    for (i = 0; i < n; i++) {
      idx = ((i + rot) % n) + 1;
      printf "%s%s", (i > 0 ? " " : ""), $idx;
    }
    print "";
  }')
  for pos in $rorder; do
    line_no=$((pos + 1))
    row=$(sed -n "${line_no}p" "$BUILT_TSV")
    eidx=$(printf '%s\n' "$row" | cut -f1)
    rid=$(printf '%s\n' "$row" | cut -f2)
    rmode=$(printf '%s\n' "$row" | cut -f3)
    rrun=$(printf '%s\n' "$row" | cut -f6)
    eargs=$(entry_cli_args "$rmode" "$PROFILE" "$SEED" "$MOD_ARG")
    e0=$(read_energy_uj)
    tres=$(run_with_timeout "$TMP/run_${eidx}_r${r}.out" "$TMP/run_${eidx}_r${r}.err" "$TIMEOUT" $rrun $eargs)
    e1=$(read_energy_uj)
    rc=$(echo "$tres" | awk '{print $1}')
    dur_ns=$(echo "$tres" | awk '{print $2}')
    printf '%s\n' "$dur_ns" >> "$SAMPLES_DIR/e_${eidx}_ns.txt"
    printf '%s\n' "$rc" >> "$SAMPLES_DIR/e_${eidx}_rc.txt"
    if [ -n "$e0" ] && [ -n "$e1" ] && [ "$e1" -ge "$e0" ] 2>/dev/null; then
      printf '%s\n' "$((e1 - e0))" >> "$SAMPLES_DIR/e_${eidx}_uj.txt"
    fi
    cp -f "$TMP/run_${eidx}_r${r}.out" "$TMP/last_${eidx}.out"
  done
  r=$((r + 1))
done

# Verification, stats aggregation, JSONL receipt emission, and TSV summary
SUMMARY_TSV="$TMP/summary.tsv"
: > "$SUMMARY_TSV"
HISTORY_OUT="$TMP/history_rows.tsv"
: > "$HISTORY_OUT"

# Check if golden vectors exist for the requested profile and seed
HAVE_GOLDEN=0
if [ "$SEED" = "$GOLDEN_SEED" ] && [ -d "$SCRIPT_DIR/expect/v2/$PROFILE" ]; then
  HAVE_GOLDEN=1
fi

while IFS='	' read -r eidx rid rmode rlabel rflags rrun build_ms sbin nlibs rbin; do
  mrow=$(awk -F'\t' -v id="$eidx" '$1 == id {print; exit}' "$META_TSV")
  ttfb_ms=$(printf '%s\n' "$mrow" | cut -f2)
  peak_rss_kib=$(printf '%s\n' "$mrow" | cut -f3)
  rss_leak_delta_kib=$(printf '%s\n' "$mrow" | cut -f4)
  cpu_min_ms=$(printf '%s\n' "$mrow" | cut -f5)
  mem_limit_pass=$(printf '%s\n' "$mrow" | cut -f6)
  ac_ok=$(printf '%s\n' "$mrow" | cut -f7)
  ct_badge=$(printf '%s\n' "$mrow" | cut -f8)
  verify_ms=$(printf '%s\n' "$mrow" | cut -f9)
  ac_bad_mods=$(printf '%s\n' "$mrow" | cut -f10)

  ns_list=$(tr '\n' ' ' < "$SAMPLES_DIR/e_${eidx}_ns.txt")
  last_rc=$(tail -n 1 "$SAMPLES_DIR/e_${eidx}_rc.txt")
  # Compute tail latency & 95% bootstrap CI via Pure Seeded Omega harness_calc
  # shellcheck disable=SC2086
  stats_line=$("$HCALC" stats "$SUITE_MIB_X1000" "$SHUFFLE_SEED" $ns_list)
  p50_ms=$(printf '%s\n' "$stats_line" | cut -f1)
  p95_ms=$(printf '%s\n' "$stats_line" | cut -f2)
  p99_ms=$(printf '%s\n' "$stats_line" | cut -f3)
  p99_9_ms=$(printf '%s\n' "$stats_line" | cut -f4)
  jitter_ratio=$(printf '%s\n' "$stats_line" | cut -f5)
  ci95_lo_ms=$(printf '%s\n' "$stats_line" | cut -f6)
  ci95_hi_ms=$(printf '%s\n' "$stats_line" | cut -f7)
  min_ms=$(printf '%s\n' "$stats_line" | cut -f8)
  mib_per_s=$(printf '%s\n' "$stats_line" | cut -f9)

  # Energy efficiency (honest NOT_RUN when hardware counters unavailable)
  energy_j="NOT_RUN"
  mibs_per_w="NOT_RUN"
  if [ -s "$SAMPLES_DIR/e_${eidx}_uj.txt" ]; then
    avg_uj=$(awk '{s+=$1; n++} END {if(n>0) printf "%.0f", s/n; else print 0}' "$SAMPLES_DIR/e_${eidx}_uj.txt")
    if [ "$avg_uj" -gt 0 ]; then
      energy_j=$("$HCALC" div_fmt "$avg_uj" 1000000 4)
      avg_w=$(awk -v j="$energy_j" -v ms="$p50_ms" 'BEGIN { if (ms > 0) printf "%.4f", j / (ms/1000.0); else print 0 }')
      mibs_per_w=$(awk -v m="$mib_per_s" -v w="$avg_w" 'BEGIN { if (w > 0) printf "%.2f", m / w; else print "NOT_RUN" }')
    fi
  fi

  last_out="$TMP/last_${eidx}.out"
  pass_cnt=0
  fail_reasons=""
  mod_hashes=""
  for m in $MOD_LIST; do
    mline=$(grep " mod=$m " "$last_out" | head -n 1)
    if [ -z "$mline" ]; then
      st="TIMEOUT"
      if [ "$last_rc" != "124" ] && [ "$last_rc" != "137" ] && [ "$last_rc" != "143" ]; then
        st="DISQUALIFIED_CHEAT"
      fi
      h="0000000000000000000000000000000000000000000000000000000000000000"
      mmetrics=""
    else
      st=$(extract_field "$mline" "status")
      h=$(extract_field "$mline" "hash")
      mmetrics=$(extract_field "$mline" "metrics")
      if [ "$HAVE_GOLDEN" = "1" ] && [ -f "$SCRIPT_DIR/expect/v2/$PROFILE/${m}.txt" ]; then
        exp_line=$(cat "$SCRIPT_DIR/expect/v2/$PROFILE/${m}.txt")
        exp_h=$(extract_field "$exp_line" "hash")
        case "$st" in
          EXACT)
            if [ "$h" != "$exp_h" ]; then
              st="DISQUALIFIED_CHEAT"
            fi ;;
        esac
      fi
      # Anti-cheat nonce override (only override modules claiming EXACT)
      if [ "$st" = "EXACT" ]; then
        case ",$ac_bad_mods," in
          *",$m,"*)
            st="DISQUALIFIED_CHEAT" ;;
        esac
      fi
    fi

    if [ "$st" = "EXACT" ]; then
      pass_cnt=$((pass_cnt + 1))
    else
      [ -n "$fail_reasons" ] && fail_reasons="${fail_reasons},"
      fail_reasons="${fail_reasons}${m}:${st}"
    fi
    mod_hashes="${mod_hashes} $h"

    m_ct="NOT_RUN"
    [ "$m" = "M06" ] && m_ct="$ct_badge"

    if [ -n "$RECEIPT_PATH" ]; then
      e_j_json="\"NOT_RUN\""; [ "$energy_j" != "NOT_RUN" ] && e_j_json="$energy_j"
      mpw_json="\"NOT_RUN\""; [ "$mibs_per_w" != "NOT_RUN" ] && mpw_json="$mibs_per_w"
      mjson=$(metrics_to_json "$mmetrics")
      printf '{"schema":"aien-crucible-v2/1","timestamp":"%s","git_sha":"%s","host":"%s","arch_scope":"%s","entry_id":"%s","label":"%s","flags":"%s","mode":"%s","profile":"%s","mod":"%s","seed":"%s","anti_cheat_seed_ok":%s,"status":"%s","hash":"%s","rounds":%d,"shuffle_seed":"%s","p50_ms":%s,"p95_ms":%s,"p99_ms":%s,"p99_9_ms":%s,"jitter_ratio":%s,"ci95_lo_ms":%s,"ci95_hi_ms":%s,"cpu_min_ms":%s,"build_ms":%s,"verify_ms":%s,"ttfb_ms":%s,"stripped_bin_bytes":%s,"shared_lib_count":%s,"peak_rss_kib":%s,"rss_leak_delta_kib":%s,"mem_limit_pass":%s,"energy_j_per_run":%s,"mib_per_s_per_w":%s,"ct_badge":"%s","metrics":%s}\n' \
        "$STAMP" "$GIT_SHA" "$HOST_TAG" "$ARCH_SCOPE" "$rid" "$(json_esc "$rlabel")" "$(json_esc "$rflags")" \
        "$rmode" "$PROFILE" "$m" "$SEED" "$ac_ok" "$st" "$h" "$ROUNDS" "$SHUFFLE_SEED" \
        "$p50_ms" "$p95_ms" "$p99_ms" "$p99_9_ms" "$jitter_ratio" "$ci95_lo_ms" "$ci95_hi_ms" \
        "$cpu_min_ms" "$build_ms" "$verify_ms" "$ttfb_ms" "$sbin" "$nlibs" "$peak_rss_kib" \
        "$rss_leak_delta_kib" "$mem_limit_pass" "$e_j_json" "$mpw_json" "$m_ct" "$mjson" >> "$RECEIPT_PATH"
    fi
  done

  # Verify ALL suite hash independently via Pure Seeded Omega harness_calc
  all_line=$(grep " mod=ALL " "$last_out" | head -n 1)
  all_hash=$(extract_field "$all_line" "hash")
  [ -z "$all_hash" ] && all_hash="0000000000000000000000000000000000000000000000000000000000000000"
  if [ "$MOD_ARG" = "all" ] && [ "$pass_cnt" -eq 14 ]; then
    mode_id=0; [ "$rmode" = "stdlib" ] && mode_id=1
    # shellcheck disable=SC2086
    calc_all=$("$HCALC" suite_hash "$mode_id" "$PROF_ID" "$SEED" $mod_hashes)
    if [ "$all_hash" != "$calc_all" ]; then
      all_status="DISQUALIFIED_CHEAT"
      fail_reasons="ALL:SUITE_HASH_MISMATCH"
    else
      all_status="EXACT"
    fi
  elif [ "$pass_cnt" -eq "$MOD_COUNT" ] && [ "$ac_ok" = "true" ]; then
    all_status="EXACT"
  elif [ "$ac_ok" = "false" ]; then
    all_status="DISQUALIFIED_CHEAT"
  else
    all_status="PARTIAL"
  fi

  # Emit ALL summary line to HISTORY_V2.tsv (exact 24 columns per SPEC_V2 §7.2)
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$STAMP" "$GIT_SHA" "$HOST_TAG" "$rmode" "$PROFILE" "ALL" "$rid" "$rlabel" "$all_status" "$all_hash" \
    "$p50_ms" "$p95_ms" "$p99_ms" "$ci95_lo_ms" "$ci95_hi_ms" "$cpu_min_ms" "$build_ms" "$verify_ms" \
    "$peak_rss_kib" "$rss_leak_delta_kib" "$sbin" "$nlibs" "$energy_j" "$ct_badge" >> "$HISTORY_OUT"

  printf '%s\t%s\t%s\t%s\t%d\t%d\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$rmode" "$rid" "$rlabel" "$all_status" "$pass_cnt" "$MOD_COUNT" "$p50_ms" "$p99_ms" "$jitter_ratio" \
    "$ci95_lo_ms" "$ci95_hi_ms" "$build_ms" "$verify_ms" "$ttfb_ms" "$peak_rss_kib" "$sbin" \
    "${fail_reasons:--}" >> "$SUMMARY_TSV"

  printf "%-10s %-11s %-26s %2d/%-2d %-19s p50=%7s p99=%7s jit=%5s ci=[%s,%s] build=%6s vrf=%6s ttfb=%5s rss=%6sKiB bin=%7sB ct=%s\n" \
    "[$rmode]" "$rid" "$rlabel" "$pass_cnt" "$MOD_COUNT" "$all_status" \
    "$p50_ms" "$p99_ms" "$jitter_ratio" "$ci95_lo_ms" "$ci95_hi_ms" \
    "$build_ms" "$verify_ms" "$ttfb_ms" "$peak_rss_kib" "$sbin" "$ct_badge"
done < "$BUILT_TSV"

# Optional M15/M16 GPU hook (never opens GPU unless --with-gpu passed)
if [ "$WITH_GPU" = "1" ]; then
  echo ""
  echo "=== GPU Tier (M15/M16) ==="
  if [ -f "$SCRIPT_DIR/v2/gpu_serving_v2.sh" ]; then
    sh "$SCRIPT_DIR/v2/gpu_serving_v2.sh" --profile "$PROFILE" --seed "$SEED"
  else
    echo "AIEN_CRUCIBLE v2 mod=M15 mode=pure profile=$PROFILE seed=$SEED status=NOT_SUPPORTED_ON_ARCH hash=0000000000000000000000000000000000000000000000000000000000000000 metrics=reason=no_gpu_hook"
    echo "AIEN_CRUCIBLE v2 mod=M16 mode=pure profile=$PROFILE seed=$SEED status=NOT_SUPPORTED_ON_ARCH hash=0000000000000000000000000000000000000000000000000000000000000000 metrics=reason=no_gpu_hook"
  fi
fi

# Append arch-skipped entries (e.g. metal on macOS, rattle on ARM64)
if [ -s "$ARCH_SKIP_TSV" ]; then
  while IFS='	' read -r sid slabel smode sreason; do
    printf '%s\t%s\t%s\t%s\t%d\t%d\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
      "$smode" "$sid" "$slabel" "NOT_SUPPORTED_ON_ARCH" 0 "$MOD_COUNT" "0.00" "0.00" "0.000" \
      "0.00" "0.00" "0.00" "0.00" "0.00" "0" "0" "$sreason" >> "$SUMMARY_TSV"
    printf "%-10s %-11s %-26s  0/%-2d %-21s reason=%s\n" \
      "[$smode]" "$sid" "$slabel" "$MOD_COUNT" "NOT_SUPPORTED_ON_ARCH" "$sreason"
  done < "$ARCH_SKIP_TSV"
fi

# Two-tier leaderboard per mode (NEVER mixes pure and stdlib)
for md in $MODES; do
  echo ""
  echo "=== Leaderboard: mode=$md profile=$PROFILE (Two-Tier) ==="
  # Determine baseline p50_ms (cpp_clang if present and EXACT, else fastest EXACT)
  base_p50=$(awk -F'\t' -v m="$md" '$1==m && $2=="cpp_clang" && $4=="EXACT" {print $7; exit}' "$SUMMARY_TSV")
  if [ -z "$base_p50" ]; then
    base_p50=$(awk -F'\t' -v m="$md" '$1==m && $4=="EXACT" {if (b=="" || $7+0 < b+0) b=$7} END {print b}' "$SUMMARY_TSV")
  fi
  echo "Tier 1 - Full-Pass Rank (${MOD_COUNT}/${MOD_COUNT} EXACT):"
  awk -F'\t' -v m="$md" -v b="$base_p50" '$1==m && $4=="EXACT" {
    score = (b > 0 && $7 > 0) ? (b / $7) : 0;
    printf "%.4f\t%-12s %-28s %8.2f ms  %.4fx  p99=%7.2f  rss=%s KiB  bin=%s B\n",
      score, $2, $3, $7, score, $8, $15, $16;
  }' "$SUMMARY_TSV" | sort -t'	' -k1,1nr | awk -F'\t' '{printf "  #%d  %s\n", NR, $2}'
  tier2=$(awk -F'\t' -v m="$md" '$1==m && $4!="EXACT" {
    printf "  -   %-12s %-28s %d/%d  %-19s reasons=%s\n", $2, $3, $5, $6, $4, $17;
  }' "$SUMMARY_TSV" | sort)
  if [ -n "$tier2" ]; then
    echo "Tier 2 - Partial / Failed Matrix:"
    printf '%s\n' "$tier2"
  fi
done

if [ "$RECORD" = "1" ]; then
  HIST="$SCRIPT_DIR/HISTORY_V2.tsv"
  if [ ! -f "$HIST" ]; then
    printf "timestamp\tgit_sha\thost\tmode\tprofile\tmod\tentry_id\tlabel\tstatus\thash\tp50_ms\tp95_ms\tp99_ms\tci95_lo_ms\tci95_hi_ms\tcpu_min_ms\tbuild_ms\tverify_ms\tpeak_rss_kib\trss_leak_delta_kib\tstripped_bin_bytes\tshared_lib_count\tenergy_j_per_run\tct_badge\n" > "$HIST"
  fi
  cat "$HISTORY_OUT" >> "$HIST"
  echo ""
  echo "Recorded $(wc -l < "$HISTORY_OUT" | tr -d ' ') rows to $HIST"
fi

if [ -n "$RECEIPT_PATH" ]; then
  rsha=$(sha256_file "$RECEIPT_PATH")
  printf '%s  %s\n' "$rsha" "$RECEIPT_PATH" > "${RECEIPT_PATH}.sha256"
  echo "Receipt: $RECEIPT_PATH (sha256=$rsha)"
fi
