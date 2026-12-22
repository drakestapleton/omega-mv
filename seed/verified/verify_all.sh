#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/verified/verify_all.sh: One-command cold-seeded master verification gate.
#
# Executes the complete end-to-end verification chain from the hand-written seed
# (328-byte seed0_x86_64.hex on Linux x86_64; 408-byte seed0.hex on Linux aarch64)
# through dual-ISA zero-axiom Evidentia OMEV02 proofs, cold-bootstrapped omc_v0
# differential/parser/RV64IM tests, proof-carrying binary sealing, and repo hygiene:
#
#   Stage 1: Cold seed bootstrap -> omc_uni (verified byte-identical to seed/out/omc*)
#   Stage 2: Dual-ISA Evidentia OMEV02 prover rebuild (using cold omc_uni) & selftests
#   Stage 3: 7-slab zero-axiom Evidentia proof suite + 7 broken controls + tamper (both ISAs)
#   Stage 4: Cold-bootstrapped omc_v0 2x build, 1,236 3-way + parse(print(ast))==ast,
#            626,501+ dec(enc), 100 rv64_sim cross-execs, 5 sealed ELFs + 3 tampered-cert rejects
#   Stage 5: Repo policy & hygiene (zero-disk-secrets, evidence-immutable, pure-.om audit)
#
# Pure POSIX sh (zero Python/C/Rust invoked directly; tests/gates/run.sh is invoked in Stage 5).
# Fails closed (set -eu) on any mismatch or unexpected exit code.

set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$ROOT"

OUT="$ROOT/build/verified/all"
rm -rf "$OUT"
mkdir -p "$OUT"

sha_of() {
  sha256sum "$1" | awk '{print $1}'
}

bytes_of() {
  wc -c < "$1" | tr -d ' \n'
}

# Fail-closed logged execution without relying on non-POSIX pipefail.
run_logged() {
  _rl_log="$1"
  shift
  if ! "$@" > "$_rl_log" 2>&1; then
    cat "$_rl_log" >&2
    return 1
  fi
  cat "$_rl_log"
}

die() {
  printf 'VERIFY_ALL_FAIL: %s\n' "$*" >&2
  exit 1
}

HOST_OS=$(uname -s)
HOST_ARCH=$(uname -m)
HOST_ID="${HOST_OS}/${HOST_ARCH}"
GIT_HEAD=$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || printf 'unknown')
START_UTC=$(date -u +%FT%TZ)

printf '========================================================================\n'
printf 'Omega Verified Compiler Master Gate (seed/verified/verify_all.sh)\n'
printf 'start_utc=%s host=%s head=%s\n' "$START_UTC" "$HOST_ID" "$GIT_HEAD"
printf '========================================================================\n'

# ------------------------------------------------------------------------------
# Stage 1: Cold Seed Bootstrap (zero trust in prebuilt seed/out/omc* on build path)
# ------------------------------------------------------------------------------
printf '\n--- Stage 1: Cold Seed Bootstrap (%s) ---\n' "$HOST_ID"

OMC_BIN=""
COMMITTED_OMC=""
COMMITTED_SHA_FILE=""
SEED0_PATH=""
SEED0_SHA=""
SEED0_BYTES=""
OMC_BOOT_SHA=""
OMC_UNI_SHA=""
OMC_UNI_BYTES=""

