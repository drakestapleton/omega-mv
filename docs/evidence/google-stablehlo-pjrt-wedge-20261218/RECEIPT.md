# Evidence Receipt: Google 2027 StableHLO + PJRT Pure-OM-2 Wedge (Live Colab TPU v5e-1 + Blackwell G4)

- **Date:** 2026-12-18
- **Initial Landed Commits (Interplane `main`):** `2235b67c8347b69e1e94367a99a5cdc5f8b1a17d` (initial wedge), `bd7f35e0a20a34cc230f70bdd32e815d70ab72d8` (TPU `v5e-1` receipt; Colab TPU `v5e-1` checked out `ec4bc2343fbacefe3b919ffc86665a6ebb37d460`; Colab Blackwell `G4` checked out `bd7f35e0a20a34cc230f70bdd32e815d70ab72d8`).
- **Canonical Verification Scope:**
  - `HOST_VERIFIED` on Apple Silicon (`Darwin arm64`, `~/.local/bin/omc`) and native Google Colab Linux `x86_64` (`seed/out/omc-x86_64`, `359 ms` on TPU VM and `214.0 ms` on Blackwell `G4` VM for full cold build + gate + GNU `ld-linux-x86-64.so.2` PJRT probe + Python `ctypes.CDLL` MLP execution).
  - `EXERCISED_ON_TPU_VIA_CLOSED_LIBTPU` on live Google Colab **TPU v5e-1** (`TFRT TPU v5 lite`, `Built on Oct 7 2026 00:47:01 (1791359221) cl/994787025`, `jax=0.11.2`, `jaxlib=0.11.2`, `libtpu GetPjrtApi() struct_size=1144 api=0.116`): `6/7` bitwise exact (`i32`, `ui32`, `i64`, `madi32`, `biasi32`, `f32`), `1/1` 1-ULP `f32` negative control caught (`rc=1`), and `f64` silent TPU emulation corruption caught live (`0.1+0.2 -> 0.2999999999999998`, `1e300+1e300 -> inf`). Verbatim log: `docs/evidence/google-stablehlo-pjrt-wedge-20261218/COLAB_TPU_V5E1_LIVE_RECEIPT.txt` (`sha256=fc826895b79ca9f6c0772080d213307bab0bbf10608588a6253dbf353b8f7911`).
  - `EXERCISED_ON_BLACKWELL_GPU_VIA_XLA_PJRT` on live Google Colab **G4 GPU** (`NVIDIA RTX PRO 6000 Blackwell Server Edition`, compute capability `12.0`, `97887 MiB`, driver `580.82.07`, `ecc.errors.uncorrected.volatile.total=0`, `DMESG_READABLE=NO` so kernel XID delta is `NOT_OBSERVABLE` in this container and is never reported as `0`): TensorFlow `2.22.0` `@tf.function(jit_compile=True)` matched `7/7` cases bitwise exact (including IEEE-754 `f64`), caught `1/1` 1-ULP `f32` negative control (`3.75 != 3.7500002`), and `JAX_PLATFORMS=cuda` initialized `[CudaDevice(id=0)]` via `gpu PJRT C API cuda 13000`. Verbatim log: `docs/evidence/google-stablehlo-pjrt-wedge-20261218/COLAB_BLACKWELL_G4_LIVE_RECEIPT.txt` (`5945` bytes, `sha256=2ec392cd47cef2054148bb9736ce863f5dc92be3cd0433b6984a38d777a36a81`).
  - `OMEV02_KERNEL_V2_PASS` via independent zero-axiom Evidentia kernel replay (`decls=43`, `axiom_mask=0`, `root=595ae0b0374d7489a3649ef1cd8dccc493994accba006c674448cecd1114e1c5`, broken SDC control killed `rc=76`).
- **Physical Direct-KFD/Driver Omega SASS GPU Execution:** `NOT_RUN` in this receipt (zero direct Omega GPU kernel launches opened; `h200-sxm`, `sm121`, `rtx5090`, and `intel-xe3-ptl` checks in `shlo_rsi_gate` and `tilec selftest` are offline static `OM3C01` / ISA emission checks).

---

## 1. Side-by-Side Live Google Colab Comparison (TPU `v5e-1` vs Blackwell `G4`)

