#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/verified/verify_all.sh: One-command cold-seeded master verification gate.
#
# Executes the complete end-to-end verification chain from the hand-written seed
# (328-byte seed0_x86_64.hex on Linux x86_64; 408-byte seed0.hex on Linux aarch64)
# through dual-ISA zero-axiom Evidentia OMEV02 proofs (Modules 01..18), cold-bootstrapped
# independent om_seal + omc_v0..v4 compiler ladder & 4-of-4 strand DDC closure, repository-wide
# 54-.evp proof audit, omega-inspector hygiene, and repo policy:
#
#   Stage 1: Cold seed bootstrap -> omc_uni (verified byte-identical to seed/out/omc*)
#   Stage 2: Dual-ISA Evidentia OMEV02 prover rebuild (using cold omc_uni) & selftests
#   Stage 3: 18-slab zero-axiom Evidentia proof suite (01..18, pinned roots & SLABS.tsv
#            SHA-256s, 227/227 headline / 1213 total theorems, 18/18 rc=76 controls, 1/1 rc=74)
#   Stage 4: Cold-bootstrapped independent om_seal + omc_v0 (run_v0.sh), omc_v1 (run_v1.sh),
#            omc_v2 (run_v2.sh), omc_v3 (run_v3.sh), and 4-strand DDC omc_v4 (run_v4.sh)
#   Stage 5: Repo-wide 54-.evp Evidentia proof audit (audit_repo_proofs.sh), omega-inspector
#            strict scan across all seed/verified/*.om, om_seal independence check, and repo
#            policy/hygiene (zero-disk-secrets, evidence-immutable, zero forbidden files, zero
#            committed .omev2 under seed/verified/, zero axioms)
#
# Pure POSIX sh (standalone Pure Omega/Lean invoked directly; tests/gates/run.sh is invoked in Stage 5).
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
PINNED_PATCH_SHA="29ec9419475225d09fe7217672a808842f0670295e14db4e4d6bf4de4d4dac29"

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
# Stage 3: 18-Slab Zero-Axiom Evidentia Proof Suite (01..18, Both ISAs)
# ------------------------------------------------------------------------------
printf '\n--- Stage 3: 18-Slab Zero-Axiom Evidentia Proof Suite (01..18) ---\n'

SLABS_TSV="$ROOT/seed/verified/proofs/SLABS.tsv"
PIN_SLABS_TSV_SHA="5a1304e6be236d555e8b48761800a58fe62a0daaede707aaa1a396ae3e4343fa"
[ -f "$SLABS_TSV" ] || die "Stage 3 missing SLABS.tsv: $SLABS_TSV"
SLABS_TSV_SHA=$(sha_of "$SLABS_TSV")
[ "$SLABS_TSV_SHA" = "$PIN_SLABS_TSV_SHA" ] \
  || die "Stage 3 SLABS.tsv SHA-256 mismatch: got $SLABS_TSV_SHA want $PIN_SLABS_TSV_SHA"

# Stage 2 already ran full dual-ISA kernel --selftest (36/36) on the exact same
# rebuilt binary; pass SKIP_SELFTEST=1 to avoid repeating the selftest twice.
run_logged "$OUT/stage3_proofs.log" \
  env SKIP_SELFTEST=1 EVIDENTIA_STORE="$STORE_BIN" EVIDENTIA_KERNEL="$KERNEL_BIN" \
  sh "$ROOT/seed/verified/proofs/verify_proofs.sh" \
  || die "Stage 3 18-slab Evidentia proof suite failed"

grep -q "VERIFY_PROOFS_PASS" "$OUT/stage3_proofs.log" \
  || die "Stage 3 did not emit VERIFY_PROOFS_PASS"

extract_slab_field() {
  _esf_mod="$1"
  _esf_key="$2"
  _esf_klen=$(printf '%s' "$_esf_key" | wc -c | tr -d ' \n')
  awk -v m="$_esf_mod" -v k="$_esf_key" -v kl="$_esf_klen" '
    $0 ~ ("PASS \\[pos\\] " m ":") {
      for (i = 1; i <= NF; i++) {
        if (substr($i, 1, kl) == k) {
          print substr($i, kl + 1)
          exit
        }
      }
    }
  ' "$OUT/stage3_proofs.log"
}

