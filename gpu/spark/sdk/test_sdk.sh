#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gpu/spark/sdk/test_sdk.sh: Host-only verification suite for all 6 Pure Seeded OM-2
# Spark CUDA toolkit library units (0 GPU device opens, 0 hardware writes).
# Verifies:
#   [1/8] Static invariants (no bare om2, no fn main, <=5 params / <=6 ABI slots,
#         0 negative-copy hits, omega-inspector --strict CLEAN on 6/6, 0 symbol collisions)
#   [2/8] Cross-target compilation (a64linux, x86linux, a64macos) of raw omc-uni units
#   [3/8] cubin_inspect.om round-trip on M7 SM121/SM86 cubins & fatbin + 8 hostile refusals
#   [4/8] sm103_emit.om bit-exact parity vs sm103_enc.om + nop_probe + 4 unknown-op refusals
#   [5/8] gpu_doctor_lib.om strictly read-only host check + synthetic Mode A / Mode B tests
#   [6/8] spark_blas.om compile + BF16/NVFP4/SplitK/Ternary emit + bit-exact parity + audit
#   [7/8] spark_dnn.om compile + FA2/RMSNorm+MLP emit + bit-exact parity + audit
#   [8/8] spark_math.om (driver spark-all 4-unit composition) + XORWOW + Blelloch scan +
#         replayable GPU Graph + 128B Blackwell TMA + Rule 24 mutation self-check (9/9 killed)

set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)"
SDK="$ROOT/gpu/spark/sdk"
OMC="$ROOT/seed/out/omc"

if [ ! -x "$OMC" ]; then
  echo "FAIL: missing executable compiler at $OMC" >&2
  exit 1
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/spark-sdk-test.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

SDK_FILES="
$SDK/cubin_inspect.om
$SDK/sm103_emit.om
$SDK/gpu_doctor_lib.om
$SDK/spark_blas.om
$SDK/spark_dnn.om
$SDK/spark_math.om
"

# Resolve M7 spark_nvrm_rt.om and cubin_pack.om (from disk if merged, else pinned M7 commit).
if [ -f "$ROOT/gpu/spark/spark_nvrm_rt.om" ]; then
  SPARK_RT="$ROOT/gpu/spark/spark_nvrm_rt.om"
else
  git -C "$ROOT" show 6aae7ee96ea10c9f7cfda033fd8ab7219dbbbe8b:gpu/spark/spark_nvrm_rt.om > "$TMP/spark_nvrm_rt.om"
  SPARK_RT="$TMP/spark_nvrm_rt.om"
fi

if [ -f "$ROOT/gpu/spark/cubin_pack.om" ]; then
  CUBIN_PACK="$ROOT/gpu/spark/cubin_pack.om"
else
  git -C "$ROOT" show 6aae7ee96ea10c9f7cfda033fd8ab7219dbbbe8b:gpu/spark/cubin_pack.om > "$TMP/cubin_pack.om"
  CUBIN_PACK="$TMP/cubin_pack.om"
fi

echo "=== [1/8] Static invariants, positive copy, omega-inspector --strict, symbol collisions ==="

