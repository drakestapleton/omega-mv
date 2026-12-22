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
OLLM_HEAD="train/omega-llm/native/math.om train/omega-llm/native/data.om train/omega-llm/native/lpool.om train/omega-llm/native/model.om train/omega-llm/native/adam.om train/omega-llm/native/ckpt.om train/omega-llm/native/bpe.om train/omega-llm/native/spec.om train/omega-llm/native/cli.om"
OLLM_TAIL="train/omega-llm/native/noserve.om train/omega-llm/native/gpu/context.om train/omega-llm/native/gpu/vector.om train/omega-llm/native/gpu/launch.om train/omega-llm/native/gpu/batch.om train/omega-llm/native/gpu/gk.om train/omega-llm/native/gpu/gr.om train/omega-llm/native/gpu/gb.om train/omega-llm/native/gpu/gg.om"

OS="$(uname -s)"
ARCH="$(uname -m)"

if [ "$OS" = "Darwin" ]; then
  OMC_BIN="${OMC_BIN:-$HOME/.local/bin/omc}"
  {
    printf 'om2\n'
    cat $FORGE_DEPS $FORGE_LIBS $OLLM_HEAD
    sed 's/^fn main to int$/fn ollm_main to int/' train/omega-llm/native/lio.om
    cat $OLLM_TAIL train/forge/gb10_runner.om
  } | "$OMC_BIN" > "$OUT_BIN"
  chmod +x "$OUT_BIN"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  OMC_BIN="${OMC_BIN:-$ROOT/seed/out/omc}"
  {
    printf 'om2\n'
    cat $FORGE_DEPS $FORGE_LIBS $OLLM_HEAD
    sed 's/^fn main to int$/fn ollm_main to int/' train/omega-llm/native/lio.om
    cat $OLLM_TAIL train/forge/gb10_runner.om
  } | "$OMC_BIN" > "$OUT_BIN"
  chmod +x "$OUT_BIN"
else
  echo "FAIL: unsupported host $OS/$ARCH for build_gb10_runner.sh" >&2
  exit 1
fi

echo "[build_gb10_runner] built $OUT_BIN ($(wc -c < "$OUT_BIN" | tr -d ' ') bytes) on $OS/$ARCH"
