#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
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

echo "=== [1/7] qEmitRaw register/imm guard positive + 5/5 negative controls (Pure-OM-2) ==="
{
  printf 'om2\n'
  sed -n '/^const NEG ulong /,/^fn qBraFwd /{ /^fn qBraFwd /d; p; }' "$SRC"
  cat "$ROOT/tests/qwen4_nvrm/reg_guard_test.om"
} > "$OUT/reg_guard.om"
"$OMC" < "$OUT/reg_guard.om" > "$OUT/reg_guard"
chmod +x "$OUT/reg_guard"
"$OUT/reg_guard"

echo "=== [2/7] Build Pure-OM-2 static hazard scanner + verify mutant negative controls ==="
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

echo "=== [3/7] Run Pure-OM-2 static hazard scanner on qwen4_nvrm_unified.om ==="
"$OUT/nosync_scan" "$SRC"

echo "=== [4/7] Verify static binary linkage (ldd) ==="
[ -x "$BIN" ] || { echo "FAIL: binary missing at $BIN"; exit 1; }
ldd_out=$(ldd "$BIN" 2>&1 || true)
echo "$ldd_out"
printf '%s\n' "$ldd_out" | grep -q "not a dynamic executable"

echo "=== [5/7] Run Arboris host bugfix gate ==="
sh "$ROOT/tests/arboris/bugfix-gate.sh"

echo "=== [6/7] Run TensorFold-Omega ABI v2 & tf_abba_bench self/mutate tests ==="
sh "$ROOT/bridge/tensorfold-omega/gate_tf_omega.sh"
"$TF_BENCH" --self-test
"$TF_BENCH" --mutate-test

echo "=== [7/7] Run zero-disk-secrets hygiene gate ==="
"$ROOT/tests/gates/run.sh" zero-disk-secrets

echo "QWEN4_NVRM_HOST_GATE_PASS"
