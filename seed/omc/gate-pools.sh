#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# gate-pools.sh [OMC] -- run-time pools (docs/RUNTIME-POOLS.md sections 3, 4, 5, 7 and 11). The compiler
# under test is the argument, else $OMC, else seed/out/omc. The control CTRL (environment) defaults to the
# base omc 1e628c80..., read from history (f615b139), with the pinned bool-field correction and the rules
# copied from the pinned reference below. Retain the historical controls and
# build the unified references separately from the signed pre-release tree.
# Compare every non-pool unit and run the refusal suite on all five controls.
# Cases in seed/omc/tests/pools (NAME.om, NAME.want: stdout, then `status N`). One line per check; last line RC=0 when all passed.
#  0. Controls: CTRL refuses `global P ulong *` (error 16) and `enlarge` (error 3), and every pools case.
#     The cases are generated: `python3 seed/omc/tests/pools/mk.py DIR` gives every committed NAME.om and
#     NAME.want byte for byte (fuzz.py writes the fuzz units at run time).
#  1. Growth and contents (g1): 0 -> 1 .. 4096 -> 2^20 -> 2^27 elements, a uchar pool past 16777216; old
#     values kept, new elements 0, an enlarge at or below the length changes nothing. gf: an f64 and an
#     f32 pool grown and moved, values read back across every grow, len, index = length traps 3.
#  2. Range (g2a-d): index = length traps 3 (exit 103) with no write past it; length + 1 is in range after
#     a grow; a number index past the length compiles (no error 21) and traps 3; a write slice past it.
#  3. Stale base (g3, g3i as OM-2 inline bodies): enlarge inside the value of put, the index of get and
#     the counts of read and write; strace shows mremap moved the regions and their addresses reused.
#     gr: a uchar pool filled by `read 0 P off n` from a pipe (seq 1 200000), n enlarging P every read.
#  4. Pinning (g4): an OM-2 unit whose first global is a pool; objdump shows the same set of X18..X26
#     written as the unit without the pool (g4base), so no pinned register holds the pool.
#  5. Contracts (g5a, g5b): `requires eq len P 0` and `invariant le i len P` are reported
#     `omc-check 1 kept ... rule=runtime` by om2 diag and evaluated at run time (exit 109, 110); a constant
#     index under unroll (g5c) and inline (g5d) keeps its run-time check. Control: len of a sized global
#     folds (g5ctl: erased rule=constant-true).
#  7. Fuzz differential: fuzz.py seeds $POOLS_FUZZ_SEEDS (default 1..8), 400 operations each, against a
#     Python list model, compared at every step (first differing step named).
#  8. Host refusal: under prlimit --as=268435456 enlarge returns -12 exactly, the pool is unchanged and the
#     program ends with its own status 7 (g8a; control: without the limit the same enlarge gives 0);
#     n * element size at or past 2^63 gives -22 (g8b). Recorded only: g8c touching 128 MiB under
#     systemd-run --user --scope -p MemoryMax=64M (expected 137), NOT_RUN without a user manager.
#  9. Untouched pages (g9): a 2 GiB pool with one page touched adds at most 16 kB of VmRSS; control:
#     touching 1024 more pages adds at least 3584 kB.
# 10. Refusals (err-*.om, exact `omc: line N: error K`, N `*` = any line); for the host-word and target
#     cases, the same unit with a sized global compiles (the pool is what is refused).
# 11. Byte identity: each tracked pool user outside tests/pools must be named explicitly in
#     enlarge-users.txt. Every other tracked
#     .om gives the same status, stdout and stderr under OMC and CTRL. POOLS_SKIP_EQUIV=1 skips the
#     comparison (NOT_RUN); POOLS_EQUIV_MAX=N compares only the first N files.
#  S. Server (design 11, srv): 2000 requests of growing and shrinking size from one pool; enlarge calls
#     and growth syscalls (strace) equal the high-water marks of the model; VmRSS at the end is at most
#     the high-water VmRSS + 1024 kB. Control: the leak mode (stdin L) rises past it.
#  M. Mutants (mutants.tsv: NAME, CASE, MARKERS): omc.om with, for each marker m, the line after
#     `note POOLMUT m` replaced by the text after `note POOLMUT-ALT m ` (`note removed` deletes it),
#     compiled by OMC; it must compile g4base right and FAIL its CASE.
#  X. x86linux (docs/X86-LINUX.md): OMC builds the x86-64 compiler from `target x86linux` + omc.om; under
#     qemu-x86_64 (EMULATED, not native x86) it rebuilds itself byte for byte and builds OMC's AArch64
#     compiler byte for byte from omc.om; every g* case and gr, prefixed `target x86linux`, gives
#     NAME.want. Mutants must FAIL their case: x86cmp (no bounds check, g2a), x86base (base not stored
#     after mremap, g1), x86belowlen (n below the length shrinks, g1), x86ovf (no 2^63 overflow test, g8b),
#     x86slotfail (a refused mmap/mremap stored as the base, g8a). Without qemu-x86_64 the section is
#     NOT_RUN and the gate's last line says so.
# POOLS_ONLY="1 3 M" runs only the named sections (0 always runs).
set -eu
O0=$(pwd)
R=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$R"
S=${1:-${OMC:-seed/out/omc}}
case $S in /*) ;; *) if [ -n "${1:-${OMC:-}}" ] && [ -x "$O0/$S" ]; then S=$O0/$S; else S=$R/$S; fi ;; esac
[ -x "$S" ] || { printf 'FAIL: %s missing\n' "$S" >&2; exit 1; }
T=seed/omc/tests/pools
mkdir -p build/seed
B=$(mktemp -d build/seed/pools.XXXXXX)
B=$R/$B
trap 'rm -rf "$B"' EXIT HUP INT TERM
bad() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
say() { printf '%s\n' "$*"; }
on() { [ -z "${POOLS_ONLY:-}" ] && return 0; case " $POOLS_ONLY " in *" $1 "*) return 0 ;; esac; return 1; }
files_differ() {
  [ -f "$1" ] && [ -r "$1" ] && [ -f "$2" ] && [ -r "$2" ] || return 1
  _fd_err=$(mktemp "${TMPDIR:-/tmp}/omc-pools-cmp.XXXXXX") || return 1
  _fd_rc=0
  cmp -s "$1" "$2" >"$_fd_err" 2>&1 || _fd_rc=$?
  _fd_sz=$(wc -c < "$_fd_err" | tr -d ' ')
  rm -f "$_fd_err"
  [ "$_fd_rc" -eq 1 ] && [ "$_fd_sz" -eq 0 ]
}
for t in python3 objdump strace prlimit timeout patch; do command -v $t > /dev/null || bad "$t not found"; done
printf abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMN > $B/letters
seq 1 200000 > $B/seqin
{ cat $B/seqin; wc -c < $B/seqin; echo "status 0"; } > $B/gr.want
FUZZOPS=400
say "compiler under test $S $(sha256sum "$S" | cut -c1-16)"

historical=
previous=
BASE=1e628c80d5bd2ad0b08eb46d8abff66eff284a74e5a302e589c2d61cfe9f7347
if [ -n "${CTRL:-}" ]; then
  case $CTRL in /*) ;; *) CTRL=$O0/$CTRL ;; esac
  [ -x "$CTRL" ] || bad "control: $CTRL missing"
else
  git cat-file blob f615b139:seed/out/omc > $B/ctrl 2> /dev/null || bad "control: commit f615b139 is not in this clone"
  [ "$(sha256sum $B/ctrl | cut -d' ' -f1)" = $BASE ] || bad "control: f615b139:seed/out/omc is not omc $BASE"
  chmod +x $B/ctrl
  # Historical no-pools compiler (f615b139). The bool-field opcode correction is
  # checked on its own pinned image. The reference then learns later rules by
  # copying them from the source at the commit that recorded both reference pins.
  # Later optimizations must not change the oracle before the trial starts.
  #   kwa, kwx, and the kfdctl/kfdmap/kfdres keyword ids 241..243
  #   fn kfdreg through fn hostval, the reference KFD lowering, including
  #   the drm/xe ioctl allowlist and kxezero
  #   mnew, xhmnew, aret, aefival
  #   a64efi: xefa, bare-unit error 25, host words error 25, read/write error 25,
  #   reserved firmware names error 16, missing efirt error 16
  #   s_global: a pool declaration with no fn main is error 9; with fn main it
  #   stays error 16, because this control still has no pool lowering
  mv "$B/ctrl" "$B/ctrl-raw"
  git cat-file blob f615b139:seed/omc/omc.om > "$B/ctrl-src.om"
  git cat-file blob f214bec5703200eafa032f30e1e7a141429d36d8:seed/omc/omc.om > "$B/ctrl-rules.om"
  printf '%s  %s\n' be377ca6ca0773ae9e70ffd52c8748a24dc2f92eea1e52fb2cf0f3bab987a502 "$B/ctrl-rules.om" | sha256sum -c --quiet -
  python3 - "$B/ctrl-raw" "$B/ctrl-src.om" "$B/ctrl" "$B/ctrl-rules.om" <<'PYBOOL'
from pathlib import Path
import hashlib, subprocess, sys
raw, source, out, current = map(Path, sys.argv[1:])
sha = lambda b: hashlib.sha256(b).hexdigest()
assert sha(raw.read_bytes()) == '1e628c80d5bd2ad0b08eb46d8abff66eff284a74e5a302e589c2d61cfe9f7347'
data = source.read_bytes()
assert sha(data) == 'de4099cad761a315d6bf9898bc29eb18b9eedddb568594d41e80d0de462f4199'
s = data.decode()
for fn, old, new in [
    ('ldop', 'if eq t 2', 'if or eq t 1 eq t 2'),
    ('stop', 'if or eq t 2 eq t 6', 'if or or eq t 1 eq t 2 eq t 6'),
]:
    start = s.index('fn '+fn+' t ulong to ulong\n')
    end = s.index('\nfn ', start + 1)
    part = s[start:end]
    assert part.count(old+'\n') == 1
    s = s[:start] + part.replace(old+'\n', new+'\n') + s[end:]
assert sha(s.encode()) == '33e993b566c5dbd36fa9d3a063584019485777841d4e4252655503bd9374b418'
bool_image = subprocess.run([raw], input=s.encode(), capture_output=True, check=True, timeout=60).stdout
assert sha(bool_image) == 'a0db6165a56811f1315cb445b037568a13bd40d82a155636a53550d123db8748'
bool_path = out.with_name('ctrl-bool')
bool_path.write_bytes(bool_image); bool_path.chmod(0o700)
probe = b'struct W a uint f bool end\nfn main to int\nw = new W 1 false\nput w f true\nif get w f\nret 7\nend\nret 1\nend\n'
for compiler, want, suffix in [(raw, -4, 'raw'), (bool_path, 7, 'corrected')]:
    p = subprocess.run([compiler], input=probe, capture_output=True, check=True, timeout=60)
    exe = out.with_name('bool-probe-'+suffix)
    exe.write_bytes(p.stdout); exe.chmod(0o700)
    result = subprocess.run([exe], capture_output=True, timeout=10)
    assert result.returncode == want, (suffix, result.returncode, want)
print('PASS historical control bool correction: original SIGILL, corrected exit 7; source and image pins match')

def fn_span(text, name, end_name=None):
    lines = text.splitlines(keepends=True)
    start = next(i for i, line in enumerate(lines) if line.startswith('fn '+name+' '))
    if end_name is None:
        end = next(i for i, line in enumerate(lines) if i > start and line.startswith('fn '))
    else:
        end = next(i for i, line in enumerate(lines) if i > start and line.startswith('fn '+end_name+' '))
    return ''.join(lines[start:end])

def replace_fn(text, name, body):
    lines = text.splitlines(keepends=True)
    start = next(i for i, line in enumerate(lines) if line.startswith('fn '+name+' '))
    end = next(i for i, line in enumerate(lines) if i > start and line.startswith('fn '))
    if not body.endswith('\n'):
        body += '\n'
    return ''.join(lines[:start]) + body + ''.join(lines[end:])

cur = current.read_text()
kfd = fn_span(cur, 'kfdreg', 'hostval')
mnew = fn_span(cur, 'mnew')
xhmnew = fn_span(cur, 'xhmnew')
aret = fn_span(cur, 'aret', 'aefival')
aefival = fn_span(cur, 'aefival', 'afw').replace('mul sub f 1 8', 'mul sub f 1 6')
kwa = fn_span(cur, 'kwa')
kwx = fn_span(cur, 'kwx')
assert 'fn kxezero ' in kfd
assert '3224396870' in kfd
assert 'global d2site ' not in s
s = s.replace(
    'global xtarget ulong 1\n',
    'global xtarget ulong 1\n'
    'note xefa: 1 when the unit\'s first line is target a64efi. 0 on every other unit.\n'
    'global xefa ulong 1\n'
    'note d2site: one cell for the fail-path writes copied with the KFD and a64efi code.\n'
    'global d2site ulong 1\n',
    1)
s = s.replace('fn kw w ulong to ulong\n', kwa + kwx + 'fn kw w ulong to ulong\n', 1)
old_kw = (
    'if eq w 31359662648747367\n'
    'ret 240\n'
    'end\n'
    'if eq w 461229747302\n'
)
new_kw = (
    'if eq w 31359662648747367\n'
    'ret 240\n'
    'end\n'
    'if eq w 119247139530347\n'
    'ret 241\n'
    'end\n'
    'if eq w 123563749434987\n'
    'ret 242\n'
    'end\n'
    'if eq w 126879548073579\n'
    'ret 243\n'
    'end\n'
    'if eq w 461229747302\n'
)
assert s.count(old_kw) == 1
s = s.replace(old_kw, new_kw, 1)
s = replace_fn(s, 'mnew', mnew)
s = replace_fn(s, 'xhmnew', xhmnew)
hook = (
    'if and ge c 241 le c 243\n'
    'mtinit\n'
    'if eq c 241\n'
    'kctl dst x\n'
    'else\n'
    'mnew c dst x\n'
    'end\n'
    'ret\n'
    'end\n'
)
anchor = (
    'x = mul get depth 0 32\n'
    'put a_ar add get a_rb 77 add x 7 get nslot 0\n'
    'note VFIO words are program-only. These IDs are disjoint from efi178, qty223 and peername224.\n'
)
assert s.count(anchor) == 1
s = s.replace(anchor, anchor.split('note VFIO')[0] + hook + 'note VFIO words are program-only. These IDs are disjoint from efi178, qty223 and peername224.\n', 1)
xhook = (
    'if and ge c 241 le c 243\n'
    'mtinit\n'
    'if eq c 241\n'
    'kctl dst x\n'
    'else\n'
    'xhmnew c dst x\n'
    'end\n'
    'ret\n'
    'end\n'
)
xanchor = (
    'x = mul get depth 0 32\n'
    'put a_ar add get a_rb 77 add x 7 get nslot 0\n'
    'if and ge c 236 le c 238\n'
)
assert s.count(xanchor) == 1
s = s.replace(xanchor, xanchor.split('if and ge c 236')[0] + xhook + 'if and ge c 236 le c 238\n', 1)
disp = 'if or or and ge c 228 le c 232 or eq c 233 eq c 235 and ge c 236 le c 240\n'
assert s.count(disp) == 1
s = s.replace(disp, disp.replace('le c 240', 'le c 243'), 1)
host = 'fn hostval c ulong dst ulong to void\n'
assert s.count(host) == 1
s = s.replace(host, kfd + host, 1)
s = s.replace(
    'fn newname w ulong l ulong s ulong to void\n',
    'fn newname w ulong l ulong s ulong to void\n'
    'if le l 8\n'
    'if ne kwx w 0\n'
    'fail 16\n'
    'end\n'
    'end\n',
    1)
s = s.replace(
    'fn addname w ulong r ulong t ulong ln ulong k ulong a ulong to void\n',
    'fn addname w ulong r ulong t ulong ln ulong k ulong a ulong to void\n'
    'if ne kwx w 0\n'
    'fail 16\n'
    'end\n',
    1)
s = s.replace(
    'xhost c dst\n'
    'ret\n'
    'end\n'
    'if ne get xtarget 0 0\n'
    'fail 25\n'
    'end\n'
    'note Function mode (no program image: no argv in x27, no x28 stack floor, no globals) refuses host\n',
    'xhost c dst\n'
    'ret\n'
    'end\n'
    'if ne get xtarget 0 0\n'
    'fail 25\n'
    'end\n'
    'note target a64efi has no Linux beneath it: every host word is error 25.\n'
    'if ne get xefa 0 0\n'
    'fail 25\n'
    'end\n'
    'note Function mode (no program image: no argv in x27, no x28 stack floor, no globals) refuses host\n',
    1)
s = s.replace(
    'if and eq get tw 0 115888505632888 eq get tl 0 6\n'
    'put xtarget 0 2\n'
    'else\n'
    'fail 25\n'
    'end\n',
    'if and eq get tw 0 115888505632888 eq get tl 0 6\n'
    'put xtarget 0 2\n'
    'else\n'
    'if and eq get tw 0 115888505501281 eq get tl 0 6\n'
    'put xefa 0 1\n'
    'else\n'
    'fail 25\n'
    'end\n'
    'end\n',
    1)
s = s.replace(
    'c = kw get tw 0\n'
    'if eq c 178\n'
    'xefival dst\n'
    'ret\n'
    'end\n',
    'c = kw get tw 0\n'
    'if ne get xefa 0 0\n'
    'ca = kwa get tw 0\n'
    'if eq ca 178\n'
    'aefival dst\n'
    'ret\n'
    'end\n'
    'end\n'
    'if eq c 178\n'
    'xefival dst\n'
    'ret\n'
    'end\n',
    1)
s = s.replace(
    'if ne get xtarget 0 0\n'
    'put oc 0 512\n'
    'if eq get xtarget 0 2\n'
    'if eq get progmode 0 0\n'
    'fail 25\n'
    'end\n',
    'if ne get xefa 0 0\n'
    'if eq get progmode 0 0\n'
    'fail 25\n'
    'end\n'
    'end\n'
    'if ne get xtarget 0 0\n'
    'put oc 0 512\n'
    'if eq get xtarget 0 2\n'
    'if eq get progmode 0 0\n'
    'fail 25\n'
    'end\n',
    1)
old_vs = (
    'fn vs_call c ulong fk ulong fv ulong e ulong ro ulong rn ulong to void\n'
    'if ne get xtarget 0 0\n'
    'xio c fk fv e ro rn\n'
    'ret\n'
    'end\n'
    'save\n'
)
new_vs = (
    'fn vs_call c ulong fk ulong fv ulong e ulong ro ulong rn ulong to void\n'
    'if ne get xtarget 0 0\n'
    'xio c fk fv e ro rn\n'
    'ret\n'
    'end\n'
    'note target a64efi: read and write are Linux system calls; there is no Linux beneath the image\n'
    'if ne get xefa 0 0\n'
    'fail 25\n'
    'end\n'
    'save\n'
)
assert s.count(old_vs) == 1
s = s.replace(old_vs, new_vs, 1)
needle = 'fn xefival '
assert needle in s
s = s.replace(needle, aret + aefival + needle, 1)
old_sg = (
    'fn s_global to void\n'
    'w = topname\n'
    't = typeword\n'
    'elemtype t\n'
    'n = lenval 16\n'
)
new_sg = (
    'fn s_global to void\n'
    'w = topname\n'
    't = typeword\n'
    'elemtype t\n'
    'note a lone * after the element type is a run-time pool. With no fn main, program mode is\n'
    'note off and the current compiler refuses that declaration with error 9 (sg_pool). A pool\n'
    'note in program mode stays unknown here, so lenval still reports error 16.\n'
    'pc = get cur 0\n'
    'pl = get line 0\n'
    'tok\n'
    'if eq get tk 0 1\n'
    'if eq get tl 0 1\n'
    'if eq get tw 0 42\n'
    'if eq get progmode 0 0\n'
    'fail 9\n'
    'end\n'
    'end\n'
    'end\n'
    'end\n'
    'put cur 0 pc\n'
    'put line 0 pl\n'
    'n = lenval 16\n'
)
assert s.count(old_sg) == 1
s = s.replace(old_sg, new_sg, 1)
assert sha(s.encode()) == 'fade440bf294a579063046d9bcea980e47d947872d64b99ed05535faebaa0ffc'
image = subprocess.run([raw], input=s.encode(), capture_output=True, check=True, timeout=180).stdout
assert sha(image) == '6ce6b19fc4eb3ddf80e0ef94b3fd68b920795da762c2586a0d0538987e32cb77'
out.write_bytes(image); out.chmod(0o700)
p = subprocess.run([out], input=probe, capture_output=True, check=True, timeout=60)
exe = out.with_name('bool-probe-final')
exe.write_bytes(p.stdout); exe.chmod(0o700)
result = subprocess.run([exe], capture_output=True, timeout=10)
assert result.returncode == 7, result.returncode
print('PASS historical control a64efi refusals, KFD words, xe allowlist and pool-without-main: source and image pins match')
PYBOOL
  # Keep the original historical checks. Rebuild the differential reference independently
  # with the pinned rung below omc. No source from the compiler being tested enters here.
  historical=$B/ctrl
  git cat-file blob b935ae5481c67804e2610fdf124bd828b115ef47:seed/omc/omc.om > "$B/frozen.om"
  printf '%s  %s\n' 00dfd741630151f50cec7f7d609991fd325862eb1d82d11a8ef7711f7c7e9cb6 "$B/frozen.om" \
    69c30a419c7d6dc6ed34266159bdc90d27ad98a76ac88b833ac002fa00f4bb77 seed/rung4/om4.bin | sha256sum -c --quiet -
  patch --batch --fuzz=0 "$B/frozen.om" < "$T/no-pools.patch"
  printf '%s  %s\n' 5c51e0f2ede50d481a4c3448eefa3daae7b1f7ff16928af04b6b047b420584fe "$B/frozen.om" | sha256sum -c --quiet -
  CTRL=$B/no-pools
  seed/rung4/om4.bin < "$B/frozen.om" > "$CTRL"
  printf '%s  %s\n' 207f2d655b8cca9704981284c8b51f9654934e51d2b651b5f67c460437773c25 "$CTRL" | sha256sum -c --quiet -
  chmod 700 "$CTRL"
  previous=$CTRL

  # Build the M1 reference with the pinned om4 rung. Neither the source nor
  # the binary under test is used to construct the comparison compiler.
  # Keep runtime pools in the builder so it can compile the unified parser.
  # Remove them from the language accepted by the reference itself.
  stock=6984253cbcd79ae9135530a2afabc4af68a03db6
  CTRL=$B/no-pools-m1
  (
    set -eu
    mkdir "$B/m1"
    units=seed/omc/uni/omc-uni.units
    git cat-file blob "$stock:$units" > "$B/units"
    printf '%s  %s\n' 929428ba875ad94f4c593542dff17e3798ba3156c00c3187e25bce5d2d227d34 "$B/units" | sha256sum -c --quiet -
    git archive "$stock" seed/omc/uni/omc_compose.om "$units" \
      $(awk 'NF == 2 && $1 !~ /^#/ {print $2}' "$B/units") > "$B/m1.tar"
    tar -xf "$B/m1.tar" -C "$B/m1"
    cd "$B/m1"
    core=seed/omc/omc.om
    printf '%s  %s\n' 2da855ad72af473b2ea1ccdf040545e2bcfb2674a096cf07a7b44e342722f6b4 "$core" | sha256sum -c --quiet -
    patch --batch --fuzz=0 "$core" < "$R/$T/control-stack.patch"
    printf '%s  %s\n' 02a2d585e5f399a6051f51e725eb6f5f62c42131d6b44e37d6ef1678023ae8d3 "$core" | sha256sum -c --quiet -
    "$R/seed/rung4/om4.bin" < "$core" > builder
    printf '%s  %s\n' 2b478d7307a6f9ae7ca764a7729e79c319f427e1a34a9a9315c3a774dd957ca1 builder | sha256sum -c --quiet -
    chmod 700 builder
    ./builder < seed/omc/uni/omc_compose.om > composer
    printf '%s  %s\n' e74fb138376aa7cae44ce18334fcb936804cffc543a8b37cb1b870a9391ea55a composer | sha256sum -c --quiet -
    chmod 700 composer
    patch --batch --fuzz=0 "$core" < "$R/$T/control-no-pools.patch"
    printf '%s  %s\n' 90eed9abc62c95ca98abdc9b008e6717afcc2023d1333fc6b21509f3bb099a92 "$core" | sha256sum -c --quiet -
    ./composer --manifest "$units" --target a64linux --out ordinary.om
    sed '1s/^om2$/om2 stack256 oom/' ordinary.om > reference.om
    printf '%s  %s\n' 544beef96a8ada6f59c7cc0c27203ca359c18c3a7749efce742abd6e950256ed reference.om | sha256sum -c --quiet -
    ./builder < reference.om > "$CTRL"
    printf '%s  %s\n' 62f6e240d71cab2d287b950c708f4d9e3e35838ae98f29988dc5af749668f4b0 "$CTRL" | sha256sum -c --quiet -
    chmod 700 "$CTRL"
    # Keep the uncorrected M1 as a refusal control. An input register's
    # range is invalid after a rotate. Model only the type bounds here,
    # independently of the optimizer and the compiler under test.
    patch --batch --fuzz=0 "$core" < "$R/$T/control-rotate.patch"
    printf '%s  %s\n' 42053257abdf3d99b033334260e465c89f72a3a5d8c3f795d0c620b9e7815747 "$core" | sha256sum -c --quiet -
    ./composer --manifest "$units" --target a64linux --out ranges.om
    sed '1s/^om2$/om2 stack256 oom/' ranges.om > control.om
    printf '%s  %s\n' 55585ce877eafc9742d16ca3f8440efd26d1b12f9507b2e10d4175f3018f37c0 control.om | sha256sum -c --quiet -
    ./builder < control.om > "$B/no-pools-typed"
    printf '%s  %s\n' 09e31b15b23d82ebff1c0cfda4a66a17a94d28b53c193c1d38e26fe6e8c1b8e9 "$B/no-pools-typed" | sha256sum -c --quiet -
    chmod 700 "$B/no-pools-typed"
    # The reference without a budget check still records the two old E12s.
    # Track registers directly in the reference allocator. Its guard handles
    # ordinary leaves only. No compiler-under-test source enters this build.
    patch --batch --fuzz=0 "$core" < "$R/$T/control-leaf.patch"
    printf '%s  %s\n' 4fa1cd7584368abfcc9cd9bb8b4df157ac34fc2b912df5de98da7cac6b2ee665 "$core" | sha256sum -c --quiet -
    ./composer --manifest "$units" --target a64linux --out leaves.om
    sed '1s/^om2$/om2 stack256 oom/' leaves.om > balanced.om
    printf '%s  %s\n' 9deacd2922ee2b756905c358d716e103930fc7fc54f7b186a4bf1cc53a048a66 balanced.om | sha256sum -c --quiet -
    ./builder < balanced.om > "$B/no-pools-leaves"
    printf '%s  %s\n' e492b0eb0b3a6891ac1cab089de3ed77fde69dd4af724a550eb31b15015a2a9b "$B/no-pools-leaves" | sha256sum -c --quiet -
    chmod 700 "$B/no-pools-leaves"
  )
  untyped=$CTRL
  pressure=$B/no-pools-typed
  CTRL=$B/no-pools-leaves
  for unit in seed/modules/rm6/gate_rm6.om train/omega-llm/tools/wscore/wscore.om; do
    rc=0
    "$pressure" < "$unit" > "$B/refused" 2>"$B/reason" || rc=$?
    [ "$rc" = 12 ] && [ ! -s "$B/refused" ] && grep -Eq '^omc: line [0-9]+: error 12$' "$B/reason" || bad "missing historical register refusal: $unit"
    "$CTRL" < "$unit" > "$B/recovered" || bad "reference failed on $unit"
    [ -s "$B/recovered" ] || bad "empty reference artifact: $unit"
    say "PASS reference: $unit historical error 12, current reference emits code"
  done
fi
say "control $CTRL $(sha256sum "$CTRL" | cut -c1-16)"

firstdiff() { # firstdiff GOT WANT -> the first differing line (the step), on stdout
  awk 'NR == FNR { g[FNR] = $0; n = FNR; next }
       { m = FNR; if (!(FNR in g) || g[FNR] != $0) { printf "step %d: got \"%s\", wanted \"%s\"", FNR, (FNR in g) ? g[FNR] : "(nothing)", $0; f = 1; exit } }
       END { if (!f && n > m) printf "step %d: got \"%s\", wanted nothing", m + 1, g[m + 1] }' "$1" "$2"
}
regs() { # regs BIN -> the sorted set of X18..X26 that the code writes (ELF headers skipped)
  ph=$(od -An -j56 -N2 -tu2 "$1" | tr -d ' ')
  objdump -D -b binary -m aarch64 --start-address=$((64 + 56 * ph)) "$1" | awk -F'\t' 'NF >= 4 {
    m = $3; gsub(/ /, "", m)
    if (m ~ /^(st.*|cmp|cmn|tst|cbn?z|tbn?z|b|b\..*|bl|ret|br|blr|prfm)$/) next
    n = split($4, o, ","); k = (m ~ /^ldp/) ? 2 : 1
    for (j = 1; j <= k && j <= n; j++) { r = o[j]; gsub(/[ \t]/, "", r); sub(/^w/, "x", r)
      if (r ~ /^x(1[89]|2[0-6])$/) s[r] = 1 } }
    END { for (r in s) print r }' | sort | tr '\n' ' '
}
dline() { grep -nxF "$2" "$T/$1.om" | cut -d: -f1; }
ck() { # ck CC NAME: compile and run case NAME with compiler CC; 0 when it gives NAME.want, else 1 and $B/why
  cc=$1; n=$2; src=$T/$n.om; want=$T/$n.want; pre=; inp=/dev/null
  case $n in fuzz:*)
    s=${n#fuzz:}; src=$B/fz$s.om; want=$B/fz$s.want
    [ -f $src ] || python3 $T/fuzz.py $s $FUZZOPS $src $want ;;
  esac
  case $n in g3|g3i) inp=$B/letters ;; gr) inp=$B/seqin; want=$B/gr.want ;; g8a) pre="prlimit --as=268435456" ;; esac
  "$cc" < $src > $B/c.bin 2> $B/c.err; rc=$?
  [ $rc = 0 ] || { echo "$n: compile $rc ($(head -c 200 $B/c.err))" > $B/why; return 1; }
  chmod +x $B/c.bin
  if [ $n = gr ]; then cat $inp | $pre timeout ${TO:-300} $B/c.bin > $B/c.out 2> /dev/null; x=$?
  else $pre timeout ${TO:-300} $B/c.bin < $inp > $B/c.out 2> /dev/null; x=$?; fi
  echo "status $x" >> $B/c.out
  cmp -s $B/c.out $want || { echo "$n: $(firstdiff $B/c.out $want)" > $B/why; return 1; }
  case $n in
    g4) r1=$(regs $B/c.bin)
        "$cc" < $T/g4base.om > $B/c.base 2> /dev/null || { echo "g4base: compile failed" > $B/why; return 1; }
        r0=$(regs $B/c.base)
        [ "$r1" = "$r0" ] || { echo "g4: X18..X26 written {$r1}, without the pool {$r0}" > $B/why; return 1; }
        echo "$r1" > $B/regs ;;
    g5a|g5b)
        if [ $n = g5a ]; then L=$(dline g5a 'requires eq len P 0'); k=requires; else L=$(dline g5b 'invariant le i len P'); k=invariant; fi
        w="omc-check 1 kept line=$L rule=runtime kind=$k"
        grep -qxF "$w" $B/c.err || { echo "$n: no '$w' in om2 diag ($(grep omc-check $B/c.err | head -2 | tr '\n' ';'))" > $B/why; return 1; } ;;
  esac
  return 0
}
run() { # run NAME: ck with the compiler under test, or fail the gate
  ck "$S" $1 || bad "$(cat $B/why)"
}

# 0. Run all the refusal checks against every pinned control when using the default.
reference=$CTRL
for CTRL in ${historical:+"$historical"} ${previous:+"$previous"} ${untyped:+"$untyped"} ${pressure:+"$pressure"} "$reference"; do
say "checking no-pools control $(sha256sum "$CTRL" | cut -c1-16)"
printf 'global P ulong *\nfn main to int\nret 0\nend\n' > $B/w.om
"$CTRL" < $B/w.om > /dev/null 2> $B/w.err && bad "control: CTRL accepted 'global P ulong *'"
[ "$(head -1 $B/w.err)" = "omc: line 1: error 16" ] || bad "control: CTRL on 'global P ulong *': $(head -1 $B/w.err)"
printf 'global P ulong 4\nfn main to int\nr = enlarge P ulong 8\nret 0\nend\n' > $B/w.om
"$CTRL" < $B/w.om > /dev/null 2> $B/w.err && bad "control: CTRL accepted enlarge"
[ "$(head -1 $B/w.err)" = "omc: line 3: error 3" ] || bad "control: CTRL on enlarge: $(head -1 $B/w.err)"
say "PASS control: CTRL refuses 'global P ulong *' (error 16) and enlarge (error 3)"
set +e; python3 $T/mk.py $B/regen > $B/regen.log 2>&1; rc=$?; set -e
[ $rc = 0 ] || bad "control: mk.py exit $rc ($(head -c 200 $B/regen.log))"
n=0
for f in $B/regen/*; do
  cmp -s $f $T/$(basename $f) || bad "control: mk.py output $(basename $f) differs from $T/$(basename $f)"
  n=$((n + 1))
done
for f in $T/*.om $T/*.want; do [ -f $B/regen/$(basename $f) ] || bad "control: $f is not written by mk.py"; done
say "PASS control: mk.py (exit 0) regenerates all $n committed case files byte for byte"
n=0
for f in $T/g*.om $T/srv.om; do
  c=$(basename $f .om); case $c in g4base|g5ctl) continue ;; esac
  "$CTRL" < $f > /dev/null 2> $B/w.err && bad "control: CTRL accepted $c"
  grep -q '^omc: line [0-9]*: error \(16\|3\)$' $B/w.err || bad "control: CTRL on $c: $(head -1 $B/w.err)"
  n=$((n + 1))
done
say "PASS control: CTRL refuses all $n pools cases (error 16 or 3)"
done
CTRL=$reference

# 1. growth and contents
if on 1; then
  run g1; say "PASS 1 growth: g1 0..2^27 elements, uchar pool past 16777216, old kept, new 0"
  run gf; say "PASS 1 growth: gf f64 and f32 pools grown 40 times beside a blocker pool, values kept, len, index = len traps 3"
fi

# 2. range
if on 2; then
  for c in g2a g2b g2c g2d; do run $c; say "PASS 2 range: $c, $(sed -n '1s/^note gate-pools 2: //p' $T/$c.om | cut -c1-110)"; done
fi

# 3. stale base
if on 3; then
  for c in g3 g3i; do
    run $c
    strace -f -qq -e trace=mmap,mremap,munmap -o $B/st $B/c.bin < $B/letters > /dev/null 2>&1 || true
    mr=$(python3 - $B/st << 'EOF'
import re, sys
moves = reuse = 0; freed = []
def hit(a, l):
    return any(f < a + l and a < f + fl for f, fl in freed)
for line in open(sys.argv[1]):
    m = re.search(r"mremap\((0x[0-9a-f]+), (\d+), (\d+), [^)]*\) = (0x[0-9a-f]+)", line)
    if m:
        old, ol, nl, new = int(m[1], 16), int(m[2]), int(m[3]), int(m[4], 16)
        if new != old:
            reuse += hit(new, nl); moves += 1; freed.append((old, ol))
        continue
    m = re.search(r"mmap\(NULL, (\d+),.*\) = (0x[0-9a-f]+)", line)
    if m:
        reuse += hit(int(m[2], 16), int(m[1]))
print(moves, reuse)
EOF
)
    set -- $mr
    [ "$1" -gt 0 ] && [ "$2" -gt 0 ] || bad "3 $c: mremap moves $1, address reuses $2 (both must be above 0)"
    say "PASS 3 stale base: $c right after $1 moving mremaps and $2 reuses of a vacated address"
  done
  run gr
  say "PASS 3 stale base: gr read 0 P off n from a pipe, n enlarging P before each read: $(wc -c < $B/seqin) bytes back"
fi

# 4. pinning
if on 4; then run g4; say "PASS 4 pinning: g4 X18..X26 written {$(cat $B/regs | sed 's/ $//')} = g4base's; output right"; fi

# 5. contracts
if on 5; then
  run g5a; say "PASS 5 contracts: g5a requires eq len P 0 kept rule=runtime, false after the grow (109)"
  run g5b; say "PASS 5 contracts: g5b invariant le i len P kept rule=runtime, false at 9 (110)"
  run g5c; say "PASS 5 contracts: g5c constant index under unroll keeps its run-time check (103)"
  run g5d; say "PASS 5 contracts: g5d constant index in an inline body keeps its run-time check (103)"
  "$S" < $T/g5ctl.om > /dev/null 2> $B/w.err || bad "5 control: g5ctl does not compile"
  w="omc-check 1 erased line=$(dline g5ctl 'requires eq len G 8') rule=constant-true kind=requires"
  grep -qxF "$w" $B/w.err || bad "5 control: g5ctl has no '$w'"
  say "PASS 5 control: len of a sized global folds (g5ctl erased rule=constant-true)"
fi

# 7. fuzz differential
if on 7; then
  for s in ${POOLS_FUZZ_SEEDS:-1 2 3 4 5 6 7 8}; do
    run fuzz:$s
    say "PASS 7 fuzz seed $s: $(($(wc -l < $B/fz$s.want) - 1)) steps equal to the list model, $(tail -1 $B/fz$s.want)"
  done
fi

# 8. host refusal
if on 8; then
  run g8a; say "PASS 8 refusal: g8a under prlimit --as=268435456 enlarge gives -12, pool unchanged, own status 7"
  timeout 300 $B/c.bin > $B/c.out 2> /dev/null || true
  [ "$(sed -n 2p $B/c.out)" = 0 ] || bad "8 control: without the limit the 8 GiB enlarge gave '$(sed -n 2p $B/c.out)', wanted 0"
  say "PASS 8 control: without the limit the same 8 GiB enlarge gives 0"
  run g8b; say "PASS 8 overflow: g8b n * size at or past 2^63 gives -22, just below -12, pool unchanged"
  "$S" < $T/g8c.om > $B/g8c 2> $B/w.err || bad "8 g8c: compile failed ($(head -1 $B/w.err))"
  chmod +x $B/g8c
  if systemd-run --user --scope -q true > /dev/null 2>&1; then
    set +e; systemd-run --user --scope -q -p MemoryMax=64M $B/g8c > /dev/null 2>&1; x=$?; set -e
    say "RECORD 8 cgroup: g8c touching 128 MiB under systemd-run --user --scope -p MemoryMax=64M: exit $x (expected 137)"
  else
    say "NOT_RUN 8 cgroup: systemd-run --user is unavailable (g8c, MemoryMax=64M)"
  fi
fi

# 9. untouched pages
if on 9; then
  "$S" < $T/g9.om > $B/g9 2> $B/w.err || bad "9: compile failed ($(head -1 $B/w.err))"
  chmod +x $B/g9
  set +e; timeout 300 $B/g9 > $B/g9.out; x=$?; set -e
  [ $x = 0 ] || bad "9: g9 exit $x"
  set -- $(cat $B/g9.out)
  [ "$1" = 2147483648 ] || bad "9: len $1"
  [ $(($3 - $2)) -le 16 ] || bad "9: a 2 GiB pool with one page touched added $(($3 - $2)) kB of VmRSS (at most 16)"
  [ $(($4 - $3)) -ge 3584 ] || bad "9 control: 1024 pages touched added only $(($4 - $3)) kB"
  say "PASS 9 untouched pages: 2 GiB pool, one page touched: VmRSS +$(($3 - $2)) kB; control 1024 pages: +$(($4 - $3)) kB"
fi

# 10. refusals
if on 10; then
  n=0
  for f in $T/err-*.om; do
    c=$(basename $f .om); w=$(cat $T/$c.want)
    set +e; "$S" < $f > /dev/null 2> $B/w.err; rc=$?; set -e
    k=${w##* }; got=$(head -1 $B/w.err)
    [ $rc = $k ] || bad "10 $c: status $rc ($got), wanted error $k"
    case $w in
      *"line *:"*) case $got in "omc: line "*": error $k") ;; *) bad "10 $c: '$got'" ;; esac ;;
      *) [ "$got" = "$w" ] || bad "10 $c: '$got', wanted '$w'" ;;
    esac
    n=$((n + 1))
  done
  say "PASS 10 refusals: $n units refused with their exact code and line"
  for c in err-x86efi err-devctl err-mapwrite; do
    sed 's/^global P \([a-z0-9]*\) \*$/global P \1 64/; s/^r = enlarge P .*/r = long 0/' $T/$c.om > $B/tw.om
    "$S" < $B/tw.om > /dev/null 2> $B/w.err || bad "10 control: $c with a sized global: $(head -1 $B/w.err)"
  done
  say "PASS 10 control: err-x86efi, err-devctl, err-mapwrite compile with a sized global in place of the pool"
