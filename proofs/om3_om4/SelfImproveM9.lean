/-
  SelfImproveM9.lean -- Milestone 9 Closed-Loop Self-Improvement Formal Proofs
  Model-to-system link:
    External breaker: /home/drakestapleton/omega-mv/seed/ng/om4/external_breaker.om
    Closed-loop driver: /home/drakestapleton/omega-mv/seed/ng/om4/self_improve_loop.om
    Failure ledger & bench:
      /home/drakestapleton/omega-mv/docs/evidence/om4-m9/M9_FAILURE_LEDGER.tsv
      /home/drakestapleton/omega-mv/docs/evidence/om4-m9/M9_SELF_IMPROVE_BENCH.tsv
  Audit requirements:
    No holes, no compiler-trusted decision procedures, standard core axioms only,
    #print axioms for every theorem, >= 5 broken-model negative controls named neg_ctrl_*.
-/

namespace OmegaOm4.M9

/-! ### 1. External Acceptance Authority Law -/

structure Proposal where
  capId           : Nat
  depIds          : List Nat
  cost            : Nat
  selfClaimAccept : Bool
  breakerPass     : Bool
  proofOk         : Bool
  indivRetained   : Bool
  deriving DecidableEq, Repr

def depsInLib (lib : List Nat) (deps : List Nat) : Bool :=
  deps.all (fun d => decide (d ∈ lib))

-- Acceptance authority lives strictly outside the candidate; selfClaimAccept is never consulted.
def externalAccept (lib : List Nat) (p : Proposal) : Bool :=
  p.breakerPass && p.proofOk && p.indivRetained && depsInLib lib p.depIds

theorem externalAccept_iff (lib : List Nat) (p : Proposal) :
    externalAccept lib p = true ↔
      (p.breakerPass = true ∧ p.proofOk = true ∧ p.indivRetained = true ∧
       depsInLib lib p.depIds = true) := by
  simp only [externalAccept, Bool.and_eq_true, and_assoc]

theorem externalAccept_invariant_to_selfClaim (lib : List Nat) (p : Proposal) (flag : Bool) :
    externalAccept lib { p with selfClaimAccept := flag } = externalAccept lib p := by
  rfl

/-! ### 2. Loop State, Library Monotonicity & Failure-Ledger Preservation -/

structure LoopState where
  admittedLib   : List Nat
  failureLedger : List Nat
  deriving DecidableEq, Repr

def applyAttempt (st : LoopState) (p : Proposal) : LoopState :=
  if externalAccept st.admittedLib p then
    { admittedLib := p.capId :: st.admittedLib, failureLedger := st.failureLedger }
  else
    { admittedLib := st.admittedLib, failureLedger := p.capId :: st.failureLedger }

theorem rejected_attempt_preserves_lib_and_records_failure
    (st : LoopState) (p : Proposal)
    (hrej : externalAccept st.admittedLib p = false) :
    (applyAttempt st p).admittedLib = st.admittedLib ∧
    (applyAttempt st p).failureLedger.length = st.failureLedger.length + 1 ∧
    p.capId ∈ (applyAttempt st p).failureLedger := by
  simp only [applyAttempt, hrej, Bool.false_eq_true, ↓reduceIte, List.length_cons, true_and]
  exact List.mem_cons_self ..

theorem accepted_attempt_admits_cap_and_preserves_ledger
    (st : LoopState) (p : Proposal)
    (hacc : externalAccept st.admittedLib p = true) :
    p.capId ∈ (applyAttempt st p).admittedLib ∧
    (applyAttempt st p).failureLedger = st.failureLedger := by
  simp only [applyAttempt, hacc, ↓reduceIte, and_true]
  exact List.mem_cons_self ..

theorem failure_ledger_monotone_length (st : LoopState) (p : Proposal) :
    (applyAttempt st p).failureLedger.length ≥ st.failureLedger.length := by
  unfold applyAttempt
  split
  · exact Nat.le_refl _
  · simp only [List.length_cons]; omega

