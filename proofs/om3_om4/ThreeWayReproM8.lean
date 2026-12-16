/-
  ThreeWayReproM8.lean -- Milestone 8 Three-Way Reproduction, Cost Selection & RTL Trap Proofs
  Model-to-system link:
    Pure OM-2 cost selector: /home/drakestapleton/omega-mv/seed/ng/om3/cost_select.om
    Open Verilog-2001 Witness Core RTL: /home/drakestapleton/omega-mv/rtl/witness_core.v
    Three-way matrix: /home/drakestapleton/omega-mv/docs/evidence/om3-m8/M8_THREE_WAY_MATRIX.tsv
  Audit requirements:
    No holes, no compiler-trusted decision procedures, standard core axioms only,
    #print axioms for every theorem, >= 5 broken-model negative controls named neg_ctrl_*.
-/

namespace OmegaOm3.M8

/-! ### 1. Verified Cost-Model Selector: Admissibility & Optimality -/

structure Candidate where
  targetId     : Nat
  cost         : Nat
  obsPreserved : Bool
  boundsOk     : Bool
  deriving DecidableEq, Repr

def admissible (c : Candidate) : Bool :=
  c.obsPreserved && c.boundsOk

def pickBetter (acc : Option Candidate) (c : Candidate) : Option Candidate :=
  if admissible c then
    match acc with
    | none => some c
    | some b => if c.cost < b.cost then some c else some b
  else
    acc

def selectBestAux (acc : Option Candidate) : List Candidate → Option Candidate
  | [] => acc
  | c :: cs => selectBestAux (pickBetter acc c) cs

def selectBest (cs : List Candidate) : Option Candidate :=
  selectBestAux none cs

private theorem selectBestAux_admissible (acc : Option Candidate) (cs : List Candidate)
    (best : Candidate)
    (hacc : ∀ a, acc = some a → admissible a = true)
    (hres : selectBestAux acc cs = some best) :
    admissible best = true := by
  induction cs generalizing acc with
  | nil =>
    simp only [selectBestAux] at hres
    exact hacc best hres
  | cons c cs ih =>
    simp only [selectBestAux] at hres
    apply ih (pickBetter acc c) _ hres
    intro a ha
    unfold pickBetter at ha
    split at ha
    · rename_i hadm
      cases acc with
      | none =>
        simp only [Option.some.injEq] at ha
        subst ha; exact hadm
      | some b =>
        dsimp only at ha
        split at ha
        · simp only [Option.some.injEq] at ha; subst ha; exact hadm
        · simp only [Option.some.injEq] at ha; subst ha; exact hacc b rfl
    · exact hacc a ha

private theorem selectBestAux_mem (acc : Option Candidate) (cs : List Candidate)
    (best : Candidate)
    (hres : selectBestAux acc cs = some best) :
    acc = some best ∨ best ∈ cs := by
  induction cs generalizing acc with
  | nil =>
    simp only [selectBestAux] at hres
    exact Or.inl hres
  | cons c cs ih =>
    simp only [selectBestAux] at hres
    rcases ih (pickBetter acc c) hres with hpick | htail
    · unfold pickBetter at hpick
      split at hpick
      · cases acc with
        | none =>
          simp only [Option.some.injEq] at hpick
          subst hpick
          exact Or.inr (List.mem_cons_self ..)
        | some b =>
          dsimp only at hpick
          split at hpick
          · simp only [Option.some.injEq] at hpick
            subst hpick
            exact Or.inr (List.mem_cons_self ..)
          · simp only [Option.some.injEq] at hpick
            subst hpick
            exact Or.inl rfl
      · exact Or.inl hpick
    · exact Or.inr (List.mem_cons_of_mem c htail)

private theorem selectBestAux_cost_le_acc (acc : Option Candidate) (cs : List Candidate)
    (a best : Candidate)
    (hacc : acc = some a)
    (hres : selectBestAux acc cs = some best) :
    best.cost ≤ a.cost := by
  induction cs generalizing acc a with
  | nil =>
    simp only [selectBestAux] at hres
    rw [hacc, Option.some.injEq] at hres
    subst hres
    exact Nat.le_refl _
  | cons c cs ih =>
    simp only [selectBestAux] at hres
    subst hacc
    unfold pickBetter at hres
    split at hres
    · dsimp only at hres
      split at hres
      · rename_i hlt
        have h1 := ih (some c) c rfl hres
        omega
      · exact ih (some a) a rfl hres
    · exact ih (some a) a rfl hres