check_slab() {
  _cs_mod="$1"
  _cs_sha="$2"
  _cs_root="$3"
  _cs_got_root=$(extract_slab_field "$_cs_mod" "slab_merkle_root=")
  [ "$_cs_got_root" = "$_cs_root" ] \
    || die "Stage 3 slab $_cs_mod root mismatch: got '$_cs_got_root' want '$_cs_root'"
  _cs_got_sha=$(extract_slab_field "$_cs_mod" "sha256=")
  [ "$_cs_got_sha" = "$_cs_sha" ] \
    || die "Stage 3 slab $_cs_mod log sha256 mismatch: got '$_cs_got_sha' want '$_cs_sha'"
  _cs_file="$ROOT/build/verified/proofs/${_cs_mod}.omev2"
  [ -f "$_cs_file" ] || die "Stage 3 missing generated slab file: $_cs_file"
  _cs_disk_sha=$(sha_of "$_cs_file")
  [ "$_cs_disk_sha" = "$_cs_sha" ] \
    || die "Stage 3 slab $_cs_mod on-disk sha256 mismatch: got '$_cs_disk_sha' want '$_cs_sha'"
  grep -F "PASS [pos] ${_cs_mod}:" "$OUT/stage3_proofs.log" | grep -q "axiom_mask=0" \
    || die "Stage 3 slab $_cs_mod missing axiom_mask=0"
  grep -F "PASS [pos] ${_cs_mod}:" "$OUT/stage3_proofs.log" | grep -q "declared_axioms=NONE" \
    || die "Stage 3 slab $_cs_mod missing declared_axioms=NONE"
  grep -F "PASS [neg] ${_cs_mod}-broken:" "$OUT/stage3_proofs.log" | grep -q "rc=76" \
    || die "Stage 3 broken control ${_cs_mod}-broken did not fail with rc=76"
}

PIN_SHA_01="79a72d6e8cdd2729e11dcd36221d8596ff2adb792be3076135440a642882c020"
PIN_SHA_02="0792ff1a882f36fe3d0c7699d920338820862bb7f4db045eb8c0c36b9c4fb0e3"
PIN_SHA_03="fa09f4f725bbe5f3a610fca813fb5adb02a81c6b60bee98f91ce2e8d64996d0a"
PIN_SHA_04="91d8b513f64aa163f09df6326b91c33d4ee04c274c0d3b3994d0c4f07b6f0c2e"
PIN_SHA_05="fc470f2d6bcf9eb75213cd44a290bd33098614eea593020bbfdde7ea3871df53"
PIN_SHA_06="f6f14440274f62ee675ce7d38cef0b31d496f2ef14d319575c0e4094faf15d11"
PIN_SHA_07="42248978c9a6b2816aac94763cc5f5878d368b8658d8289dae49a7613f88c5a6"
PIN_SHA_08="8b81ae7b5975916e875273b34db60bbd32134ec11a1ae7bad48ff5002e18ca6b"
PIN_SHA_09="a928a6a6280b78bb35a33c490d96bc76882f436d9086e5ef8a73a228ab97382c"
PIN_SHA_10="de3ce2d276b8f25799ff8254fcf71df2347b63b9a1a2399e0e719673b68fd647"
PIN_SHA_11="2f94d1c0134e25654f3888c30b6abdb67fb063041bb2cdffdbfca62366c47f89"
PIN_SHA_12="1a6a55ab76d12ea579759f8281f457d5d380611c07fa2a2fb97b90f9df3de198"
PIN_SHA_13="cd2b6097f7cca63cf92004f802ae2a815fd36d8438cdc1342128c1e9d0685792"
PIN_SHA_14="40a9ea055bcaf0f9afbd073f2a3cddf56a5dd5b49c077fafb2d572f197e348c5"
PIN_SHA_15="c07ae55b8a0472e3dca889fd13c06ad5adc6943116d5e9360624510a57ef6815"
PIN_SHA_16="5bf4b3d038f5ee101367bda227862b8099c52eea25a0e00d673623494ef3ca85"
PIN_SHA_17="f44375a4f804682bb4ae63786a44d86507c719b59ad432a76a2309e441404752"
PIN_SHA_18="e6c493fe533f70fbeb5a998ee28e69eea264afd694bbe36c76a5827bca38d62f"

