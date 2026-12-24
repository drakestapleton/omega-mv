#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/verified/seal_v0.sh: Fail-closed Proof-Carrying Compiler sealer using independent om_seal.
#
# Usage:
#   sh seed/verified/seal_v0.sh <in.core> <out.elf> [work_dir]
#   sh seed/verified/seal_v0.sh --seal-staged <in.core> <in.elf> <in.evp> <out.elf> [work_dir]
#
# Admission checks are performed EXCLUSIVELY by the independent pure seeded OM-2 binary
# build/verified/v0/om_seal (ZERO shared source code with omc_v0.om) plus the dual-ISA
# zero-axiom Evidentia kernel (evidentia_kernel_v2_dual --verify-v2 --no-axioms):
#   1. om_seal check-base   -> pins build/verified/proofs/11_kernel_metatheory.omev2 SHA-256 (rc=20)
#   2. om_seal check-policy -> rejects any axiom/quot/opaque/sorry/admit in cert.evp (rc=73)
#   3. om_seal verify-src   -> byte-for-byte Cert.srcBytes == raw <in.core> on disk (rc=15)
#   4. om_seal verify-elf   -> byte-for-byte Cert.elfBytes == raw staged ELF on disk (rc=16)
#   5. evidentia_store      -> encodes cert.evp -> cert.omev2 extending pinned base slab (rc=17)
#   6. om_seal check-goals  -> pins all 7 canonical Cert.* theorem type SHA-256 digests (rc=18)
#   7. evidentia_kernel_v2  -> dual-ISA zero-axiom CIC check (axiom_mask=0, rc=76 on reject)
# ONLY upon PASS of all 7 checks does it chmod 0500 and atomically mv staging -> <out.elf>.
# Pure POSIX sh (standalone Pure Omega/Lean). NEVER invokes omc_v0 to verify its own outputs.
set -eu
umask 077

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"

OMC_V0="${OMC_V0:-$ROOT/build/verified/v0/omc_v0}"
OM_SEAL="${OM_SEAL:-$ROOT/build/verified/v0/om_seal}"
STORE="${EVIDENTIA_STORE:-$ROOT/build/verified/prover/bin/evidentia_store}"
if [ -n "${EVIDENTIA_KERNEL:-}" ]; then
  KERNEL="$EVIDENTIA_KERNEL"
elif [ -x "$ROOT/build/verified/prover/bin/evidentia_kernel_v2_dual" ]; then
  KERNEL="$ROOT/build/verified/prover/bin/evidentia_kernel_v2_dual"
else
  KERNEL="$ROOT/build/verified/prover/bin/evidentia_kernel_v2"
fi
BASE_SLAB="${CERT_BASE_SLAB:-$ROOT/build/verified/proofs/11_kernel_metatheory.omev2}"
BASE_SHA256="${CERT_BASE_SHA256:-2f94d1c0134e25654f3888c30b6abdb67fb063041bb2cdffdbfca62366c47f89}"

MODE="compile"
if [ "${1:-}" = "--seal-staged" ]; then
  MODE="staged"
  shift
  if [ "$#" -lt 4 ] || [ "$#" -gt 5 ]; then
    printf 'usage: seal_v0.sh --seal-staged <in.core> <in.elf> <in.evp> <out.elf> [work_dir]\n' >&2
    exit 2
  fi
  IN_CORE="$1"
  IN_ELF="$2"
  IN_EVP="$3"
  OUT_ELF="$4"
  WORK_ARG="${5:-}"
else
  if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
    printf 'usage: seal_v0.sh <in.core> <out.elf> [work_dir]\n' >&2
    exit 2
  fi
  IN_CORE="$1"
  OUT_ELF="$2"
  WORK_ARG="${3:-}"
fi

if [ "$MODE" = "compile" ] && [ ! -x "$OMC_V0" ]; then
  printf 'seal_v0.sh: omc_v0 not found or not executable: %s\n' "$OMC_V0" >&2
  exit 3
