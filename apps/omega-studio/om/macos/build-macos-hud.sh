#!/bin/sh
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
SRC="$SCRIPT_DIR/studio_hud.om"
OUT="${1:-/tmp/omega-studio-hud-macos}"
SPARK="${SPARK:-spark}"
NG_DIR="${NG_DIR:-~/canon/omega-mv}"
REMOTE_TMP="/tmp/omega-verdant-macos-hud"
SSH_OPTS="-o ConnectTimeout=8 -o ServerAliveInterval=15 -o ServerAliveCountMax=3"

echo "[omega-verdant] cross-compiling studio_hud.om via Spark @ng a64 macho..."
scp $SSH_OPTS -q "$SRC" "$SPARK:$REMOTE_TMP.om"

# Single batched SSH command: ensure ng exists, run 3-stage @ng front-ir -> @ng opt -> @ng a64 macho
ssh $SSH_OPTS "$SPARK" "set -eu
  mkdir -p $REMOTE_TMP
  NG_BIN=\$HOME/omega-fleet/bin/ng
  if [ ! -x \"\$NG_BIN\" ]; then
    NG_BIN=$REMOTE_TMP/ng
    if [ ! -x \"\$NG_BIN\" ]; then
      : > $REMOTE_TMP/ng.om
      while read -r _ p; do
        cat $NG_DIR/\$p >> $REMOTE_TMP/ng.om
      done < $NG_DIR/seed/ng/ng.units
      $NG_DIR/seed/out/omc < $REMOTE_TMP/ng.om > \"\$NG_BIN\"
      chmod +x \"\$NG_BIN\"
    fi
  fi
  { printf '@ng front-ir\n'; cat $REMOTE_TMP.om; } | \"\$NG_BIN\" > $REMOTE_TMP/hud.ir
  { printf '@ng opt\n'; cat $REMOTE_TMP/hud.ir; } | \"\$NG_BIN\" > $REMOTE_TMP/hud.opt.ir
  { printf '@ng a64 macho\n'; cat $REMOTE_TMP/hud.opt.ir; } | \"\$NG_BIN\" > $REMOTE_TMP/omega-studio-hud-macos
  ls -la $REMOTE_TMP/omega-studio-hud-macos
"

scp $SSH_OPTS -q "$SPARK:$REMOTE_TMP/omega-studio-hud-macos" "$OUT"
chmod +x "$OUT"
codesign --force --sign - "$OUT"

file "$OUT"
shasum -a 256 "$OUT"
OMEGA_HUD_CHECK=1 "$OUT"
