// SPDX-License-Identifier: LicenseRef-SRCL-1.3

pub fn helper(x: u64, y: u64) -> u64 {
    let a: u64 = (x * 3 + y) ^ (x >> 2);
    if a > 100 {
        return a - 17;
    } else {
        return a + 5;
    }
}

pub fn mix(a: u64, b: u64, c: u64) -> u64 {
    let mut s: u64 = 0;
    for i in 0..c {
        s = s + helper(a + i, b ^ i);
    }
    return s;
}

fn main() -> i32 {
    return (mix(7, 13, 10) & 255) as i32;
}
