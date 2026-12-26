---
name: omega-droids
description: "Build and run pure seeded OM-2 droids, encode and replay Helix OMG rules, and verify OLLMSP02 strand sampling, crystallization, and Spark safe drafts."
---

# Pure-Omega Autonomous Droids Runbook

## 1. Non-Negotiable Principles
1. **Call them `droids`, never `bots`** across APIs, UI, HUDs, CLI, prompts, and docs.
2. **Zero TinyStories:** Never route droids to Spark `:18097` (`hop-omega-chat`, `ollm-ck02-v4096`) or TinyStories `.ck` checkpoints (`omega-v2.ck`).
3. **Non-English droid internals:** Droid-to-droid messages and Tier-1 local reasoning stay in Omegese (`T-002` Trinary + signed `ocb2:` 3-digit codebook, `R45` wire), native `.om` `omg` AST token streams (`ollm omg pack/decode/samp`), and binary capsules (`ORESSD01`, `OMCAPS01`, `OMTN01`, `OMBTJ01`). Translate to English only at the outer human boundary (`q36-35b` via `omega-router` `:18090`, or human UI).
4. **`OMCG01` Write Policy:**
   - **Docs/checksums/hygiene:** Auto-heal with reversible `OMBTJ01` undo journal; land Interplane-first.
   - **`.om` code edits:** Stage an isolated `droid/*` candidate for required review. Do not open or push a routine PR or push main. Follow [native landing](../../docs/NATIVE-LANDING.md).
   - Submit finished work as codex/submit-* or droid/submit-* in the enrolled Spark workspace repository. AEGIS 5 checks the exact head locally. Keep drafts on other branches. Preserve all required verification and review. Confirm pickup in the receiver pending or verified record for that head. Mac-only commits are invisible. The omega-fleet codex/land-* and droid/land-* lane is restricted to eligible documentation.
   - **`spark-mail` (`:18092`):** Read `~/.local/share/sovereign/mail/inbox/*.json` via `fopen`/`getdnts` and write `drafts/droid-draft-*.json` with `"requires_human_send": true` only. Never write `sent/` or hit SMTP `:2525`.
   - **Hard forbidden targets:** `omega-mv` write (from downstream repos), `nntc`, `/boot/efi`, `efivars`, `.git/` raw objects, and `.c/.h/.py/.js/.ts/.html/.css` inside pure-OM-2 repos (`omega-resir`).

## 2. Tiered Local Model Cascade (Zero Unwanted GPU Wakes)
| Tier | Purpose | Allowed Models / Endpoints | Prohibited |
|---|---|---|---|
| **Tier 0** | Deterministic audits, `getdnts` scans, SHA-256 verification, `OMEM01` memo hits, `T-002` wake frames | `resir_bot`, `resir_bot_linux`, `fleetd` `dp_run_patrol_cycle` (0 LLM tokens, `< 5 ms`) | Any LLM call |
| **Tier 1** | Non-English Omegese / `.om` code reasoning & fast local specialization | Spark CPU `:18098` `omega-llm-15.8m-om2.ck` (`champ_r17_p21_h2315347.ck`), `omega-code-v3.ck`, `P1_om2_rlvr_15m.sp`, `ollm omg` native AST token models + `< 30 KB` `OLLMSP02` W4 `spcryst` crystals (`~/.local/share/omega-droids/strands/`) | **NEVER `:18097` TinyStories** |
| **Tier 2** | Human-facing English prose (external email drafts, PR writeups) only when GB10 GPU is free/warm | Spark `omega-router` (`:18090`) -> `q36-serve` (`:18091`, `qwen3.6-35b-a3b-w4-mtp`, 20-min idle auto-unload) | Unprompted cold GPU wakes during silent background cron |

## 3. Canonical Formats & DNA Crystallization (`OLLMSP02` `spcryst`, `.omg`, `.omk`, `.omkp`, `.omds`)
- **Format consolidation (never conflate these):**
  - `.om` = human-readable Omega source (viewport).
  - `.omg` (`OMGC`, `V=256`) = canonical De Bruijn AST token stream (`ollm omg pack/decode/samp`, `O(1)` bitmask).
  - `.omk` (`OMK01`, `V=1024`) = hierarchical Re-Pair motif DAG (`16 B` header + `4 B`/motif table + 10-bit packed tokens, `basis_hash`-sealed, self-bootstrapped by `omega-helix/tools/omkc/omkc.om` + `omkc_direct.om`).
  - `.omkp` (`OMKP`, `24 B` hdr) = droid wire frame over `.omk` (`Gate 62/63/64`); zero-header RDMA silicon fabric = `omega-helix/tools/omkc/telepathy.om`.
  - `.omds` (`OMDS01`) = general dataset/trace container (git commits/diffs/JSONL): **never call `.omds` `.omk`**.
  - `.sp2` (`OLLMSP02`) = `< 30 KB` W4 crystallized droid strand (`spcryst`, 1-bit tamper refusal `rc=61`).
