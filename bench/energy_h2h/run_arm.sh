#!/bin/sh
# Turnkey single-arm runner for the Spark GB10 LLM serving energy benchmark (v2).
# Enforces watchdog-safe 60s idle windows OUTSIDE /tmp/aien-gb10.lock, cache-OFF
# probe verification, exact answer grounding, R>=3 repeated trials, sensor audit,
# and SHA-256 sealing. Pass --dry-run to validate everything without touching GPU.
set -eu

ARM=""
MODE="long"
TRIALS=3
PORT=18950
MAX_TOK=256
CONTEXT_LEN=131072
MODEL_NAME="qwen3.6-35b-a3b-fp8"
MODEL_DIR="${MODEL_DIR:-$HOME/models/qwen3.6-35b-a3b-fp8-95a723d0}"
OUT_DIR=""
DRY_RUN=0
SENSOR_CSV="${SENSOR_CSV:-$HOME/yardsticks/sensors/$(date +%F).csv}"
SERVER_CMD=""

usage() {
  cat <<'EOF'
usage: bench/energy_h2h/run_arm.sh --arm omega|vllm|sglang --out DIR [options]
  --mode short|long       workload mode (default: long)
  --trials N              repeated trials, N >= 3 (default: 3)
  --port PORT             loopback server port (default: 18950)
  --max-tokens N          completion cap, 64..1024 (default: 256)
  --model-dir PATH        model checkpoint directory
  --sensor-csv PATH       spark-sensors CSV (default: today's file)
  --server-cmd CMD        command to launch the engine on --port (required for live run)
  --dry-run               build harness, audit sensors, emit plan & exit 0 (no GPU contact)
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --arm) ARM="$2"; shift 2 ;;
    --mode) MODE="$2"; shift 2 ;;
    --trials) TRIALS="$2"; shift 2 ;;
    --port) PORT="$2"; shift 2 ;;
    --max-tokens) MAX_TOK="$2"; shift 2 ;;
    --model-dir) MODEL_DIR="$2"; shift 2 ;;
    --sensor-csv) SENSOR_CSV="$2"; shift 2 ;;
    --server-cmd) SERVER_CMD="$2"; shift 2 ;;
    --out) OUT_DIR="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "ERROR: unknown arg: $1" >&2; usage; exit 2 ;;
  esac
done

case "$ARM" in omega|vllm|sglang) ;; *) echo "ERROR: --arm must be omega|vllm|sglang" >&2; exit 2 ;; esac
case "$MODE" in short|long) ;; *) echo "ERROR: --mode must be short|long" >&2; exit 2 ;; esac
if [ "$TRIALS" -lt 3 ]; then echo "ERROR: --trials must be >= 3" >&2; exit 2; fi
if [ -z "$OUT_DIR" ]; then echo "ERROR: --out DIR required" >&2; exit 2; fi

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SRC="$ROOT/bench/energy_h2h"
OMC="${OMC:-$ROOT/seed/out/omc}"
mkdir -p "$OUT_DIR/bin" "$OUT_DIR/trials"

assemble_net() {
  {
    printf 'om2\n'
    sed '/^fn /,$d' "$ROOT/seed/net/http.om"
    sed '/^fn /,$d' "$ROOT/seed/json/json.om"
    sed '/^om2$/d' "$SRC/energy_suite.om"
    sed -n '/^fn /,$p' "$ROOT/seed/net/http.om"
    cat "$ROOT/seed/net/notls.om"
    sed -n '/^fn /,$p' "$ROOT/seed/json/json.om"
  } > "$OUT_DIR/bin/energy_suite.om"
}

assemble_net
for unit in energy_reduce energy_sense energy_compare; do
  cp "$SRC/$unit.om" "$OUT_DIR/bin/"
done
for u in energy_suite energy_reduce energy_sense energy_compare; do
  timeout 60 "$OMC" < "$OUT_DIR/bin/$u.om" > "$OUT_DIR/bin/$u"
  chmod +x "$OUT_DIR/bin/$u"
done

MODEL_SHA="MISSING"
if [ -f "$MODEL_DIR/config.json" ]; then
  MODEL_SHA=$(sha256sum "$MODEL_DIR/config.json" | awk '{print $1}')
fi
CORPUS_HASH=$("$OUT_DIR/bin/energy_suite" --corpus-hash "$MODE")
"$OUT_DIR/bin/energy_suite" --gen-manifest > "$OUT_DIR/CORPUS_MANIFEST.tsv"

echo "=== ENERGY H2H V2 PREFLIGHT ==="
echo "arm=$ARM mode=$MODE trials=$TRIALS port=$PORT max_tokens=$MAX_TOK context_len=$CONTEXT_LEN"
echo "model_sha256=$MODEL_SHA"
echo "corpus_hash=$CORPUS_HASH"
echo "sensor_csv=$SENSOR_CSV"

if [ -f "$SENSOR_CSV" ]; then
  "$OUT_DIR/bin/energy_sense" --audit "$SENSOR_CSV" || echo "WARN: sensor audit reported gaps/anomalies (check quiet window before live run)"
else
  echo "WARN: sensor_csv not found: $SENSOR_CSV"
fi

if [ "$DRY_RUN" = "1" ]; then
  echo "DRY_RUN=1 (zero GPU contact, zero locks taken)"
  cat > "$OUT_DIR/PLAN.txt" <<EOF
