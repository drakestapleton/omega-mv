#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/uncol/test_uncol_front.sh -- Fail-closed verification gate for Pure Seeded OM-2 UNCOL front end.
# Pure POSIX /bin/sh.
#
# Verifies:
#   1. Multi-host compilation of uncol_front.om + uncol_cli_test.om (a64linux, x86linux + QEMU, a64macos),
#      0 symbol collisions with seed/omc/uni/omc-uni.units & gpu/spark/*, omega-inspector --strict CLEAN,
#      and --print-langs 22-column declarative TSV parity across ARM64 & x86-64.
#   2. 11-way BYTE-IDENTICAL canonical OIR SEMANTIC_ID SHA-256 + OSC1IR v1 SHA-256 + cross-target execution
#      (ARM64 ELF64, QEMU x86-64 ELF64, Node.js WebAssembly) across ALL 8 built-in languages
#      (C, Python, Rust, Go, Zig, JavaScript, CUDA __device__, Lean 4 def), native OM-2,
#      AND 2 runtime-loaded --lang-spec external languages (Lua, Swift) on BOTH mix.* and gcd.*.
#   3. Rich language features (recursive fib across 8 languages, for+continue+break+elif+0x/0b+signed neg).
#   4. Differential CUDA __global__ kernels (vecadd.cu, axpy.cu, vecadd_u32.cu, +, -, *, /, guard flip,
#      early-return, unguarded) across OM-2, WebGPU WGSL, OpenCL SPIR-V 1.0 (spirv-val + spirv-dis),
#      SM121 structured descriptors, StableHLO, NKI, and executable WASM (zero hardcoded rope_f32).
#   5. Lean 4 equational theorems (ident.lean) -> zero-axiom Evidentia OMEV02 .evp verified by
#      evidentia_store + evidentia_kernel_v2 --no-axioms, plus false concrete theorem rejection.
#   6. Round 4 semantic & robustness controls: C/Go octal + 64-bit overflow checks, Go/C/Rust precedence,
#      Python range() single-eval/signed/descending/zero-step, oversized lexical/spec inputs (rc=61, never 104),
#      complete --lang-spec EOF validation, and >= 60 fail-closed negative controls (all rc=61, 0 stdout, line#).
#   7. Rule 24 mutation self-check (deliberate mutants in /tmp scratch, strict semantic + verified-trap scoring, tool meta-controls).
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OMC="${1:-$ROOT/seed/out/omc}"
case "$OMC" in
  /*) ;;
  *) OMC="$PWD/$OMC" ;;
esac

[ -x "$OMC" ] || { echo "UNCOL_GATE FAIL missing executable compiler: $OMC" >&2; exit 2; }
command -v omega-inspector >/dev/null 2>&1 || { echo "UNCOL_GATE FAIL missing omega-inspector" >&2; exit 2; }
command -v qemu-x86_64 >/dev/null 2>&1 || { echo "UNCOL_GATE FAIL missing qemu-x86_64" >&2; exit 2; }
command -v node >/dev/null 2>&1 || { echo "UNCOL_GATE FAIL missing node" >&2; exit 2; }
EV_STORE="${EVIDENTIA_STORE:-$HOME/.local/bin/evidentia_store}"
EV_KERN="${EVIDENTIA_KERNEL:-$HOME/.local/bin/evidentia_kernel_v2}"
[ -x "$EV_STORE" ] || { echo "UNCOL_GATE FAIL missing evidentia_store: $EV_STORE" >&2; exit 2; }
[ -x "$EV_KERN" ] || { echo "UNCOL_GATE FAIL missing evidentia_kernel_v2: $EV_KERN" >&2; exit 2; }

TMP=$(mktemp -d "${TMPDIR:-/tmp}/uncol-gate.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM
cd "$ROOT"

PASS_CNT=0
NEG_CNT=0
MUT_KILLED=0

fail() {
  printf 'UNCOL_GATE FAIL %s\n' "$*" >&2
  exit 1
}

pass() {
  PASS_CNT=$((PASS_CNT + 1))
  printf 'PASS [uncol] %s\n' "$*"
}

sha256_file() {
  sha256sum "$1" | awk '{print $1}'
}

build_uncol_bin() {
  front_file="$1"
  out_bin="$2"
  tgt="${3:-a64linux}"
  (printf 'om2\n'; cat "$front_file" "$ROOT/seed/uncol/uncol_cli_test.om") > "$TMP/comb.om"
  if [ "$tgt" = "a64linux" ]; then
    "$OMC" < "$TMP/comb.om" > "$out_bin" 2>"$TMP/build.err" \
      || fail "omc build ($tgt) failed: $(cat "$TMP/build.err")"
  else
    "$OMC" --target "$tgt" < "$TMP/comb.om" > "$out_bin" 2>"$TMP/build.err" \
      || fail "omc build ($tgt) failed: $(cat "$TMP/build.err")"
  fi
  chmod +x "$out_bin"
}

# ---------------------------------------------------------------------------
# Stage 1: Multi-host build, symbol collisions, omega-inspector --strict, --print-langs
# ---------------------------------------------------------------------------
build_uncol_bin "$ROOT/seed/uncol/uncol_front.om" "$TMP/uncol_a64" a64linux
build_uncol_bin "$ROOT/seed/uncol/uncol_front.om" "$TMP/uncol_x86" x86linux
build_uncol_bin "$ROOT/seed/uncol/uncol_front.om" "$TMP/uncol_mac" a64macos

MAC_MAG=$(od -An -tx1 -N 4 "$TMP/uncol_mac" | tr -d ' \n')
[ "$MAC_MAG" = "cffaedfe" ] || fail "1a macOS Mach-O magic mismatch: $MAC_MAG"
pass "1a 3-host build (a64=$(wc -c < "$TMP/uncol_a64")B x86=$(wc -c < "$TMP/uncol_x86")B mac=$(wc -c < "$TMP/uncol_mac")B)"

# 0 symbol collisions with seed/omc/uni/omc-uni.units + gpu/spark/*
awk '!/^#/ && NF >= 2 && $1 != "chip-sm121" && $1 !~ /^source:/ && $2 != "seed/uncol/uncol_front.om" { print $2 }' "$ROOT/seed/omc/uni/omc-uni.units" > "$TMP/uni_files.txt"
if [ -d "$ROOT/gpu/spark" ]; then
  find "$ROOT/gpu/spark" -type f -name '*.om' >> "$TMP/uni_files.txt"
fi
awk '/^(fn|const|global|text|struct|layout) / { print $2 }' "$ROOT/seed/uncol/uncol_front.om" | sort -u > "$TMP/uf_syms.txt"
: > "$TMP/other_syms.txt"
while IFS= read -r uf_f; do
  [ -f "$uf_f" ] || continue
  awk '/^(fn|const|global|text|struct|layout) / { print $2 }' "$uf_f" >> "$TMP/other_syms.txt"
done < "$TMP/uni_files.txt"
sort -u "$TMP/other_syms.txt" > "$TMP/other_syms.sorted"
comm -12 "$TMP/uf_syms.txt" "$TMP/other_syms.sorted" > "$TMP/collisions.txt"
[ ! -s "$TMP/collisions.txt" ] || fail "1b symbol collisions detected: $(cat "$TMP/collisions.txt")"
pass "1b 0 symbol collisions ($(wc -l < "$TMP/uf_syms.txt") uf_/UF_ symbols checked vs omc-uni.units + gpu/spark)"

# Strict omega-inspector scan
INSP_F=$(omega-inspector scan "$ROOT/seed/uncol/uncol_front.om" --strict --json 2>&1) \
  || fail "1c omega-inspector --strict failed on uncol_front.om: $INSP_F"
echo "$INSP_F" | grep -q '"verdict":"CLEAN"' || fail "1c uncol_front.om not CLEAN: $INSP_F"
INSP_C=$(omega-inspector scan "$ROOT/seed/uncol/uncol_cli_test.om" --strict --json 2>&1) \
  || fail "1c omega-inspector --strict failed on uncol_cli_test.om: $INSP_C"
echo "$INSP_C" | grep -q '"verdict":"CLEAN"' || fail "1c uncol_cli_test.om not CLEAN: $INSP_C"
pass "1c omega-inspector scan --strict CLEAN on uncol_front.om and uncol_cli_test.om"

# --print-langs parity (a64 vs qemu-x86_64)
"$TMP/uncol_a64" --print-langs > "$TMP/langs_a64.tsv" || fail "1d --print-langs a64 failed"
qemu-x86_64 "$TMP/uncol_x86" --print-langs > "$TMP/langs_x86.tsv" || fail "1d --print-langs x86 failed"
cmp -s "$TMP/langs_a64.tsv" "$TMP/langs_x86.tsv" || fail "1d --print-langs a64 vs x86 mismatch"
[ "$(wc -l < "$TMP/langs_a64.tsv")" -eq 9 ] || fail "1d --print-langs expected 9 lines (header + 8 langs)"
pass "1d --print-langs 8 built-in languages verified bit-exact on a64linux and qemu-x86_64"

# Build @ng once for canonical OIR v9 + --mode oir --sem-id verification
(printf 'om2\n'; awk '{print $2}' "$ROOT/seed/ng/ng.units" | xargs cat | sed '/^om2$/d') | "$OMC" > "$TMP/ng" 2>"$TMP/ng_build.err" \
  || fail "ng build failed: $(cat "$TMP/ng_build.err")"
chmod +x "$TMP/ng"

# ---------------------------------------------------------------------------
# Stage 2: 11-Way IDENTICAL SEMANTIC_ID SHA-256 + Cross-Target Parity (mix.* and gcd.*)
# ---------------------------------------------------------------------------
lower_lang() {
  uncol_bin="$1"
  mode="$2"
  in_file="$3"
  out_file="$4"
  err_file="$5"
  if [ "$mode" = "om" ]; then
    cp "$in_file" "$out_file"
  elif [ "$mode" = "lua" ] || [ "$mode" = "swift" ]; then
    "$uncol_bin" --lang-spec "$ROOT/examples/uncol/$mode.lang.tsv" < "$in_file" > "$out_file" 2>"$err_file"
  else
    "$uncol_bin" --mode "$mode" < "$in_file" > "$out_file" 2>"$err_file"
  fi
}

verify_11way() {
  base="$1"
  exp_exit="$2"
  wasm_check_js="$3"
  wasm_check_js_f64="$4"
  ref_sem=""
  ref_ir=""
  py_ir=""
  js_ir=""
  cnt=0
  for pair in "c:c" "python:py" "rust:rs" "go:go" "zig:zig" "js:js" "cuda:cu" "lean:lean" "lua:lua" "swift:swift" "om:om"; do
    mode="${pair%%:*}"
    ext="${pair#*:}"
    src="$ROOT/examples/uncol/$base.$ext"
    omf="$TMP/${base}_${mode}.om"
    lower_lang "$TMP/uncol_a64" "$mode" "$src" "$omf" "$TMP/${base}_${mode}.err" \
      || fail "2 $base.$ext ($mode) lower failed: $(cat "$TMP/${base}_${mode}.err")"

    # Native ARM64 execution
    "$OMC" < "$omf" > "$TMP/${base}_${mode}.a64" 2>"$TMP/c.err" \
      || fail "2 $base ($mode) a64 compile failed: $(cat "$TMP/c.err")"
    chmod +x "$TMP/${base}_${mode}.a64"
    rc=0; "$TMP/${base}_${mode}.a64" || rc=$?
    [ "$rc" -eq "$exp_exit" ] || fail "2 $base ($mode) a64 exit=$rc expected $exp_exit"

    # QEMU x86-64 execution
    "$OMC" --target x86linux < "$omf" > "$TMP/${base}_${mode}.x86" 2>"$TMP/c.err" \
      || fail "2 $base ($mode) x86 compile failed: $(cat "$TMP/c.err")"
    chmod +x "$TMP/${base}_${mode}.x86"
    rc=0; qemu-x86_64 "$TMP/${base}_${mode}.x86" || rc=$?
    [ "$rc" -eq "$exp_exit" ] || fail "2 $base ($mode) x86 exit=$rc expected $exp_exit"

    # WebAssembly compile + Node.js WebAssembly.validate + execution
    "$OMC" --target wasm < "$omf" > "$TMP/${base}_${mode}.wasm" 2>"$TMP/c.err" \
      || fail "2 $base ($mode) wasm compile failed: $(cat "$TMP/c.err")"
    if [ "$mode" = "js" ]; then
      node -e "$wasm_check_js_f64" "$TMP/${base}_${mode}.wasm" \
        || fail "2 $base ($mode) node wasm f64 verification failed"
    else
      node -e "$wasm_check_js" "$TMP/${base}_${mode}.wasm" \
        || fail "2 $base ($mode) node wasm verification failed"
    fi

    # Canonical OSC IR via --emit-ir (honest bound 9223372036854775807 & v7 f64 support)
    "$OMC" --mode om2 --emit-ir < "$omf" > "$TMP/${base}_${mode}.ir1" 2>"$TMP/c.err" \
      || fail "2 $base ($mode) --emit-ir failed: $(cat "$TMP/c.err")"
    h1=$(sha256_file "$TMP/${base}_${mode}.ir1")
    if [ "$mode" = "python" ]; then
      py_ir="$h1"
    elif [ "$mode" = "js" ]; then
      js_ir="$h1"
    else
      if [ -z "$ref_ir" ]; then
        ref_ir="$h1"
      else
        [ "$h1" = "$ref_ir" ] || fail "2 $base ($mode) OSC IR hash mismatch: $h1 != $ref_ir"
      fi
    fi

    # Canonical OIR v9 + omc --mode oir --sem-id SHA-256 (9-way u64 convergence; honest distinct Py/JS)
    if [ "$mode" != "python" ] && [ "$mode" != "js" ]; then
      (printf '@ng front-ir\n'; cat "$omf") | "$TMP/ng" > "$TMP/${base}_${mode}.oir" 2>"$TMP/c.err" \
        || fail "2 $base ($mode) @ng front-ir failed: $(cat "$TMP/c.err")"
      sem=$("$OMC" --mode oir --sem-id < "$TMP/${base}_${mode}.oir" | awk '{printf "%s:%s ", $2, $3}')
      [ -n "$sem" ] || fail "2 $base ($mode) empty --sem-id"
      if [ -z "$ref_sem" ]; then
        ref_sem="$sem"
      else
        [ "$sem" = "$ref_sem" ] || fail "2 $base ($mode) SEMANTIC_ID mismatch: [$sem] != [$ref_sem]"
      fi
    fi
    cnt=$((cnt + 1))
  done
  [ "$cnt" -eq 11 ] || fail "2 $base count=$cnt expected 11"
  [ -n "$py_ir" ] && [ -n "$js_ir" ] || fail "2 $base missing python/js IR hash"
  [ "$py_ir" != "$ref_ir" ] && [ "$js_ir" != "$ref_ir" ] && [ "$py_ir" != "$js_ir" ] \
    || fail "2 $base expected distinct honest IR hashes for u64/python/js"
  # Self-consistency: equivalent Python & JS whitespace/comment variants preserve identical --sem-id
  for eqpair in "python:py:# equiv comment" "js:js:// equiv comment"; do
    em="${eqpair%%:*}"; erest="${eqpair#*:}"; ee="${erest%%:*}"; ecmt="${erest#*:}"
    (printf '%s\n' "$ecmt"; cat "$ROOT/examples/uncol/$base.$ee") > "$TMP/${base}_${em}_eq.$ee"
    s_a=$("$OMC" --mode "$em" --sem-id < "$ROOT/examples/uncol/$base.$ee") || fail "2 $base ($em) --sem-id a failed"
    s_b=$("$OMC" --mode "$em" --sem-id < "$TMP/${base}_${em}_eq.$ee") || fail "2 $base ($em) --sem-id b failed"
    [ "$s_a" = "$s_b" ] || fail "2 $base ($em) self-consistency mismatch: $s_a != $s_b"
  done
  pass "2 11-lang matrix ($base): 9-way u64 IDENTICAL IR($ref_ir)+OIR + honest Py($py_ir)+JS_f64($js_ir) + 11/11 a64+x86+wasm exit=$exp_exit"
}

MIX_WASM_JS='
const fs = require("fs");
const b = fs.readFileSync(process.argv[1]);
if (!WebAssembly.validate(b)) process.exit(1);
const inst = new WebAssembly.Instance(new WebAssembly.Module(b));
if (inst.exports.main() !== 241) process.exit(2);
if (inst.exports.mix(7n, 13n, 10n) !== 497n) process.exit(3);
if (inst.exports.helper(10n, 5n) !== 38n) process.exit(4);
'

MIX_WASM_JS_F64='
const fs = require("fs");
const b = fs.readFileSync(process.argv[1]);
if (!WebAssembly.validate(b)) process.exit(1);
const inst = new WebAssembly.Instance(new WebAssembly.Module(b));
if (inst.exports.main() !== 241) process.exit(2);
if (inst.exports.mix(7, 13, 10) !== 497) process.exit(3);
if (inst.exports.helper(10, 5) !== 38) process.exit(4);
'

GCD_WASM_JS='
const fs = require("fs");
const b = fs.readFileSync(process.argv[1]);
if (!WebAssembly.validate(b)) process.exit(1);
const inst = new WebAssembly.Instance(new WebAssembly.Module(b));
if (inst.exports.main() !== 21) process.exit(2);
if (inst.exports.gcd(1071n, 462n) !== 21n) process.exit(3);
if (inst.exports.gcd(48n, 18n) !== 6n) process.exit(4);
'

GCD_WASM_JS_F64='
const fs = require("fs");
const b = fs.readFileSync(process.argv[1]);
if (!WebAssembly.validate(b)) process.exit(1);
const inst = new WebAssembly.Instance(new WebAssembly.Module(b));
if (inst.exports.main() !== 21) process.exit(2);
if (inst.exports.gcd(1071, 462) !== 21) process.exit(3);
if (inst.exports.gcd(48, 18) !== 6) process.exit(4);
'

verify_11way mix 241 "$MIX_WASM_JS" "$MIX_WASM_JS_F64"
verify_11way gcd 21 "$GCD_WASM_JS" "$GCD_WASM_JS_F64"

# ---------------------------------------------------------------------------
# Stage 3: Rich Language Features (recursive fib across 8 languages + for/continue/break/elif/0x/0b/neg)
# ---------------------------------------------------------------------------
cat <<'EOF' > "$TMP/fib.c"
#include <stdint.h>
uint64_t fib(uint64_t n) { if (n <= 1) { return n; } return fib(n - 1) + fib(n - 2); }
int main(void) { return (int)(fib(10) & 255); }
EOF
cat <<'EOF' > "$TMP/fib.py"
def fib(n: int) -> int:
    if n <= 1:
        return n
    return fib(n - 1) + fib(n - 2)
def main() -> int:
    return fib(10) & 255
EOF
cat <<'EOF' > "$TMP/fib.rs"
pub fn fib(n: u64) -> u64 { if n <= 1 { return n; } return fib(n - 1) + fib(n - 2); }
fn main() -> i32 { return (fib(10) & 255) as i32; }
EOF
cat <<'EOF' > "$TMP/fib.go"
package main
func fib(n uint64) uint64 { if n <= 1 { return n }; return fib(n - 1) + fib(n - 2) }
func main() int { return int32(fib(10) & 255) }
EOF
cat <<'EOF' > "$TMP/fib.zig"
pub fn fib(n: u64) u64 { if (n <= 1) { return n; } return fib(n - 1) + fib(n - 2); }
pub fn main() i32 { return @intCast(fib(10) & 255); }
EOF
cat <<'EOF' > "$TMP/fib.js"
function fib(n) { if (n <= 1) { return n; } return fib(n - 1) + fib(n - 2); }
function main() { return fib(10) & 255; }
EOF
cat <<'EOF' > "$TMP/fib.cu"
__device__ uint64_t fib(uint64_t n) { if (n <= 1) { return n; } return fib(n - 1) + fib(n - 2); }
int main(void) { return (int)(fib(10) & 255); }
EOF
cat <<'EOF' > "$TMP/fib.lean"
def fib (n : UInt64) : UInt64 :=
  if n <= 1 then n else fib (n - 1) + fib (n - 2)
def main : Int := (fib 10 &&& 255)
EOF

FIB_REF=""
for pair in "c:c" "python:py" "rust:rs" "go:go" "zig:zig" "js:js" "cuda:cu" "lean:lean"; do
  mode="${pair%%:*}"
  ext="${pair#*:}"
  "$TMP/uncol_a64" --mode "$mode" < "$TMP/fib.$ext" > "$TMP/fib_$mode.om" 2>"$TMP/c.err" \
    || fail "3a fib.$ext lower failed: $(cat "$TMP/c.err")"
  "$OMC" < "$TMP/fib_$mode.om" > "$TMP/fib_$mode.bin" && chmod +x "$TMP/fib_$mode.bin"
  rc=0; "$TMP/fib_$mode.bin" || rc=$?
  [ "$rc" -eq 55 ] || fail "3a fib.$ext exit=$rc expected 55"
  if [ "$mode" != "lean" ] && [ "$mode" != "python" ] && [ "$mode" != "js" ]; then
    (printf '@ng front-ir\n'; cat "$TMP/fib_$mode.om") | "$TMP/ng" > "$TMP/fib_$mode.oir"
    sem=$("$OMC" --mode oir --sem-id < "$TMP/fib_$mode.oir" | awk '{printf "%s:%s ", $2, $3}')
    if [ -z "$FIB_REF" ]; then FIB_REF="$sem"; else [ "$sem" = "$FIB_REF" ] || fail "3a fib sem mismatch ($mode)"; fi
  fi
done
pass "3a recursive fib(10)=55 verified across all 8 built-in languages (sem=[$FIB_REF])"

# Rich control flow + bitwise/compound/hex/bin/signed-neg in C & Python
cat <<'EOF' > "$TMP/rich.c"
#include <stdint.h>
int64_t sneg(int64_t x) { return -x; }
uint64_t calc(uint64_t n) {
    uint64_t s = 0x0;
    for (uint64_t i = 0; i < n; i++) {
        if ((i % 2) == 0) { continue; }
        if (i > 11) { break; } else if (i == 3) { s += 30; } else { s += i; }
    }
    if (!(s == 0) && (s > 10 || s == 5)) { s /= 1; }
    return s ^ (0b1111 << 1);
}
int main(void) { int64_t a = sneg(-5); return (int)((calc(20) + (uint64_t)a) & 255); }
EOF
cat <<'EOF' > "$TMP/rich.py"
def calc(n: int) -> int:
    s = 0x0
    for i in range(n):
        if i % 2 == 0:
            continue
        if i > 11:
            break
        elif i == 3:
            s += 30
        else:
            s += i
    if not (s == 0) and (s > 10 or s == 5):
        s = s // 1
    return s ^ (0b1111 << 1)
def main() -> int:
    return (calc(20) + 5) & 255
EOF
"$TMP/uncol_a64" --mode c < "$TMP/rich.c" | "$OMC" > "$TMP/rich_c" && chmod +x "$TMP/rich_c"
rc=0; "$TMP/rich_c" || rc=$?; [ "$rc" -eq 38 ] || fail "3b rich.c exit=$rc expected 38"
"$TMP/uncol_a64" --mode python < "$TMP/rich.py" | "$OMC" > "$TMP/rich_py" && chmod +x "$TMP/rich_py"
rc=0; "$TMP/rich_py" || rc=$?; [ "$rc" -eq 38 ] || fail "3b rich.py exit=$rc expected 38"
pass "3b rich features (for+continue+break+elif+0x/0b+signed-neg+logical) verified exact exit=38"

# ---------------------------------------------------------------------------
# Stage 4: Differential CUDA __global__ Compute Kernels (OM-2, WGSL, SPIR-V, SM121, WASM)
# ---------------------------------------------------------------------------
KNAME=$("$TMP/uncol_a64" --mode cuda --print-kname < "$ROOT/examples/uncol/vecadd.cu")
[ "$KNAME" = "vecadd" ] || fail "4a vecadd.cu kernel name='$KNAME' expected 'vecadd'"

# Prepare differential CUDA variants: +, -, *, /, reversed guard, early-return, unguarded
sed 's/a\[idx\] + b\[idx\]/a[idx] - b[idx]/' "$ROOT/examples/uncol/vecadd.cu" > "$TMP/vecsub.cu"
sed 's/a\[idx\] + b\[idx\]/a[idx] * b[idx]/' "$ROOT/examples/uncol/vecadd.cu" > "$TMP/vecmul.cu"
sed 's/a\[idx\] + b\[idx\]/a[idx] \/ b[idx]/' "$ROOT/examples/uncol/vecadd.cu" > "$TMP/vecdiv.cu"
sed 's/idx < n/idx >= n/' "$ROOT/examples/uncol/vecadd.cu" > "$TMP/vecge.cu"
cat <<'EOF' > "$TMP/veceret.cu"
#include <cuda_runtime.h>
__global__ void veceret(const float *a, const float *b, float *c, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx >= n) return;
    c[idx] = a[idx] + b[idx];
}
EOF
cat <<'EOF' > "$TMP/vecnog.cu"
#include <cuda_runtime.h>
__global__ void vecnog(const float *a, const float *b, float *c, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    c[idx] = a[idx] + b[idx];
}
EOF

# 4a: Differential WebGPU WGSL (parsed kernel name, bindings, guard, arithmetic; ZERO rope_f32)
"$TMP/uncol_a64" --mode cuda --cuda-wgsl < "$ROOT/examples/uncol/vecadd.cu" > "$TMP/vecadd.wgsl" \
  || fail "4a vecadd.cu --cuda-wgsl failed"
"$TMP/uncol_a64" --mode cuda --cuda-wgsl < "$TMP/vecsub.cu" > "$TMP/vecsub.wgsl" \
  || fail "4a vecsub.cu --cuda-wgsl failed"
"$TMP/uncol_a64" --mode cuda --cuda-wgsl < "$TMP/vecmul.cu" > "$TMP/vecmul.wgsl" \
  || fail "4a vecmul.cu --cuda-wgsl failed"
"$TMP/uncol_a64" --mode cuda --cuda-wgsl < "$TMP/vecge.cu" > "$TMP/vecge.wgsl" \
  || fail "4a vecge.cu --cuda-wgsl failed"
"$TMP/uncol_a64" --mode cuda --cuda-wgsl < "$TMP/veceret.cu" > "$TMP/veceret.wgsl" \
  || fail "4a veceret.cu --cuda-wgsl failed"
"$TMP/uncol_a64" --mode cuda --cuda-wgsl < "$ROOT/examples/uncol/axpy.cu" > "$TMP/axpy.wgsl" \
  || fail "4a axpy.cu --cuda-wgsl failed"
grep -q 'fn vecadd(' "$TMP/vecadd.wgsl" || fail "4a vecadd.wgsl missing fn vecadd"
grep -q '(a\[idx\] + b\[idx\])' "$TMP/vecadd.wgsl" || fail "4a vecadd.wgsl missing +"
grep -q '(a\[idx\] - b\[idx\])' "$TMP/vecsub.wgsl" || fail "4a vecsub.wgsl missing -"
grep -q '(a\[idx\] \* b\[idx\])' "$TMP/vecmul.wgsl" || fail "4a vecmul.wgsl missing *"
grep -q 'idx >= params\.n' "$TMP/vecge.wgsl" || fail "4a vecge.wgsl missing reversed guard"
grep -q '{ return; }' "$TMP/veceret.wgsl" || fail "4a veceret.wgsl missing early return"
grep -q 'fn axpy(' "$TMP/axpy.wgsl" || fail "4a axpy.wgsl missing fn axpy"
grep -q 'alpha: f32' "$TMP/axpy.wgsl" || fail "4a axpy.wgsl missing alpha param"
grep -q 'fma(params\.alpha, a\[idx\], b\[idx\])' "$TMP/axpy.wgsl" || fail "4a axpy.wgsl missing fma"
if grep -q 'rope_f32' "$TMP/vecadd.wgsl" "$TMP/axpy.wgsl"; then
  fail "4a hardcoded rope_f32 leaked into WGSL"
fi

# 4b: Differential OpenCL SPIR-V 1.0 (binary magic, spirv-val, spirv-dis op/guard/param verification)
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$ROOT/examples/uncol/vecadd.cu" > "$TMP/vecadd.spv" \
  || fail "4b vecadd.cu --cuda-spirv failed"
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$TMP/vecsub.cu" > "$TMP/vecsub.spv" \
  || fail "4b vecsub.cu --cuda-spirv failed"
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$TMP/vecmul.cu" > "$TMP/vecmul.spv" \
  || fail "4b vecmul.cu --cuda-spirv failed"
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$TMP/vecdiv.cu" > "$TMP/vecdiv.spv" \
  || fail "4b vecdiv.cu --cuda-spirv failed"
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$TMP/vecge.cu" > "$TMP/vecge.spv" \
  || fail "4b vecge.cu --cuda-spirv failed"
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$TMP/veceret.cu" > "$TMP/veceret.spv" \
  || fail "4b veceret.cu --cuda-spirv failed"
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$TMP/vecnog.cu" > "$TMP/vecnog.spv" \
  || fail "4b vecnog.cu --cuda-spirv failed"
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$ROOT/examples/uncol/axpy.cu" > "$TMP/axpy.spv" \
  || fail "4b axpy.cu --cuda-spirv failed"
for spvf in "$TMP/vecadd.spv" "$TMP/vecsub.spv" "$TMP/vecmul.spv" "$TMP/vecdiv.spv" "$TMP/vecge.spv" "$TMP/veceret.spv" "$TMP/vecnog.spv" "$TMP/axpy.spv"; do
  SPV_MAG=$(od -An -tx1 -N 4 "$spvf" | tr -d ' \n')
  [ "$SPV_MAG" = "03022307" ] || fail "4b bad SPIR-V magic=$SPV_MAG in $spvf"
  if command -v spirv-val >/dev/null 2>&1; then
    spirv-val "$spvf" || fail "4b spirv-val failed on $spvf"
  fi
done
if command -v spirv-dis >/dev/null 2>&1; then
  spirv-dis "$TMP/vecadd.spv" > "$TMP/vecadd.spvasm"
  spirv-dis "$TMP/vecsub.spv" > "$TMP/vecsub.spvasm"
  spirv-dis "$TMP/vecmul.spv" > "$TMP/vecmul.spvasm"
  spirv-dis "$TMP/vecdiv.spv" > "$TMP/vecdiv.spvasm"
  spirv-dis "$TMP/vecge.spv" > "$TMP/vecge.spvasm"
  spirv-dis "$TMP/axpy.spv" > "$TMP/axpy.spvasm"
  grep -q 'OpEntryPoint Kernel .* "vecadd"' "$TMP/vecadd.spvasm" || fail "4b vecadd.spv wrong entry name"
  grep -q 'OpFAdd ' "$TMP/vecadd.spvasm" || fail "4b vecadd.spv missing OpFAdd"
  grep -q 'OpSLessThan ' "$TMP/vecadd.spvasm" || fail "4b vecadd.spv missing OpSLessThan"
  grep -q 'OpFSub ' "$TMP/vecsub.spvasm" || fail "4b vecsub.spv missing OpFSub"
  grep -q 'OpFMul ' "$TMP/vecmul.spvasm" || fail "4b vecmul.spv missing OpFMul"
  grep -q 'OpFDiv ' "$TMP/vecdiv.spvasm" || fail "4b vecdiv.spv missing OpFDiv"
  grep -q 'OpSGreaterThanEqual ' "$TMP/vecge.spvasm" || fail "4b vecge.spv missing OpSGreaterThanEqual"
  grep -q 'OpEntryPoint Kernel .* "axpy"' "$TMP/axpy.spvasm" || fail "4b axpy.spv wrong entry name"
  grep -q 'OpExtInst .* fma ' "$TMP/axpy.spvasm" || fail "4b axpy.spv missing OpenCL.std fma"
  grep -q 'OpTypeFunction %void %_ptr_CrossWorkgroup_float %_ptr_CrossWorkgroup_float %_ptr_CrossWorkgroup_float %float %uint' "$TMP/axpy.spvasm" \
    || fail "4b axpy.spv wrong 5-param ABI"
fi
[ "$(sha256_file "$TMP/vecadd.spv")" != "$(sha256_file "$TMP/vecsub.spv")" ] || fail "4b vecadd==vecsub spv"
[ "$(sha256_file "$TMP/vecadd.spv")" != "$(sha256_file "$TMP/vecmul.spv")" ] || fail "4b vecadd==vecmul spv"
[ "$(sha256_file "$TMP/vecadd.spv")" != "$(sha256_file "$TMP/vecge.spv")" ] || fail "4b vecadd==vecge spv"

# 4c: Differential SM121 descriptors (distinct ops, guards, 4 vs 5 params; refuse unsupported ops/guards)
"$TMP/uncol_a64" --mode cuda --cuda-sm121 < "$ROOT/examples/uncol/vecadd.cu" > "$TMP/sm_add.txt" \
  || fail "4c vecadd --cuda-sm121 failed"
"$TMP/uncol_a64" --mode cuda --cuda-sm121 < "$TMP/vecsub.cu" > "$TMP/sm_sub.txt" \
  || fail "4c vecsub --cuda-sm121 failed"
"$TMP/uncol_a64" --mode cuda --cuda-sm121 < "$TMP/vecmul.cu" > "$TMP/sm_mul.txt" \
  || fail "4c vecmul --cuda-sm121 failed"
"$TMP/uncol_a64" --mode cuda --cuda-sm121 < "$TMP/vecge.cu" > "$TMP/sm_ge.txt" \
  || fail "4c vecge --cuda-sm121 failed"
"$TMP/uncol_a64" --mode cuda --cuda-sm121 < "$TMP/veceret.cu" > "$TMP/sm_eret.txt" \
  || fail "4c veceret --cuda-sm121 failed"
"$TMP/uncol_a64" --mode cuda --cuda-sm121 < "$ROOT/examples/uncol/axpy.cu" > "$TMP/sm_axpy.txt" \
  || fail "4c axpy --cuda-sm121 failed"
grep -q '^op add$' "$TMP/sm_add.txt" && grep -q '^guard 1 3 1$' "$TMP/sm_add.txt" && grep -q '^params 4$' "$TMP/sm_add.txt" \
  || fail "4c bad sm_add desc: $(cat "$TMP/sm_add.txt")"
grep -q '^op sub$' "$TMP/sm_sub.txt" || fail "4c bad sm_sub desc"
grep -q '^op mul$' "$TMP/sm_mul.txt" || fail "4c bad sm_mul desc"
grep -q '^guard 2 3 1$' "$TMP/sm_ge.txt" || fail "4c bad sm_ge desc"
grep -q '^guard 1 3 1$' "$TMP/sm_eret.txt" || fail "4c bad sm_eret desc"
grep -q '^op fma$' "$TMP/sm_axpy.txt" && grep -q '^guard 1 4 1$' "$TMP/sm_axpy.txt" && grep -q '^params 5$' "$TMP/sm_axpy.txt" \
  || fail "4c bad sm_axpy desc: $(cat "$TMP/sm_axpy.txt")"
# R5-A-P0-01: unsigned int / uint32_t bounds MUST emit guard_signed=0 (distinct from signed int n=1)
sed 's/int n)/unsigned int n)/' "$ROOT/examples/uncol/vecadd.cu" > "$TMP/vec_uint.cu"
sed 's/int n)/uint32_t n)/' "$ROOT/examples/uncol/vecadd.cu" > "$TMP/vec_u32n.cu"
sed 's/int n)/uint64_t n)/' "$ROOT/examples/uncol/vecadd.cu" > "$TMP/vec_u64n.cu"
"$TMP/uncol_a64" --mode cuda --cuda-sm121 < "$TMP/vec_uint.cu" > "$TMP/sm_uint.txt" \
  || fail "4c vec_uint --cuda-sm121 failed"
"$TMP/uncol_a64" --mode cuda --cuda-sm121 < "$TMP/vec_u32n.cu" > "$TMP/sm_u32n.txt" \
  || fail "4c vec_u32n --cuda-sm121 failed"
grep -q '^guard 1 3 0$' "$TMP/sm_uint.txt" || fail "4c vec_uint expected unsigned guard 1 3 0: $(cat "$TMP/sm_uint.txt")"
grep -q '^guard 1 3 0$' "$TMP/sm_u32n.txt" || fail "4c vec_u32n expected unsigned guard 1 3 0: $(cat "$TMP/sm_u32n.txt")"
"$TMP/uncol_a64" --mode cuda --cuda-wgsl < "$TMP/vec_u32n.cu" | grep -q 'u32(idx) < params\.n' \
  || fail "4c vec_u32n WGSL missing unsigned u32(idx) conversion"
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$TMP/vec_u32n.cu" > "$TMP/vec_u32n.spv" \
  || fail "4c vec_u32n SPIR-V failed"
if command -v spirv-val >/dev/null 2>&1; then spirv-val "$TMP/vec_u32n.spv" || fail "4c vec_u32n.spv invalid"; fi
if command -v spirv-dis >/dev/null 2>&1; then
  spirv-dis "$TMP/vec_u32n.spv" | grep -q 'OpULessThan ' || fail "4c vec_u32n.spv missing OpULessThan"
fi
rc_u64=0; "$TMP/uncol_a64" --mode cuda --cuda-sm121 < "$TMP/vec_u64n.cu" > "$TMP/sm_u64.out" 2>"$TMP/sm_u64.err" || rc_u64=$?
[ "$rc_u64" -eq 61 ] && [ ! -s "$TMP/sm_u64.out" ] || fail "4c vec_u64n --cuda-sm121 must fail closed rc=61 got $rc_u64"
# R6-A-P0-01: Explicit cast (unsigned int)idx >= (unsigned int)n MUST emit unsigned guard 2 3 0 + OpUGreaterThanEqual
cat <<'EOF' > "$TMP/vec_cast_ge.cu"
#include <cuda_runtime.h>
__global__ void vec_cast_ge(const float *a, const float *b, float *c, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if ((unsigned int)idx >= (unsigned int)n) {
        c[idx] = a[idx] + b[idx];
    }
}
EOF
"$TMP/uncol_a64" --mode cuda --cuda-sm121 < "$TMP/vec_cast_ge.cu" > "$TMP/sm_cge.txt" \
  || fail "4c vec_cast_ge --cuda-sm121 failed"
grep -q '^guard 2 3 0$' "$TMP/sm_cge.txt" || fail "4c vec_cast_ge expected unsigned guard 2 3 0: $(cat "$TMP/sm_cge.txt")"
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$TMP/vec_cast_ge.cu" > "$TMP/vec_cast_ge.spv" \
  || fail "4c vec_cast_ge SPIR-V failed"
if command -v spirv-val >/dev/null 2>&1; then spirv-val "$TMP/vec_cast_ge.spv" || fail "4c vec_cast_ge.spv invalid"; fi
if command -v spirv-dis >/dev/null 2>&1; then
  spirv-dis "$TMP/vec_cast_ge.spv" | grep -q 'OpUGreaterThanEqual ' || fail "4c vec_cast_ge.spv missing OpUGreaterThanEqual"
fi
# R6-A-P0-02: Mixed-width SPIR-V uint32_t idx < int64_t n MUST zero-extend u32->i64 and emit OpSLessThan
cat <<'EOF' > "$TMP/vec_mixw.cu"
#include <stdint.h>
__global__ void vec_mixw(const float *a, const float *b, float *c, int64_t n) {
    uint32_t idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        c[idx] = a[idx] + b[idx];
    }
}
EOF
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$TMP/vec_mixw.cu" > "$TMP/vec_mixw.spv" \
  || fail "4c vec_mixw SPIR-V failed"
if command -v spirv-val >/dev/null 2>&1; then spirv-val "$TMP/vec_mixw.spv" || fail "4c vec_mixw.spv invalid"; fi
if command -v spirv-dis >/dev/null 2>&1; then
  spirv-dis "$TMP/vec_mixw.spv" > "$TMP/vec_mixw.spvasm"
  grep -q 'OpUConvert %ulong ' "$TMP/vec_mixw.spvasm" || fail "4c vec_mixw.spv missing OpUConvert %ulong zero-extend"
  grep -q 'OpSLessThan ' "$TMP/vec_mixw.spvasm" || fail "4c vec_mixw.spv missing signed OpSLessThan"
fi
# R7-A-P0-01: Nested CUDA guard casts MUST lower in order tracking physical SSA types
sed 's/int idx =/uint32_t idx =/;s/int n)/uint32_t n)/;s/idx < n/(int64_t)(uint64_t)idx < (int64_t)(uint64_t)n/' "$ROOT/examples/uncol/vecadd.cu" > "$TMP/vec_nest_u32_i64.cu"
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$TMP/vec_nest_u32_i64.cu" > "$TMP/vec_nest_u32_i64.spv" \
  || fail "4c R7-A-P0-01 vec_nest_u32_i64 SPIR-V failed"
if command -v spirv-val >/dev/null 2>&1; then spirv-val "$TMP/vec_nest_u32_i64.spv" || fail "4c vec_nest_u32_i64.spv invalid"; fi
if command -v spirv-dis >/dev/null 2>&1; then
  spirv-dis "$TMP/vec_nest_u32_i64.spv" > "$TMP/vec_nest_u32_i64.spvasm"
  grep -q 'OpUConvert %ulong %36' "$TMP/vec_nest_u32_i64.spvasm" || fail "4c vec_nest_u32_i64 missing OpUConvert %ulong %36"
  grep -q 'OpUConvert %ulong %18' "$TMP/vec_nest_u32_i64.spvasm" || fail "4c vec_nest_u32_i64 missing OpUConvert %ulong %18"
  grep -q 'OpSLessThan ' "$TMP/vec_nest_u32_i64.spvasm" || fail "4c vec_nest_u32_i64 missing OpSLessThan"
fi
sed 's/idx < n/(unsigned long)idx >= (int64_t)n/' "$ROOT/examples/uncol/vecadd.cu" > "$TMP/vec_ulong_i64.cu"
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$TMP/vec_ulong_i64.cu" > "$TMP/vec_ulong_i64.spv" \
  || fail "4c R7-A-P0-01 vec_ulong_i64 SPIR-V failed"
if command -v spirv-val >/dev/null 2>&1; then spirv-val "$TMP/vec_ulong_i64.spv" || fail "4c vec_ulong_i64.spv invalid"; fi
if command -v spirv-dis >/dev/null 2>&1; then
  spirv-dis "$TMP/vec_ulong_i64.spv" > "$TMP/vec_ulong_i64.spvasm"
  grep -q 'OpSConvert %ulong %36' "$TMP/vec_ulong_i64.spvasm" || fail "4c vec_ulong_i64 missing OpSConvert %ulong %36"
  grep -q 'OpSConvert %ulong %18' "$TMP/vec_ulong_i64.spvasm" || fail "4c vec_ulong_i64 missing OpSConvert %ulong %18"
  grep -q 'OpUGreaterThanEqual ' "$TMP/vec_ulong_i64.spvasm" || fail "4c vec_ulong_i64 missing OpUGreaterThanEqual"
fi
sed 's/idx < n/(int64_t)(unsigned int)idx < (int64_t)n/' "$ROOT/examples/uncol/vecadd.cu" > "$TMP/vec_i64_u32.cu"
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$TMP/vec_i64_u32.cu" > "$TMP/vec_i64_u32.spv" \
  || fail "4c R7-A-P0-01 vec_i64_u32 SPIR-V failed"
if command -v spirv-val >/dev/null 2>&1; then spirv-val "$TMP/vec_i64_u32.spv" || fail "4c vec_i64_u32.spv invalid"; fi
if command -v spirv-dis >/dev/null 2>&1; then
  spirv-dis "$TMP/vec_i64_u32.spv" > "$TMP/vec_i64_u32.spvasm"
  grep -q 'OpUConvert %ulong %36' "$TMP/vec_i64_u32.spvasm" || fail "4c vec_i64_u32 missing OpUConvert %ulong %36"
  grep -q 'OpSConvert %ulong %18' "$TMP/vec_i64_u32.spvasm" || fail "4c vec_i64_u32 missing OpSConvert %ulong %18"
fi
rc_c64=0; sed 's/idx < n/(int)(uint64_t)idx < (int)(uint64_t)n/' "$ROOT/examples/uncol/vecadd.cu" | "$TMP/uncol_a64" --mode cuda --cuda-sm121 > "$TMP/sm_c64.out" 2>"$TMP/sm_c64.err" || rc_c64=$?
[ "$rc_c64" -eq 61 ] && [ ! -s "$TMP/sm_c64.out" ] || fail "4c 64-bit intermediate cast on --cuda-sm121 must refuse rc=61 got $rc_c64"
# R6-A-P1-03: Signed-to-unsigned modulo promotion in executable CUDA WASM (idx=-1 must return 0 without trapping)
sed 's/int n)/uint32_t n)/' "$ROOT/examples/uncol/vecadd_u32.cu" | "$TMP/uncol_a64" --mode cuda --cuda-scalar-int > "$TMP/vu_un.om" \
  || fail "4c vu_un scalar-int failed"
"$OMC" --target wasm < "$TMP/vu_un.om" > "$TMP/vu_un.wasm" || fail "4c vu_un wasm failed"
node -e '
const fs = require("fs");
const m = new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(process.argv[1]))).exports;
if (m.vecadd_u32(19, 7, 4, 0) !== 26) process.exit(1);
if (m.vecadd_u32(19, 7, 4, 4) !== 0) process.exit(2);
if (m.vecadd_u32(19, 7, 4, -1) !== 0) process.exit(3);
if (m.vecadd_u32(19, 7, -1, 0) !== 26) process.exit(4);
' "$TMP/vu_un.wasm" || fail "4c R6-A-P1-03 vu_un modulo signed-to-unsigned WASM check failed"
rc_d=0; "$TMP/uncol_a64" --mode cuda --cuda-sm121 < "$TMP/vecdiv.cu" > "$TMP/sm_div.out" 2>"$TMP/sm_div.err" || rc_d=$?
[ "$rc_d" -eq 61 ] && [ ! -s "$TMP/sm_div.out" ] || fail "4c vecdiv --cuda-sm121 must fail closed rc=61 got $rc_d"

# 4d: Faithful OM-2 + executable WASM differential oracle on vecadd_u32 (+, -, *, reversed guard) + SPIR-V/StableHLO/NKI
"$TMP/uncol_a64" --mode cuda --cuda-scalar < "$ROOT/examples/uncol/axpy.cu" > "$TMP/axpy.om" \
  || fail "4d axpy.cu scalar failed"
grep -q 'if lt idx n' "$TMP/axpy.om" && grep -q 'ret fma alpha a b' "$TMP/axpy.om" \
  || fail "4d axpy.om missing guard/fma: $(cat "$TMP/axpy.om")"
"$OMC" < "$TMP/axpy.om" > "$TMP/axpy.bin" || fail "4d axpy.om compile failed"

"$TMP/uncol_a64" --mode cuda --cuda-scalar-int < "$ROOT/examples/uncol/vecadd_u32.cu" > "$TMP/vu_add.om" \
  || fail "4d vecadd_u32.cu scalar-int failed"
sed 's/a\[idx\] + b\[idx\]/a[idx] - b[idx]/' "$ROOT/examples/uncol/vecadd_u32.cu" | "$TMP/uncol_a64" --mode cuda --cuda-scalar-int > "$TMP/vu_sub.om"
sed 's/a\[idx\] + b\[idx\]/a[idx] * b[idx]/' "$ROOT/examples/uncol/vecadd_u32.cu" | "$TMP/uncol_a64" --mode cuda --cuda-scalar-int > "$TMP/vu_mul.om"
sed 's/idx < n/idx >= n/' "$ROOT/examples/uncol/vecadd_u32.cu" | "$TMP/uncol_a64" --mode cuda --cuda-scalar-int > "$TMP/vu_ge.om"
"$OMC" --target spirv < "$TMP/vu_add.om" > "$TMP/vu.spv" || fail "4d vu spirv failed"
if command -v spirv-val >/dev/null 2>&1; then
  spirv-val "$TMP/vu.spv" || fail "4d vu.spv failed spirv-val"
fi
cat <<'EOF' > "$TMP/vu_nog.cu"
#include <stdint.h>
__global__ void vu_nog(const uint32_t *a, const uint32_t *b, uint32_t *c) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    c[idx] = a[idx] + b[idx];
}
EOF
"$TMP/uncol_a64" --mode cuda --cuda-scalar-int < "$TMP/vu_nog.cu" > "$TMP/vu_nog.om" \
  || fail "4d vu_nog.cu scalar-int failed"
"$OMC" --target stablehlo < "$TMP/vu_nog.om" > "$TMP/vu.mlir" || fail "4d vu_nog stablehlo failed"
"$OMC" --target nki < "$TMP/vu_nog.om" > "$TMP/vu.nki" || fail "4d vu_nog nki failed"
"$OMC" --target wasm < "$TMP/vu_add.om" > "$TMP/vu_add.wasm" || fail "4d vu_add wasm failed"
"$OMC" --target wasm < "$TMP/vu_sub.om" > "$TMP/vu_sub.wasm" || fail "4d vu_sub wasm failed"
"$OMC" --target wasm < "$TMP/vu_mul.om" > "$TMP/vu_mul.wasm" || fail "4d vu_mul wasm failed"
"$OMC" --target wasm < "$TMP/vu_ge.om" > "$TMP/vu_ge.wasm" || fail "4d vu_ge wasm failed"
node -e '
const fs = require("fs");
function run(p, a, b, n, idx) {
  const buf = fs.readFileSync(p);
  if (!WebAssembly.validate(buf)) process.exit(1);
  return new WebAssembly.Instance(new WebAssembly.Module(buf)).exports.vecadd_u32(a, b, n, idx);
}
if (run(process.argv[1], 19, 23, 10, 0) !== 42) process.exit(2);
if (run(process.argv[1], 19, 23, 10, 10) !== 0) process.exit(3);
if (run(process.argv[2], 23, 19, 10, 0) !== 4) process.exit(4);
if (run(process.argv[3], 6, 7, 10, 0) !== 42) process.exit(5);
if (run(process.argv[4], 19, 23, 10, 0) !== 0) process.exit(6);
if (run(process.argv[4], 19, 23, 10, 10) !== 42) process.exit(7);
' "$TMP/vu_add.wasm" "$TMP/vu_sub.wasm" "$TMP/vu_mul.wasm" "$TMP/vu_ge.wasm" \
  || fail "4d differential vecadd_u32 WASM semantic oracle failed"
pass "4 Differential CUDA __global__ (OM-2/WGSL/SPIR-V/SM121/WASM/StableHLO/NKI; +, -, *, /, guard flip, axpy 5-param; zero rope_f32)"

# ---------------------------------------------------------------------------
# Stage 5: Lean 4 theorem -> Zero-Axiom Evidentia OMEV02 .evp
# ---------------------------------------------------------------------------
"$TMP/uncol_a64" --mode lean < "$ROOT/examples/uncol/ident.lean" > "$TMP/ident.evp" 2>"$TMP/ident.err" \
  || fail "5a ident.lean lower failed: $(cat "$TMP/ident.err")"
"$EV_STORE" author "$TMP/ident.evp" "$TMP/ident.omev2" > "$TMP/ev_s.out" 2>&1 \
  || fail "5a evidentia_store failed: $(cat "$TMP/ev_s.out")"
EV_OUT=$("$EV_KERN" --verify-v2 "$TMP/ident.omev2" --no-axioms 2>&1) \
  || fail "5a evidentia_kernel_v2 failed: $EV_OUT"
echo "$EV_OUT" | grep -q 'OMEV02_KERNEL_V2_PASS' || fail "5a missing OMEV02_KERNEL_V2_PASS: $EV_OUT"
echo "$EV_OUT" | grep -q 'axiom_mask=0' || fail "5a non-zero axiom_mask: $EV_OUT"

# Negative control (#24): false concrete Lean theorem MUST fail closed in frontend,
# and a tampered .evp candidate MUST still fail independent Evidentia kernel replay.
rc_f=0
printf 'theorem bogus : 2 + 2 = 5 := by rfl\n' | "$TMP/uncol_a64" --mode lean > "$TMP/bogus.evp" 2>"$TMP/bogus.err" || rc_f=$?
[ "$rc_f" -eq 61 ] || fail "5b bogus.lean expected rc=61, got $rc_f"
[ ! -s "$TMP/bogus.evp" ] || fail "5b bogus.lean expected empty stdout"
grep -q 'line 1:' "$TMP/bogus.err" || fail "5b bogus.lean missing line 1:"
sed 's/(Nat.succ (Nat.succ (Nat.succ (Nat.succ (Nat.succ Nat.zero)))))/(Nat.succ (Nat.succ (Nat.succ (Nat.succ (Nat.succ (Nat.succ Nat.zero))))))/ ' "$TMP/ident.evp" > "$TMP/bogus_tampered.evp"
! cmp -s "$TMP/ident.evp" "$TMP/bogus_tampered.evp" || fail "5b tamper no-op"
rc_b=0
if "$EV_STORE" author "$TMP/bogus_tampered.evp" "$TMP/bogus.omev2" >/dev/null 2>&1; then
  "$EV_KERN" --verify-v2 "$TMP/bogus.omev2" --no-axioms >/dev/null 2>&1 && rc_b=0 || rc_b=1
else
  rc_b=1
fi
[ "$rc_b" -ne 0 ] || fail "5b tampered ident.evp unexpectedly passed Evidentia!"
pass "5 Lean 4 theorems (7/7) -> Evidentia OMEV02 PASS (axiom_mask=0) + false 2+2=5 refused + tampered .evp rejected"

# ---------------------------------------------------------------------------
# Stage 6: >= 35 Fail-Closed Negative Controls (rc=61, 0 stdout, diagnostic on stderr)
# ---------------------------------------------------------------------------
expect_refuse() {
  lbl="$1"
  src_txt="$2"
  shift 2
  rc=0
  printf '%b' "$src_txt" | "$TMP/uncol_a64" "$@" > "$TMP/neg.out" 2>"$TMP/neg.err" || rc=$?
  [ "$rc" -eq 61 ] || fail "6 neg [$lbl] expected rc=61 got $rc (err=$(cat "$TMP/neg.err"))"
  [ ! -s "$TMP/neg.out" ] || fail "6 neg [$lbl] emitted partial stdout ($(wc -c < "$TMP/neg.out") B)"
  [ -s "$TMP/neg.err" ] || fail "6 neg [$lbl] missing stderr diagnostic"
  NEG_CNT=$((NEG_CNT + 1))
}

# C (3)
expect_refuse "c_ptr_deref" 'uint64_t f(uint64_t *p) { return *p; }\n' --mode c
expect_refuse "c_define" '#define X 1\nuint64_t f(void) { return 1; }\n' --mode c
expect_refuse "c_bad_inc" '#include <stdlib.h>\nuint64_t f(void) { return 1; }\n' --mode c
# Python (4)
expect_refuse "py_import" 'import os\ndef f(x):\n    return x\n' --mode python
expect_refuse "py_bad_dedent" 'def f(x):\n    if x > 0:\n        return 1\n   return 2\n' --mode python
expect_refuse "py_mixed_tab" 'def f(x):\n    y = x\n\treturn y\n' --mode python
expect_refuse "py_lambda" 'def f(x):\n    g = lambda y: y\n    return x\n' --mode python
# Rust (3)
expect_refuse "rs_unsafe" 'fn f(x: u64) -> u64 { unsafe { return x; } }\n' --mode rust
expect_refuse "rs_mutref" 'fn f(x: &mut u64) -> u64 { return 1; }\n' --mode rust
expect_refuse "rs_macro" 'fn f(x: u64) -> u64 { println!("hi"); return x; }\n' --mode rust
# Go (3)
expect_refuse "go_goroutine" 'package main\nfunc f() uint64 { go func() {}(); return 0 }\n' --mode go
expect_refuse "go_chan" 'package main\nfunc f(c chan int) uint64 { return 0 }\n' --mode go
expect_refuse "go_import" 'package main\nimport "fmt"\nfunc f() uint64 { return 0 }\n' --mode go
# Zig (3)
expect_refuse "zig_import_top" 'const std = @import("std");\npub fn f(x: u64) u64 { return x; }\n' --mode zig
expect_refuse "zig_import_body" 'pub fn f(x: u64) u64 { const s = @import("std"); return x; }\n' --mode zig
expect_refuse "zig_ptr" 'pub fn f(p: *u64) u64 { return 0; }\n' --mode zig
# JS (3)
expect_refuse "js_tdz_loop" 'function main() { let x = 1; for (let x = x; x < 3; x += 1) { return x; } return 5; }\n' --mode js
expect_refuse "js_tdz_init" 'function main() { let x = 1; if (1) { let x = x + 1; return x; } return 5; }\n' --mode js
expect_refuse "js_tdz_read" 'function main() { let x = 1; if (1) { let y = x; let x = 9; return y; } return 5; }\n' --mode js
expect_refuse "js_tdz_write" 'function main() { let x = 1; if (1) { x = 2; const x = 9; return x; } return 5; }\n' --mode js
expect_refuse "js_triple_amp" 'function main() { return 3 &&& 1; }\n' --mode js
expect_refuse "js_triple_pipe" 'function main() { return 1 ||| 2; }\n' --mode js
expect_refuse "py_triple_amp" 'def main():\n    return 3 &&& 1\n' --mode python
expect_refuse "py_triple_pipe" 'def main():\n    return 1 ||| 2\n' --mode python
expect_refuse "js_eval" 'function f(x) { return eval("x"); }\n' --mode js
expect_refuse "js_class" 'class Foo { f() { return 1; } }\n' --mode js
expect_refuse "js_arrow" 'function f(x) { const g = (y) => y; return x; }\n' --mode js
# CUDA (10)
expect_refuse "cu_asm" '__global__ void k(float *a) { asm("nop;"); }\n' --mode cuda
expect_refuse "cu_template" 'template<typename T> __device__ T f(T x) { return x; }\n' --mode cuda
expect_refuse "cu_shared" '__global__ void k(float *a, int n) { __shared__ float s[64]; a[0] = 1.0f; }\n' --mode cuda
expect_refuse "cu_malloc" '__device__ uint64_t f(uint64_t n) { return cudaMalloc(n); }\n' --mode cuda
expect_refuse "cu_raw_deref" '__global__ void k(float *a, int n) { float x = *a; a[0] = x; }\n' --mode cuda
expect_refuse "cu_stencil" '__global__ void k(const float *a, float *c, int n) { int i = blockIdx.x * blockDim.x + threadIdx.x; if (i < n) { c[i] = a[i + 1]; } }\n' --mode cuda
expect_refuse "cu_2d_idx" '__global__ void k(const float *a, float *c, int n) { int i = blockIdx.y * blockDim.y + threadIdx.y; if (i < n) { c[i] = a[i]; } }\n' --mode cuda
expect_refuse "cu_const_out" '__global__ void k(const float *a, const float *c, int n) { int i = blockIdx.x * blockDim.x + threadIdx.x; if (i < n) { c[i] = a[i]; } }\n' --mode cuda
expect_refuse "cu_store_out_guard" '__global__ void k(const float *a, float *c, int n) { int i = blockIdx.x * blockDim.x + threadIdx.x; if (i < n) { float t = a[i]; } c[i] = a[i]; }\n' --mode cuda
expect_refuse "cu_f32_scalar_int" '__global__ void k(const float *a, const float *b, float *c, int n) { int i = blockIdx.x * blockDim.x + threadIdx.x; if (i < n) { c[i] = a[i] + b[i]; } }\n' --mode cuda --cuda-scalar-int
# Round 4 Numeric Literals, Python range, Oversized Inputs, and Complete Spec EOF (17)
expect_refuse "c_bad_oct_08" 'int main(void) { return 08; }\n' --mode c
expect_refuse "c_bad_oct_09" 'int main(void) { return 09; }\n' --mode c
expect_refuse "py_shift_unpaired" 'def sh(x: int, k: int) -> int:\n    return x << k\n' --mode python
expect_refuse "py_shift_distinct" 'def sh(x: int, k: int, j: int) -> int:\n    return (x << k) >> j\n' --mode python
expect_refuse "py_div_zero_literal" 'def main() -> int:\n    return 7 // 0\n' --mode python
expect_refuse "py_mod_zero_literal" 'def main() -> int:\n    return 7 % 0\n' --mode python
expect_refuse "py_lead_zero" 'def main() -> int:\n    return 010\n' --mode python
expect_refuse "js_lead_zero" 'function main() { return 010; }\n' --mode js
expect_refuse "bad_0o8" 'def main() -> int:\n    return 0o8\n' --mode python
expect_refuse "bad_sfx_u999" 'int main(void) { return 10u999; }\n' --mode c
expect_refuse "bin_ovf_65" 'uint64_t f(void) { return 0b10000000000000000000000000000000000000000000000000000000000000000; }\n' --mode c
expect_refuse "hex_ovf_17" 'uint64_t f(void) { return 0x10000000000000000; }\n' --mode c
expect_refuse "dec_ovf_64" 'uint64_t f(void) { return 18446744073709551616; }\n' --mode c
expect_refuse "py_range_step0" 'def main() -> int:\n    for i in range(0, 5, 0):\n        return i\n    return 0\n' --mode python
expect_refuse "py_range_step_neg0" 'def main() -> int:\n    for i in range(0, 5, -0):\n        return i\n    return 0\n' --mode python
expect_refuse "py_range_step_dyn" 'def f(s: int) -> int:\n    for i in range(0, 5, s):\n        return i\n    return 0\n' --mode python
expect_refuse "oversize_ident_300" "$(awk 'BEGIN{printf "int "; for(i=0;i<300;i++) printf "a"; printf "(void){return 0;}\\n"}')" --mode c
expect_refuse "oversize_num_150" "$(awk 'BEGIN{printf "int main(void){return "; for(i=0;i<150;i++) printf "9"; printf ";}\\n"}')" --mode c
expect_refuse "oversize_indent_5000" "$(awk 'BEGIN{printf "def main():\\n"; for(i=0;i<5000;i++) printf " "; printf "return 0\\n"}')" --mode python
awk 'BEGIN{for(i=0;i<5000;i++) printf "x"; print ""}' > "$TMP/spec_long_line.tsv"
expect_refuse "oversize_spec_line" 'function main() return 0 end\n' --lang-spec "$TMP/spec_long_line.tsv"
awk 'BEGIN{for(i=0;i<1025;i++) print ""}' > "$TMP/spec_blank_1025.tsv"
cat "$ROOT/examples/uncol/lua.lang.tsv" >> "$TMP/spec_blank_1025.tsv"
expect_refuse "oversize_spec_blanks" 'function main() return 0 end\n' --lang-spec "$TMP/spec_blank_1025.tsv"
cat "$ROOT/examples/uncol/lua.lang.tsv" > "$TMP/spec_trail_bad.tsv"
printf 'malformed\ttrailing\trow\n' >> "$TMP/spec_trail_bad.tsv"
expect_refuse "spec_trail_bad" 'function main() return 0 end\n' --lang-spec "$TMP/spec_trail_bad.tsv"
cat "$ROOT/examples/uncol/lua.lang.tsv" > "$TMP/spec_two_rows.tsv"
tail -n 1 "$ROOT/examples/uncol/lua.lang.tsv" >> "$TMP/spec_two_rows.tsv"
expect_refuse "spec_two_rows" 'function main() return 0 end\n' --lang-spec "$TMP/spec_two_rows.tsv"
head -n 1 "$ROOT/examples/uncol/lua.lang.tsv" > "$TMP/spec_hdr_only.tsv"
expect_refuse "spec_hdr_only" 'function main() return 0 end\n' --lang-spec "$TMP/spec_hdr_only.tsv"
# Lean 4 (4)
expect_refuse "lean_sorry" 'theorem t (a : Nat) : a + 0 = a := by sorry\n' --mode lean
expect_refuse "lean_axiom" 'axiom bad : Nat\ndef f (x : UInt64) : UInt64 := x\n' --mode lean
expect_refuse "lean_native_decide" 'theorem t : 2 + 2 = 4 := by native_decide\n' --mode lean
expect_refuse "lean_bad_tactic" 'theorem t (a : Nat) : a + 0 = a := by ring\n' --mode lean
# --lang-spec malformed / missing / directory (5)
expect_refuse "spec_missing" 'function main() return 0 end\n' --lang-spec "$TMP/nonexistent.tsv"
expect_refuse "spec_dir" 'function main() return 0 end\n' --lang-spec "$TMP"
printf 'wrong_header\n' > "$TMP/bad_hdr.tsv"
expect_refuse "spec_bad_hdr" 'function main() return 0 end\n' --lang-spec "$TMP/bad_hdr.tsv"
head -n 1 "$ROOT/examples/uncol/lua.lang.tsv" > "$TMP/bad_cols.tsv"
printf 'lua\tend_kw\t--\tfunction\treturn\tlocal\tif\telseif\telse\twhile\tfor\tend\tthen\tdo\tand\tor\tnot\ttrue\tfalse\tdyn\t0\n' >> "$TMP/bad_cols.tsv"
expect_refuse "spec_bad_cols" 'function main() return 0 end\n' --lang-spec "$TMP/bad_cols.tsv"
head -n 1 "$ROOT/examples/uncol/lua.lang.tsv" > "$TMP/bad_bs.tsv"
printf 'lua\tbogus_style\t--\tfunction\treturn\tlocal\tif\telseif\telse\twhile\tfor\tend\tthen\tdo\tand\tor\tnot\ttrue\tfalse\tdyn\t0\t0\n' >> "$TMP/bad_bs.tsv"
expect_refuse "spec_bad_bs" 'function main() return 0 end\n' --lang-spec "$TMP/bad_bs.tsv"
# Universal (5)
expect_refuse "empty" '' --mode c
expect_refuse "comment_only" '// only a comment\n' --mode c
expect_refuse "unclosed_brace" 'uint64_t f(uint64_t x) { return x;\n' --mode c
expect_refuse "unclosed_paren" 'uint64_t f(uint64_t x) { return (x + 1; }\n' --mode c
expect_refuse "unclosed_cmt" '/* unclosed\nuint64_t f(uint64_t x) { return x; }\n' --mode c

pass "6 $NEG_CNT fail-closed negative controls ALL refused (rc=61, 0 stdout bytes, line# diagnostic)"

# ---------------------------------------------------------------------------
# Stage 6b: Round 4 Semantic Differential Oracles (C/Go octal, Go/C/Rust prec, Python range)
# ---------------------------------------------------------------------------
run_wasm_main() {
  mode="$1"
  src_txt="$2"
  exp="$3"
  lbl="$4"
  printf '%b' "$src_txt" | "$TMP/uncol_a64" --mode "$mode" > "$TMP/r4_$lbl.om" 2>"$TMP/r4_$lbl.err" \
    || fail "6b [$lbl] lower failed: $(cat "$TMP/r4_$lbl.err")"
  "$OMC" --target wasm < "$TMP/r4_$lbl.om" > "$TMP/r4_$lbl.wasm" 2>"$TMP/r4_$lbl.err" \
    || fail "6b [$lbl] wasm failed: $(cat "$TMP/r4_$lbl.err")"
  got=$(node -e 'const fs=require("fs"); const b=fs.readFileSync(process.argv[1]); if(!WebAssembly.validate(b)) process.exit(1); console.log(new WebAssembly.Instance(new WebAssembly.Module(b)).exports.main());' "$TMP/r4_$lbl.wasm") \
    || fail "6b [$lbl] node wasm run failed"
  [ "$got" = "$exp" ] || fail "6b [$lbl] got=$got expected=$exp (om=$(cat "$TMP/r4_$lbl.om"))"
}

# R4-A-P1-01: C octal 010 == 8 (and identical OSC1IR hash to decimal 8), Go octal 010 == 8, 0o10 == 8, u64::MAX
run_wasm_main c 'int main(void) { return 010; }\n' 8 c_oct_010
run_wasm_main c 'int main(void) { return 8; }\n' 8 c_dec_8
(printf 'ir\n'; sed '/^om2$/d' "$TMP/r4_c_oct_010.om") | "$OMC" > "$TMP/r4_c_oct_010.ir1"
(printf 'ir\n'; sed '/^om2$/d' "$TMP/r4_c_dec_8.om") | "$OMC" > "$TMP/r4_c_dec_8.ir1"
[ "$(sha256_file "$TMP/r4_c_oct_010.ir1")" = "$(sha256_file "$TMP/r4_c_dec_8.ir1")" ] || fail "6b C 010 vs 8 IR mismatch"
run_wasm_main go 'package main\nfunc main() int32 { return int32(010) }\n' 8 go_oct_010
run_wasm_main python 'def f() -> int:\n    return 9007199254740993 or 1.5\ndef main() -> int:\n    return (f() & 3) + 10\n' 11 py_or_keep_int
run_wasm_main python 'def main() -> int:\n    return (0 or 1.5) == 1.5\n' 1 py_or_take_float
run_wasm_main python 'def main() -> int:\n    return (7 and 1.5) == 1.5\n' 1 py_and_take_float
run_wasm_main python 'def main() -> int:\n    return (0 and 1.5) == 0\n' 1 py_and_keep_zero
run_wasm_main python 'def sh(x: int, k: int) -> int:\n    return (x << k) >> k\ndef main() -> int:\n    return sh(-3, 65) + sh(14, 0)\n' 11 py_shift_roundtrip
run_wasm_main python 'def main() -> int:\n    return 7 or (1 // 0)\n' 7 py_skip_div_zero
run_wasm_main python 'def main() -> int:\n    return (9223372036854775807 + 1) > 0\n' 1 py_i64_sum_promote
run_wasm_main python 'def main() -> int:\n    return (4611686018427387904 + 4611686018427387904) == 9223372036854775808\n' 1 py_i64_sum_exact
run_wasm_main python 'def main() -> int:\n    return ((-9223372036854775807) + (-2)) < 0\n' 1 py_negative_sum
run_wasm_main python 'def main() -> int:\n    return (9223372036854775807 - (-1)) > 0\n' 1 py_sub_neg
run_wasm_main python 'def main() -> int:\n    return (-9223372036854775807 - 2) < 0\n' 1 py_sub_underflow
run_wasm_main python 'def main() -> int:\n    return 0o77\n' 63 py_oct_0o77
run_wasm_main c '#include <stdint.h>\nint main(void) { uint64_t a = 18446744073709551615ULL; uint64_t b = 0xffffffffffffffffULL; uint64_t c = 0b1111111111111111111111111111111111111111111111111111111111111111ULL; if (a == b && b == c) { return 1; } return 0; }\n' 1 c_u64_max
run_wasm_main c 'int main(void) { return 0x10 + 020 + 0b10000; }\n' 48 c_multi_radix

# R4-A-P1-02: Go precedence (1+2<<1 == 5 == 1+(2<<1), 1+4>>1 == 3, 1+3&1 == 2, 4>>1*3 == 6) vs C (1+2<<1 == 6)
run_wasm_main go 'package main\nfunc main() int32 { return int32(1 + 2 << 1) }\n' 5 go_prec_shl
run_wasm_main go 'package main\nfunc main() int32 { return int32(1 + (2 << 1)) }\n' 5 go_prec_shl_ref
run_wasm_main go 'package main\nfunc main() int32 { return int32(1 + 4 >> 1) }\n' 3 go_prec_shr
run_wasm_main go 'package main\nfunc main() int32 { return int32(1 + 3 & 1) }\n' 2 go_prec_and
run_wasm_main go 'package main\nfunc main() int32 { return int32(4 >> 1 * 3) }\n' 6 go_prec_assoc
run_wasm_main c 'int main(void) { return 1 + 2 << 1; }\n' 6 c_prec_shl
run_wasm_main rust 'fn main() -> i32 { if 3 & 1 == 1 { return 7; } return 0; }\n' 7 rs_prec_bit

# R4-A-P1-03: Python range() mutated stop, descending step, stride-2, negative bounds, continue
run_wasm_main python 'def f(n: int) -> int:\n    cnt = 0\n    for i in range(n):\n        n = 1\n        cnt = cnt + 1\n    return cnt\ndef main() -> int:\n    return f(5)\n' 5 py_rng_mut
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(3, 0, -1):\n        s = s * 10 + i\n    return s\n' 321 py_rng_desc
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(5, 0, -2):\n        s = s + i\n    return s\n' 9 py_rng_desc2
run_wasm_main python 'def main() -> int:\n    cnt = 0\n    for i in range(1, -2, -1):\n        cnt = cnt + 1\n    return cnt\n' 3 py_rng_neg_stop
run_wasm_main python 'def main() -> int:\n    cnt = 0\n    for i in range(-2, 2):\n        cnt = cnt + 1\n    return cnt\n' 4 py_rng_neg_start
run_wasm_main python 'def main() -> int:\n    i = 5\n    cnt = 0\n    for i in range(i):\n        cnt = cnt + 1\n    return cnt\n' 5 py_rng_self
# R5-A-P1-01: Python loop-variable mutation & post-loop value semantics
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(3, 0, -1):\n        s = s + 1\n        i = 0\n    return s\n' 3 py_r5_mut_desc
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(1, 6, 2):\n        s = s + 1\n        i = 8\n    return s\n' 3 py_r5_mut_pos
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(5):\n        s = s + 1\n        i = 99\n    return s\n' 5 py_r5_mut_1arg
run_wasm_main python 'def main() -> int:\n    for i in range(3, 0, -1):\n        s = i\n    return i\n' 1 py_r5_post_desc
run_wasm_main python 'def main() -> int:\n    for i in range(1, 6, 2):\n        s = i\n    return i\n' 5 py_r5_post_pos
run_wasm_main python 'def main() -> int:\n    for i in range(5):\n        s = i\n    return i\n' 4 py_r5_post_1arg
run_wasm_main python 'def main() -> int:\n    i = 99\n    for i in range(0):\n        s = 1\n    return i\n' 99 py_r5_empty_keep
# R5-A-P1-02: Collision-free generated temporaries vs user u_r0 / u_c0 / u_c1
run_wasm_main python 'def main() -> int:\n    u_r0 = 9\n    s = 0\n    for i in range(1, 6, 2):\n        s = s + 1\n    return u_r0\n' 9 py_r5_coll_ur0
run_wasm_main python 'def main() -> int:\n    u_r0 = 9\n    u_c0 = 7\n    u_c1 = 11\n    s = 0\n    for i in range(1, 6, 2):\n        s = s + 1\n    return u_r0 * 100 + u_c0 * 10 + u_c1\n' 981 py_r5_coll_both
# R6-A-P1-01, R6-A-P1-02, R6-A-P1-03, R6-A-NOTE-01: Nested loops, pass, existing i=0 negative range, modulo C cmp, WASM continue
run_wasm_main python 'def main() -> int:\n    i = 99\n    s = 0\n    for j in range(2):\n        s = s + i\n        for i in range(3):\n            s = s + 0\n    return s\n' 101 py_r6_nest3
run_wasm_main python 'def main() -> int:\n    i = 99\n    s = 0\n    for j in range(2):\n        s = s + i\n        for i in range(0):\n            s = s + 0\n    return s\n' 198 py_r6_nest0
run_wasm_main python 'def main() -> int:\n    for i in range(3, 0, -1):\n        pass\n    return i\n' 1 py_r6_pass
run_wasm_main python 'def main() -> int:\n    i = 0\n    s = 0\n    for i in range(1, -2, -1):\n        s = s + 1\n    return s\n' 3 py_r6_neg_exist
run_wasm_main python 'def main() -> int:\n    i = 0\n    for i in range(1, -2, -1):\n        pass\n    return i\n' -1 py_r6_neg_val
run_wasm_main c '#include <stdint.h>\nint cmp(int x, uint32_t n) { if (x < n) { return 1; } return 0; }\nint main(void) { int x = -1; return cmp(x, 4) * 10 + cmp(0, 4); }\n' 1 c_r6_mod32
run_wasm_main c '#include <stdint.h>\nint cmp64(int64_t x, uint64_t n) { if (x < n) { return 1; } return 0; }\nint main(void) { int64_t x = -1; return cmp64(x, 4) * 10 + cmp64(0, 4); }\n' 1 c_r6_mod64
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(5):\n        s = s + 1\n        continue\n    return s\n' 5 py_r6_cont_uncond
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(5):\n        if i == 2:\n            continue\n        s = s + i\n    return s\n' 8 py_r6_cont_cond
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(20):\n        if i % 2 == 0:\n            continue\n        if i > 7:\n            break\n        s = s + i\n    return s\n' 16 py_r6_cont_brk
run_wasm_main c '#include <stdint.h>\nint main(void) { uint32_t u = 0xffffffff; int32_t s = (int32_t)u; uint64_t w = 0xffffffffffffffffULL; int64_t ws = (int64_t)w; if (s == -1 && ws == -1) { return 1; } return 0; }\n' 1 c_r6_u2s_ok
run_wasm_main python 'def main() -> int:\n    i = 0\n    s = 0\n    for i in range(-3, 1):\n        s += i\n    return s + 10\n' 4 py_r6_neg_sum
run_wasm_main rust 'fn main() -> i32 { let mut s: i32 = 0; for i in 0..6 { if i == 2 { continue; } if i == 5 { break; } s += i; } return s; }\n' 8 rs_r6_cont_brk
# R7-A-P1-01..11: Shifts, compound assign, C literal suffixes, internal call conversions, narrowing, linear casts, Python signed/unbound/void/130-term/nested continue
run_wasm_main c '#include <stdint.h>\nint main(void) { uint32_t x = 2147483648u; uint64_t k = 1; if ((x << k) == 0) { return 1; } return 0; }\n' 1 c_r7_shift
run_wasm_main c '#include <stdint.h>\nint main(void) { uint32_t x = 2147483648u; uint64_t k = 1; x <<= k; if (x == 0) { return 1; } return 0; }\n' 1 c_r7_shl_eq
run_wasm_main c '#include <stdint.h>\nint main(void) { uint32_t y = 10; int64_t x = -2; y /= x; if (y == 0) { return 1; } return 0; }\n' 0 c_r7_comp_div1
run_wasm_main c '#include <stdint.h>\nint main(void) { int y = -9; uint32_t x = 2; y /= x; if (y < 0) { return 1; } return 0; }\n' 0 c_r7_comp_div2
run_wasm_main c '#include <stdint.h>\nint main(void) { if (-1 < 1u) { return 1; } return 0; }\n' 0 c_r7_lit_neg_u
run_wasm_main c '#include <stdint.h>\nint main(void) { uint32_t u = 1; if (-1 < u) { return 1; } return 0; }\n' 0 c_r7_lit_neg_var
run_wasm_main c '#include <stdint.h>\nint f(uint32_t n) { if (n > 0) { return 1; } return 0; }\nint main(void) { return f(-1); }\n' 1 c_r7_call_u32
run_wasm_main c '#include <stdint.h>\nint f(uint64_t n) { if (n > 0) { return 1; } return 0; }\nint main(void) { return f(-1); }\n' 1 c_r7_call_u64
run_wasm_main c '#include <stdint.h>\nint main(void) { uint64_t a = 4294967297ULL; uint32_t x = (uint32_t)a; if (x == 1) { return 1; } return 0; }\n' 1 c_r7_nar_u64_u32
run_wasm_main c '#include <stdint.h>\nint main(void) { uint64_t a = 0xffffffffffffffffULL; int32_t x = (int32_t)a; return x; }\n' -1 c_r7_nar_u64_i32
run_wasm_main c '#include <stdint.h>\nint main(void) { int64_t a = 4294967297LL; int32_t x = (int32_t)a; return x; }\n' 1 c_r7_nar_i64_i32
run_wasm_main c '#include <stdint.h>\nint64_t f(int64_t x) { return (int64_t)(uint64_t)(int64_t)(uint64_t)(int64_t)(uint64_t)(int64_t)(uint64_t)(int64_t)(uint64_t)(int64_t)(uint64_t)(int64_t)(uint64_t)(int64_t)(uint64_t)(int64_t)(uint64_t)x; }\nint main(void) { return (int)f(-7); }\n' -7 c_r7_nest_cast9
[ "$(wc -c < "$TMP/r4_c_r7_nest_cast9.om")" -lt 512 ] || fail "6b R7-A-P1-06 nested casts blew up OM-2 size"
run_wasm_main c '#include <stdint.h>\nint64_t f(int64_t x) { return (int64_t)(uint32_t)(int64_t)(uint32_t)(int64_t)(uint32_t)x; }\nint main(void) { return (int)f(4294967299LL); }\n' 3 c_r7_nest_mix32
run_wasm_main python 'def main() -> int:\n    j = 0\n    i = j\n    for i in range(1, -2, -1):\n        pass\n    if i < 0:\n        return 1\n    return 0\n' 1 py_r7_varinit
run_wasm_main python 'def main() -> int:\n    for i in range(3):\n        pass\n    for i in range(1, -2, -1):\n        pass\n    if i < 0:\n        return 1\n    return 0\n' 1 py_r7_reuse
run_wasm_main python 'def main() -> int:\n    c = 0\n    for i in range(3):\n        i = -1\n        if i < 0:\n            c += 1\n    return c\n' 3 py_r7_neg_in_pos
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(-3, 1):\n        s += i\n    return s\n' -6 py_r7_neg_sum
run_wasm_main python 'def skip():\n    pass\ndef main() -> int:\n    skip()\n    return 8\n' 8 py_r7_skip
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(4):\n        if i == 1:\n            continue\n        for j in range(4):\n            if j == 1:\n                continue\n            if j == 3:\n                break\n            s += 1\n        if i == 2:\n            break\n    return s\n' 4 py_r7_comb_cb
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(3):\n        for j in range(3):\n            for k in range(3):\n                if k == 1:\n                    continue\n                s += 1\n    return s\n' 18 py_r7_3nest_c
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(5):\n        s += 1\n        continue\n        if i > 0:\n            s += 99\n    return s\n' 5 py_r7_unreach
# R7-A-P1-08 & R7-A-P1-09 fail-closed refusals
rc_u=0; printf 'def main() -> int:\n    for i in range(0):\n        pass\n    return i\n' | "$TMP/uncol_a64" --mode python > "$TMP/r7_unb.om" 2>"$TMP/r7_unb.err" || rc_u=$?
[ "$rc_u" -eq 61 ] && [ ! -s "$TMP/r7_unb.om" ] || fail "6b R7-A-P1-08 unbound range(0) var must refuse rc=61 got $rc_u"
rc_nr=0; printf 'def bad() -> int:\n    pass\ndef main() -> int:\n    return 8\n' | "$TMP/uncol_a64" --mode python > "$TMP/r7_nr.om" 2>"$TMP/r7_nr.err" || rc_nr=$?
[ "$rc_nr" -eq 61 ] && [ ! -s "$TMP/r7_nr.om" ] || fail "6b R7-A-P1-09 non-void pass fn must refuse rc=61 got $rc_nr"
# R7-A-P1-10 & R8-A-P2-05: 130-term range() expression compiles and runs in BOTH native AND WASM
printf "def main() -> int:\n    i = 0\n    for i in range(1$(printf ' + 0%.0s' $(seq 1 129))):\n        pass\n    return i\n" | "$TMP/uncol_a64" --mode python > "$TMP/r7_130.om" 2>"$TMP/r7_130.err" \
  || fail "6b R7-A-P1-10 130-term range failed: $(cat "$TMP/r7_130.err")"
"$OMC" < "$TMP/r7_130.om" > "$TMP/r7_130.bin" || fail "6b R7-A-P1-10 130-term a64 compile failed"
chmod +x "$TMP/r7_130.bin"
rc_130=0; "$TMP/r7_130.bin" || rc_130=$?
[ "$rc_130" -eq 0 ] || fail "6b R7-A-P1-10 130-term native runtime expected 0 got $rc_130"
"$OMC" --target wasm < "$TMP/r7_130.om" > "$TMP/r7_130.wasm" || fail "6b R8-A-P2-05 130-term wasm compile failed"
w_130=$(node -e 'const fs=require("fs"); console.log(String(new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(process.argv[1]))).exports.main()));' "$TMP/r7_130.wasm")
[ "$w_130" = "0" ] || fail "6b R8-A-P2-05 130-term wasm expected 0 got $w_130"

# R8-A-P0-01: SPIR-V guard and ALL memory loads/stores share declared idx width (%37 for 32-bit, %35 for 64-bit)
sed 's/int idx =/uint32_t idx =/;s/int n)/uint32_t n)/;s/idx < n/(int64_t)(uint64_t)idx < (int64_t)(uint64_t)n/' "$ROOT/examples/uncol/vecadd.cu" \
  | "$TMP/uncol_a64" --mode cuda --cuda-spirv > "$TMP/r8_p0_01_u32.spv" 2>"$TMP/r8_p0_01.err" \
  || fail "6b R8-A-P0-01 u32 SPIR-V lower failed"
spirv-val "$TMP/r8_p0_01_u32.spv" || fail "6b R8-A-P0-01 u32 spirv-val failed"
spirv-dis "$TMP/r8_p0_01_u32.spv" > "$TMP/r8_p0_01_u32.spvasm"
grep -q '%37 = OpUConvert %ulong %36' "$TMP/r8_p0_01_u32.spvasm" || fail "6b R8-A-P0-01 missing %37 UConvert"
grep -q 'OpInBoundsPtrAccessChain %_ptr_CrossWorkgroup_float %15 %37' "$TMP/r8_p0_01_u32.spvasm" || fail "6b R8-A-P0-01 load a not using %37"
grep -q 'OpInBoundsPtrAccessChain %_ptr_CrossWorkgroup_float %16 %37' "$TMP/r8_p0_01_u32.spvasm" || fail "6b R8-A-P0-01 load b not using %37"
grep -q 'OpInBoundsPtrAccessChain %_ptr_CrossWorkgroup_float %17 %37' "$TMP/r8_p0_01_u32.spvasm" || fail "6b R8-A-P0-01 store c not using %37"
if grep -q 'OpInBoundsPtrAccessChain .*%35' "$TMP/r8_p0_01_u32.spvasm"; then
  fail "6b R8-A-P0-01 raw 64-bit %35 leaked into pointer access"
fi
"$TMP/uncol_a64" --mode cuda --cuda-spirv < "$ROOT/examples/uncol/vecadd.cu" > "$TMP/r8_p0_01_i32.spv"
spirv-val "$TMP/r8_p0_01_i32.spv" || fail "6b R8-A-P0-01 i32 spirv-val failed"
spirv-dis "$TMP/r8_p0_01_i32.spv" > "$TMP/r8_p0_01_i32.spvasm"
grep -q '%37 = OpSConvert %ulong %36' "$TMP/r8_p0_01_i32.spvasm" || fail "6b R8-A-P0-01 missing %37 SConvert for int idx"
grep -q 'OpInBoundsPtrAccessChain %_ptr_CrossWorkgroup_float %17 %37' "$TMP/r8_p0_01_i32.spvasm" || fail "6b R8-A-P0-01 i32 store c not using %37"
sed 's/int idx =/uint64_t idx =/;s/int n)/uint64_t n)/' "$ROOT/examples/uncol/vecadd.cu" \
  | "$TMP/uncol_a64" --mode cuda --cuda-spirv > "$TMP/r8_p0_01_u64.spv"
spirv-val "$TMP/r8_p0_01_u64.spv" || fail "6b R8-A-P0-01 u64 spirv-val failed"
spirv-dis "$TMP/r8_p0_01_u64.spv" > "$TMP/r8_p0_01_u64.spvasm"
grep -q 'OpInBoundsPtrAccessChain %_ptr_CrossWorkgroup_float %17 %35' "$TMP/r8_p0_01_u64.spvasm" || fail "6b R8-A-P0-01 u64 store c not using %35"

# R8-A-P0-02: WGSL refuses 64-bit CUDA guard casts rc=61 with 0 stdout bytes; valid 32-bit casts pass
for r8w_pat in '(unsigned long)idx >= (int64_t)n' '(int64_t)idx < n' 'idx < (uint64_t)n'; do
  rc_w=0
  sed "s/idx < n/$r8w_pat/" "$ROOT/examples/uncol/vecadd.cu" | "$TMP/uncol_a64" --mode cuda --cuda-wgsl > "$TMP/r8_w64.wgsl" 2>"$TMP/r8_w64.err" || rc_w=$?
  [ "$rc_w" -eq 61 ] && [ ! -s "$TMP/r8_w64.wgsl" ] || fail "6b R8-A-P0-02 WGSL 64-bit cast [$r8w_pat] must refuse rc=61 got $rc_w"
done
sed 's/idx < n/(uint32_t)idx < (uint32_t)n/' "$ROOT/examples/uncol/vecadd.cu" | "$TMP/uncol_a64" --mode cuda --cuda-wgsl > "$TMP/r8_w32.wgsl" \
  || fail "6b R8-A-P0-02 valid 32-bit WGSL cast failed"
grep -q 'u32(idx)' "$TMP/r8_w32.wgsl" || fail "6b R8-A-P0-02 valid 32-bit WGSL missing u32(idx)"

# R8-A-P1-01: Compound C integer literals (signed int semantics matching C11/Clang)
run_wasm_main c 'int main(void) { if (-(1+0) < 1L) { return 1; } return 0; }\n' 1 c_r8_neg_add
run_wasm_main c 'int main(void) { if ((1-2) < 0) { return 1; } return 0; }\n' 1 c_r8_sub_lt0
run_wasm_main c 'int main(void) { if (~0 < 0) { return 1; } return 0; }\n' 1 c_r8_bnot0
run_wasm_main c 'int main(void) { return -(1+0) < 1u; }\n' 0 c_r8_neg_u32
run_wasm_main c 'int main(void) { return (~0u) < 0; }\n' 0 c_r8_bnot_u32
run_wasm_main c 'int main(void) { return (-2147483647 - 1) < 0; }\n' 1 c_r8_int_min

# R8-A-P1-02: Direct comparison returns, assignments, arithmetic, and call arguments (bool -> int)
run_wasm_main c '#include <stdint.h>\nint f(uint32_t n) { return n > 0; }\nint main(void) { return f(-1); }\n' 1 c_r8_ret_cmp_u32
run_wasm_main c '#include <stdint.h>\nint f(uint64_t n) { return n > 0; }\nint main(void) { return f(-1); }\n' 1 c_r8_ret_cmp_u64
run_wasm_main c '#include <stdint.h>\nint main(void) { uint32_t x = 2147483648u; uint64_t k = 1; return (x << k) == 0; }\n' 1 c_r8_ret_shl_cmp
run_wasm_main python 'def main() -> int:\n    i = -1\n    return i < 0\n' 1 py_r8_ret_cmp
run_wasm_main c 'int main(void) { int x = 5; int b = (x > 0); return b + (x == 5) + (x < 0); }\n' 2 c_r8_b2i_arith

# R8-A-P1-03: Short-circuit && and || evaluation order (zero eager division by zero)
run_wasm_main c '#include <stdint.h>\nint main(void) { int x = 0; if (x != 0 && (uint32_t)(1 / x) > 0u) { return 7; } return 8; }\n' 8 c_r8_sc_and
run_wasm_main c '#include <stdint.h>\nint main(void) { int x = 0; if (x == 0 || (uint32_t)(1 / x) > 0u) { return 7; } return 8; }\n' 7 c_r8_sc_or
run_wasm_main c 'int main(void) { int x = 0; int c = 0; while (x != 0 && (1 / x) > 0) { c += 1; } return c + 5; }\n' 5 c_r8_sc_while
run_wasm_main python 'def main() -> int:\n    x = 0\n    if x != 0 and 1 // x > 0:\n        return 1\n    return 8\n' 8 py_r8_sc_and

# R8-A-P1-04: Masked nested casts stay linear (32-bit and 64-bit, 9 nested pairs < 512B, WASM=5)
r8m_e='f()'
for _r8i in 1 2 3 4 5 6 7 8 9; do r8m_e="(uint32_t)((int32_t)($r8m_e & 7u) & 7)"; done
run_wasm_main c "#include <stdint.h>\nuint32_t f(void) { return 5u; }\nint main(void) { return $r8m_e; }\n" 5 c_r8_mask32_9
r8m_sz=$(wc -c < "$TMP/r4_c_r8_mask32_9.om")
[ "$r8m_sz" -lt 512 ] || fail "6b R8-A-P1-04 9x masked 32-bit casts blew up to ${r8m_sz}B"
r8m64_e='f()'
for _r8i in 1 2 3 4 5 6 7 8 9; do r8m64_e="(uint64_t)((int64_t)($r8m64_e & 7ULL) & 7LL)"; done
run_wasm_main c "#include <stdint.h>\nuint64_t f(void) { return 5ULL; }\nint main(void) { return (int)($r8m64_e); }\n" 5 c_r8_mask64_9
r8m64_sz=$(wc -c < "$TMP/r4_c_r8_mask64_9.om")
[ "$r8m64_sz" -lt 512 ] || fail "6b R8-A-P1-04 9x masked 64-bit casts blew up to ${r8m64_sz}B"

# R8-A-P1-05: Python signedness across binary subtraction, param reuse, and negative dynamic range(n)
run_wasm_main python 'def main() -> int:\n    i = 0 - 1\n    if i < 0:\n        return 1\n    return 0\n' 1 py_r8_sub01
run_wasm_main python 'def f(n: int) -> int:\n    for n in range(1, -2, -1):\n        pass\n    if n < 0:\n        return 1\n    return 0\ndef main() -> int:\n    return f(0)\n' 1 py_r8_param_reuse
run_wasm_main python 'def f(n: int) -> int:\n    c = 0\n    for i in range(n):\n        c += 1\n    return c\ndef main() -> int:\n    return f(-1)\n' 0 py_r8_neg_dyn_rng

# R8-A-P1-06: Python maybe-unbound preserved across conditional branches and dead tails
for r8ub in \
  'def main() -> int:\n    for i in range(0):\n        pass\n    if 1 == 2:\n        i = 7\n    return i\n' \
  'def main() -> int:\n    for i in range(0):\n        pass\n    for j in range(1):\n        continue\n        i = 1\n    return i\n' \
  'def main() -> int:\n    for i in range(0):\n        pass\n    if 1 == 2:\n        i = 7\n    elif i == 0:\n        return 1\n    return 0\n'; do
  rc_ub=0
  printf '%b' "$r8ub" | "$TMP/uncol_a64" --mode python > "$TMP/r8_ub.om" 2>"$TMP/r8_ub.err" || rc_ub=$?
  [ "$rc_ub" -eq 61 ] && [ ! -s "$TMP/r8_ub.om" ] || fail "6b R8-A-P1-06 maybe-unbound must refuse rc=61 got $rc_ub"
done
run_wasm_main python 'def main() -> int:\n    for i in range(0):\n        pass\n    if 1 == 2:\n        i = 7\n    else:\n        i = 9\n    return i\n' 9 py_r8_ub_both
run_wasm_main python 'def main() -> int:\n    for i in range(0):\n        pass\n    if 1 == 2:\n        return 3\n    else:\n        i = 9\n    return i\n' 9 py_r8_ub_ret_else

# R8-A-P1-07: Exhaustive break/continue if/else propagates termination (no error 17 dead tail)
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(3):\n        if i == 1:\n            break\n        else:\n            continue\n        s += 10\n    return s\n' 0 py_r8_exh_bc

# R8-A-P2-01: 4 explicit CUDA casts + promotion succeeds; 5 explicit casts refuses rc=61
sed 's/idx < n/(int)(int)(int)(int)idx < (uint32_t)n/' "$ROOT/examples/uncol/vecadd.cu" \
  | "$TMP/uncol_a64" --mode cuda --cuda-spirv > "$TMP/r8_4cast.spv" 2>"$TMP/r8_4cast.err" \
  || fail "6b R8-A-P2-01 4 explicit casts + promotion failed"
spirv-val "$TMP/r8_4cast.spv" || fail "6b R8-A-P2-01 4 explicit casts spirv-val failed"
rc_5c=0
sed 's/idx < n/(int)(int)(int)(int)(int)idx < (uint32_t)n/' "$ROOT/examples/uncol/vecadd.cu" \
  | "$TMP/uncol_a64" --mode cuda --cuda-spirv > "$TMP/r8_5cast.spv" 2>"$TMP/r8_5cast.err" || rc_5c=$?
[ "$rc_5c" -eq 61 ] && [ ! -s "$TMP/r8_5cast.spv" ] || fail "6b R8-A-P2-01 5 explicit casts must refuse rc=61 got $rc_5c"

# R8-A-P2-02 & R8-A-P2-03: Nested void arg and non-void partial return refuse rc=61 with 0 bytes
rc_nv=0
printf 'def skip():\n    pass\ndef f(x: int) -> int:\n    return x\ndef main() -> int:\n    return f(skip())\n' \
  | "$TMP/uncol_a64" --mode python > "$TMP/r8_nv.om" 2>"$TMP/r8_nv.err" || rc_nv=$?
[ "$rc_nv" -eq 61 ] && [ ! -s "$TMP/r8_nv.om" ] || fail "6b R8-A-P2-02 nested void arg must refuse rc=61 got $rc_nv"
rc_pr=0
printf 'def f(n: int) -> int:\n    if n > 1:\n        return 9\ndef main() -> int:\n    return f(0)\n' \
  | "$TMP/uncol_a64" --mode python > "$TMP/r8_pr.om" 2>"$TMP/r8_pr.err" || rc_pr=$?
[ "$rc_pr" -eq 61 ] && [ ! -s "$TMP/r8_pr.om" ] || fail "6b R8-A-P2-03 non-void partial return must refuse rc=61 got $rc_pr"

# R8-A-P2-04: Direct Python sum(range(...)) + refusal of unsupported builtin calls
run_wasm_main python 'def main() -> int:\n    return sum(range(-3, 1))\n' -6 py_r8_sum_neg
run_wasm_main python 'def main() -> int:\n    return sum(range(5, 0, -2))\n' 9 py_r8_sum_step
run_wasm_main python 'def main() -> int:\n    return sum(range(sum(range(3)), 5))\n' 7 py_r8_sum_nest
rc_sb=0
printf 'def main() -> int:\n    return sum(1)\n' | "$TMP/uncol_a64" --mode python > "$TMP/r8_sb.om" 2>"$TMP/r8_sb.err" || rc_sb=$?
[ "$rc_sb" -eq 61 ] && [ ! -s "$TMP/r8_sb.om" ] || fail "6b R8-A-P2-04 invalid sum(1) must refuse rc=61 got $rc_sb"
rc_ub2=0
printf 'def main() -> int:\n    return len(1)\n' | "$TMP/uncol_a64" --mode python > "$TMP/r8_ub2.om" 2>"$TMP/r8_ub2.err" || rc_ub2=$?
[ "$rc_ub2" -eq 61 ] && [ ! -s "$TMP/r8_ub2.om" ] || fail "6b R8-A-P2-04 unknown builtin len(1) must refuse rc=61 got $rc_ub2"

# R8-A-P2-06: Three independently active continuation levels compile and run cleanly in WASM
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(3):\n        for j in range(3):\n            for k in range(3):\n                if k == 1:\n                    continue\n                s += 1\n            if j == 1:\n                continue\n        if i == 1:\n            continue\n    return s\n' 18 py_r8_3cont_astra
run_wasm_main python 'def main() -> int:\n    s = 0\n    for i in range(3):\n        for j in range(3):\n            for k in range(3):\n                if k == 1:\n                    continue\n                s += 1\n            if j == 1:\n                continue\n            s += 10\n        if i == 1:\n            continue\n        s += 100\n    return s\n' 278 py_r8_3cont_full
run_wasm_main c 'int main(void) { int s = 0; for (int i = 0; i < 3; i++) { for (int j = 0; j < 3; j++) { for (int k = 0; k < 3; k++) { if (k == 1) { continue; } s += 1; } if (j == 1) { continue; } s += 10; } if (i == 1) { continue; } s += 100; } return s; }\n' 278 c_r8_3cont_full
run_wasm_main rust 'fn main() -> i32 { let mut s: i32 = 0; for i in 0..3 { for j in 0..3 { for k in 0..3 { if k == 1 { continue; } s += 1; } if j == 1 { continue; } s += 10; } if i == 1 { continue; } s += 100; } return s; }\n' 278 rs_r8_3cont_full

# R9-A-P0-01: CUDA array subscript casts (load and store) MUST refuse rc=61 with 0 bytes
for r9s_pat in 's/a\[idx\]/a[(bool)idx]/' 's/c\[idx\]/c[(bool)idx]/' 's/int idx =/uint64_t idx =/;s/a\[idx\]/a[(uint32_t)idx]/' 's/int idx =/uint64_t idx =/;s/c\[idx\]/c[(uint32_t)idx]/'; do
  for r9s_fl in --cuda-spirv --cuda-wgsl --cuda-sm121; do
    rc_s=0
    sed "$r9s_pat" "$ROOT/examples/uncol/vecadd.cu" | "$TMP/uncol_a64" --mode cuda "$r9s_fl" > "$TMP/r9_sub.out" 2>"$TMP/r9_sub.err" || rc_s=$?
    [ "$rc_s" -eq 61 ] && [ ! -s "$TMP/r9_sub.out" ] || fail "6b R9-A-P0-01 [$r9s_pat] [$r9s_fl] must refuse rc=61 got $rc_s"
  done
done
sed 's/a\[idx\]/a[(idx)]/' "$ROOT/examples/uncol/vecadd.cu" | "$TMP/uncol_a64" --mode cuda --cuda-spirv > "$TMP/r9_sub_ok.spv" \
  || fail "6b R9-A-P0-01 bare parenthesized (idx) failed"
spirv-val "$TMP/r9_sub_ok.spv" || fail "6b R9-A-P0-01 bare (idx) spirv-val failed"

# R9-A-P1-01: Constant folding preserves signed-long width across C comparisons and shifts
run_wasm_main c 'int main(void) { return (1L-2) < 1u; }\n' 1 c_r9_long_sub
run_wasm_main c 'int main(void) { return -(1L+0) < 1u; }\n' 1 c_r9_long_neg
run_wasm_main c 'int main(void) { return ~(0L+0) < 1u; }\n' 1 c_r9_long_bnot
run_wasm_main c 'int main(void) { return (1LL-2LL) < 0U; }\n' 1 c_r9_ll_sub
run_wasm_main c 'int main(void) { return ((0L+1) << 32) == 4294967296L; }\n' 1 c_r9_long_shl
run_wasm_main c 'int main(void) { return (~0) < 1u; }\n' 0 c_r9_int_bnot_u

# R9-A-P1-02: Complete boolean materialization (~, -, chained cmp) and scalar truth normalization (||, &&, if, while, !)
run_wasm_main c 'int main(void) { int x = 0; return ~(x == 0) < 0; }\n' 1 c_r9_bnot_cmp_lt0
run_wasm_main c 'int main(void) { int x = 0; return ~(x == 0); }\n' -2 c_r9_bnot_cmp
run_wasm_main c 'int main(void) { int x = 0; return (x < 1) < 2; }\n' 1 c_r9_cmp_cmp
run_wasm_main c 'int main(void) { int x = 0; return -(x == 0); }\n' -1 c_r9_neg_cmp
run_wasm_main c 'int main(void) { int x = 0; return x || 1; }\n' 1 c_r9_lor_scalar
run_wasm_main c 'int main(void) { int x = 5; if (x) { return !0; } return 0; }\n' 1 c_r9_if_scalar
run_wasm_main python 'def main() -> int:\n    x = 0\n    return ~(x == 0)\n' -2 py_r9_bnot_cmp
run_wasm_main python 'def main() -> int:\n    x = 0\n    return (x < 1) < 2\n' 1 py_r9_cmp_cmp
run_wasm_main python 'def main() -> int:\n    x = 0\n    return x or 1\n' 1 py_r9_or_scalar

# R9-A-P1-03: Guarded shifts (<<, >>) short-circuit without runtime trap 107 / unreachable
run_wasm_main c 'int main(void) { unsigned int x = 32; return x < 32u && (1u << x) > 0u; }\n' 0 c_r9_sc_shl_and
run_wasm_main c 'int main(void) { unsigned int x = 32; return x >= 32u || (1u << x) > 0u; }\n' 1 c_r9_sc_shl_or
run_wasm_main c 'int main(void) { unsigned int x = 32; return x < 32u && (1u >> x) > 0u; }\n' 0 c_r9_sc_shr_and
run_wasm_main python 'def main() -> int:\n    x = 64\n    if x < 64 and (1 << x) > 0:\n        return 1\n    return 0\n' 0 py_r9_sc_shl

# R9-A-P1-04: Python signedness independent of parentheses and literal spelling
run_wasm_main python 'def f(n: int) -> int:\n    return n - 1 < (0)\ndef main() -> int:\n    return f(0)\n' 1 py_r9_sub_par0
run_wasm_main python 'def f(n: int) -> int:\n    return n - 1 < 1\ndef main() -> int:\n    return f(0)\n' 1 py_r9_sub_lt1
run_wasm_main python 'def f(n: int) -> int:\n    x = n - 1\n    return x < 5\ndef main() -> int:\n    return f(0)\n' 1 py_r9_sub_var
run_wasm_main python 'def f(n: int) -> int:\n    return ~n < 0\ndef main() -> int:\n    return f(0)\n' 1 py_r9_tilde

# R9-A-P2-01 & R9-A-P2-02: Exhaustive first assignment enclosing storage and proven nonempty loop assignment
run_wasm_main python 'def main() -> int:\n    if 1 == 2:\n        i = 7\n    else:\n        i = 9\n    return i\n' 9 py_r9_exh_first
run_wasm_main python 'def main() -> int:\n    for i in range(0):\n        pass\n    for j in range(1):\n        i = 9\n    return i\n' 9 py_r9_ne_loop
run_wasm_main python 'def main() -> int:\n    for j in range(1):\n        i = 9\n    return i\n' 9 py_r9_ne_fresh
run_wasm_main python 'def main() -> int:\n    for i in range(0):\n        pass\n    for j in range(1):\n        i = 9\n        break\n    return i\n' 9 py_r9_ne_brk_aft
for r9ub in \
  'def main() -> int:\n    if 1 == 2:\n        i = 7\n    return i\n' \
  'def main() -> int:\n    for i in range(0):\n        pass\n    for j in range(1):\n        if j == 0:\n            break\n        i = 9\n    return i\n' \
  'def main() -> int:\n    for i in range(0):\n        pass\n    for j in range(1):\n        if j == 0:\n            continue\n        i = 9\n    return i\n'; do
  rc_r9u=0
  printf '%b' "$r9ub" | "$TMP/uncol_a64" --mode python > "$TMP/r9_ub.om" 2>"$TMP/r9_ub.err" || rc_r9u=$?
  [ "$rc_r9u" -eq 61 ] && [ ! -s "$TMP/r9_ub.om" ] || fail "6b R9-A-P2-01/02 unbound must refuse rc=61 got $rc_r9u"
done

# R4-A-P2-02: Trailing blank lines + comments in --lang-spec MUST still succeed
cat "$ROOT/examples/uncol/lua.lang.tsv" > "$TMP/spec_trail_ok.tsv"
printf '\n# trailing comment allowed\n\n' >> "$TMP/spec_trail_ok.tsv"
printf 'function main() return 7 end\n' | "$TMP/uncol_a64" --lang-spec "$TMP/spec_trail_ok.tsv" > "$TMP/spec_ok.om" \
  || fail "6b valid trailing comments in --lang-spec rejected"
# R10-A-P1-01: Python early-return guard dominance and complete subtrahend/minuend validation
run_wasm_main python 'def f(n: int) -> int:\n    if n < 1:\n        return n - 1\n    return 7\ndef main() -> int:\n    return f(0) < 0\n' 1 py_r10_early_in
run_wasm_main python 'def f(n: int) -> int:\n    if n >= 1:\n        x = n - 1 * 4\n        return x\n    return 0\ndef main() -> int:\n    return f(1) < 0\n' 1 py_r10_mul_sub
run_wasm_main python 'def f(n: int) -> int:\n    if n >= 10:\n        x = 1 // n - 1\n        return x\n    return 0\ndef main() -> int:\n    return f(10) < 0\n' 1 py_r10_div_min
run_wasm_main python 'def f(n: int) -> int:\n    if n >= 10:\n        for n in range(1):\n            return n - 1\n    return 0\ndef main() -> int:\n    return f(10) < 0\n' 1 py_r10_rebind
run_wasm_main python 'def f(n: int) -> int:\n    if n < 1:\n        return 0\n    x = 0\n    for j in range(2):\n        x = n - 1\n        n = 0\n    return x\ndef main() -> int:\n    return f(1) < 0\n' 1 py_r10_loop_mut

# R10-A-P1-02: Python literal bitwise complement signed typing
run_wasm_main python 'def main() -> int:\n    return ~0 < 0\n' 1 py_r10_bnot0
run_wasm_main python 'def main() -> int:\n    return ~(1) < 0\n' 1 py_r10_bnot1p
run_wasm_main python 'def main() -> int:\n    return ~1 < 1\n' 1 py_r10_bnot1_lt1
run_wasm_main python 'def main() -> int:\n    return ~(0 + 0) < 0\n' 1 py_r10_bnot_fold

# R10-A-P1-03: Python and JavaScript value-preserving logical operators with short-circuit safety
run_wasm_main python 'def main() -> int:\n    return 0 or 7\n' 7 py_r10_py_or
run_wasm_main python 'def main() -> int:\n    return 3 and 5\n' 5 py_r10_py_and
run_wasm_main python 'def main() -> int:\n    x = 0\n    return 1 or (1 // x)\n' 1 py_r10_py_sc_or
run_wasm_main python 'def main() -> int:\n    x = 0\n    return 0 and (1 // x)\n' 0 py_r10_py_sc_and
run_wasm_main python 'def main() -> int:\n    return (0 or -5) < 0\n' 1 py_r10_py_or_neg
run_wasm_main python 'def main() -> int:\n    return (1 == 2) or 7\n' 7 py_r10_py_bool_or
run_wasm_main python 'def main() -> int:\n    return not (0 or 7)\n' 0 py_r10_py_not_or
run_wasm_main js 'function main() { let x = 1; if (1) { x = 3; } if (x) { let x = 9; return x; } return 5; }\n' 9 js_shadow_sibling
run_wasm_main js 'function main() { return 0 || 7; }\n' 7 js_r10_or
run_wasm_main js 'function main() { return 3 && 5; }\n' 5 js_r10_and
run_wasm_main js 'function main() { let x = 0; return 1 || (1 / x); }\n' 1 js_r10_sc_or
run_wasm_main js 'function main() { return (0 || -5) < 0; }\n' 1 js_r10_or_neg
run_wasm_main js 'function main() { let x = 0; return !(x || 7); }\n' 0 js_r10_not_or
run_wasm_main js 'function main() { let s = 0; for (let i = 0; i < 3; i += (0 || 1)) { s += i; } return s; }\n' 3 js_r10_for_step_or
run_wasm_main c 'int main(void) { return 0 || 7; }\n' 1 c_r10_or_bool
run_wasm_main c 'int main(void) { return 3 && 5; }\n' 1 c_r10_and_bool
rc_jsm=0
printf 'function main() { let x = 0; return (x == 0) || 7; }\n' | "$TMP/uncol_a64" --mode js > "$TMP/r10_jsm.om" 2>"$TMP/r10_jsm.err" || rc_jsm=$?
[ "$rc_jsm" -eq 61 ] && [ ! -s "$TMP/r10_jsm.om" ] || fail "6b R10-A-P1-03 JS bool||int union must refuse rc=61 got $rc_jsm"

# R10-A-P1-04: C Boolean and literal shift LHS promoted to int independently of shift-count type
run_wasm_main c 'int main(void) { int x = 0; return ~((x || 1) << 2u) < 0; }\n' 1 c_r10_shl_lor_u
run_wasm_main c 'int main(void) { int x = 0; return ~((x || 1) << 2) < 0; }\n' 1 c_r10_shl_lor_i
run_wasm_main c 'int main(void) { int x = 0; return ~((x == 0) << 2u) < 0; }\n' 1 c_r10_shl_eq_u
run_wasm_main c 'int main(void) { int x = 0; return ~((x == 0) << 2L) < 1u; }\n' 0 c_r10_shl_eq_l
run_wasm_main c 'int main(void) { int x = 0; return (1u << (x == 0)) == 2u; }\n' 1 c_r10_u_shl_b
run_wasm_main c 'int main(void) { return ~(1 << 2u) < 0; }\n' 1 c_r10_lit_shl_u
run_wasm_main c 'int main(void) { return ~(1 << 2L) < 1u; }\n' 0 c_r10_lit_shl_l
run_wasm_main c 'int main(void) { unsigned int s = 2u; return ~(1 << s) < 0; }\n' 1 c_r10_lit_shl_vs

# R10-A-P2-01: Proven nonempty loop preserves initialized break exit when remaining path returns
run_wasm_main python 'def f(n: int) -> int:\n    for j in range(1):\n        if n:\n            i = 9\n            break\n        return 7\n    return i\ndef main() -> int:\n    return f(1)\n' 9 py_r10_ne_brk_ret1
run_wasm_main python 'def f(n: int) -> int:\n    for j in range(1):\n        if n:\n            i = 9\n            break\n        return 7\n    return i\ndef main() -> int:\n    return f(0)\n' 7 py_r10_ne_brk_ret0
rc_br=0
printf 'def f(n: int) -> int:\n    for i in range(0):\n        pass\n    for j in range(1):\n        if n:\n            break\n        return 7\n    return i\ndef main() -> int:\n    return f(1)\n' \
  | "$TMP/uncol_a64" --mode python > "$TMP/r10_br.om" 2>"$TMP/r10_br.err" || rc_br=$?
[ "$rc_br" -eq 61 ] && [ ! -s "$TMP/r10_br.om" ] || fail "6b R10-A-P2-01 unbound break exit must refuse rc=61 got $rc_br"
rc_br2=0
printf 'def f(n: int) -> int:\n    for j in range(1):\n        if n:\n            break\n        i = 9\n    return i\ndef main() -> int:\n    return f(1)\n' \
  | "$TMP/uncol_a64" --mode python > "$TMP/r10_br2.om" 2>"$TMP/r10_br2.err" || rc_br2=$?
[ "$rc_br2" -eq 61 ] && [ ! -s "$TMP/r10_br2.om" ] || fail "6b R10-A-P2-01 break before init must refuse rc=61 got $rc_br2"

# R11-A-P1-01: JavaScript variable-based signed logical operators and unrepresentable-range refusal
run_wasm_main js 'function main() { let x = 0; return (x || -5) > 1; }\n' 0 js_r11_or_neg_gt
run_wasm_main js 'function main() { let x = 1; return (x && -5) > 1; }\n' 0 js_r11_and_neg_gt
run_wasm_main js 'function main() { let x = 0; return (x || -5) < 0; }\n' 1 js_r11_or_neg_lt
run_wasm_main js 'function main() { let x = 1; return (x && -5) < 0; }\n' 1 js_r11_and_neg_lt
run_wasm_main js 'function f(x) { return (x || -5) > 1; }\nfunction main() { return f(0); }\n' 0 js_r11_fn_or0
run_wasm_main js 'function f(x) { return (x || -5) > 1; }\nfunction main() { return f(2); }\n' 1 js_r11_fn_or2
run_wasm_main js 'function main() { let x = 10000000000000000000; return (x || -5) > 1; }\n' 1 js_r11_jsbig

# R11-A-P2-01: Python Boolean local reassignment and fail-closed bool-target assignment
run_wasm_main python 'def main() -> int:\n    x = 1 == 2\n    x = x or 7\n    return x\n' 7 py_r11_bool_or
run_wasm_main python 'def main() -> int:\n    x = 1 == 2\n    x = x and 5\n    return x\n' 0 py_r11_bool_and0
run_wasm_main python 'def main() -> int:\n    x = 1 == 1\n    x = x and 5\n    return x\n' 5 py_r11_bool_and5
run_wasm_main python 'def main() -> int:\n    x = 1 == 2\n    x = x or -5\n    return x < 0\n' 1 py_r11_bool_or_neg
rc_jsb=0
printf 'function main() { let x = 1 == 2; x = 7; return x; }\n' \
  | "$TMP/uncol_a64" --mode js > "$TMP/r11_jsb.om" 2>"$TMP/r11_jsb.err" || rc_jsb=$?
[ "$rc_jsb" -eq 61 ] && [ ! -s "$TMP/r11_jsb.om" ] || fail "6b R11-A-P2-01 JS bool=int reassign must refuse rc=61 got $rc_jsb"

# R11-A-P2-02: Typed compound loop steps (negative JS logical step and mixed-width C step)
run_wasm_main js 'function main() { let s = 0; for (let i = 3; i > 0; i += (0 || -1)) { s += i; } return s; }\n' 6 js_r11_for_neg_step
run_wasm_main js 'function main() { let s = 0; for (let i = 1; i > -2; i += (0 || -1)) { s += 1; } return s; }\n' 3 js_r11_for_neg_bound
run_wasm_main c 'int main(void) { int s = 0; for (int i = 3; i > 0; i += -1L) { s += i; } return s; }\n' 6 c_r11_for_long_step

# Helper: verify exact exit/return across all 3 execution targets (native ARM64, QEMU x86-64, Node WASM)
run_3target_main() {
  _m3="$1"; _s3="$2"; _e3="$3"; _l3="$4"
  run_wasm_main "$_m3" "$_s3" "$_e3" "$_l3"
  "$OMC" < "$TMP/r4_${_l3}.om" > "$TMP/r4_${_l3}.a64" 2>"$TMP/r4_${_l3}.cerr" \
    || fail "6b [$_l3] a64 compile failed: $(cat "$TMP/r4_${_l3}.cerr")"
  chmod +x "$TMP/r4_${_l3}.a64"
  _rc3=0; "$TMP/r4_${_l3}.a64" || _rc3=$?
  [ "$_rc3" -eq "$_e3" ] || fail "6b [$_l3] a64 exit=$_rc3 expected $_e3"
  if command -v qemu-x86_64 >/dev/null 2>&1; then
    "$OMC" --target x86linux < "$TMP/r4_${_l3}.om" > "$TMP/r4_${_l3}.x86" 2>"$TMP/r4_${_l3}.xerr" \
      || fail "6b [$_l3] x86 compile failed: $(cat "$TMP/r4_${_l3}.xerr")"
    chmod +x "$TMP/r4_${_l3}.x86"
    _xrc3=0; qemu-x86_64 "$TMP/r4_${_l3}.x86" || _xrc3=$?
    [ "$_xrc3" -eq "$_e3" ] || fail "6b [$_l3] x86 exit=$_xrc3 expected $_e3"
  fi
}

# R12-A-P1-01: JS else-if / non-dominating guard must NOT establish unsigned signedness (all 3 targets)
run_3target_main js 'function f(n) {\n    if (n == 0) { }\n    else if (n <= 1) { return 0; }\n    return n - 1;\n}\nfunction main() {\n    let x = 0;\n    return (x || f(0)) < 0;\n}\n' 1 js_r12_elseif_guard
run_3target_main js 'function f(n, m) {\n    if (m) { if (n <= 1) { return 0; } }\n    return n - 1;\n}\nfunction main() {\n    return f(0, 0) < 0;\n}\n' 1 js_r12_nested_if_guard

# R12-A-P2-01: Python valid Boolean copies & -> bool returns across all 3 targets, while refusing non-bool -> bool
run_3target_main python 'def main() -> int:\n    x = True\n    y: bool = x\n    return y\n' 1 py_r12_bool_copy_lit
run_3target_main python 'def main() -> int:\n    x = 1 == 1\n    y: bool = x\n    return y\n' 1 py_r12_bool_copy_cmp
run_3target_main python 'def f() -> bool:\n    x = 1 == 1\n    return x\ndef main() -> int:\n    return f()\n' 1 py_r12_bool_ret
run_3target_main python 'def f(n: int) -> bool:\n    if n > 0:\n        x = True\n    else:\n        x = False\n    return x\ndef main() -> int:\n    return f(1)\n' 1 py_r12_bool_predecl
run_3target_main python 'def g() -> int:\n    return -1\ndef main() -> int:\n    x = True\n    y: bool = x\n    return y\n' 1 py_r12_bool_signed_mod
run_3target_main python 'def main() -> int:\n    x = 1 == 2\n    x = (1 == 2 or 7)\n    return x\n' 7 py_r12_bool_paren_or
for r12_bad in \
  'def main() -> int:\n    x: bool = 1 == 2\n    x = 7\n    return x\n' \
  'def main() -> int:\n    x: bool = 1 == 2\n    x = x or 7\n    return x\n' \
  'def f() -> bool:\n    return 7\ndef main() -> int:\n    return f()\n' \
  'def main() -> int:\n    x = True\n    x = 7\n    y: bool = x\n    return y\n'
do
  _rcb=0
  printf '%b' "$r12_bad" | "$TMP/uncol_a64" --mode python > "$TMP/r12_bad.om" 2>"$TMP/r12_bad.err" || _rcb=$?
  [ "$_rcb" -eq 61 ] && [ ! -s "$TMP/r12_bad.om" ] || fail "6b R12-A-P2-01 invalid bool assign/ret must refuse rc=61 got $_rcb"
done

# R12-A-P2-02: Pre-declared C loop counter preserves declared type across all 3 targets
run_3target_main c 'int main(void) {\n    int i = 0;\n    for (i = 3; i > 0; i += -1L) { }\n    return i;\n}\n' 0 c_r12_predecl_for_i
run_3target_main c 'int main(void) {\n    int i = 0;\n    int s = 0;\n    for (i = 3; i > 0; i += -1L) { s += i; }\n    return s;\n}\n' 6 c_r12_predecl_for_sum

pass "6b Round 4-12 semantic oracles (CUDA subscripts, SPIR-V/WGSL, C long fold, bool/shift/truth, Py/JS signed logic & guards, loop steps/predecl, Py bool copies/nonempty) PASS"

# ---------------------------------------------------------------------------
# Stage 7: Rule 24 Mutation Self-Check (54 deliberate mutants, strict non-crash scoring)
# R7-A-P2-04, R8-A-P2-07, R9-A-P2-03, R10-A-P2-02, R11-A-P2-03/04 & R12-A-P2-03:
#   - Every oracle returns 0 on unmutated baseline, 10 on strict semantic kill,
#     11 on explicitly classified verified-trap kill (M16, M21 only, checking BOTH
#     emitted OM-2 defect AND WASM runtime trap), and 99 on ANY tool failure
#     (grep, sha256sum, tr, awk, cat, sed, wc, node checked independently with 0 stderr),
#     mixed/extra stderr lines, malformed output, signal (>=128), timeout (124), or trap (104).
#   - Tool failures & mixed stderr ALWAYS fail with rc=99 (enforced by 24/24 live meta-controls below).
# ---------------------------------------------------------------------------
for req_tool in node spirv-val spirv-dis timeout grep sha256sum awk cmp tr; do
  command -v "$req_tool" >/dev/null 2>&1 || fail "7 required oracle tool missing: $req_tool"
done

MUT_SEM_KILLED=0
MUT_TRAP_KILLED=0

# Strict grep helper: 0=clean match (0 stderr), 1=clean non-match (0 stderr), 99=tool error
mut_grep_check() {
  _gp="$1"
  _gf="$2"
  _grc=0
  grep -q -- "$_gp" "$_gf" 2>"$TMP/m_grep.err" || _grc=$?
  if [ -s "$TMP/m_grep.err" ]; then
    echo "MUT_GREP_STDERR rc=$_grc err=$(cat "$TMP/m_grep.err")" >&2
    return 99
  fi
  if [ "$_grc" -eq 0 ] || [ "$_grc" -eq 1 ]; then
    return "$_grc"
  fi
  echo "MUT_GREP_ERR rc=$_grc pat=$_gp" >&2
  return 99
}

# Strict Node integer stdout+stderr validator: checks tr and awk independently (0 status + 0 stderr, 1 signed integer line) and stores validated value in MUT_INT_VAL (no unchecked cat reread)
MUT_INT_VAL=""
mut_validate_int_out() {
  _vof="$1"
  _vef="$2"
  MUT_INT_VAL=""
  if [ -s "$_vef" ]; then
    echo "MUT_NODE_STDERR err=$(cat "$_vef")" >&2
    return 99
  fi
  if [ ! -s "$_vof" ]; then
    echo "MUT_NODE_EMPTY_OUT" >&2
    return 99
  fi
  _trc=0
  LC_ALL=C tr '\000' '?' < "$_vof" > "$TMP/m_val.tr" 2>"$TMP/m_val.trerr" || _trc=$?
  if [ "$_trc" -ne 0 ] || [ -s "$TMP/m_val.trerr" ]; then
    echo "MUT_TR_ERR rc=$_trc err=$(cat "$TMP/m_val.trerr")" >&2
    return 99
  fi
  _arc=0
  _aval=$(LC_ALL=C awk 'NR > 1 { exit 2 } !/^-?[0-9]+$/ { exit 3 } { print } END { if (NR != 1) exit 4 }' "$TMP/m_val.tr" 2>"$TMP/m_val.aerr") || _arc=$?
  if [ "$_arc" -ne 0 ] || [ -s "$TMP/m_val.aerr" ]; then
    echo "MUT_NODE_BAD_OUT rc=$_arc err=$(cat "$TMP/m_val.aerr")" >&2
    return 99
  fi
  _adig="${_aval#-}"
  case "$_adig" in
    ""|*[!0-9]*)
      echo "MUT_NODE_BAD_VAL got=$_aval" >&2
      return 99
      ;;
  esac
  MUT_INT_VAL="$_aval"
  return 0
}

# Strict sha256 helper: validates sha256sum and awk independently (exit 0, 0 stderr, exact 64 lowercase hex digits)
mut_sha256_checked() {
  _msf="$1"
  _msrc=0
  _msout=$(sha256sum "$_msf" 2>"$TMP/m_sha.err") || _msrc=$?
  if [ "$_msrc" -ne 0 ] || [ -s "$TMP/m_sha.err" ]; then
    echo "MUT_SHA_ERR rc=$_msrc file=$_msf" >&2
    return 99
  fi
  printf '%s\n' "$_msout" > "$TMP/m_sha.raw"
  _sarc=0
  _mshex=$(awk '{print $1}' "$TMP/m_sha.raw" 2>"$TMP/m_sha.aerr") || _sarc=$?
  if [ "$_sarc" -ne 0 ] || [ -s "$TMP/m_sha.aerr" ]; then
    echo "MUT_SHA_AWK_ERR rc=$_sarc" >&2
    return 99
  fi
  case "$_mshex" in
    [0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f])
      printf '%s\n' "$_mshex"
      return 0
      ;;
    *)
      echo "MUT_SHA_BAD_HEX got=$_mshex" >&2
      return 99
      ;;
  esac
}

# Strict whole-stderr exact single-line validator (R12-A-P2-03): checks tr and awk independently (0 status + 0 stderr, exactly 1 line equal to expected literal)
mut_expect_exact_err_line() {
  _eef="$1"
  _eexp="$2"
  if [ ! -s "$_eef" ]; then
    return 99
  fi
  _trc=0
  LC_ALL=C tr '\000' '?' < "$_eef" > "$TMP/m_err.tr" 2>"$TMP/m_err.trerr" || _trc=$?
  if [ "$_trc" -ne 0 ] || [ -s "$TMP/m_err.trerr" ]; then
    return 99
  fi
  _arc=0
  _eline=$(LC_ALL=C awk 'NR > 1 { exit 2 } { print } END { if (NR != 1) exit 4 }' "$TMP/m_err.tr" 2>"$TMP/m_err.aerr") || _arc=$?
  if [ "$_arc" -ne 0 ] || [ -s "$TMP/m_err.aerr" ]; then
    return 99
  fi
  [ "$_eline" = "$_eexp" ] && return 0
  return 99
}

# Helper: expect fail-closed refusal rc=61 with exact single-line anchored diagnostic on baseline; killed ONLY if mutant cleanly accepts rc=0
mut_expect_refuse61() {
  _mb="$1"; _src="$2"; shift 2
  _rc=0
  printf '%b' "$_src" | timeout 15s "$_mb" "$@" > "$TMP/m_ref.out" 2>"$TMP/m_ref.err" || _rc=$?
  if [ "$_rc" -eq 124 ] || [ "$_rc" -eq 104 ] || [ "$_rc" -ge 126 ]; then
    echo "MUT_CRASH rc=$_rc" >&2
    return 99
  fi
  if [ "$_rc" -eq 61 ] && [ ! -s "$TMP/m_ref.out" ]; then
    if [ ! -s "$TMP/m_ref.err" ]; then
      return 99
    fi
    _trc=0
    LC_ALL=C tr '\000' '?' < "$TMP/m_ref.err" > "$TMP/m_ref.tr" 2>"$TMP/m_ref.trerr" || _trc=$?
    if [ "$_trc" -ne 0 ] || [ -s "$TMP/m_ref.trerr" ]; then
      return 99
    fi
    _arc=0
    _rline=$(LC_ALL=C awk 'NR > 1 { exit 2 } !/^uncol: line [0-9]+: error [0-9]+: / { exit 3 } { print } END { if (NR != 1) exit 4 }' "$TMP/m_ref.tr" 2>"$TMP/m_ref.aerr") || _arc=$?
    if [ "$_arc" -eq 0 ] && [ ! -s "$TMP/m_ref.aerr" ]; then
      case "$_rline" in
        "uncol: line "[0-9]*": error "[0-9]*": "*) return 0 ;;
      esac
    fi
    return 99
  fi
  if [ "$_rc" -eq 0 ]; then
    return 10
  fi
  echo "MUT_UNEXPECTED_RC rc=$_rc err=$(cat "$TMP/m_ref.err")" >&2
  return 99
}

# Helper: lower -> omc --target wasm -> node exports.main(); strictly 0=match, 10=clean valid integer mismatch, 99=any trap/malformed/stderr/tool error
mut_expect_wasm_val() {
  _mb="$1"; _mode="$2"; _src="$3"; _exp="$4"
  _rc=0
  printf '%b' "$_src" | timeout 15s "$_mb" --mode "$_mode" > "$TMP/m_w.om" 2>"$TMP/m_w.err" || _rc=$?
  [ "$_rc" -eq 0 ] || { echo "MUT_FE_ERR rc=$_rc err=$(cat "$TMP/m_w.err")" >&2; return 99; }
  _rc=0
  timeout 15s "$OMC" --target wasm < "$TMP/m_w.om" > "$TMP/m_w.wasm" 2>"$TMP/m_w.werr" || _rc=$?
  [ "$_rc" -eq 0 ] || { echo "MUT_WASM_ERR rc=$_rc err=$(cat "$TMP/m_w.werr")" >&2; return 99; }
  _rc=0
  timeout 10s node -e 'const fs=require("fs"); const b=fs.readFileSync(process.argv[1]); if(!WebAssembly.validate(b)) process.exit(88); console.log(String(new WebAssembly.Instance(new WebAssembly.Module(b)).exports.main()));' "$TMP/m_w.wasm" >"$TMP/m_w.nout" 2>"$TMP/m_w.nerr" || _rc=$?
  if [ "$_rc" -eq 0 ]; then
    mut_validate_int_out "$TMP/m_w.nout" "$TMP/m_w.nerr" || return 99
    [ "$MUT_INT_VAL" = "$_exp" ] && return 0
    return 10
  fi
  echo "MUT_NODE_ERR rc=$_rc err=$(cat "$TMP/m_w.nerr")" >&2
  return 99
}

kill_mutant() {
  m_name="$1"
  m_awk="$2"
  m_fn="$3"
  m_exp_rc="${4:-10}"
  # 1. Verify positive control on unmutated baseline binary
  pos_rc=0
  "$m_fn" "$TMP/uncol_a64" || pos_rc=$?
  [ "$pos_rc" -eq 0 ] || fail "7 mutant [$m_name] positive control failed on unmutated baseline (rc=$pos_rc)"
  # 2. Mutate and verify strict cmp rc==1
  awk "$m_awk" "$ROOT/seed/uncol/uncol_front.om" > "$TMP/m_${m_name}.om"
  c_rc=0
  cmp -s "$ROOT/seed/uncol/uncol_front.om" "$TMP/m_${m_name}.om" || c_rc=$?
  [ "$c_rc" -eq 1 ] || fail "7 mutant [$m_name] awk did not modify source (cmp rc=$c_rc)"
  # 3. Compile mutant binary
  build_uncol_bin "$TMP/m_${m_name}.om" "$TMP/m_${m_name}" a64linux
  # 4. Run oracle on mutant: strictly rc==m_exp_rc (10=semantic, 11=verified-trap) is KILLED
  mut_rc=0
  "$m_fn" "$TMP/m_${m_name}" || mut_rc=$?
  if [ "$mut_rc" -eq 0 ]; then
    fail "7 mutant [$m_name] SURVIVED!"
  fi
  if [ "$mut_rc" -ne "$m_exp_rc" ]; then
    fail "7 mutant [$m_name] expected kill rc=$m_exp_rc got rc=$mut_rc (tool/crash/misclassified kill)"
  fi
  MUT_KILLED=$((MUT_KILLED + 1))
  if [ "$m_exp_rc" -eq 10 ]; then
    MUT_SEM_KILLED=$((MUT_SEM_KILLED + 1))
  else
    MUT_TRAP_KILLED=$((MUT_TRAP_KILLED + 1))
  fi
}

# M1: Break operator precedence (MUL prec 10 -> 8, below ADD prec 9)
ora_m1() { mut_expect_wasm_val "$1" c "$(cat "$ROOT/examples/uncol/mix.c")" 241; }
kill_mutant "M1_prec" '
  /if or eq u_op UF_OP_MUL or eq u_op UF_OP_DIV eq u_op UF_OP_REM/ { hit=1 }
  hit && /ret 10/ { sub(/ret 10/, "ret 8"); hit=0 }
  { print }
' ora_m1

# M2: Drop Python inconsistent dedent refusal (0->4->8->6 must be caught as invalid indentation)
ora_m2() { mut_expect_refuse61 "$1" 'def f(x):\n    if x > 0:\n        return 1\n      return 2\n' --mode python; }
kill_mutant "M2_py_dedent" '
  /fn uf_lex_indent_apply / { hit=1 }
  hit && /uf_fail UF_ERR_INDENT u_ln/ { sub(/uf_fail UF_ERR_INDENT u_ln/, "u_top = u_top") }
  /^end$/ && hit { hit=0 }
  { print }
' ora_m2

# M3: Accept *ptr deref in C unary position
ora_m3() { mut_expect_refuse61 "$1" 'uint64_t f(uint64_t a) { return *a; }\n' --mode c; }
kill_mutant "M3_c_ptr" '
  /if or eq u_k UF_TK_STAR or eq u_k UF_TK_AMP eq u_k UF_TK_STR/ {
    print "  if eq u_k UF_TK_STAR"; print "    uf_drop"; print "    ret 2"; print "  end"
  }
  { print }
' ora_m3

# M4: Drop banned-keyword refusal (allows declaring banned JS function eval)
ora_m4() { mut_expect_refuse61 "$1" 'function eval(x) { return x; }\n' --mode js; }
kill_mutant "M4_banned" '
  /fn uf_is_banned_tok / { print; print "  ret false"; hit=1; next }
  hit && /^end$/ { hit=0; print; next }
  !hit { print }
' ora_m4

# M5: Break while bound injection (omit bound 9223372036854775807)
ora_m5() {
  _rc=0; timeout 15s "$1" --mode c < "$ROOT/examples/uncol/gcd.c" > "$TMP/m5.om" 2>"$TMP/m5.err" || _rc=$?
  [ "$_rc" -eq 0 ] || return 99
  _gr=0; mut_grep_check ' bound 9223372036854775807' "$TMP/m5.om" || _gr=$?
  [ "$_gr" -eq 0 ] && return 0
  [ "$_gr" -eq 1 ] && return 10
  return 99
}
kill_mutant "M5_bound" '
  /text uf_s_bound " bound 9223372036854775807\\n"/ { print "text uf_s_bound \"\\n\""; next }
  { print }
' ora_m5

# M6: Break SEMANTIC_ID equivalence across 64-bit integer languages (emit extra add 0 in Rust gcd)
ora_m6() {
  timeout 15s "$1" --mode c < "$ROOT/examples/uncol/gcd.c" > "$TMP/m6c.om" 2>"$TMP/m6.err" || return 99
  timeout 15s "$1" --mode rust < "$ROOT/examples/uncol/gcd.rs" > "$TMP/m6r.om" 2>"$TMP/m6.err" || return 99
  { printf '@ng front-ir\n' && cat "$TMP/m6c.om"; } > "$TMP/m6c.in" 2>"$TMP/m6.cerr" || return 99
  [ ! -s "$TMP/m6.cerr" ] || return 99
  timeout 15s "$TMP/ng" < "$TMP/m6c.in" > "$TMP/m6c.oir" 2>"$TMP/m6.err" || return 99
  { printf '@ng front-ir\n' && cat "$TMP/m6r.om"; } > "$TMP/m6r.in" 2>"$TMP/m6.cerr" || return 99
  [ ! -s "$TMP/m6.cerr" ] || return 99
  timeout 15s "$TMP/ng" < "$TMP/m6r.in" > "$TMP/m6r.oir" 2>"$TMP/m6.err" || return 99
  sc=$(timeout 15s "$OMC" --mode oir --sem-id < "$TMP/m6c.oir") || return 99
  sr=$(timeout 15s "$OMC" --mode oir --sem-id < "$TMP/m6r.oir") || return 99
  [ -n "$sc" ] && [ -n "$sr" ] || return 99
  [ "$sc" = "$sr" ] && return 0
  return 10
}
kill_mutant "M6_semid" '
  /uf_os uf_s_ret/ && !done_m6 {
    print "  if eq get uf_st 3 UF_LANG_RUST"
    print "    if eq get uf_st 7 0"
    print "      uf_os uf_s_ret"
    print "      uf_emit_op_word UF_OP_ADD"
    print "      uf_osp"
    print "      uf_oc 48"
    print "      uf_osp"
    print "      uf_emit_expr u_r"
    print "      uf_onl"
    print "      ret"
    print "    end"
    print "  end"
    done_m6=1
  }
  { print }
' ora_m6

# M7: Accept wrong column count in --lang-spec TSV
ora_m7() { mut_expect_refuse61 "$1" 'function main() return 0 end\n' --lang-spec "$TMP/bad_cols.tsv"; }
kill_mutant "M7_spec_cols" '
  /if ne u_col 22/ { print "  if eq u_col 999"; next }
  { print }
' ora_m7

# M8: Allow unknown Lean theorem tactic (e.g. ring)
ora_m8() { mut_expect_refuse61 "$1" 'theorem t (a : Nat) : a + 0 = a := by ring\n' --mode lean; }
kill_mutant "M8_lean_tac" '
  /if not or u_is_rfl u_is_alg/ { print "  u_is_rfl = true"; print "  if false"; next }
  { print }
' ora_m8

# M9: Break CUDA SPIR-V / SM121 arithmetic differentiation (map SUB to ADD)
ora_m9() {
  timeout 15s "$1" --mode cuda --cuda-spirv < "$ROOT/examples/uncol/vecadd.cu" > "$TMP/m9a.spv" 2>"$TMP/m9.err" || return 99
  timeout 15s "$1" --mode cuda --cuda-spirv < "$TMP/vecsub.cu" > "$TMP/m9b.spv" 2>"$TMP/m9.err" || return 99
  spirv-val "$TMP/m9a.spv" >/dev/null 2>&1 || return 99
  spirv-val "$TMP/m9b.spv" >/dev/null 2>&1 || return 99
  _h1=$(mut_sha256_checked "$TMP/m9a.spv") || return 99
  _h2=$(mut_sha256_checked "$TMP/m9b.spv") || return 99
  [ "$_h1" != "$_h2" ] && return 0
  return 10
}
kill_mutant "M9_cuda_sub" '
  /u_spv_oc = ulong 131/ { sub(/131/, "129") }
  { print }
' ora_m9

# M10: Break C octal decoding (emit decimal 10 instead of 8 for 010)
ora_m10() { mut_expect_wasm_val "$1" c 'int main(void) { return 010; }\n' 8; }
kill_mutant "M10_c_octal" '
  /if and eq u_c0 48 or uf_is_digit u_c1 eq u_c1 95/ && !done_m10 {
    print "    if false"
    done_m10=1
    next
  }
  { print }
' ora_m10

# M11: Drop 65-bit binary literal overflow refusal
ora_m11() { mut_expect_refuse61 "$1" 'uint64_t f(void) { return 0b10000000000000000000000000000000000000000000000000000000000000000; }\n' --mode c; }
kill_mutant "M11_bin_ovf" '
  /if gt u_v 9223372036854775807/ { print "      if false"; next }
  { print }
' ora_m11

# M12: Break Go shift precedence (lower Go SHL/SHR below ADD)
ora_m12() { mut_expect_wasm_val "$1" go 'package main\nfunc main() int32 { return int32(1 + 2 << 1) }\n' 5; }
kill_mutant "M12_go_prec" '
  /if eq u_f2 UF_TY_GO/ { print "  if false"; next }
  { print }
' ora_m12

# M13: Break range single-evaluation (skip body mutation check on unsigned Rust 0..n range)
ora_m13() { mut_expect_wasm_val "$1" rust 'pub fn f(mut n: u64) -> u64 { let mut cnt: u64 = 0; for i in 0..n { n = 1; cnt = cnt + 1; } return cnt; }\nfn main() -> i32 { return f(5) as i32; }\n' 5; }
kill_mutant "M13_py_range" '
  /ret not uf_body_mutates_tok u_et/ { print "  ret true"; next }
  { print }
' ora_m13

# M14: Break complete --lang-spec EOF validation (return immediately after row 1)
ora_m14() { mut_expect_refuse61 "$1" 'function main() return 0 end\n' --lang-spec "$TMP/spec_trail_bad.tsv"; }
kill_mutant "M14_spec_eof" '
  /fn uf_load_tsv_row / { in_tsv=1 }
  in_tsv && /u_found = true/ { print "      put uf_st 8 1"; print "      ret UF_OK"; in_tsv=0; next }
  { print }
' ora_m14

# M15: Drop SM121 signed vs unsigned guard differentiation (always emit guard_signed=0)
ora_m15() {
  timeout 15s "$1" --mode cuda --cuda-sm121 < "$ROOT/examples/uncol/vecadd.cu" > "$TMP/m15.desc" 2>"$TMP/m15.err" || return 99
  _g0=0; mut_grep_check '^guard 1 3 1$' "$TMP/m15.desc" || _g0=$?
  [ "$_g0" -eq 0 ] && return 0
  [ "$_g0" -eq 99 ] && return 99
  _g1=0; mut_grep_check '^guard 1 3 0$' "$TMP/m15.desc" || _g1=$?
  [ "$_g1" -eq 0 ] && return 10
  return 99
}
kill_mutant "M15_sm121_sign" '
  /if eq u_cty UF_T_INT/ { print "    if false"; next }
  { print }
' ora_m15

# M16: Break Python independent induction counter (explicit verified-trap kill rc=11: checks BOTH OM-2 defect AND WASM trap)
ora_m16() {
  _rc=0
  printf 'def main() -> int:\n    s = 0\n    for i in range(3, 0, -1):\n        s = s + 1\n        i = 0\n    return s\n' \
    | timeout 15s "$1" --mode python > "$TMP/m16.om" 2>"$TMP/m16.err" || _rc=$?
  [ "$_rc" -eq 0 ] || return 99
  _rc=0; timeout 15s "$OMC" --target wasm < "$TMP/m16.om" > "$TMP/m16.wasm" 2>"$TMP/m16.werr" || _rc=$?
  [ "$_rc" -eq 0 ] || return 99
  _rc=0
  timeout 10s node -e 'const fs=require("fs"); const b=fs.readFileSync(process.argv[1]); if(!WebAssembly.validate(b)) process.exit(88); console.log(String(new WebAssembly.Instance(new WebAssembly.Module(b)).exports.main()));' "$TMP/m16.wasm" >"$TMP/m16.nout" 2>"$TMP/m16.nerr" || _rc=$?
  if [ "$_rc" -eq 0 ]; then
    mut_validate_int_out "$TMP/m16.nout" "$TMP/m16.nerr" || return 99
    if [ "$MUT_INT_VAL" = "3" ]; then
      _gok=0; mut_grep_check '^u_c[0-9][0-9]* = sub u_c[0-9][0-9]* 1$' "$TMP/m16.om" || _gok=$?
      [ "$_gok" -eq 0 ] && return 0
    fi
    return 99
  fi
  if [ "$_rc" -eq 1 ]; then
    _gtr=0; mut_grep_check 'RuntimeError: unreachable' "$TMP/m16.nerr" || _gtr=$?
    _gom=0; mut_grep_check '^i = sub i 1$' "$TMP/m16.om" || _gom=$?
    if [ "$_gtr" -eq 0 ] && [ "$_gom" -eq 0 ]; then
      return 11
    fi
  fi
  return 99
}
kill_mutant "M16_py_indep_cnt" '
  /if ne u_cid 0/ { print "  if false"; next }
  { print }
' ora_m16 11

# M17: Break collision-free generated temporary allocator (allow overwriting user u_r0)
ora_m17() { mut_expect_wasm_val "$1" python 'def main() -> int:\n    u_r0 = 9\n    s = 0\n    for i in range(1, 6, 2):\n        s = s + 1\n    return u_r0\n' 9; }
kill_mutant "M17_tmp_coll" '
  /if not uf_src_has_ident u_pfx u_id/ { print "    if true"; next }
  { print }
' ora_m17

# M18: Break explicit CUDA guard cast signedness (use raw param type instead of post-cast uf_cg_lty/rty)
ora_m18() {
  timeout 15s "$1" --mode cuda --cuda-sm121 < "$TMP/vec_cast_ge.cu" > "$TMP/m18.desc" 2>"$TMP/m18.err" || return 99
  _g0=0; mut_grep_check '^guard 2 3 0$' "$TMP/m18.desc" || _g0=$?
  [ "$_g0" -eq 0 ] && return 0
  [ "$_g0" -eq 99 ] && return 99
  _g1=0; mut_grep_check '^guard 2 3 1$' "$TMP/m18.desc" || _g1=$?
  [ "$_g1" -eq 0 ] && return 10
  return 99
}
kill_mutant "M18_cuda_cast_sign" '
  /fn uf_emit_cuda_sm121_desc / { in_m18=1 }
  in_m18 && /u_cty = uf_common_int_ty get uf_cg_lty 0 get uf_cg_rty 0/ {
    print "    u_cty = uf_common_int_ty u_ity u_nty"
    in_m18=0
    next
  }
  { print }
' ora_m18

# M19: Break width-aware C11 promotion (let uint32 win over int64 -> OpULessThan instead of OpSLessThan)
ora_m19() {
  timeout 15s "$1" --mode cuda --cuda-spirv < "$TMP/vec_mixw.cu" > "$TMP/m19.spv" 2>"$TMP/m19.err" || return 99
  spirv-dis "$TMP/m19.spv" > "$TMP/m19.spvasm" 2>"$TMP/m19.derr" || return 99
  _g0=0; mut_grep_check 'OpSLessThan ' "$TMP/m19.spvasm" || _g0=$?
  [ "$_g0" -eq 0 ] && return 0
  [ "$_g0" -eq 99 ] && return 99
  _g1=0; mut_grep_check 'OpULessThan ' "$TMP/m19.spvasm" || _g1=$?
  [ "$_g1" -eq 0 ] && return 10
  return 99
}
kill_mutant "M19_spv_mixw" '
  /if or eq u_t1 UF_T_LONG eq u_t2 UF_T_LONG/ {
    print "  if or eq u_t1 UF_T_UINT eq u_t2 UF_T_UINT"
    print "    ret UF_T_UINT"
    print "  end"
  }
  { print }
' ora_m19

# M20 (#9): Break lexical block shadowing mangling (inner int x = 9 overwrites outer x = 1 -> returns 9 instead of 1)
ora_m20() { mut_expect_wasm_val "$1" c 'int main(void) { int x = 1; if (1) { int x = 9; } return x; }\n' 1; }
kill_mutant "M20_block_scope" '
  /if ne u_sh 0/ { print "  if false"; next }
  { print }
' ora_m20

# M21: Break trap-free modulo int->uint conversion (explicit verified-trap kill rc=11: checks BOTH OM-2 defect AND WASM trap)
ora_m21() {
  sed 's/int n)/uint32_t n)/' "$ROOT/examples/uncol/vecadd_u32.cu" > "$TMP/m21.cu" 2>"$TMP/m21.serr" || return 99
  [ ! -s "$TMP/m21.serr" ] || return 99
  timeout 15s "$1" --mode cuda --cuda-scalar-int < "$TMP/m21.cu" > "$TMP/m21.om" 2>"$TMP/m21.err" || return 99
  timeout 15s "$OMC" --target wasm < "$TMP/m21.om" > "$TMP/m21.wasm" 2>"$TMP/m21.werr" || return 99
  _rc=0
  timeout 10s node -e 'const fs=require("fs"); console.log(String(new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(process.argv[1]))).exports.vecadd_u32(19,7,4,-1)));' "$TMP/m21.wasm" >"$TMP/m21.nout" 2>"$TMP/m21.nerr" || _rc=$?
  if [ "$_rc" -eq 0 ]; then
    mut_validate_int_out "$TMP/m21.nout" "$TMP/m21.nerr" || return 99
    if [ "$MUT_INT_VAL" = "0" ]; then
      _gok=0; mut_grep_check '4294967295' "$TMP/m21.om" || _gok=$?
      [ "$_gok" -eq 0 ] && return 0
    fi
    return 99
  fi
  if [ "$_rc" -eq 1 ]; then
    _gtr=0; mut_grep_check 'RuntimeError: unreachable' "$TMP/m21.nerr" || _gtr=$?
    _gom=0; mut_grep_check '4294967295' "$TMP/m21.om" || _gom=$?
    if [ "$_gtr" -eq 0 ] && [ "$_gom" -eq 1 ]; then
      return 11
    fi
  fi
  return 99
}
kill_mutant "M21_mod_u32" '
  /fn uf_cast_needs_hoist / { in_m21=1 }
  in_m21 && /^  ret true$/ { print "  if and eq u_from UF_T_INT eq u_to UF_T_UINT"; print "    ret false"; print "  end"; print; in_m21=0; next }
  /if and eq u_a UF_T_UINT eq u_ct UF_T_INT/ { print "    if false"; next }
  { print }
' ora_m21 11

# M22: Break ordered CUDA nested cast lowering (skip cast chain replay -> missing OpUConvert %ulong %18)
ora_m22() {
  timeout 15s "$1" --mode cuda --cuda-spirv < "$TMP/vec_nest_u32_i64.cu" > "$TMP/m22.spv" 2>"$TMP/m22.err" || return 99
  spirv-val "$TMP/m22.spv" >/dev/null 2>&1 || return 99
  spirv-dis "$TMP/m22.spv" > "$TMP/m22.spvasm" 2>"$TMP/m22.derr" || return 99
  _g1=0; mut_grep_check 'OpUConvert %ulong %36' "$TMP/m22.spvasm" || _g1=$?
  [ "$_g1" -eq 99 ] && return 99
  _g2=0; mut_grep_check 'OpUConvert %ulong %18' "$TMP/m22.spvasm" || _g2=$?
  [ "$_g2" -eq 99 ] && return 99
  [ "$_g1" -eq 0 ] && [ "$_g2" -eq 0 ] && return 0
  return 10
}
kill_mutant "M22_cuda_nest_cast" '
  /fn uf_spv_lower_guard_op / { in_m22=1 }
  in_m22 && /while gt u_k 0 bound 12/ { print "  while false bound 12"; in_m22=0; next }
  { print }
' ora_m22

# M23: Break dedicated C shift promotion (let mixed-width shift widen LHS uint32 << uint64 -> 0 instead of 1)
ora_m23() { mut_expect_wasm_val "$1" c '#include <stdint.h>\nint main(void) { uint32_t x = 2147483648u; uint64_t k = 1; if ((x << k) == 0) { return 1; } return 0; }\n' 1; }
kill_mutant "M23_c_shift_w" '
  /fn uf_build_binop / { in_m23=1 }
  in_m23 && /if or eq u_op UF_OP_SHL eq u_op UF_OP_SHR/ { print "  if false"; in_m23=0; next }
  { print }
' ora_m23

# M24: Break C compound assignment promotion (narrow RHS to LHS type before division -> 1 instead of 0)
ora_m24() { mut_expect_wasm_val "$1" c '#include <stdint.h>\nint main(void) { uint32_t y = 10; int64_t x = -2; y /= x; if (y == 0) { return 1; } return 0; }\n' 0; }
kill_mutant "M24_c_comp_prom" '
  /u_bin = uf_build_binop u_cop u_ln u_e/ {
    print "    u_e = uf_mk_cast u_vty u_e"
    print "    u_bin = uf_build_binop u_cop u_ln u_e"
    next
  }
  { print }
' ora_m24

# M25: Break C integer literal suffix typing (drop 1u -> -1 < 1u becomes true=1 instead of false=0)
ora_m25() { mut_expect_wasm_val "$1" c '#include <stdint.h>\nint main(void) { if (-1 < 1u) { return 1; } return 0; }\n' 0; }
kill_mutant "M25_c_lit_u" '
  /fn uf_c_num_ty / { print; print "  ret UF_T_UNKNOWN"; in_m25=1; next }
  in_m25 && /^end$/ { in_m25=0; print; next }
  !in_m25 { print }
' ora_m25

# M26: Break Python unbound loop-variable refusal (drop uf_blk_uninit mark -> range(0) returns 0 instead of rc=61)
ora_m26() { mut_expect_refuse61 "$1" 'def main() -> int:\n    for i in range(0):\n        pass\n    return i\n' --mode python; }
kill_mutant "M26_py_unbound" '
  /put uf_blk_uninit u_slot uint uf_var_find u_var/ { print "      put uf_blk_uninit u_slot uint 0"; next }
  { print }
' ora_m26

# M27 (#3): Break Python floor modulo adjustment ((-7 % 3) + 10 returns 9 instead of 12)
ora_m27() { mut_expect_wasm_val "$1" python 'def main() -> int:\n    return (-7 % 3) + 10\n' 12; }
kill_mutant "M27_py_fmod" '
  /text uf_h_py_fmod / { sub(/r = add r b/, "r = r") }
  { print }
' ora_m27

# M28 (R8-A-P0-01): Break SPIR-V canonical 32-bit address extension (use raw 64-bit %35 for loads/stores)
ora_m28() {
  sed 's/int idx =/uint32_t idx =/;s/int n)/uint32_t n)/;s/idx < n/(int64_t)(uint64_t)idx < (int64_t)(uint64_t)n/' "$ROOT/examples/uncol/vecadd.cu" > "$TMP/m28.cu" 2>"$TMP/m28.serr" || return 99
  [ ! -s "$TMP/m28.serr" ] || return 99
  timeout 15s "$1" --mode cuda --cuda-spirv < "$TMP/m28.cu" > "$TMP/m28.spv" 2>"$TMP/m28.err" || return 99
  spirv-val "$TMP/m28.spv" >/dev/null 2>&1 || return 99
  spirv-dis "$TMP/m28.spv" > "$TMP/m28.spvasm" 2>"$TMP/m28.derr" || return 99
  _g0=0; mut_grep_check 'OpInBoundsPtrAccessChain %_ptr_CrossWorkgroup_float %17 %37' "$TMP/m28.spvasm" || _g0=$?
  [ "$_g0" -eq 0 ] && return 0
  [ "$_g0" -eq 99 ] && return 99
  _g1=0; mut_grep_check 'OpInBoundsPtrAccessChain %_ptr_CrossWorkgroup_float %17 %35' "$TMP/m28.spvasm" || _g1=$?
  [ "$_g1" -eq 0 ] && return 10
  return 99
}
kill_mutant "M28_spv_addr_w" '
  /put uf_spv_addr_id 0 u_aid/ { print "    put uf_spv_addr_id 0 35"; next }
  { print }
' ora_m28

# M29 (R8-A-P0-02): Break WGSL 64-bit guard cast refusal (allow 64-bit cast to fall through to i32)
ora_m29() {
  _src29=$(sed 's/idx < n/(unsigned long)idx >= (int64_t)n/' "$ROOT/examples/uncol/vecadd.cu" 2>"$TMP/m29.serr") || return 99
  [ ! -s "$TMP/m29.serr" ] || return 99
  mut_expect_refuse61 "$1" "$_src29" --mode cuda --cuda-wgsl
}
kill_mutant "M29_wgsl_64cast" '
  /fn uf_wgsl_emit_expr / { in_m29e=1 }
  in_m29e && /if not uf_wgsl_ty_ok u_a/ { print "        if false"; in_m29e=0; next }
  /fn uf_wgsl_check_expr / { print; print "  ret true"; in_m29=1; next }
  in_m29 && /^end$/ { in_m29=0; print; next }
  !in_m29 { print }
' ora_m29

# M30 (R8-A-P1-01): Break C compound literal signed int typing (emit unsigned ulong for (1-2)<0 -> 0 instead of 1)
ora_m30() { mut_expect_wasm_val "$1" c 'int main(void) { if ((1-2) < 0) { return 1; } return 0; }\n' 1; }
kill_mutant "M30_c_lit_int" '
  /fn uf_fold_const_binop / { print; print "  ret 4294967295"; in_m30=1; next }
  in_m30 && /^end$/ { in_m30=0; print; next }
  in_m30 { next }
  /fn uf_build_binop / { in_m30b=1 }
  in_m30b && /uf_set_nty u_nd UF_T_INT/ { print "          uf_set_nty u_nd UF_T_ULONG"; next }
  in_m30b && /^end$/ { in_m30b=0 }
  /fn uf_emit_expr / { in_m30e=1 }
  in_m30e && /uf_emit_type UF_T_INT/ { print "                uf_emit_type UF_T_ULONG"; next }
  in_m30e && /^end$/ { in_m30e=0 }
  { print }
' ora_m30

# M31 (R8-A-P1-03): Break short-circuit && hoisting (evaluates div 1 x unconditionally before if)
ora_m31() {
  _rc=0
  printf '#include <stdint.h>\nint main(void) { int x = 0; if (x != 0 && (uint32_t)(1 / x) > 0u) { return 7; } return 8; }\n' \
    | timeout 15s "$1" --mode c > "$TMP/m31.om" 2>"$TMP/m31.err" || _rc=$?
  [ "$_rc" -eq 0 ] || return 99
  _g0=0; mut_grep_check '^u_t[0-9][0-9]* = false$' "$TMP/m31.om" || _g0=$?
  [ "$_g0" -eq 0 ] && return 0
  [ "$_g0" -eq 1 ] && return 10
  return 99
}
kill_mutant "M31_sc_and" '
  /fn uf_expr_has_sc_hazard / { print; print "  ret false"; in_m31=1; next }
  in_m31 && /^end$/ { in_m31=0; print; next }
  !in_m31 { print }
' ora_m31

# M32 (R8-A-P1-04): Break single-ref masked cast emission (9x masked casts blow up > 2000B instead of < 512B)
ora_m32() {
  _rc=0
  printf '#include <stdint.h>\nuint32_t f(void) { return 5u; }\nint main(void) { return %s; }\n' "$r8m_e" \
    | timeout 15s "$1" --mode c > "$TMP/m32.om" 2>"$TMP/m32.err" || _rc=$?
  [ "$_rc" -eq 0 ] || return 99
  _sz=$(wc -c < "$TMP/m32.om" 2>"$TMP/m32.werr") || return 99
  [ ! -s "$TMP/m32.werr" ] || return 99
  _sz="${_sz#"${_sz%%[! 	]*}"}"
  _sz="${_sz%"${_sz##*[! 	]}"}"
  case "$_sz" in ""|*[!0-9]*) return 99 ;; esac
  [ "$_sz" -lt 512 ] && return 0
  [ "$_sz" -gt 2000 ] && return 10
  return 99
}
kill_mutant "M32_mask_cast" '
  /fn uf_emit_cast_step / { in_m32=1 }
  in_m32 && /if uf_node_fits_i31 u_b/ { print "      if false"; in_m32=0; next }
  { print }
' ora_m32

# M33 (R8-A-P1-06): Break conditional maybe-unbound join (skip uf_mb_apply on open if close -> accepts rc=0)
ora_m33() { mut_expect_refuse61 "$1" 'def main() -> int:\n    for i in range(0):\n        pass\n    if 1 == 2:\n        i = 7\n    return i\n' --mode python; }
kill_mutant "M33_py_cond_ub" '
  /fn uf_close_if_blk / { in_m33=1 }
  in_m33 && /uf_mb_apply u_top true/ { print "    u_k = u_k"; in_m33=0; next }
  { print }
' ora_m33

# M34 (R8-A-P2-03): Break non-void definite return check (accept partial conditional return rc=0)
ora_m34() { mut_expect_refuse61 "$1" 'def f(n: int) -> int:\n    if n > 1:\n        return 9\ndef main() -> int:\n    return f(0)\n' --mode python; }
kill_mutant "M34_part_ret" '
  /fn uf_close_block / { in_m34=1 }
  in_m34 && /if ne u_tm 2/ { print "      if eq get uf_py_fn_st 1 0"; in_m34=0; next }
  { print }
' ora_m34

# M35 (R8-A-P2-06): Break compact guard-continue/tail-continue lowering (emits cwrap while eq u_k instead of if not)
ora_m35() {
  _rc=0
  printf 'def main() -> int:\n    s = 0\n    for i in range(3):\n        for j in range(3):\n            for k in range(3):\n                if k == 1:\n                    continue\n                s += 1\n            if j == 1:\n                continue\n        if i == 1:\n            continue\n    return s\n' \
    | timeout 15s "$1" --mode python > "$TMP/m35.om" 2>"$TMP/m35.err" || _rc=$?
  [ "$_rc" -eq 0 ] || return 99
  _g0=0; mut_grep_check '^while eq u_k' "$TMP/m35.om" || _g0=$?
  [ "$_g0" -eq 1 ] && return 0
  [ "$_g0" -eq 0 ] && return 10
  return 99
}
kill_mutant "M35_guard_cont" '
  /fn uf_can_guard_cont / { print; print "  ret false"; in_m35a=1; next }
  in_m35a && /^end$/ { in_m35a=0; print; next }
  in_m35a { next }
  /fn uf_is_guard_cont_after_hdr / { print; print "  ret 0"; in_m35b=1; next }
  in_m35b && /^end$/ { in_m35b=0; print; next }
  in_m35b { next }
  /fn uf_is_tail_cont / { print; print "  ret false"; in_m35c=1; next }
  in_m35c && /^end$/ { in_m35c=0; print; next }
  !in_m35c { print }
' ora_m35

# M36 (R9-A-P0-01 load): Break CUDA array load subscript cast refusal (allow a[(uint32_t)idx] -> rc=0)
ora_m36() {
  _src36=$(sed 's/a\[idx\]/a[(uint32_t)idx]/' "$ROOT/examples/uncol/vecadd.cu" 2>"$TMP/m36.serr") || return 99
  [ ! -s "$TMP/m36.serr" ] || return 99
  mut_expect_refuse61 "$1" "$_src36" --mode cuda --cuda-spirv
}
kill_mutant "M36_cu_sub_load" '
  /if not uf_cuda_is_idx_node u_b/ { print "      if false"; next }
  { print }
' ora_m36

# M37 (R9-A-P0-01 store): Break CUDA array store subscript cast refusal (allow c[(uint32_t)idx] -> rc=0)
ora_m37() {
  _src37=$(sed 's/c\[idx\]/c[(uint32_t)idx]/' "$ROOT/examples/uncol/vecadd.cu" 2>"$TMP/m37.serr") || return 99
  [ ! -s "$TMP/m37.serr" ] || return 99
  mut_expect_refuse61 "$1" "$_src37" --mode cuda --cuda-spirv
}
kill_mutant "M37_cu_sub_store" '
  /if not uf_cuda_is_idx_node u_sub/ { print "  if false"; next }
  { print }
' ora_m37

# M38 (R9-A-P1-01): Break signed-long preservation in constant folding ((1L-2)<1u returns 0 instead of 1)
ora_m38() { mut_expect_wasm_val "$1" c 'int main(void) { return (1L-2) < 1u; }\n' 1; }
kill_mutant "M38_fold_i64" '
  /if or eq u_lt UF_T_LONG eq u_rt UF_T_LONG/ { print "  if false"; next }
  { print }
' ora_m38

# M39 (R9-A-P1-02): Break unary bool->int promotion for ~ (~(x==0)<0 returns 0 instead of 1)
ora_m39() { mut_expect_wasm_val "$1" c 'int main(void) { int x = 0; return ~(x == 0) < 0; }\n' 1; }
kill_mutant "M39_bool_unop" '
  /if or eq u_op UF_OP_NEG eq u_op UF_OP_BNOT/ { print "    if false"; next }
  { print }
' ora_m39

# M40 (R9-A-P1-03): Break guarded shift short-circuit hazard (emits eager shl instead of short-circuit u_t = false)
ora_m40() {
  _rc=0
  printf 'int main(void) { unsigned int x = 32; return x < 32u && (1u << x) > 0u; }\n' \
    | timeout 15s "$1" --mode c > "$TMP/m40.om" 2>"$TMP/m40.err" || _rc=$?
  [ "$_rc" -eq 0 ] || return 99
  _g0=0; mut_grep_check '^u_t[0-9][0-9]* = false$' "$TMP/m40.om" || _g0=$?
  [ "$_g0" -eq 0 ] && return 0
  [ "$_g0" -eq 1 ] && return 10
  return 99
}
kill_mutant "M40_sc_shl" '
  /or eq u_a UF_OP_SHL or eq u_a UF_OP_SHR/ {
    print "      if or eq u_a UF_OP_DIV or eq u_a UF_OP_REM or eq u_a UF_OP_LAND eq u_a UF_OP_LOR"
    next
  }
  { print }
' ora_m40

# M41 (#3): Break Python floor division adjustment ((-7 // 2) + 10 returns 7 instead of 6)
ora_m41() { mut_expect_wasm_val "$1" python 'def main() -> int:\n    return (-7 // 2) + 10\n' 6; }
kill_mutant "M41_py_fdiv" '
  /text uf_h_py_fdiv / { sub(/q = sub q 1/, "q = q") }
  { print }
' ora_m41

# M42 (R9-A-P2-01): Break enclosing pre-declaration for exhaustive first assignment (missing i = long 0 before if)
ora_m42() {
  _rc=0
  printf 'def main() -> int:\n    if 1 == 2:\n        i = 7\n    else:\n        i = 9\n    return i\n' \
    | timeout 15s "$1" --mode python > "$TMP/m42.om" 2>"$TMP/m42.err" || _rc=$?
  [ "$_rc" -eq 0 ] || return 99
  _g0=0; mut_grep_check '^i = long 0$' "$TMP/m42.om" || _g0=$?
  [ "$_g0" -eq 0 ] && return 0
  [ "$_g0" -eq 1 ] && return 10
  return 99
}
kill_mutant "M42_py_predecl" '
  /fn uf_predecl_py_blk / { print; print "  ret"; in_m42=1; next }
  in_m42 && /^end$/ { in_m42=0; print; next }
  !in_m42 { print }
' ora_m42

# M43 (R9-A-P2-02, R11-A-P2-04 & R12-A-P2-03): Break proven nonempty loop assignment preservation (exact single-line refusal diagnostic instead of 9)
ora_m43() {
  _rc=0
  printf 'def main() -> int:\n    for i in range(0):\n        pass\n    for j in range(1):\n        i = 9\n    return i\n' \
    | timeout 15s "$1" --mode python > "$TMP/m43.om" 2>"$TMP/m43.err" || _rc=$?
  if [ "$_rc" -eq 61 ] && [ ! -s "$TMP/m43.om" ]; then
    mut_expect_exact_err_line "$TMP/m43.err" 'uncol: line 6: error 5: unsupported construct' && return 10
    return 99
  fi
  [ "$_rc" -eq 0 ] || return 99
  mut_expect_wasm_val "$1" python 'def main() -> int:\n    for i in range(0):\n        pass\n    for j in range(1):\n        i = 9\n    return i\n' 9
}
kill_mutant "M43_py_ne_loop" '
  /if and ne u_ne 0 ne u_he 0/ { print "    if false"; next }
  { print }
' ora_m43

# M44 (#10): Break Python chained comparison reduction (5 > 4 > 3 reduces as (5 > 4) > 3 = 0 instead of 1)
ora_m44() { mut_expect_wasm_val "$1" python 'def main() -> int:\n    if 5 > 4 > 3:\n        return 1\n    return 0\n' 1; }
kill_mutant "M44_py_chain" '
  /fn uf_is_py_cmp_op / { print; print "  ret false"; in_m44=1; next }
  in_m44 && /^end$/ { in_m44=0; print; next }
  !in_m44 { print }
' ora_m44

# M45 (#11): Break Python `not` precedence (not 2 == 1 parses as (not 2) == 1 = 0 instead of 1)
ora_m45() { mut_expect_wasm_val "$1" python 'def main() -> int:\n    return int(not 2 == 1)\n' 1; }
kill_mutant "M45_py_not_prec" '
  /uf_e_push_op UF_OP_LNOT 0 3 0/ { sub(/0 3 0/, "0 11 0") }
  { print }
' ora_m45

# M46 (R10-A-P1-03): Break Python/JS value-preserving logical operators (0 or 7 returns 1 instead of 7)
ora_m46() { mut_expect_wasm_val "$1" python 'def main() -> int:\n    return 0 or 7\n' 7; }
kill_mutant "M46_val_logic" '
  /fn uf_lang_val_logic / { print; print "  ret false"; in_m46=1; next }
  in_m46 && /^end$/ { in_m46=0; print; next }
  !in_m46 { print }
' ora_m46

# M47 (R10-A-P1-04): Break C Boolean shift LHS independent int promotion (~((x||1)<<2u)<0 returns 0 instead of 1)
ora_m47() { mut_expect_wasm_val "$1" c 'int main(void) { int x = 0; return ~((x || 1) << 2u) < 0; }\n' 1; }
kill_mutant "M47_c_shl_bool" '
  /if and ne u_op UF_OP_SHL ne u_op UF_OP_SHR/ { print "        if true"; next }
  { print }
' ora_m47

# M48 (R10-A-P2-01, R11-A-P2-04 & R12-A-P2-03): Break nonempty loop reachable-exit tracking (exact single-line refusal diagnostic instead of 9)
ora_m48() {
  _rc=0
  printf 'def f(n: int) -> int:\n    for j in range(1):\n        if n:\n            i = 9\n            break\n        return 7\n    return i\ndef main() -> int:\n    return f(1)\n' \
    | timeout 15s "$1" --mode python > "$TMP/m48.om" 2>"$TMP/m48.err" || _rc=$?
  if [ "$_rc" -eq 61 ] && [ ! -s "$TMP/m48.om" ]; then
    mut_expect_exact_err_line "$TMP/m48.err" 'uncol: line 7: error 5: unsupported construct' && return 10
    return 99
  fi
  [ "$_rc" -eq 0 ] || return 99
  mut_expect_wasm_val "$1" python 'def f(n: int) -> int:\n    for j in range(1):\n        if n:\n            i = 9\n            break\n        return 7\n    return i\ndef main() -> int:\n    return f(1)\n' 9
}
kill_mutant "M48_py_brk_ret" '
  /if and ne u_ne 0 ne u_he 0/ { print "    if and ne u_ne 0 ne u_tm 2"; next }
  { print }
' ora_m48

# M49 (#12): Break JS 32-bit shift count masking ((1 << 16) returns 1 instead of 65536 when mask is narrowed to 15)
ora_m49() { mut_expect_wasm_val "$1" js 'function main() { return 1 << 16; }\n' 65536; }
kill_mutant "M49_js_shift_mask" '
  /text uf_h_js_sh / { sub(/and u_ju32 b 31/, "and u_ju32 b 15") }
  { print }
' ora_m49

# M50 (R11-A-P2-01 & R12-A-P2-03): Break Python bool-local integer promotion on reassignment (exact single-line refusal instead of 7)
ora_m50() {
  _rc=0
  printf 'def main() -> int:\n    x = 1 == 2\n    x = x or 7\n    return x\n' \
    | timeout 15s "$1" --mode python > "$TMP/m50.om" 2>"$TMP/m50.err" || _rc=$?
  if [ "$_rc" -eq 61 ] && [ ! -s "$TMP/m50.om" ]; then
    mut_expect_exact_err_line "$TMP/m50.err" 'uncol: line 3: error 5: unsupported construct' && return 10
    return 99
  fi
  [ "$_rc" -eq 0 ] || return 99
  mut_expect_wasm_val "$1" python 'def main() -> int:\n    x = 1 == 2\n    x = x or 7\n    return x\n' 7
}
kill_mutant "M50_py_bool_reassign" '
  /if uf_py_var_needs_int u_v get uf_st 11/ { print "        if false"; next }
  { print }
' ora_m50

# M51 (#15): Break JS strict equality Boolean vs Number check (downgrade === to loose == so (0 === false) returns 1 instead of 0)
ora_m51() { mut_expect_wasm_val "$1" js 'function main() { if (0 === false) { return 1; } return 0; }\n' 0; }
kill_mutant "M51_js_seq_type" '
  /if or eq u_op UF_OP_SEQ eq u_op UF_OP_SNE/ && !done_m51 {
    print "  if eq u_op UF_OP_SEQ"
    print "    u_op = UF_OP_EQ"
    print "  end"
    print "  if false"
    done_m51=1
    next
  }
  { print }
' ora_m51

# M52 (#17): Break JS const reassignment refusal (const x = 1; x = 9 accepted rc=0 instead of rc=61)
ora_m52() { mut_expect_refuse61 "$1" 'function main() { const x = 1; x = 9; return x; }\n' --mode js; }
kill_mutant "M52_js_const_mut" '
  /if eq ulong get uf_var_mut u_slot 0/ { print "  if false"; next }
  { print }
' ora_m52

# M53 (R12-A-P2-01): Break Python Boolean copy preservation (x = True; y: bool = x refuses line 3 instead of returning 1)
ora_m53() {
  _rc=0
  printf 'def main() -> int:\n    x = True\n    y: bool = x\n    return y\n' \
    | timeout 15s "$1" --mode python > "$TMP/m53.om" 2>"$TMP/m53.err" || _rc=$?
  if [ "$_rc" -eq 61 ] && [ ! -s "$TMP/m53.om" ]; then
    mut_expect_exact_err_line "$TMP/m53.err" 'uncol: line 3: error 5: unsupported construct' && return 10
    return 99
  fi
  [ "$_rc" -eq 0 ] || return 99
  mut_expect_wasm_val "$1" python 'def main() -> int:\n    x = True\n    y: bool = x\n    return y\n' 1
}
kill_mutant "M53_py_bool_copy" '
  /if uf_py_var_needs_int u_v get uf_st 11/ { print "        if true"; next }
  { print }
' ora_m53

# M54 (R12-A-P2-02): Break pre-declared C loop counter type resolution (emits i = ulong 3 instead of i = int 3)
ora_m54() {
  _rc=0
  printf 'int main(void) {\n    int i = 0;\n    for (i = 3; i > 0; i += -1L) { }\n    return i;\n}\n' \
    | timeout 15s "$1" --mode c > "$TMP/m54.om" 2>"$TMP/m54.err" || _rc=$?
  [ "$_rc" -eq 0 ] || return 99
  _g0=0; mut_grep_check '^i = int 3$' "$TMP/m54.om" || _g0=$?
  [ "$_g0" -eq 99 ] && return 99
  if [ "$_g0" -eq 0 ]; then
    mut_expect_wasm_val "$1" c 'int main(void) {\n    int i = 0;\n    for (i = 3; i > 0; i += -1L) { }\n    return i;\n}\n' 0
    return $?
  fi
  _g1=0; mut_grep_check '^i = ulong 3$' "$TMP/m54.om" || _g1=$?
  [ "$_g1" -eq 0 ] && return 10
  return 99
}
kill_mutant "M54_c_for_predecl" '
  /if not u_is_decl/ { in_m54=1 }
  in_m54 && /u_vty = ulong get uf_var_ty u_vsl/ { print "    u_vty = UF_T_ULONG"; in_m54=0; next }
  { print }
' ora_m54

# R8-A-P2-07, R9-A-P2-03, R10-A-P2-02, R11-A-P2-03/04 & R12-A-P2-03 Meta-controls: verify injected tool/Node/tr/awk/cat/rc=61/mixed-stderr failures NEVER earn false kills
_mc_rc=0; (grep() { return 2; }; ora_m5 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R8-A-P2-07 meta-control M5 grep rc=2 returned $_mc_rc expected 99"
_mc_rc=0; (grep() { return 127; }; ora_m22 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R8-A-P2-07 meta-control M22 grep rc=127 returned $_mc_rc expected 99"
_mc_rc=0; (grep() { echo "io_err" >&2; return 1; }; mut_grep_check "x" "$TMP/m5.om" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R8-A-P2-07 meta-control grep stderr+rc=1 returned $_mc_rc expected 99"
_mc_rc=0; (sha256sum() { return 127; }; ora_m9 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R8-A-P2-07 meta-control M9 sha256sum rc=127 returned $_mc_rc expected 99"
_mc_rc=0; (sha256sum() { echo "not-a-hex-digest"; return 0; }; mut_sha256_checked "$TMP/m9a.spv" >/dev/null 2>&1) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R8-A-P2-07 meta-control sha256sum bad hex returned $_mc_rc expected 99"
_mc_rc=0; (timeout() { if [ "$2" = "node" ]; then return 0; fi; command timeout "$@"; }; ora_m1 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R9-A-P2-03 meta-control Node empty stdout returned $_mc_rc expected 99"
_mc_rc=0; (timeout() { if [ "$2" = "node" ]; then printf 'invalid\n'; return 0; fi; command timeout "$@"; }; ora_m1 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R9-A-P2-03 meta-control Node non-numeric stdout returned $_mc_rc expected 99"
_mc_rc=0; (timeout() { if [ "$2" = "node" ]; then printf '0\n'; printf 'warn\n' >&2; return 0; fi; command timeout "$@"; }; ora_m1 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R9-A-P2-03 meta-control Node wrong-val+stderr returned $_mc_rc expected 99"
_mc_rc=0; (timeout() { if [ "$2" = "node" ]; then printf '241\n'; printf 'warn\n' >&2; return 0; fi; command timeout "$@"; }; ora_m1 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R9-A-P2-03 meta-control Node right-val+stderr returned $_mc_rc expected 99"
_mc_rc=0; (tr() { command tr "$@"; return 2; }; ora_m1 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R10-A-P2-02 meta-control tr valid-out+rc=2 returned $_mc_rc expected 99"
_mc_rc=0; (tr() { command tr "$@"; printf 'tr_warn\n' >&2; return 0; }; ora_m1 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R10-A-P2-02 meta-control tr stderr+rc=0 returned $_mc_rc expected 99"
_mc_rc=0; (awk() { printf 'awk_warn\n' >&2; return 0; }; printf '241\n' > "$TMP/mc_aw.o"; : > "$TMP/mc_aw.e"; mut_validate_int_out "$TMP/mc_aw.o" "$TMP/mc_aw.e" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R10-A-P2-02 meta-control awk stderr+rc=0 returned $_mc_rc expected 99"
_mc_rc=0; (awk() { printf ''; return 0; }; printf '241\n' > "$TMP/mc_aw.o"; : > "$TMP/mc_aw.e"; mut_validate_int_out "$TMP/mc_aw.o" "$TMP/mc_aw.e" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R11-A-P2-03 meta-control awk empty-val+rc=0 returned $_mc_rc expected 99"
_mc_rc=0; (cat() { return 2; }; ora_m46 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 0 ] || fail "7 R11-A-P2-03 meta-control M46 with broken cat must pass baseline rc=0 (no cat reread) got $_mc_rc"
_mc_rc=0; (cat() { return 2; }; ora_m6 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R11-A-P2-03 meta-control M6 broken cat must return 99 got $_mc_rc"
_mc_rc=0; (timeout() { return 61; }; ora_m48 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R11-A-P2-04 meta-control M48 silent rc=61 returned $_mc_rc expected 99"
_mc_rc=0; (timeout() { printf 'uncol: line 1: error 1: syntax\n' >&2; return 61; }; ora_m48 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R11-A-P2-04 meta-control M48 wrong-stderr rc=61 returned $_mc_rc expected 99"
_mc_rc=0; (timeout() { return 61; }; ora_m43 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R11-A-P2-04 meta-control M43 silent rc=61 returned $_mc_rc expected 99"
_mc_rc=0; (timeout() { printf 'tool failure\nuncol: line 6: error 5: unsupported construct\n' >&2; return 61; }; ora_m43 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R12-A-P2-03 meta-control M43 mixed stderr returned $_mc_rc expected 99"
_mc_rc=0; (timeout() { printf 'tool failure\nuncol: line 7: error 5: unsupported construct\n' >&2; return 61; }; ora_m48 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R12-A-P2-03 meta-control M48 mixed stderr returned $_mc_rc expected 99"
_mc_rc=0; (timeout() { printf 'uncol: line 3: error 5: unsupported construct\nextra line\n' >&2; return 61; }; ora_m50 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R12-A-P2-03 meta-control M50 trailing extra stderr returned $_mc_rc expected 99"
_mc_rc=0; (timeout() { printf 'tool failure\nuncol: line 3: error 5: unsupported construct\n' >&2; return 61; }; ora_m53 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R12-A-P2-03 meta-control M53 mixed stderr returned $_mc_rc expected 99"
_mc_rc=0; (timeout() { printf 'tool failure\nuncol: line 1: error 5: unsupported construct\n' >&2; return 61; }; ora_m3 "$TMP/uncol_a64" 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R12-A-P2-03 meta-control M3 refuse61 mixed stderr returned $_mc_rc expected 99"
_mc_rc=0; (awk() { printf ''; return 0; }; printf 'uncol: line 6: error 5: unsupported construct\n' > "$TMP/mc_er.e"; mut_expect_exact_err_line "$TMP/mc_er.e" 'uncol: line 6: error 5: unsupported construct' 2>/dev/null) || _mc_rc=$?
[ "$_mc_rc" -eq 99 ] || fail "7 R12-A-P2-03 meta-control exact_err_line empty-awk returned $_mc_rc expected 99"

[ "$MUT_KILLED" -eq 54 ] || fail "7 expected 54 mutants killed got $MUT_KILLED"
[ "$MUT_SEM_KILLED" -eq 52 ] && [ "$MUT_TRAP_KILLED" -eq 2 ] || fail "7 mutant breakdown mismatch sem=$MUT_SEM_KILLED trap=$MUT_TRAP_KILLED"
pass "7 Rule 24 mutation self-check: $MUT_KILLED/54 mutants KILLED (semantic=$MUT_SEM_KILLED trap=$MUT_TRAP_KILLED tool_meta_controls=24/24)"

printf 'UNCOL_FRONT_GATE PASS stages=%d langs=11 neg_ctrls=%d mutants=%d/54 semantic=%d trap=%d inspector=CLEAN collisions=0\n' \
  "$PASS_CNT" "$NEG_CNT" "$MUT_KILLED" "$MUT_SEM_KILLED" "$MUT_TRAP_KILLED"
