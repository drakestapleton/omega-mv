<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Pure Seeded Omega Direct-GSP-over-VFIO Driver Suite (NVIDIA DGX Spark GB10 / GB20B)

Compile and run a complete userspace GPU driver for NVIDIA DGX Spark (Blackwell GB10 / GB20B, PCI `000f:01:00.0`, `10de:2e12`, 48 SMs, SM 12.1) directly from Pure Seeded Omega (`.om`) source using only `omc`. Every stage from ACPI IORT auditing, VFIO and ARM SMMUv3 DMA setup, SEC2 COTv2 firmware boot, GSP-RM RPC handshakes, 5-level Blackwell GMMU page tables, and 8-channel self-healing QMDv5 compute submission is inspectable, self-contained, and compiled straight to static AArch64 ELF executables by `seed/out/omc`.

> [!IMPORTANT]
> **Hardware Safety (Never Touches UEFI NVRAM or SPI Flash):** Nothing in this directory ever calls `efibootmgr`, mounts or writes `/sys/firmware/efi/efivars`, modifies `/boot/efi/EFI/*`, or accesses `/dev/mtd*` / `/dev/spidev*`. The opt-in ACPI IORT override built by `iort_patch` is a reversible Linux early-initrd table upgrade (`CONFIG_ACPI_TABLE_UPGRADE`) that takes effect only when booted with that initrd.

---

## 1. Suite Inventory

### Top-Level Standalone Tools (`gpu/spark/vfio/`)

