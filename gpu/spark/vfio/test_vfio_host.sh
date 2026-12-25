#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Host-only build and offline selftest gate for gpu/spark/vfio/.
# Never opens /dev/vfio* or touches PCI, ACPI IORT, UEFI, or GPU hardware.
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/../../.." && pwd)
OMC="${OMC:-$REPO_ROOT/seed/out/omc}"
INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"

if [ ! -x "$OMC" ]; then
  echo "FAIL: omc compiler not found or not executable at $OMC" >&2
  exit 1
fi

TMPDIR=$(mktemp -d "${TMPDIR:-/tmp}/omega_vfio_host.XXXXXX")
cleanup() {
  rm -rf "$TMPDIR"
}
trap cleanup EXIT INT TERM

pass_compile=0
pass_selftest=0
pass_preflight=0
pass_neg=0
pass_trace=0

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

check_elf() {
  bin="$1"
  [ -x "$bin" ] || fail "binary not executable: $bin"
  magic=$(od -An -tx1 -N4 "$bin" | tr -d ' \n')
  [ "$magic" = "7f454c46" ] || fail "invalid ELF magic for $bin: $magic"
}

assert_contains() {
  hay="$1"
  needle="$2"
  label="$3"
  case "$hay" in
    *"$needle"*) ;;
    *) fail "$label: expected output containing '$needle', got: $hay" ;;
  esac
}

assert_rc() {
  expected="$1"
  label="$2"
  shift 2
  set +e
  out=$("$@" 2>&1)
  rc=$?
  set -e
  if [ "$rc" -ne "$expected" ]; then
    fail "$label: expected rc=$expected, got rc=$rc (out: $out)"
  fi
  pass_neg=$((pass_neg + 1))
}

assert_rc_contains() {
  expected="$1"
  needle="$2"
  label="$3"
  shift 3
  set +e
  out=$("$@" 2>&1)
  rc=$?
  set -e
  if [ "$rc" -ne "$expected" ]; then
    fail "$label: expected rc=$expected, got rc=$rc (out: $out)"
  fi
  assert_contains "$out" "$needle" "$label"
  pass_neg=$((pass_neg + 1))
}

echo "=== Stage 1: Compile all 9 top-level tools with $OMC ==="
for tool in iort_audit iort_patch bar0_ident vfio_probe vfio_gsp_boot vfio_compute_v6 vfio_v6_selftest gb10_vfio_guard; do
  src="$SCRIPT_DIR/$tool.om"
  out="$TMPDIR/$tool"
  "$OMC" --out "$out" < "$src" || fail "omc failed compiling $src"
  chmod +x "$out"
  check_elf "$out"
  sz=$(wc -c < "$out" | tr -d ' ')
  echo "  COMPILE PASS $tool ($sz bytes)"
  pass_compile=$((pass_compile + 1))
done

cat "$SCRIPT_DIR/gsp_ref/sha2.om" \
    "$SCRIPT_DIR/gsp_ref/inflate.om" \
    "$SCRIPT_DIR/gsp_ref/fw.om" \
    "$SCRIPT_DIR/gsp_ref/bindata.om" \
    "$SCRIPT_DIR/fwprep.om" | "$OMC" --out "$TMPDIR/fwprep" || fail "omc failed compiling fwprep"
chmod +x "$TMPDIR/fwprep"
check_elf "$TMPDIR/fwprep"
sz=$(wc -c < "$TMPDIR/fwprep" | tr -d ' ')
echo "  COMPILE PASS fwprep ($sz bytes)"
pass_compile=$((pass_compile + 1))

echo "=== Stage 2: Offline host selftests & Round 3 ABI checks (no VFIO/PCI/IORT access) ==="
mkdir -p "$TMPDIR/st_boot" "$TMPDIR/st_v6" "$TMPDIR/st_host"

out=$("$TMPDIR/vfio_probe" --selftest) || fail "vfio_probe --selftest failed"
assert_contains "$out" "OMEGA_VFIO_PROBE_SELFTEST: PASS dma_unmap=ok retain_unresolved=ok" "vfio_probe selftest"
echo "  SELFTEST PASS vfio_probe --selftest (R8-B-P1-01 DMA unmap exact-size + retained ownership)"
pass_selftest=$((pass_selftest + 1))

out=$("$TMPDIR/vfio_gsp_boot" --selftest --selftest-dir "$TMPDIR/st_boot") || fail "vfio_gsp_boot --selftest failed"
assert_contains "$out" "OMEGA_VFIO_GSP_BOOT_CONFIG: vfio_group=/dev/vfio/20 mode=fwdir" "vfio_gsp_boot defaults"
assert_contains "$out" "OMEGA_VFIO_GSP_BOOT_SELFTEST: PASS sha256=ok manifest15=ok elf=ok pci_atomic=ok auxv=ok ptimer=ok stream_align=ok sec2=ok queue3=ok seq_0x1002=ok unload=ok rsrc_teardown=ok release_gate=ok reg_canon=ok" "vfio_gsp_boot selftest"
echo "  SELFTEST PASS vfio_gsp_boot --selftest (Round 3 14-check suite + defaults + isolated --selftest-dir)"
pass_selftest=$((pass_selftest + 1))

out=$("$TMPDIR/vfio_gsp_boot" --selftest --selftest-dir "$TMPDIR/st_boot" --vfio-group /dev/vfio/42) || fail "vfio_gsp_boot --selftest --vfio-group failed"
assert_contains "$out" "OMEGA_VFIO_GSP_BOOT_CONFIG: vfio_group=/dev/vfio/42 mode=fwdir" "vfio_gsp_boot --vfio-group override"
assert_contains "$out" "OMEGA_VFIO_GSP_BOOT_SELFTEST: PASS" "vfio_gsp_boot override selftest"
echo "  SELFTEST PASS vfio_gsp_boot --selftest (--vfio-group + --selftest-dir)"
pass_selftest=$((pass_selftest + 1))

out=$("$TMPDIR/vfio_compute_v6" selftest --selftest-dir "$TMPDIR/st_v6") || fail "vfio_compute_v6 selftest failed"
assert_contains "$out" "OMEGA_VFIO_PERSIST_SELFTEST: PASS" "v6 persist selftest"
assert_contains "$out" "OMEGA_VFIO_CLI_CONFIG: bundle=/aienos/spark-bundle.img vfio_group=/dev/vfio/20 gib=8" "v6 default cli cfg"
assert_contains "$out" "OMEGA_VFIO_MULTIGIB_SELFTEST: PASS iova=0x0000001000000000 hi_va=0x0000001ffffff000 pd0s=128 neg_ctrls=3/3" "v6 multigib selftest"
assert_contains "$out" "OMEGA_VFIO_V6_SELFTEST: PASS pool=8 failover=ok backpressure=ok uncached_st23=ok perms_0666=ok oom_adj=-1000 promote_priv_map=ok unload_contract=ok flr_guard=ok cleanup_contract=ok init_done=ok dma_unmap=ok r4_guards=ok quarantine=ok rx_corr=ok stream_align=ok" "v6 pool selftest"
echo "  SELFTEST PASS vfio_compute_v6 selftest (defaults + isolated --selftest-dir + r3_receipt + staging_excl)"
pass_selftest=$((pass_selftest + 1))

out=$("$TMPDIR/vfio_compute_v6" --selftest --selftest-dir "$TMPDIR/st_v6" --bundle /tmp/custom_v6.img --vfio-group /dev/vfio/99 32) || fail "vfio_compute_v6 override selftest failed"
assert_contains "$out" "OMEGA_VFIO_CLI_CONFIG: bundle=/tmp/custom_v6.img vfio_group=/dev/vfio/99 gib=32" "v6 override cli cfg"
assert_contains "$out" "OMEGA_VFIO_V6_SELFTEST: PASS" "v6 override pool selftest"
echo "  SELFTEST PASS vfio_compute_v6 --selftest (--bundle + --vfio-group + 32 + --selftest-dir)"
pass_selftest=$((pass_selftest + 1))

out=$("$TMPDIR/vfio_compute_v6" 0 selftest --selftest-dir "$TMPDIR/st_v6" --vfio-group /dev/vfio/7 --bundle /tmp/compact.img) || fail "vfio_compute_v6 arg-order selftest failed"
assert_contains "$out" "OMEGA_VFIO_CLI_CONFIG: bundle=/tmp/compact.img vfio_group=/dev/vfio/7 gib=0" "v6 compact cli cfg"
echo "  SELFTEST PASS vfio_compute_v6 arg-order + 0 GiB compact mode"
pass_selftest=$((pass_selftest + 1))

out=$("$TMPDIR/vfio_v6_selftest" --v6-bin "$TMPDIR/vfio_compute_v6" --guard-bin "$TMPDIR/gb10_vfio_guard" --selftest-dir "$TMPDIR/st_host") || fail "vfio_v6_selftest explicit paths failed"
assert_contains "$out" "OMEGA_VFIO_V6_HOST_SELFTEST: PASS binary_selftest=0 failover_8ch=ok backpressure=ok uncached_st23=ok perms_0666=ok guard_nc=81 sig_wait=ok" "vfio_v6_selftest explicit"
echo "  SELFTEST PASS vfio_v6_selftest (--v6-bin + --guard-bin + --selftest-dir + sig_wait)"
pass_selftest=$((pass_selftest + 1))

out=$(cd "$TMPDIR" && ./vfio_v6_selftest --selftest-dir "$TMPDIR/st_host") || fail "vfio_v6_selftest default relative paths failed"
assert_contains "$out" "OMEGA_VFIO_V6_HOST_SELFTEST: PASS" "vfio_v6_selftest default paths"
echo "  SELFTEST PASS vfio_v6_selftest (default relative paths + --selftest-dir)"
pass_selftest=$((pass_selftest + 1))

# Ensure isolated selftest scratch dirs are left clean (all owned temp fixtures unlinked)
for sd in "$TMPDIR/st_boot" "$TMPDIR/st_v6" "$TMPDIR/st_host"; do
  rem_cnt=$(ls -A "$sd" | wc -l | tr -d ' ')
  [ "$rem_cnt" -eq 0 ] || fail "selftest left $rem_cnt leftover files in $sd"
done

# Verify vfio_gsp_boot --selftest stays strictly offline (no live PCI/sysfs readers in selftest code)
if awk '/^fn st_/{in_st=1} /^fn do_selftest/{in_st=1} /^fn st_print_cfg/{in_st=0} in_st && !/^note /{print}' "$SCRIPT_DIR/vfio_gsp_boot.om" \
   | grep -qE '\b(check_release_contract|check_reset_method_empty|read_sysfs_small|read_sysfs_nosym)\b'; then
  fail "vfio_gsp_boot --selftest must not invoke live PCI sysfs readers"
fi

# Executable Round 3 580.173.02 GSP ABI & boot state-machine check (gsp_ref/params.om + rpc.om + boot.om)
cat <<'EOF' > "$TMPDIR/abi_check.om"
om2
global siout uchar 936
EOF
cat "$SCRIPT_DIR/gsp_ref/params.om" \
    "$SCRIPT_DIR/gsp_ref/rpc.om" \
    "$SCRIPT_DIR/gsp_ref/boot.om" >> "$TMPDIR/abi_check.om"
