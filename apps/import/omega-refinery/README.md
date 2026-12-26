<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `apps/omega-refinery/` came from `omega-refinery` (2026-12-23)

- Source: `omega-refinery` (`interplane:omega-refinery`) `main` `e82d8c4ee115c63206f1942d6b9731cad555141f`
- Pure-OM sources imported: 6 files (`refinery_u512.om`, `refinery_tracks.om`, `refinery_millennium.om`, `refinery_wave2.om`, `refinery_wave3.om`, `refinery_main.om`), now under MIT, compiled cleanly with `omega-mv/seed/out/omc`.
- Formal proof seal migrated from historical `proofs/RefinerySeal.lean` (37 theorems + 10 broken-model refutations) to zero-axiom native Evidentia `OMEV02` (`apps/omega-refinery/proofs/refinery_seal.evp` + `refinery_seal.omev2`, verified by `evidentia_kernel_v2 --verify-v2 --no-axioms`) with broken negative control `refinery_seal_bad.evp`.
- Historical shell scripts, Wolfram logs, and `proofs/RefinerySeal.lean` stay in the archival `omega-refinery` repository (logged in `apps/NOT-YET-OMEGA.tsv`).

The adjacent `SHA256SUMS.txt` records the imported snapshot. It predates the MIT header changes.
