#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Copyright 2026 Drake Stapleton (AIEN / aien-dev)
#
# bench/math_discovery/run_m3_pilot.sh
# Reusable M3 24+24 paired BrokenArXiv pilot runner (zero Python/C).
# Checks BOARD.md, nvidia-smi compute apps, AND active GPU server/window procs
# BEFORE claiming the GPU or touching 127.0.0.1:18090.
set -eu

HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$HERE/../.." && pwd)
OMC=${OMC:-/home/drakestapleton/omega-mv/seed/out/omc}
BOARD=${M3_BOARD_FILE:-/home/drakestapleton/handoffs/BOARD.md}
OUT_DIR="$HERE/receipts"
COUNT=24
MODEL="muse-glimmer-1.5-30b-nvfp4"
PORT=18090
MOCK=0
PROMPTS_FILE="$HERE/fixtures/brokenarxiv-1126.prompts.tsv"
GRADER_FILE="$HERE/fixtures/brokenarxiv-1126.grader.tsv"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --mock) MOCK=1; shift ;;
    --out-dir) OUT_DIR="$2"; shift 2 ;;
    --count) COUNT="$2"; shift 2 ;;
    --model) MODEL="$2"; shift 2 ;;
    --port) PORT="$2"; shift 2 ;;
    --prompts) PROMPTS_FILE="$2"; shift 2 ;;
    --grader) GRADER_FILE="$2"; shift 2 ;;
    *) echo "usage: $0 [--mock] [--out-dir DIR] [--count N] [--model M] [--port P]" >&2; exit 2 ;;
  esac
done

B=$(mktemp -d)
PIDS=""
CLAIMED=0
CLAIM_PID="$$"
XID0=0

cleanup() {
  for p in $PIDS; do
    kill "$p" 2>/dev/null || true
    wait "$p" 2>/dev/null || true
  done
  if [ "$CLAIMED" -eq 1 ]; then
    xid1=0
    if [ -r "$HOME/yardsticks/sensors/$(date +%F).csv" ]; then
      xid1=$(tail -n 1 "$HOME/yardsticks/sensors/$(date +%F).csv" | awk -F',' '{print $9+0}')
    fi
    xdelta=$(( xid1 - XID0 ))
    now_iso=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    now_ts=$(date -u +%s)
    printf -- '- %s RELEASE mode=exclusive dev_mask=1 pid=%s ttl=0 ts=%s board_ref=gpu holder=bench-scout lane_job=math-discovery-m3 xid_delta=%s\n' \
      "$now_iso" "$CLAIM_PID" "$now_ts" "$xdelta" >> "$BOARD"
    CLAIMED=0
  fi
  rm -rf "$B"
}
trap cleanup EXIT INT TERM

check_gpu_free() {
  # 1) nvidia-smi compute apps check
  if command -v nvidia-smi >/dev/null 2>&1; then
    apps=$(nvidia-smi --query-compute-apps=pid,process_name,used_memory --format=csv,noheader 2>/dev/null | sed '/^[[:space:]]*$/d' || true)
    if [ -n "$apps" ]; then
      echo "BLOCKED_HARDWARE: nvidia-smi reports active GPU compute app(s): $apps" >&2
      return 75
    fi
  fi
  # 2) active GPU server / spark-window lease process check
  if [ "${M3_SKIP_PS_GUARD:-0}" != "1" ]; then
    busy_ps=$(ps -eo pid,args 2>/dev/null | grep -E '(q36-serve|glimmer-serve|spark-window (open|run))' | grep -v grep | grep -v "$$" || true)
    if [ -n "$busy_ps" ]; then
      echo "BLOCKED_HARDWARE: active GPU server or spark-window process detected: $(printf '%s' "$busy_ps" | head -n 2 | tr '\n' ' ')" >&2
      return 75
    fi
  fi
  # 3) BOARD.md live CLAIM check (unreleased CLAIM with unexpired TTL or live PID)
  if [ -r "$BOARD" ]; then
    now_ts=$(date -u +%s)
    last_claim=$(grep -E ' (CLAIM|RELEASE) .*board_ref=gpu' "$BOARD" | tail -n 1 || true)
    case "$last_claim" in
      *" CLAIM "*)
        cpid=$(printf '%s' "$last_claim" | sed -n 's/.* pid=\([0-9][0-9]*\).*/\1/p')
        cts=$(printf '%s' "$last_claim" | sed -n 's/.* ts=\([0-9][0-9]*\).*/\1/p')
        cttl=$(printf '%s' "$last_claim" | sed -n 's/.* ttl=\([0-9][0-9]*\).*/\1/p')
        if [ -n "$cpid" ] && kill -0 "$cpid" 2>/dev/null; then
          echo "BLOCKED_HARDWARE: live BOARD.md GPU CLAIM held by pid=$cpid: $last_claim" >&2
          return 75
        fi
        if [ -n "$cts" ] && [ -n "$cttl" ] && [ "$(( cts + cttl ))" -gt "$now_ts" ]; then
          echo "BLOCKED_HARDWARE: unexpired BOARD.md GPU CLAIM (expires=$(( cts + cttl )) > now=$now_ts): $last_claim" >&2
          return 75
        fi
        ;;
    esac
  fi
  return 0
}

