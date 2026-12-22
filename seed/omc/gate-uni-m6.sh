#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/gate-uni-m6.sh -- Fail-closed verification gate for Unified Rung-6 omc (Milestone 6).
# Pure POSIX /bin/sh; works on both Darwin (arm64) and Linux (aarch64) with zero Python/Perl/C.
#
# Usage:
#   sh seed/omc/gate-uni-m6.sh [path/to/omc] [--self-host]
#
# Verifies Milestone 6 Single-File Mixed Host+GPU Compilation:
#   1. Single-file mixed host+GPU .om compilation & execution for sm121, sm90, intel-xe,
#      spirv (Tile body AND scalar .om function body), wgsl, tile-a64, and gfx942
#      (verifying baked bytes match standalone omc --target <gpu> SHA-256 byte-for-byte,
#       zero sidecar files).
#   2. Multi-kernel single file (sm121 + intel-xe + scalar spirv in one .om host program).
#   3. Negative controls failing closed with empty stdout and no --out file:
#      obs 0 (rc=76), dom 2 (rc=75), mutant_stall (rc=72), Xe mutant (rc=72),
#      bad gfx942 table (rc=4), malformed/unclosed kernel (rc=61).
#   4. seed/omc/tests/mixed_gb10_m6.om --host-only PASS + byte-exact SASS/cert/HXP1 match.
#   5. Rung-6 M6 self-host fixpoint via omc_compose (uni_s2 == uni_s3 bit-exact + mixed smoke).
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
      echo "GATE_UNI_M6 FAIL unknown argument: $arg" >&2
      exit 2
      ;;
    *)
      if [ -z "$OMC" ]; then
        OMC="$arg"
      else
        echo "GATE_UNI_M6 FAIL unexpected extra argument: $arg" >&2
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
  echo "GATE_UNI_M6 FAIL missing executable compiler: $OMC" >&2
  exit 2
fi

if [ "$OS" = "Darwin" ]; then
  HOST_TGT="a64macos"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  HOST_TGT="a64linux"
else
  echo "GATE_UNI_M6 NOT_RUN unsupported host $OS-$ARCH (requires Darwin arm64 or Linux aarch64)" >&2
  exit 3
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/gate-uni-m6.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM
cd "$ROOT"

CHECKS=0

fail() {
  printf 'GATE_UNI_M6 FAIL %s\n' "$*" >&2
  exit 1
}

pass() {
  CHECKS=$((CHECKS + 1))
  printf 'PASS [uni-m6] %s\n' "$*"
}

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

# Helper: build a single-file mixed host+GPU program that dumps baked bytes to stdout
# and prints SHA-256 to stderr, then verify byte-exact match against a reference file.
check_mixed_single() {
  label="$1"
  src_file="$2"
  ref_bin="$3"
  exp_cert_len="$4"
  exp_hxp_len="$5"

  out_exe="$TMP/exe_${label}"
  if ! "$OMC" --target "$HOST_TGT" --out "$out_exe" < "$src_file" 2>"$TMP/err_${label}"; then
    fail "$label compile failed: $(cat "$TMP/err_${label}")"
  fi
  chmod 755 "$out_exe"

  dumped="$TMP/dump_${label}.bin"
  sha_txt="$TMP/sha_${label}.txt"
  if ! "$out_exe" > "$dumped" 2> "$sha_txt"; then
    fail "$label runtime failed (rc=$?)"
  fi

  cmp -s "$ref_bin" "$dumped" || fail "$label baked bytes mismatch standalone reference"
  ref_sha=$(sha256_file "$ref_bin")
  got_sha=$(awk '{print $1}' "$sha_txt")
  [ "$ref_sha" = "$got_sha" ] || fail "$label baked k_sha256=$got_sha != ref=$ref_sha"

  got_clen=$(awk '{print $2}' "$sha_txt")
  [ "$got_clen" = "$exp_cert_len" ] || fail "$label cert_len=$got_clen expected $exp_cert_len"

  got_hlen=$(awk '{print $3}' "$sha_txt")
  if [ "$exp_hxp_len" = "POS" ]; then
    [ "$got_hlen" -gt 0 ] || fail "$label expected hxp_len > 0 got $got_hlen"
  else
    [ "$got_hlen" = "$exp_hxp_len" ] || fail "$label hxp_len=$got_hlen expected $exp_hxp_len"
  fi

  pass "$label single-file mixed host+GPU byte-exact (sha256=$ref_sha cert_len=$got_clen hxp_len=$got_hlen)"
}