fi
if [ ! -x "$OM_SEAL" ]; then
  printf 'seal_v0.sh: independent om_seal not found or not executable: %s\n' "$OM_SEAL" >&2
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

# 1. Independent pure-OM SHA-256 verification of pinned base proof slab (rc=20 on mismatch)
set +e
BASE_OUT="$("$OM_SEAL" check-base "$BASE_SLAB" "$BASE_SHA256" 2>&1)"
BASE_RC=$?
set -e
if [ "$BASE_RC" -ne 0 ]; then
  printf 'seal_v0.sh: FAIL om_seal check-base rc=%s (%s)\n' "$BASE_RC" "$BASE_OUT" >&2
  exit "$BASE_RC"
fi
case "$BASE_OUT" in
  "OM_SEAL_BASE_OK sha256=${BASE_SHA256}"*) ;;
  *)
    printf 'seal_v0.sh: FAIL unexpected om_seal check-base output (%s)\n' "$BASE_OUT" >&2
    exit 20
    ;;
esac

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
PINNED_GOALS="${WORK_DIR}/pinned.goals"

cleanup() {
  rm -f "$STAGING"
  if [ "$CLEAN_WORK" -eq 1 ]; then
    rm -rf "$WORK_DIR"
  fi
}
trap cleanup EXIT

rm -f "$STAGING"

# 2. Stage unexecutable (0600) ELF64 binary + .evp certificate
if [ ! -f "$IN_CORE" ]; then
  printf 'seal_v0.sh: input CoreOM-0 file not found: %s\n' "$IN_CORE" >&2
  exit 10
fi
if [ "$MODE" = "compile" ]; then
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

# 3. Independent policy guard: forbid axiom/quot/opaque/sorry/admit in cert.evp (rc=73)
set +e
POL_OUT="$("$OM_SEAL" check-policy "$CERT_EVP" 2>&1)"
POL_RC=$?
set -e
if [ "$POL_RC" -ne 0 ]; then
  printf 'seal_v0.sh: FAIL om_seal check-policy rc=%s (%s)\n' "$POL_RC" "$POL_OUT" >&2
  exit "$POL_RC"
fi
case "$POL_OUT" in
  "OM_SEAL_POLICY_OK"*) ;;
  *)
    printf 'seal_v0.sh: FAIL unexpected om_seal check-policy output (%s)\n' "$POL_OUT" >&2
    exit 73
    ;;
esac

# 4. Independent raw-source verification: Cert.srcBytes == exact <in.core> bytes on disk (rc=15)
set +e
VSRC_OUT="$("$OM_SEAL" verify-src "$CERT_EVP" "$IN_CORE" 2>&1)"
VSRC_RC=$?
set -e
if [ "$VSRC_RC" -ne 0 ]; then
  printf 'seal_v0.sh: FAIL om_seal verify-src rc=%s (%s)\n' "$VSRC_RC" "$VSRC_OUT" >&2
  exit "$VSRC_RC"
fi
case "$VSRC_OUT" in
  "OM_SEAL_VERIFY_SRC_OK"*) ;;
  *)
    printf 'seal_v0.sh: FAIL unexpected om_seal verify-src output (%s)\n' "$VSRC_OUT" >&2
    exit 15
    ;;
esac

# 5. Independent staged-ELF verification: Cert.elfBytes == exact staged ELF bytes on disk (rc=16)
set +e
VELF_OUT="$("$OM_SEAL" verify-elf "$CERT_EVP" "$STAGING" 2>&1)"
VELF_RC=$?
set -e
if [ "$VELF_RC" -ne 0 ]; then
  printf 'seal_v0.sh: FAIL om_seal verify-elf rc=%s (%s)\n' "$VELF_RC" "$VELF_OUT" >&2
  exit "$VELF_RC"
fi
case "$VELF_OUT" in
  "OM_SEAL_VERIFY_ELF_OK"*) ;;
  *)
    printf 'seal_v0.sh: FAIL unexpected om_seal verify-elf output (%s)\n' "$VELF_OUT" >&2
    exit 16
    ;;
