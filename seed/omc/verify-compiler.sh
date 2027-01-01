#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/verify-compiler.sh -- Fail-closed compiler qualification & stamp writer.
# Runs:
#   1. gate-corpus.sh (auto-discovers real first-party build targets)
#   2. gate_diff.om   (deterministic Pure-OM-2 differential & regression suite)
#   3. gate_enc.om    (note enc: tag check + compiled AArch64 probe word checks)
#   4. core compiler suites (gate-range, gate-simd, gate-avx2, gate-fma, gate-regalloc,
#      gate-recursion, gate-params8, gate-global-view, gate-contracts-v2, gate-inline-float,
#      gate-inline-cond, gate-flag-loop, gate-ensures-result,
#      gate-silent-failure,
#      gate-cross (the same programs through the x86-64 and the Arm compiler: both must give the known answer),
#      gate-macos-lib on Darwin)
#   5. AIEN Crucible (gate_crucible.sh golden 3/3 + 7/7 mutants, plus 64 MiB timing check;
#      required fail-closed; fails on a >5% regression unless CRUCIBLE_ALLOW_REGRESS=1).
#      With BASE_OMC set, gate_speed.om alternates candidate and baseline for 21 pairs and
#      judges the median pair ratio. Without it, the candidate min is compared to HISTORY.tsv.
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
#      --print-chips, all 10 drivers, negative controls, and required Rung-6 M8 self-host fixpoint)
#  14. gate-archive.sh (dedup, OMDS01 and OMK01 positive and negative controls)
#  15. seed/uncol/test_omega_201.sh (Omega 2.0.1 fail-closed semantic parity & atomic --out
#      differential suite across #2..#17 on a64linux, x86linux, wasm, and --sem-id)
#  16. gate-release-strict.sh (Strict Omega 2.0 empty-dir 8-gate qualification suite on Linux:
#      18 targets, 12 internal modes, 10 drivers, exact app roster, x86_64 QEMU + macOS Mach-O
#      with all 3 .sha256 digests, >=19 exact-rc negative controls, purity & inspector audits)
#  17. seed/uncol/diff_pipeline/run_diff_pipeline.sh (optional multi-language differential
#      gate enabled via DIFF_PIPELINE_GATE=1; suite via DIFF_PIPELINE_SUITE=quick|issue|matrix|all)
# Atomically writes $(git rev-parse --git-path omc-gate-stamp) only if ALL stages pass.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OS=$(uname -s)

# Keep receipts separate per worktree and per attempt. Retire the previous
# pass before preflight so even an early failure cannot leave it active.
GIT_DIR_ABS=$(git -C "$ROOT" rev-parse --absolute-git-dir)
STAMP="$GIT_DIR_ABS/omc-gate-stamp"
RUNS="$GIT_DIR_ABS/omc-gate-runs"
mkdir -p "$RUNS"
RUN=$(mktemp -d "$RUNS/$(date -u +%Y%m%dT%H%M%SZ).XXXXXXXX")
RUN_ID=${RUN##*/}
printf '%s\n' "$RUN_ID" > "$RUN/next"
mv -f "$RUN/next" "$RUNS/latest"
if [ -f "$STAMP" ]; then mv "$STAMP" "$RUN/previous"; fi
REV=$(git -C "$ROOT" rev-parse --verify -q HEAD || echo UNBORN)
printf 'run_id=%s\nrevision=%s\nhost=%s\n' "$RUN_ID" "$REV" "$OS-$(uname -m)" > "$RUN/start"
echo "VERIFY_COMPILER START run_id=$RUN_ID revision=$REV"
trap 'rc=$?; printf "%s\n" "$rc" > "$RUN/exit"; exit "$rc"' EXIT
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
trap 'rc=$?; printf "%s\n" "$rc" > "$RUN/exit"; rm -rf "$TMP"; exit "$rc"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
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

# Refuse to stamp a different set of inputs if a file changes during the gates.
START_BIN_SHA=$(sha256_file "$OMC")
START_BASE_SHA=NONE
if [ -n "$BASE_OMC" ]; then START_BASE_SHA=$(sha256_file "$BASE_OMC"); fi
printf 'omc_bin_sha256=%s\nbase_bin_sha256=%s\n' "$START_BIN_SHA" "$START_BASE_SHA" >> "$RUN/start"
compute_composition_manifest
START_MANIFEST_SHA="$COMP_MANIFEST_SHA"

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

# Verify the actual NG consumer before qualifying either a trial or a
# shipped compiler. Everything, including joined sources, stays in scratch.
if [ "$OS" = Linux ]; then
  "$OMC" < seed/ng/tests/ngbuild/gate.om > "$TMP/ngbuild-gate"
  chmod 755 "$TMP/ngbuild-gate"
  "$TMP/ngbuild-gate" "$OMC" "$TMP/birth" || {
    if [ -f "$TMP/birth/err" ]; then head -c 512 "$TMP/birth/err" >&2; fi
    echo "VERIFY_COMPILER FAIL ngbuild bootstrap (check seed/ng/ngbuild.units and seed/ng/ng.units)" >&2
    exit 1
  }
fi
for list in seed/ng/*.units; do
  tracked=$(git ls-files -- ":(literal)$list")
  [ -n "$tracked" ] || continue
  if [ "$OS" = Linux ]; then
    tool="$TMP/${list##*/}.bin"
    if ! "$TMP/birth/ngbuild" build "$OMC" "$list" "$tool" || [ ! -s "$tool" ]; then
      echo "VERIFY_COMPILER FAIL NG tool build: $list" >&2
      exit 1
    fi
  else
    # ngbuild uses Linux process primitives. shasum needs two spaces.
    sed 's/ /  /' "$list" > "$TMP/ng.check"
    shasum -a 256 --strict -c -s "$TMP/ng.check" || {
      echo "VERIFY_COMPILER FAIL NG source pins: $list" >&2
      exit 1
    }
  fi
