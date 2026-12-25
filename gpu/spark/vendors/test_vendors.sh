#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/spark/vendors/test_vendors.sh: Host-only verification suite for Pure Seeded OM-2
# multi-vendor GPU units (AMD KFD gfx942, Intel Xe2/Xe3 drm/xe, Khronos SPIR-V/OpenCL,
# and Multi-Vendor Qualification). Strictly host-only: 0 GPU device opens.
#
# Usage:
#   sh gpu/spark/vendors/test_vendors.sh

set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/../../.." && pwd)
VEND="$ROOT/gpu/spark/vendors"

if [ -n "${OMC:-}" ]; then
  :
elif [ -x "$ROOT/seed/out/omc" ]; then
  OMC="$ROOT/seed/out/omc"
elif command -v omc >/dev/null 2>&1; then
  OMC=$(command -v omc)
else
  echo "FAIL: omc compiler not found (set OMC=... or build seed/out/omc)" >&2
  exit 1
fi

INSPECTOR=""
if [ -n "${INSPECTOR_BIN:-}" ] && [ -x "$INSPECTOR_BIN" ]; then
  INSPECTOR="$INSPECTOR_BIN"
elif command -v omega-inspector >/dev/null 2>&1; then
  INSPECTOR=$(command -v omega-inspector)
elif [ -x "$HOME/.local/bin/omega-inspector" ]; then
  INSPECTOR="$HOME/.local/bin/omega-inspector"
fi
if [ -z "$INSPECTOR" ]; then
  echo "FAIL: omega-inspector binary not found" >&2
  exit 1
fi

UNITS_MANIFEST="$ROOT/seed/omc/uni/omc-uni.units"
if [ ! -f "$UNITS_MANIFEST" ]; then
  echo "FAIL: missing $UNITS_MANIFEST" >&2
  exit 1
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/omega-vendors-test.XXXXXX")
trap 'rm -rf "$TMP"' EXIT

OM_FILES="
$VEND/amd/amd_kfd_rt.om
$VEND/amd/amd_kfd_launch.om
$VEND/amd/amd_serve.om
$VEND/intel/intel_xe_rt.om
$VEND/intel/intel_xe_launch.om
$VEND/intel/intel_xe3_launch.om
$VEND/portable/spirv_val_app.om
$VEND/portable/spirv_run_app.om
$VEND/portable/multi_vendor_qual.om
"

ALL_FILES="$OM_FILES
$VEND/test_vendors.sh
"

LIB_FILES="
$VEND/amd/amd_kfd_rt.om
$VEND/intel/intel_xe_rt.om
"

echo "=== [1/7] Positive copy, dash, personal-path, and source-embed hygiene ==="

# 1a. Negative-definition slogan scan (0 hits across all files in gpu/spark/vendors/).
if grep -inE 'zero[- ](cuda|c([^a-z0-9_]|$)|c\+\+|python|gcc|llvm|rust|rocm|libc|pytorch|vulkan|jvm|docker|nodejs)' $ALL_FILES; then
  echo "FAIL: forbidden negative-definition phrasing detected" >&2
  exit 1
fi
if grep -inE '[b]uildlang|[l]anguage[- ]index|[o]mega short|[s]weat|[m]etal' $ALL_FILES; then
  echo "FAIL: release-gate banned phrase detected" >&2
  exit 1
fi

# 1b. Em/en dash check (UTF-8 0xE2 0x80 0x93 / 0x94).
DASH_PAT=$(printf '\342\200\223|\342\200\224')
if LC_ALL=C grep -nE "$DASH_PAT" $ALL_FILES; then
  echo "FAIL: em-dash or en-dash detected" >&2
  exit 1
fi

# 1c. Personal path check.
if grep -nE '/[h]ome/[a-zA-Z0-9._-]+/|/[U]sers/[a-zA-Z0-9._-]+/' $ALL_FILES; then
  echo "FAIL: hardcoded personal path detected" >&2
  exit 1
fi

# 1d. Source-embedding control-byte check (omc_compose embed_unit refuses bytes < 32 except 9/10/13).
for f in $OM_FILES; do
  BADB=$(LC_ALL=C tr -d '\011\012\015\040-\176' < "$f" | wc -c | tr -d ' ')
  if [ "$BADB" -ne 0 ]; then
    echo "FAIL: non-ASCII or disallowed control byte ($BADB bytes) in $f" >&2
    exit 1
  fi
done
echo "PASS [1/7]: 0 negative-copy hits, 0 em/en dashes, 0 personal paths, 9/9 source:-safe ASCII"

echo "=== [2/7] Library contracts, symbol isolation, and omega-inspector --strict ==="

# 2a. Library units must omit bare om2, fn main, and layout; strict akfd_/AKFD_ and ixe_/IXE_ prefixes.
for f in $LIB_FILES; do
  if grep -nE '^[[:space:]]*(om2|layout)([[:space:]]|$)|^[[:space:]]*fn[[:space:]]+main([[:space:]]|$)' "$f"; then
    echo "FAIL: library unit violates om2/main/layout rule: $f" >&2
    exit 1
  fi
done

grep -E '^(fn|const|global|text|struct)[[:space:]]+' "$VEND/amd/amd_kfd_rt.om" | awk '{print $2}' | sort -u > "$TMP/akfd.syms"
if grep -vE '^(akfd_|AKFD_)' "$TMP/akfd.syms"; then
  echo "FAIL: amd_kfd_rt.om has top-level symbol outside akfd_/AKFD_ prefix" >&2
  exit 1
fi

grep -E '^(fn|const|global|text|struct)[[:space:]]+' "$VEND/intel/intel_xe_rt.om" | awk '{print $2}' | sort -u > "$TMP/ixe.syms"
if grep -vE '^(ixe_|IXE_)' "$TMP/ixe.syms"; then
  echo "FAIL: intel_xe_rt.om has top-level symbol outside ixe_/IXE_ prefix" >&2
  exit 1
fi

# 2b. Verify <= 5 params and <= 6 ABI slots in library units.
awk '
  /^[ \t]*(export[ \t]+)?fn[ \t]+/ {
    n = split($0, tok, /[ \t]+/)
    off = 1
    if (tok[1] == "export") off = 2
    name = tok[off + 1]
    ti = 0
    for (i = off + 2; i <= n; i++) {
      if (tok[i] == "to") { ti = i; break }
    }
    if (ti > 0) {
      pcount = 0; slots = 0; i = off + 2
      while (i < ti) {
        pcount++
        i++
        if (i < ti && (tok[i] == "view" || tok[i] == "edit")) {
          i += 2
          if (i < ti && tok[i] == "*") { slots += 2; i++ }
          else { slots += 1; i++ }
        } else {
          slots += 1; i++
        }
      }
      if (pcount > 5 || slots > 6) {
        printf("FAIL: %s:%d fn %s has %d params / %d ABI slots\n", FILENAME, FNR, name, pcount, slots) > "/dev/stderr"
        errs++
      }
    }
  }
  END { exit (errs > 0 ? 1 : 0) }
' "$VEND/amd/amd_kfd_rt.om" "$VEND/intel/intel_xe_rt.om"