fi

# 11. byte identity
if on 11; then
  git grep -nw enlarge -- '*.om' '*.omegese' | grep -v "^$T/" > $B/scan || true
  grep -v '^[^:]*:[0-9]*:note ' $B/scan > $B/scanuse || true
  sed 's/^/SCAN /' $B/scan | cut -c1-160
  # Units that use the word on purpose are listed by name in $T/enlarge-users.txt (design 7.11: "except the files
  # that name enlarge, listed by name"); any other user fails, and the listed ones leave the byte identity list.
  cut -d: -f1 $B/scanuse | sort -u > $B/users
  grep -v '^#' $T/enlarge-users.txt | sort -u > $B/allowed
  # An exemption must name an actual tracked unit with the excluded feature.
  # This also prevents a future file being exempted outside its own change.
  while IFS= read -r unit; do
    [ -n "$unit" ] || bad "11 inventory: blank entry"
    case "$unit" in *.om) ;; *) bad "11 inventory: not an Omega unit: $unit" ;; esac
    [ -f "$unit" ] && git --literal-pathspecs ls-files --error-unmatch -- "$unit" > /dev/null 2>&1 ||
      bad "11 inventory: not a tracked file: $unit"
    grep -qxF "$unit" "$B/users" || grep -qE '^global [^ ]+ [^ ]+ \*$' "$unit" ||
      bad "11 inventory: no enlarge or run-time pool declaration: $unit"
  done < $B/allowed
  if [ -n "$(comm -23 $B/users $B/allowed)" ]; then bad "11 scan: units use enlarge outside $T and are not listed in $T/enlarge-users.txt: $(comm -23 $B/users $B/allowed | tr '\n' ' ')"; fi
  say "PASS 11 scan: git grep -nw enlarge outside $T: $(wc -l < $B/scan) lines; units using the word: $(tr '\n' ' ' < $B/users)(each listed in enlarge-users.txt); the rest are notes"
  if [ "${POOLS_SKIP_EQUIV:-0}" = 1 ]; then
    say "NOT_RUN 11 byte identity (POOLS_SKIP_EQUIV=1)"
  else
    git ls-files '*.om' | grep -v "^$T/" | grep -vxF -f $B/allowed > $B/files
    [ -z "${POOLS_EQUIV_MAX:-}" ] || { head -n "$POOLS_EQUIV_MAX" $B/files > $B/f2; mv $B/f2 $B/files; }
    n=0; d=0
    while read -r f; do
      n=$((n + 1))
      set +e
      timeout 60 "$S" < "$f" > $B/ea 2> $B/eae; a=$?
      timeout 60 "$CTRL" < "$f" > $B/eb 2> $B/ebe; b=$?
      set -e
      ea_rc=0; cmp -s "$B/ea" "$B/eb" || ea_rc=$?
      eae_rc=0; cmp -s "$B/eae" "$B/ebe" || eae_rc=$?
      if [ "$a" != "$b" ] || [ "$ea_rc" -ne 0 ] || [ "$eae_rc" -ne 0 ]; then d=$((d + 1)); say "DIFF $f $a $b"; fi
    done < $B/files
    [ $d = 0 ] || bad "11 byte identity: $d of $n units differ"
    "$S" < $T/g1.om > $B/ea 2> $B/eae || true; "$CTRL" < $T/g1.om > $B/eb 2> $B/ebe || true
    files_differ "$B/eae" "$B/ebe" || bad "11 control: the comparison does not tell g1 apart"
    say "PASS 11 byte identity: $n tracked units, status stdout stderr equal under OMC and CTRL${POOLS_EQUIV_MAX:+ (first $POOLS_EQUIV_MAX only)}; control g1 differs"
  fi
