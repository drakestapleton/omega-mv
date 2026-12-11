-- Mechanically lifted from canonical OSC1IR binary by omega-proc (Pure Seeded OM-2).
-- Zero sorry, zero native_decide, standard Lean 4 core axioms only.

namespace NgcheckCoreLifted

def omirSha256 : String := "03e622a7b068e45d1210fd923ed9f9b38df993479ba98d60a7d2b3a6a06a9077"
def omirVersion : Nat := 9
def omirNumGlobals : Nat := 0
def omirNumFuncs : Nat := 8

structure State where
  mem : Nat -> Nat -> UInt64
  trapped : Nat := 0

def State.load (s : State) (g idx : Nat) : UInt64 := s.mem g idx

def State.store (s : State) (g idx : Nat) (v : UInt64) : State :=
  { s with mem := fun g' i' => if g' = g ∧ i' = idx then v else s.mem g' i' }

def State.trap (s : State) (code : Nat) : State :=
  { s with trapped := code }

def envSet (e : Nat -> UInt64) (k : Nat) (v : UInt64) : Nat -> UInt64 :=
  fun i => if i = k then v else e i

def b2u (b : Bool) : UInt64 := if b then 1 else 0
def u2b (v : UInt64) : Bool := v != 0
def umin (a b : UInt64) : UInt64 := if a < b then a else b
def umax (a b : UInt64) : UInt64 := if a > b then a else b
def udiv (a b : UInt64) : UInt64 := if b = 0 then 0 else a / b
def urem (a b : UInt64) : UInt64 := if b = 0 then 0 else a % b

def globLen (g : Nat) : Nat :=
  match g with
  | _ => 0

def fn_0_exec (fuel : Nat) (blk : Nat) (st : State) (env : Nat -> UInt64) : State × UInt64 :=
  match fuel with
  | 0 => (st.trap 4, 0)
  | fuel' + 1 =>
    match blk with
    | 0 =>
      let env := envSet env 2 (UInt64.ofNat 0)
      let env := envSet env 3 (b2u ((env 1) == (env 2)))
      if u2b (env 3) then fn_0_exec fuel' 1 st env else fn_0_exec fuel' 2 st env
    | 1 =>
      let env := envSet env 5 (UInt64.ofNat 0)
      (st, (env 5))
    | 2 =>
      let bp_0 := (env 1)
      let env := envSet env 8 bp_0
      fn_0_exec fuel' 3 st env
    | 3 =>
      let env := envSet env 9 (UInt64.ofNat 1)
      let env := envSet env 10 ((env 8) - (env 9))
      let env := envSet env 11 ((env 8) &&& (env 10))
      let env := envSet env 12 (UInt64.ofNat 0)
      let env := envSet env 13 (b2u ((env 11) != (env 12)))
      if u2b (env 13) then fn_0_exec fuel' 4 st env else fn_0_exec fuel' 5 st env
    | 4 =>
      let env := envSet env 15 (UInt64.ofNat 0)
      (st, (env 15))
    | 5 =>
      let bp_0 := (env 8)
      let bp_1 := (env 10)
      let env := envSet env 18 bp_0
      let env := envSet env 19 bp_1
      fn_0_exec fuel' 6 st env
    | 6 =>
      let env := envSet env 20 (UInt64.ofNat 1)
      (st, (env 20))
    | _ => (st.trap 9, 0)

def fn_0 (fuel : Nat) (st : State) (p1 : UInt64) : State × UInt64 :=
  let env : Nat -> UInt64 := fun _ => 0
  let env := envSet env 1 p1
  fn_0_exec fuel 0 st env

def fn_1_exec (fuel : Nat) (blk : Nat) (st : State) (env : Nat -> UInt64) : State × UInt64 :=
  match fuel with
  | 0 => (st.trap 4, 0)
  | fuel' + 1 =>
    match blk with
    | 0 =>
      let env := envSet env 3 (UInt64.ofNat 2)
      let env := envSet env 4 (b2u ((env 1) < (env 3)))
      if u2b (env 4) then fn_1_exec fuel' 1 st env else fn_1_exec fuel' 2 st env
    | 1 =>
      let env := envSet env 6 (UInt64.ofNat 0)
      (st, (env 6))
    | 2 =>
      let bp_0 := (env 1)
      let bp_1 := (env 2)
      let env := envSet env 9 bp_0
      let env := envSet env 10 bp_1
      fn_1_exec fuel' 3 st env
    | 3 =>
      let env := envSet env 11 (UInt64.ofNat 0)
      let env := envSet env 12 (b2u ((env 10) == (env 11)))
      if u2b (env 12) then fn_1_exec fuel' 4 st env else fn_1_exec fuel' 5 st env
    | 4 =>
      let env := envSet env 14 (UInt64.ofNat 0)
      (st, (env 14))
    | 5 =>
      let bp_0 := (env 9)
      let bp_1 := (env 10)
      let env := envSet env 17 bp_0
      let env := envSet env 18 bp_1
      fn_1_exec fuel' 6 st env
    | 6 =>
      let env := envSet env 19 ((env 17) * (env 18))
      let env := envSet env 20 (UInt64.ofNat 64)
      let env := envSet env 21 (b2u ((env 19) > (env 20)))
      if u2b (env 21) then fn_1_exec fuel' 7 st env else fn_1_exec fuel' 8 st env
    | 7 =>
      let env := envSet env 23 (UInt64.ofNat 0)
      (st, (env 23))
    | 8 =>
      let bp_0 := (env 17)
      let bp_1 := (env 18)
      let env := envSet env 26 bp_0
      let env := envSet env 27 bp_1
      fn_1_exec fuel' 9 st env
    | 9 =>
      let env := envSet env 28 (UInt64.ofNat 1)
      (st, (env 28))
    | _ => (st.trap 9, 0)

def fn_1 (fuel : Nat) (st : State) (p1 : UInt64) (p2 : UInt64) : State × UInt64 :=
  let env : Nat -> UInt64 := fun _ => 0
  let env := envSet env 1 p1
  let env := envSet env 2 p2
  fn_1_exec fuel 0 st env

def fn_2_exec (fuel : Nat) (blk : Nat) (st : State) (env : Nat -> UInt64) : State × UInt64 :=
  match fuel with
  | 0 => (st.trap 4, 0)
  | fuel' + 1 =>
    match blk with
    | 0 =>
      let env := envSet env 3 (UInt64.ofNat 1)
      let env := envSet env 4 (b2u ((env 1) > (env 3)))
      if u2b (env 4) then fn_2_exec fuel' 1 st env else fn_2_exec fuel' 2 st env
    | 1 =>
      let env := envSet env 6 (UInt64.ofNat 13)
      (st, (env 6))
    | 2 =>
      let bp_0 := (env 1)
      let bp_1 := (env 2)
      let env := envSet env 9 bp_0
      let env := envSet env 10 bp_1
      fn_2_exec fuel' 3 st env
    | 3 =>
      let env := envSet env 11 (UInt64.ofNat 4)
      let env := envSet env 12 (b2u ((env 10) > (env 11)))
      if u2b (env 12) then fn_2_exec fuel' 4 st env else fn_2_exec fuel' 5 st env
    | 4 =>
      let env := envSet env 14 (UInt64.ofNat 13)
      (st, (env 14))
    | 5 =>
      let bp_0 := (env 9)
      let bp_1 := (env 10)
      let env := envSet env 17 bp_0
      let env := envSet env 18 bp_1
      fn_2_exec fuel' 6 st env
    | 6 =>
      let env := envSet env 19 (UInt64.ofNat 3)
      let env := envSet env 20 (b2u ((env 18) == (env 19)))
      if u2b (env 20) then fn_2_exec fuel' 7 st env else fn_2_exec fuel' 8 st env
    | 7 =>
      let env := envSet env 22 (UInt64.ofNat 1)
      let env := envSet env 23 (b2u ((env 17) == (env 22)))
      if u2b (env 23) then fn_2_exec fuel' 9 st env else fn_2_exec fuel' 10 st env
    | 8 =>
      let bp_0 := (env 17)
      let bp_1 := (env 18)
      let env := envSet env 32 bp_0
      let env := envSet env 33 bp_1
      fn_2_exec fuel' 12 st env
    | 9 =>
      let env := envSet env 26 (UInt64.ofNat 16)
      (st, (env 26))
    | 10 =>
      let bp_0 := (env 17)
      let bp_1 := (env 18)
      let env := envSet env 29 bp_0
      let env := envSet env 30 bp_1
      fn_2_exec fuel' 11 st env
    | 11 =>
      let bp_0 := (env 29)
      let bp_1 := (env 30)
      let env := envSet env 32 bp_0
      let env := envSet env 33 bp_1
      fn_2_exec fuel' 12 st env
    | 12 =>
      let env := envSet env 34 (UInt64.ofNat 0)
      (st, (env 34))
    | _ => (st.trap 9, 0)

