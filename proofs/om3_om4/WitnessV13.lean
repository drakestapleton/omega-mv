/-
  WitnessV13.lean -- Milestone 1 Unified Native Witness Arithmetic Proofs
  Model-to-system link:
    Specification: /home/drakestapleton/omega-mv/spec/OMWN01_WITNESS.md
                   /home/drakestapleton/omega-mv/docs/ARITHMETIC_DOCTRINE_V1_3.md
    Pure OM-2 implementations:
                   /home/drakestapleton/omega-mv/seed/ng/om3/witness.om
                   /home/drakestapleton/omega-mv/seed/ng/om3/rns_bigint.om
  Audit requirements:
    No holes, no compiler-trusted decision procedures, standard core axioms only,
    #print axioms for every theorem, >= 6 broken-model negative controls named neg_ctrl_*.
-/

namespace OmegaOm3.M1

/-! ### 1. Four-Channel Witness Arithmetic (W4) Algebraic Laws & Packed Width Guard -/

structure W4 where
  p : Nat
  n : Nat
  ralg : Nat
  rtrunc : Nat
  deriving DecidableEq, Repr

def W4.zero : W4 := ⟨0, 0, 0, 0⟩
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

-- Packed 32-bit (9/9/11/3) Witness bounds: P < 512, N < 512, R_alg < 2048, R_trunc < 8
def W4.fitsPacked32 (w : W4) : Bool :=
  decide (w.p < 512 ∧ w.n < 512 ∧ w.ralg < 2048 ∧ w.rtrunc < 8)

theorem w4_add_comm (a b : W4) : W4.add a b = W4.add b a := by
  cases a; cases b
  simp only [W4.add, Nat.add_comm]

theorem w4_add_assoc (a b c : W4) :
    W4.add (W4.add a b) c = W4.add a (W4.add b c) := by
  cases a; cases b; cases c
  simp only [W4.add, Nat.add_assoc]

theorem w4_add_zero_right (a : W4) : W4.add a W4.zero = a := by
  cases a
  simp only [W4.add, W4.zero, Nat.add_zero]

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
  rw [Nat.add_mul, Nat.mul_add, Nat.mul_add]; omega

private theorem total_prod_expand (e1 r1 e2 r2 : Nat) :
    e1 * e2 + (e1 * r2 + e2 * r1 + r1 * r2) = (e1 + r1) * (e2 + r2) := by
  rw [Nat.add_mul, Nat.mul_add, Nat.mul_add, Nat.mul_comm r1 e2]; omega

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

theorem w4_mul_three_channel_compat (σ : Orient) (a b : W4)
    (ha : a.rtrunc = 0) (hb : b.rtrunc = 0) :
    (W4.mul σ a b).rtrunc = 0 ∧ (W4.add a b).rtrunc = 0 := by
  constructor
  · cases σ <;> simp [W4.mul, ha, hb]
  · simp [W4.add, ha, hb]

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

/-! ### 2. 8-Bit ObserverMask Soundness, Monotonicity & Non-Bypassable Safety -/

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

def ObserverMask.sub (m1 m2 : ObserverMask) : Prop :=
  (m1.obsNet = true → m2.obsNet = true) ∧
  (m1.obsLive = true → m2.obsLive = true) ∧
  (m1.obsTotal = true → m2.obsTotal = true) ∧
  (m1.obsTension = true → m2.obsTension = true) ∧
  (m1.obsRejection = true → m2.obsRejection = true) ∧
  (m1.obsUncertainty = true → m2.obsUncertainty = true) ∧
  (m1.obsHistory = true → m2.obsHistory = true) ∧
  (m1.obsBounds = true → m2.obsBounds = true)

def obsEq (m : ObserverMask) (a b : W4) : Prop :=
  (m.obsNet = true → a.net = b.net) ∧
  (m.obsLive = true → a.live = b.live) ∧
  (m.obsTotal = true → a.total = b.total) ∧
  (m.obsTension = true → a.tension = b.tension) ∧
  (m.obsRejection = true → a.ralg = b.ralg) ∧
  (m.obsUncertainty = true → a.rtrunc = b.rtrunc) ∧
  (m.obsBounds = true → (a.net - (a.rtrunc : Int) = b.net - (b.rtrunc : Int) ∧
                         a.net + (a.rtrunc : Int) = b.net + (b.rtrunc : Int)))

def maskV12 : ObserverMask := ⟨true, true, true, true, false, false, false, false⟩
def maskV13RejUnc : ObserverMask := ⟨true, true, true, true, true, true, false, false⟩
def maskFull : ObserverMask := ⟨true, true, true, true, true, true, true, true⟩

