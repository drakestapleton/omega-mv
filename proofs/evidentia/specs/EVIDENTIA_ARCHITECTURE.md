# Omega Evidentia Architecture Specification

Version: 1.0
Status: Canonical (Milestone 1)
License: Apache-2.0 WITH LLVM-exception

## 1. Purpose and What This Unlocks

Omega Evidentia is a standalone, pure seeded Omega (OM-2) proof kernel, dual-check verification engine, epistemic certificate layer, and silicon-unity proof stack. It separates what is mathematically proven from what is empirically measured, keeping the Trusted Computing Base (TCB) tiny, auditable, and strictly free of C, Python, network I/O, or dataset I/O.

What this unlocks:
- Every mathematical claim is verified by a tiny, single-binary, zero-recursion Pure-OM-2 deductive kernel (`evidentia_kernel`) over a strict binary proof format (`OMEV01`).
- Every dual-checked specification (`.espec`) compiles to both `OMEV01` and Lean 4, and an independent semantic AST verifier refuses `DUAL_VERIFIED` on any subtle semantic drift (such as flipping `>=` to `>`).
- Empirical claims, dataset fingerprints, critique statuses, and interval uncertainty are tracked orthogonally in `evidentia_cert` and `evidentia_reval`, so swapping a dataset breaks empirical certificates without corrupting mathematical soundness, and discovering a kernel bug automatically quarantines and re-validates affected history.
- Untrusted high-throughput proof search on 48-SM Blackwell GB10 silicon (`evidentia_gb10_search`) outputs raw `OMEV01` proofs that the tiny CPU kernel verifies from scratch.

## 2. Strict TCB Boundary

| Component | Path | In TCB? | Allowed I/O | Role |
|---|---|---|---|---|
| Tiny Deductive Kernel | `src/evidentia_kernel.om` -> `build/evidentia_kernel` | YES (only TCB binary) | Read `.omev` file or `--lean4export` stdin, self-hash `/proc/self/exe`, write stdout and `--emit-manifest` | Verify `OMEV01` checksums, inductives (strict positivity, large-elim), CIC types, WHNF/defeq, Farkas certificates, transitive axioms |
| Frontend & Dual-Emitter | `src/evidentia_frontend.om` -> `build/evidentia_frontend` | NO (untrusted) | Read `.espec`, `.omev`, `.lean`; invoke `evidentia_kernel` and `lean` | Elaborate `.espec` -> `OMEV01` + Lean 4; independent semantic AST dual-check (`verify-dual`) |
| Epistemic Certificate Layer | `src/evidentia_cert.om` -> `build/evidentia_cert` | NO (empirical layer) | Read datasets, manifests, critiques; seal/verify `.omec` | 3-axis diamond lattice GLB, critique conditionals, interval-crossing `INCONCLUSIVE`, anti-promotion guard |
| Re-Validation Engine | `src/evidentia_reval.om` -> `build/evidentia_reval` | NO (ledger layer) | Read/append ledger TSV; invoke patched `evidentia_kernel` | Append-only hash-chained ledger, quarantine and transitive revocation on kernel bug |
| Interval Core & GB10 Silicon | `src/evidentia_interval_core.om`, `src/evidentia_gb10_*.om` | NO (compute/search) | Pure Q28 intervals, VFIO IPC shm, emit `.omev` | Outward-rounded interval arithmetic, 48-SM SM121 parity, untrusted parallel proof search |
| OMEV02 Storage & Merkle Codec | `src/evidentia_store.om` -> `build/evidentia_store` | NO (untrusted storage) | Read/write `.omev2` slabs via bounded `mapnew` / `pread` | Untrusted `OMEV02` binary framing, canonical encoding, and SHA-256 Merkle DAG integrity validation (`OMEV02_STORAGE_VALID`; NO logical proof acceptance) |
| OMEV02 Deductive Kernel v2 | `src/evidentia_kernel_v2.om` -> `build/evidentia_kernel_v2` | YES (OMEV02 TCB binary) | Read `.omev2` slabs via bounded `mapnew` / `pread`, self-hash `/proc/self/exe`, write stdout | Standalone zero-recursion `OMEV02` deductive kernel: O(1) hash-indexed `env_lookup` + 64-bit `NameHash` fast-path, algebraic universe decision procedure, arbitrary-precision `Nat` (`Nat.gcd`), DAG dedup/memoization, DTT core, ordinary + reflexive + mutual + nested inductives (Lean 4 nested-to-mutual expansion, strict positivity `rc=78`, large-elim `rc=79`), independently derived recursors + iota/K-like reduction, `EX2_PROJ`/structure `Eta`, `Quot`, `Nat`/`String` literals, declaration safety/reducibility hints/`EX2_MDATA` policies, full 20-family 36-control adversarial CLI suite, and verified real `yang` `v4.32.0` replay (`1,615/1,615` `SU3FoldedGrid` + `4,814/4,814` `29/29` pure-Lean `yang` modules) |
| Lean4Export Ingestor | `src/evidentia_l4e_ingest.om` -> `build/evidentia_l4e_ingest` | NO (untrusted translator) | Stream `lean4export` v3.1.0 NDJSON -> write canonical `.omev2` slabs | Untrusted streaming NDJSON parser, decimal-to-canonical-LE `Nat` converter, feature/axiom mask derivation, and Merkle slab emitter |
| Bazinga OMZA01 Sync Bridge | `src/evidentia_bazinga_sync.om` -> `build/evidentia_bazinga_sync` | NO (untrusted sync bridge) | Invoke `evidentia_kernel_v2` and `bazinga` `bin/zinga` via `fork`/`execprog`/`waitpid` | Non-TCB proof-gated `OMEV02 <-> OMZA01` slab publisher (`publish-slab`), zero-trust post-sync replay (`verify-projected`), and monotonic signed `176B` `OMQT01` quarantine bridge (`quarantine-actor`); keeps `evidentia_kernel_v2` 100% network-free |

