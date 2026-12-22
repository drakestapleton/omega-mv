#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Shell builds, supplies fixtures and compares results. All codecs run as .om binaries.
set -euo pipefail
export LC_ALL=C
src=$(cd "$(dirname "$0")" && pwd)
omc=$(realpath "${OMC:-$HOME/.local/bin/omc}")
pin=$(sha256sum "$omc" | cut -d' ' -f1)
case "$pin" in
  7b9a72400e1e701bb2b5226b144a5683564aa9bf43d580caf181b13bcbe9eae7|\
  1ab34108e7a96436cabbf530e3201349681534dafbeb2e8c68937d44e1221782) ;;
  *) echo "Compiler outside the two tested pins" >&2; exit 2 ;;
esac
echo "Compiler $pin"
mode=${1:-basic}
case "$mode" in
  basic) ;;
  m10|windows|legacy) input=$(realpath "${2:?supply fixture path}") ;;
  *) echo "usage: bash check.sh [basic|m10 FILE|windows FILE|legacy DIRECTORY]" >&2; exit 2 ;;
esac
scratch=$(mktemp -d)
cd "$scratch"
trap 'rc=$?; if [ "$rc" = 0 ]; then rm -r -- "$scratch"; else echo "FAIL in $scratch" >&2; fi' EXIT
for tool in omkl small; do
  timeout 20s "$omc" <"$src/$tool.om" >"$tool"
  chmod +x "$tool"
done
sha256sum omkl small
lang() { timeout 105s ./omkl "$@"; }
wire() { timeout 50s ./small "$@"; }
reject() {
  local status=0
  "$@" >rejected.out 2>rejected.err || status=$?
  if ((status == 0 || status >= 100)); then
    echo "Unexpected status $status for $*" >&2
    exit 1
  fi
}
sizeis() {
  local n
  n=$(wc -c <"$1")
  if [ "$n" != "$2" ]; then echo "$1 expected $2 bytes, got $n" >&2; exit 1; fi
}
if [ "$mode" = legacy ]; then
  for f in "$input"/{omkc,strand*}.omk; do
    lang lift <"$f" >lifted
    lang lower <lifted | cmp - "$f"
    echo "$(basename "$f") OMK01 re-encode PASS"
  done
  # OMK01 has no checksum. A different valid graph can pass its parser.
  for f in "$input"/tamper_strand{0,2,3}*.omk; do reject lang lift <"$f"; done
  for f in "$input"/tamper_strand{1,4}*.omk; do
    base=$(basename "$f")
    lang lift <"$f" | lang run >changed
    lang lift <"$input/${base#tamper_}" | lang run >original
    if cmp -s changed original; then exit 1; fi
  done
  echo "OMK01 rejected 3 invalid graphs and accepted 2 valid content changes"
  exit 0
fi
if [ "$mode" != basic ]; then
  echo "5985c81c39d927ae0e169625790ca4d9e7d1531270c8b09ad73176a375bb3d97  $input" | sha256sum -c -
fi
if [ "$mode" = windows ]; then
  lang teach <"$src/pocket.omkl" >tiny
  sizeis tiny 95
  cat tiny "$input" | lang record >four
  lang teach </dev/null >empty
  cat empty "$input" | lang record >plain
  verify_window() {
    local action=$1 w=$2 f=$3 expect=$4 bytes=$5
    wire "$action" "$w" <"$f" >frame
    sizeis frame "$bytes"
    wire run <frame | cmp - "$input"
    wire unpack <frame | cmp - "$expect"
    echo "$action $w KiB $bytes bytes PASS"
  }
  verify_window pack 32 "$input" plain 3356786
  verify_window send 32 four four 3370301
  verify_window pack 64 "$input" plain 3268978
  verify_window send 64 four four 3282374
  verify_window pack 128 "$input" plain 3196117
  verify_window send 128 four four 3209171
  verify_window pack 256 "$input" plain 3133150
  verify_window send 256 four four 3145632
  exit 0
