<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
![Sovereign Intelligence 2.0](../release-1.0/launch-kit/assets/si_1_0_hero_banner.jpg)

# Sovereign Intelligence 2.0

> **Sovereign, not super:** intelligence you own, run on hardware you own, and can check yourself.

## What Sovereign Intelligence 2.0 Unlocks For You

Most AI software today asks you to rent someone else's computer, trust a black-box binary, and guess whether your program still obeys its rules when the machine heats up or gets attacked.

Sovereign Intelligence 2.0 gives you a complete pure-Omega computing stack you own from a **408-byte seed** up to live hardware. Think of it like owning the blueprints, the factory, and the torque wrench for your own car instead of leasing a locked subscription box:

- **One shared language (Omega: The Language of Intelligence):** People read clean infix Omega NG and proofs (Evidentia `OMEV02` for new proofs; Lean 4 retained for mandatory historical replay of the `v2.0.0` snapshot). Agents write compact prefix Omega and Omegese. Both compile to the exact same ΩIR, the exact same `SEMANTIC_ID`, and the exact same machine bytes.
- **No blind trust in comments or peers:** The compiler proves purity structurally, refuses silent tampering fail-closed, and verifies remote results with Ed25519 receipts, Freivalds checks, and Merkle bisection before admitting a single byte into cache.
- **Zero-ask pledge:** Nothing is for sale. No login, no email wall, no waitlist, no telemetry, and no cookies.

---

## Release Status (v2.0.0, 2026-12-10)

Sovereign Intelligence 2.0 is **LIVE (`STAMP 2.0-READY`)** across the pure-Omega 5-pillar stack, Lean 4 proofs, `q36-serve` hook, `aienux` runtime bridge, and multi-host verification on DGX Spark, Apple Silicon MacBook, and Raspberry Pi 5.

Every claim below separates **what is verified today** from **what has not run on physical hardware yet**. Full digests and logs live in [`RECEIPTS-2.0.md`](RECEIPTS-2.0.md) and [`MANIFEST-2.0.tsv`](MANIFEST-2.0.tsv).

> **Historical snapshot note:** This `v2.0.0` (2026-12-10) release page records the historical compiler pin `6ac2b1e7...` (`1,012,856 B`). It is not the current `HEAD` `seed/out/omc` pin. New proofs in `omega-mv` use native Evidentia `OMEV02`; the 4 Lean 4 proofs below are preserved for historical replay of `v2.0.0`.

### Architecture: Stage 0 Spine + 5 Pillars

```text
  408-byte seed0.hex -> hex1 -> asm2 -> om4 -> seed/out/omc (historical v2.0.0 pin 6ac2b1e7...)
                                                    |
                      +-----------------------------+-----------------------------+
                      |                  Stage 0: Omega-IR v2 Spine               |
                      |   28-byte physical contracts + structural ck_pure check   |
                      +-------+----------+-----------+-----------+----------------+
                              |          |           |           |                |
                              v          v           v           v                v
                           Pillar 1   Pillar 2    Pillar 3    Pillar 4         Pillar 5
                         omega-metabd OMEGA-MEMO  Physics     Reversible       omega-mesh
                         W^X Proof=7  Pure CAS    WattCBF     OTKJ + SLAB      Ed25519 + BFT
                         EGP3 + OOD   Dominance   Lean 4      18-way Fork      Zero-Trust LAN
```

