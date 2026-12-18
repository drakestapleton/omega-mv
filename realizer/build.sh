#!/bin/sh
# Build pure seeded OM-2 omega-realizer linking ALL 5 real organs in one binary:
#   1. omega-mv/seed/omc/omc.om (CoW fork clone, zero execve, zero temp files)
#   2. omega-inspector/src/core/{defs,codec,capsule}.om + static hazard scan
#   3. omega-mv/core/physis/{types,units,witness,barrier}.om
#   4. mind4d OM4D02/M4D2 isolated positive + mutant replay
#   5. omega-evidentia/src/evidentia_kernel_v2.om (in-process verify_gRaw_full)
#   + Unified dynamic-pool Cortex (Spark CXLOG001 ops 1..7 + Astra/Realizer ops 8..12)
# Zero Python, zero C, zero gcc, zero JSON-RPC between internal organs.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO=$(CDPATH= cd -- "$ROOT/.." && pwd)
BUILD="$ROOT/build"
OMC="${OMC:-$REPO/seed/out/omc}"
INSP="${OMEGA_INSPECTOR_DIR:-$REPO/../omega-inspector}"
EV2="${OMEGA_EVIDENTIA_DIR:-$REPO/../omega-evidentia}"
TARGET_HDR="${REALIZER_TARGET:-}"

[ -x "$OMC" ] || { echo "build.sh: missing executable omc at $OMC" >&2; exit 2; }
[ -f "$INSP/src/core/capsule.om" ] || { echo "build.sh: missing omega-inspector at $INSP (set OMEGA_INSPECTOR_DIR)" >&2; exit 2; }
[ -f "$EV2/src/evidentia_kernel_v2.om" ] || { echo "build.sh: missing omega-evidentia at $EV2 (set OMEGA_EVIDENTIA_DIR)" >&2; exit 2; }

mkdir -p "$BUILD"
FULL="$BUILD/omega-realizer.full.om"
OUT="$BUILD/omega-realizer.tmp"

{
  if [ -n "$TARGET_HDR" ]; then
    printf '%s\n' "$TARGET_HDR"
  fi
  printf 'om2\n'
  # 1. sha256-om2.om first (contains layout shactx 104); rename `finish` -> `sha_finish` and `iv` -> `sha_iv`
  sed -e 's/^export fn /fn /' -e 's/\bfinish\b/sha_finish/g' -e 's/\biv\b/sha_iv/g' "$REPO/om/sha256/sha256-om2.om" | grep -v '^om2$'
  # 2. core/physis foundation + forward/inverse/barrier engine (verbatim, zero edits)
  cat "$REPO/core/physis/types.om" \
      "$REPO/core/physis/units.om" \
      "$REPO/core/physis/intervals.om" \
      "$REPO/core/physis/witness.om" \
      "$REPO/core/physis/graph.om" \
      "$REPO/core/physis/forward.om" \
      "$REPO/core/physis/inverse.om" \
      "$REPO/core/physis/barrier.om"
  # 3. omega-inspector core (verbatim, zero edits)
  cat "$INSP/src/core/defs.om" \
      "$INSP/src/core/codec.om" \
      "$INSP/src/core/capsule.om"
  # 4. omega-evidentia kernel_v2 (rename main + 4 codec helpers colliding with inspector/codec.om)
  #    On macOS, strip LINUX_MAP_BEGIN..LINUX_MAP_END just like omega-evidentia/Makefile.
  ev_src="$EV2/src/evidentia_kernel_v2.om"
  if [ -n "$TARGET_HDR" ]; then
    sed '/^[ ]*note LINUX_MAP_BEGIN$$/,/^[ ]*note LINUX_MAP_END$$/d' "$ev_src"
  else
    cat "$ev_src"
  fi | grep -v '^om2$' | sed \
    -e 's/^fn main /fn rz_ev2_main /' \
    -e '/^note /!{/^text /!{s/\bodec\b/ev2_odec/g; s/\boflush\b/ev2_oflush/g; s/\boput\b/ev2_oput/g; s/\bostr\b/ev2_ostr/g; s/\bblen\b/ev2_blen/g; s/\bcur\b/ev2_cur/g; s/\bfmask\b/ev2_fmask/g; s/\bnb\b/ev2_nb/g; s/\bnexp\b/ev2_nexp/g; s/\bnn\b/ev2_nn/g; s/\boc\b/ev2_oc/g; s/\brk\b/ev2_rk/g; s/\bts\b/ev2_ts/g;}}' \
    -e 's/if or eq a0 ERR_U32 or eq b0 ERR_U32 or eq a1 ERR_U32 eq b1 ERR_U32/if or eq a0 ERR_U32 eq b0 ERR_U32\n        ret 2\n      end\n      if or eq a1 ERR_U32 eq b1 ERR_U32/'
  # 5. real seed/omc/omc.om (wrap only main, a_rdin, a_out, fail + rename 5 OM-1 names colliding with OM-2 keywords)
  grep -v '^om2$' "$REPO/seed/omc/omc.om" | sed \
    -e 's/^fn main /fn rz_omc_main /' \
    -e 's/^fn a_rdin /fn omc_a_rdin_orig /' \
    -e 's/^fn a_out /fn omc_a_out_orig /' \
    -e 's/^fn fail /fn omc_fail_orig /' \
    -e '/^note /!{/^text /!{s/\bat\b/omc_at/g; s/\bbig\b/omc_big/g; s/\brange\b/omc_range/g; s/\bops\b/omc_ops/g; s/\bom2\b/omc_om2/g;}}'
  # 6. OS constants + omega-realizer core, unified Cortex, 5-organ ADMIT, importer, HTTP :18080 parity, and CLI
  case "$TARGET_HDR" in
    *a64macos*) os_src="$ROOT/src/rz_os_macos.om" ;;
    *) os_src="$ROOT/src/rz_os_linux.om" ;;
  esac
  cat "$os_src" \
      "$ROOT/src/rz_core.om" \
      "$ROOT/src/rz_admit_organs.om" \
      "$ROOT/src/rz_cortex.om" \
      "$ROOT/src/rz_import.om" \
      "$ROOT/src/rz_http.om" \
      "$ROOT/src/rz_main.om"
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
mv -f "$OUT" "$BUILD/omega-realizer"
sha256sum "$BUILD/omega-realizer" 2>/dev/null || shasum -a 256 "$BUILD/omega-realizer"
