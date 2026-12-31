#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Is the Crucible program built by one compiler more than 5 percent slower than the one built by another?
# Same bytes: the answer is no, without a clock. Different bytes: both run in turns on one core, and only the processor
# time each one uses is counted. Wall time failed here on a busy machine: 4 false alarms in 10, 3 misses in 10 (2026-12-31).
# Usage: crucible-speed.sh CANDIDATE_OMC BASE_OMC [SOURCE] [FRAMES] [ROUNDS]
# Prints one line. Exit 0 within the limit, 1 slower, 2 could not decide.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SRC=${3:-$ROOT/bench/aien_crucible/omega/crucible.om}; N=${4:-262144}; R=${5:-15}
W=$(mktemp -d) || exit 2
trap 'rm -rf "$W"' EXIT INT TERM
"$1" < "$SRC" > "$W/c" && "$2" < "$SRC" > "$W/b" && [ -s "$W/c" ] && [ -s "$W/b" ] || { echo "a compiler could not build the program"; exit 2; }
cmp -s "$W/c" "$W/b" && { echo "same program, byte for byte"; exit 0; }
chmod +x "$W/c" "$W/b"
pin=
if command -v taskset >/dev/null 2>&1; then
  core=$(taskset -cp $$ | sed 's/.*[-, :]//'); taskset -c "$core" true 2>/dev/null && pin="taskset -c $core"
fi
TIMEFORMAT='%U %S'
t() { { time $pin "$W/$1" "$N" > "$W/$1.out"; } 2> "$W/t" || exit 2; tail -1 "$W/t" | awk '{printf "%d\n", ($1 + $2) * 1000}' >> "$W/$1.ms"; }
i=0
while [ $i -lt "$R" ]; do
  if [ $((i % 2)) = 0 ]; then t c; t b; else t b; t c; fi
  cmp -s "$W/c.out" "$W/b.out" || { echo "the two programs give different answers"; exit 2; }
  i=$((i + 1))
done
c=$(sort -n "$W/c.ms" | head -1); b=$(sort -n "$W/b.ms" | head -1)
echo "candidate $c ms, base $b ms of processor time, best of $R each"
[ $((c * 100)) -le $((b * 105)) ]
