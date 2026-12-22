<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# MP3 | Learning memory policies from replay

Omega searches for rules that keep useful records in eight slots. There are
two entry points. The HK1 archive can learn from verified uses as it runs.
A second experiment records function entries from real Omega executables,
resolves each entry through a file of symbols, and learns from the mistakes
of a frozen reader. Both paths use the same ranking language and the native
Turing description length functions.

Codex wrote the language, edit operations, validation rules, replay code,
hardware interface and display. Omega generates the programs, group
boundaries and edit sequences. It tests them and stores the ones that pass.
This is a bounded search over memory policies. It has no model client,
source patcher or permission to modify the evaluator.

## Reproduce the checks

Use a fresh output directory with the pinned Linux omc and omega-inspector.
The first two commands run on the CPU. The third builds the GB10 binaries
without opening a device.

```sh
make -f mk/rsi.mk OUT_DIR=build/mp3 test-rsi
make -f mk/rsi.mk OUT_DIR=build/mp3 test-rsi-archive
make -f mk/rsi.mk OUT_DIR=build/mp3 rsi-gb10
```

Set `BI_OMC` to the full path of the pinned compiler if needed. The makefile
assembles MP1 from `a589f8e70e2d45daaa6260347b0ebbb2177f4707` and
[MP2](MP2.md) from `320aa522a75949d47c7990eaf32ac3464a545227`.
A copy without Git history can supply those exact assembled sources via
`RSI_MP1` and `RSI_MP2`. Both inputs have source digest checks. A conflicting
`board-induction/prior` stops the archive comparison.

### Reopening an archive

Use `E` or `e` in the HK1 session on descriptor 3. Lowercase disables
proposal reuse. `EO` opens the archive and `X` ends the session. Existing
`M` and `J` modes remain available. Only verified automatic single-reference
use records teach E. A fit request alone cannot do so.

A full window has 256 uses. At the next window boundary the writer stores
a candidate in use-page bytes 4 through 132 under the existing digest.
It stores no approval bit. The later window has to support the candidate,
pay its full cost, keep page traffic within the control, and pass the
32-use interval checks. An incumbent can also be withdrawn. The optional
`T` command imports a search parent on descriptor 4. It cannot install a
winner. E learns on its own archive. The symbol experiment's group plan
is a different input format.

On reopen the reader checks each page and replays the decisions. It keeps
the newly verified bytes before any parent fetch replaces the page buffer.
It builds the final projection index at EOF. MP2 reuses nominations only
for identical inputs. It recomputes cache residence, hits and validation.
The archive check compares split and uninterrupted sessions, exercises
corruption and failed admissions, compares prediction bytes, and sums the
`reads` field over 32 queries. One request can fetch several pages.

### Capturing and replaying a workload

All executable names below are relative to the built `rsi` directory.
Use private, distinct input and output files. `observer` accepts an
assembled OM-2 unit with a conventional `fn main to int` and an unused
descriptor 4. It writes instrumented source to stdout and 256-byte symbol
records on descriptor 3. Compile both sources with the same compiler and
run both on the same inputs. Compare exit status and outputs. Descriptor
4 of the instrumented program records the first 4,194,304 function entries
at most, in order, as two-byte little-endian symbol numbers.

The symbol reader measures 256-byte file reads, including speculative
loads. Its output is one complete record per lookup. This measures the
archive work of resolving a trace. It does not measure physical device
misses, model inference speed or speedup of the instrumented executable.
CPU work to make cache decisions can outweigh saved reads.

| Invocation | Inputs beyond stdin | Result |
|---|---|---|
| `split` | Raw entries on stdin | Fit and development tape on stdout, final quarter on fd 4 |
| `loop-cpu c journal` | Concatenated fit tapes, private journal file | Four rounds of initial policy search |
| `lru-app direct` | Entries, symbol file on fd 3 | Direct reference bytes |
| `mp2-app trace` | Entries, symbols on fd 3, tape output on fd 5 | Historical MP2 decisions |
| `mp3-app trace` | Same plus the frozen initial journal on fd 4 | Original adaptive decisions |
| `pack` | MP2 tape on stdin and original tape on fd 3 | One verified observation stream |
| `repair-cpu c journal` | Concatenated packed streams in a fresh directory | Four rounds of feedback |
| `mp3-app serve` | Entries, symbols on fd 3, initial journal on fd 4, repair journal on fd 5 | Global repair |
| `mp3-app route` | Same with a group plan on fd 5 | Grouped repair |

Create an empty `journal` **once** for a new experiment. Create an empty
`routes` beside the repair journal to turn on workload grouping. Keep the
initial search and the feedback experiment in separate directories.
Reopen the same files on subsequent passes. Provide exactly the same
ordered corpus on stdin. One process holds the writer lock. A named
journal also enables immutable parents and decision logs. Without a
filename the worker uses descriptor 3 for a bounded single-journal test.

`pack` checks event identity, occupancy and the displaced resident. Each
four-byte observation records a local ID, stream and eviction flags, the
original victim and MP2's read count. Use 1 to 16 streams of 64 through
4,194,304 lookups each, up to 16,777,216 combined. One stream can use
up to 256 distinct symbols. Preserve the original controls, including
failures. Compare every reader's result with the direct reader.

