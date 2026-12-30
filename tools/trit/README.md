<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# trit: wake signal per bot (T-002)

```
trit DIR BOT...            one line "<bot> <1|2> <token>" per bot that has work
trit DIR --ack BOT TOKEN   prints the receipt "<bot> 0", then the next wake if any
```
Reads `DIR/inbox/<bot>.md` and the emergency lane `DIR/inbox/<bot>.emergency.md`. Only prints;
delivery stays outside (SendToAgent). Trit meaning follows TURNS.md (Drake 12:24): 1 = task,
2 = stop, 0 = read/done receipt (only from `--ack`), silence = nothing to do. This paragraph is the
receipt-era interface. On the current wire 0 means help, printed only by `--signal` (Daily, below).

Legacy exit status: 0 printed at least one line, 1 silent (no bot has work), 2 usage, 3 ack refused, 4 invalid codebook, 5 bad key,
70+ internal/I-O.

- A line is content when it starts `YYYY-MM-DDT`; headers are not content. `fyi` lines never wake.
  `result` lines never wake in the daily modes (`--inspect`, `--signal`): follow-up work gets its own
  `task` or `turn` line. The receipt-era read keeps the modelled rule and still reports them as 1.
- Format: 6 fields = `ts|from|to|tag|text|ref`, otherwise `ts|from|tag|text|ref`, after removing a
  last field that starts `ocb2:` or leftover `ocb1:` (the tools/codebook signature). A signed line
  must be the 6-field form.
- Signature (binding format, tools/codebook): last `|` field `ocb2:<cbsha>:<counter>:<digits>:<mac>`,
  mac = HMAC-SHA256(key, `ocb2|cbsha|counter|lane|ts|from|to|tag|text|ref|digits`). Lane is `n` or `e`
  from the file being read, not from the line. `to` must equal the bot being read. An `ocb1:` line is
  legacy and is capped at trit 1. trit is built from the same `tools/codebook/codebook.om` bytes
  (OM-2 has no imports; build.sh concatenates it) and `fn verified` calls its `verx`. Key and codebook:
  `DIR/codebook/key` (mode `& 077` must be 0; the path must not contain a `boards/` segment),
  `DIR/codebook/codebook.tsv`; without both nothing verifies. Counters: `DIR/inbox/<bot>.<sender>.ctr`
  (`<counter> <ts>`, per receiving bot), lock `DIR/inbox/<bot>.ctr.lock`.
- Generation 3 words: with `DIR/codebook/gen3.tsv` present, a last field `ocb3:<table id>:<counter>:<digits>:<mac>`
  is verified the same way, over `ocb3|...`. Its digits are words of `tools/words/gen3.tsv`. An undamaged stop or
  emergency word counts as a 3xx code, and a help word takes the place of `101` in a help record.
- **2 only from a verified 3xx**: a line is 2 only when it verifies (codebook id, known codes, MAC,
  counter above the stored one and above any earlier verified line from that sender in this pass,
  and ts ≥ the last accepted ts)
  and one of its codes is a single 3xx group. Everything else that is not `fyi` is 1: STOP text, a
  `stop` tag, unsigned, tampered, wrong-key, stale and replayed lines. There is no `--trust-unsigned`.
- Stop text (still parsed, wakes at 1): the tag is `stop`, or the text is `STOP` / starts `STOP ` / `STOP:`.
- Reading never writes counters. `--ack` takes the lock (flock LOCK_EX), verifies every line up to the
  token and advances the counters (`.tmp`, fsync, renameat2, fsync of the directory), unlocks, then
  moves the cursor the same way. A crash between the two leaves those lines unread but stale (1).
- Emergency lane: a verified 3xx is 2 and is reported before the normal lane (ack it to see normal
  work). Other admitted lines there are 1 and are reported only when the normal lane is quiet.
  Admission: sender (field 2) is `drake` or a slug with `DIR/inbox/<slug>.md`, and the timestamp parses.
  Quota: at most 3 MAC-verified lines per sender within 60 minutes, counted once per (sender,
  counter) over the whole file; unsigned and forged lines and replayed copies use no quota. Unread
  rejected lines are counted on stderr: `rejected <bot> <n>`.
- Token: `L<offset>:<sha256 of bytes 0..offset>`, L = `n` or `e`, offset = end of the last complete line
  the trit was computed on. `--ack` moves that cursor to exactly the token; it refuses (exit 3, cursor
  untouched) a malformed token, an offset not at a line end inside the file, behind the cursor, or a
  prefix that no longer hashes to the token. There is no plain `--ack BOT`.
- Cursor: `DIR/inbox/<bot>[.emergency].md.cur` = `<offset> <sha256 of the whole prefix>`; any in-place
  rewrite before the offset, a truncation, or a malformed cursor makes the whole file unread. Written
  to `.tmp`, fsynced, then `renames` (renameat2) over the cursor, then the directory is fsynced.

