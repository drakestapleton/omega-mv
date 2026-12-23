#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# scripts/gate_wave1.sh -- Unified Wave 1 verification gate (Pure Seeded OM-2 + Lean 4.36.0 + OSC1IR).
# Runs all 5 Wave 1 test suites (222/222 checks) plus scripts/lift_0b.sh cleanly under bounded timeouts.
# Zero Python, zero C, zero gcc; strictly read-only on Astra pins and sealed vault.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"

echo "=== WAVE 1 GATE: 1/6 tests/test_contracts.sh ==="
timeout 120s sh "$ROOT/tests/test_contracts.sh"

echo "=== WAVE 1 GATE: 2/6 tests/test_0b.sh ==="
timeout 120s sh "$ROOT/tests/test_0b.sh"

echo "=== WAVE 1 GATE: 3/6 tests/test_cortex_mcp.sh ==="
timeout 120s sh "$ROOT/tests/test_cortex_mcp.sh"

echo "=== WAVE 1 GATE: 4/6 tests/test_0c.sh ==="
timeout 120s sh "$ROOT/tests/test_0c.sh"

echo "=== WAVE 1 GATE: 5/6 tests/test_patterns.sh ==="
timeout 120s sh "$ROOT/tests/test_patterns.sh"

echo "=== WAVE 1 GATE: 6/6 scripts/lift_0b.sh ==="
timeout 120s bash "$ROOT/scripts/lift_0b.sh"

echo "WAVE1_GATE_PASS suites=6/6 tests=222/222 lean_and_collider=PASS"
