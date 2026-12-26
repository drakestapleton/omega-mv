#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# run.sh -- the seed-chain bootstrap challenge (seed/challenge/CHALLENGE.md).
# Rebuilds omc from the 408-byte seed0 (seed0 -> hex1 -> asm2 -> om4 -> omc -> omc -> omc) out of the
# sources committed at the pin named in expected.txt, and checks every input and every rung against the
# published sha256 and byte size there. Nothing in the working tree is written except the output dir.
#
#   sh seed/challenge/run.sh                 # standalone Linux/x86_64 defaults to the packaged tree
#   sh seed/challenge/run.sh                 # from the repo root of a full clone (needs the pin commit)
#   sh seed/challenge/run.sh --tree DIR      # check an already extracted tree instead (negative controls)
#   options: --expect FILE (default seed/challenge/expected.txt, version 2; expected-v1.txt is version 1), --out DIR (default build/seed/challenge)
#
# Exit 0 = CHALLENGE PASS, 1 = CHALLENGE FAIL, 2 = usage, 3 = NOT_RUN (not AArch64 Linux, or pin missing).
# The hash log is <out>/challenge.log.
#
# Host glue by design, like load0.sh and omega-from-seed.sh: it only runs the seed programs and compares
# with coreutils sha256sum, an outside oracle. It has no .om successor on purpose: a checker compiled by
# the chain it checks would be circular. The bytes of every rung are written by seed programs, not by C.
set -u
R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
R_REAL=$(CDPATH= cd -- "$R" && pwd -P)
EXP=
TREE=
OUT=$R/build/seed/challenge
while [ $# -gt 0 ]; do
  case $1 in
    --expect) [ $# -ge 2 ] || exit 2; EXP=$2; shift 2 ;;
    --tree)   [ $# -ge 2 ] || exit 2; TREE=$2; shift 2 ;;
    --out)    [ $# -ge 2 ] || exit 2; OUT=$2; shift 2 ;;
    *) echo "usage: run.sh [--expect FILE] [--tree DIR] [--out DIR]" >&2; exit 2 ;;
  esac
done

