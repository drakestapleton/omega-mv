<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega v1.5 M2b Micro-Kernel Receipt: `apps/omega-gpu-stack` on GB10

- **Scope:** `MICROKERNEL_SASS_PASS` (20-cell Zero-CUDA SM121 micro-kernel SASS suite, `XID_DELTA=0`)
- **Binary SHA-256:** `af25f5cffb38f4e2b20a88f24d08b5487667bda9cf3a3f1dae9e429240f7bc0c`
- **Live GB10 Command:** `omega-gpu-stack check --gb10` -> `TOTAL: 20/20 PASS 0 FAIL (GB10_SILICON)`, `XID_DELTA=0` (`dmesg` `NVRM: Xid` before=0, after=0)
- **Negative Control:** `omega-gpu-stack check --host-only --mutant` -> `TOTAL: 0/20 PASS 20 FAIL` (100% mutant kill)
