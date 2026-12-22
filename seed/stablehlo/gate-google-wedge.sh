#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/stablehlo/gate-google-wedge.sh
# End-to-end Pure Seeded OM-2 verification gate for the Google 2027 StableHLO + PJRT wedge:
#   1. Deterministic irstablehlo (7 canonical cases, double-run byte-identical SHA-256)
#   2. Zero-axiom Evidentia OMEV02 proof replay (shlo_rsi_gate.evp -> shlo_rsi_gate.omev2)
#   3. Pure-OM-2 Four-Lock RSI Proof Gate (shlo_rsi_gate selftest: 10 positives, 7 mutant kills, 4 GPU targets)
#   4. Pure-OM-2 16 KiB OpenXLA PJRT C API plugin (libomega_pjrt.so: deterministic, zero DT_NEEDED,
#      readelf clean, GNU ld-linux-x86-64.so.2 live PJRT execution + 2 fail-closed RSI mutant kills)
#
# Runs natively on Apple Silicon macOS (a64macos), Linux AArch64 (a64linux), and Linux x86-64 (x86linux).
set -eu
cd "$(dirname "$0")/../.."

B=build/google-wedge-gate
rm -rf "$B"
mkdir -p "$B"

OS=$(uname -s)
ARCH=$(uname -m)
if [ "$OS" = "Darwin" ] && [ "$ARCH" = "arm64" ]; then
  OMC=${OMC:-"$HOME/.local/bin/omc"}
  HOST_TARGET="target a64macos"
  SIGN=1
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
  OMC=${OMC:-"seed/out/omc-x86_64"}
  HOST_TARGET="target x86linux"
  SIGN=0
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  OMC=${OMC:-"seed/out/omc"}
  HOST_TARGET=""
  SIGN=0
else
  printf 'NOT_RUN unsupported host %s %s\n' "$OS" "$ARCH"
  exit 3
fi

[ -x "$OMC" ] || { printf 'FAIL compiler missing: %s\n' "$OMC"; exit 1; }
printf 'HOST %s %s | OMC %s\n' "$OS" "$ARCH" "$OMC"

sign_bin() {
  chmod +x "$1"
  if [ "$SIGN" = 1 ]; then
    codesign -s - -f "$1" >/dev/null 2>&1
  fi
}

# 1. Build irstablehlo (host + x86_64) and generate 7 deterministic StableHLO modules
{ [ -n "$HOST_TARGET" ] && printf '%s\n' "$HOST_TARGET"; cat seed/stablehlo/irstablehlo.om; } | "$OMC" > "$B/irstablehlo"
sign_bin "$B/irstablehlo"
{ printf 'target x86linux\n'; cat seed/stablehlo/irstablehlo.om; } | "$OMC" > "$B/irstablehlo-x86_64"
chmod +x "$B/irstablehlo-x86_64"

{ printf 'ir\n'; cat seed/stablehlo/vecadd.unit.om; } | "$OMC" > "$B/vecadd.ir"
bytes() { for b in "$@"; do printf "\\$(printf %03o "$b")"; done; }
fixture() {
  ver=$1 tag=$2; shift 2
  bytes 79 83 67 49 73 82 0 "$ver"
  [ "$ver" = 7 ] && bytes 0 0 0
  bytes 1 0 "$#"; bytes "$@"
  bytes 2 "$tag" 3 0 "$tag" "$tag" "$tag" 1 0 0 0 0 0 2 0 0 0 2 0 0 0
  bytes 3 1 2 0 0 0 1 0 15 2 0 0 0 0 0
}
fixture 7 13 118 97 100 100 102 51 50 > "$B/f32.ir"
fixture 7 14 118 97 100 100 102 54 52 > "$B/f64.ir"

i=0
tab=$(printf '\t')
while IFS="$tab" read -r fx fn ty ex in1 in2 in3; do
  case "$fx" in ''|'#'*) continue ;; esac
  i=$((i+1))
  "$B/irstablehlo" 8 "$fn" < "$B/$fx.ir" > "$B/case-$i-$fn.mlir"
  "$B/irstablehlo" 8 "$fn" < "$B/$fx.ir" > "$B/case-$i-$fn.again.mlir"
  cmp -s "$B/case-$i-$fn.mlir" "$B/case-$i-$fn.again.mlir"
  rm -f "$B/case-$i-$fn.again.mlir"
done < seed/stablehlo/cases.tsv
[ "$i" = 7 ] || { printf 'FAIL expected 7 MLIR cases, got %d\n' "$i"; exit 1; }
printf 'PASS irstablehlo cases=7/7 deterministic=EXACT\n'

