#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Regression and failure injection on the reserved development shard only.
set -euo pipefail
set -C
export LC_ALL=C
bin=$(cd "$(dirname "$0")" && pwd)
mini=$(realpath "${1:?development run directory}")
test "$(cat "$mini/0/mode")" = dev
d="$mini/1"
out=$(realpath -m "${2:?unused scratch output path}")
mkdir "$out"
cd "$out"
reject() {
  local name=$1 expected=$2 rc=0
  shift 2
  timeout 20 "$@" >"$name.out" 2>"$name.err" || rc=$?
  test "$rc" = "$expected" || { echo "FAIL $name $rc"; exit 1; }
  printf '%s\t%s\n' "$name" "$rc" >>rejected
}
for a in 1 2 3; do
  for b in 1 2 3; do
    for c in '' 1 2 3; do
      id=$((1000+10#$a$b$c))
      "$bin/certify.sh" "$id" "case$id"
    done
  done
done
# Correct proof for a different grammar, and a real failed zero-axiom proof.
reject other_cert 27 "$bin/proof" check 1213 <case1212/language.egp3
reject ill_typed 76 "$bin/kernel" --verify-v2 case1213/control.omev2 --no-axioms
reject broken_edge 9 "$bin/egv" case1213/control.egp3
reject invalid_word 10 "$bin/solve" forward 1099 1200 <"$d/public"
reject repeated_rule 11 "$bin/solve" reverse 1213213 1200 <"$d/public"
reject short_budget 1 "$bin/solve" forward 1 1 <"$d/public"
# Different batch with otherwise identical vocabulary.
{ "$bin/render" rules 1213 2 | "$bin/omkl" teach
  cat "$d/new/train.p"
} >stale
reject stale 12 "$bin/omkl" join <stale
reject wrong_model 97 "$bin/omkt" send "$d/new/model" <"$d/test.orig"
reject bad_count 55 "$bin/hscore" eval "$d/new/256.ck" "$d/new/held.tok" 17
reject bad_index 62 "$bin/cindex" 1536 1 language1 <"$d/new/index"
reject bad_lookup 59 "$bin/cindex" 1536 2 language1213 <"$d/new/index"
# One independent exact reference and one valid-looking false answer.
printf '1\n0 3 2 15 213\n' >truth
"$bin/world" tasks <truth >single
"$bin/solve" forward 1 1200 <single >a
"$bin/solve" reverse 1 1200 <single >b
cat truth a b | "$bin/referee" paired 1 1200 >checked
{ cat truth; sed '2s/213/212/' a; cat b; } >invalid
reject bad_answer 18 "$bin/referee" paired 1 1200 <invalid
{ cat truth; sed '2s/\(\t[[:digit:]]*\)$/\t0/' a; cat b; } >invalidcost
reject bad_work 20 "$bin/referee" paired 1 1200 <invalidcost
# End-to-end malformed proposal -> refusal -> dead pair skipped, even
# though its arithmetic would otherwise win this exact development Wake.
"$bin/ledger" init fixture >fixture.start
"$bin/ledger" record-refusal fixture 1 "$(sha256sum case1213/control.omev2 | cut -d' ' -f1)" 1 "$bin/root408" >fixture.refusal
"$bin/ledger" verify fixture "$bin/root408" >fixture.verified
{ cat "$d/wake.review"; printf '1\t1213\t1\n'; } |
  "$bin/refactor" mine 1 >blocked
grep -q '^blocked[[:space:]]1213[[:space:]]' blocked
if grep -q '^try[[:space:]]1213[[:space:]]' blocked; then exit 1; fi
# Explicit cold-rule removal. Check receipt and byte-exact re-encoding
# under the base language. This is a control, separate from promotion.
"$bin/refactor" mine 1333 <"$d/wake.review" >retire
grep -q '^try[[:space:]]1[[:space:]]0[[:space:]]333' retire
"$bin/render" rules 1333 1 | "$bin/omkl" teach >cold
"$bin/omkm" apply cold <"$d/train.orig" >with-cold 2>cold.log
"$bin/omkm" undo 4 <with-cold | cmp - "$d/train.orig"
# Falsify a protected success, omit a proof charge and corrupt a bill.
{ sed 's/^\([0-9]*\t[0-9]*\t[0-9]*\t\)0\t/\11\t/' "$d/pair"; cat "$d/old/bill" "$d/new/bill"; } |
  "$bin/judge" price >no-retain
grep -qx $'decision\t3\t1' no-retain
{ cat "$d/pair" "$d/old/bill"; sed '3s/\t5648\t/\t0\t/' "$d/new/bill"; } >missing
reject unpaid_proof 66 "$bin/judge" price <missing
cat "$d/pair" "$d/old/bill" "$d/new/bill" >bill
head -c -8 bill >truncated
reject missing_field 8 "$bin/judge" price <truncated
cat "$d/old/learning" "$d/old/learning" | "$bin/judge" learning >tie
test "$(cut -f7 tie | sort -u)" = 0
# Cross-check the evaluation average against unmodified Helix.
"$bin/ollm" eval "$d/new/256.ck" "$d/new/held.tok" 2048 >baseline
u=$(sed -n '7p' "$d/new/learning" | cut -f7)
v=$(sed -n '8p' "$d/new/learning" | cut -f7)
m=$(cut -d' ' -f4 baseline)
test "$((u+v-2*m))" -ge -1
test "$((u+v-2*m))" -le 1
printf 'PASS rules=36 bad_proofs=72 additional_rejections=%s\n' "$(wc -l <rejected)"
