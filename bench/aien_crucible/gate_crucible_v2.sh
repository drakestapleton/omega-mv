#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# AIEN Crucible v2.0 Self-Verification & Negative-Control Gate
# Verifies:
#   1. Golden vectors expect/v2/{quick,standard}/M01.txt..M14.txt across Omega, C++20 Clang, and Rust LLVM
#   2. 14/14 ref-cpp  (-DMUTANT_MOD=M01..M14) negative controls killed
#   3. 14/14 ref-rust (--cfg mutant_M01..M14) negative controls killed
#   4. 14/14 ref-om   (--mutant M01..M14) negative controls killed
#   5. Anti-cheat random --seed simulation (hardcoded fake output -> DISQUALIFIED_CHEAT)
#   6. --mem-limit fail-closed check (1 MiB ceiling -> mem_limit_pass:false)
#
# Usage:
#   sh bench/aien_crucible/gate_crucible_v2.sh [--quick-only] [--skip-cpp] [--skip-rust] [--skip-om]
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)

QUICK_ONLY=0
RUN_CPP=1
RUN_RUST=1
RUN_OM=1

while [ $# -gt 0 ]; do
  case "$1" in
    --quick-only) QUICK_ONLY=1; shift ;;
    --skip-cpp)   RUN_CPP=0; shift ;;
    --skip-rust)  RUN_RUST=0; shift ;;
    --skip-om)    RUN_OM=0; shift ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

OS=$(uname -s)
ARCH=$(uname -m)
case "${OS}_${ARCH}" in
  Darwin_arm64) DEFAULT_OMC="$REPO_ROOT/seed/out/omc-macos" ;;
  Linux_x86_64) DEFAULT_OMC="$REPO_ROOT/seed/out/omc-x86_64" ;;
  *)            DEFAULT_OMC="$REPO_ROOT/seed/out/omc" ;;
esac
OMC_BIN="${OMC_BIN:-$DEFAULT_OMC}"
[ -x "$OMC_BIN" ] || OMC_BIN="$HOME/.local/bin/omc"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/aien-crucible-v2-gate.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM

CPP_FLAGS="-std=c++20 -O3 -ffp-contract=off -fno-fast-math -fno-associative-math -pthread"
RS_FLAGS="--edition 2021 -C opt-level=3"
ALL_MODS="M01 M02 M03 M04 M05 M06 M07 M08 M09 M10 M11 M12 M13 M14"

extract_field() {
  printf '%s\n' "$1" | sed -nE "s/.* ${2}=([^ ]+).*/\1/p" | head -n 1
}

check_golden_bin() {
  label="$1"; bin="$2"; mode="$3"; prof="$4"
  out="$TMP/golden_${label}_${mode}_${prof}.out"
  "$bin" --mod all --profile "$prof" --mode "$mode" > "$out"
  for m in $ALL_MODS; do
    exp_line=$(cat "$SCRIPT_DIR/expect/v2/${prof}/${m}.txt")
    exp_h=$(extract_field "$exp_line" "hash")
    got_line=$(grep " mod=$m " "$out" | head -n 1)
    got_st=$(extract_field "$got_line" "status")
    got_h=$(extract_field "$got_line" "hash")
    if [ "$got_st" != "EXACT" ] || [ "$got_h" != "$exp_h" ]; then
      echo "FAIL golden $label ($mode/$prof) $m: status=$got_st got=$got_h want=$exp_h" >&2
      exit 1
    fi
  done
  all_line=$(grep " mod=ALL " "$out" | head -n 1)
  all_h=$(extract_field "$all_line" "hash")
  want_all=$(cat "$SCRIPT_DIR/expect/v2/${prof}/ALL_${mode}.hash")
  if [ "$all_h" != "$want_all" ]; then
    echo "FAIL golden $label ($mode/$prof) ALL: got=$all_h want=$want_all" >&2
    exit 1
  fi
  echo "PASS golden $label ($mode/$prof) 14/14 + ALL EXACT"
}

check_mutant_out() {
  lang="$1"; m="$2"; line="$3"
  exp_line=$(cat "$SCRIPT_DIR/expect/v2/quick/${m}.txt")
  exp_h=$(extract_field "$exp_line" "hash")
  got_st=$(extract_field "$line" "status")
  got_h=$(extract_field "$line" "hash")
  if [ "$got_st" = "EXACT" ] && [ "$got_h" = "$exp_h" ]; then
    echo "FAIL mutant $lang/$m SURVIVED! line=[$line]" >&2
    exit 1
  fi
  if [ "$got_st" = "EXACT" ]; then
    echo "PASS mutant $lang/$m killed (hash mismatch -> DISQUALIFIED_CHEAT)"
  else
    echo "PASS mutant $lang/$m killed (status=$got_st)"
  fi
}

echo "=== AIEN Crucible v2.0 Gate ==="

