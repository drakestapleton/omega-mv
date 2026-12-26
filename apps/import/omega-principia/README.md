<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `apps/principia/` came from `omega-principia` (2026-12-23)

- Source: `omega-principia` (`interplane:omega-principia`) `main` `c5f11df2f71bcfb9ebfa9eb9ebaaaeb06e45236c`
- Imported pure-OM collider units (`src/omsci_om4d02_{defs,reader,collider}.om`, `omsci_core.om`, `omsci_zenodo.om`) + canonical 634-paper `docs/library.json`. First-party code in this checkout now uses MIT.
- Added pure seeded OM-2 `om/sync_library.om` replacing inline `python3` JSON parsing/stats blocks from `scripts/sync_library_sites.sh`.

The adjacent `SHA256SUMS.txt` records the imported snapshot. It predates the MIT header changes.
