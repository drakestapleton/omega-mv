#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/verified/run_v0.sh: Fail-closed pure-Omega build & verification runner for omc_v0 + om_seal.
# Compiles om_seal (independent admission sealer), omc_v0, test_v0, and unmodified
# seed/rv64/rv64_sim.om with Omega's native seeded compiler (honoring $OMC override; defaults to
# seed/out/omc-x86_64 / seed/out/omc), checks 2x bit-exact reproducibility for om_seal, omc_v0,
# and test_v0, runs om_seal selftest + omc_v0 selftest + CLI compile/eval/print + fail-closed
# controls, runs 1,236 3-way semantic + canonical parse(print(ast))==ast tests + 2,953 codec
# checks, cross-executes 100 emitted RV64IM ELF64 binaries on unmodified seed/rv64/rv64_sim.om,
# seals 5 real CoreOM-0 programs from raw .core bytes via independent om_seal + seal_v0.sh with
# zero-axiom Evidentia OMEV02 proofs, executes every sealed ELF64 binary on unmodified rv64_sim.om,
# and verifies 8/8 mandatory certification negative controls (+ policy axiom injection) fail closed.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$ROOT"

ARCH=$(uname -m)
case "$ARCH" in
  x86_64|amd64)
    OMC="${OMC:-$ROOT/seed/out/omc-x86_64}"
    TARGET_PREFIX="target x86linux"
    HOST_DESC="x86_64 (target x86linux)"
    ;;
  aarch64|arm64)
    OMC="${OMC:-$ROOT/seed/out/omc}"
    TARGET_PREFIX=""
    HOST_DESC="aarch64 (native a64linux)"
    ;;
  *)
    printf 'run_v0.sh: unsupported host architecture: %s\n' "$ARCH" >&2
    exit 3
    ;;
esac

if [ ! -x "$OMC" ]; then
  printf 'run_v0.sh: native seeded compiler not found or not executable: %s\n' "$OMC" >&2
  exit 3
fi

STORE="${EVIDENTIA_STORE:-$ROOT/build/verified/prover/bin/evidentia_store}"
if [ -n "${EVIDENTIA_KERNEL:-}" ]; then
  KERNEL="$EVIDENTIA_KERNEL"
elif [ -x "$ROOT/build/verified/prover/bin/evidentia_kernel_v2_dual" ]; then
  KERNEL="$ROOT/build/verified/prover/bin/evidentia_kernel_v2_dual"
else
  KERNEL="$ROOT/build/verified/prover/bin/evidentia_kernel_v2"
fi
BASE_SLAB="${CERT_BASE_SLAB:-$ROOT/build/verified/proofs/11_kernel_metatheory.omev2}"
NEG6_BAD_SLAB="${NEG6_BAD_SLAB:-$ROOT/build/verified/proofs/10_cakeml_sealer_bft.omev2}"

OUT="$ROOT/build/verified/v0"
ELFS="$OUT/elfs"
CLI="$OUT/cli"
SEAL="$OUT/sealed"
NEG="$OUT/cert_neg"
rm -rf "$ELFS" "$CLI" "$SEAL" "$NEG"
mkdir -p "$OUT" "$ELFS" "$CLI" "$SEAL" "$NEG"

compile_om() {
  src_file="$1"
  out_bin="$2"
  err_file="${out_bin}.err"
  if [ -n "$TARGET_PREFIX" ]; then
    { printf '%s\n' "$TARGET_PREFIX"; cat "$src_file"; } | "$OMC" > "$out_bin" 2> "$err_file"
  else
    "$OMC" < "$src_file" > "$out_bin" 2> "$err_file"
  fi
  chmod 755 "$out_bin"
  rm -f "$err_file"
}

compile_test_v0() {
  out_bin="$1"
  err_file="${out_bin}.err"
  if [ -n "$TARGET_PREFIX" ]; then
    {
      printf '%s\n' "$TARGET_PREFIX"
      sed '/^note === CLI_MAIN_BEGIN ===/,$d' "$ROOT/seed/verified/omc_v0.om"
      cat "$ROOT/seed/verified/test_v0.om"
    } | "$OMC" > "$out_bin" 2> "$err_file"
  else
    {
      sed '/^note === CLI_MAIN_BEGIN ===/,$d' "$ROOT/seed/verified/omc_v0.om"
      cat "$ROOT/seed/verified/test_v0.om"
    } | "$OMC" > "$out_bin" 2> "$err_file"
  fi
  chmod 755 "$out_bin"
  rm -f "$err_file"
}

