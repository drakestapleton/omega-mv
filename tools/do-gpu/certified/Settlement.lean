-- SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-- Arithmetic interpretation of the reassembled decimal columns in balance.om.
-- The charge and status are observations. A provider outage can exceed the hold.
namespace CloseBurst

structure Row where
  spent : Nat
  cap : Nat
  hold : Nat
  debit : Nat
  released : Nat
  settled : Nat
  status : Nat
  source : Nat

def valid (r : Row) (floor : Nat) : Prop :=
  0 < floor ∧ floor ≤ r.debit ∧ r.debit + r.released = r.hold ∧
  r.spent + r.hold ≤ r.cap ∧ r.spent + r.debit = r.settled ∧
  r.settled + r.released = r.spent + r.hold ∧ r.status ≤ 255 ∧ r.source ≤ 2

theorem debitBound (r : Row) (f : Nat) (h : valid r f) :
    0 < r.debit ∧ r.debit ≤ r.hold := by
  unfold valid at h
  omega

theorem settledBound (r : Row) (f : Nat) (h : valid r f) :
    r.spent < r.settled ∧ r.settled ≤ r.cap := by
  unfold valid at h
  omega

theorem releaseUnique (r : Row) (f : Nat) (h : valid r f) :
    r.released = r.hold - r.debit := by
  unfold valid at h
  omega

theorem reserveConservation (r : Row) (f : Nat) (h : valid r f) :
    r.cap - r.settled = r.cap - (r.spent + r.hold) + r.released := by
  unfold valid at h
  omega

theorem aboveHold (r : Row) (f : Nat) (h : r.hold < r.debit) : ¬ valid r f := by
  intro hv
  exact Nat.not_lt_of_ge (debitBound r f hv).2 h

theorem underFloor (r : Row) (f : Nat) (h : r.debit < f) : ¬ valid r f := by
  intro hv
  exact Nat.not_lt_of_ge hv.2.1 h

theorem twoRows (a b : Row) (f g : Nat) (ha : valid a f) (hb : valid b g)
    (chain : b.spent = a.settled) (limit : a.cap = b.cap) :
    a.spent + a.debit + b.debit = b.settled ∧ b.settled ≤ a.cap := by
  unfold valid at ha hb
  omega

structure Facts where
  deleted : Bool
  durable : Bool
  files : Bool
  nativeOk : Bool
  starkOk : Bool

def canSeal (r : Row) (s : Facts) : Prop :=
  (r.source = 0 ∨ (s.deleted ∧ s.durable)) ∧ s.files ∧ s.nativeOk ∧ s.starkOk

def liveSuccess (r : Row) (s : Facts) : Prop :=
  r.source = 1 ∧ canSeal r s ∧ r.status = 0

theorem runnerGuard (r : Row) (s : Facts) (run : r.source ≠ 0) (h : canSeal r s) :
    s.deleted ∧ s.durable := h.1.resolve_left run

theorem lost (r : Row) (s : Facts) (run : r.source ≠ 0) (h : s.deleted = false) :
    ¬ canSeal r s := by
  intro ok
  have c := (runnerGuard r s run ok).1
  rw [h] at c
  contradiction

theorem needsAll (r : Row) (s : Facts) (h : canSeal r s) :
    s.files ∧ s.nativeOk ∧ s.starkOk := h.2

theorem failedJob (r : Row) (s : Facts) (bad : r.status ≠ 0) :
    ¬ liveSuccess r s := fun ok => bad ok.2.2

theorem distinctMode (r : Row) (s : Facts) (m : r.source = 0 ∨ r.source = 2) :
    ¬ liveSuccess r s := by
  intro ok
  have h := ok.1
  omega

def first : Row := ⟨1636,1696,53,11,42,1647,0,0⟩
def second : Row := ⟨1647,1696,49,32,17,1679,124,0⟩

theorem replayA : valid first 8 := by
  unfold valid first
  decide
theorem replayB : valid second 8 := by
  unfold valid second
  decide
theorem total : first.debit + second.debit = 43 ∧ second.cap - second.settled = 17 := by decide
theorem timedOut : second.status ≠ 0 := by decide

#print axioms debitBound
#print axioms settledBound
#print axioms releaseUnique
#print axioms reserveConservation
#print axioms aboveHold
#print axioms underFloor
#print axioms twoRows
#print axioms runnerGuard
#print axioms lost
#print axioms needsAll
#print axioms failedJob
#print axioms distinctMode
#print axioms replayA
#print axioms replayB
#print axioms total
#print axioms timedOut
end CloseBurst