# 2c. Extract all top-level symbols from omc-uni.units (+ gpu/spark/*.om if present) and verify 0 collisions.
: > "$TMP/uni.raw"
while IFS= read -r line; do
  case "$line" in
    ''|'#'*) continue ;;
  esac
  mode=$(printf '%s\n' "$line" | awk '{print $1}')
  rel=$(printf '%s\n' "$line" | awk '{print $2}')
  case "$mode" in
    chip-sm121|source:*) continue ;;
  esac
  if [ -f "$ROOT/$rel" ]; then
    grep -E '^[[:space:]]*(export[[:space:]]+)?(fn|const|global|text|struct|layout)[[:space:]]+' "$ROOT/$rel" | \
      awk '{ if ($1 == "export") print $3; else print $2 }' >> "$TMP/uni.raw" || true
  fi
done < "$UNITS_MANIFEST"
for extra in "$ROOT/gpu/spark/cubin_pack.om" "$ROOT/gpu/spark/spark_nvrm_rt.om" "$ROOT/gpu/spark/sm121_disasm.om"; do
  if [ -f "$extra" ]; then
    grep -E '^[[:space:]]*(export[[:space:]]+)?(fn|const|global|text|struct|layout)[[:space:]]+' "$extra" | \
      awk '{ if ($1 == "export") print $3; else print $2 }' >> "$TMP/uni.raw" || true
  fi
done
sort -u "$TMP/uni.raw" > "$TMP/uni.syms"

if comm -12 "$TMP/akfd.syms" "$TMP/ixe.syms" | grep .; then
  echo "FAIL: symbol collision between amd_kfd_rt.om and intel_xe_rt.om" >&2
  exit 1
fi
if comm -12 "$TMP/akfd.syms" "$TMP/uni.syms" | grep .; then
  echo "FAIL: symbol collision between amd_kfd_rt.om and omc-uni.units" >&2
  exit 1
fi
if comm -12 "$TMP/ixe.syms" "$TMP/uni.syms" | grep .; then
  echo "FAIL: symbol collision between intel_xe_rt.om and omc-uni.units" >&2
  exit 1
fi

AKFD_N=$(wc -l < "$TMP/akfd.syms" | tr -d ' ')
IXE_N=$(wc -l < "$TMP/ixe.syms" | tr -d ' ')
UNI_N=$(wc -l < "$TMP/uni.syms" | tr -d ' ')

# 2d. omega-inspector scan --strict on all 9 .om files.
for f in $OM_FILES; do
  jout=$("$INSPECTOR" scan "$f" --strict --json)
  case "$jout" in
    *'"verdict":"CLEAN"'*) ;;
    *)
      echo "FAIL: omega-inspector --strict failed on $f: $jout" >&2
      exit 1
      ;;
  esac
done
echo "PASS [2/7]: akfd=$AKFD_N ixe=$IXE_N vs uni=$UNI_N (0 collisions), omega-inspector --strict 9/9 CLEAN"

echo "=== [3/7] Dual-arch compilation (a64linux + x86linux) of all 9 units ==="

# Harness for amd_kfd_rt.om (tests selftest, AQL encode/validate + neg, kernarg + neg, ring + neg, ELF neg)
cat > "$TMP/h_akfd.om" <<'EOF'
fn main to int
  pkt = new uchar 64 0
  ka = new uchar 28 0
  ka_bad = new uchar 16 0
  bad_elf = new uchar 64 0
  kn = new uchar 4 118
  rc = akfd_selftest
  if ne rc 0
    ret rc
  end
  akfd_aql_reset
  akfd_aql_set_grid 1 64 1 1
  akfd_aql_set_size 256 1 1
  akfd_aql_set_seg 0 1024
  akfd_aql_set_ptrs 0x1122334455667788 0x8877665544332211 0x99aabbccddeeff00
  akfd_aql_set_fence 1 AKFD_FENCE_SYSTEM AKFD_FENCE_SYSTEM
  if ne akfd_aql_encode edit pkt 0
    ret 31
  end
  if or ne get pkt 0 2 or ne get pkt 1 0x15 or ne get pkt 2 1 ne get pkt 4 64
    ret 32
  end
  if or ne akfd_rec_get view pkt 12 4 256 ne akfd_rec_get view pkt 28 4 1024
    ret 33
  end
  if or ne akfd_rec_get view pkt 32 8 0x1122334455667788 ne akfd_rec_get view pkt 56 8 0x99aabbccddeeff00
    ret 34
  end
  akfd_aql_set_grid 4 64 1 1
  if eq akfd_aql_validate 0
    ret 35
  end
  akfd_aql_set_grid 1 64 2 1
  if eq akfd_aql_validate 0
    ret 36
  end
  akfd_aql_set_grid 1 128 1 1
  akfd_aql_set_size 64 1 1
  if eq akfd_aql_validate 0
    ret 37
  end
  akfd_aql_reset
  akfd_aql_set_fence 2 0 0
  if eq akfd_aql_validate 0
    ret 38
  end
  if ne akfd_kernarg_vadd edit ka 0x10 0x20 0x30 256 0
    ret 39
  end
  if eq akfd_kernarg_vadd edit ka_bad 0x10 0x20 0x30 256 0
    ret 40
  end
  if eq akfd_kernarg_vadd edit ka 0x10 0x20 0x30 4294967296 0
    ret 41
  end
  akfd_kernarg_reset
  if or ne akfd_kernarg_push_u64 0xdeadbeef 0 ne akfd_kernarg_push_u32 42 0
    ret 42
  end
  if ne akfd_kernarg_len 12
    ret 43
  end
  akfd_ring_init
  if eq akfd_ring_step 2 0
    ret 44
  end
  if ne akfd_ring_step 1 0
    ret 45
  end
  if eq akfd_ring_step 3 0
    ret 46
  end
  if or eq akfd_elf_parse_mem view bad_elf 64 view kn 0 eq akfd_last_elf_field 0
    ret 47
  end
  ret 0
end
EOF

# Harness for intel_xe_rt.om (tests selftest, all 6 ISA kernels, batch emit/check + neg)
cat > "$TMP/h_ixe.om" <<'EOF'
fn main to int
  kb = new uchar 65536 0
  bb = new uchar 320 0
  fb = new uchar 32 0
  rc = ixe_selftest
  if ne rc 0
    ret rc
  end
  for k ulong 6
    n = ixe_encode_kernel add k 1 edit kb
    if or eq n 0 ne rem n 16 0
      ret 31
    end
  end
  if ne ixe_encode_kernel 0 edit kb 0
    ret 32
  end
  if ne ixe_encode_kernel 7 edit kb 0
    ret 33
  end
  if ne ixe_encode_kernel IXE_KERN_VADD edit kb 240
    ret 34
  end
  nb = ixe_build_batch true edit bb
  if or ne nb 320 not ixe_check_batch view bb nb
    ret 35
  end
  if ne ixe_get64 view bb 304 IXE_FENCE_MAGIC
    ret 39
  end
  put bb 304 0
  if ixe_check_batch view bb nb
    ret 36
  end
  nf = ixe_build_batch false edit fb
  if or ne nf 32 not ixe_check_batch view fb nf
    ret 37
  end
  if ne ixe_get64 view fb 16 IXE_FENCE_MAGIC
    ret 40
  end
  nc = ixe_build_batch_custom 0x200000000 0x200010000 IXE_FENCE_MAGIC edit bb
  if ne nc 320
    ret 38
  end
  ret 0
