#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Continuous Pure-Omega Forge RLVR Coding-Intelligence Self-Play Loop on DGX Spark.
# Pinned to CPU cores 8-11 with polite cooperative 5-minute GB10 spark-window bursts.
# Zero C, zero Python, zero CUDA in production code.
# Controls: touch $WORK/PAUSE to pause; touch $WORK/STOP to stop cleanly.
set -eu

WORK="${FORGE_RLVR_WORK:-/home/drakestapleton/work/forge-rlvr-live}"
GATE="${RLVR_GATE_BIN:-$WORK/bin/rlvr_gate}"
SEED_CHAMP="${SEED_CHAMP:-/home/drakestapleton/work/forge-gb10-overnight/rlvr/champ_22.9m_p26_c994.ck}"
SEED_SP="${SEED_SP:-/home/drakestapleton/work/forge-gb10-overnight/rlvr/data/selfplay_forge.om}"
FORGE="${FORGE_BIN:-/home/drakestapleton/work/forge-gb10-overnight/bin/forge_gb10_train}"
CAP="${FORGE_CAP:-/home/drakestapleton/work/forge-gb10-overnight/bin/forge_gb10_train.omsc01}"
MERGES="${MERGES_BIN:-/home/drakestapleton/work/forge-gb10-overnight/data/merges4096.bin}"
HELD_TOK="${HELD_TOK:-/home/drakestapleton/work/forge-gb10-overnight/data/held.tok}"
P2="${P2_DIR:-/home/drakestapleton/work/ollm-apu-phase2-20261124}"
CAMP="${CAMP_DIR:-/home/drakestapleton/work/ollm-helix-rlvr-20261121}"
REPO_TRAIN="${REPO_TRAIN:-/home/drakestapleton/work/forge-gb10-overnight/data/train.om}"
SP_ONE="${SP_ONE_SH:-/home/drakestapleton/work/forge-gb10-overnight/rlvr/sp_forge_one.sh}"
BOARD="${BOARD_MD:-$HOME/handoffs/BOARD.md}"

BENCH="$CAMP/bin/bench"
OLLM="$CAMP/bin/ollm"
OMC="$CAMP/bin/omc"
TASKS="$CAMP/data/tasks.om"
EXPECT="$CAMP/data/expect.txt"
PROMPTS="$CAMP/prompts"

CPU_SET="${CPU_SET:-8-11}"
PAR_WORKERS="${PAR_WORKERS:-4}"
STEPS="${STEPS:-450}"
WARMUP="${WARMUP:-30}"
WALL_CAP="${WALL_CAP:-240}"
BURST_COOLDOWN="${BURST_COOLDOWN:-300}"
MAX_SP_PROMPTS="${MAX_SP_PROMPTS:-36}"
MAX_ROUNDS="${MAX_ROUNDS:-0}"
MIN_FREE_GB="${MIN_FREE_GB:-50}"
SOUP_ENABLED="${SOUP_ENABLED:-1}"

mkdir -p "$WORK/bin" "$WORK/data" "$WORK/champions" "$WORK/rounds" "$WORK/tmp"
cd "$WORK"

for req in "$GATE" "$SEED_CHAMP" "$FORGE" "$CAP" "$MERGES" "$HELD_TOK" \
           "$P2/rlvr_broad" "$P2/rlvr_mix" "$P2/rlvr_sp_worker" "$P2/data/clean_legacy.om" \
           "$SP_ONE" "$BENCH" "$OLLM" "$OMC" "$TASKS" "$EXPECT" "$REPO_TRAIN"; do
  [ -e "$req" ] || { echo "missing required input: $req" >&2; exit 2; }
done

run_cpu() {
  if command -v taskset >/dev/null 2>&1 && [ -n "$CPU_SET" ]; then
    taskset -c "$CPU_SET" nice -n 10 "$@"
  else
    nice -n 10 "$@"
  fi
}