### How the search learns

1. The original adaptive reader is a causal advisor. Its current retention
   choice is one optional input. An installed repair makes the actual
   cache decision. MP2's read counts are available only in the experiment.
2. Omega attributes avoidable misses to the earlier eviction and the rule
   that made it. On the fit portion it can compare the next uses of the
   residents. It builds candidate scores from up to six signed terms
   per leaf. There are 256 expression codes over recency, counts,
   return intervals, transitions and related signals. They include
   products, differences, minima and ordered comparisons.
3. A policy can have up to eight leaves sharing a single eight-slot
   cache. Omega can split, move or remove a boundary, change an expression,
   fit new terms and use retained programs as parents. The GPU ranks
   candidate coefficients. CPU replay decides whether to keep a change.
4. For whole-workload grouping, all streams start with the same warmup
   policy. The first 32 requests count in full. Omega observes distinct
   items, advisor misses, short reuses and repeated transitions. At
   request 33 it routes the stream using those counts, without refilling
   the cache. File names and workload numbers are unavailable as features.
5. A globally rejected challenger can still improve one group. Omega
   compares a collapse, replacement or split on the first half. Only
   the selected change goes to later replay. Every child of a split needs
   at least two streams. A positive net gain on both halves and no
   whole-stream regression against the current group plan are required.
   Full replay through the deployed route checks the resulting counts.
6. Global and group searches alternate stochastically. Group search
   attributes mistakes to the deployed specialist on the fit prefix.
   A candidate can compose one to four edits, starting fresh or reusing
   operations from the last two successful programs of that group.
   Only a retained change updates this memory. A split passes the
   parent's previous edit program to its child. The edit history stays
   in the experiment and is never executed by the reader.

Each half is reused across rounds. Later requests veto proposals but are
part of adaptive selection. Use additional workloads outside the corpus to
assess transfer. Keep the selected plan fixed for a one-time comparison.
A lower aggregate can coexist with regressions on those separate workloads.

### What the score charges

The ideal code charges four bits per request plus five per miss.
A policy costs four header bits, eleven per split, three per leaf and
fourteen per term. The workload router adds four header bits, twelve
per branch, the common warmup and every specialist. The comparison pays
the change in deployed description length and records microbits. An
equal-read replacement must be cheaper. These are ideal code lengths,
independent of the storage used for search history, logging and checks.

`src/turing/rsi_cost.evp` checks the arithmetic boundaries also exercised
by `policy-test` and `group-test`. Replay independently with
`evidentia_kernel_v2 --verify-v2 cost.omev2 --no-axioms` after
`evidentia_store author src/turing/rsi_cost.evp cost.omev2`.
Change the final expected gain from 217 to 216 and separately damage
the serialized proof. Both controls must fail. This proves the stated
cost equalities. Search quality, implementation correspondence and GPU
behavior require their own tests.

### Execution and recovery

Building `rsi-gb10` alone leaves the hardware verdict `NOT_RUN`.
Each physical test needs a separate receipt for the tested commit.
The CPU modes `c`, `B` and `C` run a four-round control, a short batch
and a longer batch respectively. In an authorized Spark window, `g`
uses the same small search budget as `c`. `G` uses a larger ranking
budget. A host operator may repeat bounded batches, yielding the GPU to
the shared allocator. No running model or network access is needed by
the search. The native SM121 integer ranking kernel is in
`gpu/tile/rsi_rank_sm121.om`. It uses the Linux NVIDIA driver and
`seed/ng/target/chips.tsv`. `check-gpu S` checks every lane over
257 launches. Report this as GPU ranking with CPU verification. It
does not qualify an entire application as GPU-only.

The two journal slots are 512 bytes each. Each hashes its first 480
bytes. The two route slots are 2,048 bytes each. Each hashes its first
2,016 bytes. Immutable `policy.` and `group.` file names use those
payload digests. Adjacent slots link to their predecessor. A torn
latest slot can fall back to a complete older slot. Invalid chains,
wrong corpora or inconsistent replay counts stop the worker. Keep the
whole directory and the corresponding initial journals for recovery.
Creating `PAUSE` or `STOP` requests a stop after a bounded step.

### Independent file check and display

In a separate directory, expose the plan directory as `plans`, then
put numbered `N.calls`, `N.sym` and `N.base` files in `cases`.
Use the training order first and append any separate cases. `baseline`
contains four reader summary lines per case in direct, original, MP2,
comparison order. `report` also accepts this format and truncates the
relative saving to whole basis points.

`audit route` runs the actual reader in a child and compares each byte
with an independently indexed source record. It also checks learning
stream counts and assignments. `WATCH` keeps it following new plans and
their intervening parents. It appends results to `checks.log`. The search
never reads these outputs. Expose `checks.txt` and `checks.bin` alongside
the journal for the display. A longer fixed audit with matching baseline
prefixes may supply `frozen.bin` for the extra one-time cases.

`view sample` emits one HTTP response. `view` serves only the display
on `127.0.0.1:41915`. The page refreshes every four seconds. The
optional `workloads.txt` supplies display labels in trace order. Check
the plan number on each panel before comparing it to the live state.
`VIEW_STOP` closes the display without interrupting the experiment.
