#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# The policy receives numeric Wake-only requests. No other lane or gate
# can provide it with scores. Only the reserved draw may read exclusions.
set -euo pipefail
set -C
export LC_ALL=C
dir=$(cd "$(dirname "$0")" && pwd)
bin=$(realpath "${1:?registered referee}")
study=$(realpath -m "${2:?new comparison directory}")
phase=${3:?init, plan, gate, verify or sum}
gen=${4:-1}
cpu=${CYCLE_CPU:-19}
lanes=(base m0 c1 m1 m2)
source "$dir/paired.sh"
source "$dir/history.sh"
fixed() {
  (cd "$bin";sha256sum --quiet -c fixed.sha256)
  (cd "$dir";sha256sum --quiet -c fixed.sha256)
  cmp "$bin/fixed.sha256" "$dir/referee.sha256"
}
fixed
if test "$phase" = init; then
  six=$(realpath "${5:?six complete previous batches}")
  case "$gen" in study|fixture) ;; *) exit 1 ;; esac
  mkdir "$study"
  cd "$study"
  mkdir common
  (
    cd common
    printf '%s\n' "$gen" >mode
    hash "$dir/fixed.sha256" >fixed
    "$bin/world" protect 4352 3 192 1 >protected
    "$bin/world" tasks <protected >protected.q
    for g in 1 2 3 4 5 6; do
      idx=$g
      if test "$gen" = fixture;then idx=1;fi
      (cd "$six/$idx"; sha256sum --quiet -c final.sha256)
      cat "$six/$idx/"{public,unseen.q,stretch.q} >"past$g"
    done
    printf '1\n' >live
    : >dead
    : >meta
    : >recall
    : >history
    "$bin/ledger" init refusals >ledger.init
    manifest final.sha256
    chmod -R a-w .
  )
  for program in "${lanes[@]}"; do mkdir "$program"; done
  exit 0
