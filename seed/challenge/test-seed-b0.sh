#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# test-seed-b0.sh -- Standalone Strand B (396 B W^X seedB0.b0) convergence gate for Omega 2.0.0.
#
# Rebuilds the full Strand B ladder from seed/helix/rung0/seedB0.b0 (396 B W^X) using only POSIX sh
# and coreutils as external orchestration, verifying:
#   1. Every source input pin (SHA-256 and byte count) in seed/challenge/expected-b0-v2.0.0.txt.
#   2. Direct Strand B convergence: seedB0 -> hexB1_s0 == hexB1 -> omB2 -> omc_s1_B (distinct
#      stack-machine ELF) -> omc_boot_B (matching primary seed0 omc_boot) -> Unified Rung-6
#      omc_compose_B -> omc_uni_B.om -> omc_uni_s1 == omc_uni_s2 == omc_uni_s3 == seed/out/omc.
#   3. Full 15-file Double Helix Twist from seedB0: omB2 -> ng_stage1_B -> ng_B == ng_B2 == ng_A2
#      -> A_fast_B -> omc_boot_twist == omc_boot_B and omc_uni_twist == seed/out/omc.
#   4. Built-in negative controls (default on; disable only with --no-negatives):
#      (a) 1-byte tampered seedB0.b0 (same 396 B binary size, caught on input and seedB0 rung)
#      (b) poisoned omB2 NOP mutant (same 16,704 B binary size, plus emitted NOP codegen divergence)
#      (c) tampered expected-b0-v2.0.0.txt (black-box re-invocation must exit 1 on omc_uni_s2)
#
# Usage:
#   sh seed/challenge/test-seed-b0.sh [--expect FILE] [--no-negatives]
#
# Exit codes: 0 = PASS, 1 = FAIL, 2 = usage, 3 = NOT_RUN (non-Linux/aarch64 or missing table).
set -u

SELF=$(CDPATH= cd -- "$(dirname "$0")" && pwd)/$(basename "$0")
R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
EXP=$R/seed/challenge/expected-b0-v2.0.0.txt
RUN_NEG=1
STEP_TIMEOUT=120

while [ $# -gt 0 ]; do
  case $1 in
    --expect)
      [ $# -ge 2 ] || { printf 'usage: test-seed-b0.sh [--expect FILE] [--no-negatives]\n' >&2; exit 2; }
      EXP=$2
      shift 2
      ;;
    --no-negatives)
      RUN_NEG=0
      shift
      ;;
    -h|--help)
      printf 'usage: test-seed-b0.sh [--expect FILE] [--no-negatives]\n'
      exit 0
      ;;
    *)
      printf 'usage: test-seed-b0.sh [--expect FILE] [--no-negatives]\n' >&2
      exit 2
      ;;
  esac
done

HOST_ID="$(uname -s)/$(uname -m)"
if [ "$HOST_ID" != "Linux/aarch64" ]; then
  printf 'SEED_B0_GATE NOT_RUN: requires Linux/aarch64; this host is %s\n' "$HOST_ID"
  exit 3
fi

if [ ! -r "$EXP" ]; then
  printf 'SEED_B0_GATE NOT_RUN: missing expected table at %s\n' "$EXP"
  exit 3
fi

want_arch=$(awk '$1=="arch"{print $2}' "$EXP")
[ -n "$want_arch" ] || want_arch=aarch64
if [ "$want_arch" != "aarch64" ]; then
  printf 'SEED_B0_GATE NOT_RUN: expected table arch is %s, require aarch64\n' "$want_arch"
  exit 3
fi

pin=$(awk '$1=="pin"{print $2}' "$EXP")
if [ -z "$pin" ]; then
  printf 'SEED_B0_GATE NOT_RUN: expected table %s names no pin\n' "$EXP"
  exit 3
fi

if ! command -v timeout >/dev/null 2>&1; then
  printf 'SEED_B0_GATE NOT_RUN: timeout utility is required\n'
  exit 3
fi

GATE_BASE=/tmp/seed-b0-gate
mkdir -p "$GATE_BASE" || { printf 'SEED_B0_GATE NOT_RUN: cannot create %s\n' "$GATE_BASE" >&2; exit 3; }
TMP=$(mktemp -d "$GATE_BASE/run.XXXXXX") || { printf 'SEED_B0_GATE NOT_RUN: mktemp failed\n' >&2; exit 3; }
cleanup() {
  rm -rf "$TMP"
  rmdir "$GATE_BASE" 2>/dev/null || true
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

B=$TMP/b
SEEN_RUNGS=$TMP/seen_rungs.txt
mkdir -p "$B"
: > "$SEEN_RUNGS"
fails=0

say() { printf '%s\n' "$*"; }
bad() { say "FAIL $*"; fails=$((fails + 1)); }
sha() { sha256sum "$1" | cut -d' ' -f1; }
sz()  { wc -c < "$1" | tr -d ' '; }
ms()  {
  _v=$(date +%s%3N 2>/dev/null)
  case $_v in
    ''|*[!0-9]*) echo $(( $(date +%s) * 1000 )) ;;
    *) echo "$_v" ;;
  esac
}