| Stage | Subsystem | What It Solves | Verified Gate Result (Historical `v2.0.0` `omc` `6ac2b1e7...`) | Evidence Scope |
|---|---|---|---|---|
| **Stage 0** | `ΩIR v2` Spine | Structural purity (`ck_pure`), 28-byte physical contracts, bit-exact infix/prefix parity | `GATE-IR-V2 PASS checks=49 neg_controls=19 cli_checks=15 cli_neg=16` + `NGIRGATE PASS cases=302` | `HOST-VERIFIED` |
| **Pillar 1 (Stage 4)** | `omega-metabd` | Live self-specialization with strict `W^X` (`0600 -> SHA-256 -> 0500 RX`), `proof_mask == 7`, and OOD rollback | `GATE-METABD PASS checks=93 neg_controls=8 mut_kills=5 swaps=3 rollbacks=2 rwx_refusals=6` | `HOST-VERIFIED` |
| **Pillar 2 (Stage 1)** | `OMEGA-MEMO` | Disk-backed content-addressed cache for structurally `@pure` functions with one-way precision dominance and loud disk-floor alarms | `GATE-MEMO PASS checks=72 neg_controls=19 xproc=3 entries=129 cli_checks=5 cli_neg=1` | `HOST-VERIFIED` |
| **Pillar 3 (Stage 3)** | Physics-Typed Computing | Lean-proved hierarchy (`WattCBF > @err > @deadline`), dynamic thermal precision scaling, `hw_writes=0` | `GATE_PHYSICS PASS checks=10/10 neg_controls=10 hw_writes=0` + `PhysicsDispatch.lean` (`0 sorry`) | `HOST-VERIFIED` (`DRY_RUN_READONLY`) |
| **Pillar 4 (Stage 2)** | Reversible & Counterfactual Replay | Hash-chained `OTKJ` v1 token journal, `SLAB` checkpoints, 18-branch counterfactual fork, `534x` delta compression | `GATE-REPLAY PASS checks=55 neg_controls=11 live_checks=17 live_neg=1` | `HOST-VERIFIED` |
| **Pillar 5 (Stage 5)** | `omega-mesh` | Zero-trust personal silicon mesh: Ed25519 receipts, Freivalds (`os_rng=1`), Merkle bisection, BFT quorum, `0.0.0.0` bind refused | `GATE_MESH PASS checks=7/7 neg_controls=34 hw_writes=0` | `HOST-VERIFIED` |
| **Integration** | `apps/si2-live` | End-to-end 5-pillar daemon + native Apple Silicon Mach-O peer (`2x` bit-identical builds) | `GATE_SI2_LIVE PASS checks=6 neg_controls=6 killed_mutants=3` + MacBook `selfcheck` + Pi 5 LAN `100/100` + MacBook-to-Spark `9/9` | `HOST-VERIFIED` + `LAN-EXERCISED` |
| **Production Wiring** | `q36-serve` & `aienux` | Pure-OM-2 5-pillar serving hook (`5,524 B`) and `aienux` runtime bridge (`5,076 B`) | `Q36_SERVE_SI2_HOOK: PASS (5/5, 4/4 neg)` + `AIENUX_SI2_RUNTIME: PASS (5/5, 6/6 neg)` | `HOST-VERIFIED` (`hw_writes=0`) |
| **Formal Proofs** | Lean 4 (`4.36.0`) | `PhysicsDispatch.lean`, `WattCBF.lean`, `NgEGraphIR.lean`, `Antibody17.lean` | `4/4 PASS`, `sorry_count=0`, `native_decide_count=0`, `#print axioms: [propext, Classical.choice, Quot.sound]`, `broken_model_controls: 18` (`18` broken-model negative controls refuted) | `HOST-VERIFIED` |
| **GB10 Silicon Reflex** | `omega-gpu-vfio` | Zero-`nvidia.ko` userspace `vfio-pci` (IOMMU group 20) BAR0 doorbell reflex | `MICROKERNEL_SASS_PASS` (`256 ticks`, `p50=9,376 ns`, `fault_st=0`, `XID_DELTA=0`, `hw_writes=0`, `payload_bytes=256`, `workload_kind=vfio_bar0_doorbell_reflex`) in `SI2-PRODUCTION-QUAL-20261129` | `QUALIFIED_SILICON` (`MICROKERNEL_SASS_PASS`) |

---

## Verify It Yourself Today (Offline, 60 Seconds)

Never pipe remote scripts into a shell. Always verify SHA-256 digests fail-closed first.

### 1. Check This Release Repository Fail-Closed
```sh
shasum -a 256 -c SHA256SUMS-2.0.txt
sh install-si-2.0.sh --profile full --dry-run
sh install-si-2.0.sh --profile full --dry-run --json
```

Once `omc` is installed, the same installer is also a native OM-2 program with the same options and output:
```sh
omc < si_install_2_0.om > si_install_2_0 && chmod +x si_install_2_0
./si_install_2_0 --profile full --dry-run --json
```

### 2. Verify the Pinned Compiler and Rebuild From the 408-Byte Seed
```sh
git clone https://github.com/drakestapleton/omega-mv.git
cd omega-mv
sha256sum -c seed/out/omc.sha256
sh seed/omega-from-seed.sh
```

### 3. macOS Apple Silicon (`arm64`)
Zero Apple signing or notarization fees:
```sh
curl -fsSLO https://omegese.com/downloads/latest/omc-macos-arm64
curl -fsSLO https://omegese.com/downloads/latest/SHA256SUMS.txt
curl -fsSLO https://omegese.com/downloads/latest/install-omega-macos.sh
sh install-omega-macos.sh omc-macos-arm64 SHA256SUMS.txt
```
To train your own personal `OLLMSP01` strands locally in **Omega Studio** (`omega-helix`):
```sh
git clone https://github.com/drakestapleton/omega-helix.git && cd omega-helix
sh install.sh
omega-helix
omega-helix agent --json
```

