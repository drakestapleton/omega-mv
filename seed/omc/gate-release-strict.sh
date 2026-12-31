#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
#
# seed/omc/gate-release-strict.sh -- Strict, fail-closed Omega 2.0 release qualification suite.
# Gates both drakestapleton/omega-mv v2.0.0 and MIT drakestapleton/omega-compiler v2.0.0.
# Pure Bash + Pure Seeded Omega binaries (+ node solely for WebAssembly.validate/Instance oracle
# and qemu-x86_64 for cross-ISA x86-64 execution). No external interpreter scaffolding.
#
# Strict 8-Gate Host Qualification + Optional Live GB10 Hardware Gate:
#   Gate 1A: Empty-dir standalone CPU targets (a64linux, x86linux, a64macos, a64efi, x86efi, rv64)
#   Gate 1B: Empty-dir Web, Portable & ML frontends/IR/backends (wasm+node, wgsl, spirv+spirv-val,
#            stablehlo<->mlir+OM3C01, nki, oir --opt/--egraph/--sem-id, oxir, tile, om3, om4,
#            lang-strand, omi short{}+argview, --print-chips, --print-langs, 11-way UNCOL
#            SEMANTIC_ID + ARM64/x86-64/WASM parity, CUDA __global__->cubin, Lean 4->OMEV02)
#   Gate 1C: Empty-dir Multi-Vendor GPU targets, developer CLI & driver directives (sm90, sm103,
#            sm121, gfx942, gfx1201, intel-xe, tile-a64, --cubin/--inspect-cubin, --disasm sm121 [--pairs],
#            --gpu-doctor, driver spark[-nvrm|-blas|-dnn|-math|-all]|amd-kfd|intel-xe|memlend|hailo)
#   Gate 1D: Empty-dir dynamic --build-app catalog (exact app roster, incl. ommp-morph selftest
#            & live bridge-shlib/bridge-native/bridge-toc), host self-tests & CUDA ET_DYN emitters
#   Gate 2 : Cross-host standalone binaries (omc-x86_64 via qemu-x86_64 in empty dir + omc-macos + sha256)
#   Gate 3 : Negative controls & hostile-input refusal suite (>= 12 exact-rc refusals + copy scan)
#   Gate 4 : MIT standalone leak & purity audit (monorepo license tag, personal paths, secrets, inspector)
#   Gate 5 : Performance & size budget (< 16 MiB, --full-seed 408B cold seed, Crucible <= 5%, receipt)
#   Gate 6 : Optional live 48-SM Blackwell GB10 hardware gate (ONLY when --gb10 is passed)
#
# ---------------------------------------------------------------------------
# Integration Wiring Notes (fail-closed, zero silent SKIP):
#
# 1) seed/omc/verify-compiler.sh Stage 14 hook (right after Stage 13):
#   echo "=== [14/14] gate-release-strict.sh ==="
#   [ -f seed/omc/gate-release-strict.sh ] \
#     || { echo "VERIFY_COMPILER FAIL missing seed/omc/gate-release-strict.sh" >&2; exit 1; }
#   bash seed/omc/gate-release-strict.sh --omc "$OMC" ${BASE_OMC:+--base-omc "$BASE_OMC"}
#   STRICT_STATUS="PASS"
#
# 2) ~/.local/bin/aegis-omega-compiler-sync pre-publish hook (insert after Step 8c,
#    before Step 9 commit/tag; generate all 3 .sha256 sidecars & extract strict gate):
#   (cd "$REPO" && sha256sum seed/out/omc-x86_64 > seed/out/omc-x86_64.sha256 \
#     && sha256sum seed/out/omc-macos > seed/out/omc-macos.sha256)
#   git -C "$OC_MV_GIT" show "${TAG_COMMIT}:seed/omc/gate-release-strict.sh" > "$WORK/gate-release-strict.sh"
#   chmod 755 "$WORK/gate-release-strict.sh"
#   timeout --kill-after=10s 300s bash "$WORK/gate-release-strict.sh" \
#     --omc "$REPO/seed/out/omc" --x86 "$REPO/seed/out/omc-x86_64" \
#     --macos "$REPO/seed/out/omc-macos" --mit-dir "$REPO" \
#     --repo-root "$REPO" --skip-crucible \
#     || fail_closed "strict_release_gate_failed"
# ---------------------------------------------------------------------------
#
# Usage:
#   bash seed/omc/gate-release-strict.sh [options] [path/to/omc]
#
# Options:
#   --omc <path>                 Candidate aarch64 omc binary (default: <repo>/seed/out/omc)
#   --x86 <path>                 Candidate x86-64 omc binary (default: <repo>/seed/out/omc-x86_64)
#   --macos <path>               Candidate macOS arm64 omc binary (default: <repo>/seed/out/omc-macos)
#   --sha256-file <path>         Explicit SHA-256 manifest to verify against candidate --omc
#   --x86-sha256-file <path>     Explicit SHA-256 manifest to verify against --x86
#   --macos-sha256-file <path>   Explicit SHA-256 manifest to verify against --macos
#   --mit-dir <path>             Optional MIT standalone sync directory to audit in Gate 4
#   --repo-root <path>           Override repository root for Gate 4/5/6 audits
#   --base-omc <path>            Baseline omc binary for Gate 5 Crucible <= 5% regression check
#   --min-apps <N>               Minimum embedded apps required from --build-app list (default: 95)
#   --full-seed                  Run isolated 408-byte cold-seed bootstrap fixpoint in Gate 5
#   --gb10                       Enable Gate 6 live 48-SM Blackwell GB10 hardware verification
#   --check-xid-logs A B         Offline fail-closed Gate 6B/6E monotonic XID check on dmesg files A B
#   --check-board-lease FILE     Offline fail-closed legacy BOARD.md GPU CLAIM check on board FILE
#   --check-vram-headroom FILE   Offline fail-closed Gate 6A open-GPU MemAvailable check on meminfo FILE
#   --check-shared-lib F SO SYM  Offline fail-closed ET_DYN SONAME + GLOBAL FUNC export check
#   --check-app-catalog FILE     Offline fail-closed Gate 1D exact embedded app catalog check
#   --check-omev2-theorems FILE  Offline fail-closed Gate 1B compiled OMEV02 proposition AST check
#   --check-files-differ A B     Offline fail-closed Gate 1B cmp rc==1 difference check
#   --receipt-json <path>        Write JSON summary receipt to path
#   --receipt-tsv <path>         Write TSV summary receipt to path
#   --timeout <secs>             Per-command timeout in seconds (default: 120)
#   --skip-crucible              Skip Gate 5 Crucible 64 MiB timing (only for outer harnesses/mutants)
#   --allow-pre-m8               Explicit compatibility mode for pre-M8 baseline binaries (off by default)
#   -h, --help                   Print this usage header
set -euo pipefail

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
REPO_ROOT="$(CDPATH='' cd -- "$SCRIPT_DIR/../.." && pwd)"

OMC=""
OMC_X86=""
OMC_MACOS=""
SHA256_FILE=""
X86_SHA256_FILE=""
MACOS_SHA256_FILE=""
MIT_DIR=""
BASE_OMC="${BASE_OMC:-}"
MIN_APPS=131
FULL_SEED=0
RUN_GB10=0
CHECK_XID_BEFORE=""
CHECK_XID_AFTER=""
CHECK_BOARD_FILE=""
CHECK_MEMINFO_FILE=""
CHECK_SHLIB_PATH=""
CHECK_SHLIB_SONAME=""
CHECK_SHLIB_SYM=""
CHECK_APP_CATALOG_FILE=""
CHECK_OMEV2_DIS_FILE=""
CHECK_DIFF_A=""
CHECK_DIFF_B=""
RECEIPT_JSON=""
RECEIPT_TSV=""
CMD_TIMEOUT=120
SKIP_CRUCIBLE=0
ALLOW_PRE_M8=0
EXPLICIT_X86=0
EXPLICIT_MACOS=0

while [ $# -gt 0 ]; do
  case "$1" in
    --omc)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL missing value for --omc" >&2; exit 2; }
      OMC="$2"; shift 2 ;;
    --x86)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL missing value for --x86" >&2; exit 2; }
      OMC_X86="$2"; EXPLICIT_X86=1; shift 2 ;;
    --macos)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL missing value for --macos" >&2; exit 2; }
      OMC_MACOS="$2"; EXPLICIT_MACOS=1; shift 2 ;;
    --sha256-file)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL missing value for --sha256-file" >&2; exit 2; }
      SHA256_FILE="$2"; shift 2 ;;
    --x86-sha256-file)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL missing value for --x86-sha256-file" >&2; exit 2; }
      X86_SHA256_FILE="$2"; shift 2 ;;
    --macos-sha256-file)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL missing value for --macos-sha256-file" >&2; exit 2; }
      MACOS_SHA256_FILE="$2"; shift 2 ;;
    --mit-dir)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL missing value for --mit-dir" >&2; exit 2; }
      MIT_DIR="$2"; shift 2 ;;
    --repo-root)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL missing value for --repo-root" >&2; exit 2; }
      REPO_ROOT="$2"; shift 2 ;;
    --base-omc)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL missing value for --base-omc" >&2; exit 2; }
      BASE_OMC="$2"; shift 2 ;;
    --min-apps)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL missing value for --min-apps" >&2; exit 2; }
      MIN_APPS="$2"; shift 2 ;;
    --full-seed)
      FULL_SEED=1; shift ;;
    --gb10)
      RUN_GB10=1; shift ;;
    --check-xid-logs)
      [ $# -ge 3 ] || { echo "STRICT_GATE FAIL --check-xid-logs requires <before_file> <after_file>" >&2; exit 2; }
      CHECK_XID_BEFORE="$2"; CHECK_XID_AFTER="$3"; shift 3 ;;
    --check-board-lease)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL --check-board-lease requires <board_file>" >&2; exit 2; }
      CHECK_BOARD_FILE="$2"; shift 2 ;;
    --check-vram-headroom)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL --check-vram-headroom requires <meminfo_file>" >&2; exit 2; }
      CHECK_MEMINFO_FILE="$2"; shift 2 ;;
    --check-shared-lib)
      [ $# -ge 4 ] || { echo "STRICT_GATE FAIL --check-shared-lib requires <so> <soname> <sym>" >&2; exit 2; }
      CHECK_SHLIB_PATH="$2"; CHECK_SHLIB_SONAME="$3"; CHECK_SHLIB_SYM="$4"; shift 4 ;;
    --check-app-catalog)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL --check-app-catalog requires <catalog_file>" >&2; exit 2; }
      CHECK_APP_CATALOG_FILE="$2"; shift 2 ;;
    --check-omev2-theorems)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL --check-omev2-theorems requires <dis_file>" >&2; exit 2; }
      CHECK_OMEV2_DIS_FILE="$2"; shift 2 ;;
    --check-files-differ)
      [ $# -ge 3 ] || { echo "STRICT_GATE FAIL --check-files-differ requires <file_a> <file_b>" >&2; exit 2; }
      CHECK_DIFF_A="$2"; CHECK_DIFF_B="$3"; shift 3 ;;
    --receipt-json)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL missing value for --receipt-json" >&2; exit 2; }
      RECEIPT_JSON="$2"; shift 2 ;;
    --receipt-tsv)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL missing value for --receipt-tsv" >&2; exit 2; }
      RECEIPT_TSV="$2"; shift 2 ;;
    --timeout)
      [ $# -ge 2 ] || { echo "STRICT_GATE FAIL missing value for --timeout" >&2; exit 2; }
      CMD_TIMEOUT="$2"; shift 2 ;;
    --skip-crucible)
      SKIP_CRUCIBLE=1; shift ;;
    --allow-pre-m8)
      ALLOW_PRE_M8=1; shift ;;
    -h|--help)
      sed -n '2,72p' "$0"
      exit 0 ;;
    -*)
      echo "STRICT_GATE FAIL unknown option: $1" >&2
      exit 2 ;;
    *)
      if [ -z "$OMC" ]; then
        OMC="$1"; shift
      else
        echo "STRICT_GATE FAIL unexpected extra argument: $1" >&2
        exit 2
      fi ;;
  esac
done

case "$MIN_APPS" in
  ''|*[!0-9]*) echo "STRICT_GATE FAIL invalid --min-apps: $MIN_APPS" >&2; exit 2 ;;
esac
case "$CMD_TIMEOUT" in
  ''|*[!0-9]*|0) echo "STRICT_GATE FAIL invalid --timeout: $CMD_TIMEOUT" >&2; exit 2 ;;
esac

