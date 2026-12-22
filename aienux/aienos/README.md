<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# aienux/aienos

Pure-Omega ARMv8-A EL2 hypervisor, MacBoard VM, and voice/control desktop runtime imported from Interplane `aienos` (`bc9d8112477d`).

## Contents

- `compiler/`: `ng_aien3.om` compiler and `kokoro_vectors.om` / `whisper_vectors.om` voice vector units.
- `src/el2/`, `src/macboard/`, `src/darwin/`, `src/guest/`, `src/host/`, `src/control/`: Pure-Omega runtime modules (`om2` entrypoints wired in `aienux/units.tsv`; `om3` modules lowered through `OM3_AEGIS` / `ng_aien3`).
- `tools/`: `boot_resources.om`, `check_parts.om`.
- `tests/`: control, guidance, and voice test suites.
- `proofs/`: Evidentia `.evp` specifications (`admission.evp`, `voice.evp`).

Legacy `.rs`, `.c`, `.h`, `.py`, and binary files from upstream history are permanently excluded from `omega-mv`.
