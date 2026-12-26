<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Clean-Room Provenance, Firmware Boundaries, and Trademark Notice

This document states the provenance, firmware boundary, and trademark policy for the Pure Seeded Omega (`omc`) multi-vendor GPU compiler, runtime, and direct-GSP driver units under `gpu/spark/` and `examples/spark/`.

## 1. Clean-Room Implementation Provenance

Every source unit under `gpu/spark/`, `examples/spark/`, and `seed/omc/uni/` is an independent Pure Seeded Omega (`.om`) implementation authored for the Omega compiler (`omc`).

- **Public open-source ABI citation only:**
  - **NVIDIA Blackwell / Hopper (`gpu/spark/`, `gpu/spark/sdk/`, `gpu/spark/vfio/`, `gpu/spark/compat/`):** Hardware register offsets, NVRM/UVM ioctl layouts, RM object class identifiers (`0x0080`, `0x2080`, `0x90f1`, `0xa06c`, `0x9067`, `0xc96f`, `0xca6f`, `0xcec0`, `0xc361`, `0xc661`), GSP-RM RPC function IDs, SEC2 Chain-of-Trust v2 (`COTv2`) descriptors, and Blackwell `QMDV05_00` / GMMU VER3 field definitions follow the publicly documented Linux kernel driver ABI published in the dual MIT/GPLv2 `NVIDIA/open-gpu-kernel-modules` repository at tag **`580.173.02`** (cited by file and symbol reference only).
  - **AMD Instinct (`gpu/spark/vendors/amd/`):** `/dev/kfd` ioctl layouts and HSA AQL dispatch packet structures follow the publicly documented Linux kernel `amdkfd` UAPI (`uapi/linux/kfd_ioctl.h`) and public HSA Foundation Runtime specifications.
  - **Intel Arc / Panther Lake (`gpu/spark/vendors/intel/`):** `/dev/dri/renderD*` `drm/xe` ioctl layouts and Xe2/Xe3 command/EU structures follow the publicly documented mainline Linux kernel `drm/xe` UAPI (`uapi/drm/xe_drm.h`) and public Intel Programmer's Reference Manuals.
  - **Khronos SPIR-V / OpenCL (`gpu/spark/vendors/portable/`):** Binary header, instruction validation, and OpenCL ICD loader interfaces follow the publicly published Khronos SPIR-V and OpenCL specifications.
- **Independent Pure Seeded Omega source:** No C source files, C header files, or generated C bindings from vendor repositories are copied into `gpu/spark/` or `examples/spark/`. All packet encoders, state machines, GMMU page-table builders, 128-bit SM121/SM103 SASS emitters, SM121 disassemblers, ELF64 cubin packers/inspectors, KFD/AQL builders, Xe2/Xe3 batch builders, and SPIR-V validators are written from scratch in Pure Seeded OM-2.
- **No proprietary SDK or toolchain materials:** Proprietary vendor SDK headers, proprietary CUDA/ROCm/oneAPI toolkit headers and libraries, proprietary PTX/CUBIN SDK PDFs, and raw `nvdisasm` or `cuobjdump` binary dumps are strictly excluded from this tree and from all synced standalone `omega-compiler` distributions.
- **No redistribution of vendor firmware binaries:** No signed NVIDIA GSP firmware (`gsp_ga10x.bin`), bootloader binary (`bl.img`), FMC microcode (`fmc.img`), cryptographic signatures (`fmc.sig`, `fmc.hash`, `fmc.pubkey`), or packed firmware bundles (`spark-bundle.img`) are committed to git, shipped in release tarballs, or embedded in `omc`.

## 2. Bring-Your-Own Signed Firmware (Direct VFIO / GSP Mode)

Mode A (`driver spark` over Linux `/dev/nvidiactl`, `/dev/nvidia0`, and `/dev/nvidia-uvm`) uses the host's already-installed NVIDIA Linux kernel driver and does not read firmware files directly.

Mode B (Direct Userspace VFIO + ARM SMMUv3 -> SEC2 COTv2 -> GSP-RM under `gpu/spark/vfio/`) requires the user's own signed NVIDIA GSP firmware already installed on their DGX Spark Linux system:

1. **Signed GSP firmware on your Linux host:**
   `/lib/firmware/nvidia/580.173.02/gsp_ga10x.bin` (`75,012,080` bytes; SHA-256 `32cb7cf3e77f97e92f6e92135939ccb3ba382748144569c0dfccf3338d43d963`).