end
EOF

# Combined multi-driver harness (proves amd_kfd_rt + intel_xe_rt compose cleanly together)
cat > "$TMP/h_both.om" <<'EOF'
fn main to int
  r1 = akfd_selftest
  if ne r1 0
    ret r1
  end
  ret ixe_selftest
end
EOF

compile_pair() {
  name="$1"
  src="$2"
  "$OMC" < "$src" > "$TMP/${name}_a64"
  { printf 'target x86linux\n'; cat "$src"; } | "$OMC" > "$TMP/${name}_x86"
  chmod 755 "$TMP/${name}_a64"
}

{ printf 'om2\n'; cat "$VEND/amd/amd_kfd_rt.om" "$TMP/h_akfd.om"; } > "$TMP/src_akfd.om"
{ printf 'om2\n'; cat "$VEND/intel/intel_xe_rt.om" "$TMP/h_ixe.om"; } > "$TMP/src_ixe.om"
{ printf 'om2\n'; cat "$VEND/amd/amd_kfd_rt.om" "$VEND/intel/intel_xe_rt.om" "$TMP/h_both.om"; } > "$TMP/src_both.om"

compile_pair h_akfd "$TMP/src_akfd.om"
compile_pair h_ixe "$TMP/src_ixe.om"
compile_pair h_both "$TMP/src_both.om"
compile_pair amd_kfd_launch "$VEND/amd/amd_kfd_launch.om"
compile_pair amd_serve "$VEND/amd/amd_serve.om"
compile_pair intel_xe_launch "$VEND/intel/intel_xe_launch.om"
compile_pair intel_xe3_launch "$VEND/intel/intel_xe3_launch.om"
compile_pair spirv_val "$VEND/portable/spirv_val_app.om"
compile_pair spirv_run "$VEND/portable/spirv_run_app.om"
compile_pair mv_qual "$VEND/portable/multi_vendor_qual.om"

echo "PASS [3/7]: 10/10 targets compiled cleanly for both a64linux and x86linux"

echo "=== [4/7] AMD KFD runtime, launcher, and server host tests + negative controls ==="
"$TMP/h_akfd_a64"
"$TMP/h_both_a64"
"$TMP/amd_kfd_launch_a64" --help | grep -q 'usage: amd-kfd-launch'
"$TMP/amd_kfd_launch_a64" --selftest | grep -q 'AMD_KFD_SELFTEST PASS ioctls=9 ebadf=9'
rc=0; "$TMP/amd_kfd_launch_a64" --bogus >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 64 ] || { echo "FAIL: amd_kfd_launch --bogus rc=$rc expected 64" >&2; exit 1; }
rc=0; "$TMP/amd_kfd_launch_a64" --selftest extra >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 64 ] || { echo "FAIL: amd_kfd_launch --selftest extra rc=$rc expected 64" >&2; exit 1; }
printf 'NOT_AN_ELF_FILE_________________________________________________' > "$TMP/bad.hsaco"
rc=0; "$TMP/amd_kfd_launch_a64" inspect "$TMP/bad.hsaco" vadd >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 65 ] || { echo "FAIL: amd_kfd_launch bad hsaco rc=$rc expected 65" >&2; exit 1; }

"$TMP/amd_serve_a64" --help | grep -q 'usage: amd-serve'
"$TMP/amd_serve_a64" --dry-http-test | grep -q 'OMEGA_SERVE_AMD_DRY_TEST PASS'
rc=0; "$TMP/amd_serve_a64" --bogus-flag >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 64 ] || { echo "FAIL: amd_serve --bogus-flag rc=$rc expected 64" >&2; exit 1; }

# Positive HSACO ELF64 inspection + single-file mixed `kernel ... target gfx942` integration
if [ -f "$ROOT/gpu/amd/gfx942/vadd.isa" ]; then
  "$OMC" --target gfx942 < "$ROOT/gpu/amd/gfx942/vadd.isa" > "$TMP/vadd.hsaco"
  "$TMP/amd_kfd_launch_a64" inspect "$TMP/vadd.hsaco" vadd | grep -q 'OMEGA elf=accepted'
  {
    printf 'om2\n'
    cat "$VEND/amd/amd_kfd_rt.om"
    printf 'kernel kvadd target gfx942\n'
    cat "$ROOT/gpu/amd/gfx942/vadd.isa"
    printf 'end\n'
    cat <<'EOF'
text kname "vadd"
fn main to int
  buf = new uchar 16384 0
  n = kvadd_load edit buf
  if or eq n 0 ne n kvadd_len
    ret 11
  end
  rc = akfd_elf_parse_mem view buf n kname
  if ne rc 0
    ret rc
  end
  if or eq akfd_elf_image_bytes 0 ne akfd_elf_kernarg_size 28
    ret 12
  end
  ret 0
end
EOF
  } | "$OMC" > "$TMP/mix_gfx942"
  chmod 755 "$TMP/mix_gfx942"
  "$TMP/mix_gfx942"
fi
echo "PASS [4/7]: AMD KFD rt + launcher + serve + single-file gfx942 HSACO PASS"

echo "=== [5/7] Intel Xe2 & Xe3 runtime and launchers host tests + negative controls ==="
"$TMP/h_ixe_a64"
"$TMP/intel_xe_launch_a64" --help | grep -q 'usage: intel-xe-launch'
"$TMP/intel_xe_launch_a64" --selftest > "$TMP/xe2_self.out"
grep -q 'XE_SELFTEST PASS' "$TMP/xe2_self.out"
grep -q 'EBADF=14' "$TMP/xe2_self.out"
"$TMP/intel_xe_launch_a64" --dry-run | grep -q 'XE_DRY_RUN PASS'
"$TMP/intel_xe_launch_a64" dump > "$TMP/xe2.batch"
[ "$(wc -c < "$TMP/xe2.batch" | tr -d ' ')" -eq 320 ] || { echo "FAIL: xe2 dump size != 320" >&2; exit 1; }
"$TMP/intel_xe_launch_a64" plan vadd | grep -q 'HOST_ONLY slot_bytes=65536'
rc=0; "$TMP/intel_xe_launch_a64" --bogus >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 2 ] || { echo "FAIL: intel_xe_launch --bogus rc=$rc expected 2" >&2; exit 1; }
rc=0; "$TMP/intel_xe_launch_a64" plan bogus >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 2 ] || { echo "FAIL: intel_xe_launch plan bogus rc=$rc expected 2" >&2; exit 1; }

"$TMP/intel_xe3_launch_a64" --help | grep -q 'usage: intel-xe3-launch'
"$TMP/intel_xe3_launch_a64" --selftest | grep -q 'XE3_SELFTEST PASS ioctls=11 ebadf=11 isa=4 batch=2'
for k in vadd fsum16 gemm16 rmsnorm; do
  "$TMP/intel_xe3_launch_a64" plan "$k" | grep -q "XE_PLAN kernel=$k"
  "$TMP/intel_xe3_launch_a64" isa emit "$k" > "$TMP/xe3_$k.isa"
  "$TMP/intel_xe3_launch_a64" isa check "$TMP/xe3_$k.isa"
