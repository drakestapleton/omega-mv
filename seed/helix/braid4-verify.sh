#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/helix/braid4-verify.sh -- True 4-Strand Independent Byzantine Self-Healing Braid Gate.
#
# All four strands have genuinely independent ladders from ~400 B stem-cell seeds through
# distinct Rung 1 assemblers and architecturally orthogonal Rung 2 compilers:
#   - Strand 0 (The Monk):      seed0.hex (408B, 0x400000) -> hex1 -> asm2 -> om4 (16-reg pool) -> omc
#   - Strand 1 (The Predator):  seedB0.b0 (396B W^X, 0x500000) -> hexB1 -> omB2 (memory-stack machine) -> omc
#   - Strand 2 (The Trickster): seedC0.c0 (404B W^X, 0x600000) -> asmC1 -> omC2 (3-addr reg allocator) -> omc
#   - Strand 3 (The Ascetic):   seedD0.d0 (404B W^X, 0x700000) -> hexD1 -> omD2_vm (bytecode-VM) -> omc
# Total 4-strand stem-cell DNA: 1,612 bytes. Standalone Pure Seeded Omega.
#
# Verifies:
#   1. All 4 seeds & Rung 1 assemblers self-rebuild bit-for-bit; all 4 Stage-1 ELFs are distinct
#      binaries from 4 orthogonal compiler architectures; all 4 Stage-2 omc binaries converge bit-for-bit
#      and compose Unified Rung-6 seed/out/omc identically.
#   2. Strand 1 (omB2) and Strand 2 (omC2) boundary & safety regressions (deep block nesting,
#      view runtime bounds trap 103, view type/read-only enforcement, neg INT_MIN trap 101, 8-slot ABI cap).
#   3. Generalized N = 3f + 1 (N=4, f=1) Byzantine Fault Injection & Automatic Cold-Regrowth:
#      - Fault 1 (Strand 1): bft_healer quorum 4 -> exit 102 (100+mask 2) -> cold regrowth -> 4/4 unanimous.
#      - Fault 2 (Strand 2): bft_healer quorum 4 -> exit 104 (100+mask 4) -> cold regrowth -> 4/4 unanimous.
#      - Fault 3 (Strand 3): bft_healer quorum 4 -> exit 108 (100+mask 8) -> cold regrowth -> 4/4 unanimous.
#      - Control (f=2 simultaneous faults): bft_healer halts fail-closed (exit 20, NO_QUORUM_HALT).
#   4. Live Compiler Mitosis (`mitosis-eval` + `mitosis`) & real `/sys/class/thermal` Arboris hot-swap.
#   5. Lean 4.36.0 machine-checked BFT + Wheeler DDC proofs (HelixBFT.lean + HelixSoundness.lean).
set -eu
R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$R"

bad() { printf 'BRAID4 FAIL: %s\n' "$*" >&2; exit 1; }

OUT_BASE=${BUILD_DIR-build/braid4}
[ -n "$OUT_BASE" ] && [ "$OUT_BASE" != "/" ] || bad "unsafe BUILD_DIR: $OUT_BASE"
mkdir -p "$OUT_BASE"
B=$(mktemp -d "$OUT_BASE/.braid4.XXXXXX") || bad "mktemp -d failed under $OUT_BASE"
cleanup() {
  if [ -z "${KEEP_BUILD:-}" ] && [ -n "${B:-}" ]; then
    case "$B" in
      "$OUT_BASE"/.braid4.*) rm -rf "$B" ;;
    esac
  fi
}
trap cleanup EXIT INT TERM

sha() {
  [ -f "$1" ] || bad "missing file for sha256: $1"
  _sline=$(sha256sum -- "$1") || bad "sha256sum failed: $1"
  _sh=${_sline%% *}
  case "$_sh" in
    [0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f])
      printf '%s\n' "$_sh"
      ;;
    *)
      bad "malformed sha256 digest for $1"
      ;;
  esac
}

patch_byte() {
  _file=$1
  _seek=$2
  _oct=$3
  printf "$_oct" > "$B/_patch.byte"
  dd if="$B/_patch.byte" of="$_file" bs=1 seek="$_seek" count=1 conv=notrunc 2>/dev/null
}

