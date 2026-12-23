# Bazinga OMZA01 Bridge Specification (`evidentia_bazinga_sync`)

Status: Normative (Milestone 2B)
Implementation: `src/evidentia_bazinga_sync.om` (`build/evidentia_bazinga_sync`)
License: Apache-2.0 WITH LLVM-exception

## 1. Non-TCB Boundary and Architecture

`evidentia_bazinga_sync` is a Pure Seeded OM-2 non-TCB bridge organ connecting Omega Evidentia (`OMEV02` proof slabs verified by `evidentia_kernel_v2`) to Bazinga (`OMZA01` confluent lattice replication and `OMQT01` signed quarantine via `zinga`).

Strict Trusted Computing Base (TCB) separation is enforced by construction:

- `build/evidentia_kernel_v2` remains 100% network-free, transport-free, and sync-free. It has zero knowledge of Bazinga, `zinga`, `OMZA01`, `OMRC01`, or `OMQT01`.
- `evidentia_bazinga_sync` never issues logical proof acceptance on its own. It orchestrates subprocess execution (`fork` + `execprog` + `waitpid`) against `evidentia_kernel_v2` and `zinga`.
- Neither `zinga` nor any lattice peer is trusted for proof soundness. Admission is gated BEFORE `zinga` is invoked, and projected slabs are re-verified from scratch AFTER `zinga` sync and projection.

```text
  [OMEV02 Slab]
        |
        v
  1. Pure-OM-2 128B OMEV02 Header Check + SHA-256  --(malformed)--> exit 74 (zinga NOT called)
        |
        v
  2. evidentia_kernel_v2 --verify-v2 <slab>        --(invalid)----> exit <kernel_rc> (zinga NOT called)
        |
        v
  3. zinga admit-atom <store> gene <slot_id> ...   --(bad OMRC/MDL/quarantined)--> exit 41 / 42 / 32
        |
        v
  [OMZA01 Confluent Lattice Replication (lattice-union / project)]
        |
        v
  4. verify-projected: 128B OMEV02 Check + evidentia_kernel_v2 --verify-v2 (zero trust in transport)
```

## 2. OMEV02 to OMZA01 (`gene` Slot) Mapping

Each verified `OMEV02` proof slab is mapped to an `OMZA01` `gene` class atom in Bazinga:

| OMEV02 Field / Source | Byte Offset / Derivation | OMZA01 `zinga admit-atom` Argument |
|---|---|---|
| Slab binary path | CLI `<slab.omev2>` | Payload path (`argv[5]`) |
| Slot identifier | CLI `<slot_id>` | Target slot (`argv[4]`) under class `gene` (`argv[3]`) |
| `magic` | Offset `0..7` (`"OMEV02\0\0"`) | Validated pre-admission (`rc=74` on mismatch) |
| `version` | Offset `8..11` (`u32 LE == 2`) | Validated pre-admission (`rc=74` on mismatch) |
| `file_bytes` | Exact streamed byte length (`>= 128`) | Size metric (`argv[7]`) |
| `n_decls` | Offset `52..55` (`u32 LE`) | Declaration count metric (`argv[8]`) |
| `slab_merkle_root` | Offset `64..95` (`uchar[32]`) | Logged as 64-char hex in PASS receipt |
| `slab_sha256` | Pure-OM-2 FIPS 180-4 SHA-256 of full file | Content address checked by `zinga has-gene` |
| Proof receipt | CLI `<omrc.bin>` (`OMRC01`) | Receipt path (`argv[6]`) |
| MDL gain | CLI `<mdl_gain>` | MDL gain (`argv[9]`), gated by lattice `min_mdl` |
| Evidence tier | Constant `4` | Tier (`argv[10]`) |
| Canary hash | Constant `zero` | Canary (`argv[11]`) |
| Actor key | CLI `<actor.seed>` | Ed25519 signing seed (`argv[12]`) |

Exact `zinga` invocation performed by `publish-slab`:

```text
<zinga> admit-atom <store_dir> gene <slot_id> <slab.omev2> <omrc.bin> <file_bytes> <n_decls> <mdl_gain> 4 zero <actor.seed>
```

## 3. Zero-Trust Post-Sync Replay (`verify-projected`)

After peers merge via `zinga lattice-union` (commutative: `A U B == B U A`, verified by byte-identical `lattice.root`) and materialize the winning frontier via `zinga project <store> <projected_dir>`, `verify-projected <projected_dir> <slot_id>` treats the projected file `<projected_dir>/gene/<slot_id>` as untrusted bytes:

1. Streams `<projected_dir>/gene/<slot_id>` in Pure-OM-2, validating the 128-byte `OMEV02` header (`magic == "OMEV02\0\0"`, `version == 2`), extracting `n_decls` and `slab_merkle_root`, and computing `slab_sha256`.
2. Invokes `<kernel> --verify-v2 <projected_dir>/gene/<slot_id>` with zero reliance on Lean on `PATH`.
3. Emits `EVIDENTIA_BAZINGA_REPLAY: PASS slot=<slot_id> decls=<N> slab_sha256=<64hex> slab_merkle_root=<64hex>` only if both checks return `0`.