| File | Role | Primary CLI Flags / Args |
| --- | --- | --- |
| [`iort_audit.om`](iort_audit.om) | Read-only ACPI IORT RMR table auditor (`/sys/firmware/acpi/tables/IORT`) | None (read-only audit; reports `RMR_NODE` flags and `remap_permitted`) |
| [`iort_patch.om`](iort_patch.om) | Builds reversible early-initrd ACPI override `iort.aml` (`ACPI_IORT_RMR_REMAP_PERMITTED` bit 0 + OEM rev +1 + ACPI checksum) | None (reads `/sys/firmware/acpi/tables/IORT`, writes `./iort.aml`) |
| [`bar0_ident.om`](bar0_ident.om) | Read-only BAR0 silicon identity probe over sysfs `resource0` (`BOOT_0=0x1bb000a1`, `BOOT_42=0x1bba1000`, `FWSEC_0x5e0`) | None (read-only; explicitly not VFIO/DMA) |
| [`vfio_probe.om`](vfio_probe.om) | Rung 1 VFIO + ARM SMMUv3 probe: canonical physical anti-FLR `reset_method` guard, BAR0 mapping, config space, 9 MSI-X vectors, SMMUv3 DMA map/unmap with exact `VFIO_IOMMU_UNMAP_DMA` returned-size validation & unresolved mapping retention, reserved-range negative control, and offline `--selftest` | `[--selftest \| --preflight-only [--reset-method <path>]] [--vfio-group <path>]` (physical mode always reads `/sys/bus/pci/devices/000f:01:00.0/reset_method`; default group: `/dev/vfio/20`) |
| [`fwprep.om`](fwprep.om) | Offline SHA-256-pinned GB20B firmware verifier and bindata extractor (writes `fmc.img`, `fmc.hash`, `fmc.pubkey`, `fmc.sig`, `bl.img`, `fw.gb20b.manifest`) | `FWFILE OGKMSRC OUTDIR [gb20b]` |
| [`vfio_gsp_boot.om`](vfio_gsp_boot.om) | Rung 2A hardened VFIO GB20B GSP-RM boot (synced from Round 3 `b1ad6936c9` + Round 7 hardening): mandatory 15-line `fw.gb20b.manifest` + 8-of-8 streaming FIPS 180-4 SHA-256 verification (legacy `--bundle` refused fail-closed `rc=22`), canonical physical anti-FLR guard, affirmative EP+RP `no_bus_reset == 1` C6 gate via `lstat`+`O_NOFOLLOW`+`S_IFREG`, DevCtl2[6] requester vs EP completer atomics, 3-stage aligned RX, pre-publish SEC2 ownership + initiating-fault preservation (`abort_physical`), `VFIO_IOMMU_UNMAP_DMA` size check, exclusive `O_EXCL\|O_NOFOLLOW` quarantine staging + parent-dir `fsync` (`EXIT_QUAR=86`), confirmed RPC 47 unload + resource teardown, and isolated offline `--selftest` | `[--selftest [--selftest-dir <dir>] \| --preflight-only [--reset-method <path>] \| --fwdir <dir> [--verify-fw-only]] [--fwfile <path>] [--vfio-group <path>] [--quarantine-file <path>] [--exit-on-quarantine] [--reg37 \| --empty-reg]` |
| [`vfio_compute_v6.om`](vfio_compute_v6.om) | Rung 2B + Rung 3 full userspace VFIO compute driver (synced from `b1ad6936c9` + Round 4/7 guards): canonical physical anti-FLR guard, bounds/wrap-checked ELF/bundle parser (`--verify-bundle-only`), aligned/tail-split arena streaming (`stream_chunk_to_arena`), SEC2 pointer guard, reserved runlist `127` rejection, full RX transport/sequence/private-result/opcode-payload correlation before cursor commit, physically qualified RM-owned 1 TiB VASpace (`flags=0`, `vaBase=0`, `vaSize=1,099,511,627,776` B) + 5-level Blackwell GMMU (up to 64 GiB), 8-channel self-healing `0xcec0` TSG pool, QMDv5 + GPFIFO + BAR0 doorbell, M16 probe, 48-SM `OMMA.SF.SP.168128` sparse tensor instruction-throughput microkernel (with checked `OFF_FAULT` receipt), persistent SHM mailbox, pre-SEC2 `GSP_PENDING` custody + confirmed RPC 47 unload + `VFIO_IOMMU_UNMAP_DMA` returned-size validation + exclusive `O_EXCL\|O_NOFOLLOW` quarantine staging & custody (`EXIT_QUAR=86`), and isolated offline `selftest` | `[0..64] [--hold \| --reflex \| selftest [--selftest-dir <dir>] \| --selftest [--selftest-dir <dir>] \| --preflight-only [--reset-method <path>] \| --verify-bundle-only] [--bundle <path>] [--vfio-group <path>] [--quarantine-file <path>] [--exit-on-quarantine]` |
| [`vfio_v6_selftest.om`](vfio_v6_selftest.om) | Offline host verification suite exercising `vfio_compute_v6`, uncached window oracle, 8-channel failover/backpressure, `0666` SHM permissions, and `gb10_vfio_guard` fail-closed usage check inside an isolated `--selftest-dir` | `[--v6-bin <path>] [--guard-bin <path>] [--selftest-dir <dir>]` (defaults: `./vfio_compute_v6`, `./gb10_vfio_guard`, `/tmp`) |
| [`gb10_vfio_guard.om`](gb10_vfio_guard.om) | Advisory `flock` IPC serializer and pre/post-flight anti-wedge guard for live VFIO holder clients (requires explicit absolute regular executable `--probe-bin <abs_path>` whenever pre/post probes are enabled) | `[--check-only \| --status] [--no-pre-tv] [--no-post-tv] [--probe-bin <abs_path>] [--] <abs_cmd> [args...]` |
| [`test_vfio_host.sh`](test_vfio_host.sh) | Host-only build, strictly offline selftest, executable Round 3 `gsp_ref/{params,rpc,boot}.om` ABI + `GSP_INIT_DONE` state-machine check, anti-FLR fixture matrix, and negative-control gate (never opens `/dev/vfio*` or touches PCI/IORT/sysfs) | `sh gpu/spark/vfio/test_vfio_host.sh` |

