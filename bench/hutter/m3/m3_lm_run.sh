#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Polite cooperative Hutter M3 compact neural predictor loop on DGX Spark GB10.
# Trains a compact 8-layer looped-core OLLMCK03 Wikipedia subword LM via Zero-CUDA
# forge_gb10_train in short 5-minute spark-window bursts, quantizes Q4_0 weights in
# pure OM-2, and gates promotions on exact combined MDL (weights + merges + stream).
# Controls: touch $WORK/PAUSE to pause; touch $WORK/STOP to stop cleanly.
set -eu

WORK="${M3_LM_WORK:-/home/drakestapleton/work/hutter-m3-lm-live}"
BIN_DIR="${M3_LM_BIN:-/tmp/hutter-m3-gates}"
EVAL="${M3_EVAL_BIN:-$BIN_DIR/m3_lm_eval}"
FORGE="${FORGE_BIN:-/home/drakestapleton/work/forge-gb10-overnight/bin/forge_gb10_train}"
CAP="${FORGE_CAP:-/home/drakestapleton/work/forge-gb10-overnight/bin/forge_gb10_train.omsc01}"
OLLM="${OLLM_BIN:-/home/drakestapleton/.local/bin/ollm}"
ENWIK9="${ENWIK9_PATH:-/tmp/hutter-semantic.4QA1opOG/enwik9}"
BOARD="${BOARD_MD:-$HOME/handoffs/BOARD.md}"
CPU_SET="${CPU_SET:-12-13}"
STEP_CHUNK="${STEP_CHUNK:-3000}"
WALL_CAP="${WALL_CAP:-280}"
FORGE_TIMEOUT="${FORGE_TIMEOUT:-360}"
LEASE_MIN="${LEASE_MIN:-7}"
LEASE_TTL="${LEASE_TTL:-420}"
BURST_COOLDOWN="${BURST_COOLDOWN:-30}"
MAX_ROUNDS="${MAX_ROUNDS:-0}"

mkdir -p "$WORK/data" "$WORK/run/out" "$WORK/tmp"
cd "$WORK"

[ -x "$EVAL" ]  || { echo "missing eval: $EVAL" >&2; exit 2; }
[ -x "$FORGE" ] || { echo "missing forge: $FORGE" >&2; exit 2; }
[ -x "$OLLM" ]  || { echo "missing ollm: $OLLM" >&2; exit 2; }
[ -f "$ENWIK9" ] || { echo "missing enwik9: $ENWIK9" >&2; exit 2; }

run_cpu() {
  if command -v taskset >/dev/null 2>&1 && [ -n "$CPU_SET" ]; then
    taskset -c "$CPU_SET" nice -n 10 "$@"
  else
    nice -n 10 "$@"
  fi
}

# Disjoint Wikipedia split: zero overlap with m10 (0..10M) or unseen sep (50/350/650/950M).
# ollm bpefit/bpeenc require NUL-separated documents (whole stories); frame at </page>.
if [ ! -f "$WORK/data/ready" ]; then
  echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") PREP extracting disjoint enwik9 train/held splits" >> "$WORK/decisions.log"
  : > "$WORK/data/train_wiki.raw"
  for off_mb in 12 95 190 381; do
    dd if="$ENWIK9" bs=1048576 skip="$off_mb" count=8 status=none >> "$WORK/data/train_wiki.raw"
  done
  : > "$WORK/data/held_wiki.raw"
  for off in 50000000 350000000 650000000 950000000; do
    dd if="$ENWIK9" bs=65536 skip=$((off / 65536)) count=8 status=none >> "$WORK/data/held_wiki.raw"
  done
  run_cpu awk '{print; if ($0 ~ /<\/page>/) printf "%c", 0}' "$WORK/data/train_wiki.raw" > "$WORK/data/train_wiki.txt"
  run_cpu awk '{print; if ($0 ~ /<\/page>/) printf "%c", 0}' "$WORK/data/held_wiki.raw" > "$WORK/data/held_wiki.txt"
  rm -f "$WORK/data/train_wiki.raw" "$WORK/data/held_wiki.raw"
  run_cpu "$OLLM" bpefit "$WORK/data/train_wiki.txt" "$WORK/data/merges_wiki4096.bin" 4096 2097152
  run_cpu "$OLLM" bpeenc "$WORK/data/merges_wiki4096.bin" 4096 "$WORK/data/train_wiki.txt" "$WORK/data/train_wiki.tok"
  run_cpu "$OLLM" bpeenc "$WORK/data/merges_wiki4096.bin" 4096 "$WORK/data/held_wiki.txt" "$WORK/data/held_wiki.tok"
  date -u +"%Y-%m-%dT%H:%M:%SZ" > "$WORK/data/ready"
