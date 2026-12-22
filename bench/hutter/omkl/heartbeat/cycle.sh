#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Run one phase at a time. All learning, search, execution, receipt checks,
# tokenization, pricing and accept/reject decisions run in seeded Omega.
set -euo pipefail
set -C
export LC_ALL=C
bin=$(cd "$(dirname "$0")" && pwd)
phase=${1:?init, wake, freeze, gate, sleep or verify}
root=$(realpath -m "${2:?isolated new run directory}")
gen=${3:-1}
cpu=${CYCLE_CPU:-19}
(cd "$bin"; sha256sum --quiet -c fixed.sha256)
size() { stat -c%s "$1"; }
hash() { sha256sum "$1" | cut -d' ' -f1; }
measure() {
  local path=$1
  shift
  timeout 40 /usr/bin/time -f '%e %U %S %M' -o "$path" taskset -c "$cpu" "$@"
}
# Freeze contents before the referee draws a seed. Time files are retained
# with the trial but are never used to rerank candidates.
manifest() {
  local name=$1
  find . -type f ! -name "$name" -print0 | sort -z | xargs -0 sha256sum >"$name"
  sha256sum --quiet -c "$name"
}
seal() {
  sha256sum --quiet -c "$1"
  test "$(hash "$bin/fixed.sha256")" = "$(cat "$root/0/fixed")"
}
if test "$phase" = init; then
  mkdir "$root"
  cd "$root"
  mkdir 0
  cd 0
  hash "$bin/fixed.sha256" >fixed
  printf '1\n' >live
  case "$gen" in
    dev) printf 'dev\n' >mode ;;
    1) printf 'trial\n' >mode ;;
    *) exit 2 ;;
  esac
  : >dead
  : >meta
  : >recall
  : >history
  "$bin/ledger" init refusals >ledger.init
  "$bin/ledger" verify refusals "$bin/root408" >ledger.checked
  "$bin/world" protect 4352 3 192 1 >protected
  "$bin/world" tasks <protected >protected.q
  "$bin/turing_score" self-test >turing.checked
  manifest final.sha256
  chmod -R a-w "$root/0"
  exit 0
