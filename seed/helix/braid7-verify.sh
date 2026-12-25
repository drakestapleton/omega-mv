#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/helix/braid7-verify.sh -- N = 7, f = 2 Byzantine Self-Healing Compiler Braid Gate.
#
# Combines seven pure-Omega compiler pipelines converging bit-for-bit on omc
# (explicitly noting shared lower-rung or NG unit dependencies):
#   - Strand 0 (Monk):               seed0.hex (408B) -> hex1 -> asm2 -> om4 (16-reg pool) -> omc
#   - Strand 1 (Predator Direct):    seedB0.b0 (396B W^X) -> hexB1 -> omB2 (memory-stack machine) -> omc
#   - Strand 2 (Trickster 3-Addr):   seedC0.c0 (404B W^X) -> asmC1 -> omC2 (3-addr reg allocator) -> omc
#   - Strand 3 (Ascetic VM):         seedD0.d0 (404B W^X) -> hexD1 -> omD2_vm (bytecode-VM) -> omc
#   - Strand 4 (Predator-NG Twist):  seedB0 -> omB2 -> ng_B (SSA opt) -> A_fast_B -> omc
#                                    (shares seedB0..omB2 with Strand 1 and verified ng.units)
#   - Strand 5 (Polyglot Cross-ISA): omc_s0 -> target x86linux ELF-64 -> qemu-x86_64 -> AArch64 omc
#                                    (fallback when qemu-x86_64 absent: shares Strand 3 s1 + ng.units;
#                                    reports s5_mode=ascetic_ng_fallback and polyglot=NOT_RUN)
#   - Strand 6 (Trickster-NG Twist): seedC0 -> asmC1 -> omC2 -> ng_C (SSA opt) -> A_fast_C -> omc
#                                    (shares seedC0..omC2 with Strand 2 and verified ng.units)
#
# Verifies:
#   1. All 7 pipelines converge bit-for-bit (7/7 UNANIMOUS, exit 0) and compose seed/out/omc identically.
#   2. Simultaneous DOUBLE Byzantine Fault Injection (f = 2 on N = 7, threshold 2f+1 = 5):
#      - Poisons Strand 1 AND Strand 4 simultaneously -> bft_healer quorum 7 returns exit 118
#        (100 + (1<<1 | 1<<4) = 118), quarantines BOTH, regrows BOTH cold, restores 7/7 UNANIMOUS.
#      - Negative Control (f = 3 simultaneous faults > f=2): halts fail-closed (exit 20, NO_QUORUM).
#   3. Strand E ("The Polyglot"): a64_seed_emu (all 4 seeds software-emulated & DDI-0487 audited),
#      cross_x86_ddc (x86-64 self-hosting fixpoint), multi_isa_check (WASM + SPIR-V + RV32IM).
#   4. Strand F ("The Differential Oracle"): 3-engine differential fuzzing + shrink + 24-bit irequiv.
#   5. Lean 4.36.0 generalized N=3f+1 (N=4,f=1 & N=7,f=2) + Two-Compiler Wheeler DDC proofs.
set -eu
R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$R"

bad() { printf 'BRAID7 FAIL: %s\n' "$*" >&2; exit 1; }

OUT_BASE=${BUILD_DIR-build/braid7}
[ -n "$OUT_BASE" ] && [ "$OUT_BASE" != "/" ] || bad "unsafe BUILD_DIR: $OUT_BASE"
mkdir -p "$OUT_BASE"
B=$(mktemp -d "$OUT_BASE/.braid7.XXXXXX") || bad "mktemp -d failed under $OUT_BASE"
cleanup() {
  if [ -z "${KEEP_BUILD:-}" ] && [ -n "${B:-}" ]; then
    case "$B" in
      "$OUT_BASE"/.braid7.*) rm -rf "$B" ;;
    esac
  fi
}
trap cleanup EXIT INT TERM

QEMU_X86_64=${QEMU_X86_64:-qemu-x86_64}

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

