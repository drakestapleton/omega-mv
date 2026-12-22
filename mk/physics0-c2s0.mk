# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Physics Zero C2S-0 Representational Adequacy Lab (Pure seeded OM-2).
#   c2s0-isolation        G5 symbol isolation, L16 hint canary, dual-scorer independence
#   test-physics0-c2s0    isolation + pure OM-2 unit tests + isolated pipe-RPC evaluation (BV1..BV5, F1, F6, F13)
#   physics0-c2s0-evidence  write deterministic immutable receipt into evidence/physics0/c2s0/
ifndef PHYSICS0_C2S0_MK
PHYSICS0_C2S0_MK := 1
.PHONY: c2s0-isolation test-physics0-c2s0 physics0-c2s0-evidence
C2S0_DIR = $(OUT_DIR)/physics0-c2s0
C2S0_OMC ?= seed/out/omc
C2S0_COMMIT := $(shell git rev-parse --short=12 HEAD 2>/dev/null || echo unknown)
C2S0_OM_COMMIT = echo 'text PD0_VERIFIER_COMMIT "$(C2S0_COMMIT)"'
C2S0_REC = evidence/physics0/c2s0

C2S0_OM_BASE = src/physics0/pd0_types.om src/physics0/pd0_rng.om src/physics0/c2s0/c2s0_proto.om
C2S0_OM_CAND = $(C2S0_OM_BASE) src/physics0/c2s0/c2s0_learner.om src/physics0/c2s0/c2s0_candidate_main.om
C2S0_OM_EVAL = $(C2S0_OM_BASE) src/physics0/c2s0/c2s0_world.om src/physics0/c2s0/c2s0_scorer_primary.om src/physics0/c2s0/c2s0_scorer_indep.om src/physics0/c2s0/c2s0_eval_main.om
C2S0_OM_UNIT = $(C2S0_OM_BASE) src/physics0/c2s0/c2s0_learner.om src/physics0/c2s0/c2s0_world.om src/physics0/c2s0/c2s0_scorer_indep.om tests/physics0/c2s0/test_c2s0_unit.om
C2S0_CAND_ISOL = src/physics0/c2s0/c2s0_proto.om src/physics0/c2s0/c2s0_learner.om src/physics0/c2s0/c2s0_candidate_main.om

c2s0-isolation: $(C2S0_CAND_ISOL) src/physics0/c2s0/c2s0_world.om src/physics0/c2s0/c2s0_scorer_primary.om src/physics0/c2s0/c2s0_scorer_indep.om tests/physics0/c2s0/isolation.sh
	@mkdir -p $(C2S0_DIR)
	sh tests/physics0/c2s0/isolation.sh $(C2S0_CAND_ISOL) | tee $(C2S0_DIR)/isolation.out | tail -1; grep -q '^C2S0_ISOLATION_L16: PASS' $(C2S0_DIR)/isolation.out

$(C2S0_DIR)/c2s0-candidate: $(C2S0_OM_CAND) $(C2S0_OMC)
	@mkdir -p $(C2S0_DIR)
	{ echo "om2"; cat $(C2S0_OM_CAND); } | $(C2S0_OMC) > $@.tmp.$$$$ && chmod +x $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

$(C2S0_DIR)/c2s0-eval: $(C2S0_OM_EVAL) $(C2S0_OMC)
	@mkdir -p $(C2S0_DIR)
	{ echo "om2"; $(C2S0_OM_COMMIT); cat $(C2S0_OM_EVAL); } | $(C2S0_OMC) > $@.tmp.$$$$ && chmod +x $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

$(C2S0_DIR)/test_c2s0_unit: $(C2S0_OM_UNIT) $(C2S0_OMC)
	@mkdir -p $(C2S0_DIR)
	{ echo "om2"; cat $(C2S0_OM_UNIT); } | $(C2S0_OMC) > $@.tmp.$$$$ && chmod +x $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

test-physics0-c2s0: c2s0-isolation $(C2S0_DIR)/test_c2s0_unit $(C2S0_DIR)/c2s0-candidate $(C2S0_DIR)/c2s0-eval
	./$(C2S0_DIR)/test_c2s0_unit | tee $(C2S0_DIR)/unit.out; grep -q '^C2S0_UNIT: PASS$$' $(C2S0_DIR)/unit.out
	./$(C2S0_DIR)/c2s0-eval ./$(C2S0_DIR)/c2s0-candidate | tee $(C2S0_DIR)/eval.out
	grep -q '^BV1_ORACLE: PASS (30/30)$$' $(C2S0_DIR)/eval.out
	grep -q '^BV2_BASELINES_FAIL: PASS' $(C2S0_DIR)/eval.out
	grep -q '^BV3_NULL_SOLVER: PASS (null=15/15, signal=0/15)$$' $(C2S0_DIR)/eval.out
	grep -q '^BV4_MUTANT_CAUGHT: PASS (3/3)$$' $(C2S0_DIR)/eval.out
	grep -q '^F13_FALSE_COMPLEX_CAUGHT: PASS$$' $(C2S0_DIR)/eval.out
	grep -q '^F6_DISAGREE_CAUGHT: PASS$$' $(C2S0_DIR)/eval.out
	grep -q '^C2S0_CANDIDATE: PASS (30/30, scorers=2/2 agree' $(C2S0_DIR)/eval.out
	grep -q '^BV5_LABEL_PERM: PASS (30/30 bit-identical, max_delta=0)$$' $(C2S0_DIR)/eval.out
	grep -q '^PHYSICS_ZERO_C2S_FOUNDATION_PASS$$' $(C2S0_DIR)/eval.out
	@echo "test-physics0-c2s0: PASS (isolation + L16, unit tests, BV1..BV5, F1/F6/F13, 30/30 pipe-isolated)"

physics0-c2s0-evidence: test-physics0-c2s0
	@mkdir -p $(C2S0_REC)
	cp -n $(C2S0_DIR)/eval.out $(C2S0_REC)/C2S0_RECEIPT-$(C2S0_COMMIT).txt
	@echo "wrote $(C2S0_REC)/C2S0_RECEIPT-$(C2S0_COMMIT).txt"
endif
