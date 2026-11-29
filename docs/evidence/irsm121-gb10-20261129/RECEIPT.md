# `seed/sm121/irsm121.om` Live Physical GB10 Silicon Receipt (`2026-11-29`)

- **Date:** `2026-11-29` (`2026-11-29T21:16Z`)
- **Compiler:** Pure seeded `omc` (`seed/out/omc`, SHA-256 `85b84c6de85083e4d9d2368015c1ddcab3d863aada922be0e63d774dddf23134`, zero C, zero `gcc`, zero Python); `irsm121.om` also compiles cleanly under `aienos.com/om/hive-page/omc` (`734f0a39…`, `67,756 B`, `err=0`).
- **Host / GPU:** `spark-b87b` (`Linux 7.0.0-1019-nvidia aarch64`, NVIDIA GB10 / `GB20B` `10de:2e12` at `000f:01:00.0`, `vfio-pci` IOMMU group `20`, `0` `nvidia*` kernel modules loaded)
- **Zero-Reboot VFIO Launcher:** `omega-gpu-vfio` `fef96aa29bd2b85e6c19d87487dab1a706b5f290` (`omega-vfio-compute 64 --reflex` `PID 125311` + `omega-vfio-launch` over `/tmp/omega_vfio_kern.shm`, zero CUDA, zero C, zero `nvidia.ko`)
- **Timing Window:** `spark-window` `20261129T211613Z-3233c8` (exclusive chip + quiet lock, `load1=5.18`, verdict: `quiet machine`)
- **GPU Scope & Fail-Closed Telemetry (2026-11-28 Audit Standard):**
  - `verdict: MICROKERNEL_SASS_PASS` (`workload_kind=axpy_grid`, `elements=1048576`, `ctas=48`, `threads_per_cta=64`, `total_threads=3072`, `code_bytes=7808`, `insns=488`, `payload_bytes=196608`, `out_bytes=49152`)
  - `XID_DELTA=0` (`XID0=0`, `XID1=0`, fail-closed `sudo -n dmesg`, `DMESG_BASE=1509`, `DMESG_AFTER=1520`)
  - `DMESG_FAULTS=0`

## Root-Cause Silicon Fix Verified

- First physical GB10 execution caught an `ISETP.GE` predicate-write latency bug (`stall=6` instead of `stall=13`, `0x000fda00` = `1038848`) in `s_geu` / `s_geuu` of `seed/sm121/irsm121.om`.
- Fixed `s_geu` / `s_geuu` to `1038848` (`stall=13`, Wolfram-verified) and hardened `seed/sm121/bwhz_cli.om` + `seed/sm121/gate-irsm121.sh` with a 4th static negative control (`bwhz_isetp_shave=1`).
- Re-compiled `axpy.om` -> `axpy.sass` (`7,808 B`, `488` `sm_121` instructions, SHA-256 `d5ef5851f64091cbcea58c80d8e10e22c61b97bedc6599ff97733ffbbee88954`, median `1.690 ms` of 7 on Spark CPU) and verified both host gate and live physical GB10 execution.

## Verified Results

| Check | Scope | Result |
|---|---|---|
| `sh seed/sm121/gate-irsm121.sh` | Host CPU differential + hazards + MONK + refusals | **PASS** (`modules=17`, `cases=129` (`29` traps), `demo=3`, `regr=8`, `refusals=17`, `bwhz=0 hazards`, `monk=PASS` `stall_ref=3232`, `4/4` negative controls caught) |
| `omega-vfio-launch bad-control` | Live VFIO mailbox bounds control (`code_bytes=100`) | `BAD_CONTROL PASS status=22` |
| `omega-vfio-launch axpy-single` (`3 0 1000`) | Physical GB10 (1 thread) | `SINGLE sum=2498500 trap=0 ns=4729112 fault=0x00000000` (exact match) |
| `omega-vfio-launch axpy-grid` (`1024` threads, `7` reps) | Physical GB10 (`1,048,576` elements, `16` CTAs) | `GRID sum=2748777496576 trap=0 min_ns=878581 med_ns=1006133 max_ns=1398359 fault=0x00000000` |
| `omega-vfio-launch axpy-grid` (`3072` threads, `7` reps) | Physical GB10 (`1,048,576` elements, `48` CTAs / all 48 SMs) | `GRID sum=2748777496576 trap=0 min_ns=470291 med_ns=506035 max_ns=633955 fault=0x00000000` |
| `omega-vfio-launch axpy-grid` (`axpy_sub.sass`, `3072` threads) | Physical GB10 `add -> sub` negative control | `GRID sum=549754241024 trap=0 med_ns=505874 fault=0x00000000` (mismatch caught) |

## Integrity Manifest

See `SHA256SUMS.txt` in this directory (verified from repository root via `shasum -a 256 -c docs/evidence/irsm121-gb10-20261129/SHA256SUMS.txt`).
