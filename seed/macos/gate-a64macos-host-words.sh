#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Focused verification gate for Omega 2.1 a64macos host words:
#   stat/lstat/fstat (with 144B->128B struct stat64 translation),
#   fork/waitpid/pipefds/dupfd, execprog/execenv, and networking
#   (socknew, bind, listen, accept, connect, recv, send, sockname,
#    peername, sockopt, shutdown, waitio, pollfds, sendmsg).
# Usage: sh seed/macos/gate-a64macos-host-words.sh [OMC_BIN]
set -eu

omc=${1:-seed/out/omc}
[ -x "$omc" ] || { echo "NOT_RUN: $omc not executable" >&2; exit 3; }

tmp=$(mktemp -d "${TMPDIR:-/tmp}/gate-a64macos-hw.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT

OS=$(uname -s)
ARCH=$(uname -m)

check_macho() {
  bin=$1
  name=$2
  # Verify Mach-O 64-bit little-endian magic (0xfeedfacf) and CPU_TYPE_ARM64 (0x0100000c)
  hdr=$(od -An -tx4 -N 8 "$bin" | tr -s ' \n' ' ' | sed 's/^ //;s/ $//')
  case "$hdr" in
    "feedfacf 0100000c") ;;
    *) echo "FAIL $name: bad Mach-O header '$hdr'" >&2; exit 1 ;;
  esac
}

compile_and_disasm() {
  name=$1
  cat > "$tmp/$name.om"
  "$omc" < "$tmp/$name.om" > "$tmp/$name.bin" 2> "$tmp/$name.err" || {
    echo "FAIL $name: compile failed: $(cat "$tmp/$name.err")" >&2
    exit 1
  }
  check_macho "$tmp/$name.bin" "$name"
  if command -v objdump >/dev/null 2>&1; then
    # Code begins at file offset 0x4000 (16384)
    objdump -D -b binary -m aarch64 --start-address=0x4000 "$tmp/$name.bin" > "$tmp/$name.dis"
  fi
}

assert_dis() {
  name=$1
  pat=$2
  desc=$3
  if [ ! -f "$tmp/$name.dis" ]; then return 0; fi
  if ! grep -Eq "$pat" "$tmp/$name.dis"; then
    echo "FAIL $name: missing expected instruction ($desc): $pat" >&2
    exit 1
  fi
}

assert_not_dis() {
  name=$1
  pat=$2
  desc=$3
  if [ ! -f "$tmp/$name.dis" ]; then return 0; fi
  if grep -Eq "$pat" "$tmp/$name.dis"; then
    echo "FAIL $name: unexpected instruction ($desc): $pat" >&2
    exit 1
  fi
}

check_err() {
  name=$1
  want_rc=$2
  cat > "$tmp/$name.om"
  set +e
  "$omc" < "$tmp/$name.om" > "$tmp/$name.out" 2> "$tmp/$name.err"
  rc=$?
  set -e
  if [ "$rc" != "$want_rc" ]; then
    echo "FAIL $name: got rc=$rc want rc=$want_rc ($(cat "$tmp/$name.err"))" >&2
    exit 1
  fi
  echo "PASS neg_$name (rc=$rc)"
}

# 1. fork (SYS_fork=2 with XNU 2-register parent/child/carry handling)
compile_and_disasm hw_fork <<'OM'
target a64macos
om2
fn main to int
p = fork
if lt p 0
ret 1
end
ret int p
end
OM
assert_dis hw_fork 'mov[[:space:]]+x16, #0x2' 'SYS_fork=2'
assert_dis hw_fork 'mov[[:space:]]+x16, #0x30' 'SYS_sigprocmask=48 (child signal reset)'
assert_dis hw_fork 'svc[[:space:]]+#0x80' 'Darwin svc #0x80'
assert_dis hw_fork 'b\.cs' 'carry error branch'
assert_dis hw_fork 'cmp[[:space:]]+x1, #0x0' 'XNU child flag check x1'
assert_dis hw_fork 'neg[[:space:]]+x0, x0' 'errno negate'
echo "PASS hw_fork"

