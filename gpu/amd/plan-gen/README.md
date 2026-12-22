<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# gpu/amd/plan-gen: Pure-Omega MI300X `OMPLAN01` Plan Generator (DRA-601)

Eliminates Python, PyTorch, and the `safetensors` Python library from MI300X (`gfx942`) `Qwen3.8-27B-FP8` Level 3 plan preparation.

## Usage

```sh
# Build native AArch64 or cross-compile x86-64 static binary with pinned seed/out/omc:
seed/out/omc < gpu/amd/plan-gen/emit_plan.om > emit_plan_a64
{ printf 'target x86linux\n'; cat gpu/amd/plan-gen/emit_plan.om; } | seed/out/omc > emit_plan_x86

# Emit a 1,126-dispatch OMPLAN01 plan directly from checkpoint shards:
./emit_plan WEIGHTS_DIR OUT_PLAN CAPACITY N_GEN MODE PROMPT_CSV
# MODE: omega | controls
# CAPACITY: e.g. 131072 (general) or 286 (request-sized E2 envelope)
```

## Safetensors Validation (Fail-Closed)

Before writing any plan bytes, `emit_plan.om` validates:
- `config.json`: `hidden_size == 5120`, `head_dim == 256`, `layer_types` has 64 entries (`linear_attention` / `full_attention`).
- `model.safetensors.index.json`: `weight_map` entries filtered to language-model tensors, refusing duplicate keys (`exit 65`).
- Every shard `.safetensors` header: 8-byte little-endian header length `2 <= hlen <= file_size - 8` (overflow-safe), duplicate tensor refusal (`exit 65`), strict dtype check (`BF16`, `F8_E4M3`, `F32` only; `exit 65`), overflow-safe shape element count, `o0 <= o1 <= file_size - 8 - hlen`, and `o1 - o0 == elems * elem_bytes` (`exit 65`).
- Tensor contract: every tensor the plan consumes (`lm_head`, `embed_tokens`, norms, `A_log`, `dt_bias`, `conv1d`, `in_proj_a/b`, and each FP8 projection with its `weight_scale_inv`) must have the dtype and dims its kernel is launched with, before its buffer is registered; anything else refuses with `OMEGA-PLAN-GEN REFUSE tensor-shape` (`exit 65`). Consistent offsets alone are not enough: a BF16 `lm_head` shaped `[1,5120]` used to pass and launch `bf16gemv2` over 248,320 rows.

## Equivalence Against the Canonical `real2.plan` Oracle

Measured on DGX Spark against the pinned 68-file `Qwen3.8-27B-FP8` (`017b9c7a`) checkpoint (`cap=131072`, `30` prompt tokens, `256` generated tokens):
- **Wall time:** `0.278 s` pure Omega (`76 KB` AArch64 static ELF) vs. ~45.6 s Python/PyTorch `emit-plan.py`.
- **Total bytes:** `33,777,539 B` (`omega` mode) and `36,452,227 B` (`controls` mode), exact match to the canonical oracle.
- **Pre-data plan structure (`223,075 B`: header, 18 code objects, 1,504 buffers, prompt IDs, 1,126 dispatches, all kernargs & relocations, string pool):** **100% bit-for-bit identical** to canonical `real2.plan` (`2a292dad…`).
- **RoPE table (`33,554,432 B` = `8,388,608` float32 values):** **0/18,304 diffs** across all first `286` positions (`pos=0..285`, bit-exact for the full 30+256 lighthouse run); across all 131,072 positions, `8,388,276 / 8,388,608` (`99.9960%`) are bit-exact and the remaining `332` high-position values differ by at most `5.96e-8` (1 float32 ULP at 1.0) due to binary64 `rexp` vs. `glibc pow`.
- **Cross-ISA parity:** `emit_plan_a64` and `emit_plan_x86` (`qemu-x86_64`) produce bit-identical plans.
- **Launcher preflight:** `launch-e2-a64 plan3` accepts the generated `real2.plan` cleanly through all header, ELF, file-size, buffer, and relocation checks (`exit 77` `OMEGA device=absent errno=2` on host without `/dev/kfd`).

- **Live MI300X verification (`2026-12-11`, Session B):** [evidence/amd-session-b-20261211/README.md](../../../evidence/amd-session-b-20261211/README.md): `emit-plan-x86` emitted `real2.plan` (`33,777,539 B`) in `1.064 s` and `real2-controls.plan` (`36,452,227 B`) in `1.134 s` directly on the MI300X host; `launch-e2-x86 plan3` (`OMEGA_KFD_NODE=2`) matched all **256/256 golden token IDs** across 3 interleaved reps (**16.597 ms/tok** / **60.252 tok/s** vs baseline **27.074 ms/tok** / **36.936 tok/s**) and caught the changed-weights negative control (`STAGE5_CONTROL_CAUGHT=PASS`).

## Host Gate

```sh
bash tests/gates/run.sh gpu-amd-plangen
```

Builds `emit-plan-a64`, `emit-plan-x86`, `hsaco`, and `launch-e2-a64` twice deterministically, synthesizes a sparse 65-shard Qwen3.8-27B fixture (`< 300 KiB` disk via `ftrunc`), emits both `omega` and `controls` plans, verifies `launch-e2-a64 plan3` preflight acceptance, and runs 8 fail-closed negative controls (`hardware=NOT_RUN`).
