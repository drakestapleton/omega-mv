---
name: omega-compiler-release
description: >-
  Bump the SemVer version, run full multi-platform compiler qualification, and
  autonomously publish Interplane-first and GitHub releases whenever a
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

Reuse existing series launch images on `PATCH`; refresh hero/release graphics
on `MINOR` and `MAJOR`. Never edit frozen prior releases (`docs/releases/v*.md`,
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
   `docs/handbook/*`, and `CONTRIBUTORS.md`.

## 3. Full Qualification (Hard Blockers Before Tagging)

All checks below must pass on the exact release commit:

- **Spark AArch64:**
  - `sh seed/omega-from-seed.sh` (cold-seed fixpoint)
  - `sh seed/omc/verify-compiler.sh` (all 11 stages: `gate-corpus.sh`,
    `gate_diff.om`, `gate_enc.om`, core compiler suites, AIEN Crucible
    3/3 golden + 7/7 mutants + 64 MiB timing vs baseline, Unified Rung-6
    `gate-uni-m1.sh`..`gate-uni-m6.sh`; writes `omc-gate-stamp`)
  - `sh si/release/test_release_gate.sh` (`release_gate.om` + 5 negative-control mutants)
  - `omega-inspector --strict` on changed `.om` compiler modules
  - `node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js` on release notes and receipts
  - Evidentia `OMEV02` replay (`evidentia_kernel_v2 --no-axioms`) for any proof artifacts
  - Mutation self-check on the changed behavior (record each mutant killed and restore)
- **GitLab dual-arch CI (hard blocker):**
  - Confirm `linux-arm64-phase1a`, pure-Omega `linux-x86_64-seed-verify`, and
    `release-governance-gate` are green on the exact release commit SHA.
- **Native Apple Silicon macOS:**
  - Whenever the Mac is reachable, run native self-rebuild fixpoint and
    `sh seed/omc/gate-macos-lib.sh seed/out/omc-macos`. Hold the release if
    broken; never silently skip.

## 4. Publish Autonomously (Interplane First, Then GitHub)

Once every required gate, CI check, and negative control is green, publish
autonomously for `PATCH`, `MINOR`, and `MAJOR` without pausing for approval:

1. **Interplane first (load `interplane-git-landing`):**
   - Land the candidate on `interplane.io/drakestapleton/omega-mv` `main` via
     native AEGIS 5 admission with annotated tag `vX.Y.Z`.
   - Verify signed store/head match and HTTP 200 on
     `https://interplane.io/drakestapleton/omega-mv/releases`.
   - On `MINOR` and `MAJOR` releases (or whenever installer/download links
     change), also update `interplane.io` static `/omega/downloads/` tarballs,
     installers, and checksums via `interplane-web-deploy`.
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
   - AEGIS 5 automatically syncs `drakestapleton/omega-compiler` from signed
     `~/git/omega-mv.git` `main:si/release/CURRENT.tsv` + `refs/tags/vX.Y.Z`
     via `~/.local/bin/aegis-omega-compiler-sync` (invoked every 300s by
     `omega-compiler-follow` under `aien-supervise` AND enforced every 300s by
     `aegis-gitlab-sync` under AEGIS 5 `fleetd`, which alerts on drift and
     triggers sync if behind).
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
results, Interplane HTTP status, GitHub `omega-mv` release URL, and standalone
`drakestapleton/omega-compiler` release URL + AEGIS 5 parity status.