emit_dumper_main() {
  cat <<'EOF'
global b_num uchar 32
text b_sp " "
text b_nl "\n"

fn b_wru64 fd int v ulong to void
  if eq v 0
    put b_num 0 48
    z = write fd b_num 0 1
    ret
  end
  i = ulong 0
  x = v
  while gt x 0 bound 24
    put b_num i uchar add 48 rem x 10
    x = div x 10
    i = add i 1
  end
  j = ulong 0
  while lt j div i 2 bound 24
    t = get b_num j
    r = sub sub i 1 j
    put b_num j get b_num r
    put b_num r t
    j = add j 1
  end
  z2 = write fd b_num 0 i
end

fn main to int
  if eq k0_len 0
    ret 10
  end
  b_buf = new uchar k0_len 0
  got = k0_load b_buf
  if ne got k0_len
    ret 12
  end
  p = ulong 0
  while lt p k0_len bound 1000000
    w = write 1 b_buf p sub k0_len p
    if le w 0
      ret 13
    end
    p = add p ulong w
  end
  z0 = write 2 k0_sha256 0 len k0_sha256
  z1 = write 2 b_sp 0 1
  b_wru64 2 k0_cert_len
  z2 = write 2 b_sp 0 1
  b_wru64 2 k0_hxp_len
  z3 = write 2 b_nl 0 1
  ret 0
end
EOF
}

# ---------------------------------------------------------------------------
# 1. Single-file mixed host+GPU parity across all 7 targets (8 paths)
# ---------------------------------------------------------------------------

# 1a. sm121
"$OMC" --target sm121 --op mxfp4_moe_gemm --cert "$TMP/ref_sm121.cert" --hxp "$TMP/ref_sm121.hxp" < /dev/null > "$TMP/ref_sm121.bin" \
  || fail "1a standalone sm121 reference failed"
{
  cat <<'EOF'
om2
kernel k0 target sm121 chip sm121
  op mxfp4_moe_gemm
  obs 1
  dom 1
end
EOF
  emit_dumper_main
} > "$TMP/mix_sm121.om"
check_mixed_single "1a_sm121" "$TMP/mix_sm121.om" "$TMP/ref_sm121.bin" "96" "POS"

# 1b. sm90
"$OMC" --target sm90 --chip h200-sxm --op bf16_block_gemm < /dev/null > "$TMP/ref_sm90.bin" \
  || fail "1b standalone sm90 reference failed"
{
  cat <<'EOF'
om2
kernel k0 target sm90 chip h200-sxm
  op bf16_block_gemm
end
EOF
  emit_dumper_main
} > "$TMP/mix_sm90.om"
check_mixed_single "1b_sm90" "$TMP/mix_sm90.om" "$TMP/ref_sm90.bin" "96" "0"

# 1c. intel-xe
"$OMC" --target intel-xe --chip intel-xe2 --op xmx_dpas_bf16 < /dev/null > "$TMP/ref_xe.bin" \
  || fail "1c standalone intel-xe reference failed"
{
  cat <<'EOF'
om2
kernel k0 target intel-xe chip intel-xe2
  op xmx_dpas_bf16
end
EOF
  emit_dumper_main
} > "$TMP/mix_xe.om"
check_mixed_single "1c_intel_xe" "$TMP/mix_xe.om" "$TMP/ref_xe.bin" "96" "0"

# 1d. spirv (Tile body)
"$OMC" --target spirv --mode tile --chip spirv-vulkan --op fp8_gemv < /dev/null > "$TMP/ref_spv_tile.bin" \
  || fail "1d standalone spirv tile reference failed"
{
  cat <<'EOF'
om2
kernel k0 target spirv chip spirv-vulkan
  op fp8_gemv
end
EOF
  emit_dumper_main
} > "$TMP/mix_spv_tile.om"
check_mixed_single "1d_spirv_tile" "$TMP/mix_spv_tile.om" "$TMP/ref_spv_tile.bin" "96" "0"

