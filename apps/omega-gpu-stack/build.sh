#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Deterministic 2x Pure Seeded OM-2 build for apps/omega-gpu-stack.
# Zero C, zero gcc, zero Python, zero CUDA toolkit, zero JVM.
set -eu

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
APP="$ROOT/apps/omega-gpu-stack"
OMC="$ROOT/seed/out/omc"
OUT="$APP/build"
B1="$OUT/.pass1"
B2="$OUT/.pass2"

if [ ! -x "$OMC" ]; then
  echo "ERROR: missing compiler $OMC" >&2
  exit 1
fi

# Verify zero C/Python/Java/CUDA source files live inside apps/omega-gpu-stack
BAD=$(find "$APP" -maxdepth 3 \( -name '*.c' -o -name '*.h' -o -name '*.cc' -o -name '*.cpp' -o -name '*.cu' -o -name '*.py' -o -name '*.java' -o -name '*.class' -o -name '*.jar' \) 2>/dev/null || true)
if [ -n "$BAD" ]; then
  echo "ERROR: forbidden non-Omega source/runtime files found:" >&2
  echo "$BAD" >&2
  exit 1
fi

rm -rf "$B1" "$B2"
mkdir -p "$OUT" "$B1" "$B2"

# Exact link order from shared ABI contract
BASE_GPU="
$ROOT/si/directives/om2.om
$ROOT/om/encoder/bw_enc_sm121.om
$ROOT/gpu/nvidia/native/nvrm/context.om
$ROOT/gpu/nvidia/native/blackwell/vector.om
$ROOT/gpu/nvidia/native/blackwell/launch.om
$ROOT/gpu/nvidia/native/blackwell/batch.om
$APP/common.om
$APP/gb10_exec.om
"

build_and_verify() {
  name="$1"
  shift
  for f in "$@"; do
    if [ ! -f "$f" ]; then
      echo "FAIL $name: missing required source $f" >&2
      exit 1
    fi
  done

  echo "BUILD $name (pass 1/2)..."
  cat "$@" | timeout --kill-after=10s 120s "$OMC" > "$B1/$name"
  chmod +x "$B1/$name"

  echo "BUILD $name (pass 2/2)..."
  cat "$@" | timeout --kill-after=10s 120s "$OMC" > "$B2/$name"
  chmod +x "$B2/$name"

  h1=$(sha256sum "$B1/$name" | awk '{print $1}')
  h2=$(sha256sum "$B2/$name" | awk '{print $1}')
  if [ "$h1" != "$h2" ]; then
    echo "FAIL determinism mismatch for $name: $h1 != $h2" >&2
    exit 1
  fi

  # Verify ELF is fully static (zero dynamic loader / shared library dependencies)
  if command -v readelf >/dev/null 2>&1; then
    dyn=$(readelf -d "$B1/$name" 2>/dev/null || true)
    if printf '%s\n' "$dyn" | grep -q 'NEEDED'; then
      echo "FAIL dynamic library dependency detected in $name:" >&2
      echo "$dyn" >&2
      exit 1
    fi
    if printf '%s\n' "$dyn" | grep -qiE 'cuda|jvm|python|libc\.so'; then
      echo "FAIL forbidden runtime dependency detected in $name" >&2
      exit 1
    fi
  fi

  bytes=$(wc -c < "$B1/$name" | tr -d ' ')
  mv -f "$B1/$name" "$OUT/$name"
  rm -f "$B2/$name"
  echo "OK   $name  bytes=$bytes  sha256=$h1  static=yes"
}

# 1. Standalone core gate (cells 0..9)
# shellcheck disable=SC2086
build_and_verify test_core $BASE_GPU "$APP/stack_cells_core.om" "$APP/test_core.om"

# 2. Standalone libs gate (cells 10..19)
# shellcheck disable=SC2086
build_and_verify test_libs $BASE_GPU "$APP/stack_cells_core.om" "$APP/stack_cells_libs.om" "$APP/test_libs.om"

# 3. Standalone Scene 1 Ink gate (minimal link order per scene-ink #16)
build_and_verify ink_gate \
  "$ROOT/si/directives/om2.om" \
  "$ROOT/om/encoder/bw_enc_sm121.om" \
  "$APP/ink_sim.om" \
  "$APP/ink_gate.om"

