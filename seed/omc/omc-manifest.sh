#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/omc-manifest.sh -- Single shared NUL-safe, fail-closed compiler
# composition & policy manifest generator for verify-compiler.sh and install-hooks.sh.
#
# Modes:
#   --mode worktree        Hash working-tree bytes + executable modes -> sha256/files/source
#   --mode index           Hash staged git-index blobs + git modes   -> sha256/files/source
#   --check-staged-trigger Inspect git diff --cached --no-renames -z (both rename sides);
#                          exit 0 if no monitored/manifest path is staged,
#                          exit 10 if triggered, exit 1 on any git/manifest error.
set -euo pipefail

MODE=""
ACTION="digest"
while [ "$#" -gt 0 ]; do
  case "$1" in
    --mode)
      [ "$#" -ge 2 ] || { echo "omc-manifest: --mode requires value (worktree|index)" >&2; exit 1; }
      MODE="$2"
      shift 2
      ;;
    --check-staged-trigger)
      ACTION="trigger"
      MODE="index"
      shift
      ;;
    *)
      echo "omc-manifest: unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

if [ "$MODE" != "worktree" ] && [ "$MODE" != "index" ]; then
  echo "omc-manifest: specify --mode worktree|index or --check-staged-trigger" >&2
  exit 1
fi

ROOT=$(git rev-parse --show-toplevel) || { echo "omc-manifest: git rev-parse failed" >&2; exit 1; }
cd "$ROOT"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/omc-manifest.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM

hash_stdin() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum | awk '{print $1}'
  else
    shasum -a 256 | awk '{print $1}'
  fi
}

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

is_hex64() {
  [[ "$1" =~ ^[0-9a-f]{64}$ ]]
}