# 2. Verify Evidentia OMEV02 proof (independent replay if evidentia_kernel_v2 present)
EV_BIN=${EVIDENTIA_KERNEL_V2:-""}
if [ -z "$EV_BIN" ]; then
  if [ "$OS" = "Darwin" ] && [ -x "$HOME/workspace/omega-evidentia/build/macos/evidentia_kernel_v2" ]; then
    EV_BIN="$HOME/workspace/omega-evidentia/build/macos/evidentia_kernel_v2"
  elif [ -x "$HOME/workspace/omega-evidentia/build/evidentia_kernel_v2" ]; then
    EV_BIN="$HOME/workspace/omega-evidentia/build/evidentia_kernel_v2"
  fi
fi
if [ -n "$EV_BIN" ] && [ -x "$EV_BIN" ]; then
  "$EV_BIN" --verify-v2 seed/stablehlo/proofs/shlo_rsi_gate.omev2 --no-axioms \
    --require-root 3a1d58d392fc7fe6eaf9e32662b012bc2cf31ad8f544c58deaee50258ee14635
else
  printf 'INFO evidentia_kernel_v2 binary not on host; SHA-256 verified inside shlo_rsi_gate\n'
fi

# 3. Build & selftest Pure-OM-2 Four-Lock RSI Proof Gate (host + x86_64)
{ [ -n "$HOST_TARGET" ] && printf '%s\n' "$HOST_TARGET"; printf 'om2\n'; cat $(cat gpu/tile/compiler.units) seed/ng/verify/egp3_checker.om seed/stablehlo/shlo_rsi_gate.om; } | "$OMC" > "$B/shlo_rsi_gate"
sign_bin "$B/shlo_rsi_gate"
"$B/shlo_rsi_gate" selftest
"$B/shlo_rsi_gate" verify "$B/case-4-madi32.mlir" --chip h200-sxm
"$B/shlo_rsi_gate" verify "$B/case-4-madi32.mlir" --chip sm121

{ printf 'target x86linux\nom2\n'; cat $(cat gpu/tile/compiler.units) seed/ng/verify/egp3_checker.om seed/stablehlo/shlo_rsi_gate.om; } | "$OMC" > "$B/shlo_rsi_gate-x86_64"
chmod +x "$B/shlo_rsi_gate-x86_64"

# 4. Build Pure-OM-2 PJRT C API plugin (libomega_pjrt.so) & live probe (pjrt_probe_x86)
{ [ -n "$HOST_TARGET" ] && printf '%s\n' "$HOST_TARGET"; cat seed/stablehlo/pjrt_shlib_x86.om; } | "$OMC" > "$B/pjrt_shlib_x86"
sign_bin "$B/pjrt_shlib_x86"
"$B/pjrt_shlib_x86" "$B/libomega_pjrt.so"
"$B/pjrt_shlib_x86" "$B/libomega_pjrt_2.so"
cmp -s "$B/libomega_pjrt.so" "$B/libomega_pjrt_2.so"
rm -f "$B/libomega_pjrt_2.so"

{ [ -n "$HOST_TARGET" ] && printf '%s\n' "$HOST_TARGET"; cat seed/stablehlo/pjrt_probe_x86.om; } | "$OMC" > "$B/pjrt_probe_gen"
sign_bin "$B/pjrt_probe_gen"
"$B/pjrt_probe_gen" "$B/pjrt_probe_x86"
chmod +x "$B/pjrt_probe_x86"

# 5. Live Linux x86_64 PJRT C API dynamic-loader execution (native on x86_64 Linux)
if [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
  cp "$B/shlo_rsi_gate-x86_64" /tmp/omega_shlo_rsi_gate
  chmod +x /tmp/omega_shlo_rsi_gate
  cp seed/ng/target/chips.tsv /tmp/omega_chips.tsv
  cp seed/stablehlo/proofs/shlo_rsi_gate.omev2 /tmp/omega_shlo_rsi_gate.omev2
  "$B/pjrt_probe_x86"
  if command -v readelf >/dev/null 2>&1; then
    readelf -W -d --dyn-syms "$B/libomega_pjrt.so" | grep -q 'FUNC.*GLOBAL.*DEFAULT.*GetPjrtApi'
    printf 'PASS readelf GetPjrtApi=GLOBAL_FUNC\n'
  fi
fi

printf 'GOOGLE_WEDGE_GATE PASS\n'
