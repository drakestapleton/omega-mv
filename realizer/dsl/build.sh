#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Build pure seeded OM-2 Rung 4 fused DSL compiler (dsl_fuse) and run positive + 3 negative controls.
# Zero Python, zero C, zero gcc, zero FFI between DSL strands.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO=$(CDPATH= cd -- "$ROOT/../.." && pwd)
BUILD="${DSL_BUILD_DIR:-$ROOT/build}"
INSP="${OMEGA_INSPECTOR_DIR:-$REPO/../omega-inspector}"
UNAME_S=$(uname -s)

if [ -n "${OMC:-}" ]; then
  OMC_BIN="$OMC"
elif [ "$UNAME_S" = "Darwin" ] && [ -x "$REPO/seed/out/omc-macos" ]; then
  OMC_BIN="$REPO/seed/out/omc-macos"
else
  OMC_BIN="$REPO/seed/out/omc"
fi

if [ -n "${DSL_TARGET:-}" ]; then
  TARGET_NAME="$DSL_TARGET"
elif [ "$UNAME_S" = "Darwin" ]; then
  TARGET_NAME="a64macos"
else
  TARGET_NAME="a64linux"
fi

if [ "$TARGET_NAME" = "a64macos" ]; then
  TARGET_HDR="target a64macos"
  EMIT_TARGET='text ds_t_target "target a64macos\n"'
else
  TARGET_HDR=""
  EMIT_TARGET='text ds_t_target ""'
fi
O_WCT=577

[ -x "$OMC_BIN" ] || { echo "build.sh: missing omc at $OMC_BIN" >&2; exit 2; }
[ -f "$INSP/src/core/capsule.om" ] || { echo "build.sh: missing omega-inspector at $INSP" >&2; exit 2; }
[ -f "$INSP/src/core/eng_pnp_zeon.om" ] || { echo "build.sh: missing eng_pnp_zeon.om at $INSP" >&2; exit 2; }

mkdir -p "$BUILD"
FULL="$BUILD/dsl_fuse.full.om"
OUT="$BUILD/dsl_fuse.tmp"

{
  if [ -n "$TARGET_HDR" ]; then
    printf '%s\n' "$TARGET_HDR"
  fi
  printf 'om2\n'
  printf 'const DSL_O_RDONLY int 0\n'
  printf 'const DSL_O_WCT    int %s\n' "$O_WCT"
  printf '%s\n' "$EMIT_TARGET"
  # 1. sha256-om2.om (portable rename without GNU \b)
  sed -E \
    -e 's/^export fn /fn /' \
    -e 's/^fn finish /fn sha_finish /' \
    -e 's/^fn iv /fn sha_iv /' \
    -e 's/(^|[^A-Za-z0-9_])finish([^A-Za-z0-9_]|$)/\1sha_finish\2/g' \
    -e 's/(^|[^A-Za-z0-9_])iv([^A-Za-z0-9_]|$)/\1sha_iv\2/g' \
    -e '/^om2$/d' \
    "$REPO/om/sha256/sha256-om2.om"
  # 2. core/physis verbatim (types, units, intervals, witness, graph, forward, inverse, barrier)
  cat "$REPO/core/physis/types.om" \
      "$REPO/core/physis/units.om" \
      "$REPO/core/physis/intervals.om" \
      "$REPO/core/physis/witness.om" \
      "$REPO/core/physis/graph.om" \
      "$REPO/core/physis/forward.om" \
      "$REPO/core/physis/inverse.om" \
      "$REPO/core/physis/barrier.om"
  # 3. omega-inspector core verbatim + eng_pnp_zeon collision renames (portable POSIX sed)
  cat "$INSP/src/core/defs.om"
  printf 'fn os_write_stdout_out n ulong to long\n  ret write 1 g_out 0 n\nend\n'
  cat "$INSP/src/core/codec.om" \
      "$INSP/src/core/capsule.om"
  sed -E \
    -e '/^(note |text )/!s/(^|[^A-Za-z0-9_])pslim([^A-Za-z0-9_]|$)/\1pz_pslim\2/g' \
    -e '/^(note |text )/!s/(^|[^A-Za-z0-9_])rk([^A-Za-z0-9_]|$)/\1pz_rk\2/g' \
    -e '/^(note |text )/!s/(^|[^A-Za-z0-9_])tl([^A-Za-z0-9_]|$)/\1pz_tl\2/g' \
    "$INSP/src/core/eng_pnp_zeon.om"
  # 4. Rung 4 DSL modules
  cat "$ROOT/dsl_units.om" \
      "$ROOT/dsl_fsm.om" \
      "$ROOT/dsl_fuse.om"
} > "$FULL"

"$OMC_BIN" < "$FULL" > "$OUT" 2> "$BUILD/omc.err" || {
  cat "$BUILD/omc.err" >&2
  rm -f "$OUT"
  exit 1
}
chmod 755 "$OUT"
if [ "$UNAME_S" = "Darwin" ] && [ "$TARGET_NAME" = "a64macos" ]; then
  codesign --force --sign - "$OUT" >/dev/null
fi
mv -f "$OUT" "$BUILD/dsl_fuse"
sha256sum "$BUILD/dsl_fuse" 2>/dev/null || shasum -a 256 "$BUILD/dsl_fuse"
