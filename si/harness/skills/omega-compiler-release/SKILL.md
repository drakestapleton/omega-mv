---
name: omega-compiler-release
description: >-
  Bump the SemVer version, run full multi-platform compiler qualification, and
  autonomously publish GitHub releases whenever a
  functional Omega compiler change lands on main. Use before landing changes
  that alter seed/out/omc, seed/out/omc-macos, or seed/out/omc-x86_64.
---

# Omega Compiler Version & Release Runbook

Use this skill whenever a change alters `seed/out/omc*` behavior or emitted
binaries (`seed/omc/`, `seed/omc/uni/`, or embedded `seed/ng/` and
`gpu/tile/` codegen/frontends). Doc, comment, and test-only edits that leave
`seed/out/omc*` bytes unchanged do not require a version bump or release.

## 1. Decide the SemVer Bump

Increment `release_version` and `release_tag` in `si/release/CURRENT.tsv` when
preparing the milestone/PR to land on `main` (local WIP commits on feature
branches do not burn versions):

- `PATCH` (`X.Y.Z+1`): bugfixes, diagnostics, internal codegen or perf optimizations.
- `MINOR` (`X.Y+1.0`): new syntax, CLI flags, targets, or backwards-compatible features.
- `MAJOR` (`X+1.0.0`): breaking language or ABI changes.

