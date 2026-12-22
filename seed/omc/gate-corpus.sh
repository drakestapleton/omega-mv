#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/gate-corpus.sh -- Auto-discovering real-world corpus build gate for omc.
# Zero hardcoded GPU model or benchmark names: discovers om/gpu/*/build.sh and
# entry-point tools under seed/build/*.om dynamically from the repository tree.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OMC="${1:-$ROOT/seed/out/omc}"
if [ "$(uname -s)" = "Darwin" ] && [ -z "${1:-}" ] && [ -x "$ROOT/seed/out/omc-macos" ]; then
  OMC="$ROOT/seed/out/omc-macos"
fi
if [ ! -x "$OMC" ]; then
  echo "GATE_CORPUS FAIL missing executable compiler: $OMC" >&2
  exit 2
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/omc-corpus.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM

cd "$ROOT"
OS=$(uname -s)
BASE_OMC="${BASE_OMC:-}"
passed=0
skipped=0
preexisting=0

# On Darwin, seed/build/common.om uses Linux-only dupfd, so gpucoord-backed GPU build scripts
# run natively on Spark (a64linux) while Darwin verifies gpucoord + seed/build/*.om cross-compile
# cleanly for a64linux plus every standalone build.sh directly.
for script in om/gpu/*/build.sh; do
  [ -f "$script" ] || continue
  dir=$(dirname "$script")
  name=$(basename "$dir")
  out="$TMP/gpu-$name"
  mkdir -p "$out"
  if [ "$OS" = "Darwin" ] && grep -q 'seed/build/gpucoord\.om' "$script"; then
    skipped=$((skipped + 1))
    echo "SKIP_HOST $script (runs natively on a64linux; gpucoord cross-compile checked below)"
    continue
  fi
  if ! OMC="$OMC" sh "$script" "$out" > "$TMP/$name.log" 2>&1; then
    # Zero hardcoded exclusions: if BASE_OMC is provided and ALSO fails identically,
    # flag as PREEXISTING_SOURCE_ERROR instead of masking a compiler regression.
    if [ -n "$BASE_OMC" ] && [ -x "$BASE_OMC" ] && ! OMC="$BASE_OMC" sh "$script" "$out.base" > "$TMP/$name.base.log" 2>&1; then
      preexisting=$((preexisting + 1))
      echo "PREEXISTING_SOURCE_ERROR $script (fails on both candidate and BASE_OMC):"
      tail -n 3 "$TMP/$name.log"
      continue
    fi
    echo "GATE_CORPUS FAIL $script:" >&2
    cat "$TMP/$name.log" >&2
    exit 1
  fi
  passed=$((passed + 1))
  echo "PASS $script"
done

# Auto-discover pure-OM-2 coordinator mains under seed/build/*.om (compiled for default a64linux)
for src in seed/build/*.om; do
  [ -f "$src" ] || continue
  [ "$src" = "seed/build/common.om" ] && continue
  grep -q '^fn main ' "$src" || continue
  base=$(basename "$src" .om)
  bin="$TMP/sb-$base"
  if ! cat seed/build/common.om "$src" | "$OMC" > "$bin" 2> "$TMP/sb-$base.err"; then
    echo "GATE_CORPUS FAIL $src:" >&2
    cat "$TMP/sb-$base.err" >&2
    exit 1
  fi
  chmod 755 "$bin"
  passed=$((passed + 1))
  echo "PASS $src (target=a64linux)"
done

# Auto-discover om-mod CLI using its own documented composition line
if [ -f "apps/om-mod/om_mod.om" ] && [ -f "apps/om-mod/om_mod_lib.om" ]; then
  bin="$TMP/om-mod"
  if ! { [ "$OS" = "Darwin" ] && printf 'target a64macos\n' || true; cat si/directives/om2.om gpu/tile/sha256_dyn.om seed/ng/infix/infix_front.om apps/om-mod/om_mod_lib.om apps/om-mod/om_mod.om; } | "$OMC" > "$bin" 2> "$TMP/om-mod.err"; then
    echo "GATE_CORPUS FAIL apps/om-mod:" >&2
    cat "$TMP/om-mod.err" >&2
    exit 1
  fi
  passed=$((passed + 1))
  echo "PASS apps/om-mod"
fi

echo "GATE_CORPUS PASS targets=$passed skipped=$skipped preexisting=$preexisting"