abs_path() {
  local p="$1"
  case "$p" in
    /*) printf '%s\n' "$p" ;;
    *) printf '%s/%s\n' "$PWD" "$p" ;;
  esac
}

REPO_ROOT="$(abs_path "$REPO_ROOT")"
[ -n "$OMC" ] || OMC="$REPO_ROOT/seed/out/omc"
OMC="$(abs_path "$OMC")"
[ -n "$OMC_X86" ] || OMC_X86="$REPO_ROOT/seed/out/omc-x86_64"
OMC_X86="$(abs_path "$OMC_X86")"
[ -n "$OMC_MACOS" ] || OMC_MACOS="$REPO_ROOT/seed/out/omc-macos"
OMC_MACOS="$(abs_path "$OMC_MACOS")"
if [ -n "$SHA256_FILE" ]; then SHA256_FILE="$(abs_path "$SHA256_FILE")"; fi
if [ -n "$X86_SHA256_FILE" ]; then X86_SHA256_FILE="$(abs_path "$X86_SHA256_FILE")"; fi
if [ -n "$MACOS_SHA256_FILE" ]; then MACOS_SHA256_FILE="$(abs_path "$MACOS_SHA256_FILE")"; fi
if [ -n "$MIT_DIR" ]; then MIT_DIR="$(abs_path "$MIT_DIR")"; fi
if [ -n "$BASE_OMC" ]; then BASE_OMC="$(abs_path "$BASE_OMC")"; fi
if [ -n "$RECEIPT_JSON" ]; then RECEIPT_JSON="$(abs_path "$RECEIPT_JSON")"; fi
if [ -n "$RECEIPT_TSV" ]; then RECEIPT_TSV="$(abs_path "$RECEIPT_TSV")"; fi

OFFLINE_MODE=0
if [ -n "$CHECK_XID_BEFORE" ]; then
  CHECK_XID_BEFORE="$(abs_path "$CHECK_XID_BEFORE")"
  CHECK_XID_AFTER="$(abs_path "$CHECK_XID_AFTER")"
  OFFLINE_MODE=1
fi
if [ -n "$CHECK_BOARD_FILE" ]; then
  CHECK_BOARD_FILE="$(abs_path "$CHECK_BOARD_FILE")"
  OFFLINE_MODE=1
fi
if [ -n "$CHECK_MEMINFO_FILE" ]; then
  CHECK_MEMINFO_FILE="$(abs_path "$CHECK_MEMINFO_FILE")"
  OFFLINE_MODE=1
fi
if [ -n "$CHECK_SHLIB_PATH" ]; then
  CHECK_SHLIB_PATH="$(abs_path "$CHECK_SHLIB_PATH")"
  OFFLINE_MODE=1
fi
if [ -n "$CHECK_APP_CATALOG_FILE" ]; then
  CHECK_APP_CATALOG_FILE="$(abs_path "$CHECK_APP_CATALOG_FILE")"
  OFFLINE_MODE=1
fi
if [ -n "$CHECK_OMEV2_DIS_FILE" ]; then
  CHECK_OMEV2_DIS_FILE="$(abs_path "$CHECK_OMEV2_DIS_FILE")"
  OFFLINE_MODE=1
fi
if [ -n "$CHECK_DIFF_A" ]; then
  CHECK_DIFF_A="$(abs_path "$CHECK_DIFF_A")"
  CHECK_DIFF_B="$(abs_path "$CHECK_DIFF_B")"
  OFFLINE_MODE=1
fi

if [ "$OFFLINE_MODE" -eq 0 ] && [ ! -x "$OMC" ]; then
  echo "STRICT_GATE FAIL missing executable omc candidate: $OMC" >&2
  exit 2
fi

OS="$(uname -s)"
ARCH="$(uname -m)"
if [ "$OS" != "Linux" ] || [ "$ARCH" != "aarch64" ]; then
  echo "STRICT_GATE FAIL requires Linux aarch64 host (got ${OS}-${ARCH})" >&2
  exit 3
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/omc-strict-work.XXXXXX")"
EMPTY="$(mktemp -d /tmp/omc-strict-empty.XXXXXX)"
EMPTY_X86="$(mktemp -d /tmp/omc-strict-x86-empty.XXXXXX)"
cleanup() {
  rm -rf "$WORK" "$EMPTY" "$EMPTY_X86"
}
trap cleanup EXIT INT TERM

PASS_COUNT=0
FAIL_COUNT=0
NEG_COUNT=0
APPS_BUILT=0
APPS_VERIFIED=0

COLD_SEED_MS=-1
COMPILE_MS=-1
WASM_MS=-1
DISASM_MS=-1
CUBIN_MS=-1
BUILD_APP_MS=-1
CRUCIBLE_MS="-1"
CRUCIBLE_BASE_MS="-1"
GB10_STATUS="NOT_RUN"
OMC_SIZE_BYTES=0
OMC_SHA256=""

# Construct audit patterns dynamically so this file stays strictly MIT-clean and positive-copy.
HOME_USER="drake""stapleton"
PERSONAL_PAT="/home/${HOME_USER}|/Users/${HOME_USER}"
LIC_TAG="SR""CL"
LIC_REF="LicenseRef-${LIC_TAG}"
NEG_PFX="ze""ro"
NEG_PAT="${NEG_PFX}[- ](cu""da|c\\+\\+|py""thon|gc""c|ll""vm|ru""st|ro""cm|li""bc|py""torch|vul""kan|c([^a-z0-9_+]|$))"
BANNED_DOC_PAT="lang""uage-in""dex|lang""uage in""dex|buil""dlang"
SECRET_PAT="-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----|ghp_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|AKIA[0-9A-Z]{16}"

now_ms() {
  local v
  v="$(date +%s%3N 2>/dev/null || true)"
  case "$v" in
    *[!0-9]*|"") printf '%s000\n' "$(date +%s)" ;;
    *) printf '%s\n' "$v" ;;
  esac
}

run_t() {
  timeout --kill-after=10s "${CMD_TIMEOUT}s" "$@"
}

sha256_file() {
  sha256sum "$1" | awk '{print $1}'
}

file_size() {
  wc -c < "$1" | tr -d ' \t\r\n'
}

hex_slice() {
  dd if="$1" bs=1 skip="$2" count="$3" 2>/dev/null | od -An -tx1 | tr -d ' \t\n\r' | tr 'A-F' 'a-f'
}

le_u32() {
  dd if="$1" bs=1 skip="$2" count=4 2>/dev/null | od -An -tu1 | awk '
    { for (i = 1; i <= NF; i++) b[n++] = $i }
    END {
      if (n < 4) { print 0; exit }
      printf "%.0f\n", b[0] + b[1]*256 + b[2]*65536 + b[3]*16777216
    }'
}

b_u8() {
  printf "\\$(printf '%03o' "$(( $1 & 255 ))")"
}

b_u16() {
  b_u8 "$1"
  b_u8 "$(( $1 >> 8 ))"
}

b_u32() {
  b_u8 "$1"
  b_u8 "$(( $1 >> 8 ))"
  b_u8 "$(( $1 >> 16 ))"
  b_u8 "$(( $1 >> 24 ))"
}

b_u64_lo() {
  b_u32 "$1"
  b_u32 0
}

b_zeros() {
  local n="$1" i=0
  while [ "$i" -lt "$n" ]; do
    printf '\000'
    i=$((i + 1))
  done
}

flip_byte() {
  local fb_in="$1" fb_off="$2" fb_out="$3"
  local fb_orig fb_new
  fb_orig="$(od -An -j "$fb_off" -N 1 -tu1 "$fb_in" | tr -d ' \t\n\r')"
  fb_new=$(( fb_orig ^ 1 ))
  {
    if [ "$fb_off" -gt 0 ]; then
      dd if="$fb_in" bs=1 count="$fb_off" 2>/dev/null
    fi
    printf "\\$(printf '%03o' "$fb_new")"
    dd if="$fb_in" bs=1 skip="$((fb_off + 1))" 2>/dev/null
  } > "$fb_out"
}

pass() {
  PASS_COUNT=$((PASS_COUNT + 1))
  printf 'PASS %s\n' "$*"
}

fail() {
  FAIL_COUNT=$((FAIL_COUNT + 1))
  printf 'STRICT_GATE FAIL %s\n' "$*" >&2
  emit_receipt "FAIL" >&2 || true
  exit 1
}

emit_receipt() {
  local verdict="$1"
  local mode_str="strict-omega-2.0"
  [ "$ALLOW_PRE_M8" -eq 1 ] && mode_str="compat-pre-m8"
  local ts_utc
  ts_utc="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  local tsv_hdr tsv_row json_doc
  tsv_hdr="verdict\tmode\tomc_sha256\tomc_bytes\tcold_seed_ms\tcompile_ms\twasm_ms\tdisasm_ms\tcubin_ms\tbuild_app_ms\tcrucible_ms\tcrucible_base_ms\tapps_built\tneg_controls\tpass_count\tfail_count\tgb10_status\ttimestamp_utc"
  tsv_row="${verdict}\t${mode_str}\t${OMC_SHA256}\t${OMC_SIZE_BYTES}\t${COLD_SEED_MS}\t${COMPILE_MS}\t${WASM_MS}\t${DISASM_MS}\t${CUBIN_MS}\t${BUILD_APP_MS}\t${CRUCIBLE_MS}\t${CRUCIBLE_BASE_MS}\t${APPS_BUILT}\t${NEG_COUNT}\t${PASS_COUNT}\t${FAIL_COUNT}\t${GB10_STATUS}\t${ts_utc}"
  json_doc="{\"verdict\":\"${verdict}\",\"mode\":\"${mode_str}\",\"host\":\"${OS}-${ARCH}\",\"omc_sha256\":\"${OMC_SHA256}\",\"omc_bytes\":${OMC_SIZE_BYTES},\"cold_seed_ms\":${COLD_SEED_MS},\"compile_ms\":${COMPILE_MS},\"wasm_ms\":${WASM_MS},\"disasm_ms\":${DISASM_MS},\"cubin_ms\":${CUBIN_MS},\"build_app_ms\":${BUILD_APP_MS},\"crucible_ms\":${CRUCIBLE_MS},\"crucible_base_ms\":${CRUCIBLE_BASE_MS},\"apps_built\":${APPS_BUILT},\"apps_verified\":${APPS_VERIFIED},\"neg_controls\":${NEG_COUNT},\"pass_count\":${PASS_COUNT},\"fail_count\":${FAIL_COUNT},\"gb10_status\":\"${GB10_STATUS}\",\"timestamp_utc\":\"${ts_utc}\"}"
  printf 'STRICT_GATE_TSV_HEADER\t%b\n' "$tsv_hdr"
  printf 'STRICT_GATE_TSV\t%b\n' "$tsv_row"
  printf 'STRICT_GATE_JSON %s\n' "$json_doc"
  if [ -n "$RECEIPT_TSV" ]; then
    printf '%b\n%b\n' "$tsv_hdr" "$tsv_row" > "$RECEIPT_TSV"
  fi
  if [ -n "$RECEIPT_JSON" ]; then
    printf '%s\n' "$json_doc" > "$RECEIPT_JSON"
  fi
}

verify_elf64() {
  local f="$1" want_em_le="$2" label="$3" want_type_le="${4:-}"
  [ -f "$f" ] || fail "$label: missing ELF file $f"
  local sz
  sz="$(file_size "$f")"
  [ "$sz" -ge 64 ] || fail "$label: ELF too small (${sz} B)"
  local ident
  ident="$(hex_slice "$f" 0 7)"
  [ "$ident" = "7f454c46020101" ] || fail "$label: bad ELF64 LE ident ($ident)"
  local em
  em="$(hex_slice "$f" 18 2)"
  [ "$em" = "$want_em_le" ] || fail "$label: bad e_machine=$em (want $want_em_le)"
  if [ -n "$want_type_le" ]; then
    local et
    et="$(hex_slice "$f" 16 2)"
    [ "$et" = "$want_type_le" ] || fail "$label: bad e_type=$et (want $want_type_le)"
  fi
}

verify_macho_arm64_codesig() {
  local f="$1" label="$2"
  [ -f "$f" ] || fail "$label: missing Mach-O file $f"
  local sz
  sz="$(file_size "$f")"
  [ "$sz" -ge 64 ] || fail "$label: Mach-O too small (${sz} B)"
  local hdr
  hdr="$(hex_slice "$f" 0 8)"
  [ "$hdr" = "cffaedfe0c000001" ] || fail "$label: bad Mach-O arm64 header ($hdr)"
  local ncmds sizeofcmds cs_info cs_off cs_sz cs_mag
  ncmds="$(le_u32 "$f" 16)"
  sizeofcmds="$(le_u32 "$f" 20)"
  [ "$ncmds" -gt 0 ] && [ "$sizeofcmds" -ge 16 ] && [ $((32 + sizeofcmds)) -le "$sz" ] \
    || fail "$label: invalid Mach-O load command table (ncmds=$ncmds sizeofcmds=$sizeofcmds sz=$sz)"
  cs_info="$(dd if="$f" bs=1 skip=32 count="$sizeofcmds" 2>/dev/null | od -An -v -tu1 | awk -v ncmds="$ncmds" '
    { for (i = 1; i <= NF; i++) b[n++] = $i }
    END {
      off = 0
      for (c = 0; c < ncmds && off + 8 <= n; c++) {
        cmd = b[off] + b[off+1]*256 + b[off+2]*65536 + b[off+3]*16777216
        csz = b[off+4] + b[off+5]*256 + b[off+6]*65536 + b[off+7]*16777216
        if (csz < 8) break
        if (cmd == 29 && off + 16 <= n) {
          doff = b[off+8] + b[off+9]*256 + b[off+10]*65536 + b[off+11]*16777216
          dsz  = b[off+12] + b[off+13]*256 + b[off+14]*65536 + b[off+15]*16777216
          printf "%u %u\n", doff, dsz
          exit 0
        }
        off += csz
      }
      exit 1
    }')" || fail "$label: missing LC_CODE_SIGNATURE load command"
  cs_off="$(printf '%s' "$cs_info" | awk '{print $1}')"
  cs_sz="$(printf '%s' "$cs_info" | awk '{print $2}')"
  [ "$cs_sz" -ge 12 ] && [ $((cs_off + cs_sz)) -le "$sz" ] \
    || fail "$label: LC_CODE_SIGNATURE range out of bounds (off=$cs_off sz=$cs_sz file=$sz)"
  cs_mag="$(hex_slice "$f" "$cs_off" 4)"
  [ "$cs_mag" = "fade0cc0" ] || fail "$label: bad CSMAGIC_EMBEDDED_SIGNATURE ($cs_mag at $cs_off)"
}

verify_pecoff_efi() {
  local f="$1" want_mach_le="$2" label="$3"
  [ -f "$f" ] || fail "$label: missing PE/COFF file $f"
  local sz
  sz="$(file_size "$f")"
  [ "$sz" -ge 128 ] || fail "$label: PE/COFF too small (${sz} B)"
  local mz
  mz="$(hex_slice "$f" 0 2)"
  [ "$mz" = "4d5a" ] || fail "$label: missing MZ header ($mz)"
  local pe_off
  pe_off="$(le_u32 "$f" 60)"
  [ "$pe_off" -ge 64 ] && [ $((pe_off + 6)) -le "$sz" ] \
    || fail "$label: invalid e_lfanew=$pe_off (file=$sz)"
  local pe_mach
  pe_mach="$(hex_slice "$f" "$pe_off" 6)"
  [ "$pe_mach" = "50450000${want_mach_le}" ] \
    || fail "$label: bad PE signature/machine ($pe_mach, want 50450000${want_mach_le})"
}

verify_cubin_elf() {
  local f="$1" want_fn="$2" label="$3"
  verify_elf64 "$f" "be00" "$label"
  local osabi
  osabi="$(hex_slice "$f" 7 1)"
  [ "$osabi" = "41" ] || fail "$label: bad cubin EI_OSABI=$osabi (want 41)"
  LC_ALL=C grep -q -a -F ".text.${want_fn}" "$f" \
    || fail "$label: cubin missing .text.${want_fn} section"
  LC_ALL=C grep -q -a -F ".note.nv.tkinfo" "$f" \
    || fail "$label: cubin missing .note.nv.tkinfo section"
}

scan_grep_zero() {
  # Fail-closed grep wrapper: succeeds ONLY when grep exits 1 with ZERO bytes on stdout/stderr
  # (preserving trailing newlines and NUL bytes; immune to shell redirection failure).
  local label="$1" gmode="$2" cflag="$3" pat="$4"
  shift 4
  local gopts=(-rn -m 5 --exclude-dir=.git)
  if [ "$gmode" = "E" ]; then
    gopts+=(-E)
  else
    gopts+=(-F)
  fi
  if [ "$cflag" = "i" ]; then
    gopts+=(-i)
  fi
  local gout="" grc=0
  gout="$(
    set +e
    grep "${gopts[@]}" -e "$pat" "$@" 2>&1 | LC_ALL=C tr '\000' '?' 2>&1
    ps=("${PIPESTATUS[@]}")
    printf 'X'
    if [ "${ps[1]:-1}" -ne 0 ]; then exit 125; fi
    exit "${ps[0]:-125}"
  )" || grc=$?
  if [ "$grc" -eq 0 ]; then
    gout="${gout%X}"
    fail "${label}: $(printf '%s\n' "$gout" | head -n 3)"
  elif [ "$grc" -eq 1 ]; then
    if [ "$gout" != "X" ]; then
      gout="${gout%X}"
      local gbytes="${#gout}" gline
      gline="$(printf '%s' "$gout" | head -n 2 | tr '\r\n' '  ')"
      fail "${label}: unexpected grep diagnostic on rc=1 (bytes=${gbytes}: ${gline})"
    fi
  else
    gout="${gout%X}"
    fail "${label}: scanner error rc=${grc} ($(printf '%s\n' "$gout" | head -n 2))"
  fi
}

find_zero_matches() {
  # Fail-closed find wrapper: captures find exit status separately BEFORE checking hits.
  # Fails on ANY traversal error (rc != 0) AND on any matching path.
  local label="$1" outf="$2"
  shift 2
  local frc=0
  find "$@" > "$outf" 2>"${outf}.err" || frc=$?
  if [ "$frc" -ne 0 ]; then
    fail "${label}: find traversal error rc=${frc} ($(head -n 2 "${outf}.err"))"
  fi
  if [ -s "$outf" ]; then
    fail "${label}: $(head -n 3 "$outf")"
  fi
}

assert_files_differ() {
  # Fail-closed cmp wrapper: succeeds ONLY when both files are regular readable files,
  # cmp exits 1, and cmp emits ZERO bytes on stdout/stderr (preserving trailing newlines and NULs).
  local fa="$1" fb="$2" label="$3"
  [ -f "$fa" ] && [ -r "$fa" ] || fail "${label}: missing or unreadable file ${fa}"
  [ -f "$fb" ] && [ -r "$fb" ] || fail "${label}: missing or unreadable file ${fb}"
  local cmp_out="" crc=0
  cmp_out="$(
    set +e
    cmp -s "$fa" "$fb" 2>&1 | LC_ALL=C tr '\000' '?' 2>&1
    ps=("${PIPESTATUS[@]}")
    printf 'X'
    if [ "${ps[1]:-1}" -ne 0 ]; then exit 125; fi
    exit "${ps[0]:-125}"
  )" || crc=$?
  if [ "$crc" -eq 1 ]; then
    if [ "$cmp_out" != "X" ]; then
      cmp_out="${cmp_out%X}"
      local dbytes="${#cmp_out}" dline
      dline="$(printf '%s' "$cmp_out" | tr '\r\n' '  ')"
      fail "${label}: unexpected cmp diagnostic on rc=1 (bytes=${dbytes}: ${dline})"
    fi
    return 0
  elif [ "$crc" -eq 0 ]; then
    fail "${label}: files unexpectedly identical"
  else
    cmp_out="${cmp_out%X}"
    local eline
    eline="$(printf '%s' "$cmp_out" | head -n 2 | tr '\r\n' '  ')"
    fail "${label}: cmp error rc=${crc} (${eline})"
  fi
}

EXPECTED_STRICT_APPS=(
  spark-iort-audit spark-iort-patch spark-bar0-ident spark-vfio-probe
  spark-vfio-boot spark-vfio-compute
  diffusion-gb10 diffusion-av diffusion-cpu omav-tool diffusion-parity
  llm-gb10
  gpu-prof gpu-omtrace gpu-tilelab gpu-dagsim
  libcuda-emit libcudart-emit libcublas-emit libcublaslt-emit
  rv64-sim oxir-check pjrt-x86-emit ommp-morph
  amd-kfd-launch amd-rdna amd-serve intel-xe-launch intel-xe3-launch
  spirv-val spirv-run multi-vendor-qual
  bridge-shlib bridge-native bridge-toc
  omega-mcp agent-maintenance-mcp agent-qa-mcp astra-cortex-mcp
  harness-guard harness-law harness-pulse harness-lint harness-cli omega-inspector
  aien-supervise aien-supervise-root aegis-core ipl ipl-landrec release-gate
  omega-router zinga evidentia-v2
  atlas
  fleet-watch-server fleet-watch-agent fleet-watch-keygen fleet-watch-mirror
  droid-node droid-relay droid-funnel droid-bazinga-bridge
  telepathy-udp telepathy-l2 droid-hub
  droid-compiler-fresh droid-harness-fresh droid-mcp-fresh
  droid-aegis-mirrors droid-services-sites droid-workspace-fresh
  omega-stack-init
  clr-vm
  ip-shield we-the-users
  omega-commons omega-fhe omega-fhe-check omega-zk aien-provenance
  halo-zk-blind halo-pq-crypto halo-exit-server halo-exit-client
  memlend-server memlend-cli hailo-sovereign
  omarc omds omkc
  aienux-spark-efi aienux-spark-efi-qemu aienux-allen-fw
  aienux-spark-image aienux-imac-image aienux-mk-qemu-disk aienux-spec-audit
  aienux-allen aienux-watchdog aienux-nvme aienux-rtl8127 aienux-tcpd
  aienux-immune aienux-immune-vaccine aienux-atlas aienux-debugger aienux-pi-register
  aienos-serve aienos-hud aienos-forge-app aienos-verdant-neural aienos-verdant-raster
  aienos-vram aienos-aqm aienos-cortex aienos-cortex-import aienos-mind4d aienos-mind4d-cli
  aienos-evidentia-store aienos-proc aienos-ollm aienos-ollm-gb10 aienos-loom aienos-immortal
  aienos-halo aienos-halo-omsd aienos-edge aienos-omega-field aienos-telepathy-mac
  sym omega-cg gguf-tok glm54-serve
)

verify_app_catalog_file() {
  local cat_file="$1"
  [ -f "$cat_file" ] && [ -s "$cat_file" ] || fail "1D --build-app list empty or missing: $cat_file"
  local parsed_out="$WORK/app_catalog_parsed.txt"
  local parsed_err="$WORK/app_catalog_parsed.err"
  local arc=0
  awk '
    /^[[:space:]]*$/ { next }
    /^[[:space:]]/ {
      if ($0 !~ /^  [a-z0-9][a-z0-9_-]+[[:space:]]+[^[:space:]]/) {
        printf "malformed entry line %d: %s\n", NR, $0 > "/dev/stderr"
        exit 2
      }
      print $1
      next
    }
    /:[[:space:]]*$/ { next }
    {
      printf "unexpected non-header line %d: %s\n", NR, $0 > "/dev/stderr"
      exit 3
    }
  ' "$cat_file" > "$parsed_out" 2>"$parsed_err" || arc=$?
  if [ "$arc" -ne 0 ]; then
    fail "1D --build-app list $(head -n 1 "$parsed_err")"
  fi
  mapfile -t APP_LIST < "$parsed_out"
  APP_TOTAL="${#APP_LIST[@]}"
  local uniq_out="$WORK/app_catalog_uniq.txt"
  local src=0
  LC_ALL=C sort -u "$parsed_out" > "$uniq_out" 2>"$WORK/app_catalog_uniq.err" || src=$?
  [ "$src" -eq 0 ] || fail "1D --build-app list sort error rc=${src}"
  APP_UNIQ="$(wc -l < "$uniq_out" | tr -d ' ')"
  [ "$APP_TOTAL" -eq "$APP_UNIQ" ] || fail "1D --build-app list contains duplicate app names ($APP_TOTAL != $APP_UNIQ)"
  [ "$APP_TOTAL" -ge "$MIN_APPS" ] \
    || fail "1D --build-app list has $APP_TOTAL apps (strict minimum: $MIN_APPS)"
  if [ "$ALLOW_PRE_M8" -eq 0 ]; then
    local expected_count="${#EXPECTED_STRICT_APPS[@]}"
    # grep -q can close a pipe mid-printf and trip pipefail for a valid app.
    local expected_out="$WORK/app_catalog_expected.txt"
    printf '%s\n' "${EXPECTED_STRICT_APPS[@]}" > "$expected_out"
    local listed_app req_app
    for listed_app in "${APP_LIST[@]}"; do
      if ! grep -Fxq -- "$listed_app" "$expected_out"; then
        fail "1D --build-app list contains unexpected extra app: ${listed_app}"
      fi
    done
    for req_app in "${EXPECTED_STRICT_APPS[@]}"; do
      if ! grep -Fxq -- "$req_app" "$parsed_out"; then
        fail "1D --build-app list missing required Omega 2.0 embedded app: ${req_app}"
      fi
    done
    [ "$APP_UNIQ" -eq "$expected_count" ] \
      || fail "1D --build-app list count mismatch (got=${APP_UNIQ} want exact ${expected_count})"
  fi
}

verify_omev2_theorems_dis() {
  # Parse evidentia_store disassemble output with 0-indexed name/expr tables (zero regex wildcards).
  # Verifies exact compiled declaration names AND exact decoded proposition ASTs for all 3 user theorems.
  local dis_file="$1"
  [ -f "$dis_file" ] && [ -s "$dis_file" ] || fail "1B UNCOL .omev2 disassembly missing or empty: $dis_file"
  local chk_out="$WORK/omev2_thm_chk.err"
  local trc=0
  awk '
    BEGIN {
      n_cnt = 0
      e_cnt = 0
      want_prop["User.two_plus_three"] = "(app (app (app Eq Nat) (app (app Uncol.add (app Nat.succ (app Nat.succ Nat.zero))) (app Nat.succ (app Nat.succ (app Nat.succ Nat.zero))))) (app Nat.succ (app Nat.succ (app Nat.succ (app Nat.succ (app Nat.succ Nat.zero))))))"
      want_prop["User.add_zero_r"] = "(forall Nat (app (app (app Eq Nat) (app (app Uncol.add (bvar 0)) Nat.zero)) (bvar 0)))"
      want_prop["User.add_comm_nat"] = "(forall Nat (forall Nat (app (app (app Eq Nat) (app (app Uncol.add (bvar 1)) (bvar 0))) (app (app Uncol.add (bvar 0)) (bvar 1)))))"
    }
    /^name / {
      idx = n_cnt++
      p = index($0, "; ")
      nm[idx] = (p > 0) ? substr($0, p + 2) : ""
      next
    }
    /^(sort|bvar|const|app|fun|forall|let) / {
      ek[e_cnt] = $1
      e1[e_cnt] = $2; e2[e_cnt] = $3; e3[e_cnt] = $4; e4[e_cnt] = $5; e5[e_cnt] = $6
      e_cnt++
      next
    }
    function render(id, depth,   k) {
      if (depth > 64) return "<DEPTH>"
      if (!(id in ek)) return "<OOB:" id ">"
      k = ek[id]
      if (k == "bvar") return "(bvar " e2[id] ")"
      if (k == "const") return ((e2[id] + 0) in nm) ? nm[e2[id] + 0] : "<NONAME:" e2[id] ">"
      if (k == "sort") return "(sort " e2[id] ")"
      if (k == "app") return "(app " render(e2[id] + 0, depth + 1) " " render(e3[id] + 0, depth + 1) ")"
      if (k == "forall") return "(forall " render(e3[id] + 0, depth + 1) " " render(e4[id] + 0, depth + 1) ")"
      if (k == "fun") return "(fun " render(e3[id] + 0, depth + 1) " " render(e4[id] + 0, depth + 1) ")"
      return "<UNK:" k ">"
    }
    /^theorem / {
      nid = $3 + 0
      tname = (nid in nm) ? nm[nid] : ""
      p = index($0, "; ")
      cname = (p > 0) ? substr($0, p + 2) : ""
      if (tname != cname) {
        printf "comment/name_id mismatch (%s != %s)\n", cname, tname
        exit 2
      }
      if (tname in want_prop) {
        if (tname in seen_prop) {
          printf "duplicate compiled theorem %s\n", tname
          exit 3
        }
        got = render($6 + 0, 0)
        if (got != want_prop[tname]) {
          printf "compiled proposition mismatch for %s (got=%s)\n", tname, got
          exit 4
        }
        seen_prop[tname] = 1
      }
    }
    END {
      want_order[1] = "User.two_plus_three"
      want_order[2] = "User.add_zero_r"
      want_order[3] = "User.add_comm_nat"
      for (oi = 1; oi <= 3; oi++) {
        k = want_order[oi]
        if (!(k in seen_prop)) {
          printf "missing compiled theorem %s\n", k
          exit 5
        }
      }
    }
  ' "$dis_file" > "$chk_out" 2>&1 || trc=$?
  [ "$trc" -eq 0 ] || fail "1B UNCOL .omev2 compiled theorem verification failed: $(head -n 1 "$chk_out")"
}

verify_shared_lib() {
  local f="$1" want_soname="$2" want_sym="$3" label="$4"
  verify_elf64 "$f" "b700" "$label" "0300"
  command -v readelf >/dev/null 2>&1 || fail "$label: readelf missing on host"
  local dyn syms
  # Drain each readelf listing. With pipefail an early matching exit
  # can give printf SIGPIPE and turn a present export into a failure.
  dyn="$(run_t readelf -d "$f" 2>&1)" || fail "$label: readelf -d failed"
  printf '%s\n' "$dyn" | awk -v want="[${want_soname}]" '
    $2 == "(SONAME)" && $3 == "Library" && $4 == "soname:" && $5 == want { found = 1 }
    END { exit(found ? 0 : 1) }
  ' || fail "$label: DT_SONAME mismatch on (SONAME) row (want [${want_soname}])"
  syms="$(run_t readelf -D -s -W "$f" 2>&1)" || fail "$label: readelf -D -s failed"
  printf '%s\n' "$syms" | awk -v sym="$want_sym" '
    $4 == "FUNC" && $5 == "GLOBAL" && $7 != "UND" && NF >= 8 {
      nm = $8
      sub(/@@.*$/, "", nm)
      if (nm == sym) { found = 1 }
    }
    END { exit(found ? 0 : 1) }
  ' || fail "$label: missing defined GLOBAL FUNC export ${want_sym}"
}

pid_in_ancestors() {
  local target_pid="$1" cur="$$" depth=0 ppid=""
  while [ "$depth" -lt 64 ] && [ -n "$cur" ] && [ "$cur" -gt 1 ]; do
    if [ "$cur" -eq "$target_pid" ]; then
      return 0
    fi
    if [ ! -r "/proc/${cur}/stat" ]; then
      return 1
    fi
    ppid="$(awk '{ sub(/^.*\) [^ ]+ /, ""); print $1 }' "/proc/${cur}/stat" 2>/dev/null || true)"
    case "$ppid" in
      ''|*[!0-9]*) return 1 ;;
    esac
    [ "$ppid" -ne "$cur" ] || return 1
    cur="$ppid"
    depth=$((depth + 1))
  done
  return 1
}

verify_gb10_vram_headroom() {
  local meminfo_file="${1:-/proc/meminfo}"
  local min_mib="${GB10_MIN_MEM_AVAIL_MIB:-512}"
  case "$min_mib" in
    ''|*[!0-9]*) fail "6A invalid GB10_MIN_MEM_AVAIL_MIB=${min_mib}" ;;
  esac
  [ -r "$meminfo_file" ] || fail "6A unreadable meminfo file: $meminfo_file"
  local avail_kb
  avail_kb="$(awk '$1 == "MemAvailable:" { print $2; exit }' "$meminfo_file")"
  case "$avail_kb" in
    ''|*[!0-9]*) fail "6A missing MemAvailable in $meminfo_file" ;;
  esac
  MEM_AVAIL_MIB=$((avail_kb / 1024))
  [ "$MEM_AVAIL_MIB" -ge "$min_mib" ] \
    || fail "6A insufficient unified memory headroom (${MEM_AVAIL_MIB} MiB < ${min_mib} MiB floor; keeping live jobs safe)"
}

verify_gb10_board_lease() {
  local board_file="$1"
  [ -f "$board_file" ] && [ -r "$board_file" ] || fail "6A missing or unreadable GPU lease board file: $board_file"
  local last_ev ev_verb
  # Concurrent holders interleave events. Follow this holder through release,
  # retaining the latest event for the legacy unscoped offline checks.
  last_ev="$(awk -v owner="${GB10_LEASE_HOLDER:-}" -v pid="${GB10_LEASE_PID:-}" '
    /^[[:space:]]*-[[:space:]]+[0-9T:Z.+-]+[[:space:]]+(CLAIM|RELEASE)[[:space:]]/ {
      is_gpu = 0
      for (i = 4; i <= NF; i++) {
        if ($i == "board_ref=gpu" || $i == "dev_mask=1") { is_gpu = 1; break }
      }
      if (!is_gpu) next
      last = $0
      if (owner != "" && pid != "") {
        for (i = 4; i <= NF; i++) if ($i == "holder=" owner) own = $0
      }
    }
    END { if (own != "") print own; else if (last != "") print last }
  ' "$board_file")" || fail "6A failed to parse GPU lease board file: $board_file"
  [ -n "$last_ev" ] || fail "6A no GPU lease events found on $board_file"
  ev_verb="$(printf '%s\n' "$last_ev" | awk '{print $3}')"
  [ "$ev_verb" = "CLAIM" ] || fail "6A no active GPU CLAIM on $board_file (latest event: $last_ev)"

  local parsed_fields prc=0
  parsed_fields="$(printf '%s\n' "$last_ev" | awk '
    {
      for (i = 4; i <= NF; i++) {
        eq = index($i, "=")
        if (eq <= 1) continue
        k = substr($i, 1, eq - 1)
        v = substr($i, eq + 1)
        if (k == "mode" || k == "dev_mask" || k == "pid" || k == "ttl" || k == "ts" || k == "board_ref" || k == "holder") {
          if (k in seen) exit 2
          seen[k] = 1
          val[k] = v
        }
      }
    }
    END {
      printf "%s\037%s\037%s\037%s\037%s\037%s\037%s\n", val["mode"], val["dev_mask"], val["board_ref"], val["pid"], val["ttl"], val["ts"], val["holder"]
    }
  ')" || prc=$?
  [ "$prc" -eq 0 ] || fail "6A duplicate or malformed fields in GPU CLAIM: $last_ev"

  local claim_mode claim_dev_mask claim_board_ref claim_pid claim_ttl claim_ts claim_holder now_s ts_val ttl_val
  IFS=$'\x1f' read -r claim_mode claim_dev_mask claim_board_ref claim_pid claim_ttl claim_ts claim_holder <<< "$parsed_fields"

  case "$claim_mode" in
    shared)
      [ -n "${GB10_LEASE_PID:-}" ] && [ -n "${GB10_LEASE_HOLDER:-}" ] ||
        fail "6A shared GPU claim requires a pinned PID and holder" ;;
    exclusive) [ "$RUN_GB10" -eq 0 ] || fail "6A live verification requires shared access" ;;
    *) fail "6A unknown GPU CLAIM mode" ;;
  esac
  [ "$claim_dev_mask" = "1" ] || fail "6A GPU CLAIM dev_mask=${claim_dev_mask:-<missing>} != 1 ($last_ev)"
  [ "$claim_board_ref" = "gpu" ] || fail "6A GPU CLAIM board_ref=${claim_board_ref:-<missing>} != gpu ($last_ev)"
  case "$claim_pid" in
    ''|*[!0-9]*) fail "6A malformed pid in GPU CLAIM: $last_ev" ;;
  esac
  [ "$claim_pid" -gt 0 ] || fail "6A non-positive pid in GPU CLAIM: $last_ev"
  [ -n "$claim_holder" ] || fail "6A missing holder in GPU CLAIM: $last_ev"
  case "$claim_ttl" in
    ''|*[!0-9]*) fail "6A missing or malformed ttl in GPU CLAIM: $last_ev" ;;
  esac
  [ "$claim_ttl" -gt 0 ] || fail "6A non-positive ttl in GPU CLAIM: $last_ev"
  case "$claim_ts" in
    ''|*[!0-9]*) fail "6A missing or malformed ts in GPU CLAIM: $last_ev" ;;
  esac
  [ "$claim_ts" -gt 0 ] || fail "6A non-positive ts in GPU CLAIM: $last_ev"

  now_s="$(date -u +%s)"
  ts_val=$((10#$claim_ts))
  ttl_val=$((10#$claim_ttl))
  [ "$ts_val" -le "$now_s" ] \
    || fail "6A GPU CLAIM timestamp is in the future (ts=${claim_ts} now=${now_s})"
  [ "$now_s" -lt $((ts_val + ttl_val)) ] \
    || fail "6A GPU CLAIM expired (ts=${claim_ts} ttl=${claim_ttl} now=${now_s})"

  kill -0 "$claim_pid" 2>/dev/null \
    || fail "6A GPU CLAIM pid=${claim_pid} is not alive ($last_ev)"
  pid_in_ancestors "$claim_pid" \
    || fail "6A active GPU CLAIM belongs to foreign pid=${claim_pid} holder=${claim_holder}; refuse preemption"
  if [ -n "${GB10_LEASE_PID:-}" ]; then
    [ "$claim_pid" = "$GB10_LEASE_PID" ] \
      || fail "6A GPU CLAIM pid=${claim_pid} != GB10_LEASE_PID=${GB10_LEASE_PID}"
  fi
  if [ -n "${GB10_LEASE_HOLDER:-}" ]; then
    [ "$claim_holder" = "$GB10_LEASE_HOLDER" ] \
      || fail "6A GPU CLAIM holder=${claim_holder} != GB10_LEASE_HOLDER=${GB10_LEASE_HOLDER}"
  fi
}

dmesg_baseline_state() {
  # Parse max monotonic kernel timestamp "[  sec.usec]" and NVRM: Xid multiplicity at that timestamp.
  # Fails closed (exit 1) if zero timestamped lines are present.
  awk '
    BEGIN { found = 0; max_s = 0; max_u = 0; max_upad = "000000"; xid_at_max = 0 }
    {
      if (match($0, /^[[:space:]]*\[[[:space:]]*[0-9]+\.[0-9]+\]/)) {
        tok = substr($0, RSTART, RLENGTH)
        gsub(/^[^0-9]+|\][[:space:]]*$/, "", tok)
        split(tok, p, ".")
        sec_str = p[1]; sub(/^0+/, "", sec_str); sec = (sec_str == "" ? 0 : sec_str + 0)
        upad = p[2]
        while (length(upad) < 6) upad = upad "0"
        if (length(upad) > 6) upad = substr(upad, 1, 6)
        u_str = upad; sub(/^0+/, "", u_str); usec = (u_str == "" ? 0 : u_str + 0)
        is_xid = (index($0, "NVRM: Xid") > 0) ? 1 : 0
        if (!found || sec > max_s || (sec == max_s && usec > max_u)) {
          found = 1; max_s = sec; max_u = usec; max_upad = upad; xid_at_max = is_xid
        } else if (sec == max_s && usec == max_u && is_xid) {
          xid_at_max++
        }
      }
    }
    END {
      if (!found) exit 1
      printf "%d %d %s %d\n", max_s, max_u, max_upad, xid_at_max
    }
  '
}

dmesg_check_post() {
  # Verify monotonic clock continuity (max_ts_after >= (ts0_s, ts0_u)) and count new NVRM: Xid lines:
  #   - any NVRM: Xid strictly newer than (ts0_s, ts0_u), OR
  #   - any excess NVRM: Xid multiplicity at exact timestamp (ts0_s, ts0_u) above xid_at_ts0, OR
  #   - any untimestamped NVRM: Xid line.
  # Exit codes: 0 ok (prints new_xids), 2 zero timestamped lines, 3 monotonic clock regression.
  local ts0_s="$1" ts0_u="$2" xid_at_ts0="$3"
  awk -v ts0_s="$ts0_s" -v ts0_u="$ts0_u" -v xid_at_ts0="$xid_at_ts0" '
    BEGIN { found_ts = 0; max_s = 0; max_u = 0; newer_xids = 0; eq_xids = 0 }
    {
      has_ts = 0
      if (match($0, /^[[:space:]]*\[[[:space:]]*[0-9]+\.[0-9]+\]/)) {
        tok = substr($0, RSTART, RLENGTH)
        gsub(/^[^0-9]+|\][[:space:]]*$/, "", tok)
        split(tok, p, ".")
        sec_str = p[1]; sub(/^0+/, "", sec_str); sec = (sec_str == "" ? 0 : sec_str + 0)
        upad = p[2]
        while (length(upad) < 6) upad = upad "0"
        if (length(upad) > 6) upad = substr(upad, 1, 6)
        u_str = upad; sub(/^0+/, "", u_str); usec = (u_str == "" ? 0 : u_str + 0)
        if (!found_ts || sec > max_s || (sec == max_s && usec > max_u)) {
          max_s = sec; max_u = usec
        }
        found_ts = 1
        has_ts = 1
      }
      if (index($0, "NVRM: Xid") > 0) {
        if (!has_ts || sec > ts0_s || (sec == ts0_s && usec > ts0_u)) {
          newer_xids++
        } else if (sec == ts0_s && usec == ts0_u) {
          eq_xids++
        }
      }
    }
    END {
      if (!found_ts) exit 2
      if (max_s < ts0_s || (max_s == ts0_s && max_u < ts0_u)) exit 3
      eq_excess = (eq_xids > xid_at_ts0) ? (eq_xids - xid_at_ts0) : 0
      printf "%d\n", newer_xids + eq_excess
    }
  '
}

if [ -n "$CHECK_XID_BEFORE" ]; then
  [ -f "$CHECK_XID_BEFORE" ] && [ -f "$CHECK_XID_AFTER" ] \
    || fail "6B --check-xid-logs missing file(s): $CHECK_XID_BEFORE $CHECK_XID_AFTER"
  TS0_LINE="$(dmesg_baseline_state < "$CHECK_XID_BEFORE")" \
    || fail "6B dmesg baseline contains zero timestamped lines"
  TS0_SEC="$(printf '%s' "$TS0_LINE" | awk '{print $1}')"
  TS0_USEC="$(printf '%s' "$TS0_LINE" | awk '{print $2}')"
  TS0_UPAD="$(printf '%s' "$TS0_LINE" | awk '{print $3}')"
  TS0_XIDS="$(printf '%s' "$TS0_LINE" | awk '{print $4}')"
  xrc=0
  XID_DELTA="$(dmesg_check_post "$TS0_SEC" "$TS0_USEC" "$TS0_XIDS" < "$CHECK_XID_AFTER")" || xrc=$?
  if [ "$xrc" -eq 2 ]; then
    fail "6E dmesg post-run contains zero timestamped lines"
  elif [ "$xrc" -eq 3 ]; then
    fail "6E dmesg monotonic clock regression (max_ts_after < ${TS0_SEC}.${TS0_UPAD})"
  elif [ "$xrc" -ne 0 ]; then
    fail "6E dmesg post-run check failed (rc=${xrc})"
  fi
  [ "$XID_DELTA" -eq 0 ] \
    || fail "6E non-zero XID_DELTA=${XID_DELTA} (new NVRM: Xid at/after ${TS0_SEC}.${TS0_UPAD})"
  printf 'XID_CHECK_PASS xid_delta=0 baseline_ts=%s.%s baseline_xids_at_ts=%s\n' \
    "$TS0_SEC" "$TS0_UPAD" "$TS0_XIDS"
  exit 0
fi

if [ -n "$CHECK_BOARD_FILE" ]; then
  verify_gb10_board_lease "$CHECK_BOARD_FILE"
  printf 'BOARD_LEASE_CHECK_PASS board=%s\n' "$CHECK_BOARD_FILE"
  exit 0
fi

if [ -n "$CHECK_MEMINFO_FILE" ]; then
  verify_gb10_vram_headroom "$CHECK_MEMINFO_FILE"
  printf 'VRAM_HEADROOM_CHECK_PASS mem_avail_mib=%s\n' "$MEM_AVAIL_MIB"
  exit 0
fi

if [ -n "$CHECK_SHLIB_PATH" ]; then
  verify_shared_lib "$CHECK_SHLIB_PATH" "$CHECK_SHLIB_SONAME" "$CHECK_SHLIB_SYM" "offline shared lib"
  printf 'SHLIB_CHECK_PASS path=%s soname=%s sym=%s\n' \
    "$CHECK_SHLIB_PATH" "$CHECK_SHLIB_SONAME" "$CHECK_SHLIB_SYM"
  exit 0
fi

if [ -n "$CHECK_APP_CATALOG_FILE" ]; then
  verify_app_catalog_file "$CHECK_APP_CATALOG_FILE"
  printf 'APP_CATALOG_CHECK_PASS count=%s\n' "$APP_UNIQ"
  exit 0
fi

if [ -n "$CHECK_OMEV2_DIS_FILE" ]; then
  verify_omev2_theorems_dis "$CHECK_OMEV2_DIS_FILE"
  printf 'OMEV2_THEOREMS_CHECK_PASS file=%s\n' "$CHECK_OMEV2_DIS_FILE"
  exit 0
fi

if [ -n "$CHECK_DIFF_A" ]; then
  assert_files_differ "$CHECK_DIFF_A" "$CHECK_DIFF_B" "offline files-differ"
  printf 'FILES_DIFFER_CHECK_PASS a=%s b=%s\n' "$CHECK_DIFF_A" "$CHECK_DIFF_B"
  exit 0
fi

emit_min_oir_v9() {
  # 238-byte canonical OSC1IR v9 fixture (f0: (a*b+c)*8, export f1: call f0(3,4,5))
  for b in \
    79 83 67 49 73 82 0 9 111 109 101 103 97 46 110 103 \
    46 105 114 46 118 49 0 0 0 0 0 0 0 0 0 0 \
    2 0 0 0 0 0 3 0 0 0 8 0 0 0 8 0 \
    0 0 8 0 0 0 8 0 0 0 1 0 0 0 0 0 \
    0 0 5 0 0 0 12 8 0 0 0 1 0 0 0 2 \
    0 0 0 10 8 0 0 0 4 0 0 0 3 0 0 0 \
    1 8 0 0 0 8 0 0 0 0 0 0 0 12 8 0 \
    0 0 5 0 0 0 6 0 0 0 63 0 0 0 0 0 \
    0 0 0 7 0 0 0 2 0 0 0 0 0 8 0 0 \
    0 1 0 0 0 0 0 0 0 5 0 0 0 1 8 0 \
    0 0 3 0 0 0 0 0 0 0 1 8 0 0 0 4 \
    0 0 0 0 0 0 0 1 8 0 0 0 5 0 0 0 \
    0 0 0 0 64 8 0 0 0 3 0 0 0 0 0 0 \
    0 0 0 0 0 1 0 0 0 2 0 0 0 3 0 0 \
    0 63 0 0 0 0 4 0 0 0 5 0 0 0
  do
    b_u8 "$b"
  done
}

emit_min_oxir_v1() {
  # Minimal valid OXIR01 v1 binary (1 RESIDENT_SRAM region, 2 nodes, 1 edge)
  printf 'OXIR01\000\000'
  b_u32 1
  printf 'omega.x.ir.v1\000\000\000'
  b_u32 1; b_u32 2; b_u32 1
  b_u64_lo 1
  # region: tier=0 spill=0 router=1 cflags=1 smem=16384 l2=0 regs=28 codeb=4096 hotb=16384
  #         stages=0 wd=2048 wk=12 wbanks=1 specf=7 ncnt=2
  b_u8 0; b_u8 0; b_u8 1; b_u8 1
  b_u32 16384; b_u32 0; b_u32 28; b_u32 4096
  b_u32 16384; b_u32 0; b_u32 2048; b_u32 12
  b_u32 1; b_u32 7; b_u32 2
  # node 0: reg=0 op=6 space=1 access=0 in_loop=1 hop=0 origin=0 slot=0 bits=32
  b_u16 0; b_u8 6; b_u8 1; b_u8 0; b_u8 1; b_u8 0; b_u8 0; b_u32 0; b_u32 32; b_zeros 32
  # node 1: reg=0 op=7 space=0 access=1 in_loop=1 hop=0 origin=0 slot=0 bits=32
  b_u16 0; b_u8 7; b_u8 0; b_u8 1; b_u8 1; b_u8 0; b_u8 0; b_u32 0; b_u32 32; b_zeros 32
  # edge: src=0 dst=1 kind=0 slot_tag=0
  b_u32 0; b_u32 1; b_u8 0; b_u8 0; b_u16 0; b_u32 0
}

QEMU_X86="$(command -v qemu-x86_64 2>/dev/null || true)"
NODE_BIN="$(command -v node 2>/dev/null || true)"
SPIRV_VAL="$(command -v spirv-val 2>/dev/null || true)"
SPIRV_DIS="$(command -v spirv-dis 2>/dev/null || true)"
INSPECTOR_BIN="${INSPECTOR_BIN:-}"
if [ -z "$INSPECTOR_BIN" ]; then
  if [ -x "$HOME/.local/bin/omega-inspector" ]; then
    INSPECTOR_BIN="$HOME/.local/bin/omega-inspector"
  else
    INSPECTOR_BIN="$(command -v omega-inspector 2>/dev/null || true)"
  fi
fi
EVIDENTIA_STORE="${EVIDENTIA_STORE:-}"
if [ -z "$EVIDENTIA_STORE" ]; then
  if [ -x "$HOME/.local/bin/evidentia_store" ]; then
    EVIDENTIA_STORE="$HOME/.local/bin/evidentia_store"
  else
    EVIDENTIA_STORE="$(command -v evidentia_store 2>/dev/null || true)"
  fi
fi
EVIDENTIA_KERNEL="${EVIDENTIA_KERNEL:-}"
if [ -z "$EVIDENTIA_KERNEL" ]; then
  if [ -x "$HOME/.local/bin/evidentia_kernel_v2" ]; then
    EVIDENTIA_KERNEL="$HOME/.local/bin/evidentia_kernel_v2"
  else
    EVIDENTIA_KERNEL="$(command -v evidentia_kernel_v2 2>/dev/null || true)"
  fi
fi

[ -n "$NODE_BIN" ] || fail "node is required for WebAssembly.validate/Instance oracle"
if [ "$ALLOW_PRE_M8" -eq 0 ]; then
  [ -n "$SPIRV_VAL" ] || fail "spirv-val is required in strict Omega 2.0 mode"
  [ -n "$SPIRV_DIS" ] || fail "spirv-dis is required in strict Omega 2.0 mode"
fi

OMC_SIZE_BYTES="$(file_size "$OMC")"
OMC_SHA256="$(sha256_file "$OMC")"

# Copy ONLY the candidate omc binary into the pristine empty directory.
cp "$OMC" "$EMPTY/omc"
chmod 755 "$EMPTY/omc"
[ "$(ls -A "$EMPTY" | wc -l | tr -d ' ')" -eq 1 ] || fail "empty isolation dir polluted before start"

# Optional chips argument ONLY in explicit --allow-pre-m8 compatibility mode.
CHIPS_ARG=()
if [ "$ALLOW_PRE_M8" -eq 1 ] && [ -f "$REPO_ROOT/seed/ng/target/chips.tsv" ]; then
  CHIPS_ARG=(--chips "$REPO_ROOT/seed/ng/target/chips.tsv")
fi

# Detect optional M7/M8/UNCOL capabilities ONLY when --allow-pre-m8 is explicitly enabled.
HAS_M7_CUBIN=1
HAS_M7_DISASM=1
HAS_M8_TOOLS=1
HAS_UNCOL=1
if [ "$ALLOW_PRE_M8" -eq 1 ]; then
  HAS_M7_CUBIN=0
  HAS_M7_DISASM=0
  HAS_M8_TOOLS=0
  HAS_UNCOL=0
  p_cb_rc=0; p_dis_rc=0; p_app_rc=0; p_lang_rc=0
  (cd "$EMPTY" && run_t ./omc --target sm121 "${CHIPS_ARG[@]}" --op rope_f32 --cubin < /dev/null > "$WORK/probe_cb.bin" 2>"$WORK/probe_cb.err") || p_cb_rc=$?
  (cd "$EMPTY" && run_t ./omc --disasm sm121 < /dev/null > /dev/null 2>"$WORK/probe_dis.err") || p_dis_rc=$?
  (cd "$EMPTY" && run_t ./omc --build-app list > "$WORK/probe_apps.txt" 2>"$WORK/probe_apps.err") || p_app_rc=$?
  (cd "$EMPTY" && run_t ./omc --print-langs > "$WORK/probe_langs.tsv" 2>"$WORK/probe_langs.err") || p_lang_rc=$?
  for prc in "$p_cb_rc" "$p_dis_rc" "$p_app_rc" "$p_lang_rc"; do
    if [ "$prc" -eq 124 ] || [ "$prc" -eq 126 ] || [ "$prc" -eq 127 ] || [ "$prc" -ge 128 ]; then
      fail "compat-pre-m8 capability probe timed out or crashed (rc=${prc})"
    fi
  done
  if [ "$p_cb_rc" -eq 0 ] && [ -s "$WORK/probe_cb.bin" ]; then
    HAS_M7_CUBIN=1
  fi
  if [ "$p_dis_rc" -eq 0 ] || { [ "$p_dis_rc" -eq 2 ] && ! grep -Fq "unknown flag" "$WORK/probe_dis.err"; }; then
    HAS_M7_DISASM=1
  fi
  if [ "$p_app_rc" -eq 0 ] && [ -s "$WORK/probe_apps.txt" ]; then
    HAS_M8_TOOLS=1
  fi
  if [ "$p_lang_rc" -eq 0 ] && [ -s "$WORK/probe_langs.tsv" ]; then
    HAS_UNCOL=1
  fi
fi

mkdir -p "$WORK/in" "$WORK/apps" "$WORK/libs" "$WORK/neg" "$WORK/uncol" "$WORK/shlib_test"

# ===========================================================================
# GATE 1A: Empty-Directory Standalone CPU Targets
# ===========================================================================
echo "=== [Gate 1A] Empty-Directory Standalone CPU Targets ==="

cat <<'EOF' > "$WORK/in/cpu_ok.om"
om2
text t_ok "OK 42\n"

fn sum_n n ulong to ulong
  s = ulong 0
  i = ulong 1
  while le i n bound 64
    s = add s i
    i = add i 1
  end
  ret s
end

fn main to int
  if ne sum_n 9 45
    ret 10
  end
  w = write 1 t_ok 0 len t_ok
  if ne w long len t_ok
    ret 11
  end
  ret 0
end
EOF

cat <<'EOF' > "$WORK/in/cpu_efi.om"
om2
fn sum_n n ulong to ulong
  s = ulong 0
  i = ulong 1
  while le i n bound 64
    s = add s i
    i = add i 1
  end
  ret s
end

fn main to int
  if ne sum_n 9 45
    ret 10
  end
  ret 0
end
EOF

cat <<'EOF' > "$WORK/in/rv64_85.om"
fn helper x int y int to int
  a = add mul x 3 sub y 5
  b = rem div a 2 17
  c = xor or and b 15 16 3
  ret shl shr c 1 1
end
fn main to int
  s = int 0
  i = int 1
  while le i 10 bound 16
    s = add s i
    i = add i 1
  end
  if gt s 50
    ret add s helper 7 11
  end
  ret 0
end
EOF

t0="$(now_ms)"
(cd "$EMPTY" && run_t ./omc --target a64linux --out "$WORK/cpu_a64" < "$WORK/in/cpu_ok.om" > "$WORK/cpu_a64.stdout" 2>"$WORK/cpu_a64.err") \
  || fail "1A a64linux compile failed: $(cat "$WORK/cpu_a64.err")"
t1="$(now_ms)"
COMPILE_MS=$((t1 - t0))
[ ! -s "$WORK/cpu_a64.stdout" ] || fail "1A a64linux --out leaked stdout"
verify_elf64 "$WORK/cpu_a64" "b700" "1A a64linux"
chmod 755 "$WORK/cpu_a64"
A64_OUT="$(run_t "$WORK/cpu_a64")" || fail "1A a64linux execution failed"
[ "$A64_OUT" = "OK 42" ] || fail "1A a64linux unexpected stdout: '$A64_OUT'"
pass "1A a64linux empty-dir compile & execute PASS (${COMPILE_MS} ms, stdout='OK 42')"

(cd "$EMPTY" && run_t ./omc --target x86linux --out "$WORK/cpu_x86" < "$WORK/in/cpu_ok.om" > "$WORK/cpu_x86.stdout" 2>"$WORK/cpu_x86.err") \
  || fail "1A x86linux compile failed: $(cat "$WORK/cpu_x86.err")"
[ ! -s "$WORK/cpu_x86.stdout" ] || fail "1A x86linux --out leaked stdout"
verify_elf64 "$WORK/cpu_x86" "3e00" "1A x86linux"
chmod 755 "$WORK/cpu_x86"
if [ -n "$QEMU_X86" ]; then
  X86_OUT="$(run_t "$QEMU_X86" "$WORK/cpu_x86")" || fail "1A x86linux qemu-x86_64 execution failed"
  [ "$X86_OUT" = "OK 42" ] || fail "1A x86linux qemu-x86_64 unexpected stdout: '$X86_OUT'"
  pass "1A x86linux empty-dir compile + qemu-x86_64 execute PASS (stdout='OK 42')"
else
  pass "1A x86linux empty-dir ELF64 EM_X86_64 verified (qemu-x86_64 not installed)"
fi

(cd "$EMPTY" && run_t ./omc --target a64macos --out "$WORK/cpu_mac" < "$WORK/in/cpu_ok.om" > "$WORK/cpu_mac.stdout" 2>"$WORK/cpu_mac.err") \
  || fail "1A a64macos compile failed: $(cat "$WORK/cpu_mac.err")"
[ ! -s "$WORK/cpu_mac.stdout" ] || fail "1A a64macos --out leaked stdout"
verify_macho_arm64_codesig "$WORK/cpu_mac" "1A a64macos"
pass "1A a64macos empty-dir Mach-O arm64 + LC_CODE_SIGNATURE PASS"

(cd "$EMPTY" && run_t ./omc --target a64efi --out "$WORK/cpu_a64.efi" < "$WORK/in/cpu_efi.om" > "$WORK/cpu_a64efi.stdout" 2>"$WORK/cpu_a64efi.err") \
  || fail "1A a64efi compile failed: $(cat "$WORK/cpu_a64efi.err")"
[ ! -s "$WORK/cpu_a64efi.stdout" ] || fail "1A a64efi --out leaked stdout"
verify_pecoff_efi "$WORK/cpu_a64.efi" "64aa" "1A a64efi"
pass "1A a64efi empty-dir PE/COFF MZ+PE\\0\\0+ARM64 PASS"

(cd "$EMPTY" && run_t ./omc --target x86efi --out "$WORK/cpu_x86.efi" < "$WORK/in/cpu_efi.om" > "$WORK/cpu_x86efi.stdout" 2>"$WORK/cpu_x86efi.err") \
  || fail "1A x86efi compile failed: $(cat "$WORK/cpu_x86efi.err")"
[ ! -s "$WORK/cpu_x86efi.stdout" ] || fail "1A x86efi --out leaked stdout"
verify_pecoff_efi "$WORK/cpu_x86.efi" "6486" "1A x86efi"
pass "1A x86efi empty-dir PE/COFF MZ+PE\\0\\0+AMD64 PASS"

(cd "$EMPTY" && run_t ./omc --target rv64 --out "$WORK/cpu_rv64.elf" < "$WORK/in/rv64_85.om" > "$WORK/cpu_rv64.stdout" 2>"$WORK/cpu_rv64.err") \
  || fail "1A rv64 compile failed: $(cat "$WORK/cpu_rv64.err")"
[ ! -s "$WORK/cpu_rv64.stdout" ] || fail "1A rv64 --out leaked stdout"
verify_elf64 "$WORK/cpu_rv64.elf" "f300" "1A rv64"
[ "$(hex_slice "$WORK/cpu_rv64.elf" 64 8)" = "0100000005000000" ] \
  || fail "1A rv64 missing PT_LOAD W^X p_flags=5"
if [ "$ALLOW_PRE_M8" -eq 1 ] && [ -f "$REPO_ROOT/seed/rv64/rv64_sim.om" ]; then
  run_t "$OMC" --target a64linux --out "$WORK/rv64_sim_host" < "$REPO_ROOT/seed/rv64/rv64_sim.om" 2>"$WORK/rv64_sim.err" \
    || fail "1A building host rv64_sim failed: $(cat "$WORK/rv64_sim.err")"
  chmod 755 "$WORK/rv64_sim_host"
  rv_rc=0
  run_t "$WORK/rv64_sim_host" "$WORK/cpu_rv64.elf" >/dev/null 2>"$WORK/rv64_run.err" || rv_rc=$?
  [ "$rv_rc" -eq 85 ] || fail "1A rv64_sim expected rc=85 got $rv_rc"
  pass "1A rv64 empty-dir ELF64 EM_RISCV=243 W^X + rv64_sim rc=85 PASS"
else
  pass "1A rv64 empty-dir ELF64 EM_RISCV=243 W^X PASS (executed via embedded rv64-sim in Gate 1D)"
fi

# ===========================================================================
# GATE 1B: Empty-Directory Web, Portable & ML Frontends / IR / Backends
# ===========================================================================
echo "=== [Gate 1B] Empty-Directory Web, Portable & ML Frontends / IR / Backends ==="

cat <<'EOF' > "$WORK/in/wasm_om.om"
fn add2 a int b int to int
  ret add a b
end
EOF

cat <<'EOF' > "$WORK/in/wasm_short.omi"
omi
short {
q0(a, b) a * 3 + b - 5
}
EOF

t0="$(now_ms)"
(cd "$EMPTY" && run_t ./omc --target wasm --out "$WORK/t_om.wasm" < "$WORK/in/wasm_om.om" > "$WORK/wasm_om.stdout" 2>"$WORK/wasm_om.err") \
  || fail "1B wasm .om compile failed: $(cat "$WORK/wasm_om.err")"
(cd "$EMPTY" && run_t ./omc --target wasm --out "$WORK/t_short.wasm" < "$WORK/in/wasm_short.omi" > "$WORK/wasm_short.stdout" 2>"$WORK/wasm_short.err") \
  || fail "1B wasm short{} compile failed: $(cat "$WORK/wasm_short.err")"
t1="$(now_ms)"
WASM_MS=$((t1 - t0))
[ ! -s "$WORK/wasm_om.stdout" ] && [ ! -s "$WORK/wasm_short.stdout" ] \
  || fail "1B wasm --out leaked stdout"
[ "$(hex_slice "$WORK/t_om.wasm" 0 8)" = "0061736d01000000" ] \
  || fail "1B t_om.wasm bad magic/version"
[ "$(hex_slice "$WORK/t_short.wasm" 0 8)" = "0061736d01000000" ] \
  || fail "1B t_short.wasm bad magic/version"
run_t "$NODE_BIN" -e '
const fs = require("fs");
const b1 = fs.readFileSync(process.argv[1]);
const b2 = fs.readFileSync(process.argv[2]);
if (!WebAssembly.validate(b1)) { console.error("WebAssembly.validate failed on .om"); process.exit(11); }
if (!WebAssembly.validate(b2)) { console.error("WebAssembly.validate failed on short{}"); process.exit(12); }
const i1 = new WebAssembly.Instance(new WebAssembly.Module(b1));
const i2 = new WebAssembly.Instance(new WebAssembly.Module(b2));
const r1 = i1.exports.add2(19, 23);
const r2 = i2.exports.q0(10n, 17n);
if (r1 !== 42) { console.error("add2 mismatch:", r1); process.exit(13); }
if (r2 !== 42n) { console.error("short q0 mismatch:", r2); process.exit(14); }
' "$WORK/t_om.wasm" "$WORK/t_short.wasm" 2>"$WORK/wasm_node.err" \
  || fail "1B node WebAssembly validation/execution failed: $(cat "$WORK/wasm_node.err")"
pass "1B wasm (.om + short{}) magic + node WebAssembly.validate & exact return 42 PASS (${WASM_MS} ms)"

# WGSL compute shader from Tile IR
(cd "$EMPTY" && printf 'tile\nop tsnc_mlp_decode\n' | run_t ./omc --target wgsl "${CHIPS_ARG[@]}" --cert "$WORK/t_wgsl.om3c" --out "$WORK/t.wgsl" > "$WORK/wgsl.stdout" 2>"$WORK/wgsl.err") \
  || fail "1B wgsl compile failed: $(cat "$WORK/wgsl.err")"
[ ! -s "$WORK/wgsl.stdout" ] || fail "1B wgsl --out leaked stdout"
grep -F -q '@compute @workgroup_size' "$WORK/t.wgsl" \
  || fail "1B wgsl output missing @compute @workgroup_size"
[ "$(file_size "$WORK/t_wgsl.om3c")" -eq 96 ] || fail "1B wgsl cert != 96B"
pass "1B wgsl empty-dir Tile IR -> @compute @workgroup_size + 96B OM3C01 PASS"

# SPIR-V scalar .om + Tile IR + spirv-val
(cd "$EMPTY" && run_t ./omc --target spirv --out "$WORK/t_scalar.spv" < "$WORK/in/wasm_om.om" > "$WORK/spv_sc.stdout" 2>"$WORK/spv_sc.err") \
  || fail "1B spirv scalar compile failed: $(cat "$WORK/spv_sc.err")"
[ ! -s "$WORK/spv_sc.stdout" ] || fail "1B spirv scalar --out leaked stdout"
[ "$(hex_slice "$WORK/t_scalar.spv" 0 4)" = "03022307" ] || fail "1B spirv scalar bad magic"
(cd "$EMPTY" && printf 'tile\nchip spirv-vulkan\nop fp8_gemv\n' | run_t ./omc --target spirv "${CHIPS_ARG[@]}" --cert "$WORK/t_spv.om3c" --out "$WORK/t_tile.spv" > "$WORK/spv_tl.stdout" 2>"$WORK/spv_tl.err") \
  || fail "1B spirv Tile IR compile failed: $(cat "$WORK/spv_tl.err")"
[ ! -s "$WORK/spv_tl.stdout" ] || fail "1B spirv tile --out leaked stdout"
[ "$(hex_slice "$WORK/t_tile.spv" 0 4)" = "03022307" ] || fail "1B spirv tile bad magic"
if [ -n "$SPIRV_VAL" ]; then
  run_t "$SPIRV_VAL" "$WORK/t_scalar.spv" 2>"$WORK/spv_val_sc.err" \
    || fail "1B spirv-val rejected scalar SPIR-V: $(cat "$WORK/spv_val_sc.err")"
  run_t "$SPIRV_VAL" "$WORK/t_tile.spv" 2>"$WORK/spv_val_tl.err" \
    || fail "1B spirv-val rejected Tile SPIR-V: $(cat "$WORK/spv_val_tl.err")"
  pass "1B spirv (scalar .om + Tile IR) magic 0x07230203 + spirv-val PASS"
elif [ "$ALLOW_PRE_M8" -eq 0 ]; then
  fail "1B spirv-val missing in strict mode"
else
  pass "1B spirv (scalar .om + Tile IR) magic 0x07230203 PASS (spirv-val absent under --allow-pre-m8)"
fi

# StableHLO emit + --mode mlir round-trip + 96B OM3C01 verify
(cd "$EMPTY" && printf 'fn vaddi32 a int b int to int\n  ret add a b\nend\n' | run_t ./omc --target stablehlo --n 8 --fn vaddi32 --out "$WORK/t_shlo.mlir" > "$WORK/shlo.stdout" 2>"$WORK/shlo.err") \
  || fail "1B stablehlo emit failed: $(cat "$WORK/shlo.err")"
[ ! -s "$WORK/shlo.stdout" ] || fail "1B stablehlo --out leaked stdout"
grep -F -q 'stablehlo.add' "$WORK/t_shlo.mlir" || fail "1B stablehlo missing stablehlo.add"
grep -F -q 'tensor<8xi32>' "$WORK/t_shlo.mlir" || fail "1B stablehlo missing tensor<8xi32>"
(cd "$EMPTY" && run_t ./omc --mode mlir --chip sm121 "${CHIPS_ARG[@]}" --cert "$WORK/t_mlir.om3c" < "$WORK/t_shlo.mlir" > "$WORK/mlir.out" 2>"$WORK/mlir.err") \
  || fail "1B --mode mlir round-trip failed: $(cat "$WORK/mlir.err")"
[ "$(file_size "$WORK/t_mlir.om3c")" -eq 96 ] || fail "1B mlir OM3C01 != 96B"
[ "$(hex_slice "$WORK/t_mlir.om3c" 0 6)" = "4f4d33433031" ] || fail "1B mlir OM3C01 bad magic"
(cd "$EMPTY" && run_t ./omc < "$WORK/t_mlir.om3c" > "$WORK/mlir_ver.out" 2>"$WORK/mlir_ver.err") \
  || fail "1B mlir OM3C01 verify failed: $(cat "$WORK/mlir_ver.err")"
grep -F -q 'OM3C01_VERIFY_OK' "$WORK/mlir_ver.out" || fail "1B mlir OM3C01 missing OM3C01_VERIFY_OK"
pass "1B stablehlo -> --mode mlir round-trip + 96B OM3C01 verify PASS"

# NKI kernel emission
(cd "$EMPTY" && printf 'fn vecadd a uint b uint to uint\n  ret add a b\nend\n' | run_t ./omc --target nki --out "$WORK/t_nki.txt" > "$WORK/nki.stdout" 2>"$WORK/nki.err") \
  || fail "1B nki emit failed: $(cat "$WORK/nki.err")"
[ ! -s "$WORK/nki.stdout" ] || fail "1B nki --out leaked stdout"
grep -F -q '@nki.jit' "$WORK/t_nki.txt" || fail "1B nki missing @nki.jit"
grep -F -q 'nisa.tensor_tensor' "$WORK/t_nki.txt" || fail "1B nki missing nisa.tensor_tensor"
pass "1B nki kernel emission structure PASS"

# --mode oir (--opt, --egraph, --sem-id)
emit_min_oir_v9 > "$WORK/in/min_v9.oir"
(cd "$EMPTY" && run_t ./omc --mode oir < "$WORK/in/min_v9.oir" > "$WORK/oir_rt.bin" 2>"$WORK/oir_rt.err") \
  || fail "1B --mode oir round-trip failed: $(cat "$WORK/oir_rt.err")"
cmp -s "$WORK/in/min_v9.oir" "$WORK/oir_rt.bin" || fail "1B --mode oir round-trip drift"
(cd "$EMPTY" && run_t ./omc --mode oir --opt < "$WORK/in/min_v9.oir" > "$WORK/oir_opt.bin" 2>"$WORK/oir_opt.err") \
  || fail "1B --mode oir --opt failed: $(cat "$WORK/oir_opt.err")"
[ "$(hex_slice "$WORK/oir_opt.bin" 0 8)" = "4f53433149520009" ] || fail "1B --opt bad OSC1IR v9 header"
(cd "$EMPTY" && run_t ./omc --mode oir --egraph --chip sm121 "${CHIPS_ARG[@]}" < "$WORK/in/min_v9.oir" > "$WORK/oir_eg.bin" 2>"$WORK/oir_eg.err") \
  || fail "1B --mode oir --egraph failed: $(cat "$WORK/oir_eg.err")"
[ "$(hex_slice "$WORK/oir_eg.bin" 0 4)" = "45475033" ] || fail "1B --egraph bad EGP3 magic"
(cd "$EMPTY" && run_t ./omc --mode oir --sem-id < "$WORK/in/min_v9.oir" > "$WORK/oir_sem.txt" 2>"$WORK/oir_sem.err") \
  || fail "1B --mode oir --sem-id failed: $(cat "$WORK/oir_sem.err")"
grep -Eq '^fn 0 [0-9a-f]{64} ' "$WORK/oir_sem.txt" || fail "1B --sem-id malformed: $(cat "$WORK/oir_sem.txt")"
pass "1B --mode oir (canonical, --opt, --egraph EGP3, --sem-id) PASS"

# --mode oxir
emit_min_oxir_v1 > "$WORK/in/t_oxir.bin"
(cd "$EMPTY" && run_t ./omc --mode oxir --chip sm121 "${CHIPS_ARG[@]}" < "$WORK/in/t_oxir.bin" > "$WORK/oxir.out" 2>"$WORK/oxir.err") \
  || fail "1B --mode oxir failed: $(cat "$WORK/oxir.err")"
grep -Eq '^SEMANTIC_ID=[0-9a-f]{64}$' "$WORK/oxir.out" || fail "1B --mode oxir bad SEMANTIC_ID: $(cat "$WORK/oxir.out")"
pass "1B --mode oxir physics bouncer + SEMANTIC_ID PASS"

# --mode tile (--cert 96B OM3C01)
(cd "$EMPTY" && printf 'chip sm121\nop mxfp4_gemv\n' | run_t ./omc --mode tile "${CHIPS_ARG[@]}" --cert "$WORK/t_tile.om3c" > "$WORK/tile.out" 2>"$WORK/tile.err") \
  || fail "1B --mode tile failed: $(cat "$WORK/tile.err")"
grep -F -q 'TILE_CHECK PASS' "$WORK/tile.out" || fail "1B --mode tile missing TILE_CHECK PASS"
[ "$(file_size "$WORK/t_tile.om3c")" -eq 96 ] || fail "1B --mode tile cert != 96B"
(cd "$EMPTY" && run_t ./omc < "$WORK/t_tile.om3c" > "$WORK/tile_ver.out" 2>"$WORK/tile_ver.err") \
  || fail "1B --mode tile OM3C01 verify failed: $(cat "$WORK/tile_ver.err")"
grep -F -q 'OM3C01_VERIFY_OK' "$WORK/tile_ver.out" || fail "1B tile OM3C01 missing OM3C01_VERIFY_OK"
pass "1B --mode tile + 96B OM3C01 verify PASS"

# --mode om3 (emit + verify + tampered refusal)
(cd "$EMPTY" && printf 'obs 1\ndom 1\nrtrunc 0\n' | run_t ./omc --mode om3 --cert "$WORK/t_om3.om3c" > "$WORK/om3.out" 2>"$WORK/om3.err") \
  || fail "1B --mode om3 failed: $(cat "$WORK/om3.err")"
[ "$(file_size "$WORK/t_om3.om3c")" -eq 96 ] || fail "1B --mode om3 cert != 96B"
[ "$(hex_slice "$WORK/t_om3.om3c" 0 6)" = "4f4d33433031" ] || fail "1B --mode om3 bad magic"
(cd "$EMPTY" && run_t ./omc < "$WORK/t_om3.om3c" > "$WORK/om3_ver.out" 2>"$WORK/om3_ver.err") \
  || fail "1B --mode om3 verify failed: $(cat "$WORK/om3_ver.err")"
grep -F -q 'OM3C01_VERIFY_OK' "$WORK/om3_ver.out" || fail "1B --mode om3 missing OM3C01_VERIFY_OK"
flip_byte "$WORK/t_om3.om3c" 40 "$WORK/t_om3_bad.om3c"
om3_bad_rc=0
(cd "$EMPTY" && run_t ./omc < "$WORK/t_om3_bad.om3c" > "$WORK/om3_bad.out" 2>"$WORK/om3_bad.err") || om3_bad_rc=$?
[ "$om3_bad_rc" -eq 61 ] && [ ! -s "$WORK/om3_bad.out" ] \
  || fail "1B --mode om3 tampered cert expected rc=61 got $om3_bad_rc"
pass "1B --mode om3 (96B OM3C01 emit, verify, tampered refusal rc=$om3_bad_rc) PASS"

# --mode om4 (128B OM4C01 cert + verify + tampered refusal)
cat <<'EOF' > "$WORK/in/sample.om4cap"
om4cap_version=1
objects=Concept,Relation,Capability,Mechanism,Context,Observation,Composition,Invariant,Evidence,Identity
semantic_id=omega.cap.w4_add_conservation.v1
math_spec=W4.total(W4.add(a,b))=W4.total(a)+W4.total(b)
io_types=W4,W4->W4
operating_domain=tested_hi=1000000;claimed_hi=1000000
tested_domain_hi=1000000
claimed_domain_hi=1000000
preconditions=nonneg_channels
required_observations=255
protected_invariants=aggregate,individual,behavioral,reconstruction
retention_flags=15
parent_retention_bits=3
cand_retention_bits=3
dependencies=omega.profile.2,OMWN01,OMWD01
compatible_realizations=pure_om2_a64
provenance=omega-mv:om4-m5:sample_w4_add
evidence_tier=2
claim_tier=2
self_cert=0
proof_artifact=docs/evidence/om3-m2/native_witness_theorems.omev
proof_sha256=02469fb34a768b959c0130527009081bfde9b067c9b64f9e3d60a00c145eec30
numerical_contract=OMWD01:W4_SCALAR:law_flags=255
omwd_law_flags=255
resource_requirements=stack<=8MiB;mem<=4KiB
resource_budget_bytes=4096
reconstruction=pure_om2_w4_add_v1
EOF
(cd "$EMPTY" && run_t ./omc --mode om4 --cert "$WORK/t_om4.om4c" < "$WORK/in/sample.om4cap" > "$WORK/om4.out" 2>"$WORK/om4.err") \
  || fail "1B --mode om4 failed: $(cat "$WORK/om4.err")"
[ "$(file_size "$WORK/t_om4.om4c")" -eq 128 ] || fail "1B --mode om4 cert != 128B"
grep -F -q 'OM4_CAP_VALID' "$WORK/om4.out" || fail "1B --mode om4 missing OM4_CAP_VALID"
(cd "$EMPTY" && run_t ./omc < "$WORK/t_om4.om4c" > "$WORK/om4_ver.out" 2>"$WORK/om4_ver.err") \
  || fail "1B --mode om4 verify failed: $(cat "$WORK/om4_ver.err")"
grep -F -q 'OM4C01_VERIFY_OK' "$WORK/om4_ver.out" || fail "1B --mode om4 missing OM4C01_VERIFY_OK"
flip_byte "$WORK/t_om4.om4c" 64 "$WORK/t_om4_bad.om4c"
om4_bad_rc=0
(cd "$EMPTY" && run_t ./omc < "$WORK/t_om4_bad.om4c" > "$WORK/om4_bad.out" 2>"$WORK/om4_bad.err") || om4_bad_rc=$?
[ "$om4_bad_rc" -eq 61 ] && [ ! -s "$WORK/om4_bad.out" ] \
  || fail "1B --mode om4 tampered cert expected rc=61 got $om4_bad_rc"
pass "1B --mode om4 (128B OM4C01 emit, verify, tampered refusal rc=$om4_bad_rc) PASS"

# --mode lang-strand
cat <<'EOF' > "$WORK/in/pos.lstrand"
formula f0 = 10:J + 25:J
formula f1 = 300:K_abs + 15:K_diff
formula f2 = 12:m / 3:s
formula f3 = 100:USD + 50:USD
state 0 idle
state 1 active
state 2 done
init 0
bound 16
edge 0 1 1 0
edge 1 2 2 1
edge 2 3 0 2
EOF
(cd "$EMPTY" && run_t ./omc --mode lang-strand --target a64linux --out "$WORK/t_ls.bin" < "$WORK/in/pos.lstrand" > "$WORK/ls.stdout" 2>"$WORK/ls.err") \
  || fail "1B --mode lang-strand failed: $(cat "$WORK/ls.err")"
[ ! -s "$WORK/ls.stdout" ] || fail "1B --mode lang-strand --out leaked stdout"
chmod 755 "$WORK/t_ls.bin"
LS_OUT="$(run_t "$WORK/t_ls.bin")" || fail "1B lang-strand binary execution failed"
printf '%s\n' "$LS_OUT" | grep -F -q 'state=0 val=354 last_formula=2 steps=3' \
  || fail "1B lang-strand unexpected output: '$LS_OUT'"
pass "1B --mode lang-strand physical-units + bounded FSM native execution PASS"

# --mode omi (short {} + argview(i))
cat <<'EOF' > "$WORK/in/pos_omi.omi"
om2
short s, t[257] {
q0 for c to a b+=c
q2 for a s:b=a-48 if !t b:c++ t b=1
q4 #?all a b s:b==95 or b in 97 to 122 or a and b in 48 to 57:0
}
fn main() -> int {
  if q0(4, argview(1)) != 10 { return 1; }
  if q2(0, argview(1)) != 3 { return 2; }
  if q4(0, argview(2)) != 1 { return 3; }
  return 0;
}
EOF
(cd "$EMPTY" && run_t ./omc --mode omi --target a64linux --out "$WORK/t_omi.bin" < "$WORK/in/pos_omi.omi" > "$WORK/omi.stdout" 2>"$WORK/omi.err") \
  || fail "1B --mode omi compile failed: $(cat "$WORK/omi.err")"
[ ! -s "$WORK/omi.stdout" ] || fail "1B --mode omi --out leaked stdout"
chmod 755 "$WORK/t_omi.bin"
run_t "$WORK/t_omi.bin" 012 a_1 || fail "1B --mode omi short{}+argview(i) runtime failed"
pass "1B --mode omi (dense short{} + argview(i)) native execution PASS"

# --print-chips (embedded 20-column chips.tsv dump from empty dir)
if [ "$HAS_M8_TOOLS" -eq 1 ]; then
  (cd "$EMPTY" && run_t ./omc --print-chips > "$WORK/printed_chips.tsv" 2>"$WORK/print_chips.err") \
    || fail "1B --print-chips failed: $(cat "$WORK/print_chips.err")"
  [ -s "$WORK/printed_chips.tsv" ] || fail "1B --print-chips produced empty output"
  CHIPS_CHK="$(awk -F '\t' '
    /^[[:space:]]*$/ || /^#/ { next }
    !hdr {
      hdr = 1
      if (NF != 20 || $15 != "l0i_kb" || $18 != "max_cryst_b") { print "BAD_HDR"; exit 1 }
      next
    }
    {
      if (NF != 20) { print "BAD_ROW_" NR; exit 1 }
      rows++
      if ($1 == "sm121") has_sm121 = 1
    }
    END {
      if (!hdr || rows < 20 || !has_sm121) { print "INCOMPLETE_" rows; exit 1 }
      print "OK_ROWS_" rows
    }
  ' "$WORK/printed_chips.tsv")" || fail "1B --print-chips schema check failed: $CHIPS_CHK"
  pass "1B --print-chips empty-dir 20-col chips.tsv verified ($CHIPS_CHK)"
else
  echo "PRE_M8_DEFER [1B] --print-chips deferred under explicit --allow-pre-m8"
fi

# UNCOL multi-language front ends (--print-langs, 11-way SEMANTIC_ID + cross-ISA/WASM, CUDA __global__, Lean 4->OMEV02)
UNCOL_REF_SEMID=""
if [ "$HAS_UNCOL" -eq 1 ]; then
  (cd "$EMPTY" && run_t ./omc --print-langs > "$WORK/uncol/printed_langs.tsv" 2>"$WORK/uncol/print_langs.err") \
    || fail "1B --print-langs failed: $(cat "$WORK/uncol/print_langs.err")"
  LANGS_CHK="$(awk -F '\t' '
    NR == 1 {
      if (NF != 22 || $1 != "name" || $2 != "block_style" || $22 != "lean_mode") { print "BAD_HDR_" NF; exit 1 }
      next
    }
    NF == 0 { next }
    {
      if (NF != 22) { print "BAD_ROW_" NR; exit 1 }
      seen[$1] = 1; rows++
    }
    END {
      split("c python rust go zig js cuda lean fsharp csharp dew", req, " ")
      for (i in req) {
        if (!(req[i] in seen)) { print "MISSING_" req[i]; exit 1 }
      }
      if (rows != 11) { print "BAD_COUNT_" rows; exit 1 }
      print "OK_LANGS_" rows
    }
  ' "$WORK/uncol/printed_langs.tsv")" || fail "1B --print-langs schema check failed: $LANGS_CHK"
  pass "1B --print-langs empty-dir 22-col language table verified ($LANGS_CHK)"

  # Self-contained 11-language gcd fixtures (8 built-in modes + 2 runtime --lang-spec + native om2)
  cat <<'EOF' > "$WORK/uncol/gcd.om"
om2
fn gcd a ulong b ulong to ulong
while ne b 0 bound 9223372036854775807
t = rem a b
a = b
b = t
end
ret a
end
fn main to int
ret int and gcd 1071 462 255
end
EOF
  cat <<'EOF' > "$WORK/uncol/gcd.c"
#include <stdint.h>
uint64_t gcd(uint64_t a, uint64_t b) {
    while (b != 0) {
        uint64_t t = a % b;
        a = b;
        b = t;
    }
    return a;
}
int main(void) {
    return (int)(gcd(1071, 462) & 255);
}
EOF
  cat <<'EOF' > "$WORK/uncol/gcd.py"
def gcd(a: int, b: int) -> int:
    while b != 0:
        t = a % b
        a = b
        b = t
    return a

def main() -> int:
    return gcd(1071, 462) & 255
EOF
  cat <<'EOF' > "$WORK/uncol/gcd.rs"
pub fn gcd(mut a: u64, mut b: u64) -> u64 {
    while b != 0 {
        let t: u64 = a % b;
        a = b;
        b = t;
    }
    return a;
}

fn main() -> i32 {
    return (gcd(1071, 462) & 255) as i32;
}
EOF
  cat <<'EOF' > "$WORK/uncol/gcd.go"
package main

func gcd(a uint64, b uint64) uint64 {
    for b != 0 {
        t := a % b
        a = b
        b = t
    }
    return a
}

func main() int {
    return int32(gcd(1071, 462) & 255)
}
EOF
  cat <<'EOF' > "$WORK/uncol/gcd.zig"
pub fn gcd(a: u64, b: u64) u64 {
    while (b != 0) {
        const t: u64 = a % b;
        a = b;
        b = t;
    }
    return a;
}

pub fn main() i32 {
    return @intCast(gcd(1071, 462) & 255);
}
EOF
  cat <<'EOF' > "$WORK/uncol/gcd.js"
export function gcd(a, b) {
    while (b !== 0) {
        const t = a % b;
        a = b;
        b = t;
    }
    return a;
}

function main() {
    return gcd(1071, 462) & 255;
}
EOF
  cat <<'EOF' > "$WORK/uncol/gcd.cu"
#include <stdint.h>
__device__ uint64_t gcd(uint64_t a, uint64_t b) {
    while (b != 0) {
        uint64_t t = a % b;
        a = b;
        b = t;
    }
    return a;
}
int main(void) {
    return (int)(gcd(1071, 462) & 255);
}
EOF
  printf 'name\tblock_style\tcomment\tfn_kw\tret_kw\tlet_kw\tif_kw\telif_kw\telse_kw\twhile_kw\tfor_kw\tend_kw\tthen_kw\tdo_kw\tand_op\tor_op\tnot_op\ttrue_kw\tfalse_kw\ttype_style\tcuda_mode\tlean_mode\n' > "$WORK/uncol/lua.lang.tsv"
  printf 'lua\tend_kw\t--\tfunction\treturn\tlocal\tif\telseif\telse\twhile\tfor\tend\tthen\tdo\tand\tor\tnot\ttrue\tfalse\tdyn\t0\t0\n' >> "$WORK/uncol/lua.lang.tsv"
  cat <<'EOF' > "$WORK/uncol/gcd.lua"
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
EOF
  printf 'name\tblock_style\tcomment\tfn_kw\tret_kw\tlet_kw\tif_kw\telif_kw\telse_kw\twhile_kw\tfor_kw\tend_kw\tthen_kw\tdo_kw\tand_op\tor_op\tnot_op\ttrue_kw\tfalse_kw\ttype_style\tcuda_mode\tlean_mode\n' > "$WORK/uncol/swift.lang.tsv"
  printf 'swift\tbraces\t//\tfunc\treturn\tvar\tif\t-\telse\twhile\tfor\t-\t-\t-\t&&\t||\t!\ttrue\tfalse\tcolon\t0\t0\n' >> "$WORK/uncol/swift.lang.tsv"
  cat <<'EOF' > "$WORK/uncol/gcd.swift"
func gcd(a: UInt64, b: UInt64) -> UInt64 {
    while b != 0 {
        let t: UInt64 = a % b
        a = b
        b = t
    }
    return a
}

func main() -> Int32 {
    return Int32(gcd(1071, 462) & 255)
}
EOF

  UNCOL_WASM_FILES=()
  UNCOL_PY_SEMID=""
  UNCOL_JS_SEMID=""
  for uentry in \
    "om:$WORK/uncol/gcd.om:" \
    "c:$WORK/uncol/gcd.c:--mode c" \
    "python:$WORK/uncol/gcd.py:--mode python" \
    "rust:$WORK/uncol/gcd.rs:--mode rust" \
    "go:$WORK/uncol/gcd.go:--mode go" \
    "zig:$WORK/uncol/gcd.zig:--mode zig" \
    "js:$WORK/uncol/gcd.js:--mode js" \
    "cuda:$WORK/uncol/gcd.cu:--mode cuda" \
    "lean:$REPO_ROOT/examples/uncol/gcd.lean:--mode lean" \
    "lua:$WORK/uncol/gcd.lua:--lang-spec $WORK/uncol/lua.lang.tsv" \
    "swift:$WORK/uncol/gcd.swift:--lang-spec $WORK/uncol/swift.lang.tsv"
  do
    ul="${uentry%%:*}"
    urest="${uentry#*:}"
    usrc="${urest%%:*}"
    uflags_str="${urest#*:}"
    uflags=()
    if [ -n "$uflags_str" ]; then
      # shellcheck disable=SC2206
      uflags=($uflags_str)
    fi

    (cd "$EMPTY" && run_t ./omc "${uflags[@]}" --sem-id < "$usrc" > "$WORK/uncol/${ul}.sem" 2>"$WORK/uncol/${ul}.sem.err") \
      || fail "1B UNCOL ${ul} --sem-id failed: $(cat "$WORK/uncol/${ul}.sem.err")"
    usem="$(awk -F '=' '/^SEMANTIC_ID=[0-9a-f]{64}$/ { print $2; exit }' "$WORK/uncol/${ul}.sem")"
    [ -n "$usem" ] || fail "1B UNCOL ${ul} malformed SEMANTIC_ID output: $(cat "$WORK/uncol/${ul}.sem")"

    (cd "$EMPTY" && run_t ./omc "${uflags[@]}" --emit-ir --out "$WORK/uncol/${ul}.oir" < "$usrc" > "$WORK/uncol/${ul}.ir.stdout" 2>"$WORK/uncol/${ul}.ir.err") \
      || fail "1B UNCOL ${ul} --emit-ir failed: $(cat "$WORK/uncol/${ul}.ir.err")"
    [ ! -s "$WORK/uncol/${ul}.ir.stdout" ] || fail "1B UNCOL ${ul} --emit-ir --out leaked stdout"
    [ "$(hex_slice "$WORK/uncol/${ul}.oir" 0 6)" = "4f5343314952" ] \
      || fail "1B UNCOL ${ul} --emit-ir bad OSC1IR magic"
    uir_sha="$(sha256_file "$WORK/uncol/${ul}.oir")"
    [ "$uir_sha" = "$usem" ] \
      || fail "1B UNCOL ${ul} SEMANTIC_ID mismatch vs --emit-ir SHA-256 (sem=$usem ir=$uir_sha)"

    if [ "$ul" = "python" ]; then
      UNCOL_PY_SEMID="$usem"
    elif [ "$ul" = "js" ]; then
      UNCOL_JS_SEMID="$usem"
    elif [ -z "$UNCOL_REF_SEMID" ]; then
      UNCOL_REF_SEMID="$usem"
    else
      [ "$usem" = "$UNCOL_REF_SEMID" ] \
        || fail "1B UNCOL 9-way u64 SEMANTIC_ID divergence on ${ul} (got=$usem want=$UNCOL_REF_SEMID)"
      cmp -s "$WORK/uncol/om.oir" "$WORK/uncol/${ul}.oir" \
        || fail "1B UNCOL 9-way u64 OSC1IR byte divergence on ${ul}"
    fi

    (cd "$EMPTY" && run_t ./omc "${uflags[@]}" --target a64linux --out "$WORK/uncol/${ul}_a64" < "$usrc" > "$WORK/uncol/${ul}.a64.stdout" 2>"$WORK/uncol/${ul}.a64.err") \
      || fail "1B UNCOL ${ul} a64linux compile failed: $(cat "$WORK/uncol/${ul}.a64.err")"
    [ ! -s "$WORK/uncol/${ul}.a64.stdout" ] || fail "1B UNCOL ${ul} a64linux --out leaked stdout"
    verify_elf64 "$WORK/uncol/${ul}_a64" "b700" "1B UNCOL ${ul} a64linux"
    chmod 755 "$WORK/uncol/${ul}_a64"
    urc=0
    run_t "$WORK/uncol/${ul}_a64" >/dev/null 2>&1 || urc=$?
    [ "$urc" -eq 21 ] || fail "1B UNCOL ${ul} a64linux expected exit 21 got $urc"

    (cd "$EMPTY" && run_t ./omc "${uflags[@]}" --target x86linux --out "$WORK/uncol/${ul}_x86" < "$usrc" > "$WORK/uncol/${ul}.x86.stdout" 2>"$WORK/uncol/${ul}.x86.err") \
      || fail "1B UNCOL ${ul} x86linux compile failed: $(cat "$WORK/uncol/${ul}.x86.err")"
    verify_elf64 "$WORK/uncol/${ul}_x86" "3e00" "1B UNCOL ${ul} x86linux"
    if [ -n "$QEMU_X86" ]; then
      chmod 755 "$WORK/uncol/${ul}_x86"
      uxrc=0
      run_t "$QEMU_X86" "$WORK/uncol/${ul}_x86" >/dev/null 2>&1 || uxrc=$?
      [ "$uxrc" -eq 21 ] || fail "1B UNCOL ${ul} x86linux qemu expected exit 21 got $uxrc"
    fi

    (cd "$EMPTY" && run_t ./omc "${uflags[@]}" --target wasm --out "$WORK/uncol/${ul}.wasm" < "$usrc" > "$WORK/uncol/${ul}.w.stdout" 2>"$WORK/uncol/${ul}.w.err") \
      || fail "1B UNCOL ${ul} wasm compile failed: $(cat "$WORK/uncol/${ul}.w.err")"
    [ "$(hex_slice "$WORK/uncol/${ul}.wasm" 0 8)" = "0061736d01000000" ] \
      || fail "1B UNCOL ${ul} wasm bad magic"
    UNCOL_WASM_FILES+=("${ul}:$WORK/uncol/${ul}.wasm")
  done

  [ -n "$UNCOL_PY_SEMID" ] && [ -n "$UNCOL_JS_SEMID" ] \
    && [ "$UNCOL_PY_SEMID" != "$UNCOL_REF_SEMID" ] \
    && [ "$UNCOL_JS_SEMID" != "$UNCOL_REF_SEMID" ] \
    && [ "$UNCOL_PY_SEMID" != "$UNCOL_JS_SEMID" ] \
    || fail "1B UNCOL honest Py/JS distinct SEMANTIC_ID check failed (ref=$UNCOL_REF_SEMID py=$UNCOL_PY_SEMID js=$UNCOL_JS_SEMID)"

  run_t "$NODE_BIN" -e '
const fs = require("fs");
for (const spec of process.argv.slice(1)) {
  const sep = spec.indexOf(":");
  const lang = spec.slice(0, sep);
  const p = spec.slice(sep + 1);
  const b = fs.readFileSync(p);
  if (!WebAssembly.validate(b)) throw new Error("WebAssembly.validate failed on " + p);
  const inst = new WebAssembly.Instance(new WebAssembly.Module(b));
  if (lang === "js") {
    const g = inst.exports.gcd(1071, 462);
    if (g !== 21) throw new Error(p + " js gcd(1071,462)=" + g);
  } else {
    const g = inst.exports.gcd(1071n, 462n);
    if (g !== 21n) throw new Error(p + " gcd(1071,462)=" + g);
  }
  const m = Number(inst.exports.main());
  if (m !== 21) throw new Error(p + " main()=" + m);
}
' "${UNCOL_WASM_FILES[@]}" 2>"$WORK/uncol/wasm_node.err" \
    || fail "1B UNCOL 11-lang node WebAssembly validation/execution failed: $(cat "$WORK/uncol/wasm_node.err")"
  pass "1B UNCOL 11-lang matrix (9-way u64 IDENTICAL SEMANTIC_ID ${UNCOL_REF_SEMID:0:16}... + honest Py/JS f64 + 11/11 ARM64/x86-64/WASM exec=21) PASS"

  # CUDA __global__ differential verification across SM121 cubin/SASS, WGSL, and SPIR-V
  # Proves parsed kernel name, parameter ABI, bounds guard, and arithmetic (+/-/ */fma) drive real output (never rope_f32).
  cat <<'EOF' > "$WORK/uncol/vecadd.cu"
