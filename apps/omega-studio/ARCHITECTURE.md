# `omega-verdant` Architecture (No-Compromise Sovereign Pure-Omega Stack)

`omega-verdant` is a standalone, 100% pure seeded-Omega (`OM-2`) engine and Studio designed to
interoperate with the open formats and exact mathematical contracts of the Verdant ecosystem
(`verdant-engine`, `vTensor`, `vRAM`, `verdant-aqm`, `VerdantUI`, `stitch`) while running natively
on pure-Omega silicon paths — zero C, zero GCC, zero Rust runtime dependencies, zero CUDA, and zero
`node_modules`.

## Five Unified Subsystems (All Built & Verified)

| Subsystem | Role | Implementation |
| --- | --- | --- |
| **1. 3D + Tensor + Raster Core** | `16x16` tile PBR rasterizer, LIF-SSM observer, `coded_gemm`, tropical `(min, +)` closures, zero-weight-RAM SLM JIT | [`om/core/`](om/core/) (`verdant_neural.om`, `verdant_raster.om`, `verdant_slm_jit.om`, `verdant_gb10_coded.om`) |
| **2. `vTensor` / `VTK` Quantized Engine** | IEEE-754 `f16 -> f32`, `Q8_0`, `Q4_0`, `Q4_K`, `Q6_K`, `RMSNorm`, 20-core Grace NG NEON SIMD, and Zero-CUDA GB10 SM121 `coded_gemm` + `Q8_0` GEMM | [`om/vtk/vtk_quant.om`](om/vtk/vtk_quant.om), [`om/ng_simd/`](om/ng_simd/), [`om/gb10/`](om/gb10/) |
| **3. `vRAM` Lossless Tensor-Page Codec** | Userspace `4 KiB` memory page compression (Uniform Fill, Repeated Power-of-2, Sparse Exceptions, Tiled Affine Ramp, Literal fallback) with mandatory byte-exact admission | [`om/vram/vram_codec.om`](om/vram/vram_codec.om) |
| **4. `AQM` Exact Algebraic Quantum Engine** | Zero-float $\mathbb{F}_2$ bit-plane `StabilizerTableau` (verified to 256-qubit GHZ) + exact $\mathbb{Z}[\zeta_8]/(\sqrt{2})^k$ `CyclotomicExact` Clifford+T with integer $\ell_2$ norm $= 2^k$ | [`om/aqm/aqm_engine.om`](om/aqm/aqm_engine.om) |
| **5. Verdant Cartridge Codecs & Studio Surfaces** | FIPS 180-4 SHA-256, BLAKE3, `.glb`, `UORC-SHA256-CHAIN-v1`, `STCH` 2-of-3 XOR shards, `VDNT`, Holo v6 Merkle, pure-OM HTTP/SSE server (`127.0.0.1:18770`), 1-click zero-`node_modules` WebGL2 Studio, native macOS `@ng a64 macho` AppKit HUD, and pure-OM WASM `v128` SIMD128 emitter | [`om/codecs/`](om/codecs/), [`om/server/`](om/server/), [`web/`](web/), [`om/macos/`](om/macos/), [`om/wasm/`](om/wasm/) |

## Six Omega-Only Capabilities (All Built & Verified)

1. **Zero-Data-RAM Partial Evaluation (`om/si2/world_pe_jit.om`):** Futamura projection compiling a static 3D scene + 4-qubit quantum circuit into `4,818 B` of standalone OM-2 source with `0` globals / `0 B` data RAM, compiled and executed bit-exact via `omc`.
2. **Embedded Self-Compiling & `W^X` Hot-Swap Admission (`om/si2/slm_crystallize.om`):** Enforces `0600 RW -> SHA-256 -> 0500 RX` admission, refuses `RWX` / `PT_LOAD R|W|X` / Merkle tamper, and rolls back automatically on out-of-distribution drift.
3. **SI 2.0 `OMEGA-MEMO` Reversible Time-Travel & Counterfactual World Forking (`om/si2/memo_replay.om`):** `@pure` dual SHA-256 + FNV-1a memoization with one-way tolerance dominance, hash-chained `OTKJ` frame journal, exact `t=7 -> t=3` rewind, and counterfactual branch forking (`8/8` memo cache reuse).
4. **Compile-Time Physics-Typed Computing & `< 80 W` `WattCBF` (`om/si2/physics_units.om`):** OM-2 `abstract` sealed physical dimensions (`Meter`, `Second`, `Newton`, `Watt`, `SafeW` with `requires lt mw 80000`) refusing dimensional mixing at compile time (`omc error 7`) and thermal overruns at runtime (`trap 9`), governed by `WattCBF > @err > @deadline`.
5. **Single-Frame Full-APU Silicon Fusion (`om/ng_simd/` + `om/gb10/`):** 20 Grace ARMv9 cores (`10× X925 + 10× A725` via Omega NG 128-bit NEON SIMD) alongside 48 Blackwell SM121 SMs running Zero-CUDA SASS (`133.29×` coded LUT GEMM + `176.80×` quantized `Q8_0` GEMM, `XID_DELTA=0`).
6. **Zero-Backprop Live SLM Crystallization (`om/si2/slm_crystallize.om`):** Analytical closed-form Ridge crystallization (`spcryst`) into Merkle-hashed `OLLMSP01` strands (`2/12 -> 12/12` held-out intent accuracy with zero PyTorch and zero backprop).

## Verification & Receipt Ledger

All build, cross-platform parity, security refusal, and silicon receipts are archived in [`docs/evidence/`](docs/evidence/):

- [`docs/evidence/M1-MACOS-SPARK-RECEIPT.txt`](docs/evidence/M1-MACOS-SPARK-RECEIPT.txt)
- [`docs/evidence/GB10-RECEIPT.txt`](docs/evidence/GB10-RECEIPT.txt)
- [`docs/evidence/NG-SIMD-RECEIPT.txt`](docs/evidence/NG-SIMD-RECEIPT.txt)
- [`docs/evidence/VERIFIER-AUDIT.md`](docs/evidence/VERIFIER-AUDIT.md)
- [`docs/evidence/SHA256SUMS.txt`](docs/evidence/SHA256SUMS.txt)
