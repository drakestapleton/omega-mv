#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# aienux/pi5/dory2/build.sh: Deterministic Pure Seeded OM-2 builder for Raspberry Pi 5
# Dory 2.0 4B NVFP4 capsule packer (dory2_pack) and causal LM engine (dory2_infer).
# Usage: sh aienux/pi5/dory2/build.sh [all|pack|infer] [out_dir]

set -eu

if [ "$#" -gt 2 ]; then
  echo "usage: sh aienux/pi5/dory2/build.sh [all|pack|infer] [out_dir]" >&2
  exit 2
fi

MODE="${1:-all}"
case "$MODE" in
  all|pack|infer) ;;
  *)
    echo "FAIL: unknown mode '$MODE' (expected all, pack, or infer)" >&2
    exit 2
    ;;
esac

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
ROOT="$(CDPATH= cd -- "$DIR/../../.." && pwd)"
SRC="$DIR/src"
OMC="${OMC:-$ROOT/seed/out/omc}"

if [ ! -x "$OMC" ]; then
  echo "FAIL: missing executable compiler at $OMC" >&2
  exit 2
fi

if [ "$#" -eq 2 ]; then
  OUT_DIR="$2"
elif [ -n "${OUT_DIR:-}" ]; then
  OUT_DIR="$OUT_DIR"
else
  OUT_DIR="$(mktemp -d "${TMPDIR:-/tmp}/aienos-pi5-dory2-out.XXXXXX")"
fi

if [ -z "$OUT_DIR" ] || [ "$OUT_DIR" = "/" ]; then
  echo "FAIL: unsafe output directory: '$OUT_DIR'" >&2
  exit 2
fi
if [ -L "$OUT_DIR" ]; then
  echo "FAIL: refusing symlink output directory: $OUT_DIR" >&2
  exit 2
fi
if [ -e "$OUT_DIR" ] && [ ! -d "$OUT_DIR" ]; then
  echo "FAIL: output path exists and is not a directory: $OUT_DIR" >&2
  exit 2
fi
mkdir -p "$OUT_DIR"

TMP="$(mktemp -d "${TMPDIR:-/tmp}/aienos-pi5-dory2-build.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT INT TERM

INSP=""
if command -v omega-inspector >/dev/null 2>&1; then
  INSP="$(command -v omega-inspector)"
elif [ -x "$HOME/.local/bin/omega-inspector" ]; then
  INSP="$HOME/.local/bin/omega-inspector"
fi

build_one() {
  name="$1"
  shift
  unit="$TMP/${name}_unit.om"
  staged="$TMP/$name"
  dest="$OUT_DIR/$name"
  if [ -L "$dest" ] || [ -d "$dest" ]; then
    echo "FAIL: refusing to overwrite symlink or directory at $dest" >&2
    exit 2
  fi
  cat "$@" > "$unit"
  if [ -n "$INSP" ]; then
    jout="$(timeout --kill-after=10s 60s "$INSP" scan --strict --json "$unit")"
    case "$jout" in
      *'"verdict":"CLEAN"'*) ;;
      *)
        echo "FAIL: omega-inspector --strict failed on $name: $jout" >&2
        exit 1
        ;;
    esac
  fi
  timeout --kill-after=10s 60s "$OMC" < "$unit" > "$staged"
  if [ ! -s "$staged" ]; then
    echo "FAIL: compiler produced empty binary for $name" >&2
    exit 1
  fi
  chmod +x "$staged"
  dit_status="skipped"
  if command -v objdump >/dev/null 2>&1; then
    dit_n="$(objdump -d "$staged" 2>/dev/null | grep -i -E '\bdit\b' | wc -l | tr -d ' ' || true)"
    if [ "$dit_n" != "0" ]; then
      echo "FAIL: DIT instruction violation in $name: $dit_n" >&2
      exit 3
    fi
    dit_status="0"
  fi
  dest_tmp="$OUT_DIR/.${name}.tmp.$$"
  cp "$staged" "$dest_tmp"
  chmod +x "$dest_tmp"
  mv -f "$dest_tmp" "$dest"
  bytes="$(wc -c < "$dest" | tr -d ' ')"
  sha="$(sha256sum "$dest" | awk '{print $1}')"
  echo "BUILT $dest bytes=$bytes dit=$dit_status sha256=$sha"
}

if [ "$MODE" = "all" ] || [ "$MODE" = "pack" ]; then
  build_one dory2_pack \
    "$SRC/00_head.om" "$SRC/common_decls.om" "$SRC/sha256_decls.om" "$SRC/pack_decls.om" \
    "$SRC/common_math.om" "$SRC/sha256_bare.om" "$SRC/pack_st.om" "$SRC/pack_tok.om" "$SRC/pack_main.om"
fi
if [ "$MODE" = "all" ] || [ "$MODE" = "infer" ]; then
  build_one dory2_infer \
    "$SRC/00_head.om" "$SRC/common_decls.om" "$SRC/sha256_decls.om" "$SRC/dory2_tok_decls.om" \
    "$SRC/dory2_state_decls.om" "$SRC/dory2_cli_decls.om" \
    "$SRC/common_math.om" "$SRC/sha256_bare.om" "$SRC/dory2_io_linux.om" "$SRC/dory2_tok.om" \
    "$SRC/dory2_gemv.om" "$SRC/dory2_model.om" "$SRC/dory2_cli.om"
fi