- Never commit `.ck`, `.sp`, or `.sp2` binary checkpoints into git; store strands under `~/.local/share/omega-droids/strands/` and commit only text receipts + SHA-256 hashes.
- **Exact `ollm` binary with `spcryst`/`spweval`/`bpeenc`/`omg`:**
  - Spark: `/home/drakestapleton/.local/opt/omega-helix/bin/ollm` (note: `~/work/ollm-helix-rlvr-20261121/bin/ollm` and `hop-omega-chat/ollm` do **not** implement `spcryst` or `omg`).
  - MacBook: `/Users/drakestapleton/.local/opt/omega-helix/bin/ollm-macos`.
- **Match tokenizer to checkpoint vocabulary (`V=4096` vs `V=256`):**
  - `omega-llm-15.8m-om2.ck` (`OLLMCK03`, `V=4096, T=256, D=384`) and `omega-code-v3.ck` (`OLLMCK02`, `V=4096`): encode pure `.om` sources with `ollm bpeenc /home/drakestapleton/work/ollm-loop-20261121/data/omega4096.bin 4096 <in.om> <out.tok>` (raw odd-byte text fails `odopen` with `rc=21`; `omg pack` exits `rc=30` on full `.om` files because `omg` targets the `V=256` subset).
  - `V=256` `omg` AST checkpoints only: encode with `ollm omg pack <in.om> <out.tok>`.
- Prefer `OLLMSP02` Spiral-2048 W4 `spcryst` over `spforge` on 8L+ checkpoints (`spforge` exits `16` on large `V=4096` caches; `spcryst` produces ~18 KB W4 crystals with cryptographic 1-bit tamper refusal `rc=61`):
  ```sh
  OLLM=/home/drakestapleton/.local/opt/omega-helix/bin/ollm
  $OLLM bpeenc ~/work/ollm-loop-20261121/data/omega4096.bin 4096 <in.om> /tmp/domain.tok
  $OLLM spcryst ~/.local/opt/ollm/omega-llm-15.8m-om2.ck /tmp/domain.tok ~/.local/share/omega-droids/strands/<name>.sp2 64 1000 1024 1 4
  $OLLM spweval ~/.local/opt/ollm/omega-llm-15.8m-om2.ck /tmp/domain.tok 1 8 ~/.local/share/omega-droids/strands/<name>.sp2
  ```

### Encode and replay a Council rule

Use this workflow when a Council response contains OMG program bytes or a Collider adapter rejects a proposed rule. Select the V=256 Helix binary used for the experiment. Run the [codec check](scripts/check-omg-codec.sh) with `OLLM` set to its executable path. It packs a six-input rule, decodes it, packs it again, compares both encodings with golden bytes, then exercises two rejection cases. It runs locally without model weights.

| Input or task | Helix command | What to check |
|---|---|---|
| Omega source in the supported subset | `ollm omg pack rule.om rule.omg` | Save the token file. The command writes its receipt to stdout. |
| Complete token file | `ollm omg decode rule.omg recovered.om` | Check exit status, re-pack and compare bytes. Names can change during decoding. Compile and run the recovered rule against a known answer for the intended experiment. |
| Grammar-guided generation from a V=256 checkpoint | `ollm omg samp BASE.ck SEED MAX_TOK TEMP_MILLI out.om` | The sampler masks invalid tokens and decodes a whole unit. It accepts a checkpoint alone. |
| Role-specific sampling | `ollm spwsamp BASE.ck prompt.tok MAX_TOK TOP_K TEMP_MILLI role.sp2 > response.raw` | This path loads the strand and emits a continuation. It has no OMG grammar mask. Archive the raw response before interpreting it. |

For a saved V=256 strand response, remove exactly the one final line feed added by the CLI. A generated token can itself be a line feed. Keep the exact binary prompt, the declared return type and the framing used in the run. For the Collider's single-return fixture, take the sampled expression through its first function END, then append the registered neutral main and unit terminator for decoding. Count a missing END as incomplete. A nested or multi-statement grammar needs its own boundary rule.

Record the Helix revision, executable digest, checkpoint and strand digests when used, prompt and response bytes, sampling settings, decoder status, and task outcome. For the Collider, evaluate the rule on a known poset and check the verifier's pick against the offered zero-based positions. A decoded pick of one fails for a one-item list. Credit a live Council round only after two executable rules disagree, the verifier selects an eligible puzzle, and the oracle evaluates it.

