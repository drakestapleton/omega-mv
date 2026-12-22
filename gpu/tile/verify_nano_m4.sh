#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# One-command CPU host verification for NemoChonk-Nano M4 (tekken v15, [THINK] parser,
# SM121 lowering for ops 37/38/40, honest gate for op 41), chained with M0-M3 regressions.
# No GPU access, no Python/C scaffolding, zero 33 MB tekken download.
set -eu

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OMC="${OMC:-/home/drakestapleton/omega-mv/seed/out/omc}"
INSPECTOR="${OMEGA_INSPECTOR:-/home/drakestapleton/.local/bin/omega-inspector}"
D="$(mktemp -d)"
trap 'rm -rf "$D"' EXIT

cd "$REPO_ROOT"

sh gpu/tile/verify_nano_m2_m3.sh

timeout --kill-after=10s 120s sh -c "
  set -eu
  cat si/directives/om2.om seed/json/json.om \
    gpu/tile/model/tekken_v15.om gpu/tile/model/think_parser.om \
    gpu/tile/model/test_tekken_m4.om | '$OMC' > '$D/test_tekken_m4'
  cat si/directives/om2.om \$(cat gpu/tile/compiler.units) \
    gpu/tile/mxfp4_b32_ref.om gpu/tile/nano_m2_m3_ref.om \
    gpu/tile/test_nano_m4_sm121.om | '$OMC' > '$D/test_nano_m4_sm121'
  chmod +x '$D/test_tekken_m4' '$D/test_nano_m4_sm121'
"

timeout --kill-after=10s 120s "$D/test_tekken_m4"
timeout --kill-after=10s 120s "$D/test_nano_m4_sm121"

if [ -x "$INSPECTOR" ]; then
  for f in \
    gpu/tile/model/tekken_v15.om \
    gpu/tile/model/think_parser.om \
    gpu/tile/model/test_tekken_m4.om \
    gpu/tile/test_nano_m4_sm121.om \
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
echo "VERIFY_NANO_M4 PASS gb10_silicon=NOT_RUN weights_download=NOT_RUN"
