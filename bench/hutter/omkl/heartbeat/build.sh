#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -euo pipefail
export LC_ALL=C
here=$(cd "$(dirname "$0")" && pwd)
repo=$(realpath "${OMEGA_REPO:-$here/../../../..}")
omc=$(realpath "${OMC:-$HOME/.local/bin/omc}")
out=${OUT_DIR:-.}
mkdir -p "$out"
score=${TURING_SCORE:-"$HOME/.agents/skills/omega-turing-swarm/turing_score.om"}
test "$(sha256sum "$omc" | cut -d' ' -f1)" = 0ca853b6af366b294d3835640bac81b4251b15e42c6f174e9576cf262585a1d8
test "$(sha256sum "$score" | cut -d' ' -f1)" = 3045ec6842895b6d2831b6988bbbb313d87152f3e4b31682bfc9f9a6add5fce4
test "$(sha256sum "$repo/src/turing/turing_core.om" | cut -d' ' -f1)" = abdf21ee8fee64b769171d81a7312fb2730d0309756127a6d9917b814754b70d
if [ "$#" = 0 ]; then set -- world solve refactor referee render proof judge; fi
for unit in "$@"; do
  {
    if [ "${TARGET:-native}" != native ]; then printf 'target %s\n' "$TARGET"; fi
    sed '/^fn /,$d' "$here/common.om"
    sed '1d;/^fn /,$d' "$here/$unit.om"
    case "$unit" in
      refactor) sed '1d;/^fn /,$d' "$score" ;;
    esac
    sed -n '/^fn /,$p' "$here/common.om"
    case "$unit" in
      world) sed -n '1,2p; /^fn tur_sm64 /,/^end$/p' "$repo/src/turing/turing_core.om" ;;
      refactor) sed -n '/^fn ty_mul128 /,/^fn arg_eq /{ /^fn arg_eq /!p; }' "$score" ;;
    esac
    sed -n '/^fn /,$p' "$here/$unit.om"
  } >"$out/$unit.unit.om"
  timeout 20s "$omc" <"$out/$unit.unit.om" >"$out/$unit.new"
  chmod +x "$out/$unit.new"
  mv "$out/$unit.new" "$out/$unit"
  sha256sum "$out/$unit"
done
