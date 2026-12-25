// SPDX-License-Identifier: LicenseRef-SRCL-1.3

pub fn gcd(mut a: u64, mut b: u64) -> u64 {
    while b != 0 {
        let t: u64 = a % b;
        a = b;
        b = t;
    }
    return a;
}

fn main() -> i32 {
    return (gcd(1071, 462) & 255) as i32;
}
