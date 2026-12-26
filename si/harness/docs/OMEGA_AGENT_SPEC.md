# Omega Sovereign Agent CLI & Harness Specification (`omega`)

SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

## What This Unlocks

`omega` replaces cloud-hosted coding assistants (`agy` / Gemini) with a 100% pure seeded-Omega (`.om`) operator cockpit backed by `Qwen4-35B-A3B` on DGX Spark GB10 (`sm_121` Pure-Omega GPU VFIO). Think of it like moving from a rented cloud copilot that forgets your compiler idioms and drops when external APIs hiccup to an owned flight deck wired directly into your compiler (`omc`), static hazard scanner (`omega-inspector`), formal prover (Lean 4), and 8-stream Blackwell Tensor Core batching (`ecServeB8`).

---

## Locked Architectural Decisions (2026-12-11)

| Branch | Locked Decision | Rationale |
|---|---|---|
| **1. Canonical CLI** | 100% Pure Seeded Omega (`om/src/` native Mach-O/ELF installed as `~/.local/bin/omega`; `q36-chat` retained as a compatibility symlink; legacy Node/React-Ink `cli/` TUI retired) | Zero `node_modules`, `< 750 KB` native ARM64 binary (`741 KB` Mach-O / `707 KB` static ELF), deterministic memory and signal control, single language across compiler, server, and harness. |
| **2. Execution Topology** | Dual-target (`os_macos.om` + `os_linux.om`): interactive `omega` runs natively on MacBook by default and compiles natively to Spark AArch64 static ELF for headless/lid-closed `/goal` runs | MacBook-resident sessions survive Spark VFIO `grub-reboot` cycles and touch local macOS files/proxy at `0 ms`; Spark-resident headless runs keep executing overnight when the MacBook lid is closed, sharing one session format. |
| **3. Router & GB10 Compute** | Non-blocking `B=8` concurrent `omega-router` (`:18090` -> `:18091` `ecServeB8` + `:18098` CPU `ollm`) + adaptive 2-gear test-time compute | Unblocks `qwen4-35b-vfio`'s existing `uNvfp4GemmB8` 8-stream hardware batching (reading 35B weights once across up to 8 concurrent streams). Fast `B=1` (`--think` ON) for routine turns; automatic compiler/verifier retry + parallel `B=4` tournament on failed checks or `/boost`, plus parallel subagents. |
| **4. Autonomy & Guardrails** | Operator Contract Autonomy by default with hard compiled-in pure-Omega safety interceptors | Zero nagging prompts on reads, workspace edits, builds, tests, and routine git. Hard-blocks `efibootmgr`, `efivars`, `flashrom`, `fwupdmgr`, `/dev/mtd*`, `/dev/spidev*`, quarantined `.ko` loads (`insmod`/`modprobe` `aien_gpu`), and `pkill -f` over SSH. Prompts only on destructive (`rm -rf` outside scratch, `git reset --hard`, disk wipes), secret, or irreversible public actions. |
| **5. Memory & Self-Improvement** | Dual-layer local learning with secret scrubbing (`.omega-harness/sessions/`, `/learn`, and RLVR trajectory capture) | Resumable `0600` `OMEGA-MEMO` local sessions (`omega -r` / `omega --resume [name]`), `/learn` persisting durable rules/skills into `omega-harness`, and secret-scrubbed `(failed_check -> verified_fix)` pairs exported for `omega-helix` specialist training. Zero external telemetry. |
| **6. External Reach** | Native pure-Omega lazy-loaded MCP client (stdio/HTTP JSON-RPC 2.0) + `omega-exit`-routed web/docs lookup | Keeps Qwen 4's active tool schema compact (`<= 12 KB`) while lazily loading Context7, Prism, Lean, DevTools, and Docs/Drive tools on demand, and routing external doc fetches privately through `127.0.0.1:1080`. |
| **7. Interface Boundary** | Terminal REPL first (`omega`) over a decoupled engine turn loop (`omega acp` JSON-RPC pipe) | Nails daily terminal ergonomics first while letting `Omega Studio`, editors, and voice clients attach to the exact same pure-Omega binary over stdio/Unix socket. |
| **8. Zero Brain-Death Failover** | Shared VFIO burst coexistence on Spark + Grace CPU fallback + `< 500 MB` on-demand `mmap` survival model on 8 GB Apple M2 MacBook | MacBook has `8 GB` unified RAM (`Apple M2`), so zero permanent RAM is wasted while Spark is online; during a 90s Spark VFIO reboot, `omega` maps a `< 500 MB` local pure-Omega checkpoint on demand and `munmap`s it as soon as Spark `:18090/health` recovers. |