# 1e. spirv (Scalar .om function body)
"$OMC" --target spirv < seed/spirv/demo.unit.om > "$TMP/ref_spv_scalar.bin" \
  || fail "1e standalone spirv scalar reference failed"
{
  printf 'om2\nkernel k0 target spirv\n'
  cat seed/spirv/demo.unit.om
  printf '\nend\n'
  emit_dumper_main
} > "$TMP/mix_spv_scalar.om"
check_mixed_single "1e_spirv_scalar" "$TMP/mix_spv_scalar.om" "$TMP/ref_spv_scalar.bin" "0" "0"

# 1f. wgsl
"$OMC" --target wgsl --op tsnc_mlp_decode < /dev/null > "$TMP/ref_wgsl.bin" \
  || fail "1f standalone wgsl reference failed"
{
  cat <<'EOF'
om2
kernel k0 target wgsl
  op tsnc_mlp_decode
end
EOF
  emit_dumper_main
} > "$TMP/mix_wgsl.om"
check_mixed_single "1f_wgsl" "$TMP/mix_wgsl.om" "$TMP/ref_wgsl.bin" "96" "0"

# 1g. tile-a64
"$OMC" --target tile-a64 --chip grace-x925 --op mxfp4_moe_gemm < /dev/null > "$TMP/ref_a64.bin" \
  || fail "1g standalone tile-a64 reference failed"
{
  cat <<'EOF'
om2
kernel k0 target tile-a64 chip grace-x925
  op mxfp4_moe_gemm
end
EOF
  emit_dumper_main
} > "$TMP/mix_a64.om"
check_mixed_single "1g_tile_a64" "$TMP/mix_a64.om" "$TMP/ref_a64.bin" "96" "0"

# 1h. gfx942 (.isa table body)
"$OMC" --target gfx942 < gpu/amd/gfx942/addnorm5120.isa > "$TMP/ref_gfx942.bin" \
  || fail "1h standalone gfx942 reference failed"
{
  printf 'om2\nkernel k0 target gfx942\n'
  cat gpu/amd/gfx942/addnorm5120.isa
  printf '\nend\n'
  emit_dumper_main
} > "$TMP/mix_gfx942.om"
check_mixed_single "1h_gfx942" "$TMP/mix_gfx942.om" "$TMP/ref_gfx942.bin" "0" "0"

# ---------------------------------------------------------------------------
# 2. Multi-kernel single file (sm121 + intel-xe + scalar spirv in ONE .om)
# ---------------------------------------------------------------------------
{
  cat <<'EOF'
om2
kernel k_bw target sm121 chip sm121
  op mxfp4_moe_gemm
  obs 1
  dom 1
end

kernel k_xe target intel-xe chip intel-xe2
  op xmx_dpas_bf16
end

kernel k_spv target spirv
EOF
  cat seed/spirv/demo.unit.om
  cat <<'EOF'
end

fn main to int
  if or eq k_bw_len 0 or ne k_bw_cert_len 96 eq k_bw_hxp_len 0
    ret 10
  end
  if or eq k_xe_len 0 ne k_xe_cert_len 96
    ret 11
  end
  if or eq k_spv_len 0 ne k_spv_cert_len 0
    ret 12
  end
  mb1 = new uchar k_bw_len 0
  mb2 = new uchar k_xe_len 0
  mb3 = new uchar k_spv_len 0
  mc1 = new uchar 96 0
  mc2 = new uchar 96 0
  if ne k_bw_load mb1 k_bw_len
    ret 14
  end
  if ne k_xe_load mb2 k_xe_len
    ret 15
  end
  if ne k_spv_load mb3 k_spv_len
    ret 16
  end
  if ne k_bw_load_cert mc1 96
    ret 17
  end
  if ne k_xe_load_cert mc2 96
    ret 18
  end
  ret 0
end
EOF
} > "$TMP/multi_k.om"

"$OMC" --target "$HOST_TGT" --out "$TMP/multi_k" < "$TMP/multi_k.om" 2>"$TMP/multi_k.err" \
  || fail "2 multi-kernel compile failed: $(cat "$TMP/multi_k.err")"
chmod 755 "$TMP/multi_k"
"$TMP/multi_k" || fail "2 multi-kernel runtime failed (rc=$?)"
pass "2 multi-kernel single file (sm121 + intel-xe + scalar spirv) compiled & verified"

