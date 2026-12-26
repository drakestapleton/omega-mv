---
name: omega-inspector
description: "Run pure seeded OM-2 causal trace auditing, minimax poset bisection, static .om hazard scanning, 672-byte OMSC01 capsule verification, and local HUD inspection via omega-inspector."
---

# `omega-inspector`: Pure Seeded `OM-2` Causal Debugger, Bisector & `.om` Scanner

Use `omega-inspector` (`< 200 KiB` native binary: `198,928 B` Apple Silicon `@ng a64 macho`; `170,380 B` Linux AArch64 static ELF; standalone static native binary) to audit `.om` source code, live wire telemetry, plain-text logs, and dependency graphs before shipping or during incident triage.

## 1. Where It Lives & How To Install

- **Canonical repo:** Interplane `spark:git/omega-inspector.git` (`https://interplane.io/drakestapleton/omega-inspector.git/info/refs`) and GitHub mirror `https://github.com/drakestapleton/omega-inspector`.
- **Installed binary paths:** `~/.local/bin/omega-inspector` (MacBook & DGX Spark), `~/omega-inspector` (Raspberry Pi 5 `hub`).
- **Pre-commit & repo scan wrapper:** `~/.local/bin/omega-inspector-hook` (and `omega-harness/scripts/check-omega-inspector.sh`).
- **Homebrew (zero Apple signing fee):**
  ```sh
  brew tap drakestapleton/omega https://interplane.io/drakestapleton/homebrew-omega.git
  brew install omega-inspector
  ```

## 2. Core Workflows & Exact Commands

| Task | Command | Key Verdict / Exit Codes |
|---|---|---|
| **Static `.om` hazard scan** (Zeon retry traps, unbounded `while`, nested `new`, register pressure, eager bounds, Witt XOR guards) | `omega-inspector scan <file.om> --strict --json` | `rc=0` `CLEAN`; `rc=5` hazard; `rc=4` call cycle |
| **Auto-detecting dual-world audit** (`OMTR01`, `.omch6`, `OMINSP01`, `JSONL`, HTTP logs, `TSV`, `DIMACS CNF`) | `omega-inspector inspect <file\|-> --json [--capsule-out out.omp]` | `rc=0` PASS/`COUPLED_BUG`/`SHARED_LOAD_SPIKE`; `rc=4` `DEADLOCK_CYCLE`/`SKEW_CONFLICT`/MAC error; `rc=6` `HALL_UNSAT`/`UNSAT_CONL_CYCLE` |
| **Minimax poset bisect** (avoids $G_5^*$ Shannon-entropy trap; read-only sandbox unless `--auto-apply`) | `omega-inspector bisect <file\|-> --capsule-out bisect.omp --json` | `ENTROPY_TRAP_AVOIDED` / `BISECT_PLAN_READY` |
| **Verify 672-byte `OMSC01` proof capsule** (bit-identical across MacBook, Spark, Pi 5) | `omega-inspector verify-capsule <file.omp>` | `rc=0` `PASS`; `rc=61` on 1-bit witness tamper |
| **Embedded mouse-first local HUD** (`127.0.0.1:18510`, zero external calls, zero trackers) | `omega-inspector ui --port 18510` | `Home`/`Back`/`Forward`/`Reload`, 7 presets, drag/drop, `?` tutorial |
| **Harness repo / pre-commit gate** | `sh omega-harness/scripts/check-omega-inspector.sh --repo .` | Blocks `zeon_retry_trap`, `unbounded_while`, `nested_new`, `long_ident`; `OMEGA_INSPECTOR_STRICT=1` blocks all |
| **Omega Harness CLI & agent tool** | `omega inspect <args...>` · `/inspect <file>` · `omega_inspect` tool | Read-only sandboxed execution |

## 3. Pre-Commit Policy & Escape Hatches

- `check-omega-inspector.sh --staged` (installed as `.git/hooks/pre-commit`) hard-blocks definite production hazards (`zeon_retry_trap > 0`, `unbounded_while > 0`, `nested_new > 0`, `long_ident > 0`) and reports advisory metrics (`reg_over`, `param_over6`, `decl_after_fn`, `eager_bounds`, `witt_xor_guard`, `call_cycles`) without blocking legacy multi-unit files.
- Set `OMEGA_INSPECTOR_STRICT=1` to fail on any advisory metric, `OMEGA_INSPECTOR_VERBOSE=1` to print per-file advisory details, or `OMEGA_INSPECTOR_SKIP=1` for an explicit WIP commit bypass.

## 4. Formal Verification & Provenance

- **Lean 4.36.0 (`OmegaInspectorComposition.lean`):** `12/12` theorems (`0 sorry`, `0 native_decide`, axioms: [propext, Classical.choice, Quot.sound], `4/4` broken-model negative controls refuted).
- **Capstone Paper #27:** Zenodo DOI `10.5281/zenodo.24670635` (`https://zenodo.org/records/24670635`).
