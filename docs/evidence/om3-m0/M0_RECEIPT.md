# M0 Qualification Receipt: Omega Four-Generation Program (Arithmetic Doctrine v1.3)

Date: 2026-12-13
Repository: `omega-mv` (canonical home; frozen `seed/out/omc` C1/C2/C3 preserved byte-identically)
License: `Apache-2.0 WITH LLVM-exception` (`LICENSE` SHA-256 `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`)
Effect: `100% (8 of 8 M0 mathematical falsification checks A..H verified across Lean 4, Pure Seeded OM-2, and Wolfram MCP)`

## What This Unlocks

Before writing OM-3 compiler code or OM-4 capability contracts, M0 proves and stress-tests the mathematical foundations of Arithmetic Doctrine v1.3 with four independent witnesses: Lean 4 formal proofs, a compiled Pure Seeded OM-2 falsification suite, an independent Wolfram exact math cross-check, and a read-only Evidentia replay check. Every v1.2 flaw uncovered by counterexample is now locked down by an automated POSIX gate (`tests/om3/gate_m0.sh`) so downstream milestones M1 through M9 cannot regress onto broken arithmetic assumptions.

## Verification Summary

- **Pinned Compiler & Frozen C1/C2/C3 (`MEASURED`):** `seed/out/omc` SHA-256 `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` (untouched); `0` forbidden `.c`, `.h`, or `.py` files in `seed/ng/om3/`.
- **Static Hazard Scan (`MEASURED`):** `omega-inspector scan --strict --json seed/ng/om3/m0_falsify.om` returned `rc=0`, `verdict="CLEAN"`, `functions=25`, `edges=37`, `max_regs=12`, `reg_over=0`, `spill_regs=0`, `param_over6=0`, `decl_after_fn=0`, `unbounded_while=0`, `nested_new=0`, `call_cycles=0`, `zeon_retry_trap=0`, `err16_syntax=0`, `err11_ambig=0`, `err9_params=0`, `err25_target=0`.
- **Pure Seeded OM-2 Execution (`MEASURED`):** `seed/out/omc < seed/ng/om3/m0_falsify.om` exited `0`; binary printed `M0_FALSIFY_PASS checks=8/8 A=OK B=OK C=OK D=OK E=OK F=OK G=OK H=OK` (exit `0`). Mutated interval negative control (`lhs_lo` check altered) was rejected with `M0_FALSIFY_FAIL code=41` (exit `41`).
- **Lean 4.36.0 Formal Proofs (`PROVED_IDEAL_ALGEBRA` / `PROVED_BOUNDED_IMPLEMENTATION`):** `timeout --kill-after=10s 120s lean -DwarningAsError=true proofs/om3_om4/DoctrineV13M0.lean` exited `0`, `25/25` theorems (`17` core/falsification + `8` broken-model negative controls), `sorry_count: 0`, `native_decide_count: 0`, `axioms: [propext, Quot.sound]` (`13/25` zero-axiom, `25/25` `#print axioms` captured in `docs/evidence/om3-m0/lean4_axioms.txt`), `broken_model_controls` refuted (`8/8`): `neg_ctrl_a_broken_mul_loses_total`, `neg_ctrl_b_underreported_rtrunc_fails`, `neg_ctrl_c_v12_6bit_mask_conflates_sign`, `neg_ctrl_d_broken_assoc_claim_refuted`, `neg_ctrl_e_live_equals_perm_fails_signed`, `neg_ctrl_f_rns17_unbounded_62bit_wraps`, `neg_ctrl_g_broken_orientation_breaks_d2`, `neg_ctrl_h_aggregate_monotone_fails_individual_retention`.
- **Wolfram Exact Mathematical Oracle (`MEASURED`):** `WolframLanguageEvaluator` (`https://agenttools.wolfram.com/mcp`, server `Wolfram 2026.12.07`, `0` warnings/errors, full log in `docs/evidence/om3-m0/wolfram_oracle.txt`) confirmed `8/8` checks A through H PASS:
  - A: symbolic `FullSimplify` total accounting conservation + broken-mul counterexample `{3, 4}`
  - B: symbolic error identity + `Resolve` monotonicity + concrete `20 <= 30` + negative control `20 > 0`
  - C: `v12_A = v12_B = {1, 1, 3, 0}`, unit-scale intervals `{1, 1}` vs `{-1, 3}`
  - D: outward tenths `lhs = {4, 6} = [2/5, 3/5]` vs `rhs = {5, 5} = [1/2, 1/2]` (`ASSOC=0`)
  - E: matrix `[[1, 1], [1, -1]]` gives `det = -2`, `perm = 0`, `perm_abs = 2`
  - F: `17` distinct primes, exact `M_17 = 7733871238033694865888826928552006131`, `2^122 < M_17 < 2^123 < 2^124`, `(2^62)^2 mod M_17 = 5799905456491264234683259107381500954`, `log2(M_17) = 122.540602160997`
  - G: `d^2 = 0` (`True`), discrete Stokes flux `14`, broken-orientation negative control `2`
  - H: aggregate scores `1 >= 1`, strict individual retention `False`
