<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `si/forge-ci/` came from `omega-forge-ci` (2026-12-23)

- Source: `omega-forge-ci` (`interplane:omega-forge-ci`) `HEAD` `2ad497bfb4b04c35e919ee2cc938f4fb8945bd39`
- Kept pure-Omega files: `30` `.om` + `0` native `.evp`/`.omev2` (first-party files now use MIT).
- Standalone `seed/out/omc` 2x deterministic compile: `21/30` (remaining `.om` are composed library/module fragments).
- `omega-inspector scan --strict`: `30/30` CLEAN.
- Excluded non-Omega upstream files (`28` total): c:16, noext:5, md:2, sh:2, txt:1, json:1, tsv:1.
