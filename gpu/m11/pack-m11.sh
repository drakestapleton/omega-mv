#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/m11/pack-m11.sh: Build M11 x86_64 Pure-OM-2 cloud bundle (/tmp/m11-bundle.tar.gz).
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OMC="$ROOT/seed/out/omc"
OUT="${1:-/tmp/m11-bundle.tar.gz}"

if [ ! -f "$ROOT/seed/out/omc.sha256" ] || [ ! -x "$OMC" ]; then
  echo "ERR: missing pinned seed/out/omc or omc.sha256" >&2
  exit 69
fi
(cd "$ROOT" && sha256sum -c --quiet seed/out/omc.sha256)

WORK=$(mktemp -d /tmp/m11-pack.XXXXXX)
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/bundle/bin" "$WORK/bundle/hsaco"

# 1. Host tools for HSACO build & validation
"$OMC" < "$ROOT/gpu/amd/gfx942/hsaco.om" > "$WORK/hsaco"
chmod 755 "$WORK/hsaco"
"$OMC" < "$ROOT/gpu/targets.om" > "$WORK/targets"
chmod 755 "$WORK/targets"

# 2. Cross-compile emit_plan_moe (x86linux)
(printf 'target x86linux\n'; cat "$ROOT/gpu/moe/emit_plan_moe.om") | "$OMC" > "$WORK/bundle/bin/emit_plan_moe"
chmod 755 "$WORK/bundle/bin/emit_plan_moe"

# 3. Cross-compile launch_nv_moe (x86linux)
{
  printf 'target x86linux\nom2\n'
  grep -h -vE '^(target x86linux|om2)$' \
    "$ROOT/gpu/nvidia/hopper/context.om" \
    "$ROOT/gpu/nvidia/hopper/qmd.om" \
    "$ROOT/gpu/nvidia/hopper/moe/sm90_moe_k1.om" \
    "$ROOT/gpu/nvidia/hopper/moe/sm90_moe_k2.om" \
    "$ROOT/gpu/nvidia/hopper/moe/sm90_moe_table.om" \
    "$ROOT/gpu/nvidia/hopper/moe/launch_nv_moe.om"
} | "$OMC" > "$WORK/bundle/bin/launch_nv_moe"
chmod 755 "$WORK/bundle/bin/launch_nv_moe"

# 4. Cross-compile launch_amd_moe (x86linux)
{
  printf 'target x86linux\nom2\n'
  cat \
    "$ROOT/gpu/amd/kfd/launch-moe/common.om" \
    "$ROOT/gpu/amd/kfd/launch-moe/elf.om" \
    "$ROOT/gpu/amd/kfd/launch-moe/device.om" \
    "$ROOT/gpu/amd/kfd/launch-moe/dispatch.om" \
    "$ROOT/gpu/amd/kfd/launch-moe/plan.om" \
    "$ROOT/gpu/amd/kfd/launch-moe/main.om" \
    "$ROOT/gpu/amd/kfd/cli.om"
} | "$OMC" > "$WORK/bundle/bin/launch_amd_moe"
chmod 755 "$WORK/bundle/bin/launch_amd_moe"

# 5. Build and validate all 20 gfx942 HSACOs (15 new MoE + 5 reused)
for k in addnorm_h attn256_gate_h attn256_merge_h attn256_part_h attn256_prep_h \
         embed_h_step gdnconv4_h_step gdnparams_h gdnqknorm_h gdnrmsgate_h \
         gdnstate_h_step moe_down_accum_9 moe_gate_up_silu_9 moe_router_top8_256 rmsnorm_h; do
  "$WORK/hsaco" "$ROOT/gpu/amd/gfx942/moe/$k.isa" > "$WORK/bundle/hsaco/$k.hsaco"
  "$WORK/targets" load AMDGPU_HSACO "$WORK/bundle/hsaco/$k.hsaco" gfx942 >/dev/null
done
for k in argmax_final argmax_part step_advance; do
  "$WORK/hsaco" "$ROOT/gpu/amd/gfx942/$k.isa" > "$WORK/bundle/hsaco/$k.hsaco"
  "$WORK/targets" load AMDGPU_HSACO "$WORK/bundle/hsaco/$k.hsaco" gfx942 >/dev/null
done
for k in bf16gemv_e3 fp8gemv_b128f_e3; do
  "$WORK/hsaco" "$ROOT/gpu/amd/gfx942/e3/$k.isa" > "$WORK/bundle/hsaco/$k.hsaco"
  "$WORK/targets" load AMDGPU_HSACO "$WORK/bundle/hsaco/$k.hsaco" gfx942 >/dev/null
done

# 6. Copy remote runner scripts
cp "$ROOT/gpu/m11/run-m11-nv.sh" "$WORK/bundle/run-m11-nv.sh"
cp "$ROOT/gpu/m11/run-m11-amd.sh" "$WORK/bundle/run-m11-amd.sh"
chmod 755 "$WORK/bundle/run-m11-nv.sh" "$WORK/bundle/run-m11-amd.sh"

tar -czf "$OUT" -C "$WORK/bundle" .
echo "M11_PACK=PASS out=$OUT bins=3 hsacos=20"