done
"$TMP/intel_xe3_launch_a64" batch emit 4294967296 4294971392 4294975488 305419896 1 1 1 16 > "$TMP/xe3.bat"
"$TMP/intel_xe3_launch_a64" batch check "$TMP/xe3.bat"
"$TMP/intel_xe3_launch_a64" batch fence 4294975488 305419896 > "$TMP/xe3_f.bat"
"$TMP/intel_xe3_launch_a64" batch check "$TMP/xe3_f.bat"
# Negative control: Xe3 ISA missing EOT (truncate last 16 bytes of vadd.isa)
dd if="$TMP/xe3_vadd.isa" of="$TMP/xe3_noeot.isa" bs=16 count=4 2>/dev/null
rc=0; "$TMP/intel_xe3_launch_a64" isa check "$TMP/xe3_noeot.isa" >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 1 ] || { echo "FAIL: xe3 missing-EOT isa accepted (rc=$rc)" >&2; exit 1; }
# Negative control: bad Xe3 batch
printf 'BADBATCHBADBATCHBADBATCHBADBATCHBADBATCHBADBATCHBADBATCHBADBATCH' > "$TMP/xe3_bad.bat"
rc=0; "$TMP/intel_xe3_launch_a64" batch check "$TMP/xe3_bad.bat" >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 1 ] || { echo "FAIL: xe3 bad batch accepted (rc=$rc)" >&2; exit 1; }
rc=0; "$TMP/intel_xe3_launch_a64" --bogus >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 2 ] || { echo "FAIL: intel_xe3_launch --bogus rc=$rc expected 2" >&2; exit 1; }

# Positive single-file mixed `kernel ... target intel-xe` integration with intel_xe_rt.om
if [ -f "$ROOT/seed/ng/target/chips.tsv" ]; then
  {
    printf 'om2\n'
    cat "$VEND/intel/intel_xe_rt.om"
    cat <<'EOF'
kernel kxe target intel-xe chip intel-xe2
  op xmx_dpas_bf16
end
fn main to int
  kb = new uchar 16384 0
  bb = new uchar 320 0
  n = kxe_load edit kb
  if or eq n 0 or ne n kxe_len ne rem n 16 0
    ret 11
  end
  nb = ixe_build_batch_custom ixe_va 2 ixe_va 1 IXE_FENCE_MAGIC edit bb
  if or ne nb 320 ne ixe_get64 view bb 304 IXE_FENCE_MAGIC
    ret 12
  end
  ret 0
end
EOF
  } | "$OMC" > "$TMP/mix_xe"
  chmod 755 "$TMP/mix_xe"
  "$TMP/mix_xe"
fi
echo "PASS [5/7]: Intel Xe2 + Xe3 rt and launchers + single-file intel-xe PASS"

echo "=== [6/7] Khronos SPIR-V/OpenCL & Multi-Vendor Qual host tests + negative controls ==="
"$TMP/spirv_val_a64" --help | grep -q 'usage: spirv-val'
"$TMP/spirv_val_a64" --selftest | grep -q 'SPIRV_VAL_SELFTEST PASS valid=1 rejected=3'
printf 'BAD!' > "$TMP/bad.spv"
rc=0; "$TMP/spirv_val_a64" --target-env opencl2.2 "$TMP/bad.spv" >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 1 ] || { echo "FAIL: spirv-val accepted bad magic (rc=$rc)" >&2; exit 1; }
rc=0; "$TMP/spirv_val_a64" --bogus >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 2 ] || { echo "FAIL: spirv-val --bogus rc=$rc expected 2" >&2; exit 1; }

"$TMP/spirv_run_a64" --help | grep -q 'usage: spirv-run'
"$TMP/spirv_run_a64" --selftest | grep -q 'SPIRV_RUN_SELFTEST PASS vadd=16 bad_magic_rejected=1 icd_reject=1'
"$TMP/spirv_run_a64" --icd-info | grep -q 'slot_magic=0x4f4d494344303031 imports=21'
rc=0; printf 'NOT_ELF_INPUT' | "$TMP/spirv_run_a64" --icd-link >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 1 ] || { echo "FAIL: spirv-run --icd-link accepted non-ELF (rc=$rc)" >&2; exit 1; }
rc=0; "$TMP/spirv_run_a64" --bogus >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 2 ] || { echo "FAIL: spirv-run --bogus rc=$rc expected 2" >&2; exit 1; }

# Cross-verify spirv-val and spirv-run against real gpu/spirv/emit.om modules if present
if [ -f "$ROOT/gpu/spirv/emit.om" ] && [ -f "$ROOT/gpu/spirv/conform.om" ]; then
  "$OMC" < "$ROOT/gpu/spirv/emit.om" > "$TMP/spv_emit"
  "$OMC" < "$ROOT/gpu/spirv/conform.om" > "$TMP/spv_conf"
  chmod 755 "$TMP/spv_emit" "$TMP/spv_conf"
  "$TMP/spv_emit" vadd cl > "$TMP/vadd_cl.spv"
  "$TMP/spv_emit" vadd vk > "$TMP/vadd_vk.spv"
  "$TMP/spirv_val_a64" --target-env opencl2.2 "$TMP/vadd_cl.spv"
  "$TMP/spirv_val_a64" --target-env vulkan1.1 "$TMP/vadd_vk.spv"
  # Negative profile mismatch: cl validated against vulkan1.1 must fail
  rc=0; "$TMP/spirv_val_a64" --target-env vulkan1.1 "$TMP/vadd_cl.spv" >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 1 ] || { echo "FAIL: spirv-val accepted profile mismatch (rc=$rc)" >&2; exit 1; }
  "$TMP/spv_conf" in vadd "$TMP/in0.bin" "$TMP/in1.bin" >/dev/null
  "$TMP/spirv_run_a64" "$TMP/vadd_cl.spv" 1048576 1048576 "$TMP/out.bin" "$TMP/in0.bin" "$TMP/in1.bin"
  "$TMP/spv_conf" check vadd "$TMP/out.bin" >/dev/null
  # Negative bad magic in spirv-run must exit 4
  rc=0; "$TMP/spirv_run_a64" "$TMP/bad.spv" 16 16 "$TMP/out2.bin" "$TMP/in0.bin" "$TMP/in1.bin" >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 4 ] || { echo "FAIL: spirv-run bad magic rc=$rc expected 4" >&2; exit 1; }
fi

# Multi-vendor qual tests
"$TMP/mv_qual_a64" --help | grep -q 'usage: multi-vendor-qual'
"$TMP/mv_qual_a64" --selftest | grep -q 'MULTI_VENDOR_QUAL_SELFTEST PASS scope=HOST_TESTED'
rc=0; "$TMP/mv_qual_a64" --bogus >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 2 ] || { echo "FAIL: multi-vendor-qual --bogus rc=$rc expected 2" >&2; exit 1; }

# Synthetic AMD PCI + /dev/kfd
mkdir -p "$TMP/fix-amd/sys/bus/pci/devices/0000:c1:00.0" "$TMP/fix-amd/dev"
printf '0x1002\n' > "$TMP/fix-amd/sys/bus/pci/devices/0000:c1:00.0/vendor"
printf '0x74a1\n' > "$TMP/fix-amd/sys/bus/pci/devices/0000:c1:00.0/device"
printf '0x038000\n' > "$TMP/fix-amd/sys/bus/pci/devices/0000:c1:00.0/class"
: > "$TMP/fix-amd/dev/kfd"
"$TMP/mv_qual_a64" --root "$TMP/fix-amd" | grep -q 'VERDICT=NON_NVIDIA_HARDWARE_PRESENT'