fi
[[ "$gen" =~ ^[1-6]$ ]]
prev="$root/$((gen-1))"
now="$root/$gen"
(cd "$prev";seal final.sha256)
parent=$(cat "$prev/live")
shard=$gen
if test "$(cat "$root/0/mode")" = dev; then shard=21; fi
raw() {
  local mode=$1 input=$2 out=$3
  { cat base.b
    "$bin/render" "$mode" <"$input"
  } | "$bin/omkl" extend >"$out.orig"
}
transmit() {
  local basis=$1 raw=$2 out=$3
  "$bin/omkm" apply "$basis" <"$raw.orig" >"$out.ml" 2>"$out.apply"
  "$bin/omcheck" verify "$raw.orig" <"$out.ml" >"$out.valid"
  "$bin/omkl" packet <"$out.ml" >"$out.p"
  cat "$basis" "$out.p" | "$bin/omkl" join >"$out.joined"
  cmp "$out.ml" "$out.joined"
}
deliver() {
  local n=$1 stem=$2 public=$3
  "$bin/omkl" run <"$stem.joined" | "$bin/render" receive "$n" >"$stem.delivery"
  cmp "$stem.delivery" "$public"
}
wake() {
  mkdir "$now"
  cd "$now"
  hash "$prev/final.sha256" >parent.sha256
  printf '%s\n' "$parent" >parent
  "$bin/render" rules 1 "$gen" | "$bin/omkl" teach >base.b
  "$bin/render" rules "$parent" "$gen" | "$bin/omkl" teach >current.b
  if test "$gen" != 1; then
    old=$(cat "$prev/active")
    "$bin/cindex" 1536 "$((gen-1))" "language$parent" "$prev/history" \
      <"$prev/$old/index" >wake.recall
    cmp wake.recall "$prev/recall"
  else
    cp "$prev/recall" wake.recall
  fi
  sha256sum parent.sha256 parent current.b wake.recall >language.sha256
  if test "$shard" = 21; then echo 431 >wake.seed
  else "$bin/world" nonce </dev/urandom >wake.seed; fi
  "$bin/world" wake "$(cat wake.seed)" 5 1536 "$shard" >awake
  "$bin/world" witness <awake | cmp - awake
  "$bin/world" tasks <awake >public
  "$bin/solve" forward "$parent" 1200 <public >wake.A
  raw plans wake.A wake
  transmit current.b wake wake
  deliver 1536 wake public
  # Droid B reads the accepted message in the same basis. Its independent
  # reverse search always restricts itself to the three base operations.
  "$bin/solve" reverse 1 1200 <wake.delivery >wake.B
  cat awake wake.A wake.B | "$bin/referee" paired "$parent" 1200 >wake.review
  "$bin/referee" stats 0 <wake.review >wake.stats
  cat "$prev/history" wake.review >history
  sha256sum --quiet -c language.sha256
  raw truth awake train
  raw prompts awake prompt
  manifest wake.sha256
}
screen() {
  cat wake.review "$prev/dead" | "$bin/refactor" mine "$parent" wake.recall >menu
  read -r flag depth positive total ig <menu
  test "$flag" = frontier
  "$bin/turing_score" split "$positive" "$total" 1 >split
  grep -qx "ig_ub=$ig" split
  mkdir screen
  : >trials
  while read -r tag id rest; do
    if test "$tag" != try; then continue; fi
    "$bin/solve" forward "$id" 1200 <public >"screen/$id.A"
    "$bin/solve" reverse 1 1200 <public >"screen/$id.B"
    cmp "screen/$id.B" wake.B
    cat awake "screen/$id.A" "screen/$id.B" |
      "$bin/referee" paired "$id" 1200 >"screen/$id.review"
    { printf '%s\t' "$id"; "$bin/referee" stats 0 <"screen/$id.review"; } >>trials
  done <menu
  "$bin/refactor" select <trials >selection
  read -r tag winner rest <selection
  test "$tag" = winner
  printf '%s\n' "$winner" >candidate
  cat menu trials selection >discovery
}
# A vocabulary-free control can choose any permutation of the original
# alphabet on Wake. The selected order is fixed before the test draw.
order_control() {
  local k
  : >orders
  for k in 123 132 213 231 312 321; do
    "$bin/solve" order "$k" 1200 <public >"screen/$k.order"
    cat awake "screen/$k.order" wake.B | "$bin/referee" paired 1 1200 >"screen/$k.order.review"
    { printf '%s\t' "$k"; "$bin/referee" stats 0 <"screen/$k.order.review"; } >>orders
  done
  "$bin/refactor" order <orders >order.selection
}

