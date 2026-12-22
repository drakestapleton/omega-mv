#!/usr/bin/env sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# train/forge/t3/gate_m22_host.sh: Phase 3 M2.2 + M2.3 host verification gate.
# Verifies:
#   1. omega-inspector scan --strict + 672B OMSC01 capsule (tamper_rc=61)
#   2. Zero static globals > 4096 B in sm90_kernels.om / h200_t3_runner.om
#   3. test_m22_host (20 SM90 kernels, reused parity, QMDV04_00, 9 negative controls)
#   4. h200_t3_runner cross-compile (target x86linux ELF64 static header check)
#   5. h200_t3_runner --dry, --selftest-parity, --dump-sass (20 .sass + manifest.tsv)
#   6. Optional nvdisasm --binary SM90 check (NOT_RUN if nvdisasm absent)
#   7. Pinned gpu/nvidia/hopper/{context,qmd,sm90_enc,h100_bringup}.om untouched
#   8. Rule 24 5/5 source-level mutants in /tmp
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)"
cd "$ROOT"

TMP="$(mktemp -d /tmp/forge-t3-m22.XXXXXX)"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT

FORGE_DEPS="gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om gpu/tile/ir.om gpu/tile/omg_strand.om"
FORGE_CORE="train/forge/core/strand_io.om train/forge/formats/toml_cfg.om train/forge/formats/bpe_train.om train/forge/core/model_dense.om train/forge/core/optim.om train/forge/core/sched.om train/forge/core/loss.om train/forge/core/loss_scale.om train/forge/core/sym_teleport.om train/forge/core/eigen_swa.om"
HOPPER_LIBS="gpu/nvidia/hopper/context.om gpu/nvidia/hopper/qmd.om gpu/nvidia/hopper/sm90_enc.om"
T3_LIBS="$FORGE_DEPS $FORGE_CORE train/forge/data/fineweb_bin.om train/forge/t3/model_t3_ref.om train/forge/t3/eigh_fast.om train/forge/t3/optim_v9.om train/forge/t3/sm90_kernels.om"
RUNNER="train/forge/t3/h200_t3_runner.om"
SUITE="train/forge/t3/test_m22_host.om"
SCAN_FILES="train/forge/t3/sm90_kernels.om train/forge/t3/h200_t3_runner.om train/forge/t3/test_m22_host.om"

INSPECTOR="${OMEGA_INSPECTOR:-/Users/drakestapleton/.local/bin/omega-inspector}"
OS="$(uname -s)"
ARCH="$(uname -m)"

if [ "$OS" = "Darwin" ]; then
  OMC_HOST="${OMC_BIN:-/Users/drakestapleton/.local/bin/omc}"
  HOST_HDR="target a64macos\nom2\n"
  # macOS lacks Linux NVRM ioctls (devcall/mapset). Build a temp host-only shim ONLY
  # in $TMP for executing the pure emitter/QMD/arena/parity tests on Darwin;
  # the target x86linux cross-builds in step 4 use the 100% unmodified context.om & qmd.om.
  sed 's/r = mapset .*/ret 0/' gpu/nvidia/hopper/qmd.om > "$TMP/qmd_host.om"
  cat > "$TMP/context_host.om" <<'EOF'
global hpstage uint 1
global hperr long 1
fn hp_set_root p view uchar * n ulong to void
end
fn hpfull to bool
  put hpstage 0 1
  put hperr 0 neg long 2
  ret false
end
fn hpchan to bool
  ret false
end
fn hpstop to bool
  ret true
end
fn hpalloc sz ulong cached bool to long
  ret neg long 1
end
fn hpalloc_vram sz ulong to long
  ret neg long 1
end
fn hpdrop m long to bool
  ret true
end
fn hpsend m long off ulong words uint to bool
  ret false
end
fn hpwait m long off ulong value uint budget ulong to bool
  ret false
end
fn h2r_h_mapaddr m long to ulong
  ret 0
end
fn h2r_h_mapwrite m long off ulong src view uchar * src_off ulong n ulong to long
  ret neg long 1
