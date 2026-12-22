#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Pure-OM-2 Hutter Turing RSI live supervisor (mirrors tmux omega-mp3-rsi).
# M1 Turbo: 12-core dual-candidate parallel OMAC screening (slotA=0-5, slotB=6-11)
# + 30s multi-batch GB10 SM121 bursts (65,536 programs/burst, top-2 screened concurrently).
# Controls: touch $WORK/PAUSE to pause between rounds; touch $WORK/STOP to exit cleanly.
set -eu

WORK="${HUTTER_RSI_WORK:-/home/drakestapleton/work/hutter-rsi-live}"
BIN_DIR="${HUTTER_RSI_BIN:-/tmp/hutter-m1}"
ENWIK9="${ENWIK9_PATH:-/tmp/hutter-semantic.4QA1opOG/enwik9}"
M10="${M10_PATH:-/tmp/hutter-semantic.4QA1opOG/m10}"
CODEC="${CODEC_BIN:-$BIN_DIR/omac_rsi}"
EVAL="${EVAL_BIN:-$BIN_DIR/hutter_rsi_eval}"
GPU="${GPU_BIN:-$BIN_DIR/hutter_rsi_gpu}"
GPU_TRACE="${GPU_TRACE_BIN:-$BIN_DIR/hutter_trace_sm121}"
GPU_TRACE_WAVES="${GPU_TRACE_WAVES:-24}"
BOARD="${BOARD_MD:-$HOME/handoffs/BOARD.md}"
SLICE_SZ="${SLICE_SZ:-524288}"
GPU_INTERVAL="${GPU_INTERVAL:-30}"
MAX_ROUNDS="${MAX_ROUNDS:-0}"
MAX_M10_SEC="${MAX_M10_SEC:-140}"
MAX_RSS_KB="${MAX_RSS_KB:-4194304}"
PAR_WORKERS="${PAR_WORKERS:-6}"
PAR_CONCURRENT="${PAR_CONCURRENT:-2}"
CPU_SET="${CPU_SET:-0-11}"

if [ "$PAR_CONCURRENT" -eq 2 ] && [ "$CPU_SET" = "0-11" ]; then
  CPU_SET_A="0-5"
  CPU_SET_B="6-11"
else
  CPU_SET_A="$CPU_SET"
  CPU_SET_B="$CPU_SET"
fi

run_pinned_set() {
  cset="$1"
  shift
  if command -v taskset >/dev/null 2>&1 && [ -n "$cset" ]; then
    taskset -c "$cset" nice -n 10 "$@"
  else
    nice -n 10 "$@"
  fi
}

run_pinned() {
  run_pinned_set "$CPU_SET_A" "$@"
}

CHIPS_SRC="${CHIPS_TSV:-/home/drakestapleton/work/mp3-wga4f2/final/seed/ng/target/chips.tsv}"
mkdir -p "$WORK/slices" "$WORK/traces" "$WORK/tmp" "$WORK/tmp/slotA" "$WORK/tmp/slotB" "$WORK/seed/ng/target"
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
  slot_dir="${4:-$WORK/tmp/slotA}"
  slot_cpus="${5:-$CPU_SET_A}"
  mkdir -p "$slot_dir"
  pids=""
  for off in $offsets; do
    in="$WORK/slices/${prefix}_${off}.bin"
    arc="$slot_dir/${prefix}_${off}.arc"
    rm -f "$slot_dir/${prefix}_${off}.rc" "$slot_dir/${prefix}_${off}.sz"
    (
      if run_pinned_set "$slot_cpus" "$CODEC" e "$pol" < "$in" > "$arc" 2> "$slot_dir/${prefix}_${off}.et"; then
        stat -c %s "$arc" > "$slot_dir/${prefix}_${off}.sz"
        echo 0 > "$slot_dir/${prefix}_${off}.rc"
      else
        echo $? > "$slot_dir/${prefix}_${off}.rc"
      fi
    ) &
    pids="$pids $!"
  done
  for pid in $pids; do wait "$pid" || true; done
  tot=0
  csv=""
  for off in $offsets; do
    rc="$(cat "$slot_dir/${prefix}_${off}.rc" 2>/dev/null || echo 1)"
    if [ "$rc" -ne 0 ]; then
      echo "0 FAIL rc_enc_${off}_${rc}"
      return 1
    fi
    sz="$(cat "$slot_dir/${prefix}_${off}.sz" 2>/dev/null || echo 0)"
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
  slot_dir="${4:-$WORK/tmp/slotA}"
  slot_cpus="${5:-$CPU_SET_A}"
  pids=""
  for off in $offsets; do
    in="$WORK/slices/${prefix}_${off}.bin"
    arc="$slot_dir/${prefix}_${off}.arc"
    dec="$slot_dir/${prefix}_${off}.dec"
    rm -f "$slot_dir/${prefix}_${off}.drc"
    (
      if run_pinned_set "$slot_cpus" "$CODEC" d "$pol" < "$arc" > "$dec" 2> "$slot_dir/${prefix}_${off}.dt" && cmp -s "$in" "$dec"; then
        echo 0 > "$slot_dir/${prefix}_${off}.drc"
      else
        echo 1 > "$slot_dir/${prefix}_${off}.drc"
      fi
    ) &
    pids="$pids $!"
  done
  for pid in $pids; do wait "$pid" || true; done
  for off in $offsets; do
    rc="$(cat "$slot_dir/${prefix}_${off}.drc" 2>/dev/null || echo 1)"
    if [ "$rc" -ne 0 ]; then
      echo "FAIL_CMP_${off}"
      return 1
    fi
  done
  echo "OK"
  return 0
}

