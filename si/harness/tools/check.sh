#!/bin/sh
# check.sh OMC: version-independent harness verification gate.
#
# Uses any verified executable OMC (no frozen harness PIN) to compile tools/jflat.om and tools/rules.om,
# then checks:
#   live-pin   zero frozen <!-- gen:pin --> blocks in tracked Markdown files, and all core Omega
#              docs/skills/rules direct agents to live omega-mv main:si/release/CURRENT.tsv
#   rules      rules lint rules/rules.txt exits 0 and rendering is deterministic
#   math       native math routing, margin example, and negative controls blocking Lean/Wolfram regressions
#   controls   frozen <!-- gen:pin --> marker refused, private path/tracker leaks refused,
#              unterminated rule refused, per-path caps & Unicode boundaries checked, malformed JSON refused
# Prints one line per step and ends `CHECK PASS steps=N` (exit 0) or `CHECK FAIL ...` (exit 1);
# exit 2 on a usage or compiler build error.
set -u
[ "$#" -ge 1 ] || { sed -n '2,13s/^# \{0,1\}//p' "$0" >&2; exit 2; }
omc=$1
[ -d tools ] && [ -f rules/rules.txt ] || { echo "CHECK FAIL run in the omega-harness root" >&2; exit 2; }
[ -x "$omc" ] || { echo "CHECK FAIL $omc is not executable" >&2; exit 2; }
got=$(sha256sum "$omc" 2>/dev/null | cut -d' ' -f1)
[ -n "$got" ] || { echo "CHECK FAIL unreadable omc $omc" >&2; exit 2; }
unset GIT_DIR GIT_NAMESPACE GIT_WORK_TREE
export GIT_TERMINAL_PROMPT=0
tmp=$(mktemp -d) || exit 2
trap 'rm -rf "$tmp"' EXIT
for t in jflat rules; do
    "$omc" < "tools/$t.om" > "$tmp/$t" && chmod +x "$tmp/$t" || { echo "CHECK FAIL tools/$t.om does not compile with omc $got" >&2; exit 2; }
done
pass=0 fail=0
ok() { echo "PASS $1"; pass=$((pass + 1)); }
no() { echo "FAIL $1"; fail=$((fail + 1)); }
expect() { if [ "$3" = "$2" ]; then ok "$1 (exit $3)"; else no "$1: exit $3, expected $2"; fi; }

check_version_independent() {
    root=$1
    if grep -rn '<!-- gen:pin -->' "$root" --include='*.md' >/dev/null 2>&1; then
        return 1
    fi
    for f in rules/rules.txt docs/OMEGA-STACK.md skills/writing-omega/SKILL.md skills/omega-encoding/SKILL.md skills/omega-harness/SKILL.md; do
        grep -Fq 'si/release/CURRENT.tsv' "$root/$f" || return 1
    done
    return 0
}

check_version_independent "."
expect "version-independent harness: zero frozen gen:pin blocks and live CURRENT.tsv guidance" 0 $?

# Negative control: reintroducing a frozen gen:pin block must be caught
mkdir -p "$tmp/vi_ctrl"
cp -R rules docs skills README.md "$tmp/vi_ctrl/"
printf '\n<!-- gen:pin -->\n| stale | pin |\n<!-- /gen:pin -->\n' >> "$tmp/vi_ctrl/README.md"
check_version_independent "$tmp/vi_ctrl"
expect "control: frozen gen:pin block is refused" 1 $?

"$tmp/rules" lint rules/rules.txt > "$tmp/r.out"
expect "rules lint: $(cat "$tmp/r.out")" 0 $?
{ "$tmp/rules" render rules/rules.txt /dev/null claude x > "$tmp/r1" && "$tmp/rules" render rules/rules.txt /dev/null claude x > "$tmp/r2" && cmp -s "$tmp/r1" "$tmp/r2"; }
expect "rules render is deterministic" 0 $?

