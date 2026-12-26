---
name: omega-verdant-dev
description: "Build, verify, serve, and audit the pure seeded-OM-2 omega-verdant stack across vTensor, AQM, Studio HTTP/SSE, macOS HUD, WASM SIMD, and GB10."
---

# omega-verdant Pure-Omega Runbook

## 1. Compiler Pin & Pure-Omega Purity
- Keep `~/workspace/omega-verdant` 100% free of `.c`, `.h`, `.cu`, `.ptx`, `.rs`, `.py`, and `node_modules`.
- Locked `omc` digests live in `om/omc.lock` (`darwin-arm64` `~/.local/bin/omc`, Spark `linux-aarch64` extracted from `git -C ~/git/omega-mv.git show main:seed/out/omc`).
- Rebuild all 13 binaries: `sh om/build.sh` (builds macOS Mach-O or Linux AArch64 static ELF + `omega-verdant-serve`).
- Full M1-M4 verification gate (local & Spark): `sh scripts/gate-all.sh`.

## 2. Dual-OS Pure-OM Server & Zero-Framework Web Studio
- `om/server/serve_core.om` shares all HTTP/1.1 + JSON + SSE routes across `serve_macos.om` (`@ng a64 macho`) and `serve_linux.om` (concatenated into `omega_verdant_serve.om` for `omc`).
- Binds strictly `127.0.0.1` (default `18770`, override with `OMEGA_PORT=<port>` for isolated tests; `OMEGA_SERVE_TEST=1` runs headless self-tests).
- `web/{index.html,studio.css,studio.mjs,webgl2.mjs}` must stay zero-`node_modules`, zero-external-URL, and pass `node --check`.

## 3. Native macOS HUD, WASM v128 & Silicon Receipts
- **macOS HUD:** `sh om/macos/build-macos-hud.sh /tmp/omega-studio-hud-macos`, verify with `OMEGA_HUD_CHECK=1 /tmp/omega-studio-hud-macos`.
- **WASM `v128`:** `om/bin/omega-irwasm-v128` emits valid `0xfd` SIMD128 `.wasm` (`--corrupt` emits invalid negative control verified via `WebAssembly.validate === false` in `node`).
- **Spark Grace NEON + GB10 SM121:** Run GPU benchmarks inside an exclusive `spark-window` with `EXIT` trap + `BOARD.md` claim/release, then lint receipts with `omega-receipt-lint check docs/evidence/GB10-RECEIPT.txt docs/evidence/M1-MACOS-SPARK-RECEIPT.txt docs/evidence/NG-SIMD-RECEIPT.txt docs/evidence/VERIFIER-AUDIT.md README.md --json`.

## 4. Upstream `afflom/verdant-studio` Alignment & `VOMC OP 11..14` Adapter
- **Tracked upstream repo:** `https://github.com/afflom/verdant-studio`: check `docs/owner-decisions.md`, `model/ids.toml`, and `studio/src/Studio/Engine.lex.tex` (plus `Studio.Agent.Interface.Transport.lex.tex` / `Studio.Generator.*`) before changing Prism/Observer contracts.
- **API-only repo discipline (`uor/template-contract/2`):** Never open hand-edited PRs against `afflom/verdant-studio`; CI refuses PRs not created by the `afflom-verdant-studio` App via `operate` (`stage-bindings`, `admit`, `propose-command`, `stage-encodings`). Cite pinned `omega-verdant` releases as external authority bindings with pre-registered `R5` refusal vectors.
- **Upstream pin tracker (`track.yml`):** Watch `verdant-engine` release syncs (`authorities.toml`, `ids.toml`, `release-ledger.json`, `standards.lock`) and upstream tags for `UOR-Foundation/lexlean` and `UOR-Foundation/prismpm` (`prism-code-v*`).
- **`VOMC` Prism Adapter (`om/codecs/verdant_codecs.om`, `OP 11..14`):**
  - `OP_STITCH_ADMIT (11)`: Verifies Stitch `tools/call` envelope (`±60,000 ms` window -> `STATUS_WINDOW_EXPIRED=12`, audience -> `STATUS_AUDIENCE_REFUSED=11`, allowlist -> `STATUS_UNLISTED_TOOL=15`, BLAKE3 envelope tag -> `STATUS_VERIFY_FAIL=5`).
  - `OP_PRISM_SEED_OMK (12)`: Enforces strict UTF-8 seed validation (`STATUS_BAD_UTF8=13`) and synthesizes a Gate-64-verified 128 B `OMK1` DAG + 16 B `OMH01` $\mathbb{F}_{p^2}$ ($p=2^{31}-1$) witness from 32 B `.sp2` strand digest + routing blend.
  - `OP_OMK_TO_PRISM (13)`: Re-verifies Gate 64 + `OMH01` (`STATUS_GATE64_REFUSED=14`) and compiles deterministically to `0=WASM_V128` (`WebAssembly.validate` + `prism_step_v128`), `1=GB10_SM121`, `2=GLB_MESH`, or `3=BWF_SYNTH`.
  - `OP_PRISM_SEAL_STCH (14)`: Seals `(wasm, glb, omh_witness)` into a `Holo v6` BLAKE3 Merkle root + 2-frame `.uorc` SHA-256 chain + 3 concatenated 2-of-3 `STCH` XOR erasure shards.
- **Observer manifest:** Sibling `verdant-ui/holo/1` descriptor lives at `omega-observer/verdant-prism/omega-droids-prism.holo`.