sha_of() {
  sha256sum "$1" | awk '{print $1}'
}

printf '=== seed/verified/run_v0.sh (%s) ===\n' "$HOST_DESC"
printf 'compiler: %s (sha256=%s)\n' "$OMC" "$(sha_of "$OMC")"
printf 'store:    %s\n' "$STORE"
printf 'kernel:   %s\n' "$KERNEL"

# 0. Policy check: pure seeded .om only under seed/verified/ (standalone Pure Omega/Lean)
BAD_LANG=$(find "$ROOT/seed/verified" -type f \( -name '*.c' -o -name '*.h' -o -name '*.py' -o -name '*.rs' -o -name '*.lean' \) 2>/dev/null || true)
if [ -n "$BAD_LANG" ]; then
  printf 'FAIL: forbidden non-.om source files under seed/verified/:\n%s\n' "$BAD_LANG" >&2
  exit 1
fi
printf '[PASS] policy check: 0 C/Python/Rust/Lean files under seed/verified/\n'

# 1. 2x bit-exact reproducible builds of independent om_seal, omc_v0, test_v0 + unmodified rv64_sim
compile_om "$ROOT/seed/verified/om_seal.om" "$OUT/om_seal"
compile_om "$ROOT/seed/verified/om_seal.om" "$OUT/om_seal.b"
cmp -s "$OUT/om_seal" "$OUT/om_seal.b" || { printf 'FAIL: om_seal 2x build mismatch\n' >&2; exit 1; }
rm -f "$OUT/om_seal.b"
OM_SEAL_SHA=$("$OUT/om_seal" sha256 "$OUT/om_seal")
OM_SEAL_SHA_SYS=$(sha_of "$OUT/om_seal")
[ "$OM_SEAL_SHA" = "$OM_SEAL_SHA_SYS" ] || { printf 'FAIL: om_seal sha256 self-check mismatch\n' >&2; exit 1; }
OM_SEAL_SZ=$(wc -c < "$OUT/om_seal" | tr -d ' ')
printf '[PASS] 2x reproducible build om_seal:  %s B  sha256=%s\n' "$OM_SEAL_SZ" "$OM_SEAL_SHA"

compile_om "$ROOT/seed/verified/omc_v0.om" "$OUT/omc_v0"
compile_om "$ROOT/seed/verified/omc_v0.om" "$OUT/omc_v0.b"
cmp -s "$OUT/omc_v0" "$OUT/omc_v0.b" || { printf 'FAIL: omc_v0 2x build mismatch\n' >&2; exit 1; }
rm -f "$OUT/omc_v0.b"
OMC_V0_SHA=$("$OUT/om_seal" sha256 "$OUT/omc_v0")
OMC_V0_SZ=$(wc -c < "$OUT/omc_v0" | tr -d ' ')
printf '[PASS] 2x reproducible build omc_v0:   %s B  sha256=%s\n' "$OMC_V0_SZ" "$OMC_V0_SHA"

compile_test_v0 "$OUT/test_v0"
compile_test_v0 "$OUT/test_v0.b"
cmp -s "$OUT/test_v0" "$OUT/test_v0.b" || { printf 'FAIL: test_v0 2x build mismatch\n' >&2; exit 1; }
rm -f "$OUT/test_v0.b"
TEST_V0_SHA=$("$OUT/om_seal" sha256 "$OUT/test_v0")
TEST_V0_SZ=$(wc -c < "$OUT/test_v0" | tr -d ' ')
printf '[PASS] 2x reproducible build test_v0:  %s B  sha256=%s\n' "$TEST_V0_SZ" "$TEST_V0_SHA"

compile_om "$ROOT/seed/rv64/rv64_sim.om" "$OUT/rv64_sim"
SIM_SHA=$("$OUT/om_seal" sha256 "$OUT/rv64_sim")
SIM_SZ=$(wc -c < "$OUT/rv64_sim" | tr -d ' ')
printf '[PASS] build seed/rv64/rv64_sim.om:    %s B  sha256=%s\n' "$SIM_SZ" "$SIM_SHA"

# 2. Standalone independent om_seal selftest (19/19) + omc_v0 selftest (14/14)
"$OUT/om_seal" selftest
"$OUT/omc_v0" selftest

