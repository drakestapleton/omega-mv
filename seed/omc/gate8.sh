#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gate8.sh [compiler] -- f32 and f64 (OMEGESE 9.9). The default seed/out/omc is built and
# proved self-identical by seed/omega-from-seed.sh. Expected bit patterns were computed outside this
# compiler (IEEE-754), never copied from it. om4 refuses every float word, which is checked here too.
# RC=0 only when every case below ran and passed.
set -eu
R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$R"
B=build/seed/r8
T=seed/omc/tests/float
S=${1:-seed/out/omc}
OM4=seed/rung4/om4.bin
mkdir -p "$B"
[ -x "$S" ] || { printf 'FAIL: %s missing; run sh seed/omega-from-seed.sh first\n' "$S" >&2; exit 1; }
bad() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
say() { printf '%s\n' "$*"; }

for f in f64_bits.om f32_bits.om; do
    set +e
    "$OM4" < "$T/$f" > "$B/om4-$f.bin" 2> "$B/om4-$f.err"
    orc=$?
    set -e
    [ "$orc" != 0 ] || bad "om4 accepted float syntax in $f"
done
say "PASS om4 refuses float syntax"

n=0
run_ok() { # name
    n=$((n+1))
    set +e
    "$S" < "$T/$1.om" > "$B/$1.bin" 2> "$B/$1.err"
    crc=$?
    set -e
    [ "$crc" = 0 ] || bad "$1: compiler exit $crc ($(cat "$B/$1.err"))"
    chmod +x "$B/$1.bin"
    set +e
    "$B/$1.bin" > /dev/null
    rrc=$?
    set -e
    [ "$rrc" = 0 ] || bad "$1: ran $rrc, wanted 0"
    say "PASS $1 exit 0"
}

refuse() { # name expect-error
    n=$((n+1))
    set +e
    "$S" < "$T/$1.om" > "$B/$1.bin" 2> "$B/$1.err"
    crc=$?
    set -e
    [ "$crc" = "$2" ] || bad "$1: compiler exit $crc, wanted $2 ($(cat "$B/$1.err"))"
    grep -q "error $2" "$B/$1.err" || bad "$1: diagnostic does not name error $2"
    say "PASS $1 error $2"
}

# Both x86 targets must type-check the operands before lowering or refusing
# FMA. Require the AArch64 error one line later for the prepended target.
refuse_x86() { # name expect-error
    al=$(sed -n "s/^omc: line \([0-9]*\): error $2\$/\1/p" "$B/$1.err")
    [ -n "$al" ] || bad "$1: no AArch64 diagnostic for error $2"
    for tg in x86linux x86efi; do
        n=$((n+1))
        { printf 'target %s\n' "$tg"; cat "$T/$1.om"; } > "$B/$1.$tg.om"
        set +e
        "$S" < "$B/$1.$tg.om" > "$B/$1.$tg.bin" 2> "$B/$1.$tg.err"
        crc=$?
        set -e
        [ "$crc" = "$2" ] || bad "$1 ($tg): compiler exit $crc, wanted $2 ($(cat "$B/$1.$tg.err"))"
        printf 'omc: line %s: error %s\n' "$((al+1))" "$2" | cmp -s - "$B/$1.$tg.err" \
            || bad "$1 ($tg): diagnostic $(cat "$B/$1.$tg.err"), wanted line $((al+1)) error $2"
        say "PASS $1 $tg error $2"
    done
}

run_ok f64_bits
run_ok f32_bits
run_ok arith
run_ok compare
run_ok convert
run_ok arrays
run_ok globals
run_ok params
run_ok structs
run_ok intrinsics
run_ok f32_return
run_ok fma
run_ok fma_source
refuse neg_fma_int 7
refuse neg_fma_int2 7
refuse neg_fma_int3 7
refuse neg_fma_mix2 7
refuse neg_fma_mix3 7
refuse neg_fma_ambig 11
refuse neg_fma_ambig2 11
refuse neg_fma_ambig3 11
refuse_x86 neg_fma_int 7
refuse_x86 neg_fma_int2 7
refuse_x86 neg_fma_int3 7
refuse_x86 neg_fma_mix2 7
refuse_x86 neg_fma_mix3 7
refuse_x86 neg_fma_ambig 11
refuse_x86 neg_fma_ambig2 11
refuse_x86 neg_fma_ambig3 11
# Preserve the frozen core's refusal separately. Unified x86 Linux must
# actually execute the fused cases, including on a CPU without FMA3.
unified=$S
"$unified" < seed/omc/omc.om > "$B/omc-core" || bad 'core rebuild'
chmod +x "$B/omc-core"
S="$B/omc-core"
refuse neg_fma_x86 9
S=$unified
for probe in neg_fma_x86 fma fma_source; do
    "$S" --target x86linux < "$T/$probe.om" > "$B/$probe.x86" || bad "$probe x86 Linux compile"
    chmod +x "$B/$probe.x86"
    qemu-x86_64 -cpu qemu64,-fma "$B/$probe.x86" || bad "$probe x86 Linux execution"
    n=$((n+1))
    say "PASS $probe x86 Linux exit 0"
done
refuse neg_fma_x86efi 9
refuse neg_fma_ir 3
run_ok convert_sat
run_ok vreg
run_ok vcmp
run_ok bitcast_int
refuse neg_intr_int 7
refuse neg_intr_mixed 7
refuse neg_intr_ambig 11
refuse neg_mixed 7
refuse neg_index 7
refuse neg_for 7
refuse neg_read 7
refuse neg_ambiguous 11
refuse neg_dot 6
refuse neg_overflow 8
refuse neg_overflow2 8
refuse neg_overflow3 8
refuse neg_ir 3
refuse neg_void_value 7
refuse neg_f32_fall 18
refuse neg_bitcast_width 7
refuse neg_int_assign 7
refuse neg_int_ret 7
refuse neg_int_arg 7
refuse neg_int_put 7

# Literal rounding (#1024): 512 literals, each rounded once to nearest even. lit_round.want holds the
# bits from seed/omc/float-lits.py's exact rational oracle (Python fractions), never from omc.
n=$((n+1))
"$S" < "$T/lit_round.om" > "$B/lit_round.bin" 2> "$B/lit_round.err" || bad "lit_round: compiler refused it ($(cat "$B/lit_round.err"))"
chmod +x "$B/lit_round.bin"
"$B/lit_round.bin" | od -An -v -tx8 -w8 | tr -d ' ' > "$B/lit_round.got"
cut -d' ' -f1 "$T/lit_round.want" | cmp -s - "$B/lit_round.got" || bad "lit_round: bits differ from lit_round.want"
say "PASS lit_round $(wc -l < "$T/lit_round.want") literals"

say "PASS gate8 $n cases"
exit 0
