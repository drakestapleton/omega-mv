#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gate.sh: build tnc with the given Omega compiler and check it against the Wolfram oracle.
# usage: OMC=/path/to/omega-mv/seed/out/omc ./gate.sh
# Exit 0 only when every check passes; each failing check prints one FAIL line.
set -u
cd "$(dirname "$0")"
: "${OMC:?set OMC to the omega-mv seed/out/omc to build with}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fails=0
fail() { echo "FAIL $*"; fails=$((fails + 1)); }
sha() { sha256sum | cut -c1-64; }
# repout: whether some tensor carries a label twice that is also in out (oracle.wl's tnRepOut), the only
# shape on which the paclet may differ. A word starting with # starts a comment, as in tnc.
repout() {
  awk '{ for (i = 1; i <= NF; i++) if (substr($i, 1, 1) == "#") { NF = i - 1; break } }
       $1 == "tensor" { t++; for (i = 2; i <= NF; i++) { split($i, p, ":"); c[t, p[1]]++; if (c[t, p[1]] == 2) rep[p[1]] = 1 } }
       $1 == "out" { for (i = 2; i <= NF; i++) o[$i] = 1 }
       END { for (l in rep) if (l in o) exit 0; exit 1 }' "$1"
}

echo "omc sha256 $(sha < "$OMC")"
"$OMC" < tnc.om > "$work/tnc" || { echo "FAIL compile"; exit 1; }
chmod +x "$work/tnc"
echo "tnc sha256 $(sha < "$work/tnc")"
T=$work/tnc

# 1. Oracle cases. tests/oracle.sha256 has, per case: the input's sha256, the sha256 of the oracle's
#    answer, what the TensorNetworks paclet said ("agrees", or "differs:" and the sha256 of its own answer
#    on the one known divergence, README "Repeated labels"), and the name. The input and expected text
#    must be the bytes the oracle hashed, and tnc must print exactly that text.
n=0
while read -r insha outsha paclet name; do
  n=$((n + 1))
  c=tests/cases/$name
  [ "$(sha < "$c.tn")" = "$insha" ] || fail "$name: input differs from the oracle's"
  [ "$(sha < "$c.expect")" = "$outsha" ] || fail "$name: expected text differs from the oracle's"
  case $paclet in
    agrees) ;;
    differs:*) repout "$c.tn" || fail "$name: the paclet differs on a case without a repeated out label" ;;
    *) fail "$name: unknown paclet column '$paclet'" ;;
  esac
  "$T" < "$c.tn" > "$work/out" 2> "$work/err"; rc=$?
  [ "$rc" = 0 ] || fail "$name: exit $rc $(cat "$work/err")"
  cmp -s "$work/out" "$c.expect" || fail "$name: output differs from the oracle"
done < tests/oracle.sha256
[ "$n" -gt 0 ] || fail "no oracle cases read"
[ "$n" = "$(ls tests/cases/*.tn | wc -l)" ] || fail "a case file is not in tests/oracle.sha256"
echo "oracle cases: $n"
repout tests/cases/matmul.tn && fail "control: repout accepts matmul, which repeats no label"
repout tests/cases/trace.tn && fail "control: repout accepts trace, whose repeated label is not in out"

# 1b. Host failures: exit 3 and one line on stderr.
if [ -w /dev/full ]; then
  "$T" < tests/cases/matmul.tn > /dev/full 2> "$work/err"; rc=$?
  [ "$rc" = 3 ] && [ "$(cat "$work/err")" = "tnc: write failed" ] || fail "write failure: exit $rc '$(cat "$work/err")'"
else
  echo "NOT_RUN write failure: no writable /dev/full"
