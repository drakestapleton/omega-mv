#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# tests/x86linux/paths.sh [OMC]: stat, lstat and readlnk under target x86linux write into their output slice
# and leave the path alone. Before the fix the result was written over the path: a crash for a text path,
# silent damage for a writable one. Runs seed/host/tests' own programs and one that checks the path's bytes.
set -u
root=$(cd "$(dirname "$0")/../.." && pwd)
[ "$(uname -s)-$(uname -m)" = Linux-x86_64 ] || { echo "NOT_RUN paths: needs Linux x86-64"; exit 77; }
omc=${1:-$root/seed/out/omc-x86_64}
case $omc in /*) ;; *) omc=$PWD/$omc ;; esac
w=$(mktemp -d "${TMPDIR:-/tmp}/x86paths.XXXXXX"); trap 'rm -rf "$w"' EXIT
cat > "$w/same.om" << 'EOF'
global p uchar 4096
global out uchar 4096
text name "same.tmp"
fn check to int
for i ulong len name
if ne get p i get name i
ret 1
end
end
for i ulong sub len p len name
if ne get p add len name i 7
ret 2
end
end
ret 0
end
fn main to int
for i ulong len p
put p i 7
end
for i ulong len name
put p i get name i
end
fd = fopen p 0 len name 577 420
w = write int fd name 0 5
c = fclose int fd
r = stat p 0 len name out 100 128
if or ne r 0 ne get out 148 5
ret 10
end
if ne check 0
ret 11
end
r = lstat p 0 len name out 300 128
if or ne r 0 ne get out 348 5
ret 12
end
if ne check 0
ret 13
end
r = readlnk p 0 len name out 0 64
if ne r neg long 22
ret 14
end
if ne check 0
ret 15
end
r = unlink p 0 len name
ret 0
end
EOF
rc=0
for t in stat lstat links chmod truncate; do cp "$root/seed/host/tests/$t.om" "$w/$t.om"; done
for t in same stat lstat links chmod truncate; do
  { echo "target x86linux"; cat "$w/$t.om"; } | "$omc" > "$w/$t" && chmod +x "$w/$t" || { echo "FAIL $t: omc refused it"; rc=1; continue; }
  (mkdir "$w/d-$t" && cd "$w/d-$t" && "$w/$t") > /dev/null 2>&1; r=$?
  [ $r = 0 ] && echo "PASS $t" || { echo "FAIL $t: status $r"; rc=1; }
done
exit $rc