# 3. Standalone CLI compile + eval + print + reproducibility + rv64_sim + fail-closed refusal
cat <<'EOF' > "$CLI/gcd.core"
note Euclidean GCD(1071, 462) = 21
v0 = 1071
v1 = 462
while v1 bound 50
  v2 = div v0 v1
  v3 = sub v0 mul v2 v1
  v0 = v1
  v1 = v3
end
ret v0
EOF

cat <<'EOF' > "$CLI/arith_branch.core"
note Arithmetic + if/else branch = 42
v0 = 13
v1 = 7
if lt v1 v0
  v2 = add mul v0 3 3
else
  v2 = 99
end
ret v2
EOF

cat <<'EOF' > "$CLI/wrap64.core"
note 64-bit wrapping arithmetic = 99
v0 = add 18446744073709551615 1
v1 = sub 0 1
v2 = add v1 100
ret add v0 v2
EOF

cat <<'EOF' > "$CLI/divz.core"
ret div 42 0
EOF

cat <<'EOF' > "$CLI/loop_overrun.core"
while 1 bound 5
  v0 = add v0 1
end
ret v0
EOF

cat <<'EOF' > "$CLI/bad_syntax.core"
v16 = 1
EOF

GCD_EV=$("$OUT/omc_v0" eval "$CLI/gcd.core")
[ "$GCD_EV" = "OK 21" ] || { printf 'FAIL: gcd eval got "%s" expected "OK 21"\n' "$GCD_EV" >&2; exit 1; }
"$OUT/omc_v0" print "$CLI/gcd.core" > "$CLI/gcd.canon.core"
"$OUT/omc_v0" print "$CLI/gcd.canon.core" > "$CLI/gcd.canon2.core"
cmp -s "$CLI/gcd.canon.core" "$CLI/gcd.canon2.core" || { printf 'FAIL: omc_v0 print not idempotent\n' >&2; exit 1; }
"$OUT/omc_v0" compile "$CLI/gcd.core" "$CLI/gcd.elf"
"$OUT/omc_v0" compile "$CLI/gcd.canon.core" "$CLI/gcd.b.elf"
cmp -s "$CLI/gcd.elf" "$CLI/gcd.b.elf" || { printf 'FAIL: omc_v0 compile mismatch after canonical print\n' >&2; exit 1; }
rm -f "$CLI/gcd.b.elf"
GCD_RC=0; "$OUT/rv64_sim" "$CLI/gcd.elf" >/dev/null 2>&1 || GCD_RC=$?
[ "$GCD_RC" -eq 21 ] || { printf 'FAIL: rv64_sim gcd.elf exit %s expected 21\n' "$GCD_RC" >&2; exit 1; }

DIVZ_EV=$("$OUT/omc_v0" eval "$CLI/divz.core")
[ "$DIVZ_EV" = "TRAP 2" ] || { printf 'FAIL: divz eval got "%s" expected "TRAP 2"\n' "$DIVZ_EV" >&2; exit 1; }
"$OUT/omc_v0" compile "$CLI/divz.core" "$CLI/divz.elf"
DIVZ_RC=0; "$OUT/rv64_sim" "$CLI/divz.elf" >/dev/null 2>&1 || DIVZ_RC=$?
[ "$DIVZ_RC" -eq 102 ] || { printf 'FAIL: rv64_sim divz.elf exit %s expected 102\n' "$DIVZ_RC" >&2; exit 1; }

LOOP_EV=$("$OUT/omc_v0" eval "$CLI/loop_overrun.core")
[ "$LOOP_EV" = "TRAP 4" ] || { printf 'FAIL: loop_overrun eval got "%s" expected "TRAP 4"\n' "$LOOP_EV" >&2; exit 1; }
"$OUT/omc_v0" compile "$CLI/loop_overrun.core" "$CLI/loop_overrun.elf"
LOOP_RC=0; "$OUT/rv64_sim" "$CLI/loop_overrun.elf" >/dev/null 2>&1 || LOOP_RC=$?
[ "$LOOP_RC" -eq 104 ] || { printf 'FAIL: rv64_sim loop_overrun.elf exit %s expected 104\n' "$LOOP_RC" >&2; exit 1; }

