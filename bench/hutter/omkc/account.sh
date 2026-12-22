#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Compare the two instrumented runs in a scratch directory.
set -euo pipefail
cmp omac.arc m10.omac
size=$(stat -c%s ref.map)
test "$size" -eq "$(stat -c%s omac.map)"
test "$size" = 101750016
echo "89ac3a2c3818e51d33ede6cf2ab584e973c9ad954d24a438feada288114adeea  ref.arc" | sha256sum -c -
echo "01a045c6019eb221ff049822ad997e27c8aa1aba8d26ad057ac84105283771ab  m10.omac" | sha256sum -c -
{
  for shiftbits in 0 8 16 24; do
    printf '%b' "\\$(printf '%03o' "$((size>>shiftbits&255))")"
  done
  cat ref.map omac.map m10.omac
} | ./ledger >bytes.tsv 2>categories.tsv
tail -n+2 bytes.tsv | cut -f1 | cmp - <(seq 0 1896303)
tail -n+2 bytes.tsv | cut -f2 | cmp - <(od -An -v -tu1 m10.omac | tr -s ' ' '\n' | sed '/^$/d')
echo 'All 1,896,304 file offsets and byte values match'