esac

# 6. Untrusted Evidentia authoring: encode cert.evp extending pinned base slab (rc=17)
set +e
ENC_OUT="$("$STORE" author "$CERT_EVP" "$CERT_OMEV2" "$BASE_SLAB" 2>&1)"
ENC_RC=$?
set -e
if [ "$ENC_RC" -ne 0 ]; then
  printf 'seal_v0.sh: FAIL evidentia_store author rc=%s (%s)\n' "$ENC_RC" "$ENC_OUT" >&2
  exit 17
fi
case "$ENC_OUT" in
  *"goals=0"*) ;;
  *)
    printf 'seal_v0.sh: FAIL evidentia_store author did not close all goals: %s\n' "$ENC_OUT" >&2
    exit 17
    ;;
esac

# 7. Independent pinning of all 7 canonical Cert.* theorem type SHA-256 digests (rc=18)
"$STORE" goals "$CERT_OMEV2" > "$CERT_GOALS"
cat <<'EOF' > "$PINNED_GOALS"
goal Cert.certify_src_to_elf d4fe024a7dc6bd214c9f064c8ee001731a50af4c54a04af9e43732787f2ae0ac
goal Cert.src_parse_exact c513ac51fdf4d88848f640152ccdcf7b20cfc0c9c9bced7b5b7ac7b17cd7edac
goal Cert.wf 7aae8a77a80dfa604b86b9ee891dbe9d7df67a5919432c9e11700aeecc9ef002
goal Cert.words_exact 5aa53d811bda0e893ce5bbfe3923c7d3f081637c498b0b7bb87fbff87dd06e0a
goal Cert.elf_exact 4f850070e77f68b5692269ab9f236b81fe12d3ba91eabb2d05bf3bc586d64971
goal Cert.is_wx 3d90db8715b564fb3b21476687cdce42ee8347a6d8727c28affa4638d5a5ccab
goal Cert.soundness a9eb85a54f59c961dd9a4325f5abb7dc9267896b92b39c33e68dff4d3742d8d9
EOF
set +e
GOALS_OUT="$("$OM_SEAL" check-goals "$CERT_GOALS" "$PINNED_GOALS" 2>&1)"
GOALS_RC=$?
set -e
if [ "$GOALS_RC" -ne 0 ]; then
  printf 'seal_v0.sh: FAIL om_seal check-goals rc=%s (%s)\n' "$GOALS_RC" "$GOALS_OUT" >&2
  exit "$GOALS_RC"
fi
case "$GOALS_OUT" in
  "OM_SEAL_GOALS_OK count=7"*) ;;
  *)
    printf 'seal_v0.sh: FAIL unexpected om_seal check-goals output (%s)\n' "$GOALS_OUT" >&2
    exit 18
    ;;
esac

# 8. Trusted zero-axiom kernel verification (dual-ISA lockstep when available)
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

# 9. Seal ONLY after ALL independent + dual-ISA checks PASS: chmod 0500 and atomic mv staging -> OUT_ELF
ELF_SHA="$("$OM_SEAL" sha256 "$STAGING")"
SRC_SHA="$("$OM_SEAL" sha256 "$IN_CORE")"
ELF_BYTES="$(wc -c < "$STAGING" | tr -d ' ')"
CERT_ROOT="$(printf '%s\n' "$KER_OUT" | sed -n 's/.*slab_merkle_root=\([0-9a-f]\{64\}\).*/\1/p' | head -n 1)"

chmod 0500 "$STAGING"
mv -f "$STAGING" "$OUT_ELF"

printf 'SEAL_V0_PASS elf=%s elf_sha256=%s src_sha256=%s bytes=%s cert_root=%s axiom_mask=0\n' \
  "$OUT_ELF" "$ELF_SHA" "$SRC_SHA" "$ELF_BYTES" "$CERT_ROOT"
