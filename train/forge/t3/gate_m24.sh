#!/usr/bin/env sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# train/forge/t3/gate_m24.sh: Phase 3 Milestone M2.4 verification gate.
# Verifies eigh_fast.om, optim_v9.om (#424/#434 optimizer stack), Track 3
# sym_teleport.om/eigen_swa.om interop, all 5/5 PyTorch H200 golden optimizer
# sub-op dumps in track2_golden.tar.gz, 672B OMSC01 capsule + rc=61 tamper,
# and x86linux cross-build.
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
FORGE_CORE="train/forge/core/strand_io.om train/forge/formats/toml_cfg.om train/forge/formats/bpe_train.om train/forge/core/model_dense.om train/forge/core/optim.om train/forge/core/sched.om train/forge/core/loss.om train/forge/core/loss_scale.om train/forge/core/sym_teleport.om train/forge/core/eigen_swa.om"
T3_OPT="train/forge/t3/eigh_fast.om train/forge/t3/optim_v9.om"
SCAN_FILES="train/forge/t3/eigh_fast.om train/forge/t3/optim_v9.om train/forge/t3/test_m24_optim.om"
SUITE="train/forge/t3/test_m24_optim.om"

INSPECTOR="${OMEGA_INSPECTOR:-/Users/drakestapleton/.local/bin/omega-inspector}"
DEFAULT_GOLD="/Users/drakestapleton/.gemini/antigravity/brain/0cc338e0-80a9-4d18-943d-8ffc0d0586a0/scratch/track1_h200/track2_golden.tar.gz"
GOLD_TAR="${TRACK2_GOLDEN_TAR:-$DEFAULT_GOLD}"

OS="$(uname -s)"
ARCH="$(uname -m)"

echo "[gate_m24] 1/4: omega-inspector strict scan + 672B OMSC01 capsule"
if [ -x "$INSPECTOR" ]; then
  for f in $SCAN_FILES; do
    "$INSPECTOR" scan --strict "$f" >/dev/null
  done
  "$INSPECTOR" scan --strict "$SUITE" --capsule-out "$TMP/m24.cap" >/dev/null
  CAP_SZ="$(wc -c < "$TMP/m24.cap" | tr -d ' ')"
  [ "$CAP_SZ" = "672" ]
  "$INSPECTOR" verify-capsule "$TMP/m24.cap" >/dev/null
  cp "$TMP/m24.cap" "$TMP/m24_bad.cap"
  dd if="$TMP/m24_bad.cap" of="$TMP/b16.bin" bs=1 skip=16 count=1 2>/dev/null
  b="$(od -An -tu1 "$TMP/b16.bin" | tr -d ' ')"
  nb=$(( b ^ 1 ))
  printf "\\$(printf '%03o' "$nb")" | dd of="$TMP/m24_bad.cap" bs=1 seek=16 count=1 conv=notrunc 2>/dev/null
  set +e
  "$INSPECTOR" verify-capsule "$TMP/m24_bad.cap" >/dev/null 2>&1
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
  set +e
  if [ "$OS" = "Darwin" ]; then
    OMC_BIN="${OMC_BIN:-/Users/drakestapleton/.local/bin/omc}"
    { printf 'target a64macos\nom2\n'; cat $DEPS $FORGE_CORE $T3_OPT "$src"; } | "$OMC_BIN" > "$out"
    chmod +x "$out"
    codesign -s - -f "$out" >/dev/null 2>&1
    RES="$(timeout 120 "$out")"
    RC=$?
  elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
    OMC_BIN="${OMC_BIN:-$ROOT/seed/out/omc}"
    { printf 'om2\n'; cat $DEPS $FORGE_CORE $T3_OPT "$src"; } | "$OMC_BIN" > "$out"
    chmod +x "$out"
    RES="$(timeout 120 "$out")"
    RC=$?
  elif [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
    OMC_BIN="${OMC_BIN:-$ROOT/seed/out/omc-x86_64}"
    { printf 'target x86linux\nom2\n'; cat $DEPS $FORGE_CORE $T3_OPT "$src"; } | "$OMC_BIN" > "$out"
    chmod +x "$out"
    RES="$(timeout 120 "$out")"
    RC=$?
  else
    echo "FAIL: unsupported host $OS/$ARCH" >&2
    exit 1
  fi
  set -e
  echo "  $OS/$ARCH: $RES"
  if [ "$RC" -ne 0 ]; then
    echo "FAIL: $src exited rc=$RC" >&2
    exit "$RC"
  fi
  case "$RES" in
    *"$expect"*) ;;
    *) echo "FAIL: expected '$expect' in output: $RES" >&2; exit 1 ;;
  esac
}

