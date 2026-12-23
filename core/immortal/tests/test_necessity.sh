#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Host-only orchestration and independent fixtures. The packer,
# semantic predicates and byte comparison run entirely in seeded OM-2.
set -eu
cd "$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
export LC_ALL=C
umask 077
tmp=$(mktemp -d "${TMPDIR:-/tmp}/necessity.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
trap 'exit 130' HUP INT TERM
compiler=${NECESSITY_OMC:-$(sed -n 's/^OMC_PATH=//p' PIN)}
pin=$(sed -n 's/^OMC_SHA256=//p' PIN)
printf '%s  %s\n' "$pin" "$compiler" | sha256sum -c -
src=om/necessity.om
b=$tmp/nr
d=docs/evidence/necessity
f=$d/facts.tsv
o=$tmp/roles
"$compiler" <"$src" >"$b" 2>"$tmp/err" || { cat "$tmp/err" >&2; exit 1; }
test ! -s "$tmp/err"
chmod 500 "$b"
"$b" pack "$f" >"$o"
test "$(wc -c <"$o")" -eq 1408
printf '%s  %s\n' ce7fa3eb94e4fd3be5383fbe10907cc9effbd8be17d3e7de939b1b655d8d1aa6 "$o" | sha256sum -c -
"$b" check "$f" "$o"
"$b" attest "$f" "$o"
"$b" show "$f" "$o" >"$tmp/show"
"$b" keys "$f" "$o" >"$tmp/keys"
"$b" edges "$f" "$o" >"$tmp/edges"
cmp "$tmp/show" "$d/roles.tsv"
cmp "$tmp/keys" "$d/keys.tsv"
cmp "$tmp/edges" "$d/edges.tsv"
test "$(cut -f3 "$tmp/keys" | tail -n +2 | sort -u | wc -l)" -eq 6
test "$(cut -f2 "$tmp/show" | tail -n +2 | sort -u | wc -l)" -eq 9
test "$(wc -l <"$tmp/edges")" -eq 6
for i in 1 2 3 4 5 6 7 8 9; do
    sed -n "${i}p" "$f" >"$tmp/record"
    record=$(sha256sum "$tmp/record" | cut -d' ' -f1)
    test "$record" = "$(sed -n "$((i+1))p" "$tmp/keys" | cut -f4)"
done
head -c1376 "$o" >"$tmp/body"
tail -c32 "$o" >"$tmp/seal"
openssl dgst -sha256 -binary "$tmp/body" >"$tmp/oracle"
cmp "$tmp/oracle" "$tmp/seal"

rejections=0
reject_record() {
    expected=$1
    shift
    actual=0
    "$b" "$@" >"$tmp/out" || actual=$?
    if test "$actual" -ne "$expected" || test -s "$tmp/out"; then
        echo "guard failed, expected rc=$expected, observed rc=$actual" >&2
        exit 1
    fi
    rejections=$((rejections+1))
}
reject_record 2 bogus "$f" "$o"
head -c1407 "$o" >"$tmp/bad"
reject_record 61 check "$f" "$tmp/bad"
cat "$o" "$o" >"$tmp/bad"
reject_record 65 check "$f" "$tmp/bad"
for i in 0 65 1216 1407; do
    cp "$o" "$tmp/bad"
    printf '\377' | dd of="$tmp/bad" bs=1 seek="$i" conv=notrunc status=none
    reject_record 61 check "$f" "$tmp/bad"
done
# Give the altered edge a perfectly valid new trailing SHA.
cp "$tmp/body" "$tmp/bad"
printf '\002' | dd of="$tmp/bad" bs=1 seek=1216 conv=notrunc status=none
openssl dgst -sha256 -binary "$tmp/bad" >"$tmp/reseal"
cat "$tmp/reseal" >>"$tmp/bad"
reject_record 61 check "$f" "$tmp/bad"
head -n 8 "$f" >"$tmp/short"
reject_record 65 pack "$tmp/short"
cat "$f" "$f" >"$tmp/bad"
reject_record 65 pack "$tmp/bad"
for expr in '1s/^1/2/' '1s/64/064/' '1s/64/1000000000/' '1s/ac8c/AC8C/' '1s/[0-9a-f]\{64\}$/0000000000000000000000000000000000000000000000000000000000000000/'; do
    sed "$expr" "$f" >"$tmp/bad"
    reject_record 65 pack "$tmp/bad"
done
# One distinct violation for each of the nine role predicates.
for expr in '1s/64/63/' '2s/46/45/' '3s/33816576/33816575/' '4s/1072908/0/' '5s/46/45/' '6s/32/31/' '7s/24/23/' '8s/819200/819201/' '9s/40/0/'; do
    sed "$expr" "$f" >"$tmp/bad"
    reject_record 66 pack "$tmp/bad"
done
# A different provenance reference can give a consistent NEW capsule.
# It cannot attest as the original panel. Neither layer is a signature.
sed '1s/ac8c/bc8c/' "$f" >"$tmp/revised"
"$b" pack "$tmp/revised" >"$tmp/new"
"$b" check "$tmp/revised" "$tmp/new"
reject_record 61 check "$f" "$tmp/new"
reject_record 67 attest "$tmp/revised" "$tmp/new"
test "$rejections" -eq 26
# Cross-check both schedule counts, all four sweep batches and all
# 360 held observations using a separately compiled OM-2 reducer.
m="$tmp/measure"
"$compiler" <om/necessity_measure.om >"$m" 2>"$tmp/m.err"
test ! -s "$tmp/m.err"
chmod 500 "$m"
s="$d/sites.tsv"
u="$d/samples.txt"
v="$d/schedules.txt"
printf '%s  %s\n' 589d045fe55e74c3f66700221327e05fbf60277b9650a547ab38c2763c184dde "$s" | sha256sum -c -
test "$(wc -l <"$s")" -eq 360
test "$(wc -l <"$d/pair-hashes.tsv")" -eq 4
cut -f2 "$d/pair-hashes.tsv" >"$tmp/before"
cut -f3 "$d/pair-hashes.tsv" >"$tmp/after"
cmp "$tmp/before" "$tmp/after"
test "$(sort -u "$tmp/after" | wc -l)" -eq 4
"$m" tally "$s" "$u" "$v" >"$tmp/values"
cut -f1-6 "$f" >"$tmp/expected"
cmp "$tmp/values" "$tmp/expected"
b="$m"
reject_record 2 missing
head -n359 "$s" >"$tmp/bad"
reject_record 65 tally "$tmp/bad" "$u" "$v"
cat "$s" "$s" >"$tmp/bad"
reject_record 65 tally "$tmp/bad" "$u" "$v"
sed '2s/^0/1/' "$s" >"$tmp/bad"
reject_record 65 tally "$tmp/bad" "$u" "$v"
# False co-activation, false sparse match, nonzero output count,
# shifted sweep, mismatching attention count, and changed schedule.
sed '1s/1.1.2$/0\t1\t2/' "$s" >"$tmp/bad"
reject_record 61 tally "$tmp/bad" "$u" "$v"
sed '161s/1$/0/' "$s" >"$tmp/bad"
reject_record 65 tally "$tmp/bad" "$u" "$v"
sed '3s/0$/1/' "$v" >"$tmp/bad"
reject_record 61 tally "$s" "$u" "$tmp/bad"
sed '2s/^1 260/1 259/' "$u" >"$tmp/bad"
reject_record 66 tally "$s" "$tmp/bad" "$v"
sed '1s/798720/798721/' "$u" >"$tmp/bad"
reject_record 66 tally "$s" "$tmp/bad" "$v"
sed '1s/304/303/' "$v" >"$tmp/bad"
reject_record 66 tally "$s" "$u" "$tmp/bad"
# Some changes preserve the shape. The independent values pin still rejects.
sed '1s/49/48/' "$v" >"$tmp/bad"
"$m" tally "$s" "$u" "$tmp/bad" >"$tmp/recomputed"
if cmp -s "$tmp/expected" "$tmp/recomputed"; then exit 1; fi
rejections=$((rejections+1))
test "$rejections" -eq 37

if test -n "${NECESSITY_LEAN:-}"; then
    timeout 90s "$NECESSITY_LEAN" proofs/NecessityLaw.lean >"$tmp/audit"
    cmp "$tmp/audit" "$d/axioms.txt"
    if timeout 90s "$NECESSITY_LEAN" tests/NecessityWrong.lean >"$tmp/broken" 2>&1; then exit 1; fi
    test "$(grep -c 'error: Tactic .*decide.*proved that the proposition' "$tmp/broken")" -eq 4
    test "$(grep -c 'error:' "$tmp/broken")" -eq 4
    timeout 90s "$NECESSITY_LEAN" proofs/SilentLayer.lean >"$tmp/silent"
    cmp "$tmp/silent" "$d/silent-axioms.txt"
    cat proofs/SilentLayer.lean tests/SilentWrong.lean.in >"$tmp/Wrong.lean"
    if timeout 90s "$NECESSITY_LEAN" "$tmp/Wrong.lean" >"$tmp/silent-wrong" 2>&1; then exit 1; fi
    test "$(grep -c 'error: Tactic .*decide.*proved that the proposition' "$tmp/silent-wrong")" -eq 2
    test "$(grep -c 'error:' "$tmp/silent-wrong")" -eq 2
    printf 'NECESSITY_PROOFS_PASS lean=18 refuted=6\n'
fi
printf 'NECESSITY_TEST_PASS roles=9 domains=6 edges=5 sites=360 refused=%s\n' "$rejections"
