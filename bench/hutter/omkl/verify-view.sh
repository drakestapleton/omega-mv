#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Compare each command with the original vocabulary and parser. Never use
# these post-test diagnostics to choose another language or predictor.
set -euo pipefail
set -C
export LC_ALL=C
src=$(cd "$(dirname "$0")" && pwd)
out=$(realpath -m "${1:?new scratch directory}")
wiki=${2:-}
run=${3:-}
if test -n "$wiki";then wiki=$(realpath "$wiki");fi
if test -n "$run";then run=$(realpath "$run");fi
mkdir "$out"
cd "$out"
OUT_DIR=. timeout 30 "$src/build.sh" omkl small omcheck >tools.sha256
OUT_DIR=. timeout 30 "$src/build-view.sh" >>tools.sha256
reject() {
  local name=$1 expect=$2 input=$3 rc=0
  shift 3
  timeout 10 ./omview "$@" <"$input" >"$name.out" || rc=$?
  test "$rc" = "$expect" || { echo "FAIL $name expected $expect got $rc"; exit 1; }
  test ! -s "$name.out"
  printf '%s\t%s\n' "$name" "$rc" >>controls.tsv
}
check_query() {
  local path=$1 op=$2
  shift 2
  timeout 12 ./omkl "$op" "$@" <"$original" >"$path.expected"
  timeout 12 ./omview "$op" "$basis" "$@" <"$changed" | cmp - "$path.expected"
  printf '%s\t%s\t%s\t%s\n' "$path" "$op" "$*" "$(wc -c <"$path.expected")" >>queries.tsv
}
check_pair() {
  local tag=$1
  timeout 12 ./omcheck verify "$original" <"$changed" >"$tag.checked"
  timeout 12 ./omview restore "$basis" <"$changed" | cmp - "$original"
  ./omkl source <"$basis" >"$tag.source"
  local i=256 j
  while read -r kind name n rest;do
    check_query "$tag.$i.count" calls "$i"
    check_query "$tag.$i.only" only "$i"
    if test "$kind" = def; then
      for ((j=1;j<=n;j++));do check_query "$tag.$i.$j" field "$i" "$j"; done
    else
      test "$kind" = let
    fi
    i=$((i+1))
  done <"$tag.source"
}
{
  printf 'def child 1 "(" $1 ")"\ndef narrow 2 $1 ":" $2 "\\n"\n'
  for i in {1..126};do printf 'let tag%s "T%s"\n' "$i" "$i";done
  printf 'def wide 2 $2 "=" $1 "\\n"\n'
} >forms
./omkl teach <forms >wide.b
printf 'def first 2 narrow child $1 $2\ndef nested 2 first $1 child $2\ndef batch 4 nested $1 $2 wide $3 $4\n' >extra
{
  printf '+24'
  for i in {1..24};do printf ' "v%s"' "$i";done
  printf ' "\\x00\\xFF" "abcdefghijklmnopqrstuvwxyz0123456789" ""\n'
} >arguments
{
  cat forms extra
  printf 'say batch '
  cat arguments
  printf 'say child nested "E" "F"\nsay +2 wide "Z" "X" wide "" ""\n'
} | ./omkl build >right
{
  cat forms
  printf 'say narrow child '
  sed 's/ "v24" / "v24" child /;s/ "abcdefgh/ wide "abcdefgh/' arguments
  printf 'say child narrow child "E" child "F"\nsay +2 wide "Z" "X" wide "" ""\n'
} | ./omkl build >left
basis=wide.b
original=left
changed=right
check_pair wide
check_query wider rewrite 257 384
check_query smaller rewrite 384 257
test "$(./omview calls wide.b 384 <right)" = 1
test "$(./omview calls wide.b 257 <right)" = 1
dd if=right bs=1 status=none | ./omview restore wide.b |cmp - left
./omview restore wide.b <left |cmp - left
./omview restore wide.b <wide.b |cmp - wide.b
./omview restore wide.b <right |./omkl run |cmp - <(./omkl run <left)
sed 's/narrow 2 $1 ":"/narrow 2 $1 "="/' forms | ./omkl teach >different.b
{ cat forms;printf 'def perm 2 narrow child $2 $1\nsay perm "x" "y"\n'; } | ./omkl build >permuted
{ cat forms;printf 'def dupe 2 narrow child +2 $1 $1 $2\nsay dupe "x" "y"\n'; } | ./omkl build >duplicated
{ cat forms extra;printf 'say child batch "a" "b" "c" "d"\n'; } | ./omkl build >multi
head -c -1 right >short
{ cat right;printf 'x'; } >long
reject hidden-root 27 multi restore wide.b
reject changed-basis 32 right only different.b 257
reject full-input 45 right only left 257
reject slot-order 26 permuted restore wide.b
reject group-in-rule 26 duplicated restore wide.b
reject bad-slot 41 right field wide.b 257 3
reject mismatch 41 right rewrite wide.b 257 256
reject learned-ID 41 right calls wide.b 385
reject short 7 short restore wide.b
reject extra 16 long restore wide.b
if test -n "$wiki";then
  basis="$wiki/base"
  original="$wiki/data"
  changed="$wiki/rewritten"
  check_pair wiki
  check_query wiki.listing rewrite 256 258
  test "$(./omview calls "$basis" 256 <"$changed")" = 1326
  ./omkl teach <"$src/project.omkl" >request
  ./omview only "$basis" 256 <"$changed" | ./omkl pack >view.z
  ./omkl respond request <view.z | ./small send >reply
  ./small run <reply >pages
  test "$(wc -l <pages)" = 1326
  test "$(wc -c <reply)" = 11523
  ./omkl only 256 <"$original" | ./omkl pack >original.z
  ./omkl respond request <original.z | ./small send | cmp - reply
fi
if test -n "$run";then
  basis="$run/b.b"
  original="$run/sealed.ml"
  changed="$run/sealed.5.ml"
  check_pair sealed
  check_query sealed.listing rewrite 256 258
  test "$(./omview calls "$basis" 256 <"$changed")" = 3121
  test "$(./omkl calls 256 <"$changed")" = 9
fi
echo "PASS queries=$(wc -l <queries.tsv) controls=$(wc -l <controls.tsv) exact projection and reconstruction"
