#!/bin/sh
# tools/test_stage3.sh -- Stage 3 binary law gate, prose-only rule ban, and <=8192 B routing stub verification.
# Strictly read-only with respect to /srv/aien-keep (never touches locked harness files).
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
OMC="${OMC:-$ROOT/../../seed/out/omc}"
SHA256_OM="${SHA256_OM:-$ROOT/../../seed/ng/sha256.om}"
INSP="${INSP:-$HOME/.local/bin/omega-inspector}"

[ -x "$OMC" ] || { echo "FAIL: missing omc at $OMC" >&2; exit 1; }
[ -f "$SHA256_OM" ] || { echo "FAIL: missing sha256.om at $SHA256_OM" >&2; exit 1; }

TMP="$(mktemp -d /tmp/stage3-lawgate.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

# 1. Compile pure-OM-2 tools/rules and om/law_gate
"$OMC" < "$ROOT/tools/rules.om" > "$TMP/rules"
chmod +x "$TMP/rules"
{ printf 'om2\n'; cat "$SHA256_OM" "$ROOT/om/law_gate.om"; } > "$TMP/law_gate.unit.om"
"$OMC" < "$TMP/law_gate.unit.om" > "$TMP/omega-law-gate"
chmod +x "$TMP/omega-law-gate"
echo "PASS build rules ($(stat -c%s "$TMP/rules") B) + omega-law-gate ($(stat -c%s "$TMP/omega-law-gate") B)"

# 2. Static .om hazard scan on om/law_gate.om
if [ -x "$INSP" ]; then
  "$INSP" scan "$ROOT/om/law_gate.om" --strict --json | grep -q '"verdict":"CLEAN"'
  echo "PASS scan om/law_gate.om --strict CLEAN"
fi

# 3. omega-law-gate built-in self-test + check-license + check-rules + check-source
"$TMP/omega-law-gate" self-test | grep -q "^LAW_GATE_SELFTEST_PASS"
"$TMP/omega-law-gate" check-license "$([ -f "$ROOT/LICENSE" ] && printf "%s" "$ROOT" || printf "%s" "$ROOT/../..")" | grep -q "^LAW_GATE_PASS check=license"
"$TMP/omega-law-gate" check-rules "$ROOT/rules/rules.txt" | grep -q "^LAW_GATE_PASS check=rules"
"$TMP/rules" lint "$ROOT/rules/rules.txt" | grep -q "0 findings"
"$TMP/omega-law-gate" check-source "$ROOT/tools/rules.om" | grep -q "^LAW_GATE_PASS check=source"
echo "PASS law-gate live checks on omega-harness"

# 4. Generate <=8192 B routing stub via `rules stub HEAD` and verify size + required safety floor
HEAD_SHA="$(git -C "$ROOT" rev-parse --short HEAD)"
"$TMP/rules" stub "$HEAD_SHA" > "$TMP/stub.md"
STUB_SZ="$(stat -c%s "$TMP/stub.md")"
[ "$STUB_SZ" -le 8192 ] || { echo "FAIL: stub $STUB_SZ > 8192 B" >&2; exit 1; }
"$TMP/omega-law-gate" check-stub "$TMP/stub.md" | grep -q "^LAW_GATE_PASS check=stub"
echo "PASS routing_stub size=${STUB_SZ}B (<= 8192 B) + safety floor verified"

# 5. Negative controls:
# (a) Prose-only untagged rule rejected by BOTH rules lint (rc=1) and omega-law-gate (rc=13)
cat > "$TMP/prose_only.txt" <<'EOF'
rule untagged-prose
date 2026-12-10
for all
order 99
| This prose-only rule has no law-id or boundary tag.
end
EOF
set +e; "$TMP/rules" lint "$TMP/prose_only.txt" >/dev/null 2>&1; rc1=$?; set -e
[ "$rc1" -eq 1 ] || { echo "FAIL negA rules lint prose-only rc=$rc1" >&2; exit 1; }
set +e; "$TMP/omega-law-gate" check-rules "$TMP/prose_only.txt" >/dev/null 2>&1; rc2=$?; set -e
[ "$rc2" -eq 13 ] || { echo "FAIL negA law-gate prose-only rc=$rc2" >&2; exit 1; }

# (b) Retired claude-opus-5-5 / review desk drift rejected (rc=12)
cat > "$TMP/drift.txt" <<'EOF'
rule old-review
date 2026-11-14
for all
order 23
law-id 99
| Use claude-opus-5-5 as a review desk.
end
EOF
set +e; "$TMP/omega-law-gate" check-rules "$TMP/drift.txt" >/dev/null 2>&1; rc=$?; set -e
[ "$rc" -eq 12 ] || { echo "FAIL negB drift rc=$rc" >&2; exit 1; }

# (c) Oversized stub (>8192 B) rejected (rc=14)
cp "$TMP/stub.md" "$TMP/big_stub.md"
truncate -s 8192 "$TMP/big_stub.md"
"$TMP/omega-law-gate" check-stub "$TMP/big_stub.md" | grep -q "^LAW_GATE_PASS check=stub"
printf x >> "$TMP/big_stub.md"
set +e; "$TMP/omega-law-gate" check-stub "$TMP/big_stub.md" >/dev/null 2>&1; rc=$?; set -e
[ "$rc" -eq 14 ] || { echo "FAIL negC oversized stub rc=$rc" >&2; exit 1; }

# (d) UEFI NVRAM / cron hazard rejected (rc=15)
printf 'efibootmgr -o 0001\n' > "$TMP/bad_src.sh"
set +e; "$TMP/omega-law-gate" check-source "$TMP/bad_src.sh" >/dev/null 2>&1; rc=$?; set -e
[ "$rc" -eq 15 ] || { echo "FAIL negD uefi hazard rc=$rc" >&2; exit 1; }

# (e) Tampered LICENSE rejected (rc=11)
mkdir -p "$TMP/badrepo"
echo "MIT" > "$TMP/badrepo/LICENSE"
echo "NOTICE" > "$TMP/badrepo/NOTICE"
set +e; "$TMP/omega-law-gate" check-license "$TMP/badrepo" >/dev/null 2>&1; rc=$?; set -e
[ "$rc" -eq 11 ] || { echo "FAIL negE bad license rc=$rc" >&2; exit 1; }

echo "PASS 5/5 stage3 negative controls"
echo "ALL STAGE 3 LAW-GATE & 8 KiB STUB TESTS PASS"
