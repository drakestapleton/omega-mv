#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# test-seed-a64.sh -- standalone Omega 2.0.0 Primary AArch64 seed-ladder gate.
# Cold-births the complete AArch64 chain from the 408-byte seed0.hex
# (seed0 -> hex1 -> asm2 -> om4 -> omc stage1..3 -> omc_compose -> omc_uni stage1..3)
# and cross-emits omc-macos (a64macos) and omc-x86_64 (x86linux) strictly from the
# cold-born uni_stage3 binary, then runs all required negative controls.
#
# Usage:
#   sh seed/challenge/test-seed-a64.sh [--expect FILE] [--out DIR] [--tree DIR] [--only-positive]
#
# Exit codes:
#   0 = PASS
#   1 = FAIL
#   2 = usage / invalid arguments
#   3 = NOT_RUN (host/arch mismatch, missing table, or missing pin commit)

set -u

SELF_DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SELF="$SELF_DIR/$(basename "$0")"
R=$(CDPATH= cd -- "$SELF_DIR/../.." && pwd)

EXP=
TREE=
OUT="$R/build/seed/test-seed-a64"
ONLY_POSITIVE=0
DRIFT_UNI_STAGE=

usage() {
  echo "usage: test-seed-a64.sh [--expect FILE] [--out DIR] [--tree DIR] [--only-positive]" >&2
  exit 2
}

while [ $# -gt 0 ]; do
  case $1 in
    --expect)
      [ $# -ge 2 ] || usage
      [ -n "$2" ] || { echo "TEST_SEED_A64 FAIL: --expect cannot be empty" >&2; exit 2; }
      EXP=$2
      shift 2
      ;;
    --tree)
      [ $# -ge 2 ] || usage
      [ -n "$2" ] || { echo "TEST_SEED_A64 FAIL: --tree cannot be empty" >&2; exit 2; }
      TREE=$2
      shift 2
      ;;
    --out)
      [ $# -ge 2 ] || usage
      [ -n "$2" ] || { echo "TEST_SEED_A64 FAIL: --out cannot be empty" >&2; exit 2; }
      OUT=$2
      shift 2
      ;;
    --only-positive)
      ONLY_POSITIVE=1
      shift
      ;;
    --test-drift-uni-stage)
      [ $# -ge 2 ] || usage
      case $2 in
        1|2|3) DRIFT_UNI_STAGE=$2 ;;
        *) usage ;;
      esac
      shift 2
      ;;
    *)
      usage
      ;;
  esac
done

if [ -n "$DRIFT_UNI_STAGE" ] && [ "$ONLY_POSITIVE" != 1 ]; then
  echo "TEST_SEED_A64 FAIL: --test-drift-uni-stage requires --only-positive" >&2
  exit 2
fi

LIVE_VER=""
LIVE_A64_SHA=""
LIVE_A64_BYTES=""
if [ -r "$R/si/release/CURRENT.tsv" ]; then
  LIVE_VER=$(awk -F'\t' '$1=="release_version"{print $2; exit}' "$R/si/release/CURRENT.tsv")
  LIVE_A64_SHA=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2; exit}' "$R/si/release/CURRENT.tsv")
  LIVE_A64_BYTES=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2; exit}' "$R/si/release/CURRENT.tsv")
fi

if [ -z "$EXP" ]; then
  if [ -n "$LIVE_VER" ] && [ -r "$R/seed/challenge/expected-a64-v${LIVE_VER}.txt" ]; then
    EXP="$R/seed/challenge/expected-a64-v${LIVE_VER}.txt"
  else
    EXP="$R/seed/challenge/expected-a64-v2.0.0.txt"
  fi
fi
[ -f "$EXP" ] && [ -r "$EXP" ] || { echo "TEST_SEED_A64 NOT_RUN: no readable expected table file at $EXP"; exit 3; }
EXP_DIR=$(CDPATH= cd -- "$(dirname "$EXP")" && pwd) || exit 3
EXP="$EXP_DIR/$(basename "$EXP")"

EXP_UNI_WANT=$(awk '$1=="rung" && $2=="omc_uni"{print $3" "$4; exit}' "$EXP")
EXP_IS_LIVE=0
if [ -n "$LIVE_A64_SHA" ] && [ -n "$LIVE_A64_BYTES" ] && [ "$EXP_UNI_WANT" = "$LIVE_A64_SHA $LIVE_A64_BYTES" ]; then
  EXP_IS_LIVE=1
fi

HOST_ID="$(uname -s)/$(uname -m)"
want_arch=$(awk '$1=="arch"{print $2; exit}' "$EXP")
[ -n "$want_arch" ] || want_arch=aarch64
if [ "$want_arch" != "aarch64" ]; then
  echo "TEST_SEED_A64 NOT_RUN: expected table $EXP targets Linux/$want_arch; this gate requires Linux/aarch64 (host is $HOST_ID)"
  exit 3
fi
if [ "$HOST_ID" != "Linux/$want_arch" ]; then
  echo "TEST_SEED_A64 NOT_RUN: expected table $EXP requires Linux/$want_arch; this host is $HOST_ID"
  exit 3
