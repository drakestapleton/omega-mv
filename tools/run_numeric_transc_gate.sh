#!/bin/bash
# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# run_numeric_transc_gate.sh -- E1 row 10 chip gate: GB10 realizations of the
# frozen FP32 transcendental sequences (src/omega_numeric_transc.c; natural EXP
# and LOG: omega_math_exp / omega_math_log of src/omega_numeric.c), every
# 2^32 input of each op compared bit for bit with the CPU tier. Each op's RESULT
# line carries the full-domain output digest (digest=<hex>).
#
# Usage: tools/run_numeric_transc_gate.sh [OP ...]   (default: EXP2 LOG2 SIGMOID TANH SIN COS ERF GELU RSQRT EXP LOG)
# Exit: 0 PASS; 1 anything else (FAIL, NOT_RUN, refused). Refusals print
# "REFUSED: why" and "VERDICT NOT_RUN". Last stdout line: "VERDICT <word>".
#
# Thin wrapper: refusals, host tier (host build, host run and the offline disassembler
# provenance check), quiet flag, GPU lock, chip build, never-killed run and the
# content-addressed receipt <evidence-dir>/<sha256>.json plus blobs/<sha256>.log live
# in tools/chip_run.sh, configured by tools/manifests/numeric_transc.chiprun. This
# wrapper keeps the op-name check and the default ops. Env: PHYSICS_DIR (default
# ~/workspace/hive-worktrees/physics-gate14-e95e3ed, the module's own default differs)
# and TRANSC_GB10_EVIDENCE_DIR (read by the manifest).
#
# Run it detached so a closed terminal cannot cut the chip run:
#   setsid nohup tools/run_numeric_transc_gate.sh > /tmp/transc-gate.out 2>&1 < /dev/null &
# Shell + coreutils + git + jq + gcc. No Python.
set -u
HERE=$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
PHYSICS=${PHYSICS_DIR:-$HOME/workspace/hive-worktrees/physics-gate14-e95e3ed}
OPS=("$@"); [ ${#OPS[@]} -gt 0 ] || OPS=(EXP2 LOG2 SIGMOID TANH SIN COS ERF GELU RSQRT EXP LOG)
refuse() { echo "REFUSED: $*"; echo "VERDICT NOT_RUN"; exit 1; }
for op in "${OPS[@]}"; do case "$op" in EXP2|LOG2|SIGMOID|TANH|SIN|COS|ERF|GELU|RSQRT|EXP|LOG) ;; *) refuse "unknown op $op" ;; esac; done
exec bash "$HERE/tools/chip_run.sh" "$HERE/tools/manifests/numeric_transc.chiprun" --physics-dir "$PHYSICS" -- --chip "${OPS[@]}"
