#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/challenge/test-seed-d0.sh -- Standalone POSIX challenge gate for Omega 2.0 Seed 7 (Helix Strand D Ascetic).
#
# Cold-bootstraps Strand D from the 404-byte W^X seedD0.d0 through hexD1 and omD2_vm (bytecode VM compiler)
# to Rung-5 omc_boot_D and Unified Rung-6 omc_uni_s2_D, verifying every input and rung SHA-256 and byte count
# against seed/challenge/expected-d0-v2.0.0.txt plus 3 mandatory isolated negative controls.
#
# Usage:
#   sh seed/challenge/test-seed-d0.sh [--expect FILE] [--tree DIR] [--out DIR] [--only-verify]
#
# Exit codes:
#   0 = SEED_D0_GATE PASS
#   1 = SEED_D0_GATE FAIL
#   2 = usage / invalid arguments
#   3 = SEED_D0_GATE NOT_RUN (non-Linux/aarch64 host or missing expected table)
set -eu

SELF_DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SELF="$SELF_DIR/$(basename "$0")"
R=$(CDPATH= cd -- "$SELF_DIR/../.." && pwd)
EXP="$R/seed/challenge/expected-d0-v2.0.0.txt"
TREE="$R"
TREE_EXPLICIT=0
OUT=""
ONLY_VERIFY=0
SKIP_INPUT_CHECK=0
STOP_AFTER_R5=0

usage() {
  printf 'usage: test-seed-d0.sh [--expect FILE] [--tree DIR] [--out DIR] [--only-verify]\n' >&2
  exit 2
}

while [ $# -gt 0 ]; do
  case "$1" in
    --expect)
      [ $# -ge 2 ] && [ -n "$2" ] || usage
      EXP="$2"; shift 2 ;;
    --tree)
      [ $# -ge 2 ] && [ -n "$2" ] || usage
      TREE="$2"; TREE_EXPLICIT=1; shift 2 ;;
    --out)
      [ $# -ge 2 ] && [ -n "$2" ] || usage
      OUT="$2"; shift 2 ;;
    --only-verify)
      ONLY_VERIFY=1; shift ;;
    --no-input-check)
      [ "${SEED_D0_INTERNAL_NC:-0}" = "1" ] || { printf 'SEED_D0_GATE FAIL: --no-input-check is restricted to internal negative-control execution\n' >&2; exit 2; }
      SKIP_INPUT_CHECK=1; shift ;;
    --stop-after-r5)
      [ "${SEED_D0_INTERNAL_NC:-0}" = "1" ] || { printf 'SEED_D0_GATE FAIL: --stop-after-r5 is restricted to internal negative-control execution\n' >&2; exit 2; }
      STOP_AFTER_R5=1; shift ;;
    *)
      usage ;;
  esac
done

if [ "$SKIP_INPUT_CHECK" -ne 0 ] || [ "$STOP_AFTER_R5" -ne 0 ]; then
  if [ "${SEED_D0_INTERNAL_NC:-0}" != "1" ] || [ "$ONLY_VERIFY" -ne 1 ]; then
    printf 'SEED_D0_GATE FAIL: partial switches require internal negative-control mode with --only-verify\n' >&2
    exit 2
  fi
fi

HOST_ID="$(uname -s)/$(uname -m)"
if [ "$HOST_ID" != "Linux/aarch64" ]; then
  printf 'SEED_D0_GATE NOT_RUN: requires Linux/aarch64 host (got %s)\n' "$HOST_ID"
  exit 3
fi

[ -r "$EXP" ] || { printf 'SEED_D0_GATE NOT_RUN: missing expected table %s\n' "$EXP" >&2; exit 3; }
[ -d "$TREE" ] || { printf 'SEED_D0_GATE FAIL: missing tree directory %s\n' "$TREE" >&2; exit 2; }
TREE=$(CDPATH= cd -- "$TREE" && pwd)
EXP_DIR=$(CDPATH= cd -- "$(dirname "$EXP")" && pwd)
EXP="$EXP_DIR/$(basename "$EXP")"