check_safe_out_canon() {
  _c=$1
  _raw=$2
  [ -n "$_c" ] && [ "$_c" != "/" ] || { echo "CHALLENGE NOT_RUN: unsafe --out path: $_raw" >&2; return 2; }
  [ "$_c" != "$R_REAL" ] || { echo "CHALLENGE NOT_RUN: --out cannot be repository root: $_raw" >&2; return 2; }
  case "$R_REAL" in
    "$_c"/*) echo "CHALLENGE NOT_RUN: --out cannot be an ancestor of repository root: $_raw" >&2; return 2 ;;
  esac
  if [ -e "$_c/.git" ] || [ -L "$_c/.git" ]; then
    echo "CHALLENGE NOT_RUN: --out cannot be a git repository root: $_raw" >&2
    return 2
  fi
  case "$_c" in
    "$R_REAL/.git"|"$R_REAL/.git"/*|"$R_REAL/seed"|"$R_REAL/seed"/*|"$R_REAL/si"|"$R_REAL/si"/*)
      echo "CHALLENGE NOT_RUN: --out cannot point into repository sources: $_raw" >&2
      return 2
      ;;
  esac
  return 0
}

validate_out_path() {
  _raw=$1
  [ -n "$_raw" ] || { echo "CHALLENGE NOT_RUN: --out cannot be empty" >&2; return 2; }
  case "$_raw" in
    /*) _p=$_raw ;;
    *)  _p="$PWD/$_raw" ;;
  esac
  _trim=$_p
  while [ "$_trim" != "/" ]; do
    case "$_trim" in
      */) _trim=${_trim%/} ;;
      *)  break ;;
    esac
  done
  [ "$_trim" != "/" ] || { echo "CHALLENGE NOT_RUN: unsafe --out path: $_raw" >&2; return 2; }
  if [ -e "$_trim" ] || [ -L "$_trim" ]; then
    [ -d "$_trim" ] || { echo "CHALLENGE NOT_RUN: --out exists and is not a directory: $_raw" >&2; return 2; }
  fi
  _anc=$_trim
  _tail=""
  while [ ! -e "$_anc" ]; do
    _base=${_anc##*/}
    _parent=${_anc%/*}
    [ -n "$_parent" ] || _parent="/"
    if [ -n "$_tail" ]; then
      _tail="$_base/$_tail"
    else
      _tail="$_base"
    fi
    [ "$_parent" != "$_anc" ] || break
    _anc=$_parent
  done
  case "/$_tail/" in
    */../*) echo "CHALLENGE NOT_RUN: unsafe --out path: $_raw" >&2; return 2 ;;
  esac
  [ -d "$_anc" ] || { echo "CHALLENGE NOT_RUN: --out ancestor is not a directory: $_raw" >&2; return 2; }
  _anc_real=$(CDPATH= cd -- "$_anc" 2>/dev/null && pwd -P) || { echo "CHALLENGE NOT_RUN: cannot resolve --out: $_raw" >&2; return 2; }
  if [ -n "$_tail" ]; then
    if [ "$_anc_real" = "/" ]; then
      _canon="/$_tail"
    else
      _canon="$_anc_real/$_tail"
    fi
  else
    _canon="$_anc_real"
  fi
  check_safe_out_canon "$_canon" "$_raw"
}

validate_out_path "$OUT" || exit 2

HOST_ID="$(uname -s)/$(uname -m)"
if [ -z "$EXP" ]; then
  case "$HOST_ID" in
    Linux/aarch64)
      if [ -r "$R/seed/challenge/expected-a64-v2.0.0.txt" ]; then
        EXP=$R/seed/challenge/expected-a64-v2.0.0.txt
      else
        EXP=$R/seed/challenge/expected.txt
      fi
      ;;
    Linux/x86_64)
      current="$R/si/release/CURRENT.tsv"
      if [ -f "$R/seed/build-hosts.sh" ] || { [ -r "$current" ] && grep -Eq '^(release_layout|expected_x86_sha256)[[:space:]]' "$current"; }; then
        [ -f "$R/seed/build-hosts.sh" ] || { echo "CHALLENGE FAIL missing seed/build-hosts.sh"; exit 1; }
        # A standalone source archive has the released tree but no Git history.
        [ -r "$current" ] || { echo "CHALLENGE FAIL missing si/release/CURRENT.tsv"; exit 1; }
        ver=$(awk -F '\t' '$1=="release_version"{print $2}' "$current")
        case "$ver" in ''|*[!0-9.]*) echo "CHALLENGE FAIL invalid standalone release_version"; exit 1 ;; esac
        printf '%s\n' "$ver" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' \
          || { echo "CHALLENGE FAIL invalid standalone release_version"; exit 1; }
        EXP="$R/seed/challenge/expected-x86_64-v$ver.txt"
        [ -f "$EXP" ] || { echo "CHALLENGE FAIL missing standalone x86 table"; exit 1; }
        table_sha=$(sha256sum "$EXP" | awk '{print $1}')
        rung=$(awk '$1=="rung" && $2=="omc_uni" {print $3 " " $4}' "$EXP")
        awk -F '\t' -v digest="$table_sha" -v rung="$rung" '
          $1 ~ /^(release_layout|release_version|expected_x86_sha256|omc_x86_sha256|omc_x86_bytes)$/ {
            if (NF != 2 || seen[$1]++) bad=1
            pin[$1]=$2
          }
          END {
            if (bad || pin["release_layout"]!="standalone" || !length(digest) ||
                pin["expected_x86_sha256"]!=digest || !length(rung) ||
                (pin["omc_x86_sha256"] " " pin["omc_x86_bytes"])!=rung) exit 1
          }' "$current" \
          || { echo "CHALLENGE FAIL missing or mismatched standalone x86 pins"; exit 1; }
        [ -n "$TREE" ] || TREE=$R
      elif [ -r "$R/seed/challenge/expected-x86_64-v2.0.0.txt" ]; then
        EXP=$R/seed/challenge/expected-x86_64-v2.0.0.txt
      else
        EXP=$R/seed/challenge/expected-x86_64-guard16.txt
      fi
      ;;
    *) echo "CHALLENGE NOT_RUN: supported hosts are Linux/aarch64 and Linux/x86_64; this host is $HOST_ID"; exit 3 ;;
  esac
fi

[ -r "$EXP" ] || { echo "CHALLENGE NOT_RUN: no expected table at $EXP"; exit 3; }
want_arch=$(awk '$1=="arch"{print $2}' "$EXP")
[ -n "$want_arch" ] || want_arch=aarch64
case "$want_arch" in
  aarch64|x86_64) ;;
  *) echo "CHALLENGE NOT_RUN: unsupported arch '$want_arch' in $EXP"; exit 3 ;;
esac
if [ "$HOST_ID" != "Linux/$want_arch" ]; then
  echo "CHALLENGE NOT_RUN: the seed programs in $EXP are Linux/$want_arch ELF files; this host is $HOST_ID"
  exit 3
fi
pin=$(awk '$1=="pin"{print $2}' "$EXP")
[ -n "$pin" ] || { echo "CHALLENGE NOT_RUN: expected table names no pin"; exit 3; }

mkdir -p "$OUT" || exit 3
OUT_ORIG=$OUT
OUT=$(CDPATH= cd -- "$OUT" && pwd -P) || exit 3
check_safe_out_canon "$OUT" "$OUT_ORIG" || exit 2
if [ -e "$OUT/b" ] || [ -L "$OUT/b" ]; then
  if [ ! -d "$OUT/b" ] || [ -L "$OUT/b" ]; then
    echo "CHALLENGE NOT_RUN: $OUT/b exists and is not a regular directory" >&2
    exit 2
  fi
  if [ -L "$OUT/b/.omega-challenge-owned" ]; then
    echo "CHALLENGE NOT_RUN: refusing symlink ownership marker $OUT/b/.omega-challenge-owned" >&2
    exit 2
  fi
  if [ ! -f "$OUT/b/.omega-challenge-owned" ]; then
    if find "$OUT/b" -mindepth 1 -maxdepth 1 2>/dev/null | grep -q .; then
      echo "CHALLENGE NOT_RUN: refusing to overwrite pre-existing non-challenge directory $OUT/b" >&2
      exit 2
    fi
  fi
fi
if [ -L "$OUT/challenge.log" ] || { [ -e "$OUT/challenge.log" ] && [ ! -f "$OUT/challenge.log" ]; }; then
  echo "CHALLENGE NOT_RUN: refusing non-regular $OUT/challenge.log" >&2
  exit 2
fi
RUN_WORK=$(mktemp -d "$OUT/.run.XXXXXX") || exit 3
cleanup_run() {
  case "${RUN_WORK:-}" in
    "$OUT"/.run.*)
      [ -d "$RUN_WORK" ] && rm -rf "$RUN_WORK"
      ;;
  esac
}
trap cleanup_run EXIT INT TERM
B=$RUN_WORK/b
mkdir -p "$B" || exit 3
LOG=$OUT/challenge.log
: > "$LOG"
fails=0
say() { printf '%s\n' "$*" | tee -a "$LOG"; }
# Milliseconds; a date without %N (busybox) falls back to whole seconds.
ms() { v=$(date +%s%3N 2>/dev/null); case $v in ''|*[!0-9]*) echo $(( $(date +%s) * 1000 )) ;; *) echo "$v" ;; esac; }
sha() {
  _sh=$(sha256sum "$1") || return 1
  _sh=${_sh%% *}
  case "$_sh" in
    [0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f])
      printf '%s\n' "$_sh"
      ;;
    *) return 1 ;;
  esac
}
publish_b() {
  mkdir -p "$OUT/b" || return 1
  : > "$OUT/b/.omega-challenge-owned" || return 1
  for _cf in \
    seed0 seed0.self load.err \
    hex1 hex1.self \
    asm2 \
    om4 om4.first om4.in om4.in2 om4.s.sized \
    stage1 stage2 stage3 omc omc_x86.in \
    omc_compose compose.in compose.run.err omc_uni.om \
    uni_stage1 uni_stage2 uni_stage3 \
    fwd fwd.in \
    seed0.self.err hex1.err hex1.self.err asm2.err om4.first.err om4.err \
    stage1.err stage2.err stage3.err omc_compose.err uni_stage1.err uni_stage2.err uni_stage3.err fwd.err
  do
    rm -f "$OUT/b/$_cf"
  done
  for _bf in "$B"/*; do
    [ -e "$_bf" ] || continue
    cp -p "$_bf" "$OUT/b/" || return 1
  done
  return 0
}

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
      seed/omc
    if git -C "$R" cat-file -e "$_pin:si/directives" 2>/dev/null; then
      printf '%s\n' si/directives
    fi
    awk '$1=="input" && NF>=2 { print $2 }' "$_exp"
    awk '!/^[[:space:]]*#/ && NF>=2 { print $2 }' "$_units"
  } | LC_ALL=C sort -u > "$_plist"
  set --
  while IFS= read -r _ap; do
    [ -n "$_ap" ] || continue
    set -- "$@" "$_ap"
  done < "$_plist"
  git -C "$R" archive "$_pin" -- "$@" > "$_tar" || { rm -f "$_tar"; return 1; }
  tar -xf "$_tar" -C "$_tree" || { rm -f "$_tar"; return 1; }
  rm -f "$_tar"
}

extract_x86_archive() {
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
      seed/substrate/m2_multi_isa \
      seed/x86_64 \
      seed/rung4/tests \
      si/directives \
      seed/omc/omc.om \
      seed/omc/uni/omc_compose.om \
      seed/omc/uni/omc-uni.units
    awk '$1=="input" && NF>=2 { print $2 }' "$_exp"
    awk '!/^[[:space:]]*#/ && NF>=2 { print $2 }' "$_units"
  } | LC_ALL=C sort -u > "$_plist"
  set --
  while IFS= read -r _ap; do
    [ -n "$_ap" ] || continue
    set -- "$@" "$_ap"
  done < "$_plist"
  git -C "$R" archive "$_pin" -- "$@" > "$_tar" || { rm -f "$_tar"; return 1; }
  tar -xf "$_tar" -C "$_tree" || { rm -f "$_tar"; return 1; }
  rm -f "$_tar"
}

if [ -z "$TREE" ]; then
  TREE=$RUN_WORK/src
  mkdir -p "$TREE"
  if ! git -C "$R" cat-file -e "$pin^{commit}" 2>/dev/null; then
    echo "CHALLENGE NOT_RUN: pin $pin is not in this clone (shallow?); run: git fetch origin $pin"
    exit 3
  fi
  if [ "$want_arch" = aarch64 ]; then
    extract_a64_archive "$pin" "$EXP" "$RUN_WORK" "$TREE" \
      || { echo "CHALLENGE NOT_RUN: git archive of $pin failed"; exit 3; }
  else
    extract_x86_archive "$pin" "$EXP" "$RUN_WORK" "$TREE" \
      || { echo "CHALLENGE NOT_RUN: git archive of $pin failed"; exit 3; }
  fi
  src="git archive $pin"
else
  TREE=$(CDPATH= cd -- "$TREE" && pwd) || exit 2
  src="--tree $TREE"
fi
S=$TREE/seed

c_sha=$(sha "$0") || { echo "CHALLENGE NOT_RUN: failed to hash checker $0" >&2; exit 3; }
e_sha=$(sha "$EXP") || { echo "CHALLENGE NOT_RUN: failed to hash expected table $EXP" >&2; exit 3; }
say "omega seed-chain bootstrap challenge"
say "date $(date -u +%FT%TZ)"
say "host $(uname -srm)"
say "cpu $(awk -F': ' '/^(model name|CPU part)/{print $2; exit}' /proc/cpuinfo 2>/dev/null)"
say "checker_head $(git -C "$R" rev-parse HEAD 2>/dev/null || echo none)"
say "checker_sha256 $c_sha"
say "expected_sha256 $e_sha"
say "pin $pin"
say "source $src"

# check KIND NAME FILE MS: compare FILE with the table line "KIND NAME sha bytes".
check() {
  want=$(awk -v k="$1" -v n="$2" '$1==k && $2==n {print $3" "$4}' "$EXP")
  if [ -z "$want" ]; then say "FAIL $1 $2: no published value"; fails=$((fails+1)); return; fi
  if [ ! -f "$3" ]; then say "NOT_RUN $1 $2: not built"; fails=$((fails+1)); return; fi
  got_sha=$(sha "$3") || { say "FAIL $1 $2: sha256sum failed"; fails=$((fails+1)); return; }
  got="$got_sha $(wc -c < "$3" | tr -d ' ')"
  if [ "$got" = "$want" ]; then say "PASS $1 $2 $got${4:+ ${4}ms}"
  else say "FAIL $1 $2 got $got want $want"; fails=$((fails+1)); fi
}
bad() { say "FAIL $*"; fails=$((fails+1)); }
# run OUTFILE INFILE PROG...: PROG < INFILE > OUTFILE; a nonzero status removes OUTFILE.
run() {
  o=$1; i=$2; shift 2
  if "$@" < "$i" > "$o" 2> "$o.err"; then chmod +x "$o"
  else bad "$(basename "$1") on $(basename "$i") exited $?: $(head -c 200 "$o.err")"; rm -f "$o"; fi
}
need() { [ -x "$1" ] || { say "NOT_RUN $2: $(basename "$1") missing"; fails=$((fails+1)); return 1; }; }

for f in $(awk '$1=="input"{print $2}' "$EXP"); do check input "$f" "$TREE/$f"; done

T0=$(ms)
if [ "$want_arch" = aarch64 ]; then
  # rung 0: seed0, the 408 hand-written bytes, loaded by POSIX printf (load0.sh), then rebuilding itself.
  t=$(ms)
  if sh "$S/rung0/load0.sh" "$S/rung0/seed0.hex" "$B/seed0" 2> "$B/load.err"; then chmod +x "$B/seed0"
  else bad "load0.sh: $(head -c 200 "$B/load.err")"; rm -f "$B/seed0"; fi
  check rung seed0 "$B/seed0" $(( $(ms) - t ))
  if need "$B/seed0" seed0.self; then
    run "$B/seed0.self" "$S/rung0/seed0.hex" "$B/seed0"
    cmp -s "$B/seed0" "$B/seed0.self" && say "PASS seed0 rebuilds itself" || bad "seed0 did not rebuild itself"
  fi
  # rung 1: hex1, written by seed0, then rebuilding itself.
  t=$(ms)
  need "$B/seed0" hex1 && run "$B/hex1" "$S/rung1/hex1.hex" "$B/seed0"
  check rung hex1 "$B/hex1" $(( $(ms) - t ))
  if need "$B/hex1" hex1.self; then
    run "$B/hex1.self" "$S/rung1/hex1.hex" "$B/hex1"
    cmp -s "$B/hex1" "$B/hex1.self" && say "PASS hex1 rebuilds itself" || bad "hex1 did not rebuild itself"
  fi
  # rung 2: asm2, written by hex1.
  t=$(ms)
  need "$B/hex1" asm2 && run "$B/asm2" "$S/rung2/asm2.hex1" "$B/hex1"
  check rung asm2 "$B/asm2" $(( $(ms) - t ))
  # rung 4: om4, written by asm2 (as seed/rung4/mk4.sh does, on a copy: the p_filesz line of om4.s must
  # already carry the size of the image it describes).
  t=$(ms)
  if need "$B/asm2" om4; then
    cat "$S/rung2/table.s2" "$S/rung3/table3.s2" "$S/rung4/table4.s2" "$S/rung4/om4.s" > "$B/om4.in"
    run "$B/om4.first" "$B/om4.in" "$B/asm2"
    if [ -f "$B/om4.first" ]; then
      n=$(wc -c < "$B/om4.first" | tr -d ' ')
      sed "s/^  \.w 0x[0-9a-f]* ; p_filesz = the size of om4.bin.*/  .w $(printf 0x%08x "$n") ; p_filesz = the size of om4.bin, $n bytes (asm2 has no size arithmetic; gate4.sh checks it)/" \
        "$S/rung4/om4.s" > "$B/om4.s.sized"
      cmp -s "$S/rung4/om4.s" "$B/om4.s.sized" && say "PASS om4.s p_filesz already $n" || bad "om4.s p_filesz is not $n"
      cat "$S/rung2/table.s2" "$S/rung3/table3.s2" "$S/rung4/table4.s2" "$B/om4.s.sized" > "$B/om4.in2"
      run "$B/om4" "$B/om4.in2" "$B/asm2"
    fi
  fi
  check rung om4 "$B/om4" $(( $(ms) - t ))
  # rung 5: omc, written by om4 (stage1), then by itself twice (stage2, stage3). All three must be equal.
  for st in 1 2 3; do
    case $st in 1) by=$B/om4 ;; 2) by=$B/stage1 ;; 3) by=$B/stage2 ;; esac
    t=$(ms)
    need "$by" "omc stage$st" && run "$B/stage$st" "$S/omc/omc.om" "$by"
    d=$(( $(ms) - t ))
    if [ -f "$B/stage$st" ]; then
      cp "$B/stage$st" "$B/omc"
      printf 'stage%s ' "$st" >> "$LOG"; printf 'stage%s ' "$st"
      check rung omc "$B/omc" "$d"
    else say "NOT_RUN rung omc stage$st"; fi
  done
  # Optional rung 6 check when published in expected table: compose unified omc via stage3.
  if awk '$1=="rung" && $2=="omc_uni"{found=1} END{exit !found}' "$EXP"; then
    t=$(ms)
    if need "$B/stage3" omc_uni; then
      run "$B/omc_compose" "$S/omc/uni/omc_compose.om" "$B/stage3"
      if [ -x "$B/omc_compose" ]; then
        if (cd "$TREE" && "$B/omc_compose" --manifest seed/omc/uni/omc-uni.units --target a64linux > "$B/omc_uni.om" 2> "$B/compose.run.err"); then
          run "$B/uni_stage1" "$B/omc_uni.om" "$B/stage3"
          need "$B/uni_stage1" uni_stage2 && run "$B/uni_stage2" "$B/omc_uni.om" "$B/uni_stage1"
          need "$B/uni_stage2" uni_stage3 && run "$B/uni_stage3" "$B/omc_uni.om" "$B/uni_stage2"
          if [ -f "$B/uni_stage2" ] && [ -f "$B/uni_stage3" ]; then
            cmp -s "$B/uni_stage2" "$B/uni_stage3" && say "PASS omc_uni self-rebuilds identically" || bad "omc_uni stage2 != stage3"
          fi
        else
          bad "omc_compose failed: $(head -c 200 "$B/compose.run.err")"
        fi
      fi
    fi
    check rung omc_uni "$B/uni_stage3" $(( $(ms) - t ))
  fi
  # The seed-born compiler compiles and runs a program (seed/rung4/tests/r5b_fwd.om returns 7).
  if need "$B/stage3" probe; then
    run "$B/fwd" "$S/rung4/tests/r5b_fwd.om" "$B/stage3"
    if [ -x "$B/fwd" ]; then
      "$B/fwd" > /dev/null; rc=$?
      [ "$rc" = 7 ] && say "PASS stage3 compiles r5b_fwd.om; it runs and exits 7" || bad "r5b_fwd ran as $rc, wanted 7"
    fi
  fi