# 1a. Negative-definition slogan check across all files in gpu/spark/sdk/ (0 hits).
if grep -inE 'zero[- ](cuda|c(\+\+)?|python|gcc|llvm|rust|rocm|libc|pytorch|vulkan)' "$SDK"/*; then
  echo "FAIL: forbidden negative-definition copy found in gpu/spark/sdk/" >&2
  exit 1
fi
echo "PASS [1a]: 0 negative-definition copy hits across gpu/spark/sdk/*"

# 1b. Read-only static audit on gpu_doctor_lib.om (no ioctl/mapwrite/O_RDWR words).
if grep -nE '\b(devctl|uvmctl|mapwrite|mapset|mapget)\b' "$SDK/gpu_doctor_lib.om"; then
  echo "FAIL: forbidden hardware-access word in gpu_doctor_lib.om" >&2
  exit 1
fi
echo "PASS [1b]: gpu_doctor_lib.om static read-only check clean"

# 1c. omega-inspector scan --strict on all 6 units.
INSPECTOR=""
if command -v omega-inspector >/dev/null 2>&1; then
  INSPECTOR="$(command -v omega-inspector)"
elif [ -x "$HOME/.local/bin/omega-inspector" ]; then
  INSPECTOR="$HOME/.local/bin/omega-inspector"
fi
if [ -z "$INSPECTOR" ]; then
  echo "FAIL: omega-inspector binary not found" >&2
  exit 1
fi
for f in $SDK_FILES; do
  jout="$("$INSPECTOR" scan "$f" --strict --json)"
  case "$jout" in
    *'"verdict":"CLEAN"'*) ;;
    *)
      echo "FAIL: omega-inspector --strict failed on $f: $jout" >&2
      exit 1
      ;;
  esac
done
echo "PASS [1c]: omega-inspector --strict CLEAN on 6/6 files"

# 1d. Library hygiene (no bare om2, no fn main, <=5 params, <=6 ABI slots) + 0 symbol collisions.
awk '
  function fail(msg) { print "FAIL: " msg > "/dev/stderr"; errs++ }
  BEGIN {
    errs = 0
  }
  FILENAME != prev_file {
    prev_file = FILENAME
    is_sdk = (index(FILENAME, "/gpu/spark/sdk/") > 0)
  }
  {
    line = $0
    sub(/^[ \t]+/, "", line)
    if (is_sdk && line == "om2") {
      fail("bare om2 header in " FILENAME ":" FNR)
    }
    if (line ~ /^(export[ \t]+)?(fn|global|const|text|struct)[ \t]+[A-Za-z0-9_]+/) {
      n = split(line, tok, /[ \t]+/)
      off = 1
      if (tok[1] == "export") off = 2
      kind = tok[off]
      name = tok[off + 1]
      if (is_sdk) {
        if (kind == "fn" && name == "main") {
          fail("fn main forbidden in library unit " FILENAME ":" FNR)
        }
        if (kind == "fn") {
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
                if (i < ti && tok[i] == "*") {
                  slots += 2; i++
                } else {
                  slots += 1; i++
                }
              } else {
                slots += 1; i++
              }
            }
            if (pcount > 5 || slots > 6) {
              fail(FILENAME ":" FNR " fn " name " has " pcount " params (" slots " ABI slots; max 5 params / 6 slots)")
            }
          }
        }
        if (name in sdk_sym) {
          fail("duplicate SDK symbol " name " in " sdk_sym[name] " and " FILENAME)
        }
        sdk_sym[name] = FILENAME
      } else {
        base_sym[name] = FILENAME
      }
    }
  }
  END {
    for (name in sdk_sym) {
      if (name in base_sym) {
        fail("symbol collision " name ": " sdk_sym[name] " vs " base_sym[name])
      }
    }
    if (errs > 0) exit 1
    c_sdk = 0; for (k in sdk_sym) c_sdk++
    c_base = 0; for (k in base_sym) c_base++
    printf "PASS [1d]: %d SDK symbols checked vs %d omc-uni+M7 symbols (0 collisions, <=5 params)\n", c_sdk, c_base
  }
' $(
  # All non-SDK units from omc-uni.units
  awk '$1 == "raw" || $1 == "tile-unit" || $1 == "omgc-core" || $1 == "omc-host" || $1 == "omc-core" { print $2 }' "$ROOT/seed/omc/uni/omc-uni.units" | while IFS= read -r rel; do
    case "$rel" in
      gpu/spark/sdk/*) continue ;;
    esac
    if [ -f "$ROOT/$rel" ]; then
      printf '%s\n' "$ROOT/$rel"
    fi
  done
  # M7 gpu/spark units (from disk or git)
  for m7 in spark_nvrm_rt.om sm121_disasm.om cubin_pack.om bw_enc_sm121_v2.om; do
    if [ -f "$ROOT/gpu/spark/$m7" ]; then
      printf '%s\n' "$ROOT/gpu/spark/$m7"
    else
      git -C "$ROOT" show "6aae7ee96ea10c9f7cfda033fd8ab7219dbbbe8b:gpu/spark/$m7" > "$TMP/m7_$m7"
      printf '%s\n' "$TMP/m7_$m7"
    fi
  done
  for f in $SDK_FILES; do
    printf '%s\n' "$f"
  done
)

echo "=== [2/8] Cross-target compile (a64linux, x86linux, a64macos) ==="
for tgt in "" "--target x86linux" "--target a64macos"; do
  {
    printf 'om2\n'
    cat "$SDK/cubin_inspect.om"
    cat "$SDK/sm103_emit.om"
    cat "$SDK/gpu_doctor_lib.om"
    printf 'fn main to int\n  ret 0\nend\n'
  } | "$OMC" $tgt > "$TMP/raw_check.bin"
  if [ ! -s "$TMP/raw_check.bin" ]; then
    echo "FAIL: empty binary for raw SDK units on ${tgt:-a64linux}" >&2
    exit 1
  fi
done
echo "PASS [2/8]: cubin_inspect + sm103_emit + gpu_doctor_lib compile cleanly on a64linux, x86linux, a64macos"

echo "=== [3/8] cubin_inspect.om round-trip (SM121/SM86 cubins + fatbin) & 8 hostile refusals ==="
# Helper binary: pack M7 SM121 cubin (case 0: vecadd, case 1: flash_attn w/ smem, case 2: SM86, case 3: fatbin wrapping SM121)
cat > "$TMP/make_cubin.om" << 'EOF_MKCB'
text mk_nm_vec "vecadd"
text mk_nm_fa "flash_attn"
global mk_fb uchar 65536

fn mk_p16 off ulong v ulong to void
  put mk_fb off uchar and v 255
  put mk_fb add off 1 uchar and shr v 8 255
end

fn mk_p32 off ulong v ulong to void
  mk_p16 off v
  mk_p16 add off 2 shr v 16
end

fn mk_p64 off ulong v ulong to void
  mk_p32 off v
  mk_p32 add off 4 shr v 32
end

fn mk_build_sm86 sass view uchar * to ulong
  for i ulong 104
    put cb_meta i 0
  end
  for i ulong 4
    put cb_err i 0
  end
  rc = cb_set_name mk_nm_vec len mk_nm_vec
  if ne rc 0
    ret 0
  end
  put cb_meta 0 len mk_nm_vec
  put cb_meta 1 512
  put cb_meta 2 2
  put cb_meta 3 368
  put cb_meta 4 24
  put cb_meta 5 1024
  put cb_meta 6 86
  put cb_meta 8 352
  put cb_meta 9 8
  put cb_meta 10 1
  put cb_meta 11 360
  put cb_meta 12 8
  put cb_meta 13 1
  if ne cb_chk 0
    ret 0
  end
  cb_compute_layout
  tot = get cb_lay 13
  cb_zero_out tot
  cb_copy_text sass 512
  cb_write_sections 512
  put cb_out_len 0 tot
  ret tot
end

fn main to int
  ab = new uchar 16 0
  sass = new uchar 512 0
  mode = ulong 0
  if ge argcnt 2
    an = argread 1 ab 0 16
    if gt an 0
      mode = ulong sub get ab 0 48
    end
  end
  note Fill 512B SASS with valid SM121 EXIT + BRA + NOP
  put sass 0 77
  put sass 1 121
  if eq mode 2
    tot86 = mk_build_sm86 view sass
    if eq tot86 0
      ret 10
    end
    w86 = write 1 cb_out 0 tot86
    if ne w86 long tot86
      ret 11
    end
    ret 0
  end
  if eq mode 1
    r1 = cb_set_name mk_nm_fa len mk_nm_fa
    cb_set_cfg 64 4096 5
  else
    r0 = cb_set_name mk_nm_vec len mk_nm_vec
    cb_set_cfg 16 0 3
  end
  rc = cb_pack_sm121 view sass 512
  if ne rc 0
    ret 12
  end
  tot = get cb_out_len 0
  if eq mode 3
    note Wrap cubin in 0xba55ed50 uncompressed fatbin: 16B outer hdr + 64B entry hdr + cubin
    for z ulong 80
      put mk_fb z 0
    end
    mk_p32 0 3126209872
    mk_p16 4 1
    mk_p16 6 16
    mk_p64 8 add 64 tot
    mk_p16 16 2
    mk_p32 20 64
    mk_p64 24 tot
    mk_p32 36 0
    mk_p32 44 121
    for i ulong tot bound 65536
      put mk_fb add 80 i get cb_out i
    end
    ftot = add 80 tot
    wf = write 1 mk_fb 0 ftot
    if ne wf long ftot
      ret 13
    end
    ret 0
  end
  w = write 1 cb_out 0 tot
  if ne w long tot
    ret 14
  end
  ret 0
end
EOF_MKCB

{ printf 'om2\n'; cat "$CUBIN_PACK"; cat "$TMP/make_cubin.om"; } | "$OMC" > "$TMP/make_cubin"
chmod +x "$TMP/make_cubin"
"$TMP/make_cubin" 0 > "$TMP/vecadd_sm121.cubin"
"$TMP/make_cubin" 1 > "$TMP/fa_sm121.cubin"
"$TMP/make_cubin" 2 > "$TMP/vecadd_sm86.cubin"
"$TMP/make_cubin" 3 > "$TMP/vecadd_sm121.fatbin"

# Build cubin_inspect test CLI
cat > "$TMP/ci_cli.om" << 'EOF_CICLI'
fn main to int
  buf = new uchar 4096 0
  tot = ulong 0
  while true bound 16384
    got = read 0 buf 0 4096
    if lt got 0
      ret 2
    end
    if eq got 0
      break
    end
    ci_ens_in add tot ulong got
    for i ulong ulong got bound 4096
      put ci_in add tot i get buf i
    end
    tot = add tot ulong got
  end
  put ci_in_len 0 tot
  ret ci_inspect_in
end
EOF_CICLI

build_ci_cli() {
  src="$1"
  out="$2"
  { printf 'om2\n'; cat "$src"; cat "$TMP/ci_cli.om"; } | "$OMC" > "$out"
  chmod +x "$out"
}

run_ci_tests() {
  bin="$1"
  # Positive case 1: SM121 vecadd cubin
  "$bin" < "$TMP/vecadd_sm121.cubin" > "$TMP/ci_out0.txt" 2> "$TMP/ci_err0.txt" || return 1
  grep -q '^format: cubin (ELF64 EM_CUDA)$' "$TMP/ci_out0.txt" || return 1
  grep -q '^target: sm_121$' "$TMP/ci_out0.txt" || return 1
  grep -q '^sections: 12$' "$TMP/ci_out0.txt" || return 1
  grep -q '^  kernel: vecadd$' "$TMP/ci_out0.txt" || return 1
  grep -q '^    text_bytes: 512$' "$TMP/ci_out0.txt" || return 1
  grep -q '^    gpr_count: 16$' "$TMP/ci_out0.txt" || return 1
  grep -q '^    smem_bytes: 0$' "$TMP/ci_out0.txt" || return 1
  grep -q '^    params: 3$' "$TMP/ci_out0.txt" || return 1
  grep -q '^      param\[0\]: offset=896 size=8$' "$TMP/ci_out0.txt" || return 1
  grep -q '^      param\[2\]: offset=912 size=8$' "$TMP/ci_out0.txt" || return 1
  grep -q '^\.note\.nv\.tkinfo: present (120 bytes)$' "$TMP/ci_out0.txt" || return 1

  # Positive case 2: SM121 flash_attn cubin with 4096 SMEM, 64 GPRs, 5 params
  "$bin" < "$TMP/fa_sm121.cubin" > "$TMP/ci_out1.txt" 2> "$TMP/ci_err1.txt" || return 1
  grep -q '^  kernel: flash_attn$' "$TMP/ci_out1.txt" || return 1
  grep -q '^    gpr_count: 64$' "$TMP/ci_out1.txt" || return 1
  grep -q '^    smem_bytes: 4096$' "$TMP/ci_out1.txt" || return 1
  grep -q '^    params: 5$' "$TMP/ci_out1.txt" || return 1
  grep -q '^      param\[4\]: offset=928 size=8$' "$TMP/ci_out1.txt" || return 1

  # Positive case 3: SM86 cubin (no tkinfo, param_base 352)
  "$bin" < "$TMP/vecadd_sm86.cubin" > "$TMP/ci_out2.txt" 2> "$TMP/ci_err2.txt" || return 1
  grep -q '^target: sm_86$' "$TMP/ci_out2.txt" || return 1
  grep -q '^    gpr_count: 24$' "$TMP/ci_out2.txt" || return 1
  grep -q '^    smem_bytes: 1024$' "$TMP/ci_out2.txt" || return 1
  grep -q '^    param_base: 352$' "$TMP/ci_out2.txt" || return 1
  grep -q '^\.note\.nv\.tkinfo: absent$' "$TMP/ci_out2.txt" || return 1

  # Positive case 4: 0xba55ed50 fatbin wrapping SM121 cubin
  "$bin" < "$TMP/vecadd_sm121.fatbin" > "$TMP/ci_out3.txt" 2> "$TMP/ci_err3.txt" || return 1
  grep -q '^format: fatbin (0xba55ed50 -> ELF64 EM_CUDA)$' "$TMP/ci_out3.txt" || return 1
  grep -q '^target: sm_121$' "$TMP/ci_out3.txt" || return 1
  grep -q '^  kernel: vecadd$' "$TMP/ci_out3.txt" || return 1
  grep -q '^\.note\.nv\.tkinfo: present (120 bytes)$' "$TMP/ci_out3.txt" || return 1

  # Hostile negative controls (all must exit rc=2 with empty stdout)
  : > "$TMP/bad_empty.bin"
  head -c 32 "$TMP/vecadd_sm121.cubin" > "$TMP/bad_trunc_hdr.bin"
  printf '\xde\xad\xbe\xef' > "$TMP/bad_magic.bin"
  head -c 128 "$TMP/vecadd_sm121.cubin" >> "$TMP/bad_magic.bin"
  # Non-EM_CUDA ELF64: mutate e_machine byte 18 from 190 (0xbe) to 183 (0xb7)
  cp "$TMP/vecadd_sm121.cubin" "$TMP/bad_machine.bin"
  printf '\xb7' | dd of="$TMP/bad_machine.bin" bs=1 seek=18 count=1 conv=notrunc 2>/dev/null
  # Truncated cubin (chop off last 64 bytes)
  sz="$(wc -c < "$TMP/vecadd_sm121.cubin")"
  head -c $((sz - 64)) "$TMP/vecadd_sm121.cubin" > "$TMP/bad_trunc_body.bin"
  # Truncated fatbin
  head -c 120 "$TMP/vecadd_sm121.fatbin" > "$TMP/bad_trunc_fat.bin"
  # Fatbin wrapping non-EM_CUDA ELF
  cp "$TMP/vecadd_sm121.fatbin" "$TMP/bad_fat_machine.bin"
  printf '\xb7' | dd of="$TMP/bad_fat_machine.bin" bs=1 seek=98 count=1 conv=notrunc 2>/dev/null
  # ELFCLASS32 instead of ELFCLASS64
  cp "$TMP/vecadd_sm121.cubin" "$TMP/bad_elf32.bin"
  printf '\x01' | dd of="$TMP/bad_elf32.bin" bs=1 seek=4 count=1 conv=notrunc 2>/dev/null

  for bad in bad_empty.bin bad_trunc_hdr.bin bad_magic.bin bad_machine.bin bad_trunc_body.bin bad_trunc_fat.bin bad_fat_machine.bin bad_elf32.bin; do
    set +e
    "$bin" < "$TMP/$bad" > "$TMP/bad.out" 2> "$TMP/bad.err"
    brc=$?
    set -e
    if [ "$brc" -ne 2 ]; then
      echo "FAIL: cubin_inspect expected rc=2 on $bad, got $brc" >&2
      return 1
    fi
    if [ -s "$TMP/bad.out" ]; then
      echo "FAIL: cubin_inspect leaked stdout on hostile input $bad" >&2
      return 1
    fi
  done
}

build_ci_cli "$SDK/cubin_inspect.om" "$TMP/ci_cli"
run_ci_tests "$TMP/ci_cli"
echo "PASS [3/8]: cubin_inspect.om verified on SM121/SM86 cubins, 0xba55ed50 fatbin, and 8/8 hostile refusals (rc=2)"

echo "=== [4/8] sm103_emit.om bit-exact parity vs sm103_enc.om + nop_probe + refusals ==="
cat > "$TMP/test_sm103.om" << 'EOF_S103'
text ts_vec "vecadd_sm103"
text ts_nop "nop_probe"
text ts_gem "gemm_bf16_sm103"
text ts_cpy "hbm3e_copy_sm103"
text ts_bad1 "unknown_kernel_sm103"
text ts_bad2 "vecadd_sm10"

fn cmp_ref ref_len ulong to int
  if ne get s103_out_len 0 ref_len
    ret 1
  end
  if ne rem ref_len 16 0
    ret 2
  end
  for i ulong ref_len bound 16384
    if ne get s103_out i get sm103_code i
      ret 3
    end
  end
  ret 0
end

fn main to int
  if ne s103_emit_op ts_vec len ts_vec 0
    ret 10
  end
  r0 = sm103_emit_vecadd
  if ne cmp_ref r0 0
    ret 11
  end

  if ne s103_emit_op ts_gem len ts_gem 0
    ret 12
  end
  r1 = sm103_emit_bf16_gemm
  if ne cmp_ref r1 0
    ret 13
  end

  if ne s103_emit_op ts_cpy len ts_cpy 0
    ret 14
  end
  r2 = sm103_emit_hbm3e_copy
  if ne cmp_ref r2 0
    ret 15
  end

  if ne s103_emit_op ts_nop len ts_nop 0
    ret 16
  end
  nl = get s103_out_len 0
  if or ne nl 512 ne rem nl 16 0
    ret 17
  end
  note Verify SM103 EXIT low bytes 0x4d, 0x79
  if or ne get s103_out 0 77 ne get s103_out 1 121
    ret 18
  end

  note Unknown / empty / over-length op refusals
  if eq s103_emit_op ts_bad1 len ts_bad1 0
    ret 20
  end
  if ne get s103_out_len 0 0
    ret 21
  end
  if eq s103_emit_op ts_bad2 len ts_bad2 0
    ret 22
  end
  if eq s103_emit_op ts_vec 0 0
    ret 23
  end
  if eq s103_emit_op ts_vec 99 0
    ret 24
  end
  ret 0
end
EOF_S103

build_sm103_test() {
  src="$1"
  out="$2"
  {
    printf 'om2\n'
    cat "$ROOT/gpu/nvidia/blackwell/sm103_enc.om"
    cat "$src"
    cat "$TMP/test_sm103.om"
  } | "$OMC" > "$out"
  chmod +x "$out"
}

build_sm103_test "$SDK/sm103_emit.om" "$TMP/test_sm103"
"$TMP/test_sm103"
echo "PASS [4/8]: sm103_emit.om bit-exact parity (vecadd/gemm_bf16/hbm3e_copy) + nop_probe + 4/4 refusals"

echo "=== [5/8] gpu_doctor_lib.om read-only host check + synthetic Mode A / Mode B tests ==="
cat > "$TMP/gdoc_cli.om" << 'EOF_GDOC'
fn main to int
  rb = new uchar 1024 0
  if ge argcnt 2
    rn = argread 1 rb 0 1024
    if gt rn 0
      gdoc_set_root view rb ulong rn
    end
  end
  ret gdoc_run
end
EOF_GDOC

build_gdoc_cli() {
  src="$1"
  out="$2"
  { printf 'om2\n'; cat "$src"; cat "$TMP/gdoc_cli.om"; } | "$OMC" > "$out"
  chmod +x "$out"
}

run_gdoc_tests() {
  bin="$1"
  # Real host check (strictly read-only, 0 GPU open)
  "$bin" > "$TMP/gdoc_host.txt" || return 1
  grep -q '^Omega Spark GPU Doctor (Pure Seeded OM-2, read-only host check)$' "$TMP/gdoc_host.txt" || return 1
  grep -q '^mode_a (NVRM->GSP):$' "$TMP/gdoc_host.txt" || return 1
  grep -q '^mode_b (VFIO->GSP):$' "$TMP/gdoc_host.txt" || return 1
  grep -q '/dev/nvidiactl:' "$TMP/gdoc_host.txt" || return 1
  grep -q '/dev/nvidia0:' "$TMP/gdoc_host.txt" || return 1
  grep -q '/dev/nvidia-uvm:' "$TMP/gdoc_host.txt" || return 1
  grep -q '/dev/vfio/vfio:' "$TMP/gdoc_host.txt" || return 1
  grep -q '/dev/vfio/20:' "$TMP/gdoc_host.txt" || return 1
  grep -q '/sys/bus/pci/devices/000f:01:00.0/vendor:' "$TMP/gdoc_host.txt" || return 1
  grep -q '/sys/bus/pci/devices/000f:01:00.0/reset_method:' "$TMP/gdoc_host.txt" || return 1
  grep -q '/sys/firmware/acpi/tables/IORT:' "$TMP/gdoc_host.txt" || return 1
  grep -q '^access: strictly read-only (0 hardware writes, 0 GPU driver opens)$' "$TMP/gdoc_host.txt" || return 1

  # Synthetic Mode B ready root
  mkdir -p "$TMP/fake_mb/dev/vfio" \
           "$TMP/fake_mb/sys/bus/pci/devices/000f:01:00.0" \
           "$TMP/fake_mb/sys/firmware/acpi/tables" \
           "$TMP/fake_mb/proc/sys/kernel" || return 1
  : > "$TMP/fake_mb/dev/vfio/vfio" || return 1
  : > "$TMP/fake_mb/dev/vfio/20" || return 1
  printf '0x10de\n' > "$TMP/fake_mb/sys/bus/pci/devices/000f:01:00.0/vendor" || return 1
  printf '0x2e12\n' > "$TMP/fake_mb/sys/bus/pci/devices/000f:01:00.0/device" || return 1
  printf 'bus\n' > "$TMP/fake_mb/sys/bus/pci/devices/000f:01:00.0/reset_method" || return 1
  printf 'IORT' > "$TMP/fake_mb/sys/firmware/acpi/tables/IORT" || return 1
  printf 'Linux\n' > "$TMP/fake_mb/proc/sys/kernel/ostype" || return 1
  printf '6.11.0-spark\n' > "$TMP/fake_mb/proc/sys/kernel/osrelease" || return 1
  "$bin" "$TMP/fake_mb" > "$TMP/gdoc_mb.txt" || return 1
  grep -q '0x10de (NVIDIA 0x10de)' "$TMP/gdoc_mb.txt" || return 1
  grep -q '0x2e12 (Blackwell GB10)' "$TMP/gdoc_mb.txt" || return 1
  grep -q 'status: READY (VFIO container + group 20 + NVIDIA PCI fabric present)' "$TMP/gdoc_mb.txt" || return 1
  grep -q 'status: STANDBY (NVRM device nodes not all present)' "$TMP/gdoc_mb.txt" || return 1

  # Synthetic empty root
  mkdir -p "$TMP/fake_empty" || return 1
  "$bin" "$TMP/fake_empty" > "$TMP/gdoc_empty.txt" || return 1
  grep -q 'status: UNAVAILABLE (VFIO/PCI fabric not detected on this host)' "$TMP/gdoc_empty.txt" || return 1
}

build_gdoc_cli "$SDK/gpu_doctor_lib.om" "$TMP/gdoc_cli"
run_gdoc_tests "$TMP/gdoc_cli"
echo "PASS [5/8]: gpu_doctor_lib.om read-only host check + synthetic Mode A / Mode B transitions verified"

echo "=== [6/8] spark_blas.om compile, emit, bit-exact parity vs om/gpu/blas/, audit & controls ==="
cat > "$TMP/test_blas.om" << 'EOF_BLAS'
fn main to int
  buf = new uchar 16384 0
  tiny = new uchar 64 0

  note 1. BF16 128x128 HMMA.16816 GEMM emit + audit + bit-exact parity vs om/gpu/blas/gemm_128x128_bf16.om
  nb1 = spark_blas_emit_bf16_gemm buf
  if or eq nb1 0 ne rem nb1 16 0
    ret 10
  end
  if ne sblas_audit_slot 0 1 0
    ret 11
  end
  if lt get sblas_aud 5 16
    ret 12
  end
  if ne get sblas_aud 6 0
    ret 13
  end
  ref1 = blas_emit_bf16_128x128 0 BLAS_MODE_FWD BLAS_EPI_NONE
  if ne nb1 ref1
    ret 14
  end
  for i ulong nb1 bound 16384
    if ne get buf i get v2_code i
      ret 15
    end
  end

  note 2. NVFP4 128x128 OMMA.SF.16864 GEMM emit + audit + bit-exact parity vs om/gpu/blas/gemm_128x128_nvfp4.om
  nb2 = spark_blas_emit_nvfp4_gemm buf
  if or eq nb2 0 ne rem nb2 16 0
    ret 20
  end
  if ne sblas_audit_slot 1 1 0
    ret 21
  end
  if lt get sblas_aud 4 16
    ret 22
  end
  if ne get sblas_aud 6 0
    ret 23
  end
  ref2 = blas_emit_nvfp4_128x128 1 BN4_MODE_FWD BN4_EPI_NONE
  if ne nb2 ref2
    ret 24
  end
  for j ulong nb2 bound 16384
    if ne get buf j get v2_code add V2_SLOT_BYTES j
      ret 25
    end
  end

  note 3. Split-K reducer + 1.58-bit Ternary L2 GEMM emit + audit
  nb3 = sblas_emit_splitk_reduce 4
  if or eq nb3 0 ne sblas_audit_slot 4 1 0
    ret 30
  end
  nb4 = sblas_emit_ternary_l2_128 5
  if or eq nb4 0 ne sblas_audit_slot 5 1 0
    ret 31
  end

  note 4. Negative controls: undersized buffer refusal + L2_EL strip + FP atomic injection
  if ne spark_blas_emit_bf16_gemm tiny 0
    ret 40
  end
  if ne spark_blas_emit_nvfp4_gemm tiny 0
    ret 41
  end
  hits = sblas_mutant_strip_el 4
  if eq hits 0
    ret 42
  end
  if eq and sblas_audit_slot 4 1 16 0
    ret 43
  end
  sblas_mutant_inject_fp_atomic 5 0
  if eq and sblas_audit_slot 5 0 4 0
    ret 44
  end
  ret 0
end
EOF_BLAS

build_blas_test() {
  src="$1"
  out="$2"
  {
    printf 'om2\n'
    cat "$SPARK_RT"
    cat "$ROOT/gpu/tile/sm121/bw_enc_sm121_v2.om"
    cat "$ROOT/om/gpu/blas/gemm_128x128_bf16.om"
    cat "$ROOT/om/gpu/blas/gemm_128x128_nvfp4.om"
    cat "$src"
    cat "$TMP/test_blas.om"
  } | "$OMC" > "$out"
  chmod +x "$out"
}

build_blas_test "$SDK/spark_blas.om" "$TMP/test_blas"
"$TMP/test_blas"
echo "PASS [6/8]: spark_blas.om bit-exact parity (BF16 HMMA + NVFP4 OMMA) + SplitK/Ternary + audit/controls"

echo "=== [7/8] spark_dnn.om compile, emit, bit-exact parity vs om/gpu/dnn/, audit & controls ==="
cat > "$TMP/test_dnn.om" << 'EOF_DNN'
fn main to int
  buf = new uchar 16384 0
  tiny = new uchar 64 0

  note 1. FlashAttention-2 HMMA.16816 emit + audit + bit-exact parity vs om/gpu/dnn/fa2_hmma_train.om
  nb1 = spark_dnn_emit_fa2 buf
  if or eq nb1 0 ne rem nb1 16 0
    ret 10
  end
  if ne sblas_audit_slot 2 1 0
    ret 11
  end
  if eq get sblas_aud 5 0
    ret 12
  end
  ref1 = dnn_emit_fa2_fwd 2 64
  if ne nb1 ref1
    ret 13
  end
  for i ulong nb1 bound 16384
    if ne get buf i get v2_code add mul 2 V2_SLOT_BYTES i
      ret 14
    end
  end

  note 2. Fused RMSNorm+MLP emit + audit + bit-exact parity vs om/gpu/dnn/fused_norm_mlp.om
  nb2 = spark_dnn_emit_norm_mlp buf
  if or eq nb2 0 ne rem nb2 16 0
    ret 20
  end
  if ne sblas_audit_slot 3 1 0
    ret 21
  end
  if eq get sblas_aud 5 0
    ret 22
  end
  ref2 = dnn_emit_mlp_rev_fwd 3 0 0
  if ne nb2 ref2
    ret 23
  end
  for j ulong nb2 bound 16384
    if ne get buf j get v2_code add mul 3 V2_SLOT_BYTES j
      ret 24
    end
  end

  note 3. Additional DNN kernels (FA2 backward, FA2 dQ reduce, RMSNorm+QKV, Rev backward NVFP4+Q32)
  if or eq sdnn_emit_fa2_bwd 6 64 0 ne sblas_audit_slot 6 1 0
    ret 30
  end
  if or eq sdnn_emit_fa2_dq_reduce 7 64 0 ne sblas_audit_slot 7 0 0
    ret 31
  end
  if or eq sdnn_emit_rmsnorm_qkv 8 0 0 ne sblas_audit_slot 8 1 0
    ret 32
  end
  if or eq sdnn_emit_rev_bwd_step 9 1 1 0 ne sblas_audit_slot 9 1 0
    ret 33
  end

  note 4. Fail-closed controls: invalid head_dim + tiny buffer refusal
  if ne sdnn_emit_fa2_fwd 10 48 0
    ret 40
  end
  if ne sdnn_emit_fa2_bwd 10 48 0
    ret 41
  end
  if ne sdnn_emit_fa2_dq_reduce 10 96 0
    ret 42
  end
  if ne spark_dnn_emit_fa2 tiny 0
    ret 43
  end
  if ne spark_dnn_emit_norm_mlp tiny 0
    ret 44
  end
  ret 0
end
EOF_DNN

build_dnn_test() {
  src="$1"
  out="$2"
  {
    printf 'om2\n'
    cat "$SPARK_RT"
    cat "$ROOT/gpu/tile/sm121/bw_enc_sm121_v2.om"
    cat "$ROOT/om/gpu/dnn/fa2_hmma_train.om"
    cat "$ROOT/om/gpu/dnn/fused_norm_mlp.om"
    cat "$SDK/spark_blas.om"
    cat "$src"
    cat "$TMP/test_dnn.om"
  } | "$OMC" > "$out"
  chmod +x "$out"
}

build_dnn_test "$SDK/spark_dnn.om" "$TMP/test_dnn"
"$TMP/test_dnn"
echo "PASS [7/8]: spark_dnn.om bit-exact parity (FA2 HMMA + RMSNorm+MLP) + 4 training kernels + controls"

echo "=== [8/8] spark_math.om (driver spark-all 4-unit composition) + XORWOW + Scan + Graph + TMA + Rule 24 mutants ==="
cat > "$TMP/test_math.om" << 'EOF_MATH'
fn test_xorwow to int
  smath_xorwow_init
  if ne smath_xorwow_step 246875399
    ret 1
  end
  if ne smath_xorwow_step 3690007200
    ret 2
  end
  if ne smath_xorwow_step 1264581005
    ret 3
  end
  if ne smath_xorwow_step 3906711041
    ret 4
  end
  if ne smath_xorwow_step 1866187943
    ret 5
  end
  if ne smath_xorwow_step 2481925219
    ret 6
  end
  if ne smath_xorwow_step 2464530826
    ret 7
  end
  if ne smath_xorwow_step 1604040631
    ret 8
  end
  if ne smath_xorwow_fold 246875399 xor ulong 246875399 shr ulong 246875399 16
    ret 9
  end
  smath_xorwow_seed 42
  a1 = smath_xorwow_next
  smath_xorwow_seed 42
  a2 = smath_xorwow_next
  if ne a1 a2
    ret 10
  end
  u32s = new uint 16 0
  if ne smath_xorwow_fill_u32 u32s 16 16
    ret 11
  end
  if ne smath_xorwow_fill_u32 u32s 17 0
    ret 12
  end
  ret 0
end

fn test_scan to int
  src = new ulong 64 0
  ex = new ulong 64 0
  inc = new ulong 64 0
  ble = new ulong 64 0
  for i ulong 64
    v = add mul i 3 1
    put src i v
    put ble i v
  end
  t1 = smath_scan_excl_u64 src ex 64
  t2 = smath_scan_incl_u64 src inc 64
  t3 = smath_scan_blelloch_u64 ble 64
  t4 = smath_reduce_sum_u64 src 64
  if or ne t1 t2 or ne t1 t3 ne t1 t4
    ret 20
  end
  for i ulong 64
    if ne get ex i get ble i
      ret 21
    end
    if ne add get ex i get src i get inc i
      ret 22
    end
  end
  note Power-of-2 negative control: n=6 must fail closed
  z = smath_scan_blelloch_u64 ble 6
  if eq smath_last_err 0
    ret 23
  end
  s32 = new uint 8 0
  d32 = new uint 8 0
  for k ulong 8
    put s32 k uint add k 1
  end
  if ne smath_scan_excl_u32 s32 d32 8 36
    ret 24
  end
  if ne get d32 7 28
    ret 25
  end
  ret 0
end

fn test_graph to int
  if not spark_graph_begin
    ret 30
  end
  if spark_graph_end
    ret 31
  end
  spark_graph_node_grid 4 1 1 256
  spark_graph_node_cfg 64 4096
  spark_graph_node_arg_reset
  if not spark_graph_node_arg_ptr 4096
    ret 32
  end
  if not spark_graph_node_arg 1024
    ret 33
  end
  if not spark_graph_add 101 0
    ret 34
  end
  spark_graph_node_grid 2 2 1 128
  spark_graph_node_cfg 32 0
  if not spark_graph_add 102 512
    ret 35
  end
  note Negative control: misaligned code_off refused
  if spark_graph_add 103 8
    ret 36
  end
  note Negative control: invalid bx > 1024 refused
  spark_graph_node_grid 1 1 1 2048
  if spark_graph_add 104 1024
    ret 37
  end
  if ne spark_graph_count 2
    ret 38
  end
  if not spark_graph_end
    ret 39
  end
  note Replay with GPU closed fails closed cleanly (0 GPU open)
  if spark_graph_replay 5000000000
    ret 40
  end
  if spark_graph_replay 0
    ret 41
  end
  if ne spark_graph_replays 0
    ret 42
  end
  ret 0
end

fn test_tma to int
  d1 = new uchar 128 0
  d2 = new uchar 128 0
  tiny = new uchar 64 0
  raw = new uchar 136 0

  note 2D BF16 matrix: gaddr=0x100000, dtype=9, rank=2, swizzle=3 (128B), interleave=0
  smath_tma_reset
  smath_tma_set_hdr 1048576 9 2 3 0
  smath_tma_set_dim 0 4096 64 1
  smath_tma_set_dim 1 4096 128 1
  smath_tma_set_stride 0 8192
  if ne smath_tma_encode d1 0
    ret 50
  end

  note Build identical 136-byte raw struct matching synapse_qmd.om
  smath_p64 raw 0 1048576
  smath_p32 raw 8 9
  smath_p32 raw 12 2
  smath_p64 raw 16 4096
  smath_p64 raw 24 4096
  smath_p64 raw 56 8192
  smath_p32 raw 88 64
  smath_p32 raw 92 128
  smath_p32 raw 108 1
  smath_p32 raw 112 1
  smath_p32 raw 128 3
  smath_p32 raw 132 0
  if ne smath_tma_encode_raw raw d2 0
    ret 51
  end
  for i ulong 128
    if ne get d1 i get d2 i
      ret 52
    end
  end
  note Verify exact wire words: hdr = ((2-1)<<4) | 9 | (3<<8) = 16 + 9 + 768 = 793
  if ne smath_r64 d1 0 793
    ret 53
  end
  if ne smath_r64 d1 8 1048576
    ret 54
  end
  if ne smath_r32 d1 16 4096
    ret 55
  end
  if ne smath_r32 d1 20 4096
    ret 56
  end
  if ne smath_r32 d1 24 1
    ret 57
  end
  if ne smath_r32 d1 40 63
    ret 58
  end
  if ne smath_r32 d1 44 127
    ret 59
  end
  note stride0 >> 4 = 8192 >> 4 = 512
  if ne smath_r64 d1 64 512
    ret 60
  end
  if ne smath_r64 d1 72 0
    ret 61
  end

  note Fail-closed TMA controls: unaligned gaddr, null gaddr, bad rank, bad box_dim, unaligned stride, tiny dst
  smath_tma_set_hdr 1048584 9 2 3 0
  if eq smath_tma_encode d1 0
    ret 62
  end
  smath_tma_set_hdr 0 9 2 3 0
  if eq smath_tma_encode d1 0
    ret 63
  end
  smath_tma_set_hdr 1048576 9 6 3 0
  if eq smath_tma_encode d1 0
    ret 64
  end
  smath_tma_set_hdr 1048576 9 2 3 0
  smath_tma_set_dim 0 4096 257 1
  if eq smath_tma_encode d1 0
    ret 65
  end
  smath_tma_set_dim 0 4096 64 1
  smath_tma_set_stride 0 24
  if eq smath_tma_encode d1 0
    ret 66
  end
  smath_tma_set_stride 0 8192
  if eq smath_tma_encode tiny 0
    ret 67
  end

  note A-P1-05 accepted-boundary test (staged + raw): max wire-representable fields
  note gaddr=16, dtype=15, rank=5, swizzle=3, interleave=2, gdim=0xffffffff, bdim=256, estr=8
  smath_tma_reset
  smath_tma_set_hdr 16 15 5 3 2
  for bd_i ulong 5
    smath_tma_set_dim bd_i 4294967295 256 8
  end
  for bs_i ulong 4
    smath_tma_set_stride bs_i 16
  end
  if ne smath_tma_encode d1 0
    ret 72
  end
  note hdr = ((5-1)<<4) | 15 | (3<<8) | (2<<12) = 64 + 15 + 768 + 8192 = 9039
  if ne smath_r64 d1 0 9039
    ret 73
  end
  if ne smath_r32 d1 16 4294967295
    ret 74
  end
  note bx_w = ((8-1)<<24) | (256-1) = 117440767
  if ne smath_r32 d1 40 117440767
    ret 75
  end
  note Same boundary via raw 136-byte config must succeed and match bit-for-bit
  smath_p64 raw 0 16
  smath_p32 raw 8 15
  smath_p32 raw 12 5
  for rdi ulong 5
    smath_p64 raw add 16 mul rdi 8 4294967295
    smath_p32 raw add 88 mul rdi 4 256
    smath_p32 raw add 108 mul rdi 4 8
  end
  for rsi ulong 4
    smath_p64 raw add 56 mul rsi 8 16
  end
  smath_p32 raw 128 3
  smath_p32 raw 132 2
  if ne smath_tma_encode_raw raw d2 0
    ret 76
  end
  for bi ulong 128
    if ne get d1 bi get d2 bi
      ret 77
    end
  end

  note A-P1-05 first-unrepresentable-value refusals + sentinel dst preservation (no partial writes)
  for si ulong 128
    put d2 si uchar 165
  end
  note 1. global_dim = 0x100000000 (4294967296) staged + raw must fail closed
  smath_tma_set_dim 0 4294967296 64 1
  if eq smath_tma_encode d2 0
    ret 78
  end
  smath_p64 raw 16 4294967296
  if eq smath_tma_encode_raw raw d2 0
    ret 79
  end
  smath_p64 raw 16 4294967295
  note 2. dtype = 16 staged + raw must fail closed
  smath_tma_set_dim 0 4294967295 256 8
  smath_tma_set_hdr 16 16 5 3 2
  if eq smath_tma_encode d2 0
    ret 80
  end
  smath_p32 raw 8 16
  if eq smath_tma_encode_raw raw d2 0
    ret 81
  end
  smath_p32 raw 8 15
  note 3. swizzle = 4 staged + raw must fail closed
  smath_tma_set_hdr 16 15 5 4 2
  if eq smath_tma_encode d2 0
    ret 82
  end
  smath_p32 raw 128 4
  if eq smath_tma_encode_raw raw d2 0
    ret 83
  end
  smath_p32 raw 128 3
  note 4. interleave = 3 staged + raw must fail closed
  smath_tma_set_hdr 16 15 5 3 3
  if eq smath_tma_encode d2 0
    ret 84
  end
  smath_p32 raw 132 3
  if eq smath_tma_encode_raw raw d2 0
    ret 85
  end
  smath_p32 raw 132 2
  note 5. elem_stride = 9 staged + raw must fail closed
  smath_tma_set_hdr 16 15 5 3 2
  smath_tma_set_dim 0 4294967295 256 9
  if eq smath_tma_encode d2 0
    ret 86
  end
  smath_p32 raw 108 9
  if eq smath_tma_encode_raw raw d2 0
    ret 87
  end
  note Verify dst sentinel 0xa5 untouched across all 128 bytes after every refusal
  for sc ulong 128
    if ne get d2 sc 165
      ret 88
    end
  end
  ret 0
end

fn main to int
  r1 = test_xorwow
  if ne r1 0
    ret r1
  end
  r2 = test_scan
  if ne r2 0
    ret r2
  end
  r3 = test_graph
  if ne r3 0
    ret r3
  end
  r4 = test_tma
  if ne r4 0
    ret r4
  end
  note Cross-check spark-all 4-unit composition: emit BLAS & DNN kernels in same program
  kb = new uchar 16384 0
  if eq spark_blas_emit_bf16_gemm kb 0
    ret 70
  end
  if eq spark_dnn_emit_fa2 kb 0
    ret 71
  end
  ret 0
end
EOF_MATH

build_math_test() {
  src="$1"
  out="$2"
  {
    printf 'om2\n'
    cat "$SPARK_RT"
    cat "$SDK/spark_blas.om"
    cat "$SDK/spark_dnn.om"
    cat "$src"
    cat "$TMP/test_math.om"
  } | "$OMC" > "$out"
  chmod +x "$out"
}

build_math_test "$SDK/spark_math.om" "$TMP/test_math"
"$TMP/test_math"
echo "PASS [8a]: spark_math.om (driver spark-all 4-unit composition) XORWOW + Blelloch Scan + GPU Graph + 128B TMA"

echo "=== Rule 24 Mutation Self-Check (9/9 mutants must be killed) ==="

# Mutant 1: cubin_inspect.om weaken EM_CUDA machine check
sed 's/if ne ci_eu16 18 CI_EM_CUDA/if eq ci_eu16 18 0/' "$SDK/cubin_inspect.om" > "$TMP/m1_ci.om"
build_ci_cli "$TMP/m1_ci.om" "$TMP/m1_ci"
if run_ci_tests "$TMP/m1_ci" >/dev/null 2>&1; then
  echo "FAIL: Rule 24 Mutant 1 (cubin_inspect EM_CUDA check) SURVIVED!" >&2
  exit 1
fi
echo "  KILLED Mutant 1/9: cubin_inspect.om EM_CUDA check bypass"

# Mutant 2: sm103_emit.om corrupt vecadd_sm103 first SASS word
sed 's/0x0000df00ff017b82/0x0000df00ff017b83/' "$SDK/sm103_emit.om" > "$TMP/m2_s103.om"
build_sm103_test "$TMP/m2_s103.om" "$TMP/m2_s103"
if "$TMP/m2_s103" >/dev/null 2>&1; then
  echo "FAIL: Rule 24 Mutant 2 (sm103_emit vecadd SASS word) SURVIVED!" >&2
  exit 1
fi
echo "  KILLED Mutant 2/9: sm103_emit.om SASS word corruption"

# Mutant 3: gpu_doctor_lib.om corrupt NVIDIA PCI vendor ID (0x10de=4318 -> 4319)
sed 's/if eq ven 4318/if eq ven 4319/' "$SDK/gpu_doctor_lib.om" > "$TMP/m3_gdoc.om"
build_gdoc_cli "$TMP/m3_gdoc.om" "$TMP/m3_gdoc"
if run_gdoc_tests "$TMP/m3_gdoc" >/dev/null 2>&1; then
  echo "FAIL: Rule 24 Mutant 3 (gpu_doctor_lib PCI vendor ID) SURVIVED!" >&2
  exit 1
fi
echo "  KILLED Mutant 3/9: gpu_doctor_lib.om PCI vendor ID check"

# Mutant 4: spark_blas.om corrupt HMMA.16816 opcode (29244 -> 29245)
sed 's/sblas_w0 29244 d a/sblas_w0 29245 d a/' "$SDK/spark_blas.om" > "$TMP/m4_blas.om"
build_blas_test "$TMP/m4_blas.om" "$TMP/m4_blas"
if "$TMP/m4_blas" >/dev/null 2>&1; then
  echo "FAIL: Rule 24 Mutant 4 (spark_blas HMMA opcode) SURVIVED!" >&2
  exit 1
fi
echo "  KILLED Mutant 4/9: spark_blas.om HMMA.16816 opcode corruption"

# Mutant 5: spark_dnn.om weaken head_dim validator
sed 's/ret or or eq hd 32 eq hd 64 or eq hd 128 eq hd 256/ret true/' "$SDK/spark_dnn.om" > "$TMP/m5_dnn.om"
build_dnn_test "$TMP/m5_dnn.om" "$TMP/m5_dnn"
if "$TMP/m5_dnn" >/dev/null 2>&1; then
  echo "FAIL: Rule 24 Mutant 5 (spark_dnn head_dim validator) SURVIVED!" >&2
  exit 1
fi
echo "  KILLED Mutant 5/9: spark_dnn.om head_dim validation bypass"

# Mutant 6: spark_math.om corrupt TMA swizzle header bit shift (8 -> 9)
sed 's/h_sw = shl and get smath_tma_hdr 3 3 8/h_sw = shl and get smath_tma_hdr 3 3 9/' "$SDK/spark_math.om" > "$TMP/m6_math.om"
build_math_test "$TMP/m6_math.om" "$TMP/m6_math"
if "$TMP/m6_math" >/dev/null 2>&1; then
  echo "FAIL: Rule 24 Mutant 6 (spark_math TMA swizzle shift) SURVIVED!" >&2
  exit 1
fi
echo "  KILLED Mutant 6/9: spark_math.om TMA swizzle bit-shift corruption"

# Mutant 7: spark_math.om corrupt XORWOW Weyl constant (362437 -> 362438)
sed 's/add get smath_xw_st 5 362437/add get smath_xw_st 5 362438/' "$SDK/spark_math.om" > "$TMP/m7_math.om"
build_math_test "$TMP/m7_math.om" "$TMP/m7_math"
if "$TMP/m7_math" >/dev/null 2>&1; then
  echo "FAIL: Rule 24 Mutant 7 (spark_math XORWOW Weyl increment) SURVIVED!" >&2
  exit 1
fi
echo "  KILLED Mutant 7/9: spark_math.om XORWOW Weyl constant corruption"

# Mutant 8: spark_math.om bypass TMA global_dim u32 representability check (A-P1-05)
sed 's/if or eq gd 0 gt gd SMATH_MASK32/if eq gd 0/' "$SDK/spark_math.om" > "$TMP/m8_math.om"
build_math_test "$TMP/m8_math.om" "$TMP/m8_math"
if "$TMP/m8_math" >/dev/null 2>&1; then
  echo "FAIL: Rule 24 Mutant 8 (spark_math TMA global_dim u32 check) SURVIVED!" >&2
  exit 1
fi
echo "  KILLED Mutant 8/9: spark_math.om TMA global_dim u32 overflow check bypass"

# Mutant 9: spark_math.om weaken TMA dtype 4-bit range check (A-P1-05)
sed 's/if gt get smath_tma_hdr 1 SMATH_TMA_MAX_DTYPE/if gt get smath_tma_hdr 1 31/' "$SDK/spark_math.om" > "$TMP/m9_math.om"
build_math_test "$TMP/m9_math.om" "$TMP/m9_math"
if "$TMP/m9_math" >/dev/null 2>&1; then
  echo "FAIL: Rule 24 Mutant 9 (spark_math TMA dtype range check) SURVIVED!" >&2
  exit 1
fi
echo "  KILLED Mutant 9/9: spark_math.om TMA dtype 4-bit range check bypass"

echo "PASS [8/8]: all 8 stages + 9/9 Rule 24 mutants verified (host-only, 0 GPU opens)"
