/-
  DoctrineV13M0.lean -- M0 Mathematical Falsification Proofs (A..H + 8 neg_ctrl_* Controls)
  Model-to-system link:
    Specification: /home/drakestapleton/omega-mv/docs/ARITHMETIC_DOCTRINE_V1_3.md
    Executable OM-2 parity oracle: /home/drakestapleton/omega-mv/seed/ng/om3/m0_falsify.om
  Audit requirements:
    No holes, no compiler-trusted decision procedures, standard core axioms only, #print axioms for every theorem.
-/

namespace OmegaOm3.M0

/-! ### A. Four-Channel Witness Arithmetic & Accounting Conservation -/

structure W4 where
  p : Nat
  n : Nat
  ralg : Nat
  rtrunc : Nat
  deriving DecidableEq, Repr

def W4.exactMass (w : W4) : Nat := w.p + w.n + w.ralg
def W4.live (w : W4) : Nat := w.p + w.n
def W4.total (w : W4) : Nat := w.p + w.n + w.ralg + w.rtrunc
def W4.net (w : W4) : Int := (w.p : Int) - (w.n : Int)
def W4.tension (w : W4) : Nat := min w.p w.n

def W4.add (a b : W4) : W4 :=
  ⟨a.p + b.p, a.n + b.n, a.ralg + b.ralg, a.rtrunc + b.rtrunc⟩

inductive Orient
  | pos | neg | zero
  deriving DecidableEq, Repr

def W4.mul (σ : Orient) (a b : W4) : W4 :=
  let e1 := a.exactMass
  let e2 := b.exactMass
  let l1 := a.live
  let l2 := b.live
  let rt := e1 * b.rtrunc + e2 * a.rtrunc + a.rtrunc * b.rtrunc
  match σ with
  | .pos  => ⟨a.p * b.p + a.n * b.n, a.p * b.n + a.n * b.p, e1 * e2 - l1 * l2, rt⟩
  | .neg  => ⟨a.p * b.n + a.n * b.p, a.p * b.p + a.n * b.n, e1 * e2 - l1 * l2, rt⟩
  | .zero => ⟨0, 0, e1 * e2, rt⟩

def W4.mulBrokenDropCross (a b : W4) : W4 :=
  let e1 := a.exactMass
  let e2 := b.exactMass
  let l1 := a.live
  let l2 := b.live
  let rt := e1 * b.rtrunc + e2 * a.rtrunc
  ⟨a.p * b.p + a.n * b.n, a.p * b.n + a.n * b.p, e1 * e2 - l1 * l2, rt⟩

theorem w4_add_total (a b : W4) : (W4.add a b).total = a.total + b.total := by
  simp only [W4.add, W4.total]; omega

theorem w4_add_net (a b : W4) : (W4.add a b).net = a.net + b.net := by
  simp only [W4.add, W4.net]; omega

private theorem live_mul_le_exact_mul (a b : W4) :
    a.live * b.live ≤ a.exactMass * b.exactMass := by
  have h1 : a.live ≤ a.exactMass := by simp only [W4.live, W4.exactMass]; omega
  have h2 : b.live ≤ b.exactMass := by simp only [W4.live, W4.exactMass]; omega
  exact Nat.mul_le_mul h1 h2

private theorem live_prod_expand (p1 n1 p2 n2 : Nat) :
    (p1 * p2 + n1 * n2) + (p1 * n2 + n1 * p2) = (p1 + n1) * (p2 + n2) := by
  rw [Nat.add_mul, Nat.mul_add, Nat.mul_add]
  omega

private theorem total_prod_expand (e1 r1 e2 r2 : Nat) :
    e1 * e2 + (e1 * r2 + e2 * r1 + r1 * r2) = (e1 + r1) * (e2 + r2) := by
  rw [Nat.add_mul, Nat.mul_add, Nat.mul_add, Nat.mul_comm r1 e2]
  omega

