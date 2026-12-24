#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/amd/session-a/pack.sh: Build a self-contained, zero-build-on-target x86-64 MI300X
# Session A qualification bundle from pinned seed/out/omc on an AArch64 Linux host.
# Usage: sh gpu/amd/session-a/pack.sh OUT_DIR
set -eu

if [ "$#" -ne 1 ]; then
  echo "usage: sh gpu/amd/session-a/pack.sh OUT_DIR" >&2
  exit 2
fi

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$HERE/../../.." && pwd)
OUT_DIR=$1
OMC="$ROOT/seed/out/omc"

if [ "$(uname -m)" != "aarch64" ] && [ "$(uname -m)" != "arm64" ]; then
  echo "SESSION-A-PACK NOT_RUN: pack.sh requires native AArch64 Linux for pinned seed/out/omc" >&2
  exit 3
fi

want_omc=$(awk 'NR==1 {print $1}' "$ROOT/seed/out/omc.sha256")
got_omc=$(sha256sum "$OMC" | awk '{print $1}')
if [ "$got_omc" != "$want_omc" ]; then
  echo "SESSION-A-PACK REFUSED: seed/out/omc sha256=$got_omc want=$want_omc" >&2
  exit 69
fi

BUNDLE="$OUT_DIR/amd-session-a-bundle"
rm -rf "$BUNDLE" "$OUT_DIR/amd-session-a-bundle.tar.gz"
mkdir -p "$BUNDLE/bin" "$BUNDLE/hsaco/base" "$BUNDLE/hsaco/e2" "$BUNDLE/hsaco/e3" "$BUNDLE/hsaco/barrier" "$BUNDLE/fp8gemv"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

build_om() {
  out=$1; shift
  "$OMC" < "$1" > "$out" 2>"$work/err"
  if [ -s "$work/err" ]; then
    cat "$work/err" >&2
    exit 1
  fi
  chmod 755 "$out"
}

echo "[pack] compiling native host hsaco builder"
build_om "$work/hsaco" "$ROOT/gpu/amd/gfx942/hsaco.om"

echo "[pack] compiling x86-64 static Omega binaries"
# 1. launch-e2-x86 (DRA-523 pin-to-node + plan3 + alarm diagnostics)
{
  printf 'target x86linux\nom2\n'
  cat "$ROOT/gpu/amd/kfd/launch-e2/common.om" \
      "$ROOT/gpu/amd/kfd/launch-e2/elf.om" \
      "$ROOT/gpu/amd/kfd/launch-e2/device.om" \
      "$ROOT/gpu/amd/kfd/launch-e2/dispatch.om" \
      "$ROOT/gpu/amd/kfd/launch-e2/plan.om" \
      "$ROOT/gpu/amd/kfd/launch-e2/main.om" \
      "$ROOT/gpu/amd/kfd/cli.om"
} > "$work/launch-e2-x86.om"
build_om "$BUNDLE/bin/launch-e2-x86" "$work/launch-e2-x86.om"

# 2. launch-base-x86 (2026-12-09 MI300X qualified baseline, checked against gpu/amd/card.tsv)
{
  printf 'target x86linux\nom2\n'
  cat "$ROOT/gpu/amd/kfd/launch/common.om" \
      "$ROOT/gpu/amd/kfd/launch/elf.om" \
      "$ROOT/gpu/amd/kfd/launch/device.om" \
      "$ROOT/gpu/amd/kfd/launch/dispatch.om" \
      "$ROOT/gpu/amd/kfd/launch/plan.om" \
      "$ROOT/gpu/amd/kfd/launch/main.om" \
      "$ROOT/gpu/amd/kfd/cli.om"
} > "$work/launch-base-x86.om"
build_om "$BUNDLE/bin/launch-base-x86" "$work/launch-base-x86.om"
want_base=$(awk '$1=="bin" && $2=="launch-x86" {print $3}' "$ROOT/gpu/amd/card.tsv")
got_base=$(sha256sum "$BUNDLE/bin/launch-base-x86" | awk '{print $1}')
if [ "$got_base" != "$want_base" ]; then
  echo "FAIL launch-base-x86 sha256=$got_base want=$want_base" >&2
  exit 1
fi

# 3. x86linux_qual (physical x86-64 CPU qualification; composes after seed/ng/sha256.om)
{ printf 'target x86linux\nom2\n'; cat "$ROOT/seed/ng/sha256.om" "$ROOT/gpu/qual/x86linux_qual.om" | grep -v '^target x86linux$' | grep -v '^om2$'; } > "$work/x86linux_qual.om"
build_om "$BUNDLE/bin/x86linux_qual" "$work/x86linux_qual.om"

