# Evidence Receipt: Google 2027 StableHLO + PJRT Pure-OM-2 Wedge (M1-M4 + Live Colab Receipts)

- **Date:** 2026-12-18
- **Landed Interplane `main` Progression:**
  - `2235b67c8347b69e1e94367a99a5cdc5f8b1a17d`: initial wedge
  - `bd7f35e0a20a34cc230f70bdd32e815d70ab72d8`: live Colab TPU `v5e-1` receipt (`COLAB_TPU_V5E1_LIVE_RECEIPT.txt`)
  - `73848e090dfdab5c069934e4dfa2fd767cf452e9`: live Colab Blackwell `G4` receipt (`COLAB_BLACKWELL_G4_LIVE_RECEIPT.txt`) + brief
  - `480ce2904824d2dc863f19f90225eb9d1deb479f`: M1 notebook `cuda` fix, `MISMATCH index 0` assert, self-contained Cell 4, scoped brief
  - `919e410ad31f320bd977ecf0f16ace545f347735`: M2 real StableHLO-to-Tile-IR lowering (`sgLowerSlotToTileIR`, canned recipe dispatch removed)
  - `57a24db4e0739bf91566dc61cb15cfbad28ad3c7`: M3 dynamic `SYS_mmap` buffers/executables, exact `OutputElementTypes`/`OutputDimensions` via `--meta`, atomic `pid`+`seq` IPC with immediate `SYS_unlink`, `api=0.116`
  - `c0311b2d0bb50d97dfb5966973a0a37b395f7292`: M4 Evidentia `OMEV02` proof upgrade (`decls=66`, `axiom_mask=0`, Tile IR dispatch & SMEM/register budget model; constant `Switch.off` tautology removed)
- **Canonical Verification Scope:**
  - `HOST_VERIFIED` on Apple Silicon (`Darwin arm64`, `~/.local/bin/omc`), Spark `qemu-x86_64`, and native Google Colab Linux `x86_64` (`seed/out/omc-x86_64`, `COLAB_M1_M4_LINUX_X86_64_LIVE_RECEIPT.txt`, `2632` bytes, `sha256=94591fbdd94206e0f574943c21d8257d96e7f8fa8d39f645aeb2312905335e1f`, checked out `fe04fa2fd49fb4d26c6e0db0422651dedbff6888`).
  - `EXERCISED_ON_TPU_VIA_CLOSED_LIBTPU` on live Google Colab **TPU `v5e-1`** (`TFRT TPU v5 lite`, `cl/994787025`, `jax=0.11.2`, `libtpu api=0.116`, `struct_size=1144`): `6/7` bitwise exact, `1/1` 1-ULP `f32` negative control caught (`rc=1`, `MISMATCH index 0`), and `f64` silent TPU emulation corruption caught live (`0.1+0.2 -> 0.2999999999999998`, `1e300+1e300 -> inf`). Verbatim log: `COLAB_TPU_V5E1_LIVE_RECEIPT.txt` (`sha256=fc826895b79ca9f6c0772080d213307bab0bbf10608588a6253dbf353b8f7911`).
  - `EXERCISED_ON_BLACKWELL_GPU_VIA_XLA_PJRT` on live Google Colab **G4 GPU** (`NVIDIA RTX PRO 6000 Blackwell Server Edition`, `12.0`, `97887 MiB`, driver `580.82.07`, `ecc.errors.uncorrected.volatile.total=0`, `DMESG_READABLE=NO` so kernel XID delta is `NOT_OBSERVABLE`): TensorFlow `2.22.0` `@tf.function(jit_compile=True)` matched `7/7` cases bitwise exact (including IEEE-754 `f64`) and caught `1/1` 1-ULP `f32` negative control (`3.75 != 3.7500002`); `JAX_PLATFORMS=cuda` initialized `[CudaDevice(id=0)]` (`cuda 13000`). Verbatim log: `COLAB_BLACKWELL_G4_LIVE_RECEIPT.txt` (`5945` bytes, `sha256=2ec392cd47cef2054148bb9736ce863f5dc92be3cd0433b6984a38d777a36a81`).
  - `OMEV02_KERNEL_V2_PASS` via independent zero-axiom Evidentia kernel replay (`decls=66`, `axiom_mask=0`, `slab_merkle_root=3a1d58d392fc7fe6eaf9e32662b012bc2cf31ad8f544c58deaee50258ee14635`, `payload_sha256=3f4435a0afd939352401cd6f03724a065c99b1f9c3360fdf60bded3d4b46bf30`, broken `sm121` admit control rejected `rc=76`). Honest scope: abstract model of the gate admission lattice, Tile IR primitive dispatch, and SMEM/register budget rules; full operational-semantics correspondence of `.om` parser/evaluator to machine code is not yet proved.
- **Physical Direct-KFD/Driver Omega SASS GPU Execution:** `NOT_RUN` in this receipt (zero direct Omega GPU kernel launches opened; `h200-sxm`, `sm121`, `rtx5090`, and `intel-xe3-ptl` checks in `shlo_rsi_gate` and `tilec selftest` are offline static `OM3C01` / ISA emission checks).

---

## 1. M1-M4 Live Colab Linux `x86_64` Verification (`COLAB_M1_M4_LINUX_X86_64_LIVE_RECEIPT.txt`)