case "$HOST_ID" in
  Linux/x86_64)
    run_logged "$OUT/stage1_challenge.log" \
      sh "$ROOT/seed/challenge/run.sh" --tree "$ROOT" --out "$OUT/challenge" \
      || die "Stage 1 cold x86_64 seed bootstrap failed"

    OMC_BIN="$OUT/challenge/b/uni_stage2"
    COMMITTED_OMC="$ROOT/seed/out/omc-x86_64"
    COMMITTED_SHA_FILE="$ROOT/seed/out/omc-x86_64.sha256"
    SEED0_PATH="$OUT/challenge/b/seed0"
    [ -x "$OMC_BIN" ] || die "Stage 1 did not produce executable $OMC_BIN"
    [ -f "$COMMITTED_OMC" ] || die "Committed compiler missing: $COMMITTED_OMC"

    cmp -s "$OMC_BIN" "$COMMITTED_OMC" \
      || die "Cold-bootstrapped omc_uni differs from committed $COMMITTED_OMC"

    SEED0_SHA=$(sha_of "$SEED0_PATH")
    SEED0_BYTES=$(bytes_of "$SEED0_PATH")
    OMC_BOOT_SHA=$(sha_of "$OUT/challenge/b/stage3")
    OMC_UNI_SHA=$(sha_of "$OMC_BIN")
    OMC_UNI_BYTES=$(bytes_of "$OMC_BIN")
    ;;
  Linux/aarch64)
    run_logged "$OUT/stage1_birth.log" \
      sh "$ROOT/seed/omega-from-seed.sh" --verify "$OUT/birth" \
      || die "Stage 1 cold aarch64 seed bootstrap failed"

    OMC_BIN="$OUT/birth/uni_stage3"
    COMMITTED_OMC="$ROOT/seed/out/omc"
    COMMITTED_SHA_FILE="$ROOT/seed/out/omc.sha256"
    SEED0_PATH="$OUT/birth/seed0.bin"
    [ -x "$OMC_BIN" ] || die "Stage 1 did not produce executable $OMC_BIN"
    [ -f "$COMMITTED_OMC" ] || die "Committed compiler missing: $COMMITTED_OMC"

    cmp -s "$OMC_BIN" "$COMMITTED_OMC" \
      || die "Cold-bootstrapped uni_stage3 differs from committed $COMMITTED_OMC"

    SEED0_SHA=$(sha_of "$SEED0_PATH")
    SEED0_BYTES=$(bytes_of "$SEED0_PATH")
    OMC_BOOT_SHA=$(sha_of "$OUT/birth/stage3")
    OMC_UNI_SHA=$(sha_of "$OMC_BIN")
    OMC_UNI_BYTES=$(bytes_of "$OMC_BIN")
    ;;
  *)
    printf 'VERIFY_ALL_NOT_RUN: supported hosts are Linux/x86_64 and Linux/aarch64 (got %s)\n' "$HOST_ID" >&2
    exit 3
    ;;
esac

if [ -r "$COMMITTED_SHA_FILE" ]; then
  EXPECTED_OMC_SHA=$(awk 'NR==1 {print $1}' "$COMMITTED_SHA_FILE")
  [ "$OMC_UNI_SHA" = "$EXPECTED_OMC_SHA" ] \
    || die "Cold omc_uni SHA-256 ($OMC_UNI_SHA) != $COMMITTED_SHA_FILE ($EXPECTED_OMC_SHA)"
fi

printf '[PASS] Stage 1: cold seed0 (%s B, sha256=%s) -> omc_uni (%s B, sha256=%s) == %s\n' \
  "$SEED0_BYTES" "$SEED0_SHA" "$OMC_UNI_BYTES" "$OMC_UNI_SHA" "$COMMITTED_OMC"

# ------------------------------------------------------------------------------
# Stage 2: Dual-ISA Evidentia OMEV02 Prover Rebuild (using cold OMC_BIN) & Selftests
# ------------------------------------------------------------------------------
printf '\n--- Stage 2: Dual-ISA Prover Rebuild & Selftest ---\n'

PROVER_DIR="$ROOT/build/verified/prover"
REBUILD_PROVER="$PROVER_DIR/rebuild_prover.sh"
[ -f "$REBUILD_PROVER" ] || die "Missing prover rebuild script: $REBUILD_PROVER (see seed/verified/PROVER.md)"

run_logged "$OUT/stage2_prover_rebuild.log" \
  sh "$REBUILD_PROVER" "$OMC_BIN" \
  || die "Stage 2 rebuild_prover.sh failed with cold OMC_BIN=$OMC_BIN"

STORE_BIN="$PROVER_DIR/bin/evidentia_store"
A64_KERNEL_BIN="$PROVER_DIR/a64/evidentia_kernel_v2"
X86_KERNEL_BIN="$PROVER_DIR/bin/evidentia_kernel_v2_x86"
DUAL_KERNEL_BIN="$PROVER_DIR/bin/evidentia_kernel_v2_dual"
PATCH_FILE="$PROVER_DIR/x86_src/minimal_x86_split.patch"

