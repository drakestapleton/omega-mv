#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# All inference and coding are native seeded OM-2. Test fixtures use only
# the small example and, optionally, the disclosed discovery block.
set -euo pipefail
set -C
export LC_ALL=C
src=$(cd "$(dirname "$0")" && pwd)
out=$(realpath -m "${1:?unused scratch directory}")
wiki=${2:-}
if test -n "$wiki";then wiki=$(realpath "$wiki"); fi
mkdir "$out"
cd "$out"
OUT_DIR=. timeout 30 "$src/build.sh" omkl omkm omkt omselect omcheck turing_score >binaries.sha256
for unit in *.build.om;do
  timeout 10 omega-inspector scan "$unit" --strict --json >"$unit.scan"
done
reject() {
  local label=$1 rc=0 expect=$2
  shift 2
  timeout 10 "$@" >"$label.out" 2>"$label.err" || rc=$?
  test "$rc" = "$expect" || { echo "FAIL $label $rc"; exit 1; }
  printf '%s\t%s\n' "$label" "$rc" >>negative.tsv
}
./omkl build <"$src/transform.omkl" >program
./omkl build <"$src/policy.omkl" >s0
./omkm evolve s0 <program >first 2>first.rules
./omkm propose s0 <program >s1 2>proposal
./omkm evolve s1 <program >second 2>second.rules
test "$(wc -c <program)" = 217
test "$(cat s0 first|wc -c)" = 240
test "$(cat s1 second|wc -c)" = 242
grep -q '^drop[[:space:]]260' second.rules
for f in first second; do
  ./omkm verify program <"$f" >"$f.inverse"
  ./omcheck verify program <"$f" >"$f.check"
  ./omkm undo 3 <"$f" | cmp - program
  ./omkl run <"$f" | cmp - <(./omkl run <program)
done
# Only source-level names change. A different feed granularity is harmless.
sed -e '/^def multiply/s/^def multiply /def product /' \
    -e '/^def add/s/^def add /def plus /' \
    -e '/^def normalize/s/^def normalize /def normal /' \
    -e 's/^say normalize add multiply /say normal plus product /' \
    "$src/transform.omkl" | ./omkl build | cmp - program
dd if=program bs=1 status=none | ./omkm evolve s1 2>chunked.rules | cmp - second
cmp second.rules chunked.rules
./omkt fit s1 12 <program >model 2>fit
./omkt fit tree <program >tree 2>tree.fit
./omcheck fit model <second >checked.fit
./omkt send model <program >packet 2>score
dd if=packet bs=1 status=none | ./omkt decode model | cmp - second
./omcheck audit program model <second >audit
tail -1 score | cut -f3-5,8-13 | cmp - <(tail -1 audit | cut -f2-)
./omkt strict tree model <program >winner 2>duel
cmp tree winner
grep -qx hold duel
sed '6s/"C"/"Z"/' "$src/transform.omkl"| ./omkl build >other
reject drift 95 ./omkm verify program <other
reject drift2 21 ./omcheck verify program <other
head -c -1 packet >short
reject truncated 103 ./omkt decode model <short
head -c -1 model >incomplete
reject invalid-model 102 ./omkt decode incomplete <packet
reject wrong-model 103 ./omkt decode tree <packet
printf 'def duplicate 2 $1 $1\n' >duplicate
printf 'def miss 2 $1\n' >omitted
reject duplicate 17 ./omkl build <duplicate
reject omission 17 ./omkl build <omitted
for word in '9' '10' '1\nscan 1';do
  printf 'let x "scan %s\\n"\nsay x\n' "$word" | ./omkl build >"$word"
  reject "policy-$word" 90 ./omkm evolve "$word" <program
done
./turing_score self-test >selftest
grep -q 'SELF_TEST PASS 8/8' selftest
echo "PASS transform, proposal, inversion, rename, chunking, fit, pricing, packet, controls=$(wc -l <negative.tsv)"
if test -n "$wiki"; then
  test "$(sha256sum "$wiki"|cut -d' ' -f1)" = 5985c81c39d927ae0e169625790ca4d9e7d1531270c8b09ad73176a375bb3d97
  ./omkl teach <"$src/wiki.omkl" >base
  cat base "$wiki" | ./omkl record >data
  ./omkm propose s0 <data >policy 2>plan
  ./omkm evolve policy 12 <data >rewritten 2>changes
  ./omcheck verify data <rewritten >checked
  ./omkl run <rewritten | cmp - "$wiki"
  grep -q '^drop[[:space:]]286' changes
  ./omkl only 256 <data >before.query
  ./omkl only 256 <rewritten >hidden.query
  test "$(./omkl calls 256 <before.query)" = 1326
  test "$(./omkl calls 256 <hidden.query)" = 19
  if cmp -s <(./omkl run <before.query) <(./omkl run <hidden.query);then exit 1;fi
  ./omkm undo 21 <rewritten >restored
  cmp data restored
  ./omkl only 256 <restored | cmp - before.query
  echo "PASS hidden query rejected, all 1326 calls recovered after reversing the vocabulary change"
fi
