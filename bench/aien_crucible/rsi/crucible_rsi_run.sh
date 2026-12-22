#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Continuous CPU-Only AIEN Crucible & NG E-Graph Superoptimizer Loop on DGX Spark.
# Pinned to Grace cores 16-17, ZERO GPU usage. NEVER auto-commits to seed/omc/omc.om.
# Controls: touch $WORK/PAUSE to pause; touch $WORK/STOP to stop cleanly.
set -eu

WORK="${CRUCIBLE_RSI_WORK:-/home/drakestapleton/work/crucible-rsi-live}"
REPO="${OMEGA_REPO:-/home/drakestapleton/omega-mv}"
EVAL="${CRUCIBLE_EVAL_BIN:-$WORK/bin/crucible_rsi_eval}"
EGRAPH="${EGRAPH_TUNE_BIN:-$WORK/bin/egraph_tune}"
CRUC_BIN="${CRUC_BIN:-$WORK/bin/crucible_262144}"
OMC="$REPO/seed/out/omc"
GOLDEN="$REPO/bench/aien_crucible/expect/262144.txt"
GATE_SH="$REPO/bench/aien_crucible/gate_crucible.sh"
CPU_SET="${CPU_SET:-16-17}"
SLEEP_S="${SLEEP_S:-30}"
MAX_ROUNDS="${MAX_ROUNDS:-0}"

mkdir -p "$WORK/bin" "$WORK/proposals" "$WORK/tmp"
cd "$WORK"

for req in "$EVAL" "$OMC" "$GOLDEN" "$GATE_SH" "$REPO/bench/aien_crucible/omega/crucible.om"; do
  [ -e "$req" ] || { echo "missing required input: $req" >&2; exit 2; }
done

run_cpu() {
  if command -v taskset >/dev/null 2>&1 && [ -n "$CPU_SET" ]; then
    taskset -c "$CPU_SET" nice -n 10 "$@"
  else
    nice -n 10 "$@"
  fi
}

time_us() {
  t0="$(date +%s%N)"
  run_cpu "$CRUC_BIN" 262144 > "$WORK/tmp/got.txt"
  t1="$(date +%s%N)"
  printf '%s' $(( (t1 - t0) / 1000 ))
}

if [ ! -x "$CRUC_BIN" ]; then
  "$OMC" < "$REPO/bench/aien_crucible/omega/crucible.om" > "${CRUC_BIN}.tmp"
  chmod +x "${CRUC_BIN}.tmp"
  mv -f "${CRUC_BIN}.tmp" "$CRUC_BIN"
fi

if [ -f "$WORK/state.env" ]; then
  # shellcheck disable=SC1091
  . "$WORK/state.env"
else
  round=0
  admitted=0
  base_us=0
  best_eg_after=999999
  last_muts=0
fi

save_state() {
  cat > "$WORK/state.env.tmp" <<EOF
round=$round
admitted=$admitted
base_us=$base_us
best_eg_after=$best_eg_after
last_muts=$last_muts
EOF
  mv -f "$WORK/state.env.tmp" "$WORK/state.env"
}

if [ ! -f "$WORK/ledger.tsv" ]; then
  printf "round\tutc\tmutants_killed\tbase_us\tmed_us\tgain_bps\tegraph_after\tegraph_certs\tdecision\n" > "$WORK/ledger.tsv"
fi

write_status() {
  verdict="$1"
  note="$2"
  cat > "$WORK/latest.txt.tmp" <<EOF
CRUCIBLE_RSI round=$round admitted=$admitted base_us=$base_us best_eg_after=$best_eg_after mutants=$last_muts verdict=$verdict $note
EOF
  mv -f "$WORK/latest.txt.tmp" "$WORK/latest.txt"
}

write_status "INIT_READY" "cpu_set=$CPU_SET gpu=0"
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
  seed=$(( 2026122100 + round * 271 ))

  # 1. Full AIEN Crucible golden=3/3 + mutants=7/7 check
  gate_out="$(run_cpu sh "$GATE_SH" "$OMC" 2>&1)"
  muts="$(printf '%s\n' "$gate_out" | grep -c '^PASS mutant .* caught' || echo 0)"
  last_muts="$muts"

  # 2. 3-round 64 MiB timing + strict golden Merkle root + mutant gate
  t1="$(time_us)"
  t2="$(time_us)"
  t3="$(time_us)"
  ev_out="$(run_cpu "$EVAL" eval "$GOLDEN" "$WORK/tmp/got.txt" "$muts" "$base_us" "$t1" "$t2" "$t3")"
  med_us="$(printf '%s' "$ev_out" | sed -n 's/.* med_us=\([0-9]*\).*/\1/p')"
  gbps="$(printf '%s' "$ev_out" | sed -n 's/.* gain_bps=\([0-9]*\).*/\1/p')"
  dec="$(printf '%s' "$ev_out" | sed -n 's/.* decision=\([A-Z]*\).*/\1/p')"
  [ -n "$med_us" ] || med_us=0
  [ -n "$gbps" ] || gbps=0
  [ -n "$dec" ] || dec="KEEP"

  if [ "$base_us" -eq 0 ] && [ "$med_us" -gt 0 ]; then
    base_us="$med_us"
    dec="BASELINE"
  elif [ "$dec" = "ADMIT" ]; then
    admitted=$((admitted + 1))
    printf '%s\n%s\n' "$ev_out" "$gate_out" > "$WORK/proposals/crucible_round_${round}.txt"
    base_us="$med_us"
  fi

  # 3. NG E-Graph cost-model search (if built)
  eg_after=0
  eg_certs=0
  if [ -x "$EGRAPH" ]; then
    eg_out="$(run_cpu "$EGRAPH" "$seed" 2>/dev/null || true)"
    eg_after="$(printf '%s' "$eg_out" | sed -n 's/.* best_after=\([0-9]*\).*/\1/p')"
    eg_certs="$(printf '%s' "$eg_out" | sed -n 's/.* certs=\([0-9]*\).*/\1/p')"
    [ -n "$eg_after" ] || eg_after=0
    [ -n "$eg_certs" ] || eg_certs=0
    if [ "$eg_certs" -eq 4 ] && [ "$eg_after" -gt 0 ] && [ "$eg_after" -lt "$best_eg_after" ]; then
      best_eg_after="$eg_after"
      printf '%s\n' "$eg_out" > "$WORK/proposals/egraph_round_${round}.txt"
    fi
  fi

  utc="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n" \
    "$round" "$utc" "$muts" "$base_us" "$med_us" "$gbps" "$eg_after" "$eg_certs" "$dec" >> "$WORK/ledger.tsv"
  echo "$utc r=$round $dec mutants=$muts base_us=$base_us med_us=$med_us gain_bps=$gbps eg_after=$eg_after eg_certs=$eg_certs" >> "$WORK/decisions.log"
  write_status "$dec" "med_us=$med_us eg_after=$best_eg_after"
  save_state
  sleep "$SLEEP_S"
done