# Fixed core compiler, shipped artifacts, consumer pins, and qualification inputs.
FIXED_PATHS=(
  "seed/omc/omc.om"
  "seed/omc/uni/omc-uni.units"
  "seed/omc/uni/omc_compose.om"
  "seed/omc/verify-compiler.sh"
  "seed/omc/install-hooks.sh"
  "seed/omc/omc-manifest.sh"
  # A required tool cannot disappear by deleting its list from the glob.
  seed/ng/{gate-ir,ng,ngas,ngbench,ngbuild,ngcheck,ngdis,ngrand,ngrun}.units
  "seed/ng/tests/ngbuild/gate.om"
  # Executed by M8 on Linux and Darwin. Pin missing and changed fixtures.
  tests/dagsim/fixtures/{valid_tie_80,m1_spark_subset,needs_arch244_trace,capacity_two_80,inverted_lone}.oev
  # Standalone inputs opened by the M2, M3 and M4 reference gates.
  "docs/evidence/intel-xe-investigation-202612/xe_swsb_rules.omev2"
  "core/physis/graph.om"
  "realizer/dsl/dsl_fuse.om"
  "seed/stablehlo/proofs/shlo_rsi_gate.evp"
  "seed/stablehlo/proofs/shlo_rsi_gate.omev2"
  "seed/rv64/fd_fma.om"
  "seed/rv64/fd_scalar.om"
  "seed/omc/gate-corpus.sh"
  "seed/omc/gate_diff.om"
  "seed/omc/gate_enc.om"
  "seed/omc/gate_speed.om"
  "seed/omc/gate_speed_linux.om"
  "seed/omc/gate_speed_macos.om"
  "seed/qualification/om2/gate.om"
  "seed/omc/contracts/contracts.cases"
  "seed/omc/gate-range.sh"
  "seed/omc/gate-simd.sh"
  "seed/omc/gate-avx2.sh"
  "seed/omc/gate-fma.sh"
  "seed/omc/tests/float/fma.om"
  "seed/omc/tests/float/mutate.om"
  "seed/omc/tests/float/lit_round.om"
  "seed/omc/tests/float/lit_round.want"
  "om/gpu/engine/build_qwen4_nvrm.sh"
  "seed/omc/gate-regalloc.sh"
  "seed/omc/gate-scrub-calls.sh"
  "seed/omc/gate-recursion.sh"
  "seed/omc/gate-params8.sh"
  "seed/omc/gate-global-view.sh"
  "seed/omc/gate-contracts-v2.sh"
  "seed/omc/gate-inline-float.sh"
  "seed/omc/gate-inline-cond.sh"
  "seed/omc/gate-flag-loop.sh"
  "seed/omc/gate-ensures-result.sh"
  "seed/omc/gate-silent-failure.sh"
  "seed/omc/gate-cross.sh"
  "seed/omc/gate_cross.om"
  "seed/omc/gate_vec.om"
  "seed/omc/gate_checks.om"
  "seed/omc/tests/cross/list"
  "seed/omc/gate-macos-lib.sh"
  "seed/omc/gate-pools.sh"
  "bench/aien_crucible/gate_crucible.sh"
  "bench/aien_crucible/run.sh"
  "bench/aien_crucible/HISTORY.tsv"
  "bench/aien_crucible/expect/4096.txt"
  "bench/aien_crucible/expect/65536.txt"
  "bench/aien_crucible/expect/262144.txt"
  "si/directives/om2.om"
  "si/directives/target-x86linux.om"
  "gpu/amd/gfx942/vadd.isa"
  "gpu/amd/gfx1201/qualify.units"
  "gpu/amd/gfx1201/queue_test.units"
  "gpu/amd/gfx942/addnorm5120.isa"
  "gpu/amd/gfx942/hsaco.om"
  "seed/build/common.om"
  "seed/build/gpucoord.om"
  "apps/om-mod/om_mod.om"
  "apps/om-mod/om_mod_lib.om"
  "seed/omega-from-seed.sh"
  "seed/omc/gate-uni-m1.sh"
  "seed/omc/gate-uni-m2.sh"
  "seed/omc/gate-uni-m3.sh"
  "seed/omc/gate-uni-m4.sh"
  "seed/omc/gate-uni-m5.sh"
  "seed/omc/gate-uni-m6.sh"
  "seed/omc/gate-uni-m7.sh"
  "seed/omc/gate-uni-m8.sh"
  "seed/omc/gate-uni-m9.sh"
  "seed/omc/gate-release-strict.sh"
  "seed/omc/crucible-speed.sh"
  "seed/omc/test-crucible-speed.sh"
  "seed/omc/test-release-strict-mutants.sh"
  "seed/challenge/run.sh"
  "seed/out/omc"
  "seed/out/omc.sha256"
  "seed/out/omc-macos"
  "seed/out/omc-macos.sha256"
  "seed/out/omc-x86_64"
  "seed/out/omc-x86_64.sha256"
  "native/prefetch/compiler.sha256"
  "native/orig4/orig4.pin"
  "seed/wasm/gate-irwasm.sh"
  "seed/spirv/gate-irspirv.sh"
  "om/units.sh"
)

