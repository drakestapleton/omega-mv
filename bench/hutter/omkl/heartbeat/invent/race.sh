#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Execute one independent cold search on a previously unused input shard.
set -euo pipefail
set -C
export LC_ALL=C
dir=$(cd "$(dirname "$0")" && pwd)
bin=$(realpath "${1:?registered binaries}")
study=$(realpath "${2:?study directory}")
shard=${3:?7..20, or 21 for development}
phase=${4:?plan, gate or verify}
cpu=${CYCLE_CPU:-19}
gen=1
parent=1
if [[ ! "$shard" =~ ^([7-9]|1[0-9]|20|21)$ ]]; then exit 2; fi
stage=1
if test "$shard" -ge 14 && test "$shard" -le 20; then stage=2; fi
fit="$study/fit$stage"
root="$study/run$shard"
now="$root/1"
settings=(123 132 213 231 312 321 0)
variant=${settings[shard%7]}
programs=(m0 c1 m1)
if test "$stage" = 2; then programs+=(c2 m2); fi
source "$dir/paired.sh"
source "$dir/history.sh"
fixed() {
  (cd "$dir";sha256sum -c --quiet fixed.sha256)
  (cd "$bin";sha256sum -c --quiet fixed.sha256)
  (cd "$fit";sha256sum -c --quiet fit.sha256)
  test "$(hash "$dir/fixed.sha256")" = "$(cat "$fit/proposer")"
  test "$(hash "$bin/fixed.sha256")" = "$(cat "$fit/referee")"
}
run_program() {
  local program=$1 attempt task id tried spent ticks
  mkdir "$program"
  (
    cd "$program"
    cp "$fit/$program.ml" policy.ml
    "$bin/omkl" run <policy.ml >policy.vm
    cmp "$fit/$program.vm" policy.vm
    : >table
    : >answers
    : >trace
    # An unrequested candidate's score is not in the input. Purchase an
    # actual replay on demand, even if a competing policy tried that row.
    for attempt in 0 1 2 3 4 5; do
      { printf '1\n'; cat ../features
        wc -l <answers
        cat answers
      } >"request$attempt"
      "$dir/invent" next policy.vm <"request$attempt" >"step$attempt"
      cat "step$attempt" >>trace
      read -r task id tried spent ticks <"step$attempt"
      test "$tried" = "$attempt"
      if test "$task" = stop; then
        printf '%s\n' "$id" >pick
        printf 'search\t%s\t%s\n' "$tried" "$spent" >selection
        break
      fi
      test "$task" = query
      test "$attempt" -lt 5
      "$bin/solve" forward "$id" 1200 <../public >"a$id"
      "$bin/solve" reverse 1 1200 <../public >"b$id"
      cmp "b$id" ../wake.B
      cat ../awake "a$id" "b$id" | "$bin/referee" paired "$id" 1200 >"review$id"
      "$bin/referee" stats 0 <"review$id" >"stats$id"
      read -r n hits b wa wb rest <"stats$id"
      printf '%s\t%s\t%s\t0\n' "$id" "$hits" "$((wa+wb))" >>answers
      { printf '%s\t' "$id";cat "stats$id"; } >>table
    done
    # The original exhaustive program must be byte-for-byte consistent
    # with the unmodified medium loop selection and work total.
    if test "$program" = m0; then
      "$bin/refactor" select <table >reference
      head -1 reference | cut -f2 | cmp - pick
      tail -1 reference | cmp - selection
      cmp <(cut -f1 table) <(grep '^try[[:space:]]' ../menu | cut -f2)
    fi
    cat policy.ml ../menu table trace selection >discovery
    test "$(wc -l <answers)" = "$(cut -f2 selection)"
  )
}
plan() {
  mkdir "$root"
  mkdir "$now"
  cd "$now"
  hash "$fit/fit.sha256" >fit.sha256
  printf '%s\n' "$variant" >variant
  if test "$shard" = 21; then echo 431 >wake.seed
  else "$bin/world" nonce </dev/urandom >wake.seed; fi
  "$dir/worlds" wake "$(cat wake.seed)" 5 1536 "$shard" "$variant" >awake
  "$bin/world" witness <awake | cmp - awake
  "$bin/world" tasks <awake >public
  "$bin/render" rules 1 1 | "$bin/omkl" teach >base.b
  "$bin/solve" forward 1 1200 <public >wake.A
  raw plans wake.A wake
  transmit base.b wake wake
  deliver 1536 wake public
  "$bin/solve" reverse 1 1200 <wake.delivery >wake.B
  cat awake wake.A wake.B | "$bin/referee" paired 1 1200 >history
  "$bin/referee" stats 0 <history >wake.stats
  "$bin/refactor" mine 1 <history >menu
  header menu wake.stats >features
  test "$(grep -c '^try[[:space:]]' menu)" = 5
  read -r tag k pos total ig <menu
  "$bin/turing_score" split "$pos" "$total" 1 >split
  grep -qx "ig_ub=$ig" split
  : >proposals
  for p in "${programs[@]}"; do
    measure "$p.time" bash "$dir/race.sh" "$bin" "$study" "$shard" "play-$p"
    cat "$p/pick" >>proposals
  done
  # Every policy has stopped and named a challenger before any test seed.
  sort -nu proposals | grep -vx 0 >selected
  raw truth awake train
  raw prompts awake prompt
  mkdir archive
  raw plans wake.A archive/1
  : >prior
  "$bin/ollm" init initial.ck 256 24 32 4 64 1 4 "$((4311+shard))" 256 2000 >initial
  train_arm old 1
  while read -r id; do train_arm "rule$id" "$id"; done <selected
  fixed
  manifest freeze.sha256
}
price_arm() {
  local prog=$1 id why
  id=$(cat "$prog/pick")
  if test "$id" = 0; then
    printf 'abstained\t0\n' >"$prog/result"
    return
  fi
  (
    cd "$prog"
    ln -s "../rule$id" new
    cp ../history history
    cp ../prior prior
    cp ../test.orig test.orig
    cmp ../old/B new/B
    cat ../old/review new/review | "$bin/referee" churn >churn
    cat ../old/protected.review new/protected.review | "$bin/referee" protect >lost
    bill new >bill
    printf '1\t%s\t%s\t%s\t%s\t%s\n' "$id" "$depth" "$(cat lost)" \
      "$(cut -f6 churn)" "$(cut -f2 selection)" >pair
    cat pair ../old/bill bill | "$bin/judge" price >result
    "$bin/turing_score" bits "$((8*$(head -1 result|cut -f3)))" "$(cut -f4 ../old/score)" \
      "$((8*$(sed -n '2p' result|cut -f3)))" "$(cut -f4 new/score)" 65536 >gain
    grep -qx "T_ideal_ub=$(sed -n '3p' result|cut -f3)" gain
    cat ../old/learning new/learning | "$bin/judge" learning >learning
  )
  why=$(tail -1 "$prog/result" | cut -f2)
  if test "$why" = 0; then echo "$id 1" >>admissions
  else echo "$id 2" >>admissions; fi
}
gate() {
  cd "$now"
  sha256sum --quiet -c freeze.sha256
  depth=$(head -1 menu | cut -f2)
  if test "$shard" = 21; then echo 446 >gate.seed; echo 12 >stretch.seed
  else
    "$bin/world" nonce </dev/urandom >gate.seed
    "$bin/world" nonce </dev/urandom >stretch.seed
  fi
  "$bin/world" protect 4352 3 192 1 >protected
  "$bin/world" tasks <protected >protected.q
  "$dir/worlds" gate "$(cat gate.seed)" "$depth" 65536 "$shard" "$variant" >unseen
  "$dir/worlds" stretch "$(cat stretch.seed)" 9 4096 "$shard" "$variant" >stretch
  for j in unseen stretch; do
    "$bin/world" witness <"$j" | cmp - "$j"
    "$bin/world" tasks <"$j" >"$j.q"
  done
  raw truth unseen test
  raw prompts unseen question
  "$bin/omkl" run <test.orig >canonical
  evaluate_arm old
  bill old >old/bill
  while read -r id; do evaluate_arm "rule$id"; done <selected
  : >admissions
  for p in "${programs[@]}"; do
    price_arm "$p"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$shard" "$variant" "$p" "$(cat "$p/pick")" \
      "$(cut -f2 "$p/selection")" "$(cut -f3 "$p/selection")" "$(tail -1 "$p/result"|cut -f1-2)" >>summary
  done
  { cat features; feedback m0/table admissions; } >feedback
  find . -type l -printf '%p %l\n' | sort >links
  fixed
  sha256sum --quiet -c freeze.sha256
  manifest final.sha256
  chmod -R a-w "$now"
  cat summary
}
verify() {
  cd "$now"
  sha256sum --quiet -c freeze.sha256
  sha256sum --quiet -c final.sha256
  find . -type l -printf '%p %l\n' | sort | cmp - links
  test "$(hash "$fit/fit.sha256")" = "$(cat fit.sha256)"
  depth=$(head -1 menu | cut -f2)
  "$dir/worlds" wake "$(cat wake.seed)" 5 1536 "$shard" "$variant" | cmp - awake
  "$dir/worlds" gate "$(cat gate.seed)" "$depth" 65536 "$shard" "$variant" | cmp - unseen
  "$dir/worlds" stretch "$(cat stretch.seed)" 9 4096 "$shard" "$variant" | cmp - stretch
  "$bin/world" tasks <unseen | cmp - unseen.q
  "$bin/refactor" mine 1 <history | cmp - menu
  for p in "${programs[@]}"; do
    "$bin/omkl" run <"$p/policy.ml" | cmp - "$p/policy.vm"
    cmp "$p/policy.ml" "$fit/$p.ml"
    for k in $(seq 0 "$(cut -f2 "$p/selection")"); do
      "$dir/invent" next "$p/policy.vm" <"$p/request$k" | cmp - "$p/step$k"
    done
    if test "$(cat "$p/pick")" != 0; then
      (cd "$p"; bill new | cmp - bill)
      cat "$p/pair" old/bill "$p/bill" | "$bin/judge" price | cmp - "$p/result"
    fi
  done
  for lane in old rule*; do
    id=$(cat "$lane/code")
    "$bin/proof" check "$id" <"$lane/cert/language.egp3"
    "$bin/egv" "$lane/cert/language.egp3" | cmp - "$lane/cert/egp.pass"
    "$bin/kernel" --verify-v2 "$lane/cert/language.omev2" --no-axioms | cmp - "$lane/cert/kernel.pass"
    "$bin/omkt" decode "$lane/model" <"$lane/packet" | cmp - "$lane/test.ml"
    "$bin/omcheck" audit test.orig "$lane/model" <"$lane/test.ml" | cmp - "$lane/audit"
    "$bin/solve" forward "$id" 1200 <unseen.q | cmp - "$lane/A"
    cat unseen "$lane/A" "$lane/B" | "$bin/referee" paired "$id" 1200 | cmp - "$lane/review"
  done
  echo "PASS $shard $(hash final.sha256)"
}
fixed
case "$phase" in
  plan) plan ;;
  gate) gate ;;
  verify) verify ;;
  play-m0|play-m1|play-m2|play-c1|play-c2) cd "$now"; run_program "${phase#play-}" ;;
  *) exit 2 ;;
esac