# Synthetic AMD KFD topology GPU node
mkdir -p "$TMP/fix-amd-kfd/sys/class/kfd/kfd/topology/nodes/3" "$TMP/fix-amd-kfd/dev"
printf 'cpu_cores_count 0\nsimd_count 1216\nvendor_id 4098\n' > "$TMP/fix-amd-kfd/sys/class/kfd/kfd/topology/nodes/3/properties"
: > "$TMP/fix-amd-kfd/dev/kfd"
"$TMP/mv_qual_a64" --root "$TMP/fix-amd-kfd" | grep -q 'VERDICT=NON_NVIDIA_HARDWARE_PRESENT'

# Synthetic negative control: CPU-only KFD node (simd_count 0) -> exit 3 BLOCKED_HARDWARE
mkdir -p "$TMP/fix-amd-cpu/sys/class/kfd/kfd/topology/nodes/0" "$TMP/fix-amd-cpu/dev"
printf 'cpu_cores_count 64\nsimd_count 0\nvendor_id 4098\n' > "$TMP/fix-amd-cpu/sys/class/kfd/kfd/topology/nodes/0/properties"
: > "$TMP/fix-amd-cpu/dev/kfd"
rc=0; "$TMP/mv_qual_a64" --root "$TMP/fix-amd-cpu" > "$TMP/amd_cpu.out" || rc=$?
[ "$rc" -eq 3 ] || { echo "FAIL: CPU-only KFD node rc=$rc expected 3" >&2; exit 1; }
grep -q 'VERDICT=BLOCKED_HARDWARE' "$TMP/amd_cpu.out"

# Synthetic Intel Xe PCI + Intel-backed /dev/dri/renderD128
mkdir -p "$TMP/fix-intel/sys/bus/pci/devices/0000:00:02.0" \
  "$TMP/fix-intel/sys/class/drm/renderD128/device" \
  "$TMP/fix-intel/dev/dri"
printf '0x8086\n' > "$TMP/fix-intel/sys/bus/pci/devices/0000:00:02.0/vendor"
printf '0xb080\n' > "$TMP/fix-intel/sys/bus/pci/devices/0000:00:02.0/device"
printf '0x030000\n' > "$TMP/fix-intel/sys/bus/pci/devices/0000:00:02.0/class"
printf '0x8086\n' > "$TMP/fix-intel/sys/class/drm/renderD128/device/vendor"
printf '0x030000\n' > "$TMP/fix-intel/sys/class/drm/renderD128/device/class"
: > "$TMP/fix-intel/dev/dri/renderD128"
"$TMP/mv_qual_a64" --root "$TMP/fix-intel" > "$TMP/intel.out"
grep -q 'DEV_DRI_INTEL_RENDER=present' "$TMP/intel.out"
grep -q 'VERDICT=NON_NVIDIA_HARDWARE_PRESENT' "$TMP/intel.out"

# Synthetic Astra A-P2-04 fixtures:
# 1) AMD processing accelerator (PCI class 0x120000) WITHOUT /dev/kfd -> distinct runtime-unavailable reason
mkdir -p "$TMP/fix-amd-nokfd/sys/bus/pci/devices/0000:c1:00.0"
printf '0x1002\n' > "$TMP/fix-amd-nokfd/sys/bus/pci/devices/0000:c1:00.0/vendor"
printf '0x74a1\n' > "$TMP/fix-amd-nokfd/sys/bus/pci/devices/0000:c1:00.0/device"
printf '0x120000\n' > "$TMP/fix-amd-nokfd/sys/bus/pci/devices/0000:c1:00.0/class"
rc=0; "$TMP/mv_qual_a64" --root "$TMP/fix-amd-nokfd" > "$TMP/amd_nokfd.out" || rc=$?
[ "$rc" -eq 3 ] || { echo "FAIL: AMD PCI without /dev/kfd rc=$rc expected 3" >&2; exit 1; }
grep -q 'GPU_AMD_PCI count=1' "$TMP/amd_nokfd.out"
grep -q 'PHYSICAL_NON_NVIDIA_HW=present' "$TMP/amd_nokfd.out"
grep -q 'RUNTIME_READY=unavailable' "$TMP/amd_nokfd.out"
grep -q 'VERDICT=BLOCKED_HARDWARE scope=HOST_TESTED reason=amd_kfd_runtime_unavailable' "$TMP/amd_nokfd.out"

# 2) AMD processing accelerator (PCI class 0x120000) WITH /dev/kfd -> exit 0 NON_NVIDIA_HARDWARE_PRESENT
mkdir -p "$TMP/fix-amd-acc/sys/bus/pci/devices/0000:c1:00.0" "$TMP/fix-amd-acc/dev"
printf '0x1002\n' > "$TMP/fix-amd-acc/sys/bus/pci/devices/0000:c1:00.0/vendor"
printf '0x74a1\n' > "$TMP/fix-amd-acc/sys/bus/pci/devices/0000:c1:00.0/device"
printf '0x120000\n' > "$TMP/fix-amd-acc/sys/bus/pci/devices/0000:c1:00.0/class"
: > "$TMP/fix-amd-acc/dev/kfd"
"$TMP/mv_qual_a64" --root "$TMP/fix-amd-acc" > "$TMP/amd_acc.out"
grep -q 'GPU_AMD_PCI count=1' "$TMP/amd_acc.out"
grep -q 'VERDICT=NON_NVIDIA_HARDWARE_PRESENT' "$TMP/amd_acc.out"

# 3) Intel PCI WITHOUT /dev/dri/renderD* -> distinct intel_drm_render_runtime_unavailable reason
mkdir -p "$TMP/fix-intel-nodri/sys/bus/pci/devices/0000:00:02.0"
printf '0x8086\n' > "$TMP/fix-intel-nodri/sys/bus/pci/devices/0000:00:02.0/vendor"
printf '0xb080\n' > "$TMP/fix-intel-nodri/sys/bus/pci/devices/0000:00:02.0/device"
printf '0x030000\n' > "$TMP/fix-intel-nodri/sys/bus/pci/devices/0000:00:02.0/class"
rc=0; "$TMP/mv_qual_a64" --root "$TMP/fix-intel-nodri" > "$TMP/intel_nodri.out" || rc=$?
[ "$rc" -eq 3 ] || { echo "FAIL: Intel PCI without renderD* rc=$rc expected 3" >&2; exit 1; }
grep -q 'GPU_INTEL_PCI count=1' "$TMP/intel_nodri.out"
grep -q 'PHYSICAL_NON_NVIDIA_HW=present' "$TMP/intel_nodri.out"
grep -q 'RUNTIME_READY=unavailable' "$TMP/intel_nodri.out"
grep -q 'VERDICT=BLOCKED_HARDWARE scope=HOST_TESTED reason=intel_drm_render_runtime_unavailable' "$TMP/intel_nodri.out"

