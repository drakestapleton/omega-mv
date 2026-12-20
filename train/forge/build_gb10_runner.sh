#!/usr/bin/env sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# train/forge/build_gb10_runner.sh: Build Pure Seeded OM-2 Omega Forge GB10 Training Engine.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
cd "$ROOT"

OUT_BIN="${1:-$ROOT/build/forge_gb10_train}"
OUT_CAP="${2:-${OUT_BIN}.omsc01}"
mkdir -p "$(dirname -- "$OUT_BIN")"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
if [ -x "$INSPECTOR" ]; then
  "$INSPECTOR" scan --strict train/forge/r7/step_graph.om >/dev/null
  "$INSPECTOR" scan --strict train/forge/gb10_runner.om --capsule-out "$OUT_CAP" >/dev/null
  CAP_SZ="$(wc -c < "$OUT_CAP" | tr -d ' ')"
  [ "$CAP_SZ" = "672" ]
  "$INSPECTOR" verify-capsule "$OUT_CAP" >/dev/null
  echo "[build_gb10_runner] inspector=CLEAN capsule=$OUT_CAP (672B)"
else
  echo "[build_gb10_runner] inspector=SKIPPED (not present on this host)"
fi

FORGE_DEPS="gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om gpu/tile/ir.om gpu/tile/omg_strand.om"
FORGE_LIBS="train/forge/core/strand_io.om train/forge/formats/toml_cfg.om train/forge/core/sched.om train/forge/core/loss_scale.om train/forge/core/gpu_dispatch.om train/forge/obs/event_log.om train/forge/obs/flamegraph.om train/forge/obs/principia_seal.om"

# Resolve every Helix module from the same committed tree, even in a dirty checkout.
HELIX=${OMEGA_HELIX:-"$HOME/git/omega-helix.git"}
PIN=1e1f30018e1070f1d5fc3b8a31bcffb43e96a9ee
git -C "$HELIX" cat-file -e "$PIN^{commit}" || {
  echo "Missing Helix $PIN in $HELIX (set OMEGA_HELIX to a local repository)" >&2
  exit 1
}
OS="$(uname -s)"
ARCH="$(uname -m)"
case "$OS/$ARCH" in
  Darwin/arm64) OMC_BIN="${OMC_BIN:-$HOME/.local/bin/omc}" ;;
  Linux/aarch64) OMC_BIN="${OMC_BIN:-$ROOT/seed/out/omc}" ;;
  *) echo "Unsupported host $OS/$ARCH" >&2; exit 1 ;;
esac
tmp=$(mktemp -d "${OUT_BIN}.build.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
git -C "$HELIX" archive "$PIN" native > "$tmp/native.tar"
tar -xf "$tmp/native.tar" -C "$tmp"
helix_modules() {
  for module do
    cat "$tmp/native/$module.om"
    printf '\n'
  done
}
helix_source() {
  printf 'om2\n'
  helix_modules net/http net/json net/jsonw math data lpool model adam ckpt bpe spec \
    rev arboris sp_solve spiral apu_weave
  helix_modules omg pillars_cli cli lio
  helix_modules serve gpu/context gpu/vector gpu/launch gpu/batch gpu/gk gpu/gr \
    gpu/gb gpu/gg gpu/gt gpu/gm gpu/ring gpu/ejit apu_fabric_linux apu_fabric_gb10
}

# Both builds need the same syntax fix for the pinned compiler. The reference
# keeps the original Helix CLI, CPU training, optimizer and GPU sources.
patch -s -F0 -p1 -d "$tmp/native" < train/forge/r7/helix-syntax.patch
if [ -n "${FORGE_HELIX_REFERENCE:-}" ]; then
  helix_source > "$tmp/reference.om"
  "$OMC_BIN" < "$tmp/reference.om" > "$tmp/reference"
  chmod +x "$tmp/reference"
  mv "$tmp/reference" "$FORGE_HELIX_REFERENCE"
fi
patch -s -F0 -p1 -d "$tmp/native" < train/forge/helix.patch
{
  helix_source
  cat $FORGE_DEPS $FORGE_LIBS
  cat train/forge/r7/step_graph.om train/forge/gb10_runner.om
} > "$tmp/forge.om"
"$OMC_BIN" < "$tmp/forge.om" > "$tmp/runner"
if [ -z "${FORGE_OMGC:-}" ]; then
  make -s -f gpu/tile/omgc.mk OUT_DIR="$tmp/compiler" OMC="$OMC_BIN" omgc
  FORGE_OMGC="$tmp/compiler/omgc"
fi
"$FORGE_OMGC" --pack-native "$tmp/forge.om" > "$tmp/forge.omg"
"$FORGE_OMGC" --native "$tmp/forge.omg" > "$tmp/omgc-runner"
cmp "$tmp/runner" "$tmp/omgc-runner"
mv "$tmp/omgc-runner" "$tmp/runner"
echo "[build_gb10_runner] omgc native bytes match omc"
chmod +x "$tmp/runner"
mv "$tmp/runner" "$OUT_BIN"
echo "[build_gb10_runner] helix=$PIN built $OUT_BIN ($(wc -c < "$OUT_BIN" | tr -d ' ') bytes) on $OS/$ARCH"
