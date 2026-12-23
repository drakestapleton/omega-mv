# Milestones 1B + 2A: `OMEV02` Dependent Type Theory Core & `lean4export` Pilot Receipt

- **Repository:** `omega-evidentia` (`main`, post-M1A `f66d88e`)
- **Date:** 2026-12-12
- **Author:** M. Drake Stapleton (`ORCID 0009-0002-6890-7111`)
- **Execution Scope:** `CPU_ONLY` (zero GPU touch)
- **Lean 4 Audit Metadata:** `sorry_count: 0`, `native_decide_count: 0`, `axioms: []` (0 axioms on `Init / Nat.add_comm` `52/52` `nanoda` baseline and `7/7` Lean `4.33.1` universe differential checks), `broken-model negative controls: 15 refuted` (`12` `evidentia_kernel_v2` CLI controls `rc=71..85` + `3` `evidentia_l4e_ingest` CLI controls `rc=74, 85`)
- **Honest Scope Boundary:** `build/evidentia_kernel_v2` (`05cb298f...`) verifies pure Dependent Type Theory `OMEV02` slabs (`FEAT_POLY_UNIV`, `FEAT_BIGINT_NAT`, `id_prop.omev2` PASS `rc=0`) and **honestly fails closed (`rc=85`, `REJECT_UNSUPPORTED`)** on `data/pilots/nat_add_comm_v4331.omev2` because ordinary inductives, independently derived recursors, `Proj`, and K-like reduction land in **M1C**. `data/pilots/nat_add_comm_v4331.omev2` is currently `OMEV02_STORAGE_VALID` (`evidentia_store`) with `nanoda` confirming `52/52` declarations on the source NDJSON (`OMEV02` CIC replay of `Nat.add_comm` is `NOT_RUN` / `REJECT_UNSUPPORTED` until M1C).

## What This Unlocks

M1B and M2A build the two halves needed for real Lean 4 independent replay in Pure Seeded `OM-2`:
1. **M1B (`src/evidentia_kernel_v2.om` -> `build/evidentia_kernel_v2`):** A completely fresh, zero-recursion (`call_cycles=0`) `OMEV02` deductive kernel with zero v1 legacy code paths, featuring a real algebraic universe level decision procedure (`max`/`imax` normalization + bounded parameter case-splitting), arbitrary-precision multi-limb `Nat` arithmetic (`> 2^128` with zero `u64` wrap-around), capture-avoiding De Bruijn checking, beta/zeta/delta/eta reduction, `Prop`-only proof irrelevance, strict `opaque`/`propext` admission, and 12 adversarial negative controls.
2. **M2A (`src/evidentia_l4e_ingest.om` -> `build/evidentia_l4e_ingest`):** A streaming Pure-OM-2 `lean4export` v3.1.0 NDJSON -> canonical `OMEV02` Merkle-DAG compiler that deterministically ingests the pinned 52-declaration Lean `4.33.1` `Init / Nat.add_comm` closure (`60,699 B` NDJSON -> `32,768 B` canonical `OMEV02`, `1.85x` raw structural shrinkage before M4A compression) and emits a complete feature inventory for M1C.

## 1. Compiler, Inspector & Binary Pins

| Artifact | Verification |
|---|---|
| Pinned `omc` | `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` |
| `src/evidentia_kernel_v2.om` (`omega-inspector --strict`) | `CLEAN`, `rc=0`, `functions=153`, `edges=344`, `call_cycles=0`, `reg_over=0`, `param_over6=0` |
| `build/evidentia_kernel_v2` SHA-256 | `05cb298fc8e5abd9e31c64ca753d22f54be81d1e0f0bf22f0a4f15c7e85213d0` |
| `src/evidentia_l4e_ingest.om` (`omega-inspector --strict`) | `CLEAN`, `rc=0`, `functions=143`, `edges=458`, `call_cycles=0`, `reg_over=0`, `param_over6=0` |
| `build/evidentia_l4e_ingest` SHA-256 | `759b4b79f4e9eac2c485137524eb66a7fecc1d81795b8b0883a2c486b6c4cf29` |
| `src/evidentia_kernel.om` (M0) & `src/evidentia_store.om` (M1A) | Untouched (`0e664d3d...` and `f209d9c7...`) |

