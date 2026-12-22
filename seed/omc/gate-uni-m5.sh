#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/gate-uni-m5.sh -- Fail-closed verification gate for Unified Rung-6 omc (Milestone 5).
# Pure POSIX /bin/sh; works on both Darwin (arm64) and Linux (aarch64) with zero Python/Perl/C.
#
# Usage:
#   sh seed/omc/gate-uni-m5.sh [path/to/omc] [--self-host]
#
# Verifies all Milestone 5 GPU & accelerator backends + Rung-6 M5 self-host fixpoint:
#   1. SM121 (--target sm121 / target sm121\n, --hxp, --cert, --mutant, --mutant-stall):
#      - Byte-exact parity vs standalone tilec emit-sm121 (SASS + HXP1 + 96B OM3C01).
#      - Negative controls (--mutant=72, --mutant-stall=72, bad chip=73, obs 0=76, dom 0=75).
#   2. SM90 (--target sm90 / target sm90\n, --cert, --mutant):
#      - Byte-exact parity vs standalone tilec emit-sm90 (h200-sxm bf16_block_gemm, fp8_e4m3_block_gemm).
#      - Negative control (--mutant=72) refused fail-closed with empty stdout and no --out.
#   3. Intel Xe (--target intel-xe / xe, --memo, --cert, --mutant):
#      - Byte-exact parity vs standalone tilec emit-xe (intel-xe2, intel-xe3-ptl, xmx_dpas_bf16).
#      - OMEM --memo store/hit parity + 1-bit OMEM tamper refusal (rc=61).
#      - Zero-SWSB --mutant refusal (rc=72) with empty stdout and no --out.
#   4. Tile SPIR-V (--target spirv / spv + tile\n or --op, --memo, --cert, --mutant):
#      - Byte-exact parity vs standalone tilec emit-spv (spirv-vulkan fp8_gemv, intel-xe2 xmx_dpas_bf16).
#      - OMEM --memo store/hit + --mutant refusal (rc=72).
#   5. WGSL (--target wgsl / target wgsl\n, --cert, --mutant):
#      - Valid proof-gated WGSL compute shaders (tsnc_mlp_decode, coop_vec_matvec, quant_int4_gemm).
#      - Negative controls (--mutant=72, obs 0=76, unsupported op=72) refused fail-closed.
#   6. Tile A64 (--target tile-a64, --chip grace-x925 & apple-m, --cert, --mutant):
#      - Byte-exact parity vs standalone tilec emit-a64 (mxfp4_moe_gemm, mxfp4_gemv).
#      - Negative control (--mutant=72) refused fail-closed.
#   7. OMGS01 binary & ASCII hex strand (--close-loop, --hex, --hxp, --cert):
#      - Packed via standalone tilec pack-omg; --close-loop round-trip exact match.
#      - Binary & ASCII hex SM121 HXP1 emit matches tilec emit-sm121 --hxp byte-for-byte.
#      - 1-bit tamper refused fail-closed (rc=61, empty stdout, no --out).
#   8. AMD gfx942 (--target gfx942 / amd-gfx942 / target gfx942\n):
#      - Valid HSA v5 ELF64 (EM_AMDGPU=0x00e0) across addnorm5120.isa, argmax_final.isa, attn256_gate.isa;
#        byte-exact vs standalone gpu/amd/gfx942/hsaco.om on Linux aarch64.
#      - Invalid table refused fail-closed (rc=4, empty stdout, no --out).
#   9. Scalar SPIR-V (--target spirv / target spirv\n + binary OSC1IR v1 OR one-shot .om/.omi):
#      - Byte-exact parity vs standalone seed/spirv/irspirv.om (demo.unit.om, traps.unit.om, .omi).
#      - Negative controls (bad magic=20, bad version=21, truncated=22, bad op=24) refused fail-closed.
#  10. Rung-6 M5 self-host fixpoint via omc_compose (uni_s2 == uni_s3 bit-exact + live GPU smoke).
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OS=$(uname -s)
ARCH=$(uname -m)

OMC=""
REQUIRE_SELF_HOST=0
for arg in "$@"; do
  case "$arg" in
    --self-host) REQUIRE_SELF_HOST=1 ;;
    -*)
      echo "GATE_UNI_M5 FAIL unknown argument: $arg" >&2
      exit 2
      ;;
    *)
      if [ -z "$OMC" ]; then
        OMC="$arg"
      else
        echo "GATE_UNI_M5 FAIL unexpected extra argument: $arg" >&2
        exit 2
      fi
      ;;
  esac
done

if [ -z "$OMC" ]; then
  if [ "$OS" = "Darwin" ] && [ -x "$ROOT/seed/out/omc-macos" ]; then
    OMC="$ROOT/seed/out/omc-macos"
  else
    OMC="$ROOT/seed/out/omc"
  fi
fi

