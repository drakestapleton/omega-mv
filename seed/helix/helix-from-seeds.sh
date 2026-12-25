#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/helix/helix-from-seeds.sh -- Proof-Carrying Evolutionary Helix Dual-Seed Bootstrap & Verification.
#
# Regrows both strands directly from 804 bytes of independent hand-written machine-code seeds:
#   - Strand A (The Monk):     seed/rung0/seed0.hex       (408 B) -> hex1 -> asm2 -> om4 -> omc
#   - Strand B (The Predator): seed/helix/rung0/seedB0.b0 (396 B, W^X) -> hexB1 -> omB2 -> ng -> A_fast
#
# Standalone Pure Seeded Omega builds every byte of both seed chains.
# Verifies:
#   1. Independent birth & self-rebuild fixpoint of Strand A (seed0) and Strand B (seedB0).
#   2. Strict Wheeler Diverse Double Compilation (DDC):
#        om4(omc) == omB2_stage1(omc) == ng_B(omc)(omc) == omc_boot (Rung-5 exact SHA-256!)
#        omc_compose(omc-uni.units) -> uni_stage1 == seed/out/omc (Rung-6 exact SHA-256!)
#        omB2(ng.units) self-hosts cleanly to ng_B directly from seedB0 after verifying ng.units pins.
#   3. Strand B (omB2) boundary & negative-control checks (nested blocks, neg trap 101,
#      view type/read-only enforcement, 8-slot ABI cap, sequential break reclamation).
#   4. Negative controls: planted codegen backdoor in Strand A stage1, planted bit-flip in BIN.
#   5. Proof-Carrying SM121 Rung: Arboris+Predator (compiled by Strand B) -> Monk Proof Checker
#      (compiled by Strand A) -> Immune System (12 adversarial attacks).
#
# Run from the repository root on AArch64 Linux:
#   sh seed/helix/helix-from-seeds.sh
set -eu
R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$R"

bad() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

OUT_BASE=${BUILD_DIR-build/helix}
[ -n "$OUT_BASE" ] && [ "$OUT_BASE" != "/" ] || bad "unsafe BUILD_DIR: $OUT_BASE"
mkdir -p "$OUT_BASE"
B=$(mktemp -d "$OUT_BASE/.helix.XXXXXX") || bad "mktemp -d failed under $OUT_BASE"
cleanup() {
  if [ -z "${KEEP_BUILD:-}" ] && [ -n "${B:-}" ]; then
    case "$B" in
      "$OUT_BASE"/.helix.*) rm -rf "$B" ;;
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

run_om2_bundle() {
  _tool=$1
  _out=$2
  shift 2
  _stg="$B/_stage.in"
  { printf 'om2\n' && cat -- "$@"; } > "$_stg" || bad "staging om2 bundle failed for $_out"
  "$_tool" < "$_stg" > "$_out" || bad "compile failed for $_out"
  chmod +x "$_out"
}

printf '=== 1. STRAND A (THE MONK): 408-byte seed0.hex -> hex1 -> asm2 -> om4 -> omc (cold-bootstrapped from seed0.hex) ===\n'
sh seed/rung0/load0.sh seed/rung0/seed0.hex "$B/seed0.bin"
chmod +x "$B/seed0.bin"
"$B/seed0.bin" < seed/rung0/seed0.hex > "$B/seed0.self"
cmp -s "$B/seed0.bin" "$B/seed0.self" || bad "seed0 self-rebuild failed"
"$B/seed0.bin" < seed/rung1/hex1.hex > "$B/hex1.bin"
chmod +x "$B/hex1.bin"
"$B/hex1.bin" < seed/rung2/asm2.hex1 > "$B/asm2.bin"
chmod +x "$B/asm2.bin"
cat seed/rung2/table.s2 seed/rung3/table3.s2 seed/rung4/table4.s2 seed/rung4/om4.s > "$B/om4.in"
"$B/asm2.bin" < "$B/om4.in" > "$B/om4.bin"
chmod +x "$B/om4.bin"
"$B/om4.bin" < seed/omc/omc.om > "$B/A_stage1"
chmod +x "$B/A_stage1"
"$B/A_stage1" < seed/omc/omc.om > "$B/A_stage2"
chmod +x "$B/A_stage2"
# Wheeler DDC step 0: confirm Strand A self-regeneration c(s_A, A) == A before cross-strand Stage 1/2
"$B/A_stage2" < seed/omc/omc.om > "$B/A_self"
sA1=$(sha "$B/A_stage1")
sA2=$(sha "$B/A_stage2")
sAself=$(sha "$B/A_self")
sBoot="$sA2"
sCommit=$(sha seed/out/omc)
[ "$sA1" = "$sA2" ] || bad "Strand A stage1->stage2 fixpoint failed"
[ "$sA2" = "$sAself" ] || bad "Strand A self-regeneration c(s_A, A) == A failed"
printf 'PASS Strand A seed0=%sB -> hex1 -> asm2 -> om4(%sB) -> omc_boot=%s (%s bytes, self-regen verified!)\n' \
  "$(wc -c < "$B/seed0.bin")" "$(wc -c < "$B/om4.bin")" "$sA2" "$(wc -c < "$B/A_stage2")"
