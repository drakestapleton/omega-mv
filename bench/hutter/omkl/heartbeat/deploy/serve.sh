#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# The loaded programs never receive files with solutions, only public queries.
# The audit path sees witnesses separately. Use a new root for every freeze.
set -euo pipefail
set -C
export LC_ALL=C
dir=$(cd "$(dirname "$0")" && pwd)
bin=$(realpath "${1:?registered referee}")
root=$(realpath -m "${2:?new service directory}")
phase=${3:?lock, serve, replay or sum}
cpu=${CYCLE_CPU:-19}
source "$dir/paired.sh"
(cd "$bin";sha256sum --quiet -c fixed.sha256)
(cd "$dir";sha256sum --quiet -c fixed.sha256)
cmp "$bin/fixed.sha256" "$dir/referee.sha256"
fixed="$root/fixed"
bundle() {
  local p=$1 folder="$life/$1/6" a target="$fixed/$1" j
  a=$(cat "$folder/active")
  mkdir -p "$target/state"
  (cd "$target/state"
   cp "$folder/$a/"{model,code,256.ck,memory} .
   cp "$folder/$a/cert/"language.{egp3,evp,omev2} .
   cp "$folder/"{history,meta,dead,refusals} .
   for j in {1..6}; do cp "$life/$p/$j/discovery" "record$j";done
   if test "$p" = m1;then cp "$study/fit1/training" .; fi
   manifest bundle.sha256
   cat * | wc -c >../bytes
   "$bin/omkt" basis model | cmp - "$folder/$a/lang.b"
   "$bin/ledger" verify refusals "$bin/root408" | cmp - "$folder/ledger.checked"
  )
  cp "$folder/$a/"{index,lang.b,0.ck,32.ck,128.ck} "$target/"
  "$bin/certify.sh" "$(cat "$target/state/code")" "$target/check"
  for file in language.{egp3,evp,omev2};do cmp "$target/state/$file" "$target/check/$file";done
  cmp "$folder/live" "$target/state/code"
  if test "$p" = m1; then
    for arm in m0 c1 m2;do
      other="$life/$arm/6"
      for file in code model 256.ck lang.b;do
        cmp "$folder/$a/$file" "$other/$(cat "$other/active")/$file"
      done
    done
  fi
}
lock() {
  local six study life g f p
  six=$(realpath "$1")
  study=$(realpath "$2")
  life=$(realpath "$3")
  mkdir "$root"
  mkdir "$fixed"
  cd "$fixed"
  hash "$dir/fixed.sha256" >tools
  cp "$life/base/6/base.b" .
  mkdir prior
  for g in {1..20}; do
    f="$study/run$g/1"
    if test "$g" -le 6;then f="$six/$g";fi
    (cd "$f"; sha256sum --quiet -c final.sha256)
    cp "$f/public" "prior/$g.a"
    cp "$f/unseen.q" "prior/$g.b"
    cp "$f/stretch.q" "prior/$g.c"
    if test "$g" -ge 14; then cat "prior/$g."{a,b,c} >"past$g";fi
  done
  (cd "$study/fit1";sha256sum --quiet -c fit.sha256)
  for g in {1..6};do
    for p in base m1 m0 c1 m2;do
      (cd "$life/$p/$g";sha256sum --quiet -c final.sha256)
      printf '%s\t%s\t%s\n' "$g" "$p" "$(hash "$life/$p/$g/final.sha256")" >>parents
    done
    n=$((g+20))
    cp "$life/base/$g/public" "prior/$n.a"
    cp "$life/base/$g/unseen.q" "prior/$n.b"
    cp "$life/base/$g/stretch.q" "prior/$n.c"
  done
  bundle base
  bundle m1
  cmp base.b base/lang.b
  test "$(cat base/state/code)" = 1
  test "$(cat m1/state/code)" != 1
  manifest frozen.sha256
  sha256sum frozen.sha256
  chmod -R a-w .
}
guard() {
  (cd "$fixed";sha256sum --quiet -c frozen.sha256)
  test "$(hash "$dir/fixed.sha256")" = "$(cat "$fixed/tools")"
}
draw() {
  local seed=$1
  "$dir/reserve" "$kind" "$seed" "$depth" 65536 "$g" "$fixed/past$g"
}
audit() {
  "$bin/world" witness <unseen | cmp - unseen
  "$bin/world" tasks <unseen | cmp - unseen.q
  "$dir/reserve" audit 0 0 0 0 "$fixed/past$g" <unseen.q
  draw "$(cat seed)" | cmp - unseen
}
lane() {
  local p=$1 state="$fixed/$1/state" code k m model
  code=$(cat "$state/code")
  model="$state/model"
  mkdir "$p"
  (cd "$state";sha256sum --quiet -c bundle.sha256)
  "$bin/egv" "$state/language.egp3" >"$p/egv"
  "$bin/kernel" --verify-v2 "$state/language.omev2" --no-axioms >"$p/ev"
  grep -q '^OMEV02_KERNEL_V2_PASS .*axiom_mask=0 declared_axioms=NONE' "$p/ev"
  measure "$p/forward.time" "$bin/solve" forward "$code" 1200 <unseen.q >"$p/A"
  raw plans "$p/A" "$p/answer"
  transmit "$fixed/$p/lang.b" "$p/answer" "$p/answer"
  deliver 65536 "$p/answer" unseen.q
  measure "$p/reverse.time" "$bin/solve" reverse 1 1200 <"$p/answer.delivery" >"$p/B"
  cat unseen "$p/A" "$p/B" | "$bin/referee" paired "$code" 1200 >"$p/review"
  for k in "$depth" "$((depth+1))" 0;do
    "$bin/referee" stats "$k" <"$p/review" >"$p/depth$k"
  done
  transmit "$fixed/$p/lang.b" question "$p/question"
  "$bin/render" tokens "$code" <"$p/question.p" >"$p/held.tok"
  test "$(size "$p/held.tok")" = 1572865
  for m in 0 32 128 256;do
    modelpath="$fixed/$p/$m.ck"
    if test "$m" = 256;then modelpath="$state/256.ck"; fi
    measure "$p/$m.time" "$bin/hscore" eval "$modelpath" "$p/held.tok" 2048 >>"$p/learning"
  done
  "$bin/omkm" apply "$fixed/$p/lang.b" <test.orig >"$p/assembled" 2>"$p/assembly"
  measure "$p/write.time" "$bin/omkt" send "$model" <"$p/assembled" >"$p/packet" 2>"$p/send"
  measure "$p/read.time" "$bin/omkt" decode "$model" <"$p/packet" >"$p/test.ml"
  cmp "$p/assembled" "$p/test.ml"
  "$bin/omcheck" audit test.orig "$model" <"$p/test.ml" >"$p/audit"
  tail -1 "$p/send" >"$p/score"
  tail -1 "$p/audit" | cut -f2- | cmp - <(cut -f3-5,8-13 "$p/score")
  "$bin/omkl" run <"$p/test.ml" | cmp - canonical
  test "$(cut -f2 "$p/score")" = "$(size canonical)"
  test "$(cut -f6 "$p/score")" = "$(size "$p/packet")"
  test "$(cut -f3 "$p/score")" = "$((8*$(size "$model")))"
}
timing() {
  local order p
  for order in 'base m1' 'm1 base' 'm1 base' 'base m1';do
    for p in $order;do
      timeout 10 taskset -c "$cpu" "$bin/solve" forward "$(cat "$fixed/$p/state/code")" 1200 time \
        <unseen.q 2>>"$p/timing" | cmp - "$p/A"
    done
  done
  cat base/timing m1/timing | "$bin/judge" ns >speed
}
price() {
  local p=$1 line=1
  if test "$p" = m1;then line=2;fi
  cat "$p/depth$depth" "$p/depth$((depth+1))"
  printf '%s\t%s\t%s\t%s\t%s\n' "$(size "$p/packet")" "$(cut -f4 "$p/score")" \
    "$(( $(cut -f13 "$p/score") + $(tail -1 "$p/assembly"|cut -f6) ))" \
    "$(cat test.orig "$p/test.ml" "$p/answer.orig" "$p/answer.ml" "$p/A" "$p/B" "$p/answer.p" | wc -c)" \
    "$(size "$p/answer.p")"
  sed -n "${line}p" speed |cut -f3,4
  tail -2 "$p/learning" |cut -f4,5
  cat churn
}
serve() {
  local p
  mkdir "$where"
  cd "$where"
  hash "$fixed/frozen.sha256" >parent
  "$bin/world" nonce </dev/urandom >seed
  draw "$(cat seed)" >unseen
  "$bin/world" tasks <unseen >unseen.q
  audit
  cp "$fixed/base.b" .
  raw truth unseen test
  raw prompts unseen question
  "$bin/omkl" run <test.orig >canonical
  for p in base m1;do lane "$p";done
  cmp base/B m1/B
  cat base/review m1/review | "$bin/referee" churn >churn
  cat base/learning m1/learning | "$bin/judge" learning >learning
  timing
  for p in base m1;do price "$p" >"$p/row";done
  manifest final.sha256
  chmod -R a-w .
}
replay() {
  local p code
  cd "$where"
  sha256sum --quiet -c final.sha256
  test "$(hash "$fixed/frozen.sha256")" = "$(cat parent)"
  audit
  for p in base m1;do
    code=$(cat "$fixed/$p/state/code")
    "$bin/solve" forward "$code" 1200 <unseen.q | cmp - "$p/A"
    "$bin/solve" reverse 1 1200 <unseen.q | cmp - "$p/B"
    cat unseen "$p/A" "$p/B" | "$bin/referee" paired "$code" 1200 | cmp - "$p/review"
    "$bin/omkt" decode "$fixed/$p/state/model" <"$p/packet" | cmp - "$p/test.ml"
    "$bin/omcheck" audit test.orig "$fixed/$p/state/model" <"$p/test.ml" | cmp - "$p/audit"
    price "$p" | cmp - "$p/row"
  done
  cat base/review m1/review | "$bin/referee" churn | cmp - churn
  cat base/timing m1/timing | "$bin/judge" ns | cmp - speed
  echo "PASS $g $kind $(hash final.sha256)"
}
summary() {
  local inputs=() p g kind
  for g in {1..26};do inputs+=("$fixed/prior/$g."{a,b,c});done
  for g in {14..20};do
    for kind in gate stretch;do
      (cd "$root/$kind$g"; sha256sum --quiet -c final.sha256)
      inputs+=("$root/$kind$g/unseen.q")
    done
  done
  "$dir/cohorts" "${inputs[@]}"
  for kind in gate stretch;do
    for p in base m1;do
      printf '%s\t%s\t' "$kind" "$p"
      { cat "$fixed/$p/bytes";size "$fixed/$p/index"
        for g in {14..20};do cat "$root/$kind$g/$p/row";done
      } | "$dir/invoice"
    done
  done
}
if test "$phase" = lock;then
  lock "$4" "$5" "$6"
  exit 0
fi
guard
if test "$phase" = sum; then summary; exit 0;fi
g=$4
[[ "$g" =~ ^(1[4-9]|20)$ ]]
for kind in gate stretch;do
  depth=7
  if test "$kind" = stretch;then depth=9;fi
  where="$root/$kind$g"
  case "$phase" in
    serve) (serve) ;;
    replay) (replay) ;;
    *) exit 1 ;;
  esac
done
guard