done
NG_TOOLS_STATUS=NOT_RUN_NON_LINUX
if [ "$OS" = Linux ]; then NG_TOOLS_STATUS=PASS; fi

echo "=== [1/16] gate-corpus.sh ==="
sh seed/omc/gate-corpus.sh "$OMC"

echo "=== [2/16] gate_diff.om ==="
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

echo "=== [3/16] gate_enc.om ==="
ENC_BIN="$TMP/gate_enc"
{ printf '%s' "$TGT_PREFIX"; cat seed/omc/gate_enc.om; } | "$OMC" > "$ENC_BIN"
chmod 755 "$ENC_BIN"
"$ENC_BIN" source seed/omc/omc.om
"$ENC_BIN" probe-vf "$TMP/diff/diff_vf_probe.bin"
"$ENC_BIN" probe-vtconv "$TMP/diff/diff_vt_conv.bin"
"$ENC_BIN" probe-enhelp "$TMP/diff/diff_en_probe.bin"

echo "=== [4/16] compiler suites ==="
if [ "$OS" = "Linux" ]; then
  "$OMC" < seed/qualification/om2/gate.om > "$TMP/contracts-gate"
  chmod 755 "$TMP/contracts-gate"
  "$TMP/contracts-gate" "$OMC" "$(sha256_file "$OMC")" \
    seed/omc/contracts/contracts.cases "$TMP/contracts"
  for g in \
    seed/omc/gate-range.sh \
    seed/omc/gate-simd.sh \
    seed/omc/gate-avx2.sh \
    seed/omc/gate-simd-tier1.sh \
    seed/omc/gate-fma.sh \
    seed/omc/gate-regalloc.sh \
    seed/omc/gate-scrub-calls.sh \
    seed/omc/gate-recursion.sh \
    seed/omc/gate-params8.sh \
    seed/omc/gate-global-view.sh \
    seed/omc/gate-contracts-v2.sh \
    seed/omc/gate-inline-float.sh \
    seed/omc/gate-inline-cond.sh \
    seed/omc/gate-flag-loop.sh \
    seed/omc/gate-ensures-result.sh \
    seed/omc/gate-silent-failure.sh \
    seed/omc/gate-cross.sh
  do
    sh "$g" "$OMC"
  done
elif [ "$OS" = "Darwin" ] && [ -f seed/omc/gate-macos-lib.sh ]; then
  sh seed/omc/gate-macos-lib.sh "$OMC"
  sh seed/omc/gate-inline-float.sh "$OMC"
fi

