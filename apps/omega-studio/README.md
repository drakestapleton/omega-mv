# omega-verdant

**A standalone, 100% pure seeded-Omega (`OM-2`) engine and Studio unifying 3D tile PBR rendering, `vTensor`/`llama.cpp` quantized math, lossless 4 KiB tensor-page compression (`vRAM`), exact algebraic quantum simulation (`AQM`), Verdant cartridge codecs, native macOS AppKit & WASM `v128` SIMD targets, DGX Spark GB10 SM121 GPU + 20-core Grace NEON SIMD kernels, and Sovereign Intelligence 2.0 — with zero C, zero GCC, zero Rust runtime dependencies, zero CUDA, and zero `node_modules`.**

Nothing for sale. No login, no email wall, no waitlist, no telemetry, no cookies.

[Review a frozen Flow schedule](docs/CHAMBER.md) in Omega Studio or [review a local report](docs/REPORT.md) on the Mac.

[Open Forge in Omega Studio](FORGE.md) to prepare a patch on your workstation
or choose a droid and test its contribution to another strand.

---

## Plain-English Summary

Think of open ecosystems like Verdant (`verdant-engine`, `vTensor`, `vRAM`, `verdant-aqm`, `stitch`) as defining **open cartridge formats and exact math rules** (`.glb`, `.uorc`, `STCH` shards, GGML quantized blocks, 4 KiB lossless pages, and exact quantum rings). Instead of running those workloads through multi-language toolchains (`gcc`, Rust/LLVM, CUDA, React/Vite), `omega-verdant` compiles every engine subsystem and server directly from plain-text `.om` files into tiny static native binaries on Apple Silicon macOS (`a64macos` Mach-O) and DGX Spark Linux (`aarch64` static ELF + Zero-CUDA Blackwell SM121 SASS), paired with a zero-`node_modules` 1-click Web Studio and native macOS HUD.

See [ARCHITECTURE.md](ARCHITECTURE.md) for the complete subsystem and Omega-only design map.

---

## Verify It Yourself Today (M1–M4 Complete)

Requires a locked seeded `omc` compiler matching [`om/omc.lock`](om/omc.lock):

```sh
# 1. Run the full M1-M4 build, purity, parity, Wasm v128, and live server gate
sh scripts/gate-all.sh

# 2. Launch the pure-Omega local Studio server (127.0.0.1:18770)
./om/bin/omega-verdant-serve
# Open http://127.0.0.1:18770/ in your browser

# 3. Verify all immutable receipts & source checksums
shasum -a 256 -c docs/evidence/SHA256SUMS.txt
```

*(Note: `om/bin/omega-verdant-serve` on macOS ARM64 uses Omega NG `@ng a64 macho` built cleanly via [`om/server/build-server.sh`](om/server/build-server.sh); [`om/macos/build-macos-hud.sh`](om/macos/build-macos-hud.sh) builds the native macOS AppKit HUD `Mach-O arm64` binary; and `om/ng_simd/` + `om/gb10/` target DGX Spark Linux AArch64 / GB10 SM121.)*

---

## Verified Performance & Hardware Receipts

