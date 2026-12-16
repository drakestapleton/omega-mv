/-
  MobiusZetaBounds.lean -- Milestone 3 OM-3 Observation-Directed Compiler & Bounds Proofs
  Model-to-system link:
    Specification: /home/drakestapleton/omega-mv/spec/omegese-om3.md (Section 3)
                   /home/drakestapleton/omega-mv/docs/ARITHMETIC_DOCTRINE_V1_3.md
    Pure OM-2 implementations:
                   /home/drakestapleton/omega-mv/seed/ng/om3/obs_mask.om
                   /home/drakestapleton/omega-mv/seed/ng/om3/bounds.om
                   /home/drakestapleton/omega-mv/seed/ng/om3/om3c.om
  Audit requirements:
    No holes, no compiler-trusted decision procedures, standard core axioms only,
    #print axioms for every theorem, >= 6 broken-model negative controls named neg_ctrl_*.
-/

namespace OmegaOm3.M3

/-! ### 1. Four-Channel Witness (W4) and Hypercube Representation (2^n Coordinates) -/

structure W4 where
  p : Nat
  n : Nat
  ralg : Nat
  rtrunc : Nat
  deriving DecidableEq, Repr

def W4.live (w : W4) : Nat := w.p + w.n
def W4.exactMass (w : W4) : Nat := w.p + w.n + w.ralg
def W4.net (w : W4) : Int := (w.p : Int) - (w.n : Int)

def W4.add (a b : W4) : W4 :=
  ⟨a.p + b.p, a.n + b.n, a.ralg + b.ralg, a.rtrunc + b.rtrunc⟩

def W4.sub (a b : W4) : W4 :=
  ⟨a.p + b.n, a.n + b.p, a.ralg + b.ralg, a.rtrunc + b.rtrunc⟩

def W4.fitsPacked32 (w : W4) : Bool :=
  decide (w.p ≤ 511 ∧ w.n ≤ 511 ∧ w.ralg ≤ 2047 ∧ w.rtrunc ≤ 7)

def W4.unitDomain (w : W4) : Prop :=
  w.p + w.n + w.ralg ≤ 1 ∧ w.rtrunc = 0

-- Exact n-dimensional hypercube of 2^n Witness entries (n = 6 gives 64 subset coordinates)
inductive Cube : Nat → Type
  | leaf : W4 → Cube 0
  | node : Cube n → Cube n → Cube (n + 1)
  deriving DecidableEq, Repr

def Cube.const : (n : Nat) → W4 → Cube n
  | 0, w => .leaf w
  | n + 1, w => .node (Cube.const n w) (Cube.const n w)

def Cube.fullMask : {n : Nat} → Cube n → W4
  | 0, .leaf w => w
  | _ + 1, .node _ hi => hi.fullMask

def Cube.all (P : W4 → Prop) : {n : Nat} → Cube n → Prop
  | 0, .leaf w => P w
  | _ + 1, .node lo hi => lo.all P ∧ hi.all P

def Cube.add : {n : Nat} → Cube n → Cube n → Cube n
  | 0, .leaf a, .leaf b => .leaf (W4.add a b)
  | _ + 1, .node l1 h1, .node l2 h2 => .node (Cube.add l1 l2) (Cube.add h1 h2)

def Cube.sub : {n : Nat} → Cube n → Cube n → Cube n
  | 0, .leaf a, .leaf b => .leaf (W4.sub a b)
  | _ + 1, .node l1 h1, .node l2 h2 => .node (Cube.sub l1 l2) (Cube.sub h1 h2)

-- Stage-by-stage Möbius and Zeta on bit j (0 = outermost split, ..., n-1 = innermost)
def Cube.mobius : {n : Nat} → Cube n → Cube n
  | 0, .leaf w => .leaf w
  | _ + 1, .node lo hi =>
    let lo' := lo.mobius
    let hi' := hi.mobius
    .node lo' (Cube.sub hi' lo')

def Cube.zeta : {n : Nat} → Cube n → Cube n
  | 0, .leaf w => .leaf w
  | _ + 1, .node lo hi =>
    let lo' := lo.zeta
    let hi' := hi.zeta
    .node lo' (Cube.add hi' lo')

-- Partial Möbius (only bottom k stages applied) and partial Zeta (bottom j stages applied)
def Cube.mobiusStages : {n : Nat} → Nat → Cube n → Cube n
  | 0, _, .leaf w => .leaf w
  | n + 1, k, .node lo hi =>
    if k > n then
      let lo' := lo.mobiusStages n
      let hi' := hi.mobiusStages n
      .node lo' (Cube.sub hi' lo')
    else
      .node (lo.mobiusStages k) (hi.mobiusStages k)

