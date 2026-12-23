#!/bin/sh
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
OM_DIR="$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)"
OUT_DIR="${OUT_DIR:-$OM_DIR/bin}"
mkdir -p "$OUT_DIR"

OS="$(uname -s)"
ARCH="$(uname -m)"

if [ -n "${OMC:-}" ]; then
  OMC_BIN="$OMC"
elif [ -x "$HOME/.local/bin/omc" ]; then
  OMC_BIN="$HOME/.local/bin/omc"
elif [ -x "/tmp/omc-pin" ]; then
  OMC_BIN="/tmp/omc-pin"
elif [ -x "$HOME/canon/omega-mv/seed/out/omc" ]; then
  OMC_BIN="$HOME/canon/omega-mv/seed/out/omc"
else
  echo "error: omc not found" >&2
  exit 1
fi

LOCK_FILE="$OM_DIR/omc.lock"
case "$OS/$ARCH" in
  Darwin/arm64)  LOCK_KEY="darwin-arm64" ;;
  Linux/aarch64) LOCK_KEY="linux-aarch64" ;;
  *) echo "error: unsupported platform $OS/$ARCH" >&2; exit 1 ;;
esac

EXPECTED_OMC_SHA="$(sed -n "s/^${LOCK_KEY} = \"\([0-9a-f]\{64\}\)\"$/\1/p" "$LOCK_FILE" | head -n 1)"
if command -v shasum >/dev/null 2>&1; then
  ACTUAL_OMC_SHA="$(shasum -a 256 "$OMC_BIN" | awk '{print $1}')"
else
  ACTUAL_OMC_SHA="$(sha256sum "$OMC_BIN" | awk '{print $1}')"
fi
if [ "$ACTUAL_OMC_SHA" != "$EXPECTED_OMC_SHA" ]; then
  echo "error: omc digest mismatch for $LOCK_KEY" >&2
  exit 3
fi

SRC="$SCRIPT_DIR/polar_edge.om"
if [ "$OS/$ARCH" = "Darwin/arm64" ]; then
  OUT_MAC="$OUT_DIR/omega-polar-edge-macos"
  tmp_mac="/tmp/omega-polar-edge-macos.om"
  { printf 'target a64macos\n'; cat "$SRC"; } > "$tmp_mac"
  "$OMC_BIN" < "$tmp_mac" > "$OUT_MAC.tmp"
  rm -f "$tmp_mac"
  chmod +x "$OUT_MAC.tmp"
  codesign --force --sign - "$OUT_MAC.tmp" >/dev/null 2>&1
  mv -f "$OUT_MAC.tmp" "$OUT_MAC"
  ln -sf omega-polar-edge-macos "$OUT_DIR/omega-polar-edge"
  echo "BUILT_MACOS $OUT_MAC sha256=$(shasum -a 256 "$OUT_MAC" | awk '{print $1}')"

  OUT_LX="$OUT_DIR/omega-polar-edge-linux-aarch64"
  "$OMC_BIN" < "$SRC" > "$OUT_LX.tmp"
  chmod +x "$OUT_LX.tmp"
  mv -f "$OUT_LX.tmp" "$OUT_LX"
  echo "BUILT_LINUX_ELF $OUT_LX sha256=$(shasum -a 256 "$OUT_LX" | awk '{print $1}')"
else
  OUT_LX="$OUT_DIR/omega-polar-edge-linux-aarch64"
  "$OMC_BIN" < "$SRC" > "$OUT_LX.tmp"
  chmod +x "$OUT_LX.tmp"
  mv -f "$OUT_LX.tmp" "$OUT_LX"
  ln -sf omega-polar-edge-linux-aarch64 "$OUT_DIR/omega-polar-edge"
  echo "BUILT_LINUX_ELF $OUT_LX sha256=$(sha256sum "$OUT_LX" | awk '{print $1}')"
fi
