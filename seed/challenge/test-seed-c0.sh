#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# test-seed-c0.sh -- Standalone Strand C ("The Trickster") 404-byte W^X seed-chain bootstrap
# and Direct Trickster-NG Twist verification gate for Omega 2.0.0 (AArch64 Linux).
#
# Rebuilds every rung from scratch inside an isolated temporary directory without modifying
# any tracked repository files:
#   Primary Strand C:
#     seedC0.c0 (404 B W^X via loadC0.sh) -> asmC1 (fixpoint) -> omC2 -> omc_s1_C ->
#     omc_boot_C (fixpoint == bd5353e1...) -> omc_compose_C -> omc_uni_s1_C == omc_uni_s2_C
#     == seed/out/omc (b6ae8265fecd..., 7,285,292 B)
#   Direct Trickster-NG Twist (pure Strand C through omC2 -> ng_s1_C):
#     omC2 -> ng_s1_C (15 units from seed/ng/ng.units) -> ng_C (fixpoint) -> A_fast_C ->
#     omc_boot_twist_C (== omc_boot_C) -> omc_uni_s1_twist_C == omc_uni_s2_twist_C
#   Built-in executable negative controls (run by default):
#     A. 1-byte tampered seedC0.c0 copy (exact same file/binary byte count, caught by hash)
#     B. Poisoned omC2 mutant (1-byte source poison in omC2.c1 + 1-byte binary poison on omC2)
#     C. Tampered expected-c0-v2.0.0.txt copy (1-hex-char SHA-256 tamper + byte-count tamper)
#
# Usage:
#   sh seed/challenge/test-seed-c0.sh [--expect FILE] [--tree DIR] [--out DIR] [--skip-neg] [--keep-tmp]
#
# Exit codes: 0 = SEED_C0 PASS, 1 = SEED_C0 FAIL, 2 = usage, 3 = NOT_RUN (non-aarch64 Linux).
set -u

SELF_DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
SELF=$SELF_DIR/$(basename "$0")
R=$(CDPATH= cd -- "$SELF_DIR/../.." && pwd)

EXP=$R/seed/challenge/expected-c0-v2.0.0.txt
TREE=$R
TREE_EXPLICIT=0
OUT=
SKIP_NEG=0
KEEP_TMP=0
TIMEOUT_SEC=120

while [ $# -gt 0 ]; do
  case $1 in
    --expect)   [ $# -ge 2 ] && [ -n "$2" ] || { echo "usage: test-seed-c0.sh [--expect FILE] [--tree DIR] [--out DIR] [--skip-neg] [--keep-tmp]" >&2; exit 2; }; EXP=$2; shift 2 ;;
    --tree)     [ $# -ge 2 ] && [ -n "$2" ] || { echo "usage: test-seed-c0.sh [--expect FILE] [--tree DIR] [--out DIR] [--skip-neg] [--keep-tmp]" >&2; exit 2; }; TREE=$2; TREE_EXPLICIT=1; shift 2 ;;
    --out)      [ $# -ge 2 ] && [ -n "$2" ] || { echo "usage: test-seed-c0.sh [--expect FILE] [--tree DIR] [--out DIR] [--skip-neg] [--keep-tmp]" >&2; exit 2; }; OUT=$2; shift 2 ;;
    --skip-neg) SKIP_NEG=1; shift ;;
    --keep-tmp) KEEP_TMP=1; shift ;;
    *) echo "usage: test-seed-c0.sh [--expect FILE] [--tree DIR] [--out DIR] [--skip-neg] [--keep-tmp]" >&2; exit 2 ;;
  esac
done

HOST_ID="$(uname -s)/$(uname -m)"
if [ "$HOST_ID" != "Linux/aarch64" ]; then
  echo "SEED_C0 NOT_RUN: supported host is Linux/aarch64; this host is $HOST_ID"
  exit 3
fi

[ -r "$EXP" ] || { echo "SEED_C0 FAIL: expected table unreadable at $EXP" >&2; exit 1; }
[ -d "$TREE" ] || { echo "SEED_C0 FAIL: tree directory missing at $TREE" >&2; exit 1; }
TREE=$(CDPATH= cd -- "$TREE" && pwd) || exit 2
EXP_DIR=$(CDPATH= cd -- "$(dirname "$EXP")" && pwd) || exit 2
EXP=$EXP_DIR/$(basename "$EXP")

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
     || is_same_or_ancestor "$_cand" "$TREE" \
     || is_same_or_ancestor "$TREE/seed" "$_cand"; then
    return 1
  fi
  return 0
}

OUT_ABS=
if [ -n "$OUT" ]; then
  if [ -e "$OUT" ]; then
    [ -d "$OUT" ] || { echo "SEED_C0 FAIL: --out is not a directory: $OUT" >&2; exit 2; }
    _pre_abs=$(CDPATH= cd -- "$OUT" && pwd) || exit 2
    check_safe_out_abs "$_pre_abs" || { echo "SEED_C0 FAIL: refusing unsafe --out directory: $_pre_abs" >&2; exit 2; }
  fi
  mkdir -p "$OUT" || { echo "SEED_C0 FAIL: cannot create out dir $OUT" >&2; exit 1; }
  OUT_ABS=$(CDPATH= cd -- "$OUT" && pwd) || exit 1
  check_safe_out_abs "$OUT_ABS" || { echo "SEED_C0 FAIL: refusing unsafe --out directory: $OUT_ABS" >&2; exit 2; }
  WORK=$(mktemp -d "$OUT_ABS/.seed-c0-run.XXXXXX") || { echo "SEED_C0 FAIL: mktemp failed in $OUT_ABS" >&2; exit 1; }
  LOG=$OUT_ABS/seed-c0.log
