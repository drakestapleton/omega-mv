#!/usr/bin/env bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
#
# seed/omc/test-release-strict-mutants.sh -- Rule 24 mutation self-check for gate-release-strict.sh.
# Runs:
#   1. Positive qualification of candidate seed/out/omc (strict Omega 2.0 mode REQUIRED by default;
#      explicit --allow-pre-m8 required for historical pre-M8 baselines, with zero silent downgrade
#      on probe errors or timeouts), including clean MIT dir positive audit, Crucible 64 MiB,
#      receipts, Gate 6 monotonic XID + active CLAIM checks, and scorer/probe self-checks.
#   2. 47 deliberate mutants in strict Omega 2.0 mode (41 when --allow-pre-m8 is explicitly passed
#      on a pre-UNCOL baseline), proving every critical invariant in gate-release-strict.sh fails
#      closed with exact rc == 1 and an anchored STRICT_GATE FAIL diagnostic:
#        M01 corrupt_wasm_magic           (Gate 1B WASM magic/version header check)
#        M02 corrupt_wasm_body_node       (Gate 1B node WebAssembly.validate/Instance check)
#        M03 corrupt_cubin                (Gate 1C EM_CUDA cubin header check)
#        M04 bad_chips_silent_fallback    (Gate 3 N04 explicit bad --chips refusal)
#        M05 forged_om3c01_cert           (Gate 1B OM3C01 verification)
#        M06 tampered_omc_sha256          (Gate 5B SHA-256 manifest enforcement)
#        M07 leaked_personal_path         (Gate 4B hardcoded personal path refusal)
#        M08 leaked_license_in_mit_dir    (Gate 4A monorepo license MIT leak refusal)
#        M09 negative_copy_in_mit_readme  (Gate 3 N14 positive-copy enforcement)
#        M10 inspector_hazard_gpu_spark   (Gate 4D omega-inspector --strict enforcement)
#        M11 oversized_omc_over_16mib     (Gate 5A 16 MiB binary ceiling enforcement)
#        M12 xid_rotation_masked_new_xid  (Gate 6E monotonic timestamp catches +1 new / -1 rotated)
#        M13 xid_empty_untimestamped      (Gate 6B/6E fail-closed on empty/untimestamped dmesg)
#        M14 secret_private_key_gpu_spark (Gate 4C grep -E -e catches private key header)
#        M15 scanner_error_unreadable     (Gate 4B/4C fail-closed on grep scanner error rc=2)
#        M16 refuse_crash_139             (Gate 3 expect_refuse rejects crash/timeout >= 124)
#        M17 xid_clock_regression         (Gate 6E monotonic clock continuity check)
#        M18 xid_equal_ts_appended        (Gate 6E equal-timestamp XID multiplicity check)
#        M19 board_lease_released         (Gate 6A rejects RELEASE / missing active CLAIM)
#        M20 board_lease_foreign_pid      (Gate 6A rejects foreign-owner CLAIM preemption)
#        M21 shared_lib_missing_export    (Gate 1D verify_shared_lib rejects missing GLOBAL FUNC)
#        M22 tampered_x86_sha256          (Gate 2A cross-host x86-64 SHA-256 enforcement)
#        M23 board_lease_wrong_dev_mask   (Gate 6A rejects board_ref=gpu with dev_mask!=1)
#        M24 board_lease_future_ts        (Gate 6A rejects future CLAIM timestamp ts > now)
#        M25 board_lease_foreign_holder   (Gate 6A rejects foreign PID even when holder matches)
#        M26 board_lease_pid_wrong_holder (Gate 6A enforces cumulative PID + holder constraints)
#        M27 find_traversal_error_gate4   (Gate 4A/4C fail-closed on find traversal error)
#        M28 extra_unknown_app_in_catalog (Gate 1D rejects 35th unexpected app in strict 34-app catalog)
#        M29 uncol_diverged_semid         (Gate 1B 11-way UNCOL SEMANTIC_ID equivalence, Wave 3)
#        M30 lean_sorry_accepted          (Gate 3 N16a Lean sorry exact refusal rc=61, Wave 3)
#        M31 bad_lang_spec_accepted       (Gate 3 N17a missing --lang-spec exact refusal rc=61, Wave 3)
#        M32 sort_failure_gate4d          (Gate 4D fail-closed when sort fails)
#        M33 malformed_catalog_short      (Gate 1D rejects single-char app entry 'x')
#        M34 malformed_catalog_upper      (Gate 1D rejects uppercase app entry 'NEW-APP')
#        M35 lean_missing_theorem         (Gate 1B rejects missing user theorem in Lean .evp, Wave 3)
#        M36 cuda_hardcoded_kernel        (Gate 1B rejects hardcoded CUDA cubin ignoring - vs +, Wave 3)
#        M37 omev2_wildcard_dot_name      (Gate 1B compiled OMEV02 checker rejects UserXtwo_plus_three)
#        M38 omev2_unrelated_prop_sub     (Gate 1B compiled OMEV02 checker rejects substituted proposition)
#        M39 cuda_signed_guard_collapsed  (Gate 1B rejects signed int n collapsing to unsigned uint32_t n)
#        M40 cmp_missing_file_error       (Gate 1B assert_files_differ fails on missing file, never treats rc=2 as different)
#        M41 cmp_tool_error_rc2           (Gate 1B assert_files_differ fails on cmp tool error rc=2)
#        M42 cmp_identical_files          (Gate 1B assert_files_differ rejects identical files rc=0)
#        M43 cmp_absent_work_identical    (Gate 1B assert_files_differ immune to absent WORK failed-log-open)
#        M44 cmp_rc1_unexpected_stderr    (Gate 1B assert_files_differ rejects cmp rc=1 with unexpected diagnostic)
#        M45 cmp_rc1_newline_only_stderr  (Gate 1B assert_files_differ rejects cmp rc=1 with newline-only stderr)
#        M46 cmp_rc1_nul_only_stderr      (Gate 1B assert_files_differ rejects cmp rc=1 with NUL-byte stderr)
#        M47 grep_rc1_newline_only_stderr (Gate 3/4 scan_grep_zero rejects grep rc=1 with newline-only stderr)
#
# Usage:
#   bash seed/omc/test-release-strict-mutants.sh [--allow-pre-m8] [path/to/omc]
set -euo pipefail

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
REPO_ROOT="$(CDPATH='' cd -- "$SCRIPT_DIR/../.." && pwd)"
GATE="$SCRIPT_DIR/gate-release-strict.sh"

ALLOW_PRE_M8=0
OMC=""
while [ $# -gt 0 ]; do
  case "$1" in
    --allow-pre-m8)
      ALLOW_PRE_M8=1; shift ;;
    -h|--help)
      sed -n '2,68p' "$0"
      exit 0 ;;
    -*)
      echo "STRICT_MUTANTS FAIL unknown option: $1" >&2
      exit 2 ;;
    *)
      if [ -z "$OMC" ]; then
        OMC="$1"; shift
      else
        echo "STRICT_MUTANTS FAIL unexpected extra argument: $1" >&2
        exit 2
      fi ;;
  esac
done

