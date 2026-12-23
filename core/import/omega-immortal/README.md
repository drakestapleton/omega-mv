<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Import Provenance: `omega-immortal` -> `core/immortal/`

- **Canonical Source:** `interplane:omega-immortal` @ `f9a86aa09e94c07d081880ce596b25daeaf9d649`
- **Imported Paths:** `om/*.om`, `spec/`, `docs/`, `rtl/`, `scripts/`, `tests/`, `README.md` (zero `.lean` files imported).
- **v1.5 Enhancements:** Replaced all 5 `.lean` proof files with native zero-axiom Evidentia `OMEV02` proofs (`proofs/{necessity_law,om_kernel_law,rns_soundness,silent_layer,tensor_geom_law}.{evp,omev2}` + 2 broken-model negative controls `immortal_broken_{rns,necessity}.evp` rejected `rc=76`, independently replayed by `evidentia_kernel_v2 --verify-v2 --no-axioms`); lifted static caps in `om/astra_cortex_mcp.om` (`MAX_BOOK=16384`, `MAX_DIR=8192`, `MAX_CX=1024`) and `om/cortex_ir.om` (`PROMPT_CAP_V2=2048`, `PREFIX_CAP_V2=4096`); upgraded SPDX headers to `LicenseRef-SRCL-1.3`. Note: `PAT-025` unindented `|ret` bleed in `C5` weights remains an honestly documented model-behavioral caveat in `docs/PATTERNS.md`.