check_disk_gb() {
  df -BG / | awk 'NR==2 {gsub("G","",$4); print $4}'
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
  payload="{\"holder\":\"agy-forge-rlvr\",\"lane_job\":\"forge-rlvr\",\"board_ref\":\"gpu\",\"device_mask\":1,\"mode\":\"exclusive\",\"ttl_sec\":${ttl},\"pid\":$$,\"xid_delta\":${xid}}"
  if command -v atlas-vault >/dev/null 2>&1; then
    atlas-vault run CORTEX_TOKEN -- /usr/bin/curl -q --noproxy '*' --fail --silent --max-time 5 \
      --variable '%CORTEX_TOKEN' --expand-header 'Authorization: Bearer {{CORTEX_TOKEN}}' \
      -H 'Content-Type: application/json' --data "$payload" \
      "http://127.0.0.1:18080/api/realizer/lease/${action}"
  else
    return 1
  fi
}

# One-time non-destructive seed copy (never mutates original champ_22.9m_p26_c994.ck).
if [ ! -f "$WORK/champion.ck" ]; then
  cp -f "$SEED_CHAMP" "$WORK/champion.ck.tmp"
  mv -f "$WORK/champion.ck.tmp" "$WORK/champion.ck"
  echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") INIT seeded champion.ck from $SEED_CHAMP" >> "$WORK/decisions.log"
fi

if [ ! -f "$WORK/data/selfplay_verified.om" ] && [ -s "$SEED_SP" ]; then
  cp -f "$SEED_SP" "$WORK/data/selfplay_verified.om"
fi
touch "$WORK/data/selfplay_verified.om"

# Persistent state across restarts.
if [ -f "$WORK/state.env" ]; then
  # shellcheck disable=SC1091
  . "$WORK/state.env"
else
  round=0
  promoted=0
  best_pass=26
  best_compile=164
  best_bpb_micro=1071291
  last_burst_ts=0
fi

save_state() {
  cat > "$WORK/state.env.tmp" <<EOF
round=$round
promoted=$promoted
best_pass=$best_pass
best_compile=$best_compile
best_bpb_micro=$best_bpb_micro
last_burst_ts=$last_burst_ts
EOF
  mv -f "$WORK/state.env.tmp" "$WORK/state.env"
}

if [ ! -f "$WORK/ledger.tsv" ]; then
  printf "round\tutc_end\tlr_micro\trepo_pct\tsteps\tsp_kept\tsp_pool\ttrain_sec\tbpb_micro\tcand_pass\tcand_comp\tsoup_pass\tsoup_comp\tseen\tnan_skips\txid_delta\tdecision\tbest_pass\tbest_compile\tbest_bpb_micro\n" > "$WORK/ledger.tsv"
fi

write_status() {
  verdict="$1"
  note="$2"
  sp_tot="$(tr '\0' '\n' < "$WORK/data/selfplay_verified.om" 2>/dev/null | grep -c '^fn solve ' || echo 0)"
  cat > "$WORK/latest.txt.tmp" <<EOF
FORGE_RLVR round=$round promoted=$promoted best_pass=$best_pass best_compile=$best_compile best_bpb_micro=$best_bpb_micro sp_pool=$sp_tot verdict=$verdict $note
EOF
  mv -f "$WORK/latest.txt.tmp" "$WORK/latest.txt"
  cat > "$WORK/feedback.txt.tmp" <<EOF
Omega Forge RLVR Coding Self-Play Loop ($(date -u +"%Y-%m-%dT%H:%M:%SZ"))
Round: $round | Promoted: $promoted | Self-play pool: $sp_tot verified functions
Best 165-task coding score: $best_pass / 165 pass | compile: $best_compile / 165 | held bpb_micro: $best_bpb_micro
Latest verdict: $verdict
Note: $note
EOF
  mv -f "$WORK/feedback.txt.tmp" "$WORK/feedback.txt"
}

