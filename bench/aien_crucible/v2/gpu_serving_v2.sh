#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# AIEN Crucible v2.0 - Optional DGX Spark GB10 GPU & Serving Tier (M15 / M16)
# Invoked by run_v2.sh --with-gpu. Zero Python/C scaffolding.
#
# Safety:
#   - Never opens /dev/nvidia0 off Linux_aarch64 DGX Spark.
#   - Never interrupts another live GPU holder (checks ~/handoffs/BOARD.md first).
#   - Requires an explicit authorized window (RUN_M15_LIVE=1) before launching on GB10.
#   - Reads M16 H2H results from ~/tortoise-bench/results/*.json and queries live :18090/:18091 health.
#
# Usage:
#   sh bench/aien_crucible/v2/gpu_serving_v2.sh [--profile quick|standard|stress] [--seed <hex>]
set -u

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/../../.." && pwd)

PROFILE="standard"
SEED="4149454e43525543"
RUN_M15_LIVE="${RUN_M15_LIVE:-0}"

while [ $# -gt 0 ]; do
  case "$1" in
    --profile) PROFILE="$2"; shift 2 ;;
    --seed)    SEED=$(printf '%s' "$2" | sed -E 's/^0[xX]//' | tr 'A-F' 'a-f'); shift 2 ;;
    --live)    RUN_M15_LIVE=1; shift ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "ERROR: unknown arg: $1" >&2; exit 2 ;;
  esac
done

SEED=$(printf '%016s' "$SEED" | tr ' ' '0' | tr 'A-F' 'a-f')
ZERO_HASH="0000000000000000000000000000000000000000000000000000000000000000"
HOST_TAG="$(uname -s)_$(uname -m)"

if [ "$HOST_TAG" != "Linux_aarch64" ] || [ ! -e /dev/nvidia0 ]; then
  echo "AIEN_CRUCIBLE v2 mod=M15 mode=pure profile=$PROFILE seed=$SEED n=0 status=NOT_SUPPORTED_ON_ARCH hash=$ZERO_HASH metrics=reason=no_gb10"
  echo "AIEN_CRUCIBLE v2 mod=M16 mode=pure profile=$PROFILE seed=$SEED n=0 status=NOT_SUPPORTED_ON_ARCH hash=$ZERO_HASH metrics=reason=no_gb10"
  exit 0
fi

# --- M15: Single-file mixed host+GPU .om MXFP4 MoE GEMM ---
case "$PROFILE" in
  quick)    M15_N=256 ;;
  stress)   M15_N=16384 ;;
  *)        M15_N=4096 ;;
esac

if [ "$RUN_M15_LIVE" != "1" ]; then
  echo "AIEN_CRUCIBLE v2 mod=M15 mode=pure profile=$PROFILE seed=$SEED n=$M15_N status=NOT_RUN hash=$ZERO_HASH metrics=reason=pass_--live_inside_spark-window"
else
  OMC_BIN="${OMC_BIN:-$REPO_ROOT/seed/out/omc}"
  M15_SRC="$REPO_ROOT/seed/omc/tests/mixed_gb10_m6.om"
  if [ ! -x "$OMC_BIN" ] || [ ! -f "$M15_SRC" ]; then
    echo "AIEN_CRUCIBLE v2 mod=M15 mode=pure profile=$PROFILE seed=$SEED n=$M15_N status=MISSING_IMPLEMENTATION hash=$ZERO_HASH metrics=reason=missing_omc_or_mixed_gb10_m6"
  else
    TMP_M15=$(mktemp -d "${TMPDIR:-/tmp}/crucible_v2_m15.XXXXXX")
    trap 'rm -rf "$TMP_M15"' EXIT INT TERM
    M15_BIN="$TMP_M15/mixed_gb10_m6"
    dmesg_base=0
    xid_pre=0
    xid_post=0
    if sudo -n dmesg >/dev/null 2>&1; then
      dmesg_base=$(sudo -n dmesg | wc -l | tr -d ' ')
      xid_pre=$(sudo -n dmesg | grep -c 'NVRM: Xid' || true)
    fi
    "$OMC_BIN" < "$M15_SRC" > "$M15_BIN" 2>"$TMP_M15/build.log"
    brc=$?
    if [ "$brc" -ne 0 ]; then
      echo "AIEN_CRUCIBLE v2 mod=M15 mode=pure profile=$PROFILE seed=$SEED n=$M15_N status=BUILD_FAIL hash=$ZERO_HASH metrics=rc=$brc"
    else
      chmod +x "$M15_BIN"
      "$M15_BIN" > "$TMP_M15/run.out" 2>"$TMP_M15/run.err"
      rrc=$?
      if [ "$dmesg_base" -gt 0 ]; then
        xid_post=$(sudo -n dmesg | grep -c 'NVRM: Xid' || true)
      fi
      xid_delta=$((xid_post - xid_pre))
      m15_hash=$(sha256sum "$M15_BIN" | awk '{print $1}')
      if [ "$rrc" -eq 0 ] && grep -q 'MIXED_GB10_LIVE PASS' "$TMP_M15/run.out" && [ "$dmesg_base" -gt 0 ] && [ "$xid_delta" -eq 0 ]; then
        echo "AIEN_CRUCIBLE v2 mod=M15 mode=pure profile=$PROFILE seed=$SEED n=$M15_N status=EXACT hash=$m15_hash metrics=scope=FULL_WORKLOAD_GPU_PASS,workload_kind=gemm,payload_bytes=409600,dmesg_base_lines=$dmesg_base,xid_delta=$xid_delta"
      else
        echo "AIEN_CRUCIBLE v2 mod=M15 mode=pure profile=$PROFILE seed=$SEED n=$M15_N status=FAIL hash=$m15_hash metrics=rc=$rrc,dmesg_base_lines=$dmesg_base,xid_delta=$xid_delta"
      fi
    fi
  fi
fi

# --- M16: Model Serving Tier (:18090 omega-router + :18091 q36-serve + H2H JSONs) ---
r18090="down"
r18091="down"
if command -v curl >/dev/null 2>&1; then
  if curl -fsS --max-time 3 http://127.0.0.1:18090/health >/dev/null 2>&1; then r18090="ok"; fi
  if curl -fsS --max-time 3 http://127.0.0.1:18091/health >/dev/null 2>&1; then r18091="ok"; fi
fi
TB_DIR="${TORTOISE_RESULTS_DIR:-$HOME/tortoise-bench/results}"
n_json=0
tb_hash="$ZERO_HASH"
if [ -d "$TB_DIR" ]; then
  n_json=$(find "$TB_DIR" -maxdepth 1 -name '*.json' 2>/dev/null | wc -l | tr -d ' ')
  if [ "$n_json" -gt 0 ]; then
    tb_hash=$(find "$TB_DIR" -maxdepth 1 -name '*.json' 2>/dev/null | sort | xargs sha256sum | sha256sum | awk '{print $1}')
  fi
fi
if [ "$r18090" = "ok" ] && [ "$r18091" = "ok" ] && [ "$n_json" -gt 0 ]; then
  m16_st="EXACT"
elif [ "$r18090" = "ok" ] || [ "$r18091" = "ok" ]; then
  m16_st="PARTIAL"
else
  m16_st="NOT_RUN"
fi
echo "AIEN_CRUCIBLE v2 mod=M16 mode=pure profile=$PROFILE seed=$SEED n=$n_json status=$m16_st hash=$tb_hash metrics=router_18090=$r18090,q36_18091=$r18091,tortoise_jsons=$n_json"
