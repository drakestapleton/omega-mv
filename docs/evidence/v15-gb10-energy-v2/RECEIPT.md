<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
# Live GB10 Energy-v2 Receipt: Omega v1.5.0 q36-serve (Qwen3.6-35B-A3B FP8)

**What this unlocks for you:** Freshly rebuilt from the consolidated v1.5.0 monorepo on `seed/out/omc`, Pure Seeded Omega `q36-serve` compiles bit-for-bit identical (`sha256=396cff6e9e39bb1417a37e7302f56717c802126c51b0ebc5cc94a95bc70e0930`, `1,515,784` bytes) to the pinned `omega-1.4` binary and passed live GB10 `energy-v2` Trial 1 with `10/10` exact grounded answers, `10/10` cache-OFF proofs, `18.517 s` steady batch time, and **`99.271 J/ans` GPU board energy** with `XID_DELTA=0`.

## Hardware, Scope & Honest Measurement Boundaries

- **Host & silicon:** NVIDIA DGX Spark GB10 (48 SM121 SMs, unified 128 GiB host memory), exclusive GPU `~/handoffs/BOARD.md` `CLAIM` / `RELEASE` window.
- **Verdict & Scope:** `FULL_WORKLOAD_GPU_PASS`
- **Workload:** `workload_kind=transformer`, `model=Qwen3.6-35B-A3B-FP8`, `layers=40`, `gemm_shape=9600x4096`, `payload_bytes=37463662160` (34.89 GiB safetensors weights), `mode=long`, `max_tokens=256`, `context_len=131072`.
- **XID Telemetry:** `XID_DELTA=0` (fail-closed `sudo -n dmesg`, `dmesg_lines=1916`, `xid0=1687`, `xid1=1687`).
- **Pre-run Gate:** `sh bench/energy_h2h/verify.sh` -> `ENERGY_H2H_VERIFY PASS` (8/8 binaries compiled on `seed/out/omc`, 18/18 hostile reducer modes rejected, loopback SSE + comparator E2E PASS).
- **Shared-CPU Caveat (Honest Accounting):** Live Trial 1 and Trial 2 executed on an exclusively claimed GB10 GPU while parallel Wave E CPU compiles ran on Spark host cores, elevating host UPS idle baseline to `210.5 W` pre / `220.0 W` post (vs `172.4 W` quiet-machine baseline in `spark-gb10-energy-v2-20261222`). Trial 1 passed all checks (`reducer_status=VALID`, `565.794 J/ans` gross wall, `167.215 J/ans` incremental wall, **`99.271 J/ans` GPU board**). Trial 2 completed all 12 GPU requests (`19.062 s` steady batch, `10/10` grounded, `XID_DELTA=0`) and was honestly marked `reducer_status=INVALID` (`TRIAL_SCHEMA_OR_TIMING`) because `energy_sense --post-window` refused to sign an idle post-window when concurrent CPU load reached `11.59`. Consequently, the live shared-CPU run has `1/3` valid wall-power trials (fail-closed `energy_compare` rejects the 1-trial manifest with `rc=1`), and quiet-machine 3-trial wall-power comparisons inherit bit-identical `q36-serve` (`sha256=396cff6e9e39bb1417a37e7302f56717c802126c51b0ebc5cc94a95bc70e0930`) from `docs/evidence/spark-gb10-energy-v2-20261222/`.

## Live Trial Summary & Pinned Pairwise Comparator Replay

| Trial / Comparison | Status / Verdict | Steady Batch (s) | Gross Wall (J/ans) | GPU Board (J/ans) | Grounded / Cache-OFF |
|---|---|---:|---:|---:|---|
| Live v1.5.0 Trial 1 (shared-CPU wall, exclusive GPU) | `reducer_status=VALID` | `18.517` | `565.794` (`[547.277, 584.311]`) | **`99.271`** | `10/10`, `10/10` |
| Live v1.5.0 Trial 2 (post-window CPU load `11.59`) | `reducer_status=INVALID` | `19.062` | rejected (`TRIAL_SCHEMA_OR_TIMING`) | n/a | `10/10`, `10/10` |
| Fail-closed 1-trial comparator control | `rc=1` (rejected) | n/a | n/a | n/a | negative control PASS |
| Bit-identical `omega-1.4` vs `vllm` (quiet 3-trial replay) | `CANDIDATE_SAVES_ENERGY_FULLBIN` | `17.911` | `305.167` vs `424.836` (`1.392x`) | `110.822` vs `123.701` | `3/3 VALID` |
| Bit-identical `omega-1.4` vs `sglang` (quiet 3-trial replay) | `INCONCLUSIVE_OVERLAP` | `17.911` | `305.167` vs `337.068` (`1.104x`) | `110.822` vs `100.335` | `3/3 VALID` |

## Reproduction

```sh
sha256sum -c docs/evidence/v15-gb10-energy-v2/SHA256SUMS.txt
timeout 120 sh bench/energy_h2h/verify.sh
```