Hard invariants:
1. `evidentia_kernel` performs ZERO dataset reads, ZERO network syscalls, ZERO subprocess spawns, and ZERO recursion (`call_cycles=0`, `omega-inspector scan --strict --json` verdict `CLEAN`).
2. `evidentia_kernel` enforces bounded expanded arenas (`MAX_EXP=65536`, `MAX_LVL=4096`, `MAX_IND=512`, `MAX_DECL=2048`, `MAX_CTX=256`) with loud non-zero rejection (`rc=80`) on capacity breach and zero silent truncation.
3. No empirical measurement or replication can ever upgrade an empirical claim into a mathematical theorem.

## 3. Deductive Logic and Soundness Policy

`evidentia_kernel` checks a Calculus of Inductive Constructions (CIC) core extended with exact closed `Nat`/`Bool`/`Int` iota reduction and exact linear integer Farkas certificate checking:

- **Universe Levels**: `Zero`, `Succ`, `Max`, `IMax`, `Param` with iterative concrete/structural equality.
- **Dependent Expressions**: `BVar`, `FVar`, `Sort`, `Const`, `App`, `Lam`, `ForallE`, `LetE`, inductive references (`Ind`, `Ctor`, `Rec`), exact closed arithmetic/boolean primitives, and `Farkas` linear combination certificates.
- **General Inductive Types**:
  - **Strict Positivity (`rc=78`)**: Every constructor of inductive `I` must return an application headed by `I`, and `I` may never occur negatively (to the left of a function arrow inside any constructor argument type). Non-strictly-positive definitions such as `Bad : (Bad -> Prop) -> Bad` are hard-rejected.
  - **Large-Elimination Restriction (`rc=79`)**: An inductive living in `Prop` (level 0) may only eliminate into `Type` (level > 0) if it is a subsingleton (0 constructors, or 1 constructor whose non-parameter arguments all live in `Prop`). Multi-constructor `Prop` inductives (such as `Or`) and `Prop` inductives with `Type` data arguments (such as `Exists`) are refused when eliminating into `Type`.
- **Linear Integer Farkas Certificates**:
  - A `Farkas` proof node supplies non-negative integer multipliers `(c0, m_0..m_7)` and a target inequality `G >= 0` (or `False`).
  - The kernel converts each active linear inequality hypothesis `H_h` and the goal `G` into canonical integer coefficient vectors over active `Int` variables and verifies the exact algebraic identity `G == c0 + sum_h m_h * H_h` (or `c0 + sum_h m_h * H_h == -1` for `False`).
  - Zero search occurs in the kernel; every coefficient mismatch is rejected with `rc=76`.
- **Checked Non-Wrapping Arithmetic (`rc=83`)**:
  - All closed `Nat` (`u64`), `Int` (`i64`), and `Farkas` linear integer accumulations are checked for overflow before execution. Any overflow sets `kArithOvf` and fails closed with `rc=83` (`K_ERR_ARITH_OVF`) rather than wrapping or trapping.
- **Full Declaration Type & Definition Checking**:
  - Every declaration (`DECL_AXIOM`, `DECL_DEF`, `DECL_THEOREM`) must have a well-typed `type_expr : Sort _` (`rc=75` otherwise), and both `DECL_DEF` and `DECL_THEOREM` bodies must type-check against their declared types (`rc=75`/`rc=76`).
