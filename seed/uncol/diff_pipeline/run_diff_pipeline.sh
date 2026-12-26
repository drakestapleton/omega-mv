#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/uncol/diff_pipeline/run_diff_pipeline.sh
# Pure POSIX sh runner for Pure Seeded OM-2 multi-language differential compiler pipeline.
# Invokes diff_gen (compiled by omc), reference compilers when present, emulators, and omc.
# Enforces strict 2.0.1 fail-closed contract and emits results.tsv, summary.tsv, and summary.txt.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../../.." && pwd)
OMC="${OMC:-$ROOT/seed/out/omc}"
GEN_OMC="${GEN_OMC:-}"
SUITE="all"
TARGETS_OVERRIDE=""
REPORT_DIR=""
STRICT=0
RUN_TIMEOUT="${RUN_TIMEOUT:-30}"
FUZZ_SEED=""
FUZZ_COUNT=0
FUZZ_ONLY=0

while [ $# -gt 0 ]; do
  case "$1" in
    --suite)
      [ $# -ge 2 ] || { echo "DIFF_PIPELINE FAIL missing value for --suite" >&2; exit 2; }
      SUITE="$2"
      shift 2
      ;;
    --targets)
      [ $# -ge 2 ] || { echo "DIFF_PIPELINE FAIL missing value for --targets" >&2; exit 2; }
      # Reject typos before the independent CLI checks can make an empty filter look green.
      remaining="$2,"
      while [ -n "$remaining" ]; do
        selected=${remaining%%,*}
        remaining=${remaining#*,}
        case "$selected" in
          a64linux|x86linux|rv64|wasm|sem-id|emit-ir|emit-om2|wgsl|spirv|evp|cli|disasm) ;;
          *) echo "DIFF_PIPELINE FAIL invalid target: $selected" >&2; exit 2 ;;
        esac
      done
      TARGETS_OVERRIDE="$2"
      shift 2
      ;;
    --report)
      [ $# -ge 2 ] || { echo "DIFF_PIPELINE FAIL missing value for --report" >&2; exit 2; }
      REPORT_DIR="$2"
      shift 2
      ;;
    --fuzz-seed)
      [ $# -ge 2 ] || { echo "DIFF_PIPELINE FAIL missing value for --fuzz-seed" >&2; exit 2; }
      FUZZ_SEED="$2"
      shift 2
      ;;
    --fuzz-count)
      [ $# -ge 2 ] || { echo "DIFF_PIPELINE FAIL missing value for --fuzz-count" >&2; exit 2; }
      # Match diff_fuzz.om's bounded count before doing shell integer tests.
      case "$2" in
        ''|*[!0-9]*|?????*) echo "DIFF_PIPELINE FAIL expected --fuzz-count 1..2000" >&2; exit 2 ;;
      esac
      if [ "$2" -lt 1 ] || [ "$2" -gt 2000 ]; then
        echo "DIFF_PIPELINE FAIL expected --fuzz-count 1..2000" >&2
        exit 2
      fi
      FUZZ_COUNT="$2"
      shift 2
      ;;
    --fuzz-only)
      FUZZ_ONLY=1
      shift
      ;;
    --strict)
      STRICT=1
      shift
      ;;
    --omc)
      [ $# -ge 2 ] || { echo "DIFF_PIPELINE FAIL missing value for --omc" >&2; exit 2; }
      OMC="$2"
      shift 2
      ;;
    *)
      echo "DIFF_PIPELINE FAIL unknown argument: $1" >&2
      exit 2
      ;;
  esac
done

if [ -n "$FUZZ_SEED" ] && [ "$FUZZ_COUNT" -eq 0 ]; then
  FUZZ_COUNT=24
fi
if [ "$FUZZ_ONLY" -eq 1 ] && [ "$FUZZ_COUNT" -eq 0 ]; then
  echo "DIFF_PIPELINE FAIL --fuzz-only requires --fuzz-count or --fuzz-seed" >&2
  exit 2
fi
if [ "$FUZZ_COUNT" -gt 0 ] && [ -z "$FUZZ_SEED" ]; then
  FUZZ_SEED=20261226
fi

case "$SUITE" in
  all|issue|matrix|quick) ;;
  *) echo "DIFF_PIPELINE FAIL invalid suite: $SUITE (expected all|issue|matrix|quick)" >&2; exit 2 ;;
esac