end
fn h2r_h_mapread m long off ulong dst edit uchar * dst_off ulong n ulong to long
  ret neg long 1
end
fn h2r_h_cpufence to void
end
EOF
  HOST_HOPPER_LIBS="$TMP/context_host.om $TMP/qmd_host.om gpu/nvidia/hopper/sm90_enc.om"
  sed -e 's/mapaddr /h2r_h_mapaddr /g' -e 's/mapwrite /h2r_h_mapwrite /g' -e 's/mapread /h2r_h_mapread /g' -e 's/cpufence$/h2r_h_cpufence/g' "$RUNNER" > "$TMP/runner_host.om"
  HOST_RUNNER="$TMP/runner_host.om"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  OMC_HOST="${OMC_BIN:-$ROOT/seed/out/omc}"
  HOST_HDR="om2\n"
  HOST_HOPPER_LIBS="$HOPPER_LIBS"
  HOST_RUNNER="$RUNNER"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
  OMC_HOST="${OMC_BIN:-$ROOT/seed/out/omc-x86_64}"
  HOST_HDR="target x86linux\nom2\n"
  HOST_HOPPER_LIBS="$HOPPER_LIBS"
  HOST_RUNNER="$RUNNER"
else
  echo "FAIL: unsupported host $OS/$ARCH" >&2
  exit 1
fi

verify_elf64_x86() {
  bin="$1"
  [ -s "$bin" ] || { echo "FAIL: empty ELF $bin" >&2; exit 1; }
  hdr="$(od -An -tx1 -N20 "$bin" | tr -d ' \n')"
  # 7f454c46 = ELF, 02 = 64-bit, 01 = LE, 01 = ver; off 16..19 = e_type(0200 ET_EXEC) e_machine(3e00 x86_64)
  magic="$(printf '%s' "$hdr" | cut -c1-12)"
  emach="$(printf '%s' "$hdr" | cut -c33-40)"
  [ "$magic" = "7f454c460201" ] || { echo "FAIL: bad ELF64 magic $magic in $bin" >&2; exit 1; }
  [ "$emach" = "02003e00" ] || { echo "FAIL: bad ELF64 x86_64 type/mach $emach in $bin" >&2; exit 1; }
}

echo "[gate_m22_host] 1/8: omega-inspector strict scan + 672B OMSC01 capsule"
if [ -x "$INSPECTOR" ]; then
  for f in $SCAN_FILES; do
    "$INSPECTOR" scan --strict "$f" >/dev/null
  done
  "$INSPECTOR" scan --strict "$RUNNER" --capsule-out "$TMP/m22.cap" >/dev/null
  CAP_SZ="$(wc -c < "$TMP/m22.cap" | tr -d ' ')"
  [ "$CAP_SZ" = "672" ]
  "$INSPECTOR" verify-capsule "$TMP/m22.cap" >/dev/null
  cp "$TMP/m22.cap" "$TMP/m22_bad.cap"
  dd if="$TMP/m22_bad.cap" of="$TMP/b16.bin" bs=1 skip=16 count=1 2>/dev/null
  b="$(od -An -tu1 "$TMP/b16.bin" | tr -d ' ')"
  nb=$(( b ^ 1 ))
  printf "\\$(printf '%03o' "$nb")" | dd of="$TMP/m22_bad.cap" bs=1 seek=16 count=1 conv=notrunc 2>/dev/null
  set +e
  "$INSPECTOR" verify-capsule "$TMP/m22_bad.cap" >/dev/null 2>&1
  TAMPER_RC=$?
  set -e
  [ "$TAMPER_RC" = "61" ]
  echo "  inspector=CLEAN capsule=672B tamper_rc=$TAMPER_RC"
else
  echo "  inspector=SKIPPED"
fi

echo "[gate_m22_host] 2/8: zero huge static globals check"
for f in train/forge/t3/sm90_kernels.om train/forge/t3/h200_t3_runner.om; do
  big="$(awk '$1=="global" && $4 ~ /^[0-9]+$/ && $4+0 > 4096 {print $0}' "$f")"
  if [ -n "$big" ]; then
    echo "FAIL: large static global in $f: $big" >&2
    exit 1
  fi
