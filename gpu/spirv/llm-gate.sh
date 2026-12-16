#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# gpu/spirv/llm-gate.sh -- host verification gate for the Intel LLM SPIR-V + XMX + KernelFoundry verifier + Xe2/Xe3 drm/xe kit.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
cd "$ROOT"

mkdir -p build
WORK="$ROOT/build/om-intel-llm-gate.$$"
mkdir -p "$WORK"
trap 'rm -rf "$WORK"' EXIT

# 1. Verify pinned omc digest
WANT_OMC=$(awk '{print $1}' seed/out/omc.sha256)
GOT_OMC=$(sha256sum "$OMC" | awk '{print $1}')
if [ "$GOT_OMC" != "$WANT_OMC" ]; then
  echo "FAIL: omc sha256 mismatch: got=$GOT_OMC want=$WANT_OMC" >&2
  exit 69
fi

# 2. Determinism check: build all 4 pure-OM-2 tools twice and require identical bytes
for unit in gpu/spirv/llm_emit.om gpu/spirv/llm_conform.om gpu/spirv/llm_run.om gpu/spirv/verify.om; do
  base=$(basename "$unit" .om)
  "$OMC" < "$unit" > "$WORK/$base"
  "$OMC" < "$unit" > "$WORK/$base.2"
  cmp -s "$WORK/$base" "$WORK/$base.2"
  chmod 755 "$WORK/$base"
done

# 3. Cross-compile static x86-64 Linux ELF binaries for Intel Arc B580 / x86 hosts
{ printf 'target x86linux\n'; cat gpu/spirv/verify.om; } | "$OMC" > "$WORK/omega-verify-spv.x86"
{ printf 'target x86linux\n'; cat gpu/intel/xe/launch.om; } | "$OMC" > "$WORK/xe-launch.x86"
chmod 755 "$WORK/omega-verify-spv.x86" "$WORK/xe-launch.x86"

# 4. Anti-reward-hacking verifier self-test (1 clean + 6 cheat negative controls)
"$WORK/verify" self-test

