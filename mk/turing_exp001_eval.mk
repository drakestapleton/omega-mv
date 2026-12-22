# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Turing calibration EXP-001: pure seeded OM-2 primary evaluator turing-cal-eval.
# Legacy C tools/turing_cal_eval.c and src/turing/*.c retired after byte-exact parity.
.PHONY: turing-cal-eval test-turing-exp001-eval turing-exp001-eval-dry
TE_DIR = $(OUT_DIR)/turing-exp001-eval
TE_BIN = $(TE_DIR)/turing-cal-eval
TE_DATA ?= $(HOME)/aien-data/crumbline/exp-20260927-rep10
TE_BIG ?= $(HOME)/aien-data/turing-cal/candidates
EXP_ID ?= EXP-001
export EXP_ID
TE_DRY = $(TE_DIR)/dry$(if $(filter EXP-001R,$(EXP_ID)),_EXP-001R,)
TE_OMC ?= seed/out/omc

$(TE_BIN): tools/turing_cal_eval.om
	@mkdir -p $(TE_DIR)
	@test -x "$(TE_OMC)" || { echo "MISSING: $(TE_OMC) (build seed/out/omc via make omega-from-seed)"; exit 3; }
	$(TE_OMC) < tools/turing_cal_eval.om > $@.tmp.$$$$ && chmod +x $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

turing-cal-eval: $(TE_BIN)

test-turing-exp001-eval: $(TE_BIN)
	bash tests/turing/test_tc_eval.sh $(TE_BIN) $(TE_DIR)/t_plain

turing-exp001-eval-dry: $(TE_BIN) turing-verify-indep
	@test ! -e $(HOME)/workspace/.spark-quiet || { echo ".spark-quiet is set; not starting a heavy run"; exit 1; }
	bash tests/turing/test_tc_eval_dry.sh $(TE_BIN) $(TE_DRY) $(TE_DATA) $(TE_BIG)
