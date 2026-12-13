/-
  Om4CapabilityLaw.lean -- Milestone 5 OM-4 Capability Language Formal Laws (omega.profile.4)
  Model-to-system link:
    Specification: /home/drakestapleton/omega-mv/spec/omegese-om4.md
    Pure OM-2 implementations:
      /home/drakestapleton/omega-mv/seed/ng/om4/cap_check.om
      /home/drakestapleton/omega-mv/seed/ng/om4/cap_exec.om
  Audit requirements:
    No holes, no compiler-trusted decision procedures, standard core axioms only,
    #print axioms for every theorem, >= 6 broken-model negative controls named neg_ctrl_*.
-/

namespace OmegaOm4.M5

/-! ### 1. OM-4 Schema Completeness: 10 Core Objects & 14 Mandatory Capability Fields -/

inductive CoreObjectKind
  | concept
  | relation
  | capability
  | mechanism
  | context
  | observation
  | composition
  | invariant
  | evidence
  | identity
  deriving DecidableEq, Repr

def allCoreObjects : List CoreObjectKind :=
  [.concept, .relation, .capability, .mechanism, .context,
   .observation, .composition, .invariant, .evidence, .identity]

inductive CapField
  | semanticId
  | mathSpec
  | ioTypes
  | operatingDomain
  | preconditions
  | requiredObs8
  | protectedInvariants
  | dependencies
  | compatibleRealizations
  | provenance
  | evidenceRecord
  | numericalContract
  | resourceReqs
  | reconstructionSpec
  deriving DecidableEq, Repr

def allMandatoryFields : List CapField :=
  [.semanticId, .mathSpec, .ioTypes, .operatingDomain, .preconditions,
   .requiredObs8, .protectedInvariants, .dependencies, .compatibleRealizations,
   .provenance, .evidenceRecord, .numericalContract, .resourceReqs, .reconstructionSpec]

structure CapRecord where
  present : CapField → Bool

def validateSchema (r : CapRecord) : Bool :=
  allMandatoryFields.all r.present

theorem om4_ten_core_objects_complete :
    allCoreObjects.length = 10 ∧ ∀ o : CoreObjectKind, o ∈ allCoreObjects := by
  refine ⟨by decide, ?_⟩
  intro o
  cases o <;> simp [allCoreObjects]

theorem om4_fourteen_mandatory_fields_complete :
    allMandatoryFields.length = 14 ∧ ∀ f : CapField, f ∈ allMandatoryFields := by
  refine ⟨by decide, ?_⟩
  intro f
  cases f <;> simp [allMandatoryFields]

theorem schema_valid_iff_all_14_present (r : CapRecord) :
    validateSchema r = true ↔ ∀ f : CapField, r.present f = true := by
  simp only [validateSchema, List.all_eq_true]
  constructor
  · intro h f
    exact h f (om4_fourteen_mandatory_fields_complete.2 f)
  · intro h f _
    exact h f

theorem schema_missing_any_field_fails (r : CapRecord)
    (hmiss : ∃ f : CapField, r.present f = false) :
    validateSchema r = false := by
  rcases hmiss with ⟨f, hf⟩
  cases hv : validateSchema r with
  | false => rfl
  | true =>
    have hall := (schema_valid_iff_all_14_present r).mp hv f
    rw [hf] at hall
    cases hall

/-! ### 2. Epistemic Non-Promotion Law & Tested-Domain Restriction -/

inductive EvidenceTier
  | unchecked
  | empirical
  | formallyProved
  deriving DecidableEq, Repr

inductive ClaimTier
  | empiricalClaim
  | formallyProvedClaim
  deriving DecidableEq, Repr

def evidenceAdmitsClaim (ev : EvidenceTier) (cl : ClaimTier) : Bool :=
  match ev, cl with
  | .formallyProved, _ => true
  | .empirical, .empiricalClaim => true
  | .empirical, .formallyProvedClaim => false
  | .unchecked, _ => false

theorem epistemic_non_promotion_law :
    evidenceAdmitsClaim .empirical .formallyProvedClaim = false ∧
    evidenceAdmitsClaim .unchecked .empiricalClaim = false ∧
    evidenceAdmitsClaim .unchecked .formallyProvedClaim = false ∧
    evidenceAdmitsClaim .formallyProved .formallyProvedClaim = true := by
  decide

def empiricalCertifiesPoint {α : Type} [DecidableEq α] (dTested : List α) (x : α) : Bool :=
  decide (x ∈ dTested)

theorem empirical_cannot_certify_untested_point {α : Type} [DecidableEq α]
    (dTested : List α) (x : α) (hout : x ∉ dTested) :
    empiricalCertifiesPoint dTested x = false := by
  simp [empiricalCertifiesPoint, hout]

