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

$(OUT_DIR)/omgc.om: $(T)/omgc.om $(CORE) $(DRIVER) $(T)/omgc_native.om $(T)/model/inventory.om $(T)/model/compiler.om $(LIB) $(CHIPS) $(COMPOSE) $(RULES)
	@row=$$(grep '^sm121[[:space:]]' $(CHIPS)) && printf 'text og_chip "%s"\n' "$$row" > $@.chip
	printf 'omc-core %s\n' $(CORE) > $@.units
	printf 'raw %s\n' $@.chip >> $@.units
	printf 'tile-unit %s\n' $(LIB) >> $@.units
	printf 'raw %s\n' $(DRIVER) $(T)/omgc_native.om $(T)/model/inventory.om $(T)/model/compiler.om $< >> $@.units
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

# The AGPL Omega LLM runtime remains a separate compiler input.
OLLMDIR := train/omega-llm/native
OLLMSRC := $(addprefix $(OLLMDIR)/,$(addsuffix .om,math data lpool model adam ckpt bpe spec cli lio noserve nogpu))
$(D)/ollm-runtime.om: si/directives/om2.om $(OLLMSRC) $(T)/model/ollm.om $(RULES)
	@mkdir -p $(@D)
	@{ set -e; cat si/directives/om2.om; printf "note OMMODEL1 ollm\n"; sed "s/^fn main to int$$/fn mlUnusedCli to int/" $(OLLMSRC); } > $@.tmp
	@cat $(T)/model/ollm.om >> $@.tmp
	@mv $@.tmp $@

# Q36 runtime assembly. Reuse the production registry preflight and its frozen images.
QROOT := om/gpu/q36
QDEC := $(QROOT)/decode/decode_run.om
QPRE := $(QROOT)/decode/prefill_host.om
QGPU := gpu/nvidia/native
QCORE := core/sovereign-core/om
QTOKEN := $(QCORE)/vendor/json.om $(QCORE)/vendor/sha256.om $(addprefix $(QCORE)/qwen-native/tokenizer/,tokio.om model.om unicode.om unicode-data.om tokenizer.om) $(QROOT)/serve/checkpoint_tokenizer.om
QIMAGE := $(D)/q36-image
.PHONY: model-q36 model-ollm
model-ollm: omgc $(D)/ollm-runtime.om
model-q36: omgc
	$(MAKE) -s -C bench/q36_conformance OUT=$(abspath $(D))/q36-pre OMC=$(abspath $(OMC)) preflight
	@{ $(HOST_HEADER); sed '/^fn main to int$$/,$$d' $(D)/q36-pre/preflight.om; \
	sed -n '/^fn qdEmitAll to void$$/,$$p' $(D)/q36-pre/preflight.om; cat $(T)/model/images.om; } > $(QIMAGE).om
	$(OMC) < $(QIMAGE).om > $(QIMAGE).tmp
	chmod 755 $(QIMAGE).tmp
	$(SIGN) $(QIMAGE).tmp
	mv $(QIMAGE).tmp $(QIMAGE)
	$(QIMAGE) > $(QIMAGE).inc.tmp
	mv $(QIMAGE).inc.tmp $(QIMAGE).inc
	@{ set -e; cat si/directives/om2.om; printf 'note OMMODEL1 q36\n'; cat $(QGPU)/nvrm/context.om $(addprefix $(QGPU)/blackwell/,vector.om launch.om batch.om) $(T)/sha256_dyn.om $(T)/model/inventory.om; \
	sed -n '1,/^fn tqNode /{ /^fn tqNode /!p; }; /^fn tqSpan /,$$p' $(T)/q36_ir.om; \
	cat $(QROOT)/arboris/prefetch.om; grep '^global mq' $(T)/model/decoder.om; \
	sed -e '/^fn main to int$$/,$$d' \
	    -e '/^fn q36Write /,/^fn qdO /{ /^fn qdO /!d; }' \
	    -e '/^fn qdLayerWVa /,/^fn qdLayerSOff /{ /^fn qdLayerSOff /!d; }' \
	    -e '/^fn qdRecordAllPackets /,/^fn qdUploadArbTop1 /{ /^fn qdUploadArbTop1 /!d; }' \
	    -e '/^fn qdEmitAll40Layers /,/^fn qdEmitArgmaxEmbed /{ /^fn qdEmitArgmaxEmbed /!d; }' \
	    -e 's/^ret add get qdW4Va div L 7 mul rem L 7 QD_W4_LSTRIDE$$/ret add get qdW4Va get mqSlab L get mqOff L/' \
	    -e 's/^dm = get qdW4Map div L 7$$/dm = get qdW4Map get mqSlab L/' \
	    -e 's/^doff = add mul rem L 7 QD_W4_LSTRIDE W4_DENSE$$/doff = add get mqOff L W4_DENSE/' \
	    -e 's/^slabIdx = div L 4$$/slabIdx = get mqSlab L/' \
	    -e 's/^moff = mul inSlab QD_LAYER_STRIDE$$/moff = get mqOff L/' \
	    -e '/^fn qdRunPrompt /,/^fn qdLoadAll /{ /^qdPrintU 17$$/{ s/.*/count = mqPrompt prompt/; p; s/.*/qdPrintU count/; }; s/^for p ulong 17$$/for p ulong count/; s/^put qdPreTokIds p uint get prompt p$$/put qdPreTokIds p mqGet p/; s/qdRunPrefillChunkW4 17/qdRunPrefillChunkW4 count/; s/qdPrepAsyncDecode nextTok 17/qdPrepAsyncDecode nextTok count/; /^qdPrintU get genOut g$$/{ p; s/^qdPrintU/mqAppend/; }; /^ret 0$$/{ h; s/.*/mqPrintText/; p; g; }; }' $(QDEC); \
	sed -e '/^fn qdPreEmitKernels /,/^fn qdEmitCopyU32 /{ /^fn qdEmitCopyU32 /!d; }' \
	    -e '/^fn qdPreEmitAll40W4 /,/^fn qdPreEmitFp8Gemm /{ /^fn qdPreEmitFp8Gemm /!d; }' \
	    -e '/^fn qdPreEmitAll40Fp8 /,/^fn qdPreEmitAll40 /{ /^fn qdPreEmitAll40 /!d; }' $(QPRE); \
	cat $(QTOKEN); grep -v '^global mq' $(T)/model/decoder.om; cat $(QIMAGE).inc; } > $(D)/q36-runtime.om.tmp
	@mv $(D)/q36-runtime.om.tmp $(D)/q36-runtime.om
	@test "$$(grep -c '^count = mqPrompt prompt$$' $(D)/q36-runtime.om)" = 1
	@test "$$(grep -c '^mqAppend get genOut g$$' $(D)/q36-runtime.om)" = 1
	@test "$$(grep -c '^dm = get qdW4Map get mqSlab L$$' $(D)/q36-runtime.om)" = 2
	@test "$$(grep -c '^doff = add get mqOff L W4_DENSE$$' $(D)/q36-runtime.om)" = 2
	@test "$$(grep -c '^slabIdx = get mqSlab L$$' $(D)/q36-runtime.om)" = 1
	@test "$$(grep -c '^moff = get mqOff L$$' $(D)/q36-runtime.om)" = 1

