# Q36 Tile integration, T0 and T1

**Host result** — The standard Q36 build now checks the emitted SM121 instructions through Tile. All 65 decode and prefill registry entries passed the address policy at `22f68c6c15217623b40cdf98fb4195a85a3774aa`. The model still uses the existing Q36 emitters. Tile IR lowering, full checkpoint execution on this candidate and energy qualification remain open. M2 stays paused. M3 stays on hold.

## T0 reference

Keep `2eff4db66c7938976686c67dff5222cad4e628a2` immutable. Its repaired Q36 reference executables came from `c1f86c136db7f0b8f2590855cba5f64b60b087b6`. The [earlier record](../q36-fp8-tile-20261217/RECEIPT.md) preserves their hardware scope and failures. The [checkpoint list](checkpoint.sha256) for FP8 revision `95a723d0` matched all 52 files on the Spark. Its digest is `96c64deb232afa67ca0133ce0fb52a87a408ad967913e84b3596e02619952df0`.

[Private artifact pins](private.sha256) identify the original server, audit, deep tensor log, 5,454 and 5,422 token prompt ID streams, and OIMS sealed traces and derived tables. The final session log belongs to the OIMS bridge intervention. Raw requests, captures and weights remain with their operators. Replaying the host manifest requires none of them.

The [launch inventory](launches.log) contains 45 unique geometries for 35 kernel IDs in the earlier deep audit. Each line records ID, grid X and Y, block X and shared bytes. This includes verification work. Startup, alternate paths and unused registrations must be distinguished from observed dispatches. The manifest covers the entire registry, including the unobserved entries. Kernel IDs are local to Q36. They are independent of Tile IR operation numbers.

| Q36 slots | Family |
|---|---|
| 0–4, 7, 18, 24–25 | Dense projection, quantization, W4 head, shortlist, rescore, embedding |
| 5, 9–11, 21, 46 | Gated DeltaNet recurrence, convolution, normalization and decay |
| 6, 8, 12–13, 16–17, 19–20, 22–23 | Router, grouped projections, SwiGLU and expert combine |
| 14–15, 43–45, 53–54 | Attention preparation, cache, split and reduction paths |
| 26–34, 39–42 | Batched normalization, projections, GDN, KV, gather, Q and expert tail |
| 35, 58–59 | Regular and split prefill attention |
| 36–38, 47–48 | Batched routing, grouping, W4 experts, head and copy |
| 49–52, 55–57 | Table patch, fast weights and short W4 batches |
| 60–64 | FP8 dense and expert matrix operations, grouped decode, reset |

## T1 address policy

[Tile verifier](../../../gpu/tile/sm121_addresses.om) checks the final little-endian byte stream before Tile publishes lengths, hashes and certificates. The [Q36 build coordinator](../../../seed/build/gpucoord.om) compiles and runs a [host sink](../../../gpu/tile/q36_manifest.om) with the production registry functions and emitters before building any device programs. A fresh build directory is required to distinguish a rejected build from older outputs. A manual concatenation bypassing the coordinator also bypasses its check.

From each LDG, LDS, STG and STS address read, follow fallthrough, conditional branches and backedges until the associated read wait or a load completion wait. Check writes after consuming that instruction’s waits. Global addresses include both halves. The search visits each PC at most once per reader. Unknown opcodes, invalid branch targets and streams beyond 4,096 instructions are refused. The policy models the supported encoder subset, lane-local control flow and barrier semantics. It does not certify general SASS validity, data operands, all scheduling hazards or physical timing.

The TSV columns are kernel ID, aligned entry byte offset, code bytes excluding inter-entry gaps, shared bytes, status, first reader PC, conflicting PC, base register and code SHA-256. PCs are zero-based. Status 0 means accepted, 1 means overlap or unterminated dependency, 2 means rejected encoding or bounds. Diagnostics report the first failure per slot.

| Input | Result |
|---|---|
| [Historical emitters](historical.tsv) from `9883af43a` | Exit 72. Includes the exact failing W4 slot 3 at PCs 39→45 on R16 and GDN slot 21 at 209→210 on R60. |
| [Repaired parent](parent.tsv) | Exit 72. Both prior failures are absent. Five additional slots fail the stricter policy. |
| [Candidate](candidate.tsv) | Exit 0. No address conflicts in 65 entries. |