def fn_2 (fuel : Nat) (st : State) (p1 : UInt64) (p2 : UInt64) : State × UInt64 :=
  let env : Nat -> UInt64 := fun _ => 0
  let env := envSet env 1 p1
  let env := envSet env 2 p2
  fn_2_exec fuel 0 st env

def fn_3_exec (fuel : Nat) (blk : Nat) (st : State) (env : Nat -> UInt64) : State × UInt64 :=
  match fuel with
  | 0 => (st.trap 4, 0)
  | fuel' + 1 =>
    match blk with
    | 0 =>
      let env := envSet env 5 (UInt64.ofNat 2)
      let env := envSet env 6 (b2u ((env 1) > (env 5)))
      if u2b (env 6) then fn_3_exec fuel' 1 st env else fn_3_exec fuel' 2 st env
    | 1 =>
      let env := envSet env 8 (UInt64.ofNat 13)
      (st, (env 8))
    | 2 =>
      let bp_0 := (env 1)
      let bp_1 := (env 2)
      let bp_2 := (env 3)
      let bp_3 := (env 4)
      let env := envSet env 11 bp_0
      let env := envSet env 12 bp_1
      let env := envSet env 13 bp_2
      let env := envSet env 14 bp_3
      fn_3_exec fuel' 3 st env
    | 3 =>
      let env := envSet env 15 (UInt64.ofNat 0)
      let env := envSet env 16 (b2u ((env 12) == (env 15)))
      if u2b (env 16) then fn_3_exec fuel' 4 st env else fn_3_exec fuel' 5 st env
    | 4 =>
      let env := envSet env 18 (UInt64.ofNat 16)
      (st, (env 18))
    | 5 =>
      let bp_0 := (env 11)
      let bp_1 := (env 12)
      let bp_2 := (env 13)
      let bp_3 := (env 14)
      let env := envSet env 21 bp_0
      let env := envSet env 22 bp_1
      let env := envSet env 23 bp_2
      let env := envSet env 24 bp_3
      fn_3_exec fuel' 6 st env
    | 6 =>
      let env := envSet env 25 (UInt64.ofNat 256)
      let env := envSet env 26 (b2u ((env 22) > (env 25)))
      if u2b (env 26) then fn_3_exec fuel' 7 st env else fn_3_exec fuel' 8 st env
    | 7 =>
      let env := envSet env 28 (UInt64.ofNat 16)
      (st, (env 28))
    | 8 =>
      let bp_0 := (env 21)
      let bp_1 := (env 22)
      let bp_2 := (env 23)
      let bp_3 := (env 24)
      let env := envSet env 31 bp_0
      let env := envSet env 32 bp_1
      let env := envSet env 33 bp_2
      let env := envSet env 34 bp_3
      fn_3_exec fuel' 9 st env
    | 9 =>
      let env := envSet env 35 (UInt64.ofNat 0)
      let env := envSet env 36 (b2u ((env 33) == (env 35)))
      if u2b (env 36) then fn_3_exec fuel' 10 st env else fn_3_exec fuel' 11 st env
    | 10 =>
      let env := envSet env 38 (UInt64.ofNat 16)
      (st, (env 38))
    | 11 =>
      let bp_0 := (env 31)
      let bp_1 := (env 32)
      let bp_2 := (env 33)
      let bp_3 := (env 34)
      let env := envSet env 41 bp_0
      let env := envSet env 42 bp_1
      let env := envSet env 43 bp_2
      let env := envSet env 44 bp_3
      fn_3_exec fuel' 12 st env
    | 12 =>
      let env := envSet env 45 (UInt64.ofNat 256)
      let env := envSet env 46 (b2u ((env 43) > (env 45)))
      if u2b (env 46) then fn_3_exec fuel' 13 st env else fn_3_exec fuel' 14 st env
    | 13 =>
      let env := envSet env 48 (UInt64.ofNat 16)
      (st, (env 48))
    | 14 =>
      let bp_0 := (env 41)
      let bp_1 := (env 42)
      let bp_2 := (env 43)
      let bp_3 := (env 44)
      let env := envSet env 51 bp_0
      let env := envSet env 52 bp_1
      let env := envSet env 53 bp_2
      let env := envSet env 54 bp_3
      fn_3_exec fuel' 15 st env
    | 15 =>
      let env := envSet env 55 (UInt64.ofNat 0)
      let env := envSet env 56 (b2u ((env 54) == (env 55)))
      if u2b (env 56) then fn_3_exec fuel' 16 st env else fn_3_exec fuel' 17 st env
    | 16 =>
      let env := envSet env 58 (UInt64.ofNat 16)
      (st, (env 58))
    | 17 =>
      let bp_0 := (env 51)
      let bp_1 := (env 52)
      let bp_2 := (env 53)
      let bp_3 := (env 54)
      let env := envSet env 61 bp_0
      let env := envSet env 62 bp_1
      let env := envSet env 63 bp_2
      let env := envSet env 64 bp_3
      fn_3_exec fuel' 18 st env
    | 18 =>
      let env := envSet env 65 (UInt64.ofNat 256)
      let env := envSet env 66 (b2u ((env 64) > (env 65)))
      if u2b (env 66) then fn_3_exec fuel' 19 st env else fn_3_exec fuel' 20 st env
    | 19 =>
      let env := envSet env 68 (UInt64.ofNat 16)
      (st, (env 68))
    | 20 =>
      let bp_0 := (env 61)
      let bp_1 := (env 62)
      let bp_2 := (env 63)
      let bp_3 := (env 64)
      let env := envSet env 71 bp_0
      let env := envSet env 72 bp_1
      let env := envSet env 73 bp_2
      let env := envSet env 74 bp_3
      fn_3_exec fuel' 21 st env
    | 21 =>
      let env := envSet env 75 (UInt64.ofNat 0)
      (st, (env 75))
    | _ => (st.trap 9, 0)

def fn_3 (fuel : Nat) (st : State) (p1 : UInt64) (p2 : UInt64) (p3 : UInt64) (p4 : UInt64) : State × UInt64 :=
  let env : Nat -> UInt64 := fun _ => 0
  let env := envSet env 1 p1
  let env := envSet env 2 p2
  let env := envSet env 3 p3
  let env := envSet env 4 p4
  fn_3_exec fuel 0 st env

