// SPDX-License-Identifier: LicenseRef-SRCL-1.3
package main

func helper(x uint64, y uint64) uint64 {
    a := (x * 3 + y) ^ (x >> 2)
    if a > 100 {
        return a - 17
    } else {
        return a + 5
    }
}

func mix(a uint64, b uint64, c uint64) uint64 {
    var s uint64 = 0
    for i := uint64(0); i < c; i++ {
        s = s + helper(a + i, b ^ i)
    }
    return s
}

func main() int {
    return int32(mix(7, 13, 10) & 255)
}
