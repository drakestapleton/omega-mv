# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# Run make -f gpu/tile/omgc.mk from the project root.
OUT_DIR ?= build
T := gpu/tile
HOST := $(shell uname -s)
ARCH := $(shell uname -m)
ifeq ($(HOST),Darwin)
OMC ?= $(HOME)/.local/bin/omc
HOST_HEADER = printf 'target a64macos\n'
SIGN = codesign --force --sign -
else ifeq ($(ARCH),x86_64)
OMC ?= seed/out/omc-x86_64
HOST_HEADER = printf 'target x86linux\n'
SIGN = :
else
OMC ?= seed/out/omc
HOST_HEADER = :
SIGN = :
endif

LIB := $(T)/sha256_dyn.om seed/ng/target/target_desc.om seed/ng/target/chips_tsv.om \
       seed/ng/target/regalloc.om om/encoder/bw_enc_sm121.om $(T)/ir.om \
       $(T)/omg_strand.om $(T)/budget.om $(T)/sm121_addresses.om $(T)/emit_sm121.om \
       $(T)/omgs_recipe.om $(T)/omgc_core.om
CHIPS := seed/ng/target/chips.tsv

.PHONY: omgc omc unified
omgc omc unified: $(OUT_DIR)/omgc $(OUT_DIR)/omc

$(OUT_DIR)/omc: $(OUT_DIR)/omgc
	ln -f $< $@

CORE := seed/omc/omc.om
COMPOSE := $(OUT_DIR)/omgc-compose
DRIVER := $(T)/omgc_host.om
UNITS := seed/omc/uni/omc-uni.units
UNI_PARTS := $(shell grep -E '^[[:alnum:]]' $(UNITS) | cut -d' ' -f2)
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

$(OUT_DIR)/omgc.om: $(UNITS) $(UNI_PARTS) $(COMPOSE) $(RULES)
	$(COMPOSE) --manifest $(UNITS) --out $@.tmp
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
	$(ISOLATED) $(D)/omgc-rebuilt --pack-native $(D)/omgc.host.om > $(D)/compiler.omg
	$(ISOLATED) $(D)/omgc-rebuilt --native $(D)/compiler.omg > $(D)/compiler.raw
	cmp $(D)/omgc.raw $(D)/compiler.raw
	printf 'om2 stack256 oomX\nfn main to int\nret 0\nend\n' > $(D)/bad-header.om
	@rc=0; $(ISOLATED) $(D)/omgboot < $(D)/bad-header.om > $(D)/bad-header.raw || rc=$$?; test $$rc = 61 && test ! -s $(D)/bad-header.raw
	@rc=0; $(ISOLATED) $(D)/omgc --pack-native $(D)/bad-header.om > $(D)/bad-header.omg || rc=$$?; test $$rc = 61 && test ! -s $(D)/bad-header.omg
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

# Exercise the training contract from an empty directory. An explicit
# --chips path remains authoritative even when the SM121 row is embedded.
.PHONY: check-unified-strands
check-unified-strands: $(D)/omc $(D)/omgc_gate
	@set -eu; c="$(abspath $(D))"; w=$$(mktemp -d "$$c/strands.XXXXXX"); cd "$$w"; \
	  for enc in 0 1; do for mode in 0 1 2 3 4 5 6 7 8; do \
	    $(ISOLATED) "$$c/omgc_gate" --strand $$enc $$mode > input; \
	    case $$mode in 0|5) \
	      for opt in '' --hex; do \
	        $(ISOLATED) "$$c/omgc" --hxp $$opt < input > reference; \
	        $(ISOLATED) "$$c/omc" $$opt < input > actual; \
	        test -s reference; cmp reference actual; \
	      done ;; \
	    *) want=61; if test $$mode = 7; then want=72; fi; a=0; b=0; \
	      $(ISOLATED) "$$c/omgc" --hxp < input > reference 2> compat.err || a=$$?; \
	      $(ISOLATED) "$$c/omc" --out result --cert certificate --hxp record < input > actual 2> auto.err || b=$$?; \
	      test $$a = $$want; test $$b = $$want; test ! -s reference; test ! -s actual; \
	      test ! -e result; test ! -e certificate; test ! -e record ;; \
	    esac; \
	  done; done; \
	  $(ISOLATED) "$$c/omgc_gate" --strand 0 0 > input; \
	  $(ISOLATED) "$$c/omc" --chip sm121 < input > embedded; \
	  $(ISOLATED) "$$c/omc" --chips "$(abspath $(CHIPS))" < input > explicit; cmp embedded explicit; \
	  rc=0; $(ISOLATED) "$$c/omc" --chips absent.tsv < input > actual 2> err || rc=$$?; \
	  test $$rc = 72; test ! -s actual
	@echo 'PASS outside checkout, eight HXP comparisons, fourteen strand refusals, explicit chip table controls'

