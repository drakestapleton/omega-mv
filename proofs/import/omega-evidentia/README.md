<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Import Provenance: `omega-evidentia` -> `proofs/evidentia/`

- **Canonical Source:** `interplane:omega-evidentia` @ `02d62e773b4c44880f057f7b14fbe397a272e49c`
- **Imported Paths:** `src/*.om`, `tests/*.om`, `specs/`, `data/`, `docs/`, `scripts/`, `Makefile`, `README.md` (zero `.lean`, standalone `TOOLCHAIN_PIN.sha256` dropped in favor of `omega-mv/seed/out/omc`).
- **v1.5 Enhancements:** Unified Linux `aarch64` + macOS `a64macos` `pread` build directly in `src/evidentia_kernel_v2.om` and `src/evidentia_store.om` (single source builds ELF64 and Mach-O with zero `sed` hacks); wired `rumble_kernel` (`OMRB01`), `rumble_front`, and `gate_rumble` into `proofs/evidentia/gate_all.sh`, `proofs/units.tsv`, and `proofs/units-gate.om`; upgraded SPDX headers to `LicenseRef-SRCL-1.3`.
