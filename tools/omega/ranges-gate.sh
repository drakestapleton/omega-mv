#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# tools/omega/ranges-gate.sh [OMC]: the version-range solver (docs/PACKAGE-RANGES.md). Every check prints PASS or FAIL.
set -u
cd "$(dirname "$0")/../.."
case $(uname -m) in x86_64) d=seed/out/omc-x86_64 t=x86linux ;; *) d=seed/out/omc t=a64linux ;; esac
omc=${1:-$d}
case $omc in /*) ;; *) omc=$PWD/$omc ;; esac
w=$(mktemp -d "${TMPDIR:-/tmp}/ranges.XXXXXX"); trap 'rm -rf "$w"' EXIT
rc=0
ok() { echo "PASS $*"; }
bad() { echo "FAIL $*"; rc=1; }
c=seed/build/common.om l=tools/omega/ranges_lib.om
make() { cat "$c" "$2" "$3" | "$omc" --target $t --out "$w/$1" && chmod +x "$w/$1"; }
make solve $l tools/omega/ranges.om && make test $l tools/omega/ranges-test.om || { bad "omc refused it"; exit 1; }

# 1. one version against one range: 2000 cases whose answers came from another implementation (npm's semver 7)
r=$("$w/test" cases < tools/omega/ranges.cases) && ok "$r" || bad "cases"
sed '7s/0$/x/;7s/1$/0/;7s/x$/1/' tools/omega/ranges.cases > "$w/flip"
"$w/test" cases < "$w/flip" > /dev/null 2> "$w/e"; [ "$(cat "$w/e")" = "FAIL line 7" ] && ok "control: a flipped answer is caught" || bad "control: flipped answer"
# 2. small random problems, each also answered by trying every choice
r=$("$w/test" random 2 20000) && ok "$r" || bad "random problems"
# 3. controls: three wrong solvers must be caught by 2
mut() { sed "$2" $l > "$w/m.om"; cmp -s $l "$w/m.om" && { bad "control $1: nothing changed"; return; }
  make m "$w/m.om" tools/omega/ranges-test.om && { "$w/m" random 2 20000 > /dev/null 2>&1 && bad "control: $1 not caught" || ok "control: $1 is caught"; }; }
mut "a search that never goes back" 's/^t = vr_top$/t = ulong 0/'
mut "oldest version first" 's/^if and eq c 16384 eq get vr_kill d 0$/if eq get vr_kill d 0/'
mut "forgetting why a version was ruled out" 's/^put vr_why add mul c 32 i get vr_set i$/put vr_why add mul c 32 i 0/'

# 4. the command: problem in, picks out
say() { printf '%b' "$2" | "$w/solve" ${4:-solve} ${5:+"$5"} > "$w/o" 2> "$w/e"; r=$?; [ "$r" = "$1" ] && grep -qF -- "$3" "$w/o" "$w/e" && ok "$6" || { bad "$6: status $r"; cat "$w/o" "$w/e"; }; }
P='pkg\ta\t1.0.0\tc@^1\npkg\ta\t2.0.0\tc@^2\npkg\tb\t1.0.0\tc@^1.2\npkg\tc\t1.0.0\t-\npkg\tc\t1.3.0\t-\npkg\tc\t2.0.0\t-\n'
say 0 "${P}root\ta@*,b@*\n" 'deps	c@1.3.0,a@1.0.0,b@1.0.0' solve '' "an older version is taken when the newest cannot work"
say 0 "${P}root\ta@*,b@*\n" OK check 'a@1.0.0,b@1.0.0,c@1.3.0' "right picks are accepted"
say 1 "${P}root\ta@*,b@*\n" 'outside a range' check 'a@2.0.0,b@1.0.0,c@1.3.0' "a pick outside its range is refused"
say 1 "${P}root\tb@*\n" 'not needed' check 'a@1.0.0,b@1.0.0,c@1.3.0' "an extra pick is refused"
say 1 "${P}root\ta@^2,b@*\n" 'b 1.0.0 needs c ^1.2' solve '' "no answer: says which needs clash"
say 1 'root\tz@1.x\n' 'z does not exist' solve '' "no answer: names a missing package"
say 1 'pkg\ta\t1.0.0\tb@*\npkg\tb\t1.0.0\ta@*\nroot\ta@*\n' circle solve '' "a circle is refused"
say 2 'pkg\ta\t1.0\t-\nroot\t-\n' 'line 1' solve '' "a malformed version is refused"
say 2 'pkg\ta\t1.0.0\tb@^^2\nroot\t-\n' 'range is malformed' solve '' "a malformed range is refused"
say 2 'pkg\ta\t1.0.0\t-\npkg\ta\t1.0.0\t-\nroot\t-\n' 'listed twice' solve '' "the same version twice is refused"

# 5. resolve: a project and a directory of modules, several versions of one
mod() { mkdir -p "$w/mods/$1"; printf 'name\t%s\nversion\t%s\nprefix\t%s_\ncaps\tpure\nentry\tsrc.om\n%b' "$2" "$3" "$2" "${4:-}" > "$w/mods/$1/omega.pkg"; echo "note $2 $3" > "$w/mods/$1/src.om"; }
mod shared/1.0.0 shared 1.0.0; mod shared/1.4.2 shared 1.4.2; mod shared/2.0.1 shared 2.0.1; mod graph graph 3.1.0 'deps\tshared@^1.0\n'
mkdir "$w/app"; printf 'name\tapp\nversion\t0.1.0\nprefix\trx_\ncaps\tstdio\nentry\tmain.om\ndeps\told@1.0.0\n' > "$w/app/omega.pkg"
printf '# needs\ngraph   ^3\nshared >=1.1 <3\n' > "$w/app/omega.want"
"$w/solve" resolve "$w/app" "$w/mods" "$w/into" > /dev/null 2> "$w/e"; r=$?
[ $r = 0 ] && [ "$(sed -n 's/^deps	//p' "$w/app/omega.pkg")" = shared@1.4.2,graph@3.1.0 ] && ok "resolve writes exact versions into omega.pkg" || bad "resolve: $r $(cat "$w/e")"
[ "$(cat "$w/into/shared/src.om")" = "note shared 1.4.2" ] && [ "$(sed -n 's/^deps	//p' "$w/into/graph/omega.pkg")" = shared@1.4.2 ] && ok "the picked modules are copied, with their own needs pinned" || bad "copied modules"
cp "$w/app/omega.pkg" "$w/keep"; echo 'shared ^9' > "$w/app/omega.want"
"$w/solve" resolve "$w/app" "$w/mods" "$w/into" > /dev/null 2>&1; r=$?
[ $r = 1 ] && cmp -s "$w/keep" "$w/app/omega.pkg" && ok "when nothing fits, omega.pkg is left alone" || bad "omega.pkg after a failure"
# ompkg cuts a longer deps line, name or version short without saying so, so resolve refuses those
long() { rm -rf "$w/lm"; mkdir -p "$w/lm"; : > "$w/app/omega.want"; for m in $1; do mkdir -p "$w/lm/$m"; printf 'name\t%s\nversion\t%s\nprefix\t%s_\ncaps\tpure\nentry\tsrc.om\n' "$m" "$2" "$m" > "$w/lm/$m/omega.pkg"; echo "$m >=1.0.0-0" >> "$w/app/omega.want"; done
  "$w/solve" resolve "$w/app" "$w/lm" > /dev/null 2> "$w/e"; [ $? = "$3" ]; }
cp "$w/keep" "$w/app/omega.pkg"; n63=$(printf '%063d' 0 | tr 0 n); m15="$(seq -f 'package%03g' 1 14) packagelong"
long "$m15" 1.0.0 0 && [ "$(sed -n 's/^deps	//p' "$w/app/omega.pkg" | tr -d '\n' | wc -c)" = 255 ] && long "$n63" 1.0.0 0 && ok "a deps line of 255 characters and a name of 63 are written" || bad "longest deps: $(cat "$w/e")"
cp "$w/keep" "$w/app/omega.pkg"
long "$m15 q" 1.0.0 2 && long "${n63}n" 1.0.0 2 && long a 1.0.0-012345678901234567890123456x 2 && cmp -s "$w/keep" "$w/app/omega.pkg" && ok "longer ones are refused and omega.pkg is left alone" || bad "too long: $(cat "$w/e")"
# 6. the launcher hands build the picked modules (a stand-in for ompkg prints its arguments)
k=$w/kit; case $(uname -m) in x86_64) cpu=x86_64 ;; *) cpu=aarch64 ;; esac
mkdir -p "$k/bin" "$k/lib/$cpu" "$k/share"; cp bin/omega "$k/bin/omega-toolchain"; cp "$w/solve" "$k/lib/$cpu/omega-ranges"; cp -R "$w/mods" "$k/share/runtime"
printf '#!/bin/sh\necho "$@"\n' > "$k/lib/$cpu/ompkg"; chmod +x "$k/lib/$cpu/ompkg" "$k/bin/omega-toolchain"
echo 'graph ^3' > "$w/app/omega.want"
r=$("$k/bin/omega-toolchain" build "$w/app" --out x 2> "$w/e"); [ "$r" = "build --target $t --deps-root $w/app/.omega/modules $w/app --out x" ] && [ -f "$w/app/.omega/modules/graph/src.om" ] && ok "build resolves first when omega.want is there" || bad "launcher: $r $(cat "$w/e")"
rm "$w/app/omega.want"
r=$("$k/bin/omega-toolchain" build "$w/app" 2> /dev/null); [ "$r" = "build --target $t --deps-root $k/share/runtime $w/app" ] && ok "build is unchanged without omega.want" || bad "launcher: $r"
# 7. the real ompkg, named by OMPKG: it builds the picked versions and the program runs
if [ -n "${OMPKG:-}" ]; then
  cp "$OMPKG" "$k/lib/$cpu/ompkg"; cp "$omc" "$k/lib/$cpu/omc"; r7=$k/share/runtime; rm -rf "$r7"; mkdir "$r7"
  real() { mkdir -p "$r7/$1/$2"; printf 'name\t%s\nversion\t%s\nprefix\t%s_\ncaps\tpure\nentry\tsrc.om\ndeps\t%s\n' "$1" "$2" "$1" "$3" > "$r7/$1/$2/omega.pkg"; printf '%b' "$4" > "$r7/$1/$2/src.om"; }
  for v in 1.0.0:100 1.4.2:142 2.0.1:201; do real shared ${v%:*} - "global shared_n ulong 1\nfn shared_ver to ulong\nret ${v#*:}\nend\n"; done
  real graph 3.0.0 'shared@^1.0' 'fn graph_ver to ulong\nret add mul ulong 300 1000 shared_ver\nend\n'; real graph 3.1.0 'shared@^1.0' 'fn graph_ver to ulong\nret add mul ulong 310 1000 shared_ver\nend\n'
  a7=$w/real; mkdir "$a7"; printf 'name\tapp\nversion\t0.1.0\nprefix\trx_\ncaps\tstdio\nentry\tmain.om\n' > "$a7/omega.pkg"
  printf 'fn main to int\nif eq graph_ver 0\nret 42\nend\nret 1\nend\n' > "$a7/main.om"
  run7() { printf "$1" > "$a7/omega.want"; sed -i "s/eq graph_ver [0-9]*/eq graph_ver $2/" "$a7/main.om"; rm -f "$w/app7"; "$k/bin/omega-toolchain" build "$a7" --out "$w/app7" > "$w/e" 2>&1 && { "$w/app7"; [ $? = 42 ]; }; }
  run7 'graph ^3\nshared >=1.1 <3\n' 310142 && ok "ompkg builds the picked versions: graph 3.1.0 with shared 1.4.2" || bad "real ompkg: $(tail -2 "$w/e")"
  run7 'graph ~3.0\nshared =1.0.0\n' 300100 && ok "ompkg builds the older ones when the ranges change: graph 3.0.0 with shared 1.0.0" || bad "real ompkg, older: $(tail -2 "$w/e")"
  run7 'graph ^3\nshared ^2\n' 1 && bad "real ompkg: built a clash" || { grep -q 'graph 3' "$w/e" && [ ! -e "$w/app7" ] && ok "a clash stops the build before ompkg" || bad "clash: $(cat "$w/e")"; }
else echo "NOT_RUN the real ompkg: set OMPKG to its program for this machine"; fi
[ $rc = 0 ] && echo "RANGES PASS"
exit $rc