fi

if [ ! -f "$WORK/run/latest.ck" ]; then
  echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") INIT creating 8-layer looped-core OLLMCK03 init.ck" >> "$WORK/decisions.log"
  run_cpu "$OLLM" init "$WORK/run/init.ck" 4096 256 384 6 1536 8 16 1337 200000 300 1 2 4 2
  cp -f "$WORK/run/init.ck" "$WORK/run/latest.ck"
  cp -f "$WORK/run/init.ck" "$WORK/run/best.ck"
fi

cat > "$WORK/run/m3_lm.toml" <<'EOF'
[model]
vocab_size = 4096
hidden_size = 384
num_layers = 8
num_heads = 6
num_kv_heads = 6
head_dim = 64
intermediate_size = 1536
max_seq_len = 256

[loop]
loop_start = 2
loop_end = 5
loop_count = 2

[train]
dtype = "bf16"
sdpa_backend = "math"
optim = "adamw"
sched = "cosine"
batch_size = 16
micro_batch_size = 16
grad_accum = 1
max_steps = 200000
warmup_steps = 200
tp_size = 1
pp_size = 1
dp_size = 1
EOF

board_is_free() {
  [ -f "$BOARD" ] || return 0
  last="$(grep -E ' (CLAIM|RELEASE) ' "$BOARD" | grep 'board_ref=gpu' | tail -n 1 || true)"
  [ -z "$last" ] && return 0
  case "$last" in
    *" RELEASE "*) return 0 ;;
    *) return 1 ;;
  esac
}

realizer_lease() {
  action="$1"
  ttl="$2"
  xid="$3"
  payload="{\"holder\":\"agy-hutter-m3-lm\",\"lane_job\":\"hutter-m3-lm\",\"board_ref\":\"gpu\",\"device_mask\":1,\"mode\":\"exclusive\",\"ttl_sec\":${ttl},\"pid\":$$,\"xid_delta\":${xid}}"
  if command -v atlas-vault >/dev/null 2>&1; then
    atlas-vault run CORTEX_TOKEN -- /usr/bin/curl -q --noproxy '*' --fail --silent --max-time 5 \
      --variable '%CORTEX_TOKEN' --expand-header 'Authorization: Bearer {{CORTEX_TOKEN}}' \
      -H 'Content-Type: application/json' --data "$payload" \
      "http://127.0.0.1:18080/api/realizer/lease/${action}"
  else
    return 1
  fi
}

# Restore cumulative state across restarts (fallback to latest.ck header offset 72).
if [ -f "$WORK/state.env" ]; then
  # shellcheck disable=SC1091
  . "$WORK/state.env"
else
  round=0
  promoted=0
  total_steps=0
  best_total_b=0
  best_bpb_micro=0
  best_q4_b=0
fi
if [ -f "$WORK/run/latest.ck" ]; then
  ck_step_init="$(od -An -t u8 -j 72 -N 8 "$WORK/run/latest.ck" 2>/dev/null | tr -d ' \n' || true)"
  if [ -n "$ck_step_init" ] && [ "$ck_step_init" -gt "$total_steps" ] 2>/dev/null; then
    total_steps="$ck_step_init"
  fi
fi
mrg_b="$(stat -c %s "$WORK/data/merges_wiki4096.bin")"

