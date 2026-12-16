import Std

namespace Burst

def charge (hour seconds : Nat) := (hour * max 60 seconds + 3599) / 3600
def hold (hour ttl : Nat) := charge hour (ttl + 120)
def canSettle (confirmed durable : Bool) : Bool := confirmed && durable

theorem ceilBound (n : Nat) :
    n ≤ ((n + 3599) / 3600) * 3600 ∧ ((n + 3599) / 3600) * 3600 < n + 3600 := by
  omega

theorem covers (hour ttl elapsed : Nat) (bounded : elapsed ≤ ttl + 120) :
    charge hour elapsed ≤ hold hour ttl := by
  have h := Nat.mul_le_mul_left hour (show max 60 elapsed ≤ max 60 (ttl + 120) by omega)
  unfold hold charge
  omega

theorem reserve (spent openJobs requested cap : Nat)
    (canPay : spent + openJobs ≤ cap)
    (fits : requested ≤ cap - (spent + openJobs)) :
    spent + (openJobs + requested) ≤ cap := by omega

theorem accounting (s u debit slack : Nat) :
    (s + u) + (debit + slack) = (s + debit) + (u + slack) := by omega

theorem locked (s u a b cap : Nat) (tooMuch : cap < s + u + a + b) :
    ¬ s + (u + a) + b ≤ cap := by omega

theorem missing (d : Bool) : canSettle false d = false := by rfl
theorem durable (d : Bool) : canSettle d false = false := by cases d <;> rfl
theorem hopper : hold 447 300 = 53 := by decide
theorem instinct : hold 380 300 = 45 := by decide
theorem oneSecond : charge 380 1 = 7 := by decide

#print axioms ceilBound
#print axioms covers
#print axioms reserve
#print axioms accounting
#print axioms locked
#print axioms missing
#print axioms durable
#print axioms hopper
#print axioms instinct
#print axioms oneSecond

end Burst