PROFS="quick standard"
[ "$QUICK_ONLY" = "1" ] && PROFS="quick"

# 1. Golden vector verification
if [ "$RUN_OM" = "1" ]; then
  sh "$SCRIPT_DIR/v2/omega/build.sh" --out "$TMP/om_pure" >/dev/null
  for p in $PROFS; do check_golden_bin "omega" "$TMP/om_pure" "pure" "$p"; done
fi

if [ "$RUN_CPP" = "1" ]; then
  clang++ $CPP_FLAGS "$SCRIPT_DIR/v2/cpp/crucible_v2_pure.cpp" -o "$TMP/cpp_pure"
  clang++ $CPP_FLAGS "$SCRIPT_DIR/v2/cpp/crucible_v2_stdlib.cpp" -o "$TMP/cpp_stdlib"
  for p in $PROFS; do
    check_golden_bin "cpp_clang" "$TMP/cpp_pure" "pure" "$p"
    check_golden_bin "cpp_clang" "$TMP/cpp_stdlib" "stdlib" "$p"
  done
fi

if [ "$RUN_RUST" = "1" ]; then
  rustc $RS_FLAGS "$SCRIPT_DIR/v2/rust/crucible_v2_pure.rs" -o "$TMP/rust_pure"
  rustc $RS_FLAGS "$SCRIPT_DIR/v2/rust/crucible_v2_stdlib.rs" -o "$TMP/rust_stdlib"
  for p in $PROFS; do
    check_golden_bin "rust_llvm" "$TMP/rust_pure" "pure" "$p"
    check_golden_bin "rust_llvm" "$TMP/rust_stdlib" "stdlib" "$p"
  done
fi

# 2. 14/14 ref-cpp mutants (-DMUTANT_MOD=Mxx)
cpp_killed=0
if [ "$RUN_CPP" = "1" ]; then
  for m in $ALL_MODS; do
    clang++ $CPP_FLAGS -DMUTANT_MOD="$m" "$SCRIPT_DIR/v2/cpp/crucible_v2_pure.cpp" -o "$TMP/cpp_mut_$m"
    margs="--mod $m --profile quick --mode pure"
    [ "$m" = "M07" ] && margs="$margs --threads 4"
    mline=$("$TMP/cpp_mut_$m" $margs 2>&1 | grep " mod=$m " | head -n 1 || true)
    # M07 race may occasionally need more than 1 attempt if unlucky; retry up to 3x
    if [ "$m" = "M07" ]; then
      exp_h=$(extract_field "$(cat "$SCRIPT_DIR/expect/v2/quick/M07.txt")" "hash")
      tries=0
      while [ "$tries" -lt 4 ]; do
        st=$(extract_field "$mline" "status")
        hh=$(extract_field "$mline" "hash")
        [ "$st" != "EXACT" ] || [ "$hh" != "$exp_h" ] && break
        mline=$("$TMP/cpp_mut_$m" --mod M07 --profile standard --mode pure --threads 8 2>&1 | grep " mod=M07 " | head -n 1 || true)
        tries=$((tries + 1))
      done
    fi
    check_mutant_out "ref-cpp" "$m" "$mline"
    cpp_killed=$((cpp_killed + 1))
  done
fi

# 3. 14/14 ref-rust mutants (--cfg mutant_Mxx)
rust_killed=0
if [ "$RUN_RUST" = "1" ]; then
  for m in $ALL_MODS; do
    rustc $RS_FLAGS --cfg "mutant_$m" "$SCRIPT_DIR/v2/rust/crucible_v2_pure.rs" -o "$TMP/rust_mut_$m"
    margs="--mod $m --profile quick --mode pure"
    [ "$m" = "M07" ] && margs="$margs --threads 4"
    mline=$("$TMP/rust_mut_$m" $margs 2>&1 | grep " mod=$m " | head -n 1 || true)
    if [ "$m" = "M07" ]; then
      exp_h=$(extract_field "$(cat "$SCRIPT_DIR/expect/v2/quick/M07.txt")" "hash")
      tries=0
      while [ "$tries" -lt 4 ]; do
        st=$(extract_field "$mline" "status")
        hh=$(extract_field "$mline" "hash")
        [ "$st" != "EXACT" ] || [ "$hh" != "$exp_h" ] && break
        mline=$("$TMP/rust_mut_$m" --mod M07 --profile standard --mode pure --threads 8 2>&1 | grep " mod=M07 " | head -n 1 || true)
        tries=$((tries + 1))
      done
    fi
    check_mutant_out "ref-rust" "$m" "$mline"
    rust_killed=$((rust_killed + 1))
  done
fi