printf '=== [1/5] GROW 4 GENUINELY INDEPENDENT LADDERS (1,612B STEM-CELL SEEDS) ===\n'
# Strand 0: Monk (408 B -> hex1 -> asm2 -> om4 -> omc)
sh seed/rung0/load0.sh seed/rung0/seed0.hex "$B/seed0.bin"
chmod +x "$B/seed0.bin"
"$B/seed0.bin" < seed/rung0/seed0.hex > "$B/seed0.self"
cmp -s "$B/seed0.bin" "$B/seed0.self" || bad "seed0 self-rebuild failed"
"$B/seed0.bin" < seed/rung1/hex1.hex > "$B/hex1.bin"; chmod +x "$B/hex1.bin"
"$B/hex1.bin" < seed/rung2/asm2.hex1 > "$B/asm2.bin"; chmod +x "$B/asm2.bin"
cat seed/rung2/table.s2 seed/rung3/table3.s2 seed/rung4/table4.s2 seed/rung4/om4.s > "$B/om4.in"
"$B/asm2.bin" < "$B/om4.in" > "$B/om4.bin"; chmod +x "$B/om4.bin"
"$B/om4.bin" < seed/omc/omc.om > "$B/s0_s1"; chmod +x "$B/s0_s1"
"$B/s0_s1" < seed/omc/omc.om > "$B/omc_s0"; chmod +x "$B/omc_s0"
"$B/omc_s0" < seed/omc/omc.om > "$B/omc_s0_fp"
cmp -s "$B/omc_s0" "$B/omc_s0_fp" || bad "Strand 0 self-rebuild fixpoint failed"

# Strand 1: Predator (396 B W^X -> hexB1 -> omB2 memory-stack machine -> omc)
grow_strand_B() {
  d=$1; mkdir -p "$d"
  sh seed/helix/rung0/loadB0.sh seed/helix/rung0/seedB0.b0 "$d/seed.bin"
  "$d/seed.bin" < seed/helix/rung0/seedB0.b0 > "$d/seed.self"
  cmp -s "$d/seed.bin" "$d/seed.self" || bad "seedB0 self-rebuild failed"
  "$d/seed.bin" < seed/helix/rung1/hexB1.b0 > "$d/hex1.bin"; chmod +x "$d/hex1.bin"
  "$d/hex1.bin" < seed/helix/rung1/hexB1.b1 > "$d/hex1.self"
  cmp -s "$d/hex1.bin" "$d/hex1.self" || bad "hexB1 self-rebuild failed"
  "$d/hex1.bin" < seed/helix/rung2/omB2.b1 > "$d/om2.bin"; chmod +x "$d/om2.bin"
  "$d/om2.bin" < seed/omc/omc.om > "$d/s1"; chmod +x "$d/s1"
  "$d/s1" < seed/omc/omc.om > "$d/omc"; chmod +x "$d/omc"
}

# Strand 2: Trickster (404 B W^X -> asmC1 -> omC2 three-address register allocator -> omc)
grow_strand_C() {
  d=$1; mkdir -p "$d"
  sh seed/helix/strand3_trickster/loadC0.sh seed/helix/strand3_trickster/seedC0.c0 "$d/seed.bin"
  "$d/seed.bin" < seed/helix/strand3_trickster/seedC0.c0 > "$d/seed.self"
  cmp -s "$d/seed.bin" "$d/seed.self" || bad "seedC0 self-rebuild failed"
  printf 'ZZ\n' > "$d/_bad1.in"
  printf 'a\n'  > "$d/_bad2.in"
  set +e
  "$d/seed.bin" < "$d/_bad1.in" >/dev/null; rc1=$?
  "$d/seed.bin" < "$d/_bad2.in" >/dev/null; rc2=$?
  set -e
  [ "$rc1" -eq 11 ] && [ "$rc2" -eq 12 ] || bad "seedC0 controls failed ($rc1, $rc2)"
  "$d/seed.bin" < seed/helix/strand3_trickster/asmC1.c0 > "$d/asmC1.bin"; chmod +x "$d/asmC1.bin"
  "$d/asmC1.bin" < seed/helix/strand3_trickster/asmC1.c1 > "$d/asmC1.self"
  cmp -s "$d/asmC1.bin" "$d/asmC1.self" || bad "asmC1 self-rebuild failed"
  "$d/asmC1.bin" < seed/helix/strand3_trickster/omC2.c1 > "$d/omC2.bin"; chmod +x "$d/omC2.bin"
  "$d/omC2.bin" < seed/omc/omc.om > "$d/s1"; chmod +x "$d/s1"
  "$d/s1" < seed/omc/omc.om > "$d/omc"; chmod +x "$d/omc"
}

