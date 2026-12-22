#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/amd/session-e/pack.sh: Build self-contained zero-build-on-target x86-64 MI300X/MI325X
# Session E bundle (E4 5/6/8-wave kernels + omega-serve-amd + vLLM H2H harness).
# Usage: sh gpu/amd/session-e/pack.sh OUT_DIR
set -eu

if [ "$#" -ne 1 ]; then
  echo "usage: sh gpu/amd/session-e/pack.sh OUT_DIR" >&2
  exit 2
fi

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$HERE/../../.." && pwd)
OUT_DIR=$1
OMC="$ROOT/seed/out/omc"

if [ "$(uname -m)" != "aarch64" ] && [ "$(uname -m)" != "arm64" ]; then
  echo "SESSION-E-PACK NOT_RUN: pack.sh requires native AArch64 Linux for pinned seed/out/omc" >&2
  exit 3
fi

want_omc=$(awk 'NR==1 {print $1}' "$ROOT/seed/out/omc.sha256")
got_omc=$(sha256sum "$OMC" | awk '{print $1}')
if [ "$got_omc" != "$want_omc" ]; then
  echo "SESSION-E-PACK REFUSED: seed/out/omc sha256=$got_omc want=$want_omc" >&2
  exit 69
fi

BUNDLE="$OUT_DIR/amd-session-e-bundle"
rm -rf "$BUNDLE" "$OUT_DIR/amd-session-e-bundle.tar.gz"
mkdir -p "$BUNDLE/bin" "$BUNDLE/hsaco/base" "$BUNDLE/hsaco/e2" "$BUNDLE/hsaco/e3" "$BUNDLE/hsaco/e4"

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
# 1. launch-e2-x86 (supports E2, E3, and E4 workgroups up to 512)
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

# 2. x86linux_qual (physical x86-64 CPU qualification)
{ printf 'target x86linux\nom2\n'; cat "$ROOT/seed/ng/sha256.om" "$ROOT/gpu/qual/x86linux_qual.om" | grep -v '^target x86linux$' | grep -v '^om2$'; } > "$work/x86linux_qual.om"
build_om "$BUNDLE/bin/x86linux_qual" "$work/x86linux_qual.om"

# 3. non_nvidia_qual (PCI 0x1002 + /dev/kfd discovery)
{ printf 'target x86linux\nom2\n'; cat "$ROOT/seed/ng/sha256.om" "$ROOT/gpu/qual/non_nvidia_qual.om" | grep -v '^om2$'; } > "$work/non_nvidia_qual_x86.om"
build_om "$BUNDLE/bin/non_nvidia_qual" "$work/non_nvidia_qual_x86.om"

# 4. targets (x86-64 AMDGPU_HSACO ELF validator)
{ printf 'target x86linux\n'; cat "$ROOT/gpu/targets.om"; } > "$work/targets_x86.om"
build_om "$BUNDLE/bin/targets" "$work/targets_x86.om"

# 5. emit-plan-x86 (pure-Omega OMPLAN01/OMPLAN02 generator supporting omega-e3 + omega-e4)
{ printf 'target x86linux\n'; cat "$ROOT/gpu/amd/plan-gen/emit_plan.om"; } > "$work/emit_plan_x86.om"
build_om "$BUNDLE/bin/emit-plan-x86" "$work/emit_plan_x86.om"

# 6. omega-serve-amd (pure-Omega OpenAI HTTP/SSE server with 4-slot 503 admission control)
{ printf 'target x86linux\n'; cat "$ROOT/gpu/amd/serve/omega_serve_amd.om"; } > "$work/omega_serve_amd_x86.om"
build_om "$BUNDLE/bin/omega-serve-amd" "$work/omega_serve_amd_x86.om"

echo "[pack] emitting & verifying gfx942 .hsaco objects"
"$work/hsaco" "$ROOT/gpu/amd/gfx942/vadd.isa" > "$BUNDLE/hsaco/vadd.hsaco" 2>"$work/err"
test ! -s "$work/err"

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

