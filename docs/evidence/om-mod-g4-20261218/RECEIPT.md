# Milestone G4 Evidence Receipt: Pure Seeded-OM-2 `SEMANTIC_ID` Incremental Verified Module Cache & Infix Bridge (`apps/om-mod/`)

- **Date:** 2026-12-18
- **Repository:** `omega-mv` (`https://interplane.io/drakestapleton/omega-mv`)
- **Base Commit:** `eea581af2` (Milestone G3 landed on Interplane `main`)
- **Scope Labels:**
  - `host_cpu_macos_a64=HOST_VERIFIED` (Apple Silicon M2 macOS)
  - `host_cpu_spark_a64=HOST_VERIFIED` (NVIDIA DGX Spark Grace ARMv9 Linux)
  - `qemu_x86_64=EXERCISED_EMULATED` (`qemu-x86_64` on Spark)
  - `physical_gb10_gpu=NOT_RUN` (pure CPU compiler tooling milestone; zero GPU device access)

## What Changed

1. **`apps/om-mod/om_mod_lib.om`:**
   - Pure seeded OM-2 reusable library unit composed over `gpu/tile/sha256_dyn.om` and existing `seed/ng/infix/infix_front.om` (zero duplication, dynamic `enlarge` pools with zero fixed caps).
   - Multi-module canonical bundler stripping duplicate `om2` headers and automatically lowering `.omi` infix sources through `ix_lower` (fail-closed on any syntax/precedence error).
   - Content-addressed 80-byte `OMMD01` cache manifest keyed by FIPS 180-4 SHA-256 over `(OMMD01, omc_id, target, omc-sem-id 2 receipts, canonical bundled source)` plus 32-byte SHA-256 of the sealed native artifact.
2. **`apps/om-mod/om_mod.om`:**
   - Standalone cross-platform CLI (`bundle`, `key`, `seal`, `verify`) compiling to a static zero-libc executable (`ldd: not a dynamic executable` on Spark `a64linux`) and native Mach-O on Apple M2.
3. **`apps/om-mod/gate_om_mod.om` & `apps/units.tsv`:**
   - Registered `om_mod_main` and `om_mod_gate` in `apps/units.tsv`.
   - Verified 12/12 positive and fail-closed negative controls: multi-module prefix bundling, `.omi` infix lowering, `OMMD01` seal + warm-cache `CACHE_HIT`, 1-byte artifact tamper (`MD_ERR_TAMPER`), length mismatch (`MD_ERR_LEN_MISMATCH`), bad magic / truncated manifest (`MD_ERR_BAD_MAGIC`), contract/`SEMANTIC_ID` drift, compiler SHA drift, target drift, module body drift (`MD_ERR_KEY_MISMATCH`), and invalid infix syntax (`MD_ERR_INFIX`).

## 3-Platform Verification Results

| Check | Platform | Result |
|---|---|---|
| `om_mod_gate` (12/12 controls) | Apple M2 `a64macos` (`HOST_VERIFIED`) | `OM_MOD_GATE PASS controls=12/12` |
| `om_mod_gate` (12/12 controls) | Spark `a64linux` (`HOST_VERIFIED`) | `OM_MOD_GATE PASS controls=12/12` |
| `om_mod_gate` (12/12 controls) | `qemu-x86_64` (`EXERCISED_EMULATED`) | `OM_MOD_GATE PASS controls=12/12` |
| Live `.omi` + `.om` bundle -> `omc` (`OMC_RECEIPT=1`) -> `seal` -> `verify` | Apple M2 `a64macos` | `APP_RC=42`, `VERIFY_WARM=CACHE_HIT (7.97 ms, rc=0)`, 1-byte tamper `CACHE_MISS (TAMPER_RC=4)` |
| Static linkage audit | Spark `a64linux` | `ldd: not a dynamic executable` |
| `tests/gates/run.sh zero-disk-secrets` | Apple M2 | `PASS` |