else
  # Native Linux/x86_64 bootstrap ladder (seed0_x86_64 -> hex1 -> asm2 -> om4 -> stage1 -> stage2 == stage3 [-> omc_uni]).
  X=$S/x86_64
  S0HEX=$S/substrate/m2_multi_isa/seed0_x86_64.hex
  TGT=$TREE/si/directives/target-x86linux.om
  # rung 0: seed0_x86_64 (328 B), loaded by POSIX printf (load0.sh), then rebuilding itself.
  t=$(ms)
  if sh "$S/rung0/load0.sh" "$S0HEX" "$B/seed0" 2> "$B/load.err"; then chmod +x "$B/seed0"
  else bad "load0.sh: $(head -c 200 "$B/load.err")"; rm -f "$B/seed0"; fi
  check rung seed0 "$B/seed0" $(( $(ms) - t ))
  if need "$B/seed0" seed0.self; then
    run "$B/seed0.self" "$S0HEX" "$B/seed0"
    cmp -s "$B/seed0" "$B/seed0.self" && say "PASS seed0 rebuilds itself" || bad "seed0 did not rebuild itself"
  fi
  # rung 1: hex1_x86_64, written by seed0, then rebuilding itself from hex1_x86_64.hex1.
  t=$(ms)
  need "$B/seed0" hex1 && run "$B/hex1" "$X/hex1_x86_64.hex" "$B/seed0"
  check rung hex1 "$B/hex1" $(( $(ms) - t ))
  if need "$B/hex1" hex1.self; then
    run "$B/hex1.self" "$X/hex1_x86_64.hex1" "$B/hex1"
    cmp -s "$B/hex1" "$B/hex1.self" && say "PASS hex1 rebuilds itself" || bad "hex1 did not rebuild itself"
  fi
  # rung 2: asm2_x86_64, written by hex1.
  t=$(ms)
  need "$B/hex1" asm2 && run "$B/asm2" "$X/asm2_x86_64.hex1" "$B/hex1"
  check rung asm2 "$B/asm2" $(( $(ms) - t ))
  # rung 4: om4_x86_64, written by asm2; verify p_filesz and p_memsz already match image byte size.
  t=$(ms)
  if need "$B/asm2" om4; then
    cat "$X/table_x86_64.s2" "$X/om4_x86_64.s" > "$B/om4.in"
    run "$B/om4.first" "$B/om4.in" "$B/asm2"
    if [ -f "$B/om4.first" ]; then
      n=$(wc -c < "$B/om4.first" | tr -d ' ')
      sed -e "s/^  \.w 0x[0-9a-f]* ; p_filesz = .*/  .w $(printf 0x%08x "$n") ; p_filesz = $n bytes/" \
          -e "s/^  \.w 0x[0-9a-f]* ; p_memsz = .*/  .w $(printf 0x%08x "$n") ; p_memsz = $n bytes/" \
          "$X/om4_x86_64.s" > "$B/om4.s.sized"
      cmp -s "$X/om4_x86_64.s" "$B/om4.s.sized" && say "PASS om4_x86_64.s p_filesz and p_memsz already $n" || bad "om4_x86_64.s p_filesz/p_memsz is not $n"
      cat "$X/table_x86_64.s2" "$B/om4.s.sized" > "$B/om4.in2"
      run "$B/om4" "$B/om4.in2" "$B/asm2"
    fi
  fi
  check rung om4 "$B/om4" $(( $(ms) - t ))
  # rung 5 stage1: omc_boot built natively by om4_x86_64 from seed/omc/omc.om.
  t=$(ms)
  need "$B/om4" "omc_s1 stage1" && run "$B/stage1" "$S/omc/omc.om" "$B/om4"
  d=$(( $(ms) - t ))
  if [ -f "$B/stage1" ]; then
    printf 'stage1 ' >> "$LOG"; printf 'stage1 '
    check rung omc_s1 "$B/stage1" "$d"
  else say "NOT_RUN rung omc_s1 stage1"; fi
  # rung 5 stage2 & stage3: target x86linux + seed/omc/omc.om must reach byte-exact self-host fixpoint.
  cat "$TGT" "$S/omc/omc.om" > "$B/omc_x86.in"
  for st in 2 3; do
    case $st in 2) by=$B/stage1 ;; 3) by=$B/stage2 ;; esac
    t=$(ms)
    need "$by" "omc stage$st" && run "$B/stage$st" "$B/omc_x86.in" "$by"
    d=$(( $(ms) - t ))
    if [ -f "$B/stage$st" ]; then
      cp "$B/stage$st" "$B/omc"
      printf 'stage%s ' "$st" >> "$LOG"; printf 'stage%s ' "$st"
      check rung omc "$B/omc" "$d"
    else say "NOT_RUN rung omc stage$st"; fi
  done
  # Optional rung 6 check when published in expected table: compose unified omc-x86_64 via stage3.
  if awk '$1=="rung" && $2=="omc_uni"{found=1} END{exit !found}' "$EXP"; then
    t=$(ms)
    if need "$B/stage3" omc_uni; then
      cat "$TGT" "$S/omc/uni/omc_compose.om" > "$B/compose.in"
      run "$B/omc_compose" "$B/compose.in" "$B/stage3"
      if [ -x "$B/omc_compose" ]; then
        if (cd "$TREE" && "$B/omc_compose" --manifest seed/omc/uni/omc-uni.units --target x86linux > "$B/omc_uni.om" 2> "$B/compose.run.err"); then
          run "$B/uni_stage1" "$B/omc_uni.om" "$B/stage3"
          need "$B/uni_stage1" uni_stage2 && run "$B/uni_stage2" "$B/omc_uni.om" "$B/uni_stage1"
          if [ -f "$B/uni_stage1" ] && [ -f "$B/uni_stage2" ]; then
            cmp -s "$B/uni_stage1" "$B/uni_stage2" && say "PASS omc_uni self-rebuilds identically" || bad "omc_uni stage1 != stage2"
          fi
        else
          bad "omc_compose failed: $(head -c 200 "$B/compose.run.err")"
        fi
      fi
    fi
    check rung omc_uni "$B/uni_stage2" $(( $(ms) - t ))
  fi
  # Probe: stage3 compiles target x86linux + r5b_fwd.om into a native x86-64 binary that exits 7.
  if need "$B/stage3" probe; then
    cat "$TGT" "$S/rung4/tests/r5b_fwd.om" > "$B/fwd.in"
    run "$B/fwd" "$B/fwd.in" "$B/stage3"
    if [ -x "$B/fwd" ]; then
      "$B/fwd" > /dev/null; rc=$?
      [ "$rc" = 7 ] && say "PASS stage3 compiles r5b_fwd.om; it runs and exits 7" || bad "r5b_fwd ran as $rc, wanted 7"
    fi
  fi
fi
say "chain_ms $(( $(ms) - T0 ))"
publish_b || bad "failed to publish challenge artifacts into $OUT/b"
if [ "$fails" = 0 ]; then
  omc_sha=$(sha "$B/stage3") || { say "CHALLENGE FAIL fails=1 pin=$pin"; exit 1; }
  say "CHALLENGE PASS pin=$pin omc=$omc_sha"
  exit 0
fi
say "CHALLENGE FAIL fails=$fails pin=$pin"
exit 1
