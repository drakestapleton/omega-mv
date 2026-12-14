-- SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-- Model of the seven reviewed fields and the transitions on USD cents.
-- Caller and provider behavior, byte parsing and crash safety are external.
namespace PublicWork

structure Request where
  kind : Nat
  pub : Nat
  opt : Nat
  clean : Nat
  weights : Nat
  cell : Nat
  blind : Nat

def halo (q : Request) (same : Nat) : Prop :=
  (1 ≤ q.kind ∧ q.kind ≤ 4) ∧
  ((q.pub = 0 ∧ same = 1) ∨ (q.pub = 1 ∧ q.opt = 1 ∧ q.clean = 1)) ∧
  q.weights = 0 ∧ q.cell = 0 ∧ q.blind = 1

theorem foreignOnly (q : Request) :
    halo q 0 ↔ (1 ≤ q.kind ∧ q.kind ≤ 4) ∧ q.pub = 1 ∧ q.opt = 1 ∧
    q.clean = 1 ∧ q.weights = 0 ∧ q.cell = 0 ∧ q.blind = 1 := by
  unfold halo
  omega

theorem noWeights (q : Request) (h : q.weights ≠ 0) : ¬ halo q 0 := by
  unfold halo
  omega

structure Projection where
  spent : Nat
  unresolved : Nat
  seq : Nat

def valid (s : Projection) (limit : Nat) : Prop :=
  s.spent + s.unresolved ≤ limit ∧ limit ≤ 5000

def afterReserve (s : Projection) (amount : Nat) : Projection :=
  ⟨s.spent, s.unresolved + amount, s.seq + 1⟩

def afterRelease (s : Projection) (amount : Nat) : Projection :=
  ⟨s.spent, s.unresolved - amount, s.seq + 1⟩

def afterDebit (s : Projection) (amount : Nat) : Projection :=
  ⟨s.spent + amount, s.unresolved - amount, s.seq + 1⟩

def initial (spent : Nat) : Projection := ⟨spent, 0, 0⟩
def reserved (spent hold : Nat) := afterReserve (initial spent) hold
def freed (spent hold : Nat) := afterRelease (reserved spent hold) hold
def priced (spent hold cost : Nat) := afterReserve (freed spent hold) cost
def closed (spent hold cost : Nat) := afterDebit (priced spent hold cost) cost

theorem fits (paid hold limit : Nat) (h : paid ≤ limit) (b : limit ≤ 5000) :
    valid (reserved paid hold) limit ↔ hold ≤ limit - paid := by
  simp only [valid, reserved, afterReserve, initial]
  omega

theorem everyStep (paid hold cost cap : Nat)
    (b : valid (reserved paid hold) cap) (c : cost ≤ hold) :
    valid (initial paid) cap ∧ valid (freed paid hold) cap ∧
    valid (priced paid hold cost) cap ∧ valid (closed paid hold cost) cap := by
  simp only [valid, closed, afterDebit, priced, freed, afterRelease, reserved,
    afterReserve, initial] at *
  omega

theorem noLeak (paid hold cost : Nat) :
    closed paid hold cost = ⟨paid + cost, 0, 4⟩ := by
  simp [closed, afterDebit, priced, freed, afterRelease, reserved, afterReserve, initial]

theorem noRepeat (paid hold cost : Nat) :
    (closed paid hold cost).seq ≠ (reserved paid hold).seq := by
  rw [noLeak]
  change (4 : Nat) ≠ 1
  decide

theorem exactRelease (paid hold cost : Nat) (h : cost ≤ hold) :
    (closed paid hold cost).spent + (hold - cost) = paid + hold := by
  rw [noLeak]
  simp only
  omega

theorem cannotOverbook (paid hold a b cap : Nat)
    (admit : valid (reserved paid hold) cap)
    (enough : cap - (paid + hold) < a + b) :
    ¬valid (afterReserve (afterReserve (reserved paid hold) a) b) cap := by
  simp only [valid, reserved, afterReserve, initial] at *
  omega

theorem twoReceipts : closed 1636 53 11 = ⟨1647, 0, 4⟩ ∧
    closed 1647 49 32 = ⟨1679, 0, 4⟩ := by
  constructor <;> rfl

#print axioms foreignOnly
#print axioms noWeights
#print axioms fits
#print axioms everyStep
#print axioms noLeak
#print axioms noRepeat
#print axioms exactRelease
#print axioms cannotOverbook
#print axioms twoReceipts
end PublicWork