# 4) Intel PCI class 0x120000 WITH Intel-backed /dev/dri/renderD129 (non-128 render node) -> exit 0
mkdir -p "$TMP/fix-intel-r129/sys/bus/pci/devices/0000:00:02.0" \
  "$TMP/fix-intel-r129/sys/class/drm/renderD129/device" \
  "$TMP/fix-intel-r129/dev/dri"
printf '0x8086\n' > "$TMP/fix-intel-r129/sys/bus/pci/devices/0000:00:02.0/vendor"
printf '0xb080\n' > "$TMP/fix-intel-r129/sys/bus/pci/devices/0000:00:02.0/device"
printf '0x120000\n' > "$TMP/fix-intel-r129/sys/bus/pci/devices/0000:00:02.0/class"
printf '0x8086\n' > "$TMP/fix-intel-r129/sys/class/drm/renderD129/device/vendor"
printf '0x120000\n' > "$TMP/fix-intel-r129/sys/class/drm/renderD129/device/class"
: > "$TMP/fix-intel-r129/dev/dri/renderD129"
"$TMP/mv_qual_a64" --root "$TMP/fix-intel-r129" > "$TMP/intel_r129.out"
grep -q 'DEV_DRI_RENDER=present' "$TMP/intel_r129.out"
grep -q 'DEV_DRI_INTEL_RENDER=present' "$TMP/intel_r129.out"
grep -q 'VERDICT=NON_NVIDIA_HARDWARE_PRESENT' "$TMP/intel_r129.out"

# 4b) Mixed-vendor NEGATIVE (Round 3 A-P2-04): NVIDIA renderD128 + unbound Intel PCI -> must NOT claim Intel ready!
mkdir -p "$TMP/fix-mixed-nv-intel-nobind/sys/bus/pci/devices/000f:01:00.0" \
  "$TMP/fix-mixed-nv-intel-nobind/sys/bus/pci/devices/0000:00:02.0" \
  "$TMP/fix-mixed-nv-intel-nobind/sys/class/drm/renderD128/device" \
  "$TMP/fix-mixed-nv-intel-nobind/dev/dri"
printf '0x10de\n' > "$TMP/fix-mixed-nv-intel-nobind/sys/bus/pci/devices/000f:01:00.0/vendor"
printf '0x030000\n' > "$TMP/fix-mixed-nv-intel-nobind/sys/bus/pci/devices/000f:01:00.0/class"
printf '0x8086\n' > "$TMP/fix-mixed-nv-intel-nobind/sys/bus/pci/devices/0000:00:02.0/vendor"
printf '0x030000\n' > "$TMP/fix-mixed-nv-intel-nobind/sys/bus/pci/devices/0000:00:02.0/class"
printf '0x10de\n' > "$TMP/fix-mixed-nv-intel-nobind/sys/class/drm/renderD128/device/vendor"
printf '0x030000\n' > "$TMP/fix-mixed-nv-intel-nobind/sys/class/drm/renderD128/device/class"
: > "$TMP/fix-mixed-nv-intel-nobind/dev/dri/renderD128"
rc=0; "$TMP/mv_qual_a64" --root "$TMP/fix-mixed-nv-intel-nobind" > "$TMP/mixed_nobind.out" || rc=$?
[ "$rc" -eq 3 ] || { echo "FAIL: mixed NVIDIA renderD128 + unbound Intel rc=$rc expected 3" >&2; exit 1; }
grep -q 'GPU_INTEL_PCI count=1' "$TMP/mixed_nobind.out"
grep -q 'GPU_NVIDIA_PCI count=1' "$TMP/mixed_nobind.out"
grep -q 'DEV_DRI_RENDER=present' "$TMP/mixed_nobind.out"
grep -q 'DEV_DRI_INTEL_RENDER=absent' "$TMP/mixed_nobind.out"
grep -q 'VERDICT=BLOCKED_HARDWARE scope=HOST_TESTED reason=intel_drm_render_runtime_unavailable' "$TMP/mixed_nobind.out"

# 4c) Unowned renderD128 (missing sysfs vendor) + Intel PCI -> fail closed (exit 3)
mkdir -p "$TMP/fix-intel-unowned-dri/sys/bus/pci/devices/0000:00:02.0" "$TMP/fix-intel-unowned-dri/dev/dri"
printf '0x8086\n' > "$TMP/fix-intel-unowned-dri/sys/bus/pci/devices/0000:00:02.0/vendor"
printf '0x030000\n' > "$TMP/fix-intel-unowned-dri/sys/bus/pci/devices/0000:00:02.0/class"
: > "$TMP/fix-intel-unowned-dri/dev/dri/renderD128"
rc=0; "$TMP/mv_qual_a64" --root "$TMP/fix-intel-unowned-dri" > "$TMP/unowned_dri.out" || rc=$?
[ "$rc" -eq 3 ] || { echo "FAIL: unowned renderD128 + Intel rc=$rc expected 3" >&2; exit 1; }
grep -q 'DEV_DRI_INTEL_RENDER=absent' "$TMP/unowned_dri.out"
grep -q 'VERDICT=BLOCKED_HARDWARE scope=HOST_TESTED reason=intel_drm_render_runtime_unavailable' "$TMP/unowned_dri.out"

# 4d) Mixed-vendor POSITIVE: NVIDIA renderD128 + Intel renderD129 -> discovers Intel renderD129 (exit 0)
mkdir -p "$TMP/fix-mixed-nv128-intel129/sys/bus/pci/devices/000f:01:00.0" \
  "$TMP/fix-mixed-nv128-intel129/sys/bus/pci/devices/0000:00:02.0" \
  "$TMP/fix-mixed-nv128-intel129/sys/class/drm/renderD128/device" \
  "$TMP/fix-mixed-nv128-intel129/sys/class/drm/renderD129/device" \
  "$TMP/fix-mixed-nv128-intel129/dev/dri"
printf '0x10de\n' > "$TMP/fix-mixed-nv128-intel129/sys/bus/pci/devices/000f:01:00.0/vendor"
printf '0x030000\n' > "$TMP/fix-mixed-nv128-intel129/sys/bus/pci/devices/000f:01:00.0/class"
printf '0x8086\n' > "$TMP/fix-mixed-nv128-intel129/sys/bus/pci/devices/0000:00:02.0/vendor"
printf '0x030000\n' > "$TMP/fix-mixed-nv128-intel129/sys/bus/pci/devices/0000:00:02.0/class"
printf '0x10de\n' > "$TMP/fix-mixed-nv128-intel129/sys/class/drm/renderD128/device/vendor"
printf '0x030000\n' > "$TMP/fix-mixed-nv128-intel129/sys/class/drm/renderD128/device/class"
printf '0x8086\n' > "$TMP/fix-mixed-nv128-intel129/sys/class/drm/renderD129/device/vendor"
printf '0x030000\n' > "$TMP/fix-mixed-nv128-intel129/sys/class/drm/renderD129/device/class"
: > "$TMP/fix-mixed-nv128-intel129/dev/dri/renderD128"
: > "$TMP/fix-mixed-nv128-intel129/dev/dri/renderD129"
"$TMP/mv_qual_a64" --root "$TMP/fix-mixed-nv128-intel129" > "$TMP/mixed_ok.out"
grep -q 'DEV_DRI_INTEL_RENDER=present' "$TMP/mixed_ok.out"
grep -q 'VERDICT=NON_NVIDIA_HARDWARE_PRESENT' "$TMP/mixed_ok.out"

