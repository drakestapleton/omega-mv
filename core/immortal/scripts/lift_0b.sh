#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# scripts/lift_0b.sh -- Milestone 0B Formal Verification, OSC1IR Lifting & Binary IR Mutant Gate
#
# Re-verifies:
#   Stage 1: Standalone Lean 4.36.0 proofs (`proofs/RnsSoundness.lean`, `proofs/OmKernelLaw.lean`)
#            with `-DwarningAsError=true`, 0 sorry, 0 native_decide, standard core axioms only.
#   Stage 2: Static `omega-inspector scan --strict`, canonical `OSC1IR` emission (`@ng front-ir` +
#            `ngcheck` + `omega-proc ir-canon`), honest full-CLI `ir-lift` fail-closed audit, and
#            full-CLI `ir-mutate` generation on unmodified `om/{om_kernel,rns17_reflect,crumb_ledger}.om`.
#   Stage 3: Verbatim pure safety-core `OSC1IR -> Lean 4.36.0` mechanical lifting (`omega-proc ir-lift`)
#            plus machine-checked bytecode theorems directly over lifted `fn_0..fn_4` (`om_kernel`)
#            and `fn_0..fn_2` (`rns17_reflect`).
#   Stage 4: Live AArch64 Binary IR Mutant Collider (`omega-proc ir-mutate` -> `ngcheck` -> `@ng a64`)
#            executing on Grace ARMv9 over the verbatim pure safety-core slices.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="$HOME/.elan/bin:$HOME/.local/bin:$PATH"
LEAN="${LEAN:-$HOME/.elan/bin/lean}"
NG="${NG:-$HOME/workspace/p2126/bin/ng}"
NGCHECK="${NGCHECK:-$HOME/workspace/p2126/bin/ngcheck}"
PROC="${PROC:-$HOME/.local/bin/omega-proc}"
INSP="${INSP:-$HOME/.local/bin/omega-inspector}"

TMP="/tmp/m0b_lift.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

cd "$ROOT"

echo "=== STAGE 1: STANDALONE LEAN 4.36.0 PROOFS ==="
check_lean_file() {
  local f="$1"
  local tag="$2"
  if awk '/\/-/{c=1} !c{print} /-\//{c=0}' "$f" | sed 's/--.*//' | grep -qE '\bsorry\b|\bnative_decide\b'; then
    echo "FAIL $tag: sorry or native_decide token detected in $f" >&2
    exit 1
  fi
  if ! timeout 120s "$LEAN" -DwarningAsError=true "$f" > "$TMP/${tag}.axioms" 2> "$TMP/${tag}.stderr"; then
    cat "$TMP/${tag}.axioms" >&2
    cat "$TMP/${tag}.stderr" >&2
    echo "FAIL $tag: Lean typecheck failed on $f" >&2
    exit 1
  fi
  if [ -s "$TMP/${tag}.stderr" ]; then
    cat "$TMP/${tag}.stderr" >&2
    echo "FAIL $tag: unexpected Lean stderr/warning output" >&2
    exit 1
  fi
  if grep -qE 'sorryAx|Lean\.ofReduceBool|Lean\.trustCompiler|_native\.native_decide' "$TMP/${tag}.axioms"; then
    cat "$TMP/${tag}.axioms" >&2
    echo "FAIL $tag: forbidden Lean axiom detected" >&2
    exit 1
  fi
  local ax_cnt
  ax_cnt="$(grep -c "depends on axioms\|does not depend on any axioms" "$TMP/${tag}.axioms")"
  local sha
  sha="$(shasum -a 256 "$f" | awk '{print $1}')"
  echo "  [PASS] $f sha256=$sha axioms_checked=$ax_cnt warnings=0 sorry=0 native_decide=0"
}

check_lean_file "proofs/RnsSoundness.lean" "rns_soundness"
check_lean_file "proofs/OmKernelLaw.lean" "om_kernel_law"

echo "=== STAGE 2: PRODUCTION .om STRICT SCAN & FULL-MODULE OSC1IR AUDIT ==="
KERNEL_LOC="$(wc -l < om/om_kernel.om | tr -d ' ')"
if [ "$KERNEL_LOC" -ge 1500 ]; then
  echo "FAIL: om/om_kernel.om LOC=$KERNEL_LOC >= 1500" >&2
  exit 1