measure_group() {
  pol="$1"
  prefix="$2"
  offsets="$3"
  slot_dir="${4:-$WORK/tmp/slotA}"
  slot_cpus="${5:-$CPU_SET_A}"
  res_e="$(measure_group_enc_only "$pol" "$prefix" "$offsets" "$slot_dir" "$slot_cpus")" || { echo "$res_e"; return 1; }
  verify_group_dec "$pol" "$prefix" "$offsets" "$slot_dir" "$slot_cpus" >/dev/null || { echo "0 FAIL cmp_${prefix}"; return 1; }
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
  out_w0="$WORK/tmp/gpu_weights.txt"
  out_w1="$WORK/tmp/gpu_weights1.txt"
  out_gt0="$WORK/tmp/cand_gt0.pol"
  out_gt1="$WORK/tmp/cand_gt1.pol"
  rm -f "$out_gt0" "$out_gt1"
  rm -f "$out_w0" "$out_w1"
  [ -x "$GPU" ] || [ -x "$GPU_TRACE" ] || return 1
  board_is_free || return 1
  pairs="$WORK/tmp/pairs.bin"
  nice -n 10 "$EVAL" pairs "$WORK/champion.pol" "$WORK/traces/fit.list" "$pairs" "$seed" || return 1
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
  if [ -x "$GPU" ]; then
    gpu_out="$(timeout --kill-after=10s 90s "$GPU" D "$pairs" "$seed" 2> "$WORK/tmp/gpu.err")" || gpu_rc=$?
  else
    gpu_rc=127
  fi
  gt_out=""
  gt_rc=0
  if [ -x "$GPU_TRACE" ]; then
    gt_out="$(timeout --kill-after=5s 20s "$GPU_TRACE" D "$WORK/champion.pol" "$WORK/traces/fit.list" "$out_gt0" "$out_gt1" "$((seed + 131))" "$GPU_TRACE_WAVES" 2> "$WORK/tmp/gpu_trace.err")" || gt_rc=$?
  else
    gt_rc=127
  fi
  realizer_lease release 0 0 >/dev/null 2>&1 || true
  [ -z "$wid" ] || spark-window close "$wid" >/dev/null 2>&1 || true
  curl -sf --max-time 3 http://127.0.0.1:18090/health >/dev/null 2>&1 || true
  ok_any=1
  if [ "$gpu_rc" -ne 0 ]; then
    [ "$gpu_rc" -eq 127 ] || echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") GPU_FAIL rc=$gpu_rc err=$(tr '\n' ' ' < "$WORK/tmp/gpu.err")" >> "$WORK/decisions.log"
  else
    case "$gpu_out" in
      *"RP_CHECK=PASS"*)
        w0="$(printf '%s' "$gpu_out" | sed -n 's/.*WEIGHTS=\([^ ]*\).*/\1/p')"
        w1="$(printf '%s' "$gpu_out" | sed -n 's/.*WEIGHTS1=\([^ ]*\).*/\1/p')"
        gp="$(printf '%s' "$gpu_out" | sed -n 's/.*GPU_PROGRAMS=\([0-9]*\).*/\1/p')"
        if [ -n "$w0" ]; then
          [ -n "$gp" ] || gp=256
          echo "$w0" > "$out_w0"
          [ -n "$w1" ] && echo "$w1" > "$out_w1"
          gpu_programs=$((gpu_programs + gp))
          gpu_bursts=$((gpu_bursts + 1))
          echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") GPU_BURST ok=1 $gpu_out" >> "$WORK/decisions.log"
          ok_any=0
        fi
        ;;
      *)
        echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") GPU_BURST ok=0 $gpu_out" >> "$WORK/decisions.log"
        ;;
    esac
  fi
  if [ "$gt_rc" -ne 0 ]; then
    [ "$gt_rc" -eq 127 ] || echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") GPU_TRACE_BURST ok=0 rc=$gt_rc err=$(tr '\n' ' ' < "$WORK/tmp/gpu_trace.err")" >> "$WORK/decisions.log"
  else
    case "$gt_out" in
      *"HT_SM121_PASS"*"parity=EXACT"*)
        tp="$(printf '%s' "$gt_out" | sed -n 's/.*policies=\([0-9]*\).*/\1/p')"
        [ -n "$tp" ] || tp=0
        gpu_programs=$((gpu_programs + tp))
        [ "$ok_any" -eq 0 ] || gpu_bursts=$((gpu_bursts + 1))
        echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") GPU_TRACE_BURST ok=1 $gt_out" >> "$WORK/decisions.log"
        ok_any=0
        ;;
      *)
        echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") GPU_TRACE_BURST ok=0 $gt_out" >> "$WORK/decisions.log"
        ;;
    esac
  fi
  return "$ok_any"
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

echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") INIT computing baseline traces & full-codec sizes (codec=$CODEC concurrent=$PAR_CONCURRENT cpus=$CPU_SET gpu_interval=${GPU_INTERVAL}s)" >> "$WORK/decisions.log"
dump_traces "$WORK/champion.pol"
read -r fit_best fit_csv fit_ok <<EOF
$(measure_group "$WORK/champion.pol" fit "$FIT_OFFSETS" "$WORK/tmp/slotA" "$CPU_SET_A")
EOF
read -r sep_best sep_csv sep_ok <<EOF
$(measure_group "$WORK/champion.pol" sep "$SEP_OFFSETS" "$WORK/tmp/slotA" "$CPU_SET_A")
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
HRSI round=$round accepted=$accepted leaves=$champ_nl pol_bits=$champ_pbits fit_bytes=$fit_best base_fit=$fit_base sep_bytes=$sep_best base_sep=$sep_base m10_bytes=$m10_best base_m10=$m10_base m10_enc_s=$m10_enc m10_rss_kb=$m10_rss par_workers=$PAR_WORKERS par_concurrent=$PAR_CONCURRENT cpu_set=$CPU_SET fit_screen_s=$last_fit_s round_s=$last_round_s checks_per_min=$c_per_min rounds_per_hr=$r_per_hr cpu_programs=$cpu_programs gpu_programs=$gpu_programs gpu_bursts=$gpu_bursts full_checks=$full_checks verdict=$verdict $diag_line
EOF
  mv -f "$WORK/latest.txt.tmp" "$WORK/latest.txt"
  cat > "$WORK/feedback.txt.tmp" <<EOF
Hutter Turing RSI Live Status ($(date -u +"%Y-%m-%dT%H:%M:%SZ"))
Round: $round | Accepted promotions: $accepted | Policy: ${champ_nl} leaves (${champ_pbits} MDL bits) | Parallel: ${PAR_CONCURRENT}x${PAR_WORKERS} (cpus ${CPU_SET})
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

