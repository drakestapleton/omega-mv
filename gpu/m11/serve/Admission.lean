import Std
namespace M11
def reserve (hourly ttl : Nat) := (hourly * (ttl + 120) + 3599) / 3600
theorem modeled : reserve 447 270 = 49 := by decide
theorem ceiling : 11 + reserve 447 270 = 60 := by decide
theorem lower : 48 * 3600 < 447 * (270 + 120) := by decide
theorem upper : 447 * (270 + 120) ≤ 49 * 3600 := by decide
theorem fits (p g : Nat) (bound : p + g ≤ 131072) (gpos : 1 ≤ g) : p ≤ 131071 := by omega
theorem amdSteps (p g : Nat) (hp : p ≥ 1) (hg : g ≥ 1) :
    (p + g - 1) - (p - 1) = g := by omega
theorem decodeIntervals (p g : Nat) (hg : g ≥ 1) :
    p + g - 1 - p = g - 1 := by omega
theorem noEmission (i stop n : Nat) (early : i < stop) (bounded : stop ≤ n) :
    i < n := by omega
theorem tableBound (p : Nat) (bound : p ≤ 131072) :
    120 + 20*16 + 1233*48 + 4*p ≤ 600000 := by omega
#print axioms modeled
#print axioms ceiling
#print axioms lower
#print axioms upper
#print axioms fits
#print axioms amdSteps
#print axioms decodeIntervals
#print axioms noEmission
#print axioms tableBound
end M11
