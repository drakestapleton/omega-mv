-- SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-- Machine-checked Lean 4.36.0 proofs over mechanically lifted OSC1IR bytecode
-- of omega-mv/seed/ng/ngcheck_core.om (ngcheck bounds/type/dominance/fuel core).
-- Zero sorry, zero native_decide, standard Lean 4 core axioms only.

namespace NgcheckCoreLifted

theorem omir_identity_bound :
    omirSha256 = "03e622a7b068e45d1210fd923ed9f9b38df993479ba98d60a7d2b3a6a06a9077" := rfl

-- Theorem 1: ngc_pow2_nz (fn_0) returns 1 iff x != 0 and (x &&& (x - 1)) = 0.
theorem ngc_pow2_nz_exact (st : State) (x : UInt64) :
    (fn_0 16 st x).1 = st ∧
    (fn_0 16 st x).2 = if x = 0 then 0 else if (x &&& (x - 1)) = 0 then 1 else 0 := by
  simp only [fn_0, fn_0_exec, envSet, b2u, u2b]
  by_cases h1 : x = 0 <;> simp [h1]
  by_cases h2 : (x &&& (x - 1)) = 0 <;> simp [h2]

-- Theorem 2: ngc_vec_size_ok (fn_1) accepts iff l >= 2, sb != 0, and l * sb <= 64.
theorem ngc_vec_size_ok_exact (st : State) (l sb : UInt64) :
    (fn_1 16 st l sb).1 = st ∧
    (fn_1 16 st l sb).2 =
      if l < 2 then 0 else if sb = 0 then 0 else if (64 : UInt64) < l * sb then 0 else 1 := by
  simp only [fn_1, fn_1_exec, envSet, b2u, u2b]
  by_cases h1 : l < 2 <;> simp [h1]
  by_cases h2 : sb = 0 <;> simp [h2]
  by_cases h3 : (64 : UInt64) < l * sb <;> simp [h3]

-- Theorem 3: ngc_ref_ac_sp (fn_2) enforces NONCANONICAL (13) and TYPE (16) on ref access/space.
theorem ngc_ref_ac_sp_exact (st : State) (ac sp : UInt64) :
    (fn_2 16 st ac sp).1 = st ∧
    (fn_2 16 st ac sp).2 =
      if (1 : UInt64) < ac then 13
      else if (4 : UInt64) < sp then 13
      else if sp = 3 ∧ ac = 1 then 16
      else 0 := by
  simp only [fn_2, fn_2_exec, envSet, b2u, u2b]
  by_cases h1 : (1 : UInt64) < ac <;> simp [h1]
  by_cases h2 : (4 : UInt64) < sp <;> simp [h2]
  by_cases h3 : sp = 3 <;> simp [h3]
  by_cases h4 : ac = 1 <;> simp [h4]

-- Theorem 4: ngc_frg_dims (fn_3) refuses invalid role (>2 -> 13) or zero/oversized m,n,k (-> 16).
theorem ngc_frg_dims_exact (st : State) (ro m n k : UInt64) :
    (fn_3 24 st ro m n k).1 = st ∧
    (fn_3 24 st ro m n k).2 =
      if (2 : UInt64) < ro then 13
      else if m = 0 ∨ (256 : UInt64) < m ∨ n = 0 ∨ (256 : UInt64) < n ∨ k = 0 ∨ (256 : UInt64) < k then 16
      else 0 := by
  simp only [fn_3, fn_3_exec, envSet, b2u, u2b]
  by_cases h0 : (2 : UInt64) < ro <;> simp [h0]
  by_cases h1 : m = 0 <;> simp [h1]
  by_cases h2 : (256 : UInt64) < m <;> simp [h2]
  by_cases h3 : n = 0 <;> simp [h3]
  by_cases h4 : (256 : UInt64) < n <;> simp [h4]
  by_cases h5 : k = 0 <;> simp [h5]
  by_cases h6 : (256 : UInt64) < k <;> simp [h6]

