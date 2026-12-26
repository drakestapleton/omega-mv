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
#      required fail-closed; fails if BASE_OMC is set and candidate regresses >5% min wall
#      unless CRUCIBLE_ALLOW_REGRESS=1)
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
#  12. gate-uni-m7.sh (Unified Rung-6 omc M7 gate: driver spark single-file host+SM121 build,
#      --disasm sm121 [--pairs], --cubin ELF64 packing, fail-closed negative controls,
#      and required Rung-6 M7 self-host fixpoint)
#  13. gate-uni-m8.sh (Unified Rung-6 omc M8 gate: --build-app empty-dir proof across VFIO,
#      Diffusion Image+Video+48kHz Sound, LLM, GPU tools, CUDA shims, IR/VM/Morph, and
#      multi-vendor AMD/Intel/SPIR-V, --inspect-cubin, --target sm103, --gpu-doctor,
#      --print-chips, all 8 drivers, negative controls, and required Rung-6 M8 self-host fixpoint)
#  14. seed/uncol/test_omega_201.sh (Omega 2.0.1 fail-closed semantic parity & atomic --out
#      differential suite across #2..#17 on a64linux, x86linux, wasm, and --sem-id)
#  15. gate-release-strict.sh (Strict Omega 2.0 empty-dir 8-gate qualification suite on Linux:
#      17 targets, 12 frontends, 8 drivers, exact 34-app roster, x86_64 QEMU + macOS Mach-O
#      with all 3 .sha256 digests, >=19 exact-rc negative controls, purity & inspector audits)
#  16. seed/uncol/diff_pipeline/run_diff_pipeline.sh (optional multi-language differential
#      gate enabled via DIFF_PIPELINE_GATE=1; suite via DIFF_PIPELINE_SUITE=quick|issue|matrix|all)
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
if [ ! -f "$OMC" ] || [ ! -x "$OMC" ]; then
  echo "VERIFY_COMPILER FAIL missing executable regular file: $OMC" >&2
  exit 2
fi

BASE_OMC="${BASE_OMC:-}"
if [ -n "$BASE_OMC" ] && { [ ! -f "$BASE_OMC" ] || [ ! -x "$BASE_OMC" ]; }; then
  echo "VERIFY_COMPILER FAIL BASE_OMC is set but not an executable regular file: $BASE_OMC" >&2
  exit 2
fi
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

hash_stdin() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum | awk '{print $1}'
  else
    shasum -a 256 | awk '{print $1}'
  fi
}

is_pos_num() {
  awk -v v="${1:-}" 'BEGIN{ if (v ~ /^[0-9]+([.][0-9]+)?$/ && (v + 0) > 0) exit 0; exit 1 }'
}

