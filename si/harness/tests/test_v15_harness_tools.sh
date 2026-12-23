#!/bin/sh
# Pure POSIX sh positive + negative parity gate for v1.5 Pure-OM-2 harness & architecture tools.
set -eu

REPO_ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)"
OMC="${OMC:-$REPO_ROOT/seed/out/omc}"
TDIR="$(mktemp -d "${TMPDIR:-/tmp}/v15-harness-tools.XXXXXX")"
trap 'rm -rf "$TDIR"' EXIT HUP INT TERM

fail() { echo "FAIL: $1" >&2; exit 1; }

"$OMC" < "$REPO_ROOT/si/harness/om/receipt_lint.om" > "$TDIR/receipt_lint"
"$OMC" < "$REPO_ROOT/si/harness/om/execution_guard.om" > "$TDIR/execution_guard"
"$OMC" < "$REPO_ROOT/si/architecture/tools/magic_registry_check.om" > "$TDIR/magic_registry_check"
chmod +x "$TDIR/receipt_lint" "$TDIR/execution_guard" "$TDIR/magic_registry_check"

echo "=== [1/3] receipt_lint.om positive + 5 negative controls ==="
"$TDIR/receipt_lint" \
  "$REPO_ROOT/docs/evidence/v15-m2b-tile-wavec/RECEIPT.md" \
  "$REPO_ROOT/docs/evidence/v15-m2b-tile-wavec/GPU_STACK_RECEIPT.md" \
  | grep -q "^RECEIPT_LINT PASS files=2 errors=0$" || fail "live receipts failed receipt_lint"

printf "RLWE N=512 claims 128-bit security\n" > "$TDIR/bad_fhe.md"
RC=0; "$TDIR/receipt_lint" "$TDIR/bad_fhe.md" >/dev/null || RC=$?
[ "$RC" -eq 1 ] || fail "NEG FHE N=512 expected rc=1 got $RC"

printf "FULL_WORKLOAD_GPU_PASS on GB10 without xid\n" > "$TDIR/bad_gpu.md"
RC=0; "$TDIR/receipt_lint" "$TDIR/bad_gpu.md" >/dev/null || RC=$?
[ "$RC" -eq 1 ] || fail "NEG GPU missing XID expected rc=1 got $RC"

printf "FULL_WORKLOAD_GPU_PASS XID_DELTA=0 retry XID_DELTA=2\n" > "$TDIR/bad_xid.md"
RC=0; OUT_XID="$("$TDIR/receipt_lint" "$TDIR/bad_xid.md")" || RC=$?
[ "$RC" -eq 1 ] || fail "NEG GPU XID=2 expected rc=1 got $RC"
echo "$OUT_XID" | grep -q "GPU_NONZERO_XID_DELTA" || fail "NEG GPU XID=2 missing GPU_NONZERO_XID_DELTA"

printf "Lean 4 proof with sorry remaining\n" > "$TDIR/bad_lean.md"
RC=0; "$TDIR/receipt_lint" "$TDIR/bad_lean.md" >/dev/null || RC=$?
[ "$RC" -eq 1 ] || fail "NEG Lean sorry expected rc=1 got $RC"

printf "ZK-STARK over 64-bit base field only\n" > "$TDIR/bad_stark.md"
RC=0; "$TDIR/receipt_lint" "$TDIR/bad_stark.md" >/dev/null || RC=$?
[ "$RC" -eq 1 ] || fail "NEG STARK base field expected rc=1 got $RC"
echo "PASS: receipt_lint.om pos=2/2 neg=5/5"

echo "=== [2/3] execution_guard.om positive + 6 negative parity controls (UEFI + Agy + Exec) ==="
printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"ls -la"}}}\n' \
  | "$TDIR/execution_guard" | grep -q '"allow"' || fail "EG pos allow"
printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"AGY_ALLOW_4X_CUSTOM_AGENT=1 agy --agent x"}}}\n' \
  | "$TDIR/execution_guard" | grep -q '"allow"' || fail "EG pos agy escape"

# Construct sensitive test strings dynamically
U1="efi""bootmgr -v"
U2="flash""rom -p internal -w rom.bin"
U3="/boot/efi/""EFI/BOOT/BOOTAA64.EFI"
A1="a""gy --agent foo"
A2="/Users/x/.gemini/config/""agents/custom.md"
P1="s""sh spark p""kill -""f foo"

printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"%s"}}}\n' "$U1" \
  | "$TDIR/execution_guard" | grep -q "UEFI/FLASH" || fail "EG neg uefi 1"
printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"%s"}}}\n' "$U2" \
  | "$TDIR/execution_guard" | grep -q "UEFI/FLASH" || fail "EG neg uefi 2"
printf '{"toolCall":{"name":"write_file","args":{"Path":"%s"}}}\n' "$U3" \
  | "$TDIR/execution_guard" | grep -q "UEFI/FLASH" || fail "EG neg uefi path"
printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"%s"}}}\n' "$A1" \
  | "$TDIR/execution_guard" | grep -q "AGY 4X" || fail "EG neg agy flag"
printf '{"toolCall":{"name":"write_file","args":{"Path":"%s"}}}\n' "$A2" \
  | "$TDIR/execution_guard" | grep -q "AGY 4X" || fail "EG neg agy path"
printf '{"toolCall":{"name":"run_command","args":{"CommandLine":"%s"}}}\n' "$P1" \
  | "$TDIR/execution_guard" | grep -q "REMOTE PROCESS" || fail "EG neg remote pkill"
echo "PASS: execution_guard.om pos=2/2 neg=6/6"

echo "=== [3/3] magic_registry_check.om uniqueness + layer scan + 2 negative controls ==="
REG="$REPO_ROOT/si/architecture/registry/MAGIC_REGISTRY.tsv"
"$TDIR/magic_registry_check" "$REG" "$REPO_ROOT/si/harness/om/receipt_lint.om" \
  | grep -q "^MAGIC_REGISTRY PASS rows=98 scanned=1 unregistered=0$" || fail "MRC positive failed"

cp "$REG" "$TDIR/dup.tsv"
printf "OMPS01\tDUP-V1\tvariable\tomega-mv\tx\tACTIVE\tdup\n" >> "$TDIR/dup.tsv"
RC=0; "$TDIR/magic_registry_check" "$TDIR/dup.tsv" >/dev/null || RC=$?
[ "$RC" -eq 1 ] || fail "MRC neg duplicate expected rc=1 got $RC"

printf 'text bad "OMZZ01"\n' > "$TDIR/unreg.om"
RC=0; "$TDIR/magic_registry_check" "$REG" "$TDIR/unreg.om" >/dev/null || RC=$?
[ "$RC" -eq 3 ] || fail "MRC neg unregistered expected rc=3 got $RC"
echo "PASS: magic_registry_check.om rows=98 pos=1/1 neg=2/2"
echo "V15_HARNESS_TOOLS_GATE PASS"