train_arm() {
  local lane=$1 id=$2 j m
  mkdir "$lane"
  printf '%s\n' "$id" >"$lane/code"
  "$bin/render" rules "$id" "$gen" | "$bin/omkl" teach >"$lane/lang.b"
  "$bin/certify.sh" "$id" "$lane/cert"
  transmit "$lane/lang.b" train "$lane/train"
  "$bin/omkt" fit tree <"$lane/train.ml" >"$lane/model" 2>"$lane/fit"
  "$bin/omkt" basis "$lane/model" | cmp - "$lane/lang.b"
  "$bin/omcheck" fit "$lane/model" <"$lane/train.ml" >"$lane/fit.ok"
  transmit "$lane/lang.b" prompt "$lane/prompt"
  "$bin/render" tokens "$id" <"$lane/prompt.p" >"$lane/train.tok"
  test "$(size "$lane/train.tok")" = 36865
  cp initial.ck "$lane/0.ck"
  for pair in '0 32' '32 128' '128 256'; do
    read -r j m <<<"$pair"
    cp "$lane/$j.ck" "$lane/$m.ck"
    measure "$lane/$m.time" "$bin/ollm" train "$lane/$m.ck" "$lane/train.tok" "$m" "$m" >"$lane/$m.train"
    grep -q "^T $m " "$lane/$m.train"
  done
  # Re-index every prior Wake with this exact basis. No evaluation record
  # enters these packets or the search postings.
  : >"$lane/index"
  : >"$lane/memory"
  for ((j=1;j<=gen;j++)); do
    transmit "$lane/lang.b" "archive/$j" "$lane/past$j"
    deliver 1536 "$lane/past$j" "$root/$j/public"
    "$bin/render" index "$id" <"$lane/past$j.p" >>"$lane/index"
    cat "$lane/past$j.p" >>"$lane/memory"
  done
  "$bin/cindex" 1536 "$gen" "language$id" <"$lane/index" >"$lane/cortex"
}
freeze() {
  cd "$now"
  seal wake.sha256
  screen
  order_control
  mkdir archive
  for ((j=1;j<=gen;j++)); do raw plans "$root/$j/wake.A" "archive/$j"; done
  "$bin/ollm" init initial.ck 256 24 32 4 64 1 4 "$((4311+gen))" 256 2000 >initial
  train_arm old "$parent"
  train_arm new "$(cat candidate)"
  if test "$parent" != 1; then train_arm origin 1; fi
  cmp old/0.ck new/0.ck
  cmp old/lang.b current.b
  seal wake.sha256
  manifest freeze.sha256
}
evaluate_arm() {
  local lane=$1 id m j
  id=$(cat "$lane/code")
  "$bin/omkm" apply "$lane/lang.b" <test.orig >"$lane/assembled" 2>"$lane/assembly"
  measure "$lane/send.time" "$bin/omkt" send "$lane/model" <"$lane/assembled" \
    >"$lane/packet" 2>"$lane/send"
  tail -1 "$lane/send" >"$lane/score"
  measure "$lane/decode.time" "$bin/omkt" decode "$lane/model" <"$lane/packet" >"$lane/test.ml"
  cmp "$lane/assembled" "$lane/test.ml"
  "$bin/omcheck" audit test.orig "$lane/model" <"$lane/test.ml" >"$lane/audit"
  tail -1 "$lane/audit" | cut -f2-4,5-10 >"$lane/recount"
  cut -f3-5,8-13 "$lane/score" | cmp - "$lane/recount"
  "$bin/omkl" run <"$lane/test.ml" | cmp - canonical
  test "$(cut -f2 "$lane/score")" = "$(size canonical)"
  test "$(cut -f6 "$lane/score")" = "$(size "$lane/packet")"
  test "$(cut -f3 "$lane/score")" = "$((8*$(size "$lane/model")))"
  measure "$lane/forward.time" "$bin/solve" forward "$id" 1200 <unseen.q >"$lane/A"
  raw plans "$lane/A" "$lane/answer"
  transmit "$lane/lang.b" "$lane/answer" "$lane/answer"
  deliver 65536 "$lane/answer" unseen.q
  measure "$lane/reverse.time" "$bin/solve" reverse 1 1200 <"$lane/answer.delivery" >"$lane/B"
  cat unseen "$lane/A" "$lane/B" | "$bin/referee" paired "$id" 1200 >"$lane/review"
  for j in "$depth" "$((depth+1))" 0; do
    "$bin/referee" stats "$j" <"$lane/review" >"$lane/depth$j"
  done
  "$bin/solve" reverse "$id" 1200 <"$lane/answer.delivery" >"$lane/native.B"
  cat unseen "$lane/A" "$lane/native.B" | "$bin/referee" review "$id" 1200 >"$lane/native.review"
  "$bin/referee" stats 0 <"$lane/native.review" >"$lane/native.stats"
  for j in protected stretch; do
    "$bin/solve" forward "$id" 1200 <"$j.q" >"$lane/$j.A"
    "$bin/solve" reverse 1 1200 <"$j.q" >"$lane/$j.B"
    cat "$j" "$lane/$j.A" "$lane/$j.B" | "$bin/referee" paired "$id" 1200 >"$lane/$j.review"
  done
  for j in 9 10; do "$bin/referee" stats "$j" <"$lane/stretch.review" >"$lane/depth$j.strict"; done
  transmit "$lane/lang.b" question "$lane/question"
  "$bin/render" tokens "$id" <"$lane/question.p" >"$lane/held.tok"
  test "$(size "$lane/held.tok")" = 1572865
  : >"$lane/learning"
  for m in 0 32 128 256; do
    measure "$lane/$m.eval.time" "$bin/hscore" eval "$lane/$m.ck" "$lane/held.tok" 2048 >>"$lane/learning"
    test "$(tail -1 "$lane/learning" | cut -f1)" = "$m"
  done
}
bill() {
  local lane=$1 proposal=0 cost=0
  if test "$lane" = new; then
    proposal=$(size discovery)
    cost=$(tail -1 selection | cut -f3)
  fi
  cat "$lane/depth$depth" "$lane/depth$((depth+1))"
  # Model, packet, microbits, proof, matching weights, raw episodes,
  # compressed cache, prior ledger, search strategy + trials.
  printf '%s\t' "$(size "$lane/model")" "$(size "$lane/packet")" "$(cut -f4 "$lane/score")" \
    "$(size "$lane/cert/language.egp3")" "$(size "$lane/cert/language.evp")" \
    "$(size "$lane/cert/language.omev2")" "$(size "$lane/256.ck")" \
    "$(size history)" "$(size "$lane/memory")" "$(size prior)" "$proposal"
  # VM execution, histogram replay, verification reads, indexing, migration,
  # candidate replay, and matched training steps.
  printf '%s\t' "$(( $(cut -f13 "$lane/score") + $(tail -1 "$lane/assembly" | cut -f6) ))" "$(cut -f2 "$lane/fit.ok")" \
    "$(cat test.orig "$lane/test.ml" "$lane/answer.orig" "$lane/answer.ml" \
          "$lane/A" "$lane/B" "$lane/answer.p" | wc -c)" \
    "$(cut -f2 "$lane/cortex")" \
    "$(cat "$lane/index" "$lane"/past*.ml "$lane/train.ml" "$lane/train.tok" | wc -c)" "$cost"
  printf '256\n'
}
latency() {
  local order lane id
  for order in 'old new' 'new old' 'new old' 'old new'; do
    for lane in $order; do
      id=$(cat "$lane/code")
      taskset -c "$cpu" "$bin/solve" forward "$id" 1200 time <unseen.q \
        2>>"$lane/timing" | cmp - "$lane/A"
    done
  done
  cat old/timing new/timing | "$bin/judge" ns >speed
}
# Identical observation set under unchanged base and ordering alone.
# These results stay outside proposal selection and the lineage decision.
comparators() {
  local k order
  order=$(head -1 order.selection | cut -f2)
  "$bin/solve" order "$order" 1200 <unseen.q >order.A
  cat unseen order.A old/B | "$bin/referee" paired 1 1200 >order.review
  for k in "$depth" "$((depth+1))" 0; do
    "$bin/referee" stats "$k" <order.review >"order.depth$k"
  done
  "$bin/solve" order "$order" 1200 <stretch.q >order.stretch.A
  cat stretch order.stretch.A old/stretch.B | "$bin/referee" paired 1 1200 >order.stretch
  for k in 9 10; do
    "$bin/referee" stats "$k" <order.stretch >"order.depth$k.strict"
  done
  if test "$parent" != 1; then
    evaluate_arm origin
    cmp old/B origin/B
    bill origin >origin/bill
  fi
}