def Cube.zetaStages : {n : Nat} → Nat → Cube n → Cube n
  | 0, _, .leaf w => .leaf w
  | n + 1, j, .node lo hi =>
    if j > n then
      let lo' := lo.zetaStages n
      let hi' := hi.zetaStages n
      .node lo' (Cube.add hi' lo')
    else
      .node (lo.zetaStages j) (hi.zetaStages j)

/-! ### 2. Exact Worst-Case Recurrence and All-12-Stage Packed Bound Proof -/

-- Exact worst-case recurrence for n paired (Mobius + Zeta) stages on unit-domain inputs:
--   L(0) = 1, L(k+1) = 3 * L(k) = 3^k   (max P + N)
--   P(0) = 1, P(k+1) = P(k) + L(k) = (3^k + 1) / 2  (max P and max N)
--   R(0) = 1, R(k+1) = 3 * R(k) = 3^k   (max R_alg)
def recLive : Nat → Nat
  | 0 => 1
  | k + 1 => 3 * recLive k

def recPN : Nat → Nat
  | 0 => 1
  | k + 1 => recPN k + recLive k

def recRalg : Nat → Nat
  | 0 => 1
  | k + 1 => 3 * recRalg k

def boundedBy (bPN bLive bRalg : Nat) (w : W4) : Prop :=
  w.p ≤ bPN ∧ w.n ≤ bPN ∧ w.p + w.n ≤ bLive ∧ w.ralg ≤ bRalg ∧ w.rtrunc = 0

private theorem cube_all_mono {n : Nat} {P Q : W4 → Prop} {c : Cube n}
    (h : c.all P) (himp : ∀ w, P w → Q w) : c.all Q := by
  induction n with
  | zero =>
    cases c with
    | leaf w => exact himp w h
  | succ n ih =>
    cases c with
    | node lo hi => exact ⟨ih h.1, ih h.2⟩

private theorem cube_sub_bounds {n : Nat} {a b : Cube n} {p1 l1 r1 p2 l2 r2 : Nat}
    (ha : a.all (boundedBy p1 l1 r1)) (hb : b.all (boundedBy p2 l2 r2)) :
    (Cube.sub a b).all (boundedBy (p1 + p2) (l1 + l2) (r1 + r2)) := by
  induction n with
  | zero =>
    cases a with | leaf wa =>
    cases b with | leaf wb =>
    rcases ha with ⟨hap, han, hal, har, hat⟩
    rcases hb with ⟨hbp, hbn, hbl, hbr, hbt⟩
    simp only [Cube.sub, Cube.all, boundedBy, W4.sub]
    omega
  | succ n ih =>
    cases a with | node la ha' =>
    cases b with | node lb hb' =>
    exact ⟨ih ha.1 hb.1, ih ha.2 hb.2⟩

private theorem zeta_add_distrib {n : Nat} (a b : Cube n) :
    (Cube.add a b).zeta = Cube.add a.zeta b.zeta := by
  induction n with
  | zero =>
    cases a; cases b; rfl
  | succ n ih =>
    cases a with | node la ha =>
    cases b with | node lb hb =>
    simp only [Cube.add, Cube.zeta, ih]
    have hcomm : ∀ (m : Nat) (x y z w : Cube m),
        Cube.add (Cube.add x y) (Cube.add z w) = Cube.add (Cube.add x z) (Cube.add y w) := by
      intro m
      induction m with
      | zero =>
        intro x y z w
        cases x with | leaf x =>
        cases y with | leaf y =>
        cases z with | leaf z =>
        cases w with | leaf w =>
        cases x; cases y; cases z; cases w
        simp only [Cube.add, W4.add]
        congr 1; congr 1 <;> omega
      | succ m ihm =>
        intro x y z w
        cases x; cases y; cases z; cases w
        simp only [Cube.add, ihm]
    congr 1
    exact hcomm n ha.zeta hb.zeta la.zeta lb.zeta

private theorem zeta_sub_distrib {n : Nat} (a b : Cube n) :
    (Cube.sub a b).zeta = Cube.sub a.zeta b.zeta := by
  induction n with
  | zero =>
    cases a; cases b; rfl
  | succ n ih =>
    cases a with | node la ha =>
    cases b with | node lb hb =>
    simp only [Cube.sub, Cube.zeta, ih]
    have hcomm : ∀ (m : Nat) (x y z w : Cube m),
        Cube.add (Cube.sub x y) (Cube.sub z w) = Cube.sub (Cube.add x z) (Cube.add y w) := by
      intro m
      induction m with
      | zero =>
        intro x y z w
        cases x with | leaf x =>
        cases y with | leaf y =>
        cases z with | leaf z =>
        cases w with | leaf w =>
        cases x; cases y; cases z; cases w
        simp only [Cube.add, Cube.sub, W4.add, W4.sub]
        congr 1; congr 1 <;> omega
      | succ m ihm =>
        intro x y z w
        cases x; cases y; cases z; cases w
        simp only [Cube.add, Cube.sub, ihm]
    congr 1
    exact hcomm n ha.zeta hb.zeta la.zeta lb.zeta

