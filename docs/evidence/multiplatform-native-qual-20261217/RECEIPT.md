# Multi-Platform Native Qualification Receipt (AArch64 Linux, Apple Silicon macOS, x86-64 Linux)

Date: 2026-12-17
Scope: `HOST_VERIFIED` on Apple Silicon macOS (`Darwin 25.6.0 arm64`) + cross-referenced with committed hardware receipts on AArch64 Linux (DGX Spark Grace ARMv9, Raspberry Pi 5) and x86-64 Linux (DigitalOcean H100/H200/MI325X droplets, bare-metal Intel x86-64 iMac).

## What This Unlocks

`omega-mv` now ships and verifies native compiler binaries for all three desktop/server architectures (`seed/out/omc` for AArch64 Linux, `seed/out/omc-macos` for Apple Silicon macOS arm64 Mach-O with embedded ad-hoc `LC_CODE_SIGNATURE`, and `seed/out/omc-x86_64` for x86-64 Linux static ELF64), all emitted deterministically from the same `seed/omc/omc.om` source. Running `./uxl-run.sh` on Apple Silicon macOS now executes `omc-macos` natively with zero QEMU and zero `NOT_RUN` compiler stages.

## Pinned Native Compiler Matrix

| Host Platform | Compiler Binary | Output Format | SHA-256 | Fixpoint / Parity Status |
| --- | --- | --- | --- | --- |
| AArch64 Linux (`Linux-aarch64`) | `seed/out/omc` | Static ELF64 (zero libc) | `df7fc6588cb997b19993179271e9563af0fbc75ca4e87d600138fd0c57a0e26b` | `PASS` (408 B seed cold-birth fixpoint on DGX Spark + bit-identical cross-emit from `omc-macos`) |
| Apple Silicon macOS (`Darwin-arm64`) | `seed/out/omc-macos` | Arm64 Mach-O (embedded ad-hoc `LC_CODE_SIGNATURE`) | `ef00ac20342624febac5a2ebe6f418adccc08997b8131a46fd2a9d8ff4824cfe` | `PASS` (3-stage zero-codesign bit-exact self-hosting fixpoint `s1 == s2 == s3` on Apple Silicon macOS) |
| x86-64 Linux (`Linux-x86_64`) | `seed/out/omc-x86_64` | Static ELF64 (zero libc) | `0ce91b81b85fd00dd83a6286f4274d47f7bd0ad8e05a95c4927e49a1cb7d6429` | `PASS` (matches `gpu/spirv/llm-gate.sh` pin bit-for-bit; native x86-64 Linux workloads receipted in `docs/evidence/do-m12-final-qualification/SUMMARY.md` and `omega-imac-qual@cbaf9de`) |

## Verified Native Apple Silicon macOS Run (`./uxl-run.sh`, 22s, exit 0)

- **Host check (`PASS`):** `os=Darwin 25.6.0`, `arch=arm64`, `omc=native`, all 3 pinned compiler SHA-256 hashes (`seed/out/omc`, `seed/out/omc-macos`, `seed/out/omc-x86_64`) `MATCH`, `windows-paths: 0 findings`.
- **3-stage self-hosting macOS fixpoint (`PASS`):** `s1 == s2 == s3 == ef00ac20342624febac5a2ebe6f418adccc08997b8131a46fd2a9d8ff4824cfe` (zero external `codesign`, `codesign -dv` confirms embedded `CodeDirectory v=20400 flags=0x20002(adhoc,linker-signed)`).
- **Cross-target bit-exact emit from macOS (`PASS`):** `omc-macos < seed/omc/omc.om` produced `df7fc6588cb997b19993179271e9563af0fbc75ca4e87d600138fd0c57a0e26b` (bit-exact `seed/out/omc`), and `target x86linux` produced `0ce91b81b85fd00dd83a6286f4274d47f7bd0ad8e05a95c4927e49a1cb7d6429` (bit-exact `seed/out/omc-x86_64`).
- **Level 1 (`PASS`):** 65/65 hashed files `MATCH`, `verify.py` exit 0.
- **Level 2 (`PASS`):** 20/20 AMD MI300X artifacts (`launch-x86` + `vadd.hsaco` + 18 model `.hsaco` kernels) rebuilt natively on Apple Silicon macOS and matched `gpu/amd/card.tsv` bit-for-bit (`fail=0`).
- **SPIR-V (`PASS`):** 14/14 kernel/env pairs (`vadd`, `vmul`, `vsub`, `vmax`, `fsum16`, `rmsnorm`, `gemm16` x `cl`/`vk`) + 3/3 negative controls (`bad-magic`, `gemm16-mutant`, `rmsnorm-mutant`) rejected (`SPIRV-CHECK PASS`).
- **SPIR-V RMSNorm (`PASS`):** 2/2 rows (`rmsnorm-cl`, `rmsnorm-vk`) matched `00d33a4048f4f0a477fa9ed80d9bed024f7cea01b6cb818c3d081be37263cb45`.
- **Intel OpenCL/Vulkan SPIR-V (`PASS`):** 6/6 rows (`vadd`, `fsum16`, `gemm16` x `cl`/`vk`) matched reference SHA-256 digests bit-for-bit.
- **Zenodo evidence (`PASS`):** 2/2 files matched API checksums (`steps pass=7 fail=0 skip=1 not_run=0 missing=0`; the 1 skip is the absent CUDApp `tests/amd-kfd-launch/trace.c` instrument).

## Reproducible Commands

```sh
# 1. Verify native macOS 3-stage fixpoint & cross-target parity (Apple Silicon macOS)
{ printf 'target a64macos\n'; cat seed/omc/omc.om; } | seed/out/omc-macos > /tmp/omc-mac-s2 && chmod +x /tmp/omc-mac-s2
shasum -a 256 seed/out/omc-macos /tmp/omc-mac-s2
/tmp/omc-mac-s2 < seed/omc/omc.om > /tmp/omc-a64 && shasum -a 256 seed/out/omc /tmp/omc-a64
{ printf 'target x86linux\n'; cat seed/omc/omc.om; } | /tmp/omc-mac-s2 > /tmp/omc-x86 && shasum -a 256 seed/out/omc-x86_64 /tmp/omc-x86

# 2. Run one-command native UXL verification
./uxl-run.sh

# 3. Verify receipt checksums from repository root
shasum -a 256 -c docs/evidence/multiplatform-native-qual-20261217/SHA256SUMS.txt
```