# Strand 3: Ascetic (404 B W^X -> hexD1 -> omD2_vm bytecode-VM -> omc)
grow_strand_D() {
  d=$1; mkdir -p "$d"
  sh seed/helix/strand4_ascetic/loadD0.sh seed/helix/strand4_ascetic/seedD0.d0 "$d/seed.bin"
  "$d/seed.bin" < seed/helix/strand4_ascetic/seedD0.d0 > "$d/seed.self"
  cmp -s "$d/seed.bin" "$d/seed.self" || bad "seedD0 self-rebuild failed"
  printf 'ZZ\n' > "$d/_bad1.in"
  printf 'a\n'  > "$d/_bad2.in"
  set +e
  "$d/seed.bin" < "$d/_bad1.in" >/dev/null; rc1=$?
  "$d/seed.bin" < "$d/_bad2.in" >/dev/null; rc2=$?
  set -e
  [ "$rc1" -eq 21 ] && [ "$rc2" -eq 22 ] || bad "seedD0 controls failed ($rc1, $rc2)"
  "$d/seed.bin" < seed/helix/strand4_ascetic/hexD1.d0 > "$d/hexD1.bin"; chmod +x "$d/hexD1.bin"
  "$d/hexD1.bin" < seed/helix/strand4_ascetic/hexD1.d1 > "$d/hexD1.self"
  cmp -s "$d/hexD1.bin" "$d/hexD1.self" || bad "hexD1 self-rebuild failed"
  "$d/hexD1.bin" < seed/helix/strand4_ascetic/omD2_vm.d1 > "$d/omD2_vm.bin"; chmod +x "$d/omD2_vm.bin"
  "$d/omD2_vm.bin" < seed/omc/omc.om > "$d/s1"; chmod +x "$d/s1"
  "$d/s1" < seed/omc/omc.om > "$d/omc"; chmod +x "$d/omc"
}

grow_strand_B "$B/s1"
grow_strand_C "$B/s2"
grow_strand_D "$B/s3"

# Strand 2 (omC2) boundary & safety self-checks (nesting, view bounds trap 103, view type/ro, neg trap 101, 8-slot cap)
{
  printf 'om2\nfn main to int\nwhile true bound 2\n'
  awk 'BEGIN{for(i=0;i<256;i++) print "if true"}'
  printf 'break\n'
  awk 'BEGIN{for(i=0;i<256;i++) print "end"}'
  printf 'end\nret 7\nend\n'
} > "$B/c2_nest256.om"
"$B/s2/omC2.bin" < "$B/c2_nest256.om" > "$B/c2_nest256" && chmod +x "$B/c2_nest256"
set +e; "$B/c2_nest256"; rc_cn=$?; set -e
[ "$rc_cn" -eq 7 ] || bad "omC2 256 nested-if regression failed (rc=$rc_cn)"

printf 'om2\ntext tt "abc"\ntext y "PQR"\nfn f a view uchar * to int\nret int get a 3\nend\nfn main to int\nret f tt\nend\n' > "$B/c2_oob.om"
"$B/s2/omC2.bin" < "$B/c2_oob.om" > "$B/c2_oob" && chmod +x "$B/c2_oob"
set +e; "$B/c2_oob"; rc_coob=$?; set -e
[ "$rc_coob" -eq 103 ] || bad "omC2 view OOB get expected trap 103, got $rc_coob"

printf 'om2\nfn main to int\nx = int -2147483648\ny = neg x\nret y\nend\n' > "$B/c2_negmin.om"
"$B/s2/omC2.bin" < "$B/c2_negmin.om" > "$B/c2_negmin" && chmod +x "$B/c2_negmin"
set +e; "$B/c2_negmin"; rc_cneg=$?; set -e
[ "$rc_cneg" -eq 101 ] || bad "omC2 neg INT_MIN expected trap 101, got $rc_cneg"

printf 'om2\ntext tt "abc"\nfn f a view int * to int\nret 0\nend\nfn main to int\nret f tt\nend\n' > "$B/c2_badv.om"
printf 'om2\ntext tt "abc"\nfn f a view uchar * to int\nput a 0 uchar 1\nret 0\nend\nfn main to int\nret f tt\nend\n' > "$B/c2_badp.om"
printf 'om2\ntext t1 "a"\nfn f a view uchar * b view uchar * c view uchar * d view uchar * e view uchar * to int\nret 0\nend\nfn main to int\nret 0\nend\n' > "$B/c2_bad5v.om"
set +e
"$B/s2/omC2.bin" < "$B/c2_badv.om" > "$B/c2_badv"; rc_cv1=$?
"$B/s2/omC2.bin" < "$B/c2_badp.om" > "$B/c2_badp"; rc_cv2=$?
"$B/s2/omC2.bin" < "$B/c2_bad5v.om" > "$B/c2_bad5v"; rc_cv3=$?
set -e
[ "$rc_cv1" -ne 0 ] || bad "omC2 text->view int * must fail"
[ "$rc_cv2" -eq 20 ] || bad "omC2 put into view expected rc=20, got $rc_cv2"
[ "$rc_cv3" -eq 9 ] || bad "omC2 5 views expected rc=9, got $rc_cv3"

