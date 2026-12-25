// SPDX-License-Identifier: LicenseRef-SRCL-1.3

func gcd(a: UInt64, b: UInt64) -> UInt64 {
    while b != 0 {
        let t: UInt64 = a % b
        a = b
        b = t
    }
    return a
}

func main() -> Int32 {
    return Int32(gcd(1071, 462) & 255)
}
