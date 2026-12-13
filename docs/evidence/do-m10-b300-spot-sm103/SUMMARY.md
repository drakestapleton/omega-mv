# Milestone 10: NVIDIA Blackwell Ultra B300 (`sm_103`) Zero-CUDA Pure-OM-2 Stack

Status: OFFLINE_VERIFIED_ONLY (LIVE_B300_SILICON=NOT_RUN; DO ric1 capacity unavailable, HTTP 422, $0.00 spent)

## What This Unlocks

Omega now has a complete, statically linked, Zero-CUDA Pure Seeded OM-2 driver, `QMDV05_00` descriptor packer, microbenchmark bring-up suite, and 47-kernel `Qwen/Qwen3.8-27B-FP8` inference launcher compiled specifically for NVIDIA Blackwell Ultra B300 (`sm_103`), ready to execute the moment DigitalOcean reopens `gpu-b300x1-288gb-spot` capacity in `ric1`.

## Honest Live-Silicon Boundary

Live B300 Spot execution is **NOT_RUN**. When Burst 10A was launched against `gpu-b300x1-288gb-spot` in `ric1` (`gpu-h100x1-base`), DigitalOcean returned HTTP `422` (`{"id":"unprocessable_entity","message":"Size is not available in this region."}`), and a live `/v2/sizes` snapshot confirmed `gpu-b300x1-288gb-spot` had `regions=[]` (`$0.00` spent, `DROPLETS count=0`). No live GPU throughput, latency, or Xid claims are made in this receipt.

## Offline Verification Summary

| Gate / Artifact | Measured Offline Result | Evidence File |
|---|---|---|
| Blackwell driver & `QMDV05_00` bring-up gate (`gpu/nvidia/blackwell/gate.sh`) | `B300_OFFLINE_GATE=PASS units=4 kernels=3 neg_controls=6` (`vecadd=512 B`, `hbm3_copy=640 B`, `bf16_gemm=2816 B`; `0 INVALID` in `nvdisasm --binary SM103`; `c[0x0][0x380]`, `LDG.E.128`/`STG.E.128`, `HMMA.16816.F32.BF16`) | `m10-offline-gate.log` |
| 47-kernel `sm_103` `Qwen3.8-27B-FP8` inference & serve gate (`gpu/nvidia/blackwell/infer/gate.sh`) | `BLACKWELL_INFER_GATE=PASS units=13 kernels=47 neg_controls=2` (`265,600 B`, `0 INVALID` across `47/47` kernels in `nvdisasm --binary SM103`, `LAUNCH_B300_DRY=PASS`, `2/2` corrupted-plan `rc=64` refusals, `OMEGA_SERVE_NV_DRY_TEST PASS`) | `m10-offline-gate.log` |
| M10 bundle packager (`gpu/m10/gate.sh`) | `M10_OFFLINE_GATE=PASS` (`5/5` static x86-64 ELFs with zero dynamic `NEEDED` entries, `SHA256SUMS` verified) | `m10-offline-gate.log` |
| M9 Hopper + MI325X non-regression gate (`gpu/m9/gate.sh`) | `M9_OFFLINE_GATE=PASS arches=2` (`E4_HSACO_BUILD PASS`, `HOPPER_INFER_GATE=PASS`) | `m9-offline-gate.log` |
| Static `.om` hazard audit (`omega-inspector scan --strict`) | `CLEAN`, `reg_over=0` across all `13` Blackwell/serve `.om` units | `m10-offline-gate.log` |
| DigitalOcean capacity & droplet cleanup | `DROPLETS count=0`, HTTP `422` capacity refusal logged (`$0.00` spent) | `do-b300-422-receipt.txt`, `do-sizes-snapshot.txt`, `do-droplets-list.txt` |

## Hardware & ABI Contract Implemented (Verified Against Vendor Headers)

- **RM / UVM dynamic class probing (`gpu/nvidia/blackwell/context.om`):** Dynamically selects `BLACKWELL_COMPUTE_B` (`0xCEC0`) or `BLACKWELL_COMPUTE_A` (`0xCDC0`), `BLACKWELL_CHANNEL_GPFIFO_B` (`0xCA6F`) or `BLACKWELL_CHANNEL_GPFIFO_A` (`0xC96F`), and `BLACKWELL_USERMODE_A` (`0xC761`) / `HOPPER_USERMODE_A` (`0xC661`) / `VOLTA_USERMODE_A` (`0xC361`); admits Blackwell SM versions `0x0A00..0x0A05` (`sm_100..sm_105`, rejecting Hopper `0x0900` with `-ENODEV`).
- **`QMDV05_00` & `sm_103` CB0 (`gpu/nvidia/blackwell/qmd.om`):** Bit-exact against `clcdc0qmd.h` / `clcec0qmd.h` (`QMD_MAJOR_VERSION=5`, dynamic `SASS_VERSION=((sm & 0xf00) >> 4) | (sm & 0xf)`, `2048 B` CB0 with `SHARED_MEM_WINDOW`/`LOCAL_MEM_WINDOW` at `0x2f0`/`0x2f8`, `ntid`/`nctaid`/`0x00fffdc0` at `0x360..0x37c`, kernel params at `0x380+`, and exact `.nv.shared.<k>` section sizes including `sm_103`'s `0x400` CTA header).

## Reproduction Commands

```sh
# 1. Offline verification (runs on Spark without cloud spend)
sh gpu/m10/gate.sh
sh gpu/m9/gate.sh

# 2. Live Burst 10A when DigitalOcean reopens gpu-b300x1-288gb-spot in ric1
sh gpu/m10/pack-m10.sh /tmp/m10-b300-pack
./build/omega-do-gpu run \
  --slug gpu-b300x1-288gb-spot --region ric1 --image gpu-h100x1-base \
  --ssh-key 61515889 --ttl 900 --max-cents 5000 \
  --bundle /tmp/m10-b300-pack/omega-m10-b300.tar.gz \
  --remote-cmd 'cd omega-m10-b300 && bash run-m10a.sh; rc=$?; tar -czf /tmp/omega-results.tar.gz -C results-m10a . 2>/dev/null || true; exit $rc' \
  --out /tmp/m10a-b300-results.tar.gz
```