#include <cuda_runtime.h>
__global__ void vecadd(const float *a, const float *b, float *c, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        c[idx] = a[idx] + b[idx];
    }
}
EOF
  cat <<'EOF' > "$WORK/uncol/vecsub.cu"
#include <cuda_runtime.h>
__global__ void vecadd(const float *a, const float *b, float *c, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        c[idx] = a[idx] - b[idx];
    }
}
EOF
  cat <<'EOF' > "$WORK/uncol/vecmul.cu"
#include <cuda_runtime.h>
__global__ void vecadd(const float *a, const float *b, float *c, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        c[idx] = a[idx] * b[idx];
    }
}
EOF
  cat <<'EOF' > "$WORK/uncol/vecrev.cu"
#include <cuda_runtime.h>
__global__ void vecadd(const float *a, const float *b, float *c, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx >= n) {
        c[idx] = a[idx] + b[idx];
    }
}
EOF
  cat <<'EOF' > "$WORK/uncol/axpy.cu"
#include <cuda_runtime.h>
__global__ void axpy(const float *a, const float *b, float *c, float alpha, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        c[idx] = fmaf(alpha, a[idx], b[idx]);
    }
}
EOF
  cat <<'EOF' > "$WORK/uncol/vecadd_un.cu"
#include <cuda_runtime.h>
#include <stdint.h>
__global__ void vecadd(const float *a, const float *b, float *c, uint32_t n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        c[idx] = a[idx] + b[idx];
    }
}
EOF

  # Reference rope_f32 cubin (must NEVER match any CUDA __global__ kernel)
  (cd "$EMPTY" && run_t ./omc --target sm121 "${CHIPS_ARG[@]}" --op rope_f32 --cubin --fn vecadd --out "$WORK/uncol/rope_ref.cubin" < /dev/null > "$WORK/uncol/rope_ref.stdout" 2>"$WORK/uncol/rope_ref.err") \
    || fail "1B UNCOL reference rope_f32 cubin failed: $(cat "$WORK/uncol/rope_ref.err")"
  rope_ref_sha="$(sha256_file "$WORK/uncol/rope_ref.cubin")"

  CUDA_VARIANTS=(vecadd vecsub vecmul vecrev axpy vecadd_un)
  for ck in "${CUDA_VARIANTS[@]}"; do
    ck_fn="vecadd"
    [ "$ck" = "axpy" ] && ck_fn="axpy"
    (cd "$EMPTY" && run_t ./omc --mode cuda --target sm121 --cubin --out "$WORK/uncol/${ck}.cubin" < "$WORK/uncol/${ck}.cu" > "$WORK/uncol/${ck}_cb.stdout" 2>"$WORK/uncol/${ck}_cb.err") \
      || fail "1B UNCOL CUDA ${ck} --cubin failed: $(cat "$WORK/uncol/${ck}_cb.err")"
    [ ! -s "$WORK/uncol/${ck}_cb.stdout" ] || fail "1B UNCOL CUDA ${ck} --cubin --out leaked stdout"
    verify_cubin_elf "$WORK/uncol/${ck}.cubin" "$ck_fn" "1B UNCOL CUDA __global__ ${ck} cubin"

    (cd "$EMPTY" && run_t ./omc --mode cuda --target sm121 --out "$WORK/uncol/${ck}.sass" < "$WORK/uncol/${ck}.cu" > "$WORK/uncol/${ck}_s.stdout" 2>"$WORK/uncol/${ck}_s.err") \
      || fail "1B UNCOL CUDA ${ck} --target sm121 SASS failed: $(cat "$WORK/uncol/${ck}_s.err")"
    (cd "$EMPTY" && run_t ./omc --disasm sm121 < "$WORK/uncol/${ck}.sass" > "$WORK/uncol/${ck}.disasm" 2>"$WORK/uncol/${ck}_dis.err") \
      || fail "1B UNCOL CUDA ${ck} --disasm sm121 failed: $(cat "$WORK/uncol/${ck}_dis.err")"

    (cd "$EMPTY" && run_t ./omc --mode cuda --target wgsl --out "$WORK/uncol/${ck}.wgsl" < "$WORK/uncol/${ck}.cu" > "$WORK/uncol/${ck}_w.stdout" 2>"$WORK/uncol/${ck}_w.err") \
      || fail "1B UNCOL CUDA ${ck} --target wgsl failed: $(cat "$WORK/uncol/${ck}_w.err")"
    grep -F -q '@compute' "$WORK/uncol/${ck}.wgsl" \
      && grep -F -q '@workgroup_size' "$WORK/uncol/${ck}.wgsl" \
      && grep -F -q "fn ${ck_fn}(" "$WORK/uncol/${ck}.wgsl" \
      || fail "1B UNCOL CUDA ${ck} WGSL missing @compute/@workgroup_size/fn ${ck_fn}("
    scan_grep_zero "1B UNCOL CUDA ${ck} WGSL substituted hardcoded rope_f32" F s "rope_f32" "$WORK/uncol/${ck}.wgsl"

    (cd "$EMPTY" && run_t ./omc --mode cuda --target spirv --out "$WORK/uncol/${ck}.spv" < "$WORK/uncol/${ck}.cu" > "$WORK/uncol/${ck}_spv.stdout" 2>"$WORK/uncol/${ck}_spv.err") \
      || fail "1B UNCOL CUDA ${ck} --target spirv failed: $(cat "$WORK/uncol/${ck}_spv.err")"
    [ "$(hex_slice "$WORK/uncol/${ck}.spv" 0 4)" = "03022307" ] \
      || fail "1B UNCOL CUDA ${ck} SPIR-V bad magic"
    if [ -n "$SPIRV_VAL" ]; then
      run_t "$SPIRV_VAL" "$WORK/uncol/${ck}.spv" 2>"$WORK/uncol/${ck}_spv_val.err" \
        || fail "1B UNCOL CUDA ${ck} spirv-val failed: $(cat "$WORK/uncol/${ck}_spv_val.err")"
    elif [ "$ALLOW_PRE_M8" -eq 0 ]; then
      fail "1B UNCOL CUDA ${ck} missing required spirv-val in strict mode"
    fi
    if [ -n "$SPIRV_DIS" ]; then
      run_t "$SPIRV_DIS" "$WORK/uncol/${ck}.spv" > "$WORK/uncol/${ck}.spvasm" 2>"$WORK/uncol/${ck}_spv_dis.err" \
        || fail "1B UNCOL CUDA ${ck} spirv-dis failed: $(cat "$WORK/uncol/${ck}_spv_dis.err")"
      grep -Eq "OpEntryPoint Kernel %[0-9]+ \"${ck_fn}\"" "$WORK/uncol/${ck}.spvasm" \
        || fail "1B UNCOL CUDA ${ck} SPIR-V missing OpEntryPoint Kernel \"${ck_fn}\""
      scan_grep_zero "1B UNCOL CUDA ${ck} SPIR-V substituted hardcoded rope_f32" F s "rope_f32" "$WORK/uncol/${ck}.spvasm"
    elif [ "$ALLOW_PRE_M8" -eq 0 ]; then
      fail "1B UNCOL CUDA ${ck} missing required spirv-dis in strict mode"
    fi
  done

  # Verify exact SM121 cubin ABI (4 params for vecadd vs 5 params for axpy)
  (cd "$EMPTY" && run_t ./omc --inspect-cubin < "$WORK/uncol/vecadd.cubin" > "$WORK/uncol/cu_insp.txt" 2>"$WORK/uncol/cu_insp.err") \
    || fail "1B UNCOL CUDA --inspect-cubin vecadd failed: $(cat "$WORK/uncol/cu_insp.err")"
  grep -F -q 'kernel: vecadd' "$WORK/uncol/cu_insp.txt" && grep -F -q 'params: 4' "$WORK/uncol/cu_insp.txt" \
    || fail "1B UNCOL CUDA --inspect-cubin vecadd missing kernel/params:4"
  (cd "$EMPTY" && run_t ./omc --inspect-cubin < "$WORK/uncol/axpy.cubin" > "$WORK/uncol/axpy_insp.txt" 2>"$WORK/uncol/axpy_insp.err") \
    || fail "1B UNCOL CUDA --inspect-cubin axpy failed: $(cat "$WORK/uncol/axpy_insp.err")"
  grep -F -q 'kernel: axpy' "$WORK/uncol/axpy_insp.txt" && grep -F -q 'params: 5' "$WORK/uncol/axpy_insp.txt" \
    || fail "1B UNCOL CUDA --inspect-cubin axpy missing kernel/params:5"

  # Verify SM121 SASS instruction semantics (+, -, *, reversed guard, FMA, signed S32 vs unsigned U32 guard)
  grep -F -q 'ISETP.GE.AND ' "$WORK/uncol/vecadd.disasm" \
    && grep -F -q '@P0 EXIT' "$WORK/uncol/vecadd.disasm" \
    && grep -F -q 'FADD R13, R10, R11' "$WORK/uncol/vecadd.disasm" \
    || fail "1B UNCOL CUDA vecadd SASS missing signed ISETP.GE.AND / @P0 EXIT / FADD"
  grep -F -q 'ISETP.GE.U32.AND ' "$WORK/uncol/vecadd_un.disasm" \
    && grep -F -q '@P0 EXIT' "$WORK/uncol/vecadd_un.disasm" \
    && grep -F -q 'FADD R13, R10, R11' "$WORK/uncol/vecadd_un.disasm" \
    || fail "1B UNCOL CUDA vecadd_un SASS missing unsigned ISETP.GE.U32.AND / @P0 EXIT / FADD"
  grep -F -q 'FADD R13, R10, -R11' "$WORK/uncol/vecsub.disasm" \
    || fail "1B UNCOL CUDA vecsub SASS missing negated FADD -"
  grep -F -q 'FMUL R13, R10, R11' "$WORK/uncol/vecmul.disasm" \
    || fail "1B UNCOL CUDA vecmul SASS missing FMUL"
  grep -F -q '@!P0 EXIT' "$WORK/uncol/vecrev.disasm" \
    || fail "1B UNCOL CUDA vecrev SASS missing inverted guard @!P0 EXIT"
  grep -F -q 'FFMA R13, R10, R11, R12' "$WORK/uncol/axpy.disasm" \
    || fail "1B UNCOL CUDA axpy SASS missing FFMA"

  # Complete ALL-PAIRS distinctness across EVERY CUDA variant and EVERY backend (cubin, SASS, WGSL, SPIR-V)
  # plus compare EVERY single variant cubin against hardcoded rope_f32 reference.
  for ck in "${CUDA_VARIANTS[@]}"; do
    ck_cb_sha="$(sha256_file "$WORK/uncol/${ck}.cubin")"
    [ "$ck_cb_sha" != "$rope_ref_sha" ] \
      || fail "1B UNCOL CUDA __global__ ${ck} cubin matches hardcoded rope_f32"
  done
  for ((ci = 0; ci < ${#CUDA_VARIANTS[@]}; ci++)); do
    for ((cj = ci + 1; cj < ${#CUDA_VARIANTS[@]}; cj++)); do
      ka="${CUDA_VARIANTS[$ci]}"
      kb="${CUDA_VARIANTS[$cj]}"
      assert_files_differ "$WORK/uncol/${ka}.cubin" "$WORK/uncol/${kb}.cubin" "1B UNCOL CUDA __global__ cubin (${ka} vs ${kb})"
      assert_files_differ "$WORK/uncol/${ka}.sass" "$WORK/uncol/${kb}.sass" "1B UNCOL CUDA __global__ SASS (${ka} vs ${kb})"
      assert_files_differ "$WORK/uncol/${ka}.wgsl" "$WORK/uncol/${kb}.wgsl" "1B UNCOL CUDA __global__ WGSL (${ka} vs ${kb})"
      assert_files_differ "$WORK/uncol/${ka}.spv" "$WORK/uncol/${kb}.spv" "1B UNCOL CUDA __global__ SPIR-V (${ka} vs ${kb})"
    done
  done
  grep -F -q 'a[idx] + b[idx]' "$WORK/uncol/vecadd.wgsl" && grep -F -q '(idx < params.n)' "$WORK/uncol/vecadd.wgsl" \
    && grep -F -q '(u32(idx) < params.n)' "$WORK/uncol/vecadd_un.wgsl" \
    && grep -F -q 'a[idx] - b[idx]' "$WORK/uncol/vecsub.wgsl" \
    && grep -F -q 'a[idx] * b[idx]' "$WORK/uncol/vecmul.wgsl" && grep -F -q 'idx >= params.n' "$WORK/uncol/vecrev.wgsl" \
    && grep -F -q 'fma(params.alpha, a[idx], b[idx])' "$WORK/uncol/axpy.wgsl" \
    || fail "1B UNCOL CUDA WGSL differential expressions mismatch"
  if [ -n "$SPIRV_DIS" ]; then
    grep -F -q 'OpFAdd' "$WORK/uncol/vecadd.spvasm" && grep -F -q 'OpSLessThan' "$WORK/uncol/vecadd.spvasm" \
      && grep -F -q 'OpULessThan' "$WORK/uncol/vecadd_un.spvasm" \
      && grep -F -q 'OpFSub' "$WORK/uncol/vecsub.spvasm" \
      && grep -F -q 'OpFMul' "$WORK/uncol/vecmul.spvasm" \
      && grep -F -q 'OpSGreaterThanEqual' "$WORK/uncol/vecrev.spvasm" \
      && grep -F -q 'OpExtInst %float %11 fma' "$WORK/uncol/axpy.spvasm" \
      || fail "1B UNCOL CUDA SPIR-V differential opcodes mismatch"
  fi

  # Independent executable Node.js WebAssembly differential semantic oracle on guarded CUDA __global__ u32 kernels
  cat <<'EOF' > "$WORK/uncol/u32_add.cu"
#include <stdint.h>
__global__ void vecadd_u32(const uint32_t *a, const uint32_t *b, uint32_t *c, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) { c[idx] = a[idx] + b[idx]; }
}
EOF
  cat <<'EOF' > "$WORK/uncol/u32_un.cu"
#include <stdint.h>
__global__ void vecadd_u32(const uint32_t *a, const uint32_t *b, uint32_t *c, uint32_t n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) { c[idx] = a[idx] + b[idx]; }
}
EOF
  cat <<'EOF' > "$WORK/uncol/u32_sub.cu"
#include <stdint.h>
__global__ void vecadd_u32(const uint32_t *a, const uint32_t *b, uint32_t *c, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) { c[idx] = a[idx] - b[idx]; }
}
EOF
  cat <<'EOF' > "$WORK/uncol/u32_mul.cu"
#include <stdint.h>
__global__ void vecadd_u32(const uint32_t *a, const uint32_t *b, uint32_t *c, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) { c[idx] = a[idx] * b[idx]; }
}
EOF
  cat <<'EOF' > "$WORK/uncol/u32_rev.cu"
#include <stdint.h>
__global__ void vecadd_u32(const uint32_t *a, const uint32_t *b, uint32_t *c, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx >= n) { c[idx] = a[idx] + b[idx]; }
}
EOF
  for uk in u32_add u32_un u32_sub u32_mul u32_rev; do
    (cd "$EMPTY" && run_t ./omc --mode cuda --target wasm --out "$WORK/uncol/${uk}.wasm" < "$WORK/uncol/${uk}.cu" > "$WORK/uncol/${uk}.stdout" 2>"$WORK/uncol/${uk}.err") \
      || fail "1B UNCOL CUDA ${uk} --target wasm failed: $(cat "$WORK/uncol/${uk}.err")"
  done
  run_t "$NODE_BIN" -e '
const fs = require("fs");
function load(p) {
  const b = fs.readFileSync(p);
  if (!WebAssembly.validate(b)) throw new Error("invalid wasm: " + p);
  return new WebAssembly.Instance(new WebAssembly.Module(b)).exports.vecadd_u32;
}
const add = load(process.argv[1]);
const addUn = load(process.argv[2]);
const sub = load(process.argv[3]);
const mul = load(process.argv[4]);
const rev = load(process.argv[5]);
if (add(19, 7, 4, 2) !== 26 || add(19, 7, 4, 4) !== 0 || add(19, 7, -1, 0) !== 0) throw new Error("signed add/guard mismatch");
if (addUn(19, 7, 4, 2) !== 26 || addUn(19, 7, 4, 4) !== 0 || addUn(19, 7, -1, 0) !== 26) throw new Error("unsigned add/guard mismatch");
if (sub(19, 7, 4, 2) !== 12 || sub(19, 7, 4, 4) !== 0) throw new Error("sub/guard mismatch");
if (mul(19, 7, 4, 2) !== 133 || mul(19, 7, 4, 4) !== 0) throw new Error("mul/guard mismatch");
if (rev(19, 7, 4, 2) !== 0 || rev(19, 7, 4, 4) !== 26) throw new Error("rev guard mismatch");
' "$WORK/uncol/u32_add.wasm" "$WORK/uncol/u32_un.wasm" "$WORK/uncol/u32_sub.wasm" "$WORK/uncol/u32_mul.wasm" "$WORK/uncol/u32_rev.wasm" \
    2>"$WORK/uncol/cu_wasm_node.err" \
    || fail "1B UNCOL CUDA executable WASM differential oracle failed: $(cat "$WORK/uncol/cu_wasm_node.err")"

  pass "1B UNCOL CUDA __global__ differential (6 variants all-pairs: +/-/mul/guard/signed-vs-unsigned/5-param axpy != rope_f32) -> SM121 cubin+SASS + WGSL + SPIR-V + executable WASM oracle PASS"

  # Lean 4 equational theorems -> --mode lean --emit-evp -> zero-axiom Evidentia OMEV02 replay
  (cd "$EMPTY" && run_t ./omc --mode lean --emit-evp --out "$WORK/uncol/ident.evp" < <(grep -E '^theorem (two_plus_three|add_zero_r|add_comm_nat) ' "$REPO_ROOT/examples/uncol/ident.lean") > "$WORK/uncol/ln.stdout" 2>"$WORK/uncol/ln.err") \
    || fail "1B UNCOL Lean --emit-evp failed: $(cat "$WORK/uncol/ln.err")"
  [ ! -s "$WORK/uncol/ln.stdout" ] || fail "1B UNCOL Lean --emit-evp --out leaked stdout"
  grep -F -q 'recursive Nat' "$WORK/uncol/ident.evp" \
    || fail "1B UNCOL Lean .evp missing recursive Nat"
  awk '
    /^theorem User\.two_plus_three$/ { want = "two_plus_three"; next }
    /^theorem User\.add_zero_r$/ { want = "add_zero_r"; next }
    /^theorem User\.add_comm_nat$/ { want = "add_comm_nat"; next }
    want == "two_plus_three" {
      if ($0 == "  (Eq@1 Nat (Uncol.add (Nat.succ (Nat.succ Nat.zero)) (Nat.succ (Nat.succ (Nat.succ Nat.zero)))) (Nat.succ (Nat.succ (Nat.succ (Nat.succ (Nat.succ Nat.zero))))))") ok1 = 1
      want = ""
    }
    want == "add_zero_r" {
      if ($0 == "  (forall a Nat (Eq@1 Nat (Uncol.add a Nat.zero) a))") ok2 = 1
      want = ""
    }
    want == "add_comm_nat" {
      if ($0 == "  (forall a Nat (forall b Nat (Eq@1 Nat (Uncol.add a b) (Uncol.add b a))))") ok3 = 1
      want = ""
    }
    END {
      if (!ok1) { print "User.two_plus_three"; exit 1 }
      if (!ok2) { print "User.add_zero_r"; exit 1 }
      if (!ok3) { print "User.add_comm_nat"; exit 1 }
    }
  ' "$WORK/uncol/ident.evp" > "$WORK/uncol/ln_missing.txt" \
    || fail "1B UNCOL Lean .evp missing expected theorem/statement $(cat "$WORK/uncol/ln_missing.txt")"
  if [ -n "$EVIDENTIA_STORE" ] && [ -x "$EVIDENTIA_STORE" ] && [ -n "$EVIDENTIA_KERNEL" ] && [ -x "$EVIDENTIA_KERNEL" ]; then
    WANT_LEAN_OMEV2_ROOT="719e8c8e476b39890ccfa7951f695e456a82aca72a9fa6a4b616f5156139819f"
    run_t "$EVIDENTIA_STORE" author "$WORK/uncol/ident.evp" "$WORK/uncol/ident.omev2" > "$WORK/uncol/ev_st.out" 2>&1 \
      || fail "1B UNCOL evidentia_store author failed: $(cat "$WORK/uncol/ev_st.out")"
    run_t "$EVIDENTIA_STORE" disassemble "$WORK/uncol/ident.omev2" > "$WORK/uncol/ident.dis" 2>"$WORK/uncol/ev_dis.err" \
      || fail "1B UNCOL evidentia_store disassemble failed: $(cat "$WORK/uncol/ev_dis.err")"
    verify_omev2_theorems_dis "$WORK/uncol/ident.dis"
    run_t "$EVIDENTIA_KERNEL" --verify-v2 "$WORK/uncol/ident.omev2" --require-root "$WANT_LEAN_OMEV2_ROOT" --no-axioms > "$WORK/uncol/ev_kv2_root.out" 2>&1 \
      || fail "1B UNCOL evidentia_kernel_v2 --require-root failed: $(cat "$WORK/uncol/ev_kv2_root.out")"
    grep -F -q 'OMEV02_KERNEL_V2_PASS' "$WORK/uncol/ev_kv2_root.out" \
      && grep -F -q 'decls=24' "$WORK/uncol/ev_kv2_root.out" \
      && grep -F -q "slab_merkle_root=${WANT_LEAN_OMEV2_ROOT}" "$WORK/uncol/ev_kv2_root.out" \
      && grep -F -q 'axiom_mask=0' "$WORK/uncol/ev_kv2_root.out" \
      && grep -F -q 'declared_axioms=NONE' "$WORK/uncol/ev_kv2_root.out" \
      || fail "1B UNCOL evidentia_kernel_v2 missing pinned zero-axiom PASS: $(cat "$WORK/uncol/ev_kv2_root.out")"
    pass "1B UNCOL Lean 4 theorems (3/3 compiled propositions + pinned root ${WANT_LEAN_OMEV2_ROOT:0:16}...) -> Evidentia OMEV02 zero-axiom replay PASS"
  elif [ "$ALLOW_PRE_M8" -eq 0 ]; then
    fail "1B UNCOL missing evidentia_store/evidentia_kernel_v2 for Lean OMEV02 replay in strict mode"
  else
    pass "1B UNCOL Lean 4 theorems -> .evp emitted PASS (evidentia tools absent under --allow-pre-m8)"
  fi
else
  echo "PRE_M8_DEFER [1B] UNCOL --print-langs & 11-way proof deferred under explicit --allow-pre-m8"
fi

# ===========================================================================
# GATE 1C: Empty-Directory Multi-Vendor GPU Targets, Developer CLI & Drivers
# ===========================================================================
echo "=== [Gate 1C] Empty-Directory Multi-Vendor GPU Targets, Developer CLI & Drivers ==="

# Multi-vendor GPU targets
(cd "$EMPTY" && run_t ./omc --target sm90 "${CHIPS_ARG[@]}" --op bf16_block_gemm --cert "$WORK/g_sm90.om3c" --out "$WORK/g_sm90.sass" < /dev/null > "$WORK/g_sm90.stdout" 2>"$WORK/g_sm90.err") \
  || fail "1C --target sm90 failed: $(cat "$WORK/g_sm90.err")"
[ ! -s "$WORK/g_sm90.stdout" ] && [ "$(file_size "$WORK/g_sm90.sass")" -gt 0 ] && [ $(( $(file_size "$WORK/g_sm90.sass") % 16 )) -eq 0 ] \
  || fail "1C sm90 invalid SASS output"
pass "1C --target sm90 ($(file_size "$WORK/g_sm90.sass") B SASS + 96B OM3C01) PASS"

(cd "$EMPTY" && run_t ./omc --target sm121 "${CHIPS_ARG[@]}" --op rope_f32 --cert "$WORK/g_sm121.om3c" --hxp "$WORK/g_sm121.hxp" --out "$WORK/g_sm121.sass" < /dev/null > "$WORK/g_sm121.stdout" 2>"$WORK/g_sm121.err") \
  || fail "1C --target sm121 failed: $(cat "$WORK/g_sm121.err")"
[ ! -s "$WORK/g_sm121.stdout" ] && [ "$(file_size "$WORK/g_sm121.sass")" -gt 0 ] && [ $(( $(file_size "$WORK/g_sm121.sass") % 16 )) -eq 0 ] \
  || fail "1C sm121 invalid SASS output"
[ "$(hex_slice "$WORK/g_sm121.hxp" 0 4)" = "48585031" ] || fail "1C sm121 bad HXP1 magic"
pass "1C --target sm121 ($(file_size "$WORK/g_sm121.sass") B SASS + HXP1 + 96B OM3C01) PASS"

cat <<'EOF' > "$WORK/in/min_gfx942.isa"
K min_nop 8 8 0 0 8 8 0 64 64 7 0xaf0103 0x184 8
A out 0 8 0
F 4 1
B 4 0 23 9 0x17f
D 4 0 0 0 16
D 4 1 0 16 7
I 4 0 1
EOF
(cd "$EMPTY" && run_t ./omc --target gfx942 --out "$WORK/g_gfx942.hsaco" < "$WORK/in/min_gfx942.isa" > "$WORK/g_gfx942.stdout" 2>"$WORK/g_gfx942.err") \
  || fail "1C --target gfx942 failed: $(cat "$WORK/g_gfx942.err")"
[ ! -s "$WORK/g_gfx942.stdout" ] || fail "1C gfx942 --out leaked stdout"
verify_elf64 "$WORK/g_gfx942.hsaco" "e000" "1C gfx942 HSACO"
pass "1C --target gfx942 HSA v5 ELF64 (EM_AMDGPU=0x00e0) PASS"

if [ "$HAS_M8_TOOLS" -eq 1 ]; then
  (cd "$EMPTY" && run_t ./omc --target gfx1201 --chip amd-r9700 --op vadd_f32 --out "$WORK/g_gfx1201.hsaco" \
    </dev/null > "$WORK/g_gfx1201.stdout" 2>"$WORK/g_gfx1201.err") \
    || fail "1C --target gfx1201 failed: $(cat "$WORK/g_gfx1201.err")"
  [ ! -s "$WORK/g_gfx1201.stdout" ] || fail "1C gfx1201 --out leaked stdout"
  verify_elf64 "$WORK/g_gfx1201.hsaco" "e000" "1C gfx1201 HSACO"
  [ "$(hex_slice "$WORK/g_gfx1201.hsaco" 48 4)" = 4e000000 ] || fail "1C gfx1201 e_flags"
  pass "1C --target gfx1201 HSA v5 Wave32 vector addition PASS"
fi

(cd "$EMPTY" && run_t ./omc --target intel-xe "${CHIPS_ARG[@]}" --chip intel-xe3-ptl --op xmx_dpas_bf16 --cert "$WORK/g_xe.om3c" --out "$WORK/g_xe.bin" < /dev/null > "$WORK/g_xe.stdout" 2>"$WORK/g_xe.err") \
  || fail "1C --target intel-xe failed: $(cat "$WORK/g_xe.err")"
[ ! -s "$WORK/g_xe.stdout" ] && [ "$(file_size "$WORK/g_xe.bin")" -gt 0 ] \
  || fail "1C intel-xe empty or leaked stdout"
pass "1C --target intel-xe ($(file_size "$WORK/g_xe.bin") B EU ISA + 96B OM3C01) PASS"

(cd "$EMPTY" && run_t ./omc --target tile-a64 "${CHIPS_ARG[@]}" --chip grace-x925 --op mxfp4_moe_gemm --cert "$WORK/g_ta64.om3c" --out "$WORK/g_ta64.bin" < /dev/null > "$WORK/g_ta64.stdout" 2>"$WORK/g_ta64.err") \
  || fail "1C --target tile-a64 failed: $(cat "$WORK/g_ta64.err")"
[ ! -s "$WORK/g_ta64.stdout" ] && [ "$(file_size "$WORK/g_ta64.bin")" -gt 0 ] \
  || fail "1C tile-a64 empty or leaked stdout"
pass "1C --target tile-a64 ($(file_size "$WORK/g_ta64.bin") B + 96B OM3C01) PASS"

if [ "$HAS_M8_TOOLS" -eq 1 ]; then
  (cd "$EMPTY" && run_t ./omc --target sm103 --op vecadd_sm103 --out "$WORK/g_sm103.sass" < /dev/null > "$WORK/g_sm103.stdout" 2>"$WORK/g_sm103.err") \
    || fail "1C --target sm103 failed: $(cat "$WORK/g_sm103.err")"
  [ ! -s "$WORK/g_sm103.stdout" ] && [ "$(file_size "$WORK/g_sm103.sass")" -eq 512 ] \
    || fail "1C sm103 expected 512B SASS"
  pass "1C --target sm103 (vecadd_sm103 512 B) PASS"
else
  echo "PRE_M8_DEFER [1C] --target sm103 deferred under explicit --allow-pre-m8"
fi

# --target sm121 --cubin + --inspect-cubin
if [ "$HAS_M7_CUBIN" -eq 1 ]; then
  t0="$(now_ms)"
  (cd "$EMPTY" && run_t ./omc --target sm121 "${CHIPS_ARG[@]}" --op rope_f32 --cubin --fn strict_rope --out "$WORK/g_rope.cubin" < /dev/null > "$WORK/g_cb.stdout" 2>"$WORK/g_cb.err") \
    || fail "1C --target sm121 --cubin failed: $(cat "$WORK/g_cb.err")"
  t1="$(now_ms)"
  CUBIN_MS=$((t1 - t0))
  [ ! -s "$WORK/g_cb.stdout" ] || fail "1C --cubin --out leaked stdout"
  verify_cubin_elf "$WORK/g_rope.cubin" "strict_rope" "1C sm121 cubin"
  pass "1C --target sm121 --cubin --fn strict_rope ($(file_size "$WORK/g_rope.cubin") B EM_CUDA) PASS (${CUBIN_MS} ms)"

  if [ "$HAS_M8_TOOLS" -eq 1 ]; then
    (cd "$EMPTY" && run_t ./omc --inspect-cubin < "$WORK/g_rope.cubin" > "$WORK/g_insp.txt" 2>"$WORK/g_insp.err") \
      || fail "1C --inspect-cubin valid cubin failed: $(cat "$WORK/g_insp.err")"
    grep -F -q 'sm_121' "$WORK/g_insp.txt" || fail "1C --inspect-cubin missing sm_121"
    grep -F -q 'strict_rope' "$WORK/g_insp.txt" || fail "1C --inspect-cubin missing strict_rope"
    dd if="$WORK/g_rope.cubin" bs=1 count=32 of="$WORK/g_rope_trunc.cubin" 2>/dev/null
    flip_byte "$WORK/g_rope.cubin" 0 "$WORK/g_rope_corrupt.cubin"
    for bad_cb in "$WORK/g_rope_trunc.cubin" "$WORK/g_rope_corrupt.cubin"; do
      cb_rc=0
      (cd "$EMPTY" && run_t ./omc --inspect-cubin --out "$WORK/bad_insp.out" < "$bad_cb" > "$WORK/bad_insp.stdout" 2>"$WORK/bad_insp.err") || cb_rc=$?
      [ "$cb_rc" -eq 2 ] && [ ! -s "$WORK/bad_insp.stdout" ] && [ ! -e "$WORK/bad_insp.out" ] \
        || fail "1C --inspect-cubin expected rc=2 on $(basename "$bad_cb") got rc=$cb_rc"
    done
    pass "1C --inspect-cubin valid PASS + truncated/corrupt cubin rejected fail-closed (rc=2)"
  else
    echo "PRE_M8_DEFER [1C] --inspect-cubin deferred under explicit --allow-pre-m8"
  fi
else
  echo "PRE_M8_DEFER [1C] --cubin/--inspect-cubin deferred under explicit --allow-pre-m8"
fi

# --disasm sm121 & --disasm sm121 --pairs
if [ "$HAS_M7_DISASM" -eq 1 ]; then
  t0="$(now_ms)"
  (cd "$EMPTY" && run_t ./omc --disasm sm121 < "$WORK/g_sm121.sass" > "$WORK/g_dis.txt" 2>"$WORK/g_dis.err") \
    || fail "1C --disasm sm121 failed: $(cat "$WORK/g_dis.err")"
  (cd "$EMPTY" && run_t ./omc --disasm sm121 --pairs < "$WORK/g_sm121.sass" > "$WORK/g_disp.txt" 2>"$WORK/g_disp.err") \
    || fail "1C --disasm sm121 --pairs failed: $(cat "$WORK/g_disp.err")"
  t1="$(now_ms)"
  DISASM_MS=$((t1 - t0))
  grep -F -q '/*0000*/' "$WORK/g_dis.txt" || fail "1C --disasm sm121 missing /*0000*/"
  grep -Eq '^0000 [0-9a-f]{16} [0-9a-f]{16} ' "$WORK/g_disp.txt" \
    || fail "1C --disasm sm121 --pairs malformed header: $(head -n 1 "$WORK/g_disp.txt")"
  printf '0123456789abcde' > "$WORK/in/bad_sass_15b.bin"
  dis_rc=0
  (cd "$EMPTY" && run_t ./omc --disasm sm121 --out "$WORK/bad_dis.txt" < "$WORK/in/bad_sass_15b.bin" > "$WORK/bad_dis.stdout" 2>"$WORK/bad_dis.err") || dis_rc=$?
  [ "$dis_rc" -eq 2 ] && [ ! -s "$WORK/bad_dis.stdout" ] && [ ! -e "$WORK/bad_dis.txt" ] \
    || fail "1C --disasm sm121 expected rc=2 on malformed 15B SASS got rc=$dis_rc"
  pass "1C --disasm sm121 & --pairs PASS + malformed refusal rc=2 (${DISASM_MS} ms)"
else
  echo "PRE_M8_DEFER [1C] --disasm sm121 deferred under explicit --allow-pre-m8"
fi

# --gpu-doctor + all 10 driver directives
if [ "$HAS_M8_TOOLS" -eq 1 ]; then
  (cd "$EMPTY" && run_t ./omc --gpu-doctor > "$WORK/g_doc.txt" 2>"$WORK/g_doc.err") \
    || fail "1C --gpu-doctor failed: $(cat "$WORK/g_doc.err")"
  [ -s "$WORK/g_doc.txt" ] || fail "1C --gpu-doctor produced empty output"
  grep -F -q 'strictly read-only' "$WORK/g_doc.txt" || fail "1C --gpu-doctor missing read-only marker"
  grep -F -q 'mode_a' "$WORK/g_doc.txt" || fail "1C --gpu-doctor missing mode_a report"
  grep -F -q 'mode_b' "$WORK/g_doc.txt" || fail "1C --gpu-doctor missing mode_b report"
  pass "1C --gpu-doctor read-only host report PASS"

  for drv in spark spark-nvrm spark-blas spark-dnn spark-math spark-all amd-kfd intel-xe memlend hailo; do
    cat <<EOF > "$WORK/in/drv_${drv}.om"
om2
driver ${drv}
fn main to int
  ret 0
end
EOF
    (cd "$EMPTY" && run_t ./omc --target a64linux --out "$WORK/drv_${drv}" < "$WORK/in/drv_${drv}.om" > "$WORK/drv_${drv}.stdout" 2>"$WORK/drv_${drv}.err") \
      || fail "1C driver ${drv} empty-dir compile failed: $(cat "$WORK/drv_${drv}.err")"
    [ ! -s "$WORK/drv_${drv}.stdout" ] || fail "1C driver ${drv} --out leaked stdout"
    verify_elf64 "$WORK/drv_${drv}" "b700" "1C driver ${drv}"
    chmod 755 "$WORK/drv_${drv}"
    run_t "$WORK/drv_${drv}" || fail "1C driver ${drv} native host run failed"
  done
  pass "1C all 10 driver directives (spark, spark-nvrm, spark-blas, spark-dnn, spark-math, spark-all, amd-kfd, intel-xe, memlend, hailo) empty-dir compile & run PASS"
else
  echo "PRE_M8_DEFER [1C] --gpu-doctor & 10 driver directives deferred under explicit --allow-pre-m8"
fi

# ===========================================================================
# GATE 1D: Empty-Directory Dynamic --build-app Catalog & CUDA Shared Libraries
# ===========================================================================
echo "=== [Gate 1D] Empty-Directory Dynamic --build-app Catalog & Shared Libraries ==="

if [ "$HAS_M8_TOOLS" -eq 1 ]; then
  (cd "$EMPTY" && run_t ./omc --build-app list > "$WORK/app_list.txt" 2>"$WORK/app_list.err") \
    || fail "1D --build-app list failed: $(cat "$WORK/app_list.err")"
  verify_app_catalog_file "$WORK/app_list.txt"
  pass "1D --build-app list verified exact ${#EXPECTED_STRICT_APPS[@]}-app Omega 2.0 catalog ($APP_TOTAL unique apps == ${#EXPECTED_STRICT_APPS[@]})"

  SEEN_LIBCUDA=0
  SEEN_LIBCUDART=0
  SEEN_LIBCUBLAS=0
  SEEN_LIBCUBLASLT=0
  SEEN_OMMP_MORPH=0
  SEEN_BRIDGE_SHLIB=0
  SEEN_BRIDGE_NATIVE=0
  SEEN_BRIDGE_TOC=0
  : > "$WORK/empty_reset_method"
  mkdir -p "$WORK/ommp_st"

  t0="$(now_ms)"
  for app in "${APP_LIST[@]}"; do
    app_bin="$WORK/apps/$app"
    (cd "$EMPTY" && run_t ./omc --build-app "$app" --out "$app_bin" > "$WORK/apps/${app}.stdout" 2>"$WORK/apps/${app}.err") \
      || fail "1D --build-app $app empty-dir build failed: $(cat "$WORK/apps/${app}.err")"
    [ ! -s "$WORK/apps/${app}.stdout" ] || fail "1D --build-app $app --out leaked stdout"
    case "$app" in
      aienux-spark-efi|aienux-spark-efi-qemu)
        verify_pecoff_efi "$app_bin" "64aa" "1D app $app"
        APPS_BUILT=$((APPS_BUILT + 1))
        continue
        ;;
      aienux-allen-fw)
        verify_pecoff_efi "$app_bin" "6486" "1D app $app"
        APPS_BUILT=$((APPS_BUILT + 1))
        continue
        ;;
      aienos-hud|aienos-forge-app|aienos-telepathy-mac)
        verify_macho_arm64_codesig "$app_bin" "1D app $app"
        APPS_BUILT=$((APPS_BUILT + 1))
        continue
        ;;
      *)
        verify_elf64 "$app_bin" "b700" "1D app $app"
        chmod 755 "$app_bin"
        APPS_BUILT=$((APPS_BUILT + 1))
        ;;
    esac

    case "$app" in
      sym)
        run_t "$app_bin" help > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D sym help failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'Symphony  /  Atlas' "$WORK/apps/${app}.test" \
          || fail "1D sym missing banner"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      spark-vfio-boot)
        run_t "$app_bin" --selftest > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D spark-vfio-boot --selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMEGA_VFIO_GSP_BOOT_SELFTEST: PASS' "$WORK/apps/${app}.test" \
          || fail "1D spark-vfio-boot missing PASS banner"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      spark-vfio-compute)
        run_t "$app_bin" selftest > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D spark-vfio-compute selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMEGA_VFIO_V6_SELFTEST: PASS' "$WORK/apps/${app}.test" \
          || fail "1D spark-vfio-compute missing PASS banner"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      spark-vfio-probe)
        run_t "$app_bin" --reset-method "$WORK/empty_reset_method" --preflight-only > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D spark-vfio-probe --preflight-only failed: $(cat "$WORK/apps/${app}.test")"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      diffusion-parity)
        run_t "$app_bin" --audit > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D diffusion-parity --audit failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'PASS: 19/19 SM121 kernels' "$WORK/apps/${app}.test" \
          || fail "1D diffusion-parity missing 19/19 PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      diffusion-av)
        run_t "$app_bin" --audit > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D diffusion-av --audit failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'PASS: 17/17 AV SM121 kernels' "$WORK/apps/${app}.test" \
          || fail "1D diffusion-av missing 17/17 PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      gpu-prof)
        run_t "$app_bin" words 0 0 > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D gpu-prof words 0 0 failed: $(cat "$WORK/apps/${app}.test")"
        grep -Eq '^537206870$' "$WORK/apps/${app}.test" \
          || fail "1D gpu-prof unexpected stamp output"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      intel-xe-launch|intel-xe3-launch)
        if ! run_t "$app_bin" --selftest > "$WORK/apps/${app}.test" 2>&1; then
          run_t "$app_bin" selftest > "$WORK/apps/${app}.test" 2>&1 \
            || fail "1D $app selftest failed: $(cat "$WORK/apps/${app}.test")"
        fi
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      amd-kfd-launch)
        if ! run_t "$app_bin" --selftest > "$WORK/apps/${app}.test" 2>&1; then
          run_t "$app_bin" selftest > "$WORK/apps/${app}.test" 2>&1 \
            || fail "1D amd-kfd-launch selftest failed: $(cat "$WORK/apps/${app}.test")"
        fi
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      amd-rdna)
        run_t "$app_bin" selftest > "$WORK/apps/${app}.test" 2>&1 || fail "1D amd-rdna selftest failed"
        grep -q 'host=PASS .*hardware=NOT_RUN' "$WORK/apps/${app}.test" || fail "1D amd-rdna missing host result"
        run_t "$app_bin" replay vadd_f32 "$WORK/g_gfx1201.hsaco" > "$WORK/apps/${app}.replay" 2>&1 \
          || fail "1D amd-rdna replay failed"
        grep -q 'replay=PASS .*values=257 hardware=NOT_RUN' "$WORK/apps/${app}.replay" || fail "1D amd-rdna replay result"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      amd-serve)
        run_t "$app_bin" --self-test > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D amd-serve --self-test failed: $(cat "$WORK/apps/${app}.test")"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      gguf-tok)
        run_t "$app_bin" --self-test > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D gguf-tok --self-test failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q "GGUF_TOK_SELFTEST=PASS" "$WORK/apps/${app}.test" \
          || fail "1D gguf-tok missing PASS banner"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      glm54-serve)
        run_t "$app_bin" --self-test > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D glm54-serve --self-test failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q "GLM54_SERVE_SELFTEST=PASS" "$WORK/apps/${app}.test" \
          || fail "1D glm54-serve missing PASS banner"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      spirv-val)
        run_t "$app_bin" --selftest > "$WORK/apps/${app}.st" 2>&1 \
          || fail "1D spirv-val --selftest failed: $(cat "$WORK/apps/${app}.st")"
        run_t "$app_bin" "$WORK/t_scalar.spv" > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D spirv-val rejected valid scalar SPIR-V: $(cat "$WORK/apps/${app}.test")"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      spirv-run|multi-vendor-qual)
        run_t "$app_bin" --selftest > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D $app --selftest failed: $(cat "$WORK/apps/${app}.test")"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      rv64-sim)
        rv_rc=0
        run_t "$app_bin" "$WORK/cpu_rv64.elf" >/dev/null 2>"$WORK/apps/${app}.test" || rv_rc=$?
        [ "$rv_rc" -eq 85 ] || fail "1D rv64-sim expected exit 85 got $rv_rc"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      oxir-check)
        (cd "$EMPTY" && run_t "$app_bin" --chip sm121 < "$WORK/in/t_oxir.bin" > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D oxir-check failed on valid OXIR01: $(cat "$WORK/apps/${app}.test")"
        grep -Eq '^SEMANTIC_ID=[0-9a-f]{64}$' "$WORK/apps/${app}.test" \
          || fail "1D oxir-check bad SEMANTIC_ID"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      pjrt-x86-emit)
        (cd "$EMPTY" && run_t "$app_bin" "$WORK/libs/libpjrt_omega_x86.so" > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D pjrt-x86-emit failed: $(cat "$WORK/apps/${app}.test")"
        verify_elf64 "$WORK/libs/libpjrt_omega_x86.so" "3e00" "1D pjrt-x86-emit output" "0300"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      ommp-morph)
        SEEN_OMMP_MORPH=1
        [ -s "$WORK/printed_chips.tsv" ] || fail "1D ommp-morph requires --print-chips output"
        (cd "$EMPTY" && run_t "$app_bin" selftest --chips "$WORK/printed_chips.tsv" --out-dir "$WORK/ommp_st" > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D ommp-morph selftest --chips failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMMP_SELFTEST PASS' "$WORK/apps/${app}.test" \
          || fail "1D ommp-morph missing OMMP_SELFTEST PASS: $(cat "$WORK/apps/${app}.test")"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      libcuda-emit)
        SEEN_LIBCUDA=1
        (cd "$EMPTY" && run_t "$app_bin" --out "$WORK/libs/libcuda.so.1" > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D libcuda-emit failed: $(cat "$WORK/apps/${app}.test")"
        verify_shared_lib "$WORK/libs/libcuda.so.1" "libcuda.so.1" "cuInit" "1D libcuda.so.1"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      libcudart-emit)
        SEEN_LIBCUDART=1
        (cd "$EMPTY" && run_t "$app_bin" --out "$WORK/libs/libcudart.so.13" > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D libcudart-emit failed: $(cat "$WORK/apps/${app}.test")"
        verify_shared_lib "$WORK/libs/libcudart.so.13" "libcudart.so.13" "cudaMalloc" "1D libcudart.so.13"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      libcublas-emit)
        SEEN_LIBCUBLAS=1
        (cd "$EMPTY" && run_t "$app_bin" --out "$WORK/libs/libcublas.so.13" > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D libcublas-emit failed: $(cat "$WORK/apps/${app}.test")"
        verify_shared_lib "$WORK/libs/libcublas.so.13" "libcublas.so.13" "cublasCreate_v2" "1D libcublas.so.13"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      libcublaslt-emit)
        SEEN_LIBCUBLASLT=1
        (cd "$EMPTY" && run_t "$app_bin" --out "$WORK/libs/libcublasLt.so.13" > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D libcublaslt-emit failed: $(cat "$WORK/apps/${app}.test")"
        verify_shared_lib "$WORK/libs/libcublasLt.so.13" "libcublasLt.so.13" "cublasLtCreate" "1D libcublasLt.so.13"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      bridge-shlib)
        SEEN_BRIDGE_SHLIB=1
        cat <<'EOF' > "$WORK/shlib_test/strict_lib.om"
object
om2
export fn omega_strict_add a ulong b ulong to ulong
ret add a b
end
EOF
        printf 'soname\tlibomstrict.so.1\nexport\tomega_strict_add\t999\ncall\tomega_strict_add\t42\t19\t23\n' \
          > "$WORK/shlib_test/strict_lib.tsv"
        (cd "$EMPTY" && run_t ./omc < "$WORK/shlib_test/strict_lib.om" > "$WORK/shlib_test/strict_lib.obj" 2>"$WORK/apps/${app}.obj.err") \
          || fail "1D bridge-shlib OMOBJ001 compile failed: $(cat "$WORK/apps/${app}.obj.err")"
        (cd "$EMPTY" && run_t "$app_bin" lib "$WORK/shlib_test/strict_lib.tsv" "$WORK/shlib_test/strict_lib.obj" "$WORK/shlib_test/libomstrict.so.1" > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D bridge-shlib lib link failed: $(cat "$WORK/apps/${app}.test")"
        verify_shared_lib "$WORK/shlib_test/libomstrict.so.1" "libomstrict.so.1" "omega_strict_add" "1D bridge-shlib libomstrict.so.1"
        (cd "$EMPTY" && run_t "$app_bin" call "$WORK/shlib_test/strict_lib.tsv" "$WORK/shlib_test/strict_probe" > "$WORK/apps/${app}.call.test" 2>&1) \
          || fail "1D bridge-shlib call probe emit failed: $(cat "$WORK/apps/${app}.call.test")"
        chmod 755 "$WORK/shlib_test/strict_probe"
        (cd "$EMPTY" && run_t "$WORK/shlib_test/strict_probe" > "$WORK/apps/${app}.run.test" 2>&1) \
          || fail "1D bridge-shlib dynamic loader probe failed: $(cat "$WORK/apps/${app}.run.test")"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      bridge-native)
        SEEN_BRIDGE_NATIVE=1
        printf 'fn addtwo a ulong b ulong to ulong\nret add a b\nend\n' > "$WORK/shlib_test/unit_fn.om"
        (cd "$EMPTY" && run_t ./omc < "$WORK/shlib_test/unit_fn.om" > "$WORK/shlib_test/unit_fn.code" 2>"$WORK/apps/${app}.code.err") \
          || fail "1D bridge-native function-mode compile failed: $(cat "$WORK/apps/${app}.code.err")"
        bn_clen="$(file_size "$WORK/shlib_test/unit_fn.code")"
        (cd "$EMPTY" && { cat "$WORK/shlib_test/unit_fn.om"; printf '\0%08d' "$bn_clen"; cat "$WORK/shlib_test/unit_fn.code"; } | run_t "$app_bin" h > "$WORK/shlib_test/unit_fn.h" 2>"$WORK/apps/${app}.test") \
          || fail "1D bridge-native header emit failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMEGA_NATIVE_H' "$WORK/shlib_test/unit_fn.h" \
          && grep -F -q 'omega_addtwo' "$WORK/shlib_test/unit_fn.h" \
          || fail "1D bridge-native missing OMEGA_NATIVE_H/omega_addtwo"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      omarc)
        (cd "$EMPTY" && printf 'strict-omarc-payload-0123456789' | run_t "$app_bin" pack "$WORK/apps/omarc_store" s1 > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D omarc pack failed: $(cat "$WORK/apps/${app}.test")"
        (cd "$EMPTY" && run_t "$app_bin" verify "$WORK/apps/omarc_store" s1 > "$WORK/apps/${app}.vf.test" 2>&1) \
          || fail "1D omarc verify failed: $(cat "$WORK/apps/${app}.vf.test")"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      omds)
        printf 'strict-omds-payload-0123456789' > "$WORK/apps/omds_in.bin"
        (cd "$EMPTY" && run_t "$app_bin" pack 1 256 "$WORK/apps/omds_in.bin" "$WORK/apps/omds_out.omds" > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D omds pack failed: $(cat "$WORK/apps/${app}.test")"
        (cd "$EMPTY" && run_t "$app_bin" verify "$WORK/apps/omds_out.omds" > "$WORK/apps/${app}.vf.test" 2>&1) \
          || fail "1D omds verify failed: $(cat "$WORK/apps/${app}.vf.test")"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      omkc)
        (cd "$EMPTY" && run_t "$app_bin" direct > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D omkc direct failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q "OMKC_DIRECT PASS" "$WORK/apps/${app}.test" \
          || fail "1D omkc direct missing PASS banner"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      bridge-toc)
        SEEN_BRIDGE_TOC=1
        (cd "$EMPTY" && printf 'C\nfn addtwo a ulong b ulong to ulong\nret add a b\nend\n' | run_t "$app_bin" > "$WORK/shlib_test/unit_fn.c" 2>"$WORK/apps/${app}.test") \
          || fail "1D bridge-toc C emit failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'addtwo' "$WORK/shlib_test/unit_fn.c" \
          || fail "1D bridge-toc output missing addtwo"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      omega-mcp)
        (cd "$EMPTY" && printf '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}\n' | run_t "$app_bin" --omc "$EMPTY/omc" > "$WORK/apps/${app}.test" 2>"$WORK/apps/${app}.err") \
          || fail "1D omega-mcp initialize failed: $(cat "$WORK/apps/${app}.err")"
        grep -F -q "$OMC_SHA256" "$WORK/apps/${app}.test" \
          || fail "1D omega-mcp initialize missing live omc sha256"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      harness-law)
        run_t "$app_bin" self-test > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D harness-law self-test failed: $(cat "$WORK/apps/${app}.test")"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      omega-inspector)
        printf 'om2\nfn main to int\n  ret 0\nend\n' > "$WORK/apps/insp_ok.om"
        run_t "$app_bin" scan --strict --json "$WORK/apps/insp_ok.om" > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D omega-inspector scan failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q '"verdict":"CLEAN"' "$WORK/apps/${app}.test" \
          || fail "1D omega-inspector missing CLEAN verdict"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      aegis-core)
        printf 'INIT 4 100 50\nAGENT 1 1\nVERIFY\nQUIT\n' | run_t "$app_bin" > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D aegis-core verify failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'CHAIN OK' "$WORK/apps/${app}.test" \
          || fail "1D aegis-core missing CHAIN OK"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      omega-router)
        run_t "$app_bin" --models > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D omega-router --models failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q '"data"' "$WORK/apps/${app}.test" \
          || fail "1D omega-router --models missing JSON data"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      zinga)
        mkdir -p "$WORK/apps/zg_st"
        run_t "$app_bin" keygen "$WORK/apps/zg_st/k.key" "$WORK/apps/zg_st/k.pub" > "$WORK/apps/${app}.test" 2>&1 \
          && run_t "$app_bin" init "$WORK/apps/zg_st/s" "$WORK/apps/zg_st/k.key" "$WORK/apps/zg_st/k.pub" >> "$WORK/apps/${app}.test" 2>&1 \
          && run_t "$app_bin" verify "$WORK/apps/zg_st/s" >> "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D zinga keygen/init/verify failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'ZINGA_VERIFY_PASS' "$WORK/apps/${app}.test" \
          || fail "1D zinga missing ZINGA_VERIFY_PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      evidentia-v2)
        run_t "$app_bin" --selftest > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D evidentia-v2 --selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMEV02_KERNEL_V2_SELFTEST: PASS' "$WORK/apps/${app}.test" \
          || fail "1D evidentia-v2 missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      fleet-watch-keygen)
        run_t "$app_bin" selftest > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D fleet-watch-keygen selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'ED25519_RFC8032_PASS' "$WORK/apps/${app}.test" \
          || fail "1D fleet-watch-keygen missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      droid-node)
        run_t "$app_bin" selftest > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D droid-node selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMDN01 SELFTEST PASS' "$WORK/apps/${app}.test" \
          || fail "1D droid-node missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      droid-relay)
        OMBG_SELFTEST=1 run_t "$app_bin" > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D droid-relay selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMBG01_RELAY_SELFTEST PASS' "$WORK/apps/${app}.test" \
          || fail "1D droid-relay missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      droid-funnel)
        run_t "$app_bin" flood-test 16 8 "$WORK/apps/df_qt.omqt" > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D droid-funnel flood-test failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMFN03_FLOOD_PASS' "$WORK/apps/${app}.test" \
          || fail "1D droid-funnel missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      droid-bazinga-bridge)
        run_t "$app_bin" selftest > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D droid-bazinga-bridge selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'BAZINGA_BRIDGE_SELFTEST PASS' "$WORK/apps/${app}.test" \
          || fail "1D droid-bazinga-bridge missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      telepathy-udp)
        run_t "$app_bin" > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D telepathy-udp selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'raddr=' "$WORK/apps/${app}.test" \
          || fail "1D telepathy-udp missing raddr="
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      droid-hub)
        OMEGA_COCKPIT_TEST=1 run_t "$app_bin" > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D droid-hub selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMEGA_COCKPIT_SELFTEST PASS' "$WORK/apps/${app}.test" \
          || fail "1D droid-hub missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      omega-stack-init)
        run_t "$app_bin" --omc "$EMPTY/omc" --prefix "$WORK/apps/si_dry" --profile all --dry-run > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D omega-stack-init --dry-run failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMEGA_STACK_INIT DRY_RUN profile=all built=42/42' "$WORK/apps/${app}.test" \
          || fail "1D omega-stack-init missing 42/42 dry-run"
        run_t "$app_bin" --omc "$EMPTY/omc" --prefix "$WORK/apps/si_dry_p" --profile privacy --dry-run > "$WORK/apps/${app}.priv.test" 2>&1 \
          || fail "1D omega-stack-init --profile privacy --dry-run failed: $(cat "$WORK/apps/${app}.priv.test")"
        grep -F -q 'OMEGA_STACK_INIT DRY_RUN profile=privacy built=11/11' "$WORK/apps/${app}.priv.test" \
          || fail "1D omega-stack-init missing privacy 11/11 dry-run"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      ip-shield)
        run_t "$app_bin" policy > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D ip-shield policy failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'wetheusers.ai' "$WORK/apps/${app}.test" \
          || fail "1D ip-shield policy missing wetheusers.ai"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      we-the-users)
        run_t "$app_bin" > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D we-the-users failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'wetheusers.ai' "$WORK/apps/${app}.test" \
          || fail "1D we-the-users missing wetheusers.ai"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      omega-commons)
        run_t "$app_bin" version > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D omega-commons version failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'omega-commons ' "$WORK/apps/${app}.test" \
          || fail "1D omega-commons missing banner"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      omega-fhe)
        run_t "$app_bin" selftest > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D omega-fhe selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'roundtrip=exact' "$WORK/apps/${app}.test" \
          || fail "1D omega-fhe missing roundtrip=exact"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      omega-zk)
        run_t "$app_bin" selftest > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D omega-zk selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'PASS' "$WORK/apps/${app}.test" \
          || fail "1D omega-zk missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      aien-provenance)
        run_t "$app_bin" sha256 abc > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D aien-provenance sha256 failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad' "$WORK/apps/${app}.test" \
          || fail "1D aien-provenance missing NIST sha256"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      halo-zk-blind)
        run_t "$app_bin" selftest > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D halo-zk-blind selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMEGA-HALO-ZK SELFTEST PASS' "$WORK/apps/${app}.test" \
          || fail "1D halo-zk-blind missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      halo-pq-crypto)
        run_t "$app_bin" selftest > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D halo-pq-crypto selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMEGA-HALO-PQ SELFTEST PASS' "$WORK/apps/${app}.test" \
          || fail "1D halo-pq-crypto missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      halo-exit-server)
        run_t "$app_bin" selftest > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D halo-exit-server selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMEGA-HALO-EXIT SELFTEST PASS' "$WORK/apps/${app}.test" \
          || fail "1D halo-exit-server missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      halo-exit-client)
        run_t "$app_bin" selftest > "$WORK/apps/${app}.test" 2>&1 \
          || fail "1D halo-exit-client selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMEGA-EXIT-CLIENT SELFTEST PASS' "$WORK/apps/${app}.test" \
          || fail "1D halo-exit-client missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      aienux-spec-audit)
        (cd "$EMPTY" && run_t "$app_bin" > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D aienux-spec-audit empty-dir run failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'SPEC_AUDIT PASS sites=84' "$WORK/apps/${app}.test" \
          || fail "1D aienux-spec-audit missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      aienos-serve)
        (cd "$EMPTY" && OMEGA_SERVE_TEST=1 run_t "$app_bin" > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D aienos-serve self-test failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMEGA_SERVER_SELF_TEST PASS' "$WORK/apps/${app}.test" \
          || fail "1D aienos-serve missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      aienos-halo)
        (cd "$EMPTY" && run_t "$app_bin" selftest > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D aienos-halo selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'OMEGA-HALO SELFTEST PASS' "$WORK/apps/${app}.test" \
          || fail "1D aienos-halo missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      aienos-loom)
        (cd "$EMPTY" && run_t "$app_bin" --selftest > "$WORK/apps/${app}.test" 2>&1) \
          || fail "1D aienos-loom --selftest failed: $(cat "$WORK/apps/${app}.test")"
        grep -F -q 'LOOM_CORE_SELFTEST_PASS' "$WORK/apps/${app}.test" \
          || fail "1D aienos-loom missing PASS"
        APPS_VERIFIED=$((APPS_VERIFIED + 1))
        ;;
      *)
        ;;
    esac
  done
  t1="$(now_ms)"
  BUILD_APP_MS=$((t1 - t0))

  [ "$SEEN_LIBCUDA" -eq 1 ] && [ "$SEEN_LIBCUDART" -eq 1 ] && [ "$SEEN_LIBCUBLAS" -eq 1 ] && [ "$SEEN_LIBCUBLASLT" -eq 1 ] \
    || fail "1D missing one or more required CUDA shared-library emitters in --build-app list"
  [ "$SEEN_OMMP_MORPH" -eq 1 ] \
    || fail "1D missing required ommp-morph in --build-app list"
  if [ "$ALLOW_PRE_M8" -eq 0 ]; then
    [ "$SEEN_BRIDGE_SHLIB" -eq 1 ] && [ "$SEEN_BRIDGE_NATIVE" -eq 1 ] && [ "$SEEN_BRIDGE_TOC" -eq 1 ] \
      || fail "1D missing one or more required bridge-{shlib,native,toc} apps in --build-app list"
  fi
  pass "1D built ALL ${APPS_BUILT}/${APP_TOTAL} embedded apps from empty dir (${APPS_VERIFIED} runtime/audit/ET_DYN/bridge/ommp-morph verified, ${BUILD_APP_MS} ms)"
else
  echo "PRE_M8_DEFER [1D] --build-app catalog deferred under explicit --allow-pre-m8"
fi

# Verify $EMPTY still contains ONLY ./omc after all of Gate 1A..1D
[ "$(ls -A "$EMPTY" | wc -l | tr -d ' ')" -eq 1 ] \
  || fail "Gate 1 leaked files inside empty isolation directory: $(ls -A "$EMPTY")"

# ===========================================================================
# GATE 2: Cross-Host Standalone Binary Verification (omc-x86_64 + omc-macos)
# ===========================================================================
echo "=== [Gate 2] Cross-Host Standalone Binary Verification ==="

if [ -x "$OMC_X86" ]; then
  verify_elf64 "$OMC_X86" "3e00" "2A omc-x86_64"
  X86_SZ="$(file_size "$OMC_X86")"
  [ "$X86_SZ" -lt 16777216 ] || fail "2A omc-x86_64 (${X86_SZ} B) exceeds 16 MiB ceiling"
  CHECK_X86_SHA=""
  if [ -n "$X86_SHA256_FILE" ]; then
    [ -f "$X86_SHA256_FILE" ] || fail "2A explicit --x86-sha256-file missing: $X86_SHA256_FILE"
    CHECK_X86_SHA="$X86_SHA256_FILE"
  elif [ -f "${OMC_X86}.sha256" ]; then
    CHECK_X86_SHA="${OMC_X86}.sha256"
  elif [ "$ALLOW_PRE_M8" -eq 0 ]; then
    fail "2A missing required ${OMC_X86}.sha256 (or --x86-sha256-file) in strict mode"
  fi
  if [ -n "$CHECK_X86_SHA" ]; then
    want_x86_sha="$(awk '{print $1; exit}' "$CHECK_X86_SHA")"
    got_x86_sha="$(sha256_file "$OMC_X86")"
    [ -n "$want_x86_sha" ] && [ "$got_x86_sha" = "$want_x86_sha" ] \
      || fail "2A omc-x86_64.sha256 mismatch (got=$got_x86_sha want=$want_x86_sha)"
  fi
  [ -n "$QEMU_X86" ] || fail "2A qemu-x86_64 required to verify standalone omc-x86_64"

  cp "$OMC_X86" "$EMPTY_X86/omc-x86_64"
  chmod 755 "$EMPTY_X86/omc-x86_64"

  (cd "$EMPTY_X86" && run_t "$QEMU_X86" ./omc-x86_64 --target x86linux --out "$WORK/x86_self_bin" < "$WORK/in/cpu_ok.om" > "$WORK/x86_c.stdout" 2>"$WORK/x86_c.err") \
    || fail "2A omc-x86_64 empty-dir .om compile failed: $(cat "$WORK/x86_c.err")"
  [ ! -s "$WORK/x86_c.stdout" ] || fail "2A omc-x86_64 --out leaked stdout"
  chmod 755 "$WORK/x86_self_bin"
  X86_SELF_OUT="$(run_t "$QEMU_X86" "$WORK/x86_self_bin")" || fail "2A omc-x86_64 compiled binary run failed"
  [ "$X86_SELF_OUT" = "OK 42" ] || fail "2A omc-x86_64 binary stdout mismatch: '$X86_SELF_OUT'"

  (cd "$EMPTY_X86" && run_t "$QEMU_X86" ./omc-x86_64 --target wasm --out "$WORK/x86_om.wasm" < "$WORK/in/wasm_om.om" > "$WORK/x86_w.stdout" 2>"$WORK/x86_w.err") \
    || fail "2A omc-x86_64 empty-dir --target wasm failed: $(cat "$WORK/x86_w.err")"
  [ "$(hex_slice "$WORK/x86_om.wasm" 0 8)" = "0061736d01000000" ] || fail "2A omc-x86_64 wasm bad magic"
  cmp -s "$WORK/t_om.wasm" "$WORK/x86_om.wasm" || fail "2A omc-x86_64 wasm differs from a64 omc"

  if [ "$HAS_M7_DISASM" -eq 1 ]; then
    (cd "$EMPTY_X86" && run_t "$QEMU_X86" ./omc-x86_64 --disasm sm121 < "$WORK/g_sm121.sass" > "$WORK/x86_dis.txt" 2>"$WORK/x86_dis.err") \
      || fail "2A omc-x86_64 --disasm sm121 failed: $(cat "$WORK/x86_dis.err")"
    cmp -s "$WORK/g_dis.txt" "$WORK/x86_dis.txt" || fail "2A omc-x86_64 --disasm sm121 differs from a64 omc"
  fi

  if [ "$HAS_M8_TOOLS" -eq 1 ]; then
    (cd "$EMPTY_X86" && run_t "$QEMU_X86" ./omc-x86_64 --build-app list > "$WORK/x86_app_list.txt" 2>"$WORK/x86_al.err") \
      || fail "2A omc-x86_64 --build-app list failed: $(cat "$WORK/x86_al.err")"
    cmp -s "$WORK/app_list.txt" "$WORK/x86_app_list.txt" \
      || fail "2A omc-x86_64 --build-app list differs from a64 omc"
    (cd "$EMPTY_X86" && run_t "$QEMU_X86" ./omc-x86_64 --target gfx1201 --op vadd_f32 \
      --out "$WORK/x86_rdna.hsaco" </dev/null) || fail "2A x86 gfx1201 emit"
    cmp -s "$WORK/g_gfx1201.hsaco" "$WORK/x86_rdna.hsaco" || fail "2A gfx1201 HSACO differs across hosts"

    (cd "$EMPTY_X86" && run_t "$QEMU_X86" ./omc-x86_64 --build-app spark-bar0-ident --target a64linux --out "$WORK/x86_bar0" > "$WORK/x86_b0.stdout" 2>"$WORK/x86_b0.err") \
      || fail "2A omc-x86_64 --build-app spark-bar0-ident failed: $(cat "$WORK/x86_b0.err")"
    verify_elf64 "$WORK/x86_bar0" "b700" "2A x86_64 built spark-bar0-ident"
    if [ -f "$WORK/apps/spark-bar0-ident" ]; then
      cmp -s "$WORK/apps/spark-bar0-ident" "$WORK/x86_bar0" \
        || fail "2A omc-x86_64 spark-bar0-ident differs from a64 omc output"
    fi
    if [ "$HAS_UNCOL" -eq 1 ] && [ -n "$UNCOL_REF_SEMID" ]; then
      (cd "$EMPTY_X86" && run_t "$QEMU_X86" ./omc-x86_64 --mode c --sem-id < "$WORK/uncol/gcd.c" > "$WORK/x86_uncol.sem" 2>"$WORK/x86_uncol.err") \
        || fail "2A omc-x86_64 --mode c --sem-id failed: $(cat "$WORK/x86_uncol.err")"
      x86_usem="$(awk -F '=' '/^SEMANTIC_ID=[0-9a-f]{64}$/ { print $2; exit }' "$WORK/x86_uncol.sem")"
      [ "$x86_usem" = "$UNCOL_REF_SEMID" ] \
        || fail "2A omc-x86_64 UNCOL SEMANTIC_ID mismatch (got=$x86_usem want=$UNCOL_REF_SEMID)"
      pass "2A omc-x86_64 empty-dir qemu-x86_64 parity (.om, wasm, disasm, UNCOL SEMANTIC_ID, --build-app list & spark-bar0-ident) PASS"
    else
      pass "2A omc-x86_64 empty-dir qemu-x86_64 parity (.om, wasm, disasm, --build-app list & spark-bar0-ident) PASS"
    fi
  else
    pass "2A omc-x86_64 empty-dir qemu-x86_64 parity (.om + byte-exact wasm) PASS"
  fi
elif [ "$EXPLICIT_X86" -eq 1 ] || [ "$ALLOW_PRE_M8" -eq 0 ]; then
  fail "2A missing executable omc-x86_64: $OMC_X86"
else
  echo "PRE_M8_DEFER [2A] omc-x86_64 absent under --allow-pre-m8"
fi

if [ -f "$OMC_MACOS" ]; then
  MAC_SZ="$(file_size "$OMC_MACOS")"
  [ "$MAC_SZ" -lt 16777216 ] || fail "2B omc-macos (${MAC_SZ} B) exceeds 16 MiB ceiling"
  verify_macho_arm64_codesig "$OMC_MACOS" "2B omc-macos"
  CHECK_MAC_SHA=""
  if [ -n "$MACOS_SHA256_FILE" ]; then
    [ -f "$MACOS_SHA256_FILE" ] || fail "2B explicit --macos-sha256-file missing: $MACOS_SHA256_FILE"
    CHECK_MAC_SHA="$MACOS_SHA256_FILE"
  elif [ -f "${OMC_MACOS}.sha256" ]; then
    CHECK_MAC_SHA="${OMC_MACOS}.sha256"
  elif [ "$ALLOW_PRE_M8" -eq 0 ]; then
    fail "2B missing required ${OMC_MACOS}.sha256 (or --macos-sha256-file) in strict mode"
  fi
  if [ -n "$CHECK_MAC_SHA" ]; then
    want_mac_sha="$(awk '{print $1; exit}' "$CHECK_MAC_SHA")"
    got_mac_sha="$(sha256_file "$OMC_MACOS")"
    [ -n "$want_mac_sha" ] && [ "$got_mac_sha" = "$want_mac_sha" ] \
      || fail "2B omc-macos.sha256 mismatch (got=$got_mac_sha want=$want_mac_sha)"
    pass "2B omc-macos Mach-O arm64 + LC_CODE_SIGNATURE + sha256 PASS (${MAC_SZ} B)"
  else
    pass "2B omc-macos Mach-O arm64 + LC_CODE_SIGNATURE PASS (${MAC_SZ} B)"
  fi
elif [ "$EXPLICIT_MACOS" -eq 1 ] || [ "$ALLOW_PRE_M8" -eq 0 ]; then
  fail "2B missing omc-macos: $OMC_MACOS"
else
  echo "PRE_M8_DEFER [2B] omc-macos absent under --allow-pre-m8"
fi

# ===========================================================================
# GATE 3: Negative Controls & Hostile-Input Refusal Suite (>= 12 controls)
# ===========================================================================
echo "=== [Gate 3] Negative Controls & Hostile-Input Refusal Suite ==="

expect_refuse() {
  local label="$1" want_rc="$2" stdin_file="$3" out_probe="$4"
  shift 4
  rm -f "$out_probe" "$WORK/neg/out" "$WORK/neg/err"
  local rc=0
  (cd "$EMPTY" && run_t "$@" < "$stdin_file" > "$WORK/neg/out" 2>"$WORK/neg/err") || rc=$?
  if [ "$rc" -ge 124 ]; then
    fail "3 ${label}: timeout or crash status rc=${rc} (expected exact refusal rc=${want_rc})"
  fi
  if [ "$rc" -ne "$want_rc" ]; then
    fail "3 ${label}: expected exact refusal rc=${want_rc} got rc=${rc}"
  fi
  [ ! -s "$WORK/neg/out" ] || fail "3 ${label}: leaked non-empty stdout on refusal"
  [ ! -e "$out_probe" ] || fail "3 ${label}: created --out file on refusal"
  NEG_COUNT=$((NEG_COUNT + 1))
  pass "3 neg ${label} refused fail-closed (rc=${rc})"
}

# N01: Tampered OM3C01 cert rejected
expect_refuse "N01 tampered OM3C01" 61 "$WORK/t_om3_bad.om3c" "$WORK/neg/n01.out" ./omc

# N02: Truncated OM3C01 cert rejected
dd if="$WORK/t_om3.om3c" bs=1 count=32 of="$WORK/neg/trunc_om3.om3c" 2>/dev/null
expect_refuse "N02 truncated OM3C01" 61 "$WORK/neg/trunc_om3.om3c" "$WORK/neg/n02.out" ./omc

# N03: Tampered OM4C01 cert rejected
expect_refuse "N03 tampered OM4C01" 61 "$WORK/t_om4_bad.om4c" "$WORK/neg/n03.out" ./omc

# N04: Explicit bad --chips /nonexistent rejected (even with embedded chips.tsv fallback!)
printf 'chip sm121\nop mxfp4_gemv\n' > "$WORK/neg/tile_req.txt"
expect_refuse "N04a bad --chips on --mode tile" 73 "$WORK/neg/tile_req.txt" "$WORK/neg/n04a.out" \
  ./omc --mode tile --chips /nonexistent/strict-missing-chips.tsv --cert "$WORK/neg/n04a.out"
expect_refuse "N04b bad --chips on --target sm121" 73 /dev/null "$WORK/neg/n04b.out" \
  ./omc --target sm121 --chips /nonexistent/strict-missing-chips.tsv --op rope_f32 --out "$WORK/neg/n04b.out"

# N05: Unknown --target bogus rejected
expect_refuse "N05 unknown --target bogus" 2 "$WORK/in/cpu_ok.om" "$WORK/neg/n05.out" \
  ./omc --target bogus --out "$WORK/neg/n05.out"

# N06: Unknown --mode bogus rejected
expect_refuse "N06 unknown --mode bogus" 2 "$WORK/in/cpu_ok.om" "$WORK/neg/n06.out" \
  ./omc --mode bogus --out "$WORK/neg/n06.out"

# N07: Unknown driver bogus rejected
cat <<'EOF' > "$WORK/neg/bad_drv.om"
om2
driver bogus
fn main to int
  ret 0
end
EOF
if [ "$HAS_M8_TOOLS" -eq 1 ]; then
  expect_refuse "N07 unknown driver bogus" 61 "$WORK/neg/bad_drv.om" "$WORK/neg/n07.out" \
    ./omc --target a64linux --out "$WORK/neg/n07.out"
else
  expect_refuse "N07 unknown driver bogus" 16 "$WORK/neg/bad_drv.om" "$WORK/neg/n07.out" \
    ./omc --target a64linux
fi

# N08: Unknown --build-app bogus rejected
expect_refuse "N08 unknown --build-app bogus" 2 /dev/null "$WORK/neg/n08.out" \
  ./omc --build-app bogus_nonexistent_app --out "$WORK/neg/n08.out"

# N09: Corrupt cubin rejected by --inspect-cubin
if [ "$HAS_M8_TOOLS" -eq 1 ]; then
  printf 'CORRUPT_CUBIN_HEADER_PAYLOAD_0000' > "$WORK/neg/bad_cubin.bin"
  expect_refuse "N09a corrupt cubin --inspect-cubin" 2 "$WORK/neg/bad_cubin.bin" "$WORK/neg/n09a.out" \
    ./omc --inspect-cubin --out "$WORK/neg/n09a.out"
  expect_refuse "N09b host ELF non-EM_CUDA --inspect-cubin" 2 "$EMPTY/omc" "$WORK/neg/n09b.out" \
    ./omc --inspect-cubin --out "$WORK/neg/n09b.out"
else
  echo "PRE_M8_DEFER [3] N09 --inspect-cubin deferred under explicit --allow-pre-m8"
fi

# N10: Malformed SASS input rejected by --disasm sm121
if [ "$HAS_M7_DISASM" -eq 1 ]; then
  printf 'MALFORMED_SASS!' > "$WORK/neg/bad_sass.bin"
  expect_refuse "N10a malformed SASS --disasm sm121" 2 "$WORK/neg/bad_sass.bin" "$WORK/neg/n10a.out" \
    ./omc --disasm sm121 --out "$WORK/neg/n10a.out"
  expect_refuse "N10b unknown --disasm bogus" 2 "$WORK/neg/bad_sass.bin" "$WORK/neg/n10b.out" \
    ./omc --disasm bogus --out "$WORK/neg/n10b.out"
else
  echo "PRE_M8_DEFER [3] N10 --disasm deferred under explicit --allow-pre-m8"
fi

# N11: Invalid OM-2 syntax rejected
printf 'om2\nfn broken(\n  not valid syntax @@@\n' > "$WORK/neg/bad_syntax.om"
expect_refuse "N11 invalid OM-2 syntax" 16 "$WORK/neg/bad_syntax.om" "$WORK/neg/n11.out" \
  ./omc --target a64linux

# N12: Out-of-bounds argview traps with exact exit code 103
av_rc=0
run_t "$WORK/t_omi.bin" 012 >/dev/null 2>"$WORK/neg/n12.err" || av_rc=$?
[ "$av_rc" -eq 103 ] || fail "3 N12 out-of-bounds argview expected trap rc=103 got $av_rc"
NEG_COUNT=$((NEG_COUNT + 1))
pass "3 neg N12 out-of-bounds argview trapped exactly (rc=103)"

# N13: OM-1 17-live-local register limit refused with exact exit code 12
cat <<'EOF' > "$WORK/neg/om1_e12.om"
fn main to int
  v1 = ulong 1
  v2 = ulong 2
  v3 = ulong 3
  v4 = ulong 4
  v5 = ulong 5
  v6 = ulong 6
  v7 = ulong 7
  v8 = ulong 8
  v9 = ulong 9
  v10 = ulong 10
  v11 = ulong 11
  v12 = ulong 12
  v13 = ulong 13
  v14 = ulong 14
  v15 = ulong 15
  v16 = ulong 16
  v17 = ulong 17
  s = add add add add add add add add add add add add add add add add v1 v2 v3 v4 v5 v6 v7 v8 v9 v10 v11 v12 v13 v14 v15 v16 v17
  ret int s
end
EOF
e12_rc=0
(cd "$EMPTY" && run_t ./omc --target a64linux < "$WORK/neg/om1_e12.om" > "$WORK/neg/n13.stdout" 2>"$WORK/neg/n13.err") || e12_rc=$?
[ "$e12_rc" -eq 12 ] && [ ! -s "$WORK/neg/n13.stdout" ] \
  || fail "3 N13 OM-1 17-local refusal expected rc=12 got $e12_rc"
NEG_COUNT=$((NEG_COUNT + 1))
pass "3 neg N13 OM-1 register limit refused fail-closed (rc=12)"

# N14: Negative-definition copy scan (0 forbidden phrases & 0 em/en dashes in CLI + release docs)
(cd "$EMPTY" && run_t ./omc --help > "$WORK/neg/omc_help.txt" 2>&1) \
  || fail "3 N14 omc --help failed"
COPY_SCAN_FILES=("$WORK/neg/omc_help.txt")
[ -f "$WORK/app_list.txt" ] && COPY_SCAN_FILES+=("$WORK/app_list.txt")
CUR_REL_NOTES=""
if [ -f "$REPO_ROOT/si/release/CURRENT.tsv" ]; then
  CUR_REL_NOTES="$(awk -F'\t' '$1=="release_notes"{print $2; exit}' "$REPO_ROOT/si/release/CURRENT.tsv")"
fi
for relf in \
  README.md \
  docs/COMPATIBILITY.md \
  docs/PROMPT-KIT.md \
  si/harness/prompts/OMEGA-SYSTEM-PROMPT.md \
  docs/SPARK-GPU-DRIVER.md \
  docs/releases/v2.0.0.md \
  docs/releases/v2.0.1.md \
  gpu/spark/LEGAL.md \
  gpu/spark/OMEGA_COMPILER_SYNC.md \
  gpu/spark/vfio/README.md
do
  [ -f "$REPO_ROOT/$relf" ] && COPY_SCAN_FILES+=("$REPO_ROOT/$relf")
done
if [ -n "$CUR_REL_NOTES" ] && [ "$CUR_REL_NOTES" != "docs/releases/v2.0.0.md" ] && [ "$CUR_REL_NOTES" != "docs/releases/v2.0.1.md" ] && [ -f "$REPO_ROOT/$CUR_REL_NOTES" ]; then
  COPY_SCAN_FILES+=("$REPO_ROOT/$CUR_REL_NOTES")
fi
if [ -n "$MIT_DIR" ] && [ -f "$MIT_DIR/README.md" ]; then
  COPY_SCAN_FILES+=("$MIT_DIR/README.md")
fi

for cf in "${COPY_SCAN_FILES[@]}"; do
  scan_grep_zero "3 N14 negative-definition copy violation in $cf" E i "$NEG_PAT" "$cf"
  scan_grep_zero "3 N14 banned legacy phrase in $cf" E i "$BANNED_DOC_PAT" "$cf"
  dash_out=""
  dash_rc=0
  dash_out="$(
    set +e
    LC_ALL=C grep -q -E -e $'\xe2\x80\x94|\xe2\x80\x93' "$cf" 2>&1 | LC_ALL=C tr '\000' '?' 2>&1
    ps=("${PIPESTATUS[@]}")
    printf 'X'
    if [ "${ps[1]:-1}" -ne 0 ]; then exit 125; fi
    exit "${ps[0]:-125}"
  )" || dash_rc=$?
  if [ "$dash_rc" -eq 0 ]; then
    fail "3 N14 forbidden em-dash or en-dash in $cf"
  elif [ "$dash_rc" -eq 1 ]; then
    if [ "$dash_out" != "X" ]; then
      dash_out="${dash_out%X}"
      dash_bytes="${#dash_out}"
      dash_line="$(printf '%s' "$dash_out" | tr '\r\n' '  ')"
      fail "3 N14 unexpected dash scanner output on rc=1 on $cf (bytes=${dash_bytes}: ${dash_line})"
    fi
  else
    dash_out="${dash_out%X}"
    fail "3 N14 dash scanner error rc=${dash_rc} on $cf: $dash_out"
  fi
done
NEG_COUNT=$((NEG_COUNT + 1))
pass "3 neg N14 positive-copy & zero-dash scan clean across ${#COPY_SCAN_FILES[@]} CLI/release surfaces"

# N15: Extra M8 negative controls (bad cubin --fn, bad sm103 --op)
if [ "$HAS_M7_CUBIN" -eq 1 ]; then
  expect_refuse "N15a bad --cubin --fn 123bad" 2 /dev/null "$WORK/neg/n15a.out" \
    ./omc --target sm121 "${CHIPS_ARG[@]}" --op rope_f32 --cubin --fn 123bad --out "$WORK/neg/n15a.out"
fi
if [ "$HAS_M8_TOOLS" -eq 1 ]; then
  expect_refuse "N15b unknown --target sm103 --op bogus" 2 /dev/null "$WORK/neg/n15b.out" \
    ./omc --target sm103 --op bogus_sm103_op --out "$WORK/neg/n15b.out"
fi

# N16..N18: Wave 3 UNCOL fail-closed negative controls (Lean sorry/axiom/native_decide, bad --lang-spec, C *p, CUDA asm)
if [ "$HAS_UNCOL" -eq 1 ]; then
  expect_refuse "N16a Lean sorry" 61 <(printf 'theorem bad : 1 = 2 := by sorry\n') "$WORK/neg/n16a.out" \
    ./omc --mode lean --emit-evp --out "$WORK/neg/n16a.out"

  expect_refuse "N16b Lean axiom" 61 <(printf 'axiom bad : 1 = 2\n') "$WORK/neg/n16b.out" \
    ./omc --mode lean --emit-evp --out "$WORK/neg/n16b.out"

  expect_refuse "N16c Lean native_decide" 61 <(printf 'theorem bad : 2 + 2 = 4 := by native_decide\n') "$WORK/neg/n16c.out" \
    ./omc --mode lean --emit-evp --out "$WORK/neg/n16c.out"

  expect_refuse "N17a missing --lang-spec" 61 "$WORK/uncol/gcd.lua" "$WORK/neg/n17a.out" \
    ./omc --lang-spec /nonexistent/strict_missing_lang.tsv --out "$WORK/neg/n17a.out"

  printf 'bad\theader\n' > "$WORK/neg/bad_lang.tsv"
  expect_refuse "N17b malformed --lang-spec" 61 "$WORK/uncol/gcd.lua" "$WORK/neg/n17b.out" \
    ./omc --lang-spec "$WORK/neg/bad_lang.tsv" --out "$WORK/neg/n17b.out"

  expect_refuse "N17c --print-langs --lang-spec conflict" 2 /dev/null "$WORK/neg/n17c.out" \
    ./omc --print-langs --lang-spec "$WORK/uncol/lua.lang.tsv" --out "$WORK/neg/n17c.out"

  printf 'uint64_t f(uint64_t *p) { return *p; }\n' > "$WORK/neg/c_ptr.c"
  expect_refuse "N18a C unsupported pointer deref" 61 "$WORK/neg/c_ptr.c" "$WORK/neg/n18a.out" \
    ./omc --mode c --out "$WORK/neg/n18a.out"

  printf '__global__ void k(float *a) { asm("nop;"); }\n' > "$WORK/neg/cuda_asm.cu"
  expect_refuse "N18b CUDA unsupported inline asm" 61 "$WORK/neg/cuda_asm.cu" "$WORK/neg/n18b.out" \
    ./omc --mode cuda --target sm121 --out "$WORK/neg/n18b.out"

  expect_refuse "N18c CUDA unsupported target sm90" 61 "$WORK/uncol/vecadd.cu" "$WORK/neg/n18c.out" \
    ./omc --mode cuda --target sm90 --out "$WORK/neg/n18c.out"

  printf '__global__ void vecdiv(const float *a, const float *b, float *c, int n) { int idx = blockIdx.x * blockDim.x + threadIdx.x; if (idx < n) { c[idx] = a[idx] / b[idx]; } }\n' > "$WORK/neg/cuda_div.cu"
  expect_refuse "N18d CUDA unsupported SM121 op div" 61 "$WORK/neg/cuda_div.cu" "$WORK/neg/n18d.out" \
    ./omc --mode cuda --target sm121 --cubin --out "$WORK/neg/n18d.out"

  expect_refuse "N18e ambiguous --emit-ir --sem-id" 2 "$WORK/uncol/gcd.c" "$WORK/neg/n18e.out" \
    ./omc --mode c --emit-ir --sem-id --out "$WORK/neg/n18e.out"
fi

[ "$NEG_COUNT" -ge 12 ] || fail "3 negative-control count $NEG_COUNT < required 12"
pass "3 negative-control suite complete (${NEG_COUNT} refusals verified >= 12)"

# ===========================================================================
# GATE 4: MIT Standalone Leak & Purity Audit
# ===========================================================================
echo "=== [Gate 4] MIT Standalone Leak & Purity Audit ==="

# 4A: MIT standalone sync output audit (when --mit-dir is provided)
if [ -n "$MIT_DIR" ]; then
  [ -d "$MIT_DIR" ] || fail "4A --mit-dir does not exist: $MIT_DIR"
  [ -f "$MIT_DIR/LICENSE" ] || fail "4A --mit-dir missing LICENSE file"
  grep -F -q 'MIT License' "$MIT_DIR/LICENSE" || fail "4A --mit-dir LICENSE is not MIT"
  scan_grep_zero "4A ${LIC_REF} leaked into MIT dir" F s "$LIC_REF" "$MIT_DIR"
  scan_grep_zero "4A ${LIC_TAG} reference leaked into MIT dir" F s "$LIC_TAG" "$MIT_DIR"
  scan_grep_zero "4A hardcoded personal path leaked into MIT dir" E s "$PERSONAL_PAT" "$MIT_DIR"
  find_zero_matches "4A plaintext .env file found in MIT dir" "$WORK/mit_env.txt" \
    "$MIT_DIR" -path '*/.git' -prune -o -type f -name '.env' -print
  pass "4A MIT standalone directory clean (MIT LICENSE, 0 monorepo license tags, 0 personal paths, 0 .env)"
else
  echo "INFO [4A] --mit-dir not passed; running repo-level leak, personal-path, secret & inspector audits"
fi

# 4B: Personal path audit in gpu/spark/, seed/uncol/, and embedded omc-uni.units source: files
PERSONAL_TARGETS=()
if [ -d "$REPO_ROOT/gpu/spark" ]; then
  PERSONAL_TARGETS+=("$REPO_ROOT/gpu/spark")
elif [ "$ALLOW_PRE_M8" -eq 0 ] && [ -z "$MIT_DIR" ]; then
  fail "4B missing required gpu/spark/ tree in strict Omega 2.0 mode"
fi
if [ -d "$REPO_ROOT/seed/uncol" ]; then
  PERSONAL_TARGETS+=("$REPO_ROOT/seed/uncol")
fi
if [ -f "$REPO_ROOT/seed/omc/uni/omc-uni.units" ]; then
  while IFS= read -r upath; do
    [ -n "$upath" ] && [ -f "$REPO_ROOT/$upath" ] && PERSONAL_TARGETS+=("$REPO_ROOT/$upath")
  done < <(awk '$1 ~ /^(source|zsource|zasset):/ { print $2 }' "$REPO_ROOT/seed/omc/uni/omc-uni.units")
fi
if [ "${#PERSONAL_TARGETS[@]}" -gt 0 ]; then
  scan_grep_zero "4B hardcoded personal path found" E s "$PERSONAL_PAT" "${PERSONAL_TARGETS[@]}"
fi
pass "4B hardcoded personal-path audit clean (${#PERSONAL_TARGETS[@]} roots/embedded units scanned)"

# 4C: Plaintext secrets audit (.env files and private key / token markers)
SECRET_SCAN_DIRS=()
[ -d "$REPO_ROOT/gpu/spark" ] && SECRET_SCAN_DIRS+=("$REPO_ROOT/gpu/spark")
[ -d "$REPO_ROOT/seed/uncol" ] && SECRET_SCAN_DIRS+=("$REPO_ROOT/seed/uncol")
[ -d "$REPO_ROOT/examples/spark" ] && SECRET_SCAN_DIRS+=("$REPO_ROOT/examples/spark")
[ -d "$REPO_ROOT/examples/uncol" ] && SECRET_SCAN_DIRS+=("$REPO_ROOT/examples/uncol")
[ -n "$MIT_DIR" ] && [ -d "$MIT_DIR" ] && SECRET_SCAN_DIRS+=("$MIT_DIR")
if [ -d "$REPO_ROOT" ]; then
  find_zero_matches "4C plaintext .env or SSH private key file found in repo root" "$WORK/repo_secret_files.txt" \
    "$REPO_ROOT" \( -path '*/.git' -o -path '*/build' \) -prune -o -type f \( -name '.env' -o -name '.env.local' -o -name 'id_ed25519' -o -name 'id_rsa' \) -print
fi
if [ "${#SECRET_SCAN_DIRS[@]}" -gt 0 ]; then
  scan_grep_zero "4C plaintext secret token/key found" E s "$SECRET_PAT" "${SECRET_SCAN_DIRS[@]}"
fi
pass "4C plaintext secrets audit clean"

# 4D: omega-inspector scan --strict on all gpu/spark/**/*.om and seed/uncol/**/*.om units
INSP_SCAN_ROOTS=()
if [ -d "$REPO_ROOT/gpu/spark" ]; then
  INSP_SCAN_ROOTS+=("$REPO_ROOT/gpu/spark")
elif [ "$ALLOW_PRE_M8" -eq 0 ] && [ -z "$MIT_DIR" ]; then
  fail "4D missing required gpu/spark/ inspector scan root in strict mode"
fi
if [ -d "$REPO_ROOT/seed/uncol" ]; then
  INSP_SCAN_ROOTS+=("$REPO_ROOT/seed/uncol")
elif [ "$ALLOW_PRE_M8" -eq 0 ] && [ -z "$MIT_DIR" ]; then
  fail "4D missing required seed/uncol/ inspector scan root in strict mode"
fi
if [ "${#INSP_SCAN_ROOTS[@]}" -gt 0 ]; then
  : > "$WORK/spark_om_list.txt"
  for iroot in "${INSP_SCAN_ROOTS[@]}"; do
    frc=0
    find "$iroot" -type f -name '*.om' > "$WORK/spark_om_root.txt" 2>"$WORK/spark_om_root.err" || frc=$?
    [ "$frc" -eq 0 ] \
      || fail "4D find traversal error under ${iroot} rc=${frc} ($(head -n 2 "$WORK/spark_om_root.err"))"
    [ -s "$WORK/spark_om_root.txt" ] \
      || fail "4D zero .om files enumerated under required inspector scan root: ${iroot}"
    cat "$WORK/spark_om_root.txt" >> "$WORK/spark_om_list.txt"
  done
  src=0
  LC_ALL=C sort "$WORK/spark_om_list.txt" > "$WORK/spark_om_sorted.txt" 2>"$WORK/spark_om_sort.err" || src=$?
  [ "$src" -eq 0 ] \
    || fail "4D sort error rc=${src} ($(head -n 2 "$WORK/spark_om_sort.err"))"
  raw_om_cnt="$(wc -l < "$WORK/spark_om_list.txt" | tr -d ' ')"
  sorted_om_cnt="$(wc -l < "$WORK/spark_om_sorted.txt" | tr -d ' ')"
  [ "$raw_om_cnt" -gt 0 ] && [ "$raw_om_cnt" -eq "$sorted_om_cnt" ] \
    || fail "4D inspector enumeration count mismatch (raw=${raw_om_cnt} sorted=${sorted_om_cnt})"
  mapfile -t SPARK_OM_FILES < "$WORK/spark_om_sorted.txt"
  [ "${#SPARK_OM_FILES[@]}" -eq "$sorted_om_cnt" ] \
    || fail "4D mapfile count mismatch (loaded=${#SPARK_OM_FILES[@]} expected=${sorted_om_cnt})"
  [ -n "$INSPECTOR_BIN" ] && [ -x "$INSPECTOR_BIN" ] \
    || fail "4D omega-inspector binary required to audit ${#SPARK_OM_FILES[@]} .om files"
  insp_ok=0
  for omf in "${SPARK_OM_FILES[@]}"; do
    insp_out="$(run_t "$INSPECTOR_BIN" scan --strict "$omf" 2>&1)" \
      || fail "4D omega-inspector --strict failed on $omf: $insp_out"
    printf '%s\n' "$insp_out" | grep -F -q '"verdict":"CLEAN"' \
      || fail "4D omega-inspector non-CLEAN verdict on $omf: $insp_out"
    insp_ok=$((insp_ok + 1))
  done
  [ "$insp_ok" -eq "$sorted_om_cnt" ] \
    || fail "4D incomplete inspector scan (${insp_ok}/${sorted_om_cnt})"
  pass "4D omega-inspector scan --strict CLEAN on ${insp_ok}/${#SPARK_OM_FILES[@]} gpu/spark + seed/uncol units"
else
  echo "PRE_M8_DEFER [4D] gpu/spark/ absent under explicit --allow-pre-m8"
fi

# ===========================================================================
# GATE 5: Performance, Size Budget & Cold-Seed Enforcement
# ===========================================================================
echo "=== [Gate 5] Performance, Size Budget & Cold-Seed Enforcement ==="

# 5A: Binary size ceiling (< 16 MiB)
[ "$OMC_SIZE_BYTES" -gt 0 ] && [ "$OMC_SIZE_BYTES" -lt 16777216 ] \
  || fail "5A omc binary size ${OMC_SIZE_BYTES} B violates (0, 16777216) budget"
pass "5A omc size budget PASS (${OMC_SIZE_BYTES} B < 16,777,216 B)"

# 5B: SHA-256 manifest verification (required in strict mode)
CHECK_SHA_FILE=""
if [ -n "$SHA256_FILE" ]; then
  [ -f "$SHA256_FILE" ] || fail "5B explicit --sha256-file missing: $SHA256_FILE"
  CHECK_SHA_FILE="$SHA256_FILE"
elif [ -f "${OMC}.sha256" ]; then
  CHECK_SHA_FILE="${OMC}.sha256"
elif [ "$ALLOW_PRE_M8" -eq 0 ]; then
  fail "5B missing required ${OMC}.sha256 (or --sha256-file) in strict mode"
fi
if [ -n "$CHECK_SHA_FILE" ]; then
  want_omc_sha="$(awk '{print $1; exit}' "$CHECK_SHA_FILE")"
  [ -n "$want_omc_sha" ] && [ "$OMC_SHA256" = "$want_omc_sha" ] \
    || fail "5B omc sha256 mismatch vs ${CHECK_SHA_FILE} (got=${OMC_SHA256} want=${want_omc_sha})"
  pass "5B omc sha256 verified against $(basename "$CHECK_SHA_FILE") (${OMC_SHA256})"
else
  pass "5B omc sha256 computed (${OMC_SHA256})"
fi

# 5C: Optional 408-byte cold-seed bootstrap (--full-seed) in non-destructive isolated tree
if [ "$FULL_SEED" -eq 1 ]; then
  [ -f "$REPO_ROOT/seed/omega-from-seed.sh" ] || fail "5C --full-seed missing seed/omega-from-seed.sh"
  ISO_SEED="$WORK/seed_iso"
  mkdir -p "$ISO_SEED/seed/out" "$ISO_SEED/seed/omc" "$ISO_SEED/build"
  for item in "$REPO_ROOT"/*; do
    bn="$(basename "$item")"
    case "$bn" in
      seed|build) ;;
      *) ln -s "$item" "$ISO_SEED/$bn" ;;
    esac
  done
  for item in "$REPO_ROOT/seed"/*; do
    bn="$(basename "$item")"
    case "$bn" in
      out|omc) ;;
      *) ln -s "$item" "$ISO_SEED/seed/$bn" ;;
    esac
  done
  for item in "$REPO_ROOT/seed/omc"/*; do
    bn="$(basename "$item")"
    if [ "$bn" = "size-history.tsv" ]; then
      cp "$item" "$ISO_SEED/seed/omc/size-history.tsv"
    else
      ln -s "$item" "$ISO_SEED/seed/omc/$bn"
    fi
  done
  t0="$(now_ms)"
  timeout --kill-after=10s 240s sh "$ISO_SEED/seed/omega-from-seed.sh" > "$WORK/cold_seed.log" 2>&1 \
    || { tail -n 30 "$WORK/cold_seed.log" >&2; fail "5C 408B cold-seed bootstrap failed"; }
  t1="$(now_ms)"
  COLD_SEED_MS=$((t1 - t0))
  cmp -s "$ISO_SEED/seed/out/omc" "$OMC" \
    || fail "5C cold-seed omc differs from candidate $OMC (cold=$(sha256_file "$ISO_SEED/seed/out/omc") cand=${OMC_SHA256})"
  pass "5C 408B cold-seed bootstrap bit-exact fixpoint PASS (${COLD_SEED_MS} ms)"
fi

# 5D: AIEN Crucible 64 MiB: exact answer, and at most 5% more processor time than the previous release's compiler
if [ "$SKIP_CRUCIBLE" -eq 0 ]; then
  [ -f "$REPO_ROOT/bench/aien_crucible/run.sh" ] \
    || fail "5D missing bench/aien_crucible/run.sh (pass --skip-crucible only in standalone MIT trees)"
  run_t env OMC_BIN="$OMC" OMEGA_LABEL="Omega (strict-cand)" \
    sh "$REPO_ROOT/bench/aien_crucible/run.sh" --size 262144 --rounds 5 --only omega \
    > "$WORK/cruc_cand.txt" 2>"$WORK/cruc_cand.err" \
    || fail "5D Crucible 64 MiB candidate run failed: $(cat "$WORK/cruc_cand.err")"
  CRUCIBLE_MS="$(awk '/^EXACT[[:space:]]+Omega/{s=$0; sub(/^.*\(min[[:space:]]*/,"",s); sub(/,.*$/,"",s); print s; exit}' "$WORK/cruc_cand.txt")"
  [ -n "$CRUCIBLE_MS" ] || fail "5D Crucible candidate missing EXACT min wall time: $(cat "$WORK/cruc_cand.txt")"

  # The base is the compiler of the previous release, taken from git. A time recorded on another day measures the machine:
  # it refused 2.1.7 (2026-12-31), whose Crucible program is the same as 2.1.6.2's, byte for byte.
  if [ -z "$BASE_OMC" ]; then
    CRUC_CAND="$(git -C "$REPO_ROOT" hash-object "$OMC" 2>/dev/null || true)"
    for c in $(git -C "$REPO_ROOT" log --format=%H -20 -- seed/out/omc 2>/dev/null); do
      o="$(git -C "$REPO_ROOT" rev-parse -q --verify "$c:seed/out/omc" 2>/dev/null || true)"
      if [ -n "$o" ] && [ "$o" != "$CRUC_CAND" ] && git -C "$REPO_ROOT" cat-file blob "$o" > "$WORK/base_omc" 2>/dev/null; then
        BASE_OMC="$WORK/base_omc"; chmod 755 "$BASE_OMC"; break
      fi
    done
  fi
  [ -n "$BASE_OMC" ] && [ -x "$BASE_OMC" ] || fail "5D no previous compiler in git history to compare with (pass --base-omc)"
  bash "$REPO_ROOT/seed/omc/test-crucible-speed.sh" "$OMC" > "$WORK/cruc_self.txt" 2>&1 \
    || fail "5D the speed check fails its own test: $(cat "$WORK/cruc_self.txt")"
  CRUC_RC=0
  CRUC_SAYS="$(bash "$REPO_ROOT/seed/omc/crucible-speed.sh" "$OMC" "$BASE_OMC")" || CRUC_RC=$?
  CRUCIBLE_BASE_MS="$(printf '%s\n' "$CRUC_SAYS" | sed -n 's/.*base \([0-9]*\) ms.*/\1/p')"
  [ -n "$CRUCIBLE_BASE_MS" ] || CRUCIBLE_BASE_MS=SAME
  case "$CRUC_RC" in
    0) pass "5D AIEN Crucible 64 MiB PASS ($CRUC_SAYS, <= 5% budget; wall ${CRUCIBLE_MS} ms)" ;;
    1) fail "5D Crucible 64 MiB regression > 5%: $CRUC_SAYS" ;;
    *) fail "5D Crucible 64 MiB could not be compared: $CRUC_SAYS" ;;
  esac