# 5) Both AMD + Intel PCI WITHOUT runtimes -> non_nvidia_runtime_unavailable
mkdir -p "$TMP/fix-both-nort/sys/bus/pci/devices/0000:c1:00.0" "$TMP/fix-both-nort/sys/bus/pci/devices/0000:00:02.0"
printf '0x1002\n' > "$TMP/fix-both-nort/sys/bus/pci/devices/0000:c1:00.0/vendor"
printf '0x120000\n' > "$TMP/fix-both-nort/sys/bus/pci/devices/0000:c1:00.0/class"
printf '0x8086\n' > "$TMP/fix-both-nort/sys/bus/pci/devices/0000:00:02.0/vendor"
printf '0x030000\n' > "$TMP/fix-both-nort/sys/bus/pci/devices/0000:00:02.0/class"
rc=0; "$TMP/mv_qual_a64" --root "$TMP/fix-both-nort" > "$TMP/both_nort.out" || rc=$?
[ "$rc" -eq 3 ] || { echo "FAIL: AMD+Intel without runtimes rc=$rc expected 3" >&2; exit 1; }
grep -q 'VERDICT=BLOCKED_HARDWARE scope=HOST_TESTED reason=non_nvidia_runtime_unavailable' "$TMP/both_nort.out"

# 6) Non-GPU PCI bridge class 0x060400 with vendor 0x1002 -> ignored, reason=no_physical_non_nvidia_gpu_attached
mkdir -p "$TMP/fix-amd-bridge/sys/bus/pci/devices/0000:00:01.0" "$TMP/fix-amd-bridge/dev"
printf '0x1002\n' > "$TMP/fix-amd-bridge/sys/bus/pci/devices/0000:00:01.0/vendor"
printf '0x060400\n' > "$TMP/fix-amd-bridge/sys/bus/pci/devices/0000:00:01.0/class"
: > "$TMP/fix-amd-bridge/dev/kfd"
rc=0; "$TMP/mv_qual_a64" --root "$TMP/fix-amd-bridge" > "$TMP/amd_bridge.out" || rc=$?
[ "$rc" -eq 3 ] || { echo "FAIL: AMD PCI bridge rc=$rc expected 3" >&2; exit 1; }
grep -q 'GPU_AMD_PCI count=0' "$TMP/amd_bridge.out"
grep -q 'VERDICT=BLOCKED_HARDWARE scope=HOST_TESTED reason=no_physical_non_nvidia_gpu_attached' "$TMP/amd_bridge.out"

# Synthetic negative control: NVIDIA-only host (even with /dev/kfd and renderD128 present) -> exit 3 BLOCKED_HARDWARE
mkdir -p "$TMP/fix-nv/sys/bus/pci/devices/000f:01:00.0" "$TMP/fix-nv/dev/dri"
printf '0x10de\n' > "$TMP/fix-nv/sys/bus/pci/devices/000f:01:00.0/vendor"
printf '0x2e12\n' > "$TMP/fix-nv/sys/bus/pci/devices/000f:01:00.0/device"
printf '0x030000\n' > "$TMP/fix-nv/sys/bus/pci/devices/000f:01:00.0/class"
: > "$TMP/fix-nv/dev/kfd"
: > "$TMP/fix-nv/dev/dri/renderD128"
rc=0; "$TMP/mv_qual_a64" --root "$TMP/fix-nv" > "$TMP/nv.out" || rc=$?
[ "$rc" -eq 3 ] || { echo "FAIL: NVIDIA-only host rc=$rc expected 3" >&2; exit 1; }
grep -q 'GPU_NVIDIA_PCI count=1' "$TMP/nv.out"
grep -q 'GPU_AMD_PCI count=0' "$TMP/nv.out"
grep -q 'GPU_INTEL_PCI count=0' "$TMP/nv.out"
grep -q 'VERDICT=BLOCKED_HARDWARE' "$TMP/nv.out"

# Live host run (honest classification: 0 if non-NVIDIA silicon attached, 3 BLOCKED_HARDWARE otherwise)
LIVE_RC=0
"$TMP/mv_qual_a64" > "$TMP/live_qual.out" || LIVE_RC=$?
grep -q 'SCOPE=HOST_TESTED' "$TMP/live_qual.out"
if [ "$LIVE_RC" -ne 0 ] && [ "$LIVE_RC" -ne 3 ]; then
  echo "FAIL: live multi-vendor-qual unexpected exit $LIVE_RC" >&2
  exit 1
fi

# Cross-architecture x86_64 execution verification under qemu-x86_64 when available
X86_EMU="NOT_RUN"
if command -v qemu-x86_64 >/dev/null 2>&1; then
  chmod 755 "$TMP/h_akfd_x86" "$TMP/h_ixe_x86" "$TMP/amd_kfd_launch_x86" "$TMP/amd_serve_x86" \
    "$TMP/intel_xe_launch_x86" "$TMP/intel_xe3_launch_x86" "$TMP/spirv_val_x86" "$TMP/spirv_run_x86" "$TMP/mv_qual_x86"
  qemu-x86_64 "$TMP/h_akfd_x86"
  qemu-x86_64 "$TMP/h_ixe_x86"
  qemu-x86_64 "$TMP/amd_kfd_launch_x86" --selftest | grep -q 'AMD_KFD_SELFTEST PASS'
  qemu-x86_64 "$TMP/amd_serve_x86" --help | grep -q 'usage: amd-serve'
  qemu-x86_64 "$TMP/intel_xe_launch_x86" --selftest | grep -q 'XE_SELFTEST PASS'
  qemu-x86_64 "$TMP/intel_xe3_launch_x86" --selftest | grep -q 'XE3_SELFTEST PASS'
  qemu-x86_64 "$TMP/spirv_val_x86" --selftest | grep -q 'SPIRV_VAL_SELFTEST PASS'
  qemu-x86_64 "$TMP/spirv_run_x86" --selftest | grep -q 'SPIRV_RUN_SELFTEST PASS'
  qemu-x86_64 "$TMP/mv_qual_x86" --selftest | grep -q 'MULTI_VENDOR_QUAL_SELFTEST PASS'
  X86_EMU="EMULATOR_VERIFIED_9_OF_9"
fi
echo "PASS [6/7]: SPIR-V val/run + OpenCL ICD + Multi-Vendor Qual PASS (live_exit=$LIVE_RC x86_qemu=$X86_EMU)"

echo "=== [7/7] Rule 24 Mutation Self-Check (9 mutants in /tmp scratch) ==="
KILLED=0

# M1: Weaken akfd_aql_validate in amd_kfd_rt.om to accept dims=0
sed 's/if or lt dims 1 gt dims 3/if gt dims 3/' "$VEND/amd/amd_kfd_rt.om" > "$TMP/m1.om"
{ printf 'om2\n'; cat "$TMP/m1.om" "$TMP/h_akfd.om"; } | "$OMC" > "$TMP/m1_bin"
chmod 755 "$TMP/m1_bin"
if "$TMP/m1_bin" >/dev/null 2>&1; then
  echo "FAIL: Mutant M1 survived (akfd_aql_validate accepted dims=0)" >&2
  exit 1
fi
KILLED=$((KILLED + 1))

