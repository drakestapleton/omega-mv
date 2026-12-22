#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Build standalone pure seeded OM-2 omega-embed-worker (Tier 2 CPU BERT/BGE engine).
# Zero Rust, zero ONNX, zero Python, zero C, zero gcc.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
RZ_DIR=$(CDPATH= cd -- "$ROOT/.." && pwd)
REPO=$(CDPATH= cd -- "$RZ_DIR/.." && pwd)
BUILD="$ROOT/build"
OMC="${OMC:-$REPO/seed/out/omc}"
TARGET_HDR="${EMBED_TARGET:-${REALIZER_TARGET:-}}"

[ -x "$OMC" ] || { echo "embed_worker/build.sh: missing executable omc at $OMC" >&2; exit 2; }

mkdir -p "$BUILD"
FULL="$BUILD/omega-embed-worker.full.om"
OUT="$BUILD/omega-embed-worker.tmp"

case "$TARGET_HDR" in
  *a64macos*) os_src="$RZ_DIR/src/rz_os_macos.om" ;;
  *) os_src="$RZ_DIR/src/rz_os_linux.om" ;;
esac

{
  if [ -n "$TARGET_HDR" ]; then
    printf '%s\n' "$TARGET_HDR"
  fi
  printf 'om2\n'
  cat "$os_src" \
      "$ROOT/bert_core.om" \
      "$ROOT/wordpiece.om" \
      "$ROOT/loader.om" \
      "$ROOT/worker_main.om"
} > "$FULL"

"$OMC" < "$FULL" > "$OUT" 2> "$BUILD/omc.err" || {
  cat "$BUILD/omc.err" >&2
  rm -f "$OUT"
  exit 1
}
chmod 755 "$OUT"
if [ "$(uname -s)" = "Darwin" ] && [ -n "$TARGET_HDR" ]; then
  codesign --force --sign - "$OUT" >/dev/null
fi
mv -f "$OUT" "$BUILD/omega-embed-worker"
sha256sum "$BUILD/omega-embed-worker" 2>/dev/null || shasum -a 256 "$BUILD/omega-embed-worker"
