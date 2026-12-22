# SPDX-License-Identifier: LicenseRef-SRCL-1.3
# Copyright (c) 2026 Drake Stapleton <drake@aienos.com>
# GNU make >= 4.3. Build in a fresh private directory. A failed run stays available.
# The native plan defines the graph. Cells preserve reduction order across time.
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := all
.PHONY: all admit
TOOLS ?= ..
CELL_LIMIT ?= 115
RUN ?=
MANIFEST ?= ../model.sha256
override MODEL_ID := 96c64deb232afa67ca0133ce0fb52a87a408ad967913e84b3596e02619952df0
override THIS_MK := $(firstword $(MAKEFILE_LIST))
# EXPECT and EXPECT_SHA must come from a separately pinned evaluation request.
# The four decimal fields are prompt index, prefix length, precision and block width.
EXPECT ?= expected.tsv
# The ID digest binds the full ordered LF-separated list supplied to the plan.
# The imported event also carries the SHA-256 of its first n little-endian u32s.
ifeq ($(origin Q36_INTERNAL),undefined)
.PHONY: plan-check
plan-check: $(TOOLS)/plan schedule.mk $(EXPECT) $(IDS)
	@mkdir .q36-run
	@test -n "$(EXPECT_SHA)" && test -n "$(IDS_SHA)"
	@printf '%s  %s\n' "$(IDS_SHA)" "$(IDS)" | sha256sum --strict -c -
	@printf '%s  %s\n' "$(EXPECT_SHA)" "$(EXPECT)" | sha256sum --strict -c -
	@sha256sum $(TOOLS)/plan $(EXPECT) $(IDS) schedule.mk $(THIS_MK) >.q36-run/request
	@$(TOOLS)/plan <"$(EXPECT)" >.q36-run/expected.mk
	@cmp schedule.mk .q36-run/expected.mk
	@sha256sum .q36-run/expected.mk >>.q36-run/request
	@test "$(origin PROMPT) $(origin TOKENS) $(origin PROFILE)" = 'undefined undefined undefined'
	@sha256sum --quiet --strict -c .q36-run/request
all: plan-check
	@$(MAKE) --no-print-directory -f "$(THIS_MK)" Q36_INTERNAL=checked all
else
ifneq ($(Q36_INTERNAL),checked)
$(error Invalid run stage)
endif
# Only the locally regenerated file is included. The operator's copy is never executed.
CELL_BINS :=
CELL_LOGS :=
CHECKS :=
CAPTURES :=

# Do not resume in place. A missing event, partial file or old executable cannot be reused.
admit: schedule.mk $(TOOLS)/slice $(TOOLS)/select $(IDS) $(MANIFEST) $(TOOLS)/plan $(EXPECT)
	@mkdir .q36-run/fresh
	@printf '%s  %s\n' "$(IDS_SHA)" "$(IDS)" | sha256sum --strict -c -
	@printf '%s  %s\n' "$(EXPECT_SHA)" "$(EXPECT)" | sha256sum --strict -c -
	@sha256sum --quiet --strict -c .q36-run/request
	@$(TOOLS)/plan <"$(EXPECT)" | cmp - .q36-run/expected.mk
	@cmp schedule.mk .q36-run/expected.mk
	@test "$(origin PROMPT) $(origin TOKENS) $(origin PROFILE) $(origin CAPTURES) $(origin CHECKS)" = 'file file file file file'
	@printf '%s\t%s\t%s\n' "$(PROMPT)" "$(TOKENS)" "$(PROFILE)" >.q36-run/effective
	@cut -f1-3 "$(EXPECT)" |cmp - .q36-run/effective
	@printf '%s\n' $(CAPTURES) >.q36-run/takes
	@grep -Fqx 'q$(TOKENS).qcf' .q36-run/takes
	@test -n "$(MODEL)" && test -n "$(IDS)" && test -s schedule.mk
	@printf '%s  %s\n' "$(MODEL_ID)" "$(MANIFEST)" | sha256sum -c -
	@sha256sum $(THIS_MK) $(TOOLS)/slice $(TOOLS)/select $(IDS) $(MANIFEST) schedule.mk >.q36-run/inputs
	@cd "$(MODEL)" && $(RUN) timeout 180 sha256sum --strict -c "$(abspath $(MANIFEST))" >"$(CURDIR)/.q36-run/pre"
	@printf '%s\n' "$(MODEL)" >.q36-run/model

# QCell arguments are layer, start, end, previous start, stem, upper dependency, time dependency.
define QCell
CELL_BINS += $(5).bin
CELL_LOGS += $(5).events
CHECKS += .q36-run/$(5).sha256
$(1)_$(2): $(5).bin $(5).events .q36-run/$(5).sha256
$(5).bin $(5).events .q36-run/$(5).sha256 &: $(filter-out -,$(6) $(7)) $(TOOLS)/slice $(IDS) $(MANIFEST) schedule.mk admit
	@test ! -e $(5).bin && test ! -e $(5).events && test ! -e $(5).partial && test ! -e $(5).events.tmp
	@echo "start $(5)" >>progress
	@printf '%s\t%s\t%s\n%s\t%s\t%s\t%s\n' $(PROMPT) $(TOKENS) $(PROFILE) $(1) $(2) $(3) $(4) | $(RUN) timeout $(CELL_LIMIT) $(TOOLS)/slice $(IDS) "$(MODEL)" $(6) $(7) $(5).partial >$(5).events.tmp
	@mv $(5).events.tmp $(5).events
	@$(if $(filter 40,$(1)),touch $(5).bin,mv $(5).partial $(5).bin)
	@sha256sum $(5).events $(5).bin >.q36-run/$(5).sha256
	@echo "done $(5)" >>progress
endef
define QTake
CAPTURES += q$(1).qcf
CHECKS += q$(1).sha256
q$(1).qcf q$(1).sha256 &: $(addsuffix .bin,$(2)) $(addsuffix .events,$(2)) $(TOOLS)/select admit
	@test ! -e q$(1).qcf && test ! -e q$(1).qcf.tmp && test ! -e q$(1).sha256
	@cat $(addsuffix .events,$(2)) | $(TOOLS)/select $(1) >q$(1).qcf.tmp
	@mv q$(1).qcf.tmp q$(1).qcf
	@sha256sum q$(1).qcf >q$(1).sha256
endef
include .q36-run/expected.mk
all: admit $(CELL_BINS) $(CELL_LOGS) $(CAPTURES) $(CHECKS)
	@sha256sum --strict -c .q36-run/inputs
	@cd "$(MODEL)" && $(RUN) timeout 180 sha256sum --strict -c "$(abspath $(MANIFEST))" >"$(CURDIR)/.q36-run/post"
	@cmp .q36-run/pre .q36-run/post
	@cat $(CHECKS) >.q36-run/products
	@$(RUN) timeout 180 sha256sum --quiet --strict -c .q36-run/products
	@sha256sum --quiet --strict -c .q36-run/request
	@sha256sum $(CAPTURES) >.q36-run/captures
	@cat $(addsuffix .sha256,$(basename $(CAPTURES))) |cmp - .q36-run/captures
	@sha256sum .q36-run/inputs .q36-run/products .q36-run/pre .q36-run/post .q36-run/request .q36-run/effective .q36-run/takes .q36-run/captures >.q36-run/complete
endif
