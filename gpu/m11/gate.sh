#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/m11/gate.sh: Complete M11 offline verification gate (both Hopper SM90 & CDNA3 gfx942 + real-35B preflight).
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OMC="$ROOT/seed/out/omc"
INS="$HOME/.local/bin/omega-inspector"
TMP=$(mktemp -d /tmp/m11-gate.XXXXXX)
trap 'rm -rf "$TMP"' EXIT

echo "=== 1. Strict scan emit_plan_moe.om ==="
"$INS" scan --strict "$ROOT/gpu/moe/emit_plan_moe.om"

echo "=== 2. Hopper SM90 MoE gate ==="
sh "$ROOT/gpu/nvidia/hopper/moe/gate.sh"

echo "=== 3. AMD CDNA3 gfx942 MoE HSACO build & validation ==="
sh "$ROOT/gpu/amd/gfx942/moe/build.sh"

echo "=== 4. Build M11 cloud bundle (x86linux binaries + 20 HSACOs) ==="
sh "$ROOT/gpu/m11/pack-m11.sh" "$TMP/m11-bundle.tar.gz"
tar -tzf "$TMP/m11-bundle.tar.gz" | grep -q "bin/emit_plan_moe"
tar -tzf "$TMP/m11-bundle.tar.gz" | grep -q "bin/launch_nv_moe"
tar -tzf "$TMP/m11-bundle.tar.gz" | grep -q "bin/launch_amd_moe"
HCNT=$(tar -tzf "$TMP/m11-bundle.tar.gz" | grep -c '\.hsaco$')
test "$HCNT" -eq 20

echo "=== 5. Real-35B OMPLAN04 offline preflight on BOTH native launchers ==="
WDIR="/home/drakestapleton/models/qwen3.6-35b-a3b-fp8-95a723d0"
if [ -d "$WDIR" ]; then
  "$OMC" < "$ROOT/gpu/moe/emit_plan_moe.om" > "$TMP/emit_plan_moe.nat"
  chmod 755 "$TMP/emit_plan_moe.nat"
  {
    printf 'om2\n'
    grep -h -vE '^(target x86linux|om2)$' \
      "$ROOT/gpu/nvidia/hopper/context.om" \
      "$ROOT/gpu/nvidia/hopper/qmd.om" \
      "$ROOT/gpu/nvidia/hopper/moe/sm90_moe_k1.om" \
      "$ROOT/gpu/nvidia/hopper/moe/sm90_moe_k2.om" \
      "$ROOT/gpu/nvidia/hopper/moe/sm90_moe_table.om" \
      "$ROOT/gpu/nvidia/hopper/moe/launch_nv_moe.om"
  } | "$OMC" > "$TMP/launch_nv_moe.nat"
  chmod 755 "$TMP/launch_nv_moe.nat"
  {
    printf 'om2\n'
    cat \
      "$ROOT/gpu/amd/kfd/launch-moe/common.om" \
      "$ROOT/gpu/amd/kfd/launch-moe/elf.om" \
      "$ROOT/gpu/amd/kfd/launch-moe/device.om" \
      "$ROOT/gpu/amd/kfd/launch-moe/dispatch.om" \
      "$ROOT/gpu/amd/kfd/launch-moe/plan.om" \
      "$ROOT/gpu/amd/kfd/launch-moe/main.om" \
      "$ROOT/gpu/amd/kfd/cli.om"
  } | "$OMC" > "$TMP/launch_amd_moe.nat"
  chmod 755 "$TMP/launch_amd_moe.nat"

  mkdir -p "$TMP/unpacked"
  tar -xzf "$TMP/m11-bundle.tar.gz" -C "$TMP/unpacked"
  "$TMP/emit_plan_moe.nat" "$WDIR" "$TMP/q36.plan" 128 64 "151644,872,198"

  SHARDS=$(python3 -c '
import json
idx = json.load(open("'"$WDIR"'/model.safetensors.index.json"))
files = sorted({v for k, v in idx["weight_map"].items()
                if (k == "lm_head.weight" or k.startswith("model.language_model.")) and ".mtp." not in k})
print(" ".join("'"$WDIR"'/" + f for f in files))
')
  HSACOS=""
  for k in addnorm_h argmax_final argmax_part attn256_gate_h attn256_merge_h \
           attn256_part_h attn256_prep_h bf16gemv_e3 embed_h_step fp8gemv_b128f_e3 \
           gdnconv4_h_step gdnparams_h gdnqknorm_h gdnrmsgate_h gdnstate_h_step \
           moe_down_accum_9 moe_gate_up_silu_9 moe_router_top8_256 rmsnorm_h step_advance; do
    HSACOS="$HSACOS $TMP/unpacked/hsaco/$k.hsaco"
  done

  set +e
  "$TMP/launch_nv_moe.nat" plan "$TMP/q36.plan" $SHARDS > "$TMP/nv_pre.log" 2>&1
  RC_NV=$?
  env -i OMEGA_KFD_NODE=scan "$TMP/launch_amd_moe.nat" plan3 "$TMP/q36.plan" $HSACOS $SHARDS > "$TMP/amd_pre.log" 2>&1
  RC_AMD=$?
  set -e
  echo "PREFLIGHT_NV_RC=$RC_NV ($(cat "$TMP/nv_pre.log" | tr '\n' ' '))"
  echo "PREFLIGHT_AMD_RC=$RC_AMD ($(cat "$TMP/amd_pre.log" | tr '\n' ' '))"
  # NV must pass ALL OMPLAN04 validation (including 61,680 pieces) and stop only at GPU open (rc=2)
  test "$RC_NV" -eq 2
  # AMD must pass ALL OMPLAN04 + 20-HSACO + 61,680-piece validation and stop only at absent /dev/kfd (rc=77)
  test "$RC_AMD" -eq 77
fi

echo "M11_OFFLINE_GATE=PASS arches=2"
