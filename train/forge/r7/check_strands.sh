#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Run from the repository root with the unified candidate and standalone omgc.
set -eu
omc=${1:?omc}
omgc=${2:?omgc}
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
cat si/directives/om2.om gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om gpu/tile/ir.om gpu/tile/omg_strand.om train/forge/r7/strand_cases.om | "$omc" > "$d/fixture"
chmod 700 "$d/fixture"
for encoding in 0 1; do
  for mode in 0 1 2 3 4 5 6 7 8; do
    "$d/fixture" "$encoding" "$mode" > "$d/in"
    case "$mode" in
      0|5)
        for format in '' --hex; do
          "$omgc" --hxp $format < "$d/in" > "$d/reference"
          "$omc" $format < "$d/in" > "$d/result"
          test -s "$d/reference"
          cmp "$d/reference" "$d/result"
        done ;;
      *)
        expected=61
        if [ "$mode" = 7 ]; then expected=72; fi
        a=0 b=0
        "$omgc" --hxp < "$d/in" > "$d/reference" 2>"$d/standalone.err" || a=$?
        "$omc" --out "$d/out" --cert "$d/cert" --hxp "$d/hxp" < "$d/in" > "$d/result" 2>"$d/unified.err" || b=$?
        if [ "$a" != "$expected" ] || [ "$b" != "$expected" ]; then
          echo "case $mode encoding $encoding expected $expected omgc=$a omc=$b" >&2
          exit 1
        fi
        test ! -s "$d/result" && test ! -s "$d/reference" || exit 1
        for f in out cert hxp; do test ! -e "$d/$f"; done ;;
    esac
  done
done
echo 'PASS 8 HXP comparisons and 14 rejections with no artifacts'