def fn_4_exec (fuel : Nat) (blk : Nat) (st : State) (env : Nat -> UInt64) : State × UInt64 :=
  match fuel with
  | 0 => (st.trap 4, 0)
  | fuel' + 1 =>
    match blk with
    | 0 =>
      let env := envSet env 5 (b2u ((env 1) > (env 3)))
      if u2b (env 5) then fn_4_exec fuel' 1 st env else fn_4_exec fuel' 2 st env
    | 1 =>
      let env := envSet env 7 (UInt64.ofNat 0)
      (st, (env 7))
    | 2 =>
      let bp_0 := (env 1)
      let bp_1 := (env 2)
      let bp_2 := (env 3)
      let bp_3 := (env 4)
      let env := envSet env 10 bp_0
      let env := envSet env 11 bp_1
      let env := envSet env 12 bp_2
      let env := envSet env 13 bp_3
      fn_4_exec fuel' 3 st env
    | 3 =>
      let env := envSet env 14 (b2u ((env 13) <= (env 11)))
      if u2b (env 14) then fn_4_exec fuel' 4 st env else fn_4_exec fuel' 5 st env
    | 4 =>
      let env := envSet env 16 (UInt64.ofNat 1)
      (st, (env 16))
    | 5 =>
      let bp_0 := (env 10)
      let bp_1 := (env 11)
      let bp_2 := (env 12)
      let bp_3 := (env 13)
      let env := envSet env 19 bp_0
      let env := envSet env 20 bp_1
      let env := envSet env 21 bp_2
      let env := envSet env 22 bp_3
      fn_4_exec fuel' 6 st env
    | 6 =>
      let env := envSet env 23 (UInt64.ofNat 0)
      (st, (env 23))
    | _ => (st.trap 9, 0)

def fn_4 (fuel : Nat) (st : State) (p1 : UInt64) (p2 : UInt64) (p3 : UInt64) (p4 : UInt64) : State × UInt64 :=
  let env : Nat -> UInt64 := fun _ => 0
  let env := envSet env 1 p1
  let env := envSet env 2 p2
  let env := envSet env 3 p3
  let env := envSet env 4 p4
  fn_4_exec fuel 0 st env

def fn_5_exec (fuel : Nat) (blk : Nat) (st : State) (env : Nat -> UInt64) : State × UInt64 :=
  match fuel with
  | 0 => (st.trap 4, 0)
  | fuel' + 1 =>
    match blk with
    | 0 =>
      let env := envSet env 2 (UInt64.ofNat 74)
      let env := envSet env 3 (b2u ((env 1) == (env 2)))
      if u2b (env 3) then fn_5_exec fuel' 1 st env else fn_5_exec fuel' 2 st env
    | 1 =>
      let env := envSet env 5 (UInt64.ofNat 2)
      (st, (env 5))
    | 2 =>
      let bp_0 := (env 1)
      let env := envSet env 8 bp_0
      fn_5_exec fuel' 3 st env
    | 3 =>
      let env := envSet env 9 (UInt64.ofNat 77)
      let env := envSet env 10 (b2u ((env 8) == (env 9)))
      if u2b (env 10) then fn_5_exec fuel' 4 st env else fn_5_exec fuel' 5 st env
    | 4 =>
      let env := envSet env 12 (UInt64.ofNat 7)
      (st, (env 12))
    | 5 =>
      let bp_0 := (env 8)
      let env := envSet env 15 bp_0
      fn_5_exec fuel' 6 st env
    | 6 =>
      let env := envSet env 16 (UInt64.ofNat 78)
      let env := envSet env 17 (b2u ((env 15) == (env 16)))
      if u2b (env 17) then fn_5_exec fuel' 7 st env else fn_5_exec fuel' 8 st env
    | 7 =>
      let env := envSet env 19 (UInt64.ofNat 5)
      (st, (env 19))
    | 8 =>
      let bp_0 := (env 15)
      let env := envSet env 22 bp_0
      fn_5_exec fuel' 9 st env
    | 9 =>
      let env := envSet env 23 (UInt64.ofNat 79)
      let env := envSet env 24 (b2u ((env 22) == (env 23)))
      if u2b (env 24) then fn_5_exec fuel' 10 st env else fn_5_exec fuel' 11 st env
    | 10 =>
      let env := envSet env 26 (UInt64.ofNat 3)
      (st, (env 26))
    | 11 =>
      let bp_0 := (env 22)
      let env := envSet env 29 bp_0
      fn_5_exec fuel' 12 st env
    | 12 =>
      let env := envSet env 30 (UInt64.ofNat 80)
      let env := envSet env 31 (b2u ((env 29) == (env 30)))
      if u2b (env 31) then fn_5_exec fuel' 13 st env else fn_5_exec fuel' 14 st env
    | 13 =>
      let env := envSet env 33 (UInt64.ofNat 3)
      (st, (env 33))
    | 14 =>
      let bp_0 := (env 29)
      let env := envSet env 36 bp_0
      fn_5_exec fuel' 15 st env
    | 15 =>
      let env := envSet env 37 (UInt64.ofNat 81)
      let env := envSet env 38 (b2u ((env 36) == (env 37)))
      if u2b (env 38) then fn_5_exec fuel' 16 st env else fn_5_exec fuel' 17 st env
    | 16 =>
      let env := envSet env 40 (UInt64.ofNat 4)
      (st, (env 40))
    | 17 =>
      let bp_0 := (env 36)
      let env := envSet env 43 bp_0
      fn_5_exec fuel' 18 st env
    | 18 =>
      let env := envSet env 44 (UInt64.ofNat 1)
      (st, (env 44))
    | _ => (st.trap 9, 0)

def fn_5 (fuel : Nat) (st : State) (p1 : UInt64) : State × UInt64 :=
  let env : Nat -> UInt64 := fun _ => 0
  let env := envSet env 1 p1
  fn_5_exec fuel 0 st env

def fn_6_exec (fuel : Nat) (blk : Nat) (st : State) (env : Nat -> UInt64) : State × UInt64 :=
  match fuel with
  | 0 => (st.trap 4, 0)
  | fuel' + 1 =>
    match blk with
    | 0 =>
      let env := envSet env 4 (UInt64.ofNat 0)
      let env := envSet env 5 (b2u ((env 3) == (env 4)))
      if u2b (env 5) then fn_6_exec fuel' 1 st env else fn_6_exec fuel' 2 st env
    | 1 =>
      let env := envSet env 7 (UInt64.ofNat 0)
      (st, (env 7))
    | 2 =>
      let bp_0 := (env 1)
      let bp_1 := (env 2)
      let bp_2 := (env 3)
      let env := envSet env 10 bp_0
      let env := envSet env 11 bp_1
      let env := envSet env 12 bp_2
      fn_6_exec fuel' 3 st env
    | 3 =>
      let env := envSet env 13 (b2u ((env 10) >= (env 11)))
      if u2b (env 13) then fn_6_exec fuel' 4 st env else fn_6_exec fuel' 5 st env
    | 4 =>
      let env := envSet env 15 (UInt64.ofNat 0)
      (st, (env 15))
    | 5 =>
      let bp_0 := (env 10)
      let bp_1 := (env 11)
      let bp_2 := (env 12)
      let env := envSet env 18 bp_0
      let env := envSet env 19 bp_1
      let env := envSet env 20 bp_2
      fn_6_exec fuel' 6 st env
    | 6 =>
      let env := envSet env 21 (UInt64.ofNat 1)
      let env := envSet env 22 ((env 20) - (env 21))
      (st, (env 22))
    | _ => (st.trap 9, 0)

def fn_6 (fuel : Nat) (st : State) (p1 : UInt64) (p2 : UInt64) (p3 : UInt64) : State × UInt64 :=
  let env : Nat -> UInt64 := fun _ => 0
  let env := envSet env 1 p1
  let env := envSet env 2 p2
  let env := envSet env 3 p3
  fn_6_exec fuel 0 st env

