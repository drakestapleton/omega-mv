#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# tests/x86win/run.sh [OMC]: compile the tests for Windows with OMC (default: the committed omc for this host)
# and run them. On Windows itself (a sh from Git or MSYS2) the programs run natively; elsewhere they run
# under Wine, which is another implementation of Windows' functions, so a pass there is EMULATED and is
# never evidence that a program works on Windows. Without either, the checks that need no Windows still run.
# Every check prints PASS, FAIL or NOT_RUN. Exit 1 on any FAIL, 77 when no program could be run, else 0.
#   X86WIN_WINE   the Wine loader (default: wine64 or wine)
#   X86WIN_SELF   the composed Windows compiler source; when set, omc.exe is built and must rebuild itself
#   X86WIN_CORPUS 0 skips the comparison of the repository's own programs with their Linux builds
set -u
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
m=$(uname -m) s=$(uname -s)
case $s-$m in Linux-x86_64) d=seed/out/omc-x86_64 ;; *) d=seed/out/omc ;; esac
omc=${1:-$root/$d}
case $omc in /*) ;; *) omc=$PWD/$omc ;; esac
work=$(mktemp -d "${TMPDIR:-/tmp}/x86win.XXXXXX")
trap 'rm -rf "$work"' EXIT
pass=0 fail=0 notrun=0
ok() { pass=$((pass + 1)); echo "PASS $*"; }
bad() { fail=$((fail + 1)); echo "FAIL $*"; }
nr() { notrun=$((notrun + 1)); echo "NOT_RUN $*"; }

# win PROGRAM ARGS: run a Windows program with a small environment
how=none
case $s in
  MINGW* | MSYS* | CYGWIN*) how=native; win() { env OMTEST='v π' "$@"; } ;;
  *)
    wine=${X86WIN_WINE:-}
    for c in /usr/lib/wine/wine64 wine64 wine; do [ -z "$wine" ] && wine=$(command -v $c 2> /dev/null); done
    if [ -n "$wine" ]; then
      how="wine, EMULATED"
      pre=${WINEPREFIX:-$work/prefix}
      win() { env -i PATH=/usr/bin:/bin HOME="$work" LC_ALL=C.UTF-8 WINEPREFIX="$pre" WINEDEBUG=-all OMTEST='v π' timeout "${X86WIN_TIMEOUT:-120}" "$wine" "$@"; }
      win cmd /c exit 0 > /dev/null 2>&1 || true
    fi ;;
esac
export wine pre work
echo "omc $omc"
echo "run $how"

# build NAME TARGET: compile tests/x86win/NAME.om
build() { "$omc" --target "$2" --out "$work/$1.$3" < "$here/$1.om" 2> "$work/err" || { bad "$1: omc refused it for $2: $(cat "$work/err")"; return 1; }; }

for p in host pe rebase; do build $p x86win exe || exit 1; done
[ "$(head -c 2 "$work/host.exe")" = MZ ] && ok "host.om compiles to a Windows program ($(wc -c < "$work/host.exe" | tr -d ' ') bytes)" || bad "host.exe does not begin with MZ"
"$omc" --target x86win < "$here/host.om" 2> /dev/null | cmp -s - "$work/host.exe" && ok "the same source gives the same bytes again" || bad "two builds differ"

# the image checker and the rebaser are Omega programs too; run their Linux builds where this host can
tool() { t=$1; shift; "$work/$t.elf" "$@"; }
tools=yes
for p in pe rebase; do
  if [ "$s-$m" = Linux-x86_64 ]; then build $p x86linux elf
  elif [ "$s-$m" = Linux-aarch64 ]; then build $p a64linux elf
  else tool() { t=$1; shift; win "$work/$t.exe" "$@"; }; [ "$how" = none ] && tools=no; continue; fi
  chmod +x "$work/$p.elf"
done
if [ $tools = yes ]; then
  r=$(tool pe < "$work/host.exe"); [ "$r" = "pe ok sections 4 imports 56" ] && ok "image: $r" || bad "image: $r"
  # controls: a section moved by 4096 bytes and a cut file must both be refused
  { head -c 460 "$work/host.exe"; printf '\020\021'; tail -c +463 "$work/host.exe"; } > "$work/m1"
  head -c 40000 "$work/host.exe" > "$work/m2"
  for i in 1 2; do r=$(tool pe < "$work/m$i") && bad "control: broken image $i accepted" || ok "control: broken image $i refused ($r)"; done
fi

while IFS= read -r w; do
  printf 'global b uchar 64\nfn main to int\nr = %s\nret 0\nend\n' "$w" > "$work/w.om"
  "$omc" --target x86win < "$work/w.om" > /dev/null 2> "$work/err"; r=$?
  [ $r = 25 ] && [ "$(head -1 "$work/err")" = "omc: line 3: error 25" ] || { bad "refusal: $w gave status $r: $(cat "$work/err")"; continue; }
  n=$((${n:-0} + 1))
done < "$here/refused.txt"
[ "${n:-0}" = "$(wc -l < "$here/refused.txt" | tr -d ' ')" ] && ok "refusals: $n words Windows has no meaning for are compile errors"
# a mistake at the end of the program is reported on the program's own line, not inside the runtime
printf 'fn main to int\nret 0\n' | "$omc" --target x86win > /dev/null 2> "$work/err"
[ "$(head -1 "$work/err")" = "omc: line 3: error 15" ] && ok "a missing end is reported on the program's own last line" || bad "missing end: $(cat "$work/err")"

if [ "$how" = none ]; then nr "every run: no Windows and no Wine here"; echo "x86win pass=$pass fail=$fail notrun=$notrun"; [ $fail = 0 ] && exit 77; exit 1; fi
cd "$work" && mkdir run && cd run || exit 1
tr=$(printf '\r')
win "$work/host.exe" > "$work/o" 2> "$work/e"; r=$?
[ $r = 0 ] && [ "$(grep -c '^ok ' "$work/o")" = 17 ] && grep -qx 'parts ok 17 bad 0' "$work/o" && ok "host words: 17 parts ($how)" || { bad "host words: status $r"; cat "$work/o" "$work/e"; }
[ -z "$(ls)" ] && ok "host words left nothing behind" || bad "left behind: $(ls)"
# the same source must say the same on Linux
if [ -f "$work/pe.elf" ]; then
  case $m in x86_64) t=x86linux ;; *) t=a64linux ;; esac
  build host $t elf && chmod +x "$work/host.elf" && "$work/host.elf" > "$work/ol"
  cmp -s "$work/o" "$work/ol" && ok "host words: same lines as the $t build" || { bad "host words: the $t build differs"; diff "$work/o" "$work/ol"; }
fi
# control: a wrong expectation must be caught
sed 's/^if ne r neg long 17$/if ne r neg long 18/' "$here/host.om" > "$work/c.om"
"$omc" --target x86win --out "$work/c.exe" < "$work/c.om" 2> /dev/null
win "$work/c.exe" > "$work/o2" 2> /dev/null; r=$?
[ $r -ge 3 ] && [ "$(grep -c '^BAD ' "$work/o2")" = $r ] && ok "control: a changed expectation is reported ($r parts)" || bad "control: status $r, $(grep -c '^BAD ' "$work/o2") reported"
rm -rf ./*
win "$work/host.exe" trap; r=$?; [ $r = 103 ] && ok "an index past an array ends the program with 103" || bad "trap status $r"
win "$work/host.exe" exit; r=$?; [ $r = 77 ] && ok "exit status" || bad "exit status $r"
win "$work/host.exe" args "" "two words" 'q"q' 'end\' '\\a\\"b' 'π 日本' > "$work/a"
printf '[args]\n[]\n[two words]\n[q"q]\n[end\\]\n[\\\\a\\\\"b]\n[π 日本]\n' | cmp -s - "$work/a" && ok "arguments: empty, spaces, quotes, backslashes, unicode" || { bad "arguments:"; cat "$work/a"; }
[ "$(win "$work/host.exe" env)" = 'v π' ] && ok "environment" || bad "environment"
win "$work/host.exe" echo < "$work/host.exe" | cmp -s - "$work/host.exe" && ok "binary data through standard input and output" || bad "standard input and output changed the data"
for b in 140694538682368 65536 1342177280; do
  tool rebase $b < "$work/host.exe" > "$work/b.exe"
  win "$work/b.exe" 2> /dev/null | grep -qx 'parts ok 17 bad 0' && ok "loaded at address $b" || bad "loaded at address $b"
done

if [ -n "${X86WIN_SELF:-}" ]; then
  "$omc" < "$X86WIN_SELF" > "$work/omc.exe" 2> "$work/err" || bad "omc.exe: $(cat "$work/err")"
  win "$work/omc.exe" < "$X86WIN_SELF" > "$work/omc2.exe" 2> "$work/err"
  cmp -s "$work/omc.exe" "$work/omc2.exe" && ok "omc.exe rebuilds itself byte for byte ($(wc -c < "$work/omc.exe" | tr -d ' ') bytes, $how)" || bad "omc.exe: its rebuild differs: $(cat "$work/err")"
  win "$work/omc.exe" --target x86win --out h.exe < "$here/host.om" && cmp -s h.exe "$work/host.exe" && ok "omc.exe --out writes the same program" || bad "omc.exe --out"
  "$omc" --target a64linux < "$here/pe.om" > "$work/x1" 2> /dev/null; win "$work/omc.exe" --target a64linux < "$here/pe.om" > "$work/x2" 2> /dev/null
  cmp -s "$work/x1" "$work/x2" && ok "omc.exe cross-compiles to Linux with the same bytes" || bad "omc.exe cross-compile"
else nr "omc.exe rebuilds itself: set X86WIN_SELF (docs/X86-WIN.md)"; fi

# the repository's own programs: each that runs on Linux must print the same and end the same on Windows
if [ "${X86WIN_CORPUS:-1}" = 1 ] && [ "$s-$m" = Linux-x86_64 ] && command -v git > /dev/null 2>&1; then
  cat > "$work/one" << 'EOF'
f=$1 d=$(mktemp -d "$work/c.XXXXXX"); mkdir "$d/l" "$d/w"
c() { sed '/^target x86linux$/d' "$root/$f" | timeout 30 "$omc" --target "$1" --out "$d/$2" > /dev/null 2>&1; }
if c x86linux l/p && [ "$(head -c 4 "$d/l/p" | tail -c 3)" = ELF ]; then
  if c x86win w/p.exe; then
    chmod +x "$d/l/p"
    (cd "$d/l"; timeout 10 ./p < /dev/null > ../ol 2> /dev/null; echo $? > ../rl) 2> /dev/null
    (cd "$d/w"; env -i PATH=/usr/bin:/bin HOME="$work" LC_ALL=C.UTF-8 WINEPREFIX="$pre" WINEDEBUG=-all timeout 30 "$wine" p.exe < /dev/null > ../ow 2> /dev/null; echo $? > ../rw)
    if cmp -s "$d/ol" "$d/ow" && cmp -s "$d/rl" "$d/rw"; then echo "same $f"; else echo "differs $f"; fi
  else echo "refused $f"; fi
fi
rm -rf "$d"
EOF
  export root omc
  (cd "$root" && git ls-files 'seed/omc/**/*.om' 'seed/conformance/*.om' 'seed/host/tests/*.om' 'si/harness/examples/*.om' 'examples/*.om') |
    grep -v 'seed/omc/uni/\|omc/omc.om' | xargs -P "$(nproc)" -n 1 sh "$work/one" > "$work/corpus" 2> /dev/null
  same=$(grep -c '^same ' "$work/corpus"); ref=$(grep -c '^refused ' "$work/corpus")
  sed -n 's/^differs //p' "$work/corpus" | sort > "$work/df"; cut -f1 "$here/differs.txt" | sort > "$work/dk"
  new=$(comm -23 "$work/df" "$work/dk")
  [ -z "$new" ] && [ "$same" -ge 280 ] && ok "$same of the repository's programs run the same as on Linux; $ref use words Windows refuses; $(wc -l < "$work/df" | tr -d ' ') differ for the reasons in differs.txt" || bad "corpus: same $same, new differences: $new"
else nr "the repository's programs against their Linux builds"; fi
echo "x86win pass=$pass fail=$fail notrun=$notrun"
[ $fail = 0 ]
