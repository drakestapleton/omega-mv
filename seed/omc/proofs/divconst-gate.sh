#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/proofs/divconst-gate.sh [OMC]: unsigned division by a constant, from the proof to the emitted instructions.
# OMC must be built from this tree. Every check prints PASS or FAIL; the Arm programs run on Arm or are NOT_RUN.
set -u
cd "$(dirname "$0")/../../.."
case $(uname -m) in x86_64) d=seed/out/omc-x86_64 t=x86linux ;; *) d=seed/out/omc t=a64linux ;; esac
omc=${1:-$d}
case $omc in /*) ;; *) omc=$PWD/$omc ;; esac
w=$(mktemp -d "${TMPDIR:-/tmp}/divconst.XXXXXX"); trap 'rm -rf "$w"' EXIT
rc=0
ok() { echo "PASS $*"; }
bad() { echo "FAIL $*"; rc=1; }
p=seed/omc/proofs
make() { "$omc" --target "$t" --out "$w/$1" && chmod +x "$w/$1"; }

# 1. the proof, checked by the kernel with no axioms, over arithmetic taken from two committed files
make store < proofs/evidentia/src/evidentia_store.om && make kernel < proofs/evidentia/src/evidentia_kernel_v2.om || { bad "omc refused the proof tools"; exit 1; }
{ cat proofs/evidentia/specs/native/induction.evp proofs/evidentia/specs/native/arithmetic.evp
  awk 'BEGIN{n=split("Core.Void Core.Unit Core.Unit.intro Core.And Core.And.intro Core.And.left Core.And.right Core.Exists Core.Exists.intro Core.eqSym Core.eqTrans Core.eqCongr Core.eqCongr2 Core.eqRewrite Count.pred",a," ");for(i=1;i<=n;i++)k[a[i]]=1}
    /^[a-zA-Z;]/{q=0} ($1=="def"||$1=="theorem")&&($2 in k){q=1} q' seed/verified/proofs/01_core_semantics.evp
  sed '/^; Congruence modulo 2^64/,$d' seed/verified/proofs/09_word64_ring_euclid.evp; } > "$w/base.evp"
"$w/store" author "$w/base.evp" "$w/base" > /dev/null || { bad "the arithmetic did not encode"; exit 1; }
prove() { rm -f "$w/o"; "$w/store" author "$1" "$w/o" "$w/base" > "$w/log" 2>&1 && "$w/kernel" --verify-v2 "$w/o" --no-axioms >> "$w/log" 2>&1; }
if prove $p/divconst.evp && grep -q 'V2_PASS.*axiom_mask=0' "$w/log"; then ok "proof: $(grep -c '^theorem' $p/divconst.evp) theorems, no axioms, $(sed -n 's/.*slab_merkle_root=\([0-9a-f]*\).*/root \1/p' "$w/log")"
else bad "proof: $(tail -1 "$w/log" | cut -c1-160)"; fi
broken() { sed "$2" $p/divconst.evp > "$w/b.evp"; cmp -s $p/divconst.evp "$w/b.evp" && { bad "control $1: nothing changed"; return; }
  prove "$w/b.evp" && bad "control: $1 was accepted" || ok "control: $1 is refused"; }
broken "a proof that lets the error be twice as large" '/^theorem OmcDiv.mul_shr$/,/^theorem/s/(forall hes (Arith64.NatLe e s)/(forall hes (Arith64.NatLe e (Count.plus s s))/'
broken "a proof that lets the dividend be one word and one" '/^theorem OmcDiv.mul_sub_shr_add_shr$/,/^theorem/s/(forall hnw (Arith64.NatLt n w)/(forall hnw (Arith64.NatLe n (Nat.succ w))/'

# 2. the compiler's own constants and its own test of them
fns() { awk '/^global (xmagus|xmagua) /{print} /^fn (umh|xmagu|xmagok) /{q=1} q{print} /^$/{q=0}' "$1"; }
consts() { { cat seed/build/common.om; fns "$1"; cat $p/divconst.om; } > "$w/c.om"; make consts < "$w/c.om" && "$w/consts"; }
r=$(consts seed/omc/omc.om) && ok "$r" || bad "constants: $r"
mut() { sed "$2" seed/omc/omc.om > "$w/m.om"; cmp -s seed/omc/omc.om "$w/m.om" && { bad "control $1: nothing changed"; return; }
  r=$(consts "$w/m.om") && bad "control: $1 not caught" || ok "control: $1 is caught"; }
