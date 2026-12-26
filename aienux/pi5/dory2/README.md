<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Aienux Raspberry Pi 5 Dory 2.0 4B NVFP4 Stack (Milestones 1 and 2)

## What This Unlocks

Think of this package as a self-contained language model cartridge builder, host player, and bare-metal Raspberry Pi 5 boot engine written entirely in Pure Seeded Omega (`seed/out/omc`):

- **Milestone 1 (`aienux/pi5/dory2/`):** Pack raw Dory 2.0 4B NVFP4 model shards into one verified binary cartridge (`OMD20001`), then run `OMT20001` ByteLevel BPE tokenization and 52-layer causal inference from a single `76 KB` AArch64 executable compiled directly from `.om` source.
- **Milestone 2 (`aienux/pi5/dory2/m2/`):** Boot directly on bare-metal AArch64 UEFI via a deterministic `116 KiB` `BOOTAA64.EFI` image (`dit=0`, `icc=0`, `ich=0`, `svc0=0`) that probes Hailo PCIe1, loads and FIPS 180-4 SHA-256 verifies a raw `OMD20001` block-device capsule before `ExitBootServices`, enters a 48-bit 4-level EL1h W^X Stage-1 MMU, initializes pure-MMIO GICv2, brings up 4 Cortex-A76 cores over PSCI SMP, and runs 4-core parallel BF16, MXFP8, and NVFP4 GEMV directly from RAM.

## Architecture Summary

| Component | Milestone 1 (Packer + Host Engine) | Milestone 2 (Bare-Metal `BOOTAA64.EFI`) |
|---|---|---|
| Source units | 17 Pure Seeded OM-2 files (`6,727` lines under `src/`) | 23 Pure Seeded OM-2 files (`5,055` lines under `m2/src/`) |
| Capsule format | `OMD20001` deterministic capsule (4,096 B header, 848-slot directory, 20.8 MB conditioning tables, `OMT20001` tokenizer, aligned weights, SHA-256 digests) | Pre-EBS raw `EFI_BLOCK_IO_PROTOCOL` `OMD20001` loader (`AllocatePages` + 1 MiB chunked reads + full FIPS 180-4 SHA-256 verification; fail-closed pre-EBS on tamper or missing capsule) |
| Compute and OS core | 52-layer Dory 2.0 4B causal LM (`GDP M=3`, NoPE GQA `24 Q / 8 KV / d=128`, ReLU2 MLP, loop depth `k` in `1..4`, BF16/MXFP8/NVFP4 GEMV with 4-way FMA ILP) | 48-bit 4-level EL1h W^X Stage-1 MMU, pure-MMIO GICv2, 4-core Cortex-A76 PSCI SMP with 128 B cacheline-aligned barrier, 4-core direct-RAM BF16/MXFP8/NVFP4 GEMV self-check, Hailo PCIe probe, BCM2712 watchdog, GOP console |
| Target safety | Deterministic ELF64 (`dit=0`), `omega-inspector --strict CLEAN` (2/2), no weights committed | Deterministic PE32+ ARM64 (`dit=0`, `icc=0`, `ich=0`, `svc0=0`), `pi5_pe_gicv2` fail-closed patcher, `omega-inspector --strict CLEAN` (4/4), no `.efi`/`.img`/`.omd2` committed |

## Files

### Milestone 1 (`aienux/pi5/dory2/`)

| File | Role |
|---|---|
| `src/00_head.om` | Shared `om2` language header for composed units. |
| `src/common_decls.om`, `src/common_math.om` | Dory 2.0 constants, `OMD20001` layout offsets, FP4/FP8/E8M0 LUTs, and 52-layer map (`dit=0`). |
| `src/sha256_decls.om`, `src/sha256_bare.om` | Bare-metal-ready FIPS 180-4 SHA-256 state, block compression, and finalization. |
| `src/pack_decls.om`, `src/pack_st.om`, `src/pack_tok.om`, `src/pack_main.om` | Safetensors dual-shard parser, `tokenizer.json` to `OMT20001` emitter, and deterministic `dory2_pack` CLI. |
| `src/dory2_tok_decls.om`, `src/dory2_tok.om` | Bare-metal-ready `OMT20001` ByteLevel BPE encoder and decoder. |
| `src/dory2_state_decls.om`, `src/dory2_gemv.om`, `src/dory2_model.om` | Inference state globals, mixed-precision BF16/MXFP8/NVFP4 GEMV, and 52-layer Dory 2.0 forward pass with loop bounds (`k` in `1..4`). |
| `src/dory2_io_linux.om`, `src/dory2_cli_decls.om`, `src/dory2_cli.om` | Linux `mapnew`/`mapread` storage adapter, SHA-256 verifier, and host CLI (`--verify-capsule`, `--test-tok`, `--verify-fast`, `--verify-golden`, `--check-invalid-loops`, `--one-tok-bench`, `--prompt`). |
| `build.sh`, `test_dory2_pi5.sh` | Deterministic POSIX builder and offline host verification suite (plus optional `DORY2_CAPSULE` verification). |

