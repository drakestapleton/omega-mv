#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# tests/om3/gate_m8.sh -- Deterministic offline-safe gate for Milestone 8
# (Three-Way Reproduction: Native OM-2 Proof + Physical Spark/Mac/RTL/GB10 + Canonical Wire Bytes)
set -eu

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$REPO_ROOT"

OMC="$REPO_ROOT/seed/out/omc"
INSPECTOR="/home/drakestapleton/.local/bin/omega-inspector"
EVIDENTIA_KERNEL="/home/drakestapleton/workspace/omega-evidentia/build/evidentia_kernel"
RECEIPT_LINT="/home/drakestapleton/workspace/omega-harness/cli/dist/receipt-lint-cli.js"

PINNED_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
PINNED_LIC_SHA="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"

EXP_OMWN_SHA="5b937cd5421fe2824d0c00526f64a6028646ddb05bb0da647514ec37c0cb9be1"
EXP_OM3C_SHA="46f673bc52d876f71628d368d746284c0be60a31af483f73a3fadff11b805dcd"
EXP_OM4C_SHA="e19ec098bdfc59fdba7c366120a5e3f65b0f188f3823a661a3225302f6be5de6"

TMPDIR_M8="$(mktemp -d /tmp/gate_m8.XXXXXX)"
cleanup() {
  rm -rf "$TMPDIR_M8"
}
trap cleanup EXIT INT TERM

echo "=== M8 Gate 1/8: Pure-OM hygiene, frozen omc & LICENSE ==="
FORBIDDEN="$(find seed/ng/om2 seed/ng/om3 seed/ng/om4 -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' \) 2>/dev/null || true)"
if [ -n "$FORBIDDEN" ]; then
  echo "FAIL: forbidden C/Python files found: $FORBIDDEN" >&2
  exit 1
fi
GOT_OMC_SHA="$(sha256sum "$OMC" | awk '{print $1}')"
if [ "$GOT_OMC_SHA" != "$PINNED_OMC_SHA" ]; then
  echo "FAIL: pinned omc SHA mismatch: got $GOT_OMC_SHA" >&2
  exit 1
fi
GOT_LIC_SHA="$(sha256sum "$REPO_ROOT/LICENSE" | awk '{print $1}')"
if [ "$GOT_LIC_SHA" != "$PINNED_LIC_SHA" ]; then
  echo "FAIL: LICENSE SHA mismatch: got $GOT_LIC_SHA" >&2
  exit 1
fi
echo "PASS [1/8]: pure-OM hygiene, pinned omc & LICENSE verified"

echo "=== M8 Gate 2/8: omega-inspector CLEAN on cost_select.om ==="
SCAN_OUT="$("$INSPECTOR" scan --strict --json seed/ng/om3/cost_select.om)"
echo "$SCAN_OUT"
echo "$SCAN_OUT" | grep -q '"verdict":"CLEAN"'
echo "$SCAN_OUT" | grep -q '"call_cycles":0'
echo "$SCAN_OUT" | grep -q '"reg_over":0'
echo "$SCAN_OUT" | grep -q '"decl_after_fn":0'
echo "$SCAN_OUT" | grep -q '"unbounded_while":0'
echo "$SCAN_OUT" | grep -q '"nested_new":0'
echo "PASS [2/8]: omega-inspector strict CLEAN"

echo "=== M8 Gate 3/8: cost_select.om compile, selftest & negative controls ==="
timeout --kill-after=10s 60s "$OMC" < seed/ng/om3/cost_select.om > "$TMPDIR_M8/cost_select"
chmod +x "$TMPDIR_M8/cost_select"
CS_OUT="$("$TMPDIR_M8/cost_select" --selftest)"
echo "$CS_OUT"
echo "$CS_OUT" | grep -q 'M8_COST_SELECT_PASS checks=7/7'

set +e
"$TMPDIR_M8/cost_select" --neg-unsafe-faster > "$TMPDIR_M8/neg_unsafe.out"
RC_UNSAFE=$?
"$TMPDIR_M8/cost_select" --neg-wire-mismatch > "$TMPDIR_M8/neg_wire.out"
RC_WIRE=$?
set -e
if [ "$RC_UNSAFE" -ne 76 ]; then
  echo "FAIL: --neg-unsafe-faster expected rc=76, got $RC_UNSAFE" >&2
  exit 1
fi
if [ "$RC_WIRE" -ne 61 ]; then
  echo "FAIL: --neg-wire-mismatch expected rc=61, got $RC_WIRE" >&2
  exit 1
fi
echo "PASS [3/8]: cost_select --selftest=0, --neg-unsafe-faster=76, --neg-wire-mismatch=61"

