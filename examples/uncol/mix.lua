-- SPDX-License-Identifier: LicenseRef-SRCL-1.3

function helper(x, y)
    local a = (x * 3 + y) ~ (x >> 2)
    if a > 100 then
        return a - 17
    else
        return a + 5
    end
end

function mix(a, b, c)
    local s = 0
    local i = 0
    while i < c do
        s = s + helper(a + i, b ~ i)
        i = i + 1
    end
    return s
end

function main()
    return mix(7, 13, 10) & 255
end
