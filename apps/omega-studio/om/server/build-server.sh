#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Unified Omega Studio Server builder (uses omega-mv/seed/out/omc directly)
set -eu
SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
REPO_ROOT="$(CDPATH= cd -- "$SCRIPT_DIR/../../../.." && pwd)"
OMC="${OMC:-$REPO_ROOT/seed/out/omc}"
OUT_DIR="${OUT_DIR:-$SCRIPT_DIR/../bin}"
mkdir -p "$OUT_DIR"
OS="$(uname -s)"
if [ "$OS" = "Darwin" ]; then
  cat "$SCRIPT_DIR/serve_macos.om" "$SCRIPT_DIR/serve_core.om" "$SCRIPT_DIR/../forge/workspace.om" | "$OMC" > "$OUT_DIR/omega-studio-serve.tmp"
  chmod 755 "$OUT_DIR/omega-studio-serve.tmp"
  codesign -s - -f "$OUT_DIR/omega-studio-serve.tmp" >/dev/null 2>&1 || true
else
  cat "$SCRIPT_DIR/serve_linux.om" "$SCRIPT_DIR/serve_core.om" "$SCRIPT_DIR/../forge/workspace.om" | "$OMC" > "$OUT_DIR/omega-studio-serve.tmp"
  chmod 755 "$OUT_DIR/omega-studio-serve.tmp"
fi
mv -f "$OUT_DIR/omega-studio-serve.tmp" "$OUT_DIR/omega-studio-serve"
echo "BUILT: $OUT_DIR/omega-studio-serve ($(wc -c < "$OUT_DIR/omega-studio-serve") bytes)"
