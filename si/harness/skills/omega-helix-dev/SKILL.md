---
name: omega-helix-dev
description: "Build, verify, benchmark, and release the pure-Omega omega-helix repository across macOS ARM64, DGX Spark GB10, Linux x86_64, and CI."
---

# Omega Helix Cross-Platform Dev, CI, GB10 H2H & Release Runbook

## 1. Three-Platform Build & Test Hygiene (`macos`, `x86linux`, `aarch64`)
- **Pure-Omega gate first:** Run `sh scripts/verify-om.sh` to verify native builds, CPU smoke tests, all 8 pillars, and all 4 byte-traceability locks (`BTLOCK_OK`) directly in Omega. Reserve Python strictly for independent `f64` referee mathematical oracles (`tests/`) and Studio stdlib tests.
- **Host target header (`scripts/build.sh`):** Portable `.om` targets (`tok`, `openwaldo`, `univ`, `interchange`) must emit `target a64macos` on `Darwin/arm64`, `target x86linux` on `Linux/x86_64`, and no target override on `Linux/aarch64` (before `om2`).
- **Multi-site `.om` composition ripple:** Whenever a new `.om` unit is called from `native/cli.om` or `native/gpu/gg.om`, update **all** manual concatenation lists: not just `scripts/build.sh`, but also `tools/contrast/Makefile` (`MODEL := ...`), `tests/gpu-disasm.sh`, and standalone test drivers.
- **`x86linux` / `x86efi` dynamic-heap & `omc` rules:** `target x86linux` and UEFI targets refuse dynamic `global ... *` (`error 25`); pair dynamic-heap modules (`native/rev.om`) with static stubs (`native/norev.om`) on those targets. Never place `ret` after `exit` (`omc error 17`).
- **Cross-platform `target a64macos` test guards:** Spark's Linux `omc` rejects `target a64macos` (`error 25`). Guard `target a64macos` builds and Mach-O checks behind `if platform.system() == "Darwin":` and execute the native Linux ELF on `Linux/aarch64`.
- **Binary resolution across scripts & tests:** Every script (`verify.sh`, `quickstart-cpu.sh`, `demo-10s-wow.sh`, `verify-30s.sh`) and Python harness (`test_adaptive_loop.py`, `chain_runner.py`) must select `ollm-macos` on Darwin, `ollm-x86linux` on Linux `x86_64`, and `ollm` on Linux `aarch64`.
- **`x86linux` register pressure (`error 12`):** `omc` has no register spilling and tighter slot ceilings on `x86_64` than AArch64. After editing `native/univ/*.om` or `native/*.om`, test compilation with the published `omega-compiler-*-linux-x86_64.tar.gz` under `qemu-x86_64` on Spark before pushing CI.
- **Standalone `omc` tarballs:** `efirt.om` is not bundled in standalone `omc` tarballs; guard `TARGET=a64efi` on `[ -f "${EFIRT:-$(dirname "$OMC")/../a64efi/efirt.om}" ]`.

## 2. GitHub Actions CI (`.github/workflows/verify.yml`)
- Use `actions/checkout@v4` with `fetch-depth: 0` (required by `tests/test_adaptive_loop.py` `HEAD^` baseline check).
- Download pinned `omc` tarballs + `.sha256` from `https://interplane.io/omega/downloads/`, verify with `grep -F <tarball> *.sha256 | sha256sum -c -` (Linux) or `shasum -a 256 -c -` (macOS), and run `xattr -cr omc && codesign -s - -f omc` on macOS.
- Watch `gh run watch <run-id> --repo drakestapleton/omega-helix --exit-status` to 100% green across `linux-x86_64`, `linux-aarch64`, and `macos-arm64` before cutting a release tag.

## 3. Remote Spark Verification & Fair GB10 H2H Benchmarks
- Sync cleanly without macOS extended attributes or caches:
  `COPYFILE_DISABLE=1 tar --exclude='.git' --exclude='._*' --exclude='.DS_Store' --exclude='build' --exclude='.cache' --exclude='__pycache__' -cf - .`
