# Evidence Receipt: Pure Seeded-OM-2 Omega-NOCA + Meta Muse Glimmer 1.5

- **Repository:** `omega-mv`
- **Base signed head:** `932de5173ed15bff9d6482ce5c303c5bfd1ef8b5` (`ipl-v2 verify` `OK omega-mv main`)
- **Candidate branch:** `codex/submit-omega-noca-glimmer-1-5`
- **Date:** `2026-12-22`
- **Scope:** `apps/omega-noca/` (20 Pure Seeded-OM-2 `.om` files + `README.md`), `apps/units.tsv` (+8 units -> 173 units), `FOLDERS.md`, `CONTRIBUTORS.md`, `docs/evidence/omega-noca-glimmer-1.5-20261222.{md,SHA256SUMS.txt}`
- **Canonical LICENSE SHA-256:** `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` (`Apache-2.0 WITH LLVM-exception`, untouched)
- **Non-Omega production code added:** `0` files (`0` Python, `0` Go, `0` C/C++, `0` Docker/Colima/OpenShell/CUDA)

## Shared

Shared: `FULL_WORKLOAD_GPU_PASS`, `XID_DELTA=0`, `xid_delta: 0`, `payload_bytes=18715320320`, `workload_kind=transformer`, `gemm_shape=6656x19968`, `layers=102`, `model=muse-glimmer-1.5-30b-nvfp4`, `device=NVIDIA_DGX_Spark_GB10_SM121`.

## 1. Chronological Benchmark Progression (Apple Silicon MacBook + DGX Spark GB10)

| Stage | Date | Configuration | MacBook Disk | MacBook Idle RAM / Procs | Screenshot + Base64 | Live End-to-End Result |
|---|---|---|---|---|---|---|
| 1 | 2026-12-22 | Stock NOCA (Colima Linux VM + Docker + OpenShell + Go `noca` + 3 PyInstaller Python controllers + Spark Qwen4) | `3.62 GB` | `408.9 MB` RSS + `2,058 MB` Apple VZ footprint, `14` procs | `963` to `2,935 ms` | Baseline measurement before Pure-OM-2 replacement |
| 2 | 2026-12-22 | Pure-OM-2 `omega-noca` (`130 KiB`) + `omega-noca-router` (`66 KiB`) + Spark Pure-OM-2 `qwen4-35b-nvrm` | `200 KiB` | `1.41 MB` RSS (`0 MB` VM), `1` proc | `59` to `114 ms` | `7/7` mutants caught; Qwen4 retained as fallback route |
| 3 | 2026-12-22 | Pure-OM-2 `omega-noca` (`130 KiB`) + `omega-noca-router` (`66 KiB`) + Spark `gpu_router` (`68 KiB`) + unified `muse-glimmer-nvrm` (`400 KiB`, 52L text + 50L vision) | `200 KiB` MacBook + `468 KiB` Spark | `0.62` to `0.70 MB` RSS (`0 MB` VM), `1` proc (`0` direct) | `56` to `130 ms` (`288` to `359 KiB` PNG), `2` to `4 ms` terminal | `FULL_WORKLOAD_GPU_PASS`, `XID_DELTA=0`, `payload_bytes=18715320320`, `workload_kind=transformer`, `gemm_shape=6656x19968`, `layers=102`, `31/31` mutants caught, live prod screenshot + terminal tasks passed |

## 2. Numerical Parity on Real Shards (`~/models/muse-glimmer-1.5-30b-nvfp4`, 5 Shards, 17.43 GB)

Verified on DGX Spark GB10 under exclusive `omega-realizer` leases with `XID_DELTA=0`, `FULL_WORKLOAD_GPU_PASS`, `payload_bytes=18715320320`, `workload_kind=transformer`, `gemm_shape=6656x19968`, `layers=102`:

- **Text Engine (`muse-glimmer-nvrm` vs offline NumPy oracle `glimmer_oracle.py`, tokens `[200000, 19873, 3817]`):**
  - `L=0` (`--fp32-act`, NVFP4 `embed_tokens` + weightless RMSNorm `1e-5`): `15/15` byte-for-byte deterministic repeats, `top1_id=17304`, `cos=1.00000007`, `max_abs=3.815e-6`, `mean_abs=8.797e-8`.
  - `L=1` (`--fp32-act`, CenteredRMSNorm `1e-5`/`1e-8`, QK-norm `* 3.87`, NEOX RoPE, GQA, sigmoid output gate, SwiGLU): `top1_id=183403`, `cos=1.00000010`, `max_abs=2.122e-5`.
  - `L=4` (`--fp32-act`, Layers `0..2` sliding RoPE + Layer `3` NoPE global): `top1_id=119035`, `cos=0.99999993`, `max_abs=2.515e-5`.
  - `L=4` (hybrid SM121 `OMMA.SF.16864` prefill): `top1_id=70237`, `cos=0.996223`.
  - Note: independent verification caught and fixed two real defects before admission: `--fp32-act` overwrite inside `engGpuInit` and missing SM121 `qW1` read-barrier hazards on `R16:17` in `glEmbedNvfp4Norm`, `glRmsNorm`, and `glVocabTop64`.
