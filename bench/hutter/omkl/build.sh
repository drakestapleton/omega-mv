#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Source composition and build only. Each output is an independent native binary.
set -euo pipefail
export LC_ALL=C
src=$(cd "$(dirname "$0")" && pwd)
lib=${TURING_DIR:-"$src/../../../src/turing"}
score=${TURING_SCORE:-"$HOME/.agents/skills/omega-turing-swarm/turing_score.om"}
omc=$(realpath "${OMC:-$HOME/.local/bin/omc}")
pin=$(sha256sum "$omc" | cut -d' ' -f1)
case "$pin" in
  0ca853b6af366b294d3835640bac81b4251b15e42c6f174e9576cf262585a1d8|\
  1ab34108e7a96436cabbf530e3201349681534dafbeb2e8c68937d44e1221782) ;;
  *) echo "Untested compiler pin" >&2; exit 2 ;;
esac
out=${OUT_DIR:-.}
mkdir -p "$out"
check_source() {
  test "$(sha256sum "$1" | cut -d' ' -f1)" = "$2" || { echo "Wrong source pin for $1" >&2; exit 2; }
}
math_declarations() {
  check_source "$lib/ty_core_lib.om" 4f4f125f4f6167c33457c799b159dab4458523b049fce1e2e11d31fe85d5c12e
  sed -n '2,4p; /^const TY_/p; /^global g_ty_/p; /^global g_qkt_/p' "$lib/ty_core_lib.om"
}
math_functions() {
  # Pure integer TY arithmetic, allocator and KT quantizer. No record-file or float API.
  sed -n '/^fn ty_mul128 /,/^fn ty_f64_isinf /{ /^fn ty_f64_isinf /!p; }
    /^fn ty_add /,/^note ---- FIPS /{ /^global /d; /^note ---- FIPS /!p; }' "$lib/ty_core_lib.om"
}
emit_source() {
  if [ "${TARGET:-native}" != native ]; then printf 'target %s\n' "$TARGET"; fi
  case "$1" in
    omkl|small) cat "$src/$1.om" ;;
    context)
      test "$pin" = 1ab34108e7a96436cabbf530e3201349681534dafbeb2e8c68937d44e1221782 || {
        echo "context needs the tested SIMD compiler in the candidate worktree" >&2; exit 2; }
      cat "$src/context.om" ;;
    omkm|omkt)
      sed '/^fn /,$d' "$src/omkl.om"
      sed '1d;/^fn /,$d' "$src/omkm.om"
      if [ "$1" = omkt ]; then
        math_declarations
        sed '1d;/^fn /,$d' "$src/omkt.om"
      fi
      sed -n '/^fn ac_emit_byte /,/^fn main /{ /^fn main /!p; }' "$src/omkl.om"
      sed -n '/^fn mTab /,/^fn main /{ /^fn main /!p; }' "$src/omkm.om"
      if [ "$1" = omkm ]; then sed -n '/^fn main /,$p' "$src/omkm.om"
      else math_functions; sed -n '/^fn /,$p' "$src/omkt.om"; fi ;;
    turing_score|omselect|omcheck)
      check_source "$score" 3045ec6842895b6d2831b6988bbbb313d87152f3e4b31682bfc9f9a6add5fce4
      if [ "$1" = turing_score ]; then cat "$score"
      else
        check_source "$lib/turing_core.om" 332a4ae420587db0d0e931cb821ac826769978b8c68a702987ef89cb50ceac9d
        sed '/^fn /,$d' "$score"
        sed '1d;/^fn /,$d' "$src/$1.om"
        sed -n '/^fn ob_flush /,/^fn main /{ /^fn main /!p; }' "$score"
        sed -n '1,2p; /^fn tur_sm64 /,/^end$/p' "$lib/turing_core.om"
        sed -n '/^fn /,$p' "$src/$1.om"
      fi ;;
    *) echo "Unknown build target $1" >&2; exit 2 ;;
  esac
}
if [ "$#" = 0 ]; then set -- omkl small omkm omkt omselect omcheck turing_score; fi
for unit in "$@"; do
  emit_source "$unit" >"$out/$unit.build.om"
  timeout 20 "$omc" <"$out/$unit.build.om" >"$out/$unit.new"
  chmod +x "$out/$unit.new"
  mv "$out/$unit.new" "$out/$unit"
  sha256sum "$out/$unit"
done
