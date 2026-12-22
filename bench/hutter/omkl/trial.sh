#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Local reproduction only. Shell moves files, invokes native tools and compares results.
# All learning, probabilities, selection and gain calculations execute in seeded Omega.
set -euo pipefail
export LC_ALL=C
src=$(cd "$(dirname "$0")" && pwd)
phase=${1:?build, fit, select, freeze, test or index}
work=${2:?fresh trial directory}
corpus=$(realpath "${3:-$HOME/datasets/hutter/enwik9}")
mkdir -p "$work"
cd "$work"
run() { timeout 100s "./$@"; }
check_hash() {
  echo "$2  $1" | sha256sum -c - > /dev/null
}
start_phase() {
  test ! -e "$1.begin" || { echo "Preserving earlier $1 run" >&2; exit 2; }
  mkdir "$1.begin"
}
slice() {
  timeout 30s dd if="$corpus" bs=1000000 skip="$2" count="$3" status=none >"$1.raw"
  check_hash "$1.raw" "$4"
  cat base.b "$1.raw" | run omkl record >"$1.ml"
  run omkl run <"$1.ml" | cmp - "$1.raw"
}
fit() {
  local id=$1
  shift
  timeout 90s /usr/bin/time -f '%e %M' -o "$id.fit.time" ./omkt fit "$@" <discovery.ml >"$id.model" 2>"$id.fit"
  run omkt basis "$id.model" >"$id.b"
  run omkm apply "$id.b" <discovery.ml >"$id.train.ml" 2>"$id.transfer"
  run omcheck fit "$id.model" <"$id.train.ml" >"$id.check"
  run omcheck verify discovery.ml <"$id.train.ml" >>"$id.check"
  run omkm verify discovery.ml <"$id.train.ml" >>"$id.check"
  run omkl run <"$id.train.ml" | cmp - discovery.raw
  run omkl source <"$id.b" >"$id.rules"
  tail -1 "$id.fit"
}
send_checked() {
  local d=$1 id=$2 stem=$1.$2
  timeout 95s /usr/bin/time -f '%e %M' -o "$stem.send.time" ./omkt send "$id.model" <"$d.ml" >"$stem.packet" 2>"$stem.log"
  timeout 95s /usr/bin/time -f '%e %M' -o "$stem.receive.time" ./omkt decode "$id.model" <"$stem.packet" >"$stem.ml"
  run omcheck audit "$d.ml" "$id.model" <"$stem.ml" >"$stem.audit"
  run omkm verify "$d.ml" <"$stem.ml" >"$stem.inverse"
  run omkl run <"$stem.ml" | cmp - "$d.raw"
  # Compare model cost, loss, total, program and grammar lengths, branch counts,
  # false positives, false negatives and the VM dispatch count.
  tail -1 "$stem.log" | cut -f3-5,8-13 >"$stem.terms"
  tail -1 "$stem.audit" | cut -f2- | cmp - "$stem.terms"
  test "$(tail -1 "$stem.log" | cut -f2)" = "$(wc -c <"$d.raw")"
  test "$(tail -1 "$stem.log" | cut -f6)" = "$(wc -c <"$stem.packet")"
  test "$(tail -1 "$stem.log" | cut -f7)" = "$(cat "$id.model" "$stem.packet" | wc -c)"
  tail -1 "$stem.log" >"$stem.score"
}
gain() {
  local a=$1 b=$2 dest=$3
  test "$(cut -f2 "$a.score")" = "$(cut -f2 "$b.score")"
  run turing_score bits "$(cut -f3 "$a.score")" "$(cut -f4 "$a.score")" \
    "$(cut -f3 "$b.score")" "$(cut -f4 "$b.score")" "$(cut -f2 "$a.score")" >"$dest"
}
selected() { tail -1 "$1.selection" | cut -f2; }
if [ "$phase" = build ]; then
  start_phase build
  export OMC=$(realpath "${OMC:-$HOME/.local/bin/omc}")
  check_hash "$OMC" 7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7
  check_hash "$src/TURING-PROFILE.md" 9b3faaad695135f7cc5e5687d21d8000790cb31239e651255940e2eb25b89ef7
  check_hash "$src/wiki.omkl" 35fb30752b273fd96a7fe7c2ec7b6f93887956a0605d2d1f895b32d399615b0a
  OUT_DIR=. "$src/build.sh" >binaries.sha256
  for f in *.build.om; do timeout 8s omega-inspector scan "$f" --strict --json >"$f.scan"; done
  run turing_score self-test >self-test
  grep 'SELF_TEST PASS 8/8' self-test
  run omkl build <"$src/policy.omkl" >s0
  check_hash s0 30c50f9c562a34abfc69ba67a26150fcb2298f05117fc8599e3a3c11172fdea8
  run omkl teach <"$src/wiki.omkl" >base.b
  sha256sum *.build.om "$src"/{TURING-PROFILE.md,wiki.omkl,policy.omkl,trial.sh,build.sh} >sources.sha256
  echo BUILD_PASS
  exit 0