.PHONY: check-unified
# Also compare the two Linux units with private anonymous mappings. They
# keep their original bytes and need no executable-page metadata. Execute
# only the CPU M1 oracle.
check-unified: bootstrap $(D)/omc check-unified-strands
	cmp $(D)/omc $(D)/omgc
	$(ISOLATED) $(D)/omc < $(D)/omgc.host.om > $(D)/self.raw
	cmp $(D)/self.raw $(D)/omgc.raw
	$(ISOLATED) $(D)/omc < $(D)/omgboot.omg > $(D)/auto.raw
	cmp $(D)/auto.raw $(D)/omgboot.raw
	$(ISOLATED) $(D)/omc < $(D)/check.omg > $(D)/auto.hxp
	cmp $(D)/auto.hxp $(D)/check.hxp
	$(D)/omgc_gate --emit noncanonical > $(D)/other-graph.omg
	@set -e; for c in omc omgc; do \
	  for input in other-graph tampered; do \
	    rc=0; $(ISOLATED) $(D)/$$c < $(D)/$$input.omg > $(D)/refused.raw || rc=$$?; \
	    test $$rc = 61 && test ! -s $(D)/refused.raw || exit 1; \
	  done; \
	done
	@rc=0; $(ISOLATED) $(D)/omc --target rv64 < $(D)/omgboot.omg > $(D)/wrong-arch.raw || rc=$$?; test $$rc = 61 && test ! -s $(D)/wrong-arch.raw
	@rc=0; $(ISOLATED) $(D)/omgc --rv64 $(D)/omgboot.omg > $(D)/wrong-arch.raw || rc=$$?; test $$rc = 61 && test ! -s $(D)/wrong-arch.raw
	@rc=0; $(D)/omgc_gate --emit typo > $(D)/wrong.raw || rc=$$?; test $$rc = 2 && test ! -s $(D)/wrong.raw
	@mkdir -p $(D)/forge
	@set -e; for unit in forge_m1_oracle forge_m2_test forge_m3_test forge_m4_test forge_m5_test forge_m6_test ollm_aarch64 ollm_gb10; do \
	  f=$(D)/forge/$$unit; parts=$$(grep "^$$unit " train/units.tsv | cut -d' ' -f2-); test -n "$$parts"; \
	  { case $$unit in forge_*) $(HOST_HEADER);; esac; for p in $$parts; do cat "$$p"; printf '\n'; done; } > $$f.om; \
	  $(OMC) < $$f.om > $$f.ref; \
	  $(ISOLATED) $(D)/omc < $$f.om > $$f.direct; \
	  $(ISOLATED) $(D)/omgc --pack-native $$f.om > $$f.omg; \
	  $(ISOLATED) $(D)/omgc --native $$f.omg > $$f.packed; \
	  cmp $$f.ref $$f.direct; cmp $$f.ref $$f.packed; \
	done
	cp $(D)/forge/forge_m1_oracle.packed $(D)/forge/oracle
	chmod 755 $(D)/forge/oracle
	$(SIGN) $(D)/forge/oracle
	$(ISOLATED) $(D)/forge/oracle
	@echo 'PASS single compiler, self-build, Tile and native controls, six Forge builds, CPU oracle and two Linux mapping regressions'

.PHONY: check
check: omgc $(OUT_DIR)/omgc_gate
	$(OUT_DIR)/omgc_gate > $(OUT_DIR)/check.omg
	$(OUT_DIR)/omgc $(OUT_DIR)/check.omg > $(OUT_DIR)/check.sass
	printf '%s  %s\n' aba576c8146501ec3948ddb1d1be3986a023ff7ddc947158f5cf1d41738ab71b $(OUT_DIR)/check.sass | shasum -a 256 -c -
	$(OUT_DIR)/omgc_gate --hex > $(OUT_DIR)/check.omg.hex
	cmp $(T)/nvfp4-gemm.omg.hex $(OUT_DIR)/check.omg.hex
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

# The Omega LLM runtime (LicenseRef-SRCL-1.3) remains a separate compiler input.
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
.PHONY: model-q36 model-ollm model-glimmer
model-ollm: omgc $(D)/ollm-runtime.om
$(D)/glimmer-runtime.om: si/directives/om2.om $(T)/sha256_dyn.om $(T)/model/inventory.om $(T)/model/glimmer.om $(RULES)
	@mkdir -p $(@D)
	@{ set -e; cat si/directives/om2.om; printf 'note OMMODEL1 glimmer\n'; cat $(T)/sha256_dyn.om $(T)/model/inventory.om $(T)/model/glimmer.om; } > $@.tmp
	@mv $@.tmp $@
model-glimmer: omgc $(D)/glimmer-runtime.om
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
GLIMMER_DIR ?= /home/drakestapleton/models/muse-glimmer-1.5-30b-nvfp4
.PHONY: check-model check-model-q36 check-model-glimmer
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

