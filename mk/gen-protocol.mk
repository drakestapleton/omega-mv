# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# GEN-1: pure seeded OM-2 generalization protocol tools (legacy C retired).
ifndef GEN_PROTOCOL_MK
GEN_PROTOCOL_MK := 1
.PHONY: gen-protocol-tools gen-protocol-om-tools test-gen-protocol
GENP_SRC = tools/gen/protocol
GENP_DIR = $(OUT_DIR)/gen_protocol
GENP_OMC ?= seed/out/omc
GENP_FSLIB = seed/ng/sha256.om $(GENP_SRC)/famsig_lib.om

$(GENP_DIR)/famsig_om: $(GENP_FSLIB) $(GENP_SRC)/famsig.om $(GENP_OMC)
	@mkdir -p $(GENP_DIR)
	(printf 'om2\n'; sed '/^om2$$/d' $(GENP_FSLIB) $(GENP_SRC)/famsig.om) | $(GENP_OMC) > $@ && chmod +x $@

$(GENP_DIR)/gencheck_om: $(GENP_FSLIB) $(GENP_SRC)/gencheck.om $(GENP_OMC)
	@mkdir -p $(GENP_DIR)
	(printf 'om2\n'; sed '/^om2$$/d' $(GENP_FSLIB) $(GENP_SRC)/gencheck.om) | $(GENP_OMC) > $@ && chmod +x $@

$(GENP_DIR)/genstats_om: $(GENP_SRC)/genstats.om $(GENP_OMC)
	@mkdir -p $(GENP_DIR)
	$(GENP_OMC) < $(GENP_SRC)/genstats.om > $@ && chmod +x $@

$(GENP_DIR)/genjac_om: $(GENP_SRC)/genjac.om $(GENP_OMC)
	@mkdir -p $(GENP_DIR)
	$(GENP_OMC) < $(GENP_SRC)/genjac.om > $@ && chmod +x $@

$(GENP_DIR)/famsig: $(GENP_DIR)/famsig_om
	cp -f $< $@ && chmod +x $@

$(GENP_DIR)/gencheck: $(GENP_DIR)/gencheck_om
	cp -f $< $@ && chmod +x $@

$(GENP_DIR)/genstats: $(GENP_DIR)/genstats_om
	cp -f $< $@ && chmod +x $@

$(GENP_DIR)/genjac: $(GENP_DIR)/genjac_om
	cp -f $< $@ && chmod +x $@

gen-protocol-om-tools: $(GENP_DIR)/famsig_om $(GENP_DIR)/gencheck_om $(GENP_DIR)/genstats_om $(GENP_DIR)/genjac_om
gen-protocol-tools: $(GENP_DIR)/famsig $(GENP_DIR)/gencheck $(GENP_DIR)/genstats $(GENP_DIR)/genjac

test-gen-protocol: gen-protocol-tools
	GENP_OMC="$(abspath $(GENP_OMC))" bash $(GENP_SRC)/test_gen_protocol.sh $(abspath $(GENP_DIR))/test
endif
