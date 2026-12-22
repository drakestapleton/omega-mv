#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gate.sh: build qsim with the given Omega compiler and check it against the Wolfram oracle.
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

echo "omc sha256 $(sha < "$OMC")"
"$OMC" < qsim.om > "$work/qsim" || { echo "FAIL compile"; exit 1; }
chmod +x "$work/qsim"
echo "qsim sha256 $(sha < "$work/qsim")"
Q=$work/qsim

# 1. Oracle cases: the input and the expected text must be the bytes the Wolfram oracle hashed
#    (tests/oracle.sha256: input sha256, output sha256, name), and qsim must print exactly that text.
n=0
while read -r insha outsha name; do
  n=$((n + 1))
  c=tests/cases/$name
  if [ -f "$c.qc" ]; then inqc="$c.qc"; else base64 -d < "$c.qc.b64" > "$work/$name.qc"; inqc="$work/$name.qc"; fi
  [ "$(sha < "$inqc")" = "$insha" ] || fail "$name: input differs from the oracle's"
  [ "$(sha < "$c.expect")" = "$outsha" ] || fail "$name: expected text differs from the oracle's"
  "$Q" < "$inqc" > "$work/out" 2> "$work/err"; rc=$?
  [ "$rc" = 0 ] || fail "$name: exit $rc $(cat "$work/err")"
  cmp -s "$work/out" "$c.expect" || fail "$name: output differs from the oracle"
done < tests/oracle.sha256
[ "$n" -gt 0 ] || fail "no oracle cases read"
[ "$n" = "$(ls tests/cases/*.qc tests/cases/*.qc.b64 2>/dev/null | wc -l)" ] || fail "a case file is not in tests/oracle.sha256"
echo "oracle cases: $n"

# 1b. Deep circuits: qsim's state is f64, so its error grows with the number of gates (README "Accuracy").
#     tests/deep.sha256 has the same columns as tests/oracle.sha256; the expected text is the 80-digit
#     KroneckerProduct reference, and qsim must match its basis labels and every part within one unit of
#     the 12th decimal.
# near OUT EXPECT: same basis labels, every part within one unit of the 12th decimal
near() {
  paste -d' ' "$1" "$2" | awk '
    function units(s,  g) { g = (s ~ /^-/) ? -1 : 1; gsub(/[-.]/, "", s); return g * (s + 0) }
    function off(a, b) { a = units(a) - units(b); return a < -1 || a > 1 }
    NF != 6 || $1 != $4 || off($2, $5) || off($3, $6) { bad = 1 }
    END { exit bad + (NR == 0) }'
}
d=0
while read -r insha outsha name; do
  d=$((d + 1))
  c=tests/deep/$name
  [ "$(sha < "$c.qc")" = "$insha" ] || fail "deep $name: input differs from the oracle's"
  [ "$(sha < "$c.expect")" = "$outsha" ] || fail "deep $name: expected text differs from the oracle's"
  "$Q" < "$c.qc" > "$work/out" 2> "$work/err" || fail "deep $name: exit $? $(cat "$work/err")"
  near "$work/out" "$c.expect" || fail "deep $name: output is more than one unit off the oracle"
  cmp -s "$work/out" "$c.expect" || echo "deep $name: f64 rounding differs from exact rounding within one unit"
done < tests/deep.sha256
[ "$d" -gt 0 ] || fail "no deep cases read"
[ "$d" = "$(ls tests/deep/*.qc | wc -l)" ] || fail "a deep case file is not in tests/deep.sha256"
echo "deep cases: $d"
sed '1s/-0\.163995140849/-0.163995140851/' tests/deep/deep580.expect > "$work/bad.expect"
cmp -s "$work/bad.expect" tests/deep/deep580.expect && fail "control: deep control text is unchanged"
"$Q" < tests/deep/deep580.qc > "$work/out"
near "$work/out" "$work/bad.expect" && fail "control: a part two units off passes the deep check"

# 1c. Rounding ties: in these circuits qsim's f64 value v times 1e12 rounds, in f64, onto a half-point
#     that v itself is not on. tests/tie.sha256 has the same columns as tests/oracle.sha256; the expected
#     text is the 80-digit KroneckerProduct reference (oracle/RUN.md), and qsim must print it exactly.
t=0
while read -r insha outsha name; do
  t=$((t + 1))
  c=tests/tie/$name
  [ "$(sha < "$c.qc")" = "$insha" ] || fail "tie $name: input differs from the reference's"
  [ "$(sha < "$c.expect")" = "$outsha" ] || fail "tie $name: expected text differs from the reference's"
  "$Q" < "$c.qc" > "$work/out" 2> "$work/err" || fail "tie $name: exit $? $(cat "$work/err")"
  cmp -s "$work/out" "$c.expect" || fail "tie $name: output differs from the reference"