case "$OMC" in
  /*) ;;
  *) OMC="$PWD/$OMC" ;;
esac
[ -f "$OMC" ] && [ -x "$OMC" ] || { echo "DIFF_PIPELINE FAIL missing executable omc: $OMC" >&2; exit 2; }
if [ -z "$GEN_OMC" ]; then
  GEN_OMC="$OMC"
fi
[ -f "$GEN_OMC" ] && [ -x "$GEN_OMC" ] || { echo "DIFF_PIPELINE FAIL missing executable gen omc: $GEN_OMC" >&2; exit 2; }

TMP=$(mktemp -d "${TMPDIR:-/tmp}/omega-diff-pipe.XXXXXX")
cleanup() {
  chmod -R u+w "$TMP" 2>/dev/null || true
  rm -rf "$TMP"
}
trap cleanup EXIT INT TERM

if [ -n "$REPORT_DIR" ]; then
  mkdir -p "$REPORT_DIR"
else
  REPORT_DIR="$TMP/report"
  mkdir -p "$REPORT_DIR"
fi

RESULTS_TSV="$REPORT_DIR/results.tsv"
FUZZ_TSV="$REPORT_DIR/fuzz_results.tsv"
SUMMARY_TSV="$REPORT_DIR/summary.tsv"
SUMMARY_TXT="$REPORT_DIR/summary.txt"
SARIF_JSON="$REPORT_DIR/results.sarif"
SEM_CACHE="$TMP/semid_cache.tsv"
REF_CACHE="$TMP/ref_cache.tsv"
: > "$SEM_CACHE"
: > "$REF_CACHE"

printf 'issue_id\tcase_id\tlang\ttarget\texpected\tactual\tstatus\n' > "$RESULTS_TSV"
printf 'fuzz_id\tlang\tkind\tmode\ttarget\texpected\tactual\tstatus\n' > "$FUZZ_TSV"

# Resolve host reference tools and emulators
GCC_BIN=$(command -v gcc 2>/dev/null || true)
PY_BIN=$(command -v python3 2>/dev/null || true)
NODE_BIN=$(command -v node 2>/dev/null || true)
GO_BIN=""
if command -v go >/dev/null 2>&1; then
  GO_BIN=$(command -v go)
elif [ -x "$HOME/.local/bin/go" ]; then
  GO_BIN="$HOME/.local/bin/go"
fi
RUSTC_BIN=""
if command -v rustc >/dev/null 2>&1; then
  RUSTC_BIN=$(command -v rustc)
elif [ -x "$HOME/.cargo/bin/rustc" ]; then
  RUSTC_BIN="$HOME/.cargo/bin/rustc"
fi
LEAN_BIN=""
if command -v lean >/dev/null 2>&1; then
  LEAN_BIN=$(command -v lean)
elif [ -x "$HOME/.elan/bin/lean" ]; then
  LEAN_BIN="$HOME/.elan/bin/lean"
fi
QEMU_X86=$(command -v qemu-x86_64 2>/dev/null || true)
QEMU_A64=$(command -v qemu-aarch64 2>/dev/null || true)
QEMU_RV64=$(command -v qemu-riscv64 2>/dev/null || true)
SPIRV_VAL=$(command -v spirv-val 2>/dev/null || true)
SPIRV_DIS=$(command -v spirv-dis 2>/dev/null || true)
EV_STORE="${EVIDENTIA_STORE:-}"
if [ -z "$EV_STORE" ]; then
  if command -v evidentia_store >/dev/null 2>&1; then
    EV_STORE=$(command -v evidentia_store)
  elif [ -x "$HOME/.local/bin/evidentia_store" ]; then
    EV_STORE="$HOME/.local/bin/evidentia_store"
  fi
fi
EV_KERN="${EVIDENTIA_KERNEL:-}"
if [ -z "$EV_KERN" ]; then
  if command -v evidentia_kernel_v2 >/dev/null 2>&1; then
    EV_KERN=$(command -v evidentia_kernel_v2)
  elif [ -x "$HOME/.local/bin/evidentia_kernel_v2" ]; then
    EV_KERN="$HOME/.local/bin/evidentia_kernel_v2"
  fi
fi

HOST_ARCH=$(uname -m)
HOST_OS=$(uname -s)

# Build diff_gen.om with GEN_OMC (host target)
GEN_DIR="$TMP/cases"
mkdir -p "$GEN_DIR"
GEN_SRC="$ROOT/seed/uncol/diff_pipeline/diff_gen.om"
GEN_BIN="$TMP/diff_gen"
case "$HOST_ARCH" in
  aarch64|arm64) GEN_TGT="a64linux" ;;
  x86_64|amd64) GEN_TGT="x86linux" ;;
  riscv64) GEN_TGT="rv64" ;;
  *) GEN_TGT="a64linux" ;;
esac
MANIFEST="$GEN_DIR/manifest.tsv"
if [ "$FUZZ_ONLY" -eq 0 ]; then
  if ! timeout 120 "$GEN_OMC" --target "$GEN_TGT" --out "$GEN_BIN" < "$GEN_SRC" 2>"$TMP/gen_build.err"; then
    echo "DIFF_PIPELINE FAIL could not compile diff_gen.om with $GEN_OMC:" >&2
    cat "$TMP/gen_build.err" >&2
    exit 1
  fi
  chmod 755 "$GEN_BIN"

  GEN_RUN_MSG=$(timeout 120 "$GEN_BIN" "$GEN_DIR" "$SUITE" 2>&1) || {
    echo "DIFF_PIPELINE FAIL diff_gen execution failed: $GEN_RUN_MSG" >&2
    exit 1
  }
  echo "$GEN_RUN_MSG"
  [ -s "$MANIFEST" ] || { echo "DIFF_PIPELINE FAIL empty manifest.tsv" >&2; exit 1; }
else
  : > "$MANIFEST"
fi

PASS_TOTAL=0
FAIL_TOTAL=0
SKIP_TOTAL=0
FUZZ_PASS=0
FUZZ_FAIL=0
FUZZ_SKIP=0

rec() {
  r_iss="$1"
  r_id="$2"
  r_lg="$3"
  r_tg="$4"
  r_exp="$5"
  r_act="$6"
  r_st="$7"
  clean_exp=$(printf '%s' "$r_exp" | tr '\t\r\n' '   ')
  clean_act=$(printf '%s' "$r_act" | tr '\t\r\n' '   ')
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$r_iss" "$r_id" "$r_lg" "$r_tg" "$clean_exp" "$clean_act" "$r_st" >> "$RESULTS_TSV"
  case "$r_st" in
    PASS) PASS_TOTAL=$((PASS_TOTAL + 1)) ;;
    FAIL) FAIL_TOTAL=$((FAIL_TOTAL + 1)) ;;
    SKIP_TOOL) SKIP_TOTAL=$((SKIP_TOTAL + 1)) ;;
  esac
}

target_allowed() {
  t="$1"
  if [ -z "$TARGETS_OVERRIDE" ]; then
    return 0
  fi
  case ",$TARGETS_OVERRIDE," in
    *,"$t",*) return 0 ;;
    *) return 1 ;;
  esac
}

# Check valid ELF magic or WASM magic so corrupted --out artifacts always fail
validate_artifact() {
  vtgt="$1"
  vfile="$2"
  [ -f "$vfile" ] && [ -s "$vfile" ] || return 1
  mag=$(od -An -tx1 -N 4 "$vfile" | tr -d ' \n')
  case "$vtgt" in
    a64linux|x86linux|rv64)
      [ "$mag" = "7f454c46" ] || return 1
      ;;
    wasm)
      [ "$mag" = "0061736d" ] || return 1
      ;;
  esac
  return 0
}

# Execute a compiled target binary and print exit status or TRAP/SEGFAULT/TIMEOUT
exec_target() {
  etgt="$1"
  ebin="$2"
  erc=0
  case "$etgt" in
    a64linux)
      chmod 755 "$ebin"
      if [ "$HOST_OS" = "Linux" ] && [ "$HOST_ARCH" = "aarch64" ]; then
        timeout "$RUN_TIMEOUT" "$ebin" >/dev/null 2>"$TMP/run.err" || erc=$?
      elif [ -n "$QEMU_A64" ]; then
        timeout "$RUN_TIMEOUT" "$QEMU_A64" "$ebin" >/dev/null 2>"$TMP/run.err" || erc=$?
      else
        echo "SKIP_TOOL"
        return 0
      fi
      ;;
    x86linux)
      chmod 755 "$ebin"
      if [ "$HOST_OS" = "Linux" ] && [ "$HOST_ARCH" = "x86_64" ]; then
        timeout "$RUN_TIMEOUT" "$ebin" >/dev/null 2>"$TMP/run.err" || erc=$?
      elif [ -n "$QEMU_X86" ]; then
        timeout "$RUN_TIMEOUT" "$QEMU_X86" "$ebin" >/dev/null 2>"$TMP/run.err" || erc=$?
      else
        echo "SKIP_TOOL"
        return 0
      fi
      ;;
    rv64)
      chmod 755 "$ebin"
      if [ "$HOST_OS" = "Linux" ] && [ "$HOST_ARCH" = "riscv64" ]; then
        timeout "$RUN_TIMEOUT" "$ebin" >/dev/null 2>"$TMP/run.err" || erc=$?
      elif [ -n "$QEMU_RV64" ]; then
        timeout "$RUN_TIMEOUT" "$QEMU_RV64" "$ebin" >/dev/null 2>"$TMP/run.err" || erc=$?
      else
        echo "SKIP_TOOL"
        return 0
      fi
      ;;
    wasm)
      if [ -z "$NODE_BIN" ]; then
        echo "SKIP_TOOL"
        return 0
      fi
      timeout "$RUN_TIMEOUT" "$NODE_BIN" -e '
const fs = require("fs");
const b = fs.readFileSync(process.argv[1]);
if (!WebAssembly.validate(b)) process.exit(97);
const inst = new WebAssembly.Instance(new WebAssembly.Module(b));
const v = inst.exports.main();
process.exit(Number(v) & 255);
' "$ebin" >/dev/null 2>"$TMP/run.err" || erc=$?
      ;;
    *)
      echo "UNSUPPORTED_TARGET"
      return 0
      ;;
  esac
  if [ "$erc" -eq 124 ]; then
    echo "TIMEOUT"
  elif [ "$erc" -eq 139 ] || [ "$erc" -eq 134 ] || [ "$erc" -eq 132 ] || [ "$erc" -eq 136 ]; then
    echo "CRASH($erc)"
  elif [ "$erc" -ge 101 ] && [ "$erc" -le 114 ]; then
    echo "TRAP($erc)"
  elif [ "$etgt" = "wasm" ] && [ "$erc" -eq 1 ]; then
    if grep -qi 'unreachable\|RuntimeError\|WebAssembly' "$TMP/run.err" 2>/dev/null; then
      echo "WASM_TRAP"
    else
      echo "$erc"
    fi
  else
    echo "$erc"
  fi
}

# Run live reference compiler once per case_id and cache result
run_ref() {
  rlang="$1"
  rsrc="$2"
  rkind="$3"
  rid="$4"
  cached=$(awk -F '\t' -v id="$rid" '$1==id{print $2; exit}' "$REF_CACHE")
  if [ -n "$cached" ]; then
    echo "$cached"
    return 0
  fi
  rval=""
  rrc=0
  case "$rlang" in
    c)
      if [ -z "$GCC_BIN" ]; then
        rval="SKIP_TOOL"
      else
        if timeout "$RUN_TIMEOUT" "$GCC_BIN" -std=c11 -O0 -x c "$rsrc" -o "$TMP/ref_c" 2>"$TMP/ref.err"; then
          timeout "$RUN_TIMEOUT" "$TMP/ref_c" >/dev/null 2>"$TMP/ref.err" || rrc=$?
          rval="$rrc"
        else
          rval="REF_COMPILE_ERR"
        fi
      fi
      ;;
    python)
      if [ -z "$PY_BIN" ]; then
        rval="SKIP_TOOL"
      else
        { cat "$rsrc"; printf '\nimport sys\nsys.exit(main())\n'; } > "$TMP/ref_py.py"
        timeout "$RUN_TIMEOUT" "$PY_BIN" "$TMP/ref_py.py" >/dev/null 2>"$TMP/ref.err" || rrc=$?
        rval="$rrc"
      fi
      ;;
    js)
      if [ -z "$NODE_BIN" ]; then
        rval="SKIP_TOOL"
      else
        { sed 's/^export function /function /' "$rsrc"; printf '\nprocess.exit(main());\n'; } > "$TMP/ref_js.js"
        timeout "$RUN_TIMEOUT" "$NODE_BIN" "$TMP/ref_js.js" >/dev/null 2>"$TMP/ref.err" || rrc=$?
        rval="$rrc"
      fi
      ;;
    go)
      if [ -z "$GO_BIN" ]; then
        rval="SKIP_TOOL"
      else
        awk '
          /^package main$/ { print; print "import \"os\""; next }
          { gsub(/func main\(\) int/, "func omega_entry() int"); gsub(/return int32\(/, "return int("); print }
          END { print "func main() { os.Exit(omega_entry()) }" }
        ' "$rsrc" > "$TMP/ref_go.go"
        if timeout "$RUN_TIMEOUT" "$GO_BIN" build -o "$TMP/ref_go_bin" "$TMP/ref_go.go" 2>"$TMP/ref.err"; then
          timeout "$RUN_TIMEOUT" "$TMP/ref_go_bin" >/dev/null 2>"$TMP/ref.err" || rrc=$?
          rval="$rrc"
        else
          rval="REF_COMPILE_ERR"
        fi
      fi
      ;;
    rust)
      if [ -z "$RUSTC_BIN" ]; then
        rval="SKIP_TOOL"
      else
        if [ "$rkind" = "exec_wrap_f" ]; then
          { cat "$rsrc"; printf '\nfn main() { std::process::exit(f()); }\n'; } > "$TMP/ref_rs.rs"
        else
          awk '
            { gsub(/fn main\(\) -> i32/, "fn omega_entry() -> i32"); print }
            END { print "fn main() { std::process::exit(omega_entry()); }" }
          ' "$rsrc" > "$TMP/ref_rs.rs"
        fi
        if timeout "$RUN_TIMEOUT" "$RUSTC_BIN" -A warnings -o "$TMP/ref_rs_bin" "$TMP/ref_rs.rs" 2>"$TMP/ref.err"; then
          timeout "$RUN_TIMEOUT" "$TMP/ref_rs_bin" >/dev/null 2>"$TMP/ref.err" || rrc=$?
          rval="$rrc"
        else
          rval="REF_COMPILE_ERR"
        fi
      fi
      ;;
    lean)
      if [ -z "$LEAN_BIN" ]; then
        rval="SKIP_TOOL"
      else
        { sed 's/^def main /def omega_entry /' "$rsrc"; printf '\n#eval omega_entry\n'; } > "$TMP/ref_lean.lean"
        lout=$(timeout "$RUN_TIMEOUT" "$LEAN_BIN" --stdin < "$TMP/ref_lean.lean" 2>"$TMP/ref.err") || rrc=$?
        rval=$(printf '%s\n' "$lout" | awk 'NF{last=$0} END{print last}')
        if [ "$rrc" -ne 0 ] || [ -z "$rval" ]; then
          rval="REF_LEAN_ERR"
        fi
      fi
      ;;
    *)
      rval="NO_REF"
      ;;
  esac
  # These generated references return a byte silently. An exception or panic
  # can otherwise look exactly like a valid return of 1 or 2.
  if [ "$rrc" -ne 0 ] && [ "$rval" = "$rrc" ] && [ -s "$TMP/ref.err" ]; then
    rval="REF_RUNTIME_ERR"
  fi
  printf '%s\t%s\n' "$rid" "$rval" >> "$REF_CACHE"
  echo "$rval"
}

check_omc_fail_closed() {
  fc_mode="$1"
  fc_extra="$2"
  fc_src="$3"
  fc_require_line="$4"
  fc_out="$TMP/fc_prev"
  printf 'prior-sentinel-bytes' > "$fc_out"
  chmod 751 "$fc_out"
  fc_sum_before=$(sha256sum "$fc_out" | awk '{print $1}')
  fc_mode_before=$(stat -c '%a' "$fc_out")
  fc_rc=0
  # shellcheck disable=SC2086
  OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode "$fc_mode" $fc_extra --out "$fc_out" < "$fc_src" > "$TMP/fc.stdout" 2> "$TMP/fc.stderr" || fc_rc=$?
  fc_sum_after=$(sha256sum "$fc_out" 2>/dev/null | awk '{print $1}' || echo "MISSING")
  fc_mode_after=$(stat -c '%a' "$fc_out" 2>/dev/null || echo "MISSING")
  fc_sout_bytes=$(wc -c < "$TMP/fc.stdout" | tr -d ' ')
  fc_err=$(tr '\n' ' ' < "$TMP/fc.stderr")
  if [ "$fc_rc" -eq 0 ]; then
    echo "FAIL:accepted_exit_0"
    return 0
  fi
  if [ "$fc_sout_bytes" -ne 0 ]; then
    echo "FAIL:stdout_nonempty($fc_sout_bytes)"
    return 0
  fi
  if [ "$fc_sum_after" != "$fc_sum_before" ] || [ "$fc_mode_after" != "$fc_mode_before" ]; then
    echo "FAIL:out_clobbered(sha=$fc_sum_after,mode=$fc_mode_after)"
    return 0
  fi
  if [ "$fc_require_line" = "line" ]; then
    if ! printf '%s' "$fc_err" | grep -Eq 'line [0-9]+:'; then
      echo "FAIL:missing_line_diag(rc=$fc_rc)"
      return 0
    fi
  elif [ "$fc_require_line" = "mode" ]; then
    # An explicit unknown value must be named. Missing --mode has a separate diagnostic.
    if [ "$fc_rc" -ne 2 ] || ! printf '%s' "$fc_err" | grep -Fq "omc: unsupported --mode '$fc_mode' (expected "; then
      echo "FAIL:missing_mode_diag(rc=$fc_rc)"
      return 0
    fi
  fi
  echo "PASS:rc=$fc_rc"
}

run_atomic_one() {
  at_iss="$1"
  at_id="$2"
  at_sub="$3"
  at_src="$4"
  at_tgt="$5"
  case "$at_tgt" in
    emit-om2) at_flags="--emit-om2" ;;
    emit-ir) at_flags="--emit-ir" ;;
    sem-id) at_flags="--sem-id" ;;
    *) at_flags="--target $at_tgt" ;;
  esac

  case "$at_sub" in
    early_parse|unresolved|late_codegen)
      prev="$TMP/at_prev"
      fresh="$TMP/at_fresh"
      rm -f "$fresh"
      printf 'prior artifact' > "$prev"
      chmod 751 "$prev"
      sum0=$(sha256sum "$prev" | awk '{print $1}')
      mod0=$(stat -c '%a' "$prev")

      rc1=0
      # shellcheck disable=SC2086
      OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode c $at_flags --out "$prev" < "$at_src" > "$TMP/at1.out" 2> "$TMP/at1.err" || rc1=$?
      sum1=$(sha256sum "$prev" 2>/dev/null | awk '{print $1}' || echo "MISSING")
      mod1=$(stat -c '%a' "$prev" 2>/dev/null || echo "MISSING")
      so1=$(wc -c < "$TMP/at1.out" | tr -d ' ')

      rc2=0
      # shellcheck disable=SC2086
      OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode c $at_flags --out "$fresh" < "$at_src" > "$TMP/at2.out" 2> "$TMP/at2.err" || rc2=$?
      fresh_exists=0
      [ -e "$fresh" ] && fresh_exists=1
      so2=$(wc -c < "$TMP/at2.out" | tr -d ' ')

      if [ "$rc1" -ne 0 ] && [ "$rc2" -ne 0 ] && [ "$sum1" = "$sum0" ] && [ "$mod1" = "$mod0" ] && [ "$fresh_exists" -eq 0 ] && [ "$so1" -eq 0 ] && [ "$so2" -eq 0 ]; then
        rec "$at_iss" "$at_id" "c" "$at_tgt" "preserved+absent" "rc=$rc1/$rc2" "PASS"
      else
        rec "$at_iss" "$at_id" "c" "$at_tgt" "preserved+absent" "rc=$rc1/$rc2,prev_ok=$([ "$sum1" = "$sum0" ] && [ "$mod1" = "$mod0" ] && echo 1 || echo 0),fresh=$fresh_exists,sout=$so1/$so2" "FAIL"
      fi
      ;;
    unwritable)
      ro_dir="$TMP/ro_dir"
      mkdir -p "$ro_dir"
      chmod 555 "$ro_dir"
      rc1=0
      # shellcheck disable=SC2086
      OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode c $at_flags --out "$ro_dir/out.bin" < "$at_src" > "$TMP/atw.out" 2> "$TMP/atw.err" || rc1=$?
      so1=$(wc -c < "$TMP/atw.out" | tr -d ' ')
      rc2=0
      # shellcheck disable=SC2086
      OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode c $at_flags --out "$TMP/no_such_dir/out.bin" < "$at_src" > "$TMP/atw2.out" 2> "$TMP/atw2.err" || rc2=$?
      so2=$(wc -c < "$TMP/atw2.out" | tr -d ' ')
      chmod 755 "$ro_dir"
      if [ "$rc1" -ne 0 ] && [ "$rc2" -ne 0 ] && [ "$so1" -eq 0 ] && [ "$so2" -eq 0 ]; then
        rec "$at_iss" "$at_id" "c" "$at_tgt" "write_err_nonzero" "rc=$rc1/$rc2" "PASS"
      else
        rec "$at_iss" "$at_id" "c" "$at_tgt" "write_err_nonzero" "rc=$rc1/$rc2,sout=$so1/$so2" "FAIL"
      fi
      ;;
    success_replace)
      rep="$TMP/at_replace"
      printf 'prior artifact' > "$rep"
      chmod 644 "$rep"
      sum0=$(sha256sum "$rep" | awk '{print $1}')
      rc1=0
      # shellcheck disable=SC2086
      OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode c $at_flags --out "$rep" < "$at_src" > "$TMP/ats.out" 2> "$TMP/ats.err" || rc1=$?
      sum1=$(sha256sum "$rep" 2>/dev/null | awk '{print $1}' || echo "MISSING")
      if [ "$rc1" -eq 0 ] && [ -s "$rep" ] && [ "$sum1" != "$sum0" ]; then
        rec "$at_iss" "$at_id" "c" "$at_tgt" "replaced_ok" "rc=0,changed=1" "PASS"
      else
        rec "$at_iss" "$at_id" "c" "$at_tgt" "replaced_ok" "rc=$rc1,changed=$([ "$sum1" != "$sum0" ] && echo 1 || echo 0)" "FAIL"
      fi
      ;;
  esac
}

TAB=$(printf '\t')
while IFS="$TAB" read -r iss_id case_id lang kind expected ref_mode targets flags src_file; do
  [ -n "$iss_id" ] || continue
  src_path="$GEN_DIR/$src_file"
  [ -f "$src_path" ] || { rec "$iss_id" "$case_id" "$lang" "-" "src_exists" "MISSING:$src_file" "FAIL"; continue; }

  case "$kind" in
    exec|exec_wrap_f)
      if [ "$ref_mode" = "ref" ]; then
        ref_val=$(run_ref "$lang" "$src_path" "$kind" "$case_id")
        if [ "$ref_val" = "SKIP_TOOL" ]; then
          rec "$iss_id" "$case_id" "$lang" "ref" "$expected" "SKIP_TOOL" "SKIP_TOOL"
          want="$expected"
        elif [ "$ref_val" = "REF_COMPILE_ERR" ] || [ "$ref_val" = "REF_LEAN_ERR" ] || [ "$ref_val" = "REF_RUNTIME_ERR" ]; then
          rec "$iss_id" "$case_id" "$lang" "ref" "$expected" "$ref_val" "FAIL"
          want="$expected"
        elif [ "$ref_val" != "$expected" ]; then
          rec "$iss_id" "$case_id" "$lang" "ref" "$expected" "$ref_val" "FAIL"
          want="$ref_val"
        else
          want="$ref_val"
        fi
      else
        want="$expected"
      fi

      old_ifs="$IFS"
      IFS=','
      for tgt in $targets; do
        IFS="$old_ifs"
        if ! target_allowed "$tgt"; then
          continue
        fi
        out_bin="$TMP/${case_id}_${tgt}.out"
        rm -f "$out_bin"
        crc=0
        if [ "$kind" = "exec_wrap_f" ]; then
          omf="$TMP/${case_id}.om"
          OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode "$lang" --emit-om2 --out "$omf" < "$src_path" > "$TMP/c.stdout" 2> "$TMP/c.stderr" || crc=$?
          if [ "$crc" -eq 0 ] && [ -s "$omf" ]; then
            { cat "$omf"; printf '\nfn main to int\nret f\nend\n'; } > "$TMP/${case_id}_wrap.om"
            OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --target "$tgt" --out "$out_bin" < "$TMP/${case_id}_wrap.om" > "$TMP/c.stdout" 2> "$TMP/c.stderr" || crc=$?
          fi
        elif [ "$lang" = "om" ]; then
          OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --target "$tgt" --out "$out_bin" < "$src_path" > "$TMP/c.stdout" 2> "$TMP/c.stderr" || crc=$?
        else
          OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode "$lang" --target "$tgt" --out "$out_bin" < "$src_path" > "$TMP/c.stdout" 2> "$TMP/c.stderr" || crc=$?
        fi
        sout_bytes=$(wc -c < "$TMP/c.stdout" | tr -d ' ')
        if [ "$crc" -ne 0 ]; then
          diag=$(head -n 1 "$TMP/c.stderr" | tr -d '\r')
          rec "$iss_id" "$case_id" "$lang" "$tgt" "$want" "COMPILE_ERR($crc):$diag" "FAIL"
        elif [ "$sout_bytes" -ne 0 ]; then
          rec "$iss_id" "$case_id" "$lang" "$tgt" "$want" "STDOUT_NONEMPTY($sout_bytes)" "FAIL"
        elif ! validate_artifact "$tgt" "$out_bin"; then
          rec "$iss_id" "$case_id" "$lang" "$tgt" "$want" "CORRUPT_ARTIFACT" "FAIL"
        else
          got=$(exec_target "$tgt" "$out_bin")
          if [ "$got" = "SKIP_TOOL" ]; then
            rec "$iss_id" "$case_id" "$lang" "$tgt" "$want" "SKIP_TOOL" "SKIP_TOOL"
          elif [ "$got" = "$want" ]; then
            rec "$iss_id" "$case_id" "$lang" "$tgt" "$want" "$got" "PASS"
          else
            rec "$iss_id" "$case_id" "$lang" "$tgt" "$want" "$got" "FAIL"
          fi
        fi
        IFS=','
      done
      IFS="$old_ifs"
      ;;

    semid_ok|semid_eq|semid_ne)
      if ! target_allowed "sem-id"; then
        continue
      fi
      src_rc=0
      OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode "$lang" --sem-id < "$src_path" > "$TMP/sid.out" 2> "$TMP/sid.err" || src_rc=$?
      sid=$(tr -d '\r' < "$TMP/sid.out" | awk 'NF{line=$0} END{print line}')
      if [ "$src_rc" -ne 0 ] || [ -z "$sid" ]; then
        diag=$(head -n 1 "$TMP/sid.err" | tr -d '\r')
        rec "$iss_id" "$case_id" "$lang" "sem-id" "$expected" "SEMID_ERR($src_rc):$diag" "FAIL"
      else
        printf '%s\t%s\t%s\n' "$case_id" "$expected" "$sid" >> "$SEM_CACHE"
        if [ "$kind" = "semid_ok" ]; then
          rec "$iss_id" "$case_id" "$lang" "sem-id" "valid_id" "$sid" "PASS"
        elif [ "$kind" = "semid_eq" ]; then
          ref_sid=$(awk -F '\t' -v g="$expected" '$2==g{print $3; exit}' "$SEM_CACHE")
          if [ "$sid" = "$ref_sid" ]; then
            rec "$iss_id" "$case_id" "$lang" "sem-id" "eq:$expected" "$sid" "PASS"
          else
            rec "$iss_id" "$case_id" "$lang" "sem-id" "eq:$expected($ref_sid)" "$sid" "FAIL"
          fi
        else
          ref_sid=$(awk -F '\t' -v id="$expected" '$1==id{print $3; exit}' "$SEM_CACHE")
          if [ -n "$ref_sid" ] && [ "$sid" != "$ref_sid" ]; then
            rec "$iss_id" "$case_id" "$lang" "sem-id" "ne:$expected" "distinct" "PASS"
          else
            rec "$iss_id" "$case_id" "$lang" "sem-id" "ne:$expected" "same_or_missing" "FAIL"
          fi
        fi
      fi
      ;;

    neg_compile)
      old_ifs="$IFS"
      IFS=','
      for tgt in $targets; do
        IFS="$old_ifs"
        if ! target_allowed "$tgt"; then
          continue
        fi
        if [ "$tgt" = "sem-id" ]; then
          res=$(check_omc_fail_closed "$lang" "--sem-id" "$src_path" "line")
        else
          res=$(check_omc_fail_closed "$lang" "--target $tgt" "$src_path" "line")
        fi
        case "$res" in
          PASS:*) rec "$iss_id" "$case_id" "$lang" "$tgt" "reject(lineN)" "$res" "PASS" ;;
          *) rec "$iss_id" "$case_id" "$lang" "$tgt" "reject(lineN)" "$res" "FAIL" ;;
        esac
        IFS=','
      done
      IFS="$old_ifs"
      ;;

    neg_mode)
      res=$(check_omc_fail_closed "$lang" "--target x86linux" "$src_path" "mode")
      case "$res" in
        PASS:*) rec "$iss_id" "$case_id" "$lang" "cli" "reject(bad_mode)" "$res" "PASS" ;;
        *) rec "$iss_id" "$case_id" "$lang" "cli" "reject(bad_mode)" "$res" "FAIL" ;;
      esac
      ;;

    cuda_ir)
      old_ifs="$IFS"
      IFS=','
      for tgt in $targets; do
        IFS="$old_ifs"
        if [ -n "$TARGETS_OVERRIDE" ] && ! target_allowed "$tgt" && ! target_allowed "x86linux"; then
          continue
        fi
        out_cu="$TMP/${case_id}.${tgt}"
        rm -f "$out_cu"
        crc=0
        OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode cuda --target "$tgt" --out "$out_cu" < "$src_path" > "$TMP/cu.out" 2> "$TMP/cu.err" || crc=$?
        if [ "$crc" -ne 0 ] || [ ! -s "$out_cu" ]; then
          rec "$iss_id" "$case_id" "cuda" "$tgt" "$expected" "CUDA_ERR($crc)" "FAIL"
        elif [ "$tgt" = "wgsl" ]; then
          if grep -q '@compute' "$out_cu" && ! grep -q 'rope_f32' "$out_cu"; then
            rec "$iss_id" "$case_id" "cuda" "wgsl" "valid_wgsl" "OK" "PASS"
          else
            rec "$iss_id" "$case_id" "cuda" "wgsl" "valid_wgsl" "BAD_WGSL" "FAIL"
          fi
        elif [ "$tgt" = "spirv" ]; then
          mag=$(od -An -tx1 -N 4 "$out_cu" | tr -d ' \n')
          if [ "$mag" != "03022307" ]; then
            rec "$iss_id" "$case_id" "cuda" "spirv" "$expected" "BAD_MAGIC($mag)" "FAIL"
          elif [ -n "$SPIRV_VAL" ] && ! timeout "$RUN_TIMEOUT" "$SPIRV_VAL" "$out_cu" >/dev/null 2>&1; then
            rec "$iss_id" "$case_id" "cuda" "spirv" "$expected" "SPIRV_VAL_FAIL" "FAIL"
          elif [ -n "$SPIRV_DIS" ]; then
            timeout "$RUN_TIMEOUT" "$SPIRV_DIS" "$out_cu" > "$TMP/cu.spvasm" 2>/dev/null || true
            if grep -q "$expected" "$TMP/cu.spvasm"; then
              rec "$iss_id" "$case_id" "cuda" "spirv" "$expected" "OK" "PASS"
            else
              rec "$iss_id" "$case_id" "cuda" "spirv" "$expected" "MISSING_OP" "FAIL"
            fi
          else
            rec "$iss_id" "$case_id" "cuda" "spirv" "$expected" "OK(magic)" "PASS"
          fi
        fi
        IFS=','
      done
      IFS="$old_ifs"
      ;;

    atomic_out)
      old_ifs="$IFS"
      IFS=','
      for tgt in $targets; do
        IFS="$old_ifs"
        if [ -n "$TARGETS_OVERRIDE" ]; then
          case "$tgt" in
            emit-om2|emit-ir|sem-id) ;;
            *) if ! target_allowed "$tgt"; then continue; fi ;;
          esac
        fi
        run_atomic_one "$iss_id" "$case_id" "$expected" "$src_path" "$tgt"
        IFS=','
      done
      IFS="$old_ifs"
      ;;

    evp_neg)
      res=$(check_omc_fail_closed "lean" "--emit-evp" "$src_path" "line")
      case "$res" in
        PASS:*) rec "$iss_id" "$case_id" "lean" "evp" "reject(lineN)" "$res" "PASS" ;;
        *) rec "$iss_id" "$case_id" "lean" "evp" "reject(lineN)" "$res" "FAIL" ;;
      esac
      ;;

    evp_pos)
      evp_out="$TMP/${case_id}.evp"
      ov2_out="$TMP/${case_id}.omev2"
      rm -f "$evp_out" "$ov2_out"
      erc=0
      OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode lean --emit-evp --out "$evp_out" < "$src_path" > "$TMP/evp.out" 2> "$TMP/evp.err" || erc=$?
      if [ "$erc" -ne 0 ] || [ ! -s "$evp_out" ]; then
        rec "$iss_id" "$case_id" "lean" "evp" "kernel_pass" "EMIT_ERR($erc)" "FAIL"
      elif [ -z "$EV_STORE" ] || [ -z "$EV_KERN" ]; then
        rec "$iss_id" "$case_id" "lean" "evp" "kernel_pass" "SKIP_TOOL" "SKIP_TOOL"
      else
        src_a=0
        timeout "$RUN_TIMEOUT" "$EV_STORE" author "$evp_out" "$ov2_out" >/dev/null 2>"$TMP/evs.err" || src_a=$?
        if [ "$src_a" -ne 0 ]; then
          rec "$iss_id" "$case_id" "lean" "evp" "kernel_pass" "STORE_ERR($src_a)" "FAIL"
        else
          krc=0
          timeout "$RUN_TIMEOUT" "$EV_KERN" --verify-v2 "$ov2_out" --no-axioms > "$TMP/evk.out" 2>&1 || krc=$?
          if [ "$krc" -eq 0 ] && grep -q 'OMEV02_KERNEL_V2_PASS' "$TMP/evk.out"; then
            rec "$iss_id" "$case_id" "lean" "evp" "kernel_pass" "PASS" "PASS"
          else
            rec "$iss_id" "$case_id" "lean" "evp" "kernel_pass" "KERNEL_ERR($krc)" "FAIL"
          fi
        fi
      fi
      ;;

    *)
      rec "$iss_id" "$case_id" "$lang" "-" "known_kind" "BAD_KIND($kind)" "FAIL"
      ;;
  esac
done < "$MANIFEST"

run_fuzz_suite() {
  f_src="$ROOT/seed/uncol/diff_pipeline/diff_fuzz.om"
  f_bin="$TMP/diff_fuzz"
  f_dir="$TMP/fuzz_cases"
  mkdir -p "$f_dir"
  if ! timeout 120 "$GEN_OMC" --target "$GEN_TGT" --out "$f_bin" < "$f_src" 2>"$TMP/fuzz_build.err"; then
    echo "DIFF_PIPELINE FAIL could not compile diff_fuzz.om:" >&2
    cat "$TMP/fuzz_build.err" >&2
    FUZZ_FAIL=$((FUZZ_FAIL + 1))
    return 0
  fi
  chmod 755 "$f_bin"
  f_msg=$(timeout 120 "$f_bin" "$f_dir" "$FUZZ_SEED" "$FUZZ_COUNT" 2>&1) || {
    echo "DIFF_PIPELINE FAIL diff_fuzz execution failed: $f_msg" >&2
    FUZZ_FAIL=$((FUZZ_FAIL + 1))
    return 0
  }
  echo "$f_msg"
  f_man="$f_dir/fuzz_manifest.tsv"
  [ -s "$f_man" ] || { FUZZ_FAIL=$((FUZZ_FAIL + 1)); return 0; }
  if [ "$STRICT" -eq 1 ] && ! awk -F '\t' -v requested="$FUZZ_COUNT" '
    NF != 6 || $1 == "" || seen[$1]++ { bad=1 }
    END { exit (bad || NR != requested) }
  ' "$f_man"; then
    echo "DIFF_PIPELINE FAIL expected $FUZZ_COUNT distinct fuzz cases" >&2
    FUZZ_FAIL=$((FUZZ_FAIL + 1))
    return 0
  fi

  while IFS="$TAB" read -r fid flang fkind fmode ftgt ffile; do
    [ -n "$fid" ] || continue
    fp="$f_dir/$ffile"
    [ -f "$fp" ] || {
      printf '%s\t%s\t%s\t%s\t%s\tsrc_exists\tMISSING\tFAIL\n' "$fid" "$flang" "$fkind" "$fmode" "$ftgt" >> "$FUZZ_TSV"
      FUZZ_FAIL=$((FUZZ_FAIL + 1))
      continue
    }
    case "$fkind" in
      diff)
        fref=$(run_ref "$flang" "$fp" "exec" "$fid")
        if [ "$fref" = "SKIP_TOOL" ]; then
          printf '%s\t%s\t%s\t%s\t%s\tref\tSKIP_TOOL\tSKIP_TOOL\n' "$fid" "$flang" "$fkind" "$fmode" "$ftgt" >> "$FUZZ_TSV"
          FUZZ_SKIP=$((FUZZ_SKIP + 1))
          continue
        fi
        if [ "$fref" = "REF_COMPILE_ERR" ] || [ "$fref" = "REF_LEAN_ERR" ] || [ "$fref" = "REF_RUNTIME_ERR" ]; then
          printf '%s\t%s\t%s\t%s\t%s\tvalid_ref\t%s\tFAIL\n' "$fid" "$flang" "$fkind" "$fmode" "$ftgt" "$fref" >> "$FUZZ_TSV"
          FUZZ_FAIL=$((FUZZ_FAIL + 1))
          continue
        fi
        fout="$TMP/${fid}.bin"
        rm -f "$fout"
        fc=0
        OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode "$fmode" --target "$ftgt" --out "$fout" < "$fp" > "$TMP/f.stdout" 2> "$TMP/f.stderr" || fc=$?
        fso=$(wc -c < "$TMP/f.stdout" | tr -d ' ')
        if [ "$fc" -ne 0 ]; then
          fdiag=$(head -n 1 "$TMP/f.stderr" | tr '\t\r\n' '   ')
          printf '%s\t%s\t%s\t%s\t%s\t%s\tCOMPILE_ERR(%s):%s\tFAIL\n' "$fid" "$flang" "$fkind" "$fmode" "$ftgt" "$fref" "$fc" "$fdiag" >> "$FUZZ_TSV"
          FUZZ_FAIL=$((FUZZ_FAIL + 1))
        elif [ "$fso" -ne 0 ] || ! validate_artifact "$ftgt" "$fout"; then
          printf '%s\t%s\t%s\t%s\t%s\t%s\tBAD_ARTIFACT(sout=%s)\tFAIL\n' "$fid" "$flang" "$fkind" "$fmode" "$ftgt" "$fref" "$fso" >> "$FUZZ_TSV"
          FUZZ_FAIL=$((FUZZ_FAIL + 1))
        else
          fgot=$(exec_target "$ftgt" "$fout")
          if [ "$fgot" = "SKIP_TOOL" ]; then
            printf '%s\t%s\t%s\t%s\t%s\t%s\tSKIP_TOOL\tSKIP_TOOL\n' "$fid" "$flang" "$fkind" "$fmode" "$ftgt" "$fref" >> "$FUZZ_TSV"
            FUZZ_SKIP=$((FUZZ_SKIP + 1))
          elif [ "$fgot" = "$fref" ]; then
            printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\tPASS\n' "$fid" "$flang" "$fkind" "$fmode" "$ftgt" "$fref" "$fgot" >> "$FUZZ_TSV"
            FUZZ_PASS=$((FUZZ_PASS + 1))
          else
            printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\tFAIL\n' "$fid" "$flang" "$fkind" "$fmode" "$ftgt" "$fref" "$fgot" >> "$FUZZ_TSV"
            FUZZ_FAIL=$((FUZZ_FAIL + 1))
          fi
        fi
        ;;
      crash|crash_evp)
        csent="$TMP/fuzz_sentinel"
        printf 'prior-sentinel-bytes' > "$csent"
        chmod 751 "$csent"
        cs0=$(sha256sum "$csent" | awk '{print $1}')
        cm0=$(stat -c '%a' "$csent")
        cc=0
        if [ "$fkind" = "crash_evp" ]; then
          OMC_DIAGNOSTICS=1 timeout 10 "$OMC" --mode lean --emit-evp --out "$csent" < "$fp" > "$TMP/fc.out" 2> "$TMP/fc.err" || cc=$?
        else
          OMC_DIAGNOSTICS=1 timeout 10 "$OMC" --mode "$fmode" --target "$ftgt" --out "$csent" < "$fp" > "$TMP/fc.out" 2> "$TMP/fc.err" || cc=$?
        fi
        cs1=$(sha256sum "$csent" 2>/dev/null | awk '{print $1}' || echo "MISSING")
        cm1=$(stat -c '%a' "$csent" 2>/dev/null || echo "MISSING")
        cso=$(wc -c < "$TMP/fc.out" | tr -d ' ')
        if [ "$cc" -eq 124 ]; then
          printf '%s\t%s\t%s\t%s\t%s\tno_crash\tTIMEOUT\tFAIL\n' "$fid" "$flang" "$fkind" "$fmode" "$ftgt" >> "$FUZZ_TSV"
          FUZZ_FAIL=$((FUZZ_FAIL + 1))
        elif [ "$cc" -ge 100 ]; then
          printf '%s\t%s\t%s\t%s\t%s\tno_crash\tCRASH_OR_TRAP(%s)\tFAIL\n' "$fid" "$flang" "$fkind" "$fmode" "$ftgt" "$cc" >> "$FUZZ_TSV"
          FUZZ_FAIL=$((FUZZ_FAIL + 1))
        elif [ "$cso" -ne 0 ]; then
          printf '%s\t%s\t%s\t%s\t%s\tno_crash\tSTDOUT_LEAK(%s)\tFAIL\n' "$fid" "$flang" "$fkind" "$fmode" "$ftgt" "$cso" >> "$FUZZ_TSV"
          FUZZ_FAIL=$((FUZZ_FAIL + 1))
        elif [ "$fkind" = "crash_evp" ] && [ "$cc" -eq 0 ]; then
          printf '%s\t%s\t%s\t%s\t%s\treject_evp\tACCEPTED_0\tFAIL\n' "$fid" "$flang" "$fkind" "$fmode" "$ftgt" >> "$FUZZ_TSV"
          FUZZ_FAIL=$((FUZZ_FAIL + 1))
        elif [ "$cc" -ne 0 ] && { [ "$cs1" != "$cs0" ] || [ "$cm1" != "$cm0" ]; }; then
          printf '%s\t%s\t%s\t%s\t%s\tno_crash\tOUT_CLOBBERED(rc=%s)\tFAIL\n' "$fid" "$flang" "$fkind" "$fmode" "$ftgt" "$cc" >> "$FUZZ_TSV"
          FUZZ_FAIL=$((FUZZ_FAIL + 1))
        else
          printf '%s\t%s\t%s\t%s\t%s\tno_crash\trc=%s\tPASS\n' "$fid" "$flang" "$fkind" "$fmode" "$ftgt" "$cc" >> "$FUZZ_TSV"
          FUZZ_PASS=$((FUZZ_PASS + 1))
        fi
        ;;
    esac
  done < "$f_man"
}

emit_sarif() {
  awk -F '\t' '
    function esc(s) {
      gsub(/\\/, "\\\\", s)
      gsub(/"/, "\\\"", s)
      gsub(/\t/, " ", s)
      gsub(/\r/, "", s)
      gsub(/\n/, " ", s)
      return s
    }
    BEGIN {
      print "{"
      print "  \"version\": \"2.1.0\","
      print "  \"$schema\": \"https://json.schemastore.org/sarif-2.1.0.json\","
      print "  \"runs\": [{"
      print "    \"tool\": { \"driver\": { \"name\": \"omega-uncol-diff-pipeline\", \"version\": \"2.0.1\" } },"
      print "    \"results\": ["
      n = 0
    }
    FILENAME == ARGV[1] && FNR > 1 && $7 == "FAIL" {
      if (n++ > 0) print ","
      printf "      { \"ruleId\": \"omega/issue-%s\", \"level\": \"error\", \"message\": { \"text\": \"%s\" }, \"locations\": [{ \"physicalLocation\": { \"artifactLocation\": { \"uri\": \"seed/uncol/diff_pipeline/cases/%s\" } } }] }",
        esc($1), esc("case=" $2 " lang=" $3 " target=" $4 " expected=" $5 " actual=" $6), esc($2)
    }
    FILENAME == ARGV[2] && FNR > 1 && $8 == "FAIL" {
      if (n++ > 0) print ","
      printf "      { \"ruleId\": \"omega/fuzz-%s\", \"level\": \"error\", \"message\": { \"text\": \"%s\" }, \"locations\": [{ \"physicalLocation\": { \"artifactLocation\": { \"uri\": \"seed/uncol/diff_pipeline/fuzz/%s\" } } }] }",
        esc($3), esc("fuzz=" $1 " lang=" $2 " mode=" $4 " target=" $5 " expected=" $6 " actual=" $7), esc($1)
    }
    END {
      if (n > 0) print ""
      print "    ]"
      print "  }]"
      print "}"
    }
  ' "$RESULTS_TSV" "$FUZZ_TSV" > "$SARIF_JSON"
}

check_zdb03_targets() {
  # ZDB-03 (#203): raw binary OSC1IR recursion consistency across targets
  z3_src="$TMP/zdb03_fib.c"
  z3_ir="$TMP/zdb03_fib.ir"
  printf '#include <stdint.h>\nuint64_t fib(uint64_t n){if(n<=1){return n;}return fib(n-1)+fib(n-2);}\nint main(void){return (int)(fib(10)&255);}\n' > "$z3_src"
  z3_emit=0
  OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode c --emit-ir --out "$z3_ir" < "$z3_src" >/dev/null 2>"$TMP/z3.err" || z3_emit=$?
  if [ "$z3_emit" -ne 0 ] || [ ! -s "$z3_ir" ]; then
    rec "203" "zdb03_raw_ir_emit" "c" "emit-ir" "ir_or_consistent" "EMIT_ERR($z3_emit)" "FAIL"
  elif [ "$(od -An -tx1 -N 4 "$z3_ir" | tr -d ' \n')" != "4f534331" ]; then
    rec "203" "zdb03_raw_ir_magic" "c" "emit-ir" "OSC1" "BAD_MAGIC" "FAIL"
  else
    z3_states=""
    z3_status=PASS
    z3_first=""
    for zt do
      zrc=0
      OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --target "$zt" --out "$TMP/z3_$zt" < "$z3_ir" >/dev/null 2>"$TMP/z3_$zt.err" || zrc=$?
      if [ "$zrc" -eq 0 ] && validate_artifact "$zt" "$TMP/z3_$zt"; then
        z3_state=0
      elif [ ! -e "$TMP/z3_$zt" ] && [ -s "$TMP/z3_$zt.err" ]; then
        # A timeout, crash or unrelated compiler error is not a recursion refusal.
        case "$zt:$zrc" in
          a64linux:11|x86linux:11) z3_diag="oir refused" ;;
          rv64:26) z3_diag="rv64: INVALID" ;;
          wasm:26) z3_diag="irwasm: INVALID" ;;
          *) z3_diag="" ;;
        esac
        if [ -n "$z3_diag" ] && grep -Fq "$z3_diag" "$TMP/z3_$zt.err"; then
          z3_state=R
        else
          z3_state="ERR($zrc)"
          z3_status=FAIL
        fi
      else
        z3_state="BAD_OUTPUT($zrc)"
        z3_status=FAIL
      fi
      if [ -z "$z3_first" ]; then z3_first="$z3_state"; fi
      if [ "$z3_state" != "$z3_first" ]; then z3_status=FAIL; fi
      z3_states="${z3_states}${z3_state},"
    done
    rec "203" "zdb03_raw_ir_rec_parity" "ir" "$z_targets" "consistent(0|R)" "$z3_states" "$z3_status"
  fi
}

run_zdb_cli_checks() {
  # Keep the same canonical order for the result label and both parity rows.
  set --
  z_targets=""
  for zt in a64linux x86linux rv64 wasm; do
    if target_allowed "$zt"; then
      set -- "$@" "$zt"
      z_targets="${z_targets:+$z_targets,}$zt"
    fi
  done
  if [ "$#" -eq 4 ]; then z_targets=all4; fi
  if [ "$#" -gt 0 ]; then check_zdb03_targets "$@"; fi

  # ZDB-09 (#209): symlink --out must preserve target bytes + mode on failed compile
  z9_tgt="$TMP/zdb09_target"
  z9_lnk="$TMP/zdb09_link"
  z9_src="$TMP/zdb09_bad.c"
  rm -f "$z9_tgt" "$z9_lnk"
  printf 'symlink-sentinel-data' > "$z9_tgt"
  chmod 751 "$z9_tgt"
  ln -s "$z9_tgt" "$z9_lnk"
  printf 'int main(void){return banana;}\n' > "$z9_src"
  z9_sum0=$(sha256sum "$z9_tgt" | awk '{print $1}')
  z9_mod0=$(stat -c '%a' "$z9_tgt")
  z9_rc=0
  OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode c --target x86linux --out "$z9_lnk" < "$z9_src" > "$TMP/z9.out" 2>"$TMP/z9.err" || z9_rc=$?
  z9_sum1=$(sha256sum "$z9_tgt" 2>/dev/null | awk '{print $1}' || echo "MISSING")
  z9_mod1=$(stat -c '%a' "$z9_tgt" 2>/dev/null || echo "MISSING")
  z9_so=$(wc -c < "$TMP/z9.out" | tr -d ' ')
  if [ "$z9_rc" -ne 0 ] && [ "$z9_so" -eq 0 ] && [ "$z9_sum1" = "$z9_sum0" ] && [ "$z9_mod1" = "$z9_mod0" ]; then
    rec "209" "zdb09_symlink_out_preserve" "c" "x86linux" "preserved" "rc=$z9_rc" "PASS"
  else
    rec "209" "zdb09_symlink_out_preserve" "c" "x86linux" "preserved" "rc=$z9_rc,same=$([ "$z9_sum1" = "$z9_sum0" ] && echo 1 || echo 0),mode=$z9_mod1,sout=$z9_so" "FAIL"
  fi

  # ZDB-10 (#210): diagnostic line number consistency across targets
  z10_src="$TMP/zdb10_err.om"
  printf 'fn main to int\nret unknown_sym\nend\n' > "$z10_src"
  z10_lines=""
  z10_status=PASS
  for zt do
    z10_rc=0
    OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --target "$zt" --out "$TMP/z10_$zt" < "$z10_src" >/dev/null 2>"$TMP/z10_$zt.err" || z10_rc=$?
    zln=$(sed -n 's/.*line \([0-9][0-9]*\):.*/\1/p' "$TMP/z10_$zt.err" | head -n 1)
    [ -n "$zln" ] || zln="NONE"
    if [ "$zln" != 2 ] || [ "$z10_rc" -ne 3 ] || [ -e "$TMP/z10_$zt" ]; then
      z10_status=FAIL
      zln="$zln(rc=$z10_rc)"
    fi
    z10_lines="${z10_lines}${zt}:${zln},"
  done
  if [ "$#" -gt 0 ]; then
    rec "210" "zdb10_errline_parity" "om" "$z_targets" "line2_all" "$z10_lines" "$z10_status"
  fi

  # ZDB-11 (#211): --sem-id distinguishes uint64_t main vs int main returning -1
  z11_u="$TMP/zdb11_u.c"
  z11_i="$TMP/zdb11_i.c"
  printf '#include <stdint.h>\nuint64_t main(void){return (uint64_t)-1;}\n' > "$z11_u"
  printf 'int main(void){return -1;}\n' > "$z11_i"
  z11_su=$(OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode c --sem-id < "$z11_u" 2>/dev/null | awk 'NF{l=$0} END{print l}')
  z11_si=$(OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --mode c --sem-id < "$z11_i" 2>/dev/null | awk 'NF{l=$0} END{print l}')
  if [ -n "$z11_su" ] && [ -n "$z11_si" ] && [ "$z11_su" != "$z11_si" ]; then
    rec "211" "zdb11_semid_u64_vs_i32_neg1" "c" "sem-id" "distinct" "distinct" "PASS"
  else
    rec "211" "zdb11_semid_u64_vs_i32_neg1" "c" "sem-id" "distinct" "same_or_empty" "FAIL"
  fi

  # ZDB-12 (#212): --disasm sm121 on invalid bytes emits empty stdout and nonzero stderr
  z12_in="$TMP/zdb12_rand.bin"
  printf '\377\001\252\125\377\002\253\126\377\003\254\127\377\004\255\130' > "$z12_in"
  z12_rc=0
  OMC_DIAGNOSTICS=1 timeout "$RUN_TIMEOUT" "$OMC" --disasm sm121 < "$z12_in" > "$TMP/z12.out" 2>"$TMP/z12.err" || z12_rc=$?
  z12_so=$(wc -c < "$TMP/z12.out" | tr -d ' ')
  z12_se=$(wc -c < "$TMP/z12.err" | tr -d ' ')
  if [ "$z12_rc" -ne 0 ] && [ "$z12_so" -eq 0 ] && [ "$z12_se" -gt 0 ]; then
    rec "212" "zdb12_disasm_bad_input" "sm121" "disasm" "rc!=0,sout=0,serr>0" "rc=$z12_rc" "PASS"
  else
    rec "212" "zdb12_disasm_bad_input" "sm121" "disasm" "rc!=0,sout=0,serr>0" "rc=$z12_rc,sout=$z12_so,serr=$z12_se" "FAIL"
  fi
}

