#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/uncol/test_omega_201.sh -- Independent TDD & differential verification harness
# for Omega 2.0.1 (GitHub issues #2 through #17 + v2.0.0 preservation checks).
# Pure POSIX /bin/sh.
#
# Usage:
#   sh seed/uncol/test_omega_201.sh [path/to/omc]
#
# Requires: gcc, python3, node, qemu-x86_64, timeout, stat, sha256sum.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
OMC="${1:-$ROOT/seed/out/omc}"
case "$OMC" in
  /*) ;;
  *) OMC="$PWD/$OMC" ;;
esac

[ -x "$OMC" ] || { echo "OMEGA_201 FAIL missing executable compiler: $OMC" >&2; exit 2; }
for tool in gcc python3 node qemu-x86_64 timeout stat sha256sum awk; do
  command -v "$tool" >/dev/null 2>&1 || { echo "OMEGA_201 FAIL missing tool: $tool" >&2; exit 2; }
done

TMP=$(mktemp -d "${TMPDIR:-/tmp}/omega-201-tdd.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM
cd "$ROOT"

export OMC_DIAGNOSTICS=1
RESULTS="$TMP/results.tsv"
: > "$RESULTS"
PASS_CNT=0
FAIL_CNT=0
CASE_SEQ=0

next_id() {
  CASE_SEQ=$((CASE_SEQ + 1))
  printf '%s' "$CASE_SEQ"
}

rec_pass() {
  _rp_issue="$1"
  _rp_desc="$2"
  PASS_CNT=$((PASS_CNT + 1))
  printf '%s\tPASS\t%s\n' "$_rp_issue" "$_rp_desc" >> "$RESULTS"
  printf 'PASS [%s] %s\n' "$_rp_issue" "$_rp_desc"
}

rec_fail() {
  _rf_issue="$1"
  _rf_desc="$2"
  _rf_reason="$3"
  FAIL_CNT=$((FAIL_CNT + 1))
  printf '%s\tFAIL\t%s: %s\n' "$_rf_issue" "$_rf_desc" "$_rf_reason" >> "$RESULTS"
  printf 'FAIL [%s] %s -- %s\n' "$_rf_issue" "$_rf_desc" "$_rf_reason" >&2
}

sha256_file() {
  sha256sum "$1" | awk '{print $1}'
}

file_mode() {
  stat -c '%a' "$1"
}

# Reference oracles (return exit code 0..255 via stdout)
ref_c() {
  src="$1"
  cid=$(next_id)
  gcc -std=c11 -O0 -w -x c "$src" -o "$TMP/refc_$cid" 2>"$TMP/refc_$cid.err" || {
    echo "REF_ERR"
    return 1
  }
  rc=0
  timeout --kill-after=5s 15s "$TMP/refc_$cid" >/dev/null 2>&1 || rc=$?
  printf '%s' "$rc"
}

ref_py() {
  src="$1"
  out=$(timeout --kill-after=5s 15s python3 -c '
import sys
ns = {}
with open(sys.argv[1], "r") as f:
    exec(f.read(), ns)
v = ns["main"]()
print(int(v) & 255)
' "$src" 2>/dev/null) || {
    echo "REF_ERR"
    return 1
  }
  printf '%s' "$out"
}

ref_js() {
  src="$1"
  out=$(timeout --kill-after=5s 15s node -e '
const fs = require("fs");
const code = fs.readFileSync(process.argv[1], "utf8");
const fn = new Function(code + "\nreturn main();");
const v = fn();
const n = Math.trunc(Number(v));
console.log(((n % 256) + 256) % 256);
' "$src" 2>/dev/null) || {
    echo "REF_ERR"
    return 1
  }
  printf '%s' "$out"
}

# Execute compiled native or WASM binary and print low-byte exit code (and raw value in $TMP/last_raw)
exec_target() {
  tgt="$1"
  bin="$2"
  fn_name="${3:-main}"
  : > "$TMP/last_raw"
  if [ "$tgt" = "a64linux" ]; then
    chmod 755 "$bin"
    rc=0
    timeout --kill-after=5s 20s "$bin" >/dev/null 2>"$TMP/run.err" || rc=$?
    printf '%s' "$rc" > "$TMP/last_raw"
    printf '%s' "$rc"
    return 0
  elif [ "$tgt" = "x86linux" ]; then
    chmod 755 "$bin"
    rc=0
    timeout --kill-after=5s 20s qemu-x86_64 "$bin" >/dev/null 2>"$TMP/run.err" || rc=$?
    printf '%s' "$rc" > "$TMP/last_raw"
    printf '%s' "$rc"
    return 0
  elif [ "$tgt" = "wasm" ]; then
    out=$(timeout --kill-after=5s 20s node -e '
const fs = require("fs");
const b = fs.readFileSync(process.argv[1]);
if (!WebAssembly.validate(b)) { console.error("WASM_INVALID"); process.exit(2); }
const inst = new WebAssembly.Instance(new WebAssembly.Module(b));
const fn = inst.exports[process.argv[2]];
if (typeof fn !== "function") { console.error("WASM_NO_EXPORT_" + process.argv[2]); process.exit(3); }
const v = fn();
let u8;
if (typeof v === "bigint") {
  u8 = Number(((v % 256n) + 256n) % 256n);
  console.log(u8 + " " + v.toString());
} else {
  const n = Math.trunc(Number(v));
  u8 = ((n % 256) + 256) % 256;
  console.log(u8 + " " + String(v));
}
' "$bin" "$fn_name" 2>"$TMP/run.err") || {
      echo "WASM_TRAP:$(tr '\n' ' ' < "$TMP/run.err" | cut -c1-120)"
      return 1
    }
    u8=$(printf '%s' "$out" | awk '{print $1}')
    raw=$(printf '%s' "$out" | awk '{print $2}')
    printf '%s' "$raw" > "$TMP/last_raw"
    printf '%s' "$u8"
    return 0
  else
    echo "BAD_TGT"
    return 1
  fi
}

# Check strict fail-closed rejection invariants on fresh & pre-existing --out
# Args: issue desc mode src targets need_line diag_regex [extra_args]
check_reject() {
  issue="$1"
  desc="$2"
  mode="$3"
  src="$4"
  targets="$5"
  need_line="$6"
  diag_regex="$7"

  for tgt in $targets; do
    cid=$(next_id)
    prev="$TMP/prev_${cid}"
    fresh="$TMP/fresh_${cid}"
    out_std="$TMP/rej_std_${cid}"
    err_f="$TMP/rej_err_${cid}"
    printf 'prior artifact' > "$prev"
    chmod 0640 "$prev"
    prev_sha=$(sha256_file "$prev")
    rm -f "$fresh"

    for kind in prev fresh; do
      if [ "$kind" = "prev" ]; then dest="$prev"; else dest="$fresh"; fi
      rc=0
      if [ "$tgt" = "sem-id" ]; then
        timeout --kill-after=5s 20s "$OMC" --mode "$mode" --sem-id --out "$dest" < "$src" > "$out_std" 2> "$err_f" || rc=$?
      elif [ "$tgt" = "emit-om2" ]; then
        timeout --kill-after=5s 20s "$OMC" --mode "$mode" --emit-om2 --out "$dest" < "$src" > "$out_std" 2> "$err_f" || rc=$?
      elif [ "$tgt" = "emit-ir" ]; then
        timeout --kill-after=5s 20s "$OMC" --mode "$mode" --emit-ir --out "$dest" < "$src" > "$out_std" 2> "$err_f" || rc=$?
      else
        timeout --kill-after=5s 20s "$OMC" --mode "$mode" --target "$tgt" --out "$dest" < "$src" > "$out_std" 2> "$err_f" || rc=$?
      fi

      err_txt=$(tr '\n' ' ' < "$err_f" | cut -c1-200)
      if [ "$rc" -eq 0 ]; then
        rec_fail "$issue" "$desc ($tgt,$kind)" "expected nonzero exit, got rc=0"
        continue
      fi
      if [ "$rc" -eq 124 ] || [ "$rc" -ge 128 ]; then
        rec_fail "$issue" "$desc ($tgt,$kind)" "crashed/timed out rc=$rc err=[$err_txt]"
        continue
      fi
      if [ -s "$out_std" ]; then
        rec_fail "$issue" "$desc ($tgt,$kind)" "non-empty stdout ($(wc -c < "$out_std") B) on failure"
        continue
      fi
      if [ ! -s "$err_f" ]; then
        rec_fail "$issue" "$desc ($tgt,$kind)" "empty stderr on failure (rc=$rc)"
        continue
      fi
      if [ "$need_line" = "1" ] && ! grep -Eq 'line [0-9]+|:[0-9]+' "$err_f"; then
        rec_fail "$issue" "$desc ($tgt,$kind)" "missing source line number in stderr=[$err_txt]"
        continue
      fi
      if [ -n "$diag_regex" ] && ! grep -Eiq "$diag_regex" "$err_f"; then
        rec_fail "$issue" "$desc ($tgt,$kind)" "stderr missing expected detail /$diag_regex/ got=[$err_txt]"
        continue
      fi
      if [ "$kind" = "prev" ]; then
        cur_sha=$(sha256_file "$prev")
        cur_mode=$(file_mode "$prev")
        if [ "$cur_sha" != "$prev_sha" ]; then
          rec_fail "$issue" "$desc ($tgt,prev)" "pre-existing --out modified/truncated ($(wc -c < "$prev") B vs 14 B)"
          continue
        fi
        if [ "$cur_mode" != "640" ]; then
          rec_fail "$issue" "$desc ($tgt,prev)" "pre-existing --out perms changed ($cur_mode vs 640)"
          continue
        fi
      else
        if [ -e "$fresh" ]; then
          rec_fail "$issue" "$desc ($tgt,fresh)" "fresh --out was created ($(wc -c < "$fresh") B) on failure"
          continue
        fi
      fi
      rec_pass "$issue" "$desc ($tgt,$kind rc=$rc)"
    done
  done
}

# Require exact reference parity across targets
# Args: issue desc mode src ref_kind targets [expected_override]
check_parity() {
  issue="$1"
  desc="$2"
  mode="$3"
  src="$4"
  ref_kind="$5"
  targets="$6"
  exp_ovr="${7:-}"

  if [ -n "$exp_ovr" ]; then
    exp="$exp_ovr"
  elif [ "$ref_kind" = "c" ]; then
    exp=$(ref_c "$src") || { rec_fail "$issue" "$desc" "gcc reference failed"; return 0; }
  elif [ "$ref_kind" = "py" ]; then
    exp=$(ref_py "$src") || { rec_fail "$issue" "$desc" "python3 reference failed"; return 0; }
  elif [ "$ref_kind" = "js" ]; then
    exp=$(ref_js "$src") || { rec_fail "$issue" "$desc" "node reference failed"; return 0; }
  else
    rec_fail "$issue" "$desc" "unknown ref_kind $ref_kind"
    return 0
  fi

  for tgt in $targets; do
    cid=$(next_id)
    out_bin="$TMP/bin_${cid}"
    out_std="$TMP/std_${cid}"
    err_f="$TMP/err_${cid}"
    rc=0
    timeout --kill-after=5s 20s "$OMC" --mode "$mode" --target "$tgt" --out "$out_bin" < "$src" > "$out_std" 2> "$err_f" || rc=$?
    if [ "$rc" -ne 0 ]; then
      err_txt=$(tr '\n' ' ' < "$err_f" | cut -c1-180)
      rec_fail "$issue" "$desc ($tgt)" "compile failed rc=$rc err=[$err_txt]"
      continue
    fi
    if [ -s "$out_std" ]; then
      rec_fail "$issue" "$desc ($tgt)" "unexpected stdout ($(wc -c < "$out_std") B) with --out"
      continue
    fi
    if [ ! -s "$out_bin" ]; then
      rec_fail "$issue" "$desc ($tgt)" "empty output artifact"
      continue
    fi
    got=$(exec_target "$tgt" "$out_bin" main) || {
      rec_fail "$issue" "$desc ($tgt)" "execution failed: $got"
      continue
    }
    if [ "$got" != "$exp" ]; then
      rec_fail "$issue" "$desc ($tgt)" "expected $exp got $got (raw=$(cat "$TMP/last_raw"))"
      continue
    fi
    rec_pass "$issue" "$desc ($tgt=$got)"
  done
}

# Require EITHER exact reference parity OR clean fail-closed compile-time rejection
# (NEVER wrong code, NEVER runtime trap, NEVER silent truncation of --out!)
check_parity_or_reject() {
  issue="$1"
  desc="$2"
  mode="$3"
  src="$4"
  ref_kind="$5"
  targets="$6"
  diag_regex="$7"
  exp_ovr="${8:-}"

  if [ -n "$exp_ovr" ]; then
    exp="$exp_ovr"
  elif [ "$ref_kind" = "c" ]; then
    exp=$(ref_c "$src") || { rec_fail "$issue" "$desc" "gcc reference failed"; return 0; }
  elif [ "$ref_kind" = "py" ]; then
    exp=$(ref_py "$src") || { rec_fail "$issue" "$desc" "python3 reference failed"; return 0; }
  elif [ "$ref_kind" = "js" ]; then
    exp=$(ref_js "$src") || { rec_fail "$issue" "$desc" "node reference failed"; return 0; }
  fi

  for tgt in $targets; do
    cid=$(next_id)
    prev="$TMP/por_prev_${cid}"
    fresh="$TMP/por_fresh_${cid}"
    out_std="$TMP/por_std_${cid}"
    err_f="$TMP/por_err_${cid}"
    printf 'prior artifact' > "$prev"
    chmod 0640 "$prev"
    prev_sha=$(sha256_file "$prev")
    rm -f "$fresh"

    rc=0
    timeout --kill-after=5s 20s "$OMC" --mode "$mode" --target "$tgt" --out "$fresh" < "$src" > "$out_std" 2> "$err_f" || rc=$?
    if [ "$rc" -eq 0 ]; then
      if [ -s "$out_std" ] || [ ! -s "$fresh" ]; then
        rec_fail "$issue" "$desc ($tgt)" "rc=0 but bad stdout/empty output"
        continue
      fi
      got=$(exec_target "$tgt" "$fresh" main) || {
        rec_fail "$issue" "$desc ($tgt)" "compiled rc=0 then trapped/failed: $got"
        continue
      }
      if [ "$got" != "$exp" ]; then
        rec_fail "$issue" "$desc ($tgt)" "SILENT MISCOMPILE expected $exp got $got"
        continue
      fi
      rec_pass "$issue" "$desc ($tgt=$got parity)"
    else
      # Compile rejected: verify ALL fail-closed invariants including prev preservation
      err_txt=$(tr '\n' ' ' < "$err_f" | cut -c1-180)
      if [ "$rc" -eq 124 ] || [ "$rc" -ge 128 ]; then
        rec_fail "$issue" "$desc ($tgt)" "crashed/timed out rc=$rc err=[$err_txt]"
        continue
      fi
      if [ -s "$out_std" ] || [ -e "$fresh" ]; then
        rec_fail "$issue" "$desc ($tgt)" "failed compile emitted stdout or created fresh --out"
        continue
      fi
      if ! grep -Eq 'line [0-9]+|:[0-9]+' "$err_f"; then
        rec_fail "$issue" "$desc ($tgt)" "rejection missing source line number: [$err_txt]"
        continue
      fi
      if [ -n "$diag_regex" ] && ! grep -Eiq "$diag_regex" "$err_f"; then
        rec_fail "$issue" "$desc ($tgt)" "rejection missing detail /$diag_regex/: [$err_txt]"
        continue
      fi
      # Also verify pre-existing --out is preserved
      rc2=0
      timeout --kill-after=5s 20s "$OMC" --mode "$mode" --target "$tgt" --out "$prev" < "$src" > "$out_std" 2> "$err_f" || rc2=$?
      if [ "$rc2" -eq 0 ] || [ "$(sha256_file "$prev")" != "$prev_sha" ] || [ "$(file_mode "$prev")" != "640" ]; then
        rec_fail "$issue" "$desc ($tgt)" "rejection corrupted pre-existing --out"
        continue
      fi
      rec_pass "$issue" "$desc ($tgt clean-reject rc=$rc)"
    fi
  done
}

# Helper for Rust library function tested via small OM-2 main harness
check_rust_fn() {
  issue="$1"
  desc="$2"
  rs_src="$3"
  om2_main="$4"
  exp="$5"
  targets="$6"

  cid=$(next_id)
  om_file="$TMP/rs_${cid}.om"
  err_f="$TMP/rs_${cid}.err"
  rc=0
  timeout --kill-after=5s 20s "$OMC" --mode rust --emit-om2 < "$rs_src" > "$om_file" 2> "$err_f" || rc=$?
  if [ "$rc" -ne 0 ]; then
    rec_fail "$issue" "$desc (emit-om2)" "failed rc=$rc err=[$(tr '\n' ' ' < "$err_f" | cut -c1-160)]"
    return 0
  fi
  printf '\n%s\n' "$om2_main" >> "$om_file"
  for tgt in $targets; do
    bid=$(next_id)
    out_bin="$TMP/rsbin_${bid}"
    rc=0
    timeout --kill-after=5s 20s "$OMC" --target "$tgt" --out "$out_bin" < "$om_file" > "$TMP/rsstd_${bid}" 2> "$err_f" || rc=$?
    if [ "$rc" -ne 0 ]; then
      rec_fail "$issue" "$desc ($tgt)" "compile harness failed rc=$rc err=[$(tr '\n' ' ' < "$err_f" | cut -c1-160)]"
      continue
    fi
    got=$(exec_target "$tgt" "$out_bin" main) || {
      rec_fail "$issue" "$desc ($tgt)" "exec failed: $got"
      continue
    }
    if [ "$got" != "$exp" ]; then
      rec_fail "$issue" "$desc ($tgt)" "expected $exp got $got"
      continue
    fi
    rec_pass "$issue" "$desc ($tgt=$got)"
  done
}

printf '=== Omega 2.0.1 TDD & Differential Verification Suite ===\n'
printf 'Compiler: %s\n' "$OMC"

# ===========================================================================
# ISSUE #2: C unsigned char / narrow integer conversion
# ===========================================================================
cat <<'EOF' > "$TMP/i2_repro.c"
int main(void){unsigned char a=250; a=a+10; return a==4;}
EOF
check_parity "#2" "exact repro unsigned char 250+10==4" c "$TMP/i2_repro.c" c "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i2_bounds.c"
int main(void){
  unsigned char a = 255; a = a + 1;
  unsigned char b = 0; b = b + 256;
  unsigned char c = 0; c = c - 1;
  unsigned char d = 250; unsigned char e = 10;
  int promoted = (d + e) == 260;
  return (a == 0) + (b == 0)*2 + (c == 255)*4 + promoted*8;
}
EOF
check_parity "#2" "unsigned char bounds 0/255/256 + int promotion 260" c "$TMP/i2_bounds.c" c "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i2_runtime.c"
unsigned char add_u8(unsigned char x, unsigned char y) {
  unsigned char z = x + y;
  return z;
}
int cast_u8(int x) {
  return (unsigned char)x;
}
int main(void) {
  int r1 = add_u8(250, 10) == 4;
  int r2 = add_u8(255, 1) == 0;
  int r3 = add_u8(100, 155) == 255;
  int r4 = cast_u8(260) == 4;
  int r5 = cast_u8(256) == 0;
  int r6 = cast_u8(-1) == 255;
  return r1 + r2*2 + r3*4 + r4*8 + r5*16 + r6*32;
}
EOF
check_parity "#2" "runtime unsigned char params + (unsigned char) casts" c "$TMP/i2_runtime.c" c "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i2_typedef.c"
#include <stdint.h>
typedef unsigned char u8;
u8 wrap_u8(int x) {
  u8 a = (u8)x;
  a = a + 10;
  return a;
}
int main(void) {
  uint8_t x = 250; x = x + 10;
  unsigned short s = 65530; s = s + 10;
  return (wrap_u8(250) == 4) + (x == 4)*2 + (s == 4)*4;
}
EOF
check_parity "#2" "typedef unsigned char + uint8_t + unsigned short wrap" c "$TMP/i2_typedef.c" c "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i2_adv.c"
unsigned char trunc_ret(int x) { return x; }
int main(void) {
  unsigned char a = 250; a += 10;
  unsigned char b = 255; b++;
  unsigned char u_neg = -1;
  signed char sc = 127;
  int sc_promo = (sc + 1) == 128;
  return (a == 4) + (b == 0)*2 + (u_neg == 255)*4 + sc_promo*8 + (trunc_ret(260) == 4)*16;
}
EOF
check_parity "#2" "unsigned char +=/++/neg-init/ret-trunc + signed char promotion" c "$TMP/i2_adv.c" c "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i2_bare_char.c"
int main(void){char a=65; return a==65;}
EOF
check_reject "#2" "unqualified ambiguous C char rejected cleanly" c "$TMP/i2_bare_char.c" "a64linux x86linux wasm" 1 "char|signedness|ambiguous|unsupported"

# ===========================================================================
# ISSUE #3: Python floor division // and floor modulo %
# ===========================================================================
cat <<'EOF' > "$TMP/i3_repro1.py"
def main() -> int:
    return (-7 // 2) + 10
EOF
check_parity "#3" "exact repro (-7 // 2) + 10" python "$TMP/i3_repro1.py" py "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i3_repro2.py"
def main() -> int:
    return (-7 % 3) + 10
EOF
check_parity "#3" "comment1 repro (-7 % 3) + 10" python "$TMP/i3_repro2.py" py "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i3_repro3.py"
def main() -> int:
    return (7 % -3) + 10
EOF
check_parity "#3" "comment1 repro (7 % -3) + 10" python "$TMP/i3_repro3.py" py "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i3_repro4.py"
def main() -> int:
    return (7 // -3) + 10
EOF
check_parity "#3" "comment1 repro (7 // -3) + 10" python "$TMP/i3_repro4.py" py "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i3_matrix.py"
def pmod(a: int, b: int) -> int:
    return a % b

def pdiv(a: int, b: int) -> int:
    return a // b

def chk(a: int, b: int, exp_q: int, exp_r: int) -> int:
    q = pdiv(a, b)
    r = pmod(a, b)
    if q != exp_q:
        return 0
    if r != exp_r:
        return 0
    if q * b + r != a:
        return 0
    return 1

def main() -> int:
    ok = 0
    ok += chk(7, 3, 2, 1)
    ok += chk(-7, 3, -3, 2)
    ok += chk(7, -3, -3, -2)
    ok += chk(-7, -3, 2, -1)
    ok += chk(6, 3, 2, 0)
    ok += chk(-6, 3, -2, 0)
    ok += chk(6, -3, -2, 0)
    ok += chk(-6, -3, 2, 0)
    ok += chk(0, 3, 0, 0)
    ok += chk(0, -3, 0, 0)
    ok += chk(-1000001, 3, -333334, 1)
    return ok
EOF
check_parity "#3" "runtime all-sign exact/non-exact // & % + identity (incl. unsigned-looking fn)" python "$TMP/i3_matrix.py" py "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i3_compound.py"
def main() -> int:
    x = -7
    x //= 2
    y = -7
    y %= 3
    return (x == -4) + (y == 2) * 2
EOF
check_parity "#3" "Python compound //= and %= with negative operands" python "$TMP/i3_compound.py" py "a64linux x86linux wasm"

# Python single '/' true division must match CPython (5) or fail closed (never silently 4!)
cat <<'EOF' > "$TMP/i3_truediv.py"
def main() -> int:
    return int((5 / 2) * 2)
EOF
check_parity_or_reject "#3" "Python single / true division (no silent integer trunc)" python "$TMP/i3_truediv.py" py "a64linux x86linux wasm" "div|float|f64|unsupported|/"

# Zero divisor must never exit 0
cat <<'EOF' > "$TMP/i3_div0.py"
def main() -> int:
    return 7 // 0
EOF
for tgt in a64linux x86linux wasm; do
  cid=$(next_id)
  rc=0
  timeout --kill-after=5s 20s "$OMC" --mode python --target "$tgt" --out "$TMP/z_$cid" < "$TMP/i3_div0.py" > "$TMP/zstd_$cid" 2> "$TMP/zerr_$cid" || rc=$?
  if [ "$rc" -ne 0 ]; then
    if [ ! -s "$TMP/zstd_$cid" ] && [ ! -e "$TMP/z_$cid" ]; then
      rec_pass "#3" "zero divisor 7 // 0 compile-rejected ($tgt rc=$rc)"
    else
      rec_fail "#3" "zero divisor 7 // 0 ($tgt)" "dirty stdout or file on compile error"
    fi
  else
    got=$(exec_target "$tgt" "$TMP/z_$cid" main) || got="TRAP"
    if [ "$got" = "0" ]; then
      rec_fail "#3" "zero divisor 7 // 0 ($tgt)" "silently exited 0"
    else
      rec_pass "#3" "zero divisor 7 // 0 trapped nonzero ($tgt=$got)"
    fi
  fi
done

# C truncation control must remain unchanged
cat <<'EOF' > "$TMP/i3_c_ctrl.c"
int cdiv(int a, int b) { return a / b; }
int crem(int a, int b) { return a % b; }
int main(void) {
  int ok = 0;
  ok += (cdiv(-7, 2) == -3);
  ok += (crem(-7, 3) == -1);
  ok += (cdiv(7, -3) == -2);
  ok += (crem(7, -3) == 1);
  return ok;
}
EOF
check_parity "#3" "C truncation / & % preserved unchanged" c "$TMP/i3_c_ctrl.c" c "a64linux x86linux wasm"

# ===========================================================================
# ISSUE #4: JavaScript Number division (IEEE-754 f64)
# ===========================================================================
cat <<'EOF' > "$TMP/i4_repro.js"
function main(){return (5/2)*2;}
EOF
check_parity "#4" "exact repro (5/2)*2 == 5" js "$TMP/i4_repro.js" js "a64linux x86linux"
check_parity_or_reject "#4" "exact repro (5/2)*2 on wasm" js "$TMP/i4_repro.js" js "wasm" "f64|float|number|wasm|unsupported"

cat <<'EOF' > "$TMP/i4_runtime.js"
function half_double(a, b) {
  return (a / b) * 2;
}
function divn(a, b) {
  return a / b;
}
function main() {
  let ok = 0;
  if (half_double(5, 2) === 5) { ok += 1; }
  if (divn(-5, 2) === -2.5) { ok += 2; }
  if (divn(5, -2) === -2.5) { ok += 4; }
  if (divn(-5, -2) === 2.5) { ok += 8; }
  if (divn(1, 4) === 0.25) { ok += 16; }
  return ok;
}
EOF
check_parity "#4" "JS runtime fractional & negative division" js "$TMP/i4_runtime.js" js "a64linux x86linux"
check_parity_or_reject "#4" "JS runtime fractional & negative division on wasm" js "$TMP/i4_runtime.js" js "wasm" "f64|float|number|wasm|unsupported"

cat <<'EOF' > "$TMP/i4_ieee.js"
function divn(a, b) { return a / b; }
function main() {
  let inf = divn(1, 0);
  let ninf = divn(-1, 0);
  let nan = divn(0, 0);
  let ok = 0;
  if (inf > 1000000) { ok += 1; }
  if (ninf < -1000000) { ok += 2; }
  if (nan !== nan) { ok += 4; }
  if (!(nan === nan)) { ok += 8; }
  return ok;
}
EOF
check_parity_or_reject "#4" "JS IEEE-754 Inf/-Inf/NaN zero divisors" js "$TMP/i4_ieee.js" js "a64linux x86linux wasm" "f64|float|nan|inf|div|wasm|unsupported"

cat <<'EOF' > "$TMP/i4_negzero.js"
function inv(x) { return 1 / x; }
function main() {
  let nz = -0.0;
  if (nz === 0 && inv(nz) < 0 && inv(0) > 0) {
    return 11;
  }
  return 22;
}
EOF
check_parity_or_reject "#4" "JS IEEE-754 signed zero -0.0" js "$TMP/i4_negzero.js" js "a64linux x86linux wasm" "f64|float|zero|wasm|unsupported"

cat <<'EOF' > "$TMP/i4_bigint.js"
function main() { return 10n + 1n; }
EOF
check_reject "#4" "JS BigInt literal rejected cleanly" js "$TMP/i4_bigint.js" "a64linux x86linux wasm sem-id" 1 "bigint|unsupported|literal|token|syntax|10n"

cat <<'EOF' > "$TMP/i4_adv.js"
function main() {
  let ok = 0;
  if ((-7 % 3) === -1 && (7 % -3) === 1 && (-7 % -3) === -1) { ok += 1; }
  if ((5.5 % 2) === 1.5) { ok += 2; }
  let n = 0 / 0;
  if (!n) { ok += 4; }
  let x = 5; x /= 2; x *= 2;
  if (x === 5) { ok += 8; }
  return ok;
}
EOF
check_parity "#4" "JS truncated/float %, NaN falsiness, compound /=" js "$TMP/i4_adv.js" js "a64linux x86linux wasm"

# ===========================================================================
# ISSUE #5: Python integer shifts (wide shifts, runtime counts, negative counts)
# ===========================================================================
cat <<'EOF' > "$TMP/i5_repro.py"
def main() -> int:
    return (1 << 65) >> 65
EOF
check_parity "#5" "exact repro (1 << 65) >> 65 == 1" python "$TMP/i5_repro.py" py "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i5_const_widths.py"
def main() -> int:
    ok = 0
    if (1 << 0) == 1:
        ok += 1
    if (1 << 31) == 2147483648:
        ok += 2
    if (1 << 32) == 4294967296:
        ok += 4
    if ((1 << 63) >> 63) == 1:
        ok += 8
    if ((1 << 64) >> 64) == 1:
        ok += 16
    if ((1 << 65) >> 65) == 1:
        ok += 32
    if ((1 << 128) >> 128) == 1:
        ok += 64
    if ((3 << 100) >> 99) == 6:
        ok += 128
    return ok
EOF
check_parity "#5" "Python wide const shifts 0/31/32/63/64/65/128" python "$TMP/i5_const_widths.py" py "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i5_runtime_shr.py"
def rsh(x: int, k: int) -> int:
    return x >> k

def main() -> int:
    ok = 0
    if rsh(100, 0) == 100:
        ok += 1
    if rsh(100, 1) == 50:
        ok += 2
    if rsh(100, 31) == 0:
        ok += 4
    if rsh(100, 64) == 0:
        ok += 8
    if rsh(100, 65) == 0:
        ok += 16
    if rsh(100, 128) == 0:
        ok += 32
    if rsh(-7, 1) == -4:
        ok += 64
    if rsh(-100, 65) == -1 and rsh(-100, 128) == -1:
        ok += 128
    return ok
EOF
check_parity "#5" "Python runtime >> counts 0/1/31/64/65/128 pos & neg (no trap 107)" python "$TMP/i5_runtime_shr.py" py "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i5_runtime_shl.py"
def lsh(x: int, k: int) -> int:
    return x << k

def main() -> int:
    ok = 0
    if lsh(1, 0) == 1:
        ok += 1
    if lsh(1, 31) == 2147483648:
        ok += 2
    if lsh(1, 32) == 4294967296:
        ok += 4
    if lsh(-1, 3) == -8:
        ok += 8
    return ok
EOF
check_parity_or_reject "#5" "Python runtime << safe counts (parity or clean reject, never trap)" python "$TMP/i5_runtime_shl.py" py "a64linux x86linux wasm" "shift|width|overflow|unbounded|unsupported"

cat <<'EOF' > "$TMP/i5_unbounded_shl.py"
def main() -> int:
    return (1 << 128) & 255
EOF
check_parity_or_reject "#5" "Python (1 << 128) & 255 (exact or clean reject, never trap 107)" python "$TMP/i5_unbounded_shl.py" py "a64linux x86linux wasm" "shift|width|overflow|64|unsupported"

cat <<'EOF' > "$TMP/i5_neg_const_wide.py"
def main() -> int:
    return ((-1 << 65) >> 65) + 10
EOF
check_parity "#5" "Python negative wide const shift ((-1 << 65) >> 65) + 10 == 9" python "$TMP/i5_neg_const_wide.py" py "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i5_neg_shl.py"
def main() -> int:
    return 1 << -1
EOF
check_reject "#5" "Python negative shift count 1 << -1 rejected" python "$TMP/i5_neg_shl.py" "a64linux x86linux wasm" 1 "shift|negative|count|unsupported|invalid"

cat <<'EOF' > "$TMP/i5_neg_shr.py"
def main() -> int:
    return 1 >> -1
EOF
check_reject "#5" "Python negative shift count 1 >> -1 rejected" python "$TMP/i5_neg_shr.py" "a64linux x86linux wasm" 1 "shift|negative|count|unsupported|invalid"

# ===========================================================================
# ISSUE #6: C signed remainder on x86linux (error 12 register pool) + twin float-imm leaf
# ===========================================================================
cat <<'EOF' > "$TMP/i6_repro.c"
int main(void){int x=-7;return x%3+10;}
EOF
check_parity "#6" "exact repro int x=-7; return x%3+10 (x86/a64/wasm)" c "$TMP/i6_repro.c" c "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i6_matrix.c"
#include <stdint.h>
int r32(int a, int b) { return a % b; }
int d32(int a, int b) { return a / b; }
int64_t r64(int64_t a, int64_t b) { return a % b; }
uint32_t ru32(uint32_t a, uint32_t b) { return a % b; }
int chk_const(int x, int y) {
  int ok = 0;
  if ((x % 3) == -1) { ok += 1; }
  if ((x % -3) == -1) { ok += 1; }
  if ((y % -3) == 1) { ok += 1; }
  if ((y % 3) == 1) { ok += 1; }
  if ((x / 3) == -2) { ok += 1; }
  if ((y / -3) == -2) { ok += 1; }
  return ok;
}
int chk_var(int x, int y) {
  int ok = 0;
  if (r32(-7, 3) == -1) { ok += 1; }
  if (r32(7, -3) == 1) { ok += 1; }
  if (r32(-7, -3) == -1) { ok += 1; }
  if (d32(-7, 3) == -2) { ok += 1; }
  if (r64(-1000000000007LL, 3LL) == -2LL) { ok += 1; }
  if (ru32(100u, 7u) == 2u) { ok += 1; }
  if ((((x % 3) + (y % -4)) + ((x + 1) % 3)) == 2) { ok += 1; }
  return ok;
}
int main(void) {
  return chk_const(-7, 7) + chk_var(-7, 7);
}
EOF
check_parity "#6" "signed/unsigned const/var/nested rem & div matrix" c "$TMP/i6_matrix.c" c "a64linux x86linux wasm"

# Direct OM-2 frameless leaf float-immediate test on x86linux (twin bug of xdivc slot 16)
cat <<'EOF' > "$TMP/i6_fimm.om"
om2
fn addhalf a f32 to f32
ret add f32 a 1.5f32
end
fn addhalf64 a f64 to f64
ret add f64 a 1.5f64
end
fn main to int
x = f32 addhalf 2.5f32
y = f64 addhalf64 2.5f64
if eq f32 x 4.0f32
if eq f64 y 4.0f64
ret 11
end
end
ret 22
end
EOF
for tgt in a64linux x86linux; do
  cid=$(next_id)
  rc=0
  timeout --kill-after=5s 20s "$OMC" --target "$tgt" --out "$TMP/fimm_$cid" < "$TMP/i6_fimm.om" > "$TMP/fimm_std_$cid" 2> "$TMP/fimm_err_$cid" || rc=$?
  if [ "$rc" -ne 0 ]; then
    rec_fail "#6" "OM-2 frameless leaf float imm ($tgt)" "compile rc=$rc err=[$(tr '\n' ' ' < "$TMP/fimm_err_$cid" | cut -c1-160)]"
  else
    got=$(exec_target "$tgt" "$TMP/fimm_$cid" main) || got="ERR"
    if [ "$got" = "11" ]; then
      rec_pass "#6" "OM-2 frameless leaf float imm ($tgt=11)"
    else
      rec_fail "#6" "OM-2 frameless leaf float imm ($tgt)" "expected 11 got $got"
    fi
  fi
done

# ===========================================================================
# ISSUE #7: Direct recursion, forward calls, mutual recursion in --sem-id & --target wasm
# ===========================================================================
cat <<'EOF' > "$TMP/i7_fib10.c"
#include <stdint.h>
uint64_t fib(uint64_t n) { if (n <= 1) { return n; } return fib(n - 1) + fib(n - 2); }
int main(void) { return (int)(fib(10) & 255); }
EOF
cat <<'EOF' > "$TMP/i7_fib11.c"
#include <stdint.h>
uint64_t fib(uint64_t n) { if (n <= 1) { return n; } return fib(n - 1) + fib(n - 2); }
int main(void) { return (int)(fib(11) & 255); }
EOF
check_parity "#7" "C recursive fib(10)=55" c "$TMP/i7_fib10.c" c "a64linux x86linux wasm"
check_parity "#7" "C recursive fib(11)=89" c "$TMP/i7_fib11.c" c "a64linux x86linux wasm"

# Verify --sem-id succeeds, is deterministic, and fib(10) != fib(11)
sem10a=$(timeout --kill-after=5s 20s "$OMC" --mode c --sem-id < "$TMP/i7_fib10.c" 2>"$TMP/s10a.err") || sem10a=""
sem10b=$(timeout --kill-after=5s 20s "$OMC" --mode c --sem-id < "$TMP/i7_fib10.c" 2>"$TMP/s10b.err") || sem10b=""
sem11=$(timeout --kill-after=5s 20s "$OMC" --mode c --sem-id < "$TMP/i7_fib11.c" 2>"$TMP/s11.err") || sem11=""
if [ -n "$sem10a" ] && [ "$sem10a" = "$sem10b" ] && [ -n "$sem11" ] && [ "$sem10a" != "$sem11" ]; then
  rec_pass "#7" "C recursive fib --sem-id deterministic & fib(10) != fib(11)"
else
  rec_fail "#7" "C recursive fib --sem-id" "sem10a=[$sem10a] sem11=[$sem11] err=[$(tr '\n' ' ' < "$TMP/s10a.err" | cut -c1-140)]"
fi

# Forward call (f calls g defined later)
cat <<'EOF' > "$TMP/i7_fwd.c"
int g(int x);
int f(int x) { return g(x) + 5; }
int g(int x) { return x * 3; }
int main(void) { return f(10); }
EOF
check_parity "#7" "C forward call f->g == 35" c "$TMP/i7_fwd.c" c "a64linux x86linux wasm"
if timeout --kill-after=5s 20s "$OMC" --mode c --sem-id < "$TMP/i7_fwd.c" > "$TMP/sfwd.out" 2>"$TMP/sfwd.err" && [ -s "$TMP/sfwd.out" ]; then
  rec_pass "#7" "C forward call --sem-id"
else
  rec_fail "#7" "C forward call --sem-id" "err=[$(tr '\n' ' ' < "$TMP/sfwd.err" | cut -c1-140)]"
fi

cat <<'EOF' > "$TMP/i7_fwd.py"
def f(x: int) -> int:
    return g(x) + 5
def g(x: int) -> int:
    return x * 3
def main() -> int:
    return f(10)
EOF
check_parity "#7" "Python forward call f->g == 35" python "$TMP/i7_fwd.py" py "a64linux x86linux wasm"

# Mutual recursion (even <-> odd)
cat <<'EOF' > "$TMP/i7_mutual.c"
int is_odd(int n);
int is_even(int n) { if (n == 0) { return 1; } return is_odd(n - 1); }
int is_odd(int n) { if (n == 0) { return 0; } return is_even(n - 1); }
int main(void) { return is_even(10) + is_even(11)*2 + is_odd(11)*4 + is_odd(10)*8; }
EOF
check_parity "#7" "C mutual recursion is_even<->is_odd" c "$TMP/i7_mutual.c" c "a64linux x86linux wasm"
if timeout --kill-after=5s 20s "$OMC" --mode c --sem-id < "$TMP/i7_mutual.c" > "$TMP/smut.out" 2>"$TMP/smut.err" && [ -s "$TMP/smut.out" ]; then
  rec_pass "#7" "C mutual recursion --sem-id"
else
  rec_fail "#7" "C mutual recursion --sem-id" "err=[$(tr '\n' ' ' < "$TMP/smut.err" | cut -c1-140)]"
fi

cat <<'EOF' > "$TMP/i7_mutual.py"
def is_even(n: int) -> int:
    if n == 0:
        return 1
    return is_odd(n - 1)
def is_odd(n: int) -> int:
    if n == 0:
        return 0
    return is_even(n - 1)
def main() -> int:
    return is_even(10) + is_even(11) * 2 + is_odd(11) * 4 + is_odd(10) * 8
EOF
check_parity "#7" "Python mutual recursion is_even<->is_odd" python "$TMP/i7_mutual.py" py "a64linux x86linux wasm"

# Genuinely undefined name MUST still fail closed across all paths!
cat <<'EOF' > "$TMP/i7_undef_call.c"
int main(void) { return banana(5); }
EOF
check_reject "#7" "undefined function call banana(5) rejected" c "$TMP/i7_undef_call.c" "a64linux x86linux wasm sem-id" 1 "unknown|undef|banana|error 3|unresolved"

cat <<'EOF' > "$TMP/i7_undef_var.c"
int main(void) { return banana; }
EOF
check_reject "#7" "undefined identifier banana rejected" c "$TMP/i7_undef_var.c" "a64linux x86linux wasm sem-id" 1 "unknown|undef|banana|error 3|unresolved"

# Acyclic GPU/ML targets must fail closed on recursive fib (never silently emit broken IR)
check_reject "#7" "recursive fib rejected on acyclic stablehlo/nki/spirv" c "$TMP/i7_fib10.c" "stablehlo nki spirv" 1 "rec|cyclic|acyclic|unsupported|stablehlo|nki|spirv"

# ===========================================================================
# ISSUE #9: Lexical block scoping (C, JS, Rust, Go, Zig)
# ===========================================================================
cat <<'EOF' > "$TMP/i9_c_repro.c"
int main(void){int x=1; if(1){int x=9;} return x;}
EOF
check_parity "#9" "C exact repro inner int x=9 preserves outer x=1" c "$TMP/i9_c_repro.c" c "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i9_c_deep.c"
int f(int x) {
  int acc = 0;
  if (1) {
    int x = 10;
    if (1) {
      int x = 20;
      acc += x;
    }
    acc += x;
  }
  acc += x;
  return acc;
}
int main(void) {
  int y = 5;
  if (1) { y = 7; }
  int sum = 0;
  for (int i = 0; i < 3; i++) {
    int y = 100 + i;
    sum += y;
  }
  return (f(3) == 33) + (y == 7)*2 + (sum == 303)*4;
}
EOF
check_parity "#9" "C nested blocks + param shadow + loop shadow + outer-assign control" c "$TMP/i9_c_deep.c" c "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i9_js_repro.js"
function main(){let x=1;if(true){let x=5;}return x;}
EOF
check_parity "#9" "JS exact repro inner let x=5 preserves outer x=1" js "$TMP/i9_js_repro.js" js "a64linux x86linux"
check_parity_or_reject "#9" "JS exact repro inner let x=5 on wasm" js "$TMP/i9_js_repro.js" js "wasm" "f64|float|wasm|unsupported"

cat <<'EOF' > "$TMP/i9_js_ctrl.js"
function main() {
  let x = 1;
  let y = 2;
  if (true) {
    let x = 50;
    y = 9;
    if (true) {
      let x = 60;
      if (x !== 60) { return 99; }
    }
    if (x !== 50) { return 98; }
  }
  return x * 10 + y;
}
EOF
check_parity "#9" "JS nested block shadow + outer-assign control == 19" js "$TMP/i9_js_ctrl.js" js "a64linux x86linux"

cat <<'EOF' > "$TMP/i9_rust_repro.rs"
pub fn f() -> i32 {let x:i32=1;if true {let x:i32=5;}return x;}
EOF
check_rust_fn "#9" "Rust comment1 repro inner let x=5 preserves outer x=1" "$TMP/i9_rust_repro.rs" "fn main to int
ret f
end" 1 "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i9_rust_ctrl.rs"
pub fn f() -> i32 {
  let mut x: i32 = 1;
  if true { x = 8; }
  return x;
}
EOF
check_rust_fn "#9" "Rust outer mut assign control == 8" "$TMP/i9_rust_ctrl.rs" "fn main to int
ret f
end" 8 "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i9_go.go"
package main
func main() int {
  x := 1
  if true {
    x := 9
    if x != 9 { return 99 }
  }
  return x
}
EOF
check_parity "#9" "Go block shadowing x:=9 preserves outer x=1" go "$TMP/i9_go.go" c "a64linux x86linux wasm" 1

cat <<'EOF' > "$TMP/i9_zig.zig"
pub fn main() i32 {
  var x: i32 = 1;
  if (true) {
    var x: i32 = 9;
    if (x != 9) { return 99; }
  }
  return x;
}
EOF
# Zig forbids hiding an active binding. Disjoint sibling scopes can reuse a name.
check_reject "#9" "Zig nested binding hides x" zig "$TMP/i9_zig.zig" "a64linux x86linux rv64 wasm emit-om2 emit-ir sem-id" 1 "shadow"
cat <<'EOF' > "$TMP/i9_zig_siblings.zig"
pub fn main() i32 {
  var total: i32 = 0;
  if (true) { const x: i32 = 9; total = total + x; }
  if (true) { const x: i32 = 1; total = total + x; }
  return total;
}
EOF
check_parity "#9" "Zig sibling scopes reuse x" zig "$TMP/i9_zig_siblings.zig" c "a64linux x86linux wasm" 10

cat <<'EOF' > "$TMP/i9_adv.c"
int main(void) {
  int x = 1;
  if (0) { int x = 2; } else { int x = 9; }
  int r = 0;
  if (1) { int s = 3; r += s; }
  if (1) { int s = 4; r += s; }
  int i = 50;
  for (int i = 0; i < 3; i++) { r += i; }
  return (x == 1) + (r == 10)*2 + (i == 50)*4;
}
EOF
check_parity "#9" "C else-shadow + sibling blocks + for-init shadow" c "$TMP/i9_adv.c" c "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i9_adv.js"
function main() {
  let r = 0;
  if (true) { const s = 3; r += s; }
  if (true) { const s = 4; r += s; }
  let i = 50;
  for (let i = 0; i < 3; i++) { r += i; }
  if (r === 10 && i === 50) { return 11; }
  return 22;
}
EOF
check_parity "#9" "JS sibling const blocks + for-let shadow" js "$TMP/i9_adv.js" js "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i9_py_fnscope.py"
def pick(n: int) -> int:
    if n > 0:
        x = 11
    else:
        x = 22
    return x

def main() -> int:
    return pick(1) + pick(0)
EOF
check_parity "#9" "Python function-scope preserved (if/else assign visible after block)" python "$TMP/i9_py_fnscope.py" py "a64linux x86linux wasm"

# ===========================================================================
# ISSUE #10: Python chained comparisons
# ===========================================================================
cat <<'EOF' > "$TMP/i10_repro1.py"
def main() -> int:
    if 5 > 4 > 3:
        return 11
    return 22
EOF
check_parity "#10" "exact repro 5 > 4 > 3 == 11" python "$TMP/i10_repro1.py" py "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i10_repro2.py"
def main() -> int:
    if 1 < 2 < 2:
        return 11
    return 22
EOF
check_parity "#10" "exact repro 1 < 2 < 2 == 22" python "$TMP/i10_repro2.py" py "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i10_matrix.py"
def chk(a: int, b: int, c: int, d: int) -> int:
    ok = 0
    if a < b <= c:
        ok += 1
    if a < b < c == d:
        ok += 2
    if d >= c > b >= a:
        ok += 4
    return ok

def main() -> int:
    r1 = chk(1, 2, 3, 3)
    r2 = chk(1, 2, 2, 2)
    r3 = chk(2, 2, 3, 3)
    return r1 + r2 * 8 + r3 * 64
EOF
check_parity "#10" "Python runtime mixed & 4-term chained comparisons" python "$TMP/i10_matrix.py" py "a64linux x86linux wasm"

# Short-circuit test: second comparison must NOT run when first is false
cat <<'EOF' > "$TMP/i10_sc.py"
def boom(x: int) -> int:
    return 1 // x
def main() -> int:
    if 0 > 1 > boom(0):
        return 11
    return 22
EOF
check_parity "#10" "Python chained comparison short-circuits 0 > 1 > boom(0)" python "$TMP/i10_sc.py" py "a64linux x86linux wasm"

# Single evaluation of middle expression check via emitted OM-2
cat <<'EOF' > "$TMP/i10_single_eval.py"
def mid(x: int) -> int:
    return x + 1
def main() -> int:
    if 1 < mid(2) < 5:
        return 11
    return 22
EOF
check_parity "#10" "Python chained comparison middle call 1 < mid(2) < 5" python "$TMP/i10_single_eval.py" py "a64linux x86linux wasm"
if timeout --kill-after=5s 20s "$OMC" --mode python --emit-om2 < "$TMP/i10_single_eval.py" > "$TMP/i10_se.om" 2>"$TMP/i10_se.err"; then
  mid_calls=$(awk '/^fn main/,/^end/' "$TMP/i10_se.om" | grep -o 'mid' | wc -l | tr -d ' ')
  if [ "$mid_calls" -eq 1 ]; then
    rec_pass "#10" "Python chained comparison evaluates middle call exactly once (calls=$mid_calls)"
  else
    rec_fail "#10" "Python chained comparison single-eval" "expected 1 call to mid in main, got $mid_calls"
  fi
else
  rec_fail "#10" "Python chained comparison single-eval (--emit-om2)" "failed"
fi

# C left-associative comparison control preserved
cat <<'EOF' > "$TMP/i10_c_ctrl.c"
int main(void) {
  int a = (5 > 4 > 3);
  int b = (5 > 4 > 0);
  return (a == 0) + (b == 1)*2;
}
EOF
check_parity "#10" "C left-associative 5 > 4 > 3 preserved" c "$TMP/i10_c_ctrl.c" c "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i10_adv.py"
def main() -> int:
    ok = 0
    if 1 != 2 != 1:
        ok += 1
    if 3 == 3 == 3:
        ok += 2
    x = 1
    s = 0
    while 0 < x < 5:
        s += x
        x += 1
    if s == 10:
        ok += 4
    return ok
EOF
check_parity "#10" "Python chained !=, ==, and while 0 < x < 5" python "$TMP/i10_adv.py" py "a64linux x86linux wasm"

# ===========================================================================
# ISSUE #11: Python `not` precedence
# ===========================================================================
cat <<'EOF' > "$TMP/i11_repro1.py"
def main() -> int:
    if not 2 == 1:
        return 11
    return 22
EOF
check_parity "#11" "exact repro if not 2 == 1 -> 11" python "$TMP/i11_repro1.py" py "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i11_repro2.py"
def main() -> int:
    return int(not 2 == 1)
EOF
check_parity "#11" "exact repro int(not 2 == 1) -> 1" python "$TMP/i11_repro2.py" py "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i11_matrix.py"
def f(a: int, b: int) -> int:
    ok = 0
    if not a == b:
        ok += 1
    if not a < b:
        ok += 2
    if not a == b and a > 0:
        ok += 4
    if not (a == b and b == 1):
        ok += 8
    if not a == b or b == 2:
        ok += 16
    if not not a == b:
        ok += 32
    return ok

def main() -> int:
    return (f(2, 1) + f(2, 2)) & 255
EOF
check_parity "#11" "Python runtime not/cmp/and/or/double-not precedence" python "$TMP/i11_matrix.py" py "a64linux x86linux wasm"

# C and JS `!` high unary precedence preserved
cat <<'EOF' > "$TMP/i11_c_ctrl.c"
int f(int a) { return (!a == 1); }
int main(void) { return (f(2) == 0) + (f(0) == 1)*2; }
EOF
check_parity "#11" "C unary ! high precedence preserved" c "$TMP/i11_c_ctrl.c" c "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i11_js_ctrl.js"
function f(a) { return (!a == 1); }
function main() {
  if (f(2) === false && f(0) === true) { return 11; }
  return 22;
}
EOF
check_parity "#11" "JS unary ! high precedence preserved" js "$TMP/i11_js_ctrl.js" js "a64linux x86linux"

cat <<'EOF' > "$TMP/i11_adv.py"
def main() -> int:
    if not 1 < 2 < 2:
        return 11
    return 22
EOF
check_parity "#11" "Python not + chained comparison (not 1 < 2 < 2 -> 11)" python "$TMP/i11_adv.py" py "a64linux x86linux wasm"

# ===========================================================================
# ISSUE #12: JS 32-bit shift & bitwise coercion
# ===========================================================================
cat <<'EOF' > "$TMP/i12_repro1.js"
function main(){return (1<<32);}
EOF
check_parity "#12" "exact repro (1<<32) == 1" js "$TMP/i12_repro1.js" js "a64linux x86linux"
check_parity_or_reject "#12" "exact repro (1<<32) on wasm" js "$TMP/i12_repro1.js" js "wasm" "f64|float|wasm|unsupported"

cat <<'EOF' > "$TMP/i12_repro2.js"
function main(){return 32>>33;}
EOF
check_parity "#12" "exact repro 32>>33 == 16" js "$TMP/i12_repro2.js" js "a64linux x86linux"

cat <<'EOF' > "$TMP/i12_repro3.js"
function main(){return (-1>>>31);}
EOF
check_parity "#12" "exact repro (-1>>>31) == 1" js "$TMP/i12_repro3.js" js "a64linux x86linux"

cat <<'EOF' > "$TMP/i12_repro4.js"
function main(){return (4294967296>>1)===0;}
EOF
check_parity "#12" "exact repro (4294967296>>1)===0" js "$TMP/i12_repro4.js" js "a64linux x86linux"

cat <<'EOF' > "$TMP/i12_repro5.js"
function main(){if((4294967296|0)===0){return 11;}return 22;}
EOF
check_parity "#12" "comment1 repro (4294967296|0)===0 -> 11" js "$TMP/i12_repro5.js" js "a64linux x86linux"

cat <<'EOF' > "$TMP/i12_matrix.js"
function js_shl(a, b) { return a << b; }
function js_shr(a, b) { return a >> b; }
function js_ushr(a, b) { return a >>> b; }
function js_bor(a, b) { return a | b; }
function js_band(a, b) { return a & b; }
function js_bxor(a, b) { return a ^ b; }
function js_bnot(a) { return ~a; }
function main() {
  let ok = 0;
  if (js_shl(1, 0) === 1 && js_shl(1, 31) === -2147483648 && js_shl(1, 32) === 1 && js_shl(1, 33) === 2) { ok += 1; }
  if (js_shl(1, -1) === -2147483648 && js_shl(4294967297, 1) === 2) { ok += 2; }
  if (js_shr(-1, 1) === -1 && js_shr(32, 33) === 16 && js_shr(4294967296, 1) === 0 && js_shr(-16, -31) === -8) { ok += 4; }
  if (js_ushr(-1, 0) === 4294967295 && js_ushr(-1, 1) === 2147483647 && js_ushr(-1, 31) === 1 && js_ushr(-1, 32) === 4294967295) { ok += 8; }
  if (js_bor(4294967296, 0) === 0 && js_bor(2147483648, 0) === -2147483648) { ok += 16; }
  if (js_band(4294967297, 3) === 1 && js_bxor(4294967296, 5) === 5 && js_bnot(4294967296) === -1) { ok += 32; }
  return ok;
}
EOF
check_parity "#12" "JS runtime 32-bit << >> >>> | & ^ ~ full-width matrix" js "$TMP/i12_matrix.js" js "a64linux x86linux"
check_parity_or_reject "#12" "JS runtime 32-bit bitwise/shift matrix on wasm" js "$TMP/i12_matrix.js" js "wasm" "f64|float|wasm|unsupported"

cat <<'EOF' > "$TMP/i12_float_toint32.js"
function main() {
  let n = 0 / 0;
  let inf = 1 / 0;
  if ((3.9 | 0) === 3 && (-3.9 | 0) === -3 && (1.7 << 1) === 2 && (n | 0) === 0 && (inf | 0) === 0 && ((-inf) | 0) === 0) {
    return 11;
  }
  return 22;
}
EOF
check_parity "#12" "JS ToInt32 on fractional/NaN/Inf/-Inf operands" js "$TMP/i12_float_toint32.js" js "a64linux x86linux wasm"

# ===========================================================================
# ISSUE #13: C while loop > 1,000,000 iterations (implicit bound cap)
# ===========================================================================
for niter in 999999 1000000 1000001 1000002; do
  cat <<EOF > "$TMP/i13_${niter}.c"
int main(void){int a=0;while(a<${niter}){a+=1;}return a==${niter};}
EOF
  check_parity "#13" "C while loop N=$niter" c "$TMP/i13_${niter}.c" c "a64linux x86linux"
  check_parity_or_reject "#13" "C while loop N=$niter on wasm" c "$TMP/i13_${niter}.c" c "wasm" "bound|limit|loop|1000000|wasm"
done

cat <<'EOF' > "$TMP/i13_runtime.c"
int count(int n) {
  int a = 0;
  while (a < n) { a += 1; }
  return a;
}
int main(void) {
  return count(1000001) == 1000001;
}
EOF
check_parity "#13" "C runtime-parameterized while loop 1000001" c "$TMP/i13_runtime.c" c "a64linux x86linux"
check_parity_or_reject "#13" "C runtime-parameterized while loop 1000001 on wasm" c "$TMP/i13_runtime.c" c "wasm" "bound|limit|loop|1000000|wasm"

cat <<'EOF' > "$TMP/i13_py.py"
def main() -> int:
    a = 0
    while a < 1000001:
        a += 1
    return int(a == 1000001)
EOF
check_parity "#13" "Python while loop 1000001" python "$TMP/i13_py.py" py "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i13_c_for.c"
int main(void){int a=0;for(int i=0;i<1000001;i++){a+=1;}return a==1000001;}
EOF
check_parity "#13" "C for loop 1000001" c "$TMP/i13_c_for.c" c "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i13_js.js"
function main(){let a=0;while(a<1000001){a+=1;}if(a===1000001){return 1;}return 0;}
EOF
check_parity "#13" "JS while loop 1000001" js "$TMP/i13_js.js" js "a64linux x86linux wasm"

# ===========================================================================
# ISSUE #14: Failed compilation preserves existing --out & creates no fresh file
# ===========================================================================
cat <<'EOF' > "$TMP/i14_syntax.c"
int main(void){return @@@;}
EOF
cat <<'EOF' > "$TMP/i14_undef.c"
int main(void){return banana;}
EOF
cat <<'EOF' > "$TMP/i14_valid.c"
int main(void){return 42;}
EOF

check_reject "#14" "early syntax error preserves --out" c "$TMP/i14_syntax.c" "a64linux x86linux wasm emit-om2 emit-ir sem-id" 1 "error|syntax|unexpected|token|@"
check_reject "#14" "unresolved id preserves --out" c "$TMP/i14_undef.c" "a64linux x86linux rv64 wasm emit-om2 emit-ir sem-id" 1 "unknown|undef|banana|error 3|unresolved"

# Require source errors before exposing translated code, IDs or executables.
printf 'int f(int x) { return x }\nint main(void) { return f(1); }\n' > "$TMP/missing_semi.c"
check_reject "#14" "C return needs semicolon" c "$TMP/missing_semi.c" "a64linux x86linux rv64 wasm emit-om2 emit-ir sem-id" 1 "semicolon"
printf 'int main(void){ int x = 1 x++; return x; }\n' > "$TMP/decl_semi.c"
check_reject "#14" "C declaration needs semicolon" c "$TMP/decl_semi.c" "emit-om2" 1 "semicolon"
printf 'int main(void){ int x=0; while(x<2){ x++; break } return x; }\n' > "$TMP/break_semi.c"
check_reject "#14" "C break needs semicolon" c "$TMP/break_semi.c" "emit-om2" 1 "semicolon"
printf 'int main(void){ int x=0; x += 1 return x; }\n' > "$TMP/assign_semi.c"
check_reject "#14" "C assignment needs semicolon" c "$TMP/assign_semi.c" "emit-om2" 1 "semicolon"
printf 'int main(void){int x=-7\n; return\n x%%3+10\n;}\n' > "$TMP/split_semi.c"
check_parity "#14" "C newline before terminator and negative remainder" c "$TMP/split_semi.c" c "a64linux x86linux wasm"
printf 'int main(void){return (1<2)+3;}\n' > "$TMP/c_bool.c"
check_parity "#14" "C comparison promotes to int" c "$TMP/c_bool.c" c "a64linux x86linux wasm"
printf 'func f(x uint64) uint64 { return x + true }\nfunc main() int { return int(f(1)) }\n' > "$TMP/bool.go"
check_reject "#14" "Go arithmetic rejects bool" go "$TMP/bool.go" "a64linux emit-om2 sem-id" 1 "bool"
printf 'fn main() -> i32 { return true + 1; }\n' > "$TMP/bool.rs"
check_reject "#14" "Rust arithmetic rejects bool" rust "$TMP/bool.rs" "a64linux emit-om2 sem-id" 1 "bool"
printf 'pub fn main() i32 { return 1 + false; }\n' > "$TMP/bool.zig"
check_reject "#14" "Zig arithmetic rejects bool" zig "$TMP/bool.zig" "a64linux emit-om2 sem-id" 1 "bool"
printf 'fn main() -> i32 { if (true ^ false) == true { return 7; } return 8; }\n' > "$TMP/bool_good.rs"
check_parity "#14" "Rust boolean XOR and equality" rust "$TMP/bool_good.rs" c "a64linux x86linux wasm" 7
printf 'func main() int { if (1+2) == 3 { return 7 }; return 8 }\n' > "$TMP/grouped.go"
check_parity "#14" "Go grouped left operand in condition" go "$TMP/grouped.go" c "a64linux x86linux wasm" 7

# Invalid target preserves --out
for dest_kind in prev fresh; do
  cid=$(next_id)
  if [ "$dest_kind" = "prev" ]; then
    dest="$TMP/i14_bt_prev_$cid"
    printf 'prior artifact' > "$dest"
    chmod 0640 "$dest"
    psha=$(sha256_file "$dest")
  else
    dest="$TMP/i14_bt_fresh_$cid"
    rm -f "$dest"
  fi
  rc=0
  timeout --kill-after=5s 20s "$OMC" --mode c --target bogus_tgt_xyz --out "$dest" < "$TMP/i14_valid.c" > "$TMP/bt_std_$cid" 2> "$TMP/bt_err_$cid" || rc=$?
  if [ "$rc" -eq 0 ] || [ -s "$TMP/bt_std_$cid" ] || [ ! -s "$TMP/bt_err_$cid" ]; then
    rec_fail "#14" "invalid --target ($dest_kind)" "rc=$rc stdout=$(wc -c < "$TMP/bt_std_$cid")"
  elif [ "$dest_kind" = "prev" ] && { [ "$(sha256_file "$dest")" != "$psha" ] || [ "$(file_mode "$dest")" != "640" ]; }; then
    rec_fail "#14" "invalid --target (prev)" "corrupted pre-existing --out"
  elif [ "$dest_kind" = "fresh" ] && [ -e "$dest" ]; then
    rec_fail "#14" "invalid --target (fresh)" "created fresh --out"
  else
    rec_pass "#14" "invalid --target preserves --out ($dest_kind rc=$rc)"
  fi
done

# Write-error propagation: --out in nonexistent directory must fail nonzero
rc=0
timeout --kill-after=5s 20s "$OMC" --mode c --target x86linux --out "$TMP/no_such_dir_xyz/out.bin" < "$TMP/i14_valid.c" > "$TMP/we_std" 2> "$TMP/we_err" || rc=$?
if [ "$rc" -ne 0 ] && [ "$rc" -lt 128 ] && [ ! -s "$TMP/we_std" ]; then
  rec_pass "#14" "write error to missing parent dir exits nonzero (rc=$rc)"
else
  rec_fail "#14" "write error propagation" "expected nonzero rc<128, got rc=$rc"
fi

# Success replaces pre-existing normal --out across all CLI emission paths
for tgt in a64linux x86linux wasm emit-om2 sem-id; do
  cid=$(next_id)
  dest="$TMP/i14_ok_$cid"
  printf 'prior artifact' > "$dest"
  rc=0
  if [ "$tgt" = "emit-om2" ]; then
    timeout --kill-after=5s 20s "$OMC" --mode c --emit-om2 --out "$dest" < "$TMP/i14_valid.c" > "$TMP/ok_std_$cid" 2> "$TMP/ok_err_$cid" || rc=$?
  elif [ "$tgt" = "sem-id" ]; then
    timeout --kill-after=5s 20s "$OMC" --mode c --sem-id --out "$dest" < "$TMP/i14_valid.c" > "$TMP/ok_std_$cid" 2> "$TMP/ok_err_$cid" || rc=$?
  else
    timeout --kill-after=5s 20s "$OMC" --mode c --target "$tgt" --out "$dest" < "$TMP/i14_valid.c" > "$TMP/ok_std_$cid" 2> "$TMP/ok_err_$cid" || rc=$?
  fi
  if [ "$rc" -ne 0 ] || [ -s "$TMP/ok_std_$cid" ] || [ ! -s "$dest" ]; then
    rec_fail "#14" "success replaces existing --out ($tgt)" "rc=$rc err=[$(tr '\n' ' ' < "$TMP/ok_err_$cid" | cut -c1-140)]"
    continue
  fi
  if [ "$tgt" = "a64linux" ] || [ "$tgt" = "x86linux" ] || [ "$tgt" = "wasm" ]; then
    got=$(exec_target "$tgt" "$dest" main) || got="ERR"
    if [ "$got" = "42" ]; then
      rec_pass "#14" "success replaces existing --out ($tgt=42)"
    else
      rec_fail "#14" "success replaces existing --out ($tgt)" "expected 42 got $got"
    fi
  else
    if [ "$(cat "$dest")" != "prior artifact" ]; then
      rec_pass "#14" "success replaces existing --out ($tgt)"
    else
      rec_fail "#14" "success replaces existing --out ($tgt)" "file still holds prior artifact"
    fi
  fi
done

# Verify zero leftover staging temp files after both failure and success
mkdir -p "$TMP/i14_clean_dir"
printf 'prior artifact' > "$TMP/i14_clean_dir/out.bin"
"$OMC" --mode c --target x86linux --out "$TMP/i14_clean_dir/out.bin" < "$TMP/i14_undef.c" >/dev/null 2>&1 || true
"$OMC" --mode c --target x86linux --out "$TMP/i14_clean_dir/out.bin" < "$TMP/i14_valid.c" >/dev/null 2>&1 || true
leftover=$(ls -A "$TMP/i14_clean_dir" | grep -v '^out\.bin$' | wc -l | tr -d ' ')
if [ "$leftover" -eq 0 ]; then
  rec_pass "#14" "zero leftover staging temp files after failure & success"
else
  rec_fail "#14" "leftover staging temp files" "found $leftover extra files in clean dir"
fi

# ===========================================================================
# ISSUE #15: JS strict equality === / !== (Boolean vs Number)
# ===========================================================================
cat <<'EOF' > "$TMP/i15_r1.js"
function main(){if(0===false){return 11;}return 22;}
EOF
check_parity "#15" "exact repro 0===false -> 22" js "$TMP/i15_r1.js" js "a64linux x86linux"
check_parity_or_reject "#15" "exact repro 0===false on wasm" js "$TMP/i15_r1.js" js "wasm" "f64|float|wasm|unsupported"

cat <<'EOF' > "$TMP/i15_r2.js"
function main(){if(1!==true){return 11;}return 22;}
EOF
check_parity "#15" "exact repro 1!==true -> 11" js "$TMP/i15_r2.js" js "a64linux x86linux"

cat <<'EOF' > "$TMP/i15_r3.js"
function main(){if((2<3)===1){return 11;}return 22;}
EOF
check_parity "#15" "exact repro (2<3)===1 -> 22" js "$TMP/i15_r3.js" js "a64linux x86linux"

cat <<'EOF' > "$TMP/i15_loose.js"
function main(){if(0==false){return 11;}return 22;}
EOF
check_parity "#15" "loose equality control 0==false -> 11" js "$TMP/i15_loose.js" js "a64linux x86linux"

cat <<'EOF' > "$TMP/i15_matrix.js"
function chk(a, b) {
  let ok = 0;
  let cmp = (a < b);
  if (cmp === true) { ok += 1; }
  if (cmp !== 1) { ok += 2; }
  if (cmp == 1) { ok += 4; }
  if (true === true && false === false && true !== false) { ok += 8; }
  if (!(1 != true) && (0 != true)) { ok += 16; }
  return ok;
}
function main() { return chk(2, 3); }
EOF
check_parity "#15" "JS runtime boolean var strict & loose ===/!==/==/!=" js "$TMP/i15_matrix.js" js "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i15_neg0.js"
function main() {
  let z = 0; let nz = -0.0;
  if (z === nz && !(z !== nz) && (1 === 1.0)) { return 11; }
  return 22;
}
EOF
check_parity "#15" "JS 0 === -0.0 and 1 === 1.0 strict equality" js "$TMP/i15_neg0.js" js "a64linux x86linux wasm"

# ===========================================================================
# ISSUE #16: JS Number addition above 2^53 (IEEE-754 binary64 rounding)
# ===========================================================================
cat <<'EOF' > "$TMP/i16_repro.js"
function main(){if(9007199254740992+1===9007199254740992){return 11;}return 22;}
EOF
check_parity "#16" "exact repro 2^53 + 1 === 2^53 -> 11" js "$TMP/i16_repro.js" js "a64linux x86linux"
check_parity_or_reject "#16" "exact repro 2^53 + 1 === 2^53 on wasm" js "$TMP/i16_repro.js" js "wasm" "f64|float|wasm|unsupported"

cat <<'EOF' > "$TMP/i16_runtime.js"
function js_add(a, b) { return a + b; }
function main() {
  let p = 9007199254740992;
  let ok = 0;
  if (js_add(p, 1) === p) { ok += 1; }
  if (js_add(p, 2) === 9007199254740994) { ok += 2; }
  if (js_add(p, 3) === 9007199254740996) { ok += 4; }
  if (js_add(p, 1) !== 9007199254740993) { ok += 8; }
  if ((p - 1) === 9007199254740991) { ok += 16; }
  return ok;
}
EOF
check_parity "#16" "JS runtime binary64 round-to-even at 2^53" js "$TMP/i16_runtime.js" js "a64linux x86linux"
check_parity_or_reject "#16" "JS runtime binary64 round-to-even on wasm" js "$TMP/i16_runtime.js" js "wasm" "f64|float|wasm|unsupported"

# ===========================================================================
# ISSUE #17: JS const reassign, duplicate let/const, Rust immutable reassign (BLOCKER)
# ===========================================================================
cat <<'EOF' > "$TMP/i17_js_const.js"
function main(){const x=1;x=9;return x;}
EOF
check_reject "#17" "JS const reassign rejected (no sem-id/binary)" js "$TMP/i17_js_const.js" "sem-id emit-om2 a64linux x86linux wasm" 1 "const|immut|reassig|assign|read-only"

cat <<'EOF' > "$TMP/i17_js_const_cond.js"
function f(c){const x=1;if(c){x=2;}return x;}
function main(){return f(0);}
EOF
check_reject "#17" "JS conditional const reassign rejected" js "$TMP/i17_js_const_cond.js" "sem-id a64linux x86linux" 1 "const|immut|reassig|assign"

cat <<'EOF' > "$TMP/i17_js_const_comp.js"
function main(){const x=1;x+=1;return x;}
EOF
check_reject "#17" "JS compound const reassign (+=) rejected" js "$TMP/i17_js_const_comp.js" "sem-id a64linux x86linux" 1 "const|immut|reassig|assign"

cat <<'EOF' > "$TMP/i17_js_duplet.js"
function main(){let x=1;let x=9;return x;}
EOF
check_reject "#17" "JS duplicate let rejected (no sem-id/binary)" js "$TMP/i17_js_duplet.js" "sem-id emit-om2 a64linux x86linux wasm" 1 "dup|redecl|already|let|scope|binding"

cat <<'EOF' > "$TMP/i17_js_dupconst.js"
function main(){const x=1;const x=9;return x;}
EOF
check_reject "#17" "JS duplicate const rejected" js "$TMP/i17_js_dupconst.js" "sem-id a64linux x86linux" 1 "dup|redecl|already|const|scope|binding"

cat <<'EOF' > "$TMP/i17_js_letconst.js"
function main(){let x=1;const x=9;return x;}
EOF
check_reject "#17" "JS duplicate let+const rejected" js "$TMP/i17_js_letconst.js" "sem-id a64linux x86linux" 1 "dup|redecl|already|const|let|scope|binding"

cat <<'EOF' > "$TMP/i17_rust_immut.rs"
pub fn f() -> i32 {let x:i32=1;x=9;return x;}
EOF
check_reject "#17" "Rust immutable let reassign rejected" rust "$TMP/i17_rust_immut.rs" "emit-om2 sem-id a64linux x86linux" 1 "mut|immut|const|reassig|assign"

cat <<'EOF' > "$TMP/i17_c_const.c"
int main(void){const int x=1;x=9;return x;}
EOF
check_reject "#17" "C const reassign rejected" c "$TMP/i17_c_const.c" "emit-om2 sem-id a64linux x86linux" 1 "const|immut|reassig|assign|read-only"

cat <<'EOF' > "$TMP/i17_js_const_inc.js"
function main(){const x=1;x++;return x;}
EOF
check_reject "#17" "JS const ++ rejected" js "$TMP/i17_js_const_inc.js" "sem-id a64linux x86linux" 1 "const|immut|reassig|assign"

cat <<'EOF' > "$TMP/i17_js_param_dup.js"
function f(x){let x=2;return x;}
function main(){return f(1);}
EOF
check_reject "#17" "JS param redeclared with let rejected" js "$TMP/i17_js_param_dup.js" "sem-id a64linux x86linux" 1 "dup|redecl|already|scope|binding"

cat <<'EOF' > "$TMP/i17_rust_immut_param.rs"
pub fn f(x: i32) -> i32 { x = 2; return x; }
fn main() -> i32 { return f(1); }
EOF
check_reject "#17" "Rust immutable param reassign rejected" rust "$TMP/i17_rust_immut_param.rs" "emit-om2 sem-id x86linux" 1 "mut|immut|const|reassig|assign"

cat <<'EOF' > "$TMP/i17_zig_const.zig"
pub fn main() i32 { const x: i32 = 1; x = 2; return x; }
EOF
check_reject "#17" "Zig const reassign rejected" zig "$TMP/i17_zig_const.zig" "emit-om2 sem-id x86linux" 1 "const|immut|reassig|assign"

cat <<'EOF' > "$TMP/i17_rust_mut_param.rs"
pub fn f(mut x: i32) -> i32 { x = x + 5; return x; }
fn main() -> i32 { return f(4); }
EOF
check_parity "#17" "Rust legal mut param reassign == 9" rust "$TMP/i17_rust_mut_param.rs" c "a64linux x86linux wasm" 9

# Legal controls for #17 MUST succeed!
cat <<'EOF' > "$TMP/i17_js_valid.js"
function main(){let x=1;x=9;return x;}
EOF
check_parity "#17" "JS legal let reassign == 9" js "$TMP/i17_js_valid.js" js "a64linux x86linux"
if timeout --kill-after=5s 20s "$OMC" --mode js --sem-id < "$TMP/i17_js_valid.js" > "$TMP/i17_sem.out" 2>"$TMP/i17_sem.err" && [ -s "$TMP/i17_sem.out" ]; then
  rec_pass "#17" "JS legal let reassign produces valid --sem-id"
else
  # Note: if JS uses f64 and --sem-id cleanly rejects f64, check clean reject vs valid
  if grep -Eiq 'f64|float|wasm|sem-id' "$TMP/i17_sem.err"; then
    rec_pass "#17" "JS legal let reassign --sem-id clean-rejects f64"
  else
    rec_fail "#17" "JS legal let reassign --sem-id" "err=[$(tr '\n' ' ' < "$TMP/i17_sem.err" | cut -c1-140)]"
  fi
fi

cat <<'EOF' > "$TMP/i17_js_shadow_const.js"
function main(){const x=1;if(true){const x=9;}return x;}
EOF
check_parity "#17" "JS legal nested const shadowing == 1" js "$TMP/i17_js_shadow_const.js" js "a64linux x86linux"

cat <<'EOF' > "$TMP/i17_rust_mut.rs"
pub fn f() -> i32 {let mut x:i32=1;x=9;return x;}
EOF
check_rust_fn "#17" "Rust legal let mut reassign == 9" "$TMP/i17_rust_mut.rs" "fn main to int
ret f
end" 9 "a64linux x86linux wasm"

cat <<'EOF' > "$TMP/i17_rust_shadow.rs"
pub fn f() -> i32 {let x:i32=1;let x:i32=9;return x;}
EOF
check_rust_fn "#17" "Rust legal same-scope let shadowing == 9" "$TMP/i17_rust_shadow.rs" "fn main to int
ret f
end" 9 "a64linux x86linux wasm"

# ===========================================================================
# ISSUE #8: Observed C/Rust/C++ rejections + Preservation checks
# ===========================================================================
cat <<'EOF' > "$TMP/i8_c_arr.c"
int main(void){int a[3]={1,2,3}; return a[1];}
EOF
check_reject "#8" "C array indexing rejected cleanly" c "$TMP/i8_c_arr.c" "x86linux wasm" 1 "array|index|bracket|unsupported|syntax|token"

cat <<'EOF' > "$TMP/i8_c_ptr.c"
int main(void){int x=5; int *p=&x; return *p;}
EOF
check_reject "#8" "C pointer dereference rejected cleanly" c "$TMP/i8_c_ptr.c" "x86linux wasm" 1 "ptr|pointer|addr|deref|unsupported|syntax|token|&|\*"

cat <<'EOF' > "$TMP/i8_c_struct.c"
struct S { int x; };
int main(void){ struct S s; s.x = 7; return s.x; }
EOF
check_reject "#8" "C struct field rejected cleanly" c "$TMP/i8_c_struct.c" "x86linux wasm" 1 "struct|field|unsupported|syntax|token"

cat <<'EOF' > "$TMP/i8_c_double.c"
int main(void){ double a = 3.75; double b = 0.25; return (a + b) == 4.0; }
EOF
check_parity_or_reject "#8" "C double arithmetic (exact f64 or clean reject)" c "$TMP/i8_c_double.c" c "a64linux x86linux wasm" "double|f64|float|wasm|unsupported"

cat <<'EOF' > "$TMP/i8_c_printf.c"
#include <stdio.h>
int main(void){ printf("hi\n"); return 0; }
EOF
check_reject "#8" "C printf rejected cleanly (never silently dropped)" c "$TMP/i8_c_printf.c" "x86linux wasm" 1 "printf|stdio|string|call|unknown|unsupported|syntax"

cat <<'EOF' > "$TMP/i8_c_macro.c"
#define FOO 7
int main(void){ return FOO; }
EOF
check_parity_or_reject "#8" "C #define macro (exact 7 or clean reject)" c "$TMP/i8_c_macro.c" c "x86linux wasm" "macro|define|preproc|unknown|FOO|unsupported"

cat <<'EOF' > "$TMP/i8_c_sc_side.c"
int main(void){ int x = 1; if (0 && (x = 5)) { return 99; } return x; }
EOF
check_parity_or_reject "#8" "C short-circuit side effect (exact 1 or clean reject)" c "$TMP/i8_c_sc_side.c" c "a64linux x86linux wasm" "assign|side|short|unsupported|syntax|token"

# Observed Rust rejections
cat <<'EOF' > "$TMP/i8_rs_unit.rs"
fn main() { let x: i32 = 1; }
EOF
check_reject "#8" "Rust ordinary unit fn main() rejected cleanly" rust "$TMP/i8_rs_unit.rs" "x86linux wasm" 1 "unit|main|return|void|type|unsupported|syntax"

cat <<'EOF' > "$TMP/i8_rs_tail.rs"
pub fn f() -> i32 { let x: i32 = 7; x }
EOF
check_reject "#8" "Rust tail expression without return rejected cleanly" rust "$TMP/i8_rs_tail.rs" "emit-om2 x86linux" 1 "tail|return|semicolon|expr|unsupported|syntax"

cat <<'EOF' > "$TMP/i8_rs_println.rs"
fn main() -> i32 { println!("hi"); return 0; }
EOF
check_reject "#8" "Rust println! rejected cleanly" rust "$TMP/i8_rs_println.rs" "x86linux wasm" 1 "println|macro|!|string|unsupported|syntax"

cat <<'EOF' > "$TMP/i8_rs_vec.rs"
pub fn f() -> i32 { let v = vec![1, 2, 3]; return 3; }
EOF
check_reject "#8" "Rust vec! rejected cleanly" rust "$TMP/i8_rs_vec.rs" "emit-om2 x86linux" 1 "vec|macro|!|unsupported|syntax"

cat <<'EOF' > "$TMP/i8_rs_exit.rs"
fn main() -> i32 { std::process::exit(7); return 0; }
EOF
check_reject "#8" "Rust std::process::exit rejected cleanly" rust "$TMP/i8_rs_exit.rs" "x86linux wasm" 1 "std|process|exit|::|path|unsupported|syntax"

# Unsupported --mode c++ / cpp
cat <<'EOF' > "$TMP/i8_cpp.cpp"
int main() { return 0; }
EOF
check_reject "#8" "unsupported --mode c++ rejected explicitly" "c++" "$TMP/i8_cpp.cpp" "x86linux wasm" 0 "c\+\+|mode|unsupported|unknown"
check_reject "#8" "unsupported --mode cpp rejected explicitly" "cpp" "$TMP/i8_cpp.cpp" "x86linux wasm" 0 "cpp|mode|unsupported|unknown"

# ===========================================================================
# PRESERVATION CHECKS (Issue #8): 8 Fib dialects at 10 (55) & 11 (89), GCD, mix,
# conditional Rust fn, WASM 42, CUDA vecadd/sub/mul/div
# ===========================================================================
make_fib_dialects() {
  nval="$1"
  pfx="$TMP/pres_fib_${nval}"
  cat <<EOF > "${pfx}.c"
#include <stdint.h>
uint64_t fib(uint64_t n) { if (n <= 1) { return n; } return fib(n - 1) + fib(n - 2); }
int main(void) { return (int)(fib(${nval}) & 255); }
EOF
  cat <<EOF > "${pfx}.py"
def fib(n: int) -> int:
    if n <= 1:
        return n
    return fib(n - 1) + fib(n - 2)
def main() -> int:
    return fib(${nval}) & 255
EOF
  cat <<EOF > "${pfx}.rs"
pub fn fib(n: u64) -> u64 { if n <= 1 { return n; } return fib(n - 1) + fib(n - 2); }
fn main() -> i32 { return (fib(${nval}) & 255) as i32; }
EOF
  cat <<EOF > "${pfx}.go"
package main
func fib(n uint64) uint64 { if n <= 1 { return n }; return fib(n - 1) + fib(n - 2) }
func main() int { return int32(fib(${nval}) & 255) }
EOF
  cat <<EOF > "${pfx}.zig"
pub fn fib(n: u64) u64 { if (n <= 1) { return n; } return fib(n - 1) + fib(n - 2); }
pub fn main() i32 { return @intCast(fib(${nval}) & 255); }
EOF
  cat <<EOF > "${pfx}.js"
function fib(n) { if (n <= 1) { return n; } return fib(n - 1) + fib(n - 2); }
function main() { return fib(${nval}) & 255; }
EOF
  cat <<EOF > "${pfx}.cu"
__device__ uint64_t fib(uint64_t n) { if (n <= 1) { return n; } return fib(n - 1) + fib(n - 2); }
int main(void) { return (int)(fib(${nval}) & 255); }
EOF
  cat <<EOF > "${pfx}.lean"
def fib (n : UInt64) : UInt64 :=
  if n <= 1 then n else fib (n - 1) + fib (n - 2)
def main : Int := (fib ${nval} &&& 255)
EOF
}

make_fib_dialects 10
make_fib_dialects 11

for pair in "c:c" "python:py" "rust:rs" "go:go" "zig:zig" "js:js" "cuda:cu" "lean:lean"; do
  mode="${pair%%:*}"
  ext="${pair#*:}"
  check_parity "PRES" "fib(10)=55 dialect=$mode" "$mode" "$TMP/pres_fib_10.$ext" c "a64linux x86linux" 55
  check_parity "PRES" "fib(11)=89 dialect=$mode" "$mode" "$TMP/pres_fib_11.$ext" c "a64linux x86linux" 89
  if [ "$mode" = "js" ]; then
    check_parity_or_reject "PRES" "fib(10)=55 dialect=js wasm" js "$TMP/pres_fib_10.js" js "wasm" "f64|float|wasm|unsupported"
    check_parity_or_reject "PRES" "fib(11)=89 dialect=js wasm" js "$TMP/pres_fib_11.js" js "wasm" "f64|float|wasm|unsupported"
  else
    check_parity "PRES" "fib(10)=55 dialect=$mode wasm" "$mode" "$TMP/pres_fib_10.$ext" c "wasm" 55
    check_parity "PRES" "fib(11)=89 dialect=$mode wasm" "$mode" "$TMP/pres_fib_11.$ext" c "wasm" 89
    s10=$(timeout --kill-after=5s 20s "$OMC" --mode "$mode" --sem-id < "$TMP/pres_fib_10.$ext" 2>/dev/null) || s10=""
    s11=$(timeout --kill-after=5s 20s "$OMC" --mode "$mode" --sem-id < "$TMP/pres_fib_11.$ext" 2>/dev/null) || s11=""
    if [ -n "$s10" ] && [ -n "$s11" ] && [ "$s10" != "$s11" ]; then
      rec_pass "PRES" "fib --sem-id dialect=$mode (10 != 11)"
    else
      rec_fail "PRES" "fib --sem-id dialect=$mode" "s10=[$s10] s11=[$s11]"
    fi
  fi
done

# GCD & mix preservation (8 built-in dialects: c, python, rust, go, zig, js, cuda, lean)
for base_exp in "gcd:21" "mix:241"; do
  base="${base_exp%%:*}"
  exp="${base_exp#*:}"
  ref_sem=""
  for pair in "c:c" "python:py" "rust:rs" "go:go" "zig:zig" "js:js" "cuda:cu" "lean:lean"; do
    mode="${pair%%:*}"
    ext="${pair#*:}"
    src="$ROOT/examples/uncol/$base.$ext"
    check_parity "PRES" "$base.$ext=$exp" "$mode" "$src" c "a64linux x86linux" "$exp"
    if [ "$mode" != "js" ]; then
      check_parity "PRES" "$base.$ext=$exp wasm" "$mode" "$src" c "wasm" "$exp"
    else
      check_parity_or_reject "PRES" "$base.$ext=$exp wasm" "$mode" "$src" js "wasm" "f64|float|wasm|unsupported" "$exp"
    fi
  done
done

# Conditional Rust fn with explicit return
cat <<'EOF' > "$TMP/pres_rs_cond.rs"
pub fn pick(x: i32) -> i32 {
  if x > 5 { return 11; }
  return 22;
}
EOF
check_rust_fn "PRES" "conditional Rust fn pick(10)+pick(2)==33" "$TMP/pres_rs_cond.rs" "fn main to int
a = int pick 10
b = int pick 2
ret add int a b
end" 33 "a64linux x86linux wasm"

# Simple WASM 42
cat <<'EOF' > "$TMP/pres_wasm42.c"
int main(void) { return 42; }
EOF
check_parity "PRES" "simple WASM 42" c "$TMP/pres_wasm42.c" c "a64linux x86linux wasm"

# Preserve integer entry types in IR and apply C conversions to narrow literals.
printf '#include <stdint.h>\nuint64_t main(void){return (uint64_t)-1;}\n' > "$TMP/entry_u.c"
printf '#include <stdint.h>\nuint64_t main(void){return -1;}\n' > "$TMP/entry_ui.c"
printf 'int main(void){return -1;}\n' > "$TMP/entry_i.c"
check_parity "PRES" "C uint64_t main returns low byte" c "$TMP/entry_u.c" c "a64linux x86linux wasm" 255
printf '#include <stdint.h>\nint8_t main(void){return 255;}\n' > "$TMP/entry_i8.c"
printf '#include <stdint.h>\nint16_t main(void){return 65535;}\n' > "$TMP/entry_i16.c"
printf '#include <stdint.h>\nint8_t f(void){return 255;} int main(void){return f()+2;}\n' > "$TMP/ret_i8.c"
printf '#include <stdint.h>\nuint8_t f(void){return 257;} int main(void){return 10/f();}\n' > "$TMP/ret_u8.c"
printf '#include <stdint.h>\nint main(void){uint8_t x=257; return 10/x;}\n' > "$TMP/decl_u8.c"
printf '#include <stdint.h>\nint main(void){int16_t x=0; x=65535; return x<0;}\n' > "$TMP/assign_i16.c"
printf '#include <stdint.h>\nint main(void){return (int8_t)255<0;}\n' > "$TMP/cast_i8.c"
check_parity "PRES" "C int8_t entry sign conversion" c "$TMP/entry_i8.c" c "a64linux x86linux wasm" 255
check_parity "PRES" "C int16_t entry sign conversion" c "$TMP/entry_i16.c" c "a64linux x86linux wasm" 255
for narrow in ret_i8 ret_u8 decl_u8 assign_i16 cast_i8; do
  check_parity "PRES" "C narrow literal $narrow" c "$TMP/$narrow.c" c "a64linux x86linux wasm"
done
# Call arguments convert at the parameter boundary, including unsuffixed constants.
cat > "$TMP/param_narrow.c" <<'EOF'
#include <stdint.h>
int mask(int8_t a, uint8_t b, int16_t c, uint16_t d) {
  return (a == -1) + (b == 1)*2 + (c == -1)*4 + (d == 2)*8;
}
int main(void) { return mask(255, 257, 65535, 65538); }
EOF
cat > "$TMP/param_mixed.c" <<'EOF'
#include <stdint.h>
int pick(uint8_t x) { return x == 1; }
int main(void) {
  return pick(1) + pick(257U)*2 + pick((uint8_t)257)*4 + pick(257)*8;
}
EOF
check_parity "#2" "C signed and unsigned narrow parameters" c "$TMP/param_narrow.c" c "a64linux x86linux wasm"
check_parity "#2" "C equivalent parameter conversions" c "$TMP/param_mixed.c" c "a64linux x86linux wasm"
for entry in entry_u entry_ui entry_i; do
  timeout 20 "$OMC" --mode c --emit-ir < "$TMP/$entry.c" > "$TMP/$entry.ir"
  timeout 20 "$OMC" --mode c --sem-id < "$TMP/$entry.c" > "$TMP/$entry.id"
  if [ -s "$TMP/$entry.ir" ] && [ "$(cat "$TMP/$entry.id")" = "SEMANTIC_ID=$(sha256_file "$TMP/$entry.ir")" ]; then
    rec_pass "PRES" "$entry semantic ID matches emitted IR"
  else
    rec_fail "PRES" "$entry semantic ID" "missing or different from emitted IR"
  fi
done
if cmp -s "$TMP/entry_u.ir" "$TMP/entry_ui.ir" && ! cmp -s "$TMP/entry_u.ir" "$TMP/entry_i.ir"; then
  rec_pass "PRES" "C unsigned entry conversion survives ABI lowering"
else
  rec_fail "PRES" "C entry type" "expected equivalent unsigned forms and distinct signed IR"
fi

# Faithful semantic-ID honesty: JS f64 != C uint64_t on mix, while equivalent JS programs converge
sem_mix_c=$(timeout --kill-after=5s 20s "$OMC" --mode c --sem-id < "$ROOT/examples/uncol/mix.c" 2>/dev/null) || sem_mix_c=""
sem_mix_rs=$(timeout --kill-after=5s 20s "$OMC" --mode rust --sem-id < "$ROOT/examples/uncol/mix.rs" 2>/dev/null) || sem_mix_rs=""
sem_mix_js=$(timeout --kill-after=5s 20s "$OMC" --mode js --sem-id < "$ROOT/examples/uncol/mix.js" 2>/dev/null) || sem_mix_js=""
if [ -n "$sem_mix_c" ] && [ "$sem_mix_c" = "$sem_mix_rs" ]; then
  rec_pass "PRES" "mix.c == mix.rs uint64_t --sem-id convergence"
else
  rec_fail "PRES" "mix.c == mix.rs --sem-id" "c=[$sem_mix_c] rs=[$sem_mix_rs]"
fi
if [ -n "$sem_mix_js" ] && [ "$sem_mix_js" != "$sem_mix_c" ]; then
  rec_pass "PRES" "mix.js (f64) != mix.c (uint64_t) honest --sem-id distinction"
else
  rec_fail "PRES" "mix.js vs mix.c --sem-id honesty" "js=[$sem_mix_js] c=[$sem_mix_c]"
fi
cat <<'EOF' > "$TMP/pres_js_eq1.js"
function main() { let x = 1; return (x + 2) * 3; }
EOF
cat <<'EOF' > "$TMP/pres_js_eq2.js"
function main() { let y = 1; return (y + 2) * 3; }
EOF
sem_js1=$(timeout --kill-after=5s 20s "$OMC" --mode js --sem-id < "$TMP/pres_js_eq1.js" 2>/dev/null) || sem_js1=""
sem_js2=$(timeout --kill-after=5s 20s "$OMC" --mode js --sem-id < "$TMP/pres_js_eq2.js" 2>/dev/null) || sem_js2=""
if [ -n "$sem_js1" ] && [ "$sem_js1" = "$sem_js2" ]; then
  rec_pass "PRES" "equivalent JS programs produce identical --sem-id"
else
  rec_fail "PRES" "equivalent JS --sem-id convergence" "js1=[$sem_js1] js2=[$sem_js2]"
fi

# CUDA vector add / sub / mul / div emission checks
sed 's/a\[idx\] + b\[idx\]/a[idx] - b[idx]/' "$ROOT/examples/uncol/vecadd.cu" > "$TMP/pres_vecsub.cu"
sed 's/a\[idx\] + b\[idx\]/a[idx] * b[idx]/' "$ROOT/examples/uncol/vecadd.cu" > "$TMP/pres_vecmul.cu"
sed 's/a\[idx\] + b\[idx\]/a[idx] \/ b[idx]/' "$ROOT/examples/uncol/vecadd.cu" > "$TMP/pres_vecdiv.cu"

for cop in "add:$ROOT/examples/uncol/vecadd.cu:\\+" "sub:$TMP/pres_vecsub.cu:-" "mul:$TMP/pres_vecmul.cu:\\*" "div:$TMP/pres_vecdiv.cu:/"; do
  name=$(printf '%s' "$cop" | cut -d: -f1)
  csrc=$(printf '%s' "$cop" | cut -d: -f2)
  oppat=$(printf '%s' "$cop" | cut -d: -f3)
  cid=$(next_id)
  rc=0
  timeout --kill-after=5s 20s "$OMC" --mode cuda --target wgsl --out "$TMP/cu_${name}_$cid.wgsl" < "$csrc" > "$TMP/cu_std_$cid" 2> "$TMP/cu_err_$cid" || rc=$?
  if [ "$rc" -eq 0 ] && [ ! -s "$TMP/cu_std_$cid" ] && grep -Eq "a\[idx\] ${oppat} b\[idx\]" "$TMP/cu_${name}_$cid.wgsl"; then
    rec_pass "PRES" "CUDA vec$name WGSL emission"
  elif [ "$name" = "div" ] && [ "$rc" -ne 0 ] && [ ! -s "$TMP/cu_std_$cid" ] && [ ! -e "$TMP/cu_${name}_$cid.wgsl" ] && [ -s "$TMP/cu_err_$cid" ]; then
    rec_pass "PRES" "CUDA vecdiv WGSL clean-reject (rc=$rc)"
  else
    rec_fail "PRES" "CUDA vec$name WGSL" "rc=$rc err=[$(tr '\n' ' ' < "$TMP/cu_err_$cid" | cut -c1-140)]"
  fi
done

# ===========================================================================
# Summary Table
# ===========================================================================
printf '\n=== Omega 2.0.1 Verification Summary ===\n'
awk -F'\t' '
{
  issues[$1] = 1
  if ($2 == "PASS") p[$1]++
  else f[$1]++
}
END {
  order[1]="#2"; order[2]="#3"; order[3]="#4"; order[4]="#5"; order[5]="#6";
  order[6]="#7"; order[7]="#8"; order[8]="#9"; order[9]="#10"; order[10]="#11";
  order[11]="#12"; order[12]="#13"; order[13]="#14"; order[14]="#15"; order[15]="#16";
  order[16]="#17"; order[17]="PRES";
  printf "%-6s | %5s | %5s | %s\n", "ISSUE", "PASS", "FAIL", "STATUS"
  printf "%-6s-+-%5s-+-%5s-+-%s\n", "------", "-----", "-----", "------"
  for (i = 1; i <= 17; i++) {
    k = order[i]
    if (k in issues) {
      pc = p[k] + 0; fc = f[k] + 0
      st = (fc == 0) ? "PASS" : "FAIL"
      printf "%-6s | %5d | %5d | %s\n", k, pc, fc, st
    }
  }
}
' "$RESULTS"
printf 'TOTAL: PASS=%d FAIL=%d\n' "$PASS_CNT" "$FAIL_CNT"

if [ "$FAIL_CNT" -ne 0 ]; then
  printf 'OMEGA_201 FAIL (%d failures)\n' "$FAIL_CNT" >&2
  exit 1
fi
printf 'OMEGA_201 PASS (%d checks)\n' "$PASS_CNT"
exit 0
