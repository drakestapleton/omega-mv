<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# gpu/amd: the AMD gfx942 back end

Seeded Omega that targets the AMD Instinct MI300X (gfx942) through the Linux KFD interface, without
ROCr or HIP in the production path.

| Path | What it is |
| --- | --- |
| `gfx942/hsaco.om` | Standalone CLI that writes HSA code objects (ELF, code object v5) from declarative kernel tables (`gfx942/*.isa`). |
| `gfx942/hsaco_lib.om` | In-memory Pure OM-2 HSA v5 code-object writer library (`hs_*`, zero `memfd`/seekable fd) embedded in Rung-6 unified `seed/out/omc` (`target gfx942` / `--target gfx942` / `amd-gfx942`, `docs/evidence/omc-uni-m5-20261218/RECEIPT.md`). |
| `gfx942/*.isa` | The kernel tables: instruction words and kernel metadata, read by `hsaco.om`. Data, not code. |
| `gfx942/exec/` | A host executor for the gfx942 instructions the kernels use (`fp.om`, `fma.om`, `main.om`), so kernels can be checked on a CPU. |
| `gfx942/rope.om` | Rotary position tables for the Qwen3.8-27B configuration: one u32 position in, 32 cos and 32 sin binary32 words out. |
| `kfd/` | KFD ioctl requests, AQL dispatch packets, kernel arguments, records and the queue ring, with a shared CLI (`kfd/cli.om`); `kfd/requests.tsv` is the request table they read. |
| `kfd/launch/` | The direct-KFD launcher (`omega-launch`); its x86-64 build ran Qwen3.8-27B-FP8 on an MI300X (`2026-12-09`). |
| `kfd/launch-e2/` | Candidate pin-to-node (`OMEGA_KFD_NODE`, `discover`) + staged E2 (`plan2`/`plan3*`) launcher with 10 s alarm diagnostics. |
| `kfd/launch-moe/` | M11 MoE launcher variant adding `OMPLAN04` (`planv4`, 120-byte header + piece table check) and a 1 MiB `chunk` buffer for `gpu/m11/` (`gpu/m11/gate.sh`, `gpu/m11/pack-m11.sh`). |
| `gfx942/e2/` | The three E2 optimized `gfx942` `.isa` tables (`rmsnorm5120`, `gdnstate_step`, `fp8gemv_b128f`) and `card-e2.tsv`. |
| `gfx942/e4/` | E4 `.s`/`.hdr`/`.isa` kernels (9 total: `attn256_causal_chunk`, `attn256_prep_chunk`, `bf16gemv_k5120_e4`, `fp8gemv_b128f_k5120_e4`, `fp8gemv_b128f_k6144_e4`, `fp8gemv_b128f_k17408_e4`, `fp8gemv_gate_up_silu_k5120_e4`, `gdnconv4_chunk`, `gdnstate_chunk`) and offline `build.sh`. |
| `serve/omega_serve_amd.om` | Pure seeded `OM-2` static x86-64 OpenAI HTTP/SSE server (`GET /health`, `GET /v1/models`, `POST /v1/chat/completions`, 4-slot `503 server_busy`). |
| `session-e/` | Session E packager (`pack.sh`) and runner (`run-session-e.sh`) for MI300X + MI325X E4v2 benchmarks and live `omega-serve-amd`. |
| `e2/gate.om` | Seeded Omega host gate (`tests/gates/run.sh gpu-amd-e2`) for `launch-e2` and the three E2 kernels (`hardware=NOT_RUN`). |
| `plan-gen/` | Pure-Omega `safetensors` → `OMPLAN01` plan generator (`emit_plan.om`, DRA-601) and host gate (`tests/gates/run.sh gpu-amd-plangen`). |
| `session-a/` | Self-contained x86-64 MI300X Session A bundle packager (`pack.sh`) and single-pass runner (`run-session-a.sh`); `2026-12-11` MI300X receipt in `evidence/amd-session-a-20261211/`. |
| `tests/amd-exec/*-probe.om` | Probe programs for the executor (semantics, rows, FMA, transcendental, rope frequencies). |
| `bench/barrier/` | Host bench for a persistent grid barrier against AQL dispatch. No packet is submitted. `bench/barrier/README.md`. |
| `gate.om`, `card.tsv` | The gate and the receipt-recorded bytes it checks. |
| `import/` | How this came from CUDApp. |

This code came from CUDApp main `dc536882c06a692991be97dc65cd2d037d82b129` with the history of these
files (`import/filter-repo-command.txt`). Old paths: `backend/amd/` became `gpu/amd/`, `backend/targets.om`
became `gpu/targets.om`, `tests/amd-exec/*-probe.om` became `gpu/amd/tests/amd-exec/`.

## The gate

```
tests/gates/run.sh gpu-amd
```

That builds `gpu/amd/gate.om` (with `seed/ng/sha256.om`) using `seed/out/omc` and runs it. The gate,
in Omega:

1. refuses any compiler whose sha256 is not the one in `seed/out/omc.sha256` (exit 69, nothing built);
2. builds every unit (the writer, the loader table, the executor, rope, the four KFD units, the launcher
   for AArch64 and x86-64, the five probes) twice and requires exit 0, empty stderr and identical bytes;