# Host-only regressions. Execution of the cross-compiled files requires AArch64 Linux.
.PHONY: check-model check-model-q36
check-model: model-ollm
	@test "$$(uname -sm)" = "Linux aarch64"
	@cat si/directives/om2.om $(OLLMSRC) > $(D)/ollm-reference.om
	$(OMC) < $(D)/ollm-reference.om > $(D)/ollm-reference.tmp
	chmod 755 $(D)/ollm-reference.tmp
	mv $(D)/ollm-reference.tmp $(D)/ollm-reference
	$(D)/omgc --model format | grep -Fx 'OMMODEL1 OMGS01 PROGRAM RAW OM2 A64LINUX'
	@set -e; for layers in 1 3; do \
	  f=$(D)/model-$$layers; \
	  $(D)/ollm-reference init $$f.ck 256 16 16 2 32 $$layers 1 37 100 1000; \
	  $(D)/omgc --model inspect ollm $$f.ck; \
	  $(D)/omgc --model graph ollm $$f.ck > $$f.graph; \
	  $(D)/omgc --model plan ollm $$f.ck > $$f.plan; \
	  $(D)/omgc --model build ollm $$f.ck $(D)/ollm-runtime.om > $$f.tmp; \
	  $(D)/omgc --model strand ollm $$f.ck $(D)/ollm-runtime.om > $$f.omg; \
	  $(D)/omgc --native $$f.omg > $$f.again; cmp $$f.tmp $$f.again; \
	  chmod 755 $$f.tmp; mv $$f.tmp $$f; \
	  for p in Omega hello 0123456789abcdefXYZ; do \
	    $(D)/ollm-reference sample $$f.ck 1 64 0 $$p > $$f.expected; \
	    $(ISOLATED) $$f $$p 64 > $$f.actual; test -s $$f.actual; cmp $$f.expected $$f.actual; \
	  done; \
	done
	@cp $(D)/model-3.ck $(D)/reject.ck
	@printf 'x' | dd of=$(D)/reject.ck bs=1 seek=112 conv=notrunc 2>/dev/null
	@rc=0; $(D)/omgc --model build ollm $(D)/reject.ck $(D)/ollm-runtime.om > $(D)/reject.raw || rc=$$?; test $$rc = 65 && test ! -s $(D)/reject.raw
	@echo 'PASS embedded Omega LLM programs, native strand replay and rejection control'

check-model-q36: model-q36 model-ollm
	@test "$$(uname -sm)" = "Linux aarch64" && test -n "$(Q36_DIR)"
	@set -e; for profile in q36 q36-w4; do \
	  f=$(D)/model-$$profile; \
	  $(D)/omgc --model inspect $$profile "$(Q36_DIR)"; \
	  $(D)/omgc --model graph $$profile "$(Q36_DIR)" > $$f.graph; \
	  test "$$(grep -c gated_deltanet $$f.graph)" = 30; test "$$(grep -c full_attention $$f.graph)" = 10; \
	  $(D)/omgc --model plan $$profile "$(Q36_DIR)" > $$f.plan; \
	  $(D)/omgc --model build $$profile "$(Q36_DIR)" $(D)/q36-runtime.om > $$f.tmp; \
	  $(D)/omgc --model strand $$profile "$(Q36_DIR)" $(D)/q36-runtime.om > $$f.omg; \
	  $(D)/omgc --native $$f.omg > $$f.again; cmp $$f.tmp $$f.again; \
	  chmod 755 $$f.tmp; mv $$f.tmp $$f; $(ISOLATED) $$f "$(Q36_DIR)" --check; \
	done
	@rc=0; $(D)/omgc --model build q36 "$(Q36_DIR)" $(D)/ollm-runtime.om > $(D)/mismatch.raw || rc=$$?; test $$rc = 68 && test ! -s $(D)/mismatch.raw
	@echo 'PASS Q36 host checks only. GB10 execution NOT_RUN by this target.'