fi
lang teach <"$src/wiki.omkl" >wiki
lang teach <"$src/project.omkl" >forms
sizeis wiki 587
sizeis forms 76
{ cat "$src/wiki.omkl"; echo "ask page indexRow"; } | lang send >ask
sizeis ask 20
if [ "$mode" = m10 ]; then
  # This oracle reads the source markup independently of the binary grammar.
  sed -n '/^    <title>/{N;s|^    <title>\(.*\)</title>\n    <id>\([0-9]*\)</id>$|\2\t\1|p;}' "$input" >index
  sed 's/^\([0-9]*\)\t\(.*\)$/\2 (#\1)/' index >list
  sed '/^      <comment>/d' "$input" | grep -ao '\[\[Category:[^]]*\]\]' |
    sed 's/^\[\[Category://;s/\]\]$//' >categories
  sizeis index 26946
  sizeis list 30924
  cat wiki "$input" | lang record >record
  lang run <record | cmp - "$input"
  lang source <record | lang build | cmp - record
  lang pack <record >archive
  sizeis archive 2632232
  lang unpack <archive | cmp - record
  test "$(lang count '[[Category:' <record)" = 2663
  test "$(lang calls 257 <record)" = 2659
  test "$(lang calls 256 <record)" = 1326
  lang only 257 <record | lang rewrite 257 259 | lang run | cmp - categories
  lang pick 256 <archive | lang rewrite 256 258 | lang run | cmp - index
  lang answer ask <archive >reply
  sizeis reply 10181
  tail -c +37 reply >payload
  dd if=archive bs=1 skip=1922034 count=10145 status=none | cmp - payload
  cat wiki reply | lang join | lang run | cmp - index
  lang respond forms <archive | wire send >portable
  sizeis portable 11523
  wire run <portable | cmp - list
  echo "Full m10 program, sections, 1,326 pages, 2,659 categories and both replies PASS"
  # Break the first byte of the main stream and then of the page stream.
  # The untouched area must remain queryable, while full verification must fail.
  for offset in 847 1922034; do
    cp archive damaged
    before=$(od -An -tu1 -N1 -j "$offset" archive)
    printf '%b' "\\$(printf '%03o' "$((before ^ 1))")" |
      dd of=damaged bs=1 seek="$offset" conv=notrunc status=none
    reject lang unpack <damaged
    if [ "$offset" = 847 ]; then
      lang answer ask <damaged | cmp - reply
      lang respond forms <damaged | wire run | cmp - list
    else
      reject lang answer ask <damaged
      reject lang respond forms <damaged
      reject lang pick 256 <damaged
    fi
  done
  echo "Selected and unselected corruption checks PASS"
  lang learn 16384 <"$input" >graph
  lang basis <graph >basis
  sizeis basis 74303
  lang lower2 <graph >original
  echo "2445ad1479e2f614fce421d844271a5d947b5f4ff8d605142144c7ef318ff44b  original" | sha256sum -c -
  lang lift2 <original | cmp - graph
  cat basis "$src/spoken.omkl" | lang speak >utterance
  sizeis utterance 25
  cat basis utterance | lang join >program
  printf '[[Category:Art]]\n[[Category:United States]]\n' >spoken
  lang run <program | cmp - spoken
  cat basis spoken | lang parse | cmp - program
  lang local <program | wire send | wire run | cmp - spoken
  lang local <graph | lang run | cmp - "$input"
  echo "Re-Pair, OMK02 identity, new utterance, inference and local conversion PASS"
  exit 0
fi

lang build <"$src/demo.omkl" >demo
lang teach <"$src/demo.omkl" >basis
lang send <"$src/demo.omkl" >packet
sizeis demo 68
sizeis basis 62
sizeis packet 22
lang basis <demo | cmp - basis
lang packet <demo | cmp - packet
cat basis packet | lang join | cmp - demo
printf '[[Category:Physics]]\n[[Category:Mathematics]]\n[[Category:Art]]\n' >text
lang run <demo | cmp - text
lang source <demo | lang build | cmp - demo
lang lower <demo | lang lift | lang run | cmp - text
lang lower2 <demo | lang lift2 | lang run | cmp - text
lang pack <demo >compact
lang unpack <compact | cmp - demo
wire run <demo | cmp - text
wire unpack <demo | cmp - demo
wire stats <demo | grep -qx "history_bytes 0"
wire check <demo
lang local <demo | wire send | wire run | cmp - text
wire send <demo >shortwire
wire check <shortwire
wire run <shortwire | cmp - text
wire unpack <shortwire | cmp - demo
sed 's/Physics/PHYSICS/' "$src/demo.omkl" | lang teach >wrong
cat wrong packet >bad
reject lang join <bad
lang build <"$src/large.omkl" >big
sizeis big 63
test "$(lang size <big)" = 1099511627776
test "$(lang count aba <big)" = 549755813887
test "$(lang slice 1099511627768 8 <big)" = abababab
reject lang run <big
reject lang slice 1099511627776 1 <big
reject wire send <big
echo "Statements, packets, legacy round trips and symbolic 1 TiB query PASS"

