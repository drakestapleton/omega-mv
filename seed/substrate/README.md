<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `seed/substrate/`: Six-Shield Zero-Trust Physical Substrate & Cross-ISA Verification Suite

## What This Unlocks

Multi-strand Diverse Double Compilation collapses single-compiler *Trusting Trust* risk, yet four physical and epistemic attack surfaces remain: common seed authorship, shared Arm AArch64 silicon, post-DDC Trojans that leave `omc` bit-identical while subverting target compilation or runtime observation, and single-substrate key or verifier authority.

`seed/substrate/` closes those surfaces in Pure Seeded Omega (`OM-2`), native zero-axiom Evidentia (`OMEV02`), Goldilocks `F_{p^2}` 128-bit STARKs (`OMZK01`), gate-synthesized open-Verilog `RV64IM` hardware verification (`rv64_om_core.v`), and 4D causal/epistemic tracking (`OM4D02`):

| Shield | Milestone | Directory | Status |
| :--- | :--- | :--- | :--- |
| **Shield 1: Authorship Erasure** | **M1** | `seed/substrate/m1_authorship/` | `HOST_VERIFIED` (`a64linux`, `a64macos`), `EMULATED` (`x86linux`) |
| **Shield 2: Non-Arm Cold Roots** | **M2** | [`seed/substrate/m2_multi_isa/`](m2_multi_isa/README.md) | `HOST_VERIFIED` (`a64linux`/`a64macos` verifier), `EMULATED` (`x86-64`, `RV64I`, `x86efi`), `RTL_SIM_IVERILOG` (`rv64_om_core.v`); physical Intel iMac `BLOCKED_HARDWARE` |
| **Shield 3: Translation Validation** | **M3** | [`seed/substrate/m3_translation_val/`](m3_translation_val/README.md) | `HOST_VERIFIED` (includes `tv_soundness.evp` / `tv_soundness.omev2`, `tv_seal.om`, `gate_m3_tv.om`) |
| **Shield 4: Runtime Diversification** | **M4** | [`seed/substrate/m4_mtd_lockstep/`](m4_mtd_lockstep/README.md) | `HOST_VERIFIED` (`a64linux` + live `execpure`), `EMULATED` (`qemu-x86_64`) |
| **Shield 5: Anti-Lying-Eyes STARK** | **M5** | [`seed/substrate/m5_observer_stark/`](m5_observer_stark/README.md) | `HOST_VERIFIED` (`a64linux`: `goldilocks_stark --johnson-120` + `observer_guard.om` + `gate_m5_observer.om`) |
| **Shield 6: Open-RTL & Threshold Quorum** | **M6** | [`seed/substrate/m6_open_rtl_quorum/`](m6_open_rtl_quorum/README.md) | `RTL_GATE_SIM_VERIFIED` (`Yosys 0.33` + `iverilog`/`vvp`), `HOST_VERIFIED` (`a64linux` `quorum_wdr.om` + `gate_m6_rtl_quorum.om`); physical FPGA `BLOCKED_HARDWARE` |

All milestones project their `FORMALLY_PROVED`, `MEASURED`, `INFERRED`, `CONTRADICTED`, and `UNTESTED` nodes, causal edges, and correlation hyperedges into `seed/substrate/shards/substrate_m1_m6.tsv` (`OM4D02`).

---

## Milestone 1 (`M1`): Seed Authorship Erasure

### Verified Capabilities

1. **Zero-Axiom Evidentia `OMEV02` Seed Equivalence (`seed0_equiv.evp` -> `seed0_equiv.omev2`):**
   - Proves `15` declarations/theorems (`83` total DAG declarations, `axiom_mask=0`, `declared_axioms=NONE`, `slab_merkle_root=5d08d81390b130d74dfc7ba8ad61a299f11d77b06a1d833cd20f15c815c46a46`), establishing total equivalence across all `2 * 8 * 7 = 112` `(CommentBit, DigitCount, CharClass)` configurations (`Seed0.stepEquiv`), comment isolation (`Seed0.commentShield`), hex case invariance (`Seed0.hexCaseInsensitive`), EOF partial-word trapping (`Seed0.eofEquiv`), and universal `Nat` induction proving four consecutive self-additions equal `16 * x` (`Seed0.quadDoubleEqMul16`).
   - Encodes to identical `.omev2` bytes (`sha256=752b73fe79e4136461088e25204c2bfa022a2ffc4991a5e931cd0bbd52e2849b`) on DGX Spark Linux AArch64 and Apple Silicon macOS.
