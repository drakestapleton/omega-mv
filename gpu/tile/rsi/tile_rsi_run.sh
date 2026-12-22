#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Continuous Pure-OM Tile SM121 Micro-Kernel Superoptimizer Loop on DGX Spark.
# Pinned to CPU cores 12-13 with polite 2-second cooperative GB10 verification bursts.
# Controls: touch $WORK/PAUSE to pause; touch $WORK/STOP to stop cleanly.
set -eu

WORK="${TILE_RSI_WORK:-/home/drakestapleton/work/tile-rsi-live}"
BIN="${TILE_RSI_BIN:-$WORK/bin/tile_rsi_search}"
BOARD="${BOARD_MD:-$HOME/handoffs/BOARD.md}"
CPU_SET="${CPU_SET:-12-13}"
ITERS="${TILE_ITERS:-400}"
VERIFY_EVERY="${VERIFY_EVERY:-8}"
SLEEP_S="${SLEEP_S:-20}"
MAX_ROUNDS="${MAX_ROUNDS:-0}"

mkdir -p "$WORK/bin" "$WORK/tmp"
cd "$WORK"

[ -x "$BIN" ] || { echo "missing binary: $BIN" >&2; exit 2; }

run_cpu() {
  if command -v taskset >/dev/null 2>&1 && [ -n "$CPU_SET" ]; then
    taskset -c "$CPU_SET" nice -n 10 "$@"
  else
    nice -n 10 "$@"
  fi
}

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
  payload="{\"holder\":\"agy-tile-rsi\",\"lane_job\":\"tile-rsi\",\"board_ref\":\"gpu\",\"device_mask\":1,\"mode\":\"exclusive\",\"ttl_sec\":${ttl},\"pid\":$$,\"xid_delta\":${xid}}"
  if command -v atlas-vault >/dev/null 2>&1; then
    atlas-vault run CORTEX_TOKEN -- /usr/bin/curl -q --noproxy '*' --fail --silent --max-time 5 \
      --variable '%CORTEX_TOKEN' --expand-header 'Authorization: Bearer {{CORTEX_TOKEN}}' \
      -H 'Content-Type: application/json' --data "$payload" \
      "http://127.0.0.1:18080/api/realizer/lease/${action}"
  else
    return 1
  fi
}

if [ -f "$WORK/state.env" ]; then
  # shellcheck disable=SC1091
  . "$WORK/state.env"
else
  round=0
  improved_cnt=0
  silicon_passes=0
  best_s1=0
  best_s2=0
  best_s3=0
  last_median_ns=0
  last_tps=0
fi

save_state() {
  cat > "$WORK/state.env.tmp" <<EOF
round=$round
improved_cnt=$improved_cnt
silicon_passes=$silicon_passes
best_s1=$best_s1
best_s2=$best_s2
best_s3=$best_s3
last_median_ns=$last_median_ns
last_tps=$last_tps
EOF
  mv -f "$WORK/state.env.tmp" "$WORK/state.env"
}

if [ ! -f "$WORK/ledger.tsv" ]; then
  printf "round\tutc\tspec\tseed\tvalid_hits\tbase_score\tbest_score\tinsts\tbytes\timproved\tlive_ok\tmedian_ns\ttarget_tps\txid_delta\n" > "$WORK/ledger.tsv"
fi

write_status() {
  verdict="$1"
  note="$2"
  cat > "$WORK/latest.txt.tmp" <<EOF
TILE_RSI round=$round improved=$improved_cnt silicon_passes=$silicon_passes s1_score=$best_s1 s2_score=$best_s2 s3_score=$best_s3 median_ns=$last_median_ns tps=$last_tps verdict=$verdict $note
EOF
  mv -f "$WORK/latest.txt.tmp" "$WORK/latest.txt"
}