echo "=== M8 Gate 4/8: Way 1 Mathematical (Native OM-2 OMEV01 + Lean 4) ==="
EV_OUT="$(timeout --kill-after=10s 60s "$EVIDENTIA_KERNEL" --verify docs/evidence/om3-m2/native_witness_theorems.omev)"
echo "$EV_OUT"
echo "$EV_OUT" | grep -q 'EVIDENTIA_KERNEL_VERIFY: PASS thms=18'

LEAN_OUT="$(timeout --kill-after=10s 120s lean -DwarningAsError=true proofs/om3_om4/ThreeWayReproM8.lean)"
if grep -Eq '\bsorry\b|\badmit\b|native_decide' proofs/om3_om4/ThreeWayReproM8.lean; then
  echo "FAIL: forbidden sorry/admit/native_decide in ThreeWayReproM8.lean" >&2
  exit 1
fi
NEG_CNT="$(grep -c '^theorem neg_ctrl_' proofs/om3_om4/ThreeWayReproM8.lean)"
if [ "$NEG_CNT" -lt 5 ]; then
  echo "FAIL: expected >= 5 neg_ctrl_* theorems, got $NEG_CNT" >&2
  exit 1
fi
if echo "$LEAN_OUT" | grep -Eq 'sorryAx|Lean\.ofReduceBool|Lean\.trustCompiler'; then
  echo "FAIL: non-standard axiom detected in Lean 4 output" >&2
  exit 1
fi
echo "PASS [4/8]: Evidentia 18/18 PASS + Lean 4 ThreeWayReproM8.lean PASS (neg_ctrl=$NEG_CNT)"

echo "=== M8 Gate 5/8: Way 2A Spark AArch64 sub-64-KiB ELFs + Way 3 Canonical Wire Parity ==="
for src in \
  seed/ng/om3/m0_falsify.om \
  seed/ng/om3/witness.om \
  seed/ng/om3/rns_bigint.om \
  seed/ng/om3/om3c.om \
  seed/ng/om3/dec_witness.om \
  seed/ng/om4/cap_check.om \
  seed/ng/om4/cap_exec.om \
  seed/ng/om4/cap_bool_dist.om \
  seed/ng/om3/cost_select.om
do
  b="$(basename "$src" .om)"
  timeout --kill-after=10s 60s "$OMC" < "$src" > "$TMPDIR_M8/$b"
  chmod +x "$TMPDIR_M8/$b"
  sz="$(stat -c '%s' "$TMPDIR_M8/$b")"
  if [ "$sz" -ge 65536 ]; then
    echo "FAIL: $b ELF size $sz >= 65536 bytes" >&2
    exit 1
  fi
done

"$TMPDIR_M8/witness" --emit-omwn "$TMPDIR_M8/spark.omwn" >/dev/null
"$TMPDIR_M8/witness" --verify-omwn "$TMPDIR_M8/spark.omwn" >/dev/null
"$TMPDIR_M8/om3c" --compile-net-unit "$TMPDIR_M8/spark_opt.om" "$TMPDIR_M8/spark.om3c" >/dev/null
"$TMPDIR_M8/om3c" --verify-cert "$TMPDIR_M8/spark.om3c" >/dev/null
"$TMPDIR_M8/cap_bool_dist" --emit-om4c "$TMPDIR_M8/spark.om4c" >/dev/null
"$TMPDIR_M8/cap_exec" --verify-om4c "$TMPDIR_M8/spark.om4c" >/dev/null

SZ_OMWN="$(stat -c '%s' "$TMPDIR_M8/spark.omwn")"
SZ_OM3C="$(stat -c '%s' "$TMPDIR_M8/spark.om3c")"
SZ_OM4C="$(stat -c '%s' "$TMPDIR_M8/spark.om4c")"
if [ "$SZ_OMWN" -ne 144 ] || [ "$SZ_OM3C" -ne 96 ] || [ "$SZ_OM4C" -ne 128 ]; then
  echo "FAIL: canonical wire sizes mismatch (got $SZ_OMWN/$SZ_OM3C/$SZ_OM4C)" >&2
  exit 1
fi

SHA_OMWN="$(sha256sum "$TMPDIR_M8/spark.omwn" | awk '{print $1}')"
SHA_OM3C="$(sha256sum "$TMPDIR_M8/spark.om3c" | awk '{print $1}')"
SHA_OM4C="$(sha256sum "$TMPDIR_M8/spark.om4c" | awk '{print $1}')"
if [ "$SHA_OMWN" != "$EXP_OMWN_SHA" ] || [ "$SHA_OM3C" != "$EXP_OM3C_SHA" ] || [ "$SHA_OM4C" != "$EXP_OM4C_SHA" ]; then
  echo "FAIL: canonical wire SHA mismatch" >&2
  exit 1
fi

