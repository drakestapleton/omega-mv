#!/bin/sh
# Exercise the Helix OMG encoder and typed decoder without sampling a model.
set -eu
: "${OLLM:?set OLLM to the Helix ollm executable}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Six unsigned inputs, an explicit signed literal cast, and a neutral main.
cat > "$work/rule.om" <<'OMEGA'
om2
fn rule a ulong b ulong c ulong d ulong e ulong n ulong to ulong
  ret ulong long 1
end
fn main to int
  ret 0
end
OMEGA

"$OLLM" omg pack "$work/rule.om" "$work/rule.omg"
"$OLLM" omg decode "$work/rule.omg" "$work/decoded.om"
"$OLLM" omg pack "$work/decoded.om" "$work/repacked.omg"
cmp "$work/rule.omg" "$work/repacked.omg"

# Pin the wire form independently of both directions of the codec.
prefix='\001\003\035\005\035\005\035\005\035\005\035\005\035\005\035\006\012'
suffix='\007\004\012\144\007\002'
printf '%b' "$prefix" '\103\041\145' "$suffix" > "$work/golden.omg"
cmp "$work/golden.omg" "$work/rule.omg"

reject() {
    status=0
    "$OLLM" omg decode "$work/$1.omg" "$work/$1.om" || status=$?
    if [ "$status" -ne 33 ] || [ -e "$work/$1.om" ]; then
        echo "FAIL $1: expected typed decoder rejection (33) with no output" >&2
        exit 1
    fi
}

# Identical header, but signed remainder reads an unsigned parameter.
printf '%b' "$prefix" '\103\041\054\240\121' "$suffix" > "$work/wrong-type.omg"
reject wrong-type
# The sample stopped after the return expression, before its function ended.
printf '%b' "$prefix" '\103\041\145' > "$work/incomplete.omg"
reject incomplete
echo "PASS OMG golden bytes, round trip, signedness rejection and incomplete-unit rejection"