def obsA : W4 := ⟨1, 0, 2, 0⟩
def obsB : W4 := ⟨1, 0, 0, 2⟩

-- Arithmetic overflow safety is invariant of the observer mask (non-bypassable)
def safePackCheck (_m : ObserverMask) (w : W4) : Bool := w.fitsPacked32

theorem observer_mask_monotone (m1 m2 : ObserverMask) (a b : W4)
    (hsub : ObserverMask.sub m1 m2) (heq : obsEq m2 a b) :
    obsEq m1 a b := by
  rcases hsub with ⟨s0, s1, s2, s3, s4, s5, _, s7⟩
  rcases heq with ⟨e0, e1, e2, e3, e4, e5, e7⟩
  exact ⟨fun h => e0 (s0 h), fun h => e1 (s1 h), fun h => e2 (s2 h),
         fun h => e3 (s3 h), fun h => e4 (s4 h), fun h => e5 (s5 h),
         fun h => e7 (s7 h)⟩

theorem observer_v13_separates_obsA_obsB :
    obsEq maskV12 obsA obsB ∧ ¬ obsEq maskV13RejUnc obsA obsB := by
  constructor
  · simp [obsEq, maskV12, obsA, obsB, W4.net, W4.live, W4.total, W4.tension]
  · intro h
    have hrej := h.2.2.2.2.1 rfl
    simp [obsA, obsB] at hrej

theorem observer_safety_non_bypassable (m : ObserverMask) (w : W4)
    (hov : w.p ≥ 512 ∨ w.n ≥ 512 ∨ w.ralg ≥ 2048 ∨ w.rtrunc ≥ 8) :
    safePackCheck m w = false := by
  simp only [safePackCheck, W4.fitsPacked32, decide_eq_false_iff_not]
  omega

/-! ### 3. Certified Outward-Rounded Interval Soundness & OMWD01 Law Descriptor -/

structure Interval10 where
  lo : Nat
  hi : Nat
  deriving DecidableEq, Repr

def mulT10 (x y : Interval10) : Interval10 :=
  ⟨(x.lo * y.lo) / 10, (x.hi * y.hi + 9) / 10⟩

structure LawDescriptor where
  assocMath           : Bool
  assocRep            : Bool
  comm                : Bool
  dist                : Bool
  enclosurePreserving : Bool
  deriving DecidableEq, Repr

def omwdOutwardInterval : LawDescriptor :=
  ⟨true, false, true, false, true⟩

theorem outward_interval_enclosure_preserving
    (a b : Interval10) (x y : Nat)
    (hxlo : a.lo ≤ x) (hxhi : x ≤ a.hi)
    (hylo : b.lo ≤ y) (hyhi : y ≤ b.hi) :
    (mulT10 a b).lo * 10 ≤ x * y ∧ x * y ≤ (mulT10 a b).hi * 10 := by
  simp only [mulT10]
  have hlo : a.lo * b.lo ≤ x * y := Nat.mul_le_mul hxlo hylo
  have hhi : x * y ≤ a.hi * b.hi := Nat.mul_le_mul hxhi hyhi
  constructor
  · have hdiv : (a.lo * b.lo) / 10 * 10 ≤ a.lo * b.lo := by omega
    omega
  · have hceil : a.hi * b.hi ≤ (a.hi * b.hi + 9) / 10 * 10 := by omega
    omega

theorem outward_interval_well_formed (a b : Interval10)
    (ha : a.lo ≤ a.hi) (hb : b.lo ≤ b.hi) :
    (mulT10 a b).lo ≤ (mulT10 a b).hi := by
  simp only [mulT10]
  have hmul : a.lo * b.lo ≤ a.hi * b.hi := Nat.mul_le_mul ha hb
  omega

theorem outward_interval_descriptor_separates_assoc :
    omwdOutwardInterval.enclosurePreserving = true ∧
    omwdOutwardInterval.assocRep = false ∧
    mulT10 (mulT10 ⟨5, 5⟩ ⟨5, 5⟩) ⟨20, 20⟩ = ⟨4, 6⟩ ∧
    mulT10 ⟨5, 5⟩ (mulT10 ⟨5, 5⟩ ⟨20, 20⟩) = ⟨5, 5⟩ ∧
    mulT10 (mulT10 ⟨5, 5⟩ ⟨5, 5⟩) ⟨20, 20⟩ ≠ mulT10 ⟨5, 5⟩ (mulT10 ⟨5, 5⟩ ⟨20, 20⟩) := by
  decide

