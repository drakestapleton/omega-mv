# Milestone 1D: `OMEV02` Reflexive, Mutual & Nested Inductives and 20-Family Adversarial Suite Receipt

- **Repository:** `omega-evidentia` (`main`, post-M1C `ec0fe30`)
- **Date:** 2026-12-12
- **Author:** M. Drake Stapleton (`ORCID 0009-0002-6890-7111`)
- **Execution Scope:** `CPU_ONLY` (zero GPU touch)
- **Lean 4 Audit Metadata:** `sorry_count: 0`, `native_decide_count: 0`, `axioms: [Quot.sound]` (0 axioms on `Init / Nat.add_comm` `52/52` and M1D advanced pilot `53/53`; `Quot.sound` only on `Quot` pilot `8/8`, matching `nanoda` `52/52`, `53/53`, and `8/8`), `broken-model negative controls: 38 refuted` (`36` `evidentia_kernel_v2` CLI controls covering all `20` rule-oriented adversarial families plus `2` planted 1-byte pilot slab mutations `rc=74`)
- **Honest Scope Boundary:** `Profile 1` (`LEAN4_CIC`) now verifies ordinary, reflexive, mutual, and nested inductives plus `Quot`, `Proj`/`Eta`, `Nat`/`String` literals, and `EX2_MDATA` from scratch with zero Lean on `PATH`. Unsafe and partial declarations (`rc=85`) and non-Profile-1 logic profiles (`Metamath`, `HOL`, `Coq`, scheduled for M4B/M4D+) remain honestly failed closed (`rc=85`). Full `yang` (`v4.32.0`) 1,337-file corpus replay is scheduled next in **M2B**.

## What This Unlocks

