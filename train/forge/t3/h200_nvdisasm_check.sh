#!/usr/bin/env sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# train/forge/t3/h200_nvdisasm_check.sh: Pure-POSIX SM90 nvdisasm verifier for
# all 20 Track 3 kernels dumped by `h200_t3_runner --dump-sass <dir>`.
# Pure Seeded Omega.
# Usage:
#   sh train/forge/t3/h200_nvdisasm_check.sh <sass_dir> [--allow-missing]
set -eu

if [ $# -lt 1 ]; then
  echo "Usage: $0 <sass_dir> [--allow-missing]" >&2
  exit 64
fi

SASS_DIR="$1"
ALLOW_MISSING=0
if [ "${2:-}" = "--allow-missing" ]; then
  ALLOW_MISSING=1
fi

if [ ! -d "$SASS_DIR" ]; then
  echo "FAIL: sass_dir does not exist: $SASS_DIR" >&2
  exit 2
fi

if ! command -v nvdisasm >/dev/null 2>&1; then
  if [ "$ALLOW_MISSING" = "1" ]; then
    echo "NVDISASM_CHECK=NOT_RUN reason=nvdisasm_absent"
    exit 0
  fi
  echo "NVDISASM_CHECK=FAIL reason=nvdisasm_absent" >&2
  exit 2
fi

TMP="$(mktemp -d /tmp/h200-nvdisasm.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

CNT=0
for s in "$SASS_DIR/"*.sass; do
  [ -f "$s" ] || continue
  base="$(basename "$s")"
  dis="$TMP/$base.dis"
  if ! nvdisasm --binary SM90 "$s" > "$dis" 2>"$TMP/$base.err"; then
    echo "FAIL: nvdisasm error on $base:" >&2
    cat "$TMP/$base.err" >&2
    exit 1
  fi
  if grep -qE 'INVALID|\?' "$dis"; then
    echo "FAIL: INVALID or undecoded opcode in $base" >&2
    grep -nE 'INVALID|\?' "$dis" | head -n 10 >&2
    exit 1
  fi
  if grep -qE 'c\[0x0\]\[0x(a|82|84|86|88|8c)\]' "$dis"; then
    echo "FAIL: misaligned c[0x0] offset in $base" >&2
    exit 1
  fi
  # Require at least one unconditional EXIT (no @P predicate prefix).
  if ! grep -qE '^\s*/\*[0-9a-f]+\*/\s+EXIT\s*;' "$dis"; then
    echo "FAIL: missing unconditional EXIT in $base" >&2
    exit 1
  fi
  CNT=$((CNT + 1))
done

if [ "$CNT" != "20" ]; then
  echo "FAIL: expected 20 .sass files, found $CNT" >&2
  exit 1
fi

# Kernel-specific semantic opcode spot-checks.
grep -q 'LDG\.E\.128' "$TMP/hbm3_copy.sass.dis"
grep -q 'STG\.E\.128' "$TMP/hbm3_copy.sass.dis"
grep -q 'HMMA\.16816\.F32\.BF16' "$TMP/bf16_gemm.sass.dis"
grep -qE 'FMNMX|FMAX' "$TMP/relu2_fwd.sass.dis"
grep -q 'FMUL' "$TMP/relu2_fwd.sass.dis"
grep -q 'MUFU\.RSQ' "$TMP/softcap_fwd.sass.dis"
grep -q 'MUFU\.RSQ' "$TMP/kahan_ce_fb.sass.dis"
grep -q 'BAR\.SYNC' "$TMP/rmsnorm_fwd.sass.dis"
grep -q 'BAR\.SYNC' "$TMP/causal_attn_fwd.sass.dis"
grep -q 'BAR\.SYNC' "$TMP/kahan_ce_fb.sass.dis"
grep -q 'SHFL\.BFLY' "$TMP/rmsnorm_fwd.sass.dis"
grep -q 'SHFL\.BFLY' "$TMP/causal_attn_fwd.sass.dis"
grep -q 'SHFL\.BFLY' "$TMP/kahan_ce_fb.sass.dis"

echo "NVDISASM_CHECK=PASS kernels=$CNT invalid=0"
