# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Run make -f gpu/tile/omgc.mk from the project root.
OUT_DIR ?= build
T := gpu/tile
HOST := $(shell uname -s)
ifeq ($(HOST),Darwin)
OMC ?= $(HOME)/.local/bin/omc
else
OMC ?= seed/out/omc
endif

LIB := $(T)/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om \
       seed/ng/target/regalloc.om om/encoder/bw_enc_sm121.om $(T)/ir.om \
       $(T)/omg_strand.om $(T)/budget.om $(T)/sm121_addresses.om $(T)/emit_sm121.om $(T)/omgc_core.om
CHIPS := seed/ng/target/chips.tsv

.PHONY: omgc
omgc: $(OUT_DIR)/omgc

# Keep the shared libraries intact. Group their top-level declarations before
# the functions for Inspector, preserving order within each group.
$(OUT_DIR)/omgc.om $(OUT_DIR)/omgc_gate.om: $(OUT_DIR)/%.om: $(T)/%.om $(LIB) $(CHIPS) $(T)/omgc.mk si/directives/om2.om
	@mkdir -p $(@D)
	cat si/directives/om2.om > $@.tmp
	grep -hE '^(global|const|text) ' $(LIB) $< >> $@.tmp
	@row=$$(grep '^sm121[[:space:]]' $(CHIPS)) && printf 'text og_chip "%s"\n' "$$row" >> $@.tmp
	grep -hvE '^(global|const|text) ' $(LIB) $< >> $@.tmp
	mv $@.tmp $@

$(OUT_DIR)/omgc $(OUT_DIR)/omgc_gate: %: %.om $(OMC)
ifeq ($(HOST),Darwin)
	{ printf 'target a64macos\n'; cat $<; } | $(OMC) > $@.tmp
	codesign --force --sign - $@.tmp
else
	$(OMC) < $< > $@.tmp
endif
	chmod 755 $@.tmp
	mv $@.tmp $@

.PHONY: check
check: omgc $(OUT_DIR)/omgc_gate
	$(OUT_DIR)/omgc_gate > $(OUT_DIR)/check.omg
	$(OUT_DIR)/omgc $(OUT_DIR)/check.omg > $(OUT_DIR)/check.sass
	printf '%s  %s\n' aba576c8146501ec3948ddb1d1be3986a023ff7ddc947158f5cf1d41738ab71b $(OUT_DIR)/check.sass | shasum -a 256 -c -
	$(OUT_DIR)/omgc_gate --hex > $(OUT_DIR)/check.omg.hex
	$(OUT_DIR)/omgc < $(OUT_DIR)/check.omg.hex > $(OUT_DIR)/hex-input.sass
	cmp $(OUT_DIR)/check.sass $(OUT_DIR)/hex-input.sass
	$(OUT_DIR)/omgc --hxp < $(OUT_DIR)/check.omg > $(OUT_DIR)/check.hxp
	$(OMC) < $(OUT_DIR)/check.omg > $(OUT_DIR)/reference.hxp
	cmp $(OUT_DIR)/reference.hxp $(OUT_DIR)/check.hxp
	$(OUT_DIR)/omgc --hex --hxp $(OUT_DIR)/check.omg.hex > $(OUT_DIR)/check.hxp.hex
	$(OMC) --hex < $(OUT_DIR)/check.omg > $(OUT_DIR)/reference.hxp.hex
	cmp $(OUT_DIR)/reference.hxp.hex $(OUT_DIR)/check.hxp.hex
	@rc=0; $(OUT_DIR)/omgc < /dev/null > $(OUT_DIR)/empty.sass || rc=$$?; test $$rc = 61
	test ! -s $(OUT_DIR)/empty.sass
