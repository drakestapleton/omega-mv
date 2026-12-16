/-
  Om2NativeIndependence.lean -- Milestone 2 Independent Lean 4 Comparison Oracle
  Model-to-system link:
    Native Pure-OM-2 authored spec:
      /home/drakestapleton/omega-mv/docs/evidence/om3-m2/native_witness_theorems.espec
    Native Pure-OM-2 tactic & authoring tools:
      /home/drakestapleton/omega-mv/seed/ng/om2/tactic_core.om
      /home/drakestapleton/omega-mv/seed/ng/om2/author_proof.om
    Native OMEV01 binary proof checked independently by unforked omega-evidentia:
      /home/drakestapleton/omega-mv/docs/evidence/om3-m2/native_witness_theorems.omev
  Role:
    Strict comparison oracle ONLY (zero Lean is used in OM-2 authoring, checking, or replay).
    Mirrors all 5 definitions and 18 theorems of Om2NativeWitness verbatim, plus 6 broken-model
    negative controls (neg_ctrl_*).
  Audit requirements:
    No holes, no compiler-trusted decision procedures, standard core axioms only,
    #print axioms for every theorem.
-/

namespace Om2NativeWitness

/-! ### Shared Definitions (Verbatim Mirror of native_witness_theorems.espec) -/

def w4Total (p n ra rt : Int) : Int := p + n + ra + rt
def w4Exact (p n ra : Int) : Int := p + n + ra
def w4Live (p n : Int) : Int := p + n
def w4Net (p n : Int) : Int := p - n
def obs8SignSafe (hasRej hasUnc : Bool) : Bool := hasRej && hasUnc

/-! ### 1. Four-Channel Witness Conservation (6 Theorems) -/

theorem w4_add_total_le (p1 n1 ra1 rt1 p2 n2 ra2 rt2 : Int) :
    w4Total (p1 + p2) (n1 + n2) (ra1 + ra2) (rt1 + rt2) ≤
    w4Total p1 n1 ra1 rt1 + w4Total p2 n2 ra2 rt2 := by
  simp only [w4Total]; omega

theorem w4_add_total_ge (p1 n1 ra1 rt1 p2 n2 ra2 rt2 : Int) :
    w4Total (p1 + p2) (n1 + n2) (ra1 + ra2) (rt1 + rt2) ≥
    w4Total p1 n1 ra1 rt1 + w4Total p2 n2 ra2 rt2 := by
  simp only [w4Total]; omega

theorem w4_live_le_exact_mass (p n ra : Int) (h1 : ra ≥ 0) :
    w4Live p n ≤ w4Exact p n ra := by
  simp only [w4Live, w4Exact]; omega

theorem w4_exact_mass_le_total (p n ra rt : Int) (h1 : rt ≥ 0) :
    w4Exact p n ra ≤ w4Total p n ra rt := by
  simp only [w4Exact, w4Total]; omega

theorem w4_net_le_live (p n : Int) (h1 : n ≥ 0) :
    w4Net p n ≤ w4Live p n := by
  simp only [w4Net, w4Live]; omega

theorem w4_neg_live_le_net (p n : Int) (h1 : p ≥ 0) :
    0 - w4Live p n ≤ w4Net p n := by
  simp only [w4Live, w4Net]; omega

/-! ### 2. Uncertainty Monotonicity and Additive Enclosure (4 Theorems) -/

theorem w4_uncert_add_mono (rt1 rt2 b1 b2 : Int)
    (h1 : rt1 ≤ b1) (h2 : rt2 ≤ b2) :
    rt1 + rt2 ≤ b1 + b2 := by
  omega

theorem w4_enclosure_add_lo (x1 d1 r1 x2 d2 r2 : Int)
    (h1 : d1 - r1 ≤ x1) (h2 : d2 - r2 ≤ x2) :
    (d1 + d2) - (r1 + r2) ≤ x1 + x2 := by
  omega

theorem w4_enclosure_add_hi (x1 d1 r1 x2 d2 r2 : Int)
    (h1 : x1 ≤ d1 + r1) (h2 : x2 ≤ d2 + r2) :
    x1 + x2 ≤ (d1 + d2) + (r1 + r2) := by
  omega

theorem w4_enclosure_width_nonneg (d r : Int) (h1 : r ≥ 0) :
    d - r ≤ d + r := by
  omega

/-! ### 3. 8-Bit ObserverMask and Safety Composition (5 Theorems) -/

theorem obs8_sign_requires_uncert (hasRej : Bool) :
    obs8SignSafe hasRej false = false := by
  cases hasRej <;> rfl

theorem obs8_sign_requires_rej (hasUnc : Bool) :
    obs8SignSafe false hasUnc = false := by
  cases hasUnc <;> rfl