fi

pin=$(awk '$1=="pin"{print $2; exit}' "$EXP")
[ -n "$pin" ] || { echo "TEST_SEED_A64 NOT_RUN: expected table $EXP names no pin"; exit 3; }

TREE_ARG=$TREE
if [ -n "$TREE" ]; then
  [ -d "$TREE" ] || { echo "TEST_SEED_A64 FAIL: --tree directory does not exist: $TREE" >&2; exit 2; }
  TREE=$(CDPATH= cd -- "$TREE" && pwd) || exit 2
fi

is_same_or_ancestor() {
  _a=$1
  _b=$2
  [ "$_a" = "/" ] && return 0
  [ "$_a" = "$_b" ] && return 0
  case "$_b" in
    "$_a"/*) return 0 ;;
  esac
  return 1
}

check_safe_out_abs() {
  _cand=$1
  if [ -z "$_cand" ] || [ "$_cand" = "/" ] || [ -e "$_cand/.git" ] \
     || is_same_or_ancestor "$_cand" "$R" \
     || is_same_or_ancestor "$R/seed" "$_cand"; then
    return 1
  fi
  if [ -n "$TREE" ]; then
    if is_same_or_ancestor "$_cand" "$TREE" || is_same_or_ancestor "$TREE/seed" "$_cand"; then
      return 1
    fi
  fi
  return 0
}

case "$OUT" in
  /*) ;;
  *) OUT="$(pwd)/$OUT" ;;
esac
if [ -e "$OUT" ]; then
  [ -d "$OUT" ] || { echo "TEST_SEED_A64 FAIL: --out is not a directory: $OUT" >&2; exit 2; }
  _pre_abs=$(CDPATH= cd -- "$OUT" && pwd) || exit 2
  check_safe_out_abs "$_pre_abs" || { echo "TEST_SEED_A64 FAIL: refusing unsafe --out directory: $_pre_abs" >&2; exit 2; }
fi
mkdir -p "$OUT" || { echo "TEST_SEED_A64 NOT_RUN: cannot create --out directory $OUT" >&2; exit 3; }
OUT=$(CDPATH= cd -- "$OUT" && pwd) || exit 3
check_safe_out_abs "$OUT" || { echo "TEST_SEED_A64 FAIL: refusing unsafe --out directory: $OUT" >&2; exit 2; }

WORK=$(mktemp -d "$OUT/.seed-a64-run.XXXXXX") || { echo "TEST_SEED_A64 NOT_RUN: mktemp failed in $OUT" >&2; exit 3; }
NEG_DIR=
REL_CWD=
cleanup() {
  [ -n "${NEG_DIR:-}" ] && rm -rf "$NEG_DIR"
  [ -n "${REL_CWD:-}" ] && rm -rf "$REL_CWD"
  [ -n "${WORK:-}" ] && rm -rf "$WORK"
  return 0
}
trap cleanup EXIT
trap 'cleanup; exit 130' INT
trap 'cleanup; exit 143' TERM

mkdir -p "$WORK/b" || exit 3
B="$WORK/b"
LOG="$OUT/test-seed-a64.log"
: > "$LOG"
fails=0

say() { printf '%s\n' "$*" | tee -a "$LOG"; }
bad() { say "FAIL $*"; fails=$((fails+1)); }
sha() { sha256sum "$1" | cut -d' ' -f1; }
ms() {
  _v=$(date +%s%3N 2>/dev/null)
  case $_v in
    ''|*[!0-9]*) echo $(( $(date +%s) * 1000 )) ;;
    *) echo "$_v" ;;
  esac
}

STEP_TIMEOUT=120s
if command -v timeout >/dev/null 2>&1; then
  if timeout --kill-after=10s 1s true >/dev/null 2>&1; then
    run_to() { timeout --kill-after=10s "$STEP_TIMEOUT" "$@"; }
  else
    run_to() { timeout "$STEP_TIMEOUT" "$@"; }
  fi
else
  run_to() { "$@"; }
fi

extract_a64_archive() {
  _pin=$1
  _exp=$2
  _out=$3
  _tree=$4
  _plist="$_out/archive_paths.txt"
  _units="$_out/units.txt"
  _tar="$_out/src.tar"
  : > "$_units"
  if git -C "$R" cat-file -e "$_pin:seed/omc/uni/omc-uni.units" 2>/dev/null; then
    git -C "$R" show "$_pin:seed/omc/uni/omc-uni.units" > "$_units" || return 1
  fi
  {
    printf '%s\n' \
      seed/rung0 \
      seed/rung1 \
      seed/rung2 \
      seed/rung3 \
      seed/rung4 \
      seed/omc \
      si/directives
    awk '$1=="input" && NF>=2 { print $2 }' "$_exp"
    awk '!/^[[:space:]]*#/ && NF>=2 { print $2 }' "$_units"
  } | LC_ALL=C sort -u > "$_plist"
  if grep -q '^seed/out' "$_plist"; then
    echo "TEST_SEED_A64 FAIL: archive path list unexpectedly references seed/out" >&2
    return 1
  fi
  set --
  while IFS= read -r _ap; do
    [ -n "$_ap" ] || continue
    set -- "$@" "$_ap"
  done < "$_plist"
  git -C "$R" archive "$_pin" -- "$@" > "$_tar" || { rm -f "$_tar"; return 1; }
  tar -xf "$_tar" -C "$_tree" || { rm -f "$_tar"; return 1; }
  rm -f "$_tar"
  [ ! -e "$_tree/seed/out" ] || return 1
  return 0
}

if [ -z "$TREE_ARG" ]; then
  TREE="$WORK/src"
  mkdir -p "$TREE"
  if ! git -C "$R" cat-file -e "$pin^{commit}" 2>/dev/null; then
    echo "TEST_SEED_A64 NOT_RUN: pin $pin is not in this clone; run: git fetch origin $pin"
    exit 3
  fi
  extract_a64_archive "$pin" "$EXP" "$WORK" "$TREE" \
    || { echo "TEST_SEED_A64 NOT_RUN: git archive of $pin failed"; exit 3; }
  src="git archive $pin"
else
  src="--tree $TREE"
fi
S="$TREE/seed"

say "omega 2.0.0 aarch64 seed-ladder gate"
say "date $(date -u +%FT%TZ)"
say "host $(uname -srm)"
say "checker_head $(git -C "$R" rev-parse HEAD 2>/dev/null || echo none)"
say "checker_sha256 $(sha "$SELF")"
say "expected_path $EXP"
say "expected_sha256 $(sha "$EXP")"
say "arch $want_arch"
say "pin $pin"
say "source $src"

check() {
  _k=$1
  _n=$2
  _f=$3
  _ms=${4:-}
  _want=$(awk -v k="$_k" -v n="$_n" '$1==k && $2==n {print $3" "$4}' "$EXP")
  if [ -z "$_want" ]; then
    say "FAIL $_k $_n: no published value"
    fails=$((fails+1))
    return 1
  fi
  _cnt=$(printf '%s\n' "$_want" | wc -l | tr -d ' ')
  if [ "$_cnt" != 1 ]; then
    say "FAIL $_k $_n: duplicate published value ($_cnt entries)"
    fails=$((fails+1))
    return 1
  fi
  if [ ! -f "$_f" ]; then
    say "NOT_RUN $_k $_n: not built"
    fails=$((fails+1))
    return 1
  fi
  _got="$(sha "$_f") $(wc -c < "$_f" | tr -d ' ')"
  if [ "$_got" = "$_want" ]; then
    say "PASS $_k $_n $_got${_ms:+ ${_ms}ms}"
    return 0
  else
    say "FAIL $_k $_n got $_got want $_want"
    fails=$((fails+1))
    return 1
  fi
}

run_pipe() {
  _o=$1
  _i=$2
  shift 2
  if run_to "$@" < "$_i" > "$_o" 2> "$_o.err"; then
    chmod +x "$_o"
    return 0
  else
    _rc=$?
    bad "$(basename "$1") on $(basename "$_i") exited $_rc: $(head -c 200 "$_o.err")"
    rm -f "$_o"
    return 1
  fi
}

need() {
  if [ -x "$1" ]; then
    return 0
  fi
  say "NOT_RUN $2: $(basename "$1") missing"
  fails=$((fails+1))
  return 1
}

check_cross() {
  _tgt=$1
  _lbl=$2
  _outbin=$3
  _t=$(ms)
  if need "$B/omc_compose" "cross $_lbl" && need "$B/uni_stage3" "cross $_lbl"; then
    if (cd "$TREE" && run_to "$B/omc_compose" --manifest seed/omc/uni/omc-uni.units --target "$_tgt") \
        > "$B/omc_uni_$_tgt.om" 2> "$B/compose.$_tgt.err"; then
      run_pipe "$_outbin" "$B/omc_uni_$_tgt.om" "$B/uni_stage3"
    else
      _rc=$?
      bad "omc_compose --target $_tgt exited $_rc: $(head -c 200 "$B/compose.$_tgt.err")"
      rm -f "$_outbin"
    fi
  fi
  _d=$(( $(ms) - _t ))
  _want=$(awk -v p="seed/out/$_lbl" '$1=="#" && $2==p && NF==4 {print $3" "$4}' "$EXP")
  if [ -z "$_want" ]; then
    say "FAIL cross $_lbl: no published value"
    fails=$((fails+1))
    return 1
  fi
  _cnt=$(printf '%s\n' "$_want" | wc -l | tr -d ' ')
  if [ "$_cnt" != 1 ]; then
    say "FAIL cross $_lbl: duplicate published value ($_cnt entries)"
    fails=$((fails+1))
    return 1
  fi
  if [ ! -f "$_outbin" ]; then
    say "NOT_RUN cross $_lbl: not built"
    fails=$((fails+1))
    return 1
  fi
  _got="$(sha "$_outbin") $(wc -c < "$_outbin" | tr -d ' ')"
  if [ "$_got" = "$_want" ]; then
    say "PASS cross $_lbl $_got ${_d}ms"
  else
    say "FAIL cross $_lbl got $_got want $_want"
    fails=$((fails+1))
  fi
  if [ -z "$TREE_ARG" ]; then
    if [ "$EXP_IS_LIVE" = 1 ]; then
      if [ ! -f "$R/seed/out/$_lbl" ]; then
        bad "committed seed/out/$_lbl missing"
      elif cmp -s "$_outbin" "$R/seed/out/$_lbl"; then
        say "PASS cross $_lbl matches committed seed/out/$_lbl bit-for-bit"
      else
        bad "cross $_lbl differs from committed seed/out/$_lbl"
      fi
    else
      say "PASS cross $_lbl matches historical pin $pin (live CURRENT.tsv is v${LIVE_VER:-unknown})"
    fi
  fi
}

T0=$(ms)

# 1. Verify every pinned input listed in expected table.
in_count=0
for f in $(awk '$1=="input"{print $2}' "$EXP"); do
  in_count=$((in_count+1))
  check input "$f" "$TREE/$f"
done
if [ "$in_count" -eq 0 ]; then
  bad "expected table lists no input files"
fi

# 2. Rung 0: seed0 (408 B) via load0.sh + self-rebuild fixpoint.
t=$(ms)
if run_to sh "$S/rung0/load0.sh" "$S/rung0/seed0.hex" "$B/seed0" 2> "$B/load0.err"; then
  chmod +x "$B/seed0"
else
  bad "load0.sh exited $?: $(head -c 200 "$B/load0.err")"
  rm -f "$B/seed0"
fi
check rung seed0 "$B/seed0" $(( $(ms) - t ))
if need "$B/seed0" seed0.self; then
  run_pipe "$B/seed0.self" "$S/rung0/seed0.hex" "$B/seed0"
  if [ -f "$B/seed0.self" ] && cmp -s "$B/seed0" "$B/seed0.self"; then
    say "PASS seed0 rebuilds itself"
  else
    bad "seed0 did not rebuild itself"
  fi
fi

# 3. Rung 1: hex1 (776 B) via seed0 + self-rebuild fixpoint.
t=$(ms)
need "$B/seed0" hex1 && run_pipe "$B/hex1" "$S/rung1/hex1.hex" "$B/seed0"
check rung hex1 "$B/hex1" $(( $(ms) - t ))
if need "$B/hex1" hex1.self; then
  run_pipe "$B/hex1.self" "$S/rung1/hex1.hex" "$B/hex1"
  if [ -f "$B/hex1.self" ] && cmp -s "$B/hex1" "$B/hex1.self"; then
    say "PASS hex1 rebuilds itself"
  else
    bad "hex1 did not rebuild itself"
  fi
fi

# 4. Rung 2: asm2 (2464 B) via hex1.
t=$(ms)
need "$B/hex1" asm2 && run_pipe "$B/asm2" "$S/rung2/asm2.hex1" "$B/hex1"
check rung asm2 "$B/asm2" $(( $(ms) - t ))

# 5. Rung 4: om4 via asm2 + verify om4.s p_filesz already matches built image size.
t=$(ms)
if need "$B/asm2" om4; then
  cat "$S/rung2/table.s2" "$S/rung3/table3.s2" "$S/rung4/table4.s2" "$S/rung4/om4.s" > "$B/om4.in"
  run_pipe "$B/om4.first" "$B/om4.in" "$B/asm2"
  if [ -f "$B/om4.first" ]; then
    n=$(wc -c < "$B/om4.first" | tr -d ' ')
    hex_n=$(printf '0x%08x' "$n")
    want_pfsz="  .w $hex_n ; p_filesz = the size of om4.bin, $n bytes (asm2 has no size arithmetic; gate4.sh checks it)"
    sed "s/^  \.w 0x[0-9a-f]* ; p_filesz = the size of om4.bin.*/$want_pfsz/" \
      "$S/rung4/om4.s" > "$B/om4.s.sized"
    if grep -Fqx "$want_pfsz" "$S/rung4/om4.s" && cmp -s "$S/rung4/om4.s" "$B/om4.s.sized"; then
      say "PASS om4.s p_filesz already $n ($hex_n)"
    else
      bad "om4.s p_filesz is not $n ($hex_n)"
    fi
    cat "$S/rung2/table.s2" "$S/rung3/table3.s2" "$S/rung4/table4.s2" "$B/om4.s.sized" > "$B/om4.in2"
    run_pipe "$B/om4" "$B/om4.in2" "$B/asm2"
  fi
fi
check rung om4 "$B/om4" $(( $(ms) - t ))

# 6. Rung 5: omc (stage1 by om4, stage2 by stage1, stage3 by stage2).
has_omc_s1=0
awk '$1=="rung" && $2=="omc_s1"{f=1} END{exit !f}' "$EXP" && has_omc_s1=1
for st in 1 2 3; do
  case $st in
    1) by="$B/om4" ;;
    2) by="$B/stage1" ;;
    3) by="$B/stage2" ;;
  esac
  t=$(ms)
  need "$by" "omc stage$st" && run_pipe "$B/stage$st" "$S/omc/omc.om" "$by"
  d=$(( $(ms) - t ))
  if [ -f "$B/stage$st" ]; then
    printf 'stage%s ' "$st" >> "$LOG"
    printf 'stage%s ' "$st"
    if [ "$st" = 1 ] && [ "$has_omc_s1" = 1 ]; then
      check rung omc_s1 "$B/stage1" "$d"
    else
      check rung omc "$B/stage$st" "$d"
    fi
  else
    say "NOT_RUN rung omc stage$st"
  fi