2. **Matching public `580.173.02` bindata archives (`--fwdir` mandatory in `vfio_gsp_boot.om` vs legacy `--bundle` in `vfio_compute_v6.om`):**
   - **Prepared firmware directory (`--fwdir` + 15-line `fw.gb20b.manifest`, mandatory for `vfio_gsp_boot.om`):** Extract locally from your own checkout of `NVIDIA/open-gpu-kernel-modules` tag `580.173.02` using the Pure Seeded Omega tool `gpu/spark/vfio/fwprep.om`, which writes `fmc.img`, `fmc.hash`, `fmc.pubkey`, `fmc.sig`, `bl.img`, and the 15-line `fw.gb20b.manifest` into a user-owned local `0700` directory. `vfio_gsp_boot.om` enforces mandatory 8-of-8 runtime streaming FIPS 180-4 SHA-256 verification of `/lib/firmware/nvidia/580.173.02/gsp_ga10x.bin` and every extracted bindata artifact (`--verify-fw-only` supported) before opening VFIO, and refuses legacy `--bundle` fail-closed (`rc=22`).
   - **Legacy packed bundle (`--bundle`, `vfio_compute_v6.om` only):** Before opening VFIO, `vfio_compute_v6.om` reads the 4,096-byte TOC header, checks entry count (`6..8`), verifies fixed sizes for kinds `2` (`212,992` B) and `3` (`212,296` B), parses the GSP ELF64 section headers (`e_shentsize == 64`, `e_shnum` in `1..64`, string table `1..4096` B), and locates non-empty `.fwimage` and `4,096`-byte `.fwsignature_gb20y` sections (with no `OMFWBND1` magic check, no comprehensive container-bounds verification, and no runtime SHA-256 hashing). Full per-artifact runtime streaming FIPS 180-4 SHA-256 verification applies strictly to the `--fwdir` + `fw.gb20b.manifest` workflow above.
3. **Never commit extracted blobs:**
   Extracted firmware artifacts and local packed bundles must remain strictly local to the user's machine (`chmod 0700` directory / `chmod 0600` bundle) and must never be added to version control or redistributed.

## 3. Hardware Safety Boundary

- Mode B's ACPI IORT override tool (`gpu/spark/vfio/iort_patch.om`) generates a standalone Linux early-initrd `iort.aml` table (`CONFIG_ACPI_TABLE_UPGRADE`) in memory at boot. It **never** writes to UEFI NVRAM, `efivars`, ESP firmware capsules, or SPI/MTD flash. Removing the initrd entry and rebooting restores the factory ACPI IORT behavior immediately.
- All three Mode B VFIO tools (`gpu/spark/vfio/vfio_probe.om`, `gpu/spark/vfio/vfio_gsp_boot.om`, and `gpu/spark/vfio/vfio_compute_v6.om`) enforce a byte-identical, fail-closed anti-FLR preflight directly on immutable `/sys/bus/pci/devices/000f:01:00.0/reset_method` (accepting only empty or ASCII whitespace `' '`/`\t`/`\r`/`\n`, looping to EOF, and rejecting NUL/control bytes or `>= 256` B) before opening `/dev/vfio/vfio`, refusing to trigger PCIe Function-Level Reset on GB20B (`--reset-method` is accepted strictly in offline `--preflight-only` mode and rejected `rc=22` on physical launch), and `vfio_probe.om` validates exact `VFIO_IOMMU_UNMAP_DMA` returned sizes on DMA unmap.
- On physical launch, `gpu/spark/vfio/vfio_gsp_boot.om` enforces an affirmative endpoint + root-port `no_bus_reset == 1` C6 gate (`lstat` + `O_NOFOLLOW` + `S_IFREG`), and both `gpu/spark/vfio/vfio_gsp_boot.om` and `gpu/spark/vfio/vfio_compute_v6.om` enforce non-bypassable shared per-device `lstat` quarantine admission (unconditionally checking `/run/omega-vfio-quarantine-000f-01-00.0`, legacy `/var/tmp/omega_vfio_gb20b.quarantine`, and any additional `--quarantine-file <path>`, staging exclusively via `O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC`, validating `fstat` `S_ISREG`, `fsync`, atomic `rename`, and parent-directory `fsync` to canonical + custom on unresolved custody, `EXIT_QUAR=86`, preserving exact initiating `(step, rc)` in `QUARANTINE_CAUSE`).
- Users operate hardware drivers at their own responsibility under the applicable repository license (`LICENSE`).

## 4. Trademark and Non-Affiliation Disclaimer

**NVIDIA**, **CUDA**, **Blackwell**, **Grace**, **DGX**, **DGX Spark**, **NVLink**, and **Hopper** are trademarks and/or registered trademarks of NVIDIA Corporation in the United States and other countries. **AMD** and **Instinct** are trademarks of Advanced Micro Devices, Inc. **Intel**, **Arc**, and **Panther Lake** are trademarks of Intel Corporation or its subsidiaries. **Arm** and **Cortex** are trademarks or registered trademarks of Arm Limited. **Khronos**, **SPIR-V**, and **OpenCL** are trademarks or registered trademarks of The Khronos Group Inc. **RISC-V** is a registered trademark of RISC-V International. **Linux** is the registered trademark of Linus Torvalds.

This project (`omega-mv` and `omega-compiler`) is an independent open-source project by Drake Stapleton and is **not affiliated with, endorsed by, sponsored by, or officially connected to NVIDIA Corporation, Advanced Micro Devices, Inc., Intel Corporation, or any other hardware vendor**. All references to hardware architectures, device IDs, compute capabilities (`sm_90`, `sm_103`, `sm_121`, `GB10`, `GB20B`, `gfx942`, `Xe2`, `Xe3`), and public open-source kernel driver ABIs are strictly nominative and descriptive for hardware interoperability.