# 4. non_nvidia_qual (PCI 0x1002 + /dev/kfd discovery; composes after seed/ng/sha256.om)
{ printf 'target x86linux\nom2\n'; cat "$ROOT/seed/ng/sha256.om" "$ROOT/gpu/qual/non_nvidia_qual.om" | grep -v '^om2$'; } > "$work/non_nvidia_qual_x86.om"
build_om "$BUNDLE/bin/non_nvidia_qual" "$work/non_nvidia_qual_x86.om"

# 5. targets (x86-64 AMDGPU_HSACO ELF validator)
{ printf 'target x86linux\n'; cat "$ROOT/gpu/targets.om"; } > "$work/targets_x86.om"
build_om "$BUNDLE/bin/targets" "$work/targets_x86.om"

# 6. fp8gemv_check (x86-64 CPU numeric reference for fp8gemv_stream)
{ printf 'target x86linux\nom2\n'; cat "$ROOT/gpu/amd/gfx942/exec/fma.om" "$ROOT/gpu/amd/gfx942/fp8gemv/check.om"; } > "$work/fp8gemv_check_x86.om"
build_om "$BUNDLE/bin/fp8gemv_check" "$work/fp8gemv_check_x86.om"

# 7. emit-plan-x86 (DRA-601 pure-Omega OMPLAN01 plan generator; standalone Pure Omega/safetensors)
{ printf 'target x86linux\n'; cat "$ROOT/gpu/amd/plan-gen/emit_plan.om"; } > "$work/emit_plan_x86.om"
build_om "$BUNDLE/bin/emit-plan-x86" "$work/emit_plan_x86.om"

# 8. live-barrier-x86 (Session C persistent grid barrier vs AQL dispatch benchmark)
{ printf 'target x86linux\n'; cat "$ROOT/gpu/amd/bench/barrier/live_barrier.om"; } > "$work/live_barrier_x86.om"
build_om "$BUNDLE/bin/live-barrier-x86" "$work/live_barrier_x86.om"

echo "[pack] emitting & verifying gfx942 .hsaco objects"
"$work/hsaco" "$ROOT/gpu/amd/gfx942/vadd.isa" > "$BUNDLE/hsaco/vadd.hsaco" 2>"$work/err"
test ! -s "$work/err"
want_vadd=$(awk '$1=="obj" && $2=="vadd" {print $3}' "$ROOT/gpu/amd/card.tsv")
got_vadd=$(sha256sum "$BUNDLE/hsaco/vadd.hsaco" | awk '{print $1}')
if [ "$got_vadd" != "$want_vadd" ]; then
  echo "FAIL vadd.hsaco sha256=$got_vadd want=$want_vadd" >&2
  exit 1
fi

"$work/hsaco" "$ROOT/gpu/amd/gfx942/fp8gemv/fp8gemv_stream.isa" > "$BUNDLE/hsaco/fp8gemv_stream.hsaco" 2>"$work/err"
test ! -s "$work/err"
cp "$ROOT/gpu/amd/gfx942/fp8gemv/plain_ref.h" \
   "$ROOT/gpu/amd/gfx942/fp8gemv/plain_ref_test.cpp" \
   "$ROOT/gpu/amd/gfx942/fp8gemv/time_fp8gemv.cpp" \
   "$BUNDLE/fp8gemv/"

# 18 baseline model kernels verified against gpu/amd/card.tsv
awk '$1=="obj" && $2!="vadd" {print $2, $3}' "$ROOT/gpu/amd/card.tsv" | while read -r name want; do
  "$work/hsaco" "$ROOT/gpu/amd/gfx942/$name.isa" > "$BUNDLE/hsaco/base/$name.hsaco" 2>"$work/err"
  if [ -s "$work/err" ]; then cat "$work/err" >&2; exit 1; fi
  got=$(sha256sum "$BUNDLE/hsaco/base/$name.hsaco" | awk '{print $1}')
  if [ "$got" != "$want" ]; then
    echo "FAIL base/$name.hsaco sha256=$got want=$want" >&2
    exit 1
  fi
  cp "$BUNDLE/hsaco/base/$name.hsaco" "$BUNDLE/hsaco/e2/$name.hsaco"
done

