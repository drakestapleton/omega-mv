#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/verified/seal_v0.sh: Fail-closed Proof-Carrying Compiler sealer for omc_v0.
#
# Usage:
#   sh seed/verified/seal_v0.sh <in.core> <out.elf> [work_dir]
#   sh seed/verified/seal_v0.sh --seal-staged <in.elf> <in.evp> <out.elf> [work_dir]
#
# Stages an unexecutable (0600) RV64IM ELF64 binary and standalone zero-axiom Evidentia
# OMEV02 certificate (.evp extending build/verified/proofs/07_parser_roundtrip.omev2),
# verifies Cert.elfBytes matches the staged ELF byte-for-byte via pure OM-2, encodes the
# certificate into .omev2, confirms all 5 certificate theorems exist, and machine-checks
# the slab with evidentia_kernel_v2 --verify-v2 --no-axioms (axiom_mask=0).
# ONLY upon zero-axiom kernel PASS does it chmod 0500 and atomically mv staging -> <out.elf>.
# Pure POSIX sh (zero Python/C/Rust/Lean).
set -eu
umask 077

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"

OMC_V0="${OMC_V0:-$ROOT/build/verified/v0/omc_v0}"
STORE="${EVIDENTIA_STORE:-$ROOT/build/verified/prover/bin/evidentia_store}"
if [ -n "${EVIDENTIA_KERNEL:-}" ]; then
  KERNEL="$EVIDENTIA_KERNEL"
elif [ -x "$ROOT/build/verified/prover/bin/evidentia_kernel_v2_dual" ]; then
  KERNEL="$ROOT/build/verified/prover/bin/evidentia_kernel_v2_dual"
else
  KERNEL="$ROOT/build/verified/prover/bin/evidentia_kernel_v2"
fi
BASE_SLAB="${CERT_BASE_SLAB:-$ROOT/build/verified/proofs/07_parser_roundtrip.omev2}"
BASE_SHA256="${CERT_BASE_SHA256:-42248978c9a6b2816aac94763cc5f5878d368b8658d8289dae49a7613f88c5a6}"

MODE="compile"
if [ "${1:-}" = "--seal-staged" ]; then
  MODE="staged"
  shift
  if [ "$#" -lt 3 ] || [ "$#" -gt 4 ]; then
    printf 'usage: seal_v0.sh --seal-staged <in.elf> <in.evp> <out.elf> [work_dir]\n' >&2
    exit 2
  fi
  IN_ELF="$1"
  IN_EVP="$2"
  OUT_ELF="$3"
  WORK_ARG="${4:-}"
else
  if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
    printf 'usage: seal_v0.sh <in.core> <out.elf> [work_dir]\n' >&2
    exit 2
  fi
  IN_CORE="$1"
  OUT_ELF="$2"
  WORK_ARG="${3:-}"
fi

if [ ! -x "$OMC_V0" ]; then
  printf 'seal_v0.sh: omc_v0 not found or not executable: %s\n' "$OMC_V0" >&2
  exit 3
fi
if [ ! -x "$STORE" ]; then
  printf 'seal_v0.sh: evidentia_store not found or not executable: %s\n' "$STORE" >&2
  exit 3
fi
if [ ! -x "$KERNEL" ]; then
  printf 'seal_v0.sh: evidentia_kernel_v2 not found or not executable: %s\n' "$KERNEL" >&2
  exit 3
fi
if [ ! -f "$BASE_SLAB" ]; then
  printf 'seal_v0.sh: base proof slab not found: %s (run: sh seed/verified/proofs/verify_proofs.sh)\n' "$BASE_SLAB" >&2
  exit 3
fi
GOT_BASE_SHA="$(sha256sum "$BASE_SLAB" | awk '{print $1}')"
if [ "$GOT_BASE_SHA" != "$BASE_SHA256" ]; then
  printf 'seal_v0.sh: FAIL base slab sha256 mismatch (got %s expected %s)\n' "$GOT_BASE_SHA" "$BASE_SHA256" >&2
  exit 20
fi

OUT_DIR="$(dirname -- "$OUT_ELF")"
mkdir -p "$OUT_DIR"

CLEAN_WORK=0
if [ -n "$WORK_ARG" ]; then
  WORK_DIR="$WORK_ARG"
  mkdir -p "$WORK_DIR"
else
  WORK_DIR="${OUT_DIR}/.seal_work.$$"
  mkdir -p "$WORK_DIR"
  CLEAN_WORK=1
fi

STAGING="${OUT_ELF}.staging.$$"
CERT_EVP="${WORK_DIR}/cert.evp"
CERT_OMEV2="${WORK_DIR}/cert.omev2"
CERT_GOALS="${WORK_DIR}/cert.goals"

cleanup() {
  rm -f "$STAGING"
  if [ "$CLEAN_WORK" -eq 1 ]; then
    rm -rf "$WORK_DIR"
  fi
}
trap cleanup EXIT

rm -f "$STAGING"

