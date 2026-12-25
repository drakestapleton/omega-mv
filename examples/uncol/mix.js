// SPDX-License-Identifier: LicenseRef-SRCL-1.3

export function helper(x, y) {
    const a = (x * 3 + y) ^ (x >> 2);
    if (a > 100) {
        return a - 17;
    } else {
        return a + 5;
    }
}

export function mix(a, b, c) {
    let s = 0;
    for (let i = 0; i < c; i++) {
        s = s + helper(a + i, b ^ i);
    }
    return s;
}

function main() {
    return mix(7, 13, 10) & 255;
}