finish_admit() {
  cand="$1"
  tag="$2"
  slot_dir="$3"
  slot_cpus="$4"
  c_fit="$5"
  c_fit_csv="$6"
  c_pbits="$(pol_bits "$cand")"
  c_nl="$(pol_nleaves "$cand")"
  p_delta_b=$(( (c_pbits - champ_pbits) / 8 ))
  if [ $((c_fit + p_delta_b)) -ge "$fit_best" ]; then
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round tag=$tag REJECT fit_bytes=$c_fit best=$fit_best pdeltaB=$p_delta_b" >> "$WORK/decisions.log"
    return 1
  fi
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
  v_fit="$(verify_group_dec "$cand" fit "$FIT_OFFSETS" "$slot_dir" "$slot_cpus")" || {
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round tag=$tag REJECT fit_rt=$v_fit" >> "$WORK/decisions.log"
    return 1
  }
  if ! res_s="$(measure_group "$cand" sep "$SEP_OFFSETS" "$slot_dir" "$slot_cpus")"; then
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

try_admit() {
  cand="$1"
  tag="$2"
  full_checks=$((full_checks + 1))
  ft0="$(date -u +%s)"
  if ! res_f="$(measure_group_enc_only "$cand" fit "$FIT_OFFSETS" "$WORK/tmp/slotA" "$CPU_SET_A")"; then
    last_fit_s=$(( $(date -u +%s) - ft0 ))
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round tag=$tag REJECT fit_err" >> "$WORK/decisions.log"
    return 1
  fi
  last_fit_s=$(( $(date -u +%s) - ft0 ))
  read -r c_fit c_fit_csv c_fok <<EOF
$res_f
EOF
  finish_admit "$cand" "$tag" "$WORK/tmp/slotA" "$CPU_SET_A" "$c_fit" "$c_fit_csv"
}

PAIR_WIN_TAG=""
try_admit_pair() {
  candA="$1"; tagA="$2"; candB="$3"; tagB="$4"
  PAIR_WIN_TAG=""
  if [ "$PAR_CONCURRENT" -lt 2 ]; then
    if try_admit "$candA" "$tagA"; then PAIR_WIN_TAG="$tagA"; return 0; fi
    if try_admit "$candB" "$tagB"; then PAIR_WIN_TAG="$tagB"; return 0; fi
    return 1
  fi
  full_checks=$((full_checks + 2))
  ft0="$(date -u +%s)"
  rm -f "$WORK/tmp/slotA.res" "$WORK/tmp/slotB.res" "$WORK/tmp/slotA.rc" "$WORK/tmp/slotB.rc"
  (
    if measure_group_enc_only "$candA" fit "$FIT_OFFSETS" "$WORK/tmp/slotA" "$CPU_SET_A" > "$WORK/tmp/slotA.res"; then
      echo 0 > "$WORK/tmp/slotA.rc"
    else
      echo 1 > "$WORK/tmp/slotA.rc"
    fi
  ) &
  pa=$!
  (
    if measure_group_enc_only "$candB" fit "$FIT_OFFSETS" "$WORK/tmp/slotB" "$CPU_SET_B" > "$WORK/tmp/slotB.res"; then
      echo 0 > "$WORK/tmp/slotB.rc"
    else
      echo 1 > "$WORK/tmp/slotB.rc"
    fi
  ) &
  pb=$!
  wait "$pa" || true
  wait "$pb" || true
  last_fit_s=$(( $(date -u +%s) - ft0 ))
  rcA="$(cat "$WORK/tmp/slotA.rc" 2>/dev/null || echo 1)"
  rcB="$(cat "$WORK/tmp/slotB.rc" 2>/dev/null || echo 1)"
  fitA=999999999; csvA=""
  fitB=999999999; csvB=""
  if [ "$rcA" -eq 0 ]; then
    read -r fitA csvA _ < "$WORK/tmp/slotA.res"
  else
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round tag=$tagA REJECT fit_err" >> "$WORK/decisions.log"
  fi
  if [ "$rcB" -eq 0 ]; then
    read -r fitB csvB _ < "$WORK/tmp/slotB.res"
  else
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round tag=$tagB REJECT fit_err" >> "$WORK/decisions.log"
  fi
  if [ "$fitA" -le "$fitB" ]; then
    [ "$rcA" -eq 0 ] && if finish_admit "$candA" "$tagA" "$WORK/tmp/slotA" "$CPU_SET_A" "$fitA" "$csvA"; then PAIR_WIN_TAG="$tagA"; return 0; fi
    [ "$rcB" -eq 0 ] && if finish_admit "$candB" "$tagB" "$WORK/tmp/slotB" "$CPU_SET_B" "$fitB" "$csvB"; then PAIR_WIN_TAG="$tagB"; return 0; fi
  else
    [ "$rcB" -eq 0 ] && if finish_admit "$candB" "$tagB" "$WORK/tmp/slotB" "$CPU_SET_B" "$fitB" "$csvB"; then PAIR_WIN_TAG="$tagB"; return 0; fi
    [ "$rcA" -eq 0 ] && if finish_admit "$candA" "$tagA" "$WORK/tmp/slotA" "$CPU_SET_A" "$fitA" "$csvA"; then PAIR_WIN_TAG="$tagA"; return 0; fi
  fi
  return 1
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

  step_out="$(nice -n 10 "$EVAL" step "$WORK/champion.pol" "$WORK/traces/fit.list" "$WORK/tmp/cand_inner.pol" "$seed" "$round")"
  cpu_programs=$((cpu_programs + 256))
  nice -n 10 "$EVAL" outer "$WORK/champion.pol" "$WORK/tmp/cand_outer.pol" "$((seed + 17))" "$round"
  case "$step_out" in
    *"KEEP=1"*)
      if try_admit_pair "$WORK/tmp/cand_inner.pol" "inner" "$WORK/tmp/cand_outer.pol" "outer"; then
        if [ "$PAIR_WIN_TAG" = "inner" ]; then
          verdict="PROMOTED_INNER"
        else
          verdict="PROMOTED_OUTER"
        fi
      else
        verdict="REJECTED_PAIR"
      fi
      ;;
    *)
      nice -n 10 "$EVAL" outer "$WORK/champion.pol" "$WORK/tmp/cand_outer2.pol" "$((seed + 53))" "$((round + 1))"
      if try_admit_pair "$WORK/tmp/cand_outer.pol" "outer" "$WORK/tmp/cand_outer2.pol" "outer2"; then
        verdict="PROMOTED_OUTER"
      else
        verdict="REJECTED_OUTER_PAIR"
      fi
      ;;
  esac

  now_ts="$(date -u +%s)"
  if [ $((now_ts - last_gpu_ts)) -ge "$GPU_INTERVAL" ]; then
    last_gpu_ts="$now_ts"
    focus_leaf="$(printf '%s' "$diag" | sed -n 's/.*FOCUS_LEAF=\([0-9]*\).*/\1/p')"
    [ -n "$focus_leaf" ] || focus_leaf=0
    if run_gpu_burst "$((seed + 99))"; then
      if [ -s "$WORK/tmp/gpu_weights.txt" ]; then
        w0="$(cat "$WORK/tmp/gpu_weights.txt")"
        "$EVAL" apply "$WORK/champion.pol" "$focus_leaf" "$w0" "$WORK/tmp/cand_gpu0.pol"
        if [ -s "$WORK/tmp/gpu_weights1.txt" ]; then
          w1="$(cat "$WORK/tmp/gpu_weights1.txt")"
          "$EVAL" apply "$WORK/champion.pol" "$focus_leaf" "$w1" "$WORK/tmp/cand_gpu1.pol"
          if try_admit_pair "$WORK/tmp/cand_gpu0.pol" "gb10_0" "$WORK/tmp/cand_gpu1.pol" "gb10_1"; then
            verdict="PROMOTED_GB10"
          fi
        else
          if try_admit "$WORK/tmp/cand_gpu0.pol" "gb10_0"; then
            verdict="PROMOTED_GB10"
          fi
        fi
      fi
      if [ -s "$WORK/tmp/cand_gt0.pol" ] && [ -s "$WORK/tmp/cand_gt1.pol" ]; then
        if try_admit_pair "$WORK/tmp/cand_gt0.pol" "gb10_tr0" "$WORK/tmp/cand_gt1.pol" "gb10_tr1"; then
          verdict="PROMOTED_GB10_TRACE"
        fi
      elif [ -s "$WORK/tmp/cand_gt0.pol" ]; then
        if try_admit "$WORK/tmp/cand_gt0.pol" "gb10_tr0"; then
          verdict="PROMOTED_GB10_TRACE"
        fi
      fi
    fi
  fi

  last_round_s=$(( $(date -u +%s) - rt0 ))
  write_status "$diag" "$verdict"
done
