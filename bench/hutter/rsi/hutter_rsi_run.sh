#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Pure-OM-2 Hutter Turing RSI live supervisor (mirrors tmux omega-mp3-rsi).
# Runs on DGX Spark in /home/drakestapleton/work/hutter-rsi-live/ (never touches omega-mp3-rsi).
# Controls: touch $WORK/PAUSE to pause between rounds; touch $WORK/STOP to exit cleanly.
set -eu

WORK="${HUTTER_RSI_WORK:-/home/drakestapleton/work/hutter-rsi-live}"
BIN_DIR="${HUTTER_RSI_BIN:-/tmp/hutter-m1}"
ENWIK9="${ENWIK9_PATH:-/tmp/hutter-semantic.4QA1opOG/enwik9}"
M10="${M10_PATH:-/tmp/hutter-semantic.4QA1opOG/m10}"
CODEC="${CODEC_BIN:-$BIN_DIR/m2_v5}"
EVAL="${EVAL_BIN:-$BIN_DIR/hutter_rsi_eval}"
GPU="${GPU_BIN:-$BIN_DIR/hutter_rsi_gpu}"
BOARD="${BOARD_MD:-$HOME/handoffs/BOARD.md}"
SLICE_SZ="${SLICE_SZ:-524288}"
GPU_INTERVAL="${GPU_INTERVAL:-120}"
MAX_ROUNDS="${MAX_ROUNDS:-0}"
MAX_M10_SEC="${MAX_M10_SEC:-60}"
MAX_RSS_KB="${MAX_RSS_KB:-4194304}"
PAR_WORKERS="${PAR_WORKERS:-6}"
CPU_SET="${CPU_SET:-0-5}"

run_pinned() {
  if command -v taskset >/dev/null 2>&1 && [ -n "$CPU_SET" ]; then
    taskset -c "$CPU_SET" nice -n 10 "$@"
  else
    nice -n 10 "$@"
  fi
}

CHIPS_SRC="${CHIPS_TSV:-/home/drakestapleton/work/mp3-wga4f2/final/seed/ng/target/chips.tsv}"
mkdir -p "$WORK/slices" "$WORK/traces" "$WORK/tmp" "$WORK/seed/ng/target"
[ -f "$WORK/seed/ng/target/chips.tsv" ] || [ ! -f "$CHIPS_SRC" ] || cp -f "$CHIPS_SRC" "$WORK/seed/ng/target/chips.tsv"
cd "$WORK"

[ -x "$CODEC" ] || { echo "missing codec: $CODEC" >&2; exit 2; }
[ -x "$EVAL" ]  || { echo "missing eval: $EVAL" >&2; exit 2; }
[ -f "$ENWIK9" ] || { echo "missing enwik9: $ENWIK9" >&2; exit 2; }
[ -f "$M10" ]    || { echo "missing m10: $M10" >&2; exit 2; }

# Fixed 3-way multi-offset split: 6 fit/later slices + 4 unseen separate slices
FIT_OFFSETS="0 150000000 300000000 450000000 600000000 750000000"
SEP_OFFSETS="50000000 350000000 650000000 950000000"

if [ ! -f "$WORK/slices/ready" ]; then
  for off in $FIT_OFFSETS; do
    dd if="$ENWIK9" of="$WORK/slices/fit_${off}.bin" bs=65536 skip=$((off / 65536)) count=$((SLICE_SZ / 65536)) status=none
  done
  for off in $SEP_OFFSETS; do
    dd if="$ENWIK9" of="$WORK/slices/sep_${off}.bin" bs=65536 skip=$((off / 65536)) count=$((SLICE_SZ / 65536)) status=none
  done
  date -u +"%Y-%m-%dT%H:%M:%SZ" > "$WORK/slices/ready"
fi

# Exact policy bit cost: 16 + 15*(nl-1) + 52*nl + 192
pol_bits() {
  nl="$(od -An -tu1 -j5 -N1 "$1" | tr -d ' \n')"
  [ -n "$nl" ] || nl=1
  echo $(( 16 + (nl - 1) * 15 + nl * 52 + 192 ))
}

