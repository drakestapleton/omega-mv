#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Host-only (ZERO GPU) Pure Seeded-OM-2 guard, hazard, and acceptance gate for qwen4-35b-nvrm.
set -eu

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
SRC="$ROOT/om/gpu/engine/qwen4_nvrm_unified.om"
BIN="$ROOT/build/omega-engine/qwen4-35b-nvrm"
TF_BENCH="$ROOT/bridge/tensorfold-omega/bench/out/tf_abba_bench"

[ -x "$OMC" ] || { echo "FAIL: omc missing at $OMC"; exit 3; }
[ -f "$SRC" ] || { echo "FAIL: engine source missing at $SRC"; exit 3; }

OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT

echo "=== [1/10] qEmitRaw register/imm guard positive + 5/5 negative controls (Pure-OM-2) ==="
{
  printf 'om2\n'
  sed -n '/^const NEG ulong /,/^fn qBraFwd /{ /^fn qBraFwd /d; p; }' "$SRC"
  cat "$ROOT/tests/qwen4_nvrm/reg_guard_test.om"
} > "$OUT/reg_guard.om"
"$OMC" < "$OUT/reg_guard.om" > "$OUT/reg_guard"
chmod +x "$OUT/reg_guard"
"$OUT/reg_guard"

echo "=== [2/10] Build Pure-OM-2 static hazard scanner + verify mutant negative controls ==="
"$OMC" < "$ROOT/tests/qwen4_nvrm/nosync_scan.om" > "$OUT/nosync_scan"
chmod +x "$OUT/nosync_scan"

cat > "$OUT/clean_sample.om" << 'EOF'
om2
fn ok_sample to void
qLit 52 0
qic 50 QZ 53 48 0 qSt
qic 0 QZ QZ QZ 0 qW1
qBar
qic 49 42 53 QZ 0 qLd
qic 0 QZ QZ QZ 0 qW0
qic 14 10 11 12 0 qAlu4
end
EOF
"$OUT/nosync_scan" "$OUT/clean_sample.om"

expect_mutant_fail() {
  name=$1
  pattern=$2
  file=$3
  set +e
  "$OUT/nosync_scan" "$file" > "$OUT/m_$name.out" 2> "$OUT/m_$name.err"
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    echo "FAIL mutant $name was NOT caught by nosync_scan"
    exit 1
  fi
  if ! grep -q "$pattern" "$OUT/m_$name.err"; then
    echo "FAIL mutant $name missing diagnostic $pattern"
    cat "$OUT/m_$name.err"
    exit 1
  fi
  echo "PASS mutant $name caught (rc=$rc, $pattern)"
}

sed 's/qic 49 42 53 QZ 0 qLd/qic 49 53 53 QZ 0 qLd/' "$OUT/clean_sample.om" > "$OUT/m_war.om"
expect_mutant_fail "op49_war" "HAZARD op49_dst_eq_addr" "$OUT/m_war.om"

sed 's/qic 49 42 53 QZ 0 qLd/qic 49 42 53 QZ 8 qLd/' "$OUT/clean_sample.om" > "$OUT/m_imm.om"
expect_mutant_fail "op49_imm" "HAZARD op49_50_nonzero_imm" "$OUT/m_imm.om"

sed 's/qic 14 10 11 12 0 qAlu4/qic 14 62 11 12 0 qAlu4/' "$OUT/clean_sample.om" > "$OUT/m_reg.om"
expect_mutant_fail "reg_ge_62" "HAZARD reg_ge_62" "$OUT/m_reg.om"

sed '/qic 0 QZ QZ QZ 0 qW1/d; /qBar/d' "$OUT/clean_sample.om" > "$OUT/m_sts.om"
expect_mutant_fail "sts_nosync" "HAZARD sts_without_sync" "$OUT/m_sts.om"

sed 's/qic 0 QZ QZ QZ 0 qW1/qic 0 QZ QZ QZ 0 qSafe/; /qBar/d' "$OUT/clean_sample.om" > "$OUT/m_qsafe.om"
expect_mutant_fail "sts_qsafe_only" "HAZARD sts_without_sync" "$OUT/m_qsafe.om"

printf 'om2\nfn bad_madreg to void\nqMadReg 10 11 12 62\nend\n' > "$OUT/m_madreg.om"
expect_mutant_fail "qmadreg_c_ge_62" "HAZARD reg_ge_62" "$OUT/m_madreg.om"

sed '0,/qLit 56 0/s//qLit 62 0/' "$SRC" > "$OUT/m_src_reg.om"
expect_mutant_fail "src_reg_ge_62" "HAZARD reg_ge_62" "$OUT/m_src_reg.om"