### Milestone 2 (`aienux/pi5/dory2/m2/`)

| File | Role |
|---|---|
| `m2/src/plat_pi5.om`, `m2/src/plat_qemu.om` | Platform constants for Raspberry Pi 5 (BCM2712 watchdog, UART fallback, 200 MiB arena) and QEMU `virt` GICv2 (16 MiB arena, auto-reset). |
| `m2/src/pi5_m2_main.om` | Bare-metal UEFI entry (`efstart`, GOP probe, Hailo probe, pre-EBS `OMD20001` load, `ExitBootServices`, ACPI, MMU, EL1h entry, GICv2, SMP, 4-core GEMV gate). |
| `m2/src/pi5_omd2_loader.om` | Pre-EBS `EFI_BLOCK_IO_PROTOCOL` scanner, `AllocatePages` loader, and FIPS 180-4 SHA-256 verifier. |
| `m2/src/pi5_mmu.om`, `m2/src/orig_mmu.om`, `m2/src/orig_frames.om` | Physical frame allocator and 48-bit 4-level EL1h W^X Stage-1 MMU builder plus runtime W^X self-check. |
| `m2/src/pi5_acpi_gicv2.om`, `m2/src/orig_acpi.om` | ACPI 2.0 RSDP/MADT/FADT/SPCR parser with GICC PA discovery and pure-MMIO GICv2 distributor and CPU interface init. |
| `m2/src/pi5_smp_gemv.om` | 4-core Cortex-A76 PSCI SMP bring-up, lock-free 128 B cacheline-aligned work barrier, and 4-core direct-RAM BF16/MXFP8/NVFP4 GEMV self-check. |
| `m2/src/pi5_fb.om`, `m2/src/pi5_wdt.om`, `m2/src/orig_uart.om` | Pre-EBS GOP framebuffer discovery + post-EBS console, BCM2712 PM watchdog, and polled UART output. |
| `m2/src/orig_efirt.om`, `m2/src/orig_fwops.om`, `m2/src/orig_hailo_parse.om`, `m2/src/orig_hailo_pci.om` | Pure Seeded Omega UEFI runtime, AArch64 `fwop`/`fwsys` primitives, and Hailo PCIe probe units. |
| `m2/src/common_decls.om`, `m2/src/common_math.om`, `m2/src/sha256_decls.om`, `m2/src/sha256_bare.om` | Shared Dory 2.0 constants, FP4/FP8/E8M0 LUTs, and FIPS 180-4 SHA-256 routines. |
| `m2/src/pi5_pe_gicv2.om`, `m2/src/m2_mk_test_cap.om` | Pure Seeded OM-2 host tools: PE32+ GICv2 stub patcher (fail-closed on `DIT`, `svc #0`, bad PE header, or stub count != 18) and deterministic 131,072 B `OMD20001` test capsule generator. |
| `m2/build.sh`, `m2/test_dory2_m2.sh` | Deterministic POSIX builder (`BOOTAA64.EFI`, `BOOTAA64-QEMU.EFI`, host tools) and full host + optional QEMU bare-metal verification suite. |

## Build and Verify

Run the Milestone 1 offline host verification suite (requires no model weight files):

```sh
sh aienux/pi5/dory2/test_dory2_pi5.sh
```

Run the Milestone 2 host + QEMU bare-metal verification suite (builds deterministic Pi 5 and QEMU `BOOTAA64.EFI`, verifies PE32+ ARM64 and ISA gates, runs 14 negative controls and 5 Rule 24 mutants, and runs the 3-case 4-core QEMU `virt` GICv2 gate when `qemu-system-aarch64` and AAVMF/QEMU_EFI firmware are installed):

```sh
sh aienux/pi5/dory2/m2/test_dory2_m2.sh
```

Build standalone Milestone 1 or Milestone 2 outputs into a caller-specified directory (or omit the directory to emit into a fresh `mktemp` folder):

```sh
sh aienux/pi5/dory2/build.sh all /tmp/dory2-m1-out
sh aienux/pi5/dory2/m2/build.sh all /tmp/dory2-m2-out
```

When a local `dory2-4b.omd2` capsule is available outside the repository, pass `DORY2_CAPSULE` to verify Milestone 1 tokenizer and fast golden parity:

```sh
DORY2_CAPSULE=/path/to/dory2-4b.omd2 sh aienux/pi5/dory2/test_dory2_pi5.sh
```

## Verification Status

