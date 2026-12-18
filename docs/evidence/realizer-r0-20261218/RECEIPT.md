# Omega Realizer Rung 0 + Unified Cortex Verification Receipt (2026-12-18)

## Scope & Outcome
- **Repository:** `omega-mv` (base commit `845d9b0714cc909382522051753700cfbfda232e`)
- **Compiler fix (`seed/omc/omc.om`):**
  - `sp_need` (`xtarget == 0`): reserve 8 scratch registers (`lim = sub a_rmax 8`) instead of 3/5.
  - `canail` (`m == 2` or `m >= 4`): reserve 10 registers (`sub a_rmax 10`) instead of 6.
  - Stock `omc` (`845d9b071`) failed `omega-evidentia/src/evidentia_kernel_v2.om` with `error 12` (register pool exhausted); patched `omc` compiles `evidentia_kernel_v2.om` cleanly (`rc=0`) and compiles `omega-realizer` (`60,155+` combined lines across all 5 real organs).
  - Rebuilt binaries (cold birth from `seed0.hex` via `sh seed/omega-from-seed.sh` + cross-builds):
    - `seed/out/omc`: `7d577b3d7749978acecc89abbe402cdb9087938088f58e6ecda99e008acc4e11`
    - `seed/out/omc-macos`: `fa4b9dcca6c5f0dbad00b7656da7564661d40b0c28c7362a685cd247fb1e331e` (`MAC_SMOKE_PASS` on macOS)
    - `seed/out/omc-x86_64`: `cdf34b30fa2767ba8982962e48c251d364aa31bfe3c995248d43dfb41c44a59c`
  - Compiler suites verified on Spark: `omega-from-seed.sh` (`SIZE_RECORD PASS cases=8`), `gate_diff.om` (`16/16 PASS`), `gate_enc.om` (`PASS mode=source tags=0`), `gate-range.sh` (`GATE-RANGE PASS`, including new `pos_ail_regpool_headroom`), `gate-simd.sh` (`PASS`), `gate-fma.sh` (`PASS`), `gate-regalloc.sh` (`PASS`, including `qemu-x86_64`), `gate-recursion.sh` (`25 cases, 8/8 mutants`), `gate-params8.sh` (`PASS`, including `qemu-x86_64`), `gate-global-view.sh` (`PASS`, including `qemu-x86_64`), `gate-contracts-v2.sh` (`PASS`).
  - **Pre-existing baseline failure reported honestly:** `gate-corpus.sh` failed on `om/gpu/engine/build.sh` line 16436 (`error 3`, undefined `topK` inside `q4ArbProcessTrace`), reproduced identically on stock `845d9b071` `seed/out/omc`. Because `gate-corpus.sh` failed on that pre-existing target, `omc-gate-stamp` was not forced/written.
- **Unified Cortex + `omega-realizer` Rung 0 (`realizer/`):**
  - Pure seeded OM-2 single binary (`1.7 MB` static AArch64, zero Python, zero C, zero `gcc`, zero JSON-RPC or `execve` between internal organs):
    - Installed binary: `~/.local/bin/omega-realizer` (`6596174784f55202a6dacf147aaddd111f4802f78a35e38bb4585b5bc895589f`)
  - Links all 5 real organs in-process: `seed/omc/omc.om` (CoW `fork` clone), `omega-inspector/src/core/{defs,codec,capsule}.om` + static hazard scanner, `core/physis/{types,units,intervals,witness,graph,forward,inverse,barrier}.om`, `M4D2` positive + mutant replay, `omega-evidentia/src/evidentia_kernel_v2.om`.
  - Self-test (`omega-realizer self-test <valid.omev2> <1-byte-flipped.omev2>`):
    - `nat_add_comm_v4331.omev2`: `OMEGA_REALIZER_R0_SELFTEST PASS checks=14`
    - `id_prop.omev2`: `OMEGA_REALIZER_R0_SELFTEST PASS checks=14`
    - `su3_folded_grid_v4320.omev2`: rejected identically by standalone `~/.local/bin/evidentia_kernel_v2 --verify-v2 ... --no-axioms` (`OMEV02_KERNEL_V2_REJECT rc=73`) and embedded Gate 5.
