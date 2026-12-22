#!/usr/bin/env sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# train/forge/t3/gate_m21.sh: Phase 3 Milestone M2.1 verification gate.
# Verifies FineWeb10B .bin loader, Track 3 GPT(50304,12,768) CPU reference,
# sym_teleport.om ReLU^2 invariance, eigen_swa.om integration, FD gradients,
# 672B OMSC01 capsule + rc=61 tamper, x86linux cross-build, and optional
# PyTorch H200 track2_golden.tar.gz parity (when fixture tarball is present).
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)"
cd "$ROOT"

TMP="$(mktemp -d)"
GOLD_LINK=""
cleanup() {
  rm -rf "$TMP"
  if [ -n "$GOLD_LINK" ]; then
    rm -f "$GOLD_LINK"
  fi
}
trap cleanup EXIT

DEPS="gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om gpu/tile/ir.om gpu/tile/omg_strand.om"
FORGE_LIBS="train/forge/core/strand_io.om train/forge/formats/toml_cfg.om train/forge/formats/bpe_train.om train/forge/core/model_dense.om train/forge/core/optim.om train/forge/core/sched.om train/forge/core/loss.om train/forge/core/loss_scale.om train/forge/core/sym_teleport.om train/forge/core/eigen_swa.om"
T3_LIBS="train/forge/data/fineweb_bin.om train/forge/t3/model_t3_ref.om"
SCAN_FILES="train/forge/data/fineweb_bin.om train/forge/t3/model_t3_ref.om train/forge/t3/test_m21.om train/forge/t3/test_m21_parity.om"
SUITE="train/forge/t3/test_m21.om"
PARITY="train/forge/t3/test_m21_parity.om"

INSPECTOR="${OMEGA_INSPECTOR:-/Users/drakestapleton/.local/bin/omega-inspector}"
DEFAULT_GOLD="/Users/drakestapleton/.gemini/antigravity/brain/0cc338e0-80a9-4d18-943d-8ffc0d0586a0/scratch/track1_h200/track2_golden.tar.gz"
GOLD_TAR="${TRACK2_GOLDEN_TAR:-$DEFAULT_GOLD}"

OS="$(uname -s)"
ARCH="$(uname -m)"

echo "[gate_m21] 1/4: omega-inspector strict scan + 672B OMSC01 capsule"
if [ -x "$INSPECTOR" ]; then
  for f in $SCAN_FILES; do
    "$INSPECTOR" scan --strict "$f" >/dev/null
  done
  "$INSPECTOR" scan --strict "$SUITE" --capsule-out "$TMP/m21.cap" >/dev/null
  CAP_SZ="$(wc -c < "$TMP/m21.cap" | tr -d ' ')"
  [ "$CAP_SZ" = "672" ]
  "$INSPECTOR" verify-capsule "$TMP/m21.cap" >/dev/null
  cp "$TMP/m21.cap" "$TMP/m21_bad.cap"
  dd if="$TMP/m21_bad.cap" of="$TMP/b16.bin" bs=1 skip=16 count=1 2>/dev/null
  b="$(od -An -tu1 "$TMP/b16.bin" | tr -d ' ')"
  nb=$(( b ^ 1 ))
  printf "\\$(printf '%03o' "$nb")" | dd of="$TMP/m21_bad.cap" bs=1 seek=16 count=1 conv=notrunc 2>/dev/null
  set +e
  "$INSPECTOR" verify-capsule "$TMP/m21_bad.cap" >/dev/null 2>&1
  TAMPER_RC=$?
  set -e
  [ "$TAMPER_RC" = "61" ]
  echo "  inspector=CLEAN capsule=672B tamper_rc=$TAMPER_RC"
else
  echo "  inspector=SKIPPED (not present on this host)"
fi

compile_and_run() {
  src="$1"
  out="$2"
  expect="$3"
  if [ "$OS" = "Darwin" ]; then
    OMC_BIN="${OMC_BIN:-/Users/drakestapleton/.local/bin/omc}"
    { printf 'target a64macos\nom2\n'; cat $DEPS $FORGE_LIBS $T3_LIBS "$src"; } | "$OMC_BIN" > "$out"
    chmod +x "$out"
    codesign -s - -f "$out" >/dev/null 2>&1
    RES="$(timeout 120 "$out")"
  elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
    OMC_BIN="${OMC_BIN:-$ROOT/seed/out/omc}"
    { printf 'om2\n'; cat $DEPS $FORGE_LIBS $T3_LIBS "$src"; } | "$OMC_BIN" > "$out"
    chmod +x "$out"
    RES="$(timeout 120 "$out")"
  elif [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
    OMC_BIN="${OMC_BIN:-$ROOT/seed/out/omc-x86_64}"
    { printf 'target x86linux\nom2\n'; cat $DEPS $FORGE_LIBS $T3_LIBS "$src"; } | "$OMC_BIN" > "$out"
    chmod +x "$out"
    RES="$(timeout 120 "$out")"
  else
    echo "FAIL: unsupported host $OS/$ARCH" >&2
    exit 1
  fi
  echo "  $OS/$ARCH: $RES"
  case "$RES" in
    *"$expect"*) ;;
    *) echo "FAIL: expected '$expect' in output: $RES" >&2; exit 1 ;;
  esac
}

echo "[gate_m21] 2/4: compile & run test_m21 ($OS/$ARCH)"
compile_and_run "$SUITE" "$TMP/test_m21" "TEST_M21 PASS checks="
if [ "$OS" = "Darwin" ]; then
  OMC_BIN="${OMC_BIN:-/Users/drakestapleton/.local/bin/omc}"
  { printf 'target x86linux\nom2\n'; cat $DEPS $FORGE_LIBS $T3_LIBS "$SUITE"; } | "$OMC_BIN" > "$TMP/test_m21_x86"
  [ -s "$TMP/test_m21_x86" ]
  echo "  x86_64_cross: ELF built ($(wc -c < "$TMP/test_m21_x86" | tr -d ' ') bytes)"
fi

echo "[gate_m21] 3/4: PyTorch Track 1 golden parity (track2_golden.tar.gz)"
if [ -f "$GOLD_TAR" ]; then
  mkdir -p "$TMP/gold"
  tar -xzf "$GOLD_TAR" -C "$TMP/gold"
  if [ -e /tmp/track2_golden ]; then
    echo "FAIL: /tmp/track2_golden already exists; remove stale link before running gate_m21.sh" >&2
    exit 1
  fi
  GOLD_LINK="/tmp/track2_golden"
  ln -s "$TMP/gold/track2_golden" "$GOLD_LINK"
  compile_and_run "$PARITY" "$TMP/test_m21_parity" "PARITY_M21 PASS "
  rm -f "$GOLD_LINK"
  GOLD_LINK=""
else
  echo "  parity=NOT_RUN (fixture tarball not found: $GOLD_TAR)"
fi

echo "[gate_m21] 4/4: GATE_M21 PASS"