fi
"$T" < / > "$work/out" 2> "$work/err"; rc=$?
[ "$rc" = 3 ] && [ "$(cat "$work/err")" = "tnc: read failed" ] || fail "read failure: exit $rc '$(cat "$work/err")'"
# A tensor whose size passes the arithmetic check but that the host will not grant: under a 4 GB
# address-space limit, enlarge refuses 2^60 entries, and tnc must refuse cleanly.
(ulimit -v 4000000 && printf 'tensor 1:1152921504606846976\n' | "$T") > "$work/out" 2> "$work/err"; rc=$?
[ "$rc" = 3 ] && [ "$(cat "$work/err")" = "tnc: tensor does not fit in memory" ] || fail "refused allocation: exit $rc '$(cat "$work/err")'"

# 2. Refusals: exit status and the exact stderr line, nothing on stdout.
r=0
while IFS='|' read -r code input msg; do
  case $code in '#'*) continue ;; esac
  r=$((r + 1))
  printf "$input" | "$T" > "$work/out" 2> "$work/err"; rc=$?
  [ "$rc" = "$code" ] || fail "refusal '$input': exit $rc, wanted $code"
  [ "$(cat "$work/err")" = "$msg" ] || fail "refusal '$input': stderr '$(cat "$work/err")'"
  [ -s "$work/out" ] && fail "refusal '$input': wrote to stdout"
done < tests/refuse.txt
echo "refusals: $r"

# 3. Growth: input past the first 64 KiB of the input pool, and a chain of 4000 tensors over 4001 labels
#    (past every table's first size, and past many compactions). The chain multiplies 4000 copies of
#    [[1,1],[0,1]], whose product is [[1,4000],[0,1]]. The chain must finish within 60 s: an alarm for a
#    pair search that again scores every pair of tensors at every step (cubic in the chain length).
{ echo "tensor 1:20000"; i=0; while [ $i -lt 20000 ]; do echo "1 -1"; i=$((i + 1)); done; echo "out"; } > "$work/long.tn"
[ "$(wc -c < "$work/long.tn")" -gt 65536 ] || fail "long input is not past 64 KiB"
"$T" < "$work/long.tn" > "$work/out" || fail "long input: exit $?"
[ "$(cat "$work/out")" = "20000 -20000" ] || fail "long input: wrong sum '$(cat "$work/out")'"
awk 'BEGIN { for (i = 1; i <= 4000; i++) { print "tensor " i ":2 " i + 1 ":2"; print "1 0 1 0 0 0 1 0" } print "out 1 4001" }' > "$work/chain.tn"
timeout 60 "$T" < "$work/chain.tn" > "$work/out"; rc=$?
[ "$rc" = 0 ] || fail "chain: exit $rc (124: over 60 s)"
printf '1 1 1 0\n1 2 4000 0\n2 1 0 0\n2 2 1 0\n' > "$work/chain.expect"
cmp -s "$work/out" "$work/chain.expect" || fail "chain: wrong product"
# An out tensor of 2^60 entries (four vectors of 32768; 16 bytes each would pass the 64-bit address space)
# is refused before any contraction. The two scalars come first in the greedy order and overflow, so a tnc
# without the early check says "does not fit in 64 bits" instead; ulimit keeps any regression off the host.
awk 'BEGIN { print "tensor\n4611686018427387904 0\ntensor\n2 0"; for (t = 1; t <= 4; t++) { print "tensor " t ":32768"; for (i = 0; i < 32768; i++) print "1 0" } print "out 1 2 3 4" }' > "$work/wide.tn"
(ulimit -v 4000000 && timeout 60 "$T" < "$work/wide.tn") > "$work/out" 2> "$work/err"; rc=$?
[ "$rc" = 3 ] && [ "$(cat "$work/err")" = "tnc: tensor does not fit in memory" ] && [ ! -s "$work/out" ] || fail "wide out: exit $rc '$(cat "$work/err")'"
# Storage alarm: 16 vectors of 2^18 entries on one label. Retired tensors are dropped, so the peak resident
# size stays near the input (about 106 MB when written); keeping them takes it to about 147 MB. Past
# 128000 KB the gate fails: an alarm to look at storage, not a limit of tnc. Needs GNU time.
awk 'BEGIN { for (t = 1; t <= 16; t++) { print "tensor 1:262144"; for (i = 0; i < 262144; i++) print "1 0" } print "out 1" }' > "$work/store.tn"
peak() { /usr/bin/time -f %M -o "$work/peak" "$1" < "$work/store.tn" > "$work/out" && [ "$(tail -1 "$work/out")" = "262144 1 0" ] && cat "$work/peak"; }
kb=$(peak "$T") || fail "storage: run failed"
echo "storage peak: ${kb:-?} KB"
[ "${kb:-999999999}" -le 128000 ] || fail "storage: peak ${kb:-?} KB over 128000"