theorem w4_mul_total (σ : Orient) (a b : W4) :
    (W4.mul σ a b).total = a.total * b.total := by
  have hle := live_mul_le_exact_mul a b
  have htot : a.total = a.exactMass + a.rtrunc := by simp only [W4.total, W4.exactMass]
  have htotb : b.total = b.exactMass + b.rtrunc := by simp only [W4.total, W4.exactMass]
  rw [htot, htotb, ← total_prod_expand]
  cases σ <;> simp only [W4.mul, W4.total]
  · have h1 := live_prod_expand a.p a.n b.p b.n
    have h2 : a.live * b.live = (a.p + a.n) * (b.p + b.n) := rfl
    omega
  · have h1 := live_prod_expand a.p a.n b.p b.n
    have h2 : a.live * b.live = (a.p + a.n) * (b.p + b.n) := rfl
    omega
  · omega

theorem w4_mul_net_pos (a b : W4) : (W4.mul .pos a b).net = a.net * b.net := by
  simp only [W4.mul, W4.net]
  have h : ((a.p : Int) - (a.n : Int)) * ((b.p : Int) - (b.n : Int)) =
      (a.p : Int) * (b.p : Int) + (a.n : Int) * (b.n : Int) -
      ((a.p : Int) * (b.n : Int) + (a.n : Int) * (b.p : Int)) := by
    rw [Int.sub_mul, Int.mul_sub, Int.mul_sub]; omega
  rw [h]
  push_cast
  omega

theorem w4_mul_net_neg (a b : W4) : (W4.mul .neg a b).net = -(a.net * b.net) := by
  simp only [W4.mul, W4.net]
  have h : ((a.p : Int) - (a.n : Int)) * ((b.p : Int) - (b.n : Int)) =
      (a.p : Int) * (b.p : Int) + (a.n : Int) * (b.n : Int) -
      ((a.p : Int) * (b.n : Int) + (a.n : Int) * (b.p : Int)) := by
    rw [Int.sub_mul, Int.mul_sub, Int.mul_sub]; omega
  rw [h]
  push_cast
  omega

theorem w4_mul_net_zero (a b : W4) : (W4.mul .zero a b).net = 0 := by
  simp only [W4.mul, W4.net]; omega

theorem w4_mul_three_channel_compat (σ : Orient) (a b : W4)
    (ha : a.rtrunc = 0) (hb : b.rtrunc = 0) :
    (W4.mul σ a b).rtrunc = 0 := by
  cases σ <;> simp [W4.mul, ha, hb]

-- Negative control A: dropping the rtrunc*rtrunc cross term breaks total conservation
theorem neg_ctrl_a_broken_mul_loses_total :
    ¬ (∀ a b : W4, (W4.mulBrokenDropCross a b).total = a.total * b.total) := by
  intro h
  have h1 := h ⟨1, 0, 0, 1⟩ ⟨1, 0, 0, 1⟩
  simp [W4.mulBrokenDropCross, W4.total, W4.exactMass, W4.live] at h1

/-! ### B. Certified Uncertainty Product Enclosure -/

