# TensorFold Omega Plugin Verification Receipt (2026-12-18)

- **Hardening Commit:** `3d5259437` (`bridge/tensorfold-omega: fix Arboris wrap, SM121 anchor/BB gaps, EGP3 rebuild, and lock chain`)
- **Host:** DGX Spark (`spark-b87b`, Linux `aarch64`)
- **Compiler (`omc`):** `/home/drakestapleton/canon/omega-mv/seed/out/omc` (`sha256: 28fca13d44054e26f78c33d1753fd5c005d08e9144d95985c90bd75b60885072`)
- **Source (`tf_omega_unit.om`):** `sha256: f0dfedb4b3367a0c7f09d95d902be9cc12b1ce6edfaaf38afdd71f5d47d1341b`
- **Lock Chain Root (`CHAIN_ROOT_SHA256`):** `6cce10853354c6f4c4a4bce5e4c1c6d8ed303944ad12b15772259986b2ac466c`

## Summary of Verified Checks

1. **Deterministic 2x Pure-Omega Builds:** `tf_lock_verify` (`42372 B`) and `tf_omega_unit.bin` (`24048 B`) built bit-identically across two runs.
2. **ABI v2 Symbol & Lock Verification:** Generated `tf_omega_native.c`, `.h`, `.zig`, `libtf_omega_native.a`; verified all 6 `omega2_*` symbols match `include/tf_omega_plugin.h` and `src/omega_plugin.zig`; `TF_EGP3_EMIT OK bytes=240`; `TF_OMEGA_VERIFY PASS`.
3. **C ABI v2 Caller + Negative Controls:** `C_ABI_V2_PASS` (`arboris=OK sm121_floor=6 egp3=OK neg_controls=11`).
4. **Zig ABI v2 Caller (`zig test`):**
   - Zig `0.13.0`: `5/5` tests passed (`ZIG_ABI_V2_PASS zig=0.13.0`, see [spark-gate-zig-0.13.0.log](spark-gate-zig-0.13.0.log)).
   - Zig `0.17.0`: `5/5` tests passed (`ZIG_ABI_V2_PASS zig=0.17.0`, see [spark-gate-zig-0.17.0.log](spark-gate-zig-0.17.0.log)).
5. **Fail-Closed 1-Bit Tamper Controls (10/10 PASS):**
   - `unit_bin_1bit` -> `106`
   - `unit_obj_1bit` -> `106`
   - `static_lib_1bit` -> `106`
   - `source_om_1bit` -> `101`
   - `omc_bin_1bit` -> `102`
   - `egp3_cert_1bit` -> `103`
   - `egp3_gen_invalid_rule` -> `103`
   - `zig_plugin_1bit` -> `107`
   - `lock_malformed` -> `100`
   - `lock_chain_root_1bit` -> `108`

## Reproduction

```sh
OMEGA_OMC=/home/drakestapleton/canon/omega-mv/seed/out/omc sh bridge/tensorfold-omega/gate_tf_omega.sh
```