def fn_7_exec (fuel : Nat) (blk : Nat) (st : State) (env : Nat -> UInt64) : State × UInt64 :=
  match fuel with
  | 0 => (st.trap 4, 0)
  | fuel' + 1 =>
    match blk with
    | 0 =>
      let env := envSet env 1 (UInt64.ofNat 0)
      let (st, cr) := fn_0 fuel' st (env 1)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 3 cr
      let env := envSet env 4 (UInt64.ofNat 0)
      let env := envSet env 5 (b2u ((env 3) != (env 4)))
      if u2b (env 5) then fn_7_exec fuel' 1 st env else fn_7_exec fuel' 2 st env
    | 1 =>
      let env := envSet env 7 (UInt64.ofNat 1)
      (st, (env 7))
    | 2 =>
      fn_7_exec fuel' 3 st env
    | 3 =>
      let env := envSet env 10 (UInt64.ofNat 1)
      let (st, cr) := fn_0 fuel' st (env 10)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 12 cr
      let env := envSet env 13 (UInt64.ofNat 1)
      let env := envSet env 14 (b2u ((env 12) != (env 13)))
      if u2b (env 14) then fn_7_exec fuel' 4 st env else fn_7_exec fuel' 5 st env
    | 4 =>
      let env := envSet env 16 (UInt64.ofNat 2)
      (st, (env 16))
    | 5 =>
      fn_7_exec fuel' 6 st env
    | 6 =>
      let env := envSet env 19 (UInt64.ofNat 2)
      let (st, cr) := fn_0 fuel' st (env 19)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 21 cr
      let env := envSet env 22 (UInt64.ofNat 1)
      let env := envSet env 23 (b2u ((env 21) != (env 22)))
      if u2b (env 23) then fn_7_exec fuel' 7 st env else fn_7_exec fuel' 8 st env
    | 7 =>
      let env := envSet env 25 (UInt64.ofNat 3)
      (st, (env 25))
    | 8 =>
      fn_7_exec fuel' 9 st env
    | 9 =>
      let env := envSet env 28 (UInt64.ofNat 3)
      let (st, cr) := fn_0 fuel' st (env 28)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 30 cr
      let env := envSet env 31 (UInt64.ofNat 0)
      let env := envSet env 32 (b2u ((env 30) != (env 31)))
      if u2b (env 32) then fn_7_exec fuel' 10 st env else fn_7_exec fuel' 11 st env
    | 10 =>
      let env := envSet env 34 (UInt64.ofNat 4)
      (st, (env 34))
    | 11 =>
      fn_7_exec fuel' 12 st env
    | 12 =>
      let env := envSet env 37 (UInt64.ofNat 6)
      let (st, cr) := fn_0 fuel' st (env 37)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 39 cr
      let env := envSet env 40 (UInt64.ofNat 0)
      let env := envSet env 41 (b2u ((env 39) != (env 40)))
      if u2b (env 41) then fn_7_exec fuel' 13 st env else fn_7_exec fuel' 14 st env
    | 13 =>
      let env := envSet env 43 (UInt64.ofNat 5)
      (st, (env 43))
    | 14 =>
      fn_7_exec fuel' 15 st env
    | 15 =>
      let env := envSet env 46 (UInt64.ofNat 64)
      let (st, cr) := fn_0 fuel' st (env 46)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 48 cr
      let env := envSet env 49 (UInt64.ofNat 1)
      let env := envSet env 50 (b2u ((env 48) != (env 49)))
      if u2b (env 50) then fn_7_exec fuel' 16 st env else fn_7_exec fuel' 17 st env
    | 16 =>
      let env := envSet env 52 (UInt64.ofNat 6)
      (st, (env 52))
    | 17 =>
      fn_7_exec fuel' 18 st env
    | 18 =>
      let env := envSet env 55 (UInt64.ofNat 1)
      let env := envSet env 56 (UInt64.ofNat 4)
      let (st, cr) := fn_1 fuel' st (env 55) (env 56)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 58 cr
      let env := envSet env 59 (UInt64.ofNat 0)
      let env := envSet env 60 (b2u ((env 58) != (env 59)))
      if u2b (env 60) then fn_7_exec fuel' 19 st env else fn_7_exec fuel' 20 st env
    | 19 =>
      let env := envSet env 62 (UInt64.ofNat 7)
      (st, (env 62))
    | 20 =>
      fn_7_exec fuel' 21 st env
    | 21 =>
      let env := envSet env 65 (UInt64.ofNat 4)
      let env := envSet env 66 (UInt64.ofNat 0)
      let (st, cr) := fn_1 fuel' st (env 65) (env 66)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 68 cr
      let env := envSet env 69 (UInt64.ofNat 0)
      let env := envSet env 70 (b2u ((env 68) != (env 69)))
      if u2b (env 70) then fn_7_exec fuel' 22 st env else fn_7_exec fuel' 23 st env
    | 22 =>
      let env := envSet env 72 (UInt64.ofNat 8)
      (st, (env 72))
    | 23 =>
      fn_7_exec fuel' 24 st env
    | 24 =>
      let env := envSet env 75 (UInt64.ofNat 5)
      let env := envSet env 76 (UInt64.ofNat 13)
      let (st, cr) := fn_1 fuel' st (env 75) (env 76)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 78 cr
      let env := envSet env 79 (UInt64.ofNat 0)
      let env := envSet env 80 (b2u ((env 78) != (env 79)))
      if u2b (env 80) then fn_7_exec fuel' 25 st env else fn_7_exec fuel' 26 st env
    | 25 =>
      let env := envSet env 82 (UInt64.ofNat 9)
      (st, (env 82))
    | 26 =>
      fn_7_exec fuel' 27 st env
    | 27 =>
      let env := envSet env 85 (UInt64.ofNat 16)
      let env := envSet env 86 (UInt64.ofNat 4)
      let (st, cr) := fn_1 fuel' st (env 85) (env 86)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 88 cr
      let env := envSet env 89 (UInt64.ofNat 1)
      let env := envSet env 90 (b2u ((env 88) != (env 89)))
      if u2b (env 90) then fn_7_exec fuel' 28 st env else fn_7_exec fuel' 29 st env
    | 28 =>
      let env := envSet env 92 (UInt64.ofNat 91)
      (st, (env 92))
    | 29 =>
      fn_7_exec fuel' 30 st env
    | 30 =>
      let env := envSet env 95 (UInt64.ofNat 2)
      let env := envSet env 96 (UInt64.ofNat 1)
      let (st, cr) := fn_1 fuel' st (env 95) (env 96)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 98 cr
      let env := envSet env 99 (UInt64.ofNat 1)
      let env := envSet env 100 (b2u ((env 98) != (env 99)))
      if u2b (env 100) then fn_7_exec fuel' 31 st env else fn_7_exec fuel' 32 st env
    | 31 =>
      let env := envSet env 102 (UInt64.ofNat 92)
      (st, (env 102))
    | 32 =>
      fn_7_exec fuel' 33 st env
    | 33 =>
      let env := envSet env 105 (UInt64.ofNat 2)
      let env := envSet env 106 (UInt64.ofNat 0)
      let (st, cr) := fn_2 fuel' st (env 105) (env 106)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 108 cr
      let env := envSet env 109 (UInt64.ofNat 13)
      let env := envSet env 110 (b2u ((env 108) != (env 109)))
      if u2b (env 110) then fn_7_exec fuel' 34 st env else fn_7_exec fuel' 35 st env
    | 34 =>
      let env := envSet env 112 (UInt64.ofNat 10)
      (st, (env 112))
    | 35 =>
      fn_7_exec fuel' 36 st env
    | 36 =>
      let env := envSet env 115 (UInt64.ofNat 0)
      let env := envSet env 116 (UInt64.ofNat 5)
      let (st, cr) := fn_2 fuel' st (env 115) (env 116)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 118 cr
      let env := envSet env 119 (UInt64.ofNat 13)
      let env := envSet env 120 (b2u ((env 118) != (env 119)))
      if u2b (env 120) then fn_7_exec fuel' 37 st env else fn_7_exec fuel' 38 st env
    | 37 =>
      let env := envSet env 122 (UInt64.ofNat 11)
      (st, (env 122))
    | 38 =>
      fn_7_exec fuel' 39 st env
    | 39 =>
      let env := envSet env 125 (UInt64.ofNat 1)
      let env := envSet env 126 (UInt64.ofNat 3)
      let (st, cr) := fn_2 fuel' st (env 125) (env 126)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 128 cr
      let env := envSet env 129 (UInt64.ofNat 16)
      let env := envSet env 130 (b2u ((env 128) != (env 129)))
      if u2b (env 130) then fn_7_exec fuel' 40 st env else fn_7_exec fuel' 41 st env
    | 40 =>
      let env := envSet env 132 (UInt64.ofNat 12)
      (st, (env 132))
    | 41 =>
      fn_7_exec fuel' 42 st env
    | 42 =>
      let env := envSet env 135 (UInt64.ofNat 0)
      let env := envSet env 136 (UInt64.ofNat 3)
      let (st, cr) := fn_2 fuel' st (env 135) (env 136)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 138 cr
      let env := envSet env 139 (UInt64.ofNat 0)
      let env := envSet env 140 (b2u ((env 138) != (env 139)))
      if u2b (env 140) then fn_7_exec fuel' 43 st env else fn_7_exec fuel' 44 st env
    | 43 =>
      let env := envSet env 142 (UInt64.ofNat 13)
      (st, (env 142))
    | 44 =>
      fn_7_exec fuel' 45 st env
    | 45 =>
      let env := envSet env 145 (UInt64.ofNat 1)
      let env := envSet env 146 (UInt64.ofNat 4)
      let (st, cr) := fn_2 fuel' st (env 145) (env 146)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 148 cr
      let env := envSet env 149 (UInt64.ofNat 0)
      let env := envSet env 150 (b2u ((env 148) != (env 149)))
      if u2b (env 150) then fn_7_exec fuel' 46 st env else fn_7_exec fuel' 47 st env
    | 46 =>
      let env := envSet env 152 (UInt64.ofNat 14)
      (st, (env 152))
    | 47 =>
      fn_7_exec fuel' 48 st env
    | 48 =>
      let env := envSet env 155 (UInt64.ofNat 1)
      let env := envSet env 156 (UInt64.ofNat 2)
      let (st, cr) := fn_2 fuel' st (env 155) (env 156)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 158 cr
      let env := envSet env 159 (UInt64.ofNat 0)
      let env := envSet env 160 (b2u ((env 158) != (env 159)))
      if u2b (env 160) then fn_7_exec fuel' 49 st env else fn_7_exec fuel' 50 st env
    | 49 =>
      let env := envSet env 162 (UInt64.ofNat 15)
      (st, (env 162))
    | 50 =>
      fn_7_exec fuel' 51 st env
    | 51 =>
      let env := envSet env 165 (UInt64.ofNat 3)
      let env := envSet env 166 (UInt64.ofNat 16)
      let env := envSet env 167 (UInt64.ofNat 16)
      let env := envSet env 168 (UInt64.ofNat 16)
      let (st, cr) := fn_3 fuel' st (env 165) (env 166) (env 167) (env 168)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 170 cr
      let env := envSet env 171 (UInt64.ofNat 13)
      let env := envSet env 172 (b2u ((env 170) != (env 171)))
      if u2b (env 172) then fn_7_exec fuel' 52 st env else fn_7_exec fuel' 53 st env
    | 52 =>
      let env := envSet env 174 (UInt64.ofNat 20)
      (st, (env 174))
    | 53 =>
      fn_7_exec fuel' 54 st env
    | 54 =>
      let env := envSet env 177 (UInt64.ofNat 2)
      let env := envSet env 178 (UInt64.ofNat 1)
      let env := envSet env 179 (UInt64.ofNat 1)
      let env := envSet env 180 (UInt64.ofNat 1)
      let (st, cr) := fn_3 fuel' st (env 177) (env 178) (env 179) (env 180)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 182 cr
      let env := envSet env 183 (UInt64.ofNat 0)
      let env := envSet env 184 (b2u ((env 182) != (env 183)))
      if u2b (env 184) then fn_7_exec fuel' 55 st env else fn_7_exec fuel' 56 st env
    | 55 =>
      let env := envSet env 186 (UInt64.ofNat 21)
      (st, (env 186))
    | 56 =>
      fn_7_exec fuel' 57 st env
    | 57 =>
      let env := envSet env 189 (UInt64.ofNat 0)
      let env := envSet env 190 (UInt64.ofNat 256)
      let env := envSet env 191 (UInt64.ofNat 256)
      let env := envSet env 192 (UInt64.ofNat 256)
      let (st, cr) := fn_3 fuel' st (env 189) (env 190) (env 191) (env 192)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 194 cr
      let env := envSet env 195 (UInt64.ofNat 0)
      let env := envSet env 196 (b2u ((env 194) != (env 195)))
      if u2b (env 196) then fn_7_exec fuel' 58 st env else fn_7_exec fuel' 59 st env
    | 58 =>
      let env := envSet env 198 (UInt64.ofNat 22)
      (st, (env 198))
    | 59 =>
      fn_7_exec fuel' 60 st env
    | 60 =>
      let env := envSet env 201 (UInt64.ofNat 0)
      let env := envSet env 202 (UInt64.ofNat 0)
      let env := envSet env 203 (UInt64.ofNat 16)
      let env := envSet env 204 (UInt64.ofNat 16)
      let (st, cr) := fn_3 fuel' st (env 201) (env 202) (env 203) (env 204)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 206 cr
      let env := envSet env 207 (UInt64.ofNat 16)
      let env := envSet env 208 (b2u ((env 206) != (env 207)))
      if u2b (env 208) then fn_7_exec fuel' 61 st env else fn_7_exec fuel' 62 st env
    | 61 =>
      let env := envSet env 210 (UInt64.ofNat 23)
      (st, (env 210))
    | 62 =>
      fn_7_exec fuel' 63 st env
    | 63 =>
      let env := envSet env 213 (UInt64.ofNat 0)
      let env := envSet env 214 (UInt64.ofNat 257)
      let env := envSet env 215 (UInt64.ofNat 16)
      let env := envSet env 216 (UInt64.ofNat 16)
      let (st, cr) := fn_3 fuel' st (env 213) (env 214) (env 215) (env 216)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 218 cr
      let env := envSet env 219 (UInt64.ofNat 16)
      let env := envSet env 220 (b2u ((env 218) != (env 219)))
      if u2b (env 220) then fn_7_exec fuel' 64 st env else fn_7_exec fuel' 65 st env
    | 64 =>
      let env := envSet env 222 (UInt64.ofNat 24)
      (st, (env 222))
    | 65 =>
      fn_7_exec fuel' 66 st env
    | 66 =>
      let env := envSet env 225 (UInt64.ofNat 0)
      let env := envSet env 226 (UInt64.ofNat 16)
      let env := envSet env 227 (UInt64.ofNat 0)
      let env := envSet env 228 (UInt64.ofNat 16)
      let (st, cr) := fn_3 fuel' st (env 225) (env 226) (env 227) (env 228)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 230 cr
      let env := envSet env 231 (UInt64.ofNat 16)
      let env := envSet env 232 (b2u ((env 230) != (env 231)))
      if u2b (env 232) then fn_7_exec fuel' 67 st env else fn_7_exec fuel' 68 st env
    | 67 =>
      let env := envSet env 234 (UInt64.ofNat 25)
      (st, (env 234))
    | 68 =>
      fn_7_exec fuel' 69 st env
    | 69 =>
      let env := envSet env 237 (UInt64.ofNat 0)
      let env := envSet env 238 (UInt64.ofNat 16)
      let env := envSet env 239 (UInt64.ofNat 257)
      let env := envSet env 240 (UInt64.ofNat 16)
      let (st, cr) := fn_3 fuel' st (env 237) (env 238) (env 239) (env 240)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 242 cr
      let env := envSet env 243 (UInt64.ofNat 16)
      let env := envSet env 244 (b2u ((env 242) != (env 243)))
      if u2b (env 244) then fn_7_exec fuel' 70 st env else fn_7_exec fuel' 71 st env
    | 70 =>
      let env := envSet env 246 (UInt64.ofNat 26)
      (st, (env 246))
    | 71 =>
      fn_7_exec fuel' 72 st env
    | 72 =>
      let env := envSet env 249 (UInt64.ofNat 0)
      let env := envSet env 250 (UInt64.ofNat 16)
      let env := envSet env 251 (UInt64.ofNat 16)
      let env := envSet env 252 (UInt64.ofNat 0)
      let (st, cr) := fn_3 fuel' st (env 249) (env 250) (env 251) (env 252)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 254 cr
      let env := envSet env 255 (UInt64.ofNat 16)
      let env := envSet env 256 (b2u ((env 254) != (env 255)))
      if u2b (env 256) then fn_7_exec fuel' 73 st env else fn_7_exec fuel' 74 st env
    | 73 =>
      let env := envSet env 258 (UInt64.ofNat 27)
      (st, (env 258))
    | 74 =>
      fn_7_exec fuel' 75 st env
    | 75 =>
      let env := envSet env 261 (UInt64.ofNat 0)
      let env := envSet env 262 (UInt64.ofNat 16)
      let env := envSet env 263 (UInt64.ofNat 16)
      let env := envSet env 264 (UInt64.ofNat 257)
      let (st, cr) := fn_3 fuel' st (env 261) (env 262) (env 263) (env 264)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 266 cr
      let env := envSet env 267 (UInt64.ofNat 16)
      let env := envSet env 268 (b2u ((env 266) != (env 267)))
      if u2b (env 268) then fn_7_exec fuel' 76 st env else fn_7_exec fuel' 77 st env
    | 76 =>
      let env := envSet env 270 (UInt64.ofNat 28)
      (st, (env 270))
    | 77 =>
      fn_7_exec fuel' 78 st env
    | 78 =>
      let env := envSet env 273 (UInt64.ofNat 5)
      let env := envSet env 274 (UInt64.ofNat 10)
      let env := envSet env 275 (UInt64.ofNat 5)
      let env := envSet env 276 (UInt64.ofNat 10)
      let (st, cr) := fn_4 fuel' st (env 273) (env 274) (env 275) (env 276)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 278 cr
      let env := envSet env 279 (UInt64.ofNat 1)
      let env := envSet env 280 (b2u ((env 278) != (env 279)))
      if u2b (env 280) then fn_7_exec fuel' 79 st env else fn_7_exec fuel' 80 st env
    | 79 =>
      let env := envSet env 282 (UInt64.ofNat 30)
      (st, (env 282))
    | 80 =>
      fn_7_exec fuel' 81 st env
    | 81 =>
      let env := envSet env 285 (UInt64.ofNat 2)
      let env := envSet env 286 (UInt64.ofNat 10)
      let env := envSet env 287 (UInt64.ofNat 3)
      let env := envSet env 288 (UInt64.ofNat 9)
      let (st, cr) := fn_4 fuel' st (env 285) (env 286) (env 287) (env 288)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 290 cr
      let env := envSet env 291 (UInt64.ofNat 1)
      let env := envSet env 292 (b2u ((env 290) != (env 291)))
      if u2b (env 292) then fn_7_exec fuel' 82 st env else fn_7_exec fuel' 83 st env
    | 82 =>
      let env := envSet env 294 (UInt64.ofNat 31)
      (st, (env 294))
    | 83 =>
      fn_7_exec fuel' 84 st env
    | 84 =>
      let env := envSet env 297 (UInt64.ofNat 6)
      let env := envSet env 298 (UInt64.ofNat 10)
      let env := envSet env 299 (UInt64.ofNat 5)
      let env := envSet env 300 (UInt64.ofNat 10)
      let (st, cr) := fn_4 fuel' st (env 297) (env 298) (env 299) (env 300)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 302 cr
      let env := envSet env 303 (UInt64.ofNat 0)
      let env := envSet env 304 (b2u ((env 302) != (env 303)))
      if u2b (env 304) then fn_7_exec fuel' 85 st env else fn_7_exec fuel' 86 st env
    | 85 =>
      let env := envSet env 306 (UInt64.ofNat 32)
      (st, (env 306))
    | 86 =>
      fn_7_exec fuel' 87 st env
    | 87 =>
      let env := envSet env 309 (UInt64.ofNat 2)
      let env := envSet env 310 (UInt64.ofNat 9)
      let env := envSet env 311 (UInt64.ofNat 3)
      let env := envSet env 312 (UInt64.ofNat 10)
      let (st, cr) := fn_4 fuel' st (env 309) (env 310) (env 311) (env 312)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 314 cr
      let env := envSet env 315 (UInt64.ofNat 0)
      let env := envSet env 316 (b2u ((env 314) != (env 315)))
      if u2b (env 316) then fn_7_exec fuel' 88 st env else fn_7_exec fuel' 89 st env
    | 88 =>
      let env := envSet env 318 (UInt64.ofNat 33)
      (st, (env 318))
    | 89 =>
      fn_7_exec fuel' 90 st env
    | 90 =>
      let env := envSet env 321 (UInt64.ofNat 74)
      let (st, cr) := fn_5 fuel' st (env 321)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 323 cr
      let env := envSet env 324 (UInt64.ofNat 2)
      let env := envSet env 325 (b2u ((env 323) != (env 324)))
      if u2b (env 325) then fn_7_exec fuel' 91 st env else fn_7_exec fuel' 92 st env
    | 91 =>
      let env := envSet env 327 (UInt64.ofNat 40)
      (st, (env 327))
    | 92 =>
      fn_7_exec fuel' 93 st env
    | 93 =>
      let env := envSet env 330 (UInt64.ofNat 77)
      let (st, cr) := fn_5 fuel' st (env 330)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 332 cr
      let env := envSet env 333 (UInt64.ofNat 7)
      let env := envSet env 334 (b2u ((env 332) != (env 333)))
      if u2b (env 334) then fn_7_exec fuel' 94 st env else fn_7_exec fuel' 95 st env
    | 94 =>
      let env := envSet env 336 (UInt64.ofNat 41)
      (st, (env 336))
    | 95 =>
      fn_7_exec fuel' 96 st env
    | 96 =>
      let env := envSet env 339 (UInt64.ofNat 78)
      let (st, cr) := fn_5 fuel' st (env 339)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 341 cr
      let env := envSet env 342 (UInt64.ofNat 5)
      let env := envSet env 343 (b2u ((env 341) != (env 342)))
      if u2b (env 343) then fn_7_exec fuel' 97 st env else fn_7_exec fuel' 98 st env
    | 97 =>
      let env := envSet env 345 (UInt64.ofNat 42)
      (st, (env 345))
    | 98 =>
      fn_7_exec fuel' 99 st env
    | 99 =>
      let env := envSet env 348 (UInt64.ofNat 79)
      let (st, cr) := fn_5 fuel' st (env 348)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 350 cr
      let env := envSet env 351 (UInt64.ofNat 3)
      let env := envSet env 352 (b2u ((env 350) != (env 351)))
      if u2b (env 352) then fn_7_exec fuel' 100 st env else fn_7_exec fuel' 101 st env
    | 100 =>
      let env := envSet env 354 (UInt64.ofNat 43)
      (st, (env 354))
    | 101 =>
      fn_7_exec fuel' 102 st env
    | 102 =>
      let env := envSet env 357 (UInt64.ofNat 80)
      let (st, cr) := fn_5 fuel' st (env 357)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 359 cr
      let env := envSet env 360 (UInt64.ofNat 3)
      let env := envSet env 361 (b2u ((env 359) != (env 360)))
      if u2b (env 361) then fn_7_exec fuel' 103 st env else fn_7_exec fuel' 104 st env
    | 103 =>
      let env := envSet env 363 (UInt64.ofNat 44)
      (st, (env 363))
    | 104 =>
      fn_7_exec fuel' 105 st env
    | 105 =>
      let env := envSet env 366 (UInt64.ofNat 81)
      let (st, cr) := fn_5 fuel' st (env 366)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 368 cr
      let env := envSet env 369 (UInt64.ofNat 4)
      let env := envSet env 370 (b2u ((env 368) != (env 369)))
      if u2b (env 370) then fn_7_exec fuel' 106 st env else fn_7_exec fuel' 107 st env
    | 106 =>
      let env := envSet env 372 (UInt64.ofNat 45)
      (st, (env 372))
    | 107 =>
      fn_7_exec fuel' 108 st env
    | 108 =>
      let env := envSet env 375 (UInt64.ofNat 73)
      let (st, cr) := fn_5 fuel' st (env 375)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 377 cr
      let env := envSet env 378 (UInt64.ofNat 1)
      let env := envSet env 379 (b2u ((env 377) != (env 378)))
      if u2b (env 379) then fn_7_exec fuel' 109 st env else fn_7_exec fuel' 110 st env
    | 109 =>
      let env := envSet env 381 (UInt64.ofNat 46)
      (st, (env 381))
    | 110 =>
      fn_7_exec fuel' 111 st env
    | 111 =>
      let env := envSet env 384 (UInt64.ofNat 75)
      let (st, cr) := fn_5 fuel' st (env 384)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 386 cr
      let env := envSet env 387 (UInt64.ofNat 1)
      let env := envSet env 388 (b2u ((env 386) != (env 387)))
      if u2b (env 388) then fn_7_exec fuel' 112 st env else fn_7_exec fuel' 113 st env
    | 112 =>
      let env := envSet env 390 (UInt64.ofNat 47)
      (st, (env 390))
    | 113 =>
      fn_7_exec fuel' 114 st env
    | 114 =>
      let env := envSet env 393 (UInt64.ofNat 76)
      let (st, cr) := fn_5 fuel' st (env 393)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 395 cr
      let env := envSet env 396 (UInt64.ofNat 1)
      let env := envSet env 397 (b2u ((env 395) != (env 396)))
      if u2b (env 397) then fn_7_exec fuel' 115 st env else fn_7_exec fuel' 116 st env
    | 115 =>
      let env := envSet env 399 (UInt64.ofNat 48)
      (st, (env 399))
    | 116 =>
      fn_7_exec fuel' 117 st env
    | 117 =>
      let env := envSet env 402 (UInt64.ofNat 82)
      let (st, cr) := fn_5 fuel' st (env 402)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 404 cr
      let env := envSet env 405 (UInt64.ofNat 1)
      let env := envSet env 406 (b2u ((env 404) != (env 405)))
      if u2b (env 406) then fn_7_exec fuel' 118 st env else fn_7_exec fuel' 119 st env
    | 118 =>
      let env := envSet env 408 (UInt64.ofNat 49)
      (st, (env 408))
    | 119 =>
      fn_7_exec fuel' 120 st env
    | 120 =>
      let env := envSet env 411 (UInt64.ofNat 0)
      let env := envSet env 412 (UInt64.ofNat 10)
      let env := envSet env 413 (UInt64.ofNat 0)
      let (st, cr) := fn_6 fuel' st (env 411) (env 412) (env 413)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 415 cr
      let env := envSet env 416 (UInt64.ofNat 0)
      let env := envSet env 417 (b2u ((env 415) != (env 416)))
      if u2b (env 417) then fn_7_exec fuel' 121 st env else fn_7_exec fuel' 122 st env
    | 121 =>
      let env := envSet env 419 (UInt64.ofNat 50)
      (st, (env 419))
    | 122 =>
      fn_7_exec fuel' 123 st env
    | 123 =>
      let env := envSet env 422 (UInt64.ofNat 10)
      let env := envSet env 423 (UInt64.ofNat 10)
      let env := envSet env 424 (UInt64.ofNat 5)
      let (st, cr) := fn_6 fuel' st (env 422) (env 423) (env 424)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 426 cr
      let env := envSet env 427 (UInt64.ofNat 0)
      let env := envSet env 428 (b2u ((env 426) != (env 427)))
      if u2b (env 428) then fn_7_exec fuel' 124 st env else fn_7_exec fuel' 125 st env
    | 124 =>
      let env := envSet env 430 (UInt64.ofNat 51)
      (st, (env 430))
    | 125 =>
      fn_7_exec fuel' 126 st env
    | 126 =>
      let env := envSet env 433 (UInt64.ofNat 11)
      let env := envSet env 434 (UInt64.ofNat 10)
      let env := envSet env 435 (UInt64.ofNat 5)
      let (st, cr) := fn_6 fuel' st (env 433) (env 434) (env 435)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 437 cr
      let env := envSet env 438 (UInt64.ofNat 0)
      let env := envSet env 439 (b2u ((env 437) != (env 438)))
      if u2b (env 439) then fn_7_exec fuel' 127 st env else fn_7_exec fuel' 128 st env
    | 127 =>
      let env := envSet env 441 (UInt64.ofNat 52)
      (st, (env 441))
    | 128 =>
      fn_7_exec fuel' 129 st env
    | 129 =>
      let env := envSet env 444 (UInt64.ofNat 9)
      let env := envSet env 445 (UInt64.ofNat 10)
      let env := envSet env 446 (UInt64.ofNat 5)
      let (st, cr) := fn_6 fuel' st (env 444) (env 445) (env 446)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 448 cr
      let env := envSet env 449 (UInt64.ofNat 4)
      let env := envSet env 450 (b2u ((env 448) != (env 449)))
      if u2b (env 450) then fn_7_exec fuel' 130 st env else fn_7_exec fuel' 131 st env
    | 130 =>
      let env := envSet env 452 (UInt64.ofNat 53)
      (st, (env 452))
    | 131 =>
      fn_7_exec fuel' 132 st env
    | 132 =>
      let env := envSet env 455 (UInt64.ofNat 0)
      let env := envSet env 456 (UInt64.ofNat 1)
      let env := envSet env 457 (UInt64.ofNat 1)
      let (st, cr) := fn_6 fuel' st (env 455) (env 456) (env 457)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 459 cr
      let env := envSet env 460 (UInt64.ofNat 0)
      let env := envSet env 461 (b2u ((env 459) != (env 460)))
      if u2b (env 461) then fn_7_exec fuel' 133 st env else fn_7_exec fuel' 134 st env
    | 133 =>
      let env := envSet env 463 (UInt64.ofNat 54)
      (st, (env 463))
    | 134 =>
      fn_7_exec fuel' 135 st env
    | 135 =>
      let env := envSet env 466 (UInt64.ofNat 0)
      let env := envSet env 467 (UInt64.ofNat 1)
      let env := envSet env 468 (UInt64.ofNat 2)
      let (st, cr) := fn_6 fuel' st (env 466) (env 467) (env 468)
      if st.trapped != 0 then (st, 0) else
      let env := envSet env 470 cr
      let env := envSet env 471 (UInt64.ofNat 1)
      let env := envSet env 472 (b2u ((env 470) != (env 471)))
      if u2b (env 472) then fn_7_exec fuel' 136 st env else fn_7_exec fuel' 137 st env
    | 136 =>
      let env := envSet env 474 (UInt64.ofNat 55)
      (st, (env 474))
    | 137 =>
      fn_7_exec fuel' 138 st env
    | 138 =>
      let env := envSet env 477 (UInt64.ofNat 0)
      (st, (env 477))
    | _ => (st.trap 9, 0)

