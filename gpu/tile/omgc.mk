# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Run make -f gpu/tile/omgc.mk from the project root.
OUT_DIR ?= build
T := gpu/tile
HOST := $(shell uname -s)
ifeq ($(HOST),Darwin)
OMC ?= $(HOME)/.local/bin/omc
HOST_HEADER = printf 'target a64macos\n'
SIGN = codesign --force --sign -
else
OMC ?= seed/out/omc
HOST_HEADER = :
SIGN = :
endif

LIB := $(T)/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om \
       seed/ng/target/regalloc.om om/encoder/bw_enc_sm121.om $(T)/ir.om \
       $(T)/omg_strand.om $(T)/budget.om $(T)/sm121_addresses.om $(T)/emit_sm121.om $(T)/omgc_core.om
CHIPS := seed/ng/target/chips.tsv

.PHONY: omgc
omgc: $(OUT_DIR)/omgc

CORE := seed/omc/omc.om
COMPOSE := $(OUT_DIR)/omgc-compose
DRIVER := $(T)/omgc_host.om
RULES := $(T)/omgc.mk

$(COMPOSE): seed/omc/uni/omc_compose.om $(OMC) $(RULES)
	@mkdir -p $(@D)
	{ $(HOST_HEADER); cat $<; } | $(OMC) > $@.tmp
	$(SIGN) $@.tmp
	chmod 755 $@.tmp
	mv $@.tmp $@

# The standard composer renames the core's entry and I/O hooks. Its output
# is the complete source fed to the compilers on each trip around the loop.
$(OUT_DIR)/omgboot.om: $(T)/omgboot.om $(CORE) $(DRIVER) $(COMPOSE) $(RULES)
	printf 'omc-core %s\nraw %s\nraw %s\n' $(CORE) $(DRIVER) $< > $@.units
	$(COMPOSE) --manifest $@.units --out $@.tmp
	mv $@.tmp $@

$(OUT_DIR)/omgc.om: $(T)/omgc.om $(CORE) $(DRIVER) $(T)/omgc_native.om $(LIB) $(CHIPS) $(COMPOSE) $(RULES)
	@row=$$(grep '^sm121[[:space:]]' $(CHIPS)) && printf 'text og_chip "%s"\n' "$$row" > $@.chip
	printf 'omc-core %s\n' $(CORE) > $@.units
	printf 'raw %s\n' $@.chip >> $@.units
	printf 'tile-unit %s\n' $(LIB) >> $@.units
	printf 'raw %s\n' $(DRIVER) $(T)/omgc_native.om $< >> $@.units
	$(COMPOSE) --manifest $@.units --out $@.tmp
	mv $@.tmp $@

$(OUT_DIR)/omgc_gate.om: $(T)/omgc_gate.om $(LIB) $(CHIPS) $(RULES) si/directives/om2.om
	@mkdir -p $(@D)
	cat si/directives/om2.om > $@.tmp
	grep -hE '^(global|const|text) ' $(LIB) $< >> $@.tmp
	@row=$$(grep '^sm121[[:space:]]' $(CHIPS)) && printf 'text og_chip "%s"\n' "$$row" >> $@.tmp
	grep -hvE '^(global|const|text) ' $(LIB) $< >> $@.tmp
	mv $@.tmp $@

$(OUT_DIR)/%.host.om: $(OUT_DIR)/%.om
	{ $(HOST_HEADER); cat $<; } > $@.tmp
	mv $@.tmp $@

$(OUT_DIR)/omgc.raw $(OUT_DIR)/omgc_gate.raw: %.raw: %.host.om $(OMC)
	$(OMC) < $< > $@.tmp
	mv $@.tmp $@

# Retain the exact compiler output for comparison before Mac ad-hoc signing.
$(OUT_DIR)/omgc $(OUT_DIR)/omgc_gate $(OUT_DIR)/omgboot $(OUT_DIR)/omgc-rebuilt: %: %.raw
	cp $< $@.tmp
	chmod 755 $@.tmp
	$(SIGN) $@.tmp
	mv $@.tmp $@

# No additional compiler or runtime is on PATH for the bootstrap stages.
ISOLATED := env -i PATH=/nonexistent
D := $(OUT_DIR)

$(D)/omgboot.omg: $(D)/omgboot.host.om $(D)/omgc
	$(ISOLATED) $(D)/omgc --pack-native $< > $@.tmp
	mv $@.tmp $@

$(D)/omgboot.raw: $(D)/omgboot.omg $(D)/omgc
	$(ISOLATED) $(D)/omgc --native $< > $@.tmp
	mv $@.tmp $@

$(D)/omgc-rebuilt.raw: $(D)/omgc.host.om $(D)/omgboot $(D)/omgc.raw
	$(ISOLATED) $(D)/omgboot < $< > $@.tmp
	cmp $(D)/omgc.raw $@.tmp
	mv $@.tmp $@

.PHONY: bootstrap
bootstrap: check $(D)/omgc-rebuilt
	$(ISOLATED) $(D)/omgc-rebuilt --pack-native --hex < $(D)/omgboot.host.om > $(D)/omgboot.omg.hex
	$(ISOLATED) $(D)/omgc-rebuilt --native < $(D)/omgboot.omg.hex > $(D)/omgboot-again.raw
	cmp $(D)/omgboot.raw $(D)/omgboot-again.raw
	$(ISOLATED) $(D)/omgboot < $(D)/omgboot.host.om > $(D)/omgboot-self.raw
	cmp $(D)/omgboot.raw $(D)/omgboot-self.raw
	$(ISOLATED) $(D)/omgc-rebuilt $(D)/check.omg.hex > $(D)/rebuilt.sass
	cmp $(D)/check.sass $(D)/rebuilt.sass
	$(ISOLATED) $(D)/omgc-rebuilt --hxp $(D)/check.omg > $(D)/rebuilt.hxp
	cmp $(D)/check.hxp $(D)/rebuilt.hxp
	@rc=0; $(D)/omgc-rebuilt $(D)/omgboot.omg > $(D)/wrong.sass || rc=$$?; test $$rc = 61 && test ! -s $(D)/wrong.sass
	@rc=0; $(D)/omgc-rebuilt --native $(D)/check.omg > $(D)/wrong.raw || rc=$$?; test $$rc = 61 && test ! -s $(D)/wrong.raw
	cp $(D)/omgboot.omg $(D)/tampered.omg
	printf X | dd of=$(D)/tampered.omg bs=1 seek=80 conv=notrunc 2>/dev/null
	@rc=0; $(D)/omgc-rebuilt --native $(D)/tampered.omg > $(D)/bad.raw || rc=$$?; test $$rc = 61 && test ! -s $(D)/bad.raw
	printf 'om2\nfn main to int\nret invalidName\nend\n' > $(D)/bad.om
	$(D)/omgc-rebuilt --pack-native $(D)/bad.om > $(D)/bad.omg
	@rc=0; $(D)/omgc-rebuilt --native $(D)/bad.omg > $(D)/bad.raw || rc=$$?; test $$rc = 3 && test ! -s $(D)/bad.raw
	@rc=0; $(D)/omgboot < $(D)/bad.om > $(D)/bad.raw || rc=$$?; test $$rc = 3 && test ! -s $(D)/bad.raw
	printf 'om2\nfn square x ulong to ulong\nret mul x x\nend\n' > $(D)/bare.om
	@rc=0; $(D)/omgboot < $(D)/bare.om > $(D)/bare.raw || rc=$$?; test $$rc = 61 && test ! -s $(D)/bare.raw
	@echo 'PASS omgc -> omgboot -> omgc, omgboot self-build, GPU output and rejection controls'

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