mut "a test that accepts a loose constant" 's/^if lt umh nc lo top$/if ge umh nc lo top/'
mut "a test that ignores the error" 's/^if le lo top$/if ge lo 0/'
mut "a constant one too large" '/^fn xmagu /,/^$/s/^ret add q2 1$/ret add q2 2/'

# 3. the instructions are the steps that the theorems name, in that order
printf 'om2\nglobal g ulong 4\nfn main to int\nn = get g 0\nput g 1 div n 7\nput g 2 div n 10\nret 0\nend\n' > "$w/s.om"
seq() { "$omc" --target "$1" < "$w/s.om" | od -An -v -tx1 | tr -d ' \n' | grep -q "$3" && ok "$1: $2" || bad "$1: $2"; }
seq x86linux "n/7 is mul, sub, shr 1, add, shr 2" 49bb932449922449922449f7e34989cb4929d349d1eb4c01da48c1ea02
seq x86linux "n/10 is mul, shr 3" 49bbcdcccccccccccccc49f7e348c1ea03
arm() { "$omc" --target a64linux < "$w/s.om" | od -An -v -tx4 -w4 | awk -v want="$2" '
  function f(x){ return x ~ /^9b[cd].7[cdef]/ ? "umulh" : x ~ /^cb[01]/ ? "sub" : x ~ /^8b[45].0[4567]/ ? "add+shr1" : x ~ /^d34/ ? "shr" : "-" }
  {s=s" "f($1)} END{exit index(s,want)?0:1}' && ok "a64linux: $1" || bad "a64linux: $1"; }
arm "n/7 is umulh, sub, add of the half, shr" " umulh sub add+shr1 shr"
arm "n/10 is umulh, shr" " umulh shr"

# 4. whole programs: 3000 divisors written in the source against the same divisors read from memory
awk 'BEGIN{srand(7); print "om2\nglobal g ulong 2\nglobal bad ulong 1\nfn chk q ulong r ulong n ulong to void\nd = get g 0\nif or ne q div n d ne r rem n d\nput bad 0 add get bad 0 1\nend\nend\n"
  for(i=0;i<3000;i++){ if(i<1000)d=i+3; else {k=2+int(rand()*61); d=1; for(j=0;j<k;j++)d=d*2; d=d+int(rand()*(d<4e15?d:4e15)); if(d>=9e18)d=9007199254740993-i}
    printf "fn t%d to void\nd = ulong %.0f\nput g 0 d\nk = div 18446744073709551615 d\n",i,d
    printf "for j ulong 6\nn = ulong 18446744073709551615\nif eq j 1\nn = mul k d\nend\nif eq j 2\nn = sub mul k d 1\nend\nif eq j 3\nn = sub mul shr k 1 d 1\nend\nif eq j 4\nn = d\nend\nif eq j 5\nn = mul get g 1 6364136223846793005\nput g 1 add n 1\nend\nchk div n %.0f rem n %.0f n\nend\nend\n\n",d,d}
  print "fn main to int"; for(i=0;i<3000;i++)print "t" i; print "if ne get bad 0 0\nret 1\nend\nret 0\nend"}' > "$w/p.om"
if make prog < "$w/p.om" && "$w/prog"; then ok "$t: 3000 divisors, 18000 divisions and remainders right"; else bad "$t: whole program"; fi
# 5. a compiler that makes wrong constants notices, emits divides, and its programs are still right
sed '/^fn xmagu /,/^$/s/^ret add q2 1$/ret add q2 2/' seed/omc/omc.om > "$w/wrong.om"
dir=/dev/null; [ $t = a64linux ] || dir=si/directives/target-$t.om
if make wrong < "$w/wrong.om" && cat $dir "$w/p.om" | "$w/wrong" > "$w/prog2"; then
  chmod +x "$w/prog2"; cmp -s "$w/prog" "$w/prog2" && bad "wrong constants: same program" || { "$w/prog2" && ok "a compiler with wrong constants falls back to divides and stays right" || bad "wrong constants reached a program"; }
else bad "the compiler with wrong constants did not build"; fi
[ $rc = 0 ] && echo "DIVCONST PASS" || echo "DIVCONST FAIL"
exit $rc
