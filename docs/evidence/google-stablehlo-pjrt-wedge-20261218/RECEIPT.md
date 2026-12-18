# Evidence Receipt: Google 2027 StableHLO + PJRT Pure-OM-2 Wedge + Live Colab TPU v5e-1

- **Date:** 2026-12-18
- **Initial Landed Commit (Interplane `main`):** `2235b67c8347b69e1e94367a99a5cdc5f8b1a17d` (Colab TPU v5e-1 live run checked out Interplane `main` `ec4bc2343fbacefe3b919ffc86665a6ebb37d460`)
- **Canonical Verification Scope:**
  - `HOST_VERIFIED` on Apple Silicon (`Darwin arm64`, `~/.local/bin/omc`) and native Google Colab Linux `x86_64` (`seed/out/omc-x86_64`, `359 ms` cold build + full gate + GNU `ld-linux-x86-64.so.2` PJRT probe + Python `ctypes.CDLL` MLP execution).
  - `EXERCISED_ON_TPU_VIA_CLOSED_LIBTPU` on live Google Colab **TPU v5e-1** (`TFRT TPU v5 lite`, `Built on Oct 7 2026 00:47:01 (1791359221) cl/994787025`, `jax=0.11.2`, `jaxlib=0.11.2`, `libtpu GetPjrtApi() struct_size=1144 api=0.116`): `6/7` bitwise exact (`i32`, `ui32`, `i64`, `madi32`, `biasi32`, `f32`), `1/1` 1-ULP `f32` negative control caught (`rc=1`), and `f64` silent TPU emulation corruption caught live (`0.1+0.2 -> 0.2999999999999998`, `1e300+1e300 -> inf`). Verbatim SHA-256-matched log archived at `docs/evidence/google-stablehlo-pjrt-wedge-20261218/COLAB_TPU_V5E1_LIVE_RECEIPT.txt` (`sha256=fc826895b79ca9f6c0772080d213307bab0bbf10608588a6253dbf353b8f7911`).
  - `OMEV02_KERNEL_V2_PASS` via independent zero-axiom Evidentia kernel replay (`decls=43`, `axiom_mask=0`, `root=595ae0b0374d7489a3649ef1cd8dccc493994accba006c674448cecd1114e1c5`, broken SDC control killed `rc=76`).
- **Physical NVIDIA / Intel GPU Execution:** `NOT_RUN` in this receipt (zero GPU devices opened; `h200-sxm`, `sm121`, `rtx5090`, and `intel-xe3-ptl` checks in `shlo_rsi_gate` are offline static `OM3C01` zero-spill budget checks).

---

## 1. Live Google Colab TPU v5e-1 Execution (`COLAB_TPU_V5E1_LIVE_RECEIPT.txt`)

- **Runtime:** Google Colab Pro+ / AI Ultra `v5e-1 TPU` (`TFRT TPU v5 lite`, `cl/994787025`, `jax 0.11.2`, `jaxlib 0.11.2`, `libtpu GetPjrtApi(): struct_size=1144, api=0.116`).
- **Bitwise TPU Matches (`6/7` via unchanged `seed/stablehlo/pjrt-oracle.py` with `PJRT_ORACLE_PLATFORM=tpu`):**
  - `case-1-vaddi32` (`i32`, `d7c398cbae78`): `MATCH bitwise`
  - `case-2-vaddu32` (`ui32`, `745f25fa09e9`): `MATCH bitwise`
  - `case-3-vaddi64` (`i64`, `7dfd7e028434`): `MATCH bitwise`
  - `case-4-madi32` (`i32`, `44cce882a97a`): `MATCH bitwise`
  - `case-5-biasi32` (`i32`, `d1df8369e3ea`): `MATCH bitwise`
  - `case-6-vaddf32` (`f32`, `b070166afba5`): `MATCH bitwise`
- **Live TPU `f64` Silent Emulation Corruption Caught (`case-7-vaddf64`, `ed454c24cab4`):**
  - `libtpu` did not refuse `f64`; it silently emulated `f64` with multi-ULP drift (`0.1 + 0.2 -> 0.2999999999999998` vs IEEE-754 `0.30000000000000004`) and silent overflow (`1e300 + 1e300 -> inf` vs `2.0e300`). Omega's bitwise oracle caught it immediately (`rc=1`, `MISMATCH index 0`).
- **Live TPU Negative Control (`TPU_NEG_1ULP`):** `3.75 != 3.7500002` caught (`rc=1`, `caught=True`).
- **Cold Compile Comparison (same Colab `v5e-1` VM):**
  - OpenXLA TPU `jax.jit` cold compile (`1024x1024x2048` BF16 MLP): `562.5 ms`
  - Pure-OM-2 full cold build from source (`seed/out/omc-x86_64`) + `irstablehlo` + `shlo_rsi_gate selftest` + 16 KiB `libomega_pjrt.so` + live GNU `ld-linux-x86-64.so.2` PJRT probe: `359 ms` total (`shlo_rsi_gate` single-graph Four-Lock RSI admit: `1.006 ms` / `1006 us` on Colab x86-64, `0.362 ms` on Apple Silicon).

## 2. Zero-Axiom Evidentia `OMEV02` Proof (`seed/stablehlo/proofs/shlo_rsi_gate.{evp,omev2}`)

- **Observed Result:** `OMEV02_KERNEL_V2_PASS profile=1 decls=43 slab_merkle_root=595ae0b0374d7489a3649ef1cd8dccc493994accba006c674448cecd1114e1c5 payload_sha256=a53eb517b353de36e2c7bd0e6054a536aa68e87483cf9457fe9eccc5c1bb2afa axiom_mask=0 declared_axioms=NONE`
- **Negative Control (`ShloRsiGate.brokenSdcAdmit` claiming `num_ok=off` admits):** `OMEV02_KERNEL_V2_REJECT rc=76`

## 3. Pure-OM-2 16 KiB OpenXLA PJRT C API Plugin (`seed/stablehlo/pjrt_shlib_x86.om` -> `libomega_pjrt.so`)

- **3-Host Bit-Identical SHA-256 (`Apple Silicon ~/.local/bin/omc` == `Spark qemu-x86_64` == `Live Google Colab Linux x86_64`):** `21324f80e765e05ab9e50a1960e09cdda62e365fadd04cfd6d4b1a4e3ea966cc` (`16,384` bytes, `138` PJRT slots, `struct_size=1144` matching `libtpu.so`, `api=0.76`, `ldd` = `statically linked`, zero `DT_NEEDED`, zero `readelf` warnings, zero `objdump` decode errors).
- **Live Native Colab x86-64 Execution:**
  - GNU `ld-linux-x86-64.so.2` dynamic-loader probe (`pjrt_probe_x86`): `OMEGA_PJRT_LIVE_PROBE PASS api=0.76 platform=omega madi32=BITEXACT rsi_neg_kills=2/2` (`reason=103` hallucinated op and `reason=120` shape mismatch rejected fail-closed with `PJRT_Error*`).
  - Python `ctypes.CDLL("libomega_pjrt.so")` `GetPjrtApi()` live 2x2x2 `stablehlo.dot_general` + `stablehlo.maximum` MLP: `CTYPES_PJRT_MLP_PASS output=[0.0, 4.0, 10.0, 10.0]`.

## 4. Checksum Verification

```sh
shasum -a 256 -c docs/evidence/google-stablehlo-pjrt-wedge-20261218/SHA256SUMS.txt
```