fi
[[ "$gen" =~ ^[1-6]$ ]]
common="$study/common"
(cd "$common";sha256sum --quiet -c final.sha256)
test "$(hash "$dir/fixed.sha256")" = "$(cat "$common/fixed")"
shard=$gen
if test "$(cat "$common/mode")" = fixture; then shard=21;fi
draw="$study/draw$gen"
depth=7
if test "$gen" = 1;then depth=6;fi
locate() {
  root="$study/$program"
  now="$root/$gen"
  prev="$root/$((gen-1))"
  if test "$gen" = 1;then prev="$common";fi
  (cd "$prev";sha256sum --quiet -c final.sha256)
  parent=$(cat "$prev/live")
}
sample() {
  local kind=$1 k=$2 n=$3 stem=$4
  if test "$shard" = 21; then
    echo "$((12000+100*gen+k+n))" >"$stem.seed"
  else
    "$bin/world" nonce </dev/urandom >"$stem.seed"
  fi
  "$dir/reserve" "$kind" "$(cat "$stem.seed")" "$k" "$n" "$shard" "$common/past$gen" >"$stem"
  "$bin/world" witness <"$stem" | cmp - "$stem"
  "$bin/world" tasks <"$stem" >"$stem.q"
  "$dir/reserve" audit 0 0 0 0 "$common/past$gen" <"$stem.q"
}
propose() {
  local attempt id tried spent ticks task
  : >trace
  : >table
  : >answers
  if test "$program" = base; then
    echo 0 >candidate
    printf 'search\t0\t0\n' >selection
    : >discovery
    return
  fi
  "$bin/omkl" run <"$dir/$program.ml" >policy.vm
  cat history.current "$prev/dead" | "$bin/refactor" mine "$parent" wake.recall >menu
  header menu wake.stats >features
  for attempt in $(seq 0 12); do
    { echo 1;cat features;wc -l <answers;cat answers; } >"request$attempt"
    "$dir/invent" next policy.vm <"request$attempt" >"step$attempt"
    cat "step$attempt" >>trace
    read -r task id tried spent ticks <"step$attempt"
    test "$attempt" = "$tried"
    if test "$task" = stop; then
      printf '%s\n' "$id" >candidate
      printf 'search\t%s\t%s\n' "$tried" "$spent" >selection
      break
    fi
    test "$task" = query
    "$bin/solve" forward "$id" 1200 <public >"a$id"
    "$bin/solve" reverse 1 1200 <public >"b$id"
    cmp "b$id" wake.B
    cat awake "a$id" "b$id" | "$bin/referee" paired "$id" 1200 >"review$id"
    "$bin/referee" stats 0 <"review$id" >"stats$id"
    read -r n hits b wa wb rest <"stats$id"
    printf '%s\t%s\t%s\t0\n' "$id" "$hits" "$((wa+wb))" >>answers
    { printf '%s\t' "$id";cat "stats$id"; } >>table
  done
  test "$(wc -l <answers)" = "$(cut -f2 selection)"
  if test "$program" = m0; then
    "$bin/refactor" select <table >reference
    head -1 reference | cut -f2 | cmp - candidate
    tail -1 reference | cmp - selection
  fi
  cat "$dir/$program.ml" menu table trace selection >discovery
}
plan_arm() {
  mkdir "$now"
  cd "$now"
  hash "$prev/final.sha256" >parent.sha256
  cp "$draw/awake" awake
  cp "$draw/awake.q" public
  printf '%s\n' "$parent" >parent
  "$bin/render" rules 1 "$gen" | "$bin/omkl" teach >base.b
  "$bin/render" rules "$parent" "$gen" | "$bin/omkl" teach >current.b
  if test "$gen" = 1; then
    : >wake.recall
  else
    old=$(cat "$prev/active")
    "$bin/cindex" 1536 "$((gen-1))" "language$parent" "$prev/history" \
      <"$prev/$old/index" >wake.recall
    cmp "$prev/recall" wake.recall
  fi
  sha256sum parent.sha256 parent current.b wake.recall >wake.sha256
  "$bin/solve" forward "$parent" 1200 <public >wake.A
  raw plans wake.A wake
  transmit current.b wake wake
  deliver 1536 wake public
  "$bin/solve" reverse 1 1200 <wake.delivery >wake.B
  cat awake wake.A wake.B | "$bin/referee" paired "$parent" 1200 >history.current
  "$bin/referee" stats 0 <history.current >wake.stats
  cat "$prev/history" history.current >history
  cat "$prev/dead" "$prev/refusals" "$prev/meta" >prior
  propose
  mkdir archive
  for ((j=1;j<=gen;j++));do raw plans "$root/$j/wake.A" "archive/$j";done
  raw truth awake train
  raw prompts awake prompt
  "$bin/ollm" init initial.ck 256 24 32 4 64 1 4 "$((7300+gen))" 256 2000 >initial
  train_arm old "$parent"
  cmp current.b old/lang.b
  id=$(cat candidate)
  if test "$id" != 0; then train_arm new "$id"; fi
  sha256sum --quiet -c wake.sha256
  manifest freeze.sha256
}
check_frozen() {
  test "$(hash "$dir/fixed.sha256")" = "$(cat "$common/fixed")"
  for program in "${lanes[@]}"; do
    (cd "$study/$program/$gen";sha256sum --quiet -c freeze.sha256)
  done
  (cd "$draw";sha256sum --quiet -c frozen)
}
all_plan() {
  mkdir "$draw"
  (cd "$draw";sample wake 5 1536 awake)
  for program in "${lanes[@]}"; do
    locate
    (plan_arm)
  done
  (
    cd "$draw"
    sha256sum awake awake.q awake.seed ../*/"$gen"/freeze.sha256 >frozen
  )
  check_frozen
}
init_cost() {
  # Synthesis charges are measured by the fixed learner on this history.
  # Charge M2 for both fits, and the cumulative 13-row projection once.
  if test "$gen" != 1; then echo "0 0";return;fi
  case "$program" in
    base|m0) echo "0 0" ;;
    c1) echo "2433 7024" ;;
    m1) echo "2433 1340344" ;;
    m2) echo "4099 3276848" ;;
  esac
}
price() {
  cat old/bill
  cut -f4-5 wake.stats
  size old/answer.p
  init_cost
  size discovery
  cut -f2,3 selection
  cut -f5 trace
  if test "$(cat candidate)" = 0; then
    echo 0
  else
    echo 1
    sed -n '2p' result | cut -f7
    tail -1 result | cut -f2
  fi
}
challenge() {
  local id=$1 tested code
  if test "$id" = 0; then
    printf 'abstain\t0\t%s\n' "$parent" >result
    return
  fi
  evaluate_arm new
  cmp old/B new/B
  bill new >new/bill
  cat old/review new/review | "$bin/referee" churn >churn
  cat old/protected.review new/protected.review | "$bin/referee" protect >lost
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$parent" "$id" "$depth" "$(cat lost)" \
    "$(cut -f6 churn)" "$(cut -f2 selection)" >pair
  cat pair old/bill new/bill | "$bin/judge" price >result
  "$bin/turing_score" bits "$((8*$(head -1 result|cut -f3)))" "$(cut -f4 old/score)" \
    "$((8*$(sed -n '2p' result|cut -f3)))" "$(cut -f4 new/score)" 65536 >gain
  grep -qx "T_ideal_ub=$(sed -n '3p' result|cut -f3)" gain
  cat old/learning new/learning | "$bin/judge" learning >learning
}
gate_arm() {
  cd "$now"
  sha256sum --quiet -c freeze.sha256
  cp "$draw/"{unseen,unseen.q,stretch,stretch.q} .
  cp "$common/"{protected,protected.q} .
  raw truth unseen test
  raw prompts unseen question
  "$bin/omkl" run <test.orig >canonical
  evaluate_arm old
  bill old >old/bill
  candidate=$(cat candidate)
  challenge "$candidate"
  price >charges
  "$dir/expense" item <charges >row
  sha256sum --quiet -c freeze.sha256
  manifest gate.sha256
}
adopt() {
  cd "$now"
  sha256sum --quiet -c gate.sha256
  read -r type why chosen < <(tail -1 result)
  candidate=$(cat candidate)
  lane=old
  cat "$prev/dead" >dead
  cat "$prev/refusals" >refusals
  if test "$type" = decision; then
    if test "$why" = 0; then
      lane=new
      test "$chosen" = "$candidate"
    else
      printf '%s\t%s\t%s\n' "$parent" "$candidate" "$why" >>dead
      "$bin/ledger" record-refusal refusals "$why" "$(hash gate.sha256)" "$gen" "$bin/root408" >refusal
      cat history.current dead | "$bin/refactor" mine "$parent" wake.recall >retry
      grep -q "^blocked[[:space:]]$candidate[[:space:]]" retry
    fi
  fi
  if test "$lane" = old;then test "$chosen" = "$parent";fi
  "$bin/ledger" verify refusals "$bin/root408" >ledger.checked
  echo "$lane" >active
  echo "$chosen" >live
  cat "$prev/meta" >meta
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$gen" "$parent" "$candidate" "$type" "$why" \
    "$(hash gate.sha256)" "$(cat parent.sha256)" >>meta
  "$bin/cindex" 1536 "$gen" "language$chosen" <"$lane/index" | cmp - "$lane/cortex"
  "$bin/cindex" 1536 "$gen" "language$chosen" history <"$lane/index" >recall
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$gen" "$program" "$parent" \
    "$(cut -f2 selection)" "$candidate" "$type" "$why" "$chosen" >summary
  manifest final.sha256
  chmod -R a-w .
}
all_gate() {
  check_frozen
  (
    cd "$draw"
    sample gate "$depth" 65536 unseen
    sample stretch 9 4096 stretch
    manifest draw.sha256
    chmod -R a-w .
  )
  # Rotate the first lane to limit persistent wall-time bias.
  for i in 0 1 2 3 4; do
    program=${lanes[(i+gen-1)%5]}
    locate
    (gate_arm)
  done
  check_frozen
  for program in "${lanes[@]}";do
    locate
    (adopt)
    cat "$now/summary"
  done
}
verify() {
  check_frozen
  (cd "$draw";sha256sum --quiet -c draw.sha256)
  for tuple in 'wake 5 1536 awake' "gate $depth 65536 unseen" 'stretch 9 4096 stretch';do
    read -r mode k n target <<<"$tuple"
    "$dir/reserve" "$mode" "$(cat "$draw/$target.seed")" "$k" "$n" "$shard" "$common/past$gen" | cmp - "$draw/$target"
    "$dir/reserve" audit 0 0 0 0 "$common/past$gen" <"$draw/$target.q"
  done
  for program in "${lanes[@]}"; do
    locate
    (
      cd "$now"
      sha256sum --quiet -c final.sha256
      sha256sum --quiet -c gate.sha256
      test "$(hash "$prev/final.sha256")" = "$(cat parent.sha256)"
      "$bin/ledger" verify refusals "$bin/root408" | cmp - ledger.checked
      cmp "$draw/unseen" unseen
      cmp "$draw/awake" awake
      "$bin/world" tasks <unseen | cmp - unseen.q
      if test "$program" != base;then
        for j in $(seq 0 "$(cut -f2 selection)");do
          "$dir/invent" next policy.vm <"request$j" | cmp - "step$j"
        done
      fi
      "$bin/solve" forward "$parent" 1200 <unseen.q | cmp - old/A
      "$bin/solve" reverse 1 1200 <unseen.q | cmp - old/B
      cat unseen old/A old/B | "$bin/referee" paired "$parent" 1200 | cmp - old/review
      "$bin/omkt" decode old/model <old/packet | cmp - old/test.ml
      "$bin/omcheck" audit test.orig old/model <old/test.ml | cmp - old/audit
      bill old | cmp - old/bill
      if test "$(cat candidate)" != 0;then
        bill new | cmp - new/bill
        cat pair old/bill new/bill | "$bin/judge" price | cmp - result
      fi
      price | cmp - charges
      "$dir/expense" item <charges | cmp - row
      echo "PASS $gen $program $(hash final.sha256)"
    )
  done
}
summary() {
  for program in "${lanes[@]}";do
    for j in 1 2 3 4 5 6;do (cd "$study/$program/$j";sha256sum --quiet -c final.sha256);done
    printf '%s\t' "$program"
    cat "$study/$program/"{1,2,3,4,5,6}/row | "$dir/expense" sum
  done
}
case "$phase" in
  plan) all_plan ;;
  gate) all_gate ;;
  verify) verify ;;
  sum) summary ;;
  *) exit 1 ;;
esac