- On Spark, check the SHA-256 of `~/.local/bin/omc` against the Harness checkout's `PIN` before use. Override `OMC="$HOME/canon/omega-mv/seed/out/omc"` only for legacy gates pinned to `28fca13d...`.
- Follow `nvidia-gb10` window discipline (`CLAIM`/`RELEASE` in `~/handoffs/BOARD.md`, `spark-window open ... --wait` with `EXIT` trap, 10 s GPU RM cooldown between GPU processes).
- For fair `gtrainb` steady-state H2H against PyTorch (`tests/bench_pytorch_h2h.py`, `~/.venv/bin/python3` on Spark): match `H=12` (`P=15,833,472`, `init ... 4096 256 384 12 1536 8 64 1 60000 3000 16`) and pass `every = UNTIL` (e.g. `35 35` minus `5 5`) so 380 MB `f64` `ocksave` disk I/O is not mixed into per-step GPU compute. Never commit `.ck` checkpoints under `evidence/`.

## 4. `oracle.py`, `OLLMSP01` & Python Stdlib Test Contracts
- Run Python suites with `python3 -W error::ResourceWarning` (use `with` on `urlopen`, close `urllib.error.HTTPError` via `try: ... finally: e.close()`, and call `srv.shutdown(); srv.server_close()` in `finally:`) and `python3 -W error::SyntaxWarning -m py_compile`.
- `tests/oracle.py` `xprep` requires `<|endoftext|>` delimiters so `ollm-held.bin` is non-empty for `xeval`.
- `ollm gcheck` takes 2 args (`ck`, `corpus`); for `V > 256` (`init` or `initpg`), `odopen` reads 2-byte `u16` tokens and exits `25` on raw UTF-8 text (`README.md`), so always `bpefit`+`bpeenc` a `.tok` file first and keep CPU `f64` `gcheck` shapes small (e.g. `V=4096 T=32 D=64 H=1 F=128 L=2 B=4`, not `V=4096 D=256 T=64 B=8`). `ollm kvcmp` requires `V > 256` and a `bpefit` merges file.
- Fast negative controls: `OLLM_ORACLE_MUTANT=tiemaxa python3 tests/oracle.py selftest-v1` (`rc=1`), and flipping 1 bit at byte offset 48 of an `OLLMSP01` `.sp` trips `ollm spapp` with `rc=61`.
- In POSIX `sh`, never check `$?` after `cmd | tail` (pipe masks exit code to `0`); redirect to a temp file, capture `$?`, then `tail`.

## 5. Pure-Omega RFC 8032 Ed25519 Release Signing
- Compose on Spark with `printf 'om2\n'` at top followed by `omega-mv` `sha512.om`, `ed25519.om` (do not strip `om2`), `ed_sign.om`, and `sign_ddc.om`.
- Keep the 32-byte hex seed strictly outside git (`~/.config/omega-helix/release-*.key`, `chmod 600`); commit only the 64-hex public key (`evidence/<tag>/release-pubkey.ed25519.hex`).
- Dual-verify every signed `SHA256SUMS.txt` with both pure-Omega `edverify` (strict mode 0) and Python `cryptography` `Ed25519PublicKey.verify()`.
- **Release README banner & superseded PR sweep:** When cutting a release, update `README.md`'s hero banner (`assets/twitter-v<X>.jpg`, `< 1 MB`, `1280px` wide) and version badge in the same release train so the repo front page matches the release tag, and sweep open draft/WIP PRs to close any whose changes already shipped on `main` (linking the shipped release/commit receipt).
- **Interplane compiler pin & git-only URL rules:** The Linux `aarch64` compiler checksum filename on Interplane is `omega-3086ed3ca106.sha256` (not `*-linux-aarch64.sha256`). For git-only Interplane mirrors whose HTML page is `404`, verify HTTP `200` via `/drakestapleton/omega-helix.git/info/refs?service=git-upload-pack` rather than bare `/drakestapleton/omega-helix`.