echo "[gate_m24] 2/4: PyTorch Track 1 golden optimizer parity + unit suite ($OS/$ARCH)"
if [ ! -f "$GOLD_TAR" ]; then
  echo "FAIL: golden fixture tarball not found: $GOLD_TAR" >&2
  exit 1
fi
mkdir -p "$TMP/gold"
tar -xzf "$GOLD_TAR" -C "$TMP/gold"
if [ -e /tmp/track2_golden ]; then
  echo "FAIL: /tmp/track2_golden already exists; remove stale link before running gate_m24.sh" >&2
  exit 1
fi
GOLD_LINK="/tmp/track2_golden"
ln -s "$TMP/gold/track2_golden" "$GOLD_LINK"
compile_and_run "$SUITE" "$TMP/test_m24_optim" "TEST_M24 PASS checks="
rm -f "$GOLD_LINK"
GOLD_LINK=""

echo "[gate_m24] 3/4: arena undersized-buffer trap 3 refusals + x86_64 cross-compile"
cat > "$TMP/neg_ns5.om" <<'EOF'
fn main to long
  x = new f64 16 0.0f64
  o = new f64 16 0.0f64
  w = new f64 8 0.0f64
  put w 0 4.0f64
  put w 1 4.0f64
  put w 2 1.0f64
  put w 3 0.0f64
  ov9_ns5_arena x o w
  ret 0
end
EOF
cat > "$TMP/neg_kls.om" <<'EOF'
fn main to long
  q = new f64 16 0.0f64
  o = new f64 16 0.0f64
  d = new f64 8 0.0f64
  put d 0 4.0f64
  put d 1 0.001f64
  rc = ov9_kls_invsqrt_eigh_arena q o d
  ret long rc
end
EOF
run_neg_trap() {
  src="$1"
  out="$2"
  label="$3"
  set +e
  if [ "$OS" = "Darwin" ]; then
    OMC_BIN="${OMC_BIN:-/Users/drakestapleton/.local/bin/omc}"
    { printf 'target a64macos\nom2\n'; cat $DEPS $FORGE_CORE $T3_OPT "$src"; } | "$OMC_BIN" > "$out"
    chmod +x "$out"
    codesign -s - -f "$out" >/dev/null 2>&1
  elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
    OMC_BIN="${OMC_BIN:-$ROOT/seed/out/omc}"
    { printf 'om2\n'; cat $DEPS $FORGE_CORE $T3_OPT "$src"; } | "$OMC_BIN" > "$out"
    chmod +x "$out"
  else
    OMC_BIN="${OMC_BIN:-$ROOT/seed/out/omc-x86_64}"
    { printf 'target x86linux\nom2\n'; cat $DEPS $FORGE_CORE $T3_OPT "$src"; } | "$OMC_BIN" > "$out"
    chmod +x "$out"
  fi
  timeout 60 "$out" >/dev/null 2>&1
  NRC=$?
  set -e
  if [ "$NRC" -ne 103 ]; then
    echo "FAIL: $label expected trap 3 (rc=103), got rc=$NRC" >&2
    exit 1
  fi
  echo "  $label: refused rc=$NRC"
}
run_neg_trap "$TMP/neg_ns5.om" "$TMP/neg_ns5" "neg_ns5_arena_undersized"
run_neg_trap "$TMP/neg_kls.om" "$TMP/neg_kls" "neg_kls_arena_undersized"
if [ "$OS" = "Darwin" ]; then
  OMC_BIN="${OMC_BIN:-/Users/drakestapleton/.local/bin/omc}"
  { printf 'target x86linux\nom2\n'; cat $DEPS $FORGE_CORE $T3_OPT "$SUITE"; } | "$OMC_BIN" > "$TMP/test_m24_x86"
  [ -s "$TMP/test_m24_x86" ]
  echo "  x86_64_cross: ELF built ($(wc -c < "$TMP/test_m24_x86" | tr -d ' ') bytes)"
else
  echo "  x86_64_cross: SKIPPED (host is $OS)"
fi

echo "[gate_m24] 4/4: GATE_M24 PASS"