On `PATCH`, retain accurate artwork and dated support records. Check the
version and scope of each badge or measurement. Use **Verified on YYYY-MM-DD (UTC)**
and a direct evidence link for earlier results, with the tested build,
target and workload. Keep the original build label on a patch release.
A chart refresh alone needs no rerun. Follow
[dated support records](../omega-communication/SKILL.md#dated-support-records).
Refresh hero graphics on `MINOR` and `MAJOR`.
Never edit frozen prior releases (`docs/releases/v*.md`,
`si/release-*/`).

## 2. Rebuild Three-Host Compilers & Sync Pins

1. Rebuild `seed/out/omc`, `seed/out/omc-macos`, and `seed/out/omc-x86_64`.
2. Update active compiler digest pins (`git grep -l <old-sha256> -- ':!evidence'`),
   append the new `seed/omc/size-history.tsv` row, and regenerate `src/omega_*`
   via `om/units.sh`.
3. Update `si/release/CURRENT.tsv` (version, tag, date, notes path, sums path,
   and all 4 full SHA-256 digests + exact byte counts for `omc`, `omc-macos`,
   `omc-x86_64`, and `seed/omc/omc.om`).
4. Add `docs/releases/vX.Y.Z.md` and `si/release-X.Y.Z/SHA256SUMS.txt`
   (`si/release-X.Y/SHA256SUMS.txt` for `.0`), and update `README.md`,
   `AGENTS.md`, `CITATION.cff`, `docs/PROMPT-KIT.md`,
   `si/harness/prompts/OMEGA-SYSTEM-PROMPT.md`, `seed/README.md`,
   and `docs/handbook/*`.

## 3. Full Qualification (Hard Blockers Before Tagging)

Start with [the mandatory live hardware minimum](../../../release/README.md).
Require a fresh native pass on Linux ARM64, Apple Silicon macOS, Linux
x86-64 and NVIDIA GB10 on the exact release commit. Missing, failed,
blocked or emulated results hold publication across all channels.
Verify the first-party MIT license with `sh si/harness/scripts/check-license.sh .`
and preserve the separate terms in `NOTICE`.

Run every required check on the exact release commit. Never reuse a previous
run's receipt, even if every digest matches. Assign a new run ID and start
with empty output directories. Follow the fresh verification
steps in [Omega communication](../omega-communication/SKILL.md#fresh-verification).
Check each claim about the new build against this run's logs. A device
checkmark for this build requires physical execution of the stated workload.
Report failures as `FAIL`. Record missing runs as `NOT_RUN` or
`BLOCKED_HARDWARE` with the reason. An earlier result cannot satisfy a
mandatory check. A missing or failed mandatory check still blocks release.

- **Spark AArch64:**
  - `sh seed/omega-from-seed.sh` (cold-seed fixpoint)
  - Run every stage in `sh seed/omc/verify-compiler.sh`, including AIEN
    Crucible timing against the prior compiler, the unified compiler
    suites and strict release checks. Keep the resulting `omc-gate-stamp`.
  - `sh si/release/test_release_gate.sh` for release metadata and negative controls
  - `omega-inspector --strict` on changed `.om` compiler modules
  - `node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js` on release notes and receipts
  - Evidentia `OMEV02` replay (`evidentia_kernel_v2 --no-axioms`) for any proof artifacts
  - Mutation self-check on the changed behavior (record each mutant killed and restore)
- **GitLab dual-arch CI (hard blocker):**
  - Confirm `linux-arm64-phase1a`, pure-Omega `linux-x86_64-seed-verify`, and
    `release-governance-gate` are green on the exact release commit SHA.
- **Publication on every channel**
  - Run the native Apple Silicon and NVIDIA jobs as well as both Linux
    jobs. Keep their independent launcher logs together for this pipeline.
    Run `sh si/release/test_release_gate.sh --publish` before publication.
    The release tag pipeline also requires `release-hardware-gate`.

- **x86-64 Linux Cloud Qualification (`agy --remote-agent`):**
  - Load `x86-cloud-qualification` and run `seed/out/omc-x86_64` qualification
    through an Antigravity cloud agent via the `agy --remote-agent` CLI
    (recording `uname -sm`, SHA-256, positive checks, and negative controls).
    Do not treat local `qemu-x86_64` emulation as native x86 qualification.

## 4. Publish Autonomously (Forge First, Then GitHub)

Once every required gate, CI check, and negative control is green, publish
autonomously for `PATCH`, `MINOR`, and `MAJOR` without pausing for approval:

1. **Forge first (load `forge-git-landing`):**
   - Land the candidate on `https://github.com/drakestapleton/omega-mv` `main` via
     native AEGIS 5 admission with annotated tag `vX.Y.Z`.
   - Verify signed store/head match and HTTP 200 on
     `https://github.com/drakestapleton/omega-mv/releases`.
   - On `MINOR` and `MAJOR` releases (or whenever installer/download links
     change), also update `the forge site` static `/omega/downloads/` tarballs,
     installers, and checksums via `forge-web-deploy`.
2. **GitHub second:**
   - Push `main` and annotated tag `vX.Y.Z` to `drakestapleton/omega-mv`.
   - Create the release with notes and assets:
     ```sh
     gh release create vX.Y.Z \
       --repo drakestapleton/omega-mv \
       --title "Omega X.Y.Z" \
       --notes-file docs/releases/vX.Y.Z.md \
       si/release-X.Y.Z/SHA256SUMS.txt \
       seed/out/omc \
       seed/out/omc-macos \
       seed/out/omc-x86_64
     ```
     (or packaged release tarballs matching `SHA256SUMS.txt`).
   - Verify HTTP 200 on the GitHub release URL and uploaded assets.
3. **Standalone MIT `omega-compiler` sync & AEGIS 5 parity (automatic + verified):**
   - AEGIS can sync `drakestapleton/omega-compiler` from signed
     `~/git/omega-mv.git` `main:si/release/CURRENT.tsv` and `refs/tags/vX.Y.Z`
     via `~/.local/bin/aegis-omega-compiler-sync`. Shared first-party source
     already has MIT headers. Preserve upstream exceptions and compare
     the actual packaged sources and embedded inputs with the qualified tag.
   - To run immediately instead of waiting up to 300s, run
     `~/.local/bin/aegis-omega-compiler-sync` and verify
     `~/.local/bin/aegis-omega-compiler-sync --check-only --force-check`
     reports `UP_TO_DATE vX.Y.Z` and HTTP 200 on
     `https://github.com/drakestapleton/omega-compiler/releases/tag/vX.Y.Z`
     and all 5 release assets.

## 5. Report

Report the exact `vX.Y.Z` tag, commit SHA, all 3 compiler SHA-256 digests,
`omc-gate-stamp` summary (including Crucible 64 MiB wall time vs baseline),
GitLab CI job statuses, macOS status (`PASS` or unreachable note), mutant
results, Forge HTTP status, GitHub `omega-mv` release URL, and standalone
`drakestapleton/omega-compiler` release URL + AEGIS 5 parity status.
