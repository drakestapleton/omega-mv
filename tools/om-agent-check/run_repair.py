#!/usr/bin/env python3
"""
SPDX-License-Identifier: Apache-2.0
apps/om-agent-check/run_repair.py

Frozen-model autonomous OM-2 repair experiment runner:
  - Runs local MLX Qwen2.5-3B-Instruct-4bit (greedy temp=0.0, fixed max_tokens, fixed budget)
  - Compares Arm A (raw omc stderr / compile-only flag) vs Arm B (structured om2.agent.check.v1
    line-mapped diagnostics + public example feedback)
  - Scores both arms against sealed hidden tests via om_agent_tool.grade_sealed
  - Reports compiled count, hidden-test pass count, and tool calls separately
  - Supports --milestone1 (built-in 8-task suite anchored on add2) and --archive <path.json>
    for replaying Drake's 16 archived first attempts.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import time
from pathlib import Path
from typing import Any, Dict, List, Optional

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import om_agent_tool  # noqa: E402

DEFAULT_MLX_SNAPSHOT = (
    "/Users/drakestapleton/.cache/huggingface/hub/"
    "models--mlx-community--Qwen2.5-3B-Instruct-4bit/snapshots/"
    "4f83f8f146fdf28b512a06562b671d7af4fab457"
)

SYSTEM_PROMPT = """You are an autonomous coding agent repairing a single OM-2 function.
OM-2 syntax rules (STRICTLY one statement per line; NEVER put multiple statements on one line):
- Function header has NO parentheses, NO commas, NO braces:
  fn example_fn a long b long to long
  k = long 1
  if gt a b
  ret add a k
  else
  ret sub b a
  end
  end
- Prefix operators ONLY (no infix + - * /): add a b, sub a b, mul a b, div a b, rem a b, eq a b, ne a b, lt a b, le a b, gt a b, ge a b
- Return with 'ret <expr>' (NEVER 'return')
- Bind bare numeric literals with explicit type: k = long 1 (NEVER 'let'/'var')
- Explicit type casts (no implicit conversions): ulong x, long x