check-model-glimmer: model-glimmer model-ollm
	@test "$$(uname -sm)" = "Linux aarch64" && test -d "$(GLIMMER_DIR)"
	@set -e; f=$(D)/model-glimmer; \
	  $(D)/omgc --model inspect glimmer "$(GLIMMER_DIR)" | tee $$f.inspect | grep -q 'layers=52.*vision_layers=50'; \
	  $(D)/omgc --model graph glimmer "$(GLIMMER_DIR)" > $$f.graph; \
	  test "$$(grep -c sliding_2048_rope $$f.graph)" = 39; \
	  test "$$(grep -c full_nope $$f.graph)" = 13; \
	  test "$$(grep -c '^vision layers=50 ' $$f.graph)" = 1; \
	  $(D)/omgc --model plan glimmer "$(GLIMMER_DIR)" > $$f.plan; \
	  grep -q 'slabs=4 slab_bytes=3146211328' $$f.plan; \
	  grep -q 'kv_local_39x2048_bytes=81788928 kv_global_13x131072_bytes=1744830464' $$f.plan; \
	  test "$$(wc -l < $$f.plan)" = 54; \
	  $(D)/omgc --model source glimmer "$(GLIMMER_DIR)" $(D)/glimmer-runtime.om > $$f.source.om; \
	  $(D)/omgc --model strand glimmer "$(GLIMMER_DIR)" $(D)/glimmer-runtime.om > $$f.omg; \
	  $(D)/omgc --model build glimmer "$(GLIMMER_DIR)" $(D)/glimmer-runtime.om > $$f.tmp; \
	  $(D)/omgc --native $$f.omg > $$f.again; cmp $$f.tmp $$f.again; \
	  chmod 755 $$f.tmp; mv $$f.tmp $$f; \
	  $(ISOLATED) $$f "$(GLIMMER_DIR)" --check; \
	  $(ISOLATED) $$f --info; \
	  rm -rf $(D)/glimmer-tamper-cfg $(D)/glimmer-tamper-hdr; \
	  mkdir -p $(D)/glimmer-tamper-cfg $(D)/glimmer-tamper-hdr; \
	  for s in 1 2 3 4 5; do \
	    ln -s "$(GLIMMER_DIR)/model-0000$$s-of-00005.safetensors" "$(D)/glimmer-tamper-cfg/model-0000$$s-of-00005.safetensors"; \
	    if test $$s != 1; then ln -s "$(GLIMMER_DIR)/model-0000$$s-of-00005.safetensors" "$(D)/glimmer-tamper-hdr/model-0000$$s-of-00005.safetensors"; fi; \
	  done; \
	  cp "$(GLIMMER_DIR)/config.json" "$(D)/glimmer-tamper-cfg/config.json"; \
	  printf X | dd of="$(D)/glimmer-tamper-cfg/config.json" bs=1 seek=16 conv=notrunc 2>/dev/null; \
	  ln -s "$(GLIMMER_DIR)/config.json" "$(D)/glimmer-tamper-hdr/config.json"; \
	  dd if="$(GLIMMER_DIR)/model-00001-of-00005.safetensors" of="$(D)/glimmer-tamper-hdr/model-00001-of-00005.safetensors" bs=105736 count=1 2>/dev/null; \
	  printf X | dd of="$(D)/glimmer-tamper-hdr/model-00001-of-00005.safetensors" bs=1 seek=64 conv=notrunc 2>/dev/null; \
	  truncate -s 4453729620 "$(D)/glimmer-tamper-hdr/model-00001-of-00005.safetensors"; \
	  rc=0; $(D)/omgc --model inspect glimmer "$(D)/glimmer-tamper-cfg" > $(D)/glimmer-bad.out || rc=$$?; test $$rc = 65 && test ! -s $(D)/glimmer-bad.out; \
	  rc=0; $(D)/omgc --model build glimmer "$(D)/glimmer-tamper-hdr" $(D)/glimmer-runtime.om > $(D)/glimmer-bad.out || rc=$$?; test $$rc = 65 && test ! -s $(D)/glimmer-bad.out; \
	  rc=0; $(ISOLATED) $$f "$(D)/glimmer-tamper-hdr" --check > $(D)/glimmer-bad.out || rc=$$?; test $$rc = 65 && test ! -s $(D)/glimmer-bad.out; \
	  rc=0; $(D)/omgc --model build glimmer "$(GLIMMER_DIR)" $(D)/ollm-runtime.om > $(D)/glimmer-mismatch.raw || rc=$$?; test $$rc = 68 && test ! -s $(D)/glimmer-mismatch.raw; \
	  rm -rf $(D)/glimmer-tamper-cfg $(D)/glimmer-tamper-hdr
	@echo 'PASS Glimmer 1.5 OMMODEL1 host checks, strand replay, tamper rc=65 and ABI mismatch rc=68. GB10 execution NOT_RUN by this target.'

# L554. The same ledger sources feed host, RV64 Linux, QEMU virt and
# Omega Immortal RTL. Only host build tools and local simulators run.
L5 := $(D)/l554
L5_UNITS := scalar ranges manager replay queue wire console rpc
L5_PARTS = $(filter-out @run,$(wordlist 2,99,$(shell grep '^l554_$(1) ' aienux/units.tsv)))
define L5_RULE
$(L5)/$(1).om: $(call L5_PARTS,$(1)) aienux/units.tsv $(RULES)
	@mkdir -p $$(@D)
	@set -e; for part in $(call L5_PARTS,$(1)); do cat "$$$$part"; printf '\n'; done > $$@.parts
	@{ sed -En '/^(global|const|text) /p' $$@.parts; sed -E '/^(global|const|text) /d' $$@.parts; } > $$@.tmp
	mv $$@.tmp $$@
endef
$(foreach u,$(L5_UNITS) trace loopback rpc_peer,$(eval $(call L5_RULE,$(u))))

$(L5)/sim.om: seed/rv64/rv64_sim.om
	@mkdir -p $(@D)
	cp $< $@

$(L5)/%.host: $(L5)/%.om $(OMC)
	{ $(HOST_HEADER); cat $<; } | $(OMC) > $@.tmp
	$(SIGN) $@.tmp
	chmod 755 $@.tmp
	mv $@.tmp $@

.PRECIOUS: $(L5)/%.omg
$(L5)/%.omg: $(L5)/%.om $(D)/omgc
	{ printf 'target rv64\nom2\n'; cat $<; } > $@.source
	$(ISOLATED) $(D)/omgc --pack-native $@.source > $@.tmp
	mv $@.tmp $@