- **Vision Encoder + Adapter + Projection (`test_glimmer_vision` vs offline NumPy oracle `oracle_glimmer_vision.py`, Shard 5, 1,159 tensors):**
  - Cold load (1,159 tensors into 2x2 GiB GPU BF16 HMMA slabs): `2,839 ms`.
  - `112x112` (`grid=8x8`, 16 tokens, 1 window): hot `573 ms`, vs BF16 oracle `global_cos=0.999948` (`min_tok=0.999712`, `med_tok=0.999988`), vs FP32 oracle `global_cos=0.993695`.
  - `56x476` (`grid=4x34`, 34 tokens, 2 windows): hot `1,143 ms`, vs BF16 oracle `global_cos=0.999938` (`min_tok=0.999095`).
  - `1280x832` desktop (`grid=24x38`, 228 tokens, 2 windows, Lanczos-3 downscale): hot `8,031 ms`, vs FP32 oracle `global_cos=0.991971` (`med_tok=0.999511`, `norm=1230.928` vs `1230.960`).

## 3. Live GB10 & Live MacBook End-to-End Verification (`FULL_WORKLOAD_GPU_PASS`, `XID_DELTA=0`, `workload_kind=transformer`, `payload_bytes=18715320320`, `layers=102`)

Verified on live production Spark `:18090` (`~/.local/bin/omega-router` SHA-256 `40936f6be25e473ee7f5e6bb8ae095513b810fbdbfdca8479f430c3de9924830` -> `~/.local/bin/muse-glimmer-nvrm` SHA-256 `7f9e02a55e1e5847b044ce331e6d295adcd2b698ec865c835d8d85a67b190130`, `22,815 MiB` VRAM) and MacBook (`~/.local/bin/omega-noca` SHA-256 `f3d76da6be8a2f8cf5184e7621b420f0bde37d38476cd98af84c3d632cd3c5be`, `~/.local/bin/omega-noca-router` SHA-256 `9c839caf8f6baa48e717258281ab6cf04bf63070e6d89d8ed05288661dc8c8ad`):

- **Text chat, ATEM tool calling & SSE (`22.7 tok/s` prefill, `5.56 tok/s` decode, `XID_DELTA=0`):**
  - Chat (`noca/planning` rewrite via `omega-noca-router`): `"The capital of France is Paris."`
  - Auto ATEM `tool_calls`: `get_weather({"city":"Tokyo","units":"celsius"})`
  - Forced `tool_choice`: `report_status({"code":200,"summary":"ok"})`
  - `tool_choice="none"`: plain text with zero tool calls; SSE streaming: 39 events with clean `reasoning_content` + `content` + `[DONE]`.
- **Multimodal vision discrimination (`XID_DELTA=0`):**
  - Red+white square -> `"The background is red and the shape in the center is a white square."`
  - Blue+green halves negative control -> `"Top: blue. Bottom: green."`
  - OCR `"HELLO"` -> `"HELLO"`
  - Multimodal + forced `tool_choice` -> `report_color({"color":"red"})`
- **Live MacBook `omega-noca` production tasks (default `127.0.0.1:18090` and `:8090`, `XID_DELTA=0`):**
  - `omega-noca health` (`:18090` and `--port 8090`): `display=1280x832 screen_recording=1 accessibility=1 spark_http=200 HEALTH_OK`
  - Live terminal task (`uname -a`): `step=1 tool=terminal_run args={"command":"uname -a"}` -> `"The system is Darwin (macOS) kernel version 25.6.0 running on arm64 (Apple Silicon) architecture."` (`steps=2`)
  - Live `1280x832` desktop screenshot task: captured `359,047`-byte PNG in `281 ms` -> accurately described active Chrome window (`x.com/compose/post` dark-mode composer, browser tabs, macOS menu bar; `steps=2`).
- **Offline Spark router gate (`test_router_spark.sh`, port `18290`):** `ALL_10_SPARK_ROUTER_TESTS_PASS` (idle `/health`, `/v1/models`, Glimmer spawn `argc=5`, Glimmer->Qwen4 switch + old PID reaped, Qwen4->`glimmer` alias switch, default omitted model, unknown model HTTP `400`, `2.5 MiB` multimodal payload relay, `/v1/gpu/yield`, `BOARD.md` CLAIM -> HTTP `503`).
- **MacBook suite (`tests/run_all_tests.sh` + `test_multiturn_mock.om`):** `OMEGA_NOCA_ALL_TESTS_PASS` (18-stage `selftest`, `OMEGA_NOCA_ROUTER_CHECK PASS`, `--model`/`--reasoning-effort` CLI & env overrides, invalid effort rejection, live 4-request proxy rewrite + HTTP `503` retry + chunked `computer_screenshot` + `terminal_run`).

## 4. Rule-24 Mutation Self-Checks (31/31 Caught)

