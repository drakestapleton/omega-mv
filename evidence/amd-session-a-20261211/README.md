# AMD MI300X Session A Qualification Receipt (`2026-12-11`)

Single-pass execution of `gpu/amd/session-a/` (`amd-session-a-bundle.tar.gz`, SHA-256 `e175b041a72e07e30c68db15487719cc0aa0467a0b53398c50d2153fd958d33c`) built from `omega-mv` commit `cec030324bd1f80d7f51033680fe08c562af3bea` with pinned `seed/out/omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`).

- **Hardware:** `AMD Instinct MI300X VF` (`gfx942:sramecc+:xnack-`, PCI `0000:8b:00.0`, `KFD_ID=37820`, `NODE_ID=3`, `render_minor=136`) on `Intel(R) Xeon(R) Platinum 8568Y+` (`x86_64`, `Linux 6.12.48+deb13-amd64`, ROCm `10.2.0`, `amdgpu` `6.14.14`).
- **Session:** `jupyter-user-261211094854-b901bee5` (`2026-12-11T09:50:17Z`).
- **Sealed archive:** `amd-session-a-results.tar.gz` (`4,605` bytes, SHA-256 `5e74f39a7087cd952904c4542cb47c6b471c3ea262494a6598dc9ef9d407b756`; all 16 raw files verified against `results/SHA256SUMS`).

## Stage Results

| Stage | Binary / Artifact | Verdict | Recorded Evidence |
|---|---|---|---|
| **0. Bundle Integrity** | `SHA256SUMS` (49 files) | **`PASS`** | `STAGE0_SHA256SUMS=PASS` |
| **1. One-Time Discovery (`DRA-523`)** | `launch-e2-x86` (`1f263fa2…`) `discover` | **`PASS`** | Selected `node=3 gpu_id=37820 render_minor=136` (`results/discover.stdout`) |
| **2a. Physical `x86-64` CPU Qual** | `x86linux_qual` | **`PHYSICAL_X86_64 PASS`** | `EXEC_CLASS=PHYSICAL_X86_64`, `checks=12`, `traps=4/4`, `RECEIPT_SHA256=c90bdf88…` (`results/x86linux_qual.stdout`) |
| **2b. Container PCI Discovery** | `non_nvidia_qual` | **`EXIT 3` (honest container boundary)** | `DEV_KFD=present`, `DEV_DRI_RENDERD128=present`, `GPU_AMD_PCI count=0` (container hides `/sys/bus/pci/devices`; `results/non_nvidia_qual.stdout`) |
| **2c. HSACO Loader Check** | `targets load AMDGPU_HSACO` (5 objects) | **`PASS`** | `vadd`, `fp8gemv_stream`, `rmsnorm5120` v2, `gdnstate_step` v2, `fp8gemv_b128f` v2b2 (`results/targets-load.stdout`) |
| **3. Pin-to-Node Controls & Live `vadd` (`DRA-523`)** | `launch-e2-x86` (`1f263fa2…`) | **`HARDWARE_PASS`** | `node-unset` / `node-bad` / `node-empty` each refused `rc=66` before `/dev/kfd`; pinned `OMEGA_KFD_NODE=3` opened **only** node 3 (zero `EPERM` reads of other nodes), dispatched `vadd.hsaco` in `35,148 ns`, `OMEGA vadd=PASS count=256` (`results/ctl-vadd-live.stdout`) |
| **4. `fp8gemv_stream` First-Contact Silicon Check** | `fp8gemv_stream.hsaco` (`65c8accf…`) | **`FAIL` (caught before timing)** | CPU reference `fp8gemv check pass` + `plain ref pass`; on live MI300X `time_fp8gemv` exited `1` before timing: `FAIL M 4096 K 4096 swizzle 0 row 0 got 461ac4c0 plain 45b2e366 bound 42b5a333` (`results/fp8gemv_bench.stdout`) — missing CDNA3 VALU-to-DPP 2-wait-state (`s_nop 1`) hazards in `reduce:` |
| **5. E2 `plan3` vs. Baseline Full Model** | `launch-e2-x86 plan3` | **`NOT_RUN`** | Halted at Stage 4 fail-closed correctness gate (`AMDSERVE_PLAN` not staged in this pass) |

## Scope Boundaries

- `launch-e2-x86` (`1f263fa2…`) is now **silicon-verified for single-node pinned `vadd` dispatch and pre-`/dev/kfd` refusal controls on MI300X**; full 27B `plan3` E2 execution remains `NOT_RUN` (so `gpu/amd/card.tsv` remains pinned to the `2026-12-09` baseline `4e5aeb0a…`).
- `fp8gemv_stream.hsaco` is **NOT qualified on MI300X**: the fail-closed CPU-reference check inside `time_fp8gemv` caught a live silicon hazard before reporting any GB/s figure.
