/-
  EngineeredIntelM7.lean -- Milestone 7 Engineered Intelligence & Neuralese Formal Proofs
  Model-to-system link:
    Pure OM-2 implementations:
      /home/drakestapleton/omega-mv/seed/ng/om4/cortex_extract.om
      /home/drakestapleton/omega-mv/seed/ng/om4/neuralese_bench.om
    Reference specs:
      /home/drakestapleton/omega-mv/neuralese/README.md
      /home/drakestapleton/workspace/omega-immortal/spec/EVAL_9LEVEL.md (read-only)
  Audit requirements:
    No holes, no compiler-trusted decision procedures, standard core axioms only,
    #print axioms for every theorem, >= 5 broken-model negative controls named neg_ctrl_*.
-/

namespace OmegaOm4.M7

/-! ### 1. Exact Conditional Idempotence for Low-Rank Residual ReLU Mechanisms -/

def intRelu (z : Int) : Int := if z > 0 then z else 0

def sumFin : (n : Nat) → (Fin n → Int) → Int
  | 0, _ => 0
  | n + 1, f => f ⟨0, Nat.zero_lt_succ n⟩ + sumFin n (fun i => f i.succ)

def vecDot {d : Nat} (u v : Fin d → Int) : Int :=
  sumFin d (fun i => u i * v i)

def vecAdd {d : Nat} (x y : Fin d → Int) : Fin d → Int :=
  fun i => x i + y i

def vecScale {d : Nat} (c : Int) (v : Fin d → Int) : Fin d → Int :=
  fun i => c * v i

def sumVec {d : Nat} : (k : Nat) → (Fin k → Fin d → Int) → (Fin d → Int)
  | 0, _ => fun _ => 0
  | k + 1, fs => vecAdd (fs ⟨0, Nat.zero_lt_succ k⟩) (sumVec k (fun j => fs j.succ))

-- Integer-scaled mechanism: T(x) = x + sum_j v_j * (relu(w_j^T x) / r)
def residReluStep {d k : Nat} (r : Int)
    (w v : Fin k → Fin d → Int) (x : Fin d → Int) : Fin d → Int :=
  vecAdd x (sumVec k (fun j => vecScale (Int.ediv (intRelu (vecDot (w j) x)) r) (v j)))

-- Coupling matrix C_ij = w_i^T v_j
def coupling {d k : Nat} (w v : Fin k → Fin d → Int) (i j : Fin k) : Int :=
  vecDot (w i) (v j)

private theorem sumFin_zero (n : Nat) (f : Fin n → Int) (h : ∀ i, f i = 0) :
    sumFin n f = 0 := by
  induction n with
  | zero => rfl
  | succ n ih =>
    simp only [sumFin, h ⟨0, Nat.zero_lt_succ n⟩, ih (fun i => f i.succ) (fun i => h i.succ)]
    omega

private theorem sumFin_add (n : Nat) (f g : Fin n → Int) :
    sumFin n (fun i => f i + g i) = sumFin n f + sumFin n g := by
  induction n with
  | zero => simp [sumFin]
  | succ n ih =>
    simp only [sumFin, ih]
    omega

private theorem sumFin_mul_left (n : Nat) (c : Int) (f : Fin n → Int) :
    sumFin n (fun i => c * f i) = c * sumFin n f := by
  induction n with
  | zero => simp [sumFin]
  | succ n ih =>
    simp only [sumFin, ih, Int.mul_add]

private theorem sumFin_nonpos (n : Nat) (f : Fin n → Int) (h : ∀ i, f i ≤ 0) :
    sumFin n f ≤ 0 := by
  induction n with
  | zero => simp [sumFin]
  | succ n ih =>
    have h0 := h ⟨0, Nat.zero_lt_succ n⟩
    have htail := ih (fun i => f i.succ) (fun i => h i.succ)
    simp only [sumFin]
    omega

private theorem sumFin_le_pick (n : Nat) (f : Fin n → Int) (h : ∀ i, f i ≤ 0) (idx : Fin n) :
    sumFin n f ≤ f idx := by
  induction n with
  | zero => exact Fin.elim0 idx
  | succ n ih =>
    cases idx using Fin.cases with
    | zero =>
      have htail := sumFin_nonpos n (fun i => f i.succ) (fun i => h i.succ)
      have h0eq : (0 : Fin (n + 1)) = ⟨0, Nat.zero_lt_succ n⟩ := rfl
      simp only [sumFin, h0eq]
      omega
    | succ j =>
      have h0 := h ⟨0, Nat.zero_lt_succ n⟩
      have htail := ih (fun i => f i.succ) (fun i => h i.succ) j
      simp only [sumFin]
      omega