private theorem selectBestAux_optimal (acc : Option Candidate) (cs : List Candidate)
    (best : Candidate)
    (hres : selectBestAux acc cs = some best) :
    ∀ c, c ∈ cs → admissible c = true → best.cost ≤ c.cost := by
  induction cs generalizing acc with
  | nil => intro _ hc; cases hc
  | cons x xs ih =>
    simp only [selectBestAux] at hres
    intro c hc hadm
    cases hc with
    | head =>
      have hpick : ∃ b, pickBetter acc x = some b ∧ b.cost ≤ x.cost := by
        unfold pickBetter
        simp only [hadm, ↓reduceIte]
        cases acc with
        | none => exact ⟨x, rfl, Nat.le_refl _⟩
        | some a =>
          dsimp only
          split
          · exact ⟨x, rfl, Nat.le_refl _⟩
          · rename_i hnotlt
            exact ⟨a, rfl, by omega⟩
      rcases hpick with ⟨b, hb, hble⟩
      have hbest := selectBestAux_cost_le_acc (pickBetter acc x) xs b best hb hres
      omega
    | tail _ hmem =>
      exact ih (pickBetter acc x) hres c hmem hadm

private theorem selectBestAux_none_implies_all_inadm (acc : Option Candidate) (cs : List Candidate)
    (hres : selectBestAux acc cs = none) :
    acc = none ∧ ∀ c, c ∈ cs → admissible c = false := by
  induction cs generalizing acc with
  | nil =>
    simp only [selectBestAux] at hres
    exact ⟨hres, fun _ hc => by cases hc⟩
  | cons x xs ih =>
    simp only [selectBestAux] at hres
    rcases ih (pickBetter acc x) hres with ⟨hpickNone, htail⟩
    have hxFalse : admissible x = false := by
      cases hx : admissible x with
      | false => rfl
      | true =>
        unfold pickBetter at hpickNone
        simp only [hx, ↓reduceIte] at hpickNone
        cases acc with
        | none => cases hpickNone
        | some a =>
          dsimp only at hpickNone
          split at hpickNone <;> cases hpickNone
    have haccNone : acc = none := by
      unfold pickBetter at hpickNone
      simp only [hxFalse, Bool.false_eq_true, ↓reduceIte] at hpickNone
      exact hpickNone
    refine ⟨haccNone, fun c hc => ?_⟩
    cases hc with
    | head => exact hxFalse
    | tail _ hmem => exact htail c hmem

theorem selectBest_admissible (cs : List Candidate) (best : Candidate)
    (h : selectBest cs = some best) :
    best ∈ cs ∧ best.obsPreserved = true ∧ best.boundsOk = true := by
  have hadm : admissible best = true :=
    selectBestAux_admissible none cs best (fun _ ha => by cases ha) h
  have hmem : best ∈ cs := by
    rcases selectBestAux_mem none cs best h with hnone | hm
    · cases hnone
    · exact hm
  simp only [admissible, Bool.and_eq_true] at hadm
  exact ⟨hmem, hadm.1, hadm.2⟩

theorem selectBest_optimal (cs : List Candidate) (best : Candidate)
    (h : selectBest cs = some best) :
    ∀ c, c ∈ cs → c.obsPreserved = true → c.boundsOk = true → best.cost ≤ c.cost := by
  intro c hmem hobs hbnd
  have hadm : admissible c = true := by simp [admissible, hobs, hbnd]
  exact selectBestAux_optimal none cs best h c hmem hadm

theorem selectBest_none_iff_no_admissible (cs : List Candidate) :
    selectBest cs = none ↔ ∀ c, c ∈ cs → admissible c = false := by
  constructor
  · intro h
    exact (selectBestAux_none_implies_all_inadm none cs h).2
  · intro hall
    have haux : ∀ l : List Candidate, (∀ c, c ∈ l → admissible c = false) → selectBestAux none l = none := by
      intro l
      induction l with
      | nil => intro _; rfl
      | cons x xs ih =>
        intro hl
        have hx : admissible x = false := hl x (List.mem_cons_self ..)
        simp only [selectBestAux, pickBetter, hx, Bool.false_eq_true, ↓reduceIte]
        exact ih (fun c hc => hl c (List.mem_cons_of_mem x hc))
    exact haux cs hall