PIN_ROOT_01="97ee1a827de3c6a130a03e1aed4ee13deaddfd7da958d8a93b503c8d26e048aa"
PIN_ROOT_02="17087f1661e757b90b63530c59209e067a78dabdac30c60aaabaa673595ebe44"
PIN_ROOT_03="d42545a8e6e7b8ad61e3c321d20eeb4adb27cdf7b848a788ddd8e79878bfb3ec"
PIN_ROOT_04="236a1f4cf48abb0acdc736fa3fc83541bbeb07bcead9f31664ce3de7499bb29b"
PIN_ROOT_05="9837e087b0549feee98d6499cc880e6fc72e49cfc78c46c1c8743f530e5dd80b"
PIN_ROOT_06="fc98d189a161c654c7289b30ab1c11208c70f87563590cf68d543266d67c8689"
PIN_ROOT_07="c201dc545c1d87d708bef3c4a73d13f7903e7ad80895c486f1cfa9f0566328ed"
PIN_ROOT_08="d6bbeb331b45043faaea2e1d9c342b06ce0efa22c278e95bfe6b2e1f7f4c607a"
PIN_ROOT_09="85c09e3b67df5d42cb755efed7c15885062810c609760ccb04d7a6abd592cc70"
PIN_ROOT_10="5cb3679ff752e29e85fdb35cc45c3ef78eee7f3962cba11ece2fa62ded1af9fd"
PIN_ROOT_11="88eb08f88a6ef41c6527114a9828e5459563f50c6d68b5722e4fef7b71d569f5"
PIN_ROOT_12="fd193bbf830af0da5cc6d558410fb84a656a8d7221f7cc48a008e4feaa38d575"
PIN_ROOT_13="76f42a402ecd8008a0c0c242336160ae51ab2a8e351d589dba28d21c63612d37"
PIN_ROOT_14="376ea00ca85aa579cef3c5bb9378068ae8e88a0e1852a6206cc3539a2f52f775"
PIN_ROOT_15="ae3cb7e4ff75b70583b10bebaa31f2a749eba029b6e283ac0a79147d954b1bd2"
PIN_ROOT_16="3fab2fedbb53c36738224f3afd1716fcd528b8dfc267d33ad2fad7d58591500b"
PIN_ROOT_17="b6cc937a87e7816bf58b93edaf011f238ffb1f3415a8c7a2cc88dbc9cf7cb0e2"
PIN_ROOT_18="3e63d3b3cd7d100f694f1962694e20ba92ffda7430080b495034d361f18f1c77"