pol_nleaves() {
  od -An -tu1 -j5 -N1 "$1" | tr -d ' \n'
}

dump_traces() {
  pol="$1"
  : > "$WORK/traces/fit.list"
  pids=""
  for off in $FIT_OFFSETS; do
    t="$WORK/traces/fit_${off}.tr"
    (
      run_pinned "$CODEC" t "$pol" "$t" < "$WORK/slices/fit_${off}.bin" > /dev/null 2> "$WORK/tmp/tr_${off}.et"
      echo $? > "$WORK/tmp/tr_${off}.rc"
    ) &
    pids="$pids $!"
    echo "$t" >> "$WORK/traces/fit.list"
  done
  for pid in $pids; do wait "$pid" || true; done
  for off in $FIT_OFFSETS; do
    rc="$(cat "$WORK/tmp/tr_${off}.rc" 2>/dev/null || echo 1)"
    [ "$rc" -eq 0 ] || return 1
  done
  return 0
}

measure_group_enc_only() {
  pol="$1"
  prefix="$2"
  offsets="$3"
  pids=""
  for off in $offsets; do
    in="$WORK/slices/${prefix}_${off}.bin"
    arc="$WORK/tmp/${prefix}_${off}.arc"
    rm -f "$WORK/tmp/${prefix}_${off}.rc" "$WORK/tmp/${prefix}_${off}.sz"
    (
      if run_pinned "$CODEC" e "$pol" < "$in" > "$arc" 2> "$WORK/tmp/${prefix}_${off}.et"; then
        stat -c %s "$arc" > "$WORK/tmp/${prefix}_${off}.sz"
        echo 0 > "$WORK/tmp/${prefix}_${off}.rc"
      else
        echo $? > "$WORK/tmp/${prefix}_${off}.rc"
      fi
    ) &
    pids="$pids $!"
  done
  for pid in $pids; do wait "$pid" || true; done
  tot=0
  csv=""
  for off in $offsets; do
    rc="$(cat "$WORK/tmp/${prefix}_${off}.rc" 2>/dev/null || echo 1)"
    if [ "$rc" -ne 0 ]; then
      echo "0 FAIL rc_enc_${off}_${rc}"
      return 1
    fi
    sz="$(cat "$WORK/tmp/${prefix}_${off}.sz" 2>/dev/null || echo 0)"
    tot=$((tot + sz))
    if [ -z "$csv" ]; then csv="$sz"; else csv="${csv},${sz}"; fi
  done
  echo "$tot $csv OK"
  return 0
}

verify_group_dec() {
  pol="$1"
  prefix="$2"
  offsets="$3"
  pids=""
  for off in $offsets; do
    in="$WORK/slices/${prefix}_${off}.bin"
    arc="$WORK/tmp/${prefix}_${off}.arc"
    dec="$WORK/tmp/${prefix}_${off}.dec"
    rm -f "$WORK/tmp/${prefix}_${off}.drc"
    (
      if run_pinned "$CODEC" d "$pol" < "$arc" > "$dec" 2> "$WORK/tmp/${prefix}_${off}.dt" && cmp -s "$in" "$dec"; then
        echo 0 > "$WORK/tmp/${prefix}_${off}.drc"
      else
        echo 1 > "$WORK/tmp/${prefix}_${off}.drc"
      fi
    ) &
    pids="$pids $!"
  done
  for pid in $pids; do wait "$pid" || true; done
  for off in $offsets; do
    rc="$(cat "$WORK/tmp/${prefix}_${off}.drc" 2>/dev/null || echo 1)"
    if [ "$rc" -ne 0 ]; then
      echo "FAIL_CMP_${off}"
      return 1
    fi
  done
  echo "OK"
  return 0
}

# Measure exact byte-verified archive size across a set of slices in parallel
# Outputs: total_bytes per_slice_csv fail_flag
measure_group() {
  pol="$1"
  prefix="$2"
  offsets="$3"
  res_e="$(measure_group_enc_only "$pol" "$prefix" "$offsets")" || { echo "$res_e"; return 1; }
  verify_group_dec "$pol" "$prefix" "$offsets" >/dev/null || { echo "0 FAIL cmp_${prefix}"; return 1; }
  echo "$res_e"
  return 0
}