echo "=== [3/10] Run Pure-OM-2 static hazard scanner on qwen4_nvrm_unified.om ==="
"$OUT/nosync_scan" "$SRC"

echo "=== [4/10] Verify static binary linkage (ldd) ==="
[ -x "$BIN" ] || { echo "FAIL: binary missing at $BIN"; exit 1; }
ldd_out=$(ldd "$BIN" 2>&1 || true)
echo "$ldd_out"
printf '%s\n' "$ldd_out" | grep -q "not a dynamic executable"

echo "=== [5/10] Run Arboris host bugfix gate ==="
sh "$ROOT/tests/arboris/bugfix-gate.sh"

echo "=== [6/10] Run TensorFold-Omega ABI v2 & tf_abba_bench self/mutate tests ==="
sh "$ROOT/bridge/tensorfold-omega/gate_tf_omega.sh"
# A fresh clone has no built bench, so build the one this step checks.
mkdir -p "$(dirname "$TF_BENCH")"
"$OMC" < "$ROOT/bridge/tensorfold-omega/bench/tf_abba_bench.om" > "$TF_BENCH"
chmod +x "$TF_BENCH"
"$TF_BENCH" --self-test
"$TF_BENCH" --mutate-test

echo "=== [7/10] Run zero-disk-secrets hygiene gate ==="
"$ROOT/tests/gates/run.sh" zero-disk-secrets

echo "=== [8/10] Run stand-in HTTP disconnect, half-close, interleaving & KV pressure gate ==="
sh "$ROOT/tests/qwen4_nvrm/build_mock_serve.sh" "$OUT/mock_qwen4_serve"
MOCK_PORT=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')
sh "$ROOT/tests/qwen4_nvrm/serve_socket_test.sh" "$OUT/mock_qwen4_serve" "$MOCK_PORT" socket

echo "=== [9/10] Run Pure-OM-2 KV memory budget alarm (<32 GB) & slot layout disjointness test ==="
{
  sed -n '1,/^fn engPrint /{ /^fn engPrint /d; p; }' "$ROOT/tests/qwen4_nvrm/mock_qwen4_core.om"
  sed -n '/^const Q4_PFX_SLOTS /,/^text q4MsgPfxNl /{ p; }' "$SRC"
  sed -n '/^text kbMsgPlan /,/^fn kbPrintU /{ /^fn kbPrintU /d; p; }' "$ROOT/tests/qwen4_nvrm/kv_budget_test.om"
  sed -n '/^fn engPrint /,$p' "$ROOT/tests/qwen4_nvrm/mock_qwen4_core.om"
  sed -n '/^fn q4KvInitLayout /,/^fn q4PfxInvalidateAll /{ /^fn q4PfxInvalidateAll /d; p; }' "$SRC"
  sed -n '/^fn kbPrintU /,$p' "$ROOT/tests/qwen4_nvrm/kv_budget_test.om"
} > "$OUT/kv_budget_test.om"
"$OMC" < "$OUT/kv_budget_test.om" > "$OUT/kv_budget_test"
chmod +x "$OUT/kv_budget_test"
"$OUT/kv_budget_test"

echo "=== [10/10] Run Pure-OM-2 KV piecewise lifecycle + negative-control test ==="
{
  sed -n '1,/^fn engPrint /{ /^fn engPrint /d; p; }' "$ROOT/tests/qwen4_nvrm/mock_qwen4_core.om"
  sed -n '/^const Q4_PFX_SLOTS /,/^text q4MsgPfxNl /{ p; }' "$SRC"
  sed -n '/^text kpFail /,/^fn kpErr /{ /^fn kpErr /d; p; }' "$ROOT/tests/qwen4_nvrm/kv_piece_test.om"
  sed -n '/^fn engPrint /,$p' "$ROOT/tests/qwen4_nvrm/mock_qwen4_core.om"
  sed -n '/^fn q4KvInitLayout /,/^fn q4PfxSaveAbort /{ /^fn q4PfxSaveAbort /d; p; }' "$SRC"
  sed -n '/^fn kpErr /,$p' "$ROOT/tests/qwen4_nvrm/kv_piece_test.om"
} > "$OUT/kv_piece_test.om"
"$OMC" < "$OUT/kv_piece_test.om" > "$OUT/kv_piece_test"
chmod +x "$OUT/kv_piece_test"
"$OUT/kv_piece_test"

echo "QWEN4_NVRM_HOST_GATE_PASS"
