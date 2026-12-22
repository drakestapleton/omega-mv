#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/verify-compiler.sh -- Fail-closed compiler qualification & stamp writer.
# Runs:
#   1. gate-corpus.sh (auto-discovers real first-party build targets)
#   2. gate_diff.om   (deterministic Pure-OM-2 differential & regression suite)
#   3. gate_enc.om    (note enc: tag check + compiled AArch64 probe word checks)
#   4. core compiler suites (gate-range, gate-simd, gate-avx2, gate-fma, gate-regalloc,
#      gate-recursion, gate-params8, gate-global-view, gate-contracts-v2, gate-macos-lib on Darwin)
#   5. AIEN Crucible (gate_crucible.sh golden 3/3 + 7/7 mutants, plus 64 MiB timing check;
#      fails if BASE_OMC is set and candidate regresses >10% unless CRUCIBLE_ALLOW_REGRESS=1)
#   6. gate-uni-m1.sh (Unified Rung-6 omc M1 gate: OM-1/OM-2/diag/fmt, .omi infix, CLI flags,
#      om-mod OMMD01 seal/verify/tamper, and Rung-6 self-host fixpoint; runs when present)
#   7. gate-uni-m2.sh (Unified Rung-6 omc M2 gate: 20-col/15-col chips.tsv, direct OSC1IR v9/v10
#      round-trip/--opt/--egraph, OXIR01 v1 + physics bouncer, Tile IR + OM3C01, classic ir,
#      and Rung-6 M2 self-host fixpoint; runs when present)
#   8. gate-uni-m3.sh (Unified Rung-6 omc M3 gate: OM-3 + OM3C01, OM-4 + OM4C01 + lower-to-OM2,
#      LANG-STRAND physical units + bounded FSM -> native binary, StableHLO MLIR -> Tile IR + OM3C01,
#      parity vs standalone tools, and Rung-6 M3 self-host fixpoint; runs when present)
#   9. gate-uni-m4.sh (Unified Rung-6 omc M4 gate: wasm, stablehlo, nki, rv64 direct OSC1IR &
#      one-shot .om/.omi parity, rv64_sim + trap parity 101/102/105/107, negative controls,
#      and Rung-6 M4 self-host fixpoint; runs when present)
#  10. gate-uni-m5.sh (Unified Rung-6 omc M5 gate: sm121, sm90, intel-xe, Tile & scalar spirv,
#      wgsl, tile-a64, OMGS01 round-trip/tamper, gfx942 HSACO, negative controls, and Rung-6 M5
#      self-host fixpoint; runs when present)
#  11. gate-uni-m6.sh (Unified Rung-6 omc M6 gate: single-file mixed host+GPU compilation across
#      all 7 targets, multi-kernel files, fail-closed negative controls, mixed_gb10_m6 --host-only,
#      and Rung-6 M6 self-host fixpoint; runs when present)
# Atomically writes $(git rev-parse --git-path omc-gate-stamp) only if ALL stages pass.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OS=$(uname -s)
if [ -n "${1:-}" ]; then
  OMC="$1"
elif [ "$OS" = "Darwin" ] && [ -x "$ROOT/seed/out/omc-macos" ]; then
  OMC="$ROOT/seed/out/omc-macos"
else
  OMC="$ROOT/seed/out/omc"
fi
if [ ! -x "$OMC" ]; then
  echo "VERIFY_COMPILER FAIL missing executable: $OMC" >&2
  exit 2
fi