done
echo "  static_bss_guard=PASS (max global <= 4096 elems)"

echo "[gate_m22_host] 3/8: build & run test_m22_host ($OS/$ARCH)"
{ printf "$HOST_HDR"; cat $HOST_HOPPER_LIBS $T3_LIBS "$SUITE"; } | "$OMC_HOST" > "$TMP/test_m22_host"
chmod +x "$TMP/test_m22_host"
if [ "$OS" = "Darwin" ]; then codesign -s - -f "$TMP/test_m22_host" >/dev/null 2>&1; fi
RES="$(timeout 120 "$TMP/test_m22_host")"
echo "  $RES"
case "$RES" in *"TEST_M22 PASS checks="*) ;; *) echo "FAIL: $RES" >&2; exit 1 ;; esac

echo "[gate_m22_host] 4/8: cross-compile h200_t3_runner (target x86linux static ELF64)"
{ printf 'target x86linux\nom2\n'; cat $HOPPER_LIBS $T3_LIBS "$RUNNER"; } | "$OMC_HOST" > "$TMP/h200_t3_runner_x86"
chmod 755 "$TMP/h200_t3_runner_x86"
verify_elf64_x86 "$TMP/h200_t3_runner_x86"
X86_BYTES="$(wc -c < "$TMP/h200_t3_runner_x86" | tr -d ' ')"
echo "  h200_t3_runner_x86=PASS elf64_x86_64_static bytes=$X86_BYTES"

{ printf 'target x86linux\nom2\n'; cat $HOPPER_LIBS $T3_LIBS "$SUITE"; } | "$OMC_HOST" > "$TMP/test_m22_host_x86"
verify_elf64_x86 "$TMP/test_m22_host_x86"
echo "  test_m22_host_x86=PASS bytes=$(wc -c < "$TMP/test_m22_host_x86" | tr -d ' ')"

echo "[gate_m22_host] 5/8: run h200_t3_runner --dry, --selftest-parity, --dump-sass"
if [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
  RUN_BIN="$TMP/h200_t3_runner_x86"
elif command -v qemu-x86_64 >/dev/null 2>&1; then
  RUN_BIN="qemu-x86_64 $TMP/h200_t3_runner_x86"
else
  { printf "$HOST_HDR"; cat $HOST_HOPPER_LIBS $T3_LIBS "$HOST_RUNNER"; } | "$OMC_HOST" > "$TMP/h200_t3_runner_host"
  chmod +x "$TMP/h200_t3_runner_host"
  if [ "$OS" = "Darwin" ]; then codesign -s - -f "$TMP/h200_t3_runner_host" >/dev/null 2>&1; fi
  RUN_BIN="$TMP/h200_t3_runner_host"
fi
DRY_OUT="$(timeout 60 $RUN_BIN --dry)"
echo "  $DRY_OUT"
case "$DRY_OUT" in *"H200_T3_DRY=PASS kernels=20"*) ;; *) echo "FAIL: dry $DRY_OUT" >&2; exit 1 ;; esac

PAR_OUT="$(timeout 60 $RUN_BIN --selftest-parity)"
echo "  $PAR_OUT"
case "$PAR_OUT" in *"H200_T3_PARITY=PASS"*) ;; *) echo "FAIL: parity $PAR_OUT" >&2; exit 1 ;; esac

SDRY_OUT="$(timeout 60 $RUN_BIN --selftest-dry)"
PK_CNT="$(printf '%s\n' "$SDRY_OUT" | grep -c '^PER_KERNEL_DRY_PASS ' || true)"
[ "$PK_CNT" = "20" ] || { echo "FAIL: expected 20 PER_KERNEL_DRY_PASS lines, got $PK_CNT" >&2; exit 1; }
SDRY_TAIL="$(printf '%s\n' "$SDRY_OUT" | tail -n 1)"
echo "  $SDRY_TAIL (per_kernel_lines=$PK_CNT)"
case "$SDRY_TAIL" in *"H200_T3_SELFTEST_DRY=PASS kernels=20 disjoint=1 guards=40 neg_controls=2 v9_smoke=1"*) ;; *) echo "FAIL: sdry $SDRY_OUT" >&2; exit 1 ;; esac