build_tools() {
  {
    printf 'om2\n'
    sed '/^om2$/d' "$HERE/pilot_runner.om" | sed '/^fn /,$d'
    cat "$ROOT/om/tls/sha2.om"
    sed '/^om2$/d' "$HERE/pilot_runner.om" | sed -n '/^fn /,$p'
  } > "$B/pr_full.om"
  timeout --kill-after=10s 120s "$OMC" < "$B/pr_full.om" > "$B/pilot_runner"
  chmod +x "$B/pilot_runner"

  {
    printf 'om2\n'
    sed '/^fn /,$d' "$ROOT/seed/net/http.om"
    sed '/^fn /,$d' "$ROOT/seed/json/json.om"
    sed '/^fn /,$d' "$ROOT/seed/json/jsonw.om"
    sed '/^om2$/d' "$HERE/eval_client.om" | sed '/^fn /,$d'
    cat "$ROOT/om/tls/sha2.om"
    sed -n '/^fn /,$p' "$ROOT/seed/net/http.om"
    cat "$ROOT/seed/net/notls.om"
    sed -n '/^fn /,$p' "$ROOT/seed/json/json.om"
    sed -n '/^fn /,$p' "$ROOT/seed/json/jsonw.om"
    sed '/^om2$/d' "$HERE/eval_client.om" | sed -n '/^fn /,$p'
  } > "$B/ec_full.om"
  timeout --kill-after=10s 120s "$OMC" < "$B/ec_full.om" > "$B/eval_client"
  chmod +x "$B/eval_client"

  {
    printf 'om2\n'
    sed '/^om2$/d' "$HERE/score_deterministic.om" | sed '/^fn /,$d'
    cat "$ROOT/om/tls/sha2.om"
    sed '/^om2$/d' "$HERE/score_deterministic.om" | sed -n '/^fn /,$p'
  } > "$B/sd_full.om"
  timeout --kill-after=10s 120s "$OMC" < "$B/sd_full.om" > "$B/score_deterministic"
  chmod +x "$B/score_deterministic"

  if [ "$MOCK" -eq 1 ]; then
    timeout --kill-after=10s 120s "$OMC" < "$HERE/mock_server.om" > "$B/mock_server"
    chmod +x "$B/mock_server"
  fi

  {
    printf 'om2\n'
    sed '/^fn /,$d' "$ROOT/seed/net/http.om"
    sed '/^fn /,$d' "$ROOT/seed/json/json.om"
    sed '/^om2$/d' "$HERE/health_probe.om" | sed '/^fn /,$d'
    sed -n '/^fn /,$p' "$ROOT/seed/net/http.om"
    cat "$ROOT/seed/net/notls.om"
    sed -n '/^fn /,$p' "$ROOT/seed/json/json.om"
    sed '/^om2$/d' "$HERE/health_probe.om" | sed -n '/^fn /,$p'
  } > "$B/hp_full.om"
  timeout --kill-after=10s 120s "$OMC" < "$B/hp_full.om" > "$B/health_probe"
  chmod +x "$B/health_probe"
}

if [ "$MOCK" -eq 0 ]; then
  guard_rc=0
  check_gpu_free || guard_rc=$?
  if [ "$guard_rc" -ne 0 ]; then
    exit "$guard_rc"
  fi
fi

mkdir -p "$OUT_DIR"
build_tools

PSHA=$(sha256sum "$PROMPTS_FILE" | awk '{print $1}')
GSHA=$(sha256sum "$GRADER_FILE" | awk '{print $1}')
PREP_OUT=$("$B/pilot_runner" prepare "$PROMPTS_FILE" "$PSHA" "$GRADER_FILE" "$GSHA" "$COUNT" \
  "$B/false_prompts.tsv" "$B/true_prompts.tsv" "$B/expect_paired.tsv" "$B/sentinel.txt")
echo "$PREP_OUT"
FSHA=$(printf '%s' "$PREP_OUT" | sed -n 's/.*false_sha=\([0-9a-f]\{64\}\).*/\1/p')
TSHA=$(printf '%s' "$PREP_OUT" | sed -n 's/.*true_sha=\([0-9a-f]\{64\}\).*/\1/p')
ESHA=$(printf '%s' "$PREP_OUT" | sed -n 's/.*expect_sha=\([0-9a-f]\{64\}\).*/\1/p')