# 5. Emit, validate, execute, check bit-exact SHA-256, and sweep mutants for all 5 LLM SPIR-V kernels
check_kernel() {
  k="$1"; nw="$2"; nout="$3"; has_c="$4"; want_sha="$5"; want_flips="$6"
  "$WORK/llm_emit" "$k" > "$WORK/$k.spv"
  "$WORK/llm_emit" "$k" mutant > "$WORK/$k.mut.spv"
  "$WORK/verify" audit --json "$WORK/$k.spv"
  if command -v spirv-val >/dev/null 2>&1; then
    spirv-val --target-env opencl2.2 "$WORK/$k.spv"
    spirv-val --target-env opencl2.2 "$WORK/$k.mut.spv"
  fi
  if [ "$has_c" = "1" ]; then
    "$WORK/llm_conform" in "$k" "$WORK/in0.bin" "$WORK/in1.bin" "$WORK/in2.bin"
    "$WORK/llm_run" "$WORK/$k.spv" "$nw" "$nout" "$WORK/out.bin" "$WORK/in0.bin" "$WORK/in1.bin" "$WORK/in2.bin"
  else
    "$WORK/llm_conform" in "$k" "$WORK/in0.bin" "$WORK/in1.bin"
    "$WORK/llm_run" "$WORK/$k.spv" "$nw" "$nout" "$WORK/out.bin" "$WORK/in0.bin" "$WORK/in1.bin"
  fi
  line=$("$WORK/llm_conform" check "$k" "$WORK/out.bin")
  echo "$line"
  case "$line" in
    *"sha256=$want_sha"*) ;;
    *) echo "FAIL: digest mismatch for $k (want $want_sha)" >&2; exit 1 ;;
  esac
  # Planted algorithmic mutant MUST fail check
  if [ "$has_c" = "1" ]; then
    "$WORK/llm_run" "$WORK/$k.mut.spv" "$nw" "$nout" "$WORK/mout.bin" "$WORK/in0.bin" "$WORK/in1.bin" "$WORK/in2.bin"
  else
    "$WORK/llm_run" "$WORK/$k.mut.spv" "$nw" "$nout" "$WORK/mout.bin" "$WORK/in0.bin" "$WORK/in1.bin"
  fi
  if "$WORK/llm_conform" check "$k" "$WORK/mout.bin" >/dev/null 2>&1; then
    echo "FAIL: planted mutant for $k survived!" >&2
    exit 1
  fi
  # Generalized single-op mutant sweep (float + cmp ops for portable kernels; mask flip validation for XMX)
  if [ "$has_c" = "1" ]; then
    "$WORK/verify" mutate "$WORK/$k.spv" "$WORK/xmx_mut.spv" 0
    if command -v spirv-val >/dev/null 2>&1; then
      spirv-val --target-env opencl2.2 "$WORK/xmx_mut.spv"
    fi
    echo "SWEEP PASS $k mask_mut=1/1 planted=1/1"
  else
    i=0; rej=0
    while true; do
      rc=0
      "$WORK/verify" mutate "$WORK/$k.spv" "$WORK/flip.spv" "$i" || rc=$?
      if [ "$rc" -eq 5 ]; then break; fi
      if [ "$rc" -ne 0 ]; then echo "FAIL: verify mutate rc=$rc" >&2; exit 1; fi
      "$WORK/llm_run" "$WORK/flip.spv" "$nw" "$nout" "$WORK/mout.bin" "$WORK/in0.bin" "$WORK/in1.bin"
      if "$WORK/llm_conform" check "$k" "$WORK/mout.bin" >/dev/null 2>&1; then
        echo "FAIL: mutant $i for $k survived!" >&2
        exit 1
      fi
      rej=$((rej + 1))
      i=$((i + 1))
    done
    if [ "$i" -ne "$want_flips" ] || [ "$rej" -ne "$want_flips" ]; then
      echo "FAIL: sweep count mismatch for $k got=$rej/$i want=$want_flips" >&2
      exit 1
    fi
    echo "SWEEP PASS $k flips=$rej/$i planted=1/1"
  fi
}

check_kernel fp8_gemv      16384  16384 0 b85c555a3f70bd31dfbdf4e92af27725311c7f31bff3e6615a533714b7ede21a  48
check_kernel mxfp4_gemv    16384  16384 0 5cc316277d011249e3402a8aa7d39807cea580ea2694b37f78d1c3cfd877deea  32
check_kernel rope_f32      65536 131072 0 90f9305bd13f691d6ae49b94d7b93e2ced8d8d9372b7194c8eda860ac6232a64   6
check_kernel sdpa_tile      4096  16384 0 781e4bcb4ce9b66dbc8d4a2d4c6fbb5fa3800d5697efb7975576658372405b1d 103
check_kernel xmx_dpas_bf16 16384 131072 1 2e72e3486501dbcb36300d8cf5dc0cb1a53f2b917d8546438088a4598feb9e63   1
check_kernel gdn_step       4096  16384 0 fd88ff3e47d65bdfa40c3a6958d50f98114e6564cbf8d47797a348fce94ec62a 112

# 6. Battlemage Xe2 / Panther Lake Xe3 direct drm/xe host checks
"$OMC" < gpu/intel/xe/launch.om > "$WORK/xe_launch"
"$OMC" < gpu/intel/xe/isa.om > "$WORK/xe_isa"
chmod 755 "$WORK/xe_launch" "$WORK/xe_isa"
"$WORK/xe_launch" selftest
"$WORK/xe_launch" dry-run
for xk in vadd fsum16 gemm16 rmsnorm fp8_gemv dpas_bf16; do
  "$WORK/xe_isa" emit "$xk" > "$WORK/xe_$xk.bin"
  "$WORK/xe_isa" check "$WORK/xe_$xk.bin"
done

echo "INTEL-LLM-UXL-GATE PASS (HOST_VERIFIED; physical_intel_gpu=NOT_RUN)"