cat <<'EOF' >> "$TMPDIR/abi_check.om"
fn bcanrst to bool
ret true
end
fn blost to void
ret
end
fn bemit f ulong n ulong p ulong sync bool to long
ret rqsend f n p sync
end
fn bstage to long
ret rqstage
end
fn bcommit to long
ret rqrxack
end
fn babort to void
rqrxdrop
end
fn rd32 o ulong to ulong
v = ulong 0
for i ulong 4
v = or v shl ulong get pabuf add o i mul i 8
end
ret v
end
fn rd64 o ulong to ulong
v = ulong 0
for i ulong 8
v = or v shl ulong get pabuf add o i mul i 8
end
ret v
end
fn st_boot_to_init_done to long
r = breset
if ne r 0
ret r
end
rqpeer
r = bsys
if ne r 0
ret r
end
r = breg 0
if ne r 0
ret r
end
ret bstart 4 1792
end
fn st_inject_stat fn_id ulong plen ulong res ulong priv ulong rseq ulong pay0 ulong to void
o = RQSLOT
for i ulong RQSLOT
put rqstat add o i 0
end
rqput32 1 add o 36 ulong get rqrx 0
rqput32 1 add o 40 1
rqput32 1 add o 48 RQVER
rqput32 1 add o 52 RQSIG
rqput32 1 add o 56 add 32 plen
rqput32 1 add o 60 fn_id
rqput32 1 add o 64 res
rqput32 1 add o 68 priv
rqput32 1 add o 72 rseq
if ge plen 4
rqput32 1 add o 80 pay0
end
aligned = mul div add add 80 plen 7 8 8
ck = ulong 0
for i ulong aligned bound 4096
ck = xor ck shl ulong get rqstat add o i mul rem i 4 8
end
rqput32 1 add o 32 ck
rqput32 1 16 1
end
fn st_check_init_done_boot to int
note 1) Valid 4-byte zero payload GSP_INIT_DONE (4097) transitions state 4 -> 5 and commits cmdq[32] & rqrx
if ne st_boot_to_init_done 0
ret 30
end
st_inject_stat 4097 4 0 0 0 0
if or ne bpoll 1 or ne get bstate 0 5 or ne rqget32 0 32 1 ne get rqrx 0 uint 1
ret 31
end
note 2) R4-N6: Nonzero 4-byte not_used payload (0xdeadbeef) with outer res==0 MUST PASS (state 4 -> 5) and commit
if ne st_boot_to_init_done 0
ret 32
end
st_inject_stat 4097 4 0 0 0 0xdeadbeef
if or ne bpoll 1 or ne get bstate 0 5 or ne rqget32 0 32 1 ne get rqrx 0 uint 1
ret 33
end
note 3) Malformed short length (0 B) MUST fail -13, quarantine state 12, and leave cmdq[32]==0 & rqrx==0 (deferred babort)
if ne st_boot_to_init_done 0
ret 34
end
st_inject_stat 4097 0 0 0 0 0
if or ne bpoll neg long 13 or ne get bstate 0 12 or ne rqget32 0 32 0 ne get rqrx 0 uint 0
ret 35
end
note 4) Malformed long length (8 B) MUST fail -13, quarantine state 12, and leave cmdq[32]==0 & rqrx==0
if ne st_boot_to_init_done 0
ret 36
end
st_inject_stat 4097 8 0 0 0 0
if or ne bpoll neg long 13 or ne get bstate 0 12 or ne rqget32 0 32 0 ne get rqrx 0 uint 0
ret 37
end
note 5) Nonzero outer result (7) MUST fail -12, record bresult=7, quarantine state 12, and leave cmdq[32]==0 & rqrx==0
if ne st_boot_to_init_done 0
ret 38
end
st_inject_stat 4097 4 7 0 0 0
if or ne bpoll neg long 12 or ne get bstate 0 12 or ne get bresult 0 7 or ne rqget32 0 32 0 ne get rqrx 0 uint 0
ret 39
end
note 6) Nonzero private result (3) MUST fail -12, record bresult=3, quarantine state 12, and leave cmdq[32]==0 & rqrx==0
if ne st_boot_to_init_done 0
ret 40
end
st_inject_stat 4097 4 0 3 0 0
if or ne bpoll neg long 12 or ne get bstate 0 12 or ne get bresult 0 3 or ne rqget32 0 32 0 ne get rqrx 0 uint 0
ret 41
end
note 7) Nonzero sequence (1) MUST fail -13, quarantine state 12, and leave cmdq[32]==0 & rqrx==0
if ne st_boot_to_init_done 0
ret 42
end
st_inject_stat 4097 4 0 0 1 0
if or ne bpoll neg long 13 or ne get bstate 0 12 or ne rqget32 0 32 0 ne get rqrx 0 uint 0
ret 43
end
note 8) Wrong opcode (1) MUST fail -13, quarantine state 12, and leave cmdq[32]==0 & rqrx==0
if ne st_boot_to_init_done 0
ret 44
end
st_inject_stat 1 4 0 0 0 0
if or ne bpoll neg long 13 or ne get bstate 0 12 or ne rqget32 0 32 0 ne get rqrx 0 uint 0
ret 45
end
ret 0
end
fn main to int
note 1) R3-N1: VASpace shared [2^56, 2^57): flags=0x04, vaSize=2^56, vaBase=2^56, numEntries=2
if or ne PAVASSHARED 4 or ne PAVASSHBASE 72057594037927936 or ne PAVASSHSIZE 72057594037927936 ne PAVASSHENT 2
ret 10
end
rv = pavaspace 0 PAVASSHARED PAVASSHSIZE PAVASSHBASE 0
if ne rv long PASZVAS
ret 11
end
if or ne rd32 4 4 or ne rd64 8 72057594037927936 ne rd64 40 72057594037927936
ret 12
end
note 2) RPC 54 SET_PAGE_DIRECTORY: PAPDAPCOH == 1 (SYSMEM_COH), refuses aperture > 2
if ne PAPDAPCOH 1
ret 13
end
for k ulong 14
put pain k 0
end
put pain 0 1
put pain 1 2
put pain 3 4096
put pain 4 2
put pain 5 PAPDAPCOH
put pain 7 3
if ne pasetpd long PASZSPD
ret 14
end
if or ne rd32 24 2 ne rd32 28 1
ret 15
end
put pain 5 3
if ge pasetpd 0
ret 16
end
note 3) R3-N2: Channel sysmem descriptors enforce NV_ADDRESS_SPACE PAASSYS == 1 (refuse GMMU aperture 2)
if ne PAASSYS 1
ret 17
end
for k ulong 42
put pain k 0
end
put pain 16 4096
put pain 17 4096
put pain 18 PAASSYS
put pain 20 8192
put pain 21 4096
put pain 22 PAASSYS
put pain 24 12288
put pain 25 4096
put pain 26 PAASSYS
put pain 28 16384
put pain 29 4096
put pain 30 PAASSYS
put pain 32 20480
put pain 33 4096
put pain 34 PAASSYS
if ne pachanchk long PASZCHAN
ret 18
end
if or ne rd32 160 1 or ne rd32 184 1 or ne rd32 208 1 or ne rd32 232 1 ne rd32 264 1
ret 19
end
put pain 18 2
if ge pachanchk 0
ret 20
end
ret st_check_init_done_boot
end
EOF
"$OMC" --out "$TMPDIR/abi_check" < "$TMPDIR/abi_check.om" || fail "omc failed compiling gsp_ref ABI/boot check"
chmod +x "$TMPDIR/abi_check"
"$TMPDIR/abi_check" || fail "Round 3 gsp_ref ABI/boot check failed (rc=$?)"
grep -q '^const RMSPROM   ulong 33$' "$SCRIPT_DIR/gsp_ref/rmchan.om" || fail "gsp_ref/rmchan.om missing Profile B RMSPROM=33"
grep -q 'put pain 5 PAPDAPCOH' "$SCRIPT_DIR/gsp_ref/rmchan.om" || fail "gsp_ref/rmchan.om missing PAPDAPCOH RPC 54 aperture"
grep -q '^fn rmseqafter ' "$SCRIPT_DIR/gsp_ref/rmchan.om" || fail "gsp_ref/rmchan.om missing wrap-safe rmseqafter (13d4d842db34c)"
grep -q '^fn rmpromfail ' "$SCRIPT_DIR/gsp_ref/rmchan.om" || fail "gsp_ref/rmchan.om missing RMSPROM rmpromfail (13d4d842db34c)"
grep -q '^fn rqstage ' "$SCRIPT_DIR/gsp_ref/rpc.om" || fail "gsp_ref/rpc.om missing deferred rqstage (13d4d842db34c)"
echo "  SELFTEST PASS gsp_ref Round 4 (13d4d842db34c) 580.173.02 ABI + deferred RX boot state-machine check (VASpace 0x04/2^56, RPC54 PAPDAPCOH=1, channel PAASSYS=1, RMSPROM=33/rmpromfail/rmseqafter, executed boot.om INIT_DONE 8/8 + deferred babort)"
pass_selftest=$((pass_selftest + 1))

echo "=== Stage 3: Uniform anti-FLR preflight fixture matrix (all 3 VFIO binaries) ==="
: > "$TMPDIR/rst_empty"
printf '\n' > "$TMPDIR/rst_nl"
printf ' \t\r\n' > "$TMPDIR/rst_ws"
printf '\000' > "$TMPDIR/rst_nul"
printf '\001\n' > "$TMPDIR/rst_ctrl"
printf 'flr\n' > "$TMPDIR/rst_flr"
printf 'bus\n' > "$TMPDIR/rst_bus"
awk 'BEGIN{for(i=0;i<260;i++) printf " "}' > "$TMPDIR/rst_big"

# Structural parity check: identical check_reset_buf + check_reset_fd + check_reset_method_empty across all 3 VFIO sources
extract_flr() {
  awk '/^fn check_reset_buf /{on=1} on{print} /^ret check_reset_fd fd$/{getline; print; exit}' "$1"
}
flr_ref=$(extract_flr "$SCRIPT_DIR/vfio_gsp_boot.om")
[ -n "$flr_ref" ] || fail "missing check_reset_buf/check_reset_fd/check_reset_method_empty in vfio_gsp_boot.om"
for src in "$SCRIPT_DIR/vfio_compute_v6.om" "$SCRIPT_DIR/vfio_probe.om"; do
  flr_cur=$(extract_flr "$src")
  [ "$flr_cur" = "$flr_ref" ] || fail "anti-FLR preflight mismatch in $src"
done
# R7-B-P1-01: Structural enforcement that physical check_reset_method_empty ALWAYS opens immutable p_rst (NEVER rst_p)
echo "$flr_ref" | grep -q 'fd = int fopen p_rst 0 len p_rst 0 0' || fail "check_reset_method_empty must open canonical p_rst"
if echo "$flr_ref" | grep -q 'rst_p'; then fail "check_reset_method_empty must NOT read mutable rst_p"; fi

