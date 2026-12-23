<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `apps/omega-stream/` came from `omega-stream` (2026-12-23)

- Source: `omega-stream` (`github:drakestapleton/omega-stream`) `HEAD` `720fafeb1719b4adad6ed150c49de1385906fcf7`
- Kept pure-Omega files: `7` `.om` + `0` native `.evp`/`.omev2` (stamped `LicenseRef-SRCL-1.3`).
- Standalone `seed/out/omc` 2x deterministic compile: `2/7` (remaining `.om` are composed library/module fragments).
- `omega-inspector scan --strict`: `6/7` CLEAN.
- Excluded non-Omega upstream files (`10` total): noext:2, md:2, sh:2, c:2, lock:1, h:1.