arm=$ARM
mode=$MODE
trials=$TRIALS
port=$PORT
max_tokens=$MAX_TOK
context_len=$CONTEXT_LEN
model_sha256=$MODEL_SHA
corpus_hash=$CORPUS_HASH
sensor_csv=$SENSOR_CSV
required_env=QUIET_BOX (0 compute apps, no aien-translate/background tenants)
phase_pre_idle=energy_sense --idle-window SENSOR_CSV 60 (OUTSIDE /tmp/aien-gb10.lock)
phase_cold=launch server -> /health ready -> energy_suite aid=1 COLD_ANS1 LAUNCH_MS
phase_steady=energy_suite aid=2..11 STEADY_ANS 0
phase_probe=energy_suite aid=11 CACHE_PROBE <aid11_ttft_ms>
phase_post_idle=teardown + 12s cooldown -> energy_sense --post-window SENSOR_CSV 60 (OUTSIDE lock)
phase_reduce=energy_reduce SENSOR_CSV TRIAL.tsv > trialN.red
phase_compare=energy_compare BASE.man CAND.man
EOF
  exit 0
fi

if [ -z "$SERVER_CMD" ]; then
  echo "ERROR: --server-cmd required for live run (use --dry-run to stage without GPU)" >&2
  exit 2
fi
if [ "$MODEL_SHA" = "MISSING" ]; then
  echo "ERROR: model config.json missing under $MODEL_DIR" >&2
  exit 2
fi
if ! "$OUT_DIR/bin/energy_sense" --audit "$SENSOR_CSV" > "$OUT_DIR/sensor_pre_audit.log"; then
  echo "ERROR: pre-run sensor audit failed; refusing live run" >&2
  exit 1
fi
if command -v nvidia-smi > /dev/null 2>&1; then
  apps=$(nvidia-smi --query-compute-apps=pid --format=csv,noheader | tr -d ' \n')
  if [ -n "$apps" ]; then
    echo "ERROR: GPU busy (compute apps running: $apps); refusing live run" >&2
    exit 1
  fi
fi

MANIFEST="$OUT_DIR/${ARM}.man"
printf 'arm\t%s\nmodel_sha256\t%s\ncorpus_hash\t%s\nmode\t%s\nmax_tokens\t%s\ncontext_len\t%s\n' \
  "$ARM" "$MODEL_SHA" "$CORPUS_HASH" "$MODE" "$MAX_TOK" "$CONTEXT_LEN" > "$MANIFEST"

for tid in $(seq 1 "$TRIALS"); do
  tdir="$OUT_DIR/trials/t${tid}"
  mkdir -p "$tdir"
  tsv="$tdir/trial.tsv"
  : > "$tsv"

  echo "=== Trial $tid/$TRIALS: 60s pre-idle (OUTSIDE GPU lock) ==="
  sleep 65
  "$OUT_DIR/bin/energy_sense" --idle-window "$SENSOR_CSV" 60 | tail -n 1 >> "$tsv"

  echo "=== Trial $tid/$TRIALS: launching $ARM ==="
  launch_ms=$(date +%s%3N)
  sh -c "$SERVER_CMD" > "$tdir/server.log" 2>&1 &
  spid=$!
  cleanup() {
    kill -TERM "$spid" 2>/dev/null || true
    wait "$spid" 2>/dev/null || true
  }
  trap cleanup EXIT INT TERM

  ready=0
  for _ in $(seq 1 420); do
    if curl --noproxy '*' -sf -m 2 "http://127.0.0.1:${PORT}/health" > /dev/null 2>&1; then
      ready=1
      break
    fi
    sleep 1
  done
  if [ "$ready" != "1" ]; then
    echo "ERROR: server did not become healthy on port $PORT within 420s" >&2
    exit 1
  fi

  "$OUT_DIR/bin/energy_suite" "$PORT" "$MODEL_NAME" "$MODE" "$MAX_TOK" "$tid" 1 COLD_ANS1 0 "$tdir/a01.sse" "$launch_ms" >> "$tsv"
  aid11_ttft=0
  for aid in $(seq 2 11); do
    row=$("$OUT_DIR/bin/energy_suite" "$PORT" "$MODEL_NAME" "$MODE" "$MAX_TOK" "$tid" "$aid" STEADY_ANS 0 "$tdir/a${aid}.sse")
    printf '%s\n' "$row" >> "$tsv"
    if [ "$aid" = "11" ]; then
      aid11_ttft=$(printf '%s\n' "$row" | awk -F'\t' '{print $5}')
    fi
  done
  "$OUT_DIR/bin/energy_suite" "$PORT" "$MODEL_NAME" "$MODE" "$MAX_TOK" "$tid" 11 CACHE_PROBE "$aid11_ttft" "$tdir/probe.sse" >> "$tsv"

  cleanup
  trap - EXIT INT TERM

  echo "=== Trial $tid/$TRIALS: 12s cooldown + 60s post-idle (OUTSIDE GPU lock) ==="
  sleep 75
  "$OUT_DIR/bin/energy_sense" --post-window "$SENSOR_CSV" 60 | tail -n 1 >> "$tsv"

  "$OUT_DIR/bin/energy_reduce" "$SENSOR_CSV" "$tsv" > "$tdir/trial.red"
  printf 'trial\t%s\n' "$tdir/trial.red" >> "$MANIFEST"
  echo "=== Trial $tid/$TRIALS done: $(grep '^VERDICT=' "$tdir/trial.red") ==="
done

(cd "$OUT_DIR" && find . -type f ! -name SHA256SUMS.txt -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS.txt)
echo "ARM_COMPLETE manifest=$MANIFEST"