## 2. M1B Dependent Type Theory Core Verification

- `--selftest-univ`: `PASS pos=12 neg=6` (`rc=0`); differentially cross-checked against live Lean `4.33.1` (`LEAN_UNIV_DIFF_CHECK=PASS` across all 7 algebraic `max`/`imax` laws).
- `--selftest-bigint`: `PASS cases=10` (`rc=0`), verifying exact `> 2^128` `add`, `sub`, `mul`, `div`, `mod`, `pow`, `cmp` (`2^128 + 2^128 = 2^129`, `(2^64 - 1)^2 = 2^128 - 2^65 + 1`, `2^100 / 2^40 = 2^60`, `2^64 != 0`).
- `--selftest`: `PASS` (`rc=0`) across polymorphic `id.{u}`, `compose.{u,v,w}`, `let` zeta, function `eta`, `Prop` proof irrelevance, `opaque` admission + non-unfolding, canonical `propext` opt-in, and 12/12 internal negative controls.
- `--verify-v2 data/omev02_fixtures/id_prop.omev2`: `OMEV02_KERNEL_V2_PASS` (`rc=0`, `decls=1`, `slab_merkle_root=9c796cfa...`).
- **12/12 Adversarial CLI Controls:**
  - `--neg-ill-typed-def`: `rc=76`
  - `--neg-opaque-bad-body`: `rc=76`
  - `--neg-opaque-unfold`: `rc=76`
  - `--neg-spoof-propext`: `rc=73`
  - `--neg-dangling-bvar`: `rc=75`
  - `--neg-bad-univ-eq`: `rc=76`
  - `--neg-bad-univ-arity`: `rc=75`
  - `--neg-proof-irrel-leak`: `rc=76`
  - `--neg-sorry`: `rc=71`
  - `--neg-natdec`: `rc=72`
  - `--neg-trust-compiler`: `rc=77`
  - `--neg-unsupported-ind`: `rc=85`

## 3. M2A `Init / Nat.add_comm` Pilot Inventory & Verification

| Artifact | Value |
|---|---|
| Source NDJSON | `data/pilots/nat_add_comm_v4331.ndjson` (`60,699 B`, `1,138` lines, SHA-256 `adb0266bee0bf251af66fe9e08cc103e54c0777145a5730b57726a63bb6898e2`) |
| `nanoda` reference baseline | `Checked 52 declarations with no errors` (`rc=0`) |
| Ingested `OMEV02` slab | `data/pilots/nat_add_comm_v4331.omev2` (`32,768 B`, SHA-256 `013aa8792cac14bca967d4d7cf77da7ce9021b189d971635bef94887852f09c0`) |
| Canonical `slab_merkle_root` | `ef783067fd381f957740012d44307451b54e62c577962c5151d046417ee87090` |
| Exact `--inventory` | `names=247 levels=16 lvl_lists=126 exprs=839 decls=52 blobs=821 feature_mask=0xab axiom_mask=0x0` (`axiom=0 def=25 thm=5 opaque=0 quot=0 ind=7 ctor=8 rec=7`) |
| Storage & determinism checks | `evidentia_store inspect` `PASS` (`OMEV02_STORAGE_VALID`), `roundtrip` byte-exact, re-ingest byte-identical |
| `evidentia_kernel_v2` status | `OMEV02_KERNEL_V2_REJECT rc=85` (`REJECT_UNSUPPORTED` on `feature_mask=0xab`: `ORDINARY_IND`, `PROJ_ETA`, `K_REDUCTION` scheduled for M1C) |
| Ingestor negative controls | `--neg-malformed-json` (`rc=74`), `--neg-unknown-key` (`rc=85`), `--neg-bad-ref` (`rc=74`) |

## 4. Reproducible Verification Commands

```sh
# 1. Zero-Lean standalone reproduction (command -v lean absent from PATH)
env PATH=/usr/bin:/bin bash scripts/gate_all.sh --no-lean --skip-gpu

# 2. Full CPU + Lean dual-check + M1B + M2A + receipt linter + SHA256SUMS gate
bash scripts/gate_all.sh --skip-gpu
```
