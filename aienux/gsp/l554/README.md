# L554 offline GSP work

This directory runs on a host. It has no device transport. The RV64 artifact
is a Linux test executable for the Omega simulator. Nothing here loads,
replaces or authenticates firmware.

## What carries over

The body of `ranges` is unchanged from Aienux
`5ff3b30a5b0cec7010702a036461cdf5e8646db4`, path
`spikes/gsp-L554-offline/ranges.om`. That experiment reconstructed the
behavior of one routine at offset 0x28. Empty intervals return 0 before any
overflow test. For nonempty intervals, an overflowing endpoint returns 1.
Otherwise half-open intervals intersect only when they share a byte.

The stream adapter now shares bounded I/O with the new replay program.
The old constant-zero negative control, original evidence and non-Omega
tools stay upstream. The historical startup trace stopped at an unresolved
device read. This model supplies no invented register values.

## What is new

The resource manager is an independent Omega design. It models one serialized
address space of up to 256 live ranges. It calls Aienux's
[`alloc`](../../gpu/units/memchk.om) to validate each request, then calls
`ranges` for each live allocation. The manager test compares admission with
Aienux's separate `overlap` implementation on valid inputs.

Each reservation receives a fresh nonzero handle. Releasing an object moves
the last live slot into the hole, preserving its handle, owner and pin count.
A pinned allocation cannot be released. Handles never wrap. The model
tracks address ownership only. It allocates no device pages, applies no
cache policy and trusts the caller ID supplied by the test.

## Reproduce on Apple Silicon

Run from omega-mv in zsh with the local seeded compiler. The ordered
compositions also appear in [units.tsv](../../units.tsv).

```sh
set -e
d=aienux/gsp/l554
tmp=$(mktemp -d)
omc=$HOME/.local/bin/omc
cat "$d"/{ranges,policy,rv_test}.om > "$tmp/scalar.om"
cat aienux/gpu/units/memchk.om "$d"/{ranges,policy,manager,manager_test}.om > "$tmp/table.om"
cat aienux/gpu/units/memchk.om "$d"/{ranges,policy,manager,io,replay,stream}.om > "$tmp/replay.om"
cat "$d"/{ranges,io,query,stream}.om > "$tmp/query.om"
cat "$d"/{io,trace}.om > "$tmp/trace.om"
cp seed/rv64/rv64_sim.om "$tmp/sim.om"
for unit in scalar table replay query trace sim; do
  "$omc" --target a64macos < "$tmp/$unit.om" > "$tmp/$unit"
  chmod 700 "$tmp/$unit"
  codesign -fs - "$tmp/$unit"
done
"$tmp/scalar"
"$tmp/table"
"$omc" --target rv64 < "$tmp/scalar.om" > "$tmp/scalar.elf"
"$tmp/sim" "$tmp/scalar.elf"
"$tmp/trace" > "$tmp/requests"
"$tmp/replay" < "$tmp/requests" > "$tmp/replies"
od -An -tu8 -v "$tmp/replies"
shasum -a 256 "$tmp/replies"
```

The scalar test compares all four inputs over the eight values 0 through 3
and the four highest unsigned 64-bit integers. It checks the policy separately.
A successful test exits 0. As a negative control in a scratch copy, change
both strict comparisons on the final `if and lt` line in `ranges.om` to `le`.
The scalar test should exit 1 on both targets and the host table test should
exit 11 for an adjacent allocation. The array-based table is host-only.

## Local binary formats

Both programs accept records of four little-endian unsigned 64-bit words on
standard input. Each complete record produces its reply on standard output.

* `query` takes `startA lengthA startB lengthB` and returns one word, 0 or 1.
* `replay` takes `op owner address size` with op 0 for default or 4 for
  uncached allocation requests. Other requests take `op owner handle 0`
  with op 1 to pin, 2 to unpin and 3 to release. This is a local test
  protocol. Each reply contains `status handle`. On failure the handle is
  zero and the next request can still run.

The 13-request trace expects reply SHA-256
`e0b6f54072c3efe82e140677bdea98d1941b8129b57cef80692b120543fe0e4c`.
It covers overlap, adjacent allocation, release while pinned, a wrong owner,
stale handle reuse and a malformed release. The first word is 0 on success.
Allocation refusals follow `memchk.om`. Additional codes 1000020 through
1000025 mean invalid owner, pin limit, unpin at zero, still pinned,
handle exhaustion and unknown handle respectively. Malformed operations
return 1000099.

EOF terminates a complete stream with status 0. A partial record exits 2,
I/O failure exits 3 and input beyond 2,097,152 records exits 4. Prior
replies remain available.
