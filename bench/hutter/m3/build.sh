#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Reproducible Pure Seeded OM-2 builder for Hutter M3/M4/M5/M6 tools.
# Usage: sh bench/hutter/m3/build.sh <m3_lm_probs|omac_neural|omac_neural_v2|omac_xform_neural> <out_bin>
set -eu

target="${1:-}"
out="${2:-}"
if [ -z "$target" ] || [ -z "$out" ]; then
  echo "usage: sh bench/hutter/m3/build.sh <target> <out_bin>" >&2
  exit 2
fi

REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
OMC="${OMC_BIN:-$REPO_ROOT/seed/out/omc}"
if [ ! -x "$OMC" ]; then
  OMC="$HOME/omega-mv/seed/out/omc"
fi
[ -x "$OMC" ] || { echo "missing omc: $OMC" >&2; exit 2; }

tmp="${out}.tmp.$$"
trap 'rm -f "$tmp"' EXIT INT TERM

case "$target" in
  m3_lm_probs)
    {
      printf "om2\n"
      cat "$REPO_ROOT/train/omega-llm/native/net/http.om" \
          "$REPO_ROOT/train/omega-llm/native/net/json.om" \
          "$REPO_ROOT/train/omega-llm/native/net/jsonw.om" \
          "$REPO_ROOT/train/omega-llm/native/math.om" \
          "$REPO_ROOT/train/omega-llm/native/data.om" \
          "$REPO_ROOT/train/omega-llm/native/lpool.om" \
          "$REPO_ROOT/train/omega-llm/native/model.om" \
          "$REPO_ROOT/train/omega-llm/native/adam.om" \
          "$REPO_ROOT/train/omega-llm/native/ckpt.om" \
          "$REPO_ROOT/train/omega-llm/native/bpe.om" \
          "$REPO_ROOT/train/omega-llm/native/spec.om" \
          "$REPO_ROOT/train/omega-llm/native/cli.om"
      sed "s/^fn main to int$/fn ollm_main to int/" "$REPO_ROOT/train/omega-llm/native/lio.om"
      cat "$REPO_ROOT/train/omega-llm/native/noserve.om" \
          "$REPO_ROOT/train/omega-llm/native/gpu/context.om" \
          "$REPO_ROOT/train/omega-llm/native/gpu/vector.om" \
          "$REPO_ROOT/train/omega-llm/native/gpu/launch.om" \
          "$REPO_ROOT/train/omega-llm/native/gpu/batch.om" \
          "$REPO_ROOT/train/omega-llm/native/gpu/gk.om" \
          "$REPO_ROOT/train/omega-llm/native/gpu/gr.om" \
          "$REPO_ROOT/train/omega-llm/native/gpu/gb.om" \
          "$REPO_ROOT/train/omega-llm/native/gpu/gg.om" \
          "$REPO_ROOT/bench/hutter/m3/m3_lm_probs.om"
    } | timeout 120 "$OMC" > "$tmp"
    ;;
  omac_neural|omac_neural_v2|omac_xform_neural)
    timeout 120 "$OMC" < "$REPO_ROOT/bench/hutter/omkc/${target}.om" > "$tmp"
    ;;
  *)
    echo "unknown target: $target" >&2
    exit 2
    ;;
esac

chmod +x "$tmp"
mv -f "$tmp" "$out"
trap - EXIT INT TERM