# Check the route as an agent receives it.
(
    set -e
    test -s skills/omega-native-math/SKILL.md
    test -s skills/omega-native-math/references/agent-conductor.md
    test ! -e skills/wolfram-math
    for prog in agents claude codex omp watchdog generic; do
        "$tmp/rules" render rules/rules.txt /dev/null "$prog" HEAD > "$tmp/$prog.rules"
        grep -q 'omega-native-math' "$tmp/$prog.rules"
        grep -q 'Evidentia' "$tmp/$prog.rules"
        grep -q 'conductor passes' "$tmp/$prog.rules"
        grep -Fq 'si/release/CURRENT.tsv' "$tmp/$prog.rules"
    done
    "$tmp/rules" stub HEAD > "$tmp/compact.rules"
    grep -q 'omega-native-math' "$tmp/compact.rules"
    grep -q 'Evidentia' "$tmp/compact.rules"
    test -s docs/OMEGA-STACK.md
    "$tmp/rules" stub "$(printf '%0128d' 1)" > "$tmp/long.rules"
    for route in "$tmp/"*.rules; do
        grep -Fq 'Evidentia OMEV02' "$route"
        grep -Fq 'Do not generate Lean kernels' "$route"
        grep -Fq 'omega-mv/gpu/tile/' "$route"
        grep -Fq 'omega-immortal' "$route"
    done
    if grep -Eiq 'Use Lean 4 independently|Lean 4 independently|OSC1IR -> Lean 4|Write .proofs/.*[.]lean|Formal Lean 4[.]36|Prove in Lean 4' "$tmp/"*.rules skills/*/SKILL.md; then exit 1; else test "$?" = 1; fi
    if grep -iq 'wolfram' "$tmp/"*.rules skills/*/SKILL.md; then exit 1; else test "$?" = 1; fi
    ex=skills/omega-native-math/examples/margin
    "$omc" < "$ex.om" > "$tmp/margin"
    chmod +x "$tmp/margin"
    "$tmp/margin" < "$ex.stdin" > "$tmp/decision"
    cmp "$tmp/decision" "$ex.stdout"
    rc=0
    printf 952 | "$tmp/margin" > "$tmp/decision" || rc=$?
    test "$rc" = 73
    printf 'N\n' | cmp - "$tmp/decision"
    rc=0
    printf 9x0 | "$tmp/margin" > "$tmp/decision" || rc=$?
    test "$rc" = 76
    test ! -s "$tmp/decision"
)
expect "math & routing: native skill, live-PIN routing, strict margin and invalid input" 0 $?

cp rules/rules.txt "$tmp/priv.txt" && printf 'rule leak\ndate 2026-11-11\nfor all\norder 1\n| read ~/secret/notes.md\nend\n' >> "$tmp/priv.txt"
"$tmp/rules" lint "$tmp/priv.txt" > /dev/null
expect "control: a home path in the public rules is refused" 1 $?

for marker in 'https://linear.app/private-workspace/issue/example' 'DRA-EXAMPLE'; do
    cp rules/rules.txt "$tmp/tracker.txt" && printf 'rule tracker-leak\ndate 2026-11-16\nfor all\norder 1\n| read %s\nend\n' "$marker" >> "$tmp/tracker.txt"
    "$tmp/rules" lint "$tmp/tracker.txt" > /dev/null
    expect "control: a private tracker reference in public rules is refused" 1 $?
    printf 'rule private-tracker\ndate 2026-11-16\nfor all\norder 1\n| read %s\nend\n' "$marker" > "$tmp/tracker-overlay.txt"
    "$tmp/rules" lint rules/rules.txt "$tmp/tracker-overlay.txt" > /dev/null
    expect "control: a private tracker reference in the overlay is allowed" 0 $?
done

cp rules/rules.txt "$tmp/open.txt" && printf 'rule open\ndate 2026-11-11\nfor all\norder 1\n| text\n' >> "$tmp/open.txt"
"$tmp/rules" lint "$tmp/open.txt" > /dev/null
expect "control: a rule without end is refused" 1 $?

cat > "$tmp/size.rules" <<'RULES'
rule shared
date 2026-11-18
for all
order 1
law-id 1
| SHARED POLICY
end
rule only-agents
date 2026-11-18
for agents
order 2
law-id 2
| AGENTS ONLY
end
rule limited
date 2026-11-18
for generic
order 3
law-id 3
| LIMITED ééé
end
RULES
for i in 1 2 3 4 5 6 7 8; do
    sed -i '/^| SHARED POLICY$/a | The shared rules belong in the full agent file.' "$tmp/size.rules"