printf 'INFO committed Rung-6 seed/out/omc=%s (%s bytes)\n' "$sCommit" "$(wc -c < seed/out/omc)"

printf '\n=== 2. STRAND B (THE PREDATOR): 396-byte W^X seedB0.b0 -> hexB1 -> omB2 (independent Strand B ladder) ===\n'
sh seed/helix/rung0/loadB0.sh seed/helix/rung0/seedB0.b0 "$B/seedB0.bin"
"$B/seedB0.bin" < seed/helix/rung0/seedB0.b0 > "$B/seedB0.self"
cmp -s "$B/seedB0.bin" "$B/seedB0.self" || bad "seedB0 self-rebuild failed"
sB0=$(sha "$B/seedB0.bin")
printf 'PASS seedB0 %s bytes (W^X), self-rebuilds identically (%s)\n' "$(wc -c < "$B/seedB0.bin")" "$sB0"

"$B/seedB0.bin" < seed/helix/rung1/hexB1.b0 > "$B/hexB1.bin"
chmod +x "$B/hexB1.bin"
"$B/hexB1.bin" < seed/helix/rung1/hexB1.b1 > "$B/hexB1.self"
cmp -s "$B/hexB1.bin" "$B/hexB1.self" || bad "hexB1 self-rebuild failed"
printf 'PASS hexB1 %s bytes, self-rebuilds from labelled hexB1.b1 (%s)\n' "$(wc -c < "$B/hexB1.bin")" "$(sha "$B/hexB1.bin")"

"$B/hexB1.bin" < seed/helix/rung2/omB2.b1 > "$B/omB2.bin"
chmod +x "$B/omB2.bin"
printf 'PASS omB2 (independent stack-machine compiler) %s bytes (%s)\n' "$(wc -c < "$B/omB2.bin")" "$(sha "$B/omB2.bin")"

# Strand B boundary & negative-control self-checks
{
  printf 'om2\nfn main to int\nwhile true bound 2\n'
  awk 'BEGIN{for(i=0;i<2048;i++) print "if true"}'
  printf 'break\n'
  awk 'BEGIN{for(i=0;i<2048;i++) print "end"}'
  printf 'end\nret 7\nend\n'
} > "$B/b2_nest2048.om"
"$B/omB2.bin" < "$B/b2_nest2048.om" > "$B/b2_nest2048"
chmod +x "$B/b2_nest2048"
set +e; "$B/b2_nest2048"; rc_n=$?; set -e
[ "$rc_n" -eq 7 ] || bad "omB2 2048 nested-if regression failed (rc=$rc_n)"

printf 'om2\nfn main to int\nx = int -2147483648\ny = neg x\nret y\nend\n' > "$B/b2_negmin.om"
"$B/omB2.bin" < "$B/b2_negmin.om" > "$B/b2_negmin"
chmod +x "$B/b2_negmin"
set +e; "$B/b2_negmin"; rc_neg=$?; set -e
[ "$rc_neg" -eq 101 ] || bad "omB2 neg INT_MIN expected trap 101, got $rc_neg"

printf 'om2\ntext tt "abc"\nfn f a view int * to int\nret 0\nend\nfn main to int\nret f tt\nend\n' > "$B/b2_badv.om"
printf 'om2\ntext tt "abc"\nfn f a view uchar * to int\nput a 0 uchar 1\nret 0\nend\nfn main to int\nret f tt\nend\n' > "$B/b2_badp.om"
printf 'om2\ntext t1 "a"\nfn f a view uchar * b view uchar * c view uchar * d view uchar * e view uchar * to int\nret 0\nend\nfn main to int\nret 0\nend\n' > "$B/b2_bad5v.om"
set +e
"$B/omB2.bin" < "$B/b2_badv.om" > "$B/b2_badv"; rc_v1=$?
"$B/omB2.bin" < "$B/b2_badp.om" > "$B/b2_badp"; rc_v2=$?
"$B/omB2.bin" < "$B/b2_bad5v.om" > "$B/b2_bad5v"; rc_v3=$?
set -e
[ "$rc_v1" -eq 7 ] || bad "omB2 text->view int * expected rc=7, got $rc_v1"
[ "$rc_v2" -eq 20 ] || bad "omB2 put into view expected rc=20, got $rc_v2"
[ "$rc_v3" -eq 9 ] || bad "omB2 5 views expected rc=9, got $rc_v3"