BAD_RC=0; "$OUT/omc_v0" compile "$CLI/bad_syntax.core" "$CLI/bad_syntax.elf" >/dev/null 2>&1 || BAD_RC=$?
[ "$BAD_RC" -ne 0 ] || { printf 'FAIL: bad_syntax.core unexpectedly accepted\n' >&2; exit 1; }
[ ! -e "$CLI/bad_syntax.elf" ] || { printf 'FAIL: bad_syntax.core wrote output file\n' >&2; exit 1; }

printf '[PASS] CLI compile/eval/print/2x-ELF/rv64_sim + fail-closed refusal (gcd=21, divz=102, loop=104, bad=rc%s)\n' "$BAD_RC"

# 4. Run full pure-OM-2 test_v0 suite (edge cases + 1,200 random 3-way + print-rt + codec + 100 ELFs)
"$OUT/test_v0" "$ELFS"

# 5. Cross-execute all 100 emitted RV64IM ELF64 binaries on unmodified seed/rv64/rv64_sim.om
SIM_PASS=0
SIM_TOTAL=0
while IFS=$(printf '\t') read -r elf_path exp_rc; do
  [ -n "$elf_path" ] || continue
  SIM_TOTAL=$((SIM_TOTAL + 1))
  got_rc=0
  "$OUT/rv64_sim" "$elf_path" >/dev/null 2>&1 || got_rc=$?
  if [ "$got_rc" -ne "$exp_rc" ]; then
    printf 'FAIL: rv64_sim %s exited %s expected %s\n' "$elf_path" "$got_rc" "$exp_rc" >&2
    exit 1
  fi
  SIM_PASS=$((SIM_PASS + 1))
done < "$ELFS/manifest.tsv"
[ "$SIM_TOTAL" -eq 100 ] || { printf 'FAIL: expected 100 ELFs in manifest.tsv, got %s\n' "$SIM_TOTAL" >&2; exit 1; }
printf '[PASS] unmodified rv64_sim.om ELF64 cross-execution: %s/%s exact exit-code parity\n' "$SIM_PASS" "$SIM_TOTAL"

# 6. Negative control on unmodified rv64_sim.om: W^X p_flags=7 tamper must exit 91
cp "$ELFS/c001.elf" "$CLI/tampered_wx.elf"
printf '\007' | dd of="$CLI/tampered_wx.elf" bs=1 seek=68 count=1 conv=notrunc 2>/dev/null
WX_RC=0; "$OUT/rv64_sim" "$CLI/tampered_wx.elf" >/dev/null 2>&1 || WX_RC=$?
[ "$WX_RC" -eq 91 ] || { printf 'FAIL: rv64_sim W^X tamper exited %s expected 91\n' "$WX_RC" >&2; exit 1; }
printf '[PASS] rv64_sim.om negative control: W^X p_flags=7 rejected (rc=%s)\n' "$WX_RC"

# 7. Proof-Carrying Compiler sealing from RAW .core bytes via independent om_seal + seal_v0.sh
seal_and_check() {
  name="$1"
  src="$2"
  exp_rc="$3"
  out_elf="$SEAL/${name}.sealed.elf"
  work_dir="$SEAL/${name}.work"
  seal_line="$(OMC_V0="$OUT/omc_v0" OM_SEAL="$OUT/om_seal" EVIDENTIA_STORE="$STORE" EVIDENTIA_KERNEL="$KERNEL" CERT_BASE_SLAB="$BASE_SLAB" \
    sh "$ROOT/seed/verified/seal_v0.sh" "$src" "$out_elf" "$work_dir")"
  case "$seal_line" in
    "SEAL_V0_PASS "*"axiom_mask=0"*) ;;
    *) printf 'FAIL: seal_v0.sh did not emit SEAL_V0_PASS for %s: %s\n' "$name" "$seal_line" >&2; exit 1 ;;
  esac
  [ -x "$out_elf" ] || { printf 'FAIL: sealed ELF not executable: %s\n' "$out_elf" >&2; exit 1; }
  got_rc=0
  "$OUT/rv64_sim" "$out_elf" >/dev/null 2>&1 || got_rc=$?
  if [ "$got_rc" -ne "$exp_rc" ]; then
    printf 'FAIL: sealed %s rv64_sim exited %s expected %s\n' "$name" "$got_rc" "$exp_rc" >&2
    exit 1
  fi
  printf '[PASS] sealed %-13s rv64_sim=%s | %s\n' "$name" "$got_rc" "$seal_line"
}