| Metric | Live Colab TPU `v5e-1` (`COLAB_TPU_V5E1_LIVE_RECEIPT.txt`) | Live Colab Blackwell `G4` (`COLAB_BLACKWELL_G4_LIVE_RECEIPT.txt`) |
|---|---|---|
| Hardware / Runtime | `TFRT TPU v5 lite` (`cl/994787025`, `libtpu` `api=0.116`, `struct_size=1144`) | `NVIDIA RTX PRO 6000 Blackwell Server Edition` (`12.0`, `97887 MiB`, driver `580.82.07`, CUDA `13000`) |
| Device Telemetry | Colab container (no XID interface) | `ecc.errors.uncorrected.volatile.total=0`, `DMESG_READABLE=NO` (`XID_DELTA`: `NOT_OBSERVABLE`) |
| Closed XLA Oracle (`7` cases) | `6/7` bitwise match via `jax 0.11.2` (`PJRT_ORACLE_PLATFORM=tpu`) | `7/7` bitwise match via `TF 2.22.0` `@tf.function(jit_compile=True)` |
| `case-7-vaddf64` (`0.1+0.2`, `1e300+1e300`) | **Silent drift caught (`rc=1`):** `0.2999999999999998`, `inf` | **Bitwise IEEE-754 match:** `0.30000000000000004`, `2e+300` |
| `1-ULP f32` negative control | Caught (`rc=1`, `3.75 != 3.7500002`) | Caught (`caught=True`, `3.75 != 3.7500002`) |
| Closed Stack Cold Compile (`1024x1024x2048` BF16 MLP) | `562.5 ms` (`jax.jit`, TPU) | `1149.1 ms` (`@tf.function(jit_compile=True)`, host-synced `EXEC_50_AVG_MS=0.3357`, `25.59 TFLOP/s` incl. `y[0,0].numpy()`) |
| Pure-OM-2 Full Gate (`gate-google-wedge.sh`) | `359 ms` cold build + selftest + `ld.so` PJRT probe | `214.0 ms` cold build + selftest + `ld.so` PJRT probe |
| Single Four-Lock RSI Gate Admit | `1006 us` (`1.006 ms`, `h200-sxm` inside probe; `1143 us` `sm121`) | `536 us` (`h200-sxm`), `550 us` (`sm121`), `543 us` inside probe |
| `libomega_pjrt.so` size / deps / SHA-256 | `16,384` bytes, `statically linked`, `21324f80...966cc` | `16,384` bytes, `statically linked`, `21324f80...966cc` |
| 5-Backend `tilec selftest` (host emission) | Not logged in TPU receipt | `109.6 ms`, `positive=57`, `controls=23/23`, `tamper_kill=8/8`, `spv=8/8`, `xe=8/8`, `sm121=4/4`, `sm90=7/7`, `a64_neon` |

### Default Colab G4 Environment Findings

- **CUDA 13 package sprawl:** Colab's default `G4` image ships 30+ NVIDIA/CUDA 13 packages (`cuda-bindings 13.0.3`, `cuda-toolkit 13.0.3.0`, `jax-cuda13-pjrt 0.11.1`, `jax-cuda13-plugin 0.11.1`, `tensorflow 2.22.0`, `tensorflow_cuda13 2.22.0`, `nvidia-cublas 13.1.1.3`, `nvidia-cudnn-cu13 9.24.0.43`, `nvidia-nccl-cu13 2.30.7`, `nvidia-nvshmem-cu13 3.4.5`, etc.) compared with one `16,384`-byte `libomega_pjrt.so` (`DT_NEEDED=none`).
- **JAX `gpu` vs `cuda` backend selector:** On `jax 0.11.1` inside the default `G4` image, `JAX_PLATFORMS=gpu` exited `rc=1` with `RuntimeError: Unable to initialize backend 'rocm': Backend 'rocm' is not in the list of known backends: ['cpu', 'tpu', 'cuda']`, while `JAX_PLATFORMS=cuda` exited `rc=0` with `[CudaDevice(id=0)] gpu PJRT C API cuda 13000`.
- **Note on earlier `G4` v1 diagnostic run:** An initial `G4` run (not archived) confirmed the same GPU (`580.82.07`, `97887 MiB`, `ecc=0`), `GOOGLE_WEDGE_GATE` (`217 ms`, `525 us` `sm121` admit), `TILEC_SELFTEST` (`109.4 ms`), and `CTYPES_PJRT_MLP_PASS`, while hitting the `JAX_PLATFORMS=gpu` error above. Receipt v2 re-ran with exact package listing, `JAX_PLATFORMS=cuda` check, and live `TF 2.22.0` XLA `7/7` + `1-ULP` + BF16 MLP execution.