# ---------------------------------------------------------------------------
# 3. Negative controls: fail closed with exact rc, empty stdout, no --out
# ---------------------------------------------------------------------------
check_neg() {
  nlabel="$1"
  nexp="$2"
  nsrc="$3"
  nout="$TMP/neg_${nlabel}.out"
  nstdout="$TMP/neg_${nlabel}.stdout"
  nerr="$TMP/neg_${nlabel}.err"
  rm -f "$nout" "$nstdout" "$nerr"
  nrc=0
  "$OMC" --target "$HOST_TGT" --out "$nout" < "$nsrc" > "$nstdout" 2> "$nerr" || nrc=$?
  [ "$nrc" -eq "$nexp" ] || fail "3 $nlabel expected rc=$nexp got $nrc (stderr: $(cat "$nerr"))"
  [ ! -s "$nstdout" ] || fail "3 $nlabel leaked stdout"
  [ ! -e "$nout" ] || fail "3 $nlabel created --out file on failure"
  pass "3 neg $nlabel refused fail-closed (rc=$nrc, empty stdout, no --out)"
}

cat <<'EOF' > "$TMP/neg_obs.om"
om2
kernel kbad target sm121 chip sm121
  op mxfp4_moe_gemm
  obs 0
end
fn main to int
  ret 0
end
EOF
check_neg "obs0" 76 "$TMP/neg_obs.om"

cat <<'EOF' > "$TMP/neg_dom.om"
om2
kernel kbad target sm121 chip sm121
  op mxfp4_moe_gemm
  dom 2
end
fn main to int
  ret 0
end
EOF
check_neg "dom2" 75 "$TMP/neg_dom.om"

cat <<'EOF' > "$TMP/neg_stall.om"
om2
kernel kbad target sm121 chip sm121
  op mxfp4_moe_gemm
  mutant_stall
end
fn main to int
  ret 0
end
EOF
check_neg "sm121_mutant_stall" 72 "$TMP/neg_stall.om"

cat <<'EOF' > "$TMP/neg_xe_mut.om"
om2
kernel kbad target intel-xe chip intel-xe2
  op xmx_dpas_bf16
  mutant
end
fn main to int
  ret 0
end
EOF
check_neg "xe_mutant" 72 "$TMP/neg_xe_mut.om"

cat <<'EOF' > "$TMP/neg_gfx_bad.om"
om2
kernel kbad target gfx942
  THIS_IS_NOT_A_VALID_ISA_TABLE
end
fn main to int
  ret 0
end
EOF
check_neg "gfx942_bad_table" 4 "$TMP/neg_gfx_bad.om"

cat <<'EOF' > "$TMP/neg_hdr.om"
om2
kernel kbad target unknown_gpu
  op mxfp4_moe_gemm
end
fn main to int
  ret 0
end
EOF
check_neg "bad_header" 61 "$TMP/neg_hdr.om"

cat <<'EOF' > "$TMP/neg_unclosed.om"
om2
kernel kbad target sm121 chip sm121
  op mxfp4_moe_gemm
fn main to int
  ret 0
end
EOF
check_neg "unclosed_kernel" 61 "$TMP/neg_unclosed.om"

# ---------------------------------------------------------------------------
# 4. seed/omc/tests/mixed_gb10_m6.om --host-only PASS + exact artifact parity
# ---------------------------------------------------------------------------
"$OMC" --target "$HOST_TGT" --out "$TMP/mixed_gb10_m6" < seed/omc/tests/mixed_gb10_m6.om \
  2>"$TMP/m6_host_build.err" \
  || fail "4 mixed_gb10_m6.om compile failed: $(cat "$TMP/m6_host_build.err")"
chmod 755 "$TMP/mixed_gb10_m6"
"$TMP/mixed_gb10_m6" --host-only > "$TMP/m6_host.out" \
  || fail "4 mixed_gb10_m6 --host-only failed (rc=$?)"
grep -q '^MIXED_GB10_M6_HOST_ONLY PASS ' "$TMP/m6_host.out" \
  || fail "4 mixed_gb10_m6 unexpected stdout: $(cat "$TMP/m6_host.out")"
