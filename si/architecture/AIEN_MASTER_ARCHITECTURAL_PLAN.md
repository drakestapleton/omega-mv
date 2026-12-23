# AIEN / Omega v1.5 Monorepo Master Architectural Plan

**Status:** AUTHORITATIVE (v1.5 Monorepo Consolidation)
**Updated:** 2026-12-23
**Canonical Repository:** `omega-mv` (https://interplane.io/drakestapleton/omega-mv)
**Canonical Compiler:** Single `seed/out/omc` (Unified Rung-6, 3-host Linux AArch64 / macOS ARM64 / Linux x86-64)
**Canonical License:** `LicenseRef-SRCL-1.3` (`SHA-256 c1a9fc97b26324bc04c3e173048f278fbba952082f1cb9d4d73a3a8d1dde032a`) + Section 6 `NOTICE` (12 exclusions in `si/harness/LICENSE_EXCLUSIONS.tsv`; `omega-pearl` and `aien-crypto` stay `EXCLUDED_LOCAL_CRYPTO`; `omega-mandate` stays private pilot)

## 1. Monorepo Layer Architecture

| Layer | Canonical Path | Owned Subsystems |
| --- | --- | --- |
| Seed & Compiler | `seed/` | `seed/out/omc`, frozen Rung-5 core + Rung-6 Unified composer, Omega NG (`@ng`), standard OM-2 libraries |
| Proofs & Formal Verification | `proofs/evidentia/` | Evidentia `OMEV02` (`evidentia_kernel_v2`), Cartesian cubical `OMRB01`, native `.evp`/`.omev2` proofs (zero new Lean) |
| GPU & Zero-CUDA Runtime | `gpu/`, `om/gpu/` | `gpu/tile/` portable IR & SM121/SPV/WGSL/Xe/AMD emitters, `q36-serve`, `qwen4-35b-nvrm`, `om/gpu/engine/qwen38/` |
| Core Intelligence & Memory | `core/`, `omega-helix/`, `realizer/` | `core/immortal/`, `core/physis/`, `core/loom/`, `core/droids/`, `core/cortex/`, `omega-helix/` |
| Operating Substrate | `aienux/` | Pure-OM-2 `SPARK.EFI`, `aienux/aienos/`, immune/debugger/supervisor |
| Protocols & Mesh | `protocol/` | `protocol/interplane/`, `protocol/synapse/`, `protocol/omnet/`, `protocol/halo/`, `protocol/bazinga/`, `protocol/droid-net/`, `protocol/telepathy/`, `protocol/exit/` |
| Applications & Sites | `apps/` | `apps/omega-refinery/`, `apps/mind4d/`, `apps/omega-studio/`, `apps/principia/`, `apps/fleet-watch/`, `apps/omega-noca/`, `apps/aienos-site/`, `apps/interplane-site/` |
| Sovereign Intelligence & Harness | `si/` | `si/inspector/`, `si/harness/`, `si/architecture/`, `si/front-door/`, `si/packages/homebrew/`, `si/editors/vscode/`, `si/STACK.tsv` |

## 2. Release Cadence & Verification Contract

1. Every first-party layer compiles cleanly with `seed/out/omc`, scans `CLEAN` under `omega-inspector scan --strict`, and passes its layer `units-gate.om` + Rule 24 mutation self-check.
2. All new formal claims use native Evidentia `OMEV02` (`.evp` + `.omev2` independently replayed by `evidentia_kernel_v2 --verify-v2 --no-axioms`).
3. Every binary magic header is registered in `si/architecture/registry/MAGIC_REGISTRY.tsv` and enforced by `si/architecture/tools/magic_registry_check.om`.
4. All receipts pass `si/harness/om/receipt_lint.om` (and legacy `receipt-lint-cli.js` parity) with explicit `NOT_RUN` disclosures.
5. Deferred to v1.6: frozen Rung-5 `omc.om` bootstrap redesign + `OSC1IR` vector IR (M2c); 6k-LOC `om/tls/test` Python oracle port + RFC 8446 TLS 1.3 server (M2d); physical USB `SPARK.EFI` console boot; calibrated wattmeter 18-trial SGLang steady-state rerun.