save_state() {
  cat > "$WORK/state.env.tmp" <<EOF
round=$round
promoted=$promoted
total_steps=$total_steps
best_total_b=$best_total_b
best_bpb_micro=$best_bpb_micro
best_q4_b=$best_q4_b
EOF
  mv -f "$WORK/state.env.tmp" "$WORK/state.env"
}

write_status() {
  verdict="$1"
  note="$2"
  cat > "$WORK/latest.txt.tmp" <<EOF
M3LM round=$round promoted=$promoted total_steps=$total_steps best_bpb_micro=$best_bpb_micro best_q4_bytes=$best_q4_b merges_bytes=$mrg_b best_total_bytes=$best_total_b verdict=$verdict $note
EOF
  mv -f "$WORK/latest.txt.tmp" "$WORK/latest.txt"
  cat > "$WORK/feedback.txt.tmp" <<EOF
Hutter M3 Compact Neural LM Loop ($(date -u +"%Y-%m-%dT%H:%M:%SZ"))
Round: $round | Promoted: $promoted | Cumulative GB10 steps: $total_steps
Best unseen eval_bpb_micro: $best_bpb_micro | Q4_0 weights: ${best_q4_b} B | Merges: ${mrg_b} B
Projected combined enwik9 MDL: ${best_total_b} B (q4 + merges + stream)
Latest verdict: $verdict
Note: $note
EOF
  mv -f "$WORK/feedback.txt.tmp" "$WORK/feedback.txt"
}

write_status "INIT_READY" "model=8L_looped_OLLMCK03"

