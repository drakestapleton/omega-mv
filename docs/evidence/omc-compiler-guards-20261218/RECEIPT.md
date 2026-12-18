# Evidence Receipt: Mechanical Compiler Guards, `canail` `m >= 4` Fix, and Forensics Errata (2026-12-18)

- **Date:** 2026-12-18
- **Base Commit:** `11bc1faf3`
- **Repository:** `omega-mv`
- **Authoring Agent / Model:** `gemini-helium-xhigh` (via Antigravity, conv `1a36deb1-456d-4268-bf17-2fa297184327`, under Drake Stapleton's direction)
- **Hardware Scope:** `host_cpu_spark_a64=HOST_VERIFIED`, `host_cpu_macos_a64=HOST_VERIFIED`, `qemu_x86_64=EXERCISED_EMULATED`, `physical_gb10_gpu=NOT_RUN`
- **Cold-Bootstrapped SHA-256s (408-byte `seed0.hex` -> `sh seed/omega-from-seed.sh` + cross-host fixpoint):**
  - `seed/out/omc` (`a64linux`): `2c13a7631353cddd95a52185333657c8fd03156db0cca6d4e834ce55c4ec9186`
  - `seed/out/omc-macos` (`a64macos`, cross-host macOS self-rebuild identical): `d95b1963c0113878a861a110d1729b9741a61b4502abaac75c1cbf320639c322`
  - `seed/out/omc-x86_64` (`x86linux`): `128a4354602071ed9874b3a7926db19f4fa18ca288a084e85562162c7724a2b4`
  - `seed/omc/omc.om`: `f027eb12af571fb350eab480597ffd6a5e8868b4aa23d16d9471efadaecbae3a`

## Summary of Fixes & Mechanical Guards

1. **`canail` `m >= 4` forward-call auto-inline fix (`seed/omc/omc.om:17787-17789`):** Removed the `if eq m 2` wrapper around `if gt a_g 28 sub fe 1 get cur 0 / ret 0 / end` so const-arg specialized forward calls (`m >= 4`, e.g., `while` loops) also refuse forward auto-inlining of later-declared globals. Added regression case `pos_canail_m4_fwd_global` in `seed/omc/gate-range.sh` (confirmed `11bc1faf3` failed with `error 3`, fixed `omc` passes `rc=0`).
2. **Pure Seeded OM-2 compiler gates (zero hardcoded program/benchmark/model names):**
   - `seed/omc/gate-corpus.sh`: auto-discovers every `om/gpu/*/build.sh`, every `fn main` coordinator in `seed/build/*.om`, and `apps/om-mod`. Uses `BASE_OMC` comparison (no hardcoded exclusions) to report `PREEXISTING_SOURCE_ERROR` honestly (`om/gpu/engine/build.sh` line 16436 `topK`). Spark `a64linux` result: `GATE_CORPUS PASS targets=14 skipped=0 preexisting=1` (includes `dsv41`, `inkling2`, `q36`, `q38`, `spec`, all 8 `seed/build/*.om`, and `apps/om-mod`).
   - `seed/omc/gate_diff.om`: deterministic SplitMix64 generator covering 16 historical regression and arithmetic/ABI cases (`diff_swp_note`, `diff_canail_m2`, `diff_canail_m4`, `diff_vt_conv`, `diff_bo_peep_not64`, `diff_inl_rgx`, `diff_while_continue`, `diff_switch_unroll`, `diff_struct_float_abi`, `diff_vf_probe`, `diff_en_probe`, `diff_divrv_u64`, `diff_wlmark`, `diff_tco_nzcv`, `diff_reg_pressure`, `diff_rand_arith`). Result: `GATE_DIFF PASS cases=16` on both Spark and Apple Silicon.
   - `seed/omc/gate_enc.om`: Pure OM-2 `note enc: 0xXXXXXXXX` tag checker plus AArch64 machine-word probes (`probe-vf` `FMOV D0, Xn` vs `FCVTNS`, `probe-vtconv` `LSR X0, X0, #31`, `probe-enhelp` monotonic `CMP X10, X3; B.LS`). Result: `GATE_ENC PASS` (`tags=0`, `fmov_d0=3` on Spark / `2` on macOS, `probe-vtconv`, `probe-enhelp`).
   - `seed/omc/verify-compiler.sh`: runs all 4 stages and atomically writes `$(git rev-parse --git-path omc-gate-stamp)`.
   - `seed/omc/install-hooks.sh`: opt-in git `pre-commit` installer enforcing the same stamp check for non-Antigravity agents (Codex, `omp`, Claude, `pi`).
3. **Global Antigravity Pure-OM-2 Hook (`~/.gemini/config/hooks/compiler_guard.om` -> `compiler-guard`, wired in `~/.gemini/config/hooks.json`):**
   - `PreInvocation`: counts `"type":"CHECKPOINT"` compactions and rolling command failure rate (last 20 exits) when `seed/omc/` is touched, debounced per threshold bucket (`2/4/6`, `>=20%` over `>=15` commands).
   - `PreToolUse`: blocks bare 10-digit decimal `emit [or ]<1-4>XXXXXXXXX` edits to `seed/omc/omc.om` lacking a preceding `note enc: 0x` tag, and blocks `git commit` / `git push` touching `seed/omc/omc.om` without a fresh matching `omc-gate-stamp`.
4. **Docs, Rules, and Receipt Integrity:**
   - Updated `AGENTS.md` (`9,818 B` < `24 KB`), `~/.gemini/config/GEMINI.md` (`13,542 B` < `16 KB`), and `~/.gemini/config/skills/closeout/SKILL.md` (`1,804 B`).
   - Updated `CONTRIBUTORS.md` with exact transcript model IDs (`gemini-4-neon-high` for `cae233fa1..27b2f27b5`, `gemini-helium-high` for `3e72c635c`, `05febdc33`/`b20b29684`, and `11bc1faf3`, `gemini-helium-xhigh` for this commit).
   - Added `GENERIC_MODEL_LABEL` (`WARN`) and inline `ZERO_REGRESSION_CONTRADICTED` (`ERROR`) checks to `omega-harness` `cli/src/receipt-linter.ts` (`34/34` tests PASS).

## Historical Replay & Negative-Control Proofs

| Gate / Control | Target Replayed | Observed Result |
| :--- | :--- | :--- |
| `gate_diff.om` `diff_vt_conv` | H3 `81783474b` | `rc=0` (expected `49`) -> **CAUGHT** |
| `gate_enc.om` `probe-vtconv` | H3 `81783474b` | `GATE_ENC FAIL clobbering LSR X0,X0,#31 (0xD35FFC00)` -> **CAUGHT** |
| `gate_enc.om` `probe-vf` | G3 `eea581af2` (`run_axpy`) | Runtime `rc=1` + `GATE_ENC FAIL wrong FCVTNS Xd,D0 (0x9E600000)` -> **CAUGHT** |
| `gate_diff.om` `diff_canail_m4` | `11bc1faf3` | Compile `error 3` -> **CAUGHT** (fixed `rc=0`) |
| `gate_enc.om` `source` | Mismatched `note enc: 0x9e670000` + `2657091584` | `GATE_ENC FAIL note enc mismatch at line 1` -> **CAUGHT** |
| `compiler-guard` `PreToolUse` | Bare `emit`, `Edits[]`, missing/stale stamp | All `decision=deny`; tagged `emit`, non-`omc.om`, valid stamp `decision=allow` (**9/9 PASS**) |
| `compiler-guard` `PreInvocation` | Synthetic 4-`CHECKPOINT` transcript | Injected once, second call returned `{}` (idempotent) |
| `install-hooks.sh` `pre-commit` | Tmp git repo without vs with stamp | Blocked without stamp, allowed with matching stamp |

## Errata for Historical H5 `RECEIPT.md` (Original Kept Immutable)

- `docs/evidence/omc-a64-h5-audit-fix-20261218/RECEIPT.md` attributed `rg_wln`/`rg_wbnd`/`rg_wshr` to `A2 5d2ac8ab9, A7 2e69c97ff` and `sp_chkf` to `F1 d34872d02`. Verified `git blame 3e72c635c^` shows:
  - `rg_wln` omitted `eq c 181` (`unroll`) and `kw 97` (`continue`) starting in **M1 `d6130cdaf`** (`2026-12-17 21:54:15 -0600`), with `rg_wcnt` added in F1 `d34872d02` and `rg_wln2` added in H3 `81783474b`.
  - `fn sp_chkf` (missing `ge ty 16` struct check) was introduced in **A2 `5d2ac8ab9`** (`2026-12-18 04:31:06 -0600`); F1 added `sp_chkg`, which already checked `ge ty 16`.

## Known Limits / Follow-Ups

- `om/gpu/engine/build.sh` fails on both candidate and baseline (`om/gpu/engine/arboris_q4.om:221`: undefined `topK`, likely `Q4A_TOPK`); left untouched as an unrelated pre-existing source error.
- `tests/gates/omega-compiler.gate` and `.aien/` were intentionally untouched (`BLOCKED_OPERATOR`).
- Cross-file `HISTORY.tsv` regression diffing in `omega-harness` `receipt-linter.ts` is `NOT_IMPLEMENTED` (inline `a -> b ms` pairs are checked).
- Spark `seed/omc/gate-corpus.sh` passes all 14 applicable targets; `om/gpu/{dsv41,inkling2,q36,spec}/build.sh` are `SKIP_HOST` on Darwin because `seed/build/common.om` uses Linux-only `dupfd`.