$(L5)/%.elf: $(L5)/%.omg $(L5)/%.om $(D)/omc
	$(ISOLATED) $(D)/omgc --native $< > $@.tmp
	$(ISOLATED) $(D)/omc --target rv64 < $(L5)/$*.om > $@.again
	cmp $@.tmp $@.again
	mv $@.tmp $@

$(L5)/%.virt: $(L5)/%.omg $(D)/omgc
	$(ISOLATED) $(D)/omgc --rv64-virt $< > $@.tmp
	mv $@.tmp $@

$(L5)/%.serial: $(L5)/%.omg $(D)/omc
	$(ISOLATED) $(D)/omgc --rv64-virt-uart $< > $@.tmp
	$(ISOLATED) $(D)/omc --rv64-virt-uart $(L5)/$*.om > $@.direct
	cmp $@.tmp $@.direct
	mv $@.tmp $@

.PHONY: check-l554 check-l554-virt check-l554-rtl
.PHONY: check-rv64-front
check-rv64-front: $(L5)/sim.host $(D)/omc $(D)/omgc_gate $(L5)/manager.elf
	$(D)/omgc_gate --rv64-limit > $(L5)/limit.om
	$(D)/omgc --rv64 $(L5)/limit.om > $(L5)/limit.elf
	@rc=0; $(L5)/sim.host $(L5)/limit.elf --replay </dev/null || rc=$$?; test $$rc = 7
	{ printf 'global cell ulong 1\n'; head -n 381 $(L5)/limit.om; printf 'fn main to int\nput cell 0 7\nret 0\nend\n'; } > $(L5)/over.om
	@rc=0; $(D)/omgc --rv64 $(L5)/over.om > $(L5)/over.out || rc=$$?; test $$rc = 61 && test ! -s $(L5)/over.out
	{ printf 'ir\n'; head -n 96 $(L5)/limit.om; } | $(D)/omc > $(L5)/max.ir
	$(D)/omc --target rv64 < $(L5)/max.ir > $(L5)/max.elf
	@rc=0; { printf 'ir\n'; head -n 99 $(L5)/limit.om; } | $(D)/omc > $(L5)/over.out || rc=$$?; test $$rc = 14 && test ! -s $(L5)/over.out
	cp $(L5)/max.ir $(L5)/over.ir
	@printf '\041' | dd of=$(L5)/over.ir bs=1 seek=8 conv=notrunc 2>/dev/null
	@rc=0; $(D)/omc --target rv64 < $(L5)/over.ir > $(L5)/over.out || rc=$$?; test $$rc = 23 && test ! -s $(L5)/over.out
	{ printf 'target rv64\nom2\n'; cat $(L5)/manager.om; } | $(D)/omgc --pack-native --hex > $(L5)/manager.omg.hex
	$(D)/omc --target rv64 --out $(L5)/manager.file < $(L5)/manager.omg > $(L5)/redirected
	test ! -s $(L5)/redirected
	cmp $(L5)/manager.elf $(L5)/manager.file
	@set -e; for mode in rv64 rv64-virt rv64-virt-uart rv64-rtl; do \
	  $(D)/omgc --$$mode $(L5)/manager.om > $(L5)/$$mode.raw; \
	  $(D)/omgc --$$mode $(L5)/manager.omg > $(L5)/$$mode.bin; \
	  $(D)/omgc --$$mode $(L5)/manager.omg.hex > $(L5)/$$mode.hex; \
	  cmp $(L5)/$$mode.raw $(L5)/$$mode.bin; cmp $(L5)/$$mode.raw $(L5)/$$mode.hex; \
	done
	cmp $(L5)/rv64.raw $(L5)/manager.elf
	@rc=0; $(D)/omc --target x86linux < $(L5)/manager.omg > $(L5)/over.out || rc=$$?; test $$rc = 61 && test ! -s $(L5)/over.out
	@echo 'PASS RV64 inputs, private 128 functions, public OSC1IR 32 functions'