else
  WORK=$(mktemp -d "${TMPDIR:-/tmp}/seed-c0-gate.XXXXXX") || { echo "SEED_C0 FAIL: mktemp failed" >&2; exit 1; }
  LOG=$WORK/seed-c0.log
fi

cleanup() {
  if [ "$KEEP_TMP" -eq 0 ] && [ -n "${WORK:-}" ]; then
    rm -rf "$WORK"
  fi
}
trap cleanup EXIT INT TERM

B=$WORK/b
CHECKED=$WORK/checked_rungs.txt
mkdir -p "$B" || exit 1
: > "$LOG"
: > "$CHECKED"

fails=0
say() { printf '%s\n' "$*" | tee -a "$LOG"; }
bad() { say "FAIL $*"; fails=$((fails + 1)); }
ms() {
  v=$(date +%s%3N 2>/dev/null)
  case $v in ''|*[!0-9]*) echo $(( $(date +%s) * 1000 )) ;; *) echo "$v" ;; esac
}
sha() { sha256sum "$1" | cut -d' ' -f1; }
bytes_of() { wc -c < "$1" | tr -d ' '; }
hex_slice() {
  od -An -tx1 -v -j "$2" -N "$3" "$1" | tr -s ' \t\r\n' ' ' | sed 's/^ //; s/ $//'
}
texec() {
  timeout --kill-after=10s "$TIMEOUT_SEC" "$@"
}

# run_pipe OUTFILE INFILE PROG [ARGS...]: run PROG with stdin INFILE, stdout OUTFILE under hard timeout.
run_pipe() {
  _out=$1
  _in=$2
  shift 2
  if texec "$@" < "$_in" > "$_out" 2> "$_out.err"; then
    chmod +x "$_out"
    return 0
  else
    _rc=$?
    bad "$(basename "$1") on $(basename "$_in") exited $_rc: $(head -c 200 "$_out.err")"
    rm -f "$_out"
    return 1
  fi
}

# run_ng_pass OUTFILE HEADER INFILE NGBIN [MODE]: pipe HEADER + INFILE into NGBIN.
run_ng_pass() {
  _out=$1
  _hdr=$2
  _in=$3
  _ng=$4
  _exec_flag=${5:-0}
  if { printf '%s\n' "$_hdr"; cat "$_in"; } | texec "$_ng" > "$_out" 2> "$_out.err"; then
    if [ "$_exec_flag" -eq 1 ]; then
      chmod +x "$_out"
    fi
    return 0
  else
    _rc=$?
    bad "$(basename "$_ng") ($_hdr) on $(basename "$_in") exited $_rc: $(head -c 200 "$_out.err")"
    rm -f "$_out"
    return 1
  fi
}

need_exec() {
  if [ -x "$1" ]; then
    return 0
  fi
  bad "NOT_RUN $2: $(basename "$1") missing"
  return 1
}