fi

# S. server
if on S; then
  "$S" < $T/srv.om > $B/srv 2> $B/w.err || bad "S: compile failed ($(head -1 $B/w.err))"
  chmod +x $B/srv
  set +e; timeout 300 strace -f -qq -e trace=mmap,mremap -o $B/st $B/srv < /dev/null > $B/srv.out; x=$?; set -e
  [ $x = 0 ] || bad "S: srv exit $x"
  set -- $(cat $B/srv.out)
  w() { sed -n "s/^$1 //p" $T/srv.want; }
  [ "$1" = "$(w hw)" ] && [ "$2" = "$(w calls)" ] && [ "$3" = "$(w marks)" ] && [ "$6" = "$(w cs)" ] ||
    bad "S: hw $1 calls $2 marks $3 cs $6, wanted $(tr '\n' ' ' < $T/srv.want)"
  sc=$(grep -c 'm\(re\)\?map(' $B/st)
  [ "$sc" = "$3" ] || bad "S: $sc mmap/mremap calls, wanted one per high-water mark ($3)"
  [ "$4" -ge 65536 ] || bad "S: VmRSS at the high-water point $4 kB, below the 64 MiB served"
  [ "$5" -le $(($4 + 1024)) ] || bad "S: VmRSS $5 kB at the end, high-water $4 kB (+1024 allowed)"
  say "PASS S server: 2000 requests, $2 enlarge calls = $sc growth syscalls = $3 marks; VmRSS $4 kB at high-water, $5 kB at end"
  set +e; printf L | timeout 300 $B/srv > $B/leak.out; x=$?; set -e
  set -- $(cat $B/leak.out)
  [ $x = 0 ] && [ "$5" -gt $(($4 + 1024)) ] || bad "S control: the leak mode gave exit $x, VmRSS $4 -> $5 kB"
  say "PASS S control: enlarging per request raises VmRSS $4 -> $5 kB (the check trips)"