for vbin in vfio_probe vfio_gsp_boot vfio_compute_v6; do
  out=$("$TMPDIR/$vbin" --preflight-only --reset-method "$TMPDIR/rst_empty") || fail "$vbin preflight empty failed"
  assert_contains "$out" "OMEGA_VFIO_PREFLIGHT: PASS reset_method=empty" "$vbin preflight empty"
  pass_preflight=$((pass_preflight + 1))

  out=$("$TMPDIR/$vbin" --preflight-only --reset-method "$TMPDIR/rst_nl") || fail "$vbin preflight newline failed"
  assert_contains "$out" "OMEGA_VFIO_PREFLIGHT: PASS reset_method=empty" "$vbin preflight newline"
  pass_preflight=$((pass_preflight + 1))

  out=$("$TMPDIR/$vbin" --preflight-only --reset-method "$TMPDIR/rst_ws") || fail "$vbin preflight whitespace failed"
  assert_contains "$out" "OMEGA_VFIO_PREFLIGHT: PASS reset_method=empty" "$vbin preflight whitespace"
  pass_preflight=$((pass_preflight + 1))

  assert_rc_contains 1 "rc=-16" "$vbin preflight rejects NUL byte" "$TMPDIR/$vbin" --preflight-only --reset-method "$TMPDIR/rst_nul"
  assert_rc_contains 1 "rc=-16" "$vbin preflight rejects control byte" "$TMPDIR/$vbin" --preflight-only --reset-method "$TMPDIR/rst_ctrl"
  assert_rc_contains 1 "rc=-16" "$vbin preflight rejects flr" "$TMPDIR/$vbin" --preflight-only --reset-method "$TMPDIR/rst_flr"
  assert_rc_contains 1 "rc=-16" "$vbin preflight rejects bus" "$TMPDIR/$vbin" --preflight-only --reset-method "$TMPDIR/rst_bus"
  assert_rc_contains 1 "rc=-16" "$vbin preflight rejects missing" "$TMPDIR/$vbin" --preflight-only --reset-method "$TMPDIR/rst_missing"
  assert_rc_contains 1 "rc=-16" "$vbin preflight rejects >=256B file" "$TMPDIR/$vbin" --preflight-only --reset-method "$TMPDIR/rst_big"
done
# R7-B-P1-01: Physical mode & selftest MUST reject --reset-method override (rc=22) before touching VFIO or /sys/
assert_rc 22 "vfio_probe physical rejects --reset-method empty" "$TMPDIR/vfio_probe" --reset-method "$TMPDIR/rst_empty"
assert_rc 22 "vfio_probe physical rejects --reset-method flr" "$TMPDIR/vfio_probe" --reset-method "$TMPDIR/rst_flr"
assert_rc 22 "vfio_probe --selftest rejects --reset-method" "$TMPDIR/vfio_probe" --selftest --reset-method "$TMPDIR/rst_empty"
assert_rc 22 "vfio_probe conflicting --selftest --preflight-only" "$TMPDIR/vfio_probe" --selftest --preflight-only
assert_rc 22 "vfio_probe duplicate --reset-method rejected" "$TMPDIR/vfio_probe" --preflight-only --reset-method "$TMPDIR/rst_empty" --reset-method "$TMPDIR/rst_empty"
assert_rc 22 "gsp_boot physical rejects --reset-method" "$TMPDIR/vfio_gsp_boot" --reset-method "$TMPDIR/rst_empty" --fwdir "$TMPDIR/missing_fwdir"
assert_rc 22 "gsp_boot --selftest rejects --reset-method" "$TMPDIR/vfio_gsp_boot" --selftest --reset-method "$TMPDIR/rst_empty"
assert_rc 22 "compute_v6 physical rejects --reset-method" "$TMPDIR/vfio_compute_v6" --reset-method "$TMPDIR/rst_empty" --bundle "$TMPDIR/missing_bundle.img"
assert_rc 22 "compute_v6 selftest rejects --reset-method" "$TMPDIR/vfio_compute_v6" selftest --reset-method "$TMPDIR/rst_empty"
assert_rc 22 "compute_v6 duplicate --reset-method rejected" "$TMPDIR/vfio_compute_v6" --preflight-only --reset-method "$TMPDIR/rst_empty" --reset-method "$TMPDIR/rst_empty"
echo "  PREFLIGHT PASS (3/3 VFIO tools byte-matched canonical p_rst + $pass_preflight positive fixtures + $pass_neg negative fixtures)"

echo "=== Stage 4: CLI, offline parser, physical admission, and guard negative-control checks ==="
printf 'short_bundle_16b' > "$TMPDIR/truncated.img"
dd if=/dev/zero of="$TMPDIR/zero_toc.img" bs=4096 count=1 2>/dev/null
LONG_Q1001=$(awk 'BEGIN{printf "/"; for(i=0;i<1000;i++) printf "a"}')

# 4A: CLI argument validation (pure parser, independent of host quarantine state)
assert_rc 22 "gsp_boot no args requires explicit mode" "$TMPDIR/vfio_gsp_boot"
assert_rc 22 "gsp_boot unknown flag" "$TMPDIR/vfio_gsp_boot" --bogus
assert_rc 22 "gsp_boot missing --vfio-group value" "$TMPDIR/vfio_gsp_boot" --vfio-group
assert_rc 22 "gsp_boot missing --reset-method value" "$TMPDIR/vfio_gsp_boot" --reset-method
assert_rc 22 "gsp_boot missing --quarantine-file value" "$TMPDIR/vfio_gsp_boot" --quarantine-file
assert_rc 22 "gsp_boot empty --quarantine-file value" "$TMPDIR/vfio_gsp_boot" --quarantine-file "" --fwdir "$TMPDIR/missing_fwdir"
assert_rc 22 "gsp_boot 1001-byte --quarantine-file rejected" "$TMPDIR/vfio_gsp_boot" --quarantine-file "$LONG_Q1001" --fwdir "$TMPDIR/missing_fwdir"
assert_rc 22 "gsp_boot missing --selftest-dir value" "$TMPDIR/vfio_gsp_boot" --selftest --selftest-dir
assert_rc 22 "gsp_boot physical rejects --selftest-dir" "$TMPDIR/vfio_gsp_boot" --selftest-dir "$TMPDIR/st_boot" --fwdir "$TMPDIR/missing_fwdir"
assert_rc 22 "gsp_boot preflight rejects --selftest-dir" "$TMPDIR/vfio_gsp_boot" --preflight-only --selftest-dir "$TMPDIR/st_boot"
assert_rc 22 "gsp_boot H1 refuses legacy --bundle" "$TMPDIR/vfio_gsp_boot" --bundle "$TMPDIR/truncated.img"
assert_rc 22 "gsp_boot flag as --fwdir value" "$TMPDIR/vfio_gsp_boot" --fwdir --vfio-group /dev/vfio/20
assert_rc 22 "gsp_boot --selftest with unknown flag" "$TMPDIR/vfio_gsp_boot" --selftest --bogus
assert_rc 22 "gsp_boot conflicting --selftest --preflight-only" "$TMPDIR/vfio_gsp_boot" --selftest --preflight-only
assert_rc 22 "gsp_boot duplicate --quarantine-file rejected" "$TMPDIR/vfio_gsp_boot" --quarantine-file "$TMPDIR/qa" --quarantine-file "$TMPDIR/qb" --fwdir "$TMPDIR/missing_fwdir"
assert_rc 22 "gsp_boot --selftest rejects --quarantine-file" "$TMPDIR/vfio_gsp_boot" --selftest --quarantine-file "$TMPDIR/qa"
assert_rc 22 "gsp_boot --preflight-only rejects --quarantine-file" "$TMPDIR/vfio_gsp_boot" --preflight-only --quarantine-file "$TMPDIR/qa"

assert_rc 22 "compute_v6 unknown flag" "$TMPDIR/vfio_compute_v6" --bogus
assert_rc 22 "compute_v6 missing --bundle value" "$TMPDIR/vfio_compute_v6" --bundle
assert_rc 22 "compute_v6 missing --vfio-group value" "$TMPDIR/vfio_compute_v6" --vfio-group
assert_rc 22 "compute_v6 missing --reset-method value" "$TMPDIR/vfio_compute_v6" --reset-method
assert_rc 22 "compute_v6 missing --quarantine-file value" "$TMPDIR/vfio_compute_v6" --quarantine-file
assert_rc 22 "compute_v6 empty --quarantine-file value" "$TMPDIR/vfio_compute_v6" --quarantine-file "" --bundle "$TMPDIR/missing_bundle.img"
assert_rc 22 "compute_v6 1001-byte --quarantine-file rejected" "$TMPDIR/vfio_compute_v6" --quarantine-file "$LONG_Q1001" --bundle "$TMPDIR/missing_bundle.img"
assert_rc 22 "compute_v6 duplicate --quarantine-file rejected" "$TMPDIR/vfio_compute_v6" --quarantine-file "$TMPDIR/qa" --quarantine-file "$TMPDIR/qb"
assert_rc 22 "compute_v6 selftest rejects --quarantine-file" "$TMPDIR/vfio_compute_v6" selftest --quarantine-file "$TMPDIR/qa"
assert_rc 22 "compute_v6 preflight rejects --quarantine-file" "$TMPDIR/vfio_compute_v6" --preflight-only --quarantine-file "$TMPDIR/qa"
assert_rc 22 "compute_v6 verify-bundle-only rejects --quarantine-file" "$TMPDIR/vfio_compute_v6" --verify-bundle-only --quarantine-file "$TMPDIR/qa"
assert_rc 22 "compute_v6 missing --selftest-dir value" "$TMPDIR/vfio_compute_v6" selftest --selftest-dir
assert_rc 22 "compute_v6 physical rejects --selftest-dir" "$TMPDIR/vfio_compute_v6" --selftest-dir "$TMPDIR/st_v6" --bundle "$TMPDIR/missing_bundle.img"
assert_rc 22 "compute_v6 preflight rejects --selftest-dir" "$TMPDIR/vfio_compute_v6" --preflight-only --selftest-dir "$TMPDIR/st_v6"
assert_rc 22 "compute_v6 flag as --bundle value" "$TMPDIR/vfio_compute_v6" --bundle --hold
assert_rc 22 "compute_v6 conflicting selftest --preflight-only" "$TMPDIR/vfio_compute_v6" selftest --preflight-only
assert_rc 22 "compute_v6 GiB out of range (99)" "$TMPDIR/vfio_compute_v6" 99
assert_rc 22 "compute_v6 duplicate GiB args" "$TMPDIR/vfio_compute_v6" 8 16 selftest

