# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Sourced by check.sh after creating the three small codec fixtures.
# Use a new directory so the synthetic tests never inspect a local vault.
(
  vault=$build/vault
  mkdir -p vault/omk/{first,second,cross}
  cd vault
  cp ../one.omk omk/first/00000.omk
  cp ../two.omk omk/second/00000.omk
  cp ../omk/case-1/00000.omk omk/cross/00000.omk
  "$codec" encode omk/cross/00000.omk ../three >omk/cross/00001.omk
  printf A >a
  printf BA >ba
  printf BABAB >babab
  : >empty
  head -c 786431 ../full >prefix
  add_fixture 1 first 0 a
  add_fixture 2 first 1 ba
  add_fixture 3 first 3 babab
  add_fixture 4 first 0 a
  add_fixture 5 first 8 empty
  add_fixture 6 second 0 ../two
  add_fixture 7 cross 0 prefix
  add_fixture 8 cross 786431 ../expected
  "$vault" inventory | tail -1 | grep -Fxq $'3\t8\t7\t786452\t786451'
  "$vault" audit 1 3 >audit
  tail -1 audit | cut -f1-7 | grep -Fxq $'1\t3\t8\t7\t786452\t786451\t4'
  "$vault" audit 3 1 | tail -1 | cut -f1-7 | grep -Fxq $'3\t1\t2\t2\t786435\t786435\t2'
  reject 2 "$vault" audit 0 1
  reject 2 "$vault" audit 1 4
  reject 2 "$vault" audit 2 0
  reject 2 "$vault" tokens 9 ../one.omk
  reject 61 "$vault" tokens 1 ../bad
  # One stored token covers multiple records. Export may not leak the neighbor.
  printf 'A\000' >isolated
  "$vault" tokens 1 ../one.omk | cmp - isolated
  "$vault" tokens 4 ../one.omk | cmp - isolated
  "$vault" tokens 5 ../one.omk | cmp - empty
  # The second table has the same number of motifs with different meanings.
  printf 'C\000D\000%.0s' 1 2 3 4 >cd.u16
  "$vault" tokens 6 ../one.omk | cmp - cd.u16
  printf '\000\000\000\001Z\000' >cross.u16
  "$vault" tokens 8 ../one.omk | cmp - cross.u16
  head -c 1572862 /dev/zero >zeros.u16
  "$vault" tokens 7 ../one.omk | cmp - zeros.u16

  # Count actual per-record exports with two different 258-symbol tables.
  # The alias at ID 4 contributes only to the logical total.
  for basis in ../one.omk ../two.omk; do
    ids=0
    unique=0
    for id in {1..8}; do
      bytes=$("$vault" tokens "$id" "$basis" | wc -c)
      test "$((bytes%2))" = 0
      ids=$((ids+bytes/2))
      if [[ $id != 4 ]]; then unique=$((unique+bytes/2)); fi
    done
    "$vault" density 1 3 "$basis" >density
    printf '1\t3\t8\t7\t786452\t786451\t258\t%d\t%d\n' "$ids" "$unique" | cmp - <(tail -1 density)
    if [[ $basis == ../one.omk ]]; then test "$unique" = 786447; else test "$unique" = 786445; fi
  done
  "$vault" density 3 1 ../one.omk | tail -1 | grep -Fxq $'3\t1\t2\t2\t786435\t786435\t258\t786434\t786434'
  "$vault" density 1 3 omk/cross/00000.omk | tail -1 | grep -Fxq $'1\t3\t8\t7\t786452\t786451\t256\t786452\t786451'
  reject 61 "$vault" density 1 3 ../bad
  reject 2 "$vault" density 1 3
  reject 2 "$vault" density 0 1 ../one.omk
  reject 2 "$vault" density 2 3 ../one.omk
  reject 2 "$vault" audit 1 3 ../one.omk
  echo 'PASS frozen vocabulary density matches exported IDs, aliases, raw bytes and a group subset'

  cp locations saved
  head -c -1 saved >locations
  reject 61 "$vault" inventory
  cat saved saved >locations
  reject 61 "$vault" inventory
  cp saved locations
  printf 1 | dd of=locations bs=1 seek=33 conv=notrunc status=none
  reject 61 "$vault" inventory
  cp saved locations
  cp catalog.tsv catalog
  sed '4s/^first\t0/first\t1/' catalog >catalog.tsv
  printf 1 | dd of=locations bs=1 seek=168 conv=notrunc status=none
  reject 61 "$vault" inventory
  cp saved locations
  sed '1s/\t1\t/\t1\tX/' catalog >catalog.tsv
  reject 61 "$vault" inventory
  head -c -1 catalog >catalog.tsv
  reject 61 "$vault" inventory
  cp catalog catalog.tsv
  # Every mutated shard below is independently valid OMK01.
  cp ../three.omk omk/cross/00001.omk
  reject 61 "$vault" audit 3 1
  reject 61 "$vault" density 1 3 ../one.omk
  reject 61 "$vault" tokens 8 ../one.omk
  "$codec" encode omk/cross/00000.omk a >omk/cross/00001.omk
  reject 61 "$vault" audit 3 1
  cp ../one.omk omk/second/00000.omk
  reject 61 "$vault" audit 2 1
  reject 61 "$vault" density 1 2 ../one.omk
  reject 61 "$vault" tokens 6 ../one.omk
  echo 'PASS catalog, aliases, SHA-256, shared dictionary, record boundaries and token export'
)
