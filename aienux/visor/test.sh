#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# aienux/visor/test.sh TEST_OUT: run Visor happy-path and adversarial suites against TEST_OUT/kernel.efi.
# Emulated (QEMU virt), not physical hardware.
set -eu
[ -s "${1:-}/kernel.efi" ] || { echo "usage: aienux/visor/test.sh TEST_OUT (made by seed/a0/test.sh)" >&2; exit 2; }
W=$(cd "$1" && pwd)
R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$R"
V="$W/visor"
rm -rf "$V"
mkdir -p "$V"

# Build the pure-Omega artifact forger for synthetic boundary and syscall-limit tests.
{ echo om2; for f in om/tls/sha2.om protocol/omnet/om/sha512/sha512.om protocol/omnet/om/ed25519/ed25519.om \
  aienux/crates/aienos-artifact/artifact.om seed/a0/forge.om; do grep -vx om2 "$f"; done; } > "$V/forge.src"
seed/out/omc < "$V/forge.src" > "$V/forge"
chmod +x "$V/forge"

le4() {
  printf "\\$(printf '%03o' $(($1 & 255)))\\$(printf '%03o' $((($1 >> 8) & 255)))\\$(printf '%03o' $((($1 >> 16) & 255)))\\$(printf '%03o' $((($1 >> 24) & 255)))"
}

h256() { sha256sum "$1" | cut -c1-64; }

# Forge a valid dp=17 (69,632-byte data cap) exit-0 artifact for >64 KiB pg_copy boundary tests.
printf 'd2800000\nd2800048\nd4000001\n' > "$V/exit0.hex"
sh seed/rung0/load0.sh "$V/exit0.hex" "$V/exit0.bin"
{ printf 'F'; le4 12; cat "$V/exit0.bin"; head -c 69632 /dev/zero; } | "$V/forge" > "$V/big.AIEN"

# Forge a valid calls=1 artifact that makes two syscalls (SYS_PUTC(0) then SYS_EXIT(0)) -> pg_end = 4.
printf 'd2800000\nd2800088\nd4000001\nd2800000\nd2800048\nd4000001\n' > "$V/twocalls.hex"
sh seed/rung0/load0.sh "$V/twocalls.hex" "$V/twocalls.bin"
{ printf 'C'; le4 1; le4 24; cat "$V/twocalls.bin"; head -c 4096 /dev/zero; } | "$V/forge" > "$V/toomany.AIEN"

# Deterministic 65,536-byte and 65,537-byte inputs (differ at byte 65,536).
head -c 65536 /dev/zero | tr '\000' 'A' > "$V/in64k.bin"
{ cat "$V/in64k.bin"; printf 'B'; } > "$V/in64k1.bin"

H_SEEDA0=$(h256 seed/a0/programs/P02.AIEN)
H_BADSIG=$(h256 seed/a0/programs/P04.AIEN)
H_LINUX=$(h256 seed/a0/programs/P10.AIEN)
H_PAGEA0=$(h256 seed/a0/seedA0.hex)
H_TINY=$(h256 aienux/visor/tiny)
H_TINY_UP=$(printf '%s' "$H_TINY" | tr 'a-f' 'A-F')
H_BIG=$(h256 "$V/big.AIEN")
H_IN64K=$(h256 "$V/in64k.bin")
H_IN64K1=$(h256 "$V/in64k1.bin")
H_TOOMANY=$(h256 "$V/toomany.AIEN")

SEED_OBJS="seed/a0/programs/P02.AIEN seed/a0/programs/P04.AIEN seed/a0/programs/P05.AIEN \
  seed/a0/programs/P06.AIEN seed/a0/programs/P07.AIEN seed/a0/programs/P08.AIEN \
  seed/a0/programs/P09.AIEN seed/a0/programs/P10.AIEN seed/a0/programs/P11.AIEN \
  seed/a0/seedA0.hex seed/rung0/seed0.hex seed/rung1/hex1.hex \
  aienux/visor/seed0-changed.hex aienux/visor/tiny"

