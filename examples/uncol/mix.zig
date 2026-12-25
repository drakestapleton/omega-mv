// SPDX-License-Identifier: LicenseRef-SRCL-1.3

pub fn helper(x: u64, y: u64) u64 {
    const a: u64 = (x * 3 + y) ^ (x >> 2);
    if (a > 100) {
        return a - 17;
    } else {
        return a + 5;
    }
}

pub fn mix(a: u64, b: u64, c: u64) u64 {
    var s: u64 = 0;
    var i: u64 = 0;
    while (i < c) : (i += 1) {
        s = s + helper(a + i, b ^ i);
    }
    return s;
}

pub fn main() i32 {
    return @intCast(mix(7, 13, 10) & 255);
}
