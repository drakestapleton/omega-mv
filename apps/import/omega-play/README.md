<!-- SPDX-License-Identifier: MIT -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `apps/omega-play/` came from `omega-play` (2026-12-23)

- Source: `omega-play` (`github:drakestapleton/omega-play`) `HEAD` `7dba48c56baac36399eb7cb87c04ecbf1a88196c`
- Kept pure-Omega files: `5` `.om` + `0` native `.evp`/`.omev2` (first-party files now use MIT).
- Standalone `seed/out/omc` 2x deterministic compile: `0/5` (remaining `.om` are composed library/module fragments).
- `omega-inspector scan --strict`: `0/5` CLEAN.
- Excluded non-Omega upstream files (`10` total): noext:2, sh:2, c:2, lock:1, md:1, json:1, lean:1.