done < tests/tie.sha256
[ "$t" -gt 0 ] || fail "no tie cases read"
[ "$t" = "$(ls tests/tie/*.qc | wc -l)" ] || fail "a tie case file is not in tests/tie.sha256"
echo "tie cases: $t"

# 1c'. Formatter cases: tests/pfix/main.om replaces qsim's fn main and calls qsim's own pfix on
#     doubles at binade crossings, on the exact tie 2^-13 and on a negative tie. tests/pfix.sha256
#     holds the harness's sha256 and the sha256 of the exact rounding of those doubles
#     (oracle/RUN.md "Formatter cases").
harness() { sed '/^fn main to int$/,$d' "$1"; cat tests/pfix/main.om; }
read -r insha outsha _ < tests/pfix.sha256
[ "$(sha < tests/pfix/main.om)" = "$insha" ] || fail "formatter: harness differs from the reference's"
[ "$(sha < tests/pfix/expect)" = "$outsha" ] || fail "formatter: expected text differs from the reference's"
harness qsim.om > "$work/h.om"
"$OMC" < "$work/h.om" > "$work/h" || fail "formatter: harness does not compile"
chmod +x "$work/h"
"$work/h" > "$work/out" || fail "formatter: harness exit $?"
cmp -s "$work/out" tests/pfix/expect || fail "formatter: output differs from exact rounding"
echo "formatter cases: $(wc -l < tests/pfix/expect)"

# 1d. Host failures belong to no input line: exit 3 and a message without a line number.
if [ -w /dev/full ]; then
  printf 'qubits 2\n' | "$Q" > /dev/full 2> "$work/err"; rc=$?
  [ "$rc" = 3 ] && [ "$(cat "$work/err")" = "qsim: write failed" ] || fail "write failure: exit $rc '$(cat "$work/err")'"
else
  echo "NOT_RUN write failure: no writable /dev/full"
fi
"$Q" < / > "$work/out" 2> "$work/err"; rc=$?
[ "$rc" = 3 ] && [ "$(cat "$work/err")" = "qsim: read failed" ] || fail "read failure: exit $rc '$(cat "$work/err")'"

# 2. Refusals: exit status and the exact stderr line, nothing on stdout.
r=0
while IFS='|' read -r code input msg; do
  case $code in '#'*) continue ;; esac
  r=$((r + 1))
  printf "$input" | "$Q" > "$work/out" 2> "$work/err"; rc=$?
  [ "$rc" = "$code" ] || fail "refusal '$input': exit $rc, wanted $code"
  [ "$(cat "$work/err")" = "$msg" ] || fail "refusal '$input': stderr '$(cat "$work/err")'"
  [ -s "$work/out" ] && fail "refusal '$input': wrote to stdout"
done < tests/refuse.txt
echo "refusals: $r"

# 3. Growth: input past the first 64 KiB of the input pool, and a 2^20-entry state.
i=0
{ echo "qubits 3"; while [ $i -lt 30000 ]; do echo "H 2"; i=$((i + 1)); done; echo "X 3"; } > "$work/long.qc"
[ "$(wc -c < "$work/long.qc")" -gt 65536 ] || fail "long input is not past 64 KiB"
printf '000 0.000000000000 0.000000000000\n001 1.000000000000 0.000000000000\n010 0.000000000000 0.000000000000\n011 0.000000000000 0.000000000000\n100 0.000000000000 0.000000000000\n101 0.000000000000 0.000000000000\n110 0.000000000000 0.000000000000\n111 0.000000000000 0.000000000000\n' > "$work/long.expect"
"$Q" < "$work/long.qc" > "$work/out" || fail "long input: exit $?"
cmp -s "$work/out" "$work/long.expect" || fail "long input: wrong state"
{ echo "qubits 20"; i=1; while [ $i -le 20 ]; do echo "H $i"; i=$((i + 1)); done; } | "$Q" > "$work/out" || fail "20 qubits: exit $?"
[ "$(wc -l < "$work/out")" = 1048576 ] || fail "20 qubits: line count"
[ "$(cut -d' ' -f2- "$work/out" | sort -u)" = "0.000976562500 0.000000000000" ] || fail "20 qubits: amplitudes"
[ "$(sed -n '1048576p' "$work/out" | cut -d' ' -f1)" = 11111111111111111111 ] || fail "20 qubits: last basis label"