measure_m10() {
  pol="$1"
  arc="$WORK/tmp/m10.arc"
  dec="$WORK/tmp/m10.dec"
  if ! /usr/bin/time -f "%e %M" nice -n 10 "$CODEC" e "$pol" < "$M10" > "$arc" 2> "$WORK/tmp/m10.et"; then
    echo "0 0 0 FAIL"
    return 1
  fi
  read -r enc_s rss_kb < "$WORK/tmp/m10.et"
  if ! /usr/bin/time -f "%e %M" nice -n 10 "$CODEC" d "$pol" < "$arc" > "$dec" 2> "$WORK/tmp/m10.dt"; then
    echo "0 0 0 FAIL"
    return 1
  fi
  if ! cmp -s "$M10" "$dec"; then
    echo "0 0 0 FAIL"
    return 1
  fi
  sz="$(stat -c %s "$arc")"
  echo "$sz $enc_s $rss_kb OK"
  return 0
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
  payload="{\"holder\":\"agy-hutter-rsi\",\"lane_job\":\"hutter-rsi\",\"board_ref\":\"gpu\",\"device_mask\":1,\"mode\":\"exclusive\",\"ttl_sec\":${ttl},\"pid\":$$,\"xid_delta\":${xid}}"
  if command -v atlas-vault >/dev/null 2>&1; then
    atlas-vault run CORTEX_TOKEN -- /usr/bin/curl -q --noproxy '*' --fail --silent --max-time 5 \
      --variable '%CORTEX_TOKEN' --expand-header 'Authorization: Bearer {{CORTEX_TOKEN}}' \
      -H 'Content-Type: application/json' --data "$payload" \
      "http://127.0.0.1:18080/api/realizer/lease/${action}"
  else
    return 1
  fi
}

run_gpu_burst() {
  seed="$1"
  out_csv="$WORK/tmp/gpu_weights.txt"
  [ -x "$GPU" ] || return 1
  board_is_free || return 1
  pairs="$WORK/tmp/pairs.bin"
  nice -n 10 "$EVAL" pairs "$WORK/champion.pol" "$WORK/traces/fit.list" "$pairs" "$seed" || return 1
  # Sanctioned cooperative GB10 claim: spark-window chip lock + atlas-vault realizer lease
  wid=""
  if command -v spark-window >/dev/null 2>&1; then
    wid="$(spark-window open hutter-rsi --lease 3 --gb10 exclusive --quiet none 2>/dev/null | tail -n 1 || true)"
    [ -n "$wid" ] || return 1
  fi
  if ! claim_out="$(realizer_lease claim 180 0 2>/dev/null)"; then
    [ -z "$wid" ] || spark-window close "$wid" >/dev/null 2>&1 || true
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") GPU_BURST ok=0 reason=lease_claim_denied" >> "$WORK/decisions.log"
    return 1
  fi
  gpu_out=""
  gpu_rc=0
  gpu_out="$(timeout --kill-after=10s 90s "$GPU" D "$pairs" "$seed" 2> "$WORK/tmp/gpu.err")" || gpu_rc=$?
  realizer_lease release 0 0 >/dev/null 2>&1 || true
  [ -z "$wid" ] || spark-window close "$wid" >/dev/null 2>&1 || true
  # Non-blocking health check on shared router / GPU serving endpoint
  curl -sf --max-time 3 http://127.0.0.1:18090/health >/dev/null 2>&1 || true
  if [ "$gpu_rc" -ne 0 ]; then
    echo "GPU_FAIL rc=$gpu_rc err=$(tr '\n' ' ' < "$WORK/tmp/gpu.err")" >> "$WORK/decisions.log"
    return 1
  fi
  case "$gpu_out" in
    *"RP_CHECK=PASS"*)
      w="$(printf '%s' "$gpu_out" | sed -n 's/.*WEIGHTS=\([^ ]*\).*/\1/p')"
      [ -n "$w" ] || return 1
      echo "$w" > "$out_csv"
      gpu_programs=$((gpu_programs + 256))
      gpu_bursts=$((gpu_bursts + 1))
      echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") GPU_BURST ok=1 $gpu_out" >> "$WORK/decisions.log"
      return 0
      ;;
    *)
      echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") GPU_BURST ok=0 $gpu_out" >> "$WORK/decisions.log"
      return 1
      ;;
  esac
}

