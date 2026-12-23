#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# scripts/gate_wave3.sh -- Unified Wave 1 + Wave 2 + Wave 3 + Dormant-Substrate verification gate.
# Runs all 11 Pure-OM-2 test suites + Lean 4.36.0 proofs + OSC1IR binary IR collider cleanly under bounded 120s timeouts.
# Zero Python, zero C, zero gcc; strictly read-only on Astra pins, Qwen3.6 weights, merged_rh_ns_orth.sp, and sealed vault.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"

echo "=== WAVE 3 GATE: 1/13 tests/test_contracts.sh ==="
timeout 120s sh "$ROOT/tests/test_contracts.sh"

echo "=== WAVE 3 GATE: 2/13 tests/test_0b.sh ==="
timeout 120s sh "$ROOT/tests/test_0b.sh"

echo "=== WAVE 3 GATE: 3/13 tests/test_cortex_mcp.sh ==="
timeout 120s sh "$ROOT/tests/test_cortex_mcp.sh"

echo "=== WAVE 3 GATE: 4/13 tests/test_0c.sh ==="
timeout 120s sh "$ROOT/tests/test_0c.sh"

echo "=== WAVE 3 GATE: 5/13 tests/test_phase1.sh ==="
timeout 120s sh "$ROOT/tests/test_phase1.sh"

echo "=== WAVE 3 GATE: 6/13 tests/test_phase2.sh ==="
timeout 120s sh "$ROOT/tests/test_phase2.sh"

echo "=== WAVE 3 GATE: 7/13 tests/test_phase3.sh ==="
timeout 120s sh "$ROOT/tests/test_phase3.sh"

echo "=== WAVE 3 GATE: 8/13 tests/test_dormant.sh ==="
timeout 120s sh "$ROOT/tests/test_dormant.sh"

echo "=== WAVE 3 GATE: 9/13 tests/test_phase4.sh ==="
timeout 120s sh "$ROOT/tests/test_phase4.sh"

echo "=== WAVE 3 GATE: 10/13 tests/test_phase5.sh ==="
timeout 120s sh "$ROOT/tests/test_phase5.sh"

echo "=== WAVE 3 GATE: 11/13 tests/test_patterns.sh ==="
timeout 120s sh "$ROOT/tests/test_patterns.sh"

echo "=== WAVE 3 GATE: 12/13 scripts/lift_0b.sh ==="
timeout 120s bash "$ROOT/scripts/lift_0b.sh"

echo "=== WAVE 3 GATE: 13/13 Lean 4.36.0 proofs/TensorGeomLaw.lean ==="
timeout 120s "$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" -DwarningAsError=true "$ROOT/proofs/TensorGeomLaw.lean"

echo "WAVE3_GATE_PASS suites=13/13 lean_and_collider=PASS"