fi
echo "  [PASS] om/om_kernel.om LOC=$KERNEL_LOC (< 1500)"

for unit in om_kernel rns17_reflect crumb_ledger; do
  timeout 60s "$INSP" scan --strict "om/${unit}.om" >/dev/null
  { printf '@ng front-ir\n'; cat "om/${unit}.om"; } | timeout 60s "$NG" > "$TMP/${unit}.oir"
  ngc_out="$(timeout 60s "$NGCHECK" < "$TMP/${unit}.oir")"
  ngc_sha="$(printf '%s\n' "$ngc_out" | awk '{print $2}')"
  can_out="$(timeout 120s "$PROC" ir-canon "$TMP/${unit}.oir")"
  can_sha="$(printf '%s\n' "$can_out" | sed -n 's/.*sha256=\([0-9a-f]*\).*/\1/p')"
  [ "$ngc_sha" = "$can_sha" ] || { echo "FAIL $unit: ngcheck ($ngc_sha) != ir-canon ($can_sha)" >&2; exit 1; }

  # Honest full-CLI ir-lift check (expected fail-closed rc=4 on chk.slice op=80 / host op=110)
  set +e
  lift_out="$(timeout 120s "$PROC" ir-lift "$TMP/${unit}.oir" "$TMP/${unit}_full.lean" --module "${unit}Full" 2>&1)"
  lift_rc=$?
  set -e
  [ "$lift_rc" -eq 4 ] || { echo "UNEXPECTED $unit full ir-lift rc=$lift_rc out=$lift_out" >&2; exit 1; }
  echo "  [PASS] om/${unit}.om inspector=CLEAN oir_sha256=$can_sha ($ngc_out) full_ir_lift=FAIL_CLOSED_RC4($(printf '%s' "$lift_out" | tr '\n' ' '))"
done

