# Omega Fleet

Sovereign local-first droid-army command center with a **pure seeded Omega (`.om`)** Spark control plane, a **pure Omega Mach-O** MacBook worker + native AppKit HUD, and a **zero-framework Starfleet Tactical Universe** web UI.

## Architecture

- **Spark Control Plane & Sovereign Droid Mesh v2 (`backend/fleetd`)**: Pure seeded OM-2 compiled by `omega-mv/seed/out/omc` (static AArch64 Linux ELF, **114 KB**, zero C, zero Python, zero Docker). Serves the Starfleet Universe UI, REST API (`/api/v1/*`), forked nonblocking SSE stream (`/api/v1/events`), deterministic orbital layout (`layout.om`), local `q36-35b` TCP client (`llm_client.om`), isolated worktree + guarded `execenv` runner (`exec.om`, `worktree.om`, `guardrails.om`), cron patrol engine (`cron.om`), bounded disk-capped store with FIPS 180-4 SHA-256 receipts (`store.om`), closed-loop Helix RLVR drain-and-train controller (`rsi_cycle.om`), **plus five Fleet v2 Sovereign Droid Mesh superpowers (`mesh_state.om`, `mesh_crypto.om`, `mesh_core.om`, `mesh_http.om`)**:
  1. **Sub-ms Kernel-Sandboxed Mobile Code (`POST /api/v1/mesh/exec-om`):** Compiles incoming `.om` droids to ~360–424 B static ELFs and executes them inside Omega's built-in `execpure` sandbox (**Landlock ABI-3 + seccomp-BPF stdio-only + 7 `prlimit64` ceilings**) in **`938 us` (`0.938 ms`)** end-to-end on DGX Spark Grace X925 — proven to refuse `/etc/passwd` reads with zero Docker overhead.
  2. **Universal Content-Addressed Droid Memoization (`OMEGA-MEMO`):** Keys pure droid executions by FIPS 180-4 SHA-256; verified cache hits return in **`3.65 us` (`3,650 ns`, `257×` faster than cold `execpure`)** with zero recompile and zero `fork`.
  3. **Byzantine 3-of-4 BFT Droid Quorum (`POST /api/v1/mesh/bft-run`):** Executes 4 independent sandboxed `execpure` strands in **`3.11 ms`**, enforces `N = 3f + 1` SHA-256 consensus, automatically quarantines any single diverging strand (`f = 1`), and halts **fail-closed (`HTTP 409 Conflict`)** when `f >= 2` strands disagree.
  4. **Physical Big.LITTLE Silicon Pinning (`cpuset`):** Pins coder/builder/BFT droids directly to DGX Spark Grace **Cortex-X925 (`0xf83e0`, CPUs `5-9,15-19`)** and background scouts/watchdogs to **Cortex-A725 (`0x07c1f`, CPUs `0-4,10-14`)**.
  5. **Tamper-Evident SHA-256 Hash-Chained Ledger & In-Process HMAC-SHA256 T-002 Trinary Wake (`GET /api/v1/mesh/ledger`, `POST /api/v1/mesh/trit`):** Chains every mesh event (`154 us` full 64-entry chain verification; catches single-bit tampering) and verifies RFC 2104 HMAC-SHA256 signed `ocb2:` wake frames at **`192,566 frames/sec` (`5.19 us/frame`)** with monotonic replay counters and mandatory unverified-`STOP` demotion to trit `1`.
  - Hardware receipt: [`docs/evidence/FLEET-V2-MESH-RECEIPT.md`](docs/evidence/FLEET-V2-MESH-RECEIPT.md).
- **MacBook Worker + Native AppKit HUD (`worker-mac/fleet-mac`)**: Pure `.om` compiled by Omega NG `@ng a64 macho` (`target macos` + `AppKit`/`Foundation`, 50 KB arm64 Mach-O). Registers `PULSAR-MAC` on `:18500`, enforces matching guardrails, and launches the native macOS HUD.
- **Starfleet Universe UI (`ui/`)**: Zero-framework TypeScript Canvas + DOM HUD (`node ui/build-ui.mjs` → `30 KB` `ui/dist/app.js`, zero `node_modules`). Deep-space starry night universe with `VANGUARD-0` Dreadnought, orbiting squadrons, sector radar minimap, live bridge comms ticker, `⌘K` quick jump, `+ Launch Ship` shipyard modal, red-alert guardrail shield sweep, syntax-colored trace/diff inspector, SHA-256 RLVR harvesting, and optional WebAudio bridge chimes.
- **Pure-`.om` Bridges (`bridges/`)**: `omegese_wire.om` (T-002 Trinary wake & `ocb2:` safety demotion), `signal_bridge.om` (`signal-cli` JSON-RPC), and `telegram_bridge.om` (command routing & inline keyboards).
- **Verification (`tests/fleet-gate.om`, `tests/mock_llm.om`)**: Pure seeded OM-2 gate proving guardrails, FIPS SHA-256 digests, disk-cap GC, layout/spawn, guarded `execenv`, mock-LLM E2E, and RSI drain-and-train state transitions.

## Commands

```sh
# 1. Build the zero-framework Starfleet Universe UI
make ui

# 2. Run the pure-Omega Spark verification suite (mock-llm + fleet-gate)
make spark-test

# 3. Run the Wave 5 pure-Omega bridge self-tests
make bridges-test

# 4. Cross-compile @ng a64 macho MacBook worker/HUD, codesign, and verify
make mac-test

# 5. Restart live fleetd on Spark (:18500)
make spark-restart

# 6. Tunnel Spark :18500 to MacBook and open Starfleet Command
ssh -fNL 18500:127.0.0.1:18500 spark && open http://127.0.0.1:18500

# 7. Launch native pure-.om macOS HUD (with tunnel active)
./bin/fleet-mac
```
