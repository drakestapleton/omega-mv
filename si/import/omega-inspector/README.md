<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Import Provenance: `omega-inspector` -> `si/inspector/`

- **Canonical Source:** `interplane:omega-inspector` @ `904ef25bee42cab5563bdbe79d500c23664edc0e`
- **Imported Paths:** `src/core/*.om`, `src/os/*.om`, `src/proc/**/*.om`, `docs/`, `scripts/`, `tests/`, `build.sh`, `README.md`, `RECEIPT.md` (zero `.lean`, zero `.mjs`).
- **v1.5 Enhancements:** Converted scanner tables (`pz_scan_fn_*`, `pz_scan_edge_*`, `pz_scan_line`, `pz_mob_d`) to OM-2 dynamic runtime pools (`enlarge` + fail-closed `trap 11`), lifted `OT_MAX_*` and `IR_MAX_*` ceilings (verified zero truncation on composed `om/tls` 627 fns, `evidentia_kernel_v2.om` 247 fns, and `seed/omc/omc.om` 1,019 fns); added native Evidentia `OMEV02` `.evp` emitter (`ir-lift-evp`) verified by `evidentia_kernel_v2 --verify-v2 --no-axioms`; replaced `gen_fixtures.mjs` with pure-OM `tests/e2e/gen_fixtures.om`; upgraded SPDX headers to `LicenseRef-SRCL-1.3`.
