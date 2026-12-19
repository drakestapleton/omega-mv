# Verification Receipt: OMGS01 Droid & Checkpoint Conversion + Live 48-SM GB10 `.omg` Model+Kernel RSI (M3)

**Date:** 2026-12-18  
**Worktree:** `/tmp/omega-m3-gapfill` (base `fad4051fb`, zero overlap with `seed/omc/uni/` or `train/forge/`)  
**GPU Scope:** `MICROKERNEL_SASS_PASS` (`workload_kind=gemm`, `tiles=4096`, `W=98304 B`, `X=294912 B`, `Y=16384 B`, 3-step `FWD -> BWD -> ADAMW_STEP` on 48-SM DGX Spark GB10 Blackwell; `XID_DELTA=0`)

## 1. Swarm & `train/forge` Compatibility

- **Swarm 2 (`train/forge/gate_m1.sh`):** `[gate_m1] 4/4: GATE_M1 PASS` (`oracle_m1` `checks=72`, `OMEV02_KERNEL_V2_PASS`, `neg_bad_evp rc=86`, `neg_tamper_omev2 rc=74`).
- **Codec & Section Alignment:** `OMGS01` (`docs/spec/OMGS01.md` + `gpu/tile/omg_strand.om`) aligned with `train/forge/core/strand_io.om` (`OMGS_SEC_FORGE_META=5`, `OMGS_CODEC_FP8_E4M3=7`, `OMGS_CODEC_FP8_E5M2=8`, `OMGS_CODEC_OLLMCK03=9`).
- **Host & Spark `tile_gate`:** `TILE_UNIFIED_GATE PASS locks=3/3 positive=62 spv=10/10 xe_isa=8/8 verify_xe=PASS sm121=5/5 sm90=7/7 a64_neon=PASS superopt=4368 egp3=PASS nocaps=256node om4_breaker=8/8 omgn01_pareto_v2=PASS reg_kill=4/4 ratchet_fnv64=0x514d53b95bfdb670`

## 2. Spark Real Strand & Checkpoint Conversion to `.omg` / `.omg.hex`

All 16 droid `.sp2` strands (`~/.local/share/omega-droids/strands/*.sp2` -> `~/.local/share/omega-realizer/omg-strands/*.omg.hex`) passed `tilec close-loop` (`exact_match=1`, `start.hex == end.hex`) AND `tilec extract-omg` (`cmp -s` bit-exact):

- `droid_cert_head`: `76449cce4cf3e227909858d62fda3f3077dd9cee6f4f2382ceef05e6c6468571`
- `droid_mrmoe_router`: `aa90f5c139704c0412852ed62b02e2b2665843d44345b1e4028a23baf1f36665`
- `droid_om2_pure`: `ed8d1c6363c43c2a4d525fc8ed3af318263b429310384ff1596fe0d2462369eb`
- `droid_omega_trace`: `73b14c0b97d4311a408273f746901ae91ff3bc8fed824b2bfb7d749af66b7df8`
- `eng_omega`: `30afa4fa1073ac2d76247a93ae877f9ec0f5299da99cc74340d6e453ff562723`
- `om2_fullprog_rlvr2`: `308829c1d73a2fb50692547339ee4e1c92cfb6e216878c64a4931fe73f9953d3`
- `refinery_math`: `17855a21f76bfd43693e421df3df3bcfc03b68889a2b81ac24c2e38f82ed101f`
- `repair`: `81c7dbb2f414aacdec8481602da495144408596e0f704c4ffc6fec6c33a19435`
- `sci_adversary`: `3354f328e9ba52707e86c9ded5aea0d431e4475999083aa1e7a26c000b4d662c`
- `sci_bio`: `2d9de9994e0eb884677e2ff0240b4d92494927421ce83e66bb5dbae1b0f193b9`
- `sci_evidentia`: `fd07cfd720019fbe25fe6e277ed0f867fc0ae63b661c2b1adcbcb2339ddf5157`
- `sci_math`: `22154432ac19ae47878e0e5c26d06765c220aa63bcd4b77a4cf17f9b609c2d99`
- `sci_physics`: `d9f73cd0f369bc02bbc52145a66e62a9362a48defec1e8af9d1dc1da3e9c286e`
- `sci_verify`: `ae8720374430f6e6221f7a0e7f0aa92661e3fe3e816597419ff5694f11fddc46`
- `synth`: `e467ca970dc86160b267ed2645fb477cbd5d4f51b18e9d5aa3295b6ecf6a215e`
- `worktree_omk_traces`: `2890cb3fab43c331335704c622b276c81c0468ca9fe47c0e4aafdec33aa9d153`
- **363 MB `OLLMCK03` (`omega-llm-15.8m-om2.ck` -> `omega-llm-15.8m-om2.omg`):**
  - `TILEC_CONVERT_OMG PASS codec=ck03 bytes=380003568 semantic_id=fe03ef7e184a903513971a1ad28ce5c1b58d711a6a0a18376b926e06c536ddfc`
  - `TILEC_VERIFY_OMG PASS bytes=380003568`
  - `TILEC_EXTRACT_OMG PASS bytes=380003472`, bit-exact SHA-256 `4139c5fb673b936a8ace1d0a041e1de0bb9e398dba66a3f11b1a3d38583798cb` (`OLLMCK03_LOSSLESS_ROUNDTRIP=EXACT`).
  - Sealed catalog into live `:18080` Cortex space `omega-droids-omg` as entity **`rz-50252`**.