/-! ### 2. Cross-Target Canonical Wire Invariance -/

structure W4 where
  p : Nat
  n : Nat
  ralg : Nat
  rtrunc : Nat
  deriving DecidableEq, Repr

structure TargetOutput where
  execDigest : Nat
  payload    : W4
  obsMask    : Nat
  deriving DecidableEq, Repr

def canonicalWireDigest (o : TargetOutput) : Nat :=
  0x4f4d574e3031 * 131 + o.payload.p * 17 + o.payload.n * 31 +
  o.payload.ralg * 53 + o.payload.rtrunc * 71 + o.obsMask * 97

theorem cross_target_wire_invariant (a b : TargetOutput)
    (hp : a.payload = b.payload) (hm : a.obsMask = b.obsMask) :
    canonicalWireDigest a = canonicalWireDigest b := by
  simp only [canonicalWireDigest, hp, hm]

theorem distinct_binaries_identical_wire :
    let sparkOut : TargetOutput := ⟨0x1111, ⟨7, 3, 2, 5⟩, 0xFF⟩
    let macOut   : TargetOutput := ⟨0x2222, ⟨7, 3, 2, 5⟩, 0xFF⟩
    sparkOut.execDigest ≠ macOut.execDigest ∧
    canonicalWireDigest sparkOut = canonicalWireDigest macOut := by
  decide

/-! ### 3. 1-Cycle RTL Witness ALU Trap Specification Soundness -/

inductive RtlOp
  | opAdd
  | opMulPos
  | opMulNeg
  | opMulZero
  | opPack32
  | opSignCheck
  deriving DecidableEq, Repr

structure RtlResult where
  trapValid : Bool
  trapCode  : Nat
  certPos   : Bool
  deriving DecidableEq, Repr

def rtlEval (op : RtlOp) (w : W4) (obsMask : Nat) : RtlResult :=
  match op with
  | .opPack32 =>
    if w.p > 511 ∨ w.n > 511 ∨ w.ralg > 2047 ∨ w.rtrunc > 7 then
      ⟨true, 75, false⟩
    else
      ⟨false, 0, false⟩
  | .opSignCheck =>
    let hasRejUnc := (obsMask &&& 0x30) == 0x30
    let signLo : Int := (w.p : Int) - (w.n : Int) - (w.rtrunc : Int)
    if !hasRejUnc ∨ signLo ≤ 0 then
      ⟨true, 76, false⟩
    else
      ⟨false, 0, true⟩
  | _ => ⟨false, 0, false⟩

theorem rtl_pack32_overflow_traps_75 (w : W4) (obsMask : Nat)
    (hov : w.p > 511 ∨ w.n > 511 ∨ w.ralg > 2047 ∨ w.rtrunc > 7) :
    rtlEval .opPack32 w obsMask = ⟨true, 75, false⟩ := by
  simp [rtlEval, hov]

theorem rtl_pack32_valid_365_365_729_no_trap :
    rtlEval .opPack32 ⟨365, 365, 729, 0⟩ 0xFF = ⟨false, 0, false⟩ := by
  decide

theorem rtl_sign_check_obsA_passes_obsB_traps_76 :
    rtlEval .opSignCheck ⟨1, 0, 2, 0⟩ 0xFF = ⟨false, 0, true⟩ ∧
    rtlEval .opSignCheck ⟨1, 0, 0, 2⟩ 0xFF = ⟨true, 76, false⟩ ∧
    rtlEval .opSignCheck ⟨1, 0, 2, 0⟩ 0x0F = ⟨true, 76, false⟩ := by
  decide

/-! ### 4. Target-Tier Separation Law -/

inductive TargetTier
  | rtlSim
  | openSynth
  | sparkCpu
  | macArm64
  | hardwareQualifiedSilicon
  deriving DecidableEq, Repr

def isHardwareQualifiedSilicon : TargetTier → Bool
  | .hardwareQualifiedSilicon => true
  | _ => false

