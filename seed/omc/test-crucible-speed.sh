#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# crucible-speed.sh must pass equal speed, catch 10 percent slower, and refuse wrong answers and broken compilers.
set -u
cd "$(dirname "$0")/../.." || exit 2
O=$(realpath "${1:-seed/out/omc}"); W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; bad=0
"$O" < bench/aien_crucible/omega/crucible.om > "$W/prog" && chmod +x "$W/prog"
mk() { printf '#!/bin/sh\ncat >/dev/null; printf "#!/bin/sh\\n%s %s >/dev/null; echo %s\\n"\n' "$W/prog" "$2" "$3" > "$W/$1"; chmod +x "$W/$1"; }
mk base 262144 same; mk equal '262144 ' same; mk slow 288358 same; mk wrong 262144 other
want() { bash seed/omc/crucible-speed.sh "$2" "$3" > "$W/o"; r=$?; [ $r = "$1" ] && k=ok || { k=BAD; bad=1; }; echo "$k $4: want $1 got $r ($(cat "$W/o"))"; }
want 0 "$O" "$O" "same bytes"
want 0 "$W/equal" "$W/base" "equal speed"
want 1 "$W/slow" "$W/base" "10 percent slower"
want 2 "$W/wrong" "$W/base" "wrong answer"
want 2 /bin/false "$O" "broken compiler"
exit $bad
