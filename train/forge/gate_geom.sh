#!/usr/bin/env sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# train/forge/gate_geom.sh: Complete Forge Geometric Optimizers (Track 3) verification gate.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
cd "$ROOT"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

DEPS="gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om gpu/tile/ir.om gpu/tile/omg_strand.om"
GEOM_LIBS="train/forge/core/strand_io.om train/forge/formats/toml_cfg.om train/forge/formats/bpe_train.om train/forge/core/model_dense.om train/forge/core/optim.om train/forge/core/sched.om train/forge/core/loss.om train/forge/core/loss_scale.om train/forge/core/sym_teleport.om train/forge/core/eigen_swa.om"
SCAN_FILES="train/forge/core/sym_teleport.om train/forge/core/eigen_swa.om train/forge/formats/toml_cfg.om train/forge/tests/test_geom.om"
SUITE="train/forge/tests/test_geom.om"

INSPECTOR="${OMEGA_INSPECTOR:-/Users/drakestapleton/.local/bin/omega-inspector}"
EVIDENTIA_V2="${EVIDENTIA_KERNEL_V2:-/Users/drakestapleton/.local/bin/evidentia_kernel_v2}"
EVIDENTIA_STORE="${EVIDENTIA_STORE:-/Users/drakestapleton/.local/bin/evidentia_store}"
GEOM_ROOT="1b9c8346f2debade13fb1c44707f5a94b0ef7007ba5dc2c54ab81d0c90375392"

OS="$(uname -s)"
ARCH="$(uname -m)"

echo "[gate_geom] 1/4: omega-inspector strict scan + 672B OMSC01 capsule"
if [ -x "$INSPECTOR" ]; then
  for f in $SCAN_FILES; do
    "$INSPECTOR" scan --strict "$f" >/dev/null
  done
  "$INSPECTOR" scan --strict "$SUITE" --capsule-out "$TMP/geom.cap" >/dev/null
  CAP_SZ="$(wc -c < "$TMP/geom.cap" | tr -d ' ')"
  [ "$CAP_SZ" = "672" ]
  "$INSPECTOR" verify-capsule "$TMP/geom.cap" >/dev/null
  cp "$TMP/geom.cap" "$TMP/geom_bad.cap"
  dd if="$TMP/geom_bad.cap" of="$TMP/b16.bin" bs=1 skip=16 count=1 2>/dev/null
  b="$(od -An -tu1 "$TMP/b16.bin" | tr -d ' ')"
  nb=$(( (b ^ 1) ))
  printf "\\$(printf '%03o' "$nb")" | dd of="$TMP/geom_bad.cap" bs=1 seek=16 count=1 conv=notrunc 2>/dev/null
  set +e
  "$INSPECTOR" verify-capsule "$TMP/geom_bad.cap" >/dev/null 2>&1
  TAMPER_RC=$?
  set -e
  [ "$TAMPER_RC" = "61" ]
  echo "  inspector=CLEAN capsule=672B tamper_rc=$TAMPER_RC"
else
  echo "  inspector=SKIPPED (not present on this host)"
fi