score_165() {
  ck_path="$1"
  audit_om="$2"
  outdir="$3"
  scorefile="$4"
  rm -rf "$outdir"
  mkdir -p "$outdir"
  ls "$PROMPTS"/prompt-* | run_cpu xargs -P "$PAR_WORKERS" -I{} sh -c '
    FORGE="$1"; CK="$2"; MRG="$3"; OUT="$4"; P="$5"
    id="$(basename "$P" | sed "s/^prompt-//")"
    txt="$(cat "$P")"
    "$FORGE" sample "$CK" 42 128 0 "$txt" "$MRG" > "$OUT/answer-$id" 2>/dev/null || : > "$OUT/answer-$id"
  ' _ "$FORGE" "$ck_path" "$MERGES" "$outdir" {}
  cat "$REPO_TRAIN" "$audit_om" > "$outdir/full_audit.om"
  run_cpu "$BENCH" score "$TASKS" "$EXPECT" "$OMC" "$outdir" "$outdir/full_audit.om" > "$scorefile" 2>&1
  rm -f "$outdir/full_audit.om"
}

write_status "INIT_READY" "seed=champ_22.9m_p26_c994.ck"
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

  free_gb="$(check_disk_gb)"
  if [ "$free_gb" -lt "$MIN_FREE_GB" ]; then
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") ABORT low_disk=${free_gb}G" >> "$WORK/decisions.log"
    write_status "LOW_DISK" "free_gb=$free_gb"
    sleep 120
    continue
  fi

  round=$((round + 1))
  RD="$WORK/rounds/r${round}"
  rm -rf "$RD"
  mkdir -p "$RD/sp_tmp" "$RD/out"

  # Rotate families, repo mix ratio, and learning rate.
  v1=$(( (round % 9) + 1 ))
  v2=$(( ((round + 3) % 9) + 1 ))
  case $(( (round - 1) % 4 )) in
    0) repo_pct=28; lr_micro=50 ;;
    1) repo_pct=30; lr_micro=60 ;;
    2) repo_pct=26; lr_micro=45 ;;
    *) repo_pct=32; lr_micro=70 ;;
  esac
  seed=$(( 2026122100 + round * 131 ))

  # Phase A: CPU-only broad corpus + bounded self-play + mix + mandatory seen==0 + ck-prep
  t_a0="$(date +%s)"
  run_cpu "$P2/rlvr_broad" corpus "$v1" > "$RD/broad.om"
  run_cpu "$P2/rlvr_broad" corpus "$v2" >> "$RD/broad.om"

  # Split up to MAX_SP_PROMPTS records for self-play (2 stochastic seeds per prompt).
  tr '\0' '\n' < "$RD/broad.om" | awk -v out="$RD/sp_tmp" -v maxp="$MAX_SP_PROMPTS" '
    /^note / {
      if (rec != "" && n < maxp) { n++; print rec > (out "/r_" n ".om") }
      rec = $0; next
    }
    NF > 0 { if (rec != "") rec = rec "\n" $0 }
    END { if (rec != "" && n < maxp) { n++; print rec > (out "/r_" n ".om") } }
  '
  sp_kept=0
  if ls "$RD/sp_tmp"/r_*.om >/dev/null 2>&1; then
    s1=$(( 300 + round * 19 ))
    s2=$(( 800 + round * 23 ))
    ls "$RD/sp_tmp"/r_*.om | run_cpu xargs -P "$PAR_WORKERS" -I{} sh "$SP_ONE" "$WORK/champion.ck" "$s1" 650 {} "$RD/sp_tmp" "$FORGE" "$MERGES" "$OMC"
    ls "$RD/sp_tmp"/r_*.om | run_cpu xargs -P "$PAR_WORKERS" -I{} sh "$SP_ONE" "$WORK/champion.ck" "$s2" 850 {} "$RD/sp_tmp" "$FORGE" "$MERGES" "$OMC"
    if ls "$RD/sp_tmp"/v_*.om >/dev/null 2>&1; then
      for vf in "$RD/sp_tmp"/v_*.om; do
        if run_cpu "$BENCH" seen "$TASKS" "$vf" | grep -q "seen 0"; then
          cat "$vf" >> "$WORK/data/selfplay_verified.om"
          sp_kept=$((sp_kept + 1))
        fi
      done
    fi
  fi
  rm -rf "$RD/sp_tmp"

  if [ -s "$WORK/data/selfplay_verified.om" ]; then
    run_cpu "$P2/rlvr_mix" "$seed" "$repo_pct" 4 "$REPO_TRAIN" \
      "$RD/mix.om" "$RD/audit.om" \
      "$RD/broad.om" 6 \
      "$WORK/data/selfplay_verified.om" 4 \
      "$P2/data/clean_legacy.om" 1 > "$RD/mix.out" 2>&1
  else
    run_cpu "$P2/rlvr_mix" "$seed" "$repo_pct" 4 "$REPO_TRAIN" \
      "$RD/mix.om" "$RD/audit.om" \
      "$RD/broad.om" 6 \
      "$P2/data/clean_legacy.om" 1 > "$RD/mix.out" 2>&1
  fi

  cat "$REPO_TRAIN" "$RD/audit.om" > "$RD/full_pre_audit.om"
  seen_line="$(run_cpu "$BENCH" seen "$TASKS" "$RD/full_pre_audit.om" | tail -n 1)"
  rm -f "$RD/full_pre_audit.om"
  if ! printf '%s\n' "$seen_line" | grep -q "seen 0"; then
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round FATAL_LEAK $seen_line" >> "$WORK/decisions.log"
    write_status "LEAK_ABORT" "$seen_line"
    rm -rf "$RD"
    sleep 60
    continue
  fi

  run_cpu "$OLLM" bpeenc "$MERGES" 4096 "$RD/mix.om" "$RD/mix.tok" > "$RD/bpeenc.out" 2>&1
  rm -f "$RD/mix.om" "$RD/broad.om"

  run_cpu "$GATE" ck-prep "$WORK/champion.ck" "$RD/cand.ck.tmp" "$STEPS" "$lr_micro" "$seed" 1 > "$RD/ckprep.out" 2>&1
  mv -f "$RD/cand.ck.tmp" "$RD/cand.ck"
  cp -f "$RD/cand.ck" "$RD/best_eval.ck"

  cat > "$RD/r.toml" <<EOF
