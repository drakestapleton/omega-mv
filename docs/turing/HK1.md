<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# HK1 | Hierarchical Turing memory

See [MP1](MP1.md) for per-workload policy learning and proposal reuse.

The native xlang learner has an optional archive mode. The same executable
still accepts [RM1](RM1.md), [KL1](KL1.md) and XL1. The archive belongs
to a single caller. There is no background process, model or network call.

## What stays active

* The archive assigns permanent IDs 1 through 256 to accepted rules.
  Definitions refer to earlier IDs. Each holds its evidence and formula.
* The in-process directory holds 16 fit values per learned binary rule,
  a 64-bucket index, dependency sets, digest pins, usage and page offsets.
  A bucket narrows the search. Fit values must match as well.
* Up to eight executable definitions occupy the current dictionary.
  The optional board primitive stays pinned. The learner first brings
  in matches and all their parents. It fills spare slots by accepted
  use count, recent use, current residency and then earlier ID. It
  halves counts together before an increment would exceed 63. Fit
  alone can change residency. Only accepted uses persist preferences.
* A binary miss leaves space for a lesson. The index can also find a
  candidate beneath doubling, addition of one input or an additive
  third argument. Saturated or ambiguous cases may miss. KL1 searches
  only the selected vocabulary. This is a bounded heuristic. It can miss
  a solution a larger search would find. The admission gate still
  checks the candidate against held-out values and its Turing cost.

Eight limits active rule bodies, not process memory. The directory,
memo tables, verification scratch, compatibility buffers and a temporary
KL1 import also consume memory. No total RAM reduction is claimed.

## Caller contract

Use a private seekable regular file on descriptor 3, one writer, no
concurrent mutation, no append flag. For example, in a fresh directory
with the built executable and a verified snapshot, use

```sh
umask 077
{ printf HL; cat capacity.kl; printf X; } | ./xlang 3<>private.hk
{ printf HOF; cat h061.F; printf A; cat h061.H; printf DX; } | ./xlang 3<>private.hk >reply
```

Drain stderr independently. Read each binary response before sending
the next command. Use H once, then one of the following openers.

* L plus a KL1 snapshot imports into an empty file. It verifies the
  entire snapshot and checks closure sizes before the first write.
  The response is L.
* O opens an existing archive and replies O. Every restart verifies
  all definitions, streaming through bounded slots. Usage pages restore
  ranking. During the session a cold page must match its pinned digest.
  Reloading it rebinds references without repeating the held-out test.
* B is for the Linux benchmark only. It opens benchmark.hk read-only
  on descriptor 3 and replies O. The benchmark launcher closes inherited
  descriptors above stderr. This mode rejects admission.

F, A, P, D and X follow RM1. The 15-byte proposal uses local symbols.
A consumes the pending holdout and acknowledges after required writes
and fsync. S returns only the current KL1 projection. The local_ids
diagnostic maps its symbols to permanent IDs in order. Use the archive
itself to retain the full library. Preserve a consistent backup after
clean close. A private read-only descriptor suffices for O and fits.

Pages are 256 bytes. The first 192 bytes encode HK1, kind and payload.
The last 64 are hexadecimal SHA-256 of the little-endian four-byte
ordinal followed by the payload. H records import size, B the board,
N a definition and U accepted uses. N can include a use update.
A session accepts up to 1,048,576 commands. The archive accepts up to
1,048,833 pages including the header. There is no automatic compaction.

Errors end the session. RM1 codes still apply. Code 69 includes archive
errors, exhaustion and an unrepresentable closure. A partial page or
digest mismatch stops open. A failed write or sync requires inspection
before retry. A complete older prefix can be valid. Digests do not
authenticate the writer or prevent rollback. Use trusted storage.
The existing KL.reindex and RM.reuse lemmas are conditional on equal
resolved definitions and evidence. They do not prove the storage code,
the selection heuristic or crash recovery.

## Comparing with RM1

Use a fresh private OUT_DIR. The test targets generate and overwrite
disposable files there. Run test-hierarchy in mk/board_induction.mk to
exercise the original tests, growth from 32 to 48, two prediction grids
per lesson, restart, eviction, use feedback, cold transfer and controls.
The case generator supplies numeric panels only. It computes expected
predictions independently of the learner.

For compare-hierarchy, put the previous RM1 executable from 00cdb05f6
at OUT_DIR/board-induction/prior. Run time-hierarchy afterward on a
quiet Spark CPU. Each row warms both processes once and times 192
pairs in alternating order with exact answer checks. The seven fits
compare equal libraries at 16 and 32, then the expanded 48 against
both. The switch row alternates rule 33 with the first original task
to force an eviction on each request. The reference synthesizes the
rule it could not store. Timings include pipe traffic and fit search.
Initialization is a separate single observation. No admissions or
sync operations are timed. Read counts describe archive requests, not
physical disk reads. The OS may cache file data.