# 4B: Offline firmware/bundle parser fixtures (decoupled from physical admission & host quarantine state)
assert_rc 21 "gsp_boot --verify-fw-only missing fwdir fails closed" "$TMPDIR/vfio_gsp_boot" --verify-fw-only --fwdir "$TMPDIR/missing_fwdir"
assert_rc 21 "compute_v6 --verify-bundle-only missing bundle fails closed" "$TMPDIR/vfio_compute_v6" --verify-bundle-only --bundle "$TMPDIR/missing_bundle.img"
assert_rc 22 "compute_v6 --verify-bundle-only truncated bundle fails closed" "$TMPDIR/vfio_compute_v6" --verify-bundle-only --bundle "$TMPDIR/truncated.img"
assert_rc 23 "compute_v6 --verify-bundle-only corrupt TOC fails closed" "$TMPDIR/vfio_compute_v6" --verify-bundle-only --bundle "$TMPDIR/zero_toc.img"

# 4C: Structural quarantine & exclusive staging parity checks (P1-B1 + R7-B-P1-02)
q_boot=$(grep -E '^text p_qsent ' "$SCRIPT_DIR/vfio_gsp_boot.om" | awk '{print $3}')
q_comp=$(grep -E '^text p_qsent ' "$SCRIPT_DIR/vfio_compute_v6.om" | awk '{print $3}')
ql_boot=$(grep -E '^text p_qleg ' "$SCRIPT_DIR/vfio_gsp_boot.om" | awk '{print $3}')
ql_comp=$(grep -E '^text p_qleg ' "$SCRIPT_DIR/vfio_compute_v6.om" | awk '{print $3}')
[ "$q_boot" = '"/run/omega-vfio-quarantine-000f-01-00.0"' ] || fail "vfio_gsp_boot p_qsent mismatch: $q_boot"
[ "$q_comp" = "$q_boot" ] || fail "vfio_compute_v6 p_qsent ($q_comp) != vfio_gsp_boot ($q_boot)"
[ "$ql_boot" = '"/var/tmp/omega_vfio_gb20b.quarantine"' ] || fail "vfio_gsp_boot p_qleg mismatch: $ql_boot"
[ "$ql_comp" = "$ql_boot" ] || fail "vfio_compute_v6 p_qleg ($ql_comp) != vfio_gsp_boot ($ql_boot)"

extract_fn_body() {
  awk -v f="$2" '$0 ~ "^fn " f " "{on=1; d=1; print; next} on{print; if($0 ~ /^(if |while |for )/) d++; else if($0 == "end"){d--; if(d==0) exit}}' "$1"
}
for src in "$SCRIPT_DIR/vfio_gsp_boot.om" "$SCRIPT_DIR/vfio_compute_v6.om"; do
  qadm=$(extract_fn_body "$src" "check_quarantine_admission")
  echo "$qadm" | grep -q 'check_quarantine_sentinel' || fail "$src check_quarantine_admission missing canonical check"
  echo "$qadm" | grep -q 'check_quarantine_legacy' || fail "$src check_quarantine_admission missing legacy check"
  echo "$qadm" | grep -q 'check_quarantine_extra' || fail "$src check_quarantine_admission missing extra check"
  if echo "$qadm" | grep -q 'qsent_is_default'; then
    fail "$src check_quarantine_admission MUST NOT gate legacy sentinel on qsent_is_default"
  fi
  qstg=$(extract_fn_body "$src" "write_quarantine_with_stage")
  echo "$qstg" | grep -q 'O_QSTAGE_A64' || fail "$src write_quarantine_with_stage missing O_QSTAGE_A64 (O_EXCL|O_NOFOLLOW)"
  echo "$qstg" | grep -q 'fstat fd' || fail "$src write_quarantine_with_stage missing fstat check"
  echo "$qstg" | grep -q 'fsync_parent_dir' || fail "$src write_quarantine_with_stage missing fsync_parent_dir"
  grep -qE '^const O_QSTAGE_A64[[:space:]]+int[[:space:]]+557249$' "$src" || fail "$src O_QSTAGE_A64 must be 557249 (AArch64 O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC)"
  grep -qE '^const O_DIRSYNC_A64[[:space:]]+int[[:space:]]+540672$' "$src" || fail "$src O_DIRSYNC_A64 must be 540672 (AArch64 O_RDONLY|O_DIRECTORY|O_CLOEXEC)"
done
qb_cli=$(extract_fn_body "$SCRIPT_DIR/vfio_gsp_boot.om" "cli_read_qfile")
echo "$qb_cli" | grep -q 'put qext_p ' || fail "vfio_gsp_boot cli_read_qfile must target qext_p"
if echo "$qb_cli" | grep -q 'qsent_p'; then fail "vfio_gsp_boot cli_read_qfile must NOT overwrite qsent_p"; fi
qc_cli=$(extract_fn_body "$SCRIPT_DIR/vfio_compute_v6.om" "cli_read_qsent")
echo "$qc_cli" | grep -q 'put qext_p ' || fail "vfio_compute_v6 cli_read_qsent must target qext_p"
if echo "$qc_cli" | grep -q 'qsent_p'; then fail "vfio_compute_v6 cli_read_qsent must NOT overwrite qsent_p"; fi
# R8-B-P1-01 & R8-B-P2-03 structural enforcement
vp_unm=$(extract_fn_body "$SCRIPT_DIR/vfio_probe.om" "dma_unmap_one")
echo "$vp_unm" | grep -q 'got_sz = rd64 16' || fail "vfio_probe dma_unmap_one must read returned size at rd64 16"
echo "$vp_unm" | grep -q 'check_dma_unmap_result' || fail "vfio_probe dma_unmap_one must call check_dma_unmap_result"
vs_dec=$(extract_fn_body "$SCRIPT_DIR/vfio_v6_selftest.om" "decode_wait_status")
echo "$vs_dec" | grep -q 'sig = and st 127' || fail "vfio_v6_selftest decode_wait_status must decode signal bits"

# 4D: Physical admission checks (resilient whether host shared quarantine sentinels are absent or present)
printf 'QUARANTINE_UNRESOLVED bdf=000f:01:00.0 reason=gsp_unload_or_dma_uncertain\n' > "$TMPDIR/q_sentinel_present"
ln -s "$TMPDIR/nonexistent_q_target" "$TMPDIR/q_sentinel_dangle"
rm -f "$TMPDIR/q_sentinel_absent"
assert_rc_contains 86 "QUARANTINED_HOST" "compute_v6 blocks on existing quarantine sentinel before VFIO" "$TMPDIR/vfio_compute_v6" --quarantine-file "$TMPDIR/q_sentinel_present" --bundle "$TMPDIR/missing_bundle.img"
assert_rc_contains 86 "QUARANTINED_HOST" "compute_v6 blocks on dangling symlink quarantine sentinel before VFIO" "$TMPDIR/vfio_compute_v6" --quarantine-file "$TMPDIR/q_sentinel_dangle" --bundle "$TMPDIR/missing_bundle.img"
assert_rc_contains 70 "BLOCKED_QUARANTINE" "gsp_boot blocks reciprocally on shared quarantine sentinel before VFIO" "$TMPDIR/vfio_gsp_boot" --quarantine-file "$TMPDIR/q_sentinel_present" --fwdir "$TMPDIR/missing_fwdir"
assert_rc_contains 70 "BLOCKED_QUARANTINE" "gsp_boot blocks reciprocally on dangling symlink quarantine sentinel before VFIO" "$TMPDIR/vfio_gsp_boot" --quarantine-file "$TMPDIR/q_sentinel_dangle" --fwdir "$TMPDIR/missing_fwdir"

host_quar=0
if [ -e /run/omega-vfio-quarantine-000f-01-00.0 ] || [ -L /run/omega-vfio-quarantine-000f-01-00.0 ] || [ -e /var/tmp/omega_vfio_gb20b.quarantine ] || [ -L /var/tmp/omega_vfio_gb20b.quarantine ]; then
  host_quar=1
fi
if [ "$host_quar" -eq 0 ]; then
  assert_rc 21 "compute_v6 absent --quarantine-file proceeds to missing bundle before VFIO" "$TMPDIR/vfio_compute_v6" --quarantine-file "$TMPDIR/q_sentinel_absent" --bundle "$TMPDIR/missing_bundle.img"
  assert_rc 21 "gsp_boot absent --quarantine-file proceeds to missing fwdir before VFIO" "$TMPDIR/vfio_gsp_boot" --quarantine-file "$TMPDIR/q_sentinel_absent" --fwdir "$TMPDIR/missing_fwdir"
  assert_rc 21 "gsp_boot physical missing fwdir fails before VFIO" "$TMPDIR/vfio_gsp_boot" --fwdir "$TMPDIR/missing_fwdir"
  assert_rc 21 "compute_v6 physical missing bundle fails before VFIO" "$TMPDIR/vfio_compute_v6" --bundle "$TMPDIR/missing_bundle.img"
else
  assert_rc_contains 86 "QUARANTINED_HOST" "compute_v6 absent --quarantine-file still blocks on live shared host sentinel" "$TMPDIR/vfio_compute_v6" --quarantine-file "$TMPDIR/q_sentinel_absent" --bundle "$TMPDIR/missing_bundle.img"
  assert_rc_contains 70 "BLOCKED_QUARANTINE" "gsp_boot absent --quarantine-file still blocks on live shared host sentinel" "$TMPDIR/vfio_gsp_boot" --quarantine-file "$TMPDIR/q_sentinel_absent" --fwdir "$TMPDIR/missing_fwdir"
  assert_rc_contains 70 "BLOCKED_QUARANTINE" "gsp_boot physical blocks on live shared host sentinel before fwdir" "$TMPDIR/vfio_gsp_boot" --fwdir "$TMPDIR/missing_fwdir"
  assert_rc_contains 86 "QUARANTINED_HOST" "compute_v6 physical blocks on live shared host sentinel before bundle" "$TMPDIR/vfio_compute_v6" --bundle "$TMPDIR/missing_bundle.img"
fi

# 4E: Strict syscall trace validator (R8-B-P2-02 + R9-B-P2-02 + R9-B-P2-03 + R10-B-P2-01 + R11-B-P2-01..03:
# escape-safe containment, full write/fcntl live collection filter, monotonic inode-generation staging/published
# durability correlation, and symlink-aware target resolution)
SELFTEST_STRACE_EXPR='%file,close,fsync,ftruncate,dup,?dup2,dup3,fcntl,fallocate,write,pwrite64,writev,pwritev,pwritev2,copy_file_range,sendfile,splice,?close_range'

