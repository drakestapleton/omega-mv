#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# One-command CPU host verification for NemoChonk-Nano M2 + M3, plus M0/M1 and gpu/tile regressions.
# No GPU access, no Python/C scaffolding.
set -eu

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OMC="${OMC:-/home/drakestapleton/omega-mv/seed/out/omc}"
INSPECTOR="${OMEGA_INSPECTOR:-/home/drakestapleton/.local/bin/omega-inspector}"
D="$(mktemp -d)"
trap 'rm -rf "$D"' EXIT

cd "$REPO_ROOT"

sh gpu/tile/verify_mxfp4_b32.sh

timeout --kill-after=10s 120s sh -c "
  set -eu
  cat si/directives/om2.om \$(cat gpu/tile/compiler.units) \
    gpu/tile/mxfp4_b32_ref.om gpu/tile/nano_m2_m3_ref.om \
    gpu/tile/test_nano_m2_m3.om | '$OMC' > '$D/test_m2_m3'
  cat si/directives/om2.om \$(cat gpu/tile/compiler.units) gpu/tile/tilec.om | '$OMC' > '$D/tilec'
  chmod +x '$D/test_m2_m3' '$D/tilec'
"

timeout --kill-after=10s 120s "$D/test_m2_m3"

# CLI contract checks: ops 36..41 refused by spv/xe/a64 (rc=72); sm121 emits 36..40 and refuses 41 (rc=72)
for op in gdp_conv1d gdp_step_h3 gdp_out_gate wide_residual_rms sparse_mqa_fp8 dsa_indexer_fp8; do
  for pair in "spv:spirv-vulkan" "xe:intel-xe2" "a64:arm-linux-a64"; do
    bk="${pair%%:*}"
    chip="${pair#*:}"
    rc=0
    "$D/tilec" "emit-$bk" --chips seed/ng/target/chips.tsv --chip "$chip" \
      --op "$op" --out "$D/$bk-$op.bin" --cert "$D/$bk-$op.cert" >/dev/null 2>&1 || rc=$?
    test "$rc" -eq 72
    test ! -e "$D/$bk-$op.bin"
  done
  rc=0
  "$D/tilec" emit-sm121 --chips seed/ng/target/chips.tsv --chip sm121 \
    --op "$op" --out "$D/sm121-$op.sass" --hxp "$D/sm121-$op.hxp" \
    --cert "$D/sm121-$op.cert" >/dev/null 2>&1 || rc=$?
  case "$op" in
    dsa_indexer_fp8)
      test "$rc" -eq 72
      test ! -e "$D/sm121-$op.sass"
      ;;
    *)
      test "$rc" -eq 0
      test -s "$D/sm121-$op.sass"
      test -s "$D/sm121-$op.hxp"
      test -s "$D/sm121-$op.cert"
      ;;
  esac
done
echo "TILEC_NANO_M2_M3_CLI PASS sm121_emit=5/5 sm121_gated=1/1 portable_refuse=18/18"

# Run omgc_gate in temp dir against this worktree's gpu/tile (matching omgc.mk assembly)
OG_LIB="gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om \
  seed/ng/target/regalloc.om om/encoder/bw_enc_sm121.om gpu/tile/ir.om \
  gpu/tile/omg_strand.om gpu/tile/budget.om gpu/tile/sm121_addresses.om \
  gpu/tile/emit_sm121.om gpu/tile/omgs_recipe.om gpu/tile/omgc_core.om"
timeout --kill-after=10s 120s sh -c "
  set -eu
  cat si/directives/om2.om > '$D/omgc_gate.om'
  grep -hE '^(global|const|text) ' $OG_LIB gpu/tile/omgc_gate.om >> '$D/omgc_gate.om'
  row=\$(grep '^sm121[[:space:]]' seed/ng/target/chips.tsv)
  printf 'text og_chip \"%s\"\n' \"\$row\" >> '$D/omgc_gate.om'
  grep -hvE '^(global|const|text) ' $OG_LIB gpu/tile/omgc_gate.om >> '$D/omgc_gate.om'
  '$OMC' < '$D/omgc_gate.om' > '$D/omgc_gate'
  chmod +x '$D/omgc_gate'
  '$D/omgc_gate' >/dev/null
"

if [ -x "$INSPECTOR" ]; then
  for f in \
    gpu/tile/nano_m2_m3_ref.om \
    gpu/tile/test_nano_m2_m3.om \
    gpu/tile/emit_sm121.om \
    gpu/tile/omgc_gate.om; do
    "$INSPECTOR" scan "$f" --strict --json > "$D/insp.json"
    echo "INSPECTOR_CLEAN $f"
  done
  "$INSPECTOR" scan gpu/tile/ir.om --strict --json > "$D/ir_insp.json" || true
  grep -q '"reg_over":0' "$D/ir_insp.json"
  grep -q '"param_over6":1' "$D/ir_insp.json"
  echo "INSPECTOR_BASELINE_UNCHANGED gpu/tile/ir.om (reg_over=0, pre-existing param_over6=1 at ti_build_sm90_gemv)"
fi
echo "VERIFY_NANO_M2_M3 PASS gb10_silicon=NOT_RUN weights_download=NOT_RUN"
