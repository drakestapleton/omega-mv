# Omega Harness: Experiments & Migration History (2026-10-28 to 2026-11-11)

## NL1R host-only experiment boundaries (2026-10-28)

The training experiment belongs to `aien-dev/aien-train`; independent
evaluation belongs to `aien-dev/benchmarks-mv`, not the producer. Follow
[train #39](https://github.com/aien-dev/aien-train/issues/39) and capacity
[draft #40](https://github.com/aien-dev/aien-train/pull/40), final evidence
commit `9061d3b75251d37961268666ab449c5c1a3487cb`, with producer source frozen
at `fed670ae6a7aceabe2ea7db7481e910c8e331b62` before learning.
This is a new diagnostic; the original negative experiment stays unchanged.

Use the exact seeded compiler from omega-mv
`1fe5976d398646b17acabbf6d9dfae96b017e439`, binary SHA256
`d6290c7663c2b4bafb59eb3fdf812476e977f4c144def71095c6248ef9b96b84`.
The replay commands and actual control/mutant receipts are in
`native/neuralese/nl1r/README.md` and its `evidence/` directory at that
capacity commit; no new guide example or compiler pin replaces those receipts.

Capacity is not learning. The recorded Wolfram oracle bounds the original
three-dimensional affine decoder with four output thresholds at 15 strict
patterns; it does not prove that the observed 14/16 is optimal. Constructive
four-coordinate and nonlinear witnesses recover all 16 patterns, but are
not learned checkpoints. Across frozen seeds 17/29/43, random fullfit
accepted-correct counts are 14/14/14 for original affine3, 16/16/16 for
affine4, and 14/15/14 for nonlinear3. Parity heldout counts out of eight
are respectively 5/5/6, 7/8/8 and 5/6/6. Both correlated heldout splits
give every learned arm 0/8; the direct byte baseline gives 8/8.
These are filed measurements in `evidence/public-metrics.json`, not a
general compositionality or optimization guarantee.

The separate task-conditioned experiment freezes source/configuration at
`1bae5bda767c9024c1408ae866c7993eb3d7deb0`, under
`native/neuralese/nl1r-task/`. The sender observes four evidence bits and
the shared task. The receiver gets actual carrier bytes and shared task;
only the declared side-information task additionally receives the first
two original bits. IDs are evaluation labels, not receiver input.
Fixed, dense and factorized carriers each serialize one actual byte;
full evidence uses four ASCII bytes and receiver-only uses no payload.
Dense and factorized share one trained checkpoint and are inference-channel
ablations, not independently trained discrete communication models.

The frozen independent preregistration is benchmarks
`c8aefbc6cf72ea2ca47fe4308bd867cb1a55e86c`, manifest SHA256
`2fe5c72edbfe24df38f70b72275bb008ac71779e66455501662ca8e7d911751c`.
Independent hidden custody and final task results must be reported from
the judge's own receipt, never inferred from producer exit status.
Charge payload, context, checkpoint/codebook, schema, code, metadata,
logs, training and verification costs separately. Quantization spacing is
not a serialized-byte budget. Report wrong acceptance, abstention and
heldout regret as well as successful reconstruction.

The NL4 boundary adapter was source-frozen at train
`18b3d08cdf383033e2c8d674a37325d11f010fc4` (draft
[aien-train#41](https://github.com/aien-dev/aien-train/pull/41)) before
custody opened. `boundary.om` (sha256 `731b682f…aa320ba`) composes the
unchanged NL4 prefix and units and adds no codec, validator or executor.
Every two-bit chunk goes through `lpvalid`, `nlproposal` and `nlmatch`
before any `nlexec` runs. Build it from stdin (`omc < boundary.om > bin`):
a file argument gives error 16. With omc `d6290c76…` the binary is
`a20add32…2d63f`. Errors 7, 9, 12 and 19 from the failed attempts are
kept in `evidence/`. The judge (benchmarks-mv
[#59](https://github.com/aien-dev/benchmarks-mv/pull/59) at
`463123e6aeb77b0ec269f479941310921e6521ff`, `evidence/FINAL-REPORT.md`)
rebuilt it byte-identically and replayed all 9360 original task decisions
with exact stdout, stderr, status and frame match. Of those, 3371 were
accepted, 2243 mismatches refused and 3746 abstentions or omissions
refused. Hidden reveal matched custody commitment `39ce89ee…2772` and all
seven hashes from `8a78e38`. Withheld accepted-correct counts out of 8:
capacity historical 4, four-coordinate 5, learned nonlinear 0, fixed
direct byte 8; task dense/binary reconstruction 4/4, parity 2/4,
receiver side information 4/8. Fixed byte and full evidence score 8/8
on every task, and receiver-only parity scores 4/8, which is chance. No
learned communication or economic advantage over the fixed code is
established.

A task carrier grants no execution authority. NL4 separately verifies its
full typed envelope against independent trusted references. Production
capability/reservation binding, authorized external execution, GPU/device
qualification, live serving and deployment remain **NOT_RUN**. Host
synthetic evidence cannot establish production or economic improvement.


**Local Mac model experiment, 2026-11-06 (branches, not merged):**
[aien-train `70d048c`](https://github.com/aien-dev/aien-train/tree/70d048c0e1e36150d0ad2998fef992c129914551/tools/omegallm-ui)
adds a temporary C++ llama UI adapter. Its model inference runs in Omega, but
that does not make the host HTTP/process/socket implementation Omega.
The documented successor is an Omega macOS HTTP/JSON and process/socket
runtime; a compiler PR for that successor is absent. Therefore this is
**incomplete language migration**, not an exception that other work may copy
and not full harness compliance. The existing scalar Mach-O bridge does not
establish macOS host-word support. Positive runtime receipts below do not close
this language gap.

- First-party implementation belongs in `.om`. Existing C, Rust and shell are unfinished migration, not permission to add more foreign code. Never pass off a foreign implementation as generated code, vendor code, glue or an `.om` file.
- When the language lacks something, build it (Drake's standing rule, 2026-10-26: "If .om doesn't have a feature, you need to make that feature"). Land it on omega-mv main (`https://interplane.io/projects/omega-mv/repo.git`) with a receipt (section 6), coordinated with whoever owns the compiler lane, carrying the word or facility, its error code, gates with a negative control, parity against an independent oracle, and the guide update. Do not invent a word you have not implemented, and do not route around the gap with host code. Host code is a last resort only, recorded with its Omega successor and the omega-mv change that will replace it. A gap that needs a decision Drake has not made (for example heap or imports, omega-mv #793 and #795, frozen GitHub numbers kept as history) is put to him rather than built around.
- Seeded Omegese, compiled by `seed/out/omc`, is the forward language. The historical console syntax in `spec/omega-language-v0.md` and the C compiler checks are different things. As of omega-mv main `55f9b0af47de70a3d06357985cf99ae3e45c016f` (2026-10-25), the seeded compiler and its host and device words are on main. Any source saying they exist only on candidate branches is stale.
- Do not promote design ambitions into supported syntax. Check the keyword table, typing and lowering, and the fixtures of the compiler you will actually run. Compiler limits are implementation limits at a pin, not permanent properties of Omega.
- Optimize for verified programs produced per unit of inference cost on held-out tasks (first-attempt correctness, successful compilation, verified behavior, completion time, and total compute cost). Tokenization is not a language rule: fitting vocabulary to single tokens under a specific tokenizer is an empirical cost measurement, not a binding language constraint.
  The token benchmark entry point is
  `sh bench/inference_cost/driver.sh --run-model --endpoint "$AUTHORIZED_ENDPOINT" --model "$MODEL_ID" --langs om,c,py,rs --arms plain,feedback --attempts 3`.
  It never starts a server. Use only an explicitly authorized endpoint; this guide
  update did not contact a model (real token measurements: NOT_RUN).
  Observed negative control at the section 3 candidate pin:
  `sh bench/inference_cost/driver.sh --run-model --model example --langs om,c,py,rs --arms plain,feedback --attempts 3`
  exited 3 and printed exactly:
  ```text
  NOT_RUN: no --endpoint given; no model was contacted
  ```
- Reuse the existing unit composition, error handling, buffer layouts and build patterns. Make bounds, types, ownership, effects and wire encodings explicit. Keep authorization and refusal paths working, not just the happy-path bytes.
- Migrate the actual consumers before deleting a replaced implementation. Preserve history and immutable evidence. Matching a recorded hash does not prove parity with the current foreign reference; where the contract calls for it, run an independently built oracle.
- Route by the ownership rule (Drake's forwarded omega-bridge assessment, 2026-10-27; ADR 0042, Accepted by Drake 2026-10-30, merged as [aien-architecture-mv#342](https://github.com/aien-dev/aien-architecture-mv/pull/342) `6b924d4f8e`): **Omega owns computation, CUDApp owns GPU execution, Omega Bridge owns compatibility.** Language, compiler, compiler pin, semantics and kernel contracts go to omega-mv. Encoders, GPU code generation, cubin writing, disassembly, the driver client, submission and the GPU runtime go to `aien-dev/CUDApp`, even where omega-mv still carries a copy (CUDApp#106, #107, #108, #10, all open). Conversion, bindings, framework attachments and GPU artifact negotiation go to omega-bridge, which never encodes, launches or ships a compiler. A new copy of another repository's owned code needs an ADR amendment first.
- Existing code stays where it is (Drake, 2026-10-27: "keep the repos we've got, but then we make new repos that are connected to the bigger repos"). Do not move, split or rewrite code already in omega-mv, CUDApp, omega-bridge or aienos.com; the copies above stay until Drake decides otherwise. A new standalone server, kit, bench, library or app gets its own Radicle repository (check the hive Radicle registry `RIDS.md` and `synapse-map where` for near-duplicates first; the publishing lane creates it, lanes never create GitHub repositories) that pins its parent by tag or sha and is linked both ways: its README names the parent, and the parent README lists it on a "Connected repos" line. One tool, one job: stdin or files in, plain text or JSONL on stdout, diagnostics on stderr, meaningful exit codes. omega-mv takes only language, compiler and gate changes; aienos.com only the page that consumes a component.
- Conversion between Omega and other languages is not this skill's job. Route it to `aien-dev/omega-bridge`, which implements checked conversion for a declared subset and refuses universal conversion. An MCP wrapper is optional tooling and does not widen what the bridge can convert. A native binding counts as working for a language only when its caller was built and executed by the bridge's native-call runner (section 3); a binding that was generated but never called is IMPLEMENTED, not EXERCISED.
  Bridge ABI2 rollup [PR #15](https://github.com/aien-dev/omega-bridge/pull/15) merged at
  `826cb8aee4a09b65cc1b2e295b1dc9e50e155253` (2026-10-28), preserving its later main
  native-caller gates. Private-linkage [PR #32](https://github.com/aien-dev/omega-bridge/pull/32)
  merged at `31ce3886d7966c27f8208922e27fc79ed76b39c6`: all private ABI1/ABI2 assembly
  runtime, code and entry labels are local, matching static C helpers and hosted per-TU/TLS
  state. Independently generated translation units link without helper collisions; public
  `omega_`/`omega2_` exports and compiler bytes are unchanged. Its private-symbol regression
  checks independent units, trap recovery, concurrent callers, local `nm` bindings and a
  `.globl ombr_enter` link-failure mutant.
  Freestanding [PR #33](https://github.com/aien-dev/omega-bridge/pull/33) merged at
  `37bf93d158e2e4fd7a3c6a1b9a47b569195a2a66`. It adds generator
  output `freest` and `tools/native --freestanding OUTDIR unit.om...`: generated C/header/object,
  same scalar status ABI, caller-owned stack and no pthread, mmap, heap, TLS or mutable runtime
  state. Whole-source validation includes unused helpers and conservatively refuses arrays,
  globals, text, host effects, OM2 and types outside its declared integer/bool scalar subset.
  Traps return status without writing the result; nested and concurrent calls remain isolated.
  PENDING [omega-bridge#45](https://github.com/aien-dev/omega-bridge/pull/45) (draft, head
  `72d6dbc`, not merged): it lifts the OM2 refusal. OM-2 units get output `freest` plus `fapic`
  (`omega_api_decl.h` and `omega_api_defs.{c,o}`, whose wrappers `__builtin_trap()` on a nonzero
  status instead of calling `abort()`) on AArch64 and on `--target x86linux`. Verification is
  HOST_TESTED on AArch64 (`tests/native/test_freestanding_om2.py` from `tests/native/v2/run.sh`)
  and EMULATED on x86 under QEMU 10.0.14 (suite step `freestanding_om2_x86`, 345 PASS); native
  x86 is NOT_RUN. Until #45 merges, main still refuses OM2 here.
  The undefined-import gate permits only the GPU_FS_LINK libc-string allowlist; failed symbol
  extraction/filtering refuses installation. One private input snapshot supplies profile,
  compilation, framing and identity. Tests exercise the pthread-import mutant, failed/missing
  inspectors and a deterministic source swap whose original-reread mutant admits mismatched code.
  Framed source/code must still match the pinned compiler: this is not an arbitrary-bytecode sandbox.
  Current bridge main source pin, including bounded-capacity
  [PR #35](https://github.com/aien-dev/omega-bridge/pull/35) and ABI-v2 verdict
  [PR #34](https://github.com/aien-dev/omega-bridge/pull/34), is
  `0c4cb9ff980af278890b231b994eaede4dc7621c` (2026-10-28; native.om SHA256 unchanged:
  `d3cfe0561696aad92164ddf11340522645cf6daf7af238835c3d3c61ecdef656`).
  Fixed pools hold 4194304 input bytes (accepted input strictly smaller) and 16777216 output
  bytes; exhaustion exits 106 before output. Compiler/per-unit limits are unchanged.
  Historical host evidence with configured language-toolchain PATH: all seven native callers,
  build-failure controls and ABI2 suite passed; private/freestanding controls and a compiler-matched
  16-unit frame beyond both old pool sizes
  passed, while old-bound mutants and both current-overflow probes refused. The independent
  31-root consumer frame emitted and C-compiled with both pinned compilers; those 31 consumer
  functions were not executed by this qualification. Evidence is under
  `evidence/native-{private-symbols,freestanding,capacity}/`. Capacity's
  `coverage-correction.log` preserves and corrects an earlier overclaim; use
  `native-boundaries.log` and `qualification-boundaries.json` for current boundary coverage.
  Remote CodeQL checks are analysis, not functional execution. This is MERGED and HOST EXERCISED,
  not deployed or GPU-qualified.
  A separate ordinary-process-PATH replay at `0c4cb9ff` built and executed C, BTI-C, C++, Python,
  Rust2021 and Rust2024 successfully, but neither Zig nor Go was discoverable on that PATH.
  Both full runners returned exit 1: `NATIVE-CALL NOT_RUN (not run: zig go)` and
  `NATIVE-V2 NOT_RUN (not run: zig go)`. This does not retract the historical configured-PATH
  Zig/Go executions: their logs have individual successful caller lines, not merely aggregate PASS.
  Java, Swift and Node/JavaScript are not callers in these suites. See the
  [coverage clarification and replay receipt hashes](https://github.com/aien-dev/omega-bridge/pull/34#issuecomment-6473079219).
- **PENDING (draft [omega-bridge #56](https://github.com/aien-dev/omega-bridge/pull/56), not merged; results below at head `bc11b30`, head `f9f1f7cf` on 2026-11-05):** the additive seeded C frontend (`tools/bridge-seeded c`, omc `2c824805…029f`) lowers internal `f32`/`f64` scalars, unsuffixed float constants (table of 1024; a suffixed or integer literal is error 16, more than 19 significant digits or overflow to infinity error 8, as in omc), float `add sub mul div neg fabs`, compares, int<->float and f32<->f64 conversions and same-width bitcasts, bit-for-bit with omc's AArch64 output. Baseline `tools/bridge`, Python and public float parameters/arrays still refuse floats. omc decimal conversion is not always correctly rounded ([omega-mv #1024](https://github.com/aien-dev/omega-mv/issues/1024)); the bridge reproduces omc's bits. EXERCISED host plus x86-64 EMULATED (`tests/seeded_float.py`, and CUDApp#147 `mathlibs_ir.om` across 89 cases with identical native/C/x86 bytes); physical x86 and chip NOT_RUN. Until #56 merges, bridge main refuses all floats.
- **Host words in bridged units: bridge side MERGED, compiler side PENDING.** [omega-bridge#54](https://github.com/aien-dev/omega-bridge/pull/54) (merged 2026-11-05 as `d1124611`, head `2518f9f7`; first reviewed 2026-10-31 at `c7f432cd93dc728a8c699b2787cd9a9513a7f84f`) adds `tools/native --host`, built on draft [omega-mv#1008](https://github.com/aien-dev/omega-mv/pull/1008) (a pin mover; tested at `78fa7ec3` with omc sha256 `3988c31f9697a01f1436b7a75f6c956b37bc5301155b3ec8ca1b06b92118f7c4`, the compiler bridge `docs/NATIVE-ABI.md` still names; open draft head `2992a68b` with omc `c000ec02…b911` on 2026-11-05; contract in the PROPOSED `spec/omegese-om3.md` section 1, because OM-2 is frozen). With it an OM-2 function unit may call nine host words, `fclose fopen fstat stat getuid geteuid getgid getegid lstat`, and a Rust/C/... caller runs that unit in-process. Without `--host` any host word in the unit is refused (110, nothing installed); with it every other host word, any host word in an OM-1 unit, `--target x86linux` and `--freestanding` stay refused. The words used are named in the identity (` host=...`). These words are no sandbox: they run with the caller's credentials and descriptors, a trap between `fopen` and `fclose` leaks the descriptor, and out buffers (e.g. a returned secret) stay on the Omega stack until the next call. First consumer: [open-humanity#54](https://github.com/aien-dev/open-humanity/pull/54) (merged `41299541`) (`crates/oh-infer/om/tkcheck.om`, pins in `om/PIN`, `om/regen.sh --check`), which replaced a `libc` token-file check on Drake's request. Bridge main has `--host`, but until #1008 merges and is pinned, main's omc (`b4f45121…`) still refuses every host word in a function unit (error 9), so a `--host` unit needs the #1008 compiler; do not cite it as main compiler behavior.
- MERGED: the additive portable frontend [omega-bridge #36](https://github.com/aien-dev/omega-bridge/pull/36),
  head `3dc4a00e9966770cce58bdedb401c3b3932c35ee`, merge
  `2ed42c3818e72da321c3218d22d7662be607633c` (2026-11-01). It is separate from the
  native-call qualification above. `tools/bridge-seeded c|python|h` requires the exact
  omega-mv `e5b32567` compiler SHA256
  `2c82480596bbdc50cda9626866209ef662d5834f278f839ff4ce0250c495029f`.
  It checks one source snapshot before emitting portable checked C, Python or the final
  function's C declaration after validating all bodies. It adds bounded numeric constants,
  six parameters, 512 functions, long function names, larger fixed view/edit shapes,
  explicit view/edit call prefixes, loop break and seeded-C continue. Seeded C supports
  internal binary32 literals, bitcasts, fabs, multiply and ordered le for canonical quant
  roots. Public float ABI, float arrays, numeric float casts and other float operators
  remain refused; baseline/Python float inputs are unchanged refusals. It neither imports
  arbitrary C/Python nor replaces baseline `191b776e`, `tools/bridge` or `tools/test.sh`.
  Integer `bitcast` remains refused by seeded C at bridge main
  `29d9cff72676bcef41a067bdcf4d8b0711042bcd`, rechecked 2026-11-06 with omc
  `2c824805…029f` (`e5b32567`, distinct from the harness example compiler).
  `fn bcneg x long to ulong` / `ret bitcast ulong x` / `end`, the reversed
  `ulong`-to-`long` unit, and the `uint`-to-`int` unit each compile with MCP omc,
  but `OMEGA_SEEDED_OMC=<e5b32567-omc> sh tools/bridge-seeded c unit.om`
  exits 24 with `toc: line 2: error 24` / `unsupported bridge capability`.
  An explicit bool branch returning integer 1 or 0 is a passing converter control.
  Do not replace integer reinterpretation with a checked numeric cast: their contracts differ.
  The merged converter source `src/toc.om` SHA256 is
  `3a416aea14770bd3fab4880337e89020c10476214d7a3c139d8cd1a8ba1423e6`. The earlier
  tested source `ead98302` had `9116caab9b46e8bea1f1f3dc2752b4f2cdec0d4e266859167e6814085dd4fed3`;
  the only converter change since is `916d9f6d`: seeded C/Python loop and while guards
  now trap 4 after omc's 1,000,000 passes instead of 16,777,216.
  `tools/bridge-seeded` SHA256 is
  `23ff7a2356bb5d980060a4685a27ac46587013069b7d24b37c2873d7ee659b37`.
  Consumers record each source-unit SHA256 and generated-C SHA256. The generated C can
  build and execute on native Linux x86-64 without embedding AArch64 Omega machine code;
  generating it still needs the pinned AArch64 compiler. Function-unit wrapper statuses
  are 0 completion, 1 through 14 traps, 32 invalid arguments/alias and 33 reentry.
  C view pointers are const-qualified; edit pointers remain writable.
  Seeded source scalar declarations carry an unused attribute without skipping initializer
  effects, and literal-count loops omit unused guard counters. Strict host coverage keeps
  `-Wall -Wextra -Werror` and adds an annotation-removal negative control.
  `tools/bridge-freest c|h` separately checks an integer-only, stateless,
  nontrapping whole-unit subset and emits import-free scalar C. Revision/epoch
  and binary32-to-binary16 RNE conversion use separate translation units, no TLS,
  libc, setjmp or native machine code. The latter is first-party integer Omega;
  the hosted `_Float16` cast remains a verification oracle. CUDApp
  [PR #170](https://github.com/aien-dev/CUDApp/pull/170) merged 2026-10-31 as
  `be8aea4b64` (bridge lock `ead98302`); CUDApp
  [#245](https://github.com/aien-dev/CUDApp/pull/245), merge
  `c8ccbc34e4cb0b46693f2c6f8321c7c52eb88429` (2026-11-01), moved the lock to `3dc4a00e`.
  At #170 source `3b6ca6fda726a6b2eb01100ae155fbcb890d00af` it completed the unchanged
  58-target ARM host suite, including 40-root regeneration, f16 boundaries,
  sweep and six mutants, native-artifact, direct-hardware GPU, device-build and
  cubin-disassembly checks. Device-build is not device execution:
  physical Ampere remains **NOT_RUN**.
  `src/freest.om` SHA256 is
  `836cbf9ef8a3c4ee82b0458070884405bc8296f83b10f933556bf27750bb3661`;
  frontend SHA256 is
  `51b41794e7001c5606b715fd7de8a34ec935a6e4e4bc1da36ad08102c009537d`.
  `python3 tests/freest.py` checks actual roots, O0/O2 imports/TLS, x86 emulation,
  28 whole-unit refusal cases and a wrong-result negative control. The integrated
  strict O2 hosted comparison passed; the earlier isolated O0 receipt stays historical.
  Unsigned shifts are accepted only with a literal or resolved constant count
  below the source operand width. Dynamic, negative, boolean, signed-operand
  and out-of-width shifts remain whole-unit refusals, including unused helpers.
  Additional tests compare every unsigned width against the pinned compiler
  and exact Wolfram boundary values; a wrong-direction shift mutant is refused.
  The unchanged baseline suite and seeded differential/control suites were exercised
  during recovery, including binary32 byte parity and float/fast-math refusals.
  Run `tools/test.sh`, `python3 tests/seeded.py` and `python3 tests/seeded_float.py`
  with the exact compilers. The native x86 compiler remains a separate failing path,
  never an assumed dependency of this portable C route.
  No device qualification follows from generated C or x86 host execution.
  [Behavior CI](https://github.com/aien-dev/omega-bridge/actions/runs/40758894095)
  passed at source `ead98302`, and the same workflow passed at the merge
  [`2ed42c38`](https://github.com/aien-dev/omega-bridge/actions/runs/41320157337)
  and at bridge main `7af4d11c`
  ([run 41352235699](https://github.com/aien-dev/omega-bridge/actions/runs/41352235699)):
  source bootstrap, unchanged baseline suite,
  seeded differentials/binary32 refusals, native AArch64 scalar controls
  and explicit-QEMU x86 scalar controls. This is exercised behavior,
  not merely CodeQL and not CUDApp's whole-consumer native x86 acceptance.
  CUDApp's x86 consumer CI source-bootstraps the exact baseline on AArch64,
  verifies its artifact hash and the seeded compiler hash, then uses
  verification-only QEMU `8.2.2+ds-0ubuntu1.19` for ARM provenance on a
  disposable x86 runner. Its package SHA256 is
  `ec80ee896fe8f57f7420f4d4076164cb0fa613df6848568cdf5d1a2dbe2347cb`,
  interpreter SHA256
  `1152646a17920a81c618d62574ee8ae8b63243349957095d40212c2245f20aab`.
  The registration is checked against the exact ARM-only magic/mask and
  removed by an always-run teardown. No Spark host configuration changes.
  ARM compiler/converter provenance is EMULATED; compiled-C x86 consumer
  executables are NATIVE and must still pass their unchanged acceptance.
  This dependency is a verification oracle, not production code. Its
  intended Omega replacement is the separate, still-failing native x86
  compiler. Historical native x86 consumer
  [workflow 40762515409](https://github.com/aien-dev/CUDApp/actions/runs/40762515409)
  passed at `592cee` (test merge `6a2b759`), including 58 targets,
  40 roots and 2,169 oracle comparisons; it is not current-head evidence.
  Current-source native x86
  [workflow 40776306246](https://github.com/aien-dev/CUDApp/actions/runs/40776306246)
  completed successfully at source `3b6ca6fda726a6b2eb01100ae155fbcb890d00af`,
  tested PR merge `cf65a61c8b95f7d0d7b51c5618a9dc87bcbb8cf4`.
  Its provenance and native-consumer jobs passed: 58 host targets,
  40 byte-identical roots, 2,169 offline kernel oracle comparisons,
  73 native FP8 refusals, f16 sweep/six mutants and operand/MMIO/arithmetic/
  branch/join/barrier/carry controls. The 17-file freestanding aggregate
  imports only `memcmp`, `memcpy`, `memset`, `strcmp` and `strlen`.
  This is native generated-C consumer evidence, not native Omega compiler,
  physical GPU or production qualification. With the lock at `3dc4a00e`, CUDApp's
  [Ampere native x86 host](https://github.com/aien-dev/CUDApp/actions/runs/41320173269)
  workflow passed at `c8ccbc34`.
  The current fixture writer creates new output files with mode 0600,
  including under umask 000; it intentionally preserves existing-file modes.
  The historical writer creates mode 0666 with identical bytes, so the
  permission negative control fails as required. Five wrong compiler/bridge
  pins refuse with exit 3 and no installed output. Earlier stale-build
  failures remain historical evidence, not current clean-suite results.
- MERGED: the Omega Universal Translation adapters (omega-mv #624) from [#755](https://github.com/aien-dev/omega-mv/pull/755) (final head `b8957b878f`) are on omega-mv main via train r2 [#972](https://github.com/aien-dev/omega-mv/pull/972), squash `f5c9bd89ae604a65d7c777a5739c176f41a036ec`. They are seeded-Omega importers and exporters for profile S1 only (`spec/universal/translation-v1.md`): one pure function with 0..6 `u64` inputs, built from constants and `+ - *` modulo 2^64, in C17, Rust, Python, C++17, Zig and Go, plus `retarget` and `lower` (lowering through omc `734f0a39...6b61`, the `T624_OMC_SHA256` pin in `mk/translation.mk`, to a native unit bound by omega-bridge `tools/native`). Each tool reads one unit on stdin and writes stdout only on success. A refusal names itself on stderr and exits with the spec's status (64 bad command or name, 65 malformed envelope, 67 LIMIT, 68 PROFILE_MISMATCH). The tools are not reentrant, so run one process per call. Coverage is 12 directions and 30 directed compositions. MEASURED 2026-10-31 on the host (AArch64, cores 5-9 nice 19) at main `91c83438daec0bdb88bf5c077cae10f3d15d365d`, with `OMEGA_NATIVE_OMC` sha256 `734f0a39...6b61`, `OMEGA_BRIDGE_REPO`=`SA_SEED_REPO` an omega-bridge clone holding `0fc7d866`, Go 1.27.3 and Zig 0.17.0: the G3 chain run stage by stage (`make -f mk/translation.mk test-translation-g2`, then `test-source-aware-v2`, `test-retarget`, `test-cpp-u64`, `test-zig-u64`, `test-go-u64` and `make -f mk/translation-validate.mk test-translation-compose-v2`) all exited 0; compose-v2 reported 30 directed compositions plus 6 same-language round trips, `pass 636 fail 0 not_run 0`. Controls: without `ZIG` the Zig stage refuses (exit 2), and Go 1.25.14 against the `go >= 1.27` module fails the Go stage (exit 2) rather than passing. The earlier independent #623 validation passed at head `2d4c6407`. Anything outside S1 is refused, not approximated. The next profile, S2 (signed i64, comparisons, select), is specified in `spec/universal/translation-s2-v1.md` ([#822](https://github.com/aien-dev/omega-mv/pull/822), merged `56d979c4`) with status PROPOSED and no implementing tool on main; its C import, Rust export and lowering are on open [#839](https://github.com/aien-dev/omega-mv/pull/839) (host-tested, not qualified, not merged). The bridge statement above still holds for the bridge itself.
- PENDING, draft [omega-bridge #23](https://github.com/aien-dev/omega-bridge/pull/23) (head `b04dc851`, last pushed 2026-10-27; rechecked 2026-11-04: open, draft, not merged, and conflicting with bridge main): the native binding (`src/native.om`) also binds `edit`/`view f32` arrays and array lengths named by `const NAME ulong DIGITS` lines, and `pytorch/` adds `torch.compile(model, backend="omega")`. That backend lowers core-ATen `mm`, `addmm`, 2-D `permute [1,0]`, `add.Tensor`, `relu` and `_softmax` (float32, static shapes, inference only) to `.om` kernels compiled by omega-mv `369dbc96` `omc` (`2c82480596bb…029f`), not by the current guide pin. Every other op raises at compile time; eager fallback only happens for ops the caller names, and each such call is counted. Describe it exactly as "EXERCISED: CPU, oracle = PyTorch eager, Omega-native codegen, Python glue", never as "Omega runs PyTorch". The Python glue is an interim migration step; its named successor is a PrivateUse1 `omega` device dispatched by an Omega unit through the bridge C ABI. TorchDynamo touches CUDA while tracing, so run it with `CUDA_VISIBLE_DEVICES=` outside an authorized GPU window. At that omc, a function needing more than 16 registers fails with error 12, and large shape constants add to that pressure. Split hot expressions into helper functions and incremental indices; the pressure gets worse as constants grow.
- PENDING, not merged (Radicle omega-bridge branch `factory/dra-454-dot-general` @ `ba3bb5f199399032802f4cbd94fd9e150f862a11`, from main `f9c59e41`; bundle `~/work/factory/dra454/omega-bridge-ba3bb5f1.bundle` on the Spark, sha256 `18fce475b4e04eb0a3739e9e254b23a51e933e3825f27215b1c20959e01872ac`; Omega Factory P-DRA-18 phase 1, DRA-454/455): `attach/stablehlo/` adds `omega-hlo run --artifact A.mlirbc --in lhs=A.bin --in rhs=B.bin --out C.bin --route route.json` and `libomega_hlo.so` (`omega_hlo.h`, 8 exported `omega_hlo_*` symbols, unversioned: `compile`, `execute`, `free`, `io`, `num_inputs`, `num_outputs`, `route_json`, `set_timeout_ms`). Profile `omega-hlo-dot-v1`: one static rank-2 `stablehlo.dot_general` `[m,k]x[k,n]->[m,n]` f32, bf16/bf16 or f16/f16 inputs, `1<=m,n,k<=4096`, precision_config absent/DEFAULT/HIGH/HIGHEST, algorithm absent or `<T,T,f32,1,1,1,exact>`, StableHLO 0.9.0..1.13.1; the admission policy is Omega (`hlo_admit.om`, seeded omc `3ad9f10f…`, omega-mv `f4df8239`). Execution is one CUDApp `1988c50e` `omega_gpu_gemm_ex` call on the direct NATIVE route (no host arithmetic, no CPU fallback; any other route exits 32 and withholds the output), in a watchdogged worker that needs a `spark-window` lease; the GB10 is identified by PCI id 10de:2e12 because driver 580.173.02 reports `Model: Unknown`. Exits: 0 ran, 2 usage, 3 preflight only (`OMEGA_HLO_PREFLIGHT=1`), 9 malformed, 10 op, 11 dtype, 12 shape, 13 version, 14 precision, 15 input, 20 no GB10 lease, 30 launch, 31 timeout (`--timeout-ms N`), 32 route, 40 internal. Install from a clean tree: `sh attach/stablehlo/install.sh CUDAPP_DIR [OMC] [PYTHON]` writes `~/.local/opt/omega-hlo/<sha8>/` (`omega-hlo`, `libomega_hlo.so`, `hlo_admit`, `hlo_import.py`, `SHA256SUMS`, `MANIFEST`) and points `~/.local/bin/omega-hlo` at it; the installed copy at this pin is `~/.local/opt/omega-hlo/ba3bb5f1/libomega_hlo.so`, sha256 `ae3b5d2c775bc551aa3e5ce12465d8125a4fbf78ef4a3d6ed6857c1cfd3f60a7`. CHIP_TESTED, not QUALIFIED. First chip run 2026-11-07 at `d83e8924`, lease `20261107T122216Z-afe1ff`: 4 good fixtures within (G+gamma_127)*sum|ab| of numpy f32 (max ratio 0.013), flipped-element control FAILs, every refusal fires (`~/work/factory/RESULT-phase1.md`). Independent re-verify r2 PASS at `38b7d58d` (OmegaVerify455, 2026-11-07T13:30:28Z, `~/work/factory/verify455/VERDICT-phase1-r2.md`): every item run passes (TERM/KILL leave no orphan worker, unsupported ops refuse before input counting, timeout exit 31, forged leases refused); I02 is NOT_RUN, so that verdict's prereg label is INCOMPLETE. N1 at `ba3bb5f1` (the lease check requires the window's holder to hold the chip lock, read from the holder's fdinfo; patch by OmegaVerifyPjrt): chip PASS by the author under lease `20261107T133718Z-d553d1`, and independent PASS HOST_TESTED by OmegaVerify455 at 13:47:13Z (`VERDICT-phase1-r2-N1.md`, 12/12 lock states; the new test fails on `38b7d58d`). Gaps: jaxlib 0.8.0 deserializes the artifact and `hlo_import.py` is Python (both on the run path, replacement `hlo_import.om` in progress); `omega_hlo.c`, `omega_hlo_main.c`, `omega_hlo_worker.c` are hand-written C, not bridge-emitted.
  - The lease check behind exit 20 is cooperative within one uid, not a security boundary. Like `spark-window run`, which only sets the environment, it cannot tell which process of the account owns a window, so any same-uid process that names a live window id passes it. It stops invented, closed, expired and holder-dead ids only. Tests and negative controls must use only nonexistent, closed, expired or holder-dead ids, and must never name another lane's window.
  - Hardware scope: GB10 only. The NVIDIA open kernel module 580.173.02 and NVIDIA-signed firmware remain in the path.
  - The run path is not pure Omega yet (C runner + Python importer; `hlo_import.om` in progress). Outside dependencies at `ba3bb5f1`, measured on the Spark (version; what it does here; Omega replacement):
    - jax, jaxlib 0.8.0 (pip, venv `~/work/factory/venv`): `hlo_import.py` uses jaxlib's StableHLO portable-artifact deserializer and verifier (plus the sdy dialect); `gen_fixtures.py` exports fixtures. Replacement: a `.om` reader for VHLO portable bytecode that emits the same descriptor (`hlo_import.om`, in progress).
    - CPython 3.12.3 (same venv): host for `hlo_import.py` on the run path. Replacement: goes away with the `.om` reader.
    - numpy 2.5.4, ml_dtypes 0.6.0: fixtures and the `check.py` oracle only, not the run path. Replacement: none needed in the run path.
    - Hand-written C (`omega_hlo.c`, `omega_hlo_main.c`, `omega_hlo_worker.c`): ABI glue for process spawn, memfd, watchdog and the route record; no arithmetic on tensor data. Replacement: an omega-bridge-emitted binding once the bridge covers process and memfd host words.
    - Host C compiler gcc 13.3.0 (Ubuntu 13.3.0-6ubuntu2~24.04.1): builds the runner C and CUDApp's `libomega_gpu.a`. Replacement: none until the runner C above is bridge-emitted and CUDApp's encoder path is Omega; it stays a recorded build dependency until then.
    - CUDApp `1988c50e93c4dd971bcb94e69692c8e57e53f54b`, `build-pic/libomega_gpu.a` sha256 `628e32d8918bf61a307e6942dddf850386a6c2ee37e148c60f6fa84b4501e34e` (built with `make CC="gcc -fPIC" OUT_DIR=build-pic libomega_gpu`): `omega_gpu_gemm_ex`, the GPU GEMM that runs on the GB10; CUDApp owns GPU execution. Replacement: CUDApp's own Omega encoder/runtime path, in CUDApp, not in this runner.
    - NVIDIA open kernel module 580.173.02 and NVIDIA-signed firmware: the GPU driver under CUDApp (see hardware scope). Replacement: none in this runner; `aien-dev/omega-gpu-driver` is a separate pending track whose hardware execution is NOT_RUN.
- PENDING, not merged (Radicle omega-bridge branch `factory/pjrt-plugin` @ `cf48594` (plugin code `b5a67bc`; later commits change only `tests/test_refusals.sh` and `README.md`), from main `f9c59e41`; Omega Factory P-DRA-18 phase 2; DRA-455 verdict on `c51ab98` was PASS WITH GAPS, gaps F2/F3/F4/F6 fixed since): `attach/pjrt/` is a PJRT C API plugin (header XLA `9f150f6b`, API 0.80, pinned jax/jaxlib 0.8.0) registered as JAX platform `omega` through the `jax_plugins.omega` namespace package. It has no GPU code and no StableHLO executor: compile/execute call the phase 1 `libomega_hlo.so` ABI (`attach/stablehlo/omega_hlo.h`, branch `factory/dra-454-dot-general` @ `ba3bb5f`, installed by its `install.sh` to `~/.local/opt/omega-hlo/ba3bb5f1/`, profile `omega-hlo-dot-v1`: one bf16/f16 rank-2 `dot_general` -> f32). Plugin initialization fails UNAVAILABLE without a GB10 (PCI `10de:2e12`). Hardware scope: GB10 only. The NVIDIA open kernel module 580.173.02 and NVIDIA-signed firmware remain in the path. No buffer reaches JAX unless the runner's route record says `executed_on GB10`, `host_arithmetic false`, `cpu_fallback false` and its `outputs[i].sha256` equals sha256 of each returned buffer (CUDApp `src/sha256.c`, sha256-pinned by `build.sh`); otherwise INTERNAL. Everything else in the PJRT table returns UNIMPLEMENTED, and runner statuses map to INVALID_ARGUMENT/UNIMPLEMENTED/UNAVAILABLE/INTERNAL/DEADLINE_EXCEEDED, with preflight status 3 (`OMEGA_HLO_PREFLIGHT=1`) as FAILED_PRECONDITION, never a result. The launcher `omega run --backend omega -- python demo.py` is `attach/pjrt/omega_run.om` (OM-2, uses `execenv`, so it needs omc `da8b7e66` sha256 `cfd96b48…`, not the guide pin); it refuses a missing (3) or mismatched (4) plugin and an unpinned venv (5) and passes only `JAX_PLATFORMS=omega` plus an allowlist (`OMEGA_*`, `SPARK_*`, `AIEN_GB10_LOCK_HELD`, ...). CHIP_TESTED (not QUALIFIED) 2026-11-07, lease `20261107T133834Z-a2de55` (plugin `b5a67bc`, installed runner `ba3bb5f1` libomega_hlo.so `ae3b5d2c…`, SHA256SUMS OK; `tests/gpu_demo.sh` records both in `pins.txt`): unchanged `demo.py` (`jnp.dot` bf16 64x128 @ 128x32, `preferred_element_type=f32`) ran twice on the GB10 via `cudapp.omega_gpu_gemm_ex/native/direct`, `host_arithmetic:false`, output sha256 `5300b6e3…` bound to the route record, max abs error 2.258e-06 against a float64 oracle within the elementwise gamma_128 bound (max 3.138e-04), PASS. Run it inside a lease with `spark-window run`. Since DRA-455 N1 (runner `ba3bb5f`) the runner refuses with status 20 a window id that is not live or whose `_hold` process does not own the GB10 flock on its own open file. Leases stay cooperative within one uid, not a security boundary: a same-uid process that holds or borrows another holder's live window id is accepted and runs on it. Independent re-verify: OmegaVerifyPjrt VERDICT-phase2-r3 PASS at `b29227c` (code `b5a67bc`) with the installed runner `ba3bb5f1`, CHIP_TESTED in its own lease `20261107T142005Z-5ab82f`, output sha256 `5300b6e3…` (`~/work/factory/verifypjrt/VERDICT-phase2-r3.md`). Build: `sh attach/pjrt/build.sh PJRT_SRC CUDAPP VENV LIBOMEGA_HLO OMC`. Host checks: `sh attach/pjrt/tests/test_refusals.sh PJRT_SRC CUDAPP VENV OMEGA PLAIN_VENV` (19 checks; the 3 runner cases use `TEST_HLO_LIB`, default the installed `~/.local/opt/omega-hlo/ba3bb5f1/libomega_hlo.so`, and a missing library is a FAIL; only `HOST_ONLY=1` skips them, printing SKIP lines and a final `PASS (3 SKIPPED)`, never `ALL PASS`; the checks include SIMULATED runner doubles: NaN output that demo.py must FAIL, and route records that are unbound or not GB10, which the plugin must refuse). The run path is not pure Omega yet: C PJRT glue (`omega_pjrt.c`; replacement a `.om` PJRT table emitted as checked C by omega-bridge), the C runner (`omega_hlo*.c`: process spawn, memfd, watchdog, route record, no tensor arithmetic; replacement an omega-bridge-emitted binding once the bridge covers process and memfd host words) and the Python importer `hlo_import.py` (replacement `hlo_import.om`, in progress, not on the run path). Outside dependencies in the run path: jax/jaxlib 0.8.0 (the front end: traces `demo.py`, serializes StableHLO, loads the plugin; inside the importer, jaxlib deserializes and verifies the portable artifact; replacement for that role is `hlo_import.om`, while the front end itself stays the compatibility surface the plugin serves), the XLA PJRT C API header `9f150f6b` (API 0.80; the ABI the plugin implements; replacement the `.om` PJRT table), CPython 3.12.3 (runs jax and `hlo_import.py`; goes away with `hlo_import.om` except as the JAX host), numpy 2.5.4 and ml_dtypes 0.6.0 (host arrays, bfloat16 and the f64 oracle in `demo.py`; front end only), CUDApp `sha256.c` (output binding; replacement an Omega sha256 unit emitted as checked C) and gcc 13.3.0 (compiles the C; still needed for checked-C output). The full record with pins is `attach/pjrt/README.md`. CompileOptions are ignored; one device only.
- The scalar IR-to-WebAssembly backend is owned by omega-mv, not a foreign-source import:
  [#787](https://github.com/aien-dev/omega-mv/pull/787) merged as
  `3364a1dfd0ca50c1b82bf19ba34932d8bc10a7a9`, after boolean IR fix
  [#786](https://github.com/aien-dev/omega-mv/pull/786) merged as
  `87489da90a1a7a750fd4a7f9eeb005b1221721f6`. It is written in seeded Omega.
  See `omega-encoding` section 0 for tested hashes, exact limits and refusal boundary.
  Source merge status does not establish browser deployment.
- Optional kernel-leaf/compiler ABI work is pending
  [omega-mv #925](https://github.com/aien-dev/omega-mv/pull/925) and
  [omega-bridge #38](https://github.com/aien-dev/omega-bridge/pull/38);
  exact tested sources/hashes are in `omega-encoding` section 0. It is a narrow
  scalar experiment, not a driver-enabling prerequisite or supported kernel
  transport. Linux callbacks already run in kernel context; direct userspace
  EL1 access and OS replacement are not requirements. Existing function-mode
  continuations need a checked primitive adapter and reviewed target hardening,
  not arbitrary extern calls. Host scalar execution and single-object kbuild
  comparison passed; module/kernel/device execution did not run. No active
  compiler pin, native-command fingerprint, trust path or loading authority
  changes. First-party policy/generation remains `.om`; GNU object tooling is
  a disclosed dependency, not an independent Omega driver.
- No outside dependency is adopted silently (Drake, 2026-10-25). When the work needs one, code it in seeded Omega and route any conversion through `aien-dev/omega-bridge`: which, per `docs/CAPABILITIES.md` and `docs/NATIVE-ABI.md`, emits checked C and Python from a bounded `.om` subset and lets foreign callers call compiled Omega units. It does **not** import arbitrary C or Python (`Python/C input conversion is not implemented`), so an existing host implementation cannot be pulled in; a missing converter is a concrete extension proposal, not an assumption. A host binary, library or language runtime that remains in the build or production path gets its exact version, what it does for us, and the Omega replacement recorded next to the artifact. Verification oracles are exempt: the pinned compiler, QEMU/OVMF and read-only checkers (mtools, sgdisk, fsck.vfat, git, gh) stay in use.

### Neuralese supplement: merged reference, not a second execution language

Keep **Omega**. Neuralese is a **PROPOSED** learned-representation supplement,
not a rename, new compiler mode or latent-reasoning claim. The bounded native
reference from omega-mv #919 is **MERGED** and **IMPLEMENTED / EXERCISED (host)**,
not QUALIFIED or DEPLOYED: train r1 [#971](https://github.com/aien-dev/omega-mv/pull/971)
merged it as `f56a372aec4909f0601bb4f74ce07b066dd54cf2`
([#919 close comment](https://github.com/aien-dev/omega-mv/pull/919#issuecomment-6529992046)).
Current pin: omega-mv main `f4df82394e35893dcf1354dda69a2fe028d94bc1`. The original
evidence pins were documentation `e79566c191ea8ef11888e69ce50d8fadf375d4fd` and clean
implementation `39e89fb1c2aaed99ddc05ec565274dd05792b70f` on main `6999fa9e6`.

- Read `neuralese/README.md` at the current pin. Bind producer model/artifact and decoder
  identities, dimension, dtype, canonical byte encoding and checksum explicitly.
  Different models/layers/decoder revisions are not interchangeable. The current
  producer is explicitly a hand-authored fixture, not a trained model.
- Treat every representation as untrusted data. Decode only into explicit Omega
  operations; preserve the envelope and decoded artifact. Feed the output through
  the ordinary compiler, kept runtime contracts and receiver's existing
  effect/capability admission policy. No decoder-created authority or privileged
  execution path is permitted.
- The reference codebook emits only pure scalar operations and uses `om2 debug`.
  Native host words use ambient process permissions, not general capability
  confinement. This patch is not a sandbox for arbitrary source. An effectful
  proposal without a checked receiver executor must be refused.
- First-party implementation and the existing host conductor are `.om`.
  `neuralese/decode.om` composes with `om/tls/sha2.om`; static independent byte
  fixtures do not introduce a host decoder or runtime dependency.

The original run used compiler `seed/out/omc` SHA-256
`d6290c7663c2b4bafb59eb3fdf812476e977f4c144def71095c6248ef9b96b84` (receipt
`neuralese/host-results.287fdc263f7af93107c378ba63c92202a0e6c1479cb1ff6971706b423b0b15fb.json`,
kept unedited on main). The conductor refuses any compiler other than the pinned one,
so at main `f4df8239` use the current omc SHA-256. From a fresh Linux AArch64 clone,
with the scratch directory absent:

```sh
mkdir -p build
if seed/out/omc < seed/qualification/om2/gate.om > build/neuralese-gate; then
  chmod +x build/neuralese-gate &&
  build/neuralese-gate seed/out/omc \
    3ad9f10f64309e7acf8a725082b28e23a2a4aeb07e98322fb4dc0fcd8fc93194 \
    neuralese/host.cases build/neuralese-host
else
  exit 1
fi
```

MEASURED 2026-11-05 at main `2a1e6d29` (omc `3ad9f10f...3194`, the `f4df8239` pin, clean detached worktree):
`OM2GATE PASS cases=54 pass=54 fail=0 invalid=0 not_run=0` (exit 0); passing the previous pin hash
`b4f45121` gives `OM2GATE INVALID cases=54 pass=0 fail=0 invalid=0 not_run=54`.
MEASURED 2026-11-04 at main `d3d1b1bc` (omc `b4f45121...9b55`, clean detached worktree):
`OM2GATE PASS cases=54 pass=54 fail=0 invalid=0 not_run=0` (exit 0); passing the previous pin hash
`be8c5130` gives `OM2GATE INVALID cases=54 pass=0 fail=0 invalid=0 not_run=54` (exit 3).
MEASURED 2026-10-31 at main `9920aab1` (omc `be8c5130...448a`): the same PASS count as at
`3a163bc5` (omc `24caacf4...abb7`), at `91c83438` (omc `2aec185d...d8d5`) and in the original
`d6290c76` receipt; passing the previous pin hash `24caacf4` to the same conductor gives
`OM2GATE INVALID cases=54 pass=0 fail=0 invalid=0 not_run=54` (exit 3). Earlier negative control (2026-10-31 at `91c83438`): one byte appended to
`neuralese/fixtures/positive-1-7.om` gives `decode-positive-1-7 FAIL ... stdout differs
at byte 128` and `OM2GATE FAIL cases=54 pass=53 fail=1`. Cases include exact
decoded-source and executed-result checks, seventeen guard-removal mutant kills,
a wrong-codebook control, type/purity refusals and runtime contracts. The learned-producer experiment remains
**PROPOSED / NOT_RUN**: same tasks and independent acceptance checks for source
text, structured operations and a pinned compatible learned producer/decoder.
No model, GPU, live service or compiler syntax change was used in this work.

### NL3/NL4 canonical latent boundary (source lanes merged)

The canonical LTP0 schema belongs to
[aien-protocols-mv #71](https://github.com/aien-dev/aien-protocols-mv/pull/71),
reviewed source `6fb728a14781eb4e5262ffbdc9c2e6be64974f36`, merged as squash
`703eb1b2fdf72cc03ef9851957d70054957e01fe`; not a second Omega wire format.
Its `specs/latent-payload/validator.om` SHA-256 is
`e85d174839f7d0c3406f783ec0fd69d52ce5576bdcca4892c16b21b09f14b003`.
Compose after `om2 debug`, with the pinned Omega `om/tls/sha2.om`.
The native API is
`lpvalid(frame view uchar *, context view uchar *, now ulong, lastseq ulong) -> int`;
the comma notation here describes the API, not Omega source syntax.
The receiver owns the exact1024-byte context. Status0 means structural and
template conformance only: rank/shape/contiguous strides, precision/quantization,
finite f32 payload, time, seq and receiver challenge, identity/context fields,
reserved bytes and SHA256 integrity. It does not authenticate a sender, allocate
a challenge, consume a durable attempt, verify consent against current authority,
or grant a capability. The source lane's recorded133-case host result belongs
to that exact source/evidence pair; it is not production qualification.

LTP0 field101 is the producer-node effect class, not a receiver grant.
Fields192/224 are existing producer MJR1 DAG/input-binding fields.
Production relation is completed producer MJR1.output_digest ==
SHA256(whole LTP0) == independently admitted consumer CONTENT.digest, with
generation and objective/tenant/subject agreement. The consumer's verifier and
capability admission are independent. Do not invent a self-hashing producer DAG,
an omitted-operand binding, parent/child authority, or producer-supplied trust
booleans. Signed MJB/MJR relation and atomic durable replay admission are NOT_RUN.

[omega-mv #920](https://github.com/aien-dev/omega-mv/issues/920) consumes this
validator and NL1's fixed Hadamard unit, not another implementation:
train source `0e01c58a41f1a2fb976efa75c1cc554503aa2ee4`,
`native/neuralese/hadamard.om` SHA-256
`da4a1b91fcd72b4f5fa3a70461932626acdbc62a9a8d0b9876433f4a44f6ed20`.
Retain its AGPL-3.0-only license in composed executables. The native NL4
`nl4-dependencies.json` locks exact source versions, paths and licenses.
The numerical projection proposes explicit uint operands, output shape and
resource/effect bounds. Independent receiver expectation must match every typed
field before ordinary compiled `om2 debug` operations run.
Only closed pure host-synthetic operations are in scope; all nonzero effect
classes and native-model profiles refuse. No vector bytes become instructions.
`NL4R1` is a HOST_SYNTHETIC stream, not an authorized production receipt.
Never infer learned-channel quality from these deterministic fixed-codebook cases.

The absent bindings are owner proposals, not decoder-created authority:
[AEGIS #79](https://github.com/aien-dev/aegis-runtime-mv/issues/79) binds the
existing gateway/capability admission, and
[protocols #70](https://github.com/aien-dev/aien-protocols-mv/issues/70) binds
the existing atomic durable microjob reservation after `lpvalid`.
Effects remain refused until those existing owner paths are actually exercised.
No new compiler, scheduler, Cortex writer, authority or protocol is needed here.

Compiler hash resolution is source-backed: `d6290c76...` is the committed
`seed/out/omc` introduced by Omega
`1fe5976d398646b17acabbf6d9dfae96b017e439`, matching the full hash above.
Older `2c824805...` (82a399b9) and `49923639...` (ec07d25d) are distinct historical
binaries, not aliases. Do not compile this candidate with a stale mounted pin
and claim the result covers the candidate compiler.

NL4 exercised implementation pin:
`09b1394fe68287eaa10b0d90cf07a9dd00e6cb60`, merged to omega-mv main by train
[#971](https://github.com/aien-dev/omega-mv/pull/971) squash
`f56a372aec4909f0601bb4f74ce07b066dd54cf2` (omega-mv #922).
Its native unchanged OM2GATE conductor observed
`OM2GATE PASS cases=63 pass=63 fail=0 invalid=0 not_run=0`;
the inherited #919 suite separately observed 54/54 PASS.
Rerun 2026-10-31 at omega-mv main `91c83438daec0bdb88bf5c077cae10f3d15d365d`,
omc sha256 `2aec185d4ed6d7a6a5779ed656b4e56904742bde5551b02893fb5f73916ad8d5`,
validator taken from protocols merge `703eb1b2` (byte-identical, same SHA-256):
`OM2GATE PASS cases=63 pass=63` (exit 0); one byte appended to the
`f32-double0` expected fixture gives `OM2GATE FAIL cases=63 pass=62 fail=1` (exit 1).
The content-addressed HOST_SYNTHETIC receipt is
`neuralese/nl4-host-results.03b624d6ad393604d958f554fc55844885712ca49f425f98459974846e9e5280.json`.
Read `neuralese/README.md` and `nl4-dependencies.json` at that exact source for
reproduction and source/license staging. Do not concatenate the consumer before
the Hadamard globals: compose entry + Hadamard unit + proposal + validator + SHA2.
No examples in this guide were changed; no compiler or language pin was changed.
The protocol source/evidence head was
`01b5dc3c9f127d988d7c4e5c9ab10ef8dd140d2e`; at merge `703eb1b2` its
`specs/latent-payload/evidence/host-final.log` still records
`OM2GATE PASS cases=133 pass=133`. That is host structural conformance, not
MJB/MJR authority or production qualification. The independent NL6 replay is
[benchmarks #56](https://github.com/aien-dev/benchmarks-mv/pull/56), merged as
`b1cefe485099f8c7092055274b1844edcb02726f`.


### Pending independent GPU driver host slice

`aien-dev/omega-gpu-driver` [draft #6](https://github.com/aien-dev/omega-gpu-driver/pull/6),
stacked on drafts #4/#3, has candidate source `95383da4789556c9ca09befb9c6ab788e4e25d79`
(2026-10-28). It remains pending, not main, qualified or deployed. Its compiler is specifically
`omega-mv@397e67040fb74853c6814097fe02ae4e1ebd6f66` (draft #890 atop #878),
omc sha256 `bcfa582892afca8f65e551fe56867d918d86e84540c7381be8fa9ef18d0cf0f6`,
not the different compiler candidate in section 3. Protocol authority is NVIDIA
`open-gpu-kernel-modules@20e4e6e19cc26ba47b5cbe23130a396be100c427` (580.173.02);
the independent boot-image oracle is
`aienux@a108b1144a064aa7b824374a622d627c6ba91fd1` (#463). This deliberately corrects
the old `c5bb3a4b` oracle's common-mode GB10B COT bug: the vendor GB10B MCTP HAL
returns 1, not SOM|EOM `0xc0000000`. The old-value mutant now fails exact parity.
Do not treat the former matching C/Omega bytes as proof of the corrected header.

Seeded `.om` now encodes the complete bounded boot arena/COT and non-CC RPC frames,
boot/guest/static handshake, RM allocation/control/free and timeout/error/sequencer suspension.
Reuse `gsp/sysinfo.om` and `chan/params.om`; do not duplicate their encoders.
`gsp/owned.om` stages complete arena bytes through an owned checked map handle and binds
uncertain boot completion to retention of the matching published backing. It is not a real
queue publisher, memory fence, firmware authenticator or hardware RPC endpoint.

At the former `b1c8e6e` candidate all 27 original host runners were exercised. At the
new candidate all 29 `tests/*.sh` host runners have final exit0 with the pinned compiler
and corrected clean C reference. Initial failures are retained: a redundant profile guard
required updating the behavior mutant, and the private window simulator needed the pinned
`build/omc` link; the affected gates were rerun successfully. See
`tests/gsp-qualification-host-receipt.txt` for exact commands, outcomes and assembly/binary
hashes. All 13 arena mutants (including old MCTP) and six compiling SEC2 mutants were detected.
GB20B has 15 passing simulator cases, including wrong profile/package, secure-boot/response
timeouts, bad envelope, firmware error, pointer failure and delayed success.
GCC 13.3.0-6ubuntu2~24.04.1 and Python 3.12.3 are verification-only dependencies.

`gsp/arena.om` profile 2 and `gsp/sec2.om` implement the vendor-selected GB20B cold-production
COTv2 candidate: gb20y and distinct GB20B boot/FMC source profiles, zero FRTS fields,
FWSEC scratch wait and MSGQ command-response validation before common GSP completion.
Package mismatches refuse before register effects. `gpchip` remains GB10B-only transport
admission; `gpclass` classification is not admission. Existing `fwprep` still extracts GB10B,
and caller package assertions are not firmware authentication. The GB20B fixture is synthetic,
not an authenticated extracted package. Read the candidate's `GB20B.md` before composing it.
Vendor secure-boot timing requires a native monotonic timer policy, not a simulator poll count.

Mapped queue cursors use aligned `mapget`/`mapset`; the pinned compiler brackets each with
DSB SY. That is process instruction ordering only, not device coherency, cache maintenance or
`dma_wmb`/`dma_rmb`. Channels follow prepared (`chprep`) -> RM-scheduled (submit-ready) ->
disabled (prepared); hardware sequencer dispatch is refused whole before any effect.
Completion-semaphore progress is not engine idle; WFI/membar is a separate absent effect.
A private implementation outside this public repository is a separate track and is not part
of this candidate.

Hardware and kernel execution remain NOT_RUN. Preserve production refusal until measured device
identity, owned live queue transport, release/acquire/coherency, queue notification, sequencer
dispatch, channel scheduling, completion-semaphore progress and fault/drain idle proof exist.
Published or quarantined backing is retained, never automatically reclaimed after a timeout.
The Linux-process ELF/VFIO compiler profile can remove NVIDIA modules only while retaining Linux
VFIO/IOMMU services; it is not an Omega kernel module or a completed kernel replacement.
A separate reviewed kernel execution/effects profile, typed DMA/MMIO spans and deferred IRQ
transport are required for kernel execution. No device/VFIO open, service/module change,
authorization, gate or trust change was part of this host work.

`build.sh` still builds only `w0`/`fwprep`, not a composed `ogd boot/hello/exec`.
The native Aienux loader/ABI, profile-bound MMIO/DMA/IRQ capabilities, visibility fence,
uncached completion and quiesce/bus-master-off before SMMU reclaim remain absent effects.
The documented minimal W0 identity request is unexecuted and requires current operator
authorization: VFIO open/release can implicitly FLR/SBR even for read-only BOOT_42.
Never infer a hardware window or service-stop permission from these host receipts.