SEED_OBJS_REV="aienux/visor/tiny aienux/visor/seed0-changed.hex seed/rung1/hex1.hex \
  seed/rung0/seed0.hex seed/a0/seedA0.hex seed/a0/programs/P11.AIEN \
  seed/a0/programs/P10.AIEN seed/a0/programs/P09.AIEN seed/a0/programs/P08.AIEN \
  seed/a0/programs/P07.AIEN seed/a0/programs/P06.AIEN seed/a0/programs/P05.AIEN \
  seed/a0/programs/P04.AIEN seed/a0/programs/P02.AIEN"

# Prepare list files for all test cases.
cp aienux/visor/seed.list "$V/seed_list.list"
cp aienux/visor/seed.list "$V/seed_list_rev.list"
sed 's/^is seed0 .*/is seed0 0000000000000000000000000000000000000000000000000000000000000000/' aienux/visor/seed.list > "$V/bad_is.list"
cp aienux/visor/seed.list "$V/bad_missing_obj.list"

cat > "$V/bad_fails.list" <<EOF
take seedA0 $H_SEEDA0
take page.a0 $H_PAGEA0
fails seedA0 page.a0 1024
EOF

cat > "$V/bad_fails_real.list" <<EOF
take seedA0 $H_SEEDA0
take page.a0 $H_PAGEA0
fails seedA0 page.a0 work 1024
EOF

cat > "$V/bad_nonart.list" <<EOF
take tiny $H_TINY
run tiny tiny > out work 16 bytes 4
EOF

printf 'take tiny %s\r\n' "$H_TINY" > "$V/bad_crlf.list"

cat > "$V/bad_num.list" <<EOF
take seedA0 $H_SEEDA0
take page.a0 $H_PAGEA0
run seedA0 page.a0 > a0 work 99999999 bytes 448
EOF

cat > "$V/bad_same.list" <<EOF
take a $H_PAGEA0
take b $H_TINY
same a b
EOF

cat > "$V/bad_upper_hex.list" <<EOF
take tiny $H_TINY_UP
EOF

cat > "$V/bad_unknown.list" <<EOF
take page.a0 $H_PAGEA0
run nope page.a0 > out work 1024 bytes 448
EOF

cat > "$V/bad_keep_limit.list" <<EOF
take seedA0 $H_SEEDA0
take page.a0 $H_PAGEA0
run seedA0 page.a0 > a0 work 1024 bytes 99999
EOF

cat > "$V/exact_65536.list" <<EOF
take big $H_BIG
take in64k $H_IN64K
run big in64k > out work 0 bytes 65536
same out in64k
EOF

# Adversarial cases from visor-check/RESULT.md (items 1-5 + shared stopped message).
cat > "$V/adv_stale_take.list" <<EOF
take seedA0 $H_SEEDA0
take ghost
same seedA0 ghost
EOF

cat > "$V/adv_extra_take.list" <<EOF
take tiny $H_TINY garbage extra
same tiny tiny
EOF

cat > "$V/adv_over_65537.list" <<EOF
take big $H_BIG
take in64k1 $H_IN64K1
run big in64k1 > out work 0 bytes 65537
same out in64k1
EOF

cat > "$V/adv_rebind.list" <<EOF
take x $H_PAGEA0
take x $H_TINY
is x $H_PAGEA0
EOF

cat > "$V/adv_rebind_run.list" <<EOF
take seedA0 $H_SEEDA0
take page.a0 $H_PAGEA0
run seedA0 page.a0 > page.a0 work 1024 bytes 448
EOF

cat > "$V/adv_fails_word.list" <<EOF
take bad.signature $H_BADSIG
take tiny $H_TINY
fails bad.signature tiny BANANAS 16
EOF

# 16,402-byte LIST (> 16,384)
awk 'BEGIN { for (i = 0; i < 205; i++) printf "# %077d\n", i; print "say ok" }' > "$V/adv_oversized_list.list"
[ "$(wc -c < "$V/adv_oversized_list.list")" -gt 16384 ]

# 0-byte LIST
: > "$V/adv_empty_list.list"

cat > "$V/adv_stopped_calls.list" <<EOF
take too.many $H_TOOMANY
take linux.call $H_LINUX
take tiny $H_TINY
fails too.many tiny work 16
fails linux.call tiny work 16
EOF