adjudicate() {
  cmp old/B new/B
  cat old/review new/review | "$bin/referee" churn >churn
  cat old/native.review new/native.review | "$bin/referee" churn >native.churn
  cat old/protected.review new/protected.review | "$bin/referee" protect >lost
  cat old/stretch.review new/stretch.review | "$bin/referee" churn >stretch.churn
  cat "$prev/dead" "$prev/refusals" "$prev/meta" >prior
  bill old >old/bill
  bill new >new/bill
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$parent" "$(cat candidate)" "$depth" "$(cat lost)" \
    "$(cut -f6 churn)" "$(tail -1 selection|cut -f2)" >pair
  cat pair old/bill new/bill | "$bin/judge" price >result
  "$bin/turing_score" bits "$((8*$(head -1 result | cut -f3)))" "$(cut -f4 old/score)" \
    "$((8*$(sed -n '2p' result | cut -f3)))" "$(cut -f4 new/score)" 65536 >gain
  grep -qx "T_ideal_ub=$(sed -n '3p' result | cut -f3)" gain
  cat old/learning new/learning | "$bin/judge" learning >learning
}
gate() {
  cd "$now"
  seal freeze.sha256
  depth=$(head -1 menu | cut -f2)
  cp "$root/0/"protected{,.q} .
  if test "$shard" = 21; then
    echo 446 >gate.seed
    echo 12 >stretch.seed
  else
    "$bin/world" nonce </dev/urandom >gate.seed
    "$bin/world" nonce </dev/urandom >stretch.seed
  fi
  "$bin/world" gate "$(cat gate.seed)" "$depth" 65536 "$shard" >unseen
  "$bin/world" stretch "$(cat stretch.seed)" 9 4096 "$shard" >stretch
  for j in unseen stretch; do
    "$bin/world" witness <"$j" | cmp - "$j"
    "$bin/world" tasks <"$j" >"$j.q"
  done
  raw truth unseen test
  raw prompts unseen question
  "$bin/omkl" run <test.orig >canonical
  evaluate_arm old
  evaluate_arm new
  latency
  adjudicate
  comparators
  seal freeze.sha256
  manifest gate.sha256
}
adopt() {
  cd "$now"
  seal gate.sha256
  local chosen why id sign
  id=$(cat candidate)
  read -r sign why chosen < <(tail -1 result)
  test "$sign" = decision
  cat "$prev/dead" >dead
  cat "$prev/refusals" >refusals
  if test "$why" = 0; then
    test "$chosen" = "$id"
    echo new >active
  else
    test "$chosen" = "$parent"
    echo old >active
    printf '%s\t%s\t%s\n' "$parent" "$id" "$why" >>dead
    "$bin/ledger" record-refusal refusals "$why" "$(hash gate.sha256)" "$gen" "$bin/root408" >refusal
    cat wake.review dead | "$bin/refactor" mine "$parent" wake.recall >retry
    grep -q "^blocked[[:space:]]$id[[:space:]]" retry
  fi
  printf '%s\n' "$chosen" >live
  "$bin/ledger" verify refusals "$bin/root408" >ledger.checked
  cat "$prev/meta" >meta
  { printf '%s\t%s\t%s\t%s\t' "$gen" "$parent" "$id" "$why"
    head -1 menu | cut -f2- | tr '\n' '\t'
    tail -1 selection | cut -f2- | tr '\n' '\t'
    sed -n '3p' result | cut -f2- | tr '\n' '\t'
    printf '%s\t%s\n' "$(hash gate.sha256)" "$(cat parent.sha256)"
  } >>meta
  local lane
  lane=$(cat active)
  # Commit exactly the shadow prepared with this generation of rules and
  # Wake-only training data. No input from the referee goes into the model.
  "$bin/cindex" 1536 "$gen" "language$chosen" <"$lane/index" | cmp - "$lane/cortex"
  "$bin/cindex" 1536 "$gen" "language$chosen" history <"$lane/index" >recall
  sha256sum "$lane/lang.b" "$lane/256.ck" "$lane/model" "$lane/memory" "$lane/index" \
    "$lane/cert/"language.* live active recall meta dead refusals >sleep.sha256
  seal gate.sha256
  manifest final.sha256
  chmod -R a-w "$now"
}
verify() {
  cd "$now"
  local lane id k w
  seal final.sha256
  test "$(hash "$prev/final.sha256")" = "$(cat parent.sha256)"
  for w in language wake freeze gate sleep; do seal "$w.sha256"; done
  "$bin/ledger" verify refusals "$bin/root408" | cmp - ledger.checked
  test "$parent" = "$(cat parent)"
  test "$(tail -1 result | cut -f3)" = "$(cat live)"
  depth=$(head -1 menu | cut -f2)
  "$bin/world" wake "$(cat wake.seed)" 5 1536 "$shard" | cmp - awake
  "$bin/world" gate "$(cat gate.seed)" "$depth" 65536 "$shard" | cmp - unseen
  "$bin/world" stretch "$(cat stretch.seed)" 9 4096 "$shard" | cmp - stretch
  "$bin/world" tasks <unseen | cmp - unseen.q
  "$bin/solve" forward "$parent" 1200 <public | cmp - wake.A
  "$bin/solve" reverse 1 1200 <public | cmp - wake.B
  cat awake wake.A wake.B | "$bin/referee" paired "$parent" 1200 | cmp - wake.review
  cat wake.review "$prev/dead" | "$bin/refactor" mine "$parent" wake.recall | cmp - menu
  "$bin/refactor" select <trials | cmp - selection
  "$bin/refactor" order <orders | cmp - order.selection
  "$bin/solve" order "$(head -1 order.selection | cut -f2)" 1200 <unseen.q | cmp - order.A
  local verifylanes="old new"
  if test "$parent" != 1; then verifylanes="old new origin"; fi
  for lane in $verifylanes; do
    id=$(cat "$lane/code")
    "$bin/render" rules "$id" "$gen" | "$bin/omkl" teach | cmp - "$lane/lang.b"
    "$bin/proof" check "$id" <"$lane/cert/language.egp3"
    "$bin/egv" "$lane/cert/language.egp3" | cmp - "$lane/cert/egp.pass"
    { cat "$bin/base.evp"; "$bin/proof" evp "$id"; } | cmp - "$lane/cert/language.evp"
    "$bin/kernel" --verify-v2 "$lane/cert/language.omev2" --no-axioms | cmp - "$lane/cert/kernel.pass"
    "$bin/omcheck" fit "$lane/model" <"$lane/train.ml" | cmp - "$lane/fit.ok"
    "$bin/omkt" decode "$lane/model" <"$lane/packet" | cmp - "$lane/test.ml"
    "$bin/omcheck" audit test.orig "$lane/model" <"$lane/test.ml" | cmp - "$lane/audit"
    "$bin/solve" forward "$id" 1200 <unseen.q | cmp - "$lane/A"
    "$bin/solve" reverse 1 1200 <unseen.q | cmp - "$lane/B"
    cat unseen "$lane/A" "$lane/B" | "$bin/referee" paired "$id" 1200 | cmp - "$lane/review"
    for k in "$depth" "$((depth+1))" 0; do
      "$bin/referee" stats "$k" <"$lane/review" | cmp - "$lane/depth$k"
    done
    "$bin/cindex" 1536 "$gen" "language$id" <"$lane/index" | cmp - "$lane/cortex"
    bill "$lane" | cmp - "$lane/bill"
  done
  cat pair old/bill new/bill | "$bin/judge" price | cmp - result
  cat old/learning new/learning | "$bin/judge" learning | cmp - learning
  cat old/timing new/timing | "$bin/judge" ns | cmp - speed
  echo "PASS generation $gen $(hash final.sha256)"
}
case "$phase" in
  wake) wake ;;
  freeze) freeze ;;
  gate) gate ;;
  sleep) adopt ;;
  verify) verify ;;
  *) exit 2 ;;
esac