/-! ### 4. Pre-Operation RNS17 Magnitude Certification & CRT Uniqueness -/

def rns17Primes : List Nat :=
  [241, 229, 223, 211, 199, 193, 181, 163, 157, 151, 139, 127, 109, 103, 97, 79, 73]

def listProd : List Nat → Nat
  | [] => 1
  | p :: ps => p * listProd ps

def M17 : Nat := listProd rns17Primes

def rns17Residues (x : Nat) : List Nat :=
  rns17Primes.map (fun p => x % p)

inductive RnsDispatch
  | exactRns17
  | escalateMultiLimb
  | refuseResourceBound
  deriving DecidableEq, Repr

def certifyRns17Mul (a b : Nat) : RnsDispatch :=
  let prod := a * b
  if prod < M17 then .exactRns17
  else if prod < 2 ^ 256 then .escalateMultiLimb
  else .refuseResourceBound

private def allCoprimeList : List Nat → Bool
  | [] => true
  | p :: ps => ps.all (fun q => decide (Nat.gcd p q = 1)) && allCoprimeList ps

private theorem coprime_of_gcd_one {a b : Nat} (h : Nat.gcd a b = 1) : Nat.Coprime a b := h

private theorem coprime_prod_of_all {p : Nat} :
    ∀ (ps : List Nat), ps.all (fun q => decide (Nat.gcd p q = 1)) = true →
      Nat.Coprime p (listProd ps)
  | [], _ => Nat.coprime_one_right p
  | q :: qs, h => by
    simp only [List.all_cons, Bool.and_eq_true, decide_eq_true_eq] at h
    exact Nat.Coprime.mul_right (coprime_of_gcd_one h.1) (coprime_prod_of_all qs h.2)

private theorem dvd_listProd_of_all_dvd :
    ∀ (ps : List Nat) (d : Nat),
      allCoprimeList ps = true →
      (∀ p, p ∈ ps → p ∣ d) →
      listProd ps ∣ d
  | [], _, _, _ => Nat.one_dvd _
  | p :: ps, d, hcop, hdvd => by
    simp only [allCoprimeList, Bool.and_eq_true] at hcop
    have hp : p ∣ d := hdvd p (List.mem_cons_self ..)
    have hps : listProd ps ∣ d :=
      dvd_listProd_of_all_dvd ps d hcop.2 (fun q hq => hdvd q (List.mem_cons_of_mem p hq))
    have hcp : Nat.Coprime p (listProd ps) := coprime_prod_of_all ps hcop.1
    exact hcp.mul_dvd_of_dvd_of_dvd hp hps

private theorem rns17_pairwise_coprime : allCoprimeList rns17Primes = true := by decide

private theorem mod_eq_imp_dvd_sub {p x y : Nat} (hle : y ≤ x) (h : x % p = y % p) :
    p ∣ (x - y) := by
  have hx := Nat.div_add_mod x p
  have hy := Nat.div_add_mod y p
  have hle_div : y / p ≤ x / p := by
    by_cases hp : p = 0
    · subst hp; simp
    · exact Nat.div_le_div_right hle
  refine ⟨x / p - y / p, ?_⟩
  rw [Nat.mul_sub_left_distrib]
  omega

theorem rns17_crt_uniqueness (x y : Nat)
    (hx : x < M17) (hy : y < M17)
    (hres : rns17Residues x = rns17Residues y) :
    x = y := by
  have hall : ∀ p, p ∈ rns17Primes → x % p = y % p := by
    intro p hp
    have hmem : ∀ (l : List Nat), l.map (fun q => x % q) = l.map (fun q => y % q) →
        ∀ q, q ∈ l → x % q = y % q := by
      intro l
      induction l with
      | nil => intro _ _ hq; cases hq
      | cons a as ih =>
        intro hm q hq
        simp only [List.map_cons, List.cons.injEq] at hm
        cases hq with
        | head => exact hm.1
        | tail _ ht => exact ih hm.2 q ht
    exact hmem rns17Primes hres p hp
  cases Nat.le_total y x with
  | inl hyx =>
    have hdvd : M17 ∣ (x - y) :=
      dvd_listProd_of_all_dvd rns17Primes (x - y) rns17_pairwise_coprime
        (fun p hp => mod_eq_imp_dvd_sub hyx (hall p hp))
    rcases hdvd with ⟨k, hk⟩
    cases k with
    | zero => omega
    | succ k' =>
      have : M17 ≤ x - y := by
        rw [hk, Nat.mul_succ]; omega
      omega
  | inr hxy =>
    have hdvd : M17 ∣ (y - x) :=
      dvd_listProd_of_all_dvd rns17Primes (y - x) rns17_pairwise_coprime
        (fun p hp => mod_eq_imp_dvd_sub hxy (hall p hp).symm)
    rcases hdvd with ⟨k, hk⟩
    cases k with
    | zero => omega
    | succ k' =>
      have : M17 ≤ y - x := by
        rw [hk, Nat.mul_succ]; omega
      omega