done
if [ -f "$B/stage1" ] && [ -f "$B/stage2" ] && [ -f "$B/stage3" ]; then
  if [ "$has_omc_s1" = 0 ]; then
    if cmp -s "$B/stage1" "$B/stage2" && cmp -s "$B/stage2" "$B/stage3"; then
      say "PASS omc 3-stage fixpoint (stage1 == stage2 == stage3)"
    else
      bad "omc 3-stage fixpoint mismatch"
    fi
  else
    if cmp -s "$B/stage2" "$B/stage3"; then
      say "PASS omc fixpoint (stage2 == stage3)"
    else
      bad "omc stage2 != stage3"
    fi
  fi
fi

# 7. Rung 5 probe: stage3 compiles seed/rung4/tests/r5b_fwd.om and it exits 7.
if need "$B/stage3" probe; then
  run_pipe "$B/fwd" "$S/rung4/tests/r5b_fwd.om" "$B/stage3"
  if [ -x "$B/fwd" ]; then
    run_to "$B/fwd" >/dev/null 2>&1
    rc=$?
    if [ "$rc" = 7 ]; then
      say "PASS stage3 compiles r5b_fwd.om; it runs and exits 7"
    else
      bad "r5b_fwd ran as $rc, wanted 7"
    fi
  fi
