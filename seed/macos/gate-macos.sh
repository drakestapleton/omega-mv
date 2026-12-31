#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Host gate for native AArch64 macOS target (target a64macos) in seed/omc/omc.om.
# Usage: sh seed/macos/gate-macos.sh [OMC_MACOS_BIN]
set -eu
omc=${1:-seed/out/omc-macos}
[ -x "$omc" ] || { echo "NOT_RUN: $omc not executable" >&2; exit 3; }

tmp=$(mktemp -d "${TMPDIR:-/tmp}/gate-macos.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT

run_case() {
    name=$1
    exp_rc=$2
    exp_out=$3
    cat > "$tmp/$name.om"
    "$omc" < "$tmp/$name.om" > "$tmp/$name"
    chmod 755 "$tmp/$name"
    codesign -s - -f "$tmp/$name" >/dev/null 2>&1
    set +e
    out=$("$tmp/$name")
    rc=$?
    set -e
    if [ "$rc" != "$exp_rc" ] || [ "$out" != "$exp_out" ]; then
        echo "FAIL $name: got rc=$rc out='$out', expected rc=$exp_rc out='$exp_out'" >&2
        exit 1
    fi
    echo "PASS $name"
}

run_case exit42 42 "" <<'OM'
target a64macos
fn main to int
x = int 20
y = int 22
ret add x y
end
OM

run_case stdout 0 "ok-mac" <<'OM'
target a64macos
text m "ok-mac\n"
fn main to int
w = write 1 m 0 len m
ret 0
end
OM

run_case loop_sum 45 "" <<'OM'
target a64macos
fn main to int
s = int 0
for i ulong 10
s = add s int i
end
ret s
end
OM

run_case om2_view 5 "" <<'OM'
target a64macos
om2
text m "abcde"
fn f s view uchar * to int
ret int len s
end
fn main to int
ret f m
end
OM

# sigfd on macOS: invalid flags refused, nonblocking EAGAIN (-35), short buffer (-22),
# waitio/pollfds for SIGUSR1 (30) & SIGTERM (15), forked child killable, 1000 rapid signals.
run_case sigfd_macos 0 "" <<'OM'
target a64macos
note sigfd: invalid flags refused without blocking, read/waitio/pollfds deliver SIGUSR1 & SIGTERM,
note short-buffer & nonblocking EAGAIN checks, forked child stays killable by SIGTERM, and 1000 rapid signals.
fn u32le a view uchar 128 off ulong to ulong
b0 = ulong get a off
b1 = shl ulong get a add off 1 8
b2 = shl ulong get a add off 2 16
b3 = shl ulong get a add off 3 24
ret or or b0 b1 or b2 b3
end

fn test_basic sfd int to int
buf = new uchar 128 0
r = read sfd buf 0 128
if ne r sub long 0 35
ret 4
end
r = read sfd buf 0 64
if ne r sub long 0 22
ret 5
end
me = int getpid
if ne killpid me int 30 0
ret 6
end
if eq and ulong waitio sfd int 1 long 1000000000 1 0
ret 7
end
if ne read sfd buf 0 128 128
ret 8
end
if ne u32le buf 0 30
ret 9
end
if ne killpid me int 15 0
ret 11
end
pfd = new uchar 8 0
put pfd 0 uchar and ulong sfd 255
put pfd 1 uchar and shr ulong sfd 8 255
put pfd 2 uchar and shr ulong sfd 16 255
put pfd 3 uchar and shr ulong sfd 24 255
put pfd 4 1
if ne pollfds pfd 0 8 long 1000000000 1
ret 12
end
if eq and ulong get pfd 6 1 0
ret 13
end
if ne read sfd buf 0 128 128
ret 14
end
if ne u32le buf 0 15
ret 15
end
ret 0
end

fn test_child to int
cpid = int fork
if lt cpid 0
ret 16
end
if eq cpid 0
i = ulong 0
while lt i 500 bound 600
z = sleepns long 10000000
i = add i 1
end
exit 99
end
z0 = sleepns long 20000000
if ne killpid cpid int 15 0
ret 17
end
wst = new uchar 4 0
if ne waitpid cpid wst 0 4 int 0 long cpid
ret 18
end
if ne and ulong get wst 0 127 15
ret 19
end
if ne get wst 1 0
ret 20
end
ret 0
end

fn test_rapid sfd int to int
me = int getpid
spid = int fork
if lt spid 0
ret 21
end
if eq spid 0
j = ulong 0
while lt j 1000 bound 1100
ks = killpid me int 30
j = add j 1
end
ks = killpid me int 15
exit 0
end
buf = new uchar 128 0
got_usr = ulong 0
got_term = ulong 0
done = ulong 0
while eq done 0 bound 50000
n = read sfd buf 0 128
if eq n 128
sig = u32le buf 0
if eq sig 30
got_usr = add got_usr 1
else
if eq sig 15
got_term = add got_term 1
done = ulong 1
else
ret 22
end
end
else
if eq n sub long 0 35
if le waitio sfd int 1 long 1000000000 0
ret 23
end
else
ret 24
end
end
end
wst = new uchar 4 0
if ne waitpid spid wst 0 4 int 0 long spid
ret 25
end
if ne get wst 1 0
ret 26
end
if or eq got_usr 0 ne got_term 1
ret 27
end
ret 0
end

fn main to int
if ne sigfd ulong 2 int 1 sub long 0 22
ret 1
end
if ne sigfd ulong 2 sub int 0 1 sub long 0 22
ret 2
end
sfd = int sigfd ulong 536887296 int 526336
if lt sfd 0
ret 3
end
rc = test_basic sfd
if ne rc 0
ret rc
end
rc = test_child
if ne rc 0
ret rc
end
rc = test_rapid sfd
if ne rc 0
ret rc
end
if ne fclose sfd 0
ret 28
end
ret 0
end
OM

# ctrlc on macOS: external SIGINT returns 42, external SIGTERM returns 55.
cat > "$tmp/ctrlc.om" <<'OM'
target a64macos
om2
text rd "ready\n"
fn main to int
fd = int sigfd ulong 16386 int 0
if lt fd 0
ret 9
end
b = new uchar 128 0
w = write int 1 rd 0 6
if ne w 6
ret 7
end
n = read fd b 0 128
if ne n 128
ret 8
end
ret add 40 int get b 0
end
OM
"$omc" < "$tmp/ctrlc.om" > "$tmp/ctrlc"
chmod 755 "$tmp/ctrlc"
codesign -s - -f "$tmp/ctrlc" >/dev/null 2>&1
for pair in "INT:42" "TERM:55"; do
    sig=${pair%%:*}
    exp=${pair#*:}
    mkfifo "$tmp/ctrlc.$sig.fifo"
    "$tmp/ctrlc" > "$tmp/ctrlc.$sig.fifo" &
    cpid=$!
    IFS= read -r ready_line < "$tmp/ctrlc.$sig.fifo"
    if [ "$ready_line" != "ready" ]; then
        kill -KILL "$cpid" 2>/dev/null || true
        wait "$cpid" 2>/dev/null || true
        echo "FAIL ctrlc_$sig: got '$ready_line', expected 'ready'" >&2
        exit 1
    fi
    kill -"$sig" "$cpid"
    set +e
    wait "$cpid"
    crc=$?
    set -e
    rm -f "$tmp/ctrlc.$sig.fifo"
    if [ "$crc" != "$exp" ]; then
        echo "FAIL ctrlc_$sig: got rc=$crc, expected rc=$exp" >&2
        exit 1
    fi
    echo "PASS ctrlc_$sig (rc=$crc)"
done

# execprog in place after reading a signal must not be killed by the already-read signal.
run_case sigfd_exec_after_read 0 "" <<'OM'
target a64macos
om2
text prog "/usr/bin/true"
fn main to int
sfd = int sigfd ulong 16384 int 0
if lt sfd 0
ret 1
end
me = int getpid
if ne killpid me int 15 0
ret 2
end
buf = new uchar 128 0
if ne read sfd buf 0 128 128
ret 3
end
pkt = new uchar 17 0
put pkt 0 1
put pkt 1 0
put pkt 2 13
put pkt 3 0
for i ulong 13
put pkt add 4 i get prog i
end
r = execprog pkt 0 17
ret 4
end
OM

# Negative control: an unread pending signal still terminates execprog in place (128+15=143).
run_case sigfd_exec_unread 143 "" <<'OM'
target a64macos
om2
text prog "/usr/bin/true"
fn main to int
sfd = int sigfd ulong 16384 int 0
if lt sfd 0
ret 1
end
me = int getpid
if ne killpid me int 15 0
ret 2
end
pkt = new uchar 17 0
put pkt 0 1
put pkt 1 0
put pkt 2 13
put pkt 3 0
for i ulong 13
put pkt add 4 i get prog i
end
r = execprog pkt 0 17
ret 4
end
OM

# Negative control: untyped addition must be refused with error 11
set +e
printf 'target a64macos\nfn main to int\nret add 1 2\nend\n' | "$omc" > "$tmp/bad" 2> "$tmp/bad.err"
bad_rc=$?
set -e
if [ "$bad_rc" = 0 ]; then
    echo "FAIL neg_bad_type: unexpectedly compiled" >&2
    exit 1
fi
echo "PASS neg_bad_type (rc=$bad_rc)"

# Self-rebuild fixpoint: omc-macos builds gen1, gen1 builds gen2, gen1 == gen2
{ printf 'target a64macos\n'; cat seed/omc/omc.om; } > "$tmp/omc-mac.om"
"$omc" < "$tmp/omc-mac.om" > "$tmp/omc1.unsigned"
cp "$tmp/omc1.unsigned" "$tmp/omc1"
chmod 755 "$tmp/omc1"
codesign -s - -f "$tmp/omc1" >/dev/null 2>&1
"$tmp/omc1" < "$tmp/omc-mac.om" > "$tmp/omc2"
cmp -s "$tmp/omc1.unsigned" "$tmp/omc2" || { echo "FAIL fixpoint: gen1 != gen2" >&2; exit 1; }
h=$(shasum -a 256 "$tmp/omc1.unsigned" | awk '{print $1}')
echo "PASS fixpoint sha256=$h"
echo "GATE-MACOS PASS"
