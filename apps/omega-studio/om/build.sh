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
if [ ! -f "$LOCK_FILE" ]; then
  echo "error: missing compiler lock $LOCK_FILE" >&2
  exit 3
fi

case "$OS/$ARCH" in
  Darwin/arm64)   LOCK_KEY="darwin-arm64" ;;
  Linux/aarch64)  LOCK_KEY="linux-aarch64" ;;
  Linux/x86_64)   LOCK_KEY="linux-x86_64" ;;
  *)
    echo "error: unsupported platform $OS/$ARCH" >&2
    exit 1
    ;;
esac

EXPECTED_OMC_SHA="$(sed -n "s/^${LOCK_KEY} = \"\([0-9a-f]\{64\}\)\"$/\1/p" "$LOCK_FILE" | head -n 1)"
if [ -z "$EXPECTED_OMC_SHA" ]; then
  echo "error: no locked omc sha256 for $LOCK_KEY in $LOCK_FILE" >&2
  exit 3
fi

if command -v shasum >/dev/null 2>&1; then
  ACTUAL_OMC_SHA="$(shasum -a 256 "$OMC_BIN" | awk '{print $1}')"
else
  ACTUAL_OMC_SHA="$(sha256sum "$OMC_BIN" | awk '{print $1}')"
fi

if [ "$ACTUAL_OMC_SHA" != "$EXPECTED_OMC_SHA" ]; then
  echo "error: omc digest mismatch for $LOCK_KEY: expected=$EXPECTED_OMC_SHA actual=$ACTUAL_OMC_SHA ($OMC_BIN)" >&2
  exit 3
fi

build_one() {
  src="$1"
  base="$2"
  tmp_src="$OUT_DIR/$base.build.om"

  case "$OS/$ARCH" in
    Darwin/arm64)
      out_bin="$OUT_DIR/$base-macos"
      { printf 'target a64macos\n'; cat "$src"; } > "$tmp_src"
      ;;
    Linux/aarch64)
      out_bin="$OUT_DIR/$base-linux-aarch64"
      cp "$src" "$tmp_src"
      ;;
    Linux/x86_64)
      out_bin="$OUT_DIR/$base-linux-x86_64"
      { printf 'target x86linux\n'; cat "$src"; } > "$tmp_src"
      ;;
    *)
      echo "error: unsupported platform $OS/$ARCH" >&2
      rm -f "$tmp_src"
      exit 1
      ;;
  esac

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

  if command -v shasum >/dev/null 2>&1; then
    bin_sha="$(shasum -a 256 "$out_bin" | awk '{print $1}')"
  else
    bin_sha="$(sha256sum "$out_bin" | awk '{print $1}')"
  fi

  echo "BUILT $out_bin sha256=$bin_sha"
}

build_one "$SCRIPT_DIR/core/verdant_neural.om" "verdant-neural"
build_one "$SCRIPT_DIR/core/verdant_slm_jit.om" "verdant-slm-jit"
build_one "$SCRIPT_DIR/core/verdant_raster.om" "verdant-raster"
build_one "$SCRIPT_DIR/vram/vram_codec.om" "omega-vram"
build_one "$SCRIPT_DIR/aqm/aqm_engine.om" "omega-aqm"
build_one "$SCRIPT_DIR/vtk/vtk_quant.om" "omega-vtk"
build_one "$SCRIPT_DIR/codecs/verdant_codecs.om" "omega-codecs"
build_one "$SCRIPT_DIR/wasm/irwasm_v128.om" "omega-irwasm-v128"
build_one "$SCRIPT_DIR/si2/world_pe_jit.om" "omega-world-pe"
build_one "$SCRIPT_DIR/si2/memo_replay.om" "omega-memo-replay"
build_one "$SCRIPT_DIR/si2/physics_units.om" "omega-physics"
build_one "$SCRIPT_DIR/si2/slm_crystallize.om" "omega-slm-cryst"

# Build the pure-OM local HTTP/SSE/RPC server into om/bin/
if [ "$OS/$ARCH" = "Darwin/arm64" ]; then
  if [ -x "${NG_BIN:-/tmp/omega-verdant-ng-macos}" ] || [ -f "${OMEGA_MV_DIR:-$HOME/workspace/omega-mv}/seed/ng/ng.units" ]; then
    OUT_BIN="$OUT_DIR/omega-verdant-serve-macos" OMC="$OMC_BIN" sh "$SCRIPT_DIR/server/build-server.sh"
    ln -sf "omega-verdant-serve-macos" "$OUT_DIR/omega-verdant-serve"
  fi
elif [ "$OS/$ARCH" = "Linux/aarch64" ]; then
  OUT_BIN="$OUT_DIR/omega-verdant-serve-linux-aarch64" OMC="$OMC_BIN" sh "$SCRIPT_DIR/server/build-server.sh"
  ln -sf "omega-verdant-serve-linux-aarch64" "$OUT_DIR/omega-verdant-serve"
fi