---

## Hardware & Capacity Envelope

| Host | Hardware | Role & Constraints |
|---|---|---|
| **MacBook** | Apple M2, `8 GB` unified RAM, macOS ARM64 | Primary interactive `omega` REPL, local repo editing, macOS proxy (`omega-exit`), auto-healing SSH tunnel to Spark. Local failover model must stay `< 500 MB` and `munmap` immediately upon Spark recovery. |
| **DGX Spark (`spark`)** | NVIDIA GB10 (`sm_121`, 48 SMs) + 20-core Grace ARMv9, `121.7 GiB` unified LPDDR5x | Primary `Qwen4-35B-A3B` (`qwen4-35b-vfio`, `ecServeB8` NVFP4 + MTP + Live Arboris) via `omega-router` (`:18090` -> `:18091`) over `omega-vfio-compute-32g-v6` (`/tmp/omega_vfio_kern.shm`), plus CPU `ollm serve` (`:18098`) and headless overnight `omega` runs. |

---

## Staged Implementation Roadmap & Acceptance Gates

### Wave 1: Unblocked `B=8` Router + Daily-Usable Pure-Omega `omega` CLI (Immediate)
1. **Non-blocking `B=8` `omega-router` (`:18090`):**
   - Replace single-threaded blocking `rtProxyTo` with a `poll`/`waitio` event-driven multiplexer supporting `>= 16` concurrent client<->backend streams so `4..8` parallel requests reach `qwen4-35b-vfio`'s `ecServeB8` simultaneously.
   - Verify with `4` concurrent streaming/chat completions finishing in parallel without head-of-line blocking, plus `/health` remaining `< 10 ms` responsive while streams are in flight.