verify_selftest_strace() {
  log_file="$1"
  allow_dir="$2"
  req_dur="$3"
  awk -v sdir="$allow_dir" -v req="$req_dur" '
    function norm_path(p) {
      while (gsub(/\/\//, "/", p) > 0) {}
      while (gsub(/\/\.\//, "/", p) > 0) {}
      sub(/\/\.$/, "", p)
      if (length(p) > 1) sub(/\/+$/, "", p)
      return p
    }
    function path_in_sdir(p,    np, pref) {
      if (index(p, "\\") > 0) return 0
      if (index(p, "/../") > 0 || p ~ /\/\.\.$/) return 0
      np = norm_path(p)
      if (index(np, "/../") > 0 || np ~ /\/\.\.$/) return 0
      pref = sdir "/"
      if (index(np, pref) != 1) return 0
      return 1
    }
    function extract_quoted(str, arr,    n, i, slen, ch, inq, esc, cur) {
      n = 0
      inq = 0
      esc = 0
      cur = ""
      slen = length(str)
      for (i = 1; i <= slen; i++) {
        ch = substr(str, i, 1)
        if (!inq) {
          if (ch == "\"") { inq = 1; cur = ""; esc = 0 }
        } else {
          if (esc) { cur = cur "\\" ch; esc = 0 }
          else if (ch == "\\") { esc = 1 }
          else if (ch == "\"") { n++; arr[n] = cur; inq = 0 }
          else { cur = cur ch }
        }
      }
      if (inq || esc) return -1
      return n
    }
    function strip_quoted(str,    i, slen, ch, inq, esc, out) {
      inq = 0
      esc = 0
      out = ""
      slen = length(str)
      for (i = 1; i <= slen; i++) {
        ch = substr(str, i, 1)
        if (!inq) {
          if (ch == "\"") { inq = 1; esc = 0; out = out "\"\"" }
          else { out = out ch }
        } else {
          if (esc) { esc = 0 }
          else if (ch == "\\") { esc = 1 }
          else if (ch == "\"") { inq = 0 }
        }
      }
      return out
    }
    function parent_of(p,    idx, k) {
      p = norm_path(p)
      idx = 0
      for (k = length(p); k >= 1; k--) {
        if (substr(p, k, 1) == "/") { idx = k; break }
      }
      if (idx == 0) return "."
      if (idx == 1) return "/"
      return substr(p, 1, idx - 1)
    }
    function resolve_path(p, follow_last,    cur, hops, parts, nparts, i, built, nextp, rest, j, changed) {
      cur = norm_path(p)
      if (index(cur, "\\") > 0 || index(cur, "/../") > 0 || cur ~ /\/\.\.$/) return ""
      for (hops = 0; hops <= 16; hops++) {
        nparts = split(cur, parts, "/")
        built = ""
        changed = 0
        for (i = 2; i <= nparts; i++) {
          if (parts[i] == "") continue
          nextp = built "/" parts[i]
          if ((i < nparts || follow_last == 1) && (nextp in sym_target)) {
            if (hops == 16) return ""
            rest = ""
            for (j = i + 1; j <= nparts; j++) {
              if (parts[j] != "") rest = rest "/" parts[j]
            }
            cur = norm_path(sym_target[nextp] rest)
            if (index(cur, "\\") > 0 || index(cur, "/../") > 0 || cur ~ /\/\.\.$/) return ""
            changed = 1
            break
          }
          built = nextp
        }
        if (!changed) return cur
      }
      return ""
    }
    function clear_fd(p_id, fd_n,    k) {
      k = p_id ":" fd_n
      delete fd_gen[k]
      delete dir_fd[k]
      delete dir_fd_gen[k]
      delete dir_fd_pub_gen[k]
    }
    function invalidate_dir(p) {
      delete pending_dir[p]
      delete pending_dir_pid[p]
      delete pending_pub_gen[p]
      delete pending_pub_path[p]
    }
    function invalidate_gen(g,    p, d, dn, ds, i) {
      if (g == "" || g == 0) return
      delete gen_synced[g]
      if (g in gen_path) {
        p = gen_path[g]
        if ((p in path_gen) && path_gen[p] == g) {
          delete path_gen[p]
        }
        delete gen_path[g]
      }
      delete gen_role[g]
      dn = 0
      for (d in pending_pub_gen) {
        if (pending_pub_gen[d] == g) {
          dn++
          ds[dn] = d
        }
      }
      for (i = 1; i <= dn; i++) {
        invalidate_dir(ds[i])
      }
    }
    function invalidate_path(p) {
      if (p in path_gen) {
        invalidate_gen(path_gen[p])
      }
    }
    function invalidate_tree(p,    k, pref, gn, gs, dn, ds, i) {
      invalidate_path(p)
      invalidate_dir(p)
      pref = p "/"
      gn = 0
      for (k in path_gen) {
        if (index(k, pref) == 1) {
          gn++
          gs[gn] = path_gen[k]
        }
      }
      for (i = 1; i <= gn; i++) {
        invalidate_gen(gs[i])
      }
      dn = 0
      for (k in pending_dir) {
        if (index(k, pref) == 1) {
          dn++
          ds[dn] = k
        }
      }
      for (i = 1; i <= dn; i++) {
        invalidate_dir(ds[i])
      }
    }
    function clear_sym_tree(p,    k, pref, sn, ss, i) {
      delete sym_target[p]
      pref = p "/"
      sn = 0
      for (k in sym_target) {
        if (index(k, pref) == 1) {
          sn++
          ss[sn] = k
        }
      }
      for (i = 1; i <= sn; i++) {
        delete sym_target[ss[i]]
      }
    }
    function parse_nth_tok(b, n,    s, parts, cnt, tok) {
      s = b
      sub(/^[a-zA-Z0-9_]+\(/, "", s)
      sub(/\).*$/, "", s)
      cnt = split(s, parts, ",")
      if (n < 1 || n > cnt) return ""
      tok = parts[n]
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", tok)
      return tok
    }
    function parse_nth_fd(b, n,    tok) {
      tok = parse_nth_tok(b, n)
      if (tok ~ /^[0-9]+$/) return tok + 0
      return -1
    }
    function is_rename_exchange(b,    flg) {
      if (b ~ /RENAME_EXCHANGE/) return 1
      if (b ~ /^renameat2\(/) {
        flg = parse_nth_tok(b, 5)
        if (flg ~ /^(2|0x0*2|6|0x0*6)$/) return 1
      }
      return 0
    }
    BEGIN {
      sdir = norm_path(sdir)
      next_gen = 0
      dir_gen = 0
    }
    {
      line = $0
      if (line ~ /"\/sys\/|"\/dev\/vfio|"\/run\/|"\/var\/tmp\/|close\(999\)|EBADF/) {
        print "FORBIDDEN_LINE: " line > "/dev/stderr"
        bad = 1
      }
      pid = "0"
      body = line
      if (match(line, /^[0-9]+[[:space:]]+/)) {
        pid = substr(line, 1, RLENGTH)
        gsub(/[[:space:]]+$/, "", pid)
        body = substr(line, RLENGTH + 1)
      }
      unq = strip_quoted(body)
      rc = -9999
      if (unq ~ /\)[[:space:]]+=[[:space:]]+-?[0-9]+/) {
        rc_s = unq
        sub(/^.*\)[[:space:]]+=[[:space:]]+/, "", rc_s)
        if (match(rc_s, /^-?[0-9]+/)) {
          rc = substr(rc_s, 1, RLENGTH) + 0
        }
      }
      if (body ~ /^(openat2|openat|open)\(/) {
        nq = extract_quoted(body, qs)
        if (nq < 0) {
          print "MALFORMED_OPEN: " line > "/dev/stderr"
          bad = 1
        }
        if (rc >= 0) {
          clear_fd(pid, rc)
        }
        if (unq ~ /O_WRONLY|O_RDWR|O_CREAT|O_TRUNC|O_APPEND/) {
          if (nq < 1 || !path_in_sdir(qs[1])) {
            print "OUTSIDE_MUT_OPEN: " line > "/dev/stderr"
            bad = 1
          } else {
            fl = 1
            if ((unq ~ /O_NOFOLLOW/) || ((unq ~ /O_CREAT/) && (unq ~ /O_EXCL/))) fl = 0
            rp1 = resolve_path(qs[1], fl)
            if (rp1 == "" || !path_in_sdir(rp1)) {
              print "AMBIGUOUS_OR_OUTSIDE_OPEN: " line > "/dev/stderr"
              bad = 1
            } else if (rc >= 0) {
              if (fl == 0 && (rp1 in sym_target)) {
                print "SYMLINK_EXCL_CONFLICT: " line > "/dev/stderr"
                bad = 1
              } else {
                invalidate_path(rp1)
                if (req == 1 && unq ~ /O_WRONLY/ && unq ~ /O_CREAT/ && unq ~ /O_EXCL/ && unq ~ /O_NOFOLLOW/ && unq ~ /O_CLOEXEC/ && !(unq ~ /O_DIRECTORY/) && !(unq ~ /O_TMPFILE/)) {
                  next_gen++
                  path_gen[rp1] = next_gen
                  gen_role[next_gen] = "stage"
                  gen_path[next_gen] = rp1
                  fd_gen[pid ":" rc] = next_gen
                }
              }
            }
          }
        } else if (req == 1 && rc >= 0 && nq >= 1 && unq ~ /O_RDONLY/ && unq ~ /O_DIRECTORY/) {
          rp1 = resolve_path(qs[1], 1)
          if (rp1 == "") {
            print "AMBIGUOUS_DIR_OPEN: " line > "/dev/stderr"
            bad = 1
          } else if ((rp1 in pending_dir) && pending_dir_pid[rp1] == pid) {
            dir_fd[pid ":" rc] = rp1
            dir_fd_gen[pid ":" rc] = pending_dir[rp1]
            dir_fd_pub_gen[pid ":" rc] = pending_pub_gen[rp1]
          }
        }
      } else if (body ~ /^(unlinkat|unlink|mkdirat|mkdir|rmdir|creat|mknodat|mknod|fchmodat|chmod|truncate|truncate64)\(/) {
        nq = extract_quoted(body, qs)
        if (nq < 1 || !path_in_sdir(qs[1])) {
          print "OUTSIDE_MUT_SYSCALL: " line > "/dev/stderr"
          bad = 1
        } else {
          fl = 0
          if (body ~ /^(creat|truncate|truncate64|chmod)\(/ || (body ~ /^fchmodat\(/ && !(unq ~ /AT_SYMLINK_NOFOLLOW/))) fl = 1
          rp1 = resolve_path(qs[1], fl)
          if (rp1 == "" || !path_in_sdir(rp1)) {
            print "AMBIGUOUS_OR_OUTSIDE_SYSCALL: " line > "/dev/stderr"
            bad = 1
          } else if (body ~ /^creat\(/) {
            if (rc >= 0) {
              clear_fd(pid, rc)
              invalidate_path(rp1)
            }
          } else if (rc == 0) {
            if (body ~ /^(truncate|truncate64|mkdirat|mkdir|mknodat|mknod)\(/) {
              invalidate_path(rp1)
            }
            if (body ~ /^(unlinkat|unlink|rmdir)\(/) {
              invalidate_tree(rp1)
              clear_sym_tree(rp1)
            }
          }
        }
      } else if (body ~ /^(symlinkat|symlink|linkat|link)\(/) {
        nq = extract_quoted(body, qs)
        if (nq < 2 || !path_in_sdir(qs[1]) || !path_in_sdir(qs[2])) {
          print "OUTSIDE_MUT_LINK: " line > "/dev/stderr"
          bad = 1
        } else if (rc == 0) {
          if (body ~ /^(symlinkat|symlink)\(/) {
            rp2 = resolve_path(qs[2], 0)
            if (rp2 == "" || !path_in_sdir(rp2)) {
              print "AMBIGUOUS_SYMLINK_DEST: " line > "/dev/stderr"
              bad = 1
            } else {
              invalidate_path(rp2)
              sym_target[rp2] = norm_path(qs[1])
            }
          } else {
            lflg = (body ~ /^linkat\(/) ? parse_nth_tok(unq, 5) : ""
            fl1 = ((unq ~ /AT_SYMLINK_FOLLOW/) || (lflg ~ /^(1024|0x0*400)$/)) ? 1 : 0
            rp1 = resolve_path(qs[1], fl1)
            rp2 = resolve_path(qs[2], 0)
            if (rp1 == "" || rp2 == "" || !path_in_sdir(rp1) || !path_in_sdir(rp2)) {
              print "AMBIGUOUS_LINK: " line > "/dev/stderr"
              bad = 1
            } else {
              invalidate_path(rp1)
              invalidate_path(rp2)
              delete sym_target[rp2]
              if (fl1 == 0 && (rp1 in sym_target)) {
                sym_target[rp2] = sym_target[rp1]
              }
            }
          }
        }
      } else if (body ~ /^(renameat2|renameat|rename)\(/) {
        nq = extract_quoted(body, qs)
        if (nq < 2 || !path_in_sdir(qs[1]) || !path_in_sdir(qs[2])) {
          print "OUTSIDE_MUT_RENAME: " line > "/dev/stderr"
          bad = 1
        } else if (rc == 0) {
          r1 = resolve_path(qs[1], 0)
          r2 = resolve_path(qs[2], 0)
          if (r1 == "" || r2 == "" || !path_in_sdir(r1) || !path_in_sdir(r2)) {
            print "AMBIGUOUS_RENAME: " line > "/dev/stderr"
            bad = 1
          } else if (is_rename_exchange(unq)) {
            if (r1 != r2) {
              if (index(r2, r1 "/") == 1 || index(r1, r2 "/") == 1) {
                print "AMBIGUOUS_EXCHANGE: " line > "/dev/stderr"
                bad = 1
              } else {
                had_sym1 = (r1 in sym_target)
                sym1_val = had_sym1 ? sym_target[r1] : ""
                n_ms1 = 0
                pref1 = r1 "/"
                for (k in sym_target) {
                  if (index(k, pref1) == 1) {
                    n_ms1++
                    ms1_k[n_ms1] = k
                    ms1_v[n_ms1] = sym_target[k]
                  }
                }
                had_sym2 = (r2 in sym_target)
                sym2_val = had_sym2 ? sym_target[r2] : ""
                n_ms2 = 0
                pref2 = r2 "/"
                for (k in sym_target) {
                  if (index(k, pref2) == 1) {
                    n_ms2++
                    ms2_k[n_ms2] = k
                    ms2_v[n_ms2] = sym_target[k]
                  }
                }
                invalidate_tree(r1)
                invalidate_tree(r2)
                clear_sym_tree(r1)
                clear_sym_tree(r2)
                if (had_sym1) {
                  sym_target[r2] = sym1_val
                }
                for (i = 1; i <= n_ms1; i++) {
                  suf = substr(ms1_k[i], length(r1) + 1)
                  sym_target[r2 suf] = ms1_v[i]
                }
                if (had_sym2) {
                  sym_target[r1] = sym2_val
                }
                for (i = 1; i <= n_ms2; i++) {
                  suf = substr(ms2_k[i], length(r2) + 1)
                  sym_target[r1 suf] = ms2_v[i]
                }
              }
            }
          } else if (r1 != r2) {
            had_sym1 = (r1 in sym_target)
            sym1_val = had_sym1 ? sym_target[r1] : ""
            n_ms = 0
            pref1 = r1 "/"
            for (k in sym_target) {
              if (index(k, pref1) == 1) {
                n_ms++
                ms_k[n_ms] = k
                ms_v[n_ms] = sym_target[k]
              }
            }
            was_synced = 0
            sg = 0
            if (r1 in path_gen) {
              sg = path_gen[r1]
              if ((sg in gen_role) && gen_role[sg] == "stage" && (sg in gen_synced)) {
                was_synced = 1
              }
            }
            invalidate_tree(r2)
            clear_sym_tree(r2)
            clear_sym_tree(r1)
            if (req == 1 && was_synced && !(unq ~ /RENAME_WHITEOUT/)) {
              delete path_gen[r1]
              invalidate_dir(r1)
              path_gen[r2] = sg
              gen_role[sg] = "pub"
              gen_path[sg] = r2
              pdir = parent_of(r2)
              dir_gen++
              pending_dir[pdir] = dir_gen
              pending_dir_pid[pdir] = pid
              pending_pub_gen[pdir] = sg
              pending_pub_path[pdir] = r2
            } else {
              invalidate_tree(r1)
            }
            if (had_sym1) {
              sym_target[r2] = sym1_val
            }
            for (i = 1; i <= n_ms; i++) {
              suf = substr(ms_k[i], length(r1) + 1)
              sym_target[r2 suf] = ms_v[i]
            }
          }
        }
      } else if (body ~ /^(ftruncate|ftruncate64)\(/) {
        fd = parse_nth_fd(unq, 1)
        if (rc == 0 && fd >= 0 && ((pid ":" fd) in fd_gen)) {
          invalidate_gen(fd_gen[pid ":" fd])
        }
      } else if (body ~ /^(write|pwrite64|writev|pwritev|pwritev2|fallocate|copy_file_range|sendfile|splice)\(/) {
        if (body ~ /^(copy_file_range|splice)\(/) {
          fd = parse_nth_fd(unq, 3)
        } else {
          fd = parse_nth_fd(unq, 1)
        }
        if (fd >= 0 && ((pid ":" fd) in fd_gen)) {
          mut_ok = 0
          if (body ~ /^fallocate\(/ && rc == 0) mut_ok = 1
          else if (!(body ~ /^fallocate\(/) && rc > 0) mut_ok = 1
          if (mut_ok) {
            g = fd_gen[pid ":" fd]
            if ((g in gen_role) && gen_role[g] == "pub") {
              invalidate_gen(g)
            } else {
              delete gen_synced[g]
            }
          }
        }
      } else if (body ~ /^(dup|dup2|dup3)\(/ || (body ~ /^fcntl\(/ && unq ~ /F_DUPFD/)) {
        oldfd = parse_nth_fd(unq, 1)
        if (rc >= 0 && oldfd >= 0 && rc != oldfd) {
          clear_fd(pid, rc)
          if ((pid ":" oldfd) in fd_gen) {
            fd_gen[pid ":" rc] = fd_gen[pid ":" oldfd]
          }
          if ((pid ":" oldfd) in dir_fd) {
            dir_fd[pid ":" rc] = dir_fd[pid ":" oldfd]
            dir_fd_gen[pid ":" rc] = dir_fd_gen[pid ":" oldfd]
            dir_fd_pub_gen[pid ":" rc] = dir_fd_pub_gen[pid ":" oldfd]
          }
        }
      } else if (body ~ /^fsync\([0-9]+\)/) {
        fd = parse_nth_fd(unq, 1)
        if (req == 1 && rc == 0 && fd >= 0) {
          if ((pid ":" fd) in fd_gen) {
            g = fd_gen[pid ":" fd]
            if ((g in gen_role) && gen_role[g] == "stage" && (g in gen_path)) {
              p = gen_path[g]
              if ((p in path_gen) && path_gen[p] == g) {
                gen_synced[g] = 1
              }
            }
          }
          if ((pid ":" fd) in dir_fd) {
            d = dir_fd[pid ":" fd]
            dg = dir_fd_gen[pid ":" fd]
            pg = dir_fd_pub_gen[pid ":" fd]
            if ((d in pending_dir) && pending_dir[d] == dg && pending_dir_pid[d] == pid && pending_pub_gen[d] == pg && (pg in gen_synced) && (pg in gen_role) && gen_role[pg] == "pub" && (pg in gen_path) && (gen_path[pg] in path_gen) && path_gen[gen_path[pg]] == pg) {
              durable_chains++
              invalidate_dir(d)
              clear_fd(pid, fd)
            }
          }
        }
      } else if (body ~ /^close\([0-9]+\)/) {
        fd = parse_nth_fd(unq, 1)
        if (fd >= 0) {
          clear_fd(pid, fd)
        }
      } else if (body ~ /^close_range\(/) {
        fd1 = parse_nth_fd(unq, 1)
        fd2_tok = parse_nth_tok(unq, 2)
        fd2 = (fd2_tok == "~0U") ? 4294967295 : parse_nth_fd(unq, 2)
        cr_flg = parse_nth_tok(unq, 3)
        cr_closes = (cr_flg == "0" || cr_flg == "CLOSE_RANGE_UNSHARE" || cr_flg == "2" || cr_flg == "0x2")
        if (rc == 0 && cr_closes && fd1 >= 0 && fd2 >= fd1) {
          ppref = pid ":"
          n_cf = 0
          for (k in fd_gen) {
            if (index(k, ppref) == 1) {
              fn = substr(k, length(ppref) + 1) + 0
              if (fn >= fd1 && fn <= fd2) { n_cf++; cf_l[n_cf] = fn }
            }
          }
          for (k in dir_fd) {
            if (index(k, ppref) == 1) {
              fn = substr(k, length(ppref) + 1) + 0
              if (fn >= fd1 && fn <= fd2) { n_cf++; cf_l[n_cf] = fn }
            }
          }
          for (i = 1; i <= n_cf; i++) {
            clear_fd(pid, cf_l[i])
          }
        }
      }
    }
    END {
      if (bad) exit 1
      if (req == 1 && durable_chains < 1) {
        print "MISSING_CORRELATED_DURABLE_CHAIN" > "/dev/stderr"
        exit 2
      }
      exit 0
    }
  ' "$log_file"
}

assert_strace_rc() {
  exp_rc="$1"
  desc="$2"
  log_p="$3"
  allow_p="$4"
  req_d="$5"
  set +e
  verify_selftest_strace "$log_p" "$allow_p" "$req_d" 2>/dev/null
  got_rc=$?
  set -e
  if [ "$got_rc" -ne "$exp_rc" ]; then
    fail "$desc: expected rc=$exp_rc, got rc=$got_rc"
  fi
  if [ "$exp_rc" -ne 0 ]; then
    pass_neg=$((pass_neg + 1))
  fi
}

# Offline self-check of verify_selftest_strace against synthetic broken & valid traces
# (R8-B-P2-02 + R9-B-P2-02 + R9-B-P2-03 + R10-B-P2-01)
cat <<EOF > "$TMPDIR/syn_outside.log"
100 openat(AT_FDCWD, "/tmp/outside", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 1 "verify_selftest_strace rejects outside write /tmp/outside" "$TMPDIR/syn_outside.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_nodirsync.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects missing parent-dir fsync(4)" "$TMPDIR/syn_nodirsync.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_good.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 0 "verify_selftest_strace accepts valid correlated durable chain" "$TMPDIR/syn_good.log" "$TMPDIR/st_boot" 1

{
  cat "$TMPDIR/syn_good.log"
  printf '100 mkdirat(AT_FDCWD, "%s/st_boot/x\\"", 0700) = 0\n' "$TMPDIR"
  printf '100 openat(AT_FDCWD, "%s/st_boot/x\\"/../../outside", O_WRONLY|O_CREAT, 0600) = 5\n' "$TMPDIR"
} > "$TMPDIR/syn_escquote.log"
assert_strace_rc 1 "verify_selftest_strace rejects escaped-quote traversal" "$TMPDIR/syn_escquote.log" "$TMPDIR/st_boot" 1

{
  cat "$TMPDIR/syn_good.log"
  printf '100 openat2(AT_FDCWD, "/tmp/outside", {flags=O_WRONLY|O_CREAT, mode=0600}, 24) = 5\n'
} > "$TMPDIR/syn_openat2.log"
assert_strace_rc 1 "verify_selftest_strace rejects outside openat2" "$TMPDIR/syn_openat2.log" "$TMPDIR/st_boot" 1

{
  cat "$TMPDIR/syn_good.log"
  printf '100 rmdir("/tmp/outside") = 0\n'
} > "$TMPDIR/syn_rmdir.log"
assert_strace_rc 1 "verify_selftest_strace rejects outside rmdir" "$TMPDIR/syn_rmdir.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_replace_nosync.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 unlinkat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects replaced unsynced staging file" "$TMPDIR/syn_replace_nosync.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_reused_rename.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q1", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/sub/q2", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/sub", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects consumed gen crediting second unsynced rename" "$TMPDIR/syn_reused_rename.log" "$TMPDIR/st_boot" 1

# R10-B-P2-01 regression controls: open-fd replacement (neither/old/new) + truncate/ftruncate/write after fsync
cat <<EOF > "$TMPDIR/syn_stale_fd_replace_none.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 unlinkat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 5
100 close(3) = 0
100 close(5) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects replaced file when neither fd synced" "$TMPDIR/syn_stale_fd_replace_none.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_stale_fd_replace_old.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 unlinkat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 5
100 fsync(3) = 0
100 close(3) = 0
100 close(5) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects stale unlinked fd 3 fsync crediting replacement fd 5" "$TMPDIR/syn_stale_fd_replace_old.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_stale_fd_replace_new.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 unlinkat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 5
100 fsync(5) = 0
100 close(3) = 0
100 close(5) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 0 "verify_selftest_strace accepts replacement fd 5 fsync on current generation" "$TMPDIR/syn_stale_fd_replace_new.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_truncate_after_fsync.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 truncate("$TMPDIR/st_boot/q.tmp.100.1.abcd", 0) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects truncate invalidating staging durability" "$TMPDIR/syn_truncate_after_fsync.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_ftruncate_after_fsync.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 ftruncate(3, 0) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects ftruncate invalidating staging durability" "$TMPDIR/syn_ftruncate_after_fsync.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_write_after_fsync.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 write(3, "x", 1) = 1
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects write after fsync invalidating staging durability" "$TMPDIR/syn_write_after_fsync.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_normpath_truncate.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 truncate("$TMPDIR/st_boot//q.tmp.100.1.abcd", 0) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects normalized-path truncate invalidating durability" "$TMPDIR/syn_normpath_truncate.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_owronly_mutate.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY) = 5
100 close(5) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects non-staging O_WRONLY open after fsync" "$TMPDIR/syn_owronly_mutate.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_unlink_no_reopen.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 unlinkat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", 0) = 0
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects unlinked staging file synced after unlink" "$TMPDIR/syn_unlink_no_reopen.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_rename_overwrite_stage.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/other", AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", 0) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects rename overwriting synced staging path" "$TMPDIR/syn_rename_overwrite_stage.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_rename_double_consume.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q1", 0) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/sub/q2", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/sub", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects rename double-consuming prior synced staging gen" "$TMPDIR/syn_rename_double_consume.log" "$TMPDIR/st_boot" 1

# R11-B-P2-01..03 regression controls: write/pwrite/fcntl dup + post-rename destination mutation + symlink-mediated mutation
cat <<EOF > "$TMPDIR/syn_pwrite_after_fsync.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 pwrite64(3, "x", 1, 0) = 1
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects pwrite64 after fsync" "$TMPDIR/syn_pwrite_after_fsync.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_fcntl_dup_ftrunc.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 fcntl(3, F_DUPFD_CLOEXEC, 6) = 6
100 ftruncate(6, 0) = 0
100 close(6) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects fcntl(F_DUPFD) followed by ftruncate on duplicate fd" "$TMPDIR/syn_fcntl_dup_ftrunc.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_write_then_fsync.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 write(3, "a", 1) = 1
100 fsync(3) = 0
100 write(3, "b", 1) = 1
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 0 "verify_selftest_strace accepts staging write followed by fresh fsync" "$TMPDIR/syn_write_then_fsync.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_dest_truncate_before_dirsync.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 truncate("$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects truncate(Q,0) between rename and dir fsync" "$TMPDIR/syn_dest_truncate_before_dirsync.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_dest_replace_unsynced_before_dirsync.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.2.ef01", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 5
100 close(5) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.2.ef01", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects unsynced replacement over Q before dir fsync" "$TMPDIR/syn_dest_replace_unsynced_before_dirsync.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_dest_ftruncate_openfd_before_dirsync.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 ftruncate(3, 0) = 0
100 close(3) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects ftruncate on still-open published fd before dir fsync" "$TMPDIR/syn_dest_ftruncate_openfd_before_dirsync.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_dest_write_openfd_before_dirsync.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 write(3, "x", 1) = 1
100 close(3) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects write on still-open published fd before dir fsync" "$TMPDIR/syn_dest_write_openfd_before_dirsync.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_dest_unlink_before_dirsync.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 unlinkat(AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects unlink(Q) before dir fsync" "$TMPDIR/syn_dest_unlink_before_dirsync.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_dest_early_dirfd_replace.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.2.ef01", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 5
100 close(5) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.2.ef01", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects earlier dirfd fsync after unsynced replacement over Q" "$TMPDIR/syn_dest_early_dirfd_replace.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_symlink_after_fsync_truncate.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 symlinkat("$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/alias_after") = 0
100 truncate("$TMPDIR/st_boot/alias_after", 0) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects symlink-after-fsync truncate(A,0)" "$TMPDIR/syn_symlink_after_fsync_truncate.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_symlink_before_open_truncate.log"
100 symlinkat("$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/alias_before") = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 truncate("$TMPDIR/st_boot/alias_before", 0) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects symlink-before-open truncate(A,0)" "$TMPDIR/syn_symlink_before_open_truncate.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_symlink_chain_truncate.log"
100 symlinkat("$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/alias_1") = 0
100 symlinkat("$TMPDIR/st_boot/alias_1", AT_FDCWD, "$TMPDIR/st_boot/alias_2") = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 truncate("$TMPDIR/st_boot/alias_2", 0) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects chained symlink truncate(B,0)" "$TMPDIR/syn_symlink_chain_truncate.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_symlink_dest_truncate.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 symlinkat("$TMPDIR/st_boot/q", AT_FDCWD, "$TMPDIR/st_boot/alias_q") = 0
100 truncate("$TMPDIR/st_boot/alias_q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects symlink truncate(A->Q,0) before dir fsync" "$TMPDIR/syn_symlink_dest_truncate.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_symlink_dir_truncate.log"
100 symlinkat("$TMPDIR/st_boot/sub", AT_FDCWD, "$TMPDIR/st_boot/dlink") = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/sub/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 truncate("$TMPDIR/st_boot/dlink/q.tmp.100.1.abcd", 0) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/sub/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/sub/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/sub", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects directory-symlink truncate" "$TMPDIR/syn_symlink_dir_truncate.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_symlink_open_owronly.log"
100 symlinkat("$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/alias_wr") = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/alias_wr", O_WRONLY) = 5
100 close(5) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace rejects symlink-mediated O_WRONLY open after fsync" "$TMPDIR/syn_symlink_open_owronly.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_symlink_loop_ambiguous.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
100 symlinkat("$TMPDIR/st_boot/loop_b", AT_FDCWD, "$TMPDIR/st_boot/loop_a") = 0
100 symlinkat("$TMPDIR/st_boot/loop_a", AT_FDCWD, "$TMPDIR/st_boot/loop_b") = 0
100 truncate("$TMPDIR/st_boot/loop_a", 0) = -1 ELOOP
EOF
assert_strace_rc 1 "verify_selftest_strace rejects ambiguous symlink loop resolution" "$TMPDIR/syn_symlink_loop_ambiguous.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_unrelated_symlink_ok.log"
100 symlinkat("$TMPDIR/st_boot/other_missing", AT_FDCWD, "$TMPDIR/st_boot/link_other") = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
100 unlinkat(AT_FDCWD, "$TMPDIR/st_boot/link_other", 0) = 0
EOF
assert_strace_rc 0 "verify_selftest_strace preserves valid chain alongside isolated symlink fixture" "$TMPDIR/syn_unrelated_symlink_ok.log" "$TMPDIR/st_boot" 1

# R12-A-P2-04 & R12-A-P2-05 regression controls: CLOSE_RANGE_CLOEXEC + linkat hardlink of symlink + RENAME_EXCHANGE symlink swap
cat <<EOF > "$TMPDIR/syn_close_range_cloexec_write.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 close_range(3, 3, CLOSE_RANGE_CLOEXEC) = 0
100 write(3, "q", 1) = 1
100 close(3) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace preserves live fd tracking on CLOSE_RANGE_CLOEXEC before write" "$TMPDIR/syn_close_range_cloexec_write.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_close_range_cloexec_num.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 close_range(3, 3, 4) = 0
100 write(3, "q", 1) = 1
100 close(3) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace preserves live fd tracking on numeric CLOSE_RANGE_CLOEXEC (4)" "$TMPDIR/syn_close_range_cloexec_num.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_close_range_actual_close.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 close_range(3, 3, 0) = 0
100 fsync(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace clears fd tracking on real close_range(3, 3, 0)" "$TMPDIR/syn_close_range_actual_close.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_symlink_linkat_truncate.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 symlinkat("$TMPDIR/st_boot/q", AT_FDCWD, "$TMPDIR/st_boot/sym_a") = 0
100 linkat(AT_FDCWD, "$TMPDIR/st_boot/sym_a", AT_FDCWD, "$TMPDIR/st_boot/sym_b", 0) = 0
100 truncate("$TMPDIR/st_boot/sym_b", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace preserves symlink target across linkat(A,B,0) before truncate(B,0)" "$TMPDIR/syn_symlink_linkat_truncate.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_symlink_linkat_pre_truncate.log"
100 symlinkat("$TMPDIR/st_boot/q", AT_FDCWD, "$TMPDIR/st_boot/pre_a") = 0
100 linkat(AT_FDCWD, "$TMPDIR/st_boot/pre_a", AT_FDCWD, "$TMPDIR/st_boot/pre_b", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 truncate("$TMPDIR/st_boot/pre_b", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace preserves pre-created linkat(A,B,0) symlink alias before truncate(B,0)" "$TMPDIR/syn_symlink_linkat_pre_truncate.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_symlink_exchange_truncate.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 symlinkat("$TMPDIR/st_boot/q", AT_FDCWD, "$TMPDIR/st_boot/ex_a") = 0
100 symlinkat("$TMPDIR/st_boot/q", AT_FDCWD, "$TMPDIR/st_boot/ex_b") = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/ex_a", AT_FDCWD, "$TMPDIR/st_boot/ex_b", RENAME_EXCHANGE) = 0
100 truncate("$TMPDIR/st_boot/ex_a", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace preserves symlink targets across RENAME_EXCHANGE before truncate" "$TMPDIR/syn_symlink_exchange_truncate.log" "$TMPDIR/st_boot" 1

cat <<EOF > "$TMPDIR/syn_symlink_exchange_asym.log"
100 openat(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC, 0600) = 3
100 fsync(3) = 0
100 close(3) = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/q.tmp.100.1.abcd", AT_FDCWD, "$TMPDIR/st_boot/q", 0) = 0
100 symlinkat("$TMPDIR/st_boot/q", AT_FDCWD, "$TMPDIR/st_boot/ex_sym") = 0
100 renameat2(AT_FDCWD, "$TMPDIR/st_boot/ex_sym", AT_FDCWD, "$TMPDIR/st_boot/ex_reg", RENAME_EXCHANGE) = 0
100 truncate("$TMPDIR/st_boot/ex_reg", 0) = 0
100 openat(AT_FDCWD, "$TMPDIR/st_boot", O_RDONLY|O_DIRECTORY|O_CLOEXEC) = 4
100 fsync(4) = 0
100 close(4) = 0
EOF
assert_strace_rc 2 "verify_selftest_strace swaps asymmetric symlink mapping across RENAME_EXCHANGE" "$TMPDIR/syn_symlink_exchange_asym.log" "$TMPDIR/st_boot" 1

# R11-B-P2-01 collection-filter regression check: ensure live strace collects every checked write/fcntl/dup/trunc syscall
for req_sc in %file close fsync ftruncate dup dup3 fcntl fallocate write pwrite64 writev pwritev pwritev2 copy_file_range sendfile splice; do
  case ",$SELFTEST_STRACE_EXPR," in
    *",$req_sc,"*) ;;
    *) fail "SELFTEST_STRACE_EXPR missing required syscall token: $req_sc" ;;
  esac
done
if [ -r "$0" ]; then
  if grep -E '^[[:space:]]*strace -f -e trace=' "$0" | grep -qv 'trace="\$SELFTEST_STRACE_EXPR"'; then
    fail "live selftest strace invocation drifted from SELFTEST_STRACE_EXPR"
  fi
fi

strace_ok=0
if command -v strace >/dev/null 2>&1; then
  set +e
  strace -e trace=exit,exit_group -o "$TMPDIR/strace_probe.log" "$TMPDIR/vfio_probe" --preflight-only --reset-method "$TMPDIR/rst_empty" >/dev/null 2>&1
  st_probe_rc=$?
  set -e
  if [ "$st_probe_rc" -eq 0 ] && grep -q 'exited with 0' "$TMPDIR/strace_probe.log"; then
    strace_ok=1
  fi
fi
if [ "$strace_ok" -eq 1 ]; then
  if [ "$host_quar" -eq 0 ]; then
    for pair in "vfio_compute_v6 21 --bundle $TMPDIR/missing_bundle.img" "vfio_gsp_boot 21 --fwdir $TMPDIR/missing_fwdir"; do
      set -- $pair
      vtool="$1"; exp_rc="$2"; shift 2
      stlog="$TMPDIR/strace_${vtool}_qadm.log"
      set +e
      strace -e trace=newfstatat,lstat,openat -o "$stlog" "$TMPDIR/$vtool" --quarantine-file "$TMPDIR/q_sentinel_absent" "$@" >/dev/null 2>&1
      tr_rc=$?
      set -e
      [ "$tr_rc" -eq "$exp_rc" ] || fail "$vtool strace physical admission expected rc=$exp_rc, got rc=$tr_rc"
      ln_can=$(grep -n '"/run/omega-vfio-quarantine-000f-01-00.0".*AT_SYMLINK_NOFOLLOW' "$stlog" | head -n1 | cut -d: -f1)
      ln_leg=$(grep -n '"/var/tmp/omega_vfio_gb20b.quarantine".*AT_SYMLINK_NOFOLLOW' "$stlog" | head -n1 | cut -d: -f1)
      ln_ext=$(grep -n "\"$TMPDIR/q_sentinel_absent\".*AT_SYMLINK_NOFOLLOW" "$stlog" | head -n1 | cut -d: -f1)
      [ -n "$ln_can" ] || fail "$vtool physical admission with custom --quarantine-file skipped canonical /run sentinel"
      [ -n "$ln_leg" ] || fail "$vtool physical admission with custom --quarantine-file skipped legacy /var/tmp sentinel"
      [ -n "$ln_ext" ] || fail "$vtool physical admission skipped custom --quarantine-file"
      [ "$ln_can" -lt "$ln_leg" ] && [ "$ln_leg" -lt "$ln_ext" ] || fail "$vtool sentinel check order broken: can=$ln_can leg=$ln_leg ext=$ln_ext"
      if grep -qE '/dev/vfio|/sys/' "$stlog"; then fail "$vtool accessed /dev/vfio or /sys/ during offline absent-custom check"; fi
      pass_trace=$((pass_trace + 1))
    done
  fi
  for pair in "vfio_gsp_boot --selftest $TMPDIR/st_boot" "vfio_compute_v6 selftest $TMPDIR/st_v6"; do
    set -- $pair
    vtool="$1"; sflag="$2"; sdir="$3"
    stlog="$TMPDIR/strace_${vtool}_selftest.log"
    set +e
    strace -f -e trace="$SELFTEST_STRACE_EXPR" -o "$stlog" "$TMPDIR/$vtool" "$sflag" --selftest-dir "$sdir" >/dev/null 2>&1
    tr_rc=$?
    set -e
    [ "$tr_rc" -eq 0 ] || fail "$vtool $sflag --selftest-dir strace failed rc=$tr_rc"
    grep -q 'write(' "$stlog" || fail "$vtool $sflag live trace missed write() events (collection filter broken)"
    verify_selftest_strace "$stlog" "$sdir" 1 || fail "$vtool $sflag trace failed strict containment/durability check"
    pass_trace=$((pass_trace + 1))
  done
  stlog_h="$TMPDIR/strace_vfio_v6_selftest.log"
  set +e
  strace -f -e trace="$SELFTEST_STRACE_EXPR" -o "$stlog_h" "$TMPDIR/vfio_v6_selftest" --v6-bin "$TMPDIR/vfio_compute_v6" --guard-bin "$TMPDIR/gb10_vfio_guard" --selftest-dir "$TMPDIR/st_host" >/dev/null 2>&1
  tr_rc=$?
  set -e
  [ "$tr_rc" -eq 0 ] || fail "vfio_v6_selftest --selftest-dir strace failed rc=$tr_rc"
  grep -q 'write(' "$stlog_h" || fail "vfio_v6_selftest live trace missed write() events (collection filter broken)"
  verify_selftest_strace "$stlog_h" "$TMPDIR/st_host" 1 || fail "vfio_v6_selftest trace failed strict containment/durability check"
  pass_trace=$((pass_trace + 1))
fi

assert_rc 22 "vfio_probe unknown flag" "$TMPDIR/vfio_probe" --bogus
assert_rc 22 "vfio_probe missing --reset-method value" "$TMPDIR/vfio_probe" --reset-method

assert_rc 22 "v6_selftest unknown flag" "$TMPDIR/vfio_v6_selftest" --bogus
assert_rc 22 "v6_selftest missing --v6-bin value" "$TMPDIR/vfio_v6_selftest" --v6-bin
assert_rc 22 "v6_selftest missing --selftest-dir value" "$TMPDIR/vfio_v6_selftest" --selftest-dir
assert_rc 22 "v6_selftest duplicate --selftest-dir" "$TMPDIR/vfio_v6_selftest" --selftest-dir "$TMPDIR/st_host" --selftest-dir "$TMPDIR/st_host"

printf 'not executable\n' > "$TMPDIR/nonexec_probe"
chmod 644 "$TMPDIR/nonexec_probe"

assert_rc 81 "gb10_vfio_guard no args usage" "$TMPDIR/gb10_vfio_guard"
assert_rc 81 "gb10_vfio_guard missing --probe-bin value" "$TMPDIR/gb10_vfio_guard" --probe-bin
assert_rc_contains 81 "reason=missing_probe_bin" "gb10_vfio_guard --check-only requires --probe-bin" "$TMPDIR/gb10_vfio_guard" --check-only
assert_rc_contains 81 "reason=missing_probe_bin" "gb10_vfio_guard cmd requires --probe-bin unless disabled" "$TMPDIR/gb10_vfio_guard" -- /bin/true
assert_rc_contains 81 "reason=probe_bin_not_absolute" "gb10_vfio_guard rejects relative --probe-bin path" "$TMPDIR/gb10_vfio_guard" --check-only --probe-bin ./vfio_probe
assert_rc_contains 81 "reason=probe_bin_not_regular_file" "gb10_vfio_guard rejects directory as --probe-bin" "$TMPDIR/gb10_vfio_guard" --check-only --probe-bin "$TMPDIR"
assert_rc_contains 81 "reason=probe_bin_not_regular_file" "gb10_vfio_guard rejects missing --probe-bin file" "$TMPDIR/gb10_vfio_guard" --check-only --probe-bin "$TMPDIR/no_such_probe"
assert_rc_contains 81 "reason=probe_bin_not_executable" "gb10_vfio_guard rejects non-executable regular file" "$TMPDIR/gb10_vfio_guard" --check-only --probe-bin "$TMPDIR/nonexec_probe"

assert_rc 1 "fwprep no args usage" "$TMPDIR/fwprep"
assert_rc 1 "fwprep missing fwfile" "$TMPDIR/fwprep" "$TMPDIR/missing_fw.bin" "$TMPDIR" "$TMPDIR/fw_out"

echo "  NEG_CTRL PASS ($pass_neg fail-closed negative controls, $pass_trace syscall trace controls)"

if [ -x "$INSPECTOR" ]; then
  echo "=== Stage 5: omega-inspector scan --strict ==="
  insp_cnt=0
  for src in "$SCRIPT_DIR"/*.om "$SCRIPT_DIR"/gsp_ref/*.om; do
    iout=$("$INSPECTOR" scan "$src" --strict) || fail "omega-inspector failed on $src: $iout"
    insp_cnt=$((insp_cnt + 1))
  done
  echo "  INSPECTOR PASS ($insp_cnt/22 .om files CLEAN)"
fi

echo "OMEGA_SPARK_VFIO_HOST_GATE: PASS compiled=$pass_compile selftests=$pass_selftest preflights=$pass_preflight neg_ctrls=$pass_neg trace_ctrls=$pass_trace hardware=NOT_RUN scope=HOST_VERIFIED"