private theorem cube_add_sub_cancel_bounds {n : Nat} {h l : Cube n} {bPN bLive bRalg : Nat}
    (hh : h.all (boundedBy bPN bLive bRalg))
    (hl : l.all (boundedBy bPN bLive bRalg)) :
    (Cube.add (Cube.sub h l) l).all (boundedBy (bPN + bLive) (3 * bLive) (3 * bRalg)) := by
  induction n with
  | zero =>
    cases h with | leaf wh =>
    cases l with | leaf wl =>
    rcases hh with ⟨hhp, hhn, hhl, hhr, hht⟩
    rcases hl with ⟨hlp, hln, hll, hlr, hlt⟩
    simp only [Cube.add, Cube.sub, Cube.all, boundedBy, W4.add, W4.sub]
    omega
  | succ n ih =>
    cases h with | node lh hh' =>
    cases l with | node ll hl' =>
    exact ⟨ih hh.1 hl.1, ih hh.2 hl.2⟩

theorem mobius_stage_k_bounds :
    ∀ {n : Nat} (k : Nat) (c : Cube n),
      c.all W4.unitDomain →
      (c.mobiusStages k).all (boundedBy (2 ^ min k n) (2 ^ min k n) (2 ^ min k n))
  | 0, k, .leaf w, hw => by
    rcases hw with ⟨hsum, hrt⟩
    simp only [Cube.mobiusStages, Cube.all, boundedBy]
    have hmin : min k 0 = 0 := Nat.min_zero k
    rw [hmin]
    omega
  | n + 1, k, .node lo hi, ⟨hlo, hhi⟩ => by
    simp only [Cube.mobiusStages]
    split
    · rename_i hkn
      have ihLo := mobius_stage_k_bounds n lo hlo
      have ihHi := mobius_stage_k_bounds n hi hhi
      have hmin1 : min n n = n := Nat.min_self n
      have hmin2 : min k (n + 1) = n + 1 := Nat.min_eq_right hkn
      rw [hmin1] at ihLo ihHi
      rw [hmin2]
      constructor
      · refine cube_all_mono ihLo (fun w hw => ?_)
        rcases hw with ⟨hp, hn, hl, hr, ht⟩
        have hpow : 2 ^ n ≤ 2 ^ (n + 1) := by rw [Nat.pow_succ]; omega
        exact ⟨Nat.le_trans hp hpow, Nat.le_trans hn hpow, Nat.le_trans hl hpow,
               Nat.le_trans hr hpow, ht⟩
      · have hsub := cube_sub_bounds ihHi ihLo
        refine cube_all_mono hsub (fun w hw => ?_)
        have hpow : 2 ^ n + 2 ^ n = 2 ^ (n + 1) := by rw [Nat.pow_succ]; omega
        rw [hpow] at hw
        exact hw
    · rename_i hkn
      have hle : k ≤ n := Nat.le_of_not_lt hkn
      have ihLo := mobius_stage_k_bounds k lo hlo
      have ihHi := mobius_stage_k_bounds k hi hhi
      have hmin1 : min k n = k := Nat.min_eq_left hle
      have hmin2 : min k (n + 1) = k := Nat.min_eq_left (Nat.le_succ_of_le hle)
      rw [hmin1] at ihLo ihHi
      rw [hmin2]
      exact ⟨ihLo, ihHi⟩

theorem zeta_mobius_exact_recurrence :
    ∀ {n : Nat} (c : Cube n),
      c.all W4.unitDomain →
      c.mobius.zeta.all (boundedBy (recPN n) (recLive n) (recRalg n))
  | 0, .leaf w, hw => by
    rcases hw with ⟨hsum, hrt⟩
    simp only [Cube.mobius, Cube.zeta, Cube.all, boundedBy, recPN, recLive, recRalg]
    omega
  | n + 1, .node lo hi, ⟨hlo, hhi⟩ => by
    simp only [Cube.mobius, Cube.zeta, zeta_sub_distrib]
    have ihLo := zeta_mobius_exact_recurrence lo hlo
    have ihHi := zeta_mobius_exact_recurrence hi hhi
    constructor
    · refine cube_all_mono ihLo (fun w hw => ?_)
      rcases hw with ⟨hp, hn, hl, hr, ht⟩
      simp only [boundedBy, recPN, recLive, recRalg]
      omega
    · exact cube_add_sub_cancel_bounds ihHi ihLo

