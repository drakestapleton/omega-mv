<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# apps/: Pure-Omega units (140 verified units)

This layer holds **485 pure-Omega (`.om`) files** on disk, integrating **407 `.om` files** from **9 canonical Interplane repositories** (395 files imported with full Git history preserved under `apps/import/<repo>/`, plus 12 pure-Omega files converted from `omega-projects`, `aien-edge`, `readings-window`, and `aien-translate`), alongside pure-Omega site/forge test units under `apps/core/` and `apps/site_builder/`, the pure-Omega Lean 4 static analyzer (`apps/lean-opt/`), the agent-first OM-2 compiler diagnostic & check engine (`apps/om-agent-check/`), and the standalone pure-Omega app directories listed in `apps/README.md`.

## Unit table and gate

[`apps/units.tsv`](units.tsv) lists **140 units** (`NAME` followed by ordered `.om` parts, single spaces), including 119 imported units, 8 converted units (`omega_projects_{main,test}`, `edge_{main,test}`, `readings_window_{main,test}`, `translate_{main,test}`), 2 site/forge test units (`apps_site_forge_test`, `apps_site_builder_test`), 2 Lean static-analyzer units (`lean_opt_{main,test}`), 5 agent-first compiler diagnostic and agent-tool units (`om_agent_check_{main,test,tool,repair,gate}`), 2 Omega Flow M0 units (`omega_flow_{main,gate}`), and 2 module-cache/infix units (`om_mod_{main,gate}`). [`apps/units-gate.om`](units-gate.om) (`OMEGA-APPS-UNITS`, mirroring `gpu/units-gate.om`) checks `seed/out/omc.sha256`, compiles every unit twice, and requires exit 0, empty stderr and identical output bytes, plus catches the `omc-plus-one` negative control. Every hardware row stays `NOT_RUN`.

Files imported under `apps/` that are library parts composed only by external harnesses, older-pin units, or deliberate compiler-refusal fixtures are not listed as standalone rows in `apps/units.tsv`; they remain under `apps/` with their upstream history for direct porting onto `seed/out/omc`.

## Not here yet

All **1976** non-Omega first-party files (outside `evidence/` and `vendor/`) from these repositories stayed upstream and are catalogued in [`apps/NOT-YET-OMEGA.tsv`](NOT-YET-OMEGA.tsv).
