# gpu/intel: pure-Omega Intel Xe2 (Battlemage) / Xe3 (Panther Lake) GPU backend

Pure seeded-Omega (`om2`) Intel Xe GPU layer built by `seed/out/omc`, following the same architecture as `gpu/amd/` (`gpu/amd/kfd/` + `gpu/amd/gfx942/`).

## Layout

| Path | Role |
| --- | --- |
| `gpu/intel/xe/requests.tsv` | Linux `drm/xe` UAPI ioctl numbers, struct sizes, and field offsets (verified against `/usr/include/drm/xe_drm.h`). |
| `gpu/intel/xe/records.om` | Little-endian wire-record serializer for `requests.tsv` (zero-initialized reserved/pad fields, strict bounds). |
| `gpu/intel/xe/batch.om` | Intel Xe2 (`Xe2HpgCore` / Battlemage) and Xe3 (`Xe3Core` / Panther Lake) CCS batch buffer builder & validator, bitfield-verified against Intel `compute-runtime` `hw_cmds_generated_xe2_hpg_core.inl` and `hw_cmds_generated_xe3_core.inl` (identical 7-command 79-dword layout: `PIPELINE_SELECT` `0x69040302`, `STATE_BASE_ADDRESS` `0x61010014`, `STATE_COMPUTE_MODE` `0x61050001`, `CFE_STATE` `0x72000004`, `COMPUTE_WALKER` `0x72080026` with IDD DW19..26 / PostSync DW27..31 / InlineData DW32..39, `PIPE_CONTROL` `0x7a000a04`, `MI_BATCH_BUFFER_END` `0x05000000`, plus `batch fence`). |
| `gpu/intel/xe/isa.om` | Intel Xe2/Xe3 EU 128-bit instruction encoder & validator (`vadd`, `fsum16`, `gemm16`, `rmsnorm`, `fp8_gemv`, `dpas_bf16` using verified `Op::DPAS = 0x59` and bitwise ops from IGC `ModelXe2.hpp`, explicit SWSB dependency tokens, exact LSC stateless A64 D32 `send` descriptors from IGC `MessageDecoderLSC.cpp`, separate FP32 `mul`/`add`, IEEE `math.invm` + `madm` 0-ulp reciprocal refinement for `rmsnorm`, mandatory EOT termination). |
| `gpu/intel/xe/plan.om` | Deterministic 12-step `drm/xe` compute submission plan for `vadd`, `fsum16`, `gemm16`, `rmsnorm`, `fp8_gemv`, and `dpas_bf16` covering discrete VRAM (`WC`, `NEEDS_VISIBLE_VRAM`, `pat_index=0`) and coherent SYSMEM (`WB`, `pat_index=1`). |
| `gpu/intel/xe/launch.om` | Full pure-Omega Battlemage (Xe2) and Panther Lake (Xe3) `drm/xe` userspace driver (`selftest`, `dry-run`, `probe`, `fence-test`, `run-vadd`): queries `ENGINES`, `MEM_REGIONS`, and `CONFIG` (`REV_AND_DEVICE_ID` + `HAS_VRAM`), uses verified Linux `drivers/gpu/drm/xe/xe_pat.c` `xe2_pat_table` indices (`pat_sys=1` coherent WB SYSMEM, `pat_vram=0` WC visible VRAM on discrete Battlemage Arc B580/B60), submits 79-dword CCS batches (`XE_EXEC`), and polls `PIPE_CONTROL` QWORD fences via `mapread` + `cpufence`/`cpurelax`. Compiles for both AArch64 and static `target x86linux`. |
| `gpu/intel/gate.sh` | Host-only verification gate (compiles all 5 `.om` units, runs 11-ioctl selftest, checks wire sizes, validates CCS batches and Xe ISA binaries, runs negative controls). |

## Status

- **Compiler ioctl allowlist (`seed/omc/omc.om`)**: All 11 `DRM_IOCTL_XE_*` / `DRM_IOCTL_GEM_CLOSE` requests are in `omc`'s checked `kfdctl` allowlist (rebuilt from the 408-byte seed to fixpoint matching `seed/out/omc.sha256`).
- **Host gate (`sh gpu/intel/gate.sh` + `launch dry-run`)**: `PASS` on AArch64 Linux (`seed/out/omc`), including static `x86linux` cross-compile of `launch.om`, 11-ioctl kernel `-EBADF` selftest, 79-dword Xe2/Xe3 CCS batch self-check, and 6/6 EU kernel checks + missing-EOT negative control.
- **Physical Intel Battlemage (Xe2) / Panther Lake (Xe3) `drm/xe` execution**: `NOT_RUN` (no physical Intel GPU attached to this build host; static `x86linux` binary ready for direct bring-up on Arc B580 / Arc Pro B60 Linux).
