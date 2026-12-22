#!/usr/bin/env sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# train/forge/gate_gb10_host.sh: Host-only verification gate for Forge GB10 runner (opens no GPU).
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
cd "$ROOT"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
OS="$(uname -s)"
ARCH="$(uname -m)"

echo "[gate_gb10_host] 1/3: inspector + 672B OMSC01 capsule + tamper rc=61"
sh train/forge/build_gb10_runner.sh "$TMP/forge_gb10_train" "$TMP/forge_gb10_train.omsc01"
if [ -x "$INSPECTOR" ]; then
  cp "$TMP/forge_gb10_train.omsc01" "$TMP/bad.omsc01"
  dd if="$TMP/bad.omsc01" of="$TMP/b16.bin" bs=1 skip=16 count=1 2>/dev/null
  b="$(od -An -tu1 "$TMP/b16.bin" | tr -d ' ')"
  nb=$(( b ^ 1 ))
  printf "\\$(printf '%03o' "$nb")" | dd of="$TMP/bad.omsc01" bs=1 seek=16 count=1 conv=notrunc 2>/dev/null
  set +e
  "$INSPECTOR" verify-capsule "$TMP/bad.omsc01" >/dev/null 2>&1
  TRC=$?
  set -e
  [ "$TRC" = "61" ]
  echo "  capsule_tamper_rc=$TRC"
fi

echo "[gate_gb10_host] 2/3: host selftest + uncapped >32 MiB streaming test ($OS/$ARCH)"
if [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  OUT="$("$TMP/forge_gb10_train" forge-selftest)"
  echo "  linux_a64: $OUT"
  case "$OUT" in
    *"FORGE_GB10_SELFTEST PASS checks="*) ;;
    *) echo "FAIL: unexpected selftest output: $OUT" >&2; exit 1 ;;
  esac
  # Create a 40 MiB zero-filled valid u16 token stream (> 32 MiB ODCAP) and verify tail + random pread
  truncate -s 41943040 "$TMP/big40m.tok"
  SOUT="$("$TMP/forge_gb10_train" forge-streamtest "$TMP/big40m.tok")"
  echo "  stream_test: $SOUT"
  case "$SOUT" in
    *"FORGE_STREAMTEST PASS bytes=41943040 tokens=20971520"*) ;;
    *) echo "FAIL: unexpected streamtest output: $SOUT" >&2; exit 1 ;;
  esac
else
  echo "  cross_elf_built: $(wc -c < "$TMP/forge_gb10_train" | tr -d ' ') bytes (host execution runs on Linux/aarch64)"
fi

echo "[gate_gb10_host] 3/3: GATE_GB10_HOST PASS"