fi

# 8. Rung 6 Unified: omc_compose -> omc-uni.units --target a64linux -> uni_stage1..3 fixpoint.
t=$(ms)
if need "$B/stage3" omc_uni; then
  run_pipe "$B/omc_compose" "$S/omc/uni/omc_compose.om" "$B/stage3"
  if [ -x "$B/omc_compose" ]; then
    if (cd "$TREE" && run_to "$B/omc_compose" --manifest seed/omc/uni/omc-uni.units --target a64linux) \
        > "$B/omc_uni.om" 2> "$B/compose.a64.err"; then
      run_pipe "$B/uni_stage1" "$B/omc_uni.om" "$B/stage3"
      need "$B/uni_stage1" uni_stage2 && run_pipe "$B/uni_stage2" "$B/omc_uni.om" "$B/uni_stage1"
      need "$B/uni_stage2" uni_stage3 && run_pipe "$B/uni_stage3" "$B/omc_uni.om" "$B/uni_stage2"
      if [ -n "$DRIFT_UNI_STAGE" ] && [ -f "$B/uni_stage$DRIFT_UNI_STAGE" ]; then
        say "test_drift_uni_stage $DRIFT_UNI_STAGE"
        printf 'X' >> "$B/uni_stage$DRIFT_UNI_STAGE"
      fi
      if [ -f "$B/uni_stage1" ] && [ -f "$B/uni_stage2" ] && [ -f "$B/uni_stage3" ]; then
        if cmp -s "$B/uni_stage1" "$B/uni_stage2" && cmp -s "$B/uni_stage2" "$B/uni_stage3"; then
          say "PASS omc_uni double self-rebuild fixpoint (uni_stage1 == uni_stage2 == uni_stage3)"
        else
          bad "omc_uni fixpoint mismatch across uni_stage1/uni_stage2/uni_stage3"
        fi
      fi
    else
      bad "omc_compose --target a64linux exited $?: $(head -c 200 "$B/compose.a64.err")"
    fi
  fi