seal_and_check "gcd"          "$CLI/gcd.core"          21
seal_and_check "arith_branch" "$CLI/arith_branch.core" 42
seal_and_check "wrap64"       "$CLI/wrap64.core"       99
seal_and_check "divz"         "$CLI/divz.core"         102
seal_and_check "loop_overrun" "$CLI/loop_overrun.core" 104

# 8. Mandatory Proof-Carrying Certification Negative Controls (8/8 + policy axiom injection; 0 binaries sealed)
"$OUT/omc_v0" cert "$CLI/divz.core" "$NEG/base.elf" "$NEG/base.evp"

# Neg 1: 1-byte flip in Cert.elfBytes + matching staging ELF (simulating trojaned compiler) -> kernel rc=76
cp "$NEG/base.elf" "$NEG/n1_byte.elf"
printf '\176' | dd of="$NEG/n1_byte.elf" bs=1 seek=0 count=1 conv=notrunc 2>/dev/null
awk '/^def Cert\.elfBytes/ { in_eb=1 } in_eb && !done { if (sub(/\(Byte\.mk Nibble\.x7 Nibble\.xf\)/, "(Byte.mk Nibble.x7 Nibble.xe)")) done=1 } { print }' \
  "$NEG/base.evp" > "$NEG/n1_byte.evp"
N1_RC=0
OM_SEAL="$OUT/om_seal" EVIDENTIA_STORE="$STORE" EVIDENTIA_KERNEL="$KERNEL" CERT_BASE_SLAB="$BASE_SLAB" \
  sh "$ROOT/seed/verified/seal_v0.sh" --seal-staged "$CLI/divz.core" "$NEG/n1_byte.elf" "$NEG/n1_byte.evp" "$NEG/n1_out.elf" "$NEG/n1.work" >/dev/null 2>&1 || N1_RC=$?
[ "$N1_RC" -eq 76 ] || { printf 'FAIL: cert neg1 (1-byte flip in Cert.elfBytes) expected rc=76, got rc=%s\n' "$N1_RC" >&2; exit 1; }
[ ! -e "$NEG/n1_out.elf" ] || { printf 'FAIL: cert neg1 unexpectedly sealed output binary\n' >&2; exit 1; }

# Neg 2: 1-word flip in Cert.words -> kernel rc=76
awk '/^def Cert\.words/ { in_w=1 } in_w && !done { if (sub(/Bit\.b0/, "Bit.b1")) done=1 } { print }' \
  "$NEG/base.evp" > "$NEG/n2_word.evp"
N2_RC=0
OM_SEAL="$OUT/om_seal" EVIDENTIA_STORE="$STORE" EVIDENTIA_KERNEL="$KERNEL" CERT_BASE_SLAB="$BASE_SLAB" \
  sh "$ROOT/seed/verified/seal_v0.sh" --seal-staged "$CLI/divz.core" "$NEG/base.elf" "$NEG/n2_word.evp" "$NEG/n2_out.elf" "$NEG/n2.work" >/dev/null 2>&1 || N2_RC=$?
[ "$N2_RC" -eq 76 ] || { printf 'FAIL: cert neg2 (1-word flip in Cert.words) expected rc=76, got rc=%s\n' "$N2_RC" >&2; exit 1; }
[ ! -e "$NEG/n2_out.elf" ] || { printf 'FAIL: cert neg2 unexpectedly sealed output binary\n' >&2; exit 1; }

# Neg 3: mismatched Cert.prog -> kernel rc=76
awk 'prev_prog { print "  (CoreStmt.SSkip Word64)"; prev_prog=0; next } /^def Cert\.prog/ { prev_prog=1 } { print }' \
  "$NEG/base.evp" > "$NEG/n3_prog.evp"
N3_RC=0
OM_SEAL="$OUT/om_seal" EVIDENTIA_STORE="$STORE" EVIDENTIA_KERNEL="$KERNEL" CERT_BASE_SLAB="$BASE_SLAB" \
  sh "$ROOT/seed/verified/seal_v0.sh" --seal-staged "$CLI/divz.core" "$NEG/base.elf" "$NEG/n3_prog.evp" "$NEG/n3_out.elf" "$NEG/n3.work" >/dev/null 2>&1 || N3_RC=$?