theorem admitted_lib_monotone (st : LoopState) (p : Proposal) (id : Nat)
    (hmem : id ∈ st.admittedLib) :
    id ∈ (applyAttempt st p).admittedLib := by
  unfold applyAttempt
  split
  · exact List.mem_cons_of_mem p.capId hmem
  · exact hmem

/-! ### 3. Cycle 1 + Cycle 2 Compositional Improvement Law -/

def listSum : List Nat → Nat
  | [] => 0
  | x :: xs => x + listSum xs

def passScore {α : Type} (dProt : List α) (pred : α → Bool) : Nat :=
  listSum (dProt.map (fun x => if pred x then 1 else 0))

def indivRetained {α : Type} (dProt : List α) (parent cand : α → Bool) : Prop :=
  ∀ x, x ∈ dProt → parent x = true → cand x = true

private theorem indiv_retained_implies_score_ge {α : Type}
    (dProt : List α) (parent cand : α → Bool)
    (hret : indivRetained dProt parent cand) :
    passScore dProt cand ≥ passScore dProt parent := by
  induction dProt with
  | nil => simp [passScore, listSum]
  | cons x xs ih =>
    have hx := hret x (List.mem_cons_self ..)
    have htail := ih (fun y hy => hret y (List.mem_cons_of_mem x hy))
    simp only [passScore, List.map_cons, listSum] at htail ⊢
    cases hp : parent x
    · cases hc : cand x <;> simp <;> omega
    · have hc : cand x = true := hx hp
      simp [hc]; omega

theorem cycle1_cycle2_compositional_improvement {α : Type}
    (st0 : LoopState) (dProt : List α)
    (baseCost1 baseCost2 : Nat)
    (basePass c1Pass c2Pass : α → Bool)
    (c1 c2 : Proposal)
    (hc1_acc : externalAccept st0.admittedLib c1 = true)
    (hc1_cost : c1.cost < baseCost1)
    (hc1_ret : indivRetained dProt basePass c1Pass)
    (hc2_dep : c2.depIds = [c1.capId])
    (hc2_brk : c2.breakerPass = true)
    (hc2_prf : c2.proofOk = true)
    (hc2_ind : c2.indivRetained = true)
    (hc2_cost : c2.cost < baseCost2)
    (hc2_ret : indivRetained dProt c1Pass c2Pass) :
    let st1 := applyAttempt st0 c1
    let st2 := applyAttempt st1 c2
    externalAccept st1.admittedLib c2 = true ∧
    c1.capId ∈ st2.admittedLib ∧
    c2.capId ∈ st2.admittedLib ∧
    c1.cost + c2.cost < baseCost1 + baseCost2 ∧
    indivRetained dProt basePass c2Pass ∧
    passScore dProt c2Pass ≥ passScore dProt basePass := by
  have hc1_in_st1 : c1.capId ∈ (applyAttempt st0 c1).admittedLib :=
    (accepted_attempt_admits_cap_and_preserves_ledger st0 c1 hc1_acc).1
  have hc2_deps_ok : depsInLib (applyAttempt st0 c1).admittedLib c2.depIds = true := by
    simp [depsInLib, hc2_dep, hc1_in_st1]
  have hc2_acc : externalAccept (applyAttempt st0 c1).admittedLib c2 = true := by
    simp [externalAccept, hc2_brk, hc2_prf, hc2_ind, hc2_deps_ok]
  have hc1_in_st2 : c1.capId ∈ (applyAttempt (applyAttempt st0 c1) c2).admittedLib :=
    admitted_lib_monotone (applyAttempt st0 c1) c2 c1.capId hc1_in_st1
  have hc2_in_st2 : c2.capId ∈ (applyAttempt (applyAttempt st0 c1) c2).admittedLib :=
    (accepted_attempt_admits_cap_and_preserves_ledger (applyAttempt st0 c1) c2 hc2_acc).1
  have hret_trans : indivRetained dProt basePass c2Pass :=
    fun x hx hbase => hc2_ret x hx (hc1_ret x hx hbase)
  have hscore : passScore dProt c2Pass ≥ passScore dProt basePass :=
    indiv_retained_implies_score_ge dProt basePass c2Pass hret_trans
  exact ⟨hc2_acc, hc1_in_st2, hc2_in_st2, by omega, hret_trans, hscore⟩

