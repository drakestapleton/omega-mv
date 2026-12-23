<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# How `protocol/interplane-native/` came from `interplane-native` (2026-12-23)

- Source: `interplane-native` (`local:p2126/interplane-native`) `HEAD` `12bd9191a0164affb61c57fc5c09edc7be4df483`
- Kept pure-Omega files: `25` `.om` + `0` native `.evp`/`.omev2` (stamped `LicenseRef-SRCL-1.3`).
- Standalone `seed/out/omc` 2x deterministic compile: `1/25` (remaining `.om` are composed library/module fragments).
- `omega-inspector scan --strict`: `21/25` CLEAN.
- Excluded non-Omega upstream files (`26` total): md:11, sh:6, units:3, omrc:3, noext:2, omin:1.