- **Evidentia Read-Only Replay Check (`MEASURED` fragment / `NOT_RUN` full M2 slab):** Strictly read-only against unforked `omega-evidentia` at `7a69d1e8` (`0` files touched; full log in `docs/evidence/om3-m0/evidentia_replay.txt`):
  - `evidentia_kernel_v2` (`aab901f7...`): `--selftest-univ` (`pos=12, neg=6`), `--selftest-bigint` (`cases=10`), `--selftest` (`36/36` adversarial controls PASS), `--verify-v2` on `id_prop` (`1/1`) and `nat_add_comm_v4331` (`52/52`), all `rc=0`.
  - `evidentia_frontend` (`dc80fa7a...`) + `evidentia_kernel` (`0e664d3d...`): `11`-theorem M0 pure-Prop/Bool/Nat/linear-Int-Farkas fragment (including `neg_ctrl_m0_b_rtrunc`) replayed natively (`DUAL_VERIFIED defs=1 thms=11 kernel_rc=0 lean_checked=1 used_axioms=NONE`; `--neg-flip-ge-gt` refused `rc=81`).
  - Deferred to M2 (`NOT_RUN`): full 25-theorem `DoctrineV13M0.lean` to `OMEV02` slab replay via `lean4export` (custom inductives, nonlinear multiplication, >64-bit `M_17`, and installed `lean4export` v3.1.0 targets Lean 4.33.1 vs workspace Lean 4.36.0).
- **GPU Silicon Execution (`NOT_RUN`):** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`). M0 is strictly mathematical falsification and formal verification on CPU.

## Reproducible Verification Commands

```sh
sh tests/om3/gate_m0.sh
```

Individual checks executed by `tests/om3/gate_m0.sh`:
```sh
shasum -a 256 seed/out/omc LICENSE
omega-inspector scan --strict --json seed/ng/om3/m0_falsify.om
seed/out/omc < seed/ng/om3/m0_falsify.om > /tmp/m0_falsify && chmod +x /tmp/m0_falsify && /tmp/m0_falsify
timeout --kill-after=10s 120s lean -DwarningAsError=true proofs/om3_om4/DoctrineV13M0.lean
node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js docs/ARITHMETIC_DOCTRINE_V1_3.md docs/evidence/om3-m0/M0_RECEIPT.md
shasum -a 256 -c docs/evidence/om3-m0/SHA256SUMS.txt
```

## Artifact Inventory & SHA-256 Digests

| Artifact | SHA-256 | Role |
| :--- | :--- | :--- |
| `docs/ARITHMETIC_DOCTRINE_V1_3.md` | `291de11ad4066eae17b2395a2144bc8abbaefdef6ceea42cd479fbc3ae622dab` | Arithmetic Doctrine v1.3 specification & falsification ledger |
| `seed/ng/om3/m0_falsify.om` | `b4c74849adb56fa0a0db1557d87757e1a341599866be67c73586bf9587cd6d91` | Pure Seeded OM-2 executable falsification suite (checks A..H + negative controls) |
| `proofs/om3_om4/DoctrineV13M0.lean` | `4e31ff71bcfba3764557819fc9db80c17d3c3fdf7925d4280d4ee0c99c9c33f4` | Lean 4.36.0 proofs (25 theorems, 8 `neg_ctrl_*`, 0 sorry, 0 native_decide) |
| `tests/om3/gate_m0.sh` | `fb69bdb69c18f2a3ce3476f2dca7073ab58e31b735b4570b65fba4dd4aa6ef1d` | Executable POSIX sh M0 qualification gate |
| `docs/evidence/om3-m0/lean4_axioms.txt` | `f273a33b520caa0069c3f637d8da5749d3b7310fe5369c5ee61570f8d4928bdc` | Exact captured `lean -DwarningAsError=true` `#print axioms` output |
| `docs/evidence/om3-m0/wolfram_oracle.txt` | `e46553ff525aa67c499158a836d2b44b1d08c330eba24cba2283fd7cddad5171` | Independent Wolfram MCP inputs and exact outputs (A..H) |
| `docs/evidence/om3-m0/evidentia_replay.txt` | `884bf49295e795edb001cfd4d194dcab32472eb6b067646a1c4d0d190de52d27` | Strictly read-only Evidentia replay & M2 deferral log |
| `docs/evidence/om3-m0/M0_RECEIPT.md` | See `docs/evidence/om3-m0/SHA256SUMS.txt` | This qualification receipt |
