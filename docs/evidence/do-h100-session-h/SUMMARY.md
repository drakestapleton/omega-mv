# NVIDIA H100 (sm_90) Session H Hardware Receipt (2026-12-12)

What this unlocks: Pure seeded Omega (`OM-2`) now runs live NVIDIA Hopper H100 (`sm_90`) Zero-CUDA compute directly from a static x86-64 ELF executable (`h100-bringup-x86`, zero `NEEDED` dynamic libraries, zero `libcuda.so`, zero `libcudart.so`, zero `ptxas` at runtime) over Linux `/dev/nvidiactl`, `/dev/nvidia0`, and `/dev/nvidia-uvm` using `NVCBC0_QMDV04_00` (`384`-byte inline QMD, `0xCBC0` `HOPPER_COMPUTE_A`, `0xC86F` `HOPPER_CHANNEL_GPFIFO_A`, `0xC661` `AMPERE_USERMODE_A`) on ephemeral DigitalOcean H100 SXM5 80GB silicon (`$0.13` winning burst, destroyed immediately after run), achieving exact `0`-mismatch `HMMA.16816.F32.BF16` GEMM and `824,461 MB/s` (`824.5 GB/s`) HBM3 bidirectional copy with `XID_DELTA=0`.

- **Hardware target:** DigitalOcean `gpu-h100x1-80gb` (`nyc2`, droplet ID `629305851`, `destroyed=1`, `actual_cents=13`), `NVIDIA H100 80GB HBM3` (`10de:2330` rev `a1`, `sm=0x900`, classes `0xcbc0,0xc86f,0xc661`, `gpf_sz=368`), Linux `6.8.0-149-generic`, NVIDIA Open Kernel Module `580.196.11`.
- **Source bundle:** `gpu/nvidia/hopper/{context.om,qmd.om,sm90_enc.om,h100_bringup.om,gate.sh,session-h/{pack.sh,run-session-h.sh}}`, `h100-session-h-bundle.tar.gz` SHA-256 `ea69f29ff396f77d50be580006ad10073f27caa2c17e5700b8bdda1a75d6bbfb`.
- **Spend accounting (DO hard cap `$50.00`):** Winning Burst 6 cost `$0.13` (cumulative M3 H100 bring-up Bursts 1-6: `$1.13`; total M1-M3 cumulative DO spend: `$1.95`, `0` active droplets).
- **Clean telemetry & binary proof:** `XID_BEFORE=0`, `XID_AFTER=0`, `XID_DELTA=0`, `BRINGUP_RC=0`, empty `h100-bringup.stderr` (`0` bytes), `file`/`readelf -d` confirm statically linked x86-64 ELF with zero dynamic `NEEDED` entries.

## 1. Stage H0 and Stage H1 Microkernel Probe

- **Audit metadata:** `workload_scope=MICROKERNEL_SASS_PASS`, `workload_kind=vecadd`, `code_bytes=384`, `payload_bytes=262144`, `XID_DELTA=0`.

| Stage | Scope | Verification | Result |
| :--- | :--- | :--- | :--- |
| `STAGE_H0` (`host_sem_probe`) | Host GPFIFO + `0xC661` doorbell | `sem=77` via UVM sysmem semaphore | `PASS` |
| `STAGE_H1_SYSMEM` (`vecadd`) | `384`-byte SM90 kernel (`<= 512`) | `65536` elements in sysmem, `mismatch=0` | `PASS` |
| `STAGE_H1_VRAM` (`vecadd`) | `384`-byte SM90 kernel (`<= 512`) | `65536` elements in VRAM, `mismatch=0` | `PASS` |

## 2. Stage H2 HBM3 Copy & Stage H3 BF16 Tensor Core GEMM

- **Audit metadata:** `workload_scope=FULL_WORKLOAD_GPU_PASS`, `workload_kind=gemm`, `gemm_shape=2048x2048x2048`, `payload_bytes=268435456`, `XID_DELTA=0`.

| Stage | Kernel / Workload | Scale / Shape | Measured Performance | Result |
| :--- | :--- | :--- | :--- | :--- |
| `STAGE_H2_HBM3_COPY` | `sm90_emit_hbm3_copy` (`640`-byte `LDG.E.128`/`STG.E.128`) | `128 MiB -> 128 MiB` (`268435456` bytes) | `median_us=325`, `824,461 MB/s` | `PASS`, `mismatch=0` |
| `STAGE_H3_GEMM_256` | `sm90_emit_bf16_gemm` (`2688`-byte `HMMA.16816.F32.BF16`) | `256 x 256 x 256` (full check) | exact CPU parity | `PASS`, `checked=65536 mismatch=0 max_err_u32=0` |
| `STAGE_H3_GEMM_1024` | `sm90_emit_bf16_gemm` (`HMMA.16816.F32.BF16`) | `1024 x 1024 x 1024` | `median_us=635`, `3,378 GFLOPS` (`3.38 TFLOPS`) | `PASS`, `spot_checked=256 mismatch=0` |
| `STAGE_H3_GEMM_2048` | `sm90_emit_bf16_gemm` (`HMMA.16816.F32.BF16`) | `2048 x 2048 x 2048` | `median_us=4768`, `3,602 GFLOPS` (`3.60 TFLOPS`) | `PASS`, `spot_checked=256 mismatch=0` |

## 3. Reproducible Gates & Checksums

- **Offline gate:** `sh gpu/nvidia/hopper/gate.sh` (`omega-inspector scan --strict` `CLEAN` on all 4 `.om` units, zero `NEEDED`, `H100_DRY_GATE=PASS` with 6 QMD negative controls and 6 `hb_s32_to_f32`/`hb_s32_to_bf16` checks, `nvdisasm --binary SM90` opcode and constant-bank checks, pinned `cudapp.lock` untouched).
- **Bundle gate:** `sh gpu/nvidia/hopper/session-h/pack.sh /tmp/h100-session-h-live && bash /tmp/h100-session-h-live/bundle/run-session-h.sh --dry` -> `SESSION_H_DRY_GATE=PASS`.
- **Checksum verification (from repo root):**
  - `(cd docs/evidence/do-h100-session-h && sha256sum -c SHA256SUMS)`
  - `sha256sum -c docs/evidence/do-h100-session-h/SHA256SUMS.txt`