[model]
vocab_size = 4096
hidden_size = 384
num_layers = 12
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
max_steps = ${STEPS}
warmup_steps = ${WARMUP}
tp_size = 1
pp_size = 1
dp_size = 1
EOF

  t_a=$(( $(date +%s) - t_a0 ))
  echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round PHASE_A_OK sec=$t_a sp_kept=$sp_kept repo_pct=$repo_pct lr_micro=$lr_micro $seen_line" >> "$WORK/decisions.log"

  # Phase B: Cooperative <=5-min GB10 burst with cooldown + spark-window + realizer lease
  now_ts="$(date +%s)"
  elapsed_cd=$(( now_ts - last_burst_ts ))
  if [ "$last_burst_ts" -gt 0 ] && [ "$elapsed_cd" -lt "$BURST_COOLDOWN" ]; then
    sleep $(( BURST_COOLDOWN - elapsed_cd ))
  fi
  while ! board_is_free; do
    [ -f "$WORK/STOP" ] && { rm -rf "$RD"; exit 0; }
    sleep 15
  done

  wid=""
  acquired=0
  while [ "$acquired" -eq 0 ]; do
    [ -f "$WORK/STOP" ] && { rm -rf "$RD"; exit 0; }
    if command -v spark-window >/dev/null 2>&1; then
      wid="$(spark-window open agy-forge-rlvr --lease 5 --gb10 exclusive --quiet none 2>/dev/null | tail -n 1 || true)"
      if [ -z "$wid" ]; then
        echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round WAIT window_busy" >> "$WORK/decisions.log"
        sleep 20
        continue
      fi
    fi
    if realizer_lease claim 300 0 >/dev/null 2>&1; then
      acquired=1
    else
      [ -z "$wid" ] || spark-window close "$wid" >/dev/null 2>&1 || true
      wid=""
      echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round WAIT lease_denied" >> "$WORK/decisions.log"
      sleep 20
    fi
  done

  xid_before="$(sudo -n dmesg 2>/dev/null | grep -icE 'NVRM: Xid' || true)"
  t_b0="$(date +%s)"
  frc=0
  timeout --kill-after=10s 270s "$FORGE" forge-run \
    "$RD/r.toml" \
    "$RD/cand.ck" \
    "$RD/best_eval.ck" \
    "$RD/mix.tok" \
    "$HELD_TOK" \
    "$MERGES" \
    "$RD/out" \
    "$STEPS" 200 500 "$STEPS" "$CAP" "$WALL_CAP" 128 \
    > "$RD/forge.log" 2>&1 || frc=$?
  train_sec=$(( $(date +%s) - t_b0 ))
  xid_after="$(sudo -n dmesg 2>/dev/null | grep -icE 'NVRM: Xid' || true)"
  xid_delta=$(( xid_after - xid_before ))
  last_burst_ts="$(date +%s)"

  realizer_lease release 0 "$xid_delta" >/dev/null 2>&1 || true
  [ -z "$wid" ] || spark-window close "$wid" >/dev/null 2>&1 || true

  if [ "$frc" -ne 0 ] || [ "$xid_delta" -ne 0 ]; then
    echo "$(date -u +"%Y-%m-%dT%H:%M:%SZ") r=$round FORGE_ERR rc=$frc xid_delta=$xid_delta train_sec=$train_sec" >> "$WORK/decisions.log"
    write_status "FORGE_ERR" "rc=$frc xid_delta=$xid_delta"
    rm -rf "$RD"
    save_state
    sleep 60
    continue
  fi

  done_line="$(grep 'FORGE_DONE' "$RD/forge.log" | tail -n 1 || true)"
  eval_line="$(grep 'FORGE_EVAL' "$RD/forge.log" | tail -n 1 || true)"
  nan_skips="$(printf '%s' "$done_line" | sed -n 's/.*nan_skips=\([0-9]*\).*/\1/p')"
  bpb_micro="$(printf '%s' "$eval_line" | sed -n 's/.*bpb_micro=\([0-9]*\).*/\1/p')"
  [ -n "$nan_skips" ] || nan_skips=0
  [ -n "$bpb_micro" ] || bpb_micro=9999999

  # Phase C: CPU-only 165-task coding benchmark + optional 50/50 weight soup + rlvr_gate
  score_165 "$RD/cand.ck" "$RD/audit.om" "$RD/cand_bench" "$RD/cand_score.txt"
  cg_rc=0
  cg_line="$(run_cpu "$GATE" score-gate "$RD/cand_score.txt" "$best_pass" "$best_compile" "$best_bpb_micro" "$bpb_micro" "$nan_skips" 2>&1)" || cg_rc=$?
  cand_pass="$(printf '%s' "$cg_line" | sed -n 's/.* pass=\([0-9]*\).*/\1/p')"
  cand_comp="$(printf '%s' "$cg_line" | sed -n 's/.* compile=\([0-9]*\).*/\1/p')"
  cand_seen="$(printf '%s' "$cg_line" | sed -n 's/.* seen=\([0-9]*\).*/\1/p')"
  [ -n "$cand_pass" ] || cand_pass=0
  [ -n "$cand_comp" ] || cand_comp=0
  [ -n "$cand_seen" ] || cand_seen=999

  winner="NONE"
  decision="KEEP"
  if [ "$cg_rc" -eq 0 ] && printf '%s' "$cg_line" | grep -q 'decision=PROMOTE'; then
    winner="CAND"
    decision="PROMOTE_CAND"
    win_pass="$cand_pass"
    win_comp="$cand_comp"
    win_bpb="$bpb_micro"
    win_ck="$RD/cand.ck"
  fi

  soup_pass=0
  soup_comp=0
  if [ "$SOUP_ENABLED" -eq 1 ] && [ "$cg_rc" -eq 0 ] && [ "$cand_pass" -ge $(( best_pass - 1 )) ]; then
    run_cpu "$GATE" ck-soup "$WORK/champion.ck" "$RD/cand.ck" "$RD/soup.ck.tmp" 50 > "$RD/soup.out" 2>&1
    mv -f "$RD/soup.ck.tmp" "$RD/soup.ck"
    score_165 "$RD/soup.ck" "$RD/audit.om" "$RD/soup_bench" "$RD/soup_score.txt"
    sg_bp="$best_pass"; sg_bc="$best_compile"; sg_bb="$best_bpb_micro"
    if [ "$winner" = "CAND" ]; then
      sg_bp="$win_pass"; sg_bc="$win_comp"; sg_bb="$win_bpb"
    fi
    sg_rc=0
    sg_line="$(run_cpu "$GATE" score-gate "$RD/soup_score.txt" "$sg_bp" "$sg_bc" "$sg_bb" "$bpb_micro" "$nan_skips" 2>&1)" || sg_rc=$?
    soup_pass="$(printf '%s' "$sg_line" | sed -n 's/.* pass=\([0-9]*\).*/\1/p')"
    soup_comp="$(printf '%s' "$sg_line" | sed -n 's/.* compile=\([0-9]*\).*/\1/p')"
    [ -n "$soup_pass" ] || soup_pass=0
    [ -n "$soup_comp" ] || soup_comp=0
    if [ "$sg_rc" -eq 0 ] && printf '%s' "$sg_line" | grep -q 'decision=PROMOTE'; then
      winner="SOUP"
      decision="PROMOTE_SOUP"
      win_pass="$soup_pass"
      win_comp="$soup_comp"
      win_bpb="$bpb_micro"
      win_ck="$RD/soup.ck"
    fi
  fi

  if [ "$winner" != "NONE" ]; then
    cp -f "$win_ck" "$WORK/champion.ck.tmp"
    mv -f "$WORK/champion.ck.tmp" "$WORK/champion.ck"
    cp -f "$WORK/champion.ck" "$WORK/champions/champ_r${round}_p${win_pass}_c${win_comp}.ck"
    best_pass="$win_pass"
    best_compile="$win_comp"
    best_bpb_micro="$win_bpb"
    promoted=$((promoted + 1))
  elif [ "$cg_rc" -ne 0 ]; then
    decision="GATE_REJECT_rc${cg_rc}"
  fi

  sp_tot="$(tr '\0' '\n' < "$WORK/data/selfplay_verified.om" 2>/dev/null | grep -c '^fn solve ' || echo 0)"
  utc_end="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
  printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n" \
    "$round" "$utc_end" "$lr_micro" "$repo_pct" "$STEPS" "$sp_kept" "$sp_tot" "$train_sec" \
    "$bpb_micro" "$cand_pass" "$cand_comp" "$soup_pass" "$soup_comp" "$cand_seen" "$nan_skips" \
    "$xid_delta" "$decision" "$best_pass" "$best_compile" "$best_bpb_micro" >> "$WORK/ledger.tsv"

  echo "$utc_end r=$round $decision cand=${cand_pass}/165(c=${cand_comp}) soup=${soup_pass}/165(c=${soup_comp}) bpb=$bpb_micro seen=$cand_seen nan=$nan_skips xid_delta=$xid_delta train_s=$train_sec sp_kept=$sp_kept" >> "$WORK/decisions.log"
  write_status "$decision" "cand=${cand_pass}/165 soup=${soup_pass}/165 bpb_micro=$bpb_micro xid_delta=$xid_delta"
  save_state

  # Clean heavy per-round artifacts while keeping compact logs/scores/champions.
  rm -rf "$RD/cand.ck" "$RD/best_eval.ck" "$RD/soup.ck" "$RD/mix.tok" "$RD/cand_bench" "$RD/soup_bench"
done