while :; do
  if [ -f "$WORK/STOP" ]; then
    write_status "STOPPED" "stop_file"
    exit 0
  fi
  if [ -f "$WORK/PAUSE" ]; then
    sleep 5
    continue
  fi
  if [ "$MAX_ROUNDS" -gt 0 ] && [ "$round" -ge "$MAX_ROUNDS" ]; then
    write_status "DONE" "max_rounds"
    exit 0
  fi

  # Wait politely until GB10 board is free
  while ! board_is_free; do
    [ -f "$WORK/STOP" ] && exit 0
    sleep 5
  done

  round=$((round + 1))
  target_steps=$((total_steps + STEP_CHUNK))
  wid=""
  if command -v spark-window >/dev/null 2>&1; then
    wid="$(spark-window open hutter-m3-lm --lease "$LEASE_MIN" --gb10 exclusive --quiet none 2>/dev/null | tail -n 1 || true)"
    if [ -z "$wid" ]; then
      echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round WAIT window_busy" >> "$WORK/decisions.log"
      sleep 30
      continue
    fi
  fi
  if ! realizer_lease claim "$LEASE_TTL" 0 >/dev/null 2>&1; then
    [ -z "$wid" ] || spark-window close "$wid" >/dev/null 2>&1 || true
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round WAIT lease_denied" >> "$WORK/decisions.log"
    sleep 30
    continue
  fi

  rm -f "$WORK/tmp/forge.log"
  frc=0
  timeout --kill-after=10s ${FORGE_TIMEOUT}s "$FORGE" forge-run \
    "$WORK/run/m3_lm.toml" \
    "$WORK/run/latest.ck" \
    "$WORK/run/best.ck" \
    "$WORK/data/train_wiki.tok" \
    "$WORK/data/held_wiki.tok" \
    "$WORK/data/merges_wiki4096.bin" \
    "$WORK/run/out" \
    "$target_steps" 300 500 "$target_steps" "$CAP" "$WALL_CAP" 64 \
    > "$WORK/tmp/forge.log" 2>&1 || frc=$?

  realizer_lease release 0 0 >/dev/null 2>&1 || true
  [ -z "$wid" ] || spark-window close "$wid" >/dev/null 2>&1 || true

  if [ "$frc" -ne 0 ]; then
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round FORGE_ERR rc=$frc" >> "$WORK/decisions.log"
    write_status "FORGE_ERR" "rc=$frc"
    sleep 60
    continue
  fi

  done_line="$(grep 'FORGE_DONE' "$WORK/tmp/forge.log" | tail -n 1 || true)"
  ckpt_line="$(grep 'FORGE_CKPT' "$WORK/tmp/forge.log" | tail -n 1 || true)"
  # gb10_runner writes run/best.ck on every FORGE_EVAL line with best=1.
  # Score and promote best.ck (lowest bpb_micro in this burst) while keeping
  # run/latest.ck as the continuous resume checkpoint.
  eval_line="$(grep 'FORGE_EVAL' "$WORK/tmp/forge.log" | grep 'best=1' | tail -n 1 || true)"
  cand_src="best.ck"
  if [ -z "$eval_line" ]; then
    eval_line="$(grep 'FORGE_EVAL' "$WORK/tmp/forge.log" | tail -n 1 || true)"
    cand_src="latest.ck"
  fi
  cand_ck="$WORK/run/$cand_src"
  cand_step="$(printf '%s' "$eval_line" | sed -n 's/.*step=\([0-9]*\).*/\1/p')"
  steps_delta="$(printf '%s' "$done_line" | sed -n 's/.*steps=\([0-9]*\).*/\1/p')"
  ckpt_step="$(printf '%s' "$ckpt_line" | sed -n 's/.*step=\([0-9]*\).*/\1/p')"
  nan_skips="$(printf '%s' "$done_line" | sed -n 's/.*nan_skips=\([0-9]*\).*/\1/p')"
  bpb_micro="$(printf '%s' "$eval_line" | sed -n 's/.*bpb_micro=\([0-9]*\).*/\1/p')"
  [ -n "$steps_delta" ] || steps_delta=0
  if [ -n "$ckpt_step" ]; then
    total_steps="$ckpt_step"
  else
    total_steps=$((total_steps + steps_delta))
  fi
  [ -n "$nan_skips" ] || nan_skips=0

  if [ -z "$bpb_micro" ] || [ "$nan_skips" -ne 0 ]; then
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round SKIP steps=$total_steps nan_skips=$nan_skips bpb=$bpb_micro" >> "$WORK/decisions.log"
    write_status "SKIP" "nan_skips=$nan_skips"
    sleep "$BURST_COOLDOWN"
    continue
  fi

  # Pure-OM FNV-1a verify + Q4_0 quantize + exact combined MDL gate on best.ck
  mdl_out="$(run_cpu "$EVAL" score "$cand_ck" "$WORK/data/merges_wiki4096.bin" "$bpb_micro" "$WORK/tmp/cand.omq4" "$best_total_b")"
  echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round src=$cand_src step=$cand_step $mdl_out" >> "$WORK/decisions.log"
  admit="$(printf '%s' "$mdl_out" | sed -n 's/.*admit=\([0-9]*\).*/\1/p')"
  cand_tot="$(printf '%s' "$mdl_out" | sed -n 's/.*proj_enwik9_total_b=\([0-9]*\).*/\1/p')"
  cand_q4="$(printf '%s' "$mdl_out" | sed -n 's/.*q4_bytes=\([0-9]*\).*/\1/p')"
  if [ "$admit" = "1" ]; then
    cp -f "$WORK/tmp/cand.omq4" "$WORK/champion.omq4.tmp" && mv -f "$WORK/champion.omq4.tmp" "$WORK/champion.omq4"
    cp -f "$cand_ck" "$WORK/champion.ck.tmp" && mv -f "$WORK/champion.ck.tmp" "$WORK/champion.ck"
    best_total_b="$cand_tot"
    best_bpb_micro="$bpb_micro"
    best_q4_b="$cand_q4"
    promoted=$((promoted + 1))
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round PROMOTE src=$cand_src cand_step=$cand_step steps=$total_steps bpb_micro=$best_bpb_micro total_b=$best_total_b" >> "$WORK/decisions.log"
    write_status "PROMOTED" "src=$cand_src cand_step=$cand_step $mdl_out"
  else
    write_status "HELD" "src=$cand_src cand_step=$cand_step $mdl_out"
  fi
  save_state
  sleep "$BURST_COOLDOWN"
done