.PHONY: check-l554-rpc
check-l554-rpc: $(L5)/sim.host $(L5)/rpc_peer.host $(L5)/rpc.elf $(L5)/rpc.host
	$(L5)/rpc_peer.host --send > $(L5)/rpc.bin
	@test "$$(wc -c < $(L5)/rpc.bin)" -eq 258048
	$(L5)/rpc.host < $(L5)/rpc.bin > $(L5)/rpc.expected
	$(L5)/rpc_peer.host --recv < $(L5)/rpc.expected
	$(L5)/sim.host $(L5)/rpc.elf --replay < $(L5)/rpc.bin > $(L5)/rpc.sim
	cmp $(L5)/rpc.expected $(L5)/rpc.sim
	$(L5)/rpc_peer.host --recv < $(L5)/rpc.sim
	@dd if=$(L5)/rpc.bin of=$(L5)/first.rpc bs=4096 count=1 2>/dev/null
	@set -e; for pos in 80 4095; do \
	  cp $(L5)/first.rpc $(L5)/broken.rpc; \
	  printf X | dd of=$(L5)/broken.rpc bs=1 seek=$$pos conv=notrunc 2>/dev/null; \
	  rc=0; $(L5)/sim.host $(L5)/rpc.elf --replay < $(L5)/broken.rpc > $(L5)/rpc.bad || rc=$$?; \
	  test $$rc = 5 && test ! -s $(L5)/rpc.bad || exit 1; \
	done
	@rc=0; printf X | $(L5)/sim.host $(L5)/rpc.elf --replay > $(L5)/rpc.bad || rc=$$?; test $$rc = 2 && test ! -s $(L5)/rpc.bad
	@rc=0; cat $(L5)/first.rpc $(L5)/first.rpc | $(L5)/sim.host $(L5)/rpc.elf --replay > $(L5)/rpc.bad || rc=$$?; test $$rc = 5 && test "$$(wc -c < $(L5)/rpc.bad)" -eq 4096
	@rc=0; $(L5)/rpc_peer.host --recv < $(L5)/rpc.bad || rc=$$?; test $$rc = 2
	@rc=0; $(L5)/rpc_peer.host --recv < $(L5)/rpc.bin || rc=$$?; test $$rc = 1
	@# Request 13 is a root allocation. Its reserved byte 120 is outside the declared XOR.
	@dd if=$(L5)/rpc.bin of=$(L5)/padding.rpc bs=4096 count=13 2>/dev/null
	@printf X | dd of=$(L5)/padding.rpc bs=1 seek=$$((12 * 4096 + 120)) conv=notrunc 2>/dev/null
	$(L5)/sim.host $(L5)/rpc.elf --replay < $(L5)/padding.rpc > $(L5)/rpc.bad
	@rc=0; $(L5)/rpc_peer.host --recv < $(L5)/rpc.bad || rc=$$?; test $$rc = 13
	@dd if=$(L5)/rpc.bad bs=1 skip=$$((12 * 4096 + 96)) count=4 2>/dev/null | od -An -tu4 | grep -w 1000101
	$(L5)/rpc_peer.host --live < $(L5)/rpc.expected > $(L5)/live.tx 2> $(L5)/live.rx
	cmp $(L5)/rpc.bin $(L5)/live.tx
	cmp $(L5)/rpc.expected $(L5)/live.rx
	@rc=0; $(L5)/rpc_peer.host --live < $(L5)/rpc.bad > $(L5)/stop.tx 2> $(L5)/stop.rx || rc=$$?; test $$rc = 13
	@head -c 53248 $(L5)/rpc.bin | cmp - $(L5)/stop.tx
	@head -c 49152 $(L5)/rpc.expected | cmp - $(L5)/stop.rx
	@echo 'PASS L554 Aienux Stage C, 63 requests, all 17 builder operations and nine reply checks'