# M2: Drop extra-arg guard on --selftest in amd_kfd_launch.om (test expects rc=64 on --selftest extra)
awk '
  /if or mode selfmode mode selfshort/ { print; getline; if ($0 ~ /if ne argcnt 2/) { print "    if eq argcnt 999"; next } }
  { print }
' "$VEND/amd/amd_kfd_launch.om" > "$TMP/m2.om"
"$OMC" < "$TMP/m2.om" > "$TMP/m2_bin"
chmod 755 "$TMP/m2_bin"
m2_rc=0; "$TMP/m2_bin" --selftest extra >/dev/null 2>&1 || m2_rc=$?
if [ "$m2_rc" -eq 64 ]; then
  echo "FAIL: Mutant M2 survived (expected test to catch missing extra-arg guard)" >&2
  exit 1
fi
KILLED=$((KILLED + 1))

# M3: Corrupt FENCE_MAGIC written in intel_xe_rt.om batch builder
sed 's/ixe_gb64 add p 16 fval/ixe_gb64 add p 16 0/' "$VEND/intel/intel_xe_rt.om" > "$TMP/m3.om"
{ printf 'om2\n'; cat "$TMP/m3.om" "$TMP/h_ixe.om"; } | "$OMC" > "$TMP/m3_bin"
chmod 755 "$TMP/m3_bin"
if "$TMP/m3_bin" >/dev/null 2>&1; then
  echo "FAIL: Mutant M3 survived (corrupted batch fence magic undetected)" >&2
  exit 1
fi
KILLED=$((KILLED + 1))

# M4: Bypass seen_eot check in intel_xe3_launch.om check_isa_mem (test expects rc=1 on missing-EOT ISA)
sed 's/seen_eot = false/seen_eot = true/' "$VEND/intel/intel_xe3_launch.om" > "$TMP/m4.om"
"$OMC" < "$TMP/m4.om" > "$TMP/m4_bin"
chmod 755 "$TMP/m4_bin"
m4_rc=0; "$TMP/m4_bin" isa check "$TMP/xe3_noeot.isa" >/dev/null 2>&1 || m4_rc=$?
if [ "$m4_rc" -eq 1 ]; then
  echo "FAIL: Mutant M4 survived (missing-EOT check still returned 1)" >&2
  exit 1
fi
KILLED=$((KILLED + 1))

# M5: Bypass SPIR-V magic check in spirv_val_app.om
sed 's/if ne get gw 0 0x07230203/if eq get gw 0 0x00000000/' "$VEND/portable/spirv_val_app.om" > "$TMP/m5.om"
"$OMC" < "$TMP/m5.om" > "$TMP/m5_bin"
chmod 755 "$TMP/m5_bin"
if "$TMP/m5_bin" --selftest >/dev/null 2>&1; then
  echo "FAIL: Mutant M5 survived (bad SPIR-V magic accepted)" >&2
  exit 1
fi
KILLED=$((KILLED + 1))

# M6: Misclassify NVIDIA PCI vendor 4318 as AMD in multi_vendor_qual.om (caught by both --selftest and fix-nv)
sed '/if eq ven 4318/{n;s/put nq_cnt 2 add get nq_cnt 2 1/put nq_cnt 0 add get nq_cnt 0 1/;}' "$VEND/portable/multi_vendor_qual.om" > "$TMP/m6.om"
"$OMC" < "$TMP/m6.om" > "$TMP/m6_bin"
chmod 755 "$TMP/m6_bin"
if "$TMP/m6_bin" --selftest >/dev/null 2>&1; then
  echo "FAIL: Mutant M6 survived (--selftest missed NVIDIA misclassification)" >&2
  exit 1
fi
m6_rc=0; "$TMP/m6_bin" --root "$TMP/fix-nv" >/dev/null 2>&1 || m6_rc=$?
if [ "$m6_rc" -eq 3 ]; then
  echo "FAIL: Mutant M6 survived (fix-nv still exited 3)" >&2
  exit 1
fi
KILLED=$((KILLED + 1))

# M7: Drop PCI processing accelerator class 0x12 (18) support in multi_vendor_qual.om
sed 's/ret eq basecls 18/ret false/' "$VEND/portable/multi_vendor_qual.om" > "$TMP/m7.om"
"$OMC" < "$TMP/m7.om" > "$TMP/m7_bin"
chmod 755 "$TMP/m7_bin"
if "$TMP/m7_bin" --selftest >/dev/null 2>&1; then
  echo "FAIL: Mutant M7 survived (--selftest missed dropped PCI class 0x12)" >&2
  exit 1
fi
m7_rc=0; "$TMP/m7_bin" --root "$TMP/fix-amd-acc" >/dev/null 2>&1 || m7_rc=$?
if [ "$m7_rc" -eq 0 ]; then
  echo "FAIL: Mutant M7 survived (fix-amd-acc still exited 0)" >&2
  exit 1
fi
KILLED=$((KILLED + 1))

# M8: Conflate blocked reasons back to no_physical_non_nvidia_gpu_attached (A-P2-04 regression mutant)
sed 's/if amd_hw/if false/' "$VEND/portable/multi_vendor_qual.om" > "$TMP/m8.om"
"$OMC" < "$TMP/m8.om" > "$TMP/m8_bin"
chmod 755 "$TMP/m8_bin"
if "$TMP/m8_bin" --selftest >/dev/null 2>&1; then
  echo "FAIL: Mutant M8 survived (--selftest missed conflated AMD runtime reason)" >&2
  exit 1
fi
"$TMP/m8_bin" --root "$TMP/fix-amd-nokfd" > "$TMP/m8_nokfd.out" 2>&1 || true
if grep -q 'reason=amd_kfd_runtime_unavailable' "$TMP/m8_nokfd.out"; then
  echo "FAIL: Mutant M8 survived (still emitted amd_kfd_runtime_unavailable)" >&2
  exit 1
fi
KILLED=$((KILLED + 1))

# M9: Ignore renderD backing PCI vendor in nq_render_is_intel (Round 3 A-P2-04 mixed-vendor mutant)
sed 's/if ne ven 32902/if false/' "$VEND/portable/multi_vendor_qual.om" > "$TMP/m9.om"
"$OMC" < "$TMP/m9.om" > "$TMP/m9_bin"
chmod 755 "$TMP/m9_bin"
if "$TMP/m9_bin" --selftest >/dev/null 2>&1; then
  echo "FAIL: Mutant M9 survived (--selftest missed ignored renderD vendor)" >&2
  exit 1
fi
m9_rc=0; "$TMP/m9_bin" --root "$TMP/fix-mixed-nv-intel-nobind" >/dev/null 2>&1 || m9_rc=$?
if [ "$m9_rc" -eq 3 ]; then
  echo "FAIL: Mutant M9 survived (mixed NVIDIA renderD128 + unbound Intel still exited 3)" >&2
  exit 1
fi
KILLED=$((KILLED + 1))

echo "PASS [7/7]: Rule 24 mutants $KILLED/9 KILLED"
echo "OMEGA_VENDORS_HOST_GATE: PASS units=9 targets=a64linux,x86linux inspector=9/9_CLEAN collisions=0 mutants=$KILLED/9 scope=HOST_VERIFIED hardware=NOT_RUN"
