<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `apps/mind4d/` came from `omega-mind4d` (2026-12-23)

- Source: `omega-mind4d` (`interplane:omega-mind4d`) `main` `eec3e49d757b9033f6f90a81231ebfcb5e3a2059`
- Imported all 12 pure-OM units (`om/*.om`), `ui/index.html`, `shards/om4d2_artisan_a0_a10.tsv`, and `data/artisan_surface.json`, licensed under `LicenseRef-SRCL-1.3`.
- Fixed hardcoded `"scope": "CPU_ONLY"` in `om/artisan_slab.om` to decode `OMLS01` header scope code dynamically (`0=CPU_ONLY`, `1=MICROKERNEL_SASS_PASS`, `2=FULL_WORKLOAD_GPU_PASS`, `>=3=UNMEASURED`).
- Rebuilt `om4d-httpd` and `om4d02` on `omega-mv/seed/out/omc` and deployed live on Spark `:18140` wired to canonical 634-paper Owl Library.