echo "=== [5/16] AIEN Crucible (bit-exact gate + 64 MiB timing) ==="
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
CRUC_DELTA="NOT_RUN"
CRUC_BASE_SRC=""
if [ -n "$BASE_OMC" ]; then
  if [ ! -f "$BASE_OMC" ] || [ ! -x "$BASE_OMC" ]; then
    echo "CRUCIBLE FAIL: BASE_OMC is set but not an executable regular file: $BASE_OMC" >&2
    exit 1
  fi
  SPEED_OS=linux
  [ "$OS" = "Darwin" ] && SPEED_OS=macos
  # The baseline compiler builds the timer, so the compiler under test does not judge itself.
  if ! { printf '%s' "$TGT_PREFIX"; cat seed/omc/gate_speed.om "seed/omc/gate_speed_$SPEED_OS.om"; } |
       "$BASE_OMC" > "$TMP/gate_speed"; then
    echo "CRUCIBLE FAIL: BASE_OMC could not build gate_speed" >&2
    exit 1
  fi
  if ! { printf '%s' "$TGT_PREFIX"; cat bench/aien_crucible/omega/crucible.om; } |
       "$BASE_OMC" > "$TMP/crucible_base"; then
    echo "CRUCIBLE FAIL: BASE_OMC could not build the Crucible baseline" >&2
    exit 1
  fi
  { printf '%s' "$TGT_PREFIX"; cat bench/aien_crucible/omega/crucible.om; } | "$OMC" > "$TMP/crucible_cand"
  chmod 755 "$TMP/gate_speed" "$TMP/crucible_base" "$TMP/crucible_cand"
  speed_rc=0
  "$TMP/gate_speed" "$TMP/crucible_cand" "$TMP/crucible_base" 262144 \
    bench/aien_crucible/expect/262144.txt "$TMP/speed.out" 21 50 > "$TMP/speed.txt" || speed_rc=$?
  cat "$TMP/speed.txt"
  CRUC_DELTA=$(sed -n 's/^SPEED RESULT .* median_delta_permille=\(-\{0,1\}[0-9]*\) .*/\1/p' "$TMP/speed.txt")
  BASE_MIN=$(awk '/^SPEED RESULT /{for(i=1;i<=NF;i++) if(sub(/^min_base_us=/,"",$i)) printf "%.2f", $i/1000}' "$TMP/speed.txt")
  if [ "$speed_rc" -gt 1 ] || [ -z "$CRUC_DELTA" ] || ! is_pos_num "$BASE_MIN"; then
    echo "CRUCIBLE FAIL: speed comparison did not complete (rc=$speed_rc)" >&2
    exit 1
  fi
  REGRESS="$speed_rc"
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
if [ "$CRUC_BASE_SRC" != "BASE_OMC" ]; then
  REGRESS=$(awk -v c="$CRUC_MIN" -v b="$BASE_MIN" 'BEGIN{printf "%d", (c > b * 1.05) ? 1 : 0}')
fi
echo "CRUCIBLE COMPARE source=${CRUC_BASE_SRC} candidate_min=${CRUC_MIN}ms base_min=${BASE_MIN}ms paired_delta_permille=${CRUC_DELTA} (wall=${CRUC_WALL}ms vs ${BASE_WALL:-n/a}ms, cap=5%)"
if [ "$REGRESS" = "1" ]; then
  if [ "${CRUCIBLE_ALLOW_REGRESS:-0}" = "1" ]; then
    echo "CRUCIBLE WARN: >5% 64 MiB regression overridden via CRUCIBLE_ALLOW_REGRESS=1 (${CRUC_MIN}ms vs base ${BASE_MIN}ms); withholding FULL_RELEASE_LINUX" >&2
    CRUC_STATUS="REGRESS_OVERRIDDEN"
  else
    echo "CRUCIBLE FAIL: >5% 64 MiB regression (${CRUC_MIN}ms vs base ${BASE_MIN}ms from ${CRUC_BASE_SRC}; cap=5%)" >&2
    exit 1
  fi
elif [ "${CRUCIBLE_ALLOW_REGRESS:-0}" = "1" ]; then
  echo "CRUCIBLE WARN: CRUCIBLE_ALLOW_REGRESS=1 set; withholding FULL_RELEASE_LINUX" >&2
  CRUC_STATUS="PASS_OVERRIDE_ENV"
else
  CRUC_STATUS="PASS"
fi

