# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Sourced by check.sh. Exercise the real CPU trainer on synthetic IDs only.
(
  vault=$build/vault
  ollm=$build/ollm
  printf 'mixed\t%s\n' "$out/fit.tsv" "$out/held.tsv" | "$build/collect" "$out/sessions" >sessions.tsv
  cd sessions
  "$vault" inventory | cmp - ../sessions.tsv
  cat ../fit.tsv ../held.tsv >both
  "$codec" pack both | cmp - omk/mixed/00000.omk
  "$vault" audit 1 1 | tail -1 | cut -f1-7 | grep -Fxq $'1\t1\t2\t2\t192\t192\t1'
  # Do not learn from the mixed archive. The verified basis contains A only.
  basis=../fit.checked
  "$codec" merges "$basis" >fit.merges
  v=$("$codec" vocab "$basis")
  [[ $v == 274 ]]
  # No dummy motifs for zero-pair archives. Both modes validate the input.
  printf AZ >tiny
  "$codec" pack tiny >raw.omk
  for op in vocab merges; do
    reject 61 "$codec" "$op" raw.omk
    reject 61 "$codec" "$op" ../bad
  done
  "$vault" tokens 1 "$basis" >fit.u16
  "$vault" tokens 2 "$basis" >held.u16
  "$vault" density 1 1 "$basis" | tail -1 | grep -Fxq $'1\t1\t2\t2\t192\t192\t274\t65\t65'
  for split in fit held; do
    # Both segmentations must decode to the original bytes.
    "$ollm" bpedec fit.merges "../$split.u16" "$split.original"
    cmp "$split.original" "$testdir/$split.tsv"
    ../forge forge-pack-strand "$split.u16" "$split.omg"
    ../forge forge-verify-strand "$split.omg" "$split.checked"
    cmp "$split.u16" "$split.checked"
    "$ollm" bpedec fit.merges "$split.checked" "$split.dec"
    cmp "$split.dec" "$testdir/$split.tsv"
  done
  # Odd byte counts, a token equal to V and a corrupt table must fail.
  head -c -1 held.checked >odd
  printf '\022\001' | cat - held.checked >invalid
  cp fit.merges corrupt
  printf '\001' | dd of=corrupt bs=1 seek=16 conv=notrunc status=none
  reject 21 "$ollm" bpedec fit.merges odd unused1
  reject 25 "$ollm" bpedec fit.merges invalid unused2
  reject 26 "$ollm" bpedec corrupt held.checked unused3
  "$ollm" init initial.ck "$v" 4 16 2 32 1 1 20261221 2 1000 1 | grep -Fx 'I 6544'
  cp initial.ck direct.ck
  cp initial.ck resumed.ck
  "$ollm" train direct.ck fit.checked 2 1 >direct.log
  printf 'T 1 5642518\nT 2 5678252\n' | cmp - direct.log
  "$ollm" train resumed.ck fit.checked 1 1 >resumed.log
  "$ollm" train resumed.ck fit.checked 2 1 >>resumed.log
  cmp direct.log resumed.log
  if cmp -s initial.ck direct.ck; then
    echo 'FAIL training left the initial checkpoint unchanged' >&2
    exit 1
  fi
  cmp direct.ck resumed.ck
  reject 2 "$ollm" eval direct.ck held.checked 8
  reject 26 "$ollm" eval direct.ck held.checked 8 corrupt
  reject 25 "$ollm" eval direct.ck invalid 8 fit.merges
  "$ollm" eval direct.ck held.checked 8 fit.merges | grep -Fx 'E 2 8 5619101 6826651'
  cmp direct.ck resumed.ck
  echo 'PASS OMK01 to Omega LLM, CPU training, exact resume and frozen evaluation'
)
