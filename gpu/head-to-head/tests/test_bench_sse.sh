#!/usr/bin/env bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/h2h/tests/test_bench_sse.sh: Offline regression suite for gpu/h2h/run-h2h.sh bench_sse
# and gpu/h2h/sse_validate.om (Pure Seeded OM-2). Zero network, zero live servers.
set -euo pipefail

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
H2H_DIR=$(CDPATH= cd -- "$HERE/.." && pwd)
ROOT=$(CDPATH= cd -- "$H2H_DIR/../.." && pwd)

TMP=$(mktemp -d /tmp/h2h-sse-test.XXXXXX)
trap 'rm -rf "$TMP"' EXIT

OS=$(uname -s)
ARCH=$(uname -m)
TARGET_PREFIX=""
OMC="${H2H_OMC:-}"
if [ -z "$OMC" ]; then
  if [ "$OS" = "Darwin" ] && [ -x "$HOME/.local/bin/omc" ]; then
    OMC="$HOME/.local/bin/omc"
  elif [ -x "$ROOT/seed/out/omc" ]; then
    OMC="$ROOT/seed/out/omc"
  else
    echo "H2H_SSE_TEST NOT_RUN: no host omc found" >&2
    exit 3
  fi
fi

if [ "$OS" = "Darwin" ]; then
  TARGET_PREFIX="target a64macos"
elif [ "$ARCH" = "x86_64" ]; then
  TARGET_PREFIX="target x86linux"
fi

compile_om() {
  local src=$1 out=$2
  if [ -n "$TARGET_PREFIX" ]; then
    { printf '%s\n' "$TARGET_PREFIX"; cat "$src"; } | "$OMC" > "$out"
  else
    "$OMC" < "$src" > "$out"
  fi
  chmod 755 "$out"
  if [ "$OS" = "Darwin" ]; then
    codesign -s - -f "$out" >/dev/null 2>&1
  fi
}

compile_om "$H2H_DIR/sse_validate.om" "$TMP/sse-validate"
compile_om "$HERE/mock_curl.om" "$TMP/mock-curl"

# Source bench_sse directly from run-h2h.sh without executing GPU stages
export H2H_LIB_ONLY=1
# shellcheck source=../run-h2h.sh
source "$H2H_DIR/run-h2h.sh"

export OUT="$TMP/out"
mkdir -p "$OUT"
: > "$OUT/summary.log"
export H2H_CURL_BIN="$TMP/mock-curl"
export H2H_SSE_VALIDATOR="$TMP/sse-validate"

PASS_CNT=0
FAIL_CNT=0

assert_pass() {
  local eng=$1 arm=$2 fix=$3 ngen=$4 want_tok=$5 want_chunks=$6 want_fe=$7
  local line rc=0
  set +e
  line=$(bench_sse "$eng" "$arm" "$fix" "{}" "$ngen")
  rc=$?
  set -e
  if [ "$rc" -ne 0 ]; then
    echo "FAIL [$arm]: expected rc=0 got rc=$rc line=$line" >&2
    FAIL_CNT=$((FAIL_CNT + 1))
    return
  fi
  if [[ "$line" != *"status=PASS"* ]] \
     || [[ "$line" != *"timing_scope=http_sse_client"* ]] \
     || [[ "$line" != *"ttft_ms="* ]] \
     || [[ "$line" != *"decode_ms="* ]] \
     || [[ "$line" != *"tokens=$want_tok"* ]] \
     || [[ "$line" != *"chunks=$want_chunks"* ]] \
     || [[ "$line" != *"final_event=$want_fe"* ]] \
     || [[ "$line" != *"http_code=200"* ]]; then
    echo "FAIL [$arm]: unexpected PASS format: $line" >&2
    FAIL_CNT=$((FAIL_CNT + 1))
    return
  fi
  PASS_CNT=$((PASS_CNT + 1))
}

assert_fail() {
  local eng=$1 arm=$2 fix=$3 ngen=$4 want_reason=$5
  local line rc=0
  set +e
  line=$(bench_sse "$eng" "$arm" "$fix" "{}" "$ngen")
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    echo "FAIL [$arm]: expected non-zero rc, got rc=0 line=$line" >&2
    FAIL_CNT=$((FAIL_CNT + 1))
    return
  fi
  if [[ "$line" != *"status=FAIL"* ]] \
     || [[ "$line" != *"timing_scope=http_sse_client"* ]] \
     || [[ "$line" != *"reason=$want_reason"* ]]; then
    echo "FAIL [$arm]: expected reason=$want_reason, got: $line" >&2
    FAIL_CNT=$((FAIL_CNT + 1))
    return
  fi
  PASS_CNT=$((PASS_CNT + 1))
}

