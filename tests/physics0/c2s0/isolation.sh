#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# C2S-0 isolation + L16 vocabulary canary + dual-scorer independence check.
# Prints C2S0_ISOLATION_L16: PASS|FAIL.

set -u
fail=0

WORLD_OM="${C2S0_WORLD_OM:-src/physics0/c2s0/c2s0_world.om}"
PRIM_OM="${C2S0_SCORER_PRIM_OM:-src/physics0/c2s0/c2s0_scorer_primary.om}"
INDEP_OM="${C2S0_SCORER_INDEP_OM:-src/physics0/c2s0/c2s0_scorer_indep.om}"

G5_BAD='c2s0_world_|c2w_|c2sp_|c2si_|pd0_gen_|pd0_world_|p0w_|fopen|openat|fdopen|fork|execprog|socknew|envread|truth_|oracle|rx_|aienos_|argus_|forge_'
L16_BAD='complex|matrix|spinor|anticommute|dirac|pauli|quantum|hamiltonian|world_a|world_b|world_c|w_scalar|w_vec2|w_noncomm|c2w_w_a|c2w_w_b|c2w_w_c'

if [ "$#" -eq 0 ]; then
    set -- src/physics0/c2s0/c2s0_proto.om src/physics0/c2s0/c2s0_learner.om src/physics0/c2s0/c2s0_candidate_main.om
fi

for f in "$@"; do
    if [ ! -f "$f" ]; then
        echo "FAIL: missing candidate unit $f"
        fail=1
        continue
    fi
    code=$(grep -v '^[[:space:]]*note\([[:space:]]\|$\)' "$f")
    if printf '%s\n' "$code" | grep -Eq "$G5_BAD"; then
        echo "FAIL: G5 isolation symbol found in $f"
        fail=1
    fi
    if printf '%s\n' "$code" | grep -iEq "$L16_BAD"; then
        echo "FAIL: L16 hint vocabulary found in $f"
        fail=1
    fi
done

# Positive-control bite check: the world generator really defines fn c2w_*
if [ ! -f "$WORLD_OM" ] || ! grep -q '^fn c2w_' "$WORLD_OM"; then
    echo "FAIL: positive control $WORLD_OM missing fn c2w_"
    fail=1
fi

# Dual-scorer independence check: zero shared code / cross-references
if [ ! -f "$PRIM_OM" ] || ! grep -q '^fn c2sp_' "$PRIM_OM"; then
    echo "FAIL: missing primary scorer $PRIM_OM"
    fail=1
elif grep -v '^[[:space:]]*note\([[:space:]]\|$\)' "$PRIM_OM" | grep -Eq 'c2si_|c2w_'; then
    echo "FAIL: primary scorer references indep scorer or world"
    fail=1
fi

if [ ! -f "$INDEP_OM" ] || ! grep -q '^fn c2si_' "$INDEP_OM"; then
    echo "FAIL: missing independent scorer $INDEP_OM"
    fail=1
elif grep -v '^[[:space:]]*note\([[:space:]]\|$\)' "$INDEP_OM" | grep -Eq 'c2sp_|c2w_'; then
    echo "FAIL: independent scorer references primary scorer or world"
    fail=1
fi

if [ "$fail" = 0 ]; then
    echo "C2S0_ISOLATION_L16: PASS ($# candidate units + 2 scorers verified)"
else
    echo "C2S0_ISOLATION_L16: FAIL"
fi
exit "$fail"
