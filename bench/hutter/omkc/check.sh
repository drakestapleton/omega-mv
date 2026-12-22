#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Pass the compiled OMAC executable and article.pol. All fixtures are local.
set -euo pipefail
exe=$(realpath "$1")
pol=$(realpath "$2")
scratch=$(mktemp -d)
cd "$scratch"
echo "Test directory $scratch"
printf "[[Category:Test]] {{cite|date=June 1969}} OMEGA\n%.0s" {1..256} >short
for i in {0..255}; do printf '%b' "\\$(printf '%03o' "$i")"; done >>short
# Include all byte values and cross the causal mining threshold.
for k in {1..16}; do cat short; done >long
for name in short long; do
  timeout 30s "$exe" e "$pol" <"$name" >"$name.arc"
  timeout 30s "$exe" d <"$name.arc" | cmp - "$name"
  echo "$name round trip PASS"
done
for action in truncate append magic crc policy; do
  cp short.arc mutant
  case "$action" in
    truncate) truncate -s -1 mutant ;;
    append) printf X >>mutant ;;
    magic) printf X | dd of=mutant conv=notrunc status=none ;;
    crc) printf '\0\0\0\0' | dd of=mutant bs=1 seek=8 conv=notrunc status=none ;;
    policy) printf X | dd of=mutant bs=1 seek=24 conv=notrunc status=none ;;
  esac
  rc=0
  timeout 30s "$exe" d <mutant >decoded || rc=$?
  test ! -s decoded
  case "$action:$rc" in
    truncate:5|append:13|magic:15|crc:18|policy:15) echo "$action rejected rc=$rc" ;;
    *) echo "FAIL $action rc=$rc"; exit 1 ;;
  esac
done
