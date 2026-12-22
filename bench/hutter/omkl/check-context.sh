#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Build once per test. Keep the large encode and decode under separate time limits.
set -euo pipefail
set -C
export LC_ALL=C
here=$(cd "$(dirname "$0")" && pwd)
out=$(realpath -m "${1:?new scratch directory}")
input=${2:-}
if test -n "$input"; then input=$(realpath "$input"); fi
mkdir "$out"
cd "$out"
OUT_DIR=. timeout 25 "$here/build.sh" context >binaries.sha256
timeout 10 omega-inspector scan context.build.om --strict --json >context.scan
: >empty
printf '\000\377\200\010\r\n<>%s' '[[Category:A]]' >binary
{
  cat "$here/transform.omkl" "$here/wiki.omkl"
  dd if=/dev/zero bs=8192 count=1 status=none
} >mixed
for s in empty binary mixed; do
  timeout 10 ./context e <"$s" >"$s.arc"
  timeout 10 ./context d <"$s.arc" | cmp - "$s"
done
head -c -1 mixed.arc >short
{ cat mixed.arc; printf '\000'; } >tail
{ printf '!'; tail -c +2 mixed.arc; } >magic
{ head -c 8 mixed.arc; printf '\000\000\000\000'; tail -c +13 mixed.arc; } >sum
{ head -c 16 mixed.arc; printf '\377\377\377\377'; tail -c +21 mixed.arc; } >size
check_bad() {
  local r=0
  timeout 10 ./context d <"$1" >"$1.out" || r=$?
  test "$r" = "$2"
  test ! -s "$1.out"
  printf '%s\t%s\n' "$1" "$r" >>negative.tsv
}
check_bad short 5
check_bad tail 13
check_bad magic 15
check_bad size 15
check_bad sum 18
echo 'PASS empty, binary, mixed, five damaged records, zero output on rejection'
if test -n "$input"; then
  test "$(sha256sum "$input"|cut -d' ' -f1)" = 5985c81c39d927ae0e169625790ca4d9e7d1531270c8b09ad73176a375bb3d97
  timeout 115 ./context e <"$input" >m10.arc
  test "$(wc -c <m10.arc)" = 1928569
  test "$(sha256sum m10.arc|cut -d' ' -f1)" = 24f86b095e7d7ccfc861b01654fd1c736211fc73e88a40f94ce1980570ae1d2d
  echo 'PASS exact m10 archive. Check the inverse in a second command.'
fi
