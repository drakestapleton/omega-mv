<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Replace legacy first-party code with seeded `.om` (COMPLETED 2026-12-17 in `omega-mv`)

Status: **COMPLETE in `omega-mv` (2026-12-17).** All superseded handwritten first-party C modules (`src/`, `tests/`, `tools/`), all 55 legacy GPU C test files (`tests/gpu_om/STAGE2-GPU-AUDIT.tsv`: `RETIRED_OM2=55`), and all 40 archived Rust prototype files (`research/atemporal/`, removed from tree) have been retired to pure seeded `.om`, with `Makefile`, `mk/*.mk`, `tests/gates/*.gate`, and `docs/migration/PARITY.tsv` updated and verified (`gate_gpu_stage2_host.om` 10/10 suites PASS, 55/55 retired C files confirmed absent). Remaining `.c`/`.h`/`.rs` files outside immutable `evidence/` are strictly external FFI bindings (`bridge/`), cross-language benchmark competitors (`bench/`), `omega-bridge`-generated `om-units` C-caller shims and `omega_blake3`/header shims in `src/` (7 files total), pinned external qualification oracles (`research/om-bench/controls/`), and test/tool fixtures (`tests/one_layer/generalization/`, `tests/r16_inventory/fixture/`, `tests/universal/arithmetic.rs`, `tools/gen/abstract/recheck.c`).

> **Historical plan note:** Sections below preserve the phased cutover plan written prior to the 2026-12-17 completion. Deleted paths referenced inside those historical phases (`seed/check/runner.c`, `src/runtime/rx_capq`, `src/osh/host/osh_exec.c`, `seed/host/gate.sh`) have been retired.

## Historical cutover inventory (pre-retirement snapshot)

This checkout, counted at the cutover commit:

| Area | Legacy now | Notes |
| --- | ---: | --- |
| `src/` | 272 C, 254 headers | runtime, OSH, authority, compiler C path, numeric kernels, services |
| `tests/` | 238 C, 35 headers, 3 Rust | project test harnesses and differential twins |
| `tools/` | 51 C, 10 headers | emitters, acceptance helpers, build tools |
| `bench/` | 6 C | benchmark drivers |
| `seed/` | 3 C | reference runner, sm121 listing, remaining seed oracles |
| `seed/omc/omc.om` | 1 `.om` production compiler | builds all other first-party `.om` |
| Cross-repo | Rust/C | `spark-rsi-mv`, `open-humanity`, `aienux`, `aien-sovereign-core-mv` |

The count is large enough that this is a phased replacement, not one change. Every phase ends with
deleted legacy code and qualified consumers; a plan or a passing unit test is not a cutover.

## Order

0. **Stop new legacy.** New first-party implementation, runners and tests are seeded `.om`. Missing
   facilities go to the existing compiler owner, not a new C/Rust/Python helper.
1. **Seed test and tooling surface** (pilot complete): remove gcc-built C twins; use committed
   expected outputs and data fixtures; then replace `seed/check/runner.c`, `seed/sm121/sm121list.c`
   and the remaining seed shell coordinators with `.om` coordinators.
2. **Authority and effect runtime**: `src/runtime/rx_capq`, `rx_caproot`, `rx_semantic`,
   `src/osh/host/osh_exec.c` and their consumers. The `.om` replacement must carry grant identity,
   generation, revocation, durable state and dispatch; the strict `execpure` launcher is the first
   effect boundary. Delete the C authority path only after every consumer is cut over.
   Status: the action, delegation and reuse transition contracts are promoted to
   `seed/authority/` and pass 219/074/074 checks; the durable 32-word record store with fsync,
   atomic rename and torn-file refusal passes 77 checks. The dispatcher persists in-flight, runs a
   synthetic effect, records performed/unknown, and marks unknown when the generation changes during
   the effect (37 checks, including /bin/true and a static strict-profile exec). (Historical note: at the time of writing this plan, the C owner remained active; it was subsequently retired in the 2026-12-17 completion.)
