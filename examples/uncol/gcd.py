# SPDX-License-Identifier: LicenseRef-SRCL-1.3

def gcd(a: int, b: int) -> int:
    while b != 0:
        t = a % b
        a = b
        b = t
    return a

def main() -> int:
    return gcd(1071, 462) & 255