grep -q "$EXP_OMWN_SHA" docs/evidence/om3-m8/mac_arm64_repro.txt
grep -q "$EXP_OM3C_SHA" docs/evidence/om3-m8/mac_arm64_repro.txt
grep -q "$EXP_OM4C_SHA" docs/evidence/om3-m8/mac_arm64_repro.txt
echo "PASS [5/8]: 9/9 Spark ELFs < 64 KiB + canonical OMWN01/OM3C01/OM4C01 wire parity verified"

echo "=== M8 Gate 6/8: Way 2D Open RTL Witness Core (iverilog/verilator/yosys) ==="
IV_ERR="$(timeout --kill-after=10s 120s iverilog -g2005 -Wall -o "$TMPDIR_M8/tb_witness_core.vvp" rtl/witness_core.v rtl/tb_witness_core.v 2>&1)"
if [ -n "$IV_ERR" ]; then
  echo "FAIL: iverilog emitted warnings/errors: $IV_ERR" >&2
  exit 1
fi
VVP_OUT="$(timeout --kill-after=10s 120s vvp "$TMPDIR_M8/tb_witness_core.vvp")"
echo "$VVP_OUT"
echo "$VVP_OUT" | grep -q 'RTL_WITNESS_CORE_PASS add=OK mul3=OK pack32=OK trap75_1cyc=OK trap76_1cyc=OK'

VER_OUT="$(timeout --kill-after=10s 120s verilator --lint-only -Wall rtl/witness_core.v 2>&1)"
if [ -n "$VER_OUT" ]; then
  echo "FAIL: verilator emitted warnings/errors: $VER_OUT" >&2
  exit 1
fi

timeout --kill-after=10s 120s yosys -p "read_verilog rtl/witness_core.v; synth -top witness_core; stat" > "$TMPDIR_M8/yosys.log" 2>&1
CELLS="$(awk '/Number of cells:/ {v=$4} END {print v}' "$TMPDIR_M8/yosys.log")"
if [ -z "$CELLS" ] || [ "$CELLS" -gt 4000 ]; then
  echo "FAIL: Yosys cell count '$CELLS' exceeds 4000-cell target" >&2
  exit 1
fi
echo "PASS [6/8]: RTL iverilog/vvp 14/14 + verilator 0 warnings + yosys $CELLS <= 4000 cells (RTL_SIM_AND_OPEN_SYNTH)"

echo "=== M8 Gate 7/8: Tier separation & Mac/GB10 honest evidence checks ==="
grep -q 'RTL_SIM' docs/evidence/om3-m8/M8_THREE_WAY_MATRIX.tsv
grep -q 'OPEN_SYNTH' docs/evidence/om3-m8/M8_THREE_WAY_MATRIX.tsv
grep -q 'PHYSICAL_SPARK_AARCH64_CPU' docs/evidence/om3-m8/M8_THREE_WAY_MATRIX.tsv
grep -q 'PHYSICAL_MAC_ARM64_CPU' docs/evidence/om3-m8/M8_THREE_WAY_MATRIX.tsv
grep -q 'PHYSICAL_GB10_SM121_GPU' docs/evidence/om3-m8/M8_THREE_WAY_MATRIX.tsv
grep -q 'XID_DELTA=0' docs/evidence/om3-m8/gb10_sm121_check.txt
grep -q 'verdict: NOT_RUN' docs/evidence/om3-m8/gb10_sm121_check.txt
echo "PASS [7/8]: target tiers separated and honest Mac/GB10 logs verified"

echo "=== M8 Gate 8/8: Receipt linter, zero em/en dashes, SHA256SUMS ==="
node "$RECEIPT_LINT" docs/evidence/om3-m8/M8_RECEIPT.md

EM_EN_HITS="$(LC_ALL=C grep -rnE "$(printf '\342\200\224|\342\200\223')" \
  seed/ng/om3/cost_select.om \
  rtl/witness_core.v \
  rtl/tb_witness_core.v \
  proofs/om3_om4/ThreeWayReproM8.lean \
  tests/om3/gate_m8.sh \
  docs/evidence/om3-m8/M8_RECEIPT.md \
  docs/evidence/om3-m8/M8_THREE_WAY_MATRIX.tsv \
  docs/evidence/om3-m8/mac_arm64_repro.txt \
  docs/evidence/om3-m8/gb10_sm121_check.txt \
  docs/evidence/om3-m8/rtl_witness_core.txt \
  docs/evidence/om3-m8/lean4_axioms.txt || true)"
if [ -n "$EM_EN_HITS" ]; then
  echo "FAIL: em/en dashes detected:" >&2
  echo "$EM_EN_HITS" >&2
  exit 1
fi

shasum -a 256 -c docs/evidence/om3-m8/SHA256SUMS.txt
echo "PASS [8/8]: receipt-lint-cli.js 0 errors, 0 em/en dashes, SHA256SUMS OK"
echo "M8_GATE_PASS checks=8/8 cells=$CELLS wire_parity=3/3_BIT_EXACT"