[ "$N3_RC" -eq 76 ] || { printf 'FAIL: cert neg3 (mismatched Cert.prog) expected rc=76, got rc=%s\n' "$N3_RC" >&2; exit 1; }
[ ! -e "$NEG/n3_out.elf" ] || { printf 'FAIL: cert neg3 unexpectedly sealed output binary\n' >&2; exit 1; }

# Neg 4: staging-only 1-byte ELF tamper (Cert.elfBytes mismatch) -> independent om_seal verify-elf rc=16
N4_RC=0
OM_SEAL="$OUT/om_seal" EVIDENTIA_STORE="$STORE" EVIDENTIA_KERNEL="$KERNEL" CERT_BASE_SLAB="$BASE_SLAB" \
  sh "$ROOT/seed/verified/seal_v0.sh" --seal-staged "$CLI/divz.core" "$NEG/n1_byte.elf" "$NEG/base.evp" "$NEG/n4_out.elf" "$NEG/n4.work" >/dev/null 2>&1 || N4_RC=$?
[ "$N4_RC" -eq 16 ] || { printf 'FAIL: cert neg4 (staging-only ELF tamper) expected rc=16, got rc=%s\n' "$N4_RC" >&2; exit 1; }
[ ! -e "$NEG/n4_out.elf" ] || { printf 'FAIL: cert neg4 unexpectedly sealed output binary\n' >&2; exit 1; }

# Neg 5: forged trivial theorem types (Eq@1 Bool Bool.true Bool.true by rfl) on flipped ELF -> independent om_seal check-goals rc=18
{
  sed '/^theorem Cert\.src_parse_exact/,$d' "$NEG/n1_byte.evp"
  printf 'theorem Cert.src_parse_exact (Eq@1 Bool Bool.true Bool.true) by rfl\n'
  printf 'theorem Cert.wf (Eq@1 Bool Bool.true Bool.true) by rfl\n'
  printf 'theorem Cert.words_exact (Eq@1 Bool Bool.true Bool.true) by rfl\n'
  printf 'theorem Cert.elf_exact (Eq@1 Bool Bool.true Bool.true) by rfl\n'
  printf 'theorem Cert.is_wx (Eq@1 Bool Bool.true Bool.true) by rfl\n'
  printf 'theorem Cert.soundness (Eq@1 Bool Bool.true Bool.true) by rfl\n'
} > "$NEG/n5_forged.evp"
N5_RC=0
OM_SEAL="$OUT/om_seal" EVIDENTIA_STORE="$STORE" EVIDENTIA_KERNEL="$KERNEL" CERT_BASE_SLAB="$BASE_SLAB" \
  sh "$ROOT/seed/verified/seal_v0.sh" --seal-staged "$CLI/divz.core" "$NEG/n1_byte.elf" "$NEG/n5_forged.evp" "$NEG/n5_out.elf" "$NEG/n5.work" >/dev/null 2>&1 || N5_RC=$?
[ "$N5_RC" -eq 18 ] || { printf 'FAIL: cert neg5 (forged trivial theorem types) expected rc=18, got rc=%s\n' "$N5_RC" >&2; exit 1; }
[ ! -e "$NEG/n5_out.elf" ] || { printf 'FAIL: cert neg5 unexpectedly sealed output binary\n' >&2; exit 1; }

# Neg 6: spoofed base slab (10_cakeml_sealer_bft.omev2 instead of pinned 11_kernel_metatheory.omev2) -> independent om_seal check-base rc=20
N6_RC=0
OMC_V0="$OUT/omc_v0" OM_SEAL="$OUT/om_seal" EVIDENTIA_STORE="$STORE" EVIDENTIA_KERNEL="$KERNEL" \
  CERT_BASE_SLAB="$NEG6_BAD_SLAB" \
  sh "$ROOT/seed/verified/seal_v0.sh" "$CLI/divz.core" "$NEG/n6_out.elf" "$NEG/n6.work" >/dev/null 2>&1 || N6_RC=$?
[ "$N6_RC" -eq 20 ] || { printf 'FAIL: cert neg6 (spoofed base slab) expected rc=20, got rc=%s\n' "$N6_RC" >&2; exit 1; }
[ ! -e "$NEG/n6_out.elf" ] || { printf 'FAIL: cert neg6 unexpectedly sealed output binary\n' >&2; exit 1; }