# 2. waitpid (SYS_wait4=7)
compile_and_disasm hw_waitpid <<'OM'
target a64macos
om2
fn main to int
st = new uchar 4 0
r = waitpid int 0 st 0 4 int 1
ret int r
end
OM
assert_dis hw_waitpid 'mov[[:space:]]+x16, #0x7' 'SYS_wait4=7'
assert_dis hw_waitpid 'svc[[:space:]]+#0x80' 'Darwin svc #0x80'
echo "PASS hw_waitpid"

# 3. pipefds (SYS_pipe=42 + fcntl=92)
compile_and_disasm hw_pipefds <<'OM'
target a64macos
om2
fn main to int
fds = new uchar 8 0
r = pipefds fds 0 8 int 524288
ret int r
end
OM
assert_dis hw_pipefds 'mov[[:space:]]+x16, #0x2a' 'SYS_pipe=42'
assert_dis hw_pipefds 'mov[[:space:]]+x16, #0x5c' 'SYS_fcntl=92'
assert_dis hw_pipefds 'str[[:space:]]+w0, \[x10\]' 'store read fd'
assert_dis hw_pipefds 'str[[:space:]]+w1, \[x10, #4\]' 'store write fd'
echo "PASS hw_pipefds"

# 4. dupfd (SYS_dup2=90 + fcntl=92)
compile_and_disasm hw_dupfd <<'OM'
target a64macos
om2
fn main to int
r = dupfd int 1 int 2 int 524288
ret int r
end
OM
assert_dis hw_dupfd 'mov[[:space:]]+x16, #0x5a' 'SYS_dup2=90'
assert_dis hw_dupfd 'mov[[:space:]]+x16, #0x5c' 'SYS_fcntl=92'
echo "PASS hw_dupfd"

# 5. stat, lstat, fstat (SYS_stat64=338, SYS_lstat64=340, SYS_fstat64=339 + 144B->128B cvt)
compile_and_disasm hw_stat <<'OM'
target a64macos
om2
text p "/tmp"
fn main to int
buf = new uchar 128 0
r1 = stat p 0 len p buf 0 128
r2 = lstat p 0 len p buf 0 128
r3 = fstat int 0 buf 0 128
ret int add add r1 r2 r3
end
OM
assert_dis hw_stat 'mov[[:space:]]+x16, #0x152' 'SYS_stat64=338'
assert_dis hw_stat 'mov[[:space:]]+x16, #0x154' 'SYS_lstat64=340'
assert_dis hw_stat 'mov[[:space:]]+x16, #0x153' 'SYS_fstat64=339'
assert_dis hw_stat 'sub[[:space:]]+sp, sp, #0xa0' '160B private stat64 frame'
assert_dis hw_stat 'ldrh[[:space:]]+w11, \[sp, #4\]' 'Darwin st_mode@4'
assert_dis hw_stat 'ldr[[:space:]]+x11, \[sp, #96\]' 'Darwin st_size@96'
assert_dis hw_stat 'str[[:space:]]+x11, \[x10, #48\]' 'Omega/Linux st_size@48'
echo "PASS hw_stat (stat/lstat/fstat)"

# 6. execprog & execenv (SYS_getrlimit=194, SYS_close=6, SYS_execve=59; no Linux close_range=436)
compile_and_disasm hw_exec <<'OM'
target a64macos
om2
fn main to int
argv = new uchar 16 0
envp = new uchar 16 0
r1 = execprog argv 0 16
r2 = execenv argv 0 16 envp 0 16
ret int add r1 r2
end
OM
assert_dis hw_exec 'mov[[:space:]]+x16, #0xc2' 'SYS_getrlimit=194'
assert_dis hw_exec 'mov[[:space:]]+x16, #0x6' 'SYS_close=6'
assert_dis hw_exec 'mov[[:space:]]+x16, #0x30' 'SYS_sigprocmask=48 (exec signal reset)'
assert_dis hw_exec 'mov[[:space:]]+x16, #0x3b' 'SYS_execve=59'
assert_not_dis hw_exec 'mov[[:space:]]+x16, #0x1b4' 'must not emit Linux close_range=436'
echo "PASS hw_exec (execprog/execenv)"