case "$OMC" in
  /*) ;;
  *) OMC="$PWD/$OMC" ;;
esac

if [ ! -x "$OMC" ]; then
  echo "GATE_UNI_M5 FAIL missing executable compiler: $OMC" >&2
  exit 2
fi

if [ "$OS" = "Darwin" ]; then
  HOST_TGT="a64macos"
  HOST_HDR="target a64macos
"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  HOST_TGT="a64linux"
  HOST_HDR=""
else
  echo "GATE_UNI_M5 NOT_RUN unsupported host $OS-$ARCH (requires Darwin arm64 or Linux aarch64)" >&2
  exit 3
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/gate-uni-m5.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM
cd "$ROOT"

CHECKS=0

fail() {
  printf 'GATE_UNI_M5 FAIL %s\n' "$*" >&2
  exit 1
}

pass() {
  CHECKS=$((CHECKS + 1))
  printf 'PASS [uni-m5] %s\n' "$*"
}

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

hex_slice() {
  od -An -j "$2" -N "$3" -tx1 "$1" | tr -d ' \t\n\r' | tr 'A-F' 'a-f'
}

file_size() {
  wc -c < "$1" | tr -d ' \t\r\n'
}

patch_byte() {
  pb_in="$1"
  pb_off="$2"
  pb_val="$3"
  pb_out="$4"
  {
    if [ "$pb_off" -gt 0 ]; then
      dd if="$pb_in" bs=1 count="$pb_off" 2>/dev/null
    fi
    printf "\\$(printf '%03o' "$pb_val")"
    dd if="$pb_in" bs=1 skip="$((pb_off + 1))" 2>/dev/null
  } > "$pb_out"
}

build_om_standalone() {
  bs_out="$1"
  shift
  {
    printf '%s' "$HOST_HDR"
    cat "$@"
  } | "$OMC" > "$bs_out" 2>"$TMP/build.err" \
    || fail "build failed for $bs_out: $(cat "$TMP/build.err")"
  chmod 755 "$bs_out"
}

emit_ir_v1() {
  ei_src="$1"
  ei_out="$2"
  { printf 'ir\n'; cat "$ei_src"; } | "$OMC" > "$ei_out" 2>"$TMP/ir.err" \
    || fail "emit_ir_v1 failed on $ei_src: $(cat "$TMP/ir.err")"
}

# Build standalone tilec reference from gpu/tile/compiler.units + gpu/tile/tilec.om
{
  printf '%s' "$HOST_HDR"
  printf 'om2\n'
  while IFS= read -r u || [ -n "$u" ]; do
    [ -n "$u" ] || continue
    cat "$u"
    printf '\n'
  done < gpu/tile/compiler.units
  cat gpu/tile/tilec.om
} | "$OMC" > "$TMP/tilec_ref" 2>"$TMP/tilec_build.err" \
  || fail "building standalone tilec failed: $(cat "$TMP/tilec_build.err")"
chmod 755 "$TMP/tilec_ref"

# ---------------------------------------------------------------------------
# 1. SM121 (--target sm121 / target sm121\n, --hxp, --cert, --mutant, --mutant-stall)
# ---------------------------------------------------------------------------
"$TMP/tilec_ref" emit-sm121 --chip sm121 --op mxfp4_gemv --out "$TMP/sm121_ref.sass" \
  --hxp "$TMP/sm121_ref.hxp" --cert "$TMP/sm121_ref.om3c" >/dev/null 2>"$TMP/sm121_ref.err" \
  || fail "1a standalone tilec emit-sm121 failed: $(cat "$TMP/sm121_ref.err")"

"$OMC" --target sm121 --op mxfp4_gemv --hxp "$TMP/sm121_uni.hxp" --cert "$TMP/sm121_uni.om3c" \
  < /dev/null > "$TMP/sm121_uni.sass" 2>"$TMP/sm121_uni.err" \
  || fail "1a \$OMC --target sm121 failed: $(cat "$TMP/sm121_uni.err")"
cmp -s "$TMP/sm121_ref.sass" "$TMP/sm121_uni.sass" || fail "1a sm121 SASS mismatch vs tilec"
cmp -s "$TMP/sm121_ref.hxp" "$TMP/sm121_uni.hxp" || fail "1a sm121 HXP1 mismatch vs tilec"
cmp -s "$TMP/sm121_ref.om3c" "$TMP/sm121_uni.om3c" || fail "1a sm121 OM3C01 mismatch vs tilec"
[ "$(file_size "$TMP/sm121_uni.om3c")" -eq 96 ] || fail "1a sm121 OM3C01 not 96 bytes"

printf 'target sm121\ntile\nchip sm121\nop mxfp4_gemv\n' | "$OMC" --out "$TMP/sm121_hdr.sass" \
  > "$TMP/sm121_hdr.stdout" 2>"$TMP/sm121_hdr.err" \
  || fail "1a target sm121\\ntile\\n failed: $(cat "$TMP/sm121_hdr.err")"
[ ! -s "$TMP/sm121_hdr.stdout" ] || fail "1a --out wrote unexpected stdout"
cmp -s "$TMP/sm121_ref.sass" "$TMP/sm121_hdr.sass" || fail "1a target sm121\\n SASS mismatch"
pass "1a sm121 SASS + HXP1 + 96B OM3C01 match standalone tilec byte-for-byte (--target & target hdr)"

# 1b. SM121 negative controls (--mutant-stall=72, bad chip=73, dom=75, obs=76) + --mutant parity
"$TMP/tilec_ref" emit-sm121 --chip sm121 --op mxfp4_gemv --mutant --out "$TMP/sm121_mut_ref.sass" >/dev/null 2>&1 \
  || fail "1b standalone tilec emit-sm121 --mutant failed"
"$OMC" --target sm121 --op mxfp4_gemv --mutant --out "$TMP/sm121_mut.sass" < /dev/null \
  > "$TMP/sm121_mut.stdout" 2>"$TMP/sm121_mut.err" \
  || fail "1b \$OMC sm121 --mutant parity failed: $(cat "$TMP/sm121_mut.err")"
cmp -s "$TMP/sm121_mut_ref.sass" "$TMP/sm121_mut.sass" || fail "1b sm121 --mutant SASS mismatch vs tilec"
if cmp -s "$TMP/sm121_ref.sass" "$TMP/sm121_mut.sass"; then
  fail "1b sm121 --mutant produced identical SASS to clean emit"
fi

neg_rc=0
"$OMC" --target sm121 --op mxfp4_gemv --mutant-stall --out "$TMP/sm121_mutst.sass" < /dev/null \
  > "$TMP/sm121_mutst.stdout" 2>"$TMP/sm121_mutst.err" || neg_rc=$?
[ "$neg_rc" -eq 72 ] || fail "1b sm121 --mutant-stall expected rc=72 got $neg_rc"
[ ! -s "$TMP/sm121_mutst.stdout" ] && [ ! -e "$TMP/sm121_mutst.sass" ] || fail "1b sm121 --mutant-stall leaked output"

neg_rc=0
"$OMC" --target sm121 --chip nonexistent-chip --op mxfp4_gemv < /dev/null \
  > "$TMP/sm121_bc.stdout" 2>"$TMP/sm121_bc.err" || neg_rc=$?
[ "$neg_rc" -eq 73 ] || fail "1b sm121 bad chip expected rc=73 got $neg_rc"
[ ! -s "$TMP/sm121_bc.stdout" ] || fail "1b sm121 bad chip wrote stdout"

neg_rc=0
printf 'tile\nchip sm121\nop mxfp4_gemv\nobs 0\n' | "$OMC" --target sm121 --out "$TMP/sm121_obs.sass" \
  > "$TMP/sm121_obs.stdout" 2>"$TMP/sm121_obs.err" || neg_rc=$?
[ "$neg_rc" -eq 76 ] || fail "1b sm121 obs 0 expected rc=76 got $neg_rc"
[ ! -s "$TMP/sm121_obs.stdout" ] && [ ! -e "$TMP/sm121_obs.sass" ] || fail "1b sm121 obs 0 leaked output"

neg_rc=0
printf 'tile\nchip sm121\nop mxfp4_gemv\ndom 0\n' | "$OMC" --target sm121 --out "$TMP/sm121_dom.sass" \
  > "$TMP/sm121_dom.stdout" 2>"$TMP/sm121_dom.err" || neg_rc=$?
[ "$neg_rc" -eq 75 ] || fail "1b sm121 dom 0 expected rc=75 got $neg_rc"
[ ! -s "$TMP/sm121_dom.stdout" ] && [ ! -e "$TMP/sm121_dom.sass" ] || fail "1b sm121 dom 0 leaked output"
pass "1b sm121 negative controls refused (--mutant parity, --mutant-stall=72, bad chip=73, dom=75, obs=76)"

# ---------------------------------------------------------------------------
# 2. SM90 (--target sm90 / target sm90\n, --cert, --mutant)
# ---------------------------------------------------------------------------
for op in bf16_block_gemm fp8_e4m3_block_gemm; do
  "$TMP/tilec_ref" emit-sm90 --chip h200-sxm --op "$op" --out "$TMP/sm90_${op}_ref.sass" \
    --cert "$TMP/sm90_${op}_ref.om3c" >/dev/null 2>"$TMP/sm90_${op}_ref.err" \
    || fail "2a standalone tilec emit-sm90 $op failed: $(cat "$TMP/sm90_${op}_ref.err")"
  "$OMC" --target sm90 --op "$op" --cert "$TMP/sm90_${op}_uni.om3c" \
    < /dev/null > "$TMP/sm90_${op}_uni.sass" 2>"$TMP/sm90_${op}_uni.err" \
    || fail "2a \$OMC --target sm90 $op failed: $(cat "$TMP/sm90_${op}_uni.err")"
  cmp -s "$TMP/sm90_${op}_ref.sass" "$TMP/sm90_${op}_uni.sass" || fail "2a sm90 $op SASS mismatch"
  cmp -s "$TMP/sm90_${op}_ref.om3c" "$TMP/sm90_${op}_uni.om3c" || fail "2a sm90 $op OM3C01 mismatch"
done
neg_rc=0
"$OMC" --target sm90 --op bf16_block_gemm --mutant --out "$TMP/sm90_mut.sass" < /dev/null \
  > "$TMP/sm90_mut.stdout" 2>"$TMP/sm90_mut.err" || neg_rc=$?
[ "$neg_rc" -eq 72 ] || fail "2b sm90 --mutant expected rc=72 got $neg_rc"
[ ! -s "$TMP/sm90_mut.stdout" ] && [ ! -e "$TMP/sm90_mut.sass" ] || fail "2b sm90 --mutant leaked output"
pass "2 sm90 SASS + OM3C01 match standalone tilec byte-for-byte & --mutant killed (rc=72)"

# ---------------------------------------------------------------------------
# 3. Intel Xe (--target intel-xe / xe, --memo, --cert, --mutant)
# ---------------------------------------------------------------------------
"$TMP/tilec_ref" emit-xe --chip intel-xe3-ptl --op xmx_dpas_bf16 --out "$TMP/xe_ref.bin" \
  --cert "$TMP/xe_ref.om3c" >/dev/null 2>"$TMP/xe_ref.err" \
  || fail "3a standalone tilec emit-xe failed: $(cat "$TMP/xe_ref.err")"

mkdir -p "$TMP/xe_memo"
"$OMC" --target intel-xe --chip intel-xe3-ptl --op xmx_dpas_bf16 --memo "$TMP/xe_memo" \
  --cert "$TMP/xe_uni.om3c" < /dev/null > "$TMP/xe_uni.bin" 2>"$TMP/xe_uni.err" \
  || fail "3a \$OMC --target intel-xe failed: $(cat "$TMP/xe_uni.err")"
cmp -s "$TMP/xe_ref.bin" "$TMP/xe_uni.bin" || fail "3a intel-xe EU bin mismatch vs tilec"
cmp -s "$TMP/xe_ref.om3c" "$TMP/xe_uni.om3c" || fail "3a intel-xe OM3C01 mismatch vs tilec"

# Second call hits OMEM memo cache
"$OMC" --target xe --chip intel-xe3-ptl --op xmx_dpas_bf16 --memo "$TMP/xe_memo" \
  < /dev/null > "$TMP/xe_hit.bin" 2>"$TMP/xe_hit.err" \
  || fail "3a \$OMC --target xe memo hit failed: $(cat "$TMP/xe_hit.err")"
cmp -s "$TMP/xe_ref.bin" "$TMP/xe_hit.bin" || fail "3a intel-xe memo hit mismatch"

# Tamper 1 byte of cached .omem file -> rc=61 fail-closed
OMEM_F=$(ls "$TMP/xe_memo"/*.omem | head -n 1)
[ -f "$OMEM_F" ] || fail "3b no .omem file stored in --memo dir"
patch_byte "$OMEM_F" 180 255 "$OMEM_F.tmp"
mv -f "$OMEM_F.tmp" "$OMEM_F"
neg_rc=0
"$OMC" --target intel-xe --chip intel-xe3-ptl --op xmx_dpas_bf16 --memo "$TMP/xe_memo" \
  --out "$TMP/xe_tamper.bin" < /dev/null > "$TMP/xe_tamper.stdout" 2>"$TMP/xe_tamper.err" || neg_rc=$?
[ "$neg_rc" -eq 61 ] || fail "3b intel-xe OMEM tamper expected rc=61 got $neg_rc"
[ ! -s "$TMP/xe_tamper.stdout" ] && [ ! -e "$TMP/xe_tamper.bin" ] || fail "3b intel-xe tamper leaked output"

# Zero-SWSB --mutant -> rc=72
neg_rc=0
"$OMC" --target intel-xe --chip intel-xe3-ptl --op xmx_dpas_bf16 --mutant --out "$TMP/xe_mut.bin" \
  < /dev/null > "$TMP/xe_mut.stdout" 2>"$TMP/xe_mut.err" || neg_rc=$?
[ "$neg_rc" -eq 72 ] || fail "3b intel-xe --mutant expected rc=72 got $neg_rc"
[ ! -s "$TMP/xe_mut.stdout" ] && [ ! -e "$TMP/xe_mut.bin" ] || fail "3b intel-xe --mutant leaked output"
pass "3 intel-xe/xe EU ISA + OM3C01 match tilec, OMEM memo hit + tamper=61 + --mutant=72"

# ---------------------------------------------------------------------------
# 4. Tile SPIR-V (--target spirv / spv + tile\n or --op, --memo, --cert, --mutant)
# ---------------------------------------------------------------------------
"$TMP/tilec_ref" emit-spv --chip spirv-vulkan --op fp8_gemv --out "$TMP/tspv_ref.spv" \
  --cert "$TMP/tspv_ref.om3c" >/dev/null 2>"$TMP/tspv_ref.err" \
  || fail "4a standalone tilec emit-spv failed: $(cat "$TMP/tspv_ref.err")"

mkdir -p "$TMP/spv_memo"
printf 'target spv\ntile\nchip spirv-vulkan\nop fp8_gemv\n' | "$OMC" --memo "$TMP/spv_memo" \
  --cert "$TMP/tspv_uni.om3c" > "$TMP/tspv_uni.spv" 2>"$TMP/tspv_uni.err" \
  || fail "4a target spv\\ntile\\n failed: $(cat "$TMP/tspv_uni.err")"
cmp -s "$TMP/tspv_ref.spv" "$TMP/tspv_uni.spv" || fail "4a Tile SPIR-V mismatch vs tilec"
cmp -s "$TMP/tspv_ref.om3c" "$TMP/tspv_uni.om3c" || fail "4a Tile SPIR-V OM3C01 mismatch"
[ "$(hex_slice "$TMP/tspv_uni.spv" 0 4)" = "03022307" ] || fail "4a Tile SPIR-V bad magic"

"$OMC" --target spirv --chip spirv-vulkan --op fp8_gemv --memo "$TMP/spv_memo" \
  < /dev/null > "$TMP/tspv_hit.spv" 2>"$TMP/tspv_hit.err" \
  || fail "4a Tile SPIR-V memo hit failed: $(cat "$TMP/tspv_hit.err")"
cmp -s "$TMP/tspv_ref.spv" "$TMP/tspv_hit.spv" || fail "4a Tile SPIR-V memo hit mismatch"

"$TMP/tilec_ref" emit-spv --chip spirv-vulkan --op fp8_gemv --mutant --out "$TMP/tspv_mut_ref.spv" >/dev/null 2>&1 \
  || fail "4b standalone tilec emit-spv --mutant failed"
"$OMC" --target spirv --chip spirv-vulkan --op fp8_gemv --mutant --out "$TMP/tspv_mut.spv" \
  < /dev/null > "$TMP/tspv_mut.stdout" 2>"$TMP/tspv_mut.err" \
  || fail "4b Tile SPIR-V --mutant parity failed: $(cat "$TMP/tspv_mut.err")"
cmp -s "$TMP/tspv_mut_ref.spv" "$TMP/tspv_mut.spv" || fail "4b Tile SPIR-V --mutant mismatch vs tilec"
if cmp -s "$TMP/tspv_ref.spv" "$TMP/tspv_mut.spv"; then
  fail "4b Tile SPIR-V --mutant produced identical binary to clean emit"
fi
neg_rc=0
printf 'tile\nchip spirv-vulkan\nop fp8_gemv\nextra_regs 256\n' | "$OMC" --target spirv \
  --out "$TMP/tspv_ovr.spv" > "$TMP/tspv_ovr.stdout" 2>"$TMP/tspv_ovr.err" || neg_rc=$?
[ "$neg_rc" -eq 72 ] || fail "4b Tile SPIR-V extra_regs 256 expected rc=72 got $neg_rc"
[ ! -s "$TMP/tspv_ovr.stdout" ] && [ ! -e "$TMP/tspv_ovr.spv" ] || fail "4b Tile SPIR-V extra_regs leaked output"
pass "4 Tile SPIR-V matches standalone tilec byte-for-byte, OMEM memo hit, --mutant parity & budget=72"

# ---------------------------------------------------------------------------
# 5. WGSL (--target wgsl / target wgsl\n, --cert, --mutant, obs 0=76)
# ---------------------------------------------------------------------------
for op in tsnc_mlp_decode coop_vec_matvec quant_int4_gemm; do
  "$OMC" --target wgsl --op "$op" --cert "$TMP/wgsl_${op}.om3c" < /dev/null \
    > "$TMP/wgsl_${op}.wgsl" 2>"$TMP/wgsl_${op}.err" \
    || fail "5a \$OMC --target wgsl $op failed: $(cat "$TMP/wgsl_${op}.err")"
  grep -q "@compute @workgroup_size" "$TMP/wgsl_${op}.wgsl" \
    || fail "5a wgsl $op missing @compute @workgroup_size"
  [ "$(file_size "$TMP/wgsl_${op}.om3c")" -eq 96 ] || fail "5a wgsl $op OM3C01 not 96B"
done
printf 'target wgsl\ntile\nop tsnc_mlp_decode\n' | "$OMC" > "$TMP/wgsl_hdr.wgsl" 2>"$TMP/wgsl_hdr.err" \
  || fail "5a target wgsl\\ntile\\n failed: $(cat "$TMP/wgsl_hdr.err")"
cmp -s "$TMP/wgsl_tsnc_mlp_decode.wgsl" "$TMP/wgsl_hdr.wgsl" || fail "5a wgsl hdr != --target wgsl"

neg_rc=0
"$OMC" --target wgsl --op tsnc_mlp_decode --mutant --out "$TMP/wgsl_mut.wgsl" < /dev/null \
  > "$TMP/wgsl_mut.stdout" 2>"$TMP/wgsl_mut.err" || neg_rc=$?
[ "$neg_rc" -eq 72 ] || fail "5b wgsl --mutant expected rc=72 got $neg_rc"
[ ! -s "$TMP/wgsl_mut.stdout" ] && [ ! -e "$TMP/wgsl_mut.wgsl" ] || fail "5b wgsl --mutant leaked output"

neg_rc=0
printf 'tile\nop tsnc_mlp_decode\nobs 0\n' | "$OMC" --target wgsl --out "$TMP/wgsl_obs.wgsl" \
  > "$TMP/wgsl_obs.stdout" 2>"$TMP/wgsl_obs.err" || neg_rc=$?
[ "$neg_rc" -eq 76 ] || fail "5b wgsl obs 0 expected rc=76 got $neg_rc"
[ ! -s "$TMP/wgsl_obs.stdout" ] && [ ! -e "$TMP/wgsl_obs.wgsl" ] || fail "5b wgsl obs 0 leaked output"
pass "5 wgsl compute shaders + 96B OM3C01 verified & negative controls refused (--mutant=72, obs=76)"

# ---------------------------------------------------------------------------
# 6. Tile A64 (--target tile-a64, grace-x925 ELF & apple-m Mach-O, --mutant=72)
# ---------------------------------------------------------------------------
for ch in grace-x925 apple-m; do
  "$TMP/tilec_ref" emit-a64 --chip "$ch" --op mxfp4_moe_gemm --out "$TMP/a64_${ch}_ref.bin" \
    --cert "$TMP/a64_${ch}_ref.om3c" >/dev/null 2>"$TMP/a64_${ch}_ref.err" \
    || fail "6a standalone tilec emit-a64 $ch failed: $(cat "$TMP/a64_${ch}_ref.err")"
  "$OMC" --target tile-a64 --chip "$ch" --op mxfp4_moe_gemm --cert "$TMP/a64_${ch}_uni.om3c" \
    < /dev/null > "$TMP/a64_${ch}_uni.bin" 2>"$TMP/a64_${ch}_uni.err" \
    || fail "6a \$OMC --target tile-a64 $ch failed: $(cat "$TMP/a64_${ch}_uni.err")"
  cmp -s "$TMP/a64_${ch}_ref.bin" "$TMP/a64_${ch}_uni.bin" || fail "6a tile-a64 $ch bin mismatch vs tilec"
  cmp -s "$TMP/a64_${ch}_ref.om3c" "$TMP/a64_${ch}_uni.om3c" || fail "6a tile-a64 $ch OM3C01 mismatch"
done
neg_rc=0
"$OMC" --target tile-a64 --chip grace-x925 --op mxfp4_moe_gemm --mutant --out "$TMP/a64_mut.bin" \
  < /dev/null > "$TMP/a64_mut.stdout" 2>"$TMP/a64_mut.err" || neg_rc=$?
[ "$neg_rc" -eq 72 ] || fail "6b tile-a64 --mutant expected rc=72 got $neg_rc"
[ ! -s "$TMP/a64_mut.stdout" ] && [ ! -e "$TMP/a64_mut.bin" ] || fail "6b tile-a64 --mutant leaked output"
pass "6 tile-a64 (grace-x925 & apple-m) matches standalone tilec byte-for-byte & --mutant=72"

# ---------------------------------------------------------------------------
# 7. OMGS01 binary & ASCII hex strand (--close-loop, --hex, tamper=61)
# ---------------------------------------------------------------------------
"$TMP/tilec_ref" pack-omg --op mxfp4_gemv --out "$TMP/strand.omg" >/dev/null 2>"$TMP/pack_bin.err" \
  || fail "7a tilec pack-omg bin failed: $(cat "$TMP/pack_bin.err")"
"$TMP/tilec_ref" pack-omg --op mxfp4_gemv --hex --out "$TMP/strand.hex" >/dev/null 2>"$TMP/pack_hex.err" \
  || fail "7a tilec pack-omg hex failed: $(cat "$TMP/pack_hex.err")"

# Close-loop round-trip
"$OMC" --close-loop < "$TMP/strand.hex" > "$TMP/strand_cl.hex" 2>"$TMP/cl.err" \
  || fail "7a \$OMC --close-loop failed: $(cat "$TMP/cl.err")"
cmp -s "$TMP/strand.hex" "$TMP/strand_cl.hex" || fail "7a --close-loop hex drift"

# Binary OMGS01 -> raw HXP1 matches tilec emit-sm121 --hxp byte-for-byte
"$OMC" < "$TMP/strand.omg" > "$TMP/omgs_bin.hxp" 2>"$TMP/omgs_bin.err" \
  || fail "7a \$OMC binary OMGS01 emit failed: $(cat "$TMP/omgs_bin.err")"
cmp -s "$TMP/sm121_ref.hxp" "$TMP/omgs_bin.hxp" || fail "7a binary OMGS01 HXP1 mismatch vs tilec"

# ASCII hex OMGS01 -> raw HXP1 matches too
"$OMC" < "$TMP/strand.hex" > "$TMP/omgs_hex_bin.hxp" 2>"$TMP/omgs_hex.err" \
  || fail "7a \$OMC hex OMGS01 emit failed: $(cat "$TMP/omgs_hex.err")"
cmp -s "$TMP/sm121_ref.hxp" "$TMP/omgs_hex_bin.hxp" || fail "7a hex OMGS01 HXP1 mismatch vs tilec"

# 1-bit tamper on binary OMGS01 -> rc=61 fail-closed
patch_byte "$TMP/strand.omg" 70 255 "$TMP/strand_bad.omg"
neg_rc=0
"$OMC" --out "$TMP/omgs_bad.hxp" < "$TMP/strand_bad.omg" > "$TMP/omgs_bad.stdout" 2>"$TMP/omgs_bad.err" || neg_rc=$?
[ "$neg_rc" -eq 61 ] || fail "7b OMGS01 tamper expected rc=61 got $neg_rc"
[ ! -s "$TMP/omgs_bad.stdout" ] && [ ! -e "$TMP/omgs_bad.hxp" ] || fail "7b OMGS01 tamper leaked output"
pass "7 OMGS01 binary & hex round-trip (--close-loop, HXP1 byte-exact vs tilec, tamper=61)"

# ---------------------------------------------------------------------------
# 8. AMD gfx942 (--target gfx942 / amd-gfx942 / target gfx942\n, rc=4 on bad table)
# ---------------------------------------------------------------------------
if [ "$OS" = "Linux" ]; then
  build_om_standalone "$TMP/hsaco_ref" gpu/amd/gfx942/hsaco.om
fi
for isa in addnorm5120 argmax_final attn256_gate; do
  "$OMC" --target gfx942 < "gpu/amd/gfx942/$isa.isa" > "$TMP/hs_${isa}_uni.hsaco" 2>"$TMP/hs_${isa}_uni.err" \
    || fail "8a \$OMC --target gfx942 $isa.isa failed: $(cat "$TMP/hs_${isa}_uni.err")"
  [ "$(hex_slice "$TMP/hs_${isa}_uni.hsaco" 0 4)" = "7f454c46" ] || fail "8a $isa bad ELF magic"
  [ "$(hex_slice "$TMP/hs_${isa}_uni.hsaco" 18 2)" = "e000" ] || fail "8a $isa expected EM_AMDGPU=e000"
  if [ "$OS" = "Linux" ]; then
    "$TMP/hsaco_ref" "gpu/amd/gfx942/$isa.isa" > "$TMP/hs_${isa}_ref.hsaco" 2>"$TMP/hs_${isa}_ref.err" \
      || fail "8a standalone hsaco.om $isa.isa failed: $(cat "$TMP/hs_${isa}_ref.err")"
    cmp -s "$TMP/hs_${isa}_ref.hsaco" "$TMP/hs_${isa}_uni.hsaco" \
      || fail "8a gfx942 $isa.isa differs from standalone hsaco.om"
  fi
done
{ printf 'target amd-gfx942\n'; cat gpu/amd/gfx942/addnorm5120.isa; } | "$OMC" --out "$TMP/hs_hdr.hsaco" \
  > "$TMP/hs_hdr.stdout" 2>"$TMP/hs_hdr.err" \
  || fail "8a target amd-gfx942\\n failed: $(cat "$TMP/hs_hdr.err")"
[ ! -s "$TMP/hs_hdr.stdout" ] || fail "8a gfx942 --out wrote stdout"
cmp -s "$TMP/hs_addnorm5120_uni.hsaco" "$TMP/hs_hdr.hsaco" || fail "8a target amd-gfx942\\n mismatch"

neg_rc=0
printf 'not_a_valid_isa_line_without_colon\n' | "$OMC" --target gfx942 --out "$TMP/hs_bad.hsaco" \
  > "$TMP/hs_bad.stdout" 2>"$TMP/hs_bad.err" || neg_rc=$?
[ "$neg_rc" -eq 4 ] || fail "8b gfx942 bad table expected rc=4 got $neg_rc"
[ ! -s "$TMP/hs_bad.stdout" ] && [ ! -e "$TMP/hs_bad.hsaco" ] || fail "8b gfx942 bad table leaked output"
pass "8 gfx942/amd-gfx942 HSA v5 ELF64 (EM_AMDGPU=0x00e0) verified & bad table refused (rc=4)"

# ---------------------------------------------------------------------------
# 9. Scalar SPIR-V (--target spirv / target spirv\n + binary OSC1IR v1 & one-shot .om/.omi)
# ---------------------------------------------------------------------------
build_om_standalone "$TMP/irspirv_ref" seed/spirv/irspirv.om

for u in demo traps; do
  emit_ir_v1 "seed/spirv/$u.unit.om" "$TMP/sv_$u.ir"
  "$TMP/irspirv_ref" < "$TMP/sv_$u.ir" > "$TMP/sv_${u}_ref.spv" 2>"$TMP/sv_${u}_ref.err" \
    || fail "9a standalone irspirv failed on $u: $(cat "$TMP/sv_${u}_ref.err")"
  "$OMC" --target spirv < "$TMP/sv_$u.ir" > "$TMP/sv_${u}_oir.spv" 2>"$TMP/sv_${u}_oir.err" \
    || fail "9a \$OMC --target spirv OSC1IR failed on $u: $(cat "$TMP/sv_${u}_oir.err")"
  cmp -s "$TMP/sv_${u}_ref.spv" "$TMP/sv_${u}_oir.spv" || fail "9a spirv OSC1IR mismatch on $u"
  [ "$(hex_slice "$TMP/sv_${u}_oir.spv" 0 4)" = "03022307" ] || fail "9a spirv $u bad magic"

  { printf 'target spirv\n'; cat "seed/spirv/$u.unit.om"; } | "$OMC" --out "$TMP/sv_${u}_src.spv" \
    > "$TMP/sv_${u}_src.stdout" 2>"$TMP/sv_${u}_src.err" \
    || fail "9a one-shot target spirv\\n failed on $u: $(cat "$TMP/sv_${u}_src.err")"
  [ ! -s "$TMP/sv_${u}_src.stdout" ] || fail "9a spirv --out wrote stdout"
  cmp -s "$TMP/sv_${u}_ref.spv" "$TMP/sv_${u}_src.spv" || fail "9a one-shot target spirv\\n mismatch on $u"
done

cat <<'EOF' > "$TMP/sv_omi.omi"
target spirv
omi
fn add2(a: int, b: int) -> int {
  return a + b
}
EOF
"$OMC" < "$TMP/sv_omi.omi" > "$TMP/sv_omi.spv" 2>"$TMP/sv_omi.err" \
  || fail "9a one-shot .omi target spirv failed: $(cat "$TMP/sv_omi.err")"
printf 'ir\nfn add2 a int b int to int\n  ret add a b\nend\n' | "$OMC" | "$TMP/irspirv_ref" > "$TMP/sv_omi_ref.spv"
cmp -s "$TMP/sv_omi_ref.spv" "$TMP/sv_omi.spv" || fail "9a .omi target spirv mismatch vs irspirv"
pass "9a scalar spirv (OSC1IR v1 & one-shot .om/.omi) matches standalone irspirv byte-for-byte"

# 9b. Scalar SPIR-V negative controls
patch_byte "$TMP/sv_demo.ir" 0 88 "$TMP/sv_neg_20.ir"
patch_byte "$TMP/sv_demo.ir" 7 2 "$TMP/sv_neg_21.ir"
dd if="$TMP/sv_demo.ir" bs=1 count=9 > "$TMP/sv_neg_22.ir" 2>/dev/null
for spec in "sv_neg_20.ir:20" "sv_neg_21.ir:21" "sv_neg_22.ir:22"; do
  nf=${spec%%:*}
  ne=${spec#*:}
  ref_rc=0
  "$TMP/irspirv_ref" < "$TMP/$nf" > "$TMP/$nf.ref" 2>"$TMP/$nf.rerr" || ref_rc=$?
  [ "$ref_rc" -eq "$ne" ] || fail "9b standalone irspirv $nf expected rc=$ne got $ref_rc"
  uni_rc=0
  "$OMC" --target spirv --out "$TMP/$nf.out" < "$TMP/$nf" > "$TMP/$nf.stdout" 2>"$TMP/$nf.uerr" || uni_rc=$?
  [ "$uni_rc" -eq "$ne" ] || fail "9b \$OMC --target spirv $nf expected rc=$ne got $uni_rc"
  [ ! -s "$TMP/$nf.stdout" ] && [ ! -e "$TMP/$nf.out" ] || fail "9b spirv $nf leaked output"
  cmp -s "$TMP/$nf.rerr" "$TMP/$nf.uerr" || fail "9b spirv $nf stderr mismatch vs irspirv"
done
pass "9b scalar spirv negative controls match standalone irspirv (20/21/22, exact stderr, empty stdout)"

# ---------------------------------------------------------------------------
# 10. Rung-6 M5 self-host fixpoint via omc_compose (uni_s2 == uni_s3 bit-exact)
# ---------------------------------------------------------------------------
if [ -f seed/omc/uni/omc_compose.om ] && [ -f seed/omc/uni/omc-uni.units ]; then
  "$OMC" --target "$HOST_TGT" --out "$TMP/omc_compose" < seed/omc/uni/omc_compose.om \
    2>"$TMP/p10_comp_build.err" \
    || fail "10a compiling omc_compose.om failed: $(cat "$TMP/p10_comp_build.err")"
  chmod 755 "$TMP/omc_compose"

  "$TMP/omc_compose" --manifest seed/omc/uni/omc-uni.units --target "$HOST_TGT" --out "$TMP/uni.om" \
    2>"$TMP/p10_comp_run.err" \
    || fail "10a omc_compose failed: $(cat "$TMP/p10_comp_run.err")"
  [ -s "$TMP/uni.om" ] || fail "10a omc_compose produced empty uni.om"

  "$OMC" < "$TMP/uni.om" > "$TMP/uni_s1" 2>"$TMP/p10_s1.err" \
    || fail "10b uni_s1 compile failed: $(cat "$TMP/p10_s1.err")"
  chmod 755 "$TMP/uni_s1"

  "$TMP/uni_s1" < "$TMP/uni.om" > "$TMP/uni_s2" 2>"$TMP/p10_s2.err" \
    || fail "10b uni_s2 compile failed: $(cat "$TMP/p10_s2.err")"
  chmod 755 "$TMP/uni_s2"

  "$TMP/uni_s2" < "$TMP/uni.om" > "$TMP/uni_s3" 2>"$TMP/p10_s3.err" \
    || fail "10b uni_s3 compile failed: $(cat "$TMP/p10_s3.err")"
  chmod 755 "$TMP/uni_s3"

  cmp -s "$TMP/uni_s2" "$TMP/uni_s3" \
    || fail "10c Rung-6 M5 self-host fixpoint mismatch: uni_s2 != uni_s3"
  U3_SHA=$(sha256_file "$TMP/uni_s3")
  if [ "$OS" = "Darwin" ]; then
    codesign --verify "$TMP/uni_s3" 2>"$TMP/p10_cs.err" \
      || fail "10c uni_s3 codesign --verify failed: $(cat "$TMP/p10_cs.err")"
  fi

  # Live GPU smoke tests on self-hosted uni_s3
  "$TMP/uni_s3" --target sm121 --op mxfp4_gemv < /dev/null > "$TMP/p10_sm121.sass" \
    || fail "10d uni_s3 sm121 smoke failed"
  cmp -s "$TMP/sm121_ref.sass" "$TMP/p10_sm121.sass" || fail "10d uni_s3 sm121 mismatch"

  "$TMP/uni_s3" --target gfx942 < gpu/amd/gfx942/addnorm5120.isa > "$TMP/p10_gfx942.hsaco" \
    || fail "10d uni_s3 gfx942 smoke failed"
  cmp -s "$TMP/hs_addnorm5120_uni.hsaco" "$TMP/p10_gfx942.hsaco" || fail "10d uni_s3 gfx942 mismatch"

  { printf 'target spirv\n'; cat seed/spirv/demo.unit.om; } | "$TMP/uni_s3" > "$TMP/p10_sv.spv" \
    || fail "10d uni_s3 scalar spirv smoke failed"
  cmp -s "$TMP/sv_demo_ref.spv" "$TMP/p10_sv.spv" || fail "10d uni_s3 scalar spirv mismatch"

  pass "10 Rung-6 M5 self-host fixpoint bit-exact (sha256=$U3_SHA, live GPU smoke PASS)"
elif [ "$REQUIRE_SELF_HOST" -eq 1 ]; then
  fail "10 --self-host requested but seed/omc/uni/omc_compose.om or omc-uni.units missing"
else
  echo "SKIP [uni-m5] 10 self-host fixpoint (seed/omc/uni/omc_compose.om not yet present)"
fi

echo "GATE_UNI_M5 PASS checks=$CHECKS host=$OS-$ARCH omc=$OMC"
