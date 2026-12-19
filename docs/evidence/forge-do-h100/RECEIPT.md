# Omega Forge Live DigitalOcean 2x H100 `x86_64` Receipt

**What this unlocks for you:** The entire Omega Forge M1-M6 Pure Seeded `OM-2` compiler and test suite (`gate_all.sh`) plus `gpu/tile/gate.om` (`sm90=7/7`) now runs natively from a fresh `git clone` on real cloud `Linux/x86_64` NVIDIA H100 hosts (`gpu-h100x1-80gb`, `nyc2`) with zero QEMU, zero Python, and zero C/GCC.

## Scope and Honest Status

- **`HOST_VERIFIED` (`Linux/x86_64` host CPU on 2x `NVIDIA H100 80GB HBM3` droplets, driver `580.196.11`, `nyc2`, commit `6dabdf682`):** Both `forge-h100-0` and `forge-h100-1` cloned `omega-mv` and verified `sh train/forge/gate_all.sh` natively on `x86_64` (`M1=72`, `M2=247`, `M3=53`, `M4=90`, `M5=199`, `M6=71`, plus `gpu/tile/gate.om` host checks `sm90=7/7` and `ratchet_fnv64=0x514d53b95bfdb670`) with `XID_BEFORE=0`, `XID_AFTER=0` (`XID_DELTA=0`).
- **Host tool boundary:** `omega-inspector` and `evidentia_kernel_v2` were not pre-installed on the ephemeral Ubuntu cloud image (those ran and passed on MacBook and DGX Spark in [forge-m6/RECEIPT.md](../forge-m6/RECEIPT.md)).
- **`NOT_RUN` (`physical_h100_gpu_kernels=NOT_RUN`):** No SM90 kernel was executed on the physical H100 GPU (`MICROKERNEL_SASS_PASS=NOT_RUN`, `FULL_WORKLOAD_GPU_PASS=NOT_RUN`), and the ad-hoc cross-droplet `omnet` TCP probe wrapper hit an `omc` compile `error 3` before teardown (`cross_droplet_omnet_tcp_probe=NOT_RUN`).
- **Teardown verified:** Both droplets (`631592307`, `631592306`) were deleted immediately after the run (`doctl compute droplet list` = `0` active droplets).

## Node Summary

| Node | Hardware & Driver | Native `x86_64` `gate_all.sh` | `gpu/tile/gate.om` (Host) | `XID_DELTA` |
|---|---|---|---|---|
| `forge-h100-0` (`nyc2`) | `NVIDIA H100 80GB HBM3`, `580.196.11`, `81559 MiB` | `HOST_VERIFIED` (`M1..M6`) | `HOST_VERIFIED` (`sm90=7/7`) | `0` |
| `forge-h100-1` (`nyc2`) | `NVIDIA H100 80GB HBM3`, `580.196.11`, `81559 MiB` | `HOST_VERIFIED` (`M1..M6`) | `HOST_VERIFIED` (`sm90=7/7`) | `0` |

See [LIVE_DO_H100_RECEIPT.txt](LIVE_DO_H100_RECEIPT.txt) for the full redacted node logs.