def fn_7 (fuel : Nat) (st : State) : State × UInt64 :=
  let env : Nat -> UInt64 := fun _ => 0
  fn_7_exec fuel 0 st env


end NgcheckCoreLifted
-- SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-- Machine-checked Lean 4.36.0 proofs over mechanically lifted OSC1IR bytecode
-- of omega-mv/seed/ng/ngcheck_core.om (ngcheck bounds/type/dominance/fuel core).
-- Zero sorry, zero native_decide, standard Lean 4 core axioms only.

namespace NgcheckCoreLifted

theorem omir_identity_bound :
    omirSha256 = "03e622a7b068e45d1210fd923ed9f9b38df993479ba98d60a7d2b3a6a06a9077" := rfl

-- Theorem 1: ngc_pow2_nz (fn_0) returns 1 iff x != 0 and (x &&& (x - 1)) = 0.
theorem ngc_pow2_nz_exact (st : State) (x : UInt64) :
    (fn_0 16 st x).1 = st ∧
    (fn_0 16 st x).2 = if x = 0 then 0 else if (x &&& (x - 1)) = 0 then 1 else 0 := by
  simp only [fn_0, fn_0_exec, envSet, b2u, u2b]
  by_cases h1 : x = 0 <;> simp [h1]
  by_cases h2 : (x &&& (x - 1)) = 0 <;> simp [h2]

