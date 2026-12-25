-- SPDX-License-Identifier: LicenseRef-SRCL-1.3

def gcd (a b : UInt64) : UInt64 := Id.run do
  while b != 0 do
    let t := a % b
    a := b
    b := t
  return a

def main : Int := (gcd 1071 462 &&& 255)