-- Intermediate Zeta stage j (0 <= j <= n) after all n Mobius stages
theorem zeta_stage_j_after_mobius_bounds :
    ∀ {n : Nat} (j : Nat) (c : Cube n),
      j ≤ n →
      c.all W4.unitDomain →
      (c.mobius.zetaStages j).all
        (boundedBy (2 ^ (n - j) * recPN j) (2 ^ (n - j) * recLive j) (2 ^ (n - j) * recRalg j))
  | 0, j, .leaf w, hj, hw => by
    have hj0 : j = 0 := Nat.eq_zero_of_le_zero hj
    subst hj0
    rcases hw with ⟨hsum, hrt⟩
    simp only [Cube.mobius, Cube.zetaStages, Cube.all, boundedBy, recPN, recLive, recRalg]
    omega
  | n + 1, j, .node lo hi, hj, ⟨hlo, hhi⟩ => by
    by_cases hjn : j > n
    · have hjeq : j = n + 1 := by omega
      subst hjeq
      have hfull : ∀ (m : Nat) (x : Cube m), x.zetaStages m = x.zeta := by
        intro m
        induction m with
        | zero => intro x; cases x; rfl
        | succ m ihm =>
          intro x; cases x with | node xl xh =>
          simp only [Cube.zetaStages, Cube.zeta, Nat.lt_succ_self, ↓reduceIte, ihm]
      rw [hfull (n + 1) (Cube.node lo hi).mobius]
      have hsub : (n + 1) - (n + 1) = 0 := Nat.sub_self _
      rw [hsub]
      simpa [Nat.pow_zero, Nat.one_mul] using zeta_mobius_exact_recurrence (.node lo hi) ⟨hlo, hhi⟩
    · have hjle : j ≤ n := Nat.le_of_not_lt hjn
      simp only [Cube.mobius, Cube.zetaStages, hjn, ↓reduceIte]
      have hsub_dist : ∀ (m : Nat) (k : Nat) (a b : Cube m),
          (Cube.sub a b).zetaStages k = Cube.sub (a.zetaStages k) (b.zetaStages k) := by
        intro m
        induction m with
        | zero => intro k a b; cases a; cases b; rfl
        | succ m ihm =>
          intro k a b
          cases a with | node la ha =>
          cases b with | node lb hb =>
          simp only [Cube.sub, Cube.zetaStages]
          split
          · simp only [ihm, Cube.sub]
            have hcomm : ∀ (d : Nat) (x y z w : Cube d),
                Cube.add (Cube.sub x y) (Cube.sub z w) = Cube.sub (Cube.add x z) (Cube.add y w) := by
              intro d
              induction d with
              | zero =>
                intro x y z w
                cases x with | leaf x =>
                cases y with | leaf y =>
                cases z with | leaf z =>
                cases w with | leaf w =>
                cases x; cases y; cases z; cases w
                simp only [Cube.add, Cube.sub, W4.add, W4.sub]
                congr 1; congr 1 <;> omega
              | succ d ihd =>
                intro x y z w
                cases x; cases y; cases z; cases w
                simp only [Cube.add, Cube.sub, ihd]
            congr 1
            exact hcomm m (ha.zetaStages m) (hb.zetaStages m) (la.zetaStages m) (lb.zetaStages m)
          · simp only [ihm, Cube.sub]
      rw [hsub_dist]
      have ihLo := zeta_stage_j_after_mobius_bounds j lo hjle hlo
      have ihHi := zeta_stage_j_after_mobius_bounds j hi hjle hhi
      have hpow : 2 ^ (n + 1 - j) = 2 ^ (n - j) + 2 ^ (n - j) := by
        have h1 : n + 1 - j = (n - j) + 1 := by omega
        rw [h1, Nat.pow_succ]; omega
      constructor
      · refine cube_all_mono ihLo (fun w hw => ?_)
        rcases hw with ⟨hp, hn, hl, hr, ht⟩
        simp only [boundedBy]
        rw [hpow, Nat.add_mul, Nat.add_mul, Nat.add_mul]
        omega
      · have hsub := cube_sub_bounds ihHi ihLo
        refine cube_all_mono hsub (fun w hw => ?_)
        rcases hw with ⟨hp, hn, hl, hr, ht⟩
        simp only [boundedBy]
        rw [hpow, Nat.add_mul, Nat.add_mul, Nat.add_mul]
        omega

theorem rec6_exact_values :
    recPN 6 = 365 ∧ recLive 6 = 729 ∧ recRalg 6 = 729 ∧
    365 ≤ 511 ∧ 729 ≤ 2047 := by
  decide

theorem all_12_stages_fit_365_365_729_and_packed32 :
    (∀ k ≤ 6, 2 ^ k ≤ 365 ∧ 2 ^ k ≤ 729) ∧
    (∀ j ≤ 6, 2 ^ (6 - j) * recPN j ≤ 365 ∧ 2 ^ (6 - j) * recRalg j ≤ 729) := by
  decide