| Slot | First rejected pair | Candidate change |
|---|---|---|
| 11 decay and beta | 50→51 | Wait before reusing R16:R17 |
| 13 lexical router | 170→171 | Wait before replacing the expert ID address with the weight address |
| 25 asynchronous embedding | 60→62 | Wait before forming the next output address |
| 49 table patch | 27→29 | Wait between halves of the pointer write |
| 52 fast-weight update | 1230→1232 | Wait on R55 shared store, eight shared load address reuses and the final global store address reuse |

The [byte comparison](changes.octal) across two 397,312-byte zero-filled images shows exactly 14 changed bytes. Every change sets wait bit 1 in the control field. Entry offsets, lengths and shared bytes agree. Only slot 13 was exercised on device in this work. The other changes are conservative scheduling guards.

## Router investigation

The isolated run used commit `9767d84bb056c6ae1799ab0c5ce7ca1be942497f`, GB10 stock driver 580.173.02, exclusive FIFO window `20261217T185226Z-57e42e`, quiet lock none. The [probe](../../../gpu/tile/q36_router_ab.om) checks the two 4,480-byte image digests and the exact failing PCs. It alternates order, rotates a strictly ranked vector through 256 shifts, permutes expert addresses, poisons outputs and checks neighboring words. Each run uses one 256-thread block and 2,048 shared bytes. Check all nine IDs exactly and nine weights against normalized FP64 top-eight exponentials and the shared gate at zero, absolute tolerance 0.000002. Compare all 18 words bitwise across the pair. Host controls reject an incorrect ID, a missing shared slot and NaN.

```text
kid13 bytes=4480 parent=reject(170,171,R16) candidate=accept hashes=matched
kid13 pairs=256 parent_bad=0 candidate_bad=0 changed_pairs=0
```

**Hardware health verdict=FAIL.** The numerical probe exited 0 and reproduced no numerical fault. XID_DELTA=0. The [four new driver messages](channel.log) include a channel 2 notifier failure and STOP_CHANNEL error 0x57. The one-sample receipt reported zero because both endpoints used the same counter value. The [sensor excerpt](sensors-ab.csv) shows field 9 changing from 30 at 12:52:31 local to 34 at 12:52:33. The first filter matched only Xid, GPU and uncorrected AER prefixes. Replaying a broad NVRM check caught all four. Require a same-boot kernel-log cursor before the client, a drained post-teardown snapshot, distinct bracketing sensor rows, and review of all new NVRM, Xid, GSP and AER records. Treat inaccessible, truncated or reset logs as inconclusive.

The first probe called `nvmclose` with the channel live. The revised probe calls `nvstop` to stop the channel first, including on failure. This is a plausible contributor. Causality and corrected device teardown are unverified. The window closed with no remaining compute clients. OIMS retained driver restoration ownership. No further device launches, performance claims or service changes are part of this record.

## The 511-token split

On the preserved first prompt, sequential and batched paths choose 46 and 15. OIMS checked 22 captured states across 40 layers. The ordered top eight agreed with the routing scores after lexical mapping. OIMS also reproduced the different winners from their respective hidden rows. The bridge log first changes 46 to 15 when the final token’s state after layer 7 is transplanted into fixed sequential history. The sweep changes back at other layers. A layer 6 donor with layer 7 raw Q/K/V still gives 46, while replacing the packed gated attention output gives 15. This localizes a sensitive boundary. It does not establish a unique cause. Keep the router finding separate.

Before lowering more operations, preserve sequential and chunked baselines separately, test the affected slots and teardown on an authorized healthy device, then replay the same forced IDs at 511, 512, 513 and both full prompts. Require stage alignment, finite outputs, exact IDs where specified, declared numerical bounds and independent head checks. No change to [factual scoring](../q36-fp8-tile-20261217/COHORTS.md) or the sealed failures.

[Build, controls and proof replay](REPLAY.md) · [Artifact hashes](SHA256SUMS.txt)
