#!/usr/bin/env sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# train/forge/gate_m4.sh: Complete Forge M4 verification gate.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
cd "$ROOT"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

DEPS="gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om gpu/tile/ir.om gpu/tile/omg_strand.om"
M1_LIBS="train/forge/core/strand_io.om train/forge/formats/toml_cfg.om train/forge/formats/bpe_train.om train/forge/core/model_dense.om train/forge/core/optim.om train/forge/core/sched.om train/forge/core/loss.om train/forge/core/loss_scale.om"
M2_LIBS="train/forge/formats/npy_npz.om train/forge/data/stream_mix.om train/forge/core/hooks_neuro.om"
M3_LIBS="train/forge/moe/router.om train/forge/moe/compact_mrmoe.om train/forge/moe/rev_feistel.om train/forge/core/gpu_dispatch.om"
M4_LIBS="train/forge/dist/mesh_omnet.om train/forge/dist/fsdp_tp_pp_ep.om train/forge/dist/cp_ring.om train/forge/dist/zero_offload.om train/forge/dist/grad_compress.om"
TEST_M4="train/forge/tests/test_m4.om"

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"


OS="$(uname -s)"
ARCH="$(uname -m)"

echo "[gate_m4] 1/4: omega-inspector strict scan + 672B OMSC01 capsule"
if [ -x "$INSPECTOR" ]; then
  for f in $M4_LIBS $TEST_M4; do
    "$INSPECTOR" scan --strict "$f" >/dev/null
  done
  "$INSPECTOR" scan --strict "$TEST_M4" --capsule-out "$TMP/m4.cap" >/dev/null
  CAP_SZ="$(wc -c < "$TMP/m4.cap" | tr -d ' ')"
  [ "$CAP_SZ" = "672" ]
  "$INSPECTOR" verify-capsule "$TMP/m4.cap" >/dev/null
  cp "$TMP/m4.cap" "$TMP/m4_bad.cap"
  dd if="$TMP/m4_bad.cap" of="$TMP/b16.bin" bs=1 skip=16 count=1 2>/dev/null
  b="$(od -An -tu1 "$TMP/b16.bin" | tr -d ' ')"
  nb=$(( (b ^ 1) ))
  printf "\\$(printf '%03o' "$nb")" | dd of="$TMP/m4_bad.cap" bs=1 seek=16 count=1 conv=notrunc 2>/dev/null
  set +e
  "$INSPECTOR" verify-capsule "$TMP/m4_bad.cap" >/dev/null 2>&1
  TAMPER_RC=$?
  set -e
  [ "$TAMPER_RC" = "61" ]
  echo "  inspector=CLEAN capsule=672B tamper_rc=$TAMPER_RC"
else
  echo "  inspector=SKIPPED (not present on this host)"
fi

echo "[gate_m4] 2/4: compile & run test_m4 ($OS/$ARCH)"
if [ "$OS" = "Darwin" ]; then
  OMC_BIN="${OMC_BIN:-$HOME/.local/bin/omc}"
  { printf 'target a64macos\nom2\n'; cat $DEPS $M1_LIBS $M2_LIBS $M3_LIBS $M4_LIBS $TEST_M4; } | "$OMC_BIN" > "$TMP/test_m4"
  chmod +x "$TMP/test_m4"
  codesign -s - -f "$TMP/test_m4" >/dev/null 2>&1
  OUT="$("$TMP/test_m4")"
  echo "  macos_a64: $OUT"
  case "$OUT" in
    *"TEST_M4 PASS checks="*) ;;
    *) echo "FAIL: unexpected test_m4 output: $OUT" >&2; exit 1 ;;
  esac
  { printf 'target x86linux\nom2\n'; cat $DEPS $M1_LIBS $M2_LIBS $M3_LIBS $M4_LIBS $TEST_M4; } | "$OMC_BIN" > "$TMP/test_m4_x86"
  [ -s "$TMP/test_m4_x86" ]
  echo "  x86_64_cross: ELF built ($(wc -c < "$TMP/test_m4_x86" | tr -d ' ') bytes)"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  OMC_BIN="${OMC_BIN:-$ROOT/seed/out/omc}"
  { printf 'om2\n'; cat $DEPS $M1_LIBS $M2_LIBS $M3_LIBS $M4_LIBS $TEST_M4; } | "$OMC_BIN" > "$TMP/test_m4"
  chmod +x "$TMP/test_m4"
  OUT="$("$TMP/test_m4")"
  echo "  linux_a64: $OUT"
  case "$OUT" in
    *"TEST_M4 PASS checks="*) ;;
    *) echo "FAIL: unexpected test_m4 output: $OUT" >&2; exit 1 ;;
  esac
  if [ -x "$ROOT/seed/out/omc-x86_64" ] && command -v qemu-x86_64 >/dev/null 2>&1; then
    { printf 'target x86linux\nom2\n'; cat $DEPS $M1_LIBS $M2_LIBS $M3_LIBS $M4_LIBS $TEST_M4; } | qemu-x86_64 "$ROOT/seed/out/omc-x86_64" > "$TMP/test_m4_x86"
    chmod +x "$TMP/test_m4_x86"
    XOUT="$(qemu-x86_64 "$TMP/test_m4_x86")"
    echo "  qemu_x86_64: $XOUT"
    case "$XOUT" in
      *"TEST_M4 PASS checks="*) ;;
      *) echo "FAIL: unexpected qemu-x86_64 test_m4 output: $XOUT" >&2; exit 1 ;;
    esac
  fi
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
  OMC_BIN="${OMC_BIN:-$ROOT/seed/out/omc-x86_64}"
  { printf 'target x86linux\nom2\n'; cat $DEPS $M1_LIBS $M2_LIBS $M3_LIBS $M4_LIBS $TEST_M4; } | "$OMC_BIN" > "$TMP/test_m4"
  chmod +x "$TMP/test_m4"
  OUT="$("$TMP/test_m4")"
  echo "  linux_x86_64: $OUT"
  case "$OUT" in
    *"TEST_M4 PASS checks="*) ;;
    *) echo "FAIL: unexpected test_m4 output: $OUT" >&2; exit 1 ;;
  esac
else
  echo "FAIL: unsupported host $OS/$ARCH" >&2
  exit 1
fi

echo "[gate_m4] 3/4: Evidentia OMEV02 proofs + negative controls"
make -s -f train/forge/proofs/check.mk PROOF_OUT="$TMP" m4

echo "[gate_m4] 4/4: GATE_M4 PASS"