is_same_or_ancestor() {
  _a="$1"
  _b="$2"
  [ "$_a" = "/" ] && return 0
  [ "$_a" = "$_b" ] && return 0
  case "$_b" in
    "$_a"/*) return 0 ;;
  esac
  return 1
}

check_safe_out_abs() {
  _cand="$1"
  if [ -z "$_cand" ] || [ "$_cand" = "/" ] || [ -e "$_cand/.git" ] \
     || is_same_or_ancestor "$_cand" "$R" \
     || is_same_or_ancestor "$_cand" "$TREE" \
     || is_same_or_ancestor "$TREE/seed" "$_cand"; then
    return 1
  fi
  return 0
}

OUT_ABS=""
if [ -z "$OUT" ]; then
  WORK=$(mktemp -d "${TMPDIR:-/tmp}/seed-d0-gate.XXXXXX")
  LOG="$WORK/seed-d0.log"
else
  if [ -e "$OUT" ]; then
    [ -d "$OUT" ] || { printf 'SEED_D0_GATE FAIL: --out is not a directory: %s\n' "$OUT" >&2; exit 2; }
    _pre_abs=$(CDPATH= cd -- "$OUT" && pwd)
    check_safe_out_abs "$_pre_abs" || { printf 'SEED_D0_GATE FAIL: refusing unsafe --out directory: %s\n' "$_pre_abs" >&2; exit 2; }
  fi
  mkdir -p "$OUT"
  OUT_ABS=$(CDPATH= cd -- "$OUT" && pwd)
  check_safe_out_abs "$OUT_ABS" || { printf 'SEED_D0_GATE FAIL: refusing unsafe --out directory: %s\n' "$OUT_ABS" >&2; exit 2; }
  WORK=$(mktemp -d "$OUT_ABS/.seed-d0-run.XXXXXX")
  LOG="$OUT_ABS/seed-d0.log"
fi

cleanup() {
  if [ -n "${WORK:-}" ]; then
    rm -rf "$WORK"
  fi
}
trap cleanup EXIT INT TERM

B="$WORK/b"
mkdir -p "$B"
: > "$LOG"
fails=0

say() { printf '%s\n' "$*" | tee -a "$LOG"; }
bad() { say "FAIL $*"; fails=$((fails + 1)); }
sha() { sha256sum "$1" | awk '{print $1}'; }
fbytes() { wc -c < "$1" | tr -d ' '; }
ms() {
  v=$(date +%s%3N 2>/dev/null || true)
  case "$v" in
    ''|*[!0-9]*) echo $(( $(date +%s) * 1000 )) ;;
    *) echo "$v" ;;
  esac
}

run_t() {
  tlim="$1"; shift
  timeout --kill-after=10s "$tlim" "$@"
}

# Validate expected table schema fail-closed.
validate_table() {
  _tbl="$1"
  awk '
    BEGIN { arch=""; pin=""; bad=0 }
    /^[[:space:]]*$/ || /^#/ { next }
    $1 == "arch" {
      if (NF != 2 || arch != "" || $2 != "aarch64") { bad=1; print "malformed arch line: " $0 > "/dev/stderr" }
      arch = $2; next
    }
    $1 == "pin" {
      if (NF != 2 || pin != "" || $2 !~ /^[0-9a-f]{40}$/) { bad=1; print "malformed pin line: " $0 > "/dev/stderr" }
      pin = $2; next
    }
    $1 == "input" {
      if (NF != 4 || $3 !~ /^[0-9a-f]{64}$/ || $4 !~ /^[1-9][0-9]*$/) { bad=1; print "malformed input line: " $0 > "/dev/stderr" }
      if (seen_in[$2]++) { bad=1; print "duplicate input: " $2 > "/dev/stderr" }
      next
    }
    $1 == "rung" {
      if (NF != 4 || $3 !~ /^[0-9a-f]{64}$/ || $4 !~ /^[1-9][0-9]*$/) { bad=1; print "malformed rung line: " $0 > "/dev/stderr" }
      if (seen_rg[$2]++) { bad=1; print "duplicate rung: " $2 > "/dev/stderr" }
      next
    }
    { bad=1; print "unknown table line: " $0 > "/dev/stderr" }
    END {
      if (arch != "aarch64" || pin == "") { bad=1; print "missing arch or pin" > "/dev/stderr" }
      split("seed/helix/strand4_ascetic/loadD0.sh seed/helix/strand4_ascetic/seedD0.d0 seed/helix/strand4_ascetic/hexD1.d0 seed/helix/strand4_ascetic/hexD1.d1 seed/helix/strand4_ascetic/omD2_vm.d1 seed/omc/omc.om seed/omc/uni/omc_compose.om seed/omc/uni/omc-uni.units", req_in, " ")
      for (i in req_in) {
        if (!seen_in[req_in[i]]) { bad=1; print "missing required input: " req_in[i] > "/dev/stderr" }
      }
      split("seedD0 hexD1 omD2_vm omc_s1_D omc_boot_D omc_compose_D omc_uni_s1_D omc_uni_s2_D", req_rg, " ")
      for (i in req_rg) {
        if (!seen_rg[req_rg[i]]) { bad=1; print "missing required rung: " req_rg[i] > "/dev/stderr" }
      }
      exit bad
    }
  ' "$_tbl"
}

check_entry() {
  _kind="$1"; _name="$2"; _file="$3"; _ms="${4:-}"
  _want=$(awk -v k="$_kind" -v n="$_name" '$1==k && $2==n { print $3 " " $4; exit }' "$EXP")
  if [ -z "$_want" ]; then
    bad "$_kind $_name: missing from expected table"
    return 1
  fi
  if [ ! -f "$_file" ]; then
    bad "$_kind $_name: file missing ($_file)"
    return 1
  fi
  _got="$(sha "$_file") $(fbytes "$_file")"
  if [ "$_got" = "$_want" ]; then
    say "PASS $_kind $_name $_got${_ms:+ ${_ms}ms}"
    return 0
  else
    bad "$_kind $_name got $_got want $_want"
    return 1
  fi
}

run_pipe() {
  _tlim="$1"; _outf="$2"; _inf="$3"; shift 3
  set +e
  run_t "$_tlim" "$@" < "$_inf" > "$_outf" 2> "$_outf.err"
  _rc=$?
  set -e
  if [ "$_rc" -eq 0 ] && [ -s "$_outf" ]; then
    chmod 755 "$_outf"
    return 0
  fi
  bad "$(basename "$1") on $(basename "$_inf") exited $_rc: $(head -c 200 "$_outf.err" | tr '\n' ' ')"
  rm -f "$_outf"
  return 1
}

if ! validate_table "$EXP" 2> "$B/table.err"; then
  bad "expected table schema invalid: $(cat "$B/table.err" | tr '\n' '; ')"
  say "SEED_D0_GATE FAIL fails=$fails"
  exit 1
fi

PIN=$(awk '$1=="pin" { print $2; exit }' "$EXP")
LIVE_VER=""
LIVE_A64_PAIR=""
if [ -r "$R/si/release/CURRENT.tsv" ]; then
  LIVE_VER=$(awk -F'\t' '$1=="release_version"{print $2; exit}' "$R/si/release/CURRENT.tsv")
  _la_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2; exit}' "$R/si/release/CURRENT.tsv")
  _la_b=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2; exit}' "$R/si/release/CURRENT.tsv")
  [ -n "$_la_sha" ] && [ -n "$_la_b" ] && LIVE_A64_PAIR="$_la_sha $_la_b"
fi
EXP_UNI_PAIR=$(awk '$1=="rung" && $2=="omc_uni_s2_D"{print $3" "$4; exit}' "$EXP")
EXP_OMC_PAIR=$(awk '$1=="input" && $2=="seed/omc/omc.om"{print $3" "$4; exit}' "$EXP")
LIVE_OMC_PAIR=""
if [ -r "$TREE/seed/omc/omc.om" ]; then
  LIVE_OMC_PAIR="$(sha "$TREE/seed/omc/omc.om") $(fbytes "$TREE/seed/omc/omc.om")"
fi
EXP_IS_LIVE=0
if [ -n "$LIVE_A64_PAIR" ] && [ "$EXP_UNI_PAIR" = "$LIVE_A64_PAIR" ] && [ "$EXP_OMC_PAIR" = "$LIVE_OMC_PAIR" ]; then
  EXP_IS_LIVE=1
fi
if [ -e "$R/.git" ] && command -v git >/dev/null 2>&1; then
  if ! git -C "$R" cat-file -e "${PIN}^{commit}" 2>/dev/null; then
    bad "pin commit $PIN not found in $R"
  elif [ "$TREE_EXPLICIT" -eq 0 ] && [ "$EXP_IS_LIVE" -eq 0 ]; then
    TREE="$WORK/pin_src"
    mkdir -p "$TREE"
    _plist="$WORK/pin_paths.txt"
    _units="$WORK/pin_units.txt"
    : > "$_units"
    if git -C "$R" cat-file -e "${PIN}:seed/omc/uni/omc-uni.units" 2>/dev/null; then
      git -C "$R" show "${PIN}:seed/omc/uni/omc-uni.units" > "$_units"
    fi
    {
      printf '%s\n' seed/helix seed/omc seed/rung4/tests si/directives
      awk '$1=="input" && NF>=2 { print $2 }' "$EXP"
      awk '!/^[[:space:]]*#/ && NF>=2 { print $2 }' "$_units"
    } | LC_ALL=C sort -u | grep -v '^seed/out' > "$_plist"
    set --
    while IFS= read -r _ap; do
      [ -n "$_ap" ] || continue
      set -- "$@" "$_ap"
    done < "$_plist"
    git -C "$R" archive "$PIN" -- "$@" > "$WORK/pin.tar" || { bad "git archive $PIN failed"; exit 1; }
    tar -xf "$WORK/pin.tar" -C "$TREE" || { bad "tar extract $PIN failed"; exit 1; }
    rm -f "$WORK/pin.tar"
  fi
fi
say "omega seed-d0 bootstrap challenge (Helix Strand D Ascetic, Omega 2.0.0)"
say "date $(date -u +%FT%TZ)"
say "host $(uname -srm)"
say "pin $PIN"
say "expected_sha256 $(sha "$EXP")"
say "tree $TREE"

# 1. Verify all pinned input files (unless bypassed by negative-control execution sub-check)
if [ "$SKIP_INPUT_CHECK" -eq 0 ]; then
  awk '$1=="input" { print $2 }' "$EXP" > "$B/inputs.list"
  while IFS= read -r inp; do
    [ -n "$inp" ] || continue
    check_entry input "$inp" "$TREE/$inp" || true
  done < "$B/inputs.list"
fi

D="$TREE/seed/helix/strand4_ascetic"
T0=$(ms)

# 2. Rung D0: seedD0.d0 -> 404 B W^X seedD0.bin via loadD0.sh, self-rebuild, and error controls
t=$(ms)
set +e
run_t 60s sh "$D/loadD0.sh" "$D/seedD0.d0" "$B/seedD0.bin" 2> "$B/loadD0.err"
lrc=$?
set -e
if [ "$lrc" -ne 0 ] || [ ! -x "$B/seedD0.bin" ]; then
  bad "loadD0.sh failed rc=$lrc: $(head -c 200 "$B/loadD0.err" | tr '\n' ' ')"
  rm -f "$B/seedD0.bin"
fi
check_entry rung seedD0 "$B/seedD0.bin" $(( $(ms) - t )) || true

if [ -x "$B/seedD0.bin" ]; then
  if run_pipe 60s "$B/seedD0.self" "$D/seedD0.d0" "$B/seedD0.bin"; then
    if cmp -s "$B/seedD0.bin" "$B/seedD0.self"; then
      say "PASS seedD0 self-rebuild bit-exact"
    else
      bad "seedD0 self-rebuild diverged"
    fi
  fi
  set +e
  printf 'ZZ\n' | run_t 60s "$B/seedD0.bin" >/dev/null 2>&1; rc1=$?
  printf 'a\n'  | run_t 60s "$B/seedD0.bin" >/dev/null 2>&1; rc2=$?
  set -e
  if [ "$rc1" -eq 21 ] && [ "$rc2" -eq 22 ]; then
    say "PASS seedD0 controls bad_char=21 odd_nibble=22"
  else
    bad "seedD0 controls failed got bad_char=$rc1 odd_nibble=$rc2 want 21,22"
  fi
fi

# 3. Rung D1: seedD0.bin < hexD1.d0 -> hexD1.bin, self-rebuild from hexD1.d1
t=$(ms)
if [ -x "$B/seedD0.bin" ]; then
  run_pipe 60s "$B/hexD1.bin" "$D/hexD1.d0" "$B/seedD0.bin" || true
fi
check_entry rung hexD1 "$B/hexD1.bin" $(( $(ms) - t )) || true
if [ -x "$B/hexD1.bin" ]; then
  if run_pipe 60s "$B/hexD1.self" "$D/hexD1.d1" "$B/hexD1.bin"; then
    if cmp -s "$B/hexD1.bin" "$B/hexD1.self"; then
      say "PASS hexD1 self-rebuild bit-exact"
    else
      bad "hexD1 self-rebuild diverged"
    fi
  fi
fi

# 4. Rung D2: hexD1.bin < omD2_vm.d1 -> omD2_vm.bin
t=$(ms)
if [ -x "$B/hexD1.bin" ]; then
  run_pipe 60s "$B/omD2_vm.bin" "$D/omD2_vm.d1" "$B/hexD1.bin" || true
fi
check_entry rung omD2_vm "$B/omD2_vm.bin" $(( $(ms) - t )) || true

# 5. Rung 5 stage 1: omD2_vm.bin < seed/omc/omc.om -> omc_s1_D (distinct bytecode-VM compiler)
t=$(ms)
if [ -x "$B/omD2_vm.bin" ]; then
  run_pipe 120s "$B/omc_s1_D" "$TREE/seed/omc/omc.om" "$B/omD2_vm.bin" || true
fi
check_entry rung omc_s1_D "$B/omc_s1_D" $(( $(ms) - t )) || true

# 6. Rung 5 stage 2 & self-rebuild fixpoint: omc_s1_D < omc.om -> omc_boot_D == omc_boot_D2
t=$(ms)
if [ -x "$B/omc_s1_D" ]; then
  run_pipe 120s "$B/omc_boot_D" "$TREE/seed/omc/omc.om" "$B/omc_s1_D" || true
fi
check_entry rung omc_boot_D "$B/omc_boot_D" $(( $(ms) - t )) || true

if [ -x "$B/omc_s1_D" ] && [ -x "$B/omc_boot_D" ]; then
  if cmp -s "$B/omc_s1_D" "$B/omc_boot_D"; then
    bad "omc_s1_D unexpectedly identical to omc_boot_D (must be distinct VM-hosted ELF)"
  else
    say "PASS omc_s1_D distinct from native omc_boot_D"
  fi
fi

if [ -x "$B/omc_boot_D" ]; then
  t=$(ms)
  if run_pipe 120s "$B/omc_boot_D2" "$TREE/seed/omc/omc.om" "$B/omc_boot_D"; then
    if cmp -s "$B/omc_boot_D" "$B/omc_boot_D2"; then
      say "PASS omc_boot_D self-rebuild fixpoint ($(( $(ms) - t ))ms)"
    else
      bad "omc_boot_D self-rebuild fixpoint diverged"
    fi
  fi
  if [ ! -f "$TREE/seed/rung4/tests/r5b_fwd.om" ]; then
    bad "missing probe seed/rung4/tests/r5b_fwd.om"
  elif run_pipe 60s "$B/fwd_r5" "$TREE/seed/rung4/tests/r5b_fwd.om" "$B/omc_boot_D"; then
    set +e
    run_t 60s "$B/fwd_r5" >/dev/null 2>&1
    frc=$?
    set -e
    if [ "$frc" -eq 7 ]; then
      say "PASS omc_boot_D compiles r5b_fwd.om; runs and exits 7"
    else
      bad "omc_boot_D r5b_fwd.om exited $frc, want 7"
    fi
  fi
fi

# 7. Unified Rung-6: omc_boot_D -> omc_compose_D -> omc-uni.units -> omc_uni_s1_D -> omc_uni_s2_D == omc_uni_s3_D == seed/out/omc
if [ "$STOP_AFTER_R5" -eq 0 ]; then
  t=$(ms)
  if [ -x "$B/omc_boot_D" ]; then
    run_pipe 120s "$B/omc_compose_D" "$TREE/seed/omc/uni/omc_compose.om" "$B/omc_boot_D" || true
  fi
  check_entry rung omc_compose_D "$B/omc_compose_D" $(( $(ms) - t )) || true

  if [ -x "$B/omc_compose_D" ]; then
    set +e
    (cd "$TREE" && run_t 120s "$B/omc_compose_D" --manifest seed/omc/uni/omc-uni.units --target a64linux > "$B/omc_uni_D.om" 2> "$B/compose.err")
    crc=$?
    set -e
    if [ "$crc" -eq 0 ] && [ -s "$B/omc_uni_D.om" ]; then
      say "PASS omc_compose_D composed seed/omc/uni/omc-uni.units ($(fbytes "$B/omc_uni_D.om") B)"
    else
      bad "omc_compose_D failed rc=$crc: $(head -c 200 "$B/compose.err" | tr '\n' ' ')"
      rm -f "$B/omc_uni_D.om"
    fi
  fi

  t=$(ms)
  if [ -x "$B/omc_boot_D" ] && [ -s "$B/omc_uni_D.om" ]; then
    run_pipe 120s "$B/omc_uni_s1_D" "$B/omc_uni_D.om" "$B/omc_boot_D" || true
  fi
  check_entry rung omc_uni_s1_D "$B/omc_uni_s1_D" $(( $(ms) - t )) || true

  t=$(ms)
  if [ -x "$B/omc_uni_s1_D" ] && [ -s "$B/omc_uni_D.om" ]; then
    run_pipe 120s "$B/omc_uni_s2_D" "$B/omc_uni_D.om" "$B/omc_uni_s1_D" || true
  fi
  check_entry rung omc_uni_s2_D "$B/omc_uni_s2_D" $(( $(ms) - t )) || true

  if [ -x "$B/omc_uni_s2_D" ] && [ -s "$B/omc_uni_D.om" ]; then
    t=$(ms)
    if run_pipe 120s "$B/omc_uni_s3_D" "$B/omc_uni_D.om" "$B/omc_uni_s2_D"; then
      if cmp -s "$B/omc_uni_s2_D" "$B/omc_uni_s3_D"; then
        say "PASS omc_uni_s2_D self-rebuild fixpoint ($(( $(ms) - t ))ms)"
      else
        bad "omc_uni_s2_D self-rebuild fixpoint diverged"
      fi
    fi
    if [ "$EXP_IS_LIVE" -eq 1 ]; then
      if [ ! -f "$TREE/seed/out/omc" ]; then
        bad "missing shipped compiler seed/out/omc"
      elif cmp -s "$B/omc_uni_s2_D" "$TREE/seed/out/omc"; then
        say "PASS omc_uni_s2_D matches seed/out/omc bit-for-bit"
      else
        bad "omc_uni_s2_D differs from seed/out/omc"
      fi
    else
      say "PASS omc_uni_s2_D matches historical pin $PIN (live CURRENT.tsv is v${LIVE_VER:-unknown})"
    fi
    if [ ! -f "$TREE/seed/rung4/tests/r5b_fwd.om" ]; then
      bad "missing probe seed/rung4/tests/r5b_fwd.om"
    elif run_pipe 60s "$B/fwd_r6" "$TREE/seed/rung4/tests/r5b_fwd.om" "$B/omc_uni_s2_D"; then
      set +e
      run_t 60s "$B/fwd_r6" >/dev/null 2>&1
      frc=$?
      set -e
      if [ "$frc" -eq 7 ]; then
        say "PASS omc_uni_s2_D compiles r5b_fwd.om; runs and exits 7"
      else
        bad "omc_uni_s2_D r5b_fwd.om exited $frc, want 7"
      fi
    fi
  fi
fi

say "chain_ms $(( $(ms) - T0 ))"

if [ "$fails" -ne 0 ]; then
  say "SEED_D0_GATE FAIL fails=$fails pin=$PIN"
  exit 1
fi

if [ "$ONLY_VERIFY" -eq 1 ]; then
  if [ "$SKIP_INPUT_CHECK" -ne 0 ] || [ "$STOP_AFTER_R5" -ne 0 ] || [ ! -x "$B/omc_uni_s2_D" ]; then
    say "SEED_D0_GATE FAIL partial_internal_nc_run_unexpectedly_succeeded pin=$PIN"
    exit 1
  fi
  say "SEED_D0_GATE VERIFY_PASS pin=$PIN"
  exit 0
fi

# 8. Mandatory negative controls in isolated shadow copies under $WORK/neg/
say "=== NEGATIVE CONTROLS (3 ISOLATED MUTANTS) ==="

assert_files_differ() {
  _afd_a="$1"
  _afd_b="$2"
  [ -f "$_afd_a" ] && [ -f "$_afd_b" ] || return 1
  _afd_rc=0
  cmp -s "$_afd_a" "$_afd_b" || _afd_rc=$?
  [ "$_afd_rc" -eq 1 ]
}

make_shadow_tree() {
  _dst="$1"
  rm -rf "$_dst"
  mkdir -p "$_dst/seed/helix/strand4_ascetic"
  for _item in "$TREE"/*; do
    _bn=$(basename "$_item")
    case "$_bn" in
      seed) ;;
      *) ln -s "$_item" "$_dst/$_bn" ;;
    esac
  done
  for _item in "$TREE/seed"/*; do
    _bn=$(basename "$_item")
    case "$_bn" in
      helix) ;;
      *) ln -s "$_item" "$_dst/seed/$_bn" ;;
    esac
  done
  for _item in "$TREE/seed/helix"/*; do
    _bn=$(basename "$_item")
    case "$_bn" in
      strand4_ascetic) ;;
      *) ln -s "$_item" "$_dst/seed/helix/$_bn" ;;
    esac
  done
  cp "$TREE/seed/helix/strand4_ascetic/"* "$_dst/seed/helix/strand4_ascetic/"
}

# Negative Control (a): 1-byte tamper in seedD0.d0 (verifies input-hash rejection AND execution divergence)
NEG_A="$WORK/neg/a_seedD0"
make_shadow_tree "$NEG_A/tree"
sed 's/^5c,01,80,d2/7c,01,80,d2/' "$TREE/seed/helix/strand4_ascetic/seedD0.d0" \
  > "$NEG_A/tree/seed/helix/strand4_ascetic/seedD0.d0"
if ! assert_files_differ "$TREE/seed/helix/strand4_ascetic/seedD0.d0" "$NEG_A/tree/seed/helix/strand4_ascetic/seedD0.d0"; then
  bad "neg_ctrl_a mutation did not modify seedD0.d0"
else
  set +e
  SEED_D0_INTERNAL_NC=1 sh "$SELF" --only-verify --stop-after-r5 --tree "$NEG_A/tree" --expect "$EXP" --out "$NEG_A/out1" > "$NEG_A/run1.log" 2>&1
  rc_a1=$?
  SEED_D0_INTERNAL_NC=1 sh "$SELF" --only-verify --no-input-check --stop-after-r5 --tree "$NEG_A/tree" --expect "$EXP" --out "$NEG_A/out2" > "$NEG_A/run2.log" 2>&1
  rc_a2=$?
  set -e
  if [ "$rc_a1" -eq 1 ] && grep -q '^FAIL input seed/helix/strand4_ascetic/seedD0.d0 ' "$NEG_A/run1.log" \
     && [ "$rc_a2" -eq 1 ] && grep -q '^FAIL rung seedD0 ' "$NEG_A/run2.log" \
     && grep -q '^FAIL seedD0 self-rebuild diverged' "$NEG_A/run2.log"; then
    say "PASS neg_ctrl_a 1-byte tampered seedD0.d0 caught (input_hash=FAIL rc=$rc_a1; exec_diverge=FAIL rc=$rc_a2)"
  else
    bad "neg_ctrl_a failed (rc1=$rc_a1 rc2=$rc_a2)"
  fi
fi

# Negative Control (b): poisoned omD2_vm.d1 / omD2_vm mutant (1-byte VM orr->eor flip; proves input, rung, AND VM execution failure caught)
NEG_B="$WORK/neg/b_omD2_vm"
make_shadow_tree "$NEG_B/tree"
sed 's/00,00,01,aa,c0,86,00,f8/00,00,01,ca,c0,86,00,f8/' "$TREE/seed/helix/strand4_ascetic/omD2_vm.d1" \
  > "$NEG_B/tree/seed/helix/strand4_ascetic/omD2_vm.d1"
if ! assert_files_differ "$TREE/seed/helix/strand4_ascetic/omD2_vm.d1" "$NEG_B/tree/seed/helix/strand4_ascetic/omD2_vm.d1"; then
  bad "neg_ctrl_b mutation did not modify omD2_vm.d1"
else
  set +e
  SEED_D0_INTERNAL_NC=1 sh "$SELF" --only-verify --stop-after-r5 --tree "$NEG_B/tree" --expect "$EXP" --out "$NEG_B/out1" > "$NEG_B/run1.log" 2>&1
  rc_b1=$?
  SEED_D0_INTERNAL_NC=1 sh "$SELF" --only-verify --no-input-check --stop-after-r5 --tree "$NEG_B/tree" --expect "$EXP" --out "$NEG_B/out2" > "$NEG_B/run2.log" 2>&1
  rc_b2=$?
  set -e
  if [ "$rc_b1" -eq 1 ] && grep -q '^FAIL input seed/helix/strand4_ascetic/omD2_vm.d1 ' "$NEG_B/run1.log" \
     && [ "$rc_b2" -eq 1 ] && grep -q '^FAIL rung omD2_vm ' "$NEG_B/run2.log" \
     && grep -q '^FAIL rung omc_s1_D ' "$NEG_B/run2.log" \
     && grep -q '^FAIL omc_s1_D on omc.om exited ' "$NEG_B/run2.log" \
     && grep -qE '^FAIL rung omc_boot_D[: ]' "$NEG_B/run2.log"; then
    say "PASS neg_ctrl_b poisoned omD2_vm.d1/omD2_vm caught (input_hash=FAIL rc=$rc_b1; vm_exec_diverge=FAIL rc=$rc_b2)"
  else
    bad "neg_ctrl_b failed (rc1=$rc_b1 rc2=$rc_b2)"
  fi
fi

# Negative Control (c): tampered expected-d0-v2.0.0.txt (1-hex-char flip on final rung omc_uni_s2_D)
NEG_C="$WORK/neg/c_expected"
mkdir -p "$NEG_C"
awk '
  $1 == "rung" && $2 == "omc_uni_s2_D" {
    ch = substr($3, 1, 1);
    repl = (ch == "0" ? "1" : "0");
    $3 = repl substr($3, 2);
  }
  { print }
' "$EXP" > "$NEG_C/bad-expected-d0.txt"
if ! assert_files_differ "$EXP" "$NEG_C/bad-expected-d0.txt"; then
  bad "neg_ctrl_c mutation did not modify expected table"
else
  set +e
  sh "$SELF" --only-verify --tree "$TREE" --expect "$NEG_C/bad-expected-d0.txt" --out "$NEG_C/out1" > "$NEG_C/run1.log" 2>&1
  rc_c=$?
  set -e
  if [ "$rc_c" -eq 1 ] && grep -q '^FAIL rung omc_uni_s2_D ' "$NEG_C/run1.log" \
     && grep -q '^SEED_D0_GATE FAIL ' "$NEG_C/run1.log"; then
    say "PASS neg_ctrl_c tampered expected-d0-v2.0.0.txt caught (rc=$rc_c)"
  else
    bad "neg_ctrl_c failed (rc=$rc_c)"
  fi
fi

if [ "$fails" -ne 0 ]; then
  say "SEED_D0_GATE FAIL fails=$fails pin=$PIN"
  exit 1
fi

if [ "$SKIP_INPUT_CHECK" -ne 0 ] || [ "$STOP_AFTER_R5" -ne 0 ] || [ ! -x "$B/omc_uni_s2_D" ]; then
  say "SEED_D0_GATE FAIL incomplete_verification_scope pin=$PIN"
  exit 1
fi

say "SEED_D0_GATE PASS pin=$PIN omc_boot=$(sha "$B/omc_boot_D") omc_uni=$(sha "$B/omc_uni_s2_D") neg_controls=3/3"
exit 0