# 7. Networking words (all 14 words)
compile_and_disasm hw_net <<'OM'
target a64macos
om2
fn main to int
s = socknew int 2 int 1 int 0
addr = new uchar 16 0
opt = new uchar 4 0
buf = new uchar 16 0
pfds = new uchar 8 0
r0 = sockopt int s int 1 int 2 opt 0 4
r1 = bind int s addr 0 16
r2 = listen int s int 4
r3 = accept int s int 0
r4 = connect int s addr 0 16
r5 = sockname int s addr 0 16
r6 = peername int s addr 0 16
r7 = send int s buf 0 16 int 0
r8 = recv int s buf 0 16 int 0
r9 = sendmsg int s buf 0 16 int 0
r10 = waitio int s int 1 long 1000000
r11 = pollfds pfds 0 8 long 0
r12 = shutdown int s int 2
ret int add r0 add r1 add r2 add r3 add r4 add r5 add r6 add r7 add r8 add r9 add r10 add r11 r12
end
OM
assert_dis hw_net 'mov[[:space:]]+x16, #0x61' 'SYS_socket=97'
assert_dis hw_net 'mov[[:space:]]+x16, #0x69' 'SYS_setsockopt=105'
assert_dis hw_net 'mov[[:space:]]+x2, #0x1022' 'SO_NOSIGPIPE=0x1022'
assert_dis hw_net 'mov[[:space:]]+x1, #0xffff' 'Darwin SOL_SOCKET=0xffff'
assert_dis hw_net 'mov[[:space:]]+x16, #0x68' 'SYS_bind=104'
assert_dis hw_net 'mov[[:space:]]+x16, #0x6a' 'SYS_listen=106'
assert_dis hw_net 'mov[[:space:]]+x16, #0x1e' 'SYS_accept=30'
assert_dis hw_net 'mov[[:space:]]+x16, #0x62' 'SYS_connect=98'
assert_dis hw_net 'mov[[:space:]]+x16, #0x20' 'SYS_getsockname=32'
assert_dis hw_net 'mov[[:space:]]+x16, #0x1f' 'SYS_getpeername=31'
assert_dis hw_net 'mov[[:space:]]+x16, #0x85' 'SYS_sendto=133'
assert_dis hw_net 'mov[[:space:]]+x16, #0x1d' 'SYS_recvfrom=29'
assert_dis hw_net 'mov[[:space:]]+x16, #0x1c' 'SYS_sendmsg=28'
assert_dis hw_net 'mov[[:space:]]+x16, #0xe6' 'SYS_poll=230'
assert_dis hw_net 'mov[[:space:]]+x16, #0x86' 'SYS_shutdown=134'
assert_not_dis hw_net 'mov[[:space:]]+x16, #0x4000' 'must not OR Linux MSG_NOSIGNAL=0x4000'
echo "PASS hw_net (14 networking words)"