- **Gate & Lowering (M2):**
  - `GATE_GOOGLE_WEDGE rc=0 ms=395.3` (`SHLO_RSI_GATE_SELFTEST PASS positive=10 neg_kills=8 targets=4/4 egp3=PASS om3c01=96B omev02=PASS superopt=4368`).
  - `case-4-madi32.mlir`: `tile_op=258 nodes=2 peak=7/64 smem=0 semid=77f3839d6300cee9987bb3c36c02e385644cccfc252ab8e31d1d6f1449ad8e12` (`h200-sxm`), `peak=7/62` (`sm121`).
  - `test_smem64.mlir` (`tensor<64x64xf64> dot_general`, `131,072` B double-buffered SMEM): `h200-sxm` (`232,448` B) **admitted** (`rc=0`, `nodes=1 peak=28/64 smem=131072 semid=f5046ee0d8528105c641151d896440a8d956343da2dc7d9600043237375f1a7a`), while `sm121` (`101,376` B) **rejected fail-closed** (`rc=72`, `SHLO_RSI_GATE REJECT reason=72`).
- **Upgraded 16 KiB PJRT C API Plugin (M3, `api=0.116`, `struct_size=1144`):**
  - Bit-identical SHA-256 across Apple Silicon (`~/.local/bin/omc`) and live Colab Linux `x86_64` (`seed/out/omc-x86_64`): `7d43d26de4032c1559c796d77f7e13e0954aed322ae8af002c0b884d3e808aaf` (`16,384` bytes, `138` slots, `DT_NEEDED=none`, `readelf GetPjrtApi=GLOBAL_FUNC`, `OBJDUMP_BAD_COUNT=0`).
  - `OMEGA_PJRT_LIVE_PROBE PASS api=0.116 platform=omega madi32=BITEXACT rsi_neg_kills=2/2` (also verified on Spark `qemu-x86_64`).
  - `M3_NONSQUARE_PASS type=11 dims=[2, 3] out=[12.0, 5.0, 8.0, 28.0, 13.0, 24.0]` (`2x4 @ 4x3 -> 2x3` `f32`, exact `OutputElementTypes` and `OutputDimensions` via `shlo_rsi_gate --meta`).
  - `M3_LARGE_8192B_AND_MUNMAP_DELETE_PASS` (`2048xi32` = `8,192` bytes, `PJRT_Buffer_Delete` `munmap`, `IsDeleted==1`).
  - `M3_CONCURRENT_EXEC_PASS leftover_tmp_om=0` (`exe_mlp`, `exe_ns`, `exe_big` all distinct `SYS_mmap` handles; `exe_mlp` executed cleanly after compiling `exe_ns` and `exe_big`).
  - **Honest JAX Registration Status:** `JAX_VER=0.11.1`, `JAX_REGISTRATION_STATUS=AttributeError: module 'jaxlib.xla_client' has no attribute 'load_pjrt_plugin'`. Live registration through JAX `0.11.1`'s updated plugin API remains open. Note also that `libomega_pjrt.so` still invokes the companion `shlo_rsi_gate` binary via `fork`/`execve` using atomic `pid`+`seq` paths unlinked immediately after each call.

## 2. Historical Silicon Oracle Comparison (TPU `v5e-1` vs Blackwell `G4`)

| Metric | Live Colab TPU `v5e-1` | Live Colab Blackwell `G4` |
|---|---|---|
| Closed XLA Oracle (`7` 8-elem cases) | `6/7` bitwise (`jax 0.11.2`, `libtpu cl/994787025`) | `7/7` bitwise (`TF 2.22.0` `@tf.function(jit_compile=True)`) |
| `case-7-vaddf64` (`0.1+0.2`, `1e300+1e300`) | Drift caught (`rc=1`): `0.2999999999999998`, `inf` | Bitwise match: `0.30000000000000004`, `2e+300` |
| `1-ULP f32` Negative Control | Caught (`rc=1`, `MISMATCH index 0`) | Caught (`caught=True`, `3.75 != 3.7500002`) |
| Closed XLA Cold Compile (`1024x1024x2048` BF16 MLP) | `562.5 ms` (`jax.jit`, TPU) | `1,149.1 ms` (`TF 2.22.0`, host-synced `0.3357 ms` / `25.59 TFLOP/s`) |
| Default G4 `JAX_PLATFORMS` Note | N/A | `gpu` failed (`rocm` error); `cuda` initialized `[CudaDevice(id=0)]` (`cuda 13000`) |

*(Note: Prior to M3, `COLAB_TPU_V5E1_LIVE_RECEIPT.txt` and `COLAB_BLACKWELL_G4_LIVE_RECEIPT.txt` recorded the earlier `api=0.76` `libomega_pjrt.so` SHA-256 `21324f80...966cc` and `OMEV02` `decls=43` `root=595ae0b0...1c5`. Those immutable verbatim logs remain unchanged; `COLAB_M1_M4_LINUX_X86_64_LIVE_RECEIPT.txt` records the upgraded M1-M4 run.)*

## 3. Checksum Verification

```sh
shasum -a 256 -c docs/evidence/google-stablehlo-pjrt-wedge-20261218/SHA256SUMS.txt
```