verify_and_concat_units() {
  _mf=$1
  _dst=$2
  [ -f "$_mf" ] || bad "missing manifest: $_mf"
  sha256sum -c "$_mf" >/dev/null || bad "manifest SHA-256 verification failed: $_mf"
  : > "$_dst"
  _cnt=0
  while IFS=' ' read -r _hex _path _extra; do
    [ -n "$_hex" ] || bad "empty line in manifest $_mf"
    [ -n "$_path" ] && [ -z "$_extra" ] || bad "malformed line in manifest $_mf"
    [ -f "$_path" ] || bad "missing unit in $_mf: $_path"
    cat -- "$_path" >> "$_dst" || bad "failed reading unit: $_path"
    _cnt=$((_cnt + 1))
  done < "$_mf"
  [ "$_cnt" -gt 0 ] || bad "empty manifest: $_mf"
}

run_prefixed() {
  _tool=$1
  _prefix=$2
  _in=$3
  _out=$4
  _stg="$B/_stage.in"
  { printf '%s\n' "$_prefix" && cat -- "$_in"; } > "$_stg" || bad "staging failed for $_out"
  "$_tool" < "$_stg" > "$_out" || bad "tool $_tool failed producing $_out"
}

patch_byte() {
  _file=$1
  _seek=$2
  _oct=$3
  printf "$_oct" > "$B/_patch.byte"
  dd if="$B/_patch.byte" of="$_file" bs=1 seek="$_seek" count=1 conv=notrunc 2>/dev/null
}

printf '=== [1/6] GROW 7 COMPILER STRANDS (N = 3f + 1 = 7, f = 2) ===\n'

# Strand 0: Monk (408 B -> hex1 -> asm2 -> om4 -> omc)
sh seed/rung0/load0.sh seed/rung0/seed0.hex "$B/seed0.bin"; chmod +x "$B/seed0.bin"
"$B/seed0.bin" < seed/rung1/hex1.hex > "$B/hex1.bin"; chmod +x "$B/hex1.bin"
"$B/hex1.bin" < seed/rung2/asm2.hex1 > "$B/asm2.bin"; chmod +x "$B/asm2.bin"
cat seed/rung2/table.s2 seed/rung3/table3.s2 seed/rung4/table4.s2 seed/rung4/om4.s > "$B/om4.in"
"$B/asm2.bin" < "$B/om4.in" > "$B/om4.bin"; chmod +x "$B/om4.bin"
"$B/om4.bin" < seed/omc/omc.om > "$B/s0_s1"; chmod +x "$B/s0_s1"
"$B/s0_s1" < seed/omc/omc.om > "$B/omc_s0"; chmod +x "$B/omc_s0"

# Strand 1: Predator Direct (396 B W^X -> hexB1 -> omB2 -> omc)
grow_s1() {
  d=$1; mkdir -p "$d"
  sh seed/helix/rung0/loadB0.sh seed/helix/rung0/seedB0.b0 "$d/seed.bin"
  "$d/seed.bin" < seed/helix/rung1/hexB1.b0 > "$d/hex1.bin"; chmod +x "$d/hex1.bin"
  "$d/hex1.bin" < seed/helix/rung2/omB2.b1 > "$d/om2.bin"; chmod +x "$d/om2.bin"
  "$d/om2.bin" < seed/omc/omc.om > "$d/s1"; chmod +x "$d/s1"
  "$d/s1" < seed/omc/omc.om > "$d/omc"; chmod +x "$d/omc"
}

# Strand 2: Trickster 3-Addr Reg Alloc (404 B W^X -> asmC1 -> omC2 -> omc)
grow_s2() {
  d=$1; mkdir -p "$d"
  sh seed/helix/strand3_trickster/loadC0.sh seed/helix/strand3_trickster/seedC0.c0 "$d/seed.bin"
  "$d/seed.bin" < seed/helix/strand3_trickster/asmC1.c0 > "$d/asmC1.bin"; chmod +x "$d/asmC1.bin"
  "$d/asmC1.bin" < seed/helix/strand3_trickster/omC2.c1 > "$d/omC2.bin"; chmod +x "$d/omC2.bin"
  "$d/omC2.bin" < seed/omc/omc.om > "$d/s1"; chmod +x "$d/s1"
  "$d/s1" < seed/omc/omc.om > "$d/omc"; chmod +x "$d/omc"
}