PINNED_A64_KERNEL_SHA="b3f973177eef93f4ae1e42455ef27bdcaa5ad34ad3e2e3a8c943be172d2c8239"
PINNED_X86_KERNEL_SHA="c084dad813aeb2639e00baaa2b5175b0ab637561535303feef7bb7b26e6778b9"
PINNED_X86_STORE_SHA="4cfff47b7cfa2c6ce9cce083d7ef5309a0c5473e3ec429aca6732fb2af2a594f"
PINNED_A64_STORE_SHA="8f158013b5ecf8b6a8b288d6e44afbccb864f0399a7956392af8e1609e2de4be"
PINNED_PATCH_SHA="55c253ec2022235aa1b29cbef6a3842c8eb0f9362f28c234dedd847e25deb17f"

grep -q "REBUILD_PROVER_PASS" "$OUT/stage2_prover_rebuild.log" \
  || die "Stage 2 rebuild_prover.sh did not emit REBUILD_PROVER_PASS"
grep -q "evidentia_store selftest" "$OUT/stage2_prover_rebuild.log" \
  || die "Stage 2 rebuild_prover.sh did not run evidentia_store selftest"
grep -q "evidentia_kernel_v2_dual --selftest" "$OUT/stage2_prover_rebuild.log" \
  || die "Stage 2 rebuild_prover.sh did not run dual-ISA kernel --selftest"

[ -f "$PATCH_FILE" ] || die "Missing minimal x86 split patch: $PATCH_FILE"
PATCH_SHA=$(sha_of "$PATCH_FILE")
[ "$PATCH_SHA" = "$PINNED_PATCH_SHA" ] \
  || die "minimal_x86_split.patch SHA-256 mismatch: got $PATCH_SHA want $PINNED_PATCH_SHA"

[ -x "$A64_KERNEL_BIN" ] || die "Missing unmodified a64 evidentia_kernel_v2: $A64_KERNEL_BIN"
A64_KERNEL_SHA=$(sha_of "$A64_KERNEL_BIN")
[ "$A64_KERNEL_SHA" = "$PINNED_A64_KERNEL_SHA" ] \
  || die "Unmodified a64 evidentia_kernel_v2 SHA-256 mismatch: got $A64_KERNEL_SHA want $PINNED_A64_KERNEL_SHA"

[ -x "$X86_KERNEL_BIN" ] || die "Missing native x86linux evidentia_kernel_v2_x86: $X86_KERNEL_BIN"
X86_KERNEL_SHA=$(sha_of "$X86_KERNEL_BIN")
[ "$X86_KERNEL_SHA" = "$PINNED_X86_KERNEL_SHA" ] \
  || die "Native x86 evidentia_kernel_v2_x86 SHA-256 mismatch: got $X86_KERNEL_SHA want $PINNED_X86_KERNEL_SHA"

if [ "$HOST_ID" = "Linux/aarch64" ]; then
  STORE_BIN="$PROVER_DIR/a64/evidentia_store"
  PINNED_STORE_SHA="$PINNED_A64_STORE_SHA"
  PROVER_MODE="native_a64"
else
  STORE_BIN="$PROVER_DIR/bin/evidentia_store"
  PINNED_STORE_SHA="$PINNED_X86_STORE_SHA"
  PROVER_MODE="dual_isa_lockstep"
fi

[ -x "$STORE_BIN" ] || die "Missing executable evidentia_store: $STORE_BIN"
STORE_SHA=$(sha_of "$STORE_BIN")
[ "$STORE_SHA" = "$PINNED_STORE_SHA" ] \
  || die "evidentia_store SHA-256 mismatch: got $STORE_SHA want $PINNED_STORE_SHA"

[ -x "$DUAL_KERNEL_BIN" ] || die "Missing dual-ISA wrapper: $DUAL_KERNEL_BIN"
KERNEL_BIN="$DUAL_KERNEL_BIN"

printf '[PASS] Stage 2: prover rebuilt 2x from cold omc_uni (%s); a64=%s x86=%s store=%s patch=%s\n' \
  "$PROVER_MODE" "$A64_KERNEL_SHA" "$X86_KERNEL_SHA" "$STORE_SHA" "$PATCH_SHA"

# ------------------------------------------------------------------------------
# Stage 3: 7-Slab Zero-Axiom Evidentia Proof Suite (Both ISAs)
# ------------------------------------------------------------------------------
printf '\n--- Stage 3: 7-Slab Zero-Axiom Evidentia Proof Suite ---\n'

