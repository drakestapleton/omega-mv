#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Pure POSIX collector for the live Omega RSI Fleet Dashboard.
# Atomically writes state.json every INTERVAL seconds (zero Python, zero Node).
set -eu

WORK="${DASH_WORK:-/home/drakestapleton/work/fleet-dash-live}"
OUT="$WORK/state.json"
INTERVAL="${DASH_INTERVAL:-5}"
ONCE="${1:-}"

mkdir -p "$WORK"

json_esc() {
  printf '%s' "$1" | tr '\r\n\t' '   ' | sed 's/\\/\\\\/g; s/"/\\"/g'
}

kv_val() {
  # kv_val "line" "key"
  printf '%s' "$1" | sed -n "s/.*${2}=\([^ ]*\).*/\1/p" | head -n 1
}

collect_once() {
  now_utc="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  tmux_list="$(tmux list-sessions -F '#{session_name}' 2>/dev/null || true)"
  has_sess() { printf '%s\n' "$tmux_list" | grep -qx "$1" && printf 'true' || printf 'false'; }

  mp3_up="$(has_sess omega-mp3-rsi)"
  hutter_up="$(has_sess omega-hutter-rsi)"
  m3_up="$(has_sess omega-hutter-m3-lm)"
  forge_up="$(has_sess omega-forge-rlvr)"
  tile_up="$(has_sess omega-tile-rsi)"
  crucible_up="$(has_sess omega-crucible-rsi)"

  # Host / GPU / Router telemetry
  gpu_csv="$(nvidia-smi --query-gpu=temperature.gpu,utilization.gpu,clocks.current.graphics,power.draw --format=csv,noheader,nounits 2>/dev/null | head -n 1 || true)"
  gpu_temp="$(printf '%s' "$gpu_csv" | awk -F',' '{gsub(/ /,"",$1); print $1}')"
  gpu_util="$(printf '%s' "$gpu_csv" | awk -F',' '{gsub(/ /,"",$2); print $2}')"
  gpu_clk="$(printf '%s' "$gpu_csv" | awk -F',' '{gsub(/ /,"",$3); print $3}')"
  gpu_pwr="$(printf '%s' "$gpu_csv" | awk -F',' '{gsub(/ /,"",$4); print $4}')"
  [ -n "$gpu_temp" ] || gpu_temp="—"
  [ -n "$gpu_util" ] || gpu_util="—"
  [ -n "$gpu_clk" ] || gpu_clk="—"
  [ -n "$gpu_pwr" ] || gpu_pwr="—"

  router_http="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 2 http://127.0.0.1:18090/v1/models 2>/dev/null || printf '000')"
  disk_free="$(df -BG / 2>/dev/null | awk 'NR==2 {gsub("G","",$4); print $4}' || printf '0')"
  load_avg="$(uptime 2>/dev/null | sed -n 's/.*load average: //p' | awk -F',' '{gsub(/ /,"",$1); print $1}' || printf '0')"

  # BOARD.md GPU lease tail
  board_lines="$(grep -E ' (CLAIM|RELEASE) ' "$HOME/handoffs/BOARD.md" 2>/dev/null | grep 'board_ref=gpu' | tail -n 8 || true)"
  last_board="$(printf '%s\n' "$board_lines" | tail -n 1)"
  lease_state="IDLE"
  lease_holder="None"
  lease_xid="0"
  if [ -n "$last_board" ]; then
    lease_xid="$(kv_val "$last_board" "xid_delta")"
    [ -n "$lease_xid" ] || lease_xid="0"
    if printf '%s' "$last_board" | grep -q ' CLAIM '; then
      lease_state="CLAIMED"
      lease_holder="$(kv_val "$last_board" "holder")"
      [ -n "$lease_holder" ] || lease_holder="unknown"
    fi
  fi

  # MP3 RSI live metrics
  mp3_pane="$(tmux capture-pane -t omega-mp3-rsi -p 2>/dev/null | tr '\n' ' ' || true)"
  mp3_line="$(tail -n 3 /home/drakestapleton/work/mp3-wga4f2/live/latest.txt 2>/dev/null || true)"
  mp3_src="${mp3_line} ${mp3_pane}"
  mp3_gen="$(printf '%s' "$mp3_src" | sed -n 's/.*gen=\([0-9]*\).*/\1/p' | tail -n 1)"
  mp3_acc="$(printf '%s' "$mp3_src" | sed -n 's/.*accepted=\([0-9]*\).*/\1/p' | tail -n 1)"
  mp3_pages="$(printf '%s' "$mp3_src" | sed -n 's/.*pages=\([0-9]*\).*/\1/p' | tail -n 1)"
  mp3_gprog="$(printf '%s' "$mp3_src" | sed -n 's/.*GPU_programs=\([0-9]*\).*/\1/p' | tail -n 1)"
  [ -n "$mp3_gen" ] || mp3_gen="—"
  [ -n "$mp3_acc" ] || mp3_acc="—"
  [ -n "$mp3_pages" ] || mp3_pages="—"
  [ -n "$mp3_gprog" ] || mp3_gprog="—"
  mp3_raw="$(json_esc "$(printf '%s' "$mp3_src" | cut -c1-180)")"

  # Hutter M2-PAR
  ht_line="$(cat /home/drakestapleton/work/hutter-rsi-live/latest.txt 2>/dev/null || true)"
  ht_round="$(kv_val "$ht_line" "round")"; [ -n "$ht_round" ] || ht_round="—"
  ht_acc="$(kv_val "$ht_line" "accepted")"; [ -n "$ht_acc" ] || ht_acc="—"
  ht_m10="$(kv_val "$ht_line" "m10_bytes")"; [ -n "$ht_m10" ] || ht_m10="—"
  ht_fit="$(kv_val "$ht_line" "fit_bytes")"; [ -n "$ht_fit" ] || ht_fit="—"
  ht_sep="$(kv_val "$ht_line" "sep_bytes")"; [ -n "$ht_sep" ] || ht_sep="—"
  ht_rph="$(kv_val "$ht_line" "rounds_per_hr")"; [ -n "$ht_rph" ] || ht_rph="—"
  ht_bursts="$(kv_val "$ht_line" "gpu_bursts")"; [ -n "$ht_bursts" ] || ht_bursts="—"
  ht_verdict="$(kv_val "$ht_line" "verdict")"; [ -n "$ht_verdict" ] || ht_verdict="—"

  # Hutter M3-LM
  m3_line="$(cat /home/drakestapleton/work/hutter-m3-lm-live/latest.txt 2>/dev/null || true)"
  m3_round="$(kv_val "$m3_line" "round")"; [ -n "$m3_round" ] || m3_round="—"
  m3_prom="$(kv_val "$m3_line" "promoted")"; [ -n "$m3_prom" ] || m3_prom="—"
  m3_steps="$(kv_val "$m3_line" "total_steps")"; [ -n "$m3_steps" ] || m3_steps="—"
  m3_bpb="$(kv_val "$m3_line" "best_bpb_micro")"; [ -n "$m3_bpb" ] || m3_bpb="—"
  m3_q4="$(kv_val "$m3_line" "best_q4_bytes")"; [ -n "$m3_q4" ] || m3_q4="—"
  m3_tot="$(kv_val "$m3_line" "best_total_bytes")"; [ -n "$m3_tot" ] || m3_tot="—"
  m3_verdict="$(kv_val "$m3_line" "verdict")"; [ -n "$m3_verdict" ] || m3_verdict="—"

  # Forge RLVR
  fg_dir="/home/drakestapleton/work/forge-rlvr-live"
  fg_line="$(cat "$fg_dir/latest.txt" 2>/dev/null || true)"
  fg_round="$(kv_val "$fg_line" "round")"; [ -n "$fg_round" ] || fg_round="—"
  fg_prom="$(kv_val "$fg_line" "promoted")"; [ -n "$fg_prom" ] || fg_prom="—"
  fg_pass="$(kv_val "$fg_line" "best_pass")"; [ -n "$fg_pass" ] || fg_pass="—"
  fg_comp="$(kv_val "$fg_line" "best_compile")"; [ -n "$fg_comp" ] || fg_comp="—"
  fg_bpb="$(kv_val "$fg_line" "best_bpb_micro")"; [ -n "$fg_bpb" ] || fg_bpb="—"
  fg_sp="$(kv_val "$fg_line" "sp_pool")"; [ -n "$fg_sp" ] || fg_sp="—"
  fg_verdict="$(kv_val "$fg_line" "verdict")"; [ -n "$fg_verdict" ] || fg_verdict="—"
  fg_dec_raw="$(tail -n 6 "$fg_dir/decisions.log" 2>/dev/null || true)"
  fg_cand_cnt=0
  if [ -d "$fg_dir/rounds" ]; then
    last_r="$(ls -1d "$fg_dir/rounds"/r* 2>/dev/null | sort -V | tail -n 1 || true)"
    if [ -n "$last_r" ] && [ -d "$last_r/cand_bench" ]; then
      fg_cand_cnt="$(ls "$last_r/cand_bench"/answer-* 2>/dev/null | wc -l | tr -d ' ')"
    fi
  fi

  # Optional Milestone 4 & 5 slots
  tl_line="$(cat /home/drakestapleton/work/tile-rsi-live/latest.txt 2>/dev/null || true)"
  cr_line="$(cat /home/drakestapleton/work/crucible-rsi-live/latest.txt 2>/dev/null || true)"

  # Build JSON arrays for board events and forge decisions
  board_json="["
  b_sep=""
  IFS_OLD="$IFS"
  IFS='
'
  for ln in $board_lines; do
    [ -n "$ln" ] || continue
    ts="$(printf '%s' "$ln" | awk '{print $2}')"
    ev="$(printf '%s' "$ln" | awk '{print $3}')"
    hld="$(kv_val "$ln" "holder")"
    job="$(kv_val "$ln" "lane_job")"
    xd="$(kv_val "$ln" "xid_delta")"
    [ -n "$hld" ] || hld="—"
    [ -n "$job" ] || job="—"
    [ -n "$xd" ] || xd="0"
    board_json="${board_json}${b_sep}{\"ts\":\"$(json_esc "$ts")\",\"event\":\"$(json_esc "$ev")\",\"holder\":\"$(json_esc "$hld")\",\"job\":\"$(json_esc "$job")\",\"xid_delta\":\"$(json_esc "$xd")\"}"
    b_sep=","
  done
  board_json="${board_json}]"

  fg_log_json="["
  f_sep=""
  for ln in $fg_dec_raw; do
    [ -n "$ln" ] || continue
    fg_log_json="${fg_log_json}${f_sep}\"$(json_esc "$ln")\""
    f_sep=","
  done
  fg_log_json="${fg_log_json}]"
  IFS="$IFS_OLD"

  active_cnt=0
  for flag in "$mp3_up" "$hutter_up" "$m3_up" "$forge_up" "$tile_up" "$crucible_up"; do
    [ "$flag" = "true" ] && active_cnt=$((active_cnt + 1))
  done

  cat > "$OUT.tmp" <<EOF
{
  "updated_utc": "$now_utc",
  "active_loops": $active_cnt,
  "total_slots": 6,
  "host": {
    "gpu_temp_c": "$(json_esc "$gpu_temp")",
    "gpu_util_pct": "$(json_esc "$gpu_util")",
    "gpu_clock_mhz": "$(json_esc "$gpu_clk")",
    "gpu_power_w": "$(json_esc "$gpu_pwr")",
    "router_http": "$(json_esc "$router_http")",
    "disk_free_gb": "$(json_esc "$disk_free")",
    "load_1m": "$(json_esc "$load_avg")",
    "lease_state": "$(json_esc "$lease_state")",
    "lease_holder": "$(json_esc "$lease_holder")",
    "lease_xid_delta": "$(json_esc "$lease_xid")"
  },
  "loops": {
    "mp3": {
      "running": $mp3_up,
      "cores": "9-10 (audit)",
      "gen": "$(json_esc "$mp3_gen")",
      "accepted": "$(json_esc "$mp3_acc")",
      "pages": "$(json_esc "$mp3_pages")",
      "gpu_programs": "$(json_esc "$mp3_gprog")",
      "snippet": "$mp3_raw"
    },
    "hutter": {
      "running": $hutter_up,
      "cores": "0-5 (6 workers)",
      "round": "$(json_esc "$ht_round")",
      "accepted": "$(json_esc "$ht_acc")",
      "m10_bytes": "$(json_esc "$ht_m10")",
      "fit_bytes": "$(json_esc "$ht_fit")",
      "sep_bytes": "$(json_esc "$ht_sep")",
      "rounds_per_hr": "$(json_esc "$ht_rph")",
      "gpu_bursts": "$(json_esc "$ht_bursts")",
      "verdict": "$(json_esc "$ht_verdict")"
    },
    "m3_lm": {
      "running": $m3_up,
      "cores": "6-7 + GB10",
      "round": "$(json_esc "$m3_round")",
      "promoted": "$(json_esc "$m3_prom")",
      "total_steps": "$(json_esc "$m3_steps")",
      "best_bpb_micro": "$(json_esc "$m3_bpb")",
      "best_q4_bytes": "$(json_esc "$m3_q4")",
      "best_total_bytes": "$(json_esc "$m3_tot")",
      "verdict": "$(json_esc "$m3_verdict")"
    },
    "forge": {
      "running": $forge_up,
      "cores": "8-11 + GB10",
      "round": "$(json_esc "$fg_round")",
      "promoted": "$(json_esc "$fg_prom")",
      "best_pass": "$(json_esc "$fg_pass")",
      "best_compile": "$(json_esc "$fg_comp")",
      "best_bpb_micro": "$(json_esc "$fg_bpb")",
      "sp_pool": "$(json_esc "$fg_sp")",
      "cand_bench_done": $fg_cand_cnt,
      "verdict": "$(json_esc "$fg_verdict")",
      "decisions": $fg_log_json
    },
    "tile": {
      "running": $tile_up,
      "cores": "12-13 + GB10",
      "latest": "$(json_esc "$tl_line")"
    },
    "crucible": {
      "running": $crucible_up,
      "cores": "16-17 (CPU only)",
      "latest": "$(json_esc "$cr_line")"
    }
  },
  "board": $board_json
}
EOF
  mv -f "$OUT.tmp" "$OUT"
}

if [ "$ONCE" = "--once" ]; then
  collect_once
  exit 0
fi

while :; do
  collect_once || true
  sleep "$INTERVAL"
done
