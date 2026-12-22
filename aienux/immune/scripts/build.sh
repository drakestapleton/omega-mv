#!/usr/bin/env sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Build all pure seeded OM-2 binaries for omega-immune with pinned omc SHA-256 verification.
set -eu

PIN_OMC_SHA="28fca13d44054e26f78c33d1753fd5c005d08e9144d95985c90bd75b60885072"
OMC="${OMC:-$HOME/canon/omega-mv/seed/out/omc}"
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
BIN="$ROOT/bin"
mkdir -p "$BIN" "$BIN/probes"

if [ ! -x "$OMC" ]; then
  echo "FAIL: omc not found or not executable at $OMC" >&2
  exit 2
fi

GOT_SHA="$(sha256sum "$OMC" | awk '{print $1}')"
if [ "$GOT_SHA" != "$PIN_OMC_SHA" ]; then
  echo "FAIL: omc sha256 mismatch: got=$GOT_SHA pinned=$PIN_OMC_SHA" >&2
  exit 2
fi

compile_om() {
  out="$1"
  shift
  tmp="${out}.tmp"
  if ! "$@" | "$OMC" > "$tmp"; then
    rm -f "$tmp"
    echo "FAIL: compile failed for $out" >&2
    exit 1
  fi
  chmod +x "$tmp"
  mv -f "$tmp" "$out"
}

check_lt64k() {
  f="$1"
  sz="$(wc -c < "$f" | tr -d ' ')"
  if [ "$sz" -ge 65536 ]; then
    echo "FAIL: $f size $sz B >= 65536 B (64 KiB budget exceeded)" >&2
    exit 1
  fi
}

# 1. Core Living Immune Labyrinth Server (< 64 KiB static ELF, zero fork/exec, zero libc)
compile_om "$BIN/omega-immune" sh -c 'printf "om2\n"; cat "$1" "$2" "$3"' -- \
  "$ROOT/om/sha256.om" \
  "$ROOT/om/forensic_ledger.om" \
  "$ROOT/om/omega_immune.om"
check_lt64k "$BIN/omega-immune"

# 2. Live Self-Vaccinating Antibody Compiler + execpure + 4-Strand BFT Gate (< 64 KiB static ELF)
compile_om "$BIN/immune-vaccine" sh -c 'printf "om2\n"; cat "$1" "$2" "$3" "$4"' -- \
  "$ROOT/om/sha256.om" \
  "$ROOT/om/forensic_ledger.om" \
  "$ROOT/om/immune_vaccine.om" \
  "$ROOT/om/vaccine_cli.om"
check_lt64k "$BIN/immune-vaccine"

# 3. Tamper-Proof SHA-256 Forensic Chain Verifier (< 64 KiB static ELF)
compile_om "$BIN/forensic-ledger" sh -c 'printf "om2\n"; cat "$1" "$2" "$3" "$4"' -- \
  "$ROOT/om/sha256.om" \
  "$ROOT/om/forensic_ledger.om" \
  "$ROOT/om/forensic_verify.om" \
  "$ROOT/om/forensic_cli.om"
check_lt64k "$BIN/forensic-ledger"

# 4. Disposable execpure-sandboxed payload classifier (~2.5 KiB static ELF)
compile_om "$BIN/immune-classify" cat "$ROOT/om/immune_classify.om"
check_lt64k "$BIN/immune-classify"

# 5. Pure-OM-2 self-verification & adversarial gate
compile_om "$BIN/immune-gate" sh -c 'printf "om2\n"; cat "$1" "$2" "$3" "$4" "$5"' -- \
  "$ROOT/om/sha256.om" \
  "$ROOT/om/forensic_ledger.om" \
  "$ROOT/om/forensic_verify.om" \
  "$ROOT/om/immune_vaccine.om" \
  "$ROOT/om/immune_gate.om"

# 6. Red-team execpure escape & hardware trap probes
for f in "$ROOT"/om/probes/*.om; do
  base="$(basename "$f" .om)"
  compile_om "$BIN/probes/$base" cat "$f"
done

echo "BUILD PASS omc=$GOT_SHA"
ls -la "$BIN/omega-immune" "$BIN/immune-vaccine" "$BIN/forensic-ledger" "$BIN/immune-classify" "$BIN/immune-gate" "$BIN"/probes/*
sha256sum "$BIN/omega-immune" "$BIN/immune-vaccine" "$BIN/forensic-ledger" "$BIN/immune-classify" "$BIN/immune-gate"