theorem mobius_zeta_6_unit_domain_all_12_stages_safe (c : Cube 6) (hc : c.all W4.unitDomain) :
    (∀ k ≤ 6, (c.mobiusStages k).all (fun w => w.p ≤ 365 ∧ w.n ≤ 365 ∧ w.ralg ≤ 729 ∧ w.rtrunc = 0 ∧ w.fitsPacked32 = true)) ∧
    (∀ j ≤ 6, (c.mobius.zetaStages j).all (fun w => w.p ≤ 365 ∧ w.n ≤ 365 ∧ w.ralg ≤ 729 ∧ w.rtrunc = 0 ∧ w.fitsPacked32 = true)) := by
  constructor
  · intro k hk
    have hmb := mobius_stage_k_bounds k c hc
    have hmin : min k 6 = k := Nat.min_eq_left hk
    rw [hmin] at hmb
    have hle : 2 ^ k ≤ 365 ∧ 2 ^ k ≤ 729 := all_12_stages_fit_365_365_729_and_packed32.1 k hk
    refine cube_all_mono hmb (fun w hw => ?_)
    rcases hw with ⟨hp, hn, _, hr, ht⟩
    refine ⟨by omega, by omega, by omega, ht, ?_⟩
    simp only [W4.fitsPacked32, decide_eq_true_eq]
    omega
  · intro j hj
    have hzb := zeta_stage_j_after_mobius_bounds j c hj hc
    have hle : 2 ^ (6 - j) * recPN j ≤ 365 ∧ 2 ^ (6 - j) * recRalg j ≤ 729 :=
      all_12_stages_fit_365_365_729_and_packed32.2 j hj
    refine cube_all_mono hzb (fun w hw => ?_)
    rcases hw with ⟨hp, hn, _, hr, ht⟩
    refine ⟨by omega, by omega, by omega, ht, ?_⟩
    simp only [W4.fitsPacked32, decide_eq_true_eq]
    omega

-- Tightness witnesses on Cube 6: 365 and 729 are attained exactly
theorem mobius_zeta_6_bounds_tight :
    (Cube.const 6 ⟨1, 0, 0, 0⟩).mobius.zeta.fullMask = ⟨365, 364, 0, 0⟩ ∧
    (Cube.const 6 ⟨0, 1, 0, 0⟩).mobius.zeta.fullMask = ⟨364, 365, 0, 0⟩ ∧
    (Cube.const 6 ⟨0, 0, 1, 0⟩).mobius.zeta.fullMask = ⟨0, 0, 729, 0⟩ := by
  decide

/-! ### 3. Signed NET Inverse Identity: zeta6(mobius6(x)) = x on All 64 Int Inputs -/

-- Clean hypercube Int formulation (exact 64-coordinate vector over Int)
inductive CubeInt : Nat → Type
  | leaf : Int → CubeInt 0
  | node : CubeInt n → CubeInt n → CubeInt (n + 1)
  deriving DecidableEq, Repr

def CubeInt.add : {n : Nat} → CubeInt n → CubeInt n → CubeInt n
  | 0, .leaf a, .leaf b => .leaf (a + b)
  | _ + 1, .node l1 h1, .node l2 h2 => .node (CubeInt.add l1 l2) (CubeInt.add h1 h2)

def CubeInt.sub : {n : Nat} → CubeInt n → CubeInt n → CubeInt n
  | 0, .leaf a, .leaf b => .leaf (a - b)
  | _ + 1, .node l1 h1, .node l2 h2 => .node (CubeInt.sub l1 l2) (CubeInt.sub h1 h2)

def CubeInt.mobius : {n : Nat} → CubeInt n → CubeInt n
  | 0, .leaf x => .leaf x
  | _ + 1, .node lo hi =>
    let lo' := lo.mobius
    let hi' := hi.mobius
    .node lo' (CubeInt.sub hi' lo')

def CubeInt.zeta : {n : Nat} → CubeInt n → CubeInt n
  | 0, .leaf x => .leaf x
  | _ + 1, .node lo hi =>
    let lo' := lo.zeta
    let hi' := hi.zeta
    .node lo' (CubeInt.add hi' lo')

def Cube.toNet : {n : Nat} → Cube n → CubeInt n
  | 0, .leaf w => .leaf w.net
  | _ + 1, .node lo hi => .node lo.toNet hi.toNet

