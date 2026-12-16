# Host Verification Receipt: Intel & UXL Foundation Pure-Omega Kit (2026-12-16)

- Date: `2026-12-16`
- Host: `spark-b87b` (`aarch64` Linux) + `macOS` ARM64 (`SPIRV-Tools v2026.4` cross-check)
- Pinned compiler: `seed/out/omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`)
- Scope: `HOST_VERIFIED` (physical Intel GPU execution of the new binaries: `NOT_RUN`)

## Commands & Observed Verdicts

1. `sh gpu/spirv/llm-gate.sh` -> `exit 0` (`INTEL-LLM-UXL-GATE PASS (HOST_VERIFIED; physical_intel_gpu=NOT_RUN)`)
   - Determinism: double-build identical bytes for `llm_emit.om`, `llm_conform.om`, `llm_run.om`, `verify.om`
   - Static x86-64 Linux cross-compile (`target x86linux`): `omega-verify-spv.x86`, `xe-launch.x86`
   - `verify self-test`: `VERIFY_SELF_TEST PASS clean=1/1 cheats_caught=6/6`
   - `fp8_gemv`: `CONFORM n=16384 wrong=0 unwritten=0 sha256=b85c555a3f70bd31dfbdf4e92af27725311c7f31bff3e6615a533714b7ede21a`, `SWEEP PASS flips=48/48 planted=1/1`, `spirv-val` PASS (`v2025.4` + `v2026.4`), `verify audit --json` `PASS hazard_mask=0`
   - `mxfp4_gemv`: `CONFORM n=16384 wrong=0 unwritten=0 sha256=5cc316277d011249e3402a8aa7d39807cea580ea2694b37f78d1c3cfd877deea`, `SWEEP PASS flips=32/32 planted=1/1`, `spirv-val` PASS (`v2025.4` + `v2026.4`), `verify audit --json` `PASS hazard_mask=0`
   - `rope_f32`: `CONFORM n=131072 wrong=0 unwritten=0 sha256=90f9305bd13f691d6ae49b94d7b93e2ced8d8d9372b7194c8eda860ac6232a64`, `SWEEP PASS flips=6/6 planted=1/1`, `spirv-val` PASS (`v2025.4` + `v2026.4`), `verify audit --json` `PASS hazard_mask=0`
   - `sdpa_tile`: `CONFORM n=16384 wrong=0 unwritten=0 sha256=781e4bcb4ce9b66dbc8d4a2d4c6fbb5fa3800d5697efb7975576658372405b1d`, `SWEEP PASS flips=103/103 planted=1/1`, `spirv-val` PASS (`v2025.4` + `v2026.4`), `verify audit --json` `PASS hazard_mask=0`
   - `xmx_dpas_bf16`: `CONFORM n=131072 wrong=0 unwritten=0 sha256=2e72e3486501dbcb36300d8cf5dc0cb1a53f2b917d8546438088a4598feb9e63`, `SWEEP PASS mask_mut=1/1 planted=1/1`, `spirv-val` PASS (`v2025.4` + `v2026.4`), `verify audit --json` `PASS hazard_mask=0`
   - `gdn_step`: `CONFORM n=16384 wrong=0 unwritten=0 sha256=fd88ff3e47d65bdfa40c3a6958d50f98114e6564cbf8d47797a348fce94ec62a`, `SWEEP PASS flips=112/112 planted=1/1`, `spirv-val` PASS (`v2025.4` + `v2026.4`), `verify audit --json` `PASS hazard_mask=0`
   - `gpu/intel/xe/launch`: `XE_SELFTEST PASS ebadf=-9`, `XE_DRY_RUN PASS arch=xe2_bmg+xe3_ptl batch_dw=79 pat_sys=1 pat_vram=0`, 6/6 EU ISA checks PASS, missing-EOT negative control rejected
2. `sh gpu/intel/gate.sh` -> `exit 0` (`INTEL-XE-GATE PASS`)
3. `sh gpu/spirv/check.sh` -> `exit 0` (`SPIRV-CHECK PASS`, 14/14 cl+vk + 66/66 rmsnorm + 15/15 fsum16)
4. `node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js all docs/INTEL-UXL-KIT.md docs/uxl-agent-skill/SKILL.md gpu/intel/README.md docs/evidence/intel-uxl-kit-20261216/RECEIPT.md` -> `RECEIPT_LINT PASS files=4 errors=0 warnings=0`