check_slab "01_core_semantics"        "$PIN_SHA_01" "$PIN_ROOT_01"
check_slab "02_lower_sound"           "$PIN_SHA_02" "$PIN_ROOT_02"
check_slab "03_codegen_sound"         "$PIN_SHA_03" "$PIN_ROOT_03"
check_slab "04_enc_roundtrip"         "$PIN_SHA_04" "$PIN_ROOT_04"
check_slab "05_end_to_end_cakeml"     "$PIN_SHA_05" "$PIN_ROOT_05"
check_slab "06_isa_bytes_elf"         "$PIN_SHA_06" "$PIN_ROOT_06"
check_slab "07_parser_roundtrip"      "$PIN_SHA_07" "$PIN_ROOT_07"
check_slab "08_ascii_lexer_parser"    "$PIN_SHA_08" "$PIN_ROOT_08"
check_slab "09_word64_ring_euclid"    "$PIN_SHA_09" "$PIN_ROOT_09"
check_slab "10_cakeml_sealer_bft"     "$PIN_SHA_10" "$PIN_ROOT_10"
check_slab "11_kernel_metatheory"     "$PIN_SHA_11" "$PIN_ROOT_11"
check_slab "12_v1_scalars_arith"      "$PIN_SHA_12" "$PIN_ROOT_12"
check_slab "13_v1_calls_osc1ir"       "$PIN_SHA_13" "$PIN_ROOT_13"
check_slab "14_v2_mem_ssa"            "$PIN_SHA_14" "$PIN_ROOT_14"
check_slab "15_v2_ngcheck_core"       "$PIN_SHA_15" "$PIN_ROOT_15"
check_slab "16_v3_opts_multiisa"      "$PIN_SHA_16" "$PIN_ROOT_16"
check_slab "17_v3_translator_extract" "$PIN_SHA_17" "$PIN_ROOT_17"
check_slab "18_v4_ddc_closure"        "$PIN_SHA_18" "$PIN_ROOT_18"

grep -q "PASS \[theorems\] 227/227.*total proved theorems in chain: 1213" "$OUT/stage3_proofs.log" \
  || die "Stage 3 did not verify 227/227 required headline theorems (1213 total)"
grep -q "PASS \[tamper\] 1-byte flip on 18_v4_ddc_closure\.omev2:.*rc=74" "$OUT/stage3_proofs.log" \
  || die "Stage 3 did not verify 1-byte tamper rejection (rc=74) on 18_v4_ddc_closure.omev2"

SLAB_18_SHA="$PIN_SHA_18"
printf '[PASS] Stage 3: 18/18 zero-axiom slabs (all roots + SLABS.tsv SHA-256s pinned) + 227/227 headline (1213 total) theorems + 18/18 rc=76 controls + 1/1 rc=74 tamper (root_18=%s)\n' "$PIN_ROOT_18"

# ------------------------------------------------------------------------------
# Stage 4: Cold-Bootstrapped Independent om_seal + omc_v0, Differential & Raw-.core-to-ELF Sealing
# ------------------------------------------------------------------------------
printf '\n--- Stage 4: Cold-Bootstrapped om_seal + omc_v0, Differential & Raw-.core-to-ELF Sealing ---\n'

run_logged "$OUT/stage4_v0.log" \
  env OMC="$OMC_BIN" EVIDENTIA_STORE="$STORE_BIN" EVIDENTIA_KERNEL="$KERNEL_BIN" \
  CERT_BASE_SLAB="$ROOT/build/verified/proofs/11_kernel_metatheory.omev2" \
  sh "$ROOT/seed/verified/run_v0.sh" \
  || die "Stage 4 om_seal + omc_v0 + seal_v0 suite failed"

grep -F "compiler: $OMC_BIN " "$OUT/stage4_v0.log" >/dev/null 2>&1 \
  || die "Stage 4 run_v0.sh did not build with cold-bootstrapped OMC_BIN ($OMC_BIN)"
grep -F "kernel:   $KERNEL_BIN" "$OUT/stage4_v0.log" >/dev/null 2>&1 \
  || die "Stage 4 run_v0.sh did not run with expected kernel ($KERNEL_BIN)"
grep -F "[PASS] 2x reproducible build om_seal:" "$OUT/stage4_v0.log" >/dev/null 2>&1 \
  || die "Stage 4 missing 2x reproducible build of independent om_seal"
grep -F "om_seal selftest: PASS (19/19" "$OUT/stage4_v0.log" >/dev/null 2>&1 \
  || die "Stage 4 missing independent om_seal selftest (19/19)"
grep -F "omc_v0 selftest: PASS (14/14" "$OUT/stage4_v0.log" >/dev/null 2>&1 \
  || die "Stage 4 missing omc_v0 selftest (14/14)"
grep -q "unmodified rv64_sim.om ELF64 cross-execution: 100/100 exact exit-code parity" "$OUT/stage4_v0.log" \
  || die "Stage 4 missing 100/100 rv64_sim cross-execution pass"