3. checks the bytes in `card.tsv` against the sha256 their receipts record: the 18 model kernel objects,
   `vadd.hsaco` and the x86-64 launcher, which ran on the MI300X, and the AArch64 launcher, a host-built
   reference that never ran on the card (printed as `reference`); each object must also pass
   `targets load AMDGPU_HSACO FILE gfx942`;
4. runs three controls that must be caught: a compiler one byte longer, a kernel table with one
   descriptor word changed, a missing table.

It ends with `OMEGA-GPU-AMD PASS ... hardware=NOT_RUN`. It opens no device.

## What ran on hardware

The current pinned-compiler MI300X receipt lives in this repository at
`evidence/amd-qwen38-native-20261209/` (Qwen3.8-27B-FP8 through the direct-KFD launcher `launch-x86`
`4e5aeb0a…` built by `seed/out/omc` `6ac2b1e7…` on an x86-64 host; `coding24` 24/24 + `lighthouse-five`
256/256 HIP-matched IDs, 27.097 ms/tok median decode). The earlier historical receipt stays in CUDApp at
`evidence/amd-qwen38-native-refusal-20261113/` (Zenodo `10.5281/zenodo.24237047`); `vadd.hsaco` and all 18
model kernel objects are byte-identical across both receipts. Those results carry over to this code only
through byte identity, which `gpu/amd/gate.om` checks for each row of `card.tsv`.

Subsequent 2026-12-11 MI300X receipts in this repository:
- `evidence/amd-session-a-20261211/`: `OMEGA-X86LINUX-QUAL v1` (`PHYSICAL_X86_64 PASS`), `DRA-523` pinned `node=3` `vadd` `HARDWARE_PASS` with all 3 node-guard controls caught, and first-contact `fp8gemv_stream` silicon finding.
- `evidence/amd-session-b-20261211/`: fixed `non_nvidia_qual` (`rc=0`, `GPU_AMD_KFD_NODES count=1`), fixed `fp8gemv_stream` (`16/16 device check PASS` + full hot/cold benchmark vs `hipblasLtMatmul`), pure-Omega `emit-plan-x86` (`DRA-601`, `1.064 s` on-target plan generation), and 3x interleaved E2 `plan3` (**16.597 ms/tok** / **60.252 tok/s**) vs baseline `plan` (**27.074 ms/tok** / **36.936 tok/s**) pinned to `OMEGA_KFD_NODE=2` with zero unpinned node reads, **256/256** golden token match, and changed-weights negative control caught (`DRA-523`, `DRA-534`, `DRA-601`).
- `evidence/amd-session-c-20261211/`: 11-arm causal ablation (`26.907 -> 16.011 ms/tok` / **62.457 tok/s** on `plan3` `cap=286`, `1.681x` speedup, 256/256 golden match across all 11 arms, plus `coding24` 24/24 + control caught), `plan3t` nanosecond telemetry (`229.16 us` host publish vs `16,392.60 us` GPU completion), `plan3v` VRAM BAR token cell (`omega-vram`), and live MI300X persistent grid-barrier benchmark across 304 CUs / 8 XCDs (`12.16-13.32 us` software grid barrier vs `4.94 us` hardware AQL barrier).
- `evidence/amd-session-e-mi300x-20261212/`: 2026-12-12 DigitalOcean MI300X (`atl1`, `gpu-mi300x1-192gb`, `PIN_NODE=1`) Session E hybrid E4v2 receipt: `87.505 tok/s` median long-horizon decode (`+2.10%` over E3's `85.705 tok/s`), `90.114 tok/s` `coding24` (**24/24 EXACT**), live pure-OM `omega-serve-amd` OpenAI JSON/SSE/`503` verification, `AMD_RAS_DELTA=0`, `vLLM` H2H `NOT_RUN` (`vllm_not_preinstalled_on_image`).
- `evidence/amd-session-e-mi325x-20261212/`: 2026-12-12 DigitalOcean MI325X (`nyc2`, `gpu-mi325x1-256gb`, `PIN_NODE=1`) Session E hybrid E4v2 receipt: **`107.570 tok/s`** `coding24` (**24/24 EXACT**), **`104.361 tok/s`** median long-horizon decode (`101.034 tok/s` at `128K` context, `+2.98%` over E3's `101.343 tok/s`), live pure-OM `omega-serve-amd` OpenAI JSON/SSE/`503` verification, `AMD_RAS_DELTA=0`, `vLLM` H2H `NOT_RUN` (`vllm_not_preinstalled_on_image`).

The AArch64 launcher (`launch-a64`) has not run on an MI300X card (`hardware=NOT_RUN`).

## Historical non-Omega inventory (retired CUDApp archive)

The files of the retired CUDApp archive's AMD back end that were not Omega, and what became of each, are listed in
`NOT-YET-OMEGA.tsv`, generated by `rest/classify.om` from `rest/classes.tsv` over the archived CUDApp tree it
names (`rest/README.md` gives the command). Its class column says, for each file: (a) its behaviour is
rewritten in Omega and checked by `rest/gate.om` against tables the file recorded, (b) it remained in archived CUDApp
as an oracle or instrument, or (c) it is obsolete (the launcher's own compiler pin: under ADR 0047
Decision 4 a moved piece carries no pin of its own; the gates use `seed/out/omc.sha256`).

What `rest/gate.om` does not replay (cases that need archived CUDApp's instruments, and every hardware row) is
listed in its tables as `notrun` rows and printed as NOT_RUN.