fi

# M. mutants
if on M; then
  fails=0
  while IFS='	' read -r name case marks; do
    [ -n "$name" ] || continue
    cp seed/omc/omc.om $B/m.om; why=
    for m in $(echo "$marks" | tr , ' '); do
      cnt=$(awk -v t="note POOLMUT $m" -v p="note POOLMUT-ALT $m " '$0 == t { c++ } index($0, p) == 1 { a++ } END { print c + 0, a + 0 }' $B/m.om)
      [ "$cnt" = "1 1" ] || { why="marker missing"; [ "$cnt" = "0 0" ] || why="marker $m found $cnt times (target, alt)"; break; }
      awk -v t="note POOLMUT $m" -v p="note POOLMUT-ALT $m " '
        NR == FNR { if (index($0, p) == 1) alt = substr($0, length(p) + 1); next }
        skip { skip = 0; if (alt != "note removed") print alt; next }
        { print } $0 == t { skip = 1 }' $B/m.om $B/m.om > $B/m2.om
      files_differ "$B/m.om" "$B/m2.om" || { why="marker $m did not cleanly alter m.om (cmp rc=1 + zero diagnostics required)"; break; }
      mv $B/m2.om $B/m.om
    done
    if [ -n "$why" ]; then say "MUTANT $name NOT_BUILT: $why"; fails=$((fails + 1)); continue; fi
    if ! "$S" < $B/m.om > $B/mutomc 2> $B/w.err; then
      say "MUTANT $name NOT_BUILT: omc refuses the mutated omc.om ($(head -1 $B/w.err))"; fails=$((fails + 1)); continue
    fi
    chmod +x $B/mutomc
    if ! TO=120 ck $B/mutomc g4base; then
      say "MUTANT $name NOT_BUILT: the mutant compiles g4base wrong ($(cat $B/why))"; fails=$((fails + 1)); continue
    fi
    if TO=120 ck $B/mutomc $case; then
      say "FAIL mutant $name ($marks): $case passed"; fails=$((fails + 1))
    else
      say "PASS mutant $name ($marks): caught by $case: $(cat $B/why | cut -c1-160)"
    fi
  done < $T/mutants.tsv
  [ $fails = 0 ] || bad "$fails mutants not built or not caught"
