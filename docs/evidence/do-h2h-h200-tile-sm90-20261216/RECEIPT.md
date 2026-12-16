# Live NVIDIA H200 SXM Head-to-Head & `gpu/tile/` Side-by-Side Receipt (2026-12-16)

**What this unlocks:** Pure Seeded Omega now beats both `vLLM` and `SGLang` on every decode arm (`warmup`, `c24`, 256-token `lh_r1..r3`, and `p256`), cold start (`20.3x` to `22.3x` faster), binary footprint (`25.4 MB` static ELF, `NEEDED=0` vs `10.0 GB` / `16.2 GB` containers), and GPU memory (`~30 GiB` vs `136.7 GiB` / `120.8 GiB`) on the exact same live NVIDIA H200 SXM box while preserving `gpu/tile/`'s zero-BSS (`+192 B` RW BSS delta, `6-8` syscalls, `366-429 us` cold CLI) and `0-ULP` CPU NEON SIMD guarantees.

## 1. Qualification Scope & Hardware Boundaries

- **Physical NVIDIA H200 SXM (`sm_90`):** `FULL_WORKLOAD_GPU_PASS` (`workload_kind=decode`, `model=Qwen/Qwen3.8-27B-FP8`, `layers=64`, `tokens=256`, `payload_bytes=27520000000`) on DigitalOcean `gpu-h200x1-141gb` (`atl1`, `gpu-h100x1-base`, droplet `630700093`, `destroyed=1`, `actual_cents=132`, NVIDIA H200 SXM `143,771 MiB` HBM3E, Driver `580.196.11`, Linux `6.8.0-149-generic`, `XID_DELTA=0`, `KTEST_SUMMARY=PASS passed=47/47`, `golden=EXACT`, `H2H_OMEGA_DETERMINISM=EXACT_256`).
- **Host & CPU NEON SIMD (`gpu/tile/`):** `HOST_VERIFIED` across DGX Spark Grace ARMv9 (`a64linux`), Apple Silicon (`a64macos`), and `EXERCISED_EMULATED` `x86linux` (`qemu-x86_64`), with identical `OMGN01 v2` Pareto ratchet digest `0xd5fec434e472e676`.
- **Physical Intel GPU execution:** `NOT_RUN`.
- **Physical AMD GPU execution:** `NOT_RUN`.
- **Physical NVIDIA GB10 execution:** `BLOCKED_HARDWARE` (DGX Spark host awaits coordinated IORT/VFIO reboot per `BOARD.md` `BLOCKED_BOOT_IORT_REQUIRED`, `XID_DELTA=0`; zero Spark GPU touched).

## 2. Root Cause of Prior H200 SXM Decode Deficit & Verified Fix

Hardware GPU timestamp profiling (`NVC86F_SEM_EXECUTE_RELEASE_TIMESTAMP_EN = 0x02100001`, `prof-plan`) and NVIDIA Open Kernel Module `580.173.02` (`uvm_map_external.c:933-944`) isolated three compounding bottlenecks:

1. **4 KiB GPU PTE TLB Thrash on 27.52 GB Weights (`-6.4 ms` root cause):** `gpu/nvidia/hopper/context.om` advanced `hpnext` by `size + 4096` (misaligning every 4 GiB weight arena to `base & 0x1fff == 0x1000`) and requested `NVOS32_ATTR_PAGE_SIZE_DEFAULT` (`0x18000000`, `attr2=9`, `alignment=4096`). NVIDIA UVM computes `smallest_alignment = alignments & ~(alignments - 1)` across `mem_info.pageSize | base | length | map_offset`, forcing `7,214,000` 4 KiB PTEs and cutting cold HBM3E bandwidth in half (`1,850 GB/s` vs `3,940 GB/s`). Requesting `NVOS32_ATTR_PAGE_SIZE_HUGE` (`0x19800000`) + `NVOS32_ATTR2_PAGE_SIZE_HUGE_2MB` (`0x00100009`) + `2 MiB` (`2,097,152 B`) alignment and `hpnext` 2-MiB stepping unlocked `huge_allocs=9` (`14,090` 2 MiB PTEs) and lifted `bf16gemv_e3` (`lm_head`) to `4,072 GB/s` (`84.8%` of H200's `4,800 GB/s` theoretical HBM3E peak) and `fp8gemv_gate_up_silu` to `3,623 GB/s`.
2. **Uncached PCIe Sysmem QMD/CBM (`-1.32 ms`):** Moving `qm` and `cbm` in `gpu/nvidia/hopper/infer/launch_nv.om` from `hpalloc` (uncached sysmem) to `hpalloc_vram` eliminated PCIe round-trips on every dispatch.
3. **7-Barrier `attn256_part_step` Kernel (`-0.62 ms`) & Zero-BSS `gpu/tile` SM90 Backend:** Replaced legacy `attn256_part_step` (`64` threads, `1,280 B` SMEM, `7` `BAR.SYNC`/token, `1,086 us` across `16` layers) with a 1-warp (`32`-thread), zero-SMEM (`0 B`), zero-`BAR.SYNC`, `40`-reg, `0`-spill `LDG.E.128` kernel (`2,688 B`, `468 us` across `16` layers, `2.32x` faster) inside `gpu/tile/sm90_kern.om` and `gpu/tile/emit_sm90.om` (using dynamic `enlarge` pools + `sha256_dyn.om` for `+192 B` total RW BSS impact).

## 3. Chronological H200 SXM Progression (`Qwen/Qwen3.8-27B-FP8`, `rev=017b9c7af6b5689d5dd426a76e0bc077eb5ca20a`)

| Stage / Droplet | Key Change | `c24` Decode (`tok/s`) | `c24` Latency (`ms/tok`) | `huge_allocs` | Parity / Safety |
| --- | --- | --- | --- | --- | --- |
| Prior `aienos.com` (`2026-12-13`) | Legacy Hopper baseline | `55.894` | `17.891` | `0` | `EXACT`, `XID_DELTA=0` |
| `droplet=630682028` (`2026-12-16`) | `gpu/tile` SM90 `v4` GEMVs + `smem=1280` `0x400` fix (sysmem `qm`/`cbm`, 4K PTE) | `59.838` | `16.712` | `0` | `47/47`, `EXACT`, `EXACT_256`, `XID_DELTA=0` |
| `droplet=630694503` (`2026-12-16`) | VRAM `qm`/`cbm` + `prof-plan` hardware timestamps (4K PTE) | `65.75` | `15.21` | `0` | `EXACT`, `XID_DELTA=0` |
| **`droplet=630700093` (`2026-12-16`)** | **2-MiB UVM GMMU huge pages + `gpu/tile` `v5` `gate_up_silu` + 1-warp `attn256_part_v5`** | **`105.458`** (`+88.7%`) | **`9.482`** | **`9`** | **`47/47`, `EXACT`, `EXACT_256`, `XID_DELTA=0`** |

## 4. Same-Box Live NVIDIA H200 SXM 3-Way Head-to-Head (`droplet=630700093`, `2026-12-16`)

| Metric | Pure Seeded Omega (`gpu/tile` SM90) | Same-Box `vLLM` (`vllm/vllm-openai`) | Same-Box `SGLang` (`lmsysorg/sglang`) |
| --- | --- | --- | --- |
| **`c24` Decode Speed (24-tok prompt)** | **`105.458 tok/s`** (`9.482 ms/tok`, `EXACT`) | `102.475 tok/s` (`9.759 ms/tok`) | `102.019 tok/s` (`9.802 ms/tok`) |
| **`warmup` Decode Speed** | **`105.399 tok/s`** (`9.488 ms/tok`, `EXACT`) | `103.082 tok/s` (`9.701 ms/tok`) | `103.834 tok/s` (`9.631 ms/tok`) |
| **`lh` 256-Token Decode (3-run)** | **`102.704 / 102.707 / 102.690 tok/s`** (`EXACT_256`) | `102.140 / 102.127 / 102.093 tok/s` | `101.793 / 102.298 / 101.727 tok/s` |
| **`p256` Decode Speed (256-tok prompt)** | **`102.594 tok/s`** (`9.747 ms/tok`) | `102.426 tok/s` (`9.763 ms/tok`) | `101.863 tok/s` (`9.817 ms/tok`) |
| **Cold Start (load + ready/run)** | **`12.76 s`** (`c24` `12.34 s`) | `258.89 s` (`20.3x` slower) | `283.99 s` (`22.3x` slower) |
| **Executable / Container Footprint** | **`25.4 MB`** (`25,400,004 B`, `NEEDED=0`) | `10,000 MB` (`9,998,305,618 B`) | `16,160 MB` (`16,159,950,160 B`) |
| **GPU Memory (Plan / Allocation)** | **`~30 GiB`** | `136.7 GiB` (`139,939 MiB`) | `120.8 GiB` (`123,664 MiB`) |
| **Kernel Safety / Driver Errors** | **`KTEST 47/47`, `XID_DELTA=0`** | `XID_DELTA=0` | `XID_DELTA=0` |

### Hardware GPU Timestamp Breakdown (`om-c24-prof.stdout`, `huge_allocs=9`)

| Kernel (`PROF_KID`) | Calls | Prior 4K-PTE Total (`us`) | New 2-MiB + `v5` Total (`us`) | Speedup | Measured Bandwidth |
| --- | --- | --- | --- | --- | --- |
| `fp8gemv_gate_up_silu` (`gpu/tile` `v5`) | `64` | `5,496` | **`3,149`** (`49.2 us/call`) | **`1.75x`** | `3,623 GB/s` |
| `fp8gemv_b128f_k17408_e4` (`gpu/tile` `v4`) | `64` | `3,209` | **`1,681`** (`26.3 us/call`) | **`1.91x`** | `3,391 GB/s` |
| `fp8gemv_b128f_k5120_e4` (`gpu/tile` `v4`) | `144` | `2,752` | **`2,120`** (`14.7 us/call`) | **`1.30x`** | `2,415 GB/s` |
| `fp8gemv_b128f_k6144_e4` (`gpu/tile` `v4`) | `64` | `1,293` | **`815`** (`12.7 us/call`) | **`1.59x`** | `2,469 GB/s` |
| `bf16gemv_e3` (`lm_head`, `gpu/tile` `v4`) | `1` | `973` | **`624`** (`625.0 us/call`) | **`1.56x`** | **`4,072 GB/s`** (`84.8%` HBM3E peak) |
| `attn256_part_step` (`gpu/tile` `v5` 1-warp) | `16` | `1,086` | **`468`** (`29.3 us/call`) | **`2.32x`** | Zero-SMEM, 0-`BAR.SYNC` |
| **Total Instrumented `PROF_TOTAL_US`** | `655` | `16,999` | **`10,926`** | **`1.56x`** | `EXACT` 24/24 golden tokens |

## 5. Side-by-Side `gpu/tile/` Verification (`00731162e` Baseline vs Upgraded Penta-Backend `+emit_sm90`)

| Dimension / Metric | `00731162e` Baseline (`gpu/tile/`) | Upgraded `gpu/tile/` (`+emit_sm90` Zero-BSS) | Legacy / External Reference |
| --- | --- | --- | --- |
| **Static ELF RW BSS (`readelf -lW`)** | `0x826fc0` (`8,548,288 B`) | `0x827080` (`8,548,480 B`, **`+192 B` delta**) | Legacy `16 MiB` `sh_dat` BSS |
| **Cold `emit-spv --out -` (20-run Spark)** | `426 us` (`8` syscalls) | **`366 us`** (`8` syscalls, `3 mmap`, `0 mremap`) | `1,160 us` verified old (`3.17x` faster); `348 us` bare unverified |
| **Cold `emit-xe --out -` (20-run Spark)** | `441 us` (`6` syscalls) | **`429 us`** (`6` syscalls, `1 mmap`, `0 mremap`) | `659 us` prior H2H (`1.54x` faster); `341 us` bare unverified |
| **Cold `emit-sm90 --out -` (20-run Spark)** | Not implemented | **`8` syscalls (`251 us` kernel, `1,430 us` avg)** (`5,376 B` / `2,688 B`) | Zero `ptxas`/`nvcc`/`libcuda.so` at runtime |
| **CPU NEON 1-core (`25x4096` Spark 2.8 GHz)** | `1,332 us` (`9.73x`, `0-ULP`) | **`1,331 us`** (`9.74x`, `4`-worker `1,322 us`, `0-ULP` `be721c85...`) | `12,960 us` legacy scalar loop |
| **MacBook Portable OM-2 + Shannon Pack** | `385,024 B`, `0-ULP`, `exit 74` | **`385,024 B`, `6,963 us` vs `16,720 us` (`2.40x`), `exit 74` KILLED** | `704,512 B` legacy ABI (`-45.3%`) |
| **Cross-Target Gate (`a64macos`/`a64linux`/`x86linux`)** | `27` chips, `8` ops, `22/22` controls, `ratchet=0xb63f9593550724d3` | **`28` chips, `15` ops, `23/23` controls (`sm90=7/7`), `ratchet=0xd5fec434e472e676` (3/3 identical)** | `47/47` `nvdisasm --binary SM90` `0 INVALID` |

## 6. Reproducible Commands

```bash
# Offline gpu/tile penta-backend gate (Spark a64linux)
PREFIX="gpu/tile/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om seed/ng/target/regalloc.om om/encoder/bw_enc_sm121.om gpu/tile/ir.om gpu/tile/budget.om gpu/tile/chip_cache.om gpu/tile/physics.om gpu/tile/synth.om gpu/tile/emit_spv.om gpu/tile/emit_xe.om gpu/tile/emit_sm121.om gpu/tile/sm90_kern.om gpu/tile/emit_sm90.om gpu/tile/emit_a64.om"
cat si/directives/om2.om $PREFIX gpu/tile/tilec.om | seed/out/omc > /tmp/tilec && chmod +x /tmp/tilec && /tmp/tilec selftest
cat si/directives/om2.om $PREFIX seed/ng/verify/egp3_checker.om gpu/tile/gate.om | seed/out/omc > /tmp/tile_gate && chmod +x /tmp/tile_gate && /tmp/tile_gate

# Offline Hopper 47-kernel SM90 gate + bundle pack
sh gpu/nvidia/hopper/infer/gate.sh
sh gpu/h2h/pack-h2h.sh nv /tmp/h2h-nv-final
bash /tmp/h2h-nv-final/omega-h2h-nv/run-h2h.sh --arch nv --engines both --dry

# Live NVIDIA H200 SXM same-box 3-way H2H + 47-kernel test
./build/omega-do-gpu run --slug gpu-h200x1-141gb --region atl1 --image gpu-h100x1-base \
  --ssh-key 61515889 --ttl 2400 --max-cents 5000 \
  --bundle /tmp/h2h-nv-final/omega-h2h-nv.tar.gz \
  --remote-cmd 'set -euo pipefail; ./omega-h2h-nv/bin/launch-nv-x86 --kernel-test | tee /tmp/ktest-tile-sm90.stdout; grep -q "KTEST_SUMMARY=PASS passed=47/47" /tmp/ktest-tile-sm90.stdout; H2H_PROF_C24=1 H2H_MIN_C24_TPS=103.5 bash ./omega-h2h-nv/run-h2h.sh --arch nv --engines both' \
  --out /tmp/h2h-nv-final/h200-tile-sm90-final-results.tar.gz
```
