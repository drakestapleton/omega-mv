<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `apps/omega-post/` came from `omega-post` (2026-12-23)

- Source: `omega-post` (`interplane:omega-post`) `HEAD` `5cce283aef69632381ce0e47e937027405d51501`
- Kept pure-Omega files: `28` `.om` + `0` native `.evp`/`.omev2` (stamped `LicenseRef-SRCL-1.3`).
- Standalone `seed/out/omc` 2x deterministic compile: `2/28` (remaining `.om` are composed library/module fragments).
- `omega-inspector scan --strict`: `19/28` CLEAN.
- Excluded non-Omega upstream files (`28` total): md:7, noext:5, sh:5, json:2, txt:2, css:2, mjs:2, lean:1.