# Initialize champion & baseline
round=0
accepted=0
cpu_programs=0
gpu_programs=0
gpu_bursts=0
full_checks=0
last_gpu_ts=0
start_ts="$(date -u +%s)"
last_fit_s=0
last_round_s=0

if [ ! -f "$WORK/champion.pol" ]; then
  "$EVAL" default "$WORK/champion.pol"
fi
cp -f "$WORK/champion.pol" "$WORK/baseline.pol"

echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") INIT computing baseline traces & full-codec sizes" >> "$WORK/decisions.log"
dump_traces "$WORK/champion.pol"
read -r fit_best fit_csv fit_ok <<EOF
$(measure_group "$WORK/champion.pol" fit "$FIT_OFFSETS")
EOF
read -r sep_best sep_csv sep_ok <<EOF
$(measure_group "$WORK/champion.pol" sep "$SEP_OFFSETS")
EOF
read -r m10_best m10_enc m10_rss m10_ok <<EOF
$(measure_m10 "$WORK/champion.pol")
EOF
fit_base="$fit_best"
sep_base="$sep_best"
m10_base="$m10_best"
champ_pbits="$(pol_bits "$WORK/champion.pol")"
champ_nl="$(pol_nleaves "$WORK/champion.pol")"

cat > "$WORK/checks.txt" <<EOF
baseline_fit_bytes=$fit_base
baseline_sep_bytes=$sep_base
baseline_m10_bytes=$m10_base
baseline_m10_enc_s=$m10_enc
baseline_m10_rss_kb=$m10_rss
baseline_fit_csv=$fit_csv
baseline_sep_csv=$sep_csv
fit_offsets=$FIT_OFFSETS
sep_offsets=$SEP_OFFSETS
status=$fit_ok/$sep_ok/$m10_ok
EOF

write_status() {
  diag_line="$1"
  verdict="$2"
  now_s="$(date -u +%s)"
  up_s=$((now_s - start_ts))
  [ "$up_s" -gt 0 ] || up_s=1
  c_per_min=$(( (full_checks * 60) / up_s ))
  r_per_hr=$(( (round * 3600) / up_s ))
  cat > "$WORK/latest.txt.tmp" <<EOF
HRSI round=$round accepted=$accepted leaves=$champ_nl pol_bits=$champ_pbits fit_bytes=$fit_best base_fit=$fit_base sep_bytes=$sep_best base_sep=$sep_base m10_bytes=$m10_best base_m10=$m10_base m10_enc_s=$m10_enc m10_rss_kb=$m10_rss par_workers=$PAR_WORKERS cpu_set=$CPU_SET fit_screen_s=$last_fit_s round_s=$last_round_s checks_per_min=$c_per_min rounds_per_hr=$r_per_hr cpu_programs=$cpu_programs gpu_programs=$gpu_programs gpu_bursts=$gpu_bursts full_checks=$full_checks verdict=$verdict $diag_line
EOF
  mv -f "$WORK/latest.txt.tmp" "$WORK/latest.txt"
  cat > "$WORK/feedback.txt.tmp" <<EOF
Hutter Turing RSI Live Status ($(date -u +"%Y-%m-%dT%H:%M:%SZ"))
Round: $round | Accepted promotions: $accepted | Policy: ${champ_nl} leaves (${champ_pbits} MDL bits) | Parallel: ${PAR_WORKERS}x (cpus ${CPU_SET})
Fit/later (6x512KB): ${fit_best} B (baseline ${fit_base} B, delta $((fit_best - fit_base)) B)
Unseen sep (4x512KB): ${sep_best} B (baseline ${sep_base} B, delta $((sep_best - sep_base)) B)
m10 (10MB): ${m10_best} B (baseline ${m10_base} B, delta $((m10_best - m10_base)) B) | enc=${m10_enc}s | rss=${m10_rss}KB
Throughput: fit_screen=${last_fit_s}s | round=${last_round_s}s | ${c_per_min} checks/min | ${r_per_hr} rounds/hr
Search: CPU_programs=${cpu_programs} | GPU_programs=${gpu_programs} (${gpu_bursts} GB10 bursts) | full_checks=${full_checks}
Latest verdict: $verdict
Diagnosis: $diag_line
EOF
  mv -f "$WORK/feedback.txt.tmp" "$WORK/feedback.txt"
}

