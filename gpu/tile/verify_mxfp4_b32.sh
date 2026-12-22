#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# One-command CPU host verification for NemoChonk-Nano M0 + M1 and existing gpu/tile regressions.
# No GPU access, no Python/C scaffolding.
set -eu

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OMC="${OMC:-/home/drakestapleton/omega-mv/seed/out/omc}"
INSPECTOR="${OMEGA_INSPECTOR:-/home/drakestapleton/.local/bin/omega-inspector}"
D="$(mktemp -d)"
trap 'rm -rf "$D"' EXIT

cd "$REPO_ROOT"

timeout --kill-after=10s 120s sh -c "
  set -eu
  cat si/directives/om2.om gpu/tile/sha256_dyn.om seed/json/json.om \
    gpu/tile/model/safetensors_multi.om gpu/tile/model/nemochonk_plan.om \
    gpu/tile/model/test_nemochonk_m0.om | '$OMC' > '$D/test_m0'
  cat si/directives/om2.om \$(cat gpu/tile/compiler.units) \
    gpu/tile/mxfp4_b32_ref.om gpu/tile/test_mxfp4_b32.om | '$OMC' > '$D/test_m1'
  cat si/directives/om2.om \$(cat gpu/tile/compiler.units) gpu/tile/tilec.om | '$OMC' > '$D/tilec'
  cat si/directives/om2.om \$(cat gpu/tile/compiler.units) \
    seed/ng/verify/egp3_checker.om gpu/tile/gate.om | '$OMC' > '$D/tile_gate'
  cat si/directives/om2.om seed/ng/sha256.om gpu/tile/oracle.om | '$OMC' > '$D/tile_oracle'
  chmod +x '$D/test_m0' '$D/test_m1' '$D/tilec' '$D/tile_gate' '$D/tile_oracle'
"

timeout --kill-after=10s 120s "$D/test_m0"
timeout --kill-after=10s 120s "$D/test_m1"
timeout --kill-after=10s 120s "$D/tilec" selftest
timeout --kill-after=10s 120s "$D/tile_gate"
timeout --kill-after=10s 120s "$D/tile_oracle" selftest

# CLI contract checks: ops 31..35 refused by spv/xe/a64 (rc=72); sm121 emits 31,32,33,35 and refuses 34 (rc=72)
for op in mxfp4_b32_gemv mxfp4_b32_moe_gemm clamped_relu2 router_sigmoid_top10 latent_rmsnorm; do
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
  if [ "$op" = "router_sigmoid_top10" ]; then
    test "$rc" -eq 72
    test ! -e "$D/sm121-$op.sass"
  else
    test "$rc" -eq 0
    test -s "$D/sm121-$op.sass"
    test -s "$D/sm121-$op.hxp"
    test -s "$D/sm121-$op.cert"
  fi
done
echo "TILEC_MXFP4_B32_CLI PASS sm121_emit=4/4 op34_sm121_rc=72 portable_refuse=15/15"

if [ -x "$INSPECTOR" ]; then
  for f in \
    gpu/tile/model/safetensors_multi.om \
    gpu/tile/model/nemochonk_plan.om \
    gpu/tile/model/test_nemochonk_m0.om \
    gpu/tile/mxfp4_b32_ref.om \
    gpu/tile/test_mxfp4_b32.om \
    gpu/tile/emit_sm121.om \
    gpu/tile/omgc_gate.om; do
    "$INSPECTOR" scan "$f" --strict --json > "$D/insp.json"
    echo "INSPECTOR_CLEAN $f"
  done
  # ir.om has 1 pre-existing param_over6 finding in untouched ti_build_sm90_gemv (baseline line 640, shifted to 685)
  "$INSPECTOR" scan gpu/tile/ir.om --strict --json > "$D/ir_insp.json" || true
  grep -q '"reg_over":0' "$D/ir_insp.json"
  grep -q '"param_over6":1' "$D/ir_insp.json"
  echo "INSPECTOR_BASELINE_UNCHANGED gpu/tile/ir.om (reg_over=0, pre-existing param_over6=1 at ti_build_sm90_gemv)"
fi
echo "VERIFY_MXFP4_B32 PASS gb10_silicon=NOT_RUN weights_download=NOT_RUN"