fi
check rung omc_uni "$B/uni_stage3" $(( $(ms) - t ))
if [ -z "$TREE_ARG" ] && [ -f "$B/uni_stage3" ]; then
  if [ "$EXP_IS_LIVE" = 1 ]; then
    if [ ! -f "$R/seed/out/omc" ]; then
      bad "committed seed/out/omc missing"
    elif cmp -s "$B/uni_stage3" "$R/seed/out/omc"; then
      say "PASS uni_stage3 matches committed seed/out/omc bit-for-bit"
    else
      bad "uni_stage3 differs from committed seed/out/omc"
    fi
  else
    say "PASS uni_stage3 matches historical pin $pin (live CURRENT.tsv is v${LIVE_VER:-unknown})"
  fi
fi

# 9. 3-Host Cross-Emit strictly from cold-born omc_compose and uni_stage3.
check_cross a64macos omc-macos "$B/omc-macos"
check_cross x86linux omc-x86_64 "$B/omc-x86_64"

pos_ms=$(( $(ms) - T0 ))
say "positive_ms $pos_ms"

if [ "$ONLY_POSITIVE" = 1 ]; then
  if [ "$fails" = 0 ]; then
    say "TEST_SEED_A64 PASS mode=positive pin=$pin omc=$(sha "$B/stage3") omc_uni=$(sha "$B/uni_stage3")"
    exit 0
  fi
  say "TEST_SEED_A64 FAIL mode=positive fails=$fails pin=$pin"
  exit 1
