# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Sourced by check.sh. All inputs and output directories are synthetic.
(
  collect=$build/collect
  vault=$build/vault
  mkdir intake
  cd intake
  : >empty
  head -c 786431 /dev/zero | tr '\0' A >prefix
  printf 'AA!AA!AAA' >'record suffix'
  cp 'record suffix' alias
  head -c 786432 /dev/zero | tr '\0' Z >second
  inputs=(empty prefix 'record suffix' alias second ../fit.tsv ../held.tsv empty)
  groups=(empty first first second second second last last)
  for i in "${!inputs[@]}"; do
    printf '%s\t%s/%s\n' "${groups[i]}" "$PWD" "${inputs[i]}"
  done >list
  dest=$PWD/snapshot
  "$collect" "$dest" <list >totals
  tail -1 totals | grep -Fxq $'4\t8\t6\t1573073\t1573064'
  test "$(stat -c %a "$dest")" = 700
  test ! -e "$dest/catalog.pending"
  test -z "$(find "$dest" -perm /077 -print -quit)"
  cut -f2 list | cmp - <(cut -f6 "$dest/catalog.tsv")
  (
    cd "$dest"
    "$vault" inventory | cmp - ../totals
    "$vault" audit 1 4 | tail -1 | cut -f1-7 | grep -Fxq $'1\t4\t8\t6\t1573073\t1573064\t5'
    for i in "${!inputs[@]}"; do
      "$codec" trace "$((i+1))" | cmp - "../${inputs[i]}"
    done
    cut -f4 catalog.tsv | cmp - <(cut -f5 catalog.tsv)
    # Files 3 and 4 have different names and requested groups but share one extent.
    sed -n '3p' catalog.tsv | cut -f1-5 | cmp - <(sed -n '4p' catalog.tsv | cut -f1-5)
    "$codec" encode omk/second/00000.omk ../../fit.tsv | cmp - omk/second/00001.omk
    "$out/stock" verify ../../fit.tsv omk/second/00001.omk
    sha256sum catalog.tsv locations omk/*/*.omk >../files.sha256
  )
  reject 70 "$collect" "$dest" <list
  (cd "$dest" && sha256sum --quiet -c ../files.sha256)
  reject 2 "$collect" relative <list
  reject 2 "$collect" "$PWD/unwanted" extra <list
  ln -s prefix link
  mkfifo fifo
  invalid() {
    local path=$PWD/bad-$1
    reject "$2" "$collect" "$path"
    test ! -e "$path/catalog.tsv"
  }
  invalid empty 61 </dev/null
  printf 'g\t%s' "$PWD/alias" | invalid partial 61
  printf 'g\t%s\n' "$PWD/missing" | invalid missing 70
  for name in link fifo .; do
    printf 'g\t%s\n' "$PWD/$name" | invalid "$name" 61
  done
  printf '../x\t%s\n' "$PWD/alias" | invalid parent 61
  printf 'g\talias\n' | invalid relative 61
  printf 'g\t%s\textra\n' "$PWD/alias" | invalid tab 61
  printf 'g\t%s\000junk\n' "$PWD/alias" | invalid nul 61
  printf 'a\t%s\nb\t%s\na\t%s\n' "$PWD/alias" "$PWD/empty" "$PWD/../fit.tsv" | invalid order 61
  { cat list; printf 'g\t%s\n' "$PWD/missing"; } | invalid late 70
  test -s bad-late/omk/first/00000.omk
  (cd bad-late && reject 70 "$vault" inventory)
  echo 'PASS new OMK01 archive, aliases, empty and split files, source controls and failed publication'
)