## 6. Four Byte-Traceability Invariants (Do Not Regress in GB10 / Phase 1 Kernels)
1. **No unordered cross-CTA FP atomics (`native/gpu/gm.om`):** Audit emitted SM121 SASS with `gm_audit_no_fp_atomics` (fail closed on `ATOM`/`ATOMG` FP opcodes) and use fixed-order reduction trees or exact associative `i64` Q30 fixed-point accumulation (`gm_reduce_i64_fixed`).
2. **Epoch ping-pong Grace ↔ Blackwell sharing (`native/gpu/ring.om`):** GPU reads immutable bank `epoch & 1` while Grace stages `(epoch + 1) & 1`; fail closed (`-8` / `RING_ERR_EPOCH_VIOLATION`) on any mid-step active-bank mutation or mid-step commit; swap only at deterministic step boundaries with `cpufence`.
3. **Receipt-logged JIT promotions (`native/gpu/ejit.om`):** Admit only bit-identical schedules through the 4-wall gate, record `(step_index, gen, kernel_sha256)` on every flip, and verify exact digest & step order on deterministic replay (`EJ_ERR_REPLAY_DIGEST` / `EJ_ERR_REPLAY_ORDER`).
4. **Exact fixed-point reversible residuals (`native/rev.om`):** Preserve `REV_FL_Q32` (`i64` Q30 `(x + F) - F == x`, 0-bit reconstruction error across extreme dynamic range / BF16 branch outputs) and bit-identical backward passes (`rev_det_bwd_selftest`).

## 7. Omega Helix Studio UI, Security & Remote Contracts (`tools/studio/`)
- Keep `tools/studio/ui/` aligned with `aienos.com` craft: pitch-black `#000000` starry dark mode + clean light mode (semantic CSS vars only: never hardcode dark hexes), native `<dialog closedby="any">`, and zero inline `<script>` under `script-src 'self'` CSP (use synchronous external `theme-init.js` for FOUC prevention).
- **CSS specificity & dedup hygiene:** Define modifier badge classes (e.g. `.badge.apu-b-{sps,ov,merkle}`) *after* base `.badge` with explicit `border: 1px solid ...`, and never duplicate rule blocks inside `@media` queries.
- **Headless Spark Studio launch:** Start headless Studio with `--headless --no-open` (there is no `--no-browser` flag); preserve Orca-style SSH remote/pairing/tunneling CLI & API patterns (`tools/studio/ssh_remote.py`, `~/.ssh/config` discovery, managed `ssh -L` `TunnelManager`, `/api/remotes*`).
- **Bounded manifest & cross-platform `apuweave` security invariants (`DRA-1021`, `#23`, `#25`):**
  - Open caller-selected shard manifests with `O_RDONLY | O_NONBLOCK`, verify `stat.S_ISREG(fstat(fd).st_mode)` (rejecting FIFOs/devices/dirs without blocking), and enforce `MAX_MANIFEST_BYTES = 1 MiB` (`1048576` B) + `MAX_MANIFEST_ENTRIES = 2048` before spawning workers.
  - On non-Linux hosts when `shards_dir` is a directory, synthesize `out_dir/shards.list` from `sorted(p for p in src.glob("*.tok") if p.is_file() and not p.name.startswith("."))` (skipping macOS `._*` AppleDouble files and `*.tok/` subdirs); clamp `workers <= 16` (`APU_MAX_WORKERS`); match native `apu_parse_list_line` 2/3-column parsing so `out_packs` never pulls stale `.sp2` files.
- **Tokenizer alignment & Arboris bypass:** Default `V=256` presets (`OMG` / `nano`) must set `tokenizer: "byte"` (not `"bpe"`); use multi-order `3/2/1-gram` Arboris recall + multi-seed OMG corpora so demo bypass telemetry is realistically non-zero (`33-94%`).
- **BPE (`V > 256`) & Raw-Byte Wrapper Parity (Never Verify Only `V=256`):**
  - Whenever editing `tools/studio/{chain_runner,server,cli}.py`, `tools/runtime/{sleep_cycle,compile_green,anti_dna}.py`, or `tools/commons/trust.py`, test a real BPE (`V=300`) multi-strand run end-to-end: forward `merges.bin` to `eval`, `speval`, `spclip run`, `sample`, `spguard`, `sleep`, and `green`; BPE-encode raw UTF-8 text via `ollm bpeenc <merges> <V> <in.bin> <out.tok>` before `fcache`/`trainf`; and always pass `encoding="utf-8", errors="replace"` to `subprocess.run(..., text=True)` on any command capturing sampled model bytes.
  - Keep `verify_sovereign_trust` supporting both sequential chains (`L2->3 -> L3->4`) and parallel sibling forks (identical `base_L` & `base_hash`, as produced by `omega-helix forge`) while failing closed on layer/hash mismatches.
  - Keep `ssh_remote.py` macOS-safe (`nohup` fallback when `setsid` is unavailable).
