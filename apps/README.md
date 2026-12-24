<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# apps: Interplane Forge, sites, Hop and publishing tools of Sovereign Intelligence (SI)

![1536x1024 Ultra-HD alpenglow sunrise over Torres del Paine mirrored in a glacial lake, rendered natively on NVIDIA Blackwell GB10 by apps/omega-diffusion (365 KB Pure-Omega static ELF64).](omega-diffusion/img/awe-patagonia-1536x1024.jpg)

| Himalayan Snow Leopard (`1536x1024`) | Icelandic Sea Captain (`1024x1536`) | Hummingbird Macro (`1536x1024`) |
| :---: | :---: | :---: |
| ![1536x1024 backlit Himalayan snow leopard rendered natively on GB10.](omega-diffusion/img/awe-snow-leopard-1536x1024.jpg) | ![1024x1536 editorial portrait of an Icelandic sea captain rendered natively on GB10.](omega-diffusion/img/awe-captain-1024x1536.jpg) | ![1536x1024 high-speed macro hummingbird beside a dew-covered orchid rendered natively on GB10.](omega-diffusion/img/awe-hummingbird-1536x1024.jpg) |

> Featured flagship app: [**`apps/omega-diffusion/`**](omega-diffusion/README.md): 100% Pure-Omega SDXL image diffusion engine (`337 KB` Grace/x86-64 CPU worker + `365 KB` native NVIDIA Blackwell GB10 SM121 worker: `1.62 s` `512x512` SDXL Turbo, `4.17 s` `768x768` `omega_hires`, seamless untiled `1536x1024` / `1024x1536` 1.57 MP `omega_ultra` at `87.81%` mean GPU utilization, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=sdxl-ultra-hd-transformer-decode`, `layers=2406`, `payload_bytes=6671227648`, `oMGa --verify PASS`, `XID_DELTA=0`; see [`apps/omega-diffusion/README.md`](omega-diffusion/README.md) for full silicon receipts).

Mirrors [gpu/README.md](../gpu/README.md) for the user-facing applications, sites and publishing layer (`interplane-forge`, `aienos.com`, `interplane.io`, `hop`, `omtex`, plus pure-Omega conversions of `omega-projects`, `aien-edge`, `readings-window`, and `aien-translate`, and native Pure-Omega flagship apps including `apps/omega-diffusion/`).

Everything under `apps/` is pure seeded Omega (`.om`) built by `omega-mv`'s own `seed/out/omc`, plus provenance records (`apps/import/`) and tables listing what compiles and what remains non-Omega upstream (`apps/NOT-YET-OMEGA.tsv`). **Only pure Omega lives here.**

## Layout

| Path | Upstream repo | Canonical head | `.om` files | Imported commits | Non-`.om` upstream |
| --- | --- | --- | ---: | ---: | ---: |
| `apps/interplane-forge/` | `interplane-forge` (`interplane:interplane-forge`) | `3df50b9554ac` | 158 | 241 | 413 |
| `apps/aienos-site/` | `aienos.com` (`rad:z3iwnx2pktbGhnfBpJSsaFcTmKgHU`) | `fd9dd20cde24` | 200 | 223 | 1277 |
| `apps/interplane-site/` | `interplane.io` (`rad:z399yKvnXcBQNkKoq86iBDgTvQ5QV`) | `4573e1d996e0` | 4 | 27 | 140 |
| `apps/hop/` | `hop` (`interplane:hop`) | `59208f4d3b4a` | 28 | 38 | 129 |
| `apps/omtex/` | `omtex` (`rad:zcBSb6QfXYD2tVRHF6GmXBALFx66`) | `6f01dcf896a3` | 5 | 1 | 17 |
| `apps/omega-projects/` | `omega-projects` (`rad:z4Yun5Auii2oWtmDnHrm2V4wcZkhU`) | `e97e46efbb7b` | 3 | converted | 13 |
| `apps/edge/` | `aien-edge` (`rad:z2Ajufz3KS3GompMJ2SJmAz8mRnk6`) | `8ad4253d8855` | 3 | converted | 20 |
| `apps/readings-window/` | `readings-window` (`rad:z2Jhza2V51dFcMFUhNiFcXHpE5Ewy`) | `1f2f34702c2a` | 3 | converted | 22 |
| `apps/translate/` | `aien-translate` (`rad:z49FTK9M33MFjenns3vqDqqN66zj7`) | `cfcd35fbd150` | 3 | converted | 33 |

Total in `apps/`: **407 `.om` files** imported/converted across upstream SI apps, plus native pure-Omega additions across `apps/core/`, `apps/site_builder/`, `apps/lean-opt/`, `apps/om-agent-check/`, `apps/om-codemode/`, `apps/om-mod/`, `apps/om-route/`, `apps/omega-ca/`, `apps/omega-chrono/`, `apps/omega-fhe/`, `apps/omega-flow/`, `apps/omega-hive-feed/`, `apps/omega-mesh/`, `apps/omega-metabd/`, `apps/omega-mindmesh/`, `apps/omega-morph/`, `apps/omega-playground/`, `apps/omega-sat/`, `apps/omega-strand-hub/`, `apps/omega-symbiote/`, `apps/omega-vsa/`, `apps/omega-wattd/`, `apps/omega-zk/`, and `apps/si2-live/` (**485 `.om` files** total on disk; **140** units in `apps/units.tsv`, gated by `apps/units-gate.om`; non-`.om` upstream files for the imported repos are listed in [`apps/NOT-YET-OMEGA.tsv`](NOT-YET-OMEGA.tsv)).

## One compiler

Every unit in [`apps/units.tsv`](units.tsv) is built by `seed/out/omc`, and [`apps/units-gate.om`](units-gate.om) refuses any compiler whose SHA-256 differs from `seed/out/omc.sha256` (exit 69).

## Gate

Build and run `apps/units-gate.om` (`OMEGA-APPS-UNITS`) from the repository root:

```sh
{ printf 'om2\n'; cat seed/ng/sha256.om apps/units-gate.om; } | seed/out/omc > apps-units-gate
chmod +x apps-units-gate
./apps-units-gate seed/out/omc /tmp/apps-units-gate-scratch
```

Wiring `OMEGA-APPS-UNITS` into `tests/gates/` is a separate operator-gated change (`AGENTS.md`). Deterministic host compilation proves reproducible building with `seed/out/omc`; it is never hardware, QEMU, or deployment qualification.