# Validate expected table structure, formats, uniqueness, and required entries dynamically.
validate_expected() {
  if [ ! -r "$TREE/seed/ng/ng.units" ]; then
    echo "missing readable seed/ng/ng.units in $TREE"
    return 1
  fi
  awk '
    BEGIN {
      arch_n = 0; pin_n = 0; bad_n = 0; ng_u_n = 0
      req_i["seed/helix/strand3_trickster/loadC0.sh"] = 1
      req_i["seed/helix/strand3_trickster/seedC0.c0"] = 1
      req_i["seed/helix/strand3_trickster/asmC1.c0"] = 1
      req_i["seed/helix/strand3_trickster/asmC1.c1"] = 1
      req_i["seed/helix/strand3_trickster/omC2.c1"] = 1
      req_i["seed/omc/omc.om"] = 1
      req_i["seed/omc/uni/omc_compose.om"] = 1
      req_i["seed/omc/uni/omc-uni.units"] = 1
      req_i["seed/rung4/tests/r5b_fwd.om"] = 1
      req_i["seed/ng/ng.units"] = 1
      req_r["seedC0.bin"] = 1
      req_r["asmC1"] = 1
      req_r["omC2"] = 1
      req_r["omc_s1_C"] = 1
      req_r["omc_boot_C"] = 1
      req_r["omc_compose_C"] = 1
      req_r["omc_uni_C.om"] = 1
      req_r["omc_uni_s1_C"] = 1
      req_r["omc_uni_s2_C"] = 1
      req_r["ng_15.src"] = 1
      req_r["ng_s1_C"] = 1
      req_r["ng_C"] = 1
      req_r["A_fast_C"] = 1
      req_r["omc_boot_twist_C"] = 1
      req_r["omc_uni_s1_twist_C"] = 1
      req_r["omc_uni_s2_twist_C"] = 1
    }
    NR == FNR {
      if ($0 ~ /^[[:space:]]*$/ || $0 ~ /^[[:space:]]*#/) next
      if (NF >= 2) { req_i[$2] = 1; ng_u_n++ }
      next
    }
    /^[[:space:]]*$/ || /^[[:space:]]*#/ { next }
    $1 == "arch" {
      if (NF != 2) { print "malformed arch line " FNR; bad_n++; next }
      arch_n++; arch_v = $2; next
    }
    $1 == "pin" {
      if (NF != 2 || $2 !~ /^[0-9a-f]{40}$/) { print "malformed pin line " FNR; bad_n++; next }
      pin_n++; next
    }
    $1 == "input" {
      if (NF != 4 || $3 !~ /^[0-9a-f]{64}$/ || $4 !~ /^[1-9][0-9]*$/ || $2 ~ /(^|\/)\.\.(\/|$)/) {
        print "malformed input line " FNR; bad_n++; next
      }
      if ($2 in seen_i) { print "duplicate input " $2; bad_n++; next }
      seen_i[$2] = 1; next
    }
    $1 == "rung" {
      if (NF != 4 || $3 !~ /^[0-9a-f]{64}$/ || $4 !~ /^[1-9][0-9]*$/) {
        print "malformed rung line " FNR; bad_n++; next
      }
      if ($2 in seen_r) { print "duplicate rung " $2; bad_n++; next }
      seen_r[$2] = 1; next
    }
    { print "unknown directive line " FNR ": " $1; bad_n++ }
    END {
      if (ng_u_n < 1) { print "no units listed in seed/ng/ng.units"; bad_n++ }
      if (arch_n != 1 || arch_v != "aarch64") { print "invalid or missing arch aarch64"; bad_n++ }
      if (pin_n != 1) { print "invalid or missing pin"; bad_n++ }
      for (k in req_i) if (!(k in seen_i)) { print "missing required input " k; bad_n++ }
      for (k in req_r) if (!(k in seen_r)) { print "missing required rung " k; bad_n++ }
      exit (bad_n > 0 ? 1 : 0)
    }
  ' "$TREE/seed/ng/ng.units" "$EXP"
}

# check_entry KIND NAME FILE [MS]: dynamically parse expected sha256 + exact byte count from $EXP.
check_entry() {
  _kind=$1
  _name=$2
  _file=$3
  _dur=${4:-}
  if [ "$_kind" = "rung" ]; then
    printf '%s\n' "$_name" >> "$CHECKED"
  fi
  _want=$(awk -v k="$_kind" -v n="$_name" '$1==k && $2==n {print $3" "$4}' "$EXP")
  if [ -z "$_want" ]; then
    bad "$_kind $_name: no entry in expected table"
    return 1
  fi
  if [ ! -f "$_file" ]; then
    bad "$_kind $_name: file missing ($_file)"
    return 1
  fi
  _got="$(sha "$_file") $(bytes_of "$_file")"
  if [ "$_got" = "$_want" ]; then
    say "PASS $_kind $_name $_got${_dur:+ ${_dur}ms}"
    return 0
  else
    bad "$_kind $_name got $_got want $_want"
    return 1
  fi
}

# make_overlay_tree DST: create a lightweight isolated copy of $TREE where only
# seed/helix/strand3_trickster is copied so negative controls never touch $TREE or .git.
make_overlay_tree() {
  _dst=$1
  mkdir -p "$_dst/seed/helix/strand3_trickster" || return 1
  for _e in "$TREE"/*; do
    _base=$(basename "$_e")
    [ "$_base" = "seed" ] && continue
    ln -s "$_e" "$_dst/$_base" || return 1
  done
  for _e in "$TREE"/seed/*; do
    _base=$(basename "$_e")
    [ "$_base" = "helix" ] && continue
    ln -s "$_e" "$_dst/seed/$_base" || return 1
  done
  for _e in "$TREE"/seed/helix/*; do
    _base=$(basename "$_e")
    [ "$_base" = "strand3_trickster" ] && continue
    ln -s "$_e" "$_dst/seed/helix/$_base" || return 1
  done
  cp "$TREE"/seed/helix/strand3_trickster/* "$_dst/seed/helix/strand3_trickster/" || return 1
}

# probe_r5b COMPILER LABEL: compile seed/rung4/tests/r5b_fwd.om and verify exit code 7.
probe_r5b() {
  _cc=$1
  _lbl=$2
  _bin=$B/probe_${_lbl}
  if run_pipe "$_bin" "$TREE/seed/rung4/tests/r5b_fwd.om" "$_cc"; then
    texec "$_bin" >/dev/null 2>&1
    _rc=$?
    if [ "$_rc" -eq 7 ]; then
      say "PASS probe $_lbl compiles r5b_fwd.om; runs and exits 7"
    else
      bad "probe $_lbl r5b_fwd.om exited $_rc, want 7"
    fi
  fi
}

say "omega strand-c (trickster seedC0) bootstrap + direct ng twist gate"
say "date $(date -u +%FT%TZ)"
say "host $(uname -srm)"
say "checker_sha256 $(sha "$SELF")"
say "expected_file $EXP"
say "expected_sha256 $(sha "$EXP")"
say "tree $TREE"

val_err=$(validate_expected 2>&1)
if [ $? -ne 0 ]; then
  bad "expected table validation failed: $val_err"
  say "SEED_C0 FAIL fails=$fails"
  exit 1
fi

pin=$(awk '$1=="pin"{print $2}' "$EXP")
say "pin $pin"

LIVE_VER=""
LIVE_A64_PAIR=""
if [ -r "$R/si/release/CURRENT.tsv" ]; then
  LIVE_VER=$(awk -F'\t' '$1=="release_version"{print $2; exit}' "$R/si/release/CURRENT.tsv")
  _la_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2; exit}' "$R/si/release/CURRENT.tsv")
  _la_b=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2; exit}' "$R/si/release/CURRENT.tsv")
  [ -n "$_la_sha" ] && [ -n "$_la_b" ] && LIVE_A64_PAIR="$_la_sha $_la_b"
fi
EXP_UNI_PAIR=$(awk '$1=="rung" && $2=="omc_uni_s2_C"{print $3" "$4; exit}' "$EXP")
EXP_OMC_PAIR=$(awk '$1=="input" && $2=="seed/omc/omc.om"{print $3" "$4; exit}' "$EXP")
LIVE_OMC_PAIR=""
if [ -r "$TREE/seed/omc/omc.om" ]; then
  LIVE_OMC_PAIR="$(sha "$TREE/seed/omc/omc.om") $(bytes_of "$TREE/seed/omc/omc.om")"
fi
EXP_IS_LIVE=0
if [ -n "$LIVE_A64_PAIR" ] && [ "$EXP_UNI_PAIR" = "$LIVE_A64_PAIR" ] && [ "$EXP_OMC_PAIR" = "$LIVE_OMC_PAIR" ]; then
  EXP_IS_LIVE=1
fi

# Verify pin consistency against git object database when running on a non-shallow git checkout.
if [ -e "$R/.git" ] && command -v git >/dev/null 2>&1; then
  is_shallow=$(git -C "$R" rev-parse --is-shallow-repository 2>/dev/null || echo true)
  if git -C "$R" cat-file -e "$pin^{commit}" 2>/dev/null; then
    pin_omc_sha=$(git -C "$R" show "$pin:seed/omc/omc.om" | sha256sum | cut -d' ' -f1)
    want_omc_sha=$(awk '$1=="input" && $2=="seed/omc/omc.om"{print $3}' "$EXP")
    if [ "$pin_omc_sha" = "$want_omc_sha" ]; then
      say "PASS pin $pin matches seed/omc/omc.om $pin_omc_sha"
    else
      bad "pin $pin seed/omc/omc.om got $pin_omc_sha want $want_omc_sha"
    fi
    if [ "$TREE_EXPLICIT" -eq 0 ] && [ "$EXP_IS_LIVE" -eq 0 ]; then
      TREE="$WORK/pin_src"
      mkdir -p "$TREE"
      _plist="$WORK/pin_paths.txt"
      _units="$WORK/pin_units.txt"
      : > "$_units"
      if git -C "$R" cat-file -e "${pin}:seed/omc/uni/omc-uni.units" 2>/dev/null; then
        git -C "$R" show "${pin}:seed/omc/uni/omc-uni.units" > "$_units"
      fi
      {
        printf '%s\n' seed/helix seed/omc seed/ng seed/rung4/tests si/directives
        awk '$1=="input" && NF>=2 { print $2 }' "$EXP"
        awk '!/^[[:space:]]*#/ && NF>=2 { print $2 }' "$_units"
      } | LC_ALL=C sort -u | grep -v '^seed/out' > "$_plist"
      set --
      while IFS= read -r _ap; do
        [ -n "$_ap" ] || continue
        set -- "$@" "$_ap"
      done < "$_plist"
      git -C "$R" archive "$pin" -- "$@" > "$WORK/pin.tar" || { bad "git archive $pin failed"; exit 1; }
      tar -xf "$WORK/pin.tar" -C "$TREE" || { bad "tar extract $pin failed"; exit 1; }
      rm -f "$WORK/pin.tar"
      say "source git archive $pin (historical pin; live CURRENT.tsv is v${LIVE_VER:-unknown})"
    fi
  elif [ "$is_shallow" = "false" ]; then
    bad "pin commit $pin missing in non-shallow git repository $R"
  else
    say "NOTE pin $pin absent in shallow clone; verifying working tree inputs directly"
  fi
fi

# Phase 1: Verify every input file listed in the expected table (SHA-256 + exact byte count).
for _inpath in $(awk '$1=="input"{print $2}' "$EXP"); do
  check_entry input "$_inpath" "$TREE/$_inpath"
done

T0=$(ms)
SC=$TREE/seed/helix/strand3_trickster

# Phase 2A: Rung C0 (seedC0.c0 -> 404 B W^X seedC0.bin + ELF W^X check + self-rebuild + controls).
t=$(ms)
if texec sh "$SC/loadC0.sh" "$SC/seedC0.c0" "$B/seedC0.bin" 2> "$B/loadC0.err"; then
  chmod +x "$B/seedC0.bin"
else
  bad "loadC0.sh failed: $(head -c 200 "$B/loadC0.err")"
  rm -f "$B/seedC0.bin"
fi
check_entry rung seedC0.bin "$B/seedC0.bin" $(( $(ms) - t ))

if need_exec "$B/seedC0.bin" seedC0.wx; then
  h_magic=$(hex_slice "$B/seedC0.bin" 0 4)
  h_ptype=$(hex_slice "$B/seedC0.bin" 64 4)
  h_flags=$(hex_slice "$B/seedC0.bin" 68 4)
  h_fsz=$(hex_slice "$B/seedC0.bin" 96 8)
  h_msz=$(hex_slice "$B/seedC0.bin" 104 8)
  if [ "$h_magic" = "7f 45 4c 46" ] && [ "$h_ptype" = "01 00 00 00" ] && \
     [ "$h_flags" = "05 00 00 00" ] && [ "$h_fsz" = "94 01 00 00 00 00 00 00" ] && \
     [ "$h_msz" = "94 01 00 00 00 00 00 00" ]; then
    say "PASS seedC0.bin ELF W^X verified (PT_LOAD PF_R|PF_X=5 filesz=404 memsz=404)"
  else
    bad "seedC0.bin ELF W^X header invalid (magic=$h_magic ptype=$h_ptype flags=$h_flags fsz=$h_fsz msz=$h_msz)"
  fi

  if run_pipe "$B/seedC0.self" "$SC/seedC0.c0" "$B/seedC0.bin"; then
    if cmp -s "$B/seedC0.bin" "$B/seedC0.self"; then
      say "PASS seedC0.bin rebuilds itself bit-exact"
    else
      bad "seedC0.bin self-rebuild mismatch"
    fi
  fi

  printf 'ZZ\n' | texec "$B/seedC0.bin" >/dev/null 2>&1
  rc_bad=$?
  printf 'a\n' | texec "$B/seedC0.bin" >/dev/null 2>&1
  rc_odd=$?
  if [ "$rc_bad" -eq 11 ] && [ "$rc_odd" -eq 12 ]; then
    say "PASS seedC0.bin built-in error controls (bad-char=11 odd-nibble=12)"
  else
    bad "seedC0.bin built-in error controls got bad-char=$rc_bad odd-nibble=$rc_odd (want 11, 12)"
  fi
fi

# Phase 2B: Rung C1 (asmC1_s0 -> asmC1_s1 -> asmC1_fp fixpoint).
t=$(ms)
if need_exec "$B/seedC0.bin" asmC1_s0; then
  run_pipe "$B/asmC1_s0" "$SC/asmC1.c0" "$B/seedC0.bin"
fi
if need_exec "$B/asmC1_s0" asmC1_s1; then
  run_pipe "$B/asmC1_s1" "$SC/asmC1.c1" "$B/asmC1_s0"
fi
if need_exec "$B/asmC1_s1" asmC1_fp; then
  run_pipe "$B/asmC1_fp" "$SC/asmC1.c1" "$B/asmC1_s1"
fi
if [ -f "$B/asmC1_s0" ] && [ -f "$B/asmC1_s1" ] && [ -f "$B/asmC1_fp" ]; then
  if cmp -s "$B/asmC1_s0" "$B/asmC1_s1" && cmp -s "$B/asmC1_s1" "$B/asmC1_fp"; then
    say "PASS asmC1 self-rebuild fixpoint (asmC1_s0 == asmC1_s1 == asmC1_fp)"
  else
    bad "asmC1 self-rebuild fixpoint mismatch"
  fi
fi
check_entry rung asmC1 "$B/asmC1_s1" $(( $(ms) - t ))

# Phase 2C: Rung C2 (omC2 3-address register-allocator compiler).
t=$(ms)
if need_exec "$B/asmC1_s1" omC2; then
  run_pipe "$B/omC2" "$SC/omC2.c1" "$B/asmC1_s1"
fi
check_entry rung omC2 "$B/omC2" $(( $(ms) - t ))

# Phase 2D: Rung 5 (omc_s1_C -> omc_boot_C -> omc_boot_C_fp fixpoint).
t=$(ms)
if need_exec "$B/omC2" omc_s1_C; then
  run_pipe "$B/omc_s1_C" "$TREE/seed/omc/omc.om" "$B/omC2"
fi
check_entry rung omc_s1_C "$B/omc_s1_C" $(( $(ms) - t ))

t=$(ms)
if need_exec "$B/omc_s1_C" omc_boot_C; then
  run_pipe "$B/omc_boot_C" "$TREE/seed/omc/omc.om" "$B/omc_s1_C"
fi
check_entry rung omc_boot_C "$B/omc_boot_C" $(( $(ms) - t ))

if need_exec "$B/omc_boot_C" omc_boot_C_fp; then
  if [ -f "$B/omc_s1_C" ] && cmp -s "$B/omc_s1_C" "$B/omc_boot_C"; then
    bad "omc_s1_C and omc_boot_C must be distinct binaries (3-addr omC2 vs self-hosted omc)"
  else
    say "PASS omc_s1_C distinct from omc_boot_C (orthogonal 3-addr Stage-1 ELF)"
  fi
  if run_pipe "$B/omc_boot_C_fp" "$TREE/seed/omc/omc.om" "$B/omc_boot_C"; then
    if cmp -s "$B/omc_boot_C" "$B/omc_boot_C_fp"; then
      say "PASS omc_boot_C self-rebuild fixpoint (omc_boot_C == omc_boot_C_fp)"
    else
      bad "omc_boot_C self-rebuild fixpoint mismatch"
    fi
  fi
  probe_r5b "$B/omc_boot_C" omc_boot_C
fi

# Phase 2E: Unified Rung-6 (omc_compose_C -> omc_uni_C.om -> omc_uni_s1_C == omc_uni_s2_C == seed/out/omc).
t=$(ms)
if need_exec "$B/omc_boot_C" omc_compose_C; then
  run_pipe "$B/omc_compose_C" "$TREE/seed/omc/uni/omc_compose.om" "$B/omc_boot_C"
fi
check_entry rung omc_compose_C "$B/omc_compose_C" $(( $(ms) - t ))

t=$(ms)
if need_exec "$B/omc_compose_C" omc_uni_C.om; then
  if (cd "$TREE" && texec "$B/omc_compose_C" --manifest seed/omc/uni/omc-uni.units --target a64linux > "$B/omc_uni_C.om" 2> "$B/omc_uni_C.err"); then
    :
  else
    bad "omc_compose_C failed: $(head -c 200 "$B/omc_uni_C.err")"
    rm -f "$B/omc_uni_C.om"
  fi
fi
check_entry rung omc_uni_C.om "$B/omc_uni_C.om" $(( $(ms) - t ))

t=$(ms)
if need_exec "$B/omc_boot_C" omc_uni_s1_C && [ -f "$B/omc_uni_C.om" ]; then
  run_pipe "$B/omc_uni_s1_C" "$B/omc_uni_C.om" "$B/omc_boot_C"
fi
check_entry rung omc_uni_s1_C "$B/omc_uni_s1_C" $(( $(ms) - t ))

t=$(ms)
if need_exec "$B/omc_uni_s1_C" omc_uni_s2_C && [ -f "$B/omc_uni_C.om" ]; then
  run_pipe "$B/omc_uni_s2_C" "$B/omc_uni_C.om" "$B/omc_uni_s1_C"
fi
check_entry rung omc_uni_s2_C "$B/omc_uni_s2_C" $(( $(ms) - t ))

if [ -f "$B/omc_uni_s1_C" ] && [ -f "$B/omc_uni_s2_C" ]; then
  if cmp -s "$B/omc_uni_s1_C" "$B/omc_uni_s2_C"; then
    say "PASS omc_uni_C self-rebuild fixpoint (omc_uni_s1_C == omc_uni_s2_C)"
  else
    bad "omc_uni_s1_C != omc_uni_s2_C"
  fi
  if [ "$EXP_IS_LIVE" = 1 ] && [ -f "$TREE/seed/out/omc" ]; then
    if cmp -s "$B/omc_uni_s2_C" "$TREE/seed/out/omc"; then
      say "PASS omc_uni_s2_C matches shipped seed/out/omc bit-exact"
    else
      bad "omc_uni_s2_C differs from shipped seed/out/omc"
    fi
  elif [ "$EXP_IS_LIVE" = 0 ]; then
    say "PASS omc_uni_s2_C matches historical pin $pin (live CURRENT.tsv is v${LIVE_VER:-unknown})"
  fi
  probe_r5b "$B/omc_uni_s2_C" omc_uni_s2_C
fi

# Phase 3: Direct Trickster-NG Twist (omC2 -> ng_s1_C -> ng_C -> A_fast_C -> omc_boot_twist_C -> omc_uni_twist_C).
t=$(ms)
: > "$B/ng_15.src"
ng_cat_ok=1
while IFS= read -r _ng_line || [ -n "$_ng_line" ]; do
  case $_ng_line in ''|'#'*) continue ;; esac
  _ng_path=$(printf '%s\n' "$_ng_line" | awk '{print $2}')
  if [ -z "$_ng_path" ] || [ ! -r "$TREE/$_ng_path" ]; then
    bad "ng.units missing unit $_ng_path"
    ng_cat_ok=0
    break
  fi
  cat "$TREE/$_ng_path" >> "$B/ng_15.src" || { bad "failed reading $_ng_path"; ng_cat_ok=0; break; }
done < "$TREE/seed/ng/ng.units"
if [ "$ng_cat_ok" -ne 1 ]; then
  rm -f "$B/ng_15.src"
fi
check_entry rung ng_15.src "$B/ng_15.src" $(( $(ms) - t ))

t=$(ms)
if need_exec "$B/omC2" ng_s1_C && [ -f "$B/ng_15.src" ]; then
  run_pipe "$B/ng_s1_C" "$B/ng_15.src" "$B/omC2"
fi
check_entry rung ng_s1_C "$B/ng_s1_C" $(( $(ms) - t ))

t=$(ms)
if need_exec "$B/ng_s1_C" ng_C && [ -f "$B/ng_15.src" ]; then
  if run_ng_pass "$B/ng.ir" "@ng front-ir" "$B/ng_15.src" "$B/ng_s1_C" 0 && \
     run_ng_pass "$B/ng.opt.ir" "@ng opt" "$B/ng.ir" "$B/ng_s1_C" 0 && \
     run_ng_pass "$B/ng_C" "@ng a64" "$B/ng.opt.ir" "$B/ng_s1_C" 1; then
    :
  fi
fi
check_entry rung ng_C "$B/ng_C" $(( $(ms) - t ))

if need_exec "$B/ng_C" ng_C_fp && [ -f "$B/ng_15.src" ]; then
  if run_ng_pass "$B/ng_fp.ir" "@ng front-ir" "$B/ng_15.src" "$B/ng_C" 0 && \
     run_ng_pass "$B/ng_fp.opt.ir" "@ng opt" "$B/ng_fp.ir" "$B/ng_C" 0 && \
     run_ng_pass "$B/ng_C_fp" "@ng a64" "$B/ng_fp.opt.ir" "$B/ng_C" 1; then
    if cmp -s "$B/ng_C" "$B/ng_C_fp"; then
      say "PASS ng_C self-rebuild fixpoint (ng_C == ng_C_fp)"
    else
      bad "ng_C self-rebuild fixpoint mismatch"
    fi
  fi
fi

t=$(ms)
if need_exec "$B/ng_C" A_fast_C; then
  if run_ng_pass "$B/omc.ir" "@ng front-ir" "$TREE/seed/omc/omc.om" "$B/ng_C" 0 && \
     run_ng_pass "$B/omc.opt.ir" "@ng opt" "$B/omc.ir" "$B/ng_C" 0 && \
     run_ng_pass "$B/A_fast_C" "@ng a64" "$B/omc.opt.ir" "$B/ng_C" 1; then
    :
  fi
fi
check_entry rung A_fast_C "$B/A_fast_C" $(( $(ms) - t ))

t=$(ms)
if need_exec "$B/A_fast_C" omc_boot_twist_C; then
  run_pipe "$B/omc_boot_twist_C" "$TREE/seed/omc/omc.om" "$B/A_fast_C"
fi
check_entry rung omc_boot_twist_C "$B/omc_boot_twist_C" $(( $(ms) - t ))

if [ -f "$B/omc_boot_twist_C" ] && [ -f "$B/omc_boot_C" ]; then
  if cmp -s "$B/omc_boot_twist_C" "$B/omc_boot_C"; then
    say "PASS Direct Trickster-NG Twist converges bit-exact on omc_boot_C"
  else
    bad "omc_boot_twist_C differs from omc_boot_C"
  fi
fi

t=$(ms)
if need_exec "$B/omc_boot_twist_C" omc_uni_s1_twist_C; then
  if run_pipe "$B/omc_compose_twist_C" "$TREE/seed/omc/uni/omc_compose.om" "$B/omc_boot_twist_C"; then
    if (cd "$TREE" && texec "$B/omc_compose_twist_C" --manifest seed/omc/uni/omc-uni.units --target a64linux > "$B/omc_uni_twist_C.om" 2> "$B/omc_uni_twist_C.err"); then
      run_pipe "$B/omc_uni_s1_twist_C" "$B/omc_uni_twist_C.om" "$B/omc_boot_twist_C"
    else
      bad "omc_compose_twist_C failed: $(head -c 200 "$B/omc_uni_twist_C.err")"
    fi
  fi
fi
check_entry rung omc_uni_s1_twist_C "$B/omc_uni_s1_twist_C" $(( $(ms) - t ))

t=$(ms)
if need_exec "$B/omc_uni_s1_twist_C" omc_uni_s2_twist_C && [ -f "$B/omc_uni_twist_C.om" ]; then
  run_pipe "$B/omc_uni_s2_twist_C" "$B/omc_uni_twist_C.om" "$B/omc_uni_s1_twist_C"
fi
check_entry rung omc_uni_s2_twist_C "$B/omc_uni_s2_twist_C" $(( $(ms) - t ))

if [ -f "$B/omc_uni_s1_twist_C" ] && [ -f "$B/omc_uni_s2_twist_C" ]; then
  if cmp -s "$B/omc_uni_s1_twist_C" "$B/omc_uni_s2_twist_C"; then
    say "PASS Direct Trickster-NG Twist unified fixpoint (omc_uni_s1_twist_C == omc_uni_s2_twist_C)"
  else
    bad "omc_uni_s1_twist_C != omc_uni_s2_twist_C"
  fi
  if [ -f "$B/omc_uni_s2_C" ] && cmp -s "$B/omc_uni_s2_twist_C" "$B/omc_uni_s2_C"; then
    say "PASS Direct Trickster-NG Twist converges bit-exact on omc_uni_s2_C (seed/out/omc)"
  else
    bad "omc_uni_s2_twist_C differs from omc_uni_s2_C"
  fi
  probe_r5b "$B/omc_uni_s2_twist_C" omc_uni_s2_twist_C
fi

# Verify every rung row declared in $EXP was actually verified (zero unverified table entries).
unverified=$(awk 'NR==FNR{seen[$1]=1; next} $1=="rung" && !($2 in seen){print $2}' "$CHECKED" "$EXP")
if [ -n "$unverified" ]; then
  bad "expected table contains unverified rung entries: $unverified"
fi

say "chain_ms $(( $(ms) - T0 ))"

# Phase 4: Built-in executable negative controls (all run in isolated $WORK/neg_* directories).
if [ "$SKIP_NEG" -eq 0 ]; then
  TNEG=$(ms)
  say "=== NEGATIVE CONTROLS (isolated under $WORK) ==="

  # Control A: 1-byte tampered seedC0.c0 copy (exact same 4,983 B source and 404 B W^X ELF size).
  NEGA=$WORK/neg_a
  mkdir -p "$NEGA"
  if make_overlay_tree "$NEGA/tree"; then
    S_ORIG="$TREE/seed/helix/strand3_trickster/seedC0.c0"
    S_MUT="$NEGA/tree/seed/helix/strand3_trickster/seedC0.c0"
    sed 's/^13:00:80:d2  % \[2\]  movz x19, #0$/33:00:80:d2  % [2]  movz x19, #0/' "$S_ORIG" > "$S_MUT"
    if cmp -s "$S_ORIG" "$S_MUT" || [ "$(bytes_of "$S_ORIG")" != "$(bytes_of "$S_MUT")" ]; then
      bad "NEG-A setup failed: seedC0.c0 1-byte same-size mutation invalid"
    else
      texec sh "$SELF" --skip-neg --expect "$EXP" --tree "$NEGA/tree" --out "$NEGA/out" > "$NEGA/run.log" 2>&1
      rc_a=$?
      if [ "$rc_a" -eq 1 ] && \
         grep -q '^FAIL input seed/helix/strand3_trickster/seedC0\.c0 ' "$NEGA/run.log" && \
         grep -q '^FAIL rung seedC0\.bin ' "$NEGA/run.log"; then
        say "PASS NEG-A 1-byte tampered seedC0.c0 rejected (rc=$rc_a, input+seedC0.bin hash mismatch caught)"
      else
        bad "NEG-A 1-byte tampered seedC0.c0 was not properly rejected (rc=$rc_a)"
      fi
    fi
  else
    bad "NEG-A overlay tree setup failed"
  fi

  # Control B1: 1-byte source poison in omC2.c1 target_rt_blob (exact same sizes, propagates into omC2, omc_s1_C, ng_s1_C).
  NEGB=$WORK/neg_b
  mkdir -p "$NEGB"
  if make_overlay_tree "$NEGB/tree"; then
    O_ORIG="$TREE/seed/helix/strand3_trickster/omC2.c1"
    O_MUT="$NEGB/tree/seed/helix/strand3_trickster/omC2.c1"
    sed 's/^7f:45:4c:46:02:01:01:00:00:00:00:00:00:00:00:00  % Target W\^X ELF/7f:45:4c:46:02:01:01:00:00:00:00:00:00:00:00:01  % Target W^X ELF/' "$O_ORIG" > "$O_MUT"
    if cmp -s "$O_ORIG" "$O_MUT" || [ "$(bytes_of "$O_ORIG")" != "$(bytes_of "$O_MUT")" ]; then
      bad "NEG-B1 setup failed: omC2.c1 1-byte same-size mutation invalid"
    else
      texec sh "$SELF" --skip-neg --expect "$EXP" --tree "$NEGB/tree" --out "$NEGB/out" > "$NEGB/run.log" 2>&1
      rc_b1=$?
      if [ "$rc_b1" -eq 1 ] && \
         grep -q '^FAIL input seed/helix/strand3_trickster/omC2\.c1 ' "$NEGB/run.log" && \
         grep -q '^FAIL rung omC2 ' "$NEGB/run.log" && \
         grep -q '^FAIL rung omc_s1_C ' "$NEGB/run.log" && \
         grep -q '^FAIL rung ng_s1_C ' "$NEGB/run.log"; then
        say "PASS NEG-B1 1-byte poisoned omC2.c1 rejected (rc=$rc_b1, omC2+omc_s1_C+ng_s1_C divergence caught)"
      else
        bad "NEG-B1 1-byte poisoned omC2.c1 was not properly rejected (rc=$rc_b1)"
      fi
    fi
  else
    bad "NEG-B1 overlay tree setup failed"
  fi

  # Control B2: Direct 1-byte binary poison on compiled omC2 ELF target_rt_blob e_ident[15].
  if [ -x "$B/omC2" ]; then
    omc2_sz=$(bytes_of "$B/omC2")
    rt_off=$(( omc2_sz - 560 ))
    patch_off=$(( rt_off + 15 ))
    if [ "$rt_off" -gt 0 ] && [ "$(hex_slice "$B/omC2" "$rt_off" 4)" = "7f 45 4c 46" ] && \
       [ "$(hex_slice "$B/omC2" "$patch_off" 1)" = "00" ]; then
      cp "$B/omC2" "$NEGB/omC2.poisoned" && chmod +x "$NEGB/omC2.poisoned"
      printf '\001' | dd of="$NEGB/omC2.poisoned" bs=1 seek="$patch_off" count=1 conv=notrunc 2>/dev/null
      want_omc2=$(awk '$1=="rung" && $2=="omC2"{print $3" "$4}' "$EXP")
      got_omc2_bad="$(sha "$NEGB/omC2.poisoned") $(bytes_of "$NEGB/omC2.poisoned")"
      want_s1=$(awk '$1=="rung" && $2=="omc_s1_C"{print $3" "$4}' "$EXP")
      if texec "$NEGB/omC2.poisoned" < "$TREE/seed/omc/omc.om" > "$NEGB/omc_s1.poisoned" 2>/dev/null; then
        got_s1_bad="$(sha "$NEGB/omc_s1.poisoned") $(bytes_of "$NEGB/omc_s1.poisoned")"
        if [ "$got_omc2_bad" != "$want_omc2" ] && [ "$got_s1_bad" != "$want_s1" ]; then
          say "PASS NEG-B2 1-byte binary-poisoned omC2 detected and propagates to divergent omc_s1_C"
        else
          bad "NEG-B2 binary-poisoned omC2 failed to diverge from expected digests"
        fi
      else
        if [ "$got_omc2_bad" != "$want_omc2" ]; then
          say "PASS NEG-B2 1-byte binary-poisoned omC2 detected and aborted downstream compile"
        else
          bad "NEG-B2 binary-poisoned omC2 matched expected digest"
        fi
      fi
    else
      bad "NEG-B2 setup failed: unexpected target_rt_blob offset in compiled omC2"
    fi
  else
    bad "NEG-B2 skipped: compiled omC2 missing"
  fi

  # Control C1: Tampered expected-c0-v2.0.0.txt copy (1-hex-char SHA-256 tamper on rung omc_uni_s2_C).
  NEGC=$WORK/neg_c
  mkdir -p "$NEGC"
  awk '
    $1=="rung" && $2=="omc_uni_s2_C" {
      h = $3
      last = substr(h, length(h), 1)
      rep = (last == "0" ? "1" : "0")
      $3 = substr(h, 1, length(h) - 1) rep
    }
    { print }
  ' "$EXP" > "$NEGC/expected.bad_sha.txt"
  if cmp -s "$EXP" "$NEGC/expected.bad_sha.txt"; then
    bad "NEG-C1 setup failed: expected table SHA-256 mutation did not modify file"
  else
    texec sh "$SELF" --skip-neg --expect "$NEGC/expected.bad_sha.txt" --tree "$TREE" --out "$NEGC/out_sha" > "$NEGC/run_sha.log" 2>&1
    rc_c1=$?
    if [ "$rc_c1" -eq 1 ] && grep -q '^FAIL rung omc_uni_s2_C ' "$NEGC/run_sha.log"; then
      say "PASS NEG-C1 tampered expected-table SHA-256 rejected (rc=$rc_c1, omc_uni_s2_C mismatch caught)"
    else
      bad "NEG-C1 tampered expected-table SHA-256 was not properly rejected (rc=$rc_c1)"
    fi
  fi

  # Control C2: Tampered expected-c0-v2.0.0.txt copy (exact byte-count tamper on rung omc_boot_C).
  awk '
    $1=="rung" && $2=="omc_boot_C" { $4 = ($4 + 1) }
    { print }
  ' "$EXP" > "$NEGC/expected.bad_bytes.txt"
  if cmp -s "$EXP" "$NEGC/expected.bad_bytes.txt"; then
    bad "NEG-C2 setup failed: expected table byte-count mutation did not modify file"
  else
    texec sh "$SELF" --skip-neg --expect "$NEGC/expected.bad_bytes.txt" --tree "$TREE" --out "$NEGC/out_bytes" > "$NEGC/run_bytes.log" 2>&1
    rc_c2=$?
    if [ "$rc_c2" -eq 1 ] && grep -q '^FAIL rung omc_boot_C ' "$NEGC/run_bytes.log"; then
      say "PASS NEG-C2 tampered expected-table byte count rejected (rc=$rc_c2, omc_boot_C mismatch caught)"
    else
      bad "NEG-C2 tampered expected-table byte count was not properly rejected (rc=$rc_c2)"
    fi
  fi

  say "neg_controls_ms $(( $(ms) - TNEG ))"
fi

if [ "$fails" -eq 0 ]; then
  say "SEED_C0 PASS pin=$pin omc_boot=$(sha "$B/omc_boot_C") omc_uni=$(sha "$B/omc_uni_s2_C") twist=PASS neg=$([ "$SKIP_NEG" -eq 0 ] && echo PASS || echo SKIPPED)"
  exit 0
fi

say "SEED_C0 FAIL fails=$fails pin=$pin"
exit 1
