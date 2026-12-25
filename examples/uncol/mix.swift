// SPDX-License-Identifier: LicenseRef-SRCL-1.3

func helper(x: UInt64, y: UInt64) -> UInt64 {
    let a: UInt64 = (x * 3 + y) ^ (x >> 2)
    if a > 100 {
        return a - 17
    } else {
        return a + 5
    }
}

func mix(a: UInt64, b: UInt64, c: UInt64) -> UInt64 {
    var s: UInt64 = 0
    for i in 0..<c {
        s = s + helper(a + i, b ^ i)
    }
    return s
}

func main() -> Int32 {
    return Int32(mix(7, 13, 10) & 255)
}