`build/evidentia_kernel_v2` now covers the full Lean 4 inductive kernel surface inside one zero-recursion Pure Seeded `OM-2` binary (`call_cycles=0`), independently deriving primary and auxiliary recursors for reflexive (`RTree`), mutual (`MEven`/`MOdd`), and nested (`NRose` over `MList`, via Lean 4's nested-to-mutual reduction) inductives with zero trust in exported recursor rules. Every one of the 20 adversarial soundness families from the adversarial review is exercised by live executable negative controls in `scripts/gate_all.sh`, clearing the exact kernel prerequisite for **M2B** (`yang` 1,337-file corpus replay).

## 1. Compiler, Inspector & Binary Pins

| Artifact | Verification |
|---|---|
| Pinned `omc` | `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` |
| `src/evidentia_kernel_v2.om` | `10,899` lines, SHA-256 `e5128e131d469123a0605c9af5fda1c134ef64ec47288c95fb46861f46fcf00b` |
| `evidentia_kernel_v2` (`omega-inspector --strict`) | `CLEAN`, `rc=0`, `functions=216`, `edges=652`, `call_cycles=0`, `reg_over=0`, `param_over6=0` |
| `build/evidentia_kernel_v2` | `371,312 B`, SHA-256 `d5211fa12d506cbd4290b7aec6e73002d728fc690484e8e0bec8433d5059dc16` |
| `src/evidentia_l4e_ingest.om` | `5,079` lines, SHA-256 `2cfb3a1ec961cad23450f37f7838ac3f9fc6f54a5883584b3fe1e51f52cb2431` |
| `evidentia_l4e_ingest` (`omega-inspector --strict`) | `CLEAN`, `rc=0`, `functions=143`, `edges=458`, `call_cycles=0`, `reg_over=0`, `param_over6=0` |
| `build/evidentia_l4e_ingest` | `110,108 B`, SHA-256 `9e58ad6af8e537c7f14d868b053ce4c66d74528d5921daf1f741e5301b556735` |
| `src/evidentia_kernel.om` (M0) & `src/evidentia_store.om` (M1A) | Untouched (`0e664d3d...`, `f209d9c7...`) |

## 2. Zero-Lean Independent Replay of All 3 Lean 4.33.1 Pilots

All three pilots replay from scratch under `env PATH=/usr/bin:/bin` (`command -v lean` absent) and match `nanoda_bin` declaration-for-declaration:

| Pilot | Source NDJSON | Canonical `OMEV02` Slab | `slab_merkle_root` | `nanoda_bin` | `evidentia_kernel_v2` (Zero-Lean) |
|---|---|---|---|---|---|
| `Init / Nat.add_comm` (`52` decls, `axiom_mask=0x0`) | `data/pilots/nat_add_comm_v4331.ndjson` (`60,699 B`, `adb0266b...`) | `data/pilots/nat_add_comm_v4331.omev2` (`32,768 B`, `013aa879...`) | `ef783067fd381f957740012d44307451b54e62c577962c5151d046417ee87090` | `Checked 52 declarations with no errors` (`rc=0`) | `OMEV02_KERNEL_V2_PASS profile=1 decls=52` (`rc=0`) |
| `Quot` pilot (`8` decls, `axiom_mask=0x4`) | `data/pilots/quot_pilot_v4331.ndjson` (`7,138 B`, `b5d09089...`) | `data/pilots/quot_pilot_v4331.omev2` (`4,192 B`, `bf62b041...`) | `44eb77c5d35fce8eefea784f403bfc541e11973fa7b5b4f8a2aa449fb7eb5e10` | `Checked 8 declarations with no errors` (`rc=0`) | `OMEV02_KERNEL_V2_PASS profile=1 decls=8` (`rc=0`) |
| `M1D Advanced` (`RTree` reflexive + `MEven`/`MOdd` mutual + `NRose` nested: `rtree_depth_thm`, `meven_thm`, `modd_thm`, `nrose_thm`; `53` decls, `feature_mask=0xaf`, `axiom_mask=0x0`, `INVENTORY axiom=0 def=14 thm=4 opaque=0 quot=0 ind=10 ctor=14 rec=11`) | `data/pilots/m1d_advanced_v4331.ndjson` (`50,532 B`, `42d31f185696485fd93162b3997afa46060d4180629bd79f32f0e8d85c43003f`) | `data/pilots/m1d_advanced_v4331.omev2` (`26,244 B`, `6ee088df37f50de72c0ae4d621e1aac95d036ccf784de7894746d4268b1c2321`) | `bede506562e3641b24122d788d5a3d7b14f56f0fc11a71238a30d199a6f31b6a` | `Checked 53 declarations with no typechecker errors` (`rc=0`, `permitted_axioms=[]`) | `OMEV02_KERNEL_V2_PASS profile=1 decls=53` (`rc=0`) |

- Backward compatibility: re-ingesting `nat_add_comm_v4331.ndjson` and `quot_pilot_v4331.ndjson` with updated `build/evidentia_l4e_ingest` produces byte-identical `.omev2` slabs (`diff -q` PASS).

## 3. Full 20-Family Rule-Oriented Adversarial Suite (36 Kernel v2 CLI Controls + 2 Live Tampers + Store Controls)

| # | Adversarial Family | Executable Control(s) in `scripts/gate_all.sh` | Verified Exit Code(s) |
|---:|---|---|---|
| 1 | Declaration admission | `--neg-ill-typed-def`, `--neg-unsafe-decl`, `--neg-mdata-ill-typed` | `76`, `85`, `76` |
| 2 | Axioms | `--neg-spoof-propext`, `--neg-spoof-choice` | `73`, `73` |
| 3 | Arithmetic | `--neg-nat-lit-mismatch` (`2^64 = 0`), `--selftest-bigint` | `76`, `0` |
| 4 | Universes | `--neg-bad-univ-eq`, `--neg-bad-univ-arity`, `--neg-univ-ind-escape` | `76`, `75`, `75` |
| 5 | Binding | `--neg-dangling-bvar`, `--neg-capture-subst` | `75`, `76` |
| 6 | Dependencies | `--neg-undecl-const`, `--neg-dup-decl` | `75`, `75` |
| 7 | Opaques | `--neg-opaque-bad-body`, `--neg-opaque-unfold` | `76`, `76` |
| 8 | Inductives | `--neg-non-strict-pos`, `--neg-mutual-neg-pos`, `--neg-nested-neg-pos`, `--neg-unsupported-ind` (`isUnsafe=1`) | `78`, `78`, `78`, `85` |
| 9 | Constructors | `--neg-bad-ctor-ret` | `75` |
| 10 | Recursors | `--neg-forged-rec`, `--neg-bad-k-flag`, `--neg-forged-mutual-rec`, `--neg-forged-nested-rec` | `76`, `75`, `76`, `76` |
| 11 | Elimination | `--neg-large-elim` | `79` |
| 12 | Projections | `--neg-bad-proj-idx`, `--neg-proj-non-struct` | `75`, `75` |
| 13 | Proof irrelevance | `--neg-proof-irrel-leak` | `76` |
| 14 | Quotients | `--neg-forged-quot` | `75` |
| 15 | Literals | `--neg-bad-str-lit`, `evidentia_store --neg-noncanon-nat` | `76`, `74` |
| 16 | Caching | `--neg-cache-ctx-poison` | `76` |
| 17 | Binary encoding | `evidentia_store --neg-corrupt-magic` .. `--neg-overflow-len` (`9` controls) | `74` |
| 18 | Resources | `--neg-step-budget` | `80` |
| 19 | Assumptions | `--neg-sorry`, `--neg-transitive-sorry`, `--neg-natdec`, `--neg-trust-compiler` | `71`, `71`, `72`, `77` |
| 20 | Hash identity | `evidentia_store --neg-bad-merkle`, `--neg-bad-sha256`, `m1c_neg_tampered_pilot`, `m1d_neg_tampered_advanced` | `74`, `74`, `74`, `74` |

## 4. Reproducible Verification Commands

```sh
# 1. Zero-Lean standalone reproduction (command -v lean absent from PATH)
bash scripts/gate_cpu_nolean.sh

# 2. Full CPU + Lean dual-check + M1D replay + receipt linter + SHA256SUMS gate
bash scripts/gate_all.sh --skip-gpu
```
