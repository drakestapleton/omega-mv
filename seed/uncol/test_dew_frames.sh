#!/bin/sh
# SPDX-License-Identifier: MIT
# OMC points at the rebuilt unified compiler. RUNNER is optional for native Linux.
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
: "${OMC:?set OMC to the rebuilt unified compiler}"
target=${TARGET:-x86linux}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/dew-context.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

check() {
    name=$1
    expected=$2
    cat > "$tmp/$name.dew"
    "$OMC" "$tmp/$name.dew" --target "$target" --out "$tmp/$name"
    status=0
    timeout 15 ${RUNNER:+"$RUNNER"} "$tmp/$name" || status=$?
    if [ "$status" != "$expected" ]; then
        echo "FAIL $name got $status expected $expected" >&2
        exit 1
    fi
    echo "PASS $target $name exit=$status"
}

refuse() {
    name=$1
    cat > "$tmp/$name.dew"
    status=0
    "$OMC" "$tmp/$name.dew" --target "$target" > "$tmp/out" 2>"$tmp/err" || status=$?
    if [ "$status" != 61 ] || [ -s "$tmp/out" ]; then
        echo "FAIL refusal $name status=$status" >&2
        exit 1
    fi
    echo "PASS $target refuse $name"
}

check context 42 < "$root/bench/dew_vs_omega/context.dew"
check two 202 < "$root/bench/dew_vs_omega/two.dew"
check reuse 36 <<'DEW'
fn local_value(x: U32) -> U32 {
    let a: Array<U32> = []
    a.push(x)
    if x > 5u32 { return a[0u32] }
    a.len
}
pub fn main() -> U32 {
    let outer: Array<U32> = [36u32]
    var i: U32 = 0u32
    while i < 600u32 {
        i = i + local_value(0u32)
        let tmp: U32 = local_value(i)
    }
    outer[0u32]
}
DEW
check nested 42 <<'DEW'
fn inc(x: U32) -> U32 { x + 1u32 }
fn child(x: U32) -> U32 {
    let a: Array<U32> = [1u32]
    let t = spawn inc(x)
    a[0u32] + join t
}
pub fn main() -> U32 {
    let x = spawn child(10u32)
    let y = spawn child(12u32)
    let z = spawn child(14u32)
    join z + join y + join x
}
DEW
check wide 42 <<'DEW'
fn highword(x: U32) -> U32 { x + 65536u32 }
pub fn main() -> U32 {
    let t = spawn highword(42u32)
    if join t == 65578u32 { return 42u32 }
    0u32
}
DEW
check auto_trap 70 <<'DEW'
fn bad(x: U32) -> U32 {
    let a: Array<U32> = []
    a[x]
}
pub fn main() -> U32 {
    let t = spawn bad(1u32)
    return 0u32
}
DEW
check overflow 70 <<'DEW'
pub fn main() -> U32 {
    let a: Array<U32> = []
    while a.len < 1025u32 { a.push(1u32) }
    0u32
}
DEW
check depth 70 <<'DEW'
recursive fn rec(x: U32) -> U32 {
    let a: Array<U32> = [1u32]
    guard x == 0u32 return 0u32
    rec(x - a[0u32])
}
pub fn main() -> U32 { rec(256u32) }
DEW
refuse twice <<'DEW'
fn f(x: U32) -> U32 { x }
pub fn main() -> U32 { let t = spawn f(2u32); join t + join t }
DEW
refuse handle_math <<'DEW'
fn f(x: U32) -> U32 { x }
pub fn main() -> U32 { let t = spawn f(2u32) + 1u32; join t }
DEW
refuse escape <<'DEW'
pub fn main() -> U32 { let v: Array<U32> = []; v }
DEW
refuse private <<'DEW'
pub fn main() -> U32 { let v: Array<U32> = []; dwload(0u32) }
DEW
refuse signature <<'DEW'
fn f(x: U64) -> U32 { 2u32 }
pub fn main() -> U32 { let t = spawn f(2u32); join t }
DEW