# 4. Standalone Scene 2 Galaxy gate (minimal link order per scene-galaxy #10)
build_and_verify galaxy_gate \
  "$ROOT/si/directives/om2.om" \
  "$ROOT/om/encoder/bw_enc_sm121.om" \
  "$APP/galaxy_sim.om" \
  "$APP/galaxy_gate.om"

# 5. Unified 20/20 CLI binary
# shellcheck disable=SC2086
build_and_verify omega-gpu-stack $BASE_GPU \
  "$APP/stack_cells_core.om" \
  "$APP/stack_cells_libs.om" \
  "$APP/stack_cli.om"

# 6. Unified Pure-OM-2 web showcase server (Linux AArch64 ELF64)
# shellcheck disable=SC2086
build_and_verify omega-gpu-stack-web $BASE_GPU \
  "$APP/stack_cells_core.om" \
  "$APP/stack_cells_libs.om" \
  "$APP/ink_sim.om" \
  "$APP/galaxy_sim.om" \
  "$APP/web_server.om" \
  "$APP/os_linux.om"

# 7. Unified Pure-OM-2 web showcase server (macOS Apple Silicon arm64 Mach-O)
MAC_GX="$OUT/.gb10_sass_only.om"
awk '/^fn gx_fail /{exit} {print}' "$APP/gb10_exec.om" > "$MAC_GX"
if ! grep -q '^fn gx_finalize ' "$MAC_GX" || grep -q 'nvfull' "$MAC_GX"; then
  echo "FAIL extracting SASS-only prefix from gb10_exec.om" >&2
  rm -f "$MAC_GX"
  exit 1
fi
echo "BUILD omega-gpu-stack-web-macos (pass 1/2)..."
{
  printf 'target a64macos\n'
  cat "$ROOT/si/directives/om2.om" \
      "$ROOT/om/encoder/bw_enc_sm121.om" \
      "$APP/common.om" \
      "$MAC_GX" \
      "$APP/gb10_stub_macos.om" \
      "$APP/stack_cells_core.om" \
      "$APP/stack_cells_libs.om" \
      "$APP/ink_sim.om" \
      "$APP/galaxy_sim.om" \
      "$APP/web_server.om" \
      "$APP/os_macos.om"
} | timeout --kill-after=10s 120s "$OMC" > "$B1/omega-gpu-stack-web-macos"
echo "BUILD omega-gpu-stack-web-macos (pass 2/2)..."
{
  printf 'target a64macos\n'
  cat "$ROOT/si/directives/om2.om" \
      "$ROOT/om/encoder/bw_enc_sm121.om" \
      "$APP/common.om" \
      "$MAC_GX" \
      "$APP/gb10_stub_macos.om" \
      "$APP/stack_cells_core.om" \
      "$APP/stack_cells_libs.om" \
      "$APP/ink_sim.om" \
      "$APP/galaxy_sim.om" \
      "$APP/web_server.om" \
      "$APP/os_macos.om"
} | timeout --kill-after=10s 120s "$OMC" > "$B2/omega-gpu-stack-web-macos"
rm -f "$MAC_GX"
mh1=$(sha256sum "$B1/omega-gpu-stack-web-macos" | awk '{print $1}')
mh2=$(sha256sum "$B2/omega-gpu-stack-web-macos" | awk '{print $1}')
if [ "$mh1" != "$mh2" ]; then
  echo "FAIL determinism mismatch for omega-gpu-stack-web-macos: $mh1 != $mh2" >&2
  exit 1
fi
mfile=$(file "$B1/omega-gpu-stack-web-macos")
case "$mfile" in
  *"Mach-O 64-bit arm64 executable"*) ;;
  *) echo "FAIL unexpected macOS binary format: $mfile" >&2; exit 1 ;;
esac
mbytes=$(wc -c < "$B1/omega-gpu-stack-web-macos" | tr -d ' ')
chmod +x "$B1/omega-gpu-stack-web-macos"
mv -f "$B1/omega-gpu-stack-web-macos" "$OUT/omega-gpu-stack-web-macos"
rm -f "$B2/omega-gpu-stack-web-macos"
echo "OK   omega-gpu-stack-web-macos  bytes=$mbytes  sha256=$mh1  format=Mach-O-arm64"

rm -rf "$B1" "$B2"

echo "DONE: zero C/Python/CUDA/JVM dependencies verified."
