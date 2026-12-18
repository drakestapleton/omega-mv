# Milestone 4 Receipt: Minimal Failing Counterexamples and `tokens_to_green` Telemetry in `apps/om-agent-check/`

## Scope and Verdicts

- **Date**: 2026-12-18 UTC
- **Repository**: `omega-mv` (`apps/om-agent-check/lib_diag.om`, `apps/om-agent-check/host.om`, `apps/om-agent-check/repair.om`, `apps/om-agent-check/gate.om`, `apps/om-agent-check/README.md`)
- **Language**: 100% Pure Seeded OM-2 (zero C, zero Python, zero shell scaffolding)
- **Hardware Scope**:
  - `host_cpu_macos_a64`: `HOST_VERIFIED` (`OM-AGENT-CHECK SELF_TEST PASS tests=8`)
  - `host_cpu_spark_a64`: `HOST_VERIFIED` (`OM-AGENT-CHECK SELF_TEST PASS tests=8`, `OM-AGENT-TOOLS GATE PASS checks=31`)
  - `qemu_x86_64`: `EXERCISED_EMULATED` (`OM-AGENT-CHECK SELF_TEST PASS tests=8`, `OM-AGENT-TOOLS GATE PASS checks=31`)
  - `physical_gb10_gpu`: `NOT_RUN` (CPU agent-loop diagnostics and telemetry harness)

## What Was Built

1. **Deterministic Minimal Failing Counterexample Shrinker (`lib_diag.om`, `host.om`)**:
   - Added OM-2 contract trap decoding for `109` (`req_failed`) and `110` (`ens_failed`) alongside `101..107`.
   - Added `ac_ce_find_trap_ex`, `ac_ce_load_ex`, and `ac_build_probe_wrap` in `lib_diag.om`, plus deterministic bounded binary-search shrinking (`ah_probe_trap`, `ah_shrink_trap`, `ah_append_ce`) in `host.om`.
   - When a compiled candidate triggers a runtime trap (`101..114`) on scalar integer inputs, `om-agent-tool` shrinks each parameter toward `0` until it isolates the exact minimal boundary input reproducing the trap, emitting `"counterexample":{"kind":"runtime_trap","trap_code":...,"original_input":[...],"minimal_input":[...],"input_map":{...},"shrink_steps":...,"minimal":true|false}` in `om2.agent.check.v1` JSON.
   - Passing runs emit no `"counterexample"` key, preserving 100% backward compatibility across all 28 pre-existing checks.

2. **Agent-Loop `tokens_to_green` and `attempts_to_green` Telemetry (`repair.om`)**:
   - `rp_llm` parses OpenAI-compatible `"usage":{"prompt_tokens":...,"completion_tokens":...,"total_tokens":...}` (`"usage_source":"server"`) with a deterministic `ceil(bytes/4)` fallback (`"usage_source":"estimated"`) when omitted.
   - Each per-task arm object emits `"telemetry":{"verified_green":...,"attempts_to_green":...,"tokens_to_green":...,"prompt_tokens":...,"completion_tokens":...,"total_tokens":...,"usage_source":...}`.
   - Each arm summary emits `"total_tokens"`, `"tokens_to_green_total"`, `"avg_tokens_to_green"`, and `"avg_attempts_to_green"`. Non-green arms always report `verified_green=false`, `attempts_to_green=0`, and `tokens_to_green=0` while still accounting for tokens spent in `total_tokens`.

## Verification Receipts

| Platform | Scope | Self-Test (`test.om`) | End-to-End Tools Gate (`gate.om`) |
| :--- | :--- | :--- | :--- |
| Apple Silicon `a64macos` | `HOST_VERIFIED` | `OM-AGENT-CHECK SELF_TEST PASS tests=8` | `NOT_RUN` (`fork`/`exec` Linux-only per README) |
| DGX Spark `a64linux` | `HOST_VERIFIED` | `OM-AGENT-CHECK SELF_TEST PASS tests=8` | `OM-AGENT-TOOLS GATE PASS checks=31` |
| Linux `x86linux` (`qemu-x86_64`) | `EXERCISED_EMULATED` | `OM-AGENT-CHECK SELF_TEST PASS tests=8` | `OM-AGENT-TOOLS GATE PASS checks=31` |

### Positive and Negative Controls Verified in `gate.om` (`checks=31`)

1. **Counterexample Positive Control (`oob_shrink`)**: OOB array access on length-8 array with failing public input `x=1000` shrunk deterministically in `11` steps to `minimal_input=[8]`, `input_map={"x":8}`, `trap_code=3`, `minimal=true`.
2. **Counterexample Negative Control**: guarded bounds-checked `oob_shrink` returned `status="pass"` with `"counterexample"` absent.
3. **Telemetry Positive Control (`structured` arm)**: `add2` (`100+20=120` tokens, 2 tool calls -> green) and `max2` (`120+30 + 180+40 = 370` tokens, 3 tool calls -> green) yielded `total_tokens=490`, `tokens_to_green_total=490`, `avg_tokens_to_green=245.0`, `avg_attempts_to_green=2.5`, `usage_source="server"`.
4. **Telemetry Negative Control (`raw` arm, `hidden_pass=0`)**: `add2` (`0` LLM calls -> `usage_source="none"`, `total_tokens=0`) and `max2` (`1` LLM call -> `total_tokens=150`, `verified_green=false`, `tokens_to_green=0`, `attempts_to_green=0`) yielded `total_tokens=150`, `tokens_to_green_total=0`, `avg_tokens_to_green=0.0`, `avg_attempts_to_green=0.0`.