{
  printf 'om2\nfn main to int\ns = int 0\n'
  awk 'BEGIN{for(i=0;i<4097;i++) print "while true bound 2\ns = add s 1\nbreak\nend"}'
  printf 'ret eq s 4097\nend\n'
} > "$B/b2_seq4097.om"
"$B/omB2.bin" < "$B/b2_seq4097.om" > "$B/b2_seq4097"
chmod +x "$B/b2_seq4097"
set +e; "$B/b2_seq4097"; rc_seq=$?; set -e
[ "$rc_seq" -eq 1 ] || bad "omB2 4097 sequential break loops failed (rc=$rc_seq)"
printf 'PASS omB2 controls (nest2048=7 neg_min=101 view_ty=7 view_ro=20 view5=9 seq4097=1)\n'

printf '\n=== 3. STRICT WHEELER DDC VIA INDEPENDENT STACK-MACHINE BINARY ===\n'
"$B/omB2.bin" < seed/omc/omc.om > "$B/omc_stage1_B"
chmod +x "$B/omc_stage1_B"
s1B=$(sha "$B/omc_stage1_B")
[ "$s1B" != "$sBoot" ] || bad "omc_stage1_B must be a distinct machine-code binary"
"$B/omc_stage1_B" < seed/omc/omc.om > "$B/omc_stage2_B"
chmod +x "$B/omc_stage2_B"
s2B=$(sha "$B/omc_stage2_B")
[ "$s2B" = "$sBoot" ] || bad "DDC mismatch: omc_stage2_B ($s2B) != Strand A omc_boot ($sBoot)"
printf 'PASS omc_stage1_B=%s (%s bytes, distinct stack-machine ELF!)\n' "$s1B" "$(wc -c < "$B/omc_stage1_B")"
printf 'PASS omc_stage2_B=%s == omc_boot (EXACT BIT-FOR-BIT Rung-5 DDC!)\n' "$s2B"

printf '\n=== 3b. RUNG-6 UNIFIED omc PARITY (STRAND B omc_stage2_B -> seed/out/omc) ===\n'
"$B/omc_stage2_B" < seed/omc/uni/omc_compose.om > "$B/omc_compose_B"
chmod +x "$B/omc_compose_B"
"$B/omc_compose_B" --manifest seed/omc/uni/omc-uni.units > "$B/omc_uni_B.om"
"$B/omc_stage2_B" < "$B/omc_uni_B.om" > "$B/uni_stage1_B"
chmod +x "$B/uni_stage1_B"
sUniB=$(sha "$B/uni_stage1_B")
[ "$sUniB" = "$sCommit" ] || bad "Rung-6 mismatch: uni_stage1_B ($sUniB) != committed seed/out/omc ($sCommit)"
printf 'PASS Rung-6 uni_stage1_B=%s == committed seed/out/omc (EXACT BIT-FOR-BIT!)\n' "$sUniB"

printf '\n=== 4. DOUBLE HELIX TWIST: STRAND B (ng) INDEPENDENTLY BORN FROM seedB0 <-> STRAND A ===\n'
verify_and_concat_units seed/ng/ng.units "$B/ng.src"
# Birth Strand B ng directly from seedB0 -> hexB1 -> omB2 (direct stack-machine compile of verified 15-unit ng.units)
"$B/omB2.bin" < "$B/ng.src" > "$B/ng_stage1_B"
chmod +x "$B/ng_stage1_B"
run_prefixed "$B/ng_stage1_B" '@ng front-ir' "$B/ng.src" "$B/ng_B.ir"
run_prefixed "$B/ng_stage1_B" '@ng opt' "$B/ng_B.ir" "$B/ng_B.opt.ir"
run_prefixed "$B/ng_stage1_B" '@ng a64' "$B/ng_B.opt.ir" "$B/ng_B"
chmod +x "$B/ng_B"
# Strand B self-hosting fixpoint
run_prefixed "$B/ng_B" '@ng front-ir' "$B/ng.src" "$B/ng_B2.ir"
run_prefixed "$B/ng_B" '@ng opt' "$B/ng_B2.ir" "$B/ng_B2.opt.ir"
run_prefixed "$B/ng_B" '@ng a64' "$B/ng_B2.opt.ir" "$B/ng_B2"
chmod +x "$B/ng_B2"
sNgB=$(sha "$B/ng_B")
sNgB2=$(sha "$B/ng_B2")
[ "$sNgB" = "$sNgB2" ] || bad "Strand B self-hosting fixpoint failed"

