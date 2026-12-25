-- SPDX-License-Identifier: LicenseRef-SRCL-1.3

def helper (x y : UInt64) : UInt64 :=
  let a := (x * 3 + y) ^^^ (x >>> 2)
  if a > 100 then
    a - 17
  else
    a + 5

def mix (a b c : UInt64) : UInt64 := Id.run do
  let mut s : UInt64 := 0
  let mut i : UInt64 := 0
  while i < c do
    s := s + helper (a + i) (b ^^^ i)
    i := i + 1
  return s

def main : Int := (mix 7 13 10 &&& 255)
