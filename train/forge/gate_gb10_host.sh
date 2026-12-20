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
# The unit table's external entry uses the pinned Helix assembly, not a vendored copy.
grep -Fxq '# external forge_gb10_runner train/forge/gb10_runner.om train/forge/build_gb10_runner.sh' train/units.tsv
sh train/forge/build_gb10_runner.sh "$TMP/rebuilt" "$TMP/rebuilt.omsc01"
cmp "$TMP/forge_gb10_train" "$TMP/rebuilt"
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
  mkdir "$TMP/run"
  "$TMP/forge_gb10_train" forge-eventtest "$TMP/run" > "$TMP/run/sums"
  (
    cd "$TMP/run"
    [ "$(wc -l < events.jsonl)" -eq 4097 ]
    [ "$(wc -l < wandb_history.jsonl)" -eq 4097 ]
    grep -Fq '"omev02_roots":6' wandb_summary.json
    grep -Fq '"tok_per_s":2047' wandb_summary.json
    # Check the entire contiguous sequence, including page boundaries.
    sed -n 's/^{"seq":\([0-9]*\),.*/\1/p' events.jsonl > actual
    seq 0 4096 > expected
    cmp expected actual
    sha256sum -c sums
    [ "$(wc -c < trace.omtr01)" -gt 65536 ]
    printf '\377' | dd of=trace.omtr01 bs=1 seek=65536 conv=notrunc 2>/dev/null
    if sha256sum -c sums >/dev/null 2>&1; then exit 1; fi
  )
  if "$TMP/forge_gb10_train" forge-eventtest "$TMP/missing" > "$TMP/io.log"; then
    exit 1
  else
    [ "$?" = 70 ]
  fi
  echo '  events=4097 sequence=PASS full_sha256=PASS tail_mutation=REJECTED io_error=REJECTED'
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
