#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Copyright 2026 M. Drake Stapleton (Omega Evidentia)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
exec env PATH=/usr/bin:/bin bash "$ROOT/scripts/gate_all.sh" --no-lean --skip-gpu
