#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# tools/trit/proof/signal-gate.sh [OMC]: the proof of what trit prints (signal.evp), and that trit's own three deciding
# functions are the ones it is about. Their text is taken from trit.om and run on every input they can have.
set -u
cd "$(dirname "$0")/../../.."
case $(uname -m) in x86_64) d=seed/out/omc-x86_64 t=x86linux ;; *) d=seed/out/omc t=a64linux ;; esac
omc=${1:-$d}
case $omc in /*) ;; *) omc=$PWD/$omc ;; esac
w=$(mktemp -d "${TMPDIR:-/tmp}/signal.XXXXXX"); trap 'rm -rf "$w"' EXIT
rc=0
ok() { echo "PASS $*"; }
bad() { echo "FAIL $*"; rc=1; }
make() { "$omc" --target "$t" --out "$w/$1" && chmod +x "$w/$1"; }
p=tools/trit/proof/signal.evp

make store < proofs/evidentia/src/evidentia_store.om && make kernel < proofs/evidentia/src/evidentia_kernel_v2.om || { bad "omc refused the proof tools"; exit 1; }
prove() { rm -f "$w/o"; "$w/store" author "$1" "$w/o" > "$w/log" 2>&1 && "$w/kernel" --verify-v2 "$w/o" --no-axioms >> "$w/log" 2>&1; }
if prove $p && grep -q 'V2_PASS.*axiom_mask=0' "$w/log"; then ok "proof: $(grep -c '^theorem' $p) theorems, no axioms, $(sed -n 's/.*slab_merkle_root=\([0-9a-f]*\).*/root \1/p' "$w/log")"
else bad "proof: $(tail -1 "$w/log" | cut -c1-160)"; fi
broken() { sed "$2" $p > "$w/b.evp"; cmp -s $p "$w/b.evp" && { bad "control $1: nothing changed"; return; }
  prove "$w/b.evp" && bad "control: $1 was accepted" || ok "control: $1 is refused"; }
broken "a daily mode that prints 2" 's/Out.p2 Out.p1 Out.p1 c) t/Out.p2 Out.p1 Out.p2 c) t/'
broken "an emergency without a signature" 's/Trit.t0 Trit.t1 k) Trit.t2 (Switch.and v m)/Trit.t0 Trit.t1 k) Trit.t2 m/'

# What the equations say: lvl v m k, then tmax a b, then emit c t h (c: 0 old, 1 inspect, 2 signal; - is silence)
awk 'BEGIN{ for(v=0;v<2;v++)for(m=0;m<2;m++)for(k=0;k<2;k++) print "l" v m k, (v&&m)?2:k
  for(a=0;a<3;a++)for(b=0;b<3;b++) print "m" a b, (a>b?a:b)
  for(c=0;c<3;c++)for(t=0;t<3;t++)for(h=0;h<2;h++) print "e" c t h, t==0?"-":c==0?t:(c==2&&h&&t==1)?0:1 }' > "$w/want"
table() { # $1 = trit.om: its functions with a main that tries every input
  { printf 'om2\n'; grep '^abstract ' tools/codebook/codebook.om; sed '/^fn sha256 /,$d' seed/trace/sha256.om; grep -v '^abstract ' tools/codebook/codebook.om; sed '/^fn batch /,$d' tools/words/words.om
    sed '/^fn main /,$d' "$1"; cat << 'EOF'
text zwork "2026-01-01T00:00Z|a|b|task|x|r\n"
text zfyi "2026-01-01T00:00Z|a|b|fyi|x|r\n"
fn zput t view uchar * to void
zz = enlarge fb 4096
put fbn 0 len t
for i ulong len t
put fb i get t i
end
end
fn zdig c uchar a ulong b ulong d ulong n ulong to void
put outb 0 c
put outb 1 uchar add a 48
put outb 2 uchar add b 48
put outb 3 uchar add d 48
put outb n 32
wr 1 add n 1
end
fn znum v ulong to void
put outb 0 uchar add v 48
put outb 1 10
wr 1 2
end
fn main to int
for a ulong 2
for b ulong 2
for d ulong 2
put vf 0 a
put ve 0 b
if eq d 0
zput zfyi
else
zput zwork
end
zdig 108 a b d 4
znum ulong open lvl 0 sub get fbn 0 1
end
end
end
for a ulong 3
for b ulong 3
zdig 109 a b 0 3
znum ulong open tmax tritmk uint a tritmk uint b
end
end
put bot 0 98
put bn 0 1
put tl 0 1
for i ulong 64
put hx i 48
end
for a ulong 3
for b ulong 3
for d ulong 2
put inspecting 0 0
put signaling 0 0
if eq a 1
put inspecting 0 1
end
if eq a 2
put signaling 0 1
end
put helping 0 d
zdig 101 a b d 4
if eq emit tritmk uint b 0
put outb 0 45
put outb 1 10
wr 1 2
end
end
end
end
ret 0
end
EOF
  } > "$w/t.om"; make tab < "$w/t.om" && "$w/tab" | sed 's/ b \([0-9]\) n0:0*$/ \1/' > "$w/got" && cmp -s "$w/want" "$w/got"; }
if table tools/trit/trit.om; then ok "lvl, tmax and emit of trit.om equal the proof's equations on all $(wc -l < "$w/want" | tr -d ' ') inputs"
else bad "trit.om differs from the equations"; diff "$w/want" "$w/got" | head -5; fi
mut() { sed "$2" tools/trit/trit.om > "$w/m.om"; cmp -s tools/trit/trit.om "$w/m.om" && { bad "control $1: nothing changed"; return; }
  table "$w/m.om" && { bad "control: $1 not caught"; return; }
  [ "$(wc -l < "$w/got")" = "$(wc -l < "$w/want")" ] && ok "control: $1 is caught" || bad "control: $1 did not run"; }
mut "a trit.om whose level ignores the signature" 's/^if and eq get vf 0 1 eq get ve 0 1$/if eq get ve 0 1/'
mut "a trit.om that signals help for a stop" 's/^if and eq get helping 0 1 ne open t 2$/if eq get helping 0 1/'
[ $rc = 0 ] && echo "TRIT_SIGNAL PASS" || echo "TRIT_SIGNAL FAIL"
exit $rc