[ -n "$OMC" ] || OMC="$REPO_ROOT/seed/out/omc"
case "$OMC" in
  /*) ;;
  *) OMC="$PWD/$OMC" ;;
esac
[ -x "$OMC" ] || { echo "STRICT_MUTANTS FAIL missing executable omc: $OMC" >&2; exit 2; }
[ -x "$GATE" ] || { echo "STRICT_MUTANTS FAIL missing executable gate: $GATE" >&2; exit 2; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/omc-strict-mutants.XXXXXX")"
FOREIGN_PID=""
cleanup_mut() {
  if [ -n "$FOREIGN_PID" ]; then
    kill "$FOREIGN_PID" 2>/dev/null || true
    wait "$FOREIGN_PID" 2>/dev/null || true
  fi
  chmod -R u+rwx "$WORK" 2>/dev/null || true
  rm -rf "$WORK"
}
trap cleanup_mut EXIT INT TERM

probe_omc_capability() {
  # Fail-closed capability probe for candidate $OMC:
  #   - Always fails on timeout (rc=124), exec/tool failure (126/127), signal/crash (>=128),
  #     or rc=0 with empty output.
  #   - In default strict Omega 2.0 mode (ALLOW_PRE_M8=0), ANY non-zero status fails immediately
  #     with zero silent downgrade.
  #   - Only under explicit --allow-pre-m8 may a clean unsupported-flag refusal (rc=2 or rc=16)
  #     mark a legacy capability absent (PROBE_OK=0).
  local label="$1"
  shift
  PROBE_OK=0
  local pout="" prc=0
  pout="$(timeout --kill-after=10s 30s "$OMC" "$@" 2>&1)" || prc=$?
  if [ "$prc" -eq 0 ]; then
    if [ -z "$pout" ]; then
      echo "STRICT_MUTANTS FAIL probe ${label} returned rc=0 with empty output" >&2
      exit 1
    fi
    PROBE_OK=1
    return 0
  fi
  if [ "$prc" -eq 124 ]; then
    echo "STRICT_MUTANTS FAIL probe ${label} timed out (rc=124)" >&2
    exit 1
  fi
  if [ "$prc" -eq 126 ] || [ "$prc" -eq 127 ] || [ "$prc" -ge 128 ]; then
    echo "STRICT_MUTANTS FAIL probe ${label} crashed or failed to execute (rc=${prc})" >&2
    exit 1
  fi
  if [ "$ALLOW_PRE_M8" -eq 0 ]; then
    echo "STRICT_MUTANTS FAIL probe ${label} failed in strict Omega 2.0 mode (rc=${prc}; pass --allow-pre-m8 only for historical pre-M8 baselines)" >&2
    exit 1
  fi
  if [ "$prc" -eq 2 ] || [ "$prc" -eq 16 ]; then
    PROBE_OK=0
    return 0
  fi
  echo "STRICT_MUTANTS FAIL probe ${label} returned unexpected error rc=${prc} under --allow-pre-m8" >&2
  exit 1
}

probe_omc_capability "--build-app list" --build-app list
IS_M8="$PROBE_OK"
probe_omc_capability "--print-langs" --print-langs
IS_UNCOL="$PROBE_OK"

BASE_FLAGS=()
if [ "$ALLOW_PRE_M8" -eq 0 ]; then
  QUAL_SCOPE="strict-omega-2.0"
  WANT_RECEIPT_MODE="strict-omega-2.0"
  EXPECTED_MUTANTS=47
else
  BASE_FLAGS=(--allow-pre-m8 --min-apps 0)
  QUAL_SCOPE="compat-pre-m8(m8=${IS_M8},uncol=${IS_UNCOL})"
  WANT_RECEIPT_MODE="compat-pre-m8"
  if [ "$IS_UNCOL" -eq 1 ]; then
    EXPECTED_MUTANTS=47
  else
    EXPECTED_MUTANTS=41
  fi
fi

# Build a clean MIT shadow directory for Gate 4A positive check and MIT mutants.
make_clean_mit_dir() {
  local dst="$1"
  rm -rf "$dst"
  mkdir -p "$dst/seed"
  cat <<'EOF' > "$dst/LICENSE"
MIT License

Copyright (c) 2026 Drake Stapleton

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software.
EOF
  cat <<'EOF' > "$dst/README.md"
# Omega Compiler (Standalone MIT)

Pure Seeded Omega compiler built directly from a 408-byte seed.
EOF
}

# Build a fast shadow repo root (symlinks for immutable heavy dirs, writable gpu/spark/).
make_shadow_repo() {
  local dst="$1"
  rm -rf "$dst"
  mkdir -p "$dst/gpu/spark"
  for item in "$REPO_ROOT"/*; do
    local bn
    bn="$(basename "$item")"
    case "$bn" in
      gpu|build) ;;
      *) ln -s "$item" "$dst/$bn" ;;
    esac
  done
  if [ -d "$REPO_ROOT/gpu" ]; then
    for gitem in "$REPO_ROOT/gpu"/*; do
      local gbn
      gbn="$(basename "$gitem")"
      if [ "$gbn" != "spark" ]; then
        ln -s "$gitem" "$dst/gpu/$gbn"
      fi
    done
  fi
  # Add a valid, inspector-clean Pure Seeded OM-2 unit under gpu/spark/
  cat <<'EOF' > "$dst/gpu/spark/clean_unit.om"
note SPDX-License-Identifier: MIT
note Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
om2
fn main to int
  ret 0
end
EOF
}

# ---------------------------------------------------------------------------
# 1. Positive checks
# ---------------------------------------------------------------------------
echo "=== [Positive 1/5] Candidate omc qualification (scope=${QUAL_SCOPE}) ==="
make_clean_mit_dir "$WORK/mit_clean"
BASE_OMC_FLAG=()
if [ -x "$REPO_ROOT/seed/out/omc" ]; then
  BASE_OMC_FLAG=(--base-omc "$REPO_ROOT/seed/out/omc")
fi
timeout --kill-after=10s 180s bash "$GATE" \
  --omc "$OMC" \
  --mit-dir "$WORK/mit_clean" \
  --receipt-json "$WORK/pos_receipt.json" \
  --receipt-tsv "$WORK/pos_receipt.tsv" \
  "${BASE_OMC_FLAG[@]}" \
  "${BASE_FLAGS[@]}" \
  || { echo "STRICT_MUTANTS FAIL positive qualification failed" >&2; exit 1; }

[ -s "$WORK/pos_receipt.json" ] && [ -s "$WORK/pos_receipt.tsv" ] \
  || { echo "STRICT_MUTANTS FAIL missing receipt files" >&2; exit 1; }
grep -F -q '"verdict":"PASS"' "$WORK/pos_receipt.json" \
  || { echo "STRICT_MUTANTS FAIL receipt json missing PASS verdict" >&2; exit 1; }
grep -F -q "\"mode\":\"${WANT_RECEIPT_MODE}\"" "$WORK/pos_receipt.json" \
  || { echo "STRICT_MUTANTS FAIL receipt json mode mismatch (want ${WANT_RECEIPT_MODE})" >&2; exit 1; }
echo "PASS [positive] candidate omc + clean MIT dir + Crucible 64 MiB + receipts verified (mode=${WANT_RECEIPT_MODE})"

if [ "$ALLOW_PRE_M8" -eq 1 ] && { [ "$IS_M8" -eq 0 ] || [ "$IS_UNCOL" -eq 0 ]; }; then
  echo "=== [Positive 2/5] Default strict Omega 2.0 mode refuses pre-M8 baseline ==="
  sr_rc=0
  timeout --kill-after=10s 120s bash "$GATE" --omc "$OMC" --skip-crucible \
    > "$WORK/strict_refuse.out" 2>&1 || sr_rc=$?
  if [ "$sr_rc" -ne 1 ]; then
    echo "STRICT_MUTANTS FAIL default strict mode returned rc=${sr_rc} on pre-M8 baseline (want exact rc=1)" >&2
    tail -n 20 "$WORK/strict_refuse.out" >&2
    exit 1
  fi
  grep -Eq '^STRICT_GATE FAIL ' "$WORK/strict_refuse.out" \
    || { echo "STRICT_MUTANTS FAIL strict refusal missing anchored STRICT_GATE FAIL marker" >&2; exit 1; }
  echo "PASS [positive] default strict mode failed closed on pre-M8 baseline (rc=${sr_rc})"
elif [ "$ALLOW_PRE_M8" -eq 1 ]; then
  echo "PASS [positive] explicit --allow-pre-m8 compatibility mode verified (scope=${QUAL_SCOPE}; omit --allow-pre-m8 for release sign-off)"
else
  echo "PASS [positive] full strict Omega 2.0 mode verified directly (scope=${QUAL_SCOPE}, BASE_FLAGS=none)"
fi

echo "=== [Positive 3/5] Gate 6 monotonic XID parser tolerates head rotation & unchanged equal-ts multiplicity ==="
cat <<'EOF' > "$WORK/xid_before_rot.log"
[119001.100000] NVRM: Xid (PCI:000f:01:00): 13, historical old event 1
[119002.200000] NVRM: Xid (PCI:000f:01:00): 13, historical old event 2
[269100.345690] NVRM: Xid (PCI:000f:01:00): 31, historical old event 3
[343740.045690] NVRM: Xid (PCI:000f:01:00): 13, baseline boundary event
EOF
cat <<'EOF' > "$WORK/xid_after_rot_clean.log"
[269100.345690] NVRM: Xid (PCI:000f:01:00): 31, historical old event 3
[343740.045690] NVRM: Xid (PCI:000f:01:00): 13, baseline boundary event
[343741.000100] kernel: normal non-xid line during gb10 run
EOF
xid_pos_out="$(timeout --kill-after=10s 30s bash "$GATE" --check-xid-logs "$WORK/xid_before_rot.log" "$WORK/xid_after_rot_clean.log" 2>&1)" \
  || { echo "STRICT_MUTANTS FAIL positive XID rotation check failed: $xid_pos_out" >&2; exit 1; }
printf '%s\n' "$xid_pos_out" | grep -F -q 'XID_CHECK_PASS xid_delta=0 baseline_ts=343740.045690 baseline_xids_at_ts=1' \
  || { echo "STRICT_MUTANTS FAIL unexpected XID positive output: $xid_pos_out" >&2; exit 1; }
echo "PASS [positive] Gate 6 monotonic XID check tolerates head rotation + unchanged boundary XID (XID_DELTA=0)"

echo "=== [Positive 4/5] Gate 6A active GPU CLAIM owned by executing lane ==="
NOW_EPOCH="$(date -u +%s)"
printf -- '- 2026-12-25T17:20:00Z CLAIM mode=exclusive dev_mask=1 pid=%s ttl=300 ts=%s board_ref=gpu holder=strict-mutants-test lane_job=test xid_delta=0\n' \
  "$$" "$NOW_EPOCH" > "$WORK/board_active.md"
board_pos_out="$(timeout --kill-after=10s 30s bash "$GATE" --check-board-lease "$WORK/board_active.md" 2>&1)" \
  || { echo "STRICT_MUTANTS FAIL positive board lease check failed: $board_pos_out" >&2; exit 1; }
printf '%s\n' "$board_pos_out" | grep -F -q 'BOARD_LEASE_CHECK_PASS' \
  || { echo "STRICT_MUTANTS FAIL unexpected board lease output: $board_pos_out" >&2; exit 1; }
board_pos_out2="$(GB10_LEASE_PID="$$" GB10_LEASE_HOLDER="strict-mutants-test" timeout --kill-after=10s 30s bash "$GATE" --check-board-lease "$WORK/board_active.md" 2>&1)" \
  || { echo "STRICT_MUTANTS FAIL cumulative positive board lease check failed: $board_pos_out2" >&2; exit 1; }
printf '%s\n' "$board_pos_out2" | grep -F -q 'BOARD_LEASE_CHECK_PASS' \
  || { echo "STRICT_MUTANTS FAIL unexpected cumulative board lease output: $board_pos_out2" >&2; exit 1; }
echo "PASS [positive] Gate 6A active GPU CLAIM accepted for executing lane (pid=$$, plain + cumulative PID/holder)"

# ---------------------------------------------------------------------------
# 2. Strict Mutant Scorer & Self-Check
# ---------------------------------------------------------------------------
KILLED=0
TOTAL=0

score_mutant_result() {
  # Fail-closed mutant scorer:
  #   - Requires exact gate rejection exit status rc == 1 (fail() in gate-release-strict.sh).
  #   - Classifies rc==0 (SURVIVED), rc==124 (TIMEOUT), rc==125/126 (EXEC_ERROR),
  #     rc==127 (MISSING_TOOL), rc>=128 (SIGNAL_CRASH), and any other rc!=1 separately.
  #   - Requires an anchored gate diagnostic line matching "^STRICT_GATE FAIL " containing
  #     the exact literal failure substring (zero regex wildcards or backslash escapes).
  local name="$1" want_substr="$2" rc="$3" log="$4"
  if [ "$rc" -eq 0 ]; then
    echo "STRICT_MUTANTS FAIL mutant ${name} SURVIVED (rc=0)" >&2
    tail -n 20 "$log" >&2 || true
    exit 1
  elif [ "$rc" -eq 124 ]; then
    echo "STRICT_MUTANTS FAIL mutant ${name} TIMEOUT (rc=124; not a valid kill)" >&2
    tail -n 20 "$log" >&2 || true
    exit 1
  elif [ "$rc" -eq 125 ] || [ "$rc" -eq 126 ]; then
    echo "STRICT_MUTANTS FAIL mutant ${name} EXEC_ERROR (rc=${rc}; not a valid kill)" >&2
    tail -n 20 "$log" >&2 || true
    exit 1
  elif [ "$rc" -eq 127 ]; then
    echo "STRICT_MUTANTS FAIL mutant ${name} MISSING_TOOL (rc=127; not a valid kill)" >&2
    tail -n 20 "$log" >&2 || true
    exit 1
  elif [ "$rc" -ge 128 ]; then
    echo "STRICT_MUTANTS FAIL mutant ${name} SIGNAL_CRASH (rc=${rc}, sig=$((rc - 128)); not a valid kill)" >&2
    tail -n 20 "$log" >&2 || true
    exit 1
  elif [ "$rc" -ne 1 ]; then
    echo "STRICT_MUTANTS FAIL mutant ${name} UNEXPECTED_STATUS (rc=${rc}, want exact rc=1)" >&2
    tail -n 20 "$log" >&2 || true
    exit 1
  fi
  local hit="" arc=0
  hit="$(MUT_WANT_SUBSTR="$want_substr" awk '
    BEGIN { want = ENVIRON["MUT_WANT_SUBSTR"] }
    /^STRICT_GATE FAIL / && index($0, want) > 0 { print; found = 1; exit 0 }
    END { exit(found ? 0 : 1) }
  ' "$log")" || arc=$?
  if [ "$arc" -ne 0 ] || [ -z "$hit" ]; then
    echo "STRICT_MUTANTS FAIL mutant ${name} missing anchored STRICT_GATE FAIL diagnostic (rc=${rc}, want '${want_substr}')" >&2
    tail -n 20 "$log" >&2 || true
    exit 1
  fi
  KILLED=$((KILLED + 1))
  echo "PASS [mutant #${KILLED}] ${name} KILLED (rc=${rc}: ${hit})"
}

run_mutant_env() {
  # Usage: run_mutant_env <name> <want_substr> [ENV_KEY=VAL ...] -- <gate_args...>
  local name="$1" want_substr="$2"
  shift 2
  local env_args=()
  while [ $# -gt 0 ] && [ "$1" != "--" ]; do
    env_args+=("$1")
    shift
  done
  [ $# -gt 0 ] && [ "$1" = "--" ] \
    || { echo "STRICT_MUTANTS FAIL internal: missing -- in run_mutant_env for ${name}" >&2; exit 2; }
  shift
  TOTAL=$((TOTAL + 1))
  local log="$WORK/mut_${name}.log"
  local rc=0
  if [ "${#env_args[@]}" -gt 0 ]; then
    env "${env_args[@]}" timeout --kill-after=10s 120s bash "$GATE" "$@" --skip-crucible > "$log" 2>&1 || rc=$?
  else
    timeout --kill-after=10s 120s bash "$GATE" "$@" --skip-crucible > "$log" 2>&1 || rc=$?
  fi
  score_mutant_result "$name" "$want_substr" "$rc" "$log"
}

run_mutant() {
  local name="$1" want_substr="$2"
  shift 2
  run_mutant_env "$name" "$want_substr" -- "$@"
}

echo "=== [Positive 5/5] Self-check strict mutant scorer, timeout probe refusal, and absent-WORK cmp ==="
printf 'STRICT_GATE FAIL synthetic anchored reason\n' > "$WORK/sc_anchored.log"
printf 'synthetic anchored reason without prefix\n' > "$WORK/sc_unanchored.log"
for sc_case in \
  "0:SURVIVED:$WORK/sc_anchored.log" \
  "139:SIGNAL_CRASH:$WORK/sc_anchored.log" \
  "124:TIMEOUT:$WORK/sc_anchored.log" \
  "126:EXEC_ERROR:$WORK/sc_anchored.log" \
  "127:MISSING_TOOL:$WORK/sc_anchored.log" \
  "2:UNEXPECTED_STATUS:$WORK/sc_anchored.log" \
  "1:missing anchored STRICT_GATE FAIL diagnostic:$WORK/sc_unanchored.log"
do
  sc_rc_in="${sc_case%%:*}"
  sc_rest="${sc_case#*:}"
  sc_want="${sc_rest%%:*}"
  sc_log="${sc_rest#*:}"
  sc_out=""
  sc_res=0
  sc_out="$(score_mutant_result "SC_${sc_rc_in}" "synthetic anchored reason" "$sc_rc_in" "$sc_log" 2>&1)" || sc_res=$?
  if [ "$sc_res" -ne 1 ] || ! printf '%s\n' "$sc_out" | grep -F -q "$sc_want"; then
    echo "STRICT_MUTANTS FAIL scorer self-check failed for rc=${sc_rc_in} (res=${sc_res} out=${sc_out})" >&2
    exit 1
  fi
done
sc_ok_out="$(score_mutant_result "SC_OK" "synthetic anchored reason" 1 "$WORK/sc_anchored.log" 2>&1)" \
  || { echo "STRICT_MUTANTS FAIL scorer self-check rejected valid rc=1 anchored kill: $sc_ok_out" >&2; exit 1; }
printf '%s\n' "$sc_ok_out" | grep -F -q 'PASS [mutant #1] SC_OK KILLED (rc=1: STRICT_GATE FAIL synthetic anchored reason)' \
  || { echo "STRICT_MUTANTS FAIL scorer self-check unexpected output: $sc_ok_out" >&2; exit 1; }

# Verify probe_omc_capability refuses simulated --print-langs timeout (rc=124) in BOTH strict and compat modes
for pm_mode in 0 1; do
  pm_res=0
  pm_out="$(
    ALLOW_PRE_M8="$pm_mode"
    timeout() {
      if [ "${4:-}" = "--print-langs" ]; then return 124; fi
      command timeout "$@"
    }
    probe_omc_capability "--print-langs" --print-langs 2>&1
  )" || pm_res=$?
  if [ "$pm_res" -ne 1 ] || ! printf '%s\n' "$pm_out" | grep -F -q 'timed out (rc=124)'; then
    echo "STRICT_MUTANTS FAIL probe timeout self-check failed for ALLOW_PRE_M8=${pm_mode} (res=${pm_res} out=${pm_out})" >&2
    exit 1
  fi
done

# Extract exact assert_files_differ() from $GATE and verify it handles distinct files with absent WORK
EXTRACT_AFD="$(awk '/^assert_files_differ\(\) \{/ { p = 1 } p { print } p && /^\}$/ { exit }' "$GATE")"
printf '%s\n' "$EXTRACT_AFD" | grep -F -q 'assert_files_differ()' \
  || { echo "STRICT_MUTANTS FAIL could not extract assert_files_differ from $GATE" >&2; exit 1; }
printf 'alpha\n' > "$WORK/m40_a.bin"
printf 'beta\n' > "$WORK/m40_b.bin"
(
  real_a="$WORK/m40_a.bin"
  real_b="$WORK/m40_b.bin"
  WORK="$WORK/absent_work_dir_must_not_exist"
  [ ! -e "$WORK" ] || exit 2
  fail() { printf 'STRICT_GATE FAIL %s\n' "$*" >&2; exit 1; }
  eval "$EXTRACT_AFD"
  assert_files_differ "$real_a" "$real_b" "absent-work-distinct"
) || { echo "STRICT_MUTANTS FAIL extracted assert_files_differ failed on distinct files with absent WORK" >&2; exit 1; }
echo "PASS [positive] strict scorer (rejects 0/139/124/126/127/2/unanchored), probe timeout refusal, and absent-WORK distinct cmp verified"

# ---------------------------------------------------------------------------
# 3. Rule 24 Mutation Suite (47 strict / 41 compat-pre-uncol mutants)
# ---------------------------------------------------------------------------
echo "=== [Mutants] Running ${EXPECTED_MUTANTS} deliberate mutants against gate-release-strict.sh (scope=${QUAL_SCOPE}) ==="

# M01: Corrupt WASM magic header
M01="$WORK/m01_omc"
cat <<EOF > "$M01"
#!/usr/bin/env bash
set -euo pipefail
real_omc="${OMC}"
is_wasm=0
out_path=""
prev=""
for a in "\$@"; do
  if [ "\$prev" = "--target" ] && [ "\$a" = "wasm" ]; then is_wasm=1; fi
  if [ "\$prev" = "--out" ]; then out_path="\$a"; fi
  prev="\$a"
done
"\$real_omc" "\$@"
rc=\$?
if [ "\$is_wasm" -eq 1 ] && [ -n "\$out_path" ] && [ -f "\$out_path" ]; then
  printf 'CORRUPT_WASM' > "\$out_path"
fi
exit "\$rc"
EOF
chmod 755 "$M01"
run_mutant "M01_corrupt_wasm_magic" "1B t_om.wasm bad magic/version" \
  --omc "$M01" "${BASE_FLAGS[@]}"

# M02: Valid 8-byte WASM magic header with corrupted module body (catches node WebAssembly.validate)
M02W="$WORK/m02w_omc"
cat <<EOF > "$M02W"
#!/usr/bin/env bash
set -euo pipefail
real_omc="${OMC}"
is_wasm=0
out_path=""
prev=""
for a in "\$@"; do
  if [ "\$prev" = "--target" ] && [ "\$a" = "wasm" ]; then is_wasm=1; fi
  if [ "\$prev" = "--out" ]; then out_path="\$a"; fi
  prev="\$a"
done
"\$real_omc" "\$@"
rc=\$?
if [ "\$is_wasm" -eq 1 ] && [ -n "\$out_path" ] && [ -f "\$out_path" ]; then
  printf '\\000asm\\001\\000\\000\\000\\377\\377\\377\\377' > "\$out_path"
fi
exit "\$rc"
EOF
chmod 755 "$M02W"
run_mutant "M02_corrupt_wasm_body_node" "1B node WebAssembly validation/execution failed" \
  --omc "$M02W" "${BASE_FLAGS[@]}"

# M03: Corrupt cubin (emits ELF with wrong e_machine instead of EM_CUDA 190)
M02="$WORK/m02_omc"
cat <<EOF > "$M02"
#!/usr/bin/env bash
set -euo pipefail
real_omc="${OMC}"
is_cubin=0
out_path=""
prev=""
for a in "\$@"; do
  if [ "\$a" = "--cubin" ]; then is_cubin=1; fi
  if [ "\$prev" = "--out" ]; then out_path="\$a"; fi
  prev="\$a"
done
if [ "\$is_cubin" -eq 1 ]; then
  if [ -n "\$out_path" ]; then
    head -c 256 "\$real_omc" > "\$out_path"
  else
    head -c 256 "\$real_omc"
  fi
  exit 0
fi
exec "\$real_omc" "\$@"
EOF
chmod 755 "$M02"
run_mutant "M03_corrupt_cubin" "cubin: bad e_machine=b700 (want be00)" \
  --omc "$M02" "${BASE_FLAGS[@]}"

# M04: Missing --chips silent fallback (silently substitutes valid chips.tsv on bad --chips)
M03="$WORK/m03_omc"
cat <<EOF > "$M03"
#!/usr/bin/env bash
set -euo pipefail
real_omc="${OMC}"
fallback_chips="${REPO_ROOT}/seed/ng/target/chips.tsv"
args=()
prev=""
for a in "\$@"; do
  if [ "\$prev" = "--chips" ] && [ ! -f "\$a" ]; then
    args+=("\$fallback_chips")
  else
    args+=("\$a")
  fi
  prev="\$a"
done
exec "\$real_omc" "\${args[@]}"
EOF
chmod 755 "$M03"
run_mutant "M04_bad_chips_silent_fallback" "3 N04a bad --chips on --mode tile: expected exact refusal rc=73 got rc=0" \
  --omc "$M03" "${BASE_FLAGS[@]}"

# M05: Forged OM3C01 cert (valid 96-byte magic header with tampered checksum)
M04="$WORK/m04_omc"
cat <<EOF > "$M04"
#!/usr/bin/env bash
set -euo pipefail
real_omc="${OMC}"
is_om3=0
cert_path=""
prev=""
for a in "\$@"; do
  if [ "\$prev" = "--mode" ] && [ "\$a" = "om3" ]; then is_om3=1; fi
  if [ "\$prev" = "--cert" ]; then cert_path="\$a"; fi
  prev="\$a"
done
"\$real_omc" "\$@"
rc=\$?
if [ "\$is_om3" -eq 1 ] && [ -n "\$cert_path" ] && [ -f "\$cert_path" ]; then
  {
    dd if="\$cert_path" bs=1 count=95 2>/dev/null
    printf '\\377'
  } > "\${cert_path}.mut"
  mv -f "\${cert_path}.mut" "\$cert_path"
fi
exit "\$rc"
EOF
chmod 755 "$M04"
run_mutant "M05_forged_om3c01_cert" "1B --mode om3 verify failed" \
  --omc "$M04" "${BASE_FLAGS[@]}"

# M06: Tampered omc.sha256 digest file
printf '0000000000000000000000000000000000000000000000000000000000000000  seed/out/omc\n' \
  > "$WORK/m05_bad.sha256"
run_mutant "M06_tampered_omc_sha256" "5B omc sha256 mismatch" \
  --omc "$OMC" --sha256-file "$WORK/m05_bad.sha256" "${BASE_FLAGS[@]}"

# M07: Leaked hardcoded personal home path inside gpu/spark/
make_shadow_repo "$WORK/m06_repo"
printf 'note leaked path /home/%s%s/private/weights.bin\n' "drake" "stapleton" \
  >> "$WORK/m06_repo/gpu/spark/clean_unit.om"
run_mutant "M07_leaked_personal_path" "4B hardcoded personal path found" \
  --omc "$OMC" --repo-root "$WORK/m06_repo" "${BASE_FLAGS[@]}"

# M08: Leaked monorepo license tag inside MIT sync directory
LIC_TAG="SR""CL"
make_clean_mit_dir "$WORK/m07_mit"
printf '# SPDX-License-Identifier: LicenseRef-%s-1.3\n' "$LIC_TAG" > "$WORK/m07_mit/seed/leaked.om"
run_mutant "M08_leaked_license_in_mit_dir" "4A LicenseRef-${LIC_TAG} leaked into MIT dir" \
  --omc "$OMC" --mit-dir "$WORK/m07_mit" "${BASE_FLAGS[@]}"

# M09: Forbidden negative-definition copy phrase in MIT README
make_clean_mit_dir "$WORK/m08_mit"
BAD_SLOGAN="ze""ro""-""cu""da"
printf '\nBuilt with %s runtime.\n' "$BAD_SLOGAN" >> "$WORK/m08_mit/README.md"
run_mutant "M09_negative_copy_in_mit_readme" "3 N14 negative-definition copy violation" \
  --omc "$OMC" --mit-dir "$WORK/m08_mit" "${BASE_FLAGS[@]}"

# M10: omega-inspector --strict hazard in gpu/spark/
make_shadow_repo "$WORK/m09_repo"
cat <<'EOF' > "$WORK/m09_repo/gpu/spark/hazard.om"
note SPDX-License-Identifier: MIT
om2
fn main to int
  i = ulong 0
  while lt i 10
    i = add i 1
  end
  ret 0
end
struct BadDeclAfterFn x ulong end
EOF
run_mutant "M10_inspector_hazard_gpu_spark" "4D omega-inspector --strict failed" \
  --omc "$OMC" --repo-root "$WORK/m09_repo" "${BASE_FLAGS[@]}"

# M11: Oversized omc binary (> 16 MiB ceiling)
M10="$WORK/m10_omc"
cat <<EOF > "$M10"
#!/usr/bin/env bash
exec "${OMC}" "\$@"
EOF
dd if=/dev/zero bs=1048576 count=16 2>/dev/null | tr '\000' '#' >> "$M10"
printf '\n' >> "$M10"
chmod 755 "$M10"
run_mutant "M11_oversized_omc_over_16mib" "5A omc binary size" \
  --omc "$M10" "${BASE_FLAGS[@]}"

# M12: Masked XID during ring-buffer rotation (1 old XID rotates off while 1 new XID fires -> raw count unchanged!)
cat <<'EOF' > "$WORK/xid_after_masked.log"
[119002.200000] NVRM: Xid (PCI:000f:01:00): 13, historical old event 2
[269100.345690] NVRM: Xid (PCI:000f:01:00): 31, historical old event 3
[343740.045690] NVRM: Xid (PCI:000f:01:00): 13, baseline boundary event
[343740.045691] NVRM: Xid (PCI:000f:01:00): 79, new xid 1 usec after baseline
EOF
run_mutant "M12_xid_rotation_masked_new_xid" "6E non-zero XID_DELTA=1" \
  --check-xid-logs "$WORK/xid_before_rot.log" "$WORK/xid_after_masked.log"

# M13: Empty / untimestamped dmesg baseline must fail closed
printf 'unparsed line without kernel timestamp\n' > "$WORK/xid_bad_before.log"
run_mutant "M13_xid_empty_untimestamped" "6B dmesg baseline contains zero timestamped lines" \
  --check-xid-logs "$WORK/xid_bad_before.log" "$WORK/xid_after_rot_clean.log"

# M14: Plaintext private key in gpu/spark/ MUST be caught by Gate 4C (proves grep -E -e works!)
make_shadow_repo "$WORK/m14_repo"
printf 'note -----BEGIN %s KEY-----\n' "PRIVATE" >> "$WORK/m14_repo/gpu/spark/clean_unit.om"
run_mutant "M14_secret_private_key_gpu_spark" "4C plaintext secret token/key found" \
  --omc "$OMC" --repo-root "$WORK/m14_repo" "${BASE_FLAGS[@]}"

# M15: Unreadable file causes grep scanner error rc=2 -> MUST fail closed, never silently pass
make_shadow_repo "$WORK/m15_repo"
printf 'note secret scan permission test\n' > "$WORK/m15_repo/gpu/spark/unreadable.om"
chmod 000 "$WORK/m15_repo/gpu/spark/unreadable.om"
run_mutant "M15_scanner_error_unreadable" "scanner error rc=2" \
  --omc "$OMC" --repo-root "$WORK/m15_repo" "${BASE_FLAGS[@]}"
chmod 600 "$WORK/m15_repo/gpu/spark/unreadable.om"

# M16: Simulated crash (rc=139) on invalid --target bogus MUST NOT count as a valid refusal
M16="$WORK/m16_omc"
cat <<EOF > "$M16"
#!/usr/bin/env bash
set -euo pipefail
real_omc="${OMC}"
prev=""
for a in "\$@"; do
  if [ "\$prev" = "--target" ] && [ "\$a" = "bogus" ]; then
    exit 139
  fi
  prev="\$a"
done
exec "\$real_omc" "\$@"
EOF
chmod 755 "$M16"
run_mutant "M16_refuse_crash_139" "3 N05 unknown --target bogus: timeout or crash status rc=139" \
  --omc "$M16" "${BASE_FLAGS[@]}"

# M17: Monotonic clock regression in post-run dmesg (max_ts_after < max_ts_before)
cat <<'EOF' > "$WORK/xid_after_regress.log"
[269100.345690] NVRM: Xid (PCI:000f:01:00): 31, historical old event 3
[343739.999999] kernel: clock regressed below baseline
EOF
run_mutant "M17_xid_clock_regression" "6E dmesg monotonic clock regression" \
  --check-xid-logs "$WORK/xid_before_rot.log" "$WORK/xid_after_regress.log"

# M18: Newly appended XID sharing the exact same (TS0_SEC, TS0_USEC) timestamp as baseline
cat <<'EOF' > "$WORK/xid_after_eqts.log"
[269100.345690] NVRM: Xid (PCI:000f:01:00): 31, historical old event 3
[343740.045690] NVRM: Xid (PCI:000f:01:00): 13, baseline boundary event
[343740.045690] NVRM: Xid (PCI:000f:01:00): 79, newly appended xid at identical timestamp
EOF
run_mutant "M18_xid_equal_ts_appended" "6E non-zero XID_DELTA=1" \
  --check-xid-logs "$WORK/xid_before_rot.log" "$WORK/xid_after_eqts.log"

# M19: Gate 6A must refuse BOARD.md whose latest event is RELEASE (no active CLAIM)
printf -- '- 2026-12-25T17:20:00Z RELEASE mode=exclusive dev_mask=1 pid=%s ttl=0 ts=%s board_ref=gpu holder=strict-mutants-test lane_job=test xid_delta=0\n' \
  "$$" "$NOW_EPOCH" > "$WORK/board_released.md"
run_mutant "M19_board_lease_released" "6A no active GPU CLAIM" \
  --check-board-lease "$WORK/board_released.md"

# M20: Gate 6A must refuse active CLAIM owned by a foreign live PID (not in our ancestor tree)
tail -f /dev/null &
FOREIGN_PID=$!
printf -- '- 2026-12-25T17:20:00Z CLAIM mode=exclusive dev_mask=1 pid=%s ttl=300 ts=%s board_ref=gpu holder=foreign-lane lane_job=other xid_delta=0\n' \
  "$FOREIGN_PID" "$NOW_EPOCH" > "$WORK/board_foreign.md"
run_mutant "M20_board_lease_foreign_pid" "6A active GPU CLAIM belongs to foreign pid=${FOREIGN_PID}" \
  --check-board-lease "$WORK/board_foreign.md"
kill "$FOREIGN_PID" 2>/dev/null || true
wait "$FOREIGN_PID" 2>/dev/null || true
FOREIGN_PID=""

# M21: verify_shared_lib must fail closed on missing defined GLOBAL FUNC export
SHLIB_TARGET=""
SHLIB_SONAME=""
if [ "$IS_M8" -eq 1 ]; then
  timeout --kill-after=10s 30s "$OMC" --build-app libcuda-emit --out "$WORK/m21_lce" >/dev/null 2>&1
  chmod 755 "$WORK/m21_lce"
  timeout --kill-after=10s 30s "$WORK/m21_lce" --out "$WORK/m21_libcuda.so.1" >/dev/null 2>&1
  SHLIB_TARGET="$WORK/m21_libcuda.so.1"
  SHLIB_SONAME="libcuda.so.1"
elif [ -f /lib/aarch64-linux-gnu/libm.so.6 ]; then
  SHLIB_TARGET="/lib/aarch64-linux-gnu/libm.so.6"
  SHLIB_SONAME="libm.so.6"
fi
[ -n "$SHLIB_TARGET" ] || { echo "STRICT_MUTANTS FAIL no AArch64 ET_DYN library for M21" >&2; exit 1; }
run_mutant "M21_shared_lib_missing_export" "missing defined GLOBAL FUNC export cuNonexistentExport99" \
  --check-shared-lib "$SHLIB_TARGET" "$SHLIB_SONAME" "cuNonexistentExport99"

# M22: Tampered cross-host omc-x86_64.sha256 sidecar must fail Gate 2A
printf '1111111111111111111111111111111111111111111111111111111111111111  seed/out/omc-x86_64\n' \
  > "$WORK/m22_bad_x86.sha256"
run_mutant "M22_tampered_x86_sha256" "2A omc-x86_64.sha256 mismatch" \
  --omc "$OMC" --x86-sha256-file "$WORK/m22_bad_x86.sha256" "${BASE_FLAGS[@]}"

# M23: Gate 6A must refuse CLAIM with board_ref=gpu but wrong dev_mask=2
printf -- '- 2026-12-25T17:20:00Z CLAIM mode=exclusive dev_mask=2 pid=%s ttl=300 ts=%s board_ref=gpu holder=strict-mutants-test lane_job=test xid_delta=0\n' \
  "$$" "$NOW_EPOCH" > "$WORK/board_wrong_mask.md"
run_mutant "M23_board_lease_wrong_dev_mask" "6A GPU CLAIM dev_mask=2 != 1" \
  --check-board-lease "$WORK/board_wrong_mask.md"

# M24: Gate 6A must refuse CLAIM with future timestamp (ts > now)
FUTURE_TS=$((NOW_EPOCH + 600))
printf -- '- 2026-12-25T17:30:00Z CLAIM mode=exclusive dev_mask=1 pid=%s ttl=300 ts=%s board_ref=gpu holder=strict-mutants-test lane_job=test xid_delta=0\n' \
  "$$" "$FUTURE_TS" > "$WORK/board_future.md"
run_mutant "M24_board_lease_future_ts" "6A GPU CLAIM timestamp is in the future" \
  --check-board-lease "$WORK/board_future.md"

# M25: Gate 6A must refuse foreign PID even when GB10_LEASE_HOLDER matches holder
tail -f /dev/null &
FOREIGN_PID=$!
printf -- '- 2026-12-25T17:20:00Z CLAIM mode=exclusive dev_mask=1 pid=%s ttl=300 ts=%s board_ref=gpu holder=strict-mutants-test lane_job=other xid_delta=0\n' \
  "$FOREIGN_PID" "$NOW_EPOCH" > "$WORK/board_foreign_holder.md"
run_mutant_env "M25_board_lease_foreign_holder" \
  "6A active GPU CLAIM belongs to foreign pid=${FOREIGN_PID}" \
  "GB10_LEASE_HOLDER=strict-mutants-test" \
  -- --check-board-lease "$WORK/board_foreign_holder.md"
kill "$FOREIGN_PID" 2>/dev/null || true
wait "$FOREIGN_PID" 2>/dev/null || true
FOREIGN_PID=""

# M26: Gate 6A must enforce cumulative PID and holder constraints (matching PID + conflicting holder -> refuse)
run_mutant_env "M26_board_lease_pid_wrong_holder" \
  "6A GPU CLAIM holder=strict-mutants-test != GB10_LEASE_HOLDER=conflicting-holder" \
  "GB10_LEASE_PID=$$" "GB10_LEASE_HOLDER=conflicting-holder" \
  -- --check-board-lease "$WORK/board_active.md"

# M27: Gate 4C find traversal error (unreadable subdir + sibling .env) MUST fail closed, never pass
make_shadow_repo "$WORK/m27_repo"
printf 'SECRET=1\n' > "$WORK/m27_repo/.env"
mkdir -p "$WORK/m27_repo/locked_dir"
chmod 000 "$WORK/m27_repo/locked_dir"
run_mutant "M27_find_traversal_error_gate4" "find traversal error rc=1" \
  --omc "$OMC" --repo-root "$WORK/m27_repo" "${BASE_FLAGS[@]}"
chmod 755 "$WORK/m27_repo/locked_dir"

# M28: Gate 1D exact catalog check must reject 34 required apps plus 1 unexpected 35th app
cat <<'EOF' > "$WORK/m28_catalog_35.txt"
Embedded applications (35):
  spark-iort-audit     iort audit
  spark-iort-patch     iort patch
  spark-bar0-ident     bar0 ident
  spark-vfio-probe     vfio probe
  spark-vfio-boot      vfio boot
  spark-vfio-compute   vfio compute
  diffusion-gb10       diffusion gb10
  diffusion-av         diffusion av
  diffusion-cpu        diffusion cpu
  omav-tool            omav tool
  diffusion-parity     diffusion parity
  llm-gb10             llm gb10
  gpu-prof             gpu prof
  gpu-omtrace          gpu omtrace
  gpu-tilelab          gpu tilelab
  gpu-dagsim           gpu dagsim
  libcuda-emit         libcuda emit
  libcudart-emit       libcudart emit
  libcublas-emit       libcublas emit
  libcublaslt-emit     libcublaslt emit
  rv64-sim             rv64 sim
  oxir-check           oxir check
  pjrt-x86-emit        pjrt x86 emit
  ommp-morph           ommp morph
  amd-kfd-launch       amd kfd launch
  amd-serve            amd serve
  intel-xe-launch      intel xe launch
  intel-xe3-launch     intel xe3 launch
  spirv-val            spirv val
  spirv-run            spirv run
  multi-vendor-qual    multi vendor qual
  bridge-shlib         bridge shlib
  bridge-native        bridge native
  bridge-toc           bridge toc
  extra-bogus-app      unexpected 35th app
EOF
run_mutant "M28_extra_unknown_app_in_catalog" "1D --build-app list contains unexpected extra app: extra-bogus-app" \
  --check-app-catalog "$WORK/m28_catalog_35.txt"

if [ "$IS_UNCOL" -eq 1 ]; then
  # M29: Diverged OSC1IR / SEMANTIC_ID on Python (semantically equivalent runtime +0, different IR!)
  M29="$WORK/m29_omc"
  cat <<EOF > "$M29"
#!/usr/bin/env bash
set -euo pipefail
real_omc="${OMC}"
is_py=0
prev=""
for a in "\$@"; do
  if [ "\$prev" = "--mode" ] && [ "\$a" = "python" ]; then is_py=1; fi
  prev="\$a"
done
if [ "\$is_py" -eq 1 ]; then
  sed 's/return a$/return a + 0/' | "\$real_omc" "\$@"
  exit \$?
fi
exec "\$real_omc" "\$@"
EOF
  chmod 755 "$M29"
  run_mutant "M29_uncol_diverged_semid" "1B UNCOL 11-way SEMANTIC_ID divergence on python" \
    --omc "$M29" "${BASE_FLAGS[@]}"

  # M30: Lean 4 sorry silently accepted with rc=0 MUST be caught by Gate 3 N16a
  M30="$WORK/m30_omc"
  cat <<EOF > "$M30"
#!/usr/bin/env bash
set -euo pipefail
real_omc="${OMC}"
is_lean=0
prev=""
for a in "\$@"; do
  if [ "\$prev" = "--mode" ] && [ "\$a" = "lean" ]; then is_lean=1; fi
  prev="\$a"
done
if [ "\$is_lean" -eq 1 ]; then
  src="\$(cat)"
  if printf '%s\n' "\$src" | grep -F -q 'by sorry'; then
    exit 0
  fi
  printf '%s\n' "\$src" | "\$real_omc" "\$@"
  exit \$?
fi
exec "\$real_omc" "\$@"
EOF
  chmod 755 "$M30"
  run_mutant "M30_lean_sorry_accepted" "3 N16a Lean sorry: expected exact refusal rc=61 got rc=0" \
    --omc "$M30" "${BASE_FLAGS[@]}"

  # M31: Missing --lang-spec silently accepted with rc=0 MUST be caught by Gate 3 N17a
  M31="$WORK/m31_omc"
  cat <<EOF > "$M31"
#!/usr/bin/env bash
set -euo pipefail
real_omc="${OMC}"
prev=""
for a in "\$@"; do
  if [ "\$prev" = "--lang-spec" ] && [ "\$a" = "/nonexistent/strict_missing_lang.tsv" ]; then
    exit 0
  fi
  prev="\$a"
done
exec "\$real_omc" "\$@"
EOF
  chmod 755 "$M31"
  run_mutant "M31_bad_lang_spec_accepted" "3 N17a missing --lang-spec: expected exact refusal rc=61 got rc=0" \
    --omc "$M31" "${BASE_FLAGS[@]}"
fi

# M32: Failing sort during Gate 4D MUST fail closed (never silently skip inspector)
make_shadow_repo "$WORK/m32_repo"
mkdir -p "$WORK/m32_bin"
REAL_SORT="$(command -v sort)"
cat <<EOF > "$WORK/m32_bin/sort"
#!/usr/bin/env bash
for a in "\$@"; do
  case "\$a" in
    *spark_om_list.txt)
      echo "synthetic sort failure" >&2
      exit 2
      ;;
  esac
done
exec "${REAL_SORT}" "\$@"
EOF
chmod 755 "$WORK/m32_bin/sort"
run_mutant_env "M32_sort_failure_gate4d" \
  "4D sort error rc=2" \
  "PATH=$WORK/m32_bin:$PATH" \
  -- --omc "$OMC" --repo-root "$WORK/m32_repo" "${BASE_FLAGS[@]}"

# M33: Malformed single-character entry 'x' in --build-app catalog must fail closed (not be silently skipped)
sed '$d' "$WORK/m28_catalog_35.txt" > "$WORK/m33_catalog_short.txt"
printf '  x                    single char malformed entry\n' >> "$WORK/m33_catalog_short.txt"
run_mutant "M33_malformed_catalog_short" "1D --build-app list malformed entry line" \
  --check-app-catalog "$WORK/m33_catalog_short.txt"

# M34: Malformed uppercase entry 'NEW-APP' in --build-app catalog must fail closed (not be silently skipped)
sed '$d' "$WORK/m28_catalog_35.txt" > "$WORK/m34_catalog_upper.txt"
printf '  NEW-APP              uppercase malformed entry\n' >> "$WORK/m34_catalog_upper.txt"
run_mutant "M34_malformed_catalog_upper" "1D --build-app list malformed entry line" \
  --check-app-catalog "$WORK/m34_catalog_upper.txt"

if [ "$IS_UNCOL" -eq 1 ]; then
  # M35: Missing user theorem User.add_comm_nat in emitted Lean .evp MUST be caught even when remaining .evp verifies
  M35="$WORK/m35_omc"
  cat <<EOF > "$M35"
#!/usr/bin/env bash
set -euo pipefail
real_omc="${OMC}"
is_evp=0
out_path=""
prev=""
for a in "\$@"; do
  if [ "\$a" = "--emit-evp" ]; then is_evp=1; fi
  if [ "\$prev" = "--out" ]; then out_path="\$a"; fi
  prev="\$a"
done
"\$real_omc" "\$@"
rc=\$?
if [ "\$rc" -eq 0 ] && [ "\$is_evp" -eq 1 ] && [ -n "\$out_path" ] && [ -f "\$out_path" ]; then
  awk '/^theorem User\.add_comm_nat\$/ { skip = 1 } !skip { print }' "\$out_path" > "\${out_path}.trim"
  mv "\${out_path}.trim" "\$out_path"
fi
exit "\$rc"
EOF
  chmod 755 "$M35"
  run_mutant "M35_lean_missing_theorem" "1B UNCOL Lean .evp missing expected theorem/statement User.add_comm_nat" \
    --omc "$M35" "${BASE_FLAGS[@]}"

  # M36: Hardcoded CUDA __global__ substitution (ignores - vs + and emits vecadd cubin/SASS for vecsub)
  M36="$WORK/m36_omc"
  cat <<EOF > "$M36"
#!/usr/bin/env bash
set -euo pipefail
real_omc="${OMC}"
is_cuda=0
prev=""
for a in "\$@"; do
  if [ "\$prev" = "--mode" ] && [ "\$a" = "cuda" ]; then is_cuda=1; fi
  prev="\$a"
done
if [ "\$is_cuda" -eq 1 ]; then
  sed 's/a\[idx\] - b\[idx\]/a[idx] + b[idx]/g' | "\$real_omc" "\$@"
  exit \$?
fi
exec "\$real_omc" "\$@"
EOF
  chmod 755 "$M36"
  run_mutant "M36_cuda_hardcoded_kernel" "1B UNCOL CUDA vecsub SASS missing negated FADD -" \
    --omc "$M36" "${BASE_FLAGS[@]}"
fi

# M37 & M38: Compiled OMEV02 proposition verifier must reject wildcard-dot names AND unrelated substituted propositions
cat <<'EOF' > "$WORK/m37_omev2_bad_name.dis"
name 0 0 0 0
name 1 0 0 3 ; Nat
name 1 1 3 4 ; Nat.zero
name 1 1 7 4 ; Eq
name 1 1 11 19 ; UserXtwo_plus_three
const 0 1 0 0 0
const 0 2 0 0 0
const 0 3 0 0 0
app 0 2 0 0 0
app 0 3 1 0 0
app 0 4 1 0 0
theorem 0 4 0 0 5 5 0 0 0 0 ; UserXtwo_plus_three
EOF
run_mutant "M37_omev2_wildcard_dot_name" "missing compiled theorem User.two_plus_three" \
  --check-omev2-theorems "$WORK/m37_omev2_bad_name.dis"

cat <<'EOF' > "$WORK/m38_omev2_unrelated_prop.dis"
name 0 0 0 0
name 1 0 0 3 ; Nat
name 1 1 3 4 ; Nat.zero
name 1 1 7 2 ; Eq
name 1 1 9 19 ; User.two_plus_three
const 0 1 0 0 0
const 0 2 0 0 0
const 0 3 0 0 0
app 0 2 0 0 0
app 0 3 1 0 0
app 0 4 1 0 0
theorem 0 4 0 0 5 5 0 0 0 0 ; User.two_plus_three
EOF
run_mutant "M38_omev2_unrelated_prop_sub" "compiled proposition mismatch for User.two_plus_three" \
  --check-omev2-theorems "$WORK/m38_omev2_unrelated_prop.dis"

if [ "$IS_UNCOL" -eq 1 ]; then
  # M39: Signed int n silently collapsed to unsigned uint32_t n on SM121 MUST be caught
  M39="$WORK/m39_omc"
  cat <<EOF > "$M39"
#!/usr/bin/env bash
set -euo pipefail
real_omc="${OMC}"
is_cuda=0
prev=""
for a in "\$@"; do
  if [ "\$prev" = "--mode" ] && [ "\$a" = "cuda" ]; then is_cuda=1; fi
  prev="\$a"
done
if [ "\$is_cuda" -eq 1 ]; then
  sed 's/int n)/uint32_t n)/g' | "\$real_omc" "\$@"
  exit \$?
fi
exec "\$real_omc" "\$@"
EOF
  chmod 755 "$M39"
  run_mutant "M39_cuda_signed_guard_collapsed" "1B UNCOL CUDA vecadd SASS missing signed ISETP.GE.AND" \
    --omc "$M39" "${BASE_FLAGS[@]}"
fi

# M40..M44: assert_files_differ MUST require strict cmp rc==1 with zero diagnostics
# (fail on missing file, cmp error rc=2, identical files, absent WORK failed-log-open, and unexpected stderr on rc=1)
run_mutant "M40_cmp_missing_file_error" "offline files-differ: missing or unreadable file" \
  --check-files-differ "$WORK/m40_a.bin" "$WORK/m40_nonexistent.bin"

mkdir -p "$WORK/m41_bin"
cat <<'EOF' > "$WORK/m41_bin/cmp"
#!/usr/bin/env bash
echo "synthetic cmp i/o error" >&2
exit 2
EOF
chmod 755 "$WORK/m41_bin/cmp"
run_mutant_env "M41_cmp_tool_error_rc2" \
  "offline files-differ: cmp error rc=2" \
  "PATH=$WORK/m41_bin:$PATH" \
  -- --check-files-differ "$WORK/m40_a.bin" "$WORK/m40_b.bin"

run_mutant "M42_cmp_identical_files" "offline files-differ: files unexpectedly identical" \
  --check-files-differ "$WORK/m40_a.bin" "$WORK/m40_a.bin"

# M43: Direct R7-A-P2-01 failed-log-open control (absent WORK must NEVER turn identical files into false rc=1 difference)
TOTAL=$((TOTAL + 1))
m43_log="$WORK/mut_M43_cmp_absent_work_identical.log"
m43_rc=0
(
  real_file="$WORK/m40_a.bin"
  WORK="$WORK/absent_work_dir_must_not_exist"
  [ ! -e "$WORK" ] || exit 2
  fail() { printf 'STRICT_GATE FAIL %s\n' "$*" >&2; exit 1; }
  eval "$EXTRACT_AFD"
  assert_files_differ "$real_file" "$real_file" "failed-log-open"
) > "$m43_log" 2>&1 || m43_rc=$?
score_mutant_result "M43_cmp_absent_work_identical" "failed-log-open: files unexpectedly identical" "$m43_rc" "$m43_log"

# M44: Fake cmp exiting rc=1 while emitting diagnostic stderr must fail closed
mkdir -p "$WORK/m44_bin"
cat <<'EOF' > "$WORK/m44_bin/cmp"
#!/usr/bin/env bash
echo "synthetic stderr diagnostic on rc=1" >&2
exit 1
EOF
chmod 755 "$WORK/m44_bin/cmp"
run_mutant_env "M44_cmp_rc1_unexpected_stderr" \
  "offline files-differ: unexpected cmp diagnostic on rc=1" \
  "PATH=$WORK/m44_bin:$PATH" \
  -- --check-files-differ "$WORK/m40_a.bin" "$WORK/m40_b.bin"

# M45: Fake cmp exiting rc=1 while emitting a newline-only diagnostic byte must fail closed (R8-B-P2-04)
mkdir -p "$WORK/m45_bin"
cat <<'EOF' > "$WORK/m45_bin/cmp"
#!/usr/bin/env bash
printf '\n' >&2
exit 1
EOF
chmod 755 "$WORK/m45_bin/cmp"
run_mutant_env "M45_cmp_rc1_newline_only_stderr" \
  "offline files-differ: unexpected cmp diagnostic on rc=1" \
  "PATH=$WORK/m45_bin:$PATH" \
  -- --check-files-differ "$WORK/m40_a.bin" "$WORK/m40_b.bin"

# M46: Fake cmp exiting rc=1 while emitting a NUL-only diagnostic byte must fail closed
mkdir -p "$WORK/m46_bin"
cat <<'EOF' > "$WORK/m46_bin/cmp"
#!/usr/bin/env bash
printf '\000' >&2
exit 1
EOF
chmod 755 "$WORK/m46_bin/cmp"
run_mutant_env "M46_cmp_rc1_nul_only_stderr" \
  "offline files-differ: unexpected cmp diagnostic on rc=1" \
  "PATH=$WORK/m46_bin:$PATH" \
  -- --check-files-differ "$WORK/m40_a.bin" "$WORK/m40_b.bin"

# M47: scan_grep_zero MUST reject grep exiting rc=1 with newline-only stderr (R8-B-P2-04)
EXTRACT_SGZ="$(awk '/^scan_grep_zero\(\) \{/ { p = 1 } p { print } p && /^\}$/ { exit }' "$GATE")"
printf '%s\n' "$EXTRACT_SGZ" | grep -F -q 'scan_grep_zero()' \
  || { echo "STRICT_MUTANTS FAIL could not extract scan_grep_zero from $GATE" >&2; exit 1; }
TOTAL=$((TOTAL + 1))
m47_log="$WORK/mut_M47_grep_rc1_newline_only_stderr.log"
m47_rc=0
(
  fail() { printf 'STRICT_GATE FAIL %s\n' "$*" >&2; exit 1; }
  grep() { printf '\n' >&2; return 1; }
  eval "$EXTRACT_SGZ"
  scan_grep_zero "grep-newline-probe" F s "needle" "$WORK/m40_a.bin"
) > "$m47_log" 2>&1 || m47_rc=$?
score_mutant_result "M47_grep_rc1_newline_only_stderr" \
  "grep-newline-probe: unexpected grep diagnostic on rc=1" "$m47_rc" "$m47_log"

if [ "$TOTAL" -ne "$EXPECTED_MUTANTS" ] || [ "$KILLED" -ne "$EXPECTED_MUTANTS" ]; then
  echo "STRICT_MUTANTS FAIL mutant population mismatch for scope=${QUAL_SCOPE} (killed=${KILLED} total=${TOTAL} expected=${EXPECTED_MUTANTS})" >&2
  exit 1
fi
echo "STRICT_RELEASE_MUTANTS PASS scope=${QUAL_SCOPE} positive=5 mutants=${KILLED}/${TOTAL}"