### Modular GSP-RM Reference Components (`gpu/spark/vfio/gsp_ref/`)

The 9 protocol modules under `gpu/spark/vfio/gsp_ref/` are **reference components** synced from Round 4 hardened commit `13d4d842db34c` (NVIDIA `580.173.02` GB20B ABI) so developers can inspect each protocol stage in isolation. The 9 standalone executables listed above compile directly without linking against these protocol reference files; `fwprep.om` composes only with the 4 self-contained support units (`sha2.om`, `inflate.om`, `fw.om`, `bindata.om`).

| Module | Protocol Stage / Responsibility |
| --- | --- |
| [`gsp_ref/sec2.om`](gsp_ref/sec2.om) | SEC2 Chain-of-Trust v2 (`ver=2`, 868-byte MCTP packet, EMEM load, MSGQ TAIL-before-HEAD acknowledgement) |
| [`gsp_ref/rpc.om`](gsp_ref/rpc.om) | GSP-RM 256 KiB ring framing, 80-byte `'VPRC'` header, XOR-32 checksum, multi-slot wrap validation, and deferred RX staging (`rqstage` -> `rqrxack` / `rqrxdrop`) |
| [`gsp_ref/boot.om`](gsp_ref/boot.om) | Deterministic GSP-RM boot state machine (`RPC 72` sysinfo, `RPC 73` registry, deferred `bstage` -> semantic validation -> `bcommit`/`babort`, strict 4-byte `0x1001` `GSP_INIT_DONE` with outer `rpc_result == 0` / `rpc_result_private == 0` / `sequence == 0` accepting `580.173.02` `not_used` payload, `RPC 1`, `RPC 65`, `RPC 54`/`79`, `RPC 103`, `RPC 76`, `RPC 10` correlated `FREE`) |
| [`gsp_ref/seq.om`](gsp_ref/seq.om) | `0x1002` `GSP_RUN_CPU_SEQUENCER` bounded BAR0 register script executor (`REG_WRITE`, `REG_MODIFY`, `REG_POLL`, `DELAY_US`, `REG_STORE`) |
| [`gsp_ref/compute.om`](gsp_ref/compute.om) | Stage C compute setup, `CLASSLIST_V2` verification (`0xca6f` + `0xcec0`), disjoint 40-bit shader windows, QMDv5, and pushbuffer emission |
| [`gsp_ref/chan.om`](gsp_ref/chan.om) | Channel USERD, GPFIFO, RAMIN instance block setup, and GB20B doorbell token bit 30 (`RUNLIST_DOORBELL_ENABLE = 0x40000000`) |
| [`gsp_ref/gmmu.om`](gsp_ref/gmmu.om) | 5-level Blackwell GMMU VER3 page-table builder (PD4 -> PD3 -> PD2 -> PD1 -> PD0/PTE, `PCF=0x11`, 2 MiB and 4 KiB pages) |
| [`gsp_ref/rmchan.om`](gsp_ref/rmchan.om) | RM client/device/subdevice/VAS/TSG/channel/compute-class allocation state machine: shared VASpace `[2^56, 2^57)` (`vaBase=2^56`, `vaSize=2^56`, `flags=0x04`, `numEntries=2`), full owner-tuple `rmcfgimppd` + `rmvalextva`, explicit post-channel pre-compute Profile B state `RMSPROM (33)` with `rmpromfail`/`rmpromunk`/expiry transitions, frozen post-bind setters (`rmcanmut`), `CLASSLIST_V2` check, wrap-safe `rmseqafter`, and target-portable monotonic wall-clock retry deadline (`rmnowns` / `rmcfgrmaxns`) |
| [`gsp_ref/params.om`](gsp_ref/params.om) | Self-contained little-endian NVIDIA `580.173.02` RM RPC parameter encoders: `SET_PAGE_DIRECTORY` (`RPC 54`, `PAPDAPCOH=1` sysmem coherent aperture), `UNSET_PAGE_DIRECTORY` (`RPC 79`), `NV_VASPACE_ALLOCATION_PARAMETERS` (`PAVASSHBASE=2^56`, `PAVASSHSIZE=2^56`, `PAVASSHARED=0x04`), checked `NV_CHANNEL_ALLOC_PARAMS` (`PAASSYS=1` `NV_ADDRESS_SPACE` across all 5 sysmem descriptors), and `NV0080_CTRL_CMD_GPU_GET_CLASSLIST_V2` (`0x00800292`) |
| [`gsp_ref/sha2.om`](gsp_ref/sha2.om), [`inflate.om`](gsp_ref/inflate.om), [`fw.om`](gsp_ref/fw.om), [`bindata.om`](gsp_ref/bindata.om) | Self-contained SHA-256, deflate, ELF firmware inspector, and bindata parser units composed with `fwprep.om` |