theorem rns17_certify_exact_sound (a b : Nat)
    (hcert : certifyRns17Mul a b = .exactRns17) :
    (a * b) % M17 = a * b := by
  dsimp only [certifyRns17Mul] at hcert
  split at hcert
  · rename_i hlt
    exact Nat.mod_eq_of_lt hlt
  · split at hcert <;> cases hcert

theorem rns17_62bit_square_triggers_escalation :
    M17 = 7733871238033694865888826928552006131 ∧
    M17 ≤ (2 ^ 62) * (2 ^ 62) ∧
    certifyRns17Mul (2 ^ 62) (2 ^ 62) = .escalateMultiLimb ∧
    certifyRns17Mul (2 ^ 128) (2 ^ 128) = .refuseResourceBound := by
  decide

/-! ### 5. Versioned Exit-Code Adapter Preservation -/

inductive Om3Error
  | ok
  | errOverflow
  | errObserver
  | errRnsBound
  | errTamper
  deriving DecidableEq, Repr

inductive Adapter
  | om3Native
  | cortexV1
  | loomV1
  deriving DecidableEq, Repr

def mapExitCode (ad : Adapter) (e : Om3Error) : Nat :=
  match ad, e with
  | _, .ok          => 0
  | .om3Native, .errOverflow => 75
  | .cortexV1,  .errOverflow => 75
  | .loomV1,    .errOverflow => 66
  | _, .errObserver => 76
  | _, .errRnsBound => 77
  | _, .errTamper   => 61

theorem adapter_exit_code_mappings :
    mapExitCode .om3Native .errOverflow = 75 ∧
    mapExitCode .cortexV1  .errOverflow = 75 ∧
    mapExitCode .loomV1    .errOverflow = 66 ∧
    mapExitCode .om3Native .errObserver = 76 ∧
    mapExitCode .cortexV1  .errObserver = 76 ∧
    mapExitCode .loomV1    .errObserver = 76 ∧
    mapExitCode .om3Native .errRnsBound = 77 ∧
    mapExitCode .cortexV1  .errRnsBound = 77 ∧
    mapExitCode .loomV1    .errRnsBound = 77 := by
  decide

theorem adapter_exit_code_injective (ad : Adapter) (e1 e2 : Om3Error)
    (h : mapExitCode ad e1 = mapExitCode ad e2) : e1 = e2 := by
  cases ad <;> cases e1 <;> cases e2 <;> simp [mapExitCode] at h ⊢

theorem adapter_error_nonzero (ad : Adapter) (e : Om3Error) (hne : e ≠ .ok) :
    mapExitCode ad e ≠ 0 := by
  cases ad <;> cases e <;> simp [mapExitCode] at hne ⊢

/-! ### 6. Zero-Divisor Witness Recovery (Sedenion Cancellation vs True Zero) -/

def wZeroTrue : W4 := ⟨0, 0, 0, 0⟩
def wZeroDivisorCancelled : W4 := ⟨2, 2, 0, 0⟩

theorem zero_divisor_witness_recovers_cancellation :
    wZeroTrue.net = 0 ∧ wZeroDivisorCancelled.net = 0 ∧
    wZeroTrue.live ≠ wZeroDivisorCancelled.live ∧
    wZeroTrue.tension ≠ wZeroDivisorCancelled.tension := by
  decide

/-! ### 7. Broken-Model Negative Controls (6 Mandatory Controls) -/

-- Negative Control 1: Overflow bypass when a broken guard lets ObserverMask disable checks
def brokenMaskGatedPack (m : ObserverMask) (w : W4) : Bool :=
  if m.obsBounds then w.fitsPacked32 else true

theorem neg_ctrl_overflow_bypass :
    ¬ (∀ (m : ObserverMask) (w : W4),
      (w.p ≥ 512 ∨ w.n ≥ 512 ∨ w.ralg ≥ 2048 ∨ w.rtrunc ≥ 8) →
      brokenMaskGatedPack m w = false) := by
  intro h
  have h1 := h maskV12 ⟨512, 0, 0, 0⟩ (by decide)
  simp [brokenMaskGatedPack, maskV12] at h1