BASE_OMC="${BASE_OMC:-}"
TMP=$(mktemp -d "${TMPDIR:-/tmp}/omc-verify.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM
cd "$ROOT"

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

TGT_PREFIX=""
MODE="linux"
if [ "$OS" = "Darwin" ]; then
  TGT_PREFIX="target a64macos
"
  MODE="macos"
fi

# A seed rebuild also writes omc.sha256. Check the independent consumer
# pins before stamping the shipped compiler. Allow separate trial binaries.
if [ "$OS" = Linux ] && [ "$OMC" -ef seed/out/omc ]; then
  sha256sum -c seed/out/omc.sha256 native/prefetch/compiler.sha256
  pin=$(sha256_file "$OMC")
  for gate in seed/wasm/gate-irwasm.sh seed/spirv/gate-irspirv.sh; do
    [ "$(sed -n 's/^pin=//p' "$gate")" = "$pin" ] ||
      { echo "VERIFY_COMPILER FAIL stale compiler pin in $gate" >&2; exit 1; }
  done
  [ "$(sed -n 's/^OMC_PIN=//p' om/units.sh)" = "$pin" ] ||
    { echo "VERIFY_COMPILER FAIL stale compiler pin in om/units.sh" >&2; exit 1; }
  [ "$(sed -n 's/^omc //p' native/orig4/orig4.pin)" = "$pin" ] ||
    { echo "VERIFY_COMPILER FAIL stale compiler pin in native/orig4/orig4.pin" >&2; exit 1; }
fi

echo "=== [1/11] gate-corpus.sh ==="
sh seed/omc/gate-corpus.sh "$OMC"

echo "=== [2/11] gate_diff.om ==="
DIFF_BIN="$TMP/gate_diff"
{ printf '%s' "$TGT_PREFIX"; cat seed/omc/gate_diff.om; } | "$OMC" > "$DIFF_BIN"
chmod 755 "$DIFF_BIN"
mkdir -p "$TMP/diff"
"$DIFF_BIN" "$TMP/diff" "$MODE" "${DIFF_SEED:-20261218}"

diff_cnt=0
while IFS='	' read -r cname cexp; do
  [ -n "$cname" ] || continue
  csrc="$TMP/diff/$cname.om"
  cbin="$TMP/diff/$cname.bin"
  if ! "$OMC" < "$csrc" > "$cbin" 2> "$TMP/diff/$cname.err"; then
    echo "GATE_DIFF FAIL compile $cname:" >&2
    cat "$TMP/diff/$cname.err" >&2
    exit 1
  fi
  chmod 755 "$cbin"
  crc=0
  "$cbin" >/dev/null 2>&1 || crc=$?
  if [ "$crc" -ne "$cexp" ]; then
    echo "GATE_DIFF FAIL runtime $cname: got rc=$crc expected $cexp" >&2
    exit 1
  fi
  if [ -n "$BASE_OMC" ] && [ -x "$BASE_OMC" ]; then
    bbin="$TMP/diff/$cname.base"
    if "$BASE_OMC" < "$csrc" > "$bbin" 2>/dev/null; then
      chmod 755 "$bbin"
      brc=0
      "$bbin" >/dev/null 2>&1 || brc=$?
      if [ "$brc" -ne "$crc" ]; then
        echo "GATE_DIFF WARN/DIVERGE vs BASE_OMC on $cname: cand=$crc base=$brc exp=$cexp" >&2
      fi
    fi
  fi
  diff_cnt=$((diff_cnt + 1))
done < "$TMP/diff/manifest.tsv"
echo "GATE_DIFF PASS cases=$diff_cnt"

echo "=== [3/11] gate_enc.om ==="
ENC_BIN="$TMP/gate_enc"
{ printf '%s' "$TGT_PREFIX"; cat seed/omc/gate_enc.om; } | "$OMC" > "$ENC_BIN"
chmod 755 "$ENC_BIN"
"$ENC_BIN" source seed/omc/omc.om
"$ENC_BIN" probe-vf "$TMP/diff/diff_vf_probe.bin"
"$ENC_BIN" probe-vtconv "$TMP/diff/diff_vt_conv.bin"
"$ENC_BIN" probe-enhelp "$TMP/diff/diff_en_probe.bin"

echo "=== [4/11] compiler suites ==="
if [ "$OS" = "Linux" ]; then
  "$OMC" < seed/qualification/om2/gate.om > "$TMP/contracts-gate"
  chmod 755 "$TMP/contracts-gate"
  "$TMP/contracts-gate" "$OMC" "$(sha256_file "$OMC")" \
    seed/omc/contracts/contracts.cases "$TMP/contracts"
  for g in \
    seed/omc/gate-range.sh \
    seed/omc/gate-simd.sh \
    seed/omc/gate-avx2.sh \
    seed/omc/gate-fma.sh \
    seed/omc/gate-regalloc.sh \
    seed/omc/gate-recursion.sh \
    seed/omc/gate-params8.sh \
    seed/omc/gate-global-view.sh \
    seed/omc/gate-contracts-v2.sh
  do
    sh "$g" "$OMC"
  done
elif [ "$OS" = "Darwin" ] && [ -f seed/omc/gate-macos-lib.sh ]; then
  sh seed/omc/gate-macos-lib.sh "$OMC"
fi

echo "=== [5/11] AIEN Crucible (bit-exact gate + 64 MiB timing) ==="
CRUC_STATUS="SKIP"
CRUC_WALL="SKIP"
if [ -f bench/aien_crucible/gate_crucible.sh ] && [ -f bench/aien_crucible/run.sh ]; then
  sh bench/aien_crucible/gate_crucible.sh "$OMC"
  CRUC_OUT="$TMP/crucible_run.txt"
  OMC_BIN="$OMC" OMEGA_LABEL="Omega (candidate)" \
    sh bench/aien_crucible/run.sh --size 262144 --rounds 3 --only omega > "$CRUC_OUT"
  cat "$CRUC_OUT"
  CRUC_WALL=$(awk '/^EXACT[[:space:]]+Omega/{s=$0; sub(/^.*wall=[[:space:]]*/, "", s); sub(/[[:space:]].*$/, "", s); print s; exit}' "$CRUC_OUT")
  if [ -z "$CRUC_WALL" ]; then
    echo "CRUCIBLE FAIL: did not obtain EXACT 64 MiB wall time for $OMC" >&2
    exit 1
  fi
  CRUC_STATUS="PASS"
  if [ -n "$BASE_OMC" ] && [ -x "$BASE_OMC" ]; then
    BASE_OUT="$TMP/crucible_base.txt"
    OMC_BIN="$BASE_OMC" OMEGA_LABEL="Omega (base)" \
      sh bench/aien_crucible/run.sh --size 262144 --rounds 3 --only omega > "$BASE_OUT"
    cat "$BASE_OUT"
    BASE_WALL=$(awk '/^EXACT[[:space:]]+Omega/{s=$0; sub(/^.*wall=[[:space:]]*/, "", s); sub(/[[:space:]].*$/, "", s); print s; exit}' "$BASE_OUT")
    if [ -n "$BASE_WALL" ]; then
      REGRESS=$(awk -v c="$CRUC_WALL" -v b="$BASE_WALL" 'BEGIN{printf "%d", (c > b * 1.10) ? 1 : 0}')
      echo "CRUCIBLE COMPARE candidate=${CRUC_WALL}ms base=${BASE_WALL}ms"
      if [ "$REGRESS" = "1" ] && [ "${CRUCIBLE_ALLOW_REGRESS:-0}" != "1" ]; then
        echo "CRUCIBLE FAIL: >10% 64 MiB wall regression (${CRUC_WALL}ms vs base ${BASE_WALL}ms; set CRUCIBLE_ALLOW_REGRESS=1 to override)" >&2
        exit 1
      fi
    fi
  fi
fi

echo "=== [6/11] gate-uni-m1.sh ==="
UNI_M1_STATUS="SKIP"
if [ -f seed/omc/gate-uni-m1.sh ]; then
  sh seed/omc/gate-uni-m1.sh "$OMC"
  UNI_M1_STATUS="PASS"
fi

echo "=== [7/11] gate-uni-m2.sh ==="
UNI_M2_STATUS="SKIP"
if [ -f seed/omc/gate-uni-m2.sh ]; then
  sh seed/omc/gate-uni-m2.sh "$OMC"
  UNI_M2_STATUS="PASS"
fi

echo "=== [8/11] gate-uni-m3.sh ==="
UNI_M3_STATUS="SKIP"
if [ -f seed/omc/gate-uni-m3.sh ]; then
  sh seed/omc/gate-uni-m3.sh "$OMC"
  UNI_M3_STATUS="PASS"
fi

echo "=== [9/11] gate-uni-m4.sh ==="
UNI_M4_STATUS="SKIP"
if [ -f seed/omc/gate-uni-m4.sh ]; then
  sh seed/omc/gate-uni-m4.sh "$OMC"
  UNI_M4_STATUS="PASS"
fi

echo "=== [10/11] gate-uni-m5.sh ==="
UNI_M5_STATUS="SKIP"
if [ -f seed/omc/gate-uni-m5.sh ]; then
  sh seed/omc/gate-uni-m5.sh "$OMC"
  UNI_M5_STATUS="PASS"
fi

echo "=== [11/11] gate-uni-m6.sh ==="
UNI_M6_STATUS="SKIP"
if [ -f seed/omc/gate-uni-m6.sh ]; then
  sh seed/omc/gate-uni-m6.sh "$OMC"
  UNI_M6_STATUS="PASS"
fi

STAMP=$(git rev-parse --git-path omc-gate-stamp)
mkdir -p "$(dirname "$STAMP")"
OM_SHA=$(sha256_file seed/omc/omc.om)
BIN_SHA=$(sha256_file "$OMC")
TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)
TMP_STAMP="$STAMP.tmp.$$"
cat > "$TMP_STAMP" <<EOF
omc_om_sha256=$OM_SHA
omc_bin_sha256=$BIN_SHA
corpus=PASS
diff=PASS
enc=PASS
suites=PASS
crucible=$CRUC_STATUS
crucible_wall_ms=$CRUC_WALL
uni_m1=$UNI_M1_STATUS
uni_m2=$UNI_M2_STATUS
uni_m3=$UNI_M3_STATUS
uni_m4=$UNI_M4_STATUS
uni_m5=$UNI_M5_STATUS
uni_m6=$UNI_M6_STATUS
host=$OS-$(uname -m)
ts=$TS
EOF
mv -f "$TMP_STAMP" "$STAMP"
echo "VERIFY_COMPILER PASS stamp=$STAMP omc_om_sha256=$OM_SHA crucible_wall_ms=$CRUC_WALL uni_m1=$UNI_M1_STATUS uni_m2=$UNI_M2_STATUS uni_m3=$UNI_M3_STATUS uni_m4=$UNI_M4_STATUS uni_m5=$UNI_M5_STATUS uni_m6=$UNI_M6_STATUS"