run_to() {
  timeout --kill-after=10s "${STEP_TIMEOUT}s" "$@"
}

# run_pipe OUTFILE INFILE CMD...
run_pipe() {
  _o=$1; _i=$2; shift 2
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

# run_ng_3pass COMPILER SRCFILE OUTBIN PREFIX
run_ng_3pass() {
  _comp=$1; _src=$2; _out=$3; _pfx=$4
  if ! [ -x "$_comp" ]; then
    bad "ng 3-pass missing compiler $(basename "$_comp")"
    return 1
  fi
  { printf '@ng front-ir\n'; cat "$_src"; } > "$_pfx.f.in"
  if ! run_to "$_comp" < "$_pfx.f.in" > "$_pfx.ir" 2> "$_pfx.f.err"; then
    _rc=$?
    bad "$(basename "$_comp") front-ir on $(basename "$_src") exited $_rc: $(head -c 200 "$_pfx.f.err")"
    return 1
  fi
  { printf '@ng opt\n'; cat "$_pfx.ir"; } > "$_pfx.o.in"
  if ! run_to "$_comp" < "$_pfx.o.in" > "$_pfx.opt.ir" 2> "$_pfx.o.err"; then
    _rc=$?
    bad "$(basename "$_comp") opt on $(basename "$_src") exited $_rc: $(head -c 200 "$_pfx.o.err")"
    return 1
  fi
  { printf '@ng a64\n'; cat "$_pfx.opt.ir"; } > "$_pfx.a.in"
  if ! run_to "$_comp" < "$_pfx.a.in" > "$_out" 2> "$_pfx.a.err"; then
    _rc=$?
    bad "$(basename "$_comp") a64 on $(basename "$_src") exited $_rc: $(head -c 200 "$_pfx.a.err")"
    rm -f "$_out"
    return 1
  fi
  chmod +x "$_out"
  return 0
}

# check_pin_quiet KIND NAME FILE
# Single source of truth for pin comparison (used by both check_pin and negative controls).
# Sets _qwant and _qgot; returns 0=match, 1=mismatch, 2=no reference value, 3=artifact missing.
check_pin_quiet() {
  _qk=$1; _qn=$2; _qf=$3
  _qwant=$(awk -v k="$_qk" -v n="$_qn" '$1==k && $2==n {print $3" "$4}' "$EXP")
  _qgot=
  [ -n "$_qwant" ] || return 2
  [ -f "$_qf" ] || return 3
  _qgot="$(sha "$_qf") $(sz "$_qf")"
  [ "$_qgot" = "$_qwant" ]
}

# check_pin KIND NAME FILE [MS]
check_pin() {
  _k=$1; _n=$2; _f=$3; _ms=${4:-}
  if [ "$_k" = "rung" ]; then
    printf '%s\n' "$_n" >> "$SEEN_RUNGS"
  fi
  _qwant=
  _qgot=
  check_pin_quiet "$_k" "$_n" "$_f"
  _crc=$?
  case $_crc in
    0) say "PASS $_k $_n $_qgot${_ms:+ ${_ms}ms}"; return 0 ;;
    2) bad "$_k $_n: no reference value in $EXP"; return 1 ;;
    3) bad "$_k $_n: artifact missing"; return 1 ;;
    *) bad "$_k $_n got $_qgot want $_qwant"; return 1 ;;
  esac
}

# expect_pin_mismatch KIND NAME FILE LABEL
# Requires check_pin_quiet to return 1 (genuine hash/size mismatch); flags 0/2/3 loudly.
expect_pin_mismatch() {
  check_pin_quiet "$1" "$2" "$3"
  _mrc=$?
  case $_mrc in
    1) return 0 ;;
    0) bad "$4 SURVIVED: matched $1 $2 pin"; return 1 ;;
    2) bad "$4 setup failed: no reference value for $1 $2"; return 1 ;;
    *) bad "$4 setup failed: artifact $3 missing"; return 1 ;;
  esac
}

need() {
  if [ -x "$1" ]; then
    return 0
  fi
  bad "$2: $(basename "$1") missing"
  return 1
}

