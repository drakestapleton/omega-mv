// SPDX-License-Identifier: LicenseRef-SRCL-1.3

export function gcd(a, b) {
    while (b !== 0) {
        const t = a % b;
        a = b;
        b = t;
    }
    return a;
}

function main() {
    return gcd(1071, 462) & 255;
}