is_monitored_prefix() {
  case "$1" in
    seed/omc/omc.om|\
    seed/omc/uni/*|\
    seed/omc/contracts/*|\
    seed/omc/om2/s1/*|\
    seed/omc/tests/float/*|\
    seed/omc/tests/mixed_gb10_m6.om|\
    seed/omc/tests/pools/*|\
    seed/omc/tests/recursion/*|\
    seed/build/*.om|\
    seed/uncol/*|\
    seed/out/omc*|\
    seed/omega-from-seed.sh|\
    seed/json/json.om|\
    seed/kflow/kpack.om|\
    seed/modules/rm6/gate_rm6.om|\
    seed/ng/a64/tests/macho/lib/*|\
    seed/ng/*.units|\
    seed/ng/ngas.om|\
    seed/ng/ngcheck.om|\
    seed/ng/ngcheck_core.om|\
    seed/ng/ngtxt.om|\
    seed/ng/om3/om3c.om|\
    seed/ng/om4/cap_check.om|\
    seed/ng/om4/cap_exec.om|\
    seed/ng/target/gate_chips_tsv.om|\
    seed/ng/tests/opt/arith.oir|\
    seed/ng/verify/gate_egp3.om|\
    seed/nki/*.om|\
    seed/oxir/oxcheck.om|\
    seed/spirv/*.om|\
    seed/stablehlo/*.om|\
    seed/stablehlo/gate-irstablehlo.sh|\
    seed/wasm/*.om|\
    si/directives/*.om|\
    core/sovereign-core/om/qwen-native/tokenizer/*.om|\
    core/sovereign-core/om/vendor/*.om|\
    docs/evidence/om3-m2/native_witness_theorems.omev|\
    docs/evidence/om4-m5/sample_w4_add.om4cap|\
    gpu/amd/gfx942/*.isa|\
    gpu/amd/gfx1201/*.isa|\
    gpu/amd/gfx942/hsaco.om|\
    gpu/intel/gate.sh|\
    gpu/intel/xe/*|\
    gpu/nvidia/native/arboris/compute-lock.om|\
    gpu/spirv/*|\
    gpu/tile/compiler.units|\
    gpu/tile/gate.om|\
    gpu/tile/q36_ir.om|\
    gpu/tile/q36_manifest.om|\
    gpu/tile/tilec.om|\
    om/arboris_online.om|\
    om/gpu/*.sh|\
    om/gpu/*/kernels*.list|\
    om/gpu/*.om|\
    om/runtime/slab_arena.om|\
    om/sha256/sha256-om2.om|\
    realizer/dsl/build.sh|\
    train/omega-llm/tools/wscore/wscore.om|\
    apps/om-mod/*.om|\
    examples/uncol/*|\
    seed/omc/verify-compiler.sh|\
    seed/omc/install-hooks.sh|\
    seed/omc/omc-manifest.sh|\
    seed/omc/gate-corpus.sh|\
    seed/omc/gate_diff.om|\
    seed/omc/gate_enc.om|\
    seed/omc/gate_speed.om|\
    seed/omc/gate_speed_linux.om|\
    seed/omc/gate_speed_macos.om|\
    seed/qualification/om2/gate.om|\
    seed/omc/gate-range.sh|\
    seed/omc/gate-simd.sh|\
    seed/omc/gate-avx2.sh|\
    seed/omc/gate-fma.sh|\
    seed/omc/gate-regalloc.sh|\
    seed/omc/gate-scrub-calls.sh|\
    seed/omc/gate-recursion.sh|\
    seed/omc/gate-params8.sh|\
    seed/omc/gate-global-view.sh|\
    seed/omc/gate-contracts-v2.sh|\
    seed/omc/gate-inline-float.sh|\
    seed/omc/gate-inline-cond.sh|\
    seed/omc/gate-flag-loop.sh|\
    seed/omc/gate-ensures-result.sh|\
    seed/omc/gate-silent-failure.sh|\
    seed/omc/gate-cross.sh|\
    seed/omc/gate_cross.om|\
    seed/omc/gate_vec.om|\
    seed/omc/gate_checks.om|\
    seed/omc/tests/cross/*|\
    seed/host/tests/*|\
    seed/omc/gate-macos-lib.sh|\
    seed/omc/gate-pools.sh|\
    bench/aien_crucible/gate_crucible.sh|\
    bench/aien_crucible/run.sh|\
    bench/aien_crucible/HISTORY.tsv|\
    bench/aien_crucible/expect/4096.txt|\
    bench/aien_crucible/expect/65536.txt|\
    bench/aien_crucible/expect/262144.txt|\
    bench/aien_crucible/omega/*|\
    seed/omc/gate-uni-m1.sh|\
    seed/omc/gate-uni-m2.sh|\
    seed/omc/gate-uni-m3.sh|\
    seed/omc/gate-uni-m4.sh|\
    seed/omc/gate-uni-m5.sh|\
    seed/omc/gate-uni-m6.sh|\
    seed/omc/gate-uni-m7.sh|\
    seed/omc/gate-uni-m8.sh|\
    seed/omc/gate-uni-m9.sh|\
    seed/omc/gate-release-strict.sh|\
    seed/omc/crucible-speed.sh|\
    seed/omc/test-crucible-speed.sh|\
    seed/omc/test-release-strict-mutants.sh|\
    seed/challenge/run.sh|\
    native/prefetch/compiler.sha256|\
    native/orig4/orig4.pin|\
    seed/wasm/gate-irwasm.sh|\
    seed/spirv/gate-irspirv.sh|\
    om/units.sh)
      return 0
      ;;
  esac
  return 1
}

# Enumerate complete git index NUL-safely (propagates git exit 128 or any error).
git ls-files -z --stage > "$TMP/all_stage.nul" \
  || { echo "omc-manifest: git ls-files -z --stage failed" >&2; exit 1; }

declare -A IDX_MODE=()
declare -A IDX_STAGE=()
declare -A IDX_CONFLICT=()

while IFS= read -r -d '' rec; do
  [ -n "$rec" ] || continue
  meta="${rec%%$'\t'*}"
  rpath="${rec#*$'\t'}"
  mode="${meta%% *}"
  rest="${meta#* }"
  stage="${rest#* }"
  if [ "$stage" != "0" ]; then
    IDX_CONFLICT["$rpath"]=1
  fi
  IDX_MODE["$rpath"]="$mode"
  IDX_STAGE["$rpath"]="$stage"
done < "$TMP/all_stage.nul"

# Build the exact shared candidate path list (NUL-delimited).
: > "$TMP/raw_paths.nul"
for fp in "${FIXED_PATHS[@]}"; do
  printf '%s\0' "$fp" >> "$TMP/raw_paths.nul"
done

# Bind the compiler and both host programs exercised by gate-uni-m5.
for units in seed/omc/uni/omc-uni.units gpu/amd/gfx1201/qualify.units gpu/amd/gfx1201/queue_test.units; do
  if [ "$MODE" = "worktree" ]; then
    [ -f "$units" ] && [ -r "$units" ] \
      || { echo "omc-manifest: missing worktree $units" >&2; exit 1; }
    unit_input=$units
  else
    unit_input="$TMP/units.txt"
    git show ":$units" > "$unit_input" \
      || { echo "omc-manifest: git show :$units failed" >&2; exit 1; }
  fi
  awk '!/^[[:space:]]*#/ && NF>=2 { printf "%s%c", $2, 0 }' "$unit_input" >> "$TMP/raw_paths.nul"
done

# Include every tracked/staged path matching monitored prefixes (NUL-safe, incl. non-ASCII & nested).
for rpath in "${!IDX_MODE[@]}"; do
  if is_monitored_prefix "$rpath"; then
    printf '%s\0' "$rpath" >> "$TMP/raw_paths.nul"
  fi
  # Strict release checks read the copy, examples and inspector inputs too.
  # Bind them to a compiler pass without triggering a compiler rebuild for
  # a standalone documentation edit.
  if [ "$ACTION" = digest ]; then
    case "$rpath" in
      README.md|docs/COMPATIBILITY.md|docs/PROMPT-KIT.md|docs/SPARK-GPU-DRIVER.md|\
      docs/releases/*.md|si/release/CURRENT.tsv|si/harness/prompts/OMEGA-SYSTEM-PROMPT.md|\
      gpu/spark/*|examples/spark/*)
        printf '%s\0' "$rpath" >> "$TMP/raw_paths.nul" ;;
    esac
  fi
  # Follow the same top-level NG tool lists the Linux verifier builds. Read
  # from the selected tree, never a worktree copy when checking the index.
  if [[ "$rpath" == seed/ng/*.units && "$rpath" != seed/ng/*/* ]]; then
    if [ "$MODE" = index ]; then
      git show ":$rpath" > "$TMP/ng.units"
    else
      cp "$rpath" "$TMP/ng.units"
    fi
    # ngbuild owns the pin format. Only admit repository-relative sources
    # into the stamp (64 hex digits, one space, then the entire path).
    LC_ALL=C awk '{
      path = substr($0, 66)
      if (path == "" || path ~ /^\/|(^|\/)\.\.?($|\/)/) exit 1
      printf "%s%c", path, 0
    }' "$TMP/ng.units" >> "$TMP/raw_paths.nul" \
      || { echo "omc-manifest: invalid NG source path in $rpath" >&2; exit 1; }
  fi