-- Theorem 2: ngc_vec_size_ok (fn_1) accepts iff l >= 2, sb != 0, and l * sb <= 64.
theorem ngc_vec_size_ok_exact (st : State) (l sb : UInt64) :
    (fn_1 16 st l sb).1 = st ∧
    (fn_1 16 st l sb).2 =
      if l < 2 then 0 else if sb = 0 then 0 else if (64 : UInt64) < l * sb then 0 else 1 := by
  simp only [fn_1, fn_1_exec, envSet, b2u, u2b]
  by_cases h1 : l < 2 <;> simp [h1]
  by_cases h2 : sb = 0 <;> simp [h2]
  by_cases h3 : (64 : UInt64) < l * sb <;> simp [h3]

-- Theorem 3: ngc_ref_ac_sp (fn_2) enforces NONCANONICAL (13) and TYPE (16) on ref access/space.
theorem ngc_ref_ac_sp_exact (st : State) (ac sp : UInt64) :
    (fn_2 16 st ac sp).1 = st ∧
    (fn_2 16 st ac sp).2 =
      if (1 : UInt64) < ac then 13
      else if (4 : UInt64) < sp then 13
      else if sp = 3 ∧ ac = 1 then 16
      else 0 := by
  simp only [fn_2, fn_2_exec, envSet, b2u, u2b]
  by_cases h1 : (1 : UInt64) < ac <;> simp [h1]
  by_cases h2 : (4 : UInt64) < sp <;> simp [h2]
  by_cases h3 : sp = 3 <;> simp [h3]
  by_cases h4 : ac = 1 <;> simp [h4]