- **Installed-Prefix External-CWD Smoke & UI Static Gate:**
  - Before landing `omega-helix` changes, reinstall (`OMC=~/.local/bin/omc NO_COLOR=1 sh install.sh --prefix ~/.local --no-download`) and run from an external directory (e.g., `/tmp`): `omega-helix doctor --json`, `omega-helix port-check --json` (`9/9`: keep `tests/oracle.py` in `install.sh`'s staging `tar`), a BPE 2-strand `setup --non-interactive --forge --json` + `spclip ... --json` + `verify --json`, and a live HTTP sweep (`POST /api/chains/start`, `sample`, `GET /api/trust/verify`, `POST /api/runtime/spforge` with `merges_bin`).
  - Run `node --check tools/studio/ui/app.js`, ensure `api()` auto-`JSON.stringify`s plain object bodies, verify all `$("...")` IDs and `/api/*` routes match `index.html`/`server.py`, and keep `tools/studio/ui/` free of hardcoded local paths or unwired controls.
- **AI-Drivable CLI & `--json` Error Hygiene:**
  - Keep `omega-helix agent --json` and `llms.txt` (copied by `install.sh`) synced with real tested CLI flags (e.g., `spclip create <out> <base.ck> --strand <a.sp> --strand <b.sp> --weights 500,500 --mode 1 --tau 1000 --json`).
  - Every CLI subcommand supporting `--json` (including `argparse.REMAINDER` wrappers like `spclip` and validation/exception failures in `main()`, `cmd_forge`, `cmd_distill_run`) must emit parseable JSON (`{"ok": false, "error": "..."}` on error) to stdout rather than stderr-only text.

## 8. Spiral-2048 (`OLLMSP02`), Full-APU `apuweave` & SM121 78-Slot Silicon Baselines
- **Pure-Omega Spiral & Full-APU CLIs (`native/spiral.om`, `native/apu_weave.om`):**
  - `ollm spcryst <base.ck> <domain.tok> <out.sp2> <f_exp> <lambda_milli> [max_toks=4096] [strand_id=1] [quant_bits=4]`: zero-backprop analytical Cholesky crystallization with Arboris/Rho-1 surprisal weighting into 80-byte Merkle `OLLMSP02` W4/f64 packs (1-bit header/payload tamper `rc=61`, base mismatch `rc=62`).
  - `ollm spweval <base.ck> <eval.tok> <top_k> <W> <s1.sp2> ...` and `ollm spwsamp` (or `spsamp` auto-dispatch: always probe `OLLMSP02` via non-fatal `fopen`/`read`/`fclose`, never `oprd`, so 8-arg `OLLMSP01` `spsamp` with numeric seed never exits `70`).
  - `ollm-gb10 apuweave <base.ck> <shards_dir_or_list> <out_dir> <f_exp> <lambda_milli> <max_toks> <quant_bits> [workers=16]`: fires 48 Blackwell SMs (`gfcache` + `ggxw` over uncached `nvalloc(..., false)`) simultaneously with 20 Grace ARMv9 cores (`fork()` + `bonClosePrevPipes` + `MAP_SHARED` ring).
  - `ollm-gb10 nvfp4 4096 4096 8192 20`: live SM121 `OMMA.SF.16864` NVFP4 Tensor Core benchmark & exactness check.
- **Verified DGX Spark GB10 Baselines (do not regress; tip `193389d`):**
  - `GPU_DISASM_OK slots=78 bad=0` across default, `D=1536`, and `D=2048 T=512 F=8192` (`RMSF`/`RMSB`/`CE_BF16 <= 72 GPR`).
  - `15.83M` H2H (`B=64 T=256 L=8`): **`63.34 ms/step` (`258,648 tok/s`, `24.57 TF`)**: beats `torch.compile` (`63.64 ms`).
  - `116.6M` (`D=768 L=16`): **`104.52 ms/step` (`39,190 tok/s`, `27.43 TF` full / `31.97 TF` fwd+bwd)**.
  - `Spiral-2048` (`D=2048 L_phys=8×NP=4=32L`, `1.083B` eff): **`368.28 ms/step` (`5,561 tok/s`, `36.12 TF` full / `40.46 TF` fwd+bwd)**.
  - Live SM121 `OMMA.SF.16864` NVFP4: **`458.9-462.9 TFLOP/s`** (`91.8%-92.6%` of `500 TF` peak, bit-exact `PASS`).
  - Full-APU `apuweave` (64 W4 strands): **`3.915 s` steady-state (`16.35 strands/s`)**, live `90%` GPU + `91.7%` all 20 Grace cores (`93.8%` of `2.0×` overlap), `64/64` tamper `rc=61` PASS.
- **120M+ / Cross-Platform Native Invariants (Do Not Regress):**
  - All parameter & GPU arena loops (`spec.om:osp_basehash`, `osp_hsnap`/`osp_hrest`, `context.om` `nvalloc > 15.26 GiB`) must use `bound 9223372036854775807` or `OCKC`-chunking; keep `spclip` max depth `>= 24`.
  - Linux `apu_scan_dir_entry` (`native/apu_fabric_linux.om`): check `linux_dirent64.d_type` at offset `p + 18` (`DT_REG=8`, `DT_LNK=10`, `DT_UNKNOWN=0`) and verify `DT_LNK`/`DT_UNKNOWN` via Omega's arch-portable 1-syscall `stat` (`and apu_get4_io 16 61440 == 32768`, `S_ISREG`): never `fopen+fseek+getdnts` heuristics (misclassifies `/dev/null` symlinks and opens untrusted targets).
  - macOS cold store (`native/mio.om`): grow dynamically on demand to avoid `rc=103` bounds traps on large checkpoints (`tests/test_sp_closed_form.py` 19/19).
  - Avoid AArch64-only `fma` in portable `x86linux` tests (`add mul` instead); keep `verify-om.sh` Sections 11 (`SPIRAL_WEAVE_OM_PASS`) & 12 (`APU_WEAVE_OM_PASS`) green across macOS and Spark.
- **`D=2048` Helix Razor Overnight Training & Bundling Invariants:**
  - `V` is hard-capped at `4096` (`ogok`); `D=2048 T=128 H=32 F=4096 L_phys=8 NP=4 (LV=32) B=32` (`277.1M` base / `1.08B` 32L eff, `6.65 GB` `.ck`) is the verified fastest `D=2048` shape (`~636 ms/step`, `41.8 TF` BF16).
  - Use `LR_MICRO=250` (`2.5e-4`) for `D=2048 32L-eff` (`LR_MICRO=1500` diverges post-warmup).
  - Keep `.tok` chunks `<= 30 MiB` (`ODCAP=33,554,432 B`), pass `<merges4096.bin>` as the **5th arg** to `ollm-gb10 geval` whenever `V > 256` (4 args exits `2`), and use `APU_SUMMARY` from Full-APU `apuweave` (~14 min/2,048-strand bundle) rather than blocking on the slow 45-min CPU `spweval` probe.
- **SM121 NVFP4 (`OMMA.SF.16864`) Training-Loop Invariants (slots `88..95`, `gtrain4`/`gnv4gemm`/`gnv4cmp`):**
  - Apply 2-level tensor pre-scaling (`pre_scale` in `gkarg[9]` + `alpha = 1/(sA*sB)` in `gkarg[25]`: `sW=16.0`, dynamic `gggrad_sc = max(4096, 2*R)`) and keep LM-head backward in BF16 so `dLogits` never underflows `UE4M3`'s `2^-6` normal floor.
  - Reset `ggmm4_sc 1.0 1.0` on **every** BF16 / Split-K fallback path in `ggxwh`/`ggxwth`/`ggwgh` so scales never leak into subsequent `ggmm4` calls.
  - **SM121 SASS & QMD hazards (`gk.om` / `gr.om`):**
    - QMD CB0 (`gbq1 43` `SIZE_SHIFTED4=64`) is capped at `1,024 B` (`gkarg[0..31]`, `cb < 1024`); reuse unused aligned slots (`gkarg[6..7]`, `[14..15]`, `[26..27]`) for fused epilogues when `nz == 1`.
    - Separate `ISETP` from `@P0 BRA` / `@P1 LDG` by `>= 14` cycles (hide behind `OMMA.SF`); drain (`NOP wt=gkpend`) or save/restore `gkpend` around `grbfwd_mk` after `LDG`/`STG`/`STS` (`grbfwd_mk` clears `gkpend`).
    - Never use `gkldc64 10 ...` while `R11` holds live `tid >> 1`, never put `R125` on a `.WIDE` instruction in a 128-GPR kernel (`gpu-disasm.sh` counts `R125+1 = R126 > 128`), and route fused epilogue outputs to separate buffers (`gga1 43/44`) to avoid cross-CTA aliasing with inputs (`gga1 41/42`).
    - Split-K `s > 1` requires `gkmagic(nz, nz)` with `gkarg[24] = -nz` (`gkmagic(nz, 1)` fails `GX 99 -33`); for BF16-activation `dW`, keep `ggdw_nv4_ok` (`m*n >= 786432`) so standalone `grqnv4t` DRAM reads don't regress small `D=384` shapes.
  - **Pure-GEMM & `G > 1` Microbatch Alignment Invariants:**
    - Keep `LSTR` (`og[32]`) a multiple of 8 `f64`s (`32`-aligned) so Layer `l >= 1` BF16 weight shadows `ggwh(o)` stay 16-byte aligned for `LDG.E.128` (`slots 67/68`); place non-8-aligned per-layer params (e.g., Linear Attention `dg[L, H]`) **after `gf`** (`og[33] + D + l*H`).
    - Whenever `G = og[44] > 1`, ALL sequence/attention launches (`ggatt`, `ggfa_bwd`, `grcol`, row grids) MUST use `ggbmicro` (`B / G`): launching full `B` triggers a `4×`/`8×` OOB MMU fault. Scale `grce_bf1` by `1/(B_eff * T)` in `gkarg[10]`, and keep `ggfwd_lcnt`/`ggbwd_lcnt` exact for `gbbegin(cnt)`.
    - `initpg` syntax (`17`/`18` argc): `initpg CK V T D H F L B SEED TOTAL LRMICRO G LP LC NP [ARCH_FLAGS]` (default `896` = Linear Attn `128` | DyT `256` | NV4 Act `512`; `384` = Linear Attn | DyT). On the Pure-GEMM 112-slot table, `sh tests/gpu-disasm.sh --all` validates `94` active SM121 slots (`GPU_DISASM_OK slots=94 bad=0`).
    - Before running live Spark GPU commands (`gtrain*`/`gtrainpg`/`gbcmp2`/`gnv4cmp`), check `ls /dev/aien-gpu /dev/nvidiactl`; when Spark is in `NO_GPU_MOD`, stop after CPU `verify-om.sh`, `gcheck`, and `gpu-disasm.sh --all` and report the GPU driver prerequisite cleanly.
- **`/dev/aien-gpu` Pure-Omega Backend & Live Baselines (`a909888` / PR #39; Fused NVFP4 `3a22339` / PR #45):**
  - `native/gpu/context.om` matches `aien_gpu_uapi.h` ABI v1 (`handle @20`, `mmap_off @24`, `st @32`) and auto-selects `/dev/aien-gpu` whenever `/dev/nvidiactl` is absent (zero `nvidia.ko`, no env var needed).
  - Build standalone 16 KB pure-Omega M16 hardware gate via `TARGET=aien-m16 sh scripts/build.sh` (`native/gpu/aien_m16.om`).
  - Verified live on Spark `/dev/aien-gpu`: `nvfp4 4096 4096 8192 20` **`456.80 TF`**, standalone `gnv4gemm` `4096×4096×8192` **`239.07 TF`** (Fused 2× unroll, `3a22339`) / **`280.27 TF`** (3-stage XOR-swizzled), `15.83M` `gtrain4` **`64.54 ms` (`253.9k tok/s`)** / `loop2x4` **`62.32 ms` (`262.9k tok/s`)** (`+0.0038 nats` vs BF16), `58.7M d2048_l1_b16` **`37.35 ms` (`+29.0%` full / `+49.6%` fwd+bwd)**, `D=2048 8x4 gtrain4` **`12,840 ms`** (`1.17×` vs `nvidia.ko`), `verify-om.sh` PASS.
  - Exact test invocations: `sh tests/gpu-disasm.sh --all` (`--all` required -> `bad=0`) and `OLLM_GB10_LIVE=1 python3 -m unittest tests/test_gpu_nvfp4_train.py -v`.
