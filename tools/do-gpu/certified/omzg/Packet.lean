import Std

namespace SettlementPacket

-- R12 counts words. Each trace or fold opening consists of two words
-- plus a path of four-word sibling hashes. Every opening comes in a pair.
def opening (depth : Nat) : Nat := 2 * (2 + 4 * depth)
def perQuery : Nat :=
  opening 13 + ((List.range 9).map fun r => opening (13 - r)).sum
def prefixWords : Nat := 1 + 4 + 4 + 9 * 4 + 2 + 1
def total : Nat := 192 + 8 * (prefixWords + 44 * perQuery)

theorem trace : opening 13 = 108 := by decide
theorem query : perQuery = 792 := by decide
theorem prefixSize : prefixWords = 48 := by decide
theorem bytes : total = 279360 := by decide
theorem lastWord : 192 + (prefixWords + 44 * perQuery - 1) * 8 + 7 = total - 1 := by decide
theorem headerBytes : 16 + 144 + 32 = 192 := by decide
theorem work : 44 * 4 + 16 = 192 := by decide
theorem fieldCap : min (2*64) (44*4+16) = 128 := by decide
theorem floorEstimate : min (2*64) (44*2+16) = 104 := by decide

-- A stand-alone arithmetic check, independent of the provider ledger.
def valid (spent limit hold debit release settled : Nat) : Prop :=
  0 < debit ∧ limit ≤ 5000 ∧ debit + release = hold ∧
    spent + debit = settled ∧ spent + hold ≤ limit

theorem conserve (s l h d r e : Nat) (ok : valid s l h d r e) :
    e + r = s + h ∧ d ≤ h ∧ e ≤ l ∧ l ≤ 5000 ∧ s < e := by
  unfold valid at ok
  omega

theorem bounded (s h d r : Nat)
    (hs : s ≤ 9999) (hh : h ≤ 9999) (hd : d ≤ 9999)
    (hr : r ≤ 9999) :
    d + r < 2^64 ∧ s + d < 2^64 ∧ s + h < 2^64 := by omega

theorem first : valid 1636 1696 53 11 42 1647 := by unfold valid; omega
theorem second : valid 1647 1696 49 32 17 1679 := by unfold valid; omega
theorem noDrift (s l h d r e : Nat) (ok : valid s l h d r e) :
    ¬ valid s l h (d+1) r e := by
  unfold valid at *
  omega

-- Bind the AIR endpoints. Model field arithmetic as naturals modulo p.
-- The equality below is algebraic. It assumes fp_add and fp_mul agree
-- with these operations on canonical inputs.
def p : Nat := 18446744069414584321
def step (v : Nat × Nat) : Nat × Nat :=
  (v.2, (v.1 * (v.1 * v.1 % p) + v.2 + 7) % p)
def reader (v : Nat × Nat) : Nat × Nat :=
  (v.2, (v.2 + (7 + v.1 * (v.1 * v.1 % p))) % p)
theorem transition (v : Nat × Nat) : step v = reader v := by
  unfold step reader
  rw [show v.1 * (v.1 * v.1 % p) + v.2 + 7 =
       v.2 + (7 + v.1 * (v.1 * v.1 % p)) by omega]

def run (f : Nat × Nat → Nat × Nat) (v : Nat × Nat) : Nat → Nat × Nat
  | 0 => v
  | n + 1 => f (run f v n)

theorem terminal (v : Nat × Nat) (n : Nat) : run step v n = run reader v n := by
  induction n with
  | zero => rfl
  | succ n ih => rw [run, run, ih, transition]

theorem finish (v : Nat × Nat) : run step v (256 - 1) = run reader v 255 :=
  terminal v 255

-- Acknowledgment is conditional on durable deletion, a recorded debit,
-- the existing pair, successful production and an independent reload.
def complete (del debit pair made checked : Bool) :=
  del && debit && pair && made && checked

theorem requiresAll (a b c d e : Bool) :
    complete a b c d e = true ↔ a = true ∧ b = true ∧ c = true ∧ d = true ∧ e = true := by
  simp [complete, and_assoc]
theorem missing (a b c d : Bool) : complete a b c d false = false := by
  simp [complete]

#print axioms trace
#print axioms query
#print axioms prefixSize
#print axioms bytes
#print axioms lastWord
#print axioms headerBytes
#print axioms work
#print axioms fieldCap
#print axioms floorEstimate
#print axioms conserve
#print axioms bounded
#print axioms first
#print axioms second
#print axioms noDrift
#print axioms transition
#print axioms terminal
#print axioms finish
#print axioms requiresAll
#print axioms missing

end SettlementPacket
