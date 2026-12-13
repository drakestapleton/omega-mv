/-
  BoolDistPortable.lean -- Milestone 6 First Portable Capability (Realization 1: Formal Proof)
  Model-to-system link:
    Capability spec: /home/drakestapleton/omega-mv/docs/evidence/om4-m6/bool_dist.om4cap
    Realization 2 & 3 (Pure OM-2 + Analytical Zero-Gradient Threshold Circuit):
      /home/drakestapleton/omega-mv/seed/ng/om4/cap_bool_dist.om
    Realization 4 (Open Verilog RTL):
      /home/drakestapleton/omega-mv/rtl/bool_dist_cap.v
  Audit requirements:
    No holes, no compiler-trusted decision procedures, standard core axioms only,
    #print axioms for every theorem, >= 5 broken-model negative controls named neg_ctrl_*.
-/

namespace OmegaOm4.M6

/-! ### 1. Exact Boolean and Arbitrary-Width BitVec Distributive Equivalence -/

def boolDistLhs (a b m : Bool) : Bool := (a ^^ b) && m
def boolDistRhs (a b m : Bool) : Bool := (a && m) ^^ (b && m)
def boolDistNeg (a b m : Bool) : Bool := a ^^ (b && m)

theorem bool_dist_equiv (a b m : Bool) :
    boolDistLhs a b m = boolDistRhs a b m := by
  cases a <;> cases b <;> cases m <;> rfl

theorem bitvec_dist_equiv_any_width (w : Nat) (a b m : BitVec w) :
    ((a ^^^ b) &&& m) = ((a &&& m) ^^^ (b &&& m)) := by
  apply BitVec.eq_of_getLsbD_eq
  intro i _
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_xor]
  exact bool_dist_equiv (a.getLsbD i) (b.getLsbD i) (m.getLsbD i)

theorem bitvec8_dist_equiv (a b m : BitVec 8) :
    ((a ^^^ b) &&& m) = ((a &&& m) ^^^ (b &&& m)) :=
  bitvec_dist_equiv_any_width 8 a b m

theorem bitvec64_dist_equiv (a b m : BitVec 64) :
    ((a ^^^ b) &&& m) = ((a &&& m) ^^^ (b &&& m)) :=
  bitvec_dist_equiv_any_width 64 a b m

/-! ### 2. Realization 3: Analytical 2-Layer Integer ReLU/Threshold Neural Circuit -/

def intRelu (x : Int) : Int := if x > 0 then x else 0
def b2i (b : Bool) : Int := if b then 1 else 0

-- Zero-gradient analytical 2-layer threshold circuit:
--   h1 = relu(a - b + m - 1), h2 = relu(b - a + m - 1), y = h1 + h2
def neuralBoolDist (a b m : Bool) : Int :=
  intRelu (b2i a - b2i b + b2i m - 1) + intRelu (b2i b - b2i a + b2i m - 1)

theorem neural_circuit_matches_bool_dist (a b m : Bool) :
    neuralBoolDist a b m = b2i (boolDistLhs a b m) := by
  cases a <;> cases b <;> cases m <;> rfl

theorem neural_circuit_matches_rhs (a b m : Bool) :
    neuralBoolDist a b m = b2i (boolDistRhs a b m) := by
  rw [neural_circuit_matches_bool_dist, bool_dist_equiv]

/-! ### 3. Unseen Structural Generalization: Nested 3-Input Distributive Equivalence -/

def boolDistNestedLhs (a b c m : Bool) : Bool := ((a ^^ b) ^^ c) && m
def boolDistNestedRhs (a b c m : Bool) : Bool := ((a && m) ^^ (b && m)) ^^ (c && m)

theorem bool_dist_nested_3input (a b c m : Bool) :
    boolDistNestedLhs a b c m = boolDistNestedRhs a b c m := by
  cases a <;> cases b <;> cases c <;> cases m <;> rfl

theorem bitvec_dist_nested_3input (w : Nat) (a b c m : BitVec w) :
    (((a ^^^ b) ^^^ c) &&& m) = (((a &&& m) ^^^ (b &&& m)) ^^^ (c &&& m)) := by
  apply BitVec.eq_of_getLsbD_eq
  intro i _
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_xor]
  exact bool_dist_nested_3input (a.getLsbD i) (b.getLsbD i) (c.getLsbD i) (m.getLsbD i)

/-! ### 4. Distinguishing Negative Refutation -/

theorem distinguishing_negative_witness :
    boolDistLhs true false false ≠ boolDistNeg true false false ∧
    ∃ a b m : Bool, boolDistLhs a b m ≠ boolDistNeg a b m := by
  refine ⟨by decide, true, false, false, by decide⟩

/-! ### 5. Disconnected OM4C01 Reconstruction Guard Model -/

structure PortableCapPacket where
  magic       : Nat -- 0x4f4d34433031 ("OM4C01")
  semanticId  : Nat
  payloadHash : Nat
  checksum    : Nat
  deriving DecidableEq, Repr