private theorem vecDot_add_right {d : Nat} (u x y : Fin d → Int) :
    vecDot u (vecAdd x y) = vecDot u x + vecDot u y := by
  simp only [vecDot, vecAdd, ← sumFin_add]
  congr 1; funext i
  exact Int.mul_add (u i) (x i) (y i)

private theorem vecDot_scale_right {d : Nat} (u v : Fin d → Int) (c : Int) :
    vecDot u (vecScale c v) = c * vecDot u v := by
  simp only [vecDot, vecScale, ← sumFin_mul_left]
  congr 1; funext i
  have h1 : u i * (c * v i) = c * (u i * v i) := by
    rw [← Int.mul_assoc, Int.mul_comm (u i) c, Int.mul_assoc]
  exact h1

private theorem vecDot_sumVec_right {d k : Nat} (u : Fin d → Int) (fs : Fin k → Fin d → Int) :
    vecDot u (sumVec k fs) = sumFin k (fun j => vecDot u (fs j)) := by
  induction k with
  | zero =>
    simp only [sumVec, vecDot, sumFin]
    exact sumFin_zero d (fun i => u i * 0) (fun i => Int.mul_zero (u i))
  | succ k ih =>
    simp only [sumVec, sumFin, vecDot_add_right, ih]

private theorem sumVec_zero {d k : Nat} (fs : Fin k → Fin d → Int)
    (h : ∀ j i, fs j i = 0) :
    sumVec k fs = fun _ => 0 := by
  induction k with
  | zero => rfl
  | succ k ih =>
    funext i
    simp only [sumVec, vecAdd, h ⟨0, Nat.zero_lt_succ k⟩ i,
               ih (fun j => fs j.succ) (fun j => h j.succ)]
    omega

private theorem intRelu_nonneg (z : Int) : 0 ≤ intRelu z := by
  simp only [intRelu]; split <;> omega

private theorem ediv_nonneg_of_nonneg {a r : Int} (ha : 0 ≤ a) (hr : 0 < r) :
    0 ≤ Int.ediv a r :=
  Int.ediv_nonneg ha (by omega)

private theorem mul_nonpos_of_nonpos_of_nonneg {c q : Int} (hc : c ≤ 0) (hq : 0 ≤ q) :
    c * q ≤ 0 := by
  have h1 : 0 ≤ (-c) * q := Int.mul_nonneg (by omega) hq
  have h2 : (-c) * q = -(c * q) := Int.neg_mul c q
  omega

-- Rational / cleared-denominator conditional idempotence:
-- r * w_i^T T_rat(x) = r * a_i + sum_j C_ij * relu(a_j) <= 0 for every unit i!
theorem conditional_idempotence_exact_scale {d k : Nat}
    (r : Int) (w v : Fin k → Fin d → Int) (x : Fin d → Int)
    (hr : 0 < r)
    (hCneg : ∀ i j : Fin k, coupling w v i j ≤ 0)
    (hdiag : ∀ i : Fin k, r ≤ -coupling w v i i) :
    ∀ i : Fin k,
      r * vecDot (w i) x + sumFin k (fun j => coupling w v i j * intRelu (vecDot (w j) x)) ≤ 0 := by
  intro i
  have hterm : ∀ j : Fin k, coupling w v i j * intRelu (vecDot (w j) x) ≤ 0 := fun j =>
    mul_nonpos_of_nonpos_of_nonneg (hCneg i j) (intRelu_nonneg _)
  have hpick := sumFin_le_pick k (fun j => coupling w v i j * intRelu (vecDot (w j) x)) hterm i
  by_cases hpos : vecDot (w i) x > 0
  · have hrel : intRelu (vecDot (w i) x) = vecDot (w i) x := by simp [intRelu, hpos]
    rw [hrel] at hpick
    have hprod : (r + coupling w v i i) * vecDot (w i) x ≤ 0 :=
      mul_nonpos_of_nonpos_of_nonneg (by have := hdiag i; omega) (by omega)
    have hdist : (r + coupling w v i i) * vecDot (w i) x =
        r * vecDot (w i) x + coupling w v i i * vecDot (w i) x :=
      Int.add_mul r (coupling w v i i) (vecDot (w i) x)
    omega
  · have hsum := sumFin_nonpos k (fun j => coupling w v i j * intRelu (vecDot (w j) x)) hterm
    have hra : r * vecDot (w i) x ≤ 0 := by
      have h1 : 0 ≤ r * (-vecDot (w i) x) := Int.mul_nonneg (by omega) (by omega)
      have h2 : r * (-vecDot (w i) x) = -(r * vecDot (w i) x) := Int.mul_neg _ _
      omega
    omega