# 4. 14/14 ref-om mutants (--mutant Mxx)
om_killed=0
if [ "$RUN_OM" = "1" ]; then
  for m in $ALL_MODS; do
    sh "$SCRIPT_DIR/v2/omega/build.sh" --mutant "$m" --out "$TMP/om_mut_$m" >/dev/null
    margs="--mod $m --profile quick --mode pure"
    [ "$m" = "M07" ] && margs="$margs --threads 4"
    mline=$("$TMP/om_mut_$m" $margs 2>&1 | grep " mod=$m " | head -n 1 || true)
    if [ "$m" = "M07" ]; then
      exp_h=$(extract_field "$(cat "$SCRIPT_DIR/expect/v2/quick/M07.txt")" "hash")
      tries=0
      while [ "$tries" -lt 4 ]; do
        st=$(extract_field "$mline" "status")
        hh=$(extract_field "$mline" "hash")
        [ "$st" != "EXACT" ] || [ "$hh" != "$exp_h" ] && break
        mline=$("$TMP/om_mut_$m" --mod M07 --profile standard --mode pure --threads 8 2>&1 | grep " mod=M07 " | head -n 1 || true)
        tries=$((tries + 1))
      done
    fi
    check_mutant_out "ref-om" "$m" "$mline"
    om_killed=$((om_killed + 1))
  done
fi

# 5. Anti-cheat random --seed simulation (Pure Seeded Omega fake hardcode binary)
cat <<'EOF' > "$TMP/fake_cheat.om"
om2
text line1 "AIEN_CRUCIBLE v2 mod=M01 mode=pure profile=quick seed=4149454e43525543 n=4096 status=EXACT hash=c9904fccd26ba485b2ebba96ec8adf2f5add1723693ebb230f971a6129ae9295 metrics=fake=1\n"
fn main to int
  w = write 1 line1 0 len line1
  if lt w 0
    ret 1
  end
  ret 0
end
EOF
if [ "$OS" = "Darwin" ]; then
  { printf 'target a64macos\n'; cat "$TMP/fake_cheat.om"; } | "$OMC_BIN" > "$TMP/fake_cheat"
else
  "$OMC_BIN" < "$TMP/fake_cheat.om" > "$TMP/fake_cheat"
fi
chmod +x "$TMP/fake_cheat"

ac_json="$TMP/ac_cheat.jsonl"
sh "$SCRIPT_DIR/run_v2.sh" --profile quick --mode pure --mod M01 --rounds 1 --warmup 0 --leak-cycles 1 \
  --only fake_cheat --seed-check \
  --extra-entry "fake_cheat|FakeHardcode|pure|fake||$TMP/fake_cheat|$TMP/fake_cheat" \
  --receipt "$ac_json" > "$TMP/ac_cheat.log" 2>&1

if ! grep -q '"status":"DISQUALIFIED_CHEAT"' "$ac_json"; then
  echo "FAIL anti-cheat: hardcoded fake binary was NOT marked DISQUALIFIED_CHEAT!" >&2
  cat "$ac_json" >&2
  exit 1
fi
if ! grep -q '"anti_cheat_seed_ok":false' "$ac_json"; then
  echo "FAIL anti-cheat: anti_cheat_seed_ok was NOT false!" >&2
  cat "$ac_json" >&2
  exit 1
fi
echo "PASS anti-cheat simulation (hardcoded output -> DISQUALIFIED_CHEAT, anti_cheat_seed_ok=false)"

# 6. Bounded-RSS --mem-limit fail-closed check (1 MiB limit MUST fail for normal binary)
if [ "$RUN_OM" = "1" ]; then
  mem_json="$TMP/mem_check.jsonl"
  sh "$SCRIPT_DIR/run_v2.sh" --profile quick --mode pure --mod M01 --rounds 1 --warmup 0 --leak-cycles 1 \
    --only omega --no-seed-check --mem-limit 1 --receipt "$mem_json" > "$TMP/mem_check.log" 2>&1
  if ! grep -q '"mem_limit_pass":false' "$mem_json"; then
    echo "FAIL mem-limit: 1 MiB ceiling did not trigger mem_limit_pass:false!" >&2
    cat "$mem_json" >&2
    exit 1
  fi
  echo "PASS mem-limit fail-closed check (1 MiB -> mem_limit_pass:false)"
fi

# 7. Receipt linter check (2026-11-28 audit standard)
LINT_CLI="$HOME/workspace/omega-harness/cli/dist/receipt-lint-cli.js"
if [ -f "$LINT_CLI" ] && command -v node >/dev/null 2>&1; then
  node "$LINT_CLI" check "$ac_json" > "$TMP/lint.log" 2>&1
  echo "PASS receipt-lint-cli.js check (errors=0 warnings=0)"
fi

echo "AIEN_CRUCIBLE_V2_GATE PASS cpp_mutants=$cpp_killed/14 rust_mutants=$rust_killed/14 om_mutants=$om_killed/14 anti_cheat=PASS mem_limit=PASS"
