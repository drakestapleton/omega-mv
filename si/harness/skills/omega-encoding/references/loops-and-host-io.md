# Omega Encoding: Loops, Bounds & Host I/O Reference (2026-10-25 to 2026-11-11)

## 8. Loops and bounds

From OMEGESE section 3 and 4 ([#L58-L60](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L58-L60), [#L131-L135](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L131-L135)) and [omc.om#L5493-L5494](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/seed/omc/omc.om#L5493-L5494);
the bound ranges below are those of the pin `3a163bc5`, and the cited lines are unchanged at the pin `9920aab1` (the `omc.om` ones moved down 10 lines) (OMEGESE [#L63-L69](https://github.com/aien-dev/omega-mv/blob/3a163bc5eafa5be4b9ca97b7f17046c33f0d9032/docs/one_layer/OMEGESE.md#L63-L69),
[#L140-L149](https://github.com/aien-dev/omega-mv/blob/3a163bc5eafa5be4b9ca97b7f17046c33f0d9032/docs/one_layer/OMEGESE.md#L140-L149);
`s_while` [omc.om#L8853-L8854](https://github.com/aien-dev/omega-mv/blob/3a163bc5eafa5be4b9ca97b7f17046c33f0d9032/seed/omc/omc.om#L8853-L8854),
`sf_num` [#L8912-L8915](https://github.com/aien-dev/omega-mv/blob/3a163bc5eafa5be4b9ca97b7f17046c33f0d9032/seed/omc/omc.om#L8912-L8915),
`ir_bound` [#L13162-L13163](https://github.com/aien-dev/omega-mv/blob/3a163bc5eafa5be4b9ca97b7f17046c33f0d9032/seed/omc/omc.om#L13162-L13163)):

- `while COND bound N`: at most N body passes, N 1..9223372036854775807 (2^63-1), a number or an
  integer const; 0 and 9223372036854775808 are error 8 on the loop's line. Without `bound` the limit
  is 1000000 passes. One more pass traps 4. The condition is recomputed before every pass. Merged as
  omega-mv #848 (`157bab57`); before it (pins up to `91c83438`, omc `2aec185d`) the range was
  1..999999 and `bound 1000000` was error 8.
- `for i T K` runs i = 0..K-1. A literal K needs no hidden guard; a name or expression K gets the
  1000000-pass guard. `for i T K bound N` (omega-mv #857, `3a163bc5`) takes the same N as `while`;
  with a bound every count, literal or not, traps 4 after N passes. Before #857 `for` took no `bound`
  word (error 5).
- IR mode (`ir` first line) keeps the C oracle's ranges so that checker2 proves every guard: `bound N`
  on `while` or `for` is 1..1000000, and a number or integer-const `for` count is 0..1000000; outside
  them (a minus sign included) is error 8 on the loop's line. An IR `for` with a value count (a name)
  now carries the hidden 1000000-pass guard; before #857 it was emitted unguarded and checker2
  rejected it (C2-LOOP-UNBOUNDED).
- Observed 2026-10-31, Linux AArch64 host, omc `24caacf4…abb7` (negative control: the previous pin
  omc `2aec185d…d8d5`): `while lt i 1500000 bound 2000000` exits 83 = 1500000 mod 89 (old: error 8);
  `bound 9223372036854775807` and `bound 1000000` compile and run (old: error 8); `bound 0` and
  `bound 9223372036854775808` are `omc: line 3: error 8` on both; `const BIG ulong 5000000` as the
  bound runs 1100000 passes (exit 49 = 1100000 mod 89; old: error 8); `bound 5` with 10 passes wanted
  and 1000001 passes with no bound both exit 104 (trap 4) on both. `for i ulong 1234567 bound 1300000`
  exits 48 = 1234567 mod 89 (old: error 5); `for i ulong 11 bound 10` and the same with `k = ulong 11`
  as the count exit 104 (old: error 5); `for ... bound 0` and `bound 9223372036854775808` are error 8
  (old: error 5); `for i ulong 2000000` without a bound still runs unguarded (exit 81 = 2000000 mod
  89). IR mode: `while ... bound 1000000` compiles (old: error 8), `bound 1000001` is error 8 on both;
  `for i ulong 1000000` compiles, `for i ulong 1000001` is error 8 (old: compiled); `for i ulong 3
  bound 10` compiles and `bound 1000001` is error 8 (old: error 5 for both); `for i ulong k` with
  `k = ulong 3` grows from 162 to 225 bytes of IR (the guard). Wolfram:
  `{Mod[1500000,89], Mod[1100000,89], Mod[1234567,89], Mod[2000000,89]}` -> `{83, 49, 48, 81}`.
- `break` and `continue` (`omc` only, gate7); `continue` in a `while` re-runs the condition and bound.
- Choose N from a proof, not a guess. Example: a read loop where every pass adds at least one byte to
  a 65536-byte buffer needs at most 65536 passes. Write that reasoning in a `note`.
- A bound is a trap, not a clamp. When the pass count follows outside input (a request, a file, a
  database row), the proof of N must come from a length check made before the loop, or from an early
  exit inside it that fires below N; otherwise one long input stops the whole process with trap 4.
  Observed with omc sha256 `3ad9f10f…` (omega-mv `f4df8239`) on 2026-11-09: a scan
  `while lt q e bound 70` over 111 letters exits 104 (`examples/mistake_bound_input.om`); the same scan
  with `if gt q 64` / `ret 0` / `end` at the top of the body exits 0 (`examples/bound_input_guard.om`).
  A server that handles every request in one process (the forge's `forged`) exited 104 on one 30-digit
  field in a status file until each line's shape was checked first.
- No loop runs forever and recursion is bounded by the 8 MiB stack. A long-running service needs an
  explicit epoch/restart design, not a bigger bound.

### Critical source profile `seed/profile` (omega-mv #1063, DRA-419; on Radicle omega-mv main: `b27482f4` is an ancestor of `a59a425b`)

`seed/profile/profile.om` is a seeded-Omega, token-level checker that adapts Holzmann's Power of Ten to
`.om` units. It is stricter than `omc`, which compiles every B1/B2/B3 refusal fixture. Run it from the
omega-mv root, because it reads host words from `seed/effects/effects.om`:
`profile [bounds] [SOURCE ...]`. The sources are concatenated, and stdin is used when no source is
given. It prints one token:

| Exit | Output | Meaning |
|---|---|---|
| 0 | `PROFILE-PASS` | the unit passes |
| 1 | `PROFILE-REFUSED:<rule>:<line>` | a rule was violated |
| 2 | | usage error |
| 3 | `PROFILE-INVALID` | the unit exceeds a capacity |
| 4 | | I/O error |

Capacities are 65535 bytes, 4095 lines, 16383 tokens, 63-byte tokens and 128 functions. The rules:

- **B1:** a `while` needs `bound N`. A `for` count is a literal, a `const`, `len X` of a declared array, or carries `bound N`. The resolved count or explicit bound must be at most 8192.
- **B2:** recursion is allowed only in qualified form. Every function on a cycle takes `depth` first, never assigns it and has no `new`.
  - An in-cycle call passes `depth`, or a name guarded by `NAME = add depth 1` / `if gt NAME LIM` (LIM ≤ 64) / an optional call to a unit function / `ret`, `exit` or `trap` / `end`.
  - The stop must close the guard's then-block. An `else` or any other block line inside the guard is refused.
  - The assignment and the call must sit in the same block instance. No line between them may leave that block or start its `else` arm; equal nesting depth alone is not enough.
  - An entry from outside the cycle passes a literal or `const` ≤ 64.
  - The omc/DRA-311 leaf removal then runs over the remaining edges.
- **B3:** each `global` and each `new` has at most 65536 elements. All globals together occupy at most 65536 bytes. The `new` allocations total at most 65536 bytes per function and at most 65536 bytes across the unit.
- **E1:** an assigned call or host result is read before it is reassigned or the function returns. The exemption is `note p10 allow E1 <reason>` on the line before.
- **X1:** host words appear only in a function preceded by `note p10 effect`.
- **P1:** a function preceded by `note p10 pure` has no `put` and calls only pure functions.
- **C1:** `requires`, `ensures` and `invariant` need `om2`. `om2 release` is refused.
- **Assignments:** omc accepts `name [=] value`, so B2, B3 and E1 share one classifier that recognises both spellings. A line assigns when its second token is `=`, or when its first token is not a statement keyword, a unit function or a host word. omc refuses names that shadow a function (error 10) or a host word (error 16). So `nd sub nd 1`, `depth ulong 0`, `b new T N` and `r f 2` are checked like their `=` forms. The canonical B2 guard must still be written `NAME = add depth 1`.

`bounds` mode skips E1 and X1. The seeded driver `seed/profile/check.om` (it replaced `check.sh` at
#1063 head `b27482f4`; build it with the pinned compiler and run it from the omega-mv root:
`mkdir -p build/seed && seed/out/omc < seed/profile/check.om > build/seed/profile-check && chmod +x build/seed/profile-check && build/seed/profile-check`)
runs these checks and prints `PROFILE CHECK PASS` (exit 0), `PROFILE CHECK FAIL failed=N` (exit 1)
or `NOT_RUN …` (exit 3, wrong or missing omc):

- the 53 fixture, capacity and stop rows;
- 11 killed `profile.om` mutants with 11 passing controls: five B2 mutants (guard limit, leaf removal, guard structure, block identity and `=`-less assignment), plus one for each other rule;
- the profile of the `seed/authority` unit (`action`, `store`, `lock`, `dispatch`);
- the authority gates, including `dispatch-fault-gate`;
- negative controls with the pre-fix modules.

Rechecked 2026-11-10 on Radicle omega-mv main `a59a425b` (omc `6d1b1cf5…`, Linux AArch64): `check.om` printed `PROFILE CHECK FAIL failed=3` (exit 1). The 53 profile cases, the 11 killed mutants with 11 controls, the authority unit profile, all seven authority gates (each exit 0) and both pre-fix controls passed; the three failures are freshness checks, `dispatch-gate.om`, `dispatch-order-gate.om` and `dispatch-fault-gate.om` "is stale against" their `seed/authority` sources. Until omega-mv regenerates those gates, a FAIL from `check.om` at main is not by itself a profile defect: read its FAIL lines. The profile itself still gives `PROFILE-PASS` on `examples/p10_profile.om`.

The `om-profile-arm64` workflow builds and runs `check.om` weekly and on PRs. The fixes that this profile forced add the following codes:

| Code | Where | Meaning |
|---|---|---|
| 43 | `lacq` | more than 1000 tries requested |
| 40 | `ltry` | the owner pid could not be read: `lerr` is 32 (open), 33 (close) or 34 (short read). Before the fix, a live pid 32 was misread as an error. |
| 76 | `dispatch` | reconcile refused |
| 77 | `dispatch` | post-effect record write failed |
| 78 | `dispatch` | release failed |
| 79 | `dispatch` | `actlost` failed after a generation change |

What the profile does not do:

- It is not path-sensitive and not a typechecker.
- It does not check callees outside the unit.
- It makes no whole-kernel claim.

Example: `examples/p10_profile.om` passes both `omc` and the profile. On 2026-11-07, at omega-mv
#1063 heads `7ae0a1df` (profile sha256 `98c95aff…e613`), `795f5d0d` (`f4d730cb…1671`), `e6974c5d` (`2d19340a…f5f7`) and `b27482f4` (`2d19340a…f5f7`, `PROFILE-PASS` on the example), its mutants were refused:

| Mutant | Output |
|---|---|
| bound removed | `PROFILE-REFUSED:B1:15` |
| effect note removed | `PROFILE-REFUSED:X1:23` |
| result overwritten | `PROFILE-REFUSED:E1:34` |

Its output, 285, was checked with Wolfram: `Sum[k^2,{k,0,9}] -> 285`.
Rerun 2026-11-07 on Linux AArch64 with this example added: `bash examples/gate.sh` against omc
`3ad9f10f…3194` (omega-mv `f4df8239`, the pin of `gate.sh`) printed `GATE PASS examples=111 pass=111
fail=0`, exit 0. The profile runs used omega-mv `943d9555` omc `5f90edea…f6df` (`OMC_PIN` at that main).
At `b27482f4` the same gate printed the same line, and `build/seed/profile-check` printed `PROFILE CHECK PASS`, exit 0.

### Compiler limits checked at main `bf54b19fa` (2026-10-29; rechecked at `91c83438d` on 2026-10-31)

Checked with main's `seed/out/omc` (sha256 `62775d2a391cfef7cde64e387655caa9809a267093112910ec76bfa568f3712b`)
and `seed/rung4/om4.bin` (`d0da40e4…19efab`) on the Linux AArch64 host; facts 2, 3, 5 and 6 were also
reproduced with the omega MCP `run` tool (pin `e5b32567`, compiler `2c824805…029f`). Host evidence only.
The first six facts (value slots through x86 target) were rerun on 2026-10-31 with main
`91c83438d`'s omc `2aec185d…d8d5` and with the previous main omc `7a8b84fc…` (#970): the same exit
codes and diagnostics with both. The om4 cap was rechecked as stated in its entry; the 4096 cap on
user programs was not rerun. Float literals longer than about 1000000 characters are a separate,
fixed limit (section 4).

- **Value slots.** `fn alloc` ([omc.om#L2848-L2855](https://github.com/aien-dev/omega-mv/blob/bf54b19fa590e8ae925c0e80815516dbf41e7326/seed/omc/omc.om#L2848-L2855))
  fails error 12 when `npar + nslot >= 16`. There is no spilling: split the function. Fifteen
  `aN = int N` names summed in one nested `add` chain already give `omc: line 17: error 12`.
- **Loop guard.** `for i ulong k` with a name `k = ulong 1000001` compiles and exits 104 (trap 4,
  LOOP_BOUND); `k = ulong 1000000` exits 0. A literal count is unguarded: `for i ulong 2000000` exits 0.
- **Float literal mantissa.** The digits of a float literal, read without the dot, must fit in
  2^63-1 = 9223372036854775807 (Wolfram `2^63-1`). `922337203685477580.7f64` compiles;
  `92233720368547758.08f64` and `9223372036854775807.0f64` are error 8.
- **Forward calls** are allowed: `main` calling `f` defined after it compiles and exits 7.
  **Globals and texts are not:** a `global` or `text` named in a function before its definition line
  is `error 3`. Rechecked 2026-11-06 with the omega MCP pin omc `2c824805…029f` (`e5b32567`, not the section 0 compiler): `fn f` that
  does `put g 0 uchar 7`, then `global g uchar 1`, gives `omc: line 2: error 3`; the same unit with the
  `global` first compiles and exits 7; a `text` written after its first `write` use is also
  `omc: line 2: error 3`; moving the text first compiles, prints `x` and exits 0. When a unit is built by concatenating files (a library such as CUDApp
  `native/nvrm/context.om`, then the code that uses it), each file's globals and texts must sit
  above their first use in the concatenated order; functions may come in any order.
- **Hex.** OM-1 rejects `0x10` with error 6; under `om2` the same unit compiles and exits 16.
- **x86 target.** A first line exactly `target x86linux` emits an x86-64 ELF; with a leading space it
  is error 16.
- **om4 function cap: 512 functions in `omc.om` itself (contributors to the compiler).** Measured at
  main `57a4135d6` on 2026-10-31: `omc.om` has 495 `^fn ` lines (16,432 lines, sha256 `d4b4b89d…30f6`,
  the same file as at `9920aab14`) and `om4.bin` is still `d0da40e4…19efab`. `omc.om` plus 17 appended
  `fn zqN to ulong` / `ret 0` / `end` functions compiled with exit 0; plus 18 gave
  `om4: line 16484: error 14`, exit 14. So 17 entries were free then; at the current pin
  `d3d1b1bc` `omc.om` has 510 `^fn ` lines, so 2 are free (section 0). **Decision (Drake, 2026-10-31): stay
  within 512 for now (option 3).** A prototype that moves om4's table to 4096 entries is draft
  [omega-mv#1013](https://github.com/aien-dev/omega-mv/pull/1013) (`646ed1ec`, om4 `bfc1cfd1…`, omc
  bytes unchanged), **parked until after alpha**: do not merge it unless `omc.om` needs more than 512
  functions or an alpha-critical fix needs more than the free entries. If it merges, the published
  challenge pin moves in the same release as a new version (v1 = om4 `d0da40e4` at `369dbc96` stays
  checkable), `seed/challenge/run.sh` builds the new pin, and never while an outside recheck
  (DRA-58) is running. Its cubic cycle check is omega-mv#1014. Until it merges, the 512 cap below holds. Earlier
  checks: main `62d1d0d66` (2026-10-30), `4376c2112` and `91c83438d` (2026-10-31), when `omc.om` had
  512 functions and one more gave `om4: line 15953: error 14`. om4 is the seed rung that compiles `seed/omc/omc.om` into the first
  `omc` (`seed/omega-from-seed.sh`
  [#L43-L46](https://github.com/aien-dev/omega-mv/blob/62d1d0d668f897386a0e311374f8dbcc5c32dde8/seed/omega-from-seed.sh#L43-L46)).
  Its function table is 128-byte entries at `0x1840000`
  ([om4.s#L45](https://github.com/aien-dev/omega-mv/blob/62d1d0d668f897386a0e311374f8dbcc5c32dde8/seed/rung4/om4.s#L45)),
  and a new function is refused with `E_FULL` (error 14) once 512 are recorded
  ([om4.s#L768-L769](https://github.com/aien-dev/omega-mv/blob/62d1d0d668f897386a0e311374f8dbcc5c32dde8/seed/rung4/om4.s#L768-L769),
  `cmp.x.i x10 512` / `b.hs E_FULL`; [#L3073-L3075](https://github.com/aien-dev/omega-mv/blob/62d1d0d668f897386a0e311374f8dbcc5c32dde8/seed/rung4/om4.s#L3073-L3075)).
  512 entries x 128 bytes fill exactly `0x1840000..0x1850000`, where the state slots begin
  (Wolfram `IntegerString[16^^1840000 + 512*128, 16]` -> `1850000`). At `62d1d0d66` main's `omc.om` had exactly 512
  `^fn ` lines (`main` included), so it was full. Observed there (dated): om4 compiled that `omc.om` with exit 0;
  the same file plus one three-line function gave `om4: line 15625: error 14`, exit 14, and the seed
  chain stops there. Any omc change that adds a function must fold or remove another one (#875 inlines
  `dit`/`scrub` for this reason; its `omc.om` note is at L7525-L7526 in the merge commit `23678743`,
  which still has exactly 512 `^fn ` lines). On 2026-10-30
  a clean `git merge-tree` of main with draft
  [#817](https://github.com/aien-dev/omega-mv/pull/817) (head `d0d794d0`) has 532 functions and with
  draft [#832](https://github.com/aien-dev/omega-mv/pull/832) (head `707faca6`) 526, so both are
  blocked until 20 and 14 functions are folded (Wolfram `{532-512, 526-512}` -> `{20, 14}`) or the cap
  is raised. Raising the om4 cap changes a seed rung and is Drake's decision, not a contributor's.
  Check before every compiler PR: `grep -c '^fn ' seed/omc/omc.om` must print at most 512. To
  measure the headroom, append k three-line functions (`fn zqN to ulong`, `ret 0`, `end`, N unique;
  never `fN`, because `f32`/`f64` are type words) and run `seed/rung4/om4.bin < omc.om > /dev/null`.
- **Do not confuse it with omc's capacity for user programs.** Since omc `c52e986e…` (omega-mv
  `3537baad`, 2026-11-11) the omc tables that grow with the unit (names, functions, calls, trap
  sites, blocks, input, output) have no capacity of their own, while the fixed tables OMEGESE 9.6
  lists remain (IR mode's 32 functions among them): the growing tables share one arena (a fixed
  128 MiB at that compiler; since the run-time pools, observed at omega-mv `2ee0a70d`, it grows while
  the host gives it memory), and a refused arena is error 14 with an `omc-use` record (OMEGESE 9.6);
  om4 keeps its own limits. Before
  that, the compiled `omc` held 4096 functions per program
  ([omc.om#L116-L118](https://github.com/aien-dev/omega-mv/blob/62d1d0d668f897386a0e311374f8dbcc5c32dde8/seed/omc/omc.om#L116-L118),
  refusal [#L7809-L7810](https://github.com/aien-dev/omega-mv/blob/62d1d0d668f897386a0e311374f8dbcc5c32dde8/seed/omc/omc.om#L7809-L7810);
  gated by `seed/omc/gate12.sh` at that commit, 4095 helpers plus `main` accepted, 4096 plus `main`
  error 14). The "1024 functions" in omega-harness issue #9 described omc on branch
  `feat/allen-imac-competition` (`7eca2ac3f`, 2026-10-25), not om4.
- **IR-mode capacity and nested call arguments: PENDING, not on omega-mv main**
  ([omega-mv#889](https://github.com/aien-dev/omega-mv/pull/889), draft, rechecked 2026-10-30 at head
  `916a082a90e09de4df04cbeb57dadc84939954ec`, committed omc sha256
  `34768ee8f2779347c0cfa49a1b8a82b8d110b14123a7693774d4e1e435c944c6`; harness issue #142). Per that PR's
  OMEGESE diff and gate comment (author-stated, not observed here), main's omc stops an IR-mode (`ir`)
  function at 64 registers, 32 literals, 32 blocks and 256 instructions (error 14), and miscompiles a call
  nested in a later argument of another call: for `ret add2 uint 30 add2 uint 4 uint 5` it passes 4, not
  30, as `add2`'s first argument. #889 raises the
  limits to the OSC IR v1 format's own (480 registers, each distinct literal taking one; 512 blocks; 4096
  instructions; 480 names in scope; 64 open blocks; error 14 beyond) and keeps the earlier arguments.
  Observed with that omc (host only): its `seed/omc/gate-ir.sh` exited 0, with `call_nested_arg` and
  `capacity_100_literals` (100 distinct literals, 40 `if` blocks) byte-identical to the C oracle and
  accepted by checker2, and `capacity_481_literals` error 14. Main's omc `62775d2a…` gives
  `omc: line 36: error 14` for the 100-literal unit and, for `call_nested_arg`, IR bytes that differ from
  the oracle (sha256 prefix `47d5c7b0` against `09f9f859`). Until #889 merges, keep IR-mode functions
  under the old limits and bind a nested call's result to a name before passing it.

## 9. Host I/O: counts, errors, evidence

Base words ([#L476-L486](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L476-L486)): `read fd A off n`,
`write fd A off n`, `pread`/`pwrite fd A off n pos`. Native host words ([#L624-L747](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L624-L747)):
files, directories, clocks, sockets, poll, processes, arguments, environment, random.

**Scheduler words 236..240: omega-mv `ham/om-threads-4` (head `f8c8c7dc`, omc `0ed21175…`), merged on main as `9581eff5` (2026-11-10); in the example-gate pin `c106bae0`.**
`cpuset pid A off n` (236, sched_setaffinity, AArch64 122 / x86linux 203; checked byte-mask slice; long 0 or
minus errno, an empty mask -22), `cpuget pid A off n` (237, sched_getaffinity 123 / 204; long bytes copied),
`cpunow` (238, getcpu 168 / 309; long CPU number), `setprio which who prio` (239, setpriority 140 / 141; long 0
or minus errno; Linux privilege checks remain) and `getprio which who` (240, getpriority 141 / 140; the raw
kernel value 20 minus nice). Program-only: function mode error 9, contracts 30, x86efi 25. Gate:
`seed/host/affinity/sched.cases` (19 cases, one-core and nice-19 pools included). Contract:
`spec/omegese-cpu-workers.md`. Host evidence only; x86linux rows run under qemu-x86_64.

**cpufence / cpurelax: merged in [omega-mv#946](https://github.com/aien-dev/omega-mv/pull/946) as `d94617177`; in the current pin `d3d1b1bc` / omc `b4f45121` (since `91c83438`).**
Rechecked 2026-10-31 at omega-mv main `91c83438daec0bdb88bf5c077cae10f3d15d365d` (omc sha256
`2aec185d4ed6d7a6a5779ed656b4e56904742bde5551b02893fb5f73916ad8d5`).
These are operand-free statements. `cpufence` (keyword 199) is a full host CPU barrier, AArch64 `DSB SY`
and x86-64 `MFENCE`. `cpurelax` (200) is a spin-wait hint with no ordering, `YIELD` and `PAUSE`.
Unlike every other host word they compile in function mode too. An operand gives error 5, use as a
value or at top level gives error 16, use as a name gives error 5, after `ret` gives error 17, and IR
mode gives error 16. `seed/host/cpufence.sh` proves this: a fixture that exits 42 natively and under
qemu-x86_64, objdump instruction deltas, and a nop-fence mutant that is caught. These are host results
only. An omc older than `d94617177` (its parent's omc is `62775d2a…`) does not know either word: the
fixture fails with error 4 (a bare `cpufence` line read as a name waiting for `=`) and `cpurelax 1` is
error 11, so check the pin before writing them.
**Keyword ids:** #946 landed with ids 199/200. Draft [omega-mv#878](https://github.com/aien-dev/omega-mv/pull/878)
(`vfioctl`/`vfiomap`, with #890 stacked on it) is still open, PENDING, and must take ids that do not
collide; recheck `fn kw` in `seed/omc/omc.om` at the pin before quoting any id.

**pread/pwrite writability (landed via [omega-mv#904](https://github.com/aien-dev/omega-mv/pull/904), `e2662fff`).**
At omega-mv main `bf54b19f` (omc sha256 `62775d2a391cfef7cde64e387655caa9809a267093112910ec76bfa568f3712b`),
`pwrite` only reads its array, so it accepts a `text` or a `view`; `pread` writes its array, so
`pread` into a `text` or an unsized `view` is error 20, as for `read`. Observed 2026-10-30 on the
AArch64 host with main `seed/out/omc` (`omc < file`): `seed/omc/om2/s4/v-bad-pread-text.om` gives
`omc: line 5: error 20` (rc 20); `seed/omc/om2/s4/v-pwrite-text.om` compiles (rc 0) and runs with
exit 0, writing `ABC\n` to stdout. Host evidence only.

Historical note: up to omc `2c824805…` (omega-mv `e5b32567`; the installed omega MCP server still reported it on 2026-11-11) the check sat on
the wrong word: `pwrite` from a `text` was error 20 and `pread` into a `text` compiled and returned
`-EFAULT` at run time. Code written for that pin copied a text into a `new` array before `pwrite`.

**x86efi firmware boundary word `efi`, OP 11 boot-file word (in the pin: omega-mv `d3d1b1bc` / omc `b4f45121…`, merged via [omega-mv#1015](https://github.com/aien-dev/omega-mv/pull/1015); the previous pin `9920aab1` / omc `be8c5130…` refuses `target x86efi` with error 25).**
Read [omega-mv `docs/X86-EFI.md`](https://github.com/aien-dev/omega-mv/blob/main/docs/X86-EFI.md) for the full word. Under `target x86efi` it is `r = efi OP ARG A OFF N`:
OP a literal 0..13 (14 is error 25), `ulong` result, bit 63 set means an error with its code in
the low bits. OPs 0..10: info, key, stall, gop blt, time, rng, recv, tx, net up, pointer, clock;
12 general file, 13 console. OP 11 is the boot-file word of the firmware Allen's self-install
contract (first proposed in draft [omega-mv#981](https://github.com/aien-dev/omega-mv/pull/981)):
`ARG` bits 0..7 = sub-op, bits 8..15 = volume index k. Sub 0 counts the Simple-File-System volumes
and finds the one this image was loaded from, result `count | index << 8`. Sub 1 reads
`\EFI\BOOT\BOOTX64.EFI` from volume k into `A[OFF..OFF+N)` and returns the byte count. Sub 2
writes `A`'s N bytes as that file (the merged code deletes it first, unlike #981's "must already
exist") and returns the bytes written. File and root handles close on every path (source notes
above `fn xefile` in `seed/omc/omc.om` at `d3d1b1bc`; quote error codes from that source, not from #981).
omega-mv's own table marks OP 11 "shipped, NOT_RUN" at `d3d1b1bc` (only OPs 12 and 13 are
EXERCISED, EMULATED under QEMU q35 + OVMF); physical hardware NOT_RUN. Observed 2026-11-04 with
the pinned omc `b4f45121…`: `efi 11 0 a 0 0` under `target x86efi` compiles (exit 0, `MZ` image) and the
same unit with `efi 14` is `omc: line 4: error 25`; the previous pin's omc `be8c5130…` gives `line 1: error 25`.

**`peername`: bounded peer address of an existing descriptor** (merged in
[omega-mv#918](https://github.com/aien-dev/omega-mv/pull/918) as `2d848d939`, committed omc
`38748442…`; in the current pin `d3d1b1bc` / omc `b4f45121`, since `3a163bc5` / omc `24caacf4`). `peername fd A off n` is host word 224,
program mode only. It writes the connected peer's address into `A[off, off+n)` through AArch64
`getpeername` 205 (not `getsockname` 204) or x86-64 `getpeername` 52 (not 51), with the same slice and
private 32-bit length convention as `sockname`. Zero capacity is allowed, at the array end too, and
returns the full length. The result is the full address length (above `n` means truncated) or a
negative errno. An invalid slice traps 3; a read-only buffer (a view or text) is error 20. It creates
and connects no descriptor; the caller owns the descriptor's lifetime. The peer is the transport
endpoint, not an authenticated user; forwarding headers gain no authority from it. Observed
2026-10-31 (host only) with `seed/host/tests/peername.om` at `3a163bc5e`: omc `24caacf4…` compiles it
and the run prints `PASS native peername: accepted peer, truncation, empty slices, errno and bounds`,
exit 0; its mutant arguments 1, 2 and 3 each exit 103; prefixed with `target x86linux` it gives the
same PASS line and exits under `qemu-x86_64` 8.2.2 (EMULATED, not native x86). The earlier pin
`2aec185d…` gives `omc: line 24: error 3` for that file, and compiles `peername = int 1` as a name
(at `24caacf4` that is `omc: line 2: error 16`). Rerun 2026-10-31 at `9920aab14` with omc
`be8c5130…` (host only): the same PASS line with exit 0, mutant arguments 1, 2 and 3 each exit 103,
the `target x86linux` build gives the same PASS line with exit 0 under `qemu-x86_64` 8.2.2 (EMULATED),
and `peername = int 1` as a one-line unit is `omc: line 1: error 16`. This supersedes the pending
candidate notes of harness draft #108 (candidate omc `4ef67f18`/`6a2916cd`).

**`execenv` ([omega-mv#1074](https://github.com/aien-dev/omega-mv/pull/1074), merged on Radicle main `6efc4572`
2026-11-07, omc `cfd96b48…`; the language-reference omc `3ad9f10f…` refuses it with error 3).** `r = execenv A off n B off m` (keyword 233) is `execprog A off n`
with a private environment: the child's environment is exactly packet B, packed like argv (u16 count
1..64, nonempty u16-length `NAME=VALUE` records, 2..4096 bytes, no zero byte, no trailing bytes). Both
packets are checked (trap 3, exit 103) before descriptors 3 and up close; it returns only on failure,
with a negative errno; function mode is error 9 and a contract is error 30; AArch64 and x86linux.
`examples/execenv.om` re-executes `/proc/self/exe` with the one record `GREETING=hi` while the parent
runs with `FOO=bar`; the child prints only `GREETING=hi` (gate `GATE PASS examples=111` at `cfd96b48`).

**`execpure` and descriptor closing in `execprog`** (merged in
[omega-mv#970](https://github.com/aien-dev/omega-mv/pull/970) as `1db941627`; in the current pin
`d3d1b1bc` / omc `b4f45121`; observed below with the then pin `91c83438` / omc `2aec185d`). `execpure A off n` is host word 198
(AArch64 only; `target x86linux` is error 25): it decodes the packet as `execprog` does, pins the
executable as descriptor 3, applies a fixed strict stdio profile (Landlock execute/read beneath that file,
no-new-privs, seven `prlimit64` ceilings, a seccomp filter allowing only `read` on 0, `write` on 1 and 2,
`exit`, `exit_group` and `execveat` on 3) and calls `execveat(AT_EMPTY_PATH)`. It returns only on failure,
with the first failing step's negative errno, and has no weaker fallback. `execprog` also changes: it now
closes every descriptor at or above 3 with `close_range(3, UINT_MAX, CLOSE_RANGE_UNSHARE)` before exec,
so a child no longer inherits them. Observed 2026-10-31 with omc `2aec185d` (host only): the
`seed/qualification/security673/pure-launch.om` fixture launching a static omc program that exits 7 gave
exit 7; launching `/nonexistent/x` printed `PURE_LAUNCH_REFUSED` and exited 2 (ENOENT); a child that reads
descriptor 3 got EPERM (exit 1) under `execpure`, and EBADF (exit 9) under `execprog` with the parent's
descriptor 3 open. The omc of `1db941627^` (`0243e4aff`, sha256 `1578b357…`) refuses `execpure` with
error 3, and its `execprog` child read the inherited descriptor 3 (exit 50). Older pins, including the
omc `2c824805…` (the installed MCP server's compiler, observed 2026-11-11), lack both; the language-reference omc `3ad9f10f…` and the example-gate `f4fa7951…` have both.

- Types: `fd`, flags, modes, pids are `int`; offsets, counts, capacities `ulong`; file positions and
  intervals `long`; buffers are `uchar` arrays. Every result is `long`.
- A result is a **count or minus the Linux errno**. `read` may return fewer bytes than asked, 0 at
  end of input, or a negative error; `write` may write fewer bytes. Loop until done, and handle
  `k < 0` and `k == 0` separately. Do not copy `seed/rung4/tests/bytecopy.om`'s loop as error
  handling: it ends silently on a negative result.
- Slices are checked before the kernel call: `n <= len A` and `off <= len A - n`, else trap 3. `off`
  does not wrap (`t_write_wrap.om`).
- Count conventions differ per word and are part of the contract: `cwd` includes the trailing zero;
  `readlnk` has none and a result equal to capacity may be truncated; `sockname` may return more
  than capacity; `argread`/`envread` return -105 on short capacity without touching the buffer.
- `send` adds `MSG_NOSIGNAL`; `write` does not, so writing to a closed pipe follows ordinary Linux
  SIGPIPE behaviour [INFERENCE from Linux semantics; not gated here].
- These words carry the process's permissions; they are not a sandbox. Linux ARM64 is the only
  qualified host ([#L739-L743](https://github.com/aien-dev/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md#L739-L743)).
- Merged: `seed/effects` ([omega-mv #820](https://github.com/aien-dev/omega-mv/pull/820), train r1,
  main squash `f56a372a`, 2026-10-30) lists the host words a unit uses with their Linux syscalls,
  checks that the omc binary issues no others, and emits a seccomp filter for `bwrap --seccomp`
  (`effects src|elf|verify|bpf|table`, `seed/effects/README.md`). It works at syscall granularity
  only and gives no filesystem isolation. **Its own qualification passes again at Radicle omega-mv
  main `27f20002`** (fast-forward from `da8b7e66` on 2026-11-07, branch
  `seed/effects-keyword-closure`; the compiler is unchanged, `seed/out/omc` `cfd96b48…` = `OMC_PIN`):
  `sh seed/effects/check.sh` (with no `OMC` set in the environment; the script uses `$OMC` when set
  and returns NOT_RUN exit 3 for any compiler but the `OMC_PIN` of `om/units.sh`) printed
  `SEMANTIC EFFECTS PASS checks=50`, exit 0 (`closure: 89 host keywords == table`,
  `probe parity: 91 words`, 68 corpus programs verified), tool mutants still killed. That merge adds
  rows `eventfd fd 19`, `vfioctl device 29`, `vfioirq device 29`, `vfiomap device 222` and
  `vfiomapw device 222`, and treats `fma` like `cpufence`/`cpurelax` (no syscall, so no row; the
  no-syscall probe compiles an `fma` and requires only exit). Dropping the `vfioirq` row fails
  closure naming `vfioirq`. Before it, main `da8b7e66` printed `SEMANTIC EFFECTS FAIL failed=2
  checks=50`, exit 1: keywords 227-232 of `seed/omc/genkw.awk` (`fma`, `vfioctl`, `vfiomap`,
  `vfiomapw`, `eventfd`, `vfioirq`) had no rows, and `seed/host/tests/eventfd.om`, `vfioirq.om`
  (`undeclared=19,29`), `irqnovfio.om` and `vfio.om` (`undeclared=29`) failed `verify`; any
  `effects` manifest from an omega-mv tree where this check fails is not evidence that a unit's
  syscall set is complete. The earlier closure fix,
  [omega-mv #1023](https://github.com/aien-dev/omega-mv/pull/1023), is merged (`31afb0e3`). The check
  gates each row's syscalls, not its class: changing `eventfd fd 19` to `eventfd device 19` still
  passes, so a row's class is a review claim. A new host word needs its effects row in the same change.
- Evidence for any host claim: compiler sha256, source sha256, output binary sha256, exact command,
  exit status, and the observed bytes. A program that ignores a negative result is not evidence.
- Measured 2026-10-25 while building a disk image with the seed compiler `seed/out/omc` sha256
  `c99eda2465036c0637a444689a65dd7fc736e4fa8a8b4cf3456b0ce1b57f8996` (omega branch
  `feat/allen-imac-competition` `c3fb79697`, off main `55f9b0af`). Except where noted, these are NOT
  re-measured at the current pin (omc `2c824805…`). The failures that cost the most wasted compiles:
  - `fopen` returns `long`, but `read`, `write`, `fclose`, `fsync`, `fseek`, `ftrunc` and `fchmod`
    take `fd` as `int`: `read int fi A 0 n`. `fseek`'s offset and `ftrunc`'s length are `long`, so a
    `ulong` constant must be converted explicitly (`ftrunc int fo long IMGLN`); a plain `ulong`
    value there is error 7, not a quiet narrowing.
  - There are no implicit conversions in any argument position: mixing a `ulong` value with a
    `uchar` array element (`xor c get A i`) is error 7 until you write `xor c ulong get A i`
    (reproduced at omc `2c824805…`: `d = xor c get A 0` is error 7, `xor c ulong get A 0` compiles).
  - Host words and `global` need program mode: without `fn main` the unit compiles in function mode
    and every host word is error 9 with an empty output file, which reads like a broken pin. (Pending
    exception for nine file/identity words in OM-2 units: section 2, omega-mv#1008. Observed
    2026-11-04: `om2` / `export fn f to long` / `r = geteuid` gives `omc: line 3: error 9` with
    omc `be8c5130…` and `b4f45121…`, and compiles with the #1008 omc `c000ec02…` at `2992a68b`.)
- **Owned DMA-window integration: PENDING, not the main compiler or a kernel driver.**
  Depends on the VFIO words described below ("VFIO device words", added by
  [guide #79](https://github.com/aien-dev/omega-harness/pull/79), merged `d3d6738`; the words stay PENDING), compiler
  [omega-mv#890](https://github.com/aien-dev/omega-mv/pull/890) stacked on #878, exact source
  `397e67040fb74853c6814097fe02ae4e1ebd6f66`, omc sha256
  `bcfa582892afca8f65e551fe56867d918d86e84540c7381be8fa9ef18d0cf0f6`.
  Driver source
  [`c69470f5`](https://github.com/aien-dev/omega-gpu-driver/blob/c69470f5fac6fe603a45b2c4af0c79eea3409ec6/chan/gmmu.om)
  distinguishes simulator `mmwinit` (`mmwin`) from `mmwalloc` (owned shared anonymous handle).
  CPU accesses use handle+offset; IOVA, informational CPU base and GPU VA remain separate.
  `mmwdmap(epoch, fd)` maps the whole owned extent; `mmwpublish(epoch)` must precede any externally
  visible DMA reference. Epoch/handle/length/IOVA/container identity stays fixed for that lifetime.
  Rebuild MAP_DMA requests after every call: the compiler overwrites vaddr even on ioctl error.
  An unpublished DMA-mapped extent closes only after UNMAP_DMA returns its exact original length,
  then successful `mapdrop`; a never-mapped OWN extent drops directly. Only EBADF is proven no-target;
  uncertain mapping errors,
  failed/partial/unexpected unmaps and drop failures retain backing. Published or quarantined backing
  cannot be reset/reused/dropped: TLB invalidation or a simulator idle is not a documented DMA-idle
  proof, and no GB10 reclaim-proof API exists here. The single owner must retain process/container
  lifetime (no fork, fd close/reuse or restart); the latch is process-local, not crash-safe containment.
  `tests/dma_host.sh`: EXERCISED anonymous memory, real invalid-fd refusal/retry, 23 explicit host
  replay/boundary cases and 11 compiling negative-control mutants. Simulator parity remains 391
  byte-identical C-reference lines. This is Linux userspace VFIO, not a Linux kernel module;
  hardware/DMA/kernel execution NOT_RUN. It neither opens a VFIO device nor grants authorization.
- **VFIO device words: PENDING, not on `main`.** Draft
  [omega-mv#878](https://github.com/aien-dev/omega-mv/pull/878), rechecked 2026-10-30 at head
  `019108d5cbaae12bdad818741b6a97ac8572501b` (committed omc sha256
  `d5d7d1029bf1b7011570d346e320bc793a0f3ee3c227033f7f8d2bbc292c4054`, self-rebuild byte-identical), adds
  keyword ids 178/179 ([MAPPING.md#L18-L19](https://github.com/aien-dev/omega-mv/blob/019108d5cbaae12bdad818741b6a97ac8572501b/seed/host/MAPPING.md#L18-L19),
  allowlist [#L66](https://github.com/aien-dev/omega-mv/blob/019108d5cbaae12bdad818741b6a97ac8572501b/seed/host/MAPPING.md#L66)):
  `vfioctl fd req A off n -> long` takes only a **literal** request from the allowlist at its exact
  `n` (GET_API_VERSION 15204/0, CHECK_EXTENSION 15205/4, SET_IOMMU 15206/4 value 3 only,
  GROUP_GET_STATUS 15207/8, GROUP_SET_CONTAINER 15208/4, GROUP_GET_DEVICE_FD 15210 nonempty name
  without zero bytes, DEVICE_GET_INFO 15211/24, DEVICE_GET_REGION_INFO 15212/32), writes
  `argsz = n` when `n >= 8`, returns the result or -errno. A non-literal or unlisted request
  (including DEVICE_RESET 15215) is compile error 9; wrong sizes or values trap 103 at run time.
  Both words are AArch64 only: under `target x86linux` either one is error 25
  ([#L85-L86](https://github.com/aien-dev/omega-mv/blob/019108d5cbaae12bdad818741b6a97ac8572501b/seed/host/MAPPING.md#L85-L86)).
  Observed with that omc on Linux AArch64: `r = vfioctl neg int 1 uint 15207 a 0 8` returned -9
  (EBADF, run exit 0 in a program checking it); `uint 15215` and a request held in a name are
  error 9; a count held in a name compiled and trapped 103 at run time; the x86 form is error 25;
  the PR's `seed/host/tests/vfio.om` exits 0 and `vfiocheck.om` prints
  `PASS 15 VFIO compiler refusals`. Main's omc `62775d2a…` does not know the words (error 3); nor
  does the guide-pin omc `be8c5130…` or main `d3d1b1bc7`'s omc `b4f45121…` (rechecked 2026-11-04:
  `r = vfioctl neg int 1 uint 15207 a 0 8` is `omc: line 3: error 3` on both).
  Not calling DEVICE_RESET does not avoid a reset: Linux vfio-pci FLRs on device open when a reset
  method is enabled and calls `pci_reset_bus` (SBR) on release even with `reset_method` empty.
  `vfiomap fd A off 32 -> handle` maps one `vfio_region_info` read-only and shared, exactly its size
  at its offset; flags must include READ and MMAP. Read with `mapget`, release with `mapdrop`;
  `mapset` through it traps. Exercised on host fixtures and in QEMU against real `vfio-pci`
  ([omega-gpu-driver qemu/w0-edu.log](https://github.com/aien-dev/omega-gpu-driver/blob/main/qemu/w0-edu.log)); not qualified on GB10.
- **Keyword-id conflict, PENDING:** [omega-mv#946](https://github.com/aien-dev/omega-mv/pull/946)
  (`cpufence`/`cpurelax`) merged as `d9461717` (2026-10-31) with ids 199/200, so it no longer
  collides. Main `d3d1b1bc7` (#1015, 2026-11-04 recheck) now returns 178 for `efi`, a keyword only
  under `target x86efi` (`fn kw` in `seed/omc/omc.om`), while #878 (head `019108d5`, open draft,
  conflicting with main) still returns 178/179 for `vfioctl`/`vfiomap`. #878 must renumber and
  reseed when it is brought up to main, so the ids above can still change; recheck `fn kw` at the
  merge commit before quoting them.
- **VFIO DMA and writable BAR: PENDING, stacked on #878.** Draft
  [omega-mv#890](https://github.com/aien-dev/omega-mv/pull/890) (base branch `feat/vfio-device-calls`;
  rechecked 2026-10-30 at head `f850c52622577eedcb65af3e1af09ab568101e7a`, which contains #878's head;
  committed omc sha256 `fe6e986596f5d22fcfce2bd66006608f49a8f9a28c555066569350aedd3c408b`, self-rebuild byte-identical) adds keyword id 180
  `vfiomapw fd A off 32 -> handle`: as `vfiomap`, but the
  region flags must include READ, WRITE and MMAP and the map is shared read/write, so `mapget`/`mapset`
  drive registers (one aligned access each, DSB SY on both sides)
  ([MAPPING.md#L20](https://github.com/aien-dev/omega-mv/blob/f850c52622577eedcb65af3e1af09ab568101e7a/seed/host/MAPPING.md#L20)).
  It also allows IOMMU_MAP_DMA 15217/32 and IOMMU_UNMAP_DMA 15218/24 in `vfioctl`
  ([#L84-L99](https://github.com/aien-dev/omega-mv/blob/f850c52622577eedcb65af3e1af09ab568101e7a/seed/host/MAPPING.md#L84-L99)):
  Omega code never supplies an address. Write a mapping handle into bytes 8..15 and the IOVA into
  16..23; the compiler checks the handle like `mapget`, requires a read/write mapping and flags exactly
  3, then stores the mapping's own base and whole length; any failed check traps 3 (exit 103).
  UNMAP_DMA requires flags 0. Unmap before `mapdrop`: a dropped mapping that is still DMA-mapped
  stays pinned until the container closes. All three VFIO words are error 25 under `target x86linux`
  ([#L104-L105](https://github.com/aien-dev/omega-mv/blob/f850c52622577eedcb65af3e1af09ab568101e7a/seed/host/MAPPING.md#L104-L105)).
  Observed with that omc: MAP_DMA on a zeroed span (no live handle) trapped 103; UNMAP_DMA on fd -1
  returned -9; `vfiomapw` under x86 is error 25; the PR's `vfio.om` exits 0 and `vfiocheck.om` prints
  `PASS 19 VFIO compiler refusals`. #878's omc refuses 15217 (error 9) and does not know `vfiomapw`
  (error 3). Exercised on host fixtures only.