-- Bit-exact integer floor-division conditional idempotence: T(T(x)) = T(x) for ALL x!
theorem conditional_idempotence_int_floor {d k : Nat}
    (r : Int) (w v : Fin k → Fin d → Int) (x : Fin d → Int)
    (hr : 0 < r)
    (hCneg : ∀ i j : Fin k, coupling w v i j ≤ 0)
    (hdiag : ∀ i : Fin k, r ≤ -coupling w v i i) :
    residReluStep r w v (residReluStep r w v x) = residReluStep r w v x := by
  let tx := residReluStep r w v x
  have hzero_unit : ∀ i : Fin k, Int.ediv (intRelu (vecDot (w i) tx)) r = 0 := by
    intro i
    have hdot : vecDot (w i) tx =
        vecDot (w i) x + sumFin k (fun j => Int.ediv (intRelu (vecDot (w j) x)) r * coupling w v i j) := by
      simp only [tx, residReluStep, vecDot_add_right, vecDot_sumVec_right, vecDot_scale_right, coupling]
    have hterm : ∀ j : Fin k, Int.ediv (intRelu (vecDot (w j) x)) r * coupling w v i j ≤ 0 := by
      intro j
      have hq : 0 ≤ Int.ediv (intRelu (vecDot (w j) x)) r := ediv_nonneg_of_nonneg (intRelu_nonneg _) hr
      rw [Int.mul_comm]
      exact mul_nonpos_of_nonpos_of_nonneg (hCneg i j) hq
    have hlt_r : vecDot (w i) tx < r := by
      rw [hdot]
      by_cases hpos : vecDot (w i) x > 0
      · have hrel : intRelu (vecDot (w i) x) = vecDot (w i) x := by simp [intRelu, hpos]
        have hpick := sumFin_le_pick k (fun j => Int.ediv (intRelu (vecDot (w j) x)) r * coupling w v i j) hterm i
        rw [hrel] at hpick
        let q := Int.ediv (vecDot (w i) x) r
        let rem := Int.emod (vecDot (w i) x) r
        have hdivmod : r * q + rem = vecDot (w i) x := Int.mul_ediv_add_emod (vecDot (w i) x) r
        have hrem_lt : rem < r := Int.emod_lt_of_pos (vecDot (w i) x) hr
        have hq_nn : 0 ≤ q := ediv_nonneg_of_nonneg (by omega) hr
        have hprod : (r + coupling w v i i) * q ≤ 0 :=
          mul_nonpos_of_nonpos_of_nonneg (by have := hdiag i; omega) hq_nn
        have hdist : (r + coupling w v i i) * q = r * q + q * coupling w v i i := by
          rw [Int.add_mul, Int.mul_comm (coupling w v i i) q]
        have hpick' : sumFin k (fun j => Int.ediv (intRelu (vecDot (w j) x)) r * coupling w v i j) ≤
            q * coupling w v i i := hpick
        omega
      · have hsum := sumFin_nonpos k (fun j => Int.ediv (intRelu (vecDot (w j) x)) r * coupling w v i j) hterm
        omega
    have hrel_lt : intRelu (vecDot (w i) tx) < r := by
      simp only [intRelu]; split <;> omega
    exact Int.ediv_eq_zero_of_lt (intRelu_nonneg _) hrel_lt
  change residReluStep r w v tx = tx
  unfold residReluStep
  have hsum0 : sumVec k (fun j => vecScale (Int.ediv (intRelu (vecDot (w j) tx)) r) (v j)) = fun _ => 0 := by
    apply sumVec_zero
    intro j coord
    simp only [vecScale, hzero_unit j, Int.zero_mul]
  rw [hsum0]
  funext coord
  simp only [vecAdd, Int.add_zero]

