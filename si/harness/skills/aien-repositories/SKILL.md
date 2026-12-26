---
name: aien-repositories
description: "Route AIEN tasks to the canonical owning repository and authoritative architecture or roadmap docs. Use when choosing a repo or checking ownership."
---

# AIEN: Canonical Repository Routing and Ownership

Use this guide when choosing an AIEN repository, verifying where a capability lives, or making a cross-repository status claim. This is routing knowledge, not permission to publish, merge, rename repositories, access hardware, or change a live service.

**Source snapshot: 2026-12-24.** Always verify live heads, `[BARE-ONLY]` canonical repos, live loopback services, and current board tails by running `omega-live-pulse --raw` (installed from `omega-mv/si/harness/om/live_pulse.om`) before quoting any commit SHA or service status.

## Distribution, Language, and Canonical Forge Policy

- **Interplane is canonical.** For routine first-party changes follow [native landing](../../docs/NATIVE-LANDING.md). The bare Git head and HTTP 200 alone cannot establish a signed landing. Mirror only after verified publication where authorized. Radicle is retired. Keep changes on isolated `codex/*` or `droid/*` candidates. Do not open or push routine PRs or use paid polling.
- **Pure Seeded Omega (OM-2) first-party standard:** Both rapid prototyping and production code in first-party repositories are written in Pure Seeded Omega (`.om`) compiled with the pinned AArch64 compiler (`omega-mv/seed/out/omc`) and audited clean with `omega-inspector scan --strict`. C/gcc, Python rapid prototyping, and Node/shell hot-path scaffolding are retired in first-party repos. GPU paths use native pure-Omega (`.om`) drivers and kernels (CUDA++ is retired).
- Read `rules/CORE_BELIEFS.md` and `docs/OMEGA-STACK.md` at the checked-out Harness revision. Compare the live stamp before trusting installed guidance.
- **Bare-only canonical repositories:** Not every canonical repository has a checked-out working tree in the workspace directory. For example, `omega-verdant` (**AienOS** desktop/HUD application) is maintained canonically in bare store `git/omega-verdant.git` and served on Interplane. Always inspect bare git stores via `omega-live-pulse --raw` before assuming a repo does not exist.
- **Canonical license floor:** First-party public code repositories carry Sovereign Resource Commons License 1.3 (`LicenseRef-SRCL-1.3`, root `LICENSE` SHA-256 `c1a9fc97b26324bc04c3e173048f278fbba952082f1cb9d4d73a3a8d1dde032a`) plus the canonical Section 6 `NOTICE` reserving Drake Stapleton's 9 marks and preserving prior-revision license retention. Third-party upstream mirrors and excluded repositories keep their upstream licenses untouched.

## Canonical Core Repository Routing Table (2026-12-24)