done

LC_ALL=C sort -z -u "$TMP/raw_paths.nul" > "$TMP/sorted_paths.nul" \
  || { echo "omc-manifest: sort -z -u failed" >&2; exit 1; }

if [ "$ACTION" = "trigger" ]; then
  declare -A MAN_SET=()
  while IFS= read -r -d '' mp; do
    [ -n "$mp" ] || continue
    MAN_SET["$mp"]=1
  done < "$TMP/sorted_paths.nul"

  # --no-renames emits BOTH source and destination paths for any staged rename.
  git diff --cached --no-renames --name-only -z > "$TMP/staged.nul" \
    || { echo "omc-manifest: git diff --cached --no-renames --name-only -z failed" >&2; exit 1; }

  HIT=0
  while IFS= read -r -d '' sp; do
    [ -n "$sp" ] || continue
    if [ -n "${MAN_SET[$sp]+x}" ] || is_monitored_prefix "$sp"; then
      HIT=1
      break
    fi
  done < "$TMP/staged.nul"

  if [ "$HIT" -eq 1 ]; then
    exit 10
  fi
  exit 0
fi

# Compute canonical mode + sha256 + raw_path NUL-delimited digest stream.
# Every required path MUST exist and be readable (zero MISSING masking).
COUNT=0
: > "$TMP/manifest.stream"
while IFS= read -r -d '' mp; do
  [ -n "$mp" ] || continue
  if [ "$MODE" = "worktree" ]; then
    if [ -L "$mp" ]; then
      fmode="120000"
      target=$(readlink "$mp") || { echo "omc-manifest: readlink failed: $mp" >&2; exit 1; }
      fsha=$(printf '%s' "$target" | hash_stdin)
    elif [ -f "$mp" ] && [ -r "$mp" ]; then
      fmode="100644"
      [ -x "$mp" ] && fmode="100755"
      fsha=$(sha256_file "$mp")
    else
      echo "omc-manifest: worktree missing or unreadable required file: $mp" >&2
      exit 1
    fi
  else
    if [ -n "${IDX_CONFLICT[$mp]+x}" ]; then
      echo "omc-manifest: index has unmerged conflict stage for required file: $mp" >&2
      exit 1
    fi
    if [ -z "${IDX_MODE[$mp]+x}" ]; then
      echo "omc-manifest: index missing required file: $mp" >&2
      exit 1
    fi
    fmode="${IDX_MODE[$mp]}"
    git cat-file -e ":$mp" 2>/dev/null \
      || { echo "omc-manifest: index blob unreadable for required file: $mp" >&2; exit 1; }
    git show ":$mp" > "$TMP/blob.tmp" \
      || { echo "omc-manifest: git show failed for required file: $mp" >&2; exit 1; }
    fsha=$(sha256_file "$TMP/blob.tmp")
  fi
  is_hex64 "$fsha" || { echo "omc-manifest: invalid sha256 for $mp" >&2; exit 1; }
  printf '%s %s %s\0' "$fmode" "$fsha" "$mp" >> "$TMP/manifest.stream"
  COUNT=$((COUNT + 1))
done < "$TMP/sorted_paths.nul"

[ "$COUNT" -gt 0 ] || { echo "omc-manifest: empty manifest" >&2; exit 1; }
MAN_SHA=$(sha256_file "$TMP/manifest.stream")
is_hex64 "$MAN_SHA" || { echo "omc-manifest: invalid manifest digest" >&2; exit 1; }

printf 'sha256=%s\nfiles=%d\nsource=%s\n' "$MAN_SHA" "$COUNT" "$MODE"