else
  echo "INFO [5D] Crucible 64 MiB skipped via explicit --skip-crucible"
fi

# ===========================================================================
# GATE 6: Optional Live 48-SM Blackwell GB10 Hardware Gate (--gb10 ONLY)
# ===========================================================================
if [ "$RUN_GB10" -eq 1 ]; then
  echo "=== [Gate 6] Live 48-SM Blackwell GB10 Hardware Gate ==="

  GPU_PROBE="$(nvidia-smi --query-gpu=name,driver_version --format=csv,noheader 2>"$WORK/nvsmi.err")" \
    || fail "6A nvidia-smi unavailable for live GB10 run: $(cat "$WORK/nvsmi.err")"
  printf '%s\n' "$GPU_PROBE" | grep -Fq 'GB10' \
    || fail "6A expected NVIDIA GB10 from nvidia-smi, got: $GPU_PROBE"
  verify_gb10_vram_headroom /proc/meminfo
  pass "6A GB10 open concurrent VRAM-only access verified (mem_avail_mib=${MEM_AVAIL_MIB}, correctness only)"

  DMESG_BEFORE="$(sudo -n dmesg 2>"$WORK/dmesg0.err")" \
    || fail "6B sudo -n dmesg failed for fail-closed XID baseline: $(cat "$WORK/dmesg0.err")"
  TS0_LINE="$(printf '%s\n' "$DMESG_BEFORE" | dmesg_baseline_state)" \
    || fail "6B dmesg baseline contains zero timestamped lines"
  TS0_SEC="$(printf '%s' "$TS0_LINE" | awk '{print $1}')"
  TS0_USEC="$(printf '%s' "$TS0_LINE" | awk '{print $2}')"
  TS0_UPAD="$(printf '%s' "$TS0_LINE" | awk '{print $3}')"
  TS0_XIDS="$(printf '%s' "$TS0_LINE" | awk '{print $4}')"
  pass "6B dmesg monotonic XID baseline captured (ts=${TS0_SEC}.${TS0_UPAD} xids_at_ts=${TS0_XIDS})"

  for ex_spec in \
    "01_vecadd_spark.om:SPARK_EX01_RUN PASS:MICROKERNEL_SASS_PASS" \
    "02_tile_mxfp4_spark.om:SPARK_EX02_RUN PASS:FULL_WORKLOAD_GPU_PASS" \
    "03_bf16_hmma_spark.om:SPARK_EX03_RUN PASS:FULL_WORKLOAD_GPU_PASS"
  do
    ex_file="${ex_spec%%:*}"
    ex_rest="${ex_spec#*:}"
    ex_pat="${ex_rest%%:*}"
    ex_scope="${ex_rest#*:}"
    ex_src="$REPO_ROOT/examples/spark/$ex_file"
    [ -f "$ex_src" ] || fail "6C missing live GB10 example: $ex_src"
    ex_bin="$WORK/gb10_${ex_file%.om}"
    (cd "$EMPTY" && run_t ./omc --target a64linux --out "$ex_bin" < "$ex_src" 2>"$WORK/gb10_c.err") \
      || fail "6C compile $ex_file failed: $(cat "$WORK/gb10_c.err")"
    chmod 755 "$ex_bin"
    ex_out="$(run_t "$ex_bin" --run 2>&1)" \
      || fail "6C live GB10 run $ex_file failed: $ex_out"
    printf '%s\n' "$ex_out" | grep -F -q "$ex_pat" \
      || fail "6C live GB10 $ex_file missing '$ex_pat': $ex_out"
    pass "6C ${ex_file} --run ${ex_scope} PASS"
  done

  [ -x "$WORK/apps/diffusion-parity" ] \
    || fail "6D missing empty-dir built diffusion-parity binary for live GB10 parity"
  dp_out="$(run_t "$WORK/apps/diffusion-parity" --parity 2>&1)" \
    || fail "6D live GB10 diffusion-parity --parity failed: $dp_out"
  printf '%s\n' "$dp_out" | grep -F -q 'PASS' \
    || fail "6D live GB10 diffusion-parity missing PASS: $dp_out"
  pass "6D empty-dir diffusion-parity --parity FULL_WORKLOAD_GPU_PASS"

  DMESG_AFTER="$(sudo -n dmesg 2>"$WORK/dmesg1.err")" \
    || fail "6E sudo -n dmesg failed for post-run XID check: $(cat "$WORK/dmesg1.err")"
  xrc=0
  XID_DELTA="$(printf '%s\n' "$DMESG_AFTER" | dmesg_check_post "$TS0_SEC" "$TS0_USEC" "$TS0_XIDS")" || xrc=$?
  if [ "$xrc" -eq 2 ]; then
    fail "6E dmesg post-run contains zero timestamped lines"
  elif [ "$xrc" -eq 3 ]; then
    fail "6E dmesg monotonic clock regression (max_ts_after < ${TS0_SEC}.${TS0_UPAD})"
  elif [ "$xrc" -ne 0 ]; then
    fail "6E dmesg post-run check failed (rc=${xrc})"
  fi
  [ "$XID_DELTA" -eq 0 ] \
    || fail "6E non-zero XID_DELTA=${XID_DELTA} (new NVRM: Xid at/after ${TS0_SEC}.${TS0_UPAD})"
  GB10_STATUS="FULL_WORKLOAD_GPU_PASS_XID_DELTA_0"
  pass "6E GB10 hardware gate XID_DELTA=0 (baseline_ts=${TS0_SEC}.${TS0_UPAD} xids_at_ts=${TS0_XIDS})"
fi

echo "=== STRICT RELEASE GATE SUMMARY ==="
emit_receipt "PASS"
printf 'STRICT_RELEASE_GATE PASS pass=%d fail=%d neg=%d apps=%d gb10=%s\n' \
  "$PASS_COUNT" "$FAIL_COUNT" "$NEG_COUNT" "$APPS_BUILT" "$GB10_STATUS"
