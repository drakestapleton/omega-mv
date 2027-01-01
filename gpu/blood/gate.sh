#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Checks for the Blood @kernel compiler. Run from the repository root.
#   gate.sh host   build it, compile the test kernels, refuse what it must refuse. Opens no device.
#   gate.sh gpu    also run the kernels on the Spark GPU against the CPU, then run sabotaged
#                  compilers, which the same test must catch.
# GRID_DIR, optional: the gpu directory of a CUDA.blood checkout. Adds its grid kernels and CPU reference.
# ROUNDS, optional: 393216 checked values per round (default 20).
set -eu
mode=${1:-host}
case $mode in host|gpu) ;; *) echo "usage: gate.sh host|gpu" >&2; exit 2;; esac
OMC=${OMC:-seed/out/omc}
d=gpu/blood
t=$(mktemp -d "${TMPDIR:-/tmp}/blood-gate.XXXXXX")
trap 'rm -rf "$t"' EXIT
fail() { echo "BLOOD_KERNEL_GATE FAIL $*" >&2; exit 1; }

build() { # out, driver line or empty, sources
  o=$1; h=$2; shift 2
  { echo om2; if [ -n "$h" ]; then echo "$h"; fi; cat "$@"; } > "$o.om"
  "$OMC" --out "$o" < "$o.om" 2> "$o.log" || { cat "$o.log" >&2; fail "build $(basename "$o")"; }
  chmod +x "$o"
}

build "$t/kernel" '' gpu/spark/cubin_pack.om $d/kernel.om $d/kernel_main.om
for k in divide branches whole; do
  "$t/kernel" $k < $d/tests/ops.blood > "$t/$k.cubin" || fail "compile $k"
  "$t/kernel" $k < $d/tests/ops.blood | cmp -s - "$t/$k.cubin" || fail "two builds of $k differ"
  "$OMC" --inspect-cubin < "$t/$k.cubin" | grep -q 'target: sm_121' || fail "inspect $k"
done

# Each body must be refused with status 3 at the line given, and write no output.
n=0
refuse() { # line, text that the message must hold, body
  printf 'namespace t\n@device fn w(p: std.gpu.Ptr<f64>) -> f64 {\n  p[0] = 1.0\n  1.0\n}\n@device fn r(a: f64) -> f64 { r(a) }\n@device fn e(a: f64) -> f64 { if a > 0.0 { return a } }\n@kernel("k")\nfn k(p: std.gpu.Ptr<f64>, u: u64, n: u32) {\n%s\n}\n' "$3" > "$t/r.blood"
  s=0; "$t/kernel" k < "$t/r.blood" > "$t/r.out" 2> "$t/r.err" || s=$?
  [ $s = 3 ] && [ ! -s "$t/r.out" ] || fail "accepted: $3"
  grep -q "line $1: .*$2" "$t/r.err" || { cat "$t/r.err" >&2; fail "wrong reason for: $3"; }
  n=$((n+1))
}
refuse 10 'loops' 'for i in 0..n { }'
refuse 10 'types' 'let a = 1.0 + n'
refuse 10 'comparing u64' 'if u < u { return }'
refuse 10 'whole numbers' 'let a = n / 2'
refuse 10 'no longer Blood' 'let mut a = 1.0'
refuse 10 'cannot be assigned' 'n = 3'
refuse 10 'unknown name' 'let a = b'
refuse 10 'no @device function' 'let a = f(1.0)'
refuse 3  'writes memory' 'let a = w(p)'
refuse 6  'calls itself' 'let a = r(1.0)'
refuse 7  'without a value' 'let a = e(1.0)'
refuse 10 'does not fit' 'let a: u32 = 4294967296'
refuse 10 'number a type' 'let a = 1'
refuse 10 'inside && or ||' 'if n > 1 && p[n] > 0.0 { return }'
refuse 10 'different types' 'let a = n < n < n'
refuse 10 'need bool' 'let a = n && n'
refuse 10 'not supported yet' 'let a = std.gpu.barrier()'
refuse 10 'expected the end' 'let a = 1.0 2.0'
refuse 11 'bracket' 'let a = (1.0 + 2.0'
echo "BLOOD_KERNEL_HOST PASS kernels=3 refusals=$n"
[ "$mode" = gpu ] || exit 0