# Stage 2 already ran full dual-ISA kernel --selftest (36/36) on the exact same
# rebuilt binary; pass SKIP_SELFTEST=1 to avoid repeating the 77s selftest twice.
run_logged "$OUT/stage3_proofs.log" \
  env SKIP_SELFTEST=1 EVIDENTIA_STORE="$STORE_BIN" EVIDENTIA_KERNEL="$KERNEL_BIN" \
  sh "$ROOT/seed/verified/proofs/verify_proofs.sh" \
  || die "Stage 3 7-slab Evidentia proof suite failed"

grep -q "VERIFY_PROOFS_PASS" "$OUT/stage3_proofs.log" \
  || die "Stage 3 did not emit VERIFY_PROOFS_PASS"

extract_slab_root() {
  _esr_mod="$1"
  awk -v m="$_esr_mod" '
    $0 ~ ("PASS \\[pos\\] " m ":") {
      for (i = 1; i <= NF; i++) {
        if (substr($i, 1, 17) == "slab_merkle_root=") {
          print substr($i, 18)
          exit
        }
      }
    }
  ' "$OUT/stage3_proofs.log"
}

check_slab() {
  _cs_mod="$1"
  _cs_pin="$2"
  _cs_got=$(extract_slab_root "$_cs_mod")
  [ "$_cs_got" = "$_cs_pin" ] \
    || die "Stage 3 slab $_cs_mod root mismatch: got '$_cs_got' want '$_cs_pin'"
  grep -F "PASS [pos] ${_cs_mod}:" "$OUT/stage3_proofs.log" | grep -q "axiom_mask=0" \
    || die "Stage 3 slab $_cs_mod missing axiom_mask=0"
  grep -F "PASS [pos] ${_cs_mod}:" "$OUT/stage3_proofs.log" | grep -q "declared_axioms=NONE" \
    || die "Stage 3 slab $_cs_mod missing declared_axioms=NONE"
  grep -F "PASS [neg] ${_cs_mod}-broken:" "$OUT/stage3_proofs.log" | grep -q "rc=76" \
    || die "Stage 3 broken control ${_cs_mod}-broken did not fail with rc=76"
}

PIN_ROOT_01="97ee1a827de3c6a130a03e1aed4ee13deaddfd7da958d8a93b503c8d26e048aa"
PIN_ROOT_02="17087f1661e757b90b63530c59209e067a78dabdac30c60aaabaa673595ebe44"
PIN_ROOT_03="d42545a8e6e7b8ad61e3c321d20eeb4adb27cdf7b848a788ddd8e79878bfb3ec"
PIN_ROOT_04="236a1f4cf48abb0acdc736fa3fc83541bbeb07bcead9f31664ce3de7499bb29b"
PIN_ROOT_05="9837e087b0549feee98d6499cc880e6fc72e49cfc78c46c1c8743f530e5dd80b"
PIN_ROOT_06="fc98d189a161c654c7289b30ab1c11208c70f87563590cf68d543266d67c8689"
PIN_ROOT_07="c201dc545c1d87d708bef3c4a73d13f7903e7ad80895c486f1cfa9f0566328ed"

check_slab "01_core_semantics"    "$PIN_ROOT_01"
check_slab "02_lower_sound"       "$PIN_ROOT_02"
check_slab "03_codegen_sound"     "$PIN_ROOT_03"
check_slab "04_enc_roundtrip"     "$PIN_ROOT_04"
check_slab "05_end_to_end_cakeml" "$PIN_ROOT_05"
check_slab "06_isa_bytes_elf"     "$PIN_ROOT_06"
check_slab "07_parser_roundtrip"  "$PIN_ROOT_07"

ROOT_01="$PIN_ROOT_01"
ROOT_02="$PIN_ROOT_02"
ROOT_03="$PIN_ROOT_03"
ROOT_04="$PIN_ROOT_04"
ROOT_05="$PIN_ROOT_05"
ROOT_06="$PIN_ROOT_06"
ROOT_07="$PIN_ROOT_07"

grep -q "PASS \[theorems\] 42/42" "$OUT/stage3_proofs.log" \
  || die "Stage 3 did not verify 42/42 required headline theorems"
grep -q "PASS \[tamper\].*rc=74" "$OUT/stage3_proofs.log" \
  || die "Stage 3 did not verify 1-byte tamper rejection (rc=74)"

SLAB_07_SHA=$(sha_of "$ROOT/build/verified/proofs/07_parser_roundtrip.omev2")
printf '[PASS] Stage 3: 7/7 zero-axiom slabs (all roots pinned) + 42/42 headline theorems + 7/7 rc=76 controls + 1/1 rc=74 tamper (root_07=%s)\n' "$ROOT_07"

