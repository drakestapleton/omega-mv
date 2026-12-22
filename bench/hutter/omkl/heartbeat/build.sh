#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -euo pipefail
export LC_ALL=C
here=$(cd "$(dirname "$0")" && pwd)
repo=$(realpath "${OMEGA_REPO:-$here/../../../..}")
omc=$(realpath "${OMC:-$HOME/.local/bin/omc}")
out=${OUT_DIR:-.}
mkdir -p "$out"
score=${TURING_SCORE:-"$HOME/.agents/skills/omega-turing-swarm/turing_score.om"}
test "$(sha256sum "$omc" | cut -d' ' -f1)" = 7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7
test "$(sha256sum "$score" | cut -d' ' -f1)" = 3045ec6842895b6d2831b6988bbbb313d87152f3e4b31682bfc9f9a6add5fce4
test "$(sha256sum "$repo/src/turing/turing_core.om" | cut -d' ' -f1)" = 41f74d3f2d8e8bc759394db6e5584e6e86ba8e7588bb2fbce7832e81ee8303ae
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