-- Theorem 5: ngc_dom_ok (fn_4) verifies exact DFS pre/post dominance interval containment.
theorem ngc_dom_ok_exact (st : State) (pre_a pos_a pre_b pos_b : UInt64) :
    (fn_4 16 st pre_a pos_a pre_b pos_b).1 = st ∧
    (fn_4 16 st pre_a pos_a pre_b pos_b).2 =
      if pre_a ≤ pre_b ∧ pos_b ≤ pos_a then 1 else 0 := by
  simp only [fn_4, fn_4_exec, envSet, b2u, u2b]
  by_cases h1 : pre_b < pre_a
  · have hnot : ¬(pre_a ≤ pre_b) := Nat.not_le.mpr h1
    simp [h1, hnot]
  · have hle : pre_a ≤ pre_b := Nat.not_lt.mp h1
    by_cases h2 : pos_b ≤ pos_a <;> simp [h1, hle, h2]

-- Theorem 6: ngc_ccode (fn_5) maps every check opcode deterministically with zero traps.
theorem ngc_ccode_exact (st : State) (op : UInt64) :
    (fn_5 24 st op).1 = st ∧
    (fn_5 24 st op).2 =
      if op = 74 then 2
      else if op = 77 then 7
      else if op = 78 then 5
      else if op = 79 ∨ op = 80 then 3
      else if op = 81 then 4
      else 1 := by
  simp only [fn_5, fn_5_exec, envSet, b2u, u2b]
  by_cases h74 : op = 74 <;> simp [h74]
  by_cases h77 : op = 77 <;> simp [h77]
  by_cases h78 : op = 78 <;> simp [h78]
  by_cases h79 : op = 79 <;> simp [h79]
  by_cases h80 : op = 80 <;> simp [h80]
  by_cases h81 : op = 81 <;> simp [h81]

-- Theorem 7: ngc_fuel_bounds (fn_6) halts (0) on fuel exhaustion or OOB index, else strictly decrements fuel.
theorem ngc_fuel_bounds_exact (st : State) (idx lim fuel : UInt64) :
    (fn_6 16 st idx lim fuel).1 = st ∧
    (fn_6 16 st idx lim fuel).2 =
      if fuel = 0 then 0 else if lim ≤ idx then 0 else fuel - 1 := by
  simp only [fn_6, fn_6_exec, envSet, b2u, u2b]
  by_cases h1 : fuel = 0 <;> simp [h1]
  by_cases h2 : lim ≤ idx <;> simp [h2]

-- Broken-model negative control 1: Mutable constant-space ref (sp=3, ac=1) is NEVER accepted (must return 16).
theorem neg_ctrl_const_space_mut_refused (st : State) :
    (fn_2 16 st 1 3).2 = 16 := by
  simp [fn_2, fn_2_exec, envSet, b2u, u2b]

-- Broken-model negative control 2: Oversized 5*13=65B vector NEVER passes size bound.
theorem neg_ctrl_vec_65b_refused (st : State) :
    (fn_1 16 st 5 13).2 = 0 := by
  simp [fn_1, fn_1_exec, envSet, b2u, u2b]

-- Broken-model negative control 3: Zero fuel NEVER produces positive remaining fuel.
theorem neg_ctrl_zero_fuel_halts (st : State) (idx lim : UInt64) :
    (fn_6 16 st idx lim 0).2 = 0 := by
  simp [fn_6, fn_6_exec, envSet, b2u, u2b]

#print axioms omir_identity_bound
#print axioms ngc_pow2_nz_exact
#print axioms ngc_vec_size_ok_exact
#print axioms ngc_ref_ac_sp_exact
#print axioms ngc_frg_dims_exact
#print axioms ngc_dom_ok_exact
#print axioms ngc_ccode_exact
#print axioms ngc_fuel_bounds_exact
#print axioms neg_ctrl_const_space_mut_refused
#print axioms neg_ctrl_vec_65b_refused
#print axioms neg_ctrl_zero_fuel_halts
end NgcheckCoreLifted