| Scope | Status | Evidence |
|---|---|---|
| `HOST_VERIFIED` (M1 offline CI suite) | `PASS` | `sh aienux/pi5/dory2/test_dory2_pi5.sh` (`seed/out/omc` `b6ae8265fecd...`): 17/17 SPDX and hygiene checks clean, 2/2 `omega-inspector --strict CLEAN`, 2x bit-exact ELF64 (`dit=0`, `dory2_pack`: `73,784` B `16080cbe8924...`; `dory2_infer`: `76,024` B `c175bd1ceaf6...`), 15/15 negative controls (`INVALID_LOOPS_PASS k0_rc=1 k5_rc=1`), 5/5 Rule 24 mutants killed (`m1_magic`, `m2_ver`, `m3_hdr_sha`, `m4_loops`, `m5_argcnt`), `weights=NOT_RUN`. |
| `HOST_VERIFIED` (M1 optional local capsule) | `PASS` | `DORY2_CAPSULE=<local-dory2-4b.omd2> sh aienux/pi5/dory2/test_dory2_pi5.sh`: `TOK_TEST_PASS cases=8`, `GOLDEN_CASE_PASS p1_k1 k=1 cos=0.999999 top1=6993 exp1=6993`, `GOLDEN_CASE_PASS p1_k2 k=2 cos=0.999999 top1=6993 exp1=6993`, `FAST_GOLDEN_PASS cases=2` (`weights=VERIFIED`). Weight and golden files remain external. |
| `HOST_VERIFIED` (M2 build, ISA, & mutants) | `PASS` | `sh aienux/pi5/dory2/m2/test_dory2_m2.sh` (`seed/out/omc` `b6ae8265fecd...`): 23/23 SPDX and hygiene clean, 4/4 `omega-inspector --strict CLEAN`, 2x bit-exact outputs (`BOOTAA64.EFI`: `116,224` B `5d6e83090bee9809f3bcdf1b182598e51adee1ffd06800302acbada98b9375b6`; `BOOTAA64-QEMU.EFI`: `116,224` B `280896f4b170c930c80a6ba8f823f85c85da6c12a75f5c0bd29363d55db2be75`; `pi5_pe_gicv2`: `7,432` B `60476858743e...`; `m2_mk_test_cap`: `16,040` B `c2716d21e682...`), PE32+ ARM64, `dit=0 icc=0 ich=0 svc0=0`, 14/14 negative controls, 5/5 Rule 24 mutants killed (`m1_pe_dit`, `m2_pe_svc0`, `m3_pe_cnt18`, `m4_pe_aa64`, `m5_cap_tamper`). |
| `EMULATOR_VERIFIED` (M2 QEMU bare-metal) | `PASS` | `qemu-system-aarch64 -M virt,gic-version=2,virtualization=on -cpu cortex-a76 -smp 4 -m 2048`: `good` case 8/8 tokens (`SUMMARY:`, `[OMD2] found bytes=131072 SHA256=PASS`, `[EBS] ExitBootServices=PASS`, `[MMU] EL1h VA=48b levels=4 W^X=PASS`, `[GICV2] init=OK`, `[SMP] online=4 expected=4 failed=0`, `[GEMV4] BF16=PASS MXFP8=PASS NVFP4=PASS core_jobs=3,3,3,3`, `[M2_BAREMETAL_GATE_PASS cores=4 dit=0 icc=0 mmu=48b gicv2=OK gemv_4core=PASS]`), `tamper` case fail-closed `[PI5_FAIL omd2_sha256]` pre-EBS, `missing` case fail-closed `[PI5_FAIL omd2_not_found]` pre-EBS. |
| `PI5_SILICON` | `NOT_RUN` | Physical Raspberry Pi 5 (Cortex-A76) Linux host and bare-metal `BOOTAA64.EFI` boot have not been executed yet; remains `NOT_RUN` until verified on physical Pi 5 hardware. |

## Roadmap (Milestones 3 to 5, Planned / `NOT_RUN`)

- **Milestone 3 (Full Bare-Metal 4B Inference Loop):** Connect Milestone 1 `dory2_tok.om` and 52-layer `dory2_model.om` directly onto Milestone 2's raw `OMD20001` RAM buffer and 4-core Cortex-A76 SMP GEMV (`NOT_RUN`).
- **Milestone 4 (Bare-Metal Serving and Interactive Surface):** Wire Milestone 3 inference to the Pi 5 console, GOP display, and network serving surface (`NOT_RUN`).
- **Milestone 5 (Physical Pi 5 Silicon Qualification):** Boot `BOOTAA64.EFI` with a full `dory2-4b.omd2` capsule on physical Raspberry Pi 5 hardware and verify golden parity and sustained token throughput (`NOT_RUN`).