fi

# 10. Negative controls and relative --out check (full suite mode).
# Place shadow trees OUTSIDE both $TREE and $OUT so --tree . never copies into its own descendant.
NEG_DIR=$(mktemp -d "${TMPDIR:-/tmp}/seed-a64-neg.XXXXXX") || { bad "failed to create external negative-control directory"; exit 1; }

make_a64_shadow() {
  _dst=$1
  rm -rf "$_dst" || return 1
  mkdir -p "$_dst" || return 1
  _plist="$NEG_DIR/shadow_paths.txt"
  {
    printf '%s\n' \
      seed/rung0 \
      seed/rung1 \
      seed/rung2 \
      seed/rung3 \
      seed/rung4 \
      seed/omc \
      si/directives
    awk '$1=="input" && NF>=2 { print $2 }' "$EXP"
    if [ -r "$TREE/seed/omc/uni/omc-uni.units" ]; then
      awk '!/^[[:space:]]*#/ && NF>=2 { print $2 }' "$TREE/seed/omc/uni/omc-uni.units"
    fi
  } | LC_ALL=C sort -u > "$_plist" || return 1
  if grep -q '^seed/out' "$_plist"; then
    echo "TEST_SEED_A64 FAIL: shadow path list unexpectedly references seed/out" >&2
    return 1
  fi
  while IFS= read -r _rel; do
    [ -n "$_rel" ] || continue
    case "$_rel" in
      /*|*../*|*/..|..) return 1 ;;
    esac
    _src="$TREE/$_rel"
    [ -e "$_src" ] || return 1
    if [ -d "$_src" ]; then
      mkdir -p "$_dst/$_rel" || return 1
      cp -R "$_src/." "$_dst/$_rel/" || return 1
    else
      mkdir -p "$_dst/$(dirname "$_rel")" || return 1
      cp "$_src" "$_dst/$_rel" || return 1
    fi
  done < "$_plist"
  [ ! -e "$_dst/seed/out" ] || return 1
  return 0
}

# Neg 1: 1-byte tampered seed0.hex -> MUST exit 1.
if ! make_a64_shadow "$NEG_DIR/tree-seed0"; then
  bad "neg1 setup: failed to construct isolated shadow tree"
else
  sed 's/^464c457f/464c457e/' "$NEG_DIR/tree-seed0/seed/rung0/seed0.hex" > "$NEG_DIR/seed0.hex.mut"
  mv "$NEG_DIR/seed0.hex.mut" "$NEG_DIR/tree-seed0/seed/rung0/seed0.hex"
  if cmp -s "$TREE/seed/rung0/seed0.hex" "$NEG_DIR/tree-seed0/seed/rung0/seed0.hex"; then
    bad "neg1 setup: seed0.hex mutation was a no-op"
  else
    run_to sh "$SELF" --only-positive --expect "$EXP" --tree "$NEG_DIR/tree-seed0" \
      --out "$NEG_DIR/out-neg1" > "$NEG_DIR/neg1.out" 2>&1
    rc=$?
    if [ "$rc" = 1 ] \
       && grep -q "FAIL input seed/rung0/seed0.hex" "$NEG_DIR/neg1.out" \
       && grep -q "FAIL rung seed0" "$NEG_DIR/neg1.out"; then
      say "PASS neg1 tampered seed0.hex refused (rc=1)"
    else
      bad "neg1 tampered seed0.hex expected rc=1 with input+rung failure, got rc=$rc"
    fi
  fi
fi
rm -rf "$NEG_DIR/tree-seed0" "$NEG_DIR/out-neg1"

# Neg 2: tampered om4.s (p_filesz mutated) -> MUST exit 1.
if ! make_a64_shadow "$NEG_DIR/tree-om4"; then
  bad "neg2 setup: failed to construct isolated shadow tree"
else
  awk '
    /^  \.w 0x[0-9a-f]+ ; p_filesz = the size of om4\.bin/ {
      rep = ($2 == "0x00003f40") ? "0x00003f44" : "0x00003f40"
      sub(/0x[0-9a-f]+/, rep)
    }
    { print }
  ' "$NEG_DIR/tree-om4/seed/rung4/om4.s" > "$NEG_DIR/om4.s.mut"
  mv "$NEG_DIR/om4.s.mut" "$NEG_DIR/tree-om4/seed/rung4/om4.s"
  if cmp -s "$TREE/seed/rung4/om4.s" "$NEG_DIR/tree-om4/seed/rung4/om4.s"; then
    bad "neg2 setup: om4.s mutation was a no-op"
  else
    run_to sh "$SELF" --only-positive --expect "$EXP" --tree "$NEG_DIR/tree-om4" \
      --out "$NEG_DIR/out-neg2" > "$NEG_DIR/neg2.out" 2>&1
    rc=$?
    if [ "$rc" = 1 ] \
       && grep -q "FAIL input seed/rung4/om4.s" "$NEG_DIR/neg2.out" \
       && grep -q "FAIL om4.s p_filesz" "$NEG_DIR/neg2.out"; then
      say "PASS neg2 tampered om4.s refused (rc=1)"
    else
      bad "neg2 tampered om4.s expected rc=1 with input+p_filesz failure, got rc=$rc"
    fi
  fi