private theorem cubeInt_zeta_sub_distrib {n : Nat} (a b : CubeInt n) :
    (CubeInt.sub a b).zeta = CubeInt.sub a.zeta b.zeta := by
  induction n with
  | zero => cases a; cases b; rfl
  | succ n ih =>
    cases a with | node la ha =>
    cases b with | node lb hb =>
    simp only [CubeInt.sub, CubeInt.zeta, ih]
    have hcomm : ∀ (m : Nat) (x y z w : CubeInt m),
        CubeInt.add (CubeInt.sub x y) (CubeInt.sub z w) =
        CubeInt.sub (CubeInt.add x z) (CubeInt.add y w) := by
      intro m
      induction m with
      | zero =>
        intro x y z w
        cases x; cases y; cases z; cases w
        simp only [CubeInt.add, CubeInt.sub]
        congr 1; omega
      | succ m ihm =>
        intro x y z w
        cases x; cases y; cases z; cases w
        simp only [CubeInt.add, CubeInt.sub, ihm]
    congr 1
    exact hcomm n ha.zeta hb.zeta la.zeta lb.zeta

private theorem cubeInt_add_sub_cancel {n : Nat} (a b : CubeInt n) :
    CubeInt.add (CubeInt.sub a b) b = a := by
  induction n with
  | zero =>
    cases a; cases b
    simp only [CubeInt.add, CubeInt.sub]
    congr 1; omega
  | succ n ih =>
    cases a; cases b
    simp only [CubeInt.add, CubeInt.sub, ih]

theorem zeta6_mobius6_net_inverse (x : CubeInt 6) : x.mobius.zeta = x := by
  have hgen : ∀ (n : Nat) (v : CubeInt n), v.mobius.zeta = v := by
    intro n
    induction n with
    | zero => intro v; cases v; rfl
    | succ n ih =>
      intro v; cases v with | node lo hi =>
      simp only [CubeInt.mobius, CubeInt.zeta, cubeInt_zeta_sub_distrib, ih, cubeInt_add_sub_cancel]
  exact hgen 6 x

private theorem cube_toNet_add {n : Nat} (a b : Cube n) :
    (Cube.add a b).toNet = CubeInt.add a.toNet b.toNet := by
  induction n with
  | zero =>
    cases a with | leaf a =>
    cases b with | leaf b =>
    simp only [Cube.add, Cube.toNet, CubeInt.add, W4.add, W4.net]
    congr 1; omega
  | succ n ih =>
    cases a; cases b
    simp only [Cube.add, Cube.toNet, CubeInt.add, ih]

private theorem cube_toNet_sub {n : Nat} (a b : Cube n) :
    (Cube.sub a b).toNet = CubeInt.sub a.toNet b.toNet := by
  induction n with
  | zero =>
    cases a with | leaf a =>
    cases b with | leaf b =>
    simp only [Cube.sub, Cube.toNet, CubeInt.sub, W4.sub, W4.net]
    congr 1; omega
  | succ n ih =>
    cases a; cases b
    simp only [Cube.sub, Cube.toNet, CubeInt.sub, ih]

private theorem cube_toNet_mobius {n : Nat} (c : Cube n) :
    c.mobius.toNet = c.toNet.mobius := by
  induction n with
  | zero => cases c; rfl
  | succ n ih =>
    cases c with | node lo hi =>
    simp only [Cube.mobius, Cube.toNet, CubeInt.mobius, cube_toNet_sub, ih]

private theorem cube_toNet_zeta {n : Nat} (c : Cube n) :
    c.zeta.toNet = c.toNet.zeta := by
  induction n with
  | zero => cases c; rfl
  | succ n ih =>
    cases c with | node lo hi =>
    simp only [Cube.zeta, Cube.toNet, CubeInt.zeta, cube_toNet_add, ih]

theorem lifted_zeta6_mobius6_preserves_net (c : Cube 6) :
    c.mobius.zeta.toNet = c.toNet := by
  rw [cube_toNet_zeta, cube_toNet_mobius, zeta6_mobius6_net_inverse]

/-! ### 4. Double-Unit Counterexample (P = 730, N = 728 > 511) -/

theorem double_unit_reaches_730_728_and_overflows_511 :
    let w := (Cube.const 6 ⟨2, 0, 0, 0⟩).mobius.zeta.fullMask
    w = ⟨730, 728, 0, 0⟩ ∧ w.p > 511 ∧ w.n > 511 ∧ w.fitsPacked32 = false := by
  decide

/-! ### 5. Backward 8-Bit ObserverMask Propagation and OM3C01 Elimination Legality -/

structure ObserverMask where
  obsNet         : Bool -- bit 0
  obsLive        : Bool -- bit 1
  obsTotal       : Bool -- bit 2
  obsTension     : Bool -- bit 3
  obsRejection   : Bool -- bit 4
  obsUncertainty : Bool -- bit 5
  obsHistory     : Bool -- bit 6
  obsBounds      : Bool -- bit 7
  deriving DecidableEq, Repr