mkdir -p "$TMP/sass"
DUMP_OUT="$(timeout 60 $RUN_BIN --dump-sass "$TMP/sass")"
echo "  $DUMP_OUT"
case "$DUMP_OUT" in *"H200_T3_DUMP_SASS=PASS kernels=20"*) ;; *) echo "FAIL: dump $DUMP_OUT" >&2; exit 1 ;; esac
SASS_CNT="$(find "$TMP/sass" -name '*.sass' | wc -l | tr -d ' ')"
[ "$SASS_CNT" = "20" ]
[ -s "$TMP/sass/manifest.tsv" ]

# Confirm live GPU mode fails closed honestly (exit 75 BLOCKED_HARDWARE when /dev/nvidia* absent)
if [ ! -e /dev/nvidiactl ]; then
  set +e
  NOGPU_OUT="$(timeout 30 $RUN_BIN --selftest-kernels)"
  NOGPU_RC=$?
  set -e
  [ "$NOGPU_RC" = "75" ]
  case "$NOGPU_OUT" in *"BLOCKED_HARDWARE"*) ;; *) echo "FAIL: expected BLOCKED_HARDWARE: $NOGPU_OUT" >&2; exit 1 ;; esac
  echo "  no_gpu_fail_closed=PASS rc=$NOGPU_RC"
fi

echo "[gate_m22_host] 6/8: optional nvdisasm --binary SM90 check (via h200_nvdisasm_check.sh)"
NVD_OUT="$(sh train/forge/t3/h200_nvdisasm_check.sh "$TMP/sass" --allow-missing)"
echo "  $NVD_OUT"

echo "[gate_m22_host] 7/8: verify pinned hopper files untouched"
git diff --exit-code -- \
  gpu/nvidia/hopper/context.om \
  gpu/nvidia/hopper/qmd.om \
  gpu/nvidia/hopper/sm90_enc.om \
  gpu/nvidia/hopper/h100_bringup.om
echo "  hopper_pins=UNTOUCHED"

echo "[gate_m22_host] 8/8: Rule 24 8/8 source-level mutant checks in /tmp"
run_mutant() {
  mname="$1"
  target_file="$2"
  sed_expr="$3"
  m_arg="${4:---dry}"
  m_dir="$TMP/mut_$mname"
  mkdir -p "$m_dir"
  cp "$ROOT/$target_file" "$m_dir/mut.om"
  sed "$sed_expr" "$m_dir/mut.om" > "$m_dir/mut2.om"
  if cmp -s "$m_dir/mut.om" "$m_dir/mut2.om"; then
    echo "FAIL: mutant $mname did not modify $target_file" >&2
    exit 1
  fi
  if [ "$target_file" = "train/forge/t3/sm90_kernels.om" ]; then
    { printf "$HOST_HDR"; cat $HOST_HOPPER_LIBS train/forge/data/fineweb_bin.om train/forge/t3/model_t3_ref.om "$m_dir/mut2.om" "$SUITE"; } | "$OMC_HOST" > "$m_dir/bin"
    chmod +x "$m_dir/bin"
    if [ "$OS" = "Darwin" ]; then codesign -s - -f "$m_dir/bin" >/dev/null 2>&1; fi
    set +e
    MOUT="$(timeout 60 "$m_dir/bin")"
    MRC=$?
    set -e
  else
    if [ "$OS" = "Darwin" ]; then
      sed -e 's/mapaddr /h2r_h_mapaddr /g' -e 's/mapwrite /h2r_h_mapwrite /g' -e 's/mapread /h2r_h_mapread /g' -e 's/cpufence$/h2r_h_cpufence/g' "$m_dir/mut2.om" > "$m_dir/mut3.om"
    else
      cp "$m_dir/mut2.om" "$m_dir/mut3.om"
    fi
    { printf "$HOST_HDR"; cat $HOST_HOPPER_LIBS $T3_LIBS "$m_dir/mut3.om"; } | "$OMC_HOST" > "$m_dir/bin"
    chmod +x "$m_dir/bin"
    if [ "$OS" = "Darwin" ]; then codesign -s - -f "$m_dir/bin" >/dev/null 2>&1; fi
    set +e
    MOUT="$(timeout 60 "$m_dir/bin" "$m_arg")"
    MRC=$?
    set -e
  fi
  if [ "$MRC" = "0" ]; then
    echo "FAIL: mutant $mname SURVIVED! out=$MOUT" >&2
    exit 1
  fi
  echo "  KILLED $mname rc=$MRC msg=$MOUT"
}

