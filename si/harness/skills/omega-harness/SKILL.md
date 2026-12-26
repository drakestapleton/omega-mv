---
name: omega-harness
description: "Use for seeded Omega work, Evidentia OMEV02 proofs, Tile GPU kernels, Omega Immortal lineage, reproducible checks and release boundaries."
---

# Omega Harness: operate, encode, communicate

Use seeded Omega for implementation and math, Evidentia OMEV02 for proofs, `omega-mv/gpu/tile/` for GPU kernels and `omega-immortal` for capability lineage. Do not write new Lean kernels or publish Lean proofs. Preserve required historical checks. Read `docs/OMEGA-STACK.md` in the Harness checkout before delegating or publishing. A discovery entry can trigger a live job. Hold incompatible jobs and record the reason.

Merge status, 2026-10-29: omega-mv #904 and #923 are merged (x86 main
`bf54b19fa590e8ae925c0e80815516dbf41e7326`); omega-bridge #40, including the
earlier #37 proposal, merged at `ed420fcbffa1ad83db78111deb836dd880ed891e`.
The pending labels in the dated observations below describe pre-merge tests.
Compiler identities and execution limits are unchanged. Native x86 remains NOT_RUN.

These skills are operating guidance for coding agents. They are not a compiler and cannot guarantee correct output. What they do is require the checks that catch the mistakes agents keep repeating. English is how the work gets steered. Explicit programs, checked contracts and replayable execution evidence are what establish that something was done.

Companion skills in this package:

- `omega-encoding`: the language the seeded compiler actually accepts, with verified examples.
- `omega-handbook`: complete formal human-readable reference handbook covering Omega's architecture, 4-strand seed bootstrap, OM-1/OM-2/OM-3, `omc`/`ng`/`ΩIR`, memory/effects, Direct-hardware GPU, Helix/Hive Shield, SI layers, and verification gates.
- `writing-omega`: the version-independent portable guide for writing a first correct `.om` program. Always resolve the live compiler PIN directly from canonical `omega-mv` `main:si/release/CURRENT.tsv` (and `seed/out/omc.sha256`) rather than trusting any frozen snapshot in `omega-harness/PIN`. If an `omega` MCP server's `compiler_sha256` lags behind `CURRENT.tsv`, invoke the verified canonical `seed/out/omc` directly and note the lag once.
- `omega-native-math` covers calculations, native proof checking and [agent conductor instructions](../omega-native-math/references/agent-conductor.md).
- `omega-communication`: status labels, reports, handoffs and corrections.
- `audit-receipt-linter`: 2026-11-28 cryptographic parameter floor guardrails (RLWE/BFV/FHE, ZK-STARK, Lean 4), GPU silicon scope labeling (`MICROKERNEL_SASS_PASS` vs `FULL_WORKLOAD_GPU_PASS`, `XID_DELTA=0`), and pre-publish HTTP 200 URL verification (`omega-receipt-lint`).
- `aien-repositories`: what AIEN builds and which repository owns a task.

## First-party mission orchestration: omega-mission (DRA-459)

Factory Droid was retired by Drake on 2026-11-07. omega-mission (Radicle
`https://interplane.io/projects/omega-mission/repo.git`; its current head is on its interplane.io page)
implements plan/check/step/verify/status/resume in seeded Omega, pinned to
omega-mv 6fbc6cbe4bfa4092608e2b5f06d2e8f537893992 and omc SHA256
cfd96b48b0460ab5557853d6856f9c741b96ac8d0d624e06198defb4cbfa0d8a.
It admits bounded mission slices and records evidence; it does not execute workers
or authenticate receipts. Released-owner handoff replays the journal without crumbs.
Tiers stop at lease; publishing/merging never become worker permissions.
Queen retains assignment/lease authority; RadPublish alone merges after independent
exact-head review. Live omagent/node/sched dispatch and GPU operation are NOT_RUN.
Status: IMPLEMENTED, HOST_TESTED (independent exact-head MERGE reviews of 896be22a
and 16218733; suite cases=147, mutants_caught=5). Installed on spark at 896be22a
(`~/.local/opt/omega-mission/896be22a`, behind `~/.local/bin/mission`) as a host tool,
but it is not an authority: it plans and refuses, and does not dispatch workers or
authenticate receipts. Not hardware-qualified.
Outside runtime: Python 3.12.3 runs `tests/referee.py` only, as the ORACLE in tests
(independent hashlib chain check, fresh-process observations, source mutants). It is
never on the production path. Omega replacement, PROPOSED and not built: a
seeded-Omega referee whose chain oracle is a SHA-256 unit written separately from
the mission's own. The candidate is omega-mv `om/tls/sha2.om`, which has not yet
been linked or run against the mission.
Use the repository README for build/install/host-test commands and evidence limits.

## Development method: Human-Directed Agentic Engineering

Use Human-Directed Agentic Engineering (HDAE) to describe the development workflow. Humans define the goal, architecture, constraints, acceptance criteria and stopping points. Agents implement, execute checks, diagnose failures and revise inside that boundary. Return architectural decisions, acceptance and release decisions to human review; an agent or advisor cannot enlarge its own authority.