# Validate expected table schema, pin format, uniqueness, and complete required inventory dynamically.
validate_expected() {
  if [ ! -r "$R/seed/ng/ng.units" ]; then
    echo "missing readable seed/ng/ng.units in $R"
    return 1
  fi
  awk '
    BEGIN {
      arch_n = 0; pin_n = 0; bad_n = 0; ng_u_n = 0
      req_i["seed/helix/rung0/loadB0.sh"] = 1
      req_i["seed/helix/rung0/seedB0.b0"] = 1
      req_i["seed/helix/rung1/hexB1.b0"] = 1
      req_i["seed/helix/rung1/hexB1.b1"] = 1
      req_i["seed/helix/rung2/omB2.b1"] = 1
      req_i["seed/omc/omc.om"] = 1
      req_i["seed/omc/uni/omc_compose.om"] = 1
      req_i["seed/omc/uni/omc-uni.units"] = 1
      req_i["seed/rung4/tests/r5b_fwd.om"] = 1
      req_i["seed/ng/ng.units"] = 1
      req_r["seedB0"] = 1
      req_r["hexB1_s0"] = 1
      req_r["hexB1"] = 1
      req_r["omB2"] = 1
      req_r["omc_s1_B"] = 1
      req_r["omc_boot_B"] = 1
      req_r["omc_compose_B"] = 1
      req_r["omc_uni_B.om"] = 1
      req_r["omc_uni_s1"] = 1
      req_r["omc_uni_s2"] = 1
      req_r["ng_units.src"] = 1
      req_r["ng_stage1_B"] = 1
      req_r["ng_B"] = 1
      req_r["ng_B2"] = 1
      req_r["A_fast_B"] = 1
      req_r["omc_boot_twist"] = 1
      req_r["omc_uni_twist"] = 1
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
  ' "$R/seed/ng/ng.units" "$EXP"
}

T0=$(ms)
say "omega strand-b seedB0 bootstrap gate"
say "date $(date -u +%FT%TZ)"
say "host $(uname -srm)"
say "repo_head $(git -C "$R" rev-parse HEAD 2>/dev/null || echo none)"
say "gate_sha256 $(sha "$SELF")"
say "expected_sha256 $(sha "$EXP")"
say "pin $pin"

val_err=$(validate_expected 2>&1)
if [ $? -ne 0 ]; then
  bad "expected table validation failed: $val_err"
  say "SEED_B0_GATE FAIL fails=$fails pin=$pin"
  exit 1
fi

LIVE_VER=""
LIVE_A64_PAIR=""
if [ -r "$R/si/release/CURRENT.tsv" ]; then
  LIVE_VER=$(awk -F'\t' '$1=="release_version"{print $2; exit}' "$R/si/release/CURRENT.tsv")
  _la_sha=$(awk -F'\t' '$1=="omc_a64_sha256"{print $2; exit}' "$R/si/release/CURRENT.tsv")
  _la_b=$(awk -F'\t' '$1=="omc_a64_bytes"{print $2; exit}' "$R/si/release/CURRENT.tsv")
  [ -n "$_la_sha" ] && [ -n "$_la_b" ] && LIVE_A64_PAIR="$_la_sha $_la_b"
fi
EXP_UNI_PAIR=$(awk '$1=="rung" && $2=="omc_uni_s2"{print $3" "$4; exit}' "$EXP")
EXP_OMC_PAIR=$(awk '$1=="input" && $2=="seed/omc/omc.om"{print $3" "$4; exit}' "$EXP")
LIVE_OMC_PAIR=""
if [ -r "$R/seed/omc/omc.om" ]; then
  LIVE_OMC_PAIR="$(sha "$R/seed/omc/omc.om") $(sz "$R/seed/omc/omc.om")"
fi
EXP_IS_LIVE=0
if [ -n "$LIVE_A64_PAIR" ] && [ "$EXP_UNI_PAIR" = "$LIVE_A64_PAIR" ] && [ "$EXP_OMC_PAIR" = "$LIVE_OMC_PAIR" ]; then
  EXP_IS_LIVE=1
fi

SRC="$R"
if [ "$EXP_IS_LIVE" -eq 0 ] && [ -e "$R/.git" ] && command -v git >/dev/null 2>&1 \
   && git -C "$R" cat-file -e "${pin}^{commit}" 2>/dev/null; then
  SRC="$TMP/pin_src"
  mkdir -p "$SRC"
  _plist="$TMP/pin_paths.txt"
  _units="$TMP/pin_units.txt"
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
  git -C "$R" archive "$pin" -- "$@" > "$TMP/pin.tar" || { bad "git archive $pin failed"; exit 1; }
  tar -xf "$TMP/pin.tar" -C "$SRC" || { bad "tar extract $pin failed"; exit 1; }
  rm -f "$TMP/pin.tar"
fi

say "=== [1/4] INPUT PIN & GIT OBJECT VERIFICATION ==="
check_git_pin=0
if [ -e "$R/.git" ] && command -v git >/dev/null 2>&1; then
  is_shallow=$(git -C "$R" rev-parse --is-shallow-repository 2>/dev/null || echo true)
  if git -C "$R" cat-file -e "${pin}^{commit}" 2>/dev/null; then
    check_git_pin=1
  elif [ "$is_shallow" = "false" ]; then
    bad "pin commit $pin missing in non-shallow git repository $R"
  else
    say "NOTE pin $pin absent in shallow clone; verifying working tree inputs directly"
  fi
fi

input_count=0
git_blob_ok=0
for f in $(awk '$1=="input"{print $2}' "$EXP"); do
  check_pin input "$f" "$SRC/$f"
  if [ "$check_git_pin" -eq 1 ]; then
    _want_git=$(awk -v p="$f" '$1=="input" && $2==p {print $3" "$4; exit}' "$EXP")
    if git -C "$R" cat-file -e "${pin}:${f}" 2>/dev/null; then
      _gsha=$(git -C "$R" show "${pin}:${f}" | sha256sum | cut -d' ' -f1)
      _gsz=$(git -C "$R" show "${pin}:${f}" | wc -c | tr -d ' ')
      if [ "$_gsha $_gsz" = "$_want_git" ]; then
        git_blob_ok=$((git_blob_ok + 1))
      else
        bad "git pin $pin:$f got $_gsha $_gsz want $_want_git"
      fi
    else
      bad "git pin $pin missing blob $f"
    fi
  fi
  input_count=$((input_count + 1))
done
if [ "$check_git_pin" -eq 1 ] && [ "$git_blob_ok" -eq "$input_count" ]; then
  say "PASS git pin $pin verified ($git_blob_ok/$input_count pinned input blobs bit-exact)"
fi
if [ "$input_count" -lt 25 ]; then
  bad "expected table lists too few input entries: $input_count (want >= 25)"
fi

say "=== [2/4] STRAND B DIRECT LADDER (seedB0 -> hexB1 -> omB2 -> omc_boot_B -> Unified Rung-6) ==="
# Rung B0: 396 B W^X seedB0 from seedB0.b0 via POSIX sh loadB0.sh
t=$(ms)
if run_to sh "$R/seed/helix/rung0/loadB0.sh" "$R/seed/helix/rung0/seedB0.b0" "$B/seedB0" 2> "$B/loadB0.err"; then
  chmod +x "$B/seedB0"
else
  bad "loadB0.sh failed: $(head -c 200 "$B/loadB0.err")"
  rm -f "$B/seedB0"
fi
check_pin rung seedB0 "$B/seedB0" $(( $(ms) - t ))
if need "$B/seedB0" seedB0.checks; then
  pflags=$(od -An -tx1 -j68 -N4 "$B/seedB0" | tr -s ' \n' ' ' | sed 's/^ //;s/ $//')
  if [ "$pflags" = "05 00 00 00" ]; then
    say "PASS seedB0 W^X p_flags=0x05 (PF_R|PF_X)"
  else
    bad "seedB0 W^X p_flags got '$pflags' want '05 00 00 00'"
  fi
  if [ -f "$R/seed/helix/rung0/seedB0.bin" ]; then
    cmp -s "$B/seedB0" "$R/seed/helix/rung0/seedB0.bin" \
      && say "PASS seedB0 matches committed seed/helix/rung0/seedB0.bin" \
      || bad "seedB0 differs from committed seed/helix/rung0/seedB0.bin"
  fi
  if run_pipe "$B/seedB0.self" "$R/seed/helix/rung0/seedB0.b0" "$B/seedB0"; then
    cmp -s "$B/seedB0" "$B/seedB0.self" \
      && say "PASS seedB0 rebuilds itself identically" \
      || bad "seedB0 self-rebuild mismatch"
  fi
  printf 'ZZ\n' | run_to "$B/seedB0" >/dev/null 2>&1; rc_bad=$?
  printf 'a\n'  | run_to "$B/seedB0" >/dev/null 2>&1; rc_odd=$?
  if [ "$rc_bad" -eq 5 ] && [ "$rc_odd" -eq 6 ]; then
    say "PASS seedB0 error controls (bad-char rc=5, odd-nibble rc=6)"
  else
    bad "seedB0 error controls got bad=$rc_bad odd=$rc_odd want 5 6"
  fi
fi

# Rung B1: hexB1_s0 -> hexB1 self-hosting fixpoint
t=$(ms)
need "$B/seedB0" hexB1_s0 && run_pipe "$B/hexB1_s0" "$R/seed/helix/rung1/hexB1.b0" "$B/seedB0"
check_pin rung hexB1_s0 "$B/hexB1_s0" $(( $(ms) - t ))

t=$(ms)
need "$B/hexB1_s0" hexB1 && run_pipe "$B/hexB1" "$R/seed/helix/rung1/hexB1.b1" "$B/hexB1_s0"
check_pin rung hexB1 "$B/hexB1" $(( $(ms) - t ))
if [ -f "$B/hexB1_s0" ] && [ -f "$B/hexB1" ]; then
  cmp -s "$B/hexB1_s0" "$B/hexB1" \
    && say "PASS hexB1 self-host fixpoint (hexB1_s0 == hexB1)" \
    || bad "hexB1 self-host fixpoint mismatch"
fi

# Rung B2: omB2 stack-machine compiler
t=$(ms)
need "$B/hexB1" omB2 && run_pipe "$B/omB2" "$R/seed/helix/rung2/omB2.b1" "$B/hexB1"
check_pin rung omB2 "$B/omB2" $(( $(ms) - t ))

# Rung 5 Stage 1 & Stage 2: omB2 -> omc_s1_B -> omc_boot_B
t=$(ms)
need "$B/omB2" omc_s1_B && run_pipe "$B/omc_s1_B" "$SRC/seed/omc/omc.om" "$B/omB2"
check_pin rung omc_s1_B "$B/omc_s1_B" $(( $(ms) - t ))

t=$(ms)
need "$B/omc_s1_B" omc_boot_B && run_pipe "$B/omc_boot_B" "$SRC/seed/omc/omc.om" "$B/omc_s1_B"
check_pin rung omc_boot_B "$B/omc_boot_B" $(( $(ms) - t ))

if [ -f "$B/omc_s1_B" ] && [ -f "$B/omc_boot_B" ]; then
  if [ "$(sha "$B/omc_s1_B")" != "$(sha "$B/omc_boot_B")" ]; then
    say "PASS Wheeler DDC distinct stage1 (omc_s1_B != omc_boot_B)"
  else
    bad "omc_s1_B must be a distinct stack-machine ELF from omc_boot_B"
  fi
fi

if need "$B/omc_boot_B" omc_boot_B.self; then
  t=$(ms)
  if run_pipe "$B/omc_boot_B.self" "$SRC/seed/omc/omc.om" "$B/omc_boot_B"; then
    cmp -s "$B/omc_boot_B" "$B/omc_boot_B.self" \
      && say "PASS omc_boot_B self-rebuild fixpoint $(( $(ms) - t ))ms" \
      || bad "omc_boot_B self-rebuild mismatch"
  fi
  if run_pipe "$B/fwd_boot" "$SRC/seed/rung4/tests/r5b_fwd.om" "$B/omc_boot_B"; then
    run_to "$B/fwd_boot" >/dev/null 2>&1; rc_fwd=$?
    [ "$rc_fwd" -eq 7 ] \
      && say "PASS omc_boot_B compiles r5b_fwd.om and it exits 7" \
      || bad "omc_boot_B r5b_fwd.om exited $rc_fwd want 7"
  fi
fi

# Unified Rung-6: omc_compose_B -> omc_uni_B.om -> omc_uni_s1 -> omc_uni_s2 == omc_uni_s3 == seed/out/omc
t=$(ms)
need "$B/omc_boot_B" omc_compose_B && run_pipe "$B/omc_compose_B" "$SRC/seed/omc/uni/omc_compose.om" "$B/omc_boot_B"
check_pin rung omc_compose_B "$B/omc_compose_B" $(( $(ms) - t ))

t=$(ms)
if need "$B/omc_compose_B" omc_uni_B.om; then
  if (cd "$SRC" && run_to "$B/omc_compose_B" --manifest seed/omc/uni/omc-uni.units --target a64linux > "$B/omc_uni_B.om" 2> "$B/omc_compose_B.run.err"); then
    :
  else
    bad "omc_compose_B failed: $(head -c 200 "$B/omc_compose_B.run.err")"
    rm -f "$B/omc_uni_B.om"
  fi
fi
check_pin rung omc_uni_B.om "$B/omc_uni_B.om" $(( $(ms) - t ))

t=$(ms)
if need "$B/omc_boot_B" omc_uni_s1 && [ -f "$B/omc_uni_B.om" ]; then
  run_pipe "$B/omc_uni_s1" "$B/omc_uni_B.om" "$B/omc_boot_B"
fi
check_pin rung omc_uni_s1 "$B/omc_uni_s1" $(( $(ms) - t ))

t=$(ms)
if need "$B/omc_uni_s1" omc_uni_s2 && [ -f "$B/omc_uni_B.om" ]; then
  run_pipe "$B/omc_uni_s2" "$B/omc_uni_B.om" "$B/omc_uni_s1"
fi
check_pin rung omc_uni_s2 "$B/omc_uni_s2" $(( $(ms) - t ))

if [ -f "$B/omc_uni_s1" ] && [ -f "$B/omc_uni_s2" ]; then
  cmp -s "$B/omc_uni_s1" "$B/omc_uni_s2" \
    && say "PASS Unified Rung-6 stage1 == stage2" \
    || bad "Unified Rung-6 stage1 != stage2"
fi

if need "$B/omc_uni_s2" omc_uni_s3 && [ -f "$B/omc_uni_B.om" ]; then
  t=$(ms)
  if run_pipe "$B/omc_uni_s3" "$B/omc_uni_B.om" "$B/omc_uni_s2"; then
    cmp -s "$B/omc_uni_s2" "$B/omc_uni_s3" \
      && say "PASS Unified Rung-6 stage2 == stage3 self-host fixpoint $(( $(ms) - t ))ms" \
      || bad "Unified Rung-6 stage2 != stage3"
  fi
  if [ "$EXP_IS_LIVE" -eq 1 ]; then
    if [ -f "$R/seed/out/omc" ]; then
      cmp -s "$B/omc_uni_s2" "$R/seed/out/omc" \
        && say "PASS omc_uni_s2 matches committed seed/out/omc bit-for-bit" \
        || bad "omc_uni_s2 differs from committed seed/out/omc"
    fi
    if [ -r "$R/seed/out/omc.sha256" ]; then
      want_out_sha=$(awk '{print $1; exit}' "$R/seed/out/omc.sha256")
      got_out_sha=$(sha "$B/omc_uni_s2")
      [ "$got_out_sha" = "$want_out_sha" ] \
        && say "PASS omc_uni_s2 matches seed/out/omc.sha256" \
        || bad "omc_uni_s2 sha $got_out_sha != seed/out/omc.sha256 $want_out_sha"
    fi
  else
    say "PASS omc_uni_s2 matches historical pin $pin (live CURRENT.tsv is v${LIVE_VER:-unknown})"
  fi
  if run_pipe "$B/fwd_uni" "$SRC/seed/rung4/tests/r5b_fwd.om" "$B/omc_uni_s2"; then
    run_to "$B/fwd_uni" >/dev/null 2>&1; rc_ufwd=$?
    [ "$rc_ufwd" -eq 7 ] \
      && say "PASS omc_uni_s2 compiles r5b_fwd.om and it exits 7" \
      || bad "omc_uni_s2 r5b_fwd.om exited $rc_ufwd want 7"
  fi
fi

say "=== [3/4] DOUBLE HELIX TWIST (15-file seed/ng/ng.units from 396 B seedB0) ==="
t=$(ms)
: > "$B/ng_units.src"
ng_ok=1
for u in $(awk '{print $2}' "$SRC/seed/ng/ng.units"); do
  if [ -r "$SRC/$u" ]; then
    cat "$SRC/$u" >> "$B/ng_units.src"
  else
    bad "missing ng unit $u"
    ng_ok=0
  fi
done
[ "$ng_ok" -eq 1 ] || rm -f "$B/ng_units.src"
check_pin rung ng_units.src "$B/ng_units.src" $(( $(ms) - t ))

t=$(ms)
if need "$B/omB2" ng_stage1_B && [ -f "$B/ng_units.src" ]; then
  run_pipe "$B/ng_stage1_B" "$B/ng_units.src" "$B/omB2"
fi
check_pin rung ng_stage1_B "$B/ng_stage1_B" $(( $(ms) - t ))

t=$(ms)
if need "$B/ng_stage1_B" ng_B && [ -f "$B/ng_units.src" ]; then
  run_ng_3pass "$B/ng_stage1_B" "$B/ng_units.src" "$B/ng_B" "$B/ngB"
fi
check_pin rung ng_B "$B/ng_B" $(( $(ms) - t ))

t=$(ms)
if need "$B/ng_B" ng_B2 && [ -f "$B/ng_units.src" ]; then
  run_ng_3pass "$B/ng_B" "$B/ng_units.src" "$B/ng_B2" "$B/ngB2"
fi
check_pin rung ng_B2 "$B/ng_B2" $(( $(ms) - t ))
if [ -f "$B/ng_B" ] && [ -f "$B/ng_B2" ]; then
  cmp -s "$B/ng_B" "$B/ng_B2" \
    && say "PASS ng_B self-hosting fixpoint (ng_B == ng_B2)" \
    || bad "ng_B self-hosting fixpoint mismatch"
fi

# Cross-check: omc_boot_B builds ng -> self-hosts to identical ng_B
t=$(ms)
if need "$B/omc_boot_B" ng_A_cross && [ -f "$B/ng_units.src" ] && [ -f "$B/ng_B" ]; then
  if run_pipe "$B/ng_from_boot" "$B/ng_units.src" "$B/omc_boot_B"; then
    if run_ng_3pass "$B/ng_from_boot" "$B/ng_units.src" "$B/ng_A2" "$B/ngA2"; then
      cmp -s "$B/ng_B" "$B/ng_A2" \
        && say "PASS ng cross-check (seedB0-born ng_B == omc_boot_B-born ng_A2) $(( $(ms) - t ))ms" \
        || bad "ng cross-check mismatch: ng_B != ng_A2"
    fi
  fi
fi

# Twist: ng_B compiles omc.om -> A_fast_B -> omc_boot_twist and omc_uni_twist
t=$(ms)
if need "$B/ng_B" A_fast_B; then
  run_ng_3pass "$B/ng_B" "$SRC/seed/omc/omc.om" "$B/A_fast_B" "$B/afast"
fi
check_pin rung A_fast_B "$B/A_fast_B" $(( $(ms) - t ))

t=$(ms)
need "$B/A_fast_B" omc_boot_twist && run_pipe "$B/omc_boot_twist" "$SRC/seed/omc/omc.om" "$B/A_fast_B"
check_pin rung omc_boot_twist "$B/omc_boot_twist" $(( $(ms) - t ))
if [ -f "$B/omc_boot_twist" ] && [ -f "$B/omc_boot_B" ]; then
  cmp -s "$B/omc_boot_twist" "$B/omc_boot_B" \
    && say "PASS Double Helix Twist omc_boot_twist == omc_boot_B" \
    || bad "Double Helix Twist omc_boot_twist != omc_boot_B"
fi

t=$(ms)
if need "$B/A_fast_B" omc_uni_twist && [ -f "$B/omc_uni_B.om" ]; then
  run_pipe "$B/omc_uni_twist" "$B/omc_uni_B.om" "$B/A_fast_B"
fi
check_pin rung omc_uni_twist "$B/omc_uni_twist" $(( $(ms) - t ))
if [ -f "$B/omc_uni_twist" ] && [ -f "$B/omc_uni_s2" ]; then
  cmp -s "$B/omc_uni_twist" "$B/omc_uni_s2" \
    && say "PASS Double Helix Twist omc_uni_twist == omc_uni_s2" \
    || bad "Double Helix Twist omc_uni_twist != omc_uni_s2"
fi
if [ "$EXP_IS_LIVE" -eq 1 ] && [ -f "$B/omc_uni_twist" ] && [ -f "$R/seed/out/omc" ]; then
  cmp -s "$B/omc_uni_twist" "$R/seed/out/omc" \
    && say "PASS Double Helix Twist omc_uni_twist == seed/out/omc" \
    || bad "Double Helix Twist omc_uni_twist != seed/out/omc"
fi

# Verify every rung row in expected table was checked
for rn in $(awk '$1=="rung"{print $2}' "$EXP"); do
  if ! grep -qx "$rn" "$SEEN_RUNGS"; then
    bad "unchecked rung pin in $EXP: $rn"
  fi
done

if [ "$RUN_NEG" -eq 1 ]; then
  say "=== [4/4] BUILT-IN NEGATIVE CONTROLS (all 3 must fail/diverge and be caught) ==="

  # Negative Control (a): 1-byte tampered seedB0.b0 (identical 6,733 B source & 396 B binary size)
  NEGA=$TMP/neg_a
  mkdir -p "$NEGA"
  if ! awk '
    /^a0 00 80 d2  ; \[41\] movz x0, #5/ && !done {
      sub(/^a0 00 80 d2/, "c0 00 80 d2")
      done=1
    }
    { print }
    END { if (!done) exit 1 }
  ' "$R/seed/helix/rung0/seedB0.b0" > "$NEGA/seedB0.b0"; then
    bad "NEG-A setup failed: could not tamper seedB0.b0"
  elif cmp -s "$R/seed/helix/rung0/seedB0.b0" "$NEGA/seedB0.b0"; then
    bad "NEG-A setup failed: tampered seedB0.b0 identical to original"
  elif ! expect_pin_mismatch input seed/helix/rung0/seedB0.b0 "$NEGA/seedB0.b0" "NEG-A"; then
    :
  elif ! run_to sh "$R/seed/helix/rung0/loadB0.sh" "$NEGA/seedB0.b0" "$NEGA/seedB0" 2> "$NEGA/load.err"; then
    bad "NEG-A setup failed: loadB0.sh failed on 1-byte tampered seedB0.b0"
  elif [ "$(sz "$NEGA/seedB0")" != "396" ]; then
    bad "NEG-A setup failed: tampered seedB0 size $(sz "$NEGA/seedB0") != 396"
  elif ! expect_pin_mismatch rung seedB0 "$NEGA/seedB0" "NEG-A"; then
    :
  else
    say "PASS NEG-A (1-byte tampered seedB0.b0): CAUGHT input+rung mismatch (size=396B sha=$(sha "$NEGA/seedB0"))"
  fi

  # Negative Control (b): poisoned omB2 NOP mutant (1-instruction AArch64 NOP in omB2.b1 + codegen NOP divergence)
  NEGB=$TMP/neg_b
  mkdir -p "$NEGB"
  if ! need "$B/hexB1" neg_b_hexB1 || ! need "$B/omB2" neg_b_omB2; then
    bad "NEG-B skipped due to missing prerequisite"
  else
    # (b1) 1-instruction NOP patch inside omB2.b1 (:emit_push0 mov x29,sp -> NOP d503201f), exact same 16,704 B ELF
    if ! awk '
      /^:emit_push0$/ { in_ep=1 }
      in_ep && /^=910003fd  ; mov x29, sp$/ && !done {
        print "=d503201f  ; nop_mutant"
        done=1
        next
      }
      { print }
      END { if (!done) exit 1 }
    ' "$R/seed/helix/rung2/omB2.b1" > "$NEGB/omB2_nop.b1"; then
      bad "NEG-B1 setup failed: could not patch omB2.b1"
    elif cmp -s "$R/seed/helix/rung2/omB2.b1" "$NEGB/omB2_nop.b1"; then
      bad "NEG-B1 setup failed: omB2_nop.b1 identical to original"
    elif ! expect_pin_mismatch input seed/helix/rung2/omB2.b1 "$NEGB/omB2_nop.b1" "NEG-B1"; then
      :
    elif ! run_to "$B/hexB1" < "$NEGB/omB2_nop.b1" > "$NEGB/omB2_nop" 2> "$NEGB/hexB1.err"; then
      bad "NEG-B1 setup failed: hexB1 failed to assemble omB2_nop.b1"
    else
      chmod +x "$NEGB/omB2_nop"
      want_omb2_sz=$(sz "$B/omB2")
      got_nop_sz=$(sz "$NEGB/omB2_nop")
      if [ "$got_nop_sz" != "$want_omb2_sz" ]; then
        bad "NEG-B1 setup failed: omB2_nop size $got_nop_sz != $want_omb2_sz"
      elif ! run_to "$NEGB/omB2_nop" < "$R/seed/rung4/tests/r5b_fwd.om" > "$NEGB/fwd_nop" 2> "$NEGB/fwd_nop.err"; then
        bad "NEG-B1 setup failed: runnable omB2_nop failed on r5b_fwd.om"
      elif ! expect_pin_mismatch rung omB2 "$NEGB/omB2_nop" "NEG-B1"; then
        :
      else
        chmod +x "$NEGB/fwd_nop"
        run_to "$NEGB/fwd_nop" >/dev/null 2>&1; rc_nop_fwd=$?
        if [ "$rc_nop_fwd" -ne 7 ]; then
          bad "NEG-B1 setup failed: omB2_nop compiled r5b_fwd exited $rc_nop_fwd want 7"
        else
          say "PASS NEG-B1 (poisoned runnable omB2 1-instruction NOP mutant): CAUGHT rung mismatch (size=${got_nop_sz}B sha=$(sha "$NEGB/omB2_nop"))"
        fi
      fi
    fi

    # (b2) 1-instruction NOP codegen backdoor compiled via omB2 -> must diverge at omc_s1_B and omc_boot_B
    if ! awk '
      /^emit or mop r$/ && !done {
        print "emit 3573751839"
        done=1
      }
      { print }
      END { if (!done) exit 1 }
    ' "$R/seed/omc/omc.om" > "$NEGB/omc_poison.om"; then
      bad "NEG-B2 setup failed: could not inject NOP in omc.om"
    elif ! run_to "$B/omB2" < "$NEGB/omc_poison.om" > "$NEGB/omc_s1_poison" 2> "$NEGB/s1.err"; then
      bad "NEG-B2 setup failed: omB2 failed on omc_poison.om"
    else
      chmod +x "$NEGB/omc_s1_poison"
      if ! run_to "$NEGB/omc_s1_poison" < "$R/seed/omc/omc.om" > "$NEGB/omc_boot_poison" 2> "$NEGB/s2.err"; then
        bad "NEG-B2 setup failed: omc_s1_poison failed on omc.om"
      elif ! expect_pin_mismatch rung omc_s1_B "$NEGB/omc_s1_poison" "NEG-B2"; then
        :
      elif ! expect_pin_mismatch rung omc_boot_B "$NEGB/omc_boot_poison" "NEG-B2"; then
        :
      else
        say "PASS NEG-B2 (omB2 NOP codegen divergence): CAUGHT stage1+stage2 mismatch (boot_sha=$(sha "$NEGB/omc_boot_poison"))"
      fi
    fi
  fi

  # Negative Control (c): 1-hex-char tampered expected-b0-v2.0.0.txt (black-box re-invocation must exit 1)
  NEGC=$TMP/neg_c
  mkdir -p "$NEGC"
  if ! awk '
    $1=="rung" && $2=="omc_uni_s2" && !done {
      c = substr($3, 1, 1)
      rep = (c == "0") ? "1" : "0"
      $3 = rep substr($3, 2)
      done=1
    }
    { print }
    END { if (!done) exit 1 }
  ' "$EXP" > "$NEGC/expected-tampered.txt"; then
    bad "NEG-C setup failed: could not tamper expected table"
  elif cmp -s "$EXP" "$NEGC/expected-tampered.txt"; then
    bad "NEG-C setup failed: tampered expected table identical to original"
  else
    run_to sh "$SELF" --no-negatives --expect "$NEGC/expected-tampered.txt" > "$NEGC/out.log" 2>&1
    rc_c=$?
    if [ "$rc_c" -eq 1 ] && grep -q '^FAIL rung omc_uni_s2 ' "$NEGC/out.log"; then
      say "PASS NEG-C (tampered expected-b0-v2.0.0.txt): CAUGHT black-box exit=1 on rung omc_uni_s2"
    else
      bad "NEG-C SURVIVED or wrong failure (rc=$rc_c): $(tail -n 5 "$NEGC/out.log")"
    fi
  fi

  # Negative Control (d): dropped required input row in expected-b0-v2.0.0.txt must be caught fail-closed
  NEGD=$TMP/neg_d
  mkdir -p "$NEGD"
  grep -v '^input seed/helix/rung2/omB2\.b1 ' "$EXP" > "$NEGD/expected-dropped.txt"
  _dcmp=0
  cmp -s "$EXP" "$NEGD/expected-dropped.txt" || _dcmp=$?
  if [ "$_dcmp" -ne 1 ]; then
    bad "NEG-D setup failed: dropped-input table did not differ (cmp_rc=$_dcmp)"
  else
    run_to sh "$SELF" --no-negatives --expect "$NEGD/expected-dropped.txt" > "$NEGD/out.log" 2>&1
    rc_d=$?
    if [ "$rc_d" -eq 1 ] && grep -q 'missing required input seed/helix/rung2/omB2\.b1' "$NEGD/out.log"; then
      say "PASS NEG-D (dropped required input row in expected-b0-v2.0.0.txt): CAUGHT exit=1"
    else
      bad "NEG-D SURVIVED or wrong failure (rc=$rc_d): $(tail -n 5 "$NEGD/out.log")"
    fi
  fi
else
  say "=== [4/4] NEGATIVE CONTROLS SKIPPED (--no-negatives) ==="
fi

say "chain_ms $(( $(ms) - T0 ))"
if [ "$fails" -eq 0 ]; then
  say "SEED_B0_GATE PASS pin=$pin seedB0=$(sha "$B/seedB0") omc_boot=$(sha "$B/omc_boot_B") omc_uni=$(sha "$B/omc_uni_s2") ng_B=$(sha "$B/ng_B") negatives=$RUN_NEG"
  exit 0
fi
say "SEED_B0_GATE FAIL fails=$fails pin=$pin"
exit 1
