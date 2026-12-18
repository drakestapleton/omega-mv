# Milestone A3 Receipt: Small Leaf-Function Auto-Inlining and Caller-Known Contract Specialization

- Date: 2026-12-18
- Repository: `omega-mv` (`seed/omc/omc.om`, `seed/omc/gate-range.sh`, `seed/out/omc*`)
- Hardware Scope: `HOST_VERIFIED` (Apple M2 ARM64 macOS + DGX Spark Grace AArch64 Linux), `EXERCISED_EMULATED` (`qemu-x86_64`), `physical_gb10_gpu=NOT_RUN`

## What Changed

1. **Pure Leaf-Function Auto-Inliner (`ail_scan`/`ail_one`/`ail_hdr`/`ail_kw`/`canail`)**:
   - Added a single post-scan pass (`ail_scan`) in OM-2 AArch64 program mode marking small (`<= 12` statements, `<= 3` local assignments, `<= 6` scalar non-float parameters, strict keyword allowlist, zero loops, zero calls/recursion, zero parameter mutations) leaf functions with `fn_inl = 2` while retaining standalone machine code emission for non-inlined call sites.
   - `canail` auto-inlines `fn_inl == 2` calls only at depth 0 (`inl == 0`), when `sp_cap == 0`, and with `> 6` free registers (`npar + nslot < a_rmax - 6`), guaranteeing zero risk of `error 12` or caller spilling.
2. **Zero-Copy Parameter Binding and Caller-Known Contract Specialization (`inl_ail`/`inl_rgx`)**:
   - Constant scalar arguments (`k == 3`) bind directly as `kind 9` constant names (zero registers, zero `MOV`, full constant-folding, immediate arithmetic, fast constant `div`/`rem`, and `rule=constant-true` contract erasure).
   - Non-aliased register arguments (`k == 1 && v != il_res`) bind directly to the caller's register (zero `MOV`, preserving exact caller `rg_*` intervals and `rg_lt`/`rg_dbl` inter-variable relations into callee `requires`/`ensures` and erasing proven contracts via `rule=range-proved`).
   - On exit (`inl_rgx`), auto-inlined leaves preserve caller `rg_*` intervals and single-return result ranges back into the caller (conservatively killing `il_res` on multi-return leaves, verified by `neg_a3_multiret_oob`).

## Verification Gates

| Gate | Host / Target | Result |
| --- | --- | --- |
| Cold bootstrap `sh seed/omega-from-seed.sh` (`seed0 -> hex1 -> asm2 -> om4 -> omc` + `diaggen` + `SIZE_RECORD PASS cases=8`) | DGX Spark Grace AArch64 Linux | PASS (`RC=0`) |
| 3x3 cross-host self-hosting fixpoint (`a64linux`, `x86linux`, `a64macos`) | Spark + `qemu-x86_64` + Apple M2 | PASS (bit-exact across all 3 hosts) |
| `sh seed/omc/gate-range.sh seed/out/omc` (26 positive & negative controls incl. `pos_a3_auto_inline`, `neg_a3_inl_req_trap` 109, `neg_a3_inl_ens_trap` 110, `neg_a3_multiret_oob` 103) | Spark AArch64 + `qemu-x86_64` | PASS (26/26) |
| `sh seed/omc/gate-regalloc.sh seed/out/omc` | Spark AArch64 + `qemu-x86_64` | PASS |
| `sh seed/omc/gate-params8.sh seed/out/omc` | Spark AArch64 + `qemu-x86_64` | PASS |
| `sh seed/omc/gate-global-view.sh seed/out/omc` | Spark AArch64 + `qemu-x86_64` | PASS |

## Verified Compiler SHA-256

- `seed/out/omc` (`a64linux`): `39669fc8d42a028a025a3fab6e3a7f8bb4f1f87d0d99b22aa09c7aa5df0c6d66`
- `seed/out/omc-x86_64` (`x86linux`): `df39d02bd2be5f77597025ca437720aec19e093961456e07c86f9bbff648b993`
- `seed/out/omc-macos` (`a64macos`): `2803c2f5467c79ccb8bb675239cda443014e7b215a4a3a526a82f7bb3a4e9f6b`

## Apple M2 Head-to-Head Delta (A3 vs A2 vs M1 vs Fire v0.0.3.5 `0e94cbb`, 7-run median)

| Workload | Fire (ms) | Omega M1 (ms) | Omega A2 (ms) | Omega A3 (ms) | A3 Speedup vs M1 | A3 vs Fire | Bit-Exact Output |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| `W3 queens(9)` | 35.97 | 3.39 | 3.34 | 3.17 | 1.07x | **11.35x faster** | `352` |
| `W4 stride (20M)` | 46.19 | 137.49 | 84.75 | 37.69 | **3.65x** | **1.23x faster** | `875517672` |
