# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
SM_DIR := intelligence/semantic-memory
SM_OUT := build/semantic-memory
SM_OMKC := omega-helix/tools/omkc/omkc.om
SM_IO := intelligence/lab/common/io.om
SM_CC := seed/out/omc

.PHONY: semantic-memory-tools semantic-memory-check semantic-memory-pins
semantic-memory-pins:
	@sha256sum --quiet -c $(SM_DIR)/inputs.sha256
	@sha256sum --quiet -c seed/out/omc.sha256

$(SM_OUT):
	@mkdir -p -m 700 $@

# Only assemble the portable OMK01 functions. Suppress pack's status
# printing since stdout is the binary payload. Check the source pin first.
$(SM_OUT)/codec.om: $(SM_OMKC) $(SM_DIR)/codec.om $(SM_IO) mk/semantic-memory.mk | $(SM_OUT) semantic-memory-pins
	@{ sed -n '2,3p;13,32p;123,138p;197,385p;399,468p' $(SM_OMKC); \
	   cat $(SM_IO) $(SM_DIR)/codec.om; } >$@.parts
	@$(sm_assemble)

$(SM_OUT)/%: $(SM_OUT)/%.om $(SM_CC) | semantic-memory-pins
	@timeout 25 $(SM_CC) <$< >$@.tmp && chmod 500 $@.tmp && mv $@.tmp $@

# Keep globals before functions for the strict Inspector scanner.
sm_assemble = { sed -nE '/^(om2|const |global |text )/p' $@.parts; sed -E '/^(om2|const |global |text )/d' $@.parts; } >$@
SM_MEASURE := src/turing/ty_core_lib.om om/tls/sha2.om om/meaning/meaning.om \
              om/arboris_online.om $(SM_IO) $(SM_DIR)/measure.om
$(SM_OUT)/measure.om: $(SM_MEASURE) mk/semantic-memory.mk | $(SM_OUT) semantic-memory-pins
	@cat $(SM_MEASURE) >$@.parts
	@$(sm_assemble)

semantic-memory-tools: $(SM_OUT)/codec $(SM_OUT)/measure

semantic-memory-check: semantic-memory-tools
	@timeout 75 bash $(SM_DIR)/test/check.sh

intelligence-check: semantic-memory-check

.PHONY: capabilities capabilities-doc
SM_ROWS := intelligence/catalog/capabilities.tsv
$(SM_OUT)/catalog.om: $(SM_IO) intelligence/catalog/summary.om | $(SM_OUT)
	@{ echo om2; cat $^; } >$@.parts
	@$(sm_assemble)

capabilities: export SM_QUERY = $(value CAP)
capabilities: $(SM_OUT)/catalog
	@$(SM_OUT)/catalog <$(SM_ROWS) >$(SM_OUT)/catalog.md
	@grep -iF -- "$$SM_QUERY" $(SM_OUT)/catalog.md

capabilities-doc: $(SM_OUT)/catalog
	@$(SM_OUT)/catalog <$(SM_ROWS) >$(SM_OUT)/catalog.md
	@cmp -s $(SM_OUT)/catalog.md CAPABILITIES.md || install -m 644 $(SM_OUT)/catalog.md CAPABILITIES.md

intelligence-check: $(SM_OUT)/catalog
	@$(SM_OUT)/catalog <$(SM_ROWS) >$(SM_OUT)/checked.md
	@cmp $(SM_OUT)/checked.md CAPABILITIES.md

# The archive verifier and the single-shard CLI use one strict decoder.
$(SM_OUT)/vault.om: $(SM_OUT)/codec.om om/tls/sha2.om $(SM_DIR)/vault.om | $(SM_OUT)
	@{ sed '/^fn main to int/,$$d' $<; cat om/tls/sha2.om $(SM_DIR)/vault.om; } >$@.parts
	@$(sm_assemble)
$(SM_OUT)/collect.om: $(SM_OUT)/vault.om $(SM_DIR)/collect.om | $(SM_OUT)
	@{ sed '/^fn main to int/,$$d' $<; cat $(SM_DIR)/collect.om; } >$@.parts
	@$(sm_assemble)
semantic-memory-tools: $(SM_OUT)/vault $(SM_OUT)/collect

# Native Omega LLM on the host, with the upstream GPU and server stubs.
SM_LLM := $(addprefix train/omega-llm/native/,$(addsuffix .om,math data lpool model adam ckpt bpe spec cli noserve nogpu lio))
$(SM_OUT)/ollm.om: $(SM_LLM) mk/semantic-memory.mk | $(SM_OUT)
	@{ echo om2; cat $(SM_LLM); } >$@.parts
	@$(sm_assemble)
semantic-memory-tools: $(SM_OUT)/ollm
