# A separate offline Flow review entry. Never rewrites the Verdant release compiler lock.
FLOW ?= ../omega-mv
OMC ?= $(HOME)/.local/bin/omc
OUT ?= om/bin/flow-review
FLOW_OUT ?= $(FLOW)/build/flow-chamber
STUDIO := om/studio_backend
CH := $(FLOW)/core/flow/chamber
include $(FLOW)/tests/flow/chamber/assemble.mk
LIB := $(FLOW)/si/directives/om2.om $(FLOW)/gpu/tile/sha256_dyn.om \
  $(FLOW)/seed/ng/replay/tok_journal.om $(FLOW)/seed/ng/replay/slab_ckpt.om \
  $(addprefix $(CH)/,decision.om model.om check.om replay.om anchor.om engine.om wire.om journal.om)
.PHONY: build check
.DELETE_ON_ERROR:
build:
	@mkdir -p "$(OUT)"
	cat $(LIB) > "$(OUT)/review.om.parts"
	sed '/^fn main to int/,$$d' $(FLOW)/apps/omega-flow/chamber.om >> "$(OUT)/review.om.parts"
	cat $(STUDIO)/chamber_view.om >> "$(OUT)/review.om.parts"
	$(call flow_assemble,$(OUT)/review.om)
	@set -eu; if [ "$$(uname -s)" = Darwin ]; then \
	  { printf 'target a64macos\n'; cat "$(OUT)/review.om"; } | "$(OMC)" > "$(OUT)/review.tmp"; \
	  codesign --force --sign - "$(OUT)/review.tmp"; codesign --verify "$(OUT)/review.tmp"; \
	else "$(OMC)" < "$(OUT)/review.om" > "$(OUT)/review.tmp"; fi; \
	chmod 700 "$(OUT)/review.tmp"; mv "$(OUT)/review.tmp" "$(OUT)/review"
check: build
	@set -eu; umask 077; for id in 1 2 3; do \
	  cat "$(FLOW_OUT)/frozen$$id.req" "$(FLOW_OUT)/frozen$$id.out" | "$(OUT)/review" > "$(OUT)/schedule-$$id.html"; \
	done
	@cd "$(OUT)" && shasum -a 256 -c "$(abspath $(STUDIO))/chamber.sha256"
	@rc=0; cat "$(FLOW_OUT)/frozen2.req" "$(FLOW_OUT)/frozen3.out" | "$(OUT)/review" > "$(OUT)/rejected.tmp" || rc=$$?; \
	  test "$$rc" = 67 && test ! -s "$(OUT)/rejected.tmp"
	@rc=0; cat "$(FLOW_OUT)/frozen3.req" "$(FLOW_OUT)/frozen3.out" "$(FLOW_OUT)/frozen3.out" | "$(OUT)/review" > "$(OUT)/trailing.tmp" || rc=$$?; \
	  test "$$rc" = 67 && test ! -s "$(OUT)/trailing.tmp"
	@echo "STUDIO_SCHEDULE_PASS 3 views, crossed graph and trailing bytes denied"