# Neg 7: 1-byte flip in <in.core> vs Cert.srcBytes -> independent om_seal verify-src rc=15
printf 'ret div 43 0\n' > "$NEG/n7_src.core"
N7_RC=0
OM_SEAL="$OUT/om_seal" EVIDENTIA_STORE="$STORE" EVIDENTIA_KERNEL="$KERNEL" CERT_BASE_SLAB="$BASE_SLAB" \
  sh "$ROOT/seed/verified/seal_v0.sh" --seal-staged "$NEG/n7_src.core" "$NEG/base.elf" "$NEG/base.evp" "$NEG/n7_out.elf" "$NEG/n7.work" >/dev/null 2>&1 || N7_RC=$?
[ "$N7_RC" -eq 15 ] || { printf 'FAIL: cert neg7 (raw .core flip vs Cert.srcBytes) expected rc=15, got rc=%s\n' "$N7_RC" >&2; exit 1; }
[ ! -e "$NEG/n7_out.elf" ] || { printf 'FAIL: cert neg7 unexpectedly sealed output binary\n' >&2; exit 1; }

# Neg 8: 1-byte flip in BOTH <in.core> and Cert.srcBytes ('2'->'3', keeping old Cert.prog=42) -> dual-ISA kernel rejects rc=76
awk '/^def Cert\.srcBytes/ { in_sb=1 } in_sb && !done { if (sub(/\(Byte\.mk Nibble\.x3 Nibble\.x2\)/, "(Byte.mk Nibble.x3 Nibble.x3)")) done=1 } { print }' \
  "$NEG/base.evp" > "$NEG/n8_both.evp"
N8_RC=0
OM_SEAL="$OUT/om_seal" EVIDENTIA_STORE="$STORE" EVIDENTIA_KERNEL="$KERNEL" CERT_BASE_SLAB="$BASE_SLAB" \
  sh "$ROOT/seed/verified/seal_v0.sh" --seal-staged "$NEG/n7_src.core" "$NEG/base.elf" "$NEG/n8_both.evp" "$NEG/n8_out.elf" "$NEG/n8.work" >/dev/null 2>&1 || N8_RC=$?
[ "$N8_RC" -eq 76 ] || { printf 'FAIL: cert neg8 (flipped <in.core> + Cert.srcBytes vs old Cert.prog) expected rc=76, got rc=%s\n' "$N8_RC" >&2; exit 1; }
[ ! -e "$NEG/n8_out.elf" ] || { printf 'FAIL: cert neg8 unexpectedly sealed output binary\n' >&2; exit 1; }

# Neg 9 (policy guard): injected axiom line in cert.evp -> independent om_seal check-policy rc=73
{
  cat "$NEG/base.evp"
  printf '\naxiom Evil Prop\n'
} > "$NEG/n9_axiom.evp"
N9_RC=0
OM_SEAL="$OUT/om_seal" EVIDENTIA_STORE="$STORE" EVIDENTIA_KERNEL="$KERNEL" CERT_BASE_SLAB="$BASE_SLAB" \
  sh "$ROOT/seed/verified/seal_v0.sh" --seal-staged "$CLI/divz.core" "$NEG/base.elf" "$NEG/n9_axiom.evp" "$NEG/n9_out.elf" "$NEG/n9.work" >/dev/null 2>&1 || N9_RC=$?
[ "$N9_RC" -eq 73 ] || { printf 'FAIL: cert neg9 (injected axiom line) expected rc=73, got rc=%s\n' "$N9_RC" >&2; exit 1; }
[ ! -e "$NEG/n9_out.elf" ] || { printf 'FAIL: cert neg9 unexpectedly sealed output binary\n' >&2; exit 1; }

printf '[PASS] cert negative controls: 1B-Cert.elfBytes=rc%s, 1W-Cert.words=rc%s, bad-Cert.prog=rc%s, staging-ELF=rc%s, forged-types=rc%s, bad-base=rc%s, src-mismatch=rc%s, src+cert-flip=rc%s, axiom-inject=rc%s (0 binaries sealed)\n' \
  "$N1_RC" "$N2_RC" "$N3_RC" "$N4_RC" "$N5_RC" "$N6_RC" "$N7_RC" "$N8_RC" "$N9_RC"

printf '=== omc_v0 VERDICT: PASS (Proof-Carrying Compiler, independent om_seal + zero-axiom OMEV02 raw-src-to-ELF sealed, host/emulated RV64IM, pure seeded OM-2) ===\n'