check-l554: check-rv64-front check-l554-rpc $(L5)/sim.host $(L5)/trace.host $(L5)/loopback.host $(foreach u,$(L5_UNITS),$(L5)/$(u).elf $(L5)/$(u).host)
	$(OMC) --target rv64 < $(L5)/scalar.om > $(L5)/scalar.stock
	cmp $(L5)/scalar.stock $(L5)/scalar.elf
	$(L5)/scalar.host
	$(L5)/manager.host
	$(L5)/sim.host $(L5)/scalar.elf
	$(L5)/sim.host $(L5)/manager.elf --replay </dev/null
	$(L5)/trace.host > $(L5)/example.bin
	$(L5)/trace.host --stress > $(L5)/replay.bin
	$(L5)/trace.host --stress --expect > $(L5)/replay.expected
	$(L5)/trace.host --queued > $(L5)/queue.bin
	$(L5)/trace.host --queued --expect > $(L5)/queue.expected
	$(L5)/trace.host --prompt > $(L5)/console.bin
	$(L5)/trace.host --prompt --expect > $(L5)/console.expected
	@test "$$(wc -c < $(L5)/replay.expected)" -eq 16864
	@test "$$(wc -c < $(L5)/queue.expected)" -eq 7896
	@set -e; for u in replay queue console; do \
	  $(L5)/$$u.host < $(L5)/$$u.bin > $(L5)/$$u.native; \
	  cmp $(L5)/$$u.expected $(L5)/$$u.native; \
	  $(L5)/sim.host $(L5)/$$u.elf --replay < $(L5)/$$u.bin > $(L5)/$$u.sim; \
	  cmp $(L5)/$$u.expected $(L5)/$$u.sim; \
	done
	$(L5)/loopback.host --send < $(L5)/queue.bin > $(L5)/wire.bin
	$(L5)/wire.host < $(L5)/wire.bin > $(L5)/wire.expected
	$(L5)/sim.host $(L5)/wire.elf --replay < $(L5)/wire.bin > $(L5)/wire.sim
	cmp $(L5)/wire.expected $(L5)/wire.sim
	$(L5)/loopback.host --recv < $(L5)/wire.sim > $(L5)/wire.decoded
	cmp $(L5)/queue.expected $(L5)/wire.decoded
	cp $(L5)/wire.bin $(L5)/changed.bin
	printf X | dd of=$(L5)/changed.bin bs=1 seek=80 conv=notrunc 2>/dev/null
	@rc=0; $(L5)/sim.host $(L5)/wire.elf --replay < $(L5)/changed.bin > $(L5)/bad.out || rc=$$?; test $$rc = 5 && test ! -s $(L5)/bad.out
	cp $(L5)/wire.expected $(L5)/changed-reply.bin
	printf X | dd of=$(L5)/changed-reply.bin bs=1 seek=80 conv=notrunc 2>/dev/null
	@rc=0; $(L5)/loopback.host --recv < $(L5)/changed-reply.bin > $(L5)/bad.out || rc=$$?; test $$rc = 12 && test ! -s $(L5)/bad.out
	dd if=$(L5)/wire.bin of=$(L5)/first.bin bs=112 count=1 2>/dev/null
	cat $(L5)/first.bin $(L5)/first.bin > $(L5)/twice.bin
	dd if=$(L5)/wire.expected of=$(L5)/twice.expected bs=104 count=1 2>/dev/null
	@rc=0; $(L5)/wire.host < $(L5)/twice.bin > $(L5)/twice.native || rc=$$?; test $$rc = 5
	cmp $(L5)/twice.native $(L5)/twice.expected
	@rc=0; $(L5)/sim.host $(L5)/wire.elf --replay < $(L5)/twice.bin > $(L5)/duplicate || rc=$$?; test $$rc = 5 && test "$$(wc -c < $(L5)/duplicate)" -eq 104
	cmp $(L5)/duplicate $(L5)/twice.expected
	$(L5)/replay.host < $(L5)/example.bin > $(L5)/example.native
	$(L5)/sim.host $(L5)/replay.elf --replay < $(L5)/example.bin > $(L5)/example.sim
	cmp $(L5)/example.native $(L5)/example.sim
	cp $(L5)/replay.bin $(L5)/ranges.bin
	$(L5)/ranges.host < $(L5)/ranges.bin > $(L5)/ranges.expected
	$(L5)/sim.host $(L5)/ranges.elf --replay < $(L5)/ranges.bin > $(L5)/ranges.sim
	cmp $(L5)/ranges.expected $(L5)/ranges.sim
	@set -e; for u in ranges replay queue wire; do \
	  rc=0; printf X | $(L5)/sim.host $(L5)/$$u.elf --replay > $(L5)/partial || rc=$$?; \
	  test $$rc = 2; test ! -s $(L5)/partial; \
	done
	@rc=0; $(L5)/sim.host $(L5)/replay.elf </dev/null > $(L5)/no-input || rc=$$?; test $$rc = 92 && test ! -s $(L5)/no-input
	sed 's/if and lt a add b m lt b add a n/if and le a add b m le b add a n/' $(L5)/manager.om > $(L5)/mutant.om
	$(D)/omgc --rv64 $(L5)/mutant.om > $(L5)/mutant.elf
	@rc=0; $(L5)/sim.host $(L5)/mutant.elf --replay </dev/null || rc=$$?; test $$rc = 11
	@printf 'global arr ulong 1\nfn main to int\ni = ulong 1\nput arr i 33\nret 0\nend\n' | $(D)/omgc --rv64 > $(L5)/bounds.elf
	@rc=0; $(L5)/sim.host $(L5)/bounds.elf || rc=$$?; test $$rc = 103
	@rc=0; printf 'global bad ulong 4097\nfn main to int\nret 0\nend\n' | $(D)/omgc --rv64 > $(L5)/bad.out || rc=$$?; test $$rc = 61 && test ! -s $(L5)/bad.out
	@rc=0; printf 'fn update a view ulong 3 to void\nput a 0 1\nend\nfn main to int\nret 0\nend\n' | $(D)/omgc --rv64 > $(L5)/bad.out || rc=$$?; test $$rc = 61 && test ! -s $(L5)/bad.out
	@printf 'fn update a edit ulong 3 i ulong to void\nput a i 1\nend\nfn main to int\na = new ulong 3 0\nupdate a 3\nret 0\nend\n' | $(D)/omgc --rv64 > $(L5)/edit-bounds.elf
	@rc=0; $(L5)/sim.host $(L5)/edit-bounds.elf || rc=$$?; test $$rc = 103
	@set -e; for expr in 'touch 1 arr' 'touch alt arr' 'touch arr arr'; do \
	  rc=0; printf 'fn touch a edit ulong 4 b view ulong 4 to void\nput a 0 get b 1\nend\nfn main to int\narr = new ulong 4 0\nalt = new ulong 5 0\n%s\nret 0\nend\n' "$$expr" \
	    | $(D)/omgc --rv64 > $(L5)/bad.out || rc=$$?; test $$rc = 61; test ! -s $(L5)/bad.out; \
	done
	@rc=0; printf 'text msg "abc"\nfn main to int\nput msg 0 91\nret 0\nend\n' | $(D)/omgc --rv64 > $(L5)/bad.out || rc=$$?; test $$rc = 61 && test ! -s $(L5)/bad.out
	@rc=0; printf 'text msg "abc"\nfn main to int\nn = read 0 msg 0 1\nret 0\nend\n' | $(D)/omgc --rv64 > $(L5)/bad.out || rc=$$?; test $$rc = 61 && test ! -s $(L5)/bad.out
	@printf 'alloc 18446744073709551616 0 4096\nalloc 7 0 4096 extra\nalloc 7 0 4096\nfree 7 1\nquit\n' | $(L5)/sim.host $(L5)/console.elf --replay > $(L5)/invalid-lines
	@printf 'error syntax\nerror syntax\nok handle=1\nok handle=1\n' > $(L5)/invalid-lines.expected
	@tail -n +2 $(L5)/invalid-lines | cmp - $(L5)/invalid-lines.expected
	@rc=0; printf 'fn ogv00 to int\nret 0\nend\n' | $(D)/omgc --rv64 > $(L5)/bad.out || rc=$$?; test $$rc = 61 && test ! -s $(L5)/bad.out
	@echo 'PASS L554 host + RV64 simulator, 1054 resource requests, 329 queue requests, refusals and mutants'