/-! ### 3. Strict 4-Axis Retention Separation -/

inductive RetentionAxis
  | aggregate
  | individual
  | behavioral
  | reconstruction
  deriving DecidableEq, Repr

def listSum : List Nat → Nat
  | [] => 0
  | x :: xs => x + listSum xs

def passScore {α : Type} (dProt : List α) (pred : α → Bool) : Nat :=
  listSum (dProt.map (fun x => if pred x then 1 else 0))

def indivRetained {α : Type} (dProt : List α) (parent cand : α → Bool) : Prop :=
  ∀ x, x ∈ dProt → parent x = true → cand x = true

theorem individual_retention_implies_aggregate_nonregression {α : Type}
    (dProt : List α) (parent cand : α → Bool)
    (hret : indivRetained dProt parent cand) :
    passScore dProt cand ≥ passScore dProt parent := by
  induction dProt with
  | nil => simp [passScore, listSum]
  | cons x xs ih =>
    have hx : parent x = true → cand x = true := hret x (List.mem_cons_self ..)
    have hxs : indivRetained xs parent cand :=
      fun y hy => hret y (List.mem_cons_of_mem x hy)
    have htail := ih hxs
    simp only [passScore, List.map_cons, listSum] at htail ⊢
    cases hp : parent x
    · cases hc : cand x <;> simp <;> omega
    · have hc : cand x = true := hx hp
      simp [hc]; omega

def parentTwoTask (x : Nat) : Bool := x == 0
def candTwoTask (x : Nat) : Bool := x == 1

theorem aggregate_nonregression_does_not_imply_individual_retention :
    passScore [0, 1] candTwoTask = 1 ∧
    passScore [0, 1] parentTwoTask = 1 ∧
    passScore [0, 1] candTwoTask ≥ passScore [0, 1] parentTwoTask ∧
    ¬ indivRetained [0, 1] parentTwoTask candTwoTask := by
  refine ⟨by decide, by decide, by decide, ?_⟩
  intro h
  have h0 := h 0 (by decide) (by decide)
  have hfalse : candTwoTask 0 = false := by decide
  rw [hfalse] at h0
  cases h0

/-! ### 4. Receiver Non-Self-Certification & OM4C01 Envelope Integrity -/

structure CapProposal where
  semanticId         : Nat
  proposerSelfAccept : Bool
  payloadHash        : Nat
  deriving DecidableEq, Repr

def receiverAccept (_p : CapProposal) (independentVerifyOk : Bool) : Bool :=
  independentVerifyOk

theorem receiver_non_self_certification (p : CapProposal) :
    receiverAccept p false = false := by
  rfl

structure Om4cEnvelope where
  magic          : Nat -- 0x4f4d34433031 ("OM4C01")
  semanticId     : Nat
  obsMask8       : Nat
  evidenceTier   : EvidenceTier
  retentionFlags : Nat
  proofDigest    : Nat
  checksum       : Nat
  deriving DecidableEq, Repr

def om4cMagic : Nat := 0x4f4d34433031

def tierCode : EvidenceTier → Nat
  | .unchecked      => 0
  | .empirical      => 1
  | .formallyProved => 2

def computeOm4cChecksum (magic semId obsMask evTier retFlags proofDig : Nat) : Nat :=
  magic * 131 + semId * 17 + obsMask * 31 + evTier * 53 + retFlags * 71 + proofDig * 97

def mkValidOm4cEnvelope (semId obsMask : Nat) (ev : EvidenceTier) (retFlags proofDig : Nat) :
    Om4cEnvelope :=
  ⟨om4cMagic, semId, obsMask, ev, retFlags, proofDig,
   computeOm4cChecksum om4cMagic semId obsMask (tierCode ev) retFlags proofDig⟩

def verifyOm4cEnvelope (e : Om4cEnvelope) : Bool :=
  decide (e.magic = om4cMagic ∧
          e.obsMask8 < 256 ∧
          e.checksum = computeOm4cChecksum e.magic e.semanticId e.obsMask8
                         (tierCode e.evidenceTier) e.retentionFlags e.proofDigest)

theorem valid_om4c_envelope_verifies (semId obsMask : Nat) (hobs : obsMask < 256)
    (ev : EvidenceTier) (retFlags proofDig : Nat) :
    verifyOm4cEnvelope (mkValidOm4cEnvelope semId obsMask ev retFlags proofDig) = true := by
  simp [verifyOm4cEnvelope, mkValidOm4cEnvelope, hobs]

/-! ### 5. Broken-Model Negative Controls (6 Mandatory Controls) -/