def ObserverMask.union (a b : ObserverMask) : ObserverMask :=
  ⟨a.obsNet || b.obsNet,
   a.obsLive || b.obsLive,
   a.obsTotal || b.obsTotal,
   a.obsTension || b.obsTension,
   a.obsRejection || b.obsRejection,
   a.obsUncertainty || b.obsUncertainty,
   a.obsHistory || b.obsHistory,
   a.obsBounds || b.obsBounds⟩

def maskNetOnly : ObserverMask :=
  ⟨true, false, false, false, false, false, false, false⟩

def maskSignCert : ObserverMask :=
  ⟨true, false, false, false, true, true, false, true⟩

def maskHistory : ObserverMask :=
  ⟨true, false, false, false, false, false, true, false⟩

def maskUncertainty : ObserverMask :=
  ⟨true, false, false, false, false, true, false, false⟩

-- Backward propagation: downstream demand flows upstream; sign check forces SIGN_CERT
def backpropSignConsumer (downstream : ObserverMask) : ObserverMask :=
  ObserverMask.union downstream maskSignCert

-- Signed-only Mobius/Zeta elimination is legal ONLY when:
--   1. Observed channels are strictly NET-only (no LIVE/TOTAL/TENSION/REJ/UNC/HIST/BOUNDS),
--   2. Static domain is unit-bounded (maxUnits <= 1),
--   3. Analytic truncation mass is zero (maxRtrunc = 0).
def elimLegal (m : ObserverMask) (maxUnits maxRtrunc : Nat) : Bool :=
  decide (m = maskNetOnly ∧ maxUnits ≤ 1 ∧ maxRtrunc = 0)

theorem backprop_sign_cert_forbids_elim (downstream : ObserverMask) (maxUnits maxRtrunc : Nat) :
    let up := backpropSignConsumer downstream
    up.obsRejection = true ∧ up.obsUncertainty = true ∧ up.obsBounds = true ∧
    elimLegal up maxUnits maxRtrunc = false := by
  cases downstream
  simp only [backpropSignConsumer, ObserverMask.union, maskSignCert, elimLegal, maskNetOnly,
             Bool.or_true, decide_eq_false_iff_not, true_and]
  intro h
  have hrej := congrArg ObserverMask.obsRejection h.1
  cases hrej

theorem elim_legal_certifies_packed32_unit_domain
    (m : ObserverMask) (maxUnits maxRtrunc : Nat)
    (hlegal : elimLegal m maxUnits maxRtrunc = true) :
    m = maskNetOnly ∧ maxUnits ≤ 1 ∧ maxRtrunc = 0 := by
  simpa [elimLegal] using hlegal

/-! ### 6. OM3C01 Rewrite Certificate Integrity Model -/

structure Om3cCert where
  magic       : Nat  -- 0x4f4d33433031 ("OM3C01")
  maxUnits    : Nat
  maxRtrunc   : Nat
  obsMaskByte : Nat
  srcHash     : Nat
  tgtHash     : Nat
  certTag     : Nat
  deriving DecidableEq, Repr

def om3cMagic : Nat := 0x4f4d33433031

def computeCertTag (magic maxUnits maxRtrunc obsMaskByte srcHash tgtHash : Nat) : Nat :=
  magic * 131 + maxUnits * 17 + maxRtrunc * 31 + obsMaskByte * 53 + srcHash * 7 + tgtHash * 11

def mkValidOm3cCert (srcHash tgtHash : Nat) : Om3cCert :=
  ⟨om3cMagic, 1, 0, 1, srcHash, tgtHash, computeCertTag om3cMagic 1 0 1 srcHash tgtHash⟩

def verifyOm3cCert (c : Om3cCert) : Bool :=
  decide (c.magic = om3cMagic ∧
          c.maxUnits ≤ 1 ∧
          c.maxRtrunc = 0 ∧
          c.obsMaskByte = 1 ∧
          c.certTag = computeCertTag c.magic c.maxUnits c.maxRtrunc c.obsMaskByte c.srcHash c.tgtHash)

theorem valid_om3c_cert_passes (s t : Nat) :
    verifyOm3cCert (mkValidOm3cCert s t) = true := by
  simp [verifyOm3cCert, mkValidOm3cCert]

/-! ### 7. Broken-Model Negative Controls (6 Mandatory Controls) -/

-- Negative Control 1: Double-unit input (2,0,0,0) overflows packed 9-bit limit 511
theorem neg_ctrl_double_unit_overflows_511 :
    ¬ ((Cube.const 6 ⟨2, 0, 0, 0⟩).mobius.zeta.all (fun w => w.fitsPacked32 = true)) := by
  intro h
  have hfull : ∀ (n : Nat) (c : Cube n) (P : W4 → Prop), c.all P → P c.fullMask := by
    intro n
    induction n with
    | zero => intro c P hc; cases c; exact hc
    | succ n ih => intro c P hc; cases c; exact ih _ P hc.2
  have hf := hfull 6 _ _ h
  have hbad : (Cube.const 6 ⟨2, 0, 0, 0⟩).mobius.zeta.fullMask.fitsPacked32 = false := by decide
  rw [hbad] at hf
  cases hf

