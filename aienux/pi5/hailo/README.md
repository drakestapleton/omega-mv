<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Aienux Raspberry Pi 5 AI HAT+ (Hailo PCIe UEFI Probe)

## What This Unlocks

You can build a single deterministic AArch64 UEFI image (`BOOTAA64.EFI`) directly from Pure Seeded Omega (`seed/out/omc`) that boots the Aienux Allen workspace on Raspberry Pi 5 over UEFI GOP, enumerates PCIe devices through UEFI `EFI_PCI_IO_PROTOCOL`, identifies Raspberry Pi AI HAT+ accelerators (Hailo-8/8L and Hailo-10H) plus the RP1 I/O hub, decodes 64-bit BARs and PCIe link speed/width, displays live status inside Allen (`hailo` / `pci`), and writes a full diagnostic log to `\AIENOS\HAILO.LOG` (falling back to `\HAILO.LOG`).

## Files

| File | Role |
|---|---|
| `hailo_parse.om` | Pure Omega PCIe config parser, 64-bit BAR decoder, PCIe capability link decoder, device classifier, and summary/log formatter (host-testable, no UEFI calls). |
| `hailo_pci.om` | UEFI `EFI_PCI_IO_PROTOCOL` bus enumerator, bounded capability walker (48-step loop and visited-bitmap guard), console output, and FAT log writer (`\AIENOS\HAILO.LOG` or `\HAILO.LOG`). |
| `hlbridge.om` | Allen UI bridge exposing live boot probe status and interactive `hailo` / `pci` re-probe commands. |
| `gop.om` | UEFI Graphics Output Protocol linear RGB/BGR framebuffer handler for `target a64efi`. |
| `test_hailo_pci.om` | Host unit test suite and negative controls covering Hailo-8/8L, Hailo-10H, RP1, 64-bit BARs, I/O BAR rejection, capability loop guards, and summary clamping. |
| `build-efi.sh` | Pure POSIX build script assembling `BOOTAA64.EFI` (`target a64efi`) from repo `seed/a64efi/efirt.om`, `aienux/units.tsv`, and `aienux/pi5/hailo/*.om` via `seed/out/omc`. |
| `test_hailo_pci.sh` | Host verification suite running `omega-inspector scan --strict` (5/5), `test_hailo_pci.om`, 5 Rule 24 mutants, deterministic PE32+ ARM64 `BOOTAA64.EFI` build verification, and CLI negative controls. |

## Recognized PCIe Devices

| Device | Vendor:Device | Decoded Info |
|---|---|---|
| Hailo-8 / Hailo-8L (AI HAT+) | `1e60:2864` | Segment/BDF, PCIe Gen/width, 64-bit `BAR0`, `BAR2` |
| Hailo-10H (AI HAT+ 2) | `1e60:45c4` | Segment/BDF, PCIe Gen/width, 64-bit `BAR0`, `BAR2`, `BAR4` |
| Raspberry Pi RP1 | `1de4:0001` | Segment/BDF, PCIe Gen/width, `BAR0`, `BAR2` |

## Build and Verify

Run the full host verification suite (includes parser tests, 5 Rule 24 mutants, `omega-inspector --strict`, and deterministic `BOOTAA64.EFI` build):

```sh
sh aienux/pi5/hailo/test_hailo_pci.sh
```

Build a standalone `BOOTAA64.EFI` image to an explicit path (or omit the argument to emit into a fresh `mktemp` directory):

```sh
sh aienux/pi5/hailo/build-efi.sh /tmp/BOOTAA64.EFI
```

## Verification Status

| Scope | Status | Evidence |
|---|---|---|
| `HOST_VERIFIED` | `PASS` | `sh aienux/pi5/hailo/test_hailo_pci.sh`: `omega-inspector --strict` 5/5 `CLEAN`, `test_hailo_pci.om` PASS, 5/5 Rule 24 mutants killed (`m1_vid`, `m2_did8`, `m3_bar64`, `m4_caploop`, `m5_linksta`), deterministic `BOOTAA64.EFI` (`556,544` bytes, PE32+ ARM64, SHA-256 `f0be9b91605283045b4e1c00c355fbba25b26925311f83d32ddcedc7c540b988`), 3/3 `build-efi.sh` CLI negative controls (`rc=2`). |
| `EMULATOR_VERIFIED` | `PASS` | Booted bit-identical `556,544`-byte `BOOTAA64.EFI` (`f0be9b916052...`) in QEMU AArch64 `virt` with EDK2 UEFI firmware; rendered Allen GOP workspace, enumerated 3 virtual PCIe devices (`1b36:0008`, `1b36:000d`, `1b36:0005`), and printed `[AIENUX-PI5] Hailo/PCIe Probe` + `SUMMARY: HAILO NOT_FOUND PCI=3 RP1=0 VOL=3`. |
| `PI5_SILICON` | `NOT_RUN` | Physical Raspberry Pi 5 + AI HAT+ (Hailo-8/8L or Hailo-10H) hardware boot has not been executed yet; remains `NOT_RUN` until booted on physical Pi 5 hardware. |