**VASpace Profile Distinction (Executable vs. Reference):** The physically qualified compute executable [`vfio_compute_v6.om`](vfio_compute_v6.om) allocates an RM-owned 1 TiB VASpace (`flags=0`, `vaBase=0`, `vaSize=1,099,511,627,776` B) before installing the 5-level Blackwell GMMU tables, whereas the modular reference profile [`gsp_ref/params.om`](gsp_ref/params.om) + [`gsp_ref/rmchan.om`](gsp_ref/rmchan.om) encodes the NVIDIA `580.173.02` shared external-VASpace profile `[2^56, 2^57)` (`flags=0x04`, `vaBase=2^56`, `vaSize=2^56`, `numEntries=2`). Both enforce NVIDIA `580.173.02` `GSP_INIT_DONE` (`4097`) validation (`rpc_result == 0`, `rpc_result_private == 0`, `sequence == 0`, exact 4-byte `not_used` payload).

**External Transport Binding Interface (`gsp_ref/` Integration Contract):** Independently compiling the 9 protocol reference modules (`boot.om`, `gmmu.om`, `chan.om`, `rmchan.om`, `compute.om`, `seq.om`, `sec2.om`, `rpc.om`, `params.om`) requires the caller to compose one explicit transport/replay binding unit (such as `gpu/driver/gsp/replay.om` or `gpu/driver/gsp/transport.om` in `omega-mv`) that defines:
- **MMIO & channel transport hooks:** `gsrd(off ulong) to ulong`, `gswr(off ulong, v ulong) to void`, `gsbind(chid uint, tok uint, ent uint, gpva ulong, upa ulong, ipa ulong) to long`, `gsdisable(chid uint) to long`, `gsidle(chid uint) to long`
- **Boot queue, clock & quarantine hooks:** `bemit(...)`, `bstage()`, `bcommit()`, `babort()`, `blost()`, `bcanrst()`, `rmnowns()` (plus `siout` sysinfo buffer)
- **Window publication hooks:** `mmwpublish(gen ulong) to long`, `mmwmutable() to bool`

---

## 2. Compile Everything with Only `omc`

From the repository root on AArch64 Linux (DGX Spark):

```sh
OMC=./seed/out/omc
mkdir -p build/spark-vfio

# Standalone OM-2 tools
for tool in iort_audit iort_patch bar0_ident vfio_probe vfio_gsp_boot vfio_compute_v6 vfio_v6_selftest gb10_vfio_guard; do
  "$OMC" --out "build/spark-vfio/$tool" < "gpu/spark/vfio/$tool.om"
  chmod +x "build/spark-vfio/$tool"
done

# Standalone fwprep (composed from self-contained gsp_ref units)
cat gpu/spark/vfio/gsp_ref/sha2.om \
    gpu/spark/vfio/gsp_ref/inflate.om \
    gpu/spark/vfio/gsp_ref/fw.om \
    gpu/spark/vfio/gsp_ref/bindata.om \
    gpu/spark/vfio/fwprep.om | "$OMC" --out build/spark-vfio/fwprep
chmod +x build/spark-vfio/fwprep
```

