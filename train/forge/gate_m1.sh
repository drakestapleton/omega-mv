#!/usr/bin/env sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# train/forge/gate_m1.sh: Complete Forge M1 verification gate.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
cd "$ROOT"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

DEPS="gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om gpu/tile/ir.om gpu/tile/omg_strand.om"
M1_LIBS="train/forge/core/strand_io.om train/forge/formats/toml_cfg.om train/forge/formats/bpe_train.om train/forge/core/model_dense.om train/forge/core/optim.om train/forge/core/sched.om train/forge/core/loss.om train/forge/core/loss_scale.om"
ORACLE="train/forge/tests/oracle_m1.om"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"

OS="$(uname -s)"
ARCH="$(uname -m)"

echo "[gate_m1] 1/4: omega-inspector strict scan + 672B OMSC01 capsule"
if [ -x "$INSPECTOR" ]; then
  for f in $M1_LIBS $ORACLE; do
    "$INSPECTOR" scan --strict "$f" >/dev/null
  done
  "$INSPECTOR" scan --strict "$ORACLE" --capsule-out "$TMP/m1.cap" >/dev/null
  CAP_SZ="$(wc -c < "$TMP/m1.cap" | tr -d ' ')"
  [ "$CAP_SZ" = "672" ]
  "$INSPECTOR" verify-capsule "$TMP/m1.cap" >/dev/null
  cp "$TMP/m1.cap" "$TMP/m1_bad.cap"
  # Flip 1 bit in byte 16 of the capsule and confirm rc=61 tamper kill.
  dd if="$TMP/m1_bad.cap" of="$TMP/b16.bin" bs=1 skip=16 count=1 2>/dev/null
  b="$(od -An -tu1 "$TMP/b16.bin" | tr -d ' ')"
  nb=$(( (b ^ 1) ))
  printf "\\$(printf '%03o' "$nb")" | dd of="$TMP/m1_bad.cap" bs=1 seek=16 count=1 conv=notrunc 2>/dev/null
  set +e
  "$INSPECTOR" verify-capsule "$TMP/m1_bad.cap" >/dev/null 2>&1
  TAMPER_RC=$?
  set -e
  [ "$TAMPER_RC" = "61" ]
  echo "  inspector=CLEAN capsule=672B tamper_rc=$TAMPER_RC"
else
  echo "  inspector=SKIPPED (not present on this host)"
fi

echo "[gate_m1] 2/4: compile & run oracle_m1 ($OS/$ARCH)"
if [ "$OS" = "Darwin" ]; then
  OMC_BIN="${OMC_BIN:-$HOME/.local/bin/omc}"
  { printf 'target a64macos\nom2\n'; cat $DEPS $M1_LIBS $ORACLE; } | "$OMC_BIN" > "$TMP/oracle_m1"
  chmod +x "$TMP/oracle_m1"
  codesign -s - -f "$TMP/oracle_m1" >/dev/null 2>&1
  OUT="$("$TMP/oracle_m1")"
  echo "  macos_a64: $OUT"
  case "$OUT" in
    *"ORACLE_M1 PASS checks="*) ;;
    *) echo "FAIL: unexpected oracle output: $OUT" >&2; exit 1 ;;
  esac
  # Cross-compile x86_64 check
  { printf 'target x86linux\nom2\n'; cat $DEPS $M1_LIBS $ORACLE; } | "$OMC_BIN" > "$TMP/oracle_m1_x86"
  [ -s "$TMP/oracle_m1_x86" ]
  echo "  x86_64_cross: ELF built ($(wc -c < "$TMP/oracle_m1_x86" | tr -d ' ') bytes)"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  OMC_BIN="${OMC_BIN:-$ROOT/seed/out/omc}"
  { printf 'om2\n'; cat $DEPS $M1_LIBS $ORACLE; } | "$OMC_BIN" > "$TMP/oracle_m1"
  chmod +x "$TMP/oracle_m1"
  OUT="$("$TMP/oracle_m1")"
  echo "  linux_a64: $OUT"
  case "$OUT" in
    *"ORACLE_M1 PASS checks="*) ;;
    *) echo "FAIL: unexpected oracle output: $OUT" >&2; exit 1 ;;
  esac
  if [ -x "$ROOT/seed/out/omc-x86_64" ] && command -v qemu-x86_64 >/dev/null 2>&1; then
    { printf 'target x86linux\nom2\n'; cat $DEPS $M1_LIBS $ORACLE; } | qemu-x86_64 "$ROOT/seed/out/omc-x86_64" > "$TMP/oracle_m1_x86"
    chmod +x "$TMP/oracle_m1_x86"
    XOUT="$(qemu-x86_64 "$TMP/oracle_m1_x86")"
    echo "  qemu_x86_64: $XOUT"
    case "$XOUT" in
      *"ORACLE_M1 PASS checks="*) ;;
      *) echo "FAIL: unexpected qemu-x86_64 oracle output: $XOUT" >&2; exit 1 ;;
    esac
  fi
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
  OMC_BIN="${OMC_BIN:-$ROOT/seed/out/omc-x86_64}"
  { printf 'target x86linux\nom2\n'; cat $DEPS $M1_LIBS $ORACLE; } | "$OMC_BIN" > "$TMP/oracle_m1"
  chmod +x "$TMP/oracle_m1"
  OUT="$("$TMP/oracle_m1")"
  echo "  linux_x86_64: $OUT"
  case "$OUT" in
    *"ORACLE_M1 PASS checks="*) ;;
    *) echo "FAIL: unexpected oracle output: $OUT" >&2; exit 1 ;;
  esac
else
  echo "FAIL: unsupported host $OS/$ARCH" >&2
  exit 1
fi

echo "[gate_m1] 3/4: Evidentia OMEV02 proof + negative controls"
make -s -f train/forge/proofs/check.mk PROOF_OUT="$TMP" m1

echo "[gate_m1] 4/4: GATE_M1 PASS"