| Repository | Canonical Role & Owned Subsystems | Key Wire / Proof / Entry Points |
|---|---|---|
| `omega-mv` | Core Omega language and compiler (`omc`, `ng`), OM-1 through OM-4, Tile GPU compiler (`gpu/tile/`), native pure-Omega GPU planners, TLS 1.3 (`om/tls`), and Omega Artisan symbolic synthesis, casting, sealing, breaker, and master gate (`A0..A2`, `A6..A9`, `A10`) | `seed/out/omc`, `tests/artisan/gate_all_a0_a10.sh`, `artisan_breaker`, `OMEV01`, `OM4C01`, `OMAR01` |
| `omega-immortal` | Omega Immortal capability contracts, protected checkpoints, refusal history and promotion | `OMUM01`, `OMIA01`, `OMPT01`, `OMGN01` |
| `omega-evidentia` | Native proof checking and dependency replay for new work and papers | `OMEV02`, `evidentia_kernel_v2 --verify-v2` |
| `omega-loom` | Pure-OM-2 `.sp2` specialist strand composition, Mobius interference, outward-rounded certification (`M0..M13`), and Omega Artisan neural weaving, landscapes, FORGE/DARN, and blind neural discovery (`A3..A5`, `A9`) | `tests/gate_all.sh`, `tests/gate_a9.sh`, `OMLOOM01`, `OMLS01`, `OMAR01` |
| `omega-mind4d` | Live 4D semantic graph engine (`OM4D02`), HTTP/SSE observatory daemon (port `18140`), and interactive Artisan Composition Surface (`/api/artisan/surface`) with AienOS bridge | `OM4D02`, `:18140`, `/api/artisan/surface` |
| `omega-verdant` | **AienOS** desktop/HUD/WASM application, vTensor/AQM stack, and `OM4D02`/`OMLS01` AienOS bridge. **Canonical bare repo (`git/omega-verdant.git`, `[BARE-ONLY]` when no workspace checkout is present)** | `git/omega-verdant.git`, `OM4D02`, `OMLS01` |
| `cortex` | Live Pure-OM-2 `CXLOG001` memory store and `Cortex Lattice` daemon (port `18080`) with semantic encoder, supersession filtering, and structured spaces (`science-atlas`, `artisan`, `aien-sources`, `aien-lessons`) | `CXLOG001`, `:18080`, `/api/cortex/` |
| `omega-helix` | Pure-OM-2 evolutionary Helix, RLVR specialist training factory, `ollm` / `q36-35b` native pure-Omega inference, and `OLLMSP02` strand crystallization | `OLLMCK01..03`, `OLLMSP02` |
| `omega-droids` | Autonomous Pure-OM-2 droids, Omegese wire frames, Helix OMG rules, and non-English Tier-1 droid coordination | `OMDR`, `OLLMSP02` |
| `omega-principia` | Proof-carrying `OMSC01` scientific collider, Owl Library (`docs/library.json`), and Zenodo publication pipeline | `OMSC01`, `docs/library.json` |
| `omega-harness` (retired -> `omega-mv/si/harness/`) | Cross-harness rules, skills, `omega-live-pulse`, `omega-execution-guard`, `omega-law-gate`, and `omega-receipt-lint` now live in `omega-mv/si/harness/` | `si/harness/om/live_pulse.om`, `si/harness/tools/check.sh` |

## Additional Ecosystem Repositories

| Area | Repositories | Owns |
|---|---|---|
| Architecture & Doctrine | `aien-architecture-mv` | `PLAN_AUTHORITY.md`, `ROADMAP.md`, `registry/MAGIC_REGISTRY.tsv`, ADRs |
| Kernel & Bare Metal | `aienux` | Bare-metal Aienux kernel, `SPARK.EFI`, scheduling, IPC, capabilities |
| Inspection | `omega-inspector` | Static `.om` hazard scanner, 672-byte `OMSC01` capsule verifier |
| Public Sites, Front Door & Edge | `aienos.com`, `interplane.io`, `sovereign-intelligence` | Public static/edge pages, Interplane forge frontend, Sovereign Intelligence front door, whole-system integration pins and releases (supersedes retired `aienix` per ADR 0045) |

Historical per-repository path notes are archived in [references/repo-dossier.md](references/repo-dossier.md). Treat `github.com/aien-dev/*` slugs and Radicle RIDs in older documents as historical provenance only.

## Working Doctrine and Status Discipline

> Weights suggest. Programs explain. Omega verifies. Physics authorizes. Evidence teaches.

- **Component code and verified receipts win** over stale READMEs, old skill snapshots, or model memory.
- **Keep evidence levels distinct:** Separate `PROPOSED`, `IMPLEMENTED`, `VERIFIED`, `QUALIFIED`, `MERGED`, and `DEPLOYED`. Never label `NOT_RUN` or `BLOCKED_HARDWARE` as `PASS`.
- **Keep GPU workload scopes distinct:** Follow `audit-receipt-linter` (`receipt-lint-cli.js`) to separate microkernel scope tags, full-workload scope tags, `XID_DELTA=0` telemetry, and blocked or unexecuted verdicts honestly.
- **Refresh live truth before acting:**
  1. Run `omega-live-pulse --raw` to inspect live canonical repo heads (including `[BARE-ONLY]` bare repos), live loopback service health (`18140`, `18080`, `18090`, `18091`), and recent `BOARD.md` / `DISCOVERY-BOARD.md` entries.
  2. Check `aien-architecture-mv/registry/MAGIC_REGISTRY.tsv` before introducing any new binary magic header.
  3. Verify external public URLs return HTTP 200 and run `receipt-lint-cli.js` before landing receipts or documentation updates.
