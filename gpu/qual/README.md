<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# gpu/qual: Pure-Omega Physical Hardware Qualification Kit (x86-64 Linux & Non-NVIDIA GPUs)

This directory holds standalone pure-Omega (`seed/out/omc`) qualification binaries designed to prove
**physical hardware execution** for targets that still require physical hardware qualification rather
than emulator or CPU-only checks:

| File | Target | Purpose |
| --- | --- | --- |
| `x86linux_qual.om` | `target x86linux` | Native x86-64 Linux physical qualification: detects emulation (`qemu-x86_64` / non-x86 kernel) and refuses (`exit 3`, `BLOCKED_HARDWARE`) unless run on real x86-64 Linux hardware; exercises integer/overflow/shift semantics, IEEE-754 `f32`/`f64` + `sqrt` + `bitcast`, NIST SHA-256 vectors, `cpufence`/`cpurelax`/`monons`, and `fork`+`waitpid` trap controls (traps 1, 2, 3, 5 -> exits 101, 102, 103, 105); prints a SHA-256 receipt. |
| `non_nvidia_qual.om` | `aarch64` & `target x86linux` | Non-NVIDIA physical GPU discovery & pre-flight qualification: scans PCI display devices (`0x1002` AMD, `0x8086` Intel, `0x10de` NVIDIA), AMD KFD topology nodes (`/sys/class/kfd/kfd/topology/nodes` with `vendor_id 4098` and `simd_count > 0` for containerized hosts), `/dev/kfd`, `/dev/dri/renderD128`, and `/etc/OpenCL/vendors`; refuses (`exit 3`, `BLOCKED_HARDWARE`) on NVIDIA-only or CPU-only hosts. |
| `qual_test.om` | host | Pure-Omega host classification & negative-control test suite. |
| `gate.sh` | host / target | Compiles all units with `seed/out/omc`, checks synthetic AMD/Intel/NVIDIA-only fixtures, verifies `x86linux_qual` refuses under QEMU (`exit 3`) and passes `--allow-emulated-selftest`, and runs live host inventory. |

## Running on physical target hardware

1. **Physical x86-64 Linux host**:
   ```sh
   OMC=seed/out/omc sh gpu/qual/gate.sh
   ```
   On a real x86-64 Linux machine, `x86linux_qual` exits `0` with `EXEC_CLASS=PHYSICAL_X86_64`, `checks=12`, `traps=4/4`, and a `RECEIPT_SHA256=...`.
2. **Physical AMD (MI300X / gfx942) host**:
   `non_nvidia_qual` confirms PCI `0x1002` or KFD topology (`vendor_id 4098`, `simd_count > 0`) + `/dev/kfd`, then run `gpu/amd/kfd/launch-e2/` and `tests/gates/run.sh gpu-amd`.
3. **Physical Intel Xe2/Xe3 (Panther Lake) host**:
   `non_nvidia_qual` confirms PCI `0x8086` + `/dev/dri/renderD128`, then run `launch probe` and `launch fence-test` from `gpu/intel/xe/launch.om`.
4. **Physical OpenCL/SPIR-V non-NVIDIA GPU host**:
   Run `OMC=seed/out/omc sh gpu/spirv/check.sh` and `sh gpu/spirv/omega-run.sh`.

## Current Hardware Status

- **x86-64 Linux & AMD MI300X physical qualification (`2026-12-11`):** Verified in `evidence/amd-session-b-20261211/README.md` (`FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `layers=64`, `tokens=286`, `payload_bytes=30166540000`, `XID_DELTA=0`): `x86linux_qual` reported `EXEC_CLASS=PHYSICAL_X86_64` (`checks=12`, `traps=4/4`), and `non_nvidia_qual` exited `0` reporting `GPU_AMD_KFD_NODES count=1` and `DEV_KFD=present`.
- **DGX Spark host gate (`BLOCKED_HARDWARE` negative control):** DGX Spark carries only NVIDIA GB10 (`0x10de:0x2e12`); `non_nvidia_qual` confirms `GPU_AMD_PCI count=0`, `GPU_AMD_KFD_NODES count=0`, `GPU_INTEL_PCI count=0`, `GPU_NVIDIA_PCI count=1`, `VERDICT=BLOCKED_HARDWARE` (`exit 3`), and `x86linux_qual` under `qemu-x86_64` refuses default execution (`exit 3`) while `--allow-emulated-selftest` completes all 12 checks and 4/4 trap controls.
- **Intel Panther Lake / Xe physical qualification**: `BLOCKED_HARDWARE` / `NOT_RUN` (to be done when equipment is available).