# Replace the 3 E2 kernels in hsaco/e2/ and verify against gpu/amd/gfx942/e2/card-e2.tsv
awk '$1=="obj" {print $2, $3}' "$ROOT/gpu/amd/gfx942/e2/card-e2.tsv" | while read -r name want; do
  "$work/hsaco" "$ROOT/gpu/amd/gfx942/e2/$name.isa" > "$BUNDLE/hsaco/e2/$name.hsaco" 2>"$work/err"
  if [ -s "$work/err" ]; then cat "$work/err" >&2; exit 1; fi
  got=$(sha256sum "$BUNDLE/hsaco/e2/$name.hsaco" | awk '{print $1}')
  if [ "$got" != "$want" ]; then
    echo "FAIL e2/$name.hsaco sha256=$got want=$want" >&2
    exit 1
  fi
done

# Persistent grid barrier & 576 MiB flush HSACOs (Session C)
for bname in nop_barrier barrier_persist_agent barrier_persist_agent_nt barrier_persist_sys flush576; do
  "$work/hsaco" "$ROOT/gpu/amd/bench/barrier/$bname.isa" > "$BUNDLE/hsaco/barrier/$bname.hsaco" 2>"$work/err"
  if [ -s "$work/err" ]; then cat "$work/err" >&2; exit 1; fi
done

# E3 decode + batched prefill HSACOs (Session D)
cp "$BUNDLE/hsaco/e2/"*.hsaco "$BUNDLE/hsaco/e3/"
for e3name in fp8gemv_b128f_e3 fp8gemv_gate_up_silu bf16gemv_e3 addnorm5120_e3 gdnstate_step_e3 gdnconv4_qknorm_step \
              fp8gemm_b128f_e3 fp8gemm_mfma64_e3 bf16gemm_e3 embed5120_batch gdnparams_batch gdnconv4_prefill \
              gdnqknorm_batch gdnstate_prefill gdnrmsgate_batch mlpsilu_batch \
              attn256_prep_batch attn256_causal_prefill attn256_gate_batch pos_set; do
  "$work/hsaco" "$ROOT/gpu/amd/gfx942/e3/$e3name.isa" > "$BUNDLE/hsaco/e3/$e3name.hsaco" 2>"$work/err"
  if [ -s "$work/err" ]; then cat "$work/err" >&2; exit 1; fi
done

cp "$HERE/run-session-a.sh" "$BUNDLE/run-session-a.sh"
cp "$HERE/run-session-c.sh" "$BUNDLE/run-session-c.sh"
cp "$HERE/run-session-d.sh" "$BUNDLE/run-session-d.sh"
chmod 755 "$BUNDLE/run-session-a.sh" "$BUNDLE/run-session-c.sh" "$BUNDLE/run-session-d.sh"

src_rev=$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || echo "unknown")
if [ "$src_rev" = "unknown" ]; then
  echo "SESSION-A-PACK REFUSED: source commit unknown (not a git checkout)" >&2
  exit 69
fi
if [ -n "$(git -C "$ROOT" status --porcelain --untracked-files=no)" ]; then
  echo "SESSION-A-PACK REFUSED: dirty tree at $src_rev; receipts must name a clean commit" >&2
  exit 69
fi
cat > "$BUNDLE/MANIFEST.txt" <<EOF
OMEGA_AMD_SESSION_A_BUNDLE v1
source_commit=$src_rev
source_tree=clean
omc_sha256=$got_omc
launch_base_x86_sha256=$got_base
launch_e2_x86_sha256=$(sha256sum "$BUNDLE/bin/launch-e2-x86" | awk '{print $1}')
emit_plan_x86_sha256=$(sha256sum "$BUNDLE/bin/emit-plan-x86" | awk '{print $1}')
live_barrier_x86_sha256=$(sha256sum "$BUNDLE/bin/live-barrier-x86" | awk '{print $1}')
vadd_hsaco_sha256=$got_vadd
fp8gemv_stream_hsaco_sha256=$(sha256sum "$BUNDLE/hsaco/fp8gemv_stream.hsaco" | awk '{print $1}')
EOF

(cd "$BUNDLE" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
tar -czf "$OUT_DIR/amd-session-a-bundle.tar.gz" -C "$OUT_DIR" amd-session-a-bundle
tar_sha=$(sha256sum "$OUT_DIR/amd-session-a-bundle.tar.gz" | awk '{print $1}')
echo "SESSION-A-PACK PASS bundle=$OUT_DIR/amd-session-a-bundle.tar.gz sha256=$tar_sha"
