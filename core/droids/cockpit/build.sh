#!/bin/sh
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
SRC_DIR="$SCRIPT_DIR/src"
BIN_DIR="$SCRIPT_DIR/bin"
mkdir -p "$BIN_DIR"

OS="$(uname -s)"
ARCH="$(uname -m)"

if [ -n "${OMC:-}" ]; then
  OMC_BIN="$OMC"
elif [ -x "$HOME/canon/omega-mv/seed/out/omc" ]; then
  OMC_BIN="$HOME/canon/omega-mv/seed/out/omc"
elif [ -x "$SCRIPT_DIR/../../../seed/out/omc" ]; then
  OMC_BIN="$SCRIPT_DIR/../../../seed/out/omc"
elif [ -x "$HOME/.local/bin/omc" ]; then
  OMC_BIN="$HOME/.local/bin/omc"
elif [ -x "$HOME/omega-mv/seed/out/omc" ]; then
  OMC_BIN="$HOME/omega-mv/seed/out/omc"
else
  echo "error: omc not found (set OMC=/path/to/omc)" >&2
  exit 1
fi

INSP_BIN="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
if [ -x "$INSP_BIN" ]; then
  echo "[cockpit] scanning all 8 .om units with omega-inspector --strict..."
  for f in mac_control hub_main task_store droid_bridge coordinator dispatcher hub_http studio_app_macos; do
    "$INSP_BIN" scan "$SRC_DIR/$f.om" --strict --json
  done
fi

# Always build Linux AArch64 static ELF via omc
TMP_LX="/tmp/omega-cockpit-linux-$$.om"
cat "$SRC_DIR/hub_main.om" \
    "$SRC_DIR/task_store.om" \
    "$SRC_DIR/droid_bridge.om" \
    "$SRC_DIR/coordinator.om" \
    "$SRC_DIR/dispatcher.om" \
    "$SRC_DIR/hub_http.om" > "$TMP_LX"
OUT_LX="$BIN_DIR/omega-studio-hub-linux-aarch64"
"$OMC_BIN" < "$TMP_LX" > "$OUT_LX.tmp"
rm -f "$TMP_LX"
chmod +x "$OUT_LX.tmp"
mv -f "$OUT_LX.tmp" "$OUT_LX"
if command -v shasum >/dev/null 2>&1; then
  SHA_LX="$(shasum -a 256 "$OUT_LX" | awk '{print $1}')"
else
  SHA_LX="$(sha256sum "$OUT_LX" | awk '{print $1}')"
fi
echo "BUILT_LINUX_ELF $OUT_LX sha256=$SHA_LX"

if [ "$OS/$ARCH" = "Darwin/arm64" ]; then
  OMEGA_MV_DIR="${OMEGA_MV_DIR:-$HOME/workspace/omega-mv}"
  NG_BIN="${NG_BIN:-/tmp/omega-cockpit-ng-macos}"
  if [ ! -x "$NG_BIN" ]; then
    if [ ! -f "$OMEGA_MV_DIR/seed/ng/ng.units" ]; then
      echo "error: missing $OMEGA_MV_DIR/seed/ng/ng.units" >&2
      exit 1
    fi
    TMP_NG="/tmp/omega-cockpit-ng-$$.om"
    {
      printf 'target a64macos\n'
      while read -r _ p; do
        cat "$OMEGA_MV_DIR/$p"
      done < "$OMEGA_MV_DIR/seed/ng/ng.units"
    } > "$TMP_NG"
    "$OMC_BIN" < "$TMP_NG" > "$NG_BIN.tmp"
    rm -f "$TMP_NG"
    chmod +x "$NG_BIN.tmp"
    codesign --force --sign - "$NG_BIN.tmp" >/dev/null 2>&1
    mv -f "$NG_BIN.tmp" "$NG_BIN"
  fi

  TMP_MAC="/tmp/omega-cockpit-macos-$$.om"
  TMP_IR="/tmp/omega-cockpit-macos-$$.ir"
  TMP_OPT="/tmp/omega-cockpit-macos-$$.opt.ir"
  cat "$SRC_DIR/mac_control.om" \
      "$SRC_DIR/task_store.om" \
      "$SRC_DIR/droid_bridge.om" \
      "$SRC_DIR/coordinator.om" \
      "$SRC_DIR/dispatcher.om" \
      "$SRC_DIR/hub_http.om" > "$TMP_MAC"
  { printf '@ng front-ir\n'; cat "$TMP_MAC"; } | "$NG_BIN" > "$TMP_IR"
  { printf '@ng opt\n'; cat "$TMP_IR"; } | "$NG_BIN" > "$TMP_OPT"
  OUT_MAC="$BIN_DIR/omega-studio-hub-macos"
  { printf '@ng a64 macho\n'; cat "$TMP_OPT"; } | "$NG_BIN" > "$OUT_MAC.tmp"
  rm -f "$TMP_MAC" "$TMP_IR" "$TMP_OPT"
  chmod +x "$OUT_MAC.tmp"
  codesign --force --sign - "$OUT_MAC.tmp" >/dev/null 2>&1
  mv -f "$OUT_MAC.tmp" "$OUT_MAC"
  ln -sf omega-studio-hub-macos "$BIN_DIR/omega-studio-hub"
  SHA_MAC="$(shasum -a 256 "$OUT_MAC" | awk '{print $1}')"
  echo "BUILT_MACOS_HUB $OUT_MAC sha256=$SHA_MAC"

  TMP_APP_IR="/tmp/omega-cockpit-app-$$.ir"
  TMP_APP_OPT="/tmp/omega-cockpit-app-$$.opt.ir"
  { printf '@ng front-ir\n'; cat "$SRC_DIR/studio_app_macos.om"; } | "$NG_BIN" > "$TMP_APP_IR"
  { printf '@ng opt\n'; cat "$TMP_APP_IR"; } | "$NG_BIN" > "$TMP_APP_OPT"
  OUT_APP="$BIN_DIR/omega-studio-app-macos"
  { printf '@ng a64 macho\n'; cat "$TMP_APP_OPT"; } | "$NG_BIN" > "$OUT_APP.tmp"
  rm -f "$TMP_APP_IR" "$TMP_APP_OPT"
  chmod +x "$OUT_APP.tmp"
  codesign --force --sign - "$OUT_APP.tmp" >/dev/null 2>&1
  mv -f "$OUT_APP.tmp" "$OUT_APP"
  SHA_APP="$(shasum -a 256 "$OUT_APP" | awk '{print $1}')"
  echo "BUILT_MACOS_APP $OUT_APP sha256=$SHA_APP"
else
  ln -sf omega-studio-hub-linux-aarch64 "$BIN_DIR/omega-studio-hub"
fi