boot_case() {
  name="$1"
  list="$2"
  shift 2
  img="$V/$name.img"
  raw="$V/$name.raw"
  log="$V/$name.log"
  rm -f "$img" "$raw" "$log"
  truncate -s 64M "$img"
  mformat -i "$img" -F ::
  mmd -i "$img" ::/EFI ::/EFI/BOOT ::/EFI/VISOR
  mcopy -i "$img" "$W/kernel.efi" ::/EFI/BOOT/BOOTAA64.EFI
  mcopy -i "$img" "$list" ::/EFI/VISOR/LIST
  idx=0
  for obj in "$@"; do
    mcopy -i "$img" "$obj" "::/EFI/VISOR/O$(printf '%02d' "$idx")"
    idx=$((idx + 1))
  done
  timeout 100 qemu-system-aarch64 -M virt,gic-version=3,its=on,virtualization=on -cpu max -smp 4 -m 2048 -display none \
    -bios "${A64EFI_CODE:-/usr/share/qemu-efi-aarch64/QEMU_EFI.fd}" -drive if=none,id=d0,format=raw,file="$img" \
    -device virtio-blk-device,drive=d0 -net none -serial file:"$raw" -monitor none -no-reboot </dev/null >/dev/null 2>&1 || true
  tr -d '\r' < "$raw" > "$log"
  rm -f "$img"
}

# Run all 23 cases in bounded parallel batches.
boot_case seed_list "$V/seed_list.list" $SEED_OBJS &
boot_case seed_list_rev "$V/seed_list_rev.list" $SEED_OBJS_REV &
boot_case bad_is "$V/bad_is.list" $SEED_OBJS &
boot_case bad_missing_obj "$V/bad_missing_obj.list" seed/a0/programs/P02.AIEN &
boot_case bad_fails "$V/bad_fails.list" seed/a0/programs/P02.AIEN seed/a0/seedA0.hex &
boot_case bad_fails_real "$V/bad_fails_real.list" seed/a0/programs/P02.AIEN seed/a0/seedA0.hex &
wait

boot_case bad_nonart "$V/bad_nonart.list" aienux/visor/tiny &
boot_case bad_crlf "$V/bad_crlf.list" aienux/visor/tiny &
boot_case bad_num "$V/bad_num.list" seed/a0/programs/P02.AIEN seed/a0/seedA0.hex &
boot_case bad_same "$V/bad_same.list" seed/a0/seedA0.hex aienux/visor/tiny &
boot_case bad_upper_hex "$V/bad_upper_hex.list" aienux/visor/tiny &
boot_case bad_unknown "$V/bad_unknown.list" seed/a0/seedA0.hex &
wait

boot_case bad_keep_limit "$V/bad_keep_limit.list" seed/a0/programs/P02.AIEN seed/a0/seedA0.hex &
boot_case exact_65536 "$V/exact_65536.list" "$V/big.AIEN" "$V/in64k.bin" &
boot_case adv_stale_take "$V/adv_stale_take.list" seed/a0/programs/P02.AIEN &
boot_case adv_extra_take "$V/adv_extra_take.list" aienux/visor/tiny &
boot_case adv_over_65537 "$V/adv_over_65537.list" "$V/big.AIEN" "$V/in64k1.bin" &
boot_case adv_rebind "$V/adv_rebind.list" seed/a0/seedA0.hex aienux/visor/tiny &
wait

boot_case adv_rebind_run "$V/adv_rebind_run.list" seed/a0/programs/P02.AIEN seed/a0/seedA0.hex &
boot_case adv_fails_word "$V/adv_fails_word.list" seed/a0/programs/P04.AIEN aienux/visor/tiny &
boot_case adv_oversized_list "$V/adv_oversized_list.list" aienux/visor/tiny &
boot_case adv_empty_list "$V/adv_empty_list.list" aienux/visor/tiny &
boot_case adv_stopped_calls "$V/adv_stopped_calls.list" "$V/toomany.AIEN" seed/a0/programs/P10.AIEN aienux/visor/tiny &
wait

bad=0
passed=0
total=0

