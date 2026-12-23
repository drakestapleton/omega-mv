# Milestone 1C: `OMEV02` Inductives, Derived Recursors, `Quot`, `Proj`/`Eta`, and Zero-Lean Replay Receipt

- **Repository:** `omega-evidentia` (`main`, post-M1B+M2A `c2326dc`)
- **Date:** 2026-12-12
- **Author:** M. Drake Stapleton (`ORCID 0009-0002-6890-7111`)
- **Execution Scope:** `CPU_ONLY` (zero GPU touch)
- **Lean 4 Audit Metadata:** `sorry_count: 0`, `native_decide_count: 0`, `axioms: [Quot.sound]` (0 axioms on `Init / Nat.add_comm` `52/52`; `Quot.sound` only on `Quot` pilot `8/8`, matching `nanoda` `52/52` and `8/8`), `broken-model negative controls: 21 refuted` (`12` M1B + `8` M1C `evidentia_kernel_v2` CLI controls `rc=71..85` plus `1` planted 1-byte mutation on `nat_add_comm_v4331.omev2` `rc=74`)
- **Honest Scope Boundary:** `build/evidentia_kernel_v2` (`8b6dd782...`) verifies ordinary single inductives, independently derived recursors, iota and K-like reduction, `EX2_PROJ` / structure `Eta`, `Quot` reduction, and `Nat` / `String` literals from scratch with zero Lean on `PATH`. Mutual, nested, and reflexive inductives (`FEAT_MUTUAL_NESTED_IND`, `numNested > 0` or `all.len > 1`) remain honestly failed closed (`rc=85`, `REJECT_UNSUPPORTED`, verified by `--neg-unsupported-ind`) until **M1D**.

## What This Unlocks

For the first time, real exported Lean 4.33.1 theorem closures (`52/52` declarations for `Init / Nat.add_comm` and `8/8` declarations for the `Quot` pilot) replay from scratch inside a single zero-recursion Pure Seeded `OM-2` binary (`build/evidentia_kernel_v2`) with **zero Lean installed** (`env PATH=/usr/bin:/bin`), matching the independent `nanoda` checker declaration-for-declaration. Every recursor is derived independently from the inductive declaration rather than trusted from the slab, strict positivity (`rc=78`) and large-elimination (`rc=79`) rules are enforced, and any 1-byte tamper of a live pilot slab is rejected (`rc=74`).

## 1. Compiler, Inspector & Binary Pins

| Artifact | Verification |
|---|---|
| Pinned `omc` | `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` |
| `src/evidentia_kernel_v2.om` | `9,060` lines, SHA-256 `1d3287c9d542e317e10962f29ba60846b34fcb8ade7aea2d1bb947804e87ca2f` |
| `omega-inspector scan --strict --json` | `CLEAN`, `rc=0`, `functions=193`, `edges=527`, `call_cycles=0`, `reg_over=0`, `param_over6=0` |
| `build/evidentia_kernel_v2` | `290,008 B`, SHA-256 `8b6dd782e862be093828be5ea4089dbb8743bc7d744598f37cb7f90b6dd3087c` |
| `src/evidentia_kernel.om` (M0), `src/evidentia_store.om` (M1A), `src/evidentia_l4e_ingest.om` (M2A) | Untouched (`0e664d3d...`, `f209d9c7...`, `759b4b79...`) |

## 2. Zero-Lean Independent Replay of Lean 4.33.1 Pilots

Both pilots were verified under `env PATH=/usr/bin:/bin` (confirming `command -v lean` is absent) and cross-checked against `nanoda`:

| Pilot | Source NDJSON | Canonical `OMEV02` Slab | `slab_merkle_root` | `nanoda` | `evidentia_kernel_v2` (Zero-Lean) |
|---|---|---|---|---|---|
| `Init / Nat.add_comm` (`52` decls, `axiom_mask=0x0`) | `data/pilots/nat_add_comm_v4331.ndjson` (`60,699 B`, `adb0266bee0bf251af66fe9e08cc103e54c0777145a5730b57726a63bb6898e2`) | `data/pilots/nat_add_comm_v4331.omev2` (`32,768 B`, `013aa8792cac14bca967d4d7cf77da7ce9021b189d971635bef94887852f09c0`) | `ef783067fd381f957740012d44307451b54e62c577962c5151d046417ee87090` | `Checked 52 declarations with no errors` (`rc=0`) | `OMEV02_KERNEL_V2_PASS profile=1 decls=52` (`rc=0`) |
| `Quot` pilot (`8` decls, `feature_mask=0x93`, `axiom_mask=0x4`, `INVENTORY axiom=1 def=0 thm=0 opaque=0 quot=4 ind=1 ctor=1 rec=1`) | `data/pilots/quot_pilot_v4331.ndjson` (`7,138 B`, `138` lines, `b5d090890715e38d3f76ae4e615dabe1913c84ca32db8c965fbaa1d8386085ae`) | `data/pilots/quot_pilot_v4331.omev2` (`4,192 B`, `bf62b041202ed8aca737f7e79517db0ef2a7576c6d7773a37eafeb2eac7d52dc`) | `44eb77c5d35fce8eefea784f403bfc541e11973fa7b5b4f8a2aa449fb7eb5e10` | `Checked 8 declarations with no errors` (`rc=0`) | `OMEV02_KERNEL_V2_PASS profile=1 decls=8` (`rc=0`) |

- Determinism: re-ingesting `quot_pilot_v4331.ndjson` with `build/evidentia_l4e_ingest` and round-tripping with `build/evidentia_store` are bit-exact against `data/pilots/quot_pilot_v4331.omev2`.
- Recursor bit-flag convention: `DECL_REC` uses `flags & 1` for `isUnsafe` and `flags & 2` for `k` (K-like reduction), matching `src/evidentia_l4e_ingest.om`.

## 3. Adversarial Negative Controls (21/21 Refuted)

All 12 M1B controls remain green (`--neg-unsupported-ind` now specifically tests `numNested > 0` for M1D, `rc=85`), plus 8 new M1C CLI controls and 1 live 1-byte slab tamper test:

- `--neg-non-strict-pos`: `rc=78` (non-strictly-positive inductive rejected)
- `--neg-large-elim`: `rc=79` (illegal large elimination from non-subsingleton `Prop` into `Type` rejected)
- `--neg-forged-rec`: `rc=76` (forged recursor disagreeing with independently derived recursor rejected)
- `--neg-bad-k-flag`: `rc=75` (illegal K-like reduction flag on non-K inductive rejected)
- `--neg-bad-ctor-ret`: `rc=75` (constructor not returning its parent inductive rejected)
- `--neg-bad-proj-idx`: `rc=75` (out-of-range or invalid structure projection index rejected)
- `--neg-forged-quot`: `rc=75` (malformed or spoofed `Quot` primitive declaration rejected)
- `--neg-univ-ind-escape`: `rc=75` (inductive constructor universe escaping target sort rejected)
- `--neg-unsupported-ind` (`numNested > 0`): `rc=85` (mutual/nested inductives remain fail-closed until M1D)
- Planted 1-byte mutation at offset `200` of `data/pilots/nat_add_comm_v4331.omev2`: `rc=74` (`K_ERR_CORRUPT`)

## 4. Reproducible Verification Commands

```sh
# 1. Zero-Lean standalone reproduction (command -v lean absent from PATH)
env PATH=/usr/bin:/bin bash scripts/gate_all.sh --no-lean --skip-gpu

# 2. Full CPU + Lean dual-check + M1C replay + receipt linter + SHA256SUMS gate
bash scripts/gate_all.sh --skip-gpu
```
