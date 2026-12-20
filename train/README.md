<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# train: training, neural network primitives and kernel labs of Sovereign Intelligence (SI)

Mirrors [gpu/README.md](../gpu/README.md) for the training and compute-primitive layer (`aien-train`, with Omega LLM (`ollm`) in [`train/omega-llm/`](omega-llm/README.md) across `aarch64`/`x86linux`/`x86efi`/`a64efi`/`darwin`, `omega-dnn`, `omega-blas`, `openaccel-lab`, `omega-kernel-template`).

Everything moved under `train/` is pure seeded Omega (`.om`) built by `omega-mv`'s own `seed/out/omc`, plus provenance records (`train/import/`) and tables listing what compiles and what remains non-Omega upstream (`train/NOT-YET-OMEGA.tsv`). **Only pure Omega moved in.**

## Layout

| Path | Upstream repo | Canonical head | `.om` files | Imported commits | Non-`.om` upstream |
| --- | --- | --- | ---: | ---: | ---: |
| `train/aien-train/` | `aien-train` (`rad:zKrfazKqYNFuXDDkYdptxJicGLEq`) | `f1bebdf3c5b0` | 114 | 164 | 1391 |
| `train/omega-llm/` | `aien-train` Omega LLM (same import; `docs/` by its own pass) | `f1bebdf3c5b0` | 46 (+15 docs) | 164 (+130 docs) | (in the row above) |
| `train/dnn/` | `omega-dnn` (`rad:z3EEujVZkpBNXbCVdnrENJuoMKBdg`) | `4114cbff81f5` | 1 | 1 | 14 |
| `train/blas/` | `omega-blas` (`rad:z47VdC9EFsF4dFyH1QJ1C2JNJK4JS`) | `20180faae23c` | 1 | 1 | 123 |
| `train/openaccel-lab/` | `openaccel-lab` (`rad:zv2LrXa7mmHpfSKbS6ZAYMNrm9QS`) | `6623508d7280` | 32 | 1 | 188 |
| `train/kernel-template/` | `omega-kernel-template` (`rad:z22odFP9kDcxcbzmc2vapZy72ztjT`) | `02050226cf24` | 1 | 1 | 14 |
| `train/forge/` | native `omega-mv` ([`train/forge/README.md`](forge/README.md), M1-M6 + GB10/H100 receipts) | native | 52 | native | 0 |

Total in `train/`: **272 `.om` files** on disk (195 imported across 168 history-preserving commits, plus 15 Omega LLM docs (130 commits), additional native `train/omega-llm/` (69 `.om` total) and `train/blas/` (2 `.om` total) files, `train/forge/` (52 `.om`), and `train/units-gate.om`; 1730 non-`.om` first-party files from the imported repos stayed upstream and are listed in [`train/NOT-YET-OMEGA.tsv`](NOT-YET-OMEGA.tsv)).
| `train/forge/` | native `omega-mv` ([`train/forge/README.md`](forge/README.md), M1-M6 + GB10/H100 receipts) | native | 39 | native | 0 |

Total in `train/`: **259 `.om` files** on disk (195 imported across 168 history-preserving commits, plus 15 Omega LLM docs (130 commits), additional native `train/omega-llm/` (69 `.om` total) and `train/blas/` (2 `.om` total) files, `train/forge/` (39 `.om`), and `train/units-gate.om`; 1730 non-`.om` first-party files from the imported repos stayed upstream and are listed in [`train/NOT-YET-OMEGA.tsv`](NOT-YET-OMEGA.tsv)).

## One compiler

The [memory compiler](forge/memc/README.md) is part of Rung 6. Its
standalone driver and qualification programs are checked separately by
`make -f gpu/tile/omgc.mk check-memory`.

Every unit in [`train/units.tsv`](units.tsv) is built by `seed/out/omc`, and [`train/units-gate.om`](units-gate.om) refuses any compiler whose SHA-256 differs from `seed/out/omc.sha256` (exit 69).

## Gate

Build and run `train/units-gate.om` (`OMEGA-TRAIN-UNITS`) from the repository root:

```sh
{ printf 'om2\n'; cat seed/ng/sha256.om train/units-gate.om; } | seed/out/omc > train-units-gate
chmod +x train-units-gate
./train-units-gate seed/out/omc /tmp/train-units-gate-scratch
```

Wiring `OMEGA-TRAIN-UNITS` into `tests/gates/` is a separate operator-gated change (`AGENTS.md`). Deterministic host compilation proves reproducible building with `seed/out/omc`; it is never hardware, QEMU, or deployment qualification.
