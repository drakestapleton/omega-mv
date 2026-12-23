#!/bin/sh
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
OM_DIR="$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)"
REPO_DIR="$(CDPATH= cd -- "$OM_DIR/.." && pwd)"
OUT_DIR="${OUT_DIR:-$OM_DIR/bin}"
SHOWCASE_DIR="$REPO_DIR/showcase"
mkdir -p "$OUT_DIR" "$SHOWCASE_DIR"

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

LOCK_FILE="$OM_DIR/omc.lock"
if [ ! -f "$LOCK_FILE" ]; then
  echo "error: missing compiler lock $LOCK_FILE" >&2
  exit 3
fi

case "$OS/$ARCH" in
  Darwin/arm64)  LOCK_KEY="darwin-arm64" ;;
  Linux/aarch64) LOCK_KEY="linux-aarch64" ;;
  *)
    echo "error: unsupported platform $OS/$ARCH" >&2
    exit 1
    ;;
esac

EXPECTED_OMC_SHA="$(sed -n "s/^${LOCK_KEY} = \"\([0-9a-f]\{64\}\)\"$/\1/p" "$LOCK_FILE" | head -n 1)"
if command -v shasum >/dev/null 2>&1; then
  ACTUAL_OMC_SHA="$(shasum -a 256 "$OMC_BIN" | awk '{print $1}')"
else
  ACTUAL_OMC_SHA="$(sha256sum "$OMC_BIN" | awk '{print $1}')"
fi
if [ "$ACTUAL_OMC_SHA" != "$EXPECTED_OMC_SHA" ]; then
  echo "error: omc digest mismatch for $LOCK_KEY: expected=$EXPECTED_OMC_SHA actual=$ACTUAL_OMC_SHA" >&2
  exit 3
fi

# 1. Build frontier_gen (macOS Mach-O + Linux AArch64 static ELF)
if [ "$OS/$ARCH" = "Darwin/arm64" ]; then
  tmp_gm="/tmp/omega-frontier-gen-mac-$$.om"
  { printf 'target a64macos\n'; cat "$SCRIPT_DIR/frontier_gen.om"; } > "$tmp_gm"
  "$OMC_BIN" < "$tmp_gm" > "$OUT_DIR/omega-frontier-gen.tmp"
  rm -f "$tmp_gm"
  chmod +x "$OUT_DIR/omega-frontier-gen.tmp"
  codesign --force --sign - "$OUT_DIR/omega-frontier-gen.tmp" >/dev/null 2>&1
  mv -f "$OUT_DIR/omega-frontier-gen.tmp" "$OUT_DIR/omega-frontier-gen"
  GEN_RUN="$OUT_DIR/omega-frontier-gen"
fi

"$OMC_BIN" < "$SCRIPT_DIR/frontier_gen.om" > "$OUT_DIR/omega-frontier-gen-linux-aarch64.tmp"
chmod +x "$OUT_DIR/omega-frontier-gen-linux-aarch64.tmp"
mv -f "$OUT_DIR/omega-frontier-gen-linux-aarch64.tmp" "$OUT_DIR/omega-frontier-gen-linux-aarch64"
if [ "$OS/$ARCH" != "Darwin/arm64" ]; then
  ln -sf omega-frontier-gen-linux-aarch64 "$OUT_DIR/omega-frontier-gen"
  GEN_RUN="$OUT_DIR/omega-frontier-gen-linux-aarch64"
fi

# 2. Emit Wasm v128 + i64 binary with 2x determinism check
W1="/tmp/omega-frontier-w1-$$.wasm"
W2="/tmp/omega-frontier-w2-$$.wasm"
"$GEN_RUN" > "$W1"
"$GEN_RUN" > "$W2"
cmp -s "$W1" "$W2"
mv -f "$W1" "$SHOWCASE_DIR/omega-frontier-v128.wasm"
rm -f "$W2"

# 3. Build frontier_serve (macOS via Omega NG @ng a64 macho + Linux static ELF via omc)
tmp_sl="/tmp/omega-frontier-serve-linux-$$.om"
cat "$SCRIPT_DIR/frontier_serve_linux.om" "$SCRIPT_DIR/frontier_serve_core.om" > "$tmp_sl"
"$OMC_BIN" < "$tmp_sl" > "$OUT_DIR/omega-frontier-serve-linux-aarch64.tmp"
rm -f "$tmp_sl"
chmod +x "$OUT_DIR/omega-frontier-serve-linux-aarch64.tmp"
mv -f "$OUT_DIR/omega-frontier-serve-linux-aarch64.tmp" "$OUT_DIR/omega-frontier-serve-linux-aarch64"

