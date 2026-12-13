# Milestone A0 Receipt: Omega Artisan Operation Inventory, Contracts, and `OMAR01` Capsules

## What This Unlocks

Before any automated synthesis or algebraic construction engine can safely build new mechanisms out of verified parts, every allowed construction move needs a hard, machine-checked contract. Milestone A0 establishes the complete 13-operation Omega Artisan inventory (`WEAVE`, `BRAID`, `KNIT`, `CROCHET`, `FORGE`, `TEMPER`, `ALLOY`, `CAST`, `SEPARATE`, `CATALYZE`, `DARN`, `FOLD`, `SYNTHESIZE`) with zero Python, zero C/gcc, zero Node scaffolding in the gate, and zero Lean in the proof path:

1. **Normative Specification and Machine-Parseable Inventory (`spec/omega-artisan-a0.md`, `spec/artisan-ops.tsv`):** Defines the constrained closure `R = Closure_C(F)`, all 13 operations (`opcodes 1..13`), arity bounds, required `OM4C01` capability contract fields, 4-channel Witness `(P, N, R_alg, R_trunc)` and 8-bit `ObserverMask` preservation floors, strict `INDIVIDUAL` retention dominance, explicit obstruction codes (`81..93`), and the canonical 128-byte `OMAR01` binary recipe capsule layout (`OMAR01\0\0` magic, verified zero collision against `aien-architecture-mv/registry/MAGIC_REGISTRY.tsv`).
2. **Pure Seeded OM-2 Validator and Capsule Engine (`seed/ng/om4/artisan_spec_check.om`):** Compiled by pinned `seed/out/omc` into a standalone `26,640 B` AArch64 static ELF. Parses `spec/artisan-ops.tsv` directly, emits all 13 canonical 128-byte `OMAR01` capsules bound to 32-byte `OM4C01` hashes and FNV-1a 64-bit checksums, verifies bit-exact round-trip decode, and enforces fail-closed refusal across 12 positive/negative checks (`rc=71/72/73/74`).
3. **Native Zero-Lean `OMEV01` Proof Slab (`docs/evidence/artisan-a0/artisan_a0_contracts.omev`):** 16 native Artisan A0 contract theorems compiled by unforked `evidentia_frontend emit` and verified by unforked `evidentia_kernel --verify` (`used_axioms=NONE`, `lean_checked=0`), paired with two broken-model negative `.espec` controls refused with `rc=76` and a 1-bit slab tamper control refused with `rc=74`.

## Scope, Effect, and Audit Verdicts

- **Effect:** `100% (8 of 8)` Milestone A0 gate checks passing via `sh tests/artisan/gate_a0.sh`.
- **Execution Scope:** `CPU_ONLY` (DGX Spark Grace ARM64 CPU). **GPU Qualification:** `verdict: NOT_RUN` (`CPU_ONLY`, `XID_DELTA=0`; Milestone A0 is a specification, pure-OM-2 validator, binary wire capsule, and native `OMEV01` proof contract gate requiring no GPU kernel execution).
- **Zero-Lean Proof Oracle (`evidentia_kernel --verify`):** `EVIDENTIA_KERNEL_VERIFY: PASS thms=16 inds=2 axioms_mask=0x0000000000000000 used_axioms=NONE kernel_sha256=0e664d3d3f6fd46e84827787ae446e7ca0c2f436aebf121c8f967574a6057cc8 proof_sha256=84c8e760cd3b3cefa6e018789c2eb9a69c885f34d41e78c464517f6d70589230` (`lean_checked=0`, zero Lean binaries invoked).
- **Static Inspection (`~/.local/bin/omega-inspector scan --strict --json seed/ng/om4/artisan_spec_check.om`):**
  - `verdict: "CLEAN"`, `rc: 0`, `functions: 52`, `edges: 107`, `max_regs: 15`, `reg_over: 0`, `spill_regs: 0`, `param_over6: 0`, `decl_after_fn: 0`, `nested_new: 0`, `long_ident: 0`, `eager_bounds: 0`, `unbounded_while: 0`, `witt_xor_guard: 0`, `call_cycles: 0`, `zeon_retry_trap: 0`, `err16_syntax: 0`, `err11_ambig: 0`, `err9_params: 0`, `err25_target: 0`.
- **Frozen Seed and License Integrity:**
  - `seed/out/omc` SHA-256: `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` (untouched)
  - `LICENSE` (`Apache-2.0 WITH LLVM-exception`) SHA-256: `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` (untouched, `NOTICE` preserved)

## Verified Artifact Digests (SHA-256)

| Artifact | Size (B) | SHA-256 |
| :--- | ---: | :--- |
| Compiled `artisan_spec_check` ELF (`seed/out/omc`) | 26,640 | `a63d379bbcfd5e4858e0f3f877377f46eafd3f6de602ca7d50389ad1031ed28f` |
| `spec/omega-artisan-a0.md` | spec | `341b31645e0011d836ea1019d98d49c96bf1f1eca10d725f3c1cc2b9e4079159` |
| `spec/artisan-ops.tsv` | 13 ops | `6f4f999b201117e0713a63a453e7cc4895dce3b8f4d7d40e318908fa176d5fe4` |
| `seed/ng/om4/artisan_spec_check.om` | Pure OM-2 | `95d12308c6d180cb9206838840620129a36376d97ea161bf88161629993ad1e8` |
| `tests/artisan/gate_a0.sh` | POSIX sh | `6e05e910d81627bd35c7d7062cd36e323a0636db1195941a4ace070f80e7762f` |
| `docs/evidence/artisan-a0/artisan_a0_contracts.espec` | 16 thms | `883ff3a225f0e45b2155ff2afdd7ea6708f97dafd655b74e00a1a0db2a9eb9c5` |
| `docs/evidence/artisan-a0/artisan_a0_contracts.omev` | 24,792 | `84c8e760cd3b3cefa6e018789c2eb9a69c885f34d41e78c464517f6d70589230` |
| `docs/evidence/artisan-a0/neg_broken_arity.espec` | neg ctrl 1 | `cb803d6ccc13750ec162ef721db012a8d90a830b1354cc2b3150c027032c0926` |
| `docs/evidence/artisan-a0/neg_broken_agg_to_indiv.espec` | neg ctrl 2 | `fa48cb146503522b952566a9b5724e30356f4ba136c125d0aa3fc7a6ac6d84c1` |

