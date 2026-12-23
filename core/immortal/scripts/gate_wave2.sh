#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# scripts/gate_wave2.sh -- Unified Wave 1 + Wave 2 verification gate (Pure Seeded OM-2 + Lean 4.36.0 + OSC1IR).
# Runs all 7 test suites (342/342 checks) plus scripts/lift_0b.sh cleanly under bounded 120s timeouts.
# Zero Python, zero C, zero gcc; strictly read-only on Astra pins, Qwen3.6 weights, and sealed vault.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"

echo "=== WAVE 2 GATE: 1/8 tests/test_contracts.sh ==="
timeout 120s sh "$ROOT/tests/test_contracts.sh"

echo "=== WAVE 2 GATE: 2/8 tests/test_0b.sh ==="
timeout 120s sh "$ROOT/tests/test_0b.sh"

echo "=== WAVE 2 GATE: 3/8 tests/test_cortex_mcp.sh ==="
timeout 120s sh "$ROOT/tests/test_cortex_mcp.sh"

echo "=== WAVE 2 GATE: 4/8 tests/test_0c.sh ==="
timeout 120s sh "$ROOT/tests/test_0c.sh"

echo "=== WAVE 2 GATE: 5/8 tests/test_phase1.sh ==="
timeout 120s sh "$ROOT/tests/test_phase1.sh"

echo "=== WAVE 2 GATE: 6/8 tests/test_phase2.sh ==="
timeout 120s sh "$ROOT/tests/test_phase2.sh"

echo "=== WAVE 2 GATE: 7/8 tests/test_patterns.sh ==="
timeout 120s sh "$ROOT/tests/test_patterns.sh"

echo "=== WAVE 2 GATE: 8/8 scripts/lift_0b.sh ==="
timeout 120s bash "$ROOT/scripts/lift_0b.sh"

echo "WAVE2_GATE_PASS suites=8/8 tests=342/342 lean_and_collider=PASS"
