#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# CPU only. Every write, including Helix's in-place train, is on a temporary fixture.
set -eu
cd "$(dirname "$0")/../../.."
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
f="$d/forge"
h="$d/helix"
FORGE_HELIX_REFERENCE="$h" sh train/forge/build_gb10_runner.sh "$f"
printf 'Omega training parity. Two reductions. Shared weights.\n' > "$d/tokens"
refuse() {
  expected=$1
  shift
  rc=0
  "$f" "$@" > "$d/rejected" || rc=$?
  test "$rc" = "$expected" && test ! -s "$d/rejected" || {
    echo "expected $expected got $rc for $1" >&2
    exit 1
  }
}
for version in 1 2 3; do
  case "$version" in
    1) set -- ;;
    2) set -- 2 ;;
    3) set -- 2 1 2 3 ;;
  esac
  "$h" init "$d/ref" 256 8 16 2 32 4 2 42 3 1000 "$@" >/dev/null
  cp "$d/ref" "$d/start"
  "$f" forge-graph "$d/start" > "$d/graph"
  grep -q "^FORGE_GRAPH 1 CPU_F64 $version 0 12560 " "$d/graph"
  if [ "$version" = 3 ]; then
    grep -qx 'forward 0 1 2 1 2 1 2 3' "$d/graph"
    grep -qx 'backward 3 2 1 2 1 2 1 0' "$d/graph"
  else
    grep -qx 'forward 0 1 2 3' "$d/graph"
    grep -qx 'backward 3 2 1 0' "$d/graph"
  fi
  input="$d/start"
  for step in 1 2 3; do
    out="$d/$version-$step.ck"
    cp "$input" "$d/before"
    "$h" train "$d/ref" "$d/tokens" "$step" 1 > "$d/expected"
    "$f" forge-step "$input" "$d/tokens" "$out" > "$d/actual"
    grep -q "^T $step " "$d/actual"
    cmp "$d/expected" "$d/actual"
    cmp "$d/ref" "$out"
    cmp "$d/before" "$input"
    input=$out
  done
  "$f" forge-graph "$input" > "$d/done"
  grep -qx "complete 3" "$d/done"
  refuse 90 forge-step "$input" "$d/tokens" "$d/unwanted"
  echo "CK0$version PASS three steps and resume, exact records, weights and moments"
done
refuse 91 forge-step "$d/start" "$d/tokens" "$d/start"
ln -s "$d/nonexistent" "$d/unwanted.tmp"
refuse 91 forge-step "$d/start" "$d/tokens" "$d/unwanted"
test ! -e "$d/nonexistent"
rm "$d/unwanted.tmp"
head -c 3 "$d/tokens" > "$d/short"
refuse 20 forge-step "$d/start" "$d/short" "$d/unwanted"
refuse 10 forge-graph "$d/short"
cp "$d/start" "$d/bad"
printf '\377\377\377\377' | dd of="$d/bad" bs=1 seek=144 conv=notrunc 2>/dev/null
refuse 14 forge-graph "$d/bad"
refuse 14 forge-step "$d/bad" "$d/tokens" "$d/unwanted"
test ! -e "$d/unwanted"
test ! -e "$d/unwanted.tmp"
# Same recurrence and reduction layout as Corpus-2 loop, reduced width and length.
"$h" init "$d/ref" 4096 2 16 2 32 8 64 42 2 1000 16 2 4 3 >/dev/null
cp "$d/ref" "$d/loop"
printf "\001\000\000\001\377\017\111\000\055\001\033\002" > "$d/words"
"$f" forge-graph "$d/loop" > "$d/graph"
grep -qx "forward 0 1 2 3 4 5 2 3 4 5 2 3 4 5 6 7" "$d/graph"
test "$(grep -c "^fold " "$d/graph")" = 16
"$h" train "$d/ref" "$d/words" 1 1 > "$d/expected"
"$f" forge-step "$d/loop" "$d/words" "$d/next" > "$d/actual"
cmp "$d/expected" "$d/actual"
cmp "$d/ref" "$d/next"
echo "CK03 PASS reduced Corpus-2 loop, V4096 B64 G16 and 16 applications"
echo 'PASS refusal controls, physical GPU NOT_RUN'

# Longer restart regression on local synthetic CK03 data. The trainer, optimizer
# and checkpoint writer remain the original native executables.
if test "${FORGE_CHECK_192:-0}" = 1; then
  "$h" init "$d/origin.ck" 256 8 16 2 32 4 2 42 192 1000 2 1 2 3 >/dev/null
  cp "$d/origin.ck" "$d/unbroken.ck"
  cp "$d/origin.ck" "$d/reference.ck"
  "$h" train "$d/unbroken.ck" "$d/tokens" 192 1 > "$d/unbroken.log"
  prev="$d/origin.ck"
  for step in $(seq 1 192); do
    next="$d/new-$step.ck"
    cp "$prev" "$d/before"
    "$h" train "$d/reference.ck" "$d/tokens" "$step" 1 > "$d/expected"
    "$f" forge-step "$prev" "$d/tokens" "$next" > "$d/actual"
    grep -q "^T $step " "$d/actual"
    cmp "$d/expected" "$d/actual"
    cmp "$d/reference.ck" "$next"
    cmp "$d/before" "$prev"
    cat "$d/actual" >> "$d/restarted.log"
    prev=$next
  done
  cmp "$d/unbroken.ck" "$prev"
  cmp "$d/unbroken.log" "$d/restarted.log"
  "$f" forge-graph "$prev" > "$d/end"
  grep -qx 'complete 192' "$d/end"
  refuse 90 forge-step "$prev" "$d/tokens" "$d/extra.ck"
  test ! -e "$d/extra.ck"
  echo 'CK03 PASS 192 restarted steps, every checkpoint, uninterrupted final state and log'
fi