# ------------------------------------------------------------------------------
# Stage 4: Cold-Bootstrapped omc_v0 Build, Differential, Parser Round-Trip & Sealing
# ------------------------------------------------------------------------------
printf '\n--- Stage 4: Cold-Bootstrapped omc_v0, Differential, Parser & Proof-Carrying Sealing ---\n'

run_logged "$OUT/stage4_v0.log" \
  env OMC="$OMC_BIN" EVIDENTIA_STORE="$STORE_BIN" EVIDENTIA_KERNEL="$KERNEL_BIN" \
  sh "$ROOT/seed/verified/run_v0.sh" \
  || die "Stage 4 omc_v0 + seal_v0 suite failed"

grep -F "compiler: $OMC_BIN " "$OUT/stage4_v0.log" >/dev/null 2>&1 \
  || die "Stage 4 run_v0.sh did not build with cold-bootstrapped OMC_BIN ($OMC_BIN)"
grep -F "kernel:   $KERNEL_BIN" "$OUT/stage4_v0.log" >/dev/null 2>&1 \
  || die "Stage 4 run_v0.sh did not run with expected kernel ($KERNEL_BIN)"
grep -q "unmodified rv64_sim.om ELF64 cross-execution: 100/100 exact exit-code parity" "$OUT/stage4_v0.log" \
  || die "Stage 4 missing 100/100 rv64_sim cross-execution pass"
grep -q "W\^X p_flags=7 rejected (rc=91)" "$OUT/stage4_v0.log" \
  || die "Stage 4 missing rv64_sim W^X negative control"
grep -q "cert negative controls: 1B-Cert.elfBytes=rc76, 1W-Cert.words=rc76, bad-Cert.prog=rc76, staging-ELF=rc16, forged-types=rc18, bad-base=rc20" "$OUT/stage4_v0.log" \
  || die "Stage 4 missing 6/6 tampered-cert rejection pass"
grep -q "omc_v0 VERDICT: PASS" "$OUT/stage4_v0.log" \
  || die "Stage 4 run_v0.sh did not report omc_v0 VERDICT: PASS"

extract_seal_root() {
  _esl_name="$1"
  awk -v n="$_esl_name" '
    $0 ~ ("\\[PASS\\] sealed " n "[ \t]") && $0 ~ /SEAL_V0_PASS/ && $0 ~ /axiom_mask=0/ {
      for (i = 1; i <= NF; i++) {
        if (substr($i, 1, 10) == "cert_root=") {
          print substr($i, 11)
          exit
        }
      }
    }
  ' "$OUT/stage4_v0.log"
}

SEAL_ROOT_GCD=$(extract_seal_root "gcd")
SEAL_ROOT_ARITH=$(extract_seal_root "arith_branch")
SEAL_ROOT_WRAP=$(extract_seal_root "wrap64")
SEAL_ROOT_DIVZ=$(extract_seal_root "divz")
SEAL_ROOT_LOOP=$(extract_seal_root "loop_overrun")

for _sr in "$SEAL_ROOT_GCD" "$SEAL_ROOT_ARITH" "$SEAL_ROOT_WRAP" "$SEAL_ROOT_DIVZ" "$SEAL_ROOT_LOOP"; do
  [ -n "$_sr" ] || die "Stage 4 missing one or more SEAL_V0_PASS cert_roots in stage4_v0.log"
done

OMC_V0_SHA=$(sha_of "$ROOT/build/verified/v0/omc_v0")
TEST_V0_SHA=$(sha_of "$ROOT/build/verified/v0/test_v0")
RV64_SIM_SHA=$(sha_of "$ROOT/build/verified/v0/rv64_sim")

printf '[PASS] Stage 4: omc_v0=%s test_v0=%s rv64_sim=%s (5/5 sealed ELFs, 6/6 cert negative controls)\n' \
  "$OMC_V0_SHA" "$TEST_V0_SHA" "$RV64_SIM_SHA"

# ------------------------------------------------------------------------------
# Stage 5: Repo Policy & Hygiene Invariants
# ------------------------------------------------------------------------------
printf '\n--- Stage 5: Repo Policy & Hygiene Invariants ---\n'

run_logged "$OUT/stage5_zero_disk_secrets.log" \
  "$ROOT/tests/gates/run.sh" zero-disk-secrets \
  || die "Stage 5 zero-disk-secrets gate failed"