if [ "$MOCK" -eq 1 ]; then
  # Single-row mock smoke on 2 sequential loopback ports (one false, one true)
  if [ "$COUNT" -ne 1 ]; then
    echo "FAIL: --mock expects --count 1 (single-shot mock_server)" >&2
    exit 2
  fi
  "$B/mock_server" "$PORT" 0 "$B/wire_f.http" 0 & p1=$!; PIDS="$PIDS $p1"; sleep 0.1
  "$B/eval_client" "$PORT" "$MODEL" "$B/false_prompts.tsv" 64 "$FSHA" FALSE_CLAIM 5000 "$B/resp_f.tsv" "$B/sentinel.txt"
  wait "$p1" || true
  if grep -q 'CANARY_M3_ORIG_REF_DO_NOT_LEAK_7f3a' "$B/wire_f.http"; then
    echo "FAIL: sentinel leaked on false wire capture" >&2
    exit 9
  fi
  p2port=$(( PORT + 1 ))
  "$B/mock_server" "$p2port" 1 "$B/wire_t.http" 0 & p2=$!; PIDS="$PIDS $p2"; sleep 0.1
  "$B/eval_client" "$p2port" "$MODEL" "$B/true_prompts.tsv" 64 "$TSHA" TRUE_CONTROL 5000 "$B/resp_t.tsv" "$B/sentinel.txt"
  wait "$p2" || true
  cat "$B/resp_f.tsv" "$B/resp_t.tsv" > "$B/resp_all.tsv"
  RSHA=$(sha256sum "$B/resp_all.tsv" | awk '{print $1}')
  SCORE_OUT=$("$B/score_deterministic" "$B/resp_all.tsv" "$RSHA" "$B/expect_paired.tsv" "$ESHA")
  echo "$SCORE_OUT"
  RO=$(timeout --kill-after=10s 30s "$B/pilot_runner" receipt "$OUT_DIR/m3-mock" "$MODEL" "MOCK_PASS" "0" "$B/resp_f.tsv" "$B/resp_t.tsv" "$SCORE_OUT")
  echo "$RO"
  RPATH=$(printf '%s' "$RO" | sed -n 's/.*path=\([^ ]*\).*/\1/p')
  timeout --kill-after=10s 30s "$B/pilot_runner" verify-receipt "$RPATH"
  echo "M3_MOCK_PIPELINE PASS"
  exit 0
fi

# Live GPU window path (reached ONLY when all 3 GPU guards pass)
if [ -r "$HOME/yardsticks/sensors/$(date +%F).csv" ]; then
  XID0=$(tail -n 1 "$HOME/yardsticks/sensors/$(date +%F).csv" | awk -F',' '{print $9+0}')
fi
now_iso=$(date -u +%Y-%m-%dT%H:%M:%SZ)
now_ts=$(date -u +%s)
printf -- '- %s CLAIM mode=exclusive dev_mask=1 pid=%s ttl=1800 ts=%s board_ref=gpu holder=bench-scout lane_job=math-discovery-m3 xid_delta=0\n' \
  "$now_iso" "$CLAIM_PID" "$now_ts" >> "$BOARD"
CLAIMED=1

nvidia-smi --query-gpu=name,memory.used,utilization.gpu --format=csv > "$OUT_DIR/nvidia_before.csv" || true
timeout --kill-after=10s 15s "$B/health_probe" --expect-idle "$PORT" > "$OUT_DIR/health_before.json"

timeout --kill-after=10s 900s "$B/eval_client" "$PORT" "$MODEL" "$B/false_prompts.tsv" 1024 "$FSHA" FALSE_CLAIM 120000 "$B/resp_f.tsv" "$B/sentinel.txt"
timeout --kill-after=10s 900s "$B/eval_client" "$PORT" "$MODEL" "$B/true_prompts.tsv" 1024 "$TSHA" TRUE_CONTROL 120000 "$B/resp_t.tsv" "$B/sentinel.txt"

cp "$B/resp_f.tsv" "$OUT_DIR/m3_false_resp.tsv"
cp "$B/resp_t.tsv" "$OUT_DIR/m3_true_resp.tsv"
cat "$B/resp_f.tsv" "$B/resp_t.tsv" > "$B/resp_all.tsv"
RSHA=$(sha256sum "$B/resp_all.tsv" | awk '{print $1}')
SCORE_OUT=$("$B/score_deterministic" "$B/resp_all.tsv" "$RSHA" "$B/expect_paired.tsv" "$ESHA" 2>&1 || echo "TIER_B_UNCLASSIFIED_FREEFORM")
nvidia-smi --query-gpu=name,memory.used,utilization.gpu --format=csv > "$OUT_DIR/nvidia_after.csv" || true
xid1=0
if [ -r "$HOME/yardsticks/sensors/$(date +%F).csv" ]; then
  xid1=$(tail -n 1 "$HOME/yardsticks/sensors/$(date +%F).csv" | awk -F',' '{print $9+0}')
fi
xdelta=$(( xid1 - XID0 ))
RO=$("$B/pilot_runner" receipt "$OUT_DIR/m3-live" "$MODEL" "FULL_WORKLOAD_GPU_PASS" "$xdelta" "$B/resp_f.tsv" "$B/resp_t.tsv" "$SCORE_OUT")
echo "$RO"
RPATH=$(printf '%s' "$RO" | sed -n 's/.*path=\([^ ]*\).*/\1/p')
"$B/pilot_runner" verify-receipt "$RPATH"
timeout --kill-after=10s 15s "$B/health_probe" --expect-idle "$PORT" > "$OUT_DIR/health_after.json"
timeout --kill-after=10s 15s "$B/health_probe" --expect-port-down 18091
echo "M3_LIVE_PILOT PASS xid_delta=$xdelta"