# 4. Negative controls: the checks above must catch a wrong expected text and a wrong gate.
sed 's/0\.707106781187/0.707106781188/' tests/cases/bell.expect > "$work/bad.expect"
"$Q" < tests/cases/bell.qc > "$work/out"
cmp -s "$work/out" "$work/bad.expect" && fail "control: a changed expected text still compares equal"
[ "$(sha < "$work/bad.expect")" = "$(grep ' bell$' tests/oracle.sha256 | cut -d' ' -f2)" ] && fail "control: a changed expected text keeps the oracle's sha256"
note='note mutant: T applies the phase of S (only the T matrix changes)'
sed "0,/^setr 1.0f64 0.0f64 0.0f64 h\$/s//setr 1.0f64 0.0f64 0.0f64 0.0f64/; 0,/^seti 0.0f64 0.0f64 0.0f64 h\$/s//seti 0.0f64 0.0f64 0.0f64 1.0f64/" qsim.om > "$work/mutant.om"
[ "$(diff qsim.om "$work/mutant.om" | grep -c '^>')" = 2 ] || fail "control: mutant does not change exactly the two T lines"
"$OMC" < "$work/mutant.om" > "$work/mutant" || fail "control: mutant does not compile"
chmod +x "$work/mutant"
caught=0
for c in tests/cases/*.qc; do
  "$work/mutant" < "$c" > "$work/out" 2>/dev/null
  cmp -s "$work/out" "${c%.qc}.expect" || caught=$((caught + 1))
done
[ "$caught" -gt 0 ] || fail "control: the T-gate mutant passes every oracle case"
echo "mutant caught by $caught cases ($note)"
sed 's/^if gt r 0$/if lt x 0.0f64/' qsim.om > "$work/negzero.om"
[ "$(diff qsim.om "$work/negzero.om" | grep -c '^>')" = 1 ] || fail "control: sign mutant does not change exactly one line"
"$OMC" < "$work/negzero.om" > "$work/negzero" || fail "control: sign mutant does not compile"
chmod +x "$work/negzero"
"$work/negzero" < tests/cases/negzero.qc > "$work/out"
cmp -s "$work/out" tests/cases/negzero.expect && fail "control: a minus sign on a part that rounds to 0 passes"
grep -q -- '-0\.000000000000' "$work/out" || fail "control: sign mutant did not print -0.000000000000"
echo "sign mutant caught by negzero"
# Each formatter mutant must fail the tie circuits or the formatter cases.
fmtcaught() {
  "$OMC" < "$1" > "$work/m" || { fail "control: $2 does not compile"; return; }
  harness "$1" > "$work/mh.om"
  "$OMC" < "$work/mh.om" > "$work/mh" || { fail "control: $2 harness does not compile"; return; }
  chmod +x "$work/m" "$work/mh"
  caught=0
  for c in tests/tie/*.qc; do
    "$work/m" < "$c" > "$work/out" 2>/dev/null
    cmp -s "$work/out" "${c%.qc}.expect" || caught=$((caught + 1))
  done
  "$work/mh" > "$work/out" 2>/dev/null
  cmp -s "$work/out" tests/pfix/expect && hc=0 || hc=1
  echo "$2 caught by $caught tie cases and $hc formatter run"
  [ $((caught + hc)) -gt 0 ] || fail "control: $2 passes"
}
mutant() { sed "$1" qsim.om > "$work/$2.om"; [ "$(diff qsim.om "$work/$2.om" | grep -c '^>')" = 1 ] || fail "control: $2 does not change exactly one line"; }
mutant 's/^if lt e 0\.0f64$/if lt e -1.0f64/' resid
fmtcaught "$work/resid.om" "mutant ignoring the residual"
mutant 's/^e = sub 0\.0f64 e$/e = add e 0.0f64/' negtie
fmtcaught "$work/negtie.om" "mutant not turning the residual for negative parts"
mutant 's/^if gt g 0\.5f64$/if gt g 0.6f64/' frac
fmtcaught "$work/frac.om" "mutant misreading the fraction"
mutant 's/^if lt e 0\.0f64$/if le e 0.0f64/' exacttie
fmtcaught "$work/exacttie.om" "mutant rounding an exact tie down"

if [ "$fails" = 0 ]; then echo "PASS gate"; exit 0; fi
echo "FAIL gate: $fails"
exit 1