| Subsystem | Hardware / Target | Verified Result | Receipt |
| --- | --- | --- | --- |
| **GB10 SM121 Zero-CUDA GEMM (`512×512×512` Coded LUT)** | DGX Spark GB10 (48 SMs, `driver 580.173.02`) | `FULL_WORKLOAD_GPU_PASS`, `workload_kind=gemm`, `gemm_shape=512x512x512+1024x1024x128`, `payload_bytes=7635968`, `1.316 ms` vs `175.414 ms` CPU (**`133.29×`**), `0 / 262,144` mismatches, `XID_DELTA=0` | [`GB10-RECEIPT.txt`](docs/evidence/GB10-RECEIPT.txt) |
| **GB10 SM121 Zero-CUDA `Q8_0` Block-32 GEMM (`1024×1024×128`)** | DGX Spark GB10 (48 SMs) | `FULL_WORKLOAD_GPU_PASS`, `1.111 ms` vs `196.434 ms` CPU (**`176.80×`**), `0 / 1,048,576` mismatches, `XID_DELTA=0` | [`GB10-RECEIPT.txt`](docs/evidence/GB10-RECEIPT.txt) |
| **Omega NG 128-bit NEON SIMD + 20-Core Grace (`VTK_DOT_NEON_F32X4`)** | Spark Grace (`10× X925 + 10× A725`) | `6.07 ms` vs `165.52 ms` scalar (**`27.28×`**, `0-ULP`), static ELF | [`NG-SIMD-RECEIPT.txt`](docs/evidence/NG-SIMD-RECEIPT.txt) |
| **Omega NG NEON 20-Core Tile PBR (`TILE_PBR_NEON_F32X4`)** | Spark Grace (`10× X925 + 10× A725`) | `25.75 ms` vs `188.41 ms` scalar (**`7.31×`**, `0-ULP`), static ELF | [`NG-SIMD-RECEIPT.txt`](docs/evidence/NG-SIMD-RECEIPT.txt) |
| **Cross-Platform Parity (M1–M4 Portable Suite)** | MacBook ARM64 Mach-O ↔ Spark Linux AArch64 ELF | **Bit-exact stdout SHA-256 parity** across all portable `.om` suites + `readelf -d` zero dynamic section | [`VERIFIER-AUDIT.md`](docs/evidence/VERIFIER-AUDIT.md) |
| **WASM `v128` SIMD128 Emitter (`om/wasm/irwasm_v128.om`)** | `node v22.18.0` `WebAssembly.instantiate` | Emits deterministic 416-byte `.wasm` with `0xfd` SIMD128 ops (`i32x4`, `f32x4`, `i32x4.dot_i16x8_s`) + `CompileError` refusal | [`VERIFIER-AUDIT.md`](docs/evidence/VERIFIER-AUDIT.md) |
| **Pure-OM Studio Server & Zero-Framework Web UI (`web/`)** | `127.0.0.1:18770` + Chromium CDP | `0` console errors, `0` external requests, `0` horizontal overflow (`1440×900` / `390×844`), live WebGL2 ↔ `16×16` Pure-OM Tile PBR + traversal `403`/`404` refusals | [`VERIFIER-AUDIT.md`](docs/evidence/VERIFIER-AUDIT.md) |

---

## Status Ledger (What Is Built & What Is External)

| Milestone | Component | Status |
| --- | --- | --- |
| **M1** | `omc.lock` + PR #71 core (`verdant_neural`, `verdant_raster`, `verdant_slm_jit`, `verdant_gb10_coded`) + `omega-vram` + `omega-aqm` + `omega-vtk` | **PASS** (MacBook ARM64 + Spark Linux AArch64) |
| **M2** | `verdant_codecs.om` (SHA-256, BLAKE3, `.glb`, `.uorc`, `STCH`, `VDNT`, Holo v6) + `omega_verdant_serve.om` (`127.0.0.1:18770` HTTP/SSE/RPC + `omega-router` bridge) | **PASS** (MacBook ARM64 + Spark Linux AArch64) |
| **M3** | 1-click zero-`node_modules` Omega Studio Web UI (`web/`), native macOS AppKit HUD (`om/macos/studio_hud.om`), pure-OM WASM `v128` SIMD128 (`om/wasm/irwasm_v128.om`) | **PASS** (live browser + `OMEGA_HUD_CHECK=1` + `node`) |
| **M4** | Omega NG 20-core Grace NEON (`27.28×`), GB10 SM121 Zero-CUDA (`FULL_WORKLOAD_GPU_PASS`, `133.29×` & `176.80×`, `XID_DELTA=0`), SI 2.0 `world_pe_jit` (`0 B` data RAM), `memo_replay`, `physics_units`, `slm_crystallize` (`2/12 -> 12/12`) | **PASS** (`omega-receipt-lint` 0 errors, 0 warnings) |
| **External** | Optional live `127.0.0.1:18090` (`omega-router` / `q36-35b`) SSE chat when started on host; upstream `afflom/verdant-engine#71` | **EXTERNAL / OPTIONAL** (offline fallback verified HTTP 200) |

---

## Mirrors & Provenance

- **Interplane Git Store:** https://interplane.io/drakestapleton/omega-verdant.git/info/refs
- **GitHub Mirror:** https://github.com/drakestapleton/omega-verdant

Licensed under [Apache-2.0 OR MIT](LICENSE).
