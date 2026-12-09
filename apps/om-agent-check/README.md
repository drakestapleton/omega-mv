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
   - `self-test`: built-in 7-case pure-OM-2 unit & negative-control test suite.

2. **Agent-Callable Interface (`tools/om-agent-check/om_agent_tool.py`)**:
   - **CLI:**
     ```bash
     python3 tools/om-agent-check/om_agent_tool.py check \
       --spec tools/om-agent-check/tasks/public/add2.spec \
       --source tools/om-agent-check/tasks/attempts/add2.om
     ```
   - **Stdio JSON-RPC 2.0 / MCP-compatible:**
     ```bash
     python3 tools/om-agent-check/om_agent_tool.py --stdio
     ```
   - **Loopback HTTP (`127.0.0.1` only):**
     ```bash
     python3 tools/om-agent-check/om_agent_tool.py --serve 127.0.0.1:18120
     ```
   - **Sealed Grader (never exposed on RPC/HTTP):**
     ```bash
     python3 tools/om-agent-check/om_agent_tool.py grade-sealed \
       --sealed-spec tools/om-agent-check/tasks/sealed/add2.spec \
       --source candidate.om
     ```

3. **Frozen-Model Repair Experiment (`tools/om-agent-check/run_repair.py`)**:
   - **Milestone 1 (built-in 8-task suite anchored on `add2`):**
     ```bash
     ~/.venvs/omega-riemann-mlx/bin/python tools/om-agent-check/run_repair.py \
       --milestone1 --max-turns 3 --out /tmp/om_agent_m1_report.json
     ```
   - **Replay 16 archived first attempts:**
     ```bash
     ~/.venvs/omega-riemann-mlx/bin/python tools/om-agent-check/run_repair.py \
       --archive /path/to/archived_16_manifest.json --max-turns 1 --out /tmp/om_agent_16_report.json
     ```
     Each item in the archive JSON is:
     `{"task": "...", "description": "...", "public_spec": "...", "sealed_spec": "...", "first_attempt": "..."}` (or `"first_attempt_source": "..."`).