/-! ### 2. Receiver-Owned Neuralese Validation & 5-Layer Separation -/

inductive WireFormat
  | nl4
  | om4c01
  | control1Byte
  deriving DecidableEq, Repr

def wirePayloadBytes : WireFormat → Nat
  | .nl4          => 16
  | .om4c01       => 128
  | .control1Byte => 1

def wireSelfContainedProofBound : WireFormat → Bool
  | .nl4          => false
  | .om4c01       => true
  | .control1Byte => false

def receiverValidate (_w : WireFormat) (_proposerFlag : Bool) (independentVerifyOk : Bool) : Bool :=
  independentVerifyOk

def evalPolicyAdmit (sealedEvalPeeked : Bool) (independentVerifyOk : Bool) : Bool :=
  (!sealedEvalPeeked) && independentVerifyOk

theorem receiver_validation_sound (w : WireFormat) (proposerFlag : Bool) :
    receiverValidate w proposerFlag false = false ∧
    receiverValidate w proposerFlag true = true := by
  exact ⟨rfl, rfl⟩

theorem wire_compactness_distinct_from_self_containment :
    wirePayloadBytes .control1Byte < wirePayloadBytes .om4c01 ∧
    wireSelfContainedProofBound .control1Byte = false ∧
    wireSelfContainedProofBound .om4c01 = true := by
  decide

/-! ### 3. Strict EVAL_9LEVEL (L1..L9) Individual Retention Hierarchy -/

def listSumNat : List Nat → Nat
  | [] => 0
  | x :: xs => x + listSumNat xs

def eval9IndivRetained {α : Type} (dProt : List α) (parentLvl candLvl : α → Nat) : Prop :=
  ∀ x, x ∈ dProt → parentLvl x ≤ candLvl x

def eval9AggregateScore {α : Type} (dProt : List α) (lvl : α → Nat) : Nat :=
  listSumNat (dProt.map lvl)

theorem eval9_individual_implies_aggregate_nonregression {α : Type}
    (dProt : List α) (parentLvl candLvl : α → Nat)
    (hret : eval9IndivRetained dProt parentLvl candLvl) :
    eval9AggregateScore dProt candLvl ≥ eval9AggregateScore dProt parentLvl := by
  induction dProt with
  | nil => simp [eval9AggregateScore, listSumNat]
  | cons x xs ih =>
    have hx : parentLvl x ≤ candLvl x := hret x (List.mem_cons_self ..)
    have htail := ih (fun y hy => hret y (List.mem_cons_of_mem x hy))
    simp only [eval9AggregateScore, List.map_cons, listSumNat] at htail ⊢
    omega

/-! ### 4. Broken-Model Negative Controls (5 Mandatory Controls) -/

-- Negative Control 1: Positive self-coupling C_00 = +2 > 0 breaks idempotence
def w1Unit : Fin 1 → Fin 1 → Int := fun _ _ => 1
def v1Pos2 : Fin 1 → Fin 1 → Int := fun _ _ => 2
def x1One : Fin 1 → Int := fun _ => 1

theorem neg_ctrl_positive_cii_breaks_idempotence :
    coupling w1Unit v1Pos2 ⟨0, by decide⟩ ⟨0, by decide⟩ = 2 ∧
    residReluStep 1 w1Unit v1Pos2 x1One ⟨0, by decide⟩ = 3 ∧
    residReluStep 1 w1Unit v1Pos2 (residReluStep 1 w1Unit v1Pos2 x1One) ⟨0, by decide⟩ = 9 ∧
    residReluStep 1 w1Unit v1Pos2 (residReluStep 1 w1Unit v1Pos2 x1One) ≠
      residReluStep 1 w1Unit v1Pos2 x1One := by
  refine ⟨by decide, by decide, by decide, ?_⟩
  intro h
  have h0 := congrFun h ⟨0, by decide⟩
  have h3 : residReluStep 1 w1Unit v1Pos2 x1One ⟨0, by decide⟩ = 3 := by decide
  have h9 : residReluStep 1 w1Unit v1Pos2 (residReluStep 1 w1Unit v1Pos2 x1One) ⟨0, by decide⟩ = 9 := by decide
  omega

