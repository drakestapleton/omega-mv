// SPDX-License-Identifier: LicenseRef-SRCL-1.3
package main

func gcd(a uint64, b uint64) uint64 {
    for b != 0 {
        t := a % b
        a = b
        b = t
    }
    return a
}

func main() int {
    return int32(gcd(1071, 462) & 255)
}