Run the complete host-only build, Round 3 ABI check, anti-FLR fixture matrix, and offline verification suite (safe to run on any host; never opens `/dev/vfio*` or touches PCI/IORT):

```sh
sh gpu/spark/vfio/test_vfio_host.sh
```

Run static hazard inspection across every `.om` source file:

```sh
for f in gpu/spark/vfio/*.om gpu/spark/vfio/gsp_ref/*.om; do
  ~/.local/bin/omega-inspector scan "$f" --strict
done
```

---

## 3. Bring-Your-Own Signed GSP Firmware & Verification Contracts

This repository contains **only Pure Seeded Omega source code**. No NVIDIA firmware binaries, extracted microcode blobs, or packed bundles are stored in git. On your DGX Spark, supply your locally installed NVIDIA 580.173.02 GSP firmware and matching open-gpu-kernel-modules 580.173.02 bindata sources:

- **Signed GSP firmware:** `/lib/firmware/nvidia/580.173.02/gsp_ga10x.bin` (75,012,080 bytes; pinned SHA-256 `32cb7cf3e77f97e92f6e92135939ccb3ba382748144569c0dfccf3338d43d963`)
- **Open kernel module bindata sources:** `NVIDIA/open-gpu-kernel-modules` tag `580.173.02` (`src/nvidia/generated/g_bindata_kgspGetBinArchiveGspRmFmcGfwProdSigned_GB20B.c` and `g_bindata_kgspGetBinArchiveGspRmBoot_GB20B.c`)

Extract and verify the GB20B artifacts into a private `0700` directory with `fwprep`:

```sh
umask 077
./build/spark-vfio/fwprep \
  /lib/firmware/nvidia/580.173.02/gsp_ga10x.bin \
  /path/to/open-gpu-kernel-modules-580.173.02 \
  /var/tmp/spark-fw-gb20b \
  gb20b
```

### Exact Firmware Verification Guarantees by Workflow

Each supported executable enforces an explicit verification guarantee before VFIO device access:

| Workflow | Invocation | Pre-VFIO Verification Performed at Runtime |
| --- | --- | --- |
| **Mandatory 15-Line Manifest (`vfio_gsp_boot --fwdir`, recommended)** | `vfio_gsp_boot --fwdir <dir> --fwfile /lib/firmware/nvidia/580.173.02/gsp_ga10x.bin [--verify-fw-only]` | Full streaming FIPS 180-4 SHA-256 verification before opening VFIO: parses the exact 15-line `fw.gb20b.manifest` (version `580.173.02`, pinned `build_id`, pinned `fmc_src`/`boot_src` digests, `UCODE_DESC_PROD`), enforces pinned `gsp_ga10x.bin` SHA-256 (`32cb7cf3...`), hashes `gsp_ga10x.bin`, `.fwimage`, `.fwsignature_gb20y`, and all 5 `fwprep` blobs (`fmc.img`, `fmc.hash`, `fmc.pubkey`, `fmc.sig`, `bl.img`) against manifest digests. Legacy `--bundle` is **refused fail-closed (`rc=22`)** on `vfio_gsp_boot`. |
| **Legacy Packed Bundle (`vfio_compute_v6 --bundle`)** | `vfio_compute_v6 [0..64] --bundle <path> --vfio-group /dev/vfio/20` | Structural pre-VFIO validation before opening VFIO: verifies the 4096-byte bundle TOC (`6..8` entries), exact `bl.img` (`212,992` B) and `fmc.img` (`212,296` B) sizes, ELF64 section headers, non-zero `.fwimage`, and exact `4,096` B `.fwsignature_gb20y` (with `parse_gsp_elf_fd` Trap 5 fix). Does **not** compute a runtime SHA-256 hash over the bundle container; cryptographic pinning occurs offline when `fwprep` extracts the inputs. |