## 4. Monotonic OMQT01 Quarantine Cascade (`quarantine-actor`)

When an actor key is compromised or submits unsound artifacts, a dual-root authority (`hot_root.seed`) issues a signed 176-byte `OMQT01` quarantine capsule:

1. `<zinga> craft-omqt <bad_actor.pub> 1 <hot_root.seed> <omqt_out_path>`
2. `<zinga> quarantine <store_dir> <bad_actor.pub> <omqt_out_path> 1 <hot_root.seed>`

Effects inside the `OMZA01` lattice:

- Quarantine state propagates monotonically under `lattice-union`.
- Any subsequent `publish-slab` signed by `<bad_actor.seed>` is rejected fail-closed by `zinga admit-atom` with exit code `32`.
- Prior atoms authored by the quarantined actor are excluded from the projected winning frontier.

## 5. CLI Subcommands and Output Contracts

Optional flags accepted after positional arguments (any order):
- `--kernel <path>` (default: `./build/evidentia_kernel_v2`)
- `--zinga <path>` (default: `/home/drakestapleton/workspace/bazinga/bin/zinga`)
- `--omrc <path>` (default: `/home/drakestapleton/workspace/bazinga/tests/fixtures/sample.omrc`)

Subcommands:

1. `publish-slab <store_dir> <slot_id> <slab.omev2> <omrc.bin> <mdl_gain> <actor.seed> [--kernel <path>] [--zinga <path>]`
   - Prints: `EVIDENTIA_BAZINGA_PUBLISH: PASS slot=<slot_id> decls=<N> bytes=<B> slab_sha256=<64hex> slab_merkle_root=<64hex>`
2. `verify-projected <projected_dir> <slot_id> [--kernel <path>]`
   - Prints: `EVIDENTIA_BAZINGA_REPLAY: PASS slot=<slot_id> decls=<N> slab_sha256=<64hex> slab_merkle_root=<64hex>`
3. `quarantine-actor <store_dir> <bad_actor.pub> <hot_root.seed> <omqt_out_path> [--zinga <path>]`
   - Prints: `EVIDENTIA_BAZINGA_QUARANTINE: PASS actor=<bad_actor.pub> omqt=<omqt_out_path>`
4. `self-test <tmp_dir> [--kernel <path>] [--zinga <path>] [--omrc <path>]`
   - Runs a full 2-node live `zinga` confluent `OMZA01` + `OMEV02` sync and zero-trust replay suite over `nat_add_comm_v4331.omev2` (52 decls), `quot_pilot_v4331.omev2` (8 decls), and `m1d_advanced_v4331.omev2` (53 decls), verifying commutative `lattice-union` (`u1/lattice.root == u2/lattice.root`), `project`, `verify-projected` on all 3 slabs (113 total decls), and `has-gene` on all 3 slab SHA-256 digests.
   - Prints: `EVIDENTIA_BAZINGA_SELFTEST: PASS nodes=2 slabs=3 decls=113 lattice_root=<64hex>`
5. Standalone negative controls (each takes `<tmp_dir>` plus optional flags):
   - `--neg-tampered-slab <tmp_dir>` -> exits `74` (1-byte mutated `nat_add_comm_v4331.omev2` refused by `evidentia_kernel_v2` before `zinga`)
   - `--neg-bad-omrc <tmp_dir>` -> exits `41` (corrupt `OMRC01` refused by `zinga admit-atom`)
   - `--neg-quarantined-actor <tmp_dir>` -> exits `32` (signed 176B `OMQT01` quarantine blocks subsequent `publish-slab`)

## 6. Exit Code Table

| Exit Code | Source | Meaning |
|---:|---|---|
| `0` | Bridge / Kernel / Zinga | Success |
| `10` | `evidentia_bazinga_sync` | Invalid CLI usage or unknown flag |
| `11` | `evidentia_bazinga_sync` | Local filesystem or subprocess I/O failure |
| `32` | `zinga admit-atom` | Actor is quarantined by signed `OMQT01` policy |
| `41` | `zinga admit-atom` | Malformed or invalid `OMRC01` receipt |
| `42` | `zinga admit-atom` | `mdl_gain` below lattice Constitutional Policy `min_mdl` |
| `61` | `zinga quarantine` | Invalid or unsigned `OMQT01` capsule |
| `71..86` | `evidentia_kernel_v2` | Deductive kernel rejection (e.g. `74` corrupt/tampered `OMEV02` slab, `75` type error, `76` defeq or self-test mismatch) |
| `127` | Child `execprog` | Configured `--kernel` or `--zinga` binary could not be executed |
