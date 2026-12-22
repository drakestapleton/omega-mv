#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -euo pipefail
set -C
export LC_ALL=C
d=$(cd "$(dirname "$0")" && pwd)
z=$(realpath "${1:?registered binary directory}")
train=$(realpath "${2:?first fit on the six generations}")
out=$(realpath -m "${3:?new test directory}")
mkdir "$out"
cd "$out"
(cd "$d"; sha256sum --quiet -c fixed.sha256)
(cd "$train"; sha256sum --quiet -c fit.sha256)
"$d/invent" learn <"$train/training" | cmp - "$train/learn.fit"
"$d/invent" control <"$train/training" | cmp - "$train/control.fit"
"$d/worlds" wake 431 5 1536 21 123 | cmp - <("$z/world" wake 431 5 1536 21)
for m in 123 132 213 231 312 321 0; do
  "$d/worlds" gate 741 5 65536 21 "$m" | "$z/world" witness >"check$m"
  test "$(wc -l <"check$m")" = 65537
done
test "$(sha256sum check* | cut -d' ' -f1 | sort -u | wc -l)" = 7
# One row, with label zero for an unseen outcome. The chooser has no
# access to an unbought score. It must query first, then abstain here.
printf '1\n1 800 1600000\n1213 213 0 100 40 1024\n' >header
{ cat header; echo 0; } >unknown
{ cat header; echo 1; echo '1213 820 1200000 0'; } >small
{ cat header; echo 1; echo '1213 920 1200000 0'; } >big
printf '1 0 0 48 1\n' >simple
"$d/invent" next simple <unknown | grep -q '^query[[:space:]]1213'
"$d/invent" next simple <small | grep -q '^stop[[:space:]]0[[:space:]]'
"$d/invent" next simple <big | grep -q '^stop[[:space:]]1213'
reject() {
  local rc=0 expected=$1
  shift
  "$@" >/dev/null || rc=$?
  test "$rc" = "$expected"
}
sed '3s/ 40 / 200 /' big >bad-count
sed '5s/ 0$/ 1/' big >leak
sed '5s/^1213/1312/' big >alien
reject 71 "$d/invent" next simple <bad-count
reject 72 "$d/invent" next simple <leak
reject 72 "$d/invent" next simple <alien
reject 73 "$d/invent" learn <unknown
printf '3 8 2 0 12\n' >outside
reject 76 "$d/invent" next outside <unknown
echo 'PASS seven distributions, identity, fit replay, query, stop, abstention and five rejected inputs'