fi
rm -rf "$NEG_DIR/tree-om4" "$NEG_DIR/out-neg2"

# Neg 3: tampered expected table (1-hex-char flips on omc_uni, omc-macos, omc-x86_64) -> MUST exit 1.
if ! awk '
  $1=="rung" && $2=="omc_uni" && NF>=4 {
    c = substr($3, 1, 1)
    rep = (c == "0") ? "1" : "0"
    $3 = rep substr($3, 2)
    print $1 " " $2 " " $3 " " $4
    m++
    next
  }
  $1=="#" && ($2=="seed/out/omc-macos" || $2=="seed/out/omc-x86_64") && NF==4 {
    c = substr($3, 1, 1)
    rep = (c == "0") ? "1" : "0"
    $3 = rep substr($3, 2)
    print "#   " $2 " " $3 " " $4
    m++
    next
  }
  { print }
  END { if (m != 3) exit 9 }
' "$EXP" > "$NEG_DIR/exp-tampered.txt" || cmp -s "$EXP" "$NEG_DIR/exp-tampered.txt"; then
  bad "neg3 setup: expected table mutation failed (need rung omc_uni + omc-macos + omc-x86_64)"
else
  run_to sh "$SELF" --only-positive --expect "$NEG_DIR/exp-tampered.txt" --tree "$TREE" \
    --out "$NEG_DIR/out-neg3" > "$NEG_DIR/neg3.out" 2>&1
  rc=$?
  if [ "$rc" = 1 ] \
     && grep -q "FAIL rung omc_uni" "$NEG_DIR/neg3.out" \
     && grep -q "FAIL cross omc-macos" "$NEG_DIR/neg3.out" \
     && grep -q "FAIL cross omc-x86_64" "$NEG_DIR/neg3.out"; then
    say "PASS neg3 tampered expected table omc_uni + omc-macos + omc-x86_64 refused (rc=1)"
  else
    bad "neg3 tampered expected table expected rc=1 with FAIL omc_uni+omc-macos+omc-x86_64, got rc=$rc"
  fi
fi
rm -rf "$NEG_DIR/out-neg3"

# Neg 4: cross-arch refusal (rc=3) on both run.sh and test-seed-a64.sh.
X86_EXP="$R/seed/challenge/expected-x86_64-v2.0.0.txt"
if [ ! -f "$X86_EXP" ] || [ ! -r "$X86_EXP" ]; then
  bad "neg4 setup: missing $X86_EXP"
else
  run_to sh "$R/seed/challenge/run.sh" --expect "$X86_EXP" --out "$NEG_DIR/out-neg4-run" \
    > "$NEG_DIR/neg4-run.out" 2>&1
  rc=$?
  if [ "$rc" = 3 ] && grep -q "NOT_RUN" "$NEG_DIR/neg4-run.out"; then
    say "PASS neg4a run.sh cross-arch x86_64 table refused (rc=3)"
  else
    bad "neg4a run.sh cross-arch expected rc=3 with NOT_RUN, got rc=$rc"
  fi

  run_to sh "$SELF" --only-positive --expect "$X86_EXP" --out "$NEG_DIR/out-neg4-self" \
    > "$NEG_DIR/neg4-self.out" 2>&1
  rc=$?
  if [ "$rc" = 3 ] && grep -q "NOT_RUN" "$NEG_DIR/neg4-self.out"; then
    say "PASS neg4b test-seed-a64.sh cross-arch x86_64 table refused (rc=3)"
  else
    bad "neg4b test-seed-a64.sh cross-arch expected rc=3 with NOT_RUN, got rc=$rc"
  fi
fi

# Neg 5: missing/empty --out refusal (rc=2) on both run.sh and test-seed-a64.sh.
run_to sh "$R/seed/challenge/run.sh" --out "" > "$NEG_DIR/neg5a.out" 2>&1
rc=$?
if [ "$rc" = 2 ]; then
  say "PASS neg5a run.sh empty --out refused (rc=2)"
else
  bad "neg5a run.sh empty --out expected rc=2, got rc=$rc"
fi

run_to sh "$R/seed/challenge/run.sh" --out > "$NEG_DIR/neg5b.out" 2>&1
rc=$?
if [ "$rc" = 2 ]; then
  say "PASS neg5b run.sh trailing --out refused (rc=2)"
else
  bad "neg5b run.sh trailing --out expected rc=2, got rc=$rc"
fi

mkdir -p "$NEG_DIR/neg5c-cwd"
(cd "$NEG_DIR/neg5c-cwd" && run_to sh "$SELF" --only-positive --out "") > "$NEG_DIR/neg5c.out" 2>&1
rc=$?
if [ "$rc" = 2 ] && grep -q "cannot be empty" "$NEG_DIR/neg5c.out"; then
  say "PASS neg5c test-seed-a64.sh empty --out refused (rc=2)"