2. **Re-pin `om/src/` -> `~/.local/bin/omega` (with `q36-chat` compatibility symlink):**
   - Default model: `qwen4-35b-a3b-nvfp4` (aliases: `q4`, `qwen4`, `nvfp4`, `om2`, `cpu`; `--sparse-moe` quarantined due to `0/8` eval and VFIO channel wedge), default `--think` **ON**, default `TOOLS_SCOPE_CODE` (23 core coding/git/task/verify tools; `--math` / `/math on` expands to all 32 tools including Lean 4, Principia, and Collider).
   - **Operator Contract Guarded Autonomy (`APPROVE_CONTRACT` default):** Auto-approve safe reads/edits/builds/git; hard-refuse UEFI/SPI/flashrom/quarantined-`.ko`/kernel-module/remote-`pkill -f`/raw-disk-wipe commands unconditionally across `run_shell`, `verify_candidates` (`test_cmd`), and `task_input` (even under `--yolo`); prompt interactively (or refuse in non-TTY unless `--yolo`) on destructive commands (`git reset --hard`, `git push --force`/`+refspec`, `git branch -D`, `git checkout/restore .`, recursive deletes outside `/tmp` or `build/`). Explicit CLI flags (`-c`, `--prompt-mode`, `--model`, etc.) always take precedence over saved session metadata on `--resume`.
   - **Terminal UX & Resilience:** On macOS (`os_macos.om`), `SIGINT` (`Ctrl+C`) cancels only the in-flight HTTP/tool turn without exiting the REPL or killing the `setpgid`-isolated Spark SSH tunnel (on Linux static ELF, `setpgid` tunnel isolation is live and turn-only `SIGINT` catch is tracked pending an `rt_sigaction`/`signalfd` host word in `omega-mv`); ANSI bracketed paste (`\x1b[200~` .. `\x1b[201~`) + `\` continuation coalesces multi-line pastes into one prompt (draining and rejecting `> 64 KiB` pastes cleanly); `128`-message history + `128`-slot (`128 KiB`/call) tool arenas with atomic `0600` UTF-8-safe tool-output spill-to-disk and two-stage rolling compaction lift the old `16`-turn ceiling without `malloc`; auto-healing Spark SSH tunnel reaps dead children and reconnects transparently if `:18090` drops mid-session.
   - **Session Persistence:** Save resumable `0600` transcripts (created directly `0600` via `fchmod` before write, zero `0644` window) under `.omega-harness/sessions/` (`omega -r` / `omega --resume [name]`, auto-saving to `last` by default unless `--no-session`, `--subagent`, or `--read-only`).

### Wave 2: Prefix State Reuse, Grammar-Masked Tool Calls & `B=4` Verifier Tournament
1. **Session Prefix KV + GDN Recurrent State Cache in `qwen4-35b-vfio`:**
   - Snapshot `(token_prefix_hash, pos, GDN_30L_state, QSA_10L_KV)` across back-to-back agent tool turns so turn `N+1` prefills only newly appended tool-result tokens (`< 30 ms` turn-to-turn prefill).
2. **Token-Level Grammar-Constrained Tool JSON:**
   - Mask invalid JSON structural tokens during tool-call emission so malformed tool JSON rate is `0%`.
3. **Automatic Compiler/Test Verifier Gate + `B=4` Tournament (`/boost` & failure escalation):**
   - Edits to `.om`, `.sh`, and `.ts` run narrow syntax/compile checks (`omc`, `bash -n`, `omega-inspector scan --strict`) automatically; on check failure or `/boost`, fan out `4` parallel rollouts simultaneously through `omega-router` -> `ecServeB8` and keep the highest-scoring verified candidate.

### Wave 3: Lazy MCP & `omega-exit` Docs Fetch (Async Jobs, Subagents & `os_linux.om` Shipped in Wave 1)
1. **Shipped in Wave 1:** Non-blocking background shell jobs (`task_list`/`task_status`/`task_input`/`task_kill`), parallel worktree-isolated subagents (`spawn_subagent`/`spawn_parallel_subagents`), and native Linux AArch64 + x86_64 static ELF builds (`os_linux.om`).
2. **Remaining Wave 3 — Native Pure-Omega Lazy MCP + `omega-exit` Docs Fetch:** On-demand stdio/HTTP JSON-RPC 2.0 tool discovery/invocation + private SOCKS5 (`127.0.0.1:1080`) doc retrieval.

### Wave 4: `omega acp` Protocol, `< 500 MB` M2 Survival Failover & `omega-helix` RLVR Loop
1. **`omega acp` JSON-RPC Mode:** Attach `Omega Studio`, editors, and voice frontends to the `omega` binary.
2. **On-Demand `< 500 MB` MacBook Survival Failover:** `mmap` local pure-Omega checkpoint only while Spark `:18090` is unreachable during reboots; `munmap` on recovery.
3. **Secret-Scrubbed RLVR Export + `/learn`:** Redact secrets/keys/private paths and feed `(failed_check -> verified_fix)` traces directly into `omega-helix`.

---

## Mandatory Verification & Negative Controls (Every Wave)

- **Pure-Omega Compilation:** Pure-Omega standalone runtime; builds cleanly via `@ng a64 macho` (macOS) and `seed/out/omc` (Spark AArch64) and passes `omega-inspector scan --strict`.
- **Positive Live Proof:** Multi-turn tool-using coding session against live Spark `qwen4-35b-a3b-nvfp4` + concurrent `B=4` router stress test with `/health` latency check + `NVIDIA_MODS=0` and `XID_DELTA=0`.
- **Negative Controls:**
  1. Hard-blocked commands (`efibootmgr`, `flashrom`, `insmod aien_gpu.ko`, `ssh spark pkill -f foo`) MUST be rejected pre-exec with exit status intact and zero side effects.
  2. Simulated SSH tunnel kill mid-session MUST auto-respawn tunnel and complete the next turn without losing conversation history.
  3. `SIGINT` during streaming on macOS MUST abort the active stream and return cleanly to the `[<model>] you>` prompt with history preserved and the `setpgid`-isolated SSH tunnel alive.
  4. Multi-line bracketed paste containing embedded newlines MUST submit as a single user message rather than firing N separate turns.

---

## Wave 1 Live Verification Receipt (2026-12-11)

### Pure-Omega Static & Deterministic Suite (MacBook Apple M2)
- **Strict Inspector Gate:** `OMEGA_INSPECTOR_STRICT=1 sh scripts/check-omega-inspector.sh om/src/*.om om/router/*.om om/tests/*.om` -> `scanned=17 clean=17 advisory=0 blocked=0`.
- **Binary Purity:** `om/bin/omega` (`740,640 bytes`, `@ng a64 macho`, `otool -L` links strictly `/usr/lib/libSystem.B.dylib`; `706,868 bytes` static AArch64 Linux ELF; `om/bin/omega-router` `62,540 bytes` static AArch64 Linux ELF; zero `.py/.js/.ts/.c/.h` in `om/`).
- **Deterministic Test Runner:** `sh om/tests/run.sh` -> `UNIT_TESTS_PASS (21/21)` and `ALL_TESTS_PASS (62 checks)`.
- **Lean 4 Verifier Gate (`lean_verify` in `om/tests/run.sh`):**
  - sorry_count: 0
  - native_decide_count: 0
  - axioms: []
  - broken_model_controls: PASS (5 broken-model negative controls refuted: bad_sorry.lean, bad_native.lean, bad_axiom.lean, bad_impl.lean implemented-by escape, bad_unsafe.lean).

### Live DGX Spark GB10 Hardware & End-to-End Verification (`spark`, `sm_121` Pure-Omega GPU VFIO)
- verdict: PASS
- scope: FULL_WORKLOAD_GPU_PASS
- workload_kind: transformer prefill and decode
- model: qwen4-35b-a3b-nvfp4
- layers: 40
- tokens: 472
- payload_bytes: 22032572928
- NVIDIA_MODS=0
- XID_DELTA=0 (XID_COUNT=0 across dmesg)
- `VFIO_HOLDER`: `omega-vfio-compute-32g-v6 36 --reflex` (`PID 77456`, `/dev/vfio/20`, exclusive `/tmp/omega_vfio_vram.lock`)
- **Router Concurrency & Guardrails (`om/router/omega_router.om` on `:18090` -> `:18091`):**
  - Active `BOARD.md` `CLAIM` negative control: `POST /v1/chat/completions` returned `HTTP 503` without spawning `:18091`.
  - Cold-boot `SL_WAIT_GPU` `GET /health` latency with `B=4` queued streams: `0.224 ms` (`gpu_phase: "starting"`, `active_gpu_streams: 4`).
  - Active `B=4` decode `GET /health` latency: `0.170 ms` (`gpu_phase: "ready"`, `active_gpu_model: "qwen4-35b-a3b-nvfp4"`, `active_gpu_streams: 4`).
  - Active-stream `POST /v1/gpu/yield` negative control: `HTTP 409 Conflict` (`{"yielded":false,"error":"active_gpu_streams"}`); idle `POST /v1/gpu/yield`: `HTTP 200 OK` (`{"yielded":true}`).
  - Mid-stream client disconnect negative control: zero `SIGPIPE`, router PID unchanged, `active_gpu_streams` returned immediately to `0`.
- **Live MacBook -> Spark `omega` E2E Thinking + Tool-Call Round-Trip:**
  - Command: `~/.local/bin/omega --no-session -c -p "Use list_dir on docs and reply with OMEGA_CLI_QWEN4_LIVE_E2E_OK followed by the spec file name."`
  - Result: `Qwen4-35B-A3B` streamed `<think>` reasoning, emitted native `<tool_call>` `list_dir` on `docs`, received local directory entries, reasoned over the tool result, and answered `OMEGA_CLI_QWEN4_LIVE_E2E_OK OMEGA_AGENT_SPEC.md` at `37.43 tok/s` (`NVIDIA_MODS=0`, `XID_DELTA=0`).
