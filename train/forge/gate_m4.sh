#!/usr/bin/env sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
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

INSPECTOR="${OMEGA_INSPECTOR:-/Users/drakestapleton/.local/bin/omega-inspector}"
EVIDENTIA_V2="${EVIDENTIA_KERNEL_V2:-/Users/drakestapleton/.local/bin/evidentia_kernel_v2}"
EVIDENTIA_STORE="${EVIDENTIA_STORE:-/Users/drakestapleton/.local/bin/evidentia_store}"

ROOT_CP="0fb9d2019126aa82f224122785cd84d8a04ab3f588fd562689ad0f11e6709e6f"
ROOT_EF="908cfc51a1123f9f3a33ab71715fd52cf0ac57400a195919aa46616df9b74351"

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
  OMC_BIN="${OMC_BIN:-/Users/drakestapleton/.local/bin/omc}"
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
if [ -x "$EVIDENTIA_V2" ]; then
  "$EVIDENTIA_V2" --verify-v2 train/forge/proofs/cp_ring_online_softmax.omev2 --no-axioms --require-root "$ROOT_CP"
  "$EVIDENTIA_V2" --verify-v2 train/forge/proofs/grad_ef_residual_bound.omev2 --no-axioms --require-root "$ROOT_EF"
  for bad_evp in train/forge/proofs/cp_ring_online_softmax_bad.evp train/forge/proofs/grad_ef_residual_bound_bad.evp; do
    if [ -x "$EVIDENTIA_STORE" ]; then
      set +e
      "$EVIDENTIA_STORE" author "$bad_evp" --out "$TMP/bad.omev2" >/dev/null 2>&1
      BAD_RC=$?
      set -e
      [ "$BAD_RC" -ne 0 ]
      echo "  neg_bad_evp ($bad_evp): rejected rc=$BAD_RC"
    fi
  done
  for good_omev2 in train/forge/proofs/cp_ring_online_softmax.omev2 train/forge/proofs/grad_ef_residual_bound.omev2; do
    cp "$good_omev2" "$TMP/tampered.omev2"
    dd if="$TMP/tampered.omev2" of="$TMP/p100.bin" bs=1 skip=100 count=1 2>/dev/null
    b="$(od -An -tu1 "$TMP/p100.bin" | tr -d ' ')"
    nb=$(( (b ^ 1) ))
    printf "\\$(printf '%03o' "$nb")" | dd of="$TMP/tampered.omev2" bs=1 seek=100 count=1 conv=notrunc 2>/dev/null
    set +e
    "$EVIDENTIA_V2" --verify-v2 "$TMP/tampered.omev2" --no-axioms >/dev/null 2>&1
    TAMP_RC=$?
    set -e
    [ "$TAMP_RC" -ne 0 ]
    echo "  neg_tamper_omev2 ($good_omev2): rejected rc=$TAMP_RC"
  done
else
  echo "  evidentia: SKIPPED (not present on this host)"
fi

echo "[gate_m4] 4/4: GATE_M4 PASS"