## 3. Live 48-SM GB10 Unified `.omg` Model + Kernel Training (`race_omg_model_gb10`, `XID_DELTA=0`)

Executed under live `:18080` GPU lease (`f766b835becb05314cbabbff89228427e9f0881fd4f4e499820f09af41af1d96`), seeded from `droid_om2_pure.omg.hex`, with `q36-serve` `:18091` remaining healthy:

- `MODEL_TRAIN_STEP=0 w_sha256=5a6b5b4395be19c97954e1cc5ce4dc0f079006296c6e592cafe05a876481469c`
- `MODEL_TRAIN_STEP=1 w_sha256=50bceb7e2b908f4ead2e067e3afe7647235e1d99685a288a399644428ae26d88`
- `MODEL_TRAIN_STEP=2 w_sha256=09e13dc5d40d8ae34ad99e64139d62342d6360e21ddb6ae5526c32fb6484ba8a`
- `MODEL_TRAIN_STEP=3 w_sha256=cc1862613ee122940410bcd5fbca1e8dae9a5a4086a193f79191d3d5dc5b83ab`
- `RACE_OMG_MODEL_GB10 PASS steps=3 weight_updated=1 mutant_stall=REJECTED mutant_gpu=CAUGHT promoted_sem_id=b6e76f1d6ff3ba6479ae17fac9034a9c72de1265f7688bdf7477bd28d5220076`
- `XID_BEFORE=0`, `XID_AFTER=0`, `XID_DELTA=0`
- `PROMOTED_CLOSE_LOOP=EXACT`, sealed into live `:18080` Cortex space `realizer-omg-rsi` as entity **`rz-50255`**.

## 4. Mutation Self-Check (3/3 Caught)

| Mutant | Injected Defect | Observed Result |
|---|---|---|
| Mutant 1 (`omg_strand.om`) | `omgsCloseLoopCheckIn` drops non-Tile sections (`SEC_TENSOR_BLOB`) | Caught (`rc=111`) |
| Mutant 2 (`omg_strand.om`) | `omgsExtractTensorToFile` skips `omgsVerify` | Caught (`TILEC_VERIFY_OMG FAIL rc=61`) |
| Mutant 3 (`omg_strand.om`) | `omgsVerify` skips magic check (`if false`) | `TILE_UNIFIED_GATE FAIL step=164` (`rc=164`, caught via byte-0 tamper control) |
| Restored clean source | All mutants reverted | `TILE_UNIFIED_GATE PASS locks=3/3 positive=62` + `GATE_M1 PASS` (`rc=0`) |
