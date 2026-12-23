# Rumble (`OMRB01`) Native Pure-OM-2 Evidence Receipt (M8)

Evidence status: **`HOST_VERIFIED`** (MacBook Apple Silicon ARM64 + DGX Spark Linux AArch64).
Pure seeded OM-2 compiled by `omc` (`target a64macos` on MacBook, native AArch64 Linux on DGX Spark). Zero external runtime crates or C libraries.

## Bounded Semantic Scope (Honest Disclosure)

M8 adds a bounded semantic checker (`rk_check_semantics` in `src/rumble_kernel.om`) invoked from `rk_verify_omrb_buf` and `rk_verify_wire_buf` after `rw_check_capsule` and overflow-safe step accounting (`rk_consume_step`):

- **Checked directly on wire bytes:** `WT_I`, `WT_I0`, `WT_I1`, `WT_TOP`, `WT_BOT`, `WT_VAR`, `WT_TYPE`, `WT_COF_SYM`, `WT_COF_EQ`, `WT_COF_AND`, `WT_COF_OR`, `WT_SYS` (pairwise overlap via `re_check_sys_overlaps`), `WT_HCOM` (branch disjunction `hphi = \/_i cof_i` and tube/cap consistency via `rk_check_hcom_cap`), `WT_V`, `WT_VIN`, `WT_VPROJ` (via `rv_whnf`), `WT_IN_S`/`WT_OUT_S`, `WT_PATH_CON`/`WT_CON` (`S^1.loop` HIT endpoint reduction at `I0`/`I1` to `S^1.base`, verified via `rd_check_path_boundary` with canonicalized constant IDs), `jkind == 2` definitional equality (`R_ERR_DEFEQ = 76`), and `jkind == 3` path boundary agreement (`R_ERR_STRICT_POS = 78`).
- **Known M8 bound:** Constructor argument lists on `WT_CON` are structurally validated by `rw_skip_children` and keyed by `(data_id, con_id)` in the semantic checker; non-nullary constructor argument equality is deferred beyond M8. Full dependent type synthesis for arbitrary higher-order terms remains bounded outside the M8 corpus.
- **Note on pre-existing baseline:** Untouched `src/evidentia_kernel_v2.om` hits `omc: line 3663: error 12` on MacBook `~/.local/bin/omc`; prebuilt `~/.local/bin/evidentia_kernel_v2` replays `.omev2` artifacts cleanly. Untouched `tests/gate_rumble.om` reports pre-existing `omega-inspector` `rc=5` (`reg_over=1, max_regs=16`).

## Verified Commands & Outputs

### 1. MacBook ARM64 Mach-O (`~/.local/bin/omc`, `target a64macos`)
- Command: `timeout --kill-after=10s 120s make -C ~/workspace/omega-evidentia check-rumble-macos`
- Output:
  - `GATE_RUMBLE PASS`
  - Positive capsules (`rc=0`, `RUMBLE VERIFIED OK`): `--emit-demo`, `--emit-circle-s1`, `--emit-vtype-univalence`, `--emit-kan-hcom`
  - Negative capsules (`RUMBLE VERIFY FAIL`): `--emit-bad-trust` (`77`), `--emit-bad-s1-boundary` (`78`), `--emit-bad-vtype-endpoint` (`76`), 1-byte flip in `demo.omrb` (`74`)
  - `Rumble macOS CLI + gate checks passed`
- 2x deterministic `omc` output SHA-256 (`build/macos/rumble_kernel.om`):
  - Unsigned Mach-O: `f21dea9178dc89c160c867245a3e94cc0d05f0c463e976c72a2c73642c1dd8ea` (2/2 bit-exact)
  - Ad-hoc signed (`codesign -f -s - -i rumble_kernel`): `decc4e65537528ebe6dc48db8ce446aac937291988aa38360cfc3fe9f456c09f` (2/2 bit-exact)
- `omega-inspector scan --strict --json`:
  - `src/rumble_kernel.om`: `CLEAN` (`rc=0, functions=16, edges=24, max_regs=23, reg_over=0, spill_regs=3`)
  - `src/rumble_front.om`: `CLEAN` (`rc=0, functions=14, edges=21, max_regs=12, reg_over=0, spill_regs=0`)
