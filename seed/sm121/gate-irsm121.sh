#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Host-only CPU verification of seed/sm121/irsm121.om (OSC IR v1 -> Blackwell sm_121 SASS).
# 100% pure seeded Omega tools (irsm121, sim_sm121, sm121dis, bwhz_cli, monk_check, hxp1_id):
# zero C, zero gcc, zero Python, zero GPU device touch (physical GB10 execution is NOT_RUN).
# Exit 0 PASS, 1 FAIL, 3 NOT_RUN. Every artifact stays under build/seed/irsm121.
set -eu
cd "$(dirname "$0")/../.."
B=build/seed/irsm121
rm -rf "$B"
mkdir -p "$B"
: > "$B/gate.log"
say() { printf '%s\n' "$*" | tee -a "$B/gate.log"; }
fail() { say "FAIL $*"; exit 1; }
notrun() { say "NOT_RUN $*"; exit 3; }

[ "$(uname -s) $(uname -m)" = "Linux aarch64" ] || notrun 'requires Linux aarch64'
OMC=${OMC:-seed/out/omc}
[ -f "$OMC" ] || fail "compiler $OMC missing"
[ -f seed/out/omc.sha256 ] || fail 'seed/out/omc.sha256 missing'
pin=$(cut -d ' ' -f 1 seed/out/omc.sha256)
got=$(sha256sum "$OMC" | cut -d ' ' -f 1)
[ "$got" = "$pin" ] || notrun "compiler pin mismatch got=$got want=$pin"

say "SOURCE $(git rev-parse HEAD 2>/dev/null || echo unknown)"
say "COMPILER $OMC sha256=$pin"
say "PLATFORM $(uname -srm)"
say "PHYSICAL_GB10 NOT_RUN (host CPU verification only)"

# Build all 6 pure-Omega tools with pinned omc (zero C, zero Python)
"$OMC" < seed/sm121/irsm121.om > "$B/irsm121" 2> "$B/irsm121.err" || fail 'irsm121 compile failed'
[ ! -s "$B/irsm121.err" ] || fail 'irsm121 compile stderr'
chmod +x "$B/irsm121"

{ printf 'om2\n'; cat seed/sm121/sim_sm121.om; } | "$OMC" > "$B/sim_sm121" 2> "$B/sim.err" || fail 'sim_sm121 compile failed'
[ ! -s "$B/sim.err" ] || fail 'sim_sm121 compile stderr'
chmod +x "$B/sim_sm121"

cat gpu/nvidia/om/disasm/sm121_dis.om tools/sm121dis/sm121dis.om | "$OMC" > "$B/sm121dis" 2> "$B/dis.err" || fail 'sm121dis compile failed'
[ ! -s "$B/dis.err" ] || fail 'sm121dis compile stderr'
chmod +x "$B/sm121dis"

{ printf 'om2\n'; cat gpu/nvidia/om/codegen/bw_hazard.om seed/sm121/bwhz_cli.om; } | "$OMC" > "$B/bwhz_cli" 2> "$B/bwhz.err" || fail 'bwhz_cli compile failed'
[ ! -s "$B/bwhz.err" ] || fail 'bwhz_cli compile stderr'
chmod +x "$B/bwhz_cli"

{ printf 'om2\n'; cat seed/ng/sha256.om seed/sm121/hxp1_id.om; } | "$OMC" > "$B/hxp1_id" 2> "$B/hxp1.err" || fail 'hxp1_id compile failed'
[ ! -s "$B/hxp1.err" ] || fail 'hxp1_id compile stderr'
chmod +x "$B/hxp1_id"

{ printf 'om2\n'; cat seed/ng/sha256.om gpu/nvidia/om/codegen/bw_hazard.om seed/helix/hx_dec_ext.om seed/helix/monk_check.om; } | "$OMC" > "$B/monk_check" 2> "$B/monk.err" || fail 'monk_check compile failed'
[ ! -s "$B/monk.err" ] || fail 'monk_check compile stderr'
chmod +x "$B/monk_check"

say "PASS tools compiled (pure seeded Omega: irsm121 sim_sm121 sm121dis bwhz_cli hxp1_id monk_check)"