Build and test from the repo root: `sh tools/trit/build.sh && sh tools/trit/test.sh`.
Historical Lean 4 replay proof: `lean tools/trit/proof/TritSignal.lean` (new proofs use Evidentia OMEV02). Namespace `TritBin` mirrors trit.om function by
function; `sh tools/trit/proof/difftest.sh` (python3 + lean) runs it with `#eval` against the binary
on generated fixture dirs and requires identical stdout, stderr and exit status. The fixtures include codebook-signed lines
(valid, tampered, wrong key/id, replayed, stale counter files) and unsigned STOP lines.
`sh tools/trit/mutate.sh` runs its listed mutants against both (OMC defaults to the absolute `seed/out/omc`). The unmutated tree must pass
first. A mutant counts as killed only when `test.sh` itself reports failed assertions (`TOTAL ... fail>=1`, exit 1); a compile error,
an unapplied mutation, a crashed runner or a missing prerequisite is never a kill. The differential models read mode only, so it must
kill the read-mode mutants and is recorded, not required, for the `--ack`/fsync mutants. Exit 0 = all killed; 1 survivor;
2 prerequisite missing; 3 mutant unapplied or invalid; 4 harness error; 5 baseline failed. `sh tools/trit/test-mutate.sh` is the
regression for that driver. Gate: `tests/gates/run.sh trinary` (manifest `tests/gates/omega-trinary.gate`).

## Current daily flow

The receipt-era interface above remains available for historical callers. For the
current Trinary Doctrine use:

```
trit DIR --inspect BOT...       unread work as 1 plus its exact token; silence when quiet
trit DIR --signal BOT...        verified explicit help as 0; other unread work as inspection 1
trit DIR --consume BOT TOKEN    consume that token durably; no stdout and no next wake
```

`--inspect` preserves the existing inbox, verification and cursor rules. It emits
only inspection requests, including for signed stop records. The current shared
HMAC key proves key possession, not a particular sender, and the verifier's
counter ordering does not prove wall-clock freshness. No stop request from this
interface is an authorized process action. Inspect the record and establish fresh
sender identity and existing runtime authorization separately before acting.
These commands do not stop any process. Bad tokens still fail without advancing
the cursor; consumption never hides a later unread task.

Task details stay once in the existing durable record. Reading sends nothing.
An explicit request for help is notification `0` only after its task record exists;
no value produced by the legacy `--ack` interface may be forwarded as help. No
codebook row is reassigned here. The proposed combined-digit codes and ambient
liveness mechanism remain unimplemented. Harnesses that need a startup prompt
receive the record reference; this is not an enforced one-trit transport and no
usage savings are claimed.

### Native help records

Use `--signal` for the current help wire and `--consume` after reading the selected
record window. `--inspect` remains a way to request inspection without classifying
help. An unread help record must pass the existing `ocb2` verification, have exact
tag `help`, nonblank reason and task reference (neither may be a lone `-`), and
carry exactly the existing `101` task-waiting code. The signed fields are:

```
timestamp|sender|recipient|help|reason while still working|task-reference|ocb2:...
```

The existing `codebook sign` input is
`n|timestamp|sender|recipient|help|reason while still working|task-reference|counter|101`.
Append that record durably through the existing record writer before notifying
the recipient. The reader returns `<recipient> 0 <token>`; delivery sends the
bare `0` only where the harness supports it. The token identifies the exact
record prefix to read and consume. It is not part of the bare notification.
No new queue, dispatcher, acknowledgement or periodic wake is introduced.

The `101` code binds a task record whose explicit tag asks for help. The held
`102` proposal is not deployed, and the table hash and old signatures stay valid.
An old `100` receipt never becomes help even if its tag says `help`. Unsigned,
tampered, replayed, misaddressed or incomplete help records become inspection `1`.
A verified stop dominates help in the same unread window but still emits only
inspection `1`. Unverified STOP text does not outrank verified help, because text
is never authority. Existing lane selection is unchanged: a verified emergency stop
is selected first; other emergency-lane records wait until the normal lane is
quiet. Read the whole selected window; a help notification can accompany ordinary
tasks in that window. Consuming a prefix leaves later work unread.

A help record expresses the sender's request; it does not prove that the sender
is currently alive, identify an individual shared-key holder, or authorize a
restart. A key holder can claim another sender name. Establish identity and
existing runtime authority separately before any process action. Answer help
with useful authorized work, never a trit acknowledgement. Physical delivery and
harness-wide integration are separate from host reader qualification.

`python3 tools/trit/test-daily.py` is an external verification oracle. It signs
fixtures independently with Python's HMAC and checks exact output, exits, tokens,
silent consumption, legacy behavior and invalid requests. It is not a runtime
dependency. Existing historical Lean/differential proofs cover the legacy interface only;
for the daily entry points see the next paragraph.

`sh tools/trit/proof/signal-gate.sh` checks `proof/signal.evp`, an Evidentia proof with no axioms of what
trit prints for an inbox of any length: the daily modes never print `2`; `0` comes only from `--signal`, and
never without a valid signature; `2` comes only from the old form, exactly when some line is a verified 3xx;
trit is silent exactly when no line is work. The gate also runs trit.om's own `lvl`, `tmax` and `emit` on every
input they can have and compares them with the proof's equations. Reading the facts from the bytes, the cursor,
`--consume` and the emergency quota are tested, not proved.

Mutation work directories must be fresh. A supplied existing `W` is refused and
left intact; gate runs keep separate output directories so earlier failures survive.

`python3 tools/trit/mutate-daily.py` checks the daily oracle against a passing
baseline and deliberate stop promotion, receipt leakage, next-wake leakage and
bypassed consumption. Invalid compilation or an incomplete test run fails the
instrument; it never counts as a killed mutant. The host gate preserves all
fixtures, mutant sources, binaries, raw exits and logs under its fresh output
directory, and emits tool versions and log hashes. Wrong-recipient stop records
remain inspection work for the reader to reject, never runtime authority.
