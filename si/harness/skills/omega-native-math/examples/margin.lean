import Std
namespace MarginCheck
theorem separate (base trial e u v : Int) (gap : base ≥ trial + 2 * e + 1)
    (low : u ≥ -e) (high : v ≤ e) : trial + v < base + u := by omega
theorem endpoint (base trial e : Int) :
    base ≥ trial + 2 * e + 1 ↔ trial + e < base - e := by omega
theorem safe (trial e : Nat) (t : trial ≤ 9) (r : e ≤ 9) :
    trial + 2 * e + 1 ≤ 28 := by omega
theorem boundary : ¬ ((5 : Int) + 2 < 9 - 2) := by decide
#print axioms separate
#print axioms endpoint
#print axioms safe
#print axioms boundary
end MarginCheck