theorem w4_uncertainty_product_enclosure
    (a b : W4) (sx1 sx2 : Int)
    (h1 : Int.natAbs (sx1 - a.net) ≤ a.rtrunc)
    (h2 : Int.natAbs (sx2 - b.net) ≤ b.rtrunc) :
    Int.natAbs (sx1 * sx2 - a.net * b.net) ≤ (W4.mul .pos a b).rtrunc := by
  have hd1 : Int.natAbs a.net ≤ a.exactMass := by
    simp only [W4.net, W4.exactMass]; omega
  have hd2 : Int.natAbs b.net ≤ b.exactMass := by
    simp only [W4.net, W4.exactMass]; omega
  have hdecomp :
      sx1 * sx2 - a.net * b.net =
      a.net * (sx2 - b.net) + b.net * (sx1 - a.net) + (sx1 - a.net) * (sx2 - b.net) := by
    have t1 : (sx1 - a.net) * (sx2 - b.net) = sx1 * sx2 - sx1 * b.net - a.net * sx2 + a.net * b.net := by
      rw [Int.sub_mul, Int.mul_sub, Int.mul_sub]; omega
    have t2 : a.net * (sx2 - b.net) = a.net * sx2 - a.net * b.net := Int.mul_sub _ _ _
    have t3 : b.net * (sx1 - a.net) = b.net * sx1 - b.net * a.net := Int.mul_sub _ _ _
    have hc1 : b.net * sx1 = sx1 * b.net := Int.mul_comm _ _
    have hc2 : b.net * a.net = a.net * b.net := Int.mul_comm _ _
    omega
  rw [hdecomp]
  have tri1 := Int.natAbs_add_le (a.net * (sx2 - b.net) + b.net * (sx1 - a.net)) ((sx1 - a.net) * (sx2 - b.net))
  have tri2 := Int.natAbs_add_le (a.net * (sx2 - b.net)) (b.net * (sx1 - a.net))
  rw [Int.natAbs_mul] at tri1
  rw [Int.natAbs_mul, Int.natAbs_mul] at tri2
  have m1 : Int.natAbs a.net * Int.natAbs (sx2 - b.net) ≤ a.exactMass * b.rtrunc :=
    Nat.mul_le_mul hd1 h2
  have m2 : Int.natAbs b.net * Int.natAbs (sx1 - a.net) ≤ b.exactMass * a.rtrunc :=
    Nat.mul_le_mul hd2 h1
  have m3 : Int.natAbs (sx1 - a.net) * Int.natAbs (sx2 - b.net) ≤ a.rtrunc * b.rtrunc :=
    Nat.mul_le_mul h1 h2
  simp only [W4.mul]
  omega

theorem w4_uncertainty_product_enclosure_neg
    (a b : W4) (sx1 sx2 : Int)
    (h1 : Int.natAbs (sx1 - a.net) ≤ a.rtrunc)
    (h2 : Int.natAbs (sx2 - b.net) ≤ b.rtrunc) :
    Int.natAbs (-(sx1 * sx2) - (W4.mul .neg a b).net) ≤ (W4.mul .neg a b).rtrunc := by
  rw [w4_mul_net_neg]
  have heq : -(sx1 * sx2) - -(a.net * b.net) = -(sx1 * sx2 - a.net * b.net) := by omega
  rw [heq, Int.natAbs_neg]
  have hr : (W4.mul .neg a b).rtrunc = (W4.mul .pos a b).rtrunc := rfl
  rw [hr]
  exact w4_uncertainty_product_enclosure a b sx1 sx2 h1 h2

-- Negative control B: under-reported rtrunc=0 fails to enclose error 20
theorem neg_ctrl_b_underreported_rtrunc_fails :
    ¬ (Int.natAbs ((5 : Int) * 7 - 3 * 5) ≤ (W4.mul .pos ⟨4, 1, 1, 0⟩ ⟨6, 1, 0, 0⟩).rtrunc) := by
  decide

/-! ### C. Observer Completeness Counterexample A=(1,0,2,0) vs B=(1,0,0,2) -/

def obsA : W4 := ⟨1, 0, 2, 0⟩
def obsB : W4 := ⟨1, 0, 0, 2⟩

def v12ObserverTuple (w : W4) : Int × Nat × Nat × Nat :=
  (w.net, w.live, w.total, w.tension)

theorem c_v12_observers_indistinguishable :
    obsA.net = obsB.net ∧ obsA.live = obsB.live ∧
    obsA.total = obsB.total ∧ obsA.tension = obsB.tension := by
  decide

theorem c_v13_observers_distinguish_sign_certainty :
    obsA.ralg ≠ obsB.ralg ∧ obsA.rtrunc ≠ obsB.rtrunc ∧
    obsA.net - (obsA.rtrunc : Int) = 1 ∧ obsA.net + (obsA.rtrunc : Int) = 1 ∧
    obsB.net - (obsB.rtrunc : Int) = -1 ∧ obsB.net + (obsB.rtrunc : Int) = 3 ∧
    (obsA.net - (obsA.rtrunc : Int) > 0) ∧ ¬ (obsB.net - (obsB.rtrunc : Int) > 0) := by
  decide