2. **Exhaustive `4,106`-Transition Operational Bisimulation (`seed0_formal_verify.om`):**
   - Decodes all `72` AArch64 words of `seed/rung0/seed0.bin` (`408` bytes) and all `58` AArch64 words of `seedE0.bin` (`608` bytes) against an explicit Arm DDI 0487 allowlist (`SVC` restricted to `{63, 64, 93}`) and drives every reachable `(comment_bit, digit_count)` machine snapshot across all `256` byte values (`2 * 8 * 256 = 4,096` byte transitions + `8` EOF states + `2` syscall-error paths = `4,106` probes per seed, `8,212` total).
3. **Clean-Room Table-DFA `W^X` Seed (`seedE0.hex` / `seedE0.bin`) & Anti-Clone Referee (`BLIND-SEED-SPEC.md`):**
   - Implements `BLIND-SEED-SPEC.md` using a read-only `256`-byte direct token lookup table (`PF_R | PF_X = 5`, stack scratch only, `UBFM` shift) with `33% <= 35%` register-erased 3-gram Jaccard overlap against `seed0.bin`.
   - Rebuilds itself and cold-builds `hex1.bin` (`920e1756...`), `asm2.bin` (`6988abe0...`), and `om4.bin` (`69c30a41...`) natively on DGX Spark Grace AArch64 silicon.
4. **Mind4D `OM4D02` Epistemic & Causal Gate (`seed/substrate/shards/substrate_m1_m6.tsv`):**
   - Verified via `om4d init2`, `ingest2`, `verify`, and `holonomy` (`nodes=8`, `edges=6`, `hyperedges=1`, `parity_fnv=f9f611b64ff20354`), including `|S|=3` multi-algorithm authorship hyperedge and fail-closed `rc=73` epistemic non-promotion control.

### Reproduce Milestone 1

On DGX Spark (`aarch64` Linux):

```sh
~/.local/bin/omega-inspector scan seed/substrate/m1_authorship/seed0_formal_verify.om --strict --json
~/.local/bin/omega-inspector scan seed/substrate/m1_authorship/gate_m1_authorship.om --strict --json

cat si/directives/om2.om seed/ng/sha256.om seed/substrate/m1_authorship/gate_m1_authorship.om | seed/out/omc > /tmp/gate_m1
chmod +x /tmp/gate_m1
/tmp/gate_m1 seed/out/omc . /tmp/m1_scr ~/.local/bin/evidentia_kernel_v2 ~/.local/bin/evidentia_store ~/workspace/omega-mind4d/build/om4d /usr/bin/qemu-x86_64
```

On Apple Silicon macOS (`target a64macos`):

```sh
{ printf 'target a64macos\n'; cat si/directives/om2.om seed/ng/sha256.om seed/substrate/m1_authorship/seed0_formal_verify.om; } | seed/out/omc-macos > /tmp/sv_mac
chmod +x /tmp/sv_mac && codesign -s - -f /tmp/sv_mac
/tmp/sv_mac . /tmp/m1_scr_mac
~/workspace/omega-evidentia/build/macos/evidentia_kernel_v2 --verify-v2 seed/substrate/m1_authorship/seed0_equiv.omev2 --no-axioms --require-root 5d08d81390b130d74dfc7ba8ad61a299f11d77b06a1d833cd20f15c815c46a46
```

Public repository links:
- https://interplane.io/drakestapleton/omega-mv
- https://github.com/drakestapleton/omega-mv