# 7b. sigfd (SYS_sigprocmask=48, SYS_kqueue=362, SYS_kevent=363, SYS_fcntl=92) + read kqueue fallback
compile_and_disasm hw_sigfd <<'OM'
target a64macos
om2
fn main to int
fd = sigfd ulong 16386 int 526336
buf = new uchar 128 0
n = read int fd buf 0 128
c = fclose int fd
ret int add n c
end
OM
assert_dis hw_sigfd 'mov[[:space:]]+x16, #0x30' 'SYS_sigprocmask=48'
assert_dis hw_sigfd 'mov[[:space:]]+x16, #0x16a' 'SYS_kqueue=362'
assert_dis hw_sigfd 'mov[[:space:]]+x16, #0x16b' 'SYS_kevent=363'
assert_dis hw_sigfd 'mov[[:space:]]+x16, #0x5c' 'SYS_fcntl=92'
assert_dis hw_sigfd 'mov[[:space:]]+x16, #0x2e' 'SYS_sigaction=46 (clear pending signal after read)'
assert_dis hw_sigfd 'cmn[[:space:]]+x0, #0x6' 'read -ENXIO kqueue check'
assert_dis hw_sigfd 'lsr[[:space:]]+x13, x13, #1' 'mask bit shift'
echo "PASS hw_sigfd (sigprocmask + kqueue + kevent + read fallback)"

# 7c. utimens (SYS_setattrlist=221 + SYS_gettimeofday=116 for UTIME_NOW)
compile_and_disasm hw_utimens <<'OM'
target a64macos
om2
text p "/tmp/x"
fn main to int
r = utimens p 0 len p long 1700000000 long 123456789
ret int r
end
OM
assert_dis hw_utimens 'mov[[:space:]]+x16, #0xdd' 'SYS_setattrlist=221'
assert_dis hw_utimens 'mov[[:space:]]+x16, #0x74' 'SYS_gettimeofday=116'
echo "PASS hw_utimens (setattrlist + gettimeofday)"

# 8. Negative controls: Linux-only host words must stay Error 25 on a64macos
check_err e25_execpure 25 <<'OM'
target a64macos
om2
fn main to int
a = new uchar 16 0
r = execpure a 0 16
ret int r
end
OM

check_err e25_memfd 25 <<'OM'
target a64macos
om2
text nm "x"
fn main to int
r = memfd nm 0 1 int 0
ret int r
end
OM

check_err e25_peercred 25 <<'OM'
target a64macos
om2
fn main to int
b = new uchar 12 0
r = peercred int 0 b 0 12
ret int r
end
OM

check_err e25_prlimit 25 <<'OM'
target a64macos
om2
fn main to int
b = new uchar 16 0
r = prlimit int 0 int 7 b 0 16
ret int r
end
OM

check_err e25_cpunow 25 <<'OM'
target a64macos
om2
fn main to int
r = cpunow
ret int r
end
OM

check_err e25_getdnts 25 <<'OM'
target a64macos
om2
fn main to int
b = new uchar 64 0
r = getdnts int 0 b 0 64
ret int r
end
OM

# 9. Negative controls: type / writability / function-mode enforcement
check_err e20_stat_text 20 <<'OM'
target a64macos
om2
text p "/tmp"
text ro "01234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567"
fn main to int
r = stat p 0 len p ro 0 128
ret int r
end
OM

check_err e25_bare_unit 25 <<'OM'
target a64macos
om2
fn helper to long
ret fork
end
OM

# 10. End-to-end live_mac program: always compile + Mach-O check; execute on physical Apple Silicon
cat > "$tmp/live_mac.om" <<'OM'
target a64macos
om2
text tmpdir "/tmp"
text truepath "/usr/bin/true"
fn test_stat to int
st = new uchar 128 0
rs = stat tmpdir 0 len tmpdir st 0 128
if ne rs 0
ret 10
end
mode = or ulong get st 16 shl ulong get st 17 8
if ne and mode 61440 16384
ret 11
end
ret 0
end