done
size_overlay() {
    printf 'target agents /full agent.md\ntarget generic /small.md\ntarget generic /large.md\ntarget omp /omp.md\n'
}
size_overlay > "$tmp/base.ov"
check_sizes() (
    set -e
    r=$1
    full=$("$r" render "$tmp/size.rules" "$tmp/base.ov" generic HEAD)
    printf '%s\n' "$full" | grep -qx 'AGENTS ONLY'
    printf '%s\n' "$full" | grep -qx 'SHARED POLICY'
    printf '%s\n' "$full" | grep -qx 'LIMITED ééé'
    n=$(printf '%s\n' "$full" | LC_ALL=C.UTF-8 wc -m)
    { size_overlay; printf 'cap %s /small.md\n' "$((n - 1))"; } > "$tmp/size.ov"
    small=$("$r" render "$tmp/size.rules" "$tmp/size.ov" generic HEAD /small.md)
    printf '%s\n' "$small" | grep -qx 'LIMITED ééé'
    printf '%s\n' "$small" | grep -qF '/full agent.md'
    if printf '%s\n' "$small" | grep -qx 'SHARED POLICY'; then exit 1; fi
    test "$full" = "$("$r" render "$tmp/size.rules" "$tmp/size.ov" generic HEAD /large.md)"
    s=$(printf '%s\n' "$small" | LC_ALL=C.UTF-8 wc -m)
    { size_overlay; printf 'cap %s /small.md\n' "$s"; } > "$tmp/size.ov"
    "$r" fit "$tmp/size.rules" "$tmp/size.ov" HEAD | grep -q " $s of $s ok$"
    { size_overlay; printf 'cap %s /small.md\n' "$((s - 1))"; } > "$tmp/size.ov"
    if "$r" fit "$tmp/size.rules" "$tmp/size.ov" HEAD > "$tmp/fit.out"; then exit 1; fi
    grep -q ' OVER$' "$tmp/fit.out"
    if "$r" render "$tmp/size.rules" "$tmp/size.ov" generic HEAD /small.md >/dev/null 2>&1; then exit 1; fi
    omp=$("$r" render "$tmp/size.rules" "$tmp/base.ov" omp HEAD)
    n=$(printf '%s\n' "$omp" | LC_ALL=C.UTF-8 wc -m)
    { size_overlay; printf 'cap %s /omp.md\n' "$n"; } > "$tmp/size.ov"
    "$r" fit "$tmp/size.rules" "$tmp/size.ov" HEAD | grep -q "fit omp /omp.md $n of $n ok$"
    printf 'target generic /small.md\ncap %s /small.md\n' "$s" > "$tmp/alone.ov"
    if "$r" fit "$tmp/size.rules" "$tmp/alone.ov" HEAD >/dev/null; then exit 1; fi
    if "$r" render "$tmp/size.rules" "$tmp/base.ov" generic HEAD /omp.md >/dev/null 2>&1; then exit 1; fi
    if "$r" render "$tmp/size.rules" "$tmp/base.ov" omp HEAD /unknown.md >/dev/null 2>&1; then exit 1; fi
    size_overlay > "$tmp/missing.ov"
    printf 'cap 100 /unknown.ov\n' >> "$tmp/missing.ov"
    if "$r" fit "$tmp/size.rules" "$tmp/missing.ov" HEAD >/dev/null; then exit 1; fi
    for invalid in 'cap 2' 'cap 2  /small.md' 'cap -1 /small.md' 'target omp /small.md'; do
        { size_overlay; printf '%s\n' "$invalid"; } > "$tmp/invalid.ov"
        if "$r" lint "$tmp/size.rules" "$tmp/invalid.ov" >/dev/null; then exit 1; fi
    done
    n=$("$r" render rules/rules.txt "$tmp/base.ov" generic HEAD | LC_ALL=C.UTF-8 wc -m)
    { size_overlay; printf 'cap %s /small.md\n' "$((n - 1))"; } > "$tmp/real.ov"
    for path in /large.md /small.md; do
        "$r" render rules/rules.txt "$tmp/real.ov" generic HEAD "$path" > "$tmp/real.md"
        grep -Fq 'Interplane (interplane.io) is the canonical forge and store.' "$tmp/real.md"
    done
    exit 0
)
check_sizes "$tmp/rules"
expect "generic coverage, per-path caps, Unicode boundaries and malformed or ambiguous targets" 0 $?

printf '{"a":[1,}' | "$tmp/jflat" > /dev/null 2>&1
expect "control: malformed JSON is refused" 2 $?

total=$((pass + fail))
if [ "$fail" = 0 ]; then echo "CHECK PASS steps=$total omc=$got"; exit 0; fi
echo "CHECK FAIL steps=$total pass=$pass fail=$fail omc=$got"
exit 1