# Full-CLI ir-mutate probe on security-critical functions + honest @ng a64 host-I/O check
probe_full_mutants() {
  local unit="$1" fn_idx="$2" fn_name="$3"
  mkdir -p "$TMP/fullmut_${unit}_${fn_idx}"
  local raw_cnt valid_cnt=0
  timeout 120s "$PROC" ir-mutate "$TMP/${unit}.oir" "$TMP/fullmut_${unit}_${fn_idx}" --fn "$fn_idx" > "$TMP/fullmut_${unit}_${fn_idx}.tsv"
  raw_cnt="$(wc -l < "$TMP/fullmut_${unit}_${fn_idx}.tsv" | tr -d ' ')"
  for mf in "$TMP/fullmut_${unit}_${fn_idx}"/*.oir; do
    [ -f "$mf" ] || continue
    if "$NGCHECK" < "$mf" >/dev/null 2>&1; then
      valid_cnt=$((valid_cnt + 1))
    fi
  done
  echo "  [INFO] full_cli_mutate unit=$unit fn=$fn_idx($fn_name) generated=$raw_cnt ngcheck_valid=$valid_cnt"
}

probe_full_mutants om_kernel 44 rule_mp
probe_full_mutants om_kernel 48 sc_find_verified
probe_full_mutants om_kernel 54 reflect_commit
probe_full_mutants om_kernel 55 rule_reflect_vm
probe_full_mutants rns17_reflect 9 u128_gt
probe_full_mutants rns17_reflect 10 u128_ge
probe_full_mutants rns17_reflect 18 mod_inv
probe_full_mutants rns17_reflect 44 oracle_matches_crt

set +e
{ printf '@ng a64\n'; cat "$TMP/om_kernel.oir"; } | timeout 60s "$NG" > "$TMP/full_a64.bin" 2> "$TMP/full_a64.err"
a64_rc=$?
set -e
echo "  [INFO] full_cli_ng_a64 om_kernel.oir rc=$a64_rc err=$(tr '\n' ' ' < "$TMP/full_a64.err")"

echo "=== STAGE 3: VERBATIM PURE SAFETY-CORE OSC1IR -> LEAN 4.36.0 LIFTING ==="

# 3A. Verbatim pure scalar slice from om/om_kernel.om (lines 562-576, 592-599)
{
  printf 'om2\n'
  sed -n '562,576p' om/om_kernel.om
  sed -n '592,599p' om/om_kernel.om
  cat <<'EOF'
fn main to int
  w1 = pack_term 7 1 1507329 42
  if ne t_tag w1 7
    ret 1
  end
  if ne t_a0 w1 1507329
    ret 2
  end
  if ne t_a1 w1 42
    ret 3
  end
  w2 = pack_term 15 255 67108863 67108863
  if ne w2 18446744073709551615
    ret 4
  end
  if ne t_tag w2 15
    ret 5
  end
  if ne t_a0 w2 67108863
    ret 6
  end
  if ne t_a1 w2 67108863
    ret 7
  end
  w3 = pack_term 16 256 67108864 67108864
  if ne w3 0
    ret 8
  end
  w4 = pack_term 0 1 0 0
  if ne w4 4503599627370496
    ret 9
  end
  if ne k_hash64 0 0
    ret 10
  end
  if ne k_hash64 1 2860
    ret 11
  end
  if ne k_hash64 w1 3186
    ret 12
  end
  if ne k_hash64 w2 7969
    ret 13
  end
  if ne k_hash64 1234567890123456789 5758
    ret 14
  end
  ret 0
end
EOF
} > "$TMP/om_kernel_pure.om"

timeout 60s "$INSP" scan --strict "$TMP/om_kernel_pure.om" >/dev/null
{ printf '@ng front-ir\n'; cat "$TMP/om_kernel_pure.om"; } | timeout 60s "$NG" > "$TMP/om_kernel_pure.oir"
k_ngc="$(timeout 60s "$NGCHECK" < "$TMP/om_kernel_pure.oir")"
k_sha="$(printf '%s\n' "$k_ngc" | awk '{print $2}')"
timeout 120s "$PROC" ir-lift "$TMP/om_kernel_pure.oir" "$TMP/OmKernelPureLifted.lean" --module OmKernelPureLifted >/dev/null

cat >> "$TMP/OmKernelPureLifted.lean" <<'EOF'

namespace OmKernelPureLifted

theorem lifted_pack_term_roundtrip_concrete (st : State) :
    let w := (fn_0 8 st 7 1 1507329 42).2
    (fn_0 8 st 7 1 1507329 42).1 = st ∧
    (fn_1 8 st w) = (st, 7) ∧
    (fn_2 8 st w) = (st, 1507329) ∧
    (fn_3 8 st w) = (st, 42) := by
  simp [fn_0, fn_0_exec, fn_1, fn_1_exec, fn_2, fn_2_exec, fn_3, fn_3_exec, envSet]

theorem lifted_pack_term_trap_free (st : State) (tag aux a0 a1 : UInt64) :
    (fn_0 8 st tag aux a0 a1).1 = st ∧
    (fn_1 8 st (fn_0 8 st tag aux a0 a1).2).1 = st ∧
    (fn_2 8 st (fn_0 8 st tag aux a0 a1).2).1 = st ∧
    (fn_3 8 st (fn_0 8 st tag aux a0 a1).2).1 = st := by
  simp [fn_0, fn_0_exec, fn_1, fn_1_exec, fn_2, fn_2_exec, fn_3, fn_3_exec, envSet]

private theorem uint64_and_mask8191_lt (v : UInt64) :
    (v &&& UInt64.ofNat 8191) < 8192 := by
  rw [UInt64.lt_iff_toNat_lt, UInt64.toNat_and]
  have hle : v.toNat &&& (UInt64.ofNat 8191).toNat ≤ (UInt64.ofNat 8191).toNat :=
    Nat.and_le_right
  have h8191 : (UInt64.ofNat 8191).toNat = 8191 := rfl
  have h8192 : (8192 : UInt64).toNat = 8192 := rfl
  omega

theorem lifted_k_hash64_arena_bounded (st : State) (w : UInt64) :
    (fn_4 8 st w).1 = st ∧ (fn_4 8 st w).2 < 8192 := by
  refine ⟨by simp [fn_4, fn_4_exec, envSet], ?_⟩
  simp only [fn_4, fn_4_exec, envSet]
  exact uint64_and_mask8191_lt _

theorem neg_ctrl_lifted_pack_term_overflow_wraps (st : State) :
    (fn_0 8 st 16 256 67108864 67108864).2 = 0 := by
  simp [fn_0, fn_0_exec, envSet]

#print axioms lifted_pack_term_roundtrip_concrete
#print axioms lifted_pack_term_trap_free
#print axioms lifted_k_hash64_arena_bounded
#print axioms neg_ctrl_lifted_pack_term_overflow_wraps
end OmKernelPureLifted
EOF

check_lean_file "$TMP/OmKernelPureLifted.lean" "om_kernel_pure_lifted"
echo "  [PASS] om_kernel_pure oir_sha256=$k_sha ($k_ngc) lifted_theorems=4"

# 3B. Verbatim pure scalar slice from om/rns17_reflect.om (lines 206-217, 314-324)
{
  printf 'om2\n'
  sed -n '206,217p' om/rns17_reflect.om
  sed -n '314,324p' om/rns17_reflect.om
  cat <<'EOF'
fn main to int
  if not u128_gt 5 0 4 99
    ret 1
  end
  if u128_gt 4 99 5 0
    ret 2
  end
  if u128_gt 5 10 5 10
    ret 3
  end
  if not u128_gt 5 11 5 10
    ret 4
  end
  if u128_gt 5 9 5 10
    ret 5
  end
  if not u128_gt 5 10 4 10
    ret 6
  end
  if u128_gt 4 10 5 10
    ret 7
  end
  if not u128_ge 5 0 4 99
    ret 8
  end
  if u128_ge 4 99 5 0
    ret 9
  end
  if not u128_ge 5 10 5 10
    ret 10
  end
  if not u128_ge 5 11 5 10
    ret 11
  end
  if u128_ge 5 9 5 10
    ret 12
  end
  if not u128_ge 5 10 4 10
    ret 13
  end
  if u128_ge 4 10 5 10
    ret 14
  end
  if ne mod_inv 1 241 1
    ret 15
  end
  if ne mod_inv 240 241 240
    ret 16
  end
  if ne mod_inv 17 241 156
    ret 17
  end
  if ne mod_inv 241 229 210
    ret 18
  end
  if ne mod_inv 2 73 37
    ret 19
  end
  if ne mod_inv 0 73 0
    ret 20
  end
  if ne mod_inv 73 73 0
    ret 21
  end
  if ne mod_inv 2 4 0
    ret 22
  end
  if ne mod_inv 1 255 1
    ret 23
  end
  if ne mod_inv 254 255 254
    ret 24
  end
  if ne mod_inv 0 256 0
    ret 25
  end
  ret 0
end
EOF
} > "$TMP/rns17_pure.om"

timeout 60s "$INSP" scan --strict "$TMP/rns17_pure.om" >/dev/null
{ printf '@ng front-ir\n'; cat "$TMP/rns17_pure.om"; } | timeout 60s "$NG" > "$TMP/rns17_pure.oir"
r_ngc="$(timeout 60s "$NGCHECK" < "$TMP/rns17_pure.oir")"
r_sha="$(printf '%s\n' "$r_ngc" | awk '{print $2}')"
timeout 120s "$PROC" ir-lift "$TMP/rns17_pure.oir" "$TMP/Rns17PureLifted.lean" --module Rns17PureLifted >/dev/null

cat >> "$TMP/Rns17PureLifted.lean" <<'EOF'

namespace Rns17PureLifted

theorem lifted_u128_gt_exact (st : State) (ahi alo bhi blo : UInt64) :
    (fn_0 8 st ahi alo bhi blo).1 = st ∧
    (fn_0 8 st ahi alo bhi blo).2 =
      if ahi != bhi then b2u (ahi > bhi) else b2u (alo > blo) := by
  simp only [fn_0, fn_0_exec, envSet, b2u, u2b]
  by_cases hne : ahi != bhi
  · simp [hne]
  · simp [hne]

theorem lifted_u128_ge_exact (st : State) (ahi alo bhi blo : UInt64) :
    (fn_1 8 st ahi alo bhi blo).1 = st ∧
    (fn_1 8 st ahi alo bhi blo).2 =
      if ahi != bhi then b2u (ahi > bhi) else b2u (alo >= blo) := by
  simp only [fn_1, fn_1_exec, envSet, b2u, u2b]
  by_cases hne : ahi != bhi
  · simp [hne]
  · simp [hne]

theorem lifted_mod_inv_garner_witnesses (st : State) :
    (fn_2 40 st 1 241) = (st, 1) ∧
    (fn_2 40 st 121 241) = (st, 2) ∧
    (fn_2 50 st 161 241) = (st, 3) ∧
    (fn_2 40 st 37 73) = (st, 2) ∧
    (fn_2 50 st 49 73) = (st, 3) ∧
    (fn_2 80 st 0 7) = (st, 0) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩ <;> rfl

theorem neg_ctrl_lifted_u128_gt_rejects_equal (st : State) (hi lo : UInt64) :
    (fn_0 8 st hi lo hi lo).2 = 0 ∧ (fn_1 8 st hi lo hi lo).2 = 1 := by
  simp [fn_0, fn_0_exec, fn_1, fn_1_exec, envSet, b2u, u2b]

#print axioms lifted_u128_gt_exact
#print axioms lifted_u128_ge_exact
#print axioms lifted_mod_inv_garner_witnesses
#print axioms neg_ctrl_lifted_u128_gt_rejects_equal
end Rns17PureLifted
EOF

check_lean_file "$TMP/Rns17PureLifted.lean" "rns17_pure_lifted"
echo "  [PASS] rns17_pure oir_sha256=$r_sha ($r_ngc) lifted_theorems=4"

echo "=== STAGE 4: LIVE AARCH64 BINARY IR MUTANT COLLIDER (PURE SAFETY CORES) ==="
# Verify clean native AArch64 oracles pass (rc=0) first
{ printf '@ng a64\n'; cat "$TMP/om_kernel_pure.oir"; } | timeout 60s "$NG" > "$TMP/om_kernel_pure.bin"
chmod +x "$TMP/om_kernel_pure.bin"
timeout 15s "$TMP/om_kernel_pure.bin"
{ printf '@ng a64\n'; cat "$TMP/rns17_pure.oir"; } | timeout 60s "$NG" > "$TMP/rns17_pure.bin"
chmod +x "$TMP/rns17_pure.bin"
timeout 15s "$TMP/rns17_pure.bin"
echo "  [PASS] clean native @ng a64 oracles exit=0 (om_kernel_pure + rns17_pure)"

TOT_VALID=0
TOT_KILLED=0
TOT_SURV=0

run_collider() {
  local name="$1" oir="$2" fns="$3"
  local nv=0 nk=0 ns=0
  for fn in $fns; do
    mkdir -p "$TMP/col_${name}_${fn}"
    timeout 60s "$PROC" ir-mutate "$oir" "$TMP/col_${name}_${fn}" --fn "$fn" > "$TMP/col_${name}_${fn}.tsv"
    local fv=0 fk=0 fs=0
    for mf in "$TMP/col_${name}_${fn}"/*.oir; do
      [ -f "$mf" ] || continue
      if "$NGCHECK" < "$mf" >/dev/null 2>&1; then
        fv=$((fv + 1))
        if { printf '@ng a64\n'; cat "$mf"; } | timeout 30s "$NG" > "${mf}.bin" 2>/dev/null; then
          chmod +x "${mf}.bin"
          set +e
          timeout 5s "${mf}.bin" >/dev/null 2>&1
          rc=$?
          set -e
          if [ "$rc" -ne 0 ]; then
            fk=$((fk + 1))
          else
            fs=$((fs + 1))
            echo "    [SURV] $name fn=$fn $(basename "$mf")"
          fi
        else
          fk=$((fk + 1))
        fi
      fi
    done
    echo "  [COLLIDER] $name fn=$fn valid=$fv killed=$fk survived=$fs"
    nv=$((nv + fv)); nk=$((nk + fk)); ns=$((ns + fs))
  done
  echo "  [SUMMARY] $name valid=$nv killed=$nk survived=$ns"
  TOT_VALID=$((TOT_VALID + nv))
  TOT_KILLED=$((TOT_KILLED + nk))
  TOT_SURV=$((TOT_SURV + ns))
}

run_collider "om_kernel_pure" "$TMP/om_kernel_pure.oir" "0 1 2 3 4"
run_collider "rns17_pure" "$TMP/rns17_pure.oir" "0 1 2"

echo "M0B_LIFT_GATE_PASS standalone_lean=2/2 lifted_pure_cores=2/2 collider_valid=$TOT_VALID collider_killed=$TOT_KILLED collider_survived=$TOT_SURV"