echo "[gate_geom] 2/4: compile & run test_geom ($OS/$ARCH)"
if [ "$OS" = "Darwin" ]; then
  OMC_BIN="${OMC_BIN:-/Users/drakestapleton/.local/bin/omc}"
  { printf 'target a64macos\nom2\n'; cat $DEPS $GEOM_LIBS $SUITE; } | "$OMC_BIN" > "$TMP/test_geom"
  chmod +x "$TMP/test_geom"
  codesign -s - -f "$TMP/test_geom" >/dev/null 2>&1
  OUT="$("$TMP/test_geom")"
  echo "  macos_a64: $OUT"
  case "$OUT" in
    *"TEST_GEOM PASS checks="*) ;;
    *) echo "FAIL: unexpected test_geom output: $OUT" >&2; exit 1 ;;
  esac
  { printf 'target x86linux\nom2\n'; cat $DEPS $GEOM_LIBS $SUITE; } | "$OMC_BIN" > "$TMP/test_geom_x86"
  [ -s "$TMP/test_geom_x86" ]
  echo "  x86_64_cross: ELF built ($(wc -c < "$TMP/test_geom_x86" | tr -d ' ') bytes)"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  OMC_BIN="${OMC_BIN:-$ROOT/seed/out/omc}"
  { printf 'om2\n'; cat $DEPS $GEOM_LIBS $SUITE; } | "$OMC_BIN" > "$TMP/test_geom"
  chmod +x "$TMP/test_geom"
  OUT="$("$TMP/test_geom")"
  echo "  linux_a64: $OUT"
  case "$OUT" in
    *"TEST_GEOM PASS checks="*) ;;
    *) echo "FAIL: unexpected test_geom output: $OUT" >&2; exit 1 ;;
  esac
  if [ -x "$ROOT/seed/out/omc-x86_64" ] && command -v qemu-x86_64 >/dev/null 2>&1; then
    { printf 'target x86linux\nom2\n'; cat $DEPS $GEOM_LIBS $SUITE; } | qemu-x86_64 "$ROOT/seed/out/omc-x86_64" > "$TMP/test_geom_x86"
    chmod +x "$TMP/test_geom_x86"
    XOUT="$(qemu-x86_64 "$TMP/test_geom_x86")"
    echo "  qemu_x86_64: $XOUT"
    case "$XOUT" in
      *"TEST_GEOM PASS checks="*) ;;
      *) echo "FAIL: unexpected qemu-x86_64 test_geom output: $XOUT" >&2; exit 1 ;;
    esac
  fi
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
  OMC_BIN="${OMC_BIN:-$ROOT/seed/out/omc-x86_64}"
  { printf 'target x86linux\nom2\n'; cat $DEPS $GEOM_LIBS $SUITE; } | "$OMC_BIN" > "$TMP/test_geom"
  chmod +x "$TMP/test_geom"
  OUT="$("$TMP/test_geom")"
  echo "  linux_x86_64: $OUT"
  case "$OUT" in
    *"TEST_GEOM PASS checks="*) ;;
    *) echo "FAIL: unexpected test_geom output: $OUT" >&2; exit 1 ;;
  esac
else
  echo "FAIL: unsupported host $OS/$ARCH" >&2
  exit 1
fi

echo "[gate_geom] 3/4: Evidentia OMEV02 proof + negative controls"
if [ -x "$EVIDENTIA_V2" ]; then
  "$EVIDENTIA_V2" --verify-v2 train/forge/proofs/geom_opt_invariance.omev2 --no-axioms --require-root "$GEOM_ROOT"
  # Negative control 1: bad .evp (broken ReLU^2 c^-1 exponent) encodes unchecked and MUST fail kernel verification.
  if [ -x "$EVIDENTIA_STORE" ]; then
    set +e
    "$EVIDENTIA_STORE" author train/forge/proofs/geom_opt_invariance_bad.evp "$TMP/bad.omev2" >/dev/null 2>&1
    AUTH_RC=$?
    set -e
    if [ "$AUTH_RC" -eq 0 ]; then
      set +e
      "$EVIDENTIA_V2" --verify-v2 "$TMP/bad.omev2" --no-axioms >/dev/null 2>&1
      BAD_RC=$?
      set -e
    else
      BAD_RC="$AUTH_RC"
    fi
    [ "$BAD_RC" -ne 0 ]
    echo "  neg_bad_evp: auth_rc=$AUTH_RC verify_rc=$BAD_RC"
  fi
  # Negative control 2: 1-bit tampered .omev2 MUST be rejected (rc=74).
  cp train/forge/proofs/geom_opt_invariance.omev2 "$TMP/tampered.omev2"
  dd if="$TMP/tampered.omev2" of="$TMP/p100.bin" bs=1 skip=100 count=1 2>/dev/null
  b="$(od -An -tu1 "$TMP/p100.bin" | tr -d ' ')"
  nb=$(( (b ^ 1) ))
  printf "\\$(printf '%03o' "$nb")" | dd of="$TMP/tampered.omev2" bs=1 seek=100 count=1 conv=notrunc 2>/dev/null
  set +e
  "$EVIDENTIA_V2" --verify-v2 "$TMP/tampered.omev2" --no-axioms >/dev/null 2>&1
  TAMP_OMEV2_RC=$?
  set -e
  [ "$TAMP_OMEV2_RC" = "74" ]
  echo "  neg_tamper_omev2: rejected rc=$TAMP_OMEV2_RC"
else
  echo "  evidentia: SKIPPED (not present on this host)"
fi

echo "[gate_geom] 4/4: GATE_GEOM PASS"
