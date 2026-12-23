<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `protocol/edge/` came from `omega-edge` (2026-12-23)

- Source: `omega-edge` (`interplane:omega-edge`) `HEAD` `43f2c0ecb864f7d9208f32d6574e1761f1242651`
- Kept pure-Omega files: `46` `.om` + `0` native `.evp`/`.omev2` (stamped `LicenseRef-SRCL-1.3`).
- Standalone `seed/out/omc` 2x deterministic compile: `4/46` (remaining `.om` are composed library/module fragments).
- `omega-inspector scan --strict`: `43/46` CLEAN.
- Excluded non-Omega upstream files (`40` total): txt:10, json:6, sh:6, md:5, noext:3, csv:3, py:3, patch:2.
