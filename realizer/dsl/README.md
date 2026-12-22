<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# Omega Realizer Rung 4: Open Language-Strand Fusion (`realizer/dsl/`)

Pure seeded OM-2 compiler fusing two typed domain-specific languages (**DSL 1: physical-units formulas** and **DSL 2: bounded state machines**) into **one zero-FFI native binary** with zero Python, zero C, and zero `gcc`.

## Files

- `dsl_units.om`: Parses `formula <id> = <int>:<unit> (<op> <int>:<unit>)*`, delegates dimensional/affine/valuation checks to `core/physis/{types,units,intervals,witness,barrier}.om` (`rc=71` on mismatch), and emits pure OM-2 arithmetic functions (`du_formula_*`) plus `ΩIR` v2 contract text.
- `dsl_fsm.om`: Parses `state`, `init`, `bound`, and `edge` tables, checks endpoint validity, duplicate edges, formula bounds, and bounded reachability from `init`, emits pure OM-2 dispatch (`df_run_fsm`), and relies on real `omega-inspector` `pz_scan_om` to refuse missing/zero `bound` as an unbounded `while` hazard (`ADMIT` Gate 2, `rc=63`).
- `dsl_fuse.om`: Links both DSLs into one compilation unit, runs `pz_scan_om` (`strict=1`), seals a 672-byte Goldilocks `F_p` `OMSC01` capsule binding the FIPS 180-4 SHA-256 digest of the fused source (`fused.omrz`), and verifies bundles fail-closed (`rc=61` on any 1-bit flip).
- `build.sh`: Portable macOS (`a64macos`) and Linux (`a64linux`) build script with zero GNU `sed` extensions.

## Build and Verify

```sh
sh realizer/dsl/build.sh
./realizer/dsl/build/dsl_fuse selftest
```

See `realizer/spec/LANG-STRAND.md` for the wire format, refusal codes, and honest scope notes.