-- Negative Control 2: Observer conflation when v1.2 mask omits REJECTION & UNCERTAINTY
theorem neg_ctrl_observer_conflation :
    ¬ (∀ x y : W4, obsEq maskV12 x y →
      (x.net - (x.rtrunc : Int) > 0 ↔ y.net - (y.rtrunc : Int) > 0)) := by
  intro h
  have heq : obsEq maskV12 obsA obsB := observer_v13_separates_obsA_obsB.1
  have hiff := h obsA obsB heq
  have ha : obsA.net - (obsA.rtrunc : Int) > 0 := by decide
  have hb : ¬ (obsB.net - (obsB.rtrunc : Int) > 0) := by decide
  exact hb (hiff.mp ha)

-- Negative Control 3: Interval reassociation fails for outward-rounded tenths
theorem neg_ctrl_interval_reassociation :
    ¬ (∀ x y z : Interval10, mulT10 (mulT10 x y) z = mulT10 x (mulT10 y z)) := by
  intro h
  have h1 := h ⟨5, 5⟩ ⟨5, 5⟩ ⟨20, 20⟩
  have hneq : mulT10 (mulT10 ⟨5, 5⟩ ⟨5, 5⟩) ⟨20, 20⟩ ≠ mulT10 ⟨5, 5⟩ (mulT10 ⟨5, 5⟩ ⟨20, 20⟩) := by
    decide
  exact hneq h1

-- Negative Control 4: Uncertified RNS17 product wraps modulo M17 for 62-bit inputs
theorem neg_ctrl_rns17_wraparound :
    ¬ (∀ a b : Nat, a ≤ 2 ^ 62 → b ≤ 2 ^ 62 → (a * b) % M17 = a * b) := by
  intro h
  have h1 := h (2 ^ 62) (2 ^ 62) (Nat.le_refl _) (Nat.le_refl _)
  have hneq : ((2 ^ 62) * (2 ^ 62)) % M17 ≠ (2 ^ 62) * (2 ^ 62) := by decide
  exact hneq h1

-- Negative Control 5: Net-only scalar zero detector conflates true zero with zero-divisor cancellation
theorem neg_ctrl_zero_divisor_cancellation_confusion :
    ¬ (∀ x y : W4, x.net = y.net → x.live = y.live) := by
  intro h
  have h1 := h wZeroTrue wZeroDivisorCancelled (by decide)
  have hneq : wZeroTrue.live ≠ wZeroDivisorCancelled.live := by decide
  exact hneq h1

-- Negative Control 6: Broken adapter colliding errOverflow and errObserver onto code 75
def brokenCollidingAdapter (e : Om3Error) : Nat :=
  match e with
  | .ok => 0
  | .errOverflow => 75
  | .errObserver => 75
  | .errRnsBound => 77
  | .errTamper   => 61

theorem neg_ctrl_adapter_collision :
    ¬ (∀ e1 e2 : Om3Error, brokenCollidingAdapter e1 = brokenCollidingAdapter e2 → e1 = e2) := by
  intro h
  have h1 := h .errOverflow .errObserver rfl
  cases h1

#print axioms w4_add_comm
#print axioms w4_add_assoc
#print axioms w4_add_zero_right
#print axioms w4_add_total
#print axioms w4_add_net
#print axioms w4_mul_total
#print axioms w4_mul_three_channel_compat
#print axioms w4_uncertainty_product_enclosure
#print axioms observer_mask_monotone
#print axioms observer_v13_separates_obsA_obsB
#print axioms observer_safety_non_bypassable
#print axioms outward_interval_enclosure_preserving
#print axioms outward_interval_well_formed
#print axioms outward_interval_descriptor_separates_assoc
#print axioms rns17_crt_uniqueness
#print axioms rns17_certify_exact_sound
#print axioms rns17_62bit_square_triggers_escalation
#print axioms adapter_exit_code_mappings
#print axioms adapter_exit_code_injective
#print axioms adapter_error_nonzero
#print axioms zero_divisor_witness_recovers_cancellation
#print axioms neg_ctrl_overflow_bypass
#print axioms neg_ctrl_observer_conflation
#print axioms neg_ctrl_interval_reassociation
#print axioms neg_ctrl_rns17_wraparound
#print axioms neg_ctrl_zero_divisor_cancellation_confusion
#print axioms neg_ctrl_adapter_collision

end OmegaOm3.M1
