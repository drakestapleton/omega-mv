#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT

run_gate() {
  name=$1
  shift
  { echo om2; cat "$@"; } > "$OUT/$name.om"
  "$OMC" < "$OUT/$name.om" > "$OUT/$name" 2> "$OUT/$name.err" || {
    echo "FAIL compile $name"
    head -n 5 "$OUT/$name.err"
    exit 1
  }
  chmod +x "$OUT/$name"
  "$OUT/$name" || { rc=$?; echo "FAIL run $name rc=$rc"; exit "$rc"; }
  echo "PASS $name"
}

{
  cat "$ROOT/tests/arboris/bugfix_q4_mocks.om"
  sed 's/r = mapread shmMap shmOff q4ArbTraceBytes 0 nb/for mi ulong nb bound 2048\nput q4ArbTraceBytes mi get mockShm add shmOff mi\nend/' "$ROOT/om/gpu/engine/arboris_q4.om"
} > "$OUT/arboris_q4_mock.om"
run_gate bugfix_q4 "$OUT/arboris_q4_mock.om" "$ROOT/tests/arboris/bugfix_q4.om"
run_gate bugfix_q36 "$ROOT/om/gpu/q36/arboris/prefetch.om" "$ROOT/tests/arboris/bugfix_q36.om"
run_gate bugfix_online "$ROOT/om/arboris_online.om" "$ROOT/tests/arboris/online-core.om"
sed -n '/^fn ar_drop_gbmem /,/^fn ar_step_open /p' "$ROOT/gpu/nvidia/native/arboris/step.om" | head -n -1 | sed -e 's/\bnvalloc\b/mock_nvalloc/g' -e 's/\bnvdrop\b/mock_nvdrop/g' -e 's/\bmapwrite\b/mock_mapwrite/g' > "$OUT/step_mock.om"
run_gate bugfix_step "$ROOT/tests/arboris/bugfix_step_mocks.om" "$OUT/step_mock.om" "$ROOT/tests/arboris/bugfix_step.om"
echo "ALL_ARBORIS_BUGFIX_GATES_PASS"
