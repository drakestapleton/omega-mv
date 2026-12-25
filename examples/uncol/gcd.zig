// SPDX-License-Identifier: LicenseRef-SRCL-1.3

pub fn gcd(a: u64, b: u64) u64 {
    while (b != 0) {
        const t: u64 = a % b;
        a = b;
        b = t;
    }
    return a;
}

pub fn main() i32 {
    return @intCast(gcd(1071, 462) & 255);
}