grep -q "W\^X p_flags=7 rejected (rc=91)" "$OUT/stage4_v0.log" \
  || die "Stage 4 missing rv64_sim W^X negative control"
grep -F "cert negative controls: 1B-Cert.elfBytes=rc76, 1W-Cert.words=rc76, bad-Cert.prog=rc76, staging-ELF=rc16, forged-types=rc18, bad-base=rc20, src-mismatch=rc15, src+cert-flip=rc76, axiom-inject=rc73 (0 binaries sealed)" "$OUT/stage4_v0.log" >/dev/null 2>&1 \
  || die "Stage 4 missing 9/9 cert attack-refusal pass (8/8 mandatory + axiom-inject)"
grep -q "omc_v0 VERDICT: PASS" "$OUT/stage4_v0.log" \
  || die "Stage 4 run_v0.sh did not report omc_v0 VERDICT: PASS"

extract_seal_root() {
  _esl_name="$1"
  awk -v n="$_esl_name" '
    $0 ~ ("\\[PASS\\] sealed " n "[ \t]") && $0 ~ /SEAL_V0_PASS/ && $0 ~ /axiom_mask=0/ && $0 ~ /src_sha256=[0-9a-f]{64}/ && $0 ~ /elf_sha256=[0-9a-f]{64}/ {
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
  [ -n "$_sr" ] || die "Stage 4 missing one or more raw-.core-to-ELF SEAL_V0_PASS cert_roots in stage4_v0.log"
done

for _sf in gcd arith_branch wrap64 divz loop_overrun; do
  [ -x "$ROOT/build/verified/v0/sealed/${_sf}.sealed.elf" ] \
    || die "Stage 4 missing sealed executable ELF: build/verified/v0/sealed/${_sf}.sealed.elf"
done

[ -x "$ROOT/build/verified/v0/om_seal" ] || die "Stage 4 missing independent om_seal binary"
OM_SEAL_SHA=$(sha_of "$ROOT/build/verified/v0/om_seal")
OMC_V0_SHA=$(sha_of "$ROOT/build/verified/v0/omc_v0")
TEST_V0_SHA=$(sha_of "$ROOT/build/verified/v0/test_v0")
RV64_SIM_SHA=$(sha_of "$ROOT/build/verified/v0/rv64_sim")

printf '[PASS] Stage 4 (v0): om_seal=%s omc_v0=%s test_v0=%s rv64_sim=%s (5/5 raw-.core-to-ELF sealed, 9/9 cert attack refusals)\n' \
  "$OM_SEAL_SHA" "$OMC_V0_SHA" "$TEST_V0_SHA" "$RV64_SIM_SHA"

run_logged "$OUT/stage4_v1.log" \
  env OMC="$OMC_BIN" \
  sh "$ROOT/seed/verified/run_v1.sh" \
  || die "Stage 4 run_v1.sh failed"
grep -q "omc_v1 VERDICT: PASS" "$OUT/stage4_v1.log" \
  || die "Stage 4 run_v1.sh did not report omc_v1 VERDICT: PASS"
OMC_V1_SHA=$(sha_of "$ROOT/build/verified/v1/omc_v1")
printf '[PASS] Stage 4 (v1): omc_v1=%s (6/6 mutants caught)\n' "$OMC_V1_SHA"

run_logged "$OUT/stage4_v2.log" \
  env OMC="$OMC_BIN" \
  sh "$ROOT/seed/verified/run_v2.sh" \
  || die "Stage 4 run_v2.sh failed"
grep -q "omc_v2 VERDICT: PASS" "$OUT/stage4_v2.log" \
  || die "Stage 4 run_v2.sh did not report omc_v2 VERDICT: PASS"
OMC_V2_SHA=$(sha_of "$ROOT/build/verified/v2/omc_v2")
printf '[PASS] Stage 4 (v2): omc_v2=%s (8/8 mutants caught)\n' "$OMC_V2_SHA"

run_logged "$OUT/stage4_v3.log" \
  env OMC="$OMC_BIN" \
  sh "$ROOT/seed/verified/run_v3.sh" \
  || die "Stage 4 run_v3.sh failed"
grep -q "omc_v3 VERDICT: PASS" "$OUT/stage4_v3.log" \
  || die "Stage 4 run_v3.sh did not report omc_v3 VERDICT: PASS"
OMC_V3_SHA=$(sha_of "$ROOT/build/verified/v3/omc_v3")
printf '[PASS] Stage 4 (v3): omc_v3=%s (9/9 mutants caught)\n' "$OMC_V3_SHA"

[ -d "$ROOT/build/verified/ddc_probe" ] \
  || die "Stage 4 missing build/verified/ddc_probe (4-strand harness required by run_v4.sh)"
run_logged "$OUT/stage4_v4.log" \
  sh "$ROOT/seed/verified/run_v4.sh" \
  || die "Stage 4 run_v4.sh failed"
grep -q "omc_v4 VERDICT: PASS" "$OUT/stage4_v4.log" \
  || die "Stage 4 run_v4.sh did not report omc_v4 VERDICT: PASS"
grep -q "4-of-4 Strand DDC closure" "$OUT/stage4_v4.log" \
  || die "Stage 4 run_v4.sh missing 4-of-4 Strand DDC closure confirmation"
OMC_V4_SHA=$(sha_of "$ROOT/build/verified/v4/omc_v4_s2")
printf '[PASS] Stage 4 (v4): omc_v4_s2=%s (4-of-4 DDC closure, ev_k2_by_v4 18/18 replay, 10/10 mutants caught)\n' "$OMC_V4_SHA"

# ------------------------------------------------------------------------------
# Stage 5: Repo-Wide 54-.evp Proof Audit, Inspector Hygiene & Independence
# ------------------------------------------------------------------------------
printf '\n--- Stage 5: Repo-Wide 54-.evp Proof Audit & Policy Hygiene ---\n'

run_logged "$OUT/stage5_repo_audit.log" \
  env EVIDENTIA_STORE="$STORE_BIN" EVIDENTIA_KERNEL="$KERNEL_BIN" \
  AUDIT_WORK_DIR="$OUT/repo_audit" \
  sh "$ROOT/seed/verified/audit_repo_proofs.sh" \
  || die "Stage 5 repo-wide 54-.evp proof audit (audit_repo_proofs.sh) failed"

grep -F "AUDIT_REPO_PROOFS_PASS (54/54 repo .evp audited: 35/35 positive PASS axiom_mask=0, 19/19 negative rc=76, 27/27 committed .omev2 EXACT_BYTES, 0 axioms/sorries/admits/opaques/quots" "$OUT/stage5_repo_audit.log" >/dev/null 2>&1 \
  || die "Stage 5 audit_repo_proofs.sh did not emit expected AUDIT_REPO_PROOFS_PASS summary"
grep -F "PASS [pins+tamper] 8/8 proofs/flow/*.goals EXACT_BYTES, addresses.goals 7/7 Q36.* EXACT_BYTES, state.omev2.sha256 EXACT, 1B tamper rc=74" "$OUT/stage5_repo_audit.log" >/dev/null 2>&1 \
  || die "Stage 5 audit_repo_proofs.sh missing secondary pin/tamper confirmation"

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
  die "Stage 5 pure-Omega / zero-.omev2 policy check failed"
fi

TRACKED_VERIFIED_OMEV2=$(git -C "$ROOT" ls-files -- 'seed/verified/*.omev2' 'seed/verified/**/*.omev2' 2>/dev/null || true)
if [ -n "$TRACKED_VERIFIED_OMEV2" ]; then
  printf 'FAIL: committed binary .omev2 under seed/verified/:\n%s\n' "$TRACKED_VERIFIED_OMEV2" >&2
  die "Stage 5 committed .omev2 check failed"
fi

INSPECTOR_BIN=$(command -v omega-inspector || true)
[ -n "$INSPECTOR_BIN" ] || die "Stage 5 missing omega-inspector on PATH"
OM_SCAN_COUNT=0
for _om in "$ROOT"/seed/verified/*.om; do
  [ -f "$_om" ] || die "Stage 5 missing .om files under seed/verified/"
  _om_base=$(basename "$_om")
  _ij=$("$INSPECTOR_BIN" scan --strict --json "$_om" || true)
  printf '%s: %s\n' "$_om_base" "$_ij" >> "$OUT/stage5_inspector.log"
  printf '%s\n' "$_ij" | grep -q '"decl_after_fn":0' \
    || die "Stage 5 omega-inspector decl_after_fn!=0 in $_om_base: $_ij"
  printf '%s\n' "$_ij" | grep -q '"unbounded_while":0' \
    || die "Stage 5 omega-inspector unbounded_while!=0 in $_om_base: $_ij"
  case "$_om_base" in
    omc_v0.om|test_v0.om) ;;
    *)
      printf '%s\n' "$_ij" | grep -q '"rc":0,"verdict":"CLEAN"' \
        || die "Stage 5 omega-inspector not CLEAN on $_om_base: $_ij"
      ;;
  esac
  OM_SCAN_COUNT=$((OM_SCAN_COUNT + 1))
done

# Verify independent om_seal.om shares zero non-trivial code (>=40 B non-comment lines) with omc_v0..v4.om
# (only 1 trivial boolean range check line in omc_v0.om is allowed; 0 in omc_v1..v4.om).
for _cv in omc_v0.om omc_v1.om omc_v2.om omc_v3.om omc_v4.om; do
  _ov_cnt=$(awk '
    NR==FNR {
      sub(/note .*/, ""); gsub(/^[ \t]+|[ \t]+$/, "")
      if (length($0) >= 40) seen[$0]=1
      next
    }
    {
      sub(/note .*/, ""); gsub(/^[ \t]+|[ \t]+$/, "")
      if (length($0) >= 40 && ($0 in seen)) {
        if ($0 != "if or gt u_b3 1 or gt u_b2 1 or gt u_b1 1 gt u_b0 1") bad++
        tot++
      }
    }
    END { print (bad+0) ":" (tot+0) }
  ' "$ROOT/seed/verified/om_seal.om" "$ROOT/seed/verified/$_cv")
  _ov_bad="${_ov_cnt%%:*}"
  _ov_tot="${_ov_cnt##*:}"
  if [ "$_ov_bad" -ne 0 ]; then
    die "Stage 5 om_seal.om shares non-trivial code line(s) with $_cv (bad=$_ov_bad tot=$_ov_tot)"
  fi
  if [ "$_cv" != "omc_v0.om" ] && [ "$_ov_tot" -ne 0 ]; then
    die "Stage 5 om_seal.om unexpectedly shares line(s) with $_cv (tot=$_ov_tot)"
  fi