fi
sha256sum -c binaries.sha256 > /dev/null
sha256sum -c sources.sha256 > /dev/null
if [ "$phase" = fit ]; then
  start_phase fit
  slice discovery 0 10 5985c81c39d927ae0e169625790ca4d9e7d1531270c8b09ad73176a375bb3d97
  run omkm propose s0 <discovery.ml >s1 2>proposal.log
  check_hash s1 7fdee01d4a15f98a03ad98775d7b8a5ef843872c10068f355f1a53f788ff582f
  run omkl source <s1 >s1.source
  fit b tree
  fit u uniform
  fit g global
  fit 0 s0 1
  fit 1 s0 4
  fit 2 s0 12
  fit 3 s1 1
  fit 4 s1 4
  fit 5 s1 12
  sha256sum s0 s1 *.model *.b *.fit discovery.ml >fitted.sha256
  echo FIT_PASS
  exit 0
fi
sha256sum -c fitted.sha256 > /dev/null
if [ "$phase" = select ]; then
  start_phase selection
  slice validate 30 2 0b7e9059bf2f09208e1c2b54902ab1cbeae736bc2e3b4c3d9933e2dfc0bc73c4
  costs=()
  for id in 0 1 2 3 4 5; do
    send_checked validate "$id"
    costs+=("$(cut -f5 "validate.$id.score")")
  done
  for arm in active random; do
    run omselect "$arm" "${costs[@]}" >"$arm.selection"
    id=$(selected "$arm")
    test "$id" -ge 0 && test "$id" -lt 6
    cp "$id.model" "frozen_${arm}_rule_v1"
    tail -1 "$arm.selection"
  done
  sha256sum *.selection frozen_* validate.*.score >selected.sha256
  echo SELECT_PASS
  exit 0
fi
sha256sum -c selected.sha256 > /dev/null
a=$(selected active)
r=$(selected random)
cmp "$a.model" frozen_active_rule_v1
cmp "$r.model" frozen_random_rule_v1
unique=("$a")
if [ "$r" != "$a" ]; then unique+=("$r"); fi
if [ "$phase" = freeze ]; then
  start_phase freeze
  run omselect noise >null.raw
  { cat "$src/wiki.omkl"; run omselect literal; } | run omkl build >null.ml
  run omkl run <null.ml | cmp - null.raw
  send_checked null u
  for id in "${unique[@]}"; do
    send_checked null "$id"
    gain null.u "null.$id" "null.$id.gain"
    grep '^T_ideal_ub=-' "null.$id.gain"
  done
  sha256sum *.sha256 *.selection frozen_* null.*.score null.*.gain self-test >freeze.manifest
  sha256sum freeze.manifest >freeze.sha256
  echo FREEZE_PASS
  exit 0
fi
sha256sum -c freeze.sha256 > /dev/null
sha256sum -c freeze.manifest > /dev/null
if [ "$phase" = test ]; then
  start_phase sealed
  slice sealed 777 10 4711f4db11de51930971cc7851f8e581dc3f399fe86d16fff533a501b996a2e4
  for id in b u g "${unique[@]}"; do
    send_checked sealed "$id"
    cat "sealed.$id.score"
  done
  for id in "${unique[@]}"; do
    for base in b u g; do
      gain "sealed.$base" "sealed.$id" "sealed.$id.vs.$base.gain"
    done
  done
  gain "sealed.$r" "sealed.$a" active.vs.random.gain
  # The fallback transmits the fitted baseline plus 10,000,000 memorized bytes.
  lb=$(cut -f3 sealed.b.score)
  db=$(cut -f4 sealed.b.score)
  run turing_score bits "$lb" "$db" "$((lb + 80000000))" "$db" 10000000 >memorizer.gain
  grep '^T_ideal_ub=-80000000000000$' memorizer.gain
  sha256sum sealed.*.score sealed.*.audit sealed.*.packet sealed.*.gain memorizer.gain active.vs.random.gain >sealed.sha256
  echo SEALED_PASS
  exit 0
fi
if [ "$phase" = index ]; then
  sha256sum -c sealed.sha256 > /dev/null
  start_phase indexed
  for id in b "${unique[@]}"; do
    run omkl pack <"sealed.$id.ml" >"sealed.$id.z"
    run omkl unpack <"sealed.$id.z" | cmp - "sealed.$id.ml"
    run omkl sections <"sealed.$id.z" >"sealed.$id.sections"
    wc -c "sealed.$id.z"
  done
  echo INDEX_PASS
  exit 0
fi
exit 2
