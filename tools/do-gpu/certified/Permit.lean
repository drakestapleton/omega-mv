import Std

namespace CertifiedBurst

-- Natural-number model of rates.om and witness.om. Durations are seconds.
-- Prices and reservations are whole US cents. The caller supplies a fresh clock.
def ceilHour (gross : Nat) := (gross + 3599) / 3600
def hold (rate ttl : Nat) := ceilHour (rate * (ttl + 120))

theorem seconds (ttl : Nat) (hp : 0 < ttl) (h : ttl ≤ 3480) :
    60 ≤ ttl + 120 ∧ ttl + 120 ≤ 3600 := by omega

theorem bounds (rate ttl : Nat) (hr : rate ≤ 617) (ht : ttl ≤ 3480) :
    rate * (ttl+120) ≤ 2221200 ∧ hold rate ttl ≤ 617 := by
  have h := Nat.mul_le_mul hr (show ttl + 120 ≤ 3600 by omega)
  unfold hold ceilHour
  omega

theorem price (gross h r : Nat) (a : gross + r = h * 3600) (b : r ≤ 3599) :
    h = ceilHour gross := by
  unfold ceilHour
  omega

theorem unique (gross : Nat) :
    gross ≤ ceilHour gross * 3600 ∧
    (∀ n : Nat, gross ≤ n * 3600 → ceilHour gross ≤ n) := by
  unfold ceilHour
  constructor
  · omega
  · intro n hn
    omega

-- The local lock serializes two grants. A concurrent writer must read the first.
theorem combined (old a b cap : Nat) (h : (old+a)+b ≤ cap) :
    old + (a+b) ≤ cap := by omega

theorem exclude (a b : Nat) (ha : a = 45) (hb : b = 45) : ¬ a + b ≤ 45 := by omega

theorem deny (n limit : Nat) (h : limit ≤ 5000) : ¬ 999999999 + n ≤ limit := by omega

theorem expired (stamp now later : Nat) (h : stamp + 90 < now) (t : now ≤ later) :
    ¬ (stamp ≤ later ∧ later - stamp ≤ 90) := by omega

theorem preview (stamp rid : Nat) (h : stamp = 0 ↔ rid = 0) (p : 0 < rid) :
    0 < stamp := by omega

theorem slack (n cap rest : Nat) (h : n + rest = cap) : n ≤ cap := by omega

-- Seven base-ten columns, with no input carry into the first column
-- and no output carry after the last. Coefficients can include products.
def eval7 (a b c d e f g : Nat) := a+10*b+100*c+1000*d+10000*e+100000*f+1000000*g

theorem columns (a b c d e f g p q r s t u v x y z h j k : Nat)
    (h0 : a = p+10*x) (h1 : b+x = q+10*y) (h2 : c+y = r+10*z)
    (h3 : d+z = s+10*h) (h4 : e+h = t+10*j) (h5 : f+j = u+10*k)
    (h6 : g+k = v) : eval7 a b c d e f g = eval7 p q r s t u v := by
  unfold eval7
  omega

theorem sums (a b c d e f g p q r s t u v : Nat) :
    eval7 (a+p) (b+q) (c+r) (d+s) (e+t) (f+u) (g+v) =
      eval7 a b c d e f g + eval7 p q r s t u v := by
  unfold eval7
  omega

theorem digits (x : Nat) (h : x < 10000) :
    x = x%10 + 10*(x/10%10) + 100*(x/100%10) + 1000*(x/1000%10) := by omega

theorem convolution (a b c d p q r s : Nat) :
    (a+10*b+100*c+1000*d) * (p+10*q+100*r+1000*s) =
      eval7 (a*p) (a*q+b*p) (a*r+b*q+c*p) (a*s+b*r+c*q+d*p)
        (b*s+c*r+d*q) (c*s+d*r) (d*s) := by
  unfold eval7
  grind

theorem h200 : hold 447 300 = 53 ∧ 1636 + hold 447 300 ≤ 1696 ∧
    ¬ (1679 + hold 447 300 ≤ 1696) := by decide

theorem pilot : hold 447 1200 = 164 := by decide

#print axioms seconds
#print axioms bounds
#print axioms price
#print axioms unique
#print axioms combined
#print axioms exclude
#print axioms deny
#print axioms expired
#print axioms preview
#print axioms slack
#print axioms columns
#print axioms sums
#print axioms digits
#print axioms convolution
#print axioms h200
#print axioms pilot

end CertifiedBurst