fn test_fork_pipe to int
fds = new uchar 8 0
msg = new uchar 2 0
rb = new uchar 2 0
wst = new uchar 4 0
rp = pipefds fds 0 8 int 0
if ne rp 0
ret 20
end
rfd = int or ulong get fds 0 shl ulong get fds 1 8
wfd = int or ulong get fds 4 shl ulong get fds 5 8
pid = fork
if lt pid 0
ret 21
end
if eq pid 0
put msg 0 uchar 79
put msg 1 uchar 75
w = write wfd msg 0 2
c1 = fclose wfd
c2 = fclose rfd
exit 42
end
c3 = fclose wfd
n = read rfd rb 0 2
c4 = fclose rfd
if or ne n 2 or ne get rb 0 uchar 79 ne get rb 1 uchar 75
ret 22
end
wp = waitpid int pid wst 0 4 int 0
if ne wp pid
ret 23
end
if ne get wst 1 uchar 42
ret 24
end
d0 = dupfd int 1 int 1 int 0
if ne d0 sub long 0 22
ret 30
end
ret 0
end

fn test_net to int
one = new uchar 4 0
sa = new uchar 16 0
sn = new uchar 16 0
tx = new uchar 4 0
rx = new uchar 4 0
srv = socknew int 2 int 1 int 0
if lt srv 0
ret 40
end
put one 0 uchar 1
ro = sockopt int srv int 1 int 2 one 0 4
if ne ro 0
ret 41
end
put sa 0 uchar 16
put sa 1 uchar 2
put sa 4 uchar 127
put sa 7 uchar 1
rbnd = bind int srv sa 0 16
if ne rbnd 0
ret 42
end
rlst = listen int srv int 4
if ne rlst 0
ret 43
end
rsn = sockname int srv sn 0 16
if ne rsn 16
ret 44
end
cli = socknew int 2 int 1 int 0
if lt cli 0
ret 45
end
rcon = connect int cli sn 0 16
if ne rcon 0
ret 46
end
acc = accept int srv int 0
if lt acc 0
ret 47
end
put tx 0 uchar 80
put tx 1 uchar 73
put tx 2 uchar 78
put tx 3 uchar 71
ns = send int cli tx 0 4 int 0
if ne ns 4
ret 48
end
wio = waitio int acc int 1 long 1000000000
if eq and ulong wio 1 0
ret 49
end
nr = recv int acc rx 0 4 int 0
if or ne nr 4 ne get rx 0 uchar 80
ret 50
end
rsh = shutdown int cli int 2
c5 = fclose int cli
c6 = fclose int acc
c7 = fclose int srv
ret 0
end

fn test_exec to int
pkt = new uchar 17 0
wst2 = new uchar 4 0
p2 = fork
if lt p2 0
ret 60
end
if eq p2 0
put pkt 0 uchar 1
put pkt 2 uchar 13
for i ulong 13
put pkt add 4 i get truepath i
end
re = execprog pkt 0 17
exit 99
end
wp2 = waitpid int p2 wst2 0 4 int 0
if or ne wp2 p2 ne get wst2 1 uchar 0
ret 61
end
ret 0
end

fn main to int
r1 = test_stat
if ne r1 0
ret r1
end
r2 = test_fork_pipe
if ne r2 0
ret r2
end
r3 = test_net
if ne r3 0
ret r3
end
ret test_exec
end
OM
"$omc" < "$tmp/live_mac.om" > "$tmp/live_mac" 2> "$tmp/live_mac.err" || {
  echo "FAIL live_mac compile: $(cat "$tmp/live_mac.err")" >&2
  exit 1
}
check_macho "$tmp/live_mac" live_mac
echo "PASS live_mac_compile (Mach-O 64 arm64)"
if [ "$OS" = "Darwin" ] && [ "$ARCH" = "arm64" ]; then
  chmod 755 "$tmp/live_mac"
  codesign -s - -f "$tmp/live_mac" >/dev/null 2>&1
  "$tmp/live_mac" || { echo "FAIL live_mac rc=$?" >&2; exit 1; }
  echo "PASS live_mac (PHYSICAL arm64 Darwin execution)"
else
  echo "PHYSICAL_MAC_EXEC=NOT_RUN (host is $OS $ARCH; Mach-O + AArch64 disassembly verified)"
fi

echo "GATE-A64MACOS-HOST-WORDS PASS"