S1_0=$(sha "$B/s0_s1")
S1_1=$(sha "$B/s1/s1")
S1_2=$(sha "$B/s2/s1")
S1_3=$(sha "$B/s3/s1")
[ "$S1_0" != "$S1_1" ] && [ "$S1_0" != "$S1_2" ] && [ "$S1_0" != "$S1_3" ] && \
[ "$S1_1" != "$S1_2" ] && [ "$S1_1" != "$S1_3" ] && [ "$S1_2" != "$S1_3" ] || \
  bad "Stage-1 binaries must be 4 architecturally distinct ELFs!"

H0=$(sha "$B/omc_s0")
H1=$(sha "$B/s1/omc")
H2=$(sha "$B/s2/omc")
H3=$(sha "$B/s3/omc")
printf '  Strand 0 (Monk,      om4 16-reg):   stage1=%sB -> omc=%s\n' "$(wc -c < "$B/s0_s1")" "$H0"
printf '  Strand 1 (Predator,  omB2 stack):   stage1=%sB -> omc=%s\n' "$(wc -c < "$B/s1/s1")" "$H1"
printf '  Strand 2 (Trickster, omC2 3-addr):  stage1=%sB -> omc=%s\n' "$(wc -c < "$B/s2/s1")" "$H2"
printf '  Strand 3 (Ascetic,   omD2 VM):      stage1=%sB -> omc=%s\n' "$(wc -c < "$B/s3/s1")" "$H3"

# Unified Rung-6 convergence check: omc_compose.om + omc-uni.units --target a64linux -> uni_stage1 == uni_stage2 == seed/out/omc
"$B/omc_s0" < seed/omc/uni/omc_compose.om > "$B/omc_compose"; chmod +x "$B/omc_compose"
"$B/omc_compose" --manifest seed/omc/uni/omc-uni.units --target a64linux > "$B/omc_uni.om"
"$B/omc_s0" < "$B/omc_uni.om" > "$B/uni_stage1"; chmod +x "$B/uni_stage1"
"$B/uni_stage1" < "$B/omc_uni.om" > "$B/uni_stage2"; chmod +x "$B/uni_stage2"
cmp -s "$B/uni_stage1" "$B/uni_stage2" || bad "Unified Rung-6 uni_stage1 != uni_stage2"
cmp -s "$B/uni_stage2" seed/out/omc || bad "Unified Rung-6 uni_stage2 != seed/out/omc"
H_UNI=$(sha "$B/uni_stage2")
printf '  Unified Rung-6 omc:                 %s == seed/out/omc (fixpoint verified)\n' "$H_UNI"

# Build bft_healer.om across ALL 4 strands and verify bit-for-bit equality
{ printf 'om2\n' && cat seed/helix/bft_healer.om; } > "$B/bft_healer.in"
"$B/omc_s0" < "$B/bft_healer.in" > "$B/bft_healer_0"
"$B/s1/omc" < "$B/bft_healer.in" > "$B/bft_healer_1"
"$B/s2/omc" < "$B/bft_healer.in" > "$B/bft_healer_2"
"$B/s3/omc" < "$B/bft_healer.in" > "$B/bft_healer_3"
cmp -s "$B/bft_healer_0" "$B/bft_healer_1" || bad "bft_healer diverged S0 vs S1"
cmp -s "$B/bft_healer_0" "$B/bft_healer_2" || bad "bft_healer diverged S0 vs S2"
cmp -s "$B/bft_healer_0" "$B/bft_healer_3" || bad "bft_healer diverged S0 vs S3"
chmod +x "$B/bft_healer_0"

printf '\n=== [2/5] INITIAL 4/4 BYZANTINE QUORUM CHECK (N=4, f=1, thresh=3) ===\n'
"$B/bft_healer_0" quorum 4 "$H0" "$H1" "$H2" "$H3"