"$TMP/mixed_gb10_m6" --dump-sass "$TMP/m6_dump.sass" || fail "4 --dump-sass failed"
"$TMP/mixed_gb10_m6" --dump-cert "$TMP/m6_dump.cert" || fail "4 --dump-cert failed"
"$TMP/mixed_gb10_m6" --dump-hxp "$TMP/m6_dump.hxp" || fail "4 --dump-hxp failed"
cmp -s "$TMP/ref_sm121.bin" "$TMP/m6_dump.sass" || fail "4 mixed_gb10_m6 SASS != standalone sm121"
cmp -s "$TMP/ref_sm121.cert" "$TMP/m6_dump.cert" || fail "4 mixed_gb10_m6 cert != standalone OM3C01"
cmp -s "$TMP/ref_sm121.hxp" "$TMP/m6_dump.hxp" || fail "4 mixed_gb10_m6 HXP1 != standalone HXP1"
pass "4 mixed_gb10_m6.om --host-only PASS & SASS/OM3C01/HXP1 byte-exact ($(cat "$TMP/m6_host.out"))"

# ---------------------------------------------------------------------------
# 5. Rung-6 M6 self-host fixpoint via omc_compose (uni_s2 == uni_s3 bit-exact)
# ---------------------------------------------------------------------------
if [ -f seed/omc/uni/omc_compose.om ] && [ -f seed/omc/uni/omc-uni.units ]; then
  "$OMC" --target "$HOST_TGT" --out "$TMP/omc_compose" < seed/omc/uni/omc_compose.om \
    2>"$TMP/p5_comp_build.err" \
    || fail "5a compiling omc_compose.om failed: $(cat "$TMP/p5_comp_build.err")"
  chmod 755 "$TMP/omc_compose"

  "$TMP/omc_compose" --manifest seed/omc/uni/omc-uni.units --target "$HOST_TGT" --out "$TMP/uni.om" \
    2>"$TMP/p5_comp_run.err" \
    || fail "5a omc_compose failed: $(cat "$TMP/p5_comp_run.err")"
  [ -s "$TMP/uni.om" ] || fail "5a omc_compose produced empty uni.om"

  "$OMC" < "$TMP/uni.om" > "$TMP/uni_s1" 2>"$TMP/p5_s1.err" \
    || fail "5b uni_s1 compile failed: $(cat "$TMP/p5_s1.err")"
  chmod 755 "$TMP/uni_s1"

  "$TMP/uni_s1" < "$TMP/uni.om" > "$TMP/uni_s2" 2>"$TMP/p5_s2.err" \
    || fail "5b uni_s2 compile failed: $(cat "$TMP/p5_s2.err")"
  chmod 755 "$TMP/uni_s2"

  "$TMP/uni_s2" < "$TMP/uni.om" > "$TMP/uni_s3" 2>"$TMP/p5_s3.err" \
    || fail "5b uni_s3 compile failed: $(cat "$TMP/p5_s3.err")"
  chmod 755 "$TMP/uni_s3"

  cmp -s "$TMP/uni_s2" "$TMP/uni_s3" \
    || fail "5c Rung-6 M6 self-host fixpoint mismatch: uni_s2 != uni_s3"
  U3_SHA=$(sha256_file "$TMP/uni_s3")
  if [ "$OS" = "Darwin" ]; then
    codesign --verify "$TMP/uni_s3" 2>"$TMP/p5_cs.err" \
      || fail "5c uni_s3 codesign --verify failed: $(cat "$TMP/p5_cs.err")"
  fi

  # Live mixed host+GPU smoke on self-hosted uni_s3
  "$TMP/uni_s3" --target "$HOST_TGT" --out "$TMP/s3_mixed" < seed/omc/tests/mixed_gb10_m6.om \
    2>"$TMP/p5_s3_mix.err" \
    || fail "5d uni_s3 mixed_gb10_m6 compile failed: $(cat "$TMP/p5_s3_mix.err")"
  chmod 755 "$TMP/s3_mixed"
  "$TMP/s3_mixed" --host-only >/dev/null || fail "5d uni_s3 mixed_gb10_m6 runtime failed"

  pass "5 Rung-6 M6 self-host fixpoint bit-exact (sha256=$U3_SHA, mixed smoke PASS)"
elif [ "$REQUIRE_SELF_HOST" -eq 1 ]; then
  fail "5 --self-host requested but seed/omc/uni/omc_compose.om or omc-uni.units missing"
else
  echo "SKIP [uni-m6] 5 self-host fixpoint (seed/omc/uni/omc_compose.om not yet present)"
fi

echo "GATE_UNI_M6 PASS checks=$CHECKS host=$OS-$ARCH omc=$OMC"