### Uniform Anti-FLR Preflight, C6 Release-Safety Gate & Confirmed Teardown

1. **Uniform Canonical Anti-FLR Guard (All 3 VFIO Executables):** Before opening `/dev/vfio/vfio`, all three VFIO-opening executables (`vfio_probe`, `vfio_gsp_boot`, and `vfio_compute_v6`) run the byte-identical fail-closed `check_reset_buf` + `check_reset_fd` + `check_reset_method_empty` preflight directly against the immutable canonical sysfs path `/sys/bus/pci/devices/000f:01:00.0/reset_method`. Custom `--reset-method <path>` overrides are strictly restricted to offline `--preflight-only` fixture testing and are rejected fail-closed (`rc=22`) in physical and selftest modes. The preflight reads to EOF, accepts only empty or ASCII whitespace (`' '`, `\t`, `\r`, `\n`) below 256 bytes, and rejects any non-whitespace byte (including NUL and control characters), unreadable file, or `>= 256`-byte payload. Offline `--preflight-only` (all three tools) and physical `vfio_probe`/`vfio_compute_v6` fail with `step=1 rc=-16` (`EBUSY`), while physical `vfio_gsp_boot` enforces the same reset check inside its C6 release-contract gate and exits `85` with `BLOCKED_OPERATOR: release_contract unproven (SBR/D3cold) code=-101`, preventing Linux `vfio-pci` PCIe FLR from triggering a GB20B SoC Trap 18 reset. Set `echo "" > /sys/bus/pci/devices/000f:01:00.0/reset_method` before binding `vfio-pci`.
2. **Affirmative C6 Release-Safety Gate & Quarantine Custody (`vfio_gsp_boot`, Round 3 `b1ad6936c9`):** On physical boot (never inside offline `--selftest`), `vfio_gsp_boot` additionally verifies the full 7-invariant C6 platform release-safety contract (including affirmative endpoint `000f:01:00.0/no_bus_reset == 1` and root-port `000f:00:00.0/no_bus_reset == 1` via `lstat`+`O_NOFOLLOW`+`S_IFREG`, D3cold disabled on EP+RP, and `vfio_pci` `disable_idle_d3`), checks `VFIO_IOMMU_UNMAP_DMA` returned size against requested size, and escalates any unresolved teardown failure into persistent `lstat`-checked quarantine custody (`EXIT_QUAR=86`, `--quarantine-file <path>`, `--exit-on-quarantine`).
3. **Confirmed RPC 47 Unload, Pre-SEC2 Custody, Correlated RX & Exclusive Shared Persistent Quarantine Contract:** Both `vfio_gsp_boot` and `vfio_compute_v6` enforce full transport envelope validation (XOR-32 checksum, monotonic RX element sequence, `RQVER`, `'VPRC'`, zero non-CC header bytes), sequence correlation, `rpc_result == 0`, `rpc_result_private == 0`, and opcode-specific payload validation (including NVIDIA `580.173.02` `GSP_INIT_DONE (4097)` exact 4-byte `not_used` payload per `g_rpc-structures.h:1545-1550` and `RPC 47` exact 8-byte payload, refusing unexpected opcodes fail-closed) **before** advancing the RX consumer cursor; arm live/uncertain GSP custody (`rcfg[2]=2` / `GSP_PENDING`) **before** publishing the SEC2 queue doorbell; preserve the exact initiating `(step, rc)` fault pair via `abort_physical` before teardown runs so subsequent unload errors never overwrite `QUARANTINE_CAUSE`; retain custody until all three unload confirmations succeed (`RPC 47` reply `status=0`, `NV_PGSP_FALCON_MAILBOX0 == 0x80000000`, and `NV_PRISCV_RISCV_CPUCTL` halt bit 4); validate `VFIO_IOMMU_UNMAP_DMA` returned size against requested size; escalate any unresolved GSP or DMA ownership into a shared per-device persistent `lstat`-checked quarantine sentinel (`/run/omega-vfio-quarantine-000f-01-00.0`, unconditionally checking both `/run/omega-vfio-quarantine-000f-01-00.0` and legacy `/var/tmp/omega_vfio_gb20b.quarantine` during physical admission, treating `--quarantine-file <path>` strictly as an additional physical-mode restriction, persisting via fresh exclusively owned staging files created with AArch64 `O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW|O_CLOEXEC` + `fstat` `S_ISREG` + `fsync` + atomic `renames` + parent-directory `O_DIRECTORY` `fsync` to the canonical default plus any distinct custom path, `EXIT_QUAR=86`, holding VFIO descriptors open until process termination unless `--exit-on-quarantine`); and emit the terminal `PASS` line only after confirmed unload and clean resource release (`unload == 0` and `cleanup == 0`). Offline selftests isolate all temporary fixtures under `--selftest-dir <dir>` and use fixture-owned descriptors rather than hardcoded literal fd numbers.
4. **Explicit `gb10_vfio_guard` Probe Requirement:** `gb10_vfio_guard` has no hidden external binary default. Whenever pre-flight or post-flight probes are enabled, pass an absolute regular executable file via `--probe-bin <abs_path>` (verified for leading `'/'`, `S_ISREG` via `stat`, and `X_OK` via `faccess` before acquiring `/tmp/omega_vfio_ipc.lock`, rejecting relative paths and directories with `rc=81`), or explicitly disable probes with `--no-pre-tv --no-post-tv` (or `--check-only --no-pre-tv`).