fi

# X. x86linux under qemu-x86_64 (EMULATED)
xnr=
if on X; then
  if command -v qemu-x86_64 > /dev/null; then
    X=$B/x86
    mkdir -p $X
    cat si/directives/target-x86linux.om seed/omc/omc.om > $X/c.om
    "$S" < $X/c.om > $X/omc 2> $X/w.err || bad "X: OMC refuses target x86linux + omc.om ($(head -1 $X/w.err))"
    chmod +x $X/omc
    qemu-x86_64 $X/omc < $X/c.om > $X/omc2 2> $X/w.err || bad "X: the x86 compiler refuses its own source ($(head -1 $X/w.err))"
    cmp -s $X/omc $X/omc2 || bad "X: the x86 compiler does not rebuild itself byte for byte"
    "$S" < seed/omc/omc.om > $X/a64 2> /dev/null || bad "X: OMC refuses omc.om"
    qemu-x86_64 $X/omc < seed/omc/omc.om > $X/a64x 2> $X/w.err || bad "X: the x86 compiler refuses omc.om ($(head -1 $X/w.err))"
    cmp -s $X/a64 $X/a64x || bad "X: the x86 compiler's AArch64 compiler differs from OMC's"
    say "PASS X fixpoint: x86 omc $(sha256sum $X/omc | cut -c1-16) rebuilds itself and OMC's AArch64 compiler byte for byte (qemu-x86_64, EMULATED)"
    ckx() { # ckx COMPILER NAME: $T/NAME.om after `target x86linux`, compiled and run under qemu-x86_64
      inp=/dev/null; want=$T/$2.want; pre=
      case $2 in g3|g3i) inp=$B/letters ;; gr) inp=$B/seqin; want=$B/gr.want ;; g8a) pre="prlimit --as=1073741824" ;; esac
      { echo 'target x86linux'; cat $T/$2.om; } > $X/p.om
      qemu-x86_64 "$1" < $X/p.om > $X/p.bin 2> $X/p.err || { echo "$2: compile failed ($(head -1 $X/p.err))" > $B/why; return 1; }
      chmod +x $X/p.bin
      set +e; $pre timeout ${TO:-300} qemu-x86_64 $X/p.bin < $inp > $X/p.out 2> /dev/null; x=$?; set -e
      echo "status $x" >> $X/p.out
      cmp -s $X/p.out $want || { echo "$2: $(firstdiff $X/p.out $want)" > $B/why; return 1; }
    }
    n=0
    for f in $T/g*.om; do
      c=$(basename $f .om)
      [ -f $T/$c.want ] || [ "$c" = gr ] || continue
      [ "$c" = g9 ] && continue
      ckx $X/omc $c || bad "X $(cat $B/why)"
      n=$((n + 1))
    done
    say "PASS X cases: $n pool cases give their .want on x86linux (g8a under prlimit --as=1073741824: qemu needs room for its own guest map)"
    for mut in x86cmp:g2a x86base:g1 x86belowlen:g1 x86ovf:g8b x86slotfail:g8a; do
      m=${mut%%:*}; c=${mut#*:}
      awk -v t="note POOLMUT $m" -v p="note POOLMUT-ALT $m " '
        NR == FNR { if (index($0, p) == 1) alt = substr($0, length(p) + 1); next }
        skip { skip = 0; if (alt != "note removed") print alt; next }
        { print } $0 == t { skip = 1 }' seed/omc/omc.om seed/omc/omc.om > $X/m.om
      files_differ seed/omc/omc.om "$X/m.om" || bad "X mutant $m: marker did not cleanly alter omc.om (cmp rc=1 + zero diagnostics required)"
      cat si/directives/target-x86linux.om $X/m.om | "$S" > $X/momc 2> $X/w.err || bad "X mutant $m: not built ($(head -1 $X/w.err))"
      chmod +x $X/momc
      TO=120 ckx $X/momc g4base || bad "X mutant $m: compiles g4base wrong ($(cat $B/why))"
      if TO=120 ckx $X/momc $c; then bad "X mutant $m: $c passed"; fi
      say "PASS X mutant $m: caught by $c: $(cut -c1-160 $B/why)"
    done
  else
    xnr=" (X NOT_RUN: no qemu-x86_64)"
    say "NOT_RUN X: no qemu-x86_64"
  fi
fi

say "PASS gate-pools${POOLS_ONLY:+ (sections 0 $POOLS_ONLY only)}$xnr"
say "RC=0"