else
  bad "neg5c test-seed-a64.sh empty --out expected rc=2, got rc=$rc"
fi
rm -rf "$NEG_DIR/neg5c-cwd"

run_to sh "$SELF" --only-positive --out > "$NEG_DIR/neg5d.out" 2>&1
rc=$?
if [ "$rc" = 2 ]; then
  say "PASS neg5d test-seed-a64.sh trailing --out refused (rc=2)"
else
  bad "neg5d test-seed-a64.sh trailing --out expected rc=2, got rc=$rc"
fi

# Neg 6: tampered r5b_fwd.om probe (exit 8 instead of 7) -> MUST exit 1.
if ! make_a64_shadow "$NEG_DIR/tree-probe"; then
  bad "neg6 setup: failed to construct isolated shadow tree"
else
  sed 's/ret 7/ret 8/; s/exit 7/exit 8/' "$NEG_DIR/tree-probe/seed/rung4/tests/r5b_fwd.om" > "$NEG_DIR/r5b_fwd.om.mut"
  mv "$NEG_DIR/r5b_fwd.om.mut" "$NEG_DIR/tree-probe/seed/rung4/tests/r5b_fwd.om"
  if cmp -s "$TREE/seed/rung4/tests/r5b_fwd.om" "$NEG_DIR/tree-probe/seed/rung4/tests/r5b_fwd.om"; then
    bad "neg6 setup: r5b_fwd.om mutation was a no-op"
  else
    run_to sh "$SELF" --only-positive --expect "$EXP" --tree "$NEG_DIR/tree-probe" \
      --out "$NEG_DIR/out-neg6" > "$NEG_DIR/neg6.out" 2>&1
    rc=$?
    if [ "$rc" = 1 ] && grep -q "FAIL r5b_fwd ran as 8, wanted 7" "$NEG_DIR/neg6.out"; then
      say "PASS neg6 tampered r5b_fwd.om probe refused (rc=1)"
    else
      bad "neg6 tampered r5b_fwd.om expected rc=1 with FAIL r5b_fwd ran as 8, got rc=$rc"
    fi
  fi
fi
rm -rf "$NEG_DIR/tree-probe" "$NEG_DIR/out-neg6"

# Neg 7: Rung-6 fixpoint drift (stage1 != stage2 and stage2 != stage3) -> MUST exit 1.
run_to sh "$SELF" --only-positive --expect "$EXP" --tree "$TREE" --test-drift-uni-stage 1 \
  --out "$NEG_DIR/out-neg7a" > "$NEG_DIR/neg7a.out" 2>&1
rc=$?
if [ "$rc" = 1 ] && grep -q "FAIL omc_uni fixpoint mismatch" "$NEG_DIR/neg7a.out"; then
  say "PASS neg7a omc_uni stage1!=stage2 drift refused (rc=1)"
else
  bad "neg7a omc_uni stage1 drift expected rc=1 with FAIL omc_uni fixpoint mismatch, got rc=$rc"
fi
rm -rf "$NEG_DIR/out-neg7a"

run_to sh "$SELF" --only-positive --expect "$EXP" --tree "$TREE" --test-drift-uni-stage 3 \
  --out "$NEG_DIR/out-neg7b" > "$NEG_DIR/neg7b.out" 2>&1
rc=$?
if [ "$rc" = 1 ] && grep -q "FAIL omc_uni fixpoint mismatch" "$NEG_DIR/neg7b.out"; then
  say "PASS neg7b omc_uni stage2!=stage3 drift refused (rc=1)"
else
  bad "neg7b omc_uni stage3 drift expected rc=1 with FAIL omc_uni fixpoint mismatch, got rc=$rc"
fi
rm -rf "$NEG_DIR/out-neg7b"

# Bonus: verify relative --out works cleanly from a non-repo working directory.
REL_CWD="$NEG_DIR/rel-cwd"
mkdir -p "$REL_CWD"
(cd "$REL_CWD" && run_to sh "$SELF" --only-positive --expect "$EXP" --tree "$TREE" --out rel-sub/out) \
  > "$NEG_DIR/rel.out" 2>&1
rc=$?
if [ "$rc" = 0 ] \
   && [ -f "$REL_CWD/rel-sub/out/test-seed-a64.log" ] \
   && grep -q "TEST_SEED_A64 PASS" "$REL_CWD/rel-sub/out/test-seed-a64.log"; then
  say "PASS bonus relative --out from non-repo cwd succeeded (rc=0)"
else
  bad "bonus relative --out check expected rc=0, got rc=$rc"
fi
rm -rf "$REL_CWD"
rm -rf "$NEG_DIR"
NEG_DIR=
REL_CWD=

say "wall_ms $(( $(ms) - T0 ))"
if [ "$fails" = 0 ]; then
  say "TEST_SEED_A64 PASS mode=full pin=$pin omc=$(sha "$B/stage3") omc_uni=$(sha "$B/uni_stage3")"
  exit 0
fi
say "TEST_SEED_A64 FAIL mode=full fails=$fails pin=$pin"
exit 1