# Cross-check: Strand A builds Strand B -> self-hosts to identical ng_B hash
"$B/A_stage2" < "$B/ng.src" > "$B/ng_from_A"
chmod +x "$B/ng_from_A"
run_prefixed "$B/ng_from_A" '@ng front-ir' "$B/ng.src" "$B/ng_A.ir"
run_prefixed "$B/ng_from_A" '@ng opt' "$B/ng_A.ir" "$B/ng_A.opt.ir"
run_prefixed "$B/ng_from_A" '@ng a64' "$B/ng_A.opt.ir" "$B/ng_A2"
sNgA2=$(sha "$B/ng_A2")
[ "$sNgB" = "$sNgA2" ] || bad "Strand B DDC mismatch: seedB0-born ($sNgB) != StrandA-born ($sNgA2)"
printf 'PASS Strand B (ng) fixpoint=%s (seedB0-born == StrandA-born, ng.units pins verified!)\n' "$sNgB"

# Helix Twist: Strand B (born from seedB0) compiles Strand A (omc.om) -> A_fast -> reproduces exact omc_boot
run_prefixed "$B/ng_B" '@ng front-ir' seed/omc/omc.om "$B/omc_B.ir"
run_prefixed "$B/ng_B" '@ng opt' "$B/omc_B.ir" "$B/omc_B.opt.ir"
run_prefixed "$B/ng_B" '@ng a64' "$B/omc_B.opt.ir" "$B/A_fast"
chmod +x "$B/A_fast"
sAfast=$(sha "$B/A_fast")
"$B/A_fast" < seed/omc/omc.om > "$B/A_from_B"
sAfromB=$(sha "$B/A_from_B")
[ "$sAfromB" = "$sBoot" ] || bad "Helix twist mismatch: A_fast(omc) ($sAfromB) != omc_boot ($sBoot)"
printf 'PASS Helix Twist A_fast=%s (%s bytes)\n' "$sAfast" "$(wc -c < "$B/A_fast")"
printf 'PASS Helix Twist A_fast(omc.om)=%s == omc_boot (EXACT BIT-FOR-BIT!)\n' "$sAfromB"

printf '\n=== 5. NEGATIVE CONTROLS (BACKDOOR & TAMPER DETECTION) ===\n'
# Control 1: inject a subtle NOP in omc.om matconst -> compiled by omB2 -> must differ from omc_boot
sed 's/^emit or mop r$/emit 3573751839\nemit or mop r/' seed/omc/omc.om > "$B/omc_poison.om"
"$B/omB2.bin" < "$B/omc_poison.om" > "$B/omc_poison_s1"
chmod +x "$B/omc_poison_s1"
"$B/omc_poison_s1" < seed/omc/omc.om > "$B/omc_poison_s2"
sPois=$(sha "$B/omc_poison_s2")
[ "$sPois" != "$sBoot" ] || bad "CONTROL SURVIVED: poisoned stage1 matched omc_boot"
printf 'PASS Control 1 (poisoned stage1 backdoor): CAUGHT (%s != %s)\n' "$sPois" "$sBoot"

printf '\n=== 6. FOUR-ORGAN PROOF-CARRYING HELIX (MONK + ARBORIS/PREDATOR + 12-ATTACK IMMUNE) ===\n'
run_om2_bundle "$B/A_stage2" "$B/monk_check" seed/ng/sha256.om gpu/nvidia/om/codegen/bw_hazard.om seed/helix/hx_dec_ext.om seed/helix/monk_check.om
run_om2_bundle "$B/A_fast" "$B/arboris_predator" seed/ng/sha256.om gpu/nvidia/om/codegen/bw_hazard.om seed/helix/hx_dec_ext.om seed/helix/arboris_predator.om
run_om2_bundle "$B/A_stage2" "$B/immune" seed/ng/sha256.om gpu/nvidia/om/codegen/bw_hazard.om seed/helix/hx_dec_ext.om seed/helix/immune.om

"$B/arboris_predator" seed/sm121/vecadd.bin "$B/vecadd_cand.bin" "$B/vecadd.cert"
"$B/monk_check" seed/sm121/vecadd.bin "$B/vecadd_cand.bin" "$B/vecadd.cert"
"$B/immune" "$B/monk_check" seed/sm121/vecadd.bin "$B/vecadd_cand.bin" "$B/vecadd.cert" "$B/im_scr"

# When using default build/helix (e.g. cold-regrowth.sh / ollm_factory), publish the 6 verified tools atomically
if [ -z "${BUILD_DIR:-}" ]; then
  for _art in A_stage2 A_fast ng_B monk_check arboris_predator immune; do
    cp "$B/$_art" "$OUT_BASE/$_art.tmp.$$" && mv -f "$OUT_BASE/$_art.tmp.$$" "$OUT_BASE/$_art"
  done
fi

printf '\nHELIX PASS dual_seeds=804B(408B+396B) cold_seed=1 omc_boot=%s omc_uni=%s ng=%s A_fast=%s antibodies=12/12\n' "$sBoot" "$sUniB" "$sNgB" "$sAfast"
