<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega 2.0 (`v2.0.0`): Standalone MIT `omega-compiler` README & Sync Manifest Plan

This document specifies:
1. The exact `aegis-omega-compiler-sync` manifest updates, strict release-gate hooks, license-scrubbing checks, and downstream `v2.0.0` release-cut checklist.
2. The exact drop-in `README.md` update for the standalone MIT repository [`drakestapleton/omega-compiler`](https://github.com/drakestapleton/omega-compiler) targeting **Omega 2.0 (`v2.0.0`)** ("Omega 2.0: The Realized UNCOL", keeping repo URL `drakestapleton/omega-compiler` and CLI binary name `omc` unchanged, leading with Drake's exact verbatim top line `The compiler is the intelligence and it always has been.` and the 6-step user & coding-agent walkthrough).

---

## 1. Exact `aegis-omega-compiler-sync` Updates Required

`~/.local/bin/aegis-omega-compiler-sync` dynamically extracts every unit listed in `seed/omc/uni/omc-uni.units`. In Final Omega 2.0.0 Commit 1 `0ed6a73bcb7ecb4892989d9dd422b76a7a16733c` (`omc` `b6ae8265fecd...`, `gate-release-strict.sh` `415cc33fdf8a...`, 1,092-file `composition_manifest_sha256` `2c9f63c61ae0...`), `seed/omc/uni/omc-uni.units` already embeds:
- Symmetric UNCOL front-end engine: `seed/uncol/uncol_front.om`, `seed/omc/uni/uni_uncol.om` (8 built-in languages + runtime `--lang-spec` + `--print-langs`, real parsed-AST ordered-cast signed/unsigned CUDA `__global__` lowering, Lean 4 -> Evidentia `.evp`)
- Core Spark units: `gpu/spark/sm121_disasm.om`, `gpu/spark/cubin_pack.om`, `gpu/spark/spark_nvrm_rt.om`
- CUDA toolkit SDK units: `gpu/spark/sdk/{cubin_inspect,sm103_emit,gpu_doctor_lib,spark_blas,spark_dnn,spark_math}.om`
- Multi-vendor GPU drivers & launchers: `gpu/spark/vendors/amd/{amd_kfd_rt,amd_kfd_launch,amd_serve}.om`, `gpu/spark/vendors/intel/{intel_xe_rt,intel_xe_launch,intel_xe3_launch}.om`, `gpu/spark/vendors/portable/{spirv_val_app,spirv_run_app,multi_vendor_qual}.om`
- Bidirectional C/FFI/`.so` bridge tools: `bridge/shlib/shlib.om`, `bridge/omega-bridge/src/native.om`, `bridge/omega-bridge/src/toc.om`
- Embedded `chips.tsv`, `gpu/spark/compat/*.om` (positive-copy CUDA shared-library emitters + `oxir_check_app.om`), `apps/omega-morph/ommp_morph.om` + its 12 units, `seed/rv64/rv64_sim.om`, `seed/stablehlo/pjrt_shlib_x86.om`, all 6 hardened Mode B VFIO apps (`8b13c54651ab`), and all embedded Diffusion + GB10 LLM + GPU tool sources.

Every path listed in `seed/omc/uni/omc-uni.units` is pulled into `drakestapleton/omega-compiler` automatically by the existing `omc-uni.units` awk rule.

### 1.1 Additional Paths to Add to `MANIFEST` in `aegis-omega-compiler-sync`

In Section 4 (`Build dynamic slim standalone manifest`) of `~/.local/bin/aegis-omega-compiler-sync`:

1. Extend the `git ls-tree -r` directory list from:
   ```sh
   git -C "$OC_MV_GIT" ls-tree -r --name-only "$TAG_COMMIT" -- \
     seed/x86_64 seed/challenge
   ```
   to:
   ```sh
   git -C "$OC_MV_GIT" ls-tree -r --name-only "$TAG_COMMIT" -- \
     seed/x86_64 seed/challenge gpu/spark/vfio gpu/spark/vendors examples/spark examples/uncol apps/omega-diffusion
   ```
   *(All 6 `gpu/spark/sdk/*.om` units, all 6 `gpu/spark/compat/*.om` units, `seed/uncol/uncol_front.om`, and `bridge/{shlib/shlib.om,omega-bridge/src/{native,toc}.om}` are embedded in `seed/omc/uni/omc-uni.units` and extracted automatically by the `omc-uni.units` rule; monorepo-only `gpu/spark/sdk/test_sdk.sh` stays in `omega-mv` where its differential reference oracles live.)*
2. Add the following explicit files to the `printf '%s\n'` list right below:
   - `docs/SPARK-GPU-DRIVER.md`
   - `docs/img/launch/32-Omega-2-0-Hero.jpg`
   - `docs/img/launch/33-Omega-2-0-Social.jpg`
   - `docs/img/launch/34-Omega-2-0-Speed-Infographic.jpg`
   - `docs/img/launch/35-Omega-2-0-GSP-Architecture.jpg`
   - `gpu/spark/LEGAL.md`
   - `gpu/spark/bw_enc_sm121_v2.om`
   - `gpu/spark/test_units.sh`
   - `seed/omc/gate-release-strict.sh`
   - `gpu/nvidia/native/nvrm/context.om`
   - `gpu/nvidia/native/blackwell/vector.om`
   - `gpu/nvidia/native/blackwell/launch.om`
   - `gpu/nvidia/native/blackwell/batch.om`

### 1.2 Complete Synced Omega 2.0 File Inventory (`drakestapleton/omega-compiler` `v2.0.0`)

| Path in `omega-compiler` | Source in `aegis-omega-compiler-sync` | Purpose |
|---|---|---|
| `seed/uncol/uncol_front.om`, `seed/omc/uni/uni_uncol.om` | `omc-uni.units` (`raw`) | Data-driven UNCOL front-end lifter (8 built-in languages + runtime `--lang-spec` + `--print-langs`, CUDA `__global__`, Lean 4 -> Evidentia `.evp`) |
| `examples/uncol/*` | `ls-tree examples/uncol` | 28 files: 11-way `mix.*` & `gcd.*` (`c`, `py`, `rs`, `go`, `zig`, `js`, `cu`, `lean`, `lua`, `swift`, `om`), `lua.lang.tsv`, `swift.lang.tsv`, CUDA `vecadd.cu`/`axpy.cu`/`vecadd_u32.cu`, Lean 4 `ident.lean` |
| `bridge/shlib/shlib.om`, `bridge/omega-bridge/src/{native,toc}.om` | `omc-uni.units` (`source:`) | Bidirectional C/FFI/`.so` bridge tools (`bridge-shlib`, `bridge-native`, `bridge-toc`) |
| `gpu/spark/spark_nvrm_rt.om` | `omc-uni.units` (`source:umx_src_spark_rt`) | Embedded `driver spark` NVRM/UVM + QMDv5 runtime |
| `gpu/spark/sm121_disasm.om` | `omc-uni.units` (`raw`) | Built-in `omc --disasm sm121 [--pairs]` disassembler |
| `gpu/spark/cubin_pack.om` | `omc-uni.units` (`raw`) | Built-in `omc --target sm121 --cubin` ELF64 packer |
| `gpu/spark/bw_enc_sm121_v2.om` | Explicit `MANIFEST` entry | Extended SM121 Tensor Core & L2-hint encoder |
| `gpu/spark/LEGAL.md` | Explicit `MANIFEST` entry | Clean-room provenance, firmware policy, all-vendor trademark notice |
| `gpu/spark/test_units.sh` | Explicit `MANIFEST` entry | Host unit suite (runs self-contained via `OMC=... sh gpu/spark/test_units.sh --standalone` inside MIT `omega-compiler`; `gpu/nvidia/*` reference cross-check and `omega-inspector` run automatically when present in `omega-mv`) |
| `gpu/spark/sdk/*.om` | `omc-uni.units` (`raw` + `source:`) | CUDA toolkit units (`cubin_inspect`, `sm103_emit`, `gpu_doctor_lib`, `spark_blas`, `spark_dnn`, `spark_math`), verified in MIT sync directly via `omc` (`--inspect-cubin`, `--target sm103`, `--gpu-doctor`, `driver spark-all`) |
| `gpu/spark/compat/*.om` | `omc-uni.units` (`source:`) | Positive-copy CUDA shared-library emitters (`libcuda`/`libcudart`/`libcublas`/`libcublasLt`) + `oxir_check_app.om` |
| `gpu/spark/vendors/**` | `ls-tree gpu/spark/vendors` + `omc-uni.units` | 10 files: `amd_kfd_rt`, `amd_kfd_launch`, `amd_serve`, `intel_xe_rt`, `intel_xe_launch`, `intel_xe3_launch`, `spirv_val_app`, `spirv_run_app`, `multi_vendor_qual`, `test_vendors.sh` |
| `gpu/spark/vfio/**` | `ls-tree gpu/spark/vfio` + `omc-uni.units` | 24 files (`8b13c54651ab`): Mode B Direct VFIO/SMMUv3 -> GSP-RM operator guide, 9 tools (`iort_audit`, `iort_patch`, `bar0_ident`, `vfio_probe`, `vfio_gsp_boot`, `vfio_compute_v6`, `vfio_v6_selftest`, `gb10_vfio_guard`, `fwprep`), 13 `gsp_ref/*.om` units, `test_vfio_host.sh` |
| `examples/spark/*` | `ls-tree examples/spark` | `01_vecadd_spark.om`, `02_tile_mxfp4_spark.om`, `03_bf16_hmma_spark.om`, `04_disasm_and_cubin.sh` |
| `apps/omega-diffusion/**` | `ls-tree apps/omega-diffusion` + `omc-uni.units` | 91 files (`57` `.om`, `31` `.jpg` all `<= 540,143 B`, `build-standalone.sh`, `README.md`, `docs/OMAV01.md`): SDXL Image, HyperLoRA, Video (`OMAV01` 60fps / LTX-2.3), 48 kHz Sound |
| `apps/omega-morph/ommp_morph.om` + deps | `omc-uni.units` (`source:`) | `OMMP01` Poly-Silicon Chameleon runtime morpher + `seed/ng/target/chips.tsv` (`--print-chips`) |
| `seed/rv64/rv64_sim.om`, `seed/stablehlo/pjrt_shlib_x86.om` | `omc-uni.units` (`source:`) | Standalone RISC-V 64 simulator & x86-64 OpenXLA PJRT shared-library emitter |
| `seed/omc/gate-release-strict.sh` | Explicit `MANIFEST` entry | Fail-closed empty-directory strict qualification suite (20 built-in front ends + `--lang-spec`, 11-way `SEMANTIC_ID`, 6-variant all-pairs signed/unsigned differential CUDA `__global__`, Evidentia `OMEV02` binary-disassembly AST + root pin `719e8c8e476b3989...`, strict `spirv-val` + `spirv-dis`, 17 targets, exact 34 apps incl. live `bridge-shlib` `.so`, cross-host parity, MIT leak & 30 negative controls; 0 non-SPDX license tags) |
| `gpu/nvidia/native/nvrm/context.om`, `gpu/nvidia/native/blackwell/{vector,launch,batch}.om` | Explicit `MANIFEST` entries | NVRM/UVM `580.173.02` & Blackwell QMDv5 units required by `apps/omega-diffusion/build-standalone.sh` |
| `docs/SPARK-GPU-DRIVER.md` | Explicit `MANIFEST` entry | Definitive UNCOL + DGX Spark GPU driver architecture & 60-second guide |
| `docs/img/launch/32..35-Omega-2-0-*.jpg` | Explicit `MANIFEST` entries | Omega 2.0 hero, social, speed-verification, and GSP architecture visuals (`< 1 MB` each) |

> **Do NOT sync `gpu/spark/OMEGA_COMPILER_SYNC.md` into `omega-compiler`:** It is an internal `omega-mv` release-ops manifest document and intentionally remains outside the `omega-compiler` `MANIFEST`.

### 1.3 Mandatory Sync Guardrails in `aegis-omega-compiler-sync`

1. **MIT License Normalization (`git grep -q 'SRCL'`):** `aegis-omega-compiler-sync` automatically rewrites `SPDX-License-Identifier: LicenseRef-SRCL-1.3` to `SPDX-License-Identifier: MIT` on every extracted text file and then asserts `git grep -q 'SRCL'` returns zero matches across the entire synced `omega-compiler` tree. Every synced file under `docs/SPARK-GPU-DRIVER.md`, `gpu/spark/`, `examples/spark/`, `examples/uncol/`, `seed/uncol/uncol_front.om`, `seed/challenge/`, `seed/x86_64/`, and `seed/omc/gate-release-strict.sh` (`415cc33fdf8a...` in `0ed6a73bcb7e`) keeps zero `SRCL` references outside its top SPDX line.
2. **No Firmware Binaries:** Assert zero vendor firmware `.bin` files, zero `gsp_ga10x.bin`, and zero `spark-bundle.img` files enter the synced tree. Derive the allowed seed-binary inventory directly from the projected MIT manifest; only these exact **8** cold-bootstrap seed ladder `.bin` paths are permitted:
   - `seed/rung0/seed0.bin`
   - `seed/rung1/hex1.bin`
   - `seed/rung2/asm2.bin`
   - `seed/rung3/om3.bin`
   - `seed/rung4/om4.bin`
   - `seed/x86_64/asm2_x86_64.bin`
   - `seed/x86_64/hex1_x86_64.bin`
   - `seed/x86_64/om4_x86_64.bin`
3. **Standalone `omgc.om` Help Line Compatibility:** Verified on Final Omega 2.0.0 Commit 1 `0ed6a73bcb7ecb4892989d9dd422b76a7a16733c`: `gpu/tile/omgc.om` retains the exact `Tile defaults: omgc emits raw SM121 SASS, omc emits HXP1.\n"` trailer that `aegis-omega-compiler-sync` line 324 uses to inject `OMC_DIAGNOSTICS=1|2` and `OMC_RECEIPT=1`, while documenting `--target sm103`, `--disasm sm121 [--pairs]`, `--cubin [--fn NAME]`, `--inspect-cubin`, `--gpu-doctor`, `--print-chips`, `--print-langs`, `--mode <c|python|rust|go|zig|js|cuda|lean>`, `--lang-spec <spec.tsv>`, `--build-app <name|list>`, and all 8 `driver` directives.
4. **Expanded Section 8 Smoke Tests (`aegis-omega-compiler-sync`, strictly self-contained using ONLY exported MIT files + `omc`):**
   - Emit all 3 `.sha256` sidecars (`seed/out/omc.sha256`, `seed/out/omc-x86_64.sha256`, `seed/out/omc-macos.sha256`) during Step 7/8 (separate from the GitHub release `SHA256SUMS.txt`, which checksums the 4 compressed `.tar.gz` release archives), then run the primary pre-publish gate in MIT standalone mode (`--repo-root "$REPO" --skip-crucible`, because MIT export intentionally excludes `bench/aien_crucible/run.sh`; full AIEN Crucible 64 MiB timing qualification remains mandatory in the `omega-mv` monorepo gate):
     ```sh
     bash "$REPO/seed/omc/gate-release-strict.sh" \
       --repo-root "$REPO" \
       --omc "$REPO/seed/out/omc" \
       --x86 "$REPO/seed/out/omc-x86_64" \
       --macos "$REPO/seed/out/omc-macos" \
       --mit-dir "$REPO" \
       --skip-crucible
     ```
     (verifies 20 built-in front ends + `--lang-spec`, 11-way identical `SEMANTIC_ID`, 6-variant all-pairs signed/unsigned differential CUDA `__global__` -> SM121 cubin/WGSL/`spirv-val`+`spirv-dis` SPIR-V/WASM, Lean 4 -> Evidentia `OMEV02` binary-disassembly AST + root pin `719e8c8e476b3989...`, all 17 targets, exact 34 `--build-app` apps incl. live `bridge-shlib` `.so` in an empty `/tmp` dir, `node` `WebAssembly.validate`, `qemu-x86_64` `omc-x86_64` parity, `omc-macos` Mach-O + `LC_CODE_SIGNATURE`, all 3 `.sha256` manifests, `30` negative controls, 0 license-header / personal-path leaks, and `< 16 MiB` binary cap).
   - Standalone Spark example, unit, vendor, VFIO, and Diffusion checks:
     - `sh "$REPO/examples/spark/04_disasm_and_cubin.sh" "$REPO/seed/out/omc"`
     - Compile `examples/spark/01_vecadd_spark.om`, `02_tile_mxfp4_spark.om`, and `03_bf16_hmma_spark.om` with `"$REPO/seed/out/omc"` and run each with `--host-only` (expect `rc=0`, no GPU open).
     - `OMC="$REPO/seed/out/omc" sh "$REPO/gpu/spark/test_units.sh" --standalone`
     - `OMC="$REPO/seed/out/omc" sh "$REPO/gpu/spark/vendors/test_vendors.sh"`
     - `OMC="$REPO/seed/out/omc" sh "$REPO/gpu/spark/vfio/test_vfio_host.sh"`
     - `OMC="$REPO/seed/out/omc" sh "$REPO/apps/omega-diffusion/build-standalone.sh" --check --offline-only` (builds all 21 binaries and runs `19/19` SDXL+LoRA + `17/17` AV offline SM121 audits, `--self-test`, `12` CLI negative controls, nonblocking `O_RDONLY | O_NONBLOCK` + `S_ISREG` pre-GPU asset preflights `missing 3/3 + dir 4/4 + fifo 4/4` plus `test_lora_unet_parity` FIFO ref-dump control, and the `3` portable host test suites `test_m3_e2e unit`, `test_av_media`, and `test_omav`, skipping the `7` local-weight-dependent suites)
5. **Standalone `README.md` Update & Commit Stamp Regex:** `README.md` is listed in `STANDALONE` (owned directly by `drakestapleton/omega-compiler`). Apply Section 2 below directly to `drakestapleton/omega-compiler`'s `README.md` ahead of the `v2.0.0` sync. Section 2 uses the 40-character lowercase hex placeholder `0000000000000000000000000000000000000000` so `~/.local/bin/aegis-omega-compiler-sync` line 421 (`[0-9a-f]{40}`) stamps `${TAG_COMMIT}` cleanly out of the box; also widen line 421 in `aegis-omega-compiler-sync` to match `([0-9a-f]{40}|<V2_0_0_COMMIT_SHA>)` while retaining the post-substitution `grep -Fq "(commit \`${TAG_COMMIT}\`)" "$REPO/README.md" || fail_closed "readme_commit_update_failed"` assertion so both 40-hex commits and symbolic placeholders stamp fail-closed.

### 1.4 Downstream `v2.0.0` Release-Cut Checklist (Post-Landing Sync)

Once `v2.0.0` lands signed on `~/git/omega-mv.git main`:
1. **In-repo `omega-mv` docs, prompts & pins:** `si/release/CURRENT.tsv`, `si/release-2.0/SHA256SUMS.txt`, `docs/releases/v2.0.0.md` (with verbatim top line `The compiler is the intelligence and it always has been.` and "Omega 2.0: The Realized UNCOL"), `README.md` (same verbatim top line, UNCOL positioning, and 6-step walkthrough), `AGENTS.md`, `CITATION.cff`, `CONTRIBUTORS.md`, `docs/PROMPT-KIT.md`, `si/harness/prompts/OMEGA-SYSTEM-PROMPT.md`, `seed/README.md`, `docs/handbook/README.md`, and all 5 consumer compiler pins.
2. **MIT `drakestapleton/omega-compiler`:** Run `~/.local/bin/aegis-omega-compiler-sync` with Section 1.1-1.3 updates + Section 2 `README.md`, publish `v2.0.0` tag and 3-host tarballs + `SHA256SUMS.txt`.
3. **`omega-mcp` + `omega-harness` + live `~/.local/bin/omc`:** Run `make -f ~/workspace/omega-mcp/REPIN follow` to bump `omega-mcp` `PIN`, qualify 2x deterministic + 7 gates, regenerate `omega-harness` (`PIN`, `data/SOURCE`, `data/reference.tsv`, `README.md`, `AGENTS.md`, `skills/*/SKILL.md`), install live `~/.local/lib/omega-mcp-codex/current/{omega-mcp,omc}`, and refresh Omega 2.0 skill docs (`omega-encoding`, `writing-omega`, `omega-handbook`, `omega-gpu-om`, `OMEGA-STACK.md`) respecting `/srv/aien-keep` locks.

---

## 2. Exact Drop-In `README.md` for `drakestapleton/omega-compiler` (`v2.0.0`)

Copy the Markdown block below directly into `drakestapleton/omega-compiler/README.md` (`0000000000000000000000000000000000000000` is replaced automatically with the signed `v2.0.0` `TAG_COMMIT` SHA by `aegis-omega-compiler-sync` at tag time):

````markdown
# omega-compiler

> **The compiler is the intelligence and it always has been.**

## Omega 2.0: The Realized UNCOL

![Omega 2.0 GPU-Native Pure Seeded Omega compiler and NVIDIA DGX Spark Blackwell GB10 driver, hero photograph rendered natively on Blackwell GB10 via Pure Seeded Omega omega-sd-worker-gb10](docs/img/launch/32-Omega-2-0-Hero.jpg)

In 1958, Melvin Conway and the SHARE committee defined **UNCOL**: `M` front ends targeting `N` machines through one shared intermediate fabric instead of `M x N` incompatible compiler silos. **Omega 2.0 (`omc`, `v2.0.0`) closes that 68-year loop symmetrically on both ends inside one `6.95 MiB` MIT-licensed binary cold-bootstrapped from a 408-byte seed in `2.80 s` (`2,800 ms`):**
- **Any Language In:** **20 built-in front ends** (including **C, Python, Rust, Go, Zig, JavaScript, CUDA, Lean 4**, and all 12 Omega/IR/MLIR modes) PLUS runtime **`--lang-spec <spec.tsv>`** (`--print-langs`) so `omc` digests external languages like Lua and Swift without recompiling `omc` -> **11-way byte-identical canonical `OSC1IR` & SHA-256 `SEMANTIC_ID`**, faithful parsed-AST ordered-cast signed/unsigned CUDA `__global__` lowering (`vecadd` signed `int n` -> `ISETP.GE.AND` / `OpSLessThan`, `vecadd_un` unsigned `uint32_t n` and explicit integer casts -> `ISETP.GE.U32.AND` / `OpULessThan`, canonical SPIR-V index addressing + width-aware C11 mixed-width widening, `vecsub`, `vecmul`, `vecrev`, `axpy` -> real SM121 SASS/cubin, validated 32-bit WGSL refusing 64-bit casts `rc=61`, `spirv-val`/`spirv-dis`-verified SPIR-V, and 12-pair trap-free modulo & short-circuit integer WASM), and Lean 4 `theorem` -> zero-axiom Evidentia `OMEV02` `.evp`.
- **Any Hardware Out:** `ΩIR` + embedded `chips.tsv` (`--print-chips`) + `OMMP01` Poly-Silicon Chameleon -> **17 CPU, Web, ML, and GPU targets** + **8 direct single-file NVIDIA/AMD/Intel drivers** (replacing CUDA on NVIDIA DGX Spark GB10 through the GSP) + **34 built-in native apps** (including bidirectional C `.so` bridge `bridge-shlib`/`bridge-native`/`bridge-toc`). Nothing sits next to `omc`.

**Your coding agent can now write Pure Omega code (or feed C, Python, Rust, Go, Zig, JavaScript, CUDA, or Lean 4) to talk directly to DGX Spark GB10 through the GSP.**

---

## What It Is, How We Do It, and How to Set Up Your Coding Agent

### What Omega 2.0 Is

Omega 2.0 (`omc`, `v2.0.0`) is one standalone **`6.95 MiB`** MIT-licensed compiler binary (`7,285,292` B in the `omega-mv` reference build) cold-bootstrapped from an auditable 408-byte seed in `2.80 s` (`2,800 ms`). It replaces the multi-gigabyte CUDA compiler, developer toolkit, and userspace driver stack on NVIDIA DGX Spark (Blackwell GB10) while unifying **20+ input languages** (`--mode` plus runtime `--lang-spec <spec.tsv>`) with **17 hardware targets** (`--target` plus `--print-chips`), with **34 native applications** built directly inside `omc` so nothing needs to sit next to it.

### How We Do It (4 Concrete Steps)

1. **Direct 128-bit Blackwell SM121 SASS and compile-time silicon proofs inside `omc`:** Feed Pure Seeded Omega or C, Python, Rust, Go, Zig, JavaScript, CUDA (`__device__` and parsed-AST `__global__`), Lean 4, or a runtime `--lang-spec` language into `omc` -> identical canonical `OSC1IR` and SHA-256 `SEMANTIC_ID`, direct 128-bit SM121 SASS emission, compile-time address-WAR checks (`sm121_addresses.om`), hardware latency floors (`>= 6` cyc ALU, `>= 22` cyc BF16 `HMMA`, `>= 29` cyc NVFP4 `OMMA.SF`), and SHA-256 / 96-byte `OM3C01` / `HXP1` seals.
2. **Mode A (`driver spark`, stock DGX Spark Ubuntu with no reboot):** A single `.om` file compiles host CPU machine code, SM121 SASS, a 384-byte `QMDv5` descriptor, `CB0`, GPFIFO pushbuffers, and direct Linux NVRM/UVM ioctls to the RISC-V GSP usermode doorbell (`+0x90`) into one `~70-100 KB` static ELF in `5-11 ms`.
3. **Mode B (`omc --build-app spark-vfio-boot` and `spark-vfio-compute`, direct Linux VFIO + ARM SMMUv3 -> GSP-RM):** Uses an opt-in in-memory early-initrd ACPI IORT `RMR_NODE idx=50` patch (no UEFI NVRAM or SPI flash writes), 9 MSI-X vectors, the 868-byte SEC2 `COTv2` packet booting the host's signed `gsp_ga10x.bin`, GSP-RM RPC rings, 5-level Blackwell GMMU VER3 page tables (`PCF=0x11`), and direct BAR0 doorbell (`0x00BB0090`) behind fail-closed anti-FLR checks and shared custody quarantine.
4. **34 embedded apps, multi-vendor GPUs, and bidirectional C `.so` bridge:** Materialize AMD (`driver amd-kfd`, `gfx942`), Intel (`driver intel-xe`, `Xe2`/`Xe3`), Blackwell Ultra B300 (`sm_103`), Hopper (`sm_90`), WebGPU/SPIR-V/WASM, bidirectional ELF64 `.so` linking (`bridge-shlib`), Omega Diffusion (Image, HyperLoRA, 60fps Video, 48 kHz Sound), and the native GB10 LLM engine directly from an empty directory via `omc --build-app <name>`.

### What to Do With Your Coding Agent (60-Second Setup)

Works out of the box with **Claude Code, Codex, Gemini CLI, Cursor, or Antigravity (AGY)**.

1. **Give your agent 1 binary + 3 docs:**
   - **Prebuilt binary-only tarball (Path A):** Unpack `omega-compiler-2.0.0-<platform>.tar.gz` (`omc` alone runs `--gpu-doctor`, `--target sm121`/`sm103`, `--disasm sm121`, `--inspect-cubin`, inline `--mode` UNCOL, and all 34 `--build-app` apps from an empty directory).
   - **Source checkout or `omega-seed-2.0.0.tar.gz` (Path B):** Adds the 3 reference docs right beside `omc`: [`docs/SPARK-GPU-DRIVER.md`](docs/SPARK-GPU-DRIVER.md), [`docs/PROMPT-KIT.md`](docs/PROMPT-KIT.md), and [`docs/one_layer/OMEGESE.md`](docs/one_layer/OMEGESE.md) (plus `examples/spark/` and `examples/uncol/`).
   - No IDE plugins, Python virtualenv, or CUDA SDK are required (optional `omega-mcp` is available if you already run MCP servers).
2. **Have your agent run the 4-step self-verification loop on every change:**
   - **(i) Probe silicon safely:** `./omc --gpu-doctor` (read-only check across NVRM/GSP, VFIO/IORT, AMD `/dev/kfd`, and Intel `/dev/dri/renderD*`).
   - **(ii) Compile with structured diagnostics:** `OMC_DIAGNOSTICS=1 ./omc --out prog < prog.om` (use `OMC_DIAGNOSTICS=2` / `OMC_RECEIPT=1` or `--mode cuda|c|python|rust|go|zig|js|lean` / `--lang-spec <spec.tsv>`).
   - **(iii) Inspect emitted GPU machine code:** `./omc --disasm sm121 --pairs < k.sass` and `./omc --inspect-cubin < k.cubin`.
   - **(iv) Prove offline before touching hardware:** Always run `./prog --host-only` (exit `0`, no GPU opens) before running `./prog --run` on physical DGX Spark GB10 with CPU parity checks.
3. **Copy-paste starter prompt (works on both DGX Spark and a Mac/x86 laptop):**

```text
You have the standalone MIT Omega 2.0 compiler binary `omc`.
Read `docs/SPARK-GPU-DRIVER.md`, `docs/PROMPT-KIT.md`, and `docs/one_layer/OMEGESE.md` (when using a source checkout or `omega-seed-2.0.0.tar.gz`).
1. Run `./omc --gpu-doctor` (read-only) to see whether a live DGX Spark GB10 GPU is attached or if you are offline on a Mac/x86 laptop.
2. Write either a single-file Pure Seeded Omega program (`om2` + `driver spark` + `kernel ... target sm121 chip sm121` or `spark_load_sass`) OR feed `--mode cuda|c|python|rust|go|zig|js|lean` / `--lang-spec <spec.tsv>`.
3. Compile with `OMC_DIAGNOSTICS=1 ./omc --out prog < prog.om` (pass `--target a64macos` on macOS or `--target x86linux` on x86-64 for host tools), and inspect GPU outputs with `./omc --disasm sm121 --pairs` and `./omc --inspect-cubin`.
4. Support `--host-only` (offline verification with exit 0 and no GPU opens) and `--run` (live GB10 execution with exact CPU parity checks). Always pass `--host-only` first; run `--run` only when `--gpu-doctor` reports a ready GB10.
```

4. **What you need on your machine:**
   - **Stock DGX Spark Ubuntu (Mode A):** Nothing extra to install and no reboot. `driver spark` talks directly to `/dev/nvidiactl`, `/dev/nvidia0`, and `/dev/nvidia-uvm` through the GSP.
   - **DGX Spark Direct VFIO (Mode B, opt-in):** Early-initrd `iort.aml` generated by `omc --build-app spark-iort-patch` (in-memory only, no UEFI/SPI flash writes) plus the host's stock `/lib/firmware/nvidia/580.173.02/gsp_ga10x.bin`.
   - **Any Mac, Linux x86-64, WSL 2, or ARM64 laptop:** All 20+ UNCOL front ends, SM121/SM103 SASS emission, `--disasm sm121`, `--cubin`, `--inspect-cubin`, Evidentia `.evp` proof checks, WASM/WGSL/SPIR-V emission, and portable `--build-app` tools (`ommp-morph`, `oxir-check`, `rv64-sim`, plus `bridge-shlib` on Linux) run offline (`HOST_VERIFIED`).

---

## Start in 6 Steps (Users and Coding Agents)

### Step 1: Get `omc` (prebuilt archive OR cold-build from 408 bytes in `2.80 s` / `2,800 ms`), works straight from an empty folder

Two clean entry paths (remember: a fresh standalone MIT `omega-compiler` git clone contains zero tracked binaries under `seed/out/` until bootstrapped; prebuilt GitHub Release tarballs unpack `omc`, `LICENSE`, and `README.txt` inside `omega-compiler-2.0.0-<platform>/` with no `examples/` directory):

- **Path A (Prebuilt Release Tarball, binary-only; see [Quick Install](#quick-install-v200) below):** Unpack your platform tarball, verify `SHA256SUMS.txt`, enter `omega-compiler-2.0.0-<platform>` (or pass `--strip-components=1` to `tar`), and set `OMC="$PWD/omc"`. All binary-only steps below (Steps 2-4 and the inline Step 5 commands) run with zero repository files beside `omc`.
- **Path B (Source Checkout / Seed Tarball, required for `examples/uncol/*` and `examples/spark/*` fixtures):** Unpack `omega-seed-2.0.0.tar.gz` (into `omega-compiler-2.0.0/`) or clone the repo, set `SOURCE_REPO="$PWD"`, run `sh seed/omega-from-seed.sh` (or `sh seed/build-hosts.sh` for all 3 hosts) to cold-bootstrap `seed0 -> hex1 -> asm2 -> om4 -> omc` bit-exact in `2.80 s` (`2,800 ms`), then pick your host binary below.

Reference measurements below are from monorepo `omega-mv` Commit 1 (`0ed6a73bcb7e`); the SPDX-normalized standalone MIT distribution emits its own compiler digests in `seed/out/{omc,omc-macos,omc-x86_64}.sha256`, while GitHub Release `SHA256SUMS.txt` verifies the 4 compressed `.tar.gz` release archives:

| Host Binary | Architecture & Format | Monorepo Reference Size (`0ed6a73bcb7e`) | Monorepo Reference SHA-256 |
|---|---|---|---|
| `seed/out/omc` | Linux AArch64 static ELF64 (DGX Spark, Pi 5, ARM64) | `7,285,292` B (`6.95 MiB`) | `b6ae8265fecd11d68bdd55e318cb2cb8e11ed3c5ecb971c8f0698a6a4e93b163` |
| `seed/out/omc-macos` | Apple Silicon arm64 Mach-O (`LC_CODE_SIGNATURE`) | `7,480,096` B (`7.13 MiB`) | `4a10e7b199b6c5e84adcc3885f516a94db2b1345f30ca76aa7f3aadb7ce8a0f4` |
| `seed/out/omc-x86_64` | Linux x86-64 / WSL 2 static ELF64 | `8,507,035` B (`8.11 MiB`) | `7d543cafbcf81ba04df061d0854be6f0507259c8db33fc5b3a569fba9f1d5140` |

```sh
# Detect host target and resolve omc:
# - Path A (prebuilt archive dir omega-compiler-2.0.0-<platform>/): uses ./omc directly (binary-only)
# - Path B (bootstrapped source checkout / omega-seed-2.0.0): sets SOURCE_REPO="$PWD" and uses seed/out/omc*
case "$(uname -s):$(uname -m)" in
  Linux:aarch64) HOST_TARGET="a64linux"; DEFAULT_OMC="./seed/out/omc" ;;
  Linux:x86_64)  HOST_TARGET="x86linux"; DEFAULT_OMC="./seed/out/omc-x86_64" ;;
  Darwin:arm64)  HOST_TARGET="a64macos"; DEFAULT_OMC="./seed/out/omc-macos" ;;
  *) echo "Unsupported host: $(uname -s):$(uname -m)" >&2; exit 1 ;;
esac
if [ -x "./omc" ] && [ ! -d "./examples/uncol" ]; then
  OMC="$PWD/omc"
else
  SOURCE_REPO="$PWD"
  OMC="${OMC:-$SOURCE_REPO/${DEFAULT_OMC#./}}"
fi

# Copy ONLY the single omc binary into an empty working folder for binary-only Steps 2-5
mkdir -p /tmp/omc-empty && cp "$OMC" /tmp/omc-empty/omc && cd /tmp/omc-empty
```

### Step 2: Inspect attached silicon (`./omc --gpu-doctor`)

Run the built-in read-only probe across NVIDIA NVRM/GSP, VFIO + ACPI IORT, AMD `/dev/kfd`, and Intel `/dev/dri/renderD*` without touching hardware state:

```sh
./omc --gpu-doctor
```

### Step 3: Write one `.om` file (or `.cu` / `.c` / `.py` / `.rs` / `.lean`) and talk directly to DGX Spark GB10 through the GSP

Write `mxfp4_spark.om` using `driver spark` (or `spark-blas`, `spark-dnn`, `spark-math`, `spark-all`, `amd-kfd`, `intel-xe`) plus a verified `kernel ... target sm121` block. `omc` compiles host code, 128-bit Blackwell SM121 SASS, static hazard/stall proofs, and the GSP runtime into one tiny static ELF in `5` to `11 ms` (Mode A out-of-the-box on stock DGX Spark Ubuntu Linux; Mode B direct VFIO-to-GSP built via `--build-app spark-vfio-*`):

```text
om2
driver spark

kernel k_moe target sm121 chip sm121
  op mxfp4_moe_gemm
  obs 1
  dom 1
end

fn main to int
  if not spark_open 65536
    ret 1
  end
  if not k_moe_upload
    z = spark_close
    ret 2
  end
  z = spark_close
  ret 0
end
```

```sh
OMC_DIAGNOSTICS=1 ./omc --out mxfp4_spark < mxfp4_spark.om && chmod +x mxfp4_spark && ./mxfp4_spark
```

Coding-agent workflow built straight into `omc` (pair with [`docs/PROMPT-KIT.md`](docs/PROMPT-KIT.md) and [`docs/SPARK-GPU-DRIVER.md`](docs/SPARK-GPU-DRIVER.md)):

```sh
# Binary-only inside /tmp/omc-empty (works identically for Path A prebuilt archive and Path B checkout)
./omc --target sm121 --op rope_f32 --out rope.sass < /dev/null
./omc --target sm103 --op vecadd_sm103 --out vec_b300.sass < /dev/null
./omc --target sm121 --op rope_f32 --cubin --out rope.cubin < /dev/null
./omc --disasm sm121 --pairs < rope.sass
./omc --inspect-cubin < rope.cubin

# Optional (Source Checkout / Path B only: requires $SOURCE_REPO/examples/uncol/vecadd.cu)
if [ -n "${SOURCE_REPO:-}" ] && [ -f "$SOURCE_REPO/examples/uncol/vecadd.cu" ]; then
  ./omc --mode cuda --target sm121 --cubin --out vecadd.cubin < "$SOURCE_REPO/examples/uncol/vecadd.cu"
  ./omc --inspect-cubin < vecadd.cubin
fi
```

### Step 4: Build any of the 34 built-in apps, drivers, and libraries from an empty folder (`./omc --build-app <name>`)

All **34** embedded native applications compile directly from memory inside `omc` in **`1.56 s` (`1,555 ms`) total** with zero files next to `omc` (`./omc --build-app list`):

| Category (34 Built-In Apps) | App Names (`./omc --build-app <name>`) | What You Get & Measured Empty-Dir Build Time |
|---|---|---|
| **Direct VFIO/GSP Driver (6)** | `spark-iort-audit`, `spark-iort-patch`, `spark-bar0-ident`, `spark-vfio-probe`, `spark-vfio-boot`, `spark-vfio-compute` | Full Mode B direct VFIO + ARM SMMUv3 -> SEC2 COTv2 -> GSP-RM + 64 GiB 5-level GMMU suite (`spark-vfio-probe` `27,280` B; `spark-vfio-boot` `247,300` B; `spark-vfio-compute` `294,972` B with canonical physical anti-FLR, exclusive `O_EXCL\|O_NOFOLLOW` quarantine staging + parent-dir `fsync`, collision-safe isolated selftest dirs, non-bypassable shared `/run/omega-vfio-quarantine-000f-01-00.0` + legacy custody, initiating `(step, rc)` preservation & strict RX correlation) |
| **Omega Diffusion Image, Video & 48 kHz Sound (5)** | `diffusion-gb10`, `diffusion-av`, `diffusion-cpu`, `omav-tool`, `diffusion-parity` | SDXL + HyperLoRA (`33 ms` / `549,544` B), `LTX-2.3` + `OMAV01` 60fps Cinema Video & 48 kHz BigVGAN v2 Sound (`38 ms` / `725,204` B), portable CPU worker, `OMAV01` CLI, `19/19` + `17/17` SM121 parity auditor (user brings model weights) |
| **Native GB10 LLM Engine (1)** | `llm-gb10` | Pure Seeded OM-2 Qwen4 / NVFP4 / Bonsai / Arboris Blackwell GB10 LLM engine (`47 ms` / `1,344,844` B) |
| **CUDA Compatibility `.so` Emitters (4)** | `libcuda-emit`, `libcudart-emit`, `libcublas-emit`, `libcublaslt-emit` | Pure Seeded Omega AArch64 `ET_DYN` emitters for `libcuda.so.1` (`9 ms` / `107,244` B), `libcudart.so.13`, `libcublas.so.13`, and `libcublasLt.so.13` |
| **Bidirectional C, FFI & `.so` Bridge (3)** | `bridge-shlib`, `bridge-native`, `bridge-toc` | Bidirectional ELF64 `.so` linker (`bridge-shlib` `5 ms` / `63,360` B, verified with Linux `ld.so`), C/`.h`/Python/Rust/Zig/Go FFI generator (`bridge-native` `4 ms` / `152,468` B), bounded `.om` -> C/Python emitter (`bridge-toc` `5 ms` / `220,056` B) |
| **GPU Dev Tools (4)** | `gpu-prof`, `gpu-omtrace`, `gpu-tilelab`, `gpu-dagsim` | Roofline stamp profiler, `OTR1`/Chrome/OTLP tracer, TileLab schedule replay, and `OEV1` DAG simulator |
| **Multi-Vendor AMD, Intel & SPIR-V (7)** | `amd-kfd-launch`, `amd-serve`, `intel-xe-launch`, `intel-xe3-launch`, `spirv-val`, `spirv-run`, `multi-vendor-qual` | AMD `gfx942` `/dev/kfd` launcher (`5 ms` / `118,180` B) & OpenAI server, Intel `Xe2` & Panther Lake `Xe3` (`3 ms` / `39,228` B) `drm/xe` launchers, Khronos SPIR-V validator/OpenCL runner, vendor-verified multi-vendor host probe |
| **Poly-Silicon Morph, IR, VM & OpenXLA (4)** | `ommp-morph`, `oxir-check`, `rv64-sim`, `pjrt-x86-emit` | `OMMP01` Poly-Silicon Chameleon morpher (`15 ms` / `213,312` B; adapts to unfamiliar chips via `--print-chips` + `--chips`), `OXIR01` verifier (`9 ms` / `49,916` B), RISC-V 64 ELF simulator, x86-64 OpenXLA PJRT emitter |

```sh
./omc --build-app list
./omc --print-chips > chips.tsv
./omc --build-app ommp-morph --target "$HOST_TARGET" --out ommp-morph && chmod +x ommp-morph
if [ "$HOST_TARGET" = "a64macos" ]; then codesign -s - -f ommp-morph; fi
./ommp-morph selftest --chips chips.tsv

# Linux-hosted runtime apps (also work on x86-64 Linux via --target x86linux; Linux runtime syscalls)
if [ "$HOST_TARGET" != "a64macos" ]; then
  ./omc --build-app bridge-shlib --target "$HOST_TARGET" --out bridge-shlib
  ./omc --build-app amd-kfd-launch --target "$HOST_TARGET" --out amd-kfd-launch && ./amd-kfd-launch --selftest
  ./omc --build-app intel-xe3-launch --target "$HOST_TARGET" --out intel-xe3-launch && ./intel-xe3-launch --selftest
  ./omc --build-app diffusion-parity --target "$HOST_TARGET" --out diffusion-parity && ./diffusion-parity --audit
fi
```

### Step 5: Digest 20+ languages (plus ANY language via `--lang-spec`) and target 17 machines (plus ANY chip via `--chips`)

Every front end and target works standalone from an empty directory using embedded language (`--print-langs`) and hardware (`--print-chips`) tables:

| Category | Built-In Modes / Targets | Output & Proof |
|---|---|---|
| **UNCOL Multi-Language Front Ends (8 + `--lang-spec`)** | `--mode c`, `python`, `rust`, `go`, `zig`, `js`, `cuda`, `lean`, plus runtime `--lang-spec <spec.tsv>` (`lua.lang.tsv`, `swift.lang.tsv`) | **11-way byte-identical `OSC1IR` & SHA-256 `SEMANTIC_ID`** (`mix`: `aa60c27f6fcee62a...`, `gcd`: `0cea6d588fb2f087...`), 6-variant signed/unsigned parsed-AST CUDA `__global__` -> real SM121 SASS/cubin + WGSL + `spirv-val`/`spirv-dis` SPIR-V + integer WASM, Lean 4 `theorem` -> zero-axiom Evidentia `.evp` |
| **Omega & IR Front Ends (12)** | `om1`, `om2`, `omi` (`short {}` + `argview(i)`), `om-mod`, `oir`, `oxir`, `tile`, `om3`, `om4`, `lang-strand`, `mlir`, `auto` | Full compiler + IR + proof-carrying verification pipeline with embedded `chips.tsv` |
| **CPU Native & UEFI Targets (7)** | `a64linux`, `x86linux`, `a64macos`, `a64efi`, `x86efi`, `rv64`, `tile-a64` | Static ELF64, ad-hoc signed arm64 Mach-O, PE/COFF UEFI, RISC-V 64 ELF64, AArch64 NEON SIMD |
| **NVIDIA, AMD & Intel GPU Targets (5)** | `sm121` (GB10), `sm103` (B300), `sm90` (H100/H200), `gfx942` (MI300X/MI325X), `intel-xe` (Xe2/Xe3) | Verified 128-bit SASS / `--cubin` / `HXP1`, AMD HSA v5 + `/dev/kfd`, Intel Xe EU + `drm/xe` |
| **Web, Portable & ML Targets (5)** | `wasm`, `wgsl`, `spirv`, `stablehlo`, `nki` | WebAssembly MVP module, proof-gated WebGPU WGSL, Khronos SPIR-V, StableHLO MLIR, NKI |

```sh
# Binary-only inline UNCOL check inside /tmp/omc-empty (works with Path A prebuilt archive and Path B checkout;
# all 3 print identical SEMANTIC_ID=227c8f852b8b2ff085a942568fa64e2df296972564a87b9480e3f4e77fb0b4ec)
printf '#include <stdint.h>\nuint64_t add2(uint64_t a) { return a + 2; }\n' | ./omc --mode c --sem-id
printf 'def add2(a: int) -> int:\n    return a + 2\n' | ./omc --mode python --sem-id
printf 'fn add2(a: u64) -> u64 { return a + 2; }\n' | ./omc --mode rust --sem-id

# Optional (Source Checkout / Path B only: set SOURCE_REPO to your omega-compiler checkout or omega-seed-2.0.0 dir)
if [ -n "${SOURCE_REPO:-}" ] && [ -d "$SOURCE_REPO/examples/uncol" ]; then
  cd "$SOURCE_REPO"
  "$OMC" --mode c --sem-id < examples/uncol/mix.c
  "$OMC" --mode python --sem-id < examples/uncol/mix.py
  "$OMC" --mode rust --sem-id < examples/uncol/mix.rs
  "$OMC" --lang-spec examples/uncol/lua.lang.tsv --sem-id < examples/uncol/mix.lua
  "$OMC" --mode lean --emit-evp < examples/uncol/ident.lean
fi
```

### Step 6: Verify every claim independently

Every claim is backed by fail-closed verification from the 408-byte seed through empty-directory strict checks (`76/76` `--full-seed` PASS, `47/47` strict-gate mutants killed on monorepo Commit 1 `0ed6a73bcb7e`) and live 48-SM Blackwell GB10 execution (`XID_DELTA=0`):

```sh
# From a source checkout (Path B: set SOURCE_REPO to your omega-compiler checkout or omega-seed-2.0.0 dir):
# 1. Cold-bootstrap from 408 bytes, cross-build all 3 host binaries, and emit .sha256 sidecars
: "${SOURCE_REPO:?set SOURCE_REPO to your omega-compiler source checkout}"
cd "$SOURCE_REPO"
sh seed/omega-from-seed.sh
sh seed/build-hosts.sh
sha256sum seed/out/omc-x86_64 > seed/out/omc-x86_64.sha256
sha256sum seed/out/omc-macos > seed/out/omc-macos.sha256

# 2. Run the standalone empty-directory strict release gate (20 front ends, 11-way SEMANTIC_ID, 17 targets, 34 apps, 30 neg controls)
bash seed/omc/gate-release-strict.sh \
  --repo-root . \
  --omc ./seed/out/omc \
  --x86 ./seed/out/omc-x86_64 \
  --macos ./seed/out/omc-macos \
  --skip-crucible

# 3. Verify live 48-SM Blackwell GB10 execution (with active GPU lease & monotonic dmesg XID_DELTA=0 check)
bash seed/omc/gate-release-strict.sh --repo-root . --omc ./seed/out/omc --gb10 --skip-crucible
```

---

## How `omc` Replaces the CUDA Stack Natively on DGX Spark

![Omega 2.0 GSP architecture showing Mode A single-file driver spark and Mode B direct VFIO/SMMUv3 GSP dispatch onto 48-SM Blackwell GB10](docs/img/launch/35-Omega-2-0-GSP-Architecture.jpg)

```text
Traditional GPU & Compiler Stack         One Single Pure Seeded Omega 2.0 Binary (omc, 6.95 MiB)
--------------------------------         -------------------------------------------------------
gcc/clang/rustc/py/nvcc/ptxas/lean ==>   omc (6.95 MiB Pure Seeded Omega binary from a 408-byte seed)
                                         20 built-in front ends + --lang-spec -> 17 hardware targets
libcudart / libcuda / cuBLAS/cuDNN ==>   driver spark[-nvrm|-blas|-dnn|-math|-all], amd-kfd, intel-xe
nvdisasm / cuobjdump               ==>   omc --disasm sm121 [--pairs] & omc --inspect-cubin
nvcc --cubin / nvidia-smi check    ==>   omc --target sm121 --cubin & omc --gpu-doctor & --print-chips
Separate drivers, bridges & apps   ==>   omc --build-app <34 built-in apps> (all 34 built in ~1.5 s)
                                         Mode A: Single-file ELF64 -> NVRM/UVM -> GSP -> 48-SM GB10
                                         Mode B: VFIO/SMMUv3 -> SEC2 COTv2 -> GSP-RM -> GMMU -> QMDv5 -> GB10
```

Read the full 6-stage technical walkthrough in [`docs/SPARK-GPU-DRIVER.md`](docs/SPARK-GPU-DRIVER.md) and clean-room provenance / firmware policy in [`gpu/spark/LEGAL.md`](gpu/spark/LEGAL.md).

## Omega Diffusion Included: Image, 60fps Video, 48 kHz Sound, and HyperLoRA on GB10

Omega 2.0 ships [`apps/omega-diffusion/`](apps/omega-diffusion/README.md) both inside `omc --build-app` AND as standalone MIT source (user brings model weights), building 6 core static ELF64 binaries (or all 21 binaries + offline audits with `--check --offline-only`) using only `omc`:

```sh
# Build 6 core static ELF64 binaries (SDXL+HyperLoRA, Cinema AV, OMAV01 tool, GB10 parity suites)
./apps/omega-diffusion/build-standalone.sh

# Build all 21 binaries and run offline SM121 audits (19/19 SDXL+LoRA, 17/17 AV), 12 CLI neg controls,
# nonblocking S_ISREG pre-GPU preflights (missing 3/3 + dir 4/4 + fifo 4/4), and 3 portable host suites (skips 7 weight-dependent suites)
./apps/omega-diffusion/build-standalone.sh --check --offline-only
```

- **Ultra-HD Image + HyperLoRA (`19/19` SM121 kernels, `549,544 B` static ELF64):** All 2,406 SDXL Turbo tensors (`586` Dual CLIP + `1,680` UNet + `140` VAE) execute via direct `HMMA.16816.F32.BF16` SASS (`1.62 s` `512x512`, `1.67 s` 722-layer rank-32 GPU-baked HyperLoRA `k18`, `4.17 s` `768x768`, untiled `1536x1024`, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `layers=2406`, `payload_bytes=6671227648`, `XID_DELTA=0`), with cryptographic `oMGa` PNG receipts and Grace CPU fallback (`34.8 s`, `454 MB` RAM).
- **Cinema Video (`LTX-2.3 22B` + `Gemma-3-12B`, `17/17` AV SM121 kernels, `725,204 B` static ELF64):** `k16 v2` HMMA FlashAttention-2 + causal tiled 3D Video VAE + lossless `OMAV01` 60fps container (`61.67 s @ 60 fps` `1280x704` 10-chapter film, `3,700` frames, `0.000 ms` A/V drift, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=transformer`, `layers=10935`, `payload_bytes=21381529600`, `XID_DELTA=0`, Merkle verify `162 MB/s` in `192 KB` RSS).
- **48 kHz Stereo Sound (`BigVGAN v2 AMP1 + BWE`):** Native WAV mastering, lossless RFC 9639 FLAC MP4, and `oMGa` receipts (`93.35 s` standalone `4.01 s` stereo 48 kHz soundscape).

## Verification All the Way Down

![Omega 2.0 verified speed and four-layer verification infographic](docs/img/launch/34-Omega-2-0-Speed-Infographic.jpg)

| Layer | Verification Guarantee | 1-Line Command |
|---|---|---|
| **1. 408-Byte Cold Seed** | `seed0.hex` (408 B) -> `hex1` -> `asm2` -> `om4` -> `omc` -> `uni_stage2 == uni_stage3` bit-exact SHA-256 fixpoint (`2,800 ms` / `2.80 s` on Spark Grace CPU; monorepo reference `6.95 MiB` `a64linux`, `7.13 MiB` `a64macos`, `8.11 MiB` `x86linux`, 1,092-file `composition_manifest_sha256` `2c9f63c61ae0...` on `0ed6a73bcb7e`, verified across 6 full-ladder roots + RV64 R0..R2 partial ladder) | `sh seed/omega-from-seed.sh` |
| **2. Single-File Compile + 11-Way UNCOL + Static Audit** | `3.34 - 10.20 ms` compile, **11-way identical `SEMANTIC_ID`** across C/Python/Rust/Go/Zig/JS/CUDA/Lean/Lua/Swift/OM-2, 6-variant ordered-cast signed/unsigned parsed-AST CUDA `__global__` (`ISETP.GE.AND` vs `ISETP.GE.U32.AND`, canonical SPIR-V addressing, 64-bit WGSL cast refusal `rc=61`, C11 mixed-width SPIR-V widening) -> real SM121 SASS/cubin + WGSL + `spirv-val`/`spirv-dis` SPIR-V + 12-pair trap-free modulo & short-circuit WASM, Lean 4 -> Evidentia `OMEV02` binary-disassembly AST + root `719e8c8e476b3989...` (`decls=24`, `axiom_mask=0`), `sm121_addresses.om` address-WAR check, 6-cycle ALU floor, 96B `OM3C01` cert, full `HXP1` capsule, `OMC_RECEIPT=1` | `OMC_RECEIPT=1 "$OMC" --target "$HOST_TARGET" --out /tmp/ex02 < examples/spark/02_tile_mxfp4_spark.om && /tmp/ex02 --host-only` |
| **3. Empty-Dir Strict Gate & Independent Suites (Host-Only)** | Standalone MIT strict gate verifies 20 built-in front ends + `--lang-spec`, 11-way `SEMANTIC_ID`, 6-variant all-pairs differential CUDA `__global__` (`assert_files_differ`), `17` targets, exact `34` `--build-app` apps built in `0.37-1.56 s` from empty `/tmp` (incl. live `bridge-shlib` `.so`), `node` `WebAssembly.validate`, `qemu-x86_64`, `ommp-morph selftest`, `30` negative controls (`--skip-crucible` in MIT standalone; independently verified in `omega-mv` `0ed6a73bcb7e`: `verify-compiler.sh` `14/14`, `--full-seed` `76/76`, `test-release-strict-mutants.sh` `47/47`, `test_uncol_front.sh` `54/54` w/ `24/24` meta, `test_vfio_host.sh` `9` tools / `9` selftests / `130` neg + `5` trace, `test_vendors.sh` `7/7`, Crucible 64 MiB `min 138.96 ms` on `--gb10` / `139.08 ms` on `verify-compiler.sh` vs `139.29 ms` base, native Apple Silicon `NATIVE_MACOS_FIXPOINT=BIT_EXACT` + `GATE-MACOS-LIB PASS 18/18`, native x86-64 `linux-x86_64-seed-verify` `ALL_X86_64_SEED_VERIFY_PASS` `27/27` + `crucible_x86_64 3/3 + 7/7`) | `bash seed/omc/gate-release-strict.sh --repo-root . --omc ./seed/out/omc --x86 ./seed/out/omc-x86_64 --macos ./seed/out/omc-macos --skip-crucible` (and independently: `sh gpu/spark/vfio/test_vfio_host.sh`, `sh gpu/spark/vendors/test_vendors.sh`) |
| **4. Live 48-SM GB10 Silicon (`--run`)** | Physical 48-SM GB10 Final Round 13 `--gb10` gate (`82/82` `FULL_WORKLOAD_GPU_PASS`, `workload_kind=gemm`, `payload_bytes=409600`, `gemm_shape=4096x2x16_mxfp4_moe`, window `20261226T023738Z-07576e`, `crucible_ms=138.96`, verifying `01_vecadd_spark --run` `MICROKERNEL_SASS_PASS` + `02_tile_mxfp4_spark --run` / `03_bf16_hmma_spark --run` / empty-dir `diffusion-parity --parity` `FULL_WORKLOAD_GPU_PASS`; Wave 1 `b1ea7ded4d4f` timings: `207.17 ms` / `291.13 ms` / `265.43 ms`), WFI + L2-flush markers, 0-ULP CPU parity, cleanup check, monotonic `dmesg` baseline-to-end `XID_DELTA=0` | `/tmp/ex01 --run && /tmp/ex02 --run && /tmp/ex03 --run` |

## Verified Multi-Vendor Hardware Scope

| Workload | Target / Mode | Verdict | Verified Details |
|---|---|---|---|
| `omc` Final Omega 2.0.0 Commit 1 UNCOL full host, 7-seed & empty-dir strict release suite (`0ed6a73bcb7e`: `omc` `b6ae8265fecd...`, `gate-release-strict.sh` `415cc33fdf8a...`, 1,092-file `composition_manifest_sha256` `2c9f63c61ae0...`) | Offline host + native Apple Silicon + native x86-64 CI + `qemu-x86_64` + `node` | `HOST_VERIFIED` | `verify-compiler.sh` `14/14` (`GATE_UNI_M7` `30/30`, `GATE_UNI_M8` `27/27`, Stage 14 `74/74`, `--full-seed` `76/76`, `34` apps, `30` neg controls, `47/47` strict-gate mutants), 11-way identical `SEMANTIC_ID`, 6-variant all-pairs ordered-cast signed/unsigned differential CUDA `__global__` (`54/54` UNCOL mutants, `24/24` meta), 408B cold-seed fixpoint (`7,285,292` B / `6.95 MiB` `omc` in `2,800 ms` / `2.80 s`), native Apple Silicon (`NATIVE_MACOS_FIXPOINT=BIT_EXACT` + `GATE-MACOS-LIB PASS 18/18`), native x86-64 GitLab runner (`linux-x86_64-seed-verify` `ALL_X86_64_SEED_VERIFY_PASS` `27/27` + `crucible_x86_64 3/3 + 7/7`), AIEN Crucible 64 MiB `min 138.96 ms` on `--gb10` / `139.08 ms` on `verify-compiler.sh` vs `HISTORY.tsv` `139.29 ms` (`omega-mv`), `49/49` `gpu/spark/` + `seed/uncol/` `omega-inspector --strict` CLEAN |
| Factory unpatched ACPI IORT VFIO device bind (`000f:01:00.0`, `RMR_NODE idx=50`) | NVIDIA GB10 Mode B (stock IORT) | `BLOCKED_HARDWARE` | Stock `remap_permitted=0` triggers Linux `require_direct=1`; resolved in-memory via early-initrd `iort_patch.om` with no UEFI/SPI writes |
| NVIDIA B300 (`sm_103`), AMD KFD (`gfx942`), Intel Arc/Panther Lake (`Xe2`/`Xe3`), and Khronos SPIR-V on Spark host | Offline `sm_103` / `amd-kfd` / `intel-xe` / `spirv` | `BLOCKED_HARDWARE` | Offline `HOST_VERIFIED` (`47/47` `sm_103` kernels, `94/94` Intel Xe corpus + `62/62` `iga64` parity + `Evidentia OMEV02` replay, `amd-kfd-launch`/`intel-xe-launch`/`intel-xe3-launch`/`spirv-val`/`spirv-run` verified); physical non-NVIDIA silicon absent on Spark host (`multi-vendor-qual` exits `3`) |
| Direct VFIO BAR0 Doorbell Reflex & Sparse `OMMA.SF.SP.168128` Tensor Loop (`256` reflex ticks + VFIO holder `1000.19 TF OMMA` + `kid=42` `984.72 TFLOP/s` sparse tensor loop inside 8 GiB aperture, 64 GiB 5-level GMMU, historical `2026-11-29` & `2026-12-06` receipts) | NVIDIA GB10 Mode B (initrd IORT) | `MICROKERNEL_SASS_PASS` | `workload_kind=vfio_bar0_doorbell_reflex_and_omma_sp1p`, `payload_bytes=256`, `p50_ns=9376`, holder `1000.19 TF OMMA`, `kid=42` `984.72 TFLOP/s` peak, `XID_DELTA=0` (`vfio_compute_v6.om` validates hardware `OFF_FAULT == 0` fail-closed) |
| Final Round 13 `examples/spark/01_vecadd_spark --run` (single-file `driver spark`, `512` B SM121 vecadd; Final Round 13 `0ed6a73bcb7e` `--gb10` `82/82` window `20261226T023738Z-07576e` + Wave 1 `b1ea7ded4d4f` timing) | NVIDIA GB10 Mode A (Final Round 13 `0ed6a73bcb7e`) | `MICROKERNEL_SASS_PASS` | `workload_kind=vecadd_u32_4096`, `payload_bytes=512`, `n=4096`, `mismatch=0`, Wave 1 compile `4.24 ms`, wall `207.17 ms`, Final Round 13 `crucible_ms=138.96`, monotonic `dmesg` `XID_DELTA=0` |
| Final Round 13 `examples/spark/02_tile_mxfp4_spark --run` (`driver spark` + `kernel` `mxfp4_moe_gemm`, `4,096` tiles; Final Round 13 `0ed6a73bcb7e` `--gb10` `82/82` window `20261226T023738Z-07576e` + Wave 1 `b1ea7ded4d4f` timing) | NVIDIA GB10 Mode A (Final Round 13 `0ed6a73bcb7e`) | `FULL_WORKLOAD_GPU_PASS` | `workload_kind=gemm`, `payload_bytes=409600`, `gemm_shape=4096x2x16_mxfp4_moe`, `0`-ULP oracle parity, Wave 1 compile `11.21 ms`, wall `291.13 ms`, Final Round 13 `crucible_ms=138.96`, monotonic `dmesg` `XID_DELTA=0` |
| Final Round 13 `examples/spark/03_bf16_hmma_spark --run` (`driver spark` + `HMMA.16816.F32.BF16` GEMM; Final Round 13 `0ed6a73bcb7e` `--gb10` `82/82` window `20261226T023738Z-07576e` + Wave 1 `b1ea7ded4d4f` timing) | NVIDIA GB10 Mode A (Final Round 13 `0ed6a73bcb7e`) | `FULL_WORKLOAD_GPU_PASS` | `workload_kind=gemm`, `payload_bytes=11264`, `gemm_shape=64x32x16`, `checked=2048`, `mismatch=0`, Wave 1 compile `4.61 ms`, wall `265.43 ms`, Final Round 13 `crucible_ms=138.96`, monotonic `dmesg` `XID_DELTA=0` |
| Historical Qwen4-35B-A3B Full 40-Layer Dense NVFP4 Transformer Inference (`.omnv4` slab cache, `2026-12-06` receipt) | NVIDIA GB10 Mode B (Direct VFIO + GMMU) | `FULL_WORKLOAD_GPU_PASS` | `workload_kind=transformer`, `payload_bytes=29539631104`, `layers=40`, `model=qwen4-35b-a3b-nvfp4`, `103.18 tok/s` B=8, `26.50 tok/s` B=1, back-to-back 64-tok greedy bit-exact parity (`Pass A == Pass B`), `XID_DELTA=0` |
| Historical NVIDIA H200 SXM (`sm_90`, `Qwen/Qwen3.8-27B-FP8`, `47/47` SM90 Tile kernels, `2026-12-16`) | Historical cloud receipt (`droplet=630700093`, `omega-mv`) | `FULL_WORKLOAD_GPU_PASS` | `workload_kind=decode`, `payload_bytes=27520000000`, `layers=64`, `tokens=256`, `model=Qwen/Qwen3.8-27B-FP8`, `105.458 tok/s`, `EXACT` / `EXACT_256`, `12.76 s` cold start, `XID_DELTA=0` |
| Historical AMD Instinct MI325X 256GB (`gfx942`, `/dev/kfd` HSA AQL, `Qwen/Qwen3.8-27B-FP8`, `2026-12-13`) | Historical cloud receipt (`droplet=629355445` / `629359303`, `omega-mv`) | `FULL_WORKLOAD_GPU_PASS` | `workload_kind=transformer`, `payload_bytes=28991029248`, `layers=64`, `model=Qwen/Qwen3.8-27B-FP8`, `108.426 tok/s`, `EXACT` / `EXACT_256`, `7.15 s` cold start, `1.01 MB` static ELF, `AMD_RAS_DELTA=0`, `XID_DELTA=0` |

## Quick Install (`v2.0.0`)

Pick your platform, verify the SHA-256 checksum, and put `omc` on your `PATH`.

### Linux AArch64 (NVIDIA DGX Spark, Raspberry Pi 5, ARM64 servers)

```sh
curl -fsSLO https://github.com/drakestapleton/omega-compiler/releases/download/v2.0.0/omega-compiler-2.0.0-linux-aarch64.tar.gz
curl -fsSLO https://github.com/drakestapleton/omega-compiler/releases/download/v2.0.0/SHA256SUMS.txt
sha256sum --ignore-missing -c SHA256SUMS.txt
tar -xzf omega-compiler-2.0.0-linux-aarch64.tar.gz
cd omega-compiler-2.0.0-linux-aarch64
./omc --gpu-doctor
```

### Linux x86-64 (also Windows WSL 2)

```sh
curl -fsSLO https://github.com/drakestapleton/omega-compiler/releases/download/v2.0.0/omega-compiler-2.0.0-linux-x86_64.tar.gz
curl -fsSLO https://github.com/drakestapleton/omega-compiler/releases/download/v2.0.0/SHA256SUMS.txt
sha256sum --ignore-missing -c SHA256SUMS.txt
tar -xzf omega-compiler-2.0.0-linux-x86_64.tar.gz
cd omega-compiler-2.0.0-linux-x86_64
./omc --gpu-doctor
```

### Apple Silicon macOS (arm64)

```sh
curl -fsSLO https://github.com/drakestapleton/omega-compiler/releases/download/v2.0.0/omega-compiler-2.0.0-macos-arm64.tar.gz
curl -fsSLO https://github.com/drakestapleton/omega-compiler/releases/download/v2.0.0/SHA256SUMS.txt
shasum -a 256 --ignore-missing -c SHA256SUMS.txt
tar -xzf omega-compiler-2.0.0-macos-arm64.tar.gz
cd omega-compiler-2.0.0-macos-arm64
./omc --gpu-doctor
```

### Cold-bootstrap source tarball only

Inspect and build from the 408-byte `seed0.hex` without cloning git:

```sh
curl -fsSLO https://github.com/drakestapleton/omega-compiler/releases/download/v2.0.0/omega-seed-2.0.0.tar.gz
tar -xzf omega-seed-2.0.0.tar.gz
cd omega-compiler-2.0.0
sh seed/omega-from-seed.sh
```

## Runnable Examples (`examples/spark/` & `examples/uncol/`, Source Checkout)

```sh
# Run from an omega-compiler source checkout or unpacked omega-seed-2.0.0 directory
# (optionally set OMC=/path/to/omega-compiler-2.0.0-<platform>/omc from a prebuilt release tarball)
case "$(uname -s):$(uname -m)" in
  Linux:aarch64) OMC="${OMC:-./seed/out/omc}"; HOST_TARGET="a64linux" ;;
  Linux:x86_64)  OMC="${OMC:-./seed/out/omc-x86_64}"; HOST_TARGET="x86linux" ;;
  Darwin:arm64)  OMC="${OMC:-./seed/out/omc-macos}"; HOST_TARGET="a64macos" ;;
  *) echo "Unsupported host: $(uname -s):$(uname -m)" >&2; exit 1 ;;