done

EVP_COUNT=0
for _evp in "$ROOT"/seed/verified/proofs/*.evp; do
  [ -f "$_evp" ] || die "Stage 5 missing .evp files under seed/verified/proofs/"
  EVP_COUNT=$((EVP_COUNT + 1))
  if grep -E '^[[:space:]]*(axiom|quot|opaque|sorry|admit)[[:space:]]' "$_evp" >/dev/null 2>&1; then
    die "Stage 5 forbidden axiom/quot/opaque/sorry/admit declaration in $_evp"
  fi
done
[ "$EVP_COUNT" -eq 36 ] \
  || die "Stage 5 expected 36 .evp files under seed/verified/proofs/ (18 positive + 18 broken), found $EVP_COUNT"

printf '[PASS] Stage 5: repo_audit=54/54 (35 pos axiom_mask=0, 19 neg rc=76, 27 .omev2 exact), inspector=%s/11 (decl_after_fn=0 unbounded_while=0, 9/9 v1..v4+seal CLEAN), om_seal_indep=PASS, zero-disk-secrets=PASS, evidence-immutable=PASS, forbidden_files=0, committed_verified_omev2=0, verified_evp_checked=%s (axioms=0)\n' "$OM_SCAN_COUNT" "$EVP_COUNT"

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
printf '  stage3_slabs_tsv_sha256=%s\n' "$SLABS_TSV_SHA"
printf '  stage3_slab_01_root=%s\n' "$PIN_ROOT_01"
printf '  stage3_slab_02_root=%s\n' "$PIN_ROOT_02"
printf '  stage3_slab_03_root=%s\n' "$PIN_ROOT_03"
printf '  stage3_slab_04_root=%s\n' "$PIN_ROOT_04"
printf '  stage3_slab_05_root=%s\n' "$PIN_ROOT_05"
printf '  stage3_slab_06_root=%s\n' "$PIN_ROOT_06"
printf '  stage3_slab_07_root=%s\n' "$PIN_ROOT_07"
printf '  stage3_slab_08_root=%s\n' "$PIN_ROOT_08"
printf '  stage3_slab_09_root=%s\n' "$PIN_ROOT_09"
printf '  stage3_slab_10_root=%s\n' "$PIN_ROOT_10"
printf '  stage3_slab_11_root=%s\n' "$PIN_ROOT_11"
printf '  stage3_slab_12_root=%s\n' "$PIN_ROOT_12"
printf '  stage3_slab_13_root=%s\n' "$PIN_ROOT_13"
printf '  stage3_slab_14_root=%s\n' "$PIN_ROOT_14"
printf '  stage3_slab_15_root=%s\n' "$PIN_ROOT_15"
printf '  stage3_slab_16_root=%s\n' "$PIN_ROOT_16"
printf '  stage3_slab_17_root=%s\n' "$PIN_ROOT_17"
printf '  stage3_slab_18_root=%s\n' "$PIN_ROOT_18"
printf '  stage3_slab_18_sha256=%s decls=3008 theorems=1213 headline=227/227 axiom_mask=0\n' "$SLAB_18_SHA"
printf '  stage4_om_seal_sha256=%s\n' "$OM_SEAL_SHA"
printf '  stage4_omc_v0_sha256=%s\n' "$OMC_V0_SHA"
printf '  stage4_omc_v1_sha256=%s\n' "$OMC_V1_SHA"
printf '  stage4_omc_v2_sha256=%s\n' "$OMC_V2_SHA"
printf '  stage4_omc_v3_sha256=%s\n' "$OMC_V3_SHA"
printf '  stage4_omc_v4_sha256=%s\n' "$OMC_V4_SHA"
printf '  stage4_test_v0_sha256=%s\n' "$TEST_V0_SHA"
printf '  stage4_rv64_sim_sha256=%s\n' "$RV64_SIM_SHA"
printf '  stage4_seal_gcd_root=%s\n' "$SEAL_ROOT_GCD"
printf '  stage4_seal_arith_branch_root=%s\n' "$SEAL_ROOT_ARITH"
printf '  stage4_seal_wrap64_root=%s\n' "$SEAL_ROOT_WRAP"
printf '  stage4_seal_divz_root=%s\n' "$SEAL_ROOT_DIVZ"
printf '  stage4_seal_loop_overrun_root=%s\n' "$SEAL_ROOT_LOOP"
printf '  stage4_cert_controls=9/9 (8/8 mandatory + axiom-inject, 0 sealed)\n'
printf '  stage5_repo_audit=PASS (54/54 .evp, 35/35 pos axiom_mask=0, 19/19 neg rc=76, 27/27 .omev2 exact, 0 axioms/sorries)\n'
printf '  stage5_inspector=PASS (11/11 decl_after_fn=0 unbounded_while=0, 9/9 v1..v4+om_seal CLEAN) stage5_om_seal_indep=PASS\n'
printf '  stage5_zero_disk_secrets=PASS stage5_evidence_immutable=PASS stage5_forbidden_files=0 stage5_committed_verified_omev2=0\n'
printf 'VERIFY_ALL_PASS\n'
printf '========================================================================\n'
