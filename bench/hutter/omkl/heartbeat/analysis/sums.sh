#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Read-only tables over complete, locally replayed experiments.
set -euo pipefail
set -C
export LC_ALL=C
here=$(cd "$(dirname "$0")" && pwd)
six=$(realpath "${1:?six-generation run}")
study=$(realpath "${2:?discovery comparison}")
out=$(realpath -m "${3:?fresh output directory}")
omc=$(realpath "${OMC:-$HOME/.local/bin/omc}")
test "$(sha256sum "$omc" | cut -d' ' -f1)" = 7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7
mkdir "$out"
cd "$out"
for u in partitions account; do
  { sed '/^fn /,$d' "$here/../common.om"
    sed '1d;/^fn /,$d' "$here/$u.om"
    sed -n '/^fn /,$p' "$here/../common.om"
    sed -n '/^fn /,$p' "$here/$u.om"
  } >"$u.unit.om"
  timeout 20 "$omc" <"$u.unit.om" >"$u"
  chmod +x "$u"
  timeout 10 omega-inspector scan "$u.unit.om" --strict --json >"$u.scan"
done
inputs=()
for g in $(seq 1 20); do
  path="$six/$g"
  if test "$g" -gt 6; then path="$study/run$g/1"; fi
  (cd "$path";sha256sum --quiet -c final.sha256)
  inputs+=("$path/"{awake,unseen,stretch})
done
./partitions "${inputs[@]}" >populations
rc=0
./partitions "${inputs[@]:0:3}" "${inputs[@]:0:3}" >/dev/null || rc=$?
test "$rc" = 78
for g in 1 2 3 4 5 6; do
  (
    cd "$six/$g"
    base=origin
    if test "$g" = 1; then base=old; fi
    for lane in "$base" "$(cat active)"; do
      cat "$lane/bill" "$lane/depth0" "$lane/depth9.strict" "$lane/depth10.strict"
      stat -c%s "$lane/answer.p"
    done
    tail -1 selection | cut -f2-3
  ) >>deployed.src
done
./account roll <deployed.src >deployed.tsv
# Per policy, sum the interpreter steps for every request, actual solver
# work and once per block the synthesis cost of the relevant fit.
project() {
  local p=$1 begin=$2 end=$3 folder name id
  case "$p" in
    m0) echo 0 ;;
    m1|m2) tail -1 "$study/fit${p#?}/learn.fit" | cut -f3 ;;
    c1|c2) tail -1 "$study/fit${p#?}/control.fit" | cut -f3 ;;
    *) exit 1 ;;
  esac
  for g in $(seq "$begin" "$end"); do
    folder="$study/run$g/1/$p"
    id=$(cat "$folder/pick")
    echo "$id"
    cut -f2,3 "$folder/selection"
    cut -f5 "$folder/trace"
    if test "$id" != 0; then
      name="$folder/result"
      tail -1 "$name" | cut -f2
      head -2 "$name" | cut -f5
      head -2 "$name" | cut -f8
    fi
  done
}
for b in 1 2; do
  names=(m0 c1 m1)
  if test "$b" = 2; then names+=(c2 m2); fi
  for p in "${names[@]}"; do
    project "$p" "$((7*b))" "$((7*b+6))" >"$b.$p.src"
    { printf '%s\t%s\t' "$b" "$p"; ./account report <"$b.$p.src"; } >>strategies.tsv
  done
done
sha256sum *.tsv populations *.src >tables.sha256
tail -1 populations
tail -1 deployed.tsv
cat strategies.tsv