def om4cMagic : Nat := 0x4f4d34433031

def capChecksum (magic semId payloadHash : Nat) : Nat :=
  magic * 131 + semId * 17 + payloadHash * 31

def mkPortableCapPacket (semId payloadHash : Nat) : PortableCapPacket :=
  ⟨om4cMagic, semId, payloadHash, capChecksum om4cMagic semId payloadHash⟩

def reconstructAllowed (pkt : PortableCapPacket) : Bool :=
  decide (pkt.magic = om4cMagic ∧
          pkt.checksum = capChecksum pkt.magic pkt.semanticId pkt.payloadHash)

theorem valid_portable_packet_allows_reconstruct (semId payloadHash : Nat) :
    reconstructAllowed (mkPortableCapPacket semId payloadHash) = true := by
  simp [reconstructAllowed, mkPortableCapPacket]

/-! ### 6. Broken-Model Negative Controls (5 Mandatory Controls) -/

-- Negative Control 1: Distinguishing associativity error a XOR (b AND m) is refuted
theorem neg_ctrl_distinguishing_assoc_error_refuted :
    ¬ (∀ a b m : Bool, boolDistLhs a b m = boolDistNeg a b m) := by
  intro h
  have h1 := h true false false
  cases h1

-- Negative Control 2: Broken neural threshold bias (0 instead of -1) fails equivalence
def brokenNeuralBias0 (a b m : Bool) : Int :=
  intRelu (b2i a - b2i b + b2i m) + intRelu (b2i b - b2i a + b2i m)

theorem neg_ctrl_broken_neural_bias_fails :
    ¬ (∀ a b m : Bool, brokenNeuralBias0 a b m = b2i (boolDistLhs a b m)) := by
  intro h
  have h1 := h true false false
  have hneq : brokenNeuralBias0 true false false ≠ b2i (boolDistLhs true false false) := by decide
  exact hneq h1

-- Negative Control 3: Confusing OR with XOR under AND-masking fails at (true, true, true)
theorem neg_ctrl_or_not_xor_dist_confusion :
    ¬ (∀ a b m : Bool, ((a || b) && m) = boolDistLhs a b m) := by
  intro h
  have h1 := h true true true
  cases h1

-- Negative Control 4: Tampered OM4C01 packet checksum refuses disconnected reconstruction
theorem neg_ctrl_tampered_om4c01_reconstruct_refused (semId payloadHash : Nat) :
    let valid := mkPortableCapPacket semId payloadHash
    let tampered : PortableCapPacket := { valid with checksum := valid.checksum ^^^ 1 }
    reconstructAllowed tampered = false := by
  simp only [reconstructAllowed, mkPortableCapPacket, decide_eq_false_iff_not]
  intro h
  have hchk := h.2
  have hneq : ∀ k : Nat, (k ^^^ 1) ≠ k := by
    intro k hk
    have h0 := congrArg (fun x => x % 2) hk
    have hxor : (k ^^^ 1) % 2 = (k % 2 + 1) % 2 := by
      have hb := Nat.testBit_xor k 1 0
      simp only [Nat.testBit_zero] at hb
      by_cases hmod : k % 2 = 1 <;> simp_all <;> omega
    omega
  exact hneq _ hchk

-- Negative Control 5: Finite 8-input slice agreement does NOT prove unseen 4-input generalization
def memorizedSliceOnly (a b c m : Bool) : Bool :=
  if !c then boolDistLhs a b m else false

theorem neg_ctrl_finite_check_does_not_prove_unseen_arity :
    (∀ a b m : Bool, memorizedSliceOnly a b false m = boolDistNestedLhs a b false m) ∧
    ¬ (∀ a b c m : Bool, memorizedSliceOnly a b c m = boolDistNestedLhs a b c m) := by
  refine ⟨?_, ?_⟩
  · intro a b m
    cases a <;> cases b <;> cases m <;> rfl
  · intro h
    have h1 := h false false true true
    cases h1

#print axioms bool_dist_equiv
#print axioms bitvec_dist_equiv_any_width
#print axioms bitvec8_dist_equiv
#print axioms bitvec64_dist_equiv
#print axioms neural_circuit_matches_bool_dist
#print axioms neural_circuit_matches_rhs
#print axioms bool_dist_nested_3input
#print axioms bitvec_dist_nested_3input
#print axioms distinguishing_negative_witness
#print axioms valid_portable_packet_allows_reconstruct
#print axioms neg_ctrl_distinguishing_assoc_error_refuted
#print axioms neg_ctrl_broken_neural_bias_fails
#print axioms neg_ctrl_or_not_xor_dist_confusion
#print axioms neg_ctrl_tampered_om4c01_reconstruct_refused
#print axioms neg_ctrl_finite_check_does_not_prove_unseen_arity

end OmegaOm4.M6
