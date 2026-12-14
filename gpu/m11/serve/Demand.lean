import Std

namespace Demand

-- The metadata lengths correspond to profile.sha256 in order.
-- The remaining inputs are column 2 of shapes.tsv in the same revision.
def sizes : List Nat :=
  [22982,12807982,9668409,16710,7756,
   3221904280,3221904280,3221903256,3221905304,3221905304,3221905304,3221905304,3221905304,3221904280,3221905304,3221905304,3221904280,3221905304,3221904280,3221905304,3221905304,3221905304,3221905304,3221904280,3221905304,3221904280,3221904280,3221905304,3221905304,3221906328,3221906328,3221907352,3221907352,3221906840,3221906840,3221906840,3221907352,3221907352,3221906840,3221906328,3221907352,4725099344,3649670240,2799642088]
def amount := sizes.sum
def rounded (n d : Nat) := (n + (d - 1)) / d

theorem count : sizes.length = 44 := by decide
theorem bytes : amount = 127185535671 := by decide
theorem short : rounded amount 168 = 757056760 := by decide
theorem extended : rounded amount 900 = 141317262 := by decide
theorem hold : rounded (447 * (1200 + 120)) 3600 = 164 := by decide

theorem least (p d n k s : Nat) (h : (p+1)*d = n+s) (h' : s + (k+1) = d) :
    p*d < n ∧ n ≤ (p+1)*d := by
  rw [Nat.succ_mul] at h ⊢
  omega

theorem account (n seen : Nat) (h : seen ≤ n) : seen + (n - seen) = n := by omega

theorem productFits (n ms : Nat) (b : n ≤ 150000000000) (t : ms ≤ 3600000) :
    n * ms + 150000000000 * 1000 < 2^64 := by
  have m := Nat.mul_le_mul b t
  omega

theorem ceilingFits (n i : Nat) (b : n ≤ 150000000000) (h : i ≤ 3600000) :
    n*1000 + (i-1) < 2^64 := by omega

theorem afterTimeout (s t : Nat) (h : t ≥ s) : s - t = 0 := by omega
theorem nonempty (n d : Nat) (h : n > 0) (p : d > 0) : n + (d-1) ≥ d := by omega

#print axioms count
#print axioms bytes
#print axioms short
#print axioms extended
#print axioms hold
#print axioms least
#print axioms account
#print axioms productFits
#print axioms ceilingFits
#print axioms afterTimeout
#print axioms nonempty
end Demand