compute_composition_manifest() {
  [ -f seed/omc/omc-manifest.sh ] && [ -r seed/omc/omc-manifest.sh ] \
    || { echo "VERIFY_COMPILER FAIL missing seed/omc/omc-manifest.sh" >&2; exit 1; }
  M_OUT="$TMP/comp_manifest.out"
  bash seed/omc/omc-manifest.sh --mode worktree > "$M_OUT" \
    || { echo "VERIFY_COMPILER FAIL omc-manifest.sh --mode worktree failed" >&2; exit 1; }
  COMP_MANIFEST_SHA=$(sed -n 's/^sha256=//p' "$M_OUT" | head -n 1)
  COMP_MANIFEST_FILES=$(sed -n 's/^files=//p' "$M_OUT" | head -n 1)
  COMP_MANIFEST_SRC=$(sed -n 's/^source=//p' "$M_OUT" | head -n 1)
  if [ -z "$COMP_MANIFEST_SHA" ] || [ -z "$COMP_MANIFEST_FILES" ] || [ "$COMP_MANIFEST_SRC" != "worktree" ]; then
    echo "VERIFY_COMPILER FAIL malformed omc-manifest.sh output" >&2
    exit 1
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
# pins and all 3 host sidecars before stamping the shipped compiler.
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
  if [ -f seed/out/omc-macos ] && [ -f seed/out/omc-macos.sha256 ]; then
    [ "$(awk '{print $1; exit}' seed/out/omc-macos.sha256)" = "$(sha256_file seed/out/omc-macos)" ] ||
      { echo "VERIFY_COMPILER FAIL stale seed/out/omc-macos.sha256" >&2; exit 1; }
  fi
  if [ -f seed/out/omc-x86_64 ] && [ -f seed/out/omc-x86_64.sha256 ]; then
    [ "$(awk '{print $1; exit}' seed/out/omc-x86_64.sha256)" = "$(sha256_file seed/out/omc-x86_64)" ] ||
      { echo "VERIFY_COMPILER FAIL stale seed/out/omc-x86_64.sha256" >&2; exit 1; }
  fi
fi

echo "=== [1/15] gate-corpus.sh ==="
sh seed/omc/gate-corpus.sh "$OMC"

echo "=== [2/15] gate_diff.om ==="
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
  if [ -n "$BASE_OMC" ] && [ -f "$BASE_OMC" ] && [ -x "$BASE_OMC" ]; then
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

echo "=== [3/15] gate_enc.om ==="
ENC_BIN="$TMP/gate_enc"
{ printf '%s' "$TGT_PREFIX"; cat seed/omc/gate_enc.om; } | "$OMC" > "$ENC_BIN"
chmod 755 "$ENC_BIN"
"$ENC_BIN" source seed/omc/omc.om
"$ENC_BIN" probe-vf "$TMP/diff/diff_vf_probe.bin"
"$ENC_BIN" probe-vtconv "$TMP/diff/diff_vt_conv.bin"
"$ENC_BIN" probe-enhelp "$TMP/diff/diff_en_probe.bin"

echo "=== [4/15] compiler suites ==="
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

echo "=== [5/15] AIEN Crucible (bit-exact gate + 64 MiB timing) ==="
[ -f bench/aien_crucible/gate_crucible.sh ] && [ -f bench/aien_crucible/run.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing bench/aien_crucible/gate_crucible.sh or run.sh" >&2; exit 1; }
sh bench/aien_crucible/gate_crucible.sh "$OMC"
CRUC_OUT="$TMP/crucible_run.txt"
OMC_BIN="$OMC" OMEGA_LABEL="Omega (candidate)" \
  sh bench/aien_crucible/run.sh --size 262144 --rounds 3 --only omega > "$CRUC_OUT"
cat "$CRUC_OUT"
CRUC_WALL=$(awk '/^EXACT[[:space:]]+Omega/{s=$0; sub(/^.*wall=[[:space:]]*/, "", s); sub(/[[:space:]].*$/, "", s); print s; exit}' "$CRUC_OUT")
CRUC_MIN=$(awk '/^EXACT[[:space:]]+Omega/{s=$0; sub(/^.*min[[:space:]]+/, "", s); sub(/[,[:space:]].*$/, "", s); print s; exit}' "$CRUC_OUT")
if ! is_pos_num "$CRUC_WALL" || ! is_pos_num "$CRUC_MIN"; then
  echo "CRUCIBLE FAIL: invalid EXACT 64 MiB wall/min time for $OMC (wall=${CRUC_WALL:-empty} min=${CRUC_MIN:-empty})" >&2
  exit 1
fi
BASE_WALL=""
BASE_MIN=""
CRUC_BASE_SRC=""
if [ -n "$BASE_OMC" ]; then
  if [ ! -f "$BASE_OMC" ] || [ ! -x "$BASE_OMC" ]; then
    echo "CRUCIBLE FAIL: BASE_OMC is set but not an executable regular file: $BASE_OMC" >&2
    exit 1
  fi
  BASE_OUT="$TMP/crucible_base.txt"
  OMC_BIN="$BASE_OMC" OMEGA_LABEL="Omega (base)" \
    sh bench/aien_crucible/run.sh --size 262144 --rounds 3 --only omega > "$BASE_OUT"
  cat "$BASE_OUT"
  BASE_WALL=$(awk '/^EXACT[[:space:]]+Omega/{s=$0; sub(/^.*wall=[[:space:]]*/, "", s); sub(/[[:space:]].*$/, "", s); print s; exit}' "$BASE_OUT")
  BASE_MIN=$(awk '/^EXACT[[:space:]]+Omega/{s=$0; sub(/^.*min[[:space:]]+/, "", s); sub(/[,[:space:]].*$/, "", s); print s; exit}' "$BASE_OUT")
  if ! is_pos_num "$BASE_MIN"; then
    echo "CRUCIBLE FAIL: invalid EXACT 64 MiB baseline min time for BASE_OMC=$BASE_OMC (min=${BASE_MIN:-empty})" >&2
    exit 1
  fi
  CRUC_BASE_SRC="BASE_OMC"
else
  HIST_FILE="bench/aien_crucible/HISTORY.tsv"
  HIST_HOST="${OS}_$(uname -m)"
  if [ ! -f "$HIST_FILE" ]; then
    echo "CRUCIBLE FAIL: BASE_OMC unset and missing $HIST_FILE" >&2
    exit 1
  fi
  BASE_MIN=$(awk -F '\t' -v h="$HIST_HOST" '$3==h && $4=="262144" && $5=="omega" && $7=="EXACT" { last=$9 } END { print last }' "$HIST_FILE")
  BASE_WALL=$(awk -F '\t' -v h="$HIST_HOST" '$3==h && $4=="262144" && $5=="omega" && $7=="EXACT" { last=$8 } END { print last }' "$HIST_FILE")
  if ! is_pos_num "$BASE_MIN"; then
    echo "CRUCIBLE FAIL: no valid 64 MiB baseline for $HIST_HOST in $HIST_FILE (set executable BASE_OMC)" >&2
    exit 1
  fi
  CRUC_BASE_SRC="HISTORY.tsv:$HIST_HOST"
fi
REGRESS=$(awk -v c="$CRUC_MIN" -v b="$BASE_MIN" 'BEGIN{printf "%d", (c > b * 1.05) ? 1 : 0}')
echo "CRUCIBLE COMPARE source=${CRUC_BASE_SRC} candidate_min=${CRUC_MIN}ms base_min=${BASE_MIN}ms (wall=${CRUC_WALL}ms vs ${BASE_WALL:-n/a}ms, cap=5%)"
if [ "$REGRESS" = "1" ]; then
  if [ "${CRUCIBLE_ALLOW_REGRESS:-0}" = "1" ]; then
    echo "CRUCIBLE WARN: >5% 64 MiB min-wall regression overridden via CRUCIBLE_ALLOW_REGRESS=1 (${CRUC_MIN}ms vs base ${BASE_MIN}ms); withholding FULL_RELEASE_LINUX" >&2
    CRUC_STATUS="REGRESS_OVERRIDDEN"
  else
    echo "CRUCIBLE FAIL: >5% 64 MiB min-wall regression (${CRUC_MIN}ms vs base ${BASE_MIN}ms from ${CRUC_BASE_SRC}; cap=5%)" >&2
    exit 1
  fi
elif [ "${CRUCIBLE_ALLOW_REGRESS:-0}" = "1" ]; then
  echo "CRUCIBLE WARN: CRUCIBLE_ALLOW_REGRESS=1 set; withholding FULL_RELEASE_LINUX" >&2
  CRUC_STATUS="PASS_OVERRIDE_ENV"
else
  CRUC_STATUS="PASS"
fi

echo "=== [6/15] gate-uni-m1.sh ==="
[ -f seed/omc/gate-uni-m1.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m1.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m1.sh "$OMC"
UNI_M1_STATUS="PASS"

echo "=== [7/15] gate-uni-m2.sh ==="
[ -f seed/omc/gate-uni-m2.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m2.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m2.sh "$OMC"
UNI_M2_STATUS="PASS"

echo "=== [8/15] gate-uni-m3.sh ==="
[ -f seed/omc/gate-uni-m3.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m3.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m3.sh "$OMC"
UNI_M3_STATUS="PASS"

echo "=== [9/15] gate-uni-m4.sh ==="
[ -f seed/omc/gate-uni-m4.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m4.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m4.sh "$OMC"
UNI_M4_STATUS="PASS"

echo "=== [10/15] gate-uni-m5.sh ==="
[ -f seed/omc/gate-uni-m5.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m5.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m5.sh "$OMC"
UNI_M5_STATUS="PASS"

echo "=== [11/15] gate-uni-m6.sh ==="
[ -f seed/omc/gate-uni-m6.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m6.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m6.sh "$OMC"
UNI_M6_STATUS="PASS"

echo "=== [12/15] gate-uni-m7.sh ==="
[ -f seed/omc/gate-uni-m7.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m7.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m7.sh "$OMC" --self-host
UNI_M7_STATUS="PASS"

echo "=== [13/15] gate-uni-m8.sh ==="
[ -f seed/omc/gate-uni-m8.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m8.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m8.sh "$OMC" --self-host
UNI_M8_STATUS="PASS"

echo "=== [14/15] test_omega_201.sh ==="
[ -f seed/uncol/test_omega_201.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/uncol/test_omega_201.sh" >&2; exit 1; }
if [ "$OS" = "Linux" ]; then
  sh seed/uncol/test_omega_201.sh "$OMC"
  OMEGA_201_STATUS="PASS"
else
  OMEGA_201_STATUS="NOT_RUN_NON_LINUX"
fi

echo "=== [15/15] gate-release-strict.sh ==="
[ -f seed/omc/gate-release-strict.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-release-strict.sh" >&2; exit 1; }
if [ "$OS" = "Linux" ]; then
  if [ "$OMC" -ef seed/out/omc ] || [ -f "${OMC}.sha256" ]; then
    bash seed/omc/gate-release-strict.sh --omc "$OMC" --skip-crucible
  else
    printf '%s  %s\n' "$(sha256_file "$OMC")" "$OMC" > "$TMP/trial_omc.sha256"
    bash seed/omc/gate-release-strict.sh --omc "$OMC" --sha256-file "$TMP/trial_omc.sha256" --skip-crucible
  fi
  STRICT_STATUS="PASS"
  ALL_UNI_PASS=1
  for ust in "$UNI_M1_STATUS" "$UNI_M2_STATUS" "$UNI_M3_STATUS" "$UNI_M4_STATUS" "$UNI_M5_STATUS" "$UNI_M6_STATUS" "$UNI_M7_STATUS" "$UNI_M8_STATUS"; do
    [ "$ust" = "PASS" ] || ALL_UNI_PASS=0
  done
  if [ "$CRUC_STATUS" != "PASS" ]; then
    QUAL_SCOPE="PARTIAL_HOST_CRUCIBLE_OVERRIDE"
    VERDICT_TAG="PARTIAL_HOST"
  elif [ "$ALL_UNI_PASS" -ne 1 ] || [ "$STRICT_STATUS" != "PASS" ]; then
    QUAL_SCOPE="PARTIAL_HOST_INCOMPLETE_STAGES"
    VERDICT_TAG="PARTIAL_HOST"
  elif [ ! "$OMC" -ef seed/out/omc ]; then
    QUAL_SCOPE="PARTIAL_HOST_TRIAL_BINARY"
    VERDICT_TAG="PARTIAL_HOST"
  else
    QUAL_SCOPE="FULL_RELEASE_LINUX"
    VERDICT_TAG="PASS"
  fi
else
  STRICT_STATUS="NOT_RUN_NON_LINUX"
  QUAL_SCOPE="PARTIAL_HOST_NON_LINUX"
  VERDICT_TAG="PARTIAL_HOST"
fi

DIFF_PIPE_STATUS="NOT_RUN_OPT_IN"
if [ "${DIFF_PIPELINE_GATE:-0}" = "1" ]; then
  DIFF_PIPE_SUITE="${DIFF_PIPELINE_SUITE:-quick}"
  echo "=== [16/16] run_diff_pipeline.sh (suite=${DIFF_PIPE_SUITE}) ==="
  [ -f seed/uncol/diff_pipeline/run_diff_pipeline.sh ] \
    || { echo "VERIFY_COMPILER FAIL missing seed/uncol/diff_pipeline/run_diff_pipeline.sh" >&2; exit 1; }
  timeout 120 sh seed/uncol/diff_pipeline/run_diff_pipeline.sh \
    --omc "$OMC" --suite "$DIFF_PIPE_SUITE" --report "$TMP/diff-pipeline" --strict
  DIFF_PIPE_STATUS="PASS"
fi

compute_composition_manifest
STAMP=$(git rev-parse --git-path omc-gate-stamp)
mkdir -p "$(dirname "$STAMP")"
OM_SHA=$(sha256_file seed/omc/omc.om)
BIN_SHA=$(sha256_file "$OMC")
A64_SHA="MISSING"
MAC_SHA="MISSING"
X86_SHA="MISSING"
[ -f seed/out/omc ] && A64_SHA=$(sha256_file seed/out/omc)
[ -f seed/out/omc-macos ] && MAC_SHA=$(sha256_file seed/out/omc-macos)
[ -f seed/out/omc-x86_64 ] && X86_SHA=$(sha256_file seed/out/omc-x86_64)
TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)
TMP_STAMP="$STAMP.tmp.$$"
cat > "$TMP_STAMP" <<EOF
omc_om_sha256=$OM_SHA
omc_bin_sha256=$BIN_SHA
omc_a64_sha256=$A64_SHA
omc_macos_sha256=$MAC_SHA
omc_x86_sha256=$X86_SHA
composition_manifest_sha256=$COMP_MANIFEST_SHA
composition_manifest_files=$COMP_MANIFEST_FILES
composition_manifest_source=worktree
qualification_scope=$QUAL_SCOPE
corpus=PASS
diff=PASS
enc=PASS
suites=PASS
crucible=$CRUC_STATUS
crucible_wall_ms=$CRUC_WALL
crucible_min_ms=$CRUC_MIN
crucible_base_ms=$BASE_MIN
crucible_base_source=$CRUC_BASE_SRC
uni_m1=$UNI_M1_STATUS
uni_m2=$UNI_M2_STATUS
uni_m3=$UNI_M3_STATUS
uni_m4=$UNI_M4_STATUS
uni_m5=$UNI_M5_STATUS
uni_m6=$UNI_M6_STATUS
uni_m7=$UNI_M7_STATUS
uni_m8=$UNI_M8_STATUS
omega_201=$OMEGA_201_STATUS
strict_release=$STRICT_STATUS
diff_pipeline=$DIFF_PIPE_STATUS
host=$OS-$(uname -m)
ts=$TS
EOF
mv -f "$TMP_STAMP" "$STAMP"
echo "VERIFY_COMPILER $VERDICT_TAG stamp=$STAMP scope=$QUAL_SCOPE composition_manifest_sha256=$COMP_MANIFEST_SHA manifest_files=$COMP_MANIFEST_FILES omc_om_sha256=$OM_SHA crucible=$CRUC_STATUS crucible_wall_ms=$CRUC_WALL crucible_min_ms=$CRUC_MIN crucible_base_ms=$BASE_MIN uni_m1=$UNI_M1_STATUS uni_m2=$UNI_M2_STATUS uni_m3=$UNI_M3_STATUS uni_m4=$UNI_M4_STATUS uni_m5=$UNI_M5_STATUS uni_m6=$UNI_M6_STATUS uni_m7=$UNI_M7_STATUS uni_m8=$UNI_M8_STATUS omega_201=$OMEGA_201_STATUS strict_release=$STRICT_STATUS diff_pipeline=$DIFF_PIPE_STATUS"