# Positive & negative vLLM regressions
assert_fail vllm vllm_no_usage    vllm_ok_24          24 missing_usage
assert_pass vllm vllm_fempty      vllm_final_empty_24 24 24 26 1
assert_pass vllm vllm_fusage      vllm_final_usage_24 24 24 25 1
assert_fail vllm vllm_one_24      vllm_one_event_24   24 token_count_mismatch
assert_fail vllm vllm_nodone      vllm_missing_done_24 24 missing_done
assert_fail vllm vllm_trail       vllm_trailing_done_24 24 trailing_after_done
assert_fail vllm vllm_http500     vllm_http_500       24 http_status
assert_fail vllm vllm_rc28        vllm_curl_28        24 curl_failed
assert_fail vllm vllm_err         vllm_stream_error   24 stream_error
assert_fail vllm vllm_badfr       vllm_bad_fr         24 bad_finish_reason
assert_fail vllm vllm_usgbad      vllm_usage_mismatch 24 usage_token_mismatch
assert_fail vllm vllm_extra25     vllm_extra_tok_25   24 token_count_mismatch

# Positive & negative SGLang regressions
assert_pass sglang sgl_ok         sglang_ok_24          24 24 24 0
assert_pass sglang sgl_fin        sglang_final_event_24 24 24 25 1
assert_fail sglang sgl_one24      sglang_one_event_24   24 event_count_mismatch
assert_fail sglang sgl_one1       sglang_one_tok_24     24 token_count_mismatch
assert_fail sglang sgl_abort      sglang_abort_24       24 bad_finish_reason
assert_fail sglang sgl_ev_err     sglang_event_error    24 stream_error
assert_fail sglang sgl_nodone     sglang_missing_done_24 24 missing_done

# Timing boundary regression: 45ms delay after last token before final usage/[DONE]
# must appear in total_ms, NOT in decode_ms * (ngen - 1)
time_line=$(bench_sse vllm vllm_time vllm_timing_boundary "{}" 4)
time_ok=$(printf '%s\n' "$time_line" | awk '
  {
    d=0; t=0;
    for (i=1; i<=NF; i++) {
      if ($i ~ /^decode_ms=/) d = substr($i, 11) + 0;
      if ($i ~ /^total_ms=/)  t = substr($i, 10) + 0;
    }
    dec_tot = d * 3.0;
    print (t >= 40.0 && dec_tot < (t - 25.0)) ? "PASS" : "FAIL";
  }')
if [ "$time_ok" = "PASS" ]; then
  PASS_CNT=$((PASS_CNT + 1))
else
  echo "FAIL [vllm_time]: decode boundary polluted by post-token delay: $time_line" >&2
  FAIL_CNT=$((FAIL_CNT + 1))
fi

# Verify explicit scope labeling between run_om and bench_sse in run-h2h.sh
if grep -q 'timing_scope=engine_inproc' "$H2H_DIR/run-h2h.sh" \
   && grep -q 'timing_scope=http_sse_client' "$H2H_DIR/run-h2h.sh"; then
  PASS_CNT=$((PASS_CNT + 1))
else
  echo "FAIL [scope_labels]: missing explicit timing_scope labels in run-h2h.sh" >&2
  FAIL_CNT=$((FAIL_CNT + 1))
fi

# A failed stream must propagate even after clean post-run hardware checks.
printf '%s\n' 'STAGE_H2H_VLLM=PASS load_s=1' > "$OUT/summary.log"
h2h_streams_ok
printf '%s\n' 'STAGE_H2H_SGLANG=FAIL failed_arms=1 load_s=1' >> "$OUT/summary.log"
if h2h_streams_ok; then
  echo "FAIL [stream exit status]" >&2
  exit 1
fi
PASS_CNT=$((PASS_CNT + 1))

if [ "$FAIL_CNT" -ne 0 ]; then
  echo "H2H_SSE_REGRESSION=FAIL passed=$PASS_CNT failed=$FAIL_CNT" >&2
  exit 1
fi
echo "H2H_SSE_REGRESSION=PASS cases=$PASS_CNT"