if [ "$OS/$ARCH" = "Darwin/arm64" ]; then
  OMEGA_MV_DIR="${OMEGA_MV_DIR:-$HOME/workspace/omega-mv}"
  NG_BIN="${NG_BIN:-/tmp/omega-verdant-ng-macos}"
  if [ ! -x "$NG_BIN" ]; then
    tmp_ng_src="/tmp/omega-frontier-ng-$$.om"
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
  tmp_sm="/tmp/omega-frontier-serve-mac-$$.om"
  tmp_ir="/tmp/omega-frontier-serve-mac-$$.ir"
  tmp_opt="/tmp/omega-frontier-serve-mac-$$.opt.ir"
  cat "$SCRIPT_DIR/frontier_serve_macos.om" "$SCRIPT_DIR/frontier_serve_core.om" > "$tmp_sm"
  { printf '@ng front-ir\n'; cat "$tmp_sm"; } | "$NG_BIN" > "$tmp_ir"
  { printf '@ng opt\n'; cat "$tmp_ir"; } | "$NG_BIN" > "$tmp_opt"
  { printf '@ng a64 macho\n'; cat "$tmp_opt"; } | "$NG_BIN" > "$OUT_DIR/omega-frontier-serve.tmp"
  rm -f "$tmp_sm" "$tmp_ir" "$tmp_opt"
  chmod +x "$OUT_DIR/omega-frontier-serve.tmp"
  codesign --force --sign - "$OUT_DIR/omega-frontier-serve.tmp" >/dev/null 2>&1
  mv -f "$OUT_DIR/omega-frontier-serve.tmp" "$OUT_DIR/omega-frontier-serve"
  SRV_RUN="$OUT_DIR/omega-frontier-serve"
else
  ln -sf omega-frontier-serve-linux-aarch64 "$OUT_DIR/omega-frontier-serve"
  SRV_RUN="$OUT_DIR/omega-frontier-serve-linux-aarch64"
fi

# 4. Sync embedded base64 Wasm + SHA-256 into showcase/index.html if present
if [ -f "$SHOWCASE_DIR/index.html" ] && command -v node >/dev/null 2>&1; then
  node -e '
    const fs = require("fs");
    const crypto = require("crypto");
    const wasmPath = process.argv[1];
    const htmlPath = process.argv[2];
    const wasm = fs.readFileSync(wasmPath);
    const b64 = wasm.toString("base64");
    const sha = crypto.createHash("sha256").update(wasm).digest("hex");
    let html = fs.readFileSync(htmlPath, "utf8");
    html = html.replace(/const OMEGA_FRONTIER_WASM_B64 = "[^"]*";/, `const OMEGA_FRONTIER_WASM_B64 = "${b64}";`);
    html = html.replace(/const OMEGA_FRONTIER_WASM_SHA256 = "[^"]*";/, `const OMEGA_FRONTIER_WASM_SHA256 = "${sha}";`);
    html = html.replace(/const OMEGA_FRONTIER_WASM_BYTES = \d+;/, `const OMEGA_FRONTIER_WASM_BYTES = ${wasm.length};`);
    fs.writeFileSync(htmlPath, html);
  ' "$SHOWCASE_DIR/omega-frontier-v128.wasm" "$SHOWCASE_DIR/index.html"
fi

# 5. Run native selftests
"$GEN_RUN" --selftest
OMEGA_SERVE_TEST=1 OMEGA_PORT=18789 "$SRV_RUN" < /dev/null

if command -v shasum >/dev/null 2>&1; then
  W_SHA="$(shasum -a 256 "$SHOWCASE_DIR/omega-frontier-v128.wasm" | awk '{print $1}')"
else
  W_SHA="$(sha256sum "$SHOWCASE_DIR/omega-frontier-v128.wasm" | awk '{print $1}')"
fi
echo "FRONTIER_BUILD_OK wasm_bytes=$(wc -c < "$SHOWCASE_DIR/omega-frontier-v128.wasm" | tr -d ' ') wasm_sha256=$W_SHA"