- **Default-Zero Axiom Policy**:
  - Default `axiom_optin_mask = 0` (zero extra axioms allowed).
  - Explicit audited opt-ins in `OMEV01` are permitted ONLY for:
    - Bit 0 (`0x1`): `propext` (enforced to match the exact canonical schema `forall (a b : Prop), (a -> b) -> (b -> a) -> Eq Prop a b`; spoofed axiom types are rejected with `rc=73`)
    - Bit 1 (`0x2`): `Classical.choice` (reserved for `OMEV02` once `Nonempty` is built in; rejected with `rc=73` in `OMEV01`)
    - Bit 2 (`0x4`): `Quot.sound` (reserved for `OMEV02` once `Quot` is built in; rejected with `rc=73` in `OMEV01`)
  - Axiom usage is propagated across the full transitive dependency chain of every declaration.
  - Any unopted, spoofed, or custom axiom is rejected (`rc=73`). `sorryAx` (`rc=71`), `Lean.ofReduceBool` / `native_decide` (`rc=72`), and `Lean.trustCompiler` (`rc=77`) are permanently banned regardless of mask.

## 4. Canonical Exit Code Table

| Exit Code | Constant | Component | Meaning |
|---:|---|---|---|
| 0 | `K_OK` | All | Verification or check passed |
| 71 | `K_ERR_SORRY` | `evidentia_kernel` | Forbidden `sorryAx` encountered |
| 72 | `K_ERR_NATDEC` | `evidentia_kernel` | Forbidden `Lean.ofReduceBool` / `native_decide` encountered |
| 73 | `K_ERR_UNDECL_AXIOM` | `evidentia_kernel` | Undeclared custom axiom or unopted standard axiom or invalid opt-in mask |
| 74 | `K_ERR_CORRUPT` | `evidentia_kernel` | Corrupted `OMEV01` magic, version, size, FNV-64a, or SHA-256 digest |
| 75 | `K_ERR_TYPE` | `evidentia_kernel` | Ill-typed term, universe mismatch, invalid index, or nonlinear/malformed term |
| 76 | `K_ERR_DEFEQ` | `evidentia_kernel` | Definitional equality failure or Farkas coefficient identity mismatch |
| 77 | `K_ERR_TRUST_COMP` | `evidentia_kernel` | Forbidden `Lean.trustCompiler` encountered |
| 78 | `K_ERR_STRICT_POS` | `evidentia_kernel` | Non-strictly-positive inductive definition rejected |
| 79 | `K_ERR_LARGE_ELIM` | `evidentia_kernel` | Invalid large elimination from non-subsingleton `Prop` into `Type` rejected |
| 80 | `K_ERR_CAPACITY` | `evidentia_kernel` | Arena capacity limit exceeded (loud failure, zero silent truncation) |
| 81 | `ERR_SEMANTIC_MISMATCH` | `evidentia_frontend` | Dual-check semantic AST mismatch (`DUAL_VERIFIED` refused) |
| 83 | `K_ERR_ARITH_OVF` | `evidentia_kernel` | Checked `Nat` (`u64`), `Int` (`i64`), or `Farkas` arithmetic overflow rejected |
| 85 | `K_ERR_UNSUPPORTED` | `evidentia_store` / `evidentia_kernel` | Unknown or unsupported `OMEV02` `profile_id` or `feature_mask` bit (`REJECT_UNSUPPORTED`) |
| 86 | `K_ERR_INTERNAL` | All | Unexpected internal invariant or host I/O error (`INTERNAL_ERROR`) |

## 5. Kernel Manifest Output Contract (`--emit-manifest <path>`)

When `build/evidentia_kernel` is invoked with `--emit-manifest <path>`, it writes a tab-separated manifest consumed by `evidentia_cert` and `evidentia_reval`:

```text
kernel_sha256	proof_sha256	thm_id	used_axioms	deps	result
<64hex>	<64hex>	<name>	<NONE|propext,...>	<NONE|dep1,dep2>	<PASS|FAIL>
```

`kernel_sha256` is computed live in Pure OM-2 by hashing `/proc/self/exe` with SHA-256.

## 6. Provenance

`src/evidentia_kernel.om` is promoted and hardened from `src/omega_proof_kernel_su3.om` (originating in `omega-principia` commit `a786cd49ac82f88c2bb5bfccce87eb3e90452e09`, preserved in this repository's git history and pinned in `docs/BASELINE_KERNEL.sha256`).