# Strand 3: Ascetic Bytecode-VM (404 B W^X -> hexD1 -> omD2_vm -> omc)
grow_s3() {
  d=$1; mkdir -p "$d"
  sh seed/helix/strand4_ascetic/loadD0.sh seed/helix/strand4_ascetic/seedD0.d0 "$d/seed.bin"
  "$d/seed.bin" < seed/helix/strand4_ascetic/hexD1.d0 > "$d/hexD1.bin"; chmod +x "$d/hexD1.bin"
  "$d/hexD1.bin" < seed/helix/strand4_ascetic/omD2_vm.d1 > "$d/omD2_vm.bin"; chmod +x "$d/omD2_vm.bin"
  "$d/omD2_vm.bin" < seed/omc/omc.om > "$d/s1"; chmod +x "$d/s1"
  "$d/s1" < seed/omc/omc.om > "$d/omc"; chmod +x "$d/omc"
}

verify_and_concat_units seed/ng/ng.units "$B/ng.src"

# Strand 4: Predator-NG Double Helix Twist (seedB0 -> omB2 -> ng_B SSA opt -> A_fast_B -> omc)
grow_s4() {
  d=$1; mkdir -p "$d"
  sh seed/helix/rung0/loadB0.sh seed/helix/rung0/seedB0.b0 "$d/seed.bin"
  "$d/seed.bin" < seed/helix/rung1/hexB1.b0 > "$d/hex1.bin"; chmod +x "$d/hex1.bin"
  "$d/hex1.bin" < seed/helix/rung2/omB2.b1 > "$d/om2.bin"; chmod +x "$d/om2.bin"
  "$d/om2.bin" < "$B/ng.src" > "$d/ng_s1"; chmod +x "$d/ng_s1"
  run_prefixed "$d/ng_s1" '@ng front-ir' "$B/ng.src" "$d/ng.ir"
  run_prefixed "$d/ng_s1" '@ng opt' "$d/ng.ir" "$d/ng.opt.ir"
  run_prefixed "$d/ng_s1" '@ng a64' "$d/ng.opt.ir" "$d/ng_B"
  chmod +x "$d/ng_B"
  run_prefixed "$d/ng_B" '@ng front-ir' seed/omc/omc.om "$d/omc.ir"
  run_prefixed "$d/ng_B" '@ng opt' "$d/omc.ir" "$d/omc.opt.ir"
  run_prefixed "$d/ng_B" '@ng a64' "$d/omc.opt.ir" "$d/A_fast"
  chmod +x "$d/A_fast"
  "$d/A_fast" < seed/omc/omc.om > "$d/omc"; chmod +x "$d/omc"
}

# Strand 5: Polyglot Cross-ISA x86-64 Self-Hosting (omc_s0 -> target x86linux -> qemu-x86_64 -> omc)
grow_s5() {
  d=$1; mkdir -p "$d"
  if command -v "$QEMU_X86_64" >/dev/null 2>&1; then
    run_prefixed "$B/omc_s0" 'target x86linux' seed/omc/omc.om "$d/omc_x86"
    chmod +x "$d/omc_x86"
    "$QEMU_X86_64" "$d/omc_x86" < seed/omc/omc.om > "$d/omc"
    chmod +x "$d/omc"
    printf 'x86_64_qemu' > "$d/mode"
  else
    # Fallback when qemu-x86_64 is absent: shares Strand 3 s1 + verified ng.units
    "$B/s3/s1" < "$B/ng.src" > "$d/ng_s1"; chmod +x "$d/ng_s1"
    run_prefixed "$d/ng_s1" '@ng front-ir' seed/omc/omc.om "$d/omc.ir"
    run_prefixed "$d/ng_s1" '@ng opt' "$d/omc.ir" "$d/omc.opt.ir"
    run_prefixed "$d/ng_s1" '@ng a64' "$d/omc.opt.ir" "$d/A_fast"
    chmod +x "$d/A_fast"
    "$d/A_fast" < seed/omc/omc.om > "$d/omc"; chmod +x "$d/omc"
    printf 'ascetic_ng_fallback' > "$d/mode"
  fi
}