-- Negative Control 1: Empirical evidence can never promote to formally proved claim
def brokenPromotingAdmit (ev : EvidenceTier) (cl : ClaimTier) : Bool :=
  match ev, cl with
  | .unchecked, _ => false
  | _, _ => true

theorem neg_ctrl_empirical_promoted_to_proof :
    evidenceAdmitsClaim .empirical .formallyProvedClaim = false ∧
    brokenPromotingAdmit .empirical .formallyProvedClaim ≠
      evidenceAdmitsClaim .empirical .formallyProvedClaim := by
  decide

-- Negative Control 2: Tested finite domain [0, 1, 2] cannot silently certify untested point 3
theorem neg_ctrl_domain_extension_beyond_tested :
    empiricalCertifiesPoint [0, 1, 2] 3 = false ∧
    ¬ (∀ x : Nat, empiricalCertifiesPoint [0, 1, 2] x = true) := by
  refine ⟨by decide, ?_⟩
  intro h
  have h3 := h 3
  have hf : empiricalCertifiesPoint [0, 1, 2] 3 = false := by decide
  rw [hf] at h3
  cases h3

-- Negative Control 3: Aggregate score tie 1/2 -> 1/2 hides individual loss on task 0
theorem neg_ctrl_aggregate_tie_hides_individual_loss :
    ¬ (∀ p c : Nat → Bool, passScore [0, 1] c ≥ passScore [0, 1] p → indivRetained [0, 1] p c) := by
  intro h
  have h1 := h parentTwoTask candTwoTask aggregate_nonregression_does_not_imply_individual_retention.2.2.1
  exact aggregate_nonregression_does_not_imply_individual_retention.2.2.2 h1

-- Negative Control 4: Missing mandatory field (.reconstructionSpec) fails schema validation
def brokenMissingReconRecord : CapRecord :=
  ⟨fun f => match f with
    | .reconstructionSpec => false
    | _ => true⟩

theorem neg_ctrl_missing_mandatory_field :
    validateSchema brokenMissingReconRecord = false := by
  decide

-- Negative Control 5: Proposer self-certified proposal is rejected when independent check fails
def brokenTrustingReceiver (p : CapProposal) (independentVerifyOk : Bool) : Bool :=
  p.proposerSelfAccept || independentVerifyOk

theorem neg_ctrl_self_certified_proposal_rejected :
    let forged : CapProposal := ⟨42, true, 999⟩
    receiverAccept forged false = false ∧
    ¬ (∀ p : CapProposal, brokenTrustingReceiver p false = false) := by
  refine ⟨rfl, ?_⟩
  intro h
  have h1 := h ⟨42, true, 999⟩
  simp [brokenTrustingReceiver] at h1

-- Negative Control 6: Flipping 1 bit of OM4C01 checksum is always rejected
theorem neg_ctrl_tampered_om4c01_checksum_rejected
    (semId obsMask : Nat) (ev : EvidenceTier) (retFlags proofDig : Nat) :
    let valid := mkValidOm4cEnvelope semId obsMask ev retFlags proofDig
    let tampered : Om4cEnvelope := { valid with checksum := valid.checksum ^^^ 1 }
    verifyOm4cEnvelope tampered = false := by
  simp only [verifyOm4cEnvelope, mkValidOm4cEnvelope, decide_eq_false_iff_not]
  intro h
  have hchk := h.2.2
  have hneq : ∀ k : Nat, (k ^^^ 1) ≠ k := by
    intro k hk
    have h0 := congrArg (fun x => x % 2) hk
    have hxor : (k ^^^ 1) % 2 = (k % 2 + 1) % 2 := by
      have hb := Nat.testBit_xor k 1 0
      simp only [Nat.testBit_zero] at hb
      by_cases hmod : k % 2 = 1 <;> simp_all <;> omega
    omega
  exact hneq _ hchk

#print axioms om4_ten_core_objects_complete
#print axioms om4_fourteen_mandatory_fields_complete
#print axioms schema_valid_iff_all_14_present
#print axioms schema_missing_any_field_fails
#print axioms epistemic_non_promotion_law
#print axioms empirical_cannot_certify_untested_point
#print axioms individual_retention_implies_aggregate_nonregression
#print axioms aggregate_nonregression_does_not_imply_individual_retention
#print axioms receiver_non_self_certification
#print axioms valid_om4c_envelope_verifies
#print axioms neg_ctrl_empirical_promoted_to_proof
#print axioms neg_ctrl_domain_extension_beyond_tested
#print axioms neg_ctrl_aggregate_tie_hides_individual_loss
#print axioms neg_ctrl_missing_mandatory_field
#print axioms neg_ctrl_self_certified_proposal_rejected
#print axioms neg_ctrl_tampered_om4c01_checksum_rejected

end OmegaOm4.M5
