# SPDX-License-Identifier: LicenseRef-SRCL-1.3

def helper(x: int, y: int) -> int:
    a = (x * 3 + y) ^ (x >> 2)
    if a > 100:
        return a - 17
    else:
        return a + 5

def mix(a: int, b: int, c: int) -> int:
    s = 0
    for i in range(c):
        s = s + helper(a + i, b ^ i)
    return s

def main() -> int:
    return mix(7, 13, 10) & 255