This wording follows the method and systems-software case study documented by Gregory M. Kurtzer, *Ginux: Building an Independent Kernel That Runs Linux Userspace through Human-Directed Agentic Engineering* (2026), [doi:10.5281/zenodo.23682548](https://doi.org/10.5281/zenodo.23682548). It does not rename Omega, change compiler pins, rewrite earlier evidence or establish that an unrun gate passed.

## 1. Orient before acting

**Interplane is the only forge (standing rule, Drake 2026-11-11: "No more GitHub? Everything goes to
interplane.").** Interplane (https://interplane.io, which serves the Radicle repositories) is the
canonical source. Never push to a GitHub remote, open or update a GitHub PR or issue, publish with `gh`,
or cite a GitHub branch as current state. Radicle is retired (2026-11-13). New work lands on the
repository's Interplane `main` with a receipt, and it is finished only when interplane.io shows it: give
the page URL and its HTTP status (this repository: https://interplane.io/drakestapleton/omega-harness).
Clone with `git clone https://interplane.io/projects/<repo>/repo.git`. Every
`github.com/aien-dev/...` link in these skills is a dated citation of the commit, PR, issue or run it
names, history and never a place to work or a source of current state. Only Drake reverses this rule.

**Use Pure Omega for rapid prototyping without throwaway scaffolding (standing rule, Drake 2026-12-11: "Use pure omega for rapid prototyping. Do not waste time on python or other scaffolding. If you think you cannot do something, omega is flexible. Engineer a solution.").**
- **Pure Seeded Omega (`.om` compiled via `seed/out/omc`) IS the rapid-prototyping language.** Never waste time prototyping kernels, benchmarks, harnesses, dispatch loops, or launchers in Python or other scaffolding, and never defend Python as "faster to iterate."
- **If you think you cannot do something in Omega, engineer the solution in Omega directly** (we own `omc`, the ABI, and the runtime: do not fall back to Python/C/shell scaffolding).
- If an external competition or grading API strictly mandates a `.py` entry file (e.g., GPU MODE `submission.py`), keep Python strictly a minimal thin FFI doorway calling compiled native Pure-OM-2 machine code: no per-call Python `ctypes` argument boxing, loops, or dispatch on the hot path.
- Reserve Python exclusively for third-party upstream harnesses we do not own.

**Daily cross-repo alignment check (standing rule, Drake 2026-12-13: "check for all changes to our repos today to ensure you are still aligned with global objectives" / "Can you add that to the harness somewhere? This is a general rule.").**
- Before starting, pivoting, or closing a milestone (or resuming multi-repo work), scan recent commits across all workspace and bare Interplane repositories, `aien-architecture-mv/registry/MAGIC_REGISTRY.tsv`, the shared hive `BOARD.md`, and `DISCOVERY-BOARD.md`.
- Confirm global-objective alignment before writing code: never duplicate a capability, wire format, or proof already shipped in a sibling repository, leave dirty sibling worktrees untouched, and inherit newly landed cross-repo contracts, magic codes, and schemas into the active plan.

**No hard caps on our own software (standing rule, Drake 2026-11-11).** In his words:
"We've hit that cap a couple times. why is it there? I would suggest removing if it isn't going to
cause problems" / "Instead of caps to prevent something, just put a TEST that will alarm if it passes
the threshold." / "The goal is not to be afraid of an infinite loop or a dead system wasting memory.
The goal is for us to notice and fix it because nothing is permanent in software. Everything is
redoable. So there's no reason to have hard caps anywhere, unless you're going to physically break the
hardware. So don't protect software. By limiting hardware."

- Do not add a fixed limit to our own software as a guard against our own bugs or growth. When a limit
  exists only because a buffer or table was given a fixed size, remove the cause: size it from the
  input, grow it, or restructure. Documenting the number is not the fix.
- Put a test that alarms in place of the cap. It measures the quantity and fails loudly, with the number
  and its source, when the quantity passes a stated threshold. It tells someone to look; it does not
  stop the work.
- A limit stays only when crossing it physically harms hardware (state the mechanism) or it is a real
  boundary of the machine (address space, a fixed-width wire field, disk size). Say which, with the
  measurement. A refusal stays defined behaviour: never trade a clean refusal for an overrun, silent
  truncation or memory corruption. "No cap" means the structure really holds the larger input, proven
  by a test far past the old number.
- Exception until Drake rules on it: limits that contain other people rather than our own bugs
  (untrusted outsiders' code and uploads on public endpoints, such as sandbox resource limits, shelf
  quotas and runner job limits, and limits promised to a volunteer about their own machine). Keep
  those as they are, add no new ones beyond containment, and add the alarm tests beside them.
- Report every cap you meet: where it is, the number, why it was there, and what you did with it.
  The fixed capacity tables of the previous pinned omc (`writing-omega` section 8) were such caps; the
  pinned omc replaced those that grow with the unit with one arena and an `omc-use` record; the
  fixed tables OMEGESE 9.6 still lists are caps that remain.

1. Identify the owning repository with `aien-repositories`. Record its actual remote, default branch and exact source commit, then read its `AGENTS.md` (or `CLAUDE.md`). Crumbs are retired from the active workflow (DRA-97, 2026-11-07; Drake: "Retire Crumbs from the active workflow while preserving live ownership"). An existing `.crumb` or `.crumb.local` file is history, not an instruction or a lock: do not read, write, claim or refresh crumbs as a step of the work. Claim shared files and branches in the hive `CLAIMS.md` under its flock with a matching `CLAIM <agent> <item>` line on the hive BOARD, own tasks through kanban cards, take the GPU through a `spark-window` lease and CPU cores through the queen's pool locks. An open Radicle patch, a local branch and a deployed service are three different states.
2. Read `omega-encoding` before writing `.om`. **The harness is version-independent (Drake 2026-12-24):** never treat a static `PIN` or generated table in `omega-harness` as authoritative. Always resolve the latest live PIN first from canonical `omega-mv` `main:si/release/CURRENT.tsv` (`git --git-dir="$HOME/git/omega-mv.git" show main:si/release/CURRENT.tsv`) and check claims against canonical `main`'s `docs/one_layer/OMEGESE.md`, `si/harness/prompts/OMEGA-SYSTEM-PROMPT.md`, `seed/omc/omc.om`, `seed/host/README.md`, and real fixtures. Find a path before opening it; never guess one.
3. Work in an isolated checkout pinned to the canonical source. Do not use another agent's dirty working tree, and never checkout, reset or stash in a shared one. Read lock files and the contracts of callers and the build before choosing dependencies.
4. Write a short plan: intended behavior, invariants, affected consumers, allowed effects, the acceptance command and a negative control. For device work, start from the hardware mechanism and its vendor manual. Having a tool installed does not authorize using it.
5. **Coordinate before you edit (PENDING: the tools below are new; their repos are unmerged drafts until this line is updated).** Ask the map, then take a lease, then edit:
   - `synapse-map where "<task>"`: which repository owns the work, its parent, similar existing repos and the skills to read. Run it before creating a repository; create connected repositories with `synapse-map new <name> --parent <owner/repo> --purpose "<one line>"` instead of growing a parent.
   - `synapse-claims who <target>`, then `synapse-claims claim --agent <id> --session <id> --target <target> --intent "<one line>"` for every repository branch (`branch:aien-dev/r#b`), path glob (`path:aien-dev/r:dir/**`) or outside target (`ext:email:<address>`) you will write to. The `aien-dev/r` slug is only the claim key naming the project; its code lives in the Radicle repository of that name, and the branch you claim is the one your READY file hands to the desk. `pr:aien-dev/r#N` targets name frozen GitHub PRs (history since 2026-11-07); never claim one to write to it. Exit 2 means another agent holds an overlapping lease and names it: do not edit, message the holder. Renew at half the TTL; release with the final state word and evidence.
   - The ledger is append-only, hash-chained and Ed25519-signed; never edit it by hand. `synapse-pulse` reconciles it against GitHub and live sessions and raises one `COORD-DRIFT:` watchdog line for unclaimed PRs on claimed paths, expired leases, contradicted status and duplicate work. The human board is rendered by `synapse-board`; do not hand-append to it once the cutover lands.
   - The same commands are exposed as MCP tools (`coord_where`, `coord_claim`, `coord_who`, ...) by `synapse-mcp`. A lease is coordination, not authority and not a verification verdict.
   - Scope messages: never write to `agent://all`, which wakes parked agents (on 2026-10-27 one broadcast woke eight finished lanes, including a GPU-renting one). Get a lane's recipients with `synapse-claims list --agent-prefix <Lane>` (MCP `coord_lane`) and message each id.

## Mathematics and proof

Start with [omega-native-math](../omega-native-math/SKILL.md) for quantities, units, derivations,
statistics, symbolic checks and counterexamples. Use a verified native Omega unit or `omega-math`.
Implement a missing operation as a bounded pure seeded `.om` unit. Record the assumptions, precision,
compiler and artifact hashes, observed result and a failing control. Keep measurements and model
predictions distinct. Leave unsupported claims open.

Replay the exact certificate independently with `evidentia_kernel_v2 --verify-v2`. Check the theorem, dependencies and axioms, challenge a broken case and document the link to the executable. Compile, inspect and run the executable separately. Keep required legacy replay gates intact. If a tool demands new Lean, report the gap and hold that step.

## 2. Implement in the actual language

- **`.om` is the only forward first-party implementation language.** Remaining C, Rust, or shell is unfinished migration, never a justification to add new C/Rust/Python product logic. When retiring C modules, qualify `.om` replacements against independent test oracles, migrate real callers, and delete superseded C cleanly.
- If `omc` lacks a word or capacity needed for a real hardware or OS boundary, extend Omega in `omega-mv` with specs, negative controls, and matching updates to `omega-encoding` rather than falling back to C/Python wrappers.
- Historical Mac-model branch notes, Neuralese supplement rules, NL1R/NL3/NL4 latent boundaries, and migration logs live in [references/experiments-and-migration-logs.md](references/experiments-and-migration-logs.md).

## 3. Compile, execute, challenge

Use the target repository's documented commands. A host-only seed workflow on AArch64 Linux, in a disposable clone pinned to an exact revision, looks like this:

Current main source pin (checked 2026-11-05): omega-mv
`f4df82394e35893dcf1354dda69a2fe028d94bc1` (merge commit of
[#1022](https://github.com/aien-dev/omega-mv/pull/1022), x86efi `efi 14`; the only compiler change
after #1015; still current at main `2a1e6d29`).
`seed/omc/omc.om`: 18,224 lines, sha256
`0effe37afc4ddd0507151c9f2afa34b3e6774eae7006cbecd8c59f11bc386db7`;
`seed/out/omc`: sha256
`3ad9f10f64309e7acf8a725082b28e23a2a4aeb07e98322fb4dc0fcd8fc93194`, 625,676 bytes, equal to
`seed/out/omc.sha256`, and reproduced by `sh seed/omega-from-seed.sh` in a clean detached
worktree (`RC=0`). Example reruns at this compiler are in `omega-encoding` section 0. The earlier
main pins `d3d1b1bc7` (#1015, omc `b4f45121…9b55`), `9920aab14` (#994, omc `be8c5130…448a`), `3a163bc5e` (#857, omc `24caacf4…abb7`), `91c83438d` (#965, omc `2aec185d…d8d5`),
`bf54b19fa` (#923, omc `62775d2a…712b`, unchanged through `4376c2112`), `1db941627` (#970, omc
`7a8b84fc…`), the candidate pin `1fe5976d` (#911, compiler `d6290c76...6b84`) and older pins below
remain dated history.


```sh
git clone https://interplane.io/projects/omega-mv/repo.git omega-src
git -C omega-src checkout f4df82394e35893dcf1354dda69a2fe028d94bc1
cd omega-src || exit 1
git rev-parse HEAD
sha256sum seed/out/omc                        # compare with the pin you expect, recorded beforehand
if seed/out/omc < prog.om > prog 2> prog.err; then
    printf 'compile rc=0\n'
    chmod +x prog || exit 1
    if ./prog; then rc=0; else rc=$?; fi
    printf 'run rc=%s\n' "$rc"
else
    rc=$?
    printf 'compile rc=%s\n' "$rc"
    cat prog.err
    exit "$rc"                               # never execute failed or stale output
fi
```

- The program's return value becomes the process status, modulo 256. A trap exits with 100 plus its code. A nonzero status is not automatically a failure. Tell compiler refusal, runtime trap and intended result apart, and never run output left behind by a failed compile.
- Do not lose the status: no pipelines that hide it, and do not let `set -e` skip collecting an expected nonzero exit.
- Rebuilding with `sh seed/omega-from-seed.sh` rewrites tracked files, including `seed/out/omc.sha256`. Record the expected digest independently beforehand; the rewritten sidecar is not a trust anchor. A self-rebuild fixpoint proves consistency, not correctness and not diverse compilation (diverse double compilation is not on main; omega-mv issue #650 is open). At source `ec07d25d5506d33567adbd4d9b518177b7933bad` on 2026-10-26, the seed gate reproduced `499236398aabc652e2dae27fe4bdc4c5db3d3726314356e0dbef23e3345803ec`. Main later used `befb8199db8c4bca188a494dfaac2a6f0ee5c36fcea11188c75666c55fce8a1d`. Main `91b3c9326919faf1491e29ae9276929e8349b8c7` carried batch compiler `189ada82e00bb440cb41351bd252cc68c54a1b1050051cc42a1df700081c3b54` (contracts, capacity and f32 returns); its host qualification is `evidence/BATCH-189ada82/README.md`.
- Gate5 bookkeeping for any compiler change: since main `91b3c932`, `seed/omc/gate5.sh` writes current outputs to `build/seed/r5/evidence/`, never to immutable `evidence/SEED-0/omc/`. The living ledger `seed/omc/size-history.tsv` keeps the old history byte for byte, then one tab-separated row per compiler change (`rewrite change source_lines functions words sha256`). At `91b3c932` the last row is `RM2-capacity-f32` (`189ada82…`). Gate5 checks that the last row's sha256 equals the freshly built `omc`, and it never appends a row itself. So a compiler change adds exactly one row by hand, with values measured from the new build, in the same commit as the change. Never edit an older row to make the check pass, and never point the check back at `evidence/SEED-0`.
- Merged (2026-10-29): omega-mv#904 merged at `e2662fffbce1c21ef09da71c0d8808133a6af8ab`, carrying the source tested on 2026-10-28 at `7bce2a4fddc43268ac2af09cddc4a5a67d78312d`, compiler `1811d4047f118440cc35e995261af6768b606148cb17e18c42158afd15fcad58` (row `RM-batch3-current`, #896 #897 #898 #903). Main then moved to `62775d2a...712b` (row `FR9-acceptance-fixes`) with #923; at main `bf54b19f` the gate scripts below and `om/units.sh` pin `62775d2a`. The original `397346de` evidence stays historical. A reseed must also move compiler pins in `seed/json/tests/gate-json.sh`, `seed/wasm/gate-irwasm.sh` and `seed/spirv/gate-irspirv.sh`; TLS suites read `OMC_PIN` from `om/units.sh`. The seed/GATE5, current-language and diagnostic checks passed at the tested source. The integration also repairs `s2/mut/cyc.from` and `.to` to preserve the newer `check`/`next` prelude: before repair exact-once substitution matched zero times; after repair the same prohibited-recursion case catches the faulty compiler. An INVALID mutation setup is never a caught fault. Frozen C2 still has its six historical failures, while the separate capacity and batch2 manifests pass; do not call that frozen corpus PASS.
- Pin sites to move together when `seed/out/omc` changes (checked at main `91c83438daec0bdb88bf5c077cae10f3d15d365d`, 2026-10-31; every site there holds `2aec185d…d8d5`; list them with `git grep -l <old digest> -- ':!evidence'` and read each hit): `seed/out/omc` and `seed/out/omc.sha256:1`; one new `seed/omc/size-history.tsv` row; `om/units.sh:21` `OMC_PIN=` (enforced at :30 with `NOT_RUN: omc is not the pinned compiler`, exit 3); the files `om/units.sh` regenerates and `--check` compares (`src/omega_om_units.c:196`, `src/omega_native.h:18`, `src/omega_om_units.ident:1-3`, per its header :7-17); the parity runners' `OMC_PIN=` lines, each refusing with exit 3 on a mismatch: `om/evidence/parity/run.sh:17` (added by #761, checked at :22), `om/aarch64/parity/run.sh:15` (:20), `om/codec/parity/run.sh:12` (:17), `om/gpumath/parity/run.sh:13` (:18), `om/receipt/parity/run.sh:14` (:19); the IR gates: `seed/json/tests/gate-json.sh:9` `PIN=${JSON_OMC_PIN:-…}` (checked at :17), `seed/equiv/gate-irequiv.sh:9` `PIN=` (:10), `seed/nki/gate-irnki.sh:22` `pin=` (:24), `seed/spirv/gate-irspirv.sh:24` `pin=` (:26), `seed/stablehlo/gate-irstablehlo.sh:22` `pin=` (:23), `seed/tensix/gate-tensix.sh:33` `OMC_PIN=` (:86), `seed/wasm/gate-irwasm.sh:11` `pin=` (:12); `native/orig4/orig4.pin:14` `omc` (checked by `tests/orig4/run.sh:67`); plus prose mentions such as `om/evidence/README.md:63`, `om/receipt/README.md:64`, `om/quantity/README.md:45`, `om/codec/README.md`, `om/gpumath/README.md` and `neuralese/README.md`. At `91c83438d`, 25 tracked files outside `evidence/` name `2aec185d`; `CONTRIBUTORS.md` and earlier `size-history.tsv` rows keep `7a8b84fc` and `62775d2a` as history. Between `62d1d0d66` (2026-10-30, 11 files outside `evidence/` named the digest) and `4376c2112` (42 files), the train merges #971 (`f56a372ae`) and #972 (`f5c9bd89a`) added the aarch64, codec, gpumath and receipt parity runners, the equiv, nki, stablehlo and tensix gates and `orig4.pin`. Precedents: #965's merge `91c83438d` and #923's merge `bf54b19fa` moved all of these that existed then, and `82a399b9f` ("build(omc): batch 2 pin 2c824805") moved the `om/units.sh`, `src/` and `seed/out` subset. A draft that still adds `seed/spirv/gate-vkspirv.sh:29` `pin=` (omega-mv#876 head `8a1126f2`, open on 2026-10-31) adds one more site when it lands. Produce the new digest only with `sh seed/omega-from-seed.sh`, which runs om4 then stage1..stage3 and refuses unless stage2 equals stage3 (`seed/omega-from-seed.sh:43-60`, `PASS omc fixpoint`); a self-fixpoint is still consistency, not correctness. A PR branched before #761 (for example omega-mv#918, base `6999fa9e6`) or before #971 lacks some of these sites, and its stale pins elsewhere must be caught when it is brought up to date.
- At main `bf54b19f` (and the earlier candidate pin), `bash tests/gates/run.sh seed` also invokes
  `sh seed/omc/gate5.sh` after the seed build and host checks. Keep one size-history
  row for each distinct compiler change: the qty compiler and the check/next
  compiler have separate rows, even when they arrive in the same PR. A final
  matching row does not excuse omitting an intermediate compiler change.
- **Seed-chain bootstrap challenge (merged in [omega-mv #863](https://github.com/aien-dev/omega-mv/pull/863), merge `52eba8831aa0b8db9fa2f2e13289920be4fa85f6`).** The public command that rebuilds omc from the 408-byte seed without rewriting tracked files is `git clone https://interplane.io/projects/omega-mv/repo.git omega-mv && cd omega-mv && sh seed/challenge/run.sh` (Radicle since 2026-11-07; the frozen GitHub URL is history). The script extracts `git archive 369dbc96` (seed/rung0..4, seed/omc) into `build/seed/challenge/src`, then builds seed0 → hex1 → asm2 → om4 → omc stage1/2/3, where each rung is built by the freshly built rung below it. It checks every input and rung against `seed/challenge/expected.txt`, whose values were read from the committed files with `git show <pin>:<path> | sha256sum` (omc `2c824805…`, 325,524 bytes). Exit codes: 0 `CHALLENGE PASS`, 1 FAIL, 2 usage, 3 NOT_RUN (not AArch64 Linux, or pin missing). In a `git clone --depth 1` the pin is missing; first run `git fetch --depth 1 origin 369dbc96daa1684db2d7c2c7085bbf16b3fd77ee` (omega-mv `seed/challenge/CHALLENGE.md`, commit `d764f076`). `--tree DIR` and `--expect FILE` run negative controls. Observed 2026-10-27: a pass on the Spark from a fresh clone of merged main `52eba883` (challenge 0.53 s wall, chain 362 ms), and a pass on GitHub `ubuntu-24.04-arm` (chain 359 ms) together with three controls that fail as required (tampered hex1, wrong omc value, forged log). The public runner and result inbox are in [aien-dev/omega-seed-challenge](https://github.com/aien-dev/omega-seed-challenge): `challenge.yml`, the "I reproduced it" issue form, and `results/*.log` checked by `check-result.sh`. A pass is a fixed-output reproducibility match. It is not general self-hosting and not diverse double compilation, and a log check proves consistency, not that the run happened.
- Run the changed path and compare exact expected bytes, status and state; a successful compile proves nothing about behavior. Also exercise the failure or refusal boundary most likely to regress. If that is impractical, say exactly what was not run.
- Run a negative control: change an expected value or feed invalid input, and confirm the check fails. A verifier that also accepts its negative control has not established anything.
- Qualification case files (`.cases` in omega-mv) are executed by a conductor, not run directly. More than one conductor exists under `seed/qualification/`, and picking the wrong one looks like a failing gate. Read the conductor's `main` for its argument count first. Observed 2026-10-25 with compiler `734f0a39319fbfa930bcc62cb30dbf06d47d78e126372b74f5baf478e6126b61`: `seed/qualification/om2/gate.om` takes four arguments (`omc pinhash casesfile scratchdir`) and summarises as `OM2GATE PASS cases=N pass=N fail=N invalid=N not_run=N`; `seed/qualification/security673/gate669.om` accepts at most one argument and exits 90 under a four-argument call. A usage status such as 90 from a conductor is INVALID setup, never a qualified refusal.
- Executable contracts reuse that conductor. `seed/omc/contracts/contracts.cases` (44 rows) must end `OM2GATE PASS`. `seed/omc/contracts/mutant.cases` builds two broken compilers, one with enforcement disabled and one whose prover accepts any constant predicate, and must exit 1 with `OM2GATE FAIL cases=2 pass=0 fail=2 invalid=0 not_run=0` plus a `VERDICT … FAIL run exit=0 expected=109` line for each. For that suite, exit 1 with the exact verdict lines is the expected outcome; a pass means the negative control failed. `seed/host/check.sh` runs both.
- Capacity expansion intentionally changes three historical C2 refusals at main `91b3c932`: c2-00304 and c2-00675 (1025 names) and c2-00306 (513 functions). Report frozen `manifest-c2.txt` as 5873/5876 and run the additive `manifest-c2-capacity.txt` (3/3) separately; the pre-capacity compiler must fail that delta. Never edit the frozen manifest or call it a clean pass.
- C2 delta manifests (convention merged with omega-mv [#853](https://github.com/aien-dev/omega-mv/pull/853) as `4722cba58`, 2026-10-31; checked at main `d3d1b1bc` 2026-11-04): a compiler change that moves frozen C2 rows adds one additive manifest and never edits the frozen `seed/qualification/om2/manifest-c2.txt`. Main has four: `manifest-c2-capacity.txt` (3 rows), `-batch2.txt` (3), `-fpvreg.txt` (8, #853) and `-closerange.txt` (4, the #970 `close_range` delta, declared in [#1001](https://github.com/aien-dev/omega-mv/pull/1001) `2638a49bd`). The frozen manifest's failures must equal the union of the rows those manifests declare, each of which must pass; diff the two sets, a matching count alone is not enough. Register every new delta manifest in `current_c2_contract()` in `seed/omc/qualify-x86.py` (at main the list at lines 594-597 names all four) and in docs/X86-LINUX.md; #853 first shipped `-fpvreg.txt` without that registration and qualify-x86 reported its 8 rows as frozen-manifest FAILs. A diagnostic that legitimately differs per target goes in `seed/omc/x86-diagnostic-contracts.json` as an exact per-target entry (on main: `unroll-sum-diag.om`), never as a loosened comparison. #853 keeps f64/f32 names in V registers, and its int/float conversions can write d8..d15. PENDING, not merged (2026-11-04): [#865](https://github.com/aien-dev/omega-mv/pull/865) (head `25e264c6`, conflicting with main) is OM-2 only: it drops index checks implied by a constant-count `for`, and hoists at most seven loop constants into x20..x26, in function-mode units too; x27 (program-mode host-args pointer) and x28 (stack floor) are never hoist registers (`hzreg`/`hzcap`, note at omc.om's `poolc`). It adds `seed/omc/gate19.sh` to `seed/host/check.sh` (not on main): nine cases, six line-anchored source mutants, a function-mode register scan (objdump; x19, x27, x28, x29 never written) and a 64-program differential fuzz against a non-hoisting build; gate19 against omc `0d006207` must FAIL. #865 does not move C2 (VERDICT lines byte-identical across omc `0d006207`, `c4a34fc1` and `3c2a1277`), so it adds no delta manifest. A native binding may rely only on a unit never writing x19 or x29 and keeping sp balanced; the trampoline restores x20..x28 and d8..d15 (omega-bridge [#24](https://github.com/aien-dev/omega-bridge/pull/24), open draft, tests this with a direct trampoline probe and one mutant per restore pair). Update this note when #865 and bridge #24 merge.
- `seed/wasm/gate-irwasm.sh` and the OM-2 `gate.om` suites are merged but not in any `tests/gates/*.gate` manifest at main `19f014f21`, so `tests/gates/run.sh seed` does not cover them (omega-mv #790). Run and report them separately.
- A benchmark can need a seekable stdin. A checker replay that seeks back over its input 101 times exits 90 when stdin is a pipe, and the same command exits 0 when stdin is an opened regular file. Supply a file, and do not count the setup-status exit as a control result.
- Native callers of compiled Omega units are qualified per language, and only by execution. Since omega-bridge main `adb26cc654656926e76ab1839adae63e92909e88` (PR #18, merged 2026-10-26), `tests/native/run.sh` prints `NATIVE-CALL PASS` only after all seven required callers (`c`, `c-bti`, `cpp`, `python`, `rust`, `zig`, `go`) built and ran. A present toolchain whose build fails prints `NATIVE-CALL FAIL` and a missing toolchain prints `NATIVE-CALL NOT_RUN`; both exit nonzero. Check the refusal paths with `OMEGA_NATIVE_OMC=<pinned-omc> sh tests/native/test_build_failures.sh`: it injects failing Zig and Go toolchains, hides both for the missing-toolchain control, then requires the real Zig and Go callers to pass. It needs real Zig 0.13.0 and Go binaries (`ZIG`, `GO`) and prints `NOT_RUN` without them. The historical `evidence/native-call-v1/run.log` predates this runner and stays unchanged; do not cite it as a current all-caller PASS.
- Pending, not merged: draft omega-bridge#30 (head `1bb55976`, still open on 2026-11-04) adds an eighth required caller, `python-gen`: the Python `ctypes` module that `src/native.om` writes itself in Python mode (input led by the bytes `\0py\n`), checked by `tests/native/pybind.py`. Until it merges, quote the seven-caller rule above; a Python binding written by hand is not that caller.
- Since omega-bridge PR #26 (merged 2026-10-30 as `f637021f36f0cfff39240a62341a47e442ae05c3`) the native call generator also binds `edit`/`view` arrays of `f32` (4-byte, 4-aligned) and `ushort` (2-byte, 2-aligned, e.g. binary16 bits converted inside Omega), besides `ulong`/`uchar`; other array kinds (e.g. `view uint`) are still refused with exit 110 and the previous output left untouched. Check them with `OMEGA_NATIVE_OMC=<omc 734f0a39…> sh tests/native/kinds.sh` (C caller vs `_Float16`-computed values, six status-32 refusals, an `add -> sub` mutant that must fail; `NATIVE-KINDS PASS` rerun 2026-10-31 at `f637021f`, at bridge main `654305fa` and at bridge main `9532044e`; any other compiler prints `FAIL omc sha256`). The omc pinned by `tools/native` (`734f0a39…`, still the pin at bridge main `9532044e`) rejects functions that return `f32` (error 5); omega-mv omc `2aec185d…` (pin `91c83438`) accepts them (`seed/omc/tests/float/f32_return.om` compiles and exits 0), but bridge units must compile under the pin, so have helpers return `uint` bits and `bitcast` in the caller. First consumer: [aien-dev/ggml-omega](https://github.com/aien-dev/ggml-omega), a llama.cpp backend whose op kernels are Omega units; its per-op `test-backend-ops` table and end-to-end decode are its evidence, not the bridge's.
- **x86 native bridge target and compiler refresh (merged 2026-10-29; native x86 NOT_RUN):** omega-bridge [PR #37](https://github.com/aien-dev/omega-bridge/pull/37) (closed unmerged; #40, stacked on it, squash-merged its changes at `ed420fcbffa1ad83db78111deb836dd880ed891e`), commit `1109b46a19c98c650488d36b465d969de65e3d61`, adds explicit `tools/native --target x86linux OUT unit.om...` for hosted SysV AMD64 C/C++/Python/Rust/Zig/Go callers. AArch64 remains the default; all 150 baseline/output comparisons with bridge `0c4cb9ff` passed byte-for-byte. The generator/bootstrap build host is still AArch64. Do not infer the target from the build host. x86 freestanding refused (exit 110, before creating OUTDIR) until [omega-bridge#44](https://github.com/aien-dev/omega-bridge/pull/44) merged 2026-10-31 as `49b6963587cc625027a0445996e57841430f3c63`; since then `--target x86linux --freestanding` emits the pure-scalar binding with a SysV adapter on the caller's stack (trap anchor R12, owned-stack floor R15 = 0, no bound check), per that revision's `docs/NATIVE-ABI.md`.
  Both compiler baselines remain mandatory: `OMEGA_NATIVE_OMC` sha256 `734f0a39319fbfa930bcc62cb30dbf06d47d78e126372b74f5baf478e6126b61` builds the generator (still required at bridge main `ed420fcb`, `docs/NATIVE-ABI.md` lines 15-16). At bridge `1109b46a19c98c650488d36b465d969de65e3d61`, separate `OMEGA_NATIVE_X86_OMC` was pinned to candidate compiler SHA256 `badedbb0c6287887641fcd7e97301b43b5f82f2d7a2838bbe0d17547873108be`, omega-mv source `3e66b6744590cc72c623d8e09413b9072bcab36e`, source SHA256 `4b5392fffd25a3a37844ad8bb5138fbaada690be7dae95132614524bdb78a1e0`, then-pending [compiler draft #923](https://github.com/aien-dev/omega-mv/pull/923) (merged at `bf54b19f`). `OMEGA_NATIVE_OMC2` is unused for x86; do not substitute the candidate for the baseline.
  The tool prefixes only compiler input with `target x86linux`; source snapshots and `src=` identities retain original bytes. X86 export slots are six bytes, not AArch64's four-byte branches. The pinned private ABI uses negative frame slots, R12 for the caller frame anchor, R14 for the runtime table, R15 for the actual stack floor, and ESI/table slot 2 for nonlocal traps. Advanced host helpers refuse bare units; legacy read/write remain permitted. The adapter does not support CET shadow-stack enforcement.
  Run `python3 tests/native/x86/test_build_failures.py [EMPTY_OUTPUT]` with the cross-toolchain, guest Python and `QEMU_X86_64` environment documented in that bridge revision's `docs/NATIVE-ABI.md`. Its strict positive suite executes all six actual language callers (Rust 2021/2024), pointer statuses 32, signal reentry 33, stale identities, private symbols/TLS, traps, fixed-stack-floor and boundary/API mutants. A mismatched candidate must refuse before creating a fresh output directory and preserve existing output bytes. Failed Zig/Go and missing-toolchain controls must refuse aggregate PASS (#34). `tests/native/x86/prepare.py` records exact guest-Python package custody.
  **QEMU oracle preflight (MERGED 2026-11-05 as [omega-bridge#57](https://github.com/aien-dev/omega-bridge/pull/57), squash commit `8c4abda27b6c5d88c87b80d824528ac7883fdcc5`):** Ubuntu's `/usr/bin/qemu-x86_64` 8.2.2 (sha256 `120db995…`) fails 4 callers at bridge main `7af4d11`: c, go, rust and rust-2024, giving 312 PASS and 4 FAIL. The same main passes 316/316 under the receipt's QEMU 10.0.14, binary sha256 `fd7ae7768c1d698d387893688d28abde90512f1f445d171a1389110eb7c237ee`. 8.2.2 has two defects. It crashes internally reading `/proc/self/maps` (MAPERR addr 0x20). It also enters signal handlers with RSP+8 misaligned by 8, so the `movaps` stack stores in `omega2_vlen` fault inside the C caller's reentry handler. Before blaming the bridge for an x86 caller crash, check the emulator: set `QEMU_X86_64` to a 10.0.14 build per `docs/NATIVE-ABI.md`. Since bridge `8c4abda2`, the suite prints the QEMU path, sha256 and version, then runs `tests/native/x86/qemu_probe.c` (`maps`, `sigframe`). A failing mode prints `NOT_RUN QEMU-ORACLE-UNUSABLE <mode>`, and the run ends `NATIVE-X86 NOT_RUN` with exit 1 before any caller runs. That is a refusal of the emulator, not a bridge FAIL. Never weaken a caller to fit an old QEMU. The preflight was exercised on the PR head; it has not been re-run at merge commit `8c4abda2`.
  **Native execution mode (MERGED 2026-11-05 as [omega-bridge#60](https://github.com/aien-dev/omega-bridge/pull/60), squash commit `4ad48c456de95cacd6250295ce9a092537fc9643`):** `OMEGA_NATIVE_X86_EXEC=native` runs every x86 target program directly on an x86-64 host CPU instead of under `QEMU_X86_64`. `qemu` is the default and keeps its output unchanged. Native mode refuses a non-x86-64 host, and any other mode value is refused before a caller is built. It prints CPU model, hypervisor flag, kernel and `systemd-detect-virt`. The pinned AArch64 compilers need binfmt `qemu-aarch64` on that host. The suite never prints PHYSICAL; bridge `docs/NATIVE-X86-PHYSICAL.md` is the runbook and receipt format, and labels a receipt PHYSICAL only for `virtualization=none` with the hypervisor flag clear. EXERCISED on a VM only: GitHub runner (Xeon Platinum 8573C, `virtualization=microsoft`, run 41965785820) at bridge `95d7e0b6`: 319 PASS, 0 FAIL, `NATIVE PASS`; controls PASS; wrong-pin and mutated-compiler controls exit 1. That is VIRTUAL, not PHYSICAL. Physical native x86 remains **NOT_RUN**.
  **Historical EXERCISED, EMULATED only:** at bridge `81c7ec3d95469b8ae60b3cf6797068decc1900de`, with its old candidate pin `1f0fdef06574ffec782c164941114edcf51f36f9f9cd1e79bc0452dbcebb3322`, the aggregate command exited 0 under unpatched QEMU 10.0.14, source archive sha256 `c7230968906fdb5540d803e2af1f515e77590a414f2a4dbd3ec9ada3c47083d0`. Those command/runtime/tool/source receipts remain immutable in `evidence/native-x86/`; they do not qualify the refreshed pin. QEMU 8.2.2 produced signal and `/proc/self/maps` failures; the same callers passed with the newer oracle, without weakening them. Physical native x86 and GPU execution are **NOT_RUN**. These were unmerged drafts when recorded; the later merges are not deployment, Alpha or hardware qualification.
  **Historical EXERCISED, EMULATED only (2026-10-28):** at bridge `29087763accea55666ac7a4c14ecb37cef1c2be8` with candidate `f7752bc5c800e85c2393a08153786d0a6bc4516c9cea955fe27624228d6d1409`, the aggregate command exited 0, including both mismatched-pin controls; receipts remain in `evidence/native-x86-f7752bc5/`. The compiler's own full differential at `efd15c234afc584e1e67492e736cbb42806c2a7d` is FAIL (14,930 PASS, 60 FAIL, 10 NOT_RUN, 216 EXCLUDED). Never transplant those totals onto the repaired source.
  **Historical EXERCISED, EMULATED only (2026-10-28):** at bridge `1109b46a19c98c650488d36b465d969de65e3d61` with candidate `badedbb0…08be`, the aggregate command exited 0 (294 PASS lines, 0 FAIL), including both mismatched-pin controls; the previous candidate `f7752bc5` refused with exit 1 before creating OUTDIR. Receipts: `evidence/native-x86-badedbb0/`. The compiler's full differential at `3e66b674` was FAIL (14,936 PASS, 54 FAIL, 10 NOT_RUN, 216 EXCLUDED; omega-mv#923 `d5b445b7`). Those totals do not describe the newer candidate.
  **Merged refresh, EMULATED only (exercised 2026-10-28, merged 2026-10-29):** bridge [#40](https://github.com/aien-dev/omega-bridge/pull/40), merged at `ed420fcbffa1ad83db78111deb836dd880ed891e`, exercised source `8a9618fa2f4e623f332973fd12ab5c466e8356f7`, pins `OMEGA_NATIVE_X86_OMC` to `62775d2a391cfef7cde64e387655caa9809a267093112910ec76bfa568f3712b` (the omega-mv main compiler at `bf54b19f`), omega-mv source `7ab5fdd067884fd3044155084b39163da1be5c8a`. The generator baseline remains `734f0a39…`. Both the full six-language suite and `tests/native/x86/test_build_failures.py` exited 0, including failed/missing-toolchain controls and the real-toolchain positive case. Receipt: `evidence/native-x86-62775d2a.json`. The compiler's complete differential is separate; bridge success does not qualify it. Physical native x86 and GPU execution remain **NOT_RUN**.
  For current compiler acceptance, preserve frozen manifests and replay their pinned compilers. Use only the explicit accepted capacity/batch2 deltas for current C2 rows. Target diagnostic expectations are exact, source-hash-pinned records in `seed/omc/x86-diagnostic-contracts.json`, including required stack checks. Historical failed S2 mutation experiments remain recorded as FAIL; successfully replaying one does not turn it into a successful kill. Never transplant old failure totals or erase their transcripts.
  Full run at `7ab5fdd0`: 15179 PASS, 4 NOT_RUN, 222 EXCLUDED, no FAIL cases; aggregate FAIL because of NOT_RUN. All three original large-input SHA cases passed. The isolated text-write driver addition at `00ebdee8` passed both formerly unrun text-write cases plus exit/encoding controls (5 PASS). The remaining two cases are invalid-fd ioctl checks affected by QEMU's ENOTTY versus native EBADF. The compiler binary is identical across these runs. Receipt: omega-mv `evidence/x86_current_acceptance.1db7902db393b0e4e56e93af8f136133b05663cac58e712c219d84c43fc120b1.json`. This is not native x86 qualification.
- ABI-v2's `tests/native/v2/run.sh` has the corresponding terminal refusal since bridge
  `0c4cb9ff980af278890b231b994eaede4dc7621c` (#34, 2026-10-28): actual failures take precedence,
  otherwise any missing required toolchain emits `NATIVE-V2 NOT_RUN` and exits 1.
  `python3 tests/native/v2/test_verdict.py` passed all five compiler-free tests on that pin;
  these execute the real terminal shell suffix, not upstream detection or native callers.
  The separate full native-v2 run above exercised detection and the new missing-toolchain verdict.
- **omega-bridge#54 (merged 2026-11-05 `d1124611`; observations from 2026-10-31):** `tests/native/v2/run.sh` needs `OMEGA_NATIVE_OMC` (734f0a39…) and `OMEGA_NATIVE_OMC2` = the omega-mv#1008 compiler (3988c31f…); its section 11 runs the `--host` refusals and the C and Rust callers of `tests/native/v2/host/hfile.om`. Observed at `c7f432cd` on AArch64 with zig 0.13.0 and go 1.27.3 on PATH: rc 0, 72 PASS, `NATIVE-V2 PASS (not run: none)`; `tests/native/run.sh`: `NATIVE-CALL PASS (not run: none)`. Negative control: removing the source scan from `fn unit` lets a parenthesised `geteuid` through without `--host`, and the suite catches it. The v1/v2 byte-identity baselines on bridge main were stale (#26's f32/ushort kinds changed every unit's Python output), so `v2/run.sh` failed on main until the baseline fix (omega-bridge #55, merged `fa8581e8`; #54 carried the same fix to `74fcd43`). The x86 suites fail identically on main and on #54 on this host (no x86_64 cross g++, `OMEGA_NATIVE_X86_PYTHON` unset): NOT_RUN, not caused by #54. No CI runs the native suites.
- MERGED (omega-bridge #27, merged 2026-11-05 as `077d3d22`; the results below were recorded on branch `feat/native-darwin` @ `362c6d0fb857e9068557bc244a7046051e47fb41`): the C file that `src/native.om` generates also builds on macOS arm64 (Mach-O) and refuses to build there with `#error` for any unit whose code makes Linux system calls (host words). Generation stays Linux AArch64 only (main's `tools/native OUTDIR unit.om ...`, pinned omc `734f0a39…6b61`). The macOS check has two steps: `OMEGA_NATIVE_OMC=<seeded omc> sh tests/native/macos/run.sh bundle DIR` on Linux, then `sh DIR/run.sh run DIR` on the Mac, which must print `NATIVE-CALL-MACOS PASS` (exercised once on macOS 26.6.2, Apple M2, clang 17). It covers the C and Python callers, byte identity, no x18, the add->sub mutant and host-word refusal. C++/Rust/Zig/Go, ABI v2 and BTI on macOS are NOT_RUN.
- Compiler changes need the repository's referee and wrong-word-mutant checks, not just a self-fixpoint. Before running any gate, read its prerequisites, device requirements and whether it writes receipts.
- Local model verification, 2026-11-06 (unmerged branches):
  [aienux `e5669dd`](https://github.com/aien-dev/aienux/tree/e5669dd1648e1b733f2547c57a5b1110fb918969/native/omega/allen/LOCAL-MODEL.md)
  composes Allen's lifecycle with aien-train's model and UEFI I/O. Its opt-in
  `build-local-model.sh AIEN_TRAIN OUT.EFI` requires compiler SHA-256
  `3ad9f10f64309e7acf8a725082b28e23a2a4aeb07e98322fb4dc0fcd8fc93194`.
  Rebuilding produced the tested image SHA-256
  `be33b905f949d6dab036d3452a248d8fef6bc97695d9de0ca7d173221d136060`.
  [Receipts](https://github.com/aien-dev/aienux/tree/e5669dd1648e1b733f2547c57a5b1110fb918969/evidence/OMEGA-LOCAL-MODEL/macbook-20261106)
  record eight greedy tokens matching the Linux reference on an M2 MacBook,
  invalid-frame refusal, a truncated checkpoint returning 10 without readiness,
  HTTP streaming and cancellation. It is an x86-64 firmware application in
  QEMU, with no Linux guest, not the standalone Aienux kernel or native ARM64
  firmware. One eight-token sample took 110.04 seconds; no speed qualification
  or small-model capability replacement follows. The Mac host adapter's
  `tools/omegallm-ui/check.py --port 8099 --output RECEIPT` passed eight HTTP
  checks and a repeat after VM pause/resume; the same command with port 8098
  checks the Linux path. These are test-oracle commands, not product Python.
  Full repository suites and automated browser interaction were not run.
- For the merged IR/wasm backend above, run `nice -n 19 sh seed/wasm/gate-irwasm.sh`.
  Node v24.21.0 is a read-only wasm validation/execution oracle only; never use Node to generate
  IR or wasm. The production path is `.om -> omc ir -> irwasm.om -> wasm`, with no Node runtime
  dependency. Observed at that source: `PASS parity cases=129 units=13 traps=29; every export exercised`,
  byte-identical repeat translations, add-to-sub mutant rejected by the parity checker (exit 1),
  and named parse/type refusals with empty stdout. Retained logs/artifacts live in
  `evidence/IRWASM-20261026/`. That backend gate did not exercise a browser or GPU/Alpha qualification.
  Compiler sha256 is `befb8199db8c4bca188a494dfaac2a6f0ee5c36fcea11188c75666c55fce8a1d`;
  its om4-built and self-built fixpoint agrees. Re-exercised at tested head
  `0e81d5a6f990000f1dca50f05f0c6050f7cdf9a5` before #787 merged: seed and om-units
  gates passed and the independently pre-recorded compiler digest matched the rebuild.
  The older pin/fixpoint above remains dated history.
- The site integration merged through [aienos.com #109](https://github.com/aien-dev/aienos.com/pull/109),
  merge `a6aec5e2628804abd27101ba184d7a319f95774e`; #108 closed as superseded.
  `sh om/hive-page/gate-fresh.sh` exercises the native/wasm boundary table; the site check regenerates
  wasm without Node and the existing x86_64 CI test only hashes the artifact. Earlier #108 Chromium
  synthetic-feed fixtures exercised four wasm states and corrupt-module fallback to `js`; those
  dated receipts remain on #108, not in the #109 main tree. The helper source and wasm artifact
  were carried over byte-identically. Merge status does not establish deployment or trusted clocks.
- Record the source revision, the compiler, source and binary hashes, the exact command, the platform, expected versus observed result, and the limits. A local smoke run is not repository qualification, not a merge and not a deployment.
- Seed gate integrity, merged: [omega-mv PR #789](https://github.com/aien-dev/omega-mv/pull/789) (head `7d272895`) landed in train r5, main merge `19b8340d` (2026-11-02). Build `build/omegese/omegese`, `build/omega_emit/omega_emit` and `build/checker2/checker2` before standalone `seed/host/check.sh`. A missing oracle returns `NOT_RUN` with status 3 before any rebuild, never host PASS (observed 2026-11-04 at main `d3d1b1bc`: `sh seed/host/check.sh` without the oracles printed `NOT_RUN gate-ir: required C oracles not built`, exit 3). `tests/gates/run.sh seed` builds these oracles and runs the seed chain, `seed/host/check.sh` (IR comparison including the mul-to-add mutant, native host tests, original-fixture comparison) and `seed/omc/gate5.sh`, and fails on any `SKIP`. Run host builds at `nice -n 19` with `MAKEFLAGS=-j2`. The merge does not run the Spark/GB10 operator bundle; host checks do not substitute for it.
- The corrected original-fixture obligation is `seed/host/original-fixtures.tsv`: 62 exact paths and observed parent statuses, not a filtered list whose denominator may silently shrink. Missing, duplicate or malformed obligations and common compiler refusals must fail. Exercise `nice -n 19 python3 seed/host/test_gate_integrity.py` for the fail-closed controls (observed 2026-11-04 at main `d3d1b1bc`: `Ran 11 tests`, `OK`, exit 0).
- The corrected zero-disk-secrets gate checks every tracked path (including forced additions in generated directories), plus untracked paths outside root `build/` and `.git/`, preserves pathname boundaries, refuses enumeration errors and never reuses a cached absence-of-secrets result. Its offline controls do not establish an authorized Spark operator bundle.
- Pinned `aien-test` verifier sources must be built from a trusted directory outside the candidate tree (`RUNNER_TEMP` in GitHub Actions), with an explicit separate target directory. Cargo loads configuration from its current directory and ancestors even with `--manifest-path`; source pins alone do not exclude a candidate `.cargo/config.toml`. Cache dependency registries/git only, never the compiled verifier target from a candidate run. Challenge both PR and Alpha commands with a candidate rustc-wrapper and a trusted-source negative control. This workflow correction is merged in [sovereign-core #771](https://github.com/aien-dev/aien-sovereign-core-mv/pull/771), merge `2369d7c8`; that source status does not assert deployment of local verifier services.
- om/tls coverage commands (merged: omega-mv #862 `audit/tls-coverage`, landed in train #979 `4376c211`; observed at main `91c83438`, omc sha256 `2aec185d4ed6d7a6a5779ed656b4e56904742bde5551b02893fb5f73916ad8d5`, two pins before the current `9920aab1`; not rerun at `24caacf4` or `be8c5130`). `sh om/tls/test/wycheproof/ledger.sh WYCHEPROOF_DIR LOGDIR` accounts for every test of every C2SP/wycheproof `testvectors_v1` file at `d17cc89f` (347 rows in `ledger.tsv`) as pass, fail, na (with the written reason), not_run or unexplained, reading `LOGDIR/SUITE.log` from the primitive suites (`aesgcm chacha sha2 x25519 ec rsa mlkem ecdh`, each `sh om/tls/test/SUITE/run.sh OMC`); exit 0 PASS, 1 FAIL (a failure, an unexplained test or a ledger error), 3 NOT_RUN (applicable tests absent). A skipped or absent suite is NOT_RUN, never a pass. `sh om/tls/test/wycheproof/ledger-nc.sh WYCHEPROOF_DIR LOGDIR` is its negative control: a deleted row, a planted `FAIL` and an altered header sha256 must each make the ledger exit 1. Observed 2026-10-31 at main `91c83438` with omc `2aec185d`, Spark cores 5-9 at nice 19: all eight suites exit 0 (`SHA2 PASS`, `CHACHA PASS`, `AESGCM PASS`, `X25519 PASS`, `EC PASS`, `RSA PASS`, `MLKEM PASS`, `ECDH PASS`, every mutant detected); `ledger.sh` exit 0 with `WYCHEPROOF-LEDGER PASS files=347 tests=145057 pass=13804 fail=0 na=131253 not_run=0 unexplained=0 errors=0`; `ledger-nc.sh` exit 0, each of row, fail and header `rc=1 detected`; control: `ledger.sh` with an empty LOGDIR exits 3 (`WYCHEPROOF-LEDGER NOT_RUN ... pass=0 ... not_run=13804`). `sh om/tls/test/bogo/run.sh OMC BORINGSSL_DIR GO` builds the pure-.om BoGo client shim and the pinned BoringSSL runner (`om/tls/test/bogo/PINS`: commit, Go version, URL and sha256; Go is a test oracle only) and prints `BOGO-RESULTS tests= pass= fail= na= skip=` plus `na-reason`/`fail-reason` lines. `na` is only two runner-side refusals of a TLS 1.3-only client (`tls12-only`: runner MaxVersion below TLS 1.3; `record-301`: BoringSSL demands 0x0301 on the initial record, which RFC 8446 5.1 does not require); na is never counted as a pass. The runs use `-loose-errors`, so expected-failure tests pass on any error; the negative control therefore re-runs passing candidates without `-loose-errors`, keeps only success-expecting ones, runs them against an echo-corrupting shim and requires `BOGO-NC ... still_pass=0`. Exit 0/1/3 as above. The runner's leaf certificates have an empty subject with a non-critical SAN, which `x509.om` refuses per RFC 5280 4.2.1.6, so run.sh applies `runner-critical-san.patch` to the runner fixture by default; with `BOGO_UNPATCHED=1` handshakes using those leaves fail with `X509_ERR_MALFORMED` (an explained policy difference, not a pass). The BoGo run was not rerun for this refresh (NOT_RUN): heavy runs go to GitHub `ubuntu-24.04-arm` runners, not the Spark.


- Detailed historical logs for seed tools, SPIR-V, Aienux SMMU/NVMe paths, CUDApp, Omega NG IR (`ΩIR`, arena/no-caps gate, `ng a64`), and pin-migration checklists live in [references/ng-and-backend-history.md](references/ng-and-backend-history.md).

## 4. Effects and authority

- A proposed program or effect description does not authorize running it. Confirm capability and privilege at the execution boundary. Model confidence and semantic identity grant no authority.
- Do not weaken a gate, add a new trust path, publish secrets or fabricate hardware receipts. Never edit a historical receipt to make a new claim pass.
- Keep private machine targets, addresses, usernames and home paths in ignored local configuration. Keep intentional public attribution intact.
- Hardware and live services need the operator's current authorization procedure. Host and emulator checks never qualify hardware. Machine-specific operator rules belong in that machine's local instructions, not in public guidance.
- Use the independent-first review rule in [the standing rules](../../rules/rules.txt) for every Omega work item. Escalate hard-to-reverse changes to authority, protocols or gates, contradictory evidence, and two distinct failed fixes for additional scrutiny. A model review is not an execution receipt.
- For the native GPU swarm, follow the [realization-record evidence boundary](../omega-communication/SKILL.md#native-gpu-realization-records-2026-10-28). A unit test calling an isolated cache or selector is not proof that the existing runtime records the selected code. Exercise the actual generated binding and consuming cache/command-list path, with stale-generation, wrong-artifact and missing-qualification controls. Keep device and whole-model tests NOT_RUN until their authorized execution; never populate production candidates from synthetic host records.
- **2026-11-28 Audit Standards (mandatory across every `/swarm`):** Before merging receipts, README evidence tables, or release notes, run `omega-receipt-lint` (`skills/audit-receipt-linter/SKILL.md`) to enforce RLWE/BFV/FHE HES 128-bit floors (`N >= 2048`, `4096` for `Depth >= 2`, or `PROTOTYPE_ALGEBRA_ONLY`), ZK-STARK extension-field challenges (`F_{p^2}+` for 64-bit fields) + dual `conjectured_soundness_bits`/`proven_johnson_bits` (`< 100` bits tagged `PROTOTYPE_ONLY`), Lean 4 `0 sorry` / `0 native_decide` / core axioms only / broken-model negative controls, GPU `MICROKERNEL_SASS_PASS` vs `FULL_WORKLOAD_GPU_PASS` + `XID_DELTA=0`, and HTTP 200 verification on every referenced external URL (including `interplane.io` and GitHub mirrors).
- **Fix it, don't file it** (Drake, 2026-10-25). A defect you can reproduce is a defect you chase in the same piece of work, including one you found while reviewing someone else's lane: read the code, build the smallest reproduction, change it, prove it, ship it. Reporting a blocker you have not tried to fix, or handing a reproduced bug to an "owner", is unfinished work. Stop only for a real external gate (authorization, a user decision, an exhausted check) and name it after the attempt.

### NVIDIA tools and licensed inputs (provenance)

Hardware facts for NVIDIA back ends follow `PROVENANCE.md` in aien-dev/CUDApp (CUDApp#110, merged as `a8878c955ac16c7b507a46e530e4ca102b935b9a`) and aien-dev/omega-mv (omega-mv#874, merged through the train omega-mv#972 as `f5c9bd89ae604a65d7c777a5739c176f41a036ec`; present at omega-mv main `91c83438daec0bdb88bf5c077cae10f3d15d365d`, omc sha256 `2aec185d4ed6d7a6a5779ed656b4e56904742bde5551b02893fb5f73916ad8d5`), which quote the clauses (CUDA Toolkit EULA, January 2025 revision, §1.2(1), §1.2(8), §1.1.2(4), §2.1; NVIDIA driver licence §2.1, §2.2; MAX License §1.4, October 21, 2026). Engineering rule, not legal advice:

- Cite public documentation (PTX ISA, CUDA Binary Utilities, open-gpu-doc), permissively licensed source (NVIDIA open kernel module headers, Mesa NAK/NVK, LLVM `ELF.h`, CUTLASS) or a chip receipt for each fact.
- `nvcc`, `ptxas`, `cuobjdump` and `nvdisasm` are proprietary, internal-use SDK tools. Run them only on inputs we wrote (our probe kernels, our encoder's bytes), only for NVIDIA targets, and record the version and command. Never ship or wrap them.
- Never disassemble, extract or read the machine code of an NVIDIA binary: libcuda, cuBLAS, cuDNN, TensorRT, NCCL, driver, firmware, or cubins inside NVIDIA libraries, on any machine including rentals.
- Never carry a fact learned from NVIDIA tool output into a non-NVIDIA back end.
- Never give MAX source to an AI system to build a substitute for MAX; reading it to interoperate is allowed.
- Record every stored NVIDIA-tool listing in the repository's `PROVENANCE.md`. A golden copied from tool output is a regression pin, not independent evidence.
- In public text, describe the work as independently implemented from public documentation and open source, checked with NVIDIA's tools on my own code. Avoid "reverse-engineered NVIDIA's compiler/driver", "CUDA clone" and an unqualified "byte-identical to nvcc".

### Aienet M1 loopback microjobs (aien#24 and open-humanity#52, merged)

Source of truth: `docs/GOAL_MICROJOBS.md` in aien-dev/aien at
[`c149760e`](https://github.com/aien-dev/aien/blob/c149760e8722ed943abcc5e3c7a33e2065b4036c/docs/GOAL_MICROJOBS.md)
(aien#24, merged 2026-10-31), sections "Canonical Aienet-0 adapter (M1)" and "M1 loopback execution
and interruption acceptance". Rules an agent must keep when touching that path:

- **Canon framing.** `canon emit` takes the 17-word header, one 23-word node, its `101` status and
  the `4 …` binding record, and writes `document[640] || payload[15] || dag_digest[32]`. `canon ingest`
  takes `document[640] || MJR1[404] || AN0V[236]` plus a 23-word ASCII record. Words 15..18 (objective)
  and 19..22 (effective operand) come from the trusted header and from `recovery.om` replay of the
  trusted plan+journal, never from the submitted document or bundle. Success prints exactly two
  events, RESULT and then VERIFY. Refusals are `CANON_<NAME>` with exit 2..26.
- **External sealing.** `aienet0-run bundle --keys DIR --out job.an0b --document FILE --payload FILE`
  (open-humanity#52, merged as
  [`4cbf6526`](https://github.com/aien-dev/open-humanity/commit/4cbf6526458b9251cd48e0a41946a1112de4c279)):
  both flags together, never mixed with shape flags. It signs the unchanged bytes and self-admits them
  with `admit_bundle` before writing output. It validates bytes, not provenance. Protocols pin stays
  `7bfb4ee2`.
- **P-256 stays in Open Humanity.** `canon.om` verifies no signature. The caller runs
  `aienet0-run check` against its pinned executor and verifier keys before ingest; passing ingest alone
  is not authenticated completion. Omega P-256 verification is not claimed, and `canon.om` handles
  only the one-node COMPUTE/MATMUL Aienet-0 shape. It is not a general DAG serializer.
- **Pinned recompute.** `run.sh` requires the recompute binary SHA-256 `d2cd7382…ea12`, the canon
  binary `4d7d2a0b…2b1b` and the canon sources by git blob id. `recovery-build.sh` and
  `canon-build.sh` refuse any omc other than `2c824805…` (exit 3, `BLOCKED`).
- **Crash guards.** The sequencer persists and `sync`s the signed bundle before it proposes DISPATCH,
  and resends using the worker's durable `--retry` state. After a crash, recovery compares an
  already-persisted RESULT field by field with the canonical one (mismatch: Omega exit 33) and appends
  only the matching VERIFY. It never re-dispatches or replaces a completion. Refusals: stale generation
  14, changed operand 24 (checked first), objective 23. The kernel refuses duplicate completions
  (wrong state, 33).
- **`recovery.om`** reads `1\n` followed by the unchanged plan+journal bytes, applies every CORRECT
  and emits the 40-word effective header/node. It has the kernel's 262144-byte buffer: input of
  262143 bytes or more exits 3, and the prefix is not counted.
- **Acceptance:** `tests/goal_microjobs/aienet-m1/run.sh FRESH_DIR` with `OH_TREE`, `PROTOCOLS`,
  `OMEGA_WORKTREE`, `RECOMPUTE_OMC`, `SHA_OMEGA_TREE` and `CANON` set (full command in the doc). It
  writes `summary.tsv`, `mutants.tsv`, `pin-refusals.tsv` and `capacity.tsv`. aien#24 reports
  32 PASS / 0 FAIL and 7/7 mutants KILLED: HOST_TESTED, loopback only.
- **Shell status.** `sequence.sh`, `run.sh`, `canon-build.sh` and `recovery-build.sh` are migration
  adapters under [aien#22](https://github.com/aien-dev/aien/issues/22) (open). Admission, folding and
  RESULT-identity decisions are Omega (`kernel.om`, `canon.om`, `recovery.om`). P1 two-machine, P2
  federation, Core TUR settlement, GPU, hardware and deployment are NOT_RUN.

## 5. Communicate and learn

Follow `omega-communication`. Keep proposed, implemented, exercised, qualified, merged and deployed separate. A receiver needs the minimum sufficient definitions, inputs, constraints, evidence and open uncertainty, not the whole conversation. Never drop a prerequisite just to make a handoff shorter.

When an error repeats:

1. Stop repeating the failed pattern.
2. Reduce the problem to a runnable counterexample.
3. Work out whether the syntax, a compiler limit, a protocol, an authority or the expectation itself was wrong.
4. Check the authoritative source.
5. Make one targeted correction.
6. Rerun the counterexample and the negative control.

Record only the verified causal lesson, with its pin and the condition that would invalidate it. Never turn an untested workaround into an unconditional rule.

## 6. Keep the guides current (part of every task)

Facts that can be derived are generated, never typed. Prose is written once, by the agent whose change
makes it untrue (Drake, 2026-11-11: nothing in the stack is maintained by hand).

**Generated:**

| Fact | Source | Where it appears |
|---|---|---|
| The pinned omega-mv commit and omc sha256 | the selected MCP release, imported into `PIN` for replay | `pin` blocks; `examples/gate.sh` reads `PIN` |
| Keyword-table words and their forms, host words, compiler errors, traps | `data/reference.tsv`: omega-mcp's `data/reference.json` for the pin, flattened by `tools/jflat.om` | `words`, `hostwords`, `errors` and `traps` blocks |
| Example counts, and the example named for each error and trap | the tracked files under `examples/` and `skills/*/examples/` | `examples`, `gateline`, `errors` and `traps` blocks |
| The skill list and each skill's use | the frontmatter of `skills/*/SKILL.md` | `skills` blocks |
| The agents' instruction files (the `CLAUDE.md`, `AGENTS.md` and `RULES.md` files a machine names) | `rules/rules.txt` plus the machine's unpublished overlay, same format | rendered by `tools/rules.om`, installed by `tools/install.sh` |
| Another repository's current head | its Radicle state | never written here: read its interplane.io page or `rad inspect`; the records are generated from Radicle state by the landing tools |

A block is the lines between `<!-- gen:NAME -->` and `<!-- /gen:NAME -->`. Never edit inside one.

Commands, in the repository root on a Linux AArch64 host with the omc that `PIN` names:

- `tools/check.sh OMC` is the guide gate, run beside `examples/gate.sh OMC` on a fresh clone at every
  landing. It builds the tools with OMC and fails when a block differs from its sources, when a pin or
  a derived count is typed outside a block (`git ls-files | build/guides check`), or when
  `rules/rules.txt` is malformed or holds something private (`rules lint`); it also runs each check's
  negative control.
- `tools/regen.sh OMC [OMEGA_MCP]` imports the lock and reference from one MCP revision.
  Use `OMEGA_MCP_REV` for an exact candidate or replay. Keep these identities in receipts.
  Follow [active compiler selection](../../docs/OMEGA-STACK.md#active-compiler).
- `tools/install.sh` installs the skills, and on a machine with an overlay the instruction files, from
  Radicle main at a recorded head; `--check` reports an installation that is behind or edited. The
  landing tools' `desk-publish.sh` runs, after its OK line, the records step and then `land-hooks.sh`:
  - Record enrolment (records step, under `records.lock`): when the landed repository has no registry
    row, it is added at the end of the first table of `RIDS.md` (name, RID, branch and head from
    Radicle) only if Radicle says it is public, its sole delegate is Drake's node key and no deny rule
    matches. Otherwise one `ALARM ENROLL_REFUSED` line naming the failed condition goes to the
    landing's records receipt and the hive BOARD, and nothing is enrolled. The push stands either way.
  - The `land-hooks.sh` hooks start detached, coalesced and one run at a time each; none can fail or
    slow the landing, and each run is an OK or ALARM line in `~/handoffs/radicle/land-hooks/land-hooks.log`:
    - `harness`: a landing of omega-harness on main runs the landed head's own
      `tools/install.sh --omc auto --rev <landed head>`; a nonzero exit is posted to the hive BOARD.
    - `hub`: every landing on a default branch brings the Pi hub's Radicle seed (the
      `https://www.aienos.com/rad/<RID>.git` mirror) up to the public registry rows plus the landed
      RID, checking visibility, delegates and refs before any hub change and again after the fetch,
      then comparing what the public URL serves with the signed head. An ALARM also goes to the BOARD.
    - `disk`: every landing, on any branch, runs `disk-alarm --quiet`, which samples the Spark's free
      disk and writes its own ALARM line to the hive BOARD when space is low or falling fast; it never
      deletes anything.
  Nothing runs on a clock.

**Written by people and agents** (the tools copy it byte for byte and never reword it): how the
language, compiler and tools behave and why; method and workflow; rules and their reasons; and dated
observations (what was run, with which compiler, on which date, and what it showed). A dated
observation may name the compiler it ran on and the counts it saw. A sentence that states the current
pin, a current count or another repository's current head does not belong outside a block.

Where prose lives:

| You changed | Rewrite the prose in |
|---|---|
| Omega syntax, keywords, types, traps, limits, error codes, host or device words, or the compiler | `omega-encoding` and `writing-omega`; add or update the program in `examples/` so the gate keeps the rule true at every pin. A new pin is `PIN` plus `tools/regen.sh` |
| Build, compile, gate or verification commands, or the seed procedure | `omega-harness` sections 3 and 4 |
| Conversion, encoder or bridge behavior, or what it supports | the conversion note in `omega-harness` section 2, and the README |
| Status vocabulary, receipts, report or handoff conventions, wire formats | `omega-communication` |
| Repository purpose, ownership, names, archive state, plan authority, merge or Alpha policy, a resolved or new contradiction | `aien-repositories` |
| Any project repository's purpose, status or links, or a new repository | that repository's row in `compiler/inventory.tsv` of the sovereign-intelligence repository (`https://interplane.io/projects/sovereign-intelligence/repo.git`; columns name, rid, description; core tier in `compiler/order.tsv`), in the same piece of work. Heads and branches in its `repos.tsv`, README and served `/si` are generated from Radicle (since SI main `ba770327`, 2026-11-11); never type one |
| A new source of hardware facts, a new use of an NVIDIA SDK tool, or stored NVIDIA-tool output | that repository's `PROVENANCE.md`, and section 4 here if the rule changed |
| A standing rule for agents | `rules/rules.txt` (public) or the machine's overlay (private or machine-specific) |

How to do it:

1. Rewrite the prose in the same piece of work as the change, and remove any rule the change made
   untrue; do not just add a contradicting one.
2. If an example or expected output changed, rerun it and record what you observed. Never copy a
   predicted result into the guide.
3. Land on omega-harness main (`https://interplane.io/projects/omega-harness/repo.git`) with a receipt: on a fresh
   fresh clone of the exact head that fast-forwards from main, run `examples/gate.sh` and
   `tools/check.sh` with the pinned omc plus a wrong-compiler control, write the landing receipt
   (commands, exit codes, pins, log sha256) before the push, then confirm the new head on
   https://interplane.io/drakestapleton/omega-harness with its HTTP status. GitHub is not a route
   (section 1).
4. If you cannot change the guide, file a Radicle issue on omega-harness saying exactly what is now
   stale (`rad issue open`), and say so in your report. Silence is not an option.
5. Your final report says which guides you changed, or that no guide was affected and why.

### 6a. Authoring & Verifying Skills on macOS (2026-11-28)
- **Single-line double-quoted descriptions only:** Write `description: "..."` (`<= 165` chars) on one line in every `SKILL.md`; `tools/guides.om` does not unwrap YAML folded `>-` / `|` blocks and renders them literally in `<!-- gen:skills -->` tables.
- **Progressive disclosure with `references/`:** Keep operational `SKILL.md` guides focused by moving verbose pin histories and historical dossiers into `references/*.md`. Run `git add skills/*/references/` before `git ls-files | guides gen|check`, and keep an ISO `YYYY-MM-DD` date on any heading whose sub-section cites historical pins or counts (a heading's date resets at the next `##`/`###` heading).
- **Local macOS `guides.om` verification:** Prepend `target a64macos` on line 1 when checking locally with `~/.local/bin/omc`:
  ```sh
  { printf 'target a64macos\n'; cat tools/guides.om; } | ~/.local/bin/omc > /tmp/guides-mac && chmod +x /tmp/guides-mac && codesign -s - -f /tmp/guides-mac && git ls-files | /tmp/guides-mac check
  ```
  Note: `tools/rules.om` hits `error 12` under `target a64macos` and still requires Linux AArch64 `omc` (`tools/check.sh`).
- **CLI smoke check:** Run `(cd cli && npm test)` after adding, renaming, or editing skills before landing on Interplane and syncing GitHub.

### 6b. Antigravity CLI (agy) 4x Custom-Agent Quota Guardrail (2026-11-28)
- **Avoid the 4x custom-agent multiplier (`google-antigravity/antigravity-cli#1890`):** Starting in `agy 1.5.17`, custom agents (`agy --agent`, `agy acp --agent`, `.agents/agents/*`, plugin-bundled agents, and their subagents) draw **4x** Gemini 5-hour and weekly quota per token, while the default agent and built-in agents stay at 1x.
- **Standing rule:** Never invoke `agy` or `agy acp` with `--agent`, and never create custom agent definitions under `.agents/agents/*` or `~/.gemini/*/agents/*`. Put persistent rules in `AGENTS.md` / `GEMINI.md` and domain workflows in on-demand `skills/<name>/SKILL.md`.
- **ACP `systemPrompt.append` observation (`agy 1.5.19`, `2026-11-28`):** A 0-prompt `agy acp` `session/new` without `_meta` logs `Creating new cascade trajectory (agentScript=false)`, whereas sending `_meta.antigravity.systemPrompt.append` logs `agentScript=true`. Live per-token quota multiplier measurement for `systemPrompt.append` alone remains `NOT_RUN` (baseline `agy -p "/usage"` moved across all 15 samples under concurrent sessions); measure in an isolated quiet window before assuming 1x or 4x.

## Sources

- Shared public rules: https://www.aienos.com/agents/RULES.md
- Repository contract: https://interplane.io/drakestapleton/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/AGENTS.md
- Seed construction: https://interplane.io/drakestapleton/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/seed/omega-from-seed.sh
- Language: https://interplane.io/drakestapleton/omega-mv/blob/55f9b0af47de70a3d06357985cf99ae3e45c016f/docs/one_layer/OMEGESE.md
- OM-2 contract (normative, on main since #801): https://interplane.io/drakestapleton/omega-mv/blob/19f014f2178ca9cd3473728fe00a475a2398c409/spec/omegese-om2.md
- Omega 1.0 roadmap and its acceptance gates (a plan, not a status claim; tracking issues #790..#800 are frozen GitHub history): https://interplane.io/drakestapleton/omega-mv/blob/19f014f2178ca9cd3473728fe00a475a2398c409/docs/ROADMAP-1.0.md

When the compiler changes, qualify MCP and run `tools/regen.sh` (section 6), then rerun the examples. Older measured evidence stays as dated history: correct the guidance rather than rewriting receipts.
