-- SPDX-License-Identifier: LicenseRef-SRCL-1.3

function gcd(a, b)
    while b ~= 0 do
        local t = a % b
        a = b
        b = t
    end
    return a
end

function main()
    return gcd(1071, 462) & 255
end