try_admit() {
  cand="$1"
  tag="$2"
  full_checks=$((full_checks + 1))
  c_pbits="$(pol_bits "$cand")"
  c_nl="$(pol_nleaves "$cand")"
  # Fast 6-way parallel encode-only screening on 6 fit/later slices;
  # full decode + cmp runs on EVERY candidate that passes the size filter.
  ft0="$(date -u +%s)"
  if ! res_f="$(measure_group_enc_only "$cand" fit "$FIT_OFFSETS")"; then
    last_fit_s=$(( $(date -u +%s) - ft0 ))
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round tag=$tag REJECT fit_err" >> "$WORK/decisions.log"
    return 1
  fi
  last_fit_s=$(( $(date -u +%s) - ft0 ))
  read -r c_fit c_fit_csv c_fok <<EOF
$res_f
EOF
  # Net MDL comparison on fit/later (byte-rounded policy cost delta)
  p_delta_b=$(( (c_pbits - champ_pbits) / 8 ))
  if [ $((c_fit + p_delta_b)) -ge "$fit_best" ]; then
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round tag=$tag REJECT fit_bytes=$c_fit best=$fit_best pdeltaB=$p_delta_b" >> "$WORK/decisions.log"
    return 1
  fi
  # Check per-slice regression <= 128 B
  idx=1
  for off in $FIT_OFFSETS; do
    old_s="$(printf '%s' "$fit_csv" | cut -d, -f"$idx")"
    new_s="$(printf '%s' "$c_fit_csv" | cut -d, -f"$idx")"
    if [ $((new_s - old_s)) -gt 128 ]; then
      echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round tag=$tag REJECT slice_reg_${off} delta=$((new_s - old_s))" >> "$WORK/decisions.log"
      return 1
    fi
    idx=$((idx + 1))
  done
  # Verify 100% byte-exact round-trip on all 6 fit/later slices before testing unseen sep
  v_fit="$(verify_group_dec "$cand" fit "$FIT_OFFSETS")" || {
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round tag=$tag REJECT fit_rt=$v_fit" >> "$WORK/decisions.log"
    return 1
  }
  # Gate on 4 unseen separate slices
  if ! res_s="$(measure_group "$cand" sep "$SEP_OFFSETS")"; then
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round tag=$tag REJECT sep_err" >> "$WORK/decisions.log"
    return 1
  fi
  read -r c_sep c_sep_csv c_sok <<EOF
$res_s
EOF
  if [ $((c_sep + p_delta_b)) -ge "$sep_best" ]; then
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round tag=$tag REJECT sep_bytes=$c_sep best=$sep_best" >> "$WORK/decisions.log"
    return 1
  fi
  # Final gate on m10: exact cmp + <= 45s + <= 4 GB RSS + strict win
  if ! res_m="$(measure_m10 "$cand")"; then
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round tag=$tag REJECT m10_err" >> "$WORK/decisions.log"
    return 1
  fi
  read -r c_m10 c_enc c_rss c_mok <<EOF
$res_m
EOF
  enc_int="${c_enc%.*}"
  if [ "$c_m10" -ge "$m10_best" ] || [ "$enc_int" -ge "$MAX_M10_SEC" ] || [ "$c_rss" -gt "$MAX_RSS_KB" ]; then
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round tag=$tag REJECT m10_bytes=$c_m10 best=$m10_best enc=${c_enc}s rss=${c_rss}KB" >> "$WORK/decisions.log"
    return 1
  fi
  cp -f "$cand" "$WORK/champion.pol.tmp"
  mv -f "$WORK/champion.pol.tmp" "$WORK/champion.pol"
  fit_best="$c_fit"; fit_csv="$c_fit_csv"
  sep_best="$c_sep"; sep_csv="$c_sep_csv"
  m10_best="$c_m10"; m10_enc="$c_enc"; m10_rss="$c_rss"
  champ_pbits="$c_pbits"; champ_nl="$c_nl"
  accepted=$((accepted + 1))
  dump_traces "$WORK/champion.pol"
  echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round tag=$tag PROMOTE nl=$champ_nl pbits=$champ_pbits fit=$fit_best sep=$sep_best m10=$m10_best enc=${m10_enc}s rss=${m10_rss}KB" >> "$WORK/decisions.log"
  return 0
}