# 3 E2 kernels verified against card-e2.tsv
awk '$1=="obj" {print $2, $3}' "$ROOT/gpu/amd/gfx942/e2/card-e2.tsv" | while read -r name want; do
  "$work/hsaco" "$ROOT/gpu/amd/gfx942/e2/$name.isa" > "$BUNDLE/hsaco/e2/$name.hsaco" 2>"$work/err"
  if [ -s "$work/err" ]; then cat "$work/err" >&2; exit 1; fi
  got=$(sha256sum "$BUNDLE/hsaco/e2/$name.hsaco" | awk '{print $1}')
  if [ "$got" != "$want" ]; then
    echo "FAIL e2/$name.hsaco sha256=$got want=$want" >&2
    exit 1
  fi
done

# 30 E3 HSACOs
cp "$BUNDLE/hsaco/e2/"*.hsaco "$BUNDLE/hsaco/e3/"
for e3name in fp8gemv_b128f_e3 fp8gemv_gate_up_silu bf16gemv_e3 addnorm5120_e3 gdnstate_step_e3 gdnconv4_qknorm_step \
              fp8gemm_b128f_e3 fp8gemm_mfma64_e3 bf16gemm_e3 embed5120_batch gdnparams_batch gdnconv4_prefill \
              gdnqknorm_batch gdnstate_prefill gdnrmsgate_batch mlpsilu_batch \
              attn256_prep_batch attn256_causal_prefill attn256_gate_batch pos_set; do
  "$work/hsaco" "$ROOT/gpu/amd/gfx942/e3/$e3name.isa" > "$BUNDLE/hsaco/e3/$e3name.hsaco" 2>"$work/err"
  if [ -s "$work/err" ]; then cat "$work/err" >&2; exit 1; fi
done

# 39 E4 HSACOs (30 E3 + 5 E4 Split-K + 4 E4 pos-aware chunk kernels)
cp "$BUNDLE/hsaco/e3/"*.hsaco "$BUNDLE/hsaco/e4/"
for e4name in bf16gemv_k5120_e4 fp8gemv_b128f_k17408_e4 fp8gemv_b128f_k5120_e4 fp8gemv_b128f_k6144_e4 fp8gemv_gate_up_silu_k5120_e4 gdnconv4_chunk gdnstate_chunk attn256_prep_chunk attn256_causal_chunk; do
  "$work/hsaco" "$ROOT/gpu/amd/gfx942/e4/$e4name.isa" > "$BUNDLE/hsaco/e4/$e4name.hsaco" 2>"$work/err"
  if [ -s "$work/err" ]; then cat "$work/err" >&2; exit 1; fi
done

cp "$HERE/run-session-e.sh" "$BUNDLE/run-session-e.sh"
chmod 755 "$BUNDLE/run-session-e.sh"

src_rev=$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || echo "unknown")
if [ "$src_rev" = "unknown" ]; then
  echo "SESSION-E-PACK REFUSED: source commit unknown (not a git checkout)" >&2
  exit 69
fi
tree_state=clean
if [ -n "$(git -C "$ROOT" status --porcelain --untracked-files=no)" ]; then
  if [ "${SESSION_E_ALLOW_DIRTY:-0}" != "1" ]; then
    echo "SESSION-E-PACK REFUSED: dirty tree at $src_rev; commit or set SESSION_E_ALLOW_DIRTY=1 for offline dry runs" >&2
    exit 69
  fi
  tree_state=dirty-dry
fi

cat > "$BUNDLE/MANIFEST.txt" <<EOF
OMEGA_AMD_SESSION_E_BUNDLE v1
source_commit=$src_rev
source_tree=$tree_state
omc_sha256=$got_omc
launch_e2_x86_sha256=$(sha256sum "$BUNDLE/bin/launch-e2-x86" | awk '{print $1}')
emit_plan_x86_sha256=$(sha256sum "$BUNDLE/bin/emit-plan-x86" | awk '{print $1}')
omega_serve_amd_sha256=$(sha256sum "$BUNDLE/bin/omega-serve-amd" | awk '{print $1}')
EOF

(cd "$BUNDLE" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort | sed 's|^\./||' | xargs sha256sum > SHA256SUMS)
tar -czf "$OUT_DIR/amd-session-e-bundle.tar.gz" -C "$OUT_DIR" amd-session-e-bundle
tar_sha=$(sha256sum "$OUT_DIR/amd-session-e-bundle.tar.gz" | awk '{print $1}')
echo "SESSION-E-PACK PASS bundle=$OUT_DIR/amd-session-e-bundle.tar.gz sha256=$tar_sha"
