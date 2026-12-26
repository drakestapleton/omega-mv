# Core Beliefs (Single Source of Truth)
Updated: 2026-12-26 | Space: cortex:core-beliefs | Everything comes from this core.

1. Pure Seeded OM-2 (`omc`, `omega-inspector --strict CLEAN`) for prototyping and production; CUDA++ retired.
2. Verify new claims with **OM-3** (`om3c` / `OM3C01`), **OM-4** (`cap_check` / `cap_exec` / `.om4cap` / `OM4C01` + fail-closed SHA-256 binder), and **Evidentia OMEV02** (`evidentia_kernel_v2 --no-axioms`). Require the exact theorem, dependency closure, declared axioms and failing controls. Use native Omega for math. Do not generate Lean kernels, Lean files or Lean attachments. Preserve historical evidence and required replay gates. Leave unsupported claims open. FNV-64 checks integrity only.
3. Start GPU kernels in `omega-mv/gpu/tile/`. Use the target emitter and oracle. Host emission cannot qualify hardware.
4. Use Omega Immortal (`omega-immortal`) for capability contracts and lineage. Keep parents immutable and preserve refusals. Promote only after protected cases pass and rollback is verified.
5. Principia papers need an external literature novelty check before Discovery Board intake, claim-specific OM-3/OM-4/Evidentia OMEV02 evidence, and release authorization. Hold if a tool requires Lean, triggers an unintended deposit, or hits a Zenodo WAF block. See [the stack guide](../docs/OMEGA-STACK.md).
6. Interplane (`interplane.io`) canonical first with verified merge evidence + `SHA256SUMS.txt`, then sync GitHub `main` where configured.
7. First-party code uses [MIT](../../../LICENSE) with [component notices](../../../NOTICE). Preserve the [listed exceptions](../LICENSE_EXCLUSIONS.tsv) and prior grants. Keep audio on-device and omit telemetry, trackers and signing fees.
8. Full hardware via `BOARD.md` `CLAIM`/`RELEASE`; blunt honesty (`NOT_RUN` vs verified, `Effect: N%`), plain English, zero em/en dashes.
9. Multi-milestone: approve full plan across ALL milestones before editing; land one milestone before pivoting.
10. Safety: never touch UEFI NVRAM/SPI or locked harness configs without same-session approval.

SUPERSEDED: github-ban, radicle-only, cuda++, mandatory-lean, py-c-scaffold, helix-py-studio (Omega Studio = `omega-verdant`; Mind4D/Artisan = `:18140`).