- Rule 24 mutation checks (clean rebuilds):
  - Mutant A (disable `NC7` `jkind==3` path boundary check): caught (`make` exit `2`)
  - Mutant B (disable `NC8` `jkind==2` definitional equality check): caught (`make` exit `2`)
  - Restored source rebuilt cleanly: unsigned SHA-256 `f21dea9178dc89c160c867245a3e94cc0d05f0c463e976c72a2c73642c1dd8ea`, `check-rumble-macos` PASS

### 2. DGX Spark Linux AArch64 (`~/omega-mv/seed/out/omc`, isolated `/tmp/omega-evidentia-m8`)
- Command: `timeout --kill-after=10s 120s make OMC=~/omega-mv/seed/out/omc check-rumble`
- Output: `GATE_RUMBLE PASS`, 4/4 positive capsules `rc=0`, 4/4 negative capsules `77/78/76/74`, `Rumble CLI + gate checks passed`
- 2x deterministic `omc` output SHA-256 (`build/rumble_kernel`):
  - `42ab917bb31e929e11d6d75f2b3391593c9099a15f1257d5fb24e05d947733e5` (2/2 bit-exact)

### 3. Native Evidentia `OMEV02` Proof Replay (Zero Axioms, Mac == Spark Bit-Exact)
- **`specs/native/rumble_core.evp`** (prior M7 baseline, 5 decls, `axiom_mask=0`):
  - `slab_merkle_root=46969a8846ffac5d1b07fcf4de83d76ea4de74ae706b518e5722d151d7135a24`
  - `payload_sha256=e8498be70ba6bcd0cfd424b76f450574a7d8d4d3db3414fe6e3193ccaae98195`
- **`specs/native/rumble_invariants.evp`** (M8, 19 decls, `axiom_mask=0`, `declared_axioms=NONE`, covers `NC1..NC8` + `m8_soundness_bundle`):
  - `.omev2` SHA-256 (MacBook == DGX Spark bit-exact): `f2aed3e08c8476285388d49ed785028aca05142b92df3856b29e6e15edadd46e`
  - `slab_merkle_root=79da8bd2a994f502bcbc75844d9d74e2a4ccf75bcd3d0183a8c56f8813e23120`
  - `payload_sha256=15d8002f400afd2c7be1a78d30a621b87e7e7423e47ac09f48869d886fe1f20b`
  - Spark `kernel_sha256=a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc` (`io_mode=mapnew`)
  - MacBook replay: `io_mode=pread`, `OMEV02_KERNEL_V2_PASS`
- **`OMEV02` Negative Controls (MacBook == DGX Spark):**
  - `specs/native/rumble_neg/allow_trust_part.evp`: `OMEV02_KERNEL_V2_REJECT rc=76`
  - `specs/native/rumble_neg/bad_s1_loop.evp`: `OMEV02_KERNEL_V2_REJECT rc=76`
  - `specs/native/rumble_neg/circular_def.evp`: `OMEV02_SOURCE_REJECT line=4 rc=74`

## Negative Controls Summary

| Control | Fault Injected | Observed Exit | Expected |
| --- | --- | ---: | ---: |
| `NC1` | `WPART_TRUST_DEF (17)` / unauthorized `WPART_AXIOM (8)` | `77` | `77` (`R_ERR_TRUST_PART`) |
| `NC1b` | Open blank / omitted proof tag (`51` / `52`) | `71` | `71` (`R_ERR_SORRY`) |
| `NC2` | Step budget exhaustion (`step_limit = 1`, never wraps) | `80` | `80` (`R_ERR_CAPACITY`) |
| `NC3` | Duplicate / substituted declaration ID | `74` | `74` (`R_ERR_CORRUPT`) |
| `NC4` | Disagreeing `Sys` overlap / non-total `Sys` / `HCom` boundary mismatch | `76` | `76` (`R_ERR_DEFEQ`) |
| `NC5` | Non-strictly-positive `Self -> Self` / bad `PathCon` boundary | `78` | `78` (`R_ERR_STRICT_POS`) |
| `NC6` | 1-bit flip in `OMRB01` capsule / invalid DAG back-edge | `74` | `74` (`R_ERR_CORRUPT`) |
| `NC7` | Broken `S^1` HIT path boundary (`loop(0) == con(1,2)`) | `78` | `78` (`R_ERR_STRICT_POS`) |
| `NC8` | Broken `V`-type endpoint (`V 0 Type0 Type1 e == Type1`) | `76` | `76` (`R_ERR_DEFEQ`) |