### Live Boot & Compute Invocation (Inside an Exclusive VFIO Window)

```sh
# 0. Verify anti-FLR preflight and offline 8-of-8 firmware manifest before opening VFIO
./build/spark-vfio/vfio_probe --preflight-only
./build/spark-vfio/vfio_gsp_boot \
  --verify-fw-only \
  --fwdir /var/tmp/spark-fw-gb20b \
  --fwfile /lib/firmware/nvidia/580.173.02/gsp_ga10x.bin

# 1. Rung 2A: Boot GSP-RM directly from verified 15-line fwprep manifest + local gsp_ga10x.bin
./build/spark-vfio/vfio_gsp_boot \
  --fwdir /var/tmp/spark-fw-gb20b \
  --fwfile /lib/firmware/nvidia/580.173.02/gsp_ga10x.bin \
  --vfio-group /dev/vfio/20

# 2. Rung 2B + Rung 3: Full 8-channel compute + 48-SM OMMA.SF.SP.168128 tensor run (default 8 GiB, up to 64 GiB)
./build/spark-vfio/vfio_compute_v6 \
  32 \
  --bundle /path/to/spark-bundle.img \
  --vfio-group /dev/vfio/20

# Persistent holder mode (exposes /tmp/omega_vfio_kern.shm + /dev/shm/omega_vfio_vram.bin)
./build/spark-vfio/vfio_compute_v6 \
  32 --hold \
  --bundle /path/to/spark-bundle.img \
  --vfio-group /dev/vfio/20

# Guarded client launch (requires explicit --probe-bin or --no-pre-tv --no-post-tv)
./build/spark-vfio/gb10_vfio_guard --no-pre-tv --no-post-tv -- /abs/path/to/client
```

---

## 4. Honest Hardware Verification Verdicts

Each execution tier carries an explicit scope verdict. Host-only selftest passes are never reported as physical GPU qualification.

### Host-Only Offline Verification (`HOST_VERIFIED`)