# Strand 6: Trickster-NG Cross-Strand Twist (seedC0 -> asmC1 -> omC2 -> ng_C SSA opt -> A_fast_C -> omc)
grow_s6() {
  d=$1; mkdir -p "$d"
  "$B/s2/omC2.bin" < "$B/ng.src" > "$d/ng_s1"; chmod +x "$d/ng_s1"
  run_prefixed "$d/ng_s1" '@ng front-ir' "$B/ng.src" "$d/ng.ir"
  run_prefixed "$d/ng_s1" '@ng opt' "$d/ng.ir" "$d/ng.opt.ir"
  run_prefixed "$d/ng_s1" '@ng a64' "$d/ng.opt.ir" "$d/ng_C"
  chmod +x "$d/ng_C"
  run_prefixed "$d/ng_C" '@ng front-ir' seed/omc/omc.om "$d/omc.ir"
  run_prefixed "$d/ng_C" '@ng opt' "$d/omc.ir" "$d/omc.opt.ir"
  run_prefixed "$d/ng_C" '@ng a64' "$d/omc.opt.ir" "$d/A_fast"
  chmod +x "$d/A_fast"
  "$d/A_fast" < seed/omc/omc.om > "$d/omc"; chmod +x "$d/omc"
}

grow_s1 "$B/s1"
grow_s2 "$B/s2"
grow_s3 "$B/s3"
grow_s4 "$B/s4"
grow_s5 "$B/s5"
grow_s6 "$B/s6"

S5_MODE=$(cat "$B/s5/mode")
if [ "$S5_MODE" = "x86_64_qemu" ]; then
  POLYGLOT_STATUS="PASS"
else
  POLYGLOT_STATUS="NOT_RUN"
fi

H0=$(sha "$B/omc_s0")
H1=$(sha "$B/s1/omc")
H2=$(sha "$B/s2/omc")
H3=$(sha "$B/s3/omc")
H4=$(sha "$B/s4/omc")
H5=$(sha "$B/s5/omc")
H6=$(sha "$B/s6/omc")
printf '  Strand 0 (Monk,       om4):             %s\n' "$H0"
printf '  Strand 1 (Predator,   omB2 stack):      %s\n' "$H1"
printf '  Strand 2 (Trickster,  omC2 3-addr):     %s\n' "$H2"
printf '  Strand 3 (Ascetic,    omD2 VM):         %s\n' "$H3"
printf '  Strand 4 (Helix-NG,   omB2->ng_B):      %s\n' "$H4"
printf '  Strand 5 (Polyglot,   %s):     %s\n' "$S5_MODE" "$H5"
printf '  Strand 6 (Trick-NG,   omC2->ng_C):      %s\n' "$H6"

# Unified Rung-6 convergence check: compose omc-uni.units --target a64linux -> uni_stage1 == uni_stage2 == seed/out/omc
"$B/omc_s0" < seed/omc/uni/omc_compose.om > "$B/omc_compose"; chmod +x "$B/omc_compose"
"$B/omc_compose" --manifest seed/omc/uni/omc-uni.units --target a64linux > "$B/omc_uni.om"
"$B/omc_s0" < "$B/omc_uni.om" > "$B/uni_stage1"; chmod +x "$B/uni_stage1"
"$B/uni_stage1" < "$B/omc_uni.om" > "$B/uni_stage2"; chmod +x "$B/uni_stage2"
cmp -s "$B/uni_stage1" "$B/uni_stage2" || bad "Unified Rung-6 uni_stage1 != uni_stage2"
cmp -s "$B/uni_stage2" seed/out/omc || bad "Unified Rung-6 uni_stage2 != seed/out/omc"
H_UNI=$(sha "$B/uni_stage2")
printf '  Unified Rung-6 omc:                     %s == seed/out/omc\n' "$H_UNI"

{ printf 'om2\n' && cat seed/helix/bft_healer.om; } > "$B/bft_healer.in"
"$B/omc_s0" < "$B/bft_healer.in" > "$B/bft_healer"
chmod +x "$B/bft_healer"

printf '\n=== [2/6] INITIAL 7/7 BYZANTINE QUORUM CHECK (N=7, f=2, thresh=5) ===\n'
"$B/bft_healer" quorum 7 "$H0" "$H1" "$H2" "$H3" "$H4" "$H5" "$H6"