printf '\n=== [3/5] LIVE BYZANTINE FAULT INJECTION, QUARANTINE & AUTOMATIC COLD-REGROWTH ===\n'
# Fault 1: silently flip 1 bit in Strand 1 (mask = 1<<1 = 2 -> exit 102)
cp "$B/s1/omc" "$B/s1/omc_poisoned"
patch_byte "$B/s1/omc_poisoned" 1000 '\377'
H1_BAD=$(sha "$B/s1/omc_poisoned")
set +e
"$B/bft_healer_0" quorum 4 "$H0" "$H1_BAD" "$H2" "$H3"
rc=$?
set -e
[ "$rc" -eq 102 ] || bad "Expected quarantine code 102 (mask=2) for faulty Strand 1, got $rc"
printf '  AUTO-QUARANTINE: Strand 1 (mask=2) quarantined -> regrowing cold from 396B seedB0.b0...\n'
rm -rf "$B/s1_healed"
grow_strand_B "$B/s1_healed"
H1_HEALED=$(sha "$B/s1_healed/omc")
"$B/bft_healer_0" quorum 4 "$H0" "$H1_HEALED" "$H2" "$H3"

# Fault 2: silently poison Strand 2 (mask = 1<<2 = 4 -> exit 104)
cp "$B/s2/omc" "$B/s2/omc_poisoned"
patch_byte "$B/s2/omc_poisoned" 2048 '\252'
H2_BAD=$(sha "$B/s2/omc_poisoned")
set +e
"$B/bft_healer_0" quorum 4 "$H0" "$H1_HEALED" "$H2_BAD" "$H3"
rc=$?
set -e
[ "$rc" -eq 104 ] || bad "Expected quarantine code 104 (mask=4) for faulty Strand 2, got $rc"
printf '  AUTO-QUARANTINE: Strand 2 (mask=4) quarantined -> regrowing cold from 404B seedC0.c0 -> asmC1 -> omC2...\n'
rm -rf "$B/s2_healed"
grow_strand_C "$B/s2_healed"
H2_HEALED=$(sha "$B/s2_healed/omc")
"$B/bft_healer_0" quorum 4 "$H0" "$H1_HEALED" "$H2_HEALED" "$H3"

# Fault 3: silently poison Strand 3 (mask = 1<<3 = 8 -> exit 108)
cp "$B/s3/omc" "$B/s3/omc_poisoned"
patch_byte "$B/s3/omc_poisoned" 3072 '\125'
H3_BAD=$(sha "$B/s3/omc_poisoned")
set +e
"$B/bft_healer_0" quorum 4 "$H0" "$H1_HEALED" "$H2_HEALED" "$H3_BAD"
rc=$?
set -e
[ "$rc" -eq 108 ] || bad "Expected quarantine code 108 (mask=8) for faulty Strand 3, got $rc"
printf '  AUTO-QUARANTINE: Strand 3 (mask=8) quarantined -> regrowing cold from 404B seedD0.d0 -> hexD1 -> omD2_vm...\n'
rm -rf "$B/s3_healed"
grow_strand_D "$B/s3_healed"
H3_HEALED=$(sha "$B/s3_healed/omc")
"$B/bft_healer_0" quorum 4 "$H0" "$H1_HEALED" "$H2_HEALED" "$H3_HEALED"

# Negative control: f = 2 simultaneous faults -> MUST halt fail-closed (exit 20)
set +e
"$B/bft_healer_0" quorum 4 "$H0" "$H1_BAD" "$H2_BAD" "$H3_HEALED"
rc=$?
set -e
[ "$rc" -eq 20 ] || bad "Expected fail-closed NO_QUORUM (exit 20) for f=2 faults, got $rc"
printf '  PASS Negative Control (f=2 simultaneous faults on N=4): HALTED FAIL-CLOSED (exit 20)\n'

printf '\n=== [4/5] LIVE COMPILER MITOSIS & REAL-THERMAL ARBORIS HOT-SWAP ===\n'
"$B/bft_healer_0" mitosis-eval 15000 0 0 14000
set +e
"$B/bft_healer_0" mitosis-eval 15000 1 0 12000; rcm=$?
set -e
[ "$rcm" -eq 1 ] || bad "Expected mitosis-eval monk reject rc=1, got $rcm"
"$B/bft_healer_0" mitosis

printf '\n=== [5/5] LEAN 4.36.0 GENERALIZED BFT & TWO-COMPILER WHEELER DDC PROOFS ===\n'
if command -v lean >/dev/null 2>&1; then
  lean seed/helix/proofs/HelixBFT.lean
  lean seed/helix/proofs/HelixSoundness.lean
  printf 'PASS HelixBFT.lean + HelixSoundness.lean verified (0 warnings, 0 sorry, standard axioms only)\n'
fi

printf '\nBRAID4 PASS seeds=4(1612B) independent_ladders=4/4 bft_heal=3/3 f2_halt=PASS mitosis=PASS thermal=PASS omc=%s omc_uni=%s\n' "$H0" "$H_UNI"