- **Verdict:** `HOST_VERIFIED` (`hardware=NOT_RUN`)
- **Scope:** Compiles all 9 top-level tools with `seed/out/omc`, runs the executable Round 3/4 `gsp_ref/{params,rpc,boot}.om` NVIDIA `580.173.02` ABI + `GSP_INIT_DONE` state-machine check (`PAPDAPCOH=1` RPC 54 aperture, VASpace `[2^56, 2^57)` `vaSize=2^56`/`flags=0x04`/`numEntries=2`, `PAASSYS=1` channel sysmem descriptors, and executed `boot.om` positive `0`/`0xdeadbeef` `not_used` + malformed-length/nonzero-outer-result/nonzero-priv/nonzero-seq `INIT_DONE` replies), executes strictly offline `vfio_gsp_boot --selftest` (synthetic C6 fixtures only, zero live PCI sysfs access), `vfio_compute_v6 selftest` (`init_done=ok`, `dma_unmap=ok`, `r4_guards=ok`, `quarantine=ok`, `rx_corr=ok`, `stream_align=ok` covering `65,529..65,536` B + unaligned dst), `vfio_v6_selftest`, offline anti-FLR `--preflight-only` fixture checks across all 3 VFIO tools (`vfio_probe`, `vfio_gsp_boot`, `vfio_compute_v6`), quarantine sentinel refusal checks, `gb10_vfio_guard` pre-lock `--probe-bin` controls, and `omega-inspector scan --strict` across all 22 `.om` files without opening `/dev/vfio*` or touching PCI/IORT/sysfs hardware.
- **Reproduce:** `sh gpu/spark/vfio/test_vfio_host.sh`

### Live DGX Spark GB10 with Opt-In Early-Initrd ACPI IORT Override (`MICROKERNEL_SASS_PASS`)

- **Verdict:** `MICROKERNEL_SASS_PASS` (register-resident sparse tensor instruction-throughput SASS microkernel executed inside an 8 GiB mapped VFIO compute aperture)
- **Kernel & aperture metadata:** `ctas=48`, `warps=384`, `mode=2`, `iters=65536` of Blackwell `OMMA.SF.SP.168128` 2:4 sparse NVFP4 tensor instructions inside an 8 GiB mapped compute aperture (verified up to 32 GiB / 64 GiB upper-boundary probe)
- **Measured instruction throughput:** `1000.16 TFLOP/s` (`tflops_x100=100016`) over Pure Seeded Omega VFIO + SMMUv3 + direct GSP-RM RPC + 5-level GMMU + QMDv5
- **Fault telemetry:** `XID_DELTA=0` (`xid_before=0`, `xid_after=0`, hardware `OFF_FAULT` `fault_st=0`, clean `RPC 47` `GSP_UNLOAD` teardown)
- **Prerequisite:** Reversible early-initrd ACPI IORT override built by `iort_patch` (setting `ACPI_IORT_RMR_REMAP_PERMITTED` bit 0 on `RMR_NODE idx=50`), loaded via Linux `CONFIG_ACPI_TABLE_UPGRADE` without touching UEFI NVRAM or SPI flash.

### Stock DGX Spark with Unpatched ACPI IORT (`BLOCKED_HARDWARE`)

- **Verdict:** `BLOCKED_HARDWARE`
- **Cause:** Stock DGX Spark firmware ships ACPI IORT `RMR_NODE idx=50` with `flags` bit 0 (`ACPI_IORT_RMR_REMAP_PERMITTED`) cleared (`remap_permitted=0`). Linux `iommu.c` sets `dev->iommu->require_direct=1` on PCI `000f:01:00.0`, causing VFIO/IOMMUFD group attachment to return `-EINVAL`.
- **Diagnosis:** Run `iort_audit` (reports `VERDICT=NON_RELAXABLE_DIRECT_RMR_PRESENT`) and `bar0_ident` (read-only sysfs `resource0` check confirming `BOOT_0=0x1bb000a1` and `BOOT_42=0x1bba1000` without VFIO DMA).
- **Resolution:** Either use Omega's native NVRM/UVM `driver spark` path (works immediately on stock unpatched kernels), or apply the reversible opt-in early-initrd `iort.aml` override built by `iort_patch` for direct VFIO + ARM SMMUv3 ownership.