check_case() {
  name="$1"
  want1="$2"
  forbid="$3"
  desc="$4"
  want2="${5:-}"
  total=$((total + 1))
  log="$V/$name.log"
  ok=1
  grep -Fq "$want1" "$log" || ok=0
  if [ -n "$want2" ]; then
    grep -Fq "$want2" "$log" || ok=0
  fi
  if grep -Eq "$forbid" "$log"; then
    ok=0
  fi
  if [ "$ok" -eq 1 ]; then
    passed=$((passed + 1))
    echo "PASS $name ($desc)"
  else
    bad=1
    got=$(grep -E '^(VISOR |PROGRAMS_DONE|PANIC|  stopped:|  refused:)' "$log" | tr '\n' '|' || true)
    echo "FAIL $name ($desc) got=[$got]"
  fi
}

check_case seed_list "VISOR PASS steps=41" "VISOR FAIL|PANIC|PROGRAMS_DONE" "seed.list normal order" "objects=14"
check_case seed_list_rev "VISOR PASS steps=41" "VISOR FAIL|PANIC|PROGRAMS_DONE" "seed.list reversed order" "objects=14"
check_case bad_is "VISOR FAIL line 23: the fingerprints are not as required" "VISOR PASS|PANIC" "wrong SHA-256 on is seed0"
check_case bad_missing_obj "VISOR FAIL line 5: no boot object has that fingerprint" "VISOR PASS|PANIC" "missing boot objects"
check_case bad_fails "VISOR FAIL line 3: no such step" "VISOR PASS|PANIC" "4-word fails"
check_case bad_fails_real "VISOR FAIL line 3: the program ran to its end, but had to fail" "VISOR PASS|PANIC" "fails on clean-exit program"
check_case bad_nonart "VISOR FAIL line 2: the program's signature or form was refused" "VISOR PASS|PANIC" "run non-artifact"
check_case bad_crlf "VISOR FAIL line 1: no boot object has that fingerprint" "VISOR PASS|PANIC" "CRLF line ending"
check_case bad_num "VISOR FAIL line 3: not a number, or too large" "VISOR PASS|PANIC" "work 99999999"
check_case bad_same "VISOR FAIL line 3: the fingerprints are not as required" "VISOR PASS|PANIC" "same on distinct objects"
check_case bad_upper_hex "VISOR FAIL line 1: no boot object has that fingerprint" "VISOR PASS|PANIC" "uppercase hex fingerprint"
check_case bad_unknown "VISOR FAIL line 2: no such name" "VISOR PASS|PANIC" "unknown name in run"
check_case bad_keep_limit "VISOR FAIL line 3: the input does not fit the program's memory limit" "VISOR PASS|PANIC" "keep exceeds data limit"
check_case exact_65536 "VISOR PASS steps=4" "VISOR FAIL|PANIC" "65,536-byte boundary input"
check_case adv_stale_take "VISOR FAIL line 2: no such step" "VISOR PASS|PANIC" "defect 1a: 2-word take must not alias stale word"
check_case adv_extra_take "VISOR FAIL line 1: no such step" "VISOR PASS|PANIC" "defect 1b: extra trailing words on take"
check_case adv_over_65537 "VISOR PASS steps=4" "VISOR FAIL|PANIC" "defect 2: 65,537-byte valid input without pg_copy panic"
check_case adv_rebind "VISOR FAIL line 2: that name is already used" "VISOR PASS|PANIC" "defect 3a: duplicate take name rejected"
check_case adv_rebind_run "VISOR FAIL line 3: that name is already used" "VISOR PASS|PANIC" "defect 3b: duplicate run output name rejected"
check_case adv_fails_word "VISOR FAIL line 3: no such step" "VISOR PASS|PANIC" "defect 4: fails word 3 must be work"
check_case adv_oversized_list "VISOR FAIL line 0: the list is too large" "VISOR PASS|PROGRAMS_DONE|PANIC" "defect 5a: oversized LIST fails loudly"
check_case adv_empty_list "VISOR FAIL line 0: the list is empty" "VISOR PASS|PROGRAMS_DONE|PANIC" "defect 5b: empty LIST fails loudly"
check_case adv_stopped_calls "stopped: made too many calls, as required" "VISOR FAIL|PANIC" "distinct stopped message for too many calls vs bad call" "stopped: asked for something that does not exist, as required"

echo "VISOR_TEST summary: $passed/$total passed"
[ "$bad" -eq 0 ] && echo "VISOR_TEST PASS (EMULATED)"
exit "$bad"
