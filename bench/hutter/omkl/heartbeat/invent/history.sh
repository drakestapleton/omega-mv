#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Project only menus, disclosed Wake measurements and the admission log.
# A label of zero means untested. Never turn a screened alternative into
# a success. A failed gate has label two. A verified win has label one.
set -euo pipefail
export LC_ALL=C
header() {
  local file=$1 votes=$2
  read -r n a b wa wb rest <"$votes"
  test "$n" = 1536
  printf '%s\t%s\t%s\n' "$(grep -c '^try[[:space:]]' "$file")" "$a" "$((wa+wb))"
  grep '^try[[:space:]]' "$file" | cut -f2-7
}
feedback() {
  local table=$1 labels id n a b wa wb rest code
  labels=$(cat "$2")
  wc -l <"$table"
  while read -r id n a b wa wb rest; do
    test "$n" = 1536
    code=0
    if grep -qx "$id 2" <<<"$labels"; then code=2; fi
    if grep -qx "$id 1" <<<"$labels"; then code=1; fi
    printf '%s\t%s\t%s\t%s\n' "$id" "$a" "$((wa+wb))" "$code"
  done <"$table"
}
if test "$0" = "${BASH_SOURCE[0]}"; then
  six=$(realpath "${1:?six completed generations}")
  for g in 1 2 3 4 5 6; do
    (
      cd "$six/$g"
      sha256sum --quiet -c final.sha256
      header menu wake.stats
      why=$(tail -1 result | cut -f2)
      tag=2
      if test "$why" = 0; then tag=1; fi
      feedback trials <(printf '%s %s\n' "$(cat candidate)" "$tag")
    )
  done
fi