/-! ### 4. Broken-Model Negative Controls (5 Mandatory Controls) -/

-- Negative Control 1: Candidate selfClaimAccept=true is blocked when breakerPass=false
def brokenSelfAcceptGate (lib : List Nat) (p : Proposal) : Bool :=
  p.selfClaimAccept || externalAccept lib p

theorem neg_ctrl_candidate_self_accept_blocked :
    let bad : Proposal := ⟨900, [], 10, true, false, true, true⟩
    externalAccept [] bad = false ∧
    brokenSelfAcceptGate [] bad ≠ externalAccept [] bad := by
  decide

-- Negative Control 2: Cycle-2 candidate with individual regression is rejected & logged
theorem neg_ctrl_cycle2_regression_rejected :
    let st1 : LoopState := ⟨[101], [900]⟩
    let badC2 : Proposal := ⟨102, [101], 5, true, true, true, false⟩
    externalAccept st1.admittedLib badC2 = false ∧
    (applyAttempt st1 badC2).admittedLib = [101] ∧
    (applyAttempt st1 badC2).failureLedger.length = 2 := by
  decide

-- Negative Control 3: Broken loop dropping rejected attempts violates failure-ledger preservation
def brokenApplyDropFailure (st : LoopState) (p : Proposal) : LoopState :=
  if externalAccept st.admittedLib p then
    { admittedLib := p.capId :: st.admittedLib, failureLedger := st.failureLedger }
  else
    st

theorem neg_ctrl_dropped_failure_ledger_detected :
    let st0 : LoopState := ⟨[], []⟩
    let bad : Proposal := ⟨900, [], 10, true, false, false, false⟩
    (applyAttempt st0 bad).failureLedger.length = 1 ∧
    (brokenApplyDropFailure st0 bad).failureLedger.length = 0 ∧
    (brokenApplyDropFailure st0 bad).failureLedger.length ≠
      (applyAttempt st0 bad).failureLedger.length := by
  decide

-- Negative Control 4: Missing Cycle-1 dependency in library blocks Cycle-2 admission
theorem neg_ctrl_missing_cycle1_dep_blocks_cycle2 :
    let c2 : Proposal := ⟨102, [101], 50, false, true, true, true⟩
    depsInLib [] c2.depIds = false ∧
    externalAccept [] c2 = false := by
  decide

-- Negative Control 5: Unproved shortcut (proofOk=false) is blocked by external breaker
theorem neg_ctrl_unproved_shortcut_blocked_by_breaker :
    let unproved : Proposal := ⟨901, [101], 1, true, true, false, true⟩
    externalAccept [101] unproved = false ∧
    (applyAttempt ⟨[101], []⟩ unproved).admittedLib = [101] ∧
    901 ∈ (applyAttempt ⟨[101], []⟩ unproved).failureLedger := by
  decide

#print axioms externalAccept_iff
#print axioms externalAccept_invariant_to_selfClaim
#print axioms rejected_attempt_preserves_lib_and_records_failure
#print axioms accepted_attempt_admits_cap_and_preserves_ledger
#print axioms failure_ledger_monotone_length
#print axioms admitted_lib_monotone
#print axioms cycle1_cycle2_compositional_improvement
#print axioms neg_ctrl_candidate_self_accept_blocked
#print axioms neg_ctrl_cycle2_regression_rejected
#print axioms neg_ctrl_dropped_failure_ledger_detected
#print axioms neg_ctrl_missing_cycle1_dep_blocks_cycle2
#print axioms neg_ctrl_unproved_shortcut_blocked_by_breaker

end OmegaOm4.M9