if [ "$FUZZ_ONLY" -eq 0 ] && { [ "$SUITE" = "all" ] || [ "$SUITE" = "issue" ]; }; then
  run_zdb_cli_checks
fi

if [ "$FUZZ_COUNT" -gt 0 ]; then
  run_fuzz_suite
fi

# Build per-issue summary table
printf 'issue_id\tpass\tfail\tskip_tool\tverdict\n' > "$SUMMARY_TSV"
awk -F '\t' '
  NR==1 { next }
  {
    id=$1
    if (!(id in seen)) { order[++n]=id; seen[id]=1 }
    if ($7=="PASS") p[id]++
    else if ($7=="FAIL") f[id]++
    else if ($7=="SKIP_TOOL") s[id]++
  }
  END {
    for (i=1; i<=n; i++) {
      id=order[i]
      v = (f[id]>0) ? "FAIL" : ((p[id]>0) ? "PASS" : "SKIP_TOOL")
      printf "%s\t%d\t%d\t%d\t%s\n", id, p[id]+0, f[id]+0, s[id]+0, v
    }
  }
' "$RESULTS_TSV" | sort -t "$TAB" -k1,1n >> "$SUMMARY_TSV"

emit_sarif

{
  printf 'UNCOL DIFF PIPELINE suite=%s omc=%s\n' "$SUITE" "$OMC"
  printf 'totals: PASS=%d FAIL=%d SKIP_TOOL=%d\n' "$PASS_TOTAL" "$FAIL_TOTAL" "$SKIP_TOTAL"
  if [ "$FUZZ_COUNT" -gt 0 ]; then
    printf 'fuzz: seed=%s count=%d PASS=%d FAIL=%d SKIP_TOOL=%d\n' "$FUZZ_SEED" "$FUZZ_COUNT" "$FUZZ_PASS" "$FUZZ_FAIL" "$FUZZ_SKIP"
  fi
  printf '%-8s %6s %6s %10s  %s\n' 'ISSUE' 'PASS' 'FAIL' 'SKIP_TOOL' 'VERDICT'
  awk -F '\t' 'NR>1 { printf "%-8s %6d %6d %10d  %s\n", "#"$1, $2, $3, $4, $5 }' "$SUMMARY_TSV"
} | tee "$SUMMARY_TXT"

if [ "$STRICT" -eq 1 ]; then
  if [ "$FUZZ_COUNT" -gt 0 ] && { [ "$FUZZ_PASS" -ne "$FUZZ_COUNT" ] || [ "$FUZZ_SKIP" -ne 0 ]; }; then
    echo "DIFF_PIPELINE FAIL incomplete fuzz coverage: requested=$FUZZ_COUNT passed=$FUZZ_PASS skipped=$FUZZ_SKIP failed=$FUZZ_FAIL" >&2
    exit 1
  fi
  if [ "$FAIL_TOTAL" -ne 0 ] || [ "$FUZZ_FAIL" -ne 0 ]; then
    exit 1
  fi
fi
exit 0
