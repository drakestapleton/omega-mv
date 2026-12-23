#!/bin/sh
# Assemble the Studio Finder app with the existing compiler-locked server build.
set -eu
here=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
root=$(CDPATH= cd -- "$here/../.." && pwd)
out=${1:-"$root/om/bin/Omega Studio Forge.app"}
[ "$(uname -s)/$(uname -m)" = Darwin/arm64 ] || { echo 'Requires Apple silicon' >&2; exit 1; }
[ ! -e "$out" ] && [ ! -L "$out" ] || { echo "Destination exists: $out" >&2; exit 1; }
mkdir -p "$(dirname "$out")"
work=$(mktemp -d "$(dirname "$out")/.build-studio.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
app="$work/Omega Studio Forge.app"
mac="$app/Contents/MacOS"
resources="$app/Contents/Resources"
mkdir -p "$mac" "$resources"
cp "$here/Forge-Info.plist" "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
cp -R "$root/web" "$resources/"
cp "$root/LICENSE" "$root/NOTICE" "$resources/"

# A caller may provide a verified NG. Otherwise build it inside the fresh working directory.
export NG_BIN=${NG_BIN:-"$work/ng"}
OUT_BIN="$mac/omega-verdant-serve" sh "$root/om/server/build-server.sh"
# Reuse the native HUD bindings without dispatching its standalone main.
[ "$(grep -c '^fn main to int$' "$here/studio_hud.om")" = 1 ]
sed '/^fn main to int$/,$d' "$here/studio_hud.om" > "$work/app.om"
cat "$here/forge_app.om" >> "$work/app.om"
{ printf '@ng front-ir\n'; cat "$work/app.om"; } | "$NG_BIN" > "$work/app.ir"
{ printf '@ng opt\n'; cat "$work/app.ir"; } | "$NG_BIN" > "$work/app.opt"
{ printf '@ng a64 macho\n'; cat "$work/app.opt"; } | "$NG_BIN" > "$mac/OmegaStudio"
chmod 755 "$mac/OmegaStudio"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
mv "$app" "$out"
printf 'Built %s\n' "$out"
