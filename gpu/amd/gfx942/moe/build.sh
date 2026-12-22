#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Assemble and validate all 15 MoE gfx942 kernels (.s + .hdr -> .isa + .hsaco) offline.
set -eu

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$HERE/../../../.." && pwd)
OMC="$ROOT/seed/out/omc"
MC="${LLVM_MC:-/usr/bin/llvm-mc-18}"
OBJCOPY="${LLVM_OBJCOPY:-/usr/bin/llvm-objcopy-18}"

if [ ! -f "$ROOT/seed/out/omc.sha256" ] || [ ! -x "$OMC" ]; then
  echo "ERR: missing pinned seed/out/omc or omc.sha256" >&2
  exit 69
fi
(cd "$ROOT" && sha256sum -c --quiet seed/out/omc.sha256)

WORK=$(mktemp -d "${TMPDIR:-/tmp}/omega-moe-asm.XXXXXX")
trap 'rm -rf "$WORK"' EXIT

"$OMC" < "$ROOT/gpu/amd/gfx942/e3/bin2isa.om" > "$WORK/bin2isa"
chmod 755 "$WORK/bin2isa"
"$OMC" < "$ROOT/gpu/amd/gfx942/hsaco.om" > "$WORK/hsaco"
chmod 755 "$WORK/hsaco"
"$OMC" < "$ROOT/gpu/targets.om" > "$WORK/targets"
chmod 755 "$WORK/targets"

KERNELS="addnorm_h attn256_gate_h attn256_merge_h attn256_part_h attn256_prep_h embed_h_step gdnconv4_h_step gdnparams_h gdnqknorm_h gdnrmsgate_h gdnstate_h_step moe_down_accum_9 moe_gate_up_silu_9 moe_router_top8_256 rmsnorm_h"
COUNT=0

for k in $KERNELS; do
  "$MC" -triple=amdgcn-amd-amdhsa -mcpu=gfx942 -filetype=obj "$HERE/$k.s" -o "$WORK/$k.o"
  "$OBJCOPY" -O binary --only-section=.text "$WORK/$k.o" "$WORK/$k.bin"
  "$WORK/bin2isa" "$HERE/$k.hdr" "$WORK/$k.bin" > "$HERE/$k.isa"
  "$WORK/hsaco" "$HERE/$k.isa" > "$WORK/$k.hsaco"
  "$WORK/targets" load AMDGPU_HSACO "$WORK/$k.hsaco" gfx942
  COUNT=$((COUNT + 1))
done

# Negative control: 1-byte ELF magic corruption must be refused with non-zero exit
cp "$WORK/moe_router_top8_256.hsaco" "$WORK/bad.hsaco"
printf '\377' | dd of="$WORK/bad.hsaco" bs=1 seek=0 count=1 conv=notrunc status=none
if "$WORK/targets" load AMDGPU_HSACO "$WORK/bad.hsaco" gfx942 >/dev/null 2>&1; then
  echo "FAIL negative control: corrupted HSACO was not refused" >&2
  exit 1
fi

echo "MOE_HSACO_BUILD PASS kernels=$COUNT neg_control=1"