## Deterministic 128-Byte `OMAR01` Capsule Digests (`chain_fnv64=0x0ebe84646550ed0d`)

| Opcode | Operation | Capsule File | Bytes | SHA-256 |
|---:|---|---|---:|---|
| `1` | `WEAVE` | `op_01.omar` | 128 | `619b9de2f11e6c858ba491a52f1c19ed052f1283b23834fcf7ceaa040beabe58` |
| `2` | `BRAID` | `op_02.omar` | 128 | `28be9139b87f704f40dbd2330ff61fa0c42c1377e5bf5021aa671cf863173da0` |
| `3` | `KNIT` | `op_03.omar` | 128 | `6672d0452f63d94e2478a2011d08e21d21563387405d40ba36765ef0b7b5021c` |
| `4` | `CROCHET` | `op_04.omar` | 128 | `acc5c0b5136d869246d5419a078f89841e80e6b158cea889585fb2a982d8230c` |
| `5` | `FORGE` | `op_05.omar` | 128 | `943899627889d3a781df592e9812069ee7443d728003e995724c2f49e8659411` |
| `6` | `TEMPER` | `op_06.omar` | 128 | `c35a9c83e38c1548c1281c540e9baf6404ad9a29d55a80e3d864747bd6ed85f7` |
| `7` | `ALLOY` | `op_07.omar` | 128 | `66fe1b419f74b11483c74dd3903b1c329a93ec860a35581d7c15436c8130d2d7` |
| `8` | `CAST` | `op_08.omar` | 128 | `39a2906186a2da1f579ae1fe1f77d660e6a7d15bc52de5f848d2f74e2e77fbab` |
| `9` | `SEPARATE` | `op_09.omar` | 128 | `c9015932e3803f04f9d1ee34908997862a1129e9bc226b8e4c37b485e630b606` |
| `10` | `CATALYZE` | `op_10.omar` | 128 | `edcf1f640b3231a848cab8b2ca5fe2cebe10a29c7a7dffa668ab95274aae38f6` |
| `11` | `DARN` | `op_11.omar` | 128 | `f340736f17bee39c797eb051000d16c557349d72d850234b3d7f4910011bc9ad7` |
| `12` | `FOLD` | `op_12.omar` | 128 | `e8b00c4d39019a0f276973ce69ec0325f7dc145361d495966a2904f52a3d6544` |
| `13` | `SYNTHESIZE` | `op_13.omar` | 128 | `06775968bb333196bc3f1353861db5455f4039b6b06f012e42929639533eaed2` |

## Positive and Negative Control Verification Matrix

| Control | Mode / Input | Expected Exit | Observed Exit | Outcome |
| :--- | :--- | ---: | ---: | :--- |
| Validator selftest | `artisan_spec_check --selftest` | `0` | `0` | `ARTISAN_A0_SELFTEST_PASS checks=6/6` |
| Inventory validation | `artisan_spec_check --check-tsv spec/artisan-ops.tsv` | `0` | `0` | `ARTISAN_TSV_VALID ops=13 opmask=0x3ffe` |
| 13x `OMAR01` round-trip | `artisan_spec_check --emit-all` + `--verify-omar` | `0` | `0` | `13/13` bit-exact deterministic 128B capsules |
| Neg 1: unknown opcode | `--neg-unknown-op`, TSV `opcode=0`, TSV `opcode=14` | `71` | `71` | Refused fail-closed |
| Neg 2: missing preservation | `--neg-zero-preserve`, TSV `obs_mask_req=0`, TSV `retention_mode=1` | `72` | `72` | Refused fail-closed (aggregate-only blocked) |
| Neg 3: tampered/truncated capsule | `--neg-tamper-omar`, 1-byte `dd` tamper, 64B truncated `.omar` | `73` | `73` | Refused fail-closed |
| Neg 4: malformed TSV | `--neg-bad-tsv`, duplicate opcode `1`, `min=6 > max=2` | `74` | `74` | Refused fail-closed |
| Native `OMEV01` positive | `evidentia_kernel --verify artisan_a0_contracts.omev` | `0` | `0` | `PASS thms=16 used_axioms=NONE lean_checked=0` |
| Native `OMEV01` neg 1 | `neg_broken_arity.espec` -> `evidentia_kernel --verify` | `76` | `76` | Broken arity model refused |
| Native `OMEV01` neg 2 | `neg_broken_agg_to_indiv.espec` -> `evidentia_kernel --verify` | `76` | `76` | False agg-to-indiv claim refused |
| Native `OMEV01` neg 3 | 1-bit tampered `artisan_a0_contracts.omev` -> `evidentia_kernel --verify` | `74` | `74` | Slab checksum tamper refused |

## Reproduction Commands

```sh
timeout --kill-after=10s 120s sh tests/artisan/gate_a0.sh
shasum -a 256 -c docs/evidence/artisan-a0/SHA256SUMS.txt
node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js spec/omega-artisan-a0.md docs/evidence/artisan-a0/A0_RECEIPT.md
```