write_status "INIT_READY" "specs=E2M1,FP8,WARP"
save_state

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

  round=$((round + 1))
  spec=$(( ((round - 1) % 3) + 1 ))
  seed=$(( 2026122100 + round * 197 ))
  case "$spec" in
    1) prev="$best_s1" ;;
    2) prev="$best_s2" ;;
    *) prev="$best_s3" ;;
  esac

  out="$(run_cpu "$BIN" search "$spec" "$seed" "$ITERS" "$prev" 0)"
  bscore="$(printf '%s' "$out" | sed -n 's/.* best_score=\([0-9]*\).*/\1/p')"
  base_sc="$(printf '%s' "$out" | sed -n 's/.* base_score=\([0-9]*\).*/\1/p')"
  vhits="$(printf '%s' "$out" | sed -n 's/.* valid_hits=\([0-9]*\).*/\1/p')"
  insts="$(printf '%s' "$out" | sed -n 's/.* best_insts=\([0-9]*\).*/\1/p')"
  bytes="$(printf '%s' "$out" | sed -n 's/.* best_bytes=\([0-9]*\).*/\1/p')"
  imp="$(printf '%s' "$out" | sed -n 's/.* improved=\([0-9]*\).*/\1/p')"
  [ -n "$bscore" ] || bscore=0
  [ -n "$base_sc" ] || base_sc=0
  [ -n "$vhits" ] || vhits=0
  [ -n "$insts" ] || insts=0
  [ -n "$bytes" ] || bytes=0
  [ -n "$imp" ] || imp=0

  need_live=0
  if [ "$round" -le 3 ] || [ "$imp" -eq 1 ] || [ $(( round % VERIFY_EVERY )) -eq 0 ]; then
    need_live=1
  fi

  live_ok=0
  xid_delta=0
  med_ns="$last_median_ns"
  tps="$last_tps"
  if [ "$need_live" -eq 1 ] && board_is_free; then
    wid=""
    if command -v spark-window >/dev/null 2>&1; then
      wid="$(spark-window open agy-tile-rsi --lease 2 --gb10 exclusive --quiet none 2>/dev/null | tail -n 1 || true)"
    fi
    if [ -n "$wid" ] && realizer_lease claim 120 0 >/dev/null 2>&1; then
      xid_before="$(sudo -n dmesg 2>/dev/null | grep -icE 'NVRM: Xid' || true)"
      live_rc=0
      live_out="$(timeout --kill-after=5s 30s "$BIN" search "$spec" "$seed" "$ITERS" "$prev" 1 2>&1)" || live_rc=$?
      xid_after="$(sudo -n dmesg 2>/dev/null | grep -icE 'NVRM: Xid' || true)"
      xid_delta=$(( xid_after - xid_before ))
      realizer_lease release 0 "$xid_delta" >/dev/null 2>&1 || true
      spark-window close "$wid" >/dev/null 2>&1 || true
      if [ "$live_rc" -eq 0 ] && [ "$xid_delta" -eq 0 ] && printf '%s' "$live_out" | grep -q 'MICROKERNEL_SASS_PASS'; then
        live_ok=1
        silicon_passes=$((silicon_passes + 1))
        med_ns="$(printf '%s' "$live_out" | sed -n 's/.*median_64_grids_ns=\([0-9]*\).*/\1/p')"
        tps="$(printf '%s' "$live_out" | sed -n 's/.*threads_per_sec=\([0-9]*\).*/\1/p')"
        [ -n "$med_ns" ] || med_ns="$last_median_ns"
        [ -n "$tps" ] || tps="$last_tps"
        last_median_ns="$med_ns"
        last_tps="$tps"
      else
        printf '%s\n' "$live_out" > "$WORK/last_live_warn.txt"
        echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round LIVE_WARN spec=$spec rc=$live_rc xid_delta=$xid_delta" >> "$WORK/decisions.log"
      fi
    else
      [ -z "$wid" ] || spark-window close "$wid" >/dev/null 2>&1 || true
    fi
  fi

  if [ "$prev" -eq 0 ] || [ "$bscore" -lt "$prev" ]; then
    case "$spec" in
      1) best_s1="$bscore" ;;
      2) best_s2="$bscore" ;;
      *) best_s3="$bscore" ;;
    esac
    if [ "$imp" -eq 1 ]; then
      improved_cnt=$((improved_cnt + 1))
    fi
  fi

  utc="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n" \
    "$round" "$utc" "$spec" "$seed" "$vhits" "$base_sc" "$bscore" "$insts" "$bytes" "$imp" "$live_ok" "$med_ns" "$tps" "$xid_delta" >> "$WORK/ledger.tsv"
  verdict="SEARCH_OK"
  [ "$live_ok" -eq 1 ] && verdict="MICROKERNEL_SASS_PASS"
  [ "$imp" -eq 1 ] && verdict="IMPROVED_${verdict}"
  echo "$utc r=$round $verdict spec=$spec valid=$vhits score=$bscore insts=$insts bytes=$bytes live=$live_ok xid_delta=$xid_delta" >> "$WORK/decisions.log"
  write_status "$verdict" "spec=$spec insts=$insts bytes=$bytes xid_delta=$xid_delta"
  save_state
  sleep "$SLEEP_S"
done