# 1. Stage unexecutable (0600) ELF64 binary + .evp certificate
if [ "$MODE" = "compile" ]; then
  if [ ! -f "$IN_CORE" ]; then
    printf 'seal_v0.sh: input CoreOM-0 file not found: %s\n' "$IN_CORE" >&2
    exit 10
  fi
  "$OMC_V0" cert "$IN_CORE" "$STAGING" "$CERT_EVP"
else
  if [ ! -f "$IN_ELF" ] || [ ! -f "$IN_EVP" ]; then
    printf 'seal_v0.sh: staged input missing: elf=%s evp=%s\n' "$IN_ELF" "$IN_EVP" >&2
    exit 10
  fi
  cp "$IN_ELF" "$STAGING"
  cp "$IN_EVP" "$CERT_EVP"
fi
chmod 0600 "$STAGING"

# 2. Strict pure-OM verification that Cert.elfBytes in cert.evp equals staged ELF byte-for-byte
VER_BYTES_OUT="$("$OMC_V0" verify-elf-bytes "$CERT_EVP" "$STAGING")"
case "$VER_BYTES_OUT" in
  "VERIFY_ELF_BYTES_OK"*) ;;
  *)
    printf 'seal_v0.sh: FAIL verify-elf-bytes rejected %s vs %s (%s)\n' "$CERT_EVP" "$STAGING" "$VER_BYTES_OUT" >&2
    exit 16
    ;;
esac

# 3. Policy guard: forbid axiom/quot/sorry/admit declarations in cert.evp
if grep -E '^[[:space:]]*(axiom|quot|sorry|admit)[[:space:]]' "$CERT_EVP" >/dev/null 2>&1; then
  printf 'seal_v0.sh: FAIL forbidden axiom/quot/sorry/admit in %s\n' "$CERT_EVP" >&2
  exit 73
fi

# 4. Untrusted Evidentia authoring: encode cert.evp extending pinned 07_parser_roundtrip.omev2
ENC_OUT="$("$STORE" author "$CERT_EVP" "$CERT_OMEV2" "$BASE_SLAB")"
case "$ENC_OUT" in
  *"goals=0"*) ;;
  *)
    printf 'seal_v0.sh: FAIL evidentia_store author did not close all goals: %s\n' "$ENC_OUT" >&2
    exit 17
    ;;
esac

# 5. Pin exact canonical Evidentia type SHA-256 digests for all mandatory certificate theorems
"$STORE" goals "$CERT_OMEV2" > "$CERT_GOALS"
for goal_line in \
  "goal Cert.certify_front_elf 12ca61a60dc8f2f0c438bf051d995187f7c27a868bbe0b4c4f89780347e25e04" \
  "goal Cert.wf 7aae8a77a80dfa604b86b9ee891dbe9d7df67a5919432c9e11700aeecc9ef002" \
  "goal Cert.words_exact 5aa53d811bda0e893ce5bbfe3923c7d3f081637c498b0b7bb87fbff87dd06e0a" \
  "goal Cert.elf_exact 4f850070e77f68b5692269ab9f236b81fe12d3ba91eabb2d05bf3bc586d64971" \
  "goal Cert.is_wx 3d90db8715b564fb3b21476687cdce42ee8347a6d8727c28affa4638d5a5ccab" \
  "goal Cert.soundness 6bf4c38461c62b7a741fb5a5edf3c09a0c09511082a8f3df71483a728feb569e"
do
  if ! grep -Fxq "$goal_line" "$CERT_GOALS"; then
    printf 'seal_v0.sh: FAIL required pinned certificate goal type missing or forged: %s\n' "$goal_line" >&2
    exit 18
  fi
done

# 6. Trusted zero-axiom kernel verification (dual-ISA lockstep when available)
set +e
KER_OUT="$("$KERNEL" --verify-v2 "$CERT_OMEV2" --no-axioms 2>&1)"
KER_RC=$?
set -e
if [ "$KER_RC" -ne 0 ]; then
  printf 'seal_v0.sh: REJECT kernel rc=%s (%s)\n' "$KER_RC" "$KER_OUT" >&2
  exit "$KER_RC"
fi
case "$KER_OUT" in
  *"OMEV02_KERNEL_V2_PASS"*"axiom_mask=0"*"declared_axioms=NONE"*) ;;
  *)
    printf 'seal_v0.sh: REJECT unexpected kernel output: %s\n' "$KER_OUT" >&2
    exit 19
    ;;
esac

# 7. Seal ONLY after zero-axiom kernel PASS: chmod 0500 and atomic mv staging -> OUT_ELF
ELF_SHA="$(sha256sum "$STAGING" | awk '{print $1}')"
ELF_BYTES="$(wc -c < "$STAGING" | tr -d ' ')"
CERT_ROOT="$(printf '%s\n' "$KER_OUT" | sed -n 's/.*slab_merkle_root=\([0-9a-f]\{64\}\).*/\1/p' | head -n 1)"

chmod 0500 "$STAGING"
mv -f "$STAGING" "$OUT_ELF"

printf 'SEAL_V0_PASS elf=%s elf_sha256=%s bytes=%s cert_root=%s axiom_mask=0\n' \
  "$OUT_ELF" "$ELF_SHA" "$ELF_BYTES" "$CERT_ROOT"