## 4. Verified `omc` & Sandbox Traps
- **`execpure` stdin hang:** Always redirect child `fd 0` (closed stdin pipe or `/dev/null`) before calling `execpure`/`execprog`; otherwise a child reading stdin blocks indefinitely on inherited SSH stdin.
- **No globals as array arguments (`error 19`):** Copy `global` buffers into an outermost-block `new uchar N 0` local array before passing to `view uchar *` / `edit uchar *` helpers.
- **Register pool (`error 12`):** `omc` keeps loop counters and locals alive across a function (16-reg cap). Keep functions small (1 loop, <= 6 locals) and split nested loops or multi-`get` comparisons into tiny leaf helpers.
- **Reserved words (`error 16`):** Never name locals `out`, `part`, `sub`, `le`, `open`, `len`, `ops`, `fresh`, `seal`.
- **`get` threshold arity (`error 4`):** `gt get x 0 0` requires both index `0` and threshold `0`.
- **Mac `68a590c3` vs Spark `85b84c6d` `target x86linux`:** Mac's Nov 18 pinned `omc` (`68a590c3`) rejects `execpure` and dynamic `global ... *` (`enlarge`) under `target x86linux` (`error 25`); Spark's `85b84c6d` compiles both.
- **Portable Linux `getdnts`:** Open directories with `fopen path 0 len 0 0` (`O_RDONLY = 0`, identical across AArch64 and x86-64 Linux; `O_DIRECTORY` differs between AArch64 `16384` and x86-64 `65536`).

## 5. Services, Live Endpoints & Verification
- **Spark `systemd --user`:** `omega-router.service` (`:18090`), `omega-fleet.service` (`:18500`), `spark-mail.service` (`:18092`). Confirm `nvidia-smi` stays idle (`0%`) unless Tier 2 was explicitly requested.
- **Safe `omega-fleet` rebuilds (avoid `ETXTBSY`):** Stop `omega-fleet.service` on Spark before `make spark-build` / `spark-test`, then start it and verify `systemctl --user is-active omega-fleet.service`.
- **Live `fleetd` HTTP API (`:18500`):**
  - Canonical state/cascade JSON: `GET /api/v1/graph` (unmatched paths like `/api/droids` or `/api/v1/state` fall back to SPA `index.html`).
  - Actions: `POST /api/v1/droids/patrol`, `POST /api/v1/droids/mail-triage`, `POST /api/v1/droids/crystallize`.
- **Loopback `:18098` vs LAN `:18098`:** `omega-router` and `fleetd` probe `127.0.0.1:18098` for CPU `omega-llm-15.8m-om2.ck` (`cpu_up: 0` until a loopback CPU server binds there; `open-humanity`'s `beacon` binds `192.168.1.108:18098` only).
- **Mac `launchd`:** `~/Library/LaunchAgents/dev.aien.omega-droid-patrol.plist` -> `~/.local/bin/omega-droid-patrol`.
- **Principia Discovery Monitor Droid.** Check the [intake and release rules](../omega-principia-collider/references/discovery-board.md) before enqueueing. Supply the reviewed Evidentia OMEV02 source and root using `evp=` and `proof_root=`. Keep previews and incompatible jobs off the queue.
- **Gates:**
  - `omega-resir`: `sh verify_spark.sh` (`SPARK_RESIR_GATE PASS`), `./bin/resir_bot selftest`, `shasum -a 256 -c receipts/SHA256SUMS.txt`.
  - `omega-fleet`: `make spark-test && make bridges-test && make spark-bench && make mac-test`.

## 6. Verdant Studio & Prism Observer Interop (`afflom/verdant-studio`)
- **Upstream sync points:** Track `https://github.com/afflom/verdant-studio` (`docs/owner-decisions.md`, `model/ids.toml`, `studio/src/Studio/Engine.lex.tex`) and its hourly `track.yml` pin updates (`UOR-Foundation/lexlean`, `UOR-Foundation/prismpm`). Never open hand-edited PRs against `afflom/verdant-studio` (`uor/template-contract/2` API-only `operate` workflow).
- **Zero-copy `.sp2` routing onto Verdant Prisms:** Pass only 32-byte `OLLMSP02` W4 strand digests + routing weights `(sci_physics, sci_math, sci_verify)` across `VerdantUI` (`omega-observer/verdant-prism/omega-droids-prism.holo`) into `omega-verdant/om/codecs/verdant_codecs.om` (`VOMC OP 11..14`). Keep historical Lean kernel proofs (`OmkBaseProofs.lean`, `OmhSoundness.lean`) pinned in `omega-droids`/`omega-verdant` with `R5` refusal vectors (`STATUS 11..15`, `exit 61..64`).
