#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Build Pure Seeded OM-2 Hydraulic OM3D v2 compiler & Pure-OM loopback server (Zero WASM, Zero C)
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
OM_DIR="$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)"
REPO_DIR="$(CDPATH= cd -- "$OM_DIR/.." && pwd)"
OUT_DIR="${OUT_DIR:-$OM_DIR/bin}"
SHOWCASE_DIR="$REPO_DIR/showcase-water"
mkdir -p "$OUT_DIR" "$SHOWCASE_DIR"

OS="$(uname -s)"
ARCH="$(uname -m)"

if [ -n "${OMC:-}" ]; then
  OMC_BIN="$OMC"
elif [ -x "$HOME/.local/bin/omc" ]; then
  OMC_BIN="$HOME/.local/bin/omc"
elif [ -x "$HOME/canon/omega-mv/seed/out/omc" ]; then
  OMC_BIN="$HOME/canon/omega-mv/seed/out/omc"
else
  echo "error: omc not found" >&2
  exit 1
fi

# 1. Build water_om3d_gen (Darwin Mach-O + Linux AArch64 static ELF)
if [ "$OS/$ARCH" = "Darwin/arm64" ]; then
  tmp_gm="/tmp/omega-water-om3d-mac-$$.om"
  { printf 'target a64macos\n'; cat "$SCRIPT_DIR/water_om3d_gen.om"; } > "$tmp_gm"
  "$OMC_BIN" < "$tmp_gm" > "$OUT_DIR/omega-water-om3d.tmp"
  rm -f "$tmp_gm"
  chmod +x "$OUT_DIR/omega-water-om3d.tmp"
  codesign --force --sign - "$OUT_DIR/omega-water-om3d.tmp" >/dev/null 2>&1
  mv -f "$OUT_DIR/omega-water-om3d.tmp" "$OUT_DIR/omega-water-om3d"
  GEN_RUN="$OUT_DIR/omega-water-om3d"
fi

"$OMC_BIN" < "$SCRIPT_DIR/water_om3d_gen.om" > "$OUT_DIR/omega-water-om3d-linux-aarch64.tmp"
chmod +x "$OUT_DIR/omega-water-om3d-linux-aarch64.tmp"
mv -f "$OUT_DIR/omega-water-om3d-linux-aarch64.tmp" "$OUT_DIR/omega-water-om3d-linux-aarch64"
if [ "$OS/$ARCH" != "Darwin/arm64" ]; then
  ln -sf omega-water-om3d-linux-aarch64 "$OUT_DIR/omega-water-om3d"
  GEN_RUN="$OUT_DIR/omega-water-om3d-linux-aarch64"
fi

# 2. Emit water-basins.om3d with 2x determinism check + 1-byte tamper negative control
O1="/tmp/omega-water-1-$$.om3d"
O2="/tmp/omega-water-2-$$.om3d"
"$GEN_RUN" > "$O1"
"$GEN_RUN" > "$O2"
cmp -s "$O1" "$O2"
mv -f "$O1" "$SHOWCASE_DIR/water-basins.om3d"
rm -f "$O2"
"$GEN_RUN" --tamper > "$OUT_DIR/water-basins-tampered.om3d"

# 3. Build water_serve (127.0.0.1:18786)
tmp_sl="/tmp/omega-water-serve-linux-$$.om"
cat "$SCRIPT_DIR/water_serve_linux.om" "$SCRIPT_DIR/water_serve_core.om" > "$tmp_sl"
"$OMC_BIN" < "$tmp_sl" > "$OUT_DIR/omega-water-serve-linux-aarch64.tmp"
rm -f "$tmp_sl"
chmod +x "$OUT_DIR/omega-water-serve-linux-aarch64.tmp"
mv -f "$OUT_DIR/omega-water-serve-linux-aarch64.tmp" "$OUT_DIR/omega-water-serve-linux-aarch64"

if [ "$OS/$ARCH" = "Darwin/arm64" ]; then
  OMEGA_MV_DIR="${OMEGA_MV_DIR:-$HOME/workspace/omega-mv}"
  NG_BIN="${NG_BIN:-/tmp/omega-verdant-ng-macos}"
  if [ ! -x "$NG_BIN" ]; then
    tmp_ng_src="/tmp/omega-water-ng-$$.om"
    {
      printf 'target a64macos\n'
      while read -r _ p; do
        cat "$OMEGA_MV_DIR/$p"
      done < "$OMEGA_MV_DIR/seed/ng/ng.units"
    } > "$tmp_ng_src"
    "$OMC_BIN" < "$tmp_ng_src" > "$NG_BIN.tmp"
    rm -f "$tmp_ng_src"
    chmod +x "$NG_BIN.tmp"
    codesign -s - -f "$NG_BIN.tmp" >/dev/null 2>&1
    mv -f "$NG_BIN.tmp" "$NG_BIN"
  fi
  tmp_sm="/tmp/omega-water-serve-mac-$$.om"
  tmp_ir="/tmp/omega-water-serve-mac-$$.ir"
  tmp_opt="/tmp/omega-water-serve-mac-$$.opt.ir"
  cat "$SCRIPT_DIR/water_serve_macos.om" "$SCRIPT_DIR/water_serve_core.om" > "$tmp_sm"
  { printf '@ng front-ir\n'; cat "$tmp_sm"; } | "$NG_BIN" > "$tmp_ir"
  { printf '@ng opt\n'; cat "$tmp_ir"; } | "$NG_BIN" > "$tmp_opt"
  { printf '@ng a64 macho\n'; cat "$tmp_opt"; } | "$NG_BIN" > "$OUT_DIR/omega-water-serve.tmp"
  rm -f "$tmp_sm" "$tmp_ir" "$tmp_opt"
  chmod +x "$OUT_DIR/omega-water-serve.tmp"
  codesign --force --sign - "$OUT_DIR/omega-water-serve.tmp" >/dev/null 2>&1
  mv -f "$OUT_DIR/omega-water-serve.tmp" "$OUT_DIR/omega-water-serve"
  SRV_RUN="$OUT_DIR/omega-water-serve"
else
  ln -sf omega-water-serve-linux-aarch64 "$OUT_DIR/omega-water-serve"
  SRV_RUN="$OUT_DIR/omega-water-serve-linux-aarch64"
fi

"$GEN_RUN" --selftest
OMEGA_SERVE_TEST=1 OMEGA_PORT=18790 "$SRV_RUN" < /dev/null

if command -v shasum >/dev/null 2>&1; then
  OM3D_SHA="$(shasum -a 256 "$SHOWCASE_DIR/water-basins.om3d" | awk '{print $1}')"
else
  OM3D_SHA="$(sha256sum "$SHOWCASE_DIR/water-basins.om3d" | awk '{print $1}')"
fi
echo "WATER_BUILD_OK om3d_bytes=$(wc -c < "$SHOWCASE_DIR/water-basins.om3d" | tr -d ' ') om3d_file_sha256=$OM3D_SHA"
