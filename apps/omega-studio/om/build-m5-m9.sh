#!/bin/sh
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
OUT_DIR="${OUT_DIR:-$SCRIPT_DIR/bin}"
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
  echo "error: omc not found (set OMC=/path/to/omc)" >&2
  exit 1
fi

LOCK_FILE="$SCRIPT_DIR/omc.lock"
case "$OS/$ARCH" in
  Darwin/arm64)  LOCK_KEY="darwin-arm64" ;;
  Linux/aarch64) LOCK_KEY="linux-aarch64" ;;
  *) echo "error: unsupported platform $OS/$ARCH" >&2; exit 1 ;;
esac

EXPECTED_SHA="$(sed -n "s/^${LOCK_KEY} = \"\([0-9a-f]\{64\}\)\"$/\1/p" "$LOCK_FILE" | head -n 1)"
if command -v shasum >/dev/null 2>&1; then
  ACTUAL_SHA="$(shasum -a 256 "$OMC_BIN" | awk '{print $1}')"
else
  ACTUAL_SHA="$(sha256sum "$OMC_BIN" | awk '{print $1}')"
fi

if [ "$ACTUAL_SHA" != "$EXPECTED_SHA" ]; then
  echo "error: omc digest mismatch for $LOCK_KEY: expected=$EXPECTED_SHA actual=$ACTUAL_SHA" >&2
  exit 3
fi

build_one() {
  src="$1"
  base="$2"
  tmp_src="$OUT_DIR/$base.build.om"
  if [ "$OS/$ARCH" = "Darwin/arm64" ]; then
    out_bin="$OUT_DIR/$base-macos"
    { printf 'target a64macos\n'; cat "$src"; } > "$tmp_src"
  else
    out_bin="$OUT_DIR/$base-linux-aarch64"
    cp "$src" "$tmp_src"
  fi
  tmp_bin="$out_bin.tmp"
  rm -f "$tmp_bin"
  "$OMC_BIN" < "$tmp_src" > "$tmp_bin"
  rm -f "$tmp_src"
  chmod +x "$tmp_bin"
  if [ "$OS/$ARCH" = "Darwin/arm64" ]; then
    codesign -s - -f "$tmp_bin" >/dev/null 2>&1
  fi
  mv -f "$tmp_bin" "$out_bin"
  ln -sf "$(basename "$out_bin")" "$OUT_DIR/$base"
  echo "BUILT $out_bin"
}

build_one "$SCRIPT_DIR/llm/verdant_llm_worker.om" "verdant-llm-worker"
build_one "$SCRIPT_DIR/uhd/verdant_uhd_pbr.om" "verdant-uhd-pbr"
build_one "$SCRIPT_DIR/mesh/verdant_mesh.om" "verdant-mesh"
build_one "$SCRIPT_DIR/world/verdant_world.om" "verdant-world"
build_one "$SCRIPT_DIR/cartridge/verdant_cartridge.om" "verdant-cartridge"
build_one "$SCRIPT_DIR/vq05/verdant_vq05_engine.om" "verdant-vq05-engine"

if [ "$OS/$ARCH" = "Linux/aarch64" ]; then
  build_one "$SCRIPT_DIR/llm/verdant_llm_coord.om" "verdant-llm-coord"
  build_one "$SCRIPT_DIR/vq05/verdant_vq05_gb10_daemon.om" "verdant-vq05-gb10-daemon"
fi