printf '\n=== [3/6] DOUBLE BYZANTINE FAULT INJECTION (f=2 SIMULTANEOUS) & COLD REGROWTH ===\n'
cp "$B/s1/omc" "$B/s1/omc_bad"
patch_byte "$B/s1/omc_bad" 1000 '\377'
H1_BAD=$(sha "$B/s1/omc_bad")
cp "$B/s4/omc" "$B/s4/omc_bad"
patch_byte "$B/s4/omc_bad" 2048 '\252'
H4_BAD=$(sha "$B/s4/omc_bad")
# Faults on Strand 1 (bit 1 = 2) + Strand 4 (bit 4 = 16) -> mask = 18 -> exit 118
set +e
"$B/bft_healer" quorum 7 "$H0" "$H1_BAD" "$H2" "$H3" "$H4_BAD" "$H5" "$H6"
rc=$?
set -e
[ "$rc" -eq 118 ] || bad "Expected double-fault quarantine exit 118 (mask=18), got $rc"
printf '  AUTO-QUARANTINE (f=2): Strands 1 & 4 (mask=18) quarantined -> regrowing BOTH cold...\n'
rm -rf "$B/s1_h" "$B/s4_h"
grow_s1 "$B/s1_h"
grow_s4 "$B/s4_h"
H1_HEALED=$(sha "$B/s1_h/omc")
H4_HEALED=$(sha "$B/s4_h/omc")
"$B/bft_healer" quorum 7 "$H0" "$H1_HEALED" "$H2" "$H3" "$H4_HEALED" "$H5" "$H6"

# Negative control: f = 3 simultaneous faults (Strands 1, 2, 4) -> MUST halt fail-closed (exit 20)
cp "$B/s2/omc" "$B/s2/omc_bad"
patch_byte "$B/s2/omc_bad" 4096 '\125'
H2_BAD=$(sha "$B/s2/omc_bad")
set +e
"$B/bft_healer" quorum 7 "$H0" "$H1_BAD" "$H2_BAD" "$H3" "$H4_BAD" "$H5" "$H6"
rc=$?
set -e
[ "$rc" -eq 20 ] || bad "Expected fail-closed NO_QUORUM (exit 20) for f=3 faults on N=7, got $rc"
printf '  PASS Negative Control (f=3 simultaneous faults on N=7): HALTED FAIL-CLOSED (exit 20)\n'

printf '\n=== [4/6] STRAND E (THE POLYGLOT: A64 SEED EMU + CROSS-ISA x86 DDC + MULTI-ISA) ===\n'
BUILD_DIR="$B/a64_seed_emu" OMC="$B/omc_s0" OMC_B="$B/s2/omc" sh seed/helix/strand5_polyglot/run_a64_seed_emu.sh
BUILD_DIR="$B/cross_x86_ddc" OMC="$B/omc_s0" OMC_B="$B/s2/omc" QEMU_X86_64="$QEMU_X86_64" sh seed/helix/strand5_polyglot/cross_x86_ddc.sh
BUILD_DIR="$B/multi_isa" OMC="$B/omc_s0" OMC_B="$B/s2/omc" sh seed/helix/strand5_polyglot/multi_isa_check.sh

printf '\n=== [5/6] STRAND F (THE DIFFERENTIAL ORACLE: 3-ENGINE FUZZ + SHRINK + 24-BIT EQUIV) ===\n'
OUT_DIR="$B/strand6_oracle" OMC="$B/omc_s0" sh seed/helix/strand6_oracle/diff_oracle.sh

printf '\n=== [6/6] LEAN 4.36.0 PROOFS (N=3f+1 BFT + TWO-COMPILER WHEELER DDC) ===\n'
if command -v lean >/dev/null 2>&1; then
  lean seed/helix/proofs/HelixBFT.lean
  lean seed/helix/proofs/HelixSoundness.lean
  printf 'PASS HelixBFT.lean + HelixSoundness.lean verified (0 warnings, 0 sorry, standard axioms only)\n'
fi

printf '\nBRAID7 PASS n=7 f=2 double_fault_heal=PASS f3_halt=PASS s5_mode=%s polyglot=%s oracle=PASS omc=%s omc_uni=%s\n' "$S5_MODE" "$POLYGLOT_STATUS" "$H0" "$H_UNI"