# 4. Negative controls. A changed expected text must be caught, and each one-line mutant of tnc.om
#    must fail at least one oracle case or refusal.
sed 's/^1 1 19 0$/1 1 19 1/' tests/cases/matmul.expect > "$work/bad.expect"
"$T" < tests/cases/matmul.tn > "$work/out"
cmp -s "$work/out" "$work/bad.expect" && fail "control: a changed expected text still compares equal"
[ "$(sha < "$work/bad.expect")" = "$(grep ' matmul$' tests/oracle.sha256 | cut -d' ' -f2)" ] && fail "control: a changed expected text keeps the oracle's sha256"
mutant() {
  sed "$1" tnc.om > "$work/$2.om"
  [ "$(diff tnc.om "$work/$2.om" | grep -c '^>')" = 1 ] || { fail "control: $2 does not change exactly one line"; return; }
  "$OMC" < "$work/$2.om" > "$work/$2" || { fail "control: $2 does not compile"; return; }
  chmod +x "$work/$2"
  caught=0
  for c in tests/cases/*.tn; do
    "$work/$2" < "$c" > "$work/out" 2>/dev/null
    cmp -s "$work/out" "${c%.tn}.expect" || caught=$((caught + 1))
  done
  rc=0
  while IFS='|' read -r code input msg; do
    case $code in '#'*) continue ;; esac
    printf "$input" | "$work/$2" > /dev/null 2> "$work/err"; e=$?
    { [ "$e" = "$code" ] && [ "$(cat "$work/err")" = "$msg" ]; } || rc=$((rc + 1))
  done < tests/refuse.txt
  echo "$3 caught by $caught oracle cases and $rc refusals"
  [ $((caught + rc)) -gt 0 ] || fail "control: $3 passes"
}
mutant 's/^ret gt c 0$/ret gt c 1/' kept "mutant dropping a label held by one other tensor"
mutant 's/^put ac 2 cadd cmul xr yr sub 0 cmul xi yi$/put ac 2 cadd cmul xr yr cmul xi yi/' isq "mutant with i*i = 1"
mutant 's/^ret lt j get pk 1$/ret gt j get pk 1/' tie "mutant taking the last second tensor of a tie"
mutant 's/^ret lt i a$/ret gt i a/' tiei "mutant taking the last first tensor of a tie"
mutant 's/^if eq smul sa w p$/if ge smul sa w p/' outer "mutant taking a larger outer product first"
sed '/^compact$/d' tnc.om > "$work/nocompact.om"
if [ "$(diff tnc.om "$work/nocompact.om" | grep -c '^<')" = 1 ] && "$OMC" < "$work/nocompact.om" > "$work/nocompact"; then
  chmod +x "$work/nocompact"
  kb=$(peak "$work/nocompact") || kb=0
  echo "mutant without compaction: storage peak $kb KB"
  [ "$kb" -gt 128000 ] || fail "control: mutant without compaction stays under the storage alarm"
else
  fail "control: nocompact does not remove exactly one line or does not compile"
fi
mutant 's/^o = add mul o ldim l get cx l$/o = add o get cx l/' stride "mutant without the row-major stride"
mutant 's/^if gt x div 9223372036854775807 y$/if gt x 9223372036854775807/' ovf "mutant without the product range check"

if [ "$fails" = 0 ]; then echo "PASS gate"; exit 0; fi
echo "FAIL gate: $fails"
exit 1
