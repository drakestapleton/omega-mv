<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# train/: Pure-Omega units (87 verified units)

This layer holds **272 pure-Omega (`.om`) files** on disk across **5 canonical Interplane repositories** (full Git history preserved under `train/import/<repo>/`), plus native Omega Forge (`train/forge/`, 52 `.om` files, M1-M6 + 6 zero-axiom Evidentia `OMEV02` proofs).

The 15 files in [`train/forge/memc/`](forge/memc/README.md) are checked
with the compiler through `check-memory` and `check-memory-guest`. Their
standalone builds are outside the training unit count.
# train/: Pure-Omega units (89 units)

This layer holds **259 pure-Omega (`.om`) files** on disk across **5 canonical Interplane repositories** (full Git history preserved under `train/import/<repo>/`), plus native Omega Forge (`train/forge/`, 39 `.om` files, M1-M6 + 6 zero-axiom Evidentia `OMEV02` proofs).

## Unit table and gate

[`train/units.tsv`](units.tsv) lists **89 units** (`NAME` followed by ordered `.om` parts, single spaces): 81 imported/in-tree training & Omega LLM units plus the frontier generator, the OMGS01 fixture generator and 6 Omega Forge milestone verification units (`forge_m1_oracle`, `forge_m2_test`, `forge_m3_test`, `forge_m4_test`, `forge_m5_test`, `forge_m6_test`). [`train/units-gate.om`](units-gate.om) (`OMEGA-TRAIN-UNITS`, mirroring `gpu/units-gate.om`) checks `seed/out/omc.sha256`, compiles every unit twice, and requires exit 0, empty stderr and identical output bytes, plus catches the `omc-plus-one` negative control. Every hardware row stays `NOT_RUN`. Two of the non-forge units were written in this repository rather than imported: the Omega coding benchmark tool and its task file (`train/omega-llm/tools/bench/`).

The external entry for `forge_gb10_runner` uses `sh train/forge/gate_gb10_host.sh` to build twice against the Helix pin and compare executable bytes. The external `forge_step_graph` entry compares CPU steps with Helix through `sh train/forge/r7/check_training.sh`. The in-tree composition gate reads plain source rows only.

`ollm_gb10` is `ollm_aarch64` with `native/gpu/` (`context vector launch batch gk gr gb gg`) in place of `nogpu.om`: the GB10 build of Omega LLM. Upstream `build.sh` made it by renaming the CPU `main` with `sed`; here `cli.om`'s `ocmd` offers each command word to `ogcmd` first (`gpu/gg.om` on gb10, `nogpu.om` elsewhere), so the row is a plain concatenation. The gate compiles it and opens no GPU.

`ollm_aarch64`, `ollm_x86linux`, `ollm_x86efi` and `ollm_a64efi` compose `spec.om` between `bpe.om` and `cli.om` (aien-train `f1bebdf` `tests/omegallm/build.sh` order); the refreshed `cli.om` does not compile without it. `ollm_darwin` is the Darwin `<plat>` slot: the same core parts with `mio.om` in place of `lio.om`, then `noserve.om` and `nogpu.om` (upstream `ollm-darwin.om` composition). Historical note: an earlier `seed/out/omc` lacked `target a64macos` (error 25), so `ollm_darwin` carries no target line and compiles for the default Linux AArch64 target in `train/units.tsv`; current `seed/omc/omc.om` and `seed/out/omc-macos` now implement `target a64macos`.

Files imported under `train/` that are library parts composed only by external harnesses, older-pin units, or deliberate compiler-refusal fixtures are not listed as standalone rows in `train/units.tsv`; they remain under `train/` with their upstream history for direct porting onto `seed/out/omc`.

## Not here yet

All **1730** non-Omega first-party files (outside `evidence/` and `vendor/`) from these repositories stayed upstream and are catalogued in [`train/NOT-YET-OMEGA.tsv`](NOT-YET-OMEGA.tsv).
