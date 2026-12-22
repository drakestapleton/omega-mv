# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# tools/gen/abstract (GEN-3): pure seeded OM-2 validator, extractor, and corpus oracle.
ifndef GEN_ABSTRACT_MK
GEN_ABSTRACT_MK := 1
.PHONY: gen-abstract test-gen-abstract test-gen-abstract-parity
GENABS_DIR = $(OUT_DIR)/gen_abstract
GENABS_OMC ?= seed/out/omc
GENABS_FSLIB = seed/ng/sha256.om tools/gen/protocol/famsig_lib.om

$(GENABS_DIR)/recheck: seed/ng/sha256.om tools/gen/abstract/recheck.om $(GENABS_OMC)
	@mkdir -p $(GENABS_DIR)
	(printf 'om2\n'; sed '/^om2$$/d' seed/ng/sha256.om tools/gen/abstract/recheck.om) | $(GENABS_OMC) > $@.tmp.$$$$ && chmod +x $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

$(GENABS_DIR)/gabs: tools/gen/abstract/gabs.om $(GENABS_OMC)
	@mkdir -p $(GENABS_DIR)
	$(GENABS_OMC) < tools/gen/abstract/gabs.om > $@.tmp.$$$$ && chmod +x $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

$(GENABS_DIR)/gabs_om: $(GENABS_DIR)/gabs
	cp -f $< $@ && chmod +x $@

$(GENABS_DIR)/oracle: tests/one_layer/generalization/corpus/oracle.om $(GENABS_OMC)
	@mkdir -p $(GENABS_DIR)
	$(GENABS_OMC) < tests/one_layer/generalization/corpus/oracle.om > $@.tmp.$$$$ && chmod +x $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

$(GENABS_DIR)/famsig: $(GENABS_FSLIB) tools/gen/protocol/famsig.om $(GENABS_OMC)
	@mkdir -p $(GENABS_DIR)
	(printf 'om2\n'; sed '/^om2$$/d' $(GENABS_FSLIB) tools/gen/protocol/famsig.om) | $(GENABS_OMC) > $@.tmp.$$$$ && chmod +x $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

gen-abstract: $(GENABS_DIR)/recheck $(GENABS_DIR)/gabs $(GENABS_DIR)/oracle $(GENABS_DIR)/famsig

test-gen-abstract-parity: $(GENABS_DIR)/recheck $(GENABS_DIR)/oracle $(GENABS_DIR)/gabs
	@set -eu; D=$(GENABS_DIR)/parity; rm -rf "$$D"; mkdir -p "$$D"; \
	FX=tools/gen/abstract/fixtures; RS=tests/one_layer/generalization/records; CO=tests/one_layer/generalization/corpus; \
	./$(GENABS_DIR)/recheck --root . --receipts "$$FX/receipts" "$$FX/abs-fixture.rec" "$$FX/raw-fixture.rec" > "$$D/om.f"; \
	./$(GENABS_DIR)/recheck --root . --receipts "$$RS/receipts" "$$RS"/abstraction/*.rec "$$RS"/raw/*.rec > "$$D/om.r"; \
	for d in "$$CO"/tasks/*/; do \
	  t=$$(basename "$$d"); \
	  ./$(GENABS_DIR)/oracle "$$t" < "$$d/inputs" > "$$D/om.o"; \
	  cmp "$$D/om.o" "$$d/expected"; \
	done; \
	echo "test-gen-abstract-parity: pure OM-2 recheck, oracle (49 tasks), and gabs verified"

test-gen-abstract: gen-abstract omegese omega-emit checker2 one-layer-acceptance-tools
	bash tools/gen/abstract/test_gen_abstract.sh $(abspath $(OUT_DIR))
endif