Output ONLY the complete multi-line repaired OM-2 function inside a single ```om code block. Every statement MUST be on its own line. No explanation."""


def extract_om_code(text: str) -> str:
    m = re.search(r"```(?:om|om2|omega)?\s*\n(.*?)```", text, flags=re.DOTALL | re.IGNORECASE)
    cand = m.group(1) if m else text
    lines = [ln.rstrip() for ln in cand.splitlines()]
    # Keep from first `fn ` line through its matching `end`
    start = None
    for i, ln in enumerate(lines):
        if ln.strip().startswith("fn "):
            start = i
            break
    if start is not None:
        lines = lines[start:]
    # Trim trailing prose after final `end`
    last_end = None
    for i, ln in enumerate(lines):
        if ln.strip() == "end":
            last_end = i
    if last_end is not None:
        lines = lines[: last_end + 1]
    return "\n".join(lines).strip() + "\n"


def load_mlx_model(model_path: str):
    from mlx_lm import generate, load
    from mlx_lm.sample_utils import make_sampler

    model, tokenizer = load(model_path)
    sampler = make_sampler(temp=0.0)
    return model, tokenizer, generate, sampler


def run_llm_repair_turn(
    model: Any,
    tokenizer: Any,
    generate_fn: Any,
    sampler: Any,
    messages: List[Dict[str, str]],
    max_tokens: int,
) -> tuple[str, str]:
    prompt = tokenizer.apply_chat_template(messages, tokenize=False, add_generation_prompt=True)
    raw_out = generate_fn(model, tokenizer, prompt=prompt, max_tokens=max_tokens, sampler=sampler, verbose=False)
    repaired = extract_om_code(raw_out)
    return repaired, raw_out


def resolve_task_path(base_dir: Path, p: str) -> Path:
    path = Path(p)
    if path.is_absolute():
        return path
    return (base_dir / path).resolve()


def run_arm_on_task(
    task_entry: Dict[str, Any],
    base_dir: Path,
    arm: str,
    max_turns: int,
    max_tokens: int,
    model_bundle: Any,
    omc_path: Optional[str],
) -> Dict[str, Any]:
    model, tokenizer, generate_fn, sampler = model_bundle
    pub_spec = resolve_task_path(base_dir, task_entry["public_spec"])
    sealed_spec = resolve_task_path(base_dir, task_entry["sealed_spec"])
    if "first_attempt_source" in task_entry:
        cur_src = task_entry["first_attempt_source"]
    else:
        cur_src = resolve_task_path(base_dir, task_entry["first_attempt"]).read_text(encoding="utf-8")

    task_name = task_entry["task"]
    task_desc = task_entry.get("description", f"Implement OM-2 function for task {task_name}.")

    t0 = time.monotonic()
    tool_calls = 0
    trace: List[Dict[str, Any]] = []

    # Turn 0: initial check on the archived first attempt
    fb = om_agent_tool.check_candidate(pub_spec, cur_src, mode=arm, omc_path=omc_path)
    tool_calls += 1
    trace.append({"turn": 0, "source": cur_src, "feedback": fb})

    messages: List[Dict[str, str]] = [
        {"role": "system", "content": SYSTEM_PROMPT},
        {
            "role": "user",
            "content": (
                f"Task: {task_desc}\n\n"
                f"Current OM-2 source:\n```om\n{cur_src.rstrip()}\n```\n\n"
                f"Compiler/checker tool result (JSON):\n```json\n{json.dumps(fb, indent=2)}\n```\n\n"
                "Fix the bug and output the repaired multi-line OM-2 function."
            ),
        },
    ]

    # In raw arm, if compiled==True the agent has no failure signal so it stops;
    # in structured arm, if status=="pass" all public examples already pass so it stops.
    for turn in range(1, max_turns + 1):
        if arm == "raw" and fb.get("compiled") is True:
            break
        if arm == "structured" and fb.get("status") == "pass":
            break
        repaired, raw_gen = run_llm_repair_turn(
            model, tokenizer, generate_fn, sampler, messages, max_tokens=max_tokens
        )
        cur_src = repaired
        fb = om_agent_tool.check_candidate(pub_spec, cur_src, mode=arm, omc_path=omc_path)
        tool_calls += 1
        trace.append({"turn": turn, "source": cur_src, "feedback": fb, "raw_generation": raw_gen})
        messages.append({"role": "assistant", "content": f"```om\n{cur_src.rstrip()}\n```"})
        messages.append(
            {
                "role": "user",
                "content": (
                    f"Tool result for your revision (JSON):\n```json\n{json.dumps(fb, indent=2)}\n```\n\n"
                    "Try again and output the repaired multi-line OM-2 function."
                ),
            }
        )

    sealed_grade = om_agent_tool.grade_sealed(sealed_spec, cur_src, omc_path=omc_path)
    dt_s = round(time.monotonic() - t0, 3)

    return {
        "task": task_name,
        "arm": arm,
        "compiled": bool(sealed_grade["compiled"]),
        "all_hidden_pass": bool(sealed_grade["all_hidden_pass"]),
        "hidden_passed": int(sealed_grade["hidden_passed"]),
        "hidden_total": int(sealed_grade["hidden_total"]),
        "tool_calls": tool_calls,
        "elapsed_s": dt_s,
        "final_source": cur_src,
        "sealed_grade": sealed_grade,
        "trace": trace,
    }


def load_tasks_from_arg(archive_path: Optional[str], only_tasks: Optional[List[str]]) -> tuple[Path, List[Dict[str, Any]]]:
    if archive_path:
        ap = Path(archive_path).resolve()
        data = json.loads(ap.read_text(encoding="utf-8"))
        tasks = data["tasks"] if isinstance(data, dict) and "tasks" in data else data
        base_dir = ap.parent
    else:
        mp = HERE / "tasks" / "manifest.json"
        tasks = json.loads(mp.read_text(encoding="utf-8"))
        base_dir = HERE
    if only_tasks:
        want = set(only_tasks)
        tasks = [t for t in tasks if t["task"] in want]
    return base_dir, tasks


def summarize_arm(results: List[Dict[str, Any]]) -> Dict[str, Any]:
    n = len(results)
    compiled = sum(1 for r in results if r["compiled"])
    passed = sum(1 for r in results if r["all_hidden_pass"])
    calls = sum(r["tool_calls"] for r in results)
    return {
        "tasks": n,
        "compiled": compiled,
        "hidden_pass": passed,
        "total_tool_calls": calls,
        "avg_tool_calls": round(calls / n, 2) if n else 0.0,
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Frozen-model OM-2 autonomous repair experiment runner")
    ap.add_argument("--milestone1", action="store_true", help="Run built-in Milestone 1 suite (anchored on add2)")
    ap.add_argument("--archive", default=None, help="Path to archived first-attempts manifest JSON (e.g. 16 tasks)")
    ap.add_argument("--tasks", default=None, help="Comma-separated subset of task names to run")
    ap.add_argument("--model", default=DEFAULT_MLX_SNAPSHOT, help="Local MLX model path")
    ap.add_argument("--max-turns", type=int, default=3, help="Max repair retries per task")
    ap.add_argument("--max-tokens", type=int, default=256, help="Max generated tokens per repair turn")
    ap.add_argument("--omc", default=None, help="Explicit omc path")
    ap.add_argument("--out", default=None, help="Write full JSON report to this path")
    args = ap.parse_args()

    if not args.milestone1 and not args.archive:
        args.milestone1 = True

    only = [x.strip() for x in args.tasks.split(",") if x.strip()] if args.tasks else None
    base_dir, tasks = load_tasks_from_arg(args.archive, only)
    if not tasks:
        print("No tasks selected.", file=sys.stderr)
        return 2

    # Ensure native checker builds before loading model
    checker = om_agent_tool.ensure_native_checker(args.omc)
    print(f"Native checker: {checker}", file=sys.stderr)
    print(f"Loading frozen MLX model: {args.model}", file=sys.stderr)
    model_bundle = load_mlx_model(args.model)

    raw_results = []
    struct_results = []
    for t in tasks:
        r_raw = run_arm_on_task(t, base_dir, "raw", args.max_turns, args.max_tokens, model_bundle, args.omc)
        r_str = run_arm_on_task(t, base_dir, "structured", args.max_turns, args.max_tokens, model_bundle, args.omc)
        raw_results.append(r_raw)
        struct_results.append(r_str)
        print(
            f"TASK {t['task']:16s} | RAW: comp={int(r_raw['compiled'])} pass={int(r_raw['all_hidden_pass'])} calls={r_raw['tool_calls']} "
            f"| STRUCT: comp={int(r_str['compiled'])} pass={int(r_str['all_hidden_pass'])} calls={r_str['tool_calls']}",
            flush=True,
        )

    report = {
        "schema": "om2.repair.experiment.v1",
        "model": args.model,
        "sampler": "greedy(temp=0.0)",
        "max_turns": args.max_turns,
        "max_tokens": args.max_tokens,
        "host_target": om_agent_tool.detect_host_target(),
        "summary": {
            "raw": summarize_arm(raw_results),
            "structured": summarize_arm(struct_results),
        },
        "raw": raw_results,
        "structured": struct_results,
    }
    print("\n=== SUMMARY ===")
    print(json.dumps(report["summary"], indent=2))
    if args.out:
        Path(args.out).write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        print(f"Wrote report to {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
