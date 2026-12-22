<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# core/: Pure-Omega units (64 verified units)

This layer holds **255 pure-Omega (`.om`) files** on disk across **12 canonical Interplane repositories** (full Git history preserved under `core/import/<repo>/`, plus converted pure-Omega files from `hive-not-swarm`, `spark-dream`, `spark-hive`, `mobhub`, `openclaw-rs`, and `aegis-runtime-mv`), pure-Omega `sovereign-core` and `rsi` subsystem units, native `core/physis/` (39 `.om` files), and native `core/flow/` (16 `.om` files).

## Unit table and gate

[`core/units.tsv`](units.tsv) lists **64 units** (`NAME` followed by ordered `.om` parts, single spaces), including 32 imported units, 12 converted units (`hive_not_swarm_{main,test}`, `dream_{main,test}`, `hive_{main,test}`, `mobhub_{main,test}`, `openclaw_{main,test}`, `aegis_{main,test}`), 11 subsystem/runtime/gate units (`sovereign_core_{scheduler,serve,runtime,kv_store,closure}_test`, `sovereign_core_main`, `sovereign_core_e2e_test`, `rsi_{governance,eval}_test`, `rsi_v2_gate`, `rsi_v2_gate_test`), and 9 Omega Physis units (`physis_*`, mirrored in `core/physis/units.tsv`). [`core/units-gate.om`](units-gate.om) (`OMEGA-CORE-UNITS`, mirroring `gpu/units-gate.om`) checks `seed/out/omc.sha256`, compiles every unit twice, and requires exit 0, empty stderr and identical output bytes, plus catches the `omc-plus-one` negative control. Every hardware row stays `NOT_RUN`.

Files imported under `core/` that are library parts composed only by external harnesses, older-pin units, or deliberate compiler-refusal fixtures are not listed as standalone rows in `core/units.tsv`; they remain under `core/` with their upstream history for direct porting onto `seed/out/omc`.

## Not here yet

All **6993** non-Omega first-party files (outside `evidence/` and `vendor/`) from these repositories stayed upstream and are catalogued in [`core/NOT-YET-OMEGA.tsv`](NOT-YET-OMEGA.tsv).