- **Unified Store Migration & Live Spark `:18080` Cutover:**
  - Verified Astra `wsp-bind-64/cell/library.sha`: `52/52 OK`.
  - Retired active old Spark log `~/.config/cortex/cortex.log` (`sha256=2f18d01a5009a50a4d98fafd7f504dd102167745c1d195f7ecc08ca02110fdf1`, `95,176,145` bytes) to `~/.local/share/omega-realizer/backups/cortex.log.retired-20261218` (`chmod 400`).
  - Built unified dynamic-pool `CXLOG001` store `~/.local/share/omega-realizer/cortex.rzl` (`sha256=5d30c1b0c4d38954bccfa5b45b78016aa087b1d15aebd1d56040d5f2c29a9a41`, `96,696,403` bytes):
    - `IMPORT_SPARK OK records=50025`
    - `IMPORT_ASTRA OK omum=171 cxneur=10` (lossless `tip`, `attachments.tsv`, `book.tsv`, `book.ids`, `book.omg`, `library.sha`, 10 `Z*.witness`, 10 `Z*.words`)
    - `STORE_OK records=50206 omrz=0 omum=171 cxneur=10 counterex=0 superseded=7 crc_bad=0 trunc_tail=0`
  - Cut over `cortex.service` on `http://127.0.0.1:18080` (`active`, PID `2176722`, `atlas-vault run CORTEX_TOKEN -- ~/.local/bin/omega-realizer --port 18080 --log ~/.local/share/omega-realizer/cortex.rzl`).
  - Live HTTP verification on `:18080` (positive + negative controls):
    - `GET /health` -> HTTP `200`, `unifiedRealizer: "OMRZ01"`, `capacityMode: "dynamic-enlarge"`
    - `GET /api/cortex/search?q=Cerebrum` (no token) -> HTTP `401`
    - `POST /api/cortex/recall` (`{"query":"mask-xor","limit":1}`) -> hits Astra `mask-xor/v1`
    - `GET /api/cortex/get?name=Cerebrum&space=science-atlas` -> returns Spark `Cerebrum` entity
    - `GET /api/cortex/search?q=zebra+banana+xylophone` -> `{"results":[],"degraded":[],"elapsedMs":0}`
    - `POST /api/cortex/brain/usage` -> `entities: 17902, claims: 32106, spaces: 17, omum: 171, cxneur: 10, superseded: 7, crcBad: 0, truncTail: 0, ftsIndexMismatches: 0, supersedeIndexMismatches: 0, alarms: []`
    - `GET /api/realizer/status` -> `organs: 5, records: 50206`
    - `GET /api/realizer/cxneur` -> all 10 `CXNEUR01` witness/semanticId pairs
  - Pre-cutover `:18099` test also verified `write` into Brain space -> HTTP `409`, `write` v1 + v2 (`supersedes: rz-test-v1`) -> default search hides v1 while `include_superseded=true` returns both, and post-write `verify-store` reports `crc_bad=0 trunc_tail=0`.

## Explicit Gaps & Held Actions
- `wsp-bind-64/` (~33 GB on Spark, containing `lattice/` 21G, `edits/` 5.8G, `cell/C5` 1.2 GiB checkpoint) was **not** deleted; only its `cell/library/` semantic records (`171 OMUM` + `10 CXNEUR01`) were merged into `cortex.rzl`.
- Company Brain write endpoints (`/api/cortex/brain/{write,confirm,import}`) return explicit HTTP `501` until implemented (live `brainEntries: 0`).
- Optional `:18081` Rust/ONNX embedding encoder (`cortex-encoder-rs`) is not embedded in `omega-realizer`; Rung 0 runs pure-OM-2 lexical + exact-ID/semantic/witness/`CXNEUR01` recall.
- `astra-cortex-mcp` remains untouched until Rung 3 retires external MCP tools cleanly.
- GPU work: `NOT_RUN` (CPU-only Rung 0).
- External URLs: none referenced in this receipt.