run_logged "$OUT/stage5_evidence_immutable.log" \
  "$ROOT/tests/gates/run.sh" evidence-immutable \
  || die "Stage 5 evidence-immutable gate failed"

BAD_FILES=$(find "$ROOT/seed/verified" -type f \
  \( -name '*.lean' -o -name '*.c' -o -name '*.h' -o -name '*.py' -o -name '*.rs' -o -name '*.omev2' \) \
  2>/dev/null || true)
if [ -n "$BAD_FILES" ]; then
  printf 'FAIL: forbidden non-.om/.evp/.sh/.md/.tsv files under seed/verified/:\n%s\n' "$BAD_FILES" >&2
  die "Stage 5 pure-Omega policy check failed"
fi

for _evp in "$ROOT"/seed/verified/proofs/0[1-7]_*.evp; do
  case "$_evp" in
    *-broken.evp) continue ;;
  esac
  if grep -E '^[[:space:]]*(axiom|quot|opaque|sorry|admit)[[:space:]]' "$_evp" >/dev/null 2>&1; then
    die "Stage 5 forbidden axiom/quot/opaque/sorry/admit declaration in $_evp"
  fi
done

printf '[PASS] Stage 5: zero-disk-secrets=PASS, evidence-immutable=PASS, forbidden_files=0, positive_axioms=0\n'

# ------------------------------------------------------------------------------
# Final Machine-Readable Summary Banner
# ------------------------------------------------------------------------------
END_UTC=$(date -u +%FT%TZ)
printf '\n========================================================================\n'
printf 'VERIFY_ALL_SUMMARY\n'
printf '  start_utc=%s end_utc=%s host=%s head=%s\n' "$START_UTC" "$END_UTC" "$HOST_ID" "$GIT_HEAD"
printf '  stage1_seed0_bytes=%s stage1_seed0_sha256=%s\n' "$SEED0_BYTES" "$SEED0_SHA"
printf '  stage1_omc_boot_sha256=%s\n' "$OMC_BOOT_SHA"
printf '  stage1_omc_uni_bytes=%s stage1_omc_uni_sha256=%s committed_match=EXACT\n' "$OMC_UNI_BYTES" "$OMC_UNI_SHA"
printf '  stage2_prover_mode=%s stage2_patch_sha256=%s\n' "$PROVER_MODE" "$PATCH_SHA"
printf '  stage2_evidentia_store_sha256=%s\n' "$STORE_SHA"
printf '  stage2_evidentia_kernel_a64_sha256=%s\n' "$A64_KERNEL_SHA"
printf '  stage2_evidentia_kernel_x86_sha256=%s\n' "$X86_KERNEL_SHA"
printf '  stage3_slab_01_root=%s\n' "$ROOT_01"
printf '  stage3_slab_02_root=%s\n' "$ROOT_02"
printf '  stage3_slab_03_root=%s\n' "$ROOT_03"
printf '  stage3_slab_04_root=%s\n' "$ROOT_04"
printf '  stage3_slab_05_root=%s\n' "$ROOT_05"
printf '  stage3_slab_06_root=%s\n' "$ROOT_06"
printf '  stage3_slab_07_root=%s\n' "$ROOT_07"
printf '  stage3_slab_07_sha256=%s axiom_mask=0\n' "$SLAB_07_SHA"
printf '  stage4_omc_v0_sha256=%s\n' "$OMC_V0_SHA"
printf '  stage4_test_v0_sha256=%s\n' "$TEST_V0_SHA"
printf '  stage4_rv64_sim_sha256=%s\n' "$RV64_SIM_SHA"
printf '  stage4_seal_gcd_root=%s\n' "$SEAL_ROOT_GCD"
printf '  stage4_seal_arith_branch_root=%s\n' "$SEAL_ROOT_ARITH"
printf '  stage4_seal_wrap64_root=%s\n' "$SEAL_ROOT_WRAP"
printf '  stage4_seal_divz_root=%s\n' "$SEAL_ROOT_DIVZ"
printf '  stage4_seal_loop_overrun_root=%s\n' "$SEAL_ROOT_LOOP"
printf '  stage5_zero_disk_secrets=PASS stage5_evidence_immutable=PASS stage5_forbidden_files=0\n'
printf 'VERIFY_ALL_PASS\n'
printf '========================================================================\n'