### 4. Windows 10/11 (WSL 2 + Online Compiler)
No native Windows `.exe` is shipped. Run the verified static `x86linux` ELF inside **WSL 2** (`https://omegese.com/downloads/`) after `sha256sum -c`, or compile directly in the zero-JS browser sandbox at `https://omegese.com/compile/`.

---

## What Is NOT Run / NOT Qualified Yet (Honest Boundaries)

I keep unrun physical hardware checks clearly labeled so nothing is overstated:

1. **Physical Bare-Metal `SPARK.EFI` Cold-Boot (`DRA-938`):** `PHYSICAL_SILICON=NOT_RUN`. The 20-core `SPARK.EFI` boot path (`SMP_ONLINE 20/20`, SMMUv3, read-only NVMe + GPT + ext4 + `OMFWBND1`) is `EXERCISED_EMULATED` in QEMU/EDK2 only and awaits an attended physical console ceremony per [`../release-1.0/PHYSICAL-BOOT-RUNBOOK.md`](../release-1.0/PHYSICAL-BOOT-RUNBOOK.md).
2. **External GPUs for Live SI 2.0 Dispatch:** `PHYSICAL_SILICON=NOT_RUN` on NVIDIA RTX 5090 (`sm_120`), AMD Instinct MI300X (`gfx942`), AMD Strix Halo (`gfx1151`), and Intel Arc Xe2 (`drm/xe`).
3. **Bare-Metal x86-64 Linux Hardware:** `PHYSICAL_SILICON=NOT_RUN`. x86-64 binaries and `execpure` are `EXERCISED_EMULATED` under `qemu-x86_64`.

---

## The Sovereign Intelligent Agent Manifesto

- **Individual, never collective:** A Sovereign Intelligent Agent is a verifiable, bit-for-bit, locally controlled tool owned by one human, extending that individual's mind the way a home, car, or workshop does.
- **Individual consciousness, open interconnection:** AienOS and Sovereign Intelligence serve the individual on local hardware. Interplane (`https://interplane.io`) is the open, verifiable interconnection between sovereign individuals, never a centralized collective.
- **Your own DNA from your own scratch:** Omega Helix and editable `spclip` let you train your own specialist `OLLMSP01` strands with your own values and zero outside override.
- **Human computing heritage:** Built in the craft tradition from von Neumann and bare machine code through Unix, compilers, and formal proof, keeping humans at the center of computing.

---

## Repository Map

- [`MANIFEST-2.0.tsv`](MANIFEST-2.0.tsv): Machine-verified 7-repo Sovereign Intelligence 2.0 release manifest (`STAMP 2.0-READY`)
- [`RECEIPTS-2.0.md`](RECEIPTS-2.0.md): Master cryptographically pinned SI 2.0 receipt index and honest hardware boundaries
- [`install-si-2.0.sh`](install-si-2.0.sh): Cross-platform POSIX bootstrap installer and fail-closed bundle verifier (valid `--json` on success and failure), for hosts without `omc` yet
- [`si_install_2_0.om`](si_install_2_0.om): The same installer and verifier in OM-2 (Linux); byte-identical output to the shell bootstrap, checked by [`tests/installer_parity.sh`](tests/installer_parity.sh)
- [`SHA256SUMS-2.0.txt`](SHA256SUMS-2.0.txt): SHA-256 verification manifest for every file in this release directory
- [`launch-kit/LAUNCH-KIT-2.0.md`](launch-kit/LAUNCH-KIT-2.0.md) & [`launch-kit/llms.txt`](launch-kit/llms.txt): SI 2.0 launch playbook, AIO manifest, and verified `< 1 MB` banners
- [`../release-1.0/PHYSICAL-BOOT-RUNBOOK.md`](../release-1.0/PHYSICAL-BOOT-RUNBOOK.md): Console-only physical DGX Spark cold-boot checklist (`DRA-938`)
- [`../../docs/OM-1.0-PROFILE.md`](../../docs/OM-1.0-PROFILE.md), [`../../bridge/abi-v2-spec/ABI-V2-SPEC.md`](../../bridge/abi-v2-spec/ABI-V2-SPEC.md), and `DDC-INDEPENDENCE.md` (not yet present in this repository): Language profile, 6-language ABI v2 contract, and 3-path Diverse Double Compilation specs
- Live project pages: `https://www.aienos.com/si-2/` and `https://github.com/drakestapleton/sovereign-intelligence`
