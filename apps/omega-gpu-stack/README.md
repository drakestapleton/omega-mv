# Omega GPU Stack

What this unlocks for you: think of a normal GPU software stack like shipping an entire machine shop (5 to 8 GB of CUDA tools, vendor math libraries, and a JVM) just to turn on a single press. Omega GPU Stack packs the same 20 core GPU checks, a live incompressible fluid demo, and an interactive image-map explorer into standalone pure-Omega binaries built straight from the seeded `omc` compiler, with zero CUDA toolkit, zero JVM, zero Python, and zero C compiler required.

Open the local showcase in your browser at `http://127.0.0.1:8088` and you can click through all 20 stack boxes, inspect each cell's source and SM121 SASS notes, run intentional mutant checks that prove the gates catch corruption, stir the Ink Fluid canvas with your mouse, and click any Image Map point to see its exact nearest neighbors.

## Quick Start

Build all seven binaries deterministically (two `seed/out/omc` passes verified to identical SHA-256 hashes, including the native Apple Silicon Mach-O binary):

```sh
sh apps/omega-gpu-stack/build.sh
```

Run the CLI stack check on CPU reference oracles (safe anywhere, no GPU opened):

```sh
apps/omega-gpu-stack/build/omega-gpu-stack check --host-only
apps/omega-gpu-stack/build/omega-gpu-stack check --host-only --mutant
```

Run the offline web showcase server on Linux AArch64 (100% local HTML/CSS/JS, zero CDNs, zero external fonts, zero trackers):

```sh
apps/omega-gpu-stack/build/omega-gpu-stack-web --port 8088 --host-only --web-dir apps/omega-gpu-stack/web
```

Run the native Apple Silicon macOS (`arm64` Mach-O) showcase server directly on a Mac with zero Spark, zero JVM, and zero CUDA:

```sh
chmod +x omega-gpu-stack-web-macos
codesign --force --sign - omega-gpu-stack-web-macos
OMEGA_PORT=8088 OMEGA_WEB_DIR=web ./omega-gpu-stack-web-macos
```

## Qualification Scope and Verified Results

Every output carries an explicit scope tag so host checks are never confused with GPU silicon runs:

| Mode Flag | Scope Label | Meaning |
| --- | --- | --- |
| `--host-only` | `HOST_ORACLE_ONLY` | Pure-Omega host reference oracles and SM121 SASS emission checks. Does not open `/dev/nvidia*`. |
| `--mutant` | `MUTANT_CONTROL` | Injects intentional corruption to verify gates turn `FAIL` red as designed. |
| `--gb10` (Linux Spark CLI) / `OMEGA_GB10=1` (macOS env) | `GB10_SILICON` | Live SM121 SASS execution through `nvrm` + `blackwell/launch.om` on Spark. On macOS or `--host-only` startup, fails closed with zero silent CPU fallback (HTTP 403 when `?gb10=1` overrides `--host-only`). |

Verified runs (Linux GB10 verified at `49deaa72f`; native macOS `arm64` Mach-O verified at `69890b15f` with Astra 6.3 review fixes applied on `droid/omega-gpu-stack`):

| Workload | Scope / Environment | Result |
| --- | --- | --- |
| 20-box stack CLI (`check --host-only`) | `HOST_ORACLE_ONLY` (Spark AArch64, `49deaa72f`) | 20/20 PASS (`rc=0`); 20/20 `--mutant` killed (`rc=1`) |
| 20-box stack CLI (`check --gb10`) | `MICROKERNEL_SASS_PASS` on GB10 (`49deaa72f`, `spark-window` `20261222T142515Z-0044a3`, `XID_DELTA=0`) | 20/20 PASS (`rc=0`, `err_ppm=0` on 17/20, `fft=3`, `graph=5`, `rand=29`, `sass_bytes` 512 to 2176 B); 20/20 `--mutant` killed (`rc=1`) |
| Ink Fluid (`ink_gate`) | `HOST_ORACLE_ONLY` (SM121 512 B hook emitted, interactive loop CPU) | PASS (divergence `0.348107 -> 0.000427`, optical-flow err `0.002489 px`, mutant caught) |
| Image Map (`galaxy_gate`) | `HOST_ORACLE_ONLY` (SM121 640 B hook emitted, interactive loop CPU) | 6/6 PASS + 4/4 mutants caught (`ortho_err 2.89e-15`, `weight_err 4.44e-16`, `attn_acc 1.0000`) |
| Native macOS server (`omega-gpu-stack-web-macos`) | `HOST_ORACLE_ONLY` (`Darwin arm64` macOS 26.6.2; links `/usr/lib/libSystem.B.dylib`) | 9/9 HTTP 200 endpoints + 404 on `/nonexistent`; `OMEGA_GB10=1` fails closed (`passed=0 failed=1`, zero silent fallback) |

Re-run live GB10 verification on DGX Spark inside an authorized lease window with `XID_DELTA=0`:

```sh
apps/omega-gpu-stack/build/omega-gpu-stack check --gb10
```

## Stack Footprint Comparison

| Property | Pure Seeded Omega | TornadoVM CUDA + JVM Reference |
| --- | --- | --- |
| Binary / Toolchain Size | Linux static native ELF64 (200 KB CLI, 316 KB web) + macOS `arm64` Mach-O (300 KB, links `/usr/lib/libSystem.B.dylib`) | 5 to 8 GB combined stack (`tornadovm-cuda-stack` setup) |
| CUDA Toolkit | 0 MB (no `nvcc`, `ptxas`, cuBLAS, cuDNN) | Required for CUDA stack |
| JVM / Python Runtime | 0 MB (no OpenJDK, no Python) | OpenJDK + TornadoVM runtime required |
| Targets | Native ARM64 GB10 + Apple Silicon Mach-O + 6 Tile IR targets | TornadoVM 8.3.1 ships x86_64/aarch64 CUDA, HIP, OpenCL, and mac-aarch64 Metal |
| Verification | 2x deterministic SHA-256 build + mutant controls | Host reference checks + `--bailout=False` |

## Endpoints Served by `omega-gpu-stack-web`

| Route | Purpose |
| --- | --- |
| `/` | Offline dark-mode showcase UI (3 tabs: The Stack 20/20, Ink Fluid, Image Map) |
| `/style.css`, `/app.js` | Offline static assets served from `--web-dir` |
| `/api/stack` | JSON snapshot of all 20 cells, status, timing, error, SM121 SASS bytes, and snippets |
| `/api/stack/run` | Re-run one cell (`?id=N`) or all 20 cells (`?id=all`), with optional `&mutant=1` or `&gb10=1` |
| `/api/ink/frame` | Live RGBA fluid frame with `X-Ink-*` divergence, motion error, and timing headers |
| `/api/ink/splat` | Inject mouse force and dye splat (`?x=&y=&dx=&dy=&mutant=`) |
| `/api/ink/text` | Stamp bitmap text into the dye field (`?t=OMEGA&clear=1`) |
| `/api/galaxy/state` | Current 2D coordinates, orthonormality, weight norm, accuracy, and separation metrics |
| `/api/galaxy/step` | Advance t-SNE force steps (`?steps=1..5&mutant=0|1&reset=0|1`) |
| `/api/galaxy/neighbors` | Exact k-NN neighbor list and weights for a clicked point (`?idx=0..N-1`) |

## License

Sovereign Resource Commons License 1.3 (LicenseRef-SRCL-1.3). See repository root `LICENSE` and `NOTICE`.