write_status "INIT" "BASELINE_READY"

while :; do
  if [ -f "$WORK/STOP" ]; then
    write_status "STOP_FILE" "STOPPED"
    exit 0
  fi
  if [ -f "$WORK/PAUSE" ]; then
    sleep 5
    continue
  fi
  if [ "$MAX_ROUNDS" -gt 0 ] && [ "$round" -ge "$MAX_ROUNDS" ]; then
    write_status "MAX_ROUNDS" "DONE"
    exit 0
  fi
  round=$((round + 1))
  rt0="$(date -u +%s)"
  seed=$(( round * 2654435761 + rt0 ))
  diag="$(nice -n 10 "$EVAL" diag "$WORK/champion.pol" "$WORK/traces/fit.list")"
  verdict="NO_CHANGE"

  # 1. Inner trace-replay search (256 candidates/round)
  step_out="$(nice -n 10 "$EVAL" step "$WORK/champion.pol" "$WORK/traces/fit.list" "$WORK/tmp/cand_inner.pol" "$seed" "$round")"
  cpu_programs=$((cpu_programs + 256))
  case "$step_out" in
    *"KEEP=1"*)
      if try_admit "$WORK/tmp/cand_inner.pol" "inner"; then
        verdict="PROMOTED_INNER"
      else
        verdict="REJECTED_INNER"
      fi
      ;;
  esac

  # 2. Outer online-dynamics mutation (ctx/fsm/match/lr/decay/gsc)
  if [ $((round % 2)) -eq 0 ] || [ "$verdict" = "NO_CHANGE" ]; then
    nice -n 10 "$EVAL" outer "$WORK/champion.pol" "$WORK/tmp/cand_outer.pol" "$((seed + 17))" "$round"
    if try_admit "$WORK/tmp/cand_outer.pol" "outer"; then
      verdict="PROMOTED_OUTER"
    elif [ "$verdict" = "NO_CHANGE" ]; then
      verdict="REJECTED_OUTER"
    fi
  fi

  # 3. Cooperative GB10 SM121 burst every >= GPU_INTERVAL seconds when BOARD.md is free
  now_ts="$(date -u +%s)"
  if [ $((now_ts - last_gpu_ts)) -ge "$GPU_INTERVAL" ]; then
    last_gpu_ts="$now_ts"
    focus_leaf="$(printf '%s' "$diag" | sed -n 's/.*FOCUS_LEAF=\([0-9]*\).*/\1/p')"
    [ -n "$focus_leaf" ] || focus_leaf=0
    if run_gpu_burst "$((seed + 99))"; then
      wcsv="$(cat "$WORK/tmp/gpu_weights.txt")"
      "$EVAL" apply "$WORK/champion.pol" "$focus_leaf" "$wcsv" "$WORK/tmp/cand_gpu.pol"
      if try_admit "$WORK/tmp/cand_gpu.pol" "gb10"; then
        verdict="PROMOTED_GB10"
      fi
    fi
  fi

  last_round_s=$(( $(date -u +%s) - rt0 ))
  write_status "$diag" "$verdict"
done
