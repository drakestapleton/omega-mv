# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Pure seeded OM-2 sm_121 instruction encoder (om/encoder/bw_enc_sm121.om).
# Legacy C encoder and freestanding C differentials retired after full OM-2 parity.
OMEGA_OMC ?= seed/out/omc
.PHONY: test-om-encoder test-om-encoder-corpus test-om-encoder-mutants test-om-encoder-guard

test-om-encoder: test-om-encoder-guard test-omega-codegen-freestanding-om test-bw-cpu-core-om

test-om-encoder-corpus: test-bw-cpu-core-om test-bw-cpu-disasm-om test-gpu-stage2-host

test-om-encoder-mutants: test-om-encoder-guard

test-om-encoder-guard:
	sh om/encoder/guard-gate.sh
