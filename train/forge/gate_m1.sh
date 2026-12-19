#!/usr/bin/env sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# train/forge/gate_m1.sh: Complete Forge M1 verification gate.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
cd "$ROOT"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

DEPS="gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om gpu/tile/ir.om gpu/tile/omg_strand.om"
M1_LIBS="train/forge/core/strand_io.om train/forge/formats/toml_cfg.om train/forge/formats/bpe_train.om train/forge/core/model_dense.om train/forge/core/optim.om train/forge/core/sched.om train/forge/core/loss.om train/forge/core/loss_scale.om"
ORACLE="train/forge/tests/oracle_m1.om"

INSPECTOR="${OMEGA_INSPECTOR:-/Users/drakestapleton/.local/bin/omega-inspector}"
EVIDENTIA_V2="${EVIDENTIA_KERNEL_V2:-/Users/drakestapleton/.local/bin/evidentia_kernel_v2}"
EVIDENTIA_STORE="${EVIDENTIA_STORE:-/Users/drakestapleton/.local/bin/evidentia_store}"
M1_ROOT="4b5798a7b9a69fdb7ff658353929195a5c3a17db4a0764282efdccef8843efa6"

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
  python_or_awk_ok=0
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
  OMC_BIN="${OMC_BIN:-/Users/drakestapleton/.local/bin/omc}"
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
if [ -x "$EVIDENTIA_V2" ]; then
  "$EVIDENTIA_V2" --verify-v2 train/forge/proofs/loss_scale_progress.omev2 --no-axioms --require-root "$M1_ROOT"
  # Negative control 1: bad .evp rejected
  if [ -x "$EVIDENTIA_STORE" ]; then
    set +e
    "$EVIDENTIA_STORE" author train/forge/proofs/loss_scale_progress_bad.evp --out "$TMP/bad.omev2" >/dev/null 2>&1
    BAD_RC=$?
    set -e
    [ "$BAD_RC" -ne 0 ]
    echo "  neg_bad_evp: rejected rc=$BAD_RC"
  fi
  # Negative control 2: 1-bit tampered .omev2 rejected
  cp train/forge/proofs/loss_scale_progress.omev2 "$TMP/tampered.omev2"
  dd if="$TMP/tampered.omev2" of="$TMP/p100.bin" bs=1 skip=100 count=1 2>/dev/null
  b="$(od -An -tu1 "$TMP/p100.bin" | tr -d ' ')"
  nb=$(( (b ^ 1) ))
  printf "\\$(printf '%03o' "$nb")" | dd of="$TMP/tampered.omev2" bs=1 seek=100 count=1 conv=notrunc 2>/dev/null
  set +e
  "$EVIDENTIA_V2" --verify-v2 "$TMP/tampered.omev2" --no-axioms >/dev/null 2>&1
  TAMP_OMEV2_RC=$?
  set -e
  [ "$TAMP_OMEV2_RC" != "0" ]
  echo "  neg_tamper_omev2: rejected rc=$TAMP_OMEV2_RC"
else
  echo "  evidentia: SKIPPED (not present on this host)"
fi

echo "[gate_m1] 4/4: GATE_M1 PASS"