L5_QEMU ?= qemu-system-riscv64
L5_MACHINE = $(L5_QEMU) -machine virt -cpu rv64 -m 128M -smp 1 -nodefaults -nic none -nographic -bios none -monitor none -no-reboot
L5_VIRT = timeout 15 $(L5_MACHINE) -serial stdio
.PHONY: check-l554-uart
# The length word caps reads. Unlike the RAM fixture there is no loader
# payload. The peer must receive and validate an answer before it can send
# the next request. Pipe endpoints and transcripts stay in a fresh directory.
check-l554-uart: check-l554 $(L5)/console.serial $(L5)/rpc.serial
	@set -eu; d=$(L5); umask 077; w=$$(mktemp -d "$$d/session.XXXXXX"); \
	  echo "L554 serial session $$w"; \
	  n=$$(wc -c < "$$d/console.bin" | tr -d ' '); \
	  $(L5_VIRT) -kernel "$$d/console.serial" -device loader,addr=0x81fffff8,data=$$n,data-len=8 \
	    < "$$d/console.bin" > "$$w/console"; cmp "$$d/console.expected" "$$w/console"; \
	  tr '\n' '\r' < "$$d/console.bin" > "$$w/terminal"; \
	  $(L5_VIRT) -kernel "$$d/console.serial" -device loader,addr=0x81fffff8,data=1048576,data-len=8 \
	    < "$$w/terminal" > "$$w/cr"; cmp "$$w/console" "$$w/cr"; \
	  printf 'help\r\nquit\r\n' > "$$w/paste"; \
	  $(L5_VIRT) -kernel "$$d/console.serial" -device loader,addr=0x81fffff8,data=1048576,data-len=8 \
	    < "$$w/paste" > "$$w/crlf"; head -n 6 "$$w/console" | cmp - "$$w/crlf"; \
	  : > "$$w/empty"; head -c 4095 "$$d/first.rpc" > "$$w/short"; \
	  cat "$$d/first.rpc" "$$d/first.rpc" > "$$w/repeat"; \
	  for v in '0 empty 0' '1048577 empty 103' '4095 short 2' '8192 repeat 5'; do \
	    set -- $$v; rc=0; $(L5_VIRT) -kernel "$$d/rpc.serial" -device loader,addr=0x81fffff8,data=$$1,data-len=8 \
	      < "$$w/$$2" > "$$w/$$1.out" || rc=$$?; test $$rc = "$$3"; \
	    if test "$$3" = 5; then head -c 4096 "$$d/rpc.expected" | cmp - "$$w/$$1.out"; else test ! -s "$$w/$$1.out"; fi; \
	  done; \
	  mkfifo "$$w/line.in" "$$w/line.out"; exec 7<>"$$w/line.in" 8<>"$$w/line.out"; \
	  n=$$(wc -c < "$$d/rpc.bin" | tr -d ' '); \
	  timeout 45 $(L5_MACHINE) -serial "pipe:$$w/line" -kernel "$$d/rpc.serial" \
	    -device loader,addr=0x81fffff8,data=$$n,data-len=8 7>&- 8>&- </dev/null > "$$w/vm.log" 2>&1 & pid=$$!; \
	  peer=0; timeout 40 "$$d/rpc_peer.host" --live <&8 >&7 2> "$$w/replies" || peer=$$?; \
	  exec 7>&- 8>&-; vm=0; wait "$$pid" || vm=$$?; \
	  unlink "$$w/line.in"; unlink "$$w/line.out"; \
	  echo "L554 serial peer=$$peer guest=$$vm"; test $$peer = 0; test $$vm = 0; \
	  cmp "$$d/rpc.expected" "$$w/replies"; "$$d/rpc_peer.host" --recv < "$$w/replies"
	@echo 'PASS L554 QEMU virt serial console, 63 two-way Stage C exchanges and length, truncation and sequence controls'

check-l554-virt: check-l554-uart $(foreach u,$(L5_UNITS),$(L5)/$(u).virt)
	$(L5_VIRT) -kernel $(L5)/scalar.virt </dev/null
	$(L5_VIRT) -kernel $(L5)/manager.virt </dev/null
	@set -e; for u in ranges replay queue wire console rpc twice; do \
	  guest=$$u; expected=0; if test $$u = twice; then guest=wire; expected=5; fi; \
	  bytes=$$(wc -c < $(L5)/$$u.bin | tr -d ' '); \
	  rc=0; $(L5_VIRT) -kernel $(L5)/$$guest.virt -device loader,file=$(L5)/$$u.bin,addr=0x82000000,force-raw=on \
	    -device loader,addr=0x81fffff8,data=$$bytes,data-len=8 </dev/null > $(L5)/$$u.uart || rc=$$?; \
	  test $$rc = $$expected; \
	  cmp $(L5)/$$u.expected $(L5)/$$u.uart; \
	done
	$(D)/omgc --rv64-virt $(L5)/mutant.om > $(L5)/mutant.virt
	@rc=0; $(L5_VIRT) -kernel $(L5)/mutant.virt </dev/null || rc=$$?; test $$rc = 11
	@echo 'PASS L554 freestanding QEMU virt (one RV64 CPU, no BIOS or network)'