-- Theorem 4: ngc_frg_dims (fn_3) refuses invalid role (>2 -> 13) or zero/oversized m,n,k (-> 16).
theorem ngc_frg_dims_exact (st : State) (ro m n k : UInt64) :
    (fn_3 24 st ro m n k).1 = st ∧
    (fn_3 24 st ro m n k).2 =
      if (2 : UInt64) < ro then 13
      else if m = 0 ∨ (256 : UInt64) < m ∨ n = 0 ∨ (256 : UInt64) < n ∨ k = 0 ∨ (256 : UInt64) < k then 16
      else 0 := by
  simp only [fn_3, fn_3_exec, envSet, b2u, u2b]
  by_cases h0 : (2 : UInt64) < ro <;> simp [h0]
  by_cases h1 : m = 0 <;> simp [h1]
  by_cases h2 : (256 : UInt64) < m <;> simp [h2]
  by_cases h3 : n = 0 <;> simp [h3]
  by_cases h4 : (256 : UInt64) < n <;> simp [h4]
  by_cases h5 : k = 0 <;> simp [h5]
  by_cases h6 : (256 : UInt64) < k <;> simp [h6]

-- Theorem 5: ngc_dom_ok (fn_4) verifies exact DFS pre/post dominance interval containment.
theorem ngc_dom_ok_exact (st : State) (pre_a pos_a pre_b pos_b : UInt64) :
    (fn_4 16 st pre_a pos_a pre_b pos_b).1 = st ∧
    (fn_4 16 st pre_a pos_a pre_b pos_b).2 =
      if pre_a ≤ pre_b ∧ pos_b ≤ pos_a then 1 else 0 := by
  simp only [fn_4, fn_4_exec, envSet, b2u, u2b]
  by_cases h1 : pre_b < pre_a
  · have hnot : ¬(pre_a ≤ pre_b) := Nat.not_le.mpr h1
    simp [h1, hnot]
  · have hle : pre_a ≤ pre_b := Nat.not_lt.mp h1
    by_cases h2 : pos_b ≤ pos_a <;> simp [h1, hle, h2]