-- Negative control C: v1.2 6-bit observer signature cannot preserve certified sign
theorem neg_ctrl_c_v12_6bit_mask_conflates_sign :
    ¬ (∀ x y : W4, v12ObserverTuple x = v12ObserverTuple y →
      (x.net - (x.rtrunc : Int) > 0 ↔ y.net - (y.rtrunc : Int) > 0)) := by
  intro h
  have h1 := h obsA obsB (by decide)
  have ha : obsA.net - (obsA.rtrunc : Int) > 0 := by decide
  have hb : ¬ (obsB.net - (obsB.rtrunc : Int) > 0) := by decide
  exact hb (h1.mp ha)

/-! ### D. Outward-Rounded Interval Associativity Refutation -/

structure Interval10 where
  lo : Nat
  hi : Nat
  deriving DecidableEq, Repr

def mulT10 (x y : Interval10) : Interval10 :=
  ⟨(x.lo * y.lo) / 10, (x.hi * y.hi + 9) / 10⟩

theorem d_outward_interval_not_associative :
    let a : Interval10 := ⟨5, 5⟩
    let b : Interval10 := ⟨5, 5⟩
    let c : Interval10 := ⟨20, 20⟩
    mulT10 (mulT10 a b) c = ⟨4, 6⟩ ∧
    mulT10 a (mulT10 b c) = ⟨5, 5⟩ ∧
    mulT10 (mulT10 a b) c ≠ mulT10 a (mulT10 b c) := by
  decide

-- Negative control D: universal associativity of outward-rounded interval multiplication is false
theorem neg_ctrl_d_broken_assoc_claim_refuted :
    ¬ (∀ x y z : Interval10, mulT10 (mulT10 x y) z = mulT10 x (mulT10 y z)) := by
  intro h
  have h1 := h ⟨5, 5⟩ ⟨5, 5⟩ ⟨20, 20⟩
  have hneq : mulT10 (mulT10 ⟨5, 5⟩ ⟨5, 5⟩) ⟨20, 20⟩ ≠ mulT10 ⟨5, 5⟩ (mulT10 ⟨5, 5⟩ ⟨20, 20⟩) := by
    decide
  exact hneq h1

/-! ### E. Determinant vs Permanent Counterexample -/

theorem e_det_perm_signed_matrix :
    let a00 : Int := 1; let a01 : Int := 1; let a10 : Int := 1; let a11 : Int := -1
    let det := a00 * a11 - a01 * a10
    let perm := a00 * a11 + a01 * a10
    let permAbs : Nat := Int.natAbs a00 * Int.natAbs a11 + Int.natAbs a01 * Int.natAbs a10
    det = -2 ∧ perm = 0 ∧ permAbs = 2 ∧ (perm ≠ (permAbs : Int)) := by
  decide

-- Negative control E: v1.2 Live(W) = perm(A) fails universally on signed 2x2 matrices
theorem neg_ctrl_e_live_equals_perm_fails_signed :
    ¬ (∀ a00 a01 a10 a11 : Int,
      ((Int.natAbs a00 * Int.natAbs a11 + Int.natAbs a01 * Int.natAbs a10 : Nat) : Int) =
      a00 * a11 + a01 * a10) := by
  intro h
  have h1 := h 1 1 1 (-1)
  have hneq :
      ((Int.natAbs (1 : Int) * Int.natAbs (-1 : Int) + Int.natAbs (1 : Int) * Int.natAbs (1 : Int) : Nat) : Int) ≠
      (1 : Int) * (-1) + 1 * 1 := by
    decide
  exact hneq h1

/-! ### F. 17-Prime RNS Finite Range Counterexample -/

def rns17Primes : List Nat :=
  [241, 229, 223, 211, 199, 193, 181, 163, 157, 151, 139, 127, 109, 103, 97, 79, 73]

def M17 : Nat := rns17Primes.foldl (· * ·) 1

theorem f_rns17_exceeded_by_62bit_square :
    rns17Primes.length = 17 ∧
    M17 = 7733871238033694865888826928552006131 ∧
    2 ^ 122 < M17 ∧ M17 < 2 ^ 123 ∧
    M17 < (2 ^ 62) * (2 ^ 62) ∧
    ((2 ^ 62) * (2 ^ 62)) % M17 ≠ (2 ^ 62) * (2 ^ 62) := by
  decide