theorem obs8_obsA_certified_pos (netA rtA : Int)
    (h1 : netA ≥ 1) (h2 : rtA ≤ 0) :
    netA - rtA > 0 := by
  omega

theorem obs8_obsB_sign_uncertain (netB rtB : Int)
    (h1 : netB ≤ 1) (h2 : rtB ≥ 2) :
    netB - rtB ≤ -1 := by
  omega

theorem obs8_safety_chain (MaskH BoundH SafeH : Prop)
    (f : BoundH → SafeH) (g : MaskH → BoundH) (a : MaskH) :
    SafeH :=
  f (g a)

/-! ### 4. Exact Farkas Linear Obstruction Certificates (3 Theorems) -/

theorem farkas_rtrunc_under_infeas (err rt : Int)
    (h1 : err ≥ 20) (h2 : rt ≤ 0) (h3 : err ≤ rt) :
    False := by
  omega

theorem farkas_rns_margin_obstruction (u v : Int)
    (h1 : 2 * u + v ≥ 9) (h2 : u ≤ 2) (h3 : v ≤ 3) :
    False := by
  omega

theorem farkas_pack32_ovf_infeas (r : Int)
    (h1 : r ≥ 2048) (h2 : r ≤ 2047) :
    False := by
  omega

/-! ### 5. Broken-Model Negative Controls (6 Refuted Controls) -/

-- Negative Control 1: dropping ra >= 0 breaks w4Live <= w4Exact
theorem neg_ctrl_live_le_exact_missing_ra_nonneg :
    ¬ (∀ p n ra : Int, w4Live p n ≤ w4Exact p n ra) := by
  intro h
  have h1 := h 0 0 (-1)
  simp only [w4Live, w4Exact] at h1
  omega

-- Negative Control 2: dropping r >= 0 breaks interval width nonnegativity
theorem neg_ctrl_enclosure_width_missing_r_nonneg :
    ¬ (∀ d r : Int, d - r ≤ d + r) := by
  intro h
  have h1 := h 0 (-1)
  omega

-- Negative Control 3: broken OR-gate conflates rejection with uncertainty
def brokenObs8SignSafeOr (hasRej hasUnc : Bool) : Bool := hasRej || hasUnc

theorem neg_ctrl_obs8_or_gate_leaks_uncert :
    ¬ (∀ hasRej : Bool, brokenObs8SignSafeOr hasRej false = false) := by
  intro h
  have h1 := h true
  cases h1

-- Negative Control 4: obsB (net=1, rtrunc=2) cannot be certified positive
theorem neg_ctrl_obs8_obsB_not_certified_pos :
    ¬ (∀ netB rtB : Int, netB ≤ 1 → rtB ≥ 2 → netB - rtB > 0) := by
  intro h
  have h1 := h 1 2 (by omega) (by omega)
  omega

-- Negative Control 5: feasible RNS margin (2*u+v >= 7, u<=2, v<=3) is NOT infeasible
theorem neg_ctrl_farkas_feasible_rns_not_infeas :
    ¬ (∀ u v : Int, 2 * u + v ≥ 7 → u ≤ 2 → v ≤ 3 → False) := by
  intro h
  exact h 2 3 (by omega) (by omega) (by omega)

-- Negative Control 6: off-by-one packed32 bound falsely rejects valid max r=2047
theorem neg_ctrl_pack32_max_valid_not_infeas :
    ¬ (∀ r : Int, r ≥ 2047 → r ≤ 2047 → False) := by
  intro h
  exact h 2047 (by omega) (by omega)

#print axioms w4_add_total_le
#print axioms w4_add_total_ge
#print axioms w4_live_le_exact_mass
#print axioms w4_exact_mass_le_total
#print axioms w4_net_le_live
#print axioms w4_neg_live_le_net
#print axioms w4_uncert_add_mono
#print axioms w4_enclosure_add_lo
#print axioms w4_enclosure_add_hi
#print axioms w4_enclosure_width_nonneg
#print axioms obs8_sign_requires_uncert
#print axioms obs8_sign_requires_rej
#print axioms obs8_obsA_certified_pos
#print axioms obs8_obsB_sign_uncertain
#print axioms obs8_safety_chain
#print axioms farkas_rtrunc_under_infeas
#print axioms farkas_rns_margin_obstruction
#print axioms farkas_pack32_ovf_infeas
#print axioms neg_ctrl_live_le_exact_missing_ra_nonneg
#print axioms neg_ctrl_enclosure_width_missing_r_nonneg
#print axioms neg_ctrl_obs8_or_gate_leaks_uncert
#print axioms neg_ctrl_obs8_obsB_not_certified_pos
#print axioms neg_ctrl_farkas_feasible_rns_not_infeas
#print axioms neg_ctrl_pack32_max_valid_not_infeas

end Om2NativeWitness