-- Negative Control 2: HISTORY observer bit blocks signed-only elimination
theorem neg_ctrl_history_observer_blocks_elim :
    elimLegal maskHistory 1 0 = false := by
  decide

-- Negative Control 3: UNCERTAINTY observer bit blocks signed-only elimination
theorem neg_ctrl_uncertainty_observer_blocks_elim :
    elimLegal maskUncertainty 1 0 = false := by
  decide

-- Negative Control 4: Nonzero R_trunc blocks unit-domain signed-only certification
theorem neg_ctrl_nonzero_rtrunc_blocks_unit_cert :
    elimLegal maskNetOnly 1 1 = false := by
  decide

-- Negative Control 5: Broken Mobius using addition instead of subtraction breaks zeta(mobius(x)) = x
def CubeInt.mobiusBrokenAdd : {n : Nat} → CubeInt n → CubeInt n
  | 0, .leaf x => .leaf x
  | _ + 1, .node lo hi =>
    let lo' := lo.mobiusBrokenAdd
    let hi' := hi.mobiusBrokenAdd
    .node lo' (CubeInt.add hi' lo')

theorem neg_ctrl_broken_mobius_sign_breaks_inverse :
    ¬ (∀ x : CubeInt 6, x.mobiusBrokenAdd.zeta = x) := by
  intro h
  let unit1 : CubeInt 6 :=
    .node (.node (.node (.node (.node (.node (.leaf 1) (.leaf 0)) (.node (.leaf 0) (.leaf 0)))
      (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0))))
      (.node (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0)))
      (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0)))))
      (.node (.node (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0)))
      (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0))))
      (.node (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0)))
      (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0))))))
      (.node (.node (.node (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0)))
      (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0))))
      (.node (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0)))
      (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0)))))
      (.node (.node (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0)))
      (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0))))
      (.node (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0)))
      (.node (.node (.leaf 0) (.leaf 0)) (.node (.leaf 0) (.leaf 0))))))
  have h1 := h unit1
  have hneq : unit1.mobiusBrokenAdd.zeta ≠ unit1 := by decide
  exact hneq h1

-- Negative Control 6: Tampering any bit of OM3C01 certTag is rejected
theorem neg_ctrl_tampered_om3c01_rejected (s t : Nat) :
    let valid := mkValidOm3cCert s t
    let tampered : Om3cCert := { valid with certTag := valid.certTag ^^^ 1 }
    verifyOm3cCert tampered = false := by
  simp only [verifyOm3cCert, mkValidOm3cCert, decide_eq_false_iff_not]
  intro h
  have htag := h.2.2.2.2
  have hneq : ∀ k : Nat, (k ^^^ 1) ≠ k := by
    intro k hk
    have h0 := congrArg (fun x => x % 2) hk
    have hxor : (k ^^^ 1) % 2 = (k % 2 + 1) % 2 := by
      have hb := Nat.testBit_xor k 1 0
      simp only [Nat.testBit_zero] at hb
      have h1 : (1 : Nat) % 2 = 1 := rfl
      by_cases hmod : k % 2 = 1 <;> simp_all <;> omega
    omega
  exact hneq _ htag

#print axioms mobius_stage_k_bounds
#print axioms zeta_mobius_exact_recurrence
#print axioms zeta_stage_j_after_mobius_bounds
#print axioms rec6_exact_values
#print axioms all_12_stages_fit_365_365_729_and_packed32
#print axioms mobius_zeta_6_unit_domain_all_12_stages_safe
#print axioms mobius_zeta_6_bounds_tight
#print axioms zeta6_mobius6_net_inverse
#print axioms lifted_zeta6_mobius6_preserves_net
#print axioms double_unit_reaches_730_728_and_overflows_511
#print axioms backprop_sign_cert_forbids_elim
#print axioms elim_legal_certifies_packed32_unit_domain
#print axioms valid_om3c_cert_passes
#print axioms neg_ctrl_double_unit_overflows_511
#print axioms neg_ctrl_history_observer_blocks_elim
#print axioms neg_ctrl_uncertainty_observer_blocks_elim
#print axioms neg_ctrl_nonzero_rtrunc_blocks_unit_cert
#print axioms neg_ctrl_broken_mobius_sign_breaks_inverse
#print axioms neg_ctrl_tampered_om3c01_rejected

end OmegaOm3.M3