3. **Trace and privacy (#607)**: `rx_argus`, trace producers and the Open Humanity consent lane.
   Status: the local `.om` segment writer (`seed/trace/segment.om`, #608) is qualified by
   `seed/trace/gate.sh` (71 checks and four source mutants: CRC, torn tail, alignment, exclusive
   create; quarantine and recovery). A one-shot `.om` SHA-256 (`seed/trace/sha256.om`) passes five
   standard vectors and runs in the security673 qualification gate.
   Exact-byte consent/export (`OHCN` v1 signed consent + `OHTX` v1 exporter over `AITR` v1 segments),
   Personal Data Firewall enforcement, the exact-byte Open Humanity UDP wire codec (`0x4f` v1,
   bincode 1.3 LE, keyed BLAKE3 relay cookies, Ed25519), and the fail-closed trace receiver are now
   implemented and host-tested in pure seeded `.om` (`protocol/open-humanity/trace_contract.om`,
   `trace_contract_test.om`, `trace_receiver_main.om`, and mirrored into `open-humanity/om/`).
4. **Evaluation and promotion (spark-rsi #67)**: replace the Rust promotion/evaluator gate with the
   `.om` owner; keep sealed tasks outside the proposer's writable surface.
   Status: the pure-Omega 6-layer evaluator, canary, rollback (`core/rsi/om/eval/`), governance
   envelope, SHA-256 Merkle ledger, and Version 2 ECDSA P-256 signed receipt verifier & promotion
   gate (`core/rsi/om/governance/receipt_v2.om`, `v2_main.om`, `v2_test.om`, byte-for-byte
   `spark-rsi.evaluation-receipt.v2` digest and FIPS 186-4 P-256 parity with `spark-rsi-mv`) are
   implemented, host-tested, and mirrored into `spark-rsi-mv/om/`.
5. **Device and DMA (#672)**: `.om` device contracts and queues. Firmware and hardware are outside
   the delivered source closure; physical qualification stays `NOT_RUN` until reserved hardware is
   exercised.
6. **Build, release and automation**: Makefile targets and shell gates become `.om` coordinators;
   remove shell/Python orchestration from the delivered path.
   Status: native `chdir` (code 138) landed with `seed/host/tests/chdir.om`; the `.om` host-gate
   coordinator `seed/host/gate.om` replaced `seed/host/gate.sh` and runs all 39 native host
   fixtures plus generated identity programs, with an optional candidate-compiler argument.
   (Historical note: shell release/packaging coordinators under `seed/build/` subsequently landed; see `seed/build/README.md`.)
7. **Compiler trust**: the C reference path was retired/demoted outside the active closure; independent diverse double compilation (`seed/ddc/`, `seed/helix/`) and Evidentia `OMEV02` proofs are in place.
8. **Cross-repo services**: migrate the named repositories under their own owners and ledgers (and see `train/forge/`, `realizer/`, and Unified Rung-6 `omc` M1 to M6 under `seed/omc/uni/`).

## Cutover rules

- One owner and exact paths per component; no second compiler, runtime, authority or store.
- Freeze source/seed/compiler/binary/config identities and record raw commands and exits.
- Qualify the replacement, cut every consumer over, then delete the superseded implementation.
- Preserve Git history and immutable evidence; do not rewrite history or keep dead source active.
- Missing hardware, an independent compiler route or an authority owner is `NOT_RUN`/`BLOCKED`,
  never `PASS`.

## Pilot completed

`seed/rung4/tests/{fib,sort,bytecopy}.c` were gcc-built twins of the `.om` programs. They are
deleted. `fib.want`, `sort.want` and a deterministic `in.bin`/`bytecopy.want` are committed;
`gate4.sh` now compares the `.om` output with those fixtures and does not invoke gcc for the
program tests. `gate4` passes with 217 cases, including the expected-output checks. The C reference
runner remains for a later phase because it links the legacy C path and is an oracle, not a
production component.

## Known `.om` capability gaps for later phases

- Multiple source files/imports for service-sized programs.
- Structured records and bounded maps for policy, grants and receipts.
- Durable atomic state primitives beyond single-file create/rename.
- Process supervision/process-tree budgets for the authority dispatcher.
- Threads or event loops for long-running services (the current host words are synchronous).

These are dependencies for the existing compiler/runtime owners. They are not exemptions for
keeping C or Rust.