run_mutant "M1_MISSING_EXIT" "train/forge/t3/sm90_kernels.om" 's/sm90_exit/sm90_nop/'
run_mutant "M2_RELU2_NO_FMAX" "train/forge/t3/sm90_kernels.om" 's/t3s_fmax 18 16 17/t3s_fadd 18 16 17/'
run_mutant "M3_SOFTCAP_WRONG_MUFU" "train/forge/t3/sm90_kernels.om" 's/t3s_mufu 20 19 T3S_MUFU_RSQ/t3s_mufu 20 19 T3S_MUFU_RCP/'
run_mutant "M4_CORRUPT_QMD_GRID" "train/forge/t3/h200_t3_runner.om" 's/put va 3 1/put va 3 0/' "--dry"
run_mutant "M5_OVERLAP_ARENA" "train/forge/t3/h200_t3_runner.om" 's/put meta H2R_M_CUR add cur sz/put meta H2R_M_CUR cur/' "--dry"
run_mutant "M6_SELFTEST_OVERLAP" "train/forge/t3/h200_t3_runner.om" 's/put st_desc add rb 5 add sb H2R_ST_OUT_O/put st_desc add rb 5 add sb H2R_ST_GPRE_O/' "--selftest-dry"
run_mutant "M7_BAD_SHFL_ENC" "train/forge/t3/sm90_kernels.om" 's/t3s_emit_cw lo 0x00000000000e0000 t3s_cw 4 0 1 0x3f/t3s_emit_cw lo 0x000000000c001f00 t3s_cw 4 0 1 0x3f/'
run_mutant "M8_BAD_STS_ENC" "train/forge/t3/sm90_kernels.om" 's/t3s_emit_cw lo 0x000000000800083f t3s_cw 4 7 1 0x3f/t3s_emit_cw lo 0x0000000008000804 t3s_cw 4 7 1 0x3f/'
run_mutant "M9_LDG_DESC_UR0" "train/forge/t3/sm90_kernels.om" 's/0x0000000400007981/0x0000000000007981/'
run_mutant "M10_STG_DESC_UR0" "train/forge/t3/sm90_kernels.om" 's/0x000000000c101904/0x000000000c101900/'
run_mutant "M11_ZERO_WAIT_MASK" "train/forge/t3/sm90_kernels.om" 's/t3s_emit_cw lo 0x0000000000000000 t3s_cw 15 7 7 0x3f/t3s_emit_cw lo 0x0000000000000000 t3s_cw 1 7 7 0/'
run_mutant "M12_BAD_BLOCKDIM_CB" "train/forge/t3/sm90_kernels.om" 's/sm90_ldc32 1 0x000 0x000e220000000800/sm90_ldc32 1 0x28 0x000e220000000800/'
run_mutant "M13_STG_WB_SET" "train/forge/t3/sm90_kernels.om" 's/t3s_emit_cw lo 0x000000000c101904 t3s_cw 4 7 1 0x3f/t3s_emit_cw lo 0x000000000c101904 t3s_cw 4 0 1 0x3f/'

echo "GATE_M22_HOST PASS kernels=20 mutants_killed=13"
