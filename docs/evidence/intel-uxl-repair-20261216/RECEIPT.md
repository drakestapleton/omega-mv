# Intel & UXL Repair + Pure-OM OpenCL ICD Runner Receipt (2026-12-16)

- **Scope:** `HOST_VERIFIED` (`physical_intel_gpu=NOT_RUN`)
- **Pinned AArch64 `seed/out/omc`:** `df7fc6588cb997b19993179271e9563af0fbc75ca4e87d600138fd0c57a0e26b` (rebuilt from 408-byte `seed0` fixpoint)
- **Pinned x86-64 `seed/out/omc-x86_64`:** `0ce91b81b85fd00dd83a6286f4274d47f7bd0ad8e05a95c4927e49a1cb7d6429`
- **Verified source tree commit (pre-receipt):** `a438575b7c4199321cec1b7c3786e5ac7ac5ecdf`
- **Verified deterministic archive:** `omega-intel-host-a438575b7c4199321cec1b7c3786e5ac7ac5ecdf.tar.gz` (`741ba35a6da40481a457f77a18ce2b827e322ebd94094987dfe13f2d451f3b2d`, 72/72 inner `SHA256SUMS.txt` OK)

## Dispositions Closed

1. **P0 #1..#4 (Codex `024585474..f214bec57`):** Replaced EU/CCS encoders (`gpu/intel/xe/encode.om`), verified all 6 EU streams with Intel IGA and 29/31 offline `ocloc` 26.44.40734.8 / IGC 2.43.9 builds, locked direct Xe dispatch (`BLOCKED_HARDWARE` pending physical bring-up), serialized DRM syncobj binds with 5-second waits, hardened `gpu/spirv/verify.om` (14/14 negative fixtures rejected), and added `vadd_model.om` / `query_model.om`.
2. **P1 #5, #6, #8, #9 (Codex `024585474..f214bec57`):** XMX FP16 mask-flip + C-sign mutant kills, full E4M3/E8M0/SDPA/GDN edge-case coverage (81,920-float GDN state+projection output `8c62f5a0...`), JSON error output on wide switch & 65,537-byte `size_limit`, and ARM64 + emulated x86-64 gate parity.
3. **P1 #7 (Closed in `bfe3d78fb`):** Pure seeded OM-2 ELF64 OpenCL 2.2 ICD dynamic linker (`gpu/spirv/icd_link.om`, `gpu/spirv/icd_slot.om`) and runner (`gpu/spirv/opencl.om`, `gpu/spirv/opencl_main.om`) binding the 21 fixed `libOpenCL.so.1` symbols on both Linux AArch64 (`linked_opencl_sha256=1e14ed0fd2276d7d39bef7f76964aa323621a950b90d62a0c4002912e3988473`) and Linux x86-64 (`linked_opencl_sha256=30df767ac17d3cfe5e3939b359a91e72d7ceb3d0decd08d8d51198ea98dad7b2`), verified across 64/64 runtime control scenarios (`gpu/spirv/tests/icd_mock.om`, `gpu/spirv/tests/opencl_test.om`) on both architectures plus live ARM64 PoCL `libOpenCL.so.1` capability exit-2 probe (`platform=Portable Computing Language`, `device=cpu--0xd87`, `IL=`, exit 2).
4. **NG `FRONTGATE` 32,767-deep stack fix (`a438575b7`):** Split non-recursive tail dispatch in `seed/ng/src/front.om` (`fe_rdval` / `fe_args` / `fe_bin` / `fe_un`) so recursive value-check frames remain in `omc` Regime 1 (`sp_cap=0`), passing `FRONTGATE` 6,709/6,709 including `seed/ng/front/cases/g15_e14_capacity.om` (`rc=14`) and all 32,767-deep shapes (`ulong`, `add`, parens, calls -> `rc=0`).

## Verification Matrix (`HOST_VERIFIED`, `physical_intel_gpu=NOT_RUN`)

| Check | Command | Verdict |
| --- | --- | --- |
| Extracted archive checksums | `sha256sum -c SHA256SUMS.txt` | `PASS` (72/72 OK) |
| Extracted ARM64 full kit | `./run-intel-uxl-kit.sh --omega` | `PASS` (6/6 digests, 308/308 mutants, 64/64 OpenCL mock scenarios, 14/14 SPIR-V negatives, 80-dw walker) |
| Extracted x86-64 full kit (QEMU) | `OMEGA_KIT_TARGET=x86_64 ./run-intel-uxl-kit.sh --omega` | `PASS` (6/6 digests, 308/308 mutants, 64/64 OpenCL mock scenarios, 14/14 SPIR-V negatives, 80-dw walker) |
| Extracted Xe legacy gate | `sh gpu/intel/gate.sh` | `PASS` (`INTEL-XE-GATE PASS`) |
| Extracted SPIR-V legacy gate | `sh gpu/spirv/check.sh` | `PASS` (`14/14` cl+vk, `66/66` rmsnorm, `15/15` fsum16) |
| Extracted preflight | `./run-intel-uxl-kit.sh --preflight intel-xmx '[INTEL/1]' gpu/spirv/tests/devices.raw` | `PASS` (`PREFLIGHT_ONLY capability match, runtime=NOT_RUN`) |
| Live ARM64 PoCL ICD probe | `OCL_ICD_VENDORS=/etc/OpenCL/vendors/pocl.icd ./run-intel-uxl-kit.sh --opencl pocl 0 0` | `NOT_RUN` (exit 2: PoCL CPU `IL=` lacks `SPIR-V 1.2`) |
| Seed bootstrap & fixpoint | `sh seed/omega-from-seed.sh` | `PASS` (`df7fc6588cb997b19993179271e9563af0fbc75ca4e87d600138fd0c57a0e26b`) |
| Pool gate | `sh seed/omc/gate-pools.sh` | `PASS` (6,752 tracked units, ARM64 + x86-64 mutants) |
| Always gates | `tests/gates/run.sh zero-disk-secrets` & `evidence-immutable` | `PASS` |
| `OMEGA-SEED` (`seed/host/check.sh`) | `tests/gates/run.sh seed` | `SEMANTIC EFFECTS` 99/99, `STRUCTBOOL` 15/15, `FRONTGATE` 6,709/6,709, `gate15..18`, `fnhost` 21+12, `s1..s5`, `sites` 351, `s0s2` 161 PASS; pre-existing `s3s4` `regs`/`regs-diag` (from OM-2 stack-slot spilling `2f1ae22f4`, `regs-om1` still PASS) left untouched without weakening contracts |
| `omega-inspector` static scan | `omega-inspector scan` across all 17 `gpu/spirv/` & `gpu/intel/xe/` `.om` files | `PASS` (`17/17 CLEAN`, `blocked=0`) |
| Physical Intel GPU execution | Hardware Arc B580 / A770M / Iris Xe | `NOT_RUN` (no physical Intel GPU attached to build host) |