# A client-supplied form with a reordered slot and a repeated slot.
cat >fields <<'EOF'
let name "Mouse"
def item 2 "item(" $1 "," $2 ")\n"
def row 2 $2 "\t" $1 "\n"
say item name "7"
say item +2 "A" "B" "8"
EOF
cat >projection <<'EOF'
def a 2 "item(" $1 "," $2 ")\n"
def b 2 $2 "=" $1 "/" $1 "\n"
EOF
lang teach <projection >request
lang build <fields >program
lang pack <program >archive
lang respond request <archive | wire send | wire run >out
printf '7=Mouse/Mouse\n8=AB/AB\n' | cmp - out
lang field 257 1 <archive | lang run >out
printf 'MouseAB' | cmp - out
lang pick 257 <archive | lang rewrite 257 258 | lang prune | lang run >out
printf '7\tMouse\n8\tAB\n' | cmp - out
lang teach <fields >mylex
{ cat mylex; echo 'ask @257 @258'; } | lang speak >myask
lang answer myask <archive >myreply
cat mylex myreply | lang join | lang run | cmp - out
reject lang answer ask <archive
reject lang respond forms <archive
reject lang respond mylex <archive
reject lang respond request <compact
{ head -1 projection; sed -n '1s/def a/def c/p' projection; } | lang teach >ambiguous
lang pack <ambiguous >two
reject lang respond request <two
lang pack <mylex >noitems
lang respond request <noitems | wire send | wire run | cmp - /dev/null
lang answer myask <noitems >none
cat mylex none | lang join | lang run | cmp - /dev/null
echo "Portable forms, named arguments, repeated slots, empty results and schema mismatch PASS"

for n in 0 1 2 3 30 31 32 33 4095 4096 16383 16384 16385 32769 65537 262145; do
  head -c "$n" /dev/zero >bytes
  wire pack 32 <bytes >z
  wire run <z | cmp - bytes
  wire unpack <z | lang run | cmp - bytes
done
for i in {0..255}; do printf '%b' "\\$(printf '%03o' "$i")"; done >octets
for j in {1..75}; do cat octets; done >bytes
head -c 65540 /dev/urandom >>bytes
wire pack 64 <bytes >z
wire check <z
wire run <z | cmp - bytes
wire unpack <z | lang source | lang build | lang run | cmp - bytes
lang learn 64 <bytes >mined
lang run <mined | cmp - bytes
lang lower2 <mined | lang lift2 | lang run | cmp - bytes
lang local <mined | wire send | wire run | cmp - bytes
lang teach </dev/null >empty
cat empty bytes | lang parse | lang run | cmp - bytes
echo "Empty, all octets, binary data, length boundaries, overlap and window wrapping PASS"

for bad in 'let f f' 'say @0000000' 'say @256' 'let a b' 'say +2 "a"' \
  'def f 2 $1' 'def f 0 "bad"' 'def f 9 $9' 'say $1' 'say "\q"' \
  $'let x "x"\nlet x "y"' $'def f 1 $1\nsay f' $'say "x"\nlet y "y"'; do
  echo "$bad" >invalid
  reject lang build <invalid
done
{ echo 'def wrap 1 $1'; printf 'say wrap "'; head -c 4097 /dev/zero | tr '\0' A; echo '"'; } |
  lang build >bigfield
reject wire send <bigfield
reject wire pack 8 <bytes
reject lang rewrite 256 257 <demo
for kind in demo compact shortwire request myask myreply; do
  for action in truncate append magic checksum; do
    cp "$kind" mutant
    case "$action" in
      truncate) truncate -s -1 mutant ;;
      append) printf X >>mutant ;;
      magic) printf X | dd of=mutant conv=notrunc status=none ;;
      checksum) printf '\0\0\0\0' | dd of=mutant bs=1 seek=12 conv=notrunc status=none ;;
    esac
    case "$kind" in
      shortwire) reject wire check <mutant ;;
      demo) reject lang run <mutant ;;
      compact) reject lang unpack <mutant ;;
      myask) reject lang answer mutant <archive ;;
      request) reject lang respond mutant <archive ;;
      myreply) cat mylex mutant >invalid; reject lang join <invalid ;;
    esac
  done
done
cp shortwire mutant
printf '\021' | dd of=mutant bs=1 seek=7 conv=notrunc status=none
reject wire check <mutant
echo "Invalid sources, packet mismatch, bounds and damaged frames PASS"