- **MacBook `omega-noca` + `omega-noca-router` (8/8 caught):**
  - `M1_default_model_qwen4` (`selftest` stage 14)
  - `M2_effort_accept_all` (`selftest` stage 13)
  - `M3_omit_reasoning_effort` (`selftest` stage 14)
  - `M4_drop_tcid_in_hist` (`selftest` stage 14)
  - `M5_disable_danger_guard` (`selftest` stage 6)
  - `M6_break_chunked_detect` (`selftest` stage 15)
  - `M7_skip_noca_general_rewrite` (`router` check rc=4)
  - `M8_router_default_model_qwen4` (`router` check rc=7)
- **Spark `gpu_router.om` (6/6 caught):**
  - `M9_glimmer_extra_nvfp4_flag` (Test 3 `argc=5`)
  - `M10_skip_stop_on_switch` (Test 4 switch check)
  - `M11_health_always_qwen4` (Test 3 `active_gpu_model`)
  - `M12_break_glimmer_alias` (Test 5 alias switch)
  - `M13_accept_unknown_model` (Test 7 HTTP `200` vs `400`)
  - `M14_ignore_board_claim` (Test 10 HTTP `200` vs `503`)
- **Vision `glimmer_vision.om` (8/8 caught on live GB10, `XID_DELTA=0`):**
  - `M1_patchify_ct_swap` (`cos=0.733093`), `M2_posemb_unswapped` (`cos=0.956098`), `M3_rope_unflipped_hw` (`cos=0.611844`), `M4_window_disabled` (`cos=0.865435`), `M5_pxshuf_no_interleave` (`cos=0.129775`), `M6_adapter_skip_gelu2` (`cos=0.903759`), `M7_nvfp4_nibble_swap` (`cos=0.239517`), `M8_skip_perception_rmsnorm` (`cos=0.902390`).
- **Text `muse-glimmer-nvrm` (9/9 caught, `XID_DELTA=0`):**
  - Host 7/7 (`test_text_unit.om`): `M1_reas_effort_broken` (stage 3), `M2_forced_tc_skip` (stage 4), `M3_tc_none_ignored` (stage 5), `M4_atem_scalar_quoted` (stage 7), `M5_self_recip_broken` (stage 6), `M6_softcap_mult_wrong` (stage 8), `M7_sse_hdr_match_broken` (stage 9).
  - GPU 2/2 (`--fp32-act`): `M8_uncentered_input_norm` (`L1 cos=0.752189` vs `1.00000010`), `M9_nope_layer3_rope` (`L4 cos=0.997452` vs `0.99999993`).

## 5. Repository Admission Gates & Static Hardening

- **Static `.om` hazard hardening (`omega-inspector`):** In `apps/omega-noca/glimmer/01_nvrm_sass.om` (SHA-256 `a246fd116d91f4907d0903c9c849fc380e50ec82330b64613f1ede0693138219`), added explicit loop bounds (`bound 4194304`, `bound 64`, `bound 6000000`) to the 3 inherited NVRM `while` loops so all `20/20` staged `.om` files scan `verdict=CLEAN` with `unbounded_while=0`, `zeon_retry_trap=0`, `nested_new=0`, `long_ident=0`, and `call_cycles=0`.
- **Reproducible gate commands (executed from repository root on candidate commit):**
  - `{ printf 'om2\n'; cat seed/ng/sha256.om apps/units-gate.om; } | seed/out/omc > /tmp/apps-units-gate && chmod +x /tmp/apps-units-gate && /tmp/apps-units-gate ./seed/out/omc /tmp/apps-units-scratch` -> all `8/8` new `apps/omega-noca/` units PASS 2x bit-exact determinism (`omega_noca_agent` `115776` bytes `13773c33...`, `omega_noca_router` `49728` bytes `80f86027...`, `omega_noca_mock_server` `33216` bytes `aafb75f6...`, `omega_noca_spark_router` `69608` bytes `40936f6b...`, `omega_noca_mock_gpu_backend` `6464` bytes `a5196c50...`, `muse_glimmer_nvrm` `409572` bytes `a5e96685...`, `muse_glimmer_nvrm_text_only` `324832` bytes `ea387d7f...`, `muse_glimmer_vision_test` `528592` bytes `049c3a3a...`), `ok control omc-plus-one caught` (`171/173` total units pass; 2 pre-existing untouched `apps/lean-opt/` units `lean_opt_main` and `lean_opt_test` fail `exit=12` on base `932de5173`; `hardware=NOT_RUN`).
  - `tests/gates/run.sh zero-disk-secrets` -> `PASS` (`windows-paths: 0 findings`, `AIEN-OBS env_files_found false`)
  - `for f in $(find apps/omega-noca -name '*.om' | sort); do omega-inspector scan "$f" --json; done` -> `20/20 CLEAN` (`unbounded_while=0`, `zeon_retry_trap=0`, `nested_new=0`, `long_ident=0`, `call_cycles=0`)
  - `sha256sum -c docs/evidence/omega-noca-glimmer-1.5-20261222.SHA256SUMS.txt` -> `22/22 OK`
  - `node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js check apps/omega-noca/README.md docs/evidence/omega-noca-glimmer-1.5-20261222.md` -> `PASS` (`0` errors, `0` warnings)
