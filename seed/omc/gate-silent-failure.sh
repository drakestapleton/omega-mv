#!/bin/sh
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# seed/omc/gate-silent-failure.sh [OMC]: the compiler warns, on every compile, when a program drops the failure of a word
# that can lose data (write, fsync, send, renames, ...), and when a retry or write-all loop gives up without a trace.
# A warning goes to stderr only: the exit code stays 0 and the program's bytes do not change. A `while` without `bound`
# is not a finding: it stops at the default limit with trap 4, which is loud.
# Each case is "WANT|name", WANT the lines expected to be warned about (none: -). A core with the check switched off must fail it.
set -u
cd "$(dirname "$0")/../.."
case $(uname -m) in x86_64) d=seed/out/omc-x86_64 ;; *) d=seed/out/omc ;; esac
omc=${1:-$d}
case $omc in /*) ;; *) omc=$PWD/$omc ;; esac
w=$(mktemp -d "${TMPDIR:-/tmp}/silent.XXXXXX"); trap 'rm -rf "$w"' EXIT
awk -v d="$w" '/^== /{split($2,a,"|"); f=d "/" a[2] ".om"; print a[1] > (d "/" a[2] ".want"); next} f{print > f}' <<'O'
== 5|dropped
om2
global g uchar 64
fn save fd int to void
  note the answer is kept and never read
  k = write fd g 0 64
end
fn main to int
  save int 3
  ret 0
end
== 4|overwritten
om2
global g uchar 64
fn save fd int to long
  k = fsync fd
  k = write fd g 0 64
  ret k
end
fn main to int
  ret int save int 3
end
== 7|partial
om2
global g uchar 64
fn save fd int to void
  off = ulong 0
  while lt off 64 bound 64
    note stops at the first failure and tells nobody
    k = write fd g off sub 64 off
    if le k 0
      break
    end
    off = add off ulong k
  end
end
fn main to int
  save int 3
  ret 0
end
== 5|retry
om2
global g uchar 64
fn save fd int to void
  for i ulong 3
    r = fsync fd
    if eq r 0
      break
    end
  end
end
fn main to int
  save int 3
  ret 0
end
== 4,5|two
om2
global g uchar 64
fn move fd int to void
  a = fsync fd
  b = renames g 0 64 0
end
fn main to int
  move int 3
  ret 0
end
== -|checked
om2
global g uchar 64
fn save fd int to bool
  k = write fd g 0 64
  ret eq k 64
end
fn main to int
  if save int 3
    ret 0
  end
  ret 1
end
== -|console
om2
text t "hello"
fn main to int
  k = write 2 t 0 5
  ret 0
end
== -|onpurpose
om2
global g uchar 64
fn save fd int to void
  ign = write fd g 0 64
  ign_two = fsync fd
end
fn main to int
  save int 3
  ret 0
end
== -|countkept
om2
global g uchar 64
fn save fd int to ulong
  off = ulong 0
  while lt off 64 bound 64
    k = write fd g off sub 64 off
    if le k 0
      break
    end
    off = add off ulong k
  end
  ret off
end
fn main to int
  ret int save int 3
end
== -|returned
om2
global g uchar 64
fn save fd int to bool
  for i ulong 3
    r = fsync fd
    if eq r 0
      ret true
    end
  end
  ret false
end
fn main to int
  if save int 3
    ret 0
  end
  ret 1
end
== -|readonly
om2
global g uchar 64
fn load fd int to void
  while true bound 64
    k = read fd g 0 64
    if le k 0
      break
    end
  end
end
fn main to int
  load int 3
  ret 0
end
== -|nolimit
om2
fn main to int
  i = ulong 0
  while lt i 900000
    i = add i 1
  end
  ret 7
end
O
# check OMC: 0 when every case is warned about as wanted, and only then
check() {
  bad=0
  for f in "$w"/*.om; do
    n=$(basename "$f" .om); "$1" < "$f" > "$w/$n.bin" 2> "$w/$n.err"; r=$?
    got=$(sed -n 's/^omc: line \([0-9]*\): warning: silent failure: .*/\1/p' "$w/$n.err" | sort -n | paste -sd, -)
    [ $r = 0 ] && [ "${got:--}" = "$(cat "$w/$n.want")" ] && [ "$(grep -vc 'warning: silent failure: ' "$w/$n.err")" = 0 ] ||
      { [ "$2" = quiet ] || echo "FAIL $n: exit $r, warned ${got:--}, wanted $(cat "$w/$n.want")"; bad=$((bad+1)); }
  done
  return $((bad>0)); }
rc=0
check "$omc" loud || rc=1
# The core built from this source, and the same core with the check switched off: same bytes for every case, and the
# second must fail the cases above, so a check that stopped catching could not pass here.
if [ "$(uname -s)" = Linux ] && [ "$(uname -m)" = aarch64 ]; then
  sed 's/^if or eq get wv 26 2 or eq get wv 0 0 ne get irmode 0 0$/if le get wv 0 1/' seed/omc/omc.om > "$w/off.src"
  cmp -s seed/omc/omc.om "$w/off.src" && { echo "FAIL control: ws_scan not found"; rc=1; }
  "$omc" < seed/omc/omc.om > "$w/on" 2>/dev/null && "$omc" < "$w/off.src" > "$w/off" 2>/dev/null && chmod +x "$w/on" "$w/off" ||
    { echo "FAIL control: a core does not compile"; rc=1; }
  for f in "$w"/*.om; do
    "$w/on" < "$f" > "$w/a" 2>/dev/null; "$w/off" < "$f" > "$w/b" 2>/dev/null
    cmp -s "$w/a" "$w/b" || { echo "FAIL $(basename "$f"): the check changed the program"; rc=1; }
  done
  check "$w/on" loud || rc=1
  check "$w/off" quiet && { echo "FAIL control: a core that checks nothing passed"; rc=1; }
fi
# The agents' compile tool hands the warning on with an accepted unit, and adds nothing to a clean one.
if [ "$(uname -s)" = Linux ] && command -v bwrap >/dev/null && "$omc" --build-app omega-mcp --out "$w/omega-mcp" 2>/dev/null; then
  cp "$omc" "$w/omc"; cp -R si/mcp/data "$w/data"; chmod +x "$w/omc" "$w/omega-mcp"
  for n in dropped checked; do
    src=$(awk '{printf "%s\\n", $0}' "$w/$n.om" | sed 's/"/\\"/g')
    printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"gate","version":"1"}}}' \
      '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"compile","arguments":{"source":"'"$src"'"}}}' | "$w/omega-mcp" > "$w/mcp.$n" 2>/dev/null
    grep -q '"structuredContent":{"ok":true' "$w/mcp.$n" || { echo "FAIL tool $n: not compiled"; rc=1; }
  done
  grep -q '"compiler_warnings":"omc: line [0-9]*: warning: silent failure' "$w/mcp.dropped" || { echo "FAIL tool: the warning was lost"; rc=1; }
  grep -q compiler_warnings "$w/mcp.checked" && { echo "FAIL tool: a warning for a clean unit"; rc=1; }
else
  echo "NOT_RUN agents' tool: needs Linux and bwrap"
fi
chmod +x "$w/nolimit.bin"; "$w/nolimit.bin"; r=$?; [ $r = 7 ] || { echo "FAIL nolimit: exit $r, wanted 7"; rc=1; }
[ $rc = 0 ] && echo "SILENT FAILURE PASS" || echo "SILENT FAILURE FAIL"
exit $rc