xids() { { sudo -n dmesg 2>/dev/null || journalctl -k --since today 2>/dev/null; } | grep -c 'NVRM: Xid' || true; }
before=$(xids)
build "$t/ops" 'driver spark' $d/kernel.om $d/run_ops.om
"$t/ops" "${ROUNDS:-20}" < $d/tests/ops.blood || fail "GPU and CPU differ"

# Sabotage: one line changed per compiler. The test must report a difference (status 1).
c=0
sabotage() { # name, sed program
  sed "$2" $d/kernel.om > "$t/mutant.om"
  cmp -s $d/kernel.om "$t/mutant.om" && fail "sabotage $1 changed nothing"
  build "$t/bad" 'driver spark' "$t/mutant.om" $d/run_ops.om
  s=0; "$t/bad" 4 < $d/tests/ops.blood 2> "$t/bad.err" || s=$?
  [ $s = 1 ] || fail "sabotage $1 was not caught (status $s)"
  c=$((c+1))
}
sabotage division-not-corrected 's/^  ret bg_d BGI_DFMA r1 y q1$/  ret q0/'
sabotage tiny-results-not-raised 's/bg_pair up bg_ui 0/bg_pair bg_ui 0 bg_ui 0/'
sabotage tiny-results-not-lowered 's/bg_pair dn bg_ui 0/bg_pair bg_ui 0 bg_ui 0/'
sabotage all-ones-divisor 's/^  y = bg_pair yl yh$/  y = y2/'
sabotage sign-lost 's/^  rs = bg_or add r 1 sign$/  rs = add r 1/'
sabotage nan-low-word 's/bg_or add b 1 nan/add b 1/'
sabotage late-reads '/^  bg_mark [abc] 2 shl 1 s false$/d'
sabotage product-high-word 's/^    bg_emit BGI_IMAD add d 1 add a 1 b add d 1 0 1$/    note removed/'

if [ -n "${GRID_DIR:-}" ]; then
  build "$t/grid" 'driver spark' $d/kernel.om $d/run_grid.om
  "$OMC" --out "$t/oracle" < "$GRID_DIR/oracle.om" 2> "$t/oracle.log" || fail "build the CPU reference"
  chmod +x "$t/oracle"
  for i in 1 2 3 4; do
    "$t/oracle" $i > "$t/in" 3> "$t/ref"
    "$t/grid" "$GRID_DIR/grid/kernels.blood" "$t/in" > "$t/out" 2> "$t/err" || { cat "$t/err" >&2; fail "grid case $i"; }
    cmp "$t/ref" "$t/out" || fail "grid case $i differs"
  done
  sed 's|a \* x\[i\] + y\[i\]|a * x[i] - y[i]|' "$GRID_DIR/grid/kernels.blood" > "$t/wrong.blood"
  "$t/grid" "$t/wrong.blood" "$t/in" > "$t/out" 2>/dev/null || fail "run the wrong grid kernel"
  cmp -s "$t/ref" "$t/out" && fail "the wrong grid kernel was not caught"
  echo "BLOOD_KERNEL_GRID PASS cases=4 kernels=3"
else
  echo "BLOOD_KERNEL_GRID NOT_RUN GRID_DIR is not set"
fi
delta=$(( $(xids) - before ))
[ $delta = 0 ] || fail "XID_DELTA=$delta"
echo "BLOOD_KERNEL_GPU PASS MICROKERNEL_SASS_PASS sabotage_caught=$c XID_DELTA=0"