-- Negative Control 2: Oversized radius r = 2 > -C_00 = 1 breaks idempotence
def v1Neg1 : Fin 1 → Fin 1 → Int := fun _ _ => -1
def x1Four : Fin 1 → Int := fun _ => 4

theorem neg_ctrl_oversized_radius_breaks_idempotence :
    coupling w1Unit v1Neg1 ⟨0, by decide⟩ ⟨0, by decide⟩ = -1 ∧
    residReluStep 2 w1Unit v1Neg1 x1Four ⟨0, by decide⟩ = 2 ∧
    residReluStep 2 w1Unit v1Neg1 (residReluStep 2 w1Unit v1Neg1 x1Four) ⟨0, by decide⟩ = 1 ∧
    residReluStep 2 w1Unit v1Neg1 (residReluStep 2 w1Unit v1Neg1 x1Four) ≠
      residReluStep 2 w1Unit v1Neg1 x1Four := by
  refine ⟨by decide, by decide, by decide, ?_⟩
  intro h
  have h0 := congrFun h ⟨0, by decide⟩
  have h2 : residReluStep 2 w1Unit v1Neg1 x1Four ⟨0, by decide⟩ = 2 := by decide
  have h1 : residReluStep 2 w1Unit v1Neg1 (residReluStep 2 w1Unit v1Neg1 x1Four) ⟨0, by decide⟩ = 1 := by decide
  omega

-- Negative Control 3: Unverified Neuralese proposal is refused regardless of proposerFlag
def brokenTrustingNeuraleseReceiver (_w : WireFormat) (proposerFlag verifyOk : Bool) : Bool :=
  proposerFlag || verifyOk

theorem neg_ctrl_unverified_neuralese_refused :
    receiverValidate .nl4 true false = false ∧
    receiverValidate .control1Byte true false = false ∧
    ¬ (∀ w flag, brokenTrustingNeuraleseReceiver w flag false = false) := by
  refine ⟨rfl, rfl, ?_⟩
  intro h
  have h1 := h .nl4 true
  cases h1

-- Negative Control 4: Peeking at sealed eval partition is refused even when verifyOk = true
def brokenLeakyEvaluator (_sealedPeeked verifyOk : Bool) : Bool := verifyOk

theorem neg_ctrl_sealed_eval_leak_refused :
    evalPolicyAdmit true true = false ∧
    ¬ (∀ v, brokenLeakyEvaluator true v = false) := by
  refine ⟨rfl, ?_⟩
  intro h
  have h1 := h true
  cases h1

-- Negative Control 5: EVAL_9LEVEL aggregate tie (L8+L4 = 12 == L6+L6 = 12) hides individual drop
def eval9Parent (x : Nat) : Nat := if x == 0 then 8 else 4
def eval9Cand (x : Nat) : Nat := if x == 0 then 6 else 6

theorem neg_ctrl_eval9_aggregate_hides_individual_drop :
    eval9AggregateScore [0, 1] eval9Parent = 12 ∧
    eval9AggregateScore [0, 1] eval9Cand = 12 ∧
    ¬ eval9IndivRetained [0, 1] eval9Parent eval9Cand ∧
    ¬ (∀ p c : Nat → Nat, eval9AggregateScore [0, 1] c ≥ eval9AggregateScore [0, 1] p →
        eval9IndivRetained [0, 1] p c) := by
  have hnot : ¬ eval9IndivRetained [0, 1] eval9Parent eval9Cand := by
    intro h
    have h0 := h 0 (by decide)
    simp [eval9Parent, eval9Cand] at h0
  refine ⟨by decide, by decide, hnot, ?_⟩
  intro hall
  exact hnot (hall eval9Parent eval9Cand (by decide))

#print axioms conditional_idempotence_exact_scale
#print axioms conditional_idempotence_int_floor
#print axioms receiver_validation_sound
#print axioms wire_compactness_distinct_from_self_containment
#print axioms eval9_individual_implies_aggregate_nonregression
#print axioms neg_ctrl_positive_cii_breaks_idempotence
#print axioms neg_ctrl_oversized_radius_breaks_idempotence
#print axioms neg_ctrl_unverified_neuralese_refused
#print axioms neg_ctrl_sealed_eval_leak_refused
#print axioms neg_ctrl_eval9_aggregate_hides_individual_drop

end OmegaOm4.M7
