<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# `apps/om-agent-check/`: Agent-First Pure Seeded OM-2 Compiler Diagnostics & Check Interface

Pure seeded OM-2 diagnostic engine, wrapper generator, byte-span mapper, runtime trap decoder, public-example verifier, and deterministic patcher designed with **coding agents as the primary users of the compiler and runtime**.

## Architecture

1. **Pure Seeded OM-2 Core (`lib_diag.om`, `main.om`, `test.om`)** — zero external dependencies, portable across both `a64linux` (`seed/out/omc`, registered in `apps/units.tsv`) and `a64macos` (`~/.local/bin/omc`):
   - `wrap <spec> <submitted.om> <out_wrapped.om> <out_map.txt>`: wraps a submitted OM-2 function with a runnable `main` harness for public examples while recording exact byte/line offsets.
   - `diagnose <spec> <submitted.om> <map.txt> <omc_rc> <omc_stderr> <run_rc> <run_stdout> <run_stderr>`:
     - Maps `OMC_DIAGNOSTICS=2` byte spans back to the **submitted** source (fixing `omc`'s EOL off-by-one line number bug on `\n`-anchored errors and distinguishing `signature_mismatch` errors inside the wrapper).
     - Emits structured `om2.agent.check.v1` JSON with exact line/col/span, source line, caret underline, offending token, `got_type`/`want_type`, and actionable OM-2 hints (covering infix operators, C-style parens, `return` vs `ret`, bare literals, type casts, reserved words, and all 14 runtime traps `101..114`).
     - When compilation succeeds, checks public examples and returns structured mismatch evidence (e.g. `{"input":[2,3],"expected":5,"actual":33}`, summary `"For x=2, y=3, expected 5, got 33."`), keeping sealed grading tests strictly separate.
   - `patch <submitted.om> <patch.txt> <out.om>`: deterministic `REPLACE_LINES` / `REPLACE_ALL` patcher.
   - `self-test`: built-in 8-case pure-OM-2 unit & negative-control test suite (including contract trap `109`/`req_failed` and counterexample probe wrapper).
   - **Minimal Failing Counterexample Shrinker (Milestone 4)**: when a compiled candidate triggers a runtime trap (`101..114`, including `103` bounds and `109`/`110` `req`/`ens` contracts) on scalar integer inputs, `host.om` deterministically binary-searches each parameter toward `0` to isolate the minimal boundary input that reproduces the exact trap and emits `"counterexample":{"kind":"runtime_trap","trap_code":...,"original_input":[...],"minimal_input":[...],"input_map":{...},"shrink_steps":...,"minimal":true|false}` in `om2.agent.check.v1` JSON (omitted on passing runs).

2. **Agent-Callable Interface (`agent_tool.om`, unit `om_agent_check_tool`, binary `om-agent-tool`)**: the same commands, JSON and JSON-RPC/HTTP protocol as the Python `om_agent_tool.py` it replaces. Shared host code (run `omc` and the candidate with a timeout, re-render JSON, sealed grading) is in `host.om`; `host-a64linux.om` or `host-x86linux.om` goes before it and names the target that specs are rewritten to.
   - **Build** (the parts of `om_agent_check_tool` in `apps/units.tsv`, concatenated in order; for an x86-64 Linux build put `si/directives/target-x86linux.om` first and use `host-x86linux.om`):
     ```bash
     cat si/directives/om2.om seed/json/json.om seed/net/http.om seed/net/notls.om \
         apps/om-agent-check/lib_diag.om apps/om-agent-check/host-a64linux.om \
         apps/om-agent-check/host.om apps/om-agent-check/agent_tool.om \
       | seed/out/omc > om-agent-tool && chmod +x om-agent-tool
     ```
   - **CLI:**
     ```bash
     ./om-agent-tool check \
       --spec tools/om-agent-check/tasks/public/add2.spec \
       --source tools/om-agent-check/tasks/attempts/add2.om
     ```
   - **Stdio JSON-RPC 2.0 / MCP-compatible:** `./om-agent-tool --stdio`
   - **Loopback HTTP (`127.0.0.1` or `localhost` only):** `./om-agent-tool --serve 127.0.0.1:18120`
   - **Sealed Grader (never exposed on RPC/HTTP):**
     ```bash
     ./om-agent-tool grade-sealed \
       --sealed-spec tools/om-agent-check/tasks/sealed/add2.spec \
       --source candidate.om
     ```
   - `omc` is `--omc`, else `$OMC`, else `seed/out/omc` under the current directory, else `omc` on `PATH`.

3. **Frozen-Model Repair Experiment (`repair.om`, unit `om_agent_check_repair`, binary `om-repair`)**: the same prompts, turns, arms and `om2.repair.experiment.v1` report as the Python `run_repair.py` it replaces. The Python runner loaded the MLX model in its own process; `om-repair` asks an OpenAI-compatible model server instead (`POST /v1/chat/completions`, `temperature` 0.0, no streaming), so start one first:
   ```bash
   mlx_lm.server --model <MLX model path> --port 8080
   ```
   Build it like `om-agent-tool`, with `apps/om-agent-check/repair.om` as the last part.
   - **Milestone 1 (built-in 8-task suite anchored on `add2`):**
     ```bash
     ./om-repair --milestone1 --endpoint 127.0.0.1:8080 --model <MLX model path> \
       --max-turns 3 --out /tmp/om_agent_m1_report.json
     ```
   - **Replay archived first attempts:**
     ```bash
     ./om-repair --archive /path/to/archived_16_manifest.json --max-turns 1 \
       --out /tmp/om_agent_16_report.json
     ```
     Each item in the archive JSON is:
     `{"task": "...", "description": "...", "public_spec": "...", "sealed_spec": "...", "first_attempt": "..."}` (or `"first_attempt_source": "..."`).
   - `--endpoint` is `HOST:PORT` with a dotted IPv4 host or `localhost` (default `127.0.0.1:8080`); `--model` is sent as the request's `model` (default: the Python runner's MLX snapshot path).

4. **Tools gate (`gate.om`, unit `om_agent_check_gate`)**: runs the built `om-agent-tool` and `om-repair` as child processes and checks the 8 archived tasks (structured, raw and sealed grade) against results pinned from the Python tool, a `REPLACE_LINES` patch, a stdio JSON-RPC session, the HTTP server, a full `om-repair` run against a canned model server with `tokens_to_green` / `attempts_to_green` telemetry assertions (positive structured arm + negative raw arm), and positive/negative controls for the deterministic runtime-trap counterexample shrinker (`1000 -> 8` on OOB trap vs absent on pass). From the repository root, with a scratch directory that does not exist yet:
   ```bash
   ./om-agent-tools-gate ./om-agent-tool ./om-repair /tmp/om-agent-tools-scratch
   # OM-AGENT-TOOLS GATE PASS checks=31
   ```

`om-agent-tool`, `om-repair` and the gate start child processes, which the `a64macos` target refuses (`omc` error 25), so they are Linux-only (`a64linux`, `x86linux`). On a Mac, run them on a Linux host; the model server can be on any host that `--endpoint` reaches.
