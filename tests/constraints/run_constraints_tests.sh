#!/bin/sh
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
set -eu
OMEGA_DIR=$(cd "$(dirname "$0")/../.." && pwd -P)
TOOL="$OMEGA_DIR/build/omegatool"

echo "Running OMEGA Constraints and Physics Authority Law tests..."
"$TOOL" --reference-demonstrate-physics
"$TOOL" --run-gates | grep -E "OMEGA_CONSTRAINT_PASS.*PASS"
echo "Constraints tests PASS."