theorem target_tier_separation_law :
    TargetTier.rtlSim ≠ TargetTier.hardwareQualifiedSilicon ∧
    TargetTier.openSynth ≠ TargetTier.hardwareQualifiedSilicon ∧
    isHardwareQualifiedSilicon .rtlSim = false ∧
    isHardwareQualifiedSilicon .openSynth = false ∧
    isHardwareQualifiedSilicon .hardwareQualifiedSilicon = true := by
  decide

/-! ### 5. Broken-Model Negative Controls (5 Mandatory Controls) -/

-- Negative Control 1: Faster unsafe candidate (cost=10, obsPreserved=false) is rejected
def candUnsafeFast : Candidate := ⟨1, 10, false, true⟩
def candSafeSlower : Candidate := ⟨2, 50, true, true⟩

theorem neg_ctrl_faster_unsafe_candidate_rejected :
    selectBest [candUnsafeFast, candSafeSlower] = some candSafeSlower ∧
    selectBest [candUnsafeFast, candSafeSlower] ≠ some candUnsafeFast := by
  decide

-- Negative Control 2: 1-bit flip on canonical wire digest breaks parity for ALL digests
theorem neg_ctrl_wire_bitflip_breaks_parity (d : Nat) :
    (d ^^^ 1) ≠ d := by
  intro hk
  have h0 := congrArg (fun x => x % 2) hk
  have hxor : (d ^^^ 1) % 2 = (d % 2 + 1) % 2 := by
    have hb := Nat.testBit_xor d 1 0
    simp only [Nat.testBit_zero] at hb
    by_cases hmod : d % 2 = 1 <;> simp_all <;> omega
  omega

-- Negative Control 3: RTL simulation and open synthesis are never silicon-qualified
def brokenTierConflatesRtl : TargetTier → Bool
  | .rtlSim => true
  | .openSynth => true
  | .hardwareQualifiedSilicon => true
  | _ => false

theorem neg_ctrl_rtl_sim_not_silicon_qualified :
    isHardwareQualifiedSilicon .rtlSim = false ∧
    isHardwareQualifiedSilicon .openSynth = false ∧
    brokenTierConflatesRtl .rtlSim ≠ isHardwareQualifiedSilicon .rtlSim := by
  decide

-- Negative Control 4: RTL packed32 overflow at P=512 and double-unit (730,728) MUST trap 75
def brokenRtlPack10Bit (w : W4) : RtlResult :=
  if w.p > 1023 ∨ w.n > 1023 ∨ w.ralg > 2047 ∨ w.rtrunc > 7 then
    ⟨true, 75, false⟩
  else
    ⟨false, 0, false⟩

theorem neg_ctrl_rtl_overflow_512_must_trap75 :
    rtlEval .opPack32 ⟨512, 0, 0, 0⟩ 0xFF = ⟨true, 75, false⟩ ∧
    rtlEval .opPack32 ⟨730, 728, 0, 0⟩ 0xFF = ⟨true, 75, false⟩ ∧
    brokenRtlPack10Bit ⟨512, 0, 0, 0⟩ ≠ ⟨true, 75, false⟩ := by
  decide

-- Negative Control 5: Empty admissible set abstains (returns none, never selects unsafe candidate)
theorem neg_ctrl_empty_admissible_set_abstains :
    selectBest [] = none ∧
    selectBest [⟨1, 5, false, true⟩, ⟨2, 8, true, false⟩] = none := by
  decide

#print axioms selectBest_admissible
#print axioms selectBest_optimal
#print axioms selectBest_none_iff_no_admissible
#print axioms cross_target_wire_invariant
#print axioms distinct_binaries_identical_wire
#print axioms rtl_pack32_overflow_traps_75
#print axioms rtl_pack32_valid_365_365_729_no_trap
#print axioms rtl_sign_check_obsA_passes_obsB_traps_76
#print axioms target_tier_separation_law
#print axioms neg_ctrl_faster_unsafe_candidate_rejected
#print axioms neg_ctrl_wire_bitflip_breaks_parity
#print axioms neg_ctrl_rtl_sim_not_silicon_qualified
#print axioms neg_ctrl_rtl_overflow_512_must_trap75
#print axioms neg_ctrl_empty_admissible_set_abstains

end OmegaOm3.M8