esac

# Linux hosts: single-file Spark GPU examples (--host-only offline; --run live on DGX Spark GB10)
if [ "$HOST_TARGET" != "a64macos" ]; then
  "$OMC" --target "$HOST_TARGET" --out /tmp/ex01 < examples/spark/01_vecadd_spark.om && chmod +x /tmp/ex01 && /tmp/ex01 --host-only
  "$OMC" --target "$HOST_TARGET" --out /tmp/ex02 < examples/spark/02_tile_mxfp4_spark.om && chmod +x /tmp/ex02 && /tmp/ex02 --host-only
  "$OMC" --target "$HOST_TARGET" --out /tmp/ex03 < examples/spark/03_bf16_hmma_spark.om && chmod +x /tmp/ex03 && /tmp/ex03 --host-only
fi

# All 3 host OS/ISAs: built-in SM121 emit, disassembler (--pairs), ELF64 cubin packing, UNCOL SEMANTIC_ID & Evidentia .evp
sh examples/spark/04_disasm_and_cubin.sh "$OMC"
"$OMC" --mode python --sem-id < examples/uncol/mix.py
"$OMC" --lang-spec examples/uncol/swift.lang.tsv --sem-id < examples/uncol/mix.swift
"$OMC" --mode cuda --target sm121 --cubin --out /tmp/vecadd.cubin < examples/uncol/vecadd.cu
"$OMC" --mode lean --emit-evp --out /tmp/ident.evp < examples/uncol/ident.lean
```

## Cold Bootstrap From the Minimal Seed

On Linux AArch64 or Linux x86-64, `sh seed/omega-from-seed.sh` walks the entire cold-start chain using only POSIX `sh` and `printf` (`seed/rung0/load0.sh`):

- **Linux AArch64** (`seed/rung0/seed0.hex`, 408 bytes) -> `hex1` (776 B) -> `asm2` (2,464 B) -> `om4` (16,200 B) -> `omc` bit-exact fixpoint -> unified `seed/out/omc` (monorepo reference `7,285,292` B, `2,800 ms` / `2.80 s`)
- **Linux x86-64** (`seed/substrate/m2_multi_isa/seed0_x86_64.hex`, 328 bytes) -> `hex1_x86_64` (888 B) -> `asm2_x86_64` (2,134 B) -> `om4_x86_64` (15,950 B) -> `stage2 == stage3` fixpoint -> unified `uni_stage1 == uni_stage2` fixpoint -> `seed/out/omc-x86_64` (monorepo reference `8,507,035` B)

To build and cross-compile all three host binaries (`seed/out/omc`, `seed/out/omc-x86_64`, and `seed/out/omc-macos`) from either Linux host:

```sh
sh seed/build-hosts.sh
```

## Docs and Related Links

| Resource | Purpose |
|---|---|
| [docs/SPARK-GPU-DRIVER.md](docs/SPARK-GPU-DRIVER.md) | 6-stage DGX Spark Blackwell GPU driver & Realized UNCOL architecture guide |
| [gpu/spark/vfio/README.md](gpu/spark/vfio/README.md) | Direct VFIO / ARM SMMUv3 / GSP-RM driver suite |
| [gpu/spark/LEGAL.md](gpu/spark/LEGAL.md) | Clean-room provenance, firmware policy, and trademark notice |
| [docs/one_layer/OMEGESE.md](docs/one_layer/OMEGESE.md) | Language specification |
| [docs/PROMPT-KIT.md](docs/PROMPT-KIT.md) | Concise coding-agent guide and idioms |
| [drakestapleton/omega-mv](https://github.com/drakestapleton/omega-mv) | Full Sovereign Intelligence monorepo, GPU stack, proofs, and immutable evidence |

Seeded from `drakestapleton/omega-mv` tag `v2.0.0` (commit `0000000000000000000000000000000000000000`). Historical pin tables under `seed/challenge/expected*.txt` retain the original monorepo digests for reference. GitHub Release `SHA256SUMS.txt` provides checksums for the four compressed release archives (`omega-compiler-2.0.0-linux-aarch64.tar.gz`, `omega-compiler-2.0.0-linux-x86_64.tar.gz`, `omega-compiler-2.0.0-macos-arm64.tar.gz`, and `omega-seed-2.0.0.tar.gz`); because this standalone distribution normalizes source SPDX headers to `MIT`, the emitted MIT compiler binaries carry their own digests in `seed/out/{omc,omc-macos,omc-x86_64}.sha256` rather than the monorepo reference digests listed above.

## License

MIT License. See [LICENSE](LICENSE). Seven embedded units under `core/physis/` retain their original `Apache-2.0 WITH LLVM-exception` SPDX headers. See [gpu/spark/LEGAL.md](gpu/spark/LEGAL.md) for clean-room provenance and vendor trademark non-affiliation notice.
````