echo "=== [6/16] gate-uni-m1.sh ==="
[ -f seed/omc/gate-uni-m1.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m1.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m1.sh "$OMC"
UNI_M1_STATUS="PASS"

echo "=== [7/16] gate-uni-m2.sh ==="
[ -f seed/omc/gate-uni-m2.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m2.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m2.sh "$OMC"
UNI_M2_STATUS="PASS"

echo "=== [8/16] gate-uni-m3.sh ==="
[ -f seed/omc/gate-uni-m3.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m3.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m3.sh "$OMC"
UNI_M3_STATUS="PASS"

echo "=== [9/16] gate-uni-m4.sh ==="
[ -f seed/omc/gate-uni-m4.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m4.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m4.sh "$OMC"
UNI_M4_STATUS="PASS"

echo "=== [10/16] gate-uni-m5.sh ==="
[ -f seed/omc/gate-uni-m5.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m5.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m5.sh "$OMC"
UNI_M5_STATUS="PASS"

echo "=== [11/16] gate-uni-m6.sh ==="
[ -f seed/omc/gate-uni-m6.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m6.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m6.sh "$OMC"
UNI_M6_STATUS="PASS"

echo "=== [12/16] gate-uni-m7.sh ==="
[ -f seed/omc/gate-uni-m7.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m7.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m7.sh "$OMC" --self-host
UNI_M7_STATUS="PASS"

echo "=== [13/17] gate-uni-m8.sh ==="
[ -f seed/omc/gate-uni-m8.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m8.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m8.sh "$OMC" --self-host --match-compiler
UNI_M8_STATUS="PASS"

echo "=== [14/17] gate-uni-m9.sh ==="
[ -f seed/omc/gate-uni-m9.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-uni-m9.sh" >&2; exit 1; }
sh seed/omc/gate-uni-m9.sh "$OMC"
UNI_M9_STATUS="PASS"

echo "=== [15/17] gate-archive.sh ==="
[ -f seed/omc/gate-archive.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-archive.sh" >&2; exit 1; }
sh seed/omc/gate-archive.sh "$OMC"
ARCHIVE_STATUS="PASS"
echo "=== [16/17] test_omega_201.sh ==="
[ -f seed/uncol/test_omega_201.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/uncol/test_omega_201.sh" >&2; exit 1; }
if [ "$OS" = "Linux" ]; then
  sh seed/uncol/test_omega_201.sh "$OMC"
  OMEGA_201_STATUS="PASS"
else
  OMEGA_201_STATUS="NOT_RUN_NON_LINUX"
fi

echo "=== [17/17] gate-release-strict.sh ==="
[ -f seed/omc/gate-release-strict.sh ] \
  || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-release-strict.sh" >&2; exit 1; }
if [ "$OS" = "Linux" ]; then
  if [ "$OMC" -ef seed/out/omc ]; then
    bash seed/omc/gate-release-strict.sh --omc "$OMC" --skip-crucible
  else
    # A trial can change the app catalog before the shipped hosts are rebuilt.
    # Generate both companions from this checkout and keep the strict host tests.
    "$OMC" --target a64linux --out "$TMP/trial-compose" < seed/omc/uni/omc_compose.om
    for host in x86linux a64macos; do
      "$TMP/trial-compose" --manifest seed/omc/uni/omc-uni.units --target "$host" --out "$TMP/$host.om"
      "$OMC" --target "$host" --out "$TMP/$host" < "$TMP/$host.om"
      printf '%s  %s\n' "$(sha256_file "$TMP/$host")" "$TMP/$host" > "$TMP/$host.sha256"
    done
    trial_sha="${OMC}.sha256"
    if [ ! -f "$trial_sha" ]; then
      trial_sha="$TMP/trial_omc.sha256"
      printf '%s  %s\n' "$(sha256_file "$OMC")" "$OMC" > "$trial_sha"
    fi
    bash seed/omc/gate-release-strict.sh --omc "$OMC" --sha256-file "$trial_sha" \
      --x86 "$TMP/x86linux" --macos "$TMP/a64macos" --skip-crucible
  fi
  STRICT_STATUS="PASS"
  ALL_UNI_PASS=1
  for ust in "$UNI_M1_STATUS" "$UNI_M2_STATUS" "$UNI_M3_STATUS" "$UNI_M4_STATUS" "$UNI_M5_STATUS" "$UNI_M6_STATUS" "$UNI_M7_STATUS" "$UNI_M8_STATUS" "$UNI_M9_STATUS"; do
    [ "$ust" = "PASS" ] || ALL_UNI_PASS=0
  done
  if [ "$CRUC_STATUS" != "PASS" ]; then
    QUAL_SCOPE="PARTIAL_HOST_CRUCIBLE_OVERRIDE"
    VERDICT_TAG="PARTIAL_HOST"
  elif [ "$ALL_UNI_PASS" -ne 1 ] || [ "$ARCHIVE_STATUS" != "PASS" ] || [ "$STRICT_STATUS" != "PASS" ]; then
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
  echo "=== [17/17] run_diff_pipeline.sh (suite=${DIFF_PIPE_SUITE}) ==="
  [ -f seed/uncol/diff_pipeline/run_diff_pipeline.sh ] \
    || { echo "VERIFY_COMPILER FAIL missing seed/uncol/diff_pipeline/run_diff_pipeline.sh" >&2; exit 1; }
  timeout 120 sh seed/uncol/diff_pipeline/run_diff_pipeline.sh \
    --omc "$OMC" --suite "$DIFF_PIPE_SUITE" --report "$TMP/diff-pipeline" --strict
  DIFF_PIPE_STATUS="PASS"
fi

compute_composition_manifest
[ "$START_MANIFEST_SHA" = "$COMP_MANIFEST_SHA" ] ||
  { echo "VERIFY_COMPILER FAIL inputs changed during verification" >&2; exit 1; }
OM_SHA=$(sha256_file seed/omc/omc.om)
BIN_SHA=$(sha256_file "$OMC")
[ "$BIN_SHA" = "$START_BIN_SHA" ] ||
  { echo "VERIFY_COMPILER FAIL candidate changed during verification" >&2; exit 1; }
if [ -n "$BASE_OMC" ] && [ "$(sha256_file "$BASE_OMC")" != "$START_BASE_SHA" ]; then
  echo "VERIFY_COMPILER FAIL baseline changed during verification" >&2
  exit 1
fi
A64_SHA="MISSING"
MAC_SHA="MISSING"
X86_SHA="MISSING"
[ -f seed/out/omc ] && A64_SHA=$(sha256_file seed/out/omc)
[ -f seed/out/omc-macos ] && MAC_SHA=$(sha256_file seed/out/omc-macos)
[ -f seed/out/omc-x86_64 ] && X86_SHA=$(sha256_file seed/out/omc-x86_64)
TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)
cat > "$RUN/receipt" <<EOF
run_id=$RUN_ID
revision=$REV
base_bin_sha256=$START_BASE_SHA
omc_om_sha256=$OM_SHA
omc_bin_sha256=$BIN_SHA
omc_a64_sha256=$A64_SHA
omc_macos_sha256=$MAC_SHA
omc_x86_sha256=$X86_SHA
composition_manifest_sha256=$COMP_MANIFEST_SHA
composition_manifest_files=$COMP_MANIFEST_FILES
composition_manifest_source=worktree
qualification_scope=$QUAL_SCOPE
ng_pins=PASS
ng_tools=$NG_TOOLS_STATUS
corpus=PASS
diff=PASS
enc=PASS
suites=PASS
crucible=$CRUC_STATUS
crucible_wall_ms=$CRUC_WALL
crucible_min_ms=$CRUC_MIN
crucible_base_ms=$BASE_MIN
crucible_base_source=$CRUC_BASE_SRC
crucible_paired_delta_permille=$CRUC_DELTA
uni_m1=$UNI_M1_STATUS
uni_m2=$UNI_M2_STATUS
uni_m3=$UNI_M3_STATUS
uni_m4=$UNI_M4_STATUS
uni_m5=$UNI_M5_STATUS
uni_m6=$UNI_M6_STATUS
uni_m7=$UNI_M7_STATUS
uni_m8=$UNI_M8_STATUS
uni_m9=$UNI_M9_STATUS
archive=$ARCHIVE_STATUS
omega_201=$OMEGA_201_STATUS
strict_release=$STRICT_STATUS
diff_pipeline=$DIFF_PIPE_STATUS
host=$OS-$(uname -m)
ts=$TS
EOF
cp "$RUN/receipt" "$RUN/publish"
[ "$(git rev-parse --verify -q HEAD || echo UNBORN)" = "$REV" ] ||
  { echo "VERIFY_COMPILER FAIL revision changed during verification" >&2; exit 1; }
[ "$(cat "$RUNS/latest")" = "$RUN_ID" ] ||
  { echo "VERIFY_COMPILER FAIL superseded by a newer attempt" >&2; exit 1; }
mv -f "$RUN/publish" "$STAMP"
echo "VERIFY_COMPILER $VERDICT_TAG stamp=$STAMP scope=$QUAL_SCOPE composition_manifest_sha256=$COMP_MANIFEST_SHA manifest_files=$COMP_MANIFEST_FILES omc_om_sha256=$OM_SHA crucible=$CRUC_STATUS crucible_wall_ms=$CRUC_WALL crucible_min_ms=$CRUC_MIN crucible_base_ms=$BASE_MIN uni_m1=$UNI_M1_STATUS uni_m2=$UNI_M2_STATUS uni_m3=$UNI_M3_STATUS uni_m4=$UNI_M4_STATUS uni_m5=$UNI_M5_STATUS uni_m6=$UNI_M6_STATUS uni_m7=$UNI_M7_STATUS uni_m8=$UNI_M8_STATUS uni_m9=$UNI_M9_STATUS archive=$ARCHIVE_STATUS omega_201=$OMEGA_201_STATUS strict_release=$STRICT_STATUS diff_pipeline=$DIFF_PIPE_STATUS"