## 2. Live Google Colab TPU `v5e-1` Detail (`COLAB_TPU_V5E1_LIVE_RECEIPT.txt`)

- `case-1-vaddi32` (`i32`, `d7c398cbae78`): `MATCH bitwise`
- `case-2-vaddu32` (`ui32`, `745f25fa09e9`): `MATCH bitwise`
- `case-3-vaddi64` (`i64`, `7dfd7e028434`): `MATCH bitwise`
- `case-4-madi32` (`i32`, `44cce882a97a`): `MATCH bitwise`
- `case-5-biasi32` (`i32`, `d1df8369e3ea`): `MATCH bitwise`
- `case-6-vaddf32` (`f32`, `b070166afba5`): `MATCH bitwise`
- `case-7-vaddf64` (`f64`, `ed454c24cab4`): `rc=1`, `MISMATCH index 0` (`0.2999999999999998` vs `0.30000000000000004`, plus `1e300 + 1e300 -> inf`).
- `TPU_NEG_1ULP`: `rc=1`, `caught=True` (`3.75` vs `3.7500002`).

## 3. Zero-Axiom Evidentia `OMEV02` Proof (`seed/stablehlo/proofs/shlo_rsi_gate.{evp,omev2}`)

- **Observed Result:** `OMEV02_KERNEL_V2_PASS profile=1 decls=43 slab_merkle_root=595ae0b0374d7489a3649ef1cd8dccc493994accba006c674448cecd1114e1c5 payload_sha256=a53eb517b353de36e2c7bd0e6054a536aa68e87483cf9457fe9eccc5c1bb2afa axiom_mask=0 declared_axioms=NONE`
- **Negative Control (`ShloRsiGate.brokenSdcAdmit` claiming `num_ok=off` admits):** `OMEV02_KERNEL_V2_REJECT rc=76`

## 4. Pure-OM-2 16 KiB OpenXLA PJRT C API Plugin (`seed/stablehlo/pjrt_shlib_x86.om` -> `libomega_pjrt.so`)

- **Bit-Identical SHA-256 across Apple Silicon (`~/.local/bin/omc`), Spark `qemu-x86_64`, live Colab TPU VM (`x86_64`), and live Colab Blackwell `G4` VM (`x86_64`):** `21324f80e765e05ab9e50a1960e09cdda62e365fadd04cfd6d4b1a4e3ea966cc` (`16,384` bytes, `138` PJRT slots, `struct_size=1144` matching `libtpu.so`, `api=0.76`, `ldd` = `statically linked`, zero `DT_NEEDED`, zero `readelf` warnings, zero `objdump` decode errors).
- **Live Native Colab `x86_64` Execution (both VMs):**
  - GNU `ld-linux-x86-64.so.2` dynamic-loader probe (`pjrt_probe_x86`): `OMEGA_PJRT_LIVE_PROBE PASS api=0.76 platform=omega madi32=BITEXACT rsi_neg_kills=2/2` (`reason=103` hallucinated op and `reason=120` shape mismatch rejected fail-closed with `PJRT_Error*`).
  - Python `ctypes.CDLL("libomega_pjrt.so")` `GetPjrtApi()` live 2x2x2 `stablehlo.dot_general` + `stablehlo.maximum` MLP: `CTYPES_PJRT_MLP_PASS output=[0.0, 4.0, 10.0, 10.0]` and hallucinated-op rejection `'OMEGA_PJRT_RSI_REJECT: unverified or corrupted StableHLO graph'`.

## 5. Checksum Verification

```sh
shasum -a 256 -c docs/evidence/google-stablehlo-pjrt-wedge-20261218/SHA256SUMS.txt
```