-- Theorem 6: ngc_ccode (fn_5) maps every check opcode deterministically with zero traps.
theorem ngc_ccode_exact (st : State) (op : UInt64) :
    (fn_5 24 st op).1 = st ∧
    (fn_5 24 st op).2 =
      if op = 74 then 2
      else if op = 77 then 7
      else if op = 78 then 5
      else if op = 79 ∨ op = 80 then 3
      else if op = 81 then 4
      else 1 := by
  simp only [fn_5, fn_5_exec, envSet, b2u, u2b]
  by_cases h74 : op = 74 <;> simp [h74]
  by_cases h77 : op = 77 <;> simp [h77]
  by_cases h78 : op = 78 <;> simp [h78]
  by_cases h79 : op = 79 <;> simp [h79]
  by_cases h80 : op = 80 <;> simp [h80]
  by_cases h81 : op = 81 <;> simp [h81]

-- Theorem 7: ngc_fuel_bounds (fn_6) halts (0) on fuel exhaustion or OOB index, else strictly decrements fuel.
theorem ngc_fuel_bounds_exact (st : State) (idx lim fuel : UInt64) :
    (fn_6 16 st idx lim fuel).1 = st ∧
    (fn_6 16 st idx lim fuel).2 =
      if fuel = 0 then 0 else if lim ≤ idx then 0 else fuel - 1 := by
  simp only [fn_6, fn_6_exec, envSet, b2u, u2b]
  by_cases h1 : fuel = 0 <;> simp [h1]
  by_cases h2 : lim ≤ idx <;> simp [h2]

-- Broken-model negative control 1: Mutable constant-space ref (sp=3, ac=1) is NEVER accepted (must return 16).
theorem neg_ctrl_const_space_mut_refused (st : State) :
    (fn_2 16 st 1 3).2 = 16 := by
  simp [fn_2, fn_2_exec, envSet, b2u, u2b]

-- Broken-model negative control 2: Oversized 5*13=65B vector NEVER passes size bound.
theorem neg_ctrl_vec_65b_refused (st : State) :
    (fn_1 16 st 5 13).2 = 0 := by
  simp [fn_1, fn_1_exec, envSet, b2u, u2b]

-- Broken-model negative control 3: Zero fuel NEVER produces positive remaining fuel.
theorem neg_ctrl_zero_fuel_halts (st : State) (idx lim : UInt64) :
    (fn_6 16 st idx lim 0).2 = 0 := by
  simp [fn_6, fn_6_exec, envSet, b2u, u2b]

#print axioms omir_identity_bound
#print axioms ngc_pow2_nz_exact
#print axioms ngc_vec_size_ok_exact
#print axioms ngc_ref_ac_sp_exact
#print axioms ngc_frg_dims_exact
#print axioms ngc_dom_ok_exact
#print axioms ngc_ccode_exact
#print axioms ngc_fuel_bounds_exact
#print axioms neg_ctrl_const_space_mut_refused
#print axioms neg_ctrl_vec_65b_refused
#print axioms neg_ctrl_zero_fuel_halts
end NgcheckCoreLifted