# Compile every unit to OSC1IR v1 and verify deterministic default lowering + disasm + hazards
modules=0; deterministic=0; validated=0
for source in tests/one_layer/omegese/dev/*.omegese seed/wasm/*.unit.om seed/spirv/*.unit.om apps/aienos-site/om/lab-page/axpy.om; do
    id=$(basename "$source" .omegese)
    id=${id%.unit.om}
    id=${id%.om}
    [ ! -e "$B/$id.source" ] || fail "duplicate unit id $id"
    { printf 'ir\n'; cat "$source"; } > "$B/$id.input"
    "$OMC" < "$B/$id.input" > "$B/$id.ir" || fail "$id IR compile exited $?"
    "$B/irsm121" < "$B/$id.ir" > "$B/$id.sass" 2> "$B/$id.err" || fail "$id irsm121 exited $?"
    [ ! -s "$B/$id.err" ] || fail "$id irsm121 stderr"
    "$B/irsm121" < "$B/$id.ir" > "$B/$id.again.sass" 2> "$B/$id.again.err" || fail "$id irsm121 rerun exited $?"
    [ ! -s "$B/$id.again.err" ] || fail "$id irsm121 rerun stderr"
    cmp "$B/$id.sass" "$B/$id.again.sass" || fail "$id nondeterministic"
    "$B/sm121dis" "$B/$id.sass" > "$B/$id.dis" 2> "$B/$id.dis.err" || fail "$id sm121dis failed"
    "$B/bwhz_cli" "$B/$id.sass" > "$B/$id.bwhz" 2> "$B/$id.bwhz.err" || fail "$id bwhz_cli failed: $(cat "$B/$id.bwhz.err")"
    printf '%s\n' "$source" > "$B/$id.source"
    modules=$((modules+1)); deterministic=$((deterministic+1)); validated=$((validated+1))
done
say "PASS modules=$modules deterministic=$deterministic disasm_and_hazard_clean=$validated"

# Full differential check against native omc execution across cases.tsv, demo.tsv, regression.tsv
tab=$(printf '\t')
run_table() {
    table=$1; prefix=$2; row=0; traps=0
    while IFS="$tab" read -r unit function result typed status; do
        case "$unit" in ''|'#'*) continue ;; esac
        row=$((row+1))
        [ "$status" = 0 ] || traps=$((traps+1))
        [ -f "$B/$unit.source" ] || fail "$table row $row unknown unit $unit"

        # 1. Native omc execution
        case_om=$B/$prefix-$row.om
        cat "$(cat "$B/$unit.source")" > "$case_om"
        cat >> "$case_om" <<'DUMP'
global d_dig uchar 24
fn ir_du x ulong to void
v = x
p = ulong 24
for j ulong 21
p = sub p 1
put d_dig p uchar add 48 rem v 10
v = div v 10
if eq v 0
k = write 1 d_dig p sub 24 p
ret
end
end
end
fn main to int
DUMP
        actual=
        sim_args=
        if [ "$typed" != - ]; then
            for arg in $(printf '%s' "$typed" | tr ',' ' '); do
                type=${arg%%:*}; value=${arg#*:}
                if [ "$type" = bool ]; then
                    actual="$actual $value"
                    if [ "$value" = true ]; then sim_args="$sim_args 1"; else sim_args="$sim_args 0"; fi
                else
                    actual="$actual $type $value"
                    sim_args="$sim_args $value"
                fi
            done
        fi
        case "$result" in
            bool) printf 'if %s %s\nir_du ulong 1\nelse\nir_du ulong 0\nend\n' "$function" "$actual" ;;
            void) printf '%s %s\nir_du ulong 0\n' "$function" "$actual" ;;
            byte|short|int|long) printf 'ir_du bitcast ulong long %s %s\n' "$function" "$actual" ;;
            uchar|ushort|uint|ulong) printf 'ir_du ulong %s %s\n' "$function" "$actual" ;;
            *) fail "unknown result $result" ;;
        esac >> "$case_om"
        printf 'ret 0\nend\n' >> "$case_om"
        "$OMC" < "$case_om" > "$B/$prefix-$row.native" || fail "$prefix-$row native compile failed"
        chmod +x "$B/$prefix-$row.native"
        set +e
        nat_val=$(timeout 10 "$B/$prefix-$row.native")
        nat_rc=$?
        set -e
        [ "$nat_rc" = "$status" ] || fail "$prefix-$row $unit.$function native exit=$nat_rc want=$status"

        # 2. Lower named function to sm_121 SASS (cached per unit.function)
        sf="$B/fn-$unit-$function.sass"
        if [ ! -f "$sf" ]; then
            "$B/irsm121" "$function" < "$B/$unit.ir" > "$sf" 2> "$sf.err" || fail "$unit.$function irsm121 exited $?"
            [ ! -s "$sf.err" ] || fail "$unit.$function irsm121 stderr"
            "$B/sm121dis" "$sf" > /dev/null || fail "$unit.$function sm121dis failed"
            "$B/bwhz_cli" "$sf" > /dev/null || fail "$unit.$function bwhz_cli failed"
        fi

        # 3. Execute raw 128-bit sm_121 SASS on independent simulator
        # shellcheck disable=SC2086
        sim_out=$("$B/sim_sm121" "$sf" $sim_args) || fail "$prefix-$row $unit.$function sim_sm121 crashed"
        sim_val=${sim_out% *}
        sim_st=${sim_out#* }
        [ "$sim_st" = "$nat_rc" ] || fail "$prefix-$row $unit.$function status=$sim_st want=$nat_rc"
        if [ "$nat_rc" = 0 ]; then
            [ "$sim_val" = "$nat_val" ] || fail "$prefix-$row $unit.$function result=$sim_val want=$nat_val"
        else
            [ "$sim_val" = 0 ] || fail "$prefix-$row $unit.$function trapped result=$sim_val want=0"
        fi
    done < "$table"
    eval "${prefix}_count=$row"
    eval "${prefix}_traps=$traps"
}

run_table seed/wasm/cases.tsv case
[ "$case_count" = 129 ] || fail "cases.tsv count=$case_count want=129"
run_table seed/spirv/demo.tsv demo
run_table seed/spirv/regression.tsv regr
say "PASS differential parity cases=$case_count (traps=$case_traps) demo=$demo_count regression=$regr_count"

# /lab/ axpy.om checks: single run, 1024-thread SIMT grid (1,048,576 elements), add->sub control, monk_check & hazard controls
ax_one=$("$B/sim_sm121" "$B/axpy.sass" 3 0 1000)
[ "$ax_one" = "2498500 0" ] || fail "axpy single got '$ax_one' want '2498500 0'"
ax_grid=$("$B/sim_sm121" --axpy-grid "$B/axpy.sass" 3 1048576 1024)
[ "$ax_grid" = "2748777496576 0" ] || fail "axpy grid got '$ax_grid' want '2748777496576 0'"

# Negative control 1: add -> sub in axpy.om must mismatch
sed 's/^ret add mul a x y$/ret sub mul a x y/' apps/aienos-site/om/lab-page/axpy.om > "$B/axpy-mut.om"
! cmp -s apps/aienos-site/om/lab-page/axpy.om "$B/axpy-mut.om" || fail 'axpy mutant did not apply'
{ printf 'ir\n'; cat "$B/axpy-mut.om"; } | "$OMC" > "$B/axpy-mut.ir"
"$B/irsm121" < "$B/axpy-mut.ir" > "$B/axpy-mut.sass"
ax_mut=$("$B/sim_sm121" --axpy-grid "$B/axpy-mut.sass" 3 1048576 1024)
[ "$ax_mut" = "549754241024 0" ] || fail "axpy mutant got '$ax_mut' want '549754241024 0'"
say "PASS axpy.om single=2498500 grid_1048576=2748777496576 mutant_sub=549754241024"

# monk_check on axpy.sass + 2 negative controls (1-byte tamper exit 12, stall shave exit 17)
"$B/hxp1_id" "$B/axpy.sass" "$B/axpy.sass" > "$B/axpy.hxp1"
"$B/monk_check" "$B/axpy.sass" "$B/axpy.sass" "$B/axpy.hxp1" > "$B/monk.out" || fail "monk_check failed: $(cat "$B/monk.out")"
say "PASS $(cat "$B/monk.out")"

cp "$B/axpy.sass" "$B/axpy-tamper.sass"
printf '\377' | dd of="$B/axpy-tamper.sass" bs=1 seek=0 conv=notrunc status=none
set +e; "$B/monk_check" "$B/axpy.sass" "$B/axpy-tamper.sass" "$B/axpy.hxp1" > "$B/monk-nc1.out" 2>&1; rc1=$?; set -e
[ "$rc1" = 12 ] || fail "monk tamper control exited $rc1 want 12"

# Negative control: shave wait mask at pc=5 (byte 5*16 + 14 = 94: wt=3 -> wt=0) must trip BOTH bwhz_cli (exit 1) and monk_check (exit 17)
cp "$B/axpy.sass" "$B/axpy-nowait.sass"
printf '\000' | dd of="$B/axpy-nowait.sass" bs=1 seek=94 conv=notrunc status=none
set +e; "$B/bwhz_cli" "$B/axpy-nowait.sass" > /dev/null 2>&1; rch=$?; set -e
[ "$rch" = 1 ] || fail "bwhz wait-shave control exited $rch want 1"
"$B/hxp1_id" "$B/axpy.sass" "$B/axpy-nowait.sass" > "$B/axpy-nowait.hxp1"
set +e; "$B/monk_check" "$B/axpy.sass" "$B/axpy-nowait.sass" "$B/axpy-nowait.hxp1" > "$B/monk-nc2.out" 2>&1; rc2=$?; set -e
[ "$rc2" = 17 ] || fail "monk wait-shave control exited $rc2 want 17"
# Negative control: shave ISETP stall at pc=7 (byte 7*16 + 13 = 125: 0xda -> 0xcc = stall 6 < 13) must trip bwhz_cli (exit 1)
cp "$B/axpy.sass" "$B/axpy-isetp6.sass"
printf '\314' | dd of="$B/axpy-isetp6.sass" bs=1 seek=125 conv=notrunc status=none
set +e; "$B/bwhz_cli" "$B/axpy-isetp6.sass" > /dev/null 2>&1; rci=$?; set -e
[ "$rci" = 1 ] || fail "bwhz isetp-stall-shave control exited $rci want 1"
say "PASS negative controls: monk_tamper=12 bwhz_wait_shave=1 monk_wait_shave=17 bwhz_isetp_shave=1"

# Refusal classes (matching irwasm/irspirv, empty stdout required)
refusals=0
refuse() {
    name=$1; expected=$2; class=$3; shift 3
    set +e
    "$B/irsm121" "$@" < "$B/$name.ir" > "$B/$name.refused" 2> "$B/$name.err"
    rc=$?
    set -e
    [ "$rc" = "$expected" ] || fail "$name exit $rc want $expected"
    [ ! -s "$B/$name.refused" ] || fail "$name wrote stdout on refusal"
    printf 'irsm121: %s\n' "$class" > "$B/expected.err"
    cmp "$B/expected.err" "$B/$name.err" || fail "$name stderr mismatch: $(cat "$B/$name.err")"
    refusals=$((refusals+1))
}
bytecase() {
    name=$1; offset=$2; bytes=$3; code=$4; class=$5
    cp "$B/mutant.ir" "$B/$name.ir"
    printf '%b' "$bytes" | dd of="$B/$name.ir" bs=1 seek="$offset" conv=notrunc status=none
    refuse "$name" "$code" "$class"
}
bytecase bad-magic 0 '\130' 20 MAGIC
bytecase version2 7 '\002' 21 VERSION
bytecase version6 7 '\006' 21 VERSION
bytecase unsupported-op 38 '\007' 24 UNSUPPORTED_OP
bytecase unknown-op 38 '\036' 24 UNSUPPORTED_OP
bytecase unsupported-tag 18 '\012' 25 UNSUPPORTED_TAG
bytecase unknown-tag 18 '\015' 25 UNSUPPORTED_TAG
bytecase bad-register 44 '\003' 26 INVALID
bytecase undefined-register 42 '\002' 26 INVALID
bytecase nonascii-name 11 '\377' 26 INVALID
bytecase oversized-count 8 '\041' 23 CAPACITY
size=$(wc -c < "$B/mutant.ir")
dd if="$B/mutant.ir" of="$B/truncated.ir" bs=1 count=$((size-1)) status=none
refuse truncated 22 TRUNCATED
: > "$B/empty.ir"
refuse empty 22 TRUNCATED
cp "$B/mutant.ir" "$B/trailing.ir"
printf x >> "$B/trailing.ir"
refuse trailing 27 TRAILING
dd if=/dev/zero of="$B/oversized.ir" bs=2620252 count=1 status=none
refuse oversized 23 CAPACITY
cp "$B/mutant.ir" "$B/usage.ir"
refuse usage 29 USAGE foo bar
cp "$B/mutant.ir" "$B/nofn.ir"
refuse nofn 30 NO_FUNCTION nonexistent_fn
say "PASS refusals=$refusals (all exit codes matched, stdout empty)"

say "PASS IRSM121 HOST_VERIFIED cases=$case_count demo=$demo_count regr=$regr_count modules=$modules refusals=$refusals PHYSICAL_GB10=NOT_RUN"