IMMORTAL ?= ../omega-immortal
L5_RTL := $(IMMORTAL)/rtl/rv64_om_core.v $(IMMORTAL)/rtl/tb_rv64_om_core.v
$(L5)/rtl-sim: $(L5_RTL) $(RULES)
	@mkdir -p $(@D)
	verilator --binary --timing -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -Wno-TIMESCALEMOD \
	  -Mdir $(abspath $(L5))/rtl-obj $(L5_RTL) --top-module tb_rv64_om_core -o $(abspath $@)

check-l554-rtl: check-l554 $(L5)/rtl-sim
	$(D)/omgc --rv64-rtl $(L5)/mutant.om > $(L5)/mutant.hex
	@set -e; for u in scalar manager; do \
	  $(D)/omgc --rv64-rtl $(L5)/$$u.omg > $(L5)/$$u.hex; \
	done
	@set -e; for u in ranges replay queue wire console rpc; do \
	  $(D)/omgc --rv64-rtl $(L5)/$$u.omg $(L5)/$$u.bin > $(L5)/$$u.hex; \
	done
	$(D)/omgc --rv64-rtl $(L5)/wire.omg $(L5)/twice.bin > $(L5)/twice.hex
	@set -e; for u in scalar manager ranges replay queue wire console rpc twice mutant; do \
	  expected=0; if test $$u = mutant; then expected=11; fi; if test $$u = twice; then expected=5; fi; \
	  timeout 90 $(L5)/rtl-sim +PROG=$(L5)/$$u.hex +STDOUT=$(L5)/$$u.rtl +META=$(L5)/$$u.meta +MAX_CYCLES=100000000; \
	  grep -qx "exit_code=$$expected" $(L5)/$$u.meta; grep -qx 'trap_illegal=0' $(L5)/$$u.meta; \
	done
	cmp $(L5)/ranges.expected $(L5)/ranges.rtl
	cmp $(L5)/replay.expected $(L5)/replay.rtl
	cmp $(L5)/queue.expected $(L5)/queue.rtl
	cmp $(L5)/wire.expected $(L5)/wire.rtl
	cmp $(L5)/console.expected $(L5)/console.rtl
	cmp $(L5)/rpc.expected $(L5)/rpc.rtl
	$(L5)/rpc_peer.host --recv < $(L5)/rpc.rtl
	cmp $(L5)/twice.expected $(L5)/twice.rtl
	$(L5)/loopback.host --recv < $(L5)/wire.rtl > $(L5)/wire.decoded-rtl
	cmp $(L5)/queue.expected $(L5)/wire.decoded-rtl
	@echo 'PASS L554 Omega Immortal RTL simulation. Physical hardware NOT_RUN.'

# The kernel checks the arithmetic model. The RV64 test independently
# checks the generation bound on the actual implementation and a mutant.
L5_EV_DIR ?= $(HOME)/workspace/omega-evidentia
L5_STORE ?= $(HOME)/.local/bin/evidentia_store
L5_KERNEL ?= $(HOME)/.local/bin/evidentia_kernel_v2
L5_BASE_ROOT := f9ff1ecb3b92405fda2d007c30fc7575058b252acd03589dc7110a8549db23b6
L5_KEY_ROOT := 925ac17624fc0b9f7b60df3de16af55baccc90dc3d2112ec17ee2752d89cd92d
L5_KEY_GOAL := 341ca203ff4f1b99e9059cc20200f15c484fc1c929cbe056d06ffa6c7f8bd43c
.PHONY: check-l554-proof
check-l554-proof: $(L5)/manager.elf $(L5)/sim.host
	@set -e; p=$$(mktemp -d "$(L5)/proof.XXXXXX"); \
	  $(L5_STORE) author "$(L5_EV_DIR)/specs/native/induction.evp" "$$p/nat"; \
	  $(L5_STORE) author "$(L5_EV_DIR)/specs/native/arithmetic.evp" "$$p/base" "$$p/nat"; \
	  $(L5_KERNEL) --verify-v2 "$$p/base" --no-axioms --require-root $(L5_BASE_ROOT); \
	  $(L5_STORE) author proofs/l554/channel.evp "$$p/channel" "$$p/base"; \
	  cmp "$$p/channel" proofs/l554/channel.omev2; \
	  $(L5_KERNEL) --verify-v2 proofs/l554/channel.omev2 --no-axioms --require-root $(L5_KEY_ROOT); \
	  $(L5_STORE) goals "$$p/channel" > "$$p/goals"; \
	  grep -Fx 'goal L554.distinctChannelKeys $(L5_KEY_GOAL)' "$$p/goals"; \
	  sed '/forall width/s/(Count.plus slot (Nat.succ room))/(Count.plus slot room)/' proofs/l554/channel.evp > "$$p/broken.evp"; \
	  $(L5_STORE) author "$$p/broken.evp" "$$p/broken" "$$p/base"; \
	  rc=0; $(L5_KERNEL) --verify-v2 "$$p/broken" --no-axioms || rc=$$?; test $$rc = 76; \
	  sed 's/^if eq serial shr /if gt serial shr /' $(L5)/manager.om > "$$p/wrap.om"; \
	  $(D)/omgc --rv64 "$$p/wrap.om" > "$$p/wrap.elf"; \
	  $(L5)/sim.host $(L5)/manager.elf --replay </dev/null; \
	  rc=0; $(L5)/sim.host "$$p/wrap.elf" --replay </dev/null || rc=$$?; test $$rc = 35
	@echo 'PASS L554 key separation over natural numbers, broken premise rejected, RV64 wrap mutant rejected'

include $(T)/si2.mk
include $(T)/g9.mk
include $(T)/memory.mk
