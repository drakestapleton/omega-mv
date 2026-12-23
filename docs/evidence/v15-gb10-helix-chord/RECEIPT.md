<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
# Live GB10 Receipt: omega-helix sp2_chord_apply (svf_head_gpu) & HTTP .omk-1024 Grammar Masks (v1.5.0)

**What this unlocks for you:** Pure Seeded Omega `ollm-gb10` now runs `.sp2` specialist chord application directly on NVIDIA DGX Spark GB10 silicon inside `svf_head_gpu` (via `ogrd_z` -> `sp2_chord_apply` -> `svf_klogit`) and enforces `.omk-1024` grammar-masked decoding over HTTP with fail-closed validation on oversized vocabularies and corrupted chords.

## Hardware, Scope & Verification Telemetry

- **Host & silicon:** NVIDIA DGX Spark GB10 (48 SM121 SMs, unified 128 GiB host memory), exclusive `~/handoffs/BOARD.md` `CLAIM` / `RELEASE` window.
- **Verdict & Scope:** `FULL_WORKLOAD_GPU_PASS`
- **Workload:** `workload_kind=transformer`, `layers=4`, `gemm_shape=128x256`, `payload_bytes=14380112` (`omk512.ck`, 14 MiB, `V=512, T=64, D=128, H=2, F=256, L=4`) and `payload_bytes=19422544` (`v2048.ck`, 19 MiB, `V=2048, T=64, D=128, H=2, F=256, L=4`).
- **XID Telemetry:** `XID_DELTA=0` (fail-closed `sudo -n dmesg`, `dmesg_lines=1916`, `xid0=1687`, `xid1=1687`).
- **Binary:** `ollm-gb10` (`1,719,024` bytes, compiled via `seed/out/omc`, `sha256=7be8f457d5bf057cc98d20c4cad5ed69dc49ebb6d74d1ce60ca1aa5283deb24e`).
- **Source Fix Included:** Updated `omega-helix/native/serve.om` (`svserve_init`) so `gserve` invokes `ochipup` even when `sp2=` strands are loaded, enabling live GB10 execution of `svf_head_gpu` + `sp2_chord_apply`.

## Live GB10 Results & Negative Controls

| Check | Endpoint / Command | Observed Result | Verdict |
|---|---|---|---|
| V=512 GB10 `gserve` + `sp2=omk512.sp2@1.0` GPU residency | `nvidia-smi --query-compute-apps` | `pid=2406132, ollm-gb10, 32 MiB` | `OK` |
| V=512 `/health` capability handshake | `GET :18976/health` | `"omk_mask_supported":true,"omk_vocab_max":1024` | `OK` |
| V=512 `omk_mask:true` live GB10 decode | `POST :18976/v1/completions` | HTTP `200`, `finish_reason=length` | `OK` |
| V=512 `omk_mask:false` live GB10 decode | `POST :18976/v1/completions` | HTTP `200` | `OK` |
| V=512 invalid `omk_mask:"bad"` negative control | `POST :18976/v1/completions` | HTTP `400` (`omk_mask must be true or false`) | `OK` |
| V=2048 `/health` + `omk_mask:false` GB10 decode | `GET :18977/health`, `POST :18977/v1/completions` | `"omk_mask_supported":false`, HTTP `200` | `OK` |
| V=2048 `omk_mask:true` fail-closed negative control | `POST :18977/v1/completions` | HTTP `400` (`vocabulary <= 1024`) | `OK` |
| Tampered `bad_chord.sp2` negative control | `ollm-gb10 gserve ... sp2=bad_chord.sp2@1.0` | Rejected fail-closed `rc=60` | `OK` |

## Reproduction

```sh
OMC=seed/out/omc TARGET=gb10 OUT=/tmp/ollm_gb10 sh omega-helix/scripts/build.sh
sha256sum -c docs/evidence/v15-gb10-helix-chord/SHA256SUMS.txt
```