-- Negative control F: unbounded 62-bit product wraps modulo M17
theorem neg_ctrl_f_rns17_unbounded_62bit_wraps :
    ¬ (∀ x y : Nat, x ≤ 2 ^ 62 → y ≤ 2 ^ 62 → (x * y) % M17 = x * y) := by
  intro h
  have h1 := h (2 ^ 62) (2 ^ 62) (Nat.le_refl _) (Nat.le_refl _)
  have hneq : ((2 ^ 62) * (2 ^ 62)) % M17 ≠ (2 ^ 62) * (2 ^ 62) := by decide
  exact hneq h1

/-! ### G. Discrete Exterior Calculus: d^2 = 0 and Discrete Stokes -/

theorem g_discrete_d2_zero (f0 f1 f2 : Int) :
    (f1 - f0) + (f2 - f1) + (f0 - f2) = 0 := by
  omega

theorem g_discrete_stokes_nonzero_flux :
    let w01 : Int := 5; let w12 : Int := -2; let w20 : Int := 11
    let dOmegaOnFace := w01 + w12 + w20
    let omegaOnBoundary := w01 + w12 + w20
    dOmegaOnFace = 14 ∧ dOmegaOnFace = omegaOnBoundary ∧ dOmegaOnFace ≠ 0 := by
  decide

-- Negative control G: reversing one boundary edge orientation breaks d^2 = 0
theorem neg_ctrl_g_broken_orientation_breaks_d2 :
    ¬ (∀ f0 f1 f2 : Int, (f1 - f0) + (f2 - f1) + (f2 - f0) = 0) := by
  intro h
  have h1 := h 0 0 1
  omega

/-! ### H. Individual vs Aggregate Capability Retention -/

def score2 (p : Bool × Bool) : Nat :=
  (if p.1 then 1 else 0) + (if p.2 then 1 else 0)

def indivRetained2 (p c : Bool × Bool) : Bool :=
  (!p.1 || c.1) && (!p.2 || c.2)

theorem h_aggregate_hides_individual_regression :
    let parent := (true, false)
    let cand := (false, true)
    score2 cand ≥ score2 parent ∧ indivRetained2 parent cand = false := by
  decide

-- Negative control H: aggregate score monotonicity does not imply individual capability retention
theorem neg_ctrl_h_aggregate_monotone_fails_individual_retention :
    ¬ (∀ p c : Bool × Bool, score2 c ≥ score2 p → indivRetained2 p c = true) := by
  intro h
  have h1 := h (true, false) (false, true) (by decide)
  have hneq : indivRetained2 (true, false) (false, true) ≠ true := by decide
  exact hneq h1

#print axioms w4_add_total
#print axioms w4_add_net
#print axioms w4_mul_total
#print axioms w4_mul_net_pos
#print axioms w4_mul_net_neg
#print axioms w4_mul_net_zero
#print axioms w4_mul_three_channel_compat
#print axioms neg_ctrl_a_broken_mul_loses_total
#print axioms w4_uncertainty_product_enclosure
#print axioms w4_uncertainty_product_enclosure_neg
#print axioms neg_ctrl_b_underreported_rtrunc_fails
#print axioms c_v12_observers_indistinguishable
#print axioms c_v13_observers_distinguish_sign_certainty
#print axioms neg_ctrl_c_v12_6bit_mask_conflates_sign
#print axioms d_outward_interval_not_associative
#print axioms neg_ctrl_d_broken_assoc_claim_refuted
#print axioms e_det_perm_signed_matrix
#print axioms neg_ctrl_e_live_equals_perm_fails_signed
#print axioms f_rns17_exceeded_by_62bit_square
#print axioms neg_ctrl_f_rns17_unbounded_62bit_wraps
#print axioms g_discrete_d2_zero
#print axioms g_discrete_stokes_nonzero_flux
#print axioms neg_ctrl_g_broken_orientation_breaks_d2
#print axioms h_aggregate_hides_individual_regression
#print axioms neg_ctrl_h_aggregate_monotone_fails_individual_retention

end OmegaOm3.M0
