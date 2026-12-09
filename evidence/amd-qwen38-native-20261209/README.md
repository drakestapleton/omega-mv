# Native Omega Qwen3.8-27B-FP8 on AMD MI300X: launcher re-qualification, 2026-12-09

This receipt exercises `omega-mv` commit `3a3402a6ffa95a4c86a2ef8c743e9a38ecc183bf` (`gpu/amd/kfd/launch/*.om` + `gpu/amd/kfd/cli.om`) compiled with the pinned Omega compiler `seed/out/omc` (`6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`). The resulting x86-64 Linux direct-KFD launcher (`launch-x86` / `omega-launch`) SHA-256 is `4e5aeb0a3d6d5563351c69070f68af04722bb527c5e40514b605eed4e7181f7c` (888,665 bytes). All 18 gfx942 shader objects and `vadd.hsaco` / `vadd-lds.hsaco` are byte-identical to the 2026-11-13 receipt.

## MI300X hardware execution (`jupyter-user-261209124306-a2b07c11`)

- **Checkpoint:** `Qwen/Qwen3.8-27B-FP8` at revision `017b9c7af6b5689d5dd426a76e0bc077eb5ca20a` (68 files SHA-256 verified).
- **vadd / nonzero-LDS:** `vadd.hsaco` and `vadd-lds.hsaco` both passed (`OMEGA vadd=PASS count=256`).
- **coding24:** `coding24` matched all 24 expected IDs (47 steps, exit 0); `coding24-control` was caught (`all_ids_equal: false`).
- **lighthouse-five (30 prompt tokens, 256 generated tokens, 131072 capacity):**
  - `control`: `shape_ok: true`, `hip_ids_equal: false` (corrupted-weight control caught).
  - `warmup` + 5 accepted runs (`sample1`–`sample5`): all exited 0, 285 steps, all 256 generated IDs matched the independent AMD HIP graph (`independent-hip-graph.json`).
  - Five accepted decode medians: `[27.098, 27.057, 27.167, 27.084, 27.097]` ms/token; median **27.097 ms/token** (**36.9045 tokens/s**).
  - Median prefill: **789.833 ms**.
  - Delivery archive `omega-refusal-results.zip`: `176919` bytes, SHA-256 `4d4cbdfd6d2d8767ab5d752ccf64e769114fdb09829500dc846cea1d69513082`.

## Historical note

The published Zenodo brief (`10.5281/zenodo.24237047`) and `tools/uxl/level1/` record the earlier 2026-11-13 launcher binary (`08a504911ec6e87a9746632a14d22245155597e3a8ed384c93c0e5260bb691e1`) built by the previous pinned compiler (`26540e6d…`). That historical record is preserved unchanged.
